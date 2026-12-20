# Bladebound — Main Menu, Equipment, Items, Battle Results (Lane U3)

Night round 5, Lane U3. Implementation: `scripts/menu_equipment.gd`
(`BBMenuEquipment`), wired in `scripts/main.gd`. All names, text and art
are original to Bladebound (drawn line-art body diagram, no image assets).

## Key choice: Tab (not M)

**Tab is the main-menu key.** M was the other candidate but is already the
world map (`KEY_M -> _toggle_map`), and the other nearby letters are all
taken (I inventory, K skills, J quest log, G guild, O friends, Y standing,
B stall, T contracts, V glider, X grapple, H horse / Shift+H housing,
U duel, L law). Tab was completely unbound. It is read in `_input()` so
GUI focus traversal cannot eat it; Esc closes the menu before it can open
pause. The help screen (F1) lists it.

## Gesture menu

- Open: **Tab**, or hold **middle-mouse and swipe down** (the
  draw-the-menu-down gesture, works with the mouse captured).
- Inside: 10 circular category buttons in a ring around a centre summary
  (name, level/floor, HP/MP/XP, gold, pack weight, weapon):
  Equipment, Items, Skills [K], Map [M], Quests [J], Guild [G],
  Friends [O], Housing [Shift+H], Standing [Y], System [Esc].
- Select by hover, **drag-swipe toward a category** (release after a long
  swipe opens it), mouse wheel, or arrow keys; open by click or Enter.
- Equipment/Items are pages of the menu screen; every other category
  routes to the screen that already owns it (skill tree, map, quest book,
  guild, friends, housing, standing, pause). The old [I] inventory panel
  still works unchanged.

## Equipment: 12-slot body diagram

Head, Neck, Shoulders, Chest, Back, Gloves, Belt, Main Hand, Off Hand,
Legs, Charm, Feet — circular slot buttons around a parchment silhouette
with leader lines to the body part. Filled pieces come from the real
state: creator appearance (weapon/shield/helmet/cape/pauldrons), upgrade
tiers, `economy_depth` gear quality/enchant/durability, and owned
medallion/signet for Neck/Charm. Empty slots are dashed, say so, and say
where a piece can be earned (Gloves/Belt have no drop source yet — honest
empty, not invented gear).

Per-piece detail shows:

- **Enhancement notation**: `Longsword +3 · Tempered · Emberbrand II`
  (name + tier + tier name from `economy.UPGRADE_TIERS` + enchant roman
  numeral; +0 reads `+0 · Worn` so the ladder is never hidden), plus the
  next step with real cost/materials and an "Enhance at anvil" button
  that routes to the smithy screen only when standing at an anvil.
- **Appraisal notation**: unappraised pieces read
  `Appraisal: ??? — unappraised (value & quality hidden)` with an
  Appraise button; appraised reads
  `Appraised 472 gold · Fine quality · 87% durability`.
  Value = base × quality multiplier × (1 + 0.35 × tier), deterministic —
  appraisal reveals, it never re-rolls. The weapon starts unappraised so
  the action is discoverable; appraised state persists in the save
  (`menu_appraised`).
- **Source tag** (below) and piece weight.

## Items: weight + source tags

- Every `economy.ITEMS` id has a carry weight in kg
  (`ITEM_WEIGHTS`; unknown future ids default to 0.5 kg, never 0).
- Capacity = 40 kg + 2 kg per level above 1. Encumbrance tiers:
  Light (<50%), Laden (50–85%), **Heavy (85–100%, move speed 92%)**,
  **Overburdened (>100%, move speed 80%)** — the factor is folded into
  main.gd's movement speed, so the bar tells the truth. Never a hard
  stop: loot can always be carried home, just slowly.
- Items page: heaviest first, per-unit and stack weight, vendor sell
  price, click a row for its description.
- **Source tags** are derived from the real economy tables, not
  hand-written per item: Quest reward (quest kind) · Crafted · \<recipe\>
  (recipe-only results) · Gathered · \<node\> (gathering yields) ·
  Smithy · rune socket (runes) · Shop · \<vendor name\> (first vendor
  stocking it; buyable staples read Shop even if also brewable) ·
  Loot · enemies & chests (everything else) · Starter kit · creator
  (worn gear). Each family has its own colour.

## Battle results

A parchment results screen (tree-pausing, Continue/Enter/Esc) shown when
a **boss or named villain** falls — normal kills do not interrupt play.
Numbers come from a `BattleTracker` fed by the real combat hooks
(`_damage_enemy`, `_hurt_player`, `_kill_enemy`, `_drop_loot`): encounter
time, foes felled, XP released (orbs still to collect), gold dropped
(still on the ground), spoils, damage dealt/taken, hits/crits, best
combo + rank, and a wax-seal battle grade S/A/B/C/D (damage ratio and
time penalise; crits/combo bonus). The encounter window resets after
25 s without combat, so the screen describes the fight that just
happened, not the whole session.

## Tests

`tests/menu_equipment_test.tscn` — 40 checks (categories/gesture geometry,
12 slots, notation, appraisal formula, weight/encumbrance, source tags,
tracker, screen construction) plus `-- --shots` writing
`~/workspace/your_files/bladebound-u3-{menu,equipment,items,results}.jpg`.

## Honest gaps

- Gloves/Belt slots have no obtainable piece yet (no drop/craft source in
  the current tables); they render as honest empty slots with hints.
- Neck/Charm only fill from the medallion/signet already in inventory;
  there is no equip/unequip swapping UI (appearance is creator-driven).
- Appraisal is free and instant in the menu (no appraiser NPC/fee yet).
- Battle results trigger on boss/villain kills only, by design.
