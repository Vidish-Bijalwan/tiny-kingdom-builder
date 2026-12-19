class_name BBAchievements
extends RefCounted
## Bladebound achievements + collectibles (Lane 3, items 109/110/115).
##
## No scene dependency. The coordinator maintains a stats Dictionary and
## calls check(stats) whenever stats change (kill, quest turn-in, level up,
## gold change...); newly unlocked achievements come back for toasts.
##
## Stats keys the coordinator should maintain (all numeric, missing = 0):
##   kills, villain_kills, boss_kills, goblin_kills, animal_kills, deaths,
##   level, gold_earned, gold_spent, quests_done, main_quests_done,
##   bounties_done, villages_visited, floors_reached, animals_petted,
##   potions_brewed, potions_drunk, items_bought, items_sold, gathers,
##   meals_cooked, upgrades_bought, inn_nights, lore_stones, vistas,
##   horse_rides, distance_m, playtime_sec, crits, blocks, casts
##
## Collectibles: lore stones + vista points placed at real landmarks /
## villages from main.gd. check_proximity(player_pos) collects in radius;
## coordinator spawns a marker visual per unfound entry and grants xp.

signal achievement_unlocked(achievement_id: String, toast: String)
signal collectible_found(collectible_id: String, xp: int)

## tier: bronze|silver|gold|legendary. reward_gold granted by coordinator.
const ACHIEVEMENTS: Array = [
	{"id": "first_blood", "name": "First Blood", "tier": "bronze",
		"desc": "Defeat your first enemy.", "stat": "kills", "threshold": 1,
		"icon": "⚔", "reward_gold": 10},
	{"id": "bone_collector", "name": "Bone Collector", "tier": "bronze",
		"desc": "Defeat 50 enemies.", "stat": "kills", "threshold": 50,
		"icon": "☠", "reward_gold": 50},
	{"id": "castle_scourge", "name": "Scourge of the Castle", "tier": "silver",
		"desc": "Defeat 250 enemies.", "stat": "kills", "threshold": 250,
		"icon": "☠", "reward_gold": 150},
	{"id": "thousand_blades", "name": "A Thousand Blades", "tier": "gold",
		"desc": "Defeat 1000 enemies.", "stat": "kills", "threshold": 1000,
		"icon": "⚔", "reward_gold": 500},
	{"id": "villain_down", "name": "Villain Down", "tier": "bronze",
		"desc": "Defeat your first named villain.", "stat": "villain_kills",
		"threshold": 1, "icon": "♞", "reward_gold": 60},
	{"id": "villain_hunter", "name": "Villain Hunter", "tier": "silver",
		"desc": "Defeat 5 named villains.", "stat": "villain_kills",
		"threshold": 5, "icon": "♞", "reward_gold": 200},
	{"id": "all_villains", "name": "The Villages Sing", "tier": "gold",
		"desc": "Defeat 12 named villains.", "stat": "villain_kills",
		"threshold": 12, "icon": "♛", "reward_gold": 600},
	{"id": "gate_opener", "name": "Gate Opener", "tier": "silver",
		"desc": "Defeat a Floor Boss.", "stat": "boss_kills", "threshold": 1,
		"icon": "⛩", "reward_gold": 150},
	{"id": "floor_climber", "name": "Floor Climber", "tier": "gold",
		"desc": "Reach Floor 3.", "stat": "floors_reached", "threshold": 3,
		"icon": "▲", "reward_gold": 300},
	{"id": "sky_ascendant", "name": "Sky Ascendant", "tier": "legendary",
		"desc": "Reach Floor 5.", "stat": "floors_reached", "threshold": 5,
		"icon": "★", "reward_gold": 800},
	{"id": "level_5", "name": "Seasoned Climber", "tier": "bronze",
		"desc": "Reach level 5.", "stat": "level", "threshold": 5,
		"icon": "✦", "reward_gold": 40},
	{"id": "level_10", "name": "Veteran of the Floors", "tier": "silver",
		"desc": "Reach level 10.", "stat": "level", "threshold": 10,
		"icon": "✦", "reward_gold": 150},
	{"id": "level_20", "name": "Living Legend", "tier": "gold",
		"desc": "Reach level 20.", "stat": "level", "threshold": 20,
		"icon": "★", "reward_gold": 500},
	{"id": "rich_climber", "name": "Rich Climber", "tier": "bronze",
		"desc": "Earn 1000 gold in total.", "stat": "gold_earned",
		"threshold": 1000, "icon": "◉", "reward_gold": 50},
	{"id": "golden_hoard", "name": "Golden Hoard", "tier": "silver",
		"desc": "Earn 10000 gold in total.", "stat": "gold_earned",
		"threshold": 10000, "icon": "◉", "reward_gold": 300},
	{"id": "big_spender", "name": "Big Spender", "tier": "bronze",
		"desc": "Spend 2000 gold in shops and services.", "stat": "gold_spent",
		"threshold": 2000, "icon": "◈", "reward_gold": 60},
	{"id": "quester", "name": "Quester", "tier": "bronze",
		"desc": "Complete 5 quests.", "stat": "quests_done", "threshold": 5,
		"icon": "◇", "reward_gold": 50},
	{"id": "hero_of_villages", "name": "Hero of the Villages", "tier": "silver",
		"desc": "Complete 15 quests.", "stat": "quests_done", "threshold": 15,
		"icon": "◆", "reward_gold": 200},
	{"id": "main_story", "name": "The Queen's Footprints", "tier": "gold",
		"desc": "Complete the Floor 1 main quest chain.",
		"stat": "main_quests_done", "threshold": 10, "icon": "♛",
		"reward_gold": 500},
	{"id": "bounty_hunter", "name": "Bounty Hunter", "tier": "bronze",
		"desc": "Claim 3 bounties.", "stat": "bounties_done", "threshold": 3,
		"icon": "◎", "reward_gold": 80},
	{"id": "bounty_legend", "name": "Name on Every Board", "tier": "silver",
		"desc": "Claim 12 bounties.", "stat": "bounties_done", "threshold": 12,
		"icon": "◎", "reward_gold": 300},
	{"id": "explorer", "name": "Explorer", "tier": "bronze",
		"desc": "Discover all 5 settlements of Floor 1.",
		"stat": "villages_visited", "threshold": 5, "icon": "✧",
		"reward_gold": 80},
	{"id": "animal_friend", "name": "Animal Friend", "tier": "bronze",
		"desc": "Pet 10 animals.", "stat": "animals_petted", "threshold": 10,
		"icon": "♥", "reward_gold": 30},
	{"id": "hunter", "name": "Hunter", "tier": "bronze",
		"desc": "Hunt 25 animals.", "stat": "animal_kills", "threshold": 25,
		"icon": "➶", "reward_gold": 60},
	{"id": "alchemist", "name": "Alchemist", "tier": "bronze",
		"desc": "Brew 10 potions.", "stat": "potions_brewed", "threshold": 10,
		"icon": "⚗", "reward_gold": 50},
	{"id": "gatherer", "name": "Gatherer", "tier": "bronze",
		"desc": "Gather from 30 nodes.", "stat": "gathers", "threshold": 30,
		"icon": "❀", "reward_gold": 50},
	{"id": "camp_cook", "name": "Camp Cook", "tier": "bronze",
		"desc": "Cook 10 meals.", "stat": "meals_cooked", "threshold": 10,
		"icon": "♨", "reward_gold": 50},
	{"id": "well_rested", "name": "Well Rested", "tier": "bronze",
		"desc": "Sleep at an inn 5 times.", "stat": "inn_nights",
		"threshold": 5, "icon": "☾", "reward_gold": 40},
	{"id": "queens_steel", "name": "Queen's Steel", "tier": "gold",
		"desc": "Upgrade gear 5 times at the blacksmith.",
		"stat": "upgrades_bought", "threshold": 5, "icon": "⚒",
		"reward_gold": 250},
	{"id": "lorekeeper", "name": "Lorekeeper", "tier": "silver",
		"desc": "Find 8 lore stones.", "stat": "lore_stones", "threshold": 8,
		"icon": "▣", "reward_gold": 150},
	{"id": "all_lore", "name": "Voice of the Castle", "tier": "gold",
		"desc": "Find every lore stone.", "stat": "lore_stones",
		"threshold": 12, "icon": "▣", "reward_gold": 400},
	{"id": "vista_seeker", "name": "Vista Seeker", "tier": "silver",
		"desc": "Stand at 5 vista points.", "stat": "vistas", "threshold": 5,
		"icon": "◎", "reward_gold": 150},
	{"id": "all_vistas", "name": "Eyes of the Sky Kingdom", "tier": "gold",
		"desc": "Stand at every vista point.", "stat": "vistas",
		"threshold": 8, "icon": "★", "reward_gold": 400},
	{"id": "rider", "name": "Rider of the Floors", "tier": "bronze",
		"desc": "Mount your horse 10 times.", "stat": "horse_rides",
		"threshold": 10, "icon": "♘", "reward_gold": 40},
	{"id": "wanderer", "name": "Wanderer", "tier": "silver",
		"desc": "Travel 20000 metres.", "stat": "distance_m", "threshold": 20000,
		"icon": "➤", "reward_gold": 150},
	{"id": "spellblade", "name": "Spellblade", "tier": "bronze",
		"desc": "Cast 100 sword skills.", "stat": "casts", "threshold": 100,
		"icon": "✧", "reward_gold": 60},
	{"id": "crit_master", "name": "Crit Master", "tier": "silver",
		"desc": "Land 50 critical hits.", "stat": "crits", "threshold": 50,
		"icon": "✸", "reward_gold": 150},
	{"id": "immovable", "name": "Immovable", "tier": "bronze",
		"desc": "Block 50 attacks.", "stat": "blocks", "threshold": 50,
		"icon": "⛨", "reward_gold": 60},
	{"id": "death_defier", "name": "Death Defier", "tier": "bronze",
		"desc": "Die and climb again. (Respawn once.)", "stat": "deaths",
		"threshold": 1, "icon": "†", "reward_gold": 20},
	{"id": "devoted", "name": "Devoted Climber", "tier": "silver",
		"desc": "Play for 2 hours.", "stat": "playtime_sec", "threshold": 7200,
		"icon": "◐", "reward_gold": 200},
]

## Collectibles at real main.gd landmarks/settlements. kind: lore|vista.
const COLLECTIBLES: Array = [
	{"id": "lore_emberfall_plaza", "kind": "lore", "name": "Stone of First Embers",
		"pos": Vector3(6, 0, 22), "xp": 25,
		"lore": "Here the harmless embers fell the night the first gate opened, settling on the rooftops like fireflies."},
	{"id": "lore_gate", "kind": "lore", "name": "Gatekeeper's Stone",
		"pos": Vector3(5, 0, -62), "xp": 30,
		"lore": "Every gate has a boss, and every boss was once a climber who stopped. Keep climbing."},
	{"id": "lore_wheatmere_mill", "kind": "lore", "name": "Old Mother Grain's Stone",
		"pos": Vector3(189, 0, 148), "xp": 30,
		"lore": "Her sails have never stopped turning. The millers say she grinds a little of the sky into every sack."},
	{"id": "lore_pinehollow_tree", "kind": "lore", "name": "Hollow Pine Stone",
		"pos": Vector3(-260, 0, -188), "xp": 30,
		"lore": "The first woodcutters lived inside this trunk through a whole winter, and left the tree standing in gratitude."},
	{"id": "lore_millbrook_bridge", "kind": "lore", "name": "Bridge Stone of Millbrook",
		"pos": Vector3(330, 0, -268), "xp": 30,
		"lore": "A lava knight tried to burn this bridge. The river itself rose to stop him. It remembers how."},
	{"id": "lore_aurelion_throne", "kind": "lore", "name": "Stone of the Empty Throne",
		"pos": Vector3(-430, 0, 318), "xp": 40,
		"lore": "Queen Aurelia climbed a century ago and left the Gilded Throne empty, facing the sunrise."},
	{"id": "lore_world_tree", "kind": "lore", "name": "World-Tree Stone",
		"pos": Vector3(128, 0, -410), "xp": 40,
		"lore": "The World-Tree's leaves turned to gold the day the castle rose. Climbers leave ribbons; the tree keeps them all."},
	{"id": "lore_temple", "kind": "lore", "name": "Verdant Idol Stone",
		"pos": Vector3(-143, 0, -348), "xp": 40,
		"lore": "Older than Aurelion, built for a forest god whose name the vines have eaten. The idol glows on moonless nights."},
	{"id": "lore_tower", "kind": "lore", "name": "Ruined Tower Stone",
		"pos": Vector3(514, 0, 128), "xp": 40,
		"lore": "The tower watched the eastern wilds until the wilds watched back."},
	{"id": "lore_ruin_swords", "kind": "lore", "name": "Stone of Four Blades",
		"pos": Vector3(626, 0, -284), "xp": 45,
		"lore": "Four giant blades stand planted where four heroes fell holding the gate. No one has dared pull them free."},
	{"id": "lore_goblin_clearing", "kind": "lore", "name": "Clearing Stone",
		"pos": Vector3(-132, 0, -330), "xp": 30,
		"lore": "Goblins carved their own warning here, in pictures. The pictures are not flattering."},
	{"id": "lore_sky_river", "kind": "lore", "name": "Sky-River Stone",
		"pos": Vector3(352, 0, -290), "xp": 35,
		"lore": "The river falls off the island's edge in a silver ribbon, and somehow the brook never empties."},
	{"id": "vista_emberfall_roofs", "kind": "vista", "name": "Emberfall Rooftops",
		"pos": Vector3(0, 0, -8), "xp": 30,
		"lore": "Warm roofs, a plaza of lanterns, and every road on the floor beginning here."},
	{"id": "vista_wheat_sea", "kind": "vista", "name": "The Golden Mere",
		"pos": Vector3(228, 0, 188), "xp": 35,
		"lore": "Not a lake of water — a sea of wheat, rippling when the sky-wind blows."},
	{"id": "vista_pinehollow_canopy", "kind": "vista", "name": "Hollow Pine Canopy",
		"pos": Vector3(-238, 0, -222), "xp": 35,
		"lore": "From here the Hollow Pine looks less like a tree and more like a promise."},
	{"id": "vista_millbrook_falls", "kind": "vista", "name": "Where the River Falls",
		"pos": Vector3(368, 0, -300), "xp": 35,
		"lore": "The sky-river spills over the edge of the world, and the wheel turns on, unimpressed."},
	{"id": "vista_aurelion_sunrise", "kind": "vista", "name": "Aurelion at Sunrise",
		"pos": Vector3(-398, 0, 330), "xp": 45,
		"lore": "The palace faces the sunrise so the whole kingdom wakes in light."},
	{"id": "vista_world_tree", "kind": "vista", "name": "Under Golden Leaves",
		"pos": Vector3(120, 0, -398), "xp": 45,
		"lore": "Gold light through gold leaves. Even the shadows here are warm."},
	{"id": "vista_temple_steps", "kind": "vista", "name": "Temple Steps",
		"pos": Vector3(-150, 0, -338), "xp": 40,
		"lore": "Vines, broken columns, and a silence older than the kingdom."},
	{"id": "vista_ruin_blades", "kind": "vista", "name": "The Ruined City of Swords",
		"pos": Vector3(620, 0, -268), "xp": 45,
		"lore": "Four heroes, four blades, one gate held. The city keeps their watch."},
]

var _unlocked: Dictionary = {}  # achievement_id -> day unlocked (int)
var _found: Dictionary = {}  # collectible_id -> true


static func achievement_def(achievement_id: String) -> Dictionary:
	for def in ACHIEVEMENTS:
		if def.id == achievement_id:
			return def
	return {}


static func collectible_def(collectible_id: String) -> Dictionary:
	for def in COLLECTIBLES:
		if def.id == collectible_id:
			return def
	return {}


func is_unlocked(achievement_id: String) -> bool:
	return _unlocked.has(achievement_id)


## Check stats; returns newly unlocked defs (each with "toast" text added).
## Coordinator grants reward_gold and shows the toast.
func check(stats: Dictionary, day: int = 1) -> Array:
	var newly: Array = []
	for def in ACHIEVEMENTS:
		if _unlocked.has(def.id):
			continue
		if float(stats.get(def.stat, 0)) >= float(def.threshold):
			_unlocked[def.id] = day
			var row: Dictionary = def.duplicate()
			row["toast"] = toast_text(def)
			newly.append(row)
			achievement_unlocked.emit(def.id, row.toast)
	return newly


static func toast_text(def: Dictionary) -> String:
	return "%s Achievement unlocked: %s — %s (+%d gold)" % [def.icon, def.name,
		def.desc, int(def.reward_gold)]


## Rows for an achievements screen: def + unlocked + progress fraction.
func progress_rows(stats: Dictionary) -> Array:
	var rows: Array = []
	for def in ACHIEVEMENTS:
		var value := float(stats.get(def.stat, 0))
		rows.append({"id": def.id, "name": def.name, "desc": def.desc,
			"tier": def.tier, "icon": def.icon,
			"unlocked": _unlocked.has(def.id),
			"value": value, "threshold": float(def.threshold),
			"frac": clampf(value / maxf(1.0, float(def.threshold)), 0.0, 1.0)})
	return rows


func unlocked_count() -> int:
	return _unlocked.size()


func completion_pct() -> float:
	if ACHIEVEMENTS.is_empty():
		return 100.0
	return 100.0 * float(_unlocked.size()) / float(ACHIEVEMENTS.size())


# ---- Collectibles ---------------------------------------------------------

func is_found(collectible_id: String) -> bool:
	return _found.has(collectible_id)


func found_count(kind: String = "") -> int:
	var count := 0
	for def in COLLECTIBLES:
		if (kind == "" or def.kind == kind) and _found.has(def.id):
			count += 1
	return count


func total_count(kind: String = "") -> int:
	var count := 0
	for def in COLLECTIBLES:
		if kind == "" or def.kind == kind:
			count += 1
	return count


func collectible_completion_pct(kind: String = "") -> float:
	var total := total_count(kind)
	if total == 0:
		return 100.0
	return 100.0 * float(found_count(kind)) / float(total)


## Collect one by id (e.g. from an interact). Returns {ok, xp, msg, pct}.
func collect(collectible_id: String) -> Dictionary:
	var def := collectible_def(collectible_id)
	if def.is_empty():
		return {"ok": false, "msg": "Nothing here."}
	if _found.has(collectible_id):
		return {"ok": false, "msg": "%s already discovered." % def.name}
	_found[collectible_id] = true
	collectible_found.emit(collectible_id, int(def.xp))
	return {"ok": true, "xp": int(def.xp), "name": def.name,
		"kind": def.kind, "lore": def.lore,
		"pct": collectible_completion_pct(def.kind),
		"msg": "%s discovered: %s (+%d XP, %d%% of %s)" % [
			"Lore stone" if def.kind == "lore" else "Vista",
			def.name, int(def.xp),
			int(round(collectible_completion_pct(def.kind))),
			"lore stones" if def.kind == "lore" else "vistas"]}


## Proximity collection; call ~1/sec. Returns collect() results for any
## newly found collectibles within radius.
func check_proximity(player_pos: Vector3, radius: float = 3.5) -> Array:
	var found_now: Array = []
	for def in COLLECTIBLES:
		if _found.has(def.id):
			continue
		if player_pos.distance_to(def.pos) <= radius:
			found_now.append(collect(def.id))
	return found_now


## Nearest unfound collectible for map hints: {def..., distance} or {}.
func nearest_unfound(player_pos: Vector3, kind: String = "") -> Dictionary:
	var best: Dictionary = {}
	var best_dist := INF
	for def in COLLECTIBLES:
		if _found.has(def.id) or (kind != "" and def.kind != kind):
			continue
		var dist := player_pos.distance_to(def.pos)
		if dist < best_dist:
			best_dist = dist
			best = def.duplicate()
			best["distance"] = dist
	return best


## Stats dict entries this module owns, for merging into coordinator stats
## before check(): lore_stones / vistas counts.
func collectible_stats() -> Dictionary:
	return {"lore_stones": found_count("lore"), "vistas": found_count("vista")}


func to_dict() -> Dictionary:
	return {"unlocked": _unlocked.duplicate(), "found": _found.duplicate()}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	var unlocked: Dictionary = data.get("unlocked", {})
	for achievement_id in unlocked:
		if not achievement_def(str(achievement_id)).is_empty():
			_unlocked[str(achievement_id)] = int(unlocked[achievement_id])
	var found: Dictionary = data.get("found", {})
	for collectible_id in found:
		if not collectible_def(str(collectible_id)).is_empty():
			_found[str(collectible_id)] = true
