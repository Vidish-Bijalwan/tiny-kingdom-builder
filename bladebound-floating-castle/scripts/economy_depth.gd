class_name BBEconomyDepth
extends RefCounted
## Bladebound economy depth (night round 3, Lane S3).
##
## Layered ON TOP of economy.gd (BBEconomy stays the static catalogue:
## items, vendors, base prices, upgrade tiers, recipes). This module adds
## the living systems, all as pure functions over one JSON-safe state dict
## so main.gd can persist it verbatim in the save file:
##
##   state = {
##     version, day,                 # last simulated market day
##     market: {vendor: {item: {stock, target, demand, bought, sold}}},
##     craft_xp, crafted: {"item|quality": qty},
##     gear: {weapon|armour: {durability, quality, enchant, enchant_level}},
##     stall: {open, village, listings: [{item_id, qty, price}], till,
##             sales, earned},
##     trade: {active: {}|contract, done, earned},
##     events: [String]              # last market headlines (UI ticker)
##   }
##
## Baseline invariant: a fresh market prices EXACTLY at BBEconomy static
## prices (stock == target, demand == 1.0). Prices only move when the
## player trades, days simulate, or events hit — so existing shop tests
## and early-game balance are untouched until the economy actually moves.
##
## Gold convention matches economy.gd: gold is passed in, the new balance
## returned in the result dict; inventory dicts are mutated in place.
## Every rng is injectable for deterministic tests.

const Economy = preload("res://scripts/economy.gd")

const STATE_VERSION := 1
const PRICE_MULT_MIN := 0.55
const PRICE_MULT_MAX := 2.20
const STALL_MAX_LISTINGS := 6
const STALL_MAX_QTY := 99

## Villages: vendor ids are economy.gd VENDORS keys. produces/consumes are
## units/day drift applied to that village's vendor stock in simulate_day.
## footfall/wealth drive player-stall sales. pos mirrors main VILLAGE_DATA.
const VILLAGES: Dictionary = {
	"emberfall": {"name": "Emberfall Town", "pos": Vector3(0, 0, 16),
		"vendors": ["general", "blacksmith", "alchemist", "inn"],
		"footfall": 1.0, "wealth": 1.0,
		"produces": {"hp_potion": 2, "bread_loaf": 3},
		"consumes": {"flour_sack": 2, "pine_wood": 2, "skyiron_ore": 1,
			"hide_tough": 1, "riverfish": 1}},
	"wheatmere": {"name": "Wheatmere", "pos": Vector3(195, 0, 155),
		"vendors": ["wheatmere_market"],
		"footfall": 0.7, "wealth": 0.8,
		"produces": {"wheat_sheaf": 5, "flour_sack": 3, "bread_loaf": 4},
		"consumes": {"pine_wood": 1, "hp_potion": 1, "hide_tough": 1}},
	"pinehollow": {"name": "Pinehollow", "pos": Vector3(-265, 0, -195),
		"vendors": ["pinehollow_trader"],
		"footfall": 0.55, "wealth": 0.75,
		"produces": {"pine_wood": 5, "pine_resin": 3, "hide_tough": 2,
			"mooncap_mushroom": 2},
		"consumes": {"bread_loaf": 2, "flour_sack": 1, "hp_potion": 1}},
	"millbrook": {"name": "Millbrook", "pos": Vector3(335, 0, -275),
		"vendors": ["millbrook_chandlery"],
		"footfall": 0.65, "wealth": 0.9,
		"produces": {"riverfish": 4, "skyiron_ore": 2, "sunpetal_herb": 3},
		"consumes": {"pine_wood": 2, "bread_loaf": 2, "pine_resin": 1}},
	"aurelion": {"name": "Aurelion", "pos": Vector3(-430, 0, 330),
		"vendors": ["aurelion_boutique"],
		"footfall": 0.8, "wealth": 1.6,
		"produces": {"gem_sky": 1, "elixir_might": 1},
		"consumes": {"bread_loaf": 3, "cheese_wheel": 2, "riverfish": 2,
			"flour_sack": 2, "hide_tough": 2}},
}

const VENDOR_VILLAGE: Dictionary = {
	"general": "emberfall", "blacksmith": "emberfall",
	"alchemist": "emberfall", "inn": "emberfall",
	"wheatmere_market": "wheatmere", "pinehollow_trader": "pinehollow",
	"millbrook_chandlery": "millbrook", "aurelion_boutique": "aurelion",
}

## Named trade routes (flavour + contract generator seeds). Distances are
## straight-line metres between village anchors, rounded.
const ROUTES: Array = [
	{"id": "flour_road", "name": "The Flour Road", "from": "wheatmere",
		"to": "emberfall", "item_id": "flour_sack", "distance_m": 240,
		"risk": 0.05},
	{"id": "timber_trail", "name": "Timber Trail", "from": "pinehollow",
		"to": "millbrook", "item_id": "pine_wood", "distance_m": 605,
		"risk": 0.15},
	{"id": "resin_run", "name": "Resin Run", "from": "pinehollow",
		"to": "emberfall", "item_id": "pine_resin", "distance_m": 340,
		"risk": 0.10},
	{"id": "ore_cart", "name": "Ore Cart Road", "from": "millbrook",
		"to": "emberfall", "item_id": "skyiron_ore", "distance_m": 445,
		"risk": 0.12},
	{"id": "fish_fresh", "name": "Fresh-Fish Dash", "from": "millbrook",
		"to": "aurelion", "item_id": "riverfish", "distance_m": 765,
		"risk": 0.20},
	{"id": "palace_pantry", "name": "Palace Pantry Route",
		"from": "wheatmere", "to": "aurelion", "item_id": "bread_loaf",
		"distance_m": 650, "risk": 0.12},
	{"id": "potion_post", "name": "Potion Post", "from": "emberfall",
		"to": "pinehollow", "item_id": "hp_potion", "distance_m": 340,
		"risk": 0.10},
	{"id": "gem_convoy", "name": "Gem Convoy", "from": "aurelion",
		"to": "emberfall", "item_id": "gem_sky", "distance_m": 545,
		"risk": 0.25},
	{"id": "hide_haul", "name": "Hide Haul", "from": "pinehollow",
		"to": "aurelion", "item_id": "hide_tough", "distance_m": 540,
		"risk": 0.15},
	{"id": "herb_path", "name": "Sunpetal Path", "from": "millbrook",
		"to": "emberfall", "item_id": "sunpetal_herb", "distance_m": 445,
		"risk": 0.08},
]

## Crafting / gear quality tiers. mult scales effect & sell value;
## durability_mult scales how fast gear wears (better = slower).
const QUALITY_TIERS: Array = [
	{"id": "crude", "name": "Crude", "mult": 0.85, "durability_mult": 1.4,
		"weight": 18.0, "color": "#9a8f7a"},
	{"id": "common", "name": "Common", "mult": 1.0, "durability_mult": 1.0,
		"weight": 46.0, "color": "#e8e0cc"},
	{"id": "fine", "name": "Fine", "mult": 1.15, "durability_mult": 0.85,
		"weight": 24.0, "color": "#7fd08a"},
	{"id": "masterwork", "name": "Masterwork", "mult": 1.35,
		"durability_mult": 0.65, "weight": 9.0, "color": "#6ab4ff"},
	{"id": "legendary", "name": "Legendary", "mult": 1.65,
		"durability_mult": 0.45, "weight": 3.0, "color": "#ffb84d"},
]

## Enchantments: per-level effect the coordinator folds into combat.
## track: weapon|armour|both. Materials scale with the level being bought.
const ENCHANTMENTS: Dictionary = {
	"ember": {"name": "Emberbrand", "track": "weapon",
		"desc": "Hits ignite: burn damage over 3s.",
		"effect": {"stat": "burn_dps", "per_level": 4.0},
		"cost_gold": 160, "materials": {"rune_ember": 1, "pine_resin": 2}},
	"frost": {"name": "Frostbite", "track": "weapon",
		"desc": "Hits chill: enemies move and attack slower.",
		"effect": {"stat": "slow_pct", "per_level": 0.08},
		"cost_gold": 160, "materials": {"aether_shard": 1, "mooncap_mushroom": 2}},
	"storm": {"name": "Stormedge", "track": "weapon",
		"desc": "Crits chain lightning to a nearby enemy.",
		"effect": {"stat": "chain_damage", "per_level": 12.0},
		"cost_gold": 220, "materials": {"rune_crystal": 1, "aether_shard": 1}},
	"vampiric": {"name": "Leeching", "track": "weapon",
		"desc": "Hits return a trickle of HP.",
		"effect": {"stat": "lifesteal_pct", "per_level": 0.03},
		"cost_gold": 240, "materials": {"gem_sky": 1, "mooncap_mushroom": 2}},
	"guardian": {"name": "Guardian Ward", "track": "armour",
		"desc": "A ward absorbs part of every hit.",
		"effect": {"stat": "ward_flat", "per_level": 3.0},
		"cost_gold": 160, "materials": {"rune_teal": 1, "hide_tough": 2}},
	"swift": {"name": "Windstep", "track": "both",
		"desc": "Move and sprint faster, stamina drains slower.",
		"effect": {"stat": "speed_mult", "per_level": 0.04},
		"cost_gold": 140, "materials": {"aether_shard": 1, "sunpetal_herb": 2}},
	"fortune": {"name": "Fortune's Favour", "track": "both",
		"desc": "Enemies drop more gold; stall customers tip.",
		"effect": {"stat": "gold_mult", "per_level": 0.08},
		"cost_gold": 200, "materials": {"gem_sky": 1, "aether_shard": 1}},
}
const ENCHANT_MAX_LEVEL := 3


# ---- State ------------------------------------------------------------------

static func default_state() -> Dictionary:
	return {"version": STATE_VERSION, "day": 0, "market": {},
		"craft_xp": 0, "crafted": {},
		"gear": {"weapon": _default_gear(), "armour": _default_gear()},
		"stall": {"open": false, "village": "emberfall", "listings": [],
			"till": 0, "sales": 0, "earned": 0},
		"trade": {"active": {}, "done": 0, "earned": 0},
		"events": []}


static func _default_gear() -> Dictionary:
	return {"durability": 100.0, "quality": "common", "enchant": "",
		"enchant_level": 0}


## Normalise any (possibly old/partial/JSON-round-tripped) state in place:
## fills missing branches, clamps numbers, drops unknown quality/enchant
## ids. Safe to call on every open/save. Returns the same dict.
static func ensure_state(state: Dictionary) -> Dictionary:
	var d := default_state()
	for key in d:
		if not state.has(key) or typeof(state[key]) != typeof(d[key]):
			state[key] = d[key]
	state["version"] = STATE_VERSION
	state["day"] = maxi(0, int(state.day))
	state["craft_xp"] = maxi(0, int(state.craft_xp))
	for track in ["weapon", "armour"]:
		var g: Dictionary = state.gear.get(track, {})
		var dg := _default_gear()
		for k in dg:
			if not g.has(k):
				g[k] = dg[k]
		g["durability"] = clampf(float(g.durability), 0.0, 100.0)
		if quality_def(str(g.quality)).is_empty():
			g["quality"] = "common"
		if str(g.enchant) != "" and not ENCHANTMENTS.has(str(g.enchant)):
			g["enchant"] = ""
			g["enchant_level"] = 0
		g["enchant_level"] = clampi(int(g.enchant_level), 0,
			ENCHANT_MAX_LEVEL if str(g.enchant) != "" else 0)
		state.gear[track] = g
	var stall: Dictionary = state.stall
	stall["open"] = bool(stall.get("open", false))
	if not VILLAGES.has(str(stall.get("village", ""))):
		stall["village"] = "emberfall"
	if not (stall.get("listings") is Array):
		stall["listings"] = []
	stall["till"] = maxi(0, int(stall.get("till", 0)))
	stall["sales"] = maxi(0, int(stall.get("sales", 0)))
	stall["earned"] = maxi(0, int(stall.get("earned", 0)))
	return state


static func village_of_vendor(vendor_id: String) -> String:
	return str(VENDOR_VILLAGE.get(vendor_id, "emberfall"))


static func village_name(village_id: String) -> String:
	return str(VILLAGES.get(village_id, {}).get("name", village_id))


## Nearest village id to a world position (stall placement / contracts).
static func nearest_village(pos: Vector3) -> String:
	var best := "emberfall"
	var best_d := INF
	for vid in VILLAGES:
		var d: float = pos.distance_to(VILLAGES[vid].pos)
		if d < best_d:
			best_d = d
			best = vid
	return best


# ---- Dynamic market ---------------------------------------------------------

## Baseline stock target: producers hold deep stock, consumers run thin —
## that asymmetry is what makes trade routes profitable before any event.
static func stock_target(vendor_id: String, item_id: String) -> int:
	var village: Dictionary = VILLAGES[village_of_vendor(vendor_id)]
	var target := 12
	if village.produces.has(item_id):
		target += 10 + int(village.produces[item_id]) * 2
	if village.consumes.has(item_id):
		target -= 6
	return maxi(4, target)


static func market_entry(state: Dictionary, vendor_id: String,
		item_id: String) -> Dictionary:
	ensure_state(state)
	if not state.market.has(vendor_id):
		state.market[vendor_id] = {}
	var vm: Dictionary = state.market[vendor_id]
	if not vm.has(item_id):
		var target := stock_target(vendor_id, item_id)
		vm[item_id] = {"stock": float(target), "target": target,
			"demand": 1.0, "bought": 0, "sold": 0}
	return vm[item_id]


## Supply/demand multiplier. stock==target & demand==1 => exactly 1.0.
static func price_mult(state: Dictionary, vendor_id: String,
		item_id: String) -> float:
	var e := market_entry(state, vendor_id, item_id)
	var scarcity := clampf(float(e.target) / maxf(1.0, float(e.stock)),
		0.45, 2.6)
	var mult := pow(scarcity, 0.32) * clampf(float(e.demand), 0.65, 1.7)
	return clampf(mult, PRICE_MULT_MIN, PRICE_MULT_MAX)


static func dynamic_buy_price(state: Dictionary, vendor_id: String,
		item_id: String, reputation: int = 0) -> int:
	var base := Economy.buy_price(vendor_id, item_id, reputation)
	if base < 0:
		return -1
	return maxi(1, int(round(float(base)
		* price_mult(state, vendor_id, item_id))))


static func dynamic_sell_price(state: Dictionary, vendor_id: String,
		item_id: String) -> int:
	var base := Economy.sell_price(vendor_id, item_id)
	if base < 0:
		return -1
	var price := maxi(1, int(round(float(base)
		* price_mult(state, vendor_id, item_id))))
	# Anti-arbitrage: never sell back to the same keeper above 85% of
	# their (dynamic) buy price, however hot demand gets.
	var buy := dynamic_buy_price(state, vendor_id, item_id)
	if buy > 0:
		price = mini(price, maxi(1, int(floor(float(buy) * 0.85))))
	return price


## "HOT" / "soft" / "steady" for shop rows (ASCII: serif font lacks arrows).
static func trend_label(state: Dictionary, vendor_id: String,
		item_id: String) -> String:
	var m := price_mult(state, vendor_id, item_id)
	if m >= 1.25:
		return "HOT"
	if m >= 1.08:
		return "rising"
	if m <= 0.80:
		return "CHEAP"
	if m <= 0.92:
		return "soft"
	return "steady"


## Record a completed player trade so the market reacts: buying drains
## stock and heats demand; selling floods stock and cools it.
static func record_trade(state: Dictionary, vendor_id: String,
		item_id: String, qty: int, action: String) -> void:
	if qty <= 0 or Economy.item_def(item_id).is_empty():
		return
	var e := market_entry(state, vendor_id, item_id)
	if action == "buy":
		e["stock"] = maxf(0.0, float(e.stock) - qty)
		e["demand"] = clampf(float(e.demand) + 0.01 * qty, 0.65, 1.7)
		e["bought"] = int(e.bought) + qty
	elif action == "sell":
		e["stock"] = float(e.stock) + qty
		e["demand"] = clampf(float(e.demand) - 0.01 * qty, 0.65, 1.7)
		e["sold"] = int(e.sold) + qty


## Advance the market to `day` (calendar day_of_year). Production and
## consumption drift stock, demand mean-reverts, one seeded headline event
## may fire per day, and the player stall trades. Capped at 7 days per
## call so a long absence cannot detonate prices. Returns
## {days, events: [String], stall: {sales, earned}}.
static func simulate_day(state: Dictionary, day: int,
		rng: RandomNumberGenerator = null) -> Dictionary:
	ensure_state(state)
	var r := rng if rng else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var days := clampi(day - int(state.day), 0, 7)
	var headlines: Array = []
	var stall_result := {"sales": 0, "earned": 0}
	for _d in days:
		# Drift every touched market entry + seed village staples.
		for vendor_id in Economy.VENDORS:
			for item_id in Economy.VENDORS[vendor_id].stock:
				var e := market_entry(state, vendor_id, item_id)
				var village: Dictionary = VILLAGES[village_of_vendor(vendor_id)]
				var drift := float(village.produces.get(item_id, 0)) \
					- float(village.consumes.get(item_id, 0))
				# Mean-revert toward target, then apply produce/consume.
				e["stock"] = maxf(0.0, float(e.stock)
					+ (float(e.target) - float(e.stock)) * 0.18 + drift)
				e["demand"] = clampf(float(e.demand)
					+ (1.0 - float(e.demand)) * 0.22
					+ r.randf_range(-0.04, 0.04), 0.65, 1.7)
		var headline := _market_event(state, r)
		if headline != "":
			headlines.append(headline)
		var s := simulate_stall_day(state, r)
		stall_result["sales"] = int(stall_result.sales) + int(s.sales)
		stall_result["earned"] = int(stall_result.earned) + int(s.earned)
	if days > 0:
		state["day"] = day
		for h in headlines:
			state.events.push_front(h)
		while state.events.size() > 6:
			state.events.pop_back()
	return {"days": days, "events": headlines, "stall": stall_result}


static func _market_event(state: Dictionary,
		r: RandomNumberGenerator) -> String:
	if r.randf() > 0.45:
		return ""
	var village_ids: Array = VILLAGES.keys()
	var vid: String = village_ids[r.randi_range(0, village_ids.size() - 1)]
	var village: Dictionary = VILLAGES[vid]
	var vendor_id: String = village.vendors[0]
	var pool: Array = []
	for item_id in village.consumes:
		pool.append(item_id)
	for item_id in village.produces:
		pool.append(item_id)
	if pool.is_empty():
		return ""
	var item_id: String = pool[r.randi_range(0, pool.size() - 1)]
	var e := market_entry(state, vendor_id, item_id)
	var item_name := str(Economy.item_def(item_id).get("name", item_id))
	match r.randi_range(0, 3):
		0:  # shortage
			e["stock"] = maxf(0.0, float(e.stock) * 0.45)
			e["demand"] = clampf(float(e.demand) + 0.30, 0.65, 1.7)
			return "Shortage in %s: %s prices surge." % [
				village.name, item_name]
		1:  # bumper surplus
			e["stock"] = float(e.stock) + float(e.target) * 0.9
			e["demand"] = clampf(float(e.demand) - 0.22, 0.65, 1.7)
			return "Bumper supply in %s: %s going cheap." % [
				village.name, item_name]
		2:  # festival demand
			e["demand"] = clampf(float(e.demand) + 0.38, 0.65, 1.7)
			return "Festival in %s: everyone wants %s." % [
				village.name, item_name]
		_:  # caravan arrives
			e["stock"] = float(e.stock) + float(e.target) * 0.6
			return "A caravan reaches %s, restocking %s." % [
				village.name, item_name]


## Ranked live arbitrage: cheapest dynamic buy vs dearest dynamic sell
## across different villages, net of a rough travel cost. Only routes
## with a real margin are returned (honest data — no invented profit).
static func best_trade_routes(state: Dictionary, limit: int = 5) -> Array:
	ensure_state(state)
	var out: Array = []
	for item_id in Economy.ITEMS:
		if int(Economy.ITEMS[item_id].sell) <= 0:
			continue
		var cheap := {"vendor": "", "price": -1}
		var dear := {"vendor": "", "price": -1}
		for vendor_id in Economy.VENDORS:
			if item_id in Economy.VENDORS[vendor_id].stock:
				var bp := dynamic_buy_price(state, vendor_id, item_id)
				if bp > 0 and (int(cheap.price) < 0 or bp < int(cheap.price)):
					cheap = {"vendor": vendor_id, "price": bp}
			var sp := dynamic_sell_price(state, vendor_id, item_id)
			if sp > int(dear.price):
				dear = {"vendor": vendor_id, "price": sp}
		if str(cheap.vendor) == "" or str(dear.vendor) == "" \
				or village_of_vendor(str(cheap.vendor)) \
				== village_of_vendor(str(dear.vendor)):
			continue
		var margin := int(dear.price) - int(cheap.price)
		if margin <= 0:
			continue
		var from_v := village_of_vendor(str(cheap.vendor))
		var to_v := village_of_vendor(str(dear.vendor))
		var dist: float = VILLAGES[from_v].pos.distance_to(VILLAGES[to_v].pos)
		var travel := int(round(dist * 0.02))  # food/time sink estimate
		out.append({"item_id": item_id,
			"name": str(Economy.ITEMS[item_id].name),
			"from_village": from_v, "to_village": to_v,
			"buy_vendor": cheap.vendor, "sell_vendor": dear.vendor,
			"buy_price": int(cheap.price), "sell_price": int(dear.price),
			"margin": margin, "distance_m": int(round(dist)),
			"net_margin": margin - travel,
			"margin_pct": int(round(100.0 * margin
				/ maxf(1.0, float(cheap.price))))})
	out.sort_custom(func(a, b): return int(a.net_margin) > int(b.net_margin))
	return out.slice(0, maxi(0, limit))


# ---- Trade contracts --------------------------------------------------------

## Offer/accept a delivery contract along a named route. Reward beats
## selling the goods locally, scaled by distance and risk.
static func accept_contract(state: Dictionary, day: int,
		rng: RandomNumberGenerator = null) -> Dictionary:
	ensure_state(state)
	if not state.trade.active.is_empty():
		return {"ok": false, "msg": "Finish your current contract first."}
	var r := rng if rng else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var route: Dictionary = ROUTES[r.randi_range(0, ROUTES.size() - 1)]
	var qty := r.randi_range(3, 8)
	var unit := maxi(1, int(Economy.item_def(route.item_id).sell))
	var reward := int(round(unit * qty * (1.9 + float(route.risk) * 2.0)
		+ float(route.distance_m) * 0.06))
	var contract := {"route_id": route.id, "route_name": route.name,
		"from": route.from, "to": route.to, "item_id": route.item_id,
		"qty": qty, "reward": reward, "accepted_day": day,
		"deadline_day": day + 3}
	state.trade["active"] = contract
	return {"ok": true, "contract": contract.duplicate(),
		"msg": "%s: carry %s x%d from %s to %s by day %d — %d gold." % [
			route.name, Economy.item_def(route.item_id).name, qty,
			village_name(route.from), village_name(route.to),
			day + 3, reward]}


static func deliver_contract(state: Dictionary, inventory: Dictionary,
		village_id: String, day: int, gold: int) -> Dictionary:
	ensure_state(state)
	var c: Dictionary = state.trade.active
	if c.is_empty():
		return {"ok": false, "gold": gold, "msg": "No active contract."}
	if village_id != str(c.to):
		return {"ok": false, "gold": gold,
			"msg": "Deliver to %s, not here." % village_name(str(c.to))}
	if int(inventory.get(str(c.item_id), 0)) < int(c.qty):
		return {"ok": false, "gold": gold, "msg": "Need %s x%d (carry %d)."
			% [Economy.item_def(str(c.item_id)).name, int(c.qty),
				int(inventory.get(str(c.item_id), 0))]}
	var late := day > int(c.deadline_day)
	var pay := int(round(float(c.reward) * (0.6 if late else 1.0)))
	inventory[str(c.item_id)] = int(inventory[str(c.item_id)]) - int(c.qty)
	if int(inventory[str(c.item_id)]) <= 0:
		inventory.erase(str(c.item_id))
	state.trade["active"] = {}
	state.trade["done"] = int(state.trade.done) + 1
	state.trade["earned"] = int(state.trade.earned) + pay
	record_trade(state, str(VILLAGES[village_id].vendors[0]),
		str(c.item_id), int(c.qty), "sell")
	return {"ok": true, "gold": gold + pay, "earned": pay, "late": late,
		"msg": "Contract %s: +%d gold." % [
			"delivered late" if late else "complete", pay]}


static func cancel_contract(state: Dictionary) -> Dictionary:
	ensure_state(state)
	var had: bool = not state.trade.active.is_empty()
	state.trade["active"] = {}
	return {"ok": had, "msg": "Contract abandoned." if had
		else "No active contract."}


# ---- Crafting quality -------------------------------------------------------

static func quality_def(quality_id: String) -> Dictionary:
	for q in QUALITY_TIERS:
		if q.id == quality_id:
			return q
	return {}


static func quality_index(quality_id: String) -> int:
	for i in QUALITY_TIERS.size():
		if QUALITY_TIERS[i].id == quality_id:
			return i
	return 1


## Crafting level from accumulated craft XP (1..10).
static func craft_level(state: Dictionary) -> int:
	return clampi(1 + int(sqrt(maxf(0.0, float(state.get("craft_xp", 0)))
		/ 6.0)), 1, 10)


## Weighted quality roll; craft level shifts weight from crude/common
## toward fine/masterwork/legendary. bonus = station/skill luck 0..1.
static func roll_quality(state: Dictionary,
		rng: RandomNumberGenerator = null, bonus: float = 0.0) -> String:
	var r := rng if rng else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var lvl := craft_level(state)
	var weights: Array = []
	var total := 0.0
	for i in QUALITY_TIERS.size():
		var w := float(QUALITY_TIERS[i].weight)
		if i == 0:
			w = maxf(2.0, w - float(lvl) * 1.6)
		elif i == 1:
			w = maxf(14.0, w - float(lvl) * 2.2)
		else:
			w *= 1.0 + float(lvl - 1) * 0.16 + clampf(bonus, 0.0, 1.0) * 0.5
		weights.append(w)
		total += w
	var roll := r.randf() * total
	for i in QUALITY_TIERS.size():
		roll -= float(weights[i])
		if roll <= 0.0:
			return str(QUALITY_TIERS[i].id)
	return "common"


## Craft through economy.gd, then stamp a quality tier on the result.
## The item lands in inventory as usual (usable); the quality copy is
## tracked in state.crafted so it can sell for its quality premium and
## its buff potency can scale. Grants craft XP on top of recipe XP.
static func craft_with_quality(state: Dictionary, recipe_id: String,
		inventory: Dictionary, rng: RandomNumberGenerator = null,
		bonus: float = 0.0) -> Dictionary:
	ensure_state(state)
	var res: Dictionary = Economy.cook(recipe_id, inventory)
	if not bool(res.get("ok", false)):
		return res
	var quality := roll_quality(state, rng, bonus)
	var key := "%s|%s" % [str(res.result), quality]
	state.crafted[key] = int(state.crafted.get(key, 0)) + 1
	var craft_xp_gain := int(res.xp) + quality_index(quality) * 2
	state["craft_xp"] = int(state.craft_xp) + craft_xp_gain
	res["quality"] = quality
	res["quality_name"] = str(quality_def(quality).name)
	res["quality_mult"] = float(quality_def(quality).mult)
	res["craft_xp_gain"] = craft_xp_gain
	res["craft_level"] = craft_level(state)
	res["msg"] = "%s (%s quality)" % [str(res.msg), res.quality_name]
	return res


## Sell one quality-stamped crafted item at its premium. Consumes both
## the inventory copy and the quality stamp.
static func sell_crafted(state: Dictionary, vendor_id: String,
		item_id: String, quality: String, gold: int,
		inventory: Dictionary) -> Dictionary:
	ensure_state(state)
	var key := "%s|%s" % [item_id, quality]
	if int(state.crafted.get(key, 0)) <= 0 \
			or int(inventory.get(item_id, 0)) <= 0:
		return {"ok": false, "gold": gold, "msg": "No such crafted item."}
	var unit := dynamic_sell_price(state, vendor_id, item_id)
	if unit < 0:
		return {"ok": false, "gold": gold, "msg": "That cannot be sold."}
	var price := maxi(1, int(round(float(unit)
		* float(quality_def(quality).get("mult", 1.0)))))
	state.crafted[key] = int(state.crafted[key]) - 1
	if int(state.crafted[key]) <= 0:
		state.crafted.erase(key)
	inventory[item_id] = int(inventory[item_id]) - 1
	if int(inventory[item_id]) <= 0:
		inventory.erase(item_id)
	record_trade(state, vendor_id, item_id, 1, "sell")
	return {"ok": true, "gold": gold + price, "earned": price,
		"msg": "Sold %s %s for %d gold." % [quality_def(quality).name,
			Economy.item_def(item_id).name, price]}


# ---- Gear: durability, quality, enchanting ---------------------------------

static func gear(state: Dictionary, track: String) -> Dictionary:
	ensure_state(state)
	return state.gear["armour" if track == "armor" else track]


## Wear from use. amount is raw points (a sword hit ~0.35, a blocked
## hit on armour ~0.5); quality slows it. Returns durability after.
static func wear_gear(state: Dictionary, track: String,
		amount: float) -> float:
	var g := gear(state, track)
	var mult := float(quality_def(str(g.quality)).get("durability_mult", 1.0))
	g["durability"] = clampf(float(g.durability) - amount * mult, 0.0, 100.0)
	return float(g.durability)


static func durability_factor(durability: float) -> float:
	if durability <= 0.0:
		return 0.60  # broken: still swings, badly
	if durability < 25.0:
		return 0.80
	if durability < 50.0:
		return 0.92
	return 1.0


static func durability_label(durability: float) -> String:
	if durability <= 0.0:
		return "BROKEN"
	if durability < 25.0:
		return "Falling apart"
	if durability < 50.0:
		return "Worn"
	if durability < 85.0:
		return "Sound"
	return "Pristine"


## Combined combat multiplier for a track: quality x durability.
## Coordinator multiplies weapon damage / armour defense by this.
static func gear_effectiveness(state: Dictionary, track: String) -> float:
	var g := gear(state, track)
	return float(quality_def(str(g.quality)).get("mult", 1.0)) \
		* durability_factor(float(g.durability))


## Active enchant effect value (0 when unenchanted): {stat, value, name}.
static func enchant_effect(state: Dictionary, track: String) -> Dictionary:
	var g := gear(state, track)
	if str(g.enchant) == "" or int(g.enchant_level) <= 0:
		return {"stat": "", "value": 0.0, "name": ""}
	var def: Dictionary = ENCHANTMENTS[str(g.enchant)]
	return {"stat": str(def.effect.stat),
		"value": float(def.effect.per_level) * int(g.enchant_level),
		"name": str(def.name), "level": int(g.enchant_level)}


static func enchant_quote(state: Dictionary, track: String,
		enchant_id: String) -> Dictionary:
	var g := gear(state, track)
	var def: Dictionary = ENCHANTMENTS.get(enchant_id, {})
	if def.is_empty():
		return {"ok": false, "msg": "Unknown enchantment."}
	var t := "armour" if track == "armor" else track
	if str(def.track) != "both" and str(def.track) != t:
		return {"ok": false, "msg": "%s belongs on %s gear."
			% [def.name, def.track]}
	var next_level := int(g.enchant_level) + 1 \
		if str(g.enchant) == enchant_id else 1
	if next_level > ENCHANT_MAX_LEVEL:
		return {"ok": false, "msg": "%s is already at its peak (III)."
			% def.name}
	var materials := {}
	for item_id in def.materials:
		materials[item_id] = int(def.materials[item_id]) * next_level
	if next_level == ENCHANT_MAX_LEVEL:
		materials["gem_sky"] = int(materials.get("gem_sky", 0)) + 1
	return {"ok": true, "enchant_id": enchant_id, "name": def.name,
		"desc": def.desc, "next_level": next_level,
		"replaces": str(g.enchant) if str(g.enchant) != enchant_id else "",
		"cost_gold": int(def.cost_gold) * next_level,
		"materials": materials,
		"effect_value": float(def.effect.per_level) * next_level}


static func apply_enchant(state: Dictionary, track: String,
		enchant_id: String, gold: int, inventory: Dictionary) -> Dictionary:
	var quote := enchant_quote(state, track, enchant_id)
	if not bool(quote.get("ok", false)):
		quote["gold"] = gold
		return quote
	if gold < int(quote.cost_gold):
		return {"ok": false, "gold": gold,
			"msg": "Enchanting costs %d gold." % int(quote.cost_gold)}
	for item_id in quote.materials:
		if int(inventory.get(item_id, 0)) < int(quote.materials[item_id]):
			return {"ok": false, "gold": gold, "msg": "Missing %s x%d."
				% [Economy.item_def(item_id).name,
					int(quote.materials[item_id])]}
	for item_id in quote.materials:
		inventory[item_id] = int(inventory[item_id]) \
			- int(quote.materials[item_id])
		if int(inventory[item_id]) <= 0:
			inventory.erase(item_id)
	var g := gear(state, track)
	g["enchant"] = enchant_id
	g["enchant_level"] = int(quote.next_level)
	state["craft_xp"] = int(state.craft_xp) + 12 * int(quote.next_level)
	return {"ok": true, "gold": gold - int(quote.cost_gold),
		"enchant_id": enchant_id, "level": int(quote.next_level),
		"msg": "%s %s bound to your %s!" % [quote.name,
			["", "I", "II", "III"][int(quote.next_level)], track]}


## Strip an enchantment, recovering one aether shard. Free at the smithy
## workbench; the gold/materials sunk into it are gone (a real choice).
static func disenchant(state: Dictionary, track: String,
		inventory: Dictionary) -> Dictionary:
	var g := gear(state, track)
	if str(g.enchant) == "":
		return {"ok": false, "msg": "Nothing to disenchant."}
	var name := str(ENCHANTMENTS[str(g.enchant)].name)
	g["enchant"] = ""
	g["enchant_level"] = 0
	inventory["aether_shard"] = int(inventory.get("aether_shard", 0)) + 1
	return {"ok": true, "msg": "%s unravelled. Recovered an Aether Shard."
		% name}


## Repair quote. Smith: full restore for gold (scales with tier, quality
## and enchant — fine gear costs more to mend properly). Self: uses a
## repair kit or raw materials, restores less unless craft level is high.
static func repair_quote(state: Dictionary, track: String, tier: int,
		self_repair: bool = false) -> Dictionary:
	var g := gear(state, track)
	var missing := 100.0 - float(g.durability)
	if missing <= 0.5:
		return {"ok": false, "cost_gold": 0, "materials": {},
			"msg": "Already in perfect condition."}
	if self_repair:
		var restore := clampf(45.0 + float(craft_level(state)) * 6.0,
			45.0, 100.0)
		return {"ok": true, "cost_gold": 0, "restore": restore,
			"materials": {"repair_kit": 1},
			"msg": "Field repair: +%d durability." % int(restore)}
	var quality_mult := float(quality_def(str(g.quality)).get("mult", 1.0))
	var cost := maxi(3, int(round(missing / 100.0
		* (34.0 + 26.0 * float(tier)) * quality_mult
		* (1.0 + 0.15 * int(g.enchant_level)))))
	return {"ok": true, "cost_gold": cost, "materials": {},
		"restore": missing,
		"msg": "Smith repair: %d gold, full restore." % cost}


static func apply_repair(state: Dictionary, track: String, tier: int,
		gold: int, inventory: Dictionary,
		self_repair: bool = false) -> Dictionary:
	var quote := repair_quote(state, track, tier, self_repair)
	if not bool(quote.get("ok", false)):
		quote["gold"] = gold
		return quote
	if gold < int(quote.cost_gold):
		return {"ok": false, "gold": gold,
			"msg": "Repair costs %d gold." % int(quote.cost_gold)}
	for item_id in quote.materials:
		if int(inventory.get(item_id, 0)) < int(quote.materials[item_id]):
			return {"ok": false, "gold": gold, "msg": "Missing %s x%d."
				% [Economy.item_def(item_id).name,
					int(quote.materials[item_id])]}
	for item_id in quote.materials:
		inventory[item_id] = int(inventory[item_id]) \
			- int(quote.materials[item_id])
		if int(inventory[item_id]) <= 0:
			inventory.erase(item_id)
	var g := gear(state, track)
	g["durability"] = clampf(float(g.durability)
		+ float(quote.restore), 0.0, 100.0)
	return {"ok": true, "gold": gold - int(quote.cost_gold),
		"durability": float(g.durability),
		"msg": "%s repaired to %d%% (%s)." % [track.capitalize(),
			int(round(float(g.durability))),
			durability_label(float(g.durability))]}


## Reforge gear quality one step up (smith, gold + skyiron). Chance
## improves with craft level; failure keeps current quality (no downgrade
## below the starting tier — frustration without destruction).
static func reforge_quote(state: Dictionary, track: String) -> Dictionary:
	var g := gear(state, track)
	var idx := quality_index(str(g.quality))
	if idx >= QUALITY_TIERS.size() - 1:
		return {"ok": false, "msg": "Already Legendary — it cannot be finer."}
	return {"ok": true, "from": str(g.quality),
		"to": str(QUALITY_TIERS[idx + 1].id),
		"cost_gold": 90 * (idx + 1),
		"materials": {"skyiron_ore": idx + 1},
		"chance": clampf(0.45 + float(craft_level(state)) * 0.05
			- float(idx) * 0.07, 0.15, 0.92)}


static func apply_reforge(state: Dictionary, track: String, gold: int,
		inventory: Dictionary,
		rng: RandomNumberGenerator = null) -> Dictionary:
	var quote := reforge_quote(state, track)
	if not bool(quote.get("ok", false)):
		quote["gold"] = gold
		return quote
	if gold < int(quote.cost_gold):
		return {"ok": false, "gold": gold,
			"msg": "Reforging costs %d gold." % int(quote.cost_gold)}
	for item_id in quote.materials:
		if int(inventory.get(item_id, 0)) < int(quote.materials[item_id]):
			return {"ok": false, "gold": gold, "msg": "Missing %s x%d."
				% [Economy.item_def(item_id).name,
					int(quote.materials[item_id])]}
	for item_id in quote.materials:
		inventory[item_id] = int(inventory[item_id]) \
			- int(quote.materials[item_id])
		if int(inventory[item_id]) <= 0:
			inventory.erase(item_id)
	var r := rng if rng else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var success := r.randf() < float(quote.chance)
	if success:
		gear(state, track)["quality"] = str(quote.to)
	return {"ok": true, "success": success,
		"gold": gold - int(quote.cost_gold),
		"quality": str(gear(state, track).quality),
		"msg": "Reforged to %s!" % quality_def(str(quote.to)).name
			if success else "The steel refuses — quality unchanged."}


# ---- Player shop stall ------------------------------------------------------

static func open_stall(state: Dictionary, village_id: String) -> Dictionary:
	ensure_state(state)
	if not VILLAGES.has(village_id):
		return {"ok": false, "msg": "No market square there."}
	state.stall["open"] = true
	state.stall["village"] = village_id
	return {"ok": true, "msg": "Your stall opens in %s. List goods, then "
		% village_name(village_id) + "let the day's footfall trade."}


## Escrow goods from inventory onto the stall at the player's price.
static func list_item(state: Dictionary, inventory: Dictionary,
		item_id: String, qty: int, price: int) -> Dictionary:
	ensure_state(state)
	if not bool(state.stall.open):
		return {"ok": false, "msg": "Open your stall first."}
	var item := Economy.item_def(item_id)
	if item.is_empty() or int(item.sell) <= 0:
		return {"ok": false, "msg": "That cannot be sold."}
	qty = clampi(qty, 1, STALL_MAX_QTY)
	price = maxi(1, price)
	if int(inventory.get(item_id, 0)) < qty:
		return {"ok": false, "msg": "You carry %d, cannot list %d."
			% [int(inventory.get(item_id, 0)), qty]}
	for listing in state.stall.listings:
		if str(listing.item_id) == item_id:
			listing["qty"] = mini(STALL_MAX_QTY, int(listing.qty) + qty)
			listing["price"] = price
			inventory[item_id] = int(inventory[item_id]) - qty
			if int(inventory[item_id]) <= 0:
				inventory.erase(item_id)
			return {"ok": true, "msg": "Listed %s x%d at %d gold."
				% [item.name, int(listing.qty), price]}
	if state.stall.listings.size() >= STALL_MAX_LISTINGS:
		return {"ok": false, "msg": "Stall is full (%d listings)."
			% STALL_MAX_LISTINGS}
	inventory[item_id] = int(inventory[item_id]) - qty
	if int(inventory[item_id]) <= 0:
		inventory.erase(item_id)
	state.stall.listings.append({"item_id": item_id, "qty": qty,
		"price": price})
	return {"ok": true, "msg": "Listed %s x%d at %d gold."
		% [item.name, qty, price]}


static func unlist_item(state: Dictionary, inventory: Dictionary,
		item_id: String) -> Dictionary:
	ensure_state(state)
	for i in state.stall.listings.size():
		var listing: Dictionary = state.stall.listings[i]
		if str(listing.item_id) == item_id:
			inventory[item_id] = int(inventory.get(item_id, 0)) \
				+ int(listing.qty)
			state.stall.listings.remove_at(i)
			return {"ok": true, "msg": "Took %s back off the stall."
				% Economy.item_def(item_id).name}
	return {"ok": false, "msg": "Not listed."}


## Close the stall: unsold goods return to inventory; till stays until
## collected (collect_till) so closing never silently banks gold.
static func close_stall(state: Dictionary,
		inventory: Dictionary) -> Dictionary:
	ensure_state(state)
	for listing in state.stall.listings:
		inventory[str(listing.item_id)] = int(inventory.get(
			str(listing.item_id), 0)) + int(listing.qty)
	state.stall["listings"] = []
	state.stall["open"] = false
	return {"ok": true, "till": int(state.stall.till),
		"msg": "Stall closed. Till holds %d gold." % int(state.stall.till)}


static func collect_till(state: Dictionary, gold: int) -> Dictionary:
	ensure_state(state)
	var amount := int(state.stall.till)
	state.stall["till"] = 0
	return {"ok": amount > 0, "gold": gold + amount, "earned": amount,
		"msg": "Collected %d gold from the till." % amount if amount > 0
			else "The till is empty."}


## One day of stall trading. Demand per listing = village footfall x
## wealth x appetite (consumed goods sell, produced goods glut) x price
## fairness vs the local dynamic sell price. Overpricing kills sales;
## fair/under pricing moves stock. Sales feed the local market too.
static func simulate_stall_day(state: Dictionary,
		rng: RandomNumberGenerator = null) -> Dictionary:
	ensure_state(state)
	if not bool(state.stall.open) or state.stall.listings.is_empty():
		return {"sales": 0, "earned": 0, "lines": []}
	var r := rng if rng else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var village_id := str(state.stall.village)
	var village: Dictionary = VILLAGES[village_id]
	var vendor_id: String = village.vendors[0]
	var total_sales := 0
	var total_earned := 0
	var lines: Array = []
	for listing in state.stall.listings:
		var item_id := str(listing.item_id)
		var fair := maxi(1, dynamic_sell_price(state, vendor_id, item_id))
		var fairness := clampf(float(fair) / float(maxi(1, int(listing.price))),
			0.0, 1.6)
		var appetite := 1.0
		if village.consumes.has(item_id):
			appetite = 1.5
		elif village.produces.has(item_id):
			appetite = 0.45
		var expected := 3.2 * float(village.footfall) * float(village.wealth) \
			* appetite * pow(fairness, 1.6)
		var buyers := int(floor(expected + r.randf()))
		var sold := clampi(buyers, 0, int(listing.qty))
		if sold > 0:
			var earned := sold * int(listing.price)
			listing["qty"] = int(listing.qty) - sold
			total_sales += sold
			total_earned += earned
			lines.append("Sold %s x%d for %d gold." % [
				Economy.item_def(item_id).name, sold, earned])
			record_trade(state, vendor_id, item_id, sold, "sell")
	state.stall.listings = state.stall.listings.filter(
		func(l): return int(l.qty) > 0)
	state.stall["till"] = int(state.stall.till) + total_earned
	state.stall["sales"] = int(state.stall.sales) + total_sales
	state.stall["earned"] = int(state.stall.earned) + total_earned
	return {"sales": total_sales, "earned": total_earned, "lines": lines}


# ---- UI summary -------------------------------------------------------------

## Compact lines for shop/blacksmith/inventory panels.
static func summary_lines(state: Dictionary) -> Array:
	ensure_state(state)
	var lines: Array = []
	lines.append("Crafting Lv%d · %d craft XP" % [craft_level(state),
		int(state.craft_xp)])
	for track in ["weapon", "armour"]:
		var g := gear(state, track)
		var ench := ""
		if str(g.enchant) != "":
			ench = " · %s %s" % [ENCHANTMENTS[str(g.enchant)].name,
				["", "I", "II", "III"][int(g.enchant_level)]]
		lines.append("%s: %s, %d%% durability (%s)%s" % [
			track.capitalize(), quality_def(str(g.quality)).name,
			int(round(float(g.durability))),
			durability_label(float(g.durability)), ench])
	if bool(state.stall.open):
		lines.append("Stall open in %s: %d listings, till %d gold" % [
			village_name(str(state.stall.village)),
			state.stall.listings.size(), int(state.stall.till)])
	elif int(state.stall.till) > 0:
		lines.append("Stall till waiting: %d gold" % int(state.stall.till))
	if not state.trade.active.is_empty():
		var c: Dictionary = state.trade.active
		lines.append("Contract: %s x%d → %s by day %d (%d gold)" % [
			Economy.item_def(str(c.item_id)).name, int(c.qty),
			village_name(str(c.to)), int(c.deadline_day), int(c.reward)])
	for event in state.events.slice(0, 2):
		lines.append("Market: " + str(event))
	return lines
