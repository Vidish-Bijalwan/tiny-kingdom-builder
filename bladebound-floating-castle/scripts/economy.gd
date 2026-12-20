class_name BBEconomy
extends RefCounted
## Bladebound economy (Lane 3, improvement items 92-94, 95, 98, 99, 101, 102).
##
## All static data + logic; no scene dependency. Inventory convention shared
## with quests.gd / save_system.gd: Dictionary item_id -> int count.
## Gold is passed in and the new balance returned (ints are by value), so the
## coordinator stays the single owner of main.gd's `gold`, `hp_potions`,
## `mp_potions` vars. Items "hp_potion"/"mp_potion" map onto those two vars:
## after buy/sell/cook, sync counts both ways (see report hook points).
##
## Living systems (dynamic prices, trade routes, quality, enchanting,
## durability/repair, player stall) live in economy_depth.gd (Lane S3),
## layered over these static tables; baseline prices here never move.
##
## Price balance anchor: a normal enemy drops 4-11 gold, a boss ~44-51,
## meat sells for 8-16 (main.gd _drop_loot/_collect_loot). A potion at
## 35 gold is therefore ~5 kills; an inn night at 25 is a real but fair sink.

## kind: consumable|food|material|quest|gear|rune|tool
## buff (food/elixir): {stat, amount, duration_sec} — coordinator applies.
const ITEMS: Dictionary = {
	"hp_potion": {"name": "HP Potion", "kind": "consumable", "buy": 35, "sell": 12,
		"desc": "Restores 45 HP. Press 4."},
	"mp_potion": {"name": "MP Potion", "kind": "consumable", "buy": 35, "sell": 12,
		"desc": "Restores 55 MP. Press 5."},
	"elixir_might": {"name": "Elixir of Might", "kind": "consumable", "buy": 120, "sell": 40,
		"desc": "+20% sword damage for 3 minutes.",
		"buff": {"stat": "damage_mult", "amount": 0.20, "duration_sec": 180}},
	"elixir_swift": {"name": "Elixir of Swiftness", "kind": "consumable", "buy": 100, "sell": 34,
		"desc": "+15% move speed, stamina drains slower, 3 minutes.",
		"buff": {"stat": "speed_mult", "amount": 0.15, "duration_sec": 180}},
	"elixir_stone": {"name": "Elixir of Stone", "kind": "consumable", "buy": 110, "sell": 36,
		"desc": "-25% damage taken for 3 minutes.",
		"buff": {"stat": "damage_taken_mult", "amount": -0.25, "duration_sec": 180}},
	"bomb_skyfire": {"name": "Skyfire Bomb", "kind": "consumable", "buy": 60, "sell": 20,
		"desc": "Thrown bomb: 70 AoE damage, cracks ore nodes."},
	"trap_snare": {"name": "Hunter's Snare", "kind": "consumable", "buy": 45, "sell": 15,
		"desc": "Roots the first enemy or animal that crosses it for 4s."},
	"bread_loaf": {"name": "Wheatmere Bread", "kind": "food", "buy": 8, "sell": 3,
		"desc": "Old Mother Grain's finest. +20 HP over 10s.",
		"buff": {"stat": "hp_regen", "amount": 2.0, "duration_sec": 10}},
	"cheese_wheel": {"name": "Millbrook Cheese", "kind": "food", "buy": 18, "sell": 6,
		"desc": "Aged by the river air. +40 HP over 20s.",
		"buff": {"stat": "hp_regen", "amount": 2.0, "duration_sec": 20}},
	"apple_sky": {"name": "Sky Apple", "kind": "food", "buy": 6, "sell": 2,
		"desc": "Crisp, cold, faintly humming. +10 HP, +10 MP.",
		"buff": {"stat": "hp_flat", "amount": 10.0, "duration_sec": 0}},
	"stew_hearty": {"name": "Hearty Hunter's Stew", "kind": "food", "buy": 0, "sell": 22,
		"desc": "Cooked at a campfire. +60 HP over 30s, +10% stamina regen.",
		"buff": {"stat": "hp_regen", "amount": 2.0, "duration_sec": 30}},
	"pie_wheat": {"name": "Golden Wheat Pie", "kind": "food", "buy": 0, "sell": 26,
		"desc": "Wheatmere festival pie. +15% XP for 5 minutes.",
		"buff": {"stat": "xp_mult", "amount": 0.15, "duration_sec": 300}},
	"soup_sunpetal": {"name": "Sunpetal Soup", "kind": "food", "buy": 0, "sell": 24,
		"desc": "Warm as the flower's name. +50 MP over 25s.",
		"buff": {"stat": "mp_regen", "amount": 2.0, "duration_sec": 25}},
	"skewer_riverfish": {"name": "Riverfish Skewer", "kind": "food", "buy": 0, "sell": 20,
		"desc": "Millbrook brook fish, pine-smoked. +12% swim/sprint speed 4 min.",
		"buff": {"stat": "speed_mult", "amount": 0.12, "duration_sec": 240}},
	"raw_meat": {"name": "Raw Meat", "kind": "material", "buy": 10, "sell": 5,
		"desc": "From hunted animals. Cook it before it turns."},
	"cooked_meat": {"name": "Campfire Roast", "kind": "food", "buy": 0, "sell": 14,
		"desc": "Seared over open flame. Filling; +30 HP over 15s.",
		"buff": {"stat": "hp_regen", "amount": 2.0, "duration_sec": 15}},
	"antidote": {"name": "Antidote", "kind": "consumable", "buy": 45, "sell": 15,
		"desc": "Cures poison and clears dazed heads. Press 7."},
	"splint": {"name": "Limb Splint", "kind": "consumable", "buy": 30, "sell": 10,
		"desc": "Binds a bruised/sprained/broken limb. Press 7."},
	"bedroll": {"name": "Climber's Bedroll", "kind": "tool", "buy": 55, "sell": 18,
		"desc": "Sleep in the wild [L]. Wears out; repair kits mend it."},
	"healing_crystal": {"name": "Healing Crystal", "kind": "consumable", "buy": 90, "sell": 30,
		"desc": "Shatter [8]: full HP, cures poison, mends limbs."},
	"teleport_crystal": {"name": "Teleport Crystal", "kind": "consumable", "buy": 140, "sell": 46,
		"desc": "Shatter [9]: return to Emberfall plaza at once."},
	"hide_tough": {"name": "Tough Hide", "kind": "material", "buy": 24, "sell": 11,
		"desc": "Boar or wolf hide. Armour upgrades want this."},
	"wheat_sheaf": {"name": "Wheat Sheaf", "kind": "material", "buy": 9, "sell": 4,
		"desc": "Golden mere wheat, hand-bound."},
	"flour_sack": {"name": "Flour Sack", "kind": "material", "buy": 16, "sell": 7,
		"desc": "Ground by Old Mother Grain herself."},
	"pine_wood": {"name": "Pine Wood", "kind": "material", "buy": 12, "sell": 5,
		"desc": "Straight Pinehollow timber."},
	"pine_resin": {"name": "Pine Resin", "kind": "material", "buy": 20, "sell": 9,
		"desc": "Lantern oil, sealant, alchemy base."},
	"skyiron_ore": {"name": "Skyiron Ore", "kind": "material", "buy": 42, "sell": 19,
		"desc": "Ore that fell with the castle. Sings when struck."},
	"sunpetal_herb": {"name": "Sunpetal Herb", "kind": "material", "buy": 15, "sell": 7,
		"desc": "Yellow riverbank flower. Salves and soups."},
	"mooncap_mushroom": {"name": "Mooncap Mushroom", "kind": "material", "buy": 26, "sell": 12,
		"desc": "Glows faintly at night. Alchemists pay well."},
	"riverfish": {"name": "Riverfish", "kind": "material", "buy": 14, "sell": 6,
		"desc": "From Millbrook's sky-river."},
	"gem_sky": {"name": "Sky Gem", "kind": "material", "buy": 90, "sell": 45,
		"desc": "A cut crystal from the castle's heart. Pure value."},
	"aether_shard": {"name": "Aether Shard", "kind": "material", "buy": 75, "sell": 32,
		"desc": "Crystallised sky-magic. Enchanting consumes these."},
	"repair_kit": {"name": "Field Repair Kit", "kind": "tool", "buy": 40, "sell": 14,
		"desc": "Whetstone, rivets, oilcloth. Mend gear away from a smithy."},
	"rune_teal": {"name": "Teal Rune", "kind": "rune", "buy": 180, "sell": 60,
		"desc": "Socket: sword skills cost 20% less mana."},
	"rune_ember": {"name": "Ember Rune", "kind": "rune", "buy": 220, "sell": 74,
		"desc": "Socket: hits ignite for burn damage over 3s."},
	"rune_crystal": {"name": "Crystal Rune", "kind": "rune", "buy": 260, "sell": 88,
		"desc": "Socket: +15% crit chance, crits flash crystal-white."},
	"wheatmere_signet": {"name": "Wheatmere Signet", "kind": "quest", "buy": 0, "sell": 0,
		"desc": "Odda's mark. Wheatmere prices smile at you."},
	"aurelion_medallion": {"name": "Aurelion Medallion", "kind": "quest", "buy": 0, "sell": 0,
		"desc": "The palace guard's respect, in gold."},
	"fishing_rod": {"name": "Sky-River Fishing Rod", "kind": "tool", "buy": 80, "sell": 27,
		"desc": "For Millbrook's brook and any patient climber."},
	"pickaxe": {"name": "Skyiron Pickaxe", "kind": "tool", "buy": 70, "sell": 23,
		"desc": "Mines ore nodes twice as fast."},
	"wood_axe": {"name": "Woodcutter's Axe", "kind": "tool", "buy": 65, "sell": 21,
		"desc": "Fells gathering pines twice as fast."},
}

## Vendor types. open/close are time_of_day fractions (main.gd: 0.25 sunrise,
## 0.5 noon, 0.75 sunset) for item 102 (shops close at night).
const VENDORS: Dictionary = {
	"general": {"name": "Emberfall General Store", "keeper": "Tomas the Provisioner",
		"greeting": "Potions, bread, and everything a climber forgets until the wilds remind them.",
		"stock": ["hp_potion", "mp_potion", "bread_loaf", "cheese_wheel", "apple_sky",
			"trap_snare", "fishing_rod", "pickaxe", "wood_axe",
			"antidote", "splint", "bedroll", "repair_kit"],
		"price_mult": 1.0, "buyback_mult": 1.0, "open": 0.27, "close": 0.74},
	"blacksmith": {"name": "Emberfall Smithy", "keeper": "Halla Ironhand",
		"greeting": "Steel remembers every blow. Let me teach yours some new ones.",
		"stock": ["skyiron_ore", "hide_tough", "bomb_skyfire", "rune_teal",
			"rune_ember", "rune_crystal", "pickaxe", "wood_axe"],
		"price_mult": 1.05, "buyback_mult": 1.15, "open": 0.28, "close": 0.72},
	"alchemist": {"name": "The Bubbling Cauldron", "keeper": "Widow Fen",
		"greeting": "Mind the green one, dear. It minds you back.",
		"stock": ["hp_potion", "mp_potion", "elixir_might", "elixir_swift",
			"elixir_stone", "sunpetal_herb", "mooncap_mushroom", "pine_resin",
			"aether_shard", "antidote", "healing_crystal", "teleport_crystal"],
		"price_mult": 1.1, "buyback_mult": 1.2, "open": 0.30, "close": 0.80},
	"inn": {"name": "The Emberfall Inn", "keeper": "Innkeeper Rosa",
		"greeting": "Bed, stew, and a door that locks. What more does a climber need?",
		"stock": ["bread_loaf", "cheese_wheel", "apple_sky", "stew_hearty",
			"bedroll", "antidote"],
		"price_mult": 0.95, "buyback_mult": 0.8, "open": 0.0, "close": 1.0},
	"wheatmere_market": {"name": "Wheatmere Market Stall", "keeper": "Miller Odda",
		"greeting": "Flour's fresh, bread's warm, prices are honest.",
		"stock": ["bread_loaf", "wheat_sheaf", "flour_sack", "apple_sky", "hp_potion"],
		"price_mult": 0.9, "buyback_mult": 1.1, "open": 0.27, "close": 0.73},
	"pinehollow_trader": {"name": "Pinehollow Timber Trader", "keeper": "Woodcutter Sella",
		"greeting": "Wood, resin, hide. The forest provides; I merely invoice.",
		"stock": ["pine_wood", "pine_resin", "hide_tough", "trap_snare", "wood_axe",
			"repair_kit"],
		"price_mult": 0.9, "buyback_mult": 1.15, "open": 0.27, "close": 0.73},
	"millbrook_chandlery": {"name": "Millbrook Chandlery", "keeper": "Millwright Bram",
		"greeting": "Ore, fish, and lamp oil. The wheel turns; so does trade.",
		"stock": ["skyiron_ore", "riverfish", "sunpetal_herb", "mp_potion", "fishing_rod",
			"repair_kit"],
		"price_mult": 0.92, "buyback_mult": 1.1, "open": 0.27, "close": 0.74},
	"aurelion_boutique": {"name": "Aurelion Palace Boutique", "keeper": "Madame Solenne",
		"greeting": "For climbers the throne has noticed. Others may look.",
		"stock": ["elixir_might", "elixir_swift", "elixir_stone", "rune_teal",
			"rune_ember", "rune_crystal", "gem_sky", "aether_shard"],
		"price_mult": 1.25, "buyback_mult": 0.9, "open": 0.30, "close": 0.70},
}

const INN_TIERS: Dictionary = {
	"floor": {"name": "Common Room Floor", "cost": 8, "hp_frac": 0.5, "mp_frac": 0.5,
		"desc": "A blanket by the fire. Half a rest."},
	"bed": {"name": "Proper Bed", "cost": 25, "hp_frac": 1.0, "mp_frac": 1.0,
		"desc": "Full HP/MP, wake at sunrise. The classic."},
	"suite": {"name": "Climber's Suite", "cost": 60, "hp_frac": 1.0, "mp_frac": 1.0,
		"desc": "Full rest plus Well-Rested: +10% XP until next sleep.",
		"buff": {"stat": "xp_mult", "amount": 0.10, "duration_sec": 3600}},
}

## Blacksmith upgrade tiers 0..5 (item 94). damage_mult / defense_bonus are
## multipliers/adds the coordinator folds into its damage formulas.
const UPGRADE_TIERS: Array = [
	{"tier": 0, "name": "Worn", "cost_gold": 0, "materials": {},
		"damage_mult": 1.0, "defense_bonus": 0.0},
	{"tier": 1, "name": "Sharpened", "cost_gold": 80,
		"materials": {"skyiron_ore": 1}, "damage_mult": 1.12, "defense_bonus": 2.0},
	{"tier": 2, "name": "Skyiron-Edged", "cost_gold": 180,
		"materials": {"skyiron_ore": 2, "hide_tough": 1},
		"damage_mult": 1.25, "defense_bonus": 4.0},
	{"tier": 3, "name": "Tempered", "cost_gold": 340,
		"materials": {"skyiron_ore": 3, "pine_resin": 2},
		"damage_mult": 1.40, "defense_bonus": 7.0},
	{"tier": 4, "name": "Runed", "cost_gold": 600,
		"materials": {"skyiron_ore": 4, "gem_sky": 1},
		"damage_mult": 1.58, "defense_bonus": 10.0},
	{"tier": 5, "name": "Queen's Steel", "cost_gold": 1000,
		"materials": {"skyiron_ore": 6, "gem_sky": 2, "rune_crystal": 1},
		"damage_mult": 1.80, "defense_bonus": 14.0},
]

const RUNE_SOCKET_COST := 150  # gold to socket/swap a rune at the smithy

## Gathering node types (item 99) + placed nodes near settlements/biomes.
## Coordinator spawns visuals at pos; state dict (node_id -> ready_at_elapsed)
## lives in the save. respawn_sec is in game seconds (main.gd `elapsed`).
const NODE_TYPES: Dictionary = {
	"herb": {"name": "Sunpetal Patch", "yield_item": "sunpetal_herb",
		"yield_min": 1, "yield_max": 3, "respawn_sec": 240.0, "tool": "",
		"gather_sec": 1.6, "xp": 4},
	"mushroom": {"name": "Mooncap Ring", "yield_item": "mooncap_mushroom",
		"yield_min": 1, "yield_max": 2, "respawn_sec": 360.0, "tool": "",
		"gather_sec": 1.6, "xp": 6},
	"ore": {"name": "Skyiron Vein", "yield_item": "skyiron_ore",
		"yield_min": 1, "yield_max": 2, "respawn_sec": 420.0, "tool": "pickaxe",
		"gather_sec": 3.0, "xp": 8},
	"wood": {"name": "Straight Pine", "yield_item": "pine_wood",
		"yield_min": 2, "yield_max": 4, "respawn_sec": 300.0, "tool": "wood_axe",
		"gather_sec": 2.6, "xp": 6},
	"wheat": {"name": "Golden Wheat", "yield_item": "wheat_sheaf",
		"yield_min": 2, "yield_max": 4, "respawn_sec": 200.0, "tool": "",
		"gather_sec": 1.4, "xp": 3},
	"resin": {"name": "Resinous Pine", "yield_item": "pine_resin",
		"yield_min": 1, "yield_max": 2, "respawn_sec": 330.0, "tool": "",
		"gather_sec": 2.0, "xp": 5},
	"fishing": {"name": "Sky-River Fishing Spot", "yield_item": "riverfish",
		"yield_min": 1, "yield_max": 2, "respawn_sec": 120.0, "tool": "fishing_rod",
		"gather_sec": 4.0, "xp": 7},
}

const GATHER_NODES: Array = [
	{"id": "herb_emberfall_e", "type": "herb", "pos": Vector3(46, 0, 40)},
	{"id": "herb_millbrook_river", "type": "herb", "pos": Vector3(351, 0, -295)},
	{"id": "herb_temple", "type": "herb", "pos": Vector3(-138, 0, -348)},
	{"id": "mushroom_pinehollow", "type": "mushroom", "pos": Vector3(-282, 0, -178)},
	{"id": "mushroom_temple", "type": "mushroom", "pos": Vector3(-162, 0, -372)},
	{"id": "ore_millbrook_w", "type": "ore", "pos": Vector3(315, 0, -289)},
	{"id": "ore_tower", "type": "ore", "pos": Vector3(506, 0, 106)},
	{"id": "ore_ruin", "type": "ore", "pos": Vector3(604, 0, -314)},
	{"id": "ore_aurelion", "type": "ore", "pos": Vector3(-462, 0, 306)},
	{"id": "wood_pinehollow_n", "type": "wood", "pos": Vector3(-248, 0, -222)},
	{"id": "wood_pinehollow_s", "type": "wood", "pos": Vector3(-290, 0, -164)},
	{"id": "wood_emberfall_w", "type": "wood", "pos": Vector3(-58, 0, 44)},
	{"id": "wheat_wheatmere_w", "type": "wheat", "pos": Vector3(181, 0, 165)},
	{"id": "wheat_wheatmere_e", "type": "wheat", "pos": Vector3(214, 0, 142)},
	{"id": "resin_hollow_pine", "type": "resin", "pos": Vector3(-258, 0, -188)},
	{"id": "resin_forest_s", "type": "resin", "pos": Vector3(-120, 0, -300)},
	{"id": "fish_millbrook", "type": "fishing", "pos": Vector3(343, 0, -262)},
	{"id": "fish_emberfall_lake", "type": "fishing", "pos": Vector3(64, 0, -18)},
]

## Cooking at campfires (item 101). result item carries the food buff.
const RECIPES: Dictionary = {
	"stew_hearty": {"name": "Hearty Hunter's Stew", "result": "stew_hearty",
		"ingredients": {"raw_meat": 2, "sunpetal_herb": 1}, "xp": 10},
	"pie_wheat": {"name": "Golden Wheat Pie", "result": "pie_wheat",
		"ingredients": {"flour_sack": 1, "apple_sky": 2}, "xp": 12},
	"soup_sunpetal": {"name": "Sunpetal Soup", "result": "soup_sunpetal",
		"ingredients": {"sunpetal_herb": 2, "mooncap_mushroom": 1}, "xp": 12},
	"skewer_riverfish": {"name": "Riverfish Skewer", "result": "skewer_riverfish",
		"ingredients": {"riverfish": 2, "pine_wood": 1}, "xp": 10},
	"cooked_meat": {"name": "Campfire Roast", "result": "cooked_meat",
		"ingredients": {"raw_meat": 1}, "xp": 6},
	"bread_baked": {"name": "Campfire Bread", "result": "bread_loaf",
		"ingredients": {"flour_sack": 1}, "xp": 5},
	"flour_milled": {"name": "Hand-Milled Flour", "result": "flour_sack",
		"ingredients": {"wheat_sheaf": 3}, "xp": 5},
	"potion_brewed_hp": {"name": "Brewed HP Potion", "result": "hp_potion",
		"ingredients": {"sunpetal_herb": 2, "pine_resin": 1}, "xp": 8},
	"aether_shard_cut": {"name": "Cut Aether Shard", "result": "aether_shard",
		"ingredients": {"gem_sky": 1, "mooncap_mushroom": 1}, "xp": 16},
	"repair_kit_assembled": {"name": "Assemble Repair Kit", "result": "repair_kit",
		"ingredients": {"skyiron_ore": 1, "pine_wood": 1, "hide_tough": 1}, "xp": 10},
	"potion_brewed_mp": {"name": "Brewed MP Potion", "result": "mp_potion",
		"ingredients": {"mooncap_mushroom": 2, "apple_sky": 1}, "xp": 8},
}


static func item_def(item_id: String) -> Dictionary:
	return ITEMS.get(item_id, {})


static func vendor_def(vendor_id: String) -> Dictionary:
	return VENDORS.get(vendor_id, {})


## Reputation discount (item 111): 0% at 0 rep, up to 20% at 200+.
static func discount_for_rep(reputation: int) -> float:
	return clampf(float(reputation) / 1000.0, 0.0, 0.20)


static func is_open(vendor_id: String, time_of_day: float) -> bool:
	var vendor := vendor_def(vendor_id)
	if vendor.is_empty():
		return false
	return time_of_day >= float(vendor.open) and time_of_day <= float(vendor.close)


static func buy_price(vendor_id: String, item_id: String,
		reputation: int = 0) -> int:
	var vendor := vendor_def(vendor_id)
	var item := item_def(item_id)
	if vendor.is_empty() or item.is_empty() or int(item.buy) <= 0:
		return -1
	var price := float(item.buy) * float(vendor.price_mult) \
		* (1.0 - discount_for_rep(reputation))
	return maxi(1, int(round(price)))


static func sell_price(vendor_id: String, item_id: String) -> int:
	var vendor := vendor_def(vendor_id)
	var item := item_def(item_id)
	if vendor.is_empty() or item.is_empty() or int(item.sell) <= 0:
		return -1  # quest items and unsellables
	return maxi(1, int(round(float(item.sell) * float(vendor.buyback_mult))))


## Shop rows for UI: [{item_id, name, desc, price, owned}]
static func shop_rows(vendor_id: String, inventory: Dictionary,
		reputation: int = 0) -> Array:
	var rows: Array = []
	var vendor := vendor_def(vendor_id)
	if vendor.is_empty():
		return rows
	for item_id in vendor.stock:
		var item := item_def(item_id)
		rows.append({"item_id": item_id, "name": item.name, "desc": item.desc,
			"price": buy_price(vendor_id, item_id, reputation),
			"owned": int(inventory.get(item_id, 0))})
	return rows


## Buy qty of an item. Mutates inventory; returns
## {ok, gold (new balance), spent, msg}. Gold check is authoritative here.
static func buy(vendor_id: String, item_id: String, qty: int, gold: int,
		inventory: Dictionary, reputation: int = 0) -> Dictionary:
	var vendor := vendor_def(vendor_id)
	if vendor.is_empty():
		return {"ok": false, "gold": gold, "msg": "No such vendor."}
	if item_id not in vendor.stock:
		return {"ok": false, "gold": gold,
			"msg": "%s does not stock that." % vendor.keeper}
	qty = maxi(1, qty)
	var unit := buy_price(vendor_id, item_id, reputation)
	if unit < 0:
		return {"ok": false, "gold": gold, "msg": "That is not for sale."}
	var total := unit * qty
	if gold < total:
		return {"ok": false, "gold": gold,
			"msg": "Not enough gold: need %d, have %d." % [total, gold]}
	inventory[item_id] = int(inventory.get(item_id, 0)) + qty
	return {"ok": true, "gold": gold - total, "spent": total,
		"msg": "Bought %s x%d for %d gold." % [item_def(item_id).name, qty, total]}


static func sell(vendor_id: String, item_id: String, qty: int, gold: int,
		inventory: Dictionary) -> Dictionary:
	var vendor := vendor_def(vendor_id)
	if vendor.is_empty():
		return {"ok": false, "gold": gold, "msg": "No such vendor."}
	var unit := sell_price(vendor_id, item_id)
	if unit < 0:
		return {"ok": false, "gold": gold, "msg": "That cannot be sold."}
	qty = clampi(qty, 1, maxi(1, int(inventory.get(item_id, 0))))
	if int(inventory.get(item_id, 0)) <= 0:
		return {"ok": false, "gold": gold, "msg": "You do not carry any."}
	var total := unit * qty
	inventory[item_id] = int(inventory[item_id]) - qty
	if int(inventory[item_id]) <= 0:
		inventory.erase(item_id)
	return {"ok": true, "gold": gold + total, "earned": total,
		"msg": "Sold %s x%d for %d gold." % [item_def(item_id).name, qty, total]}


## Inn rest (item 93): coordinator sets hp/mp fractions, advances
## time_of_day to wake_time (sunrise), applies buff, triggers autosave.
static func inn_rest(tier_id: String, gold: int,
		reputation: int = 0) -> Dictionary:
	var tier: Dictionary = INN_TIERS.get(tier_id, {})
	if tier.is_empty():
		return {"ok": false, "gold": gold, "msg": "No such room."}
	var cost := maxi(1, int(round(float(tier.cost)
		* (1.0 - discount_for_rep(reputation)))))
	if gold < cost:
		return {"ok": false, "gold": gold,
			"msg": "Not enough gold for the %s (%d)." % [tier.name, cost]}
	return {"ok": true, "gold": gold - cost, "cost": cost,
		"hp_frac": float(tier.hp_frac), "mp_frac": float(tier.mp_frac),
		"wake_time": 0.30, "buff": tier.get("buff", {}),
		"msg": "You rest: %s. Dawn finds you ready." % tier.name}


static func upgrade_quote(current_tier: int) -> Dictionary:
	if current_tier >= UPGRADE_TIERS.size() - 1:
		return {"ok": false, "msg": "Already at Queen's Steel — the finest tier."}
	var next: Dictionary = UPGRADE_TIERS[current_tier + 1]
	return {"ok": true, "next_tier": current_tier + 1, "name": next.name,
		"cost_gold": int(next.cost_gold), "materials": next.materials.duplicate(),
		"damage_mult": float(next.damage_mult),
		"defense_bonus": float(next.defense_bonus)}


## Apply a blacksmith upgrade (weapon or armour track share the tier table).
static func apply_upgrade(current_tier: int, gold: int,
		inventory: Dictionary) -> Dictionary:
	var quote := upgrade_quote(current_tier)
	if not quote.ok:
		quote["gold"] = gold
		quote["tier"] = current_tier
		return quote
	if gold < int(quote.cost_gold):
		return {"ok": false, "gold": gold, "tier": current_tier,
			"msg": "Not enough gold: need %d." % int(quote.cost_gold)}
	for item_id in quote.materials:
		if int(inventory.get(item_id, 0)) < int(quote.materials[item_id]):
			return {"ok": false, "gold": gold, "tier": current_tier,
				"msg": "Missing %s x%d." % [item_def(item_id).name,
					int(quote.materials[item_id])]}
	for item_id in quote.materials:
		inventory[item_id] = int(inventory[item_id]) - int(quote.materials[item_id])
		if int(inventory[item_id]) <= 0:
			inventory.erase(item_id)
	return {"ok": true, "gold": gold - int(quote.cost_gold),
		"tier": int(quote.next_tier), "damage_mult": quote.damage_mult,
		"defense_bonus": quote.defense_bonus,
		"msg": "Upgraded to %s! Damage x%.2f." % [quote.name, quote.damage_mult]}


## Repair sink (item 92): durability 0..1, cost scales with tier.
static func repair_quote(durability: float, tier: int) -> int:
	if durability >= 0.999:
		return 0
	return maxi(2, int(round((1.0 - clampf(durability, 0.0, 1.0))
		* (30.0 + 25.0 * float(tier)))))


static func apply_repair(durability: float, tier: int, gold: int) -> Dictionary:
	var cost := repair_quote(durability, tier)
	if cost == 0:
		return {"ok": true, "gold": gold, "durability": 1.0,
			"msg": "Already in perfect condition."}
	if gold < cost:
		return {"ok": false, "gold": gold, "durability": durability,
			"msg": "Repair costs %d gold." % cost}
	return {"ok": true, "gold": gold - cost, "durability": 1.0,
		"msg": "Repaired for %d gold. Good as new." % cost}


## Socket/swap a rune (item 95). Returns the previously socketed rune id so
## the coordinator can return it to inventory.
static func socket_rune(rune_id: String, current_rune: String, gold: int,
		inventory: Dictionary) -> Dictionary:
	var item := item_def(rune_id)
	if item.is_empty() or item.kind != "rune":
		return {"ok": false, "gold": gold, "msg": "That is not a rune."}
	if int(inventory.get(rune_id, 0)) <= 0:
		return {"ok": false, "gold": gold, "msg": "You do not carry that rune."}
	if gold < RUNE_SOCKET_COST:
		return {"ok": false, "gold": gold,
			"msg": "Socketing costs %d gold." % RUNE_SOCKET_COST}
	inventory[rune_id] = int(inventory[rune_id]) - 1
	if int(inventory[rune_id]) <= 0:
		inventory.erase(rune_id)
	if current_rune != "":
		inventory[current_rune] = int(inventory.get(current_rune, 0)) + 1
	return {"ok": true, "gold": gold - RUNE_SOCKET_COST, "socketed": rune_id,
		"returned": current_rune,
		"msg": "%s socketed. %s" % [item.name, item.desc]}


static func gather_node(node_id: String) -> Dictionary:
	for node in GATHER_NODES:
		if node.id == node_id:
			return node
	return {}


## node_state: Dictionary node_id -> ready_at (main.gd `elapsed` seconds).
static func can_gather(node_id: String, node_state: Dictionary,
		now_elapsed: float) -> bool:
	return now_elapsed >= float(node_state.get(node_id, 0.0))


## Gather from a node. Tool items halve gather time (returned for the
## coordinator's progress bar) but are not required. Mutates inventory and
## node_state. rng injectable for deterministic tests.
static func gather(node_id: String, node_state: Dictionary, now_elapsed: float,
		inventory: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	var node := gather_node(node_id)
	if node.is_empty():
		return {"ok": false, "msg": "Nothing to gather here."}
	var type_def: Dictionary = NODE_TYPES[node.type]
	if not can_gather(node_id, node_state, now_elapsed):
		var wait := int(ceil(float(node_state[node_id]) - now_elapsed))
		return {"ok": false, "msg": "%s needs time to recover (%ds)."
			% [type_def.name, wait]}
	var amount: int
	if rng:
		amount = rng.randi_range(int(type_def.yield_min), int(type_def.yield_max))
	else:
		amount = randi_range(int(type_def.yield_min), int(type_def.yield_max))
	var item_id: String = type_def.yield_item
	inventory[item_id] = int(inventory.get(item_id, 0)) + amount
	node_state[node_id] = now_elapsed + float(type_def.respawn_sec)
	var gather_sec := float(type_def.gather_sec)
	if type_def.tool != "" and int(inventory.get(type_def.tool, 0)) > 0:
		gather_sec *= 0.5
	return {"ok": true, "item_id": item_id, "amount": amount,
		"xp": int(type_def.xp), "gather_sec": gather_sec,
		"msg": "Gathered %s x%d." % [item_def(item_id).name, amount]}


static func can_cook(recipe_id: String, inventory: Dictionary) -> Dictionary:
	var recipe: Dictionary = RECIPES.get(recipe_id, {})
	if recipe.is_empty():
		return {"ok": false, "msg": "Unknown recipe."}
	for item_id in recipe.ingredients:
		if int(inventory.get(item_id, 0)) < int(recipe.ingredients[item_id]):
			return {"ok": false, "msg": "Missing %s x%d."
				% [item_def(item_id).name, int(recipe.ingredients[item_id])]}
	return {"ok": true, "msg": "Ready to cook %s." % recipe.name}


static func cook(recipe_id: String, inventory: Dictionary) -> Dictionary:
	var check := can_cook(recipe_id, inventory)
	if not check.ok:
		return check
	var recipe: Dictionary = RECIPES[recipe_id]
	for item_id in recipe.ingredients:
		inventory[item_id] = int(inventory[item_id]) - int(recipe.ingredients[item_id])
		if int(inventory[item_id]) <= 0:
			inventory.erase(item_id)
	inventory[recipe.result] = int(inventory.get(recipe.result, 0)) + 1
	return {"ok": true, "result": recipe.result, "xp": int(recipe.xp),
		"msg": "Cooked %s! +%d XP." % [recipe.name, int(recipe.xp)]}


## Eat/drink a food or elixir: consumes one, returns its buff for the
## coordinator to apply ({stat, amount, duration_sec}).
static func consume(item_id: String, inventory: Dictionary) -> Dictionary:
	var item := item_def(item_id)
	if item.is_empty() or not item.has("buff"):
		return {"ok": false, "msg": "That cannot be consumed."}
	if int(inventory.get(item_id, 0)) <= 0:
		return {"ok": false, "msg": "You do not carry any %s." % item.name}
	inventory[item_id] = int(inventory[item_id]) - 1
	if int(inventory[item_id]) <= 0:
		inventory.erase(item_id)
	return {"ok": true, "buff": item.buff.duplicate(),
		"msg": "%s: %s" % [item.name, item.desc]}


## Total sell value of an inventory at a vendor (for UI / wealth stats).
static func inventory_value(vendor_id: String, inventory: Dictionary) -> int:
	var total := 0
	for item_id in inventory:
		var unit := sell_price(vendor_id, item_id)
		if unit > 0:
			total += unit * int(inventory[item_id])
	return total
