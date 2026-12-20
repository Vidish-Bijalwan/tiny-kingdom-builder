class_name BBStory
extends Node
## Bladebound story depth (night round 4, Lane T2): branching choices +
## story flags, faction reputation, named-NPC day/night schedules,
## dialogue trees (data + parchment UI) and main-chain chapter cards.
##
## Coordinator (main.gd) usage — targeted hooks only:
##   story = BBStoryRef.new(); add_child(story)
##   quests.bind_story(story)            # flag/faction gating + bonuses
##   story.spawn_named_npcs(self)        # Maren/Odda/Sella/Bram/Yseult bodies
##   story.dialogue_action.connect(_story_action)   # accept/turn_in/talk
##   story.choice_applied.connect(_story_choice)    # gold/xp/items rewards
##   # per frame: story.update_npcs(delta, time_of_day, player.position)
##   # villager wander: story.villager_schedule(villager, time_of_day)
##   # [E] on a quest giver: story.open_npc_dialogue(npc_id, quests, def, action)
##   # after a main-quest turn-in: story.present_choice(choice_id) if pending
##   # save/load: story.to_dict() / story.from_dict(state.story)
##
## Nothing here owns gold/xp/inventory: choice rewards and quest actions are
## emitted for the coordinator to apply, exactly like BBQuests.turn_in().

signal dialogue_action(action: String, payload: Dictionary)
signal choice_applied(choice_id: String, option_id: String, rewards: Dictionary)
signal dialogue_closed
signal faction_changed(faction_id: String, rep: int, tier: String)
signal flag_changed(flag: String, value: Variant)

const UiKitRef = preload("res://scripts/ui_kit.gd")
const SC = preload("res://scripts/scale_config.gd")
const Terrain = preload("res://scripts/terrain.gd")
const PerfRef = preload("res://scripts/perf_core.gd")

# ------------------------------------------------------------------ factions
## Four powers on Floor 1. Village reputation (quests.gd) is local goodwill;
## faction standing is political: it gates dialogue, pays a standing bonus
## on quest gold from that faction's givers, and rivals notice your friends.
const FACTIONS := {
	"ledger_circle": {
		"name": "The Ledger Circle", "home": "emberfall",
		"epithet": "Keepers of the climbers' ledger, Emberfall",
		"color": Color(0.85, 0.55, 0.20), "rival": "aurelion_guard",
		"creed": "Every climber is a line in the ledger. The Circle decides "
			+ "whose line is honoured, whose is crossed out, and who may "
			+ "claim a bounty in Emberfall's name."},
	"harvest_union": {
		"name": "The Harvest Union", "home": "wheatmere",
		"epithet": "Millers, farmers and wheelwrights of Wheatmere & Millbrook",
		"color": Color(0.82, 0.68, 0.25), "rival": "pine_wardens",
		"creed": "Wheatmere grows it, Millbrook grinds it, the Union moves "
			+ "it. Feed the floor and the floor feeds you — that is the "
			+ "whole of their law, and they enforce it with full granaries."},
	"pine_wardens": {
		"name": "The Pine Wardens", "home": "pinehollow",
		"epithet": "Woodcutters sworn to the Hollow Pine",
		"color": Color(0.35, 0.62, 0.38), "rival": "harvest_union",
		"creed": "No axe may touch the Hollow Pine. The Wardens take only "
			+ "what the forest lets fall, and they remember every traveller "
			+ "who does the same — and every one who does not."},
	"aurelion_guard": {
		"name": "The Aurelion Guard", "home": "aurelion",
		"epithet": "Sworn guard of the empty Gilded Throne",
		"color": Color(0.80, 0.68, 0.30), "rival": "ledger_circle",
		"creed": "The Queen climbed a century ago and left the throne "
			+ "empty. The Guard still drills at dawn, still salutes the "
			+ "empty seat, and still decides who may stand near it."},
}

## Standing tiers: [min_rep, title, quest-gold bonus % from faction givers]
const TIERS: Array = [
	[100, "Champion", 20], [80, "Honoured", 15], [50, "Trusted", 10],
	[20, "Known", 5], [0, "Neutral", 0], [-20, "Wary", -5],
	[-50, "Distrusted", -10], [-101, "Hostile", -20],
]

# ---------------------------------------------------------------------- NPCs
## Named quest givers get real bodies, nameplates and schedules. Positions
## match quests.gd giver_pos (work) so existing markers stay honest; home
## and plaza anchors are offsets inside the same villages (VILLAGE_DATA).
## Schedule blocks: [start time_of_day, activity, place, label].
## time_of_day: 0 midnight · 0.25 sunrise · 0.5 noon · 0.75 sunset.
const NPCS := {
	"elder_maren": {
		"name": "Elder Maren", "title": "Keeper of the Ledger",
		"village": "emberfall", "faction": "ledger_circle",
		"model": "res://assets/characters/Mage.glb",
		"work": Vector3(2, 0, 18), "home": Vector3(-9, 0, 31),
		"plaza": Vector3(0, 0, 14),
		"schedule": [
			[0.00, "sleep", "home", "asleep at home"],
			[0.26, "wake", "home", "breaking her fast"],
			[0.32, "work", "work", "keeping the ledger by the plaza"],
			[0.52, "midday", "plaza", "taking the midday air in the plaza"],
			[0.58, "work", "work", "keeping the ledger by the plaza"],
			[0.75, "evening", "plaza", "lighting the plaza lanterns"],
			[0.84, "rest", "home", "resting at home"],
			[0.90, "sleep", "home", "asleep at home"]]},
	"miller_odda": {
		"name": "Miller Odda", "title": "Master of Old Mother Grain",
		"village": "wheatmere", "faction": "harvest_union",
		"model": "res://assets/characters/Rogue.glb",
		"work": Vector3(198, 0, 153), "home": Vector3(187, 0, 167),
		"plaza": Vector3(195, 0, 157),
		"schedule": [
			[0.00, "sleep", "home", "asleep at home"],
			[0.26, "wake", "home", "breaking her fast"],
			[0.32, "work", "work", "milling under Old Mother Grain"],
			[0.52, "midday", "plaza", "sharing bread in the village centre"],
			[0.58, "work", "work", "milling under Old Mother Grain"],
			[0.75, "evening", "plaza", "watching the sails at dusk"],
			[0.84, "rest", "home", "resting at home"],
			[0.90, "sleep", "home", "asleep at home"]]},
	"woodcutter_sella": {
		"name": "Woodcutter Sella", "title": "First Axe of the Pine Wardens",
		"village": "pinehollow", "faction": "pine_wardens",
		"model": "res://assets/characters/Ranger.glb",
		"work": Vector3(-268, 0, -191), "home": Vector3(-277, 0, -206),
		"plaza": Vector3(-265, 0, -193),
		"schedule": [
			[0.00, "sleep", "home", "asleep at home"],
			[0.26, "wake", "home", "breaking her fast"],
			[0.32, "work", "work", "working the timber sledges"],
			[0.52, "midday", "plaza", "eating under the Hollow Pine"],
			[0.58, "work", "work", "working the timber sledges"],
			[0.75, "evening", "plaza", "listening to the pines at dusk"],
			[0.84, "rest", "home", "resting at home"],
			[0.90, "sleep", "home", "asleep at home"]]},
	"millwright_bram": {
		"name": "Millwright Bram", "title": "Keeper of the Wheel That Never Sleeps",
		"village": "millbrook", "faction": "harvest_union",
		"model": "res://assets/characters/Barbarian.glb",
		"work": Vector3(339, 0, -272), "home": Vector3(325, 0, -287),
		"plaza": Vector3(335, 0, -273),
		"schedule": [
			[0.00, "sleep", "home", "asleep at home"],
			[0.26, "wake", "home", "breaking his fast"],
			[0.32, "work", "work", "shouting at the great wheel"],
			[0.52, "midday", "plaza", "taking his midday meal by the bridge"],
			[0.58, "work", "work", "shouting at the great wheel"],
			[0.75, "evening", "plaza", "watching the sky-river at dusk"],
			[0.84, "rest", "home", "resting at home"],
			[0.90, "sleep", "home", "asleep at home"]]},
	"captain_yseult": {
		"name": "Captain Yseult", "title": "Captain of the Aurelion Guard",
		"village": "aurelion", "faction": "aurelion_guard",
		"model": "res://assets/characters/Knight.glb",
		"work": Vector3(-430, 0, 340), "home": Vector3(-443, 0, 317),
		"plaza": Vector3(-430, 0, 328),
		"schedule": [
			[0.00, "sleep", "home", "asleep in the guardhouse"],
			[0.26, "wake", "plaza", "drilling the guard at dawn"],
			[0.32, "work", "work", "standing watch before the palace"],
			[0.52, "midday", "plaza", "inspecting the palace road"],
			[0.58, "work", "work", "standing watch before the palace"],
			[0.75, "evening", "plaza", "taking the dusk report"],
			[0.84, "rest", "home", "resting in the guardhouse"],
			[0.91, "sleep", "home", "asleep in the guardhouse"]]},
}

## quests.gd giver strings -> NPC id ("" = the bounty board, a place).
const GIVER_TO_NPC := {
	"Elder Maren of Emberfall": "elder_maren",
	"Miller Odda of Wheatmere": "miller_odda",
	"Woodcutter Sella of Pinehollow": "woodcutter_sella",
	"Millwright Bram of Millbrook": "millwright_bram",
	"Captain Yseult of Aurelion": "captain_yseult",
	"Emberfall Bounty Board": "",
}
## Faction that pays each giver's quests (standing bonus + turn-in credit).
const GIVER_FACTION := {
	"Elder Maren of Emberfall": "ledger_circle",
	"Emberfall Bounty Board": "ledger_circle",
	"Miller Odda of Wheatmere": "harvest_union",
	"Millwright Bram of Millbrook": "harvest_union",
	"Woodcutter Sella of Pinehollow": "pine_wardens",
	"Captain Yseult of Aurelion": "aurelion_guard",
}

# ------------------------------------------------------- branching choices
## One hard choice after each villain chapter. Options set flags, move
## faction standing, pay rewards and (for two options each) unlock a
## branch side quest in quests.gd via requires_flag. Choices are made
## once, recorded in choice_history, and can be deferred: closing the
## dialogue leaves the choice pending for the next talk with that NPC.
const CHOICES: Array = [
	{"id": "choice_ghorza_camp", "quest_id": "mq03_wheat_reaper",
		"npc": "miller_odda", "title": "The Ash Camp",
		"prompt": "Ghorza is dead, but his camp still stands south-west of "
			+ "the fields — hungry followers, burned stores, and ash on "
			+ "everything. The Union wants a decision before the first "
			+ "caravan rolls. What do we do with them, climber?",
		"options": [
			{"id": "spare_camp", "label": "Spare them — send bread, not swords",
				"desc": "They burned our wheat because they were starving. Feed them and they become hands for the harvest.",
				"flags": {"ghorza_camp_spared": true},
				"faction": {"harvest_union": 12, "pine_wardens": 4},
				"rewards": {"gold": 0, "xp": 60, "items": {}},
				"unlocks": "sq_branch_camp_bread",
				"consequence": "Odda nods slowly. \"Bread it is. If they "
					+ "work the fields they burned, the road stays open "
					+ "and nobody else has to die for flour.\""},
			{"id": "burn_stores", "label": "Burn their stores — end the threat",
				"desc": "No camp, no second Ghorza. The Ledger Circle approves of tidy endings.",
				"flags": {"ghorza_stores_burned": true},
				"faction": {"harvest_union": 6, "ledger_circle": 8},
				"rewards": {"gold": 80, "xp": 40, "items": {}},
				"unlocks": "sq_branch_ash_fence",
				"consequence": "\"Ash for ash,\" Odda says, and does not "
					+ "smile. \"The caravans roll safe. I will not pretend "
					+ "it tastes sweet.\""},
			{"id": "exile_camp", "label": "Exile them beyond the wheat road",
				"desc": "March them out under guard. Nobody dies, nobody stays.",
				"flags": {"ghorza_camp_exiled": true},
				"faction": {"harvest_union": 8, "aurelion_guard": 6},
				"rewards": {"gold": 30, "xp": 60, "items": {}},
				"unlocks": "",
				"consequence": "\"Exile,\" Odda repeats. \"Clean hands, "
					+ "empty fields. The Guard can walk them out at dawn.\""}]},
	{"id": "choice_thistledown", "quest_id": "mq05_ghost_of_pinehollow",
		"npc": "woodcutter_sella", "title": "The Ghost's Fate",
		"prompt": "Thistledown is beaten — and now we know the truth of it. "
			+ "No ghost: a Warden exile who shot warnings, never throats, "
			+ "keeping poachers off the Hollow Pine's roots. Sella waits "
			+ "for your word, because yours is the sword that stopped them.",
		"options": [
			{"id": "mercy", "label": "Mercy — let Thistledown guard the roots openly",
				"desc": "The arrows were warnings. Pinehollow gains a guardian instead of a ghost story.",
				"flags": {"thistledown_spared": true},
				"faction": {"pine_wardens": 15},
				"rewards": {"gold": 0, "xp": 70, "items": {"elixir_swift": 1}},
				"unlocks": "sq_branch_ghost_arrows",
				"consequence": "Sella exhales like a tree letting go of "
					+ "snow. \"Then the Ghost keeps the roots, and we keep "
					+ "the Ghost. The Wardens will hear of this.\""},
			{"id": "drive_off", "label": "Drive them off — exile is exile",
				"desc": "Warnings or not, travellers were terrorised. The road must feel safe.",
				"flags": {"thistledown_exiled": true},
				"faction": {"pine_wardens": 8, "ledger_circle": 5},
				"rewards": {"gold": 70, "xp": 40, "items": {}},
				"unlocks": "sq_branch_empty_perch",
				"consequence": "\"Gone, then,\" Sella says to the trees. "
					+ "\"The perch is empty. I hope the poachers are slower "
					+ "to learn that than the travellers are.\""},
			{"id": "ask_name", "label": "Ask their true name first",
				"desc": "Before judgement, a name. The ledger has a column for the forgiven, too.",
				"flags": {"thistledown_named": true, "thistledown_spared": true},
				"faction": {"pine_wardens": 10, "harvest_union": 5},
				"rewards": {"gold": 0, "xp": 90, "items": {}},
				"unlocks": "sq_branch_ghost_arrows",
				"consequence": "\"Wren,\" the Ghost whispers. \"My name was "
					+ "Wren.\" Sella writes it in bark-charcoal on the "
					+ "sledge. Some names are a kind of homecoming.\""}]},
	{"id": "choice_cindermaw", "quest_id": "mq07_cindermaw",
		"npc": "millwright_bram", "title": "What the River Left",
		"prompt": "Cindermaw is down, but his molten heart still beats in "
			+ "the scorched stones by the bridge — hot enough to boil the "
			+ "brook. Bram looks at it the way millers look at anything: "
			+ "as a tool, a threat, or a debt.",
		"options": [
			{"id": "quench", "label": "Quench it in the sky-river",
				"desc": "Steam, then silence. The river stopped him once; let it finish.",
				"flags": {"cindermaw_quenched": true},
				"faction": {"harvest_union": 15},
				"rewards": {"gold": 0, "xp": 70, "items": {"mp_potion": 2}},
				"unlocks": "sq_branch_steam_millbrook",
				"consequence": "The brook hisses for an hour, then sings "
					+ "clear. Bram grins through the steam. \"Millbrook "
					+ "breathes easy, climber. So does the wheel.\""},
			{"id": "shatter", "label": "Shatter it — sell the ember shards",
				"desc": "Skyiron-hearted shards fetch real gold. The Guard wants none left whole.",
				"flags": {"cindermaw_shattered": true},
				"faction": {"harvest_union": 8, "aurelion_guard": 8},
				"rewards": {"gold": 110, "xp": 40, "items": {}},
				"unlocks": "sq_branch_ember_shards",
				"consequence": "It breaks like a bell, not a stone. Bram "
					+ "counts shards into a sack. \"Ugly money, but the "
					+ "bridge braces it buys will be beautiful.\""},
			{"id": "bind_wheel", "label": "Bind it to the great wheel",
				"desc": "A heart that never cools, driving a wheel that never sleeps. Bram's eyes light up.",
				"flags": {"cindermaw_bound": true},
				"faction": {"harvest_union": 12, "pine_wardens": -6},
				"rewards": {"gold": 0, "xp": 90, "items": {"rune_ember": 1}},
				"unlocks": "",
				"consequence": "\"The wheel will turn through drought and "
					+ "frost,\" Bram breathes. Somewhere west, the Wardens "
					+ "will hear of this — and they will not approve.\""}]},
	{"id": "choice_whispering_blade", "quest_id": "mq09_oathbreaker",
		"npc": "captain_yseult", "title": "The Whispering Blade",
		"prompt": "Malachar is silent at last. His blade is not. It lies "
			+ "in the palace grass, whispering to whoever stands closest — "
			+ "and right now, climber, that is you. Yseult's hand rests on "
			+ "her own sword. \"Decide,\" she says. \"Quickly.\"",
		"options": [
			{"id": "destroy_blade", "label": "Destroy the blade",
				"desc": "Break it on the palace stones. No more oathbreakers.",
				"flags": {"blade_destroyed": true},
				"faction": {"aurelion_guard": 18, "ledger_circle": 8},
				"rewards": {"gold": 0, "xp": 90, "items": {"elixir_might": 1}},
				"unlocks": "sq_branch_shards_of_whisper",
				"consequence": "It screams once, thin as a kettle, then "
					+ "only steel. Yseult salutes you — the Guard's rarest "
					+ "coin. \"Aurelion will remember this hour.\""},
			{"id": "keep_blade", "label": "Keep the blade — you can master it",
				"desc": "Power is power. Malachar was weak; you are not. Are you?",
				"flags": {"blade_kept": true},
				"faction": {"aurelion_guard": -12, "ledger_circle": -6},
				"rewards": {"gold": 0, "xp": 130, "items": {"rune_crystal": 1}},
				"unlocks": "sq_branch_blade_hungers",
				"consequence": "The whispering settles into something almost "
					+ "like purring. Yseult steps back. \"Then we will be "
					+ "watching you, climber. Closely.\""},
			{"id": "throne_blade", "label": "Lay it before the empty throne",
				"desc": "Let the Queen judge it when she returns. Until then, the Guard watches it day and night.",
				"flags": {"blade_on_throne": true},
				"faction": {"aurelion_guard": 12},
				"rewards": {"gold": 60, "xp": 80, "items": {}},
				"unlocks": "",
				"consequence": "Two guards take post beside the throne "
					+ "before you reach the door. \"It can whisper to an "
					+ "empty seat,\" Yseult says. \"Seats are patient.\""}]},
	{"id": "choice_gate_oath", "quest_id": "mq10_gate_of_floor_two",
		"npc": "captain_yseult", "title": "The Climber's Oath",
		"prompt": "The gate stands open. Beyond it, Floor Two — and behind "
			+ "you, four villages that eat, sleep and ring their bells "
			+ "because you walked their roads. Yseult asks the question "
			+ "every climber is asked, exactly once: \"What are you "
			+ "climbing for?\" The gate stays open either way. Oaths are "
			+ "not locks; they are compasses.",
		"options": [
			{"id": "climb_now", "label": "\"For the top. I climb now.\"",
				"desc": "The Queen's footprints are a century old. Yours are fresh.",
				"flags": {"chose_climb": true},
				"faction": {"aurelion_guard": 10, "ledger_circle": 10},
				"rewards": {"gold": 0, "xp": 150, "items": {}},
				"unlocks": "",
				"consequence": "\"Then climb,\" Yseult says, and the guard "
					+ "salutes as one. \"We will keep the throne warm and "
					+ "the bells ringing.\""},
			{"id": "stay_a_while", "label": "\"For them. I stay a while first.\"",
				"desc": "The villages still need hands. Floor Two can wait a season.",
				"flags": {"chose_stay": true},
				"faction": {"harvest_union": 10, "pine_wardens": 10},
				"rewards": {"gold": 100, "xp": 80, "items": {}},
				"unlocks": "",
				"consequence": "Something in Yseult's face softens. "
					+ "\"A climber who stays. The Queen never did. Perhaps "
					+ "that is why the throne is empty.\""}]},
]

# ------------------------------------------------------------ chapter cards
## Main-chain polish: every chapter opens with a card (title, subtitle,
## one-line recap of the road so far) shown in chat + the dialogue header.
const CHAPTERS := {
	"mq01_first_embers": {"chapter": 1, "title": "First Embers",
		"subtitle": "Emberfall, where every climber begins",
		"recap": "Your name is not in the ledger yet."},
	"mq02_road_of_wheat": {"chapter": 2, "title": "The Road of Wheat",
		"subtitle": "East, following the gold",
		"recap": "Emberfall knows your name. Wheatmere's caravans have stopped."},
	"mq03_wheat_reaper": {"chapter": 3, "title": "The Wheat-Reaper",
		"subtitle": "Ash on the harvest",
		"recap": "The caravans stopped because Ghorza burned the fields."},
	"mq04_hollow_pine": {"chapter": 4, "title": "The Hollow Pine",
		"subtitle": "West, past the cold fields",
		"recap": "Wheat moves again. Pinehollow has gone quiet."},
	"mq05_ghost_of_pinehollow": {"chapter": 5, "title": "The Pinehollow Ghost",
		"subtitle": "Arrows in the bark at head height",
		"recap": "The wolves are driven off. Something taller still watches."},
	"mq06_wheel_that_never_sleeps": {"chapter": 6,
		"title": "The Wheel That Never Sleeps",
		"subtitle": "East, where the river falls off the world",
		"recap": "Timber moves again. Millbrook's wheel has slowed."},
	"mq07_cindermaw": {"chapter": 7, "title": "Cindermaw",
		"subtitle": "The river stopped him once",
		"recap": "The wheel has its axle. The fire has returned for the bridge."},
	"mq08_gilded_throne": {"chapter": 8, "title": "The Gilded Throne",
		"subtitle": "Aurelion faces the sunrise",
		"recap": "Three villages stand because of you. The capital has noticed."},
	"mq09_oathbreaker": {"chapter": 9, "title": "The Oathbreaker",
		"subtitle": "A blade that whispers",
		"recap": "The throne is empty. Its old captain haunts the grounds."},
	"mq10_gate_of_floor_two": {"chapter": 10, "title": "The Gate of Floor Two",
		"subtitle": "Finish the circle",
		"recap": "The whispering has stopped. The gate is watching you now."},
}

# ------------------------------------------------------------ dialogue trees
## Per-NPC trees. Node: {text: String | [{when:{...}, text}], choices: [...]}
## Choice: {label, desc?, goto?, action?, requires?, effects?}
##   requires: {flag, not_flag, faction_min: [faction_id, rep],
##              quest: [quest_id, state]}
##   effects:  {flags: {flag: value}, faction: {faction_id: delta}}
## Quest accept/turn-in/talk choices are injected at the root by
## open_npc_dialogue(); tree choices are the talking itself. A choice with
## neither goto nor action ends the conversation.
const DIALOGUES := {
	"elder_maren": {
		"root": {"text": [
			{"when": {"not_flag": "met_elder_maren"},
				"text": "Another climber, come to be written down. I am Maren. "
					+ "I keep Emberfall's ledger — every name that ever "
					+ "climbed, and a few that only meant to."},
			{"when": {"night": true},
				"text": "Up late, climber. The lanterns are lit for the ones "
					+ "still out in the wilds. I hope you are not one of "
					+ "them for long."},
			{"when": {"faction_min": ["ledger_circle", 50]},
				"text": "Your line in the ledger grows long, and the ink "
					+ "is the good kind. What does Emberfall's friend need?"},
			{"when": {},
				"text": "Climber. The ledger is open and the plaza is warm. "
					+ "Speak, and I will decide where it gets written."}],
			"choices": [
				{"label": "Tell me about Emberfall", "goto": "village"},
				{"label": "What is the Ledger Circle?", "goto": "faction"},
				{"label": "Any rumours worth ink?", "goto": "rumour"},
				{"label": "What are you doing right now?", "goto": "work"},
				{"label": "Leave", "desc": "Close the ledger for now."}]},
		"village": {"text": "Emberfall was named for the night the first "
			+ "gate opened and harmless embers rained over the plaza like "
			+ "fireflies. The first climbers swore the castle was welcoming "
			+ "them. Every swordsman since has begun under these roofs — "
			+ "including, whether you like it or not, you.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]},
		"faction": {"text": "The Ledger Circle keeps the names, the bounty "
			+ "board, and the memory of this floor. Villages forget; ink "
			+ "does not. Stand well with us and bounty gold grows heavier "
			+ "in your hand. Stand poorly, and doors learn to be slow.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]},
		"rumour": {"text": "The bounty board refreshes with the calendar — "
			+ "three posters a day, and the board does not care whether "
			+ "you feel ready. Villains you have already beaten crawl back "
			+ "in time. The castle is generous that way.",
			"choices": [
				{"label": "What aren't you telling me?",
					"goto": "rumour_deep",
					"requires": {"faction_min": ["ledger_circle", 20]}},
				{"label": "Back", "goto": "root"}, {"label": "Leave"}]},
		"rumour_deep": {"text": "Very well. The Queen's line in the ledger "
			+ "has no ending — no death, no return, only a margin note in "
			+ "her own hand: 'the throne is a door, not a seat.' The Guard "
			+ "would call that treason. I call it a clue.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]},
		"work": {"text": "By day I keep the ledger where climbers can find "
			+ "me. At dusk I light the plaza lanterns. At night I sleep, "
			+ "and woe to the climber who knocks without a very good reason.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]}},
	"miller_odda": {
		"root": {"text": [
			{"when": {"not_flag": "met_miller_odda"},
				"text": "Mind the flour dust, climber. I am Odda. Old Mother "
					+ "Grain above us has ground this floor's bread since "
					+ "before memory, and I am the one who listens to her."},
			{"when": {"flag": "ghorza_camp_spared"},
				"text": "The camp folk worked the east field yesterday. "
					+ "Hands, not ashes. You chose well, whatever the "
					+ "Ledger Circle mutters."},
			{"when": {"flag": "ghorza_stores_burned"},
				"text": "The fields are safe and the ash is settling. "
					+ "Safe is not the same as easy, climber. Remember that."},
			{"when": {"night": true},
				"text": "The sails turn all night, but millers don't. "
					+ "Make it quick or make it morning."},
			{"when": {},
				"text": "Climber. Hear that creak? That is Old Mother Grain "
					+ "asking after you. She asks after everyone who keeps "
					+ "her fed."}],
			"choices": [
				{"label": "Tell me about Wheatmere", "goto": "village"},
				{"label": "What is the Harvest Union?", "goto": "faction"},
				{"label": "Any rumours in the flour dust?", "goto": "rumour"},
				{"label": "What are you doing right now?", "goto": "work"},
				{"label": "Leave"}]},
		"village": {"text": "Wheatmere is named for the golden mere — not "
			+ "water, but the sea of wheat that ripples when the sky-wind "
			+ "blows. We feed the whole floor. When our caravans stop, "
			+ "every village's table goes quiet within the week.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]},
		"faction": {"text": "The Harvest Union is Wheatmere's millers and "
			+ "Millbrook's wheelwrights under one banner: grow it, grind "
			+ "it, move it. Help the harvest and the Union pays its debts "
			+ "in gold, bread and trust — in that order of reliability.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]},
		"rumour": {"text": "Foxes in the granary, boars in the outer "
			+ "fields, and something with quick feet near the cave road. "
			+ "The fields are honest work, climber. The things that raid "
			+ "them are not.",
			"choices": [
				{"label": "What aren't you telling me?",
					"goto": "rumour_deep",
					"requires": {"faction_min": ["harvest_union", 20]}},
				{"label": "Back", "goto": "root"}, {"label": "Leave"}]},
		"rumour_deep": {"text": "Old Mother Grain's sails slowed once — "
			+ "the week the Queen climbed. Not stopped. Slowed, like the "
			+ "whole castle held its breath. Bram's wheel did the same. "
			+ "Whatever is up there, climber, the floor feels it.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]},
		"work": {"text": "Milling by day, bread in the centre at midday, "
			+ "sails at dusk, sleep at night. A miller's day turns like "
			+ "her wheel — regular, or something is wrong.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]}},
	"woodcutter_sella": {
		"root": {"text": [
			{"when": {"not_flag": "met_woodcutter_sella"},
				"text": "You walk loudly for someone in my forest. I am "
					+ "Sella, First Axe of the Pine Wardens. No axe touches "
					+ "the Hollow Pine. Remember that and we will get along."},
			{"when": {"flag": "thistledown_named"},
				"text": "Wren left a carved feather on the sledge this "
					+ "morning. A name is a kind of homecoming, climber. "
					+ "You gave that."},
			{"when": {"flag": "thistledown_exiled"},
				"text": "The perch is empty and the poachers are learning. "
					+ "The road feels safe. The roots feel otherwise."},
			{"when": {"night": true},
				"text": "The pines talk at night. Mostly they say: go to "
					+ "sleep, climber."},
			{"when": {},
				"text": "Climber. The branches did not creak when you "
					+ "arrived. The Hollow Pine approves of you — it is "
					+ "older than the kingdom, so that counts."}],
			"choices": [
				{"label": "Tell me about Pinehollow", "goto": "village"},
				{"label": "Who are the Pine Wardens?", "goto": "faction"},
				{"label": "What do the trees whisper?", "goto": "rumour"},
				{"label": "What are you doing right now?", "goto": "work"},
				{"label": "Leave"}]},
		"village": {"text": "Pinehollow is named for the Hollow Pine — so "
			+ "wide the first woodcutters lived inside its trunk through a "
			+ "whole winter. They left it standing in gratitude. We take "
			+ "only what the forest lets fall: resin, deadwood, gifts.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]},
		"faction": {"text": "The Wardens guard the roots, the seedlings and "
			+ "the old agreements. The Harvest Union would clear half the "
			+ "forest for fields if we let them; we would let the wheat "
			+ "go wild if they let us. Somehow the floor eats and the "
			+ "forest stands. That tension is the peace.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]},
		"rumour": {"text": "Wolves have learned the sound of axes. Boars "
			+ "root up the seedlings. And mooncaps grow under the Hollow "
			+ "Pine after rain — gather gently, only what has fallen.",
			"choices": [
				{"label": "What aren't you telling me?",
					"goto": "rumour_deep",
					"requires": {"faction_min": ["pine_wardens", 20]}},
				{"label": "Back", "goto": "root"}, {"label": "Leave"}]},
		"rumour_deep": {"text": "Something tall and bark-skinned watches "
			+ "from the Hollow Pine's branches. Elderbark slept beside the "
			+ "World-Tree for a thousand years — but he is not the only "
			+ "old thing awake now. Tread like a guest, climber.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]},
		"work": {"text": "Sledges by day, bread under the Pine at midday, "
			+ "listening at dusk. At night even Wardens sleep — the forest "
			+ "keeps its own watch then.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]}},
	"millwright_bram": {
		"root": {"text": [
			{"when": {"not_flag": "met_millwright_bram"},
				"text": "Mind the spray, climber! Bram, millwright. That "
					+ "wheel has never slept in living memory, and I am "
					+ "the reason it can say so."},
			{"when": {"flag": "cindermaw_bound"},
				"text": "Hear that? Heart and wheel, one rhythm. Drought "
					+ "can do its worst now. The Wardens sent a very "
					+ "polite, very angry letter."},
			{"when": {"flag": "cindermaw_quenched"},
				"text": "Brook sings clear, wheel turns true. You and the "
					+ "river make a fine pair of firefighters."},
			{"when": {"night": true},
				"text": "The wheel never sleeps, climber. I do. Briefly. "
					+ "Speak or let me prove it."},
			{"when": {},
				"text": "Climber! The wheel is at full song. Whatever you "
					+ "need, ask it over the music."}],
			"choices": [
				{"label": "Tell me about Millbrook", "goto": "village"},
				{"label": "What is the Harvest Union to you?", "goto": "faction"},
				{"label": "Any rumours downstream?", "goto": "rumour"},
				{"label": "What are you doing right now?", "goto": "work"},
				{"label": "Leave"}]},
		"village": {"text": "Millbrook grew where the sky-river spills off "
			+ "the island's edge in a silver ribbon. The arched bridge is "
			+ "older than the houses — a lava knight once tried to burn "
			+ "it, and the river itself rose to stop him. You know how "
			+ "that story ends now. You were there.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]},
		"faction": {"text": "Odda grows it, I grind it, the Union moves it "
			+ "and argues about the price. Stand well with the Union and "
			+ "our gold stretches further in your purse. Simple as a "
			+ "waterwheel, and just as honest.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]},
		"rumour": {"text": "Sunpetal grows along the riverbank for the "
			+ "millers' salve, skyiron in the rocks for braces and axles. "
			+ "And the falls' plunge pool hides more than water, if you "
			+ "have the lungs for it.",
			"choices": [
				{"label": "What aren't you telling me?",
					"goto": "rumour_deep",
					"requires": {"faction_min": ["harvest_union", 20]}},
				{"label": "Back", "goto": "root"}, {"label": "Leave"}]},
		"rumour_deep": {"text": "The wheel slowed the week the Queen "
			+ "climbed. One week in a century of turning. Odda's sails "
			+ "too. Whatever she did up there, the whole floor felt the "
			+ "draught. Climb careful, climber.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]},
		"work": {"text": "Shouting at the wheel by day — it likes the "
			+ "attention — meal by the bridge at midday, river at dusk. "
			+ "Night is for sleeping, whatever the wheel thinks.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]}},
	"captain_yseult": {
		"root": {"text": [
			{"when": {"not_flag": "met_captain_yseult"},
				"text": "Halt — no. You are the villages' climber. I am "
					+ "Yseult, Captain of the Aurelion Guard. We guard an "
					+ "empty throne, and we do it properly."},
			{"when": {"flag": "blade_kept"},
				"text": "Climber. The Guard watches you, as promised. So "
					+ "far the whispering has not won. Keep it that way."},
			{"when": {"flag": "blade_destroyed"},
				"text": "The palace is quiet since you broke that blade. "
					+ "Quiet suits Aurelion. So does your name in the "
					+ "guard report."},
			{"when": {"night": true},
				"text": "The guard drills at dawn, climber, and its "
					+ "captain sleeps before it. State your business."},
			{"when": {},
				"text": "Climber. Aurelion faces the sunrise so the kingdom "
					+ "wakes in light. Report."}],
			"choices": [
				{"label": "Tell me about Aurelion", "goto": "village"},
				{"label": "Who are the Aurelion Guard?", "goto": "faction"},
				{"label": "Any rumours in the palace?", "goto": "rumour"},
				{"label": "What are you doing right now?", "goto": "work"},
				{"label": "Leave"}]},
		"village": {"text": "Aurelion, the Golden Lion, was raised by "
			+ "Queen Aurelia the First, who united the floating villages "
			+ "under one banner. The Gilded Throne still stands in the "
			+ "grand hall — empty since the Queen climbed a century ago. "
			+ "The kingdom waits for a climber worthy to follow her.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]},
		"faction": {"text": "The Guard holds the palace, the road and the "
			+ "throne's honour. The Ledger Circle holds the names and "
			+ "thinks that makes them the kingdom's memory. We think "
			+ "memory without a sword is a diary. Stand well with us and "
			+ "Aurelion's gold — and its salute — are yours.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]},
		"rumour": {"text": "Goblins on the palace road, Stonewing on the "
			+ "spire, and bells we stopped ringing years ago. Aurelion "
			+ "looks serene, climber. Serenity is a guard rotation.",
			"choices": [
				{"label": "What aren't you telling me?",
					"goto": "rumour_deep",
					"requires": {"faction_min": ["aurelion_guard", 20]}},
				{"label": "Back", "goto": "root"}, {"label": "Leave"}]},
		"rumour_deep": {"text": "Malachar was my captain. Before the "
			+ "blade, he drilled us at dawn and knew every guard's name. "
			+ "The whispering did not make him a monster in a day — it "
			+ "made him reasonable, one small compromise at a time. "
			+ "Remember that, whatever you carry.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]},
		"work": {"text": "Drill at dawn, watch by day, road inspection at "
			+ "midday, dusk report, then the guardhouse. A captain's day "
			+ "is a wall with a schedule.",
			"choices": [{"label": "Back", "goto": "root"},
				{"label": "Leave"}]}},
}

# --------------------------------------------------------------------- state
var flags: Dictionary = {}
var faction_rep: Dictionary = {"ledger_circle": 0, "harvest_union": 0,
	"pine_wardens": 0, "aurelion_guard": 0}
var choice_history: Array = []  # [{choice_id, option_id, title, label}]
var pending_choices: Array = []  # choice_ids awaiting a decision
var talked_counts: Dictionary = {}
var _woken_until: Dictionary = {}  # npc_id -> time_of_day when sleep resumes
var _npc_nodes: Dictionary = {}  # npc_id -> {node, anim, plate, target, wait}
var _dialogue_open := false
var _current_npc := ""
var _current_node := ""
var _ctx: Dictionary = {}
var _layer: CanvasLayer
var _panel: PanelContainer
var _speaker_label: Label
var _sub_label: Label
var _standing_label: Label
var _body_label: Label
var _choices_box: VBoxContainer
var _full_text := ""
var _shown_chars := 0.0
var _visible_choices: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_dialogue_ui()


# --------------------------------------------------------------------- flags
func set_flag(flag: String, value: Variant = true) -> void:
	flags[flag] = value
	flag_changed.emit(flag, value)


func get_flag(flag: String, fallback: Variant = false) -> Variant:
	return flags.get(flag, fallback)


func has_flag(flag: String) -> bool:
	return bool(flags.get(flag, false))


# ------------------------------------------------------------------ factions
func faction_name(faction_id: String) -> String:
	return str(FACTIONS.get(faction_id, {}).get("name", faction_id))


func faction_rep_of(faction_id: String) -> int:
	return int(faction_rep.get(faction_id, 0))


func faction_tier(faction_id: String) -> String:
	return tier_for_rep(faction_rep_of(faction_id))


static func tier_for_rep(rep: int) -> String:
	for row in TIERS:
		if rep >= int(row[0]):
			return str(row[1])
	return "Hostile"


static func bonus_for_rep(rep: int) -> int:
	for row in TIERS:
		if rep >= int(row[0]):
			return int(row[2])
	return -20


## Quest-gold standing bonus % paid by this faction's givers.
func standing_bonus_pct(faction_id: String) -> int:
	if faction_id == "" or not FACTIONS.has(faction_id):
		return 0
	return bonus_for_rep(faction_rep_of(faction_id))


func faction_of_giver(giver: String) -> String:
	return str(GIVER_FACTION.get(giver, ""))


## Move standing; big gains (>=10) cost a little with the rival faction.
## Returns {faction_id, delta, rep, tier, tier_changed, notes:[String]}.
func add_faction(faction_id: String, delta: int, _reason: String = "") -> Dictionary:
	if not FACTIONS.has(faction_id) or delta == 0:
		return {"faction_id": faction_id, "delta": 0,
			"rep": faction_rep_of(faction_id), "tier": faction_tier(faction_id),
			"tier_changed": false, "notes": []}
	var before_tier := faction_tier(faction_id)
	faction_rep[faction_id] = clampi(faction_rep_of(faction_id) + delta, -100, 100)
	var notes: Array = ["%s %+d (%s)" % [faction_name(faction_id), delta,
		faction_tier(faction_id)]]
	if delta >= 10:
		var rival := str(FACTIONS[faction_id].rival)
		if rival != "" and FACTIONS.has(rival):
			faction_rep[rival] = clampi(faction_rep_of(rival) - 3, -100, 100)
			notes.append("%s -3 (they noticed)" % faction_name(rival))
			faction_changed.emit(rival, faction_rep_of(rival),
				faction_tier(rival))
	faction_changed.emit(faction_id, faction_rep_of(faction_id),
		faction_tier(faction_id))
	return {"faction_id": faction_id, "delta": delta,
		"rep": faction_rep_of(faction_id), "tier": faction_tier(faction_id),
		"tier_changed": before_tier != faction_tier(faction_id),
		"notes": notes}


func faction_lines() -> Array:
	var lines: Array = []
	for faction_id in FACTIONS:
		var rep := faction_rep_of(faction_id)
		lines.append("%s — %s (%+d) · quest gold %+d%%" % [
			faction_name(faction_id), faction_tier(faction_id), rep,
			standing_bonus_pct(faction_id)])
	return lines


# ------------------------------------------------------------------- choices
static func choice_def(choice_id: String) -> Dictionary:
	for def in CHOICES:
		if def.id == choice_id:
			return def
	return {}


static func choice_for_quest(quest_id: String) -> Dictionary:
	for def in CHOICES:
		if def.quest_id == quest_id:
			return def
	return {}


func choice_made(choice_id: String) -> bool:
	for entry in choice_history:
		if str(entry.get("choice_id", "")) == choice_id:
			return true
	return false


## Queue the branch choice for a just-turned-in main quest (once).
func queue_choice_for_quest(quest_id: String) -> String:
	var def := choice_for_quest(quest_id)
	if def.is_empty() or choice_made(def.id) or pending_choices.has(def.id):
		return ""
	pending_choices.append(def.id)
	return str(def.id)


## Old saves / missed triggers: any turned-in villain chapter whose choice
## was never made becomes pending (presented on next talk, never ambushed).
func sync_pending_choices(quests: Variant) -> Array:
	var added: Array = []
	if quests == null or not quests.has_method("state_of"):
		return added
	for def in CHOICES:
		if quests.state_of(def.quest_id) == "turned_in" \
				and not choice_made(def.id) \
				and not pending_choices.has(def.id):
			pending_choices.append(def.id)
			added.append(def.id)
	return added


func pending_choice_for_npc(npc_id: String) -> String:
	for choice_id in pending_choices:
		if str(choice_def(choice_id).get("npc", "")) == npc_id:
			return str(choice_id)
	return ""


## Apply an option: flags + faction now, rewards returned for coordinator.
func apply_choice(choice_id: String, option_id: String) -> Dictionary:
	var def := choice_def(choice_id)
	if def.is_empty():
		return {"ok": false, "msg": "Unknown choice."}
	if choice_made(choice_id):
		return {"ok": false, "msg": "That choice is already written."}
	var option: Dictionary = {}
	for opt in def.options:
		if opt.id == option_id:
			option = opt
	if option.is_empty():
		return {"ok": false, "msg": "Unknown option."}
	for flag in option.get("flags", {}):
		set_flag(flag, option.flags[flag])
	var notes: Array = []
	for faction_id in option.get("faction", {}):
		var res := add_faction(faction_id, int(option.faction[faction_id]),
			choice_id)
		notes.append_array(res.notes)
	pending_choices.erase(choice_id)
	choice_history.append({"choice_id": choice_id, "option_id": option_id,
		"title": def.title, "label": option.label})
	var rewards: Dictionary = (option.get("rewards", {}) as Dictionary) \
		.duplicate(true)
	rewards["ok"] = true
	rewards["choice_id"] = choice_id
	rewards["option_id"] = option_id
	rewards["consequence"] = str(option.get("consequence", ""))
	rewards["unlocks"] = str(option.get("unlocks", ""))
	rewards["notes"] = notes
	rewards["msg"] = "Choice made: %s" % option.label
	choice_applied.emit(choice_id, option_id, rewards)
	return rewards


func chapter_card(quest_id: String) -> Dictionary:
	return (CHAPTERS.get(quest_id, {}) as Dictionary).duplicate()


func chapter_lines(quest_id: String) -> Array:
	var card := chapter_card(quest_id)
	if card.is_empty():
		return []
	return ["— Chapter %d: %s —" % [int(card.chapter), card.title],
		str(card.subtitle), str(card.recap)]


# -------------------------------------------------------------- NPC schedule
func npc_id_for_giver(giver: String) -> String:
	return str(GIVER_TO_NPC.get(giver, ""))


func npc_def(npc_id: String) -> Dictionary:
	return NPCS.get(npc_id, {})


## Where/what an NPC is doing at time_of_day (0..1). Woken NPCs stay up
## until their wake window passes (see wake_npc).
func schedule_at(npc_id: String, tod: float) -> Dictionary:
	var def := npc_def(npc_id)
	if def.is_empty():
		return {}
	var t := fposmod(tod, 1.0)
	var block: Array = def.schedule[0]
	for row in def.schedule:
		if t >= float(row[0]):
			block = row
	var activity := str(block[1])
	var place := str(block[2])
	var pos: Vector3 = def.get(place, def.work)
	var awake := activity != "sleep" or _is_woken(npc_id, t)
	return {"npc_id": npc_id, "activity": activity, "place": place,
		"label": str(block[3]), "pos": pos, "available": awake,
		"asleep": not awake}


func _is_woken(npc_id: String, tod: float) -> bool:
	if not _woken_until.has(npc_id):
		return false
	var until := float(_woken_until[npc_id])
	# Wake window may wrap past midnight; compare on a 0..2 axis.
	var t := tod
	if until > 1.0 and t < 0.5:
		t += 1.0
	return t < until


## Wake a sleeping NPC. Trusted+ standing (rep >= 50) is forgiven the
## rudeness; anyone else pays -3 with the NPC's faction.
func wake_npc(npc_id: String, tod: float) -> Dictionary:
	var def := npc_def(npc_id)
	if def.is_empty():
		return {"ok": false, "msg": "Unknown NPC."}
	_woken_until[npc_id] = fposmod(tod, 1.0) + 0.05  # ~30 game-minutes
	var faction_id := str(def.faction)
	var forgiven := faction_rep_of(faction_id) >= 50
	var notes: Array = []
	if not forgiven:
		notes = add_faction(faction_id, -3, "woken").notes
	return {"ok": true, "forgiven": forgiven, "notes": notes,
		"msg": "%s wakes, %s." % [def.name,
			"and waves off your apology" if forgiven else "grumbling"]}


func npc_available(npc_id: String, tod: float) -> bool:
	return bool(schedule_at(npc_id, tod).get("available", true))


## Live body position when spawned, else the scheduled anchor for `tod`,
## else the work anchor (quest markers before spawn / in tests).
func npc_pos(npc_id: String, tod: float = -1.0) -> Vector3:
	if _npc_nodes.has(npc_id) and is_instance_valid(_npc_nodes[npc_id].node):
		return (_npc_nodes[npc_id].node as Node3D).position
	if tod >= 0.0:
		var sched := schedule_at(npc_id, tod)
		if not sched.is_empty():
			return sched.pos
	var def := npc_def(npc_id)
	return def.get("work", Vector3.ZERO) if not def.is_empty() else Vector3.ZERO


## Spawn the five named NPCs (model + billboard nameplate) under `parent`.
## Idempotent; safe when a model file is missing (nameplate still shows).
func spawn_named_npcs(parent: Node, tod: float = 0.35) -> int:
	var spawned := 0
	for npc_id in NPCS:
		if _npc_nodes.has(npc_id) \
				and is_instance_valid(_npc_nodes[npc_id].node):
			continue
		var def: Dictionary = NPCS[npc_id]
		var root := Node3D.new()
		root.name = "NPC_" + npc_id
		var start: Vector3 = schedule_at(npc_id, tod).pos
		start.y = Terrain.ground_height(start.x, start.z, start.y + 4.0)
		root.position = start
		parent.add_child(root)
		var anim: AnimationPlayer = null
		var path := str(def.model)
		if ResourceLoader.exists(path):
			var model: Node3D = (load(path) as PackedScene).instantiate()
			model.scale = Vector3.ONE * SC.scale_for(path, SC.NPC_H)
			root.add_child(model)
			anim = _find_anim(model)
			if anim:
				for loop_name in ["Idle", "Walking_A"]:
					if anim.has_animation(loop_name):
						anim.get_animation(loop_name).loop_mode = \
							Animation.LOOP_LINEAR
				anim.play("Idle")
			# Perf: ~21 skinned parts -> merged by material + 110 m LOD.
			PerfRef.merge_skinned_parts(model, [], 110.0)
		var plate := Label3D.new()
		plate.text = "%s\n%s" % [def.name, def.title]
		plate.font_size = 48
		plate.pixel_size = 0.0042
		plate.modulate = Color(1.0, 0.93, 0.78)
		plate.outline_size = 10
		plate.outline_modulate = Color(0, 0, 0, 0.85)
		plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		plate.position = Vector3(0, 2.35, 0)
		root.add_child(plate)
		_npc_nodes[npc_id] = {"node": root, "anim": anim, "plate": plate,
			"target": start, "wait": randf_range(1.0, 3.0),
			"activity": ""}
		spawned += 1
	return spawned


func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_anim(child)
		if found:
			return found
	return null


func _play_anim(anim: AnimationPlayer, anim_name: String,
		speed: float = 1.0) -> void:
	if anim and anim.has_animation(anim_name) \
			and anim.current_animation != anim_name:
		anim.play(anim_name, 0.25, speed)


## Walk named NPCs between schedule anchors; face the player in dialogue;
## hide sleepers indoors (at home, asleep = inside, nameplate off).
func update_npcs(delta: float, tod: float, player_pos: Vector3) -> void:
	for npc_id in _npc_nodes:
		var entry: Dictionary = _npc_nodes[npc_id]
		var node: Node3D = entry.node
		if not is_instance_valid(node):
			continue
		var sched := schedule_at(npc_id, tod)
		if str(entry.activity) != str(sched.activity):
			entry.activity = sched.activity
			entry.target = sched.pos
			entry.wait = 0.0
		var far := node.position.distance_to(player_pos) > 160.0
		if far:
			# Off-screen: snap to the anchor, no walk cycle cost.
			var p: Vector3 = sched.pos
			p.y = Terrain.ground_height(p.x, p.z, p.y + 4.0)
			node.position = p
			node.visible = not bool(sched.asleep)
			continue
		if _dialogue_open and _current_npc == npc_id:
			var to_player := player_pos - node.position
			to_player.y = 0.0
			if to_player.length() > 0.4:
				node.rotation.y = lerp_angle(node.rotation.y,
					atan2(to_player.x, to_player.z),
					1.0 - exp(-6.0 * delta))
			_play_anim(entry.anim, "Idle")
			continue
		var target: Vector3 = entry.target
		var to_target := target - node.position
		to_target.y = 0.0
		if to_target.length() < 0.7:
			node.visible = not bool(sched.asleep)
			_play_anim(entry.anim, "Idle")
			entry.wait -= delta
			if entry.wait <= 0.0 and not bool(sched.asleep):
				# Small wander around the anchor while on duty.
				var anchor: Vector3 = sched.pos
				entry.target = anchor + Vector3(randf_range(-3.5, 3.5), 0,
					randf_range(-3.5, 3.5))
				entry.wait = randf_range(3.0, 7.0)
		else:
			node.visible = true
			var speed := 2.1 if str(sched.activity) in ["work", "wake"] \
				else 1.7
			node.position += to_target.normalized() * speed * delta
			node.rotation.y = lerp_angle(node.rotation.y,
				atan2(to_target.x, to_target.z), 1.0 - exp(-5.0 * delta))
			node.position.y = Terrain.ground_height(node.position.x,
				node.position.z, node.position.y + 2.0)
			_play_anim(entry.anim, "Walking_A", 0.9)


# --------------------------------------------------------- villager schedule
## Generic villagers get a role from their village and a daily rhythm:
## sleep at their door (indoors, hidden), work by day, plaza at midday
## and dusk. Deterministic per villager (seeded by home + spawn pos), so
## no save state is needed.
const VILLAGE_CENTRES := {
	"emberfall": Vector3(0, 0, 16), "wheatmere": Vector3(195, 0, 155),
	"pinehollow": Vector3(-265, 0, -195), "millbrook": Vector3(335, 0, -275),
	"aurelion": Vector3(-430, 0, 330)}
const ROLE_BY_VILLAGE := {
	"emberfall": "townsfolk", "wheatmere": "farmer",
	"pinehollow": "woodcutter", "millbrook": "miller",
	"aurelion": "guard"}
const ROLE_WORK_OFFSET := {
	"townsfolk": Vector3(6, 0, -4), "farmer": Vector3(-30, 0, 20),
	"woodcutter": Vector3(26, 0, -16), "miller": Vector3(4, 0, 3),
	"guard": Vector3(0, 0, 12)}


func assign_villager(villager: Dictionary) -> Dictionary:
	if villager.has("story_role"):
		return villager
	var home: Vector3 = villager.get("home", Vector3.ZERO)
	var village := "emberfall"
	var best := INF
	for village_id in VILLAGE_CENTRES:
		var d := home.distance_to(VILLAGE_CENTRES[village_id])
		if d < best:
			best = d
			village = village_id
	var role := str(ROLE_BY_VILLAGE.get(village, "townsfolk"))
	var node: Node3D = villager.get("node")
	var seed_pos: Vector3 = node.position if node else home
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(seed_pos.x * 131.0 + seed_pos.z * 17.0
		+ home.x * 7.0)) + 1
	var door_angle := rng.randf_range(0.0, TAU)
	var door := home + Vector3(cos(door_angle) * rng.randf_range(11.0, 19.0),
		0, sin(door_angle) * rng.randf_range(9.0, 16.0))
	villager["story_role"] = role
	villager["story_village"] = village
	villager["door_pos"] = door
	villager["work_pos"] = home + Vector3(ROLE_WORK_OFFSET[role]) \
		+ Vector3(rng.randf_range(-6.0, 6.0), 0, rng.randf_range(-6.0, 6.0))
	villager["plaza_pos"] = home + Vector3(rng.randf_range(-5.0, 5.0), 0,
		rng.randf_range(-4.0, 6.0))
	return villager


## {pos, activity, label, speed, indoors} for a villager at time_of_day.
func villager_schedule(villager: Dictionary, tod: float) -> Dictionary:
	assign_villager(villager)
	var t := fposmod(tod, 1.0)
	var role := str(villager.story_role)
	if t < 0.26 or t >= 0.90:
		return {"pos": villager.door_pos, "activity": "sleep",
			"label": "%s asleep at home" % role, "speed": 1.9,
			"indoors": true}
	if t < 0.32:
		return {"pos": villager.door_pos, "activity": "wake",
			"label": "%s breaking fast" % role, "speed": 1.4,
			"indoors": false}
	if t < 0.52:
		return {"pos": villager.work_pos, "activity": "work",
			"label": "%s at work" % role, "speed": 1.9, "indoors": false}
	if t < 0.58:
		return {"pos": villager.plaza_pos, "activity": "midday",
			"label": "%s at midday rest" % role, "speed": 1.6,
			"indoors": false}
	if t < 0.75:
		return {"pos": villager.work_pos, "activity": "work",
			"label": "%s at work" % role, "speed": 1.9, "indoors": false}
	if t < 0.84:
		return {"pos": villager.plaza_pos, "activity": "evening",
			"label": "%s in the plaza at dusk" % role, "speed": 1.5,
			"indoors": false}
	return {"pos": villager.door_pos, "activity": "rest",
		"label": "%s resting at home" % role, "speed": 1.6,
		"indoors": false}

# ------------------------------------------------------------- dialogue core
func is_open() -> bool:
	return _dialogue_open


func _requirement_met(req: Dictionary) -> bool:
	if req.is_empty():
		return true
	if req.has("flag") and not has_flag(str(req.flag)):
		return false
	if req.has("not_flag") and has_flag(str(req.not_flag)):
		return false
	if req.has("faction_min"):
		var pair: Array = req.faction_min
		if faction_rep_of(str(pair[0])) < int(pair[1]):
			return false
	if req.has("quest"):
		var qpair: Array = req.quest
		var quests: Variant = _ctx.get("quests")
		if quests == null or not quests.has_method("state_of") \
				or quests.state_of(str(qpair[0])) != str(qpair[1]):
			return false
	if req.has("night"):
		var tod := float(_ctx.get("tod", 0.35))
		var is_night := tod < 0.25 or tod > 0.78
		if is_night != bool(req.night):
			return false
	return true


func _resolve_text(node: Dictionary) -> String:
	var raw: Variant = node.get("text", "")
	if raw is String:
		return raw
	if raw is Array:
		for variant in raw:
			if _requirement_met(variant.get("when", {})):
				return str(variant.get("text", ""))
	return ""


func _apply_effects(effects: Dictionary) -> Array:
	var notes: Array = []
	for flag in effects.get("flags", {}):
		set_flag(flag, effects.flags[flag])
	for faction_id in effects.get("faction", {}):
		notes.append_array(add_faction(faction_id,
			int(effects.faction[faction_id]), "dialogue").notes)
	return notes


## Open conversation with a named NPC. quest_def/action describe the quest
## interaction the coordinator targeted (accept/turn_in/talk) and are
## injected as the first root choice; a pending branch choice for this
## NPC is presented first. Sleeping NPCs offer wake/leave instead.
func open_npc_dialogue(npc_id: String, quests: Variant,
		quest_def: Dictionary = {}, action: String = "",
		tod: float = 0.35) -> bool:
	var def := npc_def(npc_id)
	if def.is_empty():
		return false
	_ctx = {"quests": quests, "tod": tod, "npc_id": npc_id,
		"quest_def": quest_def, "action": action}
	_current_npc = npc_id
	talked_counts[npc_id] = int(talked_counts.get(npc_id, 0)) + 1
	if not npc_available(npc_id, tod):
		_show_panel(str(def.name), "%s · %s" % [def.title,
			schedule_at(npc_id, tod).label], str(def.faction),
			("%s is asleep. The door is barred, the shutters dark. "
			+ "Knocking now will be remembered — kindly only if your "
			+ "standing with %s is Trusted or better.") % [
				def.name, faction_name(str(def.faction))],
			[{"label": "Knock and wake %s" % def.name,
				"desc": "Quest business cannot always wait for dawn.",
				"action": "wake"},
			 {"label": "Let them sleep", "desc": "Come back after sunrise."}])
		return true
	var pending := pending_choice_for_npc(npc_id)
	if pending != "":
		return present_choice(pending, tod)
	_present_tree_node("root")
	return true


func _present_tree_node(node_id: String) -> void:
	var def := npc_def(_current_npc)
	var tree: Dictionary = DIALOGUES.get(_current_npc, {})
	if not tree.has(node_id):
		close_dialogue()
		return
	_current_node = node_id
	var node: Dictionary = tree[node_id]
	var choices: Array = []
	# Inject the targeted quest action at the root, first and labelled.
	if node_id == "root":
		var quest_def: Dictionary = _ctx.get("quest_def", {})
		var action := str(_ctx.get("action", ""))
		if not quest_def.is_empty() and action != "":
			var label := ""
			var desc := str(quest_def.get("story", ""))
			match action:
				"accept":
					label = "◆ Accept: %s" % quest_def.title
				"turn_in":
					label = "◆ Turn in: %s" % quest_def.title
					desc = "Rewards: %d gold · %d XP" % [
						int(quest_def.rewards.gold),
						int(quest_def.rewards.xp)]
				"talk":
					label = "◆ %s" % quest_def.title
			if label != "":
				choices.append({"label": label, "desc": desc,
					"action": "quest:" + action})
	for choice in node.get("choices", []):
		if _requirement_met(choice.get("requires", {})):
			choices.append(choice)
	var sched := schedule_at(_current_npc, float(_ctx.get("tod", 0.35)))
	_show_panel(str(def.name), "%s · %s" % [def.title, sched.label],
		str(def.faction), _resolve_text(node), choices)
	# First-meeting flag set after greeting resolution (variant uses it).
	if node_id == "root" and not has_flag("met_" + _current_npc):
		set_flag("met_" + _current_npc, true)


## Present a branching choice as dialogue (also used right after turn-in).
func present_choice(choice_id: String, tod: float = 0.35) -> bool:
	var def := choice_def(choice_id)
	if def.is_empty() or choice_made(choice_id):
		return false
	_current_npc = str(def.npc)
	_ctx["tod"] = tod
	_ctx["npc_id"] = _current_npc
	if not pending_choices.has(choice_id):
		pending_choices.append(choice_id)
	var npc := npc_def(_current_npc)
	var choices: Array = []
	for option in def.options:
		var preview: Array = []
		for faction_id in option.get("faction", {}):
			preview.append("%s %+d" % [faction_name(faction_id),
				int(option.faction[faction_id])])
		if str(option.get("unlocks", "")) != "":
			preview.append("unlocks a follow-up quest")
		var desc := str(option.get("desc", ""))
		if not preview.is_empty():
			desc += "  [%s]" % ", ".join(preview)
		choices.append({"label": "◆ " + str(option.label), "desc": desc,
			"action": "branch:%s:%s" % [choice_id, option.id]})
	choices.append({"label": "Decide later",
		"desc": "The choice will wait for your next talk with %s."
			% npc.name})
	_show_panel(str(npc.name), "◆ %s — a choice that will be written down"
		% def.title, str(npc.faction), str(def.prompt), choices)
	return true


## Coordinator result screen: lines + follow-up choices (e.g. after a
## quest accept/turn-in, or a choice consequence).
func show_lines(speaker: String, sub: String, faction_id: String,
		lines: Array, choices: Array = []) -> void:
	if choices.is_empty():
		choices = [{"label": "Leave"}]
	_show_panel(speaker, sub, faction_id, "\n\n".join(
		PackedStringArray(lines.map(func(l): return str(l)))), choices)


func close_dialogue() -> void:
	if not _dialogue_open:
		return
	_dialogue_open = false
	_current_node = ""
	if _layer:
		_layer.visible = false
	if is_inside_tree():
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	dialogue_closed.emit()


func _choose(choice: Dictionary) -> void:
	var notes := _apply_effects(choice.get("effects", {}))
	var action := str(choice.get("action", ""))
	if action == "wake":
		var res := wake_npc(_current_npc, float(_ctx.get("tod", 0.35)))
		dialogue_action.emit("wake", {"npc_id": _current_npc,
			"notes": res.get("notes", []), "msg": res.get("msg", "")})
		# Re-open as a normal (grumpy) conversation, quest action intact.
		open_npc_dialogue(_current_npc, _ctx.get("quests"),
			_ctx.get("quest_def", {}), str(_ctx.get("action", "")),
			float(_ctx.get("tod", 0.35)))
		return
	if action.begins_with("branch:"):
		var parts := action.split(":")
		var rewards := apply_choice(parts[1], parts[2])
		if bool(rewards.get("ok", false)):
			var npc := npc_def(_current_npc)
			var lines := [str(rewards.consequence)]
			if not (rewards.notes as Array).is_empty():
				lines.append("Standing: " + " · ".join(rewards.notes))
			if str(rewards.unlocks) != "":
				lines.append("A follow-up quest is now available — "
					+ "check your quest log [J].")
			show_lines(str(npc.name), "◆ Choice written", str(npc.faction),
				lines, [{"label": "Continue", "goto": "root"},
					{"label": "Leave"}])
		return
	if action.begins_with("quest:"):
		# Coordinator performs accept/turn_in/talk and calls show_lines /
		# present_choice / close_dialogue with the result. Clear the
		# injected quest action so "Continue" to root cannot re-fire it.
		var payload := {"npc_id": _current_npc,
			"def": _ctx.get("quest_def", {}), "notes": notes}
		_ctx["quest_def"] = {}
		_ctx["action"] = ""
		dialogue_action.emit(action.trim_prefix("quest:"), payload)
		return
	if action != "":
		dialogue_action.emit(action, {"npc_id": _current_npc,
			"notes": notes})
		return
	var goto := str(choice.get("goto", ""))
	if goto != "":
		_present_tree_node(goto)
	else:
		close_dialogue()


# ---------------------------------------------------------------- dialogue UI
func _build_dialogue_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 12
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_layer.visible = false
	add_child(_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.015, 0.01, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(dim)
	_panel = UiKitRef.make_ancient_panel("parchment")
	_panel.anchor_left = 0.07
	_panel.anchor_right = 0.93
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_top = -512.0
	_panel.offset_bottom = -18.0
	_layer.add_child(_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 34)
	margin.add_theme_constant_override("margin_right", 34)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 20)
	_panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	vbox.add_child(head)
	_speaker_label = UiKitRef.label("", 30, Color(0.42, 0.28, 0.10),
		{"serif": true, "italic": true, "shadow": true})
	head.add_child(_speaker_label)
	_standing_label = UiKitRef.label("", 15, Color(0.50, 0.36, 0.12),
		{"bold": true, "align": HORIZONTAL_ALIGNMENT_RIGHT})
	_standing_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_standing_label)
	_sub_label = UiKitRef.label("", 15, Color(0.48, 0.36, 0.18),
		{"bold": true})
	vbox.add_child(_sub_label)
	vbox.add_child(UiKitRef.gold_rule())
	_body_label = UiKitRef.label("", 20, Color(0.24, 0.16, 0.08),
		{"serif": true, "wrap": true})
	_body_label.custom_minimum_size.y = 68.0
	vbox.add_child(_body_label)
	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 4)
	vbox.add_child(_choices_box)
	var hint := UiKitRef.label("[1–6] choose · [E] show full text · "
		+ "[Esc] leave", 13, Color(0.48, 0.36, 0.18),
		{"align": HORIZONTAL_ALIGNMENT_RIGHT})
	vbox.add_child(hint)


func _show_panel(speaker: String, sub: String, faction_id: String,
		text: String, choices: Array) -> void:
	if _layer == null:
		_build_dialogue_ui()
	_dialogue_open = true
	_layer.visible = true
	if is_inside_tree():
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_speaker_label.text = speaker
	_sub_label.text = sub
	_standing_label.text = "%s · %s (%+d)" % [faction_name(faction_id),
		faction_tier(faction_id), faction_rep_of(faction_id)] \
		if faction_id != "" else ""
	_full_text = text
	_shown_chars = 0.0
	_body_label.text = ""
	_visible_choices = choices.duplicate()
	for child in _choices_box.get_children():
		child.queue_free()
	var first_button: Button = null
	for i in choices.size():
		var choice: Dictionary = choices[i]
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		var btn: Button = UiKitRef.button(
			"%d.  %s" % [i + 1, str(choice.get("label", "…"))],
			Vector2(0, 36), i == 0, 16)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var captured: Dictionary = choice
		btn.pressed.connect(func() -> void: _choose(captured))
		row.add_child(btn)
		var desc := str(choice.get("desc", ""))
		if desc != "":
			var dl := UiKitRef.label(desc, 14, Color(0.42, 0.30, 0.16),
				{"serif": true, "italic": true, "wrap": true})
			dl.custom_minimum_size.x = 700.0
			row.add_child(dl)
		_choices_box.add_child(row)
		if first_button == null:
			first_button = btn
	if first_button:
		first_button.call_deferred("grab_focus")


func _process(delta: float) -> void:
	if not _dialogue_open or _body_label == null:
		return
	if _shown_chars < _full_text.length():
		_shown_chars = minf(_full_text.length(),
			_shown_chars + delta * 170.0)
		_body_label.text = _full_text.substr(0, int(_shown_chars))


func _unhandled_input(event: InputEvent) -> void:
	if not _dialogue_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_ESCAPE:
			close_dialogue()
			get_viewport().set_input_as_handled()
		elif key in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			if _shown_chars < _full_text.length():
				_shown_chars = _full_text.length()
				_body_label.text = _full_text
				get_viewport().set_input_as_handled()
		elif key >= KEY_1 and key <= KEY_9:
			var idx := int(key - KEY_1)
			if idx < _visible_choices.size():
				_choose(_visible_choices[idx])
				get_viewport().set_input_as_handled()


# ------------------------------------------------------------ standing screen
## [Y] screen: faction standing, perks in force, choices written so far.
## Fresh Control each open; callbacks: {"back": Callable}.
func make_standing_screen(callbacks: Dictionary = {}) -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.015, 0.01, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel: PanelContainer = UiKitRef.make_ancient_panel("parchment")
	panel.custom_minimum_size = Vector2(820, 640)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)
	vbox.add_child(UiKitRef.label("Standing & Story", 40,
		Color(0.42, 0.28, 0.10), {"serif": true, "italic": true,
			"align": HORIZONTAL_ALIGNMENT_CENTER, "shadow": true}))
	vbox.add_child(UiKitRef.label(
		"Who trusts you, who watches you, and what you have chosen",
		16, Color(0.48, 0.36, 0.18),
		{"serif": true, "italic": true,
			"align": HORIZONTAL_ALIGNMENT_CENTER}))
	vbox.add_child(UiKitRef.gold_rule())
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 400.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	for faction_id in FACTIONS:
		var def: Dictionary = FACTIONS[faction_id]
		var rep := faction_rep_of(faction_id)
		var title := UiKitRef.label("%s — %s (%+d)" % [def.name,
			faction_tier(faction_id), rep], 22, Color(0.35, 0.22, 0.08),
			{"serif": true, "italic": true})
		list.add_child(title)
		# Standing bar: -100..100 mapped onto a bronze track.
		var track := ColorRect.new()
		track.color = Color(0.45, 0.33, 0.17, 0.45)
		track.custom_minimum_size = Vector2(700, 12)
		list.add_child(track)
		var fill := ColorRect.new()
		fill.color = def.color
		fill.position = Vector2(0, 0)
		fill.size = Vector2(700.0 * clampf((rep + 100.0) / 200.0,
			0.02, 1.0), 12)
		track.add_child(fill)
		var perk := "Quest gold from their givers %+d%%." % \
			standing_bonus_pct(faction_id)
		if rep >= 50:
			perk += " Trusted: they forgive being woken at night."
		if rep >= 20:
			perk += " Known: deeper rumours are shared with you."
		list.add_child(UiKitRef.label("%s\n%s" % [def.epithet, perk],
			15, Color(0.36, 0.25, 0.12), {"serif": true, "wrap": true}))
	list.add_child(UiKitRef.gold_rule())
	list.add_child(UiKitRef.label("Choices written in the ledger", 22,
		Color(0.35, 0.22, 0.08), {"serif": true, "italic": true}))
	if choice_history.is_empty() and pending_choices.is_empty():
		list.add_child(UiKitRef.label(
			"None yet. The first hard choice waits beyond the wheat road.",
			16, Color(0.42, 0.30, 0.16), {"serif": true, "italic": true,
				"wrap": true}))
	for entry in choice_history:
		list.add_child(UiKitRef.label("◆ %s — %s" % [entry.title,
			entry.label], 16, Color(0.30, 0.21, 0.11),
			{"serif": true, "wrap": true}))
	for choice_id in pending_choices:
		var def2 := choice_def(choice_id)
		list.add_child(UiKitRef.label(("◇ %s — awaiting your decision "
			+ "(speak with %s)") % [def2.title,
				npc_def(str(def2.npc)).name], 16,
			Color(0.55, 0.25, 0.15), {"serif": true, "wrap": true}))
	var close_btn: Button = UiKitRef.button("Close  [Y]",
		Vector2(220, 44), true, 17)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func() -> void:
		if callbacks.has("back"):
			(callbacks.back as Callable).call())
	vbox.add_child(close_btn)
	return root


# ------------------------------------------------------------------ save/load
func to_dict() -> Dictionary:
	return {"flags": flags.duplicate(true),
		"faction_rep": faction_rep.duplicate(),
		"choice_history": choice_history.duplicate(true),
		"pending_choices": pending_choices.duplicate(),
		"talked_counts": talked_counts.duplicate()}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	flags = (data.get("flags", {}) as Dictionary).duplicate(true)
	var saved_rep: Dictionary = data.get("faction_rep", {})
	for faction_id in saved_rep:
		if FACTIONS.has(faction_id):
			faction_rep[faction_id] = clampi(int(saved_rep[faction_id]),
				-100, 100)
	choice_history = (data.get("choice_history", []) as Array) \
		.duplicate(true)
	pending_choices = []
	for choice_id in data.get("pending_choices", []):
		if not choice_def(str(choice_id)).is_empty() \
				and not choice_made(str(choice_id)):
			pending_choices.append(str(choice_id))
	talked_counts = (data.get("talked_counts", {}) as Dictionary).duplicate()


# ------------------------------------------------------------------ validate
## Data self-check: factions/rivals, schedules cover the day in order,
## dialogue goto targets + requirements, choice options/flags/factions,
## chapter cards for every main quest. [] means clean.
static func validate() -> Array:
	var errors: Array = []
	for faction_id in FACTIONS:
		var rival := str(FACTIONS[faction_id].rival)
		if rival != "" and not FACTIONS.has(rival):
			errors.append("faction %s rival %s unknown" % [faction_id, rival])
	for npc_id in NPCS:
		var def: Dictionary = NPCS[npc_id]
		if not FACTIONS.has(str(def.faction)):
			errors.append("npc %s faction unknown" % npc_id)
		if not DIALOGUES.has(npc_id):
			errors.append("npc %s has no dialogue tree" % npc_id)
		var last := -1.0
		var has_sleep := false
		var has_work := false
		for row in def.schedule:
			if float(row[0]) <= last:
				errors.append("npc %s schedule out of order" % npc_id)
			last = float(row[0])
			if str(row[2]) not in ["work", "home", "plaza"]:
				errors.append("npc %s bad schedule place %s"
					% [npc_id, row[2]])
			has_sleep = has_sleep or str(row[1]) == "sleep"
			has_work = has_work or str(row[1]) == "work"
		if not has_sleep or not has_work:
			errors.append("npc %s schedule needs sleep + work" % npc_id)
	for npc_id in DIALOGUES:
		var tree: Dictionary = DIALOGUES[npc_id]
		if not tree.has("root"):
			errors.append("dialogue %s missing root" % npc_id)
		for node_id in tree:
			var node: Dictionary = tree[node_id]
			if not node.has("text") or not node.has("choices"):
				errors.append("dialogue %s/%s malformed" % [npc_id, node_id])
				continue
			for choice in node.choices:
				var goto := str(choice.get("goto", ""))
				if goto != "" and not tree.has(goto):
					errors.append("dialogue %s/%s goto %s missing"
						% [npc_id, node_id, goto])
				var req: Dictionary = choice.get("requires", {})
				if req.has("faction_min") \
						and not FACTIONS.has(str(req.faction_min[0])):
					errors.append("dialogue %s/%s bad faction gate"
						% [npc_id, node_id])
	var seen_choices: Dictionary = {}
	for def in CHOICES:
		if seen_choices.has(def.id):
			errors.append("duplicate choice id %s" % def.id)
		seen_choices[def.id] = true
		if not NPCS.has(str(def.npc)):
			errors.append("choice %s npc unknown" % def.id)
		if (def.options as Array).size() < 2:
			errors.append("choice %s needs 2+ options" % def.id)
		for option in def.options:
			if (option.get("flags", {}) as Dictionary).is_empty():
				errors.append("choice %s option %s sets no flag"
					% [def.id, option.id])
			for faction_id in option.get("faction", {}):
				if not FACTIONS.has(faction_id):
					errors.append("choice %s bad faction %s"
						% [def.id, faction_id])
	for giver in GIVER_TO_NPC:
		var npc_id := str(GIVER_TO_NPC[giver])
		if npc_id != "" and not NPCS.has(npc_id):
			errors.append("giver %s maps to unknown npc" % giver)
	return errors
