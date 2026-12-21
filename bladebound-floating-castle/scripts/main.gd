extends Node3D
## Bladebound: Floating Castle — Floor 1 prototype.
## Original floating-castle action RPG: clear the field, level up,
## defeat each Floor Boss to open the gate upward (Floor 2 Amber Wilds
## + Floor 3 Frostreach full zones — Lane W1 + content round).
## Controls: WASD move · Shift sprint (tap toggles, hold sprints; stamina)
##           Space jump · Left-click sword combo · E interact (doors/portal)
##           Sword skills: 1 Ember Blade · 2 Glacial Arc · 3 Storm Edge · F Dash Slash
##           Mouse look (can look up at sky) · hold Right-mouse aim · wheel zoom · R restart
##           Main menu (Lane U3): Tab or middle-mouse swipe-down — circular
##           categories, equipment body diagram, items/weight, battle results
##           (M stays the world map; Tab was the free key — see docs/MENU-EQUIPMENT.md)
##           Party/raid (Lane V2): E recruit adventurer (max 6 companions) · R Switch
##           aggro swap · Shift+R order · F2 party/raid frames · F4 form/disband raid
##           Skills [K] (Lane V1): 12 skill slots (unlock by level), combat/
##           passive/non-combat skills train by use 0-1000 while equipped,
##           mastery chains unlock Katana/Dual Blades/etc; tab to skill tree.
##           Weapons/armour (Lane W2): F6 Armoury (movesets, armour sets,
##           shields) · MMB tap/F7 throw knife/shuriken/boomerang
##           (Shift = cycle pouch) · hold Ctrl/C + click = shield bash
##           Traversal (Lane T3): W into handhold cliffs climb (stamina) · V/hold-Space
##           glider · X grapple anchors · H horse (whistle/mount) · E boat/cart/shrines
##           (attune to unlock, gold to fast-travel) · Ctrl/C dive while swimming
## World: town hub on Floor 1, chunk-streamed open world beyond it (effectively
##        infinite), enterable houses, boss -> portal -> next floor (repeatable).

const WV = preload("res://scripts/world_visuals.gd")
const ReelB = preload("res://scripts/reel_b.gd")
const ReelRocks = preload("res://scripts/reel_rocks.gd")  # reel boulders/mesas
const UniqueTreesRef = preload("res://scripts/unique_trees.gd")
const Bushes = preload("res://scripts/bushes.gd")  # layered fern bushes
const CombatFXRef = preload("res://scripts/combat_fx.gd")
const AnimeHitRef = preload("res://scripts/anime_hit.gd")  # crit/finisher 5-step
const SpellJuiceRef = preload("res://scripts/spell_juice.gd")  # juicy spell 8 beats
const AudioDirectorRef = preload("res://scripts/audio_director.gd")
const BBQuestsRef = preload("res://scripts/quests.gd")
const BBWeatherRef = preload("res://scripts/weather.gd")
const BBAchievementsRef = preload("res://scripts/achievements.gd")
const BBEconomyRef = preload("res://scripts/economy.gd")
const BBSaveSystemRef = preload("res://scripts/save_system.gd")
const UiKitRef = preload("res://scripts/ui_kit.gd")
const BBShopScreenRef = preload("res://scripts/shop_screen.gd")
const BBCraftingScreen = preload("res://scripts/crafting_screen.gd")
const BBEconomyDepthRef = preload("res://scripts/economy_depth.gd")  # Lane S3
const BBSkillTreeRef = preload("res://scripts/skill_tree.gd")
const BBSkillSlotsRef = preload("res://scripts/skill_slots.gd")  # Lane V1
const SC = preload("res://scripts/scale_config.gd")
const Terrain = preload("res://scripts/terrain.gd")
const SurfaceFxRef = preload("res://scripts/surface_fx.gd")
const ExternalAssetsRef = preload("res://scripts/external_assets.gd")
const BBWorldCalendarRef = preload("res://scripts/world_calendar.gd")
const BBFloorThemesRef = preload("res://scripts/floor_themes.gd")
const BBDiveIntroRef = preload("res://scripts/dive_intro.gd")
const WaterFxRef = preload("res://scripts/water_fx.gd")
const ElementsFxRef = preload("res://scripts/elements_fx.gd")
const LightningFxRef = preload("res://scripts/lightning_fx.gd")
const EcosystemRef = preload("res://scripts/ecosystem.gd")
const EnvRound2Ref = preload("res://scripts/env_round2.gd")  # Lane R1
const EnvRound3Ref = preload("res://scripts/env_round3.gd")  # Lane S1
const EnvRound4Ref = preload("res://scripts/env_round4.gd")  # Lane T1
const WinterAtmosphereRef = preload("res://scripts/winter_atmosphere.gd")  # Reel2b
const ContentPackRef = preload("res://scripts/content_pack.gd")  # Lane N2
const AccessibilityRef = preload("res://scripts/accessibility.gd")  # Lane N3
const BBHousingRef = preload("res://scripts/housing.gd")  # Lane R3
const BBSocialRef = preload("res://scripts/social_screens.gd")  # Lane R3
const BBControllerRef = preload("res://scripts/controller_support.gd")  # Lane R3
const EnemyAIRef = preload("res://scripts/enemy_ai.gd")  # Lane R2 combat/AI feel
const BBDungeonRef = preload("res://scripts/dungeon.gd")  # Lane S2 Labyrinth Tower interior
const TraversalRef = preload("res://scripts/traversal.gd")  # Lane T3 traversal/transport
const BBStoryRef = preload("res://scripts/story.gd")  # Lane T2 story/quests depth
const BBSurvivalRef = preload("res://scripts/survival.gd")  # Lane U1 survival/status
const BBPvpRef = preload("res://scripts/pvp_duels.gd")  # Lane U2 cursors/havens/duels/law
const BBMenuEquipmentRef = preload("res://scripts/menu_equipment.gd")  # Lane U3 gesture menu/equipment/results
const BBPartyRef = preload("res://scripts/party_raid.gd")  # Lane V2 party/raid/Switch
const BBWeaponsArmourRef = preload("res://scripts/weapons_armour.gd")  # Lane W2
const FloorZonesRef = preload("res://scripts/floor_zones.gd")  # Lane W1 floors 2-3
const WinterVillageRef = preload("res://scripts/winter_village.gd")  # Reel2a winter village
const PerfRef = preload("res://scripts/perf_core.gd")  # B3 optimization core
const BBConfigRef = preload("res://scripts/systems/game_config.gd")  # structure round
const BBContentRef = preload("res://scripts/systems/content_data.gd")  # structure round
const BBArcRef = preload("res://scripts/systems/arc_math.gd")  # structure round
const BBSaveCodecRef = preload("res://scripts/systems/save_codec.gd")  # structure round 2
const BBAudioRef = preload("res://scripts/systems/audio_helpers.gd")  # structure round 2
const BBEconHelpRef = preload("res://scripts/systems/economy_helpers.gd")  # structure round 2
const BBNodeFactoryRef = preload("res://scripts/systems/node_factory.gd")  # structure round 2
const BBGearRef = preload("res://scripts/systems/gear_factory.gd")  # structure round 3
const BBWorldRef = preload("res://scripts/systems/world_queries.gd")  # structure round 3
const BBActorRef = preload("res://scripts/systems/actor_helpers.gd")  # structure round 3
const GrassChunksRef = preload("res://scripts/grass_chunks.gd")  # grass trick: chunked LOD rings
const BBHudRef = preload("res://scripts/systems/hud_helpers.gd")  # structure round 3
const BBPaletteRef = preload("res://scripts/systems/palette.gd")  # locked palette/grade
const ARC_GRAVITY := BBArcRef.GRAVITY
const CHARACTER_REGISTRY := BBContentRef.CHARACTER_REGISTRY
const WEAPON_REGISTRY := BBContentRef.WEAPON_REGISTRY
const SHIELD_REGISTRY := BBContentRef.SHIELD_REGISTRY
const HELMET_REGISTRY := BBContentRef.HELMET_REGISTRY
const VILLAGE_DATA := BBContentRef.VILLAGE_DATA
const VILLAIN_DATA := BBContentRef.VILLAIN_DATA
const ANIMAL_DATA := BBContentRef.ANIMAL_DATA
# Const aliases into BBConfig (see game_config.gd): existing call sites
# and tests keep working; new code references BBConfigRef.<NAME> directly.
const WORLD_RADIUS := BBConfigRef.WORLD_RADIUS
const CHUNK_SIZE := BBConfigRef.CHUNK_SIZE
const CHUNK_RADIUS := BBConfigRef.CHUNK_RADIUS
const FLOOR_OFFSET := BBConfigRef.FLOOR_OFFSET
const BLACKSMITH_POS := BBConfigRef.BLACKSMITH_POS
const SAFE_CENTER := BBConfigRef.SAFE_CENTER
const SAFE_RADIUS := BBConfigRef.SAFE_RADIUS
const SKILL_NAMES := BBConfigRef.SKILL_NAMES
const CHARACTER_NAMES := BBConfigRef.CHARACTER_NAMES
const CHARACTER_PATHS := BBConfigRef.CHARACTER_PATHS
const WEAPON_NAMES := BBConfigRef.WEAPON_NAMES
const ATTACK_ANIMS := BBConfigRef.ATTACK_ANIMS
const LOCKUP_POS := BBConfigRef.LOCKUP_POS
const VILLAGER_NAMES := BBConfigRef.VILLAGER_NAMES
const SHOP_HOUSE_VENDORS := BBConfigRef.SHOP_HOUSE_VENDORS
const MP_PORT := BBConfigRef.MP_PORT
const CHAT_W := BBConfigRef.CHAT_W
const CHAT_H := BBConfigRef.CHAT_H
const CHAT_IDLE_FADE := BBConfigRef.CHAT_IDLE_FADE
const CHAT_IDLE_ALPHA := BBConfigRef.CHAT_IDLE_ALPHA
const HOTBAR_PX := BBConfigRef.HOTBAR_PX
const PLAYER_FRAME_SIZE := BBConfigRef.PLAYER_FRAME_SIZE
const PARTY_W := BBConfigRef.PARTY_W
const QUEST_W := BBConfigRef.QUEST_W
const COMPASS_SIZE := BBConfigRef.COMPASS_SIZE
const SFX_PATHS := BBConfigRef.SFX_PATHS
# Round-4 integration state (surface/calendar/clock/dive/floor edge).
var surface_fx
var calendar
var clock_hud
var _clock_timer := 0.0
var dive_intro
var dive_appearance: Dictionary = {}
var dive_language := "en"
var _dive_intro_done := false
var _fall_death_done := false
var cave_lights: Array = []
var _lod_queue: Array = []
# ENV integration (E1 terrain builders + E2 water + E3 elements + E4 ecosystem).
var water_fx
var elements_fx
var ecosystem
var env_round2
var env_round2_counts: Dictionary = {}
var env_round3
var env_round3_counts: Dictionary = {}
var env_round4
var env_round4_counts: Dictionary = {}
var winter_atmo
var winter_atmo_counts: Dictionary = {}
# Lane S1: E1 partial APIs consumed live (see _refresh_env_terrain).
var env_terrain_snapshot: Dictionary = {}
var _env_footing_factor := 1.0
var _env_scree_slide := 0.0
var _env_fog_add := 0.0
var _env_wind_exposure := 0.4
var env_terrain_counts: Dictionary = {}
var env_mist_root: Node3D
var env_snapshot: Dictionary = {}
var _env_timer := 0.0
var _env_wetness := 0.0
var _env_rain01 := 0.0
var _env_season := ""
var _env_moonlight := 0.5
var _env_storm_dark := 0.0
var _env_lightning_flash := 0.0

var camera: Camera3D
var cam_yaw := 0.6
var cam_pitch := 0.32
var cam_distance := SC.CAM_DISTANCE
var _creator_sway_t := 0.0  # creator preview sway clock (front 3/4)
var dragging := false

var player: Node3D
var grass_chunks: Node3D  # GrassChunks node (chunked LOD-ring grass)
var player_model: Node3D
var player_anim: AnimationPlayer
var player_anim_name := ""
var music_day: AudioStreamPlayer
var music_night: AudioStreamPlayer
var move_velocity := Vector3.ZERO
var walk_phase := 0.0
var player_vel := Vector3.ZERO
var vertical_vel := 0.0
var grounded := true
var sprint_toggled := false
var _shift_was_down := false
var _shift_press_time := 0.0
var _smoothed_speed := 0.0
var _ninja := false
var _cape_angle := 0.3
var aiming := false
# Sword-skill aim (hold RMB): first-person, pull LMB to charge, release.
var fpp_blend := 0.0
var fpp_cancelled := false
var fpp_forced := false  # test-driver hook (simulates held RMB)
var charging := false
var charge_power := 0.0
var charge_pull := 0.0
var selected_power := "fire"  # fire | frost | lightning | dash
var crosshair_node: Control
var crosshair_pulse := 0.0
var map_canvas: Control
var city_map_canvas: Control  # Watabou-style settlement plan (C)
var city_map_open := false
var _city_map_button: Button
var _map_help: Label
var minimap_canvas: Control
var minimap_hint: Label
var _map_last_key := ""
var traj_dots: Array = []
var traj_ring: MeshInstance3D
var traj_aoe_ring: MeshInstance3D
var traj_beam: MeshInstance3D
var last_landing := Vector3.INF
var last_predicted := Vector3.INF
var locked_target: Dictionary = {}
var aim_point := Vector3.ZERO
var gold := 0
var floor_num := 1
var portal_open := false
var portal_node: MeshInstance3D
var portal_pos := Vector3(0, 0, -66)
var houses: Array = []  # {pos, rot_y, door_pos, door_node, door_open, roof_nodes, name, half}
var inside_house: Dictionary = {}
var chunks := {}  # Vector2i -> {node, colliders: Array, lod, sleeping, scatter_root}
var _chunk_queue: Array = []
var _chunk_timer := 0.0
# B3 perf: render distance (chunks, visual) split from simulation
# distance (m, entity ticking); see docs/OPTIMIZATION.md.
var perf_settings: Dictionary = {}
# Creative / dev mode (Settings toggle, persisted user://creative.cfg)
var creative := false
var creative_fly := false
var _last_space_tap := -9.0
var creative_panel: PanelContainer
var creative_hud: Label
var render_chunks := CHUNK_RADIUS
var sim_distance := 75.0
var particle_density := 1.0
var _perf_manual := false  # user touched a perf slider: auto-quality yields
var _chunk_budget = PerfRef.FrameBudget.new()
var chunk_stats := {"generated": 0, "unloaded": 0, "sleeping": 0,
	"lod_rebuilds": 0, "random_ticks": 0, "gen_ms_ema": 0.0}
var _random_tick_timer := 0.0
var _random_tick_rng := RandomNumberGenerator.new()
var _collider_hash = PerfRef.SpatialHash.new(20.0)
var _collider_hash_count := -1
var _nearby_buf: Array = []
var _mp_batcher = PerfRef.PacketBatcher.new()
var _hud_slow_timer := 0.0
var _story_tick_acc := 0.0
var _minimap_points_timer := 0.0
var _crosshair_sig: Array = []  # last drawn [vis, lock, fpp, power, name, expand]
var _lod_timer := 0.0
var _interact_timer := 0.0
var _interact_prompt := ""
var wild_enemy_cap := 10
var floor_zones := {}  # floor_num -> {center, portal_pos, return_pos}
var _lava_state := {}  # Floor 5 lava hazard state machine (floor_zones)
var _lava_telegraph: Node3D = null  # warning ring while in lava
var _lava_near_msg_cd := 0.0
var _wind_state := {}  # Floor 6 wind hazard state (floor_zones)
var _wind_telegraph: Node3D = null  # warning ring in a gust lane
var _wind_near_msg_cd := 0.0
var _wind_warn_lane := ""  # lane already warned this cycle
var _flood_state := {}  # Floor 7 flood hazard state (floor_zones)
var _flood_step := {}  # drowning state machine (floor_zones)
var _flood_telegraph: Node3D = null  # warning ring in a flood zone
var _flood_near_msg_cd := 0.0
var _flood_warn_zone := ""  # zone already warned this cycle
var _flood_water_nodes := {}  # zone id -> rising-water disc
var loot: Array = []  # {node, kind, amount, vel, state, base_y}
var xp_orbs: Array = []  # {node, amount, vel, delay}
var xp_display := 0.0  # animated XP bar value (lags real xp, then catches up)
var interact_label: Label
var compass_label: Label
var objective_label: Label
var crosshair_parts: Array = []
var lock_marker: MeshInstance3D
var level_banner: Label
var _banner_timer := 0.0
var _objective_pos := Vector3(15.5, 0, 19.5)
var _objective_text := "Talk to the blacksmith at the anvil [E]"
var _objective_title := "First Steps"
# Lane K onboarding: blacksmith first, then 3 starter skeletons; the
# main quest chain (boss at mq10) only starts after this. Single
# source: _update_objective() feeds banner, tracker and compass.
var _onboard_stage := 0  # 0 talk blacksmith, 1 kill 3, 2 done
var _onboard_kills := 0
var _blob_pool: MultiMeshInstance3D
var _safe_ring_mini: Panel
var _safe_ring_map: Panel
var roster: Array = []
var blocking := false
var speed_mult := 1.0
var glow_mats: Array = []
var villages: Array = []
var villagers: Array = []
var lamp_lights: Array = []
var palace_built := false
var map_open := false
var lore_open := false
var waypoint_pos := Vector3.INF
var waypoint_marker: Node3D
var minimap_markers: Array = []
var minimap_arrow: Label
var map_layer: CanvasLayer
var map_markers: Array = []
var map_center := Vector2.ZERO
var map_scale := 0.55
var map_dragging := false
var map_drag_moved := false
var lore_panel: Panel
var lore_label: Label
var arrival_banner: Label
var _banner2_timer := 0.0
var _windmill_blades: Node3D
var _waterwheel: Node3D
var player_hp := 100.0
var player_max_hp := 100.0
var level := 1
var xp := 0
var xp_next := 30
var attack_timer := 0.0
var combo := 0
var hurt_cooldown := 0.0
var dead := false
var won := false
var stamina := 100.0
var stamina_max := 100.0
var stamina_regen_delay := 0.0
var exhausted := false
var mana := 100.0
var mana_max := 100.0
var cooldowns := {"fire": 0.0, "frost": 0.0, "lightning": 0.0, "dash": 0.0}
var projectiles: Array = []
var spell_juice: Node3D  # SpellJuiceRef instance (lazy, see _juice())
var effects: Array = []  # {node, ttl, max_ttl, grow}
var dash_timer := 0.0
var dash_dir := Vector3.ZERO
var dash_hit: Array = []
var cast_timer := 0.0
var shake := 0.0
var hitstop_timer := 0.0
var hurt_flash: ColorRect
var hurt_flash_alpha := 0.0
var damage_numbers: Array = []
var knockback_vel := Vector3.ZERO
var cam_dip := 0.0
var cape_node: Node3D
var gates: Array = []
var plaques: Array = []
var alchemy_spots: Array = []
var animals: Array = []
var enemy_projectiles: Array = []
var player_projectiles: Array = []
var hp_potions := 2
var mp_potions := 2
var snare_timer := 0.0
var minimap_frame: Panel
var map_panel: Panel
var map_decor: Array = []
var potion_label: Label
var _message_timer := 0.0
var hud_layer: CanvasLayer
var creator_info: Label
var creator_buttons: Array = []

var enemies: Array = []  # {node, hp, max_hp, speed, damage, xp, boss, attack_cd, phase}
var gems: Array = []
var clouds: Array = []
var sun_light: DirectionalLight3D
var moon_light: DirectionalLight3D
var sky_material: ProceduralSkyMaterial
var environment_ref: Environment
var star_material: StandardMaterial3D
var stars_node: MultiMeshInstance3D  # hidden by day (42k prims at alpha 0)
var moon_node: Node3D
var time_of_day := 0.35  # 0=midnight 0.25=sunrise 0.5=noon 0.75=sunset
var colliders: Array = []  # {pos: Vector3, radius: float}
var cam_pos := Vector3.ZERO
var _player_fade := -1.0  # priority fix: close-camera character hide state
var _armour_shell: Node3D  # sibling of player_model: must hide with it
var elapsed := 0.0
var _playtime_base := 0.0  # saved playtime at load (elapsed is session-only)

var game_state := "creator"  # creator -> dive -> playing
var appearance := {"character": 0, "weapon": 0, "shield": 1, "helmet": 0, "cape": 1, "pauldrons": 0}
var creator_layer: CanvasLayer
var dive_label: Label
var respawn_button: Button
var dive_overlay: ColorRect
var dive_timer := 0.0

# --- Swarm systems (lanes 1-5 integration) ---
var audio
var quests
var a11y  # Accessibility node (Lane N3): subtitles/settings/shake
var _bounty_day := -1  # last day_of_year the bounty board was refreshed for
var weather
var achievements
var combo_tracker = CombatFXRef.ComboTracker.new()
var auto_quality = UiKitRef.AutoQuality.new(1, 60.0)  # start Balanced, step up only on headroom
var _grass_density := 0.5
# AutoQuality shadow gate: _update_day_night ANDs this with sun
# elevation every frame, so Low (shadow_enabled=false) actually
# disables the shadow pass in daytime instead of being overridden.
var _quality_shadow_allowed := true
var ui_layer: CanvasLayer
var fps_widget: Control
var pause_screen: Control
var shop_screen: Control
var crafting_screen: CanvasLayer
var skill_tree
var skill_mods := {}
var skill_tree_screen: Control
var skill_slots  # Lane V1: 12 slots + mastery (skill_slots.gd)
var slot_mods := {}
var skill_slots_screen: Control
# Lane S2: Labyrinth Tower dungeon interior (scripts/dungeon.gd).
var dungeon
var tower_door_pos := Vector3(30, 0, -47.4)  # floor-1 tower door (+Z face)
# Lane T2 story state: flags/choices/factions/NPC schedules/dialogue.
var story
var survival  # Lane U1: hunger/fatigue/status/limbs/crystals (survival.gd)
var _sleep_timer := -1.0  # >=0 while the sleep fade runs
var _sleep_result: Dictionary = {}
var _sleep_applied := false
var standing_screen: Control
# Lane T3 traversal/transport state (rules + visuals in traversal.gd).
var traversal
var glider_node: Node3D
var climbing: Dictionary = {}      # active climb face or {}
var climb_lateral := 0.0
var climb_height := 0.0
var gliding := false
var glide_speed := 0.0
var glide_heading := 0.0
var grappling: Dictionary = {}     # active grapple point or {}
var grapple_cooldown := 0.0
var active_vehicle: Dictionary = {}  # boat/cart being driven or {}
var breath := 100.0
var submerged := false
var swim_depth_now := -1.0
var horse_energy := 100.0
var horse_whistled := false
var horse_hop_y := 0.0
var horse_hop_vel := 0.0
var horse_hop_armed := true
var _trav_hud_timer := 0.0
var _drown_msg_timer := 0.0
var _climb_space_armed := true
var _splash_timer := 0.0
# Lane R3: housing / guild / friends / controller.
var housing
var social
# Lane U2: colour cursors / safe havens / NPC duels / crime / wardens+jail.
var pvp  # BBPvpRef instance (rules+state; this file owns nodes/HP/UI)
# Lane V2: party/raid/Switch (rules+state in party_raid.gd).
var party  # BBPartyRef instance
# Lane W2: weapons/armour variety state (weapons_armour.gd).
var w2_state: Dictionary = BBWeaponsArmourRef.default_state()
var w2_mods: Dictionary = BBWeaponsArmourRef.default_mods()
var w2_panel: Control
var w2_hud_panel: Panel
var w2_hud_label: Label
var throwables_in_flight: Array = []  # {node,id,vel,damage,phase,age,hit_keys}
var _throw_cd := 0.0
var _bash_cd := 0.0
var _mmb_press_time := -10.0
var _party_hud: Panel
var _party_hud_title: Label
var _party_hud_rows: Control
var _party_hud_sig := ""
var _party_hud_timer := 0.0
var _raid_strip: Label
var _party_panel: Panel
var _party_panel_content: Control
var _raid_col_labels: Array = []
var guards: Array = []  # {node, anim, label, diamond, name, hp, max_hp, cursor, home, patrol, wp, attack_cd, respawn}
var _villager_seq := 0
var _player_diamond: MeshInstance3D
var _cursor_chip: Label
var _haven_banner: Label
var _haven_banner_timer := 0.0
var _duel_banner: Label
var _duel_banner_timer := 0.0
var _duel_panel: Panel
var _duel_panel_title: Label
var _duel_target: Dictionary = {}
var _law_panel: Panel
var _law_panel_body: Label
var _ward_msg_cd := 0.0
var housing_screen: Control
var guild_screen: Control
var friends_screen: Control
var _r3_feedback := ""
var rested_xp_mult := 1.0
var rested_until := -1.0
var controller_profile := ""
var weapon_tier := 0
var armor_tier := 0
# Lane S3: living economy state (dynamic market, gear quality/durability/
# enchants, player stall, trade contracts). JSON-safe; saved verbatim.
var economy_state: Dictionary = BBEconomyDepthRef.default_state()
var anvil_spots: Array = []
var quest_log_screen: Control
var help_screen: Control
var settings_screen: Control
var death_screen: Control
var rain_particles: GPUParticles3D
var stats := {"kills": 0, "villain_kills": 0, "boss_kills": 0, "gold_earned": 0,
	"level": 1, "floor": 1, "deaths": 0, "pets": 0, "quests_done": 0,
	"playtime_sec": 0.0, "distance_m": 0.0, "max_combo": 0,
	"floors_reached": 1, "crits": 0, "casts": 0, "blocks": 0,
	"gold_spent": 0, "animals_petted": 0, "animal_kills": 0,
	"bounties_done": 0, "main_quests_done": 0, "villages_visited": 0,
	"gathers": 0, "meals_cooked": 0, "potions_brewed": 0,
	"upgrades_bought": 0, "inn_nights": 0, "horse_rides": 0,
	"lore_stones": 0, "vistas": 0, "goblin_kills": 0,
	"potions_drunk": 0, "items_bought": 0, "items_sold": 0}
var inventory := {"hp_potion": 2, "mp_potion": 2}


## Achievement stat bump (initialises missing keys from old saves).
func _bump_stat(key: String, amount: int = 1) -> void:
	stats[key] = int(stats.get(key, 0)) + amount
# Lane U3: gesture main menu / equipment / battle results state.
var menu_screen: Control
var menu_appraised: Dictionary = {}  # slot_id -> bool (saved)
var battle_tracker = BBMenuEquipmentRef.BattleTracker.new()
var _mmb_swipe_y := -1.0  # >=0 while middle-mouse held (swipe-down gesture)
var _mat_cache := {}
var _minimap_timer := 0.0
var _weather_timer := 0.0
var _music_context := ""
var block_press_time := -10.0
# Lane R2 combat feel state.
var shake_rig = CombatFXRef.ShakeRig.new()
var dmg_indicator  # CombatFX DamageDirectionIndicator (lazy, hud_layer)
var combo_ui  # CombatFX ComboUI (lazy, hud_layer)
var _hitstop_scale := 1.0
var anime_hit  # AnimeHit CanvasLayer (lazy); owns time_scale while active
var _riposte_until := -1.0
var _dodge_ghost_timer := 0.0
var dodge_timer := 0.0
var dodge_dir := Vector3.ZERO
var hud_label: Label
var hp_fill: ColorRect
var xp_fill: ColorRect
var boss_bar_fill: ColorRect
var boss_bar_bg: ColorRect
var boss_bar_label: Label
var stamina_fill: ColorRect
var mana_fill: ColorRect
var stamina_label: Label
var power_label: Label
var message_label: Label
var boss_label: Label


func _ui_sound(kind: String, pitch: float) -> void:
	if audio:
		audio.play_ui(kind, pitch)


func _exit_tree() -> void:
	# Wait out any in-flight async save before teardown: quitting with
	# a WorkerThreadPool task unwaited aborts at pool shutdown (exit
	# 134), and draining guarantees the save file lands complete.
	# Map-bake tasks drain themselves in map_canvas._exit_tree.
	BBSaveSystemRef.drain_async()
	# Drop the static UI-sound hook so it never outlives this instance.
	UiKitRef.ui_sound_hook = Callable()


# ---- Deferred world build (boot streaming) ------------------------------
# Profiled 2026-12-20 (VM, contention-inflated ~2.3x, proportions real):
# synchronous _ready was ~19 s VM; _build_world ~69% of it (env rounds
# ~9.2, roads ~8.4, town props ~6.0, HUD ~2.3, chat ~2.2,
# adventurers+villains ~2.0, grass ~1.6, enemies ~1.0 in inflated ms).
# _ready now builds only the critical path (sky/camera/town core/
# player/creator/dive intro + system objects); the rest is queued as
# named steps and streamed from _process with a per-state ms budget
# (creator/dive-intro 14, dive fade 60, playing 7), so the creator is
# interactive almost immediately and the world finishes behind the
# creator/dive/early play instead of on a black screen. At least one
# step runs per frame, so coarse steps hitch once rather than stall
# progress. Steps are NAMED callables, never lambdas (lambda capture
# teardown crash, see _init_swarm_systems note). Priority: 0 UI,
# 1 town/gameplay, 2 near world, 3 far/heavy. _ensure_deferred(name)
# builds a step on demand (panel/map/chat first-open);
# _flush_deferred_world() drains all (tests). --boot-profile prints
# per-step timings.
var _deferred_steps: Array = []  # [{name, fn: Callable, prio}]
var _deferred_total := 0
var world_build_complete := false
var _boot_profile := false
var _boot_mark_last := 0


func _boot_mark(label: String) -> void:
	if not _boot_profile:
		return
	var now := Time.get_ticks_msec()
	print("[boot-phase] ", label, " +", now - _boot_mark_last,
		"ms @", now)
	_boot_mark_last = now
var _forest_avoid: Array = []
var _villain_spawn_queue: Array = []  # [[villain_data, pos], ...]


func _defer_step(step_name: String, fn: Callable, prio := 2) -> void:
	var step := {"name": step_name, "fn": fn, "prio": prio}
	var at := _deferred_steps.size()
	for i in _deferred_steps.size():
		if int(_deferred_steps[i].prio) > prio:
			at = i
			break
	_deferred_steps.insert(at, step)
	_deferred_total += 1


func _run_deferred_step(step: Dictionary) -> void:
	var t0 := Time.get_ticks_msec()
	(step.fn as Callable).call()
	if _boot_profile:
		print("[boot-step] ", step.name, " ",
			Time.get_ticks_msec() - t0, "ms, ",
			_deferred_steps.size(), " left")
	if _deferred_steps.is_empty() and not world_build_complete:
		world_build_complete = true
		if _boot_profile:
			print("[boot-step] world build complete @",
				Time.get_ticks_msec(), "ms")


func _ensure_deferred(step_name: String) -> void:
	for i in _deferred_steps.size():
		if _deferred_steps[i].name == step_name:
			var step: Dictionary = _deferred_steps[i]
			_deferred_steps.remove_at(i)
			_run_deferred_step(step)
			return


func _flush_deferred_world() -> void:
	while not _deferred_steps.is_empty():
		_run_deferred_step(_deferred_steps.pop_front())


func deferred_steps_remaining() -> int:
	return _deferred_steps.size()


func _stream_deferred_world(delta: float) -> void:
	if _deferred_steps.is_empty():
		return
	# MENU PERF FIX (Vidish: Threshold at 12 FPS / 59 ms): the old
	# budget scaled WITH frame time (clamp(delta*250, 14, 40)), so a
	# slow menu frame authorised 40 ms of world-building next frame —
	# self-perpetuating lag. Budgets are now fixed and small, and
	# during the dive intro the world does not build at all (only the
	# creator UI step, needed next); the dive fade is the load screen.
	if game_state == "dive_intro":
		_ensure_deferred("creator")
		return
	var budget := 5.0  # playing: keep frame hitches small
	if game_state == "creator":
		budget = 6.0
	elif game_state == "dive":
		budget = 60.0  # fade + LOADING text: the designed load screen
	var t0 := Time.get_ticks_msec()
	while not _deferred_steps.is_empty():
		_run_deferred_step(_deferred_steps.pop_front())
		if Time.get_ticks_msec() - t0 >= budget:
			break


func _spawn_initial_enemies(batch: int) -> void:
	var counts := [5, 5, 3]
	for i in counts[batch]:
		_spawn_enemy(false)
	if batch == 2:
		_spawn_enemy(true)  # Floor Boss near the gate


func _spawn_villain_batch(batch: int) -> void:
	var start := batch * 5
	var end := mini(start + 5, _villain_spawn_queue.size())
	for i in range(start, end):
		_spawn_villain(_villain_spawn_queue[i][0],
			_villain_spawn_queue[i][1])


func _build_hud_deferred() -> void:
	_build_hud()
	_set_bars_visible(game_state == "playing")
	call_deferred("_bake_hud_statics")


func _build_minimap_deferred() -> void:
	_build_minimap(hud_layer)
	call_deferred("_bake_hud_statics")


func _build_chat_deferred() -> void:
	_build_chat(hud_layer)


func _ready() -> void:
	randomize()
	_boot_profile = OS.get_cmdline_user_args().has("--boot-profile")
	_boot_mark_last = Time.get_ticks_msec()
	_boot_mark("_ready start (compile/preloads before this)")
	perf_settings = PerfRef.load_settings()
	var _ccfg := ConfigFile.new()
	if _ccfg.load("user://creative.cfg") == OK:
		creative = bool(_ccfg.get_value("dev", "creative", false))
	var _lcfg := ConfigFile.new()
	if _lcfg.load("user://language.cfg") == OK:
		dive_language = str(_lcfg.get_value("settings", "language", "en"))
	render_chunks = int(perf_settings.render_chunks)
	sim_distance = float(perf_settings.sim_distance)
	particle_density = float(perf_settings.particle_density)
	WV.set_leaves_fast(bool(perf_settings.leaves_fast))
	_random_tick_rng.seed = 20261219
	_build_roster()
	_init_villages()
	_boot_mark("roster+villages")
	_build_world()  # core only; dressing queued as deferred steps
	_apply_quality_settings()  # boot at Balanced: render_scale/glow/grass from frame 1
	_boot_mark("world core")
	_build_player()
	# HUD layer exists from boot (creator/clock/survival parent to it);
	# its contents stream in as priority-0 steps during the creator.
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)
	_defer_step("hud", Callable(self, "_build_hud_deferred"), 0)
	_defer_step("minimap", Callable(self, "_build_minimap_deferred"), 0)
	_defer_step("chat", Callable(self, "_build_chat_deferred"), 0)
	_build_alchemy(Vector3(-7, 0, 8))
	_build_anvil(Vector3(15.5, 0, 19.5))
	_build_town_landmarks()
	_build_contact_shadows()
	_defer_step("panels", Callable(self, "_build_panels"), 0)
	_build_landmarks()
	for i in 4:
		_spawn_goblin(Vector3(-138 + i * 5.0, 0, -338 + (i % 2) * 6.0))
	_defer_step("adventurers", Callable(self, "_spawn_adventurers"), 1)
	for spec in [[1, Vector3(215, 0, 128)], [3, Vector3(-238, 0, -168)],
			[9, Vector3(308, 0, -248)], [4, Vector3(-240, 0, -222)],
			[2, Vector3(168, 0, 182)]]:
		_villain_spawn_queue.append([VILLAIN_DATA[spec[0]], spec[1]])
	_villain_spawn_queue.append([VILLAIN_DATA[0], Vector3(-430, 0, 352)])
	for spec2 in [["kobold_lord", Vector3(24, 0, -52)], ["reaper", Vector3(-150, 0, 210)],
			["skull_mask", Vector3(150, 0, -150)], ["golem", Vector3(-330, 0, 60)],
			["arcane_lady", Vector3(520, 0, 96)], ["orc_brute", Vector3(-120, 0, -320)],
			["ice_lich", Vector3(620, 0, -280)], ["tree_ent", Vector3(138, 0, -398)],
			["gargoyle", Vector3(-398, 0, 300)]]:
		for vd in VILLAIN_DATA:
			if vd.id == spec2[0]:
				_villain_spawn_queue.append([vd, spec2[1]])
	for batch in 3:
		_defer_step("villains_%d" % batch,
			Callable(self, "_spawn_villain_batch").bind(batch), 3)
	_set_bars_visible(false)
	_update_objective()
	for batch in 3:
		_defer_step("enemies_%d" % batch,
			Callable(self, "_spawn_initial_enemies").bind(batch), 1)
	_boot_mark("player+town sync")
	# Creator layer exists from boot (dive intro parents to it); its
	# UI streams in first (priority -1) behind the dive intro.
	creator_layer = CanvasLayer.new()
	add_child(creator_layer)
	_defer_step("creator", Callable(self, "_build_creator"), -1)
	_boot_mark("creator queued")
	_init_swarm_systems()
	_boot_mark("swarm systems")
	_show_dive_intro()
	_show_message("Create your swordsman, then dive in.")
	if _boot_profile:
		print("[boot-step] _ready critical done @",
			Time.get_ticks_msec(), "ms, ", _deferred_total,
			" steps queued")


func _init_swarm_systems() -> void:
	audio = AudioDirectorRef.new()
	add_child(audio)
	audio.set_music_zone("town")
	# Named callable, NEVER a lambda: a GDScript lambda stored in a
	# static var (UiKit.ui_sound_hook) that captures this instance
	# heap-corrupts the process at static teardown (exit 134,
	# bisected 2026-12-20). Cleared again in _exit_tree.
	UiKitRef.ui_sound_hook = Callable(self, "_ui_sound")
	_boot_mark("swarm audio")
	quests = BBQuestsRef.new()
	# Lane T2: story depth — branching choices/flags, faction standing,
	# named-NPC schedules + dialogue trees (scripts/story.gd).
	story = BBStoryRef.new()
	add_child(story)
	quests.bind_story(story)
	quests.set_time_of_day(time_of_day)
	_defer_step("story_npcs",
		Callable(self, "_spawn_story_npcs"), 1)
	story.dialogue_action.connect(_story_action)
	story.choice_applied.connect(_story_choice)
	story.sync_pending_choices(quests)
	_boot_mark("swarm quests/story/npcs")
	weather = BBWeatherRef.new()
	# Lane N3 accessibility: loads user://accessibility.cfg, builds the
	# subtitle overlay, captions audio cues (barks/bell/thunder/jingles).
	a11y = AccessibilityRef.new()
	add_child(a11y)
	a11y.bind_audio(audio)
	# Surface physics/feedback + world calendar/clock (round 4).
	surface_fx = SurfaceFxRef.new()
	add_child(surface_fx)
	surface_fx.setup(player, audio)
	calendar = BBWorldCalendarRef.new()
	calendar.set_time_of_day(time_of_day)
	weather.day = calendar.day_of_year()
	BBEconomyDepthRef.ensure_state(economy_state)
	if int(economy_state.day) == 0:
		economy_state["day"] = calendar.day_of_year()  # fresh market = base prices
	clock_hud = BBWorldCalendarRef.build_clock_hud(hud_layer,
		{"y_offset": 134.0, "width": 330.0, "height": 104.0})
	clock_hud.set_calendar(calendar, weather.current, floor_num)
	_boot_mark("swarm weather/a11y/calendar/clock")
	achievements = BBAchievementsRef.new()
	# Lane N2 content pack: mini-bosses (villain-shaped, telegraphed
	# abilities armed in _villain_ability), 8 lore plaques
	# through the existing [E]-Read plaque system (not floating full-text
	# labels: clutter + draw calls), bounty board for today. The 12 side
	# quests + 3 bounties already merge into BBQuests.all_quests(); they
	# become playable via the quest-giver [E] interact below.
	_bounty_day = calendar.day_of_year()
	_defer_step("content_pack",
		Callable(self, "_spawn_content_pack"), 3)
	if water_fx:
		water_fx.setup({"audio": audio, "environment": environment_ref,
			"camera": camera})
	_update_env_context(0.5, true)
	rain_particles = weather.build_rain_particles()
	add_child(rain_particles)
	_boot_mark("swarm content-queue/water/rain")
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 9
	add_child(ui_layer)
	fps_widget = UiKitRef.make_fps_widget(auto_quality)
	fps_widget.position = Vector2(14, 640)
	fps_widget.visible = game_state == "playing"  # menus stay clean; F3 toggles in game
	ui_layer.add_child(fps_widget)
	creative_hud = Label.new()
	creative_hud.text = "CREATIVE  [F8 panel · double-Space fly]"
	creative_hud.position = Vector2(16, 190)  # below frame+survival, never over HUD
	creative_hud.add_theme_font_size_override("font_size", 15)
	creative_hud.add_theme_color_override("font_color", Color(0.45, 1.0, 0.85))
	creative_hud.add_theme_color_override("font_shadow_color", Color.BLACK)
	creative_hud.add_theme_constant_override("shadow_offset_x", 1)
	creative_hud.add_theme_constant_override("shadow_offset_y", 1)
	creative_hud.visible = creative
	ui_layer.add_child(creative_hud)
	_defer_step("shop_screen",
		Callable(self, "_build_shop_screen"), 0)
	_defer_step("crafting_screen",
		Callable(self, "_build_crafting_screen"), 0)
	skill_tree = BBSkillTreeRef.new(level)
	skill_mods = skill_tree.modifiers()
	skill_tree.modifiers_changed.connect(func(m): skill_mods = m; _apply_character_stats())
	_defer_step("skill_tree_screen",
		Callable(self, "_build_skill_tree_screen"), 0)
	# Lane V1: skill slots/mastery panel, tabbed with the skill tree on [K].
	skill_slots = BBSkillSlotsRef.new(level)
	slot_mods = skill_slots.modifiers()
	skill_slots.modifiers_changed.connect(func(m):
		slot_mods = m
		_apply_character_stats())
	_defer_step("skill_slots_screen",
		Callable(self, "_build_skill_slots_screen"), 0)
	# Lane R3: housing + social state; panels built on open.
	housing = BBHousingRef.new()
	social = BBSocialRef.new()
	# Lane S2: dungeon node (interior builds lazily on first entry).
	dungeon = BBDungeonRef.new()
	add_child(dungeon)
	dungeon.boss_gate_opened.connect(_spawn_dungeon_boss)
	dungeon.boss_cleared.connect(func() -> void:
		_show_message("DUNGEON BOSS DEFEATED! The boss chest is unsealed.")
		_chat_system("The Labyrinth Tower boss has fallen to %s!" % player_name)
		_play_sfx("victory"))
	controller_profile = BBControllerRef.connected_profile()
	if controller_profile != "":
		_chat_system("Controller connected (%s layout). Housing %s · Guild %s."
			% [controller_profile, BBControllerRef.prompt_line("housing", controller_profile),
				BBControllerRef.prompt_line("guild", controller_profile)])
	# Opening main quest is accepted only after onboarding (blacksmith
	# -> 3 starter skeletons); boss stays late-chain (mq10).
	_update_objective()
	# Lane T3: traversal/transport world (shrines, climb cliffs,
	# grapple anchors, updrafts, boat, carts) + HUD chip + glider.
	traversal = TraversalRef.new()
	add_child(traversal)
	_defer_step("traversal_world",
		Callable(self, "_build_traversal_world"), 1)
	_chat_system("Main menu [Tab] · Quest log [J] · Standing & story [Y] · Stall [B] · Trade contract [T] · Pause [Esc] · Help [F1]")
	_chat_system("Skills [K]: 12 skill slots — equipped skills train by use to 1000 mastery; tab to the skill tree")
	_chat_system("Traversal: climb handhold cliffs [W] · glider [V] · grapple [X] · horse [H] · boat/cart/shrines [E]")
	_chat_system("Armoury [F6]: weapon movesets, armour sets, shields · Throw knife/shuriken/boomerang: middle-mouse tap or [F7] (Shift cycles pouch) · Shield bash: hold Ctrl/C + click")
	# Lane U1: survival/status layer + compact meters under the player
	# frame, cooking pots on the authored campfires, starter kit so a
	# new climber can eat/cure/camp before the first shop visit.
	survival = BBSurvivalRef.new()
	add_child(survival)
	survival.build_hud(hud_layer)
	_defer_step("survival_world",
		Callable(self, "_build_survival_world"), 1)
	for starter in [["bread_loaf", 2], ["apple_sky", 1], ["antidote", 1],
			["splint", 1], ["bedroll", 1]]:
		if int(inventory.get(starter[0], 0)) <= 0:
			inventory[starter[0]] = int(starter[1])
	_chat_system("Survival: eat [6] · elixir [N] · cure [7] · heal crystal [8] · teleport crystal [9] · repair [0] · bedroll [Z] · status [P] · cook [E] at campfires · sleep [E] at the Tavern bed")
	_init_pvp()  # Lane U2 (after hud/ui layers + adventurers exist)
	_init_party()  # Lane V2 party/raid/Switch
	call_deferred("_bake_hud_statics")  # perf: static HUD -> textures


func _spawn_story_npcs() -> void:
	story.spawn_named_npcs(self, time_of_day)


func _spawn_content_pack() -> void:
	ContentPackRef.spawn_mini_bosses(
		func(d, pos): return _spawn_villain(d, pos))
	for plaque in ContentPackRef.plaques():
		var pp: Vector3 = plaque.pos
		pp.y = 0.0 if pp.x > 620.0 else Terrain.height(pp.x, pp.z)
		_build_plaque(pp, {"name": plaque.title, "lore": plaque.body})
	quests.refresh_bounty_board(_bounty_day)
	_chat_system("Bounty board refreshed — %d posters today. Quest log [J]."
		% quests.bounty_board().size())


func _build_shop_screen() -> void:
	shop_screen = BBShopScreenRef.new()
	ui_layer.add_child(shop_screen)
	shop_screen.transaction.connect(func(r):
		if bool(r.get("ok", false)):
			if str(r.get("action", "")) == "buy":
				_bump_stat("items_bought", int(r.get("qty", 1)))
				_bump_stat("gold_spent", int(r.get("total", 0)))
				if quests:
					_quest_events(quests.on_collect(
						str(r.get("item_id", "")), int(r.get("qty", 1))))
			elif str(r.get("action", "")) == "sell":
				_bump_stat("items_sold", int(r.get("qty", 1)))
				_bump_stat("gold_earned", int(r.get("total", 0)))
		_update_hud())
	shop_screen.closed.connect(func(_v): _refresh_panel_hud())


func _build_crafting_screen() -> void:
	crafting_screen = BBCraftingScreen.new()
	add_child(crafting_screen)
	crafting_screen.free_brew_requested.connect(_on_free_brew)
	crafting_screen.closed.connect(func(): _refresh_panel_hud(); _update_hud())
	crafting_screen.upgraded.connect(func(_t, _n):
		_bump_stat("upgrades_bought")
		_train_skill("craft")
		_update_hud())
	crafting_screen.crafted.connect(func(recipe_id, result_item_id, _xp):
		if str(result_item_id) in ["hp_potion", "mp_potion"]:
			_bump_stat("potions_brewed")
		elif str(recipe_id) in ["stew_hearty", "pie_wheat",
				"soup_sunpetal", "skewer_riverfish", "cooked_meat",
				"bread_baked"]:
			_bump_stat("meals_cooked"))


func _build_skill_tree_screen() -> void:
	skill_tree_screen = skill_tree.make_screen({
		"close": func(): _refresh_panel_hud(),
		"slots": func(): _show_skill_slots()})
	skill_tree_screen.visible = false
	ui_layer.add_child(skill_tree_screen)


func _build_skill_slots_screen() -> void:
	skill_slots_screen = skill_slots.make_screen({
		"close": func(): _refresh_panel_hud(),
		"tree": func(): _show_skill_tree(),
		"changed": func(): _update_hud()})
	skill_slots_screen.visible = false
	ui_layer.add_child(skill_slots_screen)


func _build_traversal_world() -> void:
	traversal.build_world(
		func(x: float, z: float) -> float: return Terrain.height(x, z),
		Terrain.LAKE_WATER_Y)
	colliders.append_array(traversal.colliders)
	traversal.build_hud(hud_layer)
	glider_node = traversal.build_glider(player)


func _build_survival_world() -> void:
	survival.build_world(self,
		func(x: float, z: float) -> float: return Terrain.height(x, z))


func _mod(key: String) -> float:
	return float(skill_mods.get(key, 1.0))


func _build_anvil(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	_box(root, Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.9), Color(0.32, 0.2, 0.12))
	_box(root, Vector3(0, 0.85, 0), Vector3(1.5, 0.35, 0.55), Color(0.22, 0.23, 0.28))
	_box(root, Vector3(0.95, 0.95, 0), Vector3(0.55, 0.22, 0.34), Color(0.3, 0.31, 0.38))
	_box(root, Vector3(-0.2, 1.18, 0.5), Vector3(0.14, 0.5, 0.14), Color(0.45, 0.3, 0.16))
	_box(root, Vector3(-0.2, 1.45, 0.5), Vector3(0.42, 0.2, 0.22), Color(0.25, 0.25, 0.3))
	var glow := _sphere(root, Vector3(0, 1.15, 0), 0.16, Color.WHITE)
	glow.material_override = _emissive(Color(1.0, 0.55, 0.15), 2.0)
	anvil_spots.append({"pos": pos})
	colliders.append({"pos": pos, "radius": 0.95})


## Lane S3: advance dynamic market + stall trading to the calendar day.
func _economy_daily_tick() -> void:
	if not calendar:
		return
	var res: Dictionary = BBEconomyDepthRef.simulate_day(
		economy_state, calendar.day_of_year())
	for headline in res.events:
		_chat_system("Market: " + str(headline))
	var stall_res: Dictionary = res.stall
	if int(stall_res.sales) > 0:
		_chat_system("Your stall sold %d item(s) for %d gold — [B] to collect."
			% [int(stall_res.sales), int(stall_res.earned)])
		_show_message("Stall sales: +%d gold in the till." % int(stall_res.earned))


## [B] Player stall: near a village, open + list material/food stacks at
## local fair price +15%; press again to collect the till and close
## (unsold goods return). Sales happen on the daily tick.
func _toggle_stall() -> void:
	BBEconomyDepthRef.ensure_state(economy_state)
	if bool(economy_state.stall.open):
		var collected: Dictionary = BBEconomyDepthRef.collect_till(
			economy_state, gold)
		gold = int(collected.gold)
		var closed: Dictionary = BBEconomyDepthRef.close_stall(
			economy_state, inventory)
		_show_message("%s %s" % [str(collected.msg), str(closed.msg)])
		_chat_system(str(collected.msg))
		_update_hud()
		return
	var village_id := BBEconomyDepthRef.nearest_village(player.position)
	var village: Dictionary = BBEconomyDepthRef.VILLAGES[village_id]
	if player.position.distance_to(village.pos) > 95.0:
		_show_message("Set up your stall in a village market square.")
		return
	_economy_daily_tick()
	var opened: Dictionary = BBEconomyDepthRef.open_stall(
		economy_state, village_id)
	if not bool(opened.ok):
		_show_message(str(opened.msg))
		return
	var vendor_id: String = village.vendors[0]
	var listed := 0
	for item_id in inventory.keys():
		var def: Dictionary = BBEconomyRef.item_def(str(item_id))
		if def.is_empty() or not BBEconHelpRef.is_stall_sellable(str(def.kind)):
			continue
		var fair := BBEconomyDepthRef.dynamic_sell_price(
			economy_state, vendor_id, str(item_id))
		var price := BBEconHelpRef.stall_list_price(fair)
		var res: Dictionary = BBEconomyDepthRef.list_item(economy_state,
			inventory, str(item_id), int(inventory[item_id]), price)
		if bool(res.ok):
			listed += 1
			_chat_system(str(res.msg))
	_show_message("Stall open in %s — %d listing(s). Sales land daily; [B] collects."
		% [str(village.name), listed] if listed > 0 else
		"Stall open in %s, but you carry no materials/food to sell."
		% str(village.name))
	_update_hud()


## [T] Trade contracts: accept near a village, deliver at the destination.
func _trade_contract_key() -> void:
	BBEconomyDepthRef.ensure_state(economy_state)
	var village_id := BBEconomyDepthRef.nearest_village(player.position)
	var village: Dictionary = BBEconomyDepthRef.VILLAGES[village_id]
	if player.position.distance_to(village.pos) > 95.0:
		_show_message("Trade contracts are posted in village squares.")
		return
	var day: int = calendar.day_of_year() if calendar else 1
	if economy_state.trade.active.is_empty():
		var res: Dictionary = BBEconomyDepthRef.accept_contract(
			economy_state, day)
		_show_message(str(res.msg))
		_chat_system(str(res.msg))
	else:
		var res2: Dictionary = BBEconomyDepthRef.deliver_contract(
			economy_state, inventory, village_id, day, gold)
		gold = int(res2.get("gold", gold))
		_show_message(str(res2.msg))
		if bool(res2.ok):
			stats.gold_earned = int(stats.gold_earned) + int(res2.earned)
			_play_sfx("loot_coin")
	_update_hud()


func _open_crafting(mode: String, spot: Dictionary = {}) -> void:
	_ensure_deferred("crafting_screen")
	_ensure_deferred("panels")
	if not crafting_screen:
		return
	_economy_daily_tick()
	inventory_layer.visible = false
	skills_layer.visible = false
	if skill_tree_screen:
		skill_tree_screen.visible = false
	if skill_slots_screen:
		skill_slots_screen.visible = false
	crafting_screen.weapon_label_text = WEAPON_REGISTRY[appearance.weapon].name
	crafting_screen.armour_label_text = SHIELD_REGISTRY[appearance.shield].name
	if mode == "alchemy" and not spot.is_empty():
		crafting_screen.set_meta("spot", spot)
		crafting_screen.free_brew_ready = BBEconHelpRef.brew_ready(float(spot.cooldown), elapsed)
		crafting_screen.free_brew_seconds_left = BBEconHelpRef.brew_seconds_left(float(spot.cooldown), elapsed)
	crafting_screen.open(mode, self)
	_refresh_panel_hud()


func _on_free_brew() -> void:
	_train_skill("brew")  # Lane V1: alchemy trains by use
	var spot: Dictionary = crafting_screen.get_meta("spot", {})
	if spot.is_empty() or not BBEconHelpRef.brew_ready(float(spot.cooldown), elapsed):
		crafting_screen.show_feedback("The brew needs time to bubble again...", false)
		return
	spot.cooldown = elapsed + BBEconHelpRef.BREW_COOLDOWN_SEC
	_bump_stat("potions_brewed")
	if randf() < 0.5:
		hp_potions += 1
		crafting_screen.show_feedback("Cauldron gift: HP potion! (%d carried)" % hp_potions, true)
	else:
		mp_potions += 1
		crafting_screen.show_feedback("Cauldron gift: MP potion! (%d carried)" % mp_potions, true)
	inventory["hp_potion"] = hp_potions
	inventory["mp_potion"] = mp_potions
	_play_sfx("loot_potion")
	_burst(spot.pos + Vector3(0, 1.6, 0), Color(0.45, 0.95, 0.5))
	_spawn_xp_orbs(spot.pos, 6)
	crafting_screen.free_brew_ready = false
	crafting_screen.free_brew_seconds_left = int(BBEconHelpRef.BREW_COOLDOWN_SEC)
	crafting_screen.refresh()
	_update_hud()


func _grass_ramp() -> Gradient:
	return BBNodeFactoryRef.grass_ramp()


func _mat(color: Color) -> StandardMaterial3D:
	return BBNodeFactoryRef.mat(_mat_cache, color)


func _box(parent: Node, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	return BBNodeFactoryRef.box(_mat_cache, parent, pos, size, color)


func _sphere(parent: Node, pos: Vector3, radius: float, color: Color) -> MeshInstance3D:
	return BBNodeFactoryRef.sphere(_mat_cache, parent, pos, radius, color)


func _model(path: String, pos: Vector3, rot_y: float, scale_factor: float) -> Node3D:
	var scene: PackedScene = load(path)
	if not scene:
		return null
	var node := scene.instantiate()
	node.position = pos
	node.rotation.y = rot_y
	node.scale = Vector3.ONE * scale_factor
	add_child(node)
	return node


func _build_world() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	sky_material = ProceduralSkyMaterial.new()
	sky_material.sun_angle_max = 12.0
	sky_material.sun_curve = 0.08
	var sky := Sky.new()
	sky.sky_material = sky_material
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = BBPaletteRef.AMBIENT_DAY
	env.ambient_light_energy = BBPaletteRef.AMBIENT_ENERGY_DAY
	env.fog_enabled = true
	env.fog_light_color = BBPaletteRef.SKY_HORIZON_DAY
	env.fog_density = BBPaletteRef.FOG_DENSITY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = BBPaletteRef.TONEMAP_EXPOSURE
	env.adjustment_enabled = true
	env.adjustment_brightness = BBPaletteRef.ADJUSTMENT_BRIGHTNESS
	env.adjustment_contrast = BBPaletteRef.ADJUSTMENT_CONTRAST
	env.adjustment_saturation = BBPaletteRef.ADJUSTMENT_SATURATION
	env_node.environment = env
	environment_ref = env
	add_child(env_node)

	sun_light = DirectionalLight3D.new()
	sun_light.light_energy = 0.62
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_max_distance = 100.0
	add_child(sun_light)
	WV.apply_environment(env, sun_light)
	ReelB.hemisphere_bounce(self)  # reelB fake GI ground bounce
	moon_light = DirectionalLight3D.new()
	moon_light.light_color = Color(0.55, 0.65, 0.9)
	moon_light.light_energy = 0.0
	moon_light.shadow_enabled = false  # low moon + shadow map = striped acne; ambient carries night
	moon_light.shadow_bias = 0.08
	moon_light.shadow_normal_bias = 1.2
	moon_light.shadow_blur = 1.5
	add_child(moon_light)
	_build_stars()
	_build_moon()
	_update_day_night(0.0)

	camera = Camera3D.new()
	camera.fov = 55.0
	# Depth precision (B2): default near 0.05 / far 700 starved the
	# depth buffer (ratio 14000) so path/plaza/ground layers flickered.
	# 0.15/520 covers stars (300 m), clouds (240 m) and the distant
	# terrain ring with ratio ~3467. Batcher _configure must agree.
	camera.near = 0.2  # priority fix: clip close geometry sooner (spring-arm + fade do the rest)
	camera.far = 520.0
	add_child(camera)

	# Terrain heightfield replaces the floating-island disc/cone.

	# Grass trick: 3,200 kit tufts + 3,400 SimpleGrass textured tufts
	# = 6,600 placed, but bucketed into 32 m instanced chunks with
	# density-falloff LOD rings around the player (full near, sparse
	# far, none past ~78 m over colour-matched green ground) and
	# tight AABBs so off-frustum chunks are culled. See grass_chunks.gd.
	_defer_step("grass_chunks", Callable(self, "_build_grass_chunks"), 1)

	# Dirt path from spawn plaza to the boss gate.
	_boot_mark("world env/sky/camera")
	WV.path_strip(self, Vector3(0, 0, 30), Vector3(0, 0, -76), 5.0)
	WV.plaza_disc(self, Vector3(0, 0, 16), 8.0)

	# Starter town: big enterable houses (door 1.2 x 2.3 m vs ~1.95 m character).
	# [name, pos, rot_y facing plaza, wall colour, roof colour, sign]
	var town := [
		["Tavern", Vector3(-19, 0, 24), 0.75, Color(0.78, 0.68, 0.52), Color(0.45, 0.22, 0.16)],
		["Blacksmith", Vector3(19, 0, 24), -0.75, Color(0.62, 0.58, 0.55), Color(0.25, 0.25, 0.3)],
		["General Store", Vector3(-21, 0, 4), 1.35, Color(0.72, 0.62, 0.45), Color(0.2, 0.35, 0.3)],
		["House", Vector3(21, 0, 3), -1.35, Color(0.8, 0.72, 0.58), Color(0.5, 0.28, 0.18)],
		["House", Vector3(-16, 0, 40), 0.35, Color(0.75, 0.66, 0.5), Color(0.3, 0.3, 0.45)],
		["House", Vector3(16, 0, 40), -0.35, Color(0.82, 0.7, 0.55), Color(0.42, 0.2, 0.2)],
		["House", Vector3(-30, 0, -12), 1.0, Color(0.7, 0.64, 0.52), Color(0.25, 0.4, 0.28)],
		["House", Vector3(30, 0, -14), -1.0, Color(0.78, 0.7, 0.6), Color(0.48, 0.3, 0.16)],
	]
	for entry in town:
		_build_house(entry[0], entry[1], entry[2], entry[3], entry[4])

	# Town props: 27 glTF loads, streamed in 3 ranges (plaza first).
	_defer_step("props_a",
		Callable(self, "_build_props_range").bind(0, 9), 1)
	_defer_step("props_b",
		Callable(self, "_build_props_range").bind(9, 18), 1)
	_defer_step("props_c",
		Callable(self, "_build_props_range").bind(18, 99), 1)
	_boot_mark("world path/plaza/houses")
	for band in 4:
		_defer_step("distant_terrain_%d" % band,
			Callable(self, "_build_distant_terrain").bind(band), 2)
	# E2 water: river/lake presets + authored dressing (waterfall, hot
	# spring, foam rocks, wet bands, reflections, ice, puddles, life).
	# setup() runs again in _init_swarm_systems once audio exists.
	water_fx = WaterFxRef.new()
	add_child(water_fx)
	water_fx.setup({"environment": environment_ref, "camera": camera})
	_defer_step("water_dressing",
		Callable(self, "_build_water_dressing"), 2)
	# Roads: one step per authored road (was the single biggest
	# synchronous block after the env rounds).
	for road_i in Terrain.ROADS.size():
		_defer_step("road_%d" % road_i,
			Callable(self, "_build_road_deferred").bind(road_i), 3)
	colliders.append_array(Terrain.build_bridges(self))
	var caves := Terrain.build_caves(self)
	colliders.append_array(caves.colliders)
	cave_lights = caves.lights
	_boot_mark("world distant/water-setup/bridges/caves")
	_build_env_terrain()

	# The gate to Floor 2, guarded by the boss.
	_model("res://assets/kaykit/buildings/building_castle_blue.gltf",
		Vector3(0, 0, -78), 0.0, 10.0)
	colliders.append({"pos": Vector3(0, 0, -78), "radius": 12.0})
	colliders.append({"pos": Vector3(-3.4, 0, -66), "radius": 0.8})
	colliders.append({"pos": Vector3(3.4, 0, -66), "radius": 0.8})
	_box(self, Vector3(-3.4, 3.2, -66), Vector3(1.2, 6.4, 1.2), Color(0.45, 0.45, 0.5))
	_box(self, Vector3(3.4, 3.2, -66), Vector3(1.2, 6.4, 1.2), Color(0.45, 0.45, 0.5))
	_box(self, Vector3(0, 6.8, -66), Vector3(8.0, 1.0, 1.2), Color(0.4, 0.4, 0.46))
	portal_node = _box(self, Vector3(0, 3.0, -66), Vector3(5.6, 6.0, 0.25),
		Color(0.5, 0.18, 0.16, 0.4))
	(portal_node.material_override as StandardMaterial3D).transparency = \
		BaseMaterial3D.TRANSPARENCY_ALPHA
	(portal_node.material_override as StandardMaterial3D).shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED
	var gate_sign := Label3D.new()
	gate_sign.text = "GATE TO FLOOR 2\nDefeat the Floor Boss to open"
	gate_sign.font_size = 64
	gate_sign.pixel_size = 0.01
	gate_sign.modulate = Color(1.0, 0.92, 0.75)
	gate_sign.outline_size = 10
	gate_sign.outline_modulate = Color(0, 0, 0, 0.75)
	gate_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	gate_sign.position = Vector3(0, 8.6, -66)
	add_child(gate_sign)

	# Proper forest: dense clumped CC0 species + undergrowth (lane 1),
	# avoiding plaza, path and house plots.
	var avoid: Array = [Rect2(-7, -80, 14, 130), {"pos": Vector3(0, 0, 16), "radius": 13.0}]
	for entry in town:
		avoid.append({"pos": entry[1], "radius": 9.0})
	# Forest mix (perf round 3): Quaternius species are 3.2-6.3k tris
	# each and were ~600k prims main + ~600k shadow at town. Shift the
	# mix to the procedural unique trees (~0.7k tris, every tree seeded
	# unique): kit/unique layer density 0.45->0.60 at unique_mix 0.88,
	# Quaternius density 0.38->0.16 as hero accents. Tree count stays
	# ~280 (was ~304); detailed layers cast via low-tri shadow proxies
	# (unique_trees / external_assets / scatter_forest), not full mesh.
	var height_fn := func(x: float, z: float) -> float:
		return Terrain.height(x, z)
	# height_fn now passed: unique trees were planted at y=0 while
	# Quaternius used terrain height, so edge trees could float/sink.
	# Scatter streams in (forest ring first, undergrowth after).
	_forest_avoid = avoid
	_defer_step("forest_scatter",
		Callable(self, "_build_forest_scatter"), 2)
	_defer_step("undergrowth",
		Callable(self, "_build_undergrowth"), 2)
	_defer_step("floor_edge",
		Callable(self, "_build_floor_edge_and_tower"), 2)
	clouds = WV.cloud_bank(self)
	# Reel3: height-fog cloud sea beneath the islands + fake volumetric
	# sun shafts over the castle gate (0,-78) and waterfall (424,-314).
	WV.height_fog_layer(self)
	WV.sun_shafts(self, [[Vector3(-7, 17, -86), 36.0, 5.5],
		[Vector3(5, 16, -72), 34.0, 4.2], [Vector3(13, 18, -90), 38.0, 6.5],
		[Vector3(424, 15, -314), 32.0, 4.8], [Vector3(434, 13, -307), 27.0, 3.6]])
	WV.hero_tree(self, Vector3(-38, 0, 34), 1.3, 5)
	WV.hero_tree(self, Vector3(40, 0, -30), 1.1, 9)
	WV.fireflies(self, Vector3(0, 1.2, 0), 60.0, 60)
	WV.pollen(self, Vector3(0, 1.0, 10), 50.0, 50)
	_boot_mark("world gate/scatter-queue/clouds/heroes")
	_build_env_lanes(avoid, height_fn)
	_boot_mark("world env lanes core (elements/ecosystem)")


# ---- Deferred world-build steps (boot streaming) ------------------------

func _build_distant_terrain(band: int) -> void:
	var edges := [0, 33, 66, 98, 130]
	Terrain.build_distant_terrain(self, Vector2.ZERO, 2600.0, 130,
		edges[band], edges[band + 1])


func _build_grass_chunks() -> void:
	var grass_avoid: Array = [Rect2(-3.4, -80, 6.8, 130),
		{"pos": Vector3(0, 0, 16), "radius": 9.0}]
	grass_chunks = GrassChunksRef.new()
	grass_chunks.name = "GrassChunks"
	add_child(grass_chunks)
	# Named callables only (no lambdas — teardown crash history).
	grass_chunks.build(Vector3.ZERO, WORLD_RADIUS, 3200, 3400, 7,
		grass_avoid, Callable(self, "_grass_height"),
		Callable(self, "_grass_focus"))
	grass_chunks.set_density_scale(_grass_density)


func _grass_height(x: float, z: float) -> float:
	return Terrain.height(x, z)


func _grass_focus() -> Vector3:
	if player:
		return player.position
	if camera:
		return camera.global_position
	return Vector3(0, 0, 16)


func _build_water_dressing() -> void:
	water_fx.apply_river(Terrain.build_river(self))
	water_fx.apply_lake(Terrain.build_lake(self))
	colliders.append_array(water_fx.build_all(self))
	# Water dressing culling (MultiMesh pools keep origin-free ranges).
	var wstack: Array = [water_fx]
	while not wstack.is_empty():
		var wnode: Node = wstack.pop_back()
		for child in wnode.get_children():
			wstack.append(child)
		if wnode is MeshInstance3D:
			(wnode as MeshInstance3D).visibility_range_end = 220.0
			(wnode as MeshInstance3D).visibility_range_end_margin = 16.0


func _build_road_deferred(road_i: int) -> void:
	Terrain.build_roads(self, road_i)


func _build_forest_scatter() -> void:
	var height_fn := func(x: float, z: float) -> float:
		return Terrain.height(x, z)
	colliders.append_array(WV.scatter_forest(self, Vector3.ZERO,
		WORLD_RADIUS - 4.0, 42, 0.60, _forest_avoid, 1.0, "",
		height_fn))
	# Tree unification: unique trees are the primary forest (above);
	# this layer is the textured Quaternius hero accents. It used to
	# pass unique_mix 1.0, which silently replaced every Quaternius
	# tree with more unique trees -- the best-looking species in the
	# project never spawned. 0.0 = Quaternius, same count budget.
	colliders.append_array(ExternalAssetsRef.scatter_nature(self,
		Vector3.ZERO, WORLD_RADIUS - 6.0, 4242, 0.16, _forest_avoid,
		height_fn, 0.0))


func _build_undergrowth() -> void:
	var height_fn := func(x: float, z: float) -> float:
		return Terrain.height(x, z)
	ExternalAssetsRef.scatter_undergrowth(self, Vector3.ZERO,
		WORLD_RADIUS - 6.0, 420, 5151, _forest_avoid, height_fn)
	ExternalAssetsRef.scatter_mushrooms(self, Vector3(0, 0, -34), 46.0,
		90, 6161, false, _forest_avoid, height_fn)
	# Twisted-tree hero landmark by the plaza approach (collider added).
	var twisted_pos := Vector3(-26, 0, 34)
	twisted_pos.y = Terrain.height(twisted_pos.x, twisted_pos.z)
	ExternalAssetsRef.twisted_tree(self, twisted_pos, 0.85, 0.7)
	colliders.append({"pos": twisted_pos, "radius": 1.1})
	WV.scatter_meadow_flowers(self, Vector3.ZERO, WORLD_RADIUS - 6.0,
		500, 11, _forest_avoid)
	# Volumetric god rays fake (reelB): additive shafts through canopy
	# gaps at the forest edge / path, aligned to the noon sun azimuth.
	var ray_rng := RandomNumberGenerator.new()
	ray_rng.seed = 717
	var anchors: Array = []
	for i in 16:
		var ra := ray_rng.randf() * TAU
		var rr := ray_rng.randf_range(26.0, 62.0)
		var rp := Vector3(cos(ra) * rr, 0, sin(ra) * rr)
		if absf(rp.x) < 9.0 and rp.z > -70.0 and rp.z < 34.0:
			rp.x = signf(rp.x + 0.01) * 11.0  # keep shafts off the path
		rp.y = Terrain.height(rp.x, rp.z) + ray_rng.randf_range(9.0, 13.0)
		anchors.append(rp)
	ReelB.god_rays(self, anchors, Vector3(0.42, -1.0, 0.30))
	# Edge-wear plank walkway + rope fence along the plaza path (reelB).
	var rope_mat := WV.wood_material(Color(1.25, 1.08, 0.78), 6.0)
	ReelB.plank_rope_dressing(self, WV.wood_material(), rope_mat,
		Vector3(4.6, Terrain.height(4.6, 28.0), 28.0),
		Vector3(4.6, Terrain.height(4.6, 6.0), 6.0))
	colliders.append_array(WV.scatter_rocks(self, Vector3.ZERO,
		WORLD_RADIUS - 6.0, 14, 13))
	# Reel rocks: chunky white-to-cobalt boulders + stepped mesa cliffs.
	colliders.append_array(ReelRocks.cluster(self, Vector3(30, 0, -48),
		8, 9.0, 421, height_fn))
	colliders.append_array(ReelRocks.cluster(self, Vector3(-36, 0, 30),
		6, 7.5, 733, height_fn))
	colliders.append(ReelRocks.mesa(self, Vector3(-58, 0, -64),
		Vector3(26, 16, 22), 0.5, 2, height_fn))
	colliders.append(ReelRocks.mesa(self, Vector3(62, 0, -18),
		Vector3(22, 13, 19), -0.35, 1, height_fn))
	colliders.append_array(ReelRocks.scatter(self, Vector3.ZERO,
		WORLD_RADIUS - 6.0, 36, 99, _forest_avoid, height_fn))
	# Fern bushes: flowering clusters by the rock groups + field scatter
	# (soft dressing, no colliders, blob shadows ground them).
	Bushes.cluster(self, Vector3(24, 0, -40), 9, 6.5, 521, height_fn)
	Bushes.cluster(self, Vector3(-30, 0, 24), 8, 6.0, 733, height_fn)
	Bushes.scatter(self, Vector3.ZERO, WORLD_RADIUS - 8.0, 55, 17,
		_forest_avoid, height_fn)


## One env-round category per deferred step (build_part in
## env_round*.gd); the node is created on part 0, colliders and
## summary land on the final part.
func _build_env_round_part(round_i: int, part: int) -> void:
	var node: Node = null
	match round_i:
		2:
			if not env_round2:
				env_round2 = EnvRound2Ref.new()
				add_child(env_round2)
			node = env_round2
		3:
			if not env_round3:
				env_round3 = EnvRound3Ref.new()
				add_child(env_round3)
			node = env_round3
		4:
			if not env_round4:
				env_round4 = EnvRound4Ref.new()
				add_child(env_round4)
			node = env_round4
	colliders.append_array(node.build_part(part))
	if part == int(node.BUILD_PARTS) - 1:
		match round_i:
			2:
				env_round2_counts = node.summary()
			3:
				env_round3_counts = node.summary()
			4:
				env_round4_counts = node.summary()


## Reel2b winter atmosphere: one feature per deferred step.
func _build_winter_part(part: int) -> void:
	if not winter_atmo:
		winter_atmo = WinterAtmosphereRef.new()
		add_child(winter_atmo)
	winter_atmo.build_part(part)
	if part == WinterAtmosphereRef.BUILD_PARTS - 1:
		winter_atmo_counts = winter_atmo.summary()


func _populate_ecosystem_biomes() -> void:
	var eco_height_fn := func(x: float, z: float) -> float:
		return Terrain.height_cached(x, z)
	var forest_pop: Dictionary = ecosystem.populate(Vector3(322, 0, 318),
		46.0, "forest", "spring", 6161,
		{"height_fn": eco_height_fn, "density": 0.4})
	colliders.append_array(forest_pop.get("colliders", []))
	var mountain_pop: Dictionary = ecosystem.populate(
		Vector3(-468, 0, 242), 42.0, "mountain", "spring", 7272,
		{"height_fn": eco_height_fn, "density": 0.4})
	colliders.append_array(mountain_pop.get("colliders", []))
	var cave_pop: Dictionary = ecosystem.populate(Vector3(152, 0, -118),
		30.0, "cave", "spring", 8383,
		{"height_fn": eco_height_fn, "density": 0.4})
	colliders.append_array(cave_pop.get("colliders", []))
	# Critter parts cull at 65 m, same as the core meadow/shore pass.
	var estack: Array = [ecosystem]
	while not estack.is_empty():
		var enode: Node = estack.pop_back()
		for child in enode.get_children():
			estack.append(child)
		if enode is MeshInstance3D:
			(enode as MeshInstance3D).visibility_range_end = 65.0
			(enode as MeshInstance3D).visibility_range_end_margin = 8.0


# ---- Enterable houses -------------------------------------------------------
# Footprint 9 x 8 m, walls 3.6 m, roof peak ~6.2 m, door 1.25 x 2.3 m.
# Character is ~1.95 m tall, so the door clears him with headroom to spare.

# ---- ENV integration: E1 builders / E2 water / E3 elements / E4 ecosystem --

## Distance culling for authored env dressing: visibility range on every
## geometry child (origins are world sites, so ranges are honest). The
## WV batcher still merges opaque statics into culled cells on top.
func _env_cull(root: Node, range_m: float) -> int:
	return BBActorRef.env_cull(root, range_m)


func _build_env_terrain() -> void:
	# E1 authored builders (counts kept for QA/reporting).
	env_terrain_counts = {}
	env_terrain_counts.merge(Terrain.build_cave_dressing(self))
	env_terrain_counts.merge(Terrain.build_rock_formations(self))
	env_terrain_counts.merge(Terrain.build_stepping_stones(self))
	env_terrain_counts.merge(Terrain.build_summit_cairns(self))
	var mist: Dictionary = Terrain.build_mist_pockets(self, Vector2.ZERO, 300.0)
	env_mist_root = mist.get("root", null)
	env_terrain_counts["mist_pockets"] = int(mist.get("pockets", 0))
	_env_cull(get_node_or_null("CaveDressing"), 130.0)
	_env_cull(get_node_or_null("RockFormations"), 250.0)
	_env_cull(get_node_or_null("SteppingStones"), 140.0)
	_env_cull(get_node_or_null("SummitCairns"), 280.0)
	_env_cull(env_mist_root, 190.0)


func _env_fire(pos: Vector3, kind: String, scale_factor: float) -> void:
	# Physical base so the flame never floats: stone bowl for braziers,
	# log ring for campfires. Flame/embers/light come from ElementsFx.
	var ground := Terrain.height(pos.x, pos.z)
	var base := Vector3(pos.x, ground, pos.z)
	if kind == "brazier":
		var bowl := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.62 * scale_factor
		cm.bottom_radius = 0.30 * scale_factor
		cm.height = 0.55 * scale_factor
		cm.radial_segments = 10
		cm.material = WV.stone_material(Color(0.55, 0.52, 0.48), 1.0)
		bowl.mesh = cm
		bowl.position = base + Vector3(0, 0.85 * scale_factor, 0)
		bowl.visibility_range_end = 120.0
		add_child(bowl)
		_box(self, base + Vector3(0, 0.32 * scale_factor, 0),
			Vector3(0.34, 0.64, 0.34) * scale_factor, Color(0.32, 0.30, 0.28))
		elements_fx.register_fire(base + Vector3(0, 1.05 * scale_factor, 0),
			kind, scale_factor)
	else:
		for i in 7:
			var a := TAU * float(i) / 7.0
			_sphere(self, base + Vector3(cos(a) * 0.85, 0.16, sin(a) * 0.85),
				0.24, Color(0.45, 0.43, 0.40))
		for i in 3:
			var log_mi := _box(self, base + Vector3(0, 0.14 + i * 0.07, 0),
				Vector3(1.15, 0.16, 0.20), Color(0.30, 0.19, 0.11))
			log_mi.rotation.y = i * PI / 3.0
		elements_fx.register_fire(base + Vector3(0, 0.22, 0), kind, scale_factor)
	colliders.append({"pos": base, "radius": 0.95 * scale_factor})


func _build_env_lanes(avoid: Array, height_fn: Callable) -> void:
	# E3 elements/sky. Calendar starts in spring; context tick corrects.
	elements_fx = ElementsFxRef.new()
	add_child(elements_fx)
	elements_fx.setup({"quality": 1.0, "seed": 1337})
	# Main star dome already exists; elements phase moon replaces the
	# main moon disc (hidden in _update_day_night) — one sky, one moon.
	var sky_root: Node = elements_fx.get_node_or_null("ElementsSky")
	if sky_root:
		var dup_stars: Node = sky_root.get_node_or_null("Stars")
		if dup_stars:
			(dup_stars as Node3D).visible = false
	elements_fx.thunder_now.connect(func(distance_m: float) -> void:
		var pitch := clampf(1.05 - distance_m / 1400.0, 0.5, 1.0)
		if audio and audio.has_method("play_sfx"):
			audio.play_sfx("thunder", pitch)
		else:
			_play_sfx("lightning_strike", pitch * 0.6))
	elements_fx.lightning_struck.connect(
		func(_d: float, _p: Vector3) -> void:
			_env_lightning_flash = 1.0)
	# Authored fires: gate + plaza braziers, tavern/goblin-clearing and
	# village campfires. Cap is 24 in ElementsFx; we register 9.
	_env_fire(Vector3(-4.6, 0, -62.5), "brazier", 1.15)
	_env_fire(Vector3(4.6, 0, -62.5), "brazier", 1.15)
	_env_fire(Vector3(-9.5, 0, 27.5), "brazier", 0.95)
	_env_fire(Vector3(9.5, 0, 27.5), "brazier", 0.95)
	_env_fire(Vector3(-13.5, 0, 33.0), "campfire", 1.0)
	_env_fire(Vector3(-132, 0, -330), "campfire", 1.1)
	_env_fire(Vector3(202, 0, 148), "campfire", 1.0)
	_env_fire(Vector3(-258, 0, -188), "campfire", 1.0)
	_env_fire(Vector3(328, 0, -268), "campfire", 1.0)
	# Flame/glow distance culling (sky meshes keep their own ranges).
	var stack: Array = [elements_fx]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		if node is GeometryInstance3D and node.get_parent() \
				and str(node.get_parent().name).begins_with("Fire_"):
			(node as GeometryInstance3D).visibility_range_end = 110.0
	# Water dressing culling lives in _build_water_dressing now (the
	# dressing itself streams in after this core pass).
	# E4 ecosystem: town meadow + Mirror Lake shore, vine-dressed ruins.
	ecosystem = EcosystemRef.new()
	add_child(ecosystem)
	var season0 := "spring"
	# Cached heightfield sampler: bird flight altitude samples it every
	# frame (terrain + offset along the flock path).
	var eco_height_fn := func(x: float, z: float) -> float:
		return Terrain.height_cached(x, z)
	var meadow: Dictionary = ecosystem.populate(Vector3(0, 0, 8), 78.0,
		"meadow", season0, 4242,
		{"avoid": avoid, "height_fn": eco_height_fn, "density": 0.55})
	colliders.append_array(meadow.get("colliders", []))
	var shore: Dictionary = ecosystem.populate(Vector3(120, -0.7, 345), 54.0,
		"shore", season0, 5151, {"height_fn": eco_height_fn, "density": 0.7})
	colliders.append_array(shore.get("colliders", []))
	# Vine walls on the temple ruins + ruined-city wall + gate pillars;
	# vine pillar on the temple idol plinth corner.
	ecosystem.add_vine_wall(Vector3(-160, Terrain.height(-160, -352), -352),
		20.0, 7.5, 0.0, 99)
	ecosystem.add_vine_wall(Vector3(-140, Terrain.height(-140, -368), -368),
		20.0, 6.5, PI, 100)
	ecosystem.add_vine_pillar(Vector3(-145, Terrain.height(-145, -360), -360),
		0.85, 8.0, 98)
	ecosystem.add_vine_wall(Vector3(-4.15, 0, -66), 1.2, 5.6, PI * 0.5, 101)
	ecosystem.add_vine_wall(Vector3(4.15, 0, -66), 1.2, 5.6, -PI * 0.5, 102)
	# Critter parts (the only plain MeshInstance3Ds under ecosystem)
	# cull at 65 m; undergrowth/flower MultiMeshes carry their own.
	var estack: Array = [ecosystem]
	while not estack.is_empty():
		var enode: Node = estack.pop_back()
		for child in enode.get_children():
			estack.append(child)
		if enode is MeshInstance3D:
			(enode as MeshInstance3D).visibility_range_end = 65.0
			(enode as MeshInstance3D).visibility_range_end_margin = 8.0
	ecosystem.harvested.connect(func(result: Dictionary) -> void:
		_show_message("Harvested %s x%d" % [
			str(result.get("item", "herbs")).replace("_", " "),
			int(result.get("yield", 1))]))
	# Env rounds 2/3/4 + far ecosystem biomes: the heaviest dressing
	# in the old synchronous _ready, streamed last (priority 3).
	# Lane R1 round 2: 91 authored sites; S1 round 3: 78 sites;
	# T1 round 4: final 127 ENVIRONMENT-500 items (126 sites) plus
	# #344 forest/mountain/cave biomes (meadow+shore live above).
	for part in EnvRound2Ref.BUILD_PARTS:
		_defer_step("env_round2_%d" % part,
			Callable(self, "_build_env_round_part").bind(2, part), 3)
	for part in EnvRound3Ref.BUILD_PARTS:
		_defer_step("env_round3_%d" % part,
			Callable(self, "_build_env_round_part").bind(3, part), 3)
	_defer_step("ecosystem_biomes",
		Callable(self, "_populate_ecosystem_biomes"), 3)
	for part in EnvRound4Ref.BUILD_PARTS:
		_defer_step("env_round4_%d" % part,
			Callable(self, "_build_env_round_part").bind(4, part), 3)
	for part in WinterAtmosphereRef.BUILD_PARTS:
		_defer_step("winter_atmo_%d" % part,
			Callable(self, "_build_winter_part").bind(part), 3)


## Lane S1: consume the 12 E1 partial data APIs at the player (2 Hz).
## Strata/habitat/footing/scree/wind/shade/snow/soil/microclimate/
## audio-cues/passes/feature-points drive movement speed + scree
## slide, grass sway, wetness drying, snowline, fog, ambience mix and
## map markers. Snapshot kept for QA/map/audio consumers.
func _refresh_env_terrain(season: String) -> void:
	if not player:
		return
	var px := player.position.x
	var pz := player.position.z
	var season01: float = {"winter": 1.0, "autumn": 0.65, "spring": 0.45,
		"summer": 0.05}.get(season, 0.45)
	var sun_dir := Vector3(0.4, 0.8, 0.3)
	if sun_light:
		sun_dir = -sun_light.global_transform.basis.z
	var strata: Dictionary = Terrain.strata_band_at(px, pz)
	var footing: Dictionary = Terrain.footing_at(px, pz)
	var micro: Dictionary = Terrain.microclimate_at(px, pz)
	var snow_depth := Terrain.snow_depth_at(px, pz, season01)
	var soil := Terrain.soil_moisture_at(px, pz)
	_env_wind_exposure = Terrain.wind_exposure(px, pz)
	_env_scree_slide = Terrain.scree_slide_factor(px, pz)
	var slope := Terrain.slope_deg_at(px, pz)
	var strata_adj := 0.97 + float(strata.get("hardness", 0.5)) * 0.05 \
		if slope > 18.0 else 1.0
	_env_footing_factor = clampf(
		lerpf(1.0, float(footing.get("factor", 1.0)), 0.65)
		* (1.0 - snow_depth * 0.08) * (1.0 - soil * _env_wetness * 0.06)
		* strata_adj, 0.68, 1.02)
	var dawn_f := clampf(1.0 - absf(time_of_day - 0.27) / 0.12, 0.0, 1.0)
	_env_fog_add = float(micro.get("mist_likelihood", 0.0)) * 0.0011 \
		* clampf(dawn_f + (0.5 if bool(micro.get("frost_pocket", false))
			else 0.0), 0.0, 1.0)
	var passes: Array = Terrain.passes_data()
	var nearest_pass := {}
	var nearest_d := INF
	for pass_def in passes:
		var d := Vector2(px, pz).distance_to(
			Vector2(pass_def.pos.x, pass_def.pos.z))
		if d < nearest_d:
			nearest_d = d
			nearest_pass = pass_def
	var chunk := Vector2i(floori(px / 40.0), floori(pz / 40.0))
	env_terrain_snapshot = {
		"strata_band": strata.get("band", 0),
		"strata_hardness": strata.get("hardness", 0.5),
		"habitat": Terrain.habitat_at(px, pz),
		"footing_factor": _env_footing_factor,
		"footing_reason": footing.get("reason", "firm"),
		"scree_slide": _env_scree_slide,
		"wind_exposure": _env_wind_exposure,
		"shade": Terrain.shade_factor(px, pz, sun_dir),
		"snow_depth": snow_depth, "soil_moisture": soil,
		"temp_offset_c": micro.get("temp_offset_c", 0.0),
		"frost_pocket": micro.get("frost_pocket", false),
		"mist_likelihood": micro.get("mist_likelihood", 0.0),
		"audio_cues": Terrain.env_audio_cues(px, pz),
		"passes": passes, "nearest_pass": nearest_pass,
		"nearest_pass_dist": nearest_d,
		"feature_points": Terrain.env_feature_points(chunk)}


## 2 Hz environment context: weather/calendar -> elements snapshot,
## terrain wetness/snowline/season tint, ecosystem season/day, grass
## wind uniforms. Called from the existing 0.5 s weather tick.
func _update_env_context(step: float, force: bool,
		wp: Dictionary = {}, biome_name: String = "") -> void:
	if not elements_fx and not ecosystem:
		return
	var season: String = calendar.season_key() if calendar else "spring"
	_env_season = season
	var state: String = weather.current if weather else "clear"
	var biome := biome_name
	if biome == "" and player:
		biome = str(_biome_at(player.position).get("name", "grass"))
	if wp.is_empty() and weather:
		wp = weather.params(biome, floor_num, time_of_day)
	_env_rain01 = float(wp.get("rain01", wp.get("rain_amount", 0.0)))
	_refresh_env_terrain(season)
	if elements_fx:
		env_snapshot = elements_fx.set_context({
			"weather_state": state, "biome": biome, "floor_num": floor_num,
			"time_of_day": time_of_day,
			"day": calendar.day_of_year() if calendar else 1,
			"season": season,
			"focus": player.position if player else Vector3.ZERO,
			"wind_vector": wp.get("wind_vector", Vector3(0.8, 0, 1.2)),
			"wind_speed": float(wp.get("wind_speed", 1.5)),
			"temperature_c": calendar.temperature_c(floor_num)
				if calendar else 18.0})
		_env_storm_dark = float(env_snapshot.get("storm_darkening", 0.0))
		_env_moonlight = float(env_snapshot.get("moonlight", 0.5))
		_env_lightning_flash = maxf(_env_lightning_flash,
			float(env_snapshot.get("lightning_flash", 0.0)))
		# Grass sway: WV grass shader declares wind_strength/wind_speed.
		var sway: Dictionary = elements_fx.sway_data()
		var grass_mat := WV.grass_material()
		if grass_mat:
			grass_mat.set_shader_parameter("wind_strength",
				clampf((0.05 + float(sway.get("grass_sway_amp", 0.06)) * 1.6)
					* (0.7 + 0.6 * _env_wind_exposure), 0.04, 0.4))
			grass_mat.set_shader_parameter("wind_speed",
				clampf(float(sway.get("grass_sway_freq", 1.3)), 0.7, 3.2))
	# Terrain weather/season hooks (E1): wetness soaks in rain, dries
	# slowly; snowline drops in winter/storm; grass tint by season.
	if _env_rain01 > 0.02:
		_env_wetness = clampf(_env_wetness + _env_rain01 * step / 20.0,
			0.0, 1.0)
	else:
		# Drying rate: wind + sun exposure dry faster; shade/moist soil
		# (E1 shade + soil-moisture APIs) keeps ground wet longer.
		var dry_div := (170.0 * (0.55 + _env_wind_exposure * 0.7
			+ (1.0 - float(env_terrain_snapshot.get("shade", 0.5))) * 0.45)
			* (1.0 - float(env_terrain_snapshot.get("soil_moisture", 0.4))
				* 0.35))
		_env_wetness = clampf(_env_wetness - step / maxf(dry_div, 40.0),
			0.0, 1.0)
	Terrain.set_wetness(_env_wetness)
	var snowline := 30.0
	match season:
		"winter":
			snowline = 13.0
		"autumn":
			snowline = 24.0
		"spring":
			snowline = 27.0
	if state == "storm":
		snowline -= 3.0
	# Local snow depth + frost-pocket cold (E1 APIs) pull the visible
	# snowline down around the player.
	snowline -= float(env_terrain_snapshot.get("snow_depth", 0.0)) * 1.6
	if bool(env_terrain_snapshot.get("frost_pocket", false)):
		snowline -= 1.5
	Terrain.set_snowline(snowline)
	var season_tints := {
		"spring": Color(0.96, 1.07, 0.93), "summer": Color(1.05, 1.02, 0.89),
		"autumn": Color(1.11, 0.89, 0.67), "winter": Color(1.16, 1.20, 1.30)}
	Terrain.set_season_tint(season_tints.get(season, Color.WHITE))
	if ecosystem:
		ecosystem.set_season(season)
		var day_f := clampf(sin((time_of_day - 0.25) * TAU) * 1.6 + 0.45,
			0.0, 1.0)
		ecosystem.set_day_factor(day_f)
	if env_round2:
		env_round2.set_context({"season": season,
			"weather_state": state, "rain01": _env_rain01,
			"time_of_day": time_of_day, "wetness": _env_wetness,
			"focus": player.position if player else Vector3.ZERO})
	if env_round3:
		env_round3.set_context({"season": season,
			"weather_state": state, "rain01": _env_rain01,
			"time_of_day": time_of_day, "wetness": _env_wetness,
			"wind_exposure": _env_wind_exposure,
			"focus": player.position if player else Vector3.ZERO})
	if env_round4:
		env_round4.set_context({"season": season,
			"weather_state": state, "rain01": _env_rain01,
			"time_of_day": time_of_day, "wetness": _env_wetness,
			"wind_exposure": _env_wind_exposure,
			"day_of_year": calendar.day_of_year() if calendar else 80,
			"temperature_c": calendar.temperature_c(floor_num)
				if calendar else 18.0,
			"lightning_flash": _env_lightning_flash,
			"focus": player.position if player else Vector3.ZERO})
	if winter_atmo:
		winter_atmo.set_context({"season": season,
			"weather_state": state, "time_of_day": time_of_day,
			"floor_num": floor_num,
			"focus": player.position if player else Vector3.ZERO})
	if force:
		_env_timer = 0.0


func _harvest_env() -> void:
	if not ecosystem or not player:
		return
	var result: Dictionary = ecosystem.harvest_near(player.position, 2.8)
	if bool(result.get("ok", false)):
		_bump_stat("gathers")
		var amount := int(result.get("yield", 1))
		var item_id := str(result.get("item", ""))
		if item_id != "":
			inventory[item_id] = int(inventory.get(item_id, 0)) + amount
			if quests:
				_quest_events(quests.on_collect(item_id, amount))
		# Berries restore a little HP; herbs restore mana. Honest small
		# reward, no new inventory system invented for the lane.
		if str(result.get("kind", "")) == "berry":
			player_hp = minf(player_max_hp, player_hp + 4.0 * amount)
		else:
			mana = minf(mana_max, mana + 5.0 * amount)
		_burst(result.get("pos", player.position) + Vector3(0, 0.8, 0),
			Color(0.55, 0.95, 0.45))
		_play_sfx("loot_gem", 1.15)
		_update_bars()
	elif str(result.get("reason", "")) == "depleted":
		_show_message("%s is still regrowing (%ds)." % [
			str(result.get("item", "plant")).replace("_", " ").capitalize(),
			int(ceil(float(result.get("respawn_in", 0.0))))])


## Round 4: guard-rail ring at the town-island edge (WORLD_RADIUS, gaps
## at the road exits so the open world stays reachable; rails are 0.85 m
## and jumpable, no colliders so mounts are never soft-locked) plus the
## Labyrinth Tower beside the boss gate (offset east so it never swallows
## the portal/castle at z=-66/-78). Tower colliders are registered.
func _build_floor_edge_and_tower() -> void:
	var gaps: Array = []
	for a in [0.0, PI * 0.5, PI, PI * 1.5, 0.72, -2.25]:
		gaps.append([a - 0.09, a + 0.09])
	BBFloorThemesRef.build_guard_rails(self, Vector3(0, 0, 8),
		WORLD_RADIUS, {"gaps": gaps,
		"ground_height": func(pos: Vector3) -> float:
			return Terrain.height(pos.x, pos.z)})
	var tower_pos := Vector3(30, 0, -56)
	tower_pos.y = Terrain.height(tower_pos.x, tower_pos.z)
	tower_door_pos = tower_pos + Vector3(0, 0, 8.6)  # Lane S2 door [E]
	var tower: Dictionary = BBFloorThemesRef.build_labyrinth_tower(
		self, tower_pos, {"floor": 1, "scale": 0.8})
	colliders.append_array(tower.get("colliders", []))
	colliders.append({"pos": tower_pos, "radius": 7.5})
	_build_plaque(tower_pos + Vector3(-6, 0, 12),
		{"name": "Labyrinth Tower — Floor 1",
		"lore": BBFloorThemesRef.labyrinth_tower(1).advance_rule})


## Fall-death check (round 4): past the rail ring AND below the kill
## plane -> existing death flow. Open-world terrain normally catches
## the player long before this; it is the safety net for true falls.
func _check_fall_death() -> void:
	if dungeon and dungeon.active:
		return  # Lane S2: interior is far from the island edge
	if dead or _fall_death_done or game_state != "playing" or not player:
		return
	var centre := Vector3(0, 0, 8) if floor_num == 1 else \
		Vector3(FLOOR_OFFSET * float(floor_num - 1), 0, 0)
	var state: Dictionary = BBFloorThemesRef.fall_state(
		player.position, centre, WORLD_RADIUS)
	if state.fallen:
		_fall_death_done = true
		player_hp = 1.0
		hurt_cooldown = 0.0
		blocking = false
		_hurt_player(9999.0, Vector3.UP, "fall")
		_show_message("You fell from the castle edge. Press R to respawn.")


func _house_world(house: Dictionary, local: Vector3) -> Vector3:
	return BBWorldRef.house_world(house, local)


func _build_house(house_name: String, pos: Vector3, rot_y: float,
		wall_color: Color, roof_color: Color) -> Dictionary:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	add_child(root)
	var house := {"name": house_name, "pos": pos, "rot_y": rot_y, "root": root,
		"door_open": 0.0, "door_target": 0.0, "roof_mats": []}
	var bm: Dictionary = WV.building_materials()
	# Reel2a: Emberfall town + Frostreach houses get knotted-pine walls,
	# snow-accumulation roofs, interior-mapped/stained windows, lanterns.
	var winter: int = WinterVillageRef.is_winter(house_name, pos)
	house["winter"] = winter
	var wall_mat: Material = WinterVillageRef.wall_material(winter) \
		if winter != WinterVillageRef.KIND_NONE \
		else (bm.plaster_warm if wall_color.r > 0.7 else bm.plaster)
	var stone_mat: Material = bm.stone
	var timber_mat: Material = bm.timber
	# Stone foundation + wooden interior floor.
	var found := _box(root, Vector3(0, 0.18, 0), Vector3(9.6, 0.36, 8.6), Color.WHITE)
	found.material_override = stone_mat
	var floor_mi := _box(root, Vector3(0, 0.38, 0), Vector3(8.7, 0.08, 7.7),
		Color(0.45, 0.32, 0.2))
	floor_mi.material_override = _mat(Color(0.45, 0.32, 0.2))
	# Walls (front wall has a real 1.3 m door gap).
	var walls := [
		[Vector3(0, 2.16, -4.0), Vector3(9.0, 3.6, 0.35)],          # back
		[Vector3(-4.5, 2.16, 0), Vector3(0.35, 3.6, 8.35)],         # left
		[Vector3(4.5, 2.16, 0), Vector3(0.35, 3.6, 8.35)],          # right
		[Vector3(-2.575, 2.16, 4.0), Vector3(3.85, 3.6, 0.35)],     # front L
		[Vector3(2.575, 2.16, 4.0), Vector3(3.85, 3.6, 0.35)],      # front R
		[Vector3(0, 3.32, 4.0), Vector3(1.3, 1.28, 0.35)],          # lintel
		[Vector3(0, 4.55, 3.95), Vector3(7.6, 1.5, 0.3)],           # gable F
		[Vector3(0, 4.55, -3.95), Vector3(7.6, 1.5, 0.3)],          # gable B
	]
	for wi in walls.size():
		var w: Array = walls[wi]
		var wsize: Vector3 = w[1]
		var wpos: Vector3 = w[0]
		if winter != WinterVillageRef.KIND_NONE and wi >= 6:
			wsize = Vector3(4.6, 1.15, 0.3)  # gable band -> dormer
			wpos.y = 4.42
		var mi := _box(root, wpos, wsize, Color.WHITE)
		mi.material_override = wall_mat
	# Timber framing: corner posts + front beams.
	for sx in [-4.5, 4.5]:
		for sz in [-4.0, 4.0]:
			var post := _box(root, Vector3(sx, 2.16, sz), Vector3(0.42, 3.7, 0.42), Color.WHITE)
			post.material_override = timber_mat
	for beam_y in [0.55, 3.85]:
		var beam := _box(root, Vector3(0, beam_y, 4.22), Vector3(9.2, 0.3, 0.18), Color.WHITE)
		beam.material_override = timber_mat
	# Windows: winter houses get interior-mapped front panes + stained
	# gable; others keep warm emissive panes with timber frames.
	if winter != WinterVillageRef.KIND_NONE:
		WinterVillageRef.build_windows(root, timber_mat)
	var win_mat: Material = WV.window_material(true)
	for win in ([] if winter != WinterVillageRef.KIND_NONE else
			[[Vector3(-2.7, 2.3, 4.2), 0.0], [Vector3(2.7, 2.3, 4.2), 0.0],
			[Vector3(-4.72, 2.3, 0), PI / 2.0], [Vector3(4.72, 2.3, 0), PI / 2.0],
			[Vector3(0, 4.6, 4.14), 0.0]]):
		var frame := _box(root, win[0], Vector3(1.15, 1.35, 0.14), Color.WHITE)
		frame.material_override = timber_mat
		frame.rotation.y = win[1]
		var pane := _box(root, win[0] + Basis(Vector3.UP, win[1]) * Vector3(0, 0, 0.05),
			Vector3(0.95, 1.15, 0.1), Color.WHITE)
		pane.material_override = win_mat
		pane.rotation.y = win[1]
	# Roof: two big sloped slabs + ridge beam + chimney.
	var roof_mat: Material
	if winter != WinterVillageRef.KIND_NONE:
		roof_mat = WinterVillageRef.roof_material(roof_color, winter)
	else:
		var std_roof: StandardMaterial3D = \
			WV.shingle_material(roof_color).duplicate()
		std_roof.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		roof_mat = std_roof
	house.roof_mats.append(roof_mat)
	for side in [1.0, -1.0]:
		var slab := _box(root, Vector3(0, 5.05, side * 2.35),
			Vector3(10.2, 0.28, 5.6), Color.WHITE)
		slab.material_override = roof_mat
		slab.rotation.x = side * 0.514
	var ridge := _box(root, Vector3(0, 6.35, 0), Vector3(10.3, 0.35, 0.5), Color.WHITE)
	ridge.material_override = timber_mat
	# NOTE: ridge uses the SHARED timber material — never append it to
	# roof_mats, or the inside-house fade transparent-izes every timber
	# frame in the world (pre-existing bug, fixed Reel2a).
	var chimney := _box(root, Vector3(3.1, 6.1, -1.4), Vector3(0.9, 2.2, 0.9), Color.WHITE)
	chimney.material_override = stone_mat
	# Door on a hinge pivot: 1.25 m wide, 2.3 m tall.
	var pivot := Node3D.new()
	pivot.position = Vector3(-0.65, 0.36, 4.0)
	root.add_child(pivot)
	var door_panel := _box(pivot, Vector3(0.625, 1.15, 0), Vector3(1.25, 2.3, 0.14),
		Color(0.38, 0.24, 0.14))
	door_panel.material_override = _mat(Color(0.38, 0.24, 0.14))
	for strap_y in [0.45, 1.85]:
		var strap := _box(pivot, Vector3(0.625, strap_y, 0.1), Vector3(1.15, 0.14, 0.05),
			Color(0.2, 0.2, 0.22))
		strap.material_override = _mat(Color(0.2, 0.2, 0.22))
	var knob := _sphere(pivot, Vector3(1.08, 1.15, 0.16), 0.09, Color(0.85, 0.65, 0.25))
	knob.material_override = _mat(Color(0.85, 0.65, 0.25))
	WV.chimney_smoke(root, Vector3(3.1, 7.3, -1.4), 1.0)
	house.door_pivot = pivot
	house.door_pos = _house_world(house, Vector3(0, 0, 4.6))
	# Sign above the door.
	var sign_node := Label3D.new()
	sign_node.text = house_name.to_upper()
	sign_node.font_size = 72
	sign_node.pixel_size = 0.0075
	sign_node.modulate = Color(1.0, 0.93, 0.78)
	sign_node.outline_size = 10
	sign_node.outline_modulate = Color(0.15, 0.08, 0.04, 0.9)
	sign_node.position = Vector3(0, 3.15, 4.45)
	root.add_child(sign_node)
	if winter != WinterVillageRef.KIND_NONE:
		WinterVillageRef.build_extras(root, winter)
	_build_house_interior(root, house, house_name)
	# Wall colliders sampled along each wall; door gap left open, the closed
	# door itself blocks via a door collider that deactivates when open.
	var samples: Array = []
	for t in range(-4, 5):
		samples.append(Vector3(t * 1.05, 0, -4.0))
		samples.append(Vector3(-4.5, 0, t * 0.95))
		samples.append(Vector3(4.5, 0, t * 0.95))
		if absf(t * 1.05) > 1.15:
			samples.append(Vector3(t * 1.05, 0, 4.0))
	for s in samples:
		colliders.append({"pos": _house_world(house, s), "radius": 0.52})
	colliders.append({"pos": _house_world(house, Vector3(0, 0, 4.0)),
		"radius": 0.72, "door_house": house})
	houses.append(house)
	return house


func _build_house_interior(root: Node3D, house: Dictionary, house_name: String) -> void:
	# Rug, table + chairs, bed, bookshelf, fireplace with real light, chest.
	_box(root, Vector3(0, 0.44, 0.6), Vector3(4.2, 0.05, 3.2), Color(0.55, 0.18, 0.2))
	var wood := Color(0.42, 0.29, 0.17)
	var dark_wood := Color(0.3, 0.19, 0.11)
	_box(root, Vector3(-1.6, 1.13, 0.4), Vector3(2.4, 0.14, 1.3), wood)
	for lx in [-2.6, -0.6]:
		for lz in [-0.1, 0.9]:
			_box(root, Vector3(lx, 0.74, lz), Vector3(0.16, 0.8, 0.16), dark_wood)
	for chair_pos in [Vector3(-1.6, 0, 1.55), Vector3(-1.6, 0, -0.75),
			Vector3(-3.15, 0, 0.4)]:
		_box(root, chair_pos + Vector3(0, 0.85, 0), Vector3(0.62, 0.1, 0.62), wood)
		_box(root, chair_pos + Vector3(0, 1.35, -0.28), Vector3(0.62, 1.0, 0.1), dark_wood)
		for lx in [-0.24, 0.24]:
			for lz in [-0.24, 0.24]:
				_box(root, chair_pos + Vector3(lx, 0.62, lz), Vector3(0.1, 0.5, 0.1), dark_wood)
	# Bed with blanket + pillow.
	_box(root, Vector3(3.2, 0.62, -3.0), Vector3(1.4, 0.4, 2.1), dark_wood)
	_box(root, Vector3(3.2, 0.92, -3.0), Vector3(1.3, 0.2, 2.0), Color(0.85, 0.82, 0.75))
	_box(root, Vector3(3.2, 1.0, -2.75), Vector3(1.3, 0.14, 1.5), Color(0.25, 0.4, 0.65))
	_box(root, Vector3(3.2, 1.04, -3.8), Vector3(1.1, 0.2, 0.6), Color(0.95, 0.93, 0.88))
	_box(root, Vector3(3.2, 1.15, -4.05), Vector3(1.4, 1.1, 0.18), dark_wood)
	# Bookshelf with coloured books.
	_box(root, Vector3(-4.05, 1.47, -2.2), Vector3(0.55, 2.1, 2.2), dark_wood)
	var book_colors := [Color(0.7, 0.2, 0.2), Color(0.2, 0.4, 0.7), Color(0.25, 0.6, 0.3),
		Color(0.8, 0.6, 0.2), Color(0.5, 0.3, 0.65)]
	for shelf in 3:
		for b in 6:
			_box(root, Vector3(-3.72, 0.85 + shelf * 0.62, -3.05 + b * 0.34),
				Vector3(0.34, 0.62, 0.24), book_colors[(shelf * 6 + b) % 5])
	# Fireplace: stone surround, glowing fire, warm light, mantel.
	_box(root, Vector3(1.8, 1.5, -3.75), Vector3(2.2, 2.6, 0.7), Color(0.45, 0.43, 0.42))
	var fire := _box(root, Vector3(1.8, 0.95, -3.45), Vector3(1.2, 1.0, 0.4), Color.WHITE)
	fire.material_override = _emissive(Color(1.0, 0.45, 0.12), 2.6)
	_box(root, Vector3(1.8, 2.15, -3.6), Vector3(2.5, 0.22, 0.95), wood)
	var fire_light := OmniLight3D.new()
	fire_light.position = Vector3(1.8, 1.5, -2.9)
	fire_light.light_color = Color(1.0, 0.6, 0.3)
	fire_light.light_energy = 1.5
	fire_light.omni_range = 9.0
	root.add_child(fire_light)
	# Chest + sacks + a counter for shops.
	_box(root, Vector3(-3.6, 0.85, 2.9), Vector3(1.3, 0.8, 0.85), dark_wood)
	_box(root, Vector3(-3.6, 1.32, 2.9), Vector3(1.35, 0.22, 0.9), wood)
	_sphere(root, Vector3(3.7, 0.85, 3.0), 0.55, Color(0.62, 0.52, 0.38))
	_sphere(root, Vector3(2.9, 0.75, 3.3), 0.45, Color(0.55, 0.46, 0.34))
	if house_name in ["Tavern", "Blacksmith", "General Store"]:
		_box(root, Vector3(2.2, 1.34, 1.6), Vector3(3.2, 0.16, 1.1), wood)
		_box(root, Vector3(2.2, 0.92, 1.6), Vector3(3.0, 1.0, 0.9), dark_wood)
		for i in 4:
			_sphere(root, Vector3(1.1 + i * 0.75, 1.61, 1.6), 0.19,
				book_colors[i % 5])
	# Interior furniture colliders (world space).
	for local in [Vector3(-1.6, 0, 0.4), Vector3(3.2, 0, -2.6), Vector3(-4.0, 0, -2.2),
			Vector3(1.8, 0, -3.6), Vector3(-3.6, 0, 2.9), Vector3(2.2, 0, 1.6)]:
		colliders.append({"pos": _house_world(house, local), "radius": 0.85})


func _update_houses(delta: float) -> void:
	inside_house = {}
	for house in houses:
		house.door_open = move_toward(house.door_open, house.door_target, delta * 2.2)
		if house.has("door_pivot"):
			house.door_pivot.rotation.y = -house.door_open * 1.85
		var local: Vector3 = Basis(Vector3.UP, -house.rot_y) * (player.position - house.pos)
		var inside: bool = absf(local.x) < 4.3 and absf(local.z) < 3.85
		if inside:
			inside_house = house
		# Fade the roof while the player is inside so the camera can see in.
		var target_alpha := 0.13 if inside else 1.0
		for mat in house.roof_mats:
			if mat is ShaderMaterial:
				# Reel2a snow roof: fade via uniform, same easing.
				var sm := mat as ShaderMaterial
				var cur := float(sm.get_shader_parameter("fade_alpha"))
				sm.set_shader_parameter("fade_alpha", lerpf(cur,
					target_alpha, 1.0 - exp(-7.0 * delta)))
				continue
			var m := mat as StandardMaterial3D
			m.albedo_color.a = lerpf(m.albedo_color.a, target_alpha,
				1.0 - exp(-7.0 * delta))
			# Transparency only while actually fading (opaque = cheaper,
			# no sorting artefacts against sky/clouds).
			var want_alpha := m.albedo_color.a < 0.995
			var want := BaseMaterial3D.TRANSPARENCY_ALPHA if want_alpha else BaseMaterial3D.TRANSPARENCY_DISABLED
			if m.transparency != want:
				m.transparency = want


# ---- Chunk-streamed open world ----------------------------------------------
# 40 m chunks, radius 3 (7x7 loaded). Deterministic per-chunk RNG so the
# world is effectively infinite and consistent when revisited.

func _chunk_of(pos: Vector3) -> Vector2i:
	return BBWorldRef.chunk_of(pos)


func _biome_at(world_pos: Vector3) -> Dictionary:
	return BBWorldRef.biome_at(world_pos)


func _update_chunks(delta: float) -> void:
	# B3 Minecraft-style streaming: circular render radius + 1 sleep
	# ring (terrain silhouette only) + unload beyond. Generation and
	# LOD rebuilds share one measured ms budget per frame and never
	# stack in the same frame (the old code could do both).
	_chunk_budget.begin_frame()
	_chunk_timer -= delta
	if _chunk_timer <= 0.0:
		_chunk_timer = 0.35
		var centre := _chunk_of(player.position)
		_chunk_queue.clear()
		var r := render_chunks + 1
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				var coord := centre + Vector2i(dx, dz)
				if not chunks.has(coord) and PerfRef.chunk_wanted(
						coord, centre, render_chunks):
					_chunk_queue.append(coord)
		# Nearest first, biased toward where the camera faces so the
		# visible edge fills before the edge behind the player.
		var fwd := Vector2(-sin(cam_yaw), -cos(cam_yaw))
		_chunk_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			var da := Vector2(a - centre)
			var db := Vector2(b - centre)
			return da.length() - da.normalized().dot(fwd) * 0.6 \
				< db.length() - db.normalized().dot(fwd) * 0.6)
		for coord in chunks.keys():
			var sleeping := PerfRef.chunk_sleeping(coord, centre,
				render_chunks)
			var wanted := PerfRef.chunk_wanted(coord, centre,
				render_chunks)
			if not wanted and not sleeping:
				chunks[coord].node.queue_free()
				chunks.erase(coord)
				chunk_stats.unloaded += 1
			elif bool(chunks[coord].get("sleeping", false)) != sleeping:
				_set_chunk_sleeping(coord, sleeping)
	# LOD refresh queue (time-sliced, budget-shared with generation).
	_lod_timer -= delta
	if _lod_timer <= 0.0:
		_lod_timer = 0.5
		var pc := _chunk_of(player.position)
		for coord in chunks:
			if bool(chunks[coord].get("sleeping", false)):
				continue
			var want := PerfRef.lod_for_ring(
				PerfRef.chunk_ring(coord, pc))
			if chunks[coord].get("lod", -1) != want \
					and not coord in _lod_queue:
				_lod_queue.append(coord)
	var built := 0
	while not _chunk_queue.is_empty() and built < 2:
		if not _chunk_budget.can_afford():
			_chunk_budget.note_deferred()
			break
		var coord: Vector2i = _chunk_queue[0]
		if chunks.has(coord):
			_chunk_queue.pop_front()
			continue
		var t0 := Time.get_ticks_usec()
		_chunk_queue.pop_front()
		_generate_chunk(coord)
		_chunk_budget.record((Time.get_ticks_usec() - t0) / 1000.0)
		chunk_stats.gen_ms_ema = _chunk_budget.ema_ms
		built += 1
	if built == 0 and not _lod_queue.is_empty() \
			and _chunk_budget.can_afford():
		var lc: Vector2i = _lod_queue.pop_front()
		if chunks.has(lc) and not bool(chunks[lc].get("sleeping", false)):
			var pc2 := _chunk_of(player.position)
			var want2 := PerfRef.lod_for_ring(PerfRef.chunk_ring(lc, pc2))
			if chunks[lc].get("lod", -1) != want2:
				var t1 := Time.get_ticks_usec()
				var old = chunks[lc].get("terrain")
				if old and is_instance_valid(old):
					# Hide before queue_free: the replacement is added
					# this frame, queue_free lands next frame, and the
					# overlap frame double-draws the chunk (z-fight flash).
					old.visible = false
					old.queue_free()
				var mi := Terrain.build_chunk(lc, want2)
				mi.position -= chunks[lc].node.position
				chunks[lc].node.add_child(mi)
				chunks[lc].terrain = mi
				var old_detail = chunks[lc].get("detail")
				if old_detail and is_instance_valid(old_detail):
					old_detail.visible = false
					old_detail.queue_free()
				var detail2 := Terrain.build_ground_detail(lc, want2)
				detail2.position -= chunks[lc].node.position
				if PerfRef.scatter_layers(want2).detail:
					chunks[lc].node.add_child(detail2)
				chunks[lc].detail = detail2
				chunks[lc].lod = want2
				chunk_stats.lod_rebuilds += 1
				_chunk_budget.record(
					(Time.get_ticks_usec() - t1) / 1000.0)
	# Random tick (Minecraft analogue): sample a few loaded chunks at
	# 2 Hz for ambient rolls instead of touching every chunk/system.
	_random_tick_timer -= delta
	if _random_tick_timer <= 0.0:
		_random_tick_timer = 0.5
		var sampled := PerfRef.random_tick_sample(
			chunks.keys(), 8, _random_tick_rng)
		chunk_stats.random_ticks += sampled.size()
		if particle_density > 0.05:
			for coord in sampled:
				if _random_tick_rng.randf() < 0.18 \
						and not bool(chunks[coord].get("sleeping", false)):
					var c: Vector3 = chunks[coord].node.position
					if c.distance_to(player.position) < 65.0:
						_burst(c + Vector3(
							_random_tick_rng.randf_range(-14, 14),
							2.2, _random_tick_rng.randf_range(-14, 14)),
							Color(0.55, 0.8, 0.4))


## Sleep ring: terrain stays as horizon silhouette; scatter, detail
## and ruins hide (draws + shadow pass), colliders already only query
## the 3x3 around an actor, and no LOD rebuilds run while asleep.
func _set_chunk_sleeping(coord: Vector2i, sleeping: bool) -> void:
	var chunk: Dictionary = chunks[coord]
	chunk.sleeping = sleeping
	var scatter = chunk.get("scatter_root")
	if scatter and is_instance_valid(scatter):
		scatter.visible = not sleeping
	var detail = chunk.get("detail")
	if detail and is_instance_valid(detail) and detail.get_parent():
		detail.visible = not sleeping
	var n := 0
	for c in chunks:
		if bool(chunks[c].get("sleeping", false)):
			n += 1
	chunk_stats.sleeping = n


func _multimesh(parent: Node, mesh: Mesh, transforms: Array,
		vis_range: float = 0.0, cast_shadow: bool = true,
		chunk_aabb: bool = false) -> void:
	BBActorRef.multimesh(parent, mesh, transforms, vis_range,
			cast_shadow, chunk_aabb)


## True inside an authored floor zone (floors 2/3 pads at 700/1400 on +X):
## chunk scatter/spawns stay out so the zone theme owns the ground.
func _in_floor_zone(pos: Vector3, radius := 74.0) -> bool:
	return BBWorldRef.in_floor_zone(pos, radius)


func _generate_chunk(coord: Vector2i) -> void:
	var centre := Vector3((coord.x + 0.5) * CHUNK_SIZE, 0, (coord.y + 0.5) * CHUNK_SIZE)
	var root := Node3D.new()
	root.position = centre
	add_child(root)
	var scatter_root := Node3D.new()
	scatter_root.name = "Scatter"
	root.add_child(scatter_root)
	var chunk := {"node": root, "colliders": [], "sleeping": false,
		"scatter_root": scatter_root}
	chunks[coord] = chunk
	chunk_stats.generated += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(coord) * 2654435761 % 2147483647
	var biome := _biome_at(centre)
	var pc := _chunk_of(player.position)
	var lod := PerfRef.lod_for_ring(PerfRef.chunk_ring(coord, pc))
	var layers := PerfRef.scatter_layers(lod)
	var terrain_mi := Terrain.build_chunk(coord, lod)
	terrain_mi.position -= centre
	root.add_child(terrain_mi)
	chunk.terrain = terrain_mi
	chunk.lod = lod
	var detail := Terrain.build_ground_detail(coord, lod)
	detail.position -= centre
	if layers.detail and not _in_floor_zone(centre):
		root.add_child(detail)
	chunk.detail = detail
	var dist_town := centre.length()
	var tree_local: Array = []
	var tree_world: Array = []
	var rock_tf: Array = []
	var tuft_tf: Array = []
	var flower_tf: Array = []
	# Slope-aware scatter on terrain height (pads/roads/river excluded).
	if centre.length() > 78.0 and not _in_floor_zone(centre):
		var pts := Terrain.chunk_scatter_points(coord, rng)
		for wp in pts.trees:
			tree_local.append(wp - centre)
			tree_world.append(wp)
			chunk.colliders.append({"pos": wp, "radius": 0.55})
		for wp in (pts.rocks if layers.rock else []):
			var lp2: Vector3 = wp - centre + Vector3(0, 0.25, 0)
			var rs := rng.randf_range(0.5, 1.6)
			rock_tf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(rs, rs * 0.7, rs)), lp2))
			chunk.colliders.append({"pos": wp, "radius": 0.9 * rs,
				"top": wp.y + 0.25 + 0.63 * rs})
		for wp in (pts.tufts if layers.tuft else []):
			var gs := rng.randf_range(0.7, 1.6) * Terrain.SA.scale_factor(
				Terrain.aspect_lushness_at(wp.x, wp.z), 0.28)
			tuft_tf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * gs), wp - centre + Vector3(0, 0.32, 0)))
		for wp in (pts.flowers if layers.flower else []):
			flower_tf.append(Transform3D(Basis.IDENTITY.scaled(
				Vector3.ONE * 0.16 * Terrain.SA.scale_factor(
					Terrain.aspect_lushness_at(wp.x, wp.z), 0.25)),
				wp - centre + Vector3(0, 0.42, 0)))
	# B3 compact scatter storage: 5 floats/tree in a PackedFloat32Array
	# (20 B/instance) kept on the chunk instead of Transform3D dicts.
	var packed_items: Array = []
	for lp3 in tree_local:
		packed_items.append([lp3, 0.0, 1.0])
	chunk.scatter_packed = PerfRef.pack_scatter(packed_items)
	# Umbrella-pad unique trees (reel style), merged 1 draw/chunk.
	if layers.canopy:
		UniqueTreesRef.build_chunk_forest(scatter_root, tree_local, tree_world)
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 0.9
	rock_mesh.height = 1.8
	rock_mesh.radial_segments = 7
	rock_mesh.rings = 4
	rock_mesh.material = WV.rock_material()
	_multimesh(scatter_root, rock_mesh, rock_tf,
		PerfRef.scatter_vis_range("rock"), false, true)
	var tuft_mesh := CylinderMesh.new()
	tuft_mesh.top_radius = 0.02
	tuft_mesh.bottom_radius = 0.3
	tuft_mesh.height = 0.8
	tuft_mesh.radial_segments = 5
	tuft_mesh.material = WV.leaf_material(biome.tree.lightened(0.08))
	_multimesh(scatter_root, tuft_mesh, tuft_tf,
		PerfRef.scatter_vis_range("tuft"), false, true)
	var flower_mesh := SphereMesh.new()
	flower_mesh.radius = 1.0
	flower_mesh.height = 2.0
	flower_mesh.radial_segments = 6
	flower_mesh.rings = 3
	flower_mesh.material = _emissive(Color(0.95, 0.6, 0.8), 0.7)
	_multimesh(scatter_root, flower_mesh, flower_tf,
		PerfRef.scatter_vis_range("flower"), false, true)
	# Occasional ruins / crystal landmark.
	var roll := rng.randf()
	if roll < 0.14:
		for i in rng.randi_range(2, 4):
			var lp := Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-12, 12))
			lp.y = Terrain.height(centre.x + lp.x, centre.z + lp.z)
			var h := rng.randf_range(2.5, 5.5)
			_box(scatter_root, lp + Vector3(0, h / 2.0, 0), Vector3(1.1, h, 1.1),
				Color(0.55, 0.53, 0.5))
			chunk.colliders.append({"pos": centre + lp, "radius": 0.85})
	elif roll < 0.26:
		var lp := Vector3(rng.randf_range(-12, 12), 1.3, rng.randf_range(-12, 12))
		lp.y = Terrain.height(centre.x + lp.x, centre.z + lp.z) + 1.3
		var crystal := _sphere(scatter_root, lp, 1.0, Color.WHITE)
		crystal.scale = Vector3(0.55, 1.7, 0.55)
		crystal.rotation.z = 0.35
		crystal.material_override = _emissive(Color(0.4, 0.85, 1.0), 1.8)
		chunk.colliders.append({"pos": centre + Vector3(lp.x, 0, lp.z), "radius": 0.8})
	if dist_town > 90.0 and not _in_floor_zone(centre) and rng.randf() < 0.22 and not _village_anchor_near(centre, 30.0):
		for gi in rng.randi_range(2, 3):
			_spawn_goblin(centre + Vector3(rng.randf_range(-9, 9), 0,
				rng.randf_range(-9, 9)))
	# Animals roam the wilds (capped; despawn when far).
	if dist_town > 70.0 and not _in_floor_zone(centre) and animals.size() < 14 and rng.randf() < 0.5:
		var data: Dictionary = ANIMAL_DATA[rng.randi_range(0, ANIMAL_DATA.size() - 1)]
		_spawn_animal(data, centre + Vector3(rng.randf_range(-12, 12),
			9.0 if data.get("bird", false) else 0.0, rng.randf_range(-12, 12)))
	# Wild enemies in the open world (capped, despawn when far; villages safe).
	if dist_town > 105.0 and not _in_floor_zone(centre) and not _village_anchor_near(centre, 25.0) and rng.randf() < 0.6:
		var wild := 0
		for e in enemies:
			if e.get("wild", false):
				wild += 1
		if wild < wild_enemy_cap:
			var stat_mult := 1.0 + dist_town / 900.0 + float(floor_num - 1) * 0.35
			_spawn_enemy(false, centre + Vector3(rng.randf_range(-10, 10), 0,
				rng.randf_range(-10, 10)), stat_mult, true)

# ---- Floors / progression ---------------------------------------------------
var bosses_defeated := {}

func _floor_palette(n: int) -> Dictionary:
	return BBWorldRef.floor_palette(n)


func _build_floor_zone(n: int) -> Dictionary:
	if floor_zones.has(n):
		return floor_zones[n]
	var centre := Vector3(FLOOR_OFFSET * float(n - 1), 0, 0)
	var palette := _floor_palette(n)
	var root := Node3D.new()
	root.position = centre
	add_child(root)
	# Terrain pad at floor offset is flat y=0.
	_box(root, Vector3(0, 0.03, -8), Vector3(5, 0.06, 92), Color(0.42, 0.34, 0.23))
	# Lane W1: floors 2-8 get authored dressing (floor_zones.gd; Floor 8
	# Starfall Observatory is a preview) instead of the generic scatter below.
	var authored := n in [2, 3, 4, 5, 6, 7, 8]
	# Trees / rocks / crystals dressing.
	var rng := RandomNumberGenerator.new()
	rng.seed = 9000 + n * 777
	var trunk_tf: Array = []
	var canopy_tf: Array = []
	for i in (0 if authored else 46):
		var a := rng.randf() * TAU
		var r := rng.randf_range(14.0, 56.0)
		var lp := Vector3(cos(a) * r, 0, sin(a) * r)
		if absf(lp.x) < 6.0:
			continue
		var s := rng.randf_range(1.4, 2.4)
		trunk_tf.append(Transform3D(Basis.IDENTITY.scaled(Vector3(s, s, s)),
			lp + Vector3(0, 1.1 * s, 0)))
		canopy_tf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU)
			.scaled(Vector3(s, s * 1.25, s)), lp + Vector3(0, 3.3 * s, 0)))
		colliders.append({"pos": centre + lp, "radius": 0.55})
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.16
	trunk_mesh.bottom_radius = 0.26
	trunk_mesh.height = 2.2
	trunk_mesh.radial_segments = 6
	trunk_mesh.material = _mat(Color(0.3, 0.2, 0.13))
	_multimesh(root, trunk_mesh, trunk_tf)
	var canopy_mesh := SphereMesh.new()
	canopy_mesh.radius = 1.55
	canopy_mesh.height = 3.1
	canopy_mesh.radial_segments = 8
	canopy_mesh.rings = 5
	canopy_mesh.material = _mat(palette.tree)
	_multimesh(root, canopy_mesh, canopy_tf)
	for i in (0 if authored else 8):
		var a := rng.randf() * TAU
		var lp := Vector3(cos(a) * rng.randf_range(18, 52), 1.2, sin(a) * rng.randf_range(18, 52))
		var crystal := _sphere(root, lp, 1.0, Color.WHITE)
		crystal.scale = Vector3(0.5, 1.8, 0.5)
		crystal.rotation.z = rng.randf_range(-0.4, 0.4)
		crystal.material_override = _emissive(Color(0.45, 0.8, 1.0), 1.6)
	# Two enterable houses + gate + return portal.
	var house_names := {2: ["Canyon Rest Lodge", "Acacia Rest House"],
		3: ["Lookout Cabin", "Frostreach Shelter"],
		4: ["Fernshade Lodge", "Vinebridge Rest House"],
		5: ["Cinderwatch Lodge", "Caldera Rest House"],
		6: ["Galehaven Lodge", "Skyreef Rest House"],
		7: ["Cantor's Landing Lodge", "Tidekeeper's Rest House"],
		8: ["Lensfall Lodge", "Observatory Rest House"]}
	var hn: Array = house_names.get(n, ["House", "Rest House"])
	_build_house(hn[0], centre + Vector3(-18, 0, 26), 0.6,
		Color(0.78, 0.68, 0.54), palette.tree.darkened(0.25))
	_build_house(hn[1], centre + Vector3(18, 0, 26), -0.6,
		Color(0.72, 0.64, 0.5), Color(0.4, 0.22, 0.18))
	if authored:
		var dressing: Dictionary = FloorZonesRef.build_dressing(root, n, centre)
		colliders.append_array(dressing.get("colliders", []))
	var gate_pos := centre + Vector3(0, 0, -50)
	_box(root, Vector3(-3.4, 3.2, -50), Vector3(1.2, 6.4, 1.2), Color(0.42, 0.42, 0.48))
	_box(root, Vector3(3.4, 3.2, -50), Vector3(1.2, 6.4, 1.2), Color(0.42, 0.42, 0.48))
	_box(root, Vector3(0, 6.8, -50), Vector3(8.0, 1.0, 1.2), Color(0.38, 0.38, 0.44))
	colliders.append({"pos": gate_pos + Vector3(-3.4, 0, 0), "radius": 0.8})
	colliders.append({"pos": gate_pos + Vector3(3.4, 0, 0), "radius": 0.8})
	var portal := _box(root, Vector3(0, 3.0, -50), Vector3(5.6, 6.0, 0.25),
		Color(0.5, 0.18, 0.16, 0.4))
	(portal.material_override as StandardMaterial3D).transparency = \
		BaseMaterial3D.TRANSPARENCY_ALPHA
	(portal.material_override as StandardMaterial3D).shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED
	var sign_node := Label3D.new()
	sign_node.text = ("GATE TO FLOOR %d\nDefeat %s to open" % [n + 1,
		FloorZonesRef.boss_def(n).name]) if n in [2, 3, 4, 5, 6, 7, 8] else \
		"GATE TO FLOOR %d\nDefeat the Floor Boss to open" % (n + 1)
	sign_node.font_size = 64
	sign_node.pixel_size = 0.01
	sign_node.modulate = Color(1.0, 0.92, 0.75)
	sign_node.outline_size = 10
	sign_node.outline_modulate = Color(0, 0, 0, 0.75)
	sign_node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_node.position = Vector3(0, 8.6, -50)
	root.add_child(sign_node)
	# Return portal to town.
	var ret := _box(root, Vector3(10, 2.2, 38), Vector3(3.2, 4.4, 0.25),
		Color(0.3, 0.8, 0.55, 0.45))
	(ret.material_override as StandardMaterial3D).transparency = \
		BaseMaterial3D.TRANSPARENCY_ALPHA
	(ret.material_override as StandardMaterial3D).shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED
	var ret_sign := Label3D.new()
	ret_sign.text = "RETURN TO FLOOR %d" % (n - 1)
	ret_sign.font_size = 56
	ret_sign.pixel_size = 0.009
	ret_sign.modulate = Color(0.85, 1.0, 0.9)
	ret_sign.outline_size = 8
	ret_sign.outline_modulate = Color(0, 0, 0, 0.75)
	ret_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	ret_sign.position = Vector3(10, 5.2, 38)
	root.add_child(ret_sign)
	# Round 4: edge rails + Labyrinth Tower for this floor zone too.
	BBFloorThemesRef.build_guard_rails(root, Vector3.ZERO, 62.0,
		{"gaps": [[PI * 0.5 - 0.12, PI * 0.5 + 0.12]],
		"ground_y": 0.0})
	var ftower_pos := Vector3(26, 0, -42)
	var ftower: Dictionary = BBFloorThemesRef.build_labyrinth_tower(
		self, centre + ftower_pos, {"floor": n, "scale": 0.7})
	colliders.append_array(ftower.get("colliders", []))
	colliders.append({"pos": centre + ftower_pos, "radius": 6.5})
	var zone := {"center": centre, "portal_pos": gate_pos, "portal_node": portal,
		"return_pos": centre + Vector3(10, 0, 38), "spawn_pos": centre + Vector3(0, 0, 34),
		"tower_door_pos": centre + ftower_pos + Vector3(0, 0, 7.6)}
	floor_zones[n] = zone
	return zone


func _clear_enemies() -> void:
	var keep: Array = []
	for e in enemies:
		if e.has("villain") and not e.get("floor_boss", false):
			keep.append(e)
			continue
		if is_instance_valid(e.node):
			e.node.queue_free()
		if e.has("bar_root") and is_instance_valid(e.bar_root):
			e.bar_root.queue_free()
	enemies = keep
	locked_target = {}


func _enter_floor(n: int) -> void:
	# Boot streaming: never carry floor-1 dressing/enemy steps
	# across a portal transit (teleport-rush edge case).
	_flush_deferred_world()
	_lava_state = {}
	if _lava_telegraph and is_instance_valid(_lava_telegraph):
		_lava_telegraph.queue_free()
	_lava_telegraph = null
	_wind_state = {}
	_wind_warn_lane = ""
	if _wind_telegraph and is_instance_valid(_wind_telegraph):
		_wind_telegraph.queue_free()
	_wind_telegraph = null
	_flood_state = {}
	_flood_step = {}
	_flood_warn_zone = ""
	_flood_water_nodes = {}
	if _flood_telegraph and is_instance_valid(_flood_telegraph):
		_flood_telegraph.queue_free()
	_flood_telegraph = null
	# Portal transit auto-dismisses the VICTORY battle-results panel
	# (and any menu page): it pauses the tree and covered the new
	# floor's vista after transit (QA Floor 2/3 shots).
	if menu_screen:
		_close_main_menu()
	floor_num = n
	_clear_enemies()
	var zone := _build_floor_zone(n) if n > 1 else {}
	var spawn: Vector3 = Vector3(0, 0, 27) if n == 1 else zone.spawn_pos
	player.position = spawn
	player.rotation.y = PI
	cam_yaw = 0.0
	cam_pitch = 0.32
	cam_pos = Vector3.ZERO
	move_velocity = Vector3.ZERO
	portal_open = bosses_defeated.get(n, false)
	if n == 1:
		portal_pos = Vector3(0, 0, -66)
		if portal_node:
			_set_portal_visual(portal_node, portal_open)
		for i in 10:
			_spawn_enemy(false)
	else:
		portal_pos = zone.portal_pos
		_set_portal_visual(zone.portal_node, portal_open)
		# Lane W1 fauna restock per species (floors 2-8): animals despawn
		# >150 m and quest kills thin the herds, so top each species back
		# up to its plan count on entry — never duplicate a full herd.
		if n in [2, 3, 4, 5, 6, 7, 8]:
			var live_counts := {}
			for animal in animals:
				var sid := str(animal.data.get("id", ""))
				if sid != "":
					live_counts[sid] = int(live_counts.get(sid, 0)) + 1
			var spawned_counts := {}
			for spec in FloorZonesRef.fauna_plan(n, zone.center):
				var sid2 := str(spec.data.id)
				var have := int(live_counts.get(sid2, 0)) \
					+ int(spawned_counts.get(sid2, 0))
				var target := int(FloorZonesRef.fauna_targets(n).get(sid2, 0))
				if have < target:
					_spawn_animal(spec.data, spec.pos)
					spawned_counts[sid2] = int(spawned_counts.get(sid2, 0)) + 1
		var mult := 1.0 + float(n - 1) * 0.55
		for i in FloorZonesRef.SKELETON_SPAWNS_PER_ENTRY:
			var a := randf() * TAU
			_spawn_enemy(false, zone.center + Vector3(cos(a) * randf_range(16, 44), 0,
				sin(a) * randf_range(16, 44) - 8.0), mult, false)
	# Mini-bosses (quest + bounty targets) re-crown themselves on floor
	# re-entry if they fell before the quest was taken, so objectives can
	# never soft-lock. Live ones are kept by _clear_enemies: no duplicates.
	for spec in ContentPackRef.mini_boss_spawn_plan():
		if int(spec.floor) != n:
			continue
		var live := false
		for e in enemies:
			if e.has("villain") and str(e.villain.id) == str(spec.data.id):
				live = true
				break
		if not live:
			_spawn_villain(spec.data, spec.pos)
	# Floor-zone mini-bosses (Floor 4: Orun; Floor 5: Vorath;
	# Floor 6: Vey; Floor 7: Thren; Floor 8: Cael) — re-crown
	# rule as content-pack mini-bosses, no duplicates while live.
	for spec in FloorZonesRef.mini_boss_plan(n):
		var live2 := false
		for e in enemies:
			if e.has("villain") and str(e.villain.id) == str(spec.data.id):
				live2 = true
				break
		if not live2:
			_spawn_villain(spec.data, spec.pos)
	if not portal_open:
		var boss_pos: Vector3 = Vector3(0, 0, -60) if n == 1 else zone.center + Vector3(0, 0, -42)
		if n in [2, 3, 4, 5, 6, 7, 8]:
			# Named Floor Boss (villain-shaped, tagged floor_boss so its
			# death opens the portal — see _kill_enemy).
			var fboss := _spawn_villain(FloorZonesRef.boss_def(n), boss_pos)
			fboss["floor_boss"] = true
			fboss["home"] = boss_pos
		else:
			_spawn_enemy(true, boss_pos, 1.0 + float(n - 1) * 0.6, false)
	_update_objective()
	_update_hud()
	var theme: Dictionary = BBFloorThemesRef.theme_for_floor(n)
	_show_message("Floor %d — %s. %s %s" % [n, theme.name, theme.epithet,
		"Gate is open: press E at the portal to advance." if portal_open
		else _objective_text])
	_chat_system("Floor %d theme: %s (%s) · %s" % [n, theme.name,
		theme.status, theme.climate.notes])
	_burst(player.position + Vector3(0, 1.6, 0), Color(0.5, 0.85, 1.0))


## Floor 5 lava hazard: telegraphed burn. Stepping into the Magma
## Mirror / a lava channel starts the warning phase (orange ring
## shrinking onto the player + message, NO damage for
## LAVA_WARN_SEC); staying in burns in escalating ticks via
## _hurt_player (armour/survival/death flow all apply, knockback
## pushes toward the nearest shore). Basalt stepping-stones and
## channel slabs are safe (floor_zones.LAVA_SAFE_PATHS), and a jump
## (airborne above the surface) clears the burn — hop the stones.
func _update_lava_hazard(delta: float) -> void:
	_lava_near_msg_cd = maxf(0.0, _lava_near_msg_cd - delta)
	if floor_num != 5 or dead or not player:
		return
	var centre: Vector3 = floor_zones.get(5, {}).get("center",
		FloorZonesRef.FLOOR5_CENTRE)
	var at: Dictionary = FloorZonesRef.lava_state_at(player.position,
		centre)
	var airborne := not grounded and player.position.y > 0.55
	var in_lava := bool(at.in_lava) and not airborne
	var prev_phase := str(_lava_state.get("phase", "safe"))
	_lava_state = FloorZonesRef.lava_step(_lava_state, in_lava, delta)
	var phase := str(_lava_state.phase)
	if phase == "safe":
		if _lava_telegraph and is_instance_valid(_lava_telegraph):
			_lava_telegraph.finish()
			_lava_telegraph = null
		if bool(at.near_lava) and _lava_near_msg_cd <= 0.0 \
				and prev_phase == "safe":
			_lava_near_msg_cd = 6.0
			_show_message("Molten ground ahead — cross on the pale basalt stones.")
		return
	# Warning / burning: telegraph ring rides the player, shrinking
	# through the grace period, then held red while burning.
	if not (_lava_telegraph and is_instance_valid(_lava_telegraph)):
		_lava_telegraph = EnemyAIRef.telegraph(self,
			player.position + Vector3(0, 0.05, 0), 1.7,
			Color(1.0, 0.45, 0.10))
	_lava_telegraph.position = player.position + Vector3(0, 0.05, 0)
	if phase == "warning":
		_lava_telegraph.set_progress(clampf(
			float(_lava_state.timer) / FloorZonesRef.LAVA_WARN_SEC,
			0.0, 1.0))
		if bool(_lava_state.get("entered", false)):
			_show_message("The ground is molten — move to basalt!")
			_play_sfx("hurt", 0.7)
	else:
		_lava_telegraph.set_progress(1.0)
		hurt_flash_alpha = maxf(hurt_flash_alpha, 0.30)
	var damage := float(_lava_state.get("damage", 0.0))
	if damage > 0.0:
		var push: Vector3 = at.get("push_dir", Vector3.ZERO)
		if push.length() < 0.1:
			push = Vector3(1, 0, 0)
		_hurt_player(damage, push, "lava")


## Floor 6 wind hazard: telegraphed gust lanes. Standing in a lane
## during its warning phase shows a cyan ring closing on the player
## + message (NO push for WIND_WARN_SEC); the gust then shoves the
## player along the lane direction (peak beats a run, not a
## sprint). Bracing (blocking) cuts the shove to WIND_BRACE_MULT,
## airborne catches WIND_AIR_MULT, lee-stone shelters negate it,
## and fighting the gust drains stamina. Lanes blow toward the
## gate road, never the edge (floor_zones.validate proves it).
func _update_wind_hazard(delta: float) -> void:
	_wind_near_msg_cd = maxf(0.0, _wind_near_msg_cd - delta)
	if floor_num != 6 or dead or not player:
		return
	var centre: Vector3 = floor_zones.get(6, {}).get("center",
		FloorZonesRef.FLOOR6_CENTRE)
	var at: Dictionary = FloorZonesRef.wind_state_at(player.position,
		elapsed, centre)
	_wind_state = at
	if not bool(at.in_lane) or bool(at.sheltered):
		if _wind_telegraph and is_instance_valid(_wind_telegraph):
			_wind_telegraph.finish()
			_wind_telegraph = null
		_wind_warn_lane = ""
		if bool(at.near_lane) and _wind_near_msg_cd <= 0.0:
			_wind_near_msg_cd = 6.0
			_show_message("Gust lane ahead — cross on the calm, shelter at the lee stone.")
		return
	var phase := str(at.phase)
	if phase == "calm":
		if _wind_telegraph and is_instance_valid(_wind_telegraph):
			_wind_telegraph.finish()
			_wind_telegraph = null
		_wind_warn_lane = ""
		return
	# Warning / gust: telegraph ring rides the player, closing
	# through the grace period, then held while the gust blows.
	if not (_wind_telegraph and is_instance_valid(_wind_telegraph)):
		_wind_telegraph = EnemyAIRef.telegraph(self,
			player.position + Vector3(0, 0.05, 0), 1.9,
			Color(0.45, 0.95, 1.0))
	_wind_telegraph.position = player.position + Vector3(0, 0.05, 0)
	if phase == "warning":
		_wind_telegraph.set_progress(clampf(
			float(at.warn_progress), 0.0, 1.0))
		if _wind_warn_lane != str(at.lane_id):
			_wind_warn_lane = str(at.lane_id)
			_show_message("Gust incoming — shelter at the lee stone or brace [Ctrl]!")
			_play_sfx("hurt", 0.5)
		return
	_wind_telegraph.set_progress(1.0)
	var push_speed := float(at.push_speed)
	if push_speed <= 0.0:
		return
	var mult := 1.0
	if blocking:
		mult = FloorZonesRef.WIND_BRACE_MULT
	elif not grounded:
		mult = FloorZonesRef.WIND_AIR_MULT
	var dir: Vector3 = at.dir
	player.position += dir * push_speed * mult * delta
	if not blocking:
		stamina = maxf(0.0, stamina - 6.0 * float(at.strength01)
			* delta)
		_vfx_particles(player.position + Vector3(0, 1.0, 0),
			Color(0.65, 0.97, 1.0), "res://assets/vfx/light_01.png",
			4, 1.4, 0.3, 50.0, dir, Vector3.ZERO, 0.4)


## Floor 7 flood/tide hazard: telegraphed rising water. The nave,
## lagoon and north tide channel flood on a staggered cycle
## (floor_zones.FLOOD_ZONES): the warning phase raises the water
## disc and shows an aqua ring + message with NO damage; the
## flood phase drags the player toward the nearest dry ground
## and drowning ticks escalate via _hurt_player. Safe pews, the
## nave aisle, lagoon pearl stones and the causeway negate it,
## bracing cuts the current, and a jump clears the water.
func _update_flood_hazard(delta: float) -> void:
	_flood_near_msg_cd = maxf(0.0, _flood_near_msg_cd - delta)
	if floor_num != 7 or dead or not player:
		return
	# Rising-water visuals: one named disc per zone, height and
	# opacity follow the deterministic tide cycle.
	if _flood_water_nodes.is_empty():
		for zone in FloorZonesRef.FLOOD_ZONES:
			var node := find_child("FloodWater_" + str(zone.id),
				true, false)
			if node:
				_flood_water_nodes[str(zone.id)] = node
	for zone in FloorZonesRef.FLOOD_ZONES:
		var water: Node3D = _flood_water_nodes.get(str(zone.id))
		if not (water and is_instance_valid(water)):
			continue
		var cycle: Dictionary = FloorZonesRef.flood_cycle(elapsed,
			float(zone.offset))
		var level := float(cycle.level01)
		water.position.y = 0.20 + level * 0.62
		var mat := (water as MeshInstance3D).mesh.material \
			as StandardMaterial3D
		if mat:
			var col := mat.albedo_color
			col.a = 0.22 + level * 0.45
			mat.albedo_color = col
	var centre: Vector3 = floor_zones.get(7, {}).get("center",
		FloorZonesRef.FLOOR7_CENTRE)
	var at: Dictionary = FloorZonesRef.flood_state_at(player.position,
		elapsed, centre)
	_flood_state = at
	var airborne := not grounded and player.position.y > 0.55
	var flooding := bool(at.flooding) and not airborne
	_flood_step = FloorZonesRef.flood_step(_flood_step, flooding, delta)
	if not bool(at.in_zone) or bool(at.on_safe_path):
		if _flood_telegraph and is_instance_valid(_flood_telegraph):
			_flood_telegraph.finish()
			_flood_telegraph = null
		_flood_warn_zone = ""
		if bool(at.near_zone) and _flood_near_msg_cd <= 0.0:
			_flood_near_msg_cd = 6.0
			_show_message("Flood water ahead — cross on the pews, pearl stones or causeway.")
		return
	var phase := str(at.phase)
	if phase == "calm" or phase == "recede":
		if _flood_telegraph and is_instance_valid(_flood_telegraph):
			_flood_telegraph.finish()
			_flood_telegraph = null
		_flood_warn_zone = ""
		return
	# Warning / flood: telegraph ring rides the player, closing
	# through the rising-water grace, then held while it floods.
	if not (_flood_telegraph and is_instance_valid(_flood_telegraph)):
		_flood_telegraph = EnemyAIRef.telegraph(self,
			player.position + Vector3(0, 0.05, 0), 1.9,
			Color(0.35, 0.95, 0.90))
	_flood_telegraph.position = player.position + Vector3(0, 0.05, 0)
	if phase == "warning":
		_flood_telegraph.set_progress(clampf(
			float(at.warn_progress), 0.0, 1.0))
		if _flood_warn_zone != str(at.zone_id):
			_flood_warn_zone = str(at.zone_id)
			_show_message("Tide rising — get onto a pew or the causeway!")
			_play_sfx("hurt", 0.5)
		return
	if str(_flood_step.phase) == "grace":
		_flood_telegraph.set_progress(clampf(
			float(_flood_step.timer) / FloorZonesRef.FLOOD_GRACE_SEC,
			0.0, 1.0))
	else:
		_flood_telegraph.set_progress(1.0)
		hurt_flash_alpha = maxf(hurt_flash_alpha, 0.26)
	if bool(_flood_step.get("entered", false)):
		_show_message("The flood takes hold — swim for a pew!")
	var push: Vector3 = at.get("push_dir", Vector3.ZERO)
	if push.length() < 0.1:
		push = Vector3(1, 0, 0)
	if not airborne:
		var mult := 0.4 if blocking else 1.0
		player.position += push \
			* FloorZonesRef.FLOOD_CURRENT_SPEED * mult * delta
		if not blocking:
			stamina = maxf(0.0, stamina - 8.0 * delta)
	var damage := float(_flood_step.get("damage", 0.0))
	if damage > 0.0:
		_hurt_player(damage, push, "flood")


func _set_portal_visual(node: MeshInstance3D, open: bool) -> void:
	BBActorRef.set_portal_visual(node, open)


func _update_objective() -> void:
	# SINGLE SOURCE for objective banner + quest tracker + compass.
	# Onboarding is a Floor 1 objective; a rusher on Floor 2/3 gets the
	# floor quest chain instead of a blacksmith marker 700 m away.
	if floor_num == 1 and _onboard_stage == 0:
		_objective_title = "First Steps"
		_objective_text = "Talk to the blacksmith at the anvil [E]"
		_objective_pos = BLACKSMITH_POS
		return
	if floor_num == 1 and _onboard_stage == 1:
		_objective_title = "First Steps"
		_objective_text = "Defeat starter skeletons in the town field (%d/3)" % _onboard_kills
		_objective_pos = Vector3(0, 0, -24)
		return
	if portal_open:
		_objective_title = "Floor %d" % floor_num
		_objective_text = "Enter the gate to Floor %d [E]" % (floor_num + 1)
		_objective_pos = portal_pos
		return
	# Lane W1: on floors 2-8 the floor quest chain is the objective —
	# never point the tracker back at a Floor 1 quest 700 m away.
	if floor_num in [2, 3, 4, 5, 6, 7, 8] and quests:
		for qid in FloorZonesRef.quest_ids_for_floor(floor_num):
			var qstate: String = quests.state_of(qid)
			if qstate in ["available", "active", "complete"]:
				var qdef: Dictionary = quests.quest_def(qid)
				_objective_title = str(qdef.title)
				if qstate == "available":
					_objective_text = "Speak to %s [E]" % qdef.giver
					_objective_pos = qdef.giver_pos
				elif qstate == "complete":
					_objective_text = "Return to %s [E]" % qdef.giver
					_objective_pos = qdef.giver_pos
				else:
					_objective_pos = quests.objective_pos(qid)
					_objective_text = quests.current_objective_label(qid)
					if _objective_text == "":
						_objective_text = str(qdef.title)
				return
	if quests and quests.has_method("tracker_lines"):
		var lines: Array = quests.tracker_lines(
			player.position if player else Vector3.ZERO, 1)
		if not lines.is_empty():
			var line := str(lines[0]).trim_prefix("◆ ").trim_prefix("◇ ")
			# Strip the trailing "(NNm)": tracker adds its own distance.
			var cut := line.rfind(" (")
			if cut > 0 and line.ends_with("m)"):
				line = line.substr(0, cut)
			_objective_title = "Quest"
			_objective_text = line
			var mq: Dictionary = quests.current_main_quest() \
				if quests.has_method("current_main_quest") else {}
			if not mq.is_empty():
				_objective_title = str(mq.get("title", "Quest"))
				_objective_pos = quests.objective_pos(mq.id)
			return
	_objective_title = "Floor %d" % floor_num
	_objective_text = "Explore Floor %d — follow the quest log [J]" % floor_num
	_objective_pos = portal_pos + Vector3(0, 0, 6)


func _onboard_talk_blacksmith() -> void:
	if _onboard_stage != 0:
		return
	_onboard_stage = 1
	_update_objective()
	_show_message("Blacksmith: \"Good blade. Clear 3 skeletons in the town field.\"")
	_chat_system("Quest updated: %s" % _objective_text)


func _onboard_kill() -> void:
	if _onboard_stage != 1:
		return
	_onboard_kills += 1
	if _onboard_kills >= 3:
		_onboard_stage = 2
		if quests and quests.has_method("accept"):
			quests.accept("mq01_first_embers")
			if story:
				for line in story.chapter_lines("mq01_first_embers"):
					_chat_system(str(line))
		_update_objective()
		_show_message("First Steps complete! New quest: %s" % _objective_text)
		_chat_system("Quest complete: First Steps. Next: %s" % _objective_text)
	else:
		_update_objective()
		_show_message(_objective_text)


# ---- Loot + XP orbs ----------------------------------------------------------

## Grant rolled loot-table items to inventory (hp/mp potions sync to
## their counters), feed collect-quest progress, return display names.
func _grant_loot_items(loot_items: Dictionary) -> Array:
	# Grant loop: scripts/systems/economy_helpers.gd; item names and
	# collect-quest events stay wired to main's registries here.
	var granted := BBEconHelpRef.apply_grants(inventory, loot_items,
		hp_potions, mp_potions,
		func(item_id: String) -> String:
			var def: Dictionary = BBEconomyRef.item_def(item_id)
			return str(def.get("name", item_id)),
		func(item_id: String, count: int) -> void:
			if quests:
				_quest_events(quests.on_collect(item_id, count)))
	hp_potions = granted.hp_potions
	mp_potions = granted.mp_potions
	return granted.names


func _drop_loot(pos: Vector3, enemy: Dictionary) -> Dictionary:
	var gold_amount := BBEconHelpRef.loot_gold(randi_range(4, 11), bool(enemy.boss))
	var items: Array = []
	# Content round loot tables: mini-bosses / floor bosses / skeletons
	# roll their authored table (guaranteed + chance entries) on top of
	# the generic gold/gem/potion drops below.
	var table_id := str(enemy.villain.id) if enemy.has("villain") \
		else "skeleton"
	if ContentPackRef.has_loot_table(table_id):
		var rolled: Dictionary = ContentPackRef.roll_loot(table_id)
		gold_amount += int(rolled.gold)
		var granted := _grant_loot_items(rolled.items)
		items.append_array(granted)
		if enemy.has("villain") and not granted.is_empty():
			_chat_system("%s loot: %s (+%d table gold)" % [
				str(enemy.villain.name), ", ".join(granted),
				int(rolled.gold)])
	_spawn_loot(pos, "gold", gold_amount)
	if enemy.boss or randf() < 0.4:
		_spawn_loot(pos + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)), "gem", 22)
		items.append("Sky Gem")
	if enemy.boss or randf() < 0.16:
		_spawn_loot(pos + Vector3(randf_range(-1.4, 1.4), 0, randf_range(-1.4, 1.4)),
			"potion", 55)
		items.append("Potion")
	if randf() < 0.35:  # Lane W2: pouch ammo drops from the fallen
		var drop_id := "knife" if randf() < 0.55 else "shuriken"
		var drop_n := randi_range(2, 4)
		BBWeaponsArmourRef.add_ammo_drop(w2_state, drop_id, drop_n)
		items.append("%s x%d" % [BBWeaponsArmourRef.throwable_def(drop_id).name,
			drop_n])
		_w2_refresh_hud()
	_play_sfx("loot_drop")
	return {"gold": gold_amount, "items": items}  # Lane U3 battle results


func _spawn_loot(pos: Vector3, kind: String, amount: int) -> void:
	var node := Node3D.new()
	node.position = pos + Vector3(0, 0.75, 0)
	add_child(node)
	if kind == "gold":
		for i in 4:
			var coin := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.24
			cm.bottom_radius = 0.24
			cm.height = 0.07
			cm.radial_segments = 14
			cm.material = _emissive(Color(1.0, 0.78, 0.22), 0.85)
			coin.mesh = cm
			coin.position = Vector3(randf_range(-0.3, 0.3), i * 0.09,
				randf_range(-0.3, 0.3))
			coin.rotation = Vector3(PI / 2.0 + randf_range(-0.4, 0.4), randf() * TAU, 0)
			node.add_child(coin)
	elif kind == "gem":
		var gem := _sphere(node, Vector3.ZERO, 0.24, Color.WHITE)
		gem.scale = Vector3(0.72, 1.55, 0.72)
		gem.material_override = _emissive(Color(0.25, 0.95, 0.55), 0.8)
		_glow_sprite(node, Vector3.ZERO, Color(0.4, 1.0, 0.65, 0.25),
			"res://assets/vfx/light_01.png", 1.1)  # was a floating green blob
	elif kind == "meat":
		var haunch := _sphere(node, Vector3.ZERO, 0.36, Color(0.72, 0.32, 0.28))
		haunch.scale = Vector3(0.85, 0.8, 1.3)
		_box(node, Vector3(0, 0.1, 0.55), Vector3(0.13, 0.13, 0.45), Color(0.92, 0.88, 0.78))
		_glow_sprite(node, Vector3.ZERO, Color(1.0, 0.6, 0.45, 0.7),
			"res://assets/vfx/light_01.png", 1.4)
	else:  # potion: bottle + neck + cork + light beam (rare drop)
		var body := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.2
		bm.bottom_radius = 0.34
		bm.height = 0.62
		bm.radial_segments = 12
		bm.material = _emissive(Color(0.92, 0.22, 0.3), 1.3)
		body.mesh = bm
		node.add_child(body)
		var neck := MeshInstance3D.new()
		var nm := CylinderMesh.new()
		nm.top_radius = 0.11
		nm.bottom_radius = 0.15
		nm.height = 0.3
		nm.radial_segments = 10
		nm.material = _mat(Color(0.75, 0.85, 0.9))
		neck.mesh = nm
		neck.position.y = 0.45
		node.add_child(neck)
		_box(node, Vector3(0, 0.66, 0), Vector3(0.18, 0.16, 0.18), Color(0.6, 0.45, 0.28))
		var beam := MeshInstance3D.new()
		var beam_mesh := CylinderMesh.new()
		beam_mesh.top_radius = 0.3
		beam_mesh.bottom_radius = 0.55
		beam_mesh.height = 3.4
		beam_mesh.radial_segments = 12
		var beam_mat := StandardMaterial3D.new()
		beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		beam_mat.albedo_color = Color(1.0, 0.45, 0.5, 0.28)
		beam_mesh.material = beam_mat
		beam.mesh = beam_mesh
		beam.position.y = 1.7
		node.add_child(beam)
		_glow_sprite(node, Vector3.ZERO, Color(1.0, 0.55, 0.6, 0.8),
			"res://assets/vfx/light_01.png", 2.1)
	loot.append({"node": node, "kind": kind, "amount": amount,
		"vel": Vector3(randf_range(-1.4, 1.4), randf_range(2.2, 3.4),
			randf_range(-1.4, 1.4)),
		"base_y": Terrain.ground_height(pos.x, pos.z, pos.y) + 0.75, "phase": randf() * TAU, "settled": false})


func _update_loot(delta: float) -> void:
	for item in loot.duplicate():
		var node: Node3D = item.node
		if not item.settled:
			item.vel.y -= 14.0 * delta
			node.position += item.vel * delta
			if node.position.y <= item.base_y:
				node.position.y = item.base_y
				item.settled = true
			continue
		node.rotation.y += delta * 2.4
		var to_player: Vector3 = player.position + Vector3(0, 1.0, 0) - node.position
		var dist := to_player.length()
		if dist < 4.6:
			# Magnet: accelerate into the player.
			node.position += to_player.normalized() * delta * lerpf(9.0, 3.0, dist / 4.6)
		else:
			node.position.y = item.base_y + sin(elapsed * 2.6 + item.phase) * 0.14
		if dist < 1.15:
			_collect_loot(item)
			loot.erase(item)
			node.queue_free()


func _collect_loot(item: Dictionary) -> void:
	match item.kind:
		"gold":
			gold += item.amount
			stats.gold_earned = int(stats.gold_earned) + int(item.amount)
			_damage_number(player.position + Vector3(0, 2.6, 0), item.amount,
				Color(1.0, 0.85, 0.3))
			_play_sfx("loot_coin")
		"gem":
			player_hp = minf(player_max_hp, player_hp + item.amount)
			_damage_number(player.position + Vector3(0, 2.6, 0), item.amount,
				Color(0.4, 1.0, 0.6))
			_play_sfx("loot_gem")
		"potion":
			if randf() < 0.55:
				hp_potions += 1
				_show_message("Picked up HP potion (press 4). Carrying %d." % hp_potions)
			else:
				mp_potions += 1
				_show_message("Picked up MP potion (press 5). Carrying %d." % mp_potions)
			_play_sfx("loot_potion")
		"meat":
			gold += item.amount
			stats.gold_earned = int(stats.gold_earned) + int(item.amount)
			player_hp = minf(player_max_hp, player_hp + 6.0)
			inventory["raw_meat"] = int(inventory.get("raw_meat", 0)) + 1
			_show_message("Hide sold for %d gold. Raw meat kept — cook at a campfire [E]." % item.amount)
			_play_sfx("loot_coin", 0.9)
	_burst(player.position + Vector3(0, 1.2, 0), Color(1.0, 0.9, 0.5))
	_update_hud()


func _spawn_xp_orbs(pos: Vector3, total: int) -> void:
	var split := BBEconHelpRef.orb_split(total)
	var orb_count: int = split.count
	var per: int = split.per
	var remainder: int = split.remainder
	for i in orb_count:
		var node := Node3D.new()
		node.position = pos + Vector3(randf_range(-0.7, 0.7), 1.1, randf_range(-0.7, 0.7))
		add_child(node)
		var orb := _sphere(node, Vector3.ZERO, 0.17, Color.WHITE)
		orb.scale = Vector3(0.8, 1.35, 0.8)
		orb.material_override = _emissive(Color(0.55, 0.9, 1.0), 2.2)
		_glow_sprite(node, Vector3.ZERO, Color(0.6, 0.9, 1.0, 0.8),
			"res://assets/vfx/light_01.png", 1.15)
		xp_orbs.append({"node": node, "amount": per + (remainder if i == 0 else 0),
			"vel": Vector3(randf_range(-2.4, 2.4), randf_range(2.6, 4.2),
				randf_range(-2.4, 2.4)),
			"delay": 0.28 + i * 0.09})
	_damage_number(pos + Vector3(0, 3.1, 0), total, Color(0.6, 0.9, 1.0))


func _update_xp_orbs(delta: float) -> void:
	for orb in xp_orbs.duplicate():
		var node: Node3D = orb.node
		if orb.delay > 0.0:
			orb.delay -= delta
			orb.vel.y -= 9.0 * delta
			node.position += orb.vel * delta
			continue
		var target: Vector3 = player.position + Vector3(0, 1.35, 0)
		var to_target := target - node.position
		orb.vel = orb.vel.lerp(to_target.normalized() * 15.0, 1.0 - exp(-6.0 * delta))
		node.position += orb.vel * delta
		if to_target.length() < 0.85:
			_add_xp(orb.amount)
			xp_orbs.erase(orb)
			node.queue_free()


func _add_xp(amount: int) -> void:
	var rested := BBEconHelpRef.rested_mult_at(rested_xp_mult, elapsed, rested_until)
	xp += BBEconHelpRef.xp_gain(amount, _mod("xp_mult"), rested,
		survival.xp_mult() if survival else 1.0)
	while xp >= xp_next:
		xp -= xp_next
		level += 1
		xp_next = BBEconHelpRef.xp_next_after(xp_next)
		player_max_hp += 18.0
		player_hp = player_max_hp
		mana = mana_max
		if skill_tree:
			skill_tree.set_level(level)
		if skill_slots:
			var new_slots: int = skill_slots.set_level(level)
			if new_slots > 0:
				_show_message("New skill slot unlocked! (%d/%d — press [K])"
					% [skill_slots.unlocked_slot_count(), 12])
				_chat_system(skill_slots.summary_line())
		_level_up_moment()
	_update_hud()


func _level_up_moment() -> void:
	_banner_timer = 2.6
	if level_banner:
		level_banner.text = "LEVEL UP!\nLevel %d" % level
		level_banner.visible = true
		level_banner.modulate.a = 1.0
	_burst(player.position + Vector3(0, 1.6, 0), Color(1.0, 0.9, 0.4))
	_vfx_particles(player.position + Vector3(0, 0.4, 0), Color(1.0, 0.88, 0.45),
		"res://assets/vfx/star_01.png", 52, 6.5, 0.95, 24.0, Vector3.UP,
		Vector3(0, 2.5, 0), 0.8)
	_flash_light(player.position + Vector3(0, 2.2, 0), Color(1.0, 0.88, 0.45),
		3.6, 13.0, 0.7)
	CombatFXRef.level_up_burst(self, player.position)
	_play_sfx("levelup")


# ---- Aiming / soft lock-on ----------------------------------------------------

func _update_aim() -> void:
	# Lane R2 soft lock: hysteresis cone (acquire tight, keep wide)
	# + current-target score bonus, so lock never flickers.
	var previous := locked_target
	locked_target = {}
	if game_state != "playing" or not camera:
		return
	var forward := -camera.global_transform.basis.z.normalized()
	var best_score := 999.0
	for enemy in enemies:
		var chest: Vector3 = enemy.node.position + Vector3(0, 1.35, 0)
		var to_enemy := chest - camera.global_position
		var dist := to_enemy.length()
		if dist < 0.5:
			continue
		var angle := forward.angle_to(to_enemy.normalized())
		var is_current: bool = not previous.is_empty() and previous == enemy
		if not EnemyAIRef.lock_kept(angle, dist, is_current):
			continue
		var score := EnemyAIRef.lock_score(angle, dist, is_current)
		if score < best_score:
			best_score = score
			locked_target = enemy
	if aiming and not locked_target.is_empty():
		# Gentle yaw assist while aiming; capped, never fights mouse.
		var to_lock: Vector3 = locked_target.node.position - player.position
		var want_yaw := atan2(-to_lock.x, -to_lock.z)
		cam_yaw = EnemyAIRef.aim_assist_yaw(cam_yaw, want_yaw,
			get_process_delta_time())
	if not locked_target.is_empty():
		aim_point = locked_target.node.position + Vector3(0, 1.35, 0)
	else:
		aim_point = camera.global_position + forward * 42.0
		if forward.y < -0.02:
			var t := (0.45 - camera.global_position.y) / forward.y
			if t > 0.0 and t < 42.0:
				aim_point = camera.global_position + forward * t
		aim_point.y = maxf(aim_point.y, 0.4)
	if lock_marker:
		lock_marker.visible = not locked_target.is_empty()
		if lock_marker.visible:
			lock_marker.position = locked_target.node.position + Vector3(0, 3.15, 0)
			lock_marker.rotation.y += 0.06
			lock_marker.rotation.x = PI / 4.0
	_update_crosshair()


func _face_aim() -> void:
	var dir := aim_point - player.position
	dir.y = 0
	if dir.length() > 0.4:
		player.rotation.y = atan2(dir.x, dir.z)


func _aim_direction() -> Vector3:
	return BBWorldRef.aim_direction(aim_point, player.position,
			player.rotation.y)


# ---- Interaction ---------------------------------------------------------------

func _nearest_interact() -> Dictionary:
	# Lane S2: inside the dungeon its interactables own [E]; outside,
	# the tower door offers entry (priority over the nearby plaque).
	if dungeon and dungeon.active:
		return dungeon.nearest_interact(player.position)
	if dungeon and player.position.distance_to(_dungeon_tower_door_pos()) < 3.6:
		return {"kind": "dungeon_enter",
			"prompt": "[E] Enter the Labyrinth Tower"}
	# Lane T3: alighting, shrines and vehicles own [E] in their radius.
	if not active_vehicle.is_empty():
		return {"kind": "vehicle_alight",
			"prompt": "[E] Leave the %s" % active_vehicle.name}
	if traversal and not mounted and climbing.is_empty():
		var shrine: Dictionary = traversal.nearest_shrine(player.position, 3.8)
		if not shrine.is_empty():
			return {"kind": "shrine", "shrine": shrine,
				"prompt": "[E] Attune %s (unlock fast travel)" % shrine.name
					if not bool(shrine.unlocked)
					else "[E] Fast travel — %s" % shrine.name}
		var vehicle: Dictionary = traversal.nearest_vehicle(player.position, 4.4)
		if not vehicle.is_empty():
			return {"kind": "vehicle", "vehicle": vehicle,
				"prompt": "[E] Board the %s" % vehicle.name}
	var best: Dictionary = {}
	var best_dist := 3.6
	for house in houses:
		var d: float = player.position.distance_to(house.door_pos)
		if d < best_dist:
			best_dist = d
			best = {"kind": "door", "house": house,
				"prompt": "[E] %s %s door" % [
					"Close" if house.door_target > 0.5 else "Open", house.name]}
	var d_portal: float = player.position.distance_to(portal_pos)
	if d_portal < 4.2 and d_portal < best_dist + 0.6:
		best = {"kind": "portal",
			"prompt": "[E] Enter the gate to Floor %d" % (floor_num + 1) if portal_open
				else "Gate sealed — defeat the Floor Boss first"}
	for plaque in plaques:
		var d_plaque: float = player.position.distance_to(plaque.pos)
		if d_plaque < 3.4 and d_plaque < best_dist:
			best_dist = d_plaque
			best = {"kind": "plaque", "plaque": plaque,
				"prompt": "[E] Read about %s" % plaque.name}
	for spot in alchemy_spots:
		var d_spot: float = player.position.distance_to(spot.pos)
		if d_spot < 3.6 and d_spot < best_dist:
			best_dist = d_spot
			best = {"kind": "alchemy", "spot": spot,
				"prompt": "[E] Alchemy & crafting"}
	for gate in gates:
		var d_gate: float = player.position.distance_to(gate.pos)
		if d_gate < 4.6 and d_gate < best_dist:
			best_dist = d_gate
			best = {"kind": "gate", "gate": gate,
				"prompt": "[E] %s the %s gate" % [
					"Close" if gate.target > 0.5 else "Open", gate.name]}
	for animal in animals:
		if animal.data.hostile:
			continue
		var d_animal: float = player.position.distance_to(animal.node.position)
		if d_animal < 3.2 and d_animal < best_dist:
			best_dist = d_animal
			best = {"kind": "animal", "animal": animal,
				"prompt": "[E] Pet the %s" % animal.data.species}
	for spot2 in anvil_spots:
		var d_anvil: float = player.position.distance_to(spot2.pos)
		if d_anvil < 3.6 and d_anvil < best_dist:
			best_dist = d_anvil
			best = {"kind": "anvil", "spot": spot2,
				"prompt": "[E] Blacksmith — upgrade gear"}
	for house2 in houses:
		var vendor_id: String = SHOP_HOUSE_VENDORS.get(house2.name, "")
		if vendor_id == "":
			continue
		var counter_pos := _house_world(house2, Vector3(2.2, 0, 1.6))
		var d_shop: float = player.position.distance_to(counter_pos)
		if d_shop < 3.2 and d_shop < best_dist:
			best_dist = d_shop
			var v := BBEconomyRef.vendor_def(vendor_id)
			best = {"kind": "shop", "vendor_id": vendor_id,
				"prompt": "[E] Trade — %s" % v.name
					if BBEconomyRef.is_open(vendor_id, time_of_day)
					else "%s is closed for the night" % v.name}
	if floor_num > 1 and floor_zones.has(floor_num):
		var d_ret: float = player.position.distance_to(floor_zones[floor_num].return_pos)
		if d_ret < 3.6:
			best = {"kind": "return", "prompt": "[E] Return to Floor %d" % (floor_num - 1)}
	# Lane U1: campfire cooking + Tavern inn bed.
	if survival and not mounted and climbing.is_empty():
		var fire: Dictionary = survival.nearest_campfire(player.position, 3.6)
		if not fire.is_empty() and float(fire.dist) < best_dist:
			best_dist = float(fire.dist)
			best = {"kind": "campfire",
				"prompt": "[E] Cook at the campfire · [Z] sleep here"}
		for inn_house in houses:
			if inn_house.name != "Tavern":
				continue
			var bed_pos := _house_world(inn_house, Vector3(3.2, 0, -3.0))
			var d_bed: float = player.position.distance_to(bed_pos)
			if d_bed < 3.4 and d_bed < best_dist:
				best_dist = d_bed
				best = {"kind": "inn_bed",
					"prompt": "[E] Sleep at the inn — Proper Bed 25g (Shift+E suite 60g)"}
	# Lane N2 quest givers: available = accept, complete = turn in,
	# active talk objective at this giver = talk. Radius 4.2 m; priority
	# over doors/vendors at the same spot (accept/turn-in first, then
	# the door/vendor prompt returns on the next approach).
	var quest_target := _quest_giver_target()
	if not quest_target.is_empty() and (best.is_empty()
			or str(quest_target.get("action", "")) != "talk_only"):
		best = quest_target
		best_dist = 0.0
	# Lane U2/V2: nearby adventurer — recruit (E) or duel (U);
	# quest/door/shop prompts above still win.
	if best.is_empty() and pvp and not pvp.duel_busy():
		var rival := _nearest_adventurer(BBPvpRef.DUEL_RANGE)
		if not rival.is_empty():
			if party and party.is_companion(str(rival.name)):
				best = {"kind": "party", "npc": rival,
					"prompt": "[E] Party — %s (%s) · [F2] manage · [R] Switch" % [rival.name, BBPartyRef.role_of(str(rival.name)).capitalize()]}
			elif party and not party.party_full():
				best = {"kind": "recruit", "npc": rival,
					"prompt": "[E] Recruit %s (Lv%d %s) · [U] duel" % [rival.name, int(rival.level), BBPartyRef.role_of(str(rival.name)).capitalize()]}
			else:
				best = {"kind": "duel", "npc": rival,
					"prompt": "[E] Challenge %s (Lv%d) to a duel" % [rival.name, int(rival.level)]}
	# E4 harvest nodes only win when nothing else is in reach, so doors,
	# vendors and animals keep priority on the shared E key.
	if best.is_empty() and ecosystem:
		var node: Dictionary = ecosystem.nearest_harvest(player.position, 2.8)
		if not node.is_empty():
			var item_name := str(node.get("item", "herbs")).replace("_", " ")
			best = {"kind": "harvest",
				"prompt": "[E] Harvest %s" % item_name
					if bool(node.get("ready", true))
					else "%s is still regrowing" % item_name.capitalize()}
	return best


## Nearest quest-giver / named-NPC interaction within 4.2 m, or {}.
## {kind:"quest", action:"accept"|"turn_in"|"talk"|"talk_only", def,
##  npc_id, prompt}. Named NPCs move on day/night schedules (Lane T2), so
## positions come from story.npc_pos(); sleeping givers prompt as asleep
## (dialogue offers wake/leave); a pending branch choice outranks all.
func _quest_giver_target() -> Dictionary:
	if not quests or not player:
		return {}
	var best: Dictionary = {}
	var best_d := 4.2
	# Pending branch choice: talk to that NPC to decide.
	if story:
		for choice_id in story.pending_choices:
			var cdef: Dictionary = story.choice_def(choice_id)
			var npc_id := str(cdef.get("npc", ""))
			var d0: float = player.position.distance_to(
				story.npc_pos(npc_id, time_of_day))
			if d0 < best_d:
				best_d = d0
				best = {"kind": "quest", "action": "talk_only", "def": {},
					"npc_id": npc_id,
					"prompt": "[E] ◆ %s — %s awaits your decision" % [
						cdef.title, story.npc_def(npc_id).name]}
		if not best.is_empty():
			return best
	# Active turn-in/talk outranks accepting another quest from the
	# same giver (Maren gives mq01 + sq01 at one spot; accept-first
	# would bury mq01's talk objective until all her quests are taken).
	for def in quests.active_quests():
		var giver_pos: Vector3 = quests.giver_pos_live(def)
		var d2: float = player.position.distance_to(giver_pos)
		if quests.state_of(def.id) == "complete" and d2 < best_d:
			best_d = d2
			best = {"kind": "quest", "action": "turn_in", "def": def,
				"npc_id": story.npc_id_for_giver(def.giver) if story else "",
				"prompt": "[E] Turn in: %s — %s%s" % [def.title, def.giver,
					_story_asleep_suffix(def.giver)]}
		elif quests.state_of(def.id) != "complete":
			for obj in def.objectives:
				if obj.type != "talk":
					continue
				var talk_pos: Vector3 = story.npc_pos(str(obj.target),
					time_of_day) if story else obj.get("pos", def.giver_pos)
				var d3: float = player.position.distance_to(talk_pos)
				if d3 < best_d:
					best_d = d3
					best = {"kind": "quest", "action": "talk", "def": def,
						"target": obj.target, "npc_id": str(obj.target),
						"prompt": "[E] Talk — %s%s" % [def.giver,
							_story_asleep_suffix(def.giver)]}
				break
	if best.is_empty():
		for def in quests.available_quests():
			var d: float = player.position.distance_to(
				quests.giver_pos_live(def))
			if d < best_d:
				best_d = d
				best = {"kind": "quest", "action": "accept", "def": def,
					"npc_id": story.npc_id_for_giver(def.giver) if story else "",
					"prompt": "[E] %s — %s%s" % [def.giver, def.title,
						_story_asleep_suffix(def.giver)]}
	# No quest business: named NPCs are still people. Talk-only, and it
	# never buries a door/vendor prompt (see _nearest_interact).
	if best.is_empty() and story:
		for npc_id in story.NPCS:
			var d4: float = player.position.distance_to(
				story.npc_pos(npc_id, time_of_day))
			if d4 < 3.4 and d4 < best_d:
				best_d = d4
				var ndef: Dictionary = story.npc_def(npc_id)
				best = {"kind": "quest", "action": "talk_only", "def": {},
					"npc_id": npc_id,
					"prompt": "[E] Talk — %s, %s%s" % [ndef.name, ndef.title,
						" (asleep)" if not story.npc_available(npc_id,
							time_of_day) else ""]}
	return best


func _story_asleep_suffix(giver: String) -> String:
	if not story:
		return ""
	var npc_id: String = story.npc_id_for_giver(giver)
	if npc_id != "" and not story.npc_available(npc_id, time_of_day):
		return " (asleep — knock?)"
	return ""


## Quest event dicts from BBQuests (objective/complete) -> HUD/chat/audio.
func _quest_events(events: Array) -> void:
	for ev in events:
		if not (ev is Dictionary):
			continue
		var text := str(ev.get("text", ""))
		if str(ev.get("event", "")) == "complete":
			stats.quests_done = int(stats.quests_done) + 1
			_show_message(text + " [J]")
			_chat_system(text)
			if audio:
				audio.play_ui("quest_complete")
			_update_objective()
		elif text != "":
			_chat_system(text)


func _quest_dialogue(def: Dictionary, key: String) -> void:
	var lines: Array = def.dialogue.get(key, [])
	for line in lines:
		_chat_system("%s: \"%s\"" % [def.giver, str(line)])
	if not lines.is_empty() and a11y:
		a11y.show_subtitle(str(def.giver), str(lines[0]))


## Lane T2 dialogue actions (accept/turn_in/talk/wake) from story.gd.
## Results are shown back in the dialogue panel; the bounty board path
## (npc_id == "") keeps the old message/chat behaviour.
func _story_action(action: String, payload: Dictionary) -> void:
	var npc_id := str(payload.get("npc_id", ""))
	var def: Dictionary = payload.get("def", {})
	if action == "wake":
		_chat_system(str(payload.get("msg", "")))
		for note in payload.get("notes", []):
			_chat_system("Standing: " + str(note))
		return
	if def.is_empty():
		return
	var speaker := str(def.giver)
	var faction_id: String = story.faction_of_giver(def.giver) if story else ""
	match action:
		"accept":
			var res: Dictionary = quests.accept(def.id)
			_show_message(str(res.get("msg", "")))
			if bool(res.get("ok", false)):
				_quest_dialogue(def, "offer")
				if audio:
					audio.play_ui("quest_accept")
				var lines: Array = []
				if story and def.kind == "main":
					lines.append_array(story.chapter_lines(def.id))
					for line in story.chapter_lines(def.id):
						_chat_system(str(line))
				lines.append_array(def.dialogue.get("offer", []))
				lines.append("Quest accepted: %s — see quest log [J]."
					% def.title)
				if npc_id != "" and story:
					story.show_lines(speaker, "◆ " + str(def.title),
						faction_id, lines,
						[{"label": "Continue", "goto": "root"},
							{"label": "Leave"}])
				_update_objective()
			elif npc_id != "" and story:
				story.show_lines(speaker, str(def.title), faction_id,
					[str(res.get("msg", ""))],
					[{"label": "Continue", "goto": "root"},
						{"label": "Leave"}])
		"talk":
			# Talk objective target is the NPC being spoken to.
			_quest_events(quests.on_talk(npc_id))
			_quest_dialogue(def, "progress")
			if npc_id != "" and story:
				story.show_lines(speaker, "◆ " + str(def.title),
					faction_id, def.dialogue.get("progress", []),
					[{"label": "Continue", "goto": "root"},
						{"label": "Leave"}])
			_update_objective()
		"turn_in":
			# Sync potion counts so reward/consume see real stock.
			inventory["hp_potion"] = hp_potions
			inventory["mp_potion"] = mp_potions
			var res2: Dictionary = quests.turn_in(def.id, inventory)
			_show_message(str(res2.get("msg", "")))
			if bool(res2.get("ok", false)):
				if str(def.get("kind", "")) == "bounty":
					_bump_stat("bounties_done")
				elif str(def.get("kind", "")) == "main":
					_bump_stat("main_quests_done")
				gold += int(res2.get("gold", 0))
				stats.gold_earned = int(stats.gold_earned) \
					+ int(res2.get("gold", 0))
				_add_xp(int(res2.get("xp", 0)))
				hp_potions = int(inventory.get("hp_potion", hp_potions))
				mp_potions = int(inventory.get("mp_potion", mp_potions))
				_quest_dialogue(def, "complete")
				if audio:
					audio.play_ui("quest_complete")
				var lines2: Array = []
				lines2.append_array(def.dialogue.get("complete", []))
				lines2.append(str(res2.get("msg", "")))
				for note in res2.get("faction_notes", []):
					lines2.append("Standing: " + str(note))
					_chat_system("Standing: " + str(note))
				_update_objective()
				_update_hud()
				# Branching choice after villain chapters (Lane T2).
				var choice_id := ""
				if story:
					choice_id = story.queue_choice_for_quest(def.id)
				if choice_id != "" and npc_id != "" and story:
					_chat_system("◆ A choice awaits: %s"
						% story.choice_def(choice_id).title)
					story.show_lines(speaker, "◆ " + str(def.title),
						faction_id, lines2,
						[{"label": "◆ Decide: %s"
							% story.choice_def(choice_id).title,
							"action": "present_choice:" + choice_id},
							{"label": "Decide later", "goto": "root"},
							{"label": "Leave"}])
				elif npc_id != "" and story:
					story.show_lines(speaker, "◆ " + str(def.title),
						faction_id, lines2,
						[{"label": "Continue", "goto": "root"},
							{"label": "Leave"}])
			elif npc_id != "" and story:
				story.show_lines(speaker, str(def.title), faction_id,
					[str(res2.get("msg", ""))],
					[{"label": "Continue", "goto": "root"},
						{"label": "Leave"}])
		_:
			if action.begins_with("present_choice:") and story:
				story.present_choice(action.trim_prefix("present_choice:"),
					time_of_day)


## Lane T2 branch-choice rewards (flags/faction already applied by story).
func _story_choice(_choice_id: String, _option_id: String,
		rewards: Dictionary) -> void:
	var gold_gain := int(rewards.get("gold", 0))
	if gold_gain != 0:
		gold += gold_gain
		stats.gold_earned = int(stats.gold_earned) + gold_gain
	if int(rewards.get("xp", 0)) > 0:
		_add_xp(int(rewards.xp))
	for item_id in rewards.get("items", {}):
		inventory[item_id] = int(inventory.get(item_id, 0)) \
			+ int(rewards.items[item_id])
	hp_potions = int(inventory.get("hp_potion", hp_potions))
	mp_potions = int(inventory.get("mp_potion", mp_potions))
	_chat_system(str(rewards.get("msg", "Choice made.")))
	for note in rewards.get("notes", []):
		_chat_system("Standing: " + str(note))
	if audio:
		audio.play_ui("quest_complete")
	_update_objective()
	_update_hud()


func _interact() -> void:
	if dead:
		return
	var target := _nearest_interact()
	if target.is_empty():
		return
	match target.kind:
		"quest":
			# Lane T2: quest business happens in the dialogue tree.
			# The bounty board (no NPC) keeps the instant interaction.
			var npc_id := str(target.get("npc_id", ""))
			if story and npc_id != "":
				story.open_npc_dialogue(npc_id, quests,
					target.get("def", {}),
					"" if str(target.action) == "talk_only"
						else str(target.action), time_of_day)
				if audio:
					audio.play_ui("click")
			else:
				_story_action(str(target.action),
					{"npc_id": "", "def": target.get("def", {})})
		"shrine":
			_use_shrine(target.shrine)
		"vehicle":
			_board_vehicle(target.vehicle)
		"vehicle_alight":
			_alight_vehicle()
		"dungeon_enter":
			_enter_dungeon()
		"dungeon":
			_dungeon_interact()
		"door":
			var house: Dictionary = target.house
			house.door_target = 0.0 if house.door_target > 0.5 else 1.0
			_play_sfx("door_open_1")
		"portal":
			if portal_open:
				_play_sfx("levelup", 0.65)
				_enter_floor(floor_num + 1)
			else:
				_show_message("The gate is sealed. Defeat %s to open it." % (
				FloorZonesRef.boss_def(floor_num).name if floor_num in [2, 3, 4, 5, 6, 7, 8]
				else "the Floor %d Boss" % floor_num))
		"return":
			_play_sfx("levelup", 0.65)
			_enter_floor(maxi(1, floor_num - 1))
		"plaque":
			lore_open = true
			lore_label.text = "%s\n\n%s\n\n[E] Close" % [
				target.plaque.name.to_upper(), target.plaque.lore]
			lore_panel.visible = true
			lore_label.visible = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_play_sfx("ui_click")
		"alchemy":
			_open_crafting("alchemy", target.spot)
		"anvil":
			_onboard_talk_blacksmith()
			_open_crafting("blacksmith", target.spot)
		"shop":
			if target.vendor_id == "blacksmith":
				_onboard_talk_blacksmith()
			_ensure_deferred("shop_screen")
			_ensure_deferred("panels")
			inventory_layer.visible = false
			skills_layer.visible = false
			if skill_tree_screen:
				skill_tree_screen.visible = false
			if skill_slots_screen:
				skill_slots_screen.visible = false
			_economy_daily_tick()
			shop_screen.open(target.vendor_id, self)
			_refresh_panel_hud()
		"gate":
			var gate: Dictionary = target.gate
			gate.target = 0.0 if gate.target > 0.5 else 1.0
			_play_sfx("door_open_1", 0.8)
		"duel":
			_open_duel_panel(target.npc)
		"recruit":  # Lane V2
			_recruit_adventurer(target.npc)
		"party":  # Lane V2
			_toggle_party_panel()
		"campfire":
			var cooked: Dictionary = survival.cook_best(inventory)
			_show_message(str(cooked.get("msg", "")))
			if bool(cooked.get("ok", false)):
				_bump_stat("meals_cooked")
				_train_skill("cook")  # V1: cooking trains by use
				_add_xp(int(cooked.get("xp", 0)))
				_play_sfx("loot_potion", 0.8)
				_burst(player.position + Vector3(0, 1.2, 0),
					Color(1.0, 0.65, 0.3))
				_chat_system(str(cooked.msg) + " Eat it with [6].")
			_update_hud()
		"inn_bed":
			var tier := "inn_suite" if Input.is_key_pressed(KEY_SHIFT) \
				else ("inn_bed" if gold >= 25 else "inn_floor")
			var slept: Dictionary = survival.sleep(tier, gold, inventory)
			if bool(slept.get("ok", false)):
				_bump_stat("inn_nights")
				_bump_stat("gold_spent", int(slept.get("cost", 0)))
				_begin_sleep(slept)
			else:
				_show_message(str(slept.get("msg", "Cannot sleep.")))
		"harvest":
			_harvest_env()
		"animal":
			var animal: Dictionary = target.animal
			if animal.pet_cooldown > 0.0:
				_show_message("The %s is happy already." % animal.data.species)
			else:
				animal.pet_cooldown = 20.0
				animal.state = "graze"
				_burst(animal.node.position + Vector3(0, 1.6, 0), Color(1.0, 0.55, 0.7))
				_play_sfx("loot_gem", 1.2)
				_spawn_xp_orbs(animal.node.position, 5)
				stats.animals_petted = int(stats.get("animals_petted", 0)) + 1
			_show_message("You pet the %s. +5 XP" % animal.data.species)


# ---- Lane S2: Labyrinth Tower dungeon -----------------------------------------
# dungeon.gd owns layout/keys/chests/traps/fog/loot tables; these hooks
# own the player teleport, loot granting and guard/boss enemies.

func _dungeon_tower_door_pos() -> Vector3:
	if floor_num > 1 and floor_zones.has(floor_num) \
			and floor_zones[floor_num].has("tower_door_pos"):
		return floor_zones[floor_num].tower_door_pos
	return tower_door_pos


func _enter_dungeon() -> void:
	if not dungeon or dungeon.active:
		return
	var return_at := _dungeon_tower_door_pos() + Vector3(0, 0, 1.6)
	var result: Dictionary = dungeon.enter(floor_num, return_at)
	_clear_dungeon_enemies()
	player.position = result.spawn
	player.rotation.y = PI  # face into the hall (north)
	cam_yaw = 0.0
	cam_pitch = 0.32
	cam_pos = Vector3.ZERO
	move_velocity = Vector3.ZERO
	vertical_vel = 0.0
	grounded = true
	_spawn_dungeon_guards(1)
	_play_sfx("door_open_1", 0.7)
	if audio:
		audio.set_music_zone("dungeon")  # shrine loop, sub-layer + drips
	_show_message(str(result.get("msg", "")))
	_chat_system("Entered the Labyrinth Tower (Floor %d). Keys open the way up." % floor_num)
	_update_minimap()


func _dungeon_interact() -> void:
	if not dungeon:
		return
	var result: Dictionary = dungeon.interact(player.position)
	var msg := str(result.get("msg", ""))
	if msg != "":
		_show_message(msg)
	if not bool(result.get("ok", false)):
		_play_sfx("ui_click", 0.8)
		return
	match str(result.get("action", "")):
		"chest":
			_apply_dungeon_loot(result.get("loot", {}))
			_play_sfx("loot_gem", 0.9)
		"key":
			_play_sfx("loot_gem", 1.3)
			_chat_system(msg)
		"door", "boss_gate":
			_play_sfx("door_open_1", 0.6)
			shake = maxf(shake, 0.25)
		"stairs_up", "stairs_down":
			_clear_dungeon_enemies()
			player.position = result.spawn
			player.rotation.y = PI
			cam_yaw = 0.0
			cam_pos = Vector3.ZERO
			move_velocity = Vector3.ZERO
			grounded = true
			_spawn_dungeon_guards(dungeon.current_level)
			_play_sfx("levelup", 0.7)
		"exit", "return_crystal":
			_clear_dungeon_enemies()
			player.position = result.spawn
			player.rotation.y = 0.0
			cam_yaw = PI
			cam_pos = Vector3.ZERO
			move_velocity = Vector3.ZERO
			grounded = true
			_play_sfx("door_open_1", 0.8)
			if audio:
				audio.set_music_zone("town")
	_update_hud()
	_update_minimap()


func _apply_dungeon_loot(loot_table: Dictionary) -> void:
	if loot_table.is_empty():
		return
	var gained_gold := int(loot_table.get("gold", 0))
	gold += gained_gold
	stats.gold_earned = int(stats.gold_earned) + gained_gold
	_add_xp(int(loot_table.get("xp", 0)))
	var parts: Array = ["%d gold" % gained_gold,
		"%d XP" % int(loot_table.get("xp", 0))]
	var items: Dictionary = loot_table.get("items", {})
	for item_id in items:
		var count := int(items[item_id])
		inventory[item_id] = int(inventory.get(item_id, 0)) + count
		if item_id == "hp_potion":
			hp_potions += count
			inventory[item_id] = hp_potions
		elif item_id == "mp_potion":
			mp_potions += count
			inventory[item_id] = mp_potions
		var def: Dictionary = BBEconomyRef.item_def(str(item_id))
		parts.append("%s x%d" % [str(def.get("name", item_id)), count])
		if quests:
			_quest_events(quests.on_collect(str(item_id), count))
	_show_message("Chest loot_table: " + ", ".join(parts))
	_chat_system("Dungeon chest: " + ", ".join(parts))
	_burst(player.position + Vector3(0, 1.4, 0), Color(1.0, 0.85, 0.35))


func _spawn_dungeon_guards(dungeon_level: int) -> void:
	if not dungeon:
		return
	for spec in dungeon.guard_spawns(dungeon_level):
		# wild=true: no field respawn timer when a guard dies.
		var enemy := _spawn_enemy(false, spec.pos, float(spec.mult), true)
		enemy["dungeon"] = true
		enemy["home"] = spec.pos


func _spawn_dungeon_boss() -> void:
	if not dungeon or dungeon.boss_spawned or dungeon.boss_cleared_flag:
		return
	dungeon.boss_spawned = true
	var mult := 2.6 * (1.0 + 0.6 * float(floor_num - 1))
	var boss := _spawn_enemy(true, dungeon.boss_spawn_pos(), mult, true)
	# Lane W3 QA balance: _spawn_enemy couples HP+damage to one mult, so
	# 2.6x gave 884 HP and 59.8 dmg/hit = 54% of a L1 knight's 110 HP
	# (two hits = death, vs floor boss 23). Keep the HP wall, soften the
	# hit to ~37 on floor 1 (still the hardest single hit in the game).
	boss.damage *= 0.62
	boss["dungeon"] = true
	boss["dungeon_boss"] = true
	boss["home"] = dungeon.boss_spawn_pos()
	_show_message("THE TOWER WARDEN AWAKENS!")
	_chat_system("The Tower Warden guards the boss chest. Good luck, climber.")
	if audio:
		audio.set_music_zone("boss")
		audio.notify_combat_event(0.5)


func _clear_dungeon_enemies() -> void:
	var keep: Array = []
	for enemy in enemies:
		if enemy.get("dungeon", false):
			if is_instance_valid(enemy.node):
				enemy.node.queue_free()
			if enemy.has("bar_root") and is_instance_valid(enemy.bar_root):
				enemy.bar_root.queue_free()
			if enemy.has("telegraph") and is_instance_valid(enemy.telegraph):
				enemy.telegraph.finish()
		else:
			keep.append(enemy)
	enemies = keep
	if locked_target.get("dungeon", false):
		locked_target = {}


# ---- Character / weapon / shield / helmet registries -------------------------
# Data lives in scripts/systems/content_data.gd (BBContent); aliases at top.
# Add an entry there (and drop the .glb in assets/) to add content.






func _build_roster() -> void:
	roster.clear()
	for entry in CHARACTER_REGISTRY:
		if ResourceLoader.exists(entry.path):
			roster.append(entry)
	if roster.is_empty():
		roster.append(CHARACTER_REGISTRY[0])


func _current_character() -> Dictionary:
	if roster.is_empty():
		_build_roster()
	return roster[clampi(appearance.character, 0, roster.size() - 1)]


func _apply_character_stats() -> void:
	var c := _current_character()
	player_max_hp = c.hp + float(level - 1) * 18.0 + float(skill_mods.get("max_hp_bonus", 0.0)) \
		+ float(w2_mods.get("max_hp", 0.0))  # W2 armour set bonus
	player_hp = minf(player_hp, player_max_hp)
	if game_state == "creator":
		player_hp = player_max_hp
	mana_max = c.mana + float(skill_mods.get("max_mana_bonus", 0.0)) \
		+ float(w2_mods.get("max_mana", 0.0))
	stamina_max = 100.0 + float(skill_mods.get("max_stamina_bonus", 0.0)) \
		+ float(w2_mods.get("max_stamina", 0.0))
	mana = minf(mana, mana_max)
	speed_mult = c.speed * _mod("move_speed_mult") \
		* float(slot_mods.get("move_speed_mult", 1.0)) \
		* float(w2_mods.get("move_mult", 1.0)) \
		* float(BBWeaponsArmourRef.shield_stats(_shield_key()).move_mult)


## Lane W2: registry key the shield-stat table is keyed by.
func _shield_key() -> String:
	var shield: Dictionary = SHIELD_REGISTRY[clampi(appearance.shield, 0,
		SHIELD_REGISTRY.size() - 1)]
	if shield.get("kind", "") == "code":
		return str(shield.code)
	if shield.get("kind", "") == "node":
		return str(shield.node)
	return "none"


## Lane W2: recompute armour mods, refresh shell + HUD chip + stats.
func _w2_refresh() -> void:
	BBWeaponsArmourRef.ensure_state(w2_state)
	w2_mods = BBWeaponsArmourRef.mods_for_state(w2_state)
	if player:
		var old_shell := player.get_node_or_null("ArmourShell")
		if old_shell:
			player.remove_child(old_shell)
			old_shell.queue_free()
		var shell := BBWeaponsArmourRef.build_armour_shell(w2_state)
		if player_model:
			shell.scale = player_model.scale
		player.add_child(shell)
		_armour_shell = shell
		shell.visible = fpp_blend < 0.05 and _player_fade < 0.5
	_apply_character_stats()
	_w2_refresh_hud()


func _w2_refresh_hud() -> void:
	if w2_hud_label:
		w2_hud_label.text = BBWeaponsArmourRef.summary_line(w2_state)


func _code_weapon(code: String) -> Node3D:
	return BBGearRef.code_weapon(code, _mat_cache, glow_mats)


func _code_shield(code: String) -> Node3D:
	return BBGearRef.code_shield(code, _mat_cache)


func _code_helmet(code: String) -> Node3D:
	return BBGearRef.code_helmet(code, _mat_cache)


## Gear attachment slot by bone name. KayKit handslot.r/l, head and
## upperarm.* are skeleton BONES, not nodes, so find_child() never
## found them and every code weapon/shield/helmet/pauldron silently
## failed to attach (found by Lane W2 test). Create/reuse a
## BoneAttachment3D on the model's Skeleton3D instead.
func _gear_slot(bone_name: String) -> Node3D:
	return BBActorRef.gear_slot(player_model, bone_name)


func _apply_gear() -> void:
	if not player_model:
		return
	glow_mats.clear()
	var weapon: Dictionary = WEAPON_REGISTRY[clampi(appearance.weapon, 0, WEAPON_REGISTRY.size() - 1)]
	var shield: Dictionary = SHIELD_REGISTRY[clampi(appearance.shield, 0, SHIELD_REGISTRY.size() - 1)]
	var helmet: Dictionary = HELMET_REGISTRY[clampi(appearance.helmet, 0, HELMET_REGISTRY.size() - 1)]
	# B1 gear audit: registry "node" gear only exists in SOME character
	# GLBs (1H_Sword/2H_Sword/Round_Shield/Spike_Shield = Knight only,
	# Knife/1H_Crossbow = Rogue only). Showing a missing node left the
	# weapon/shield INVISIBLE on every other character. Resolve each
	# slot to a real node, else a code-built fallback in the same hand.
	var show_set := {}
	var weapon_fallback := ""  # code weapon when the GLB node is absent
	var offhand_fallback := false
	if weapon.has("node"):
		if player_model.find_child(str(weapon.node), true, false):
			show_set[weapon.node] = true
		else:
			weapon_fallback = {"1H_Sword": "longsword",
				"2H_Sword": "greatsword",
				"1H_Crossbow": "crossbow_plain"}.get(str(weapon.node), "longsword")
	if weapon.has("nodes"):
		for n in weapon.nodes:
			if player_model.find_child(str(n), true, false):
				show_set[n] = true
			elif str(n) == "Knife":
				weapon_fallback = "knife_plain"
			elif str(n) == "Knife_Offhand":
				offhand_fallback = true
	var shield_fallback := ""
	if shield.get("kind", "") == "node":
		if player_model.find_child(str(shield.node), true, false):
			show_set[shield.node] = true
		elif str(shield.node) == "Round_Shield" and \
				player_model.find_child("Barbarian_Round_Shield", true, false):
			show_set["Barbarian_Round_Shield"] = true
		else:
			shield_fallback = "spike_shield_plain" \
				if str(shield.node) == "Spike_Shield" else "round_shield_plain"
	# EVERY GLB attachment must be listed or it shows forever: the old
	# list missed Barbarian axe-offhand/shield/mug, Mage spellbooks/
	# staff and all native headgear (double helmets, permanent mug).
	var attachments := ["1H_Sword", "1H_Sword_Offhand", "2H_Sword", "Round_Shield",
		"Badge_Shield", "Rectangle_Shield", "Spike_Shield", "Knife", "Knife_Offhand",
		"1H_Crossbow", "2H_Crossbow", "Throwable", "1H_Axe", "1H_Axe_Offhand",
		"2H_Axe", "Staff", "2H_Staff", "Wand", "Bow", "1H_Wand", "Mug",
		"Barbarian_Round_Shield", "Spellbook", "Spellbook_open"]
	for node_name in attachments:
		var node := player_model.find_child(node_name, true, false)
		if node:
			node.visible = show_set.has(node_name)
	# Native headgear is the character's identity when no helmet is
	# equipped; a code helmet replaces it (never both at once).
	for head_name in ["Knight_Helmet", "Barbarian_Hat", "Mage_Hat"]:
		var head_node := player_model.find_child(head_name, true, false)
		if head_node:
			head_node.visible = helmet.get("kind", "") != "code"
			if head_node is Node3D:
				(head_node as Node3D).scale = Vector3.ONE * 0.92
	# Remove previously attached code gear (all copies, not just first).
	for gear_name in ["CodeWeapon", "CodeOffhand", "CodeShield", "CodeHelmet", "PauldronL", "PauldronR", "RoninHair"]:
		var old := player_model.find_child(gear_name, true, false)
		while old:
			old.get_parent().remove_child(old)
			old.queue_free()
			old = player_model.find_child(gear_name, true, false)
	var weapon_code := str(weapon.get("code", weapon_fallback))
	if weapon_code != "":
		var slot := _gear_slot("handslot.r")
		if slot:
			var w := _code_weapon(weapon_code)
			w.name = "CodeWeapon"
			slot.add_child(w)
	if offhand_fallback:
		var slot_off := _gear_slot("handslot.l")
		if slot_off:
			var ow := _code_weapon("knife_plain")
			ow.name = "CodeOffhand"
			slot_off.add_child(ow)
	var shield_code := str(shield.get("code", "")) \
		if shield.get("kind", "") == "code" else shield_fallback
	if shield_code != "":
		var slot_l := _gear_slot("handslot.l")
		if slot_l:
			var sh := _code_shield(shield_code)
			sh.name = "CodeShield"
			sh.position = Vector3(0, 0.02, 0.16)
			slot_l.add_child(sh)
	if helmet.get("kind", "") == "code":
		var head := _gear_slot("head")
		if head:
			var h := _code_helmet(helmet.code)
			h.name = "CodeHelmet"
			head.add_child(h)
	if appearance.pauldrons == 1:
		for side_name in ["upperarm.l", "upperarm.r"]:
			var arm := _gear_slot(side_name)
			if arm:
				var p := _sphere(arm, Vector3(0, 0.05, 0), 0.24, Color(0.68, 0.72, 0.78))
				p.name = "PauldronL" if side_name.ends_with(".l") else "PauldronR"
				p.scale = Vector3(1.15, 0.8, 1.15)
	# Scarlet Ronin styling: outfit recolour + black ponytail, red streak.
	if _current_character().get("ronin", false):
		var recolour := {"Body": Color(0.94, 0.93, 0.9), "Arm": Color(0.12, 0.11, 0.13),
			"Leg": Color(0.1, 0.1, 0.12), "Head": Color(0.96, 0.8, 0.68)}
		for key in recolour:
			for child in player_model.find_children("*" + key + "*", "MeshInstance3D", true, false):
				if child.has_meta("actor_merged"):
					continue  # perf: merged body kept its pre-merge tint
				(child as MeshInstance3D).material_override = _mat(recolour[key])
		var head2 := _gear_slot("head")
		if head2:
			var hair := Node3D.new()
			hair.name = "RoninHair"
			head2.add_child(hair)
			var cap := _sphere(hair, Vector3(0, 0.42, -0.06), 0.35, Color(0.07, 0.06, 0.09))
			cap.scale = Vector3(1, 1.05, 1)
			var tail := MeshInstance3D.new()
			var tm := CylinderMesh.new()
			tm.top_radius = 0.13
			tm.bottom_radius = 0.045
			tm.height = 0.95
			tm.radial_segments = 8
			tm.material = _mat(Color(0.07, 0.06, 0.09))
			tail.mesh = tm
			tail.position = Vector3(0.08, 0.05, -0.42)
			tail.rotation.x = 0.5
			hair.add_child(tail)
			_box(hair, Vector3(0.2, 0.42, 0.18), Vector3(0.09, 0.42, 0.06),
				Color(0.85, 0.16, 0.2))
	if _current_character().get("silver", false):
		for child in player_model.find_children("*", "MeshInstance3D", true, false):
			var n := String(child.name)
			if not child.has_meta("actor_merged") \
					and not n.contains("Cape") and not n.contains("Sword") and not n.contains("Shield") \
					and not _is_code_gear(child):
				(child as MeshInstance3D).material_override = _mat(Color(0.82, 0.85, 0.9))
	var style: String = _current_character().get("style", "")
	if style != "":
		var palettes := {
			"teal_gunner": [Color(0.16, 0.55, 0.55), Color(0.12, 0.35, 0.4), Color(0.2, 0.75, 0.72)],
			"white_coat": [Color(0.95, 0.94, 0.92), Color(0.88, 0.86, 0.84), Color(0.25, 0.25, 0.3)],
			"rapier": [Color(0.95, 0.93, 0.9), Color(0.8, 0.18, 0.22), Color(0.55, 0.35, 0.2)],
			"raven": [Color(0.16, 0.15, 0.24), Color(0.3, 0.22, 0.45), Color(0.08, 0.07, 0.12)],
			"catfolk": [Color(0.55, 0.42, 0.3), Color(0.35, 0.5, 0.3), Color(0.75, 0.55, 0.35)],
			"mercenary": [Color(0.25, 0.28, 0.38), Color(0.16, 0.16, 0.2), Color(0.95, 0.8, 0.35)],
			"elf": [Color(0.25, 0.45, 0.32), Color(0.18, 0.3, 0.24), Color(0.85, 0.8, 0.6)],
			"dwarf": [Color(0.5, 0.32, 0.2), Color(0.4, 0.26, 0.16), Color(0.7, 0.35, 0.18)],
			"sorceress": [Color(0.45, 0.25, 0.65), Color(0.6, 0.35, 0.8), Color(0.2, 0.12, 0.3)],
			"white_elf": [Color(0.92, 0.93, 0.95), Color(0.7, 0.78, 0.88), Color(0.96, 0.95, 0.92)],
			"paladin": [Color(0.9, 0.82, 0.6), Color(0.98, 0.94, 0.85), Color(0.95, 0.8, 0.4)],
		}
		var palette: Array = palettes[style]
		var idx := 0
		for child in player_model.find_children("*", "MeshInstance3D", true, false):
			var n := String(child.name)
			if child.has_meta("actor_merged"):
				# Perf: merged body kept pre-merge palette; keep the
				# alternating index honest for the remaining parts.
				idx += int(child.get_meta("merged_count", 1))
				continue
			if n.contains("Cape") or n.contains("Sword") or n.contains("Shield") \
					or n.contains("Knife") or n.contains("Head") \
					or _is_code_gear(child):
				continue
			(child as MeshInstance3D).material_override = _mat(palette[idx % 2])
			idx += 1
		var head3 := _gear_slot("head")
		if head3:
			var hair2 := Node3D.new()
			hair2.name = "RoninHair"
			head3.add_child(hair2)
			var cap2 := _sphere(hair2, Vector3(0, 0.42, -0.06), 0.35, palette[2])
			cap2.scale = Vector3(1, 1.08, 1)
			var tail2 := MeshInstance3D.new()
			var tm3 := CylinderMesh.new()
			tm3.top_radius = 0.15
			tm3.bottom_radius = 0.05
			tm3.height = 1.05
			tm3.radial_segments = 8
			tm3.material = _mat(palette[2])
			tail2.mesh = tm3
			tail2.position = Vector3(0, -0.05, -0.4)
			tail2.rotation.x = 0.45
			hair2.add_child(tail2)
	for cape_name in ["Knight_Cape", "Rogue_Cape", "Barbarian_Cape", "Mage_Cape", "Ranger_Cape"]:
		var cape := player_model.find_child(cape_name, true, false)
		if cape:
			cape.visible = appearance.cape == 1
	_fix_gear_culling(player_model)


## B1: true when a mesh belongs to code-attached gear (weapon/shield/
## helmet/pauldrons/hair), so body recolours never paint over it.
func _is_code_gear(node: Node) -> bool:
	return BBActorRef.is_code_gear(node, player_model)


## B1 AABB culling: skinned GLB meshes keep their bind-pose AABB, so
## limbs/cape/gear pop out when the camera is close or at an angle
## (animated vertices leave the box). Give skinned meshes a generous
## custom_aabb and every model mesh a cull margin.
func _fix_gear_culling(model: Node) -> void:
	BBActorRef.fix_gear_culling(model)


# ---- Villages, kingdom, lore -------------------------------------------------
# VILLAGE_DATA lives in scripts/systems/content_data.gd. Villages build
# lazily on approach (once, no duplication).



func _village_anchor_near(pos: Vector3, extra: float) -> bool:
	return BBWorldRef.village_anchor_near(pos, extra)


func _init_villages() -> void:
	villages.clear()
	for data in VILLAGE_DATA:
		var v: Dictionary = data.duplicate()
		v.built = data.kind == "town"
		v.discovered = data.kind == "town"
		v.announced = data.kind == "town"
		villages.append(v)


func _update_villages(delta: float) -> void:
	for v in villages:
		var dist: float = player.position.distance_to(v.pos)
		if not v.built and dist < 300.0:
			_build_village(v)
		if dist < v.radius and not v.announced:
			v.announced = true
			v.discovered = true
			_show_arrival_banner(v)
		elif dist < v.radius:
			v.discovered = true
	for villager in villagers:
		_update_villager(villager, delta)
	# Lane T2: named NPCs walk their day/night schedules; quest markers
	# follow them (quests.set_time_of_day feeds objective_pos/tracker).
	if story:
		_story_tick_acc += delta
		if _story_tick_acc >= 0.2 or bool(story.get("_dialogue_open")):
			story.update_npcs(_story_tick_acc, time_of_day,
				player.position)
			_story_tick_acc = 0.0
	if quests:
		quests.set_time_of_day(time_of_day)
	# Lamp lights only burn at night and near the player (perf cap).
	var night := clampf(-sin((time_of_day - 0.25) * TAU) * 2.0 + 0.3, 0.0, 1.0)
	for entry in lamp_lights:
		var on: bool = night > 0.35 and entry.pos.distance_to(player.position) < 65.0
		entry.light.visible = on
		if on:
			entry.light.light_energy = 1.25 * night
	for cl in cave_lights:
		if cl is OmniLight3D:
			cl.visible = cl.global_position.distance_to(player.position) < 70.0
	if _windmill_blades:
		_windmill_blades.rotation.z += delta * 0.55
	if _waterwheel:
		_waterwheel.rotation.x += delta * 0.8
	if _banner2_timer > 0.0:
		_banner2_timer -= delta
		if arrival_banner:
			arrival_banner.modulate.a = clampf(_banner2_timer / 0.9, 0.0, 1.0)
			if _banner2_timer <= 0.0:
				arrival_banner.visible = false
	# Glow pulse for ember/rune weapons.
	var pulse := 2.1 + sin(elapsed * 4.2) * 0.65
	for m in glow_mats:
		if is_instance_valid(m):
			m.emission_energy_multiplier = pulse


func _show_arrival_banner(v: Dictionary) -> void:
	_banner2_timer = 4.2
	if arrival_banner:
		arrival_banner.text = "%s\n%s" % [v.name.to_upper(), v.epithet]
		arrival_banner.visible = true
		arrival_banner.modulate.a = 1.0
	_play_sfx("levelup", 0.8)


func _lamp(parent: Node, pos: Vector3) -> void:
	var model_path := "res://assets/town/kaykit-halloween-bits/post_lantern.gltf"
	if ResourceLoader.exists(model_path):
		var scene: PackedScene = load(model_path)
		var node := scene.instantiate()
		node.position = pos
		node.scale = Vector3.ONE * (SC.LAMP_H / 3.3)
		parent.add_child(node)
	else:
		_box(parent, pos + Vector3(0, 1.6, 0), Vector3(0.18, 3.2, 0.18), Color(0.25, 0.2, 0.16))
		var bulb := _sphere(parent, pos + Vector3(0, 3.3, 0), 0.3, Color.WHITE)
		bulb.material_override = _emissive(Color(1.0, 0.78, 0.45), 1.8)
	var light := OmniLight3D.new()
	light.position = pos + Vector3(0, 3.1, 0)
	light.light_color = Color(1.0, 0.72, 0.42)
	light.light_energy = 0.0
	light.omni_range = 13.0
	light.visible = false
	parent.add_child(light)
	lamp_lights.append({"light": light, "pos": pos})
	colliders.append({"pos": pos, "radius": 0.4})


func _stone_gate(parent: Node, pos: Vector3, rot_y: float, gate_name: String) -> Dictionary:
	# Arched stone gate with iron-banded wooden doors + emblem pillars.
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	var stone := Color(0.5, 0.49, 0.47)
	for side in [-1.0, 1.0]:
		_box(root, Vector3(side * 3.1, 2.6, 0), Vector3(1.5, 5.2, 1.5), stone)
		_box(root, Vector3(side * 3.1, 5.5, 0), Vector3(1.9, 0.6, 1.9), stone)
		var emblem := _sphere(root, Vector3(side * 3.1, 4.1, 0.82), 0.42, Color.WHITE)
		emblem.scale = Vector3(1, 1, 0.35)
		emblem.material_override = _emissive(Color(0.9, 0.68, 0.3), 0.9)
		colliders.append({"pos": pos + Basis(Vector3.UP, rot_y) * Vector3(side * 3.1, 0, 0),
			"radius": 1.0})
	_box(root, Vector3(0, 5.6, 0), Vector3(7.8, 1.1, 1.6), stone)
	var sign_node := Label3D.new()
	sign_node.text = gate_name
	sign_node.font_size = 64
	sign_node.pixel_size = 0.009
	sign_node.modulate = Color(1.0, 0.93, 0.78)
	sign_node.outline_size = 9
	sign_node.outline_modulate = Color(0.12, 0.08, 0.04, 0.9)
	sign_node.position = Vector3(0, 6.7, 0)
	root.add_child(sign_node)
	var doors: Array = []
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(side * 2.35, 0, 0)
		root.add_child(pivot)
		_box(pivot, Vector3(-side * 1.15, 2.1, 0), Vector3(2.3, 4.2, 0.22),
			Color(0.4, 0.27, 0.16))
		for band_y in [0.8, 2.1, 3.4]:
			_box(pivot, Vector3(-side * 1.15, band_y, 0.15), Vector3(2.3, 0.22, 0.06),
				Color(0.22, 0.22, 0.26))
		doors.append(pivot)
	var gate := {"pos": pos, "doors": doors, "open": 0.0, "target": 0.0, "name": gate_name}
	gates.append(gate)
	return gate


func _build_village(v: Dictionary) -> void:
	v.built = true
	var centre: Vector3 = v.pos
	var root := Node3D.new()
	root.position = centre
	add_child(root)
	# Terrain pad (flat y=0) + cobblestone centre + paths.
	var cobble := MeshInstance3D.new()
	var cobble_mesh := CylinderMesh.new()
	cobble_mesh.top_radius = 15.0
	cobble_mesh.bottom_radius = 15.0
	cobble_mesh.height = 0.12
	cobble_mesh.radial_segments = 28
	cobble_mesh.material = _mat(Color(0.52, 0.5, 0.47))
	cobble.mesh = cobble_mesh
	cobble.position.y = 0.02
	root.add_child(cobble)
	_box(root, Vector3(0, 0.10, 0), Vector3(5, 0.08, v.radius * 1.7), Color(0.48, 0.47, 0.44))
	# Cross arm 35 mm proud: identical top heights made the 5x5 m
	# overlap at the village centre z-fight (B2).
	_box(root, Vector3(0, 0.135, 0), Vector3(v.radius * 1.7, 0.08, 5), Color(0.48, 0.47, 0.44))
	# Enterable half-timbered houses around the centre (inspiration style).
	var house_specs := [
		[Vector3(-17, 0, -13), 0.8, "House"], [Vector3(17, 0, -13), -0.8, "House"],
		[Vector3(-19, 0, 12), 1.9, "House"], [Vector3(19, 0, 12), -1.9, "Inn"],
		[Vector3(0, 0, -26), 0.0, "House"], [Vector3(-30, 0, -2), 1.57, "House"],
	]
	if v.kind == "palace":
		house_specs = [[Vector3(-24, 0, 30), 0.5, "House"], [Vector3(24, 0, 30), -0.5, "House"]]
	var wall := Color(0.88, 0.82, 0.7)
	var roofs := [Color(0.55, 0.26, 0.18), Color(0.48, 0.22, 0.16), Color(0.4, 0.3, 0.2)]
	for i in house_specs.size():
		var spec: Array = house_specs[i]
		_build_house(spec[2], centre + spec[0], spec[1], wall, roofs[i % 3])
	# Market stalls, well, crates, barrels, cart, lamps, fences.
	for spec in [["stall-red", Vector3(-9, 0, 6), 0.7], ["stall-green", Vector3(9, 0, 7), -0.7]]:
		var path := "res://assets/town/kenney-fantasy-town-kit/%s.glb" % spec[0]
		if ResourceLoader.exists(path):
			var node := (load(path) as PackedScene).instantiate()
			node.position = centre + spec[1]
			node.rotation.y = spec[2]
			node.scale = Vector3.ONE * 2.0
			add_child(node)
			colliders.append({"pos": centre + spec[1], "radius": 1.8})
	_model("res://assets/props/building_well_blue.gltf", centre + Vector3(0, 0, 4), 0.3, 2.65)
	colliders.append({"pos": centre + Vector3(0, 0, 4), "radius": 1.7})
	for lp in [Vector3(-7, 0, -6), Vector3(7, 0, -6), Vector3(-13, 0, 16),
			Vector3(13, 0, 16), Vector3(0, 0, -18)]:
		_lamp(root, lp)
	for lp in [Vector3(-11, 0, 2), Vector3(11.5, 0, 3), Vector3(-5, 0, 12)]:
		_model("res://assets/props/crate_A_big.gltf", centre + lp, randf() * TAU, 3.8)
		_model("res://assets/props/barrel.gltf", centre + lp + Vector3(1.4, 0, 0.6), 0.0, 4.3)
		colliders.append({"pos": centre + lp, "radius": 0.9})
	# Entrance stone gate + lore plaque.
	var gate_pos := centre + Vector3(0, 0, v.radius * 0.62)
	_stone_gate(self, gate_pos, 0.0, v.name.to_upper())
	_build_plaque(centre + Vector3(5.5, 0, v.radius * 0.62), v)
	_build_alchemy(centre + Vector3(-6, 0, -11))
	# Villagers wandering the centre.
	for i in 3:
		_spawn_villager(centre + Vector3(randf_range(-10, 10), 0, randf_range(-8, 14)), centre)
	match v.kind:
		"farm":
			_build_windmill(root, Vector3(26, 0, -24))
			for row in 5:
				for i in 7:
					_box(root, Vector3(-38 + i * 2.2, 0.55, 18 + row * 3.0),
						Vector3(1.4, 1.1, 1.4), Color(0.82, 0.66, 0.28))
			for lp in [Vector3(14, 0, 22), Vector3(-14, 0, 26)]:
				var hay := MeshInstance3D.new()
				var hm := CylinderMesh.new()
				hm.top_radius = 1.1
				hm.bottom_radius = 1.1
				hm.height = 1.6
				hm.radial_segments = 12
				hm.material = _mat(Color(0.85, 0.7, 0.35))
				hay.mesh = hm
				hay.rotation.z = PI / 2.0
				hay.position = lp + Vector3(0, 1.1, 0)
				root.add_child(hay)
		"forest":
			# The Hollow Pine landmark.
			_box(root, Vector3(0, 4.5, -34), Vector3(4.6, 9, 4.6), Color(0.34, 0.23, 0.15))
			for i in 5:
				var canopy := _sphere(root, Vector3(randf_range(-4, 4), 11 + i * 1.6,
					-34 + randf_range(-4, 4)), randf_range(4.5, 6.5), Color(0.14, 0.38, 0.2))
				canopy.scale.y = 0.75
			colliders.append({"pos": centre + Vector3(0, 0, -34), "radius": 3.2})
			for i in 16:
				var a := randf() * TAU
				var lp := Vector3(cos(a) * randf_range(28, 48), 0, sin(a) * randf_range(28, 48))
				_model("res://assets/external/quaternius-nature/CommonTree_%d.gltf"
					% (1 + i % 2), centre + lp,
					randf() * TAU, randf_range(0.95, 1.3))
				colliders.append({"pos": centre + lp, "radius": 0.7})
		"mill":
			# River strip + arched bridge + waterwheel mill house.
			for i in 7:
				var t := float(i) / 6.0
				var arc_y := sin(t * PI) * 2.6
				_box(root, Vector3(0, 0.5 + arc_y, -44.5 + t * 13.0),
					Vector3(6.5, 0.5, 2.4), Color(0.52, 0.5, 0.47))
				for side in [-3.0, 3.0]:
					_box(root, Vector3(side, 1.4 + arc_y, -44.5 + t * 13.0),
						Vector3(0.3, 1.1, 0.3), Color(0.35, 0.23, 0.14))
			_build_house("Mill House", centre + Vector3(16, 0, -30), -0.5,
				Color(0.88, 0.82, 0.7), Color(0.55, 0.26, 0.18))
			_waterwheel = Node3D.new()
			_waterwheel.position = centre + Vector3(10.5, 2.6, -38)
			add_child(_waterwheel)
			for i in 8:
				var paddle := _box(_waterwheel, Vector3(0, 0, 0), Vector3(0.5, 5.6, 0.35),
					Color(0.42, 0.29, 0.17))
				paddle.rotation.x = i * PI / 4.0
			var hub := _sphere(_waterwheel, Vector3.ZERO, 0.55, Color(0.3, 0.2, 0.12))
			hub.scale = Vector3(1.6, 1, 1)
		"palace":
			_build_palace(root, centre)


func _build_windmill(parent: Node, pos: Vector3) -> void:
	var tower := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 2.6
	tm.bottom_radius = 3.6
	tm.height = 13.0
	tm.radial_segments = 10
	tm.material = _mat(Color(0.85, 0.79, 0.66))
	tower.mesh = tm
	tower.position = pos + Vector3(0, 6.5, 0)
	parent.add_child(tower)
	var cap := MeshInstance3D.new()
	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 0.4
	cap_mesh.bottom_radius = 3.2
	cap_mesh.height = 3.4
	cap_mesh.radial_segments = 10
	cap_mesh.material = _mat(Color(0.5, 0.25, 0.17))
	cap.mesh = cap_mesh
	cap.position = pos + Vector3(0, 14.6, 0)
	parent.add_child(cap)
	_windmill_blades = Node3D.new()
	_windmill_blades.position = pos + Vector3(0, 12.4, 3.4)
	parent.add_child(_windmill_blades)
	for i in 4:
		var blade := _box(_windmill_blades, Vector3(0, 3.4, 0), Vector3(1.5, 6.4, 0.14),
			Color(0.92, 0.88, 0.78))
		var holder := Node3D.new()
		holder.rotation.z = i * PI / 2.0
		_windmill_blades.add_child(holder)
		blade.reparent(holder)
	colliders.append({"pos": pos + Vector3(0, 0, 0) + Vector3(195, 0, 155) - Vector3(195, 0, 155),
		"radius": 0.1})  # placeholder removed below
	colliders.pop_back()
	colliders.append({"pos": Vector3(195, 0, 155) + pos, "radius": 4.0})


func _build_palace(root: Node3D, centre: Vector3) -> void:
	palace_built = true
	var stone := Color(0.78, 0.74, 0.68)
	var stone_dark := Color(0.55, 0.52, 0.48)
	var gold_col := Color(0.85, 0.62, 0.22)
	var roof := Color(0.32, 0.28, 0.55)
	# Courtyard + grand staircase up to the palace terrace (palace at z=-34).
	_box(root, Vector3(0, 0.06, 8), Vector3(46, 0.12, 52), Color(0.6, 0.57, 0.52))
	for i in 8:
		_box(root, Vector3(0, 0.3 + i * 0.42, -8 - i * 1.15), Vector3(16, 0.42, 1.2),
			stone_dark)
	_box(root, Vector3(0, 3.55, -24), Vector3(52, 0.5, 26), stone)
	# Facade: 44 m wide, 17 m tall, with a real 5 x 7 m doorway.
	_box(root, Vector3(-12.5, 12.3, -34), Vector3(19, 17, 2), stone)
	_box(root, Vector3(12.5, 12.3, -34), Vector3(19, 17, 2), stone)
	_box(root, Vector3(0, 17.3, -34), Vector3(6, 7, 2), stone)
	_box(root, Vector3(0, 21.6, -34), Vector3(48, 1.6, 3), stone_dark)
	# Side + back walls of the grand hall, roof slabs (fade when inside).
	var hall := {"name": "Grand Hall", "pos": centre + Vector3(0, 0, -44), "rot_y": 0.0,
		"door_open": 1.0, "door_target": 1.0, "roof_mats": [], "door_pos": centre + Vector3(0, 0, -30)}
	_box(root, Vector3(-22, 12.3, -44), Vector3(2, 17, 22), stone)
	_box(root, Vector3(22, 12.3, -44), Vector3(2, 17, 22), stone)
	_box(root, Vector3(0, 12.3, -55), Vector3(46, 17, 2), stone)
	_box(root, Vector3(0, 3.85, -44), Vector3(44, 0.15, 22), Color(0.62, 0.58, 0.52))
	_box(root, Vector3(0, 3.95, -44), Vector3(6, 0.1, 21), Color(0.62, 0.16, 0.2))
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = roof
	roof_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hall.roof_mats.append(roof_mat)
	for side in [1.0, -1.0]:
		var slab := _box(root, Vector3(side * 11.5, 24.6, -44), Vector3(26, 0.5, 26),
			Color.WHITE)
		slab.material_override = roof_mat
		slab.rotation.z = -side * 0.42
	houses.append(hall)
	# Towers with spires + pennants.
	for tx in [-24.0, 24.0, -13.0, 13.0]:
		var tower_h := 30.0 if absf(tx) > 20.0 else 24.0
		var tower := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 3.4
		tm.bottom_radius = 4.0
		tm.height = tower_h
		tm.radial_segments = 12
		tm.material = WV.stone_material(Color(0.94, 0.90, 0.82), 1.4)
		tower.mesh = tm
		tower.position = Vector3(tx, tower_h / 2.0 + 3.6, -34)
		root.add_child(tower)
		var spire := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.15
		sm.bottom_radius = 4.1
		sm.height = 7.5
		sm.radial_segments = 12
		sm.material = _mat(roof)
		spire.mesh = sm
		spire.position = Vector3(tx, tower_h + 7.3, -34)
		root.add_child(spire)
		_sphere(root, Vector3(tx, tower_h + 11.2, -34), 0.5, gold_col)
		colliders.append({"pos": centre + Vector3(tx, 0, -34), "radius": 4.4})
	# Windows (emissive), banners, pillars inside, throne, chandeliers.
	for wx in [-18, -13, -8, 8, 13, 18]:
		for wy in [9.0, 15.0]:
			var win := _box(root, Vector3(wx, wy, -32.9), Vector3(1.7, 3.2, 0.2), Color.WHITE)
			win.material_override = _emissive(Color(1.0, 0.8, 0.5), 1.15)
	for bx in [-6.5, 6.5]:
		_box(root, Vector3(bx, 13.5, -32.8), Vector3(2.4, 8.5, 0.18), Color(0.55, 0.16, 0.2))
		_sphere(root, Vector3(bx, 15.5, -32.6), 0.75, gold_col)
	for px in [-15.0, -7.5, 7.5, 15.0]:
		for pz in [-50.0, -42.0, -36.0]:
			var pillar := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.85
			pm.bottom_radius = 0.95
			pm.height = 15.0
			pm.radial_segments = 12
			pm.material = _mat(stone)
			pillar.mesh = pm
			pillar.position = Vector3(px, 11.3, pz)
			root.add_child(pillar)
			colliders.append({"pos": centre + Vector3(px, 0, pz), "radius": 1.25})
	# Throne on a dais + lore plaque + chandeliers.
	_box(root, Vector3(0, 4.4, -52), Vector3(10, 1.0, 5), stone_dark)
	_box(root, Vector3(0, 5.6, -52.5), Vector3(2.6, 1.4, 2.2), Color(0.55, 0.16, 0.2))
	_box(root, Vector3(0, 8.6, -53.4), Vector3(2.8, 5.2, 0.6), gold_col)
	_sphere(root, Vector3(0, 11.6, -53.4), 0.65, gold_col)
	for cz in [-48.0, -40.0]:
		var ring := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = 1.7
		rm.outer_radius = 2.0
		rm.rings = 20
		rm.ring_segments = 8
		rm.material = _mat(gold_col)
		ring.mesh = rm
		ring.rotation.x = PI / 2.0
		ring.position = Vector3(0, 15.5, cz)
		root.add_child(ring)
		for i in 8:
			var a := i * TAU / 8.0
			var candle := _sphere(root, Vector3(cos(a) * 1.85, 15.9, cz + sin(a) * 1.85),
				0.16, Color.WHITE)
			candle.material_override = _emissive(Color(1.0, 0.82, 0.5), 2.2)
		var light := OmniLight3D.new()
		light.position = Vector3(0, 14.8, cz)
		light.light_color = Color(1.0, 0.8, 0.55)
		light.light_energy = 1.6
		light.omni_range = 26.0
		root.add_child(light)
	# Wall colliders for hall (door gap at centre front).
	for t in range(-20, 21, 4):
		if absf(t) > 3.5:
			colliders.append({"pos": centre + Vector3(t, 0, -34), "radius": 1.6})
		colliders.append({"pos": centre + Vector3(t, 0, -55), "radius": 1.6})
	for t in range(-52, -35, 4):
		colliders.append({"pos": centre + Vector3(-22, 0, t), "radius": 1.6})
		colliders.append({"pos": centre + Vector3(22, 0, t), "radius": 1.6})
	# Crystal spire rising over the capital.
	var spire_crystal := _sphere(root, Vector3(0, 40, -44), 3.2, Color.WHITE)
	spire_crystal.scale = Vector3(0.55, 2.6, 0.55)
	spire_crystal.material_override = _emissive(Color(0.55, 0.85, 1.0), 1.8)
	glow_mats.append(spire_crystal.material_override)
	# Silver palace guards flanking the stairs.
	for gx in [-9.5, 9.5]:
		_spawn_guard(centre + Vector3(gx, 3.8, -14),
			"Warden %s" % ("Bastion" if gx < 0 else "Rampart"))
	_build_plaque(centre + Vector3(7, 3.8, -12),
		{"name": "The Gilded Throne", "lore": villages[4].lore})


func _spawn_guard(pos: Vector3, guard_name := "Town Warden",
		patrol: Array = []) -> Dictionary:
	var path := "res://assets/characters/Knight.glb"
	if not ResourceLoader.exists(path):
		return {}
	var node := Node3D.new()
	node.position = pos
	node.rotation.y = PI
	add_child(node)
	var model: Node3D = (load(path) as PackedScene).instantiate()
	model.scale = Vector3.ONE * SC.scale_for(path, SC.GUARD_H)
	node.add_child(model)
	for child in model.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).material_override = _mat(Color(0.8, 0.83, 0.88))
	PerfRef.merge_skinned_parts(model, [], 110.0)  # perf: parts+LOD
	var anim := _find_anim(model)
	if anim and anim.has_animation("Idle"):
		anim.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
		anim.play("Idle")
	var label := Label3D.new()
	label.text = "◆ %s" % guard_name
	label.font_size = 40
	label.pixel_size = 0.0052
	label.modulate = BBPvpRef.cursor_color("green")
	label.outline_size = 8
	label.outline_modulate = Color(0, 0, 0, 0.85)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 2.35, 0)
	node.add_child(label)
	var guard := {"node": node, "anim": anim, "label": label,
		"diamond": _make_cursor_diamond(node, 2.78), "name": guard_name,
		"hp": 240.0, "max_hp": 240.0, "cursor": "green", "home": pos,
		"patrol": patrol, "wp": 0, "attack_cd": 0.0, "respawn": 0.0,
		"kind": "guard"}
	guards.append(guard)
	if patrol.is_empty():
		colliders.append({"pos": pos, "radius": 0.45})
	return guard


func _spawn_villager(pos: Vector3, home: Vector3) -> void:
	var paths := ["res://assets/characters/Rogue.glb", "res://assets/characters/Mage.glb",
		"res://assets/characters/Ranger.glb", "res://assets/characters/Rogue_Hooded.glb"]
	var path := ""
	for candidate in paths:
		if ResourceLoader.exists(candidate):
			path = candidate
			break
	if path == "":
		return
	var node := Node3D.new()
	node.position = pos
	add_child(node)
	var model: Node3D = (load(path) as PackedScene).instantiate()
	model.scale = Vector3.ONE * SC.scale_for(path, SC.NPC_H)
	node.add_child(model)
	var anim := _find_anim(model)
	if anim:
		for loop_name in ["Idle", "Walking_A"]:
			if anim.has_animation(loop_name):
				anim.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
		anim.play("Idle")
	PerfRef.merge_skinned_parts(model, [], 110.0)  # perf: parts+LOD
	_villager_seq += 1
	var vname: String = VILLAGER_NAMES[(_villager_seq - 1) % VILLAGER_NAMES.size()]
	var label := Label3D.new()
	label.text = "◆ %s" % vname
	label.font_size = 38
	label.pixel_size = 0.005
	label.modulate = BBPvpRef.cursor_color("green")
	label.outline_size = 8
	label.outline_modulate = Color(0, 0, 0, 0.85)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 2.15, 0)
	node.add_child(label)
	villagers.append({"node": node, "anim": anim, "home": home,
		"target": pos, "wait": randf_range(1.0, 4.0), "name": vname,
		"label": label, "diamond": _make_cursor_diamond(node, 2.55),
		"hp": 70.0, "max_hp": 70.0, "cursor": "green", "respawn": 0.0,
		"kind": "villager"})


func _update_villager(villager: Dictionary, delta: float) -> void:
	var node: Node3D = villager.node
	if float(villager.get("respawn", 0.0)) > 0.0:
		villager.respawn -= delta
		if villager.respawn <= 0.0:
			_revive_npc(villager)
		return
	if node.position.distance_to(player.position) > 130.0:
		return
	# Townsfolk flee an orange/red cursor.
	if pvp and pvp.crime != "" and node.position.distance_to(player.position) < 13.0:
		var away: Vector3 = node.position - player.position
		away.y = 0
		_move_entity(villager, node, away.normalized(), 3.6, delta, 0.55)
		node.position.y = Terrain.ground_height(node.position.x, node.position.z, node.position.y)
		node.rotation.y = lerp_angle(node.rotation.y, atan2(away.x, away.z), 1.0 - exp(-6.0 * delta))
		_play_anim(villager.anim, "Running_A", 0.9)
		return
	# Lane T2 schedule: work by day, plaza midday/dusk, home at night
	var tick_delta := PerfRef.throttle_delta(villager, delta,
		node.position.distance_to(player.position), sim_distance,
		node.position.distance_to(player.position) < 26.0)
	if tick_delta <= 0.0:
		return
	# Lane T2 schedule: work by day, plaza midday/dusk, home at night
	# (indoors + hidden once they reach their door asleep).
	var sched: Dictionary = story.villager_schedule(villager, time_of_day) \
		if story else {}
	var anchor: Vector3 = sched.get("pos", villager.home)
	var speed := float(sched.get("speed", 1.7))
	villager.wait -= tick_delta
	var to_target: Vector3 = villager.target - node.position
	to_target.y = 0
	# Schedule anchor moved (new activity block): head there directly.
	if anchor.distance_to(villager.get("sched_anchor", anchor)) > 1.0:
		villager.target = anchor
		villager.sched_anchor = anchor
		to_target = villager.target - node.position
		to_target.y = 0
	if to_target.length() < 0.6:
		node.visible = not bool(sched.get("indoors", false))
		if villager.wait <= 0.0:
			villager.target = anchor + Vector3(randf_range(-3.5, 3.5), 0,
				randf_range(-3.5, 3.5))
			villager.wait = randf_range(2.0, 6.0)
		_play_anim(villager.anim, "Idle")
	else:
		node.visible = true
		_move_entity(villager, node, to_target.normalized(), speed, tick_delta, 0.55)
		node.rotation.y = lerp_angle(node.rotation.y, atan2(to_target.x, to_target.z),
			1.0 - exp(-5.0 * tick_delta))
		node.position.y = Terrain.ground_height(node.position.x, node.position.z, node.position.y)
		_play_anim(villager.anim, "Walking_A", 0.9)


func _build_plaque(pos: Vector3, data: Dictionary) -> void:
	_box(self, pos + Vector3(0, 0.8, 0), Vector3(0.35, 1.6, 0.35), Color(0.35, 0.23, 0.14))
	var board := _box(self, pos + Vector3(0, 1.85, 0), Vector3(1.9, 1.25, 0.16),
		Color(0.48, 0.34, 0.2))
	board.rotation.x = -0.18
	var label := Label3D.new()
	label.text = data.name
	label.font_size = 64
	label.pixel_size = 0.006
	label.modulate = Color(1.0, 0.93, 0.78)
	label.outline_size = 8
	label.outline_modulate = Color(0, 0, 0, 0.8)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = pos + Vector3(0, 2.9, 0)
	add_child(label)
	plaques.append({"pos": pos, "name": data.name, "lore": data.lore})
	colliders.append({"pos": pos, "radius": 0.5})


func _build_alchemy(pos: Vector3) -> void:
	# Cauldron with bubbling green brew + potion table + crystal ball.
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var pot := _sphere(root, Vector3(0, 0.75, 0), 0.85, Color(0.16, 0.15, 0.18))
	pot.scale = Vector3(1, 0.82, 1)
	var brew := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.68
	bm.bottom_radius = 0.68
	bm.height = 0.1
	bm.radial_segments = 18
	bm.material = _emissive(Color(0.35, 0.95, 0.4), 1.9)
	brew.mesh = bm
	brew.position.y = 1.28
	root.add_child(brew)
	glow_mats.append(bm.material)
	_box(root, Vector3(2.3, 0.95, 0), Vector3(2.4, 0.14, 1.1), Color(0.42, 0.29, 0.17))
	for i in 4:
		var bottle := _sphere(root, Vector3(1.5 + i * 0.55, 1.25, randf_range(-0.25, 0.25)),
			0.17, Color.WHITE)
		bottle.material_override = _emissive(
			Color(0.9, 0.25, 0.3) if i % 2 == 0 else Color(0.25, 0.55, 1.0), 1.5)
	_box(root, Vector3(2.3, 1.12, 0.42), Vector3(0.7, 0.12, 0.5), Color(0.45, 0.2, 0.35))
	var ball := _sphere(root, Vector3(-2.1, 1.35, 0), 0.42, Color.WHITE)
	ball.material_override = _emissive(Color(0.65, 0.8, 1.0), 1.6)
	_box(root, Vector3(-2.1, 0.6, 0), Vector3(0.7, 1.1, 0.7), Color(0.3, 0.2, 0.12))
	alchemy_spots.append({"pos": pos, "cooldown": 0.0})
	colliders.append({"pos": pos, "radius": 1.1})
	colliders.append({"pos": pos + Vector3(2.3, 0, 0), "radius": 0.9})


# ---- Minimap + full map + waypoint ------------------------------------------

func _make_safe_ring(parent: Node) -> Panel:
	return BBHudRef.make_safe_ring(parent)


func _update_safe_rings() -> void:
	# Minimap ring: safe centre/radius projected through minimap scale;
	# hidden when the town is off the minimap disc entirely.
	if _safe_ring_mini and minimap_canvas:
		var c: Vector2 = minimap_canvas.position + minimap_canvas.size * 0.5
		var scale_v: float = minimap_canvas.map_scale
		var centre: Vector2 = c + (Vector2(SAFE_CENTER.x, SAFE_CENTER.z)
			- minimap_canvas.center) * scale_v
		var r: float = SAFE_RADIUS * scale_v
		_safe_ring_mini.visible = minimap_canvas.visible \
			and centre.distance_to(c) < minimap_canvas.size.x * 0.5 + r
		_safe_ring_mini.position = centre - Vector2(r, r)
		_safe_ring_mini.size = Vector2(r, r) * 2.0
	if _safe_ring_map and map_canvas:
		var centre2: Vector2 = map_canvas.position + map_canvas.size * 0.5 \
			+ (Vector2(SAFE_CENTER.x, SAFE_CENTER.z) - map_center) * map_scale
		var r2: float = SAFE_RADIUS * map_scale
		_safe_ring_map.visible = map_open and not city_map_open
		_safe_ring_map.position = centre2 - Vector2(r2, r2)
		_safe_ring_map.size = Vector2(r2, r2) * 2.0


func _build_minimap(layer: CanvasLayer) -> void:
	# Parchment minimap (custom-drawn, echoes the treasure map style).
	minimap_canvas = load("res://scripts/map_canvas.gd").new()
	minimap_canvas.mode = "minimap"
	minimap_canvas.position = Vector2(1114, 14)
	minimap_canvas.size = Vector2(150, 150)
	minimap_canvas.clip_contents = true
	layer.add_child(minimap_canvas)
	minimap_frame_ui = UiKitRef.make_minimap_frame(150.0)
	minimap_frame_ui.position = Vector2(1114, 14)
	minimap_frame_ui.size = Vector2(150, 150)
	layer.add_child(minimap_frame_ui)
	_safe_ring_mini = _make_safe_ring(layer)
	var click_area := Button.new()
	click_area.position = Vector2(1114, 14)
	click_area.size = Vector2(150, 150)
	# Invisible but clickable: empty styleboxes draw nothing, unlike
	# modulate.a=0 which still submits the button stylebox every frame.
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		click_area.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	click_area.tooltip_text = "Open world map [M]"
	click_area.pressed.connect(func() -> void:
		if game_state == "playing" and not map_open:
			_toggle_map(true))
	layer.add_child(click_area)
	# Hint in its own zone between minimap and quest panel (never under it).
	var hint_panel := _panel(layer, Vector2(1130, 168), Vector2(118, 22),
		Color(0.05, 0.07, 0.1, 0.62))
	minimap_hint = _label(layer, Vector2(1114, 170), 12)
	minimap_hint.size = Vector2(150, 18)
	if layer.has_meta("ui"):
		var hud_ui: Dictionary = layer.get_meta("ui")
		hud_ui["minimap_click"] = click_area
		hud_ui["minimap_hint_panel"] = hint_panel
	_layout_hud()
	minimap_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	minimap_hint.text = "Click / [M] map"
	minimap_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	# Full-screen treasure map (hidden until M). Opaque backdrop: no HUD bleed.
	map_layer = CanvasLayer.new()
	map_layer.layer = 5
	add_child(map_layer)
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.09, 0.05, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_layer.add_child(bg)
	map_canvas = load("res://scripts/map_canvas.gd").new()
	map_canvas.mode = "full"
	map_canvas.position = Vector2(70, 42)
	map_canvas.size = Vector2(1140, 600)
	map_canvas.clip_contents = true
	map_layer.add_child(map_canvas)
	# Settlement plan (seeded town map) shares the map rect; C toggles.
	city_map_canvas = load("res://scripts/city_map.gd").new()
	city_map_canvas.position = Vector2(70, 42)
	city_map_canvas.size = Vector2(1140, 600)
	city_map_canvas.clip_contents = true
	city_map_canvas.visible = false
	map_layer.add_child(city_map_canvas)
	_safe_ring_map = _make_safe_ring(map_layer)
	var help := _label(map_layer, Vector2(240, 652), 17)
	_map_help = help
	help.text = "Click = mark + route · Right-click = clear mark · Drag pan · Wheel zoom · C settlements · M/Esc close"
	help.size = Vector2(800, 28)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_color_override("font_color", Color(0.95, 0.88, 0.70))
	var close_button := Button.new()
	close_button.position = Vector2(1218, 42)
	close_button.custom_minimum_size = Vector2(44, 44)
	close_button.text = "✕"
	close_button.add_theme_font_size_override("font_size", 22)
	close_button.pressed.connect(func() -> void: _toggle_map(false))
	map_layer.add_child(close_button)
	_city_map_button = Button.new()
	_city_map_button.position = Vector2(70, 648)
	_city_map_button.custom_minimum_size = Vector2(168, 34)
	_city_map_button.text = "Settlements [C]"
	_city_map_button.add_theme_font_size_override("font_size", 16)
	_city_map_button.pressed.connect(func() -> void:
		_set_city_map(not city_map_open))
	map_layer.add_child(_city_map_button)
	var clear_btn := Button.new()
	clear_btn.position = Vector2(248, 648)
	clear_btn.custom_minimum_size = Vector2(150, 34)
	clear_btn.text = "Clear mark"
	clear_btn.add_theme_font_size_override("font_size", 16)
	clear_btn.pressed.connect(func() -> void:
		_clear_waypoint()
		_map_last_key = ""
		_update_full_map())
	map_layer.add_child(clear_btn)
	map_layer.visible = false
	# Lore panel + arrival banner.
	var lore_layer := CanvasLayer.new()
	lore_layer.layer = 6
	add_child(lore_layer)
	lore_panel = Panel.new()
	lore_panel.position = Vector2(340, 190)
	lore_panel.size = Vector2(600, 330)
	var lore_style := StyleBoxFlat.new()
	lore_style.bg_color = Color(0.1, 0.08, 0.06, 0.97)
	lore_style.border_color = Color(0.85, 0.68, 0.35)
	lore_style.set_border_width_all(3)
	lore_style.set_corner_radius_all(12)
	lore_panel.add_theme_stylebox_override("panel", lore_style)
	lore_layer.add_child(lore_panel)
	lore_label = _label(lore_layer, Vector2(375, 215), 19)
	lore_label.size = Vector2(530, 280)
	lore_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore_label.clip_text = true
	lore_panel.visible = false
	lore_label.visible = false
	arrival_banner = _label(lore_layer, Vector2(240, 120), 40)
	arrival_banner.size = Vector2(800, 110)
	arrival_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_banner(arrival_banner)
	arrival_banner.visible = false


func _map_points(for_minimap := false) -> Array:
	return BBWorldRef.map_points(for_minimap, villages, portal_pos,
			waypoint_pos, env_terrain_snapshot, enemies, loot,
			player.position if player else Vector3.ZERO, player != null)


func _update_minimap() -> void:
	if not minimap_canvas or game_state != "playing":
		return
	minimap_canvas.center = Vector2(player.position.x, player.position.z)
	if dungeon and dungeon.active:
		# Lane S2: dungeon fog-of-war points, tighter scale.
		minimap_canvas.map_scale = 92.0 / 90.0
	else:
		minimap_canvas.map_scale = 92.0 / 280.0
	_minimap_points_timer -= 0.1
	if _minimap_points_timer > 0.0 and not minimap_canvas.points.is_empty():
		pass  # keep last points; markers refresh at 2 Hz, not 10 Hz
	else:
		_minimap_points_timer = 0.5
		minimap_canvas.points = dungeon.minimap_points() \
			if dungeon and dungeon.active else _map_points(true)
	minimap_canvas.player_pos = minimap_canvas.center
	minimap_canvas.waypoint = Vector2(waypoint_pos.x, waypoint_pos.z) if waypoint_pos != Vector3.INF else Vector2.INF
	var facing := Vector3(sin(player.rotation.y), 0, cos(player.rotation.y))
	minimap_canvas.facing = atan2(facing.x, -facing.z)
	minimap_canvas.queue_redraw()
	_update_safe_rings()
	if minimap_frame_ui:
		var mins := int(time_of_day * 1440.0)
		minimap_frame_ui.set_clock(time_of_day, "%02d:%02d" % [int(mins / 60.0), mins % 60])
		minimap_frame_ui.set_heading(minimap_canvas.facing)


## World<->settlement map switch inside the full-map layer.
func _set_city_map(open: bool) -> void:
	city_map_open = open
	if map_canvas:
		map_canvas.visible = not open
	if city_map_canvas:
		city_map_canvas.visible = open
		if open:
			city_map_canvas.ensure_baked()
			_update_city_marker()
	if _city_map_button:
		_city_map_button.text = "World Map [Shift+C]" if open \
			else "Settlements [C]"
	if _map_help:
		_map_help.text = "C next town · Shift+C world map · M / Esc closes" \
			if open else "Drag to pan · Wheel to zoom · Click to set waypoint · C settlement map · M / Esc closes"
	_update_safe_rings()


func _update_city_marker() -> void:
	if not city_map_canvas or not player:
		return
	var centres := {"Emberfall": Vector2(0, 16),
		"Wheatmere": Vector2(195, 155), "Pinehollow": Vector2(-265, -195),
		"Millbrook": Vector2(335, -275)}
	var c: Vector2 = centres.get(city_map_canvas.settlement_name,
		Vector2.ZERO)
	var rel := Vector2(player.position.x, player.position.z) - c
	city_map_canvas.player_design = Vector2(500, 302) \
		+ Vector2(rel.x * 4.2, rel.y * 2.44) \
		if rel.length() < 110.0 else Vector2.INF
	city_map_canvas.queue_redraw()


func _toggle_map(open: bool) -> void:
	if open:
		_ensure_deferred("minimap")
	map_open = open
	get_viewport().disable_3d = open  # no 3D render behind opaque map (18 FPS fix)
	if open and map_canvas and map_canvas.has_method("request_world_bake"):
		map_canvas.request_world_bake()  # B3 deferred 4096px bake
	if map_layer:
		map_layer.visible = open
	if open:
		if arrival_banner:
			arrival_banner.visible = false
			_banner2_timer = 0.0
		map_center = Vector2(player.position.x, player.position.z)
		_map_last_key = ""
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_update_full_map()
	else:
		_set_city_map(false)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _update_full_map() -> void:
	if not map_open or not map_canvas:
		return
	if city_map_open:
		_update_city_marker()
		return
	var key := "%s|%.3f|%s" % [str(map_center), map_scale, str(waypoint_pos)]
	if key == _map_last_key:
		return
	_map_last_key = key
	map_canvas.center = map_center
	map_canvas.map_scale = map_scale
	map_canvas.points = _map_points()
	map_canvas.player_pos = Vector2(player.position.x, player.position.z)
	map_canvas.waypoint = Vector2(waypoint_pos.x, waypoint_pos.z) \
		if waypoint_pos != Vector3.INF else Vector2.INF
	map_canvas.queue_redraw()
	_update_safe_rings()


func _map_click(screen_pos: Vector2) -> void:
	var rect_centre := Vector2(640, 342)
	var world := map_center + (screen_pos - rect_centre) / map_scale
	waypoint_pos = Vector3(world.x, 0, world.y)
	_show_message("Waypoint set — follow the cyan marker.")
	if waypoint_marker:
		waypoint_marker.queue_free()
	waypoint_marker = Node3D.new()
	waypoint_marker.position = waypoint_pos + Vector3(0, 2.2, 0)
	add_child(waypoint_marker)
	var diamond := _sphere(waypoint_marker, Vector3.ZERO, 0.30, Color.WHITE)
	diamond.scale = Vector3(0.7, 1.5, 0.7)
	diamond.material_override = _emissive(Color(0.4, 1.0, 0.95), 1.15)
	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.35
	bm.bottom_radius = 0.7
	bm.height = 26.0
	bm.radial_segments = 10
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.albedo_color = Color(0.4, 1.0, 0.95, 0.10)
	bm.material = beam_mat
	beam.mesh = bm
	beam.position.y = 11.0
	waypoint_marker.add_child(beam)


func _update_gates(delta: float) -> void:
	for gate in gates:
		gate.open = move_toward(gate.open, gate.target, delta * 1.4)
		var angle: float = gate.open * 1.85
		gate.doors[0].rotation.y = angle
		gate.doors[1].rotation.y = -angle


func _update_player_projectiles(delta: float) -> void:
	for proj in player_projectiles.duplicate():
		proj.ttl -= delta
		proj.node.position += proj.vel * delta
		for enemy in enemies.duplicate():
			if proj.node.position.distance_to(enemy.node.position + Vector3(0, 1.4, 0)) < 1.15:
				_damage_enemy(enemy, proj.damage, proj.vel.normalized() * 0.5,
					Color(0.9, 0.95, 1.0))
				if str(proj.get("w2_effect", "")) != "" and enemies.has(enemy):
					_w2_apply_status(enemy, str(proj.w2_effect),
						float(proj.damage))  # Lane W2 ranged finisher
				proj.ttl = 0.0
				break
		if proj.ttl > 0.0:
			for npc in _all_npcs():
				if float(npc.get("respawn", 0.0)) > 0.0:
					continue
				if proj.node.position.distance_to(npc.node.position + Vector3(0, 1.4, 0)) < 1.15:
					_hit_npc(npc, proj.damage)
					proj.ttl = 0.0
					break
		if proj.ttl <= 0.0:
			player_projectiles.erase(proj)
			proj.node.queue_free()


func _update_enemy_projectiles(delta: float) -> void:
	for proj in enemy_projectiles.duplicate():
		proj.ttl -= delta
		proj.node.position += proj.vel * delta
		if proj.node.position.distance_to(player.position + Vector3(0, 1.3, 0)) < 0.85:
			_hurt_player(proj.damage, proj.vel)
			if survival and proj.has("effect") and not dead \
					and randf() < float(proj.get("effect_chance", 0.4)):
				survival.apply_effect(str(proj.effect),
					float(proj.get("effect_sec", 3.0)))
				_show_message("%s! Antidote/cure [7], status [P]."
					% str(BBSurvivalRef.EFFECTS[str(proj.effect)].name))
			proj.ttl = 0.0
		if proj.ttl <= 0.0:
			enemy_projectiles.erase(proj)
			proj.node.queue_free()


func _drink_potion(kind: String) -> void:
	if dead:
		return
	if kind == "hp" and hp_potions > 0 and player_hp < player_max_hp:
		hp_potions -= 1
		_bump_stat("potions_drunk")
		player_hp = minf(player_max_hp, player_hp + 45.0)
		_play_anim(player_anim, "Spellcast_Raise", 1.2)
		_play_sfx("loot_potion")
		_burst(player.position + Vector3(0, 1.5, 0), Color(0.45, 1.0, 0.55))
		_show_message("Drank HP potion (+45). %d left." % hp_potions)
	elif kind == "mp" and mp_potions > 0 and mana < mana_max:
		mp_potions -= 1
		_bump_stat("potions_drunk")
		mana = minf(mana_max, mana + 55.0)
		_play_anim(player_anim, "Spellcast_Raise", 1.2)
		_play_sfx("loot_potion", 1.15)
		_burst(player.position + Vector3(0, 1.5, 0), Color(0.45, 0.7, 1.0))
		_show_message("Drank MP potion (+55). %d left." % mp_potions)
	else:
		_show_message("No %s potion to drink (or already full)." % kind.to_upper())
	_update_hud()


# ---- Lane U1: survival / status ---------------------------------------------
## Per-frame hunger/fatigue/status tick + sleep fade state machine.
## Poison/starvation floor HP at 1 (survival disables, enemies kill).
func _update_survival(delta: float) -> void:
	if not survival:
		return
	if _sleep_timer >= 0.0:
		_sleep_timer += delta
		var fade := 0.0
		if _sleep_timer < 0.8:
			fade = _sleep_timer / 0.8
		elif _sleep_timer < 1.7:
			fade = 1.0
			if not _sleep_applied:
				_sleep_applied = true
				_apply_sleep_result()
		elif _sleep_timer < 2.5:
			fade = 1.0 - (_sleep_timer - 1.7) / 0.8
		else:
			_sleep_timer = -1.0
			_sleep_result = {}
			_sleep_applied = false
		survival.set_sleep_fade(fade)
	if game_state == "playing" and not dead and _sleep_timer < 0.0:
		var night := time_of_day < 0.24 or time_of_day > 0.76
		var combat := false
		for foe in enemies:
			if is_instance_valid(foe.node) and foe.node.position.distance_to(
					player.position) < 13.0:
				combat = true
				break
		var events: Dictionary = survival.tick(delta, {
			"sprinting": _smoothed_speed > 7.2 and not mounted,
			"in_combat": combat,
			"exerting": not climbing.is_empty() or gliding
				or swim_depth_now >= 0.55,
			"resting": mounted or not active_vehicle.is_empty(),
			"night": night})
		var hp_delta := float(events.get("hp_delta", 0.0))
		if hp_delta < 0.0:
			player_hp = maxf(1.0, player_hp + hp_delta)
			hurt_flash_alpha = maxf(hurt_flash_alpha, 0.22)
		elif hp_delta > 0.0:
			player_hp = minf(player_max_hp, player_hp + hp_delta)
		mana = clampf(mana + float(events.get("mp_delta", 0.0)),
			0.0, mana_max)
		for msg in events.get("messages", []):
			_show_message(str(msg))
			_chat_system(str(msg))
	if survival.hud_visible():
		survival.refresh_hud(
			float(BBEconomyDepthRef.gear(economy_state, "weapon").durability),
			float(BBEconomyDepthRef.gear(economy_state, "armour").durability))


func _apply_sleep_result() -> void:
	var res := _sleep_result
	if res.is_empty():
		return
	gold = int(res.get("gold", gold))
	player_hp = maxf(player_hp,
		player_max_hp * float(res.get("hp_frac", 1.0)))
	mana = maxf(mana, mana_max * float(res.get("mp_frac", 1.0)))
	stamina = stamina_max
	exhausted = false
	var wake := float(res.get("wake_time", BBSurvivalRef.WAKE_TIME))
	if calendar:
		calendar.advance_minutes(
			BBSurvivalRef.minutes_until_wake(time_of_day))
	time_of_day = wake
	_show_message(str(res.get("msg", "You wake rested.")))
	_chat_system(str(res.get("msg", "You wake rested."))
		+ " Food %d%% · Rest %d%%." % [int(round(survival.hunger)),
			int(round(survival.fatigue))])
	_play_sfx("levelup", 0.8)
	_update_hud()


## Start the sleep fade for an already-validated survival.sleep result.
func _begin_sleep(result: Dictionary) -> void:
	_sleep_result = result
	_sleep_timer = 0.0
	_sleep_applied = false
	move_velocity = Vector3.ZERO
	_show_message("You close your eyes...")


func _survival_sleep_bedroll() -> void:
	if not survival or dead or _sleep_timer >= 0.0:
		return
	if dungeon and dungeon.active:
		_show_message("No sleeping in the Labyrinth Tower. Teleport crystal [9] escapes.")
		return
	if not inside_house.is_empty():
		_show_message("Indoors — sleep at the Tavern bed [E], or camp outside [Z].")
		return
	if mounted or not active_vehicle.is_empty() or not climbing.is_empty() \
			or gliding or not grappling.is_empty():
		_show_message("Not while travelling. Dismount / land first.")
		return
	for foe in enemies:
		if is_instance_valid(foe.node) and foe.node.position.distance_to(
				player.position) < 24.0:
			_show_message("Too dangerous to sleep — enemies are near!")
			return
	var camp: bool = not survival.nearest_campfire(player.position, 4.2).is_empty()
	var result: Dictionary = survival.sleep(
		"bedroll_campfire" if camp else "bedroll", gold, inventory)
	if not bool(result.get("ok", false)):
		_show_message(str(result.get("msg", "Cannot sleep.")))
		return
	var ground := Terrain.ground_height(player.position.x,
		player.position.z, player.position.y)
	survival.place_bedroll(self,
		Vector3(player.position.x, ground, player.position.z),
		player.rotation.y)
	_begin_sleep(result)


func _survival_eat() -> void:
	var result: Dictionary = survival.eat_best(inventory)
	_show_message(str(result.get("msg", "")))
	if bool(result.get("ok", false)):
		player_hp = minf(player_max_hp,
			player_hp + float(result.get("instant_hp", 0.0)))
		mana = minf(mana_max, mana + float(result.get("instant_mp", 0.0)))
		_play_anim(player_anim, "Spellcast_Raise", 1.1)
		_play_sfx("loot_potion", 0.85)
		_burst(player.position + Vector3(0, 1.5, 0),
			Color(1.0, 0.7, 0.35))
	_update_hud()


func _survival_elixir() -> void:
	var result: Dictionary = survival.drink_elixir(inventory)
	_show_message(str(result.get("msg", "")))
	if bool(result.get("ok", false)):
		_play_sfx("loot_potion", 1.25)
		_burst(player.position + Vector3(0, 1.6, 0),
			Color(0.8, 0.6, 1.0))
	_update_hud()


func _survival_cure() -> void:
	var result: Dictionary = survival.field_cure(inventory)
	_show_message(str(result.get("msg", "")))
	if bool(result.get("ok", false)):
		_play_sfx("loot_potion", 1.05)
		_burst(player.position + Vector3(0, 1.4, 0),
			Color(0.55, 1.0, 0.6))
	_update_hud()


func _survival_heal_crystal() -> void:
	var result: Dictionary = survival.use_healing_crystal(inventory)
	_show_message(str(result.get("msg", "")))
	if bool(result.get("ok", false)):
		player_hp = player_max_hp * float(result.get("hp_frac", 1.0))
		_play_anim(player_anim, "Spellcast_Raise", 1.2)
		_play_sfx("levelup", 1.1)
		_burst(player.position + Vector3(0, 1.6, 0),
			Color(0.5, 1.0, 0.65))
		_chat_system(str(result.msg))
	_update_hud()


func _survival_teleport_crystal() -> void:
	var result: Dictionary = survival.use_teleport_crystal(inventory)
	_show_message(str(result.get("msg", "")))
	if not bool(result.get("ok", false)):
		return
	_burst(player.position + Vector3(0, 1.5, 0), Color(0.55, 0.85, 1.0))
	if dungeon and dungeon.active:
		_clear_dungeon_enemies()
		dungeon.exit()
	climbing = {}
	grappling = {}
	active_vehicle = {}
	mounted = false
	gliding = false
	player.position = Vector3(0, Terrain.ground_height(0, 27, 0), 27)
	player.rotation.y = PI
	cam_yaw = 0.0
	cam_pos = Vector3.ZERO
	move_velocity = Vector3.ZERO
	vertical_vel = 0.0
	grounded = true
	_play_sfx("levelup", 0.9)
	_burst(player.position + Vector3(0, 1.6, 0), Color(0.55, 0.85, 1.0))
	_chat_system(str(result.msg))
	_update_hud()
	_update_minimap()


## [0] field-repair the most worn of weapon / armour / bedroll with
## one repair kit (economy_depth owns gear numbers; bedroll is ours).
func _field_repair() -> void:
	var weapon_dur := float(
		BBEconomyDepthRef.gear(economy_state, "weapon").durability)
	var armour_dur := float(
		BBEconomyDepthRef.gear(economy_state, "armour").durability)
	var bedroll_dur: float = float(survival.bedroll_condition) \
		if int(inventory.get("bedroll", 0)) > 0 else 100.0
	var worst := minf(weapon_dur, minf(armour_dur, bedroll_dur))
	if worst > 99.0:
		_show_message("Gear is pristine — nothing to repair.")
		return
	if int(inventory.get("repair_kit", 0)) <= 0:
		_show_message("No repair kit carried (smithy / pinehollow / craft one).")
		return
	if bedroll_dur <= weapon_dur and bedroll_dur <= armour_dur:
		inventory["repair_kit"] = int(inventory["repair_kit"]) - 1
		if int(inventory["repair_kit"]) <= 0:
			inventory.erase("repair_kit")
		survival.bedroll_condition = clampf(
			survival.bedroll_condition + 55.0, 0.0, 100.0)
		_show_message("Bedroll patched to %d%%."
			% int(round(survival.bedroll_condition)))
	else:
		var track := "weapon" if weapon_dur <= armour_dur else "armour"
		var tier := weapon_tier if track == "weapon" else armor_tier
		var result: Dictionary = BBEconomyDepthRef.apply_repair(
			economy_state, track, tier, gold, inventory, true)
		_show_message(str(result.get("msg", "Repair failed.")))
		if not bool(result.get("ok", false)):
			return
	_play_sfx("hit_metal", 0.8)
	_update_hud()


func _toggle_survival_panel() -> void:
	if not survival:
		return
	var open: bool = survival.toggle_panel(inventory,
		float(BBEconomyDepthRef.gear(economy_state, "weapon").durability),
		float(BBEconomyDepthRef.gear(economy_state, "armour").durability))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open \
		else Input.MOUSE_MODE_CAPTURED
	_refresh_panel_hud()


func _clear_waypoint() -> void:
	waypoint_pos = Vector3.INF
	if waypoint_marker:
		waypoint_marker.queue_free()
		waypoint_marker = null
	_show_message("Waypoint cleared.")


# ---- Villains ----------------------------------------------------------------
# VILLAIN_DATA lives in scripts/systems/content_data.gd. Named mini-bosses
# on the enemy system: banner, nameplate, ability timer, enrage, loot/XP.



func _spawn_villain(data: Dictionary, pos: Vector3) -> Dictionary:
	var node := Node3D.new()
	node.position = pos
	add_child(node)
	var anim: AnimationPlayer = null
	if data.model == "code":
		var spirit := Node3D.new()
		spirit.scale = Vector3.ONE * (SC.TREE_ENT_SCALE if data.id == "tree_ent" else SC.TREE_SPIRIT_SCALE)
		node.add_child(spirit)
		_build_tree_spirit(spirit)
		PerfRef.merge_static_children(spirit)  # perf: static parts
	elif data.model == "code_golem":
		_build_golem(node)
		PerfRef.merge_static_children(node)  # perf: static parts
	else:
		var path := "res://assets/characters/%s.glb" % data.model
		if data.model == "Skeleton_Warrior":
			path = "res://assets/enemies/Skeleton_Warrior.glb"
		if not ResourceLoader.exists(path):
			path = "res://assets/enemies/Skeleton_Warrior.glb"
		var model: Node3D = (load(path) as PackedScene).instantiate()
		model.scale = Vector3.ONE * data.scale * SC.VILLAIN_SCALE_MULT
		node.add_child(model)
		for child in model.find_children("*", "MeshInstance3D", true, false):
			(child as MeshInstance3D).material_override = _mat(data.tint)
		PerfRef.merge_skinned_parts(model, [], 170.0)  # perf: parts+LOD
		# Glowing core / accent gem on the chest.
		var core := _sphere(node, Vector3(0, 1.75 * data.scale * SC.VILLAIN_SCALE_MULT, 0.42 * data.scale * SC.VILLAIN_SCALE_MULT), 0.3,
			Color.WHITE)
		core.material_override = _emissive(data.accent, 2.6)
		glow_mats.append(core.material_override)
		anim = _find_anim(model)
		if anim:
			for loop_name in ["Idle", "Running_A", "Walking_A", "Blocking"]:
				if anim.has_animation(loop_name):
					anim.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
			anim.play("Idle")
	if data.id == "skull_mask":
		var mask := _sphere(node, Vector3(0, 2.05 * data.scale * SC.VILLAIN_SCALE_MULT, 0.34 * data.scale * SC.VILLAIN_SCALE_MULT), 0.34,
			Color(0.92, 0.9, 0.86))
		mask.scale = Vector3(0.9, 1.1, 0.6)
		for side in [-1.0, 1.0]:
			var eye := _sphere(node, Vector3(side * 0.13, 2.12 * data.scale * SC.VILLAIN_SCALE_MULT,
				0.52 * data.scale * SC.VILLAIN_SCALE_MULT), 0.055, Color.WHITE)
			eye.material_override = _emissive(Color(1.0, 0.15, 0.15), 3.0)
	if data.id == "reaper":
		var scythe := _box(node, Vector3(1.15, 1.9, 0.3), Vector3(0.09, 3.1, 0.09),
			Color(0.3, 0.22, 0.14))
		scythe.rotation.z = 0.35
		var blade := _box(node, Vector3(1.75, 3.35, 0.3), Vector3(0.06, 0.4, 1.7),
			Color(0.82, 0.86, 0.92))
		blade.rotation.x = 0.2
	var nameplate := Label3D.new()
	nameplate.text = "%s\n%s" % [data.name, data.title]
	nameplate.font_size = 56
	nameplate.pixel_size = 0.008
	nameplate.modulate = Color(1.0, 0.85, 0.6)
	nameplate.outline_size = 9
	nameplate.outline_modulate = Color(0, 0, 0, 0.85)
	nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nameplate.no_depth_test = true
	nameplate.position = Vector3(0, 3.0, 0)
	node.add_child(nameplate)
	var enemy := {"node": node, "boss": true, "villain": data, "anim": anim, "nameplate": nameplate,
		"wild": false, "hp": data.hp, "max_hp": data.hp, "speed": 3.1,
		"damage": data.damage, "xp": data.xp, "attack_cd": 0.0,
		"phase": randf() * TAU, "slow_timer": 0.0, "ability_cd": 3.5,
		"introduced": false, "enraged": false,
		"bar_frac": 1.0, "bar_ghost": 1.0, "bar_ghost_delay": 0.0, "bar_alpha": 0.0}
	_build_enemy_bar(enemy)
	enemy.bar_y = 2.7
	enemies.append(enemy)
	return enemy


func _build_tree_spirit(parent: Node3D) -> void:
	var bark := Color(0.36, 0.25, 0.16)
	_box(parent, Vector3(0, 1.7, 0), Vector3(1.15, 2.6, 0.85), bark)
	_box(parent, Vector3(0, 3.35, 0), Vector3(0.8, 0.85, 0.75), bark)
	for side in [-1.0, 1.0]:
		var eye := _sphere(parent, Vector3(side * 0.2, 3.45, 0.4), 0.1, Color.WHITE)
		eye.material_override = _emissive(Color(0.65, 1.0, 0.45), 2.8)
		var antler := _box(parent, Vector3(side * 0.55, 4.15, 0), Vector3(0.14, 1.2, 0.14),
			bark)
		antler.rotation.z = side * -0.55
		var branch := _box(parent, Vector3(side * 0.85, 4.45, 0), Vector3(0.1, 0.8, 0.1),
			bark)
		branch.rotation.z = side * -1.05
		var arm := _box(parent, Vector3(side * 1.05, 1.9, 0), Vector3(0.42, 2.1, 0.42), bark)
		arm.rotation.z = side * 0.22
		_box(parent, Vector3(side * 0.38, 0.55, 0), Vector3(0.5, 1.1, 0.55), bark)
		var leaves := _sphere(parent, Vector3(side * 0.9, 4.5, 0), 0.75, Color(0.2, 0.48, 0.22))
		leaves.scale.y = 0.7
	var axe := _box(parent, Vector3(1.55, 1.5, 0.3), Vector3(0.14, 1.7, 0.14),
		Color(0.42, 0.29, 0.17))
	axe.rotation.z = 0.4
	_box(parent, Vector3(1.85, 2.2, 0.3), Vector3(0.12, 0.75, 0.65), Color(0.3, 0.62, 0.28))
	_box(parent, Vector3(-1.5, 1.8, 0.35), Vector3(0.16, 1.5, 1.05), bark)


func _build_golem(parent: Node3D) -> void:
	var rock := Color(0.45, 0.44, 0.46)
	_box(parent, Vector3(0, 2.3, 0), Vector3(2.0, 2.4, 1.4), rock)
	_box(parent, Vector3(0, 3.95, 0), Vector3(1.0, 0.9, 0.95), rock.darkened(0.12))
	for side in [-1.0, 1.0]:
		var eye := _sphere(parent, Vector3(side * 0.24, 4.05, 0.5), 0.1, Color.WHITE)
		eye.material_override = _emissive(Color(0.4, 0.9, 0.95), 2.8)
		_box(parent, Vector3(side * 1.55, 2.2, 0), Vector3(0.85, 2.6, 0.85), rock)
		_box(parent, Vector3(side * 0.6, 0.75, 0), Vector3(0.85, 1.5, 0.9), rock.darkened(0.08))
		var crystal := _sphere(parent, Vector3(side * 1.1, 3.7, -0.4), 0.42, Color.WHITE)
		crystal.scale = Vector3(0.6, 1.6, 0.6)
		crystal.material_override = _emissive(Color(0.4, 0.9, 0.95), 1.9)
		glow_mats.append(crystal.material_override)
	var core := _sphere(parent, Vector3(0, 2.5, 0.75), 0.42, Color.WHITE)
	core.material_override = _emissive(Color(0.45, 0.95, 1.0), 2.7)
	glow_mats.append(core.material_override)


func _villain_ability(enemy: Dictionary, dist: float) -> void:
	var data: Dictionary = enemy.villain
	var pos: Vector3 = enemy.node.position
	var to_player: Vector3 = player.position - pos
	to_player.y = 0
	match data.id:
		"kobold_lord", "golem", "reaper":
			_play_anim(enemy.anim, "2H_Melee_Attack_Spin", 1.2)
			_actor_swipe(enemy.node, data.accent, 1.7, 0.42, 0.3)
			_play_sfx("fireball_impact", 0.75)
			shake = minf(shake + 0.6, 1.0)
			_burst(pos + Vector3(0, 0.6, 0), data.accent)
			if dist < 6.0 and grounded:
				_hurt_player(enemy.damage, to_player)
		"arcane_lady", "ice_lich":
			_play_anim(enemy.anim, "Spellcast_Shoot", 1.4)
			_play_sfx("lightning_zap", 0.85)
			var orb := Node3D.new()
			orb.position = pos + Vector3(0, 1.9, 0)
			add_child(orb)
			var core := _sphere(orb, Vector3.ZERO, 0.34, Color.WHITE)
			core.material_override = _emissive(data.accent, 2.6)
			enemy_projectiles.append({"node": orb,
				"vel": (player.position + Vector3(0, 1.3, 0) - orb.position).normalized() * 17.0,
				"damage": enemy.damage, "ttl": 3.0,
				"effect": "paralysis" if data.id == "ice_lich" else "poison",
				"effect_chance": 0.40, "effect_sec": 2.2 if data.id == "ice_lich" else 10.0})
		"orc_brute", "gargoyle", "tree_ent":
			_play_sfx("fireball_impact", 0.65)
			shake = minf(shake + 0.8, 1.0)
			_burst(pos + Vector3(0, 0.5, 0), data.accent)
			if dist < 7.5 and grounded:
				_hurt_player(enemy.damage, to_player)
		"skull_mask":
			enemy.node.position = player.position - to_player.normalized() * 2.2
			enemy.node.rotation.y = atan2(to_player.x, to_player.z)
			_play_anim(enemy.anim, "1H_Melee_Attack_Stab", 1.6)
			_actor_swipe(enemy.node, data.accent, 1.7, 0.42, 0.3)
			_play_sfx("dash_slash", 1.2)
			_hurt_player(enemy.damage * 0.85, to_player)
			if survival and randf() < 0.45 and not dead:
				survival.apply_effect("dazed", 5.0)
				_show_message("The Skull Mask's stab leaves you DAZED!")
		"dark_knight":
			# Dash combo straight at the player.
			enemy.node.position += to_player.normalized() * minf(dist - 1.6, 7.0)
			enemy.node.rotation.y = atan2(to_player.x, to_player.z)
			_play_anim(enemy.anim, "2H_Melee_Attack_Spin", 1.5)
			_actor_swipe(enemy.node, data.accent, 1.7, 0.42, 0.3)
			_play_sfx("dash_slash")
			if dist < 9.0:
				_hurt_player(enemy.damage * 0.9, to_player)
		"necromancer":
			_play_anim(enemy.anim, "Spellcast_Raise", 1.3)
			_play_sfx("frost_nova", 0.75)
			for i in 2:
				_spawn_enemy(false, pos + Vector3(randf_range(-4, 4), 0,
					randf_range(-4, 4)), 0.9, true)
			_burst(pos + Vector3(0, 1.6, 0), Color(0.6, 0.95, 0.6))
		"brute":
			_play_anim(enemy.anim, "2H_Melee_Attack_Chop", 1.1)
			_actor_swipe(enemy.node, data.accent, 1.7, 0.42, 0.3)
			_play_sfx("fireball_impact", 0.7)
			shake = minf(shake + 0.7, 1.0)
			_vfx_particles(pos + Vector3(0, 0.4, 0), Color(0.75, 0.65, 0.5),
				"res://assets/vfx/smoke_04.png", 42, 8.0, 0.8, 180.0, Vector3.UP,
				Vector3(0, 3, 0), 1.1)
			if dist < 6.5 and grounded:
				_hurt_player(enemy.damage, to_player)
		"archer":
			_play_anim(enemy.anim, "1H_Ranged_Shoot", 1.4)
			_play_sfx("dash_slash", 1.5)
			var node := Node3D.new()
			node.position = pos + Vector3(0, 1.6, 0)
			add_child(node)
			_box(node, Vector3.ZERO, Vector3(0.07, 0.07, 1.1), Color(0.5, 0.36, 0.2))
			node.look_at(player.position + Vector3(0, 1.3, 0))
			enemy_projectiles.append({"node": node,
				"vel": (player.position + Vector3(0, 1.3, 0) - node.position).normalized() * 24.0,
				"damage": enemy.damage, "ttl": 2.5})
		"tree_spirit":
			_play_sfx("frost_shatter", 0.8)
			# Root snare: roots burst around the player and slow them.
			for i in 6:
				var a := i * TAU / 6.0
				_box(self, player.position + Vector3(cos(a) * 1.2, 0.7, sin(a) * 1.2),
					Vector3(0.3, 1.5, 0.3), Color(0.36, 0.25, 0.16))
			snare_timer = 2.2
			if survival:
				survival.apply_effect("paralysis", 1.6)
			_show_message("Roots snare and paralyse you!")
			if dist < 7.0:
				_hurt_player(enemy.damage * 0.7, to_player)
		"ambermaw_canyon_king", "sahra_dust_crowned":
			# Dust devil spin-dash: telegraphed burst, closes distance.
			_play_anim(enemy.anim, "2H_Melee_Attack_Spin", 1.35)
			_actor_swipe(enemy.node, data.accent, 1.7, 0.42, 0.3)
			_play_sfx("dash_slash", 0.8)
			shake = minf(shake + 0.55, 1.0)
			_burst(pos + Vector3(0, 0.7, 0), data.accent)
			enemy.node.position += to_player.normalized() \
				* minf(dist - 1.8, 7.5)
			enemy.node.rotation.y = atan2(to_player.x, to_player.z)
			if dist < 10.0 and grounded:
				_hurt_player(enemy.damage * 0.9, to_player)
			_show_message("%s rides the dust at you — dodge!" % data.name)
		"sleetmother_warden":
			# Lullaby shard: slow ice orb that paralyses on hit.
			_play_anim(enemy.anim, "Spellcast_Shoot", 1.2)
			_play_sfx("frost_nova", 0.85)
			var orb2 := Node3D.new()
			orb2.position = pos + Vector3(0, 1.9, 0)
			add_child(orb2)
			var core2 := _sphere(orb2, Vector3.ZERO, 0.36, Color.WHITE)
			core2.material_override = _emissive(data.accent, 2.8)
			enemy_projectiles.append({"node": orb2,
				"vel": (player.position + Vector3(0, 1.3, 0) - orb2.position).normalized() * 15.0,
				"damage": enemy.damage, "ttl": 3.2,
				"effect": "paralysis", "effect_chance": 0.5, "effect_sec": 2.0})
		"karg_deep_delver":
			# Delver quake: telegraphed ground slam (ring = radius_m).
			_play_anim(enemy.anim, "2H_Melee_Attack_Chop", 1.1)
			_actor_swipe(enemy.node, data.accent, 1.7, 0.42, 0.3)
			_play_sfx("fireball_impact", 0.65)
			shake = minf(shake + 0.75, 1.0)
			_burst(pos + Vector3(0, 0.5, 0), data.accent)
			if dist < 6.5 and grounded:
				_hurt_player(enemy.damage, to_player)
			_show_message("Karg slams the singing stone — jump the quake!")
		"varo_bell_thief":
			# Bell toll: sonic ring + the fallen answer (2 skeleton adds).
			_play_anim(enemy.anim, "Spellcast_Raise", 1.2)
			_play_sfx("res://assets/audio/sfx/bell_toll.ogg", 0.9)
			shake = minf(shake + 0.45, 1.0)
			_burst(pos + Vector3(0, 1.6, 0), data.accent)
			for i in 2:
				_spawn_enemy(false, pos + Vector3(randf_range(-4, 4), 0,
					randf_range(-4, 4)), 0.9, true)
			if dist < 9.0 and grounded:
				_hurt_player(enemy.damage * 0.85, to_player)
			_show_message("Varo tolls the stolen bell — the fallen answer!")
		"mirela_reedwater_poacher":
			# Reedwater snare: roots burst around the player and slow them.
			_play_anim(enemy.anim, "Spellcast_Raise", 1.25)
			_play_sfx("frost_shatter", 0.7)
			for i in 6:
				var a := i * TAU / 6.0
				_box(self, player.position + Vector3(cos(a) * 1.2, 0.7,
					sin(a) * 1.2), Vector3(0.24, 1.5, 0.24),
					Color(0.30, 0.48, 0.34))
			snare_timer = 2.0
			if dist < 7.5:
				_hurt_player(enemy.damage * 0.8, to_player)
			_show_message("Mirela's snare-line tangles your ankles!")
		"fenwick_scarecrow_king":
			# Straw cyclone: telegraphed spin-dash through the wheat.
			_play_anim(enemy.anim, "2H_Melee_Attack_Spin", 1.4)
			_actor_swipe(enemy.node, data.accent, 1.7, 0.42, 0.3)
			_play_sfx("dash_slash", 0.85)
			shake = minf(shake + 0.5, 1.0)
			_burst(pos + Vector3(0, 0.9, 0), data.accent)
			enemy.node.position += to_player.normalized() \
				* minf(dist - 1.8, 7.5)
			enemy.node.rotation.y = atan2(to_player.x, to_player.z)
			if dist < 10.0 and grounded:
				_hurt_player(enemy.damage * 0.95, to_player)
			_show_message("Fenwick spins through the wheat — dodge the straw!")
		"orun_vine_sentinel":
			# Vine lash: telegraphed root snare (ring = 8.5 m authored).
			_play_anim(enemy.anim, "Spellcast_Raise", 1.25)
			_play_sfx("frost_shatter", 0.7)
			for i in 8:
				var a := i * TAU / 8.0
				_box(self, player.position
					+ Vector3(cos(a) * 1.4, 0.8, sin(a) * 1.4),
					Vector3(0.26, 1.7, 0.26), Color(0.20, 0.48, 0.26))
			snare_timer = 2.2
			if survival and randf() < 0.5 and not dead:
				survival.apply_effect("paralysis", 1.4)
			if dist < 8.5:
				_hurt_player(enemy.damage * 0.85, to_player)
			_show_message("Orun's vine-lash roots you — break free!")
		"vesskar_rootbound_king":
			# Rootbound quake: telegraphed ground slam (ring = 9.0 m).
			_play_anim(enemy.anim, "2H_Melee_Attack_Chop", 1.1)
			_actor_swipe(enemy.node, data.accent, 1.7, 0.42, 0.3)
			_play_sfx("fireball_impact", 0.65)
			shake = minf(shake + 0.85, 1.0)
			_burst(pos + Vector3(0, 0.5, 0), data.accent)
			for i in 10:
				var a2 := i * TAU / 10.0
				_box(self, pos + Vector3(cos(a2) * 5.5, 0.7, sin(a2) * 5.5),
					Vector3(0.34, 1.5, 0.34), Color(0.30, 0.42, 0.22))
			if dist < 9.0 and grounded:
				_hurt_player(enemy.damage, to_player)
			_show_message("Vesskar slams the rooted throne — jump the quake!")
		"vorath_cinder_herald":
			# Cinder eruption: telegraphed ground slam (ring = 9.0 m).
			_play_anim(enemy.anim, "Spellcast_Raise", 1.25)
			_play_sfx("fireball_cast", 0.85)
			shake = minf(shake + 0.7, 1.0)
			_burst(pos + Vector3(0, 0.6, 0), data.accent)
			for i in 8:
				var av := i * TAU / 8.0
				var spike := _box(self, pos + Vector3(cos(av) * 5.0, 0.8,
					sin(av) * 5.0), Vector3(0.34, 1.7, 0.34),
					Color(0.14, 0.12, 0.12))
				spike.rotation.z = cos(av) * 0.4
				spike.rotation.x = -sin(av) * 0.4
			if dist < 9.0 and grounded:
				_hurt_player(enemy.damage * 0.9, to_player)
			_show_message("Vorath erupts the black glass — jump the ring!")
		"pyrax_caldera_tyrant":
			# Magma quake: telegraphed ground slam (ring = 9.5 m).
			_play_anim(enemy.anim, "2H_Melee_Attack_Chop", 1.1)
			_actor_swipe(enemy.node, data.accent, 1.7, 0.42, 0.3)
			_play_sfx("fireball_impact", 0.6)
			shake = minf(shake + 0.9, 1.0)
			_burst(pos + Vector3(0, 0.6, 0), data.accent)
			var ring2 := MeshInstance3D.new()
			var torus2 := TorusMesh.new()
			torus2.inner_radius = 0.93
			torus2.outer_radius = 1.0
			torus2.rings = 40
			torus2.ring_segments = 8
			torus2.material = _emissive(Color(1.0, 0.42, 0.1), 2.6)
			ring2.mesh = torus2
			ring2.position = pos + Vector3(0, 0.5, 0)
			add_child(ring2)
			effects.append({"node": ring2, "ttl": 0.8, "max_ttl": 0.8,
				"grow": 11.0})
			if dist < 9.5 and grounded:
				_hurt_player(enemy.damage, to_player)
			_show_message("Pyrax slams the caldera's throat — jump the quake!")
		"vey_gale_warden":
			# Gale burst: telegraphed wind slam (ring = 9.0 m).
			_play_anim(enemy.anim, "Spellcast_Raise", 1.25)
			_play_sfx("dash_slash", 0.9)
			shake = minf(shake + 0.65, 1.0)
			_burst(pos + Vector3(0, 0.8, 0), data.accent)
			for i in 8:
				var ag := i * TAU / 8.0
				var gust := _box(self, pos + Vector3(cos(ag) * 5.0, 0.9,
					sin(ag) * 5.0), Vector3(0.30, 1.6, 0.30),
					Color(0.55, 0.92, 0.95))
				gust.rotation.z = cos(ag) * 0.5
				gust.rotation.x = -sin(ag) * 0.5
			if dist < 9.0 and grounded:
				_hurt_player(enemy.damage * 0.9, to_player)
			_show_message("Vey bursts the gale outward — jump the ring!")
		"aureth_skyreef_sovereign":
			# Gale cyclone: telegraphed spin (ring = 10.0 m).
			_play_anim(enemy.anim, "2H_Melee_Attack_Spin", 1.3)
			_actor_swipe(enemy.node, data.accent, 1.7, 0.42, 0.3)
			_play_sfx("dash_slash", 0.85)
			shake = minf(shake + 0.85, 1.0)
			_burst(pos + Vector3(0, 0.8, 0), data.accent)
			var ring3 := MeshInstance3D.new()
			var torus3 := TorusMesh.new()
			torus3.inner_radius = 0.93
			torus3.outer_radius = 1.0
			torus3.rings = 40
			torus3.ring_segments = 8
			torus3.material = _emissive(Color(0.45, 0.92, 1.0), 2.6)
			ring3.mesh = torus3
			ring3.position = pos + Vector3(0, 0.6, 0)
			add_child(ring3)
			effects.append({"node": ring3, "ttl": 0.8, "max_ttl": 0.8,
				"grow": 12.0})
			if dist < 10.0 and grounded:
				_hurt_player(enemy.damage, to_player)
			_show_message("Aureth spins the cyclone — jump the ring!")
		"lava_knight":
			_play_anim(enemy.anim, "2H_Melee_Attack_Chop", 1.2)
			_actor_swipe(enemy.node, data.accent, 1.7, 0.42, 0.3)
			_play_sfx("fireball_cast", 0.8)
			_play_sfx("fireball_impact")
			# Fire wave ring expanding from the knight.
			var ring := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = 0.93
			torus.outer_radius = 1.0
			torus.rings = 40
			torus.ring_segments = 8
			torus.material = _emissive(Color(1.0, 0.42, 0.1), 2.6)
			ring.mesh = torus
			ring.position = pos + Vector3(0, 0.5, 0)
			add_child(ring)
			effects.append({"node": ring, "ttl": 0.8, "max_ttl": 0.8, "grow": 10.0})
			if dist < 8.5 and grounded:
				_hurt_player(enemy.damage, to_player)


func _hurt_player(amount: float, from_dir: Vector3, source := "") -> void:
	if creative:
		return  # invincible + no fall damage
	if dead:
		return
	# B1: the castle-edge fall is not dodgeable/dashable. It used to be
	# swallowed by i-frames after _fall_death_done latched, leaving the
	# player falling forever with no death screen and no respawn.
	if source != "fall" and (hurt_cooldown > 0.0 or dash_timer > 0.0):
		return
	# Lane U2 haven ward: no HP is lost in a safe haven. Consented duel
	# hits and the castle-edge fall are the only exceptions.
	if pvp and pvp.in_safe and source not in ["duel", "fall"]:
		if _ward_msg_cd <= 0.0:
			_ward_msg_cd = 2.5
			_show_message("The %s haven ward turns the blow aside — no HP lost here." % pvp.safe_name)
		return
	if source != "fall" and dodge_timer > 0.0 and CombatFXRef.dodge_invulnerable(0.42 - dodge_timer):
		var pd: Dictionary = CombatFXRef.perfect_dodge(0.42 - dodge_timer)
		if bool(pd.perfect):
			_show_message("PERFECT DODGE!")
			stamina = minf(stamina_max, stamina + float(pd.stamina_refund))
			_hitstop_kind("perfect_dodge")
			CombatFXRef.spawn_afterimage(self, player_model,
				Color(0.75, 0.95, 1.0), 0.45)
		else:
			_show_message("Dodged!")
		return
	_ensure_combat_hud()
	if dmg_indicator:
		dmg_indicator.show_hit(
			CombatFXRef.damage_bearing(from_dir, cam_yaw),
			clampf(amount / 22.0, 0.35, 1.3))
	hurt_cooldown = 0.5
	var dealt := amount
	if blocking:
		_bump_stat("blocks")
		# Lane W2: per-shield block/parry stats + armour block bonus.
		var shield_stats: Dictionary = BBWeaponsArmourRef.shield_stats(_shield_key())
		var resolved: Dictionary = BBWeaponsArmourRef.shield_block_result(
			_shield_key(), elapsed - block_press_time,
			float(w2_mods.get("block_bonus", 0.0)))
		dealt = amount * float(resolved.get("damage_mult", 1.0))
		if str(shield_stats.special) == "mana":
			mana = minf(mana_max, mana + 6.0)
		if str(shield_stats.special) == "thorns" \
				and str(resolved.get("result", "")) == "block":
			for foe in enemies.duplicate():
				if foe.node.position.distance_to(player.position) < 3.4:
					_damage_enemy(foe, 6.0 + level * 1.5,
						(foe.node.position - player.position).normalized() * 0.7,
						Color(0.9, 0.6, 0.3))
					break
		if str(resolved.get("result", "")) == "parry":
			CombatFXRef.parry_flash(self, player.position + Vector3(0, 1.4, 0), -from_dir)
			var tier: Dictionary = CombatFXRef.parry_tier(
				elapsed - (elapsed - block_press_time)
					/ maxf(0.2, float(shield_stats.parry_mult)), elapsed)
			_show_message("PERFECT PARRY!" if str(tier.tier) == "perfect" else "PARRY!")
			stamina = minf(stamina_max, stamina + float(tier.stamina_refund))
			_riposte_until = elapsed + float(tier.riposte_window) \
				* (1.5 if str(shield_stats.special) == "riposte" else 1.0)
			_hitstop_kind("parry")
			shake_rig.add(0.32, from_dir)
			# Stagger attackers in front: cancels their wind-up.
			for foe in enemies:
				var to_foe: Vector3 = foe.node.position - player.position
				to_foe.y = 0.0
				if to_foe.length() < 4.2:
					foe["stagger_timer"] = float(tier.stagger)
					foe["windup_timer"] = 0.0
					if foe.has("telegraph") and is_instance_valid(foe.telegraph):
						foe.telegraph.finish()
						foe.erase("telegraph")
					_play_anim(foe.anim, "Hit_A", 1.1)
			if audio:
				audio.play_parry()
		else:
			CombatFXRef.block_spark(self, player.position + Vector3(0, 1.4, 0), -from_dir)
			if audio:
				audio.play_block()
		stamina = maxf(0.0, stamina - (survival.block_stamina_cost(12.0) if survival else 12.0) * float(shield_stats.stamina_mult))
		BBEconomyDepthRef.wear_gear(economy_state, "armour", 0.40)  # U1: blocks wear gear
		_play_anim(player_anim, "Block_Hit", 1.5)
		_play_sfx("hit_metal", 1.15)
		_burst(player.position + Vector3(0, 1.4, 0), Color(1.0, 0.9, 0.55))
		shake_rig.add(0.22, from_dir)
		_hitstop_kind("block")
	else:
		_play_anim(player_anim, "Hit_A", 1.4)
		_play_sfx("hurt")
		shake_rig.add(clampf(0.3 + amount / 55.0, 0.3, 0.85), from_dir)
		hurt_flash_alpha = clampf(0.3 + amount / 90.0, 0.3, 0.62)
		_hitstop_kind("hurt", amount)
	var _ward: Dictionary = BBEconomyDepthRef.enchant_effect(economy_state, "armour")
	dealt = maxf(1.0, dealt - float(BBEconomyRef.UPGRADE_TIERS[clampi(armor_tier, 0, BBEconomyRef.UPGRADE_TIERS.size() - 1)].defense_bonus) * BBEconomyDepthRef.gear_effectiveness(economy_state, "armour") - float(w2_mods.get("defense_flat", 0.0)) - (float(_ward.value) if str(_ward.stat) == "ward_flat" else 0.0))
	BBEconomyDepthRef.wear_gear(economy_state, "armour", 0.5)
	if survival:
		dealt = maxf(1.0, dealt * survival.damage_taken_mult())
	var _hp_before := player_hp
	player_hp -= dealt
	battle_tracker.record_damage_taken(elapsed, dealt)  # Lane U3
	if pvp and source == "duel" and pvp.duel_active():
		player_hp = BBPvpRef.clamp_duel_hp(str(pvp.duel.mode), player_hp,
			player_max_hp, pvp.in_safe)
		if BBPvpRef.duel_decided(str(pvp.duel.mode), _hp_before, player_hp,
				player_max_hp, pvp.in_safe):
			_finish_duel("opponent", "You yielded the %s duel." % BBPvpRef.mode_label(str(pvp.duel.mode)))
	if survival and source not in ["duel", "fall"] and player_hp > 0.0:
		var injury: Dictionary = survival.on_hurt(dealt, blocking)
		for injury_msg in injury.get("messages", []):
			_show_message(str(injury_msg))
			_chat_system(str(injury_msg))
	knockback_vel = from_dir.normalized() * (2.0 if blocking else 5.5)
	_damage_number(player.position + Vector3(0, 2.7, 0), dealt, Color(1.0, 0.35, 0.3))
	_burst(player.position + Vector3(0, 1.3, 0), Color(0.95, 0.3, 0.25))
	if player_hp <= 0.0:
		_die_player("the fall" if source == "fall" else \
			("the caldera's lava" if source == "lava" else "battle"))
	_update_hud()


## Clear every transient action/travel state that must not survive
## death, respawn, quit-to-menu or load: a charged sword skill, aim,
## lock-on, dash/dodge/attack timers, fall velocity, mount/glide/
## swim/climb/grapple/vehicle/house contexts. Without this a fall
## death respawned at the shrine still carrying -38 m/s vertical
## velocity, and a death while charging left the charge live.
func _reset_transient_state() -> void:
	if charging:
		_cancel_charge()
	aiming = false
	charge_power = 0.0
	charge_pull = 0.0
	locked_target = {}
	blocking = false
	attack_timer = 0.0
	cast_timer = 0.0
	dash_timer = 0.0
	dodge_timer = 0.0
	hurt_cooldown = 0.0
	snare_timer = 0.0
	sprint_toggled = false
	knockback_vel = Vector3.ZERO
	move_velocity = Vector3.ZERO
	vertical_vel = 0.0
	grounded = true
	mounted = false
	horse_hop_y = 0.0
	horse_hop_vel = 0.0
	gliding = false
	climbing = {}
	grappling = {}
	active_vehicle = {}
	inside_house = {}
	submerged = false
	breath = 100.0
	swim_depth_now = -1.0


## Close gameplay panels so the death screen never stacks over a
## shop/dialogue/map and respawn never recaptures the mouse while a
## panel still owns it (soft-lock: panel open, cursor captured).
func _close_panels_for_death() -> void:
	if shop_screen and shop_screen.is_open:
		shop_screen.close()
	if crafting_screen and crafting_screen.is_open():
		crafting_screen.close()
	if skill_tree_screen and skill_tree_screen.visible:
		skill_tree_screen.close()
	if skill_slots_screen and skill_slots_screen.visible:
		skill_slots_screen.close()
	if map_open:
		_toggle_map(false)
	if lore_open:
		lore_open = false
		if lore_panel:
			lore_panel.visible = false
		if lore_label:
			lore_label.visible = false
	if _chat_active:
		_close_chat()
	if story and story.is_open():
		story.close_dialogue()
	if traversal and traversal.travel_panel_open():
		traversal.close_travel_panel()
	if menu_screen and menu_screen.visible:
		_close_main_menu()
	if inventory_layer:
		inventory_layer.visible = false
	if skills_layer:
		skills_layer.visible = false


## B1: the one player-death flow. Idempotent (dead latch), shatters
## into SAO-style shards, shows ONE death screen whose buttons all
## work, and saves so the death count survives the respawn reload.
func _die_player(cause: String) -> void:
	if dead:
		return
	player_hp = 0.0
	dead = true
	_reset_transient_state()
	_close_panels_for_death()
	if pvp and pvp.duel_busy():
		_finish_duel("opponent", "Death ends the duel.")
	stats.deaths = int(stats.deaths) + 1
	_play_anim(player_anim, "Death_A")
	_death_shards(player.position + Vector3(0, 1.1, 0),
		Color(0.65, 0.9, 1.0))
	_play_sfx("frost_shatter", 0.9)
	# Rebuild every death: the cached screen baked in the FIRST
	# death's floor/cause, so later deaths reported the wrong floor.
	if death_screen:
		ui_layer.remove_child(death_screen)
		death_screen.free()
	death_screen = UiKitRef.make_death_screen(
		{"floor": floor_num, "cause": cause,
		"xp_penalty": 0, "gold_penalty": 0},
		{"respawn": func() -> void: _respawn_player(),
		"quit_menu": func() -> void: _quit_to_menu()})
	ui_layer.add_child(death_screen)
	death_screen.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dive_label.visible = false
	# The death screen carries the respawn action; the old standalone
	# button duplicated it on top of the panel.
	respawn_button.visible = false
	_show_message("YOU DIED on Floor %d. Press R to respawn." % floor_num)
	# Deliberately no _save_game() here: it would overwrite slot 1 with
	# a 0-HP corpse state and destroy the player's manual save.


## In-place respawn (no scene reload back to the creator): restore
## vitals, clear death/debuffs/aggro, teleport to spawn (nearest
## unlocked shrine on Floor 1 when one is attuned), hide the death
## screen and persist so the death count survives.
var _respawning := false
func _respawn_player() -> void:
	if _respawning or not dead:
		return
	_respawning = true
	var corpse_pos := player.position
	dead = false
	_fall_death_done = false
	_reset_transient_state()
	player_hp = player_max_hp
	mana = mana_max
	stamina = stamina_max
	exhausted = false
	for key in cooldowns:
		cooldowns[key] = 0.0
	if survival:
		survival.effects.clear()
	# Reset only the fight that killed you: enemies engaged near the
	# corpse go home at full HP with wind-ups/telegraphs/enrage
	# cleared (a boss kept its enraged speed/damage at full HP
	# before). Damaged enemies elsewhere keep their damage: dying
	# must not heal a distant quest target or boss for free.
	for enemy in enemies:
		if not (enemy.has("node") and is_instance_valid(enemy.node)):
			continue
		var flat: Vector3 = enemy.node.position - corpse_pos
		flat.y = 0.0
		if flat.length() > 55.0:
			continue
		enemy.attack_cd = maxf(float(enemy.get("attack_cd", 0.0)), 1.2)
		enemy["windup_timer"] = 0.0
		enemy["ability_windup"] = 0.0
		enemy["flee_until"] = -1.0
		enemy["slow_timer"] = 0.0
		enemy["stagger_timer"] = 0.0
		if enemy.has("telegraph") and is_instance_valid(enemy.telegraph):
			enemy.telegraph.finish()
			enemy.erase("telegraph")
		if float(enemy.get("hp", 0.0)) < float(enemy.get("max_hp", 0.0)):
			enemy.hp = enemy.max_hp
			if enemy.has("home"):
				enemy.node.position = enemy.home
		if enemy.get("enraged", false):
			enemy.enraged = false
			if enemy.has("base_speed"):
				enemy.speed = float(enemy.base_speed)
			if enemy.has("base_damage"):
				enemy.damage = float(enemy.base_damage)
		if party:
			party.clear_enemy(_enemy_key(enemy))
	if dungeon and dungeon.active:
		dungeon.exit()
	var spawn := Vector3(0, Terrain.ground_height(0, 27, 0.0), 27)
	if floor_num > 1:
		var zone := _build_floor_zone(floor_num)
		spawn = zone.spawn_pos
	elif traversal:
		var best_d := 1e18
		for shrine in traversal.unlocked_shrines():
			var d: float = player.position.distance_squared_to(shrine.pos3)
			if d < best_d:
				best_d = d
				spawn = shrine.pos3 + Vector3(0, 0.2, 2.0)
	player.position = spawn
	player.rotation.y = PI
	cam_pos = Vector3.ZERO
	if death_screen:
		death_screen.visible = false
	if respawn_button:
		respawn_button.visible = false
	game_state = "playing"
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_play_anim(player_anim, "Idle")
	_respawning = false
	_show_message("You wake at the shrine. Deaths: %d" % int(stats.deaths))
	_update_hud()
	_save_game()  # persist deaths + respawn state (valid, full HP)


## Quit to Menu (death + pause): back to the creator in-place, vitals
## restored so re-diving never starts as a corpse. World/progress stay.
func _quit_to_menu() -> void:
	get_tree().paused = false
	if death_screen:
		death_screen.visible = false
	if pause_screen:
		pause_screen.visible = false
	dead = false
	_respawning = false
	_fall_death_done = false
	_reset_transient_state()
	player_hp = player_max_hp
	mana = mana_max
	stamina = stamina_max
	exhausted = false
	if survival:
		survival.effects.clear()
	game_state = "creator"
	_ensure_deferred("creator")
	creator_layer.visible = true
	if creator_layer.has_meta("ui"):
		(creator_layer.get_meta("ui").root as Control).visible = true
	if dive_label:
		dive_label.visible = false
	if dive_overlay:
		dive_overlay.color.a = 0.0
	hud_layer.visible = false
	_set_bars_visible(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_stage_creator_preview()
	_refresh_creator_info()
	_layout_creator()


# ---- Animals (ANIMAL_DATA in scripts/systems/content_data.gd) --------------


## Flight altitude for a bird at (x, z): terrain heightfield sampled at
## the bird's own position (plus a look-ahead point along `ahead`, so it
## climbs before a hillside, not into it) + a clear flight offset.
## Never a flat world Y: a fixed altitude is underground wherever the
## terrain rises above it (forest flock centre terrain is ~19 m).
func _bird_flight_y(x: float, z: float, offset: float,
		ahead: Vector2 = Vector2.ZERO) -> float:
	return BBWorldRef.bird_flight_y(x, z, offset, ahead)


func _spawn_animal(data: Dictionary, pos: Vector3) -> Dictionary:
	# Birds spawn airborne over the local terrain, whatever Y the caller
	# passed (wild spawns used a flat 9 m, floor fauna offsets use 0).
	if data.get("bird", false):
		pos.y = maxf(pos.y, _bird_flight_y(pos.x, pos.z, 9.5))
	var node := Node3D.new()
	node.position = pos
	add_child(node)
	var s: float = data.scale
	var body_color: Color = data.body
	var legs: Array = []
	if data.get("bird", false):
		var body := _sphere(node, Vector3(0, 0, 0), 0.34 * s + 0.12, body_color)
		body.scale = Vector3(0.85, 0.8, 1.35)
		_sphere(node, Vector3(0, 0.16, 0.42), 0.2, body_color.lightened(0.15))
		_box(node, Vector3(0, 0.12, 0.68), Vector3(0.12, 0.1, 0.3), Color(0.95, 0.7, 0.25))
	else:
		var body := _sphere(node, Vector3(0, 0.95 * s, 0), 0.72 * s, body_color)
		body.scale = Vector3(0.82, 0.85, 1.45)
		var head := _sphere(node, Vector3(0, 1.35 * s, 1.05 * s), 0.4 * s, body_color)
		head.name = "Head"
		_box(node, Vector3(0, 1.2 * s, 1.42 * s), Vector3(0.34 * s, 0.3 * s, 0.4 * s),
			body_color.darkened(0.18))
		for side in [-1.0, 1.0]:
			_sphere(node, Vector3(side * 0.2 * s, 1.48 * s, 1.32 * s), 0.07 * s,
				Color(0.08, 0.07, 0.08))
			var ear := _box(node, Vector3(side * 0.3 * s, 1.78 * s, 0.92 * s),
				Vector3(0.14 * s, 0.42 * s, 0.08 * s), body_color.darkened(0.1))
			ear.rotation.z = side * -0.35
			if data.species in ["Deer", "Ice Stag", "Amber Gazelle"]:
				var antler := _box(node, Vector3(side * 0.34 * s, 2.15 * s, 0.9 * s),
					Vector3(0.09 * s, 0.85 * s, 0.09 * s), Color(0.72, 0.62, 0.48))
				antler.rotation.z = side * -0.5
			if data.species == "Dustmane Lion":
				var mane := _sphere(node, Vector3(0, 1.32 * s, 0.88 * s),
					0.58 * s, Color(0.42, 0.26, 0.12))
				mane.scale = Vector3(1.05, 1.1, 0.75)
			if data.species in ["Stoneback Tortoise", "Frostback Tortoise"]:
				var shell := _sphere(node, Vector3(0, 1.12 * s, -0.05 * s),
					0.78 * s, body_color.darkened(0.28))
				shell.scale = Vector3(0.95, 0.62, 1.25)
			if data.species == "Boar":
				_box(node, Vector3(side * 0.22 * s, 1.05 * s, 1.55 * s),
					Vector3(0.09 * s, 0.3 * s, 0.09 * s), Color(0.92, 0.88, 0.78))
		for lx in [-0.36, 0.36]:
			for lz in [-0.62, 0.62]:
				var leg := _box(node, Vector3(lx * s, 0.42 * s, lz * s),
					Vector3(0.2 * s, 0.85 * s, 0.2 * s), body_color.darkened(0.14))
				legs.append(leg)
		var tail := _box(node, Vector3(0, 1.1 * s, -1.12 * s),
			Vector3(0.18 * s, 0.7 * s, 0.18 * s),
			Color(0.92, 0.9, 0.88) if data.species in ["Fox", "Rabbit"] else body_color.darkened(0.2))
		tail.rotation.x = 0.7
	var wings: Array = []
	if data.get("bird", false):
		for side in [-1.0, 1.0]:
			# Pivot at the shoulder so the flap rotates the whole wing,
			# not a seesaw around the wing box's own centre.
			var pivot := Node3D.new()
			pivot.position = Vector3(side * 0.10, 0.12, 0)
			node.add_child(pivot)
			_box(pivot, Vector3(side * 0.48, 0, 0), Vector3(0.95, 0.06, 0.5),
				body_color.darkened(0.12))
			wings.append(pivot)
	# Perf: static body parts -> 1 vertex-colour mesh; legs/wings
	# stay live for the gait/flap animation. 80 m part LOD.
	PerfRef.merge_static_children(node, legs + wings)
	PerfRef.apply_actor_lod(node, 80.0)
	var animal := {"node": node, "data": data, "hp": data.hp, "max_hp": data.hp,
		"legs": legs, "wings": wings, "state": "graze", "timer": randf_range(1.0, 3.0),
		"target": pos, "phase": randf() * TAU, "pet_cooldown": 0.0,
		"bar_frac": 1.0, "bar_ghost": 1.0, "bar_ghost_delay": 0.0, "bar_alpha": 0.0,
		"boss": false, "flight_offset": randf_range(8.5, 11.5),
		"orbit_radius": randf_range(15.0, 19.0),
		"orbit_dir": 1.0 if randf() < 0.5 else -1.0}
	_build_enemy_bar(animal)
	animal.bar_y = 2.0 * s + 0.4
	animals.append(animal)
	return animal


## Steering avoidance: bend desired direction around the nearest
## collider ahead (fountain, houses, trees) instead of walking into
## it and grinding. Tangent side chosen by cross-product sign so the
## entity flows around whichever side it approached from.
func _steer_avoid(pos: Vector3, dir: Vector3, body_radius: float) -> Vector3:
	if dir.length() < 0.01:
		return dir
	var d := dir.normalized()
	var best: Dictionary = {}
	var best_score := 0.0
	for collider in _nearby_colliders(pos):
		var to_c: Vector3 = collider.pos - pos
		to_c.y = 0
		var dist := to_c.length()
		var reach: float = collider.radius + body_radius + 1.6
		if dist > reach or dist < 0.01:
			continue
		var ahead := d.dot(to_c / dist)
		if ahead < 0.25:
			continue
		var score := ahead * (1.0 - dist / reach)
		if score > best_score:
			best_score = score
			best = collider
	if best.is_empty():
		return d
	var to_best: Vector3 = best.pos - pos
	to_best.y = 0
	var side := signf(d.cross(to_best.normalized()).y)
	if side == 0.0:
		side = 1.0
	var tangent := Vector3(-d.z, 0, d.x) * side
	return (d * 0.35 + tangent * (0.65 + best_score)).normalized()


## Move an NPC/animal with avoidance + collision resolve + unstuck:
## if it barely moved for ~1.2 s while trying, sidestep around the
## blocker (perpendicular burst) and clear the timer.
func _move_entity(entity: Dictionary, node: Node3D, dir: Vector3,
		speed: float, delta: float, body_radius: float) -> Vector3:
	var steered := _steer_avoid(node.position, dir, body_radius)
	var before := node.position
	node.position += steered * speed * delta
	_resolve_collisions(node, body_radius)
	var moved := Vector2(node.position.x - before.x,
		node.position.z - before.z).length()
	if speed > 0.1 and moved < speed * delta * 0.25:
		entity["_stuck_t"] = float(entity.get("_stuck_t", 0.0)) + delta
		if float(entity["_stuck_t"]) > 1.2:
			entity["_stuck_t"] = 0.0
			var side := 1.0 if int(node.get_instance_id()) % 2 == 0 else -1.0
			var perp := Vector3(-steered.z, 0, steered.x) * side
			node.position += perp * 1.4
			_resolve_collisions(node, body_radius)
			if entity.has("target"):
				entity.target = node.position + perp * 6.0 + steered * 4.0
	else:
		entity["_stuck_t"] = 0.0
	return steered


func _update_animals(delta: float) -> void:
	for animal in animals.duplicate():
		var node: Node3D = animal.node
		var data: Dictionary = animal.data
		var to_player: Vector3 = player.position - node.position
		to_player.y = 0
		var dist := to_player.length()
		if dist > 150.0:
			animals.erase(animal)
			if animal.has("bar_root"):
				animal.bar_root.queue_free()
			node.queue_free()
			continue
		animal.pet_cooldown = maxf(0.0, animal.pet_cooldown - delta)
		var tick_delta := PerfRef.throttle_delta(animal, delta, dist,
			sim_distance, bool(data.get("bird", false))
			or dist < 10.0 or (bool(data.hostile) and dist < 26.0))
		if tick_delta <= 0.0:
			continue
		animal.timer -= tick_delta
		var speed := 0.0
		var move_dir := Vector3.ZERO
		if data.get("bird", false):
			# Circling flight around the player. Altitude follows the
			# heightfield under the BIRD (sampled at its orbit target and
			# 7 m ahead along the orbit), never the player's ground and
			# never a flat Y, so hillsides cannot swallow it.
			var dir_sign := float(animal.get("orbit_dir", 1.0))
			animal.phase += tick_delta * 0.55 * dir_sign
			var orbit_r := float(animal.get("orbit_radius", 17.0))
			var tx := player.position.x + cos(animal.phase) * orbit_r
			var tz := player.position.z + sin(animal.phase) * orbit_r
			var tangent := Vector2(-sin(animal.phase),
				cos(animal.phase)) * dir_sign
			var bob := sin(elapsed * 1.7 + animal.phase * 3.0) * 1.2
			var target := Vector3(tx, _bird_flight_y(tx, tz,
				float(animal.get("flight_offset", 9.5)) + bob,
				tangent * 7.0), tz)
			node.position = node.position.lerp(target,
				1.0 - exp(-1.6 * tick_delta))
			# Hard clearance floor while the lerp crosses rising ground:
			# a flying bird is never at/below terrain + 6 m. Landing or
			# perching would be an explicit state, never this fallthrough.
			node.position.y = maxf(node.position.y, _bird_flight_y(
				node.position.x, node.position.z, 6.0))
			node.rotation.y = atan2(tangent.x, tangent.y)
			node.rotation.z = -0.30 * dir_sign  # bank into the turn
			# Flap/glide cycle: strong beats, then a near-flat glide.
			var glide := 0.15 + 0.85 * maxf(0.0,
				sin(elapsed * 0.9 + animal.phase * 5.0))
			var flap := sin(elapsed * 12.0 + animal.phase * 5.0) \
				* 0.80 * glide
			for i in animal.wings.size():
				animal.wings[i].rotation.z = flap * (1.0 if i == 0 else -1.0)
			_update_enemy_bar(animal, tick_delta, dist)
			# BIRDS STOP HERE. Falling through to the ground-animal code
			# below (move_dir == ZERO) snapped node.position.y onto
			# Terrain.ground_height every frame: birds flapping on the
			# ground. That was the bug.
			continue
		if data.hostile and dist < 21.0 and dist > 1.7:
			move_dir = to_player.normalized()
			speed = data.speed
			animal.state = "hunt"
		elif data.hostile and dist <= 1.7:
			animal.state = "bite"
			if animal.timer <= 0.0:
				animal.timer = 1.25
				_hurt_player(9.0, to_player)
				if survival and str(data.species) == "Wolf" \
						and randf() < 0.22 and not dead:
					survival.apply_effect("poison", 10.0)
					_show_message("Wolf bite festers — POISONED! Antidote [7].")
		elif dist < 6.5 and animal.state != "graze":
			move_dir = -to_player.normalized()
			speed = data.speed
			animal.state = "flee"
		elif dist < 4.2 and randf() < tick_delta * 0.35:
			animal.state = "flee"
		else:
			if animal.timer <= 0.0:
				animal.timer = randf_range(2.0, 5.0)
				animal.state = "wander" if randf() < 0.55 else "graze"
				animal.target = node.position + Vector3(randf_range(-16, 16), 0,
					randf_range(-16, 16))
			if animal.state == "wander":
				var to_target: Vector3 = animal.target - node.position
				to_target.y = 0
				if to_target.length() > 0.8:
					move_dir = to_target.normalized()
					speed = data.speed * 0.38
		if move_dir.length() > 0.01:
			move_dir = _move_entity(animal, node, move_dir, speed,
				tick_delta, 0.55)
			node.rotation.y = lerp_angle(node.rotation.y, atan2(move_dir.x, move_dir.z),
				1.0 - exp(-6.0 * tick_delta))
			animal.phase += tick_delta * speed * 2.6
			for i in animal.legs.size():
				animal.legs[i].rotation.x = sin(animal.phase + (i % 2) * PI) * 0.65
			node.position.y = Terrain.ground_height(node.position.x, node.position.z, node.position.y) + absf(sin(animal.phase * 2.0)) * 0.09
		else:
			for leg in animal.legs:
				leg.rotation.x = lerpf(leg.rotation.x, 0.0, 1.0 - exp(-8.0 * tick_delta))
			node.position.y = Terrain.ground_height(node.position.x, node.position.z, node.position.y)
			var head := node.find_child("Head", true, false)
			if head:
				head.position.y = 1.35 * data.scale \
					- (0.34 * data.scale if animal.state == "graze" else 0.0) \
					+ sin(elapsed * 1.8 + animal.phase) * 0.04
		_update_enemy_bar(animal, tick_delta, dist)


func _damage_animal(animal: Dictionary, damage: float) -> void:
	if animal.get("dead", false):
		return  # B1: one hunt, one loot/XP payout
	animal.hp -= damage
	animal.bar_ghost_delay = 0.45
	animal.state = "flee"
	_damage_number(animal.node.position + Vector3(0, 2.2, 0), damage, Color(1.0, 0.9, 0.45))
	if animal.hp <= 0.0:
		_bump_stat("animal_kills")
		animal["dead"] = true
		animal.hp = 0.0
		var pos: Vector3 = animal.node.position
		_death_shards(pos + Vector3(0, 0.8, 0), Color(0.8, 0.95, 0.85))
		animals.erase(animal)
		if animal.has("bar_root"):
			animal.bar_root.queue_free()
		animal.node.queue_free()
		if quests:
			_quest_events(quests.on_kill(str(animal.data.get("id",
				str(animal.data.species).to_lower()))))
		_spawn_loot(pos, "meat", randi_range(8, 16))
		_spawn_xp_orbs(pos, animal.data.xp)
		# Fauna loot table (hide/aether/etc.) by species id, if authored.
		var loot_note := ""
		var species_id := str(animal.data.get("id", ""))
		if species_id != "" and ContentPackRef.has_loot_table(species_id):
			var granted := _grant_loot_items(
				ContentPackRef.roll_loot(species_id).items)
			if not granted.is_empty():
				loot_note = " Loot: " + ", ".join(granted)
		_show_message("%s hunted. +%d XP%s" % [animal.data.species,
			animal.data.xp, loot_note])


# ---- MMORPG foundations: ENet host/join, nameplates, party, chat -----------
# Prototype scope (honest): host/join by IP, synced position/rotation/
# animation + name/level, chat broadcast, party frames. No dedicated
# server, accounts or persistence yet — see README roadmap.

var mp_peer: ENetMultiplayerPeer
var mp_active := false
var remote_players := {}  # peer_id -> {node, anim, label, target_pos, target_rot}
var player_name := "Climber"
# HUD round 4 sizes (single source for _build_* and _layout_hud).
var chat_panel: PanelContainer  # kit panel; "label" meta is RichText
var chat_input: LineEdit
var chat_lines: Array = []
var _chat_active := false  # input open (Enter) vs idle (submit/Esc)
var _chat_idle := 0.0  # s since last message / close, inactive only
var _chat_fade_acc := 0.0  # throttle accumulator for the fade check
var _chat_kit_active_api := false  # UiKit.set_chat_active landed?
var _chat_dimmed := false  # kit idle state already applied
var party_label: Label
var nameplate_label: Label3D
var adventurers: Array = []


func _build_chat(layer: CanvasLayer) -> void:
	# Kit chat: tooled-leather panel + channel tabs + lines + input
	# (metas "label"/"input"/"tabs"; older kit exposes "lines" VBox).
	chat_panel = UiKitRef.make_chat_panel(CHAT_W, CHAT_H)
	chat_panel.position = Vector2(16, 720.0 - 16.0 - CHAT_H)
	chat_panel.size = Vector2(CHAT_W, CHAT_H)
	layer.add_child(chat_panel)
	_chat_kit_active_api = Callable(UiKitRef, "set_chat_active").is_valid()
	chat_input = chat_panel.get_meta("input") as LineEdit
	if chat_input:
		chat_input.visible = false
		if not chat_input.text_submitted.is_connected(_on_chat_submitted):
			chat_input.text_submitted.connect(_on_chat_submitted)
	if chat_panel.has_meta("tabs"):
		# Tabs are mouse-only plaques; never steal keyboard focus
		# from the input / game keys.
		for tab in chat_panel.get_meta("tabs"):
			(tab as Control).focus_mode = Control.FOCUS_NONE
	var party_legacy := _panel(layer, Vector2(16, 126), Vector2(190, 84), Color(0.05, 0.07, 0.1, 0.6))
	party_legacy.visible = false
	party_label = _label(layer, Vector2(28, 132), 13)
	party_label.size = Vector2(168, 72)
	party_label.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0, 0.92))
	party_frames_ui = UiKitRef.make_party_frames(
		[{"name": player_name, "level": level, "hp_frac": 1.0,
		"mp_frac": 1.0, "glyph": "⚔"}], PARTY_W)
	party_frames_ui.position = Vector2(16, 16.0 + PLAYER_FRAME_SIZE.y + 68.0)
	party_frames_ui.visible = false  # solo: no party frame (lane K)
	layer.add_child(party_frames_ui)
	party_label.modulate.a = 0.0
	party_label.visible = false  # legacy; kit party frames render
	# Replay lines pushed before the panel existed (boot streaming:
	# swarm help/bounty lines land in chat_lines first).
	for segment in chat_lines:
		UiKitRef.add_chat_line(chat_panel, str(segment))
	_chat_system("Welcome. [Enter] chat · [M] map · [E] interact")
	_update_party()
	_layout_hud()


func _push_chat(line: String) -> void:
	# Word-wrap long lines into the 4-line chat budget (no ellipsis
	# loss); each new segment goes to the kit panel via add_chat_line
	# (its "label" meta is a RichTextLabel the kit renders itself).
	var segments: Array = []
	var rest := line
	while rest.length() > 38:
		var cut := rest.rfind(" ", 38)
		if cut < 14:
			cut = 38
		segments.append(rest.substr(0, cut))
		rest = "    " + rest.substr(cut).strip_edges()
	segments.append(rest)
	for segment in segments:
		chat_lines.append(segment)
	while chat_lines.size() > 4:
		chat_lines.pop_front()
	# New message: full opacity again; idle fade restarts from here.
	_chat_idle = 0.0
	_chat_dimmed = false
	if chat_panel:
		chat_panel.modulate.a = 1.0
		for segment in segments:
			UiKitRef.add_chat_line(chat_panel, str(segment))
		if not _chat_active:
			_chat_wake()


func _chat_wake() -> void:
	# Briefly full opacity on a new message without opening the
	# input: kit active styling on, input re-hidden. The _process
	# idle timer re-applies the kit idle state after CHAT_IDLE_FADE.
	if _chat_kit_active_api and chat_panel:
		Callable(UiKitRef, "set_chat_active").call(chat_panel, true)
	if chat_input and not _chat_active:
		chat_input.visible = false


func _chat_system(text: String) -> void:
	_push_chat("[System] " + text)


func _set_chat_active(active: bool) -> void:
	# Kit owns input visibility / tab styling when its API is present;
	# panel alpha stays ours (idle-fade timer in _process), so it is
	# re-asserted after the kit call.
	_chat_active = active
	if not chat_panel:
		return
	if _chat_kit_active_api:
		Callable(UiKitRef, "set_chat_active").call(chat_panel, active)
	elif chat_input:
		chat_input.visible = active
	chat_panel.modulate.a = 1.0 if active or _chat_idle < CHAT_IDLE_FADE \
		else CHAT_IDLE_ALPHA


func _open_chat() -> void:
	_ensure_deferred("chat")
	if not chat_input or _chat_active:
		return
	_chat_idle = 0.0
	_chat_dimmed = false
	_set_chat_active(true)
	chat_input.grab_focus()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_chat() -> void:
	_chat_idle = 0.0  # grace period before the panel modulate fades
	_chat_dimmed = true  # kit idle state applied by the call below
	_set_chat_active(false)
	if chat_input:
		chat_input.release_focus()
	if game_state == "playing":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_chat_submitted(text: String) -> void:
	if chat_input:
		chat_input.text = ""
	_close_chat()
	if text.strip_edges() == "":
		return
	var line := "%s: %s" % [player_name, text.strip_edges()]
	_push_chat(line)
	if mp_active:
		_rpc_chat.rpc(line)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_chat(line: String) -> void:
	_push_chat(line)


func _update_party() -> void:
	if party:
		_refresh_party_hud()
	if not party_label:
		return
	var lines := ["PARTY", "◆ %s  Lv%d (you)" % [player_name, level]]
	for peer_id in remote_players:
		lines.append("◆ %s" % remote_players[peer_id].label.text.replace("\n", " "))
	party_label.text = "\n".join(lines)
	var sig := "\n".join(lines) + "|%d|%.2f|%.2f" % [level, player_hp / maxf(1.0, player_max_hp), mana / maxf(1.0, mana_max)]
	if party_frames_ui:
		party_frames_ui.visible = not party and remote_players.size() > 0 \
			and game_state == "playing"
	if party_frames_ui and sig != _party_cache:
		_party_cache = sig
		var members := [{"name": player_name, "level": level,
			"hp_frac": player_hp / maxf(1.0, player_max_hp),
			"mp_frac": mana / maxf(1.0, mana_max), "glyph": "⚔"}]
		for peer_id in remote_players:
			members.append({"name": remote_players[peer_id].label.text.replace("\n", " "),
				"level": 1, "hp_frac": 1.0, "mp_frac": 1.0, "glyph": "◆"})
		var fresh := UiKitRef.make_party_frames(members, PARTY_W)
		fresh.position = party_frames_ui.position
		fresh.visible = not party and remote_players.size() > 0 and game_state == "playing"
		party_frames_ui.get_parent().add_child(fresh)
		party_frames_ui.queue_free()
		party_frames_ui = fresh


func _mp_leave() -> void:
	for peer_id in remote_players.keys():
		if is_instance_valid(remote_players[peer_id].node):
			remote_players[peer_id].node.queue_free()
	remote_players.clear()
	if mp_peer:
		mp_peer.close()
		mp_peer = null
	multiplayer.multiplayer_peer = null
	mp_active = false
	_update_party()


## MP status that is actually visible on the select screen (the
## in-game message label is hidden outside "playing").
func _mp_status(text: String) -> void:
	_show_message(text)
	if creator_layer and creator_layer.has_meta("ui"):
		var ui: Dictionary = creator_layer.get_meta("ui")
		if ui.has("mp_status"):
			(ui.mp_status as Label).text = text


func _mp_host() -> void:
	_mp_leave()
	mp_peer = ENetMultiplayerPeer.new()
	var err := mp_peer.create_server(MP_PORT, 16)
	if err != OK:
		_mp_status("Host failed (port %d busy?)" % MP_PORT)
		return
	multiplayer.multiplayer_peer = mp_peer
	mp_active = true
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
	if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if not multiplayer.server_disconnected.is_connected(_mp_leave):
		multiplayer.server_disconnected.connect(_mp_leave)
	_chat_system("Hosting on port %d — friends join with your IP." % MP_PORT)
	_mp_status("Hosting on port %d! Share your IP; friends use "
		% MP_PORT + "Join Game. Diving in…")
	if game_state == "creator":
		_start_dive()


func _mp_join(ip: String) -> void:
	var host := ip.strip_edges()
	if host == "":
		_mp_status("Enter the host's IP first, then tap Join Game.")
		return
	_mp_leave()
	mp_peer = ENetMultiplayerPeer.new()
	var err := mp_peer.create_client(host, MP_PORT)
	if err != OK:
		_mp_status("Join failed — check the IP (%s)." % host)
		mp_peer = null
		return
	_mp_status("Joining %s:%d…" % [host, MP_PORT])
	multiplayer.multiplayer_peer = mp_peer
	mp_active = true
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
	if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if not multiplayer.server_disconnected.is_connected(_mp_leave):
		multiplayer.server_disconnected.connect(_mp_leave)
	if not multiplayer.connected_to_server.is_connected(_mp_connected):
		multiplayer.connected_to_server.connect(_mp_connected)
	if not multiplayer.connection_failed.is_connected(_mp_conn_failed):
		multiplayer.connection_failed.connect(_mp_conn_failed)


func _mp_connected() -> void:
	_chat_system("Connected to host.")
	_mp_status("Connected to host!")
	_rpc_hello.rpc(player_name, level, appearance.character)
	if game_state == "creator":
		_start_dive()


func _mp_conn_failed() -> void:
	_mp_status("Connection failed — host offline, IP wrong, or "
		+ "port %d blocked." % MP_PORT)
	_mp_leave()


func _on_peer_connected(peer_id: int) -> void:
	_rpc_hello.rpc_id(peer_id, player_name, level, appearance.character)
	_chat_system("A climber joined the floor.")


func _on_peer_disconnected(peer_id: int) -> void:
	if remote_players.has(peer_id):
		remote_players[peer_id].node.queue_free()
		remote_players.erase(peer_id)
	_chat_system("A climber left.")
	_update_party()


@rpc("any_peer", "call_remote", "reliable")
func _rpc_hello(remote_name: String, remote_level: int, character_index: int) -> void:
	var peer_id := multiplayer.get_remote_sender_id()
	if remote_players.has(peer_id):
		return
	var entry: Dictionary = roster[clampi(character_index, 0, roster.size() - 1)]
	var node := Node3D.new()
	node.position = player.position + Vector3(3, 0, 3)
	add_child(node)
	var model: Node3D = (load(entry.path) as PackedScene).instantiate()
	model.scale = Vector3.ONE * SC.character_scale(entry.path, entry.get("scale", 1.0))
	node.add_child(model)
	PerfRef.merge_skinned_parts(model, [], 110.0)  # perf: parts+LOD
	var label := Label3D.new()
	label.text = "%s\nLv%d · %s" % [remote_name, remote_level, entry.name]
	label.font_size = 52
	label.pixel_size = 0.0075
	label.modulate = Color(0.75, 0.95, 1.0)
	label.outline_size = 8
	label.outline_modulate = Color(0, 0, 0, 0.85)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, SC.NAMEPLATE_Y, 0)
	node.add_child(label)
	remote_players[peer_id] = {"node": node, "anim": _find_anim(model),
		"label": label, "target_pos": node.position, "target_rot": 0.0}
	_update_party()


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_sync_packet(data: PackedByteArray) -> void:
	var decoded := PerfRef.PacketBatcher.decode(data)
	if decoded.is_empty():
		return
	_rpc_sync(decoded.pos, decoded.rot_y, decoded.anim)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_sync(pos: Vector3, rot_y: float, anim_name: String) -> void:
	var peer_id := multiplayer.get_remote_sender_id()
	if not remote_players.has(peer_id):
		return
	var remote: Dictionary = remote_players[peer_id]
	remote.target_pos = pos
	remote.target_rot = rot_y
	if anim_name != "":
		_play_anim(remote.anim, anim_name)


func _update_mp(delta: float) -> void:
	for peer_id in remote_players:
		var remote: Dictionary = remote_players[peer_id]
		remote.node.position = remote.node.position.lerp(remote.target_pos,
			1.0 - exp(-10.0 * delta))
		remote.node.rotation.y = lerp_angle(remote.node.rotation.y,
			remote.target_rot, 1.0 - exp(-10.0 * delta))
	if not mp_active:
		return
	# B3 packet batching: quantised single packet, anim only on
	# change, idle heartbeat 1 Hz instead of 10 Hz sync spam.
	var packet := _mp_batcher.offer(delta, player.position,
		player.rotation.y, player_anim_name)
	if not packet.is_empty():
		_rpc_sync_packet.rpc(packet)


# NPC adventurers: named "other players" so the world feels alive offline.
func _spawn_adventurers() -> void:
	var specs := [
		["FenwickFox", 12, "Rogue_Hooded", Vector3(6, 0, 22)],
		["MiraThorn", 14, "Rogue", Vector3(-8, 0, 10)],
		["TankBhai", 10, "Barbarian", Vector3(14, 0, -2)],
		["HealzPls", 11, "Mage", Vector3(-16, 0, 24)],
		["ShadowFox", 9, "Rogue", Vector3(30, 0, 34)],
		["SirLootalot", 13, "Knight", Vector3(-30, 0, -8)],
	]
	for spec in specs:
		var path := "res://assets/characters/%s.glb" % spec[2]
		if not ResourceLoader.exists(path):
			continue
		var node := Node3D.new()
		node.position = spec[3]
		add_child(node)
		var model: Node3D = (load(path) as PackedScene).instantiate()
		model.scale = Vector3.ONE * SC.scale_for(path, SC.ADVENTURER_H)
		node.add_child(model)
		var label := Label3D.new()
		label.text = "◆ %s\nLv%d" % [spec[0], spec[1]]
		label.font_size = 44
		label.pixel_size = 0.0052
		label.modulate = BBPvpRef.cursor_color("green")
		label.outline_size = 8
		label.outline_modulate = Color(0, 0, 0, 0.85)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = Vector3(0, 2.1, 0)
		node.add_child(label)
		var anim := _find_anim(model)
		if anim:
			for loop_name in ["Idle", "Running_A", "Walking_A"]:
				if anim.has_animation(loop_name):
					anim.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
			anim.play("Idle")
		PerfRef.merge_skinned_parts(model, [], 110.0)  # perf: parts+LOD
		adventurers.append({"node": node, "anim": anim, "label": label, "home": spec[3],
			"target": spec[3], "wait": randf_range(0.5, 3.0),
			"attack_cd": 0.0, "name": str(spec[0]), "level": int(spec[1]),
			"hp": 90.0 + float(spec[1]) * 9.0,
			"max_hp": 90.0 + float(spec[1]) * 9.0, "cursor": "green",
			"diamond": _make_cursor_diamond(node, 2.62), "respawn": 0.0,
			"kind": "adventurer", "role": BBPartyRef.role_of(str(spec[0])),
			"mp": 100.0, "heal_cd": 0.0, "taunt_cd": 0.0,
			"down_timer": 0.0})


func _update_adventurers(delta: float) -> void:
	for adv in adventurers:
		var node: Node3D = adv.node
		if float(adv.get("respawn", 0.0)) > 0.0:
			adv.respawn -= delta
			if adv.respawn <= 0.0:
				_revive_npc(adv)
			continue
		if pvp and pvp.duel_busy() and pvp.duel.get("opponent", {}) == adv:
			_update_duel_opponent(adv, delta)
			continue
		if party and party.is_companion(str(adv.name)):
			_update_companion(adv, delta)  # Lane V2 companion AI
			continue
		# Haven rest: adventurers mend while nobody is duelling them.
		if float(adv.hp) < float(adv.max_hp) and not _safe_zone_at(node.position).is_empty():
			adv.hp = minf(float(adv.max_hp), float(adv.hp) + 4.0 * delta)
		if node.position.distance_to(player.position) > 160.0:
			continue
		var tick_delta := PerfRef.throttle_delta(adv, delta,
			node.position.distance_to(player.position), sim_distance,
			node.position.distance_to(player.position) < 42.0)
		if tick_delta <= 0.0:
			continue
		adv.wait -= tick_delta
		adv.attack_cd -= tick_delta
		# Fight the nearest monster within 26 m of home, else wander town.
		var prey: Dictionary = {}
		var prey_dist := 26.0
		for enemy in enemies:
			if enemy.get("villain", {}).is_empty() and not enemy.boss:
				var d: float = node.position.distance_to(enemy.node.position)
				if d < prey_dist and enemy.node.position.distance_to(adv.home) < 55.0:
					prey = enemy
					prey_dist = d
		if not prey.is_empty():
			var to_prey: Vector3 = prey.node.position - node.position
			to_prey.y = 0
			node.rotation.y = lerp_angle(node.rotation.y, atan2(to_prey.x, to_prey.z),
				1.0 - exp(-8.0 * tick_delta))
			if prey_dist > 2.4:
				_move_entity(adv, node, to_prey.normalized(), 4.6, tick_delta, 0.55)
				_play_anim(adv.anim, "Running_A", 0.95)
			elif adv.attack_cd <= 0.0:
				adv.attack_cd = 1.15
				_play_anim(adv.anim, "1H_Melee_Attack_Slice_Diagonal", 1.3)
				_actor_swipe(node, Color(0.6, 0.9, 1.0, 0.9), 1.35, 0.34, 0.24)
				_damage_enemy(prey, randf_range(9.0, 16.0), to_prey.normalized() * 0.4, Color(0.9, 0.9, 0.9), false)
		else:
			var to_target: Vector3 = adv.target - node.position
			to_target.y = 0
			if to_target.length() < 0.8:
				if adv.wait <= 0.0:
					adv.target = adv.home + Vector3(randf_range(-20, 20), 0,
						randf_range(-20, 20))
					adv.wait = randf_range(1.5, 5.0)
				_play_anim(adv.anim, "Idle")
			else:
				_move_entity(adv, node, to_target.normalized(), 2.6, tick_delta, 0.55)
				node.rotation.y = lerp_angle(node.rotation.y,
					atan2(to_target.x, to_target.z), 1.0 - exp(-6.0 * tick_delta))
				_play_anim(adv.anim, "Walking_A", 0.95)


func _build_contact_shadows() -> void:
	# Static fake-AO/contact discs: ONE MultiMesh draw (WV field).
	var entries: Array = []
	for house in houses:
		entries.append({"pos": house.pos, "radius": 6.8, "alpha": 0.34})
	entries.append({"pos": Vector3(0, 0, 16), "radius": 4.7, "alpha": 0.40})
	for i in 6:
		var a := i * TAU / 6.0
		entries.append({"pos": Vector3(cos(a) * 13.0, 0,
			16.0 + sin(a) * 13.0), "radius": 1.15, "alpha": 0.42})
	for fp in [Vector3(-10, 0, 30), Vector3(-6.2, 0, 30),
			Vector3(-2.4, 0, 30), Vector3(6.2, 0, 30), Vector3(10, 0, 30),
			Vector3(-9.2, 0, -30), Vector3(9.2, 0, -30)]:
		entries.append({"pos": fp, "radius": 2.3, "alpha": 0.30,
			"squash": 0.45})
	for pp in [Vector3(-8, 0, 16), Vector3(24, 0, 30), Vector3(-25, 0, 32),
			Vector3(-13.5, 0, 18), Vector3(13.8, 0, 24),
			Vector3(14.5, 0, 12), Vector3(-15.5, 0, 9),
			BLACKSMITH_POS, Vector3(-7, 0, 8), Vector3(-26, 0, -18)]:
		entries.append({"pos": pp, "radius": 1.9, "alpha": 0.34})
	WV.contact_shadow_field(self, entries)
	_blob_pool = WV.make_blob_shadow_pool(self, 96)


func _update_blob_shadows() -> void:
	if _blob_pool == null or player == null:
		return
	var entries: Array = [{"pos": player.position, "radius": 0.95,
		"alpha": 0.55}]
	for adv in adventurers:
		if adv.node.position.distance_to(player.position) < 70.0:
			entries.append({"pos": adv.node.position, "radius": 0.9,
				"alpha": 0.44})
	for vil in villagers:
		if vil.node.position.distance_to(player.position) < 70.0:
			entries.append({"pos": vil.node.position, "radius": 0.85,
				"alpha": 0.42})
	for enemy in enemies:
		if is_instance_valid(enemy.node) \
				and enemy.node.position.distance_to(player.position) < 70.0:
			entries.append({"pos": enemy.node.position,
				"radius": 1.7 if enemy.boss else 0.95, "alpha": 0.44})
	for peer_id in remote_players:
		entries.append({"pos": remote_players[peer_id].node.position,
			"radius": 0.9, "alpha": 0.44})
	for animal in animals:
		if animal.node.position.distance_to(player.position) < 60.0:
			entries.append({"pos": animal.node.position, "radius": 0.8,
				"alpha": 0.40})
	if horse is Dictionary and not horse.is_empty() \
			and is_instance_valid(horse.get("node")):
		entries.append({"pos": horse.node.position, "radius": 1.5,
			"alpha": 0.44})
	WV.update_blob_shadows(_blob_pool, entries)


func _build_town_landmarks() -> void:
	# Plaza lantern pillars (lane K: shrunk 6.5m -> 3.4m, dressed with
	# cap + banner + vine so they read as town furniture, not grey slabs).
	var stone := Color(0.76, 0.71, 0.62)
	var banner_cols := [Color(0.55, 0.16, 0.14), Color(0.16, 0.32, 0.38),
		Color(0.62, 0.44, 0.16)]
	for i in 6:
		var a := i * TAU / 6.0
		var p := Vector3(cos(a) * 13.0, 0, 16.0 + sin(a) * 13.0)
		var root := Node3D.new()
		root.position = p
		root.rotation.y = -a + PI * 0.5
		add_child(root)
		var pillar := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.34
		pm.bottom_radius = 0.46
		pm.height = 3.4
		pm.radial_segments = 10
		pm.material = WV.stone_material(Color(0.92, 0.88, 0.80), 1.2)
		pillar.mesh = pm
		pillar.position = Vector3(0, 1.7, 0)
		root.add_child(pillar)
		_box(root, Vector3(0, 0.18, 0), Vector3(1.15, 0.36, 1.15),
			Color(0.62, 0.57, 0.48))
		_box(root, Vector3(0, 3.52, 0), Vector3(1.0, 0.24, 1.0),
			Color(0.55, 0.34, 0.20))
		var orb := _sphere(root, Vector3(0, 3.95, 0), 0.30, Color.WHITE)
		orb.material_override = _emissive(Color(0.55, 0.85, 1.0), 1.7)
		# Hanging banner facing the plaza + vine blobs up one side.
		var banner := _box(root, Vector3(0, 2.55, 0.5),
			Vector3(0.5, 1.1, 0.05), banner_cols[i % 3])
		banner.rotation.x = 0.06
		_box(root, Vector3(0, 3.16, 0.52), Vector3(0.78, 0.09, 0.09),
			Color(0.40, 0.27, 0.15))
		for v in 4:
			var vine := _sphere(root, Vector3(0.38, 0.55 + v * 0.72,
				0.18 - v * 0.09), 0.21, Color(0.20, 0.42, 0.16))
			vine.scale = Vector3(0.8, 1.25, 0.8)
		colliders.append({"pos": p, "radius": 0.65})
	# Ornate fountain in plaza centre.
	var basin := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 3.4
	bm.bottom_radius = 3.7
	bm.height = 0.9
	bm.radial_segments = 20
	bm.material = WV.stone_material(Color(0.94, 0.90, 0.82), 2.0)
	basin.mesh = bm
	basin.position = Vector3(0, 0.45, 16)
	add_child(basin)
	var water := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 3.1
	wm.bottom_radius = 3.1
	wm.height = 0.16
	wm.radial_segments = 20
	wm.material = _emissive(Color(0.25, 0.55, 0.82), 0.55)
	water.mesh = wm
	water.position = Vector3(0, 0.92, 16)
	add_child(water)
	_box(self, Vector3(0, 1.9, 16), Vector3(0.7, 2.2, 0.7), stone)
	var top_basin := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 1.5
	tm.bottom_radius = 1.1
	tm.height = 0.45
	tm.radial_segments = 16
	tm.material = _mat(stone)
	top_basin.mesh = tm
	top_basin.position = Vector3(0, 3.1, 16)
	add_child(top_basin)
	var spout := _sphere(self, Vector3(0, 3.75, 16), 0.3, Color.WHITE)
	spout.material_override = _emissive(Color(0.6, 0.85, 1.0), 1.6)
	colliders.append({"pos": Vector3(0, 0, 16), "radius": 3.9})
	# Clock tower behind plaza.
	var tower_pos := Vector3(-26, 0, -18)
	_box(self, tower_pos + Vector3(0, 8, 0), Vector3(5.5, 16, 5.5), Color(0.85, 0.8, 0.68))
	_box(self, tower_pos + Vector3(0, 16.6, 0), Vector3(6.6, 1.2, 6.6), Color(0.5, 0.26, 0.18))
	var spire := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.2
	sm.bottom_radius = 4.4
	sm.height = 6.0
	sm.radial_segments = 4
	sm.material = _mat(Color(0.42, 0.24, 0.18))
	spire.mesh = sm
	spire.position = tower_pos + Vector3(0, 20.2, 0)
	spire.rotation.y = PI / 4.0
	add_child(spire)
	var clock_face := _sphere(self, tower_pos + Vector3(0, 13.5, 2.85), 1.7,
		Color(0.96, 0.93, 0.85))
	clock_face.scale = Vector3(1, 1, 0.22)
	_box(self, tower_pos + Vector3(0, 13.9, 3.05), Vector3(0.16, 1.1, 0.08),
		Color(0.15, 0.12, 0.1))
	var minute := _box(self, tower_pos + Vector3(0.45, 13.5, 3.05),
		Vector3(0.13, 1.45, 0.08), Color(0.15, 0.12, 0.1))
	minute.rotation.z = -1.1
	colliders.append({"pos": tower_pos, "radius": 3.6})


# ---- Inventory / Skills panels, horse mount, landmarks ----------------------

var inventory_layer: CanvasLayer
var inventory_label: Label
var skills_layer: CanvasLayer
var skills_label: Label
var horse: Dictionary = {}
var mounted := false
var landmarks_built := false


func _build_panels() -> void:
	inventory_layer = CanvasLayer.new()
	inventory_layer.layer = 7
	add_child(inventory_layer)
	var inv_bg := ColorRect.new()
	inv_bg.color = Color(0.03, 0.04, 0.07, 0.72)
	inv_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	inventory_layer.add_child(inv_bg)
	_panel(inventory_layer, Vector2(390, 104), Vector2(500, 512),
		Color(0.1, 0.08, 0.06, 0.98))
	inventory_label = _label(inventory_layer, Vector2(425, 128), 18)
	inventory_label.size = Vector2(430, 466)
	inventory_label.clip_text = true
	inventory_layer.visible = false
	skills_layer = CanvasLayer.new()
	skills_layer.layer = 7
	add_child(skills_layer)
	var ski_bg := ColorRect.new()
	ski_bg.color = Color(0.03, 0.04, 0.07, 0.72)
	ski_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	skills_layer.add_child(ski_bg)
	_panel(skills_layer, Vector2(390, 104), Vector2(500, 512),
		Color(0.87, 0.76, 0.56, 0.99))
	skills_label = _label(skills_layer, Vector2(425, 128), 18)
	skills_label.size = Vector2(430, 466)
	skills_label.clip_text = true
	skills_label.add_theme_color_override("font_color", Color(0.25, 0.16, 0.08))
	skills_layer.visible = false


func _refresh_panel_hud() -> void:
	var panels_open: bool = (inventory_layer and inventory_layer.visible) \
		or (skills_layer and skills_layer.visible) \
		or (shop_screen and shop_screen.is_open) \
		or (crafting_screen and crafting_screen.is_open()) \
		or ((skill_tree_screen and skill_tree_screen.visible) or (skill_slots_screen and skill_slots_screen.visible)) \
		or (housing_screen and housing_screen.visible) \
		or (guild_screen and guild_screen.visible) \
		or (friends_screen and friends_screen.visible) \
		or (menu_screen and menu_screen.visible)
	for node in [chat_panel, power_label, power_panel]:
		if node:
			node.visible = not panels_open and game_state == "playing"
	if panels_open:
		if message_panel: message_panel.visible = false
		if message_label: message_label.visible = false
		if interact_panel: interact_panel.visible = false


func _toggle_inventory() -> void:
	_ensure_deferred("panels")
	if shop_screen and shop_screen.is_open:
		shop_screen.close()
	if skill_tree_screen and skill_tree_screen.visible:
		skill_tree_screen.close()
	if skill_slots_screen and skill_slots_screen.visible:
		skill_slots_screen.close()
	var open := not inventory_layer.visible
	inventory_layer.visible = open
	skills_layer.visible = false
	if open:
		var _c := _current_character()
		inventory_label.text = "◆ INVENTORY\n\n%s · Lv%d · Floor %d\n◉ Gold: %d\n\n✚ HP Potions [4]: x%d\n◆ MP Potions [5]: x%d\n\n⚔ Weapon: %s\n◈ Shield: %s\n▲ Helmet: %s\n◆ Cape: %s · Pauldrons: %s\n\nHP %d/%d · MP %d/%d · XP %d/%d\n\n%s\n[B] Stall · [T] Contract · [I] Close" % [
			player_name, level, floor_num, gold, hp_potions, mp_potions,
			WEAPON_REGISTRY[appearance.weapon].name,
			SHIELD_REGISTRY[appearance.shield].name,
			HELMET_REGISTRY[appearance.helmet].name,
			"On" if appearance.cape == 1 else "Off",
			"On" if appearance.pauldrons == 1 else "Off",
			int(player_hp), int(player_max_hp), int(mana), int(mana_max), xp, xp_next,
			"\n".join(PackedStringArray(
				BBEconomyDepthRef.summary_lines(economy_state)))
			+ ("\n" + "\n".join(PackedStringArray(
				survival.summary_lines(inventory))) if survival else "")
			+ "\n[6] eat · [7] cure · [8]/[9] crystals · [P] status"
			+ "\n⚔ %s\n◈ %s\n%s\n[F6] Armoury · throw MMB tap/[F7]" % [
				BBWeaponsArmourRef.moveset_line(str(
					WEAPON_REGISTRY[appearance.weapon].kind)),
				BBWeaponsArmourRef.shield_line(_shield_key()),
				BBWeaponsArmourRef.summary_line(w2_state)]]
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	_refresh_panel_hud()


# ---- Lane U3: gesture main menu / equipment / items / battle results ------
# [Tab] summons the circular category menu (M is the world map; Tab was
# free — rationale in docs/MENU-EQUIPMENT.md). Middle-mouse swipe-down is
# the opening gesture; inside, drag-swipe/wheel/arrows/click all work.
# Equipment + Items are pages of the same screen; every other category
# routes to the screen that already owns it. Not tree-pausing except
# battle results (like the quest log), _menu_open() blocks movement/aim.

func _menu_ctx(selected_slot := "main_hand") -> Dictionary:
	BBEconomyDepthRef.ensure_state(economy_state)
	inventory["hp_potion"] = hp_potions
	inventory["mp_potion"] = mp_potions
	return {"player_name": player_name, "level": level, "floor": floor_num,
		"gold": gold, "hp": player_hp, "max_hp": player_max_hp,
		"mp": mana, "max_mp": mana_max, "xp": xp, "xp_next": xp_next,
		"inventory": inventory,
		"weapon_name": WEAPON_REGISTRY[clampi(appearance.weapon, 0,
			WEAPON_REGISTRY.size() - 1)].name,
		"shield_name": SHIELD_REGISTRY[clampi(appearance.shield, 0,
			SHIELD_REGISTRY.size() - 1)].name,
		"helmet_name": HELMET_REGISTRY[clampi(appearance.helmet, 0,
			HELMET_REGISTRY.size() - 1)].name,
		"cape": appearance.cape, "pauldrons": appearance.pauldrons,
		"weapon_tier": weapon_tier, "armor_tier": armor_tier,
		"gear_weapon": BBEconomyDepthRef.gear(economy_state, "weapon"),
		"gear_armour": BBEconomyDepthRef.gear(economy_state, "armour"),
		"appraised": menu_appraised, "selected_slot": selected_slot}


func _menu_callbacks() -> Dictionary:
	return {"category": func(id: String) -> void: _on_menu_category(id),
		"close": func() -> void: _close_main_menu(),
		"appraise": func(slot_id: String) -> void: _appraise_slot(slot_id),
		"enhance": func(slot_id: String) -> void: _enhance_slot(slot_id)}


func _open_main_menu(mode := "menu", selected_slot := "main_hand") -> void:
	_ensure_deferred("panels")
	if menu_screen:
		menu_screen.queue_free()
	inventory_layer.visible = false
	skills_layer.visible = false
	match mode:
		"equipment":
			menu_screen = BBMenuEquipmentRef.make_equipment(
				_menu_ctx(selected_slot), _menu_callbacks())
		"items":
			menu_screen = BBMenuEquipmentRef.make_items(
				_menu_ctx(), _menu_callbacks())
		_:
			menu_screen = BBMenuEquipmentRef.make_menu(
				_menu_ctx(), _menu_callbacks())
	ui_layer.add_child(menu_screen)
	menu_screen.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_panel_hud()
	if audio:
		audio.play_ui("open")


func _close_main_menu() -> void:
	if menu_screen:
		menu_screen.queue_free()
		menu_screen = null
	get_tree().paused = false
	if game_state == "playing" and not dead:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_refresh_panel_hud()
	_update_hud()


func _toggle_main_menu() -> void:
	if menu_screen and menu_screen.visible:
		_close_main_menu()
	elif game_state == "playing" and not dead and not _chat_active:
		_open_main_menu("menu")


func _on_menu_category(id: String) -> void:
	match id:
		"menu", "equipment", "items":
			_open_main_menu(id)
		"skills":
			_close_main_menu()
			_toggle_skills()
		"map":
			_close_main_menu()
			_toggle_map(true)
		"quests":
			_close_main_menu()
			_toggle_quest_log()
		"guild":
			_close_main_menu()
			_toggle_guild()
		"friends":
			_close_main_menu()
			_toggle_friends()
		"housing":
			_close_main_menu()
			_toggle_housing()
		"standing":
			_close_main_menu()
			_toggle_standing()
		"system":
			_close_main_menu()
			_open_pause()


func _appraise_slot(slot_id: String) -> void:
	menu_appraised[slot_id] = true
	_open_main_menu("equipment", slot_id)
	for slot in BBMenuEquipmentRef.build_equipment(_menu_ctx(slot_id)):
		if str(slot.id) == slot_id:
			_show_message("Appraised: %s" % BBMenuEquipmentRef.appraisal_notation(slot))
	if audio:
		audio.play_ui("quest_complete")


func _enhance_slot(_slot_id: String) -> void:
	# Enhancement itself lives at the anvil (crafting screen); the menu
	# only routes there when the player is actually standing at one.
	for spot in anvil_spots:
		if player.position.distance_to(spot.pos) < 7.0:
			_close_main_menu()
			_open_crafting("blacksmith", spot)
			return
	_show_message("Enhancement needs an anvil — visit Halla at the Emberfall smithy.")


func _show_battle_results(kill_name: String) -> void:
	if game_state != "playing" or dead:
		return
	var data: Dictionary = battle_tracker.results(elapsed,
		"%s defeated" % kill_name)
	battle_tracker.reset()
	if menu_screen:
		menu_screen.queue_free()
	menu_screen = BBMenuEquipmentRef.make_results(data,
		{"close": func() -> void: _close_main_menu()})
	ui_layer.add_child(menu_screen)
	menu_screen.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_panel_hud()
	if audio:
		audio.play_ui("open")



## Lane V1: [K] opens the skill-slots panel; its tab strip switches
## to the skill tree and back. K/Esc on either panel closes it.
func _toggle_skills() -> void:
	_ensure_deferred("panels")
	_ensure_deferred("skill_slots_screen")
	_ensure_deferred("skill_tree_screen")
	if shop_screen and shop_screen.is_open:
		shop_screen.close()
	inventory_layer.visible = false
	skills_layer.visible = false
	if skill_slots_screen.visible:
		skill_slots_screen.close()
	elif skill_tree_screen.visible:
		skill_tree_screen.close()
	else:
		_show_skill_slots()
	_refresh_panel_hud()


func _show_skill_slots() -> void:
	_ensure_deferred("skill_slots_screen")
	if skill_tree_screen:
		skill_tree_screen.visible = false
	if skill_slots:
		skill_slots.set_level(level)
	if skill_slots_screen:
		skill_slots_screen.open()
	_refresh_panel_hud()


func _show_skill_tree() -> void:
	_ensure_deferred("skill_tree_screen")
	if skill_slots_screen:
		skill_slots_screen.visible = false
	if skill_tree:
		skill_tree.set_level(level)
	if skill_tree_screen:
		skill_tree_screen.open()
	_refresh_panel_hud()


## Lane V1 train-by-use hook: silent unless a milestone/unlock lands.
func _train_skill(event: String, ctx := {}) -> void:
	if not skill_slots:
		return
	var result: Dictionary = skill_slots.train_event(event, ctx)
	var msg := str(result.get("msg", ""))
	if msg != "":
		_show_message(msg)
		_chat_system(msg)
		if audio:
			audio.play_ui("quest_complete")

# ---- Lane R3: housing / guild / friends panels -------------------------
# Shift+H housing (H stays horse), G guild, O friends. Panels pause the
# tree like the quest log; the panel roots are PROCESS_MODE_ALWAYS and
# handle Esc themselves. Every action rebuilds the panel so gold, lease
# days, comfort and storage counts are always live.

func _r3_ctx() -> Dictionary:
	return {"gold": gold, "level": level, "inventory": inventory,
		"feedback": _r3_feedback, "player_name": player_name}


func _r3_close() -> void:
	for scr in [housing_screen, guild_screen, friends_screen]:
		if scr:
			scr.queue_free()
	housing_screen = null
	guild_screen = null
	friends_screen = null
	_r3_feedback = ""
	get_tree().paused = false
	if game_state == "playing":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_refresh_panel_hud()
	_update_hud()


func _r3_open(kind: String) -> void:
	_ensure_deferred("panels")
	for scr in [housing_screen, guild_screen, friends_screen]:
		if scr:
			scr.queue_free()
	housing_screen = null
	guild_screen = null
	friends_screen = null
	inventory_layer.visible = false
	skills_layer.visible = false
	if skill_tree_screen:
		skill_tree_screen.visible = false
	if skill_slots_screen:
		skill_slots_screen.visible = false
	var panel: Control
	match kind:
		"housing":
			panel = housing.make_panel(_r3_ctx(), {
				"close": func() -> void: _r3_close(),
				"buy_house": func(id: String) -> void: _housing_action("buy", id),
				"rent_house": func(id: String) -> void: _housing_action("rent", id),
				"sell_house": func(id: String) -> void: _housing_action("sell", id),
				"set_home": func(id: String) -> void: _housing_action("set_home", id),
				"rest": func(id: String) -> void: _housing_action("rest", id),
				"buy_furniture": func(id: String) -> void: _housing_action("buy_furniture", id),
				"place_furniture": func(id: String) -> void: _housing_action("place_furniture", id),
				"remove_last": func(id: String) -> void: _housing_action("remove_last", id),
				"deposit": func(id: String) -> void: _housing_action("deposit", id),
				"withdraw": func(id: String) -> void: _housing_action("withdraw", id),
			})
			housing_screen = panel
		"guild":
			panel = social.make_guild_panel(_r3_ctx(), {
				"close": func() -> void: _r3_close(),
				"join_guild": func(id: String) -> void: _social_action("join", id),
				"leave_guild": func() -> void: _social_action("leave", ""),
				"donate": func(id: String) -> void: _social_action("donate", id),
			})
			guild_screen = panel
		_:
			panel = social.make_friends_panel(_r3_ctx(), {
				"close": func() -> void: _r3_close(),
				"add_friend": func(id: String) -> void: _social_action("add", id),
				"remove_friend": func(id: String) -> void: _social_action("remove", id),
				"accept_request": func(id: String) -> void: _social_action("accept", id),
				"decline_request": func(id: String) -> void: _social_action("decline", id),
				"message_friend": func(id: String) -> void: _social_action("message", id),
			})
			friends_screen = panel
	ui_layer.add_child(panel)
	panel.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_focus_first_button(panel)
	_refresh_panel_hud()
	if audio:
		audio.play_ui("open")


func _toggle_housing() -> void:
	if housing_screen and housing_screen.visible:
		_r3_close()
	elif housing:
		_r3_feedback = ""
		_r3_open("housing")


func _toggle_guild() -> void:
	if guild_screen and guild_screen.visible:
		_r3_close()
	elif social:
		_r3_feedback = ""
		_r3_open("guild")


func _toggle_friends() -> void:
	if friends_screen and friends_screen.visible:
		_r3_close()
	elif social:
		_r3_feedback = ""
		_r3_open("friends")


func _sync_potion_vars() -> void:
	hp_potions = int(inventory.get("hp_potion", 0))
	mp_potions = int(inventory.get("mp_potion", 0))


func _housing_action(action: String, id: String) -> void:
	var result: Dictionary = {"ok": false, "msg": ""}
	match action:
		"buy":
			result = housing.buy_house(id, gold, level)
			gold = int(result.get("gold", gold))
		"rent":
			result = housing.rent_house(id, gold, level, 7)
			gold = int(result.get("gold", gold))
		"sell":
			result = housing.sell_house(id, gold)
			gold = int(result.get("gold", gold))
		"set_home":
			result = housing.set_active_house(id)
		"buy_furniture":
			result = housing.buy_furniture(id, gold)
			gold = int(result.get("gold", gold))
		"place_furniture":
			result = housing.place_furniture_auto(housing.active_house, id)
		"remove_last":
			var pieces: Array = housing.placed_pieces(id)
			if pieces.is_empty():
				result = {"ok": false, "msg": "Nothing placed to remove."}
			else:
				result = housing.remove_piece(id,
					int(pieces[pieces.size() - 1].uid))
		"deposit":
			inventory["hp_potion"] = hp_potions
			inventory["mp_potion"] = mp_potions
			result = housing.deposit_item(housing.active_house,
				inventory, id, 1)
			_sync_potion_vars()
		"withdraw":
			result = housing.withdraw_item(housing.active_house,
				inventory, id, 1)
			_sync_potion_vars()
		"rest":
			result = housing.rest(id)
			if bool(result.get("ok", false)):
				player_hp = maxf(player_hp,
					player_max_hp * float(result.hp_frac))
				mana = maxf(mana, mana_max * float(result.mp_frac))
				stamina = maxf(stamina,
					stamina_max * float(result.stamina_frac))
				rested_xp_mult = float(result.xp_mult)
				rested_until = elapsed + float(result.duration_sec)
				if survival:
					survival.sleep("housing", gold, inventory)
				_chat_system(str(result.msg))
				_show_message(str(result.msg))
				if audio:
					audio.play_ui("quest_complete")
				_r3_close()
				return
	_r3_feedback = str(result.get("msg", ""))
	if audio:
		audio.play_ui("open" if bool(result.get("ok", false)) else "error")
	_update_hud()
	_r3_open("housing")


func _social_action(action: String, id: String) -> void:
	var result: Dictionary = {"ok": false, "msg": ""}
	var reopen := "guild"
	match action:
		"join":
			result = social.join_guild(id, level)
			if bool(result.get("ok", false)):
				var perks: Dictionary = social.guild_perks()
				_chat_system("%s Perk: +%d%% XP at %s rank."
					% [result.msg,
						int(round((float(perks.xp_mult) - 1.0) * 100.0)),
						perks.rank])
		"leave":
			result = social.leave_guild()
		"donate":
			result = social.donate(gold, 50)
			gold = int(result.get("gold", gold))
		"add":
			reopen = "friends"
			result = social.add_friend(id)
		"remove":
			reopen = "friends"
			result = social.remove_friend(id)
		"accept":
			reopen = "friends"
			result = social.accept_request(id)
		"decline":
			reopen = "friends"
			result = social.decline_request(id)
		"message":
			reopen = "friends"
			var where := str(BBSocialRef.climber_def(id).get("where", "town"))
			result = {"ok": true,
				"msg": "You wave at %s (%s). They wave back." % [id, where]}
			_chat_system("%s: \"See you at %s, %s.\"" % [id, where, player_name])
	_r3_feedback = str(result.get("msg", ""))
	if audio:
		audio.play_ui("open" if bool(result.get("ok", false)) else "error")
	_update_hud()
	_r3_open(reopen)


# Horse mount (Lane T3 polish): procedural horse with hip/shoulder
# leg pivots, neck/head bob, tail sway, ear flicks, saddle + bridle.
# [H] whistle (horse trots to you) / mount / dismount. Gaits walk/
# trot/gallop drain horse_energy; grazing dismounted restores it.
# Space while mounted = hop (energy cost). Turn rate widens at gallop
# (in _update_player); sprint drains the horse, not the rider.
func _toggle_horse() -> void:
	if not active_vehicle.is_empty() or not climbing.is_empty() \
			or gliding or not grappling.is_empty():
		_show_message("Not while your hands are busy travelling.")
		return
	if mounted:
		mounted = false
		horse_hop_y = 0.0
		horse_hop_vel = 0.0
		player.position += Vector3(sin(player.rotation.y), 0, cos(player.rotation.y)) * 1.8
		player.position.y = Terrain.ground_height(player.position.x, player.position.z)
		_show_message("Dismounted. [H] whistle / ride again.")
		return
	if horse.is_empty():
		_spawn_horse(player.position + Vector3(3, 0, 0))
		horse.node.position.y = Terrain.ground_height(
			horse.node.position.x, horse.node.position.z)
	var dist: float = horse.node.position.distance_to(player.position)
	if dist > 6.0 and not horse_whistled:
		horse_whistled = true
		_play_sfx("loot_gem", 1.4)
		_show_message("You whistle — your horse trots over. [H] again to mount when close.")
		return
	if dist > 6.0:
		_show_message("Your horse is on its way…")
		return
	horse_whistled = false
	horse.node.position = player.position
	horse.node.rotation.y = player.rotation.y
	mounted = true
	_bump_stat("horse_rides")
	_play_sfx("loot_gem", 0.7)
	_show_message("Mounted! W walk · Shift gallop (horse energy) · Space hop · [H] dismount.")


func _spawn_horse(pos: Vector3) -> void:
	var node := Node3D.new()
	node.position = pos
	add_child(node)
	node.scale = Vector3.ONE * SC.HORSE_SCALE
	var coat := Color(0.42, 0.28, 0.18)
	var dark := Color(0.2, 0.13, 0.09)
	var body := _sphere(node, Vector3(0, 1.55, 0), 0.85, coat)
	body.scale = Vector3(0.78, 0.82, 1.65)
	var chest := _sphere(node, Vector3(0, 1.5, 0.95), 0.62, coat)
	chest.scale = Vector3(0.8, 0.9, 0.9)
	# Neck pivot at the withers so head-bob/grazing rotate naturally.
	var neck_pivot := Node3D.new()
	neck_pivot.position = Vector3(0, 1.85, 1.05)
	node.add_child(neck_pivot)
	var neck := _box(neck_pivot, Vector3(0, 0.32, 0.22), Vector3(0.5, 1.05, 0.6), coat)
	neck.rotation.x = -0.55
	var head := _box(neck_pivot, Vector3(0, 0.72, 0.72), Vector3(0.42, 0.5, 0.95), coat)
	head.rotation.x = 0.35
	_box(neck_pivot, Vector3(0, 0.52, 1.12), Vector3(0.34, 0.34, 0.4),
		Color(0.34, 0.22, 0.15))  # muzzle
	var ears: Array = []
	for side in [-1.0, 1.0]:
		var ear := _box(neck_pivot, Vector3(side * 0.16, 1.08, 0.42),
			Vector3(0.11, 0.34, 0.11), coat)
		ears.append(ear)
		_sphere(neck_pivot, Vector3(side * 0.22, 0.8, 0.92), 0.07,
			Color(0.08, 0.06, 0.06))
		_box(neck_pivot, Vector3(side * 0.24, 0.62, 0.95),
			Vector3(0.05, 0.4, 0.05), dark)  # bridle cheek strap
	var mane := _box(neck_pivot, Vector3(0, 0.5, -0.05), Vector3(0.16, 1.15, 0.5), dark)
	mane.rotation.x = -0.55
	# Tail pivot at the dock, sways with gait/idle.
	var tail_pivot := Node3D.new()
	tail_pivot.position = Vector3(0, 1.95, -1.35)
	node.add_child(tail_pivot)
	var tail := _box(tail_pivot, Vector3(0, -0.5, -0.12), Vector3(0.2, 1.15, 0.2), dark)
	tail.rotation.x = 0.3
	# Saddle blanket, saddle, girth strap, stirrups.
	_box(node, Vector3(0, 2.14, -0.1), Vector3(1.0, 0.16, 1.1), Color(0.55, 0.2, 0.2))
	_box(node, Vector3(0, 2.3, -0.1), Vector3(0.72, 0.16, 0.82), Color(0.35, 0.22, 0.13))
	_box(node, Vector3(0, 2.42, -0.48), Vector3(0.66, 0.22, 0.14), Color(0.3, 0.19, 0.11))
	_box(node, Vector3(0, 1.55, -0.1), Vector3(1.36, 0.14, 0.2), dark)
	for side in [-1.0, 1.0]:
		_box(node, Vector3(side * 0.72, 1.78, -0.1), Vector3(0.06, 0.55, 0.06), dark)
		_box(node, Vector3(side * 0.72, 1.48, -0.1), Vector3(0.2, 0.06, 0.3),
			Color(0.55, 0.55, 0.6))
	# Legs on hip/shoulder pivots (old build rotated boxes about their
	# centres — hooves orbited instead of swinging).
	var legs: Array = []
	for lx in [-0.38, 0.38]:
		for lz in [-0.85, 0.85]:
			var pivot := Node3D.new()
			pivot.position = Vector3(lx, 1.42, lz)
			node.add_child(pivot)
			_box(pivot, Vector3(0, -0.62, 0), Vector3(0.24, 1.3, 0.26), coat)
			_box(pivot, Vector3(0, -1.32, 0.04), Vector3(0.28, 0.16, 0.34), dark)
			legs.append(pivot)
	# Perf: body/saddle statics -> 1 mesh; pivots stay animated.
	PerfRef.merge_static_children(node, [neck_pivot, tail_pivot] + legs)
	horse = {"node": node, "legs": legs, "neck": neck_pivot,
		"tail": tail_pivot, "ears": ears, "phase": 0.0, "hoof_timer": 0.0}


func _animate_horse(speed: float, delta: float, grazing: bool) -> void:
	var gait: Dictionary = TraversalRef.horse_gait(speed)
	horse.phase += delta * speed * float(gait.freq) * 0.62
	for i in horse.legs.size():
		horse.legs[i].rotation.x = sin(horse.phase
			+ (PI if i % 2 == 0 else 0.0)
			+ (PI * 0.5 if i >= 2 else 0.0)) * float(gait.amp)
	var bob := sin(horse.phase * 2.0) * 0.06 * clampf(speed / 9.0, 0.0, 1.0)
	horse.neck.rotation.x = (0.85 + sin(elapsed * 0.7) * 0.12) if grazing \
		else bob * 1.6
	horse.tail.rotation.z = sin(elapsed * 2.1 + horse.phase * 0.5) * 0.35
	horse.tail.rotation.x = clampf(speed / 14.0, 0.0, 0.7)
	for i in horse.ears.size():
		horse.ears[i].rotation.z = sin(elapsed * 3.7 + float(i) * 2.4) * 0.14 \
			if fmod(elapsed + float(i) * 1.7, 4.3) < 0.35 else 0.0


func _update_horse(delta: float) -> void:
	if horse.is_empty():
		return
	var node: Node3D = horse.node
	if horse_whistled and not mounted:
		var to_player: Vector3 = player.position - node.position
		to_player.y = 0
		var dist := to_player.length()
		if dist < 2.7:
			horse_whistled = false
			_show_message("Your horse arrives. [H] mount.")
		else:
			var dir := to_player.normalized()
			var speed := 6.8 if dist > 14.0 else 3.4
			node.position += dir * speed * delta
			node.position.y = Terrain.ground_height(node.position.x, node.position.z)
			node.rotation.y = lerp_angle(node.rotation.y,
				atan2(dir.x, dir.z), 1.0 - exp(-5.0 * delta))
			_animate_horse(speed, delta, false)
			horse_energy = clampf(horse_energy - 1.5 * delta, 0.0, 100.0)
		return
	if not mounted:
		# Grazing: head down, energy back, tail swishing flies.
		horse_energy = clampf(horse_energy + 6.0 * delta, 0.0, 100.0)
		_animate_horse(0.0, delta, true)
		return
	# Mounted hop (Space, edge-triggered, energy cost).
	if not Input.is_key_pressed(KEY_SPACE):
		horse_hop_armed = true
	elif horse_hop_armed and horse_hop_y <= 0.0 and horse_energy > 10.0:
		horse_hop_armed = false
		horse_hop_vel = 5.4
		horse_energy -= 8.0
		_play_sfx("footstep", 0.6)
	if horse_hop_y > 0.0 or horse_hop_vel > 0.0:
		horse_hop_vel -= 16.0 * delta
		horse_hop_y = maxf(0.0, horse_hop_y + horse_hop_vel * delta)
		if horse_hop_y <= 0.0:
			horse_hop_vel = 0.0
			cam_dip = 0.3
			_vfx_particles(player.position + Vector3(0, 0.2, 0),
				Color(0.85, 0.8, 0.7, 0.8), "res://assets/vfx/smoke_04.png",
				14, 3.0, 0.5, 70.0, Vector3.UP, Vector3(0, 0.5, 0), 0.7)
	var ground_y := Terrain.ground_height(
		player.position.x, player.position.z, player.position.y - 1.30)
	node.position = Vector3(player.position.x, ground_y, player.position.z)
	node.rotation.y = player.rotation.y
	player.position.y = ground_y + 1.30 + horse_hop_y
	var speed := move_velocity.length()
	var gait: Dictionary = TraversalRef.horse_gait(speed)
	horse_energy = clampf(horse_energy + float(gait.energy) * delta, 0.0, 100.0)
	if horse_energy <= 0.0 and speed > 8.0:
		_show_message("Your horse is winded — ease off to a trot.")
	_animate_horse(speed, delta, false)
	node.position.y = ground_y + horse_hop_y \
		+ absf(sin(horse.phase)) * 0.13 * clampf(speed / 11.0, 0.0, 1.0)
	horse.hoof_timer -= delta
	if speed > 3.0 and horse.hoof_timer <= 0.0:
		horse.hoof_timer = clampf(3.2 / speed, 0.22, 0.6)
		# hoofsteps: surface_fx.update_movement(mounted=true) in player update


# ---- Lane T3 traversal helpers ----------------------------------------------
# Rules/visuals live in traversal.gd; these own the player + stamina/gold.

func _trav_common(delta: float) -> void:
	# Shared per-frame upkeep for branch modes (vehicle/climb/grapple).
	mana = minf(mana_max, mana + 9.0 * _mod("mana_regen_mult") * float(slot_mods.get("mana_regen_mult", 1.0)) * float(w2_mods.get("mana_regen_mult", 1.0)) * (survival.mana_regen_mult() if survival else 1.0) * delta)
	for key in cooldowns:
		cooldowns[key] = maxf(0.0, cooldowns[key] - delta)
	attack_timer = maxf(0.0, attack_timer - delta)
	hurt_cooldown = maxf(0.0, hurt_cooldown - delta)
	if player_hp < player_max_hp and not dead:
		player_hp = minf(player_max_hp, player_hp + delta * (1.2 + float(slot_mods.get("hp_regen_per_sec", 0.0)))) if not survival or survival.hp_regen_allowed() else player_hp
	_update_bars(delta)


func _start_climb(face: Dictionary) -> void:
	climbing = face
	var local := TraversalRef.climb_local(face, player.position)
	climb_lateral = clampf(local.x, -float(face.width) * 0.5,
		float(face.width) * 0.5)
	climb_height = clampf(local.y, 0.4, float(face.height) - 0.5)
	_climb_space_armed = not Input.is_key_pressed(KEY_SPACE)
	grounded = false
	vertical_vel = 0.0
	move_velocity = Vector3.ZERO
	sprint_toggled = false
	player.rotation.y = atan2(-face.normal.x, -face.normal.z)
	player.position = TraversalRef.climb_world(face, climb_lateral, climb_height)
	_play_sfx("footstep", 0.7)
	_show_message("Climbing %s — W/S up/down · A/D traverse · Shift fast · Space leap off"
		% face.name)


func _end_climb() -> void:
	climbing = {}


func _update_climbing(delta: float, input_dir: Vector2) -> void:
	var face := climbing
	var fast := Input.is_key_pressed(KEY_SHIFT)
	var speed := TraversalRef.CLIMB_SPEED \
		* (TraversalRef.CLIMB_FAST_MULT if fast else 1.0)
	var moving := input_dir.length() > 0.1
	climb_height += -input_dir.y * speed * delta
	climb_lateral -= input_dir.x * speed * 0.85 * delta
	climb_lateral = clampf(climb_lateral, -float(face.width) * 0.5,
		float(face.width) * 0.5)
	stamina = maxf(0.0, stamina - TraversalRef.climb_drain(
		moving, fast, 0.55) * delta)
	stamina_regen_delay = 0.8
	player.rotation.y = atan2(-face.normal.x, -face.normal.z)
	player.position = TraversalRef.climb_world(
		face, climb_lateral, clampf(climb_height, 0.0, float(face.height)))
	_smoothed_speed = speed if moving else 0.0
	if attack_timer <= 0.05:
		_play_anim(player_anim, "Running_A" if moving else "Idle",
			0.55 if fast else 0.4)
	_trav_common(delta)
	if not Input.is_key_pressed(KEY_SPACE):
		_climb_space_armed = true
	elif _climb_space_armed and stamina >= TraversalRef.CLIMB_LEAP_COST:
		# Leap off the face: out + up, glider can catch you after.
		stamina -= TraversalRef.CLIMB_LEAP_COST
		_end_climb()
		grounded = false
		vertical_vel = 5.2
		move_velocity = face.normal * 5.5
		player.rotation.y = atan2(face.normal.x, face.normal.z)
		_play_sfx("dash_slash", 1.3)
		_show_message("Leap! Hold [Space] to glide.")
		return
	if climb_height >= float(face.height) - 0.12:
		player.position = face.top_pos
		_end_climb()
		grounded = true
		vertical_vel = 0.0
		move_velocity = Vector3.ZERO
		_burst(player.position + Vector3(0, 1.2, 0), Color(1.0, 0.82, 0.4))
		_play_sfx("loot_gem", 1.1)
		_show_message("You mantle onto %s. The view earns it." % face.name)
		return
	if climb_height <= 0.05 and input_dir.y > 0:
		player.position = TraversalRef.climb_world(face, climb_lateral, 0.0) \
			+ face.normal * 0.7
		player.position.y = Terrain.ground_height(
			player.position.x, player.position.z)
		_end_climb()
		grounded = true
		_show_message("Back on solid ground.")
		return
	if stamina <= 0.0:
		_end_climb()
		grounded = false
		exhausted = true
		vertical_vel = -1.0
		move_velocity = face.normal * 2.0
		_show_message("Grip gone — you slip off the face!")


func _toggle_glider() -> void:
	if gliding:
		_stow_glider()
		_show_message("Glider stowed.")
		return
	var ground_y := Terrain.ground_height(
		player.position.x, player.position.z, player.position.y)
	if grounded or mounted or not active_vehicle.is_empty() \
			or not climbing.is_empty() or not grappling.is_empty() \
			or player.position.y - ground_y <= TraversalRef.GLIDE_MIN_HEIGHT:
		_show_message("Glider needs air: jump / fall from height, then [V] or hold [Space].")
		return
	if stamina <= 5.0:
		_show_message("Too exhausted to hold the glider.")
		return
	_deploy_glider()


func _deploy_glider() -> void:
	gliding = true
	glide_heading = player.rotation.y
	glide_speed = maxf(move_velocity.length(), TraversalRef.GLIDE_CRUISE)
	vertical_vel = -TraversalRef.GLIDE_SINK
	if glider_node:
		glider_node.visible = true
	_play_sfx("dash_slash", 0.8)
	_show_message("Glider out — W dive · S flare · A/D bank · [V] stow. Ride updrafts to climb.")


func _stow_glider() -> void:
	gliding = false
	if glider_node:
		glider_node.visible = false
		glider_node.rotation = Vector3.ZERO


func _update_glider(delta: float, input_dir: Vector2, ground_y: float) -> void:
	var pitch_input := -input_dir.y  # W = dive (+1), S = flare (-1)
	glide_heading -= input_dir.x * 1.15 * delta  # A banks left, D right
	player.rotation.y = lerp_angle(player.rotation.y, glide_heading,
		1.0 - exp(-6.0 * delta))
	var in_updraft: bool = traversal != null and not traversal.updraft_at(player.position).is_empty()
	var step: Dictionary = TraversalRef.glide_step(
		glide_speed, pitch_input, in_updraft, delta)
	glide_speed = float(step.speed)
	vertical_vel = -float(step.sink)
	stamina = maxf(0.0, stamina - float(step.drain) * delta)
	stamina_regen_delay = 0.8
	if in_updraft:
		stamina = minf(stamina_max, stamina + 10.0 * delta)
	var dir := Vector3(sin(glide_heading), 0, cos(glide_heading))
	move_velocity = dir * glide_speed
	player.position.y += vertical_vel * delta
	if glider_node:
		glider_node.rotation.z = lerpf(glider_node.rotation.z,
			input_dir.x * 0.42, 1.0 - exp(-6.0 * delta))
		glider_node.rotation.x = lerpf(glider_node.rotation.x,
			pitch_input * 0.22, 1.0 - exp(-6.0 * delta))
	if player.position.y <= ground_y + 0.05:
		player.position.y = ground_y
		_stow_glider()
		grounded = true
		vertical_vel = 0.0
		cam_dip = 0.3
		_play_anim(player_anim, "Jump_Land")
		_show_message("Touchdown.")
	elif stamina <= 0.0:
		_stow_glider()
		exhausted = true
		vertical_vel = -2.0
		_show_message("Arms give out — glider collapses!")


func _fire_grapple() -> void:
	if not grappling.is_empty():
		_release_grapple(true)
		return
	if not traversal or mounted or not active_vehicle.is_empty() \
			or not climbing.is_empty() or inside_house.is_empty() == false \
			or (dungeon and dungeon.active):
		_show_message("No grapple from here.")
		return
	if grapple_cooldown > 0.0:
		return
	if stamina < TraversalRef.GRAPPLE_COST:
		_show_message("Grapple needs %d stamina." % int(TraversalRef.GRAPPLE_COST))
		return
	var idx: int = TraversalRef.grapple_pick(traversal.grapple_positions(),
		player.position + Vector3(0, 1.4, 0), _view_forward())
	if idx < 0:
		_show_message("No grapple anchor in range — look at a glowing ring [X].")
		_play_sfx("ui_click", 0.7)
		return
	stamina -= TraversalRef.GRAPPLE_COST
	stamina_regen_delay = 0.8
	grappling = traversal.grapple_points[idx]
	grappling["timer"] = 3.0
	_stow_glider()
	grounded = false
	_play_sfx("dash_slash", 1.5)
	_show_message("Grapple — %s! [X]/[Space] let go." % grappling.name)


func _release_grapple(boost: bool) -> void:
	if grappling.is_empty():
		return
	grappling = {}
	grapple_cooldown = TraversalRef.GRAPPLE_COOLDOWN
	traversal.update_rope(Vector3.ZERO, Vector3.ZERO, false)
	grounded = false
	if boost:
		vertical_vel = maxf(vertical_vel, 5.6)
		var dir := Vector3(sin(player.rotation.y), 0, cos(player.rotation.y))
		move_velocity = dir * maxf(move_velocity.length(), 6.5)


func _update_grapple(delta: float) -> void:
	var target: Vector3 = grappling.pos
	var to := target - (player.position + Vector3(0, 1.2, 0))
	var dist := to.length()
	grappling["timer"] = float(grappling.get("timer", 3.0)) - delta
	stamina = maxf(0.0, stamina - 5.0 * delta)
	stamina_regen_delay = 0.8
	var dir := to.normalized()
	move_velocity = dir * TraversalRef.GRAPPLE_PULL_SPEED
	_move_player_swept(move_velocity * delta)
	vertical_vel = move_velocity.y
	player.rotation.y = lerp_angle(player.rotation.y,
		atan2(dir.x, dir.z), 1.0 - exp(-8.0 * delta))
	_smoothed_speed = TraversalRef.GRAPPLE_PULL_SPEED
	_play_anim(player_anim, "Jump_Idle")
	traversal.update_rope(player.position + Vector3(0, 1.45, 0), target, true)
	_trav_common(delta)
	if Input.is_key_pressed(KEY_SPACE):
		_release_grapple(true)
		_show_message("Released — hold [Space] to glide.")
	elif dist < 1.7:
		_release_grapple(true)
		vertical_vel = 6.8
		_burst(target, Color(0.55, 0.9, 1.0))
		_show_message("Anchor reached — flung onward!")
	elif float(grappling.get("timer", 0.0)) <= 0.0 or stamina <= 0.0:
		_release_grapple(false)
		_show_message("Grapple line slips free.")


func _board_vehicle(vehicle: Dictionary) -> void:
	if mounted:
		_show_message("Dismount your horse first [H].")
		return
	active_vehicle = vehicle
	vehicle["speed"] = 0.0
	_stow_glider()
	submerged = false
	grounded = true
	move_velocity = Vector3.ZERO
	sprint_toggled = false
	_play_sfx("door_open_1", 0.8)
	if str(vehicle.kind) == "boat":
		_show_message("Aboard the rowboat — W row · S brake/reverse · A/D rudder · [E] leave.")
	else:
		_show_message("Driving the horse cart — W drive · S brake/reverse · A/D steer · [E] leave.")


func _alight_vehicle() -> void:
	if active_vehicle.is_empty():
		return
	var vehicle := active_vehicle
	var node: Node3D = vehicle.node
	vehicle["speed"] = 0.0
	active_vehicle = {}
	var side := Vector3(cos(float(vehicle.heading)), 0,
		-sin(float(vehicle.heading)))
	player.position = node.position + side * 2.3
	player.position.y = Terrain.ground_height(
		player.position.x, player.position.z)
	if str(vehicle.kind) == "boat" \
			and Terrain.swim_depth(player.position) >= TraversalRef.SWIM_WADE_DEPTH:
		player.position.y = Terrain.water_level_at(
			player.position.x, player.position.z) - 0.55
	grounded = true
	move_velocity = Vector3.ZERO
	_show_message("Left the %s here. [E] to board again." % vehicle.name)


func _update_vehicle(delta: float, input_dir: Vector2) -> void:
	var vehicle := active_vehicle
	var node: Node3D = vehicle.node
	var kind := str(vehicle.kind)
	var throttle := -input_dir.y  # W = forward
	var brake := Input.is_key_pressed(KEY_SPACE)
	var heading: float = vehicle.heading
	var fwd := Vector3(sin(heading), 0, cos(heading))
	var grade := 0.0
	var shallow01 := 0.0
	if kind == "cart":
		var ahead := node.position + fwd * 3.0
		grade = (Terrain.height(ahead.x, ahead.z)
			- Terrain.height(node.position.x, node.position.z)) / 3.0
	else:
		var depth := Terrain.swim_depth(node.position)
		shallow01 = clampf((0.55 - depth) / 0.55, 0.0, 1.0) if depth > -1.0 else 1.0
	vehicle["speed"] = TraversalRef.vehicle_step(float(vehicle.speed),
		throttle, brake, kind, delta, grade, shallow01)
	var speed: float = vehicle.speed
	# Steering authority grows with way on (boats) / rolling (cart);
	# reverse steering flips like a real rudder/cart.
	var steer_authority := clampf(absf(speed) / 3.5, 0.12, 1.0)
	heading -= input_dir.x * (0.85 if kind == "boat" else 0.7) \
		* steer_authority * signf(speed if speed != 0.0 else 1.0) * delta
	vehicle["heading"] = heading
	fwd = Vector3(sin(heading), 0, cos(heading))
	node.position += fwd * speed * delta
	if kind == "boat":
		var water_y: float = vehicle.water_y
		node.position.y = water_y + 0.12 + sin(elapsed * 1.7) * 0.05
		node.rotation = Vector3(sin(elapsed * 1.3) * 0.03, heading,
			sin(elapsed * 1.1) * 0.045 - input_dir.x * 0.05)
		_splash_timer -= delta
		if _splash_timer <= 0.0 and absf(speed) > 1.5:
			_splash_timer = 0.3
			_vfx_particles(node.position - fwd * 2.2 + Vector3(0, 0.15, 0),
				Color(0.8, 0.92, 1.0, 0.75), "res://assets/vfx/smoke_04.png",
				7, 1.4, 0.5, 50.0, -fwd, Vector3(0, -2.0, 0), 0.55)
	else:
		node.position.y = Terrain.ground_height(node.position.x, node.position.z)
		var ahead2 := node.position + fwd * 2.5
		var pitch := atan2(Terrain.height(node.position.x, node.position.z)
			- Terrain.height(ahead2.x, ahead2.z), 2.5)
		node.rotation = Vector3(pitch, heading, 0)
	traversal.animate_vehicle(vehicle, delta)
	# Resolve vehicle collision BEFORE seating the rider, or the push
	# leaves the rider floating where the vehicle used to be.
	_resolve_collisions(node, 1.15 if kind == "cart" else 0.9)
	var seat: Vector3 = vehicle.seat
	player.position = node.position + Basis(Vector3.UP, heading) * seat
	player.rotation.y = heading
	move_velocity = fwd * speed
	_smoothed_speed = absf(speed)
	_play_anim(player_anim, "Idle")
	_trav_common(delta)


func _use_shrine(shrine: Dictionary) -> void:
	if not bool(shrine.unlocked):
		traversal.attune(str(shrine.id))
		player_hp = player_max_hp
		mana = mana_max
		stamina = stamina_max
		_add_xp(TraversalRef.ATTUNE_XP)
		_burst(shrine.pos3 + Vector3(0, 2.2, 0), Color(1.0, 0.82, 0.4))
		_play_sfx("levelup", 0.9)
		_show_message("%s attuned! +%d XP, restored. [E] again to fast-travel."
			% [shrine.name, TraversalRef.ATTUNE_XP])
		_chat_system("Shrine attuned: %s (%d/%d unlocked)." % [shrine.name,
			traversal.unlocked_shrines().size(), traversal.shrines.size()])
		_update_hud()
		return
	var rows: Array = []
	for dest in traversal.shrines:
		var cost: int = TraversalRef.shrine_cost(shrine.pos3, dest.pos3)
		rows.append({"id": str(dest.id), "name": str(dest.name),
			"cost": cost, "unlocked": bool(dest.unlocked),
			"same": str(dest.id) == str(shrine.id),
			"afford": gold >= cost})
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	traversal.open_travel_panel(str(shrine.name), gold, rows, {
		"travel": func(dest_id: String) -> void:
			_travel_to(shrine, dest_id),
		"close": func() -> void: _close_travel_panel()})


func _close_travel_panel() -> void:
	if traversal:
		traversal.close_travel_panel()
	if game_state == "playing":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _travel_to(from_shrine: Dictionary, dest_id: String) -> void:
	var dest: Dictionary = traversal.shrine_by_id(dest_id)
	if dest.is_empty():
		return
	var cost: int = TraversalRef.shrine_cost(from_shrine.pos3, dest.pos3)
	var gate: Dictionary = TraversalRef.can_travel(gold, cost,
		bool(dest.unlocked), str(dest.id) == str(from_shrine.id))
	if not bool(gate.ok):
		_show_message(str(gate.msg))
		_play_sfx("ui_click", 0.7)
		return
	gold -= cost
	stats.gold_spent = int(stats.get("gold_spent", 0)) + cost
	_close_travel_panel()
	_burst(player.position + Vector3(0, 1.4, 0), Color(1.0, 0.82, 0.4))
	player.position = dest.pos3 + Vector3(2.6, 0, 2.6)
	player.position.y = Terrain.ground_height(
		player.position.x, player.position.z)
	move_velocity = Vector3.ZERO
	vertical_vel = 0.0
	grounded = true
	cam_pos = Vector3.ZERO
	stamina = stamina_max
	_burst(player.position + Vector3(0, 1.4, 0), Color(1.0, 0.82, 0.4))
	_play_sfx("levelup", 0.75)
	_show_message("Fast travel — %s (-%d gold). ◉ %d left."
		% [dest.name, cost, gold])
	_chat_system("Travelled %s → %s for %d gold."
		% [from_shrine.name, dest.name, cost])
	_update_hud()
	_update_minimap()


## Per-frame traversal visuals + HUD chip + grapple highlight.
func _update_traversal_frame(delta: float) -> void:
	if not traversal or not player:
		return
	traversal.update_visuals(delta, player.position)
	_trav_hud_timer -= delta
	if _trav_hud_timer > 0.0:
		return
	_trav_hud_timer = 0.12
	# Highlight the anchor [X] would actually fire at.
	var idx := -1
	if game_state == "playing" and grappling.is_empty() \
			and climbing.is_empty() and active_vehicle.is_empty() and not mounted:
		idx = TraversalRef.grapple_pick(traversal.grapple_positions(),
			player.position + Vector3(0, 1.4, 0), _view_forward())
	traversal.highlight_grapple = idx
	if game_state != "playing":
		traversal.set_hud("")
		return
	var text := ""
	var breath_frac := -1.0
	var underwater_alpha := 0.0
	if not active_vehicle.is_empty():
		text = "%s · %.1f m/s\nW/S throttle · A/D steer · Space brake · [E] leave" \
			% [active_vehicle.name, absf(float(active_vehicle.speed))]
	elif not climbing.is_empty():
		text = "Climbing %s · %.0f/%.0f m · stamina %d\nW/S · A/D · Shift fast · Space leap" \
			% [climbing.name, climb_height, float(climbing.height), int(stamina)]
	elif not grappling.is_empty():
		text = "Grappling %s — [X]/[Space] let go" % grappling.name
	elif gliding:
		var updraft: bool = not traversal.updraft_at(player.position).is_empty()
		text = "Gliding %.0f m/s%s · stamina %d\nW dive · S flare · A/D bank · [V] stow" \
			% [glide_speed, " · UPDRAFT!" if updraft else "", int(stamina)]
	elif swim_depth_now >= TraversalRef.SWIM_WADE_DEPTH:
		breath_frac = breath / TraversalRef.BREATH_MAX
		underwater_alpha = 0.42 if submerged else 0.0
		text = "%s · depth %.1f m%s\nShift sprint-swim · Ctrl/C dive · Space surface/leap" \
			% [TraversalRef.swim_tier(swim_depth_now).capitalize(),
				swim_depth_now, " · SUBMERGED" if submerged else ""]
	elif mounted:
		var gait: Dictionary = TraversalRef.horse_gait(move_velocity.length())
		text = "Horse · %s · energy %d\nShift gallop · Space hop · [H] dismount" \
			% [str(gait.name).capitalize(), int(horse_energy)]
	elif idx >= 0:
		var point: Dictionary = traversal.grapple_points[idx]
		text = "[X] Grapple — %s (%.0f m)" % [point.name,
			player.position.distance_to(point.pos)]
	else:
		var face: Dictionary = traversal.attachable_face(player.position)
		if not face.is_empty():
			text = "[W] Climb %s (stamina)" % face.name
	traversal.set_hud(text, breath_frac, underwater_alpha)


# Landmarks: golden world-tree, vine temple ruins, ruined round tower,
# goblin clearings, floating islands + waterfalls + distant dragons.
func _build_landmarks() -> void:
	if landmarks_built:
		return
	landmarks_built = true
	# Golden World-Tree at (120,-420) — visible across the map.
	var tree_pos := Vector3(120, 0, -420)
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 3.2
	tm.bottom_radius = 5.5
	tm.height = 34.0
	tm.radial_segments = 10
	tm.material = _mat(Color(0.45, 0.32, 0.2))
	trunk.mesh = tm
	trunk.position = tree_pos + Vector3(0, 17, 0)
	add_child(trunk)
	for i in 7:
		var a := i * TAU / 7.0
		var canopy := _sphere(self, tree_pos + Vector3(cos(a) * 9.0,
			36.0 + sin(i * 2.3) * 3.5, sin(a) * 9.0), randf_range(7.5, 10.5), Color.WHITE)
		canopy.material_override = _emissive(Color(0.98, 0.78, 0.3), 0.85)
		glow_mats.append(canopy.material_override)
	var crown := _sphere(self, tree_pos + Vector3(0, 43, 0), 11.0, Color.WHITE)
	crown.material_override = _emissive(Color(1.0, 0.85, 0.38), 1.0)
	glow_mats.append(crown.material_override)
	for i in 6:
		var a := i * TAU / 6.0
		_box(self, tree_pos + Vector3(cos(a) * 15.0, 1.8, sin(a) * 15.0),
			Vector3(1.6, 3.6, 1.6), Color(0.6, 0.58, 0.54))
		colliders.append({"pos": tree_pos + Vector3(cos(a) * 15.0, 0, sin(a) * 15.0),
			"radius": 1.1})
	colliders.append({"pos": tree_pos, "radius": 6.0})
	_build_plaque(tree_pos + Vector3(8, 0, 10),
		{"name": "The Golden World-Tree",
		"lore": "The World-Tree's leaves turned to gold the day the castle rose into the sky. Climbers leave ribbons on its roots for luck; the tree, politely, keeps them all."})
	# Vine-covered forest temple ruins at (-150,-360).
	var temple := Vector3(-150, 0, -360)
	_box(self, temple + Vector3(0, 0.5, 0), Vector3(26, 1, 20), Color(0.55, 0.53, 0.5))
	for px in [-10.0, -5.0, 0.0, 5.0, 10.0]:
		for pz in [-8.0, 8.0]:
			var h := randf_range(5.0, 9.0)
			_box(self, temple + Vector3(px, h / 2.0 + 1.0, pz), Vector3(1.5, h, 1.5),
				Color(0.62, 0.6, 0.56))
			_box(self, temple + Vector3(px, h * 0.6, pz + 0.8), Vector3(1.2, h * 0.7, 0.25),
				Color(0.25, 0.5, 0.28))
			colliders.append({"pos": temple + Vector3(px, 0, pz), "radius": 1.1})
	_box(self, temple + Vector3(0, 10.4, -8), Vector3(24, 1.2, 2.2), Color(0.6, 0.58, 0.54))
	_box(self, temple + Vector3(0, 3.2, 0), Vector3(4.5, 3.4, 3.5), Color(0.58, 0.55, 0.5))
	var idol := _sphere(self, temple + Vector3(0, 6.2, 0), 1.15, Color.WHITE)
	idol.material_override = _emissive(Color(0.45, 0.95, 0.6), 1.5)
	glow_mats.append(idol.material_override)
	_build_plaque(temple + Vector3(7, 0, 12),
		{"name": "Temple of the Verdant Idol",
		"lore": "Older than Aurelion, the temple was built for a forest god whose name the vines have eaten. The idol still glows on moonless nights."})
	# Ruined round tower at (520,120).
	var tower_pos := Vector3(520, 0, 120)
	var tower := MeshInstance3D.new()
	var twm := CylinderMesh.new()
	twm.top_radius = 6.5
	twm.bottom_radius = 7.5
	twm.height = 26.0
	twm.radial_segments = 14
	twm.material = _mat(Color(0.58, 0.55, 0.52))
	tower.mesh = twm
	tower.position = tower_pos + Vector3(0, 13, 0)
	add_child(tower)
	for i in 8:
		var a := i * TAU / 8.0
		if i % 3 != 0:
			_box(self, tower_pos + Vector3(cos(a) * 6.5, 27.2, sin(a) * 6.5),
				Vector3(2.2, 2.4, 1.2), Color(0.55, 0.52, 0.5))
	colliders.append({"pos": tower_pos, "radius": 8.0})
	# Floating islands + waterfalls + distant dragons (ambient sky life).
	var island_i := 0
	for spec in [[Vector3(-180, 55, -260), 16.0], [Vector3(260, 68, 180), 20.0],
			[Vector3(-420, 60, -80), 14.0], [Vector3(80, 75, 420), 18.0]]:
		# Reel3: displaced rugged cliff underside under the floor pad.
		WV.rugged_underside(self, spec[0] + Vector3(0, 5.8, 0), spec[1],
			17.0, 9100 + island_i * 137)
		island_i += 1
		var top := MeshInstance3D.new()
		var topm := CylinderMesh.new()
		topm.top_radius = spec[1]
		topm.bottom_radius = spec[1] * 0.94
		topm.height = 1.6
		topm.radial_segments = 9
		topm.material = _mat(Color(0.18, 0.42, 0.2))
		top.mesh = topm
		top.position = spec[0] + Vector3(0, 6.4, 0)
		add_child(top)
		var fall := _box(self, spec[0] + Vector3(spec[1] * 0.7, -14, 0),
			Vector3(2.6, 34, 0.5), Color.WHITE)
		var fall_mat := StandardMaterial3D.new()
		fall_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fall_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fall_mat.albedo_color = Color(0.55, 0.8, 1.0, 0.4)
		fall.material_override = fall_mat
	# Ruined city with giant planted swords at (620,-300).
	var ruin := Vector3(620, 0, -300)
	for i in 9:
		var a := i * 2.4
		var lp := ruin + Vector3(cos(a) * randf_range(8, 30), 0, sin(a) * randf_range(8, 30))
		var h := randf_range(4.0, 11.0)
		var wall := _box(self, lp + Vector3(0, h / 2.0, 0), Vector3(randf_range(4, 8), h, 1.4),
			Color(0.6, 0.56, 0.5))
		wall.rotation.y = a
		colliders.append({"pos": lp, "radius": 2.4})
	for i in 4:
		var sp := ruin + Vector3(-14 + i * 9.0, 0, -6 + (i % 2) * 12.0)
		var blade := _box(self, sp + Vector3(0, 5.5, 0), Vector3(0.5, 13, 1.7),
			Color(0.68, 0.7, 0.75))
		blade.rotation.z = randf_range(-0.14, 0.14)
		_box(self, sp + Vector3(0, 11.6, 0), Vector3(0.7, 0.7, 4.6), Color(0.5, 0.38, 0.2))
		_box(self, sp + Vector3(0, 13.2, 0), Vector3(0.55, 2.6, 0.55), Color(0.3, 0.2, 0.12))
		colliders.append({"pos": sp, "radius": 1.4})
	_build_plaque(ruin + Vector3(6, 0, 16),
		{"name": "The Ruined City of Swords",
		"lore": "Four giant blades stand planted where four heroes fell holding the gate. No one has dared pull them free."})
	for i in 3:
		var dragon := Node3D.new()
		dragon.position = Vector3(-300 + i * 260, 85 + i * 9, -320 + i * 170)
		add_child(dragon)
		var body := _sphere(dragon, Vector3.ZERO, 2.2, Color(0.3, 0.32, 0.42))
		body.scale = Vector3(0.8, 0.75, 2.6)
		for side in [-1.0, 1.0]:
			var wing := _box(dragon, Vector3(side * 6.5, 0.8, -0.5),
				Vector3(11, 0.18, 3.6), Color(0.36, 0.38, 0.5))
			wing.rotation.z = side * 0.28
		dragons.append({"node": dragon, "phase": i * 2.1,
			"centre": dragon.position, "radius": 190.0 + i * 45.0})


var dragons: Array = []


func _update_dragons(delta: float) -> void:
	for dragon in dragons:
		dragon.phase += delta * 0.045
		var c: Vector3 = dragon.centre
		dragon.node.position = Vector3(c.x + cos(dragon.phase) * dragon.radius,
			c.y + sin(elapsed * 0.5 + dragon.phase * 3.0) * 3.0,
			c.z + sin(dragon.phase) * dragon.radius)
		dragon.node.rotation.y = -dragon.phase
		dragon.node.rotation.z = sin(elapsed * 1.4 + dragon.phase * 5.0) * 0.12


# Goblin enemies in forest clearings (small, fast, pack behaviour via AI).
func _spawn_goblin(pos: Vector3) -> Dictionary:
	var node := Node3D.new()
	node.position = pos
	add_child(node)
	node.scale = Vector3.ONE * SC.GOBLIN_SCALE
	var skin := Color(0.42, 0.62, 0.3)
	_box(node, Vector3(0, 0.72, 0), Vector3(0.62, 0.85, 0.45), Color(0.45, 0.32, 0.2))
	_sphere(node, Vector3(0, 1.42, 0), 0.36, skin)
	for side in [-1.0, 1.0]:
		var ear := _box(node, Vector3(side * 0.5, 1.52, 0), Vector3(0.42, 0.12, 0.1), skin)
		ear.rotation.z = side * 0.5
		_sphere(node, Vector3(side * 0.14, 1.48, 0.32), 0.06, Color(0.9, 0.2, 0.15))
		_box(node, Vector3(side * 0.45, 0.75, 0), Vector3(0.2, 0.75, 0.2), skin)
		_box(node, Vector3(side * 0.2, 0.22, 0), Vector3(0.22, 0.45, 0.22),
			Color(0.35, 0.25, 0.16))
	var dagger := _box(node, Vector3(0.62, 0.62, 0.25), Vector3(0.06, 0.55, 0.12),
		Color(0.75, 0.78, 0.82))
	dagger.rotation.x = 1.2
	PerfRef.merge_static_children(node)  # perf: static parts -> 1 mesh
	var enemy := {"node": node, "boss": false, "wild": true, "goblin": true,
		"anim": null, "hp": 55.0, "max_hp": 55.0, "speed": 4.4, "damage": 10.0,
		"xp": 22, "attack_cd": 0.0, "phase": randf() * TAU, "slow_timer": 0.0,
		"bar_frac": 1.0, "bar_ghost": 1.0, "bar_ghost_delay": 0.0, "bar_alpha": 0.0}
	_build_enemy_bar(enemy)
	enemy.bar_y = 1.55
	enemies.append(enemy)
	return enemy


func _tint_model(node: Node, tint: Color) -> void:
	BBActorRef.tint_model(node, tint)


func _build_props() -> void:
	_build_props_range(0, 99)


# Boot streaming: entries 0-19 town props, 20-26 island-edge
# landmarks; each deferred step builds one range (plaza first).
func _build_props_range(start: int, end: int) -> void:
	var props := [
		["building_well_blue", Vector3(-8, 0, 16), 0.4, 2.65, 1.6],
		["tent", Vector3(24, 0, 30), -0.8, 3.65, 2.2],
		["tent", Vector3(-25, 0, 32), 0.9, 3.65, 2.2],
		["barrel", Vector3(-13.5, 0, 18), 0.0, 4.3, 0.7],
		["barrel", Vector3(-12.4, 0, 17.2), 1.0, 4.3, 0.7],
		["barrel", Vector3(13.8, 0, 24), 0.5, 4.3, 0.7],
		["crate_A_big", Vector3(14.5, 0, 12), 0.4, 3.8, 0.9],
		["crate_open", Vector3(15.8, 0, 10.8), -0.3, 3.8, 0.9],
		["crate_A_big", Vector3(-15.5, 0, 9), 0.9, 3.8, 0.9],
		["fence_wood_straight", Vector3(-10, 0, 30), 0.0, 2.0, 0.0],
		["fence_wood_straight", Vector3(-6.2, 0, 30), 0.0, 2.0, 0.0],
		["fence_wood_straight_gate", Vector3(-2.4, 0, 30), 0.0, 2.0, 0.0],
		["fence_wood_straight", Vector3(6.2, 0, 30), 0.0, 2.0, 0.0],
		["fence_wood_straight", Vector3(10, 0, 30), 0.0, 2.0, 0.0],
		["fence_stone_straight", Vector3(-9.2, 0, -30), 1.57, 4.0, 0.0],
		["fence_stone_straight", Vector3(9.2, 0, -30), 1.57, 4.0, 0.0],
		["wall_straight", Vector3(-9, 0, -58), 0.0, 2.4, 0.0],
		["wall_straight", Vector3(9, 0, -58), 0.0, 2.4, 0.0],
		["wall_straight_gate", Vector3(-13.5, 0, -58), 0.0, 2.4, 0.0],
		["wall_straight_gate", Vector3(13.5, 0, -58), 0.0, 2.4, 0.0],
	]
	# Big nature at the island edge: landmark trees, hills, a mountain.
	var landmarks := [
		["res://assets/external/quaternius-nature/CommonTree_3.gltf", Vector3(-58, 0, -38), 0.5, 1.35],
		["res://assets/external/quaternius-nature/Pine_5.gltf", Vector3(60, 0, -30), 1.4, 1.3],
		["res://assets/external/quaternius-nature/CommonTree_1.gltf", Vector3(-64, 0, 18), 2.2, 1.25],
		["res://assets/external/quaternius-nature/CommonTree_2.gltf", Vector3(55, 0, 42), 0.2, 1.25],
		["res://assets/props/hills_A_trees.gltf", Vector3(-48, 0, -62), 0.8, 4.0],
		["res://assets/props/hills_A_trees.gltf", Vector3(50, 0, 62), 2.6, 4.0],
		["res://assets/props/mountain_A_grass_trees.gltf", Vector3(38, 0, -68), 0.3, 4.5],
	]
	var entries: Array = []
	entries.append_array(props)
	entries.append_array(landmarks)
	for i in range(start, mini(end, entries.size())):
		var entry: Array = entries[i]
		if entry.size() == 5:
			var prop_node := _model("res://assets/props/%s.gltf" % entry[0],
				entry[1], entry[2], entry[3])
			# Contact AO (reelB) under crates/barrels/well/tents/fences.
			if float(entry[4]) > 0.0 or str(entry[0]).begins_with("fence"):
				ReelB.contact_ao(self, [entry[1]],
					[maxf(float(entry[4]) * 1.9, 1.6)], 0.38)
			if prop_node and str(entry[0]).begins_with("fence_wood"):
				# Salmon-pink atlas -> weathered town wood (multiply tint).
				_tint_model(prop_node, Color(0.50, 0.42, 0.34))
			elif prop_node and str(entry[0]).begins_with("fence_stone"):
				_tint_model(prop_node, Color(0.78, 0.74, 0.68))
			if entry[4] > 0.0:
				colliders.append({"pos": entry[1], "radius": entry[4]})
			if entry[0].begins_with("fence") or entry[0].begins_with("wall"):
				# Fence glTF: length along local Z, body offset local
				# x=-1 (bounds checked) — collider was along X at pos,
				# ~2 m from the visual fence. Match visual exactly.
				var basis_y := Basis(Vector3.UP, float(entry[2]))
				var centre: Vector3 = entry[1] + basis_y * Vector3(-1.0, 0, 0) * float(entry[3])
				var dir := basis_y * Vector3(0, 0, 1)
				for offset in [-0.45, 0.0, 0.45]:
					colliders.append({"pos": centre + dir * offset * float(entry[3]), "radius": 0.42})
		else:
			# Landmarks are real-world-scale models now (Quaternius
			# trees ~7-9 m at scale 1); entry[3] is the plain
			# multiplier, no per-name scale override.
			var lm := _model(entry[0], entry[1], entry[2], entry[3])
			colliders.append({"pos": entry[1], "radius": 4.5})

func _find_anim(node: Node) -> AnimationPlayer:
	return BBActorRef.find_anim(node)


func _play_anim(anim: AnimationPlayer, anim_name: String, speed := 1.0) -> void:
	BBActorRef.play_anim(anim, anim_name, speed)


func _player_meshes() -> Array:
	var out: Array = []
	if not player_model:
		return out
	var stack: Array = [player_model]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for ch in n.get_children():
			stack.append(ch)
		if n is GeometryInstance3D:
			out.append(n)
	return out


func _build_player() -> void:
	_player_fade = -1.0  # force fade re-apply on the fresh model
	var keep_pos := Vector3(0, 0, 27)
	var keep_rot := 0.0
	if player:
		keep_pos = player.position
		keep_rot = player.rotation.y
		player.queue_free()
	player = Node3D.new()
	player.position = keep_pos
	player.rotation.y = keep_rot
	add_child(player)
	var scene: PackedScene = load(_current_character().path)
	player_model = scene.instantiate()
	var _pf: float = SC.character_scale(_current_character().path, _current_character().get("scale", 1.0)) * float(appearance.get("height_scale", 1.0))
	player_model.scale = Vector3(_pf * 0.84, _pf * 1.14, _pf * 0.84)  # tall, non-chibi
	player.add_child(player_model)
	player_anim = _find_anim(player_model)
	if player_anim:
		for loop_name in ["Idle", "Running_A", "Running_B", "Walking_A", "Jump_Idle"]:
			if player_anim.has_animation(loop_name):
				player_anim.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
		player_anim.play("Idle")
	player_anim_name = "Idle"
	cape_node = null
	for cape_name in ["Knight_Cape", "Rogue_Cape", "Barbarian_Cape",
			"Mage_Cape", "Ranger_Cape"]:
		cape_node = player_model.find_child(cape_name, true, false)
		if cape_node:
			break
	if cape_node:
		# Sit the cape behind the shoulder blades, clear of the torso.
		cape_node.position.z -= 0.1
		cape_node.rotation.x = 0.3
	_apply_gear()
	# Perf: ~21 skinned body parts -> merged by material. Toggleable
	# attachments/headgear/cape stay separate for _apply_gear.
	PerfRef.merge_skinned_parts(player_model,
		["1H_Sword", "1H_Sword_Offhand", "2H_Sword", "Round_Shield",
		"Badge_Shield", "Rectangle_Shield", "Spike_Shield", "Knife",
		"Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Throwable",
		"1H_Axe", "1H_Axe_Offhand", "2H_Axe", "Staff", "2H_Staff",
		"Wand", "Bow", "1H_Wand", "Mug", "Barbarian_Round_Shield",
		"Spellbook", "Spellbook_open", "Knight_Helmet", "Barbarian_Hat",
		"Mage_Hat", "Knight_Cape", "Rogue_Cape", "Barbarian_Cape",
		"Mage_Cape", "Ranger_Cape"])
	_fix_gear_culling(player_model)
	_w2_refresh()  # Lane W2 armour shell + set-bonus stats
	_apply_character_stats()



func _spawn_enemy(boss: bool, at_pos := Vector3.INF, stat_mult := 1.0,
		wild := false) -> Dictionary:
	var node := Node3D.new()
	if at_pos != Vector3.INF:
		node.position = at_pos
	elif boss:
		node.position = Vector3(0, 0, -60)
	else:
		var angle := randf() * TAU
		var radius := randf_range(20.0, 62.0)
		node.position = Vector3(cos(angle) * radius, 0, sin(angle) * radius - 6.0)
		if absf(node.position.x) < 8.0:
			node.position.x += 14.0
	var path := "res://assets/enemies/Skeleton_Warrior.glb" if boss \
		else "res://assets/enemies/Skeleton_Minion.glb"
	var scene: PackedScene = load(path)
	var model: Node3D = scene.instantiate()
	model.scale = Vector3.ONE * SC.scale_for(path, SC.BOSS_H if boss else SC.MINION_H)
	node.add_child(model)
	add_child(node)
	PerfRef.merge_skinned_parts(model, [], 170.0 if boss else 110.0)
	var anim := _find_anim(model)
	if anim:
		for loop_name in ["Idle", "Running_A", "Walking_A"]:
			if anim.has_animation(loop_name):
				anim.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
		anim.play("Idle")
	var hp := (340.0 if boss else 44.0) * stat_mult
	var enemy := {
		"node": node, "boss": boss, "anim": anim, "wild": wild,
		"hp": hp, "max_hp": hp,
		"speed": (2.15 if boss else randf_range(2.6, 3.6)) * (1.0 + (stat_mult - 1.0) * 0.25),
		"damage": (23.0 if boss else 8.5) * stat_mult,
		"xp": int((130 if boss else 13) * stat_mult),
		"attack_cd": 0.0, "phase": randf() * TAU, "slow_timer": 0.0,
		"bar_frac": 1.0, "bar_ghost": 1.0, "bar_ghost_delay": 0.0, "bar_alpha": 0.0,
	}
	_build_enemy_bar(enemy)
	enemies.append(enemy)
	return enemy


# Enemy nameplate bar. Root cause of the old glitch: billboard quads were
# children of the rotating enemy, and the fill offset rotated with the enemy
# while the quad faced the camera, so the fill slid sideways; bg/fg also
# shared one depth with no render order, flickering. Now the bar root is a
# scene-level node re-aimed at the camera every frame, parts are layered by
# render_priority + z offset, and it is styled like an action-RPG bar:
# dark frame, crimson fill draining from the right, pale damage ghost.
func _build_enemy_bar(enemy: Dictionary) -> void:
	var boss: bool = enemy.boss
	var width := 2.2 if boss else 1.2
	var root := Node3D.new()
	root.visible = false
	add_child(root)
	var parts := {}
	var layers := [
		["frame", width + 0.1, 0.34 if boss else 0.3, Color(0.05, 0.04, 0.07, 0.92), 10, 0.0],
		["bg", width, 0.24 if boss else 0.21, Color(0.16, 0.05, 0.06, 0.92), 11, 0.012],
		["ghost", width - 0.06, 0.17 if boss else 0.15, Color(0.98, 0.85, 0.55, 0.95), 12, 0.024],
		["fill", width - 0.06, 0.17 if boss else 0.15, Color(0.82, 0.16, 0.18, 0.98), 13, 0.036],
		["shine", width - 0.06, 0.05, Color(1.0, 0.65, 0.6, 0.55), 14, 0.048],
	]
	for layer in layers:
		var mi := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(layer[1], layer[2])
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = layer[3]
		mat.no_depth_test = true
		mat.render_priority = layer[4]
		mi.material_override = mat
		mi.mesh = quad
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 50.0
		mi.position = Vector3(0, 0.045 if layer[0] == "shine" else 0.0, layer[5])
		root.add_child(mi)
		parts[layer[0]] = mi
	# Segment ticks over the fill.
	for i in 3:
		var tick := MeshInstance3D.new()
		var tq := QuadMesh.new()
		tq.size = Vector2(0.025, 0.19 if boss else 0.17)
		var tm := StandardMaterial3D.new()
		tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tm.albedo_color = Color(0.05, 0.04, 0.07, 0.8)
		tm.no_depth_test = true
		tm.render_priority = 15
		tick.material_override = tm
		tick.mesh = tq
		tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tick.visibility_range_end = 50.0
		tick.position = Vector3(-width / 4.0 + i * width / 4.0, 0, 0.06)
		root.add_child(tick)
		parts["tick%d" % i] = tick
	enemy.bar_root = root
	enemy.bar_parts = parts
	enemy.bar_width = width - 0.06
	enemy.bar_y = SC.BAR_Y_BOSS if boss else SC.BAR_Y


func _update_enemy_bar(enemy: Dictionary, delta: float, dist: float) -> void:
	var frac: float = clampf(enemy.hp / enemy.max_hp, 0.0, 1.0)
	enemy.bar_frac = lerpf(enemy.bar_frac, frac, 1.0 - exp(-14.0 * delta))
	if absf(enemy.bar_frac - frac) < 0.002:
		enemy.bar_frac = frac
	enemy.bar_ghost_delay = maxf(0.0, enemy.bar_ghost_delay - delta)
	if enemy.bar_ghost_delay <= 0.0:
		enemy.bar_ghost = move_toward(enemy.bar_ghost, frac, delta * 0.45)
	var is_locked: bool = not locked_target.is_empty() and locked_target == enemy
	var aggro := 27.0 if enemy.boss else 18.0
	var want: bool = (enemy.hp < enemy.max_hp or dist < aggro or is_locked) and dist < 42.0
	enemy.bar_alpha = move_toward(enemy.bar_alpha, 1.0 if want else 0.0, delta * 4.5)
	var root: Node3D = enemy.bar_root
	root.visible = enemy.bar_alpha > 0.02
	if not root.visible:
		return
	# Screen-aligned: copy the camera basis so the bar never twists.
	root.global_transform = Transform3D(camera.global_transform.basis,
		enemy.node.position + Vector3(0, enemy.bar_y, 0))
	var w: float = enemy.bar_width
	for part_name in ["ghost", "fill", "shine"]:
		var f: float = enemy.bar_ghost if part_name == "ghost" else enemy.bar_frac
		var mi: MeshInstance3D = enemy.bar_parts[part_name]
		mi.scale.x = maxf(f, 0.001)
		mi.position.x = -(1.0 - f) * w * 0.5
	for part_name in enemy.bar_parts:
		var mat := (enemy.bar_parts[part_name].material_override as StandardMaterial3D)
		mat.albedo_color.a = enemy.bar_alpha * (0.92 if part_name in ["frame", "bg"] else 0.98)
	var fill_mat := (enemy.bar_parts.fill.material_override as StandardMaterial3D)
	var pulse := 0.75 + sin(elapsed * 9.0) * 0.25 if frac < 0.25 else 1.0
	fill_mat.albedo_color = Color(0.95, 0.3, 0.2).lerp(Color(0.78, 0.14, 0.17), frac)
	fill_mat.albedo_color.a = enemy.bar_alpha * pulse
	var frame_mat := (enemy.bar_parts.frame.material_override as StandardMaterial3D)
	frame_mat.albedo_color = Color(0.85, 0.65, 0.25, enemy.bar_alpha) if is_locked \
		else Color(0.05, 0.04, 0.07, enemy.bar_alpha * 0.92)


func _creator_glyph(char_name: String) -> String:
	return BBHudRef.creator_glyph(char_name)


## Creator preview staging: model front (+Z) on the north gate path
## (0, -14), castle gate as backdrop — clear of everything that
## occluded it in town: the z=30 fence/houses at the old (0, 27)
## spawn, the fountain basin at plaza centre (0, 16), and the Ledger
## Stone plaque board at (-3, 24) (the QA brown box). Framed in the
## centre column between the roster/info panels, warm key light
## front-right. _start_dive() returns the player to the town spawn.
func _stage_creator_preview() -> void:
	if player:
		player.position = Vector3(0,
			Terrain.ground_height(0, -14, 0.0), -14)
		player.rotation.y = 0.0
	_creator_sway_t = 0.0
	cam_yaw = 0.45 * sin(1.15)  # opening front three-quarter
	cam_distance = 3.2
	cam_pitch = 0.14
	cam_pos = Vector3.ZERO
	var light := get_node_or_null("CreatorPreviewLight") as OmniLight3D
	if light and player:
		light.position = player.position + Vector3(2.2, 3.2, 2.6)


## --- Class select (real 3D, no pasted figure) ---
## Background = floating-castle art cropped below its baked title
## (background only). Centre figure is the REAL 3D model for the
## selected class (BBDiveIntro.AppearancePreview SubViewport):
## changing class swaps model + native gear + preview animation;
## drag rotates it. Live navy/gold panels left/right, real visible
## Dive In + menu buttons. All 18 roster entries scroll in the left
## cards; gear/name/host/join live in the bottom-left drawer.

func _sel_style(bg: Color, border: Color, bw := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(2)
	s.content_margin_left = 14.0
	s.content_margin_right = 14.0
	s.content_margin_top = 12.0
	s.content_margin_bottom = 12.0
	return s


func _sel_portrait(char_name: String) -> Texture2D:
	var n := char_name.to_lower()
	var file := "portrait-knight.jpg"
	if "barbarian" in n or "dwarf" in n or "mercenary" in n:
		file = "portrait-barbarian.jpg"
	elif "mage" in n or "sorceress" in n:
		file = "portrait-mage.jpg"
	elif "rogue" in n or "ranger" in n or "gunner" in n \
			or "ronin" in n or "rapier" in n or "catfolk" in n \
			or "elf" in n:
		file = "portrait-rogue.jpg"
	return load("res://assets/ui/" + file) as Texture2D


func _sel_subtitle(c: Dictionary) -> String:
	match str(c.name):
		"Knight": return "Balanced • Noble • Sword"
		"Barbarian": return "High Power • Melee"
		"Mage": return "High Magic • AoE"
		"Ranger": return "Swift • Critical"
		"Rogue": return "Swift • Critical"
		_: return str(c.class)


func _sel_epithet(c: Dictionary) -> String:
	match str(c.name):
		"Knight": return "The Oathbound Blade"
		"Barbarian": return "The Emberfall Brute"
		"Mage": return "The Azure Arcanist"
		"Ranger": return "The Skywatch Archer"
		"Rogue": return "The Silent Fang"
		_: return str(c.class)


func _sel_desc(c: Dictionary) -> String:
	match str(c.name):
		"Knight":
			return "A disciplined knight of the Azure Order.\nMaster of the sword, guardian of the vow."
		"Barbarian":
			return "A mountain of muscle and fury.\nLittle mana, enormous staying power."
		"Mage":
			return "Fragile frame, enormous mana pool.\nBends fire, frost and storm to her will."
		"Ranger":
			return "Fast feet and sharper eyes.\nStrikes first from the castle spires."
		"Rogue":
			return "Quick blades, quicker exits.\nCrits hard, then vanishes."
		_:
			return "%s.\nA climber of the Floating Castle, ready to dive." \
				% str(c.class)


## Preview animation per class family (real model animation).
func _sel_preview_animation() -> String:
	var n := str(_current_character().name).to_lower()
	if "mage" in n or "sorceress" in n:
		return "Spellcast_Raise"
	if "rogue" in n or "ronin" in n or "rapier" in n or "elf" in n:
		return "1H_Melee_Attack_Stab"
	if "barbarian" in n or "dwarf" in n:
		return "2H_Melee_Attack_Chop"
	if "gunner" in n or "ranger" in n:
		return "1H_Ranged_Shoot"
	return "Idle"


## Push the selected class into the centre 3D preview: model, native
## gear and animation all change with the roster selection.
func _sync_select_preview() -> void:
	if not creator_layer or not creator_layer.has_meta("ui"):
		return
	var ui: Dictionary = creator_layer.get_meta("ui")
	if not ui.has("preview"):
		return
	var preview = ui.preview
	preview.set_show_gear(true)
	preview.set_show_height_label(false)
	preview.set_model_path(_current_character().path)
	preview.set_appearance(appearance)
	preview.play_preview_animation(_sel_preview_animation())


func _build_creator() -> void:
	_stage_creator_preview()
	if not creator_layer:
		creator_layer = CanvasLayer.new()
		add_child(creator_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	creator_layer.add_child(root)
	root.visible = game_state != "dive_intro"
	var ui := {}
	ui["root"] = root
	var navy := Color(0.016, 0.043, 0.094, 1.0)
	var navy_soft := Color(0.027, 0.071, 0.141, 0.92)
	var gold := Color(0.83, 0.68, 0.38)
	var gold_bright := Color(1.0, 0.88, 0.55)
	var cream := Color(0.96, 0.92, 0.82)
	var dim_text := Color(0.78, 0.80, 0.84)
	# Background art only (castle/moon/waterfalls, title cropped
	# out). No character is in this image.
	var bg_tex := AtlasTexture.new()
	bg_tex.atlas = load("res://assets/ui/threshold-backdrop-clean.jpg")
	bg_tex.region = Rect2(0, 255, 1600, 645)
	var plate := TextureRect.new()
	plate.texture = bg_tex
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode = TextureRect.STRETCH_SCALE
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(plate)
	ui["plate"] = plate
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.03, 0.08, 0.32)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	ui["shade"] = shade
	# Real animated 3D model for the selected class, centre column.
	var preview = BBDiveIntroRef.AppearancePreview.new()
	preview.set_show_gear(true)
	preview.set_model_path(_current_character().path)
	preview.set_appearance(appearance)
	preview.play_preview_animation(_sel_preview_animation())
	root.add_child(preview)
	ui["preview"] = preview
	var drag_hint := UiKitRef.label("Drag to rotate", 13,
		Color(0.92, 0.85, 0.68),
		{"serif": true, "italic": true, "shadow": true,
		"align": HORIZONTAL_ALIGNMENT_CENTER})
	drag_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(drag_hint)
	ui["drag_hint"] = drag_hint
	# Drifting gold motes over the platform (subtle life).
	var motes := CPUParticles2D.new()
	motes.amount = 42
	motes.lifetime = 7.0
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(300, 240)
	motes.direction = Vector2(0.25, -1)
	motes.spread = 24.0
	motes.initial_velocity_min = 6.0
	motes.initial_velocity_max = 18.0
	motes.scale_amount_min = 1.2
	motes.scale_amount_max = 2.6
	motes.color = Color(1.0, 0.84, 0.45, 0.55)
	root.add_child(motes)
	ui["motes"] = motes
	# Pulsing warm glow over the baked red Dive In banner.
	var dive_glow := ColorRect.new()
	dive_glow.color = Color(1.0, 0.32, 0.16, 0.0)
	dive_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dive_glow)
	ui["dive_glow"] = dive_glow
	# --- Left: SELECT CLASS portrait cards (all 18, scrolling) ---
	var roster_panel := PanelContainer.new()
	roster_panel.add_theme_stylebox_override("panel",
		_sel_style(navy, Color(gold, 0.75), 1))
	root.add_child(roster_panel)
	ui["roster_panel"] = roster_panel
	var roster_v := VBoxContainer.new()
	roster_v.add_theme_constant_override("separation", 7)
	roster_panel.add_child(roster_v)
	roster_v.add_child(UiKitRef.label("SELECT CLASS", 16, cream,
		{"title": true, "weight": 700, "spacing": 2.0,
		"align": HORIZONTAL_ALIGNMENT_CENTER, "shadow": true}))
	roster_v.add_child(UiKitRef.gold_rule())
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roster_v.add_child(scroll)
	ui["roster_scroll"] = scroll
	var roster_box := VBoxContainer.new()
	roster_box.add_theme_constant_override("separation", 8)
	roster_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(roster_box)
	ui["roster_box"] = roster_box
	var roster_cards: Array = []
	for i in roster.size():
		var c: Dictionary = roster[i]
		var card := Button.new()
		card.custom_minimum_size = Vector2(0, 96)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.clip_contents = true
		card.tooltip_text = "%s — %s" % [str(c.name), str(c.class)]
		var h := HBoxContainer.new()
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(h)
		var portrait := TextureRect.new()
		portrait.texture = _sel_portrait(str(c.name))
		portrait.custom_minimum_size = Vector2(76, 0)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(portrait)
		var texts := VBoxContainer.new()
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		texts.add_theme_constant_override("separation", 4)
		texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(texts)
		var name_l := UiKitRef.label(str(c.name), 23, cream,
			{"serif": true, "shadow": true, "wrap": true})
		texts.add_child(name_l)
		texts.add_child(UiKitRef.label(_sel_subtitle(c), 11, dim_text,
			{"serif": true, "shadow": true, "wrap": true}))
		var dia := UiKitRef.label("◆", 15, gold_bright,
			{"align": HORIZONTAL_ALIGNMENT_CENTER, "shadow": true})
		dia.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dia)
		card.set_meta("name_label", name_l)
		card.set_meta("diamond", dia)
		var idx := i
		card.pressed.connect(func() -> void:
			appearance.character = idx
			_build_player()
			_sync_select_preview()
			_refresh_creator_info()
			hud_layer.visible = false
			_play_sfx("ui_click"))
		roster_box.add_child(card)
		roster_cards.append(card)
	ui["roster_cards"] = roster_cards
	roster_v.add_child(UiKitRef.gold_rule())
	roster_v.add_child(UiKitRef.label("CLASS RANK", 13, cream,
		{"title": true, "weight": 700, "spacing": 2.0,
		"align": HORIZONTAL_ALIGNMENT_CENTER, "shadow": true}))
	var rank_stars := UiKitRef.label("★★★★☆", 19, gold_bright,
		{"align": HORIZONTAL_ALIGNMENT_CENTER, "shadow": true})
	roster_v.add_child(rank_stars)
	ui["rank_stars"] = rank_stars
	# --- Right: class detail panel ---
	var info_panel := PanelContainer.new()
	var ip := _sel_style(navy, Color(gold, 0.75), 1)
	ip.content_margin_left = 24.0
	ip.content_margin_right = 24.0
	ip.content_margin_top = 18.0
	ip.content_margin_bottom = 16.0
	info_panel.add_theme_stylebox_override("panel", ip)
	root.add_child(info_panel)
	ui["info_panel"] = info_panel
	var info_v := VBoxContainer.new()
	info_v.add_theme_constant_override("separation", 3)
	info_panel.add_child(info_v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	info_v.add_child(head)
	var head_v := VBoxContainer.new()
	head_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_v.add_theme_constant_override("separation", 2)
	head.add_child(head_v)
	var info_name := UiKitRef.label("KNIGHT", 33, gold_bright,
		{"title": true, "weight": 800, "spacing": 1.0, "shadow": true})
	head_v.add_child(info_name)
	ui["info_name"] = info_name
	var info_class := UiKitRef.label("", 15, Color(0.62, 0.76, 1.0),
		{"serif": true, "shadow": true, "wrap": true})
	head_v.add_child(info_class)
	ui["info_class"] = info_class
	var crest := TextureRect.new()
	crest.texture = load("res://assets/ui/crest-knight.png")
	crest.custom_minimum_size = Vector2(72, 64)
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(crest)
	var info_desc := UiKitRef.label("", 14, cream,
		{"serif": true, "shadow": true, "wrap": true})
	info_desc.autowrap_mode = TextServer.AUTOWRAP_OFF
	info_v.add_child(info_desc)
	ui["info_desc"] = info_desc
	info_v.add_child(UiKitRef.gold_rule())
	# Stat rows: glyph · name · bar · value (real game stats).
	var stat_defs := [["♥", "HP", Color(0.90, 0.16, 0.14)],
		["◆", "MP", Color(0.16, 0.55, 0.98)],
		["⚔", "Attack", Color(0.96, 0.55, 0.14)],
		["⛨", "Defense", Color(0.10, 0.72, 0.78)]]
	var stat_fills: Array = []
	var stat_values: Array = []
	for sd in stat_defs:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 9)
		info_v.add_child(row)
		var glyph := UiKitRef.label(sd[0], 15, cream, {"shadow": true})
		glyph.custom_minimum_size = Vector2(20, 0)
		row.add_child(glyph)
		var sname := UiKitRef.label(sd[1], 15, cream,
			{"serif": true, "shadow": true})
		sname.custom_minimum_size = Vector2(66, 0)
		row.add_child(sname)
		var track := Panel.new()
		track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		track.custom_minimum_size = Vector2(60, 7)
		track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ts := StyleBoxFlat.new()
		ts.bg_color = Color(0.05, 0.07, 0.11, 0.95)
		ts.border_color = Color(gold, 0.35)
		ts.set_border_width_all(1)
		ts.set_corner_radius_all(2)
		track.add_theme_stylebox_override("panel", ts)
		row.add_child(track)
		var fill := ColorRect.new()
		fill.color = sd[2]
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.set_anchors_preset(Control.PRESET_CENTER_LEFT)
		fill.offset_top = -3.0
		fill.offset_bottom = 3.0
		track.add_child(fill)
		stat_fills.append(fill)
		var val := UiKitRef.label("0", 16, cream,
			{"serif": true, "shadow": true,
			"align": HORIZONTAL_ALIGNMENT_RIGHT})
		val.custom_minimum_size = Vector2(48, 0)
		row.add_child(val)
		stat_values.append(val)
	ui["stat_fills"] = stat_fills
	ui["stat_values"] = stat_values
	info_v.add_child(UiKitRef.gold_rule())
	info_v.add_child(UiKitRef.label("◆  SWORD SKILLS", 16, cream,
		{"title": true, "weight": 700, "spacing": 1.5, "shadow": true}))
	var skills := [
		["skill-1.jpg", "Ember Blade",
			"A swift, burning strike. 180% ATK", "20 MP"],
		["skill-2.jpg", "Glacial Arc",
			"Frost arc that slows nearby foes.", "30 MP"],
		["skill-3.jpg", "Storm Edge",
			"Lightning-charged sweeping slash.", "35 MP"],
		["skill-4.jpg", "Dash Slash",
			"Dash through foes with holy light.", "10 MP"]]
	for sk in skills:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		info_v.add_child(row)
		var icon := TextureRect.new()
		icon.texture = load("res://assets/ui/" + sk[0])
		icon.custom_minimum_size = Vector2(40, 40)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var texts := VBoxContainer.new()
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		texts.add_theme_constant_override("separation", 2)
		texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(texts)
		texts.add_child(UiKitRef.label(sk[1], 17, cream,
			{"serif": true, "shadow": true}))
		var sk_desc := UiKitRef.label(sk[2], 12, dim_text,
			{"serif": true, "shadow": true})
		texts.add_child(sk_desc)
		var mp := UiKitRef.label(sk[3], 15, Color(0.45, 0.68, 1.0),
			{"serif": true, "shadow": true,
			"align": HORIZONTAL_ALIGNMENT_RIGHT})
		mp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(mp)
		var hair := ColorRect.new()
		hair.color = Color(gold, 0.28)
		hair.custom_minimum_size = Vector2(0, 1)
		hair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_v.add_child(hair)
	creator_info = UiKitRef.label("", 11, Color(0.82, 0.80, 0.72),
		{"serif": true, "italic": true, "shadow": true})
	creator_info.clip_text = true
	info_v.add_child(creator_info)
	# Pin rows to natural height: VBox stretch distribution was
	# squashing the last skill rows/icons.
	for child in info_v.get_children():
		(child as Control).size_flags_vertical = \
			Control.SIZE_SHRINK_BEGIN
	# --- Compact drawer: gear / name / host / join (icon-opened) ---
	var drawer := PanelContainer.new()
	drawer.add_theme_stylebox_override("panel",
		_sel_style(Color(0.016, 0.043, 0.094, 0.96),
			Color(gold, 0.85), 1))
	drawer.visible = false
	root.add_child(drawer)
	ui["drawer"] = drawer
	ui["drawer_mode"] = ""
	var drawer_v := VBoxContainer.new()
	drawer_v.add_theme_constant_override("separation", 8)
	drawer.add_child(drawer_v)
	var drawer_title := UiKitRef.label("Equipment", 19, gold_bright,
		{"title": true, "weight": 800, "spacing": 1.5, "shadow": true})
	drawer_v.add_child(drawer_title)
	ui["drawer_title"] = drawer_title
	var drawer_body := UiKitRef.label("", 13, cream,
		{"serif": true, "shadow": true, "wrap": true})
	drawer_v.add_child(drawer_body)
	ui["drawer_body"] = drawer_body
	var gear_box := GridContainer.new()
	gear_box.columns = 3
	gear_box.add_theme_constant_override("h_separation", 8)
	gear_box.add_theme_constant_override("v_separation", 8)
	drawer_v.add_child(gear_box)
	ui["gear_box"] = gear_box
	creator_buttons.clear()
	var rows := [["Character", "character"], ["Weapon", "weapon"],
		["Shield", "shield"], ["Helmet", "helmet"],
		["Cape", "cape"], ["Pauldrons", "pauldrons"]]
	for i in rows.size():
		var button := UiKitRef.button(rows[i][0], Vector2(150, 40),
			false, 12)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.clip_text = true
		var key: String = rows[i][1]
		button.pressed.connect(func() -> void: _cycle_appearance(key))
		gear_box.add_child(button)
		creator_buttons.append(button)
	var name_field := LineEdit.new()
	name_field.placeholder_text = "Your name"
	UiKitRef.style_line_edit(name_field, 14)
	name_field.text_changed.connect(func(t: String) -> void:
		player_name = t.strip_edges() if t.strip_edges() != "" else "Climber")
	drawer_v.add_child(name_field)
	ui["name_field"] = name_field
	var mp_row := HBoxContainer.new()
	mp_row.add_theme_constant_override("separation", 8)
	drawer_v.add_child(mp_row)
	var host_button := UiKitRef.button("Host Game", Vector2(140, 36),
		false, 14)
	host_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_button.pressed.connect(_mp_host)
	mp_row.add_child(host_button)
	ui["host_button"] = host_button
	var ip_field := LineEdit.new()
	ip_field.placeholder_text = "Host IP (e.g. 192.168.1.5)"
	ip_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiKitRef.style_line_edit(ip_field, 14)
	mp_row.add_child(ip_field)
	ui["ip_field"] = ip_field
	var join_button := UiKitRef.button("◆ Join Game ◆", Vector2(280, 38),
		true, 15)
	join_button.pressed.connect(func() -> void: _mp_join(ip_field.text))
	ip_field.text_submitted.connect(func(t: String) -> void:
		_mp_join(t))
	drawer_v.add_child(join_button)
	ui["join_button"] = join_button
	var mp_status := UiKitRef.label("", 13,
		Color(1.0, 0.88, 0.55),
		{"serif": true, "shadow": true, "wrap": true,
		"align": HORIZONTAL_ALIGNMENT_CENTER})
	drawer_v.add_child(mp_status)
	ui["mp_status"] = mp_status
	drawer_v.add_child(UiKitRef.label(
		"Host: share your IP · Join: enter host IP", 11,
		Color(0.92, 0.85, 0.68),
		{"serif": true, "italic": true,
		"align": HORIZONTAL_ALIGNMENT_CENTER, "shadow": true}))
	# --- Real visible Dive In + menu buttons ---
	var start := UiKitRef.button("◆  DIVE IN  ◆", Vector2(320, 64),
		true, 22)
	start.tooltip_text = "Dive In"
	start.pressed.connect(_start_dive)
	root.add_child(start)
	ui["start"] = start
	var icon_modes := ["Inventory", "Equipment", "Appearance", "Lore"]
	var icon_buttons: Array = []
	for mode in icon_modes:
		var b := UiKitRef.button(mode, Vector2(130, 44), false, 14)
		b.tooltip_text = mode
		var m: String = mode
		b.pressed.connect(func() -> void: _toggle_creator_drawer(m))
		root.add_child(b)
		icon_buttons.append(b)
	ui["icon_buttons"] = icon_buttons
	# Counter pill with ‹ › roster arrows (covers baked 01 / 04).
	var counter := PanelContainer.new()
	var cs := _sel_style(Color(0.016, 0.043, 0.094, 0.97),
		Color(gold, 0.55), 1)
	cs.content_margin_left = 6.0
	cs.content_margin_right = 6.0
	cs.content_margin_top = 2.0
	cs.content_margin_bottom = 2.0
	cs.set_corner_radius_all(14)
	counter.add_theme_stylebox_override("panel", cs)
	root.add_child(counter)
	ui["counter"] = counter
	var counter_h := HBoxContainer.new()
	counter_h.add_theme_constant_override("separation", 10)
	counter.add_child(counter_h)
	for dir in [-1, 1]:
		var arrow := Button.new()
		arrow.text = "‹" if dir < 0 else "›"
		arrow.custom_minimum_size = Vector2(34, 28)
		arrow.add_theme_font_size_override("font_size", 22)
		arrow.add_theme_color_override("font_color", gold_bright)
		arrow.add_theme_color_override("font_hover_color", Color.WHITE)
		arrow.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		arrow.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		arrow.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		arrow.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var d: int = dir
		arrow.pressed.connect(func() -> void: _step_creator_roster(d))
		counter_h.add_child(arrow)
		if dir < 0:
			var counter_label := UiKitRef.label("01 / 18", 15, cream,
				{"serif": true, "shadow": true,
				"align": HORIZONTAL_ALIGNMENT_CENTER})
			counter_label.size_flags_vertical = \
				Control.SIZE_SHRINK_CENTER
			counter_h.add_child(counter_label)
			ui["counter_label"] = counter_label
	creator_layer.set_meta("ui", ui)
	var preview_light := OmniLight3D.new()
	preview_light.name = "CreatorPreviewLight"
	preview_light.light_color = Color(1.0, 0.85, 0.62)
	preview_light.light_energy = 0.9
	preview_light.omni_range = 9.0
	preview_light.shadow_enabled = false
	preview_light.position = player.position + Vector3(2.2, 3.2, 2.6)
	add_child(preview_light)
	dive_overlay = ColorRect.new()
	dive_overlay.color = Color(0.02, 0.05, 0.12, 0.0)
	dive_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	dive_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	creator_layer.add_child(dive_overlay)
	respawn_button = UiKitRef.button("RESPAWN", Vector2(300, 54), true, 22)
	respawn_button.visible = false
	respawn_button.pressed.connect(func() -> void: _respawn_player())
	creator_layer.add_child(respawn_button)
	dive_label = _label(creator_layer, Vector2(240, 300), 54)
	dive_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)
	_layout_creator()
	_layout_hud()
	call_deferred("_layout_hud")
	call_deferred("_layout_creator")
	_refresh_creator_info()
	hud_layer.visible = false


func _toggle_creator_drawer(mode: String) -> void:
	if not creator_layer or not creator_layer.has_meta("ui"):
		return
	var ui: Dictionary = creator_layer.get_meta("ui")
	var drawer := ui.drawer as Control
	if drawer.visible and str(ui.drawer_mode) == mode:
		drawer.visible = false
		ui["drawer_mode"] = ""
	else:
		drawer.visible = true
		ui["drawer_mode"] = mode
		(ui.drawer_title as Label).text = mode
		match mode:
			"Inventory":
				(ui.drawer_body as Label).text = \
					"Your pack travels with you into the castle. " \
					+ "Gear below is what you dive with."
			"Equipment":
				(ui.drawer_body as Label).text = \
					"Tap a slot to cycle it. Weapon, shield and " \
					+ "helmet change your build in the dive."
			"Appearance":
				(ui.drawer_body as Label).text = \
					"Cycle climber, cape and pauldrons — the " \
					+ "preview updates as you choose."
			"Lore":
				(ui.drawer_body as Label).text = \
					"The Floating Castle hangs above the clouds " \
					+ "of Emberfall. Clear each floor, climb " \
					+ "toward the spires, and do not fall."
	creator_layer.set_meta("ui", ui)
	_play_sfx("ui_click")


func _step_creator_roster(dir: int) -> void:
	if roster.is_empty():
		return
	appearance.character = posmod(appearance.character + dir,
		roster.size())
	_build_player()
	_sync_select_preview()
	_refresh_creator_info()
	hud_layer.visible = false
	_play_sfx("ui_click")


func _on_viewport_resized() -> void:
	_layout_creator()
	_layout_hud()


## Layout as viewport fractions, so panels/preview/buttons stay
## registered at any window size.
func _layout_creator() -> void:
	if not creator_layer or not creator_layer.has_meta("ui"):
		return
	var ui: Dictionary = creator_layer.get_meta("ui")
	var v := get_viewport().get_visible_rect().size
	var plate := ui.plate as Control
	plate.position = Vector2(-v.x * 0.008, -v.y * 0.008)
	plate.size = v * 1.016
	ui["plate_base"] = plate.position
	var motes := ui.motes as CPUParticles2D
	motes.position = Vector2(v.x * 0.485, v.y * 0.62)
	motes.emission_rect_extents = Vector2(v.x * 0.20, v.y * 0.34)
	var left := Rect2(v.x * 0.0137, v.y * 0.030,
		v.x * 0.199, v.y * 0.810)
	(ui.roster_panel as Control).position = left.position
	(ui.roster_panel as Control).size = left.size
	var card_h := maxf(64.0, (left.size.y - 168.0) / 4.0)
	for card in ui.roster_cards:
		(card as Button).custom_minimum_size.y = card_h
	var right := Rect2(v.x * 0.700, v.y * 0.028,
		v.x * 0.284, v.y * 0.822)
	(ui.info_panel as Control).position = right.position
	(ui.info_panel as Control).size = right.size
	# Real 3D preview: centre column between the panels.
	if ui.has("preview"):
		var preview := ui.preview as Control
		preview.position = Vector2(v.x * 0.235, v.y * 0.015)
		preview.size = Vector2(v.x * 0.44, v.y * 0.895)
		var hint := ui.drag_hint as Control
		hint.position = Vector2(v.x * 0.235, v.y * 0.915)
		hint.size = Vector2(v.x * 0.44, 24)
	# Appearance/gear drawer: bottom-left, above the menu buttons,
	# clear of the centre model.
	var drawer := ui.drawer as Control
	drawer.position = Vector2(v.x * 0.0137, v.y * 0.395)
	drawer.size = Vector2(v.x * 0.44, v.y * 0.490)
	# Dive In under the info panel.
	var dive := Rect2(v.x * 0.712, v.y * 0.862,
		v.x * 0.256, v.y * 0.098)
	(ui.start as Control).position = dive.position
	(ui.start as Control).size = dive.size
	(ui.dive_glow as Control).position = dive.position + Vector2(14, 8)
	(ui.dive_glow as Control).size = dive.size - Vector2(28, 16)
	# Menu buttons row, bottom-left.
	for i in ui.icon_buttons.size():
		var b := ui.icon_buttons[i] as Control
		b.position = Vector2(v.x * 0.0137 + i * (v.x * 0.108 + 8.0),
			v.y * 0.898)
		b.size = Vector2(v.x * 0.108, v.y * 0.062)
	# Counter pill bottom-centre.
	var counter := ui.counter as Control
	counter.position = Vector2(v.x * 0.500 - 88.0, v.y * 0.943)
	counter.size = Vector2(176, 34)
	if respawn_button:
		respawn_button.position = Vector2((v.x - 300.0) * 0.5, v.y - 160.0)
		respawn_button.size = Vector2(300, 54)
	if dive_label:
		dive_label.position = Vector2((v.x - 800.0) * 0.5, v.y * 0.42)
		dive_label.size = Vector2(800, 80)


func _cycle_appearance(key: String) -> void:
	var count := 2
	match key:
		"character": count = roster.size()
		"weapon": count = WEAPON_REGISTRY.size()
		"shield": count = SHIELD_REGISTRY.size()
		"helmet": count = HELMET_REGISTRY.size()
	appearance[key] = (appearance[key] + 1) % count
	_build_player()
	_sync_select_preview()
	_refresh_creator_info()
	hud_layer.visible = false
	_play_sfx("ui_click")


func _refresh_creator_info() -> void:
	var c := _current_character()
	var atk := int(14.0 + c.hp * 0.06 + c.speed * 8.0)
	var def := int(c.hp * 0.11)
	if creator_layer and creator_layer.has_meta("ui"):
		var ui: Dictionary = creator_layer.get_meta("ui")
		(ui.info_name as Label).text = str(c.name).to_upper()
		(ui.info_class as Label).text = "Lv. 01 — %s" % _sel_epithet(c)
		(ui.info_desc as Label).text = _sel_desc(c)
		var values := [int(c.hp), int(c.mana), atk, def]
		var fracs := [c.hp / 160.0, c.mana / 170.0,
			float(atk) / 40.0, float(def) / 20.0]
		for i in values.size():
			(ui.stat_values[i] as Label).text = str(values[i])
			var fill := ui.stat_fills[i] as ColorRect
			fill.anchor_right = clampf(fracs[i], 0.04, 1.0)
			fill.offset_right = 0.0
		var stars := 5 if c.hp + c.mana >= 230.0 \
			else (4 if c.hp + c.mana >= 200.0 else 3)
		(ui.rank_stars as Label).text = "★".repeat(stars) \
			+ "☆".repeat(5 - stars)
		(ui.counter_label as Label).text = "%02d / %02d" % [
			appearance.character + 1, roster.size()]
		var gold := Color(0.83, 0.68, 0.38)
		for i in ui.roster_cards.size():
			var card := ui.roster_cards[i] as Button
			var sel: bool = i == appearance.character
			var bg := Color(0.055, 0.115, 0.235, 0.98) if sel \
				else Color(0.020, 0.055, 0.115, 0.96)
			var border := Color(1.0, 0.85, 0.45) if sel \
				else Color(gold, 0.38)
			for state in ["normal", "hover", "pressed", "focus"]:
				var s := _sel_style(
					bg.lightened(0.06) if state == "hover" else bg,
					border, 2 if sel else 1)
				s.content_margin_left = 0.0
				s.content_margin_right = 8.0
				s.content_margin_top = 0.0
				s.content_margin_bottom = 0.0
				if sel:
					s.shadow_color = Color(1.0, 0.78, 0.30, 0.45)
					s.shadow_size = 6
				card.add_theme_stylebox_override(state, s)
			(card.get_meta("name_label") as Label) \
				.add_theme_color_override("font_color",
					Color(1.0, 0.90, 0.62) if sel
					else Color(0.96, 0.92, 0.82))
			(card.get_meta("diamond") as Label).visible = sel
		if appearance.character >= 0 \
				and appearance.character < ui.roster_cards.size():
			(ui.roster_scroll as ScrollContainer) \
				.ensure_control_visible(
					ui.roster_cards[appearance.character])
		var gear_names := [str(c.name),
			str(WEAPON_REGISTRY[appearance.weapon].name),
			str(SHIELD_REGISTRY[appearance.shield].name),
			str(HELMET_REGISTRY[appearance.helmet].name),
			"On" if appearance.cape == 1 else "Off",
			"On" if appearance.pauldrons == 1 else "Off"]
		var gear_titles := ["CHARACTER", "WEAPON", "SHIELD", "HELMET",
			"CAPE", "PAULDRONS"]
		for i in mini(gear_names.size(), creator_buttons.size()):
			(creator_buttons[i] as Button).text = "%s\n%s" % [
				gear_titles[i], gear_names[i]]
	if creator_info:
		creator_info.text = "⚔ %s · ◈ %s · ▲ %s · Cape %s" % [
			WEAPON_REGISTRY[appearance.weapon].name,
			SHIELD_REGISTRY[appearance.shield].name,
			HELMET_REGISTRY[appearance.helmet].name,
			"On" if appearance.cape == 1 else "Off"]


func _size_creator_info() -> void:
	pass  # concept panel sizes itself; kept for legacy callers



## Round 4 dive intro: shown once on first start, before the creator.
## Esc skips straight to the creator (also handled in _unhandled_input);
## --skip-dive-intro bypasses it for test drivers. Host/join live on the
## creator screen and are untouched.
## Toggle every direct 3D child (world, player, lights, camera rig).
## Used while the opaque dive menu covers the screen so the GPU does
## zero world work in menus. CanvasLayers (UI) are untouched.
func _set_world_visible(v: bool) -> void:
	for child in get_children():
		if child is Node3D:
			(child as Node3D).visible = v

func _show_dive_intro() -> void:
	if _dive_intro_done or OS.get_cmdline_user_args().has("--skip-dive-intro"):
		return
	game_state = "dive_intro"
	_set_world_visible(false)  # opaque menu: don't render town/shadows/glow behind it
	if creator_layer and creator_layer.has_meta("ui"):
		(creator_layer.get_meta("ui").root as Control).visible = false
	dive_intro = BBDiveIntroRef.new()
	creator_layer.add_child(dive_intro)
	dive_intro.finished.connect(_on_dive_intro_finished)
	dive_intro.menu_action.connect(_on_dive_menu_action)
	dive_intro.start({"player_name": player_name, "floor": floor_num,
		"language": dive_language,
		"model_path": _current_character().path,
		"date_text": calendar.date_text() if calendar else ""})


func _on_dive_menu_action(action: String) -> void:
	match action:
		"settings":
			_open_settings()
		"exit_title":
			get_tree().quit()


func _on_dive_intro_finished(result: Dictionary) -> void:
	_dive_intro_done = true
	dive_language = str(result.get("language", "en"))
	dive_appearance = (result.get("appearance", {}) as Dictionary).duplicate()
	for key in dive_appearance:
		appearance[key] = dive_appearance[key]
	if dive_intro and is_instance_valid(dive_intro):
		dive_intro.queue_free()
	dive_intro = null
	game_state = "creator"
	_set_world_visible(true)
	_ensure_deferred("creator")
	if creator_layer and creator_layer.has_meta("ui"):
		(creator_layer.get_meta("ui").root as Control).visible = true
	_build_player()  # applies height_scale from the dive appearance
	_stage_creator_preview()  # re-frame front 3/4 on the plaza
	_refresh_creator_info()
	hud_layer.visible = false
	_show_message("Welcome, %s. Create your swordsman, then dive in." % player_name)


func _start_dive() -> void:
	_ensure_deferred("creator")  # dive overlay/label live there
	if dive_intro and is_instance_valid(dive_intro):
		dive_intro.queue_free()
		dive_intro = null
	_dive_intro_done = true
	game_state = "dive"
	dive_timer = 0.0
	# Creator preview is staged on the gate path; the dive itself
	# lands at the town spawn as before.
	if player:
		player.position = Vector3(0,
			Terrain.ground_height(0, 27, 0.0), 27)
		player.rotation.y = PI
	cam_pos = Vector3.ZERO
	for child in creator_layer.get_children():
		if child != dive_label and child != dive_overlay:
			child.visible = false
	_play_sfx("door_open_1")


func _update_dive(delta: float) -> void:
	dive_timer += delta
	# Fade to deep blue, hold, then fade back in as you arrive.
	var fade := sin(clampf(dive_timer / 3.4, 0.0, 1.0) * PI)
	dive_overlay.color.a = fade * 0.92
	dive_label.modulate.a = clampf(dive_timer * 2.0, 0.0, 1.0)
	var lines := ["HEADSET CONNECTED", "CALIBRATING SENSES...",
		"LOADING FLOOR 1 — STARTER TOWN", "WELCOME TO BLADEBOUND"]
	var idx := mini(int(dive_timer / 0.85), lines.size() - 1)
	dive_label.text = lines[idx]
	cam_distance = lerpf(26.0, 9.5, clampf(dive_timer / 3.4, 0.0, 1.0))
	cam_pitch = lerpf(0.85, 0.32, clampf(dive_timer / 3.4, 0.0, 1.0))
	cam_yaw += delta * 0.7
	if dive_timer > 3.4:
		game_state = "playing"
		dive_overlay.color.a = 0.0
		dive_label.visible = false
		creator_layer.visible = false
		hud_layer.visible = true
		_set_bars_visible(true)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		cam_yaw = 0.0
		cam_pitch = 0.32
		player.rotation.y = PI
		if nameplate_label and is_instance_valid(nameplate_label):
			nameplate_label.queue_free()
		nameplate_label = Label3D.new()
		nameplate_label.text = "%s\nLv%d" % [player_name, level]
		nameplate_label.font_size = 40
		nameplate_label.pixel_size = 0.0038
		nameplate_label.visible = false  # self plate hidden (lane K)
		nameplate_label.modulate = Color(1.0, 0.95, 0.8)
		nameplate_label.outline_size = 8
		nameplate_label.outline_modulate = Color(0, 0, 0, 0.85)
		nameplate_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		nameplate_label.position = Vector3(0, SC.NAMEPLATE_Y, 0)
		player.add_child(nameplate_label)
		_update_objective()
		_show_message("Floor 1 — %s" % _objective_text)
		_burst(player.position + Vector3(0, 1.6, 0), Color(0.5, 0.85, 1.0))


func _panel(parent: Node, pos: Vector2, size: Vector2,
		bg := Color(0.06, 0.08, 0.12, 0.78)) -> Panel:
	return BBNodeFactoryRef.panel(parent, pos, size, bg)


var hotbar_slots: Array = []
var player_frame_ui: PanelContainer
var hotbar_tray_ui: PanelContainer
var minimap_frame_ui: Control
var quest_tracker_ui: PanelContainer
var boss_bar_ui: PanelContainer
var party_frames_ui: PanelContainer
var _quest_cache := ""
var _party_cache := ""
var _boss_name_cache := ""  # {panel, cd: ColorRect, count: Label, key}
var hud_frame: Panel
var objective_panel: Panel
var message_panel: Panel
var power_panel: Panel
var interact_panel: PanelContainer  # kit wood/bronze plaque
var compass_panel_ui: PanelContainer  # dark bronze compass plate


func _build_hud() -> void:
	# hud_layer is created in _ready (boot streaming); reuse it so
	# clock/survival/party children parented earlier stay put.
	if not hud_layer:
		hud_layer = CanvasLayer.new()
		add_child(hud_layer)
	var layer := hud_layer
	hurt_flash = ColorRect.new()
	hurt_flash.color = Color(0.9, 0.1, 0.08, 0.0)
	hurt_flash.visible = false  # alpha-0 full-rect still costs a draw
	hurt_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hurt_flash)
	# Compact HUD (~28% smaller than the old 344px frame): every rect
	# is placed by _layout_hud() from the live viewport size, so edge
	# panels stay pinned with 16px margins at any aspect.
	var ui := {}
	# --- Top-left player frame (legacy nodes kept, alpha 0) ---
	hud_frame = _panel(layer, Vector2(16, 14), Vector2(262, 104))
	var portrait := _label(layer, Vector2(28, 22), 26)
	portrait.text = "⚔"
	hud_label = _label(layer, Vector2(74, 20), 15)
	hud_label.size = Vector2(180, 22)
	hp_fill = _make_bar(layer, Vector2(74, 48), Color(0.35, 0.85, 0.4), 176.0, 13.0)
	mana_fill = _make_bar(layer, Vector2(74, 66), Color(0.3, 0.55, 1.0), 176.0, 10.0)
	stamina_fill = _make_bar(layer, Vector2(74, 80), Color(0.55, 0.9, 0.35), 176.0, 9.0)
	xp_fill = _make_bar(layer, Vector2(28, 98), Color(0.55, 0.8, 1.0), 222.0, 7.0)
	stamina_label = _label(layer, Vector2(28, 86), 12)
	stamina_label.size = Vector2(230, 18)
	# --- Top-centre compass on a dark bronze kit plate ---
	compass_panel_ui = UiKitRef.make_ancient_panel("wood", 0.94)
	compass_panel_ui.position = Vector2((1280.0 - COMPASS_SIZE.x) * 0.5, 12)
	compass_panel_ui.size = COMPASS_SIZE
	compass_panel_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Kit frame margins (36/32) would clamp this thin plate to 64px
	# tall; shrink them like the hotbar tray does.
	var compass_style := compass_panel_ui.get_theme_stylebox("panel") as StyleBox
	compass_style.content_margin_left = 18.0
	compass_style.content_margin_right = 18.0
	compass_style.content_margin_top = 2.0
	compass_style.content_margin_bottom = 2.0
	layer.add_child(compass_panel_ui)
	compass_label = _label(layer, Vector2(496, 15), 15)
	compass_label.size = Vector2(COMPASS_SIZE.x, 22)
	compass_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	compass_label.add_theme_font_override("font",
		UiKitRef.title_font(700, 2.0))
	compass_label.add_theme_color_override("font_color",
		UiKitRef.GOLD_BRIGHT)
	# --- Boss bar under compass, only in a boss fight ---
	boss_label = _label(layer, Vector2(420, 50), 16)
	boss_label.size = Vector2(440, 24)
	boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.6))
	boss_bar_label = boss_label
	boss_bar_fill = _make_bar(layer, Vector2(440, 78), Color(0.85, 0.2, 0.2), 400.0, 13.0)
	boss_bar_bg = boss_bar_fill.get_meta("bg")
	# --- Objective tracker panel (under minimap, top-right) ---
	objective_panel = _panel(layer, Vector2(1068, 198), Vector2(196, 88))
	var quest_title := _label(layer, Vector2(1082, 204), 13)
	quest_title.text = "QUEST"
	objective_label = _label(layer, Vector2(1082, 222), 13)
	objective_label.size = Vector2(172, 40)
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# --- Bottom-centre ability hotbar (legacy slots alpha 0) ---
	hotbar_slots.clear()
	var slot_specs := [["1", "⚔", "fire"], ["2", "❄", "frost"], ["3", "⚡", "lightning"],
		["F", "➤", "dash"], ["4", "✚", "hp"], ["5", "◆", "mp"]]
	for i in slot_specs.size():
		var sx := 484.0 + i * 50.0
		var slot := _panel(layer, Vector2(sx, 646), Vector2(44, 44),
			Color(0.08, 0.1, 0.16, 0.88))
		var icon := _label(layer, Vector2(sx, 650), 20)
		icon.size = Vector2(44, 28)
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon.text = slot_specs[i][1]
		var key_label := _label(layer, Vector2(sx + 3, 672), 12)
		key_label.text = slot_specs[i][0]
		var count := _label(layer, Vector2(sx + 22, 672), 12)
		count.size = Vector2(20, 16)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var cd := ColorRect.new()
		cd.position = Vector2(sx + 2, 648)
		cd.size = Vector2(40, 0)
		cd.color = Color(0.02, 0.02, 0.05, 0.72)
		cd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(cd)
		hotbar_slots.append({"panel": slot, "icon": icon, "cd": cd,
			"count": count, "kind": slot_specs[i][2], "key": key_label})
	power_label = _label(layer, Vector2(410, 617), 13)
	power_label.size = Vector2(460, 20)
	power_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	power_label.add_theme_color_override("font_color", Color(1, 0.97, 0.88, 0.98))
	# No font shadow: outline_size below already separates the text
	# (shadow+outline = two extra glyph passes per label).
	power_label.add_theme_constant_override("outline_size", 5)
	power_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.01, 0.9))
	power_label.text = "Hold RMB: aim sword skill · pull LMB: charge · release: launch"
	power_panel = _panel(layer, Vector2(400, 614), Vector2(480, 26),
		Color(0.10, 0.08, 0.05, 0.82))
	layer.move_child(power_panel, power_label.get_index())
	# --- Message + interact pills (own zones, never over chat/hotbar) ---
	message_panel = _panel(layer, Vector2(430, 581), Vector2(420, 32),
		Color(0.16, 0.11, 0.06, 0.85))
	message_label = _label(layer, Vector2(440, 587), 15)
	message_label.size = Vector2(400, 24)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_panel.visible = false  # shown by _show_message
	message_label.visible = false
	# Interact prompt: kit wood/bronze plaque, label centred inside it
	# (container insets it; _layout_hud only places the plaque).
	interact_panel = UiKitRef.make_ancient_panel("wood", 0.94)
	interact_panel.position = Vector2(500, 543)
	interact_panel.size = Vector2(280, 40)
	interact_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plaque_style := interact_panel.get_theme_stylebox("panel") as StyleBox
	plaque_style.content_margin_left = 18.0
	plaque_style.content_margin_right = 18.0
	plaque_style.content_margin_top = 4.0
	plaque_style.content_margin_bottom = 4.0
	layer.add_child(interact_panel)
	interact_label = UiKitRef.label("", 16, UiKitRef.GOLD_BRIGHT,
		{"align": HORIZONTAL_ALIGNMENT_CENTER, "shadow": true,
		"outline": 3})
	interact_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	interact_panel.add_child(interact_label)
	# Ring crosshair (custom-drawn ring/ticks/dot, gold on lock-on).
	crosshair_node = load("res://scripts/crosshair.gd").new()
	crosshair_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(crosshair_node)
	level_banner = _label(layer, Vector2(360, 104), 36)
	level_banner.size = Vector2(560, 100)
	level_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_banner(level_banner)
	level_banner.visible = false
	# Lane W2 pouch/set chip, bottom-right (placed by _layout_hud).
	# Navy chip (design-rule navy/gold); _layout_hud sizes it to the
	# space right of the hotbar tray so it never clips/overlaps (#5).
	w2_hud_panel = _panel(layer, Vector2(760, 668), Vector2(504, 36),
		Color(0.04, 0.07, 0.14, 0.88))
	w2_hud_label = _label(layer, Vector2(772, 676), 13)
	w2_hud_label.size = Vector2(480, 22)
	w2_hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	w2_hud_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	w2_hud_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	w2_hud_label.clip_text = true
	w2_hud_label.text_overrun_behavior = \
		TextServer.OVERRUN_TRIM_ELLIPSIS
	w2_hud_label.text = BBWeaponsArmourRef.summary_line(w2_state)
	lock_marker = MeshInstance3D.new()
	var marker_mesh := SphereMesh.new()
	marker_mesh.radius = 0.22
	marker_mesh.height = 0.44
	marker_mesh.radial_segments = 4
	marker_mesh.rings = 2
	marker_mesh.material = _emissive(Color(1.0, 0.82, 0.3), 2.0)
	lock_marker.mesh = marker_mesh
	lock_marker.scale = Vector3(1.0, 1.6, 1.0)
	lock_marker.visible = false
	add_child(lock_marker)
	# --- Ancient UI kit overlays, compact (legacy nodes alpha 0) ---
	player_frame_ui = UiKitRef.make_player_frame(player_name, level, "⚔", 0.73)
	player_frame_ui.size = PLAYER_FRAME_SIZE
	layer.add_child(player_frame_ui)
	quest_tracker_ui = UiKitRef.make_quest_tracker([], QUEST_W)
	layer.add_child(quest_tracker_ui)
	boss_bar_ui = UiKitRef.make_boss_bar("BOSS", 1, 440.0)
	boss_bar_ui.visible = false
	layer.add_child(boss_bar_ui)
	hotbar_tray_ui = UiKitRef.make_hotbar([["1", "⚔", -1], ["2", "❄", -1],
		["3", "⚡", -1], ["F", "➤", -1], ["4", "✚", hp_potions],
		["5", "◆", mp_potions]], HOTBAR_PX)
	var tray_slots: Array = hotbar_tray_ui.get_meta("slots")
	var skill_tips := ["1 · Ember Blade (sword skill)",
		"2 · Glacial Arc (sword skill)", "3 · Storm Edge (sword skill)",
		"F · Dash Slash (sword skill)", "4 · HP potion", "5 · MP potion"]
	for i in mini(tray_slots.size(), skill_tips.size()):
		tray_slots[i].tooltip_text = skill_tips[i]
	layer.add_child(hotbar_tray_ui)
	layer.set_meta("ui", ui)
	# Legacy nodes are kept for state/meta only; the kit UI renders.
	# visible=false, not just alpha 0 (~78 controls; alpha-0 canvas
	# items are not guaranteed to skip drawing/batching).
	for legacy in [hud_frame, hud_label, stamina_label, objective_panel,
			objective_label, boss_label, portrait, quest_title]:
		if legacy:
			legacy.modulate.a = 0.0
			legacy.visible = false
	# Legacy bars must not poke out from under the compact kit frame.
	for fill in [hp_fill, mana_fill, stamina_fill, xp_fill, boss_bar_fill]:
		if fill:
			fill.modulate.a = 0.0
			fill.visible = false
			for part in ["bg", "border", "ghost", "tick1", "tick2",
					"tick3", "tick4"]:
				if fill.has_meta(part):
					var part_node := fill.get_meta(part) as CanvasItem
					part_node.modulate.a = 0.0
					part_node.visible = false
	for slot in hotbar_slots:
		for part in [slot.panel, slot.icon, slot.count, slot.cd, slot.key]:
			part.modulate.a = 0.0
			part.visible = false
	_layout_hud()
	_update_hud()


## Floor/level + arrival banners: Cinzel serif, gold, hard shadow and
## dark outline so they read over bright terrain.
func _style_banner(banner: Label) -> void:
	BBHudRef.style_banner(banner)


## Pin every HUD zone to the live viewport edges (16px margins) at the
## compact sizes; called on build and on viewport resize.
func _layout_hud() -> void:
	if not hud_layer:
		return
	var v := get_viewport().get_visible_rect().size
	# Lane U2 zones: cursor chip under the player frame, haven/duel
	# banners top-centre below the boss bar, panels centred.
	if _party_hud:
		_party_hud.position = Vector2(16, 16.0 + PLAYER_FRAME_SIZE.y + 68.0)
	if _party_panel:
		_party_panel.position = (v - _party_panel.size) * 0.5
	if _cursor_chip:
		var chip_y := 16.0 + PLAYER_FRAME_SIZE.y + 66.0  # below survival meters
		if _party_hud and _party_hud.visible:
			chip_y += _party_hud.size.y + 6.0
		_cursor_chip.position = Vector2(20, chip_y)
		_cursor_chip.size = Vector2(430, 22)
	if _haven_banner:
		_haven_banner.position = Vector2((v.x - 760.0) * 0.5, 150)
		_haven_banner.size = Vector2(760, 76)
	if _duel_banner:
		_duel_banner.position = Vector2((v.x - 760.0) * 0.5, 238)
		_duel_banner.size = Vector2(760, 104)
	if _duel_panel:
		_duel_panel.position = (v - _duel_panel.size) * 0.5
	if _law_panel:
		_law_panel.position = (v - _law_panel.size) * 0.5
	var m := 16.0
	# Top-left: player frame, party directly below it.
	if player_frame_ui:
		player_frame_ui.position = Vector2(m, m)
		player_frame_ui.size = PLAYER_FRAME_SIZE
	if party_frames_ui:
		# Below the Lane U1 survival cluster (player frame + 42px meters).
		party_frames_ui.position = Vector2(m,
			m + PLAYER_FRAME_SIZE.y + 68.0)
		party_frames_ui.size.x = PARTY_W
	# Bottom-left: kit chat (input/label/tabs live inside the panel).
	if chat_panel:
		chat_panel.position = Vector2(m, v.y - m - CHAT_H)
		chat_panel.size = Vector2(CHAT_W, CHAT_H)
	if fps_widget:  # debug pill sits above chat, never over it
		fps_widget.position = Vector2(m, v.y - 56.0) if game_state in ["creator", "dive_intro"] else Vector2(m, v.y - m - CHAT_H - 196.0)
	# Top-right: minimap, hint under it, quest tracker under the hint.
	var map_d := 150.0
	var map_x := v.x - m - map_d
	if minimap_canvas:
		minimap_canvas.position = Vector2(map_x, m)
		minimap_canvas.size = Vector2(map_d, map_d)
	if minimap_frame_ui:
		minimap_frame_ui.position = Vector2(map_x, m)
		minimap_frame_ui.size = Vector2(map_d, map_d)
	if hud_layer.has_meta("ui"):
		var ui: Dictionary = hud_layer.get_meta("ui")
		if ui.has("minimap_click"):
			(ui.minimap_click as Control).position = Vector2(map_x, m)
			(ui.minimap_click as Control).size = Vector2(map_d, map_d)
		if ui.has("minimap_hint_panel"):
			(ui.minimap_hint_panel as Control).position = Vector2(
				map_x + (map_d - 118.0) * 0.5, m + map_d + 4.0)
			(ui.minimap_hint_panel as Control).size = Vector2(118, 22)
	if minimap_hint:
		minimap_hint.position = Vector2(map_x, m + map_d + 6.0)
		minimap_hint.size = Vector2(map_d, 18)
	if quest_tracker_ui:
		quest_tracker_ui.position = Vector2(v.x - m - QUEST_W,
			m + map_d + 32.0)
		quest_tracker_ui.size = Vector2(QUEST_W, 196.0)
	# Top-centre: compass plate + label, boss bar under it.
	if compass_panel_ui:
		compass_panel_ui.position = Vector2(
			(v.x - COMPASS_SIZE.x) * 0.5, 12)
		compass_panel_ui.size = COMPASS_SIZE
	if compass_label:
		compass_label.position = Vector2(
			(v.x - COMPASS_SIZE.x) * 0.5, 16)
		compass_label.size = Vector2(COMPASS_SIZE.x, 22)
	if boss_bar_ui:
		boss_bar_ui.size = Vector2(440.0, clampf(
			boss_bar_ui.get_combined_minimum_size().y, 64.0, 104.0))
		boss_bar_ui.position = Vector2(
			(v.x - boss_bar_ui.size.x) * 0.5, 48)
	# Bottom-centre: hotbar tray (54px slots). Centred, but shifted
	# right rather than ever overlapping the chat panel on narrow
	# viewports; at 1280 wide the centred tray clears chat by ~90px.
	var tray_h := 82.0
	if hotbar_tray_ui:
		var tray_min := hotbar_tray_ui.get_combined_minimum_size()
		tray_h = tray_min.y
		var tray_x := (v.x - tray_min.x) * 0.5
		var chat_right := m + CHAT_W + 8.0
		if tray_x < chat_right and chat_right + tray_min.x <= v.x - m:
			tray_x = chat_right
		hotbar_tray_ui.position = Vector2(tray_x, v.y - m - tray_h)
		hotbar_tray_ui.size = tray_min
	# Pouch/armoury ticker: right of the tray, capped to free space
	# (issue #5 -- fixed 504px at v.x-520 overlapped the tray and
	# its text ran past the panel at 720p).
	var tray_rect := Rect2((v.x - 403.0) * 0.5, v.y - m - tray_h,
		403.0, tray_h)
	if hotbar_tray_ui:
		tray_rect = Rect2(hotbar_tray_ui.position, hotbar_tray_ui.size)
	var ticker := BBHudRef.ticker_rect(v, tray_rect)
	if w2_hud_panel:
		w2_hud_panel.position = ticker.position
		w2_hud_panel.size = ticker.size
	if w2_hud_label:
		w2_hud_label.position = ticker.position + Vector2(12, 4)
		w2_hud_label.size = ticker.size - Vector2(24, 8)
	# Stack above the tray: power hint, message pill, interact plaque.
	var stack_y := v.y - m - tray_h
	if power_panel:
		power_panel.position = Vector2((v.x - 480.0) * 0.5, stack_y - 30.0)
		power_panel.size = Vector2(480, 26)
	if power_label:
		power_label.position = Vector2((v.x - 460.0) * 0.5, stack_y - 27.0)
		power_label.size = Vector2(460, 20)
	if message_panel:
		message_panel.position = Vector2((v.x - 420.0) * 0.5,
			stack_y - 70.0)
		message_panel.size = Vector2(420, 32)
	if message_label:
		message_label.position = Vector2((v.x - 400.0) * 0.5,
			stack_y - 64.0)
		message_label.size = Vector2(400, 24)
	if interact_panel:
		# Label is a child of the plaque; only the plaque is placed.
		interact_panel.position = Vector2((v.x - 280.0) * 0.5,
			stack_y - 118.0)
		interact_panel.size = Vector2(280, 40)
	# Banners: centred, width clamped to the viewport.
	if level_banner:
		var banner_w := minf(560.0, v.x - m * 2.0)
		level_banner.position = Vector2((v.x - banner_w) * 0.5, 104)
		level_banner.size = Vector2(banner_w, 100)
	if arrival_banner:
		var arrival_w := minf(800.0, v.x - m * 2.0)
		arrival_banner.position = Vector2((v.x - arrival_w) * 0.5, 120)
		arrival_banner.size = Vector2(arrival_w, 110)
	_sync_hud_bakes()


## Perf: bake static HUD ornament clusters to textures (quest
## filigree alone was ~172 canvas draws; see UiKit.bake_static).
## Dynamic parts (bars, labels, buttons, needles) stay live.
var _hud_bake_running := false
var _hud_bake_queued := false
var _baked_hud_clusters: Array = []


func _sync_hud_bakes() -> void:
	var need_rebake := false
	for ctrl in _baked_hud_clusters:
		if is_instance_valid(ctrl):
			UiKitRef.sync_baked(ctrl)
			if ctrl.has_meta("baked_size") \
					and (ctrl.get_meta("baked_size") as Vector2) \
						.distance_to(ctrl.size) > 1.5:
				need_rebake = true
	if need_rebake and not _hud_bake_running:
		call_deferred("_bake_hud_statics")


func _bake_hud_statics() -> void:
	if _hud_bake_running:
		_hud_bake_queued = true  # HUD/minimap built mid-bake: rebake
		return
	if not hud_layer:
		return
	if OS.get_cmdline_user_args().has("--no-hud-bake"):
		return  # perf A/B: measure/screenshot the unbaked HUD
	_hud_bake_running = true
	# Let containers settle sizes before capturing.
	await get_tree().process_frame
	await get_tree().process_frame
	_baked_hud_clusters.clear()
	if quest_tracker_ui:
		var rows := quest_tracker_ui.find_child("Rows", true, false)
		await UiKitRef.bake_static(quest_tracker_ui, [rows])
		_baked_hud_clusters.append(quest_tracker_ui)
	if compass_panel_ui:
		await UiKitRef.bake_static(compass_panel_ui, [],
			Callable(), "sibling", true)
		_baked_hud_clusters.append(compass_panel_ui)
	if interact_panel:
		await UiKitRef.bake_static(interact_panel, [interact_label],
			Callable(), "sibling", true)
		_baked_hud_clusters.append(interact_panel)
	if hotbar_tray_ui:
		var slots: Array = hotbar_tray_ui.get_meta("slots")
		var dyn: Array = []
		for slot in slots:
			dyn.append(slot)
			dyn.append(slot.get("_cd_label"))
		var prep := func(dup: Control) -> void:
			for dslot in dup.get_meta("slots"):
				dslot.set("baked_static", false)
				dslot.set("count", -1)
				dslot.set("selected", false)
				dslot.set("cooldown_frac", 0.0)
				for state in ["normal", "hover", "pressed", "focus",
						"disabled"]:
					dslot.add_theme_stylebox_override(state,
						StyleBoxEmpty.new())
		await UiKitRef.bake_static(hotbar_tray_ui, dyn, prep,
			"sibling", true)
		for slot in slots:
			slot.set("baked_static", true)
			slot.queue_redraw()
		_baked_hud_clusters.append(hotbar_tray_ui)
	if player_frame_ui:
		# NEVER bake PlayerFrame: duplicate() re-runs its _init with
		# default name 'Hero', baking a second overlapping frame.
		for bar in [player_frame_ui.get("hp_bar"),
				player_frame_ui.get("mp_bar"),
				player_frame_ui.get("stamina_bar"),
				player_frame_ui.get("xp_bar")]:
			if bar:
				await UiKitRef.bake_static(bar, [bar],
					func(dup: Control) -> void:
						dup.set("bake_capture", true)
						dup.set("frac", 0.0)
						dup.set("ghost_frac", 0.0)
						dup.set("bar_text", ""),
					"child_behind")
				_baked_hud_clusters.append(bar)
	if minimap_frame_ui:
		await UiKitRef.bake_static(minimap_frame_ui, [minimap_frame_ui],
			func(dup: Control) -> void: dup.set("bake_capture", true))
		_baked_hud_clusters.append(minimap_frame_ui)
	if clock_hud:
		var dial = clock_hud.get("_dial")
		if dial:
			await UiKitRef.bake_static(dial, [dial],
				func(dup: Control) -> void:
					dup.set("bake_capture", true),
				"child_behind")
			dial.set_meta("bake_refresh",
				func() -> void: call_deferred("_bake_hud_statics"))
			_baked_hud_clusters.append(dial)
		# Perf round 4: clock plate stylebox -> baked texture;
		# dial + time/date/detail labels stay live.
		await UiKitRef.bake_static(clock_hud,
			[dial, clock_hud.get("_time_label"),
			clock_hud.get("_date_label"),
			clock_hud.get("_detail_label")],
			Callable(), "sibling", true)
		_baked_hud_clusters.append(clock_hud)
	if survival:
		var root = survival.get("_hud_root")
		if root:
			var dyn3: Array = [survival.get("_food_fill"),
				survival.get("_rest_fill"), survival.get("_dur_label"),
				survival.get("_chip_row")]
			await UiKitRef.bake_static(root, dyn3)
			_baked_hud_clusters.append(root)
	# Perf round 4: remaining static live clusters. Ancient panel
	# styleboxes + static outlined labels each cost several canvas
	# draws; bake to one texture each and hide the original's own
	# drawing via self_modulate (children/labels on top stay live:
	# w2/message labels are siblings, not children). Dynamic text
	# (compass, clock, cursor chip, chat, quest rows) stays live.
	var hint_panel: Control = null
	if hud_layer.has_meta("ui"):
		var hud_ui: Dictionary = hud_layer.get_meta("ui")
		hint_panel = hud_ui.get("minimap_hint_panel")
	for ctrl in [power_panel, power_label, w2_hud_panel,
			message_panel, hint_panel, minimap_hint]:
		if ctrl and is_instance_valid(ctrl):
			await UiKitRef.bake_static(ctrl, [ctrl])
			if ctrl.has_meta("baked_rect"):
				ctrl.self_modulate.a = 0.0
				_baked_hud_clusters.append(ctrl)
	_sync_hud_bakes()
	_hud_bake_running = false
	if _hud_bake_queued:
		_hud_bake_queued = false
		call_deferred("_bake_hud_statics")


func _update_hotbar() -> void:
	if hotbar_tray_ui:
		var slots: Array = hotbar_tray_ui.get_meta("slots")
		var kinds := ["fire", "frost", "lightning", "dash"]
		for i in 4:
			var rem: float = cooldowns.get(kinds[i], 0.0)
			var mx: float = [1.2 * _mod("fire_cooldown_mult"), 5.0 * _mod("frost_cooldown_mult"), 6.0 * _mod("lightning_cooldown_mult"), 3.0 * _mod("dash_cooldown_mult")][i]
			slots[i].set_cooldown(clampf(rem / mx, 0.0, 1.0), rem)
			slots[i].set_selected(selected_power == kinds[i])
		slots[4].set_count(hp_potions)
		slots[5].set_count(mp_potions)
	var max_cd := {"fire": 1.2 * _mod("fire_cooldown_mult"), "frost": 5.0 * _mod("frost_cooldown_mult"), "lightning": 6.0 * _mod("lightning_cooldown_mult"), "dash": 3.0 * _mod("dash_cooldown_mult")}
	for slot in hotbar_slots:
		if slot.kind in ["hp", "mp"]:
			slot.count.text = "x%d" % (hp_potions if slot.kind == "hp" else mp_potions)
			slot.cd.size.y = 0.0
		else:
			var remaining: float = cooldowns.get(slot.kind, 0.0)
			var frac := clampf(remaining / max_cd[slot.kind], 0.0, 1.0)
			slot.cd.size.y = 52.0 * frac
			slot.count.text = "" if remaining <= 0.0 else "%.0f" % ceilf(remaining)
			slot.icon.modulate = Color(1, 1, 1) if remaining <= 0.0 \
				else Color(0.55, 0.55, 0.6)


func _make_bar(layer: CanvasLayer, pos: Vector2, color: Color,
		width := 264.0, height := 16.0) -> ColorRect:
	return BBNodeFactoryRef.make_bar(layer, pos, color, width, height)


func _set_bar(fill: ColorRect, frac: float) -> void:
	BBNodeFactoryRef.set_bar(fill, frac)


func _update_bar_ghost(fill: ColorRect, frac: float, delta: float) -> void:
	BBNodeFactoryRef.update_bar_ghost(fill, frac, delta)


func _set_bars_visible(v: bool) -> void:
	# Legacy frame/bars/slots stay hidden (kit UI renders); only the
	# live HUD pieces toggle here.
	for node in [power_label, power_panel, compass_label,
			interact_label, message_panel, message_label,
			interact_panel]:
		if node:
			node.visible = v
	if crosshair_node:
		crosshair_node.visible = v
	for ui in [player_frame_ui, hotbar_tray_ui, quest_tracker_ui,
			minimap_frame_ui, chat_panel, compass_panel_ui]:
		if ui:
			ui.visible = v
	if party_frames_ui:
		party_frames_ui.visible = v and not party and remote_players.size() > 0
	if _party_hud:
		_party_hud.visible = v and party and not party.companions.is_empty()
	if _raid_strip:
		_raid_strip.visible = party and party.raid_active
	if minimap_canvas:
		minimap_canvas.visible = v
	if minimap_hint:
		minimap_hint.visible = v
	if survival:
		survival.set_hud_visible(v)


func _update_bars(delta := 0.016) -> void:
	if not stamina_fill:
		return
	var hp_frac := clampf(player_hp / player_max_hp, 0.0, 1.0)
	_set_bar(hp_fill, hp_frac)
	_update_bar_ghost(hp_fill, hp_frac, delta)
	hp_fill.color = Color(0.9, 0.25, 0.2).lerp(Color(0.35, 0.85, 0.4), hp_frac)
	# Animated XP fill: display value chases real XP with a glow pulse.
	var xp_target := float(xp) / float(maxi(1, xp_next))
	var xp_before := xp_display
	xp_display = move_toward(xp_display, xp_target, delta * 0.55)
	if xp_display > xp_before:
		xp_fill.color = Color(0.75, 0.95, 1.0)
	else:
		xp_fill.color = Color(0.55, 0.8, 1.0)
	_set_bar(xp_fill, xp_display)
	_update_bar_ghost(xp_fill, xp_display, delta)
	_set_bar(stamina_fill, stamina / stamina_max)
	_update_bar_ghost(stamina_fill, stamina / stamina_max, delta)
	stamina_fill.color = Color(0.95, 0.25, 0.2) if exhausted else Color(0.35, 0.85, 0.4)
	if exhausted and int(elapsed * 6.0) % 2 == 0:
		stamina_fill.color = Color(1.0, 0.6, 0.3)
	_set_bar(mana_fill, mana / mana_max)
	_update_bar_ghost(mana_fill, mana / mana_max, delta)
	stamina_label.text = "HP %d/%d    MP %d/%d    XP %d/%d%s" % [
		int(player_hp), int(player_max_hp), int(mana), int(mana_max), xp, xp_next,
		"    EXHAUSTED" if exhausted else ""]
	var boss: Dictionary = {}
	var boss_dist := 1e9
	for enemy in enemies:
		if enemy.boss:
			var d: float = enemy.node.position.distance_to(player.position)
			if d < boss_dist:
				boss_dist = d
				boss = enemy
	var show_boss: bool = not boss.is_empty() and boss_dist < 42.0 and \
		(boss.hp < boss.max_hp or boss_dist < 30.0)
	# Legacy boss bar/label stay hidden; boss_bar_ui (kit) renders.
	if show_boss:
		var boss_frac: float = clampf(boss.hp / boss.max_hp, 0.0, 1.0)
		_set_bar(boss_bar_fill, boss_frac)
		_update_bar_ghost(boss_bar_fill, boss_frac, delta)
		boss_bar_label.text = ("%s — %s" % [boss.villain.name, boss.villain.title]) \
			if boss.has("villain") else "SKELETON WARRIOR — FLOOR %d BOSS" % floor_num
	if player_frame_ui:
		player_frame_ui.set_identity(player_name.to_upper(), level)  # XP lives on xp strip, not name line
		player_frame_ui.set_values({"hp": hp_frac,
			"ghost_hp": hp_fill.get_meta("ghost_frac"),
			"mp": mana / mana_max, "stamina": stamina / stamina_max,
			"xp": xp_display,
			"hp_text": "%d/%d" % [int(player_hp), int(player_max_hp)],
			"mp_text": "%d/%d" % [int(mana), int(mana_max)],
			"stamina_text": "!" if exhausted else ""})
	if boss_bar_ui:
		boss_bar_ui.visible = show_boss
		if show_boss:
			var bname: String = ("%s — %s" % [boss.villain.name, boss.villain.title]) if boss.has("villain") else "SKELETON WARRIOR — FLOOR %d BOSS" % floor_num
			if bname != _boss_name_cache:
				_boss_name_cache = bname
				var nl := boss_bar_ui.find_child("BossName", true, false) as Label
				if nl:
					nl.text = bname
			UiKitRef.set_boss_bar(boss_bar_ui, clampf(boss.hp / boss.max_hp, 0.0, 1.0))
	_update_hotbar()
	_update_compass()


func _update_compass() -> void:
	if not compass_label or not player:
		return
	var heading := BBHudRef.compass_heading(cam_yaw)
	var strip := BBHudRef.compass_strip(heading)
	if waypoint_pos != Vector3.INF:
		var to_mark := waypoint_pos - player.position
		to_mark.y = 0
		strip += "  ◆ %s %dm" % [BBHudRef.compass_arrow(heading, to_mark), int(to_mark.length())]
	if compass_label.text != strip:
		compass_label.text = strip
	var to_obj := _objective_pos - player.position
	to_obj.y = 0
	var arrow: String = BBHudRef.compass_arrow(heading, to_obj)
	var objective_text := "Floor %d · %s  %s %dm" % [floor_num, _objective_text,
		arrow, int(to_obj.length())]
	if objective_label.text != objective_text:
		objective_label.text = objective_text
	if quest_tracker_ui:
		var qsig := "%d|%s|%s|%d" % [floor_num, _objective_title, _objective_text, int(to_obj.length())]
		if qsig != _quest_cache:
			_quest_cache = qsig
			UiKitRef.update_quest_tracker(quest_tracker_ui,
				[{"title": _objective_title, "objective": _objective_text,
				"distance_m": to_obj.length(), "main": true}])


func _cd_text(key: String) -> String:
	return BBHudRef.cd_text(cooldowns, key)


func _label(parent: Node, pos: Vector2, size: int) -> Label:
	return BBNodeFactoryRef.label(parent, pos, size)


func _update_nameplates() -> void:
	# Distance-capped nameplates: shrink when close (no giant cropped text),
	# fade far away, hidden entirely in creator/menus.
	var show_flag := game_state == "playing"
	for adv in adventurers:
		var label: Label3D = adv.get("label")
		if not label or not is_instance_valid(label):
			continue
		var dist: float = adv.node.position.distance_to(camera.global_position) \
			if camera else 99.0
		label.visible = show_flag and dist > 7.0 and dist < 55.0
		if label.visible:
			label.pixel_size = 0.0052 * clampf(dist / 16.0, 0.30, 1.0)
			label.modulate.a = clampf(1.6 - dist / 40.0, 0.25, 1.0)
	for enemy in enemies:
		var plate: Label3D = enemy.get("nameplate")
		if not plate or not is_instance_valid(plate):
			continue
		var dist2: float = enemy.node.position.distance_to(camera.global_position) \
			if camera else 99.0
		plate.visible = show_flag and dist2 < 60.0
		if plate.visible:
			plate.pixel_size = 0.008 * clampf(dist2 / 18.0, 0.22, 1.0)
			plate.modulate.a = clampf(1.6 - dist2 / 45.0, 0.25, 1.0)
	_update_npc_nameplates(villagers, show_flag)
	_update_npc_nameplates(guards, show_flag)
	for peer_id in remote_players:
		var rlabel: Label3D = remote_players[peer_id].label
		if rlabel and is_instance_valid(rlabel):
			var dist3: float = remote_players[peer_id].node.position \
				.distance_to(camera.global_position) if camera else 99.0
			rlabel.visible = show_flag and dist3 < 55.0
			if rlabel.visible:
				rlabel.pixel_size = 0.0075 * clampf(dist3 / 16.0, 0.22, 1.0)


func _update_npc_nameplates(npcs: Array, show_flag: bool) -> void:
	for npc in npcs:
		var nlabel = npc.get("label")
		if not nlabel or not is_instance_valid(nlabel):
			continue
		var ndist: float = npc.node.position.distance_to(camera.global_position) if camera else 99.0
		nlabel.visible = show_flag and ndist > 5.0 and ndist < 45.0 and float(npc.get("respawn", 0.0)) <= 0.0
		if nlabel.visible:
			nlabel.pixel_size = 0.005 * clampf(ndist / 16.0, 0.30, 1.0)
			nlabel.modulate.a = clampf(1.6 - ndist / 40.0, 0.25, 1.0)


func _power_display_name() -> String:
	return BBHudRef.power_display_name(selected_power)


func _update_crosshair() -> void:
	if not crosshair_node:
		return
	var panels_open: bool = (inventory_layer and inventory_layer.visible) \
		or (skills_layer and skills_layer.visible) \
		or (shop_screen and shop_screen.is_open) \
		or (crafting_screen and crafting_screen.is_open()) \
		or ((skill_tree_screen and skill_tree_screen.visible) or (skill_slots_screen and skill_slots_screen.visible)) \
		or (housing_screen and housing_screen.visible) \
		or (guild_screen and guild_screen.visible) \
		or (friends_screen and friends_screen.visible)
	crosshair_node.visible = game_state == "playing" and not map_open \
		and not lore_open and not panels_open and not dead
	crosshair_node.locked = not locked_target.is_empty()
	crosshair_node.fpp = aiming
	crosshair_node.charging = charging
	crosshair_node.power = charge_power
	crosshair_node.selected_name = _power_display_name()
	crosshair_node.expand = crosshair_pulse
	# Redraw only on a visible-state change; compare fields directly
	# instead of formatting a key string twice per frame.
	var sig := _crosshair_sig
	var power_s := snappedf(crosshair_node.power, 0.05)
	var expand_s := snappedf(crosshair_node.expand, 0.05)
	if sig.size() != 6 or sig[0] != crosshair_node.visible \
			or sig[1] != crosshair_node.locked or sig[2] != crosshair_node.fpp \
			or sig[3] != power_s or sig[4] != crosshair_node.selected_name \
			or sig[5] != expand_s:
		_crosshair_sig = [crosshair_node.visible, crosshair_node.locked,
			crosshair_node.fpp, power_s, crosshair_node.selected_name, expand_s]
		crosshair_node.queue_redraw()


func _update_hud() -> void:
	_update_party()
	if hud_label:
		hud_label.text = "%s  Lv%d · Floor %d · ◉ %d" % [
			player_name, level, floor_num, gold]


func _show_message(text: String) -> void:
	if not message_label:
		return
	message_label.text = text
	_message_timer = 4.5
	message_label.visible = game_state == "playing"
	if message_panel:
		message_panel.visible = game_state == "playing"


func _process(delta: float) -> void:
	elapsed += delta
	_stream_deferred_world(delta)  # boot streaming, budgeted
	if hitstop_timer > 0.0 and not (anime_hit and anime_hit.is_active()):
		# AnimeHit owns Engine.time_scale during its sequence; the plain
		# hit-stop restore must not thaw the freeze mid-frame.
		hitstop_timer -= delta / maxf(Engine.time_scale, 0.01)
		if hitstop_timer <= 0.0:
			Engine.time_scale = 1.0
			_hitstop_scale = 1.0
	shake = maxf(0.0, shake - delta * 2.6)
	cam_dip = maxf(0.0, cam_dip - delta * 2.2)
	hurt_flash_alpha = maxf(0.0, hurt_flash_alpha - delta * 1.6)
	if hurt_flash:
		var low_hp := 0.0
		if game_state == "playing" and player_hp / player_max_hp < 0.25 and not dead:
			low_hp = 0.16 + sin(elapsed * 6.0) * 0.09
		var flash_a := maxf(hurt_flash_alpha, low_hp)
		hurt_flash.color.a = a11y.capped_flash_alpha(flash_a) if a11y else flash_a
		hurt_flash.visible = hurt_flash.color.a > 0.001
	for di in range(damage_numbers.size() - 1, -1, -1):
		var entry: Dictionary = damage_numbers[di]
		entry.ttl -= delta
		entry["age"] = float(entry.get("age", 0.0)) + delta
		var dn_crit: bool = entry.get("crit", false)
		entry.node.position.y += delta * (2.3 if dn_crit else 1.7)
		entry.node.scale = Vector3.ONE * SpellJuiceRef.damage_number_scale(
			float(entry.age), dn_crit)
		entry.node.modulate.a = clampf(entry.ttl
			/ float(entry.get("max_ttl", 0.9)), 0.0, 1.0)
		if entry.ttl <= 0.0:
			damage_numbers.remove_at(di)
			entry.node.queue_free()
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if level_banner:
			level_banner.modulate.a = clampf(_banner_timer / 0.8, 0.0, 1.0)
			if _banner_timer <= 0.0:
				level_banner.visible = false
	_update_combat_feel(delta)
	_update_day_night(delta)
	if calendar:
		calendar.advance_game_seconds(delta)
		calendar.set_time_of_day(time_of_day)
		_clock_timer -= delta
		if clock_hud and _clock_timer <= 0.0:
			_clock_timer = 0.25
			clock_hud.set_calendar(calendar,
				weather.current if weather else "clear", floor_num)
	_check_fall_death()
	_update_swarm(delta)
	_update_survival(delta)
	if Input.is_key_pressed(KEY_R) and dead:
		_respawn_player()
		return
	if game_state == "creator" or game_state == "dive_intro":
		# Front three-quarter sway only (±26°): a full orbit parked the
		# camera behind the plaza fence/houses, hiding the model behind
		# a brown box centre-frame (QA 960x540). Model faces +Z, staged
		# on the open plaza (see _stage_creator_preview), so the sway
		# arc south of it is always clear and lit.
		_creator_sway_t += delta
		cam_yaw = 0.45 * sin(_creator_sway_t * 0.45 + 1.15)
		# Concept plate parallax: knight/castle sway a few px behind
		# the fixed live panels; Dive In banner glow breathes.
		if game_state == "creator" and creator_layer \
				and creator_layer.has_meta("ui"):
			var cui: Dictionary = creator_layer.get_meta("ui")
			if cui.has("plate") and cui.has("plate_base"):
				(cui.plate as Control).position = cui.plate_base \
					+ Vector2(sin(_creator_sway_t * 0.45) * 5.0,
						cos(_creator_sway_t * 0.32) * 3.0)
			if cui.has("dive_glow"):
				(cui.dive_glow as ColorRect).color.a = \
					0.03 + 0.025 * sin(_creator_sway_t * 2.2)
		cam_distance = 3.2
		cam_pitch = 0.14
	elif game_state == "dive":
		_update_dive(delta)
	elif not dead and _sleep_timer < 0.0 and not map_open and not lore_open \
			and not (traversal and traversal.travel_panel_open()) \
			and not (shop_screen and shop_screen.is_open) \
			and not (crafting_screen and crafting_screen.is_open()) \
			and not ((skill_tree_screen and skill_tree_screen.visible) or (skill_slots_screen and skill_slots_screen.visible)) \
			and not (_duel_panel and _duel_panel.visible) \
			and not (_law_panel and _law_panel.visible) \
			and not (_party_panel and _party_panel.visible) \
			and not _chat_active:
		_update_player(delta)
		_update_lava_hazard(delta)
		_update_wind_hazard(delta)
		_update_flood_hazard(delta)
		_update_enemies(delta)
		_update_villages(delta)
		_update_animals(delta)
		_update_adventurers(delta)
		_update_party_system(delta)  # Lane V2
		_update_pvp(delta)
		_minimap_timer -= delta
		if _minimap_timer <= 0.0:
			_minimap_timer = 0.1
			_update_minimap()
		_update_gates(delta)
		_update_enemy_projectiles(delta)
		_update_player_projectiles(delta)
		_w2_update(delta)  # Lane W2 throwables/bleed/regen
		_update_horse(delta)
		_update_aim()
		_update_houses(delta)
		if dungeon and dungeon.active:
			for ev in dungeon.update(delta, player.position):
				if str(ev.get("type", "")) == "trap_hit":
					var from_pos: Vector3 = ev.get("from", player.position)
					_hurt_player(float(ev.get("damage", 8.0)),
						(player.position - from_pos).normalized())
				elif str(ev.get("type", "")) == "message":
					_show_message(str(ev.get("text", "")))
				elif str(ev.get("type", "")) == "chest_slam":
					# Juicy chest step 3: lid slam freezes the world
					# briefly and kicks the camera (chest anim itself
					# runs on unscaled time inside dungeon.gd).
					_hitstop(float(ev.get("hitstop", 0.09)), 0.05)
					shake = maxf(shake, float(ev.get("shake", 0.55)))
					_play_sfx("door_open_1", 0.45)
		else:
			_update_chunks(delta)
		_update_loot(delta)
		_update_xp_orbs(delta)
		_interact_timer -= delta
		if _interact_timer <= 0.0:
			_interact_timer = 0.1
			_interact_prompt = _nearest_interact().get("prompt", "")
		if interact_label and interact_label.text != _interact_prompt:
			interact_label.text = _interact_prompt
	if not map_open:
		_update_projectiles(delta)
		_update_effects(delta)
	if charging:
		_juice().update_charge(_launch_origin(), charge_power, selected_power)
	if not map_open:
		_update_spell_zones(delta)
		_update_mp(delta)
		_update_dragons(delta)
	if map_open:
		_update_full_map()
	if waypoint_pos != Vector3.INF and player and game_state == "playing" and Vector2(player.position.x - waypoint_pos.x, player.position.z - waypoint_pos.z).length() < 2.5:
		_clear_waypoint()
		_show_message("Mark reached.")
	if waypoint_marker:
		waypoint_marker.rotation.y += delta * 1.6
		waypoint_marker.position.y = waypoint_pos.y + 2.2 + sin(elapsed * 2.4) * 0.35
	snare_timer = maxf(0.0, snare_timer - delta)
	if _message_timer > 0.0:
		_message_timer -= delta
		var a := clampf(_message_timer / 0.8, 0.0, 1.0)
		if message_label:
			message_label.modulate.a = a
		if message_panel:
			message_panel.modulate.a = a
			if _message_timer <= 0.0:
				message_panel.visible = false
				message_label.visible = false
	if interact_panel and interact_label:
		interact_panel.visible = interact_label.text != "" and game_state == "playing"
	# Chat idle fade: cheap 4 Hz check, no allocations. Full opacity
	# while typing and for CHAT_IDLE_FADE s after the last message,
	# then ease down to CHAT_IDLE_ALPHA.
	if chat_panel and chat_panel.visible and not _chat_active:
		_chat_fade_acc += delta
		if _chat_fade_acc >= 0.25:
			_chat_idle += _chat_fade_acc
			_chat_fade_acc = 0.0
			var target := 1.0
			if _chat_idle > CHAT_IDLE_FADE:
				if not _chat_dimmed:
					_chat_dimmed = true
					if _chat_kit_active_api:
						Callable(UiKitRef, "set_chat_active").call(
							chat_panel, false)
				target = lerpf(1.0, CHAT_IDLE_ALPHA,
					clampf((_chat_idle - CHAT_IDLE_FADE) / 1.5, 0.0, 1.0))
			if absf(chat_panel.modulate.a - target) > 0.01:
				chat_panel.modulate.a = target
	for cloud in clouds:
		cloud.position.x += delta * 0.7
		if cloud.position.x > player.position.x + 150.0:
			cloud.position.x = player.position.x - 150.0
			cloud.position.z = player.position.z + randf_range(-130, 130)
	crosshair_pulse = maxf(0.0, crosshair_pulse - delta * 26.0)
	_hud_slow_timer -= delta
	if _hud_slow_timer <= 0.0:
		_hud_slow_timer = 0.1
		_update_nameplates()
		_update_blob_shadows()
	_update_trajectory()
	_update_crosshair()
	_update_traversal_frame(delta)
	_update_camera(delta)


## Apply current AutoQuality level everywhere. Called on auto
## level change AND on manual preset change (set_preset disables
## sampling, so sample() never fires for manual Low/Medium/High —
## without this, a manual preset applied nothing at all).
func _apply_quality_settings() -> void:
	if not auto_quality:
		return
	var q: Dictionary = auto_quality.settings()
	auto_quality.apply_to_viewport(get_viewport())
	_quality_shadow_allowed = bool(q.get("shadow_enabled", true))
	if sun_light:
		sun_light.shadow_enabled = _quality_shadow_allowed \
			and sin((time_of_day - 0.25) * TAU) > 0.14
		# Cap at the shared shadow budget: stretching the 2-split
		# map past it doubles texel size and brings back the dusk
		# moire striping (perf round 3; was min(view, 64) here while
		# the batcher set 52, so presets silently re-stretched it).
		sun_light.directional_shadow_max_distance = minf(
			float(q.get("view_distance", 140.0)), WV.SHADOW_MAX_DIST)
	CombatFXRef.quality_scale = float(q.get("particle_scale", 1.0))
	if environment_ref:
		environment_ref.glow_enabled = bool(q.get("glow", true))
	_grass_density = float(q.get("grass_density", 1.0))
	if grass_chunks and grass_chunks.has_method("set_density_scale"):
		grass_chunks.set_density_scale(_grass_density)
	if not _perf_manual:
		render_chunks = clampi(int(q.get("chunk_radius",
			render_chunks)), 2, 5)
		sim_distance = float(q.get("sim_distance", sim_distance))
		WV.set_leaves_fast(bool(q.get("leaves_fast", false)))
		particle_density = float(q.get("particle_scale", 1.0))


func _update_swarm(delta: float) -> void:
	if auto_quality and auto_quality.sample(delta):
		_apply_quality_settings()
	if dodge_timer > 0.0:
		dodge_timer = maxf(0.0, dodge_timer - delta)
		if player and game_state == "playing":
			_move_player_swept(dodge_dir * 9.0 * delta)
	# E2 water per frame (rings/splash/life/underwater); rain/season/tod
	# ride along so puddles, ice and sky tint stay in sync.
	if water_fx and player:
		water_fx.update(delta, player.position, move_velocity, _env_rain01,
			_env_season, time_of_day)
	_weather_timer -= delta
	if weather and _weather_timer <= 0.0 and game_state == "playing":
		_weather_timer = 0.5
		var biome: Dictionary = _biome_at(player.position)
		# Seasonal/floor re-roll (round 4): at the existing expiry point,
		# calendar weights decide instead of weather.gd's own table.
		if calendar and float(weather.get("_timer")) <= 0.5:
			weather.day = calendar.day_of_year()
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			var next_state: String = calendar.roll_weather(rng, floor_num)
			if next_state == weather.current:
				weather.set("_timer", randf_range(120.0, 240.0))
			else:
				weather.force(next_state)
				_chat_system("Weather: %s · %s" % [
					BBWorldCalendarRef.weather_label(next_state),
					calendar.full_text()])
		var wp: Dictionary = weather.update(0.5, biome.name, floor_num, time_of_day)
		_env_rain01 = float(wp.get("rain01", wp.get("rain_amount", 0.0)))
		_update_env_context(0.5, false, wp, biome.name)
		if environment_ref:
			environment_ref.fog_density = lerpf(environment_ref.fog_density,
				0.0024 + float(wp.get("fog_density_add", 0.0))  # Reel3 aerial base
				+ _env_fog_add, 0.4)
		if rain_particles:
			weather.configure_rain(rain_particles, wp, player.position,
				particle_density,
				not inside_house.is_empty()
				or (dungeon != null and dungeon.active))
		if audio:
			var day_f := clampf(sin((time_of_day - 0.25) * TAU) * 2.2 + 0.25, 0.0, 1.0)
			# Habitat + audio cues (E1 APIs) shape the ambience mix:
			# forest floor raises birds/wind, water cues set river gain.
			var habitat := str(env_terrain_snapshot.get("habitat", "meadow"))
			var forest01: float = {"forest_floor": 0.95, "bog": 0.7,
				"flower_meadow": 0.55, "meadow": 0.5, "shore": 0.35,
				"dry_scrub": 0.25, "dry_dune": 0.1, "scree": 0.15,
				"alpine_rock": 0.1, "snowfield": 0.05,
				"open_water": 0.2}.get(habitat, 0.5)
			var water_dist := 60.0
			for cue in env_terrain_snapshot.get("audio_cues", []):
				if str(cue.get("cue", "")) in ["river_flow", "shore_lap",
						"waterfall", "spring_trickle"]:
					water_dist = minf(water_dist,
						(1.0 - float(cue.get("gain", 0.0))) * 45.0)
			# Lane V3: ambient zone from place/habitat, adaptive music
			# zone + combat state (director resolves boss>combat>zone;
			# dungeon/boss are no longer overridden by this tick).
			var in_dungeon: bool = dungeon != null and dungeon.active
			var near_palace := player.position.distance_to(
				Vector3(-430, 0, 352)) < 90.0
			var zone := "meadow"
			if in_dungeon:
				zone = "dungeon"
			elif not inside_house.is_empty():
				zone = "inn"
			elif near_palace:
				zone = "palace"
			elif habitat in ["forest_floor", "bog"]:
				zone = "forest" if habitat == "forest_floor" else "bog"
			elif habitat in ["shore", "open_water"]:
				zone = "shore"
			elif habitat in ["alpine_rock", "snowfield", "scree"]:
				zone = "mountain"
			elif player.position.length() <= 110.0:
				zone = "town"
			audio.set_ambient_zone(zone)
			audio.set_ambience(day_f, forest01, water_dist,
				float(wp.get("rain01", 0.0)),
				not inside_house.is_empty() or in_dungeon)
			audio.check_bell(time_of_day, Vector3(0, 8, 16))
			var ctx := "town"
			if in_dungeon:
				ctx = "dungeon"
			elif near_palace:
				ctx = "palace"
			elif player.position.length() > 110.0:
				ctx = "explore"
				if day_f < 0.25:
					ctx = "night"
			if ctx != _music_context:
				_music_context = ctx
				audio.set_music_zone(ctx)
			var aggro_n := 0
			var nearest := INF
			var boss_aggro := false
			for e in enemies:
				if not is_instance_valid(e.node) or float(e.hp) <= 0.0:
					continue
				var d: float = e.node.position.distance_to(player.position)
				var aggro_r := 27.0 if e.boss else 18.0
				if d < aggro_r or (float(e.hp) < float(e.max_hp) and d < 42.0):
					aggro_n += 1
					nearest = minf(nearest, d)
					boss_aggro = boss_aggro or bool(e.boss)
			audio.set_combat_state(aggro_n, nearest, boss_aggro,
				player_hp / maxf(player_max_hp, 1.0))
	if quests and game_state == "playing":
		_quest_events(quests.check_visit(player.position))
		if calendar and calendar.day_of_year() != _bounty_day:
			_bounty_day = calendar.day_of_year()
			quests.refresh_bounty_board(_bounty_day)
			_chat_system("A new day — the bounty board has fresh posters.")
			_economy_daily_tick()
			if housing:
				for rent_event in housing.tick_day():
					_chat_system(str(rent_event))
	if achievements and game_state == "playing":
		stats.level = level
		stats.floor = floor_num
		stats.floors_reached = maxi(int(stats.get("floors_reached", 1)), floor_num)
		stats.playtime_sec = _playtime_base + elapsed
		var discovered_n := 0
		for v in villages:
			if bool(v.get("discovered", false)):
				discovered_n += 1
		stats.villages_visited = maxi(
			int(stats.get("villages_visited", 0)), discovered_n)
		var coll_stats: Dictionary = achievements.collectible_stats()
		stats.lore_stones = maxi(int(stats.get("lore_stones", 0)),
			int(coll_stats.get("lore_stones", 0)))
		stats.vistas = maxi(int(stats.get("vistas", 0)),
			int(coll_stats.get("vistas", 0)))
		for toast in achievements.check(stats):
			var toast_text := str(toast.get("toast", "Achievement unlocked!")) if toast is Dictionary else str(toast)
			_show_message(toast_text)
			_chat_system(toast_text)
			gold += int(toast.get("reward_gold", 0)) if toast is Dictionary else 0
		for found in achievements.check_proximity(player.position):
			var found_text := "Discovered: %s" % str(found.get("name", "a hidden place")) if found is Dictionary else str(found)
			_show_message(found_text)
			_chat_system(found_text)
			if found is Dictionary:
				_add_xp(int(found.get("xp", 0)))


func _nearby_colliders(pos: Vector3, radius: float = 16.0) -> Array:
	# B3 spatial hash: authored colliders indexed in a 20 m grid,
	# rebuilt only when the authored set grows (village stream-in).
	# Result buffer is reused (callers consume it immediately).
	var result := _nearby_buf
	result.clear()
	if dungeon and dungeon.active:
		result.append_array(dungeon.colliders_for_current())
	if _collider_hash_count != colliders.size():
		_collider_hash_count = colliders.size()
		_collider_hash.build(colliders)
	_collider_hash.query_radius(pos, radius, result)
	var centre := _chunk_of(pos)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var coord := centre + Vector2i(dx, dz)
			if chunks.has(coord):
				for collider in chunks[coord].colliders:
					if collider.pos.distance_squared_to(pos) < radius * radius:
						result.append(collider)
	return result


## Priority fix (walk-through-trees): single-step integration tunnels
## through thin colliders at low FPS (sprint 9.5 m/s at 10 fps = 0.95 m
## per frame, past a tree centre, so push-out flips to the far side).
## Substep player displacement to <=0.22 m and resolve each substep.
func _move_player_swept(step: Vector3) -> void:
	var flat := Vector3(step.x, 0, step.z)
	var steps := clampi(int(ceil(flat.length() / 0.22)), 1, 24)
	var sub := step / float(steps)
	for i in steps:
		player.position += sub
		_resolve_collisions(player, SC.BODY_RADIUS)


## Highest walkable top (rock/boulder) under pos within step-up/fall
## reach, else -INF. Fixes sinking inside rocks: ground = terrain
## only meant feet went to terrain through the rock mesh.
func _support_top(pos: Vector3) -> float:
	var best := -1e9
	for collider in _nearby_colliders(pos, 4.0):
		if not collider.has("top"):
			continue
		var off: Vector3 = pos - collider.pos
		off.y = 0
		if off.length() < float(collider.radius) * 0.92:
			best = maxf(best, float(collider.top))
	return best


func _resolve_collisions(node: Node3D, body_radius: float) -> void:
	var nearby := _nearby_colliders(node.position)
	for pass_index in 4:
		if not _resolve_collisions_once(node, body_radius, nearby):
			break


func _resolve_collisions_once(node: Node3D, body_radius: float,
		nearby: Array) -> bool:
	# Push out of the deepest-penetrating collider only (avoids oscillation
	# between overlapping segment colliders like fences/walls/house walls).
	var worst: Dictionary = {}
	var worst_pen := 0.0
	for collider in nearby:
		if collider.has("door_house") and collider.door_house.door_open > 0.55:
			continue
		if collider.has("climb_id") and node == player and (
				(not climbing.is_empty()
					and str(climbing.id) == str(collider.climb_id))
				or player.position.y > collider.pos.y + 1.6):
			continue  # Lane T3: attached to / above this climb face
		if collider.has("top") and node.position.y >= float(collider.top) - 0.55:
			continue  # standing/stepping on top, not inside it
		var cand_offset: Vector3 = node.position - collider.pos
		cand_offset.y = 0
		var cand_min_dist: float = collider.radius + body_radius
		var pen := cand_min_dist - cand_offset.length()
		if pen > worst_pen:
			worst_pen = pen
			worst = collider
	if worst.is_empty():
		return false
	var offset: Vector3 = node.position - worst.pos
	offset.y = 0
	var min_dist: float = worst.radius + body_radius
	var dir := offset.normalized() if offset.length() > 0.001 else Vector3.RIGHT
	var pushed: Vector3 = worst.pos + dir * min_dist
	node.position.x = pushed.x
	node.position.z = pushed.z
	# Slide: cancel velocity into the collider so sprinting along a wall
	# glides instead of jittering/sticking.
	if node == player and move_velocity.dot(dir) < 0.0:
		move_velocity -= dir * move_velocity.dot(dir)
	return true


func _update_player(delta: float) -> void:
	if creative:
		stamina = stamina_max
		mana = mana_max
		exhausted = false
	var input_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): input_dir.y -= 1
	if Input.is_key_pressed(KEY_S): input_dir.y += 1
	if Input.is_key_pressed(KEY_A): input_dir.x -= 1
	if Input.is_key_pressed(KEY_D): input_dir.x += 1
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		input_dir += BBControllerRef.stick_vector(int(pads[0]), "left")
		var rs: Vector2 = BBControllerRef.stick_vector(int(pads[0]), "right")
		cam_yaw -= rs.x * 2.4 * delta
		cam_pitch = clampf(cam_pitch + rs.y * 1.8 * delta, -1.05, 1.2)
	if survival and survival.is_paralyzed():
		input_dir = Vector2.ZERO  # Lane U1: paralysis locks the body
	# Lane T3: water depth drives swim tiers/breath/dive (Ctrl/C dives
	# instead of blocking while swimming).
	swim_depth_now = Terrain.swim_depth(player.position) \
		if not mounted and inside_house.is_empty() \
		and not (dungeon and dungeon.active) else -1.0
	var swimming := swim_depth_now >= TraversalRef.SWIM_WADE_DEPTH
	var _was_blocking := blocking
	blocking = (Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_C)) \
		and grounded and not swimming and attack_timer <= 0.0 and stamina > 1.0 \
		and not (survival and survival.is_paralyzed())
	if blocking and not _was_blocking:
		block_press_time = elapsed
	if blocking and input_dir.length() < 0.1:
		_play_anim(player_anim, "Blocking", 1.0)
	# Sprint state machine: HOLD Shift to sprint; TAP Shift (<0.25 s) toggles
	# sprint on/off. (Old code toggled on press AND sprinted while held, so
	# the second press kept sprinting until release — the reported glitch.)
	var shift_down := Input.is_key_pressed(KEY_SHIFT) or (not pads.is_empty() and Input.is_joy_button_pressed(int(pads[0]), JOY_BUTTON_LEFT_STICK))
	if shift_down and not _shift_was_down:
		_shift_press_time = elapsed
	elif not shift_down and _shift_was_down:
		if elapsed - _shift_press_time < 0.25:
			sprint_toggled = not sprint_toggled
	_shift_was_down = shift_down
	# Arrow keys also steer the camera (discoverable sky-look alternative).
	if Input.is_key_pressed(KEY_LEFT): cam_yaw += 1.7 * delta
	if Input.is_key_pressed(KEY_RIGHT): cam_yaw -= 1.7 * delta
	if Input.is_key_pressed(KEY_UP): cam_pitch = clampf(cam_pitch - 1.4 * delta, -1.05, 1.2)
	if Input.is_key_pressed(KEY_DOWN): cam_pitch = clampf(cam_pitch + 1.4 * delta, -1.05, 1.2)
	if Input.is_key_pressed(KEY_Q): cam_yaw += 1.6 * delta
	# Lane T3 branch modes own movement until they end.
	grapple_cooldown = maxf(0.0, grapple_cooldown - delta)
	if not active_vehicle.is_empty():
		_update_vehicle(delta, input_dir)
		return
	if not climbing.is_empty():
		_update_climbing(delta, input_dir)
		return
	if not grappling.is_empty():
		_update_grapple(delta)
		return
	var rmb := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if not rmb and not fpp_forced:
		fpp_cancelled = false
		if charging:
			_cancel_charge()
	aiming = (rmb or fpp_forced) and not fpp_cancelled and game_state == "playing" \
		and not map_open and not lore_open
	fpp_blend = move_toward(fpp_blend, 1.0 if aiming else 0.0, delta * 4.5)
	var forward := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var move := (right * input_dir.x - forward * input_dir.y)
	var target_velocity := Vector3.ZERO
	var wants_sprint := (sprint_toggled or shift_down) and not aiming and not gliding
	var sprinting := wants_sprint and move.length() > 0.01 and (
		(mounted and horse_energy > 0.0)
		or (not mounted and not exhausted and stamina > 0.0))
	if sprinting and not mounted:
		_train_skill("sprint", {"mult": delta})  # V1: sprinting by distance
		stamina = maxf(0.0, stamina - 22.0 * (survival.stamina_drain_mult() if survival else 1.0) * delta)
		stamina_regen_delay = 0.8
		if stamina <= 0.0:
			exhausted = true
			sprint_toggled = false
			_show_message("Exhausted! Stamina must recover past 30 to sprint again.")
	elif not sprinting:
		stamina_regen_delay = maxf(0.0, stamina_regen_delay - delta)
		if stamina_regen_delay <= 0.0 and not gliding:
			stamina = minf(stamina_max, stamina + 16.0 * _mod("stamina_regen_mult") * float(slot_mods.get("stamina_regen_mult", 1.0)) * float(w2_mods.get("stamina_regen_mult", 1.0)) * (survival.stamina_regen_mult() if survival else 1.0) * delta)
		if exhausted and stamina > 30.0:
			exhausted = false
	mana = minf(mana_max, mana + 9.0 * _mod("mana_regen_mult") * float(slot_mods.get("mana_regen_mult", 1.0)) * float(w2_mods.get("mana_regen_mult", 1.0)) * (survival.mana_regen_mult() if survival else 1.0) * delta)
	for key in cooldowns:
		cooldowns[key] = maxf(0.0, cooldowns[key] - delta)
	cast_timer = maxf(0.0, cast_timer - delta)
	# Attacking/casting/aiming slows movement smoothly instead of full-speed
	# sliding with an attack animation on top.
	var action_slow := 1.0
	if attack_timer > 0.05 or cast_timer > 0.05:
		action_slow = 0.42
	if aiming:
		# FPP: slow strafe while aiming, movement locked while charging
		# (stable catapult stance; documented in README/skills).
		action_slow = minf(action_slow, 0.0 if charging else 0.35)
	# Lane T3: walk into a handhold cliff holding W to grab on.
	if traversal and not mounted and not gliding and swimming == false \
			and inside_house.is_empty() and not (dungeon and dungeon.active) \
			and input_dir.y < 0 and stamina > 6.0 and move.length() > 0.01:
		var face: Dictionary = traversal.attachable_face(player.position)
		if not face.is_empty() and move.normalized().dot(face.normal) < -0.25:
			_start_climb(face)
			return
	if move.length() > 0.01:
		move = move.normalized()
		var speed := (SC.SPRINT_SPEED if sprinting else SC.RUN_SPEED) * action_slow * speed_mult \
			* BBMenuEquipmentRef.speed_factor_for(inventory, level) \
			* (0.3 if snare_timer > 0.0 else 1.0) \
			* (0.45 if blocking and _shield_key() != "tower_shield"
				else (0.3 if blocking else 1.0)) \
			* ((1.85 if horse_energy > 0.0 else 1.3) if mounted else 1.0) \
			* TraversalRef.swim_speed_factor(swim_depth_now, sprinting) \
			* float(survival.speed_mult() if survival and not mounted else 1.0)
		var in_dungeon: bool = dungeon != null and dungeon.active
		speed *= Terrain.slope_speed_factor(player.position.x, player.position.z, Vector2(move.x, move.z)) if not mounted and not in_dungeon else 1.0
		if surface_fx and inside_house.is_empty() and not in_dungeon:
			speed *= surface_fx.speed_factor_at(player.position)
		if inside_house.is_empty() and not in_dungeon:
			# E1 footing (bog/scree/sand/snow/strata) from 2 Hz snapshot.
			speed *= _env_footing_factor
		target_velocity = move * speed * (2.3 if creative_fly else 1.0)
		var turn_rate := 11.0 if sprinting else 9.0
		if mounted:
			# Galloping horses turn wide; walk/trot stay handy.
			turn_rate = lerpf(6.5, 2.0, clampf(speed / 17.0, 0.0, 1.0))
		var face_dir := forward if aiming else move
		player.rotation.y = lerp_angle(player.rotation.y,
			atan2(face_dir.x, face_dir.z), 1.0 - exp(-turn_rate * delta))
	elif aiming:
		# Face the crosshair direction while aiming, even standing still.
		player.rotation.y = lerp_angle(player.rotation.y,
			atan2(forward.x, forward.z), 1.0 - exp(-12.0 * delta))
	# Acceleration: fast response, gentler stop, no rubber-banding. Air
	# control is reduced so sprint-jumps keep their momentum.
	var accel := 8.5 if target_velocity.length() > 0.01 else 10.0
	if not grounded:
		accel = 2.2
	move_velocity = move_velocity.lerp(target_velocity, 1.0 - exp(-accel * delta))
	if dash_timer > 0.0:
		dash_timer -= delta
		move_velocity = dash_dir * 27.0 * _mod("dash_distance_mult")
		_vfx_particles(player.position + Vector3(0, 1.0, 0), Color(0.55, 0.85, 1.0),
			"res://assets/vfx/light_01.png",
			6, 1.2, 0.35, 60.0, -dash_dir, Vector3.ZERO, 0.5)
		for enemy in enemies.duplicate():
			if enemy in dash_hit:
				continue
			var d: Vector3 = enemy.node.position - player.position
			d.y = 0
			if d.length() < 2.4 * _mod("dash_aoe_mult"):
				dash_hit.append(enemy)
				BBEconomyDepthRef.wear_gear(economy_state, "weapon", 0.30)
				_juice().burst(enemy.node.position + Vector3(0, 1.0, 0), "dash", 0.7)
				_juice().impact_sound("dash")
				_juice().lingering(enemy.node.position, "dash", 2.2)
				_damage_enemy(enemy, (42.0 + level * 6.0) * _mod("dash_damage_mult") * (survival.damage_mult() if survival else 1.0), d.normalized() * 1.4,
					Color(0.6, 0.9, 1.0))
	if grounded and move_velocity.length() > 0.1 and not mounted and inside_house.is_empty():
		var ahead := player.position + move_velocity.normalized() * 1.4
		var ahead_y := Terrain.ground_height(ahead.x, ahead.z, player.position.y)
		if ahead_y - player.position.y > 1.05:
			var nrm := Vector3(move_velocity.x, 0, move_velocity.z).normalized()
			move_velocity = move_velocity.slide(nrm)
	if surface_fx and grounded and not mounted and inside_house.is_empty():
		move_velocity += surface_fx.slope_slide(
			Terrain.normal_at(player.position.x, player.position.z)) * delta
	if grounded and not mounted and inside_house.is_empty() \
			and _env_scree_slide > 0.03:
		# Loose scree creeps downhill underfoot (E1 scree slide API).
		var sn := Terrain.normal_at(player.position.x, player.position.z)
		var down := Vector3.DOWN - sn * sn.dot(Vector3.DOWN)
		if down.length_squared() > 0.0001:
			move_velocity += down.normalized() * _env_scree_slide \
				* 3.2 * delta
	_move_player_swept(move_velocity * delta)
	stats.distance_m = float(stats.get("distance_m", 0.0)) + move_velocity.length() * delta
	var speed_now := move_velocity.length()
	_smoothed_speed = lerpf(_smoothed_speed, speed_now, 1.0 - exp(-7.0 * delta))
	# Jump (Space) with gravity on terrain / house floor.
	var ground_y: float = dungeon.floor_y_at(player.position) if dungeon and dungeon.active else (SC.HOUSE_FLOOR_Y if not inside_house.is_empty() else Terrain.ground_height(player.position.x, player.position.z, player.position.y))
	if inside_house.is_empty() and not (dungeon and dungeon.active):
		var sup := _support_top(player.position)
		if sup > ground_y and (sup - player.position.y <= 0.55 or not grounded):
			ground_y = sup
	if swimming and Input.is_key_pressed(KEY_SPACE) and not mounted:
		if submerged:
			submerged = false  # surface for air
		elif stamina > 4.0:
			# Porpoise leap: clears banks/ledges out of the water.
			stamina -= 4.0
			grounded = false
			vertical_vel = 4.6
			_play_sfx("footstep", 0.8)
	elif grounded and (Input.is_key_pressed(KEY_SPACE) or (not pads.is_empty() and Input.is_joy_button_pressed(int(pads[0]), JOY_BUTTON_B))) and not mounted:
		grounded = false
		vertical_vel = SC.JUMP_VEL
		_play_sfx("footstep")
	# Lane T3 glider: hold Space while falling (or tap V) to deploy.
	if not grounded and not gliding and not mounted and not swimming \
			and Input.is_key_pressed(KEY_SPACE) and vertical_vel < 0.5 \
			and player.position.y - ground_y > TraversalRef.GLIDE_MIN_HEIGHT \
			and stamina > 5.0 and inside_house.is_empty() \
			and not (dungeon and dungeon.active):
		_deploy_glider()
	if creative_fly:
		grounded = false
		vertical_vel = 0.0
		var vy := 0.0
		if Input.is_key_pressed(KEY_SPACE): vy += 11.0
		if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_C): vy -= 11.0
		if Input.is_key_pressed(KEY_SHIFT): vy *= 1.8
		player.position.y = maxf(ground_y, player.position.y + vy * delta)
	elif gliding:
		_update_glider(delta, input_dir, ground_y)
	elif not grounded:
		vertical_vel -= 22.0 * delta
		player.position.y += vertical_vel * delta
		if player.position.y <= ground_y:
			player.position.y = ground_y
			if survival and not creative and vertical_vel < -11.0 and not swimming:
				var fall_res: Dictionary = survival.on_fall(-vertical_vel)
				for fall_msg in fall_res.get("messages", []):
					_show_message(str(fall_msg))
					_chat_system(str(fall_msg))
				BBEconomyDepthRef.wear_gear(economy_state, "armour", 0.6)
			vertical_vel = 0.0
			grounded = true
			_play_anim(player_anim, "Jump_Land")
			_play_sfx("footstep")
			cam_dip = 0.35
			_vfx_particles(player.position + Vector3(0, 0.25, 0),
				Color(0.85, 0.8, 0.7, 0.8), "res://assets/vfx/smoke_04.png",
				16, 3.2, 0.55, 70.0, Vector3.UP, Vector3(0, 0.5, 0), 0.7)
	elif not mounted and player.position.y != ground_y and not swimming:
		if player.position.y - ground_y > 0.85:
			grounded = false
			vertical_vel = 0.0
		else:
			player.position.y = ground_y
	# Lane T3 swimming depth: wading / swimming / deep tiers (speed in
	# the move calc), Ctrl/C dives, breath drains submerged, deep +
	# sprint swimming tax stamina. E2 current still pushes downstream.
	if not mounted and inside_house.is_empty() and not (dungeon and dungeon.active):
		var depth := swim_depth_now
		if depth >= TraversalRef.SWIM_WADE_DEPTH:
			grounded = true
			var water_y := Terrain.water_level_at(player.position.x, player.position.z)
			if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_C):
				submerged = true
			var bed_y := Terrain.height(player.position.x, player.position.z)
			if submerged:
				player.position.y = maxf(bed_y + 0.35, water_y - 1.55)
			else:
				player.position.y = water_y - 0.55 + sin(elapsed * 2.2) * 0.08
			stamina = maxf(0.0, stamina - TraversalRef.swim_drain(
				depth, sprinting, submerged) * delta)
			if stamina <= 0.0 and not exhausted:
				exhausted = true
				_show_message("Exhausted in the water — reach shore!")
			_splash_timer -= delta
			if _splash_timer <= 0.0 and move_velocity.length() > 1.2 \
					and not submerged:
				_splash_timer = 0.42
				_vfx_particles(Vector3(player.position.x, water_y + 0.1,
					player.position.z), Color(0.75, 0.9, 1.0, 0.8),
					"res://assets/vfx/smoke_04.png", 8, 1.6, 0.45, 55.0,
					Vector3.UP, Vector3(0, -2.5, 0), 0.5)
		else:
			submerged = false
		var breath_res: Dictionary = TraversalRef.breath_step(
			breath, submerged, delta)
		breath = float(breath_res.breath)
		if bool(breath_res.drowning):
			player_hp = maxf(1.0, player_hp - TraversalRef.DROWN_DPS * delta)
			hurt_flash_alpha = maxf(hurt_flash_alpha, 0.35)
			_drown_msg_timer -= delta
			if _drown_msg_timer <= 0.0:
				_drown_msg_timer = 1.6
				_show_message("Drowning! [Space] surface for air!")
			if player_hp <= 1.0:
				submerged = false
				breath = 30.0
				_show_message("You surface gasping, half-drowned.")
		if water_fx and depth > 0.25:
			move_velocity += water_fx.current_at(player.position) \
				* delta * 2.2 * clampf(depth, 0.0, 1.0)
	player.rotation.z = 0.0
	# Ninja-run hysteresis so the animation never pops at the threshold.
	if _ninja and _smoothed_speed < 6.8:
		_ninja = false
	elif not _ninja and _smoothed_speed > 7.8:
		_ninja = true
	# Lean + FOV every frame from smoothed speed (no branch freezing).
	if player_model:
		var lean_target := 0.55 if gliding else (0.4 if (_ninja and grounded) else 0.0)
		player_model.rotation.x = lerpf(player_model.rotation.x, lean_target,
			1.0 - exp(-6.0 * delta))
	var fov_target := 58.0 if aiming else (68.0 if gliding else (65.0 if _ninja else 55.0))
	if anime_hit and anime_hit.is_active():
		# Step 5 punch-in: snap, no smoothing — the snap is the effect.
		camera.fov = fov_target * anime_hit.fov_mult()
	else:
		camera.fov = lerpf(camera.fov, fov_target, 1.0 - exp(-5.0 * delta))
	# Animation state (attack/hit/cast animations take priority while playing).
	if attack_timer > 0.05 or hurt_cooldown > 0.32 or cast_timer > 0.05:
		pass
	elif gliding:
		_play_anim(player_anim, "Jump_Idle")
	elif swimming:
		_play_anim(player_anim, "Running_A", 0.65)
	elif not grounded:
		_play_anim(player_anim, "Jump_Idle")
	elif _smoothed_speed > 0.4:
		_play_anim(player_anim, "Running_B" if _ninja else "Running_A",
			clampf(_smoothed_speed / SC.RUN_SPEED, 0.55, 1.85))
		pass  # footsteps: surface_fx.update_movement below
	else:
		_play_anim(player_anim, "Idle")
	# Open world: no island-edge clamp. Collision vs houses/props/trees.
	_resolve_collisions(player, SC.BODY_RADIUS)
	# Body collision: cannot walk through skeletons / boss.
	for enemy in enemies:
		var offset: Vector3 = player.position - enemy.node.position
		offset.y = 0
		var min_dist := 1.6 if enemy.boss else 0.95
		if offset.length() < min_dist:
			var dir := offset.normalized() if offset.length() > 0.001 else Vector3.RIGHT
			player.position.x = enemy.node.position.x + dir.x * min_dist
			player.position.z = enemy.node.position.z + dir.z * min_dist
	if knockback_vel.length() > 0.05:
		_move_player_swept(knockback_vel * delta)  # was after resolve: knocked through walls
		knockback_vel = knockback_vel.lerp(Vector3.ZERO, 1.0 - exp(-8.0 * delta))
	if surface_fx and inside_house.is_empty():
		surface_fx.update_movement(player.position, _smoothed_speed,
			grounded or mounted,
			Vector3(sin(player.rotation.y), 0, cos(player.rotation.y)),
			vertical_vel, delta, mounted)
	attack_timer = maxf(0.0, attack_timer - delta)
	hurt_cooldown = maxf(0.0, hurt_cooldown - delta)
	if player_hp < player_max_hp and not dead:
		player_hp = minf(player_max_hp, player_hp + delta * (1.2 + float(slot_mods.get("hp_regen_per_sec", 0.0)))) if not survival or survival.hp_regen_allowed() else player_hp
	_update_bars(delta)
	# Cape: flare BACKWARD (positive rotation.x swings the hem behind the
	# body; the old negative sign rotated it forward through the torso).
	# Angle is smoothed and clamped so it can never intersect the body.
	if cape_node and cape_node.visible:
		var flare := clampf(_smoothed_speed / SC.SPRINT_SPEED, 0.0, 1.0) * 0.8
		if not grounded:
			flare += 0.4
		var target_angle := clampf(0.3 + flare
			+ sin(elapsed * 3.2) * 0.05
			+ sin(elapsed * 7.1) * 0.025 * (0.4 + flare), 0.24, 1.25)
		_cape_angle = lerpf(_cape_angle, target_angle, 1.0 - exp(-8.0 * delta))
		cape_node.rotation.x = _cape_angle
		cape_node.rotation.z = clampf(sin(elapsed * 2.3) * 0.05, -0.06, 0.06)


func _damage_number(pos: Vector3, amount: float, color: Color,
		crit := false) -> void:
	# Beat 8: crit numbers are much larger, gold, "!" + pop-overshoot.
	damage_numbers.append(SpellJuiceRef.make_damage_number(
		self, pos, amount, color, crit))


func _hitstop(duration: float, scale := 0.12) -> void:
	# Strongest freeze wins; a weaker later hit never thaws a kill-stop.
	if duration <= 0.0:
		return
	if hitstop_timer <= 0.0 or scale < _hitstop_scale:
		_hitstop_scale = scale
	hitstop_timer = maxf(hitstop_timer, duration)
	Engine.time_scale = _hitstop_scale


func _hitstop_kind(kind: String, damage := 0.0) -> void:
	var prof: Dictionary = CombatFXRef.hitstop_profile(kind, damage)
	_hitstop(float(prof.duration), float(prof.time_scale))


func _ensure_combat_hud() -> void:
	if dmg_indicator or not hud_layer:
		return
	dmg_indicator = CombatFXRef.DamageDirectionIndicator.new()
	hud_layer.add_child(dmg_indicator)
	combo_ui = CombatFXRef.ComboUI.new()
	combo_ui.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	combo_ui.position = Vector2(-214, 36)  # below quest panel
	hud_layer.add_child(combo_ui)


func _update_combat_feel(delta: float) -> void:
	_ensure_combat_hud()
	combo_tracker.tick(elapsed)
	if combo_ui:
		combo_ui.set_data(combo_tracker.ui_data(elapsed))
	if dodge_timer > 0.0 and player_model:
		_dodge_ghost_timer -= delta
		if _dodge_ghost_timer <= 0.0:
			_dodge_ghost_timer = CombatFXRef.DODGE_GHOST_INTERVAL
			CombatFXRef.spawn_afterimage(self, player_model,
				Color(0.6, 0.85, 1.0), 0.3)


func _damage_enemy(enemy: Dictionary, damage: float, knockback: Vector3,
		burst_color: Color, by_player := true, attacker_name := "") -> void:
	if enemy.get("dead", false):
		return  # B1: corpse hits never re-kill
	# Lane 6 idle-XP fix: only player-caused damage credits rewards.
	# NPC adventurers pass by_player=false; a kill is credited to the
	# player only on a player killing blow or if the player damaged the
	# enemy within the last 15 s (tag/assist window, anti kill-steal).
	if creative and by_player:
		damage = 999999.0  # instant kill
	if by_player:
		enemy["last_player_hit"] = elapsed
	if party:  # Lane V2 threat: leader/companion damage builds aggro
		if by_player:
			party.add_threat(_enemy_key(enemy), "player", damage, "leader")
		elif attacker_name != "":
			party.add_threat(_enemy_key(enemy), attacker_name, damage,
				BBPartyRef.role_of(attacker_name))
	if elapsed < float(enemy.get("w2_sunder_until", -1.0)):
		damage *= 1.25  # W2 sundered armour
	var crit := randf() < 0.12 + float(w2_mods.get("crit_chance", 0.0)) \
		+ float(enemy.get("w2_crit_bonus", 0.0))
	if crit:
		damage *= 1.6
		if by_player: stats.crits = int(stats.get("crits", 0)) + 1
	if by_player and elapsed <= _riposte_until:
		damage *= 1.65
		_riposte_until = -1.0
		_show_message("RIPOSTE!")
	enemy.hp -= damage
	enemy.bar_ghost_delay = 0.28  # health ghost drops visibly
	if by_player:
		var combo_res: Dictionary = combo_tracker.register_hit(elapsed, damage, crit, enemy.hp <= 0.0)
		stats.max_combo = maxi(int(stats.max_combo), int(combo_res.get("hits", 0)))
		battle_tracker.record_hit(elapsed, damage, crit,
			int(combo_res.get("hits", 0)), str(combo_res.get("rank", "D")))  # Lane U3
		if int(combo_res.get("hits", 0)) >= 5:
			_show_message("%d-hit combo — Rank %s" % [int(combo_res.hits), str(combo_res.rank)])
	CombatFXRef.hit_spark(self, enemy.node.position + Vector3(0, 1.2, 0),
		(enemy.node.position - player.position).normalized(),
		Color(1.0, 0.85, 0.3) if crit else Color(1.0, 0.95, 0.8), crit)
	if crit and by_player:
		CombatFXRef.crit_burst(self, enemy.node.position + Vector3(0, 1.4, 0),
			(enemy.node.position - player.position).normalized())
		if audio:
			audio.play_crit()
	if by_player and crosshair_node and crosshair_node.has_method("set"):
		crosshair_node.set("hit_flash", 1.0)
	_damage_number(enemy.node.position + Vector3(0, 2.6, 0), damage,
		Color(1.0, 0.9, 0.45) if by_player else Color(0.75, 0.75, 0.75), crit)
	_juice().hit_enemy(enemy.node, selected_power)  # beat 5 white flash+flinch
	if by_player:
		var feel: Dictionary = CombatFXRef.impact_feel(damage, crit, enemy.hp <= 0.0, enemy.boss)
		var kind := "kill" if enemy.hp <= 0.0 else \
			("crit" if crit else ("boss_hit" if enemy.boss else "hit"))
		# Anime crit/finisher sequence replaces the plain hit-stop when
		# it plays (it owns time_scale + FOV); gated hits keep hit-stop.
		var anime_kind := AnimeHitRef.should_trigger(crit,
			enemy.hp <= 0.0, by_player,
			float(anime_hit.state().since_last) if anime_hit else 999.0,
			bool(anime_hit and anime_hit.is_active()))
		var anime_played := false
		if anime_kind != "":
			if not anime_hit:
				anime_hit = AnimeHitRef.new()
				add_child(anime_hit)
			var uv := Vector2(0.5, 0.5)
			if camera and not camera.is_position_behind(
					enemy.node.position + Vector3(0, 1.4, 0)):
				var px := camera.unproject_position(
					enemy.node.position + Vector3(0, 1.4, 0))
				var vp := get_viewport().get_visible_rect().size
				if vp.x > 0.0 and vp.y > 0.0:
					uv = px / vp
			var reduced := bool(a11y and (a11y.settings.flash_reduction
				or a11y.settings.reduce_motion))
			anime_played = anime_hit.play(anime_kind, uv, reduced)
		if not anime_played:
			_hitstop_kind(kind, damage)
		shake_rig.add(float(feel.get("shake", 0.0)) * 0.55,
			enemy.node.position - player.position)
	if enemy.boss and enemy.hp > 0.0:
		var trans: Dictionary = EnemyAIRef.phase_transition(
			int(enemy.get("ai_phase", 1)), enemy.hp / enemy.max_hp)
		if bool(trans.changed):
			enemy["ai_phase"] = int(trans.phase)
			var pd2: Dictionary = trans.data
			var boss_name := str(enemy.villain.name) if enemy.has("villain") \
				else "Floor Boss"
			_show_message("%s — Phase %d: %s!" % [boss_name,
				int(trans.phase), str(pd2.name)])
			_burst(enemy.node.position + Vector3(0, 2.0, 0),
				Color(1.0, 0.45, 0.25))
			shake_rig.add(0.45)
			if not enemy.has("villain"):
				# Villains get stats from their enrage; plain bosses
				# scale by phase ratio so it never double-applies.
				var prev: Dictionary = EnemyAIRef.boss_phase(
					0.5 if int(trans.phase) == 3 else 1.0)
				enemy.speed *= float(pd2.speed_mult) / float(prev.speed_mult)
				enemy.damage *= float(pd2.damage_mult) / float(prev.damage_mult)
	if enemy.hp > 0.0:
		_play_anim(enemy.anim, "Hit_A", 1.4)
	enemy.node.position += knockback * (0.3 if enemy.boss else 1.0)
	_burst(enemy.node.position + Vector3(0, 1.0, 0), burst_color)
	if enemy.hp <= 0.0:
		var credited: bool = by_player or attacker_name != "" or \
			elapsed - float(enemy.get("last_player_hit", -999.0)) <= 15.0
		_kill_enemy(enemy, credited)
	_update_hud()


# ---- Lane W2: movesets, throwables, shield bash, armoury -------------------
## Rules/data in scripts/weapons_armour.gd; this is the world side.

func _w2_apply_status(enemy: Dictionary, effect: String,
		base_damage: float) -> void:
	if effect == "" or not enemies.has(enemy):
		return
	var def: Dictionary = BBWeaponsArmourRef.FINISHERS.get(effect, {})
	match effect:
		"bleed":
			enemy["w2_bleed_until"] = elapsed + float(def.seconds)
			enemy["w2_bleed_dps"] = maxf(2.0,
				base_damage * float(def.dps_frac))
			enemy["w2_bleed_tick"] = 0.5
		"stagger", "launch":
			enemy["stagger_timer"] = maxf(
				float(enemy.get("stagger_timer", 0.0)), float(def.seconds))
			enemy["windup_timer"] = 0.0
			if enemy.has("telegraph") and is_instance_valid(enemy.telegraph):
				enemy.telegraph.finish()
				enemy.erase("telegraph")
		"sunder":
			enemy["w2_sunder_until"] = elapsed + float(def.seconds)


func _shield_bash() -> void:
	var shield_stats: Dictionary = BBWeaponsArmourRef.shield_stats(_shield_key())
	if float(shield_stats.bash) <= 0.0:
		_show_message("No shield to bash with — equip one in the Armoury [F6].")
		return
	if _bash_cd > 0.0 or stamina < 10.0:
		return
	_bash_cd = 0.9
	stamina -= 10.0
	stamina_regen_delay = 0.8
	_face_aim()
	_play_anim(player_anim, "Blocking", 1.6)
	_actor_swipe(player_model, Color(1.0, 0.85, 0.45, 0.9), 0.9, 0.26, 0.2, "handslot.l")
	_play_sfx("hit_metal", 0.8)
	var facing := Vector3(sin(player.rotation.y), 0, cos(player.rotation.y))
	var hit_any := false
	for enemy in enemies.duplicate():
		var to_enemy: Vector3 = enemy.node.position - player.position
		to_enemy.y = 0
		if to_enemy.length() < 2.9 and facing.dot(to_enemy.normalized()) > 0.2:
			hit_any = true
			_damage_enemy(enemy,
				(float(shield_stats.bash) + level * 2.0)
					* float(w2_mods.get("damage_mult", 1.0)),
				to_enemy.normalized() * 2.2, Color(0.95, 0.85, 0.5))
			_w2_apply_status(enemy, "stagger", 0.0)
			_show_message("SHIELD BASH!")
	if hit_any:
		_train_skill("block")  # Shield Guard trains on bash too
		shake_rig.add(0.25, facing)
	_update_hud()


func _cycle_throwable() -> void:
	var id := BBWeaponsArmourRef.cycle_throwable(w2_state)
	var def := BBWeaponsArmourRef.throwable_def(id)
	var ammo := BBWeaponsArmourRef.ammo_of(w2_state, id)
	_show_message("Pouch: %s %s" % [str(def.name),
		"(returns to hand)" if ammo < 0 else "x%d" % ammo])
	_play_sfx("ui_click", 1.2)
	_w2_refresh_hud()


func _throw_weapon() -> void:
	if game_state != "playing" or dead or won or _menu_open():
		return
	if survival and survival.is_paralyzed():
		_show_message("Paralysed — you cannot throw!")
		return
	if not active_vehicle.is_empty() or not climbing.is_empty() \
			or not grappling.is_empty():
		return
	if _throw_cd > 0.0:
		return
	var id := str(w2_state.throwable)
	var def := BBWeaponsArmourRef.throwable_def(id)
	if id == "boomerang":
		for proj in throwables_in_flight:
			if str(proj.id) == "boomerang":
				_show_message("The boomerang is still out — catch it first!")
				return
	if stamina < float(def.stamina):
		_show_message("Not enough stamina to throw!")
		return
	var consumed: Dictionary = BBWeaponsArmourRef.consume_throw(w2_state)
	if not bool(consumed.ok):
		_show_message(str(consumed.msg))
		_play_sfx("ui_click", 0.7)
		return
	stamina -= float(def.stamina)
	stamina_regen_delay = 0.8
	_throw_cd = float(def.cooldown)
	_face_aim()
	_play_anim(player_anim, "Spellcast_Shoot", 1.7)
	_play_sfx("dash_slash", 1.5)
	var origin := player.position + Vector3(0, 1.55, 0)
	var target: Vector3 = aim_point + Vector3(0, 1.2, 0)
	var base_dir := (target - origin).normalized()
	if base_dir.length() < 0.1:
		base_dir = Vector3(sin(player.rotation.y), 0, cos(player.rotation.y))
	var count := int(def.count)
	for i in count:
		var fan := 0.0
		if count > 1:
			fan = deg_to_rad(float(def.fan_deg)) \
				* (float(i) / float(count - 1) - 0.5) * 2.0
		var dir := base_dir.rotated(Vector3.UP, fan)
		var node := BBWeaponsArmourRef.build_throwable(id)
		node.position = origin + dir * 0.5
		add_child(node)
		if id == "knife":
			node.look_at(origin + dir * 10.0)
		var damage: float = (14.0 + level * 3.5) * float(def.dmg) \
			* float(w2_mods.get("throw_mult", 1.0)) \
			* float(w2_mods.get("damage_mult", 1.0)) \
			* (survival.damage_mult() if survival else 1.0)
		throwables_in_flight.append({"node": node, "id": id,
			"vel": dir * float(def.speed), "damage": damage,
			"phase": "out", "age": 0.0, "ttl": 2.2, "hit_keys": {},
			"trail": 0.0})
	_train_skill("ranged_hit")  # pouch work trains Bow & Crossbow style
	_w2_refresh_hud()
	_update_hud()


func _w2_update(delta: float) -> void:
	_throw_cd = maxf(0.0, _throw_cd - delta)
	_bash_cd = maxf(0.0, _bash_cd - delta)
	if float(w2_mods.get("hp_regen", 0.0)) > 0.0 and not dead \
			and game_state == "playing":
		player_hp = minf(player_max_hp,
			player_hp + float(w2_mods.hp_regen) * delta)
	# Bleed ticks (direct HP, no hitstop spam; kill still credits).
	for enemy in enemies.duplicate():
		if enemy.get("dead", false):
			continue
		if elapsed < float(enemy.get("w2_bleed_until", -1.0)):
			enemy["w2_bleed_tick"] = float(enemy.get("w2_bleed_tick", 0.5)) \
				- delta
			if float(enemy.w2_bleed_tick) <= 0.0:
				enemy["w2_bleed_tick"] = 0.5
				var tick_dmg := float(enemy.get("w2_bleed_dps", 2.0)) * 0.5
				enemy.hp -= tick_dmg
				enemy["last_player_hit"] = elapsed
				_damage_number(enemy.node.position + Vector3(0, 2.4, 0),
					tick_dmg, Color(0.95, 0.3, 0.25))
				_burst(enemy.node.position + Vector3(0, 1.2, 0),
					Color(0.85, 0.2, 0.18))
				if enemy.hp <= 0.0:
					_kill_enemy(enemy, true)
	# Throwables in flight (boomerang curves home and is caught).
	for proj in throwables_in_flight.duplicate():
		if not is_instance_valid(proj.node):
			throwables_in_flight.erase(proj)
			continue
		proj.age = float(proj.age) + delta
		proj.ttl = float(proj.ttl) - delta
		var def := BBWeaponsArmourRef.throwable_def(str(proj.id))
		if str(proj.id) == "boomerang":
			if str(proj.phase) == "out" and (float(proj.age) > 0.85
					or proj.node.position.distance_to(player.position) > 21.0):
				proj.phase = "return"
				proj.hit_keys = {}  # may hit again on the way back
			if str(proj.phase) == "return":
				var home: Vector3 = player.position + Vector3(0, 1.45, 0)
				var to_home: Vector3 = home - proj.node.position
				if to_home.length() < 1.25:
					_burst(home, Color(1.0, 0.75, 0.35))
					_play_sfx("ui_click", 1.4)
					proj.ttl = 0.0
				else:
					proj.vel = to_home.normalized() * 27.0
			proj.node.rotation.y += delta * 16.0
		elif str(proj.id) == "shuriken":
			proj.node.rotation.y += delta * 22.0
		proj.node.position += proj.vel * delta
		proj.trail = float(proj.trail) - delta
		if float(proj.trail) <= 0.0 and float(proj.ttl) > 0.0:
			proj.trail = 0.06
			var ghost := _sphere(self, proj.node.position, 0.07,
				Color(def.color))
			ghost.material_override = _emissive(Color(def.color), 1.2)
			effects.append({"node": ghost, "ttl": 0.28, "max_ttl": 0.28,
				"grow": 0.0})
		# Hits: enemies (once per leg), then NPCs for consumables.
		for enemy in enemies.duplicate():
			var key := str(enemy.node.get_instance_id())
			if proj.hit_keys.has(key):
				continue
			if proj.node.position.distance_to(
					enemy.node.position + Vector3(0, 1.35, 0)) < 1.2:
				proj.hit_keys[key] = true
				enemy["w2_crit_bonus"] = float(def.crit)
				_damage_enemy(enemy, float(proj.damage),
					proj.vel.normalized() * 0.6, Color(def.color))
				enemy.erase("w2_crit_bonus")
				if enemies.has(enemy):
					_w2_apply_status(enemy, str(def.effect),
						float(proj.damage))
				if str(proj.id) != "boomerang":
					proj.ttl = 0.0
				break
		if float(proj.ttl) > 0.0 and str(proj.id) != "boomerang":
			for npc in _all_npcs():
				if float(npc.get("respawn", 0.0)) > 0.0:
					continue
				if proj.node.position.distance_to(
						npc.node.position + Vector3(0, 1.35, 0)) < 1.15:
					_hit_npc(npc, float(proj.damage))
					proj.ttl = 0.0
					break
			if not (dungeon and dungeon.active) \
					and proj.node.position.y < Terrain.height(
						proj.node.position.x, proj.node.position.z) + 0.08:
				proj.ttl = 0.0
		if float(proj.ttl) <= 0.0:
			throwables_in_flight.erase(proj)
			proj.node.queue_free()


func _toggle_armoury() -> void:
	if w2_panel and w2_panel.visible:
		_close_armoury()
		return
	if game_state != "playing" or dead:
		return
	_open_armoury()


func _close_armoury() -> void:
	if w2_panel:
		w2_panel.visible = false
	if game_state == "playing":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_refresh_panel_hud()


func _open_armoury() -> void:
	if w2_panel:
		w2_panel.queue_free()
	var weapons: Array = []
	for w in WEAPON_REGISTRY:
		weapons.append({"name": str(w.name), "kind": str(w.kind)})
	var shields: Array = []
	for sh in SHIELD_REGISTRY:
		var key := "none"
		if sh.get("kind", "") == "code":
			key = str(sh.code)
		elif sh.get("kind", "") == "node":
			key = str(sh.node)
		shields.append({"name": str(sh.name), "key": key})
	w2_panel = BBWeaponsArmourRef.make_panel(
		{"gold": gold, "level": level, "weapons": weapons,
			"weapon_idx": appearance.weapon, "shields": shields,
			"shield_idx": appearance.shield, "state": w2_state},
		{"close": func() -> void: _close_armoury(),
			"equip_weapon": func(i: int) -> void:
				appearance.weapon = i
				_apply_gear()
				_w2_refresh()
				_show_message("Equipped %s — %s" % [
					str(WEAPON_REGISTRY[i].name),
					BBWeaponsArmourRef.moveset_line(
						str(WEAPON_REGISTRY[i].kind))])
				_open_armoury(),
			"equip_shield": func(i: int) -> void:
				appearance.shield = i
				_apply_gear()
				_w2_refresh()
				_show_message("Equipped %s — %s" % [
					str(SHIELD_REGISTRY[i].name),
					BBWeaponsArmourRef.shield_line(_shield_key())])
				_open_armoury(),
			"select_throwable": func(id: String) -> void:
				w2_state.throwable = id
				_w2_refresh_hud()
				_open_armoury(),
			"buy_ammo": func(id: String) -> void:
				var res: Dictionary = BBWeaponsArmourRef.buy_ammo(
					w2_state, id, gold)
				gold = int(res.gold)
				_show_message(str(res.msg))
				_play_sfx("loot_coin" if bool(res.ok) else "ui_click")
				_w2_refresh_hud()
				_update_hud()
				_open_armoury(),
			"buy_piece": func(pid: String) -> void:
				var res: Dictionary = BBWeaponsArmourRef.buy_piece(
					w2_state, pid, gold)
				gold = int(res.gold)
				_show_message(str(res.msg))
				_play_sfx("loot_coin" if bool(res.ok) else "ui_click")
				_update_hud()
				_open_armoury(),
			"equip_piece": func(pid: String) -> void:
				var res: Dictionary = BBWeaponsArmourRef.equip_piece(
					w2_state, pid)
				_show_message(str(res.msg))
				if bool(res.ok):
					_w2_refresh()
					var lines := BBWeaponsArmourRef.set_bonus_lines(w2_state)
					if not lines.is_empty():
						_chat_system("Armour: " + " · ".join(
							PackedStringArray(lines)))
				_open_armoury()})
	ui_layer.add_child(w2_panel)
	w2_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_panel_hud()
	if audio:
		audio.play_ui("open")


## Juicy sword swipe for ALL melee: trace the real blade tip/hilt
## (markers on the handslot.r bone) into a glowing crescent ribbon
## (CombatFX.WeaponTrail: tip path -> tip-to-hilt arc -> UVs ->
## tail alpha 0 -> x-panning slash-mask shader). Ranged never calls it.
func _actor_swipe(actor: Node3D, color: Color, blade_len := 1.4,
		duration := 0.34, lifetime := 0.24, hand := "handslot.r") -> void:
	if not actor or not is_inside_tree():
		return
	var slot := BBActorRef.gear_slot(actor, hand)
	if not slot:
		return
	var tip := slot.get_node_or_null("SwipeTip") as Node3D
	if not tip:
		tip = Node3D.new()
		tip.name = "SwipeTip"
		slot.add_child(tip)
	var hilt := slot.get_node_or_null("SwipeHilt") as Node3D
	if not hilt:
		hilt = Node3D.new()
		hilt.name = "SwipeHilt"
		slot.add_child(hilt)
	tip.position = Vector3(0, blade_len, 0)
	hilt.position = Vector3(0, 0.3, 0)
	CombatFXRef.spawn_swipe(self, tip, hilt, color, duration, lifetime)


func _player_swipe(kind: String, weapon_name: String, swing: int,
		duration := 0.34) -> void:
	var finisher := swing == 2
	var color := CombatFXRef.swipe_color(kind, weapon_name)
	if finisher:
		color.a = 1.0
	_actor_swipe(player_model, color,
		CombatFXRef.blade_length(kind),
		duration * (1.25 if finisher else 1.0),
		0.32 if finisher else 0.24)
	if kind == "dual":  # offhand blade gets its own crescent
		_actor_swipe(player_model, color, 0.85, duration, 0.24,
			"handslot.l")


func _attack() -> void:
	if game_state != "playing" or attack_timer > 0.08 or dead or won:
		return
	if survival and survival.is_paralyzed():
		_show_message("Paralysed — you cannot swing!")
		return
	if not active_vehicle.is_empty() or not climbing.is_empty() \
			or not grappling.is_empty():
		return  # hands busy: steering / climbing / grappling
	if blocking:
		_shield_bash()  # Lane W2: block + click = shield bash
		return
	var weapon: Dictionary = WEAPON_REGISTRY[clampi(appearance.weapon, 0, WEAPON_REGISTRY.size() - 1)]
	var kind := str(weapon.kind)
	var ms: Dictionary = BBWeaponsArmourRef.moveset(kind)  # Lane W2
	if stamina < float(ms.stamina):
		_show_message("Not enough stamina to attack!")
		return
	stamina -= float(ms.stamina)
	stamina_regen_delay = 0.8
	attack_timer = float(ms.swing) \
		* (survival.swing_time_mult() if survival else 1.0)
	_face_aim()
	var swing := combo
	combo = (combo + 1) % 3
	_play_anim(player_anim, ATTACK_ANIMS[swing], float(ms.anim_speed))
	var swing_facing := Vector3(sin(player.rotation.y), 0, cos(player.rotation.y))
	_vfx_particles(player.position + Vector3(0, 1.4, 0) + swing_facing * 1.2,
		Color(0.75, 0.9, 1.0, 0.85), "res://assets/vfx/circle_05.png",
		14, 3.0, 0.32, 55.0, swing_facing, Vector3.ZERO, 0.75)
	if audio:
		audio.play_swing(0.3 + float(ms.anim_speed) * 0.3)
	else:
		_play_sfx("sword_swing" if swing < 2 else "melee_swing")
	var facing := Vector3(sin(player.rotation.y), 0, cos(player.rotation.y))
	if bool(ms.get("ranged", false)):
		# Bow + crossbow (crossbow was melee before Lane W2).
		var arrow := Node3D.new()
		arrow.position = player.position + Vector3(0, 1.55, 0)
		add_child(arrow)
		_box(arrow, Vector3.ZERO,
			Vector3(0.07, 0.07, 0.8) if kind == "crossbow"
				else Vector3(0.06, 0.06, 1.15),
			Color(0.4, 0.42, 0.48) if kind == "crossbow"
				else Color(0.55, 0.4, 0.24))
		var target_point: Vector3 = aim_point + Vector3(0, 1.2, 0)
		arrow.look_at(target_point)
		var ranged_damage: float = (16.0 + level * 4.0) * float(ms.dmg) \
			* BBWeaponsArmourRef.combo_mult(kind, swing) \
			* (skill_slots.damage_mult_for_kind(kind) if skill_slots else 1.0) \
			* float(w2_mods.get("damage_mult", 1.0)) \
			* (survival.damage_mult() if survival else 1.0)
		if swing == 2 and str(ms.finisher) == "pierce":
			ranged_damage *= 1.45
		player_projectiles.append({"node": arrow,
			"vel": (target_point - arrow.position).normalized()
				* float(ms.proj_speed),
			"damage": ranged_damage, "ttl": 1.8,
			"w2_effect": str(ms.finisher) if swing == 2 else ""})
		if swing == 2:
			_show_message("%s!" % BBWeaponsArmourRef.combo_name(kind, swing))
		_train_skill("ranged_hit")  # V1: bow/crossbow train by use
		BBEconomyDepthRef.wear_gear(economy_state, "weapon", 0.25)
		_play_sfx("dash_slash", 1.6 if kind == "bow" else 1.1)
		_update_hud()
		return
	_player_swipe(kind, str(weapon.name), swing,
		clampf(attack_timer, 0.22, 0.55))
	var hit_any := false
	if not locked_target.is_empty() and is_instance_valid(locked_target.node):
		player.position = EnemyAIRef.melee_lunge(player.position,
			locked_target.node.position,
			maxf(float(ms.lunge), 3.4 if locked_target.boss else 0.0))
	for enemy in enemies.duplicate():
		var to_enemy: Vector3 = enemy.node.position - player.position
		to_enemy.y = 0
		var reach := maxf(float(ms.reach), 3.4 if enemy.boss else 0.0)
		if to_enemy.length() < reach \
				and facing.dot(to_enemy.normalized()) > float(ms.arc_dot):
			hit_any = true
			var damage: float = (16.0 + level * 4.0) * float(ms.dmg) \
				* BBWeaponsArmourRef.combo_mult(kind, swing) \
				* (skill_slots.damage_mult_for_kind(kind) if skill_slots else 1.0) \
				* float(BBEconomyRef.UPGRADE_TIERS[clampi(weapon_tier, 0, BBEconomyRef.UPGRADE_TIERS.size() - 1)].damage_mult) \
				* BBEconomyDepthRef.gear_effectiveness(economy_state, "weapon") \
				* float(w2_mods.get("damage_mult", 1.0)) \
				* float(survival.damage_mult() if survival else 1.0)
			if swing == 2 and str(ms.finisher) == "pierce":
				damage *= 1.45
			var _ench: Dictionary = BBEconomyDepthRef.enchant_effect(economy_state, "weapon")
			if str(_ench.stat) in ["burn_dps", "chain_damage"]:
				damage += float(_ench.value)
			elif str(_ench.stat) == "lifesteal_pct":
				player_hp = minf(player_max_hp, player_hp + damage * float(_ench.value))
			enemy["w2_crit_bonus"] = float(ms.crit)
			var kb := float(ms.kb) * (1.9 if swing == 2
				and str(ms.finisher) == "launch" else 1.0)
			_damage_enemy(enemy, damage, to_enemy.normalized() * kb,
				Color(0.95, 0.8, 0.35))
			enemy.erase("w2_crit_bonus")
			if swing == 2 and enemies.has(enemy):
				_w2_apply_status(enemy, str(ms.finisher), damage)
	for animal in animals.duplicate():
		var to_animal: Vector3 = animal.node.position - player.position
		to_animal.y = 0
		if to_animal.length() < float(ms.reach) + 0.3 \
				and facing.dot(to_animal.normalized()) > float(ms.arc_dot):
			hit_any = true
			_damage_animal(animal, (16.0 + level * 4.0) * float(ms.dmg))
	for npc in _all_npcs():
		if float(npc.get("respawn", 0.0)) > 0.0:
			continue
		var to_npc: Vector3 = npc.node.position - player.position
		to_npc.y = 0
		if to_npc.length() < float(ms.reach) + 0.2 \
				and facing.dot(to_npc.normalized()) > float(ms.arc_dot):
			hit_any = true
			_hit_npc(npc, (16.0 + level * 4.0) * float(ms.dmg))
	if hit_any:
		if swing == 2:
			_show_message("%s — %s!" % [
				BBWeaponsArmourRef.combo_name(kind, swing),
				str(BBWeaponsArmourRef.FINISHERS[str(ms.finisher)].label)])
			if str(ms.finisher) == "focus":
				stamina = minf(stamina_max, stamina + 14.0)
		_train_skill("melee_hit", {"kind": kind})  # V1 mastery
		var _dur_before := float(BBEconomyDepthRef.gear(economy_state, "weapon").durability)
		var _dur_after := BBEconomyDepthRef.wear_gear(economy_state, "weapon", 0.35)
		if _dur_before >= 25.0 and _dur_after < 25.0:
			_show_message("Your weapon is falling apart — repair it at a smithy or field-repair [0]!")
		if _dur_before > 0.0 and _dur_after <= 0.0:
			_show_message("WEAPON BROKEN — damage crippled until repaired [0]!")
			_chat_system("Your weapon broke! Repair kit [0] or a smithy.")
		_play_sfx("hit_metal")
	_update_hud()


func _kill_enemy(enemy: Dictionary, credited := true) -> void:
	if enemy.get("dead", false):
		return  # B1: loot/XP/stats/respawn happen exactly once
	enemy["dead"] = true
	enemy.hp = 0.0
	if party:
		party.clear_enemy(_enemy_key(enemy))  # Lane V2 aggro table
	# credited=false: NPC-only kill. Enemy still dies/respawns, but no
	# XP orbs, loot, quest progress or kill stats for the player.
	var death_pos: Vector3 = enemy.node.position
	if credited:
		stats.kills = int(stats.kills) + 1
		if bool(enemy.get("goblin", false)):
			_bump_stat("goblin_kills")
	var kill_id := "skeleton"
	if enemy.has("villain"):
		kill_id = str(enemy.villain.id)
		if credited:
			stats.villain_kills = int(stats.villain_kills) + 1
	elif enemy.boss:
		kill_id = "floor_boss"
	if enemy.boss and credited and (enemy.get("floor_boss", false)
			or not enemy.has("villain")):
		stats.boss_kills = int(stats.boss_kills) + 1
	if credited and kill_id == "skeleton":
		_onboard_kill()
	if credited and quests:
		_quest_events(quests.on_kill(kill_id))
	_burst(death_pos + Vector3(0, 1.2, 0), Color(0.6, 0.9, 1.0))
	_death_shards(death_pos + Vector3(0, 1.1, 0), Color(0.6, 0.9, 1.0))
	enemies.erase(enemy)
	if locked_target == enemy:
		locked_target = {}
	if enemy.has("bar_root") and is_instance_valid(enemy.bar_root):
		enemy.bar_root.queue_free()
	if enemy.has("telegraph") and is_instance_valid(enemy.telegraph):
		enemy.telegraph.finish()
	_play_anim(enemy.anim, "Death_C_Skeletons")
	var corpse: Node3D = enemy.node
	get_tree().create_timer(1.2).timeout.connect(
		func() -> void: if is_instance_valid(corpse): corpse.queue_free())
	# Loot drops + XP orbs stream to the player (XP lands on orb arrival).
	if credited:
		var loot_res: Dictionary = _drop_loot(death_pos, enemy)
		_spawn_xp_orbs(death_pos, enemy.xp)
		# Lane U3: feed the battle-results tracker from the real kill.
		var kill_name := str(enemy.villain.name) if enemy.has("villain") \
			else ("Floor %d Boss" % floor_num if enemy.boss else "Skeleton")
		battle_tracker.record_kill(elapsed, kill_name, int(enemy.xp),
			bool(enemy.boss))
		battle_tracker.record_loot(elapsed, int(loot_res.gold), loot_res.items)
		if enemy.has("villain") or enemy.boss:
			_show_battle_results(kill_name)
	if credited and enemy.has("villain") and not enemy.get("floor_boss", false):
		_play_sfx("victory")
		_show_message("%s defeated! +%d XP — the villages will sing of this." % [
			enemy.villain.name, enemy.xp])
		_chat_system("%s has fallen to %s!" % [enemy.villain.name, player_name])
	elif enemy.boss and enemy.get("dungeon_boss", false):
		# Lane S2: tower boss — unseal the boss chest, never the portal.
		if dungeon:
			dungeon.mark_boss_cleared()
		_update_hud()
	elif enemy.boss:
		bosses_defeated[floor_num] = true
		portal_open = true
		if floor_num == 1:
			_set_portal_visual(portal_node, true)
		elif floor_zones.has(floor_num):
			_set_portal_visual(floor_zones[floor_num].portal_node, true)
		_update_objective()
		_play_sfx("victory")
		_show_message("%s DEFEATED! The gate is open — walk to the portal and press E to go to Floor %d." % [
			str(enemy.villain.name).to_upper() if enemy.has("villain")
			else "FLOOR %d BOSS" % floor_num, floor_num + 1])
		_chat_system("Floor %d cleared by %s — the gate to Floor %d stands open." % [
			floor_num, player_name, floor_num + 1])
		_update_objective()
	elif not enemy.get("wild", false):
		# Town-field enemies respawn; wild ones come from chunk streaming.
		get_tree().create_timer(5.0).timeout.connect(
			func() -> void: if game_state == "playing" and not dead: _spawn_enemy(false))
	_update_hud()


func _update_enemies(delta: float) -> void:
	# Lane R2 pack context, computed once per frame: flank slots for
	# non-boss members near the player + attack tokens (max 2 swings
	# at once; the rest circle). Index = position in `enemies`.
	var pack_candidates: Array = []
	var token_candidates: Array = []
	for i in enemies.size():
		var e: Dictionary = enemies[i]
		var d := Vector2(e.node.position.x - player.position.x,
			e.node.position.z - player.position.z).length()
		pack_candidates.append({"pos": e.node.position, "boss": e.boss})
		token_candidates.append({"index": i, "dist": d, "boss": e.boss,
			"ready": d < 6.0 and float(e.get("attack_cd", 0.0)) <= 0.0
				and float(e.get("stagger_timer", 0.0)) <= 0.0})
	var pack := EnemyAIRef.assign_pack(pack_candidates, player.position)
	var tokens := EnemyAIRef.assign_attack_tokens(token_candidates, 2)
	for enemy in enemies.duplicate():
		var enemy_index := enemies.find(enemy)
		if enemy_index < 0:
			continue
		var node: Node3D = enemy.node
		if not enemy.has("home"):
			enemy["home"] = node.position
		var to_player: Vector3 = player.position - node.position
		to_player.y = 0
		var dist := to_player.length()
		var player_dist := dist
		var aggro := 26.0 if enemy.boss else 17.0
		# Lane V2: melee target is the aggro holder (Switch/taunt can
		# move it to a companion); villain specials still aim at leader.
		var aggro_comp: Dictionary = _enemy_aggro_target(enemy, player_dist, aggro)
		var target_pos := player.position
		if not aggro_comp.is_empty():
			target_pos = aggro_comp.node.position
			to_player = target_pos - node.position
			to_player.y = 0
			dist = to_player.length()
		var attack_range := 2.9 if enemy.boss else 1.7
		enemy.attack_cd = maxf(0.0, enemy.attack_cd - delta)
		enemy.slow_timer = maxf(0.0, enemy.get("slow_timer", 0.0) - delta)
		enemy["stagger_timer"] = maxf(0.0,
			float(enemy.get("stagger_timer", 0.0)) - delta)
		_update_enemy_bar(enemy, delta, dist)
		if enemy.get("wild", false) and player_dist > 135.0:
			enemies.erase(enemy)
			if locked_target == enemy:
				locked_target = {}
			if enemy.has("bar_root"):
				enemy.bar_root.queue_free()
			if enemy.has("telegraph") and is_instance_valid(enemy.telegraph):
				enemy.telegraph.finish()
			node.queue_free()
			continue
		if minf(dist, player_dist) > 75.0 and not enemy.boss:
			continue
		# B3 entity activation: full rate near/aggro/boss, 10 Hz to
		# sim_distance, 4 Hz beyond, asleep past 3x sim distance.
		var tick_delta := PerfRef.throttle_delta(enemy, delta,
			minf(dist, player_dist), sim_distance,
			bool(enemy.boss) or dist < aggro
			or not aggro_comp.is_empty()
			or (float(enemy.hp) < float(enemy.max_hp) and dist < 42.0))
		if tick_delta <= 0.0:
			continue
		var eff_speed: float = enemy.speed * (0.35 if enemy.slow_timer > 0.0 else 1.0)
		var phase_data: Dictionary = EnemyAIRef.boss_phase(
			enemy.hp / maxf(enemy.max_hp, 1.0)) if enemy.boss else {}
		if enemy.has("villain"):
			if player_dist < 30.0 and not enemy.introduced:
				enemy.introduced = true
				_banner_timer = 3.6
				if level_banner:
					level_banner.text = "%s\n%s" % [enemy.villain.name.to_upper(),
						enemy.villain.title]
					level_banner.visible = true
					level_banner.modulate.a = 1.0
				_chat_system(enemy.villain.lore)
				if a11y:
					a11y.show_subtitle("%s, %s" % [enemy.villain.name,
						enemy.villain.title], str(enemy.villain.lore), -1.0, 2)
				_play_sfx("lightning_strike", 0.7)
			if not enemy.enraged and enemy.hp < enemy.max_hp * 0.3:
				enemy.enraged = true
				enemy["base_speed"] = float(enemy.speed)
				enemy["base_damage"] = float(enemy.damage)
				enemy.speed *= 1.35
				enemy.damage *= 1.3
				_show_message("%s is ENRAGED!" % enemy.villain.name)
				_burst(node.position + Vector3(0, 2.0, 0), Color(1.0, 0.4, 0.25))
			enemy.ability_cd -= tick_delta
			# Telegraph first, ability on release (dodgeable/parryable).
			if float(enemy.get("ability_windup", 0.0)) > 0.0:
				enemy["ability_windup"] = float(enemy.ability_windup) - tick_delta
				if enemy.has("telegraph") and is_instance_valid(enemy.telegraph):
					enemy.telegraph.position = node.position
					enemy.telegraph.set_progress(1.0
						- float(enemy.ability_windup)
						/ maxf(float(enemy.get("ability_windup_total", 0.72)), 0.01))
				if float(enemy.ability_windup) <= 0.0:
					if enemy.has("telegraph") and is_instance_valid(enemy.telegraph):
						enemy.telegraph.finish()
						enemy.erase("telegraph")
					_villain_ability(enemy, dist)
			elif dist < 26.0 and enemy.ability_cd <= 0.0 \
					and float(enemy.stagger_timer) <= 0.0:
				# Authored ability profile (content-pack mini-bosses) sets
				# cooldown / telegraph time / danger-ring radius; floor
				# bosses without one keep the phase-scaled defaults.
				var profile: Dictionary = enemy.villain.get("ability", {})
				enemy.ability_cd = float(profile.get("cooldown_sec",
					randf_range(3.2, 4.6))) \
					* (0.7 if enemy.enraged else 1.0) \
					* float(phase_data.get("ability_cd_mult", 1.0))
				var wind := float(profile.get("telegraph_sec",
					EnemyAIRef.ability_windup(
						int(enemy.get("ai_phase", 1)))))
				enemy["ability_windup"] = wind
				enemy["ability_windup_total"] = wind
				if enemy.has("telegraph") and is_instance_valid(enemy.telegraph):
					enemy.telegraph.finish()
				enemy["telegraph"] = EnemyAIRef.telegraph(self,
					node.position,
					float(profile.get("radius_m", 6.5)),
					enemy.villain.accent)
				_play_anim(enemy.anim, "Spellcast_Raise", 1.1)
		# --- movement state machine (Lane R2) ---
		var slot_info: Dictionary = pack.get(enemy_index, {})
		var allies := maxi(0, int(slot_info.get("count", 1)) - 1)
		var hp_frac: float = enemy.hp / maxf(enemy.max_hp, 1.0)
		var fleeing: bool = elapsed < float(enemy.get("flee_until", -1.0))
		if not fleeing and dist < aggro and EnemyAIRef.should_flee(
				hp_frac, enemy.boss, allies):
			enemy["flee_until"] = elapsed + 4.0
			fleeing = true
			enemy["windup_timer"] = 0.0
			if enemy.has("telegraph") and is_instance_valid(enemy.telegraph):
				enemy.telegraph.finish()
				enemy.erase("telegraph")
		var winding: bool = float(enemy.get("windup_timer", 0.0)) > 0.0
		if float(enemy.stagger_timer) > 0.0:
			pass  # parried: rooted, Hit anim already playing
		elif winding:
			enemy["windup_timer"] = float(enemy.windup_timer) - tick_delta
			node.rotation.y = lerp_angle(node.rotation.y,
				atan2(to_player.x, to_player.z), 1.0 - exp(-3.2 * tick_delta))
			if enemy.has("telegraph") and is_instance_valid(enemy.telegraph):
				enemy.telegraph.position = node.position
				enemy.telegraph.set_progress(1.0
					- float(enemy.windup_timer)
					/ maxf(float(enemy.get("windup_total", 0.46)), 0.01))
			if float(enemy.windup_timer) <= 0.0:
				if enemy.has("telegraph") and is_instance_valid(enemy.telegraph):
					enemy.telegraph.finish()
					enemy.erase("telegraph")
				var facing := Vector3(sin(node.rotation.y), 0,
					cos(node.rotation.y))
				enemy.attack_cd = 1.15 * float(
					phase_data.get("attack_cd_mult", 1.0))
				_play_anim(enemy.anim, "1H_Melee_Attack_Chop", 1.45)
				_actor_swipe(node, Color(1.0, 0.5, 0.3, 0.9), 1.5 if enemy.boss else 1.25, 0.36, 0.26)
				_play_sfx("enemy_attack")
				if dist <= attack_range * 1.3 and dist > 0.01 \
						and facing.dot(to_player.normalized()) > 0.25:
					if aggro_comp.is_empty():
						_hurt_player(enemy.damage, -to_player)
					else:
						_hurt_companion(aggro_comp, enemy.damage, -to_player)
		elif fleeing and dist < aggro * 1.6:
			var flee_dir := EnemyAIRef.flee_direction(node.position,
				target_pos, enemy.home)
			node.position += flee_dir * eff_speed * 1.38 * tick_delta
			node.rotation.y = lerp_angle(node.rotation.y,
				atan2(flee_dir.x, flee_dir.z), 1.0 - exp(-7.0 * tick_delta))
			_play_anim(enemy.anim, "Running_A", 1.25)
		elif dist < aggro or (not aggro_comp.is_empty() and dist < aggro * 1.8):
			var has_token: bool = bool(tokens.get(enemy_index, enemy.boss))
			var move_target := target_pos
			var speed_mult := 1.0
			if not slot_info.is_empty() and int(slot_info.count) > 1 \
					and dist > attack_range + 0.4:
				move_target = EnemyAIRef.flank_target(target_pos,
					float(slot_info.slot_angle), int(slot_info.count), dist)
			if not has_token and dist < 4.2 and not enemy.boss:
				# Circle at striking distance, waiting for a token.
				var strafe := EnemyAIRef.strafe_direction(node.position,
					target_pos, int(slot_info.get("slot", 0)))
				var radial: Vector3 = (node.position - target_pos)
				radial.y = 0.0
				var hold := radial.normalized() * clampf(
					(3.1 - dist) * 1.4, -1.0, 1.0) if dist > 0.01 else Vector3.ZERO
				node.position += (strafe + hold).normalized() \
					* eff_speed * 0.72 * tick_delta
				node.rotation.y = lerp_angle(node.rotation.y,
					atan2(to_player.x, to_player.z), 1.0 - exp(-6.0 * tick_delta))
				_play_anim(enemy.anim, "Walking_A", 1.1)
			elif dist > (2.6 if enemy.boss else 1.45):
				var to_target: Vector3 = move_target - node.position
				to_target.y = 0.0
				if to_target.length() > 0.35:
					node.position += to_target.normalized() \
						* eff_speed * speed_mult * tick_delta
				node.rotation.y = lerp_angle(node.rotation.y,
					atan2(to_player.x, to_player.z), 1.0 - exp(-6.0 * tick_delta))
				if enemy.attack_cd < 0.75:
					_play_anim(enemy.anim, "Running_A",
						clampf(enemy.speed / 3.2, 0.7, 1.3))
			# Start a telegraphed swing (token holders + bosses only).
			if has_token and dist <= attack_range \
					and enemy.attack_cd <= 0.0 and not fleeing \
					and float(enemy.get("ability_windup", 0.0)) <= 0.0:
				var wind2 := EnemyAIRef.melee_windup(enemy.boss,
					int(enemy.get("ai_phase", 1)))
				enemy["windup_timer"] = wind2
				enemy["windup_total"] = wind2
				if enemy.has("telegraph") and is_instance_valid(enemy.telegraph):
					enemy.telegraph.finish()
				enemy["telegraph"] = EnemyAIRef.telegraph(self,
					node.position, attack_range * 1.15)
				_play_anim(enemy.anim, "1H_Melee_Attack_Chop", 0.55)
		elif enemy.attack_cd < 0.75:
			_play_anim(enemy.anim, "Idle")
		node.position.y = dungeon.floor_y_at(node.position) if enemy.get("dungeon", false) and dungeon else Terrain.ground_height(node.position.x, node.position.z, node.position.y)
		_resolve_collisions(node, 1.6 if enemy.boss else 0.6)
		# Separation: don't stack into the player or each other.
		var from_player: Vector3 = node.position - player.position
		from_player.y = 0
		var min_p := 1.95 if enemy.boss else 1.25
		if from_player.length() < min_p and from_player.length() > 0.001:
			node.position.x = player.position.x + from_player.normalized().x * min_p
			node.position.z = player.position.z + from_player.normalized().z * min_p
		for other in enemies:
			if other == enemy:
				continue
			var sep: Vector3 = node.position - other.node.position
			sep.y = 0
			var min_s := 1.5 if (enemy.boss or other.boss) else 1.1
			if sep.length() < min_s and sep.length() > 0.001:
				node.position += sep.normalized() * (min_s - sep.length()) * 0.5


func _view_forward() -> Vector3:
	return BBWorldRef.view_forward(cam_yaw, cam_pitch)


## Priority fix (camera inside character/tree/house): analytic spring
## arm. Cast the orbit segment (XZ) against the same collider circles
## movement uses; return the longest clear distance. Extra margin on
## small colliders keeps the lens out of tree canopies (trunk collider
## is thin, canopy blob is ~3 m wide at camera height).
func _camera_spring_dist(target: Vector3, dir: Vector3, dist: float) -> float:
	var flat := Vector2(dir.x, dir.z)
	if flat.length() < 0.001:
		return dist
	flat = flat.normalized()
	var origin := Vector2(target.x, target.z)
	var best := dist
	for collider in _nearby_colliders(target, dist + 6.0):
		if collider.has("door_house") and collider.door_house.door_open > 0.55:
			continue
		var cpos: Vector3 = collider.pos
		var to_c := Vector2(cpos.x, cpos.z) - origin
		var r: float = float(collider.radius) + (0.85 if float(collider.radius) <= 1.2 else 0.35)
		if to_c.length() < r:
			continue  # player already inside this circle; do not trap camera
		var t := to_c.dot(flat)
		if t < 0.0 or t > best:
			continue
		var perp2 := to_c.length_squared() - t * t
		if perp2 > r * r:
			continue
		var hit := t - sqrt(maxf(0.0, r * r - perp2))
		# Above the collider's real top (rock/mesa) = clear; the old
		# fixed +6.5 let the camera clip inside tall rocks.
		var top_y: float = float(collider.get("top", cpos.y + 6.5))
		if target.y + dir.y * hit > top_y + 0.30:
			continue
		best = minf(best, maxf(hit, 0.0))
	return best


func _update_camera(delta: float = 0.016) -> void:
	var target := player.position + Vector3(0, SC.CAM_TARGET_Y, 0)
	if not inside_house.is_empty():
		target = player.position + Vector3(0, SC.CAM_TARGET_Y_INSIDE, 0)
	if game_state == "creator" or game_state == "dive_intro":
		# Frame the whole figure between ribbon and gear grid: aim at
		# waist height so head/feet clear both (target 1.55 cropped
		# the legs behind the gear plaques).
		target = player.position + Vector3(0, 1.05, 0)
	var dist := cam_distance
	if not inside_house.is_empty() or (dungeon and dungeon.active):
		dist = minf(dist, 4.6)
	# Sky-look fix: pitching up used to push the camera underground, where a
	# hard y-clamp flattened the view to ~10 degrees. Now the orbit distance
	# shrinks as pitch goes negative so the camera stays above ground while
	# the look angle really tilts up to the sky/sun/moon/stars.
	if cam_pitch < 0.0:
		var cam_ground: float = dungeon.floor_y_at(player.position) if dungeon and dungeon.active else Terrain.ground_height(player.position.x, player.position.z, player.position.y)
		var max_drop := target.y - (cam_ground + 0.45)
		dist = minf(dist, max_drop / maxf(0.05, -sin(cam_pitch)))
		dist = maxf(dist, 1.6)
	if nameplate_label and is_instance_valid(nameplate_label):
		nameplate_label.visible = false  # self plate hidden (lane K)
	var orbit_dir := Vector3(
		sin(cam_yaw) * cos(cam_pitch),
		sin(cam_pitch),
		cos(cam_yaw) * cos(cam_pitch))
	# Spring arm: never orbit through a house/tree/prop (creator/dive
	# framing untouched; FPP eye blend handles its own close range).
	if game_state == "playing" and fpp_blend < 0.5:
		dist = maxf(minf(dist, _camera_spring_dist(target, orbit_dir, dist)), 1.1)
	var desired := target + orbit_dir * dist
	desired.y = maxf(desired.y, (dungeon.floor_y_at(desired) if dungeon and dungeon.active else Terrain.ground_height(desired.x, desired.z, player.position.y)) + 0.45)
	if cam_pos == Vector3.ZERO or game_state != "playing" \
			or cam_pos.distance_to(desired) > 14.0:
		cam_pos = desired  # teleport/respawn: no sweep through the world
	else:
		cam_pos = cam_pos.lerp(desired, 1.0 - exp(-16.0 * delta))
		# Clamp the smoothed position too: the lerp path itself used to
		# cut through the character/walls when yaw flipped fast.
		if game_state == "playing" and fpp_blend < 0.5:
			var rel := cam_pos - target
			if rel.length() > 0.01:
				var allowed := maxf(_camera_spring_dist(
					target, rel.normalized(), rel.length()), 1.1)
				if rel.length() > allowed:
					cam_pos = target + rel.normalized() * allowed
	# Character fade/hide by ACTUAL camera distance (was desired dist,
	# so a lagging camera sat inside the model while it stayed visible
	# = giant glitching character filling the screen).
	if player_model:
		# Hard hide, NO transparency fade: transparent-queue sorting
		# showed the model's internal structure through its front
		# faces whenever the camera was close. Hysteresis stops flicker.
		var actual := cam_pos.distance_to(target)
		var hide := _player_fade > 0.5
		if game_state != "playing":
			hide = false
		elif actual < 1.5:
			# Only when camera is truly inside the model. The old
			# 3.8 m threshold hid the character at normal zoom
			# (zoom min 3.5 m) leaving cape/shell = green capsule.
			hide = true
		elif actual > 1.9:
			hide = false
		_player_fade = 1.0 if hide else 0.0
		player_model.visible = not hide and fpp_blend < 0.05
		if _armour_shell and is_instance_valid(_armour_shell):
			_armour_shell.visible = player_model.visible \
				and fpp_blend < 0.05 and _player_fade < 0.5
	if cape_node and is_instance_valid(cape_node):
		# Appearance toggle AND camera state: the camera pass must not
		# resurrect a cape the player turned off in the creator.
		cape_node.visible = int(appearance.cape) == 1 \
			and fpp_blend < 0.55 and _player_fade < 0.5
	# FPP: blend orbit camera into the eye position (smooth in/out).
	# Eye sits slightly forward of the head and above ground, so aiming
	# up at the sky or down at loot never clips through floor/walls.
	var forward := _view_forward()
	var eye := player.position + Vector3(0, SC.EYE_Y + 0.08, 0) \
		+ Vector3(forward.x, 0, forward.z).normalized() * 0.55
	eye.y = maxf(eye.y, (dungeon.floor_y_at(eye) if dungeon and dungeon.active else Terrain.ground_height(eye.x, eye.z, player.position.y)) + 0.55)
	var look_target := target
	var final_pos := cam_pos
	if fpp_blend > 0.001 and game_state == "playing":
		var blend := fpp_blend * fpp_blend * (3.0 - 2.0 * fpp_blend)
		final_pos = cam_pos.lerp(eye, blend)
		look_target = target.lerp(eye + forward * 12.0, blend)
	# Lane R2: trauma rig (smooth noise + directional kick + roll);
	# legacy `shake` feeds trauma so old call sites keep working.
	if shake > shake_rig.trauma:
		shake_rig.trauma = shake
	var shake_scale: float = a11y.scaled_shake(1.0) if a11y else 1.0
	var sampled: Dictionary = shake_rig.sample(delta, shake_scale)
	shake = shake_rig.trauma
	camera.position = final_pos + sampled.offset + Vector3(0, -cam_dip * 0.5, 0)
	if camera.position.distance_squared_to(look_target) > 0.001:
		camera.look_at(look_target, Vector3.UP)
		camera.rotate_object_local(Vector3.FORWARD, float(sampled.roll))


func _input(event: InputEvent) -> void:
	# Lane U3: Tab is the main-menu key. It must be read in _input, before
	# GUI focus traversal consumes it; Esc closes the menu before pause.
	if event is InputEventKey and event.pressed and not event.echo \
			and game_state == "playing" and not _chat_active:
		if event.keycode == KEY_TAB:
			_toggle_main_menu()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE and menu_screen and menu_screen.visible:
			_close_main_menu()
			get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_ESCAPE, KEY_F6] and w2_panel \
				and w2_panel.visible:
			_close_armoury()
			get_viewport().set_input_as_handled()
			return
	# Opening gesture: hold middle-mouse and swipe down (mouse captured).
	if game_state == "playing" and not _menu_open() and not _chat_active:
		if event is InputEventMouseButton \
				and event.button_index == MOUSE_BUTTON_MIDDLE:
			if event.pressed:
				_mmb_swipe_y = 0.0
				_mmb_press_time = elapsed
			else:
				# Lane W2: a tap (not a swipe) throws / cycles the pouch.
				if _mmb_swipe_y >= 0.0 and _mmb_swipe_y < 40.0 \
						and elapsed - _mmb_press_time < 0.45:
					if event.shift_pressed:
						_cycle_throwable()
					else:
						_throw_weapon()
				_mmb_swipe_y = -1.0
		elif event is InputEventMouseMotion and _mmb_swipe_y >= 0.0:
			_mmb_swipe_y += event.relative.y
			if _mmb_swipe_y > 140.0:
				_mmb_swipe_y = -1.0
				_open_main_menu("menu")


func _unhandled_input(event: InputEvent) -> void:
	# Lane R3: joypad buttons route through the same verbs as keys.
	if event is InputEventJoypadButton and game_state == "playing" \
			and not _menu_open() and not _chat_active:
		match BBControllerRef.action_for_event(event):
			"attack": if event.pressed: _attack()
			"skill_1": if event.pressed: _cast_fireball()
			"skill_2": if event.pressed: _cast_frost_nova()
			"skill_3": if event.pressed: _cast_lightning()
			"dash_slash": if event.pressed: _dash_slash()
			"interact": _interact()
			"dodge": _dodge_roll()
			"potion_hp": _drink_potion("hp")
			"potion_mp": _drink_potion("mp")
			"map": _toggle_map(true)
			"inventory": _toggle_inventory()
			"skills": _toggle_skills()
			"quest_log": _toggle_quest_log()
			"housing": _toggle_housing()
			"guild": _toggle_guild()
			"friends": _toggle_friends()
			"horse": _toggle_horse()
			"pause": _open_pause()
	if traversal and traversal.travel_panel_open():
		if event is InputEventKey and event.pressed \
				and event.keycode == KEY_ESCAPE:
			_close_travel_panel()
		return  # panel clicks belong to the panel
	if event is InputEventMouseButton and _menu_open() and not map_open:
		return  # menu clicks belong to the menu; never recapture/attack
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if game_state == "playing" and not map_open:
					if event.pressed:
						if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
							Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
						elif aiming:
							_begin_charge()
						else:
							_attack()
					elif charging:
						_release_charge()
			MOUSE_BUTTON_RIGHT:
				dragging = event.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed:
					cam_distance = clampf(cam_distance * 0.9, 3.5, 20.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					cam_distance = clampf(cam_distance * 1.11, 3.5, 20.0)
	if event is InputEventMouseMotion and charging:
		# Angry Birds pull: drag mouse DOWN/back to charge power; the aim
		# direction stays frozen while pulling (stable catapult stance).
		charge_pull = clampf(charge_pull + event.relative.y, 0.0, 280.0)
		charge_power = clampf(0.12 + charge_pull / 280.0 * 0.88, 0.0, 1.0)
		_update_crosshair()
	elif event is InputEventMouseMotion and not _menu_open() and (dragging or
			(game_state == "playing" and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)):
		# Mouse up (relative.y < 0) pitches the camera down-orbit so the view
		# tilts UP to the sky; mouse down looks at the ground/loot.
		cam_yaw -= event.relative.x * 0.0042
		cam_pitch = clampf(cam_pitch + event.relative.y * 0.0036, -1.05, 1.2)
	if event is InputEventKey and event.pressed \
			and game_state == "dive_intro" and dive_intro:
		if event.keycode == KEY_ESCAPE:
			dive_intro.skip_to("done")
			return
	if event is InputEventKey and event.pressed and game_state == "playing":
		if dead:
			# Corpse input guard: potions/casts/interact/save/load and
			# panel keys must not run while dead (R respawn is polled
			# in _process; death-screen buttons take the mouse).
			return
		if _chat_active:
			if event.keycode == KEY_ESCAPE:
				_close_chat()
			return
		if event.keycode in [KEY_ESCAPE, KEY_P] and survival and survival.panel_open():
			_toggle_survival_panel()
			return
		if event.keycode == KEY_ESCAPE and inventory_layer and inventory_layer.visible:
			_toggle_inventory()
			return
		if event.keycode == KEY_ESCAPE and skills_layer and skills_layer.visible:
			_toggle_skills()
			return
		if (shop_screen and shop_screen.is_open) or (crafting_screen and crafting_screen.is_open()) or ((skill_tree_screen and skill_tree_screen.visible) or (skill_slots_screen and skill_slots_screen.visible)):
			return
		if lore_open and event.keycode in [KEY_E, KEY_ESCAPE, KEY_ENTER]:
			lore_open = false
			lore_panel.visible = false
			lore_label.visible = false
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if map_open and event.keycode in [KEY_M, KEY_ESCAPE]:
			_toggle_map(false)
			return
		if map_open and event.keycode == KEY_C:
			if not city_map_open:
				_set_city_map(true)
			elif event.shift_pressed:
				_set_city_map(false)
			else:
				city_map_canvas.next_settlement()
				city_map_canvas.ensure_baked()
				_update_city_marker()
			return
		if event.keycode == KEY_ESCAPE and ((_duel_panel and _duel_panel.visible) or (_law_panel and _law_panel.visible)):
			_close_pvp_panels()
			return
		if event.keycode in [KEY_ESCAPE, KEY_F2] and _party_panel and _party_panel.visible:
			_close_party_panel()
			return
		match event.keycode:
			KEY_ESCAPE:
				if pause_screen and pause_screen.visible:
					_close_ui_screens()
				elif aiming or charging:
					_cancel_charge()
					fpp_cancelled = true
					aiming = false
				else:
					_open_pause()
			KEY_1:
				selected_power = "fire"
				if not aiming: _cast_fireball()
			KEY_2:
				selected_power = "frost"
				if not aiming: _cast_frost_nova()
			KEY_3:
				selected_power = "lightning"
				if not aiming: _cast_lightning()
			KEY_4: _drink_potion("hp")
			KEY_5: _drink_potion("mp")
			KEY_6: _survival_eat()  # Lane U1 quick-eat best food
			KEY_N: _survival_elixir()
			KEY_7: _survival_cure()
			KEY_8: _survival_heal_crystal()
			KEY_9: _survival_teleport_crystal()
			KEY_0: _field_repair()
			KEY_Z: _survival_sleep_bedroll()
			KEY_P: _toggle_survival_panel()
			KEY_F:
				selected_power = "dash"
				if not aiming: _dash_slash()
			KEY_E: _interact()
			KEY_M: _toggle_map(true)
			KEY_I: _toggle_inventory()
			KEY_K: _toggle_skills()
			KEY_H:
				# H is the horse; Shift+H opens housing (Lane R3).
				if event.shift_pressed:
					_toggle_housing()
				else:
					_toggle_horse()
			KEY_G: _toggle_guild()
			KEY_O: _toggle_friends()
			KEY_J: _toggle_quest_log()
			KEY_Y: _toggle_standing()  # Lane T2 standing & story
			KEY_B: _toggle_stall()  # Lane S3 player stall
			KEY_T: _trade_contract_key()  # Lane S3 trade contracts
			KEY_V: _toggle_glider()  # Lane T3 glider
			KEY_X: _fire_grapple()  # Lane T3 grapple
			KEY_U: _duel_key()  # Lane U2 challenge nearest adventurer
			KEY_L: _toggle_law_panel()  # Lane U2 cursor/law/fine/surrender
			KEY_R:  # Lane V2 Switch (dead+R respawn handled in _process)
				if event.shift_pressed: _cycle_party_order()
				else: _switch_key()
			KEY_F2: _toggle_party_panel()  # Lane V2 party/raid frames
			KEY_F4: _toggle_raid()  # Lane V2 form/disband raid
			KEY_F1: _toggle_help()
			KEY_F3:
				if fps_widget:
					fps_widget.visible = not fps_widget.visible
			KEY_F5: _save_game()
			KEY_F6: _toggle_armoury()  # Lane W2
			KEY_F7:  # Lane W2 throw / cycle pouch
				if event.shift_pressed: _cycle_throwable()
				else: _throw_weapon()
			KEY_F8:
				if creative: _toggle_creative_panel()
			KEY_SPACE:
				if creative:
					if elapsed - _last_space_tap < 0.35:
						creative_fly = not creative_fly
						grounded = false
						vertical_vel = 0.0
						_show_message("Creative fly " + ("ON — Space up, Ctrl down" if creative_fly else "OFF"))
					_last_space_tap = elapsed
			KEY_F9: _load_game()
			KEY_ALT: _dodge_roll()
			KEY_ENTER, KEY_KP_ENTER:
				_open_chat()
	if map_open and not city_map_open and event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			map_scale = clampf(map_scale * 1.15, 0.08, 2.2)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			map_scale = clampf(map_scale / 1.15, 0.08, 2.2)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			_clear_waypoint()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				map_dragging = true
				map_drag_moved = false
			else:
				if map_dragging and not map_drag_moved:
					_map_click(event.position)
				map_dragging = false
		return
	if map_open and not city_map_open and event is InputEventMouseMotion and map_dragging:
		if event.relative.length() > 2.0:
			map_drag_moved = true
		map_center -= event.relative / map_scale
		return
	# NOTE (Lane 6 pause fix): do NOT add a trailing Esc mouse-toggle here.
	# It ran in the same event after _open_pause() set MOUSE_MODE_VISIBLE
	# and flipped straight back to CAPTURED, trapping the cursor in pause.


func _menu_open() -> bool:
	return map_open or lore_open or dead \
		or (pause_screen and pause_screen.visible) \
		or (quest_log_screen and quest_log_screen.visible) \
		or (help_screen and help_screen.visible) \
		or (settings_screen and settings_screen.visible) \
		or (inventory_layer and inventory_layer.visible) \
		or (skills_layer and skills_layer.visible) \
		or (menu_screen and menu_screen.visible) \
		or _chat_active \
		or (shop_screen and shop_screen.is_open) \
		or (crafting_screen and crafting_screen.is_open()) \
		or ((skill_tree_screen and skill_tree_screen.visible) or (skill_slots_screen and skill_slots_screen.visible)) \
		or (housing_screen and housing_screen.visible) \
		or (guild_screen and guild_screen.visible) \
		or (friends_screen and friends_screen.visible) \
		or (standing_screen and standing_screen.visible) \
		or (_duel_panel and _duel_panel.visible) \
		or (_law_panel and _law_panel.visible) \
		or (story and story.is_open()) \
		or (traversal and traversal.travel_panel_open()) \
		or (survival and survival.panel_open()) \
		or (w2_panel and w2_panel.visible)


func _focus_first_button(root: Node) -> void:
	# Keyboard navigation: focus first button so arrows/Enter work.
	if root is Button and (root as Button).visible:
		(root as Button).grab_focus()
		return
	for child in root.get_children():
		_focus_first_button(child)
		if get_viewport().gui_get_focus_owner():
			return


func _close_ui_screens() -> void:
	var was_open := false
	for scr in [pause_screen, quest_log_screen, help_screen, settings_screen,
			standing_screen]:
		if scr:
			was_open = was_open or scr.visible
			scr.visible = false
	if audio:
		audio.set_menu_duck(false)  # V3: duck was set on pause, never lifted
		if was_open:
			audio.play_ui("back")
	get_tree().paused = false
	if game_state == "playing":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _open_pause() -> void:
	if not pause_screen:
		pause_screen = UiKitRef.make_pause_screen({
			"resume": func() -> void: _close_ui_screens(),
			"settings": func() -> void: _open_settings(),
			"help": func() -> void: _toggle_help(),
			"save": func() -> void: _save_game(),
			"quit_menu": func() -> void: _quit_to_menu(),
			"quit_game": func() -> void: get_tree().quit(),
		}, {"title": "Paused", "subtitle": "Floor %d · Level %d" % [floor_num, level]})
		ui_layer.add_child(pause_screen)
	pause_screen.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_focus_first_button(pause_screen)
	if audio:
		audio.play_ui("open")
		audio.set_menu_duck(true)


func _set_creative(on: bool) -> void:
	creative = on
	if not on:
		creative_fly = false
		if creative_panel: creative_panel.visible = false
	var cfg := ConfigFile.new()
	cfg.set_value("dev", "creative", creative)
	cfg.save("user://creative.cfg")
	if creative_hud: creative_hud.visible = creative
	_show_message("Creative mode " + ("ON — F8 panel, double-Space fly" if on else "OFF"))


func _toggle_creative_panel() -> void:
	if not creative_panel:
		creative_panel = PanelContainer.new()
		creative_panel.position = Vector2(430, 90)
		creative_panel.custom_minimum_size = Vector2(420, 0)
		var vb := VBoxContainer.new()
		creative_panel.add_child(vb)
		var title := Label.new()
		title.text = "CREATIVE MODE  [F8 close · double-Space fly]"
		vb.add_child(title)
		var grid := GridContainer.new()
		grid.columns = 2
		vb.add_child(grid)
		var ahead := func() -> Vector3:
			return player.position + Vector3(-sin(player.rotation.y), 0, -cos(player.rotation.y)) * 4.0
		var acts: Array = [
			["Fly toggle", func() -> void: creative_fly = not creative_fly],
			["Heal full", func() -> void: player_hp = player_max_hp],
			["+10 HP potions", func() -> void: inventory["hp_potion"] = int(inventory.get("hp_potion", 0)) + 10; hp_potions = int(inventory["hp_potion"])],
			["+10 MP potions", func() -> void: inventory["mp_potion"] = int(inventory.get("mp_potion", 0)) + 10; mp_potions = int(inventory["mp_potion"])],
			["+1000 gold", func() -> void: gold += 1000],
			["+5 repair kits", func() -> void: inventory["repair_kit"] = int(inventory.get("repair_kit", 0)) + 5],
			["Spawn goblin", func() -> void: _spawn_goblin(ahead.call())],
			["Spawn enemy", func() -> void: _spawn_enemy(false, ahead.call())],
			["Spawn boss", func() -> void: _spawn_enemy(true, ahead.call())],
			["Teleport Floor 1", func() -> void: _enter_floor(1)],
			["Teleport Floor 2", func() -> void: _enter_floor(2)],
			["Teleport Floor 3", func() -> void: _enter_floor(3)],
			["Time: noon", func() -> void: time_of_day = 0.5],
			["Time: midnight", func() -> void: time_of_day = 0.0],
			["Weather: clear", func() -> void: weather.force("clear")],
			["Weather: rain", func() -> void: weather.force("rain")],
			["Weather: storm", func() -> void: weather.force("storm")],
			["Weather: fog", func() -> void: weather.force("fog")],
		]
		for spec in acts:
			var b := Button.new()
			b.text = str(spec[0])
			b.custom_minimum_size = Vector2(200, 34)
			var cb: Callable = spec[1]
			b.pressed.connect(func() -> void:
				cb.call()
				_show_message("Creative: " + b.text))
			grid.add_child(b)
		ui_layer.add_child(creative_panel)
	creative_panel.visible = not creative_panel.visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if creative_panel.visible else Input.MOUSE_MODE_CAPTURED


func _open_settings() -> void:
	if not settings_screen:
		# Lane N3: seed rows with live values (a11y cfg + audio buses),
		# not defaults; a11y persists its own keys on every change.
		var values: Dictionary = a11y.to_dict() if a11y else {}
		values["render_chunks"] = render_chunks
		values["sim_distance"] = sim_distance
		values["leaves"] = "Fast" if WV.leaves_fast else "Fancy"
		values["particle_density"] = particle_density
		values["dev_creative"] = creative
		values["language"] = {"en": "English", "hi": "Hindi — हिन्दी",
			"ja": "Japanese — 日本語", "es": "Spanish — Español",
			"de": "German — Deutsch"}.get(dive_language, "English")
		if audio:
			for k in audio.volumes_dict():
				values[k] = audio.volumes_dict()[k]
		settings_screen = UiKitRef.make_settings_screen(values, {
			"back": func() -> void: _close_ui_screens(),
			"apply": func() -> void: _close_ui_screens(),
			"reset": func() -> void:
				if a11y:
					a11y.reset_defaults()
				_close_ui_screens(),
		})
		settings_screen.value_changed.connect(_on_setting_changed)
		if a11y:
			a11y.bind_settings_screen(settings_screen)
		ui_layer.add_child(settings_screen)
	settings_screen.visible = true
	if pause_screen:
		pause_screen.visible = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_focus_first_button(settings_screen)


func _on_setting_changed(id: String, value: Variant) -> void:
	if id == "dev_creative":
		_set_creative(bool(value))
		return
	if id == "language":
		dive_language = {"English": "en", "Hindi": "hi",
			"Japanese": "ja", "Spanish": "es", "German": "de"}.get(
			str(value).split(" ")[0], "en")
		var lcfg := ConfigFile.new()
		lcfg.set_value("settings", "language", dive_language)
		lcfg.save("user://language.cfg")
		_show_message("Language: " + str(value))
		return
	if not audio:
		return
	match id:
		"master": audio.set_bus_volume_linear("Master", float(value))
		"music": audio.set_bus_volume_linear("Music", float(value))
		"sfx": audio.set_bus_volume_linear("SFX", float(value))
		"ambient": audio.set_bus_volume_linear("Ambient", float(value))
		"ui": audio.set_bus_volume_linear("UI", float(value))
		"audio_preset": audio.set_mixer_preset(
			str(value).to_lower().replace(" ", "_"))
		"quality":
			auto_quality.set_preset(str(value).to_lower())
			_apply_quality_settings()
		# B3 perf settings: applied live + persisted to user://perf.cfg.
		"render_chunks":
			render_chunks = clampi(int(round(float(value))), 2, 5)
			_perf_manual = true
			_chunk_timer = 0.0
			_persist_perf()
		"sim_distance":
			sim_distance = clampf(float(value), 35.0, 140.0)
			_perf_manual = true
			_persist_perf()
		"leaves":
			WV.set_leaves_fast(str(value).to_lower() == "fast")
			_perf_manual = true
			_persist_perf()
		"particle_density":
			particle_density = clampf(float(value), 0.0, 1.0)
			_perf_manual = true
			_persist_perf()


func _persist_perf() -> void:
	perf_settings = {"render_chunks": render_chunks,
		"sim_distance": sim_distance, "leaves_fast": WV.leaves_fast,
		"particle_density": particle_density}
	PerfRef.save_settings(perf_settings)


func _toggle_quest_log() -> void:
	if quest_log_screen and quest_log_screen.visible:
		_close_ui_screens()
		return
	var entries: Array = quests.log_entries() if quests and quests.has_method("log_entries") else []
	if quest_log_screen:
		quest_log_screen.queue_free()
	quest_log_screen = UiKitRef.make_quest_log_screen(entries,
		{"back": func() -> void: _close_ui_screens()})
	ui_layer.add_child(quest_log_screen)
	quest_log_screen.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_focus_first_button(quest_log_screen)
	if audio:
		audio.play_ui("open")


## Lane T2 [Y]: faction standing, perks and choices written so far.
## Not tree-pausing (like inventory): _menu_open() blocks movement/aim.
func _toggle_standing() -> void:
	if standing_screen and standing_screen.visible:
		standing_screen.visible = false
		if game_state == "playing":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if not story:
		return
	if standing_screen:
		standing_screen.queue_free()
	standing_screen = story.make_standing_screen(
		{"back": func() -> void: _toggle_standing()})
	ui_layer.add_child(standing_screen)
	standing_screen.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_focus_first_button(standing_screen)
	if audio:
		audio.play_ui("open")


func _toggle_help() -> void:
	if help_screen and help_screen.visible:
		_close_ui_screens()
		return
	if not help_screen:
		help_screen = UiKitRef.make_help_screen([],
			{"back": func() -> void: _close_ui_screens()})
		ui_layer.add_child(help_screen)
	help_screen.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_focus_first_button(help_screen)


func _save_game() -> void:
	if dead:
		_show_message("You cannot save while dead — respawn first.")
		return
	# State shape lives in scripts/systems/save_codec.gd (BBSaveCodec);
	# subsystem dicts are resolved here, in the original order.
	inventory["hp_potion"] = hp_potions
	inventory["mp_potion"] = mp_potions
	var state := BBSaveCodecRef.build_state({
		"character": {"name": player_name,
			"class": str(_current_character().get("class", "Knight")),
			"appearance": appearance.duplicate()},
		"level": level, "xp": xp, "xp_next": xp_next,
		"time_of_day": time_of_day, "mp": mana,
		"hp_potions": hp_potions, "mp_potions": mp_potions,
		"gold": gold, "floor_num": floor_num, "hp": player_hp,
		"position": player.position,
		"inventory": inventory, "stats": stats,
		"quests": quests.to_dict() if quests else {},
		"story": story.to_dict() if story else {},
		"achievements": achievements.to_dict() if achievements and achievements.has_method("to_dict") else {},
		"weapon_tier": weapon_tier, "armor_tier": armor_tier,
		"menu_appraised": menu_appraised,
		"economy_state": economy_state,
		"calendar": calendar.to_dict() if calendar else {},
		"dive_appearance": dive_appearance, "dive_language": dive_language,
		"skill_tree": skill_tree.to_dict() if skill_tree else {},
		"skill_slots": skill_slots.to_dict() if skill_slots else {},
		"housing": housing.to_dict() if housing else {},
		"dungeon": dungeon.to_dict() if dungeon else {},
		"social": social.to_dict() if social else {},
		"traversal": traversal.to_dict() if traversal else {},
		"horse_energy": horse_energy, "pvp": pvp.to_dict() if pvp else {},
		"bosses_defeated": bosses_defeated,
		"rested_xp_mult": rested_xp_mult, "rested_until": rested_until,
		"elapsed": elapsed,
		"survival": survival.to_dict() if survival else {},
		"w2_state": w2_state,
		"party": party.to_dict() if party else {}})
	# B3 async IO: gzip compression + write on WorkerThreadPool,
	# F5 never hitches a frame. State snapshot is taken synchronously.
	var task_id := BBSaveSystemRef.save_game_async(1, state)
	var ok := task_id >= 0
	_show_message("Game saved (slot 1)." if ok else "Save failed.")
	if audio:
		audio.play_ui("quest_complete" if ok else "error")


func _bosses_defeated_saved() -> Dictionary:
	return BBSaveCodecRef.encode_bosses(bosses_defeated)


## Restore floor/portal state after load without teleporting: build the
## zone if needed, point portal_pos at its gate, honour defeated bosses.
## (Save position is restored separately by _load_game.)
func _restore_floor_state(n: int) -> void:
	floor_num = maxi(1, n)
	if floor_num > 1:
		var zone := _build_floor_zone(floor_num)
		portal_pos = zone.portal_pos
		portal_open = bool(bosses_defeated.get(floor_num, false))
		_set_portal_visual(zone.portal_node, portal_open)
	else:
		portal_pos = Vector3(0, 0, -66)
		portal_open = bool(bosses_defeated.get(1, false))
		if portal_node:
			_set_portal_visual(portal_node, portal_open)
	_update_objective()


func _load_game() -> void:
	BBSaveSystemRef.drain_async()  # land any in-flight F5 before reading
	var load_res: Dictionary = BBSaveSystemRef.load_game(1)
	if not bool(load_res.get("ok", false)):
		_show_message("No save found in slot 1.")
		return
	var state: Dictionary = load_res.get("state", {})
	if state.is_empty():
		_show_message("No save found in slot 1.")
		return
	# Scalar decode (defaults, HP floor, clamps) lives in
	# scripts/systems/save_codec.gd; assignments stay at their
	# original points below so load ordering is unchanged.
	var scalars := BBSaveCodecRef.decode_scalars(state,
		{"level": level, "xp": xp, "gold": gold, "hp": player_hp})
	level = scalars.level
	xp = scalars.xp
	# Lane W1: floor + defeated bosses must survive save/load, or a
	# Floor 2/3 save reloads as Floor 1 with a sealed/wrong portal.
	bosses_defeated = BBSaveCodecRef.decode_bosses(
		state.get("bosses_defeated", {}))
	_restore_floor_state(scalars.floor)
	gold = scalars.gold
	# B1: a save written at 0 HP must not load as a walking corpse.
	player_hp = scalars.hp
	dead = false
	_respawning = false
	_fall_death_done = false
	_reset_transient_state()
	if death_screen:
		death_screen.visible = false
	xp_next = scalars.xp_next
	time_of_day = scalars.time_of_day
	mana = clampf(scalars.mp, 0.0, mana_max)
	if calendar:
		calendar.set_time_of_day(time_of_day)
	if quests:
		quests.set_time_of_day(time_of_day)
	# Character dict (legacy saves stored a bare int index).
	if state.get("character") is Dictionary:
		var ch: Dictionary = state.character
		if str(ch.get("name", "")) != "":
			player_name = str(ch.name)
		if ch.get("appearance") is Dictionary:
			for key in ch.appearance:
				appearance[key] = int(ch.appearance[key])
			_build_player()
	elif state.get("character") != null:
		appearance.character = int(state.character)
	# Inventory + potions (counts coerced, empties dropped).
	if state.get("inventory") is Dictionary:
		inventory.clear()
		for item_id in state.inventory:
			var count := int(state.inventory[item_id])
			if count > 0:
				inventory[str(item_id)] = count
	hp_potions = maxi(0, int(state.get("hp_potions",
		inventory.get("hp_potion", hp_potions))))
	mp_potions = maxi(0, int(state.get("mp_potions",
		inventory.get("mp_potion", mp_potions))))
	inventory["hp_potion"] = hp_potions
	inventory["mp_potion"] = mp_potions
	# Stats merge over live defaults (deaths/kills/etc. persist; new
	# stat keys added since the save keep their defaults).
	if state.get("stats") is Dictionary:
		for key in state.stats:
			stats[key] = state.stats[key]
		_playtime_base = float(stats.get("playtime_sec", 0.0))
	if achievements and state.get("achievements") is Dictionary:
		achievements.from_dict(state.achievements)
	var saved_pos: Variant = BBSaveCodecRef.decode_position(state)
	if saved_pos != null:
		player.position = saved_pos
	if calendar and state.has("calendar"):
		calendar.from_dict(state.calendar)
		if weather:
			weather.day = calendar.day_of_year()
	if state.has("dive_appearance"):
		dive_appearance = (state.dive_appearance as Dictionary).duplicate()
		for key in dive_appearance:
			appearance[key] = dive_appearance[key]
		_build_player()
	weapon_tier = scalars.weapon_tier
	if state.get("menu_appraised") is Dictionary:
		menu_appraised = (state.menu_appraised as Dictionary).duplicate()
	armor_tier = scalars.armor_tier
	if state.get("economy_state") is Dictionary:
		economy_state = BBEconomyDepthRef.ensure_state(
			(state.economy_state as Dictionary).duplicate(true))
		_economy_daily_tick()  # catch the market/stall up to today
	if skill_tree and state.has("skill_tree"):
		skill_tree.from_dict(state.skill_tree, level)
		skill_mods = skill_tree.modifiers()
	if skill_slots and state.has("skill_slots"):
		skill_slots.from_dict(state.skill_slots, level)
		slot_mods = skill_slots.modifiers()
	_apply_character_stats()
	if story and state.has("story"):
		story.from_dict(state.story)
	if quests and state.has("quests"):
		quests.from_dict(state.quests)
	if story and quests:
		quests.bind_story(story)  # re-refresh branch locks after load
		story.sync_pending_choices(quests)
	if housing and state.has("housing"):
		housing.from_dict(state.housing)
	if dungeon and state.has("dungeon"):
		dungeon.from_dict(state.dungeon)
		if bool((state.dungeon as Dictionary).get("active", false)):
			dungeon.restore_inside(dungeon.current_level)
			_spawn_dungeon_guards(dungeon.current_level)
	if social and state.has("social"):
		social.from_dict(state.social)
	if traversal and state.has("traversal"):
		traversal.from_dict(state.traversal)
	horse_energy = scalars.horse_energy
	if pvp and state.get("pvp") is Dictionary:
		pvp.from_dict(state.pvp)
		_refresh_cursor_visuals()
	rested_xp_mult = scalars.rested_xp_mult
	rested_until = elapsed + scalars.rested_left_sec
	if survival and state.get("survival") is Dictionary:
		survival.from_dict(state.survival)
	if state.get("w2_state") is Dictionary:
		w2_state = BBWeaponsArmourRef.ensure_state(
			(state.w2_state as Dictionary).duplicate(true))
		_w2_refresh()
	if party and state.get("party") is Dictionary:
		party.from_dict(state.party)
		for adv in adventurers:
			if party.is_companion(str(adv.name)):
				adv.label.text = "◆ %s\nLv%d · %s" % [adv.name,
					int(adv.level),
					BBPartyRef.role_of(str(adv.name)).capitalize()]
				adv.node.position = _formation_slot_pos(
					party.slot_of(str(adv.name)))
				adv["down_timer"] = 0.0
				if float(adv.hp) <= 0.0:
					adv.hp = float(adv.max_hp) * 0.5
			else:
				adv.label.text = "◆ %s\nLv%d" % [adv.name, int(adv.level)]
		_refresh_party_hud(true)
	_show_message("Save loaded — Level %d, %d gold." % [level, gold])
	_update_hud()


func _dodge_roll() -> void:
	if game_state != "playing" or dodge_timer > 0.0 or stamina < 15.0:
		return
	if not CombatFXRef.dodge_can_cancel(attack_timer):
		return
	attack_timer = 0.0  # cancel recovery, never the swing itself
	_train_skill("dodge")  # V1: acrobatics/shield footwork
	stamina -= 15.0
	stamina_regen_delay = 0.8
	dodge_timer = 0.42
	_dodge_ghost_timer = 0.0
	# Roll where the player is steering, not only where they face.
	var steer := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): steer.y -= 1
	if Input.is_key_pressed(KEY_S): steer.y += 1
	if Input.is_key_pressed(KEY_A): steer.x -= 1
	if Input.is_key_pressed(KEY_D): steer.x += 1
	if steer.length() > 0.1:
		var fwd := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
		var rgt := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
		dodge_dir = (rgt * steer.x - fwd * steer.y).normalized()
		player.rotation.y = atan2(dodge_dir.x, dodge_dir.z)
	else:
		dodge_dir = Vector3(sin(player.rotation.y), 0, cos(player.rotation.y))
	CombatFXRef.dodge_dust(self, player.position, dodge_dir)
	CombatFXRef.spawn_afterimage(self, player_model, Color(0.6, 0.85, 1.0), 0.35)
	if audio:
		audio.play_sfx("dash_slash", 1.3, -14.0)


## B1: SAO-style death shatter — flat glowing shards bursting outward
## and falling. Used for player/enemy/NPC/animal/companion deaths.
func _death_shards(pos: Vector3, color: Color) -> void:
	BBNodeFactoryRef.death_shards(self, pos, color)


func _burst(pos: Vector3, color: Color) -> void:
	BBNodeFactoryRef.burst(self, pos, color)


var _sfx_cache := {}


func _play_sfx(sfx_name: String, pitch := 1.0) -> void:
	# Path/volume resolution: scripts/systems/audio_helpers.gd.
	# The footstep variant draw happens only for footsteps (ternary
	# short-circuits), preserving the global RNG sequence.
	var path := BBAudioRef.sfx_path(sfx_name,
		randi_range(0, 4) if sfx_name == "footstep" else 0)
	if not _sfx_cache.has(path):
		_sfx_cache[path] = load(path)
	var stream: AudioStream = _sfx_cache[path]
	if not stream:
		return
	var player_node := AudioStreamPlayer.new()
	player_node.stream = stream
	player_node.volume_db = BBAudioRef.sfx_volume_db(sfx_name)
	player_node.pitch_scale = pitch * randf_range(0.94, 1.06)
	add_child(player_node)
	player_node.play()
	player_node.finished.connect(player_node.queue_free)


func _start_music() -> void:
	music_day = BBAudioRef.make_music_player(self,
		BBAudioRef.DAY_MUSIC_PATH)
	music_night = BBAudioRef.make_music_player(self,
		BBAudioRef.NIGHT_MUSIC_PATH)


func _build_stars() -> void:
	var star_mesh := SphereMesh.new()
	star_mesh.radius = 0.9
	star_mesh.height = 1.8
	# Perf round 3: stars are points at 300 m; 6x4 sphere was
	# 60 tris x 700 = 42k prims, drawn even at noon (alpha 0).
	star_mesh.radial_segments = 4
	star_mesh.rings = 2
	star_material = StandardMaterial3D.new()
	star_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_material.albedo_color = Color(1, 1, 1, 0)
	star_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	star_mesh.material = star_material
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = star_mesh
	multimesh.instance_count = 700
	for i in 700:
		var dir := Vector3(randf_range(-1, 1), randf_range(0.08, 1), randf_range(-1, 1)).normalized()
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * randf_range(0.5, 1.6)), dir * 300.0))
	var stars := MultiMeshInstance3D.new()
	stars.name = "Stars"
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stars.multimesh = multimesh
	add_child(stars)
	stars_node = stars


func _update_day_night(delta: float) -> void:
	# Full 24h cycle in 10 minutes.
	time_of_day = fmod(time_of_day + delta / 600.0, 1.0)
	var sun_angle := (time_of_day - 0.25) * TAU  # sunrise at 0.25
	var elevation := sin(sun_angle)
	# Day palettes (lane K): warm morning -> clean warm noon -> amber
	# dusk, instead of one flat noon grade all day.
	var elev01 := clampf(elevation, 0.0, 1.0)
	var dusk_f := clampf(1.0 - absf(elevation) * 3.2, 0.0, 1.0)
	var morning_f := clampf(1.0 - absf(time_of_day - 0.32) * 9.0, 0.0, 1.0) \
		* elev01
	_env_lightning_flash = maxf(0.0, _env_lightning_flash - delta * 3.2)
	if sun_light:
		sun_light.rotation_degrees = Vector3(-rad_to_deg(sun_angle), -35.0, 0)
		# White-glitch fix: fade sun energy with elevation; below ~5 deg
		# the 2-split shadow map degenerates into white moire stripes
		# (acne texels lit white-hot against dark dusk ambient).
		var sun_fade := smoothstep(0.015, 0.22, elevation)
		sun_light.light_energy = elev01 * 1.08 * sun_fade \
			* (1.0 - 0.38 * _env_storm_dark)
		var noon_col := Color(1.0, 0.91, 0.76)
		var morning_col := Color(1.0, 0.78, 0.55)
		var dusk_col := Color(1.0, 0.58, 0.34)
		sun_light.light_color = noon_col.lerp(morning_col, morning_f * 0.8) \
			.lerp(dusk_col, dusk_f * 0.85)
		sun_light.shadow_enabled = _quality_shadow_allowed \
			and elevation > 0.38  # grazing sun = grey acne stripes; shadows off
		sun_light.shadow_opacity = 0.75 * smoothstep(0.38, 0.55, elevation)  # fade acne-prone grazing shadows
	if moon_light:
		moon_light.rotation_degrees = Vector3(-rad_to_deg(sun_angle) + 180.0, 145.0, 0)
		moon_light.light_energy = clampf(-elevation, 0.0, 1.0) * 0.42 \
			* (0.25 + 0.75 * _env_moonlight)
	var day := clampf(elevation * 2.2 + 0.25, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(elevation) * 3.5, 0.0, 1.0)
	if sky_material:
		sky_material.sky_top_color = BBPaletteRef.SKY_TOP_NIGHT.lerp(BBPaletteRef.SKY_TOP_DAY, day)
		sky_material.sky_horizon_color = BBPaletteRef.SKY_HORIZON_NIGHT.lerp(BBPaletteRef.SKY_HORIZON_DAY, day).lerp(BBPaletteRef.SKY_HORIZON_DUSK, dusk * 0.75)
		sky_material.ground_bottom_color = BBPaletteRef.GROUND_BOTTOM_NIGHT.lerp(BBPaletteRef.GROUND_BOTTOM_DAY, day)  # Reel3 cloud-sea haze
		sky_material.ground_horizon_color = sky_material.sky_horizon_color
	if environment_ref:
		environment_ref.ambient_light_energy = lerpf(BBPaletteRef.AMBIENT_ENERGY_NIGHT, BBPaletteRef.AMBIENT_ENERGY_DAY, day) \
			* (1.0 - 0.22 * _env_storm_dark) + _env_lightning_flash * 0.55
		environment_ref.ambient_light_color = BBPaletteRef.AMBIENT_NIGHT.lerp(BBPaletteRef.AMBIENT_DAY, day).lerp(BBPaletteRef.AMBIENT_DUSK, dusk * 0.45)
		# Fog follows the horizon, but never below the night floor:
		# near-black fog turned distant islands into black cutouts.
		environment_ref.fog_light_color = (sky_material.sky_horizon_color if sky_material else BBPaletteRef.SKY_HORIZON_DAY).lerp(BBPaletteRef.FOG_NIGHT, (1.0 - day) * 0.55)
	if star_material:
		star_material.albedo_color.a = clampf(-elevation * 2.5, 0.0, 0.95)
		if stars_node:
			var stars_visible := star_material.albedo_color.a > 0.01
			if stars_node.visible != stars_visible:
				stars_node.visible = stars_visible
	if moon_node:
		# ElementsFx phase moon is the one moon now; main disc stays off.
		moon_node.visible = false
	if music_day and music_night:
		var music_db := BBAudioRef.music_volumes(elevation)
		music_day.volume_db = music_db.x
		music_night.volume_db = music_db.y


# ---- Magic powers + sword skill -------------------------------------------

func _emissive(color: Color, energy := 2.5) -> StandardMaterial3D:
	return BBNodeFactoryRef.emissive(color, energy)


func _vfx_particles(pos: Vector3, color: Color, texture_path: String,
		amount: int, velocity: float, lifetime: float, spread: float,
		direction: Vector3, gravity: Vector3, particle_scale: float) -> void:
	BBNodeFactoryRef.vfx_particles(self, pos, color, texture_path,
		amount, velocity, lifetime, spread, direction, gravity,
		particle_scale)


func _glow_sprite(parent: Node, pos: Vector3, color: Color,
		texture_path: String, size: float) -> Sprite3D:
	return BBNodeFactoryRef.glow_sprite(parent, pos, color, texture_path, size)


func _flash_light(pos: Vector3, color: Color, energy: float, range_m: float,
		ttl: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = range_m
	add_child(light)
	effects.append({"node": light, "ttl": ttl, "max_ttl": ttl, "grow": 0.0,
		"light_energy": energy})


func _try_cast(key: String, mana_cost: float, cooldown: float) -> bool:
	if game_state != "playing" or dead or won:
		return false
	if cooldowns[key] > 0.0:
		_show_message("%s is on cooldown (%.1fs)." % [SKILL_NAMES.get(key, key.capitalize()), cooldowns[key]])
		return false
	if mana < mana_cost:
		_show_message("Not enough mana!")
		return false
	mana -= mana_cost
	stats.casts = int(stats.get("casts", 0)) + 1
	cooldowns[key] = cooldown
	cast_timer = 0.5
	_update_bars()
	return true


# ---- Sword-skill aiming ---------------------------------------------------
# Hold RMB: first-person. 1/2/3/F select sword skill. Hold LMB + pull down
# to charge; release launches on the previewed arc (honest simulation:
# same origin, speed and gravity as the real projectile).



func _juice() -> Node3D:
	if spell_juice == null or not is_instance_valid(spell_juice):
		spell_juice = SpellJuiceRef.new()
		add_child(spell_juice)
	return spell_juice


## Beat 7 aftermath ticks: burning ground DoT, chill re-slow, spark zap.
func _update_spell_zones(delta: float) -> void:
	if spell_juice == null or not is_instance_valid(spell_juice):
		return
	for zone in spell_juice.zones():
		zone.tick -= delta
		if float(zone.tick) > 0.0:
			continue
		zone.tick = 0.5
		for enemy in enemies.duplicate():
			if enemy.get("dead", false):
				continue
			var d: Vector3 = enemy.node.position - zone.pos
			d.y = 0
			if d.length() > float(zone.radius):
				continue
			match str(zone.kind):
				"fire":
					var burn := 7.0 + level * 0.8
					enemy.hp -= burn
					enemy.bar_ghost_delay = 0.28
					enemy["last_player_hit"] = elapsed
					_damage_number(enemy.node.position + Vector3(0, 2.3, 0),
						burn, Color(1.0, 0.55, 0.18))
					_juice().hit_enemy(enemy.node, "fire")
					if enemy.hp <= 0.0:
						_kill_enemy(enemy, true)
				"frost":
					enemy.slow_timer = maxf(float(enemy.get("slow_timer", 0.0)), 1.2)
				"lightning":
					enemy.hp -= 4.0 + level * 0.5
					enemy.bar_ghost_delay = 0.28
					enemy["last_player_hit"] = elapsed
					if enemy.hp <= 0.0:
						_kill_enemy(enemy, true)


func _begin_charge() -> void:
	charging = true
	charge_pull = 0.0
	charge_power = 0.12
	_juice().begin_charge(selected_power, _launch_origin())  # beats 1+2
	_update_crosshair()


func _cancel_charge() -> void:
	charging = false
	charge_power = 0.0
	charge_pull = 0.0
	_juice().end_charge(false)
	_update_crosshair()


func _launch_origin() -> Vector3:
	var forward := _view_forward()
	var flat := Vector3(forward.x, 0, forward.z).normalized()
	return player.position + Vector3(0, 1.5, 0) + flat * 0.85


func _launch_velocity(power: float) -> Vector3:
	return _view_forward() * BBArcRef.launch_speed(power)


# Arc maths lives in scripts/systems/arc_math.gd (BBArc); these wrappers
# keep existing call sites/tests stable. _arc_points is a reused buffer:
# the aiming preview simulates every frame, so no per-frame Array alloc.
# Callers must consume points immediately, never retain them.
var _arc_points: Array = []


func _arc_position(origin: Vector3, vel: Vector3, time: float) -> Vector3:
	return BBArcRef.position_at(origin, vel, time)


func _arc_flight_time(origin: Vector3, vel: Vector3) -> float:
	return BBArcRef.flight_time(origin, vel, Terrain.ground_height)


func _simulate_arc(power: float) -> Dictionary:
	var origin := _launch_origin()
	var vel := _launch_velocity(power)
	var total := _arc_flight_time(origin, vel)
	var landing := BBArcRef.fill_points(origin, vel, total, _arc_points)
	return {"points": _arc_points, "landing": landing}


func _aoe_radius() -> float:
	return BBArcRef.base_aoe_radius(selected_power) \
		* _mod(BBArcRef.aoe_mod_key(selected_power))


func _ensure_traj_nodes() -> void:
	if not traj_dots.is_empty():
		return
	for i in 30:
		var dot := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.17
		mesh.height = 0.34
		mesh.radial_segments = 10
		mesh.rings = 6
		mesh.material = _emissive(Color(1.0, 0.82, 0.30), 3.2)
		dot.mesh = mesh
		dot.visible = false
		add_child(dot)
		traj_dots.append(dot)
	for spec in ["ring", "aoe"]:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.94
		torus.outer_radius = 1.0
		torus.rings = 48
		torus.ring_segments = 8
		torus.material = _emissive(Color(1.0, 0.85, 0.35) if spec == "ring"
			else Color(1.0, 0.45, 0.20, 0.9), 2.0)
		ring.mesh = torus
		ring.visible = false
		add_child(ring)
		if spec == "ring":
			traj_ring = ring
		else:
			traj_aoe_ring = ring
	traj_beam = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.16
	cyl.bottom_radius = 0.30
	cyl.height = 18.0
	cyl.radial_segments = 10
	cyl.material = _emissive(Color(0.75, 0.88, 1.0, 0.85), 2.6)
	traj_beam.mesh = cyl
	traj_beam.visible = false
	add_child(traj_beam)


func _update_trajectory() -> void:
	var show_flag: bool = aiming and game_state == "playing" and not map_open
	if not show_flag:
		for dot in traj_dots:
			dot.visible = false
		if traj_ring: traj_ring.visible = false
		if traj_aoe_ring: traj_aoe_ring.visible = false
		if traj_beam: traj_beam.visible = false
		return
	_ensure_traj_nodes()
	var power := charge_power if charging else 0.45
	var landing := Vector3.ZERO
	if selected_power == "dash":
		var flat := Vector3(_view_forward().x, 0, _view_forward().z).normalized()
		var dist := lerpf(6.0, 18.0, power)
		landing = player.position + flat * dist
		landing.y = Terrain.ground_height(landing.x, landing.z) + 0.3
		for i in traj_dots.size():
			var frac := float(i) / float(traj_dots.size() - 1)
			var dot: MeshInstance3D = traj_dots[i]
			dot.visible = true
			dot.position = player.position + Vector3(0, 0.55, 0) \
				+ flat * dist * frac
			dot.scale = Vector3.ONE * (1.4 if i == traj_dots.size() - 1 else 1.0)
	else:
		var sim := _simulate_arc(power)
		landing = sim.landing
		var pts: Array = sim.points
		for i in traj_dots.size():
			var dot: MeshInstance3D = traj_dots[i]
			var idx := int(float(i) / float(traj_dots.size() - 1)
				* float(pts.size() - 1))
			dot.visible = i > 2
			dot.position = pts[idx]
			var dot_dist: float = dot.position.distance_to(player.position)
			dot.scale = Vector3.ONE * clampf(dot_dist / 16.0, 0.4, 1.15) \
				* (1.35 if i == traj_dots.size() - 1 else 1.0)
	last_predicted = landing
	traj_ring.visible = true
	traj_ring.position = Vector3(landing.x, Terrain.ground_height(landing.x, landing.z, landing.y) + 0.32, landing.z)
	traj_ring.scale = Vector3(1.1, 1.0, 1.1)
	traj_aoe_ring.visible = true
	traj_aoe_ring.position = Vector3(landing.x, 0.30, landing.z)
	var aoe := _aoe_radius()
	traj_aoe_ring.scale = Vector3(aoe, 1.0, aoe)
	traj_beam.visible = selected_power == "lightning"
	if traj_beam.visible:
		traj_beam.position = Vector3(landing.x, 9.0, landing.z)


func _release_charge() -> void:
	var power := charge_power
	charging = false
	charge_power = 0.0
	charge_pull = 0.0
	crosshair_pulse = 7.0
	_juice().end_charge(true)  # core pops as it launches
	_launch_power(power)
	_update_crosshair()


func _launch_power(power: float) -> void:
	_face_aim()
	var sim := _simulate_arc(power)
	last_predicted = sim.landing
	match selected_power:
		"frost":
			if not _try_cast("frost", 30.0 * _mod("frost_mana_mult"), 5.0 * _mod("frost_cooldown_mult")):
				return
			_play_anim(player_anim, "Spellcast_Raise", 1.25)
			_play_sfx("frost_nova")
			_juice().cast_sound("frost")
			_spawn_arc_projectile("frost", power)
		"lightning":
			if not _try_cast("lightning", 35.0 * _mod("lightning_mana_mult"), 6.0 * _mod("lightning_cooldown_mult")):
				return
			_play_anim(player_anim, "Spellcast_Shoot", 1.4)
			_juice().cast_pop(_launch_origin(), "lightning")
			_juice().cast_sound("lightning")
			_strike_lightning_at(Vector3(sim.landing.x, 0, sim.landing.z))
		"dash":
			_dash_slash(lerpf(6.0, 18.0, power))
		_:
			if not _try_cast("fire", 20.0 * _mod("fire_mana_mult"), 1.2 * _mod("fire_cooldown_mult")):
				return
			_play_anim(player_anim, "Spellcast_Shoot", 1.3)
			_play_sfx("fireball_cast")
			_juice().cast_sound("fire")
			_spawn_arc_projectile("fire", power)


func _spawn_arc_projectile(kind: String, power: float) -> void:
	var node := Node3D.new()
	node.position = _launch_origin()
	add_child(node)
	var core_col := Color(1.0, 0.5, 0.12) if kind == "fire" \
		else Color(0.55, 0.85, 1.0)
	var core := _sphere(node, Vector3.ZERO, 0.34, core_col)
	core.material_override = _emissive(core_col, 3.5)
	_glow_sprite(node, Vector3.ZERO,
		Color(1.0, 0.6, 0.2, 0.95) if kind == "fire"
		else Color(0.6, 0.85, 1.0, 0.95),
		"res://assets/vfx/flame_01.png" if kind == "fire"
		else "res://assets/vfx/magic_01.png", 2.4)
	var light := OmniLight3D.new()
	light.light_color = core_col
	light.light_energy = 2.2
	light.omni_range = 9.0
	node.add_child(light)
	_juice().attach_trail(node, kind)
	node.scale = Vector3.ONE * 0.55  # core swell in flight (beat 2)
	projectiles.append({"node": node, "vel": _launch_velocity(power),
		"origin": node.position, "vel0": _launch_velocity(power), "age": 0.0,
		"ttl": 4.5, "target": {}, "gravity": true, "kind": kind})


func _cast_fireball() -> void:
	if not _try_cast("fire", 20.0 * _mod("fire_mana_mult"), 1.2 * _mod("fire_cooldown_mult")):
		return
	_play_anim(player_anim, "Spellcast_Shoot", 1.3)
	_play_sfx("fireball_cast")
	_juice().cast_sound("fire")
	_face_aim()
	var facing := _aim_direction()
	_juice().cast_pop(player.position + Vector3(0, 1.5, 0) + facing * 0.9, "fire")
	var node := Node3D.new()
	node.position = player.position + Vector3(0, 1.5, 0) + facing * 0.9
	add_child(node)
	var core := _sphere(node, Vector3.ZERO, 0.34, Color(1.0, 0.45, 0.1))
	core.material_override = _emissive(Color(1.0, 0.5, 0.12), 3.5)
	_glow_sprite(node, Vector3.ZERO, Color(1.0, 0.6, 0.2, 0.95),
		"res://assets/vfx/flame_01.png", 2.4)
	_glow_sprite(node, Vector3.ZERO, Color(1.0, 0.85, 0.4, 0.8),
		"res://assets/vfx/light_01.png", 3.2)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.2)
	light.light_energy = 2.2
	light.omni_range = 9.0
	node.add_child(light)
	_juice().attach_trail(node, "fire")  # beat 3 trail+ghosts
	node.scale = Vector3.ONE * 0.55
	# Converge on the crosshair point (locked enemy chest or aim ray point).
	var proj_vel: Vector3 = (aim_point - node.position).normalized() * 27.0
	projectiles.append({"node": node, "vel": proj_vel, "ttl": 2.4,
		"target": locked_target, "kind": "fire", "age": 0.0})
	crosshair_pulse = 7.0
	_show_message("Ember Blade!")


func _explode_fireball(pos: Vector3) -> void:
	_vfx_particles(pos, Color(1.0, 0.55, 0.15), "res://assets/vfx/flame_01.png",
		46, 7.5, 0.7, 180.0, Vector3.UP, Vector3(0, 3, 0), 1.1)
	_vfx_particles(pos, Color(1.0, 0.85, 0.4), "res://assets/vfx/spark_05.png",
		26, 10.0, 0.55, 180.0, Vector3.UP, Vector3(0, -6, 0), 0.6)
	_flash_light(pos, Color(1.0, 0.55, 0.2), 4.0, 14.0, 0.4)
	_play_sfx("fireball_impact")
	_juice().burst(pos, "fire")  # beat 4 flash+sparks+ring
	_juice().impact_sound("fire")  # beat 6 boom
	_juice().lingering(Vector3(pos.x, Terrain.ground_height(pos.x, pos.z, pos.y), pos.z), "fire", 3.8)  # beat 7 burning
	for enemy in enemies.duplicate():
		var d: Vector3 = enemy.node.position - pos
		d.y = 0
		if d.length() < 4.6 * _mod("fire_aoe_mult"):
			_damage_enemy(enemy, (45.0 + level * 5.0) * _mod("fire_damage_mult"),
				d.normalized() * 1.6, Color(1.0, 0.55, 0.15))


func _update_projectiles(delta: float) -> void:
	for proj in projectiles.duplicate():
		proj.ttl -= delta
		if not proj.get("gravity", false):
			proj["age"] = float(proj.get("age", 0.0)) + delta
		# Beat 2: core swells with overshoot just after launch.
		var swell_age: float = float(proj.get("age", 0.0))
		if swell_age < 0.30 and is_instance_valid(proj.node):
			var sf := swell_age / 0.30
			proj.node.scale = Vector3.ONE * (0.55 + 0.75 * sin(sf * PI * 0.72))
		if proj.get("gravity", false):
			# Catapult arc: analytic ballistic flight, exactly as previewed
			# (frame-rate independent, landing matches the preview ring).
			proj.age += delta
			var total := _arc_flight_time(proj.origin, proj.vel0)
			if proj.age >= total:
				proj.node.position = _arc_position(proj.origin, proj.vel0, total)
			else:
				proj.node.position = _arc_position(proj.origin, proj.vel0,
					proj.age)
			proj.vel = proj.vel0 + Vector3(0, -ARC_GRAVITY, 0) * proj.age
		elif proj.has("target") and not proj.target.is_empty() \
				and is_instance_valid(proj.target.node):
			# Gentle homing toward the locked target so quick casts connect.
			var want: Vector3 = (proj.target.node.position + Vector3(0, 1.2, 0)
				- proj.node.position).normalized() * 27.0
			proj.vel = proj.vel.lerp(want, 1.0 - exp(-3.2 * delta))
		if not proj.get("gravity", false):
			proj.node.position += proj.vel * delta
		var hit: bool = proj.ttl <= 0.0 or proj.node.position.y <= Terrain.ground_height(proj.node.position.x, proj.node.position.z, proj.node.position.y) + 0.31
		if not hit and not proj.get("gravity", false):
			for enemy in enemies:
				if proj.node.position.distance_to(
						enemy.node.position + Vector3(0, 1.1, 0)) < 1.25:
					hit = true
					break
		if hit:
			last_landing = proj.node.position
			if proj.get("kind", "fire") == "frost":
				_frost_nova_at(Vector3(proj.node.position.x, 0,
					proj.node.position.z))
			else:
				_explode_fireball(proj.node.position)
			projectiles.erase(proj)
			proj.node.queue_free()


func _cast_frost_nova() -> void:
	if not _try_cast("frost", 30.0 * _mod("frost_mana_mult"), 5.0 * _mod("frost_cooldown_mult")):
		return
	_play_anim(player_anim, "Spellcast_Raise", 1.25)
	_face_aim()
	_juice().cast_pop(player.position + Vector3(0, 1.5, 0), "frost")
	_juice().cast_sound("frost")
	_frost_nova_at(player.position)


func _frost_nova_at(centre: Vector3) -> void:
	_play_sfx("frost_nova")
	_play_sfx("frost_shatter", 0.92)
	var pos := centre + Vector3(0, 0.9, 0)
	_vfx_particles(pos, Color(0.55, 0.85, 1.0), "res://assets/vfx/magic_01.png",
		64, 11.0, 0.8, 12.0, Vector3.RIGHT, Vector3(0, -1, 0), 0.85)
	_vfx_particles(pos, Color(0.85, 0.95, 1.0), "res://assets/vfx/star_01.png",
		36, 8.0, 0.9, 180.0, Vector3.UP, Vector3(0, -4, 0), 0.5)
	# Expanding ice ring.
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.93
	torus.outer_radius = 1.0
	torus.rings = 48
	torus.ring_segments = 8
	torus.material = _emissive(Color(0.5, 0.85, 1.0), 2.2)
	ring.mesh = torus
	ring.position = centre + Vector3(0, 0.35, 0)
	add_child(ring)
	effects.append({"node": ring, "ttl": 0.65, "max_ttl": 0.65, "grow": 11.0})
	_flash_light(pos, Color(0.5, 0.8, 1.0), 3.0, 13.0, 0.45)
	_juice().burst(pos, "frost")
	_juice().impact_sound("frost")
	_juice().lingering(centre, "frost", 4.2)  # beat 7 chill aftermath
	for enemy in enemies.duplicate():
		var d: Vector3 = enemy.node.position - centre
		d.y = 0
		if d.length() < 7.5 * _mod("frost_aoe_mult"):
			enemy.slow_timer = 3.0 * _mod("frost_slow_mult")
			_damage_enemy(enemy, (26.0 + level * 4.0) * _mod("frost_damage_mult"),
				d.normalized() * 1.8, Color(0.55, 0.85, 1.0))
	_show_message("Glacial Arc! Enemies slowed.")


func _cast_lightning() -> void:
	# Strike the enemy under/near the crosshair (soft lock), not the nearest.
	var target: Dictionary = locked_target
	if target.is_empty():
		var forward := -camera.global_transform.basis.z.normalized()
		var best_angle := 0.55
		for enemy in enemies:
			var chest: Vector3 = enemy.node.position + Vector3(0, 1.35, 0)
			if chest.distance_to(player.position) > 42.0:
				continue
			var angle := forward.angle_to((chest - camera.global_position).normalized())
			if angle < best_angle:
				best_angle = angle
				target = enemy
	if target.is_empty():
		_show_message("No enemy under your crosshair — aim at one, then press 3!")
		return
	if not _try_cast("lightning", 35.0 * _mod("lightning_mana_mult"), 6.0 * _mod("lightning_cooldown_mult")):
		return
	_play_anim(player_anim, "Spellcast_Shoot", 1.4)
	_face_aim()
	_juice().cast_pop(player.position + Vector3(0, 1.5, 0), "lightning")
	_juice().cast_sound("lightning")
	_strike_lightning_at(target.node.position)


func _strike_lightning_at(base: Vector3) -> void:
	_play_sfx("lightning_strike")
	_play_sfx("lightning_zap", 1.05)
	# 7-step bolt (scripts/lightning_fx.gd): sharp-corner squiggle,
	# thick at bends / thin between, broad soft glow + narrower bright
	# glow + tapered forks/arcs/sparks + white-hot core, 4 variants
	# swapped every 2 frames, flash->thin->break->fade in ~0.25 s.
	# Self-animates and frees itself; damage/glow/particles below stay.
	var bolt := LightningFxRef.new()
	bolt.name = "StormEdgeBolt"
	add_child(bolt)
	bolt.strike(base + Vector3(randf_range(-1.5, 1.5), 22.0,
		randf_range(-1.5, 1.5)), base + Vector3(0, 0.4, 0),
		{"duration": 0.26, "base_width": 0.17, "auto_free": true})
	_glow_sprite(self, base + Vector3(0, 1.4, 0), Color(0.8, 0.9, 1.0, 0.95),
		"res://assets/vfx/flare_01.png", 6.0)
	_vfx_particles(base + Vector3(0, 1.0, 0), Color(0.7, 0.85, 1.0),
		"res://assets/vfx/spark_05.png", 42, 9.0, 0.6, 180.0, Vector3.UP,
		Vector3(0, -9, 0), 0.65)
	_flash_light(base + Vector3(0, 2.5, 0), Color(0.7, 0.85, 1.0), 5.0, 18.0, 0.35)
	_juice().burst(base + Vector3(0, 0.6, 0), "lightning", 1.15)
	_juice().impact_sound("lightning")
	_juice().lingering(base, "lightning", 3.2)  # beat 7 sparking aftermath
	for enemy in enemies.duplicate():
		var d: Vector3 = enemy.node.position - base
		d.y = 0
		if d.length() < 5.0 * _mod("lightning_aoe_mult"):
			_damage_enemy(enemy, (62.0 + level * 7.0) * _mod("lightning_damage_mult"), Vector3.ZERO,
				Color(0.75, 0.88, 1.0))
	_show_message("Storm Edge!")


func _dash_slash(power_dist := 0.0) -> void:
	if game_state != "playing" or dead or won:
		return
	if cooldowns.dash > 0.0:
		_show_message("Dash Slash on cooldown (%.1fs)." % cooldowns.dash)
		return
	if stamina < 25.0 * _mod("dash_stamina_mult"):
		_show_message("Not enough stamina for Dash Slash!")
		return
	if mana < 10.0 * _mod("dash_mana_mult"):
		_show_message("Not enough mana for Dash Slash!")
		return
	stamina -= 25.0 * _mod("dash_stamina_mult")
	mana -= 10.0 * _mod("dash_mana_mult")
	cooldowns.dash = 3.0 * _mod("dash_cooldown_mult")
	stamina_regen_delay = 0.8
	_face_aim()
	dash_dir = Vector3(_view_forward().x, 0, _view_forward().z).normalized() \
		if power_dist > 0.0 else _aim_direction()
	dash_timer = power_dist / (27.0 * _mod("dash_distance_mult")) if power_dist > 0.0 else 0.24 * _mod("dash_distance_mult")
	dash_hit.clear()
	attack_timer = 0.3
	_play_anim(player_anim, "2H_Melee_Attack_Spin", 1.6)
	_player_swipe(str(WEAPON_REGISTRY[clampi(appearance.weapon, 0, WEAPON_REGISTRY.size() - 1)].kind),
		str(WEAPON_REGISTRY[clampi(appearance.weapon, 0, WEAPON_REGISTRY.size() - 1)].name), 2, 0.5)
	_play_sfx("dash_slash")
	_juice().cast_pop(player.position + Vector3(0, 1.2, 0), "dash")
	_juice().cast_sound("dash")
	_juice().attach_trail(player, "dash", 0.55)  # beat 3 dash trail
	_vfx_particles(player.position + Vector3(0, 1.1, 0), Color(0.55, 0.85, 1.0),
		"res://assets/vfx/circle_05.png", 24, 4.5, 0.45, 180.0, Vector3.UP,
		Vector3.ZERO, 0.8)
	_show_message("Dash Slash!")
	_train_skill("sword_skill", {"kind": str(WEAPON_REGISTRY[clampi(appearance.weapon, 0, WEAPON_REGISTRY.size() - 1)].kind)})
	_update_bars()


func _update_effects(delta: float) -> void:
	for fx in effects.duplicate():
		fx.ttl -= delta
		if fx.grow > 0.0 and is_instance_valid(fx.node):
			var scale_now: float = 1.0 + (1.0 - fx.ttl / fx.max_ttl) * fx.grow
			fx.node.scale = Vector3(scale_now, 1.0, scale_now)
		if fx.has("light_energy") and is_instance_valid(fx.node):
			fx.node.light_energy = fx.light_energy * clampf(fx.ttl / fx.max_ttl, 0.0, 1.0)
		if fx.ttl <= 0.0:
			effects.erase(fx)
			if is_instance_valid(fx.node):
				fx.node.queue_free()


# ---- Lane U2: colour cursors, safe havens, NPC duels, crime, wardens ------
# Rules/state live in scripts/pvp_duels.gd; everything below is the world
# side: diamonds over heads, haven banners, duel/law panels, warden
# patrol+arrest, the Emberfall lockup. Original names throughout
# (haven, warden, lockup — no borrowed setting terms).

func _make_cursor_diamond(parent: Node, y: float) -> MeshInstance3D:
	return BBActorRef.make_cursor_diamond(parent, y)


func _set_diamond(diamond, cursor_name: String) -> void:
	BBActorRef.set_diamond(diamond, cursor_name)


func _set_npc_cursor(npc: Dictionary, cursor_name: String) -> void:
	npc.cursor = cursor_name
	_set_diamond(npc.get("diamond"), cursor_name)
	var label = npc.get("label")
	if label and is_instance_valid(label):
		var c: Color = BBPvpRef.cursor_color(cursor_name)
		c.a = label.modulate.a
		label.modulate = c


var _all_npcs_cache: Array = []
var _all_npcs_sizes := Vector3i(-1, -1, -1)


func _all_npcs() -> Array:
	# Cached concatenation: called per projectile per frame. The three
	# lists are append-only in main.gd, so a size change is a sound
	# invalidation key; a future same-size member swap must clear
	# _all_npcs_sizes. Callers must not mutate the returned array.
	var sizes := Vector3i(adventurers.size(), villagers.size(), guards.size())
	if sizes != _all_npcs_sizes:
		_all_npcs_sizes = sizes
		_all_npcs_cache = adventurers + villagers + guards
	return _all_npcs_cache


func _nearest_adventurer(max_dist: float,
		exclude_companions := false) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_dist
	for adv in adventurers:
		if float(adv.get("respawn", 0.0)) > 0.0:
			continue
		if exclude_companions and party \
				and party.is_companion(str(adv.name)):
			continue
		var d: float = player.position.distance_to(adv.node.position)
		if d < best_d:
			best_d = d
			best = adv
	return best


## Safe haven containing `pos`, or {}. Emberfall uses the existing safe
## ring; every other village/palace gets its own haven ward.
func _safe_zone_at(pos: Vector3) -> Dictionary:
	return BBWorldRef.safe_zone_at(pos, villages)


func _init_pvp() -> void:
	pvp = BBPvpRef.new()
	# Player diamond + HUD chip/banners.
	_player_diamond = _make_cursor_diamond(player, 2.30)
	_cursor_chip = _label(hud_layer, Vector2(16, 134), 14)
	_cursor_chip.add_theme_color_override("font_outline_color",
		Color(0.02, 0.03, 0.02, 0.95))
	_cursor_chip.add_theme_constant_override("outline_size", 5)
	_haven_banner = _label(hud_layer, Vector2(260, 150), 28)
	_haven_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_banner(_haven_banner)
	_haven_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_haven_banner.visible = false
	_duel_banner = _label(hud_layer, Vector2(260, 238), 40)
	_duel_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_banner(_duel_banner)
	_duel_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_duel_banner.visible = false
	_build_duel_panel()
	_build_law_panel()
	_build_lockup()
	# Two patrolling town wardens (palace guards register via _spawn_guard).
	_spawn_guard(Vector3(-6, 0, 30), "Warden Halloway",
		[Vector3(-6, 0, 30), Vector3(8, 0, 22), Vector3(10, 0, 2),
		Vector3(-10, 0, 4)])
	_spawn_guard(Vector3(9, 0, 12), "Warden Brisk",
		[Vector3(9, 0, 12), Vector3(-12, 0, 18), Vector3(-4, 0, 34),
		Vector3(12, 0, 28)])
	# Seed haven state silently (spawn is inside Emberfall; no banner spam
	# over the creator/dive screens — the chip carries it).
	var zone := _safe_zone_at(player.position)
	pvp.in_safe = not zone.is_empty()
	pvp.safe_name = str(zone.get("name", ""))
	_refresh_cursor_visuals()
	_layout_hud()
	_chat_system("Law: ◆ green is law-abiding · yellow = duel/caution · orange = criminal · red = killer. [U] duel an adventurer · [L] cursor & law.")


func _build_lockup() -> void:
	# Emberfall Lockup: a barred cell east of the plaza. Serving time here
	# (or paying the fine) restores a green cursor.
	var root := Node3D.new()
	root.position = LOCKUP_POS
	add_child(root)
	_box(root, Vector3(0, 0.1, 0), Vector3(5.4, 0.2, 4.4),
		Color(0.42, 0.40, 0.38))  # stone floor
	_box(root, Vector3(0, 1.7, -2.0), Vector3(5.4, 3.4, 0.35),
		Color(0.55, 0.50, 0.44))  # back wall
	_box(root, Vector3(-2.55, 1.7, 0), Vector3(0.35, 3.4, 4.4),
		Color(0.55, 0.50, 0.44))
	_box(root, Vector3(2.55, 1.7, 0), Vector3(0.35, 3.4, 4.4),
		Color(0.55, 0.50, 0.44))
	_box(root, Vector3(0, 3.55, 0), Vector3(5.8, 0.3, 4.8),
		Color(0.30, 0.22, 0.16))  # roof
	for i in 9:  # front bars
		_box(root, Vector3(-2.4 + i * 0.6, 1.7, 2.0),
			Vector3(0.09, 3.4, 0.09), Color(0.16, 0.16, 0.19))
	_box(root, Vector3(0, 3.3, 2.0), Vector3(5.4, 0.16, 0.16),
		Color(0.16, 0.16, 0.19))
	_box(root, Vector3(0, 0.35, 2.0), Vector3(5.4, 0.16, 0.16),
		Color(0.16, 0.16, 0.19))
	_box(root, Vector3(-1.6, 0.45, -1.2), Vector3(2.2, 0.5, 0.9),
		Color(0.45, 0.33, 0.20))  # bunk
	var sign := Label3D.new()
	sign.text = "EMBERFALL LOCKUP"
	sign.font_size = 52
	sign.pixel_size = 0.006
	sign.modulate = Color(1.0, 0.85, 0.45)
	sign.outline_size = 10
	sign.outline_modulate = Color(0, 0, 0, 0.9)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = Vector3(0, 4.15, 0)
	root.add_child(sign)
	colliders.append({"pos": LOCKUP_POS + Vector3(0, 0, -2.0), "radius": 2.6})
	colliders.append({"pos": LOCKUP_POS + Vector3(-2.55, 0, 0), "radius": 1.6})
	colliders.append({"pos": LOCKUP_POS + Vector3(2.55, 0, 0), "radius": 1.6})


func _pvp_button(parent: Node, pos: Vector2, size: Vector2,
		text: String) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = size
	b.text = text
	b.add_theme_font_size_override("font_size", 16)
	parent.add_child(b)
	return b


func _build_duel_panel() -> void:
	_duel_panel = _panel(ui_layer, Vector2(390, 170), Vector2(500, 380),
		Color(0.10, 0.08, 0.06, 0.94))
	_duel_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_duel_panel_title = _label(_duel_panel, Vector2(24, 16), 22)
	_duel_panel_title.size = Vector2(452, 34)
	var sub := _label(_duel_panel, Vector2(24, 52), 14)
	sub.size = Vector2(452, 44)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.text = "A consented duel never stains your cursor. Both diamonds turn yellow, a 3-2-1 count runs, then blades (and bows) decide it. A haven stops any duel at 1 HP."
	var y := 104.0
	for mode in BBPvpRef.MODES:
		var b := _pvp_button(_duel_panel, Vector2(24, y), Vector2(452, 58),
			"%s — %s" % [BBPvpRef.mode_label(mode),
			BBPvpRef.MODE_BLURBS[mode]])
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(_start_duel.bind(mode))
		y += 68.0
	var cancel := _pvp_button(_duel_panel, Vector2(24, y + 2),
		Vector2(452, 44), "Walk away")
	cancel.pressed.connect(_close_pvp_panels)
	_duel_panel.visible = false


func _build_law_panel() -> void:
	_law_panel = _panel(ui_layer, Vector2(390, 150), Vector2(500, 420),
		Color(0.10, 0.08, 0.06, 0.94))
	_law_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var title := _label(_law_panel, Vector2(24, 16), 22)
	title.text = "◆ Cursor & Law"
	_law_panel_body = _label(_law_panel, Vector2(24, 54), 15)
	_law_panel_body.size = Vector2(452, 236)
	_law_panel_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var pay := _pvp_button(_law_panel, Vector2(24, 300), Vector2(452, 44),
		"Pay the warden fine (restore green)")
	pay.pressed.connect(_pay_fine_pressed)
	var surrender := _pvp_button(_law_panel, Vector2(24, 352),
		Vector2(218, 44), "Surrender (lockup)")
	surrender.pressed.connect(_surrender_pressed)
	var close := _pvp_button(_law_panel, Vector2(258, 352),
		Vector2(218, 44), "Close [L]")
	close.pressed.connect(_close_pvp_panels)
	_law_panel.visible = false


func _refresh_law_panel() -> void:
	if not _law_panel_body or not pvp:
		return
	_law_panel_body.text = "%s\n\n◆ GREEN — law-abiding. Striking green outside a duel is a crime.\n◆ YELLOW — caution: a duel, or a haven ward stopped your swing.\n◆ ORANGE — criminal (%ds, fine %d gold). Wardens will arrest you in a haven.\n◆ RED — killer, or struck again while orange (%ds, fine %d gold). Wardens hunt you.\n\nRestore green: wait out the timer in the wilds, pay the fine, or serve %ds in the Emberfall Lockup. Striking an orange/red cursor is lawful.\n\nDuels: [U] near an adventurer — First-Strike, Half-Loss or Full-Loss, after a 3-2-1 count.\nRecord: %d offence(s), %d green kill(s), duels %dW-%dL." % [
		pvp.status_line(), int(BBPvpRef.ORANGE_SEC), BBPvpRef.ORANGE_FINE,
		int(BBPvpRef.RED_SEC), BBPvpRef.RED_FINE, int(BBPvpRef.JAIL_SEC),
		pvp.offences, pvp.kills_of_green, pvp.duels_won, pvp.duels_lost]


func _open_duel_panel(npc: Dictionary) -> void:
	if not pvp or npc.is_empty():
		return
	if pvp.jailed:
		_show_message("No duelling from the lockup.")
		return
	if pvp.duel_busy():
		_show_message("A duel is already under way.")
		return
	if party and party.is_companion(str(npc.name)):
		_show_message("%s is in your party — no duelling companions. Dismiss them [F2] first." % npc.name)
		return
	_duel_target = npc
	_duel_panel_title.text = "Challenge %s · Lv%d" % [npc.name,
		int(npc.get("level", 1))]
	_law_panel.visible = false
	_duel_panel.visible = true
	_layout_hud()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_play_sfx("ui_click")


func _duel_key() -> void:
	if _duel_panel and _duel_panel.visible:
		_close_pvp_panels()
		return
	var rival := _nearest_adventurer(BBPvpRef.DUEL_RANGE + 1.5, true)
	if rival.is_empty():
		_show_message("No adventurer close enough to challenge — stand by one and press [U].")
		return
	_open_duel_panel(rival)


func _toggle_law_panel() -> void:
	if _law_panel.visible:
		_close_pvp_panels()
		return
	_refresh_law_panel()
	_duel_panel.visible = false
	_law_panel.visible = true
	_layout_hud()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_play_sfx("ui_click")


func _close_pvp_panels() -> void:
	if _duel_panel:
		_duel_panel.visible = false
	if _law_panel:
		_law_panel.visible = false
	if game_state == "playing" and not dead:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _pay_fine_pressed() -> void:
	var res: Dictionary = pvp.pay_fine(gold)
	gold = int(res.gold)
	_show_message(str(res.msg))
	_chat_system(str(res.msg))
	if bool(res.ok):
		_play_sfx("loot_coin")
		_refresh_cursor_visuals()
		_update_hud()
	_refresh_law_panel()


func _surrender_pressed() -> void:
	if pvp.crime == "":
		_show_message("Your cursor is green — nothing to surrender for.")
		return
	_close_pvp_panels()
	_arrest_player("You surrender to the wardens.")


func _start_duel(mode: String) -> void:
	_close_pvp_panels()
	if _duel_target.is_empty() or float(_duel_target.get("respawn", 0.0)) > 0.0:
		_show_message("Your rival is in no state to duel.")
		return
	if player.position.distance_to(_duel_target.node.position) \
			> BBPvpRef.DUEL_RANGE + 2.5:
		_show_message("Too far — step closer to %s." % _duel_target.name)
		return
	var res: Dictionary = pvp.start_duel(mode, _duel_target, player_hp,
		player.position)
	_show_message(str(res.msg))
	if bool(res.ok):
		_set_npc_cursor(_duel_target, "yellow")
		_show_duel_banner("%s DUEL\nvs %s" % [
			BBPvpRef.mode_label(mode).to_upper(), _duel_target.name],
			BBPvpRef.cursor_color("yellow"))
		_chat_system("%s challenges %s to a %s duel!" % [player_name,
			_duel_target.name, BBPvpRef.mode_label(mode)])
		_play_sfx("levelup", 0.8)
		_refresh_cursor_visuals()


func _finish_duel(winner: String, reason: String) -> void:
	if not pvp or not pvp.duel_busy():
		return
	var opp: Dictionary = pvp.duel.get("opponent", {})
	var mode := str(pvp.duel.get("mode", ""))
	var events: Array = pvp.end_duel(winner, reason)
	if not opp.is_empty():
		_set_npc_cursor(opp, "green")
		if float(opp.get("respawn", 0.0)) <= 0.0:
			_play_anim(opp.anim, "Idle")
	if winner == "player":
		var prize: int = {"first_strike": 25, "half": 50,
			"full": 100}.get(mode, 25)
		gold += prize
		stats.gold_earned = int(stats.gold_earned) + prize
		_show_duel_banner("VICTORY!\n%s" % reason,
			BBPvpRef.cursor_color("green"))
		_chat_system("%s wins the %s duel vs %s (+%d gold)." % [
			player_name, BBPvpRef.mode_label(mode),
			str(opp.get("name", "rival")), prize])
		_play_sfx("victory")
		if not opp.is_empty():
			_spawn_xp_orbs(opp.node.position, 20)
	elif winner == "opponent":
		_show_duel_banner("DEFEAT\n%s" % reason,
			BBPvpRef.cursor_color("red"))
		_chat_system("%s loses the %s duel to %s." % [player_name,
			BBPvpRef.mode_label(mode), str(opp.get("name", "rival"))])
	else:
		_show_duel_banner("DUEL VOID\n%s" % reason, Color(0.9, 0.9, 0.9))
		_chat_system("The duel with %s is void: %s" % [
			str(opp.get("name", "rival")), reason])
	_refresh_cursor_visuals()
	_update_hud()
	events.clear()


## Player blade/bow lands on an NPC. Haven ward, duel rules and crime all
## resolve here; spells only ever target monsters, so they cannot stain
## a cursor (the duel panel says blades and bows decide duels).
func _hit_npc(npc: Dictionary, damage: float) -> void:
	if not pvp or float(npc.get("respawn", 0.0)) > 0.0:
		return
	if party and party.is_companion(str(npc.name)):
		_show_message("%s is in your party — your blade stays sheathed. [R] Switch instead." % npc.name)
		return
	var is_duel_opp: bool = pvp.duel_busy() \
		and pvp.duel.get("opponent", {}) == npc
	if is_duel_opp and not pvp.duel_active():
		_show_message("Wait for the count — %s is not ready!" % npc.name)
		return
	if pvp.in_safe and not is_duel_opp:
		# Haven ward: no HP lost, caution-yellow, no crime.
		_burst(npc.node.position + Vector3(0, 1.4, 0),
			BBPvpRef.cursor_color("yellow"))
		_play_sfx("hit_metal", 1.3)
		_show_message("The %s haven ward turns your blade — %s takes no harm. Challenge them with [U] instead." % [pvp.safe_name, npc.name])
		_pvp_events(pvp.warded_swing())
		_refresh_cursor_visuals()
		return
	var hp_before := float(npc.hp)
	var hp_after := maxf(0.0, hp_before - damage)  # B1: HP never negative
	if is_duel_opp:
		hp_after = BBPvpRef.clamp_duel_hp(str(pvp.duel.mode), hp_after,
			float(npc.max_hp), pvp.in_safe)
	npc.hp = hp_after
	_damage_number(npc.node.position + Vector3(0, 2.5, 0), damage,
		Color(1.0, 0.9, 0.45))
	_burst(npc.node.position + Vector3(0, 1.3, 0), Color(0.95, 0.8, 0.35))
	_play_anim(npc.anim, "Hit_A", 1.3)
	_play_sfx("hit_metal")
	if is_duel_opp:
		if BBPvpRef.duel_decided(str(pvp.duel.mode), hp_before, hp_after,
				float(npc.max_hp), pvp.in_safe):
			if hp_after <= 0.0:
				_kill_npc(npc, true)  # wild full-loss: consented, lawful
			_finish_duel("player", "%s yields the %s duel." % [npc.name,
				BBPvpRef.mode_label(str(pvp.duel.mode))])
		return
	# Unsanctioned: crime unless the victim's own cursor is orange/red.
	var victim_cursor := str(npc.get("cursor", "green"))
	if hp_after <= 0.0:
		_pvp_events(pvp.commit_crime("kill", str(npc.name), victim_cursor))
		_kill_npc(npc, false)
	else:
		_pvp_events(pvp.commit_crime("strike", str(npc.name),
			victim_cursor))
		if npc.kind == "adventurer":
			_show_message("%s: \"That was no duel, %s!\"" % [npc.name,
				player_name])
	_refresh_cursor_visuals()


func _kill_npc(npc: Dictionary, consented: bool) -> void:
	if float(npc.get("respawn", 0.0)) > 0.0:
		return  # B1: already dead; crime/shards/chat happen once
	npc.hp = 0.0
	npc.respawn = 60.0
	_play_anim(npc.anim, "Death_A")
	_death_shards(npc.node.position + Vector3(0, 1.1, 0),
		Color(0.75, 0.9, 1.0))
	if npc.has("label") and is_instance_valid(npc.label):
		npc.label.visible = false
	if npc.has("diamond") and is_instance_valid(npc.diamond):
		npc.diamond.visible = false
	# B1: the body used to vanish the same frame Death_A started, so
	# NPCs simply blinked out. Let the fall play, then hide until the
	# 60 s respawn revives them at home.
	var corpse: Node3D = npc.node
	get_tree().create_timer(1.6).timeout.connect(func() -> void:
		if is_instance_valid(corpse) and float(npc.get("respawn", 0.0)) > 0.0:
			corpse.visible = false)
	if not consented:
		_chat_system("%s has slain %s!" % [player_name, npc.name])


func _revive_npc(npc: Dictionary) -> void:
	npc.hp = float(npc.max_hp)
	npc.respawn = 0.0
	npc.node.position = npc.home
	npc.node.visible = true
	if npc.has("label") and is_instance_valid(npc.label):
		npc.label.visible = true
	if npc.has("diamond") and is_instance_valid(npc.diamond):
		npc.diamond.visible = true
	_death_shards(npc.home + Vector3(0, 1.1, 0), Color(0.7, 1.0, 0.8))
	_set_npc_cursor(npc, "green")
	_play_anim(npc.anim, "Idle")


func _update_duel_opponent(adv: Dictionary, delta: float) -> void:
	var node: Node3D = adv.node
	adv.attack_cd -= delta
	var to_player: Vector3 = player.position - node.position
	to_player.y = 0
	var dist := to_player.length()
	node.rotation.y = lerp_angle(node.rotation.y,
		atan2(to_player.x, to_player.z), 1.0 - exp(-8.0 * delta))
	if not pvp.duel_active():
		_play_anim(adv.anim, "Idle")  # counting down: hold position
		return
	if dist > 2.3:
		node.position += to_player.normalized() * 4.4 * delta
		node.position.y = Terrain.ground_height(node.position.x,
			node.position.z, node.position.y)
		_play_anim(adv.anim, "Running_A", 0.95)
	elif adv.attack_cd <= 0.0:
		adv.attack_cd = 1.15
		_play_anim(adv.anim, "1H_Melee_Attack_Slice_Diagonal", 1.3)
		_actor_swipe(node, Color(1.0, 0.75, 0.4, 0.9), 1.35, 0.34, 0.24)
		_hurt_player(5.0 + float(adv.get("level", 10)) * 0.65,
			to_player.normalized(), "duel")


func _update_guards(delta: float) -> void:
	for guard in guards:
		if float(guard.get("respawn", 0.0)) > 0.0:
			guard.respawn -= delta
			if guard.respawn <= 0.0:
				_revive_npc(guard)
			continue
		var node: Node3D = guard.node
		guard.attack_cd -= delta
		var dist: float = node.position.distance_to(player.position)
		var hunting: bool = pvp.crime != "" and not pvp.jailed \
			and game_state == "playing" and dist < 48.0
		var tick_delta := PerfRef.throttle_delta(guard, delta, dist,
			sim_distance, hunting or dist < 30.0)
		if tick_delta <= 0.0:
			continue
		if hunting:
			_set_npc_cursor(guard, "yellow")
			var to_player: Vector3 = player.position - node.position
			to_player.y = 0
			node.rotation.y = lerp_angle(node.rotation.y,
				atan2(to_player.x, to_player.z), 1.0 - exp(-8.0 * tick_delta))
			if dist > 2.1:
				node.position += to_player.normalized() * 5.0 * tick_delta
				node.position.y = Terrain.ground_height(node.position.x,
					node.position.z, node.position.y)
				_play_anim(guard.anim, "Running_A", 0.95)
			elif pvp.in_safe or player_hp < 35.0:
				_arrest_player("%s seizes you: \"The lockup, %s.\"" % [
					guard.name, player_name])
			elif guard.attack_cd <= 0.0:
				guard.attack_cd = 1.2
				_play_anim(guard.anim, "1H_Melee_Attack_Chop", 1.25)
				_actor_swipe(node, Color(0.85, 0.9, 1.0, 0.9), 1.4, 0.34, 0.24)
				_hurt_player(13.0, to_player.normalized(), "warden")
		else:
			if str(guard.cursor) != "green":
				_set_npc_cursor(guard, "green")
			var patrol: Array = guard.get("patrol", [])
			if patrol.is_empty() or dist > 130.0:
				continue
			var target: Vector3 = patrol[int(guard.wp) % patrol.size()]
			var to_target: Vector3 = target - node.position
			to_target.y = 0
			if to_target.length() < 0.8:
				guard.wp = int(guard.wp) + 1
				_play_anim(guard.anim, "Idle")
			else:
				node.position += to_target.normalized() * 2.2 * tick_delta
				node.position.y = Terrain.ground_height(node.position.x,
					node.position.z, node.position.y)
				node.rotation.y = lerp_angle(node.rotation.y,
					atan2(to_target.x, to_target.z),
					1.0 - exp(-6.0 * tick_delta))
				_play_anim(guard.anim, "Walking_A", 0.9)


func _arrest_player(reason: String) -> void:
	if pvp.jailed:
		return
	if pvp.duel_busy():
		_finish_duel("", "The wardens break it up.")
	_pvp_events(pvp.start_jail())
	player.position = LOCKUP_POS + Vector3(0.6, 0, -0.4)
	player.rotation.y = 0.0
	cam_yaw = 0.0
	knockback_vel = Vector3.ZERO
	_show_duel_banner("ARRESTED\n%s" % reason,
		BBPvpRef.cursor_color("orange"))
	_chat_system("%s is locked up in the Emberfall Lockup (%ds)." % [
		player_name, int(BBPvpRef.JAIL_SEC)])
	_play_sfx("hit_metal", 0.7)
	_refresh_cursor_visuals()


func _update_pvp(delta: float) -> void:
	if not pvp:
		return
	_ward_msg_cd = maxf(0.0, _ward_msg_cd - delta)
	# Haven membership + banner.
	var zone := _safe_zone_at(player.position)
	_pvp_events(pvp.set_safe(not zone.is_empty(),
		str(zone.get("name", ""))))
	# Duel leash: stray too far from the challenge ground and it voids.
	if pvp.duel_busy():
		var anchor: Vector3 = pvp.duel.get("anchor", player.position)
		if player.position.distance_to(anchor) > BBPvpRef.DUEL_LEASH:
			_finish_duel("", "You strayed from the duelling ground.")
	_pvp_events(pvp.tick(delta))
	_update_guards(delta)
	# Lockup confinement (basic): the cell holds you until release.
	if pvp.jailed:
		player.position.x = clampf(player.position.x,
			LOCKUP_POS.x - 2.0, LOCKUP_POS.x + 2.0)
		player.position.z = clampf(player.position.z,
			LOCKUP_POS.z - 1.5, LOCKUP_POS.z + 1.5)
	# Banner fades.
	if _haven_banner_timer > 0.0:
		_haven_banner_timer -= delta
		_haven_banner.modulate.a = clampf(_haven_banner_timer / 0.9,
			0.0, 1.0)
		if _haven_banner_timer <= 0.0:
			_haven_banner.visible = false
	if _duel_banner_timer > 0.0:
		_duel_banner_timer -= delta
		_duel_banner.modulate.a = clampf(_duel_banner_timer / 0.9,
			0.0, 1.0)
		if _duel_banner_timer <= 0.0:
			_duel_banner.visible = false
	# Diamonds bob gently so the colour reads at a glance.
	var bob := sin(elapsed * 2.6) * 0.06
	if _player_diamond and is_instance_valid(_player_diamond):
		_player_diamond.position.y = 2.30 + bob
		_player_diamond.rotation.y += delta * 1.8
	for npc in _all_npcs():
		var d = npc.get("diamond")
		if d and is_instance_valid(d) \
				and npc.node.position.distance_to(player.position) < 70.0:
			d.rotation.y += delta * 1.8
	_refresh_cursor_visuals()


func _pvp_events(events: Array) -> void:
	for ev in events:
		match str(ev.get("type", "")):
			"safe_enter":
				_show_haven_banner("SAFE HAVEN — %s\nNo HP can be lost here. Duels [U] · Law [L]" % str(ev.zone),
					BBPvpRef.cursor_color("green"))
				_play_sfx("levelup", 1.15)
			"safe_leave":
				_show_haven_banner("THE WILDS\nCursors can stain out here — green is protected by law, not by wards.",
					BBPvpRef.cursor_color("yellow"))
			"crime":
				var c := str(ev.cursor)
				_show_duel_banner("◆ %s CURSOR\nYou %s %s outside a duel. Clears in %ds, fine %d gold [L]." % [
					c.to_upper(),
					"slew" if str(ev.act) == "kill" else "struck",
					str(ev.victim), int(ev.timer), int(ev.fine)],
					BBPvpRef.cursor_color(c))
				_chat_system("%s's cursor turns %s!" % [player_name,
					c.to_upper()])
				_play_sfx("hurt", 0.7)
			"crime_cleared":
				_show_message("Your record clears — ◆ GREEN again.")
				_chat_system("%s's cursor is green again." % player_name)
				_play_sfx("levelup", 1.1)
			"warded":
				_show_message("Caution ◆ YELLOW — the haven ward stopped that swing.")
			"countdown":
				_show_duel_banner("%d" % int(ev.count),
					BBPvpRef.cursor_color("yellow"), 1.05)
				_play_sfx("ui_click", 1.2)
			"fight":
				_show_duel_banner("FIGHT!\n%s duel vs %s" % [
					BBPvpRef.mode_label(str(ev.mode)), str(ev.opponent)],
					BBPvpRef.cursor_color("yellow"), 1.6)
				_play_sfx("sword_swing", 1.2)
			"jailed":
				pass  # banner/chat handled by _arrest_player
			"jail_released":
				player.position = LOCKUP_POS + Vector3(0, 0, 4.2)
				_show_duel_banner("RELEASED\nDebt paid — ◆ GREEN again.",
					BBPvpRef.cursor_color("green"))
				_chat_system("%s walks free from the lockup, cursor green." % player_name)
				_play_sfx("levelup", 1.1)
	_refresh_cursor_visuals()


func _show_haven_banner(text: String, color: Color) -> void:
	if not _haven_banner:
		return
	if _duel_banner and _duel_banner.visible:
		return  # one banner at a time; the chip still shows the haven
	_haven_banner.text = text
	_haven_banner.add_theme_color_override("font_color", color)
	_haven_banner.visible = game_state == "playing"
	_haven_banner.modulate.a = 1.0
	_haven_banner_timer = 3.6


func _show_duel_banner(text: String, color: Color,
		seconds := 3.2) -> void:
	if not _duel_banner:
		return
	if _haven_banner:
		_haven_banner.visible = false
		_haven_banner_timer = 0.0
	_duel_banner.text = text
	_duel_banner.add_theme_color_override("font_color", color)
	_duel_banner.visible = game_state == "playing"
	_duel_banner.modulate.a = 1.0
	_duel_banner_timer = seconds


func _refresh_cursor_visuals() -> void:
	if not pvp:
		return
	var c = pvp.effective_cursor()
	if (not _player_diamond or not is_instance_valid(_player_diamond)) and player:
		_player_diamond = _make_cursor_diamond(player, 2.30)  # rebuild after _build_player
	_set_diamond(_player_diamond, c)
	if _cursor_chip:
		_cursor_chip.visible = game_state == "playing"
		var line = pvp.status_line()
		if _cursor_chip.text != line:
			_cursor_chip.text = line
		_cursor_chip.add_theme_color_override("font_color",
			BBPvpRef.cursor_color(c))



# ---- Lane V2: party / raid / Switch --------------------------------------
# Rules/state in scripts/party_raid.gd; this section owns companion
# bodies (the recruited town adventurers), enemy aggro targeting,
# the party HUD, raid strip and the [F2] party/raid panel.
# Keys: [E] recruit near an adventurer · [R] Switch (aggro swap) ·
# Shift+[R] party order · [F2] party/raid panel · [F4] form/disband raid.

func _init_party() -> void:
	party = BBPartyRef.new()
	_party_hud = _panel(hud_layer, Vector2(16, 180), Vector2(252, 40),
		Color(0.07, 0.06, 0.05, 0.78))
	_party_hud_title = _label(_party_hud, Vector2(10, 5), 12)
	_party_hud_title.size = Vector2(236, 18)
	_party_hud_title.clip_text = true
	_party_hud_title.add_theme_color_override("font_color",
		Color(1.0, 0.88, 0.45))
	_party_hud_rows = Control.new()
	_party_hud_rows.position = Vector2(0, 26)
	_party_hud_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_party_hud.add_child(_party_hud_rows)
	_party_hud.visible = false
	_raid_strip = _label(_party_hud, Vector2(10, 30), 11)
	_raid_strip.size = Vector2(236, 18)
	_raid_strip.clip_text = true
	_raid_strip.add_theme_color_override("font_color",
		Color(0.75, 0.90, 1.0))
	_raid_strip.add_theme_constant_override("outline_size", 5)
	_raid_strip.add_theme_color_override("font_outline_color",
		Color(0.02, 0.03, 0.02, 0.95))
	_raid_strip.visible = false
	_party_panel = _panel(ui_layer, Vector2(260, 70), Vector2(760, 580),
		Color(0.10, 0.08, 0.06, 0.96))
	_party_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_party_panel_content = Control.new()
	_party_panel_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	_party_panel_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_party_panel.add_child(_party_panel_content)
	_party_panel.visible = false
	_chat_system("Party: [E] recruit an adventurer (max %d companions) · [R] Switch aggro · Shift+[R] order · [F2] party/raid · [F4] raid." % BBPartyRef.MAX_COMPANIONS)
	_refresh_party_hud(true)
	_layout_hud()


func _companion_dict(name: String) -> Dictionary:
	for adv in adventurers:
		if str(adv.name) == name:
			return adv
	return {}


func _enemy_key(enemy: Dictionary) -> String:
	if not enemy.has("party_key"):
		enemy["party_key"] = "e%d" % enemy.node.get_instance_id()
	return str(enemy.party_key)


func _alive_party_ids() -> Array:
	var ids := ["player"]
	if party:
		for companion_name in party.companions:
			var adv := _companion_dict(str(companion_name))
			if not adv.is_empty() \
					and float(adv.get("down_timer", 0.0)) <= 0.0 \
					and float(adv.hp) > 0.0:
				ids.append(str(companion_name))
	return ids


## Companion dict holding this enemy's aggro, or {} for the leader.
## Seeds leader threat when a monster first aggros so Switch has a
## table to transfer; threat beyond the leash is ignored.
func _enemy_aggro_target(enemy: Dictionary, player_dist: float,
		aggro_range: float) -> Dictionary:
	if not party or party.companions.is_empty():
		enemy["aggro_id"] = "player"
		return {}
	var key := _enemy_key(enemy)
	if player_dist < aggro_range \
			and party.threat_of(key, "player") <= 0.0 \
			and party.top_threat(key, _alive_party_ids()) == "":
		party.add_threat(key, "player", 6.0, "leader")
	var top = party.top_threat(key, _alive_party_ids())
	if top == "" or top == "player":
		enemy["aggro_id"] = "player"
		return {}
	var adv := _companion_dict(top)
	if adv.is_empty() or adv.node.position.distance_to(
			enemy.node.position) > BBPartyRef.AGGRO_LEASH:
		enemy["aggro_id"] = "player"
		return {}
	enemy["aggro_id"] = top
	return adv


func _party_members_data() -> Array:
	var aggro_ids := {}
	for enemy in enemies:
		var aid := str(enemy.get("aggro_id", ""))
		if aid != "":
			aggro_ids[aid] = true
	var members := [{"name": player_name, "role": "leader",
		"level": level, "hp_frac": player_hp / maxf(1.0, player_max_hp),
		"mp_frac": mana / maxf(1.0, mana_max), "downed": dead,
		"leader": true, "aggro": aggro_ids.has("player")}]
	if party:
		for companion_name in party.companions:
			var adv := _companion_dict(str(companion_name))
			if adv.is_empty():
				continue
			members.append({"name": str(companion_name),
				"role": BBPartyRef.role_of(str(companion_name)),
				"level": int(adv.level),
				"hp_frac": float(adv.hp) / maxf(1.0, float(adv.max_hp)),
				"mp_frac": float(adv.get("mp", 100.0)) / 100.0,
				"downed": float(adv.get("down_timer", 0.0)) > 0.0,
				"down_left": float(adv.get("down_timer", 0.0)),
				"leader": false, "aggro": aggro_ids.has(str(name))})
	for peer_id in remote_players:
		members.append({"name": remote_players[peer_id].label.text.replace("\n", " "),
			"role": "support", "level": 1, "hp_frac": 1.0, "mp_frac": 1.0,
			"downed": false, "leader": false, "aggro": false})
	return members


func _refresh_party_hud(force := false) -> void:
	if not party or not _party_hud:
		return
	var members := _party_members_data()
	var show: bool = game_state == "playing" \
		and (not party.companions.is_empty() or not remote_players.is_empty())
	var sig := "%s|%s|%d|%d" % [str(show), party.order,
		int(ceilf(party.switch_cooldown_left())),
		1 if party.raid_active else 0]
	for m in members:
		sig += "|%s:%d:%d:%d:%d" % [m.name, int(float(m.hp_frac) * 50.0),
			int(float(m.mp_frac) * 20.0), 1 if m.aggro else 0,
			int(ceilf(float(m.get("down_left", 0.0))))]
	if sig == _party_hud_sig and not force:
		return
	_party_hud_sig = sig
	_party_hud.visible = show
	if party_frames_ui:
		party_frames_ui.visible = false  # custom compact frames own this
	if not show:
		if _raid_strip:
			_raid_strip.visible = false
		_layout_hud()
		return
	var cd = party.switch_cooldown_left()
	_party_hud_title.text = "PARTY A %d/%d · %s · [R]%s" % [
		members.size(), BBPartyRef.MAX_PARTY_MEMBERS,
		party.order.capitalize(),
		" %.0fs" % ceilf(cd) if cd > 0.0 else " READY"]
	for child in _party_hud_rows.get_children():
		child.queue_free()
	var y := 0.0
	for m in members:
		var role := str(m.role)
		var name_lbl := _label(_party_hud_rows, Vector2(8, y), 12)
		name_lbl.size = Vector2(160, 15)
		name_lbl.clip_text = true
		name_lbl.text = "%s %s Lv%d" % [BBPartyRef.role_glyph(role),
			m.name, int(m.level)]
		name_lbl.add_theme_color_override("font_color",
			BBPartyRef.role_color(role))
		var state_lbl := _label(_party_hud_rows, Vector2(172, y), 11)
		state_lbl.size = Vector2(64, 15)
		if bool(m.downed):
			state_lbl.text = "DOWN %.0fs" % ceilf(float(m.get("down_left", 0.0)))
			state_lbl.add_theme_color_override("font_color",
				Color(1.0, 0.35, 0.30))
		elif bool(m.aggro):
			state_lbl.text = "◉ AGGRO"
			state_lbl.add_theme_color_override("font_color",
				Color(1.0, 0.45, 0.35))
		else:
			state_lbl.text = "%d%%" % int(float(m.hp_frac) * 100.0)
			state_lbl.add_theme_color_override("font_color",
				Color(0.85, 0.88, 0.80))
		var hp_bg := ColorRect.new()
		hp_bg.position = Vector2(8, y + 16)
		hp_bg.size = Vector2(162, 6)
		hp_bg.color = Color(0.10, 0.10, 0.12, 0.9)
		hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_party_hud_rows.add_child(hp_bg)
		var hp_fill2 := ColorRect.new()
		hp_fill2.position = hp_bg.position
		hp_fill2.size = Vector2(162.0 * clampf(float(m.hp_frac), 0.0, 1.0), 6)
		hp_fill2.color = Color(0.90, 0.25, 0.20).lerp(
			Color(0.35, 0.85, 0.40), clampf(float(m.hp_frac), 0.0, 1.0))
		hp_fill2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_party_hud_rows.add_child(hp_fill2)
		var mp_fill2 := ColorRect.new()
		mp_fill2.position = Vector2(176, y + 17)
		mp_fill2.size = Vector2(52.0 * clampf(float(m.mp_frac), 0.0, 1.0), 5)
		mp_fill2.color = Color(0.30, 0.55, 1.0)
		mp_fill2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_party_hud_rows.add_child(mp_fill2)
		y += 28.0
	_party_hud.size = Vector2(252, 34.0 + y
		+ (22.0 if party.raid_active else 0.0))
	if _raid_strip:
		_raid_strip.position = Vector2(10, 30.0 + y)
	if _raid_strip:
		_raid_strip.visible = party.raid_active
		if party.raid_active:
			var parts: Array = []
			for frame in party.raid_frames(members):
				var alive := 0
				for fm in frame.members:
					if not bool(fm.downed):
						alive += 1
				parts.append("%s%d" % [frame.letter, alive])
			_raid_strip.text = "RAID %s · [F2]" % "·".join(parts)
	_layout_hud()


func _update_party_system(delta: float) -> void:
	if not party:
		return
	var in_combat := false
	for enemy in enemies:
		if enemy.node.position.distance_to(player.position) < 26.0 \
				and (float(enemy.hp) < float(enemy.max_hp)
				or str(enemy.get("aggro_id", "")) != ""):
			in_combat = true
			break
	party.tick(delta, in_combat)
	_party_hud_timer -= delta
	if _party_hud_timer <= 0.0:
		_party_hud_timer = 0.25
		_refresh_party_hud()
		if _party_panel and _party_panel.visible:
			_refresh_raid_columns()


func _recruit_adventurer(adv: Dictionary) -> bool:
	if not party or adv.is_empty():
		return false
	if float(adv.get("respawn", 0.0)) > 0.0:
		_show_message("%s is in no state to join a party." % adv.name)
		return false
	if pvp and pvp.duel_busy() and pvp.duel.get("opponent", {}) == adv:
		_show_message("Finish the duel with %s first." % adv.name)
		return false
	var dist: float = player.position.distance_to(adv.node.position)
	if dist > BBPartyRef.RECRUIT_RANGE:
		_show_message("%s is %.0fm away — get within %.0fm to recruit." % [
			adv.name, dist, BBPartyRef.RECRUIT_RANGE])
		return false
	var res: Dictionary = party.recruit(str(adv.name))
	_show_message(str(res.msg))
	if not bool(res.ok):
		_play_sfx("ui_click", 0.7)
		return false
	adv["down_timer"] = 0.0
	adv["heal_cd"] = 0.0
	adv["taunt_cd"] = 0.0
	if not adv.has("mp"):
		adv["mp"] = 100.0
	adv.label.text = "◆ %s\nLv%d · %s" % [adv.name, int(adv.level),
		BBPartyRef.role_of(str(adv.name)).capitalize()]
	_chat_system(str(res.msg))
	_chat_system("%s: \"%s\"" % [adv.name,
		str(BBPartyRef.roster_entry(str(adv.name)).get("blurb", ""))])
	_play_sfx("levelup", 1.05)
	_burst(adv.node.position + Vector3(0, 1.6, 0), Color(0.55, 0.95, 0.65))
	_refresh_party_hud(true)
	if _party_panel and _party_panel.visible:
		_refresh_party_panel()
	return true


func _dismiss_companion(name: String) -> bool:
	if not party:
		return false
	var res: Dictionary = party.dismiss(name)
	_show_message(str(res.msg))
	if not bool(res.ok):
		return false
	var adv := _companion_dict(name)
	if not adv.is_empty():
		adv.label.text = "◆ %s\nLv%d" % [name, int(adv.level)]
		adv.target = adv.home
		adv["down_timer"] = 0.0
		if float(adv.hp) <= 0.0:
			adv.hp = float(adv.max_hp) * 0.5
	_chat_system(str(res.msg))
	_refresh_party_hud(true)
	if _party_panel and _party_panel.visible:
		_refresh_party_panel()
	return true


func _party_panel_button(name: String) -> void:
	if party and party.is_companion(name):
		_dismiss_companion(name)
	else:
		_recruit_adventurer(_companion_dict(name))


func _toggle_party_panel() -> void:
	if not _party_panel:
		return
	if _party_panel.visible:
		_close_party_panel()
		return
	_refresh_party_panel()
	_party_panel.visible = true
	_layout_hud()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_play_sfx("ui_click")


func _close_party_panel() -> void:
	if _party_panel:
		_party_panel.visible = false
	if game_state == "playing" and not dead:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _toggle_raid() -> void:
	if not party:
		return
	var res: Dictionary = party.disband_raid() if party.raid_active \
		else party.form_raid()
	_show_message(str(res.msg))
	_chat_system(str(res.msg))
	_play_sfx("levelup", 0.9)
	_refresh_party_hud(true)
	if _party_panel and _party_panel.visible:
		_refresh_party_panel()


func _cycle_party_order() -> void:
	if not party:
		return
	var ord = party.cycle_order()
	_show_message("Party order: %s" % str(BBPartyRef.ORDER_LABELS[ord]))
	_chat_system("Party order — %s" % str(BBPartyRef.ORDER_LABELS[ord]))
	_play_sfx("ui_click", 1.15)
	_refresh_party_hud(true)
	if _party_panel and _party_panel.visible:
		_refresh_party_panel()


func _raid_column_text(frame: Dictionary) -> String:
	return BBHudRef.raid_column_text(frame)


func _refresh_raid_columns() -> void:
	if not party or _raid_col_labels.is_empty():
		return
	var frames = party.raid_frames(_party_members_data())
	for i in mini(frames.size(), _raid_col_labels.size()):
		(_raid_col_labels[i] as Label).text = _raid_column_text(frames[i])


func _refresh_party_panel() -> void:
	if not party or not _party_panel_content:
		return
	for child in _party_panel_content.get_children():
		child.queue_free()
	_raid_col_labels.clear()
	var title := _label(_party_panel_content, Vector2(24, 14), 24)
	title.text = "◆ Party & Raid"
	var status := _label(_party_panel_content, Vector2(24, 48), 15)
	status.size = Vector2(712, 24)
	status.text = "%s · Switch [R] · Order Shift+[R] · Raid [F4]" \
		% party.status_line()
	var y := 84.0
	for adv in adventurers:
		var nm := str(adv.name)
		var entry := BBPartyRef.roster_entry(nm)
		var role := BBPartyRef.role_of(nm)
		var dist: float = player.position.distance_to(adv.node.position)
		var row := _label(_party_panel_content, Vector2(24, y), 16)
		row.size = Vector2(500, 24)
		row.clip_text = true
		row.text = "%s %s · Lv%d · %s (%s) · HP %d/%d · %.0fm" % [
			BBPartyRef.role_glyph(role), nm, int(adv.level),
			str(entry.get("class_label", "")), role.capitalize(),
			int(float(adv.hp)), int(float(adv.max_hp)), dist]
		row.add_theme_color_override("font_color",
			BBPartyRef.role_color(role))
		var blurb := _label(_party_panel_content, Vector2(24, y + 23), 12)
		blurb.size = Vector2(500, 18)
		blurb.clip_text = true
		blurb.text = str(entry.get("blurb", ""))
		blurb.add_theme_color_override("font_color",
			Color(0.78, 0.76, 0.68))
		var b := _pvp_button(_party_panel_content, Vector2(548, y), Vector2(188, 40), "")
		if party.is_companion(nm):
			b.text = "Dismiss (slot %d)" % (party.slot_of(nm) + 1)
		elif party.party_full():
			b.text = "Party full (%d)" % BBPartyRef.MAX_COMPANIONS
			b.disabled = true
		elif dist > BBPartyRef.RECRUIT_RANGE:
			b.text = "Too far (%.0fm)" % dist
			b.disabled = true
		else:
			b.text = "Recruit"
		b.pressed.connect(_party_panel_button.bind(nm))
		y += 46.0
	var order_b := _pvp_button(_party_panel_content, Vector2(24, y + 6),
		Vector2(232, 42), "Order: %s" % party.order.capitalize())
	order_b.pressed.connect(_cycle_party_order)
	var raid_b := _pvp_button(_party_panel_content, Vector2(264, y + 6),
		Vector2(232, 42), "Disband raid [F4]" if party.raid_active
		else "Form raid [F4]")
	raid_b.pressed.connect(_toggle_raid)
	var close_b := _pvp_button(_party_panel_content, Vector2(504, y + 6),
		Vector2(232, 42), "Close [F2]")
	close_b.pressed.connect(_close_party_panel)
	var raid_title := _label(_party_panel_content, Vector2(24, y + 58), 17)
	raid_title.text = "Raid frames — %d parties, %d climbers" % [
		party.raid_party_count(), party.raid_member_count()] \
		if party.raid_active else "Raid frames — no raid formed ([F4] gathers parties A–H)"
	if party.raid_active:
		var frames = party.raid_frames(_party_members_data())
		for i in frames.size():
			var col := _label(_party_panel_content,
				Vector2(18 + i * 92, y + 86), 11)
			col.size = Vector2(90, 120)
			col.clip_text = true
			col.text = _raid_column_text(frames[i])
			col.add_theme_color_override("font_color",
				Color(0.88, 0.90, 0.84) if i > 0 else Color(1.0, 0.88, 0.45))
			_raid_col_labels.append(col)


## [R] Switch: nearest ready companion dashes to the leader's target,
## strikes it and takes its aggro (see party_raid.gd do_switch).
func _switch_key() -> void:
	if not party or party.companions.is_empty():
		_show_message("No party yet — recruit an adventurer with [E], then [R] Switch swaps aggro.")
		return
	if dead or game_state != "playing":
		return
	var target: Dictionary = {}
	if not locked_target.is_empty() and enemies.has(locked_target):
		target = locked_target
	else:
		var best_d := 28.0
		for enemy in enemies:
			var d: float = player.position.distance_to(enemy.node.position)
			if d < best_d:
				best_d = d
				target = enemy
	if target.is_empty():
		_show_message("Switch needs a monster in reach — get closer or lock on (hold RMB).")
		return
	var candidates: Array = []
	for companion_name in party.companions:
		var adv := _companion_dict(str(companion_name))
		if adv.is_empty():
			continue
		candidates.append({"name": str(companion_name),
			"dist": player.position.distance_to(adv.node.position),
			"hp_frac": float(adv.hp) / maxf(1.0, float(adv.max_hp)),
			"downed": float(adv.get("down_timer", 0.0)) > 0.0})
	var pick = party.pick_switch_companion(candidates)
	if pick == "":
		_show_message("No companion ready to Switch (cooldown %.0fs / hurt / too far)." \
			% ceilf(party.switch_cooldown_left()))
		_play_sfx("ui_click", 0.7)
		return
	var res: Dictionary = party.do_switch(_enemy_key(target), pick)
	if not bool(res.ok):
		_show_message(str(res.msg))
		return
	var adv := _companion_dict(pick)
	var entry := BBPartyRef.roster_entry(pick)
	var from_player: Vector3 = player.position - target.node.position
	from_player.y = 0.0
	if from_player.length() < 0.1:
		from_player = Vector3(0, 0, 1)
	adv.node.position = target.node.position \
		+ from_player.normalized() * 2.1
	adv.node.position.y = Terrain.ground_height(adv.node.position.x,
		adv.node.position.z, adv.node.position.y)
	var to_enemy: Vector3 = target.node.position - adv.node.position
	adv.node.rotation.y = atan2(to_enemy.x, to_enemy.z)
	_play_anim(adv.anim, "1H_Melee_Attack_Slice_Diagonal", 1.5)
	_actor_swipe(adv.node, Color(1.0, 0.85, 0.35, 0.95), 1.4, 0.4, 0.3)
	_burst(adv.node.position + Vector3(0, 1.5, 0), Color(1.0, 0.85, 0.35))
	_burst(target.node.position + Vector3(0, 1.5, 0), Color(1.0, 0.70, 0.25))
	_damage_enemy(target, randf_range(15.0, 23.0)
		* float(entry.get("dmg", 1.0)), to_enemy.normalized() * 0.5,
		Color(1.0, 0.85, 0.35), false, pick)
	stamina = minf(stamina_max, stamina + 20.0)
	_show_message(str(res.msg))
	_chat_system("%s calls SWITCH — %s takes the aggro!" % [player_name, pick])
	_play_sfx("sword_swing", 1.25)
	_refresh_party_hud(true)


func _hurt_companion(adv: Dictionary, amount: float,
		from_dir: Vector3) -> void:
	if float(adv.get("down_timer", 0.0)) > 0.0 or float(adv.hp) <= 0.0:
		return
	if pvp and pvp.in_safe:
		return  # haven ward covers the whole party
	var role := BBPartyRef.role_of(str(adv.name))
	var dealt := amount * (0.62 if role == "tank" else 0.9)
	adv.hp = float(adv.hp) - dealt
	adv.node.position += from_dir.normalized() * 0.35
	_damage_number(adv.node.position + Vector3(0, 2.5, 0), dealt,
		Color(1.0, 0.55, 0.45))
	_burst(adv.node.position + Vector3(0, 1.3, 0), Color(0.95, 0.4, 0.3))
	if float(adv.hp) <= 0.0:
		adv.hp = 0.0
		adv["down_timer"] = 18.0
		_play_anim(adv.anim, "Death_A")
		_death_shards(adv.node.position + Vector3(0, 1.1, 0),
			Color(0.95, 0.75, 0.6))
		if party:
			for key in party.threat:
				(party.threat[key] as Dictionary).erase(str(adv.name))
		_show_message("%s is DOWN — recovering in 18s. Cover them!" % adv.name)
		_chat_system("%s is down! The party fights on." % adv.name)
		_play_sfx("hurt", 0.7)
	else:
		_play_anim(adv.anim, "Hit_A", 1.3)
	_refresh_party_hud()


func _heal_party_member(member_id: String, amount: float) -> float:
	if member_id == "player":
		var before := player_hp
		player_hp = minf(player_max_hp, player_hp + amount)
		_burst(player.position + Vector3(0, 1.6, 0), Color(0.45, 0.95, 0.55))
		_damage_number(player.position + Vector3(0, 2.7, 0),
			player_hp - before, Color(0.45, 0.95, 0.55))
		_update_hud()
		return player_hp - before
	var adv := _companion_dict(member_id)
	if adv.is_empty() or float(adv.get("down_timer", 0.0)) > 0.0:
		return 0.0
	var before2 := float(adv.hp)
	adv.hp = minf(float(adv.max_hp), before2 + amount)
	_burst(adv.node.position + Vector3(0, 1.6, 0), Color(0.45, 0.95, 0.55))
	_damage_number(adv.node.position + Vector3(0, 2.5, 0),
		float(adv.hp) - before2, Color(0.45, 0.95, 0.55))
	_refresh_party_hud()
	return float(adv.hp) - before2


func _formation_slot_pos(slot: int) -> Vector3:
	return BBWorldRef.formation_slot_pos(slot, cam_yaw, player.position)


func _companion_move(adv: Dictionary, dest: Vector3, speed: float,
		delta: float, run_anim := "Running_A") -> float:
	var node: Node3D = adv.node
	var to_dest: Vector3 = dest - node.position
	to_dest.y = 0.0
	var dist := to_dest.length()
	if dist > 0.45:
		var step := minf(dist, speed * delta)
		node.position += to_dest.normalized() * step
		node.rotation.y = lerp_angle(node.rotation.y,
			atan2(to_dest.x, to_dest.z), 1.0 - exp(-8.0 * delta))
		_play_anim(adv.anim, run_anim if speed > 3.4 else "Walking_A", 1.0)
	else:
		_play_anim(adv.anim, "Idle")
	node.position.y = dungeon.floor_y_at(node.position) \
		if dungeon and dungeon.active else Terrain.ground_height(
		node.position.x, node.position.z, node.position.y)
	return dist


## Companion AI body: decision from party_raid.decide_ai, movement
## and strikes here. Follow formation / attack / heal / taunt /
## retreat / hold, with catch-up teleport so nobody is left behind.
func _update_companion(adv: Dictionary, delta: float) -> void:
	var node: Node3D = adv.node
	var nm := str(adv.name)
	var role := BBPartyRef.role_of(nm)
	var entry := BBPartyRef.roster_entry(nm)
	adv.attack_cd = maxf(0.0, float(adv.attack_cd) - delta)
	adv["heal_cd"] = maxf(0.0, float(adv.get("heal_cd", 0.0)) - delta)
	adv["taunt_cd"] = maxf(0.0, float(adv.get("taunt_cd", 0.0)) - delta)
	adv["mp"] = minf(100.0, float(adv.get("mp", 100.0)) + delta * 4.0)
	if float(adv.get("down_timer", 0.0)) > 0.0:
		adv["down_timer"] = float(adv.down_timer) - delta
		if float(adv.down_timer) <= 0.0:
			adv.hp = float(adv.max_hp) * 0.5
			node.position = _formation_slot_pos(party.slot_of(nm))
			_play_anim(adv.anim, "Idle")
			_show_message("%s is back on their feet!" % nm)
			_chat_system("%s recovers and rejoins the fight." % nm)
			_refresh_party_hud(true)
		return
	# Gentle mend out of combat / in a haven (not a combat heal).
	if float(adv.hp) < float(adv.max_hp) and (pvp and pvp.in_safe):
		adv.hp = minf(float(adv.max_hp), float(adv.hp) + 5.0 * delta)
	var dist_leader: float = node.position.distance_to(player.position)
	if dist_leader > BBPartyRef.FOLLOW_TELEPORT and party.order != "hold":
		node.position = _formation_slot_pos(party.slot_of(nm))
		dist_leader = node.position.distance_to(player.position)
	# Prey: leader's lock first, else nearest monster near the party.
	var prey: Dictionary = {}
	var prey_dist := -1.0
	if not locked_target.is_empty() and enemies.has(locked_target):
		prey = locked_target
		prey_dist = node.position.distance_to(prey.node.position)
	else:
		var leash := 34.0 if party.order == "attack" else 24.0
		var player_leash := 32.0 if party.order == "attack" else 18.0
		var best := leash
		for enemy in enemies:
			if enemy.node.position.distance_to(player.position) > player_leash:
				continue  # don't peel off to distant monsters on Follow
			var d: float = node.position.distance_to(enemy.node.position)
			if d < best:
				best = d
				prey = enemy
				prey_dist = d
	var enemy_on_leader := not prey.is_empty() \
		and str(prey.get("aggro_id", "")) == "player"
	# Lowest ally for the healer (leader included).
	var lowest_id := "player"
	var lowest_frac := player_hp / maxf(1.0, player_max_hp)
	for name2 in party.companions:
		var ally := _companion_dict(str(name2))
		if ally.is_empty() or float(ally.get("down_timer", 0.0)) > 0.0:
			continue
		var frac := float(ally.hp) / maxf(1.0, float(ally.max_hp))
		if frac < lowest_frac:
			lowest_frac = frac
			lowest_id = str(name2)
	var decision := BBPartyRef.decide_ai(
		{"role": role, "hp_frac": float(adv.hp) / maxf(1.0, float(adv.max_hp)),
			"downed": false},
		{"order": party.order, "enemy_dist": prey_dist,
			"dist_to_leader": dist_leader,
			"lowest_ally_frac": lowest_frac,
			"heal_ready": float(adv.heal_cd) <= 0.0
				and float(adv.mp) >= 18.0,
			"taunt_ready": float(adv.taunt_cd) <= 0.0,
			"enemy_on_leader": enemy_on_leader})
	var speed := float(entry.get("speed", 4.8))
	match str(decision.action):
		"heal":
			adv["heal_cd"] = BBPartyRef.HEAL_CD
			adv["mp"] = float(adv.mp) - 18.0
			var healed := _heal_party_member(lowest_id,
				float(entry.get("heal", 24.0))
				* (0.8 + float(adv.level) * 0.04))
			_play_anim(adv.anim, "Spellcast_Raise", 1.2)
			if party and not prey.is_empty():
				party.add_threat(_enemy_key(prey), nm, healed, role)
			if healed > 1.0:
				_chat_system("%s heals %s (+%d HP)." % [nm,
					player_name if lowest_id == "player" else lowest_id,
					int(healed)])
		"taunt":
			adv["taunt_cd"] = BBPartyRef.TAUNT_CD
			if party and not prey.is_empty():
				party.add_threat(_enemy_key(prey), nm, 90.0, role)
			_burst(node.position + Vector3(0, 1.8, 0),
				BBPartyRef.role_color("tank"))
			_play_anim(adv.anim, "1H_Melee_Attack_Chop", 0.9)
			_actor_swipe(node, Color(1.0, 0.8, 0.4, 0.9), 1.35, 0.34, 0.24)
			_chat_system("%s taunts the monster off %s!" % [nm, player_name])
			if not prey.is_empty():
				_companion_move(adv, prey.node.position, speed, delta)
		"attack":
			if prey.is_empty():
				_companion_move(adv,
					_formation_slot_pos(party.slot_of(nm)), speed, delta)
				return
			var reach := 7.5 if role == "healer" else 2.4
			var to_prey: Vector3 = prey.node.position - node.position
			to_prey.y = 0.0
			if prey_dist > reach:
				_companion_move(adv, prey.node.position,
					speed * (1.25 if dist_leader > 14.0 else 1.0), delta)
			else:
				node.rotation.y = lerp_angle(node.rotation.y,
					atan2(to_prey.x, to_prey.z), 1.0 - exp(-8.0 * delta))
				if float(adv.attack_cd) <= 0.0:
					adv.attack_cd = 1.15
					_play_anim(adv.anim,
						"Spellcast_Shoot" if role == "healer"
						else "1H_Melee_Attack_Slice_Diagonal", 1.3)
				if role != "healer":
					_actor_swipe(node, BBPartyRef.role_color(role), 1.35, 0.34, 0.24)
					_damage_enemy(prey, randf_range(9.0, 16.0)
						* float(entry.get("dmg", 1.0))
						* (0.8 + float(adv.level) * 0.035),
						to_prey.normalized() * 0.4,
						BBPartyRef.role_color(role), false, nm)
				elif float(adv.attack_cd) < 0.7:
					_play_anim(adv.anim, "Idle")
			node.position.y = dungeon.floor_y_at(node.position) \
				if dungeon and dungeon.active else Terrain.ground_height(
				node.position.x, node.position.z, node.position.y)
		"retreat":
			_companion_move(adv,
				_formation_slot_pos(party.slot_of(nm)),
				speed * 1.2, delta)
		"hold":
			_play_anim(adv.anim, "Idle")
			node.position.y = Terrain.ground_height(node.position.x,
				node.position.z, node.position.y)
		_:  # follow
			var slot_pos := _formation_slot_pos(party.slot_of(nm))
			var d_slot: float = node.position.distance_to(slot_pos)
			_companion_move(adv, slot_pos,
				speed * (1.45 if d_slot > 10.0 else 1.0), delta)
			if d_slot <= 0.6:
				node.rotation.y = lerp_angle(node.rotation.y,
					atan2(-sin(cam_yaw), -cos(cam_yaw)),
					1.0 - exp(-4.0 * delta))


func _build_moon() -> void:
	moon_node = Node3D.new()
	add_child(moon_node)
	var disc := _sphere(moon_node, Vector3.ZERO, 13.0, Color(0.92, 0.95, 1.0))
	disc.material_override = _emissive(Color(0.9, 0.94, 1.0), 1.6)
	# Craters: a few darker patches on the face.
	for crater in [Vector3(-5, 4, 15.5), Vector3(6, -3, 15.8), Vector3(1, 8, 15.2),
			Vector3(-8, -6, 14.8)]:
		var patch := _sphere(moon_node, crater, 3.2, Color(0.72, 0.78, 0.88))
		patch.material_override = _emissive(Color(0.7, 0.76, 0.87), 1.1)
	_glow_sprite(moon_node, Vector3.ZERO, Color(0.75, 0.85, 1.0, 0.55),
		"res://assets/vfx/light_01.png", 52.0)
