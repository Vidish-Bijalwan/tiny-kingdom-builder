# Lane B 3D models — CREDITS (Kavex sources, Bladebound gaps)

Staged 2026-12-20. **82 GLB files** (42 Poly Pizza + 40 Kenney) + 4 Kenney `Textures/colormap.png`. GLB+texture bytes before this file: **7,903,301 B (7.90 MB decimal / 7.54 MiB)** — under the 8 MB cap either way. Game repo NOT touched.

## Licence verdict
- **Every staged file is CC0 1.0** (public-domain dedication): redistribution, modification and commercial use allowed, no attribution legally required. Credit lines below are courtesy + provenance.
- Poly Pizza: licence read per-model from the model page data on 2026-12-20 (field `Licence`), not assumed from the site. Only CC0/CC-BY models were considered; the final cut happened to be all CC0.
- Kenney: each kit zip contains `License.txt` stating "License: (Creative Commons Zero, CC0)"; kit pages also state CC0. Verified in-zip for Fantasy Town Kit 2.0, Nature Kit 2.1, Castle Kit 2.0, Mini Characters 2.0, Mini Dungeon 2.0.
- Suggested in-game credit: `3D models: Quaternius (CC0), Kay Lousberg / KayKit (CC0), Kenney (CC0) via Poly Pizza / kenney.nl`.

## Godot 4 / Compatibility notes (read before integrating)
- All files are binary glTF 2.0 `.glb`, no `extensionsRequired`, no external buffers. Poly Pizza GLBs are self-contained (embedded/no textures, mostly vertex/material colours).
- **Kenney GLBs reference external `Textures/colormap.png`** (one palette per kit, all different). They are staged per-kit under `kenney/<kit>/Textures/` — copy the whole kit folder, or the models import uncoloured. Nature Kit GLBs have no external texture reference.
- **Scale is NOT consistent across sources — normalize per model in Godot.** Dims below are the raw GLB world AABB (node transforms applied, skin bind pose). Quaternius-via-Poly-Pizza skinned models report oversized bind-pose AABBs (e.g. cow 9.17 m long, skeleton 5.09 m tall, woman_dress 4.69 m tall vs farmer a sane 1.86 m); measure the rendered/skinned AABB in-engine and rescale to target height. Static props also vary (house 0.89 m vs fantasy_inn 4.02 m vs bonfire 0.41 m).
- Kenney kits are internally consistent on a ~1-unit tile grid but small vs a 1.8 m human: characters 0.67-0.82 m tall, stalls 1.24 m, town trees 2.41-2.75 m — expect roughly x2.2-x2.5 to sit beside KayKit/Quaternius humans. Some Kenney pivots are offset (banner/chimney/fence-gate sit at tile edge; windmill/watermill are rotor/wheel parts only, centred on origin, not whole buildings).
- Poly Pizza `Animated` flags are unreliable (sheep/cow/pig flagged static but contain Idle/Jump/Walk animations; chicken has 9). Animation column below is parsed from the actual GLB.
- Farmer GLB contains 4 skins / duplicate armature sets (5,476 tris parsed vs 3,716 listed on Poly Pizza) — check for duplicate body meshes on import and hide extras if present.
- Not Godot-import-tested in this lane (no Godot/Blender binary on the VM); validated by glTF parsing: header, JSON chunk, meshes/skins/animations, external-reference audit. First integration step should be an import pass in Godot 4 Compatibility.
- Shared Kenney character animation set (32, knight/zombie/human/orc): static, idle, walk, sprint, jump, fall, crouch, sit, drive, die, pick-up, emote-yes, emote-no, holding-right/left/both, holding-right/left/both-shoot, attack-melee-right/left, attack-kick-right/left, interact-right/left, wheelchair-sit/look-left/look-right/move-forward/move-back/move-left/move-right.

## NPC townsfolk

| File | Model | Author | Licence | Source URL | Size KB | Raw dims m (x×y×z) | Tris (parsed) | Skin/joints | Animations |
|---|---|---|---|---|---:|---|---:|---|---|
| `npc/farmer.glb` | Farmer | Quaternius | CC0 1.0 | https://poly.pizza/m/7pn3R6hPvE | 1338 | 1.68 x 1.86 x 0.40 | 5476 | 4 skin(s) [62, 62, 62, 62] | Death, Gun_Shoot, HitRecieve, HitRecieve_2, Idle, Idle_Gun, Idle_Gun_Pointing, Idle_Gun_Shoot, Idle_Neutral, Idle_Sword, Interact, Kick_Left, Kick_Right, Punch_Left, Punch_Right, Roll, Run, Run_Back, Run_Left, Run_Right, Run_Shoot, Sword_Slash, Walk, Wave |
| `npc/woman_dress.glb` | Woman in Dress | Quaternius | CC0 1.0 | https://poly.pizza/m/zMyPlQXBzq | 470 | 5.03 x 4.69 x 1.31 | 1786 | 1 skin(s) [31] | Female_Clapping, Female_Death, Female_Idle, Female_Jump, Female_Punch, Female_Run, Female_RunningJump, Female_Sitting, Female_Standing, Female_SwordSlash, Female_Walk |
| `kenney/mini-characters/kenney_character_knight.glb` | Mini Characters: `character-knight.glb` (npc) | Kenney | CC0 1.0 | https://kenney.nl/assets/mini-characters | 252 | 0.77 x 0.81 x 0.48 | 780 | 2 skin(s) [7, 7] | 32 (shared Kenney set, see Notes) |
| `kenney/mini-dungeon/kenney_dungeon_human.glb` | Mini Dungeon: `character-human.glb` (npc) | Kenney | CC0 1.0 | https://kenney.nl/assets/mini-dungeon | 212 | 0.78 x 0.76 x 0.36 | 465 | 2 skin(s) [7, 7] | 32 (shared Kenney set, see Notes) |

## Animals

| File | Model | Author | Licence | Source URL | Size KB | Raw dims m (x×y×z) | Tris (parsed) | Skin/joints | Animations |
|---|---|---|---|---|---:|---|---:|---|---|
| `animals/sheep.glb` | Sheep | Quaternius | CC0 1.0 | https://poly.pizza/m/C39AUXUUes | 153 | 2.22 x 4.36 x 5.92 | 610 | 1 skin(s) [24] | Idle, Jump |
| `animals/cow.glb` | Cow | Quaternius | CC0 1.0 | https://poly.pizza/m/5XSc2Fka3F | 323 | 2.25 x 5.15 x 9.17 | 796 | 1 skin(s) [28] | Death, Idle, Jump, Run, Walk, WalkSlow |
| `animals/chicken.glb` | Chicken | Quaternius | CC0 1.0 | https://poly.pizza/m/ineV9pU5VL | 136 | 2.35 x 2.35 x 2.10 | 2904 | 1 skin(s) [4] | Bite_Front, Dance, Death, HitRecieve, Idle, Jump, No, Walk, Yes |
| `animals/pig.glb` | Pig | Quaternius | CC0 1.0 | https://poly.pizza/m/TNvG3QUFlp | 155 | 3.31 x 4.59 x 9.78 | 562 | 1 skin(s) [24] | Idle, Jump |
| `animals/dog.glb` | Dog | Quaternius | CC0 1.0 | https://poly.pizza/m/2kUk0QqpCg | 289 | 0.95 x 1.90 x 2.10 | 3604 | 1 skin(s) [16] | Death, Headbutt, Idle, Idle_Eating, Jump_Loop, Jump_Start, Run, Walk |

## Boss / monsters (distinct skeletons)

| File | Model | Author | Licence | Source URL | Size KB | Raw dims m (x×y×z) | Tris (parsed) | Skin/joints | Animations |
|---|---|---|---|---|---:|---|---:|---|---|
| `monsters/dragon_evolved.glb` | Dragon Evolved | Quaternius | CC0 1.0 | https://poly.pizza/m/LlwD0QNUPj | 425 | 5.47 x 2.86 x 2.42 | 7438 | 1 skin(s) [46] | Death, Fast_Flying, Flying_Idle, Headbutt, HitReact, No, Punch, Yes |
| `monsters/skeleton.glb` | Skeleton | Quaternius | CC0 1.0 | https://poly.pizza/m/wODZYCgX5Z | 174 | 4.61 x 5.09 x 1.33 | 1810 | 1 skin(s) [12] | Skeleton_Attack, Skeleton_Death, Skeleton_Idle, Skeleton_Running, Skeleton_Spawn |
| `monsters/goblin.glb` | Goblin | Quaternius | CC0 1.0 | https://poly.pizza/m/OdCOFSmEhl | 210 | 3.26 x 2.98 x 1.19 | 2912 | 1 skin(s) [12] | Attack, Death, HitRecieve, Idle, Jump, Run, Walk |
| `monsters/giant.glb` | Giant | Quaternius | CC0 1.0 | https://poly.pizza/m/BldaiPtyJa | 239 | 5.61 x 3.92 x 2.02 | 3812 | 1 skin(s) [12] | Attack, Death, HitRecieve, Idle, Jump, Run, Walk |
| `monsters/slime.glb` | Slime | Quaternius | CC0 1.0 | https://poly.pizza/m/LyjSUKHKnh | 170 | 2.54 x 1.95 x 3.06 | 1440 | 1 skin(s) [12] | Slime_Attack, Slime_Death, Slime_Idle, Slime_Walk |
| `monsters/bat.glb` | Bat | Quaternius | CC0 1.0 | https://poly.pizza/m/hNO9XvjlKa | 226 | 2.73 x 4.08 x 4.31 | 1046 | 1 skin(s) [23] | Bat_Attack, Bat_Attack2, Bat_Death, Bat_Flying, Bat_Hit |
| `kenney/mini-characters/kenney_character_zombie.glb` | Mini Characters: `character-zombie.glb` (monsters) | Kenney | CC0 1.0 | https://kenney.nl/assets/mini-characters | 234 | 0.77 x 0.67 x 0.34 | 703 | 2 skin(s) [7, 7] | 32 (shared Kenney set, see Notes) |
| `kenney/mini-dungeon/kenney_dungeon_orc.glb` | Mini Dungeon: `character-orc.glb` (monsters) | Kenney | CC0 1.0 | https://kenney.nl/assets/mini-dungeon | 194 | 0.78 x 0.78 x 0.33 | 374 | 2 skin(s) [7, 7] | 32 (shared Kenney set, see Notes) |

## Weapons & armour variants

| File | Model | Author | Licence | Source URL | Size KB | Raw dims m (x×y×z) | Tris (parsed) | Skin/joints | Animations |
|---|---|---|---|---|---:|---|---:|---|---|
| `weapons_armour/sword.glb` | Sword | Quaternius | CC0 1.0 | https://poly.pizza/m/9lLmH8Et4K | 46 | 0.53 x 2.30 x 0.12 | 872 | 0 skin(s)  | - |
| `weapons_armour/sword_b.glb` | Sword | Quaternius | CC0 1.0 | https://poly.pizza/m/ajOJ2NLz5m | 48 | 0.43 x 2.73 x 0.10 | 830 | 0 skin(s)  | - |
| `weapons_armour/dagger.glb` | Dagger | Quaternius | CC0 1.0 | https://poly.pizza/m/kSMpR711Y2 | 41 | 0.30 x 1.39 x 0.11 | 726 | 0 skin(s)  | - |
| `weapons_armour/axe_double.glb` | Axe Double | Quaternius | CC0 1.0 | https://poly.pizza/m/uHXdfMmO8g | 82 | 0.87 x 2.15 x 0.14 | 1556 | 0 skin(s)  | - |
| `weapons_armour/bow_wooden.glb` | Wooden Bow | Quaternius | CC0 1.0 | https://poly.pizza/m/QnpqjLSKFU | 38 | 0.53 x 1.97 x 0.09 | 660 | 0 skin(s)  | - |
| `weapons_armour/staff.glb` | Staff | Quaternius | CC0 1.0 | https://poly.pizza/m/PnGRvO4Lwd | 12 | 0.14 x 2.68 x 0.65 | 220 | 0 skin(s)  | - |
| `weapons_armour/shield.glb` | Shield | Quaternius | CC0 1.0 | https://poly.pizza/m/srN1KGAO7f | 61 | 2.00 x 2.56 x 0.60 | 1272 | 0 skin(s)  | - |
| `weapons_armour/shield_round.glb` | Shield Round | Quaternius | CC0 1.0 | https://poly.pizza/m/lWajrVXcnA | 59 | 2.00 x 2.00 x 0.60 | 1056 | 0 skin(s)  | - |
| `weapons_armour/shield_celtic_golden.glb` | Shield Celtic Golden | Quaternius | CC0 1.0 | https://poly.pizza/m/neNWPt8WAx | 46 | 2.10 x 4.28 x 1.41 | 832 | 0 skin(s)  | - |
| `weapons_armour/armor_metal.glb` | Armor Metal | Quaternius | CC0 1.0 | https://poly.pizza/m/TMUoxILh9w | 38 | 1.54 x 1.10 x 0.76 | 704 | 0 skin(s)  | - |
| `weapons_armour/armor_leather.glb` | Armor Leather | Quaternius | CC0 1.0 | https://poly.pizza/m/na9KfWiKN8 | 17 | 0.97 x 0.82 x 0.67 | 288 | 0 skin(s)  | - |
| `weapons_armour/armor_golden.glb` | Armor Golden | Quaternius | CC0 1.0 | https://poly.pizza/m/65ltdmlBcy | 56 | 1.54 x 1.20 x 0.76 | 1040 | 0 skin(s)  | - |
| `kenney/mini-characters/kenney_weapon_sword.glb` | Mini Characters: `weapon-sword.glb` (weapons_armour) | Kenney | CC0 1.0 | https://kenney.nl/assets/mini-characters | 9 | 0.23 x 0.45 x 0.11 | 80 | 0 skin(s)  | - |
| `kenney/mini-characters/kenney_weapon_bow.glb` | Mini Characters: `weapon-bow.glb` (weapons_armour) | Kenney | CC0 1.0 | https://kenney.nl/assets/mini-characters | 8 | 0.12 x 0.48 x 0.21 | 80 | 0 skin(s)  | - |
| `kenney/mini-characters/kenney_weapon_spear.glb` | Mini Characters: `weapon-spear.glb` (weapons_armour) | Kenney | CC0 1.0 | https://kenney.nl/assets/mini-characters | 7 | 0.15 x 0.60 x 0.12 | 58 | 0 skin(s)  | - |
| `kenney/mini-characters/kenney_shield_round.glb` | Mini Characters: `shield-round.glb` (weapons_armour) | Kenney | CC0 1.0 | https://kenney.nl/assets/mini-characters | 15 | 0.38 x 0.38 x 0.11 | 160 | 0 skin(s)  | - |

## Fireplace, buildings & props

| File | Model | Author | Licence | Source URL | Size KB | Raw dims m (x×y×z) | Tris (parsed) | Skin/joints | Animations |
|---|---|---|---|---|---:|---|---:|---|---|
| `props_buildings/fireplace.glb` | Fireplace | Quaternius | CC0 1.0 | https://poly.pizza/m/nzxZYIOCIr | 17 | 3.25 x 2.56 x 1.16 | 360 | 0 skin(s)  | - |
| `props_buildings/bonfire.glb` | Bonfire | Quaternius | CC0 1.0 | https://poly.pizza/m/Azj9hJwwwG | 29 | 0.41 x 0.11 x 0.36 | 602 | 0 skin(s)  | - |
| `props_buildings/house.glb` | House | Quaternius | CC0 1.0 | https://poly.pizza/m/oJJIRwv6Bo | 105 | 0.89 x 0.77 x 0.86 | 2336 | 0 skin(s)  | - |
| `props_buildings/fantasy_inn.glb` | Fantasy Inn | Quaternius | CC0 1.0 | https://poly.pizza/m/x3ZcGn3jr4 | 457 | 4.03 x 3.49 x 4.02 | 7756 | 0 skin(s)  | - |
| `props_buildings/market_stand.glb` | Market Stand | Quaternius | CC0 1.0 | https://poly.pizza/m/DGIM5HGISb | 83 | 0.95 x 1.05 x 1.19 | 1548 | 0 skin(s)  | - |
| `props_buildings/well.glb` | Well | Quaternius | CC0 1.0 | https://poly.pizza/m/QlqncKYxXb | 107 | 0.67 x 1.25 x 1.00 | 1870 | 0 skin(s)  | - |
| `props_buildings/guard_tower.glb` | Guard Tower | Quaternius | CC0 1.0 | https://poly.pizza/m/sbaM8I229r | 23 | 1.49 x 3.84 x 1.49 | 416 | 0 skin(s)  | - |
| `props_buildings/windmill.glb` | Windmill | Quaternius | CC0 1.0 | https://poly.pizza/m/WUbU1Nct2W | 123 | 1.34 x 1.61 x 0.94 | 1714 | 0 skin(s)  | - |
| `props_buildings/crate.glb` | Crate | Quaternius | CC0 1.0 | https://poly.pizza/m/3VGWnZPXmG | 34 | 0.82 x 0.82 x 0.82 | 784 | 0 skin(s)  | - |
| `props_buildings/lantern_kay.glb` | Lantern | Kay Lousberg | CC0 1.0 | https://poly.pizza/m/CtHBJ1ufeW | 28 | 0.64 x 0.93 x 0.64 | 264 | 0 skin(s)  | - |
| `props_buildings/post_lantern_kay.glb` | Post Lantern | Kay Lousberg | CC0 1.0 | https://poly.pizza/m/ZSQ65S4lEu | 42 | 0.64 x 3.30 x 1.57 | 568 | 0 skin(s)  | - |
| `props_buildings/torch.glb` | Torch | Quaternius | CC0 1.0 | https://poly.pizza/m/Gq38E7hFZw | 22 | 0.28 x 1.15 x 0.44 | 386 | 0 skin(s)  | - |
| `props_buildings/fence.glb` | Fence | Quaternius | CC0 1.0 | https://poly.pizza/m/e02PFKKhbr | 10 | 5.89 x 1.10 x 0.17 | 188 | 0 skin(s)  | - |
| `kenney/fantasy-town-kit/kenney_stall_red.glb` | Fantasy Town Kit: `stall-red.glb` (props_buildings) | Kenney | CC0 1.0 | https://kenney.nl/assets/fantasy-town-kit | 23 | 1.00 x 1.24 x 1.00 | 270 | 0 skin(s)  | - |
| `kenney/fantasy-town-kit/kenney_stall_green.glb` | Fantasy Town Kit: `stall-green.glb` (props_buildings) | Kenney | CC0 1.0 | https://kenney.nl/assets/fantasy-town-kit | 26 | 1.00 x 1.24 x 1.00 | 322 | 0 skin(s)  | - |
| `kenney/fantasy-town-kit/kenney_cart.glb` | Fantasy Town Kit: `cart.glb` (props_buildings) | Kenney | CC0 1.0 | https://kenney.nl/assets/fantasy-town-kit | 51 | 0.89 x 0.54 x 1.34 | 608 | 0 skin(s)  | - |
| `kenney/fantasy-town-kit/kenney_lantern.glb` | Fantasy Town Kit: `lantern.glb` (props_buildings) | Kenney | CC0 1.0 | https://kenney.nl/assets/fantasy-town-kit | 14 | 0.22 x 1.56 x 0.22 | 158 | 0 skin(s)  | - |
| `kenney/fantasy-town-kit/kenney_banner_red.glb` | Fantasy Town Kit: `banner-red.glb` (props_buildings) | Kenney | CC0 1.0 | https://kenney.nl/assets/fantasy-town-kit | 9 | 0.05 x 0.84 x 0.50 | 98 | 0 skin(s)  | - |
| `kenney/fantasy-town-kit/kenney_fence_gate.glb` | Fantasy Town Kit: `fence-gate.glb` (props_buildings) | Kenney | CC0 1.0 | https://kenney.nl/assets/fantasy-town-kit | 45 | 0.07 x 0.38 x 1.00 | 560 | 0 skin(s)  | - |
| `kenney/fantasy-town-kit/kenney_windmill.glb` | Fantasy Town Kit: `windmill.glb` (props_buildings) | Kenney | CC0 1.0 | https://kenney.nl/assets/fantasy-town-kit | 69 | 0.47 x 3.11 x 3.11 | 732 | 0 skin(s)  | - |
| `kenney/fantasy-town-kit/kenney_watermill.glb` | Fantasy Town Kit: `watermill.glb` (props_buildings) | Kenney | CC0 1.0 | https://kenney.nl/assets/fantasy-town-kit | 52 | 0.85 x 1.80 x 1.80 | 600 | 0 skin(s)  | - |
| `kenney/fantasy-town-kit/kenney_chimney.glb` | Fantasy Town Kit: `chimney.glb` (props_buildings) | Kenney | CC0 1.0 | https://kenney.nl/assets/fantasy-town-kit | 4 | 0.21 x 1.00 x 0.34 | 32 | 0 skin(s)  | - |
| `kenney/nature-kit/kenney_campfire_stones.glb` | Nature Kit: `campfire_stones.glb` (props_buildings) | Kenney | CC0 1.0 | https://kenney.nl/assets/nature-kit | 16 | 0.54 x 0.08 x 0.52 | 264 | 0 skin(s)  | - |
| `kenney/nature-kit/kenney_tent_open.glb` | Nature Kit: `tent_detailedOpen.glb` (props_buildings) | Kenney | CC0 1.0 | https://kenney.nl/assets/nature-kit | 14 | 0.88 x 0.56 x 0.67 | 232 | 0 skin(s)  | - |
| `kenney/nature-kit/kenney_bridge_wood.glb` | Nature Kit: `bridge_wood.glb` (props_buildings) | Kenney | CC0 1.0 | https://kenney.nl/assets/nature-kit | 15 | 1.04 x 0.40 x 1.04 | 220 | 0 skin(s)  | - |
| `kenney/castle-kit/kenney_castle_tower_square.glb` | Castle Kit: `tower-square.glb` (props_buildings) | Kenney | CC0 1.0 | https://kenney.nl/assets/castle-kit | 16 | 1.00 x 1.31 x 1.00 | 176 | 0 skin(s)  | - |
| `kenney/castle-kit/kenney_castle_gate.glb` | Castle Kit: `gate.glb` (props_buildings) | Kenney | CC0 1.0 | https://kenney.nl/assets/castle-kit | 13 | 0.15 x 0.91 x 0.66 | 146 | 0 skin(s)  | - |
| `kenney/castle-kit/kenney_castle_flag_banner.glb` | Castle Kit: `flag-banner-long.glb` (props_buildings) | Kenney | CC0 1.0 | https://kenney.nl/assets/castle-kit | 6 | 0.04 x 2.17 x 0.63 | 68 | 0 skin(s)  | - |
| `kenney/castle-kit/kenney_siege_catapult.glb` | Castle Kit: `siege-catapult.glb` (props_buildings) | Kenney | CC0 1.0 | https://kenney.nl/assets/castle-kit | 84 | 1.74 x 1.33 x 1.21 | 928 | 0 skin(s)  | - |
| `kenney/mini-dungeon/kenney_dungeon_chest.glb` | Mini Dungeon: `chest.glb` (props_buildings) | Kenney | CC0 1.0 | https://kenney.nl/assets/mini-dungeon | 33 | 0.50 x 0.45 x 0.50 | 288 | 0 skin(s)  | open, close, open-close |
| `kenney/mini-dungeon/kenney_dungeon_barrel.glb` | Mini Dungeon: `barrel.glb` (props_buildings) | Kenney | CC0 1.0 | https://kenney.nl/assets/mini-dungeon | 13 | 0.52 x 0.48 x 0.52 | 148 | 0 skin(s)  | - |
| `kenney/mini-dungeon/kenney_dungeon_potion.glb` | Mini Dungeon: `potion.glb` (props_buildings) | Kenney | CC0 1.0 | https://kenney.nl/assets/mini-dungeon | 12 | 0.33 x 0.40 x 0.33 | 120 | 0 skin(s)  | - |

## Trees / rocks / nature

| File | Model | Author | Licence | Source URL | Size KB | Raw dims m (x×y×z) | Tris (parsed) | Skin/joints | Animations |
|---|---|---|---|---|---:|---|---:|---|---|
| `nature/rock.glb` | Rock | Quaternius | CC0 1.0 | https://poly.pizza/m/RtLRqYjfMs | 29 | 0.62 x 0.57 x 0.70 | 632 | 0 skin(s)  | - |
| `nature/rocks.glb` | Rocks | Quaternius | CC0 1.0 | https://poly.pizza/m/OQvi8PIZ40 | 5 | 0.30 x 0.08 x 0.26 | 84 | 0 skin(s)  | - |
| `nature/rock_large.glb` | Rock Large | Quaternius | CC0 1.0 | https://poly.pizza/m/54jZKTAt5p | 18 | 7.67 x 3.29 x 7.33 | 222 | 0 skin(s)  | - |
| `nature/mushroom.glb` | Mushroom | Quaternius | CC0 1.0 | https://poly.pizza/m/db1tjMhmiA | 10 | 0.71 x 0.70 x 0.69 | 138 | 0 skin(s)  | - |
| `kenney/fantasy-town-kit/kenney_town_tree.glb` | Fantasy Town Kit: `tree.glb` (nature) | Kenney | CC0 1.0 | https://kenney.nl/assets/fantasy-town-kit | 17 | 1.02 x 2.41 x 1.02 | 168 | 0 skin(s)  | - |
| `kenney/fantasy-town-kit/kenney_town_tree_high_round.glb` | Fantasy Town Kit: `tree-high-round.glb` (nature) | Kenney | CC0 1.0 | https://kenney.nl/assets/fantasy-town-kit | 12 | 1.02 x 2.75 x 1.02 | 126 | 0 skin(s)  | - |
| `kenney/fantasy-town-kit/kenney_town_rock_large.glb` | Fantasy Town Kit: `rock-large.glb` (nature) | Kenney | CC0 1.0 | https://kenney.nl/assets/fantasy-town-kit | 18 | 1.67 x 1.16 x 1.55 | 200 | 0 skin(s)  | - |
| `kenney/nature-kit/kenney_pine_tall_detailed.glb` | Nature Kit: `tree_pineTallA_detailed.glb` (nature) | Kenney | CC0 1.0 | https://kenney.nl/assets/nature-kit | 10 | 0.39 x 1.53 x 0.39 | 134 | 0 skin(s)  | - |
| `kenney/nature-kit/kenney_oak.glb` | Nature Kit: `tree_oak.glb` (nature) | Kenney | CC0 1.0 | https://kenney.nl/assets/nature-kit | 14 | 0.64 x 1.23 x 0.74 | 196 | 0 skin(s)  | - |
| `kenney/nature-kit/kenney_tree_cone.glb` | Nature Kit: `tree_cone.glb` (nature) | Kenney | CC0 1.0 | https://kenney.nl/assets/nature-kit | 10 | 0.53 x 1.43 x 0.53 | 132 | 0 skin(s)  | - |
| `kenney/nature-kit/kenney_tree_fall.glb` | Nature Kit: `tree_default_fall.glb` (nature) | Kenney | CC0 1.0 | https://kenney.nl/assets/nature-kit | 16 | 0.76 x 1.71 x 0.65 | 228 | 0 skin(s)  | - |
| `kenney/nature-kit/kenney_rock_large_a.glb` | Nature Kit: `rock_largeA.glb` (nature) | Kenney | CC0 1.0 | https://kenney.nl/assets/nature-kit | 7 | 0.79 x 0.26 x 1.01 | 80 | 0 skin(s)  | - |
| `kenney/nature-kit/kenney_rock_tall_a.glb` | Nature Kit: `rock_tallA.glb` (nature) | Kenney | CC0 1.0 | https://kenney.nl/assets/nature-kit | 11 | 0.98 x 1.00 x 0.68 | 136 | 0 skin(s)  | - |
| `kenney/nature-kit/kenney_bush_detailed.glb` | Nature Kit: `plant_bushDetailed.glb` (nature) | Kenney | CC0 1.0 | https://kenney.nl/assets/nature-kit | 9 | 0.60 x 0.36 x 0.60 | 104 | 0 skin(s)  | - |
| `kenney/nature-kit/kenney_mushroom_group.glb` | Nature Kit: `mushroom_redGroup.glb` (nature) | Kenney | CC0 1.0 | https://kenney.nl/assets/nature-kit | 14 | 0.27 x 0.25 x 0.25 | 144 | 0 skin(s)  | - |
| `kenney/nature-kit/kenney_grass_large.glb` | Nature Kit: `grass_large.glb` (nature) | Kenney | CC0 1.0 | https://kenney.nl/assets/nature-kit | 18 | 0.41 x 0.25 x 0.41 | 224 | 0 skin(s)  | - |
| `kenney/castle-kit/kenney_castle_rocks_large.glb` | Castle Kit: `rocks-large.glb` (nature) | Kenney | CC0 1.0 | https://kenney.nl/assets/castle-kit | 15 | 1.20 x 0.50 x 1.35 | 150 | 0 skin(s)  | - |

## Rejected / not staged (with reasons)

| Candidate | Source | Licence | Reason rejected |
|---|---|---|---|
| All Reiner Prokein models/tilesets | reinerstilesets.de | Custom freeware (not CC0/CC-BY) | Licence bars re-hosting raw files and requires credit for commercial use; fails the CC0/CC-BY-only + redistribution rule outright. Do not stage or commit these. |
| Blendkit (ex-BlenderKit) free models | blendkit.com | Mostly Royalty Free, some CC0 | Royalty Free bars resale/redistribution of the model itself; downloads are add-on/account-gated with no public API, so per-asset CC0 status could not be verified in this lane. |
| Polyhaven models (barrel_03, wooden_axe_02, wooden_handle_saber, kite_shield, wooden_lantern_01, trees/rocks) | polyhaven.com | CC0 | Licence fine, style wrong: realistic PBR, high poly (kite_shield 10,306; lantern 33,902; boulder_01 123,976; pine_tree_01 ~17.4M), 1k glTF texture sets alone ~0.6-3 MB per prop. Clashes with KayKit/Quaternius flat low-poly and blows the 8 MB cap. |
| Quaternius Animated Monster Pack / Farm Animals (OpenGameArt) | opengameart.org/content/lowpoly-animated-monsters | CC0 | Same Quaternius models as staged, but OGA zip is Blend/FBX/OBJ only. Poly Pizza GLB versions staged instead (Godot-ready). |
| Modular Village (Keith, Fertile Soil) | opengameart.org/content/modular-village | CC0 | OBJ+MTL only, no textures, untextured kit pieces; Kenney Fantasy Town GLBs cover this better. |
| Bartender / Forest Monster (CDmir) | opengameart.org/content/bartender | CC0 | .blend / .7z only, no glTF; conversion + rig check needed before any use. |
| Medieval House Pack (Daniel Andersson) | opengameart.org/content/medieval-house-pack | CC0 | Blend-only zips; Quaternius house/inn GLBs staged instead. |
| Wyvern (p0ss), Bone Golem, Brigand, Wizard (OpenGameArt) | opengameart.org | CC-BY 3.0 / CC-BY+GPL | Blend/zip-only, older sculpts, style mismatch; Bone Golem dual CC-BY/GPL adds licence complexity. Dragon Evolved covers the boss slot. |
| Quaternius Pine / Tree / Dead Tree (Poly Pizza) | poly.pizza/m/igSu0cPoBz etc. | CC0 | 2.0-2.6 MB each despite 1.6-6.6k tris (embedded textures). Kenney trees (10-20 KB) cover stylized trees within budget. |
| Quaternius King / Witch / Adventurer / Animated Woman variants | poly.pizza | CC0 (Witch CC-BY 3.0) | 1.3-2.0 MB each; budget. Farmer + Woman in Dress + Kenney knight/human cover townsfolk. Witch is the first add-back if budget grows (needs CC-BY credit). |
| Quaternius Horse / Wolf / Fox / Deer (animated quadrupeds) | poly.pizza | CC0 | 0.94-1.08 MB each; budget. Dog (289 KB, animated) staged as the quadruped proof; horse/wolf are first add-backs. |
| Quaternius Blacksmith building, Spider, Mushroom King, Blue Demon, Yeti, Mimic, Orc | poly.pizza | CC0 | 655/438/433/429/413/533/500 KB; budget + duplication (Kenney orc staged). Spider/Mushroom King are good boss add-backs. |
| CreativeTrio Cottage | poly.pizza/m/YDGLLT0emC | CC0 | 177 KB and 0.30 m raw height (extreme rescale), textured style differs; cut to stay under 8 MB decimal. |
| Kenney Furniture Kit (140 assets) | kenney.nl/assets/furniture-kit | CC0 | Modern furniture, no fireplace; Quaternius fireplace staged instead. |
| Kenney Mini Characters worker/raider, female/male a-g | kenney.nl/assets/mini-characters | CC0 | ~240-260 KB each, modern clothing; knight/zombie/human/orc kept for fantasy fit + budget. |

## Add-back priority if the cap is raised
1. Witch (CC-BY 3.0, 1,552 KB, animated) — credit Quaternius. 2. Horse (1,082 KB) / Wolf (963 KB) animated quadrupeds. 3. Spider (438 KB) + Mushroom King (433 KB) boss skeletons. 4. Blacksmith building (655 KB). 5. King (1,957 KB).
