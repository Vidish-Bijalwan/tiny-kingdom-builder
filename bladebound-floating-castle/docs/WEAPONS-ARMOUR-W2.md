# Weapons / Armour Variety (round 7, Lane W2)

Module: `scripts/weapons_armour.gd` (`BBWeaponsArmour`, static data +
rules + code-built visuals + Armoury panel). Wired live in
`scripts/main.gd`. State is one JSON-safe dict (`w2_state`) saved in
slot 1 like `economy_state`. Tests: `tests/weapons_armour_test.tscn`
(114 checks: logic + live-main integration; `-- --shots` writes
`bladebound-w2-{sets,gear,armoury}.jpg` to `~/workspace/your_files/`;
`-- --shots --live-only` also captures the live player, but main-scene
map-bake under Xvfb timed out at 420s on a loaded box this round).

## Controls

| Input | Action |
|---|---|
| F6 | Armoury (weapons / pouch / shields / armour sets) |
| Middle-mouse **tap** or F7 | Throw selected pouch weapon |
| Shift + tap or Shift+F7 | Cycle pouch (knives → shuriken → boomerang) |
| Hold Ctrl/C + left-click | Shield bash |
| Creator Weapon/Shield rows | Cycle all 25 weapons / 9 shields (stats shown) |

Every letter key was already bound and Q rotates the camera, so the
pouch lives on mouse-tap + F-row. Middle-mouse swipe-down still opens
the main menu; a tap (<40px, <0.45s) throws.

## 1. Weapon movesets

13 kinds (sword, greatsword, katana, axe, spear, dagger, dual, bow,
crossbow + new rapier/mace/glaive/scythe), each with swing time,
stamina, reach, arc width, damage, knockback, crit, lock-on lunge,
3-hit combo multipliers + names, and a finisher on hit 3:
bleed (katana/dagger/glaive), stagger (mace), pierce +45%
(spear/rapier/bow), launch (greatsword), sunder +25% damage taken
6s (axe/scythe/crossbow), focus +14 stamina (sword/dual).
`_attack()` reads `moveset(kind)`; crossbow is finally ranged
(it was melee before). New weapons: Crimson Rapier, Oathkeeper Mace,
Gale Glaive, Frostbrand Scythe, Sunspire Crossbow, Thornwood
Longbow. Rapier trains One-Handed, mace Axe & Hammer, glaive/scythe
Spear & Lance (skill_slots kinds).

## 2. Throwing weapons

Off-hand pouch independent of main weapon. Throwing Knives (1 fast
knife, bleed, consumable, start x12), Shuriken (3-star fan, high
crit, consumable, start x18), Skywood Boomerang (no ammo: flies
out, curves back, hits on both legs, must be caught). Ammo packs
bought in the Armoury (30/36 gold); fallen enemies drop ammo 35%
of the time. HUD chip bottom-right shows pouch + set.

## 3. Armour sets

6 sets × 5 pieces (helm/chest/gloves/legs/boots): Emberfall Militia
Mail (starter, equipped), Pinehollow Stalker Leathers, Millbrook
Tideweave, Ashen Ronin Garb, Aurelion Gilded Plate, Frostmere
Warden Plate. Pieces bought with gold in the Armoury, equipped per
slot (mixing allowed); 2/4/5-piece bonuses stack into `w2_mods`
folded into max HP/mana/stamina, flat defence, damage, crit, move
speed, regen, throw damage and block reduction. Equipped pieces
render as a coloured armour shell on the player.

## 4. Shields

9 shields with block %, parry window, block stamina cost, move
speed, bash damage and a special: No Shield, Round, Teal Heater,
Viking (riposte), Spike (thorns), Duelist Buckler (parry x1.6),
Aurelion Kite, Warden Tower (92% block, slow, 20 bash), Crystal
Aegis (mana refund). Block resolution, parry tier scaling, bash
(stagger + knockback) and blocking move-speed all read the table.

## Defect found + fixed along the way

KayKit `handslot.r/l`, `head`, `upperarm.*` are skeleton **bones**,
not nodes, so `_apply_gear()`'s `find_child()` never found them and
every code weapon/shield/helmet/pauldron/hair silently failed to
attach. `_gear_slot()` now creates/reuses a `BoneAttachment3D`.
Also gear removal now detaches before `queue_free()` (same-name
re-add was auto-renamed `CodeWeapon2…`, stacking duplicates).

## Known limits

- Armour shell is a static overlay (doesn't follow limb animation);
  chest/pauldrons/legs read correctly, gloves are approximate.
- Boomerang return homes to the player; it cannot be intercepted.
- Headless main-scene tests abort at exit with a malloc error —
  pre-existing (party_raid_test does the same); Xvfb runs clean.
