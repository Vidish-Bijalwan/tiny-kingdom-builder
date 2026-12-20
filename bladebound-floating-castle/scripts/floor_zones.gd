class_name BBFloorZones
extends RefCounted
## Round 7 Lane W1: Floors 2-3 playable.
##
## Floor 2 "Amber Wilds" is now a full zone (was preview dressing on the
## generic floor pad): Canyon Rest + Acacia Camp settlements with named
## quest givers, a 6-quest chain, restockable fauna (content_pack plan),
## Sahra the Dust-Crowned on the gate road, and a named Floor Boss —
## Ambermaw, the Canyon King — whose death opens the gate to Floor 3.
## Floor 3 "Frostreach" is a full zone: frozen lake, snow pines,
## Lookout Camp (Pell) + Cairnkeeper Camp (Sanna), restockable frost
## fauna, a 6-quest chain and Sleetmother, whose death opens the gate
## onward. (Promoted from theme preview in the content round; quest ids
## f3_first_frost / f3_sleetmother_preview are kept for save compat.)
##
## Floor 4 "Verdant Ruins" is a full live zone (promoted from the
## content-round-2 preview): Fernshade Camp + Vinebridge Post
## settlements, Keeper Yara + Tinker Bram, a 6-quest chain (the three
## preview quest ids are kept for save compat; three quests are
## inserted before the boss), restockable ruin fauna, Orun the Vine
## Sentinel (mini-boss, authored telegraph profile below) and
## Vesskar, the Rootbound King, as Floor Boss at the gate arena —
## his death opens the gate onward, return portal steps to Floor 3.
##
## Floor 5 "Emberfall Caldera" is a full live zone (promoted from
## the preview): Cinderwatch Camp + Ventkeeper's Rest settlements,
## Ashwarden Kaia + Ventkeeper Sef, a 6-quest chain (the three
## preview quest ids are kept for save compat; three quests are
## inserted before the boss), restockable caldera fauna, Vorath the
## Cinder Herald (mini-boss, authored telegraph profile below),
## Pyrax, the Caldera Tyrant, as Floor Boss at the gate arena — his
## death opens the gate onward, return portal steps to Floor 4.
## Lava is a real hazard here: the Magma Mirror and both lava
## channels burn (telegraphed warning, then escalating ticks; see
## LAVA_HAZARDS / lava_step below), with authored basalt
## stepping-stone safe paths across the lake and both channels.
##
## Floor 6 "Skyreef Isles" is a full live zone (promoted from the
## preview): Galehaven Roost + Kitewatch Rest settlements,
## Windkeeper Nia + Kitemaster Lior, a 6-quest chain (the three
## preview quest ids are kept for save compat; three quests are
## inserted before the boss), restockable skyreef fauna, Vey the
## Gale Warden (mini-boss, authored telegraph profile below) and
## Aureth, the Skyreef Sovereign, as Floor Boss at the gate
## arena — her death opens the gate onward, return portal steps
## to Floor 5. Wind is a real hazard here: three gust lanes blow
## on a staggered cycle (telegraphed warning, then a push; see
## WIND_LANES / wind_state_at below), with authored lee-stone
## shelters in every lane and bracing as the counterplay.
##
## Floor 7 "the Sunken Choir" is a full live zone (promoted from
## the preview): Cantor's Landing + Tidekeeper's Rest settlements,
## Bellkeeper Neris + Tidekeeper Maren, a 6-quest chain (the three
## preview quest ids are kept for save compat; three quests are
## inserted before the boss), restockable shallows fauna, Thren
## the Bell-Diver (mini-boss, authored telegraph profile below)
## and Vespera, Voice of the Deep Choir, as Floor Boss at the
## gate arena — her death opens the gate onward, return portal
## steps to Floor 6. Flood is a real hazard here: the Drowned
## Nave, the east lagoon and the north tide channel rise on a
## staggered cycle (telegraphed warning, then drowning current;
## see FLOOD_ZONES / flood_state_at below), with authored safe
## pews, a nave aisle, pearl stepping-stones and the gate-road
## causeway as the dry route.
##
## Floor 8 "Starfall Observatory" is a PREVIEW zone (original
## night/crystal theme): sole settlement Lensfall Camp with
## Stargazer Iona, a 3-quest preview chain, restockable crystal
## fauna, Cael the Lens Warden (mini-boss, authored telegraph
## profile below) and Nyxara, the Starfall Sovereign, as boss
## preview at the gate arena — her death opens the gate onward,
## return portal steps to Floor 7. Promotion to live later keeps
## the three preview quest ids, like Floors 4-7 did.
##
## Data-first like content_pack.gd: quests merge into BBQuests via
## quests.gd; main.gd owns spawning/colliders/portal state and calls
## build_dressing() from _build_floor_zone() for floors 2-8.
## All names are original to Bladebound. Centres follow main's
## FLOOR_OFFSET (700 m per floor on +X): Floor 2 = (700,0,0),
## Floor 3 = (1400,0,0), Floor 4 = (2100,0,0), Floor 5 = (2800,0,0),
## Floor 6 = (3500,0,0), Floor 7 = (4200,0,0), Floor 8 = (4900,0,0).
## Zone radius 62 = guard-rail ring.

const ContentPack = preload("res://scripts/content_pack.gd")
const SC = preload("res://scripts/scale_config.gd")

const FLOOR2_CENTRE := Vector3(700, 0, 0)
const FLOOR3_CENTRE := Vector3(1400, 0, 0)
const FLOOR4_CENTRE := Vector3(2100, 0, 0)
const FLOOR5_CENTRE := Vector3(2800, 0, 0)
const FLOOR6_CENTRE := Vector3(3500, 0, 0)
const FLOOR7_CENTRE := Vector3(4200, 0, 0)
const FLOOR8_CENTRE := Vector3(4900, 0, 0)
const ZONE_RADIUS := 62.0
## Skeletons main.gd spawns per floor-zone entry; validate() budgets
## quest kill totals against this + fauna plan counts (one visit).
const SKELETON_SPAWNS_PER_ENTRY := 12

## Quest givers stand in the camps; giver_pos in QUESTS must match these
## bodies exactly or the [E] prompt floats away from the NPC.
const NPCS: Array = [
	{"id": "tamsin", "name": "Warden Tamsin", "title": "Canyon Rest",
		"floor": 2, "model": "Knight", "tint": Color(0.62, 0.40, 0.20),
		"accent": Color(1.0, 0.62, 0.25), "pos": Vector3(680, 0, 18),
		"yaw": 0.9},
	{"id": "ilya", "name": "Scout Ilya", "title": "Acacia Camp",
		"floor": 2, "model": "Rogue_Hooded", "tint": Color(0.45, 0.42, 0.22),
		"accent": Color(0.85, 0.75, 0.35), "pos": Vector3(722, 0, 8),
		"yaw": -0.8},
	{"id": "pell", "name": "Pell the Lookout", "title": "Lookout Camp",
		"floor": 3, "model": "Mage", "tint": Color(0.45, 0.62, 0.80),
		"accent": Color(0.65, 0.92, 1.0), "pos": Vector3(1382, 0, 22),
		"yaw": 0.7},
	{"id": "sanna", "name": "Sanna the Cairnkeeper",
		"title": "Cairnkeeper Camp", "floor": 3, "model": "Rogue_Hooded",
		"tint": Color(0.30, 0.55, 0.58), "accent": Color(0.55, 1.0, 0.85),
		"pos": Vector3(1424, 0, 14), "yaw": -0.9},
	{"id": "yara", "name": "Keeper Yara", "title": "Fernshade Camp",
		"floor": 4, "model": "Mage", "tint": Color(0.20, 0.48, 0.30),
		"accent": Color(0.55, 1.0, 0.50), "pos": Vector3(2078, 0, 20),
		"yaw": 0.8},
	{"id": "bram", "name": "Tinker Bram", "title": "Vinebridge Post",
		"floor": 4, "model": "Knight", "tint": Color(0.42, 0.36, 0.22),
		"accent": Color(1.0, 0.80, 0.35), "pos": Vector3(2124, 0, 12),
		"yaw": -0.9},
	{"id": "kaia", "name": "Ashwarden Kaia", "title": "Cinderwatch Camp",
		"floor": 5, "model": "Knight", "tint": Color(0.30, 0.20, 0.18),
		"accent": Color(1.0, 0.45, 0.15), "pos": Vector3(2778, 0, 20),
		"yaw": 0.8},
	{"id": "sef", "name": "Ventkeeper Sef", "title": "Ventkeeper's Rest",
		"floor": 5, "model": "Rogue_Hooded", "tint": Color(0.42, 0.34, 0.18),
		"accent": Color(0.98, 0.82, 0.30), "pos": Vector3(2832, 0, 26),
		"yaw": -0.9},
	{"id": "nia", "name": "Windkeeper Nia", "title": "Galehaven Roost",
		"floor": 6, "model": "Mage", "tint": Color(0.22, 0.52, 0.58),
		"accent": Color(0.55, 0.95, 1.0), "pos": Vector3(3478, 0, 20),
		"yaw": 0.8},
	{"id": "lior", "name": "Kitemaster Lior", "title": "Kitewatch Rest",
		"floor": 6, "model": "Knight", "tint": Color(0.58, 0.36, 0.30),
		"accent": Color(0.55, 0.95, 1.0), "pos": Vector3(3532, 0, 26),
		"yaw": -0.9},
	{"id": "neris", "name": "Bellkeeper Neris",
		"title": "Cantor's Landing", "floor": 7, "model": "Mage",
		"tint": Color(0.14, 0.42, 0.48), "accent": Color(0.35, 0.95, 0.90),
		"pos": Vector3(4178, 0, 20), "yaw": 0.8},
	{"id": "maren", "name": "Tidekeeper Maren",
		"title": "Tidekeeper's Rest", "floor": 7, "model": "Knight",
		"tint": Color(0.16, 0.38, 0.44), "accent": Color(0.35, 0.95, 0.90),
		"pos": Vector3(4232, 0, 26), "yaw": -0.9},
	{"id": "iona", "name": "Stargazer Iona",
		"title": "Lensfall Camp", "floor": 8, "model": "Mage",
		"tint": Color(0.20, 0.16, 0.42), "accent": Color(0.72, 0.55, 1.0),
		"pos": Vector3(4878, 0, 20), "yaw": 0.8},
]

## Named floor bosses (villain-shaped for main._spawn_villain; main tags
## the spawned enemy floor_boss so its death opens the portal — see
## main._kill_enemy). Ability ids are armed in main._villain_ability.
const BOSSES := {
	2: {"id": "ambermaw_canyon_king", "name": "Ambermaw",
		"title": "the Canyon King, Floor 2 Boss", "model": "Barbarian",
		"scale": 1.62, "hp": 1280.0, "damage": 34.0, "xp": 650,
		"tint": Color(0.58, 0.36, 0.16), "accent": Color(1.0, 0.55, 0.15),
		"lore": "Ambermaw crowned himself with a lion's mane and a stolen gate-key. The canyon kneels; the gate does not."},
	3: {"id": "sleetmother_warden", "name": "Sleetmother",
		"title": "Warden of Frostreach, Floor 3 Boss",
		"model": "Mage", "scale": 1.45, "hp": 1520.0, "damage": 36.0,
		"xp": 780, "tint": Color(0.55, 0.72, 0.92),
		"accent": Color(0.65, 0.95, 1.0),
		"lore": "Sleetmother froze the lake with one lullaby and has been singing the climbers to sleep ever since."},
	4: {"id": "vesskar_rootbound_king", "name": "Vesskar",
		"title": "the Rootbound King, Floor 4 Boss",
		"model": "Barbarian", "scale": 1.70, "hp": 1900.0,
		"damage": 40.0, "xp": 950, "tint": Color(0.24, 0.42, 0.24),
		"accent": Color(0.55, 1.0, 0.45),
		"ability": {"id": "rootbound_quake", "pattern": "ground_slam",
			"telegraph_sec": 1.05, "cooldown_sec": 4.6,
			"radius_m": 9.0, "damage_mult": 1.0, "adds": 0},
		"lore": "Vesskar ruled the Verdant Ruins before the jungle did. The roots grew through his throne, his armour and eventually his patience."},
	5: {"id": "pyrax_caldera_tyrant", "name": "Pyrax",
		"title": "the Caldera Tyrant, Floor 5 Boss",
		"model": "Barbarian", "scale": 1.75, "hp": 2300.0,
		"damage": 44.0, "xp": 1150, "tint": Color(0.34, 0.16, 0.12),
		"accent": Color(1.0, 0.42, 0.12),
		"ability": {"id": "magma_quake", "pattern": "ground_slam",
			"telegraph_sec": 1.15, "cooldown_sec": 4.8,
			"radius_m": 9.5, "damage_mult": 1.0, "adds": 0},
		"lore": "Pyrax forged his crown in the caldera's throat and has worn the mountain's temper ever since. The ash kneels; the gate does not."},
	6: {"id": "aureth_skyreef_sovereign", "name": "Aureth",
		"title": "the Skyreef Sovereign, Floor 6 Boss",
		"model": "Mage", "scale": 1.52, "hp": 2700.0,
		"damage": 48.0, "xp": 1350, "tint": Color(0.30, 0.55, 0.62),
		"accent": Color(0.55, 0.95, 1.0),
		"ability": {"id": "gale_cyclone", "pattern": "ground_slam",
			"telegraph_sec": 1.2, "cooldown_sec": 5.0,
			"radius_m": 10.0, "damage_mult": 1.0, "adds": 0},
		"lore": "Aureth holds court where the wind changes its mind. Every banner on the Skyreef bows to her — the ones that did not are somewhere over Floor 5 by now."},
	7: {"id": "vespera_deep_choir", "name": "Vespera",
		"title": "Voice of the Deep Choir, Floor 7 Boss",
		"model": "Mage", "scale": 1.58, "hp": 3150.0, "damage": 52.0,
		"xp": 1550, "tint": Color(0.12, 0.38, 0.46),
		"accent": Color(0.35, 0.95, 0.90),
		"ability": {"id": "drowned_chime", "pattern": "ground_slam",
			"telegraph_sec": 1.25, "cooldown_sec": 5.0,
			"radius_m": 10.5, "damage_mult": 1.0, "adds": 0},
		"lore": "Vespera sang the Sunken Choir under the water and stayed to conduct it. The bells toll in her time now; climbers who miss the beat do not get a second verse."},
	8: {"id": "nyxara_starfall_sovereign", "name": "Nyxara",
		"title": "the Starfall Sovereign, Floor 8 Boss (Preview)",
		"model": "Mage", "scale": 1.60, "hp": 3600.0, "damage": 56.0,
		"xp": 1750, "tint": Color(0.18, 0.14, 0.40),
		"accent": Color(0.72, 0.55, 1.0),
		"ability": {"id": "comet_crown", "pattern": "ground_slam",
			"telegraph_sec": 1.3, "cooldown_sec": 5.0,
			"radius_m": 11.0, "damage_mult": 1.0, "adds": 0},
		"lore": "Nyxara crowned herself with a fallen star and has been collecting the rest ever since. The observatory lenses all point at her now; she prefers an audience that cannot look away."},
}

## Floor 4-8 mini-bosses (villain-shaped; main spawns via mini_boss_plan()
## on floor entry and re-crowns it if it fell, like content-pack
## mini-bosses). The ability profile drives the authored telegraph:
## 1.0 s wind-up, 8.5 m danger ring (main reads villain.ability).
const MINI_BOSSES: Array = [
	{"id": "orun_vine_sentinel", "name": "Orun",
		"title": "the Vine Sentinel", "kind": "mini_boss",
		"model": "Rogue_Hooded", "scale": 1.42, "hp": 980.0,
		"damage": 34.0, "xp": 520, "tint": Color(0.18, 0.40, 0.26),
		"accent": Color(0.65, 1.0, 0.45), "floor": 4,
		"spawn_pos": Vector3(2066, 0, -24), "arena_radius": 20.0,
		"quest_id": "f4_sentinel_of_vines", "enrage_at": 0.3,
		"ability": {"id": "vine_lash", "pattern": "root_snare",
			"telegraph_sec": 1.0, "cooldown_sec": 4.6,
			"radius_m": 8.5, "damage_mult": 0.85, "adds": 0},
		"loot": {"sunpetal_herb": 2, "antidote": 1},
		"lore": "Orun was the colonnade's last guard. The vines took his post, his spear and his name — in that order, he insists."},
	{"id": "vorath_cinder_herald", "name": "Vorath",
		"title": "the Cinder Herald", "kind": "mini_boss",
		"model": "Rogue_Hooded", "scale": 1.45, "hp": 1180.0,
		"damage": 38.0, "xp": 640, "tint": Color(0.26, 0.15, 0.13),
		"accent": Color(1.0, 0.48, 0.16), "floor": 5,
		"spawn_pos": Vector3(2766, 0, -24), "arena_radius": 20.0,
		"quest_id": "f5_cinder_herald", "enrage_at": 0.3,
		"ability": {"id": "cinder_eruption", "pattern": "ground_slam",
			"telegraph_sec": 1.1, "cooldown_sec": 4.6,
			"radius_m": 9.0, "damage_mult": 0.9, "adds": 0},
		"loot": {"skyiron_ore": 2, "elixir_might": 1},
		"lore": "Vorath announces every eruption a breath before it happens. Nobody has yet thanked him for the warning."},
	{"id": "vey_gale_warden", "name": "Vey",
		"title": "the Gale Warden", "kind": "mini_boss",
		"model": "Rogue_Hooded", "scale": 1.46, "hp": 1380.0,
		"damage": 42.0, "xp": 740, "tint": Color(0.20, 0.46, 0.50),
		"accent": Color(0.55, 0.95, 1.0), "floor": 6,
		"spawn_pos": Vector3(3466, 0, -24), "arena_radius": 20.0,
		"quest_id": "f6_gale_warden", "enrage_at": 0.3,
		"ability": {"id": "gale_burst", "pattern": "ground_slam",
			"telegraph_sec": 1.1, "cooldown_sec": 4.6,
			"radius_m": 9.0, "damage_mult": 0.9, "adds": 0},
		"loot": {"skyiron_ore": 2, "elixir_swift": 1},
		"lore": "Vey tolls the Gale Spires in weather: one gust for climbers, two for the ones who argue. The ring on the ground is the second gust clearing its throat."},
	{"id": "thren_bell_diver", "name": "Thren",
		"title": "the Bell-Diver", "kind": "mini_boss",
		"model": "Rogue_Hooded", "scale": 1.47, "hp": 1580.0,
		"damage": 46.0, "xp": 840, "tint": Color(0.14, 0.36, 0.40),
		"accent": Color(0.35, 0.95, 0.90), "floor": 7,
		"spawn_pos": Vector3(4166, 0, -24), "arena_radius": 20.0,
		"quest_id": "f7_bell_diver", "enrage_at": 0.3,
		"ability": {"id": "bell_toll_surge", "pattern": "ground_slam",
			"telegraph_sec": 1.15, "cooldown_sec": 4.6,
			"radius_m": 9.5, "damage_mult": 0.9, "adds": 0},
		"loot": {"rune_teal": 1, "mp_potion": 2},
		"lore": "Thren dives for the bells the flood took and surfaces with whatever they were still ringing about. The aqua ring on the ground is the toll arriving early."},
	{"id": "cael_lens_warden", "name": "Cael",
		"title": "the Lens Warden", "kind": "mini_boss",
		"model": "Rogue_Hooded", "scale": 1.48, "hp": 1780.0,
		"damage": 50.0, "xp": 940, "tint": Color(0.22, 0.18, 0.44),
		"accent": Color(0.72, 0.55, 1.0), "floor": 8,
		"spawn_pos": Vector3(4866, 0, -24), "arena_radius": 20.0,
		"quest_id": "f8_lens_warden", "enrage_at": 0.3,
		"ability": {"id": "starfall_shards", "pattern": "ground_slam",
			"telegraph_sec": 1.2, "cooldown_sec": 4.6,
			"radius_m": 10.0, "damage_mult": 0.9, "adds": 0},
		"loot": {"aether_shard": 2, "mp_potion": 2},
		"lore": "Cael polishes the great lens and drops starlight on anyone who walks its ring uninvited. The violet ring on the ground is the shardfall arriving early."},
]

## Floor 3 fauna (animal-shaped for main._spawn_animal, stable ids for
## quest kills). Floor 2 fauna stays in content_pack.FLOOR2_FAUNA.
const FLOOR3_FAUNA: Array = [
	{"id": "frost_wolf", "species": "Frost Wolf", "hp": 115.0, "xp": 52,
		"hostile": true, "speed": 5.8, "body": Color(0.78, 0.84, 0.92),
		"scale": 0.60, "temperament": "hostile", "level_band": Vector2i(9, 13),
		"offsets": [Vector3(-34, 0, -18), Vector3(-18, 0, -22),
			Vector3(28, 0, -16), Vector3(36, 0, 14), Vector3(-42, 0, 10),
			Vector3(18, 0, -34), Vector3(-26, 0, 34), Vector3(44, 0, -26)]},
	{"id": "ice_stag", "species": "Ice Stag", "hp": 90.0, "xp": 44,
		"hostile": false, "speed": 6.6, "body": Color(0.72, 0.80, 0.90),
		"scale": 0.85, "temperament": "passive", "level_band": Vector2i(8, 11),
		"offsets": [Vector3(-14, 0, 30), Vector3(16, 0, 28),
			Vector3(-40, 0, 6), Vector3(40, 0, 34)]},
	{"id": "snow_hare", "species": "Snow Hare", "hp": 22.0, "xp": 18,
		"hostile": false, "speed": 6.2, "body": Color(0.94, 0.95, 0.97),
		"scale": 0.24, "temperament": "passive", "level_band": Vector2i(7, 8),
		"offsets": [Vector3(-10, 0, 14), Vector3(12, 0, 18),
			Vector3(30, 0, 30), Vector3(-30, 0, 32)]},
	{"id": "frostback_tortoise", "species": "Frostback Tortoise",
		"hp": 150.0, "xp": 40, "hostile": false, "speed": 1.3,
		"body": Color(0.55, 0.66, 0.78), "scale": 0.70,
		"temperament": "neutral", "level_band": Vector2i(9, 12),
		"offsets": [Vector3(10, 0, -30), Vector3(-12, 0, -36)]},
	{"id": "snow_owl", "species": "Snow Owl", "hp": 30.0, "xp": 34,
		"hostile": false, "speed": 7.2, "body": Color(0.90, 0.92, 0.96),
		"scale": 0.38, "temperament": "passive", "level_band": Vector2i(8, 8),
		"bird": true, "offsets": [Vector3(-22, 0, -38), Vector3(24, 0, -34)]},
]

## Floor 4 fauna (animal-shaped, stable ids for quest kills/loot).
const FLOOR4_FAUNA: Array = [
	{"id": "fernback_boar", "species": "Fernback Boar", "hp": 150.0,
		"xp": 66, "hostile": true, "speed": 5.6,
		"body": Color(0.34, 0.42, 0.26), "scale": 0.78,
		"temperament": "hostile", "level_band": Vector2i(12, 16),
		"offsets": [Vector3(-36, 0, 2), Vector3(-18, 0, -18),
			Vector3(30, 0, -20), Vector3(38, 0, 22), Vector3(-42, 0, -28),
			Vector3(16, 0, -34)]},
	{"id": "jade_serpent", "species": "Jade Serpent", "hp": 120.0,
		"xp": 72, "hostile": true, "speed": 5.0,
		"body": Color(0.16, 0.62, 0.36), "scale": 0.55,
		"temperament": "hostile", "level_band": Vector2i(13, 17),
		"offsets": [Vector3(-28, 0, -32), Vector3(24, 0, -8),
			Vector3(-14, 0, 34), Vector3(42, 0, -30)]},
	{"id": "ruin_macaque", "species": "Ruin Macaque", "hp": 55.0,
		"xp": 40, "hostile": false, "speed": 6.8,
		"body": Color(0.52, 0.40, 0.30), "scale": 0.42,
		"temperament": "passive", "level_band": Vector2i(11, 14),
		"offsets": [Vector3(-12, 0, 28), Vector3(14, 0, 30),
			Vector3(-38, 0, 30), Vector3(36, 0, 34)]},
	{"id": "mossback_tortoise", "species": "Mossback Tortoise",
		"hp": 190.0, "xp": 50, "hostile": false, "speed": 1.2,
		"body": Color(0.36, 0.52, 0.32), "scale": 0.74,
		"temperament": "neutral", "level_band": Vector2i(12, 15),
		"offsets": [Vector3(-18, 0, -2), Vector3(20, 0, -28)]},
	{"id": "sunwing_parrot", "species": "Sunwing Parrot", "hp": 34.0,
		"xp": 42, "hostile": false, "speed": 7.4,
		"body": Color(0.95, 0.62, 0.20), "scale": 0.36,
		"temperament": "passive", "level_band": Vector2i(11, 11),
		"bird": true, "offsets": [Vector3(-22, 0, -38),
			Vector3(26, 0, -36), Vector3(-44, 0, 16)]},
]


## Floor 5 fauna (animal-shaped, stable ids for quest kills/loot).
const FLOOR5_FAUNA: Array = [
	{"id": "cinder_hound", "species": "Cinder Hound", "hp": 170.0,
		"xp": 80, "hostile": true, "speed": 6.0,
		"body": Color(0.30, 0.18, 0.14), "scale": 0.62,
		"temperament": "hostile", "level_band": Vector2i(15, 19),
		"offsets": [Vector3(-36, 0, 2), Vector3(-18, 0, -18),
			Vector3(30, 0, -20), Vector3(38, 0, 22), Vector3(-42, 0, -28),
			Vector3(16, 0, -34)]},
	{"id": "emberback_boar", "species": "Emberback Boar", "hp": 190.0,
		"xp": 78, "hostile": true, "speed": 5.4,
		"body": Color(0.42, 0.24, 0.16), "scale": 0.80,
		"temperament": "hostile", "level_band": Vector2i(14, 18),
		"offsets": [Vector3(-28, 0, -32), Vector3(24, 0, -8),
			Vector3(-14, 0, 34), Vector3(42, 0, -30)]},
	{"id": "ash_hare", "species": "Ash Hare", "hp": 28.0, "xp": 24,
		"hostile": false, "speed": 6.4, "body": Color(0.62, 0.58, 0.54),
		"scale": 0.26, "temperament": "passive",
		"level_band": Vector2i(13, 14),
		"offsets": [Vector3(-12, 0, 28), Vector3(14, 0, 30),
			Vector3(-38, 0, 30), Vector3(36, 0, 34)]},
	{"id": "basalt_tortoise", "species": "Basalt Tortoise",
		"hp": 230.0, "xp": 60, "hostile": false, "speed": 1.2,
		"body": Color(0.24, 0.22, 0.22), "scale": 0.76,
		"temperament": "neutral", "level_band": Vector2i(15, 18),
		"offsets": [Vector3(-18, 0, -2), Vector3(20, 0, -28)]},
	{"id": "cinder_kite", "species": "Cinder Kite", "hp": 40.0,
		"xp": 50, "hostile": false, "speed": 7.6,
		"body": Color(0.55, 0.30, 0.18), "scale": 0.38,
		"temperament": "passive", "level_band": Vector2i(14, 14),
		"bird": true, "offsets": [Vector3(-22, 0, -38),
			Vector3(26, 0, -36), Vector3(-44, 0, 16)]},
]

## Floor 6 fauna (animal-shaped, stable ids for quest kills/loot).
const FLOOR6_FAUNA: Array = [
	{"id": "gale_hound", "species": "Gale Hound", "hp": 195.0,
		"xp": 92, "hostile": true, "speed": 6.3,
		"body": Color(0.42, 0.62, 0.68), "scale": 0.62,
		"temperament": "hostile", "level_band": Vector2i(18, 22),
		"offsets": [Vector3(-36, 0, 2), Vector3(-18, 0, -18),
			Vector3(30, 0, -20), Vector3(38, 0, 22), Vector3(-42, 0, -28),
			Vector3(16, 0, -34)]},
	{"id": "cloudback_boar", "species": "Cloudback Boar", "hp": 215.0,
		"xp": 90, "hostile": true, "speed": 5.5,
		"body": Color(0.72, 0.76, 0.80), "scale": 0.80,
		"temperament": "hostile", "level_band": Vector2i(17, 21),
		"offsets": [Vector3(-28, 0, -32), Vector3(24, 0, -8),
			Vector3(-14, 0, 34), Vector3(42, 0, -30)]},
	{"id": "mist_hare", "species": "Mist Hare", "hp": 32.0,
		"xp": 28, "hostile": false, "speed": 6.6,
		"body": Color(0.88, 0.92, 0.95), "scale": 0.26,
		"temperament": "passive", "level_band": Vector2i(16, 17),
		"offsets": [Vector3(-12, 0, 28), Vector3(14, 0, 30),
			Vector3(-38, 0, 30), Vector3(36, 0, 34)]},
	{"id": "coralback_tortoise", "species": "Coralback Tortoise",
		"hp": 260.0, "xp": 68, "hostile": false, "speed": 1.2,
		"body": Color(0.85, 0.55, 0.48), "scale": 0.76,
		"temperament": "neutral", "level_band": Vector2i(18, 21),
		"offsets": [Vector3(-18, 0, -2), Vector3(20, 0, -28)]},
	{"id": "skyreef_kite", "species": "Skyreef Kite", "hp": 46.0,
		"xp": 58, "hostile": false, "speed": 7.8,
		"body": Color(0.35, 0.75, 0.80), "scale": 0.38,
		"temperament": "passive", "level_band": Vector2i(17, 17),
		"bird": true, "offsets": [Vector3(-22, 0, -38),
			Vector3(26, 0, -36), Vector3(-44, 0, 16)]},
]


## Floor 7 fauna (animal-shaped, stable ids for quest kills/loot).
## Shallows species: they own the flooded ground and swim the
## flood zones the player must cross on pews and causeway.
const FLOOR7_FAUNA: Array = [
	{"id": "tide_hound", "species": "Tide Hound", "hp": 220.0,
		"xp": 104, "hostile": true, "speed": 6.2,
		"body": Color(0.22, 0.52, 0.56), "scale": 0.62,
		"temperament": "hostile", "level_band": Vector2i(20, 24),
		"offsets": [Vector3(-36, 0, 2), Vector3(-18, 0, -18),
			Vector3(30, 0, -20), Vector3(38, 0, 22), Vector3(-42, 0, -28),
			Vector3(16, 0, -34)]},
	{"id": "mireback_boar", "species": "Mireback Boar", "hp": 240.0,
		"xp": 100, "hostile": true, "speed": 5.4,
		"body": Color(0.30, 0.42, 0.34), "scale": 0.80,
		"temperament": "hostile", "level_band": Vector2i(19, 23),
		"offsets": [Vector3(-28, 0, -32), Vector3(24, 0, -8),
			Vector3(-14, 0, 34), Vector3(42, 0, -30)]},
	{"id": "pearl_hare", "species": "Pearl Hare", "hp": 36.0,
		"xp": 32, "hostile": false, "speed": 6.6,
		"body": Color(0.90, 0.94, 0.92), "scale": 0.26,
		"temperament": "passive", "level_band": Vector2i(18, 19),
		"offsets": [Vector3(-12, 0, 28), Vector3(14, 0, 30),
			Vector3(-38, 0, 30), Vector3(36, 0, 34)]},
	{"id": "bellback_tortoise", "species": "Bellback Tortoise",
		"hp": 290.0, "xp": 76, "hostile": false, "speed": 1.2,
		"body": Color(0.36, 0.52, 0.48), "scale": 0.76,
		"temperament": "neutral", "level_band": Vector2i(20, 23),
		"offsets": [Vector3(-18, 0, -2), Vector3(20, 0, -28)]},
	{"id": "choir_gull", "species": "Choir Gull", "hp": 52.0,
		"xp": 64, "hostile": false, "speed": 7.8,
		"body": Color(0.88, 0.94, 0.96), "scale": 0.38,
		"temperament": "passive", "level_band": Vector2i(19, 19),
		"bird": true, "offsets": [Vector3(-22, 0, -38),
			Vector3(26, 0, -36), Vector3(-44, 0, 16)]},
]


## Floor 8 fauna (animal-shaped, stable ids for quest kills/loot).
## Crystal-night species: they own the crater rim and crystal garden.
const FLOOR8_FAUNA: Array = [
	{"id": "star_hound", "species": "Star Hound", "hp": 245.0,
		"xp": 116, "hostile": true, "speed": 6.3,
		"body": Color(0.30, 0.24, 0.58), "scale": 0.62,
		"temperament": "hostile", "level_band": Vector2i(22, 26),
		"offsets": [Vector3(-36, 0, 2), Vector3(-18, 0, -18),
			Vector3(30, 0, -20), Vector3(38, 0, 22), Vector3(-42, 0, -28),
			Vector3(16, 0, -34)]},
	{"id": "crystalback_boar", "species": "Crystalback Boar",
		"hp": 265.0, "xp": 112, "hostile": true, "speed": 5.4,
		"body": Color(0.42, 0.34, 0.62), "scale": 0.80,
		"temperament": "hostile", "level_band": Vector2i(21, 25),
		"offsets": [Vector3(-28, 0, -32), Vector3(24, 0, -8),
			Vector3(-14, 0, 34), Vector3(42, 0, -30)]},
	{"id": "moon_hare", "species": "Moon Hare", "hp": 40.0,
		"xp": 36, "hostile": false, "speed": 6.7,
		"body": Color(0.86, 0.84, 0.96), "scale": 0.26,
		"temperament": "passive", "level_band": Vector2i(20, 21),
		"offsets": [Vector3(-12, 0, 28), Vector3(14, 0, 30),
			Vector3(-38, 0, 30), Vector3(36, 0, 34)]},
	{"id": "obsidian_tortoise", "species": "Obsidian Tortoise",
		"hp": 320.0, "xp": 84, "hostile": false, "speed": 1.2,
		"body": Color(0.16, 0.14, 0.28), "scale": 0.76,
		"temperament": "neutral", "level_band": Vector2i(22, 25),
		"offsets": [Vector3(-18, 0, -2), Vector3(20, 0, -28)]},
	{"id": "comet_kite", "species": "Comet Kite", "hp": 58.0,
		"xp": 72, "hostile": false, "speed": 7.9,
		"body": Color(0.62, 0.52, 0.98), "scale": 0.38,
		"temperament": "passive", "level_band": Vector2i(21, 21),
		"bird": true, "offsets": [Vector3(-22, 0, -38),
			Vector3(26, 0, -36), Vector3(-44, 0, 16)]},
]

## Floor 2 chain (6) + Floor 3 chain (6) + Floor 4 chain (6)
## + Floor 5 chain (6) + Floor 6 chain (6) + Floor 7 chain (6)
## + Floor 8 preview chain (3).
## Kill/visit only — every
## objective is fed by systems main already runs (animal/villain/boss
## kills, check_visit). First quest has no prereq: a climber who rushed
## the Floor 1 boss without the main chain must not soft-lock here; the
## giver stands on Floor 2, so it cannot be taken early in practice.
const QUESTS: Array = [
	{"id": "f2_water_for_canyon_rest", "kind": "side", "village": "aurelion",
		"category": "floor2", "floor": 2,
		"title": "Water for Canyon Rest", "giver": "Warden Tamsin",
		"giver_pos": Vector3(680, 0, 18), "prereq": "",
		"story": "Canyon Rest lives on what the Dry Falls still gives. Tamsin wants the falls checked and the hyenas on the east track taught to keep their distance.",
		"objectives": [
			{"type": "visit", "target": "dry_falls", "count": 1, "radius": 16.0,
				"label": "Check the Dry Falls east of the gate road",
				"pos": Vector3(742, 0, 8)},
			{"type": "kill", "target": "canyon_hyena", "count": 2,
				"label": "Drive off canyon hyenas on the east track",
				"pos": Vector3(724, 0, -9)}],
		"rewards": {"gold": 260, "xp": 380, "items": {"hp_potion": 2},
			"reputation": {"aurelion": 15}},
		"dialogue": {"offer": ["You climbed. Good — Canyon Rest needs hands, not heroes. Falls first, hyenas second."],
			"progress": ["East track, red stone, thin water. You will smell the hyenas before you see them."],
			"complete": ["Water still runs and the track is quiet. Canyon Rest eats tonight because of you."]}},
	{"id": "f2_lions_at_the_waterhole", "kind": "side", "village": "aurelion",
		"category": "floor2", "floor": 2,
		"title": "Lions at the Waterhole", "giver": "Warden Tamsin",
		"giver_pos": Vector3(680, 0, 18), "prereq": "f2_water_for_canyon_rest",
		"story": "A dustmane lion has claimed the west waterhole and every gazelle on the floor knows it. Tamsin wants the water shared again.",
		"objectives": [
			{"type": "visit", "target": "amber_waterhole", "count": 1,
				"radius": 16.0, "label": "Reach the west waterhole",
				"pos": Vector3(668, 0, -6)},
			{"type": "kill", "target": "dustmane_lion", "count": 1,
				"label": "Defeat the dustmane lion at the waterhole",
				"pos": Vector3(662, 0, -26)}],
		"rewards": {"gold": 340, "xp": 460, "items": {"elixir_might": 1},
			"reputation": {"aurelion": 20}},
		"dialogue": {"offer": ["One lion, one waterhole, thirty thirsty gazelles. Fix the arithmetic."],
			"progress": ["West, past the bones. He will be watching the water, not you. Use that."],
			"complete": ["The gazelles came back before you did. That is the review that matters."]}},
	{"id": "f2_dust_crowned_road", "kind": "side", "village": "aurelion",
		"category": "floor2", "floor": 2,
		"title": "The Dust-Crowned Road", "giver": "Scout Ilya",
		"giver_pos": Vector3(722, 0, 8), "prereq": "f2_water_for_canyon_rest",
		"story": "Sahra, the Dust-Crowned, taxes the gate road in water and blood. Ilya has mapped her camp west of the road and wants the tax ended.",
		"objectives": [
			{"type": "kill", "target": "sahra_dust_crowned", "count": 1,
				"label": "Defeat Sahra, the Dust-Crowned, west of the gate road",
				"pos": Vector3(672, 0, -18)}],
		"rewards": {"gold": 420, "xp": 520, "items": {"rune_crystal": 1},
			"reputation": {"aurelion": 25}},
		"dialogue": {"offer": ["Sahra calls herself queen of this road. Floor 2 already has one queen, and it is not her."],
			"progress": ["West of the road, watch the dust. She fights like the wind owes her money."],
			"complete": ["Road is free. Acacia Camp drinks without paying her toll tonight."]}},
	{"id": "f2_split_mesa_survey", "kind": "side", "village": "aurelion",
		"category": "floor2", "floor": 2,
		"title": "Survey of the Split Mesa", "giver": "Scout Ilya",
		"giver_pos": Vector3(722, 0, 8), "prereq": "f2_dust_crowned_road",
		"story": "The Split Mesa is the floor's best lookout and its worst neighbourhood — canyon skeletons drill in its shadow. Ilya wants a survey and a clearing.",
		"objectives": [
			{"type": "visit", "target": "split_mesa", "count": 1, "radius": 18.0,
				"label": "Survey the Split Mesa in the north-west",
				"pos": Vector3(656, 0, -30)},
			{"type": "kill", "target": "skeleton", "count": 4,
				"label": "Clear canyon skeletons from the mesa shadow",
				"pos": Vector3(664, 0, -22)}],
		"rewards": {"gold": 380, "xp": 500, "items": {"mp_potion": 2},
			"reputation": {"aurelion": 20}},
		"dialogue": {"offer": ["Mesa, north-west. Look at everything, write down nothing — I will read your face when you return."],
			"progress": ["If the skeletons are drilling, they have already seen you."],
			"complete": ["Clear shadow, clear view. The map of Floor 2 grows teeth."]}},
	{"id": "f2_gate_road_patrol", "kind": "side", "village": "aurelion",
		"category": "floor2", "floor": 2,
		"title": "Gate Road Patrol", "giver": "Warden Tamsin",
		"giver_pos": Vector3(680, 0, 18), "prereq": "f2_lions_at_the_waterhole",
		"story": "Before anyone faces Ambermaw, the gate road itself must hold. Tamsin orders a full patrol: skeletons and hyenas both.",
		"objectives": [
			{"type": "kill", "target": "skeleton", "count": 5,
				"label": "Patrol: defeat canyon skeletons on the gate road",
				"pos": Vector3(700, 0, -20)},
			{"type": "kill", "target": "canyon_hyena", "count": 3,
				"label": "Patrol: drive off canyon hyenas",
				"pos": Vector3(676, 0, 10)}],
		"rewards": {"gold": 460, "xp": 600, "items": {"hp_potion": 2,
				"elixir_might": 1}, "reputation": {"aurelion": 30}},
		"dialogue": {"offer": ["Ambermaw can wait one patrol. Roads first — roads are how climbers come home."],
			"progress": ["North road, both sides. Count your potions before he counts them for you."],
			"complete": ["Road held. Now the canyon king has nowhere to hide behind."]}},
	{"id": "f2_ambermaw_canyon_king", "kind": "side", "village": "aurelion",
		"category": "floor2", "floor": 2,
		"title": "Ambermaw, the Canyon King", "giver": "Warden Tamsin",
		"giver_pos": Vector3(680, 0, 18), "prereq": "f2_gate_road_patrol",
		"story": "Ambermaw holds the Floor 2 gate arena and the key to Floor 3. Tamsin has buried three patrols that tried. She is done burying.",
		"objectives": [
			{"type": "kill", "target": "ambermaw_canyon_king", "count": 1,
				"label": "Defeat Ambermaw, the Canyon King, at the gate arena",
				"pos": Vector3(700, 0, -42)},
			{"type": "visit", "target": "floor2_gate", "count": 1, "radius": 14.0,
				"label": "Stand at the open gate to Floor 3",
				"pos": Vector3(700, 0, -50)}],
		"rewards": {"gold": 800, "xp": 1000, "items": {"rune_crystal": 2,
				"elixir_might": 1}, "reputation": {"aurelion": 50}},
		"dialogue": {"offer": ["North, at the gate. Kill the king, open the road to the snow. Come back breathing — that part is an order."],
			"progress": ["When he roars, the dust moves first. Dodge the dust."],
			"complete": ["Floor 3. Frostreach. The Queen's footprints go up into the snow — and now, so do yours."]}},
	{"id": "f3_first_frost", "kind": "side", "village": "aurelion",
		"category": "floor3", "floor": 3,
		"title": "First Frost", "giver": "Pell the Lookout",
		"giver_pos": Vector3(1382, 0, 22), "prereq": "",
		"story": "Frostreach does not greet climbers; it tests them. Pell keeps Lookout Camp and wants the frozen lake checked and its frost wolves thinned before anyone trusts the ice.",
		"objectives": [
			{"type": "visit", "target": "frozen_lake", "count": 1, "radius": 18.0,
				"label": "Cross to the frozen lake west of Lookout Camp",
				"pos": Vector3(1374, 0, -8)},
			{"type": "kill", "target": "frost_wolf", "count": 2,
				"label": "Thin the frost wolves around the lake",
				"pos": Vector3(1366, 0, -18)}],
		"rewards": {"gold": 400, "xp": 560, "items": {"hp_potion": 2},
			"reputation": {"aurelion": 20}},
		"dialogue": {"offer": ["Welcome to Frostreach, climber. Mind the lake — it minds you back."],
			"progress": ["Wolves first, sightseeing second. The aurora will wait; it is patient."],
			"complete": ["Lake checked, wolves thinned. Frostreach approves of you. Provisionally. Sanna, east, will want the rest of the story."]}},
	{"id": "f3_frozen_falls_signal", "kind": "side", "village": "aurelion",
		"category": "floor3", "floor": 3,
		"title": "The Frozen Falls Signal", "giver": "Sanna the Cairnkeeper",
		"giver_pos": Vector3(1424, 0, 14), "prereq": "f3_first_frost",
		"story": "Sanna stacks a cairn for every climber Frostreach keeps. Her signal cairn by the Frozen Falls has fallen — or been pushed. The skeletons in the east pines are her first suspects.",
		"objectives": [
			{"type": "visit", "target": "frozen_falls", "count": 1,
				"radius": 16.0, "label": "Reach the Frozen Falls east of the gate road",
				"pos": Vector3(1442, 0, 8)},
			{"type": "kill", "target": "skeleton", "count": 2,
				"label": "Clear skeletons from the falls path",
				"pos": Vector3(1436, 0, -2)}],
		"rewards": {"gold": 460, "xp": 620, "items": {"elixir_stone": 1},
			"reputation": {"aurelion": 20}},
		"dialogue": {"offer": ["East, to the falls. If my cairn is down, something with hands put it down. Bones have hands."],
			"progress": ["Follow the ice that sings. You will hear the falls before you see them — frozen, they still hum."],
			"complete": ["Cairn standing, path clear. The next stone I stack will not have your name on it."]}},
	{"id": "f3_cairns_of_the_aurora", "kind": "side", "village": "aurelion",
		"category": "floor3", "floor": 3,
		"title": "Cairns of the Aurora", "giver": "Pell the Lookout",
		"giver_pos": Vector3(1382, 0, 22), "prereq": "f3_frozen_falls_signal",
		"story": "On aurora nights the north cairns glow green from inside. Pell swears the light moves between them. He wants eyes on the cairns — and the wolves that den beneath them dealt with.",
		"objectives": [
			{"type": "visit", "target": "aurora_cairns", "count": 1,
				"radius": 16.0, "label": "Survey the Aurora Cairns in the north-east",
				"pos": Vector3(1424, 0, -34)},
			{"type": "kill", "target": "frost_wolf", "count": 2,
				"label": "Drive frost wolves from the cairn dens",
				"pos": Vector3(1418, 0, -34)}],
		"rewards": {"gold": 520, "xp": 700, "items": {"aether_shard": 1,
				"mp_potion": 2}, "reputation": {"aurelion": 25}},
		"dialogue": {"offer": ["North-east cairns. Count the green lights. If you count more than three, run back and tell me slowly."],
			"progress": ["The wolves den where the light is warmest. Of course they do."],
			"complete": ["Three lights, no more. Good. Whatever walks the cairns, it is not walking tonight."]}},
	{"id": "f3_crystal_choir", "kind": "side", "village": "aurelion",
		"category": "floor3", "floor": 3,
		"title": "The Crystal Choir", "giver": "Sanna the Cairnkeeper",
		"giver_pos": Vector3(1424, 0, 14), "prereq": "f3_cairns_of_the_aurora",
		"story": "The ice-crystal clusters east of the gate road ring when the wind turns — Sanna calls it the choir. Lately the skeletons ring them too, on purpose, to draw climbers off the road.",
		"objectives": [
			{"type": "visit", "target": "crystal_choir", "count": 1,
				"radius": 14.0, "label": "Reach the crystal cluster east of the gate road",
				"pos": Vector3(1430, 0, -4)},
			{"type": "kill", "target": "skeleton", "count": 3,
				"label": "Silence the skeleton bell-ringers",
				"pos": Vector3(1428, 0, -12)}],
		"rewards": {"gold": 580, "xp": 780, "items": {"rune_teal": 1},
			"reputation": {"aurelion": 25}},
		"dialogue": {"offer": ["If the crystals sing and nothing is touching them, that is wind. If they sing in rhythm, that is bait."],
			"progress": ["East cluster. Break the rhythm, not the crystals — the choir is older than the castle."],
			"complete": ["Wind-song only now. The road is honest again."]}},
	{"id": "f3_whiteout_patrol", "kind": "side", "village": "aurelion",
		"category": "floor3", "floor": 3,
		"title": "Whiteout Patrol", "giver": "Pell the Lookout",
		"giver_pos": Vector3(1382, 0, 22), "prereq": "f3_crystal_choir",
		"story": "Before anyone faces Sleetmother, the gate road must hold in a whiteout. Pell orders one full patrol: wolves on the lake side, skeletons on the road itself.",
		"objectives": [
			{"type": "kill", "target": "frost_wolf", "count": 3,
				"label": "Patrol: drive off frost wolves west of the road",
				"pos": Vector3(1370, 0, -16)},
			{"type": "kill", "target": "skeleton", "count": 3,
				"label": "Patrol: clear skeletons from the gate road",
				"pos": Vector3(1400, 0, -24)}],
		"rewards": {"gold": 680, "xp": 900, "items": {"hp_potion": 2,
				"elixir_stone": 1}, "reputation": {"aurelion": 35}},
		"dialogue": {"offer": ["Sleetmother can wait one patrol. Roads first — in a whiteout, the road is the only sentence that matters."],
			"progress": ["Both sides of the road, all the way north. Count your potions before she counts them for you."],
			"complete": ["Road held. Now the Warden has nowhere to hide behind."]}},
	{"id": "f3_sleetmother_preview", "kind": "side", "village": "aurelion",
		"category": "floor3", "floor": 3,
		"title": "Sleetmother, Warden of Frostreach",
		"giver": "Pell the Lookout",
		"giver_pos": Vector3(1382, 0, 22), "prereq": "f3_whiteout_patrol",
		"story": "Sleetmother sings at the Floor 3 gate arena, and every climber who listened is a cairn on Sanna's road. End the song and the gate opens.",
		"objectives": [
			{"type": "kill", "target": "sleetmother_warden", "count": 1,
				"label": "Defeat Sleetmother at the gate arena",
				"pos": Vector3(1400, 0, -42)},
			{"type": "visit", "target": "floor3_gate", "count": 1, "radius": 14.0,
				"label": "Stand at the open gate beyond Frostreach",
				"pos": Vector3(1400, 0, -50)}],
		"rewards": {"gold": 1000, "xp": 1300, "items": {"rune_crystal": 2,
				"healing_crystal": 1}, "reputation": {"aurelion": 60}},
		"dialogue": {"offer": ["If you hear singing, plug your ears with courage and keep walking north."],
			"progress": ["Her lullaby slows feet before it stops hearts. Keep moving."],
			"complete": ["The singing stopped. Whatever floor is next, it just heard about you."]}},
	{"id": "f4_first_footprints", "kind": "side", "village": "aurelion",
		"category": "floor4", "floor": 4,
		"title": "First Footprints", "giver": "Keeper Yara",
		"giver_pos": Vector3(2078, 0, 20), "prereq": "",
		"story": "The Verdant Ruins swallow footprints within a day. Keeper Yara of Fernshade Camp wants the lily pond checked and the fernback boars in the understory thinned before the gate road is trusted.",
		"objectives": [
			{"type": "visit", "target": "lily_pond", "count": 1,
				"radius": 16.0, "label": "Check the lily pond west of the gate road",
				"pos": Vector3(2074, 0, -8)},
			{"type": "kill", "target": "fernback_boar", "count": 2,
				"label": "Thin fernback boars in the fern understory",
				"pos": Vector3(2064, 0, 2)}],
		"rewards": {"gold": 520, "xp": 720, "items": {"hp_potion": 2,
				"antidote": 1}, "reputation": {"aurelion": 20}},
		"dialogue": {"offer": ["Welcome to the Verdant Ruins, climber. Mind where you step — the floor steps back."],
			"progress": ["Pond west, boars in the ferns. If the macaques laugh, you are close."],
			"complete": ["Pond clear, understory quiet. Bram at Vinebridge Post, east, owes you the rest of the story."]}},
	{"id": "f4_sentinel_of_vines", "kind": "side", "village": "aurelion",
		"category": "floor4", "floor": 4,
		"title": "The Sentinel of Vines", "giver": "Tinker Bram",
		"giver_pos": Vector3(2124, 0, 12), "prereq": "f4_first_footprints",
		"story": "Orun, the Vine Sentinel, still guards the Broken Colonnade in the north-west and lashes anything that walks its stones. Bram wants the colonnade surveyed and its sentinel retired.",
		"objectives": [
			{"type": "visit", "target": "broken_colonnade", "count": 1,
				"radius": 16.0, "label": "Survey the Broken Colonnade in the north-west",
				"pos": Vector3(2066, 0, -30)},
			{"type": "kill", "target": "orun_vine_sentinel", "count": 1,
				"label": "Defeat Orun, the Vine Sentinel, at the colonnade",
				"pos": Vector3(2066, 0, -24)}],
		"rewards": {"gold": 700, "xp": 900, "items": {"rune_teal": 1,
				"elixir_swift": 1}, "reputation": {"aurelion": 30}},
		"dialogue": {"offer": ["Colonnade, north-west. Orun's vine-lash paints a green ring first — when you see it, move."],
			"progress": ["Watch the ground, not the spear. The ring is the honest part."],
			"complete": ["Sentinel retired, stones surveyed. Next: the ziggurat, north-east. Something jade nests in its steps."]}},
	{"id": "f4_serpents_at_the_ziggurat", "kind": "side", "village": "aurelion",
		"category": "floor4", "floor": 4,
		"title": "Serpents at the Ziggurat", "giver": "Tinker Bram",
		"giver_pos": Vector3(2124, 0, 12), "prereq": "f4_sentinel_of_vines",
		"story": "Jade serpents nest in the Rootbound Ziggurat's mossy steps, north-east, and their venom has already put one Vinebridge porter to sleep standing up. Bram wants the steps surveyed and the nest thinned.",
		"objectives": [
			{"type": "visit", "target": "rootbound_ziggurat", "count": 1,
				"radius": 16.0, "label": "Survey the Rootbound Ziggurat in the north-east",
				"pos": Vector3(2140, 0, -30)},
			{"type": "kill", "target": "jade_serpent", "count": 2,
				"label": "Thin the jade serpents nesting in the ziggurat steps",
				"pos": Vector3(2132, 0, -24)}],
		"rewards": {"gold": 760, "xp": 980, "items": {"antidote": 2,
				"elixir_swift": 1}, "reputation": {"aurelion": 30}},
		"dialogue": {"offer": ["Ziggurat, north-east. Green on green — watch the steps, not the doorway. The doorway only glows."],
			"progress": ["If it shines like wet jade, it is not moss. Step back, then strike."],
			"complete": ["Steps clear, porter awake. Yara has been watching the sporecaps glow — she will want your eyes next."]}},
	{"id": "f4_sporecap_hollow", "kind": "side", "village": "aurelion",
		"category": "floor4", "floor": 4,
		"title": "The Sporecap Hollow", "giver": "Keeper Yara",
		"giver_pos": Vector3(2078, 0, 20),
		"prereq": "f4_serpents_at_the_ziggurat",
		"story": "South-west of Fernshade, the sporecap mushrooms of the Hollow glow brighter every night — and ruin skeletons have started standing in the ring, facing inward, waiting. Yara wants the Hollow checked and its watchers broken.",
		"objectives": [
			{"type": "visit", "target": "sporecap_hollow", "count": 1,
				"radius": 14.0, "label": "Reach the Sporecap Hollow south-west of Fernshade Camp",
				"pos": Vector3(2062, 0, 36)},
			{"type": "kill", "target": "skeleton", "count": 3,
				"label": "Break the skeleton watchers in the sporecap ring",
				"pos": Vector3(2066, 0, 30)}],
		"rewards": {"gold": 820, "xp": 1060, "items": {"aether_shard": 1,
				"mp_potion": 2}, "reputation": {"aurelion": 35}},
		"dialogue": {"offer": ["South-west, where the caps glow teal. If the skeletons are facing the ring, do not stand in the middle of it."],
			"progress": ["The Hollow hums after rain. Bones hum back. Break the harmony."],
			"complete": ["The glow is settling and nothing stands in the ring. Bram wants one patrol before anyone knocks on the throne."]}},
	{"id": "f4_rootbound_patrol", "kind": "side", "village": "aurelion",
		"category": "floor4", "floor": 4,
		"title": "Rootbound Patrol", "giver": "Tinker Bram",
		"giver_pos": Vector3(2124, 0, 12), "prereq": "f4_sporecap_hollow",
		"story": "Before anyone faces Vesskar, the gate road itself must hold. Bram orders one full patrol: fernback boars in the understory and a jade serpent on the road's east flank.",
		"objectives": [
			{"type": "kill", "target": "fernback_boar", "count": 2,
				"label": "Patrol: thin fernback boars in the understory",
				"pos": Vector3(2070, 0, -12)},
			{"type": "kill", "target": "jade_serpent", "count": 1,
				"label": "Patrol: clear the jade serpent from the road's east flank",
				"pos": Vector3(2124, 0, -8)}],
		"rewards": {"gold": 900, "xp": 1180, "items": {"hp_potion": 2,
				"elixir_might": 1}, "reputation": {"aurelion": 40}},
		"dialogue": {"offer": ["Vesskar can wait one patrol. Roads first — roads are how climbers come home."],
			"progress": ["Both sides of the road, all the way north. Count your antidotes before he counts them for you."],
			"complete": ["Road held. Now the Rootbound King has nowhere to hide behind. Yara will say his name for you."]}},
	{"id": "f4_rootbound_king", "kind": "side", "village": "aurelion",
		"category": "floor4", "floor": 4,
		"title": "Vesskar, the Rootbound King", "giver": "Keeper Yara",
		"giver_pos": Vector3(2078, 0, 20), "prereq": "f4_rootbound_patrol",
		"story": "Vesskar holds the Floor 4 gate arena, rooted to a throne the jungle grew through. End the old king's watch and the gate to the next floor opens.",
		"objectives": [
			{"type": "kill", "target": "vesskar_rootbound_king", "count": 1,
				"label": "Defeat Vesskar, the Rootbound King, at the gate arena",
				"pos": Vector3(2100, 0, -42)},
			{"type": "visit", "target": "floor4_gate", "count": 1,
				"radius": 14.0, "label": "Stand at the open gate beyond the Verdant Ruins",
				"pos": Vector3(2100, 0, -50)}],
		"rewards": {"gold": 1200, "xp": 1600, "items": {"rune_crystal": 2,
				"healing_crystal": 1}, "reputation": {"aurelion": 60}},
		"dialogue": {"offer": ["North, at the gate. When the roots ring the ground, jump the quake. Come back breathing."],
			"progress": ["His quake is telegraphed in green. The jungle warns its own."],
			"complete": ["The throne is empty and the gate stands open. Whatever floor is next, it just heard the roots snap."]}},
	{"id": "f5_first_ash", "kind": "side", "village": "aurelion",
		"category": "floor5", "floor": 5,
		"title": "First Ash", "giver": "Ashwarden Kaia",
		"giver_pos": Vector3(2778, 0, 20), "prereq": "",
		"story": "Emberfall Caldera does not greet climbers; it smoulders at them. Ashwarden Kaia of Cinderwatch Camp wants the Magma Mirror checked and the cinder hounds on its shore thinned before the gate road is trusted.",
		"objectives": [
			{"type": "visit", "target": "magma_mirror", "count": 1,
				"radius": 14.0, "label": "Check the Magma Mirror from its basalt stepping-stones (the bright ground burns)",
				"pos": Vector3(2779, 0, -8)},
			{"type": "kill", "target": "cinder_hound", "count": 2,
				"label": "Thin cinder hounds around the Magma Mirror",
				"pos": Vector3(2764, 0, 2)}],
		"rewards": {"gold": 640, "xp": 880, "items": {"hp_potion": 2,
				"elixir_stone": 1}, "reputation": {"aurelion": 20}},
		"dialogue": {"offer": ["Welcome to Emberfall Caldera, climber. Mind the bright ground — it minds you back."],
			"progress": ["Mirror west, hounds on the black shore. Cross on the pale basalt stones only — the bright ground warns, then it burns."],
			"complete": ["Mirror checked, shore quiet. The caldera approves of you. Provisionally. Next, the spires north-west — something announces itself there."]}},
	{"id": "f5_cinder_herald", "kind": "side", "village": "aurelion",
		"category": "floor5", "floor": 5,
		"title": "The Cinder Herald", "giver": "Ashwarden Kaia",
		"giver_pos": Vector3(2778, 0, 20), "prereq": "f5_first_ash",
		"story": "Vorath, the Cinder Herald, holds the Obsidian Spires in the north-west and erupts the ground under anything that walks his black glass. Kaia wants the spires surveyed and their herald silenced.",
		"objectives": [
			{"type": "visit", "target": "obsidian_spires", "count": 1,
				"radius": 16.0, "label": "Survey the Obsidian Spires in the north-west",
				"pos": Vector3(2764, 0, -30)},
			{"type": "kill", "target": "vorath_cinder_herald", "count": 1,
				"label": "Defeat Vorath, the Cinder Herald, at the spires",
				"pos": Vector3(2766, 0, -24)}],
		"rewards": {"gold": 860, "xp": 1100, "items": {"rune_crystal": 1,
				"elixir_might": 1}, "reputation": {"aurelion": 30}},
		"dialogue": {"offer": ["Spires, north-west. Vorath paints an orange ring before he erupts — when you see it, move."],
			"progress": ["Watch the ground, not the herald. The ring is the honest part."],
			"complete": ["Herald silenced, spires surveyed. Sef at Ventkeeper's Rest, east, keeps the sulfur side of this floor — hear him before the mountain hears you."]}},
	{"id": "f5_sulfur_vents", "kind": "side", "village": "aurelion",
		"category": "floor5", "floor": 5,
		"title": "The Sulfur Vents", "giver": "Ventkeeper Sef",
		"giver_pos": Vector3(2832, 0, 26), "prereq": "f5_cinder_herald",
		"story": "East of the gate road the sulfur vents breathe yellow steam, and emberback boars root in the warm ash around them. Ventkeeper Sef reads the vents like weather and wants them checked and the boars thinned before an eruption does the thinning.",
		"objectives": [
			{"type": "visit", "target": "sulfur_vents", "count": 1,
				"radius": 16.0, "label": "Check the Sulfur Vents east of the gate road (cross the lava channel on its basalt slab)",
				"pos": Vector3(2834, 0, 8)},
			{"type": "kill", "target": "emberback_boar", "count": 2,
				"label": "Thin emberback boars in the warm ash by the vents",
				"pos": Vector3(2824, 0, -8)}],
		"rewards": {"gold": 940, "xp": 1220, "items": {"antidote": 2,
				"elixir_stone": 1}, "reputation": {"aurelion": 30}},
		"dialogue": {"offer": ["Kaia sends me climbers who still have eyebrows. Good. Vents east — mind the channel, cross on the pale slab, and do not breathe the yellow steam deep."],
			"progress": ["Boars love the warm ash. The vents love nobody. Keep both at arm's length."],
			"complete": ["Vents breathing steady, boars thinned. North-east next: the basalt columns. Something there drills in the ash."]}},
	{"id": "f5_basalt_columns", "kind": "side", "village": "aurelion",
		"category": "floor5", "floor": 5,
		"title": "The Basalt Columns", "giver": "Ventkeeper Sef",
		"giver_pos": Vector3(2832, 0, 26), "prereq": "f5_sulfur_vents",
		"story": "The basalt columns in the north-east are the caldera's organ pipes, and caldera skeletons have started standing between them in ranks, facing the gate. Sef wants the columns surveyed and the ranks broken.",
		"objectives": [
			{"type": "visit", "target": "basalt_columns", "count": 1,
				"radius": 16.0, "label": "Survey the Basalt Columns in the north-east",
				"pos": Vector3(2840, 0, -30)},
			{"type": "kill", "target": "skeleton", "count": 3,
				"label": "Break the skeleton ranks between the columns",
				"pos": Vector3(2834, 0, -24)}],
		"rewards": {"gold": 1020, "xp": 1340, "items": {"aether_shard": 1,
				"mp_potion": 2}, "reputation": {"aurelion": 35}},
		"dialogue": {"offer": ["Columns, north-east. If the bones are standing in ranks, they are waiting for orders. Make sure the orders never arrive."],
			"progress": ["Count the columns if you like. I count the gaps between them — that is where they stand."],
			"complete": ["Ranks broken, columns quiet. Kaia wants one patrol of the gate road before anyone knocks on the crown."]}},
	{"id": "f5_caldera_patrol", "kind": "side", "village": "aurelion",
		"category": "floor5", "floor": 5,
		"title": "Caldera Patrol", "giver": "Ashwarden Kaia",
		"giver_pos": Vector3(2778, 0, 20), "prereq": "f5_basalt_columns",
		"story": "Before anyone faces Pyrax, the gate road itself must hold. Kaia orders one full patrol: cinder hounds on the black shore and an emberback boar on the road's east flank.",
		"objectives": [
			{"type": "kill", "target": "cinder_hound", "count": 2,
				"label": "Patrol: thin cinder hounds west of the gate road",
				"pos": Vector3(2770, 0, -21)},
			{"type": "kill", "target": "emberback_boar", "count": 1,
				"label": "Patrol: clear the emberback boar from the road's east flank",
				"pos": Vector3(2824, 0, -8)}],
		"rewards": {"gold": 1120, "xp": 1480, "items": {"hp_potion": 2,
				"elixir_might": 1}, "reputation": {"aurelion": 40}},
		"dialogue": {"offer": ["Pyrax can wait one patrol. Roads first — roads are how climbers come home, even over lava."],
			"progress": ["Both sides of the road, all the way north. Count your potions before he counts them for you."],
			"complete": ["Road held. Now the Caldera Tyrant has nowhere to hide behind."]}},
	{"id": "f5_pyrax_preview", "kind": "side", "village": "aurelion",
		"category": "floor5", "floor": 5,
		"title": "Pyrax, the Caldera Tyrant",
		"giver": "Ashwarden Kaia",
		"giver_pos": Vector3(2778, 0, 20), "prereq": "f5_caldera_patrol",
		"story": "Pyrax holds the Floor 5 gate arena, crowned in the caldera's throat. End the tyrant's watch and the gate onward opens.",
		"objectives": [
			{"type": "kill", "target": "pyrax_caldera_tyrant", "count": 1,
				"label": "Defeat Pyrax, the Caldera Tyrant, at the gate arena",
				"pos": Vector3(2800, 0, -42)},
			{"type": "visit", "target": "floor5_gate", "count": 1,
				"radius": 14.0, "label": "Stand at the open gate beyond Emberfall Caldera",
				"pos": Vector3(2800, 0, -50)}],
		"rewards": {"gold": 1450, "xp": 1950, "items": {"rune_crystal": 2,
				"healing_crystal": 1}, "reputation": {"aurelion": 60}},
		"dialogue": {"offer": ["North, at the gate. When the magma rings the ground, jump the quake. Come back breathing."],
			"progress": ["His quake is telegraphed in orange. The caldera warns its own."],
			"complete": ["The crown is cold and the gate stands open. Whatever floor is next, it just felt the mountain shrug."]}},
	{"id": "f6_first_wind", "kind": "side", "village": "aurelion",
		"category": "floor6", "floor": 6,
		"title": "First Wind", "giver": "Windkeeper Nia",
		"giver_pos": Vector3(3478, 0, 20), "prereq": "",
		"story": "The Skyreef Isles do not greet climbers; the wind interviews them. Windkeeper Nia of Galehaven Roost wants the sky-pool checked and the gale hounds on its shore thinned before the gate road is trusted. The gust lanes blow on a cycle — banners snap and a cyan ring warns before each gust; shelter behind the lee stones or brace.",
		"objectives": [
			{"type": "visit", "target": "sky_pool", "count": 1,
				"radius": 16.0, "label": "Check the sky-pool west of the gate road",
				"pos": Vector3(3474, 0, -8)},
			{"type": "kill", "target": "gale_hound", "count": 2,
				"label": "Thin gale hounds around the sky-pool",
				"pos": Vector3(3464, 0, 2)}],
		"rewards": {"gold": 760, "xp": 1040, "items": {"hp_potion": 2,
				"elixir_swift": 1}, "reputation": {"aurelion": 20}},
		"dialogue": {"offer": ["Welcome to the Skyreef Isles, climber. Mind the edge — the wind minds you back. Pool west, hounds on the pale shore."],
			"progress": ["If your cloak snaps sideways, you are close. When the banners crack and the ring closes, shelter behind a lee stone or brace — the gust shoves, it does not ask."],
			"complete": ["Pool checked, shore quiet. The isles approve of you. Provisionally. Next, the Gale Spires north-west — something tolls the weather there."]}},
	{"id": "f6_gale_warden", "kind": "side", "village": "aurelion",
		"category": "floor6", "floor": 6,
		"title": "The Gale Warden", "giver": "Windkeeper Nia",
		"giver_pos": Vector3(3478, 0, 20), "prereq": "f6_first_wind",
		"story": "Vey, the Gale Warden, holds the Gale Spires in the north-west and bursts the wind outward under anything that walks his sky-coral. Nia wants the spires surveyed and their warden retired.",
		"objectives": [
			{"type": "visit", "target": "gale_spires", "count": 1,
				"radius": 16.0, "label": "Survey the Gale Spires in the north-west",
				"pos": Vector3(3464, 0, -30)},
			{"type": "kill", "target": "vey_gale_warden", "count": 1,
				"label": "Defeat Vey, the Gale Warden, at the spires",
				"pos": Vector3(3466, 0, -24)}],
		"rewards": {"gold": 1000, "xp": 1300, "items": {"rune_crystal": 1,
				"elixir_swift": 1}, "reputation": {"aurelion": 30}},
		"dialogue": {"offer": ["Spires, north-west. Vey paints a cyan ring before the burst — when you see it, move or jump."],
			"progress": ["Watch the ground, not the warden. The ring is the honest part; the wind lies for fun."],
			"complete": ["Warden retired, spires surveyed. Lior at Kitewatch Rest, east, reads this floor's weather — hear him before the mountain of wind hears you."]}},
	{"id": "f6_kites_over_lookout", "kind": "side", "village": "aurelion",
		"category": "floor6", "floor": 6,
		"title": "Kites over the Lookout", "giver": "Kitemaster Lior",
		"giver_pos": Vector3(3532, 0, 26), "prereq": "f6_gale_warden",
		"story": "East of the gate road the Windward Lookout watches the gate, and cloudback boars have taken to rooting in its lee where the gust lane cannot reach them. Kitemaster Lior flies signal kites from Kitewatch Rest and wants the lookout checked and the boars thinned before a kite-line snaps over the road.",
		"objectives": [
			{"type": "visit", "target": "windward_lookout", "count": 1,
				"radius": 16.0, "label": "Check the Windward Lookout north-east (cross the east gust lane between gusts, or shelter at its lee stone)",
				"pos": Vector3(3540, 0, -28)},
			{"type": "kill", "target": "cloudback_boar", "count": 2,
				"label": "Thin cloudback boars in the windward grass",
				"pos": Vector3(3524, 0, -8)}],
		"rewards": {"gold": 1080, "xp": 1420, "items": {"antidote": 2,
				"elixir_swift": 1}, "reputation": {"aurelion": 30}},
		"dialogue": {"offer": ["Nia sends me climbers who still have their hats. Good. Lookout north-east — mind the east lane: banners first, gust second, dignity third."],
			"progress": ["Boars love the lee grass. The gust lane loves nobody. Cross on the warning, shelter on the lee stone, never argue mid-gust."],
			"complete": ["Lookout clear, kites flying true. South-east next: Banner Hollow. Something there stands in ranks, facing the wind."]}},
	{"id": "f6_banner_hollow", "kind": "side", "village": "aurelion",
		"category": "floor6", "floor": 6,
		"title": "The Banner Hollow", "giver": "Kitemaster Lior",
		"giver_pos": Vector3(3532, 0, 26),
		"prereq": "f6_kites_over_lookout",
		"story": "South-east of Kitewatch, the Banner Hollow holds every standard the Skyreef ever tore down — and reef skeletons have started standing among the poles in ranks, facing into the wind, waiting. Lior wants the Hollow surveyed and its ranks broken.",
		"objectives": [
			{"type": "visit", "target": "banner_hollow", "count": 1,
				"radius": 14.0, "label": "Survey the Banner Hollow south-east of Kitewatch Rest",
				"pos": Vector3(3538, 0, 36)},
			{"type": "kill", "target": "skeleton", "count": 3,
				"label": "Break the skeleton ranks among the banner poles",
				"pos": Vector3(3534, 0, 30)}],
		"rewards": {"gold": 1160, "xp": 1540, "items": {"aether_shard": 1,
				"mp_potion": 2}, "reputation": {"aurelion": 35}},
		"dialogue": {"offer": ["Hollow, south-east. If the bones are standing in ranks, they are waiting for a gust to carry orders. Make sure the orders never arrive."],
			"progress": ["Count the torn banners if you like. I count the gaps between the poles — that is where they stand."],
			"complete": ["Ranks broken, banners quiet. Nia wants one patrol of the gate road before anyone knocks on the sovereign's court."]}},
	{"id": "f6_skyreef_patrol", "kind": "side", "village": "aurelion",
		"category": "floor6", "floor": 6,
		"title": "Skyreef Patrol", "giver": "Windkeeper Nia",
		"giver_pos": Vector3(3478, 0, 20),
		"prereq": "f6_banner_hollow",
		"story": "Before anyone faces Aureth, the gate road itself must hold — gust lanes and all. Nia orders one full patrol: gale hounds west of the road and a cloudback boar on its east flank.",
		"objectives": [
			{"type": "kill", "target": "gale_hound", "count": 2,
				"label": "Patrol: thin gale hounds west of the gate road",
				"pos": Vector3(3470, 0, -21)},
			{"type": "kill", "target": "cloudback_boar", "count": 1,
				"label": "Patrol: clear the cloudback boar from the road's east flank",
				"pos": Vector3(3524, 0, -8)}],
		"rewards": {"gold": 1280, "xp": 1700, "items": {"hp_potion": 2,
				"elixir_swift": 1}, "reputation": {"aurelion": 40}},
		"dialogue": {"offer": ["Aureth can wait one patrol. Roads first — even roads the wind keeps trying to move."],
			"progress": ["Both sides of the road, all the way north. Time the north lane's gust before the arena — she will not wait for the weather."],
			"complete": ["Road held. Now the Skyreef Sovereign has nowhere to hide behind."]}},
	{"id": "f6_aureth_preview", "kind": "side", "village": "aurelion",
		"category": "floor6", "floor": 6,
		"title": "Aureth, the Skyreef Sovereign",
		"giver": "Windkeeper Nia",
		"giver_pos": Vector3(3478, 0, 20),
		"prereq": "f6_skyreef_patrol",
		"story": "Aureth holds the Floor 6 gate arena where the wind changes its mind. End the sovereign's watch and the gate onward opens.",
		"objectives": [
			{"type": "kill", "target": "aureth_skyreef_sovereign", "count": 1,
				"label": "Defeat Aureth, the Skyreef Sovereign, at the gate arena",
				"pos": Vector3(3500, 0, -42)},
			{"type": "visit", "target": "floor6_gate", "count": 1,
				"radius": 14.0, "label": "Stand at the open gate beyond the Skyreef Isles",
				"pos": Vector3(3500, 0, -50)}],
		"rewards": {"gold": 1700, "xp": 2300, "items": {"rune_crystal": 2,
				"healing_crystal": 1}, "reputation": {"aurelion": 60}},
		"dialogue": {"offer": ["North, at the gate. When the cyan ring closes on the ground, jump the cyclone. Come back breathing."],
			"progress": ["Her cyclone is telegraphed in cyan. The Skyreef warns its own — mostly."],
			"complete": ["The banners bow the other way now and the gate stands open. Whatever floor is next, it just felt the wind turn."]}},
	{"id": "f7_first_bell", "kind": "side", "village": "aurelion",
		"category": "floor7", "floor": 7,
		"title": "First Bell", "giver": "Bellkeeper Neris",
		"giver_pos": Vector3(4178, 0, 20), "prereq": "",
		"story": "The Sunken Choir flooded mid-hymn and never drained, and the tide still rises on a cycle. Bellkeeper Neris of Cantor's Landing wants the Drowned Nave checked and the tide hounds in its shallows thinned before the causeway is trusted. When the bells toll under the water and the aqua ring closes, the flood is coming — climb onto a pew or take the aisle.",
		"objectives": [
			{"type": "visit", "target": "drowned_nave", "count": 1,
				"radius": 16.0,
				"label": "Check the Drowned Nave west of the causeway (pews and aisle stay dry in flood)",
				"pos": Vector3(4174, 0, -8)},
			{"type": "kill", "target": "tide_hound", "count": 2,
				"label": "Thin tide hounds in the nave shallows",
				"pos": Vector3(4164, 0, 2)}],
		"rewards": {"gold": 900, "xp": 1220, "items": {"hp_potion": 2,
				"mp_potion": 1}, "reputation": {"aurelion": 20}},
		"dialogue": {"offer": ["Welcome to the Sunken Choir, climber. Mind the pews — they bite less than the hounds, and they stay dry when the tide rises. Nave west, shallows first."],
			"progress": ["If you hear a bell under the water, you are close. If the ring closes round your boots, the flood is next — pew, aisle or causeway, in that order."],
			"complete": ["Nave checked, shallows quiet. The choir approves. Provisionally. Next, the Sunken Belfry north-west — something dives for its bells."]}},
	{"id": "f7_bell_diver", "kind": "side", "village": "aurelion",
		"category": "floor7", "floor": 7,
		"title": "The Bell-Diver", "giver": "Bellkeeper Neris",
		"giver_pos": Vector3(4178, 0, 20), "prereq": "f7_first_bell",
		"story": "Thren, the Bell-Diver, holds the Sunken Belfry in the north-west and tolls its drowned bells outward under anything that walks his ring of standing stones. Neris wants the belfry surveyed and its diver retired.",
		"objectives": [
			{"type": "visit", "target": "sunken_belfry", "count": 1,
				"radius": 16.0, "label": "Survey the Sunken Belfry in the north-west",
				"pos": Vector3(4164, 0, -30)},
			{"type": "kill", "target": "thren_bell_diver", "count": 1,
				"label": "Defeat Thren, the Bell-Diver, at the belfry ring",
				"pos": Vector3(4166, 0, -24)}],
		"rewards": {"gold": 1180, "xp": 1520, "items": {"rune_crystal": 1,
				"mp_potion": 2}, "reputation": {"aurelion": 30}},
		"dialogue": {"offer": ["Belfry, north-west. Thren paints an aqua ring before the toll lands — when you see it, move or jump."],
			"progress": ["Watch the ground, not the diver. The ring is the honest part; the bells keep secrets."],
			"complete": ["Diver retired, belfry surveyed. Maren at Tidekeeper's Rest, east, reads this floor's tide — hear her before the water hears you."]}},
	{"id": "f7_organ_steps", "kind": "side", "village": "aurelion",
		"category": "floor7", "floor": 7,
		"title": "The Organ Steps", "giver": "Tidekeeper Maren",
		"giver_pos": Vector3(4232, 0, 26), "prereq": "f7_bell_diver",
		"story": "East of the causeway the Organ Steps play themselves when the tide turns, and mireback boars root in the lagoon mud below the pipes. Tidekeeper Maren keeps the tide gauges at Tidekeeper's Rest and wants the steps checked and the boars thinned before a flood takes the dock planks.",
		"objectives": [
			{"type": "visit", "target": "organ_steps", "count": 1,
				"radius": 16.0,
				"label": "Check the Organ Steps north-east (cross the lagoon on its pearl stones when the tide rises)",
				"pos": Vector3(4240, 0, -28)},
			{"type": "kill", "target": "mireback_boar", "count": 2,
				"label": "Thin mireback boars in the lagoon mud",
				"pos": Vector3(4224, 0, -8)}],
		"rewards": {"gold": 1260, "xp": 1660, "items": {"antidote": 2,
			"mp_potion": 1}, "reputation": {"aurelion": 30}},
		"dialogue": {"offer": ["Neris sends me climbers who can still swim. Good. Organ Steps north-east — mind the lagoon: bells first, rising water second, dignity third."],
			"progress": ["Boars love the warm mud. The flood loves nobody. Cross on the pearl stones, wait out the rise on high ground, never argue mid-flood."],
			"complete": ["Steps checked, pipes quiet. South-east next: the Drowned Stalls. Something there stands in ranks, facing the tide."]}},
	{"id": "f7_drowned_stalls", "kind": "side", "village": "aurelion",
		"category": "floor7", "floor": 7,
		"title": "The Drowned Stalls", "giver": "Tidekeeper Maren",
		"giver_pos": Vector3(4232, 0, 26),
		"prereq": "f7_organ_steps",
		"story": "South-east of Tidekeeper's Rest, the Drowned Stalls hold every market the choir ever flooded — and choir skeletons have started standing between the canopies in ranks, facing the water, waiting. Maren wants the stalls surveyed and their ranks broken.",
		"objectives": [
			{"type": "visit", "target": "drowned_stalls", "count": 1,
				"radius": 14.0,
				"label": "Survey the Drowned Stalls south-east of Tidekeeper's Rest",
				"pos": Vector3(4238, 0, 36)},
			{"type": "kill", "target": "skeleton", "count": 3,
				"label": "Break the skeleton ranks between the stall canopies",
				"pos": Vector3(4234, 0, 30)}],
		"rewards": {"gold": 1360, "xp": 1800, "items": {"aether_shard": 1,
			"mp_potion": 2}, "reputation": {"aurelion": 35}},
		"dialogue": {"offer": ["Stalls, south-east. If the bones are standing in ranks, they are waiting for the tide to carry orders. Make sure the orders never arrive."],
			"progress": ["Count the pearl strings if you like. I count the gaps between the canopies — that is where they stand."],
			"complete": ["Ranks broken, stalls quiet. Neris wants one patrol of the causeway before anyone knocks on the conductor's gate."]}},
	{"id": "f7_choir_patrol", "kind": "side", "village": "aurelion",
		"category": "floor7", "floor": 7,
		"title": "Sunken Choir Patrol", "giver": "Bellkeeper Neris",
		"giver_pos": Vector3(4178, 0, 20),
		"prereq": "f7_drowned_stalls",
		"story": "Before anyone faces Vespera, the causeway itself must hold — flood cycle and all. Neris orders one full patrol: tide hounds west of the causeway and a mireback boar on its east flank.",
		"objectives": [
			{"type": "kill", "target": "tide_hound", "count": 2,
				"label": "Patrol: thin tide hounds west of the causeway",
				"pos": Vector3(4170, 0, -21)},
			{"type": "kill", "target": "mireback_boar", "count": 1,
				"label": "Patrol: clear the mireback boar from the causeway's east flank",
				"pos": Vector3(4224, 0, -8)}],
		"rewards": {"gold": 1500, "xp": 1980, "items": {"hp_potion": 2,
			"mp_potion": 1}, "reputation": {"aurelion": 40}},
		"dialogue": {"offer": ["Vespera can wait one patrol. Causeways first — even causeways the tide keeps trying to take back."],
			"progress": ["Both sides of the road, all the way north. Time the north tide before the arena — she will not wait for the water."],
			"complete": ["Causeway held. Now the Voice of the Deep Choir has nowhere to hide behind."]}},
	{"id": "f7_vespera_preview", "kind": "side", "village": "aurelion",
		"category": "floor7", "floor": 7,
		"title": "Vespera, Voice of the Deep Choir",
		"giver": "Bellkeeper Neris",
		"giver_pos": Vector3(4178, 0, 20), "prereq": "f7_choir_patrol",
		"story": "Vespera holds the Floor 7 gate arena where the hymn went under. End the conductor's watch and the gate onward opens.",
		"objectives": [
			{"type": "kill", "target": "vespera_deep_choir", "count": 1,
				"label": "Defeat Vespera, Voice of the Deep Choir, at the gate arena",
				"pos": Vector3(4200, 0, -42)},
			{"type": "visit", "target": "floor7_gate", "count": 1,
				"radius": 14.0,
				"label": "Stand at the open gate beyond the Sunken Choir",
				"pos": Vector3(4200, 0, -50)}],
		"rewards": {"gold": 1980, "xp": 2680, "items": {"rune_crystal": 2,
				"healing_crystal": 1}, "reputation": {"aurelion": 60}},
		"dialogue": {"offer": ["North, at the gate. When the aqua ring closes on the ground, jump the chime. Come back breathing — she collects the other kind."],
			"progress": ["Her chime is telegraphed in aqua. The choir warns its own, in harmony."],
			"complete": ["The hymn ends and the gate stands open. Whatever floor is next, it just heard the last bell."]}},
	{"id": "f8_first_starfall", "kind": "side", "village": "aurelion",
		"category": "floor8", "floor": 8,
		"title": "First Starfall", "giver": "Stargazer Iona",
		"giver_pos": Vector3(4878, 0, 20), "prereq": "",
		"story": "The Starfall Observatory never sees morning; stars fall here instead of rain, and the crystals hum before each shower. Stargazer Iona of Lensfall Camp wants the Meteor Crater checked and the star hounds on its rim thinned before the gate road is trusted.",
		"objectives": [
			{"type": "visit", "target": "meteor_crater", "count": 1,
				"radius": 16.0,
				"label": "Check the Meteor Crater west of the gate road",
				"pos": Vector3(4874, 0, -8)},
			{"type": "kill", "target": "star_hound", "count": 2,
				"label": "Thin star hounds around the crater rim",
				"pos": Vector3(4864, 0, 2)}],
		"rewards": {"gold": 1020, "xp": 1380, "items": {"hp_potion": 2,
			"mp_potion": 1}, "reputation": {"aurelion": 20}},
		"dialogue": {"offer": ["Welcome to the Starfall Observatory, climber. Mind the crystals — they sing before they fall. Crater west, hounds on the violet rim."],
			"progress": ["If the ground glitters under your boots, you are close. If it hums, look up — then move."],
			"complete": ["Crater checked, rim quiet. The stars approve. Provisionally. Next, the Crystal Orrery north-west — something polishes its lens there."]}},
	{"id": "f8_lens_warden", "kind": "side", "village": "aurelion",
		"category": "floor8", "floor": 8,
		"title": "The Lens Warden", "giver": "Stargazer Iona",
		"giver_pos": Vector3(4878, 0, 20), "prereq": "f8_first_starfall",
		"story": "Cael, the Lens Warden, holds the Crystal Orrery in the north-west and drops starfall shards on anything that walks its ring. Iona wants the orrery surveyed and its warden retired.",
		"objectives": [
			{"type": "visit", "target": "crystal_orrery", "count": 1,
				"radius": 16.0, "label": "Survey the Crystal Orrery in the north-west",
				"pos": Vector3(4864, 0, -30)},
			{"type": "kill", "target": "cael_lens_warden", "count": 1,
				"label": "Defeat Cael, the Lens Warden, at the orrery ring",
				"pos": Vector3(4866, 0, -24)}],
		"rewards": {"gold": 1340, "xp": 1720, "items": {"rune_crystal": 1,
			"mp_potion": 2}, "reputation": {"aurelion": 30}},
		"dialogue": {"offer": ["Orrery, north-west. Cael paints a violet ring before the shards land — when you see it, move or jump."],
			"progress": ["Watch the ground, not the warden. The ring is the honest part; the stars keep secrets."],
			"complete": ["Warden retired, orrery surveyed. Only the sovereign at the gate is still collecting starlight."]}},
	{"id": "f8_nyxara_preview", "kind": "side", "village": "aurelion",
		"category": "floor8", "floor": 8,
		"title": "Nyxara, the Starfall Sovereign (Preview)",
		"giver": "Stargazer Iona",
		"giver_pos": Vector3(4878, 0, 20), "prereq": "f8_lens_warden",
		"story": "Nyxara holds the Floor 8 gate arena where the fallen stars are gathered. End the sovereign's watch and the gate onward opens.",
		"objectives": [
			{"type": "kill", "target": "nyxara_starfall_sovereign", "count": 1,
				"label": "Defeat Nyxara, the Starfall Sovereign, at the gate arena",
				"pos": Vector3(4900, 0, -42)},
			{"type": "visit", "target": "floor8_gate", "count": 1,
				"radius": 14.0, "label": "Stand at the open gate beyond the Starfall Observatory",
				"pos": Vector3(4900, 0, -50)}],
		"rewards": {"gold": 2250, "xp": 3050, "items": {"rune_crystal": 2,
			"healing_crystal": 1}, "reputation": {"aurelion": 60}},
		"dialogue": {"offer": ["North, at the gate. When the violet ring closes on the ground, jump the comet crown. Come back breathing — she collects the other kind."],
			"progress": ["Her crown is telegraphed in violet. The observatory warns its own, in starlight."],
			"complete": ["The last star falls quiet and the gate stands open. Whatever floor is next, it just saw the sky go dark."]}},
]


static func centre_for_floor(floor_num: int) -> Vector3:
	return Vector3(700.0 * float(maxi(1, floor_num) - 1), 0, 0)


static func boss_def(floor_num: int) -> Dictionary:
	return (BOSSES.get(floor_num, {}) as Dictionary).duplicate(true)


static func quest_ids_for_floor(floor_num: int) -> Array:
	var out: Array = []
	for def in QUESTS:
		if int(def.floor) == floor_num:
			out.append(def.id)
	return out


## Fauna spawn plan [{data, pos}] for a floor, resolved against centre.
## Floor 2 delegates to the content-pack plan (single source); floors
## 3-8 use their FLOORn_FAUNA tables. Other floors: no authored fauna.
static func fauna_plan(floor_num: int, centre: Vector3) -> Array:
	if floor_num == 2:
		return ContentPack.fauna_spawn_plan(centre)
	if floor_num not in [3, 4, 5, 6, 7, 8]:
		return []
	var table: Array = FLOOR3_FAUNA if floor_num == 3 else \
		(FLOOR4_FAUNA if floor_num == 4 else \
		(FLOOR5_FAUNA if floor_num == 5 else \
		(FLOOR6_FAUNA if floor_num == 6 else
		(FLOOR7_FAUNA if floor_num == 7 else FLOOR8_FAUNA))))
	var plan: Array = []
	for fauna in table:
		for offset in fauna.offsets:
			var data: Dictionary = (fauna as Dictionary).duplicate(true)
			data.erase("offsets")
			plan.append({"data": data, "pos": centre + offset})
	return plan


## Mini-boss spawn plan [{data, pos, floor}] for a floor (Floor 4:
## Orun; Floor 5: Vorath; Floor 6: Vey; Floor 7: Thren; Floor 8: Cael).
## main re-crowns a fallen
## mini-boss on floor entry.
static func mini_boss_plan(floor_num: int) -> Array:
	var plan: Array = []
	for boss in MINI_BOSSES:
		if int(boss.floor) == floor_num:
			plan.append({"data": (boss as Dictionary).duplicate(true),
				"pos": boss.spawn_pos, "floor": floor_num})
	return plan


## Species counts a full fauna restock should reach: {species_id: count}.
static func fauna_targets(floor_num: int) -> Dictionary:
	var out: Dictionary = {}
	for spec in fauna_plan(floor_num, centre_for_floor(floor_num)):
		var sid := str(spec.data.id)
		out[sid] = int(out.get(sid, 0)) + 1
	return out

# ------------------------------------------------------------- lava hazard
## Floor 5 lava hazard (live): the Magma Mirror lake and both lava
## channels burn. Shapes are zone-local and match the dressing in
## _build_emberfall_caldera exactly (lake disc r=9.8 at (-30,-8);
## channel strips ~1.7 m wide along x=-13 z=-37..-15 and x=15
## z=-9..13, wiggle included in the capsule radius).
## Fairness contract: damage is TELEGRAPHED — stepping in starts a
## LAVA_WARN_SEC warning (ring + message, no damage) so a misstep is
## escapable; only staying in burns, in escalating ticks. Authored
## basalt stepping-stones / crossing slabs (LAVA_SAFE_PATHS) are
## always safe, and the gate road, camps, spawn, return portal and
## boss arena never overlap a hazard (validate() proves it).
const LAVA_WARN_SEC := 0.7       # telegraph grace before first burn
const LAVA_TICK_SEC := 0.6       # seconds between burn ticks
const LAVA_TICK_DAMAGE := 12.0   # first tick; +6 per stack, capped
const LAVA_TICK_STEP := 6.0
const LAVA_TICK_CAP := 36.0
const LAVA_NEAR_M := 2.5         # "near lava" warning band outside edge

const LAVA_HAZARDS: Array = [
	{"id": "magma_mirror", "kind": "circle",
		"centre": Vector3(-30, 0, -8), "radius": 9.8},
	{"id": "west_channel", "kind": "capsule",
		"a": Vector3(-13, 0, -36), "b": Vector3(-13, 0, -16),
		"radius": 1.9},
	{"id": "east_channel", "kind": "capsule",
		"a": Vector3(15, 0, -8), "b": Vector3(15, 0, 12),
		"radius": 1.9},
]

## Safe discs (zone-local) laid over the hazards: a stepping-stone
## causeway across the Magma Mirror (east shore -> west shore) and
## one crossing slab per channel. Dressing builds a pale basalt
## stone at each disc so the safe path reads at a glance.
const LAVA_SAFE_PATHS: Array = [
	{"id": "mirror_stone_1", "pos": Vector3(-20.5, 0, -8), "radius": 1.7},
	{"id": "mirror_stone_2", "pos": Vector3(-23.5, 0, -8), "radius": 1.6},
	{"id": "mirror_stone_3", "pos": Vector3(-26.5, 0, -8), "radius": 1.6},
	{"id": "mirror_stone_4", "pos": Vector3(-29.5, 0, -8), "radius": 1.8},
	{"id": "mirror_stone_5", "pos": Vector3(-32.5, 0, -8), "radius": 1.6},
	{"id": "mirror_stone_6", "pos": Vector3(-35.5, 0, -8), "radius": 1.6},
	{"id": "mirror_stone_7", "pos": Vector3(-38.5, 0, -8), "radius": 1.7},
	{"id": "west_channel_slab", "pos": Vector3(-13, 0, -26),
		"radius": 2.3},
	{"id": "east_channel_slab", "pos": Vector3(15, 0, 2),
		"radius": 2.3},
]


static func _seg_dist_2d(p: Vector2, a: Vector2, b: Vector2) -> Dictionary:
	var ab := b - a
	var t := 0.0
	if ab.length_squared() > 0.0001:
		t = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var closest := a + ab * t
	return {"dist": p.distance_to(closest), "closest": closest}


## Lava state at a world position on Floor 5. Returns {in_lava,
## on_safe_path, near_lava, hazard_id, edge_dist (signed: negative
## inside), push_dir (world XZ unit vector toward the nearest
## shore, for knockback out of the burn)}. Safe discs win over
## hazards; Y is the caller's business (jumping clears the burn).
static func lava_state_at(pos: Vector3,
		centre: Vector3 = FLOOR5_CENTRE) -> Dictionary:
	var local := Vector2(pos.x - centre.x, pos.z - centre.z)
	for safe in LAVA_SAFE_PATHS:
		var sp: Vector3 = safe.pos
		if local.distance_to(Vector2(sp.x, sp.z)) <= float(safe.radius):
			return {"in_lava": false, "on_safe_path": true,
				"near_lava": false, "hazard_id": "",
				"safe_id": str(safe.id), "edge_dist": 0.0,
				"push_dir": Vector3.ZERO}
	var best_edge := 1e9
	var best_id := ""
	var push := Vector2.ZERO
	for hazard in LAVA_HAZARDS:
		var edge := 0.0
		var away := Vector2.ZERO
		if str(hazard.kind) == "circle":
			var c: Vector3 = hazard.centre
			var d := local.distance_to(Vector2(c.x, c.z))
			edge = d - float(hazard.radius)
			away = (local - Vector2(c.x, c.z)).normalized() \
				if d > 0.001 else Vector2.RIGHT
		else:
			var a3: Vector3 = hazard.a
			var b3: Vector3 = hazard.b
			var seg := _seg_dist_2d(local, Vector2(a3.x, a3.z),
				Vector2(b3.x, b3.z))
			edge = float(seg.dist) - float(hazard.radius)
			away = (local - (seg.closest as Vector2)).normalized() \
				if float(seg.dist) > 0.001 else Vector2.RIGHT
		if edge < best_edge:
			best_edge = edge
			best_id = str(hazard.id)
			push = away
	return {"in_lava": best_edge < 0.0, "on_safe_path": false,
		"near_lava": best_edge >= 0.0 and best_edge <= LAVA_NEAR_M,
		"hazard_id": best_id if best_edge <= LAVA_NEAR_M else "",
		"safe_id": "", "edge_dist": best_edge,
		"push_dir": Vector3(push.x, 0, push.y)}


## Pure lava damage state machine. Feed the previous state ({} at
## first), whether the player is in lava this frame, and delta.
## Returns the new state plus {damage} for this frame (0 unless a
## burn tick lands) and {phase}: "safe" | "warning" (telegraph
## grace, no damage) | "burning" (escalating ticks). Leaving the
## lava resets stacks, so dipping a toe is free and standing in it
## is not. main.gd owns presentation (ring/message/hurt).
static func lava_step(state: Dictionary, in_lava: bool,
		delta: float) -> Dictionary:
	if not in_lava:
		return {"phase": "safe", "timer": 0.0, "tick_timer": 0.0,
			"stacks": 0, "damage": 0.0, "entered": false}
	var phase := str(state.get("phase", "safe"))
	var timer := float(state.get("timer", 0.0))
	var tick_timer := float(state.get("tick_timer", 0.0))
	var stacks := int(state.get("stacks", 0))
	var entered := phase == "safe"
	if entered:
		phase = "warning"
		timer = 0.0
		tick_timer = 0.0
		stacks = 0
	timer += delta
	var damage := 0.0
	if phase == "warning" and timer >= LAVA_WARN_SEC:
		phase = "burning"
		tick_timer = LAVA_TICK_SEC  # first tick lands at once
	if phase == "burning":
		tick_timer += delta
		while tick_timer >= LAVA_TICK_SEC:
			tick_timer -= LAVA_TICK_SEC
			damage += minf(LAVA_TICK_CAP,
				LAVA_TICK_DAMAGE + LAVA_TICK_STEP * float(stacks))
			stacks += 1
	return {"phase": phase, "timer": timer, "tick_timer": tick_timer,
		"stacks": stacks, "damage": damage, "entered": entered}


# ------------------------------------------------------------- wind hazard
## Floor 6 wind hazard (live): three gust lanes (capsules, zone-
## local) blow on a staggered deterministic cycle — calm, then a
## WIND_WARN_SEC telegraph (banners snap, cyan ring + message, NO
## push), then a WIND_GUST_SEC gust that shoves the player along
## the lane direction. Fairness contract, mirroring lava: the push
## is always telegraphed first, peak push (WIND_PUSH_SPEED) beats a
## run but not a sprint, bracing (blocking) cuts it to
## WIND_BRACE_MULT, airborne players catch it harder
## (WIND_AIR_MULT), and authored lee-stone shelters
## (WIND_SHELTERS) inside every lane negate it completely. Lanes
## blow toward the gate road / back down it — never toward the
## world edge, the arena, a camp or a quest objective (validate()
## proves the safe spots). main.gd owns presentation + the shove.
const WIND_PERIOD_SEC := 9.0    # full calm->warn->gust cycle
const WIND_CALM_SEC := 4.5      # safe crossing window each cycle
const WIND_WARN_SEC := 1.6      # telegraph grace before the gust
const WIND_GUST_SEC := 2.2      # push window (sin envelope)
const WIND_PUSH_SPEED := 7.0    # peak shove m/s (> run 5.2, < sprint 9.5)
const WIND_BRACE_MULT := 0.25   # blocking/brace counterplay
const WIND_AIR_MULT := 1.5      # airborne catches the gust harder
const WIND_NEAR_M := 3.0        # "near a gust lane" warning band

const WIND_LANES: Array = [
	{"id": "west_crosswind", "a": Vector3(-14, 0, -2),
		"b": Vector3(-14, 0, 14), "radius": 3.2,
		"dir": Vector3(1, 0, 0), "offset": 0.0},
	{"id": "east_crosswind", "a": Vector3(18, 0, -18),
		"b": Vector3(18, 0, 6), "radius": 3.2,
		"dir": Vector3(-1, 0, 0), "offset": 3.0},
	{"id": "north_crosswind", "a": Vector3(-20, 0, -33),
		"b": Vector3(12, 0, -33), "radius": 2.8,
		"dir": Vector3(0, 0, 1), "offset": 6.0},
]

## Lee-stone shelter discs (zone-local) inside the lanes: standing
## in one negates the gust. Dressing builds a standing stone slab
## + cyan ring at each disc so shelter reads at a glance.
const WIND_SHELTERS: Array = [
	{"id": "west_lee_stone", "pos": Vector3(-14, 0, 6),
		"radius": 2.2, "lane": "west_crosswind"},
	{"id": "east_lee_stone", "pos": Vector3(18, 0, -6),
		"radius": 2.2, "lane": "east_crosswind"},
	{"id": "north_lee_stone", "pos": Vector3(0, 0, -33),
		"radius": 2.2, "lane": "north_crosswind"},
]


## Pure gust cycle for one lane at time t (seconds, any clock).
## Returns {phase: "calm"|"warning"|"gust", strength01 (0 unless
## gusting, sin envelope), warn_progress (0..1 through the
## telegraph), cycle_t}. Deterministic: same t, same weather.
static func wind_cycle(t: float, offset: float = 0.0) -> Dictionary:
	var ct := fposmod(t + offset, WIND_PERIOD_SEC)
	if ct < WIND_CALM_SEC:
		return {"phase": "calm", "strength01": 0.0,
			"warn_progress": 0.0, "cycle_t": ct}
	if ct < WIND_CALM_SEC + WIND_WARN_SEC:
		return {"phase": "warning", "strength01": 0.0,
			"warn_progress": (ct - WIND_CALM_SEC) / WIND_WARN_SEC,
			"cycle_t": ct}
	if ct < WIND_CALM_SEC + WIND_WARN_SEC + WIND_GUST_SEC:
		var f := (ct - WIND_CALM_SEC - WIND_WARN_SEC) / WIND_GUST_SEC
		return {"phase": "gust", "strength01": sin(f * PI),
			"warn_progress": 1.0, "cycle_t": ct}
	return {"phase": "calm", "strength01": 0.0,
		"warn_progress": 0.0, "cycle_t": ct}


## Wind state at a world position on Floor 6 at time t. Returns
## {in_lane, sheltered, shelter_id, near_lane, lane_id, phase,
## strength01, warn_progress, dir (world XZ unit push direction),
## push_speed (m/s before brace/air multipliers; 0 unless gusting
## unsheltered in a lane)}. Shelter discs win over lanes.
static func wind_state_at(pos: Vector3, t: float,
		centre: Vector3 = FLOOR6_CENTRE) -> Dictionary:
	var local := Vector2(pos.x - centre.x, pos.z - centre.z)
	for shelter in WIND_SHELTERS:
		var sp: Vector3 = shelter.pos
		if local.distance_to(Vector2(sp.x, sp.z)) \
				<= float(shelter.radius):
			return {"in_lane": true, "sheltered": true,
				"shelter_id": str(shelter.id), "near_lane": false,
				"lane_id": str(shelter.lane), "phase": "calm",
				"strength01": 0.0, "warn_progress": 0.0,
				"dir": Vector3.ZERO, "push_speed": 0.0}
	var best_edge := 1e9
	var best: Dictionary = {}
	for lane in WIND_LANES:
		var a3: Vector3 = lane.a
		var b3: Vector3 = lane.b
		var seg := _seg_dist_2d(local, Vector2(a3.x, a3.z),
			Vector2(b3.x, b3.z))
		var edge := float(seg.dist) - float(lane.radius)
		if edge < best_edge:
			best_edge = edge
			best = lane
	if best.is_empty() or best_edge > WIND_NEAR_M:
		return {"in_lane": false, "sheltered": false,
			"shelter_id": "", "near_lane": false, "lane_id": "",
			"phase": "calm", "strength01": 0.0,
			"warn_progress": 0.0, "dir": Vector3.ZERO,
			"push_speed": 0.0}
	var cycle := wind_cycle(t, float(best.offset))
	var in_lane := best_edge < 0.0
	var strength := float(cycle.strength01) if in_lane else 0.0
	return {"in_lane": in_lane, "sheltered": false,
		"shelter_id": "", "near_lane": not in_lane,
		"lane_id": str(best.id), "phase": str(cycle.phase),
		"strength01": strength,
		"warn_progress": float(cycle.warn_progress),
		"dir": best.dir,
		"push_speed": WIND_PUSH_SPEED * strength}


# ------------------------------------------------------------ flood hazard
## Floor 7 flood/tide hazard (live): three rising-water zones
## (Drowned Nave pool, east lagoon, north tide channel across the
## gate road) flood on a staggered deterministic cycle — calm
## shallows, then a FLOOD_WARN_SEC telegraph (bells toll, water
## visibly rises, aqua ring + message, NO damage), then a
## FLOOD_SEC flood whose current drags the player toward the
## nearest dry ground while drowning ticks escalate. Fairness
## contract, mirroring lava/wind: the flood is always telegraphed
## first, only one zone floods at a time (offsets stagger the
## cycle), entering mid-flood still gets a FLOOD_GRACE_SEC grace,
## the current (FLOOD_CURRENT_SPEED) is beatable by running, a
## jump clears it, and authored safe paths (FLOOD_SAFE_PATHS —
## the nave pews + aisle, lagoon pearl stones, gate-road
## causeway) negate it completely. Camps, spawn, return portal,
## NPCs, quest objectives and the boss arena never flood
## (validate() proves it); shallows fauna swim, by design.
## main.gd owns presentation (rising water discs, ring, hurt).
const FLOOD_PERIOD_SEC := 12.0  # full calm->warn->flood->recede cycle
const FLOOD_CALM_SEC := 5.0     # safe crossing window each cycle
const FLOOD_WARN_SEC := 2.0     # telegraph: water rises, no damage
const FLOOD_SEC := 3.0          # drowning-current window
const FLOOD_GRACE_SEC := 0.7    # entry grace before first tick
const FLOOD_TICK_SEC := 0.6     # seconds between drowning ticks
const FLOOD_TICK_DAMAGE := 10.0 # first tick; +5 per stack, capped
const FLOOD_TICK_STEP := 5.0
const FLOOD_TICK_CAP := 30.0
const FLOOD_CURRENT_SPEED := 2.4  # drag toward dry ground (< run 5.2)
const FLOOD_NEAR_M := 3.0       # "near a flood zone" warning band

const FLOOD_ZONES: Array = [
	{"id": "drowned_nave", "kind": "circle",
		"centre": Vector3(-26, 0, -8), "radius": 10.5, "offset": 0.0},
	{"id": "east_lagoon", "kind": "circle",
		"centre": Vector3(30, 0, -4), "radius": 6.8, "offset": 4.0},
	{"id": "north_tide", "kind": "capsule",
		"a": Vector3(-20, 0, -33), "b": Vector3(12, 0, -33),
		"radius": 2.8, "offset": 8.0},
]

## Safe paths (zone-local) laid over the flood zones: every nave
## pew top (capsule along the bench), the nave centre aisle, a
## pearl stepping-stone chain across the lagoon, and the raised
## causeway where the gate road crosses the north tide channel.
## Dressing builds the pews/stones/slab + aqua studs so the dry
## route reads at a glance.
const FLOOD_SAFE_PATHS: Array = [
	{"id": "pew_w1", "kind": "capsule", "a": Vector3(-32.4, 0, -14),
		"b": Vector3(-28.0, 0, -14), "radius": 0.95},
	{"id": "pew_e1", "kind": "capsule", "a": Vector3(-24.0, 0, -14),
		"b": Vector3(-19.6, 0, -14), "radius": 0.95},
	{"id": "pew_w2", "kind": "capsule", "a": Vector3(-32.4, 0, -10.6),
		"b": Vector3(-28.0, 0, -10.6), "radius": 0.95},
	{"id": "pew_e2", "kind": "capsule", "a": Vector3(-24.0, 0, -10.6),
		"b": Vector3(-19.6, 0, -10.6), "radius": 0.95},
	{"id": "pew_w3", "kind": "capsule", "a": Vector3(-32.4, 0, -7.2),
		"b": Vector3(-28.0, 0, -7.2), "radius": 0.95},
	{"id": "pew_e3", "kind": "capsule", "a": Vector3(-24.0, 0, -7.2),
		"b": Vector3(-19.6, 0, -7.2), "radius": 0.95},
	{"id": "pew_w4", "kind": "capsule", "a": Vector3(-32.4, 0, -3.8),
		"b": Vector3(-28.0, 0, -3.8), "radius": 0.95},
	{"id": "pew_e4", "kind": "capsule", "a": Vector3(-24.0, 0, -3.8),
		"b": Vector3(-19.6, 0, -3.8), "radius": 0.95},
	{"id": "nave_aisle", "kind": "capsule", "a": Vector3(-26, 0, -16),
		"b": Vector3(-26, 0, 2), "radius": 1.4},
	{"id": "lagoon_stone_1", "kind": "circle",
		"pos": Vector3(25, 0, -4), "radius": 1.8},
	{"id": "lagoon_stone_2", "kind": "circle",
		"pos": Vector3(28, 0, -4), "radius": 1.7},
	{"id": "lagoon_stone_3", "kind": "circle",
		"pos": Vector3(31, 0, -4), "radius": 1.7},
	{"id": "lagoon_stone_4", "kind": "circle",
		"pos": Vector3(34, 0, -4), "radius": 1.8},
	{"id": "causeway", "kind": "circle",
		"pos": Vector3(0, 0, -33), "radius": 3.0},
]


## Signed edge distance + closest point for a circle/capsule shape
## (zone-local 2D). Negative edge = inside.
static func _shape_edge(local: Vector2, shape: Dictionary) -> Dictionary:
	if str(shape.kind) == "circle":
		var c: Vector3 = shape.get("centre", shape.get("pos", Vector3.ZERO))
		var cv := Vector2(c.x, c.z)
		return {"edge": local.distance_to(cv) - float(shape.radius),
			"closest": cv}
	var a3: Vector3 = shape.a
	var b3: Vector3 = shape.b
	var seg := _seg_dist_2d(local, Vector2(a3.x, a3.z),
		Vector2(b3.x, b3.z))
	return {"edge": float(seg.dist) - float(shape.radius),
		"closest": seg.closest}


## Pure tide cycle for one zone at time t (seconds, any clock).
## Returns {phase: "calm"|"warning"|"flood"|"recede", level01
## (water height 0..1 for the rising-water visual; damage only
## in "flood"), warn_progress, cycle_t}. Deterministic.
static func flood_cycle(t: float, offset: float = 0.0) -> Dictionary:
	var ct := fposmod(t + offset, FLOOD_PERIOD_SEC)
	if ct < FLOOD_CALM_SEC:
		return {"phase": "calm", "level01": 0.0,
			"warn_progress": 0.0, "cycle_t": ct}
	if ct < FLOOD_CALM_SEC + FLOOD_WARN_SEC:
		var f := (ct - FLOOD_CALM_SEC) / FLOOD_WARN_SEC
		return {"phase": "warning", "level01": 0.15 + 0.45 * f,
			"warn_progress": f, "cycle_t": ct}
	if ct < FLOOD_CALM_SEC + FLOOD_WARN_SEC + FLOOD_SEC:
		var f2 := (ct - FLOOD_CALM_SEC - FLOOD_WARN_SEC) / FLOOD_SEC
		return {"phase": "flood", "level01": 0.9 + 0.1 * sin(f2 * PI),
			"warn_progress": 1.0, "cycle_t": ct}
	var recede := FLOOD_PERIOD_SEC - FLOOD_CALM_SEC \
		- FLOOD_WARN_SEC - FLOOD_SEC
	var f3 := (ct - FLOOD_CALM_SEC - FLOOD_WARN_SEC - FLOOD_SEC) \
		/ maxf(recede, 0.01)
	return {"phase": "recede", "level01": 0.6 * (1.0 - f3),
		"warn_progress": 0.0, "cycle_t": ct}


## Flood state at a world position on Floor 7 at time t. Returns
## {in_zone, on_safe_path, safe_id, near_zone, zone_id, phase,
## level01, warn_progress, flooding (in zone, unsheltered, flood
## phase — the only damaging state), edge_dist, push_dir (world
## XZ unit vector toward the nearest dry ground)}. Safe paths
## win over zones; Y is the caller's business (jumping clears).
static func flood_state_at(pos: Vector3, t: float,
		centre: Vector3 = FLOOR7_CENTRE) -> Dictionary:
	var local := Vector2(pos.x - centre.x, pos.z - centre.z)
	# Nearest zone by signed edge.
	var best_edge := 1e9
	var best: Dictionary = {}
	for zone in FLOOD_ZONES:
		var edge := float(_shape_edge(local, zone).edge)
		if edge < best_edge:
			best_edge = edge
			best = zone
	var cycle := flood_cycle(t, float(best.get("offset", 0.0))) \
		if not best.is_empty() else flood_cycle(t)
	# Nearest safe path + whether we stand on it.
	var safe_id := ""
	var safe_dist := 1e9
	var safe_point := Vector2.ZERO
	for safe in FLOOD_SAFE_PATHS:
		var sh := _shape_edge(local, safe)
		var d := local.distance_to(sh.closest)
		if d < safe_dist:
			safe_dist = d
			safe_point = sh.closest
		if float(sh.edge) <= 0.0 and safe_id == "":
			safe_id = str(safe.id)
	var on_safe := safe_id != ""
	var in_zone := best_edge < 0.0
	var push := Vector2.ZERO
	if safe_dist > 0.05:
		push = (safe_point - local).normalized()
	elif in_zone:
		var away: Vector2 = local \
			- (_shape_edge(local, best).closest as Vector2)
		push = away.normalized() if away.length() > 0.05 \
			else Vector2.RIGHT
	return {"in_zone": in_zone, "on_safe_path": on_safe,
		"safe_id": safe_id,
		"near_zone": not in_zone and best_edge <= FLOOD_NEAR_M,
		"zone_id": str(best.get("id", "")) \
			if best_edge <= FLOOD_NEAR_M else "",
		"phase": str(cycle.phase), "level01": float(cycle.level01),
		"warn_progress": float(cycle.warn_progress),
		"flooding": in_zone and not on_safe \
			and str(cycle.phase) == "flood",
		"edge_dist": best_edge,
		"push_dir": Vector3(push.x, 0, push.y)}


## Pure drowning state machine. Feed the previous state ({} at
## first), whether the player is flooding this frame (flood phase,
## in zone, unsheltered, grounded), and delta. Returns the new
## state plus {damage} and {phase}: "safe" | "grace" (entry
## telegraph, no damage) | "drowning" (escalating ticks). Leaving
## the flood resets stacks. main.gd owns presentation.
static func flood_step(state: Dictionary, flooding: bool,
		delta: float) -> Dictionary:
	if not flooding:
		return {"phase": "safe", "timer": 0.0, "tick_timer": 0.0,
			"stacks": 0, "damage": 0.0, "entered": false}
	var phase := str(state.get("phase", "safe"))
	var timer := float(state.get("timer", 0.0))
	var tick_timer := float(state.get("tick_timer", 0.0))
	var stacks := int(state.get("stacks", 0))
	var entered := phase == "safe"
	if entered:
		phase = "grace"
		timer = 0.0
		tick_timer = 0.0
		stacks = 0
	timer += delta
	var damage := 0.0
	if phase == "grace" and timer >= FLOOD_GRACE_SEC:
		phase = "drowning"
		tick_timer = FLOOD_TICK_SEC  # first tick lands at once
	if phase == "drowning":
		tick_timer += delta
		while tick_timer >= FLOOD_TICK_SEC:
			tick_timer -= FLOOD_TICK_SEC
			damage += minf(FLOOD_TICK_CAP,
				FLOOD_TICK_DAMAGE + FLOOD_TICK_STEP * float(stacks))
			stacks += 1
	return {"phase": phase, "timer": timer, "tick_timer": tick_timer,
		"stacks": stacks, "damage": damage, "entered": entered}


# ---------------------------------------------------------------- builders

static func _mat(color: Color, rough := 0.92) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic_specular = clampf(0.55 - rough * 0.5, 0.08, 0.5)
	return m


static func _emissive(color: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func _alpha(color: Color) -> StandardMaterial3D:
	var m := _mat(color)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func _box(parent: Node3D, pos: Vector3, size: Vector3,
		color: Color, yaw := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = yaw
	mi.visibility_range_end = 220.0
	parent.add_child(mi)
	return mi


static func _cyl(parent: Node3D, pos: Vector3, r_top: float,
		r_bottom: float, height: float, color: Color,
		segments := 18) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = pos
	mi.visibility_range_end = 220.0
	parent.add_child(mi)
	return mi


static func _sphere(parent: Node3D, pos: Vector3, radius: float,
		color: Color, squash := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = pos
	mi.scale = squash
	mi.visibility_range_end = 200.0
	parent.add_child(mi)
	return mi


static func _label(parent: Node3D, text: String, pos: Vector3,
		color := Color(1.0, 0.93, 0.76), pixel := 0.011) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = 10
	l.outline_modulate = Color(0.05, 0.04, 0.03, 0.9)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = pos
	parent.add_child(l)
	return l


static func _multimesh(parent: Node3D, mesh: Mesh,
		transforms: Array[Transform3D]) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


## Strata rock: stacked, shrinking, colour-banded boxes — canyon/mesa
## silhouette without a model. Returns top height.
static func _strata(parent: Node3D, pos: Vector3, width: float,
		height: float, yaw: float, bands: Array) -> float:
	var layers := 4
	var y := 0.0
	for i in layers:
		var frac := float(i) / float(layers)
		var lh := height / float(layers) * (1.15 - frac * 0.3)
		var w := width * (1.0 - frac * 0.34)
		_box(parent, pos + Vector3(sin(float(i) * 2.3) * 0.5, y + lh * 0.5, 0),
			Vector3(w, lh, w * 0.62), bands[i % bands.size()],
			yaw + float(i) * 0.05)
		y += lh
	return y


static func _tent(parent: Node3D, pos: Vector3, yaw: float,
		canvas: Color) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)
	for side in [-1.0, 1.0]:
		var panel := _box(root, Vector3(side * 0.95, 1.05, 0),
			Vector3(2.5, 0.12, 3.4), canvas)
		panel.rotation.z = side * 0.72
	_box(root, Vector3(0, 0.75, -1.68), Vector3(2.6, 1.5, 0.1),
		canvas.darkened(0.18))
	_box(root, Vector3(0, 0.62, 1.68), Vector3(2.2, 1.25, 0.1),
		canvas.darkened(0.30))
	_box(root, Vector3(0, 2.0, 0), Vector3(0.14, 0.14, 3.7),
		Color(0.32, 0.22, 0.14))
	for sx in [-1.3, 1.3]:
		for sz in [-1.7, 1.7]:
			_cyl(root, Vector3(sx, 0.5, sz), 0.05, 0.05, 1.0,
				Color(0.32, 0.22, 0.14), 6)


static func _campfire(parent: Node3D, pos: Vector3) -> void:
	for i in 7:
		var a := TAU * float(i) / 7.0
		_sphere(parent, pos + Vector3(cos(a) * 0.85, 0.18, sin(a) * 0.85),
			0.30, Color(0.45, 0.43, 0.40), Vector3(1, 0.65, 1))
	for i in 3:
		var log := _cyl(parent, pos + Vector3(0, 0.22, 0), 0.11, 0.11, 1.3,
			Color(0.30, 0.20, 0.12), 7)
		log.rotation = Vector3(PI * 0.5, 0, float(i) * PI / 3.0)
	var flame := _sphere(parent, pos + Vector3(0, 0.75, 0), 0.42,
		Color.WHITE, Vector3(0.8, 1.5, 0.8))
	flame.mesh.material = _emissive(Color(1.0, 0.58, 0.18), 2.8)
	var core := _sphere(parent, pos + Vector3(0, 0.62, 0), 0.24,
		Color.WHITE, Vector3(0.8, 1.4, 0.8))
	core.mesh.material = _emissive(Color(1.0, 0.88, 0.5), 3.2)
	var light := OmniLight3D.new()
	light.position = pos + Vector3(0, 1.4, 0)
	light.light_color = Color(1.0, 0.66, 0.34)
	light.light_energy = 1.3
	light.omni_range = 13.0
	parent.add_child(light)
	for i in 3:
		var a := 0.7 + float(i) * 2.1
		var seat := _cyl(parent,
			pos + Vector3(cos(a) * 1.9, 0.28, sin(a) * 1.9),
			0.28, 0.28, 1.9, Color(0.38, 0.27, 0.17), 8)
		seat.rotation = Vector3(PI * 0.5, 0, -a)


static func _npc_figure(parent: Node3D, def: Dictionary,
		centre: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "NPC_" + str(def.id)
	root.position = (def.pos as Vector3) - centre
	root.rotation.y = float(def.yaw)
	parent.add_child(root)
	var path := "res://assets/characters/%s.glb" % str(def.model)
	if ResourceLoader.exists(path):
		var model: Node3D = (load(path) as PackedScene).instantiate()
		model.scale = Vector3.ONE * SC.scale_for(path, SC.NPC_H)
		root.add_child(model)
		for child in model.find_children("*", "MeshInstance3D", true, false):
			(child as MeshInstance3D).material_override = _mat(def.tint)
		var anims := model.find_children("*", "AnimationPlayer", true, false)
		if not anims.is_empty():
			var anim := anims[0] as AnimationPlayer
			if anim.has_animation("Idle"):
				anim.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
				anim.play("Idle")
	var gem := _sphere(root, Vector3(0, 1.45, 0.30), 0.11, Color.WHITE)
	gem.mesh.material = _emissive(def.accent, 2.2)
	_label(root, "◆ %s\n%s" % [def.name, def.title], Vector3(0, 2.45, 0),
		Color(1.0, 0.90, 0.66), 0.0095)
	return root


static func _signpost(parent: Node3D, pos: Vector3, lines: Array) -> void:
	_cyl(parent, pos + Vector3(0, 1.3, 0), 0.09, 0.11, 2.6,
		Color(0.34, 0.24, 0.15), 7)
	for i in lines.size():
		_box(parent, pos + Vector3(0, 2.35 - float(i) * 0.52, 0),
			Vector3(2.3, 0.44, 0.08), Color(0.48, 0.36, 0.22),
			0.12 * float(i % 2) - 0.06)
	_label(parent, "\n".join(lines), pos + Vector3(0, 3.55, 0),
		Color(1.0, 0.93, 0.76), 0.0085)


## Build the authored dressing for floors 2-8 under `parent` (main's
## zone root, already at centre; all positions here are zone-local).
## Returns {root, colliders} with main-format circle colliders in world
## space. Other floors return an empty root (generic pad).
static func build_dressing(parent: Node3D, floor_num: int,
		centre: Vector3) -> Dictionary:
	var root := Node3D.new()
	root.name = "Floor%dDressing" % floor_num
	parent.add_child(root)
	var colliders: Array = []
	if floor_num == 2:
		_build_amber_wilds(root, centre, colliders)
	elif floor_num == 3:
		_build_frostreach(root, centre, colliders)
	elif floor_num == 4:
		_build_verdant_ruins(root, centre, colliders)
	elif floor_num == 5:
		_build_emberfall_caldera(root, centre, colliders)
	elif floor_num == 6:
		_build_skyreef_isles(root, centre, colliders)
	elif floor_num == 7:
		_build_sunken_choir(root, centre, colliders)
	elif floor_num == 8:
		_build_starfall_observatory(root, centre, colliders)
	for def in NPCS:
		if int(def.floor) == floor_num:
			_npc_figure(root, def, centre)
			colliders.append({"pos": def.pos, "radius": 0.55})
	return {"root": root, "colliders": colliders}


static func _build_amber_wilds(root: Node3D, centre: Vector3,
		colliders: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2077
	# Savanna ground disc over the green chunk terrain + gate road.
	var disc := _cyl(root, Vector3(0, 0.0, 0), ZONE_RADIUS + 3.0,
		ZONE_RADIUS + 4.0, 0.10, Color(0.58, 0.43, 0.21), 48)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(root, Vector3(0, 0.07, -8), Vector3(5.4, 0.06, 96),
		Color(0.58, 0.44, 0.28)).cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(root, Vector3(-12, 0.06, 20), Vector3(24, 0.05, 3.4),
		Color(0.58, 0.44, 0.28), 0.1).cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(root, Vector3(12, 0.06, 12), Vector3(24, 0.05, 3.2),
		Color(0.58, 0.44, 0.28), -0.32).cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Canyon rim: strata walls on the west/east/north arc, framing the
	# gate and tower; south stays open around spawn/return.
	var bands := [Color(0.55, 0.29, 0.17), Color(0.65, 0.38, 0.20),
		Color(0.47, 0.25, 0.15), Color(0.72, 0.47, 0.27)]
	for i in 26:
		var a := -PI * 0.92 + PI * 1.84 * float(i) / 25.0
		# a measured from north (-Z): skip the south opening.
		var dir := Vector3(sin(a), 0, -cos(a))
		if dir.z > 0.55:
			continue
		var pos := dir * rng.randf_range(56.0, 60.0)
		var h := rng.randf_range(6.0, 11.0)
		_strata(root, pos, rng.randf_range(9.0, 13.0), h, -a, bands)
		colliders.append({"pos": centre + pos, "radius": 4.6})
	# Split Mesa (NW landmark) + Dry Falls cliff (E).
	_strata(root, Vector3(-46, 0, -32), 17.0, 13.0, 0.5, bands)
	_strata(root, Vector3(-38, 0, -38), 11.0, 8.0, 1.1, bands)
	colliders.append({"pos": centre + Vector3(-46, 0, -32), "radius": 7.5})
	_label(root, "SPLIT MESA", Vector3(-44, 15.5, -30),
		Color(1.0, 0.85, 0.6), 0.013)
	_strata(root, Vector3(48, 0, 2), 15.0, 11.0, -0.4, bands)
	colliders.append({"pos": centre + Vector3(48, 0, 2), "radius": 6.5})
	var falls_pool := _cyl(root, Vector3(41, 0.10, 8), 4.6, 5.0, 0.16,
		Color(0.25, 0.50, 0.55), 24)
	falls_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(root, Vector3(44.5, 3.4, 6), Vector3(1.1, 6.8, 2.2),
		Color(0.45, 0.38, 0.30), -0.4)  # dry fall streak
	_label(root, "DRY FALLS", Vector3(42, 8.5, 8), Color(0.85, 0.95, 1.0),
		0.012)
	# West waterhole: mud ring, pool, reeds, bones.
	_cyl(root, Vector3(-32, 0.06, -6), 8.6, 9.2, 0.12,
		Color(0.48, 0.36, 0.22), 28).cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cyl(root, Vector3(-32, 0.13, -6), 6.8, 7.2, 0.14,
		Color(0.20, 0.44, 0.48), 28).cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_label(root, "THE WATERHOLE", Vector3(-32, 5.2, -6),
		Color(0.85, 0.95, 1.0), 0.011)
	for i in 16:
		var a := rng.randf() * TAU
		var rp := Vector3(-32, 0, -6) + Vector3(cos(a), 0, sin(a)) \
			* rng.randf_range(7.2, 8.6)
		_cyl(root, rp + Vector3(0, 0.8, 0), 0.03, 0.06, 1.6,
			Color(0.45, 0.48, 0.22), 5)
	for i in 5:
		var bone := _cyl(root, Vector3(-26 + rng.randf_range(-3, 3), 0.22,
			-12 + rng.randf_range(-2, 2)), 0.09, 0.09, 1.6,
			Color(0.92, 0.89, 0.80), 6)
		bone.rotation = Vector3(PI * 0.5, 0, rng.randf() * TAU)
	# Flat-top acacias + one baobab.
	var acacias := [Vector2(-14, 38), Vector2(16, 36), Vector2(-36, 22),
		Vector2(34, 24), Vector2(-18, -2), Vector2(18, -22),
		Vector2(-40, -16), Vector2(40, -28), Vector2(-12, -30),
		Vector2(12, -36), Vector2(-52, 8), Vector2(52, -14),
		Vector2(-28, 40), Vector2(30, 40), Vector2(-8, 12), Vector2(9, -12)]
	for p in acacias:
		var s := rng.randf_range(0.9, 1.35)
		var trunk := _cyl(root, Vector3(p.x, 1.7 * s, p.y), 0.16 * s,
			0.30 * s, 3.4 * s, Color(0.36, 0.26, 0.17), 7)
		trunk.rotation.z = rng.randf_range(-0.14, 0.14)
		_sphere(root, Vector3(p.x, 3.9 * s, p.y), 2.5 * s,
			Color(0.45, 0.42, 0.16), Vector3(1.25, 0.30, 1.25))
		_sphere(root, Vector3(p.x + 1.2 * s, 4.3 * s, p.y - 0.6 * s),
			1.7 * s, Color(0.52, 0.48, 0.20), Vector3(1.2, 0.28, 1.2))
		colliders.append({"pos": centre + Vector3(p.x, 0, p.y),
			"radius": 0.55})
	_cyl(root, Vector3(-48, 2.6, 26), 1.5, 2.3, 5.2,
		Color(0.55, 0.42, 0.30), 10)
	_sphere(root, Vector3(-48, 6.4, 26), 3.0, Color(0.48, 0.45, 0.20),
		Vector3(1.3, 0.42, 1.3))
	colliders.append({"pos": centre + Vector3(-48, 0, 26), "radius": 2.2})
	_label(root, "OLD BAOBAB", Vector3(-48, 9.2, 26), Color(1, 0.9, 0.7),
		0.010)
	# Dry grass tufts + prickly pear + sage (multimesh tufts, 1 draw).
	var tuft_tf: Array[Transform3D] = []
	for i in 420:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 58.0
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if absf(p.x) < 4.0 or p.distance_to(Vector3(-32, 0, -6)) < 9.5:
			continue
		var s := rng.randf_range(0.55, 1.05)
		tuft_tf.append(Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)),
			p + Vector3(0, 0.42 * s, 0)))
	var tuft_mesh := CylinderMesh.new()
	tuft_mesh.top_radius = 0.03
	tuft_mesh.bottom_radius = 0.22
	tuft_mesh.height = 0.62
	tuft_mesh.radial_segments = 5
	tuft_mesh.material = _mat(Color(0.62, 0.52, 0.24))
	_multimesh(root, tuft_mesh, tuft_tf)
	for i in 15:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(16.0, 52.0)
		if absf(p.x) < 6.0:
			continue
		for j in 4:
			_sphere(root, p + Vector3(rng.randf_range(-0.5, 0.5),
				0.45 + float(j) * 0.32, rng.randf_range(-0.5, 0.5)),
				0.42, Color(0.30, 0.48, 0.28), Vector3(1, 1.15, 0.42))
	# Canyon Rest (W) + Acacia Camp (E): tents, fires, crates, banners.
	_tent(root, Vector3(-28, 0, 20), 0.8, Color(0.78, 0.62, 0.42))
	_tent(root, Vector3(-21, 0, 11), -0.5, Color(0.70, 0.52, 0.34))
	_tent(root, Vector3(-30, 0, 12), 1.9, Color(0.82, 0.68, 0.48))
	_campfire(root, Vector3(-24, 0, 16))
	_label(root, "CANYON REST", Vector3(-24, 5.6, 16),
		Color(1.0, 0.88, 0.62), 0.014)
	_tent(root, Vector3(28, 0, 11), -0.7, Color(0.76, 0.64, 0.44))
	_tent(root, Vector3(20, 0, 1), 0.6, Color(0.68, 0.54, 0.36))
	_campfire(root, Vector3(25, 0, 6))
	_label(root, "ACACIA CAMP", Vector3(25, 5.6, 6),
		Color(1.0, 0.88, 0.62), 0.014)
	for camp in [Vector3(-24, 0, 16), Vector3(25, 0, 6)]:
		for i in 4:
			var cp: Vector3 = camp + Vector3(rng.randf_range(-4.5, 4.5), 0.4,
				rng.randf_range(-4.5, 4.5))
			_box(root, cp, Vector3(0.85, 0.8, 0.85),
				Color(0.52, 0.40, 0.26), rng.randf() * TAU)
			colliders.append({"pos": centre + cp, "radius": 0.6})
		_cyl(root, camp + Vector3(3.6, 0.55, -2.5), 0.42, 0.48, 1.1,
			Color(0.45, 0.32, 0.20), 10)
		var pole: Vector3 = camp + Vector3(-3.8, 0, 2.8)
		_cyl(root, pole + Vector3(0, 2.4, 0), 0.07, 0.09, 4.8,
			Color(0.34, 0.24, 0.15), 6)
		_box(root, pole + Vector3(0.75, 3.9, 0), Vector3(1.5, 1.9, 0.07),
			Color(0.85, 0.45, 0.18))
	# Boss arena at the gate: stone circle, braziers, banners.
	for i in 12:
		var a := TAU * float(i) / 12.0
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.30:
			continue  # south entrance gap
		var p := Vector3(0, 0, -42) + Vector3(cos(a), 0, sin(a)) * 10.5
		_box(root, p + Vector3(0, 1.15, 0), Vector3(1.1, 2.3, 0.8),
			Color(0.58, 0.42, 0.30), -a)
		colliders.append({"pos": centre + p, "radius": 0.8})
	for sx in [-6.5, 6.5]:
		_cyl(root, Vector3(sx, 0.7, -36), 0.55, 0.8, 1.4,
			Color(0.42, 0.36, 0.32), 9)
		var flame := _sphere(root, Vector3(sx, 1.9, -36), 0.5, Color.WHITE,
			Vector3(0.85, 1.4, 0.85))
		flame.mesh.material = _emissive(Color(1.0, 0.55, 0.16), 2.8)
	_label(root, "AMBERMAW'S ARENA", Vector3(0, 7.6, -42),
		Color(1.0, 0.72, 0.45), 0.014)
	_signpost(root, Vector3(4.5, 0, 30),
		["← Canyon Rest", "Acacia Camp →", "Gate · Ambermaw ↑"])
	# Dust devils: translucent cones, pure dressing.
	for p in [Vector3(-16, 0, -20), Vector3(36, 0, -6), Vector3(-44, 0, 34)]:
		var devil := _cyl(root, p + Vector3(0, 4.5, 0), 2.6, 0.5, 9.0,
			Color.WHITE, 12)
		devil.mesh.material = _alpha(Color(0.85, 0.68, 0.42, 0.20))
		devil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _build_frostreach(root: Node3D, centre: Vector3,
		colliders: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3091
	var disc := _cyl(root, Vector3(0, 0.0, 0), ZONE_RADIUS + 3.0,
		ZONE_RADIUS + 4.0, 0.10, Color(0.80, 0.85, 0.92), 48)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(root, Vector3(0, 0.07, -8), Vector3(5.4, 0.06, 96),
		Color(0.62, 0.69, 0.79)).cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Frozen lake west: ice sheet, cracks, pressure ridges.
	var lake := _cyl(root, Vector3(-26, 0.10, -8), 13.0, 13.6, 0.16,
		Color(0.62, 0.82, 0.94), 36)
	lake.mesh.material = _mat(Color(0.42, 0.68, 0.86), 0.25)
	lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 9:
		var crack := _box(root, Vector3(-26 + rng.randf_range(-8, 8), 0.20,
			-8 + rng.randf_range(-8, 8)),
			Vector3(rng.randf_range(3.0, 7.0), 0.04, 0.16),
			Color(0.30, 0.48, 0.66), rng.randf() * TAU)
		crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 6:
		var a := rng.randf() * TAU
		var ridge := _box(root, Vector3(-26, 0, -8)
			+ Vector3(cos(a), 0, sin(a)) * rng.randf_range(6.0, 11.0)
			+ Vector3(0, 0.45, 0), Vector3(2.6, 0.9, 0.5),
			Color(0.80, 0.90, 0.98), a)
		ridge.rotation.z = 0.35
	_label(root, "FROZEN LAKE", Vector3(-26, 6.4, -8),
		Color(0.80, 0.93, 1.0), 0.013)
	# Snow pines: trunk + 3 cone layers + snow cap.
	var pines := [Vector2(-14, 38), Vector2(16, 36), Vector2(-38, 24),
		Vector2(34, 24), Vector2(-46, -2), Vector2(20, -24),
		Vector2(-12, -32), Vector2(38, -30), Vector2(-52, 12),
		Vector2(52, -12), Vector2(-30, 42), Vector2(30, 42),
		Vector2(46, 16), Vector2(-8, 14), Vector2(10, -14),
		Vector2(-44, -34), Vector2(14, -38), Vector2(-18, -44)]
	for p in pines:
		var s := rng.randf_range(0.9, 1.4)
		_cyl(root, Vector3(p.x, 0.9 * s, p.y), 0.14 * s, 0.24 * s,
			1.8 * s, Color(0.30, 0.22, 0.16), 7)
		for layer in 3:
			var r := (2.1 - float(layer) * 0.55) * s
			_cyl(root, Vector3(p.x, (2.2 + float(layer) * 1.35) * s, p.y),
				0.12 * s, r, 2.0 * s, Color(0.16, 0.34, 0.30), 10)
		_cyl(root, Vector3(p.x, 5.15 * s, p.y), 0.05, 0.55 * s, 0.8 * s,
			Color(0.95, 0.97, 1.0), 8)
		colliders.append({"pos": centre + Vector3(p.x, 0, p.y),
			"radius": 0.55})
	# Ice crystals, drifts, cairns, frozen falls east.
	for cluster in [Vector3(30, 0, -4), Vector3(-6, 0, -26),
			Vector3(44, 0, 26), Vector3(-48, 0, -20)]:
		for i in 5:
			var shard := _cyl(root, cluster + Vector3(
				rng.randf_range(-1.6, 1.6), rng.randf_range(0.8, 1.6),
				rng.randf_range(-1.6, 1.6)), 0.05, 0.42,
				rng.randf_range(1.8, 3.4), Color.WHITE, 6)
			shard.mesh.material = _emissive(Color(0.55, 0.85, 1.0), 1.1)
			shard.rotation.z = rng.randf_range(-0.35, 0.35)
		colliders.append({"pos": centre + cluster, "radius": 1.4})
	for i in 26:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * sqrt(rng.randf()) * 56.0
		if absf(p.x) < 4.0:
			continue
		_sphere(root, p + Vector3(0, 0.1, 0), rng.randf_range(1.2, 2.6),
			Color(0.93, 0.95, 0.99), Vector3(1.3, 0.32, 1.0))
	for p in [Vector3(8, 0, 24), Vector3(-16, 0, -2), Vector3(24, 0, -34)]:
		for layer in 4:
			_sphere(root, p + Vector3(0, 0.35 + float(layer) * 0.55, 0),
				0.85 - float(layer) * 0.17, Color(0.52, 0.54, 0.58),
				Vector3(1, 0.62, 1))
		colliders.append({"pos": centre + p, "radius": 0.9})
	_strata(root, Vector3(48, 0, 2), 15.0, 11.0, -0.4,
		[Color(0.62, 0.68, 0.76), Color(0.74, 0.80, 0.88),
			Color(0.55, 0.62, 0.72), Color(0.86, 0.90, 0.96)])
	colliders.append({"pos": centre + Vector3(48, 0, 2), "radius": 6.5})
	var frozen_fall := _box(root, Vector3(43, 3.6, 7), Vector3(1.6, 7.2, 2.6),
		Color.WHITE, -0.4)
	frozen_fall.mesh.material = _emissive(Color(0.60, 0.86, 1.0), 0.7)
	_label(root, "FROZEN FALLS", Vector3(42, 9.2, 8),
		Color(0.80, 0.93, 1.0), 0.012)
	# Lookout camp + boss arena + aurora.
	_tent(root, Vector3(-24, 0, 26), 0.7, Color(0.55, 0.66, 0.80))
	_tent(root, Vector3(-15, 0, 28), -0.6, Color(0.48, 0.58, 0.74))
	_campfire(root, Vector3(-19, 0, 20))
	_label(root, "LOOKOUT CAMP", Vector3(-19, 6.2, 22),
		Color(0.82, 0.94, 1.0), 0.015)
	for i in 12:
		var a := TAU * float(i) / 12.0
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.30:
			continue
		var p := Vector3(0, 0, -42) + Vector3(cos(a), 0, sin(a)) * 10.5
		var shard := _cyl(root, p + Vector3(0, 1.5, 0), 0.08, 0.65, 3.0,
			Color.WHITE, 6)
		shard.mesh.material = _emissive(Color(0.55, 0.85, 1.0), 0.9)
		colliders.append({"pos": centre + p, "radius": 0.8})
	_label(root, "SLEETMOTHER'S ARENA", Vector3(0, 7.6, -42),
		Color(0.75, 0.92, 1.0), 0.013)
	# Cairnkeeper Camp (E): Sanna's tents, fire, signal cairn, banner.
	_box(root, Vector3(13, 0.06, 17), Vector3(26, 0.05, 3.2),
		Color(0.62, 0.69, 0.79), -0.18).cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tent(root, Vector3(28, 0, 18), -0.7, Color(0.42, 0.60, 0.60))
	_tent(root, Vector3(20, 0, 8), 0.6, Color(0.50, 0.62, 0.72))
	_campfire(root, Vector3(25, 0, 13))
	_label(root, "CAIRNKEEPER CAMP", Vector3(25, 5.6, 13),
		Color(0.75, 1.0, 0.90), 0.014)
	for i in 3:
		var cp := Vector3(22.5 + float(i) * 2.2, 0.4, 17.5)
		_box(root, cp, Vector3(0.85, 0.8, 0.85), Color(0.50, 0.42, 0.32),
			float(i) * 0.7)
		colliders.append({"pos": centre + cp, "radius": 0.6})
	_cyl(root, Vector3(29.5, 2.4, 10), 0.07, 0.09, 4.8,
		Color(0.34, 0.30, 0.24), 6)
	_box(root, Vector3(30.25, 3.9, 10), Vector3(1.5, 1.9, 0.07),
		Color(0.25, 0.65, 0.62))
	_label(root, "AURORA CAIRNS", Vector3(24, 4.6, -34),
		Color(0.65, 1.0, 0.85), 0.011)
	_label(root, "THE CRYSTAL CHOIR", Vector3(30, 5.4, -4),
		Color(0.75, 0.95, 1.0), 0.011)
	_signpost(root, Vector3(4.5, 0, 30),
		["← Lookout Camp", "Cairnkeeper Camp →", "Gate · Sleetmother ↑"])
	for i in 3:
		var ribbon := _box(root, Vector3(-10 + float(i) * 14.0,
			34.0 + float(i) * 3.5, -58), Vector3(70, 1.3 - float(i) * 0.25, 0.3),
			Color.WHITE, 0.25 - float(i) * 0.18)
		ribbon.mesh.material = _alpha(Color(0.35, 0.95, 0.70,
			0.09 - float(i) * 0.02))
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Floor 4 dressing: jungle-swallowed ruins. Fernshade Camp (W)
## + Vinebridge Post (E) settlements, lily pond, Broken Colonnade (NW,
## Orun), Rootbound Ziggurat (NE), Sporecap Hollow (SW), kapok
## canopy, boss arena at the gate.
static func _build_verdant_ruins(root: Node3D, centre: Vector3,
		colliders: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4107
	var stone := Color(0.48, 0.50, 0.44)
	var stone_dark := Color(0.38, 0.42, 0.36)
	var moss := Color(0.22, 0.46, 0.24)
	var disc := _cyl(root, Vector3(0, 0.0, 0), ZONE_RADIUS + 3.0,
		ZONE_RADIUS + 4.0, 0.10, Color(0.18, 0.36, 0.20), 48)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Cracked stone-slab gate road + camp paths.
	for i in 15:
		var slab := _box(root, Vector3(rng.randf_range(-0.4, 0.4), 0.07,
			34.0 - float(i) * 6.0), Vector3(5.2, 0.08, 5.4),
			stone if i % 2 == 0 else stone_dark, rng.randf_range(-0.04, 0.04))
		slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(root, Vector3(-12, 0.06, 20), Vector3(24, 0.05, 3.2),
		Color(0.40, 0.38, 0.28), 0.05).cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(root, Vector3(13, 0.06, 14), Vector3(26, 0.05, 3.2),
		Color(0.40, 0.38, 0.28), -0.22).cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Lily pond west: water, pads, reeds, half-sunk idol head.
	_cyl(root, Vector3(-26, 0.06, -8), 10.4, 11.0, 0.12,
		Color(0.30, 0.38, 0.24), 32).cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pond := _cyl(root, Vector3(-26, 0.13, -8), 8.8, 9.2, 0.14,
		Color.WHITE, 32)
	pond.mesh.material = _mat(Color(0.14, 0.46, 0.40), 0.25)
	pond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 14:
		var a := rng.randf() * TAU
		var lp := Vector3(-26, 0.22, -8) + Vector3(cos(a), 0, sin(a)) \
			* rng.randf_range(1.5, 7.5)
		_cyl(root, lp, rng.randf_range(0.5, 0.95), rng.randf_range(0.5, 0.95),
			0.07, Color(0.20, 0.52, 0.28), 10).cast_shadow = \
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i % 4 == 0:
			_sphere(root, lp + Vector3(0, 0.18, 0), 0.20,
				Color(0.98, 0.72, 0.82), Vector3(1, 0.7, 1))
	_label(root, "LILY POND", Vector3(-26, 5.4, -8),
		Color(0.75, 1.0, 0.85), 0.012)
	var idol := _box(root, Vector3(-31, 1.1, -14), Vector3(2.0, 2.6, 2.0),
		stone_dark, 0.5)
	idol.rotation.z = 0.28
	_sphere(root, Vector3(-31.6, 2.2, -13.2), 0.22, Color.WHITE).mesh.material = \
		_emissive(Color(0.55, 1.0, 0.50), 1.6)
	colliders.append({"pos": centre + Vector3(-31, 0, -14), "radius": 1.6})
	# Broken Colonnade NW: standing + fallen columns, cracked architrave.
	for i in 6:
		var cp := Vector3(-44 + float(i) * 4.2, 0, -34)
		var h: float = [5.6, 3.4, 6.2, 1.6, 5.0, 2.6][i]
		_cyl(root, cp + Vector3(0, h * 0.5, 0), 0.55, 0.68, h, stone, 10)
		_box(root, cp + Vector3(0, 0.35, 0), Vector3(1.7, 0.7, 1.7),
			stone_dark, 0.1 * float(i))
		_sphere(root, cp + Vector3(0.4, h + 0.15, 0.2), 0.75, moss,
			Vector3(1.2, 0.45, 1.2))
		colliders.append({"pos": centre + cp, "radius": 0.95})
	var fallen := _cyl(root, Vector3(-33, 0.62, -27), 0.58, 0.58, 5.2,
		stone, 10)
	fallen.rotation = Vector3(PI * 0.5, 0, 0.7)
	colliders.append({"pos": centre + Vector3(-33, 0, -27), "radius": 1.6})
	var arch := _box(root, Vector3(-36, 6.6, -34), Vector3(13.5, 0.9, 1.5),
		stone_dark, 0.03)
	arch.rotation.z = -0.045
	_label(root, "BROKEN COLONNADE", Vector3(-34, 9.4, -32),
		Color(0.85, 1.0, 0.80), 0.013)
	# Rootbound Ziggurat NE: stepped stone, moss, idol, glowing doorway.
	for tier in 4:
		var w := 19.0 - float(tier) * 4.0
		_box(root, Vector3(40, 0.9 + float(tier) * 1.8, -30),
			Vector3(w, 1.8, w * 0.78), stone if tier % 2 == 0 else stone_dark,
			0.06 * float(tier))
		_box(root, Vector3(40, 1.86 + float(tier) * 1.8, -30),
			Vector3(w * 0.92, 0.16, w * 0.72), moss, 0.06 * float(tier))
	colliders.append({"pos": centre + Vector3(40, 0, -30), "radius": 9.0})
	var doorway := _box(root, Vector3(40, 2.2, -22.2),
		Vector3(2.6, 4.4, 0.5), Color.WHITE)
	doorway.mesh.material = _emissive(Color(0.45, 0.95, 0.45), 1.2)
	_label(root, "ROOTBOUND ZIGGURAT", Vector3(40, 11.6, -30),
		Color(0.85, 1.0, 0.80), 0.013)
	# Kapok canopy trees: buttressed trunks, layered crowns, vines.
	var kapoks := [Vector2(-14, 38), Vector2(16, 38), Vector2(-46, 22),
		Vector2(46, 26), Vector2(-50, -6), Vector2(52, -10),
		Vector2(-12, -34), Vector2(14, -38), Vector2(-52, 38),
		Vector2(34, 42), Vector2(-8, 10), Vector2(10, -16)]
	for p in kapoks:
		var sc := rng.randf_range(0.95, 1.45)
		_cyl(root, Vector3(p.x, 3.4 * sc, p.y), 0.55 * sc, 1.05 * sc,
			6.8 * sc, Color(0.36, 0.30, 0.22), 9)
		for b in 4:
			var ba := TAU * float(b) / 4.0 + rng.randf() * 0.5
			var fin := _box(root, Vector3(p.x, 0.8, p.y)
				+ Vector3(cos(ba) * 1.1 * sc, 0, sin(ba) * 1.1 * sc),
				Vector3(1.9 * sc, 1.7, 0.28), Color(0.40, 0.34, 0.24), -ba)
			fin.rotation.z = 0.35
		_sphere(root, Vector3(p.x, 8.2 * sc, p.y), 3.6 * sc,
			Color(0.13, 0.42, 0.20), Vector3(1.3, 0.55, 1.3))
		_sphere(root, Vector3(p.x + 2.0 * sc, 9.2 * sc, p.y - 1.0 * sc),
			2.5 * sc, Color(0.18, 0.50, 0.24), Vector3(1.25, 0.5, 1.25))
		for v in 3:
			var va := rng.randf() * TAU
			var vp := Vector3(p.x + cos(va) * 2.6 * sc, 0,
				p.y + sin(va) * 2.6 * sc)
			var vl := rng.randf_range(2.6, 4.6) * sc
			_cyl(root, vp + Vector3(0, 7.6 * sc - vl * 0.5, 0), 0.05, 0.08,
				vl, Color(0.20, 0.48, 0.26), 5)
		colliders.append({"pos": centre + Vector3(p.x, 0, p.y),
			"radius": 1.15})
	# Fern understory + orchid drifts (multimesh, 2 draws) + mushrooms.
	var fern_tf: Array[Transform3D] = []
	for i in 520:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 58.0
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if absf(p.x) < 4.2 or p.distance_to(Vector3(-26, 0, -8)) < 10.5:
			continue
		var sc := rng.randf_range(0.6, 1.25)
		fern_tf.append(Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)),
			p + Vector3(0, 0.45 * sc, 0)))
	var fern_mesh := CylinderMesh.new()
	fern_mesh.top_radius = 0.04
	fern_mesh.bottom_radius = 0.55
	fern_mesh.height = 0.95
	fern_mesh.radial_segments = 6
	fern_mesh.material = _mat(Color(0.16, 0.48, 0.24))
	_multimesh(root, fern_mesh, fern_tf)
	var orchid_tf: Array[Transform3D] = []
	for i in 130:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 55.0
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if absf(p.x) < 4.2:
			continue
		orchid_tf.append(Transform3D(Basis.IDENTITY,
			p + Vector3(0, rng.randf_range(0.35, 0.7), 0)))
	var orchid_mesh := SphereMesh.new()
	orchid_mesh.radius = 0.16
	orchid_mesh.height = 0.32
	orchid_mesh.radial_segments = 7
	orchid_mesh.rings = 4
	orchid_mesh.material = _emissive(Color(0.95, 0.55, 0.85), 0.9)
	_multimesh(root, orchid_mesh, orchid_tf)
	for i in 12:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(14.0, 50.0)
		if absf(p.x) < 6.0:
			continue
		_cyl(root, p + Vector3(0, 0.35, 0), 0.14, 0.20, 0.7,
			Color(0.90, 0.86, 0.74), 7)
		var cap := _sphere(root, p + Vector3(0, 0.85, 0), 0.55, Color.WHITE,
			Vector3(1.15, 0.55, 1.15))
		cap.mesh.material = _emissive(Color(0.45, 0.95, 0.70), 1.1)
	# Ruin walls + spore motes drifting in the canopy light.
	for wall in [Vector3(-48, 0, -24), Vector3(28, 0, 28),
			Vector3(-20, 0, -44), Vector3(48, 0, 6)]:
		_box(root, wall + Vector3(0, 1.5, 0), Vector3(7.5, 3.0, 1.0),
			stone_dark, rng.randf() * TAU)
		_sphere(root, wall + Vector3(1.5, 3.2, 0), 1.3, moss,
			Vector3(1.5, 0.4, 0.8))
		colliders.append({"pos": centre + wall, "radius": 3.2})
	for i in 26:
		var a := rng.randf() * TAU
		var mote := _sphere(root, Vector3(cos(a), 0, sin(a))
			* rng.randf_range(8.0, 52.0)
			+ Vector3(0, rng.randf_range(1.6, 5.5), 0), 0.13, Color.WHITE)
		mote.mesh.material = _emissive(Color(0.70, 1.0, 0.55), 2.0)
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Fernshade Camp (W) + Vinebridge Post (E): tents, fires, banners.
	_tent(root, Vector3(-28, 0, 24), 0.8, Color(0.36, 0.54, 0.36))
	_tent(root, Vector3(-17, 0, 26), -0.5, Color(0.46, 0.58, 0.38))
	_tent(root, Vector3(-29, 0, 14), 1.9, Color(0.32, 0.48, 0.34))
	_campfire(root, Vector3(-23, 0, 19))
	_label(root, "FERNSHADE CAMP", Vector3(-23, 5.8, 19),
		Color(0.80, 1.0, 0.75), 0.015)
	_tent(root, Vector3(29, 0, 17), -0.7, Color(0.52, 0.50, 0.34))
	_tent(root, Vector3(20, 0, 7), 0.6, Color(0.42, 0.52, 0.36))
	_campfire(root, Vector3(25, 0, 12))
	_label(root, "VINEBRIDGE POST", Vector3(25, 5.8, 12),
		Color(1.0, 0.92, 0.70), 0.014)
	# Vine bridge planks east of the post, over a fern gully strip.
	for i in 7:
		_box(root, Vector3(33.0 + float(i) * 1.15, 0.55, 12),
			Vector3(1.0, 0.12, 2.4), Color(0.44, 0.34, 0.22),
			rng.randf_range(-0.06, 0.06))
	for camp in [Vector3(-23, 0, 19), Vector3(25, 0, 12)]:
		for i in 4:
			var cp: Vector3 = camp + Vector3(rng.randf_range(-4.5, 4.5),
				0.4, rng.randf_range(-4.5, 4.5))
			_box(root, cp, Vector3(0.85, 0.8, 0.85),
				Color(0.50, 0.40, 0.27), rng.randf() * TAU)
			colliders.append({"pos": centre + cp, "radius": 0.6})
		_cyl(root, camp + Vector3(3.6, 0.55, -2.5), 0.42, 0.48, 1.1,
			Color(0.42, 0.32, 0.20), 10)
		var pole: Vector3 = camp + Vector3(-3.8, 0, 2.8)
		_cyl(root, pole + Vector3(0, 2.4, 0), 0.07, 0.09, 4.8,
			Color(0.34, 0.27, 0.18), 6)
		_box(root, pole + Vector3(0.75, 3.9, 0), Vector3(1.5, 1.9, 0.07),
			Color(0.20, 0.58, 0.30))
	# Sporecap Hollow (SW): authored glowing mushroom ring the quest
	# visits — tall teal caps around a moss disc, idol shard centre.
	var hollow := Vector3(-38, 0, 36)
	_cyl(root, hollow + Vector3(0, 0.08, 0), 6.4, 6.9, 0.14,
		Color(0.20, 0.40, 0.24), 28).cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 11:
		var ha := TAU * float(i) / 11.0
		var hp: Vector3 = hollow + Vector3(cos(ha), 0, sin(ha)) \
			* rng.randf_range(4.4, 5.8)
		var hh := rng.randf_range(1.1, 2.0)
		_cyl(root, hp + Vector3(0, hh * 0.5, 0), 0.16, 0.26, hh,
			Color(0.90, 0.86, 0.74), 7)
		var hcap := _sphere(root, hp + Vector3(0, hh + 0.25, 0),
			rng.randf_range(0.7, 1.05), Color.WHITE, Vector3(1.2, 0.55, 1.2))
		hcap.mesh.material = _emissive(Color(0.40, 0.95, 0.75), 1.4)
		colliders.append({"pos": centre + hp, "radius": 0.5})
	var shard := _box(root, hollow + Vector3(0, 0.9, 0),
		Vector3(0.9, 1.9, 0.9), stone_dark, 0.4)
	shard.rotation.z = 0.16
	_sphere(root, hollow + Vector3(0.3, 1.7, 0.4), 0.18,
		Color.WHITE).mesh.material = _emissive(Color(0.55, 1.0, 0.60), 1.8)
	colliders.append({"pos": centre + hollow, "radius": 1.1})
	_label(root, "SPORECAP HOLLOW", hollow + Vector3(0, 4.6, 0),
		Color(0.70, 1.0, 0.85), 0.012)
	# Boss arena at the gate: root ring, green braziers.
	for i in 12:
		var a := TAU * float(i) / 12.0
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.30:
			continue  # south entrance gap
		var p := Vector3(0, 0, -42) + Vector3(cos(a), 0, sin(a)) * 10.5
		var root_post := _cyl(root, p + Vector3(0, 1.6, 0), 0.22, 0.55,
			3.2, Color(0.34, 0.30, 0.20), 7)
		root_post.rotation.z = cos(a) * 0.38
		root_post.rotation.x = -sin(a) * 0.38
		_sphere(root, p + Vector3(0, 3.3, 0), 0.65, moss,
			Vector3(1.2, 0.55, 1.2))
		colliders.append({"pos": centre + p, "radius": 0.85})
	for sx in [-6.5, 6.5]:
		_cyl(root, Vector3(sx, 0.7, -36), 0.55, 0.8, 1.4, stone_dark, 9)
		var flame := _sphere(root, Vector3(sx, 1.9, -36), 0.5, Color.WHITE,
			Vector3(0.85, 1.4, 0.85))
		flame.mesh.material = _emissive(Color(0.50, 1.0, 0.45), 2.8)
	_label(root, "VESSKAR'S ARENA", Vector3(0, 7.8, -42),
		Color(0.75, 1.0, 0.65), 0.014)
	_signpost(root, Vector3(4.5, 0, 30),
		["← Fernshade Camp", "Vinebridge Post →",
			"Gate · Vesskar ↑"])

## Floor 5 live dressing: volcanic caldera. Cinderwatch Camp (W) +
## Ventkeeper's Rest (SE), Magma Mirror lava lake (W), Obsidian
## Spires (NW, Vorath), basalt columns (NE), sulfur vents (E),
## caldera rim strata ring, charred trees, boss arena at the gate.
## Lava burns (LAVA_HAZARDS above): pale basalt stepping-stones /
## crossing slabs mark the safe paths, an emissive warning ring
## rims the lake, and a warning sign stands on its east shore.
static func _build_emberfall_caldera(root: Node3D, centre: Vector3,
		colliders: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5107
	var basalt := Color(0.20, 0.18, 0.18)
	var basalt_dark := Color(0.13, 0.12, 0.13)
	var ash := Color(0.38, 0.34, 0.32)
	var disc := _cyl(root, Vector3(0, 0.0, 0), ZONE_RADIUS + 3.0,
		ZONE_RADIUS + 4.0, 0.10, Color(0.24, 0.20, 0.19), 48)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Ash-grey gate road slabs + camp path.
	for i in 15:
		var slab := _box(root, Vector3(rng.randf_range(-0.4, 0.4), 0.07,
			34.0 - float(i) * 6.0), Vector3(5.2, 0.08, 5.4),
			ash if i % 2 == 0 else Color(0.30, 0.27, 0.26),
			rng.randf_range(-0.04, 0.04))
		slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(root, Vector3(-12, 0.06, 20), Vector3(24, 0.05, 3.2),
		Color(0.33, 0.29, 0.27), 0.05).cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Caldera rim: dark strata walls on the west/east/north arc,
	# framing gate and tower; south stays open around spawn/return.
	var bands := [Color(0.22, 0.18, 0.17), Color(0.32, 0.22, 0.18),
		Color(0.16, 0.14, 0.15), Color(0.40, 0.26, 0.19)]
	for i in 26:
		var a := -PI * 0.92 + PI * 1.84 * float(i) / 25.0
		var dir := Vector3(sin(a), 0, -cos(a))
		if dir.z > 0.55:
			continue
		var pos := dir * rng.randf_range(56.0, 60.0)
		_strata(root, pos, rng.randf_range(9.0, 13.0),
			rng.randf_range(7.0, 12.0), -a, bands)
		colliders.append({"pos": centre + pos, "radius": 4.6})
	_label(root, "EMBERFALL CALDERA", Vector3(0, 14.5, -56),
		Color(1.0, 0.62, 0.35), 0.015)
	# Magma Mirror west: emissive lava lake, dark crust plates,
	# glowing cracks, shore boulders.
	_cyl(root, Vector3(-30, 0.06, -8), 11.4, 12.0, 0.12, basalt_dark,
		32).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lava := _cyl(root, Vector3(-30, 0.14, -8), 9.8, 10.2, 0.16,
		Color.WHITE, 32)
	lava.mesh.material = _emissive(Color(1.0, 0.38, 0.08), 1.9)
	lava.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 10:
		var a := rng.randf() * TAU
		var cp := Vector3(-30, 0.26, -8) + Vector3(cos(a), 0, sin(a)) \
			* rng.randf_range(1.0, 7.8)
		var plate := _cyl(root, cp, rng.randf_range(1.1, 2.2),
			rng.randf_range(1.3, 2.4), 0.18, basalt, 7)
		plate.rotation.y = rng.randf() * TAU
		plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 7:
		var crack := _box(root, Vector3(-30 + rng.randf_range(-7, 7), 0.30,
			-8 + rng.randf_range(-7, 7)),
			Vector3(rng.randf_range(2.5, 5.5), 0.05, 0.22), Color.WHITE,
			rng.randf() * TAU)
		crack.mesh.material = _emissive(Color(1.0, 0.72, 0.20), 2.6)
		crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lava_light := OmniLight3D.new()
	lava_light.position = Vector3(-30, 2.6, -8)
	lava_light.light_color = Color(1.0, 0.45, 0.16)
	lava_light.light_energy = 1.6
	lava_light.omni_range = 24.0
	root.add_child(lava_light)
	# Telegraph rim: emissive warning ring just outside the burn
	# edge, so the hazard boundary reads before it is crossed.
	var warn_ring := MeshInstance3D.new()
	var warn_mesh := TorusMesh.new()
	warn_mesh.inner_radius = 10.35
	warn_mesh.outer_radius = 10.75
	warn_mesh.rings = 48
	warn_mesh.ring_segments = 6
	warn_mesh.material = _emissive(Color(1.0, 0.55, 0.14), 1.6)
	warn_ring.mesh = warn_mesh
	warn_ring.position = Vector3(-30, 0.16, -8)
	warn_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(warn_ring)
	_signpost(root, Vector3(-17.5, 0, -3.5),
		["! MOLTEN GROUND !", "Cross on the pale stones"])
	_label(root, "MAGMA MIRROR", Vector3(-30, 6.2, -8),
		Color(1.0, 0.66, 0.38), 0.013)
	# Lava channels flanking the road (emissive strips, dark banks).
	for channel in [Vector3(-13, 0, -26), Vector3(15, 0, 2)]:
		for seg in 6:
			var sp: Vector3 = channel + Vector3(sin(float(seg) * 1.7) * 1.6,
				0.10, float(seg) * 4.4 - 11.0)
			var strip := _box(root, sp, Vector3(1.7, 0.10, 4.8),
				Color.WHITE, sin(float(seg) * 1.7) * 0.35)
			strip.mesh.material = _emissive(Color(1.0, 0.42, 0.10), 2.0)
			strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for side in [-1.35, 1.35]:
				_box(root, sp + Vector3(side, 0.22, 0),
					Vector3(0.8, 0.45, 4.6), basalt_dark,
					sin(float(seg) * 1.7) * 0.35)
	# Safe paths: pale basalt stepping-stones across the Magma
	# Mirror + a crossing slab over each channel (LAVA_SAFE_PATHS
	# discs; the pale tops read against the bright lava).
	for safe in LAVA_SAFE_PATHS:
		var sp: Vector3 = safe.pos
		var sr := float(safe.radius)
		var stone := _cyl(root, sp + Vector3(0, 0.20, 0), sr * 0.92,
			sr, 0.40, Color(0.52, 0.48, 0.44), 9)
		stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cap := _cyl(root, sp + Vector3(0, 0.42, 0), sr * 0.78,
			sr * 0.86, 0.08, Color(0.66, 0.61, 0.55), 9)
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Obsidian Spires NW: tilted black-glass cones around Vorath.
	for spire in [Vector3(-44, 0, -36), Vector3(-38, 0, -38),
			Vector3(-46, 0, -26), Vector3(-30, 0, -36),
			Vector3(-42, 0, -18), Vector3(-28, 0, -28)]:
		var h := rng.randf_range(5.0, 9.5)
		var cone := _cyl(root, spire + Vector3(0, h * 0.5, 0), 0.08,
			rng.randf_range(1.1, 1.7), h, Color(0.08, 0.08, 0.11), 6)
		cone.mesh.material = _mat(Color(0.08, 0.08, 0.11), 0.35)
		cone.rotation.z = rng.randf_range(-0.16, 0.16)
		cone.rotation.x = rng.randf_range(-0.12, 0.12)
		colliders.append({"pos": centre + spire, "radius": 1.5})
	_label(root, "OBSIDIAN SPIRES", Vector3(-38, 11.5, -32),
		Color(0.85, 0.80, 0.95), 0.013)
	# Basalt columns NE: hex-ish pillars of varied height.
	for i in 14:
		var bp := Vector3(40, 0, -30) + Vector3(rng.randf_range(-6, 6), 0,
			rng.randf_range(-5, 5))
		var bh := rng.randf_range(1.6, 5.6)
		_cyl(root, bp + Vector3(0, bh * 0.5, 0), 0.85, 0.95, bh,
			basalt if i % 2 == 0 else basalt_dark, 6)
		colliders.append({"pos": centre + bp, "radius": 1.0})
	_label(root, "BASALT COLUMNS", Vector3(40, 8.6, -30),
		Color(0.92, 0.84, 0.74), 0.012)
	# Sulfur vents east: yellow-rimmed cones, steam columns.
	for vent in [Vector3(34, 0, 4), Vector3(42, 0, 14),
			Vector3(28, 0, 16), Vector3(46, 0, -6)]:
		_cyl(root, vent + Vector3(0, 0.7, 0), 0.55, 1.7, 1.4,
			Color(0.45, 0.38, 0.20), 9)
		var mouth := _cyl(root, vent + Vector3(0, 1.45, 0), 0.52, 0.62,
			0.22, Color.WHITE, 9)
		mouth.mesh.material = _emissive(Color(0.95, 0.80, 0.25), 1.1)
		var steam := _cyl(root, vent + Vector3(0, 4.6, 0), 1.9, 0.5,
			6.4, Color.WHITE, 10)
		steam.mesh.material = _alpha(Color(0.88, 0.86, 0.80, 0.16))
		steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		colliders.append({"pos": centre + vent, "radius": 1.7})
	_label(root, "SULFUR VENTS", Vector3(36, 7.4, 8),
		Color(0.98, 0.88, 0.45), 0.012)
	# Charred trees: black trunks, bare angled branches, ember tips.
	var charred := [Vector2(-14, 38), Vector2(16, 36), Vector2(-48, 20),
		Vector2(48, 26), Vector2(-52, -6), Vector2(52, -16),
		Vector2(-10, -36), Vector2(12, -38), Vector2(-8, 12),
		Vector2(10, -16)]
	for p in charred:
		var sc := rng.randf_range(0.9, 1.35)
		var trunk := _cyl(root, Vector3(p.x, 2.2 * sc, p.y), 0.16 * sc,
			0.38 * sc, 4.4 * sc, Color(0.10, 0.09, 0.09), 7)
		trunk.rotation.z = rng.randf_range(-0.10, 0.10)
		for b in 4:
			var ba := TAU * float(b) / 4.0 + rng.randf() * 0.6
			var branch := _cyl(root, Vector3(p.x, 0, p.y)
				+ Vector3(cos(ba) * 1.1 * sc, (3.6 + rng.randf()) * sc,
					sin(ba) * 1.1 * sc), 0.04, 0.11 * sc, 2.4 * sc,
				Color(0.12, 0.10, 0.10), 5)
			branch.rotation = Vector3(sin(ba) * 0.85, 0, -cos(ba) * 0.85)
		var ember := _sphere(root, Vector3(p.x, 4.55 * sc, p.y), 0.16,
			Color.WHITE)
		ember.mesh.material = _emissive(Color(1.0, 0.50, 0.16), 2.2)
		colliders.append({"pos": centre + Vector3(p.x, 0, p.y),
			"radius": 0.55})
	# Ember crystals + ash tufts (multimesh) + drifting ember motes.
	for cluster in [Vector3(20, 0, -30), Vector3(-6, 0, -24),
			Vector3(44, 0, 32), Vector3(-48, 0, -34)]:
		for i in 5:
			var shard := _cyl(root, cluster + Vector3(
				rng.randf_range(-1.6, 1.6), rng.randf_range(0.8, 1.6),
				rng.randf_range(-1.6, 1.6)), 0.05, 0.42,
				rng.randf_range(1.8, 3.4), Color.WHITE, 6)
			shard.mesh.material = _emissive(Color(1.0, 0.48, 0.16), 1.3)
			shard.rotation.z = rng.randf_range(-0.35, 0.35)
		colliders.append({"pos": centre + cluster, "radius": 1.4})
	var tuft_tf: Array[Transform3D] = []
	for i in 420:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 58.0
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if absf(p.x) < 4.2 or p.distance_to(Vector3(-30, 0, -8)) < 12.0:
			continue
		var sc := rng.randf_range(0.55, 1.05)
		tuft_tf.append(Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)),
			p + Vector3(0, 0.42 * sc, 0)))
	var tuft_mesh := CylinderMesh.new()
	tuft_mesh.top_radius = 0.03
	tuft_mesh.bottom_radius = 0.22
	tuft_mesh.height = 0.62
	tuft_mesh.radial_segments = 5
	tuft_mesh.material = _mat(Color(0.45, 0.40, 0.36))
	_multimesh(root, tuft_mesh, tuft_tf)
	for i in 30:
		var a := rng.randf() * TAU
		var mote := _sphere(root, Vector3(cos(a), 0, sin(a))
			* rng.randf_range(8.0, 52.0)
			+ Vector3(0, rng.randf_range(1.6, 6.0), 0), 0.13, Color.WHITE)
		mote.mesh.material = _emissive(Color(1.0, 0.55, 0.20), 2.2)
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Cinderwatch Camp (W, sole settlement): dark tents, forge fire,
	# anvil block, crates, banner. Kaia stands at (-22, 20).
	_tent(root, Vector3(-28, 0, 24), 0.8, Color(0.34, 0.26, 0.24))
	_tent(root, Vector3(-17, 0, 25), -0.5, Color(0.42, 0.30, 0.24))
	_tent(root, Vector3(-29, 0, 14), 1.9, Color(0.30, 0.24, 0.22))
	_campfire(root, Vector3(-23, 0, 19))
	_label(root, "CINDERWATCH CAMP", Vector3(-23, 5.8, 19),
		Color(1.0, 0.72, 0.45), 0.015)
	_box(root, Vector3(-19.5, 0.45, 16.5), Vector3(1.5, 0.9, 0.9),
		basalt_dark, 0.4)  # forge anvil block
	_box(root, Vector3(-19.5, 1.05, 16.5), Vector3(1.9, 0.35, 0.6),
		Color(0.36, 0.34, 0.36), 0.4)
	colliders.append({"pos": centre + Vector3(-19.5, 0, 16.5),
		"radius": 1.0})
	for i in 4:
		var cp := Vector3(-23, 0.4, 19) + Vector3(
			rng.randf_range(-4.5, 4.5), 0, rng.randf_range(-4.5, 4.5))
		_box(root, cp, Vector3(0.85, 0.8, 0.85),
			Color(0.44, 0.34, 0.26), rng.randf() * TAU)
		colliders.append({"pos": centre + cp, "radius": 0.6})
	_cyl(root, Vector3(-19.4, 0.55, 21.5), 0.42, 0.48, 1.1,
		Color(0.38, 0.28, 0.20), 10)
	var pole := Vector3(-26.8, 0, 21.8)
	_cyl(root, pole + Vector3(0, 2.4, 0), 0.07, 0.09, 4.8,
		Color(0.26, 0.20, 0.16), 6)
	_box(root, pole + Vector3(0.75, 3.9, 0), Vector3(1.5, 1.9, 0.07),
		Color(0.85, 0.38, 0.14))
	# Ventkeeper's Rest (SE, second settlement): sulfur-yellow
	# tents, campfire, vent-reading totem. Sef stands at (32, 26).
	_tent(root, Vector3(37, 0, 30), -0.7, Color(0.52, 0.44, 0.24))
	_tent(root, Vector3(27, 0, 31), 0.6, Color(0.46, 0.38, 0.22))
	_tent(root, Vector3(38, 0, 21), 2.4, Color(0.40, 0.34, 0.20))
	_campfire(root, Vector3(33, 0, 25))
	_label(root, "VENTKEEPER'S REST", Vector3(33, 5.8, 25),
		Color(0.98, 0.86, 0.48), 0.015)
	for i in 3:
		var cp2 := Vector3(33, 0.4, 25) + Vector3(
			rng.randf_range(-4.5, 4.5), 0, rng.randf_range(-4.5, 4.5))
		_box(root, cp2, Vector3(0.85, 0.8, 0.85),
			Color(0.48, 0.38, 0.26), rng.randf() * TAU)
		colliders.append({"pos": centre + cp2, "radius": 0.6})
	_cyl(root, Vector3(29.5, 1.6, 22.5), 0.14, 0.20, 3.2,
		Color(0.34, 0.27, 0.18), 7)  # vent-reading totem pole
	var totem_eye := _sphere(root, Vector3(29.5, 3.45, 22.5), 0.30,
		Color.WHITE)
	totem_eye.mesh.material = _emissive(Color(0.95, 0.80, 0.25), 1.8)
	colliders.append({"pos": centre + Vector3(29.5, 0, 22.5),
		"radius": 0.5})
	# Boss arena at the gate: basalt ring, lava braziers.
	for i in 12:
		var a := TAU * float(i) / 12.0
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.30:
			continue  # south entrance gap
		var p := Vector3(0, 0, -42) + Vector3(cos(a), 0, sin(a)) * 10.5
		var post := _cyl(root, p + Vector3(0, 1.7, 0), 0.30, 0.70, 3.4,
			basalt_dark, 6)
		post.rotation.z = cos(a) * 0.22
		post.rotation.x = -sin(a) * 0.22
		var tip := _sphere(root, p + Vector3(0, 3.55, 0), 0.30, Color.WHITE)
		tip.mesh.material = _emissive(Color(1.0, 0.48, 0.16), 2.0)
		colliders.append({"pos": centre + p, "radius": 0.85})
	for sx in [-6.5, 6.5]:
		_cyl(root, Vector3(sx, 0.7, -36), 0.55, 0.8, 1.4, basalt_dark, 9)
		var flame := _sphere(root, Vector3(sx, 1.9, -36), 0.5, Color.WHITE,
			Vector3(0.85, 1.4, 0.85))
		flame.mesh.material = _emissive(Color(1.0, 0.46, 0.14), 2.8)
	_label(root, "PYRAX'S ARENA", Vector3(0, 7.8, -42),
		Color(1.0, 0.64, 0.38), 0.014)
	_signpost(root, Vector3(4.5, 0, 30),
		["← Cinderwatch Camp", "Ventkeeper's Rest →",
			"Gate · Pyrax ↑"])

## Floor 6 dressing: floating skyreef isles. Galehaven Roost (W,
## Nia + windmill), Kitewatch Rest (E, Lior + signal kites),
## sky-pool (W), Gale Spires (NW, Vey), Windward Lookout (NE),
## Banner Hollow (SE), sky-coral trees, satellite floating islets
## with waterfalls beyond the rail, wind ribbons, gust-lane
## streaks/banners/lee stones (WIND_LANES), boss arena at gate.
static func _build_skyreef_isles(root: Node3D, centre: Vector3,
		colliders: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6107
	var stone := Color(0.62, 0.66, 0.64)
	var stone_dark := Color(0.42, 0.50, 0.52)
	var coral := Color(0.92, 0.55, 0.52)
	var teal := Color(0.20, 0.72, 0.72)
	var disc := _cyl(root, Vector3(0, 0.0, 0), ZONE_RADIUS + 3.0,
		ZONE_RADIUS + 4.0, 0.10, Color(0.27, 0.58, 0.45), 48)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Island underside: inverted rock cone under the pad, so the
	# floor reads as a floating isle from the rail / return portal.
	var under := _cyl(root, Vector3(0, -6.4, 0), ZONE_RADIUS + 2.0,
		3.0, 12.6, Color(0.36, 0.40, 0.42), 36)
	under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Pale stone gate-road slabs + camp path.
	for i in 15:
		var slab := _box(root, Vector3(rng.randf_range(-0.4, 0.4), 0.07,
			34.0 - float(i) * 6.0), Vector3(5.2, 0.08, 5.4),
			stone if i % 2 == 0 else stone_dark,
			rng.randf_range(-0.04, 0.04))
		slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(root, Vector3(-12, 0.06, 20), Vector3(24, 0.05, 3.2),
		Color(0.55, 0.60, 0.55), 0.05).cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_label(root, "SKYREEF ISLES", Vector3(0, 14.5, -56),
		Color(0.65, 0.98, 1.0), 0.015)
	# Satellite floating islets beyond the rail: grass cap, inverted
	# rock cone, sky-coral tree, waterfall sheet on some.
	for spec in [[-78.0, 6.0, -30.0, 9.0], [76.0, 9.0, -38.0, 11.0],
			[-84.0, 11.0, 22.0, 8.0], [82.0, 5.0, 28.0, 9.5],
			[-40.0, 14.0, -78.0, 10.0], [44.0, 12.0, -80.0, 8.5],
			[0.0, 16.0, -92.0, 12.0]]:
		var ip := Vector3(spec[0], spec[1], spec[2])
		var ir: float = spec[3]
		_cyl(root, ip, ir, ir * 0.92, 0.8, Color(0.27, 0.58, 0.45), 20)
		var cone := _cyl(root, ip + Vector3(0, -ir * 0.62, 0),
			ir * 0.92, 0.6, ir * 1.25, Color(0.40, 0.44, 0.46), 16)
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cyl(root, ip + Vector3(0, 1.6, 0), 0.22, 0.42, 3.2,
			Color(0.45, 0.38, 0.32), 7)
		_sphere(root, ip + Vector3(0, 4.1, 0), 2.4,
			coral if int(spec[0]) % 2 == 0 else teal,
			Vector3(1.25, 0.62, 1.25))
		_sphere(root, ip + Vector3(1.6, 4.8, -0.8), 1.5,
			Color(0.98, 0.72, 0.62), Vector3(1.2, 0.6, 1.2))
		if ir > 9.0:
			var fall := _box(root, ip + Vector3(ir * 0.55, -5.5, 0),
				Vector3(1.6, 11.0, 0.18), Color.WHITE)
			fall.mesh.material = _alpha(Color(0.55, 0.90, 1.0, 0.35))
			fall.cast_shadow = \
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Sky-pool west: cyan water, coral rim, reeds, label.
	_cyl(root, Vector3(-26, 0.06, -8), 10.6, 11.2, 0.12,
		Color(0.55, 0.68, 0.60), 32).cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pool := _cyl(root, Vector3(-26, 0.13, -8), 9.0, 9.4, 0.14,
		Color.WHITE, 32)
	pool.mesh.material = _mat(Color(0.25, 0.78, 0.85), 0.22)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 14:
		var a := TAU * float(i) / 14.0
		var cp := Vector3(-26, 0, -8) + Vector3(cos(a), 0, sin(a)) * 10.2
		_sphere(root, cp + Vector3(0, 0.42, 0),
			rng.randf_range(0.55, 0.95),
			coral if i % 2 == 0 else teal, Vector3(1, 0.75, 1))
	for i in 10:
		var a := rng.randf() * TAU
		var lp := Vector3(-26, 0.22, -8) + Vector3(cos(a), 0, sin(a)) \
			* rng.randf_range(1.5, 7.5)
		_cyl(root, lp, 0.55, 0.55, 0.07, Color(0.30, 0.72, 0.52),
			10).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i % 3 == 0:
			_sphere(root, lp + Vector3(0, 0.2, 0), 0.2,
				Color(0.98, 0.80, 0.88), Vector3(1, 0.7, 1))
	_label(root, "THE SKY-POOL", Vector3(-26, 5.6, -8),
		Color(0.70, 0.98, 1.0), 0.012)
	# Gale Spires NW: tilted sky-coral cones around Vey.
	for spire in [Vector3(-44, 0, -36), Vector3(-38, 0, -38),
			Vector3(-46, 0, -26), Vector3(-30, 0, -36),
			Vector3(-42, 0, -18), Vector3(-28, 0, -28)]:
		var h := rng.randf_range(5.0, 9.5)
		var cone2 := _cyl(root, spire + Vector3(0, h * 0.5, 0), 0.10,
			rng.randf_range(1.1, 1.7), h,
			coral if int(spire.x) % 2 == 0 else teal, 7)
		cone2.rotation.z = rng.randf_range(-0.18, 0.18)
		cone2.rotation.x = rng.randf_range(-0.12, 0.12)
		var tip := _sphere(root, spire + Vector3(0, h + 0.25, 0), 0.30,
			Color.WHITE)
		tip.mesh.material = _emissive(Color(0.55, 0.95, 1.0), 1.8)
		colliders.append({"pos": centre + spire, "radius": 1.5})
	_label(root, "GALE SPIRES", Vector3(-38, 11.5, -32),
		Color(0.70, 0.98, 1.0), 0.013)
	# Windward Lookout NE: raised plank platform, posts, banner,
	# spyglass tube aimed at the gate.
	var look := Vector3(40, 0, -28)
	for sx in [-3.2, 3.2]:
		for sz in [-3.2, 3.2]:
			_cyl(root, look + Vector3(sx, 1.6, sz), 0.22, 0.30, 3.2,
				Color(0.45, 0.36, 0.26), 7)
	_box(root, look + Vector3(0, 3.35, 0), Vector3(8.4, 0.35, 8.4),
		Color(0.58, 0.46, 0.32), 0.08)
	for i in 5:
		_box(root, look + Vector3(-3.4 + float(i) * 1.7, 4.1, -3.9),
			Vector3(0.18, 1.3, 0.18), Color(0.45, 0.36, 0.26))
	_box(root, look + Vector3(0, 4.75, -3.9), Vector3(8.0, 0.18, 0.18),
		Color(0.45, 0.36, 0.26))
	var scope := _cyl(root, look + Vector3(-1.5, 4.6, -2.6), 0.16, 0.24,
		2.2, Color(0.72, 0.58, 0.30), 8)
	scope.rotation = Vector3(1.15, 0, 0.35)
	colliders.append({"pos": centre + look, "radius": 4.4})
	_label(root, "WINDWARD LOOKOUT", look + Vector3(0, 7.6, 0),
		Color(0.85, 0.98, 1.0), 0.012)
	# Sky-coral trees: pale trunks, coral/teal layered crowns.
	var trees := [Vector2(-14, 38), Vector2(16, 36), Vector2(-48, 20),
		Vector2(48, 26), Vector2(-52, -6), Vector2(52, -16),
		Vector2(-10, -36), Vector2(12, -38), Vector2(-8, 12),
		Vector2(10, -16), Vector2(34, 42), Vector2(-36, 42)]
	for p in trees:
		var sc := rng.randf_range(0.9, 1.35)
		var trunk := _cyl(root, Vector3(p.x, 2.0 * sc, p.y), 0.20 * sc,
			0.42 * sc, 4.0 * sc, Color(0.52, 0.46, 0.40), 7)
		trunk.rotation.z = rng.randf_range(-0.12, 0.12)
		_sphere(root, Vector3(p.x, 4.9 * sc, p.y), 2.7 * sc,
			coral if int(p.x) % 3 == 0 else teal, Vector3(1.3, 0.55, 1.3))
		_sphere(root, Vector3(p.x + 1.7 * sc, 5.7 * sc, p.y - 0.8 * sc),
			1.8 * sc, Color(0.98, 0.72, 0.62), Vector3(1.25, 0.5, 1.25))
		colliders.append({"pos": centre + Vector3(p.x, 0, p.y),
			"radius": 0.6})
	# Anemone tufts + sky flowers (multimesh) + drifting motes.
	var tuft_tf: Array[Transform3D] = []
	for i in 420:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 58.0
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if absf(p.x) < 4.2 or p.distance_to(Vector3(-26, 0, -8)) < 11.5:
			continue
		var sc := rng.randf_range(0.55, 1.05)
		tuft_tf.append(Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)),
			p + Vector3(0, 0.42 * sc, 0)))
	var tuft_mesh := CylinderMesh.new()
	tuft_mesh.top_radius = 0.16
	tuft_mesh.bottom_radius = 0.05
	tuft_mesh.height = 0.62
	tuft_mesh.radial_segments = 6
	tuft_mesh.material = _mat(Color(0.16, 0.52, 0.50))
	_multimesh(root, tuft_mesh, tuft_tf)
	var flower_tf: Array[Transform3D] = []
	for i in 130:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * sqrt(rng.randf()) * 55.0
		if absf(p.x) < 4.2:
			continue
		flower_tf.append(Transform3D(Basis.IDENTITY,
			p + Vector3(0, rng.randf_range(0.35, 0.7), 0)))
	var flower_mesh := SphereMesh.new()
	flower_mesh.radius = 0.16
	flower_mesh.height = 0.32
	flower_mesh.radial_segments = 7
	flower_mesh.rings = 4
	flower_mesh.material = _emissive(Color(0.98, 0.65, 0.80), 0.9)
	_multimesh(root, flower_mesh, flower_tf)
	for i in 30:
		var a := rng.randf() * TAU
		var mote := _sphere(root, Vector3(cos(a), 0, sin(a))
			* rng.randf_range(8.0, 52.0)
			+ Vector3(0, rng.randf_range(1.6, 6.0), 0), 0.13, Color.WHITE)
		mote.mesh.material = _emissive(Color(0.65, 0.98, 1.0), 2.0)
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Cloud puffs hugging the rim + wind ribbons streaming overhead.
	for i in 16:
		var a := TAU * float(i) / 16.0 + rng.randf_range(-0.12, 0.12)
		var cp := Vector3(cos(a), 0, sin(a)) * rng.randf_range(58.0, 66.0)
		var puff := _sphere(root, cp + Vector3(0, rng.randf_range(0.4, 2.4), 0),
			rng.randf_range(2.6, 4.4), Color.WHITE, Vector3(1.5, 0.45, 1.1))
		puff.mesh.material = _alpha(Color(0.96, 0.99, 1.0, 0.55))
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ribbon in 3:
		var ry := 8.0 + float(ribbon) * 3.0
		for seg in 9:
			var t := float(seg) / 8.0
			var rp := Vector3(lerpf(-52.0, 52.0, t),
				ry + sin(t * PI * 2.0 + float(ribbon)) * 1.6,
				-34.0 + float(ribbon) * 26.0 + cos(t * PI) * 6.0)
			var strip := _box(root, rp, Vector3(11.0, 0.10, 1.1),
				Color.WHITE, cos(t * PI * 2.0) * 0.22)
			strip.mesh.material = _alpha(Color(0.60, 0.95, 1.0, 0.20))
			strip.cast_shadow = \
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Galehaven Roost (W, sole settlement): windmill, tents, fire,
	# crates, streaming banners. Nia stands at (-22, 20).
	var mill := Vector3(-33, 0, 27)
	_cyl(root, mill + Vector3(0, 3.6, 0), 1.9, 2.7, 7.2,
		Color(0.78, 0.72, 0.62), 12)
	_cyl(root, mill + Vector3(0, 8.3, 0), 0.15, 2.5, 2.4, teal, 12)
	_box(root, mill + Vector3(0, 1.5, 2.45), Vector3(1.3, 2.6, 0.25),
		Color(0.42, 0.32, 0.22))
	var hub := mill + Vector3(0, 6.9, 2.75)
	_sphere(root, hub, 0.42, Color(0.45, 0.36, 0.26))
	for sail in 4:
		var sa := PI * 0.25 + float(sail) * PI * 0.5
		var blade := _box(root, hub + Vector3(cos(sa) * 2.9,
			sin(sa) * 2.9, 0), Vector3(1.15, 5.4, 0.10),
			Color(0.94, 0.90, 0.80))
		blade.rotation.z = sa - PI * 0.5
	colliders.append({"pos": centre + mill, "radius": 3.0})
	_tent(root, Vector3(-28, 0, 24), 0.8, Color(0.55, 0.78, 0.78))
	_tent(root, Vector3(-17, 0, 25), -0.5, Color(0.88, 0.70, 0.60))
	_tent(root, Vector3(-29, 0, 14), 1.9, Color(0.62, 0.82, 0.72))
	_campfire(root, Vector3(-23, 0, 19))
	_label(root, "GALEHAVEN ROOST", Vector3(-23, 6.4, 19),
		Color(0.75, 0.98, 1.0), 0.015)
	for i in 4:
		var cp := Vector3(-23, 0.4, 19) + Vector3(
			rng.randf_range(-4.5, 4.5), 0, rng.randf_range(-4.5, 4.5))
		_box(root, cp, Vector3(0.85, 0.8, 0.85),
			Color(0.55, 0.46, 0.34), rng.randf() * TAU)
		colliders.append({"pos": centre + cp, "radius": 0.6})
	_cyl(root, Vector3(-19.4, 0.55, 21.5), 0.42, 0.48, 1.1,
		Color(0.50, 0.40, 0.28), 10)
	for pole in [Vector3(-26.8, 0, 21.8), Vector3(-18.5, 0, 15.5)]:
		_cyl(root, pole + Vector3(0, 2.6, 0), 0.07, 0.09, 5.2,
			Color(0.42, 0.34, 0.24), 6)
		var banner := _box(root, pole + Vector3(1.35, 4.5, 0),
			Vector3(2.7, 0.85, 0.07), teal)
		banner.rotation.z = 0.10
		var tail := _box(root, pole + Vector3(3.1, 4.35, 0),
			Vector3(1.1, 0.45, 0.07), coral)
		tail.rotation.z = 0.28
	# Plank walkway east from the roost toward the road.
	for i in 7:
		_box(root, Vector3(-15.5 + float(i) * 1.55, 0.32, 20.5),
			Vector3(1.35, 0.12, 2.4), Color(0.58, 0.46, 0.32),
			rng.randf_range(-0.05, 0.05))
	# Boss arena at the gate: hovering stone ring, cyan braziers.
	for i in 12:
		var a := TAU * float(i) / 12.0
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.30:
			continue  # south entrance gap
		var p := Vector3(0, 0, -42) + Vector3(cos(a), 0, sin(a)) * 10.5
		var post := _box(root, p + Vector3(0, 1.7, 0),
			Vector3(1.1, 2.6, 0.9), stone_dark, -a)
		post.rotation.z = cos(a) * 0.30
		post.rotation.x = -sin(a) * 0.30
		var tip2 := _sphere(root, p + Vector3(0, 3.35, 0), 0.30,
			Color.WHITE)
		tip2.mesh.material = _emissive(Color(0.55, 0.95, 1.0), 2.0)
		colliders.append({"pos": centre + p, "radius": 0.85})
	for sx in [-6.5, 6.5]:
		_cyl(root, Vector3(sx, 0.7, -36), 0.55, 0.8, 1.4, stone_dark, 9)
		var flame := _sphere(root, Vector3(sx, 1.9, -36), 0.5, Color.WHITE,
			Vector3(0.85, 1.4, 0.85))
		flame.mesh.material = _emissive(Color(0.45, 0.92, 1.0), 2.8)
	_label(root, "AURETH'S ARENA", Vector3(0, 7.8, -42),
		Color(0.70, 0.98, 1.0), 0.014)
	# Kitewatch Rest (E settlement): tents, fire, signal-kite poles
	# with streaming kite diamonds. Lior stands at (32, 26).
	_tent(root, Vector3(37, 0, 30), -0.7, Color(0.88, 0.62, 0.55))
	_tent(root, Vector3(27, 0, 31), 0.6, Color(0.55, 0.78, 0.78))
	_tent(root, Vector3(38, 0, 21), 2.2, Color(0.62, 0.82, 0.72))
	_campfire(root, Vector3(32, 0, 26))
	_label(root, "KITEWATCH REST", Vector3(32, 6.4, 26),
		Color(0.75, 0.98, 1.0), 0.015)
	for i in 4:
		var kp := Vector3(32, 0.4, 26) + Vector3(
			rng.randf_range(-4.5, 4.5), 0, rng.randf_range(-4.5, 4.5))
		_box(root, kp, Vector3(0.85, 0.8, 0.85),
			Color(0.55, 0.46, 0.34), rng.randf() * TAU)
		colliders.append({"pos": centre + kp, "radius": 0.6})
	for pole2 in [Vector3(28.5, 0, 22.5), Vector3(35.5, 0, 29.5)]:
		_cyl(root, pole2 + Vector3(0, 3.1, 0), 0.07, 0.10, 6.2,
			Color(0.42, 0.34, 0.24), 6)
		var kite := _box(root, pole2 + Vector3(-1.6, 6.6, 0),
			Vector3(1.5, 1.9, 0.07), coral)
		kite.rotation.z = 0.78
		var ktail := _box(root, pole2 + Vector3(-2.9, 5.5, 0),
			Vector3(1.6, 0.28, 0.07), teal)
		ktail.rotation.z = 0.45
		colliders.append({"pos": centre + pole2, "radius": 0.4})
	# Banner Hollow (SE): torn standards ring, coral rubble.
	var hollow := Vector3(38, 0, 36)
	for i in 9:
		var ha := TAU * float(i) / 9.0
		var hp := hollow + Vector3(cos(ha), 0, sin(ha)) * 6.5
		_cyl(root, hp + Vector3(0, 2.0, 0), 0.06, 0.09, 4.0,
			Color(0.42, 0.34, 0.24), 6)
		var torn := _box(root, hp + Vector3(-0.85, 3.45, 0),
			Vector3(1.7, 0.7, 0.06),
			coral if i % 2 == 0 else teal)
		torn.rotation.z = rng.randf_range(0.05, 0.30)
		_sphere(root, hp + Vector3(0.6, 0.3, 0.4),
			rng.randf_range(0.4, 0.7), stone_dark, Vector3(1, 0.7, 1))
		colliders.append({"pos": centre + hp, "radius": 0.4})
	_label(root, "BANNER HOLLOW", hollow + Vector3(0, 6.2, 0),
		Color(0.85, 0.98, 1.0), 0.012)
	# Gust lanes (WIND_LANES): pale streak strips streaming along
	# the push direction, banner poles at both ends, and a lee
	# stone + cyan shelter ring at every WIND_SHELTERS disc, so a
	# lane, its direction and its shelter read at a glance.
	for lane in WIND_LANES:
		var la: Vector3 = lane.a
		var lb: Vector3 = lane.b
		var ldir: Vector3 = lane.dir
		var yaw := atan2(ldir.x, ldir.z)
		var steps := int(la.distance_to(lb) / 3.0)
		for i in steps + 1:
			var lp2 := la.lerp(lb, float(i) / float(maxi(1, steps)))
			for side in [-1.6, 0.0, 1.6]:
				var off: Vector3 = Vector3(ldir.z, 0, -ldir.x) * float(side)
				var streak := _box(root, lp2 + off
					+ Vector3(0, 0.10, 0), Vector3(0.5, 0.06, 2.4),
					Color.WHITE, yaw)
				streak.mesh.material = _alpha(
					Color(0.65, 0.97, 1.0, 0.38))
				streak.cast_shadow = \
					GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for endp in [la, lb]:
			_cyl(root, endp + Vector3(0, 2.6, 0), 0.07, 0.09, 5.2,
				Color(0.42, 0.34, 0.24), 6)
			var lban := _box(root, endp + ldir * 1.35
				+ Vector3(0, 4.5, 0), Vector3(0.07, 0.85, 2.7)
				if absf(ldir.z) > 0.5 else Vector3(2.7, 0.85, 0.07),
				teal)
			lban.rotation.z = 0.10 * ldir.x
			lban.rotation.x = -0.10 * ldir.z
			colliders.append({"pos": centre + endp, "radius": 0.4})
	for shelter in WIND_SHELTERS:
		var sp3: Vector3 = shelter.pos
		var ring := _cyl(root, sp3 + Vector3(0, 0.09, 0),
			float(shelter.radius), float(shelter.radius), 0.08,
			Color.WHITE, 24)
		ring.mesh.material = _alpha(Color(0.45, 0.95, 1.0, 0.30))
		ring.cast_shadow = \
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var slab2 := _box(root, sp3 + Vector3(0, 1.5, 0),
			Vector3(0.7, 3.0, 3.4) if absf(sp3.x) > 1.0
			else Vector3(3.4, 3.0, 0.7), stone_dark)
		slab2.rotation.z = 0.06
		var stip := _sphere(root, sp3 + Vector3(0, 3.25, 0), 0.26,
			Color.WHITE)
		stip.mesh.material = _emissive(Color(0.55, 0.95, 1.0), 1.8)
		colliders.append({"pos": centre + sp3, "radius": 0.8})
	_label(root, "LEE STONE — SHELTER", Vector3(-14, 4.6, 6),
		Color(0.70, 0.98, 1.0), 0.010)
	_signpost(root, Vector3(4.5, 0, 30),
		["← Galehaven Roost", "Kitewatch Rest →",
			"Gate · Aureth ↑"])

## Floor 7 dressing (LIVE): the Sunken Choir — a flooded
## cathedral ruin. Cantor's Landing (W, Neris) + Tidekeeper's
## Rest (E, Maren), the Drowned Nave (W pool), Sunken Belfry
## (NW, Thren), the Organ Steps (E), the Drowned Stalls (SE),
## broken colonnades, weeping statues, drowned cypresses,
## satellite flooded islets beyond the rail, boss arena at the
## gate. Flood zones rise on the tide cycle (FLOOD_ZONES);
## pews, aisle, pearl stones and causeway are the dry route.
static func _build_sunken_choir(root: Node3D, centre: Vector3,
		colliders: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7107
	var stone := Color(0.52, 0.58, 0.56)
	var stone_dark := Color(0.30, 0.38, 0.38)
	var moss := Color(0.18, 0.42, 0.34)
	var gold := Color(0.78, 0.62, 0.30)
	var aqua := Color(0.35, 0.95, 0.90)
	var disc := _cyl(root, Vector3(0, 0.0, 0), ZONE_RADIUS + 3.0,
		ZONE_RADIUS + 4.0, 0.10, Color(0.16, 0.32, 0.30), 48)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Island underside: wet rock cone under the pad.
	var under := _cyl(root, Vector3(0, -6.4, 0), ZONE_RADIUS + 2.0,
		3.0, 12.6, Color(0.20, 0.28, 0.28), 36)
	under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Causeway gate road: pale wet slabs, aqua rune studs at edges.
	for i in 15:
		var slab := _box(root, Vector3(rng.randf_range(-0.4, 0.4), 0.07,
			34.0 - float(i) * 6.0), Vector3(5.2, 0.08, 5.4),
			stone if i % 2 == 0 else stone_dark,
			rng.randf_range(-0.04, 0.04))
		slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for sx in [-2.9, 2.9]:
			var stud := _sphere(root, Vector3(sx, 0.22,
				34.0 - float(i) * 6.0), 0.16, Color.WHITE)
			stud.mesh.material = _emissive(aqua, 1.6)
			stud.cast_shadow = \
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(root, Vector3(-12, 0.06, 20), Vector3(24, 0.05, 3.2),
		Color(0.42, 0.48, 0.44), 0.05).cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_label(root, "THE SUNKEN CHOIR", Vector3(0, 14.5, -56),
		Color(0.65, 0.98, 0.95), 0.015)
	# Satellite flooded islets beyond the rail: moss cap, rock cone,
	# broken arch, waterfall sheet on the larger ones.
	for spec in [[-78.0, 5.0, -30.0, 9.0], [76.0, 8.0, -38.0, 11.0],
			[-84.0, 10.0, 22.0, 8.0], [82.0, 4.0, 28.0, 9.5],
			[-40.0, 13.0, -78.0, 10.0], [44.0, 11.0, -80.0, 8.5],
			[0.0, 15.0, -92.0, 12.0]]:
		var ip := Vector3(spec[0], spec[1], spec[2])
		var ir: float = spec[3]
		_cyl(root, ip, ir, ir * 0.92, 0.8, moss, 20)
		var cone := _cyl(root, ip + Vector3(0, -ir * 0.62, 0),
			ir * 0.92, 0.6, ir * 1.25, Color(0.24, 0.32, 0.32), 16)
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for sx in [-2.2, 2.2]:
			_cyl(root, ip + Vector3(sx, 2.4, 0), 0.42, 0.52, 4.8,
				stone, 9)
		_box(root, ip + Vector3(0, 5.1, 0), Vector3(6.2, 0.7, 1.1),
			stone_dark, 0.15)
		if ir > 9.0:
			var fall := _box(root, ip + Vector3(ir * 0.55, -5.5, 0),
				Vector3(1.6, 11.0, 0.18), Color.WHITE)
			fall.mesh.material = _alpha(Color(0.45, 0.90, 0.95, 0.35))
			fall.cast_shadow = \
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Flooded pools: Drowned Nave (W) + east lagoon. Shallow alpha
	# water over a dark basin, ripple discs, lily pads, glow pearls.
	for pool_spec in [[-26.0, -8.0, 10.5], [30.0, -4.0, 8.5],
			[-34.0, 34.0, 7.0]]:
		var pc := Vector3(pool_spec[0], 0, pool_spec[1])
		var pr: float = pool_spec[2]
		_cyl(root, pc + Vector3(0, 0.05, 0), pr + 1.2, pr + 1.8, 0.12,
			Color(0.22, 0.34, 0.32), 32).cast_shadow = \
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var water := _cyl(root, pc + Vector3(0, 0.16, 0), pr, pr + 0.4,
			0.16, Color.WHITE, 32)
		water.mesh.material = _alpha(Color(0.10, 0.55, 0.62, 0.72))
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for ring_i in 3:
			var rr := pr * (0.35 + float(ring_i) * 0.22)
			var ripple := _cyl(root, pc + Vector3(0, 0.26, 0), rr, rr,
				0.04, Color.WHITE, 28)
			ripple.mesh.material = _alpha(Color(0.65, 0.98, 0.95, 0.16))
			ripple.cast_shadow = \
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in 9:
			var a := rng.randf() * TAU
			var lp := pc + Vector3(cos(a), 0, sin(a)) \
				* rng.randf_range(1.5, pr - 1.5)
			_cyl(root, lp + Vector3(0, 0.28, 0), 0.55, 0.55, 0.07,
				Color(0.20, 0.58, 0.40), 10).cast_shadow = \
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if i % 3 == 0:
				var pearl := _sphere(root, lp + Vector3(0, 0.45, 0),
					0.17, Color.WHITE)
				pearl.mesh.material = _emissive(aqua, 2.0)
				pearl.cast_shadow = \
					GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Drowned Nave: broken arch ring + submerged pews + altar.
	for i in 8:
		var a := TAU * float(i) / 8.0
		if i == 2:
			continue  # collapsed bay, the way in from the road
		var p := Vector3(-26, 0, -8) + Vector3(cos(a), 0, sin(a)) * 12.5
		var h := rng.randf_range(3.4, 6.2)
		_cyl(root, p + Vector3(0, h * 0.5, 0), 0.55, 0.72, h, stone, 10)
		_box(root, p + Vector3(0, h + 0.3, 0), Vector3(1.7, 0.55, 1.7),
			stone_dark, -a)
		if i % 2 == 0:
			var moss_cap := _sphere(root, p + Vector3(0, h + 0.75, 0),
				0.85, moss, Vector3(1.15, 0.45, 1.15))
			moss_cap.cast_shadow = \
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		colliders.append({"pos": centre + p, "radius": 0.95})
	for row in 4:
		for side in [-1.0, 1.0]:
			var pew := _box(root, Vector3(-26.0 + side * 4.2, 0.42,
				-14.0 + float(row) * 3.4), Vector3(5.6, 0.5, 1.1),
				Color(0.34, 0.26, 0.18), rng.randf_range(-0.06, 0.06))
			pew.rotation.z = rng.randf_range(-0.05, 0.05)
			_box(root, Vector3(-26.0 + side * 4.2, 0.95,
				-13.45 + float(row) * 3.4), Vector3(5.6, 1.0, 0.22),
				Color(0.30, 0.22, 0.15))
	_box(root, Vector3(-26, 0.65, -17.5), Vector3(4.6, 1.3, 1.8), stone)
	var altar_gem := _sphere(root, Vector3(-26, 1.75, -17.5), 0.34,
		Color.WHITE)
	altar_gem.mesh.material = _emissive(aqua, 2.4)
	colliders.append({"pos": centre + Vector3(-26, 0, -17.5),
		"radius": 2.2})
	_label(root, "THE DROWNED NAVE", Vector3(-26, 8.6, -8),
		Color(0.70, 0.98, 0.95), 0.013)
	# Broken colonnades flanking the causeway.
	for cx in [-14.0, 14.0]:
		for i in 6:
			var cz := -28.0 + float(i) * 7.5
			if cx > 0.0 and i == 3:
				# Fallen column across the east grass.
				var fallen := _cyl(root, Vector3(cx + 2.5, 0.65, cz),
					0.62, 0.62, 6.4, stone, 10)
				fallen.rotation = Vector3(0, 0.5, PI * 0.5)
				colliders.append({"pos": centre + Vector3(cx + 2.5, 0, cz),
					"radius": 1.6})
				continue
			var ch := rng.randf_range(3.0, 7.0)
			_cyl(root, Vector3(cx, ch * 0.5, cz), 0.58, 0.75, ch,
				stone if i % 2 == 0 else stone_dark, 10)
			_box(root, Vector3(cx, ch + 0.28, cz),
				Vector3(1.8, 0.55, 1.8), stone_dark)
			_sphere(root, Vector3(cx, ch + 0.72, cz), 0.8, moss,
				Vector3(1.1, 0.42, 1.1))
			colliders.append({"pos": centre + Vector3(cx, 0, cz),
				"radius": 0.95})
	# Sunken Belfry NW: broken tower, hanging bell, tilted spire.
	var belfry := Vector3(-40, 0, -34)
	_cyl(root, belfry + Vector3(0, 5.0, 0), 3.4, 4.3, 10.0, stone, 12)
	_cyl(root, belfry + Vector3(0, 10.6, 0), 3.9, 3.5, 1.2, stone_dark, 12)
	var spire := _cyl(root, belfry + Vector3(1.4, 13.2, 0), 0.18, 2.6,
		4.6, Color(0.16, 0.42, 0.46), 10)
	spire.rotation.z = 0.30
	_box(root, belfry + Vector3(0, 2.2, 4.05), Vector3(2.0, 4.4, 0.35),
		Color(0.08, 0.12, 0.13))
	_box(root, belfry + Vector3(0, 7.6, 3.55), Vector3(2.6, 3.2, 0.3),
		Color(0.08, 0.12, 0.13))
	var bell := _sphere(root, belfry + Vector3(0, 7.4, 3.9), 1.05, gold,
		Vector3(1.0, 1.25, 1.0))
	bell.rotation.z = 0.12
	_cyl(root, belfry + Vector3(0, 6.15, 3.9), 0.28, 0.28, 0.5,
		stone_dark, 8)
	for chain_i in 3:
		var chain := _box(root, belfry + Vector3(-0.7 + float(chain_i) * 0.7,
			9.3, 3.8), Vector3(0.09, 2.2, 0.09), stone_dark)
		chain.rotation.z = rng.randf_range(-0.08, 0.08)
	colliders.append({"pos": centre + belfry, "radius": 4.6})
	_label(root, "SUNKEN BELFRY", belfry + Vector3(0, 16.4, 0),
		Color(0.70, 0.98, 0.95), 0.013)
	# Thren's ring: drowned standing stones with small bells.
	for i in 7:
		var a := TAU * float(i) / 7.0
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.35:
			continue  # south entrance gap
		var p := Vector3(-34, 0, -24) + Vector3(cos(a), 0, sin(a)) * 7.5
		_box(root, p + Vector3(0, 1.25, 0), Vector3(1.0, 2.5, 0.85),
			stone_dark, -a)
		_sphere(root, p + Vector3(0, 2.85, 0), 0.34, gold,
			Vector3(1.0, 1.2, 1.0))
		colliders.append({"pos": centre + p, "radius": 0.8})
	# The Organ Steps E: gold/teal pipe ranks over flooded steps.
	var organ := Vector3(40, 0, -28)
	for step_i in 3:
		_box(root, organ + Vector3(0, 0.3 + float(step_i) * 0.55,
			4.5 - float(step_i) * 2.2),
			Vector3(13.0 - float(step_i) * 2.0, 0.6, 2.4), stone)
	for pipe_i in 9:
		var ph := 4.0 + sin(float(pipe_i) / 8.0 * PI) * 6.5
		_cyl(root, organ + Vector3(-6.0 + float(pipe_i) * 1.5,
			ph * 0.5 + 1.2, -2.5), 0.52, 0.62, ph,
			gold if pipe_i % 2 == 0 else Color(0.20, 0.55, 0.58), 10)
	_box(root, organ + Vector3(0, 1.5, -2.5), Vector3(14.5, 1.6, 1.6),
		stone_dark)
	colliders.append({"pos": centre + organ + Vector3(0, 0, -2.5),
		"radius": 5.5})
	_label(root, "THE ORGAN STEPS", organ + Vector3(0, 13.6, -2),
		Color(0.85, 0.98, 0.95), 0.012)
	# Weeping statues: robed figures with bowed heads.
	for sp in [Vector3(-12, 0, 42), Vector3(26, 0, 40),
			Vector3(-46, 0, 30), Vector3(48, 0, 8),
			Vector3(-8, 0, -38), Vector3(10, 0, -36)]:
		_cyl(root, sp + Vector3(0, 0.35, 0), 0.95, 1.15, 0.7, stone_dark, 10)
		_cyl(root, sp + Vector3(0, 2.0, 0), 0.42, 0.85, 2.7, stone, 10)
		var head := _sphere(root, sp + Vector3(0, 3.65, 0.18), 0.42, stone)
		head.rotation.x = 0.45
		_cyl(root, sp + Vector3(0, 4.05, -0.1), 0.08, 0.55, 0.9, moss, 8)
		colliders.append({"pos": centre + sp, "radius": 1.05})
	# Drowned cypresses: dark trunks, hanging moss crowns.
	var trees := [Vector2(-14, 38), Vector2(16, 34), Vector2(-50, 16),
		Vector2(50, 22), Vector2(-52, -14), Vector2(52, -18),
		Vector2(-10, -34), Vector2(22, -36), Vector2(36, 40),
		Vector2(-38, 44), Vector2(44, -40), Vector2(-48, -40)]
	for p in trees:
		var sc := rng.randf_range(0.9, 1.35)
		var trunk := _cyl(root, Vector3(p.x, 2.4 * sc, p.y), 0.24 * sc,
			0.55 * sc, 4.8 * sc, Color(0.24, 0.20, 0.16), 7)
		trunk.rotation.z = rng.randf_range(-0.10, 0.10)
		_sphere(root, Vector3(p.x, 5.6 * sc, p.y), 2.3 * sc, moss,
			Vector3(1.15, 0.85, 1.15))
		_sphere(root, Vector3(p.x + 1.3 * sc, 4.7 * sc, p.y),
			1.4 * sc, Color(0.24, 0.52, 0.40), Vector3(0.8, 1.25, 0.8))
		colliders.append({"pos": centre + Vector3(p.x, 0, p.y),
			"radius": 0.65})
	# Reeds + glow pearls (multimesh) + drifting mist motes.
	var reed_tf: Array[Transform3D] = []
	for i in 460:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 58.0
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if absf(p.x) < 4.2:
			continue
		var sc := rng.randf_range(0.7, 1.5)
		reed_tf.append(Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)),
			p + Vector3(0, 0.55 * sc, 0)))
	var reed_mesh := CylinderMesh.new()
	reed_mesh.top_radius = 0.05
	reed_mesh.bottom_radius = 0.11
	reed_mesh.height = 1.15
	reed_mesh.radial_segments = 5
	reed_mesh.material = _mat(Color(0.22, 0.55, 0.42))
	_multimesh(root, reed_mesh, reed_tf)
	var pearl_tf: Array[Transform3D] = []
	for i in 110:
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * sqrt(rng.randf()) * 55.0
		if absf(p.x) < 4.2:
			continue
		pearl_tf.append(Transform3D(Basis.IDENTITY,
			p + Vector3(0, rng.randf_range(0.3, 0.65), 0)))
	var pearl_mesh := SphereMesh.new()
	pearl_mesh.radius = 0.15
	pearl_mesh.height = 0.30
	pearl_mesh.radial_segments = 7
	pearl_mesh.rings = 4
	pearl_mesh.material = _emissive(aqua, 1.1)
	_multimesh(root, pearl_mesh, pearl_tf)
	for i in 26:
		var a := rng.randf() * TAU
		var mote := _sphere(root, Vector3(cos(a), 0, sin(a))
			* rng.randf_range(8.0, 52.0)
			+ Vector3(0, rng.randf_range(1.4, 5.5), 0), 0.13, Color.WHITE)
		mote.mesh.material = _emissive(Color(0.65, 0.98, 0.95), 1.8)
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Mist puffs hugging the rim.
	for i in 16:
		var a := TAU * float(i) / 16.0 + rng.randf_range(-0.12, 0.12)
		var cp := Vector3(cos(a), 0, sin(a)) * rng.randf_range(56.0, 65.0)
		var puff := _sphere(root, cp + Vector3(0, rng.randf_range(0.5, 2.6), 0),
			rng.randf_range(2.8, 4.6), Color.WHITE, Vector3(1.6, 0.42, 1.1))
		puff.mesh.material = _alpha(Color(0.82, 0.96, 0.96, 0.42))
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Cantor's Landing (W settlement): tents, fire,
	# dock planks toward the nave, crates, bell shrine, banners.
	# Neris stands at (-22, 20).
	_tent(root, Vector3(-31, 0, 23), 0.8, Color(0.24, 0.55, 0.58))
	_tent(root, Vector3(-28, 0, 13), 1.9, Color(0.62, 0.72, 0.66))
	_tent(root, Vector3(-13, 0, 24), -0.5, Color(0.78, 0.68, 0.48))
	_campfire(root, Vector3(-23, 0, 19))
	_label(root, "CANTOR'S LANDING", Vector3(-23, 6.4, 19),
		Color(0.75, 0.98, 0.95), 0.015)
	for i in 8:
		_box(root, Vector3(-26.0 + rng.randf_range(-0.15, 0.15), 0.38,
			10.5 - float(i) * 1.55), Vector3(2.6, 0.14, 1.35),
			Color(0.42, 0.33, 0.22), rng.randf_range(-0.04, 0.04))
	for i in 4:
		var cp := Vector3(-23, 0.4, 19) + Vector3(
			rng.randf_range(-4.5, 4.5), 0, rng.randf_range(-4.5, 4.5))
		_box(root, cp, Vector3(0.85, 0.8, 0.85),
			Color(0.50, 0.42, 0.30), rng.randf() * TAU)
		colliders.append({"pos": centre + cp, "radius": 0.6})
	_cyl(root, Vector3(-19.4, 0.55, 21.5), 0.42, 0.48, 1.1,
		Color(0.45, 0.36, 0.26), 10)
	# Bell shrine: stone frame, small gold bell, aqua flame bowls.
	var shrine := Vector3(-27, 0, 26)
	for sx in [-1.3, 1.3]:
		_cyl(root, shrine + Vector3(sx, 1.7, 0), 0.22, 0.30, 3.4,
			stone, 8)
	_box(root, shrine + Vector3(0, 3.65, 0), Vector3(3.6, 0.45, 0.8),
		stone_dark)
	_sphere(root, shrine + Vector3(0, 2.75, 0), 0.55, gold,
		Vector3(1.0, 1.25, 1.0))
	colliders.append({"pos": centre + shrine, "radius": 1.5})
	for pole in [Vector3(-26.8, 0, 21.8), Vector3(-18.5, 0, 15.5)]:
		_cyl(root, pole + Vector3(0, 2.6, 0), 0.07, 0.09, 5.2,
			Color(0.36, 0.29, 0.20), 6)
		var banner := _box(root, pole + Vector3(1.15, 4.35, 0),
			Vector3(2.3, 1.15, 0.07), Color(0.16, 0.50, 0.55))
		banner.rotation.z = 0.06
		var stripe := _box(root, pole + Vector3(1.15, 3.95, 0.02),
			Vector3(2.3, 0.28, 0.07), gold)
		stripe.rotation.z = 0.06
	# Flood zones (FLOOD_ZONES): named rising-water discs main.gd
	# animates on the tide cycle (height + opacity = telegraph),
	# tide-gauge poles at the zone edges, aqua studs on every safe
	# pew, pearl stepping-stones across the lagoon and the raised
	# causeway slab where the road crosses the north tide, so the
	# hazard and the dry route both read at a glance.
	for zone in FLOOD_ZONES:
		var flood_water: MeshInstance3D
		if str(zone.kind) == "circle":
			var zc: Vector3 = zone.centre
			flood_water = _cyl(root, zc + Vector3(0, 0.20, 0),
				float(zone.radius), float(zone.radius), 0.18,
				Color.WHITE, 32)
		else:
			var za: Vector3 = zone.a
			var zb: Vector3 = zone.b
			flood_water = _box(root, (za + zb) * 0.5
				+ Vector3(0, 0.20, 0),
				Vector3(za.distance_to(zb) + float(zone.radius) * 2.0,
					0.18, float(zone.radius) * 2.0), Color.WHITE)
		flood_water.name = "FloodWater_" + str(zone.id)
		flood_water.mesh.material = _alpha(Color(0.12, 0.62, 0.70, 0.25))
		flood_water.cast_shadow = \
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for gauge in [Vector3(-15, 0, -8), Vector3(22, 0, -4),
			Vector3(-20, 0, -33), Vector3(12, 0, -33)]:
		_cyl(root, gauge + Vector3(0, 1.5, 0), 0.09, 0.12, 3.0,
			Color(0.36, 0.29, 0.20), 7)
		for band in 3:
			var band_mesh := _cyl(root, gauge
				+ Vector3(0, 0.7 + float(band) * 0.8, 0),
				0.16, 0.16, 0.22, Color.WHITE, 8)
			band_mesh.mesh.material = _emissive(aqua, 1.6)
		colliders.append({"pos": centre + gauge, "radius": 0.35})
	for safe in FLOOD_SAFE_PATHS:
		if str(safe.id).begins_with("pew_"):
			for endp in [safe.a, safe.b]:
				var stud2 := _sphere(root, endp + Vector3(0, 0.95, 0),
					0.15, Color.WHITE)
				stud2.mesh.material = _emissive(aqua, 1.8)
				stud2.cast_shadow = \
					GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif str(safe.id).begins_with("lagoon_stone"):
			var sp4: Vector3 = safe.pos
			_cyl(root, sp4 + Vector3(0, 0.25, 0),
				float(safe.radius) * 0.85, float(safe.radius) * 0.95,
				0.5, Color(0.72, 0.76, 0.70), 14)
			var pearl2 := _sphere(root, sp4 + Vector3(0, 0.68, 0),
				0.18, Color.WHITE)
			pearl2.mesh.material = _emissive(aqua, 2.0)
	_label(root, "SAFE PEWS — HIGH GROUND", Vector3(-26, 4.8, 4.5),
		Color(0.70, 0.98, 0.95), 0.010)
	_label(root, "THE EAST LAGOON", Vector3(30, 7.2, -4),
		Color(0.70, 0.98, 0.95), 0.012)
	_label(root, "PEARL STONES — SAFE", Vector3(30, 3.6, -4),
		Color(0.70, 0.98, 0.95), 0.010)
	var causeway_slab := _box(root, Vector3(0, 0.16, -33),
		Vector3(6.4, 0.22, 6.4), Color(0.66, 0.70, 0.64))
	causeway_slab.cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for cx2 in [-2.9, 2.9]:
		for cz2 in [-35.9, -30.1]:
			var cstud := _sphere(root, Vector3(cx2, 0.42, cz2),
				0.17, Color.WHITE)
			cstud.mesh.material = _emissive(aqua, 1.9)
	_label(root, "CAUSEWAY — SAFE IN FLOOD", Vector3(0, 4.6, -33),
		Color(0.70, 0.98, 0.95), 0.010)
	_label(root, "THE NORTH TIDE", Vector3(-14, 5.4, -33),
		Color(0.70, 0.98, 0.95), 0.011)
	# Tidekeeper's Rest (E settlement): tents, fire, dock planks
	# north toward the lagoon, crates, banners, tide-gauge board.
	# Maren stands at (32, 26).
	_tent(root, Vector3(37, 0, 30), -0.7, Color(0.24, 0.55, 0.58))
	_tent(root, Vector3(27, 0, 31), 0.6, Color(0.62, 0.72, 0.66))
	_tent(root, Vector3(38, 0, 21), 2.2, Color(0.78, 0.68, 0.48))
	_campfire(root, Vector3(32, 0, 26))
	_label(root, "TIDEKEEPER'S REST", Vector3(32, 6.4, 26),
		Color(0.75, 0.98, 0.95), 0.015)
	for i in 7:
		_box(root, Vector3(30.0 + rng.randf_range(-0.15, 0.15), 0.38,
			19.0 - float(i) * 1.55), Vector3(2.6, 0.14, 1.35),
			Color(0.42, 0.33, 0.22), rng.randf_range(-0.04, 0.04))
	for i in 4:
		var kp2 := Vector3(32, 0.4, 26) + Vector3(
			rng.randf_range(-4.5, 4.5), 0, rng.randf_range(-4.5, 4.5))
		_box(root, kp2, Vector3(0.85, 0.8, 0.85),
			Color(0.50, 0.42, 0.30), rng.randf() * TAU)
		colliders.append({"pos": centre + kp2, "radius": 0.6})
	_cyl(root, Vector3(28.6, 0.55, 23.5), 0.42, 0.48, 1.1,
		Color(0.45, 0.36, 0.26), 10)
	for pole2 in [Vector3(28.5, 0, 22.5), Vector3(35.5, 0, 29.5)]:
		_cyl(root, pole2 + Vector3(0, 2.6, 0), 0.07, 0.09, 5.2,
			Color(0.36, 0.29, 0.20), 6)
		var banner2 := _box(root, pole2 + Vector3(1.15, 4.35, 0),
			Vector3(2.3, 1.15, 0.07), Color(0.16, 0.50, 0.55))
		banner2.rotation.z = 0.06
		var stripe2 := _box(root, pole2 + Vector3(1.15, 3.95, 0.02),
			Vector3(2.3, 0.28, 0.07), gold)
		stripe2.rotation.z = 0.06
		colliders.append({"pos": centre + pole2, "radius": 0.4})
	# Tide-gauge board: frame, pale board, aqua level marks.
	var gauge_board := Vector3(34.5, 0, 23.0)
	for sx2 in [-0.9, 0.9]:
		_cyl(root, gauge_board + Vector3(sx2, 1.4, 0), 0.08, 0.10,
			2.8, Color(0.36, 0.29, 0.20), 6)
	_box(root, gauge_board + Vector3(0, 2.2, 0),
		Vector3(2.2, 1.7, 0.12), Color(0.72, 0.76, 0.70))
	for mark in 4:
		var mark_mesh := _box(root, gauge_board
			+ Vector3(-0.55 + float(mark) * 0.18,
				1.65 + float(mark) * 0.36, 0.09),
			Vector3(0.85, 0.13, 0.05), Color.WHITE)
		mark_mesh.mesh.material = _emissive(aqua, 1.5)
	colliders.append({"pos": centre + gauge_board, "radius": 0.7})
	# The Drowned Stalls (SE): tilted market canopies, counters,
	# crates and pearl strings over flooded ground.
	var stalls := Vector3(38, 0, 36)
	for stall_pos in [Vector3(33, 0, 32), Vector3(43, 0, 32),
			Vector3(33, 0, 41), Vector3(43, 0, 41)]:
		for px in [-1.7, 1.7]:
			for pz in [-1.3, 1.3]:
				_cyl(root, stall_pos + Vector3(px, 1.25, pz),
					0.07, 0.09, 2.5, Color(0.36, 0.29, 0.20), 6)
		var canopy := _box(root, stall_pos + Vector3(0, 2.75, 0),
			Vector3(4.2, 0.14, 3.4),
			Color(0.16, 0.50, 0.55) if int(stall_pos.x) < 38
				else Color(0.62, 0.52, 0.30),
			rng.randf_range(-0.08, 0.08))
		canopy.rotation.z = rng.randf_range(-0.10, 0.10)
		_box(root, stall_pos + Vector3(0, 0.55, 0.9),
			Vector3(3.4, 1.1, 0.9), Color(0.46, 0.38, 0.27))
		for pearl_i in 5:
			var pstud := _sphere(root, stall_pos
				+ Vector3(-1.6 + float(pearl_i) * 0.8, 2.35, 1.55),
				0.11, Color.WHITE)
			pstud.mesh.material = _emissive(aqua, 1.7)
			pstud.cast_shadow = \
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		colliders.append({"pos": centre + stall_pos, "radius": 1.6})
	_label(root, "THE DROWNED STALLS", stalls + Vector3(0, 6.2, 0),
		Color(0.85, 0.98, 0.95), 0.012)
	# Boss arena at the gate: broken arch ring, hanging bells,
	# aqua braziers.
	for i in 12:
		var a := TAU * float(i) / 12.0
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.30:
			continue  # south entrance gap
		var p := Vector3(0, 0, -42) + Vector3(cos(a), 0, sin(a)) * 10.5
		_cyl(root, p + Vector3(0, 1.9, 0), 0.52, 0.68, 3.8,
			stone_dark, 9)
		if i % 2 == 0:
			_sphere(root, p + Vector3(0, 4.25, 0), 0.42, gold,
				Vector3(1.0, 1.25, 1.0))
		else:
			var tip := _sphere(root, p + Vector3(0, 4.15, 0), 0.30,
				Color.WHITE)
			tip.mesh.material = _emissive(aqua, 2.0)
		colliders.append({"pos": centre + p, "radius": 0.85})
	for sx in [-6.5, 6.5]:
		_cyl(root, Vector3(sx, 0.7, -36), 0.55, 0.8, 1.4, stone_dark, 9)
		var flame := _sphere(root, Vector3(sx, 1.9, -36), 0.5, Color.WHITE,
			Vector3(0.85, 1.4, 0.85))
		flame.mesh.material = _emissive(Color(0.35, 0.95, 0.90), 2.8)
	_label(root, "VESPERA'S ARENA", Vector3(0, 8.2, -42),
		Color(0.70, 0.98, 0.95), 0.014)
	_signpost(root, Vector3(4.5, 0, 30),
		["← Cantor's Landing", "Tidekeeper's Rest →",
			"Gate · Vespera ↑"])


## Self-check used by tests: quests/bosses/fauna/NPC anchors consistent.
## Floor 8 dressing (PREVIEW): the Starfall Observatory — a
## night/crystal dome. Lensfall Camp (W, sole settlement, Iona),
## the Meteor Crater (W), Crystal Orrery (NW, Cael), Telescope
## Terrace (NE), Crystal Garden (SE), crystal pines, satellite
## crystal islets beyond the rail, boss arena at the gate.
static func _build_starfall_observatory(root: Node3D,
		centre: Vector3, colliders: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8107
	var stone := Color(0.42, 0.40, 0.58)
	var stone_dark := Color(0.26, 0.24, 0.42)
	var violet := Color(0.45, 0.32, 0.85)
	var cyan := Color(0.35, 0.85, 1.0)
	var disc := _cyl(root, Vector3(0, 0.0, 0), ZONE_RADIUS + 3.0,
		ZONE_RADIUS + 4.0, 0.10, Color(0.22, 0.20, 0.42), 48)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var under := _cyl(root, Vector3(0, -6.4, 0), ZONE_RADIUS + 2.0,
		3.0, 12.6, Color(0.16, 0.14, 0.30), 36)
	under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Pale lavender gate-road slabs + camp path.
	for i in 15:
		var slab := _box(root, Vector3(rng.randf_range(-0.4, 0.4), 0.07,
			34.0 - float(i) * 6.0), Vector3(5.2, 0.08, 5.4),
			stone if i % 2 == 0 else stone_dark,
			rng.randf_range(-0.04, 0.04))
		slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(root, Vector3(-12, 0.06, 20), Vector3(24, 0.05, 3.2),
		Color(0.34, 0.32, 0.50), 0.05).cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_label(root, "STARFALL OBSERVATORY (PREVIEW)",
		Vector3(0, 14.5, -56), Color(0.80, 0.68, 1.0), 0.015)
	# Satellite crystal islets beyond the rail.
	for spec in [[-78.0, 6.0, -30.0, 9.0], [76.0, 9.0, -38.0, 11.0],
			[-84.0, 11.0, 22.0, 8.0], [82.0, 5.0, 28.0, 9.5],
			[-40.0, 14.0, -78.0, 10.0], [44.0, 12.0, -80.0, 8.5],
			[0.0, 16.0, -92.0, 12.0]]:
		var ip := Vector3(spec[0], spec[1], spec[2])
		var ir: float = spec[3]
		_cyl(root, ip, ir, ir * 0.92, 0.8, Color(0.15, 0.14, 0.30), 20)
		var cone := _cyl(root, ip + Vector3(0, -ir * 0.62, 0),
			ir * 0.92, 0.6, ir * 1.25, Color(0.20, 0.18, 0.36), 16)
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var spire := _cyl(root, ip + Vector3(0, 3.4, 0), 0.08, 1.3,
			6.4, violet if int(spec[0]) % 2 == 0 else cyan, 6)
		spire.rotation.z = rng.randf_range(-0.16, 0.16)
		var itip := _sphere(root, ip + Vector3(0, 6.9, 0), 0.42,
			Color.WHITE)
		itip.mesh.material = _emissive(Color(0.80, 0.68, 1.0), 2.2)
		itip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Meteor Crater west: dark bowl, starlight pool, crystal shards.
	_cyl(root, Vector3(-26, 0.06, -8), 11.2, 11.8, 0.12,
		Color(0.20, 0.18, 0.36), 32).cast_shadow = \
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pool := _cyl(root, Vector3(-26, 0.14, -8), 8.2, 8.6, 0.14,
		Color.WHITE, 32)
	pool.mesh.material = _emissive(Color(0.38, 0.30, 0.95), 1.1)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 12:
		var a := TAU * float(i) / 12.0
		var cp := Vector3(-26, 0, -8) + Vector3(cos(a), 0, sin(a)) * 10.4
		var h := rng.randf_range(1.6, 3.6)
		var shard := _cyl(root, cp + Vector3(0, h * 0.5, 0), 0.06,
			rng.randf_range(0.5, 0.9), h,
			violet if i % 2 == 0 else cyan, 6)
		shard.rotation.z = cos(a) * 0.35
		shard.rotation.x = -sin(a) * 0.35
		colliders.append({"pos": centre + cp, "radius": 0.9})
	var heart := _cyl(root, Vector3(-26, 2.6, -8), 0.10, 1.5, 5.2,
		violet, 6)
	heart.rotation.z = 0.14
	var htip := _sphere(root, Vector3(-26.7, 5.5, -8), 0.5, Color.WHITE)
	htip.mesh.material = _emissive(Color(0.85, 0.72, 1.0), 2.6)
	colliders.append({"pos": centre + Vector3(-26, 0, -8),
		"radius": 1.6})
	_label(root, "THE METEOR CRATER", Vector3(-26, 7.6, -8),
		Color(0.82, 0.70, 1.0), 0.012)
	# Crystal Orrery NW: pillar, hovering orb ring, tilted ring
	# segments, crystal spires. Cael stands at (-34, -24).
	var orr := Vector3(-38, 0, -32)
	_cyl(root, orr + Vector3(0, 2.6, 0), 0.7, 1.2, 5.2, stone_dark, 10)
	var sun := _sphere(root, orr + Vector3(0, 6.4, 0), 1.15, Color.WHITE)
	sun.mesh.material = _emissive(Color(1.0, 0.85, 0.45), 2.4)
	colliders.append({"pos": centre + orr, "radius": 1.4})
	for i in 8:
		var a2 := TAU * float(i) / 8.0
		var op := orr + Vector3(cos(a2) * 6.5,
			6.4 + sin(a2 * 2.0) * 1.1, sin(a2) * 6.5)
		var orb := _sphere(root, op, rng.randf_range(0.4, 0.75),
			Color.WHITE)
		orb.mesh.material = _emissive(
			violet if i % 2 == 0 else cyan, 2.0)
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var seg := _box(root, orr + Vector3(cos(a2 + 0.39) * 6.5,
			6.4 + sin((a2 + 0.39) * 2.0) * 1.1,
			sin(a2 + 0.39) * 6.5), Vector3(4.6, 0.14, 0.5),
			stone, -a2)
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for sp in [Vector3(-48, 0, -38), Vector3(-29, 0, -39),
			Vector3(-47, 0, -22), Vector3(-28, 0, -27)]:
		var h2 := rng.randf_range(4.5, 8.0)
		var spire2 := _cyl(root, sp + Vector3(0, h2 * 0.5, 0), 0.08,
			rng.randf_range(0.9, 1.4), h2,
			cyan if int(sp.x) % 2 == 0 else violet, 6)
		spire2.rotation.z = rng.randf_range(-0.18, 0.18)
		colliders.append({"pos": centre + sp, "radius": 1.3})
	_label(root, "CRYSTAL ORRERY", orr + Vector3(0, 10.6, 0),
		Color(0.82, 0.70, 1.0), 0.013)
	# Telescope Terrace NE: deck, dome, great telescope to the sky.
	var ter := Vector3(40, 0, -28)
	for sx in [-3.2, 3.2]:
		for sz in [-3.2, 3.2]:
			_cyl(root, ter + Vector3(sx, 1.6, sz), 0.22, 0.30, 3.2,
				stone_dark, 7)
	_box(root, ter + Vector3(0, 3.35, 0), Vector3(8.4, 0.35, 8.4),
		stone, 0.08)
	_cyl(root, ter + Vector3(1.8, 4.4, 1.6), 1.7, 1.9, 1.8,
		Color(0.55, 0.52, 0.68), 14)
	var dome := _sphere(root, ter + Vector3(1.8, 5.3, 1.6), 1.9,
		Color(0.38, 0.34, 0.58), Vector3(1, 0.72, 1))
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var scope := _cyl(root, ter + Vector3(-1.6, 5.6, -1.8), 0.42, 0.62,
		5.2, Color(0.72, 0.58, 0.30), 10)
	scope.rotation = Vector3(0.85, 0, 0.30)
	var lens := _sphere(root, ter + Vector3(-2.4, 7.9, -3.6), 0.5,
		Color.WHITE)
	lens.mesh.material = _emissive(cyan, 2.0)
	colliders.append({"pos": centre + ter, "radius": 4.4})
	_label(root, "TELESCOPE TERRACE", ter + Vector3(0, 9.4, 0),
		Color(0.82, 0.70, 1.0), 0.012)
	# Crystal Garden SE: glowing shard cluster.
	var gar := Vector3(38, 0, 36)
	for i in 14:
		var gp := gar + Vector3(rng.randf_range(-6.0, 6.0), 0,
			rng.randf_range(-6.0, 6.0))
		var h3 := rng.randf_range(1.2, 4.2)
		var gshard := _cyl(root, gp + Vector3(0, h3 * 0.5, 0), 0.05,
			rng.randf_range(0.4, 0.8), h3,
			violet if i % 3 != 0 else cyan, 6)
		gshard.rotation.z = rng.randf_range(-0.3, 0.3)
		if h3 > 3.0:
			colliders.append({"pos": centre + gp, "radius": 0.8})
	_label(root, "CRYSTAL GARDEN", gar + Vector3(0, 6.2, 0),
		Color(0.82, 0.70, 1.0), 0.012)
	# Crystal pines: dark trunks, stacked violet/teal cones.
	var trees := [Vector2(-14, 38), Vector2(16, 36), Vector2(-52, -6),
		Vector2(52, -16), Vector2(-10, -36), Vector2(12, -38),
		Vector2(-8, 12), Vector2(10, -16), Vector2(34, 42),
		Vector2(-36, 42), Vector2(48, 14), Vector2(-48, 28)]
	for p in trees:
		var sc := rng.randf_range(0.9, 1.35)
		_cyl(root, Vector3(p.x, 1.6 * sc, p.y), 0.18 * sc, 0.36 * sc,
			3.2 * sc, Color(0.16, 0.12, 0.24), 7)
		var crown_col := violet if int(p.x) % 3 == 0 else \
			Color(0.20, 0.45, 0.62)
		_cyl(root, Vector3(p.x, 4.2 * sc, p.y), 0.10, 1.9 * sc,
			3.4 * sc, crown_col, 8)
		_cyl(root, Vector3(p.x, 6.0 * sc, p.y), 0.06, 1.25 * sc,
			2.6 * sc, crown_col.lightened(0.18), 8)
		var ttip := _sphere(root, Vector3(p.x, 7.5 * sc, p.y), 0.26,
			Color.WHITE)
		ttip.mesh.material = _emissive(Color(0.85, 0.72, 1.0), 1.9)
		colliders.append({"pos": centre + Vector3(p.x, 0, p.y),
			"radius": 0.6})
	# Ground crystals + stargrass (multimesh) + drifting motes.
	var cry_tf: Array[Transform3D] = []
	for i in 260:
		var a3 := rng.randf() * TAU
		var r3 := sqrt(rng.randf()) * 58.0
		var p3 := Vector3(cos(a3) * r3, 0, sin(a3) * r3)
		if absf(p3.x) < 4.2 or p3.distance_to(Vector3(-26, 0, -8)) < 12.0:
			continue
		var sc3 := rng.randf_range(0.5, 1.5)
		cry_tf.append(Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU)
			.scaled(Vector3(sc3, sc3, sc3)),
			p3 + Vector3(0, 0.45 * sc3, 0)))
	var cry_mesh := CylinderMesh.new()
	cry_mesh.top_radius = 0.03
	cry_mesh.bottom_radius = 0.22
	cry_mesh.height = 0.9
	cry_mesh.radial_segments = 6
	cry_mesh.material = _emissive(Color(0.55, 0.42, 1.0), 1.2)
	_multimesh(root, cry_mesh, cry_tf)
	var tuft_tf: Array[Transform3D] = []
	for i in 380:
		var a4 := rng.randf() * TAU
		var r4 := sqrt(rng.randf()) * 58.0
		var p4 := Vector3(cos(a4) * r4, 0, sin(a4) * r4)
		if absf(p4.x) < 4.2 or p4.distance_to(Vector3(-26, 0, -8)) < 11.5:
			continue
		var sc4 := rng.randf_range(0.55, 1.05)
		tuft_tf.append(Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc4, sc4, sc4)),
			p4 + Vector3(0, 0.42 * sc4, 0)))
	var tuft_mesh := CylinderMesh.new()
	tuft_mesh.top_radius = 0.16
	tuft_mesh.bottom_radius = 0.05
	tuft_mesh.height = 0.62
	tuft_mesh.radial_segments = 6
	tuft_mesh.material = _mat(Color(0.28, 0.30, 0.58))
	_multimesh(root, tuft_mesh, tuft_tf)
	for i in 36:
		var a5 := rng.randf() * TAU
		var mote := _sphere(root, Vector3(cos(a5), 0, sin(a5))
			* rng.randf_range(8.0, 52.0)
			+ Vector3(0, rng.randf_range(1.6, 7.0), 0), 0.13, Color.WHITE)
		mote.mesh.material = _emissive(Color(0.85, 0.78, 1.0), 2.2)
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Shooting-star streaks frozen overhead.
	for i in 7:
		var streak := _box(root, Vector3(rng.randf_range(-55.0, 55.0),
			rng.randf_range(16.0, 26.0), rng.randf_range(-60.0, 30.0)),
			Vector3(9.0, 0.12, 0.35), Color.WHITE,
			rng.randf_range(-0.5, 0.5))
		streak.rotation.z = -0.42
		streak.mesh.material = _alpha(Color(0.85, 0.80, 1.0, 0.55))
		streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Lensfall Camp (W, sole settlement): observatory dome with
	# telescope, tents, fire, crates, violet banners. Iona (-22, 20).
	var obs := Vector3(-34, 0, 28)
	_cyl(root, obs + Vector3(0, 2.4, 0), 3.1, 3.6, 4.8,
		Color(0.48, 0.45, 0.60), 14)
	var odome := _sphere(root, obs + Vector3(0, 4.8, 0), 3.3,
		Color(0.30, 0.26, 0.52), Vector3(1, 0.78, 1))
	odome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(root, obs + Vector3(0, 6.2, 2.2), Vector3(1.1, 2.6, 1.6),
		Color(0.10, 0.09, 0.20))
	var oscope := _cyl(root, obs + Vector3(0, 7.0, 3.4), 0.34, 0.5,
		4.4, Color(0.72, 0.58, 0.30), 10)
	oscope.rotation = Vector3(0.95, 0, 0)
	_box(root, obs + Vector3(0, 1.5, 3.55), Vector3(1.3, 2.6, 0.25),
		Color(0.24, 0.18, 0.36))
	colliders.append({"pos": centre + obs, "radius": 3.9})
	_tent(root, Vector3(-28, 0, 24), 0.8, Color(0.34, 0.28, 0.58))
	_tent(root, Vector3(-17, 0, 25), -0.5, Color(0.42, 0.34, 0.62))
	_tent(root, Vector3(-29, 0, 14), 1.9, Color(0.28, 0.36, 0.56))
	_campfire(root, Vector3(-23, 0, 19))
	_label(root, "LENSFALL CAMP", Vector3(-23, 6.4, 19),
		Color(0.85, 0.74, 1.0), 0.015)
	for i in 4:
		var cp2 := Vector3(-23, 0.4, 19) + Vector3(
			rng.randf_range(-4.5, 4.5), 0, rng.randf_range(-4.5, 4.5))
		_box(root, cp2, Vector3(0.85, 0.8, 0.85),
			Color(0.36, 0.30, 0.46), rng.randf() * TAU)
		colliders.append({"pos": centre + cp2, "radius": 0.6})
	for pole in [Vector3(-26.8, 0, 21.8), Vector3(-18.5, 0, 15.5)]:
		_cyl(root, pole + Vector3(0, 2.6, 0), 0.07, 0.09, 5.2,
			Color(0.24, 0.20, 0.36), 6)
		var banner := _box(root, pole + Vector3(1.35, 4.5, 0),
			Vector3(2.7, 0.85, 0.07), violet)
		banner.rotation.z = 0.06
		var star := _sphere(root, pole + Vector3(1.35, 4.5, 0.12),
			0.30, Color.WHITE, Vector3(1, 1, 0.3))
		star.mesh.material = _emissive(Color(1.0, 0.90, 0.55), 1.8)
	# Boss arena at the gate: crystal post ring, violet braziers.
	for i in 12:
		var a6 := TAU * float(i) / 12.0
		if absf(wrapf(a6 - PI * 0.5, -PI, PI)) < 0.30:
			continue  # south entrance gap
		var p6 := Vector3(0, 0, -42) + Vector3(cos(a6), 0, sin(a6)) * 10.5
		var post := _cyl(root, p6 + Vector3(0, 1.7, 0), 0.10, 0.62,
			3.4, violet if i % 2 == 0 else cyan, 6)
		post.rotation.z = cos(a6) * 0.22
		post.rotation.x = -sin(a6) * 0.22
		var tip6 := _sphere(root, p6 + Vector3(0, 3.65, 0), 0.30,
			Color.WHITE)
		tip6.mesh.material = _emissive(Color(0.85, 0.72, 1.0), 2.2)
		colliders.append({"pos": centre + p6, "radius": 0.85})
	for sx in [-6.5, 6.5]:
		_cyl(root, Vector3(sx, 0.7, -36), 0.55, 0.8, 1.4, stone_dark, 9)
		var flame := _sphere(root, Vector3(sx, 1.9, -36), 0.5,
			Color.WHITE, Vector3(0.85, 1.4, 0.85))
		flame.mesh.material = _emissive(Color(0.65, 0.48, 1.0), 2.8)
	_label(root, "NYXARA'S ARENA (PREVIEW)", Vector3(0, 7.8, -42),
		Color(0.85, 0.74, 1.0), 0.014)
	_signpost(root, Vector3(4.5, 0, 30),
		["← Lensfall Camp", "Crystal Garden →",
			"Gate · Nyxara (Preview) ↑"])


static func validate(known_quest_ids: Array = []) -> Array[String]:
	var errors: Array[String] = []
	var ids: Dictionary = {}
	for qid in known_quest_ids:
		ids[qid] = true
	for def in QUESTS:
		if ids.has(def.id):
			errors.append("duplicate quest id: %s" % def.id)
		ids[def.id] = true
	for def in QUESTS:
		var prereq: String = def.get("prereq", "")
		if prereq != "" and not ids.has(prereq):
			errors.append("quest %s prereq %s unknown" % [def.id, prereq])
		if def.objectives.is_empty():
			errors.append("quest %s has no objectives" % def.id)
		# Giver body must stand at giver_pos.
		var giver_ok := false
		for npc in NPCS:
			if npc.name == def.giver and npc.pos == def.giver_pos:
				giver_ok = true
		if not giver_ok:
			errors.append("quest %s giver %s has no body at giver_pos"
				% [def.id, def.giver])
		for obj in def.objectives:
			var local: Vector3 = obj.pos - centre_for_floor(int(def.floor))
			if Vector2(local.x, local.z).length() > ZONE_RADIUS + 4.0:
				errors.append("quest %s objective outside zone" % def.id)
	# Live floors 2-7: full 6-quest chains; Floor 8 preview: 3.
	var min_quests := {2: 6, 3: 6, 4: 6, 5: 6, 6: 6, 7: 6, 8: 3}
	for floor_num in [2, 3, 4, 5, 6, 7, 8]:
		if quest_ids_for_floor(floor_num).size() < int(min_quests[floor_num]):
			errors.append("floor %d quest chain too short (%d)"
				% [floor_num, quest_ids_for_floor(floor_num).size()])
		var boss := boss_def(floor_num)
		if boss.is_empty() or float(boss.hp) < 800.0:
			errors.append("floor %d boss missing/weak" % floor_num)
		var plan := fauna_plan(floor_num, centre_for_floor(floor_num))
		if plan.size() < 12:
			errors.append("floor %d fauna too thin (%d)"
				% [floor_num, plan.size()])
		for spec in plan:
			var local: Vector3 = spec.pos - centre_for_floor(floor_num)
			if Vector2(local.x, local.z).length() > ZONE_RADIUS:
				errors.append("floor %d fauna %s outside zone"
					% [floor_num, spec.data.id])
			if absf(local.x) < 5.0:
				errors.append("floor %d fauna %s on gate road"
					% [floor_num, spec.data.id])
	# Every kill target must have a spawner: fauna, Sahra, skeletons, bosses.
	var killable := {"skeleton": true, "sahra_dust_crowned": true}
	for boss in MINI_BOSSES:
		killable[boss.id] = true
		var ab: Dictionary = boss.get("ability", {})
		if float(ab.get("telegraph_sec", 0.0)) < 0.8 \
				or float(ab.get("radius_m", 0.0)) < 7.5:
			errors.append("mini-boss %s telegraph profile too small"
				% boss.id)
		if not ContentPack.has_loot_table(str(boss.id)):
			errors.append("mini-boss %s has no loot table" % boss.id)
		if not ids.has(boss.quest_id):
			errors.append("mini-boss %s quest_id %s unknown"
				% [boss.id, boss.quest_id])
	for floor_num in [2, 3, 4, 5, 6, 7, 8]:
		if not ContentPack.has_loot_table(str(boss_def(floor_num).id)):
			errors.append("floor %d boss has no loot table" % floor_num)
		killable[boss_def(floor_num).id] = true
		for sid in fauna_targets(floor_num):
			killable[sid] = true
	for def in QUESTS:
		for obj in def.objectives:
			if obj.type == "kill" and not killable.has(obj.target):
				errors.append("quest %s kill target %s has no spawner"
					% [def.id, obj.target])
	# Fauna fit: a floor's whole chain must be completable in one visit
	# (fauna restocks only on entry) — summed kill counts per target may
	# not exceed that target's per-entry spawn count. Bosses/mini-bosses
	# spawn once; skeletons use main's per-entry budget.
	for floor_num in [2, 3, 4, 5, 6, 7, 8]:
		var budget: Dictionary = fauna_targets(floor_num)
		budget["skeleton"] = SKELETON_SPAWNS_PER_ENTRY
		budget[str(boss_def(floor_num).id)] = 1
		for boss in MINI_BOSSES:
			if int(boss.floor) == floor_num:
				budget[str(boss.id)] = 1
		if floor_num == 2:
			budget["sahra_dust_crowned"] = 1
		var totals: Dictionary = {}
		for def in QUESTS:
			if int(def.floor) != floor_num:
				continue
			for obj in def.objectives:
				if obj.type == "kill":
					totals[obj.target] = int(totals.get(obj.target, 0)) \
						+ int(obj.count)
		for target in totals:
			if int(totals[target]) > int(budget.get(target, 0)):
				errors.append("floor %d chain kills %d x %s, only %d spawn"
					% [floor_num, int(totals[target]), target,
						int(budget.get(target, 0))])
	# Lava hazard fairness: telegraph constants sane, safe discs
	# really sit on lava (a path to nowhere helps nobody) and chain
	# into a walkable causeway, and no spawn/camp/NPC/objective/
	# fauna/gate-road/arena position starts inside the burn.
	if LAVA_WARN_SEC < 0.5 or LAVA_TICK_DAMAGE <= 0.0 \
			or LAVA_TICK_CAP < LAVA_TICK_DAMAGE:
		errors.append("lava telegraph/damage constants unfair")
	for safe in LAVA_SAFE_PATHS:
		var sp: Vector3 = safe.pos
		var on_lava := false
		for hazard in LAVA_HAZARDS:
			if str(hazard.kind) == "circle":
				var c: Vector3 = hazard.centre
				if Vector2(sp.x, sp.z).distance_to(Vector2(c.x, c.z)) \
						< float(hazard.radius) + float(safe.radius):
					on_lava = true
			else:
				var a3: Vector3 = hazard.a
				var b3: Vector3 = hazard.b
				if float(_seg_dist_2d(Vector2(sp.x, sp.z),
						Vector2(a3.x, a3.z),
						Vector2(b3.x, b3.z)).dist) \
						< float(hazard.radius) + float(safe.radius):
					on_lava = true
		if not on_lava:
			errors.append("lava safe path %s not on any hazard" % safe.id)
		if bool(lava_state_at(FLOOR5_CENTRE + sp).in_lava):
			errors.append("lava safe path %s still burns" % safe.id)
	# Mirror causeway: consecutive stones overlap/touch (gap <= sum
	# of radii + a 0.6 m hop), east shore to west shore.
	var stones: Array = []
	for safe in LAVA_SAFE_PATHS:
		if str(safe.id).begins_with("mirror_stone"):
			stones.append(safe)
	for i in stones.size() - 1:
		var pa: Vector3 = stones[i].pos
		var pb: Vector3 = stones[i + 1].pos
		if pa.distance_to(pb) > float(stones[i].radius) \
				+ float(stones[i + 1].radius) + 0.6:
			errors.append("mirror causeway gap between stones %d/%d"
				% [i, i + 1])
	var must_be_safe: Array = [Vector3(0, 0, 34), Vector3(10, 0, 38),
		Vector3(0, 0, -42), Vector3(0, 0, -50), Vector3(-22, 0, 20),
		Vector3(32, 0, 26)]
	for z in range(-50, 36, 5):  # the whole gate road
		must_be_safe.append(Vector3(0, 0, float(z)))
	for local in must_be_safe:
		if bool(lava_state_at(FLOOR5_CENTRE + local).in_lava):
			errors.append("floor5 safe spot %s inside lava" % str(local))
	for npc in NPCS:
		if int(npc.floor) == 5 and bool(lava_state_at(npc.pos).in_lava):
			errors.append("floor5 npc %s stands in lava" % npc.id)
	for def in QUESTS:
		if int(def.floor) != 5:
			continue
		for obj in def.objectives:
			if bool(lava_state_at(obj.pos).in_lava):
				errors.append("quest %s objective inside lava" % def.id)
	for spec in fauna_plan(5, FLOOR5_CENTRE):
		if bool(lava_state_at(spec.pos).in_lava):
			errors.append("floor5 fauna %s spawns in lava" % spec.data.id)
	# Wind hazard fairness: telegraph constants sane (warn window
	# real, calm window crossable, push beatable by sprint/brace),
	# shelters really sit in their lane and negate it at gust peak,
	# lanes never blow toward the world edge, and no spawn/camp/
	# NPC/objective/fauna/arena/gate position starts in a lane.
	if WIND_WARN_SEC < 1.0 or WIND_CALM_SEC < 3.0 \
			or WIND_PUSH_SPEED <= 5.2 or WIND_PUSH_SPEED >= 9.5 \
			or WIND_BRACE_MULT <= 0.0 or WIND_BRACE_MULT >= 0.5 \
			or WIND_CALM_SEC + WIND_WARN_SEC + WIND_GUST_SEC \
				> WIND_PERIOD_SEC:
		errors.append("wind telegraph/push constants unfair")
	# A warning must never push; a gust peak must.
	if float(wind_cycle(WIND_CALM_SEC + WIND_WARN_SEC * 0.5)
			.strength01) != 0.0:
		errors.append("wind warning phase pushes")
	if float(wind_cycle(WIND_CALM_SEC + WIND_WARN_SEC
			+ WIND_GUST_SEC * 0.5).strength01) < 0.99:
		errors.append("wind gust peak too weak")
	for shelter in WIND_SHELTERS:
		var sp2: Vector3 = shelter.pos
		var in_its_lane := false
		for lane in WIND_LANES:
			if str(lane.id) != str(shelter.lane):
				continue
			var la: Vector3 = lane.a
			var lb: Vector3 = lane.b
			if float(_seg_dist_2d(Vector2(sp2.x, sp2.z),
					Vector2(la.x, la.z),
					Vector2(lb.x, lb.z)).dist) < float(lane.radius):
				in_its_lane = true
			# Push must head back toward the zone centre half, never
			# out over the edge: dir . (lane midpoint) <= 0.
			var mid := (la + lb) * 0.5
			if (lane.dir as Vector3).dot(
					Vector3(mid.x, 0, mid.z).normalized()) > 0.01:
				errors.append("wind lane %s blows toward the edge"
					% lane.id)
		if not in_its_lane:
			errors.append("wind shelter %s not in its lane"
				% shelter.id)
		# Sheltered at gust peak for its lane: zero push.
		var lane_offset := 0.0
		for lane2 in WIND_LANES:
			if str(lane2.id) == str(shelter.lane):
				lane_offset = float(lane2.offset)
		var peak_t := WIND_CALM_SEC + WIND_WARN_SEC \
			+ WIND_GUST_SEC * 0.5 - lane_offset
		var sheltered := wind_state_at(FLOOR6_CENTRE + sp2, peak_t)
		if not bool(sheltered.sheltered) \
				or float(sheltered.push_speed) != 0.0:
			errors.append("wind shelter %s does not negate gust"
				% shelter.id)
	var wind_safe: Array = [Vector3(0, 0, 34), Vector3(10, 0, 38),
		Vector3(0, 0, -42), Vector3(0, 0, -50), Vector3(-23, 0, 19),
		Vector3(32, 0, 26), Vector3(-26, 0, -8), Vector3(40, 0, -28)]
	for local2 in wind_safe:
		if bool(wind_state_at(FLOOR6_CENTRE + local2, 0.0).in_lane):
			errors.append("floor6 safe spot %s inside gust lane"
				% str(local2))
	for npc2 in NPCS:
		if int(npc2.floor) == 6 \
				and bool(wind_state_at(npc2.pos, 0.0).in_lane):
			errors.append("floor6 npc %s stands in gust lane" % npc2.id)
	for def2 in QUESTS:
		if int(def2.floor) != 6:
			continue
		for obj2 in def2.objectives:
			if bool(wind_state_at(obj2.pos, 0.0).in_lane):
				errors.append("quest %s objective inside gust lane"
					% def2.id)
	for spec2 in fauna_plan(6, FLOOR6_CENTRE):
		if bool(wind_state_at(spec2.pos, 0.0).in_lane):
			errors.append("floor6 fauna %s spawns in gust lane"
				% spec2.data.id)
	# Flood hazard fairness: telegraph constants sane (warn window
	# real, calm window crossable, current beatable by running),
	# warning never floods, zones staggered so only one floods at
	# a time, safe paths really sit on flood water and negate it,
	# lagoon stones chain into a walkable crossing, and no spawn/
	# camp/NPC/objective/arena/gate-road position starts flooding.
	# Fauna is exempt by design: shallows species swim.
	if FLOOD_WARN_SEC < 1.5 or FLOOD_CALM_SEC < 4.0 \
			or FLOOD_GRACE_SEC < 0.5 \
			or FLOOD_TICK_DAMAGE <= 0.0 \
			or FLOOD_TICK_CAP < FLOOD_TICK_DAMAGE \
			or FLOOD_CURRENT_SPEED <= 0.0 \
			or FLOOD_CURRENT_SPEED >= 5.2 \
			or FLOOD_CALM_SEC + FLOOD_WARN_SEC + FLOOD_SEC \
				> FLOOD_PERIOD_SEC:
		errors.append("flood telegraph/current constants unfair")
	if str(flood_cycle(FLOOD_CALM_SEC + FLOOD_WARN_SEC * 0.5)
			.phase) != "warning":
		errors.append("flood warning phase missing")
	var flood_peak := FLOOD_CALM_SEC + FLOOD_WARN_SEC + FLOOD_SEC * 0.5
	if str(flood_cycle(flood_peak).phase) != "flood" \
			or float(flood_cycle(flood_peak).level01) < 0.99:
		errors.append("flood peak phase/level wrong")
	for zone in FLOOD_ZONES:
		var peak_t := flood_peak - float(zone.offset)
		for other in FLOOD_ZONES:
			if str(other.id) == str(zone.id):
				continue
			if str(flood_cycle(peak_t, float(other.offset)).phase) \
					== "flood":
				errors.append("flood zones %s/%s flood together"
					% [zone.id, other.id])
	var pew_count := 0
	for safe in FLOOD_SAFE_PATHS:
		if str(safe.id).begins_with("pew_"):
			pew_count += 1
		var mid: Vector3
		if str(safe.kind) == "circle":
			mid = safe.pos
		else:
			mid = ((safe.a as Vector3) + (safe.b as Vector3)) * 0.5
		var on_water := false
		for zone2 in FLOOD_ZONES:
			if float(_shape_edge(Vector2(mid.x, mid.z), zone2).edge) \
					< float(safe.radius):
				on_water = true
		if not on_water:
			errors.append("flood safe path %s not on any zone"
				% safe.id)
		for probe_t in [0.5, 4.5, 8.5]:
			var st := flood_state_at(FLOOR7_CENTRE + mid, probe_t)
			if not bool(st.on_safe_path) or bool(st.flooding):
				errors.append("flood safe path %s floods at t=%.1f"
					% [safe.id, probe_t])
	if pew_count != 8:
		errors.append("expected 8 safe pews, found %d" % pew_count)
	var lagoon_stones: Array = []
	for safe2 in FLOOD_SAFE_PATHS:
		if str(safe2.id).begins_with("lagoon_stone"):
			lagoon_stones.append(safe2)
	for i in lagoon_stones.size() - 1:
		var pa: Vector3 = lagoon_stones[i].pos
		var pb: Vector3 = lagoon_stones[i + 1].pos
		if pa.distance_to(pb) > float(lagoon_stones[i].radius) \
				+ float(lagoon_stones[i + 1].radius) + 0.6:
			errors.append("lagoon stone gap between stones %d/%d"
				% [i, i + 1])
	var flood_safe: Array = [Vector3(0, 0, 34), Vector3(10, 0, 38),
		Vector3(0, 0, -42), Vector3(0, 0, -50), Vector3(-23, 0, 19),
		Vector3(32, 0, 26), Vector3(40, 0, -28), Vector3(-40, 0, -34),
		Vector3(-34, 0, -24), Vector3(38, 0, 36)]
	for z2 in range(-50, 36, 5):  # the whole causeway gate road
		flood_safe.append(Vector3(0, 0, float(z2)))
	for local3 in flood_safe:
		var st2 := flood_state_at(FLOOR7_CENTRE + local3, 8.5)
		if bool(st2.in_zone) and not bool(st2.on_safe_path):
			errors.append("floor7 safe spot %s inside flood zone"
				% str(local3))
	for npc3 in NPCS:
		if int(npc3.floor) == 7:
			var st3 := flood_state_at(npc3.pos, 8.5)
			if bool(st3.in_zone) and not bool(st3.on_safe_path):
				errors.append("floor7 npc %s stands in flood zone"
					% npc3.id)
	for def3 in QUESTS:
		if int(def3.floor) != 7:
			continue
		for obj3 in def3.objectives:
			var st4 := flood_state_at(obj3.pos, 8.5)
			if bool(st4.in_zone) and not bool(st4.on_safe_path):
				errors.append("quest %s objective inside flood zone"
					% def3.id)
	return errors
