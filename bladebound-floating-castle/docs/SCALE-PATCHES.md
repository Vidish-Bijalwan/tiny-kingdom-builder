# Lane 9 — Scale fix: measured audit + exact patches for coordinator

Root cause: KayKit chibi models are natively **~2.2 m** tall (GLB AABB head
top), not ~1.7 m. Old `1.15x` player = **2.52–2.66 m** (Knight helmet
2.84 m, Mage hat 3.45 m) vs 2.3 m door, 1.1x villagers (2.41–2.54 m),
trees 4.3–9.8 m. Houses were already metre-correct; people were giants.
Fix = normalise every humanoid by measured native height via new
`scripts/scale_config.gd` (`ScaleConfig`), retune trees/props/animals/
horse/camera/speed. Line numbers = main 5019d917; anchors are exact text.

## Measured before → chosen after (metres)

| Entity | Before | After |
|---|---|---|
| Player/roster (18) | 2.52–2.66 (dwarf 1.97) | **1.80** (dwarf 1.40) |
| Villager NPC | 2.41–2.48 | 1.74 |
| Adventurer NPC | 2.47–2.61 | 1.80 |
| Palace guard | 2.73 | 1.86 |
| Remote player | 2.52–2.66 | 1.80 |
| Skeleton minion | 2.43 | 1.78 |
| Floor boss (Warrior) | 4.01 (helmet 4.79) | 2.95 (helmet 3.52) intentional |
| Humanoid villains | 2.63–3.50 | 2.05–2.45 intentional |
| Tree spirit / Elderbark | 5.0 / 9.5 | 3.6 / 6.5 intentional |
| Golem | 4.4 | 4.4 intentional giant |
| Goblin | 1.78 (= player!) | 1.25 |
| Deer/Boar/Wolf/Fox/Rabbit withers | 1.56/1.33/1.40/0.97/0.65 | 1.25/0.95/0.84/0.45/0.33 |
| Horse withers (head/ears) | 2.25 (2.75/3.02) | 1.62 (1.98/2.17) |
| House door / storey | 2.30 / 3.54 | unchanged (already correct) |
| Table / bed / counter (above floor) | 0.83 / 3.1 long / 0.81 | 0.75 / 2.1 long / 1.00 |
| Trees (forest scatter) | 4.3–9.8, "large" < "medium" | 6–14 by species (below) |
| Chunk/floor code trees | 4.5–7.9 / 4.7–8.9 | 6.8–12.1 / 7.3–12.6 |
| Hero tree | 8.6–10.1 | 11.3–13.4 |
| Barrel / crate / tent / stall | 0.34 / 0.38 / 1.35 / 3.22 | 0.90 / 0.80 / 1.90 / 2.50 |
| Well / wood fence / stone fence / lamp | 2.66 / 1.21 / 0.59 / 3.30 | 2.20 / 1.10 / 1.08 / 3.00 |
| Palace facade / door / steps | 17 m / 5×7 m / 0.42 risers | unchanged, grand vs 1.8 m person |

Native head-top heights: Knight 2.31, Barbarian 2.19, Mage 2.20,
Rogue 2.19, Rogue_Hooded 2.25, Skeleton 2.17. (Ranger.glb is missing
from assets — registry entry already filtered by `_build_roster`.)

## main.gd patches

0. Preload (near top, after WV preload):
```gdscript
const SC := preload("res://scripts/scale_config.gd")
```
1. Player L4125: `player_model.scale = Vector3.ONE * 1.15 * _current_character().get("scale", 1.0)`
   → `player_model.scale = Vector3.ONE * SC.character_scale(_current_character().path, _current_character().get("scale", 1.0))`
   (factor ≈0.78–0.82; weapons/cape/gear inherit — 1H sword 1.78→1.45 m
   anime-long, code swords ~1.0–1.2 m: intended SAO look, documented.)
2. Remote L3504 `ONE * 1.15` → `ONE * SC.character_scale(entry.path, entry.get("scale", 1.0))`;
   label L3514 `2.85` → `SC.NAMEPLATE_Y`.
3. Adventurer L3566 `ONE * 1.13` → `ONE * SC.scale_for(path, SC.ADVENTURER_H)`;
   label L3576 `2.8` → `2.1`.
4. Guard L2485 `ONE * 1.18` → `ONE * SC.scale_for(path, SC.GUARD_H)`;
   collider L2496 radius `0.65` → `0.45`.
5. Villager L2510 `ONE * 1.1` → `ONE * SC.scale_for(path, SC.NPC_H)`.
6. Enemy L4190 `ONE * (1.85 if boss else 1.12)` →
   `ONE * SC.scale_for(path, SC.BOSS_H if boss else SC.MINION_H)`.
   Bar: L4269 `bar_y = 4.35 if boss else 2.85` → `SC.BAR_Y_BOSS if boss else SC.BAR_Y`;
   bar width L4224 `2.7 if boss else 1.55` → `2.2 if boss else 1.2`.
7. Villain L2935 `ONE * data.scale` → `ONE * data.scale * SC.VILLAIN_SCALE_MULT`;
   core/mask offsets use `data.scale` — multiply those by
   `SC.VILLAIN_SCALE_MULT` too (L2940, L2951, L2955) or core floats high.
   Spirit L2923: `ONE * data.scale` → `ONE * (SC.TREE_ENT_SCALE if data.id == "tree_ent" else SC.TREE_SPIRIT_SCALE)`.
   Nameplate L2974 `3.9` → `3.0`; bar L2983 `3.35` → `2.7`.
   Reaper scythe (L2963) is absolute-sized: scale node parts ×0.68 or leave (boss prop).
8. Goblin `_spawn_goblin`: after `add_child(node)` add `node.scale = Vector3.ONE * SC.GOBLIN_SCALE`;
   bar L4041 `2.15` → `1.55`.
9. Animals `ANIMAL_DATA` scales → Deer 0.80, Boar 0.61, Wolf 0.54,
   Fox 0.29, Rabbit 0.21, Finch 0.40. Bar L3260 `2.3 * s + 0.5` → `2.0 * s + 0.4`.
   Bite range `dist <= 1.7` keep.
10. Horse `_spawn_horse`: after `add_child(node)` add
    `node.scale = Vector3.ONE * SC.HORSE_SCALE`. Rider L3852
    `player.position.y = 1.55` → `1.30` (saddle top now 1.72).
    Dismount offset 1.8 keep. Note `_update_horse` overwrites
    `node.position.y` bob only — scale persists.
11. House interior (`_build_house_interior`, floor top y=0.42):
    - **Player sinks 0.42 into floor**: in `_update_player` replace
      ground `0.0` with `var floor_y := SC.HOUSE_FLOOR_Y if not inside_house.is_empty() else 0.0`
      and use it in the jump/land/grounded branches (L5213–5228).
      `_update_houses` runs after `_update_player` — 1-frame lag, fine.
    - Table top y `1.18`→`1.13` (top 1.17 = 0.75 above floor), legs
      centre `0.78`→`0.74`. Chair seat 0.85 abs = 0.43 above floor: keep.
    - Bed: frame `Vector3(3.2,0.75,-2.6) size(1.7,0.55,3.1)` →
      `(3.2,0.62,-3.0) size(1.4,0.4,2.1)`; mattress y `1.1`→`0.92`
      size `(1.3,0.2,2.0)`; blanket y `1.18`→`1.0`, z `-2.0`→`-2.75`,
      size `(1.3,0.14,1.5)`; pillow y `1.24`→`1.04`, z `-3.75`→`-3.8`;
      headboard y `1.5`→`1.15` size `(1.4,1.1,0.18)`.
    - Counter top y `1.15`→`1.34` (top 1.42 = 1.00 above floor), body
      y `0.75`→`0.92` size y `0.7`→`1.0`, goods y `1.42`→`1.61`.
    - Bookshelf size y `2.9`→`2.1`, centre y `1.85`→`1.47`; shelf
      books y `1.05 + shelf*0.85` → `0.85 + shelf*0.62`.
    - Door/walls/roof: unchanged. Fix stale comments L437/L501
      ("~1.95 m character" → "1.80 m character, door clears by 0.5 m").
12. Props `_build_props`: well 3.2→2.65, tent 2.6→3.65, barrel
    1.6→4.3, crate 1.8→3.8, fence_wood/gate 2.2→2.0, fence_stone
    2.2→4.0 (segment length 1.15→4.6 m: move stone fences to
    x ±9.2 or accept overlap; collider offsets ±1.4→±1.9 for stone),
    wall/gate 2.4 keep. Landmarks: trees_A/B_large uniform 3.2 →
    non-uniform `Vector3(3.4, 10.0, 3.4)`, medium 3.0 →
    `Vector3(3.0, 6.0, 3.0)` (needs `_model` variant or set
    `.scale` on returned node); hills/mountain keep.
    Village: stall 2.6→2.0, well 3.4→2.65, crate 2.6→3.8,
    barrel 2.4→4.3. Lamp `_lamp`: add `node.scale = Vector3.ONE * (SC.LAMP_H / 3.3)`.
13. Camera/movement: `cam_distance := 9.5` (L29) → `SC.CAM_DISTANCE`;
    dive end `9.5`→`7.5`; creator `6.5`→`5.2`; zoom clamp
    `5.0, 24.0` → `3.5, 20.0`; target y `1.8`→`SC.CAM_TARGET_Y`,
    inside `1.55`→`SC.CAM_TARGET_Y_INSIDE`, inside dist cap `5.2`→`4.6`;
    eye `1.62`→`SC.EYE_Y`. Speed L5172 `12.5 if sprinting else 6.8` →
    `SC.SPRINT_SPEED if sprinting else SC.RUN_SPEED`; anim divisor
    `6.8`→`5.2`; ninja thresholds `8.4/9.6`→`6.8/7.8`; jump
    `vertical_vel = 8.5`→`SC.JUMP_VEL`; collision
    `_resolve_collisions(player, 0.55)`→`SC.BODY_RADIUS`; enemy body
    `min_dist 1.95/1.25`→`1.6/0.95`; nameplate L4484 `2.85`→`SC.NAMEPLATE_Y`.
14. Chunk trees L797 `s := rng.randf_range(0.85, 1.5)` → `(1.3, 2.3)`,
    collider radius `0.55`→`0.7`. Floor trees L950 `(0.9, 1.7)` → `(1.4, 2.4)`.

## world_visuals.gd patches

15. `SPECIES` (L958): cluster models (trees_*) are wide hex tiles —
    uniform scale to real height gives 10–21 m canopies, so add `xz`
    squash applied in `scatter_forest` (`Vector3(s*xz, s*squash, s*xz)`):
    single_A/B s 5.8–8.3 xz 1.0 (7–10 m); medium_A 4.6–6.5 xz 0.5,
    medium_B 5.1–7.3 xz 0.5 (6–8.5 m); large_A 9.7–12.9 xz 0.35,
    large_B 7.7–10.3 xz 0.4 (9–12 m); pineTallA 6.5–9.2 xz 1.0
    (10–14 m); pineRoundA 5.1–7.3 (7–10 m); default_fall 4.1–5.6
    (7–9.5 m); oak_fall 4.9–6.9 (6–8.5 m); dead_large 1.2–1.6 (6–8 m).
    `col` → 0.7/0.8/0.9/0.9/0.7/0.8 by group (trunk, not canopy).
    Min spacing 2.7 m: raise to ~4 m (`distance_squared < 16`) or
    canopies interpenetrate heavily at new sizes.
16. `hero_tree` L1288: `inst.scale = Vector3.ONE * 5.2 * scale_v` →
    `inst.scale = Vector3(3.2, 9.5, 3.2) * scale_v`; crown y
    `randf_range(4.4, 6.0)` → `(6.5, 8.5)`. Top ≈10.3×scale_v.

## Not changed (documented intentional)
Palace (17 m facade, 5×7 m door, 0.42 m steps), castle gate building
39.8 m, world-tree, golem 4.4 m, boss/villain oversize above, weapon
anime length. Grass tufts/flowers/rocks unchanged (already ≤1.3 m).
