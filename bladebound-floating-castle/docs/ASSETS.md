# External free assets — round 4, Lane I (2026-12-19)

Vidish order: get free assets from the Godot Asset Store and implement.
All candidates were re-verified (store/library listing + licence file
inside the download) before integrating. Rule kept: MIT / CC0 / CC-BY
only, Godot 4.3 + Compatibility renderer + i3/UHD sane, subset only.

**Total added: ~9.9 MB** (304 files incl. `.import`). Integration code:
`scripts/external_assets.gd` (preload-only, static helpers, MultiMesh
batched). Test: `tests/external_assets_test.tscn` — 52/52 PASS headless
and under Xvfb, zero warnings (see Verification). Before/after shot:
`~/workspace/your_files/bladebound-hud4-assets.png`.

## Implemented

| Asset | Author | Licence | Source | What it improves | Size in repo |
|---|---|---|---|---|---|
| Stylized Nature MegaKit (Standard/free, subset 23 of 68 models) | Quaternius | CC0 1.0 (`License_Standard.txt` inside download, kept beside models) | https://store.godotengine.org/asset/quaternius/stylized-nature-megakit/ (104 MB full) | Real-scale (5.7–9.9 m) textured trees — CommonTree ×4, Pine ×3, DeadTree, hero TwistedTree (red autumn canopy) — plus bushes, fern, clover, flower groups, grass tufts, rocks, pebbles, mushroom. Alpha-scissor leaf cards, metallic 0. Scatter palette `EXT.NATURE_SPECIES` / `EXT.UNDERGROWTH`, one draw call per species. | 7.1 MB (`assets/external/quaternius-nature/`) |
| Kyle's Mushroom Pack (FREE) (subset 15 models, 7 species) | Kyle Fuji | CC0 1.0 (store listing + itch page; pack README kept, `LICENSE-CC0.txt` written) | https://store.godotengine.org/asset/kyle-fuji/kyle-s-mushroom-pack-free/ (41.8 MB full) | Amanita, bolete, chanterelle, morel, oyster, shiitake + emissive jack-o'-lantern for caves/night. Cluster scatter `EXT.scatter_mushrooms(..., glow_only)`. | 1.3 MB (`assets/external/kyle-mushrooms/`) |
| SimpleGrassTextured v2.1.0 (full addon) | IcterusGames | MIT (`addons/simplegrasstextured/LICENSE`) | Asset Library #1623 → https://github.com/IcterusGames/SimpleGrassTextured | Textured wind-swaying grass with distance optimisation, one draw call. `EXT.textured_grass_field()`; runtime setup (shader globals + singleton) handled in code — no editor plugin enable, no autoload, no project.godot edit needed. Interactive player-push mode deliberately OFF (costs 6 SubViewports). | 892 KB (`addons/simplegrasstextured/`) |
| Flowing Sky v1.0 | ELF32bit | MIT (repo `LICENSE.md`, copied in; release zip itself had no licence file) | Asset Library #4050 → https://github.com/ELF32bit/godot-flowing-sky | Flow-map panorama sky: clouds drift with wind. `EXT.apply_flowing_sky(env, parent)`. | 388 KB (`addons/flowing-sky/`) |

### Adaptations made (all licences permit modification)

- Quaternius textures downscaled 2048→512 px; Kyle textures 1024→256 px
  and material `.tres` paths rewritten to this project. Without this the
  two packs alone would add ~80 MB.
- `Bush_Common.gltf` image swapped `Leaves_TwistedTree_C.png` (red
  autumn atlas) → `Leaves_NormalTree_C.png` (green), else every bush is
  red. TwistedTree keeps its red canopy as a hero accent.
- Flowing Sky shaders patched: `TIME` does not exist in Compatibility
  sky shaders on Godot 4.3 (verified: fragment compile error, grey sky).
  Replaced with a `flow_time` uniform driven by a tiny `FlowDriver`
  node the helper attaches. The addon's template `panorama.png` is a
  numbered test pattern, not a sky — helper generates a seamless
  painted panorama (gradient + cylindrical-noise clouds + sun glow,
  `EXT.panorama_texture()`).
- SimpleGrassTextured: helper supplies its own crossed-quad tuft mesh
  (addon's `default_mesh.tres` is saved in Godot 4.6 format), registers
  the `sgt_*` shader globals at runtime (guarded by
  `ProjectSettings.has_setting`, because `global_shader_parameter_get()`
  errors outside the editor on GLES3 and duplicate `add()` errors too),
  and parks the addon singleton at `/root/SimpleGrass` (grass.gd
  `_ready()` hard-looks it up).
- `uid="uid://…"` attributes stripped from 15 addon `.tscn`/`.tres`
  files: Godot 4.3's UID cache doesn't resolve them here and warned on
  every load; text paths resolve fine.

## Rejected / deferred (verified, with reasons)

| Candidate | Verdict | Reason |
|---|---|---|
| Terrain3D (TokisanGames, MIT, Asset Library #3134) | Reject | Native GDExtension, replaces our working `terrain.gd` heightfield; heavy for UHD; no need. |
| Sky3D (TokisanGames, MIT, #5167) | Defer | Good (Compatibility supported, 4.3+) but a full day/night system that would fight main.gd's existing `_update_day_night`/stars/moon. Flowing Sky gives moving clouds at 388 KB. Revisit only if day/night is rewritten. |
| Dialogue Manager 2 (nathanhoad, MIT, #1432) | Defer | Quality addon, but needs autoload registration + dialogue data wiring in main.gd; no NPC dialogue system exists yet to integrate into — adding it now would be an unused dump. |
| Terrain Layered Shader (blackears, MIT, #2421) | Defer | Terrain already has its own splat/texture work (terrain.gd/world_visuals); swapping shaders is a terrain-lane decision, not an asset drop-in. |
| Merging Meshes (CC0) | Reject | Editor-only tool; our scatter is already MultiMesh-batched at runtime. No runtime value. (Not found under that name in the 4.3 Asset Library; store has Static Mesh Merger instead.) |
| Quaternius' Simple Nature pack (Asset Library #1819, Lopano) | Reject packaging | Listed **GPLv3** — the packaging, not Quaternius' models. Used the official CC0 MegaKit from the Godot Asset Store instead. |
| Crypt & Graveyard Props Kit (lemonhall) | Defer | Licence verified MIT on the store page (code + generated textures), so it *is* usable — but no graveyard/crypt zone exists in the game yet. Pull it when a floor needs one. |
| Realistic Shoreline Waves | Reject | Forward+/desktop-GPU oriented; Compatibility + UHD risk, and no shoreline gameplay. (Store "Waves" by reboot16 is MIT/CC0 but same fit problem.) |
| EmacE assets (e.g. Low Poly Cemetery Tomb Pack) | Reject | Custom licence: free for personal/commercial use but **redistribution as standalone files prohibited** — incompatible with committing assets to the (public) repo. Verified on store page. |
| Free Fire VFX | Reject | Custom EULA, no redistribution — same repo problem. Existing Kenney CC0 particle VFX already covers spells. |

## Coordinator hooks (main.gd / world_visuals.gd — not edited by this lane)

```gdscript
const EXT = preload("res://scripts/external_assets.gd")
```

1. **Forest** — main.gd:568 `WV.scatter_forest(...)` (density 0.85).
   Either swap zones to Quaternius, or mix at reduced density (UHD prim
   budget — do not run both at full density in the same disc):
   ```gdscript
   colliders.append_array(EXT.scatter_nature(self, Vector3.ZERO,
       WORLD_RADIUS - 4.0, 43, 0.45, avoid))
   EXT.scatter_undergrowth(self, Vector3.ZERO, WORLD_RADIUS - 6.0, 600, 21, avoid)
   EXT.scatter_mushrooms(self, Vector3.ZERO, WORLD_RADIUS - 8.0, 140, 23, false, avoid)
   EXT.twisted_tree(self, Vector3(-38, 0, 34), 0.8, 0.6)  # hero, cf. WV.hero_tree :574
   ```
   Note scale semantics differ: Quaternius models are real-world size,
   so `smin/smax` in `EXT.NATURE_SPECIES` are multipliers (~0.9–1.4),
   not absolute heights like world_visuals `SPECIES`. All scatter
   helpers accept an optional `height_fn: Callable(x, z) -> y` for
   terrain-height placement; default is flat `centre.y`.
   Cave glow fungi: `EXT.scatter_mushrooms(self, cave_pos, 12.0, 60, 29, true)`.
2. **Grass** — ONE system: SimpleGrassTextured tufts placed by
   `scripts/grass_chunks.gd` (patchy + slope-aspect recipe, 32 m
   chunks, LOD rings). Single budget `GrassChunks.MAX_TUFTS` = 6,600
   placed (UHD ceiling ≲7,000); build() clamps any request to it.
   Palette albedo per floor: `GRASS_ALBEDO_VERDANT/AMBER/FROST`.
   The old shader kit tufts (`WV.grass_field`) no longer scatter as
   a second meadow layer. Whole-field helper (not used by main):
   ```gdscript
   EXT.textured_grass_field(self, Vector3.ZERO, WORLD_RADIUS - 3.0, 4000, 7,
       [Rect2(-3.4, -80, 6.8, 130), {"pos": Vector3(0, 0, 16), "radius": 9.0}])
   ```
   No project.godot change needed. If the editor plugin is ever enabled
   for painting, it writes `shader_globals/sgt_*` itself and the
   helper's runtime registration steps aside automatically.
3. **Sky** — main.gd:460–490 builds ProceduralSkyMaterial and
   `_update_day_night` drives `sky_material` colours. Flowing Sky is
   **not** a silent drop-in there: either (a) use it on floor-theme /
   fixed-time scenes via `EXT.apply_flowing_sky(env, self)`, or
   (b) in `_update_day_night`, also set the flow material's
   `sky_color` uniform from the day/dusk tint so the panorama darkens
   with the cycle (stars/moon nodes unaffected). Coordinator's call.

## Verification

- `godot --headless --path . --import` — clean, zero warnings on
  repeat import. (First import emitted one harmless
  `Ignoring face with non-finite normal in LOD generation` from a model
  import; not repeated.)
- `godot --headless --path . res://tests/external_assets_test.tscn` —
  **52 passed, 0 failed**, zero warnings. Two
  `mesh_get_surface_count: Parameter "m" is null` errors at exit are
  headless dummy-renderer only (absent under Xvfb/real GL).
- Xvfb 1280×720 run with `-- --shots` — 52/52, no shader errors,
  before/after PNGs saved; visually inspected (trees, green bushes,
  mushrooms, grass, drifting-cloud sky all render; red TwistedTree is
  the intended autumn hero).
- Draw calls in test scene: 38 MultiMesh batches / 4,196 instances for
  the full scatter set. Caps in helpers: trees ≤240, undergrowth
  ≤1500, mushrooms ≤800, grass ≤6000.

## Kavex GameDev-Resources sweep (2026-12-20)

Source list: https://github.com/kavex/gamedev-resources (archived list;
every asset source in its Assets sections evaluated, licence checked
per item before download). Integrated subset in `assets/kavex/`
(119 files, ~9.1 MB) + registry `scripts/kavex_assets.gd`
(`K.spawn(path, target_height)`, `K.icon(name)`), test
`tests/kavex_assets_test.tscn` 117 PASS headless Godot 4.3.
Full per-file credits: `assets/kavex/CREDITS-*.md`.

| Kavex source | Verdict | Integrated |
|---|---|---|
| game-icons.net | CC BY 3.0, credit in CREDITS-icons-textures.md | 32 skill/item SVG icons (Lorc/Delapouite/Skoll) |
| Polyhaven | CC0 | 4 PBR texture sets 512px (grass/cliff/cedar/snow); HDR sky + realistic models rejected (size/style) |
| ambientCG | CC0 verified | Not downloaded: 8-9 MB/set, Polyhaven covered gaps; safe later |
| Kenney | CC0 | Mini Characters/Dungeon + Castle catapult/tower/gate GLBs (town/nature already in game) |
| Poly Pizza | CC0 per model | NPC woman, 5 animals, dragon/goblin/giant/slime/bat/skeleton, weapons/armour, fireplace/inn/house/tower/windmill/props, rocks |
| OpenGameArt | CC0/CC-BY per item | Music/SFX/ambience selections below; blend-only models rejected |
| FreePD (mirror, site closed) | CC0 | Town + forest music (Kevin MacLeod) |
| Freesound | CC0 candidates exist | Not downloaded: login + 10-26 MB wav; OGA covered |
| GameSounds/Kavex | GPL-3.0 | Rejected: copyleft vs MIT repo |
| Octave UI | No hosting | Rejected: public repo = hosting |
| Musopen | Mixed/NC/ND | Rejected |
| PlainTextures | No redistribution | Rejected |
| Matcaps | No licence/provenance | Rejected |
| PBRPX | Licence unverifiable on site | Rejected |
| OpenClipart | CC0 | Skipped: style/provenance inconsistent |
| Reiner's Tilesets | Custom, no re-hosting | Rejected |
| Blender models/Blendkit | Royalty-free, no redistribution | Rejected |
| Sketchfab/CGTextures/LotPixel/GameDevMarket/Vecteezy/TimeFantasy/Oryx/GameartGuppy/Soundrangers/PacDV/FreeSFX/SpriteLib/420 icons/2D UI pack | Paid, limited, custom or style-mismatch | Not integrated; check licence per item before any future use |

Audio integrated: town/forest music, forest-yellow-witch loop
(CC-BY 4.0), water stream ambience (CC-BY 3.0), chest open
(CC-BY 3.0), levelup/coin/magic/sword SFX (CC0). Attribution lines
in `assets/kavex/CREDITS-audio.md` must ship in game credits.
Scale caveat: model native sizes vary; always spawn via
`K.spawn(path, target_height)`. Kenney GLBs need their sibling
`Textures/colormap.png` (kept per kit).
