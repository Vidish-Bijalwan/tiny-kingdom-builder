# Hero model evaluation (21 Dec 2026)

Goal: replace KayKit chibi hero with free licence-checked anime-proportion
rigged model in creator/select/in-game. No pasted images.

## Candidates checked (rendered in Godot 4.3, eyeballed)

1. **Broadside 2037 anime characters** — CC0 1.0, 67-bone humanoid,
   ~10k tris, VRM/GLB. Rendered Sterling #5754, Virgil #43, Perseus
   #3016, Dashiell #6947, Mirror #681, Torm #223.
   - Anime proportions: yes. Animations: **none** (T-pose only).
   - Outfits: modern streetwear (hoodies/sneakers) — wrong world.
   - Verdict: cannot replace in-game hero (no locomotion/combat clips,
     outfit mismatch). Not shipped.
   - Source: https://broadside2037.itch.io/free-3d-anime-characters
2. **Quaternius Knight Golden Female** — CC0 1.0 (embedded in GLB),
   rigged, 11 clips (Idle/Walk/Punch/Shoot...), 216 KB.
   - Shipped as candidate proof: `assets/characters/anime/KnightGoldenFemale.glb`
     (meshopt/quantization decoded with gltf-transform so Godot imports it).
   - Proportions: still big-headed low-poly; no run/sword-attack clips.
   - Verdict: not better than KayKit (76 clips). Kept as evaluated
     candidate, not wired as hero.
3. **Mint anime knight/swordsman GLBs** — CC0, fantasy outfit, but
   static (no rig/animations). Cannot animate without a rigging pass.
4. Paid packs (chibi eastern fighters etc.) — excluded, free only.

## Decision (best feasible now)

Keep KayKit real 3D model + 76 animations; push proportions on the
real model (`scripts/scale_config.gd`): slender body scale
(0.72, 1.18, 0.72) + head-bone shrink 0.62, applied in creator/select
preview (`dive_intro.gd`) and in-game player (`main.gd`).
Hair/helmet on the head bone inherits the shrink.

Honest gap: still not concept-level anime. Real unlock = a rigged
fantasy-anime model with locomotion/combat clips (commission, VRoid
export with licence check, or rigging the Mint static mesh +
retargeting KayKit clips in Blender).
