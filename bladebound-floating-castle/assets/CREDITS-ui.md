# UI credits — Lane 2 (fonts)

All fonts are licensed under the **SIL Open Font License 1.1 (OFL)**.
Full licence texts ship beside the TTFs in `assets/fonts/` and must stay
with the fonts in any redistribution. OFL permits bundling/embedding in
the game (including commercial) provided the fonts are not sold on their
own and copyright/licence notices are kept.

| Font | File(s) | Role | Source (downloaded 2026-12-19) | Licence file |
|---|---|---|---|---|
| Cinzel (variable, wght 400–900) | `assets/fonts/Cinzel.ttf` | Display serif: titles, cartouche, banners, region names | https://raw.githubusercontent.com/google/fonts/main/ofl/cinzel/Cinzel%5Bwght%5D.ttf (Google Fonts repo) | `assets/fonts/OFL-Cinzel.txt` — © 2020 The Cinzel Project Authors |
| IM Fell English + Italic | `assets/fonts/IMFellEnglish-Regular.ttf`, `IMFellEnglish-Italic.ttf` | Aged-print serif: map settlement labels, flavour text | https://raw.githubusercontent.com/google/fonts/main/ofl/imfellenglish/IMFeENrm28P.ttf and `IMFeENit28P.ttf` (renamed on download; Reserved Font Name "IM FELL" — font itself unmodified) | `assets/fonts/OFL-IMFellEnglish.txt` — © 2010 Igino Marini |
| Alegreya Sans + Bold | `assets/fonts/AlegreyaSans-Regular.ttf`, `AlegreyaSans-Bold.ttf` | Clean body sans: HUD, settings, tooltips | https://raw.githubusercontent.com/google/fonts/main/ofl/alegreyasans/AlegreyaSans-Regular.ttf / `-Bold.ttf` | `assets/fonts/OFL-AlegreyaSans.txt` — © 2013 The Alegreya Sans Project Authors |

SHA-256 (as downloaded):
- Cinzel.ttf `f4d83d34d1f6c741193e4acf4b3dff9531e5a67b6aa65228d00a7db72a4e0f34`
- IMFellEnglish-Regular.ttf `fe9705bbde51af802719246d4608d08d37bde956ab99d9a590da996a5221a24c`
- IMFellEnglish-Italic.ttf `47cd75dce54b1f2e0831359d22d5e688f519d68ae45706b664fd310fd0e3ccf7`
- AlegreyaSans-Regular.ttf `8fab634196007afca839f1e5a6fb300976daff55d8528b590ef032f01b14ea10`
- AlegreyaSans-Bold.ttf `a3055a1893759bdbd7504bb22abc583769e7974c49353176eac0b03792c9fb8e`

No other third-party UI assets were added this lane: panels, ornaments,
map glyphs and icons are procedural code (`scripts/ui_kit.gd`,
`scripts/map_canvas.gd`, `scripts/crosshair.gd`).

Lane 7 ancient-fantasy redesign (2026-12-19): no new third-party
assets. Parchment/leather/wood/bronze panel, plaque and slot textures
are procedural (FastNoiseLite + pixel shading in `scripts/ui_kit.gd`,
cached once; `scripts/ancient_style_box.gd` 9-slices them). Ornaments
(ribbons, wax seals, medallions, compass ring, segmented bars) are
original vector drawing code inspired by the reference batches in
`references/` — no reference artwork is copied or shipped.
