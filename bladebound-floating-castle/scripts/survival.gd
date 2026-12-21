class_name BBSurvival
extends Node
## Bladebound survival & status layer (Lane U1, night round 5).
##
## Hunger (100 = fed, 0 = starving) and fatigue (100 = rested,
## 0 = wiped out) drain while playing; sprinting, combat, climbing,
## swimming and night hours drain them faster. Food restores hunger
## and applies the buff already defined on the item in economy.gd
## (BBEconomy.consume returns {stat, amount, duration_sec} — this
## layer is the coordinator that finally applies it). Cooking uses
## BBEconomy.cook at the authored campfires. Sleep comes in three
## grades: inn tiers (BBEconomy.inn_rest), a bedroll in the wild
## (worse rest, hunger cost, bedroll wears out), and housing rest
## (Lane R3, untouched — main forwards its result here for fatigue).
##
## Status effects: poison (DoT), paralysis (cannot act), dazed
## (slow + weak), plus buffs might/swift/stone/regen/mp_regen/xp/
## stamina_regen and the passive well-fed / well-rested / hungry /
## tired states. Every active effect is a labelled chip under the
## player frame (3-letter tag + seconds, colour + text, never colour
## alone). Limb injury: six limbs, severity 0-3 (bruised/sprained/
## broken), rolled on real hits, each with a concrete penalty;
## splints, sleep and healing crystals mend them.
##
## Crystals (SAO-style consumables): healing crystal [8] full HP +
## cure poison/dazed + mend every limb one step; teleport crystal
## [9] returns to Emberfall plaza (also escapes the dungeon).
## Durability extension: bow shots, dash hits, blocks and hard
## landings wear gear too (economy_depth already owned the numbers);
## [0] field-repairs the most worn of weapon/armour/bedroll with a
## repair kit; the HUD shows W/A durability next to the meters.
##
## Poison/starvation floor HP at 1 (documented mercy rule: survival
## pressure disables you, it does not silently kill you — enemies
## still finish the job). All logic is pure/dict-based so tests run
## headless; HUD + props are built only when main asks.

const Economy = preload("res://scripts/economy.gd")
const HudIconRef := preload("res://scripts/hud_icons.gd")

signal message(text: String)

# ---- Tuning -----------------------------------------------------------------
const HUNGER_MAX := 100.0
const FATIGUE_MAX := 100.0
## Base drains per real second. A full belly lasts ~25 min idle,
## ~10 min of sprint/combat; a rested climber lasts ~21 min awake,
## less at night. One game day is 600 s, so eating twice a day and
## sleeping nightly is the intended rhythm, not a chore every minute.
const HUNGER_DRAIN := 0.067
const FATIGUE_DRAIN := 0.080
const LOW_AT := 35.0        # hungry / tired warnings + mild penalties
const CRITICAL_AT := 15.0   # starving / exhausted: hard penalties
const WELL_AT := 70.0       # well-fed / well-rested passive buffs
const STARVE_DPS := 0.45    # HP/s at hunger 0, floored at 1 HP
const POISON_DPS := 1.25
const BEDROLL_WEAR := 9.0   # condition lost per wild sleep
const WAKE_TIME := 0.30     # time_of_day fraction (07:12)

## Satiety restored per food item (economy.gd owns price/buff).
const FOOD_SATIETY := {
	"stew_hearty": 62.0, "pie_wheat": 55.0, "soup_sunpetal": 42.0,
	"skewer_riverfish": 48.0, "cheese_wheel": 38.0,
	"cooked_meat": 40.0, "bread_loaf": 30.0, "apple_sky": 14.0,
	"raw_meat": 18.0,
}
## Best-first eating order for the [6] quick-eat key.
const EAT_ORDER := ["stew_hearty", "pie_wheat", "skewer_riverfish",
	"soup_sunpetal", "cooked_meat", "cheese_wheel", "bread_loaf",
	"apple_sky", "raw_meat"]
## Campfire cooking priority (recipe ids in BBEconomy.RECIPES).
const COOK_ORDER := ["stew_hearty", "skewer_riverfish", "soup_sunpetal",
	"pie_wheat", "cooked_meat", "bread_baked"]
const ELIXIR_ORDER := ["elixir_might", "elixir_swift", "elixir_stone"]

## Authored campfires in main.gd (_build_env_lanes) — cooking spots.
const CAMPFIRES := [Vector3(-13.5, 0, 33.0), Vector3(-132, 0, -330),
	Vector3(202, 0, 148), Vector3(-258, 0, -188), Vector3(328, 0, -268)]

## Status effect definitions. kind: debuff|buff. tag is the HUD chip.
const EFFECTS := {
	"poison": {"name": "Poisoned", "tag": "PSN", "kind": "debuff",
		"color": Color(0.45, 0.95, 0.35), "default_sec": 12.0,
		"desc": "Venom burns: -1.25 HP/s. Antidote [7] cures it."},
	"paralysis": {"name": "Paralysed", "tag": "PAR", "kind": "debuff",
		"color": Color(1.0, 0.85, 0.25), "default_sec": 2.5,
		"desc": "Muscles locked: cannot move or attack."},
	"dazed": {"name": "Dazed", "tag": "DAZ", "kind": "debuff",
		"color": Color(0.75, 0.55, 1.0), "default_sec": 6.0,
		"desc": "Head ringing: -40% speed, -25% sword damage."},
	"might": {"name": "Might", "tag": "MGT", "kind": "buff",
		"color": Color(1.0, 0.55, 0.35), "default_sec": 180.0,
		"desc": "+20% sword damage."},
	"swift": {"name": "Swiftness", "tag": "SWF", "kind": "buff",
		"color": Color(0.45, 0.9, 1.0), "default_sec": 180.0,
		"desc": "+15% move speed, stamina drains slower."},
	"stone": {"name": "Stone Skin", "tag": "STN", "kind": "buff",
		"color": Color(0.75, 0.72, 0.65), "default_sec": 180.0,
		"desc": "-25% damage taken."},
	"regen": {"name": "Regeneration", "tag": "REG", "kind": "buff",
		"color": Color(0.5, 1.0, 0.6), "default_sec": 20.0,
		"desc": "HP mends over time (food)."},
	"mp_regen": {"name": "Mana Flow", "tag": "MP+", "kind": "buff",
		"color": Color(0.45, 0.65, 1.0), "default_sec": 25.0,
		"desc": "MP returns over time (food)."},
	"xp_boost": {"name": "Inspired", "tag": "XP+", "kind": "buff",
		"color": Color(1.0, 0.85, 0.4), "default_sec": 300.0,
		"desc": "Bonus XP from every source."},
	"stamina_boost": {"name": "Second Wind", "tag": "STA", "kind": "buff",
		"color": Color(0.65, 1.0, 0.45), "default_sec": 120.0,
		"desc": "Stamina regenerates faster."},
	"well_fed": {"name": "Well Fed", "tag": "FED", "kind": "buff",
		"color": Color(1.0, 0.7, 0.35), "default_sec": 0.0,
		"desc": "Full belly: +15% stamina regen."},
	"well_rested": {"name": "Well Rested", "tag": "RST", "kind": "buff",
		"color": Color(0.6, 0.75, 1.0), "default_sec": 0.0,
		"desc": "Slept well: +5% XP, +10% stamina regen."},
	"hungry": {"name": "Hungry", "tag": "HUN", "kind": "debuff",
		"color": Color(1.0, 0.6, 0.25), "default_sec": 0.0,
		"desc": "Eat something [6]: stamina regen suffers."},
	"starving": {"name": "Starving", "tag": "STRV", "kind": "debuff",
		"color": Color(1.0, 0.3, 0.2), "default_sec": 0.0,
		"desc": "Starving: HP drains, no HP regen. Eat now [6]."},
	"tired": {"name": "Tired", "tag": "TIR", "kind": "debuff",
		"color": Color(0.55, 0.6, 0.95), "default_sec": 0.0,
		"desc": "Find a bed or bedroll [Z]: speed and stamina suffer."},
	"exhausted": {"name": "Wiped Out", "tag": "WIP", "kind": "debuff",
		"color": Color(0.45, 0.4, 0.9), "default_sec": 0.0,
		"desc": "No sleep: slow, weak, stamina barely returns."},
}

## Limbs: severity 0 sound, 1 bruised, 2 sprained, 3 broken.
const LIMBS := {
	"head": {"name": "Head", "weight": 0.08,
		"desc": "Dazed easily, mana regen halved."},
	"torso": {"name": "Torso", "weight": 0.30,
		"desc": "Stamina regen reduced."},
	"arm_r": {"name": "Sword arm", "weight": 0.20,
		"desc": "Sword damage and swing speed reduced."},
	"arm_l": {"name": "Shield arm", "weight": 0.14,
		"desc": "Blocking costs more stamina."},
	"leg_l": {"name": "Left leg", "weight": 0.14,
		"desc": "Move speed reduced, sprint suffers."},
	"leg_r": {"name": "Right leg", "weight": 0.14,
		"desc": "Move speed reduced, sprint suffers."},
}
const SEVERITY_NAMES := ["sound", "bruised", "sprained", "broken"]

var hunger := 88.0
var fatigue := 92.0
var effects: Dictionary = {}   # id -> {remaining, amount, tick_acc}
var limbs: Dictionary = {}     # id -> severity int
var bedroll_condition := 100.0
var _warned := {}              # threshold id -> true (reset on recover)
var _rng := RandomNumberGenerator.new()

# HUD nodes (built by build_hud; null in headless logic tests).
var _hud_root: Control
var _food_fill: ColorRect
var _rest_fill: ColorRect
var _food_label: Label
var _rest_label: Label
var _dur_label: Label
var _dur_label2: Label
var _chip_row: HBoxContainer
var _chip_sig := ""
var _sleep_overlay: ColorRect
var _panel_layer: CanvasLayer
var _panel_label: Label
var _bedroll_node: Node3D


func _init() -> void:
	_rng.randomize()
	for limb_id in LIMBS:
		limbs[limb_id] = 0


# ---- Core tick --------------------------------------------------------------
## Advance survival by delta seconds. ctx keys (all optional):
## sprinting, in_combat, exerting (climb/swim/glide), night, resting
## (mounted/vehicle/sitting — drains halved). Returns
## {hp_delta, mp_delta, messages: Array[String]} for main to apply;
## hp_delta is floored by main at 1 HP (mercy rule, see header).
func tick(delta: float, ctx: Dictionary = {}) -> Dictionary:
	var out := {"hp_delta": 0.0, "mp_delta": 0.0, "messages": []}
	if delta <= 0.0:
		return out
	var exert := 1.0
	if bool(ctx.get("sprinting", false)):
		exert += 1.1
	if bool(ctx.get("in_combat", false)):
		exert += 0.7
	if bool(ctx.get("exerting", false)):
		exert += 0.8
	if bool(ctx.get("resting", false)):
		exert *= 0.5
	hunger = clampf(hunger - HUNGER_DRAIN * exert * delta, 0.0, HUNGER_MAX)
	var fatigue_mult := exert
	if bool(ctx.get("night", false)):
		fatigue_mult *= 1.45
	fatigue = clampf(fatigue - FATIGUE_DRAIN * fatigue_mult * delta,
		0.0, FATIGUE_MAX)
	# Timed effects.
	for effect_id in effects.keys():
		var entry: Dictionary = effects[effect_id]
		entry.remaining = float(entry.remaining) - delta
		match effect_id:
			"poison":
				out.hp_delta = float(out.hp_delta) - POISON_DPS * delta
			"regen":
				out.hp_delta = float(out.hp_delta) \
					+ float(entry.get("amount", 2.0)) * delta
			"mp_regen":
				out.mp_delta = float(out.mp_delta) \
					+ float(entry.get("amount", 2.0)) * delta
		if float(entry.remaining) <= 0.0:
			effects.erase(effect_id)
			if effect_id in ["poison", "paralysis", "dazed"]:
				out.messages.append("%s wears off."
					% str(EFFECTS[effect_id].name))
	# Starvation pressure.
	if hunger <= 0.0:
		out.hp_delta = float(out.hp_delta) - STARVE_DPS * delta
	# Threshold warnings, once per crossing.
	_warn(out, "hungry", hunger < LOW_AT and hunger >= CRITICAL_AT,
		"Your stomach growls — eat something [6].")
	_warn(out, "starving", hunger < CRITICAL_AT,
		"STARVING — eat now [6] or find a campfire to cook.")
	_warn(out, "tired", fatigue < LOW_AT and fatigue >= CRITICAL_AT,
		"Heavy eyelids — sleep at the inn or use a bedroll [Z].")
	_warn(out, "exhausted", fatigue < CRITICAL_AT,
		"WIPED OUT — you need sleep. Inn bed or bedroll [Z].")
	return out


func _warn(out: Dictionary, key: String, active: bool, text: String) -> void:
	if active and not bool(_warned.get(key, false)):
		_warned[key] = true
		out.messages.append(text)
	elif not active:
		_warned[key] = false


# ---- Derived multipliers (main folds these into its formulas) ---------------
func has_effect(effect_id: String) -> bool:
	return effects.has(effect_id)


func is_paralyzed() -> bool:
	return effects.has("paralysis")


func _amount(effect_id: String, fallback: float) -> float:
	if effects.has(effect_id):
		return float(effects[effect_id].get("amount", fallback))
	return 0.0


func speed_mult() -> float:
	if is_paralyzed():
		return 0.0
	var mult := 1.0 + _amount("swift", 0.15)
	if has_effect("dazed"):
		mult *= 0.60
	mult *= 1.0 - 0.11 * float(maxi(int(limbs.leg_l), int(limbs.leg_r)))
	if fatigue < CRITICAL_AT:
		mult *= 0.82
	elif fatigue < LOW_AT:
		mult *= 0.93
	if hunger < CRITICAL_AT:
		mult *= 0.90
	return clampf(mult, 0.0, 1.6)


func damage_mult() -> float:
	var mult := 1.0 + _amount("might", 0.20)
	if has_effect("dazed"):
		mult *= 0.75
	mult *= 1.0 - 0.10 * float(int(limbs.arm_r))
	if fatigue < CRITICAL_AT:
		mult *= 0.85
	return clampf(mult, 0.3, 1.8)


func damage_taken_mult() -> float:
	return clampf(1.0 + _amount("stone", -0.25), 0.4, 1.0)


func stamina_regen_mult() -> float:
	var mult := 1.0 + _amount("stamina_boost", 0.25)
	if hunger >= WELL_AT:
		mult *= 1.15
	elif hunger < CRITICAL_AT:
		mult *= 0.45
	elif hunger < LOW_AT:
		mult *= 0.75
	if fatigue >= WELL_AT:
		mult *= 1.10
	elif fatigue < CRITICAL_AT:
		mult *= 0.50
	elif fatigue < LOW_AT:
		mult *= 0.80
	mult *= 1.0 - 0.12 * float(int(limbs.torso))
	return clampf(mult, 0.15, 2.0)


func stamina_drain_mult() -> float:
	var mult := 1.0
	if has_effect("swift"):
		mult *= 0.80
	mult *= 1.0 + 0.15 * float(maxi(int(limbs.leg_l), int(limbs.leg_r)))
	if fatigue < LOW_AT:
		mult *= 1.25
	return mult


func mana_regen_mult() -> float:
	var mult := 1.0
	if int(limbs.head) >= 2:
		mult *= 0.5
	if fatigue < CRITICAL_AT:
		mult *= 0.7
	return mult


func xp_mult() -> float:
	var mult := 1.0 + _amount("xp_boost", 0.15)
	if fatigue >= WELL_AT:
		mult *= 1.05
	return mult


func block_stamina_cost(base: float) -> float:
	return base * (1.0 + 0.45 * float(int(limbs.arm_l)))


func swing_time_mult() -> float:
	return 1.0 + 0.16 * float(int(limbs.arm_r)) \
		+ (0.25 if has_effect("dazed") else 0.0)


## Passive HP regen gate: a starving or poisoned body does not mend.
func hp_regen_allowed() -> bool:
	return hunger >= CRITICAL_AT and not has_effect("poison")


# ---- Applying effects ---------------------------------------------------------
## Apply/refresh a status effect. duration <= 0 uses the def default;
## amount overrides the def magnitude (food/elixir buffs carry theirs).
func apply_effect(effect_id: String, duration := -1.0,
		amount := -999.0) -> Dictionary:
	if not EFFECTS.has(effect_id):
		return {"ok": false, "msg": "Unknown effect %s." % effect_id}
	var def: Dictionary = EFFECTS[effect_id]
	var secs := duration if duration > 0.0 else float(def.default_sec)
	if secs <= 0.0:
		return {"ok": false, "msg": "%s is passive." % str(def.name)}
	var kept_amount := amount
	if kept_amount <= -900.0 and effects.has(effect_id):
		kept_amount = float(effects[effect_id].get("amount", 0.0))
	effects[effect_id] = {"remaining": secs,
		"amount": kept_amount if kept_amount > -900.0 else 0.0}
	return {"ok": true, "msg": "%s! (%s)" % [str(def.name), str(def.desc)]}


func cure_effect(effect_id: String) -> bool:
	if effects.has(effect_id):
		effects.erase(effect_id)
		return true
	return false


## Map an economy buff dict {stat, amount, duration_sec} onto an
## effect. Instant stats (hp_flat) return as {instant_hp, instant_mp}.
func apply_buff(buff: Dictionary) -> Dictionary:
	var stat := str(buff.get("stat", ""))
	var amount := float(buff.get("amount", 0.0))
	var secs := float(buff.get("duration_sec", 0.0))
	match stat:
		"damage_mult":
			apply_effect("might", secs, amount)
		"speed_mult":
			apply_effect("swift", secs, amount)
		"damage_taken_mult":
			apply_effect("stone", secs, amount)
		"hp_regen":
			apply_effect("regen", secs, amount)
		"mp_regen":
			apply_effect("mp_regen", secs, amount)
		"xp_mult":
			apply_effect("xp_boost", secs, amount)
		"stamina_regen_mult":
			apply_effect("stamina_boost", secs, amount)
		"hp_flat":
			return {"ok": true, "instant_hp": amount, "instant_mp": amount}
		_:
			return {"ok": false, "msg": "No survival mapping for %s." % stat}
	return {"ok": true, "instant_hp": 0.0, "instant_mp": 0.0}


# ---- Limb injury --------------------------------------------------------------
func worst_limb() -> String:
	var worst := ""
	var worst_sev := 0
	for limb_id in LIMBS:
		if int(limbs[limb_id]) > worst_sev:
			worst_sev = int(limbs[limb_id])
			worst = limb_id
	return worst


func injured_limbs() -> Array:
	var out: Array = []
	for limb_id in LIMBS:
		if int(limbs[limb_id]) > 0:
			out.append(limb_id)
	return out


func _roll_limb(rng: RandomNumberGenerator) -> String:
	var roll := rng.randf()
	var acc := 0.0
	for limb_id in LIMBS:
		acc += float(LIMBS[limb_id].weight)
		if roll <= acc:
			return limb_id
	return "torso"


## A real hit landed for `dealt` HP. Rolls limb injury + dazed.
## Blocking mostly protects limbs. Returns {messages, limb, severity}.
## rng is injectable so tests are deterministic.
func on_hurt(dealt: float, blocking: bool,
		rng: RandomNumberGenerator = null) -> Dictionary:
	var r := rng if rng != null else _rng
	var out := {"messages": [], "limb": "", "severity": 0}
	if dealt < 6.0:
		return out
	var chance := clampf((dealt - 5.0) * 0.016, 0.0, 0.42)
	if blocking:
		chance *= 0.35
	if r.randf() < chance:
		var limb_id := _roll_limb(r)
		var sev := 1
		if dealt >= 26.0 and r.randf() < 0.45:
			sev = 2
		if dealt >= 40.0 and r.randf() < 0.30:
			sev = 3
		if sev > int(limbs[limb_id]):
			limbs[limb_id] = sev
			out.limb = limb_id
			out.severity = sev
			out.messages.append("%s %s! %s Splint [7], sleep, or a "
				% [str(LIMBS[limb_id].name), SEVERITY_NAMES[sev],
					str(LIMBS[limb_id].desc)]
				+ "healing crystal [8] mends it.")
			if limb_id == "head" and sev >= 2:
				apply_effect("dazed", 5.0)
	# Heavy blows ring your bell even without a limb injury.
	if dealt >= 20.0 and not blocking and r.randf() < 0.30 \
			and not has_effect("dazed"):
		apply_effect("dazed", 5.0)
		out.messages.append("Dazed by the blow!")
	return out


## Fall landing: legs take it. fall_speed is vertical m/s at impact.
func on_fall(fall_speed: float,
		rng: RandomNumberGenerator = null) -> Dictionary:
	var r := rng if rng != null else _rng
	var out := {"messages": [], "limb": "", "severity": 0}
	if fall_speed < 11.0:
		return out
	var limb_id := "leg_l" if r.randf() < 0.5 else "leg_r"
	var sev := 1 if fall_speed < 15.0 else (2 if fall_speed < 19.0 else 3)
	if sev > int(limbs[limb_id]):
		limbs[limb_id] = sev
		out.limb = limb_id
		out.severity = sev
		out.messages.append("Bad landing — %s %s!"
			% [str(LIMBS[limb_id].name).to_lower(), SEVERITY_NAMES[sev]])
	return out


## Mend every limb by `steps` severity (sleep / healing crystal).
func mend_limbs(steps: int) -> int:
	var mended := 0
	for limb_id in LIMBS:
		var before := int(limbs[limb_id])
		limbs[limb_id] = maxi(0, before - steps)
		if int(limbs[limb_id]) < before:
			mended += 1
	return mended


# ---- Eating, cooking, elixirs -------------------------------------------------
## Eat one specific item from inventory. Applies satiety + item buff.
## Raw meat is edible in desperation: 35% poison (rng injectable).
func eat(item_id: String, inventory: Dictionary,
		rng: RandomNumberGenerator = null) -> Dictionary:
	var r := rng if rng != null else _rng
	if not FOOD_SATIETY.has(item_id):
		return {"ok": false, "msg": "That is not food."}
	if int(inventory.get(item_id, 0)) <= 0:
		return {"ok": false, "msg": "You carry no %s."
			% str(Economy.item_def(item_id).get("name", item_id))}
	var instant_hp := 0.0
	var instant_mp := 0.0
	if item_id == "raw_meat":
		inventory[item_id] = int(inventory[item_id]) - 1
		if int(inventory[item_id]) <= 0:
			inventory.erase(item_id)
	else:
		var res: Dictionary = Economy.consume(item_id, inventory)
		if not bool(res.get("ok", false)):
			return res
		var applied := apply_buff(res.get("buff", {}))
		instant_hp = float(applied.get("instant_hp", 0.0))
		instant_mp = float(applied.get("instant_mp", 0.0))
	var before := hunger
	hunger = clampf(hunger + float(FOOD_SATIETY[item_id]), 0.0, HUNGER_MAX)
	var msg := "Ate %s (+%d food%s)." % [
		str(Economy.item_def(item_id).get("name", item_id)),
		int(round(hunger - before)),
		", well fed" if hunger >= WELL_AT else ""]
	if item_id == "raw_meat" and r.randf() < 0.35:
		apply_effect("poison", 10.0)
		msg += " The raw meat turns your stomach — POISONED!"
	return {"ok": true, "item": item_id, "msg": msg,
		"instant_hp": instant_hp, "instant_mp": instant_mp}


## [6] quick-eat: best food carried, cooked before raw.
func eat_best(inventory: Dictionary,
		rng: RandomNumberGenerator = null) -> Dictionary:
	for item_id in EAT_ORDER:
		if int(inventory.get(item_id, 0)) > 0:
			return eat(item_id, inventory, rng)
	return {"ok": false, "msg": "No food carried. Buy bread at the "
		+ "general store, hunt meat, or cook at a campfire [E]."}


## [N] drink the best elixir carried (might, then swift, then stone).
func drink_elixir(inventory: Dictionary) -> Dictionary:
	for item_id in ELIXIR_ORDER:
		if int(inventory.get(item_id, 0)) > 0:
			var res: Dictionary = Economy.consume(item_id, inventory)
			if not bool(res.get("ok", false)):
				return res
			apply_buff(res.get("buff", {}))
			return {"ok": true, "item": item_id,
				"msg": str(res.get("msg", "Elixir drunk."))}
	return {"ok": false, "msg": "No elixirs carried (alchemist sells them)."}


## Cook the best recipe the pack allows at a campfire.
func cook_best(inventory: Dictionary) -> Dictionary:
	for recipe_id in COOK_ORDER:
		var check: Dictionary = Economy.can_cook(recipe_id, inventory)
		if bool(check.get("ok", false)):
			var res: Dictionary = Economy.cook(recipe_id, inventory)
			res["recipe"] = recipe_id
			return res
	return {"ok": false, "msg": "Nothing to cook. Stew wants raw meat "
		+ "x2 + sunpetal; cooked meat wants raw meat x1. Hunt animals, "
		+ "gather herbs, then cook here."}


func nearest_campfire(pos: Vector3, max_dist := 3.6) -> Dictionary:
	var best := {}
	var best_dist := max_dist
	for i in CAMPFIRES.size():
		var fire_pos: Vector3 = CAMPFIRES[i]
		var d := Vector2(pos.x - fire_pos.x, pos.z - fire_pos.z).length()
		if d < best_dist:  # 2D only: stored fire y is 0, terrain varies
			best_dist = d
			best = {"index": i, "pos": fire_pos, "dist": d}
	return best


# ---- Cures and crystals ---------------------------------------------------------
## [7] field cure priority: poison -> antidote, else worst limb ->
## splint, else dazed -> antidote (clears the head too).
func field_cure(inventory: Dictionary) -> Dictionary:
	if has_effect("poison"):
		if int(inventory.get("antidote", 0)) <= 0:
			return {"ok": false, "msg": "Poisoned and no antidote! "
				+ "Alchemist / general store sells them."}
		_consume_one(inventory, "antidote")
		cure_effect("poison")
		return {"ok": true, "msg": "Antidote taken — poison cured."}
	var limb_id := worst_limb()
	if limb_id != "":
		if int(inventory.get("splint", 0)) <= 0:
			return {"ok": false, "msg": "%s is %s and you carry no "
				% [str(LIMBS[limb_id].name),
					SEVERITY_NAMES[int(limbs[limb_id])]]
				+ "splint (general store)."}
		_consume_one(inventory, "splint")
		limbs[limb_id] = maxi(0, int(limbs[limb_id]) - 2)
		return {"ok": true, "msg": "Splinted %s — now %s."
			% [str(LIMBS[limb_id].name).to_lower(),
				SEVERITY_NAMES[int(limbs[limb_id])]]}
	if has_effect("dazed"):
		if int(inventory.get("antidote", 0)) <= 0:
			return {"ok": false, "msg": "Dazed; an antidote would clear it."}
		_consume_one(inventory, "antidote")
		cure_effect("dazed")
		return {"ok": true, "msg": "Antidote clears your head."}
	return {"ok": false, "msg": "Nothing to cure. Antidote cures poison, "
		+ "splint mends limbs [7]."}


func _consume_one(inventory: Dictionary, item_id: String) -> void:
	inventory[item_id] = int(inventory.get(item_id, 0)) - 1
	if int(inventory[item_id]) <= 0:
		inventory.erase(item_id)


## [8] healing crystal: full HP (main applies hp_frac), cure poison
## and dazed, mend every limb one step, small fatigue lift.
func use_healing_crystal(inventory: Dictionary) -> Dictionary:
	if int(inventory.get("healing_crystal", 0)) <= 0:
		return {"ok": false, "msg": "No healing crystal carried "
			+ "(alchemist, 90 gold)."}
	_consume_one(inventory, "healing_crystal")
	cure_effect("poison")
	cure_effect("dazed")
	var mended := mend_limbs(1)
	fatigue = clampf(fatigue + 12.0, 0.0, FATIGUE_MAX)
	return {"ok": true, "hp_frac": 1.0, "mended": mended,
		"msg": "Healing crystal shatters — wounds close, venom fades%s."
			% (", limbs mend" if mended > 0 else "")}


## [9] teleport crystal: main moves the player to Emberfall plaza.
func use_teleport_crystal(inventory: Dictionary) -> Dictionary:
	if int(inventory.get("teleport_crystal", 0)) <= 0:
		return {"ok": false, "msg": "No teleport crystal carried "
			+ "(alchemist, 140 gold)."}
	_consume_one(inventory, "teleport_crystal")
	cure_effect("paralysis")
	return {"ok": true, "msg": "Teleport crystal flares — Emberfall!"}


# ---- Sleep ----------------------------------------------------------------------
## Plan + apply a sleep. kind: inn_floor|inn_bed|inn_suite|bedroll|
## bedroll_campfire|housing. Gold handling for inn tiers goes through
## BBEconomy.inn_rest; bedroll needs the item + condition. Returns
## {ok, gold, hp_frac, mp_frac, wake_time, xp_mult, duration_sec, msg}
## for main to apply (fractions are floors: sleep never lowers HP).
func sleep(kind: String, gold: int, inventory: Dictionary,
		reputation := 0) -> Dictionary:
	match kind:
		"inn_floor", "inn_bed", "inn_suite":
			var tier_id := kind.trim_prefix("inn_")
			var res: Dictionary = Economy.inn_rest(tier_id, gold, reputation)
			if not bool(res.get("ok", false)):
				return res
			var full := tier_id != "floor"
			fatigue = FATIGUE_MAX if full else maxf(fatigue, 62.0)
			hunger = clampf(hunger - (14.0 if full else 8.0), 0.0, HUNGER_MAX)
			cure_effect("poison")
			cure_effect("dazed")
			var mended := mend_limbs(1 if full else 0)
			var buff: Dictionary = res.get("buff", {})
			if not buff.is_empty():
				apply_buff(buff)
			res["mended"] = mended
			res["msg"] = str(res.msg) + (" Limbs mend overnight."
				if mended > 0 else "")
			return res
		"bedroll", "bedroll_campfire":
			if int(inventory.get("bedroll", 0)) <= 0:
				return {"ok": false, "gold": gold,
					"msg": "No bedroll carried (general store / inn, 55 gold)."}
			if bedroll_condition <= 0.0:
				return {"ok": false, "gold": gold,
					"msg": "Bedroll is worn through — field-repair it "
						+ "with a repair kit [0]."}
			var camp := kind == "bedroll_campfire"
			bedroll_condition = clampf(bedroll_condition - BEDROLL_WEAR,
				0.0, 100.0)
			fatigue = maxf(fatigue, 86.0 if camp else 74.0)
			hunger = clampf(hunger - 16.0, 0.0, HUNGER_MAX)
			cure_effect("dazed")
			var mended := mend_limbs(1) if camp else 0
			return {"ok": true, "gold": gold, "cost": 0,
				"hp_frac": 0.72 if camp else 0.58,
				"mp_frac": 0.80 if camp else 0.65,
				"wake_time": WAKE_TIME, "buff": {}, "mended": mended,
				"msg": ("You sleep by the campfire, warm and guarded."
					if camp else "You sleep rough under the floating isles.")
					+ " Bedroll %d%%." % int(round(bedroll_condition))}
		"housing":
			fatigue = FATIGUE_MAX
			hunger = clampf(hunger - 12.0, 0.0, HUNGER_MAX)
			cure_effect("poison")
			cure_effect("dazed")
			mend_limbs(1)
			return {"ok": true, "gold": gold, "hp_frac": 1.0,
				"mp_frac": 1.0, "wake_time": WAKE_TIME, "buff": {},
				"msg": "Home sleep: fatigue gone, limbs mend."}
	return {"ok": false, "gold": gold, "msg": "Cannot sleep like that."}


## Minutes of game time from tod until next WAKE_TIME (for calendar).
static func minutes_until_wake(time_of_day: float) -> float:
	var delta := WAKE_TIME - fmod(time_of_day, 1.0)
	if delta <= 0.02:
		delta += 1.0
	return delta * 1440.0


# ---- Save / load ------------------------------------------------------------------
func to_dict() -> Dictionary:
	var saved_effects := {}
	for effect_id in effects:
		saved_effects[effect_id] = {
			"remaining": float(effects[effect_id].remaining),
			"amount": float(effects[effect_id].get("amount", 0.0))}
	return {"hunger": hunger, "fatigue": fatigue,
		"effects": saved_effects, "limbs": limbs.duplicate(),
		"bedroll_condition": bedroll_condition}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	hunger = clampf(float(data.get("hunger", hunger)), 0.0, HUNGER_MAX)
	fatigue = clampf(float(data.get("fatigue", fatigue)), 0.0, FATIGUE_MAX)
	bedroll_condition = clampf(
		float(data.get("bedroll_condition", 100.0)), 0.0, 100.0)
	effects.clear()
	var saved: Dictionary = data.get("effects", {})
	for effect_id in saved:
		if EFFECTS.has(effect_id) and saved[effect_id] is Dictionary:
			var remaining := float(saved[effect_id].get("remaining", 0.0))
			if remaining > 0.0:
				effects[effect_id] = {"remaining": remaining,
					"amount": float(saved[effect_id].get("amount", 0.0))}
	var saved_limbs: Dictionary = data.get("limbs", {})
	for limb_id in LIMBS:
		limbs[limb_id] = clampi(int(saved_limbs.get(limb_id, 0)), 0, 3)
	_chip_sig = ""


## Lines for the inventory panel / survival panel.
func summary_lines(inventory: Dictionary) -> Array:
	var lines: Array = []
	lines.append("Food %d%% · Rest %d%% · Bedroll %d%%" % [
		int(round(hunger)), int(round(fatigue)),
		int(round(bedroll_condition))])
	var active := active_effect_ids()
	if active.is_empty():
		lines.append("Status: clear")
	else:
		var parts: Array = []
		for effect_id in active:
			var secs := ""
			if effects.has(effect_id):
				secs = " %ds" % int(ceil(float(effects[effect_id].remaining)))
			parts.append(str(EFFECTS[effect_id].name) + secs)
		lines.append("Status: " + ", ".join(PackedStringArray(parts)))
	var hurt := injured_limbs()
	if hurt.is_empty():
		lines.append("Limbs: all sound")
	else:
		var parts2: Array = []
		for limb_id in hurt:
			parts2.append("%s %s" % [str(LIMBS[limb_id].name),
				SEVERITY_NAMES[int(limbs[limb_id])]])
		lines.append("Limbs: " + ", ".join(PackedStringArray(parts2)))
	lines.append("Food carried: %s" % _carried_text(inventory, EAT_ORDER))
	lines.append("Cures/crystals: antidote x%d · splint x%d · "
		% [int(inventory.get("antidote", 0)),
			int(inventory.get("splint", 0))]
		+ "heal crystal x%d · teleport crystal x%d · repair kit x%d"
		% [int(inventory.get("healing_crystal", 0)),
			int(inventory.get("teleport_crystal", 0)),
			int(inventory.get("repair_kit", 0))])
	return lines


func _carried_text(inventory: Dictionary, order: Array) -> String:
	var parts: Array = []
	for item_id in order:
		var count := int(inventory.get(item_id, 0))
		if count > 0:
			parts.append("%s x%d" % [
				str(Economy.item_def(item_id).get("name", item_id)), count])
	return ", ".join(PackedStringArray(parts)) if not parts.is_empty() \
		else "none — buy bread, hunt, or cook [E at campfire]"


## Timed effects first (debuffs before buffs), then passive states,
## then limb chips. Drives both HUD chips and the panel.
func active_effect_ids() -> Array:
	var debuffs: Array = []
	var buffs: Array = []
	for effect_id in effects:
		if str(EFFECTS[effect_id].kind) == "debuff":
			debuffs.append(effect_id)
		else:
			buffs.append(effect_id)
	debuffs.sort()
	buffs.sort()
	var out: Array = []
	out.append_array(debuffs)
	out.append_array(buffs)
	if hunger < CRITICAL_AT:
		out.append("starving")
	elif hunger < LOW_AT:
		out.append("hungry")
	elif hunger >= WELL_AT:
		out.append("well_fed")
	if fatigue < CRITICAL_AT:
		out.append("exhausted")
	elif fatigue < LOW_AT:
		out.append("tired")
	elif fatigue >= WELL_AT:
		out.append("well_rested")
	return out


# ---- HUD: compact meters + status chips -------------------------------------------
## Cluster sits directly under the 280x112 player frame (party frames
## shift below it in main._layout_hud). Two 7px meters + one chip row:
## 280x40 total, no overlap with chat/hotbar/compass at 1280x720.
func build_hud(layer: CanvasLayer) -> void:
	_hud_root = Control.new()
	_hud_root.position = Vector2(16, 130)
	_hud_root.size = Vector2(304, 54)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hud_root)
	var plate := Panel.new()
	plate.size = Vector2(304, 54)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.055, 0.035, 0.92)
	style.border_color = Color(0.55, 0.42, 0.22, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	plate.add_theme_stylebox_override("panel", style)
	_hud_root.add_child(plate)
	_food_label = _hud_label(Vector2(10, 4), "")
	_food_label.visible = false
	_rest_label = _hud_label(Vector2(10, 20), "")
	_rest_label.visible = false
	# Hand-drawn symbols, no FOOD/REST/W/A words (tooltip explains).
	for spec in [["drumstick", Color(1.0, 0.62, 0.28), Vector2(8, 1), "Food"],
			["moon", Color(0.65, 0.75, 1.0), Vector2(8, 17), "Rest"],
			["sword", Color(0.85, 0.88, 0.95), Vector2(212, 1), "Weapon condition"],
			["shield", Color(0.75, 0.80, 0.95), Vector2(212, 17), "Armour condition"]]:
		var icon = HudIconRef.new(spec[0], spec[1], 15.0)
		icon.position = spec[2]
		icon.tooltip_text = spec[3]
		icon.mouse_filter = Control.MOUSE_FILTER_STOP
		_hud_root.add_child(icon)
	_food_fill = _hud_bar(Vector2(28, 6), 176.0, Color(1.0, 0.62, 0.28))
	_rest_fill = _hud_bar(Vector2(28, 22), 176.0, Color(0.55, 0.65, 1.0))
	_dur_label = _hud_label(Vector2(230, 2), "")
	_dur_label.size = Vector2(64, 14)
	_dur_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_dur_label.add_theme_font_size_override("font_size", 11)
	_dur_label2 = _hud_label(Vector2(230, 18), "")
	_dur_label2.size = Vector2(64, 14)
	_dur_label2.add_theme_font_size_override("font_size", 11)
	_chip_row = HBoxContainer.new()
	_chip_row.position = Vector2(10, 37)
	_chip_row.size = Vector2(284, 15)
	_chip_row.add_theme_constant_override("separation", 3)
	_chip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_chip_row)
	_sleep_overlay = ColorRect.new()
	_sleep_overlay.color = Color(0.01, 0.01, 0.03, 0.0)
	_sleep_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sleep_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sleep_overlay.visible = false  # alpha-0 full-rect still draws
	layer.add_child(_sleep_overlay)
	_hud_root.visible = false
	refresh_hud(100.0, 100.0)


func _hud_label(pos: Vector2, text: String) -> Label:
	var label := Label.new()
	label.position = pos
	label.size = Vector2(40, 14)
	label.text = text
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color(0.92, 0.85, 0.68))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(label)
	return label


func _hud_bar(pos: Vector2, width: float, color: Color) -> ColorRect:
	var bg := ColorRect.new()
	bg.position = pos
	bg.size = Vector2(width, 7)
	bg.color = Color(0.10, 0.09, 0.08, 0.92)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(bg)
	var fill := ColorRect.new()
	fill.position = pos + Vector2(1, 1)
	fill.size = Vector2(width - 2, 5)
	fill.color = color
	fill.set_meta("full_width", width - 2)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(fill)
	return fill


func set_hud_visible(v: bool) -> void:
	if _hud_root:
		_hud_root.visible = v


func hud_visible() -> bool:
	return _hud_root != null and _hud_root.visible


func set_sleep_fade(alpha: float) -> void:
	if _sleep_overlay:
		_sleep_overlay.color.a = clampf(alpha, 0.0, 1.0)
		_sleep_overlay.visible = _sleep_overlay.color.a > 0.001


## Cheap per-frame refresh; chips rebuild only when their signature
## (ids + whole seconds + limb severities) changes.
func refresh_hud(weapon_dur: float, armour_dur: float) -> void:
	if not _hud_root:
		return
	_set_meter(_food_fill, hunger / HUNGER_MAX,
		Color(1.0, 0.62, 0.28), hunger)
	_set_meter(_rest_fill, fatigue / FATIGUE_MAX,
		Color(0.55, 0.65, 1.0), fatigue)
	_food_label.text = ""
	_rest_label.text = ""
	var worst_dur := minf(weapon_dur, armour_dur)
	_dur_label.text = "%d%%" % int(round(weapon_dur))
	if _dur_label2:
		_dur_label2.text = "%d%%" % int(round(armour_dur))
	var dur_col := Color(1.0, 0.35, 0.25) if worst_dur < 25.0 \
		else Color(0.85, 0.80, 0.66)
	_dur_label.add_theme_color_override("font_color", dur_col)
	if _dur_label2:
		_dur_label2.add_theme_color_override("font_color", dur_col)
	var chips := _chip_data(weapon_dur, armour_dur)
	var sig := ""
	for chip in chips:
		sig += str(chip.text) + "|"
	if sig == _chip_sig:
		return
	_chip_sig = sig
	for child in _chip_row.get_children():
		child.queue_free()
	for chip in chips.slice(0, 4):  # status row: max 4, never overflow
		_chip_row.add_child(_make_chip(str(chip.text), chip.color,
			str(chip.get("icon", "star")), str(chip.get("tip", chip.text)),
			str(chip.get("secs", ""))))


func _set_meter(fill: ColorRect, frac: float, base: Color,
		value: float) -> void:
	if not fill:
		return
	fill.size.x = float(fill.get_meta("full_width")) \
		* clampf(frac, 0.0, 1.0)
	fill.color = Color(1.0, 0.30, 0.20) if value < CRITICAL_AT \
		else (Color(1.0, 0.75, 0.30) if value < LOW_AT else base)


func _chip_data(weapon_dur: float, armour_dur: float) -> Array:
	var chips: Array = []
	for effect_id in active_effect_ids():
		var def: Dictionary = EFFECTS[effect_id]
		var text := str(def.tag)
		var secs := ""
		if effects.has(effect_id):
			secs = "%ds" % int(ceil(float(effects[effect_id].remaining)))
			text += " " + secs
		var icon_map := {"poison": "skull", "paralysis": "bolt",
			"dazed": "spiral", "might": "sword", "swift": "feather",
			"stone": "rock", "regen": "heart", "mp_regen": "drop_plus",
			"xp_boost": "star", "stamina_boost": "bolt",
			"well_fed": "drumstick", "well_rested": "moon",
			"hungry": "drumstick", "starving": "skull",
			"tired": "moon", "exhausted": "moon"}
		chips.append({"text": text, "color": def.color, "secs": secs,
			"icon": str(icon_map.get(effect_id, "star")),
			"tip": "%s — %s" % [str(def.name), str(def.desc)]})
	for limb_id in injured_limbs():
		chips.append({"text": "%s %s" % [
			str(LIMBS[limb_id].name).to_upper().left(4),
			["", "!", "!!", "!!!"][int(limbs[limb_id])]],
			"color": Color(1.0, 0.45, 0.30), "icon": "cross",
			"secs": ["", "!", "!!", "!!!"][int(limbs[limb_id])],
			"tip": "%s injured — %s" % [str(LIMBS[limb_id].name),
				str(LIMBS[limb_id].desc)]})
	if weapon_dur <= 0.0:
		chips.append({"text": "WPN BROKEN", "color": Color(1, 0.3, 0.2), "icon": "sword", "secs": "✕", "tip": "Weapon broken — repair it"})
	elif weapon_dur < 25.0:
		chips.append({"text": "WPN WORN", "color": Color(1, 0.7, 0.3), "icon": "sword", "secs": "!", "tip": "Weapon worn — repair soon"})
	if armour_dur <= 0.0:
		chips.append({"text": "ARM BROKEN", "color": Color(1, 0.3, 0.2), "icon": "shield", "secs": "✕", "tip": "Armour broken — repair it"})
	elif armour_dur < 25.0:
		chips.append({"text": "ARM WORN", "color": Color(1, 0.7, 0.3), "icon": "shield", "secs": "!", "tip": "Armour worn — repair soon"})
	return chips


func _make_chip(text: String, color: Color, icon_kind := "star",
		tip := "", secs := "") -> PanelContainer:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	chip.tooltip_text = tip if tip != "" else text
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color.r, color.g, color.b, 0.20)
	style.border_color = Color(color.r, color.g, color.b, 0.95)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 4.0
	style.content_margin_right = 4.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	chip.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(row)
	var icon = HudIconRef.new(icon_kind, color.lightened(0.25), 13.0)
	row.add_child(icon)
	var label := Label.new()
	label.text = secs
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color",
		Color(1.0, 0.97, 0.90))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	return chip


# ---- Survival panel [P] -------------------------------------------------------------
func panel_open() -> bool:
	return _panel_layer != null and _panel_layer.visible


func toggle_panel(inventory: Dictionary, weapon_dur: float,
		armour_dur: float) -> bool:
	if panel_open():
		_panel_layer.visible = false
		return false
	if not _panel_layer:
		_panel_layer = CanvasLayer.new()
		_panel_layer.layer = 8
		add_child(_panel_layer)
		var bg := ColorRect.new()
		bg.color = Color(0.02, 0.02, 0.04, 0.66)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		_panel_layer.add_child(bg)
		var plate := Panel.new()
		plate.position = Vector2(375, 76)
		plate.size = Vector2(530, 568)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.10, 0.08, 0.05, 0.98)
		style.border_color = Color(0.72, 0.55, 0.28)
		style.set_border_width_all(2)
		style.set_corner_radius_all(10)
		plate.add_theme_stylebox_override("panel", style)
		_panel_layer.add_child(plate)
		_panel_label = Label.new()
		_panel_label.position = Vector2(405, 98)
		_panel_label.size = Vector2(472, 530)
		_panel_label.clip_text = true
		_panel_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_panel_label.add_theme_font_size_override("font_size", 13)
		_panel_label.add_theme_color_override("font_color",
			Color(0.95, 0.90, 0.76))
		_panel_layer.add_child(_panel_label)
	_panel_label.text = panel_text(inventory, weapon_dur, armour_dur)
	_panel_layer.visible = true
	return true


func panel_text(inventory: Dictionary, weapon_dur: float,
		armour_dur: float) -> String:
	var lines: Array = ["◆ SURVIVAL & STATUS", ""]
	lines.append("Food %d%%  %s" % [int(round(hunger)),
		_bar_text(hunger)])
	lines.append("Rest %d%%  %s" % [int(round(fatigue)),
		_bar_text(fatigue)])
	lines.append("Gear: weapon %d%% · armour %d%% · bedroll %d%%" % [
		int(round(weapon_dur)), int(round(armour_dur)),
		int(round(bedroll_condition))])
	lines.append("— Status effects —")
	var active := active_effect_ids()
	if active.is_empty():
		lines.append("Clear. No buffs, no afflictions.")
	for effect_id in active:
		var def: Dictionary = EFFECTS[effect_id]
		var secs := ""
		if effects.has(effect_id):
			secs = " (%ds)" % int(ceil(float(effects[effect_id].remaining)))
		lines.append("[%s] %s%s — %s" % [str(def.tag), str(def.name),
			secs, str(def.desc)])
	lines.append("— Limbs —")
	for limb_id in LIMBS:
		var sev := int(limbs[limb_id])
		lines.append("%s: %s%s" % [str(LIMBS[limb_id].name),
			SEVERITY_NAMES[sev],
			" — " + str(LIMBS[limb_id].desc) if sev > 0 else ""])
	for line in summary_lines(inventory).slice(3):
		lines.append(str(line))
	lines.append("[6] eat · [N] elixir · [7] cure · [8] heal crystal")
	lines.append("[9] teleport crystal · [0] field repair · [Z] bedroll")
	lines.append("Cook [E] at campfires · Sleep [E] at the Tavern bed")
	lines.append("[P] close")
	return "\n".join(PackedStringArray(lines))


static func _bar_text(value: float) -> String:
	var filled := clampi(int(round(value / 10.0)), 0, 10)
	return "[" + "=".repeat(filled) + "-".repeat(10 - filled) + "]"


# ---- World props ----------------------------------------------------------------------
## Cooking pots over the authored campfires so the [E] cook prompt
## has a visible anchor. height_fn(x, z) -> ground y (Terrain.height).
func build_world(parent: Node, height_fn: Callable) -> void:
	for fire_pos in CAMPFIRES:
		var ground := float(height_fn.call(fire_pos.x, fire_pos.z))
		var root := Node3D.new()
		root.position = Vector3(fire_pos.x, ground, fire_pos.z)
		parent.add_child(root)
		for i in 3:
			var angle := TAU * float(i) / 3.0 + 0.5
			var leg := MeshInstance3D.new()
			var leg_mesh := CylinderMesh.new()
			leg_mesh.top_radius = 0.035
			leg_mesh.bottom_radius = 0.035
			leg_mesh.height = 1.25
			leg_mesh.radial_segments = 6
			leg_mesh.material = _prop_mat(Color(0.28, 0.20, 0.12))
			leg.mesh = leg_mesh
			leg.position = Vector3(cos(angle) * 0.42, 0.58,
				sin(angle) * 0.42)
			leg.rotation.z = cos(angle) * 0.42
			leg.rotation.x = -sin(angle) * 0.42
			leg.visibility_range_end = 90.0
			root.add_child(leg)
		var pot := MeshInstance3D.new()
		var pot_mesh := SphereMesh.new()
		pot_mesh.radius = 0.34
		pot_mesh.height = 0.55
		pot_mesh.radial_segments = 12
		pot_mesh.rings = 8
		pot_mesh.material = _prop_mat(Color(0.16, 0.15, 0.17))
		pot.mesh = pot_mesh
		pot.position = Vector3(0, 0.78, 0)
		pot.visibility_range_end = 90.0
		root.add_child(pot)
		var stew := MeshInstance3D.new()
		var stew_mesh := CylinderMesh.new()
		stew_mesh.top_radius = 0.28
		stew_mesh.bottom_radius = 0.28
		stew_mesh.height = 0.05
		stew_mesh.radial_segments = 12
		stew_mesh.material = _prop_mat(Color(0.72, 0.42, 0.18))
		stew.mesh = stew_mesh
		stew.position = Vector3(0, 1.02, 0)
		stew.visibility_range_end = 90.0
		root.add_child(stew)


## Place (or move) the visible bedroll where the player camps.
func place_bedroll(parent: Node, pos: Vector3, rot_y: float) -> void:
	if _bedroll_node and is_instance_valid(_bedroll_node):
		_bedroll_node.queue_free()
	_bedroll_node = Node3D.new()
	_bedroll_node.position = pos
	_bedroll_node.rotation.y = rot_y
	parent.add_child(_bedroll_node)
	var mat_roll := MeshInstance3D.new()
	var roll_mesh := BoxMesh.new()
	roll_mesh.size = Vector3(0.85, 0.14, 2.1)
	roll_mesh.material = _prop_mat(Color(0.30, 0.42, 0.55))
	mat_roll.mesh = roll_mesh
	mat_roll.position = Vector3(0, 0.08, 0)
	_bedroll_node.add_child(mat_roll)
	var blanket := MeshInstance3D.new()
	var blanket_mesh := BoxMesh.new()
	blanket_mesh.size = Vector3(0.78, 0.09, 1.35)
	blanket_mesh.material = _prop_mat(Color(0.55, 0.25, 0.22))
	blanket.mesh = blanket_mesh
	blanket.position = Vector3(0, 0.17, 0.28)
	_bedroll_node.add_child(blanket)
	var pillow := MeshInstance3D.new()
	var pillow_mesh := BoxMesh.new()
	pillow_mesh.size = Vector3(0.55, 0.16, 0.42)
	pillow_mesh.material = _prop_mat(Color(0.88, 0.84, 0.74))
	pillow.mesh = pillow_mesh
	pillow.position = Vector3(0, 0.18, -0.78)
	_bedroll_node.add_child(pillow)
	var pack := MeshInstance3D.new()
	var pack_mesh := SphereMesh.new()
	pack_mesh.radius = 0.30
	pack_mesh.height = 0.55
	pack_mesh.radial_segments = 10
	pack_mesh.rings = 6
	pack_mesh.material = _prop_mat(Color(0.42, 0.32, 0.20))
	pack.mesh = pack_mesh
	pack.position = Vector3(0.65, 0.26, -0.7)
	_bedroll_node.add_child(pack)


static func _prop_mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	return mat
