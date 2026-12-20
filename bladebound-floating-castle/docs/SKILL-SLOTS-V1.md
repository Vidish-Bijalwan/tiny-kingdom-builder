# Skill Slots & Mastery (Lane V1)

SAO-style skill progression beside the existing skill tree. Press **K**:
the Skill Slots panel opens, with a tab strip to switch to the Skill
Tree and back. Esc/K closes either panel.

## Slots

- 12 slots, unlocked by character level: **1, 1, 1, 2, 3, 4, 6, 8, 10,
  13, 16, 20** (3 slots at Lv1, the 12th at Lv20). Level-ups toast
  "New skill slot unlocked!".
- Defaults at start: One-Handed Sword, Sprinting, Gathering.
- Any skill fits any unlocked slot; duplicates refused; replacing or
  unequipping never loses mastery.

## Catalog (26 skills)

- **Combat (10):** One-Handed, Two-Handed, Dagger, Katana, Dual
  Blades, Axe & Hammer, Spear & Lance, Bow & Crossbow, Shield Guard,
  Martial Arts.
- **Passive (7):** Battle Healing, Detection, Night Vision,
  Sprinting, Acrobatics, Hiding, Meditation.
- **Non-combat (9):** Blacksmithing, Alchemy, Cooking, Fishing,
  Gathering, Appraisal, Negotiation, Lockpicking, Tailoring.

## Mastery 0–1000, train by use

- Only **equipped** skills train. Gains diminish toward 1000
  (`gain = base × (1 − mastery/1250)`), so Novice comes fast and
  Grandmaster is a long climb.
- Milestones **100 / 300 / 600 / 1000** = Novice / Adept / Expert /
  Grandmaster, each granting a named technique/perk (4 per skill).
- Unlock **chains** on mastery: Katana ← One-Handed 200; Dual Blades
  ← One-Handed 600 + Dagger 200; Martial Arts ← Dagger 300; Night
  Vision ← Detection 250; Meditation ← Battle Healing 200;
  Lockpicking ← Hiding 150; Tailoring ← Gathering 150. Locked skills
  stay visible with the exact requirement; crossing a chain threshold
  toasts "New skill unlocked".

## Effects (identity at mastery 0)

Only equipped skills contribute, scaled by mastery/1000: weapon-style
damage (+25–35% at 1000, per weapon kind), defense, crit, HP regen,
detection radius, move speed, stamina/mana regen, stealth, and
non-combat bonuses (craft quality, brew/cook/fish, gather yield,
appraisal, sell price, lockpicking). A fresh character's balance is
unchanged.

## Wired training/effects in main.gd

Melee/bow hits and Dash Slash train the equipped weapon style (and
apply its damage multiplier); sprinting trains Sprinting and its
speed bonus applies; dodge trains Acrobatics/Shield Guard; anvil
upgrades train Blacksmithing; cauldron brews train Alchemy; campfire
cooking trains Cooking; Battle Healing adds HP regen; Acrobatics /
Meditation scale stamina/mana regen. Remaining verbs (fish, gather,
appraise, trade, lockpick, detect, hide, climb, block) are ready in
`EVENT_TRAINING` for their owning systems to call via
`_train_skill(event, ctx)`.

## Files / tests

- `scripts/skill_slots.gd` — logic + parchment panel (`BBSkillSlots`).
- `scripts/skill_tree.gd` — tab strip added when main wires `slots`.
- Save key `skill_slots` (unknown-safe load; locked-slot skills kept
  inert until the level catches up).
- `tests/skill_slots_test.tscn` — 48 checks headless; `-- --shot`
  under xvfb writes combat + non-combat panel screenshots to
  `~/workspace/your_files/bladebound-v1-skill-slots-*.png`.
