class_name BBConfig
extends RefCounted
## Game-wide constants extracted from main.gd (structure round, Dec 2026).
## Single source for world/chunk sizing, safe-zone + onboarding anchors,
## creator options, HUD sizes, multiplayer port and SFX tables.
##
## Interface: read-only consts only -- no state, no functions, no scene
## access. New code: `const Cfg = preload("res://scripts/systems/game_config.gd")`
## then `Cfg.WORLD_RADIUS`. main.gd keeps same-name const aliases so
## existing call sites and tests (g.ANIMAL_DATA style) keep working;
## do not add new aliases, reference this module directly.
## Scale/camera numbers live in scripts/scale_config.gd, perf numbers
## in scripts/perf_core.gd -- do not duplicate them here.

# ---- World / chunks / floors -------------------------------------------
const WORLD_RADIUS := 85.0  # town island radius; open world streams beyond it
const CHUNK_SIZE := 40.0
const CHUNK_RADIUS := 3  # 7x7 chunks loaded around the player
const FLOOR_OFFSET := 700.0  # each floor zone sits this far apart on +X

# ---- Onboarding + safe zone ---------------------------------------------
const BLACKSMITH_POS := Vector3(15.5, 0, 19.5)
const SAFE_CENTER := Vector3(0, 0, 16)
const SAFE_RADIUS := 34.0
const SKILL_NAMES := {"fire": "Ember Blade", "frost": "Glacial Arc",
	"lightning": "Storm Edge", "dash": "Dash Slash"}

# ---- Character creator options ------------------------------------------
const CHARACTER_NAMES := ["Knight", "Rogue (Hooded)"]
const CHARACTER_PATHS := ["res://assets/characters/Knight.glb",
	"res://assets/characters/Rogue_Hooded.glb"]
const WEAPON_NAMES := [["1H Sword", "2H Sword", "Sword + Shield"],
	["Knife", "Dual Knives", "Crossbow"]]
const ATTACK_ANIMS := ["1H_Melee_Attack_Chop", "1H_Melee_Attack_Slice_Diagonal",
	"1H_Melee_Attack_Slice_Horizontal"]

# ---- Town NPCs / shops ----------------------------------------------------
const LOCKUP_POS := Vector3(12, 0, -6)
const VILLAGER_NAMES := ["Bram Alder", "Sella Moss", "Corin Vale", "Tamsin Reed",
	"Hollis Fern", "Mira Quill", "Odo Bramble", "Fenna Lark", "Rurik Stone",
	"Alma Thistledown", "Joss Marrow", "Petra Wren"]
const SHOP_HOUSE_VENDORS := {"General Store": "general",
	"Blacksmith": "blacksmith", "Tavern": "inn"}

# ---- Multiplayer + HUD sizes (single source for _build_* / _layout_hud) --
const MP_PORT := 7777
const CHAT_W := 340.0
const CHAT_H := 118.0
const CHAT_IDLE_FADE := 6.0  # s without a message before dimming
const CHAT_IDLE_ALPHA := 1.0  # kit bg_alpha carries idle fade; double-dim washed chat white over bright ground  # panel modulate; kit also dims bg
const HOTBAR_PX := 54.0
const PLAYER_FRAME_SIZE := Vector2(280, 112)
const PARTY_W := 208.0
const QUEST_W := 216.0
const COMPASS_SIZE := Vector2(300, 30)

# ---- SFX tables (paths + per-name volume; _play_sfx in main.gd) ----------
const SFX_PATHS := {
	"fireball_cast": "res://assets/audio/sfx/fireball_cast.ogg",
	"fireball_impact": "res://assets/audio/sfx/fireball_impact.ogg",
	"frost_nova": "res://assets/audio/sfx/frost_nova.ogg",
	"frost_shatter": "res://assets/audio/sfx/frost_nova_shatter.ogg",
	"lightning_strike": "res://assets/audio/sfx/lightning_strike.ogg",
	"lightning_zap": "res://assets/audio/sfx/lightning_zap.ogg",
	"dash_slash": "res://assets/audio/sfx/dash_slash.ogg",
	"loot_coin": "res://assets/audio/sfx/loot_coin.ogg",
	"loot_gem": "res://assets/audio/sfx/loot_gem.ogg",
	"loot_potion": "res://assets/audio/sfx/loot_potion.ogg",
	"loot_drop": "res://assets/audio/sfx/loot_drop.ogg",
	"sword_swing": "res://assets/audio/sfx/sword_swing.wav",
	"melee_swing": "res://assets/audio/sfx/melee_swing.wav",
	"enemy_attack": "res://assets/audio/sfx/enemy_attack.wav",
	"hit_metal": "res://assets/audio/sfx/impact_metal_medium_000.ogg",
	"hurt": "res://assets/audio/sfx/impact_punch_medium_000.ogg",
	"levelup": "res://assets/audio/sfx/jingle_levelup.ogg",
	"victory": "res://assets/audio/sfx/jingle_victory.ogg",
	"ui_click": "res://assets/audio/metal_click.ogg",
	"door_open_1": "res://assets/audio/door_open_1.ogg",
}
const SFX_VOLUMES := {"hurt": -10.0, "ui_click": -12.0, "door_open_1": -10.0,
	"levelup": -8.0, "victory": -6.0, "hit_metal": -9.0, "enemy_attack": -14.0,
	"fireball_cast": -7.0, "fireball_impact": -5.0, "frost_nova": -6.0,
	"frost_shatter": -10.0, "lightning_strike": -4.0, "lightning_zap": -11.0,
	"dash_slash": -7.0, "loot_coin": -13.0, "loot_gem": -12.0,
	"loot_potion": -11.0, "loot_drop": -18.0}
const SFX_DEFAULT_VOLUME_DB := -11.0
const SFX_FOOTSTEP_VOLUME_DB := -17.0

# ---- Compass / bar tick tables (per-frame HUD: consts, never rebuilt) -----
const COMPASS_DIRS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
const COMPASS_ARROWS := ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"]
const COMPASS_OFFSETS := [-45, -30, -15, 0, 15, 30, 45]
const BAR_TICK_METAS := ["tick1", "tick2", "tick3", "tick4"]
