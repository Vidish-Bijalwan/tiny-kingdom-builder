# Optimization — Minecraft techniques → Bladebound (B3)

Target hardware: i3 / 8 GB / Intel UHD, 1280×720, Godot 4.3 Compatibility.
Draw-call target: **< 800** at town plaza and forest (noon, shadows on).
Measurements at the bottom; VM frame-ms are llvmpipe software rendering
(relative proxy only), draw calls / primitives / node counts transfer.

Core module: `scripts/perf_core.gd` (`BBPerf`). Tests:
`tests/chunk_stream_test.gd`. Harness: `tests/perf_harness.gd`
(pins render_chunks=3 / sim_distance=75 / fancy leaves / shadows on /
noon and waits for chunk queue + baked minimap; do NOT use
`--skip-map-bake` for draw counts — freeing the bake owner forces
the procedural minimap fallback, +~475 draws at town).

## Technique mapping

| Minecraft technique | Bladebound equivalent | Status |
|---|---|---|
| Chunk load radius (render distance) | Circular chunk load, `render_chunks` setting (2–5, default 3 = 37 chunks vs old 7×7 square = 49; corners were past fog) | ✅ `main._update_chunks`, `BBPerf.chunk_wanted` |
| Simulation distance separate from render distance | `sim_distance` setting (35–140 m, default 75) governs entity ticking only; chunks render beyond it | ✅ Settings + `BBPerf.tick_interval` |
| Chunk unload / border chunks | +1 sleep ring: terrain silhouette only, scatter/detail/ruins hidden, no LOD rebuilds; unload beyond | ✅ `main._set_chunk_sleeping` |
| Chunk section batching / meshing | Static batcher merges authored statics per (96 m cell, material) — cell was 320 m, which made frustum culling useless; scatter is one MultiMesh per layer per chunk | ✅ `world_visuals` Batcher `CELL=96` |
| Texture atlas | Procedural materials already share one cached texture per surface type (`world_visuals._mat_cache`, `_tex_cache`); no per-block textures exist to atlas | ⚠️ N/A — dedup is the equivalent (below) |
| Frustum culling | Explicit `custom_aabb` on chunk scatter MultiMeshes + merged cells; tight particle AABBs (rain 80×50×80 → 64×36×64) | ✅ |
| Occlusion culling (cave culling) | Godot Compatibility has no occlusion culling. Substitute: visibility ranges per scatter layer (tuft/flower 50 m, rock 82 m, trunk 158 m, canopy 172 m), merged-cell ranges, actor part-LOD, label ranges (signs 28 m, nameplates 24 m), dungeon interior cell merge + range culling | ⚠️ substitute |
| LOD rings | Chunk LOD 0/1/2 by ring: full scatter+detail → trees+detail (no tuft/flower/rock) → terrain+trunk/canopy only; terrain mesh 20/10/5 cells | ✅ `BBPerf.scatter_layers` |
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
| Lighting engine / chunk light updates | Single directional sun, 2 shadow splits, 52 m shadow distance, lamp/torch omnis distance-gated; particles/labels/small props never cast; no per-chunk light data | ⚠️ N/A |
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

Measured 2026-12-20 on the VM (Godot 4.3, llvmpipe, 640×360 window /
1280×720 logical viewport, `--quick --frames=12 --warmup=5`, chunk
queue drained = 37 chunks, baked minimap, noon, shadows on,
render_chunks=3, sim_distance=75, fancy leaves, AutoQuality pinned
off — unpinned it drops to Low under llvmpipe within seconds).
Draws/prims transfer to the laptop; frame ms do not (town ~3.6 s/frame
here is software rendering + 1.6M prims, not an i3/UHD figure).
Run-to-run town variance is ±~70 draws (actors/particles/nameplates).

| Spot | Draw calls (avg) | Primitives (avg) | Objects | Nodes | vs <800 |
|---|---:|---:|---:|---:|---|
| Town plaza (0,24) | **1,432–1,500** | 1.62–1.65M | ~3,500 | ~5,700 | ❌ ~1.9× |
| Dungeon L1 entry hall | **1,282–1,378** | 85–94k | ~3,580 | ~6,850 | ❌ ~1.7× |
| Forest (300,300) | **992–1,059** | 646–683k | ~2,780 | ~6,240–7,575 | ❌ ~1.3× |

**<800 is NOT met at any spot.** Static batcher: 2,503 instances
merged into 365–366 cell groups. Chunk gen EMA saturates the 50 ms
clamp under llvmpipe (not a laptop figure).

Town draw attribution (hide-one-category, baseline 1,430 draws /
1.62M prims; categories overlap, drift ±~50):

| Category | Δ draws | Δ prims |
|---|---:|---:|
| Canvas HUD (12 layers, main HUD layer ~480) | 497 | 17k |
| Sun shadow pass | 314–323 | ~610k |
| MeshInstance3D (merged cells + actors + terrain) | 721 | 382k |
| MultiMesh scatter (628 nodes) | 216 | 1.20M |
| Particles (111 nodes) | 62 | 30k |
| Label3D (92 nodes) | 50 | 9k |

So town ≈ 497 HUD + 934 3D (incl. 323 shadow). Reaching <800 needs
both: HUD 497 → ~150 (custom-drawn kit panels/minimap marks/chat;
164 visible Controls in hud_layer alone) and 3D 934 → ~650 (shadow
casters, actor parts, scatter layers). Neither is a one-line fix.

Fix applied this round (visual-neutral): legacy alpha-0 HUD nodes
(frame/bars/hotbar slots/party label, ~78 controls) are now
`visible=false` and `_set_bars_visible`/`_update_bars` no longer
re-show them. No measurable draw change within run variance
(town 1,432→1,500, dungeon 1,378→1,360, forest 1,059→992) — kept
because alpha-0 canvas items are not guaranteed free and the state
is now unambiguous.

Caveats found while measuring:

- `--skip-map-bake` inflates town to ~1,959 draws (procedural
  minimap trees). Never quote skip-bake numbers as game numbers.
- AutoQuality Low sets `shadow_enabled=false`, but
  `_update_day_night` forces it back on every frame at noon, so Low
  does not actually save the ~320-draw shadow pass in daytime.
- Dungeon spawn (0,21) puts the orbit camera inside the south wall;
  harness now measures from the entry hall (0,12) like dungeon_test.
- Zero SCRIPT ERRORs in the measurement runs; process aborts on
  quit (`corrupted size vs. prev_size`, exit 134) after PERF_DONE —
  pre-existing, also seen in sibling test runs.

Re-run: `xvfb-run -a -s "-screen 0 640x360x24"
~/workspace/tools/godot/Godot_v4.3-stable_linux.x86_64 --path .
--resolution 640x360 res://tests/perf_harness.tscn -- --label=after
--frames=12 --warmup=5 --quick --spots=town-plaza,dungeon,forest`
(add `--attribution` for the category split; town-only, slow).

## Known limits / follow-ups

- Town draw calls are dominated by HUD canvas (497) + shadow pass
  (323) + MeshInstance/actor parts, not chunk count; <800 needs HUD
  draw batching (bake static kit panels, batch minimap marks) plus
  shadow-caster and actor-part cuts, all visual-risk changes.
- Chunk generation is still main-thread (see threading row); a single
  chunk build EMA is reported in `chunk_stats.gen_ms_ema`.
- `user://map_cache` is not invalidated by terrain changes except via
  `BAKE_CACHE_VERSION`.

## 3D draw-call cut (2026-12-20, second round)

Same harness conditions as above (`--quick --frames=12 --warmup=5
--census`, baked minimap, noon, shadows on, render_chunks=3).
Before/after in one session; run-to-run variance ±~70 draws at town
(actors/particles), so treat deltas under that as noise.

| Spot | Draws before → after | Primitives before → after |
|---|---:|---:|
| Town plaza | 1,539 → **1,327** (−212) | 1.661M → 1.460M (−201k) |
| Dungeon L1 | 1,281 → **741** (−540) | 84.8k → 79.7k |
| Forest | 1,005 → **914** (−91) | 645.8k → 594.2k (−52k) |

What changed (all LOD/culling/merge, no content removed):

- **Dungeon interior merge** (`dungeon.gd`): the dungeon opted out
  of WVBatcher entirely (merged cells would outlive level
  visibility), so ~320-400 static meshes/level drew individually
  and 339 cast shadows. Statics now merge under the level root per
  (32 m cell, material properties, cast flag) — L1 320→49 groups,
  L2 330→52, L3 399→84 — with tight `custom_aabb` + 58 m
  visibility range (far rooms behind walls cull). Animated parts
  (chest lids/gems, key pedestals, door slabs, trap parts, gate
  bars, flames) and transparent glow slabs are excluded. Labels
  cull at 30 m, flames at 42 m, torch omnis toggle at 34 m.
  Dungeon mesh census: 387 visible / 339 casters → 116 / 69.
- **Particles never cast** (GeometryInstance3D defaults cast ON;
  census found 43/48 visible emitters casting at town). Ambient
  emitters also get a camera-distance range (CPU 54 m / GPU 64 m,
  on top of the player-distance emitting toggle tightened to
  46/56 m) and a ~64-particle amount ceiling (GPU `amount_ratio`,
  CPU `amount` — CPUParticles3D has no `amount_ratio` in 4.3).
- **Guards join actor tuning**: they were missing from the batcher's
  actor/excluded registries, so every KayKit part cast shadows and
  no part-LOD/label range applied. Actor part-LOD tightened
  (small parts hide past 20 m, <0.8 m parts past 45 m, body cast
  only <28 m, part range 112 m); label ranges 36/32 m → 28/24 m.
- **Scatter LOD**: ring-2 chunks drop the rock layer; layer ranges
  tuft/flower 62→50 m, rock 105→82 m, trunk 175→158 m, canopy
  190→172 m; chunk trunk and fallen-log MultiMeshes cast off
  (canopy carries the shadow). Batcher caps small-detail
  MultiMesh ranges (≤44 m under 1 m tall, ≤68 m under 2.6 m) even
  when builders set loose ranges (chunk detail shipped 105 m, env
  sites 170 m) — spread guard keeps island-wide batches untouched.
- **Merged cells**: colour quantisation 1/12→1/10 and
  roughness/specular snap 0.05→0.1 (366→356 groups at town);
  visibility ranges interior 95→72 m, small 120→88 m, general
  215→182 m; unmerged statics 48/75/155 m → 42/64/132 m; shadow
  max distance 58→52 m. Merged cells now get readable unique names
  (`add_child(mi, true)`) — duplicates previously became
  `@MeshInstance3D@N`, so name-based census/attribution silently
  missed every merged cell but the first.
- Harness gained `--census` (visible-in-tree buckets: merged/other/
  dungeon meshes, casters, MultiMesh prims, particles, labels).

Screenshots before/after at all three spots eyeballed: no visual
regression beyond NPC/particle/trap-phase movement between runs
(mean |diff| 4.6-6.4/255, dominated by moving actors/clock).
`tests/draw_cut_test.gd` (225 checks, headless) covers dungeon
merge counts, animated-part survival, key/door state, particle
caps and scatter ranges.

A later same-day run including a concurrent HUD lane's edits
(ui_kit/main, not this round) measured town 1,102 / dungeon 531 /
forest 695 draws with zero SCRIPT ERRORs — the ~210-225 draw gap
vs the table above is that lane's HUD work, prims unchanged.

Still not <800 at town/forest: HUD canvas (~497) is now the single
biggest block at town, then shadow pass. Biggest primitive lever
left: external Quaternius species trees are ~6k tris each
(~600k prims + a second ~600k in the shadow pass at town);
`scatter_nature(unique_mix=…)` exists but swapping species mix is
a visual change, not done here.

## Perf round 3 (2026-12-20): trees, shadow, merged-cell colour bake

Same harness conditions (`--quick --frames=10 --warmup=4 --census
--shadow-ab`, baked minimap, noon, shadows on, render_chunks=3).
Town run-to-run variance is real (actors/particles): the final
town spot sampled 780 draws, its shadow-A/B resample 799 — treat
<800 at town as met-but-borderline, not comfortable.

| Spot | Draws before → after | Primitives before → after |
|---|---:|---:|
| Town plaza | 1,098 → **780** | 1.456M → **809k** (−44%) |
| Forest | 688 → **533** | 601k → **428k** (−29%) |

Shadow pass at town (sun-hidden A/B): ~234 draws / ~107k prims
mid-round → **77 draws / 65k prims** final. Dusk spot
(`--tod=0.72`, 17:29) 790 draws, screenshot eyeballed: no white
moire/acne stripes — the dusk fix (bias 0.08, normal_bias 1.2,
elevation fade) is unchanged.

What changed:

- **Tree species mix** (`main.gd`): Quaternius species are
  3.2–6.3k tris each and were ~600k prims main + ~600k shadow at
  town. Quaternius density 0.38 → 0.16 (hero accents), kit/unique
  layer density 0.45 → 0.60 at `unique_mix` 0.88 (~0.7k tris/tree,
  every tree seeded unique). Tree count ~304 → ~282. Unique trees
  now also get terrain height (were planted at y=0).
- **Shadow proxies**: detailed trees never cast. Unique (≤6),
  Quaternius (≤3 kinds, scaled from measured model AABBs) and kit
  (≤3 kinds) layers each add a shadows-only LOD-proxy MultiMesh
  (~52 tris/tree). Ground shadows keep their size; the shadow
  pass no longer re-draws detailed canopies.
- **Shadow config unified** (`WV.configure_sun_shadow`,
  `SHADOW_MAX_DIST`): three places set 100 m / 52 m / min(view,64)
  and quality presets silently re-stretched the map. Now one
  config: **single orthogonal split, 40 m** (was PSSM 2 splits,
  52 m). A/B at town: ortho −74 draws vs 2 splits, no visible
  noon/dusk quality change at 40 m / 2048 atlas. `SHADOW_SPLIT_1`
  kept set for a one-line PSSM revert.
- **Merged-cell vertex-colour bake** (batcher): albedo tint is
  baked per-vertex (multiplied into existing vertex colours when
  the material already used them), so every tint of a surface type
  shares one group per cell. Opaque + alpha-scissor + emissive
  standard materials; alpha-blended/shader/UV2 excluded.
  Groups 356 → **190** (189 baked, 2,502 items), town −192 draws
  in that step alone. Per-item baked arrays are cached; rebuilds
  concatenate + offset indices. Note `SurfaceTool.set_color` is
  ignored by `append_from` (colourless sources commit black
  vertex colours), hence the manual array merge.
- **Range tightening**: env-site subtrees (`wv_no_batch`, 165
  sites authored at 170 m) get a one-time range cap to 118 m +
  small-caster trim (never merged — animated/ctx nodes stay safe);
  merged cells 182 → 124 m, unmerged statics 132 → 96 m, actor
  parts 112 → 88 m with part-LOD 20/45/28 → 15/34/24 m, signs
  28 → 20 m, nameplates 24 → 16 m, ambient particles ~20% nearer,
  chunk trunk/canopy 158/172 → 112/118 m. Stars hidden by day
  (700 instances, 42k prims at alpha 0) and star mesh 6×4 → 4×2.
- **Scatter sectoring evaluated, not done**: authored layers are
  one MultiMesh per species/kind over the whole town disc.
  Sectoring into quadrants multiplies draws (species × sectors)
  for frustum-culled prims — net draw loss at town, which is the
  binding budget. The prim win was taken via species mix +
  shadow proxies instead. Revisit only if prims bind again.
- Harness gained `--shadow-ab` (ortho/off A/B + ortho screenshot
  in one boot), `--shadow`/`--shadow-dist`, `--tod`, and census
  other-mesh parent/material breakdown.

Tests: `draw_cut_test` 244 passes (shadow config, proxy kinds/
tris, scatter_nature cast-off + proxy instances, colour-bake
collapse + tint preservation), `unique_trees_test` updated for
proxy nodes. Zero SCRIPT ERRORs in harness/test runs; exit 134
abort on quit is pre-existing.

Still open: town <800 has no margin against actor variance; HUD
canvas (~177) and actor parts (~130 near meshes) are the next
blocks. Forest is comfortably under.

## Actor parts + HUD margin (2026-12-20, perf round 4)

Same harness conditions (`--quick --census`, baked minimap, noon,
shadows on, render_chunks=3, 1280x720 llvmpipe; frame ms are a
relative proxy only and were heavily contended by sibling lanes).

| Spot | Draws before → after | Primitives before → after | Nodes |
|---|---:|---:|---:|
| Town plaza | 815 → **639** | 828k → 918k | 5,559 → 4,908 |
| Forest | 533 → **390** | 428k → 446k | — → 5,283 |

Town now has ~160 draws of margin under the 800 budget (was
borderline 780-815 depending on actor variance). Primitives rose
because merged actor bodies no longer hide small parts past the
15/34 m part-LOD; triangles per actor are preserved exactly
(draw_cut_test asserts Knight tris 6,952 → 6,952). Draws were the
binding budget; revisit if prims bind on the i3/UHD laptop.

- **Skinned actor merge** (`BBPerf.merge_skinned_parts`): GLB body
  parts merge by (skeleton, skin, effective material); rigid
  BoneAttachment gear (weapons/shields/helmet/cape) bakes into the
  same mesh in bind space with 100% weight on its bone, so NPC /
  enemy / guard / villager / adventurer / named-NPC / remote-player
  actors go from 12-15 meshes to 1-2. Player body merges the same
  way with toggleable gear excluded. Part LOD: merged body
  visibility_range 110 m (boss/villain 170 m), player never culled.
- **Static actor merge** (`BBPerf.merge_static_children`): flat
  opaque parts collapse via vertex colours, emissive/textured group
  by exact material instance (glow pulse keeps working). Armour
  shell 25 → 3, code weapons/shields/helmets/throwables → 1-3,
  animal bodies (legs/wings stay animated) + 80 m LOD, horse body,
  goblin, tree-spirit/golem. Enemy bars: cast_shadow off (transparent
  quads were in the shadow pass) + 50 m range.
- **HUD**: remaining static live clusters baked (power panel+label,
  W2 panel, message panel, minimap hint panel+label, clock plate;
  dynamic text stays live) and minimap marks batched into 3 meshes
  (coloured / loot sprites / enemy sprites) instead of 1-2 draws
  per point. Chat tabs/lines, compass/clock/cursor text, quest rows
  and bar fills stay live by design.

Tests: `draw_cut_test` 250 passes (Knight 15 → 5 parts with gear
excluded, tris preserved; armour shell ≤ 4 children). Zero SCRIPT
ERRORs in harness/test runs; exit 134 abort on quit and map-bake
"mesh is null" ERRORs are pre-existing. Screenshots town/forest
checked element-by-element vs before: HUD, actors, minimap marks
and enemy bars unchanged.

## Omni light cap (issue #2)

Budget: **at most 12 live non-lamp OmniLight3D** (`BBPerf.MAX_ACTIVE_OMNI`)
within 42 m of the player, selected by distance relative to each
light's own range (`BBPerf.omni_active_mask`, applied in the batcher's
distance cull). Town lamps stay main-managed (night-only, 65 m,
5 per village), so worst-case town total is 12 + 5 lamps + sun/moon.
Losers hide only the light node; emissive bulb/flame meshes stay, so
distant glow survives and the night look is preserved. Zero-energy
omnis (daytime lanterns) never eat a cap slot.

Why: QA-AUDIT §3 measured 51 live lights at town plaza; the old rule
only culled non-lamp omnis past 42 m, so everything inside 42 m
stayed live at once. Measurements (Godot 4.3 headless, no FPS claim):
synthetic 51-omni town census in `tests/light_cap_test.gd` goes
51 live (old rule) → 12 live (capped), 12/12 checks pass. A real
headless town boot census (player at plaza, 48 omni nodes total)
measured 8 live at night / 1 at noon before and 7 / 0 after — the
cap is a ceiling for streamed-in zones, not binding at fresh spawn.
Draw calls are unchanged by this slice (lights cost shading, not
draws); the <800 draw budget above is unaffected.
