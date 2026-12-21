class_name BBSkillSlots
extends RefCounted
## Bladebound skill slots + mastery (Lane V1): SAO-style progression.
##
## Twelve skill slots unlock as the character levels
## (SLOT_LEVELS: 3 slots at Lv1, the 12th at Lv20). Any catalog skill —
## combat weapon styles, passives, non-combat crafts — can sit in any
## unlocked slot; duplicates are refused and mastery is kept when a
## skill is unequipped (no delete-to-lose rule).
##
## Mastery is 0..1000 per skill and trains BY USE, but only while the
## skill is equipped (the core loop: slot it to grow it). Gains diminish
## as mastery approaches 1000. Milestones at 100/300/600/1000 grant
## ranks (Novice/Adept/Expert/Grandmaster) and named techniques/perks.
## Advanced styles are unlock CHAINS on mastery, e.g.
##   One-Handed 200 -> Katana · One-Handed 600 + Dagger 200 -> Dual Blades
##   Detection 250 -> Night Vision · Hiding 150 -> Lockpicking
## A locked skill is visible in the panel with its requirement, never
## equippable until the chain is met.
##
## Effects are exposed as modifiers() (flat dict, identity at mastery 0,
## so a fresh character's balance is exactly today's main.gd numbers)
## plus damage_mult_for_kind(weapon_kind) for weapon styles. Only
## EQUIPPED skills contribute. Coordinator caches on modifiers_changed.
##
## Train hooks: train(skill_id, base) for direct use, or
## train_event(event, ctx) mapping gameplay verbs to skills:
##   melee_hit {kind} · sword_skill {power} · dodge · block · sprint
##   craft · brew · cook · fish · gather · appraise · trade · lockpick
##   detect · hide · climb · heal_tick
## Every call returns {ok, gained, mastery, milestones: [...],
## newly_unlocked: [...], msg} so main can toast milestones/unlocks.
##
## Panel: make_screen(callbacks) — parchment 1280x720, zero-overlap
## absolute layout, mouse contract identical to skill_tree.gd Screen
## (open forces VISIBLE, close recaptures, Esc/K closes itself).
## callbacks: {"close": Callable, "tree": Callable (switch to the
## skill-tree tab), "changed": func()}. K in main toggles this panel;
## its tab strip switches between Skill Slots and Skill Tree.
##
## Save: to_dict()/from_dict() plain dict, unknown-safe; slots beyond
## the character's unlocked count keep their skill but stay inert
## until the level catches up (never silently deleted).

const UiKitRef = preload("res://scripts/ui_kit.gd")

signal mastery_changed(skill_id: String, mastery: float)
signal milestone_reached(skill_id: String, milestone: int)
signal skill_unlocked(skill_id: String)
signal slots_changed
signal modifiers_changed(modifiers: Dictionary)

const SLOT_COUNT := 12
const SLOT_LEVELS := [1, 1, 1, 2, 3, 4, 6, 8, 10, 13, 16, 20]
const MASTERY_MAX := 1000.0
const MILESTONES := [100, 300, 600, 1000]
const RANKS := ["Untrained", "Novice", "Adept", "Expert", "Grandmaster"]
const CATEGORIES := [
	{"id": "combat", "title": "Combat", "icon": "⚔",
		"color": [0.62, 0.20, 0.12]},
	{"id": "passive", "title": "Passive", "icon": "◆",
		"color": [0.20, 0.42, 0.55]},
	{"id": "noncombat", "title": "Non-Combat", "icon": "✦",
		"color": [0.25, 0.48, 0.22]},
]
const DEFAULT_SLOTS := ["one_handed", "sprinting", "gathering"]

## effect: [modifier_key, value_at_1000, label]. *_mult keys become
## 1 + value * mastery/1000; *_bonus / *_per_sec keys add value *
## mastery/1000. "weapon_damage" is special: +value damage with the
## listed weapon kinds (see damage_mult_for_kind).
## requires: {skill_id: mastery_needed}; level: minimum character level.
const SKILLS := {
	# ---- Combat: weapon styles -------------------------------------------
	"one_handed": {"cat": "combat", "name": "One-Handed Sword",
		"icon": "⚔", "kinds": ["sword", "rapier"],
		"desc": "The balanced climber's style. Trains on sword hits; its mastery opens Katana (200) and Dual Blades (600).",
		"train": "Land sword hits and sword skills.",
		"effect": ["weapon_damage", 0.25, "+25% sword damage at 1000"],
		"perks": ["Horizontal Arc", "Vertical Fang", "Sonic Leap",
			"Starburst Requiem"]},
	"two_handed": {"cat": "combat", "name": "Two-Handed Sword",
		"icon": "🗡", "kinds": ["greatsword"],
		"desc": "Slow, crushing greatsword arcs that trade speed for reach and stagger.",
		"train": "Land greatsword hits.",
		"effect": ["weapon_damage", 0.30, "+30% greatsword damage at 1000"],
		"perks": ["Avalanche", "Cyclone", "Meteor Break",
			"Cathedral Fall"]},
	"dagger": {"cat": "combat", "name": "Dagger",
		"icon": "✧", "kinds": ["dagger", "dual"],
		"desc": "Fast, close, unforgiving. Dagger mastery feeds Dual Blades and Martial Arts.",
		"train": "Land dagger or dual-knife hits.",
		"effect": ["weapon_damage", 0.25, "+25% dagger damage at 1000"],
		"perks": ["Fad Edge", "Rapid Bite", "Shadow Stitch",
			"Thousand Cuts"]},
	"katana": {"cat": "combat", "name": "Katana",
		"icon": "☾", "kinds": ["katana"],
		"requires": {"one_handed": 200},
		"desc": "Drawn-blade iaido unlocked by One-Handed mastery. One cut, decided early.",
		"train": "Land katana hits.",
		"effect": ["weapon_damage", 0.28, "+28% katana damage at 1000"],
		"perks": ["Iai Draw", "Falling Petal", "Moonlit Sever",
			"Final Petal Dance"]},
	"dual_blades": {"cat": "combat", "name": "Dual Blades",
		"icon": "⚔⚔", "kinds": ["dual", "sword"],
		"requires": {"one_handed": 600, "dagger": 200},
		"desc": "Two swords, one storm. The rarest style on the floor — earned, never given.",
		"train": "Land hits while dual-wielding.",
		"effect": ["weapon_damage", 0.35, "+35% dual/sword damage at 1000"],
		"perks": ["Double Circular", "Cross Block", "Nightmare Rain",
			"Eclipse Requiem"]},
	"axe": {"cat": "combat", "name": "Axe & Hammer",
		"icon": "🪓", "kinds": ["axe", "mace"],
		"desc": "Heavy heads, honest work. Bonus damage that keeps climbing with mastery.",
		"train": "Land axe or hammer hits.",
		"effect": ["weapon_damage", 0.28, "+28% axe damage at 1000"],
		"perks": ["Whirlwind", "Armor Splitter", "Seismic Slam",
			"Worldsplitter"]},
	"spear": {"cat": "combat", "name": "Spear & Lance",
		"icon": "➹", "kinds": ["spear", "glaive", "scythe"],
		"desc": "Reach is safety: strike first, from further away than they can answer.",
		"train": "Land spear or lance hits.",
		"effect": ["weapon_damage", 0.25, "+25% spear damage at 1000"],
		"perks": ["Thrust", "Spiral Pierce", "Dragon Fang",
			"Heaven Piercer"]},
	"bow": {"cat": "combat", "name": "Bow & Crossbow",
		"icon": "🏹", "kinds": ["bow", "crossbow"],
		"desc": "Ranged discipline: steady aim turns distance into damage.",
		"train": "Land bow or crossbow shots.",
		"effect": ["weapon_damage", 0.25, "+25% ranged damage at 1000"],
		"perks": ["Quick Shot", "Piercing Arrow", "Rain of Arrows",
			"Starfall Volley"]},
	"shield_guard": {"cat": "combat", "name": "Shield Guard",
		"icon": "🛡", "kinds": [],
		"desc": "Guard craft: blocks and parries harden into a wall your party can stand behind.",
		"train": "Block, parry and dodge through attacks.",
		"effect": ["defense_mult", 0.20, "+20% defense at 1000"],
		"perks": ["Firm Stance", "Shield Bash", "Aegis Wall",
			"Unbroken Bulwark"]},
	"martial_arts": {"cat": "combat", "name": "Martial Arts",
		"icon": "✊", "kinds": [],
		"requires": {"dagger": 300},
		"desc": "Empty-hand techniques learned from dagger footwork. Never disarmed.",
		"train": "Dodge through danger and land sword skills.",
		"effect": ["crit_chance_bonus", 0.10, "+10% crit chance at 1000"],
		"perks": ["Flash Blow", "Embracer", "Meteor Strike",
			"Dragon Ascent"]},
	# ---- Passive ----------------------------------------------------------
	"battle_healing": {"cat": "passive", "name": "Battle Healing",
		"icon": "✚",
		"desc": "Wounds knit themselves while you fight. Slow, silent, lifesaving.",
		"train": "Survive combat — healing ticks while equipped in danger.",
		"effect": ["hp_regen_per_sec", 2.5, "+2.5 HP/s at 1000"],
		"perks": ["Second Wind", "Steady Pulse", "Undying March",
			"Phoenix Heart"]},
	"detection": {"cat": "passive", "name": "Detection",
		"icon": "◎",
		"desc": "Sense enemies, traps and hidden things before they sense you. Opens Night Vision at 250.",
		"train": "Spot enemies and hidden things first.",
		"effect": ["detection_radius_mult", 0.60, "+60% detection radius at 1000"],
		"perks": ["Keen Ear", "Trap Sense", "Ambush Warning",
			"All-Seeing Eye"]},
	"night_vision": {"cat": "passive", "name": "Night Vision",
		"icon": "☽", "requires": {"detection": 250},
		"desc": "Darkness stops being a wall. Dungeons and night fields open up.",
		"train": "Explore and fight in darkness.",
		"effect": ["detection_radius_mult", 0.40, "+40% detection radius at 1000"],
		"perks": ["Dim Sight", "Shadow Shapes", "Moon Eyes",
			"Midnight Clarity"]},
	"sprinting": {"cat": "passive", "name": "Sprinting",
		"icon": "➤",
		"desc": "Legs that eat distance. Faster travel, cheaper stamina.",
		"train": "Sprint — distance is the teacher.",
		"effect": ["move_speed_mult", 0.12, "+12% move speed at 1000"],
		"perks": ["Long Stride", "Wind Runner", "Marathon Heart",
			"Storm Chaser"]},
	"acrobatics": {"cat": "passive", "name": "Acrobatics",
		"icon": "❖",
		"desc": "Climb, glide and fall like the castle was built for you.",
		"train": "Climb, glide, grapple and dodge.",
		"effect": ["stamina_regen_mult", 0.30, "+30% stamina regen at 1000"],
		"perks": ["Soft Landing", "Wall Runner", "Sky Dancer",
			"Gravity Defied"]},
	"hiding": {"cat": "passive", "name": "Hiding",
		"icon": "◐",
		"desc": "Become uninteresting to monsters. Opens Lockpicking at 150.",
		"train": "Slip past enemies unseen.",
		"effect": ["stealth_mult", 0.50, "+50% stealth at 1000"],
		"perks": ["Quiet Step", "Blend In", "Vanish", "Ghost of Aincrad"]},
	"meditation": {"cat": "passive", "name": "Meditation",
		"icon": "☯", "requires": {"battle_healing": 200},
		"desc": "Breath control that refills mana and steadies the mind.",
		"train": "Regenerate mana and heal between fights.",
		"effect": ["mana_regen_mult", 0.40, "+40% mana regen at 1000"],
		"perks": ["Calm Breath", "Still Water", "Empty Mind",
			"Enlightenment"]},
	# ---- Non-combat -------------------------------------------------------
	"blacksmithing": {"cat": "noncombat", "name": "Blacksmithing",
		"icon": "⚒",
		"desc": "Forge and enhance weapons and armor at the anvil. Quality follows mastery.",
		"train": "Enhance and repair gear at a smithy.",
		"effect": ["craft_quality_bonus", 0.25, "+25% craft quality at 1000"],
		"perks": ["True Edge", "Tempered Steel", "Masterwork",
			"Legendary Smith"]},
	"alchemy": {"cat": "noncombat", "name": "Alchemy",
		"icon": "⚗",
		"desc": "Brew potions and elixirs; stronger draughts from the same herbs.",
		"train": "Brew at cauldrons and alchemy benches.",
		"effect": ["brew_bonus", 0.30, "+30% brew potency at 1000"],
		"perks": ["Clean Brew", "Double Draught", "Elixir Craft",
			"Philosopher's Hand"]},
	"cooking": {"cat": "noncombat", "name": "Cooking",
		"icon": "♨",
		"desc": "Campfire meals that restore more and buff longer.",
		"train": "Cook at campfires.",
		"effect": ["cook_bonus", 0.30, "+30% meal effect at 1000"],
		"perks": ["Campfire Basics", "Hearty Stew", "Banquet Craft",
			"Legendary Chef"]},
	"fishing": {"cat": "noncombat", "name": "Fishing",
		"icon": "≈",
		"desc": "Patience at the water's edge: rarer catches, calmer days.",
		"train": "Fish in lakes and rivers.",
		"effect": ["fish_bonus", 0.35, "+35% catch quality at 1000"],
		"perks": ["Patient Cast", "Rare Bite", "Trophy Hunter",
			"Lord of the Lake"]},
	"gathering": {"cat": "noncombat", "name": "Gathering",
		"icon": "❀",
		"desc": "Herbs, ore and materials — find more, waste less.",
		"train": "Gather herbs, ore and materials.",
		"effect": ["gather_yield_mult", 0.40, "+40% gather yield at 1000"],
		"perks": ["Sharp Eye", "Double Harvest", "Rare Finds",
			"Nature's Favorite"]},
	"appraisal": {"cat": "noncombat", "name": "Appraisal",
		"icon": "🔍",
		"desc": "Read an item's true worth at a glance. Never be cheated again.",
		"train": "Appraise gear and loot.",
		"effect": ["appraise_bonus", 0.30, "+30% appraisal accuracy at 1000"],
		"perks": ["Fair Price", "Hidden Stats", "Forgery Sense",
			"True Value"]},
	"negotiation": {"cat": "noncombat", "name": "Negotiation",
		"icon": "◉",
		"desc": "Buy low, sell high, smile doing it. Merchants respect mastery.",
		"train": "Trade with merchants and players.",
		"effect": ["sell_price_mult", 0.20, "+20% sell prices at 1000"],
		"perks": ["Friendly Face", "Haggler", "Merchant Prince",
			"Golden Tongue"]},
	"lockpicking": {"cat": "noncombat", "name": "Lockpicking",
		"icon": "✧", "requires": {"hiding": 150},
		"desc": "Locked chests and doors are suggestions. Learned from moving unseen.",
		"train": "Pick locks on chests and doors.",
		"effect": ["lockpick_bonus", 0.40, "+40% lockpick success at 1000"],
		"perks": ["Simple Pins", "Trap Disarm", "Vault Cracker",
			"Master Thief"]},
	"tailoring": {"cat": "noncombat", "name": "Tailoring",
		"icon": "✂", "requires": {"gathering": 150},
		"desc": "Capes, cloth armor and repairs from gathered materials.",
		"train": "Craft and repair cloth gear.",
		"effect": ["craft_quality_bonus", 0.15, "+15% craft quality at 1000"],
		"perks": ["Neat Stitch", "Reinforced Weave", "Noble Garb",
			"Master Tailor"]},
}

## Identity defaults: mastery 0 / nothing equipped == current balance.
const DEFAULT_MODIFIERS := {
	"defense_mult": 1.0, "crit_chance_bonus": 0.0,
	"hp_regen_per_sec": 0.0, "detection_radius_mult": 1.0,
	"move_speed_mult": 1.0, "stamina_regen_mult": 1.0,
	"stealth_mult": 1.0, "mana_regen_mult": 1.0,
	"craft_quality_bonus": 0.0, "brew_bonus": 0.0, "cook_bonus": 0.0,
	"fish_bonus": 0.0, "gather_yield_mult": 1.0, "appraise_bonus": 0.0,
	"sell_price_mult": 1.0, "lockpick_bonus": 0.0,
}

## Gameplay verb -> [skill_id or "weapon", base gain]. "weapon" resolves
## through the equipped style matching ctx.kind.
const EVENT_TRAINING := {
	"melee_hit": ["weapon", 1.2], "melee_kill": ["weapon", 4.0],
	"sword_skill": ["weapon", 2.0], "ranged_hit": ["bow", 1.4],
	"dodge": ["acrobatics", 0.8], "block": ["shield_guard", 1.5],
	"sprint": ["sprinting", 0.35], "climb": ["acrobatics", 0.6],
	"heal_tick": ["battle_healing", 0.5], "detect": ["detection", 1.0],
	"hide": ["hiding", 1.0], "darkness": ["night_vision", 0.5],
	"meditate": ["meditation", 0.6], "craft": ["blacksmithing", 6.0],
	"brew": ["alchemy", 5.0], "cook": ["cooking", 5.0],
	"fish": ["fishing", 5.0], "gather": ["gathering", 3.0],
	"appraise": ["appraisal", 2.5], "trade": ["negotiation", 2.0],
	"lockpick": ["lockpicking", 6.0], "tailor": ["tailoring", 5.0],
}

var player_level := 1
var slots: Array = []  # SLOT_COUNT entries, skill_id or ""
var mastery := {}  # skill_id -> float 0..1000 (only trained skills stored)


func _init(p_level := 1) -> void:
	player_level = maxi(1, p_level)
	slots.resize(SLOT_COUNT)
	for i in SLOT_COUNT:
		slots[i] = DEFAULT_SLOTS[i] if i < DEFAULT_SLOTS.size() else ""


# ---- Catalog queries --------------------------------------------------------

static func skill_def(skill_id: String) -> Dictionary:
	return SKILLS.get(skill_id, {})


static func category_def(cat_id: String) -> Dictionary:
	for c in CATEGORIES:
		if c.id == cat_id:
			return c
	return {}


static func skills_in_category(cat_id: String) -> Array:
	var out: Array = []
	for skill_id in SKILLS:
		if SKILLS[skill_id].cat == cat_id:
			out.append(skill_id)
	return out


static func rank_name(value: float) -> String:
	var rank := 0
	for m in MILESTONES:
		if value >= float(m):
			rank += 1
	return RANKS[rank]


## Next milestone above value, or -1 at Grandmaster.
static func next_milestone(value: float) -> int:
	for m in MILESTONES:
		if value < float(m):
			return m
	return -1


## Technique/perk names already earned at this mastery.
static func earned_perks(skill_id: String, value: float) -> Array:
	var perks: Array = skill_def(skill_id).get("perks", [])
	var out: Array = []
	for i in mini(perks.size(), MILESTONES.size()):
		if value >= float(MILESTONES[i]):
			out.append(perks[i])
	return out


static func validate_catalog() -> Array:
	var problems: Array = []
	for skill_id in SKILLS:
		var def: Dictionary = SKILLS[skill_id]
		if category_def(str(def.cat)).is_empty():
			problems.append("%s: unknown category" % skill_id)
		for req_id in def.get("requires", {}):
			if not SKILLS.has(req_id):
				problems.append("%s: requires unknown %s"
					% [skill_id, req_id])
			elif req_id == skill_id:
				problems.append("%s: requires itself" % skill_id)
		var eff: Array = def.get("effect", [])
		if eff.size() != 3:
			problems.append("%s: effect must be [key, value, label]"
				% skill_id)
		elif str(eff[0]) != "weapon_damage" \
				and not DEFAULT_MODIFIERS.has(str(eff[0])):
			problems.append("%s: unknown modifier %s" % [skill_id, eff[0]])
		if (def.get("perks", []) as Array).size() != MILESTONES.size():
			problems.append("%s: needs %d perks" % [skill_id,
				MILESTONES.size()])
		if str(def.get("train", "")) == "":
			problems.append("%s: missing train hint" % skill_id)
	for skill_id in DEFAULT_SLOTS:
		if not SKILLS.has(skill_id):
			problems.append("default slot unknown skill %s" % skill_id)
	if SLOT_LEVELS.size() != SLOT_COUNT:
		problems.append("SLOT_LEVELS must have %d entries" % SLOT_COUNT)
	return problems


# ---- Slots ------------------------------------------------------------------

func unlocked_slot_count() -> int:
	var n := 0
	for lv in SLOT_LEVELS:
		if player_level >= int(lv):
			n += 1
	return n


func slot_unlocked(index: int) -> bool:
	return index >= 0 and index < SLOT_COUNT \
		and player_level >= int(SLOT_LEVELS[index])


func slot_of(skill_id: String) -> int:
	return slots.find(skill_id)


func is_equipped(skill_id: String) -> bool:
	var idx := slot_of(skill_id)
	return idx >= 0 and slot_unlocked(idx)


func equipped_skills() -> Array:
	var out: Array = []
	for i in SLOT_COUNT:
		if slot_unlocked(i) and str(slots[i]) != "":
			out.append(str(slots[i]))
	return out


## Call on level-up / load. Returns newly unlocked slot count (0+).
func set_level(p_level: int) -> int:
	var before := unlocked_slot_count()
	player_level = maxi(1, p_level)
	var gained := maxi(0, unlocked_slot_count() - before)
	if gained > 0:
		slots_changed.emit()
		modifiers_changed.emit(modifiers())
	return gained


## Is the unlock chain met? {ok, reason} — reason is player-facing.
func can_equip(skill_id: String) -> Dictionary:
	var def := skill_def(skill_id)
	if def.is_empty():
		return {"ok": false, "reason": "Unknown skill."}
	for req_id in def.get("requires", {}):
		var need := float(def.requires[req_id])
		if mastery_of(req_id) < need:
			return {"ok": false, "reason": "Locked — needs %s mastery %d (you have %d)."
				% [skill_def(req_id).name, int(need),
					int(mastery_of(req_id))]}
	if player_level < int(def.get("level", 1)):
		return {"ok": false, "reason": "Locked — needs Level %d."
			% int(def.level)}
	return {"ok": true, "reason": ""}


func is_available(skill_id: String) -> bool:
	return can_equip(skill_id).ok


## Equip into a slot (default: first empty unlocked slot, else the
## selected/first unlocked slot replaces its occupant). Mastery of the
## replaced skill is kept. Returns {ok, slot, replaced, msg}.
func equip(skill_id: String, slot_index := -1) -> Dictionary:
	var check := can_equip(skill_id)
	if not check.ok:
		return {"ok": false, "slot": -1, "replaced": "",
			"msg": check.reason}
	var existing := slot_of(skill_id)
	if existing >= 0:
		return {"ok": false, "slot": existing, "replaced": "",
			"msg": "%s is already in slot %d."
				% [skill_def(skill_id).name, existing + 1]}
	var target := slot_index
	if target < 0:
		target = -1
		for i in SLOT_COUNT:
			if slot_unlocked(i) and str(slots[i]) == "":
				target = i
				break
		if target < 0:
			return {"ok": false, "slot": -1, "replaced": "",
				"msg": "All %d unlocked slots are full — pick a slot to replace."
					% unlocked_slot_count()}
	if not slot_unlocked(target):
		return {"ok": false, "slot": target, "replaced": "",
			"msg": "Slot %d unlocks at Level %d."
				% [target + 1, int(SLOT_LEVELS[target])]}
	var replaced := str(slots[target])
	slots[target] = skill_id
	slots_changed.emit()
	modifiers_changed.emit(modifiers())
	var msg := "%s equipped in slot %d." % [skill_def(skill_id).name,
		target + 1]
	if replaced != "":
		msg += " %s unequipped (mastery kept)." \
			% skill_def(replaced).name
	return {"ok": true, "slot": target, "replaced": replaced, "msg": msg}


func unequip(slot_index: int) -> Dictionary:
	if slot_index < 0 or slot_index >= SLOT_COUNT \
			or str(slots[slot_index]) == "":
		return {"ok": false, "msg": "That slot is already empty."}
	var removed := str(slots[slot_index])
	slots[slot_index] = ""
	slots_changed.emit()
	modifiers_changed.emit(modifiers())
	return {"ok": true, "msg": "%s unequipped — mastery %d kept."
		% [skill_def(removed).name, int(mastery_of(removed))]}


func swap_slots(a: int, b: int) -> bool:
	if a < 0 or b < 0 or a >= SLOT_COUNT or b >= SLOT_COUNT or a == b:
		return false
	var tmp = slots[a]
	slots[a] = slots[b]
	slots[b] = tmp
	slots_changed.emit()
	modifiers_changed.emit(modifiers())
	return true


# ---- Mastery / training -----------------------------------------------------

func mastery_of(skill_id: String) -> float:
	return clampf(float(mastery.get(skill_id, 0.0)), 0.0, MASTERY_MAX)


func total_mastery() -> float:
	var total := 0.0
	for skill_id in mastery:
		total += mastery_of(skill_id)
	return total


## Train by use. Only equipped skills grow. Gain diminishes toward
## 1000: gain = base * (1 - mastery/1250), so early ranks come fast
## and Grandmaster is a long climb. Returns the full event report.
func train(skill_id: String, base_amount: float) -> Dictionary:
	var def := skill_def(skill_id)
	if def.is_empty() or base_amount <= 0.0:
		return {"ok": false, "gained": 0.0, "mastery": 0.0,
			"milestones": [], "newly_unlocked": [], "msg": ""}
	if not is_equipped(skill_id):
		return {"ok": false, "gained": 0.0,
			"mastery": mastery_of(skill_id), "milestones": [],
			"newly_unlocked": [],
			"msg": "%s is not equipped — slot it to train it." % def.name}
	var before := mastery_of(skill_id)
	if before >= MASTERY_MAX:
		return {"ok": false, "gained": 0.0, "mastery": before,
			"milestones": [], "newly_unlocked": [],
			"msg": "%s is already Grandmaster (1000)." % def.name}
	var available_before := _available_set()
	var gained := base_amount * (1.0 - before / 1250.0)
	var after := minf(MASTERY_MAX, before + gained)
	gained = after - before
	mastery[skill_id] = after
	var crossed: Array = []
	for m in MILESTONES:
		if before < float(m) and after >= float(m):
			crossed.append(m)
			milestone_reached.emit(skill_id, m)
	var newly: Array = []
	for other_id in SKILLS:
		if not available_before.has(other_id) and is_available(other_id):
			newly.append(other_id)
			skill_unlocked.emit(other_id)
	mastery_changed.emit(skill_id, after)
	modifiers_changed.emit(modifiers())
	var msg := ""
	if not crossed.is_empty():
		var perks: Array = def.perks
		var idx := MILESTONES.find(crossed[-1])
		msg = "%s mastery %d — %s! Technique: %s" % [def.name,
			int(after), rank_name(after), perks[idx]]
	if not newly.is_empty():
		var names: Array = []
		for nid in newly:
			names.append(skill_def(nid).name)
		msg += (" " if msg != "" else "") \
			+ "New skill unlocked: %s — equip it in [K]." \
			% ", ".join(PackedStringArray(names))
	return {"ok": true, "gained": gained, "mastery": after,
		"milestones": crossed, "newly_unlocked": newly, "msg": msg}


func _available_set() -> Dictionary:
	var out := {}
	for skill_id in SKILLS:
		if is_available(skill_id):
			out[skill_id] = true
	return out


## Resolve a weapon kind to the equipped style that trains it
## (highest mastery wins when two styles share a kind, e.g. dual).
func style_for_kind(kind: String) -> String:
	var best := ""
	var best_mastery := -1.0
	for skill_id in equipped_skills():
		var kinds: Array = skill_def(skill_id).get("kinds", [])
		if kinds.has(kind) and mastery_of(skill_id) > best_mastery:
			best = skill_id
			best_mastery = mastery_of(skill_id)
	return best


## Gameplay-verb training. ctx: {kind: weapon_kind, mult: float}.
## Unknown verbs / unequipped skills are silent no-ops (ok=false).
func train_event(event: String, ctx := {}) -> Dictionary:
	var spec: Array = EVENT_TRAINING.get(event, [])
	if spec.is_empty():
		return {"ok": false, "gained": 0.0, "mastery": 0.0,
			"milestones": [], "newly_unlocked": [], "msg": ""}
	var skill_id := str(spec[0])
	if skill_id == "weapon":
		skill_id = style_for_kind(str(ctx.get("kind", "sword")))
		if skill_id == "":
			return {"ok": false, "gained": 0.0, "mastery": 0.0,
				"milestones": [], "newly_unlocked": [], "msg": ""}
		# Sword skills also feed Martial Arts when it is slotted.
		if event == "sword_skill" and is_equipped("martial_arts"):
			train("martial_arts", 0.8)
		if event == "dodge":
			pass
	var amount := float(spec[1]) * float(ctx.get("mult", 1.0))
	var result := train(skill_id, amount)
	# Dodging also trains Shield Guard footwork when slotted.
	if event == "dodge" and is_equipped("shield_guard"):
		train("shield_guard", 0.5)
	return result


# ---- Modifiers --------------------------------------------------------------

## Flat dict from EQUIPPED skills only; identity at mastery 0.
func modifiers() -> Dictionary:
	var out := DEFAULT_MODIFIERS.duplicate()
	for skill_id in equipped_skills():
		var eff: Array = skill_def(skill_id).effect
		var key := str(eff[0])
		if key == "weapon_damage":
			continue
		var scaled := float(eff[1]) * mastery_of(skill_id) / MASTERY_MAX
		if key.ends_with("_mult"):
			out[key] = float(out[key]) + scaled
		else:
			out[key] = float(out[key]) + scaled
	return out


func modifier(key: String) -> float:
	return float(modifiers().get(key, DEFAULT_MODIFIERS.get(key, 1.0)))


## Damage multiplier for a weapon kind from its equipped style
## (1.0 when no matching style is slotted or mastery is 0).
func damage_mult_for_kind(kind: String) -> float:
	var style := style_for_kind(kind)
	if style == "":
		return 1.0
	var eff: Array = skill_def(style).effect
	if str(eff[0]) != "weapon_damage":
		return 1.0
	return 1.0 + float(eff[1]) * mastery_of(style) / MASTERY_MAX


## One-line summary for HUD/chat: "Slots 3/12 · One-Handed 123 …".
func summary_line() -> String:
	var parts: Array = []
	for skill_id in equipped_skills():
		parts.append("%s %d" % [skill_def(skill_id).name,
			int(mastery_of(skill_id))])
	return "Skill slots %d/%d unlocked · %s" % [unlocked_slot_count(),
		SLOT_COUNT, ", ".join(PackedStringArray(parts)) \
		if not parts.is_empty() else "none equipped"]


# ---- Save / load ------------------------------------------------------------

func to_dict() -> Dictionary:
	var saved_mastery := {}
	for skill_id in mastery:
		if mastery_of(skill_id) > 0.0:
			saved_mastery[skill_id] = snappedf(mastery_of(skill_id), 0.01)
	return {"version": 1, "slots": slots.duplicate(),
		"mastery": saved_mastery}


## Unknown-safe: unknown skills/mastery dropped and reported; duplicate
## slot entries keep the first; locked-slot skills are KEPT (inert
## until level catches up). Returns {loaded_slots, dropped}.
func from_dict(data: Dictionary, p_level := -1) -> Dictionary:
	if p_level > 0:
		player_level = maxi(1, p_level)
	mastery.clear()
	var dropped: Array = []
	var raw_mastery = data.get("mastery", {})
	if raw_mastery is Dictionary:
		for skill_id in raw_mastery:
			if SKILLS.has(str(skill_id)):
				mastery[str(skill_id)] = clampf(
					float(raw_mastery[skill_id]), 0.0, MASTERY_MAX)
			else:
				dropped.append(str(skill_id))
	slots.clear()
	slots.resize(SLOT_COUNT)
	for i in SLOT_COUNT:
		slots[i] = ""
	var raw_slots = data.get("slots", [])
	var loaded := 0
	if raw_slots is Array:
		for i in mini(raw_slots.size(), SLOT_COUNT):
			var skill_id := str(raw_slots[i])
			if skill_id == "":
				continue
			if not SKILLS.has(skill_id) or slots.has(skill_id):
				dropped.append(skill_id)
				continue
			slots[i] = skill_id
			loaded += 1
	slots_changed.emit()
	modifiers_changed.emit(modifiers())
	return {"loaded_slots": loaded, "dropped": dropped}


# ---- Screen -----------------------------------------------------------------
# Fixed 1280x720, absolute rects, zero overlap by construction:
#   tab strip 40..380 x 18..54 · title ribbon 430..850 · level 880..1240
#   left: 12 slots, 3 cols x 4 rows, x=40 pitch 126 w=118,
#         y=96 pitch 72 h=64 (ends y=376); explainer 392..624
#   right: category tabs y=62..94; catalog 3 cols x=440 pitch 266 w=258,
#          y=104 pitch 62 h=54, <=10 per category (ends y=352);
#          detail panel 440..1230 x 368..624
#   footer 636..682 (unequip | status | close)
# Click a slot to select it, then a catalog skill to equip it there
# (replacing the occupant; mastery kept). Clicking an equipped skill
# selects its slot. Hover/focus updates the detail panel.
# Mouse contract matches skill_tree.gd Screen exactly.

class Screen:
	extends Control
	signal closed
	signal changed

	var slots_ref  # BBSkillSlots (untyped: avoids cyclic type ref)
	var callbacks := {}
	var _slot_buttons: Array = []
	var _catalog_buttons := {}  # skill_id -> Button (current category)
	var _category_buttons := {}
	var _level_label: Label
	var _detail_title: Label
	var _detail_body: Label
	var _detail_bar_bg: ColorRect
	var _detail_bar_fill: ColorRect
	var _detail_bar_text: Label
	var _status_label: Label
	var _unequip_button: Button
	var _selected_slot := 0
	var _selected_skill := ""
	var _category := "combat"
	var _built := false
	var _opened_once := false
	## Set false only if closing returns to another menu (pause).
	var recapture_on_close := true

	const SLOT_X := 40.0
	const SLOT_PITCH_X := 126.0
	const SLOT_W := 118.0
	const SLOT_Y := 96.0
	const SLOT_PITCH_Y := 72.0
	const SLOT_H := 64.0
	const CAT_X := 440.0
	const CAT_PITCH_X := 266.0
	const CAT_W := 258.0
	const CAT_Y := 104.0
	const CAT_PITCH_Y := 62.0
	const CAT_H := 54.0

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		process_mode = Node.PROCESS_MODE_ALWAYS
		mouse_filter = MOUSE_FILTER_STOP

	func setup(p_slots, p_callbacks := {}) -> void:
		slots_ref = p_slots
		callbacks = p_callbacks
		_build()
		refresh()

	func open() -> void:
		_opened_once = true
		visible = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		refresh()
		_grab_initial_focus()

	func close() -> void:
		if not visible:
			return
		visible = false
		if recapture_on_close:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		closed.emit()
		var cb = callbacks.get("close", null)
		if cb is Callable and cb.is_valid():
			cb.call()

	func _notification(what: int) -> void:
		if what != NOTIFICATION_VISIBILITY_CHANGED or not _built:
			return
		if visible:
			_opened_once = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			refresh()
			_grab_initial_focus()
		elif _opened_once and recapture_on_close:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion \
				or event is InputEventMouseButton:
			accept_event()

	func _input(event: InputEvent) -> void:
		if not visible:
			return
		var key_event := event as InputEventKey
		if key_event != null and key_event.pressed and not key_event.echo \
				and key_event.keycode in [KEY_ESCAPE, KEY_K]:
			close()
			get_viewport().set_input_as_handled()

	func _grab_initial_focus() -> void:
		if _built and not _slot_buttons.is_empty():
			_slot_buttons[clampi(_selected_slot, 0,
				_slot_buttons.size() - 1)].grab_focus()

	func _place(control: Control, x: float, y: float, w: float,
			h: float) -> Control:
		control.position = Vector2(x, y)
		control.size = Vector2(w, h)
		add_child(control)
		return control

	func _build() -> void:
		var bg := ColorRect.new()
		bg.color = Color(0.02, 0.02, 0.03, 0.72)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel",
			UiKitRef.panel_style(true, true))
		panel.mouse_filter = MOUSE_FILTER_IGNORE
		_place(panel, 16, 12, 1248, 696)
		var brackets := UiKitRef.corner_brackets(UiKitRef.GOLD_DIM)
		brackets.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_place(brackets, 16, 12, 1248, 696)

		# Tab strip: Skill Slots (active) | Skill Tree (switch).
		var tab_slots := UiKitRef.button("◈ Skill Slots",
			Vector2(165, 36), true, 15)  # active tab (not disabled: no grey)
		_place(tab_slots, 40, 18, 165, 36)
		var tab_tree := UiKitRef.button("✦ Skill Tree",
			Vector2(165, 36), false, 15)
		tab_tree.pressed.connect(func() -> void:
			var cb = callbacks.get("tree", null)
			if cb is Callable and cb.is_valid():
				visible = false  # main shows the tree; no recapture
				cb.call())
		_place(tab_tree, 213, 18, 165, 36)

		var ribbon := PanelContainer.new()
		var ribbon_style := UiKitRef.panel_style(true) as AncientStyleBox
		ribbon_style.bg_color = Color(0.16, 0.10, 0.06, 0.98)
		ribbon_style.set_corner_radius_all(4)
		ribbon.add_theme_stylebox_override("panel", ribbon_style)
		ribbon.mouse_filter = MOUSE_FILTER_IGNORE
		_place(ribbon, 430, 12, 420, 42)
		var title := UiKitRef.label("SKILL SLOTS", 28,
			UiKitRef.GOLD_BRIGHT,
			{"title": true, "weight": 700, "spacing": 5.0,
				"align": HORIZONTAL_ALIGNMENT_CENTER, "shadow": true})
		_place(title, 430, 16, 420, 36)
		_level_label = UiKitRef.label("", 16, Color(0.42, 0.30, 0.12),
			{"serif": true, "align": HORIZONTAL_ALIGNMENT_RIGHT})
		_level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_place(_level_label, 880, 18, 360, 36)

		var slots_header := UiKitRef.label("EQUIPPED SLOTS", 16,
			Color(0.42, 0.30, 0.12),
			{"title": true, "weight": 700, "spacing": 2.0})
		_place(slots_header, SLOT_X, 64, 370, 24)
		for i in BBSkillSlots.SLOT_COUNT:
			var b := Button.new()
			b.add_theme_font_override("font", UiKitRef.body_font(true))
			b.add_theme_font_size_override("font_size", 11)
			b.add_theme_constant_override("line_spacing", 1)
			b.clip_text = true
			var idx := i
			b.pressed.connect(func() -> void: _on_slot_pressed(idx))
			b.mouse_entered.connect(func() -> void:
				var sid := str(slots_ref.slots[idx])
				if sid != "":
					show_skill(sid))
			b.focus_entered.connect(func() -> void:
				var sid := str(slots_ref.slots[idx])
				if sid != "":
					show_skill(sid))
			_place(b, SLOT_X + (i % 3) * SLOT_PITCH_X,
				SLOT_Y + int(i / 3.0) * SLOT_PITCH_Y, SLOT_W, SLOT_H)
			_slot_buttons.append(b)

		var explainer := UiKitRef.label(
			"Train by use: only equipped skills gain mastery (0–1000).\n"
			+ "Milestones 100 · 300 · 600 · 1000 unlock techniques.\n"
			+ "Advanced styles need mastery chains — e.g. Katana\n"
			+ "needs One-Handed 200, Dual Blades needs 600 + Dagger 200.\n\n"
			+ "Click a slot, then a skill on the right to equip it.\n"
			+ "Unequipping never loses mastery. New slots unlock\n"
			+ "at Lv 2 · 3 · 4 · 6 · 8 · 10 · 13 · 16 · 20.",
			14, Color(0.35, 0.25, 0.12), {"serif": true, "wrap": true})
		explainer.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_place(explainer, SLOT_X, 396, 370, 220)

		for ci in BBSkillSlots.CATEGORIES.size():
			var cat: Dictionary = BBSkillSlots.CATEGORIES[ci]
			var cb_btn := UiKitRef.button("%s %s" % [cat.icon, cat.title],
				Vector2(258, 32), false, 15)
			var cid := str(cat.id)
			cb_btn.pressed.connect(func() -> void: set_category(cid))
			_place(cb_btn, CAT_X + ci * CAT_PITCH_X, 62, CAT_W, 32)
			_category_buttons[cid] = cb_btn

		var detail_panel := PanelContainer.new()
		detail_panel.add_theme_stylebox_override("panel",
			UiKitRef.panel_style(false, false, 0.92))
		detail_panel.mouse_filter = MOUSE_FILTER_IGNORE
		_place(detail_panel, CAT_X, 368, 790, 256)
		_detail_title = UiKitRef.label("", 19, UiKitRef.GOLD_BRIGHT,
			{"title": true, "weight": 700})
		_place(_detail_title, CAT_X + 24, 382, 742, 30)
		_detail_bar_bg = ColorRect.new()
		_detail_bar_bg.color = Color(0.10, 0.08, 0.05, 0.95)
		_detail_bar_bg.mouse_filter = MOUSE_FILTER_IGNORE
		_place(_detail_bar_bg, CAT_X + 24, 414, 742, 20)
		_detail_bar_fill = ColorRect.new()
		_detail_bar_fill.color = Color(0.85, 0.62, 0.20, 0.98)
		_detail_bar_fill.mouse_filter = MOUSE_FILTER_IGNORE
		_place(_detail_bar_fill, CAT_X + 24, 414, 0, 20)
		_detail_bar_text = UiKitRef.label("", 13, UiKitRef.TEXT,
			{"align": HORIZONTAL_ALIGNMENT_CENTER})
		_detail_bar_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_place(_detail_bar_text, CAT_X + 24, 414, 742, 20)
		_detail_body = UiKitRef.label("", 15, UiKitRef.TEXT,
			{"wrap": true})
		_detail_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_place(_detail_body, CAT_X + 24, 442, 742, 172)

		_unequip_button = UiKitRef.button("Unequip slot",
			Vector2(230, 46), false, 15)
		_unequip_button.pressed.connect(_on_unequip_pressed)
		_place(_unequip_button, 40, 636, 230, 46)
		_status_label = UiKitRef.label(
			"Click a slot, then a skill to equip it.", 15,
			Color(0.42, 0.30, 0.12),
			{"serif": true, "italic": true,
				"align": HORIZONTAL_ALIGNMENT_CENTER})
		_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_status_label.clip_text = true
		_place(_status_label, 290, 636, 660, 46)
		var close_button := UiKitRef.button("Close  [Esc / K]",
			Vector2(268, 46), true, 16)
		close_button.pressed.connect(close)
		_place(close_button, 970, 636, 268, 46)
		_built = true
		_rebuild_catalog()
		_show_default_detail()

	func set_category(cat_id: String) -> void:
		_category = cat_id
		_rebuild_catalog()
		refresh()

	func _rebuild_catalog() -> void:
		for skill_id in _catalog_buttons:
			_catalog_buttons[skill_id].queue_free()
		_catalog_buttons.clear()
		var ids := BBSkillSlots.skills_in_category(_category)
		for n in ids.size():
			var skill_id := str(ids[n])
			var b := Button.new()
			b.add_theme_font_override("font", UiKitRef.body_font(true))
			b.add_theme_font_size_override("font_size", 14)
			b.add_theme_constant_override("line_spacing", 1)
			b.clip_text = true
			var sid := skill_id
			b.pressed.connect(func() -> void: _on_skill_pressed(sid))
			b.mouse_entered.connect(func() -> void: show_skill(sid))
			b.focus_entered.connect(func() -> void: show_skill(sid))
			_place(b, CAT_X + (n % 3) * CAT_PITCH_X,
				CAT_Y + int(n / 3.0) * CAT_PITCH_Y, CAT_W, CAT_H)
			_catalog_buttons[skill_id] = b

	func _show_default_detail() -> void:
		_selected_skill = ""
		_detail_title.text = "How skill slots work"
		_detail_body.text = "Twelve slots unlock as you level (3 at Lv1, " \
			+ "the 12th at Lv20). Equip any combat, passive or " \
			+ "non-combat skill; it trains by use toward 1000 mastery " \
			+ "only while equipped. Milestones grant techniques, and " \
			+ "mastery chains unlock advanced styles like Katana and " \
			+ "Dual Blades. Hover a skill for its requirement and " \
			+ "training method."
		_detail_bar_fill.size.x = 0.0
		_detail_bar_text.text = ""

	func show_skill(skill_id: String) -> void:
		if not _built:
			return
		var def := BBSkillSlots.skill_def(skill_id)
		if def.is_empty():
			return
		_selected_skill = skill_id
		var cat := BBSkillSlots.category_def(str(def.cat))
		var value: float = slots_ref.mastery_of(skill_id)
		var slot_idx: int = slots_ref.slot_of(skill_id)
		var state := "Equipped — slot %d" % (slot_idx + 1) \
			if slot_idx >= 0 else "Not equipped"
		var check: Dictionary = slots_ref.can_equip(skill_id)
		if not check.ok:
			state = str(check.reason)
		_detail_title.text = "%s %s — %s · %s" % [def.icon, def.name,
			cat.title, BBSkillSlots.rank_name(value)]
		_detail_bar_fill.size.x = 742.0 * value / BBSkillSlots.MASTERY_MAX
		var nxt := BBSkillSlots.next_milestone(value)
		_detail_bar_text.text = "Mastery %d / 1000%s" % [int(value),
			" · next milestone %d" % nxt if nxt > 0 else " · Grandmaster"]
		var earned := BBSkillSlots.earned_perks(skill_id, value)
		var perks: Array = def.perks
		var perk_line := "Techniques: "
		for i in perks.size():
			perk_line += "%s %s (%d)%s" % [
				"✓" if value >= float(BBSkillSlots.MILESTONES[i]) else "·",
				perks[i], int(BBSkillSlots.MILESTONES[i]),
				"  " if i < perks.size() - 1 else ""]
		_detail_body.text = "%s\nTrain: %s\nEffect: %s (now %s)\n%s\n%s" % [
			def.desc, def.train, str(def.effect[2]),
			_effect_now_text(skill_id), perk_line, state]
		if earned.is_empty():
			pass  # perk_line already shows locked state

	func _effect_now_text(skill_id: String) -> String:
		var def := BBSkillSlots.skill_def(skill_id)
		var eff: Array = def.effect
		var scaled: float = float(eff[1]) * slots_ref.mastery_of(skill_id) \
			/ BBSkillSlots.MASTERY_MAX
		if str(eff[0]).ends_with("_mult") \
				or str(eff[0]) == "weapon_damage":
			return "+%.1f%%" % (scaled * 100.0)
		return "+%.2f" % scaled

	func _button_style(bg: Color, border: Color, width: int,
			radius: int) -> StyleBoxFlat:
		var s := UiKitRef.button_style("normal")
		s.bg_color = bg
		s.border_color = border
		s.set_border_width_all(width)
		s.set_corner_radius_all(radius)
		s.set_content_margin_all(6.0)
		s.shadow_color = Color(0, 0, 0, 0.40)
		s.shadow_size = 4
		s.shadow_offset = Vector2(0, 2)
		return s

	func _style_button(b: Button, bg: Color, border: Color,
			font_color: Color, selected: bool, radius := 10) -> void:
		for state in ["normal", "hover", "pressed", "focus"]:
			var style := _button_style(
				bg.lightened(0.10) if state == "hover" else bg,
				UiKitRef.GOLD_BRIGHT if selected or state in ["hover",
					"focus"] else border,
				3 if selected else 1, radius)
			b.add_theme_stylebox_override(state, style)
		b.add_theme_color_override("font_color", font_color)
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_pressed_color", Color.WHITE)
		b.add_theme_color_override("font_focus_color", font_color)

	func refresh() -> void:
		if not _built or slots_ref == null:
			return
		_level_label.text = "Level %d · Slots %d/%d unlocked" % [
			slots_ref.player_level, slots_ref.unlocked_slot_count(),
			BBSkillSlots.SLOT_COUNT]
		for i in BBSkillSlots.SLOT_COUNT:
			var b: Button = _slot_buttons[i]
			var skill_id := str(slots_ref.slots[i])
			if not slots_ref.slot_unlocked(i):
				b.text = "Slot %d\n◆ Locked\nLv %d" % [i + 1,
					int(BBSkillSlots.SLOT_LEVELS[i])]
				b.tooltip_text = "Unlocks at Level %d." \
					% int(BBSkillSlots.SLOT_LEVELS[i])
				_style_button(b, Color(0.72, 0.62, 0.45, 0.95),
					Color(0.50, 0.38, 0.22), Color(0.38, 0.30, 0.20),
					i == _selected_slot)
			elif skill_id == "":
				b.text = "Slot %d\n— empty —\nclick, then a skill" % (i + 1)
				b.tooltip_text = "Empty slot. Select it, then click a skill."
				_style_button(b, Color(0.30, 0.22, 0.12, 0.95),
					Color(0.55, 0.43, 0.24), Color(0.85, 0.76, 0.58),
					i == _selected_slot)
			else:
				var def := BBSkillSlots.skill_def(skill_id)
				b.text = "%d %s %s\n%d/1000 · %s" % [i + 1, def.icon,
					str(def.name).replace(" Sword", ""),
					int(slots_ref.mastery_of(skill_id)),
					BBSkillSlots.rank_name(
						slots_ref.mastery_of(skill_id))]
				b.tooltip_text = "%s — mastery %d/1000. %s" % [def.name,
					int(slots_ref.mastery_of(skill_id)), def.train]
				_style_button(b, Color(0.23, 0.30, 0.14, 0.98),
					UiKitRef.GOLD, Color(0.98, 0.94, 0.82),
					i == _selected_slot)
		for cat_id in _category_buttons:
			var cb_btn: Button = _category_buttons[cat_id]
			var active: bool = cat_id == _category
			_style_button(cb_btn,
				Color(0.26, 0.17, 0.09, 0.98) if active
					else Color(0.76, 0.66, 0.48, 0.95),
				UiKitRef.GOLD_BRIGHT if active else Color(0.50, 0.38, 0.22),
				Color(0.98, 0.94, 0.82) if active
					else Color(0.38, 0.30, 0.20), active)
		for skill_id in _catalog_buttons:
			var b: Button = _catalog_buttons[skill_id]
			var def := BBSkillSlots.skill_def(skill_id)
			var cat := BBSkillSlots.category_def(str(def.cat))
			var c: Array = cat.color
			var cat_color := Color(c[0], c[1], c[2])
			var equipped: bool = slots_ref.slot_of(skill_id) >= 0
			var check: Dictionary = slots_ref.can_equip(skill_id)
			var line2: String
			if equipped:
				line2 = "Slot %d · %d/1000 ✓" % [
					slots_ref.slot_of(skill_id) + 1,
					int(slots_ref.mastery_of(skill_id))]
			elif check.ok:
				line2 = "%d/1000 · click to equip" \
					% int(slots_ref.mastery_of(skill_id))
			else:
				line2 = "Locked — see detail"
			b.text = "%s %s\n%s" % [def.icon, def.name, line2]
			b.tooltip_text = "%s\n%s\nTrain: %s" % [def.name, def.desc,
				def.train]
			if equipped:
				_style_button(b, Color(0.23, 0.30, 0.14, 0.98),
					UiKitRef.GOLD_BRIGHT, Color(0.98, 0.94, 0.82),
					skill_id == _selected_skill)
			elif check.ok:
				_style_button(b, Color(0.26, 0.17, 0.09, 0.98),
					cat_color.lightened(0.35), Color(0.98, 0.94, 0.82),
					skill_id == _selected_skill)
			else:
				_style_button(b, Color(0.76, 0.66, 0.48, 0.95),
					Color(0.50, 0.38, 0.22), Color(0.38, 0.30, 0.20),
					skill_id == _selected_skill)
		var sel_skill := str(slots_ref.slots[_selected_slot]) \
			if _selected_slot < BBSkillSlots.SLOT_COUNT else ""
		_unequip_button.text = "Unequip slot %d" % (_selected_slot + 1) \
			if sel_skill != "" else "Unequip (empty)"
		if _selected_skill != "":
			show_skill(_selected_skill)

	func _on_slot_pressed(index: int) -> void:
		_selected_slot = index
		if not slots_ref.slot_unlocked(index):
			_status_label.text = "Slot %d unlocks at Level %d." % [
				index + 1, int(BBSkillSlots.SLOT_LEVELS[index])]
		else:
			var skill_id := str(slots_ref.slots[index])
			_status_label.text = "Slot %d selected%s — click a skill to equip." \
				% [index + 1, " (%s)" % BBSkillSlots.skill_def(
					skill_id).name if skill_id != "" else " (empty)"]
			if skill_id != "":
				show_skill(skill_id)
		refresh()

	func _on_skill_pressed(skill_id: String) -> void:
		show_skill(skill_id)
		var existing: int = slots_ref.slot_of(skill_id)
		if existing >= 0:
			_selected_slot = existing
			_status_label.text = "%s is already in slot %d." % [
				BBSkillSlots.skill_def(skill_id).name, existing + 1]
			refresh()
			return
		var target := _selected_slot
		if not slots_ref.slot_unlocked(target):
			target = -1  # fall back to first empty unlocked slot
		var result: Dictionary = slots_ref.equip(skill_id, target)
		_status_label.text = str(result.msg)
		if result.ok:
			_selected_slot = int(result.slot)
			changed.emit()
			var cb = callbacks.get("changed", null)
			if cb is Callable and cb.is_valid():
				cb.call()
		refresh()
		show_skill(skill_id)

	func _on_unequip_pressed() -> void:
		var result: Dictionary = slots_ref.unequip(_selected_slot)
		_status_label.text = str(result.msg)
		if result.ok:
			changed.emit()
			var cb = callbacks.get("changed", null)
			if cb is Callable and cb.is_valid():
				cb.call()
		refresh()


## Build the panel (add to a CanvasLayer, toggle via open()/close()).
## callbacks: {"close": Callable, "tree": Callable, "changed": Callable}
func make_screen(callbacks := {}) -> Screen:
	var screen := Screen.new()
	screen.visible = false
	screen.setup(self, callbacks)
	return screen
