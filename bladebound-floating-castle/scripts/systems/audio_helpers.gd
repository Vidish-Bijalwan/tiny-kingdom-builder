class_name BBAudioHelpers
extends RefCounted
## SFX/music resolution helpers extracted from main.gd (structure
## round 2, Dec 2026). The stateful parts stay in main.gd: the
## stream cache, spawning one-shot AudioStreamPlayers, and the
## day/night music players themselves. This module only decides
## *which* stream, *how loud*, and builds the looping music player
## main used to construct twice inline. Volume/path tables stay in
## scripts/systems/game_config.gd (BBConfig) -- read, never copied.
##
## Interface:
##   BBAudioHelpers.sfx_path(name, footstep_variant) -> String
##       footstep_variant is the caller's randi_range(0, 4) draw,
##       taken only for "footstep" so the global RNG sequence is
##       exactly what it was before extraction
##   BBAudioHelpers.sfx_volume_db(name) -> float
##   BBAudioHelpers.music_volumes(elevation) -> Vector2
##       (day_db, night_db) crossfade for _update_day_night
##   BBAudioHelpers.make_music_player(parent, path)
##       looping, silent-start AudioStreamPlayer, added + playing
##   DAY_MUSIC_PATH / NIGHT_MUSIC_PATH

const Cfg = preload("res://scripts/systems/game_config.gd")

const DAY_MUSIC_PATH := "res://assets/audio/music/story_time.ogg"
const NIGHT_MUSIC_PATH := "res://assets/audio/music/shrine_loop.ogg"
const MUSIC_QUIET_DB := -60.0
const MUSIC_LOUD_DB := -18.0


static func sfx_path(sfx_name: String, footstep_variant: int) -> String:
	if sfx_name == "footstep":
		return "res://assets/audio/sfx/footstep_grass_%03d.ogg" \
			% footstep_variant
	if Cfg.SFX_PATHS.has(sfx_name):
		return Cfg.SFX_PATHS[sfx_name]
	if sfx_name.begins_with("res://"):
		return sfx_name
	return "res://assets/audio/%s.ogg" % sfx_name


static func sfx_volume_db(sfx_name: String) -> float:
	# Volume table is a const (BBConfig.SFX_VOLUMES): no dict alloc
	# per call.
	if sfx_name == "footstep":
		return Cfg.SFX_FOOTSTEP_VOLUME_DB
	return Cfg.SFX_VOLUMES.get(sfx_name, Cfg.SFX_DEFAULT_VOLUME_DB)


## Day/night music crossfade from sun elevation (sin of the sun
## angle, -1..1): full day track above the horizon, full night
## track well below it, linear-in-dB blend between.
static func music_volumes(elevation: float) -> Vector2:
	var night_mix := clampf(-elevation * 2.0 + 0.15, 0.0, 1.0)
	return Vector2(lerpf(MUSIC_LOUD_DB, MUSIC_QUIET_DB, night_mix),
		lerpf(MUSIC_QUIET_DB, MUSIC_LOUD_DB, night_mix))


## One looping music player, started silent; _update_day_night
## fades it in via music_volumes. Caller keeps the reference.
static func make_music_player(parent: Node,
		path: String) -> AudioStreamPlayer:
	var player_node := AudioStreamPlayer.new()
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	player_node.stream = stream
	player_node.volume_db = MUSIC_QUIET_DB
	parent.add_child(player_node)
	player_node.play()
	return player_node
