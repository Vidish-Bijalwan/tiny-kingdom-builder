class_name BBQuests
extends RefCounted
## Bladebound quest system (Lane 3, improvement items 89/90/91/111/115).
##
## Self-contained data + state machine. No scene dependency: the coordinator
## (main.gd) owns one instance, feeds it gameplay events, and applies the
## rewards returned by turn_in() to its own gold/xp/inventory vars.
##
## Coordinator usage:
##   var quests := BBQuests.new()
##   quests.quest_completed.connect(func(id): _show_message(...))
##   # on kill (main._kill_enemy / _damage_animal):
##   quests.on_kill("skeleton" | "goblin" | "floor_boss" | villain_id | "wolf")
##   # on loot collect / gather / buy:  quests.on_collect(item_id, n)
##   # per second or on village arrival: quests.check_visit(player.position)
##   # on NPC interact:                  quests.on_talk(npc_id)
##   # HUD tracker: objective_label.text = quests.tracker_text(player.position)
##
## Quest states: "locked" (prereq unmet) -> "available" -> "active"
##               -> "complete" (objectives done, return to giver)
##               -> "turned_in". Repeatable bounties loop back to "available".
##
## Lane T2 (story depth): bind_story(BBStory) enables branch gating —
## defs may carry requires_flag / blocked_by_flag / faction_req
## {faction_id: min_rep}; rewards.faction moves faction standing on
## turn-in, and the giver faction's standing pays a gold bonus
## (story.standing_bonus_pct). Unbound, flag-gated branch quests stay
## locked and no bonus/faction applies (standalone tests unaffected).

signal quest_accepted(quest_id: String)
signal quest_objective(quest_id: String, text: String)
signal quest_completed(quest_id: String)
signal quest_turned_in(quest_id: String, rewards: Dictionary)
signal bounty_board_refreshed(day: int, board_ids: Array)

## Night round Lane N2: scripts/content_pack.gd owns 12 extra side quests,
## 3 mini-boss bounties, the mini-bosses, lore plaques and Floor 2 preview
## data. Its quests merge into all_quests() below, so they run through this
## same state machine; the coordinator hook is documented in that file.
const ContentPack = preload("res://scripts/content_pack.gd")
## Round 7 Lane W1: Floor 2 chain + Floor 3 preview quests merge the same way.
const FloorZones = preload("res://scripts/floor_zones.gd")

const STATE_LOCKED := "locked"
const STATE_AVAILABLE := "available"
const STATE_ACTIVE := "active"
const STATE_COMPLETE := "complete"
const STATE_TURNED_IN := "turned_in"

# World anchors copied from main.gd VILLAGE_DATA / portal / villain spawns.
const POS_EMBERFALL := Vector3(0, 0, 16)
const POS_WHEATMERE := Vector3(195, 0, 155)
const POS_PINEHOLLOW := Vector3(-265, 0, -195)
const POS_MILLBROOK := Vector3(335, 0, -275)
const POS_AURELION := Vector3(-430, 0, 330)
const POS_GATE := Vector3(0, 0, -66)
const POS_WORLD_TREE := Vector3(120, 0, -420)
const POS_TEMPLE := Vector3(-150, 0, -360)
const POS_TOWER := Vector3(520, 0, 120)
const POS_RUIN := Vector3(620, 0, -300)

## Objective: {type: kill|collect|visit|talk, target: String, count: int,
##             label: String, pos: Vector3 (marker), radius: float (visit)}
## Rewards:   {gold: int, xp: int, items: {item_id: count},
##             reputation: {village_id: amount}}
## Core quest table (main chain + village sides + bounty pool).
## all_quests() merges this with ContentPack.SIDE_QUESTS + BOUNTIES.
const QUESTS_CORE: Array = [
	# ---- Main chain: Emberfall -> villages -> Aurelion -> Boss -> Floor 2 --
	{"id": "mq01_first_embers", "kind": "main", "chapter": 1,
		"title": "First Embers", "giver": "Elder Maren of Emberfall",
		"giver_pos": POS_EMBERFALL + Vector3(2, 0, 2), "prereq": "",
		"story": "Every climber begins under Emberfall's warm roofs. Elder Maren keeps the town's ledger of names — yours is not in it yet. Earn your first line.",
		"objectives": [
			{"type": "talk", "target": "elder_maren", "count": 1,
				"label": "Speak with Elder Maren in Emberfall", "pos": POS_EMBERFALL + Vector3(2, 0, 2)},
			{"type": "kill", "target": "skeleton", "count": 5,
				"label": "Defeat skeletons in the town field", "pos": Vector3(0, 0, -30)},
		],
		"rewards": {"gold": 40, "xp": 60, "items": {"hp_potion": 1},
			"reputation": {"emberfall": 10}, "faction": {"ledger_circle": 10}},
		"dialogue": {
			"offer": ["Another climber. Good — the field beyond the plaza is crawling with the castle's old bones.",
				"Clear five of them and I will write your name in the ledger myself."],
			"progress": ["The bones still walk, climber. Five. Then we talk."],
			"complete": ["There. Your name, in ink, under a hundred heroes. Do not make me cross it out."]}},
	{"id": "mq02_road_of_wheat", "kind": "main", "chapter": 2,
		"title": "The Road of Wheat", "giver": "Elder Maren of Emberfall",
		"giver_pos": POS_EMBERFALL + Vector3(2, 0, 2), "prereq": "mq01_first_embers",
		"story": "Wheatmere feeds the whole floor, but its harvest caravans have stopped arriving. Maren asks you to walk the golden road and learn why.",
		"objectives": [
			{"type": "visit", "target": "wheatmere", "count": 1, "radius": 52.0,
				"label": "Reach Wheatmere, the village that feeds the fields", "pos": POS_WHEATMERE},
			{"type": "talk", "target": "miller_odda", "count": 1,
				"label": "Ask Miller Odda about the missing caravans", "pos": POS_WHEATMERE + Vector3(3, 0, -2)},
		],
		"rewards": {"gold": 60, "xp": 90, "items": {"bread_loaf": 2},
			"reputation": {"wheatmere": 10}},
		"dialogue": {
			"offer": ["No flour has come down the wheat road in nine days. Old Mother Grain's sails have never stopped — something else has."],
			"progress": ["East and south, climber. Follow the gold."],
			"complete": ["You smell of wheat dust and trouble. Sit. Tell me what stopped my caravans."]}},
	{"id": "mq03_wheat_reaper", "kind": "main", "chapter": 3,
		"title": "The Wheat-Reaper", "giver": "Miller Odda of Wheatmere",
		"giver_pos": POS_WHEATMERE + Vector3(3, 0, -2), "prereq": "mq02_road_of_wheat",
		"story": "Ghorza the Wheat-Reaper has burned three harvests and wears the ash as warpaint. Wheatmere cannot grind what it cannot reap.",
		"objectives": [
			{"type": "kill", "target": "brute", "count": 1,
				"label": "Defeat Ghorza, the Wheat-Reaper", "pos": Vector3(168, 0, 182)},
			{"type": "collect", "target": "wheat_sheaf", "count": 6,
				"label": "Gather wheat sheaves for the first caravan", "pos": POS_WHEATMERE + Vector3(-14, 0, 10)},
		],
		"rewards": {"gold": 150, "xp": 220, "items": {"wheatmere_signet": 1},
			"reputation": {"wheatmere": 30}, "faction": {"harvest_union": 15}},
		"dialogue": {
			"offer": ["Ghorza camps south-west of the fields, where the ash is thickest. Bring me his silence, and six sheaves to restart the road."],
			"progress": ["The sails turn, but the fields still burn."],
			"complete": ["Ash on your boots and wheat in your arms. The caravans roll at dawn, climber."]}},
	{"id": "mq04_hollow_pine", "kind": "main", "chapter": 4,
		"title": "The Hollow Pine", "giver": "Miller Odda of Wheatmere",
		"giver_pos": POS_WHEATMERE + Vector3(3, 0, -2), "prereq": "mq03_wheat_reaper",
		"story": "With flour moving again, Odda sends you west: Pinehollow's woodcutters have gone quiet, and something tall and bark-skinned watches from the Hollow Pine.",
		"objectives": [
			{"type": "visit", "target": "pinehollow", "count": 1, "radius": 52.0,
				"label": "Reach Pinehollow, in the shadow of the Hollow Pine", "pos": POS_PINEHOLLOW},
			{"type": "talk", "target": "woodcutter_sella", "count": 1,
				"label": "Find Woodcutter Sella", "pos": POS_PINEHOLLOW + Vector3(-3, 0, 4)},
			{"type": "kill", "target": "wolf", "count": 4,
				"label": "Drive off the wolves circling the woodcutters", "pos": POS_PINEHOLLOW + Vector3(24, 0, -18)},
		],
		"rewards": {"gold": 120, "xp": 200, "items": {"pine_resin": 3},
			"reputation": {"pinehollow": 20}},
		"dialogue": {
			"offer": ["Pinehollow sent no timber and no word. Sella owes me a roof-beam and an explanation."],
			"progress": ["West, past the cold fields. Mind the wolves — they have learned the sound of axes."],
			"complete": ["You came. The wolves learned our names this winter. Now they have learned yours."]}},
	{"id": "mq05_ghost_of_pinehollow", "kind": "main", "chapter": 5,
		"title": "The Pinehollow Ghost", "giver": "Woodcutter Sella of Pinehollow",
		"giver_pos": POS_PINEHOLLOW + Vector3(-3, 0, 4), "prereq": "mq04_hollow_pine",
		"story": "Thistledown, the Pinehollow Ghost, leaves arrows in trees beside travellers. No one has seen their face. Sella wants the road safe before the timber moves.",
		"objectives": [
			{"type": "kill", "target": "archer", "count": 1,
				"label": "Defeat Thistledown, the Pinehollow Ghost", "pos": Vector3(-238, 0, -168)},
			{"type": "collect", "target": "pine_resin", "count": 4,
				"label": "Collect pine resin to seal the timber sledges", "pos": POS_PINEHOLLOW + Vector3(12, 0, 14)},
		],
		"rewards": {"gold": 170, "xp": 260, "items": {"elixir_swift": 1},
			"reputation": {"pinehollow": 30}, "faction": {"pine_wardens": 15}},
		"dialogue": {
			"offer": ["Arrows in the bark at head height. A warning, or a promise. End it, and bring resin for the sledges."],
			"progress": ["If you hear nothing in the pines, that is them, watching."],
			"complete": ["Quiet trees. First time in a season. The timber moves, and Pinehollow remembers."]}},
	{"id": "mq06_wheel_that_never_sleeps", "kind": "main", "chapter": 6,
		"title": "The Wheel That Never Sleeps", "giver": "Woodcutter Sella of Pinehollow",
		"giver_pos": POS_PINEHOLLOW + Vector3(-3, 0, 4), "prereq": "mq05_ghost_of_pinehollow",
		"story": "Millbrook's great wheel has slowed for the first time in memory. The sky-river still falls — something downstream is holding its breath.",
		"objectives": [
			{"type": "visit", "target": "millbrook", "count": 1, "radius": 54.0,
				"label": "Reach Millbrook, where the river turns the wheel", "pos": POS_MILLBROOK},
			{"type": "talk", "target": "millwright_bram", "count": 1,
				"label": "Speak with Millwright Bram", "pos": POS_MILLBROOK + Vector3(4, 0, 3)},
			{"type": "collect", "target": "skyiron_ore", "count": 3,
				"label": "Mine skyiron ore for a new wheel axle", "pos": POS_MILLBROOK + Vector3(-20, 0, -14)},
		],
		"rewards": {"gold": 160, "xp": 260, "items": {"mp_potion": 2},
			"reputation": {"millbrook": 20}},
		"dialogue": {
			"offer": ["Millbrook's wheel never sleeps — until this week. Bram will be shouting at it. Go and be shouted at usefully."],
			"progress": ["East, to where the river falls off the world."],
			"complete": ["Skyiron! And a climber carrying it. Maybe the wheel forgives us yet."]}},
	{"id": "mq07_cindermaw", "kind": "main", "chapter": 7,
		"title": "Cindermaw", "giver": "Millwright Bram of Millbrook",
		"giver_pos": POS_MILLBROOK + Vector3(4, 0, 3), "prereq": "mq06_wheel_that_never_sleeps",
		"story": "Cindermaw once tried to burn Millbrook's bridge and the river rose to stop him. He has smouldered ever since — and now he is back to finish the job.",
		"objectives": [
			{"type": "kill", "target": "lava_knight", "count": 1,
				"label": "Defeat Cindermaw, Knight of the Molten Core", "pos": Vector3(308, 0, -248)},
		],
		"rewards": {"gold": 220, "xp": 340, "items": {"rune_ember": 1},
			"reputation": {"millbrook": 35}, "faction": {"harvest_union": 12}},
		"dialogue": {
			"offer": ["He waits south-west, where the bridge stones are still scorched. The river stopped him once. This time, you are the river."],
			"progress": ["Hear that hiss? That is the brook, remembering."],
			"complete": ["The wheel turns at full song again. Millbrook owes you a bridge, climber."]}},
	{"id": "mq08_gilded_throne", "kind": "main", "chapter": 8,
		"title": "The Gilded Throne", "giver": "Millwright Bram of Millbrook",
		"giver_pos": POS_MILLBROOK + Vector3(4, 0, 3), "prereq": "mq07_cindermaw",
		"story": "Three villages stand again because of you. Word travels uphill: Aurelion, capital of the Sky Kingdom, has opened its gates to the climber the villages sing of.",
		"objectives": [
			{"type": "visit", "target": "aurelion", "count": 1, "radius": 78.0,
				"label": "Reach Aurelion, capital of the Sky Kingdom", "pos": POS_AURELION},
			{"type": "talk", "target": "captain_yseult", "count": 1,
				"label": "Present yourself to Captain Yseult of the palace guard", "pos": POS_AURELION + Vector3(0, 0, 10)},
		],
		"rewards": {"gold": 250, "xp": 380, "items": {"aurelion_medallion": 1},
			"reputation": {"aurelion": 25}, "faction": {"aurelion_guard": 12}},
		"dialogue": {
			"offer": ["Aurelion faces the sunrise so the kingdom wakes in light. Go and stand in that light, climber. You have earned the view."],
			"progress": ["West and north, to the golden roofs."],
			"complete": ["The villages' climber. The Queen climbed a century ago and left the throne empty. Perhaps she left it for you."]}},
	{"id": "mq09_oathbreaker", "kind": "main", "chapter": 9,
		"title": "The Oathbreaker", "giver": "Captain Yseult of Aurelion",
		"giver_pos": POS_AURELION + Vector3(0, 0, 10), "prereq": "mq08_gilded_throne",
		"story": "Ser Malachar, once captain of Aurelion's guard, sold his oath for a blade that whispers. He haunts the palace grounds, and no guard will face him alone.",
		"objectives": [
			{"type": "kill", "target": "dark_knight", "count": 1,
				"label": "Defeat Ser Malachar, the Oathbreaker of Aurelion", "pos": Vector3(-430, 0, 352)},
		],
		"rewards": {"gold": 350, "xp": 500, "items": {"elixir_might": 1, "hp_potion": 2},
			"reputation": {"aurelion": 40}, "faction": {"aurelion_guard": 18}},
		"dialogue": {
			"offer": ["He was my captain. His blade whispers, and he listens. End the conversation."],
			"progress": ["South of the palace. If you hear whispering, you are close."],
			"complete": ["The whispering has stopped. Aurelion breathes again — and the gate, climber, is watching you now."]}},
	{"id": "mq10_gate_of_floor_two", "kind": "main", "chapter": 10,
		"title": "The Gate of Floor Two", "giver": "Captain Yseult of Aurelion",
		"giver_pos": POS_AURELION + Vector3(0, 0, 10), "prereq": "mq09_oathbreaker",
		"story": "The Floor Boss guards the gate north of Emberfall, as it has guarded every climber since the Queen. Defeat it, and climb.",
		"objectives": [
			{"type": "kill", "target": "floor_boss", "count": 1,
				"label": "Defeat the Floor 1 Boss at the gate", "pos": POS_GATE + Vector3(0, 0, 6)},
			{"type": "visit", "target": "floor2", "count": 1, "radius": 60.0,
				"label": "Step through the gate to Floor 2", "pos": Vector3(700, 0, 0)},
		],
		"rewards": {"gold": 500, "xp": 700, "items": {"rune_crystal": 1},
			"reputation": {"emberfall": 25, "aurelion": 25},
			"faction": {"ledger_circle": 10, "aurelion_guard": 10}},
		"dialogue": {
			"offer": ["The gate is north of Emberfall, where your name first entered the ledger. Finish the circle, climber."],
			"progress": ["The Boss does not tire and does not bargain. Neither do you."],
			"complete": ["Floor Two. The Queen's footprints are a century old — yours are fresh. Climb."]}},
	# ---- Village side quests (2 per settlement, tied to lore) --------------
	{"id": "sq_emberfall_lanterns", "kind": "side", "village": "emberfall",
		"title": "Lanterns for the Ledger", "giver": "Elder Maren of Emberfall",
		"giver_pos": POS_EMBERFALL + Vector3(2, 0, 2), "prereq": "",
		"story": "Emberfall's plaza lanterns are lit each dusk for climbers still out in the wilds. The oil is running low and the nights are not getting shorter.",
		"objectives": [{"type": "collect", "target": "pine_resin", "count": 3,
			"label": "Bring pine resin for lantern oil", "pos": POS_PINEHOLLOW}],
		"rewards": {"gold": 55, "xp": 70, "items": {}, "reputation": {"emberfall": 15}},
		"dialogue": {"offer": ["Three measures of pine resin keep the plaza lit a week."],
			"progress": ["Dark comes early this season."],
			"complete": ["There — every lantern lit. Somewhere out there, a climber just saw home."]}},
	{"id": "sq_emberfall_bones", "kind": "side", "village": "emberfall",
		"title": "Old Bones, New Names", "giver": "Elder Maren of Emberfall",
		"giver_pos": POS_EMBERFALL + Vector3(2, 0, 2), "prereq": "mq01_first_embers",
		"story": "The town field keeps giving up the castle's old garrison. Maren pays for every skeleton put back to rest — the ledger has a column for it.",
		"objectives": [{"type": "kill", "target": "skeleton", "count": 10,
			"label": "Put skeletons to rest in the town field", "pos": Vector3(0, 0, -30)}],
		"rewards": {"gold": 90, "xp": 130, "items": {"hp_potion": 1},
			"reputation": {"emberfall": 15}},
		"dialogue": {"offer": ["Ten more, and the field is a field again."],
			"progress": ["The ledger column is not full yet."],
			"complete": ["Rest, old soldiers. And thank you, new one."]}},
	{"id": "sq_wheatmere_mice", "kind": "side", "village": "wheatmere",
		"title": "The Granary Thieves", "giver": "Miller Odda of Wheatmere",
		"giver_pos": POS_WHEATMERE + Vector3(3, 0, -2), "prereq": "mq02_road_of_wheat",
		"story": "Something with quick feet is raiding the granary sacks. Odda suspects foxes; the foxes, presumably, suspect nothing.",
		"objectives": [{"type": "kill", "target": "fox", "count": 3,
			"label": "Chase off the foxes raiding the granary", "pos": POS_WHEATMERE + Vector3(-18, 0, -12)}],
		"rewards": {"gold": 70, "xp": 100, "items": {"bread_loaf": 3},
			"reputation": {"wheatmere": 15}},
		"dialogue": {"offer": ["Three foxes, three torn sacks. Do the arithmetic with your sword."],
			"progress": ["Quick feet, climber. Quicker sword."],
			"complete": ["Granary sealed, sacks whole. Take bread — you have earned the crust."]}},
	{"id": "sq_wheatmere_sails", "kind": "side", "village": "wheatmere",
		"title": "Old Mother Grain", "giver": "Miller Odda of Wheatmere",
		"giver_pos": POS_WHEATMERE + Vector3(3, 0, -2), "prereq": "mq03_wheat_reaper",
		"story": "Old Mother Grain's sails have never stopped turning — but her axle is wearing thin, and even legends need maintenance.",
		"objectives": [{"type": "collect", "target": "pine_wood", "count": 5,
			"label": "Bring pine wood for the windmill axle", "pos": POS_PINEHOLLOW}],
		"rewards": {"gold": 110, "xp": 150, "items": {"wheat_sheaf": 4},
			"reputation": {"wheatmere": 20}},
		"dialogue": {"offer": ["Five good pine beams. She has ground our flour since before memory; we can carry a little wood."],
			"progress": ["Hear her creak? That is her asking."],
			"complete": ["Listen — smooth as a song again. She will outlive us all, bless her."]}},
	{"id": "sq_pinehollow_resin", "kind": "side", "village": "pinehollow",
		"title": "Resin and Respect", "giver": "Woodcutter Sella of Pinehollow",
		"giver_pos": POS_PINEHOLLOW + Vector3(-3, 0, 4), "prereq": "mq04_hollow_pine",
		"story": "No Pinehollow axe may touch the Hollow Pine — but its fallen resin is a gift, and gifts are gathered, not taken.",
		"objectives": [{"type": "collect", "target": "pine_resin", "count": 6,
			"label": "Gather fallen pine resin around the Hollow Pine", "pos": POS_PINEHOLLOW}],
		"rewards": {"gold": 80, "xp": 120, "items": {"elixir_swift": 1},
			"reputation": {"pinehollow": 15}},
		"dialogue": {"offer": ["Only what the tree has let fall. Six measures. The tree notices these things."],
			"progress": ["Gently. It is older than the kingdom."],
			"complete": ["The branches did not so much as creak. It approves of you."]}},
	{"id": "sq_pinehollow_boars", "kind": "side", "village": "pinehollow",
		"title": "Root and Tusk", "giver": "Woodcutter Sella of Pinehollow",
		"giver_pos": POS_PINEHOLLOW + Vector3(-3, 0, 4), "prereq": "mq05_ghost_of_pinehollow",
		"story": "Boars are rooting up the Hollow Pine's seedlings. The forest can spare boars; it cannot spare its future.",
		"objectives": [{"type": "kill", "target": "boar", "count": 4,
			"label": "Cull the boars rooting up the seedlings", "pos": POS_PINEHOLLOW + Vector3(30, 0, 22)}],
		"rewards": {"gold": 95, "xp": 140, "items": {"raw_meat": 3},
			"reputation": {"pinehollow": 15}},
		"dialogue": {"offer": ["Four boars. The seedlings get a chance; the village gets dinner."],
			"progress": ["Mind the tusks. They mind you."],
			"complete": ["Seedlings safe, pots full. The forest provides, with a little help."]}},
	{"id": "sq_millbrook_herbs", "kind": "side", "village": "millbrook",
		"title": "Sunpetal for the Millers", "giver": "Millwright Bram of Millbrook",
		"giver_pos": POS_MILLBROOK + Vector3(4, 0, 3), "prereq": "mq06_wheel_that_never_sleeps",
		"story": "Mill work is hard on hands and backs. Sunpetal salve is the millers' only medicine, and the riverbank patch is picked bare.",
		"objectives": [{"type": "collect", "target": "sunpetal_herb", "count": 5,
			"label": "Gather sunpetal herbs along the sky-river", "pos": POS_MILLBROOK + Vector3(16, 0, -20)}],
		"rewards": {"gold": 85, "xp": 125, "items": {"hp_potion": 2},
			"reputation": {"millbrook": 15}},
		"dialogue": {"offer": ["Five sunpetals. The wheel does not stop for sore hands, so we salve them."],
			"progress": ["Yellow flowers, riverbank. You cannot miss them. Probably."],
			"complete": ["Salve for a month. The millers will toast you in river water."]}},
	{"id": "sq_millbrook_bridge", "kind": "side", "village": "millbrook",
		"title": "The Bridge Remembers", "giver": "Millwright Bram of Millbrook",
		"giver_pos": POS_MILLBROOK + Vector3(4, 0, 3), "prereq": "mq07_cindermaw",
		"story": "The arched bridge is older than the houses. Bram wants its scorched stones replaced before the next miller crosses with a full cart.",
		"objectives": [{"type": "collect", "target": "skyiron_ore", "count": 4,
			"label": "Bring skyiron ore for bridge braces", "pos": POS_MILLBROOK + Vector3(-20, 0, -14)}],
		"rewards": {"gold": 130, "xp": 170, "items": {"rune_teal": 1},
			"reputation": {"millbrook": 20}},
		"dialogue": {"offer": ["Four measures of skyiron. The bridge held against fire; help it hold against time."],
			"progress": ["Carts cross daily, climber. Daily."],
			"complete": ["Braced and true. The bridge will outlive the houses again."]}},
	{"id": "sq_aurelion_guard", "kind": "side", "village": "aurelion",
		"title": "The Empty Throne's Guard", "giver": "Captain Yseult of Aurelion",
		"giver_pos": POS_AURELION + Vector3(0, 0, 10), "prereq": "mq08_gilded_throne",
		"story": "The Gilded Throne stands empty, but the guard still drills at dawn. Yseult tests every climber who would stand near it.",
		"objectives": [{"type": "kill", "target": "goblin", "count": 6,
			"label": "Clear goblins from the palace road", "pos": Vector3(-138, 0, -338)}],
		"rewards": {"gold": 160, "xp": 210, "items": {"mp_potion": 2},
			"reputation": {"aurelion": 20}},
		"dialogue": {"offer": ["Goblins on the palace road. Undignified. Correct it."],
			"progress": ["The guard is watching, climber. So is the throne."],
			"complete": ["Clean road, steady hand. The guard salutes you — that is rarer than gold."]}},
	{"id": "sq_aurelion_spire", "kind": "side", "village": "aurelion",
		"title": "Stonewing's Perch", "giver": "Captain Yseult of Aurelion",
		"giver_pos": POS_AURELION + Vector3(0, 0, 10), "prereq": "mq09_oathbreaker",
		"story": "Stonewing guarded Aurelion's spire so long the stone forgot he was alive. Yseult would like the spire to be merely stone again.",
		"objectives": [{"type": "kill", "target": "gargoyle", "count": 1,
			"label": "Defeat Stonewing, the Gargoyle of the Spire", "pos": Vector3(-398, 0, 300)}],
		"rewards": {"gold": 280, "xp": 380, "items": {"rune_crystal": 1},
			"reputation": {"aurelion": 30}},
		"dialogue": {"offer": ["Stonewing wakes when bells ring. We have stopped ringing them. That ends today."],
			"progress": ["South-east of the palace. Mind the wings."],
			"complete": ["Bells at dawn tomorrow, for the first time in years. Hear that, climber? That is yours."]}},
	# ---- Branch follow-ups (Lane T2): unlocked by story choices ----------
	# requires_flag is set by scripts/story.gd CHOICES; locked until the
	# choice is made (see bind_story). rewards.faction moves faction
	# standing in story.gd; rewards.reputation stays village goodwill.
	{"id": "sq_branch_camp_bread", "kind": "side", "village": "wheatmere",
		"title": "Bread for the Ash Camp", "giver": "Miller Odda of Wheatmere",
		"giver_pos": POS_WHEATMERE + Vector3(3, 0, -2),
		"prereq": "mq03_wheat_reaper", "requires_flag": "ghorza_camp_spared",
		"story": "You spared Ghorza's followers. Now they need seed wheat and a reason to stay — Odda will provide both if you carry the first sacks yourself.",
		"objectives": [
			{"type": "collect", "target": "wheat_sheaf", "count": 6,
				"label": "Gather seed wheat for the ash camp", "pos": POS_WHEATMERE + Vector3(-14, 0, 10)},
			{"type": "visit", "target": "ash_camp", "count": 1, "radius": 30.0,
				"label": "Carry the seed to Ghorza's old camp", "pos": Vector3(168, 0, 182)}],
		"rewards": {"gold": 90, "xp": 150, "items": {"bread_loaf": 2},
			"reputation": {"wheatmere": 15}, "faction": {"harvest_union": 8}},
		"dialogue": {"offer": ["Seed wheat, six sheaves. Carry it to the camp yourself — mercy should have a face."],
			"progress": ["South-west, where the ash was. It is mostly mud and hope now."],
			"complete": ["They planted before you were out of sight. Hands, not ashes. The Union remembers."]}},
	{"id": "sq_branch_ash_fence", "kind": "side", "village": "wheatmere",
		"title": "A Fence Over Ashes", "giver": "Miller Odda of Wheatmere",
		"giver_pos": POS_WHEATMERE + Vector3(3, 0, -2),
		"prereq": "mq03_wheat_reaper", "requires_flag": "ghorza_stores_burned",
		"story": "The camp stores are ash. Odda wants a fence and a watch-post where they stood, so the wheat road never needs burning again.",
		"objectives": [
			{"type": "collect", "target": "pine_wood", "count": 5,
				"label": "Bring pine wood for the watch-post fence", "pos": POS_PINEHOLLOW},
			{"type": "visit", "target": "ash_camp", "count": 1, "radius": 30.0,
				"label": "Raise the fence over the burned camp", "pos": Vector3(168, 0, 182)}],
		"rewards": {"gold": 120, "xp": 150, "items": {},
			"reputation": {"wheatmere": 12},
			"faction": {"harvest_union": 5, "ledger_circle": 5}},
		"dialogue": {"offer": ["Five pine beams. A fence says 'we watch' better than ash says 'we burned'."],
			"progress": ["Pinehollow wood, ash-camp ground. Mind the smell."],
			"complete": ["Fence up, post manned. The road is watched, not haunted. Good enough."]}},
	{"id": "sq_branch_ghost_arrows", "kind": "side", "village": "pinehollow",
		"title": "The Ghost's Arrows", "giver": "Woodcutter Sella of Pinehollow",
		"giver_pos": POS_PINEHOLLOW + Vector3(-3, 0, 4),
		"prereq": "mq05_ghost_of_pinehollow", "requires_flag": "thistledown_spared",
		"story": "Thistledown guards the Hollow Pine's roots openly now — and has marked a goblin pack moving on the seedlings. Sella wants you beside the Ghost this time.",
		"objectives": [
			{"type": "kill", "target": "goblin", "count": 6,
				"label": "Clear the goblins Thistledown marked", "pos": Vector3(-138, 0, -338)}],
		"rewards": {"gold": 110, "xp": 170, "items": {"elixir_swift": 1},
			"reputation": {"pinehollow": 18}, "faction": {"pine_wardens": 8}},
		"dialogue": {"offer": ["Six goblins, marked with white fletching. Fight beside the Ghost, climber. It changes a person."],
			"progress": ["Follow the white arrows. They are warnings for them, directions for you."],
			"complete": ["The seedlings stand, the Ghost bows to you. The Wardens saw. They always see."]}},
	{"id": "sq_branch_empty_perch", "kind": "side", "village": "pinehollow",
		"title": "The Empty Perch", "giver": "Woodcutter Sella of Pinehollow",
		"giver_pos": POS_PINEHOLLOW + Vector3(-3, 0, 4),
		"prereq": "mq05_ghost_of_pinehollow", "requires_flag": "thistledown_exiled",
		"story": "With Thistledown exiled, poachers test the Hollow Pine's roots. Sella needs resin traps and a Warden patrol where the Ghost used to watch.",
		"objectives": [
			{"type": "collect", "target": "pine_resin", "count": 5,
				"label": "Gather resin for root traps", "pos": POS_PINEHOLLOW},
			{"type": "kill", "target": "wolf", "count": 3,
				"label": "Drive wolves from the unguarded roots", "pos": POS_PINEHOLLOW + Vector3(24, 0, -18)}],
		"rewards": {"gold": 115, "xp": 160, "items": {"hp_potion": 1},
			"reputation": {"pinehollow": 14}, "faction": {"pine_wardens": 5}},
		"dialogue": {"offer": ["Resin for traps, wolves off the roots. This is the work the Ghost did unseen. Now it is seen."],
			"progress": ["The perch is empty, climber. Fill the gap."],
			"complete": ["Traps set, roots safe — for now. Exile has a price and we are paying it in shifts."]}},
	{"id": "sq_branch_steam_millbrook", "kind": "side", "village": "millbrook",
		"title": "Steam Over Millbrook", "giver": "Millwright Bram of Millbrook",
		"giver_pos": POS_MILLBROOK + Vector3(4, 0, 3),
		"prereq": "mq07_cindermaw", "requires_flag": "cindermaw_quenched",
		"story": "The quenched heart steamed the riverbank bare. Bram wants sunpetal replanted along the scorched stones before the millers' salve patch is lost.",
		"objectives": [
			{"type": "collect", "target": "sunpetal_herb", "count": 6,
				"label": "Gather sunpetal to replant the riverbank", "pos": POS_MILLBROOK + Vector3(16, 0, -20)}],
		"rewards": {"gold": 95, "xp": 150, "items": {"hp_potion": 2},
			"reputation": {"millbrook": 16}, "faction": {"harvest_union": 8}},
		"dialogue": {"offer": ["Six sunpetals, into the steamed stones. Yellow flowers where fire was — that is a miller's poem."],
			"progress": ["Riverbank, climber. The stones are cool now. Mostly."],
			"complete": ["Look at that — gold on grey. The brook approves. So do I."]}},
	{"id": "sq_branch_ember_shards", "kind": "side", "village": "millbrook",
		"title": "Ember Shards, Honest Braces", "giver": "Millwright Bram of Millbrook",
		"giver_pos": POS_MILLBROOK + Vector3(4, 0, 3),
		"prereq": "mq07_cindermaw", "requires_flag": "cindermaw_shattered",
		"story": "Cindermaw's heart is shards in a sack. Bram will trade them for skyiron and brace the bridge with the proceeds — but the last shards still smoulder in the stones.",
		"objectives": [
			{"type": "collect", "target": "skyiron_ore", "count": 4,
				"label": "Mine skyiron to trade against the shards", "pos": POS_MILLBROOK + Vector3(-20, 0, -14)},
			{"type": "visit", "target": "cindermaw_stones", "count": 1, "radius": 26.0,
				"label": "Gather the last smouldering shards", "pos": Vector3(308, 0, -248)}],
		"rewards": {"gold": 140, "xp": 160, "items": {"rune_ember": 1},
			"reputation": {"millbrook": 14},
			"faction": {"harvest_union": 5, "aurelion_guard": 4}},
		"dialogue": {"offer": ["Skyiron for the trade, and the last shards from the stones. Gloves, climber. Thick ones."],
			"progress": ["Hear that hiss? Smaller now. Finish it."],
			"complete": ["Shards sold, braces bought. Ugly money, beautiful bridge. As promised."]}},
	{"id": "sq_branch_shards_of_whisper", "kind": "side", "village": "aurelion",
		"title": "Shards of the Whisper", "giver": "Captain Yseult of Aurelion",
		"giver_pos": POS_AURELION + Vector3(0, 0, 10),
		"prereq": "mq09_oathbreaker", "requires_flag": "blade_destroyed",
		"story": "The whispering blade is broken, but its shards still murmur in the palace grass. Yseult wants every piece gathered and sealed in the guard vault.",
		"objectives": [
			{"type": "kill", "target": "skeleton", "count": 6,
				"label": "Clear the old garrison drawn to the shards", "pos": Vector3(-430, 0, 352)},
			{"type": "visit", "target": "aurelion", "count": 1, "radius": 60.0,
				"label": "Seal the shards in the guard vault", "pos": POS_AURELION}],
		"rewards": {"gold": 180, "xp": 240, "items": {"mp_potion": 2},
			"reputation": {"aurelion": 20},
			"faction": {"aurelion_guard": 10, "ledger_circle": 4}},
		"dialogue": {"offer": ["Six of the old garrison came for the murmuring. End them, gather every shard, seal the vault."],
			"progress": ["If a shard speaks your name, climber, drop it and use tongs."],
			"complete": ["Vault sealed. Silence, at last, with a lock on it. The Guard salutes you."]}},
	{"id": "sq_branch_blade_hungers", "kind": "side", "village": "aurelion",
		"title": "The Blade That Hungers", "giver": "Captain Yseult of Aurelion",
		"giver_pos": POS_AURELION + Vector3(0, 0, 10),
		"prereq": "mq09_oathbreaker", "requires_flag": "blade_kept",
		"story": "You kept the whispering blade. It hungers, and Yseult would rather it fed on the old garrison under guard watch than on anything else. Prove you master it.",
		"objectives": [
			{"type": "kill", "target": "skeleton", "count": 10,
				"label": "Feed the blade on skeletons — under watch", "pos": Vector3(0, 0, -30)}],
		"rewards": {"gold": 60, "xp": 260, "items": {"elixir_might": 1},
			"reputation": {"aurelion": 8}, "faction": {"aurelion_guard": 6}},
		"dialogue": {"offer": ["Ten skeletons, town field, my guards watching. Show me the blade serves you — not the reverse."],
			"progress": ["The whispering is louder, climber. So is my attention."],
			"complete": ["Ten down, and you still answer to your own name. The Guard stands down — for now."]}},
	# ---- Bounty board pool (rotating, repeatable) --------------------------
	{"id": "bounty_vespera", "kind": "bounty", "repeatable": true,
		"title": "Bounty: Vespera, the Grave-Caller", "giver": "Emberfall Bounty Board",
		"giver_pos": POS_EMBERFALL + Vector3(-4, 0, 6), "prereq": "mq01_first_embers",
		"story": "Vespera collects the names of fallen climbers and calls them back to fight. The board pays for her silence.",
		"objectives": [{"type": "kill", "target": "necromancer", "count": 1,
			"label": "Defeat Vespera, the Grave-Caller", "pos": Vector3(215, 0, 128)}],
		"rewards": {"gold": 300, "xp": 300, "items": {}, "reputation": {"emberfall": 10}},
		"dialogue": {"offer": ["WANTED: Vespera. Dead, and staying that way."],
			"progress": ["The board does not pay for almost."],
			"complete": ["Claim paid. The names she stole rest easier tonight."]}},
	{"id": "bounty_ragnok", "kind": "bounty", "repeatable": true,
		"title": "Bounty: Ragnok, Kobold Lord of the Gate", "giver": "Emberfall Bounty Board",
		"giver_pos": POS_EMBERFALL + Vector3(-4, 0, 6), "prereq": "mq01_first_embers",
		"story": "Ragnok seized the old gatehouse and charges climbers a toll in blood.",
		"objectives": [{"type": "kill", "target": "kobold_lord", "count": 1,
			"label": "Defeat Ragnok at the gatehouse", "pos": Vector3(24, 0, -52)}],
		"rewards": {"gold": 260, "xp": 280, "items": {}, "reputation": {"emberfall": 10}},
		"dialogue": {"offer": ["WANTED: Ragnok. The toll ends with him."],
			"progress": ["Gatehouse, north of town."],
			"complete": ["Claim paid. The gate road is free again."]}},
	{"id": "bounty_morvain", "kind": "bounty", "repeatable": true,
		"title": "Bounty: Morvain, the Scythe Reaper", "giver": "Emberfall Bounty Board",
		"giver_pos": POS_EMBERFALL + Vector3(-4, 0, 6), "prereq": "mq03_wheat_reaper",
		"story": "Morvain harvests the names Vespera calls, one swing at a time.",
		"objectives": [{"type": "kill", "target": "reaper", "count": 1,
			"label": "Defeat Morvain, the Scythe Reaper", "pos": Vector3(-150, 0, 210)}],
		"rewards": {"gold": 320, "xp": 330, "items": {}, "reputation": {"emberfall": 10}},
		"dialogue": {"offer": ["WANTED: Morvain. Bring proof, not excuses."],
			"progress": ["West fields. Watch the scythe's arc."],
			"complete": ["Claim paid. The harvest is ours again."]}},
	{"id": "bounty_judge", "kind": "bounty", "repeatable": true,
		"title": "Bounty: The Hollow Judge", "giver": "Emberfall Bounty Board",
		"giver_pos": POS_EMBERFALL + Vector3(-4, 0, 6), "prereq": "mq03_wheat_reaper",
		"story": "The Hollow Judge appears where climbers break the kingdom's oldest laws.",
		"objectives": [{"type": "kill", "target": "skull_mask", "count": 1,
			"label": "Defeat the Hollow Judge", "pos": Vector3(150, 0, -150)}],
		"rewards": {"gold": 300, "xp": 320, "items": {}, "reputation": {"emberfall": 10}},
		"dialogue": {"offer": ["WANTED: The Hollow Judge. Verdict: guilty."],
			"progress": ["East wilds. Red eyes, no mercy."],
			"complete": ["Claim paid. Court adjourned."]}},
	{"id": "bounty_terragor", "kind": "bounty", "repeatable": true,
		"title": "Bounty: Terragor, the Elemental Golem", "giver": "Emberfall Bounty Board",
		"giver_pos": POS_EMBERFALL + Vector3(-4, 0, 6), "prereq": "mq05_ghost_of_pinehollow",
		"story": "Terragor is a piece of the castle itself, woken by a century of climbing.",
		"objectives": [{"type": "kill", "target": "golem", "count": 1,
			"label": "Defeat Terragor, the Elemental Golem", "pos": Vector3(-330, 0, 60)}],
		"rewards": {"gold": 380, "xp": 400, "items": {"skyiron_ore": 2},
			"reputation": {"emberfall": 10}},
		"dialogue": {"offer": ["WANTED: Terragor. Bring a big sword."],
			"progress": ["Far west. The ground shakes before you see him."],
			"complete": ["Claim paid. The castle sleeps a little deeper."]}},
	{"id": "bounty_vexalia", "kind": "bounty", "repeatable": true,
		"title": "Bounty: Lady Vexalia, the Purple Arcane", "giver": "Emberfall Bounty Board",
		"giver_pos": POS_EMBERFALL + Vector3(-4, 0, 6), "prereq": "mq05_ghost_of_pinehollow",
		"story": "Vexalia collects climbers' shadows to stitch her ever-growing cloak.",
		"objectives": [{"type": "kill", "target": "arcane_lady", "count": 1,
			"label": "Defeat Lady Vexalia", "pos": Vector3(520, 0, 96)}],
		"rewards": {"gold": 360, "xp": 390, "items": {}, "reputation": {"emberfall": 10}},
		"dialogue": {"offer": ["WANTED: Lady Vexalia. Keep your shadow."],
			"progress": ["By the ruined tower, far east."],
			"complete": ["Claim paid. Shadows returned to their owners."]}},
	{"id": "bounty_morgath", "kind": "bounty", "repeatable": true,
		"title": "Bounty: Morgath, the Orc Brute", "giver": "Emberfall Bounty Board",
		"giver_pos": POS_EMBERFALL + Vector3(-4, 0, 6), "prereq": "mq04_hollow_pine",
		"story": "Morgath leads the goblin packs that raid the forest clearings.",
		"objectives": [{"type": "kill", "target": "orc_brute", "count": 1,
			"label": "Defeat Morgath, the Orc Brute", "pos": Vector3(-120, 0, -320)}],
		"rewards": {"gold": 340, "xp": 360, "items": {}, "reputation": {"emberfall": 10}},
		"dialogue": {"offer": ["WANTED: Morgath. The packs scatter without him."],
			"progress": ["South forest clearings."],
			"complete": ["Claim paid. The clearings are quiet."]}},
	{"id": "bounty_frostmere", "kind": "bounty", "repeatable": true,
		"title": "Bounty: Frostmere, the Ice Lich", "giver": "Emberfall Bounty Board",
		"giver_pos": POS_EMBERFALL + Vector3(-4, 0, 6), "prereq": "mq07_cindermaw",
		"story": "Frostmere froze his own heart to stop it breaking a second time.",
		"objectives": [{"type": "kill", "target": "ice_lich", "count": 1,
			"label": "Defeat Frostmere, the Ice Lich", "pos": Vector3(620, 0, -280)}],
		"rewards": {"gold": 400, "xp": 420, "items": {"rune_crystal": 1},
			"reputation": {"emberfall": 10}},
		"dialogue": {"offer": ["WANTED: Frostmere. Dress warm."],
			"progress": ["The ruined city, far east."],
			"complete": ["Claim paid. Somewhere, a heart thaws."]}},
	{"id": "bounty_elderbark", "kind": "bounty", "repeatable": true,
		"title": "Bounty: Elderbark, the Giant Tree-Ent", "giver": "Emberfall Bounty Board",
		"giver_pos": POS_EMBERFALL + Vector3(-4, 0, 6), "prereq": "mq07_cindermaw",
		"story": "Elderbark slept beside the World-Tree for a thousand years. He is awake now, and angry.",
		"objectives": [{"type": "kill", "target": "tree_ent", "count": 1,
			"label": "Defeat Elderbark", "pos": Vector3(138, 0, -398)}],
		"rewards": {"gold": 420, "xp": 450, "items": {"pine_wood": 4},
			"reputation": {"emberfall": 10}},
		"dialogue": {"offer": ["WANTED: Elderbark. Pinehollow has been consulted. Reluctantly."],
			"progress": ["By the World-Tree, far south."],
			"complete": ["Claim paid. The World-Tree keeps its ribbons."]}},
	{"id": "bounty_wolves", "kind": "bounty", "repeatable": true,
		"title": "Bounty: Wolf Pack of the Pine Road", "giver": "Emberfall Bounty Board",
		"giver_pos": POS_EMBERFALL + Vector3(-4, 0, 6), "prereq": "mq01_first_embers",
		"story": "A wolf pack has learned the Pinehollow road. Unlearn them.",
		"objectives": [{"type": "kill", "target": "wolf", "count": 6,
			"label": "Cull wolves on the pine road", "pos": POS_PINEHOLLOW + Vector3(40, 0, -30)}],
		"rewards": {"gold": 140, "xp": 160, "items": {}, "reputation": {"pinehollow": 10}},
		"dialogue": {"offer": ["WANTED: six wolves' worth of quiet road."],
			"progress": ["They hunt in packs. So should you."],
			"complete": ["Claim paid. The road breathes again."]}},
	{"id": "bounty_boars", "kind": "bounty", "repeatable": true,
		"title": "Bounty: Boars in the Wheat", "giver": "Emberfall Bounty Board",
		"giver_pos": POS_EMBERFALL + Vector3(-4, 0, 6), "prereq": "mq02_road_of_wheat",
		"story": "Boars are trampling Wheatmere's outer fields faster than Odda can replant.",
		"objectives": [{"type": "kill", "target": "boar", "count": 5,
			"label": "Cull boars in the outer wheat fields", "pos": POS_WHEATMERE + Vector3(34, 0, 26)}],
		"rewards": {"gold": 130, "xp": 150, "items": {"raw_meat": 2},
			"reputation": {"wheatmere": 10}},
		"dialogue": {"offer": ["WANTED: five boars, out of the wheat."],
			"progress": ["Outer fields, east of Wheatmere."],
			"complete": ["Claim paid. Odda sends her regards and a ham."]}},
	{"id": "bounty_goblins", "kind": "bounty", "repeatable": true,
		"title": "Bounty: Goblin Clearing", "giver": "Emberfall Bounty Board",
		"giver_pos": POS_EMBERFALL + Vector3(-4, 0, 6), "prereq": "mq01_first_embers",
		"story": "Goblin packs raid the forest clearings south of Emberfall.",
		"objectives": [{"type": "kill", "target": "goblin", "count": 8,
			"label": "Clear goblins from the forest clearings", "pos": Vector3(-138, 0, -338)}],
		"rewards": {"gold": 150, "xp": 180, "items": {}, "reputation": {"emberfall": 10}},
		"dialogue": {"offer": ["WANTED: eight goblins, fewer raids."],
			"progress": ["South clearings. Small, fast, rude."],
			"complete": ["Claim paid. The clearings are ours."]}},
]

var _state: Dictionary = {}  # quest_id -> {state, progress: Array[int], completions: int}
var reputation: Dictionary = {"emberfall": 0, "wheatmere": 0, "pinehollow": 0,
	"millbrook": 0, "aurelion": 0}
var current_day: int = 1  # coordinator sets from its day counter; drives bounty rotation
var bounty_refresh_count: int = 0  # refresh_bounty_board() calls (saved)
var _story: Variant = null  # BBStory (duck-typed), see bind_story()
var _tod := 0.35  # last time_of_day from coordinator (NPC schedules)


## Bind the story system (flags/factions/NPC schedules). Refreshes locks
## so branch quests whose flag is already set become available.
func bind_story(story: Variant) -> void:
	_story = story
	_refresh_locked()


## Coordinator feeds time_of_day so markers/tracker follow NPC schedules.
func set_time_of_day(tod: float) -> void:
	_tod = fposmod(tod, 1.0)


func _flag_met(def: Dictionary) -> bool:
	var required := str(def.get("requires_flag", ""))
	if required != "" and (_story == null or not _story.has_flag(required)):
		return false
	var blocked := str(def.get("blocked_by_flag", ""))
	if blocked != "" and _story != null and _story.has_flag(blocked):
		return false
	for faction_id in def.get("faction_req", {}):
		if _story == null or _story.faction_rep_of(faction_id) \
				< int(def.faction_req[faction_id]):
			return false
	return true


func _init() -> void:
	for def in all_quests():
		_state[def.id] = {"state": STATE_LOCKED, "progress": _zero_progress(def),
			"completions": 0}
	_refresh_locked()


static func _zero_progress(def: Dictionary) -> Array:
	var out: Array = []
	for _obj in def.objectives:
		out.append(0)
	return out


static var _all_quests_cache: Array = []


## Every quest def: core table + Lane N2 content pack (12 side quests,
## 3 mini-boss bounties). Cached; duplicate ids keep the first def.
static func all_quests() -> Array:
	if _all_quests_cache.is_empty():
		var seen: Dictionary = {}
		for def in QUESTS_CORE + ContentPack.SIDE_QUESTS + ContentPack.BOUNTIES \
				+ FloorZones.QUESTS:
			if seen.has(def.id):
				continue
			seen[def.id] = true
			_all_quests_cache.append(def)
	return _all_quests_cache


static func all_defs() -> Array:
	return all_quests()


## Data self-check (tests): duplicate ids, dangling prereqs, bad
## objectives/rewards across core + content-pack quests. [] means clean.
static func validate_quests() -> Array:
	var errors: Array = []
	var ids: Dictionary = {}
	for def in all_quests():
		if ids.has(def.id):
			errors.append("duplicate quest id: %s" % def.id)
		ids[def.id] = true
	for def in all_quests():
		var prereq: String = def.get("prereq", "")
		if prereq != "" and not ids.has(prereq):
			errors.append("quest %s prereq %s unknown" % [def.id, prereq])
		if def.objectives.is_empty():
			errors.append("quest %s has no objectives" % def.id)
		for obj in def.objectives:
			if obj.type not in ["kill", "collect", "visit", "talk"]:
				errors.append("quest %s bad objective type %s" % [def.id, obj.type])
			if int(obj.count) < 1:
				errors.append("quest %s objective count < 1" % def.id)
		if int(def.rewards.get("gold", 0)) < 0 or int(def.rewards.get("xp", 0)) < 0:
			errors.append("quest %s negative reward" % def.id)
		for key in ["title", "giver", "story", "dialogue"]:
			if not def.has(key):
				errors.append("quest %s missing %s" % [def.id, key])
		for key in ["requires_flag", "blocked_by_flag"]:
			if def.has(key) and str(def[key]) == "":
				errors.append("quest %s empty %s" % [def.id, key])
		for faction_id in def.rewards.get("faction", {}):
			if int(def.rewards.faction[faction_id]) == 0:
				errors.append("quest %s zero faction reward %s"
					% [def.id, faction_id])
	return errors


static func quest_def(quest_id: String) -> Dictionary:
	for def in all_quests():
		if def.id == quest_id:
			return def
	return {}


func state_of(quest_id: String) -> String:
	if not _state.has(quest_id):
		return STATE_LOCKED
	_refresh_locked()
	return _state[quest_id].state


func _refresh_locked() -> void:
	for def in all_quests():
		var entry: Dictionary = _state[def.id]
		if entry.state == STATE_LOCKED:
			var prereq: String = def.get("prereq", "")
			if (prereq == "" or (_state.has(prereq)
					and _state[prereq].state == STATE_TURNED_IN)) \
					and _flag_met(def):
				entry.state = STATE_AVAILABLE


## Bounties on today's board: 3 rotating picks from the pool, deterministic
## per day so every client / save sees the same board.
func bounty_board(day: int = -1) -> Array:
	var d: int = current_day if day < 0 else day
	var pool: Array = []
	for def in all_quests():
		if def.kind == "bounty":
			pool.append(def)
	var board: Array = []
	if pool.is_empty():
		return board
	var start: int = absi(d * 3) % pool.size()
	for i in mini(3, pool.size()):
		board.append(pool[(start + i) % pool.size()])
	return board


func is_on_board(quest_id: String) -> bool:
	for def in bounty_board():
		if def.id == quest_id:
			return true
	return false


func bounty_board_ids(day: int = -1) -> Array:
	var ids: Array = []
	for def in bounty_board(day):
		ids.append(def.id)
	return ids


## Refresh the bounty board: rotate the 3 posters to `day` (day < 0
## advances one day, for a daily-tick hook). Deterministic per day, so a
## refresh to the same day is a no-op board. Bounties already active or
## complete are never yanked — they stay turn-in-able off-board; only
## *accepting* requires a poster on today's board (see accept()).
## Returns the new board (array of defs) and emits bounty_board_refreshed.
func refresh_bounty_board(day: int = -1) -> Array:
	current_day = current_day + 1 if day < 0 else maxi(1, day)
	bounty_refresh_count += 1
	_refresh_locked()
	var board := bounty_board()
	bounty_board_refreshed.emit(current_day, bounty_board_ids())
	return board


func available_quests(kind: String = "") -> Array:
	_refresh_locked()
	var out: Array = []
	for def in all_quests():
		if kind != "" and def.kind != kind:
			continue
		if _state[def.id].state != STATE_AVAILABLE:
			continue
		if def.kind == "bounty" and not is_on_board(def.id):
			continue
		out.append(def)
	return out


func active_quests() -> Array:
	var out: Array = []
	for def in all_quests():
		if _state[def.id].state in [STATE_ACTIVE, STATE_COMPLETE]:
			out.append(def)
	return out


## Current main-chain quest (first not turned in), or {} when finished.
func current_main_quest() -> Dictionary:
	_refresh_locked()
	for def in all_quests():
		if def.kind == "main" and _state[def.id].state != STATE_TURNED_IN:
			return def
	return {}


func accept(quest_id: String) -> Dictionary:
	var def := quest_def(quest_id)
	if def.is_empty():
		return {"ok": false, "msg": "Unknown quest."}
	_refresh_locked()
	var entry: Dictionary = _state[quest_id]
	if entry.state != STATE_AVAILABLE:
		return {"ok": false, "msg": "%s is not available (%s)." % [def.title, entry.state]}
	if def.kind == "bounty" and not is_on_board(quest_id):
		return {"ok": false, "msg": "That bounty is not on today's board."}
	if not _flag_met(def):
		return {"ok": false,
			"msg": "%s is not open to you yet — your choices have not led here."
				% def.title}
	entry.state = STATE_ACTIVE
	entry.progress = _zero_progress(def)
	quest_accepted.emit(quest_id)
	return {"ok": true, "msg": "Quest accepted: %s" % def.title,
		"dialogue": def.dialogue.get("offer", [])}


func abandon(quest_id: String) -> Dictionary:
	var def := quest_def(quest_id)
	if def.is_empty() or def.kind == "main":
		return {"ok": false, "msg": "Main quests cannot be abandoned."}
	var entry: Dictionary = _state[quest_id]
	if entry.state not in [STATE_ACTIVE, STATE_COMPLETE]:
		return {"ok": false, "msg": "Quest is not active."}
	entry.state = STATE_AVAILABLE
	entry.progress = _zero_progress(def)
	return {"ok": true, "msg": "Abandoned: %s" % def.title}


## Core event feed. type: kill|collect|visit|talk. Returns event dicts:
## [{quest_id, event: "objective"|"complete", text}] for HUD/chat display.
func on_event(type: String, target: String, amount: int = 1) -> Array:
	var events: Array = []
	for def in all_quests():
		var entry: Dictionary = _state[def.id]
		if entry.state != STATE_ACTIVE:
			continue
		var changed := false
		for i in def.objectives.size():
			var obj: Dictionary = def.objectives[i]
			if obj.type == type and obj.target == target \
					and int(entry.progress[i]) < int(obj.count):
				entry.progress[i] = mini(int(obj.count),
					int(entry.progress[i]) + amount)
				changed = true
				var text := "%s: %s (%d/%d)" % [def.title, obj.label,
					int(entry.progress[i]), int(obj.count)]
				events.append({"quest_id": def.id, "event": "objective", "text": text})
				quest_objective.emit(def.id, text)
		if changed and _objectives_done(def, entry):
			entry.state = STATE_COMPLETE
			events.append({"quest_id": def.id, "event": "complete",
				"text": "%s complete — return to %s." % [def.title, def.giver]})
			quest_completed.emit(def.id)
	return events


func on_kill(target_id: String) -> Array:
	return on_event("kill", target_id, 1)


func on_collect(item_id: String, amount: int = 1) -> Array:
	return on_event("collect", item_id, amount)


func on_talk(npc_id: String) -> Array:
	return on_event("talk", npc_id, 1)


## Visit objectives complete by proximity; call ~1/sec with player position.
func check_visit(player_pos: Vector3) -> Array:
	var events: Array = []
	for def in all_quests():
		var entry: Dictionary = _state[def.id]
		if entry.state != STATE_ACTIVE:
			continue
		for i in def.objectives.size():
			var obj: Dictionary = def.objectives[i]
			if obj.type == "visit" and int(entry.progress[i]) < int(obj.count):
				var radius: float = float(obj.get("radius", 40.0))
				if player_pos.distance_to(obj.pos) <= radius:
					events.append_array(on_event("visit", obj.target, 1))
	return events


func _objectives_done(def: Dictionary, entry: Dictionary) -> bool:
	for i in def.objectives.size():
		if int(entry.progress[i]) < int(def.objectives[i].count):
			return false
	return true


## Turn in a completed quest. If inventory (item_id -> count) is passed,
## collect-objective items are consumed from it (and required to be present);
## reward items are added to it. Returns rewards for the coordinator to
## apply to gold/xp: {ok, gold, xp, items, reputation, dialogue, msg}.
func turn_in(quest_id: String, inventory: Variant = null) -> Dictionary:
	var def := quest_def(quest_id)
	if def.is_empty():
		return {"ok": false, "msg": "Unknown quest."}
	var entry: Dictionary = _state[quest_id]
	if entry.state != STATE_COMPLETE:
		return {"ok": false, "msg": "%s is not ready to turn in (%s)."
			% [def.title, entry.state]}
	var use_inventory: bool = inventory is Dictionary
	if use_inventory:
		for obj in def.objectives:
			if obj.type == "collect" \
					and int(inventory.get(obj.target, 0)) < int(obj.count):
				return {"ok": false,
					"msg": "You no longer carry the required %s." % obj.target}
		for obj in def.objectives:
			if obj.type == "collect":
				inventory[obj.target] = int(inventory[obj.target]) - int(obj.count)
	var rewards: Dictionary = def.rewards.duplicate(true)
	if use_inventory:
		for item_id in rewards.get("items", {}):
			inventory[item_id] = int(inventory.get(item_id, 0)) \
				+ int(rewards.items[item_id])
	for village in rewards.get("reputation", {}):
		reputation[village] = int(reputation.get(village, 0)) \
			+ int(rewards.reputation[village])
	# Lane T2: faction standing rewards + giver-faction gold bonus.
	var faction_notes: Array = []
	var base_gold := int(rewards.get("gold", 0))
	var bonus_gold := 0
	if _story != null:
		for faction_id in rewards.get("faction", {}):
			faction_notes.append_array(_story.add_faction(faction_id,
				int(rewards.faction[faction_id]), quest_id).notes)
		var giver_faction: String = _story.faction_of_giver(def.giver)
		var pct: int = _story.standing_bonus_pct(giver_faction)
		if pct != 0 and base_gold > 0:
			bonus_gold = int(round(base_gold * pct / 100.0))
			if bonus_gold != 0:
				faction_notes.append("%s standing %+d%% gold (%+d)"
					% [_story.faction_name(giver_faction), pct, bonus_gold])
	entry.completions = int(entry.completions) + 1
	if def.get("repeatable", false):
		entry.state = STATE_AVAILABLE
		entry.progress = _zero_progress(def)
	else:
		entry.state = STATE_TURNED_IN
	_refresh_locked()
	quest_turned_in.emit(quest_id, rewards)
	return {"ok": true, "gold": base_gold + bonus_gold,
		"base_gold": base_gold, "bonus_gold": bonus_gold,
		"xp": int(rewards.get("xp", 0)), "items": rewards.get("items", {}),
		"reputation": rewards.get("reputation", {}),
		"faction": rewards.get("faction", {}),
		"faction_notes": faction_notes,
		"dialogue": def.dialogue.get("complete", []),
		"msg": "%s turned in. +%d gold, +%d XP." % [def.title,
			base_gold + bonus_gold, int(rewards.get("xp", 0))]}


## Live giver position: named NPCs move on schedules (Lane T2), so the
## marker follows the body; the bounty board stays where it stands.
func giver_pos_live(def: Dictionary) -> Vector3:
	if _story != null:
		var npc_id: String = _story.npc_id_for_giver(def.giver)
		if npc_id != "":
			return _story.npc_pos(npc_id, _tod)
	return def.giver_pos


## Marker position for a quest: first unfinished objective, else the giver.
## Talk objectives point at the NPC's current scheduled position.
func objective_pos(quest_id: String) -> Vector3:
	var def := quest_def(quest_id)
	if def.is_empty():
		return Vector3.INF
	var entry: Dictionary = _state[quest_id]
	if entry.state == STATE_COMPLETE:
		return giver_pos_live(def)
	for i in def.objectives.size():
		if int(entry.progress[i]) < int(def.objectives[i].count):
			var obj: Dictionary = def.objectives[i]
			if obj.type == "talk" and _story != null \
					and not _story.npc_def(str(obj.target)).is_empty():
				return _story.npc_pos(str(obj.target), _tod)
			return obj.get("pos", giver_pos_live(def))
	return giver_pos_live(def)


## Label of the first unfinished objective ("" when none / unknown).
func current_objective_label(quest_id: String) -> String:
	var def := quest_def(quest_id)
	if def.is_empty() or not _state.has(quest_id):
		return ""
	var entry: Dictionary = _state[quest_id]
	for i in def.objectives.size():
		if int(entry.progress[i]) < int(def.objectives[i].count):
			return str(def.objectives[i].label)
	return ""


## Tracker lines for the HUD quest panel (main quest first, then side/bounty).
func tracker_lines(player_pos: Vector3, max_lines: int = 4) -> Array:
	_refresh_locked()
	var lines: Array = []
	var ordered: Array = []
	var main_def := current_main_quest()
	if not main_def.is_empty() \
			and _state[main_def.id].state in [STATE_AVAILABLE, STATE_ACTIVE, STATE_COMPLETE]:
		ordered.append(main_def)
	for def in active_quests():
		if def.kind != "main":
			ordered.append(def)
	for def in ordered:
		if lines.size() >= max_lines:
			break
		var entry: Dictionary = _state[def.id]
		var dist := int(player_pos.distance_to(objective_pos(def.id)))
		var asleep := ""
		if _story != null:
			var npc_id: String = _story.npc_id_for_giver(def.giver)
			if npc_id != "" and not _story.npc_available(npc_id, _tod):
				asleep = " · asleep until dawn"
		if entry.state == STATE_AVAILABLE:
			lines.append("◇ %s — speak to %s (%dm)%s"
				% [def.title, def.giver, dist, asleep])
		elif entry.state == STATE_COMPLETE:
			lines.append("◆ %s — return to %s (%dm)%s"
				% [def.title, def.giver, dist, asleep])
		else:
			for i in def.objectives.size():
				var obj: Dictionary = def.objectives[i]
				if int(entry.progress[i]) < int(obj.count):
					var suffix := "" if int(obj.count) <= 1 else \
						" (%d/%d)" % [int(entry.progress[i]), int(obj.count)]
					lines.append("◆ %s%s (%dm)" % [obj.label, suffix, dist])
					break
	return lines


func tracker_text(player_pos: Vector3, max_lines: int = 4) -> String:
	var lines := tracker_lines(player_pos, max_lines)
	return "\n".join(lines) if not lines.is_empty() else "No active quest."


## Quest-log rows for a J-screen: {id, title, kind, state, story, objectives
## (label + progress text), rewards_text, giver}.
func log_entries() -> Array:
	_refresh_locked()
	var out: Array = []
	for def in all_quests():
		var entry: Dictionary = _state[def.id]
		if entry.state == STATE_LOCKED:
			continue
		var objs: Array = []
		for i in def.objectives.size():
			var obj: Dictionary = def.objectives[i]
			objs.append("%s (%d/%d)" % [obj.label,
				int(entry.progress[i]), int(obj.count)])
		var rewards_text := "%d gold · %d XP" % [int(def.rewards.gold),
			int(def.rewards.xp)]
		if _story != null:
			for faction_id in def.rewards.get("faction", {}):
				rewards_text += " · %s %+d" % [
					_story.faction_name(faction_id),
					int(def.rewards.faction[faction_id])]
		var story_text: String = def.story
		if def.kind == "main" and def.has("chapter"):
			story_text = "Chapter %d — %s" % [int(def.chapter), def.story]
		elif str(def.get("requires_flag", "")) != "":
			story_text = "◆ A consequence of your choice. " + def.story
		out.append({"id": def.id, "title": def.title, "kind": def.kind,
			"state": entry.state, "story": story_text, "giver": def.giver,
			"chapter": int(def.get("chapter", 0)),
			"branch": str(def.get("requires_flag", "")) != "",
			"objectives": objs, "rewards_text": rewards_text})
	return out


func reputation_title(village: String) -> String:
	var rep := int(reputation.get(village, 0))
	if rep >= 150: return "Champion"
	if rep >= 100: return "Honoured"
	if rep >= 50: return "Trusted"
	if rep >= 20: return "Known"
	if rep > 0: return "Stranger no more"
	return "Unknown"


func to_dict() -> Dictionary:
	var quests_out: Dictionary = {}
	for quest_id in _state:
		var entry: Dictionary = _state[quest_id]
		quests_out[quest_id] = {"state": entry.state,
			"progress": entry.progress.duplicate(),
			"completions": int(entry.completions)}
	return {"quests": quests_out, "reputation": reputation.duplicate(),
		"current_day": current_day,
		"bounty_refresh_count": bounty_refresh_count}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	var saved: Dictionary = data.get("quests", {})
	for quest_id in saved:
		if not _state.has(quest_id):
			continue  # quest removed in a newer build: ignore, never crash
		var def := quest_def(quest_id)
		var entry: Dictionary = _state[quest_id]
		entry.state = str(saved[quest_id].get("state", STATE_LOCKED))
		var progress: Array = _zero_progress(def)
		var saved_progress: Array = saved[quest_id].get("progress", [])
		for i in mini(progress.size(), saved_progress.size()):
			progress[i] = clampi(int(saved_progress[i]), 0,
				int(def.objectives[i].count))
		entry.progress = progress
		entry.completions = int(saved[quest_id].get("completions", 0))
	var saved_rep: Dictionary = data.get("reputation", {})
	for village in saved_rep:
		reputation[village] = int(saved_rep[village])
	current_day = int(data.get("current_day", 1))
	bounty_refresh_count = int(data.get("bounty_refresh_count", 0))
	_refresh_locked()
