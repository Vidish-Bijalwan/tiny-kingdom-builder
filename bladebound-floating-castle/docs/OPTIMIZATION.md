# Optimization — Minecraft techniques → Bladebound (B3)

Target hardware: i3 / 8 GB / Intel UHD, 1280×720, Godot 4.3 Compatibility.
Draw-call target: **< 800** at town plaza and forest (noon, shadows on).
Measurements at the bottom; VM frame-ms are llvmpipe software rendering
(relative proxy only), draw calls / primitives / node counts transfer.

Core module: `scripts/perf_core.gd` (`BBPerf`). Tests:
`tests/chunk_stream_test.gd`. Harness: `tests/perf_harness.gd`
(`--skip-map-bake` used for both before/after so the 4096px map bake
does not dominate every frame; see Map bake below).

## Technique mapping

| Minecraft technique | Bladebound equivalent | Status |
|---|---|---|
| Chunk load radius (render distance) | Circular chunk load, `render_chunks` setting (2–5, default 3 = 37 chunks vs old 7×7 square = 49; corners were past fog) | ✅ `main._update_chunks`, `BBPerf.chunk_wanted` |
| Simulation distance separate from render distance | `sim_distance` setting (35–140 m, default 75) governs entity ticking only; chunks render beyond it | ✅ Settings + `BBPerf.tick_interval` |
| Chunk unload / border chunks | +1 sleep ring: terrain silhouette only, scatter/detail/ruins hidden, no LOD rebuilds; unload beyond | ✅ `main._set_chunk_sleeping` |
| Chunk section batching / meshing | Static batcher merges authored statics per (96 m cell, material) — cell was 320 m, which made frustum culling useless; scatter is one MultiMesh per layer per chunk | ✅ `world_visuals` Batcher `CELL=96` |
| Texture atlas | Procedural materials already share one cached texture per surface type (`world_visuals._mat_cache`, `_tex_cache`); no per-block textures exist to atlas | ⚠️ N/A — dedup is the equivalent (below) |
| Frustum culling | Explicit `custom_aabb` on chunk scatter MultiMeshes + merged cells; tight particle AABBs (rain 80×50×80 → 64×36×64) | ✅ |
| Occlusion culling (cave culling) | Godot Compatibility has no occlusion culling. Substitute: visibility ranges per scatter layer (tuft/flower 62 m, rock 105 m, trunk 175 m, canopy 190 m), merged-cell ranges, actor part-LOD, label ranges | ⚠️ substitute |
| LOD rings | Chunk LOD 0/1/2 by ring: full scatter+detail → trees/rocks+half detail → terrain+trunk/canopy only; terrain mesh 20/10/5 cells | ✅ `BBPerf.scatter_layers` |
| Time-sliced / async chunk gen | Measured ms budget (`FrameBudget`, EMA of build cost): max 2 builds/frame, generation and LOD rebuild never stack in one frame, queue prioritised by distance + camera facing | ✅ |
| Worker threads (chunk gen off-thread) | Chunk meshing touches RenderingServer resources + Terrain's shared height cache — not thread-safe in Compatibility, so it stays main-thread time-sliced. WorkerThreadPool is used where safe: save compression+IO, map-bake PNG cache encode/decode | ⚠️ partial, by design |
| Entity activation range / tick throttling | Full rate near/aggro/boss/companion; 10 Hz to sim distance; 4 Hz to 1.8×; 1 Hz to 3×; asleep beyond. Scaled delta, phase-staggered by instance id. Enemies, animals, adventurers, villagers, guards, story NPCs (5 Hz) | ✅ `BBPerf.throttle_delta` |
| Spatial hash / entity grid | 20 m uniform grid for authored colliders (was O(all colliders) per collision resolve, per actor per frame); query buffer reused | ✅ `BBPerf.SpatialHash` |
| Random tick speed | 8 loaded chunks sampled at 2 Hz (deterministic RNG) for ambient rolls instead of touching every chunk/system | ✅ `BBPerf.random_tick_sample` |
| Compact chunk storage (palette/bit-packing) | Scatter kept as 5 floats/instance `PackedFloat32Array` (20 B) on the chunk instead of Transform3D/dict arrays | ✅ `BBPerf.pack_scatter` |
| Zero-alloc hot loops | Reused collider query buffer; nameplates/blob shadows 10 Hz; minimap points rebuild 2 Hz (centre/facing 10 Hz); crosshair redraw only on state change; batcher cull-list cache instead of full-tree walk | ✅ |
| Fancy/Fast leaves | Fancy = double-sided alpha-scissor leaf cards; Fast = single-sided + higher scissor threshold (~half leaf fragment cost). Canopy blobs opaque in both. Setting in Settings → Leaves | ✅ `WV.set_leaves_fast` |
| Transparent overdraw reduction | Leaf cards are alpha-scissor (opaque queue, depth-write) not alpha-blended; rain/particles culled by distance/shelter; GPU particle culling added to batcher (was CPU only) | ✅ |
| Particle density setting | Settings slider 0–1 scales rain `amount_ratio`; 0 or sheltered (indoors/dungeon) stops emission entirely | ✅ `weather.configure_rain` |
| Shared material/mesh dedup | One shared Box/Sphere mesh per quantised size (`BBPerf.shared_box/sphere`, material via `material_override`); materials already colour-cached. ⚠️ never assign `.mesh.material` on a shared mesh — converted all main.gd uses to `material_override` | ✅ |
| HUD batching | See zero-alloc row; minimap/full-map static layers are baked textures (~15 / ~60–90 draws) | ✅ |
| Save compression + async IO | Gzip+b64 envelope (loader still reads plain envelopes + .bak); `save_game_async` compresses+writes on WorkerThreadPool, snapshot taken on main thread | ✅ `save_system.gd` |
| MP packet batching | Quantised sync packet (cm position, mrad yaw, anim only on change), idle heartbeat 1 Hz vs old 10 Hz full sync; old `_rpc_sync` kept for compat | ✅ `BBPerf.PacketBatcher` |
| Map bake (Bladebound-specific) | 4096px world bake deferred to first map-open or 25 s idle, minimap layers first; SubViewport `UPDATE_ONCE` (was `UPDATE_ALWAYS` re-rendering 4096px every frame); world/mini disk-cached in `user://map_cache` (bump `BAKE_CACHE_VERSION` when terrain/cartography changes) | ✅ `map_canvas.gd` |
| Block entities / redstone / fluids tick | No voxel simulation exists; nearest equivalents are ecosystem/elements/water updates, already distance-gated in their lanes | ⚠️ N/A |
| Lighting engine / chunk light updates | Single directional sun, 2 shadow splits, 58 m shadow distance, lamp omnis distance-gated; no per-chunk light data | ⚠️ N/A |
| Greedy meshing | No voxel faces to merge; static batcher + MultiMesh scatter is the equivalent | ⚠️ N/A |

## Settings (Settings screen → Display & Quality)

- **Render distance (chunks)** 2–5 — visual chunk radius.
- **Simulation distance (m)** 35–140 — entity tick radius.
- **Leaves** Fancy / Fast.
- **Particle density** 0–1.
- Persisted to `user://perf.cfg`. Touching any of them makes them
  manual: auto-quality presets stop overriding them. Untouched, the
  quality preset drives render/sim/leaves/particles together
  (Low = 3 chunks/50 m/Fast, Medium = 4/85 m/Fancy, High = 5/110 m).

## Measurements

**Measurement status (B3 ship-now round): draw/prim numbers NOT yet
obtained — do not quote a before/after.** Three attempts (1280×720 and
960×540 `--quick`, `--spots=town-plaza,forest --skip-map-bake`, before =
lane-start snapshot in a hardlink copy) timed out at 600–900 s or were
OOM-killed (exit 137) with 3–4 sibling Godot instances running
concurrently on the 8 GB VM (available RAM fell to ~0.5 GB). Partial
evidence only: static batcher merged 1,925 instances into 275 cell
groups (before, 320 m cells) vs 2,503 into 366 groups (after, 96 m
cells; merged-count delta includes sibling B1/B2 content landing
mid-round). Analytic chunk cost: 49 square chunks × up to 8 draws →
37 circular chunks, far ring 3 draws/chunk (terrain+trunk+canopy),
sleep ring 1 draw/chunk. Next round must re-run
`tests/perf_harness.gd --spots=town-plaza,forest --skip-map-bake`
on a quiet box and fill this table; <800 draws is **unverified**.

## Known limits / follow-ups

- Town draw calls are dominated by authored content (actors, labels,
  UI, merged cells), not chunks; further cuts need actor mesh merging
  or label atlasing, both visual-risk changes.
- Chunk generation is still main-thread (see threading row); a single
  chunk build EMA is reported in `chunk_stats.gen_ms_ema`.
- `user://map_cache` is not invalidated by terrain changes except via
  `BAKE_CACHE_VERSION`.
