# Lane U1 — Survival / status (night round 5)

`scripts/survival.gd` (BBSurvival) owns the logic; main.gd folds its
multipliers into movement/combat and owns sleep fade, keys, prompts.

## Meters
- Hunger 100=fed → 0 starving; fatigue 100=rested → 0 wiped out.
- Base drain ~4.0 / ~4.8 per minute; sprint/combat/exertion/night
  multiply it, mounted/vehicle halves it. Intended rhythm: eat twice
  a game day (600 s), sleep nightly.
- <35 hungry/tired (stamina/speed penalties), <15 starving/wiped out
  (HP drain, no HP regen, hard penalties), ≥70 well-fed/well-rested
  passive buffs. Poison/starvation floor HP at 1 (mercy rule).

## Food & cooking
- [6] quick-eat best carried food (stew > pie > skewer > soup >
  roast > cheese > bread > apple > raw meat; raw = 35% poison).
  Satiety + the economy.gd item buff (regen/MP/XP/speed) both apply.
- [E] at the 5 authored campfires cooks the best recipe the pack
  allows (BBEconomy.cook); cooking pots mark the spots. Hunted
  animals now also yield raw_meat. New: Campfire Roast (raw_meat x1).
- [N] drinks elixirs (might/swift/stone) — buffs finally applied.

## Sleep
- Tavern bed [E]: Proper Bed 25g (floor 8g if poor), Shift+E suite
  60g (+XP buff). Full fatigue, hunger cost, poison cured, limbs mend.
- Bedroll [Z] outdoors (not dungeon/indoors/near enemies): partial
  rest, better by a campfire; bedroll condition wears 9/sleep.
- Housing rest forwards fatigue/limb/poison clearing. All sleep
  fades to black and wakes 07:12 next morning (calendar advances).

## Status effects & limbs
- Poison DoT (wolf bites, arcane orbs, raw meat), paralysis (tree
  spirit roots, ice lich), dazed (skull mask, heavy blows, head
  injury), buffs might/swift/stone/regen/mp/xp/stamina + passives.
- HUD: 280x42 cluster under the player frame — FOOD/REST 7px meters,
  W/A durability, labelled chips (tag + seconds, colour + text).
  [P] full panel: meters, effects with descriptions, limb list,
  carried food/cures, key help.
- Limbs head/torso/arms/legs, severity bruised/sprained/broken,
  rolled on real hits (blocking protects) and hard landings.
  Penalties: leg speed, sword-arm damage/swing, shield-arm block
  cost, torso stamina regen, head mana/dazed. Mend: splint [7]
  (-2 severity), inn/housing/campfire sleep (-1), healing crystal.

## Crystals & durability
- Healing crystal [8] 90g: full HP, cure poison/dazed, mend limbs.
- Teleport crystal [9] 140g: Emberfall plaza; escapes the dungeon.
- Antidote 45g / splint 30g / bedroll 55g stocked (general store,
  alchemist, inn). Starter kit: bread x2, apple, antidote, splint,
  bedroll.
- Durability extended: bow shots, dash hits, blocks and hard
  landings wear gear (economy_depth numbers unchanged); broken
  warnings + HUD W/A %; [0] field-repairs most-worn of
  weapon/armour/bedroll with a repair kit.
- Save/load: survival dict in slot 1 (sanitized on load).

Tests: `tests/survival_test.tscn` (headless logic + integration;
xvfb for JPG screenshots).
