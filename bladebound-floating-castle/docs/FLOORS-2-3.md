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

## Floor 3 — Frostreach (theme preview)
Frozen lake + snow pine + aurora at centre (1400, 0, 0). Preview camp
(Pell the Lookout), frozen falls, ice crystals, cairns, drifts.
Frost fauna: frost wolf ×4, ice stag ×3, snow hare ×4, frostback
tortoise ×2, snow owl ×2. Two preview quests (First Frost,
Sleetmother). Preview boss Sleetmother, Warden of Frostreach
(1520 HP, paralysing lullaby shard) — her death opens the gate onward
like any floor, so the portal flow never dead-ends.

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
`tests/floors_test.tscn` — 69 checks: data validation, quest chain via
public API, full in-game flow Floor 1 boss → Floor 2 (quest accept at
Tamsin's body, Dry Falls visit, hyena kills, turn-in, restock,
no-duplicate boss) → Ambermaw → Floor 3 preview → save/load restore →
return portals 3→2→1. Screenshots (display run):
`bladebound-floor2-amber-wilds.png`, `-floor2-canyon-rest.png`,
`-floor2-ambermaw-arena.png`, `-floor3-frostreach-preview.png`,
`-floor3-frozen-lake.png` in `~/workspace/your_files/`.
