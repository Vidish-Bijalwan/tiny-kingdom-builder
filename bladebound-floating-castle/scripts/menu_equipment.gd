class_name BBMenuEquipment
extends RefCounted
## Bladebound main menu / equipment / battle results (night round 5, Lane U3).
##
## Original gesture-menu design (no copied names, text or art): a ring of
## circular category buttons summoned with [Tab] or a middle-mouse swipe
## down, an equipment page with a 12-slot body diagram, an items page with
## real carry weight + per-item source tags, appraisal / enhancement
## notation on every worn piece, and a battle-results parchment shown when
## a boss or named villain falls.
##
## KEY CHOICE (documented): [Tab] is the main-menu key. [M] was the other
## candidate but is already the world map (main.gd KEY_M -> _toggle_map),
## and every other letter near the hand is taken (I/K/J/G/O/Y/B/T/V/X/H).
## Tab was completely unbound. Opening gestures: Tab, or hold middle-mouse
## and swipe down (the "draw the menu down" gesture); inside the menu a
## mouse drag-swipe toward a category selects it, releasing after a long
## swipe activates it. Click, wheel, arrow keys + Enter, and the category
## shortcut letters all work too. Esc / Tab closes.
##
## Data honesty: weights, sources, values and tiers are derived from the
## real tables (economy.gd ITEMS/VENDORS/RECIPES/NODE_TYPES/UPGRADE_TIERS,
## economy_depth.gd gear quality/enchant/durability) and the live ctx main
## passes in. Empty slots say so and where a piece can be earned; nothing
## is invented as owned. Encumbrance really slows movement (main.gd folds
## speed_factor_for() into its speed formula).
##
## Builders (snapshot panels, main rebuilds on change, PROCESS_MODE_ALWAYS
## so they work while the tree is paused):
##   make_menu(ctx, callbacks)       callbacks: category(id), close()
##   make_equipment(ctx, callbacks)  callbacks: category(id), close(),
##                                   appraise(slot_id), enhance(slot_id)
##   make_items(ctx, callbacks)      callbacks: category(id), close()
##   make_results(data, callbacks)   callbacks: close()
## ctx: {player_name, level, floor, gold, hp, max_hp, mp, max_mp, xp,
##       xp_next, inventory, weapon_name, shield_name, helmet_name, cape,
##       pauldrons, weapon_tier, armor_tier, gear_weapon, gear_armour,
##       appraised: {slot_id: bool}, selected_slot}

const UiKitRef = preload("res://scripts/ui_kit.gd")
# Self-alias so inner classes reach outer statics without depending on the
# global class-name cache having been imported first.
const MenuSelf = preload("res://scripts/menu_equipment.gd")
const Economy = preload("res://scripts/economy.gd")
const EconomyDepth = preload("res://scripts/economy_depth.gd")

## Ring order clockwise from top. key = existing shortcut that also opens
## the same screen directly (shown on the button); "" = menu-only page.
const CATEGORIES: Array = [
	{"id": "equipment", "label": "Equipment", "glyph": "⛨", "key": "",
		"hint": "12 worn slots on the body diagram"},
	{"id": "items", "label": "Items", "glyph": "▦", "key": "I",
		"hint": "Pack contents, weight and sources"},
	{"id": "skills", "label": "Skills", "glyph": "✦", "key": "K",
		"hint": "Sword skills and the skill tree"},
	{"id": "map", "label": "Map", "glyph": "◎", "key": "M",
		"hint": "Parchment world map and waypoints"},
	{"id": "quests", "label": "Quests", "glyph": "✎", "key": "J",
		"hint": "Quest book and objectives"},
	{"id": "guild", "label": "Guild", "glyph": "⚑", "key": "G",
		"hint": "Guilds of Floor 1 and your rank"},
	{"id": "friends", "label": "Friends", "glyph": "♥", "key": "O",
		"hint": "Climbers you know and requests"},
	{"id": "housing", "label": "Housing", "glyph": "⌂", "key": "⇧H",
		"hint": "Houses, furniture and storage"},
	{"id": "standing", "label": "Standing", "glyph": "♛", "key": "Y",
		"hint": "Faction standing and choices made"},
	{"id": "system", "label": "System", "glyph": "⚙", "key": "Esc",
		"hint": "Pause, settings, help, save, quit"},
]

## The 12 equipment slots. pos = normalised anchor inside the body-diagram
## rect; body = normalised point on the silhouette the leader line touches.
const SLOTS: Array = [
	{"id": "head", "label": "Head", "glyph": "♔",
		"pos": Vector2(0.50, 0.06), "body": Vector2(0.50, 0.10)},
	{"id": "neck", "label": "Neck", "glyph": "◈",
		"pos": Vector2(0.74, 0.15), "body": Vector2(0.54, 0.19)},
	{"id": "shoulders", "label": "Shoulders", "glyph": "▲",
		"pos": Vector2(0.20, 0.19), "body": Vector2(0.38, 0.23)},
	{"id": "chest", "label": "Chest", "glyph": "⛨",
		"pos": Vector2(0.50, 0.31), "body": Vector2(0.50, 0.34)},
	{"id": "back", "label": "Back", "glyph": "≋",
		"pos": Vector2(0.82, 0.31), "body": Vector2(0.60, 0.34)},
	{"id": "gloves", "label": "Gloves", "glyph": "♜",
		"pos": Vector2(0.13, 0.44), "body": Vector2(0.27, 0.46)},
	{"id": "belt", "label": "Belt", "glyph": "═",
		"pos": Vector2(0.50, 0.48), "body": Vector2(0.50, 0.50)},
	{"id": "main_hand", "label": "Main Hand", "glyph": "⚔",
		"pos": Vector2(0.87, 0.48), "body": Vector2(0.73, 0.46)},
	{"id": "off_hand", "label": "Off Hand", "glyph": "◍",
		"pos": Vector2(0.13, 0.62), "body": Vector2(0.30, 0.52)},
	{"id": "legs", "label": "Legs", "glyph": "♟",
		"pos": Vector2(0.36, 0.70), "body": Vector2(0.44, 0.68)},
	{"id": "charm", "label": "Charm", "glyph": "✧",
		"pos": Vector2(0.72, 0.66), "body": Vector2(0.58, 0.56)},
	{"id": "feet", "label": "Feet", "glyph": "♞",
		"pos": Vector2(0.50, 0.92), "body": Vector2(0.46, 0.90)},
]

## Carry weight per unit, kg. Every economy.gd ITEMS id is listed; unknown
## ids weigh DEFAULT_WEIGHT so a future item never reads as weightless.
const ITEM_WEIGHTS: Dictionary = {
	"hp_potion": 0.4, "antidote": 0.4, "mp_potion": 0.4, "elixir_might": 0.5,
	"elixir_swift": 0.5, "elixir_stone": 0.6, "bomb_skyfire": 1.2,
	"trap_snare": 1.5, "bread_loaf": 0.5, "cheese_wheel": 2.0,
	"apple_sky": 0.2, "stew_hearty": 0.8, "pie_wheat": 0.9,
	"soup_sunpetal": 0.7, "skewer_riverfish": 0.4, "raw_meat": 1.0, "cooked_meat": 0.9,
	"hide_tough": 2.5, "wheat_sheaf": 1.5, "flour_sack": 5.0,
	"pine_wood": 4.0, "pine_resin": 0.8, "skyiron_ore": 6.0,
	"sunpetal_herb": 0.2, "mooncap_mushroom": 0.3, "riverfish": 0.9,
	"gem_sky": 0.3, "aether_shard": 0.4, "repair_kit": 2.0, "splint": 0.6, "bedroll": 3.0, "healing_crystal": 0.5, "teleport_crystal": 0.5, 
	"rune_teal": 0.2, "rune_ember": 0.2, "rune_crystal": 0.2,
	"wheatmere_signet": 0.1, "aurelion_medallion": 0.2,
	"fishing_rod": 1.5, "pickaxe": 3.5, "wood_axe": 3.0,
}
const DEFAULT_WEIGHT := 0.5
const BASE_CAPACITY_KG := 40.0
const CAPACITY_PER_LEVEL_KG := 2.0

## Source-tag colours by provenance family.
const SOURCE_COLORS: Dictionary = {
	"shop": Color(0.95, 0.78, 0.35), "crafted": Color(0.55, 0.85, 0.55),
	"gathered": Color(0.45, 0.80, 0.65), "loot": Color(0.85, 0.45, 0.40),
	"quest": Color(0.75, 0.60, 0.95), "smithy": Color(0.95, 0.60, 0.35),
	"starter": Color(0.70, 0.75, 0.85), "unknown": Color(0.65, 0.62, 0.58),
}


# ---- Pure data: categories / slots -------------------------------------------

static func category_def(cat_id: String) -> Dictionary:
	for c in CATEGORIES:
		if str(c.id) == cat_id:
			return c
	return {}


static func slot_def(slot_id: String) -> Dictionary:
	for s in SLOTS:
		if str(s.id) == slot_id:
			return s
	return {}


## Ring position (angle) of category index i: starts at top, clockwise.
static func category_angle(i: int) -> float:
	return -PI / 2.0 + TAU * float(i) / float(MenuSelf.CATEGORIES.size())


## Nearest category index for a swipe/drag direction (gesture selection).
static func category_for_direction(dir: Vector2) -> int:
	if dir.length() < 0.001:
		return -1
	var best := 0
	var best_dot := -2.0
	for i in MenuSelf.CATEGORIES.size():
		var d := dir.normalized().dot(Vector2.from_angle(MenuSelf.category_angle(i)))
		if d > best_dot:
			best_dot = d
			best = i
	return best


# ---- Pure data: weight / encumbrance ------------------------------------------

static func weight_of(item_id: String) -> float:
	return float(ITEM_WEIGHTS.get(item_id, DEFAULT_WEIGHT))


static func inventory_weight(inventory: Dictionary) -> float:
	var total := 0.0
	for item_id in inventory:
		total += MenuSelf.weight_of(str(item_id)) * float(int(inventory[item_id]))
	return total


static func capacity_kg(level: int) -> float:
	return BASE_CAPACITY_KG + CAPACITY_PER_LEVEL_KG * float(maxi(0, level - 1))


## Encumbrance tiers. speed_factor is folded into movement by main.gd:
## Light/Laden full speed, Heavy -8%, Overburdened -20% (never a hard stop,
## so loot can always be carried home, just slowly).
static func encumbrance(inventory: Dictionary, level: int) -> Dictionary:
	var kg := inventory_weight(inventory)
	var cap := capacity_kg(level)
	var frac := kg / maxf(1.0, cap)
	var tier := "light"
	var label := "Light"
	var factor := 1.0
	if frac > 1.0:
		tier = "overburdened"
		label = "Overburdened"
		factor = 0.80
	elif frac >= 0.85:
		tier = "heavy"
		label = "Heavy"
		factor = 0.92
	elif frac >= 0.50:
		tier = "laden"
		label = "Laden"
	return {"kg": kg, "capacity": cap, "frac": frac, "tier": tier,
		"label": label, "speed_factor": factor}


static func speed_factor_for(inventory: Dictionary, level: int) -> float:
	return float(MenuSelf.encumbrance(inventory, level).speed_factor)


# ---- Pure data: item source tags ------------------------------------------------

## Where an item comes from, derived from the real economy tables:
## campfire recipe result -> Crafted; gathering-node yield -> Gathered;
## quest kind -> Quest; rune -> Smithy; vendor stock -> Shop (first vendor
## that stocks it, named); anything else -> Loot (enemy drops / chests).
static func source_tag(item_id: String) -> Dictionary:
	var def: Dictionary = Economy.item_def(item_id)
	if def.is_empty():
		return {"tag": "unknown", "label": "Unknown source",
			"color": SOURCE_COLORS.unknown}
	if str(def.get("kind", "")) == "quest":
		return {"tag": "quest", "label": "Quest reward",
			"color": SOURCE_COLORS.quest}
	# Buyable staples read as Shop even if they can also be brewed/cooked;
	# Crafted is for recipe-only results (buy == 0: stews, pies, roasts).
	for recipe_id in Economy.RECIPES:
		if int(def.get("buy", 0)) <= 0 \
				and str(Economy.RECIPES[recipe_id].result) == item_id:
			return {"tag": "crafted",
				"label": "Crafted · " + str(Economy.RECIPES[recipe_id].name),
				"color": SOURCE_COLORS.crafted}
	for node_type in Economy.NODE_TYPES:
		if str(Economy.NODE_TYPES[node_type].yield_item) == item_id:
			return {"tag": "gathered",
				"label": "Gathered · " + str(Economy.NODE_TYPES[node_type].name),
				"color": SOURCE_COLORS.gathered}
	if str(def.get("kind", "")) == "rune":
		return {"tag": "smithy", "label": "Smithy · rune socket",
			"color": SOURCE_COLORS.smithy}
	for vendor_id in Economy.VENDORS:
		var vendor: Dictionary = Economy.VENDORS[vendor_id]
		if (vendor.stock as Array).has(item_id):
			return {"tag": "shop",
				"label": "Shop · " + str(vendor.name),
				"color": SOURCE_COLORS.shop}
	return {"tag": "loot", "label": "Loot · enemies & chests",
		"color": SOURCE_COLORS.loot}


# ---- Pure data: appraisal / enhancement notation --------------------------------

static func roman(n: int) -> String:
	return ["", "I", "II", "III", "IV", "V"][clampi(n, 0, 5)]


## Enhancement notation, e.g. "Longsword +3 · Tempered · Emberbrand II".
## Tier 0 reads "+0 · Worn" so the ladder is always visible, never hidden.
static func enhancement_notation(item_name: String, tier: int,
		enchant_id := "", enchant_level := 0) -> String:
	var t: Dictionary = Economy.UPGRADE_TIERS[clampi(tier, 0,
		Economy.UPGRADE_TIERS.size() - 1)]
	var out := "%s +%d · %s" % [item_name, tier, str(t.name)]
	if enchant_id != "" and EconomyDepth.ENCHANTMENTS.has(enchant_id) \
			and enchant_level > 0:
		out += " · %s %s" % [str(EconomyDepth.ENCHANTMENTS[enchant_id].name),
			roman(enchant_level)]
	return out


## Appraised gold value: base x quality multiplier x (1 + 0.35 per
## enhancement tier), rounded. Deterministic — appraisal reveals, it does
## not roll dice, so re-appraising never changes the number.
static func appraised_value(base_value: int, quality_id: String,
		tier: int) -> int:
	var q: Dictionary = EconomyDepth.quality_def(quality_id)
	var mult := float(q.get("mult", 1.0)) if not q.is_empty() else 1.0
	return int(round(float(base_value) * mult * (1.0 + 0.35 * float(tier))))


## Appraisal notation line for one worn piece (slot dict from
## build_equipment). Unappraised pieces hide value/quality behind "???".
static func appraisal_notation(slot: Dictionary) -> String:
	if not bool(slot.get("filled", false)):
		return "— empty slot —"
	if not bool(slot.get("appraised", false)):
		return "Appraisal: ??? — unappraised (value & quality hidden)"
	var q: Dictionary = EconomyDepth.quality_def(str(slot.get("quality", "common")))
	var qname := str(q.get("name", "Common")) if not q.is_empty() else "Common"
	return "Appraised %d gold · %s quality · %d%% durability" % [
		int(slot.get("value", 0)), qname,
		int(round(float(slot.get("durability", 100.0))))]


## Next enhancement step for a tier, or {} at the top of the ladder.
static func next_enhancement(tier: int) -> Dictionary:
	if tier >= Economy.UPGRADE_TIERS.size() - 1:
		return {}
	var nxt: Dictionary = Economy.UPGRADE_TIERS[tier + 1]
	var mats: Array = []
	for item_id in nxt.materials:
		mats.append("%s x%d" % [str(Economy.item_def(str(item_id)).get(
			"name", item_id)), int(nxt.materials[item_id])])
	return {"tier": tier + 1, "name": str(nxt.name),
		"cost_gold": int(nxt.cost_gold), "materials": mats,
		"text": "+%d %s — %d gold%s" % [tier + 1, str(nxt.name),
			int(nxt.cost_gold),
			(" + " + ", ".join(PackedStringArray(mats))) if not mats.is_empty() else ""]}


# ---- Pure data: the 12 worn slots ------------------------------------------------

static func _slot(slot_id: String, item_name: String, filled: bool,
		source: Dictionary, weight: float, tier: int, gear: Dictionary,
		base_value: int, stats_text: String, hint: String,
		appraised: Dictionary) -> Dictionary:
	var def := MenuSelf.slot_def(slot_id)
	var quality := str(gear.get("quality", "common"))
	# Starter kit is known to its owner; the weapon starts unappraised so
	# the appraisal action is discoverable on first open (main persists
	# the appraised dict, so this default only applies once).
	var is_appraised := bool(appraised.get(slot_id, slot_id != "main_hand"))
	return {"id": slot_id, "label": str(def.label), "glyph": str(def.glyph),
		"name": item_name, "filled": filled, "source": source,
		"weight": weight, "tier": tier,
		"enchant": str(gear.get("enchant", "")),
		"enchant_level": int(gear.get("enchant_level", 0)),
		"quality": quality,
		"durability": float(gear.get("durability", 100.0)),
		"base_value": base_value,
		"value": appraised_value(base_value, quality, tier),
		"appraised": is_appraised, "stats": stats_text, "hint": hint,
		"notation": enhancement_notation(item_name, tier,
			str(gear.get("enchant", "")), int(gear.get("enchant_level", 0)))}


## Build all 12 slot dicts from the live ctx. Worn pieces come from the
## creator appearance (weapon/shield/helmet/cape/pauldrons), the upgrade
## tiers and economy_depth gear state; neck/charm fill only if the player
## actually owns the medallion/signet; gloves/belt are honestly empty
## until a future drop fills them (hint says where such pieces come from).
static func build_equipment(ctx: Dictionary) -> Array:
	var inv: Dictionary = ctx.get("inventory", {})
	var appraised: Dictionary = ctx.get("appraised", {})
	var gw: Dictionary = ctx.get("gear_weapon", {})
	var ga: Dictionary = ctx.get("gear_armour", {})
	var wt := int(ctx.get("weapon_tier", 0))
	var at := int(ctx.get("armor_tier", 0))
	var starter := {"tag": "starter", "label": "Starter kit · creator",
		"color": SOURCE_COLORS.starter}
	var helmet := str(ctx.get("helmet_name", "No Helmet"))
	var shield := str(ctx.get("shield_name", "No Shield"))
	var slots: Array = []
	slots.append(_slot("head", helmet if helmet != "No Helmet" else "Bare head",
		helmet != "No Helmet", starter, 1.2, at, ga, 90,
		"Armour tier shares the chest ladder.", 
		"Pick a helmet in the creator, or earn one from a villain.", appraised))
	if int(inv.get("aurelion_medallion", 0)) > 0:
		slots.append(_slot("neck", "Aurelion Medallion", true,
			MenuSelf.source_tag("aurelion_medallion"), MenuSelf.weight_of("aurelion_medallion"),
			0, {}, 150, "The palace guard's respect, in gold.", "", appraised))
	else:
		slots.append(_slot("neck", "Empty", false,
			{"tag": "quest", "label": "Quest reward",
				"color": SOURCE_COLORS.quest}, 0.0, 0, {}, 0, "",
			"Earn the Aurelion Medallion from the palace guard.", appraised))
	var pauldrons := int(ctx.get("pauldrons", 0)) == 1
	slots.append(_slot("shoulders",
		"Skyiron Pauldrons" if pauldrons else "Empty", pauldrons,
		starter, 2.4, at, ga, 110, "Armour tier shares the chest ladder.",
		"Toggle pauldrons in the creator.", appraised))
	slots.append(_slot("chest", "Climber's Garb", true, starter, 3.5, at, ga,
		140, "Defense +%d at +%d (%s)." % [
			int(float(Economy.UPGRADE_TIERS[clampi(at, 0, 5)].defense_bonus)),
			at, str(Economy.UPGRADE_TIERS[clampi(at, 0, 5)].name)],
		"", appraised))
	var cape := int(ctx.get("cape", 0)) == 1
	slots.append(_slot("back", "Travel Cape" if cape else "Empty", cape,
		starter, 0.8, 0, {}, 60, "Keeps the sky-wind off your neck.",
		"Toggle the cape in the creator.", appraised))
	slots.append(_slot("gloves", "Empty", false,
		{"tag": "loot", "label": "Loot · enemies & chests",
			"color": SOURCE_COLORS.loot}, 0.0, 0, {}, 0, "",
		"No gloves yet — villains and tower chests drop hand gear.", appraised))
	slots.append(_slot("belt", "Empty", false,
		{"tag": "crafted", "label": "Crafted · smithy",
			"color": SOURCE_COLORS.crafted}, 0.0, 0, {}, 0, "",
		"No belt yet — a smithy-crafted belt will sit here.", appraised))
	slots.append(_slot("main_hand", str(ctx.get("weapon_name", "Longsword")),
		true, starter, 2.8, wt, gw, 200,
		"Damage x%.2f at +%d (%s)." % [
			float(Economy.UPGRADE_TIERS[clampi(wt, 0, 5)].damage_mult),
			wt, str(Economy.UPGRADE_TIERS[clampi(wt, 0, 5)].name)],
		"", appraised))
	slots.append(_slot("off_hand", shield if shield != "No Shield" else "Empty",
		shield != "No Shield", starter, 2.2, at, ga, 120,
		"Blocking cuts incoming damage; tier shares the armour ladder.",
		"Pick a shield in the creator.", appraised))
	slots.append(_slot("legs", "Travel Leggings", true, starter, 1.6, at, ga,
		80, "Armour tier shares the chest ladder.", "", appraised))
	if int(inv.get("wheatmere_signet", 0)) > 0:
		slots.append(_slot("charm", "Wheatmere Signet", true,
			MenuSelf.source_tag("wheatmere_signet"), MenuSelf.weight_of("wheatmere_signet"),
			0, {}, 100, "Odda's mark. Wheatmere prices smile at you.", "",
			appraised))
	else:
		slots.append(_slot("charm", "Empty", false,
			{"tag": "quest", "label": "Quest reward",
				"color": SOURCE_COLORS.quest}, 0.0, 0, {}, 0, "",
			"Earn the Wheatmere Signet from Miller Odda.", appraised))
	slots.append(_slot("feet", "Climber's Boots", true, starter, 1.1, at, ga,
		70, "Armour tier shares the chest ladder.", "", appraised))
	return slots


static func equipment_weight(ctx: Dictionary) -> float:
	var total := 0.0
	for slot in MenuSelf.build_equipment(ctx):
		if bool(slot.filled):
			total += float(slot.weight)
	return total


# ---- Battle results tracker -------------------------------------------------------
## Accumulates one encounter: begins on the first credited hit, resets
## after IDLE_RESET_SEC with no combat. main.gd feeds it from the real
## combat hooks (_damage_enemy / _hurt_player / _kill_enemy / _drop_loot)
## and shows the results parchment when a boss or named villain falls, so
## the numbers are the fight that actually happened — never estimates.
## Gold is reported as dropped (it still has to be picked up), XP as the
## orbs the kills released.

const IDLE_RESET_SEC := 25.0


class BattleTracker:
	extends RefCounted
	var active := false
	var started_at := 0.0
	var last_combat_at := -999.0
	var kills := 0
	var boss_kills := 0
	var xp := 0
	var gold_dropped := 0
	var items: Array = []  # display names, e.g. "Sky Gem"
	var damage_dealt := 0.0
	var damage_taken := 0.0
	var hits := 0
	var crits := 0
	var max_combo := 0
	var best_rank := "D"
	var last_kill_name := ""

	func _touch(now: float) -> void:
		if not active or now - last_combat_at > MenuSelf.IDLE_RESET_SEC:
			active = true
			started_at = now
			kills = 0
			boss_kills = 0
			xp = 0
			gold_dropped = 0
			items = []
			damage_dealt = 0.0
			damage_taken = 0.0
			hits = 0
			crits = 0
			max_combo = 0
			best_rank = "D"
			last_kill_name = ""
		last_combat_at = now

	func record_hit(now: float, damage: float, crit: bool,
			combo_hits: int, rank: String) -> void:
		_touch(now)
		damage_dealt += damage
		hits += 1
		if crit:
			crits += 1
		max_combo = maxi(max_combo, combo_hits)
		if "DCBAS".find(rank) > "DCBAS".find(best_rank):
			best_rank = rank

	func record_damage_taken(now: float, amount: float) -> void:
		_touch(now)
		damage_taken += amount

	func record_kill(now: float, kill_name: String, xp_amount: int,
			is_boss: bool) -> void:
		_touch(now)
		kills += 1
		if is_boss:
			boss_kills += 1
		xp += xp_amount
		last_kill_name = kill_name

	func record_loot(now: float, gold_amount: int,
			item_names: Array) -> void:
		_touch(now)
		gold_dropped += gold_amount
		for n in item_names:
			items.append(str(n))

	## Grade: S needs a fast, clean fight; damage taken relative to
	## damage dealt is the main penalty, time the secondary one.
	func grade(duration: float) -> String:
		var ratio := damage_taken / maxf(1.0, damage_dealt)
		var score := 100.0 - ratio * 90.0 - clampf(duration - 30.0, 0.0, 90.0) * 0.25
		if crits >= 3:
			score += 5.0
		if max_combo >= 10:
			score += 5.0
		if score >= 88.0:
			return "S"
		if score >= 72.0:
			return "A"
		if score >= 55.0:
			return "B"
		if score >= 38.0:
			return "C"
		return "D"

	func results(now: float, title: String) -> Dictionary:
		var duration := maxf(0.0, now - started_at) if active else 0.0
		return {"title": title, "duration_sec": duration, "kills": kills,
			"boss_kills": boss_kills, "xp": xp,
			"gold_dropped": gold_dropped, "items": items.duplicate(),
			"damage_dealt": damage_dealt, "damage_taken": damage_taken,
			"hits": hits, "crits": crits, "max_combo": max_combo,
			"best_rank": best_rank, "grade": grade(duration),
			"last_kill_name": last_kill_name}

	func reset() -> void:
		active = false
		last_combat_at = -999.0


static func format_duration(sec: float) -> String:
	var s := int(round(sec))
	return "%d:%02d" % [int(s / 60.0), s % 60]


# ---- Screen controls ---------------------------------------------------------------

class CircleButton:
	extends Button
	## Circular category / slot button: bronze ring, leather field, glyph
	## centre, label + shortcut under the glyph. Selected = bright ring +
	## red glow (same language as ui_kit's diamond icons).
	var glyph := "◆"
	var caption := ""
	var key_hint := ""
	var selected := false
	var dimmed := false

	func _init(p_glyph := "◆", p_caption := "", p_key := "",
			px := 96.0) -> void:
		glyph = p_glyph
		caption = p_caption
		key_hint = p_key
		custom_minimum_size = Vector2(px, px)
		focus_mode = Control.FOCUS_ALL
		for state in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		resized.connect(queue_redraw)

	func set_selected(v: bool) -> void:
		selected = v
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.47
		if selected:
			draw_circle(c, r * 1.10, Color(0.85, 0.25, 0.15, 0.30))
		draw_circle(c, r, Color(0.13, 0.09, 0.07, 0.96))
		var ring := UiKitRef.GOLD_BRIGHT if selected or is_hovered() \
			or has_focus() else UiKitRef.BRONZE
		if dimmed and not selected:
			ring = Color(ring, 0.45)
		if dimmed:
			# Dashed ring = empty slot.
			for i in 18:
				if i % 2 == 0:
					var a0 := TAU * float(i) / 18.0
					draw_arc(c, r - 2.0, a0, a0 + TAU / 18.0, 6, ring, 2.2, true)
		else:
			draw_arc(c, r - 2.0, 0, TAU, 56, ring, 2.8, true)
			draw_arc(c, r * 0.84, 0, TAU, 48, Color(ring, 0.45), 1.2, true)
		for i in 4:
			var a := PI / 4.0 + float(i) * PI / 2.0
			draw_circle(c + Vector2.from_angle(a) * (r - 2.0), 2.6, ring)
		var ink := UiKitRef.GOLD_BRIGHT if selected else UiKitRef.TEXT
		if dimmed:
			ink = Color(ink, 0.55)
		var fs := int(r * 0.52)
		draw_string(UiKitRef.title_font(700),
			Vector2(0, c.y - r * 0.08), glyph,
			HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, ink)
		if caption != "":
			var cap_font := UiKitRef.title_font(700, 0.5)
			var cap_fs := maxi(6, int(r * 0.24))
			while cap_fs > 6 and cap_font.get_string_size(
					caption.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1,
					cap_fs).x > size.x * 0.70:
				cap_fs -= 1
			draw_string(cap_font,
				Vector2(0, c.y + r * 0.42), caption.to_upper(),
				HORIZONTAL_ALIGNMENT_CENTER, size.x, cap_fs, ink)
		if key_hint != "":
			draw_string(UiKitRef.body_font(true),
				Vector2(0, c.y + r * 0.72), "[%s]" % key_hint,
				HORIZONTAL_ALIGNMENT_CENTER, size.x,
				maxi(9, int(r * 0.20)), Color(UiKitRef.TEXT_DIM, 0.9))


class BodyDiagram:
	extends Control
	## Parchment body silhouette with leader lines to the 12 slot buttons
	## (children, positioned by the screen). Original line-art figure:
	## head, torso, arms, legs, cape — drawn, not an image asset.
	var slots: Array = []
	var selected_id := ""

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var ink := Color(0.85, 0.68, 0.35, 0.95)
		var fill := Color(0.30, 0.22, 0.14, 0.92)
		var cx := w * 0.5
		# Cape behind the figure.
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - w * 0.13, h * 0.22), Vector2(cx + w * 0.13, h * 0.22),
			Vector2(cx + w * 0.20, h * 0.78), Vector2(cx - w * 0.20, h * 0.78)]),
			Color(0.35, 0.12, 0.12, 0.55))
		# Legs.
		for side in [-1.0, 1.0]:
			draw_line(Vector2(cx + side * w * 0.055, h * 0.52),
				Vector2(cx + side * w * 0.075, h * 0.88), fill, w * 0.055, true)
			draw_line(Vector2(cx + side * w * 0.055, h * 0.52),
				Vector2(cx + side * w * 0.075, h * 0.88), ink, 2.0, true)
			# Boot.
			draw_line(Vector2(cx + side * w * 0.075, h * 0.88),
				Vector2(cx + side * w * 0.115, h * 0.90), ink, 4.0, true)
		# Torso (tapered).
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - w * 0.155, h * 0.22), Vector2(cx + w * 0.155, h * 0.22),
			Vector2(cx + w * 0.105, h * 0.52), Vector2(cx - w * 0.105, h * 0.52)]),
			fill)
		draw_polyline(PackedVector2Array([
			Vector2(cx - w * 0.155, h * 0.22), Vector2(cx + w * 0.155, h * 0.22),
			Vector2(cx + w * 0.105, h * 0.52), Vector2(cx - w * 0.105, h * 0.52),
			Vector2(cx - w * 0.155, h * 0.22)]), ink, 2.2, true)
		# Chest emblem + belt.
		draw_circle(Vector2(cx, h * 0.34), w * 0.028, UiKitRef.GOLD_BRIGHT)
		draw_line(Vector2(cx - w * 0.10, h * 0.50),
			Vector2(cx + w * 0.10, h * 0.50), UiKitRef.BRONZE_LIGHT, 5.0, true)
		# Arms angled down-out, hands at the main/off-hand anchors.
		for side in [-1.0, 1.0]:
			var shoulder := Vector2(cx + side * w * 0.135, h * 0.24)
			var hand := Vector2(cx + side * w * 0.23, h * 0.47)
			draw_line(shoulder, hand, fill, w * 0.042, true)
			draw_line(shoulder, hand, ink, 2.0, true)
			draw_circle(hand, w * 0.032, fill)
			draw_arc(hand, w * 0.032, 0, TAU, 24, ink, 2.0, true)
			# Pauldron arc.
			draw_arc(shoulder, w * 0.055, PI * 0.9, PI * 2.05, 20, ink, 3.0, true)
		# Neck + head + circlet.
		draw_line(Vector2(cx, h * 0.17), Vector2(cx, h * 0.23), ink, 3.0, true)
		draw_circle(Vector2(cx, h * 0.115), w * 0.075, fill)
		draw_arc(Vector2(cx, h * 0.115), w * 0.075, 0, TAU, 40, ink, 2.4, true)
		draw_arc(Vector2(cx, h * 0.10), w * 0.078, PI * 1.05, PI * 1.95, 24,
			UiKitRef.GOLD_BRIGHT, 3.0, true)
		# Leader lines from silhouette anchor to each slot button.
		for slot in slots:
			var def := MenuSelf.slot_def(str(slot.id))
			if def.is_empty():
				continue
			var a := Vector2(float(def.body.x) * w, float(def.body.y) * h)
			var b := Vector2(float(def.pos.x) * w, float(def.pos.y) * h)
			var sel := str(slot.id) == selected_id
			draw_line(a, b, Color(UiKitRef.GOLD_BRIGHT, 0.85) if sel
				else Color(ink, 0.35), 2.0 if sel else 1.2, true)
			draw_circle(a, 3.0 if sel else 2.0,
				UiKitRef.GOLD_BRIGHT if sel else Color(ink, 0.6))


class Screen:
	extends Control
	## One snapshot screen, four modes. main.gd owns the instance, swaps
	## modes through the category callback, and rebuilds after actions
	## (appraise) so every number shown is live.
	var mode := "menu"
	var ctx: Dictionary = {}
	var data: Dictionary = {}
	var callbacks: Dictionary = {}
	var selected_cat := 0
	var selected_slot := "main_hand"
	var buttons: Dictionary = {}  # category id -> CircleButton (menu)
	var slot_buttons: Dictionary = {}  # slot id -> CircleButton
	var _drag_start := Vector2.INF
	var _dragging := false

	func _init(p_mode := "menu", p_ctx := {}, p_callbacks := {},
			p_data := {}) -> void:
		mode = p_mode
		ctx = p_ctx
		callbacks = p_callbacks
		data = p_data
		selected_slot = str(ctx.get("selected_slot", "main_hand"))
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL
		resized.connect(_rebuild)

	func _ready() -> void:
		_rebuild()
		grab_focus()

	func _fire(id: String, arg := "") -> void:
		if callbacks.has(id):
			var cb: Callable = callbacks[id]
			if arg == "":
				cb.call()
			else:
				cb.call(arg)

	func _view() -> Vector2:
		return size if size.x > 100.0 else Vector2(1280, 720)

	func _place(parent: Node, node: Control, pos: Vector2,
			sz := Vector2.ZERO) -> Control:
		node.position = pos
		if sz != Vector2.ZERO:
			node.size = sz
		parent.add_child(node)
		return node

	func _dim() -> void:
		var bg := ColorRect.new()
		bg.color = Color(0.03, 0.035, 0.06, 0.78)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg)

	func _rebuild() -> void:
		for child in get_children():
			child.queue_free()
		buttons.clear()
		slot_buttons.clear()
		_dim()
		match mode:
			"equipment":
				_build_equipment()
			"items":
				_build_items()
			"results":
				_build_results()
			_:
				_build_menu()
		queue_redraw()

	func _draw() -> void:
		if mode != "menu":
			return
		var c := _view() * 0.5 + Vector2(0, 18)
		for r in [226.0, 188.0, 146.0]:
			draw_arc(c, r, 0, TAU, 96, Color(UiKitRef.BRONZE, 0.35), 1.6, true)
		for i in MenuSelf.CATEGORIES.size():
			var a := MenuSelf.category_angle(i)
			draw_line(c + Vector2.from_angle(a) * 146.0,
				c + Vector2.from_angle(a) * 188.0,
				Color(UiKitRef.BRONZE, 0.30), 1.4, true)
			UiKitRef.draw_rune(self, c + Vector2.from_angle(a) * 207.0,
				9.0, i, 0.5)

	# -- gesture + keys ------------------------------------------------------
	func _gui_input(event: InputEvent) -> void:
		if mode != "menu":
			return
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_drag_start = mb.position
					_dragging = true
				elif _dragging:
					var swipe := mb.position - _drag_start
					_dragging = false
					# Long swipe = gesture-activate the swiped category.
					if swipe.length() > 110.0:
						var idx := MenuSelf.category_for_direction(swipe)
						if idx >= 0:
							_select_cat(idx)
							_fire("category",
								str(CATEGORIES[idx].id))
							accept_event()
			elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_select_cat((selected_cat + 1)
					% MenuSelf.CATEGORIES.size())
				accept_event()
			elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_select_cat((selected_cat - 1
					+ MenuSelf.CATEGORIES.size())
					% MenuSelf.CATEGORIES.size())
				accept_event()
		elif event is InputEventMouseMotion and _dragging:
			var swipe2 := (event as InputEventMouseMotion).position - _drag_start
			if swipe2.length() > 36.0:
				var idx2 := MenuSelf.category_for_direction(swipe2)
				if idx2 >= 0 and idx2 != selected_cat:
					_select_cat(idx2)

	func _unhandled_input(event: InputEvent) -> void:
		if not visible or not (event is InputEventKey):
			return
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		if mode == "menu":
			match k.keycode:
				KEY_RIGHT, KEY_DOWN:
					_select_cat((selected_cat + 1)
						% MenuSelf.CATEGORIES.size())
					get_viewport().set_input_as_handled()
				KEY_LEFT, KEY_UP:
					_select_cat((selected_cat - 1
						+ MenuSelf.CATEGORIES.size())
						% MenuSelf.CATEGORIES.size())
					get_viewport().set_input_as_handled()
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					_fire("category",
						str(CATEGORIES[selected_cat].id))
					get_viewport().set_input_as_handled()
		elif mode == "results" and k.keycode in [KEY_ENTER, KEY_KP_ENTER,
				KEY_SPACE]:
			_fire("close")
			get_viewport().set_input_as_handled()

	func _select_cat(idx: int) -> void:
		selected_cat = idx
		for id in buttons:
			(buttons[id] as CircleButton).set_selected(
				str(CATEGORIES[idx].id) == str(id))
		var hint: Label = null
		for child in get_children():
			if child is Label and child.has_meta("cat_hint") \
					and not child.is_queued_for_deletion():
				hint = child
		if hint:
			var c: Dictionary = CATEGORIES[idx]
			hint.text = "%s — %s" % [str(c.label), str(c.hint)]

	# -- shared chrome ---------------------------------------------------------
	func _weight_bar(width: float) -> Control:
		var enc := MenuSelf.encumbrance(
			ctx.get("inventory", {}), int(ctx.get("level", 1)))
		var root := Control.new()
		root.custom_minimum_size = Vector2(width, 44)
		var title := UiKitRef.label("Carry weight  %.1f / %.0f kg · %s%s" % [
			float(enc.kg), float(enc.capacity), str(enc.label),
			" · move speed %d%%" % int(round(float(enc.speed_factor) * 100.0))
			if float(enc.speed_factor) < 1.0 else ""],
			15, UiKitRef.TEXT, {"bold": true})
		root.add_child(title)
		var bg := ColorRect.new()
		bg.color = Color(0.08, 0.07, 0.06, 0.95)
		bg.position = Vector2(0, 24)
		bg.size = Vector2(width, 14)
		root.add_child(bg)
		var fill := ColorRect.new()
		var frac := clampf(float(enc.frac), 0.0, 1.0)
		fill.color = Color(0.85, 0.30, 0.24) if str(enc.tier) == "overburdened" \
			else Color(0.95, 0.62, 0.25) if str(enc.tier) == "heavy" \
			else Color(0.45, 0.80, 0.45)
		fill.position = Vector2(1, 25)
		fill.size = Vector2(maxf(2.0, (width - 2.0) * frac), 12)
		root.add_child(fill)
		for mark in [0.50, 0.85, 1.0]:
			var tick := ColorRect.new()
			tick.color = Color(UiKitRef.GOLD_BRIGHT, 0.8)
			tick.position = Vector2(width * mark - 1.0, 22)
			tick.size = Vector2(2, 18)
			root.add_child(tick)
		return root

	func _panel_vbox(panel: Control, separation := 7) -> VBoxContainer:
		var margin := MarginContainer.new()
		margin.add_theme_constant_override("margin_left", 22)
		margin.add_theme_constant_override("margin_right", 22)
		margin.add_theme_constant_override("margin_top", 18)
		margin.add_theme_constant_override("margin_bottom", 16)
		panel.add_child(margin)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", separation)
		margin.add_child(v)
		return v

	func _page_tabs(center_x: float, y: float) -> void:
		var specs := [["menu", "◉ Menu"], ["equipment", "⛨ Equipment"],
			["items", "▦ Items"]]
		var x := center_x - 264.0
		for spec in specs:
			var b := UiKitRef.button(str(spec[1]), Vector2(168, 40),
				mode == str(spec[0]), 15)
			var target := str(spec[0])
			b.pressed.connect(func() -> void: _fire("category", target))
			_place(self, b, Vector2(x, y))
			x += 180.0

	# -- menu mode ---------------------------------------------------------------
	func _build_menu() -> void:
		var view := _view()
		var c := view * 0.5 + Vector2(0, 18)
		_place(self, UiKitRef.make_title_ribbon("Main Menu", 340.0, true, 26),
			Vector2(c.x - 170, 26))
		_place(self, UiKitRef.label(
			"[Tab] or middle-mouse swipe-down summons · drag-swipe toward a "
			+ "category, release to open · wheel / arrows + Enter · Esc closes",
			13, UiKitRef.TEXT_DIM, {"align": HORIZONTAL_ALIGNMENT_CENTER}),
			Vector2(c.x - 460, 78), Vector2(920, 20))
		# Centre summary medallion panel.
		var panel := UiKitRef.make_ancient_panel("leather", 0.97)
		_place(self, panel, c - Vector2(128, 104), Vector2(256, 208))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		panel.add_child(v)
		v.add_child(UiKitRef.label(str(ctx.get("player_name", "Climber")), 21,
			UiKitRef.GOLD_BRIGHT, {"title": true, "weight": 800,
				"align": HORIZONTAL_ALIGNMENT_CENTER}))
		v.add_child(UiKitRef.label("Level %d · Floor %d" % [
			int(ctx.get("level", 1)), int(ctx.get("floor", 1))], 14,
			UiKitRef.TEXT_DIM, {"align": HORIZONTAL_ALIGNMENT_CENTER}))
		v.add_child(UiKitRef.gold_rule())
		v.add_child(UiKitRef.label("HP %d/%d · MP %d/%d" % [
			int(ctx.get("hp", 0)), int(ctx.get("max_hp", 0)),
			int(ctx.get("mp", 0)), int(ctx.get("max_mp", 0))], 14,
			UiKitRef.TEXT, {"align": HORIZONTAL_ALIGNMENT_CENTER}))
		v.add_child(UiKitRef.label("XP %d/%d · ◉ %d gold" % [
			int(ctx.get("xp", 0)), int(ctx.get("xp_next", 0)),
			int(ctx.get("gold", 0))], 14, UiKitRef.TEXT,
			{"align": HORIZONTAL_ALIGNMENT_CENTER}))
		var enc := MenuSelf.encumbrance(ctx.get("inventory", {}),
			int(ctx.get("level", 1)))
		v.add_child(UiKitRef.label("Pack %.1f/%.0f kg · %s" % [
			float(enc.kg), float(enc.capacity), str(enc.label)], 13,
			UiKitRef.TEXT_DIM, {"align": HORIZONTAL_ALIGNMENT_CENTER}))
		v.add_child(UiKitRef.label(str(ctx.get("weapon_name", "")), 13,
			UiKitRef.TEXT_DIM, {"serif": true, "italic": true,
				"align": HORIZONTAL_ALIGNMENT_CENTER}))
		# Ring of circular category buttons.
		for i in MenuSelf.CATEGORIES.size():
			var cat: Dictionary = CATEGORIES[i]
			var btn := CircleButton.new(str(cat.glyph), str(cat.label),
				str(cat.key), 100.0)
			var pos := c + Vector2.from_angle(
				MenuSelf.category_angle(i)) * 226.0 - Vector2(50, 50)
			_place(self, btn, pos)
			var cat_id := str(cat.id)
			var idx := i
			btn.pressed.connect(func() -> void: _fire("category", cat_id))
			btn.mouse_entered.connect(func() -> void: _select_cat(idx))
			btn.focus_entered.connect(func() -> void: _select_cat(idx))
			buttons[cat_id] = btn
		var hint := UiKitRef.label("", 16, UiKitRef.GOLD_BRIGHT,
			{"align": HORIZONTAL_ALIGNMENT_CENTER, "shadow": true})
		hint.name = "CatHint"
		hint.set_meta("cat_hint", true)
		_place(self, hint, Vector2(c.x - 400, view.y - 34), Vector2(800, 24))
		_select_cat(selected_cat)

	# -- equipment mode ------------------------------------------------------------
	func _build_equipment() -> void:
		var view := _view()
		var cx := view.x * 0.5
		_place(self, UiKitRef.make_title_ribbon("Equipment", 360.0, true, 26),
			Vector2(cx - 180, 18))
		var slots := MenuSelf.build_equipment(ctx)
		var selected: Dictionary = {}
		for slot in slots:
			if str(slot.id) == selected_slot:
				selected = slot
		if selected.is_empty():
			selected = slots[0]
			selected_slot = str(selected.id)
		# Left: body diagram panel with 12 slot buttons.
		var left := UiKitRef.make_ancient_panel("parchment", 0.98)
		_place(self, left, Vector2(cx - 560, 84), Vector2(500, 540))
		var diagram := BodyDiagram.new()
		diagram.slots = slots
		diagram.selected_id = selected_slot
		_place(left, diagram, Vector2(24, 16), Vector2(452, 508))
		for slot in slots:
			var def := MenuSelf.slot_def(str(slot.id))
			var btn := CircleButton.new(str(slot.glyph), str(slot.label),
				"", 76.0)
			btn.dimmed = not bool(slot.filled)
			btn.set_selected(str(slot.id) == selected_slot)
			btn.tooltip_text = "%s: %s" % [str(slot.label),
				str(slot.notation) if bool(slot.filled) else "Empty"]
			var pos := Vector2(float(def.pos.x) * 452.0,
				float(def.pos.y) * 508.0) - Vector2(38, 38)
			_place(diagram, btn, pos)
			var sid := str(slot.id)
			btn.pressed.connect(func() -> void:
				selected_slot = sid
				ctx["selected_slot"] = sid
				_rebuild())
			slot_buttons[sid] = btn
		# Right: selected-piece detail with notation.
		var right := UiKitRef.make_ancient_panel("leather", 0.98)
		_place(self, right, Vector2(cx - 40, 84), Vector2(600, 540))
		var v := _panel_vbox(right)
		v.add_child(UiKitRef.label(str(selected.label).to_upper(), 14,
			UiKitRef.TEXT_DIM, {"title": true, "weight": 700, "spacing": 2.0}))
		v.add_child(UiKitRef.label(
			str(selected.notation) if bool(selected.filled) else "Empty slot",
			25, UiKitRef.GOLD_BRIGHT, {"title": true, "weight": 800,
				"wrap": true}))
		v.add_child(UiKitRef.gold_rule())
		var src: Dictionary = selected.source
		var src_row := HBoxContainer.new()
		src_row.add_theme_constant_override("separation", 8)
		v.add_child(src_row)
		src_row.add_child(UiKitRef.label("◆ Source:", 15, UiKitRef.TEXT,
			{"bold": true}))
		src_row.add_child(UiKitRef.label(str(src.label), 15,
			src.color if src.has("color") else UiKitRef.TEXT, {"bold": true}))
		v.add_child(UiKitRef.label(MenuSelf.appraisal_notation(selected),
			16, UiKitRef.TEXT, {"wrap": true}))
		if bool(selected.filled):
			v.add_child(UiKitRef.label("Weight %.1f kg · enhancement +%d (%s)" % [
				float(selected.weight), int(selected.tier),
				str(Economy.UPGRADE_TIERS[clampi(int(selected.tier), 0, 5)].name)],
				15, UiKitRef.TEXT_DIM))
			if str(selected.stats) != "":
				v.add_child(UiKitRef.label(str(selected.stats), 15,
					UiKitRef.TEXT, {"serif": true, "italic": true, "wrap": true}))
			var nxt := MenuSelf.next_enhancement(int(selected.tier))
			if str(selected.id) in ["main_hand", "chest"] and not nxt.is_empty():
				v.add_child(UiKitRef.label("Next enhancement: " + str(nxt.text)
					+ " (at an anvil)", 15, UiKitRef.TEXT_DIM, {"wrap": true}))
				var enh := UiKitRef.button("Enhance at anvil →", Vector2(260, 42),
					false, 15)
				var esid := str(selected.id)
				enh.pressed.connect(func() -> void: _fire("enhance", esid))
				v.add_child(enh)
			if not bool(selected.appraised):
				var app := UiKitRef.button("Appraise this piece", Vector2(260, 42),
					true, 15)
				var asid := str(selected.id)
				app.pressed.connect(func() -> void: _fire("appraise", asid))
				v.add_child(app)
		elif str(selected.hint) != "":
			v.add_child(UiKitRef.label(str(selected.hint), 15, UiKitRef.TEXT,
				{"serif": true, "italic": true, "wrap": true}))
		var worn := UiKitRef.label("Worn gear %.1f kg (counts toward the pack "
			% MenuSelf.equipment_weight(ctx)
			+ "only while carried unequipped)", 13, UiKitRef.TEXT_DIM,
			{"wrap": true})
		v.add_child(worn)
		v.add_child(_weight_bar(512.0))
		_page_tabs(cx, view.y - 58)

	# -- items mode ------------------------------------------------------------------
	func _build_items() -> void:
		var view := _view()
		var cx := view.x * 0.5
		_place(self, UiKitRef.make_title_ribbon("Items", 320.0, true, 26),
			Vector2(cx - 160, 18))
		var panel := UiKitRef.make_ancient_panel("leather", 0.98)
		_place(self, panel, Vector2(cx - 470, 84), Vector2(940, 540))
		var v := _panel_vbox(panel, 8)
		v.add_child(_weight_bar(848.0))
		v.add_child(UiKitRef.label(
			"Sorted heaviest first · source tag = where it comes from · "
			+ "value = vendor sell price", 13, UiKitRef.TEXT_DIM))
		var inv: Dictionary = ctx.get("inventory", {})
		var rows: Array = []
		for item_id in inv:
			var count := int(inv[item_id])
			if count <= 0:
				continue
			var def: Dictionary = Economy.item_def(str(item_id))
			rows.append({"id": str(item_id), "count": count,
				"name": str(def.get("name", item_id)),
				"kind": str(def.get("kind", "")),
				"desc": str(def.get("desc", "")),
				"each": MenuSelf.weight_of(str(item_id)),
				"total": MenuSelf.weight_of(str(item_id)) * count,
				"sell": int(def.get("sell", 0)),
				"source": MenuSelf.source_tag(str(item_id))})
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a.total) > float(b.total))
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(848, 340)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		v.add_child(scroll)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 5)
		scroll.add_child(list)
		if rows.is_empty():
			list.add_child(UiKitRef.label(
				"Your pack is empty. Shops, gathering and loot will fill it.",
				16, UiKitRef.TEXT_DIM, {"serif": true, "italic": true}))
		var detail := UiKitRef.label("", 14, UiKitRef.TEXT_DIM, {"wrap": true})
		for row in rows:
			var src: Dictionary = row.source
			var b := UiKitRef.button("", Vector2(828, 44), false, 15)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.text = "  %s  x%d    %.1f kg ea · %.1f kg    ◆ %s    %s" % [
				str(row.name), int(row.count), float(row.each),
				float(row.total), str(src.label),
				("%d gold ea" % int(row.sell)) if int(row.sell) > 0
				else "unsellable"]
			b.add_theme_color_override("font_color",
				src.color if src.has("color") else UiKitRef.TEXT)
			var r: Dictionary = row
			b.pressed.connect(func() -> void:
				detail.text = "%s — %s  [%s · %.1f kg each]" % [
					str(r.name), str(r.desc), str(r.source.label),
					float(r.each)])
			list.add_child(b)
		v.add_child(detail)
		_page_tabs(cx, view.y - 58)

	# -- results mode ------------------------------------------------------------------
	func _build_results() -> void:
		var view := _view()
		var cx := view.x * 0.5
		_place(self, UiKitRef.make_title_ribbon("Victory", 380.0, true, 30),
			Vector2(cx - 190, 54))
		var panel := UiKitRef.make_ancient_panel("parchment", 0.99)
		_place(self, panel, Vector2(cx - 300, 126), Vector2(600, 452))
		var v := _panel_vbox(panel)
		v.add_child(UiKitRef.label(str(data.get("title", "Battle results")), 22,
			UiKitRef.INK, {"title": true, "weight": 800,
				"align": HORIZONTAL_ALIGNMENT_CENTER, "wrap": true}))
		v.add_child(UiKitRef.gold_rule())
		var items: Array = data.get("items", [])
		var lines := [
			["Time", MenuSelf.format_duration(
				float(data.get("duration_sec", 0.0)))],
			["Foes felled", "%d%s" % [int(data.get("kills", 0)),
				" (incl. %d boss)" % int(data.get("boss_kills", 0))
				if int(data.get("boss_kills", 0)) > 0 else ""]],
			["XP released", "%d XP (orbs — walk through them)" % int(data.get("xp", 0))],
			["Gold dropped", "%d gold (on the ground — pick it up)"
				% int(data.get("gold_dropped", 0))],
			["Spoils", ", ".join(PackedStringArray(items)) if not items.is_empty()
				else "—"],
			["Damage dealt / taken", "%d / %d" % [
				int(round(float(data.get("damage_dealt", 0.0)))),
				int(round(float(data.get("damage_taken", 0.0))))]],
			["Hits · crits", "%d · %d" % [int(data.get("hits", 0)),
				int(data.get("crits", 0))]],
			["Best combo", "%d hits · Rank %s" % [
				int(data.get("max_combo", 0)), str(data.get("best_rank", "D"))]],
		]
		for line in lines:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			var left := UiKitRef.label(str(line[0]), 16, UiKitRef.INK_SOFT,
				{"bold": true})
			left.custom_minimum_size.x = 210
			row.add_child(left)
			var right := UiKitRef.label(str(line[1]), 16, UiKitRef.INK,
				{"wrap": true})
			right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(right)
			v.add_child(row)
		var seal_row := HBoxContainer.new()
		seal_row.alignment = BoxContainer.ALIGNMENT_CENTER
		seal_row.add_theme_constant_override("separation", 16)
		v.add_child(seal_row)
		seal_row.add_child(UiKitRef.make_wax_seal(
			str(data.get("grade", "C")), 72.0))
		seal_row.add_child(UiKitRef.label("Battle grade %s" % str(data.get("grade", "C")),
			20, UiKitRef.INK, {"title": true, "weight": 800}))
		var cont := UiKitRef.button("Continue  [Enter]", Vector2(280, 48), true, 17)
		cont.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cont.pressed.connect(func() -> void: _fire("close"))
		_place(self, cont, Vector2(cx - 140, 596))


static func make_menu(ctx: Dictionary, callbacks: Dictionary) -> Screen:
	return Screen.new("menu", ctx, callbacks)


static func make_equipment(ctx: Dictionary, callbacks: Dictionary) -> Screen:
	return Screen.new("equipment", ctx, callbacks)


static func make_items(ctx: Dictionary, callbacks: Dictionary) -> Screen:
	return Screen.new("items", ctx, callbacks)


static func make_results(data: Dictionary, callbacks: Dictionary) -> Screen:
	return Screen.new("results", {}, callbacks, data)
