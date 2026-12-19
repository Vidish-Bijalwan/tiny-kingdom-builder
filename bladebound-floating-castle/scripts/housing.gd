class_name BBHousing
extends RefCounted
## Bladebound player housing (night round 2, Lane R3).
##
## Buy or rent a home in any of the five settlements, place furniture on a
## real interior grid (footprints, rotation, overlap + bounds checks),
## stash items in home storage, and rest for a comfort-scaled bonus.
## All logic is scene-free: gold is passed in and the new balance returned
## (economy.gd convention), inventory dictionaries are mutated in place.
## The panel builder at the bottom is the only UI; main.gd owns opening,
## closing, mouse mode and applying the rest bonus.
##
## Balance anchor: enemy 4-11 gold, boss ~50, inn bed 25/night. Renting
## the starter cottage (18/day) undercuts the inn once you sleep most
## nights; buying (1,200) is a long-term sink, not a first-hour purchase.
##
## Save shape (to_dict/from_dict, stored under "housing" in the save):
##   {owned:[ids], rented:{id:days_left}, active_house:id,
##    placed:{house_id:[{uid,furniture_id,x,y,rot}]},
##    furniture_owned:{furniture_id:unplaced_count},
##    storage:{house_id:{item_id:count}}, next_uid:int}

const UiKitRef = preload("res://scripts/ui_kit.gd")

## interior: grid cells (w x d). storage: total item count the chest holds.
## furniture_slots caps placed pieces. base_comfort is the bare house.
const HOUSES: Dictionary = {
	"emberfall_cottage": {"name": "Emberfall Cottage", "village": "Emberfall Town",
		"buy": 1200, "rent_per_day": 18, "min_level": 1,
		"interior": [6, 5], "storage": 40, "furniture_slots": 10,
		"base_comfort": 2,
		"desc": "A snug stone cottage off the plaza. The embers drift past the window at night."},
	"pinehollow_cabin": {"name": "Pinehollow Cabin", "village": "Pinehollow",
		"buy": 1500, "rent_per_day": 20, "min_level": 2,
		"interior": [6, 6], "storage": 50, "furniture_slots": 12,
		"base_comfort": 3,
		"desc": "Timber and resin under the Hollow Pine. Something tall watches, but politely."},
	"wheatmere_farmhouse": {"name": "Wheatmere Farmhouse", "village": "Wheatmere",
		"buy": 1900, "rent_per_day": 24, "min_level": 3,
		"interior": [8, 6], "storage": 80, "furniture_slots": 16,
		"base_comfort": 3,
		"desc": "Wide rooms, a deep pantry, and Old Mother Grain turning beyond the wheat."},
	"millbrook_riverside": {"name": "Millbrook Riverside House", "village": "Millbrook",
		"buy": 3200, "rent_per_day": 38, "min_level": 5,
		"interior": [8, 7], "storage": 110, "furniture_slots": 20,
		"base_comfort": 5,
		"desc": "The sky-river sings past the porch. Best sleep on Floor 1, Bram swears."},
	"emberfall_townhouse": {"name": "Emberfall Townhouse", "village": "Emberfall Town",
		"buy": 4500, "rent_per_day": 52, "min_level": 7,
		"interior": [9, 7], "storage": 140, "furniture_slots": 24,
		"base_comfort": 6,
		"desc": "Two floors by the market. Room for trophies, guests, and a proper armoury."},
	"aurelion_villa": {"name": "Aurelion Villa", "village": "Aurelion",
		"buy": 9000, "rent_per_day": 95, "min_level": 10,
		"interior": [11, 8], "storage": 220, "furniture_slots": 32,
		"base_comfort": 9,
		"desc": "Marble, gold leaf, and a view of the palace. The throne has noticed you."},
}

## footprint: grid cells [w, d] at rot 0. comfort feeds the rest bonus.
## kind: sleep|seat|table|storage|decor|work — a bed (sleep) is required
## for the full rest; without one you only doze.
const FURNITURE: Dictionary = {
	"straw_bed": {"name": "Straw Bed", "price": 60, "comfort": 3,
		"footprint": [1, 2], "kind": "sleep", "desc": "Lumpy, warm, yours."},
	"oak_bed": {"name": "Oak Bed", "price": 220, "comfort": 6,
		"footprint": [2, 2], "kind": "sleep", "desc": "Pinehollow oak, feather mattress."},
	"canopy_bed": {"name": "Canopy Bed", "price": 650, "comfort": 10,
		"footprint": [2, 3], "kind": "sleep", "desc": "Aurelion silk curtains. Sleeps like a rumour of royalty."},
	"wooden_chair": {"name": "Wooden Chair", "price": 25, "comfort": 1,
		"footprint": [1, 1], "kind": "seat", "desc": "Four legs, no wobble. Mostly."},
	"armchair": {"name": "Armchair", "price": 140, "comfort": 4,
		"footprint": [1, 1], "kind": "seat", "desc": "For sharpening swords and telling lies about bosses."},
	"dining_table": {"name": "Dining Table", "price": 90, "comfort": 2,
		"footprint": [2, 1], "kind": "table", "desc": "Seats four climbers and one argument."},
	"bookshelf": {"name": "Bookshelf", "price": 160, "comfort": 3,
		"footprint": [2, 1], "kind": "decor", "desc": "Floor guides, bestiaries, one suspicious diary."},
	"hearth": {"name": "Stone Hearth", "price": 300, "comfort": 6,
		"footprint": [2, 1], "kind": "decor", "desc": "A real fire. Winter and wolves stay outside."},
	"woven_rug": {"name": "Woven Rug", "price": 45, "comfort": 2,
		"footprint": [2, 2], "kind": "decor", "desc": "Wheatmere weave in ember red."},
	"potted_plant": {"name": "Potted Skyfern", "price": 35, "comfort": 2,
		"footprint": [1, 1], "kind": "decor", "desc": "It hums faintly when rain is coming."},
	"trophy_case": {"name": "Trophy Case", "price": 380, "comfort": 5,
		"footprint": [2, 1], "kind": "decor", "desc": "Boss horns and villain masks, behind glass."},
	"weapon_rack": {"name": "Weapon Rack", "price": 180, "comfort": 3,
		"footprint": [2, 1], "kind": "work", "desc": "Every blade you own, oiled and ready."},
	"alchemy_bench": {"name": "Alchemy Bench", "price": 420, "comfort": 4,
		"footprint": [2, 1], "kind": "work", "desc": "Brew at home. The green one still minds you back."},
	"lantern_stand": {"name": "Lantern Stand", "price": 55, "comfort": 2,
		"footprint": [1, 1], "kind": "decor", "desc": "Pine-resin lantern, soft gold light."},
	"storage_chest": {"name": "Storage Chest", "price": 120, "comfort": 1,
		"footprint": [2, 1], "kind": "storage", "desc": "+30 home storage while placed."},
	"bathtub": {"name": "Copper Bathtub", "price": 340, "comfort": 6,
		"footprint": [2, 1], "kind": "decor", "desc": "Hot water after a boss fight. Civilisation."},
}

const SELL_BACK_FRAC := 0.6
const CHEST_STORAGE_BONUS := 30
const MAX_RENT_DAYS := 90

var owned: Array = []  # house ids
var rented: Dictionary = {}  # house_id -> days_left (int)
var active_house := ""
var placed: Dictionary = {}  # house_id -> Array of piece dicts
var furniture_owned: Dictionary = {}  # furniture_id -> unplaced count
var storage: Dictionary = {}  # house_id -> {item_id: count}
var next_uid := 1


static func house_def(house_id: String) -> Dictionary:
	return HOUSES.get(house_id, {})


static func furniture_def(furniture_id: String) -> Dictionary:
	return FURNITURE.get(furniture_id, {})


func is_owned(house_id: String) -> bool:
	return house_id in owned


func is_rented(house_id: String) -> bool:
	return int(rented.get(house_id, 0)) > 0


func has_home(house_id: String) -> bool:
	return is_owned(house_id) or is_rented(house_id)


func homes() -> Array:
	var out: Array = []
	for house_id in HOUSES:
		if has_home(house_id):
			out.append(house_id)
	return out


func rent_days_left(house_id: String) -> int:
	return int(rented.get(house_id, 0))


## Rows for the panel / any listing UI. Pure data, no nodes.
func listings(gold: int, level: int) -> Array:
	var out: Array = []
	for house_id in HOUSES:
		var d: Dictionary = HOUSES[house_id]
		out.append({
			"house_id": house_id, "name": d.name, "village": d.village,
			"desc": d.desc, "buy": int(d.buy),
			"rent_per_day": int(d.rent_per_day),
			"min_level": int(d.min_level),
			"storage": int(d.storage), "furniture_slots": int(d.furniture_slots),
			"owned": is_owned(house_id), "rented": is_rented(house_id),
			"days_left": rent_days_left(house_id),
			"active": active_house == house_id,
			"can_buy": not is_owned(house_id) and gold >= int(d.buy)
				and level >= int(d.min_level),
			"can_rent": not is_owned(house_id)
				and gold >= int(d.rent_per_day)
				and level >= int(d.min_level),
			"comfort": comfort_score(house_id) if has_home(house_id)
				else int(d.base_comfort),
		})
	return out


func buy_house(house_id: String, gold: int, level: int) -> Dictionary:
	var d := house_def(house_id)
	if d.is_empty():
		return {"ok": false, "gold": gold, "msg": "No such house."}
	if is_owned(house_id):
		return {"ok": false, "gold": gold,
			"msg": "You already own %s." % d.name}
	if level < int(d.min_level):
		return {"ok": false, "gold": gold,
			"msg": "%s needs Level %d." % [d.name, int(d.min_level)]}
	if gold < int(d.buy):
		return {"ok": false, "gold": gold,
			"msg": "Not enough gold: %s costs %d, you have %d."
				% [d.name, int(d.buy), gold]}
	owned.append(house_id)
	rented.erase(house_id)  # buying out a rental ends the rent
	if active_house == "":
		active_house = house_id
	return {"ok": true, "gold": gold - int(d.buy),
		"msg": "You own %s. Welcome home." % d.name}


## Rent (or extend a rental) for `days`. Renting a second home is fine;
## each lease ticks down on its own.
func rent_house(house_id: String, gold: int, level: int,
		days: int = 7) -> Dictionary:
	var d := house_def(house_id)
	if d.is_empty():
		return {"ok": false, "gold": gold, "msg": "No such house."}
	if is_owned(house_id):
		return {"ok": false, "gold": gold,
			"msg": "You own %s — no rent due." % d.name}
	if level < int(d.min_level):
		return {"ok": false, "gold": gold,
			"msg": "%s needs Level %d." % [d.name, int(d.min_level)]}
	days = clampi(days, 1, MAX_RENT_DAYS)
	var already := rent_days_left(house_id)
	if already + days > MAX_RENT_DAYS:
		days = MAX_RENT_DAYS - already
		if days <= 0:
			return {"ok": false, "gold": gold,
				"msg": "Lease already at the %d-day maximum." % MAX_RENT_DAYS}
	var cost := int(d.rent_per_day) * days
	if gold < cost:
		return {"ok": false, "gold": gold,
			"msg": "Not enough gold: %d days at %s is %d, you have %d."
				% [days, d.name, cost, gold]}
	rented[house_id] = already + days
	if active_house == "":
		active_house = house_id
	return {"ok": true, "gold": gold - cost,
		"msg": "Rented %s for %d day(s) — %d day(s) on the lease."
			% [d.name, days, already + days]}


## Sell an owned house back at 60%. Refused while furniture/storage is
## inside, so nothing is ever silently destroyed.
func sell_house(house_id: String, gold: int) -> Dictionary:
	var d := house_def(house_id)
	if d.is_empty() or not is_owned(house_id):
		return {"ok": false, "gold": gold, "msg": "You do not own that house."}
	if not placed_pieces(house_id).is_empty():
		return {"ok": false, "gold": gold,
			"msg": "Move the furniture out of %s first." % d.name}
	if storage_used(house_id) > 0:
		return {"ok": false, "gold": gold,
			"msg": "Empty the storage in %s first." % d.name}
	var refund := int(round(float(d.buy) * SELL_BACK_FRAC))
	owned.erase(house_id)
	if active_house == house_id:
		var rest := homes()
		active_house = str(rest[0]) if not rest.is_empty() else ""
	return {"ok": true, "gold": gold + refund,
		"msg": "Sold %s for %d gold." % [d.name, refund]}


func set_active_house(house_id: String) -> Dictionary:
	if not has_home(house_id):
		return {"ok": false, "msg": "That is not your home (yet)."}
	active_house = house_id
	return {"ok": true, "msg": "%s is now your home." % house_def(house_id).name}


## One in-game day passes: leases tick, expired ones end. Furniture and
## storage stay put but locked (has_home false) until re-rented/bought —
## nothing is deleted. Returns event strings for the chat log.
func tick_day() -> Array:
	var events: Array = []
	for house_id in rented.keys():
		var left := int(rented[house_id]) - 1
		if left <= 0:
			rented.erase(house_id)
			events.append(("Your lease on %s has ended. Furniture and "
				+ "storage are locked inside until you rent or buy again.")
				% house_def(house_id).name)
			if active_house == house_id:
				var rest := homes()
				active_house = str(rest[0]) if not rest.is_empty() else ""
		else:
			rented[house_id] = left
			if left == 1:
				events.append("Rent due: %s has 1 day left on the lease."
					% house_def(house_id).name)
	return events


# ---- Furniture ---------------------------------------------------------

func buy_furniture(furniture_id: String, gold: int) -> Dictionary:
	var d := furniture_def(furniture_id)
	if d.is_empty():
		return {"ok": false, "gold": gold, "msg": "No such furniture."}
	if gold < int(d.price):
		return {"ok": false, "gold": gold,
			"msg": "Not enough gold: %s costs %d, you have %d."
				% [d.name, int(d.price), gold]}
	furniture_owned[furniture_id] = int(furniture_owned.get(furniture_id, 0)) + 1
	return {"ok": true, "gold": gold - int(d.price),
		"msg": "Bought %s. Place it in your home." % d.name}


func unplaced_count(furniture_id: String) -> int:
	return int(furniture_owned.get(furniture_id, 0))


func placed_pieces(house_id: String) -> Array:
	return placed.get(house_id, [])


## Footprint after rotation (rot in quarter turns 0..3).
static func footprint_of(furniture_id: String, rot: int) -> Vector2i:
	var d := furniture_def(furniture_id)
	if d.is_empty():
		return Vector2i.ZERO
	var fp: Array = d.footprint
	var w := int(fp[0])
	var dep := int(fp[1])
	return Vector2i(dep, w) if rot % 2 == 1 else Vector2i(w, dep)


func _rects_overlap(a: Rect2i, b: Rect2i) -> bool:
	return a.position.x < b.position.x + b.size.x \
		and b.position.x < a.position.x + a.size.x \
		and a.position.y < b.position.y + b.size.y \
		and b.position.y < a.position.y + a.size.y


## Why a placement fails, or "" if it fits. ignore_uid lets a piece move
## over its own current cells.
func placement_error(house_id: String, furniture_id: String,
		x: int, y: int, rot: int, ignore_uid: int = -1) -> String:
	var house := house_def(house_id)
	if house.is_empty():
		return "No such house."
	if not has_home(house_id):
		return "You do not live there."
	if furniture_def(furniture_id).is_empty():
		return "No such furniture."
	var pieces := placed_pieces(house_id)
	if ignore_uid < 0 and pieces.size() >= int(house.furniture_slots):
		return "%s is full (%d furniture slots)." \
			% [house.name, int(house.furniture_slots)]
	var fp := footprint_of(furniture_id, rot)
	var interior: Array = house.interior
	if x < 0 or y < 0 or x + fp.x > int(interior[0]) \
			or y + fp.y > int(interior[1]):
		return "That does not fit inside %s." % house.name
	var rect := Rect2i(x, y, fp.x, fp.y)
	for piece in pieces:
		if int(piece.uid) == ignore_uid:
			continue
		var other_fp := footprint_of(str(piece.furniture_id), int(piece.rot))
		var other := Rect2i(int(piece.x), int(piece.y), other_fp.x, other_fp.y)
		if _rects_overlap(rect, other):
			return "Blocked by the %s." \
				% furniture_def(str(piece.furniture_id)).name
	return ""


func place_furniture(house_id: String, furniture_id: String,
		x: int, y: int, rot: int = 0) -> Dictionary:
	if unplaced_count(furniture_id) <= 0:
		return {"ok": false,
			"msg": "You do not own an unplaced %s."
				% furniture_def(furniture_id).get("name", furniture_id)}
	var err := placement_error(house_id, furniture_id, x, y, rot)
	if err != "":
		return {"ok": false, "msg": err}
	var piece := {"uid": next_uid, "furniture_id": furniture_id,
		"x": x, "y": y, "rot": rot % 4}
	next_uid += 1
	if not placed.has(house_id):
		placed[house_id] = []
	placed[house_id].append(piece)
	furniture_owned[furniture_id] = unplaced_count(furniture_id) - 1
	if int(furniture_owned[furniture_id]) <= 0:
		furniture_owned.erase(furniture_id)
	return {"ok": true, "piece": piece.duplicate(),
		"msg": "Placed the %s." % furniture_def(furniture_id).name}


## First free spot (row-major, tries rot 0 then 1) or {} if none.
func find_free_spot(house_id: String, furniture_id: String) -> Dictionary:
	var house := house_def(house_id)
	if house.is_empty():
		return {}
	var interior: Array = house.interior
	for rot in [0, 1]:
		var fp := footprint_of(furniture_id, rot)
		for y in range(int(interior[1]) - fp.y + 1):
			for x in range(int(interior[0]) - fp.x + 1):
				if placement_error(house_id, furniture_id, x, y, rot) == "":
					return {"x": x, "y": y, "rot": rot}
	return {}


func place_furniture_auto(house_id: String, furniture_id: String) -> Dictionary:
	var spot := find_free_spot(house_id, furniture_id)
	if spot.is_empty():
		var err := placement_error(house_id, furniture_id, 0, 0, 0)
		return {"ok": false,
			"msg": err if err != "" else "No free floor space for that."}
	return place_furniture(house_id, furniture_id,
		int(spot.x), int(spot.y), int(spot.rot))


func remove_piece(house_id: String, uid: int) -> Dictionary:
	var pieces := placed_pieces(house_id)
	for i in pieces.size():
		if int(pieces[i].uid) == uid:
			var fid := str(pieces[i].furniture_id)
			pieces.remove_at(i)
			furniture_owned[fid] = unplaced_count(fid) + 1
			return {"ok": true,
				"msg": "Packed away the %s." % furniture_def(fid).name}
	return {"ok": false, "msg": "That piece is not placed there."}


func move_piece(house_id: String, uid: int,
		x: int, y: int, rot: int) -> Dictionary:
	for piece in placed_pieces(house_id):
		if int(piece.uid) == uid:
			var err := placement_error(house_id,
				str(piece.furniture_id), x, y, rot, uid)
			if err != "":
				return {"ok": false, "msg": err}
			piece.x = x
			piece.y = y
			piece.rot = rot % 4
			return {"ok": true, "msg": "Moved the %s."
				% furniture_def(str(piece.furniture_id)).name}
	return {"ok": false, "msg": "That piece is not placed there."}


func comfort_score(house_id: String) -> int:
	var house := house_def(house_id)
	if house.is_empty():
		return 0
	var score := int(house.base_comfort)
	for piece in placed_pieces(house_id):
		score += int(furniture_def(str(piece.furniture_id)).get("comfort", 0))
	return score


func has_bed(house_id: String) -> bool:
	for piece in placed_pieces(house_id):
		if str(furniture_def(str(piece.furniture_id)).get("kind", "")) == "sleep":
			return true
	return false


# ---- Storage -----------------------------------------------------------

func storage_capacity(house_id: String) -> int:
	var house := house_def(house_id)
	if house.is_empty():
		return 0
	var cap := int(house.storage)
	for piece in placed_pieces(house_id):
		if str(piece.furniture_id) == "storage_chest":
			cap += CHEST_STORAGE_BONUS
	return cap


func storage_used(house_id: String) -> int:
	var total := 0
	var box: Dictionary = storage.get(house_id, {})
	for item_id in box:
		total += int(box[item_id])
	return total


func stored_count(house_id: String, item_id: String) -> int:
	return int(storage.get(house_id, {}).get(item_id, 0))


## Move items from the player's inventory dict into home storage.
## Mutates `inventory` in place (economy convention).
func deposit_item(house_id: String, inventory: Dictionary,
		item_id: String, qty: int = 1) -> Dictionary:
	if not has_home(house_id):
		return {"ok": false, "msg": "You do not live there."}
	qty = mini(qty, int(inventory.get(item_id, 0)))
	if qty <= 0:
		return {"ok": false, "msg": "You are not carrying any of those."}
	var room := storage_capacity(house_id) - storage_used(house_id)
	if room <= 0:
		return {"ok": false, "msg": "Home storage is full (%d/%d)."
			% [storage_used(house_id), storage_capacity(house_id)]}
	qty = mini(qty, room)
	inventory[item_id] = int(inventory[item_id]) - qty
	if int(inventory[item_id]) <= 0:
		inventory.erase(item_id)
	if not storage.has(house_id):
		storage[house_id] = {}
	storage[house_id][item_id] = stored_count(house_id, item_id) + qty
	return {"ok": true, "qty": qty,
		"msg": "Stored %d item(s) at home (%d/%d)."
			% [qty, storage_used(house_id), storage_capacity(house_id)]}


func withdraw_item(house_id: String, inventory: Dictionary,
		item_id: String, qty: int = 1) -> Dictionary:
	if not has_home(house_id):
		return {"ok": false, "msg": "You do not live there."}
	qty = mini(qty, stored_count(house_id, item_id))
	if qty <= 0:
		return {"ok": false, "msg": "None of those in home storage."}
	storage[house_id][item_id] = stored_count(house_id, item_id) - qty
	if int(storage[house_id][item_id]) <= 0:
		storage[house_id].erase(item_id)
	inventory[item_id] = int(inventory.get(item_id, 0)) + qty
	return {"ok": true, "qty": qty,
		"msg": "Took %d item(s) from home storage." % qty}


# ---- Rest --------------------------------------------------------------

## Rest at home. Returns the bonus for main.gd to apply:
## {ok, hp_frac, mp_frac, stamina_frac, xp_mult, duration_sec, comfort, msg}
## Comfort tiers: <6 doze (no bed / bare), 6-14 cosy, 15-24 homely,
## 25+ luxurious. XP bonus is capped at +25% so housing never out-scales
## actually playing; duration is real seconds of rested XP.
func rest(house_id: String) -> Dictionary:
	if not has_home(house_id):
		return {"ok": false, "msg": "You do not live there."}
	var comfort := comfort_score(house_id)
	var bed := has_bed(house_id)
	if not bed:
		return {"ok": true, "hp_frac": 0.5, "mp_frac": 0.5,
			"stamina_frac": 0.6, "xp_mult": 1.0, "duration_sec": 0,
			"comfort": comfort, "tier": "doze",
			"msg": "You doze on the floor of %s. A bed would help."
				% house_def(house_id).name}
	var xp_bonus := clampf(0.04 + float(comfort) * 0.008, 0.05, 0.25)
	var tier := "cosy"
	if comfort >= 25:
		tier = "luxurious"
	elif comfort >= 15:
		tier = "homely"
	elif comfort < 6:
		tier = "sparse"
	return {"ok": true, "hp_frac": 1.0, "mp_frac": 1.0,
		"stamina_frac": 1.0, "xp_mult": 1.0 + xp_bonus,
		"duration_sec": 900 + comfort * 60, "comfort": comfort,
		"tier": tier,
		"msg": "Well rested (%s, comfort %d): full HP/MP/stamina, "
			% [tier, comfort]
			+ "+%d%% XP for %d minutes."
			% [int(round(xp_bonus * 100.0)), (900 + comfort * 60) / 60]}


# ---- Save / load -------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"owned": owned.duplicate(),
		"rented": rented.duplicate(),
		"active_house": active_house,
		"placed": placed.duplicate(true),
		"furniture_owned": furniture_owned.duplicate(),
		"storage": storage.duplicate(true),
		"next_uid": next_uid,
	}


## Tolerant load: unknown houses/furniture dropped, counts clamped,
## overlapping or out-of-bounds pieces returned to unplaced stock
## (never deleted), duplicate uids renumbered.
func from_dict(data: Dictionary) -> Dictionary:
	owned = []
	rented = {}
	placed = {}
	furniture_owned = {}
	storage = {}
	active_house = ""
	next_uid = maxi(1, int(data.get("next_uid", 1)))
	var dropped := 0
	for house_id in data.get("owned", []):
		if HOUSES.has(str(house_id)) and str(house_id) not in owned:
			owned.append(str(house_id))
		else:
			dropped += 1
	var raw_rented: Dictionary = data.get("rented", {}) \
		if data.get("rented", {}) is Dictionary else {}
	for house_id in raw_rented:
		var days := clampi(int(raw_rented[house_id]), 0, MAX_RENT_DAYS)
		if HOUSES.has(str(house_id)) and days > 0 \
				and str(house_id) not in owned:
			rented[str(house_id)] = days
	var raw_owned: Dictionary = data.get("furniture_owned", {}) \
		if data.get("furniture_owned", {}) is Dictionary else {}
	for fid in raw_owned:
		if FURNITURE.has(str(fid)) and int(raw_owned[fid]) > 0:
			furniture_owned[str(fid)] = int(raw_owned[fid])
	var raw_storage: Dictionary = data.get("storage", {}) \
		if data.get("storage", {}) is Dictionary else {}
	for house_id in raw_storage:
		if not HOUSES.has(str(house_id)) \
				or not (raw_storage[house_id] is Dictionary):
			continue
		var box: Dictionary = {}
		for item_id in raw_storage[house_id]:
			var n := int(raw_storage[house_id][item_id])
			if n > 0:
				box[str(item_id)] = n
		if not box.is_empty():
			storage[str(house_id)] = box
	var raw_placed: Dictionary = data.get("placed", {}) \
		if data.get("placed", {}) is Dictionary else {}
	var seen_uids: Dictionary = {}
	for house_id in raw_placed:
		if not HOUSES.has(str(house_id)) \
				or not (raw_placed[house_id] is Array):
			continue
		for raw in raw_placed[house_id]:
			if not (raw is Dictionary):
				dropped += 1
				continue
			var fid := str(raw.get("furniture_id", ""))
			if not FURNITURE.has(fid):
				dropped += 1
				continue
			var uid := int(raw.get("uid", 0))
			if uid <= 0 or seen_uids.has(uid):
				uid = next_uid
			seen_uids[uid] = true
			next_uid = maxi(next_uid, uid + 1)
			var piece := {"uid": uid, "furniture_id": fid,
				"x": int(raw.get("x", 0)), "y": int(raw.get("y", 0)),
				"rot": int(raw.get("rot", 0)) % 4}
			# Validate against pieces already accepted for this house.
			var err := ""
			if has_home(str(house_id)):
				err = placement_error(str(house_id), fid,
					piece.x, piece.y, piece.rot)
			if err != "":
				furniture_owned[fid] = unplaced_count(fid) + 1
				dropped += 1
				continue
			if not placed.has(str(house_id)):
				placed[str(house_id)] = []
			placed[str(house_id)].append(piece)
	var want_active := str(data.get("active_house", ""))
	if has_home(want_active):
		active_house = want_active
	elif not homes().is_empty():
		active_house = str(homes()[0])
	return {"ok": true, "dropped": dropped,
		"msg": "Housing loaded (%d home(s))." % homes().size()}


# ---- Panel -------------------------------------------------------------
## make_panel(ctx, callbacks) -> Control (full-rect overlay, ALWAYS so it
## works while the tree is paused, Esc -> callbacks.close).
## ctx: {gold:int, level:int, inventory:Dictionary, feedback:String}
## callbacks (all optional Callables):
##   close() · buy_house(id) · rent_house(id) · sell_house(id)
##   set_home(id) · rest(id) · buy_furniture(id) · place_furniture(id)
##   remove_last(id) · deposit(item_id) · withdraw(item_id)
## The panel is a snapshot: main rebuilds it after every action so gold,
## lease days, comfort and counts are always live.

class HousingPanel:
	extends Control
	var close_cb: Callable

	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _unhandled_key_input(event: InputEvent) -> void:
		if visible and event is InputEventKey and event.pressed \
				and event.keycode == KEY_ESCAPE and close_cb.is_valid():
			get_viewport().set_input_as_handled()
			close_cb.call()


func _cb(callbacks: Dictionary, id: String) -> Callable:
	var cb: Variant = callbacks.get(id, null)
	return cb if cb is Callable else Callable()


func _small_button(text: String, cb: Callable, arg: String = "",
		enabled: bool = true) -> Button:
	var b := UiKitRef.button(text, Vector2(86, 34), false, 14)
	b.disabled = not enabled or not cb.is_valid()
	if cb.is_valid():
		if arg == "":
			b.pressed.connect(cb)
		else:
			b.pressed.connect(cb.bind(arg))
	return b


func make_panel(ctx: Dictionary, callbacks: Dictionary) -> Control:
	var gold := int(ctx.get("gold", 0))
	var level := int(ctx.get("level", 1))
	var inventory: Dictionary = ctx.get("inventory", {})
	var root := HousingPanel.new()
	root.close_cb = _cb(callbacks, "close")
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.74)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := UiKitRef.make_ancient_panel("leather")
	panel.custom_minimum_size = Vector2(1060, 648)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	margin.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	var title := UiKitRef.title_label("Housing", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiKitRef.label("◉ %d gold · Lv%d" % [gold, level],
		16, UiKitRef.GOLD_BRIGHT, {"bold": true}))
	head.add_child(_small_button("Close [Esc]", _cb(callbacks, "close")))
	var feedback := str(ctx.get("feedback", ""))
	v.add_child(UiKitRef.label(
		feedback if feedback != "" else
		"Buy or rent a home, furnish it, stash your loot, sleep well. [Shift+H]",
		14, UiKitRef.TEXT_DIM, {"serif": true, "italic": true}))
	v.add_child(UiKitRef.gold_rule())
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cols)
	# Left: listings.
	var left_scroll := ScrollContainer.new()
	left_scroll.custom_minimum_size = Vector2(570, 0)
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(left_scroll)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	left_scroll.add_child(left)
	for row in listings(gold, level):
		left.add_child(_house_row(row, callbacks))
	# Right: current home + furniture + storage.
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(420, 0)
	right.add_theme_constant_override("separation", 8)
	cols.add_child(right)
	right.add_child(_home_detail(ctx, callbacks))
	right.add_child(UiKitRef.label("Furniture — buy, then place in your home",
		15, UiKitRef.GOLD_BRIGHT, {"bold": true}))
	var furn_scroll := ScrollContainer.new()
	furn_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	furn_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(furn_scroll)
	var furn := VBoxContainer.new()
	furn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	furn.add_theme_constant_override("separation", 4)
	furn_scroll.add_child(furn)
	for fid in FURNITURE:
		furn.add_child(_furniture_row(str(fid), gold, callbacks))
	right.add_child(_storage_block(inventory, callbacks))
	return root


func _house_row(row: Dictionary, callbacks: Dictionary) -> Control:
	var card := UiKitRef.make_ancient_panel("wood")
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	card.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	margin.add_child(v)
	var status := ""
	if bool(row.owned):
		status = " · OWNED"
	elif bool(row.rented):
		status = " · RENTED (%d day(s) left)" % int(row.days_left)
	if bool(row.active):
		status += " · HOME"
	v.add_child(UiKitRef.label("%s — %s%s"
		% [row.name, row.village, status], 16, UiKitRef.TEXT, {"bold": true}))
	v.add_child(UiKitRef.label(str(row.desc), 13, UiKitRef.TEXT_DIM,
		{"serif": true, "wrap": true}))
	v.add_child(UiKitRef.label(
		"Buy %d◉ · Rent %d◉/day · Lv%d+ · Storage %d · Furniture %d · Comfort %d"
		% [int(row.buy), int(row.rent_per_day), int(row.min_level),
			int(row.storage), int(row.furniture_slots), int(row.comfort)],
		13, UiKitRef.GOLD))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	v.add_child(buttons)
	var hid := str(row.house_id)
	if not bool(row.owned):
		buttons.add_child(_small_button("Buy %d◉" % int(row.buy),
			_cb(callbacks, "buy_house"), hid, bool(row.can_buy)))
		buttons.add_child(_small_button("Rent 7d",
			_cb(callbacks, "rent_house"), hid, bool(row.can_rent)))
	if bool(row.owned) or bool(row.rented):
		if not bool(row.active):
			buttons.add_child(_small_button("Set Home",
				_cb(callbacks, "set_home"), hid))
		buttons.add_child(_small_button("Rest",
			_cb(callbacks, "rest"), hid))
		if bool(row.owned):
			buttons.add_child(_small_button("Sell",
				_cb(callbacks, "sell_house"), hid))
	return card


func _home_detail(_ctx: Dictionary, callbacks: Dictionary) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	if active_house == "" or not has_home(active_house):
		v.add_child(UiKitRef.label("No home yet", 17,
			UiKitRef.GOLD_BRIGHT, {"bold": true}))
		v.add_child(UiKitRef.label(
			"Rent the Emberfall Cottage to start: cheaper than the inn "
			+ "if you sleep most nights, and the storage alone pays for it.",
			13, UiKitRef.TEXT_DIM, {"serif": true, "wrap": true}))
		return v
	var d := house_def(active_house)
	var pieces := placed_pieces(active_house)
	v.add_child(UiKitRef.label("Home: %s" % d.name, 17,
		UiKitRef.GOLD_BRIGHT, {"bold": true}))
	v.add_child(UiKitRef.label(
		"Comfort %d · Furniture %d/%d · Storage %d/%d · Bed: %s"
		% [comfort_score(active_house), pieces.size(),
			int(d.furniture_slots), storage_used(active_house),
			storage_capacity(active_house),
			"yes" if has_bed(active_house) else "no — rest is a doze"],
		13, UiKitRef.TEXT))
	if not pieces.is_empty():
		var names: Array = []
		for piece in pieces:
			names.append(str(furniture_def(
				str(piece.furniture_id)).name))
		v.add_child(UiKitRef.label("Placed: " + ", ".join(names),
			12, UiKitRef.TEXT_DIM, {"wrap": true}))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	v.add_child(buttons)
	buttons.add_child(_small_button("Rest Here",
		_cb(callbacks, "rest"), active_house))
	buttons.add_child(_small_button("Remove Last",
		_cb(callbacks, "remove_last"), active_house,
		not pieces.is_empty()))
	return v


func _furniture_row(fid: String, gold: int,
		callbacks: Dictionary) -> Control:
	var d: Dictionary = FURNITURE[fid]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var label := UiKitRef.label("%s · %d◉ · comfort +%d%s"
		% [d.name, int(d.price), int(d.comfort),
			" · unplaced x%d" % unplaced_count(fid)
				if unplaced_count(fid) > 0 else ""],
		13, UiKitRef.TEXT)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	h.add_child(label)
	h.add_child(_small_button("Buy", _cb(callbacks, "buy_furniture"),
		fid, gold >= int(d.price)))
	h.add_child(_small_button("Place", _cb(callbacks, "place_furniture"),
		fid, unplaced_count(fid) > 0 and active_house != ""))
	return h


func _storage_block(inventory: Dictionary,
		callbacks: Dictionary) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.add_child(UiKitRef.label("Home storage", 15,
		UiKitRef.GOLD_BRIGHT, {"bold": true}))
	if active_house == "" or not has_home(active_house):
		v.add_child(UiKitRef.label("Get a home to unlock storage.",
			13, UiKitRef.TEXT_DIM, {"serif": true}))
		return v
	var shown := 0
	var item_ids: Dictionary = {}
	for item_id in inventory:
		item_ids[str(item_id)] = true
	for item_id in storage.get(active_house, {}):
		item_ids[str(item_id)] = true
	for item_id in item_ids:
		if shown >= 4:
			break
		shown += 1
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var label := UiKitRef.label("%s · carried %d · stored %d"
			% [str(item_id).replace("_", " "),
				int(inventory.get(item_id, 0)),
				stored_count(active_house, str(item_id))],
			13, UiKitRef.TEXT)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.clip_text = true
		h.add_child(label)
		h.add_child(_small_button("Store", _cb(callbacks, "deposit"),
			str(item_id), int(inventory.get(item_id, 0)) > 0))
		h.add_child(_small_button("Take", _cb(callbacks, "withdraw"),
			str(item_id), stored_count(active_house, str(item_id)) > 0))
		v.add_child(h)
	if shown == 0:
		v.add_child(UiKitRef.label("Nothing carried or stored yet.",
			13, UiKitRef.TEXT_DIM, {"serif": true}))
	return v
