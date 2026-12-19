class_name AudioDirector
extends Node
## Bladebound audio director (Lane 4): buses, music crossfade layers,
## ambience, surface footsteps, UI/combat one-shots, spatial audio, bell.
##
## Coordinator usage:
##   var audio := AudioDirector.new(); add_child(audio)   # in _ready
##   audio.set_music_context("town")        # town|village|palace|boss|night|field|off
##   audio.set_ambience(day_factor, forest01, water_dist_m, rain01, indoor)
##   audio.play_footstep("grass", speed)    # grass|stone|wood|water|leaves|mud
##   audio.play_ui("click")                 # hover|click|open|close|error|quest_accept|quest_complete
##   audio.play_swing(weapon_weight01); audio.play_clank(heavy); audio.play_crit()
##   audio.play_spatial("bark_roar", pos)   # distance falloff + pan
##   audio.check_bell(time_of_day, bell_pos)  # call per frame; rings noon/midnight
##   audio.set_bus_volume_linear("Music", 0.8)  # settings sliders 0..1
## Missing files are skipped with one warning — never crash on absent audio.
##
## Captions (Lane N3, item 87): meaningful non-speech sounds emit
## subtitle_cue(speaker, text, priority); Accessibility.bind_audio()
## renders them when subtitles are on. Footsteps/swings never caption
## (spam); barks, bell, thunder, quest jingles and boss sting do.

signal subtitle_cue(speaker: String, text: String, priority: int)

const BUSES := ["Master", "Music", "SFX", "Ambient", "UI"]
const SFX_DIR := "res://assets/audio/sfx/"
const AMB_DIR := "res://assets/audio/ambience/"
const MUS_DIR := "res://assets/audio/music/"

## Music context -> loop file. Existing loops kept for field/night.
const MUSIC := {
	"field": MUS_DIR + "story_time.ogg",
	"town": MUS_DIR + "town_theme.ogg",
	"village": MUS_DIR + "village_inn.ogg",
	"palace": MUS_DIR + "palace_theme.ogg",
	"boss": MUS_DIR + "boss_battle.ogg",
	"night": MUS_DIR + "shrine_loop.ogg",
}
const AMBIENCE := {
	"birds": AMB_DIR + "amb_birds_day.ogg",
	"crickets": AMB_DIR + "amb_crickets_night.ogg",
	"wind": AMB_DIR + "amb_wind.ogg",
	"river": AMB_DIR + "amb_river.ogg",
	"rain": AMB_DIR + "amb_rain.ogg",
}
## name -> [paths...] variants, picked at random (no immediate repeat).
const SOUNDS := {
	"footstep_grass": [SFX_DIR + "footstep_grass_000.ogg", SFX_DIR + "footstep_grass_001.ogg",
		SFX_DIR + "footstep_grass_002.ogg", SFX_DIR + "footstep_grass_003.ogg",
		SFX_DIR + "footstep_grass_004.ogg"],
	"footstep_stone": [SFX_DIR + "footstep_stone_0.ogg", SFX_DIR + "footstep_stone_1.ogg"],
	"footstep_wood": [SFX_DIR + "footstep_wood_0.ogg", SFX_DIR + "footstep_wood_1.ogg",
		SFX_DIR + "footstep_wood_2.ogg"],
	"footstep_water": [SFX_DIR + "footstep_water_0.ogg", SFX_DIR + "footstep_water_1.ogg"],
	"footstep_leaves": [SFX_DIR + "footstep_leaves_0.ogg"],
	"footstep_mud": [SFX_DIR + "footstep_mud_0.ogg"],
	"ui_hover": [SFX_DIR + "ui_hover.ogg"],
	"ui_click": [SFX_DIR + "ui_click.ogg"],
	"ui_open": [SFX_DIR + "ui_open.ogg"],
	"ui_close": [SFX_DIR + "ui_close.ogg"],
	"ui_error": [SFX_DIR + "ui_error.ogg"],
	"ui_quest_accept": [SFX_DIR + "ui_quest_accept.ogg"],
	"ui_quest_complete": [SFX_DIR + "ui_quest_complete.ogg"],
	"swing_light": [SFX_DIR + "swing_light.ogg", "res://assets/audio/knife_slice.ogg"],
	"swing_medium": [SFX_DIR + "sword_swing.wav", SFX_DIR + "melee_swing.wav"],
	"swing_heavy": [SFX_DIR + "swing_heavy.ogg", SFX_DIR + "dash_slash.ogg"],
	"clank_light": [SFX_DIR + "clank_light.ogg", SFX_DIR + "impact_metal_medium_000.ogg"],
	"clank_heavy": [SFX_DIR + "clank_heavy.ogg", SFX_DIR + "impact_metal_heavy_000.ogg"],
	"crit": [SFX_DIR + "crit_sting.ogg"],
	"parry": [SFX_DIR + "parry_sting.ogg"],
	"block": [SFX_DIR + "clank_light.ogg"],
	"heal": [SFX_DIR + "heal_shimmer.ogg", SFX_DIR + "loot_potion.ogg"],
	"hurt": [SFX_DIR + "impact_punch_medium_000.ogg"],
	"bell": [SFX_DIR + "bell_toll.ogg"],
	"boss_intro": [SFX_DIR + "boss_intro_sting.ogg", SFX_DIR + "lightning_strike.ogg"],
	"bark_grunt": [SFX_DIR + "bark_grunt_0.ogg", SFX_DIR + "bark_grunt_1.ogg"],
	"bark_roar": [SFX_DIR + "bark_roar_0.ogg"],
	"bark_monster": [SFX_DIR + "bark_monster_0.ogg"],
	"bark_hurt": [SFX_DIR + "bark_hurt_0.ogg", SFX_DIR + "enemy_attack.wav"],
	"thunder": [SFX_DIR + "lightning_strike.ogg"],
	"levelup": [SFX_DIR + "jingle_levelup.ogg"],
	"victory": [SFX_DIR + "jingle_victory.ogg"],
	"door": ["res://assets/audio/door_open_1.ogg"],
	"coins": ["res://assets/audio/handle_coins.ogg", SFX_DIR + "loot_coin.ogg"],
}
const BASE_DB := {  # per-sound trim so callers don't juggle volumes
	"ui_hover": -20.0, "ui_click": -14.0, "ui_open": -13.0, "ui_close": -15.0,
	"ui_error": -13.0, "ui_quest_accept": -11.0, "ui_quest_complete": -10.0,
	"crit": -8.0, "parry": -8.0, "bell": -6.0, "boss_intro": -6.0,
	"heal": -12.0, "thunder": -7.0,
}

var _cache := {}
var _warned := {}
var _last_pick := {}
var _music_players: Array[AudioStreamPlayer] = []
var _music_active := 0
var music_context := "off"
var music_volume_db := -17.0
var _duck_db := 0.0
var _menu_duck := false
var _amb_players := {}      # name -> AudioStreamPlayer
var _amb_targets := {}      # name -> target volume_db
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx := 0
var _spatial_pool: Array[AudioStreamPlayer3D] = []
var _spatial_idx := 0
var _last_bell_slot := -1
var _rain_amount := 0.0

## sound_name -> [speaker, caption, priority]. Priority >= 2 interrupts
## the current caption (boss/bell); 1 queues ahead of ambience chatter.
const CAPTIONS := {
	"bark_grunt": ["Enemy", "[grunt]", 0],
	"bark_roar": ["Boss", "[roar]", 2],
	"bark_monster": ["Monster", "[snarl]", 1],
	"bark_hurt": ["Enemy", "[yelp of pain]", 0],
	"bell": ["Emberfall bell", "[bell tolls]", 2],
	"boss_intro": ["", "[ominous sting]", 2],
	"thunder": ["", "[thunder]", 1],
	"ui_quest_accept": ["", "[quest accepted]", 1],
	"ui_quest_complete": ["", "[quest complete]", 1],
	"levelup": ["", "[level up]", 1],
	"victory": ["", "[victory fanfare]", 2],
	"crit": ["", "[critical hit]", 0],
	"parry": ["", "[parry clang]", 0],
}
var captions_enabled := true  # Accessibility filters too; this is a hard off.


var _initialised := false


func _ready() -> void:
	_ensure_init()


func _ensure_init() -> void:
	if _initialised:
		return
	_initialised = true
	ensure_buses()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -60.0
		add_child(p)
		_music_players.append(p)
	for layer in AMBIENCE:
		var p := AudioStreamPlayer.new()
		p.bus = "Ambient"
		p.volume_db = -60.0
		var stream := _load_loop(AMBIENCE[layer])
		if stream:
			p.stream = stream
			add_child(p)
			p.play()
		_amb_players[layer] = p
		_amb_targets[layer] = -60.0
	for i in 16:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_pool.append(p)
	for i in 12:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 3.0
		p.max_distance = 60.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_spatial_pool.append(p)


func _process(delta: float) -> void:
	for layer in _amb_players:
		var p: AudioStreamPlayer = _amb_players[layer]
		if p.stream:
			p.volume_db = move_toward(p.volume_db, _amb_targets[layer], delta * 14.0)


# ----------------------------------------------------------------------- buses
static func ensure_buses() -> void:
	for bus_name in BUSES:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master" if bus_name != "Master" else "")


## Settings-slider API: linear 0..1 (0 = mute). Returns false for unknown bus.
func set_bus_volume_linear(bus_name: String, value: float) -> bool:
	ensure_buses()
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return false
	var v := clampf(value, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, v <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))
	return true


func get_bus_volume_linear(bus_name: String) -> float:
	ensure_buses()
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1 or AudioServer.is_bus_mute(idx):
		return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(idx)), 0.0, 1.0)


## Settings persistence (item 123): slider ids <-> buses, one dict.
const VOLUME_IDS := {"master": "Master", "music": "Music",
	"sfx": "SFX", "ambient": "Ambient"}


func volumes_dict() -> Dictionary:
	var out := {}
	for id in VOLUME_IDS:
		out[id] = get_bus_volume_linear(VOLUME_IDS[id])
	return out


## Apply a settings dict; unknown ids ignored. Returns applied count.
func apply_volumes(values: Dictionary) -> int:
	var n := 0
	for id in VOLUME_IDS:
		if values.has(id) and set_bus_volume_linear(
				VOLUME_IDS[id], float(values[id])):
			n += 1
	return n


func _emit_caption(sound_name: String, pos := Vector3.INF) -> void:
	if not captions_enabled or not CAPTIONS.has(sound_name):
		return
	var spec: Array = CAPTIONS[sound_name]
	var text := str(spec[1])
	# Distance qualifier from the active camera, when we have one:
	# "[distant roar]" reads very differently from a roar in your face.
	if pos != Vector3.INF and is_inside_tree():
		var cam := get_viewport().get_camera_3d()
		if cam:
			var d := cam.global_position.distance_to(pos)
			if d > 35.0:
				text = text.replace("[", "[distant ")
			elif d < 8.0:
				text = text.replace("[", "[close ")
	subtitle_cue.emit(str(spec[0]), text, int(spec[2]))


# ----------------------------------------------------------------------- music
## Crossfade to a context loop. "off" fades music out. Same context = no-op.
func set_music_context(context: String, fade_seconds := 2.5) -> void:
	_ensure_init()
	if context == music_context:
		return
	music_context = context
	var old := _music_players[_music_active]
	_music_active = 1 - _music_active
	var new := _music_players[_music_active]
	if context == "off" or not MUSIC.has(context):
		_fade_player(old, -60.0, fade_seconds, true)
		return
	var stream := _load_loop(MUSIC[context])
	if not stream:
		_fade_player(old, -60.0, fade_seconds, true)
		return
	new.stream = stream
	new.volume_db = -60.0
	new.play()
	_fade_player(new, _music_target_db(), fade_seconds, false)
	_fade_player(old, -60.0, fade_seconds, true)


func _music_target_db() -> float:
	return music_volume_db + _duck_db + (-9.0 if _menu_duck else 0.0)


func _refresh_music_volume(fade := 0.6) -> void:
	var p := _music_players[_music_active]
	if p.playing and music_context != "off":
		_fade_player(p, _music_target_db(), fade, false)


func _fade_player(p: AudioStreamPlayer, to_db: float, seconds: float,
		stop_after: bool) -> void:
	if not is_inside_tree():
		p.volume_db = to_db
		if stop_after and to_db <= -59.0:
			p.stop()
		return
	var tw := create_tween()
	tw.tween_property(p, "volume_db", to_db, maxf(seconds, 0.05))
	if stop_after:
		tw.tween_callback(p.stop)


## Duck music under dialogue/menus; set_menu_duck(true) while a panel is open.
func set_menu_duck(on: bool) -> void:
	_menu_duck = on
	_refresh_music_volume()


func duck_music(db: float, hold_seconds := 1.2) -> void:
	_duck_db = -absf(db)
	_refresh_music_volume(0.25)
	if is_inside_tree():
		get_tree().create_timer(hold_seconds).timeout.connect(
			func() -> void: _duck_db = 0.0; _refresh_music_volume(0.8))


# -------------------------------------------------------------------- ambience
## Context mixer. day_factor 0=night..1=day; forest01 density around player;
## water_dist metres to nearest river/lake (INF = none); rain01 weather;
## indoor mutes birds/crickets/wind, softens rain.
func set_ambience(day_factor: float, forest01 := 0.5, water_dist := INF,
		rain01 := 0.0, indoor := false) -> void:
	_ensure_init()
	var day := clampf(day_factor, 0.0, 1.0)
	_rain_amount = clampf(rain01, 0.0, 1.0)
	_amb_targets["birds"] = -60.0 if indoor else lerpf(-60.0, -24.0, day) \
		+ lerpf(-8.0, 0.0, clampf(forest01, 0.0, 1.0)) - _rain_amount * 14.0
	_amb_targets["crickets"] = -60.0 if indoor else lerpf(-23.0, -60.0, day) \
		- _rain_amount * 10.0
	_amb_targets["wind"] = -60.0 if indoor else -30.0 \
		+ lerpf(0.0, 6.0, clampf(forest01, 0.0, 1.0)) + _rain_amount * 5.0
	var water01 := clampf(1.0 - water_dist / 45.0, 0.0, 1.0)
	_amb_targets["river"] = lerpf(-60.0, -19.0, water01) - (10.0 if indoor else 0.0)
	_amb_targets["rain"] = lerpf(-60.0, -17.0 if not indoor else -26.0, _rain_amount)
	for layer in _amb_targets:
		_amb_targets[layer] = clampf(_amb_targets[layer], -60.0, -8.0)


## Weather hook (item 122): rain level + optional delayed thunderclap.
func set_weather(rain01: float, thunder_delay := -1.0) -> void:
	_rain_amount = clampf(rain01, 0.0, 1.0)
	_amb_targets["rain"] = clampf(lerpf(-60.0, -17.0, _rain_amount), -60.0, -8.0)
	if thunder_delay >= 0.0 and is_inside_tree():
		get_tree().create_timer(thunder_delay).timeout.connect(
			func() -> void: play_sfx("thunder", randf_range(0.7, 0.95)))


# -------------------------------------------------------------------- one-shots
func _load(path: String) -> AudioStream:
	if _cache.has(path):
		return _cache[path]
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = load(path)
	elif not _warned.has(path):
		_warned[path] = true
		push_warning("AudioDirector: missing audio file " + path)
	_cache[path] = stream
	return stream


func _load_loop(path: String) -> AudioStream:
	var stream := _load(path)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(stream as AudioStreamWAV).loop_end = int(stream.get_length() * 44100.0)
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	return stream


func _pick(sound_name: String) -> AudioStream:
	var paths: Array = SOUNDS.get(sound_name, [])
	if paths.is_empty():
		if not _warned.has(sound_name):
			_warned[sound_name] = true
			push_warning("AudioDirector: unknown sound " + sound_name)
		return null
	var idx := randi() % paths.size()
	if paths.size() > 1 and idx == int(_last_pick.get(sound_name, -1)):
		idx = (idx + 1) % paths.size()
	_last_pick[sound_name] = idx
	return _load(paths[idx])


func play_sfx(sound_name: String, pitch := 1.0, volume_db := 0.0) -> bool:
	_ensure_init()
	var stream := _pick(sound_name)
	if not stream:
		return false
	var p := _sfx_pool[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_pool.size()
	p.stream = stream
	p.bus = "UI" if sound_name.begins_with("ui_") else "SFX"
	p.volume_db = float(BASE_DB.get(sound_name, -11.0)) + volume_db
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	p.play()
	_emit_caption(sound_name)
	return true


func play_ui(kind: String) -> bool:
	return play_sfx("ui_" + kind)


## surface: grass|stone|wood|water|leaves|mud (unknown -> grass).
## speed in m/s scales volume/pitch; sprinting splashes louder.
func play_footstep(surface: String, speed := 6.8) -> bool:
	var key := "footstep_" + surface
	if not SOUNDS.has(key):
		key = "footstep_grass"
	var t := clampf(speed / 12.5, 0.3, 1.15)
	return play_sfx(key, lerpf(0.9, 1.12, t), lerpf(-19.0, -13.0, t) + 11.0)


## weight01: 0 dagger .. 1 greatsword/axe (pitch + layer choice).
func play_swing(weight01: float) -> bool:
	var w := clampf(weight01, 0.0, 1.0)
	var sfx_name := "swing_light" if w < 0.35 else ("swing_medium" if w < 0.7 else "swing_heavy")
	return play_sfx(sfx_name, lerpf(1.18, 0.82, w), lerpf(-3.0, 1.0, w))


func play_clank(heavy := false) -> bool:
	return play_sfx("clank_heavy" if heavy else "clank_light",
		randf_range(0.95, 1.1))


func play_crit() -> bool:
	duck_music(4.0, 0.5)
	return play_sfx("crit", randf_range(0.98, 1.06))


func play_parry() -> bool:
	return play_sfx("parry")


func play_block() -> bool:
	return play_clank(false)


## Spatial one-shot with inverse-distance falloff + stereo pan (item 124).
## max_distance_m: inaudible beyond this; volume_db added to base trim.
func play_spatial(sound_name: String, pos: Vector3, volume_db := 0.0,
		pitch := 1.0, max_distance_m := 60.0) -> bool:
	_ensure_init()
	var stream := _pick(sound_name)
	if not stream:
		return false
	var p := _spatial_pool[_spatial_idx]
	_spatial_idx = (_spatial_idx + 1) % _spatial_pool.size()
	p.stream = stream
	p.global_position = pos
	p.max_distance = max_distance_m
	p.volume_db = float(BASE_DB.get(sound_name, -8.0)) + volume_db
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	p.play()
	return true


## Villain/enemy bark at a position. kind: grunt|roar|monster|hurt.
func play_bark(kind: String, pos: Vector3) -> bool:
	var ok := play_spatial("bark_" + kind, pos, 2.0,
			randf_range(0.85, 1.0), 55.0)
	if ok:
		_emit_caption("bark_" + kind, pos)
	return ok


## Clock bell: rings at noon (0.5) and midnight (0.0) of time_of_day
## (0=midnight, 0.5=noon — matches main.gd). Call every frame; returns
## true on the frame it rings. tolls = strikes, spaced 1.6 s.
func check_bell(time_of_day: float, bell_pos: Vector3, tolls := 3) -> bool:
	var slot := -1
	if absf(time_of_day - 0.5) < 0.0012:
		slot = 1
	elif time_of_day < 0.0012 or time_of_day > 0.9988:
		slot = 0
	if slot == -1 or slot == _last_bell_slot:
		return false
	_last_bell_slot = slot
	ring_bell(bell_pos, tolls)
	return true


func ring_bell(bell_pos: Vector3, tolls := 3) -> void:
	_emit_caption("bell", bell_pos)  # once, not per toll
	for i in tolls:
		if i == 0:
			play_spatial("bell", bell_pos, 4.0, 1.0, 220.0)
		elif is_inside_tree():
			get_tree().create_timer(i * 1.6).timeout.connect(
				func() -> void: play_spatial("bell", bell_pos, 4.0, 1.0, 220.0))
