# Modular Village Pack — licence note

- Pack: **Modular Village Pack** by **Keith at Fertile Soil Productions**
- Source page: https://fertile-soil-productions.itch.io/modular-village-pack
- Downloaded: 2026-12-19, via the itch.io free-download flow
  ("Name your own price" → "No thanks, just take me to the downloads"),
  file `modular_village_collection.zip` (860 kB, upload id 1039038, game id 298521).
  No payment, no login, no paywall bypass.
- Licence evidence (quoted from the pack page's info table, verified 2026-12-19):

  > Asset license: **Creative Commons Zero v1.0 Universal**
  > (https://itch.io/game-assets/assets-cc0)

  CC0 1.0 Universal: https://creativecommons.org/publicdomain/zero/1.0/
  — free to use in personal, educational and commercial projects; attribution not required.

## What is in this folder

A curated subset (80 `.obj` files + the shared `Materials_Modular_Village.mtl`,
~4.0 MB) of the 155-model pack: stucco/stone wall, doorway and window pieces,
straight/convex roof pieces + chimneys, market-stall canopy pieces, barrels,
crates, carts, well, street lamp, ladder, hay, boat, waterwheel + flume,
wall door/lamp/sign/bell/windmill props, wood posts/railings/ropes, floors/steps.

Notes for integration:
- Every `.obj` references `mtllib Materials_Modular_Village.mtl` (flat colours,
  no textures), so the `.mtl` must stay in this same folder. Godot 4 imports
  `.obj` + `.mtl` materials directly.
- The pack has **no bridge, no trees and no fence pieces** (wood railing/rope
  pieces are the closest fence proxy); market stalls are the `Canopy_*` pieces
  (assemble over posts/beams). Scale is modular/block-based — verify against
  character height on import.
