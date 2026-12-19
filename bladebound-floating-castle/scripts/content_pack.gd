class_name BBContentPack
extends RefCounted
## Bladebound night-round content pack (Lane N2): 12 side quests, 3 original
## mini-boss encounters, the Floor 2 "Amber Wilds" playable-preview zone,
## lore plaques and the bounty-board refresh helper.
##
## Data-first, like quests.gd / floor_themes.gd: nothing here owns game
## state. BBQuests merges SIDE_QUESTS + BOUNTIES into its quest table, so
## every quest below works through the existing APIs (accept / on_kill /
## on_collect / check_visit / turn_in / tracker_lines / log_entries) with
## no new state machine. Mini-boss dicts are villain-shaped, so the
## coordinator spawns them with its existing _spawn_villain(data, pos);
## their ids are what quests.on_kill() receives when they fall.
##
## COORDINATOR HOOK (main.gd, 5 lines — not applied by this lane):
##   const ContentPack = preload("res://scripts/content_pack.gd")
##   ContentPack.spawn_mini_bosses(func(d, p): return _spawn_villain(d, p))
##   colliders.append_array(ContentPack.build_lore_plaques(self).colliders)
##   quests.refresh_bounty_board(calendar.day_of_year())  # on day rollover
##   quests.on_collect(item_id, n)  # harvest/loot; animals: on_kill(species_id)
##
## World anchors copied from the live game (never invented): villages and
## tower from quests.gd, caves from terrain.gd CAVES, waterfall / hot
## spring from water_fx.gd, Floor 2 centre = FLOOR_OFFSET (700) on +X with
## spawn/boss/tower offsets from main._build_floor_zone / _enter_floor.

const POS_EMBERFALL := Vector3(0, 0, 16)
const POS_WHEATMERE := Vector3(195, 0, 155)
const POS_PINEHOLLOW := Vector3(-265, 0, -195)
const POS_MILLBROOK := Vector3(335, 0, -275)
const POS_AURELION := Vector3(-430, 0, 330)
const POS_TOWER := Vector3(520, 0, 120)  # Ruined Round Tower
const POS_CAVE_EMBERFALL := Vector3(152, 0, -118)
const POS_CAVE_AURELION_ROAD := Vector3(-148, 0, 178)
const POS_CAVE_EASTWILDS := Vector3(468, 0, 34)
const POS_WATERFALL := Vector3(424, 0, -314)  # Millbrook falls plunge pool
const POS_HOT_SPRING := Vector3(72, 0, 352)  # Mirror Lake sand terrace
const FLOOR2_CENTRE := Vector3(700, 0, 0)
const FLOOR2_RADIUS := 62.0  # guard-rail ring radius in _build_floor_zone

## ------------------------------------------------------------------ quests
## Same schema as BBQuests.QUESTS_CORE. Categories: villages x4, caves x3,
## waterfall, hot spring, harvest festival, tower, Floor 2 preview.
## Kill targets are ids main.gd already feeds on_kill (skeleton, villain
## ids) plus canyon_hyena (Floor 2 fauna, see fauna_spawn_plan) — animal
## deaths need the on_kill(species_id) hook line above, as do collect
## objectives (on_collect on harvest/loot), exactly like existing quests.
const SIDE_QUESTS: Array = [
	{"id": "sq2_emberfall_ledger_road", "kind": "side", "village": "emberfall",
		"category": "village",
		"title": "The Ledger Road", "giver": "Elder Maren of Emberfall",
		"giver_pos": POS_EMBERFALL + Vector3(2, 0, 2), "prereq": "mq01_first_embers",
		"story": "Every name in Maren's ledger walked the east road first. She wants it walked again — and cleared — before the next climber trusts it.",
		"objectives": [
			{"type": "visit", "target": "emberfall_cave_mouth", "count": 1, "radius": 26.0,
				"label": "Walk the ledger road to the Emberfall Cave mouth", "pos": POS_CAVE_EMBERFALL},
			{"type": "kill", "target": "skeleton", "count": 4,
				"label": "Clear skeletons from the cave mouth", "pos": POS_CAVE_EMBERFALL}],
		"rewards": {"gold": 95, "xp": 140, "items": {"hp_potion": 1},
			"reputation": {"emberfall": 15}},
		"dialogue": {"offer": ["East, to the cave mouth. Four of the old garrison still drill there. Retire them."],
			"progress": ["The road remembers every climber. Make it remember you kindly."],
			"complete": ["Road clear, ledger open. Your line in it just got longer."]}},
	{"id": "sq2_wheatmere_first_sheaves", "kind": "side", "village": "wheatmere",
		"category": "village_harvest",
		"title": "First Sheaves of the Season", "giver": "Miller Odda of Wheatmere",
		"giver_pos": POS_WHEATMERE + Vector3(3, 0, -2), "prereq": "mq03_wheat_reaper",
		"story": "The first sheaves of a harvest are never milled — they are bound, blessed and hung over the mill door. Odda needs eight good ones, hand-picked.",
		"objectives": [
			{"type": "collect", "target": "wheat_sheaf", "count": 8,
				"label": "Hand-pick wheat sheaves in the golden fields", "pos": POS_WHEATMERE + Vector3(-14, 0, 10)}],
		"rewards": {"gold": 100, "xp": 150, "items": {"pie_wheat": 1},
			"reputation": {"wheatmere": 20}},
		"dialogue": {"offer": ["Eight sheaves, the tallest you can find. Old Mother Grain judges, so pick like it matters."],
			"progress": ["Tall ones, climber. She can tell."],
			"complete": ["Hung over the door. Whatever this season brings, it starts blessed. Take a pie."]}},
	{"id": "sq2_pinehollow_mooncaps", "kind": "side", "village": "pinehollow",
		"category": "village_harvest",
		"title": "Mooncaps Under the Hollow Pine", "giver": "Woodcutter Sella of Pinehollow",
		"giver_pos": POS_PINEHOLLOW + Vector3(-3, 0, 4), "prereq": "mq04_hollow_pine",
		"story": "Mooncap mushrooms glow where the Hollow Pine's roots drink moonlight. Pinehollow's alchemist pays in elixirs; Sella pays in respect.",
		"objectives": [
			{"type": "collect", "target": "mooncap_mushroom", "count": 4,
				"label": "Gather glowing mooncaps in the pine shade", "pos": POS_PINEHOLLOW + Vector3(18, 0, -10)}],
		"rewards": {"gold": 90, "xp": 135, "items": {"elixir_swift": 1},
			"reputation": {"pinehollow": 15}},
		"dialogue": {"offer": ["Four mooncaps. They glow faintly — follow the light, not your nose."],
			"progress": ["Dusk is best. They are shy at noon."],
			"complete": ["Still glowing. The tree let you take them, then. That means something here."]}},
	{"id": "sq2_millbrook_wheel_fish", "kind": "side", "village": "millbrook",
		"category": "village",
		"title": "Fish for the Wheel-Keepers", "giver": "Millwright Bram of Millbrook",
		"giver_pos": POS_MILLBROOK + Vector3(4, 0, 3), "prereq": "mq06_wheel_that_never_sleeps",
		"story": "The wheel-keepers work dawn to dark and eat whatever the river gives. Bram wants four riverfish for the smoke rack before the shift changes.",
		"objectives": [
			{"type": "collect", "target": "riverfish", "count": 4,
				"label": "Catch riverfish from the sky-river", "pos": POS_MILLBROOK + Vector3(16, 0, -20)}],
		"rewards": {"gold": 85, "xp": 125, "items": {"cheese_wheel": 1},
			"reputation": {"millbrook": 15}},
		"dialogue": {"offer": ["Four fish, climber. The wheel does not stop for supper, so supper comes to the wheel."],
			"progress": ["Riverbank, east side. They bite where the water slows."],
			"complete": ["On the smoke rack already. The keepers will sing your name off-key tonight."]}},
	{"id": "sq2_cave_emberfall_deep", "kind": "side", "village": "emberfall",
		"category": "cave",
		"title": "What the Emberfall Cave Keeps", "giver": "Elder Maren of Emberfall",
		"giver_pos": POS_EMBERFALL + Vector3(2, 0, 2), "prereq": "mq01_first_embers",
		"story": "The cave east of town was the old garrison's storehouse. Something in the dark still guards stores nobody has claimed in a century.",
		"objectives": [
			{"type": "visit", "target": "emberfall_cave", "count": 1, "radius": 18.0,
				"label": "Enter the Emberfall Cave", "pos": POS_CAVE_EMBERFALL},
			{"type": "kill", "target": "skeleton", "count": 6,
				"label": "Put the cave's skeleton guards to rest", "pos": POS_CAVE_EMBERFALL}],
		"rewards": {"gold": 140, "xp": 200, "items": {"gem_sky": 1},
			"reputation": {"emberfall": 20}},
		"dialogue": {"offer": ["Six guards, a hundred years dead, still on duty. Relieve them, and whatever they kept is yours."],
			"progress": ["Lantern lit, sword loose. Caves reward both."],
			"complete": ["A sky gem. The garrison's pay-chest, most likely. It is yours by right of relief."]}},
	{"id": "sq2_cave_aurelion_road", "kind": "side", "village": "emberfall",
		"category": "cave",
		"title": "The Road Cave Toll", "giver": "Elder Maren of Emberfall",
		"giver_pos": POS_EMBERFALL + Vector3(2, 0, 2), "prereq": "mq02_road_of_wheat",
		"story": "Travellers on the Aurelion road report a second toll now — not coin, but everything they carry, demanded from a cave mouth by things with too many teeth.",
		"objectives": [
			{"type": "visit", "target": "aurelion_road_cave", "count": 1, "radius": 18.0,
				"label": "Find the Aurelion Road Cave", "pos": POS_CAVE_AURELION_ROAD},
			{"type": "kill", "target": "skeleton", "count": 5,
				"label": "Break the cave toll-keepers", "pos": POS_CAVE_AURELION_ROAD}],
		"rewards": {"gold": 150, "xp": 215, "items": {"mp_potion": 2},
			"reputation": {"emberfall": 15, "aurelion": 10}},
		"dialogue": {"offer": ["North-west road, cave in the hillside. Whatever is collecting that toll, stop the collection."],
			"progress": ["Caravans are waiting on you, climber. So is their cargo."],
			"complete": ["The road is a road again, not a robbery. Aurelion will hear of it."]}},
	{"id": "sq2_cave_eastwilds_delver", "kind": "side", "village": "millbrook",
		"category": "cave",
		"title": "Karg the Deep Delver", "giver": "Millwright Bram of Millbrook",
		"giver_pos": POS_MILLBROOK + Vector3(4, 0, 3), "prereq": "mq06_wheel_that_never_sleeps",
		"story": "Eastwilds Cave sang with skyiron until Karg moved in — a delver who dug too deep, struck something that sang back, and never came up the same.",
		"objectives": [
			{"type": "visit", "target": "eastwilds_cave", "count": 1, "radius": 18.0,
				"label": "Reach the Eastwilds Cave", "pos": POS_CAVE_EASTWILDS},
			{"type": "kill", "target": "karg_deep_delver", "count": 1,
				"label": "Defeat Karg, the Deep Delver", "pos": POS_CAVE_EASTWILDS + Vector3(6, 0, 4)}],
		"rewards": {"gold": 260, "xp": 340, "items": {"skyiron_ore": 3, "elixir_stone": 1},
			"reputation": {"millbrook": 25}},
		"dialogue": {"offer": ["Karg was a good delver once. Whatever sings down there, do not hum along."],
			"progress": ["East wilds, cave mouth in the hill. Listen for the singing. Then stop it."],
			"complete": ["Quiet. First time in a year the cave is just a cave. The skyiron is yours."]}},
	{"id": "sq2_waterfall_mist", "kind": "side", "village": "millbrook",
		"category": "waterfall",
		"title": "Mist Over Millbrook Falls", "giver": "Millwright Bram of Millbrook",
		"giver_pos": POS_MILLBROOK + Vector3(4, 0, 3), "prereq": "mq06_wheel_that_never_sleeps",
		"story": "Sunpetal that grows in waterfall mist makes the strongest salve on the floor. Bram's millers swear by it; Bram swears at the climb.",
		"objectives": [
			{"type": "visit", "target": "millbrook_falls", "count": 1, "radius": 22.0,
				"label": "Stand in the mist of Millbrook Falls", "pos": POS_WATERFALL},
			{"type": "collect", "target": "sunpetal_herb", "count": 3,
				"label": "Gather mist-fed sunpetals at the plunge pool", "pos": POS_WATERFALL}],
		"rewards": {"gold": 120, "xp": 175, "items": {"hp_potion": 2},
			"reputation": {"millbrook": 20}},
		"dialogue": {"offer": ["East along the river, where it falls off the cliff. Three sunpetals from the mist line."],
			"progress": ["You will hear the falls before you see them. Everyone does."],
			"complete": ["Dripping, grinning, carrying gold flowers. That is the falls' usual toll."]}},
	{"id": "sq2_hotspring_steam", "kind": "side", "village": "wheatmere",
		"category": "hot_spring",
		"title": "Steam and Sunpetal", "giver": "Miller Odda of Wheatmere",
		"giver_pos": POS_WHEATMERE + Vector3(3, 0, -2), "prereq": "mq02_road_of_wheat",
		"story": "Harvest backs break by harvest's end. Odda sends every aching reaper to the Mirror Lake hot spring — and wants sunpetal for the poultices they come home needing.",
		"objectives": [
			{"type": "visit", "target": "mirror_lake_hot_spring", "count": 1, "radius": 20.0,
				"label": "Find the Mirror Lake hot spring", "pos": POS_HOT_SPRING},
			{"type": "collect", "target": "sunpetal_herb", "count": 4,
				"label": "Gather sunpetals on the warm shore", "pos": POS_HOT_SPRING}],
		"rewards": {"gold": 110, "xp": 160, "items": {"bread_loaf": 2, "hp_potion": 1},
			"reputation": {"wheatmere": 20}},
		"dialogue": {"offer": ["South to Mirror Lake, west shore, where the water steams. Four sunpetals — and soak your own back while you are there."],
			"progress": ["Follow the steam, climber. It is not subtle."],
			"complete": ["Poultices for the whole harvest crew. And you look five years younger."]}},
	{"id": "sq2_harvest_table", "kind": "side", "village": "wheatmere",
		"category": "harvest",
		"title": "The Harvest Table", "giver": "Miller Odda of Wheatmere",
		"giver_pos": POS_WHEATMERE + Vector3(3, 0, -2), "prereq": "mq03_wheat_reaper",
		"story": "When the last caravan rolls, Wheatmere sets one long table in the square and every village sends a dish. This year the table is Odda's to fill — and yours to provision.",
		"objectives": [
			{"type": "collect", "target": "flour_sack", "count": 2,
				"label": "Bring flour sacks for the harvest baking", "pos": POS_WHEATMERE},
			{"type": "collect", "target": "apple_sky", "count": 3,
				"label": "Bring sky apples for the table", "pos": POS_WHEATMERE + Vector3(10, 0, 14)},
			{"type": "collect", "target": "wheat_sheaf", "count": 4,
				"label": "Bring wheat sheaves to dress the table", "pos": POS_WHEATMERE + Vector3(-14, 0, 10)}],
		"rewards": {"gold": 160, "xp": 230, "items": {"pie_wheat": 2, "cheese_wheel": 1},
			"reputation": {"wheatmere": 30, "emberfall": 10}},
		"dialogue": {"offer": ["Flour, sky apples, sheaves for dressing. The whole floor eats at this table, climber — provision it like it."],
			"progress": ["The table is already built. It is longer than the mill is tall."],
			"complete": ["Look at it. Four villages, one table, no empty seats. Sit. You provisioned it; you eat first."]}},
	{"id": "sq2_tower_bell_thief", "kind": "side", "village": "millbrook",
		"category": "tower",
		"title": "The Bell-Thief of the Ruined Tower", "giver": "Millwright Bram of Millbrook",
		"giver_pos": POS_MILLBROOK + Vector3(4, 0, 3), "prereq": "mq07_cindermaw",
		"story": "Varo stole the Ruined Tower's bell a decade ago and rings it on still nights — one toll for every climber he has watched fall. Bram counted eleven last month.",
		"objectives": [
			{"type": "visit", "target": "ruined_round_tower", "count": 1, "radius": 30.0,
				"label": "Climb to the Ruined Round Tower", "pos": POS_TOWER},
			{"type": "kill", "target": "varo_bell_thief", "count": 1,
				"label": "Defeat Varo, the Bell-Thief", "pos": POS_TOWER + Vector3(4, 0, -6)}],
		"rewards": {"gold": 300, "xp": 390, "items": {"rune_teal": 1},
			"reputation": {"millbrook": 25, "aurelion": 10}},
		"dialogue": {"offer": ["Far east, the round tower. If you hear a bell with no wind, he knows you are coming."],
			"progress": ["Eleven tolls, climber. Do not be the twelfth."],
			"complete": ["No bell last night. Millbrook slept like a millstone. The tower is just a tower again."]}},
	{"id": "sq2_amber_wilds_first_steps", "kind": "side", "village": "aurelion",
		"category": "floor2",
		"title": "First Steps in the Amber Wilds", "giver": "Captain Yseult of Aurelion",
		"giver_pos": POS_AURELION + Vector3(0, 0, 10), "prereq": "mq10_gate_of_floor_two",
		"story": "Floor 2 is savanna and red canyon, and nobody alive has mapped it. Yseult wants the first honest report: reach the wilds, drive off the hyenas that shadow the gate road, come back breathing.",
		"objectives": [
			{"type": "visit", "target": "amber_wilds", "count": 1, "radius": 60.0,
				"label": "Step into the Amber Wilds of Floor 2", "pos": FLOOR2_CENTRE},
			{"type": "kill", "target": "canyon_hyena", "count": 3,
				"label": "Drive off canyon hyenas shadowing the gate road", "pos": FLOOR2_CENTRE + Vector3(-24, 0, 10)}],
		"rewards": {"gold": 320, "xp": 450, "items": {"elixir_might": 1, "hp_potion": 2},
			"reputation": {"aurelion": 30}},
		"dialogue": {"offer": ["The Queen's footprints are a century old up there. Make fresh ones — and do not let the hyenas edit them."],
			"progress": ["Savanna, canyon, heat. Report back with all three survived."],
			"complete": ["Amber grass, red stone, hyenas taught manners. The first map of Floor 2 starts with your name."]}},
]

## Bounties for the three mini-bosses: repeatable, join the rotating board
## pool (12 -> 15), so refresh_bounty_board() has fresh posters to rotate.
const BOUNTIES: Array = [
	{"id": "bounty_karg", "kind": "bounty", "repeatable": true,
		"title": "Bounty: Karg, the Deep Delver", "giver": "Emberfall Bounty Board",
		"giver_pos": POS_EMBERFALL + Vector3(-4, 0, 6), "prereq": "mq06_wheel_that_never_sleeps",
		"story": "Karg dug too deep in the Eastwilds Cave and something sang back. The board pays for quiet.",
		"objectives": [{"type": "kill", "target": "karg_deep_delver", "count": 1,
			"label": "Defeat Karg in the Eastwilds Cave", "pos": POS_CAVE_EASTWILDS + Vector3(6, 0, 4)}],
		"rewards": {"gold": 340, "xp": 360, "items": {"skyiron_ore": 2},
			"reputation": {"emberfall": 10}},
		"dialogue": {"offer": ["WANTED: Karg. Do not hum along."],
			"progress": ["Eastwilds Cave. Follow the singing."],
			"complete": ["Claim paid. The cave is quiet."]}},
	{"id": "bounty_varo", "kind": "bounty", "repeatable": true,
		"title": "Bounty: Varo, the Bell-Thief", "giver": "Emberfall Bounty Board",
		"giver_pos": POS_EMBERFALL + Vector3(-4, 0, 6), "prereq": "mq07_cindermaw",
		"story": "Varo rings the Ruined Tower's stolen bell once for every fallen climber. Stop the count.",
		"objectives": [{"type": "kill", "target": "varo_bell_thief", "count": 1,
			"label": "Defeat Varo at the Ruined Round Tower", "pos": POS_TOWER + Vector3(4, 0, -6)}],
		"rewards": {"gold": 380, "xp": 400, "items": {}, "reputation": {"emberfall": 10}},
		"dialogue": {"offer": ["WANTED: Varo. Silence the bell."],
			"progress": ["Ruined tower, far east."],
			"complete": ["Claim paid. No toll tonight."]}},
	{"id": "bounty_sahra", "kind": "bounty", "repeatable": true,
		"title": "Bounty: Sahra, the Dust-Crowned", "giver": "Emberfall Bounty Board",
		"giver_pos": POS_EMBERFALL + Vector3(-4, 0, 6), "prereq": "mq10_gate_of_floor_two",
		"story": "Sahra crowned herself queen of the Amber Wilds gate road and taxes climbers in water and blood.",
		"objectives": [{"type": "kill", "target": "sahra_dust_crowned", "count": 1,
			"label": "Defeat Sahra in the Amber Wilds", "pos": FLOOR2_CENTRE + Vector3(-28, 0, -18)}],
		"rewards": {"gold": 450, "xp": 480, "items": {"rune_crystal": 1},
			"reputation": {"aurelion": 15}},
		"dialogue": {"offer": ["WANTED: Sahra. Floor 2 has one queen already, and it is not her."],
			"progress": ["Amber Wilds, west of the gate road. Watch the dust."],
			"complete": ["Claim paid. The gate road drinks free again."]}},
]

## ------------------------------------------------------------- mini-bosses
## Villain-shaped (id/name/title/model/scale/hp/damage/xp/tint/accent/lore)
## so main._spawn_villain(data, pos) works unchanged; model names are the
## ones that spawner already loads. Extra fields are encounter data for the
## coordinator: arena, ability profile (main._villain_ability has no arm
## for these ids yet, so until one is added they fight melee-only — safe),
## enrage threshold (matches main's 30% enrage), adds and loot.
const MINI_BOSSES: Array = [
	{"id": "karg_deep_delver", "name": "Karg", "title": "the Deep Delver",
		"kind": "mini_boss", "model": "Barbarian", "scale": 1.5,
		"hp": 780.0, "damage": 29.0, "xp": 340,
		"tint": Color(0.38, 0.30, 0.24), "accent": Color(0.55, 0.95, 0.85),
		"lore": "Karg dug too deep in the Eastwilds Cave, struck skyiron that sang back, and never came up the same.",
		"spawn_pos": POS_CAVE_EASTWILDS + Vector3(6, 0, 4),
		"arena_radius": 16.0, "quest_id": "sq2_cave_eastwilds_delver",
		"bounty_id": "bounty_karg", "enrage_at": 0.3, "respawn_days": 3,
		"ability": {"id": "delver_quake", "pattern": "ground_slam",
			"telegraph_sec": 0.9, "cooldown_sec": 4.5, "radius_m": 6.5,
			"damage_mult": 1.0, "adds": 0},
		"loot": {"skyiron_ore": 3, "gem_sky": 1}},
	{"id": "varo_bell_thief", "name": "Varo", "title": "the Bell-Thief",
		"kind": "mini_boss", "model": "Mage", "scale": 1.28,
		"hp": 640.0, "damage": 27.0, "xp": 360,
		"tint": Color(0.22, 0.24, 0.34), "accent": Color(0.95, 0.80, 0.35),
		"lore": "Varo stole the Ruined Tower's bell and rings it once for every climber he has watched fall.",
		"spawn_pos": POS_TOWER + Vector3(4, 0, -6),
		"arena_radius": 20.0, "quest_id": "sq2_tower_bell_thief",
		"bounty_id": "bounty_varo", "enrage_at": 0.3, "respawn_days": 3,
		"ability": {"id": "bell_toll", "pattern": "sonic_ring",
			"telegraph_sec": 1.1, "cooldown_sec": 5.0, "radius_m": 9.0,
			"damage_mult": 0.85, "adds": 2},
		"loot": {"rune_teal": 1, "mp_potion": 2}},
	{"id": "sahra_dust_crowned", "name": "Sahra", "title": "the Dust-Crowned",
		"kind": "mini_boss", "model": "Rogue", "scale": 1.3,
		"hp": 820.0, "damage": 31.0, "xp": 430,
		"tint": Color(0.55, 0.38, 0.20), "accent": Color(1.0, 0.62, 0.25),
		"lore": "Sahra crowned herself queen of the Amber Wilds gate road and taxes climbers in water and blood.",
		"spawn_pos": FLOOR2_CENTRE + Vector3(-28, 0, -18),
		"arena_radius": 24.0, "quest_id": "sq2_amber_wilds_first_steps",
		"bounty_id": "bounty_sahra", "enrage_at": 0.3, "respawn_days": 2,
		"ability": {"id": "dust_devil", "pattern": "spin_dash",
			"telegraph_sec": 0.7, "cooldown_sec": 4.0, "radius_m": 7.0,
			"damage_mult": 0.9, "adds": 0},
		"loot": {"rune_crystal": 1, "elixir_might": 1}},
]

## ------------------------------------------------------------ lore plaques
## Readable world lore at real landmarks. build_lore_plaques() places a
## stone + billboarded text per plaque (2 nodes each, 16 total);
## plaque_near()/read_plaque() back an [E] Read prompt.
const PLAQUES: Array = [
	{"id": "plaque_emberfall_ledger", "title": "The Ledger Stone",
		"pos": POS_EMBERFALL + Vector3(-3, 0, 8), "yaw": 0.4,
		"body": "Every climber who ever left Emberfall is written in Elder Maren's ledger. The first page is a century old. The last line is always left blank — for whoever comes home next."},
	{"id": "plaque_wheatmere_mother_grain", "title": "Old Mother Grain",
		"pos": POS_WHEATMERE + Vector3(6, 0, 6), "yaw": -0.5,
		"body": "Her sails have never stopped turning. Wheatmere says the wind is just her breathing, and the flour is how she feeds the whole floor back."},
	{"id": "plaque_pinehollow_hollow_pine", "title": "The Hollow Pine",
		"pos": POS_PINEHOLLOW + Vector3(5, 0, -6), "yaw": 0.9,
		"body": "No Pinehollow axe may touch this tree. Its fallen resin is a gift, gathered — never taken. The tree notices these things."},
	{"id": "plaque_millbrook_bridge", "title": "The Bridge That Remembers",
		"pos": POS_MILLBROOK + Vector3(8, 0, -10), "yaw": 0.0,
		"body": "Cindermaw tried to burn this bridge and the river rose to stop him. The scorch marks are kept on purpose. Millbrook remembers who held, and how."},
	{"id": "plaque_aurelion_empty_throne", "title": "The Empty Throne",
		"pos": POS_AURELION + Vector3(-8, 0, 14), "yaw": 0.3,
		"body": "The Queen climbed a century ago and left the Gilded Throne empty, facing the sunrise, so the kingdom would wake in light and remember to climb."},
	{"id": "plaque_ruined_tower_bell", "title": "The Silent Bell",
		"pos": POS_TOWER + Vector3(-6, 0, 8), "yaw": -0.8,
		"body": "This tower's bell was stolen a decade ago. On still nights it tolls once for every fallen climber. If you hear it with no wind, Varo knows you are coming."},
	{"id": "plaque_mirror_lake_spring", "title": "The Steaming Shore",
		"pos": POS_HOT_SPRING + Vector3(4, 0, 4), "yaw": 0.6,
		"body": "Harvest crews have soaked their backs in this spring since before the ledger. The sunpetal on the warm shore makes poultices for the ones who cannot stay."},
	{"id": "plaque_amber_wilds_gate", "title": "First Steps",
		"pos": FLOOR2_CENTRE + Vector3(4, 0, 28), "yaw": 3.14,
		"body": "Floor 2: the Amber Wilds. Savanna, red canyon, and a gate road the hyenas shadow. The Queen's footprints are a century old. Make fresh ones."},
]

## ------------------------------------------------------- Floor 2 preview
## Playable-preview zone data for the existing Floor 2 zone (centre 700,0,0,
## radius 62, spawn south, boss gate north, tower north-east). Palette
## extends main._floor_palette(2) / floor_themes Amber Wilds; fauna are
## animal-shaped (species/hp/xp/hostile/speed/body/scale) for
## main._spawn_animal(data, pos), plus a stable species id for quest kills.
const FLOOR2_FAUNA: Array = [
	{"id": "canyon_hyena", "species": "Canyon Hyena", "hp": 85.0, "xp": 38,
		"hostile": true, "speed": 5.6, "body": Color(0.62, 0.50, 0.34),
		"scale": 0.62, "temperament": "hostile", "level_band": Vector2i(5, 9),
		"offsets": [Vector3(-24, 0, 10), Vector3(-19, 0, 16), Vector3(-29, 0, 4),
			Vector3(22, 0, -6), Vector3(27, 0, -12)]},
	{"id": "dustmane_lion", "species": "Dustmane Lion", "hp": 150.0, "xp": 65,
		"hostile": true, "speed": 5.2, "body": Color(0.72, 0.55, 0.32),
		"scale": 0.95, "temperament": "hostile", "level_band": Vector2i(6, 10),
		"offsets": [Vector3(-38, 0, -26), Vector3(36, 0, 18)]},
	{"id": "amber_gazelle", "species": "Amber Gazelle", "hp": 40.0, "xp": 22,
		"hostile": false, "speed": 6.4, "body": Color(0.80, 0.62, 0.40),
		"scale": 0.72, "temperament": "passive", "level_band": Vector2i(4, 6),
		"offsets": [Vector3(-16, 0, 30), Vector3(-11, 0, 36), Vector3(14, 0, 28),
			Vector3(18, 0, 34), Vector3(-34, 0, -8), Vector3(40, 0, -20)]},
	{"id": "stoneback_tortoise", "species": "Stoneback Tortoise", "hp": 120.0, "xp": 30,
		"hostile": false, "speed": 1.4, "body": Color(0.48, 0.42, 0.34),
		"scale": 0.66, "temperament": "neutral", "level_band": Vector2i(5, 8),
		"offsets": [Vector3(10, 0, -28), Vector3(-12, 0, -34)]},
	{"id": "cliff_kestrel", "species": "Cliff Kestrel", "hp": 26.0, "xp": 26,
		"hostile": false, "speed": 7.5, "body": Color(0.70, 0.45, 0.28),
		"scale": 0.34, "temperament": "passive", "level_band": Vector2i(4, 4),
		"bird": true, "offsets": [Vector3(-20, 0, -40), Vector3(24, 0, -36)]},
]


static func side_quests() -> Array:
	return SIDE_QUESTS.duplicate(true)


static func bounties() -> Array:
	return BOUNTIES.duplicate(true)


static func mini_bosses() -> Array:
	return MINI_BOSSES.duplicate(true)


static func mini_boss(boss_id: String) -> Dictionary:
	for boss in MINI_BOSSES:
		if boss.id == boss_id:
			return (boss as Dictionary).duplicate(true)
	return {}


static func plaques() -> Array:
	return PLAQUES.duplicate(true)


## Spawn plan for the coordinator: [{data, pos, quest_id, bounty_id,
## arena_radius}] — feed data/pos to _spawn_villain, keep the rest for
## arena/quest bookkeeping.
static func mini_boss_spawn_plan() -> Array:
	var plan: Array = []
	for boss in MINI_BOSSES:
		plan.append({"data": (boss as Dictionary).duplicate(true),
			"pos": boss.spawn_pos, "quest_id": boss.quest_id,
			"bounty_id": boss.bounty_id, "arena_radius": boss.arena_radius})
	return plan


## Spawn every mini-boss through the coordinator's own spawner
## (Callable(data, pos) -> enemy Dictionary). Returns the spawner's
## results in plan order; an invalid callable spawns nothing.
static func spawn_mini_bosses(spawner: Callable, only_ids: Array = []) -> Array:
	var spawned: Array = []
	if not spawner.is_valid():
		return spawned
	for spec in mini_boss_spawn_plan():
		if not only_ids.is_empty() and not only_ids.has(spec.data.id):
			continue
		spawned.append(spawner.call(spec.data, spec.pos))
	return spawned


## Full Floor 2 preview zone, positions resolved against `centre` so the
## coordinator can relocate the whole preview if the zone ever moves.
static func floor2_preview(centre: Vector3 = FLOOR2_CENTRE) -> Dictionary:
	return {
		"floor": 2, "name": "Amber Wilds", "status": "preview",
		"epithet": "Savanna grass and red canyon country",
		"centre": centre, "radius": FLOOR2_RADIUS,
		"spawn_pos": centre + Vector3(0, 0, 34),
		"return_pos": centre + Vector3(10, 0, 38),
		"boss_gate_pos": centre + Vector3(0, 0, -42),
		"tower_pos": centre + Vector3(26, 0, -42),
		"quest_id": "sq2_amber_wilds_first_steps",
		"mini_boss_id": "sahra_dust_crowned",
		"entry_rule": "Defeat the Floor 1 Boss, step through the gate, "
			+ "and report back to Captain Yseult (sq2_amber_wilds_first_steps).",
		"palette": {
			"ground": Color(0.38, 0.27, 0.14), "tree": Color(0.72, 0.36, 0.14),
			"savanna_grass": Color(0.76, 0.62, 0.30),
			"canyon_rock": Color(0.62, 0.34, 0.20),
			"acacia": Color(0.45, 0.42, 0.16), "path": Color(0.58, 0.44, 0.28),
			"accent": Color(0.85, 0.45, 0.18),
			"sky_horizon": Color(0.85, 0.68, 0.48),
			"fog": Color(0.78, 0.66, 0.52)},
		"flora": ["dry savanna grass", "flat-top acacia", "canyon sage",
			"prickly pear", "baobab sapling", "dust lily"],
		"landmarks": [
			{"name": "Gate Road", "pos": centre + Vector3(0, 0, 20)},
			{"name": "Sahra's Dust Crown", "pos": centre + Vector3(-28, 0, -18)},
			{"name": "Labyrinth Tower (canyon head)", "pos": centre + Vector3(26, 0, -42)},
			{"name": "Split Mesa", "pos": centre + Vector3(-44, 0, -30)},
			{"name": "Dry Falls", "pos": centre + Vector3(42, 0, 8)}],
		"hazards": ["world-edge fall", "canyon drops", "midday heat",
			"hyena pack on the gate road"],
		"climate": {"temp_c": Vector2(16.0, 34.0), "humidity": 0.28,
			"notes": "Hot days, cool nights; rain in short bursts."},
		"fauna": FLOOR2_FAUNA.duplicate(true),
	}


## Deterministic fauna spawn plan: [{data, pos}] with animal-shaped data
## for _spawn_animal. Every offset sits inside the zone radius and clear
## of the gate-road path (|x| < 6), so spawns never block the road.
static func fauna_spawn_plan(centre: Vector3 = FLOOR2_CENTRE) -> Array:
	var plan: Array = []
	for fauna in FLOOR2_FAUNA:
		for offset in fauna.offsets:
			var data: Dictionary = (fauna as Dictionary).duplicate(true)
			data.erase("offsets")
			plan.append({"data": data, "pos": centre + offset})
	return plan


## Nearest plaque within max_dist of pos, or {} — backs an [E] Read prompt.
static func plaque_near(pos: Vector3, max_dist: float = 3.5) -> Dictionary:
	var best: Dictionary = {}
	var best_dist := max_dist
	for plaque in PLAQUES:
		var dist: float = pos.distance_to(plaque.pos)
		if dist <= best_dist:
			best_dist = dist
			best = (plaque as Dictionary).duplicate(true)
	return best


static func read_plaque(plaque_id: String) -> String:
	for plaque in PLAQUES:
		if plaque.id == plaque_id:
			return "%s\n%s" % [plaque.title, plaque.body]
	return ""


## Place every plaque: a stone slab + billboarded title/body text.
## Returns {root, count, colliders} with main.gd-format circle colliders.
static func build_lore_plaques(parent: Node) -> Dictionary:
	var root := Node3D.new()
	root.name = "LorePlaques"
	parent.add_child(root)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.52, 0.50, 0.46)
	stone.roughness = 0.95
	var colliders: Array = []
	for plaque in PLAQUES:
		var slab := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(1.1, 1.5, 0.28)
		mesh.material = stone
		slab.mesh = mesh
		slab.position = plaque.pos + Vector3(0, 0.75, 0)
		slab.rotation.y = plaque.yaw
		root.add_child(slab)
		var text := Label3D.new()
		text.text = "%s\n%s" % [plaque.title, plaque.body]
		text.font_size = 40
		text.pixel_size = 0.004
		text.width = 900.0
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.modulate = Color(1.0, 0.93, 0.76)
		text.outline_size = 8
		text.outline_modulate = Color(0.08, 0.05, 0.03, 0.95)
		text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		text.position = plaque.pos + Vector3(0, 2.1, 0)
		root.add_child(text)
		colliders.append({"pos": plaque.pos, "radius": 0.7})
	return {"root": root, "count": PLAQUES.size(), "colliders": colliders}


## Refresh the bounty board on a BBQuests instance (duck-typed so this
## pack never preloads quests.gd — quests.gd preloads this pack).
## day < 0 advances to the next day. Returns {ok, day, board_ids, titles}.
static func refresh_bounties(quests_ref: Object, day: int = -1) -> Dictionary:
	if quests_ref == null or not quests_ref.has_method("refresh_bounty_board"):
		return {"ok": false, "day": -1, "board_ids": [], "titles": []}
	var board: Array = quests_ref.refresh_bounty_board(day)
	var ids: Array = []
	var titles: Array = []
	for def in board:
		ids.append(def.id)
		titles.append(def.title)
	return {"ok": true, "day": int(quests_ref.get("current_day")),
		"board_ids": ids, "titles": titles}


## Self-check used by tests: duplicate ids, dangling prereqs (against
## known_quest_ids, i.e. the core quest table), mini-boss quest/bounty
## links, plaque/floor-2 sanity. Returns error strings; [] means clean.
static func validate(known_quest_ids: Array = []) -> Array:
	var errors: Array = []
	var ids: Dictionary = {}
	for def in SIDE_QUESTS + BOUNTIES:
		if ids.has(def.id):
			errors.append("duplicate quest id: %s" % def.id)
		ids[def.id] = true
		if def.objectives.is_empty():
			errors.append("quest %s has no objectives" % def.id)
		for obj in def.objectives:
			if obj.type not in ["kill", "collect", "visit", "talk"]:
				errors.append("quest %s bad objective type %s" % [def.id, obj.type])
			if int(obj.count) < 1:
				errors.append("quest %s objective count < 1" % def.id)
	var known: Dictionary = {}
	for quest_id in known_quest_ids:
		known[quest_id] = true
	for def in SIDE_QUESTS + BOUNTIES:
		var prereq: String = def.get("prereq", "")
		if prereq != "" and not ids.has(prereq) and not known.has(prereq):
			errors.append("quest %s prereq %s unknown" % [def.id, prereq])
	var boss_ids: Dictionary = {}
	for boss in MINI_BOSSES:
		if boss_ids.has(boss.id):
			errors.append("duplicate mini-boss id: %s" % boss.id)
		boss_ids[boss.id] = true
		if not ids.has(boss.quest_id):
			errors.append("mini-boss %s quest_id %s unknown" % [boss.id, boss.quest_id])
		if not ids.has(boss.bounty_id):
			errors.append("mini-boss %s bounty_id %s unknown" % [boss.id, boss.bounty_id])
	for def in SIDE_QUESTS + BOUNTIES:
		for obj in def.objectives:
			if obj.type == "kill" and str(obj.target).contains("_") \
					and obj.target not in ["skeleton"] \
					and not boss_ids.has(obj.target) \
					and obj.target != "canyon_hyena":
				errors.append("quest %s kill target %s has no spawner"
					% [def.id, obj.target])
	var plaque_ids: Dictionary = {}
	for plaque in PLAQUES:
		if plaque_ids.has(plaque.id):
			errors.append("duplicate plaque id: %s" % plaque.id)
		plaque_ids[plaque.id] = true
		if str(plaque.body).length() < 40:
			errors.append("plaque %s body too short" % plaque.id)
	for spec in fauna_spawn_plan():
		var local: Vector3 = spec.pos - FLOOR2_CENTRE
		if Vector2(local.x, local.z).length() > FLOOR2_RADIUS:
			errors.append("fauna %s spawns outside Floor 2 radius" % spec.data.id)
		if absf(local.x) < 6.0:
			errors.append("fauna %s spawns on the gate road" % spec.data.id)
	return errors
