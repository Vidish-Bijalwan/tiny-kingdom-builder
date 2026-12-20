# Floors 2–3 (Round 7 Lane W1)

## Floor 2 — Amber Wilds (full zone, live)
Savanna + red canyon at centre (700, 0, 0), radius 62 (guard-rail ring).
Authored in `scripts/floor_zones.gd`; themes in `scripts/floor_themes.gd`.

- **Settlements**: Canyon Rest (west, Warden Tamsin) and Acacia Camp
  (east, Scout Ilya) — tents, campfires, crates, banners, named NPC
  bodies standing exactly at their quest `giver_pos`.
- **Landmarks**: Split Mesa, Dry Falls, The Waterhole, Old Baobab,
  canyon-rim strata walls, flat-top acacias, dust devils, boss arena
  stone circle at the gate, Labyrinth Tower (NE), signposts at spawn.
- **Fauna** (restocked per species on every entry): canyon hyena ×5,
  dustmane lion ×2, amber gazelle ×6, stoneback tortoise ×2,
  cliff kestrel ×2 (plan in `content_pack.FLOOR2_FAUNA`).
- **Quests** (6, chain): Water for Canyon Rest → Lions at the Waterhole
  → Gate Road Patrol → Ambermaw; The Dust-Crowned Road (Sahra) →
  Survey of the Split Mesa. First quest has no prereq so rushing the
  Floor 1 boss cannot soft-lock the chain.
- **Boss**: Ambermaw, the Canyon King (1280 HP, dust-devil spin-dash,
  enrage at 30%). Death opens the gate to Floor 3. Sahra, the
  Dust-Crowned still taxes the gate road and re-crowns herself on
  re-entry if killed before her quest was taken.

## Floor 3 — Frostreach (full zone, content round)
Frozen lake + snow pine + aurora at centre (1400, 0, 0).
- **Settlements**: Lookout Camp (west, Pell the Lookout) and
  Cairnkeeper Camp (east, Sanna the Cairnkeeper) — tents, campfires,
  crates, banner, named NPC bodies at their quest `giver_pos`.
- **Landmarks**: Frozen Lake, Frozen Falls, Aurora Cairns, The Crystal
  Choir, ice crystals, drifts, Labyrinth Tower (NE), signposts.
- **Fauna** (restocked per species on entry): frost wolf ×8, ice
  stag ×4, snow hare ×4, frostback tortoise ×2, snow owl ×2.
- **Quests** (6, chain): First Frost → The Frozen Falls Signal →
  Cairns of the Aurora → The Crystal Choir → Whiteout Patrol →
  Sleetmother, Warden of Frostreach. Kill totals fit one visit's
  spawns (wolves 7/8, skeletons 8/12). Old quest ids kept for saves.
- **Boss**: Sleetmother (1520 HP, paralysing lullaby shard). Death
  opens the gate onward.

## Content round additions (Floor 1 + loot)
- 3 side quests: The Reedwater Poacher (Maren), The Scarecrow King
  (Odda), Lanterns for the Pine Road (Sella) — 72 quests total.
- 2 mini-bosses with authored telegraphs (ring radius = ability
  `radius_m`, windup = `telegraph_sec`): Mirela, the Reedwater
  Poacher (root snare, Mirror Lake) and Fenwick, the Scarecrow King
  (straw cyclone, east wheat), each with a repeatable bounty.
  Karg/Varo ability arms added too (quake / bell toll + adds).
  Mini-bosses respawn on floor re-entry if killed pre-quest.
- Loot tables (`content_pack.LOOT_TABLES`, granted in
  `main._drop_loot` / `_damage_animal`): 5 mini-bosses, Ambermaw,
  Sleetmother, Frostreach/Amber fauna, skeletons — guaranteed items
  + chance entries + table gold, feeding collect-quest progress.

## Portal flow
Floor Boss death → portal turns blue → [E] climbs. Return portal goes
to the **previous** floor (3→2→1), prompt names it. Named floor bosses
are villain-shaped and tagged `floor_boss`; `_kill_enemy` opens the
portal for them (previously a villain boss would not have). Re-entering
a floor never duplicates the boss (fresh spawn, full HP) and tops fauna
back up to plan counts. Objective tracker on floors 2/3 follows the
floor quest chain, never a Floor 1 marker. Chunk scatter/spawns stay
out of the authored pads so the theme owns the ground. Save/load now
restores `floor_num` + `bosses_defeated` (string keys) and re-points
the portal without teleporting.

## Tests
`tests/floors_test.tscn` — data validation, quest chain via public
API, full in-game flow Floor 1 boss → Floor 2 → Ambermaw → Floor 3 →
save/load restore → return portals 3→2→1.
`tests/content_round_test.tscn` — Frostreach chain/givers/kill-fit,
Floor 1 side quests, mini-boss telegraph radius in-game, loot rolls +
in-game granting, respawn-on-re-entry, Pell accept→turn-in flow.
Screenshots (display run, quantized JPG 960×540):
`bladebound-floor3-frostreach.jpg`, `-floor3-frozen-lake.jpg`,
`-floor3-cairnkeeper-camp.jpg`, `-floor3-sleetmother-arena.jpg`,
`-fenwick-telegraph.jpg`, `-mirela-reedwater.jpg` in
`~/workspace/your_files/`.
