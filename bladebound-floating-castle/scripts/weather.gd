class_name BBWeather
extends RefCounted
## Bladebound weather + seasons (Lane 3, improvement items 103/104/122/155).
##
## State machine: clear -> cloudy -> rain -> storm, fog as a side state.
## No scene dependency except build_rain_particles(), which returns a
## budgeted GPUParticles3D the coordinator adds and parks above the player.
##
## Coordinator usage (in main._update_day_night, after its own sun/sky math):
##   var w := weather.update(delta, biome_name, floor_num, time_of_day)
##   sun_light.light_energy *= w.sun_mult
##   environment_ref.fog_density = w.fog_density   # if fog enabled there
##   environment_ref.fog_light_color = w.fog_color
##   rain_node.amount_ratio = w.rain_amount
##   rain_node.position = player.position + Vector3(0, 18, 0)
##   if w.lightning_flash > 0.0: flash ambient / sky by w.lightning_flash
##   if w.thunder_now: _play_sfx("lightning_strike", 0.8)  # asset exists
##
## Biome names match main.gd _biome_at(): grass|autumn|snow|arcane, plus
## settlement kinds town|farm|forest|mill|palace from VILLAGE_DATA.

signal weather_changed(from_state: String, to_state: String)
signal lightning_struck(distance_m: float)

const STATES: Array = ["clear", "cloudy", "rain", "fog", "storm"]

## Per-state target parameters. fog_density is for Environment volumetric/
## depth fog density scale used by the coordinator; visibility_m is a
## gameplay hint (enemy aggro / nameplate range scaling).
const PARAMS: Dictionary = {
	"clear": {"fog_density": 0.0015, "sun_mult": 1.0, "ambient_mult": 1.0,
		"rain_amount": 0.0, "particle_count": 0, "wind_speed": 1.5,
		"visibility_m": 420.0, "rain_db": -60.0, "wind_db": -34.0,
		"cloud_cover": 0.22, "fog_color": Color(0.62, 0.72, 0.85)},
	"cloudy": {"fog_density": 0.004, "sun_mult": 0.72, "ambient_mult": 0.92,
		"rain_amount": 0.0, "particle_count": 0, "wind_speed": 3.5,
		"visibility_m": 320.0, "rain_db": -60.0, "wind_db": -28.0,
		"cloud_cover": 0.62, "fog_color": Color(0.58, 0.63, 0.70)},
	"rain": {"fog_density": 0.009, "sun_mult": 0.48, "ambient_mult": 0.82,
		"rain_amount": 0.55, "particle_count": 600, "wind_speed": 5.5,
		"visibility_m": 190.0, "rain_db": -16.0, "wind_db": -24.0,
		"cloud_cover": 0.85, "fog_color": Color(0.50, 0.56, 0.64)},
	"fog": {"fog_density": 0.022, "sun_mult": 0.55, "ambient_mult": 0.95,
		"rain_amount": 0.0, "particle_count": 0, "wind_speed": 0.8,
		"visibility_m": 70.0, "rain_db": -60.0, "wind_db": -38.0,
		"cloud_cover": 0.45, "fog_color": Color(0.72, 0.76, 0.80)},
	"storm": {"fog_density": 0.013, "sun_mult": 0.34, "ambient_mult": 0.74,
		"rain_amount": 1.0, "particle_count": 1000, "wind_speed": 11.0,
		"visibility_m": 130.0, "rain_db": -9.0, "wind_db": -16.0,
		"cloud_cover": 1.0, "fog_color": Color(0.38, 0.42, 0.52)},
}

## Weighted next-state table (rows sum to 1). Storms build through rain and
## decay back through it; fog favours dawn/dusk via the bias in _pick_next.
const TRANSITIONS: Dictionary = {
	"clear": {"clear": 0.45, "cloudy": 0.40, "fog": 0.15},
	"cloudy": {"clear": 0.30, "cloudy": 0.25, "rain": 0.35, "fog": 0.10},
	"rain": {"cloudy": 0.35, "rain": 0.30, "storm": 0.20, "fog": 0.15},
	"fog": {"clear": 0.40, "cloudy": 0.40, "fog": 0.20},
	"storm": {"rain": 0.55, "cloudy": 0.25, "storm": 0.20},
}

## Seconds a state lasts before re-rolling (game seconds; a full day is 600s
## in main.gd, so weather turns over a few times per day).
const DURATION: Dictionary = {
	"clear": Vector2(150, 320), "cloudy": Vector2(110, 240),
	"rain": Vector2(90, 200), "fog": Vector2(70, 150),
	"storm": Vector2(60, 130),
}

const SEASONS: Array = ["spring", "summer", "autumn", "winter"]
const DAYS_PER_SEASON := 7

var current: String = "clear"
var _blend_from: String = "clear"
var _blend: float = 1.0  # 0..1 progress into `current` (20s crossfade)
var _timer: float = 180.0
var _rng := RandomNumberGenerator.new()
var wind_angle: float = 0.6  # radians; slowly veers
var _lightning_timer: float = 6.0
var _flash: float = 0.0
var _thunder_in: float = -1.0  # seconds until thunder sound; -1 = none
var _thunder_now: bool = false
var last_lightning_distance_m: float = 0.0
var last_thunder_delay_s: float = 0.0
var last_transition: Array = ["clear", "clear"]  # [from, to]; rainbow hook
var day: int = 1


func _init(seed_value: int = 0) -> void:
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	_timer = _roll_duration(current)


func force(state: String) -> void:
	if state in STATES and state != current:
		_set_state(state)


func _set_state(state: String) -> void:
	var from := current
	_blend_from = from
	last_transition = [from, state]
	current = state
	_blend = 0.0
	_timer = _roll_duration(state)
	if state == "storm":
		_lightning_timer = _rng.randf_range(1.5, 5.0)
	weather_changed.emit(from, state)


func _roll_duration(state: String) -> float:
	var range_v: Vector2 = DURATION[state]
	return _rng.randf_range(range_v.x, range_v.y)


func _pick_next(time_of_day: float, biome: String) -> String:
	var row: Dictionary = TRANSITIONS[current].duplicate()
	# Fog favours dawn/dusk and forest/mill biomes; storms avoid snow floors.
	var dawn_dusk := time_of_day < 0.32 or time_of_day > 0.68
	if row.has("fog"):
		row.fog = float(row.fog) * (2.2 if dawn_dusk else 0.5)
		if biome in ["forest", "mill"]:
			row.fog = float(row.fog) * 1.6
	if biome == "snow" and row.has("storm"):
		row.storm = float(row.storm) * 0.3
	var total := 0.0
	for key in row:
		total += float(row[key])
	var roll := _rng.randf() * total
	for key in row:
		roll -= float(row[key])
		if roll <= 0.0:
			return key
	return current


## Advance the machine; returns blended parameters for the coordinator.
func update(delta: float, biome: String = "grass", floor_num: int = 1,
		time_of_day: float = 0.5) -> Dictionary:
	_blend = minf(1.0, _blend + delta / 20.0)
	_timer -= delta
	if _timer <= 0.0:
		var next := _pick_next(time_of_day, biome)
		if next == current:
			_timer = _roll_duration(current)
		else:
			_set_state(next)
	wind_angle += delta * 0.01 * (1.0 + float(PARAMS[current].wind_speed) * 0.1)
	_update_lightning(delta)
	return params(biome, floor_num, time_of_day)


func _update_lightning(delta: float) -> void:
	_thunder_now = false
	_flash = maxf(0.0, _flash - delta * 3.5)  # ~0.3s flash decay
	if _thunder_in >= 0.0:
		_thunder_in -= delta
		if _thunder_in < 0.0:
			_thunder_now = true
	if current != "storm":
		return
	_lightning_timer -= delta
	if _lightning_timer <= 0.0:
		_lightning_timer = _rng.randf_range(3.0, 11.0)
		_flash = _rng.randf_range(0.7, 1.0)
		var distance_m := _rng.randf_range(120.0, 900.0)
		# Sound of thunder lags the flash: ~343 m/s, compressed for game feel.
		_thunder_in = clampf(distance_m / 343.0, 0.35, 2.6)
		last_lightning_distance_m = distance_m
		last_thunder_delay_s = _thunder_in
		lightning_struck.emit(distance_m)


## Blended parameter dict (safe to call without update()).
func params(biome: String = "grass", floor_num: int = 1,
		time_of_day: float = 0.5) -> Dictionary:
	var a: Dictionary = PARAMS[_blend_from]
	var b: Dictionary = PARAMS[current]
	var t := _blend * _blend * (3.0 - 2.0 * _blend)  # smoothstep
	var season := season_for_day(day)
	var tint := seasonal_tint(biome, season, floor_num)
	# Higher floors run wilder: more wind, slightly denser fog.
	var floor_wind := 1.0 + float(maxi(0, floor_num - 1)) * 0.18
	var wind_speed := lerpf(float(a.wind_speed), float(b.wind_speed), t) * floor_wind
	var night := clampf(-sin((time_of_day - 0.25) * TAU) * 2.0 + 0.3, 0.0, 1.0)
	return {
		"state": current,
		"blend": _blend,
		"season": season,
		"fog_density": lerpf(float(a.fog_density), float(b.fog_density), t)
			* (1.0 + float(maxi(0, floor_num - 1)) * 0.08),
		"fog_color": (a.fog_color as Color).lerp(b.fog_color, t)
			.lerp(Color(0.05, 0.07, 0.13), night * 0.75),
		"sun_mult": lerpf(float(a.sun_mult), float(b.sun_mult), t),
		"ambient_mult": lerpf(float(a.ambient_mult), float(b.ambient_mult), t),
		"rain_amount": lerpf(float(a.rain_amount), float(b.rain_amount), t),
		"particle_count": int(round(lerpf(float(a.particle_count),
			float(b.particle_count), t))),
		"wind_speed": wind_speed,
		"wind_dir": Vector3(sin(wind_angle), 0, cos(wind_angle)),
		"wind_vector": Vector3(sin(wind_angle), 0, cos(wind_angle)) * wind_speed,
		"visibility_m": lerpf(float(a.visibility_m), float(b.visibility_m), t),
		"lightning_flash": _flash,
		"thunder_now": _thunder_now,
		"audio": {"rain_db": lerpf(float(a.rain_db), float(b.rain_db), t),
			"wind_db": lerpf(float(a.wind_db), float(b.wind_db), t)},
		"seasonal_tint": tint,
		# Lane E3 hooks consumed by main.gd / elements_fx.gd:
		"fog_density_add": maxf(0.0, lerpf(float(a.fog_density),
			float(b.fog_density), t) - 0.0015),
		"rain01": lerpf(float(a.rain_amount), float(b.rain_amount), t),
		"cloud_cover": lerpf(float(a.cloud_cover), float(b.cloud_cover), t),
		"storm01": 1.0 if current == "storm" else 0.0,
		"is_storm": current == "storm",
		"last_transition": last_transition.duplicate(),
		"lightning_distance_m": last_lightning_distance_m,
		"thunder_delay_s": last_thunder_delay_s,
	}


static func season_for_day(day_value: int) -> String:
	var index := int(floor(float(maxi(1, day_value) - 1) / float(DAYS_PER_SEASON))) \
		% SEASONS.size()
	return SEASONS[index]


## Seasonal tint per biome/floor (item 104). Coordinator multiplies ground/
## tree material colours by ground_tint/tree_tint when streaming chunks, or
## lerps its floor palette by these. Floor palettes in main.gd already vary
## by floor; the season is a multiplier on top, never a replacement.
static func seasonal_tint(biome: String, season: String,
		floor_num: int = 1) -> Dictionary:
	var ground := Color(1, 1, 1)
	var tree := Color(1, 1, 1)
	match season:
		"spring":
			ground = Color(0.95, 1.08, 0.92)
			tree = Color(0.92, 1.10, 0.95)
		"summer":
			ground = Color(1.05, 1.02, 0.88)
			tree = Color(0.95, 1.05, 0.85)
		"autumn":
			ground = Color(1.10, 0.88, 0.66)
			tree = Color(1.25, 0.72, 0.42)
		"winter":
			ground = Color(1.25, 1.28, 1.35)
			tree = Color(0.85, 0.92, 1.05)
	match biome:
		"snow":
			ground = ground.lerp(Color(1.3, 1.32, 1.4), 0.6)
		"autumn":
			tree = tree.lerp(Color(1.3, 0.7, 0.4), 0.5)
		"arcane":
			ground = ground.lerp(Color(0.85, 0.8, 1.15), 0.45)
			tree = tree.lerp(Color(0.8, 0.75, 1.2), 0.45)
		"farm":
			ground = ground.lerp(Color(1.15, 1.02, 0.7), 0.4)
		"forest":
			tree = tree.lerp(Color(0.85, 1.05, 0.85), 0.35)
	if floor_num >= 3:  # Frostreach and beyond run cold
		ground = ground.lerp(Color(1.2, 1.24, 1.34), 0.35)
	return {"ground_tint": ground, "tree_tint": tree,
		"label": "%s · %s" % [season.capitalize(), biome.capitalize()]}


## Budgeted rain/storm particles. amount is the hard cap (quality-scaled);
## the coordinator drives amount_ratio from params.rain_amount and moves the
## node to player.position + Vector3(0, 18, 0) each frame. local_coords is
## off so drops fall in world space while the emitter follows the player.
## Note: Compatibility renderer runs GPU particles with reduced features;
## this setup uses only basic process-material fields it supports. If the
## coordinator prefers, the same values map 1:1 onto CPUParticles3D.
static func build_rain_particles(quality: float = 1.0,
		storm_cap: bool = true) -> GPUParticles3D:
	var cap := 1000 if storm_cap else 600  # UHD particle budget
	var particles := GPUParticles3D.new()
	particles.name = "WeatherRain"
	particles.amount = clampi(int(round(float(cap) * clampf(quality, 0.2, 1.0))),
		200, 1100)
	particles.lifetime = 1.15
	particles.local_coords = false
	particles.amount_ratio = 0.0
	# B3: tight AABB (emission box is 60x60, fall height ~30) so frustum
	# culling actually rejects rain when looking away/up; was 80x50x80.
	particles.visibility_aabb = AABB(Vector3(-32, -32, -32), Vector3(64, 36, 64))
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.emission_box_extents = Vector3(30, 1, 30)
	material.direction = Vector3(0.12, -1, 0.05)  # slight wind slant
	material.spread = 4.0
	material.initial_velocity_min = 19.0
	material.initial_velocity_max = 25.0
	material.gravity = Vector3(0, -6, 0)
	material.scale_min = 0.8
	material.scale_max = 1.3
	material.color = Color(0.75, 0.85, 1.0, 0.55)
	particles.process_material = material
	var drop := BoxMesh.new()
	drop.size = Vector3(0.018, 0.55, 0.018)
	var drop_mat := StandardMaterial3D.new()
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.albedo_color = Color(0.75, 0.85, 1.0, 0.5)
	drop.material = drop_mat
	particles.draw_pass_1 = drop
	return particles


## Apply params to a rain node built above (wind slant + ratio).
static func configure_rain(particles: GPUParticles3D, weather_params: Dictionary,
		player_pos: Vector3, density: float = 1.0,
		sheltered: bool = false) -> void:
	if particles == null:
		return
	particles.position = player_pos + Vector3(0, 18, 0)
	# B3 particle-density setting + sheltered (indoors/dungeon) culling:
	# density 0 or sheltered stops emission entirely, not just alpha.
	particles.amount_ratio = clampf(float(weather_params.get("rain_amount", 0.0)),
		0.0, 1.0) * clampf(density, 0.0, 1.0)
	particles.emitting = particles.amount_ratio > 0.01 and not sheltered
	particles.visible = particles.emitting
	var material := particles.process_material as ParticleProcessMaterial
	if material:
		var wind: Vector3 = weather_params.get("wind_vector", Vector3.ZERO)
		material.direction = Vector3(wind.x * 0.04, -1, wind.z * 0.04).normalized()


func to_dict() -> Dictionary:
	return {"current": current, "timer": _timer, "day": day,
		"wind_angle": wind_angle}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	var saved_state := str(data.get("current", "clear"))
	current = saved_state if saved_state in STATES else "clear"
	_blend_from = current
	_blend = 1.0
	_timer = clampf(float(data.get("timer", 180.0)), 5.0, 600.0)
	day = maxi(1, int(data.get("day", 1)))
	wind_angle = float(data.get("wind_angle", 0.6))
