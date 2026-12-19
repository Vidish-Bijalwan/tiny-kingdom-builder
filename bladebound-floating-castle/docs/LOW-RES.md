# LOW-RES lane — audit + fixes (2026-12-20)

Complaint: "many things feel low res". Audit at 1920x1080 (base viewport
1280x720, stretch `canvas_items`/`expand` — 3D already renders at native
window resolution, verified: screenshot is 1920x1080; the softness was
textures + no AA + UI, not render resolution).

## Audit findings (before)

| Surface | Before | Problem |
|---|---|---|
| MSAA / FXAA | off / off (Medium preset msaa=0) | aliased roofs, fountain, foliage edges |
| Anisotropic filtering | project default enum 2 = 4x | ground/path blur at grazing angles |
| Mipmap bias | 0 | distant ground over-blurred |
| Hero textures (grass/dirt/cobble/wood/stone/shingle) | 512 JPG q0.88, normals 256 | blurry at close range / 1080p |
| gravel / mud / leaf_cards | 256 (gravel/mud painted at runtime) | mushy banks, leaf cards |
| Other world textures | 512, normals 256 | ok-ish, kept |
| Model atlases (KayKit/Kenney/characters) | 1024 | fine, untouched |
| UI panel / plaque / slot textures | 192 / 192x72 / 96, 9-sliced | centre field stretched ~5x on wide panels |
| Fonts | oversampling 0 (auto=1x), no mipmaps | authored 1280, canvas-scaled 1.5x at 1920 = soft text |
| Sun shadow | 2048, blur 1.35, 100 m, 2 splits | soft/washed shadow edges |
| LOD visibility ends | small detail 70 m, merged 95/150/205 m | detail pop-out |
| Render scale / FSR | none (scale 1, bilinear) | Low preset had no resolution lever |

## Fixes

- `project.godot` (= Medium preset, so boot needs no apply call):
  MSAA 3D 2x, FXAA off, anisotropic 8x (enum 3), mipmap bias -0.25,
  scaling_3d 1.0/bilinear/FSR sharpness 0.2, directional shadow 2048 +
  soft filter quality 2, positional atlas 4096 + soft quality 2.
- `world_visuals.gd` painters: hero kinds 1024, gravel/mud/leaf_cards
  512 (`HERO_TEX_SIZE`/`TEX_SIZE`, `_paint_kind()` dispatch shared by
  `texture()` fallback and `export_textures()`). Noise freq scaled by
  512/size (authored world feature size preserved) + fbm octaves 4->6
  for genuine micro detail; stamp counts area-scaled (density preserved
  at any size); cobble/dirt micro-grit; Sobel normal strength scales
  with size; export JPG q0.92, normals at half albedo (512 hero / 256
  standard). Shipped textures regenerated (`assets/textures/`, now
  incl. gravel/mud + normals; 5.0 MB total, was ~1.9 MB).
- Shadow blur 1.35 -> 1.0 (both sun setups). LOD ends: small detail
  70->90 m, mid 110->130 m, merged interior/small/large
  95/150/205 -> 110/170/230 m.
- `ui_kit.gd`: font oversampling 2.0 + mipmaps (duplicated FontFile in
  `_load_font`, title FontVariation inherits); panel 384, plaque
  384x144, slot 192 (geometry/margins unchanged, blotch/grain feature
  scale preserved, fine grain at full res).

## Quality presets (i3 / Intel UHD / 8 GB, 1920x1080, Compatibility)

Data in `UiKit.AutoQuality.settings()`; viewport knobs applied by
`apply_to_viewport()` (MSAA, FXAA, render scale + FSR1 when <1,
FSR sharpness, mipmap bias, directional/positional shadow atlas size).
`aniso` is data only — project setting, needs restart to change.

| Preset | MSAA | FXAA | Render scale | Mip bias | Shadow | Aniso |
|---|---|---|---|---|---|---|
| Low | off | on | 0.85 FSR1 | 0 | off/1024 | 2x |
| Balanced | off | on | 0.92 FSR1 | -0.15 | 2048 | 4x |
| Medium (default) | 2x | off | 1.0 | -0.25 | 2048 | 8x |
| High | 4x | off | 1.0 | -0.5 | 4096 | 16x |

## Coordinator hook (main.gd — NOT done in this lane)

Manual preset changes currently never apply viewport knobs:
`_on_setting_changed("quality")` calls `auto_quality.set_preset(...)`,
but `apply_to_viewport()` only runs when `sample()` returns true
(auto changes only; manual presets disable the tuner). Fix in main.gd:

```gdscript
"quality":
    auto_quality.set_preset(str(value).to_lower())
    auto_quality.apply_to_viewport(get_viewport())
    if sun_light:
        var q := auto_quality.settings()
        sun_light.shadow_enabled = bool(q.get("shadow_enabled", true))
```

Also apply once after loading saved settings at boot if the saved
quality is not Medium. Note `_update_swarm` caps
`directional_shadow_max_distance` at `min(view_distance, 125)` while
`apply_environment` sets 100 — pick one owner.

## Verification

`tests/lowres_test.tscn` at 1920x1080: town / ground-close / UI shots +
audit + perf sample. Before: draws 1669, prims 1.60M (town).
llvmpipe frame ms are a relative proxy only, not UHD FPS.
