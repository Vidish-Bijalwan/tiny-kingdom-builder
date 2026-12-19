# Credits — world visuals (Lane 1, 2026-12-19)

## New downloads: none

No new models were downloaded for this lane. The project already contains
enough CC0 nature species (11 tree species + rocks + clouds + mushrooms);
the "candy" look came from flat saturated colours, cone grass tufts and
single-species scatter, not from missing models. Two download routes were
checked and rejected:

- Kenney.nl direct (Nature Kit): site returned HTTP 403 to this machine.
- Quaternius "Ultimate Stylized Nature" via a GitHub wrapper repo: the
  wrapper is MIT but the underlying model licence could not be verified
  from the repo itself, so it was not used (no unverified licences).

Everything below was already in the project with licence files beside it;
this lane only instances it better (MultiMesh per species, tint variation,
clumped forest distribution, undergrowth).

## Existing CC0 assets used by scripts/world_visuals.gd

| Asset | Author / pack | Licence | Evidence in repo |
|---|---|---|---|
| `assets/kaykit/nature/tree_single_A.gltf`, `tree_single_B.gltf`, `rock_single_A.gltf`, `cloud_big.gltf`, `cloud_small.gltf` | Kay Lousberg (KayKit) | CC0 1.0 | `assets/CREDITS-new-assets.md` |
| `assets/props/trees_A_medium/large.gltf`, `trees_B_medium/large.gltf` | Kay Lousberg (KayKit) | CC0 1.0 | `assets/CREDITS-new-assets.md` |
| `assets/floor2/kenney-nature-kit/tree_pineTallA.glb`, `tree_pineRoundA.glb`, `tree_default_fall.glb`, `tree_oak_fall.glb`, `mushroom_redTall.glb`, `rock_tallA.glb` | Kenney, Nature Kit 2.1 | CC0 1.0 | `assets/floor2/kenney-nature-kit/LICENSE-Kenney-Nature-Kit.txt` |
| `assets/floor2/kaykit-halloween-bits/tree_dead_large.gltf` | Kay Lousberg (KayKit) | CC0 1.0 | `assets/CREDITS-new-assets.md` |

CC0 1.0 = public domain: free for personal, educational and commercial
use, no attribution required. No CC-BY, NC, ND or ripped assets are used.

## Procedural textures (original, generated in code)

All surface textures are generated at runtime by
`scripts/world_visuals.gd` (FastNoiseLite + painted detail, seamless,
mipmapped): grass, dirt path, cobblestone, plaster, stone blocks, wood
planks, roof shingles, rock, sand, bark, leaves (opaque + alpha-card),
thatch, soft particle sprite. Normal maps are derived from the albedo in
code. `WV.export_textures()` can write PNG copies to `assets/textures/`
for inspection; the game does not need the files.
