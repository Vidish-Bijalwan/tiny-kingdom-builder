class_name BBElementsFx
extends Node3D
## Bladebound ENVIRONMENT-500 Lane E3: elements / sky / weather visuals.
##
## Self-contained Node3D. No main.gd edits needed to use it; coordinator hook:
##   const ElementsFx = preload("res://scripts/elements_fx.gd")
##   var fx = ElementsFx.new()
##   add_child(fx)
##   fx.setup({"quality": 1.0, "seed": 1337})
##   # every ~0.5 s (node self-processes between calls):
##   var snap: Dictionary = fx.set_context({
##       "weather_state": wp.state, "biome": biome.name, "floor_num": floor_num,
##       "time_of_day": time_of_day, "day": calendar.day_of_year(),
##       "season": calendar.season_key(), "focus": player.position,
##       "wind_vector": wp.wind_vector, "wind_speed": wp.wind_speed,
##       "temperature_c": calendar.temperature_c(floor_num)})
##   sun_light.light_energy *= 1.0 - 0.35 * snap.storm_darkening
##   environment_ref.ambient_light_energy += snap.lightning_flash * 0.9
##   fx.apply_wind_uniforms(grass_shader_materials)   # sway uniform data
##   fx.register_fire(campfire_pos, "campfire")       # campfire|brazier|torch|lava|ember_cave
##   fx.thunder_now.connect(func(d): audio.play_thunder(d))  # delayed hook
##
## time_of_day matches main.gd: 0 midnight, 0.25 sunrise, 0.5 noon, 0.75 sunset.
## Weather states match weather.gd: clear|cloudy|rain|fog|storm.
## Lightning only auto-strikes in "storm"; strike_now() refuses otherwise
## unless forced (tests / scripted set-pieces). Rainbow auto-starts when
## rain/storm clears in daylight. Aurora is rare: clear winter-ish nights
## on a deterministic day hash, or force_aurora() for events.

signal thunder_due(delay_s: float, distance_m: float)
signal thunder_now(distance_m: float)
signal lightning_struck(distance_m: float, strike_pos: Vector3)
signal gust_peak(strength01: float)
signal rainbow_started()
signal shooting_star_spawned()

## Countable ENVIRONMENT-500 items delivered by this lane (see item_count()).
const ITEMS: Array = [
	"wind base flow + veering direction", "wind gust events (envelope)",
	"gust peak signal", "grass sway uniform data", "tree sway uniform data",
	"sway shader-uniform applier", "registered sway-node animator",
	"leaf particle field", "dust particle field", "pollen particle field",
	"per-biome particle profiles (10 biomes)", "season-scaled particle rates",
	"rain-suppressed ambient particles", "cloud layer low (billboard puffs)",
	"cloud layer mid (billboard puffs)", "cloud layer high (billboard puffs)",
	"cloud drift + wrap around focus", "cloud coverage by weather state",
	"cloud storm darkening", "cloud sunset warm tint", "cloud night dimming",
	"valley fog banks (14)", "fog-bank drift + breathing alpha",
	"fog-bank dawn/dusk boost", "lightning bolt ribbon (jagged)",
	"lightning branch forks", "lightning flash light + ambient value",
	"lightning distance roll", "thunder delay hook (343 m/s, compressed)",
	"thunder_now audio signal", "storm-only lightning gating",
	"campfire ember particles", "brazier ember particles",
	"torch flame + embers", "lava glow disc + slow embers",
	"ember-cave glow + drifting embers", "fire light flicker (all kinds)",
	"flame cone flicker/scale", "fire registry cap + unregister",
	"season leaf colour", "season snow-cover factor",
	"season ground/tree tints", "season crossfade by day-of-year",
	"season material-tint applier", "heat-shimmer strength data",
	"heat-shimmer shader uniforms", "heat-shimmer planes (sand/lava)",
	"god-ray cones at dawn", "god-ray dusk fade + sun azimuth tracking",
	"rainbow arc (7 bands)", "rainbow after-rain auto trigger",
	"rainbow fade in/out envelope", "aurora ribbons (animated shader)",
	"aurora rare-night gating", "shooting-star pool + streaks",
	"shooting-star night/clear gating", "moon phase (synodic 29.53 d)",
	"moon phase names (8)", "moon terminator shader disc",
	"moonlight factor data", "star dome night fade",
	"snapshot dict for coordinator", "quality scaling for all fields",
]
const FIRE_KINDS: Array = ["campfire", "brazier", "torch", "lava", "ember_cave"]
const MAX_FIRES := 24
const CLOUD_COVER: Dictionary = {"clear": 0.22, "cloudy": 0.62, "rain": 0.85,
	"fog": 0.45, "storm": 1.0}
const MOON_NAMES: Array = ["New Moon", "Waxing Crescent", "First Quarter",
	"Waxing Gibbous", "Full Moon", "Waning Gibbous", "Last Quarter",
	"Waning Crescent"]

var auto_process: bool = true
var quality: float = 1.0

var _rng := RandomNumberGenerator.new()
var _built: bool = false
var _time: float = 0.0
var _state: String = "clear"
var _prev_state: String = "clear"
var _biome: String = "grass"
var _floor_num: int = 1
var _tod: float = 0.5
var _day: int = 1
var _season: String = "spring"
var _focus: Vector3 = Vector3.ZERO
var _wind_speed: float = 1.5
var _wind_dir: Vector3 = Vector3(0.56, 0, 0.83)
var _temperature_c: float = 18.0

var _gust01: float = 0.0
var _gust_env: float = 0.0
var _gust_t: float = -1.0
var _gust_dur: float = 3.0
var _gust_peak: float = 0.0
var _gust_wait: float = 4.0

var _sky: Node3D
var _cloud_layers: Array = []  # {mm, mat, puffs:Array[Vector4 xyz+scale], h, speed}
var _cloud_mat: StandardMaterial3D
var _fog_banks: Array = []  # {node, phase, base_alpha}
var _fog_mat: StandardMaterial3D
var _leaf: GPUParticles3D
var _dust: GPUParticles3D
var _pollen: GPUParticles3D
var _bolt: MeshInstance3D
var _bolt_mat: StandardMaterial3D
var _flash_light: OmniLight3D
var _flash: float = 0.0
var _bolt_life: float = 0.0
var _lightning_wait: float = 4.0
var _thunder_in: float = -1.0
var _thunder_distance: float = 0.0
var _fires: Dictionary = {}
var _next_fire_id: int = 1
var _god_rays: Array = []
var _god_ray_mat: StandardMaterial3D
var _rainbow: MeshInstance3D
var _rainbow_mat: StandardMaterial3D
var _rainbow_t: float = -1.0  # -1 idle, else seconds into 50 s envelope
var _aurora: Array = []
var _aurora_mats: Array = []
var _aurora_forced: float = 0.0
var _stars: MultiMeshInstance3D
var _star_mat: StandardMaterial3D
var _moon: MeshInstance3D
var _moon_mat: ShaderMaterial
var _shooting: Array = []  # {node, vel, life, max_life}
var _shoot_wait: float = 6.0
var _sway_nodes: Array = []  # {node, base_rot, amp, phase}
var _shimmer_planes: Array = []
var _cloud_accum: float = 0.0
var _radial_tex: Texture2D


static func item_count() -> int:
	return ITEMS.size()


func setup(opts: Dictionary = {}) -> void:
	quality = clampf(float(opts.get("quality", 1.0)), 0.25, 1.0)
	auto_process = bool(opts.get("auto_process", true))
	var seed_value := int(opts.get("seed", 1337))
	_rng.seed = seed_value
	_ensure_built()


func _ready() -> void:
	_ensure_built()


func _process(delta: float) -> void:
	if auto_process and _built:
		update_fx(delta, {})


## Store context without advancing time; returns the current snapshot.
func set_context(ctx: Dictionary) -> Dictionary:
	_apply_context(ctx)
	return snapshot()


func _apply_context(ctx: Dictionary) -> void:
	if ctx.is_empty():
		return
	_prev_state = _state
	_state = str(ctx.get("weather_state", _state))
	_biome = str(ctx.get("biome", _biome))
	_floor_num = int(ctx.get("floor_num", _floor_num))
	_tod = fposmod(float(ctx.get("time_of_day", _tod)), 1.0)
	_day = maxi(1, int(ctx.get("day", _day)))
	_season = str(ctx.get("season", _season))
	_focus = ctx.get("focus", _focus)
	_wind_speed = float(ctx.get("wind_speed", _wind_speed))
	var wv: Vector3 = ctx.get("wind_vector", _wind_dir * _wind_speed)
	if wv.length() > 0.01:
		_wind_dir = Vector3(wv.x, 0, wv.z).normalized()
	_temperature_c = float(ctx.get("temperature_c", _temperature_c))
	if _prev_state != _state:
		notify_weather_transition(_prev_state, _state)


# ---------------------------------------------------------------- wind / sway

func _update_wind(delta: float) -> void:
	if _gust_t >= 0.0:
		_gust_t += delta
		var f := clampf(_gust_t / _gust_dur, 0.0, 1.0)
		_gust_env = sin(f * PI) * _gust_peak
		if f >= 1.0:
			_gust_t = -1.0
			_gust_env = 0.0
			_gust_wait = _rng.randf_range(3.0, 10.0) \
				* (0.45 if _state == "storm" else 1.0)
	else:
		_gust_wait -= delta
		if _gust_wait <= 0.0:
			_gust_t = 0.0
			_gust_dur = _rng.randf_range(2.0, 5.0)
			var ceiling := 0.35
			match _state:
				"cloudy":
					ceiling = 0.55
				"rain":
					ceiling = 0.75
				"storm":
					ceiling = 1.0
				"fog":
					ceiling = 0.18
			_gust_peak = _rng.randf_range(ceiling * 0.55, ceiling)
			if _gust_peak > 0.6:
				gust_peak.emit(_gust_peak)
	var ripple := 0.5 + 0.5 * sin(_time * 0.9 + sin(_time * 0.37) * 2.0)
	_gust01 = clampf(_gust_env + ripple * 0.12, 0.0, 1.0)


## Sway data for grass/tree shaders and CPU-animated foliage.
func sway_data() -> Dictionary:
	var eff_speed := _wind_speed * (1.0 + _gust01 * 1.6)
	return {
		"wind_dir": Vector2(_wind_dir.x, _wind_dir.z),
		"wind_vector": _wind_dir * eff_speed,
		"wind_speed": eff_speed,
		"gust01": _gust01,
		"grass_sway_amp": 0.04 + eff_speed * 0.012,
		"grass_sway_freq": 1.1 + eff_speed * 0.16,
		"tree_sway_amp": 0.008 + eff_speed * 0.0035,
		"tree_sway_freq": 0.45 + eff_speed * 0.05,
		"phase": _time,
	}


## Push sway uniforms onto ShaderMaterials that declare them. Unknown
## parameters are ignored by Godot, so mixed material lists are safe.
func apply_wind_uniforms(materials: Array) -> void:
	var d := sway_data()
	for m in materials:
		var sm := m as ShaderMaterial
		if sm == null:
			continue
		sm.set_shader_parameter("wind_dir", d.wind_dir)
		sm.set_shader_parameter("wind_strength", d.wind_speed)
		sm.set_shader_parameter("gust01", d.gust01)
		sm.set_shader_parameter("grass_sway_amp", d.grass_sway_amp)
		sm.set_shader_parameter("grass_sway_freq", d.grass_sway_freq)
		sm.set_shader_parameter("tree_sway_amp", d.tree_sway_amp)
		sm.set_shader_parameter("sway_phase", d.phase)


func register_sway_node(node: Node3D, amp: float = 1.0) -> void:
	_sway_nodes.append({"node": node, "base_rot": node.rotation,
		"amp": amp, "phase": _rng.randf() * TAU})


func _update_sway_nodes() -> void:
	var d := sway_data()
	var amp := float(d.tree_sway_amp)
	var freq := float(d.tree_sway_freq)
	for i in range(_sway_nodes.size() - 1, -1, -1):
		var e: Dictionary = _sway_nodes[i]
		var node := e.node as Node3D
		if not is_instance_valid(node):
			_sway_nodes.remove_at(i)
			continue
		var s := sin(_time * freq * TAU * 0.16 + float(e.phase)) \
			* amp * float(e.amp) * (1.0 + _gust01 * 2.2)
		node.rotation = (e.base_rot as Vector3) \
			+ Vector3(s * _wind_dir.z, 0.0, -s * _wind_dir.x)


# ------------------------------------------------------------ seasons / moon

static func season_visuals(season: String, biome: String = "grass",
		floor_num: int = 1) -> Dictionary:
	var leaf := Color(0.35, 0.62, 0.28)
	var ground := Color(1, 1, 1)
	var tree := Color(1, 1, 1)
	var snow := 0.0
	var leaf_fall := 0.15
	var pollen := 0.5
	match season:
		"spring":
			leaf = Color(0.42, 0.72, 0.32)
			ground = Color(0.95, 1.08, 0.92)
			tree = Color(0.92, 1.10, 0.95)
			snow = 0.10
			pollen = 1.0
		"summer":
			leaf = Color(0.24, 0.55, 0.22)
			ground = Color(1.05, 1.02, 0.88)
			tree = Color(0.95, 1.05, 0.85)
			pollen = 0.7
		"autumn":
			leaf = Color(0.85, 0.45, 0.16)
			ground = Color(1.10, 0.88, 0.66)
			tree = Color(1.25, 0.72, 0.42)
			snow = 0.04
			leaf_fall = 1.0
			pollen = 0.1
		"winter":
			leaf = Color(0.45, 0.52, 0.48)
			ground = Color(1.25, 1.28, 1.35)
			tree = Color(0.85, 0.92, 1.05)
			snow = 0.82
			leaf_fall = 0.05
			pollen = 0.0
	if biome == "snow":
		snow = maxf(snow, 0.75)
	elif biome == "autumn":
		leaf = leaf.lerp(Color(0.88, 0.42, 0.14), 0.55)
		leaf_fall = maxf(leaf_fall, 0.7)
	elif biome == "arcane":
		leaf = leaf.lerp(Color(0.45, 0.35, 0.85), 0.5)
	if floor_num >= 3:
		snow = clampf(snow + 0.25, 0.0, 1.0)
	return {"season": season, "leaf_color": leaf, "ground_tint": ground,
		"tree_tint": tree, "snow_cover": snow, "leaf_fall_rate": leaf_fall,
		"pollen_rate": pollen}


## Smooth crossfade across the last 20% of each season. days_per_season
## defaults to the calendar's 90 (12 months x 30 days); pass 7 to match
## weather.gd's fast season clock instead.
static func season_visuals_for_day(day: int, biome: String = "grass",
		floor_num: int = 1, days_per_season: int = 90) -> Dictionary:
	var seasons: Array = ["spring", "summer", "autumn", "winter"]
	var pos := float(maxi(1, day) - 1) / float(maxi(1, days_per_season))
	var idx := int(floor(pos)) % 4
	var frac: float = pos - floor(pos)
	var a := season_visuals(seasons[idx], biome, floor_num)
	if frac < 0.8:
		return a
	var b := season_visuals(seasons[(idx + 1) % 4], biome, floor_num)
	var t: float = (frac - 0.8) / 0.2
	t = t * t * (3.0 - 2.0 * t)
	return {"season": a.season, "next_season": b.season, "blend": t,
		"leaf_color": (a.leaf_color as Color).lerp(b.leaf_color, t),
		"ground_tint": (a.ground_tint as Color).lerp(b.ground_tint, t),
		"tree_tint": (a.tree_tint as Color).lerp(b.tree_tint, t),
		"snow_cover": lerpf(float(a.snow_cover), float(b.snow_cover), t),
		"leaf_fall_rate": lerpf(float(a.leaf_fall_rate),
			float(b.leaf_fall_rate), t),
		"pollen_rate": lerpf(float(a.pollen_rate), float(b.pollen_rate), t)}


func apply_season_tints(ground_mats: Array, tree_mats: Array) -> void:
	var v := season_visuals(_season, _biome, _floor_num)
	for m in ground_mats:
		var sm := m as StandardMaterial3D
		if sm:
			sm.albedo_color = v.ground_tint
	for m in tree_mats:
		var sm2 := m as StandardMaterial3D
		if sm2:
			sm2.albedo_color = v.tree_tint


static func moon_phase(day: int) -> Dictionary:
	var age := fposmod(float(day - 1), 29.53)
	var phase := age / 29.53  # 0 new, 0.5 full
	var illum := 0.5 - 0.5 * cos(phase * TAU)
	var name_idx := int(round(phase * 8.0)) % 8
	return {"phase": phase, "age_days": age, "illumination": illum,
		"name": MOON_NAMES[name_idx], "moonlight": illum * 0.42}


## Heat shimmer: strength data + shader uniforms. Hot sand/lava at midday
## shimmers; rain/fog/night kill it.
func heat_shimmer_data(temperature_c: float = -999.0,
		near_lava: bool = false) -> Dictionary:
	var temp := _temperature_c if temperature_c <= -900.0 else temperature_c
	var sun := clampf(sin((_tod - 0.25) * TAU), 0.0, 1.0)
	var strength := clampf((temp - 24.0) / 16.0, 0.0, 1.0) * (0.35 + 0.65 * sun)
	if _biome in ["sand", "desert", "rock"]:
		strength = clampf(strength * 1.5 + 0.15 * sun, 0.0, 1.0)
	if near_lava:
		strength = maxf(strength, 0.75)
	if _state in ["rain", "storm", "fog"]:
		strength *= 0.1
	return {"strength": strength, "temperature_c": temp,
		"uniforms": {"shimmer_strength": strength,
			"shimmer_speed": 1.6 + strength * 2.4,
			"shimmer_scale": 6.0 + strength * 10.0}}


func apply_shimmer_uniforms(materials: Array, near_lava: bool = false) -> void:
	var u: Dictionary = heat_shimmer_data(-999.0, near_lava).uniforms
	for m in materials:
		var sm := m as ShaderMaterial
		if sm:
			for key in u:
				sm.set_shader_parameter(key, u[key])


static func sun_elevation(time_of_day: float) -> float:
	return sin((time_of_day - 0.25) * TAU)


static func night_factor(time_of_day: float) -> float:
	return clampf(-sun_elevation(time_of_day) * 2.2 + 0.12, 0.0, 1.0)


static func dawn_dusk_factor(time_of_day: float) -> float:
	return clampf(1.0 - absf(sun_elevation(time_of_day)) * 3.4, 0.0, 1.0)


# ------------------------------------------------------------------- building

func _make_radial_texture() -> Texture2D:
	if _radial_tex:
		return _radial_tex
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(float(x) / size - 0.5,
				float(y) / size - 0.5).length() * 2.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_radial_tex = ImageTexture.create_from_image(img)
	return _radial_tex


func _soft_mat(color: Color, billboard: bool = false,
		additive: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	m.albedo_texture = _make_radial_texture()
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	if _rng.seed == 0:
		_rng.seed = 1337
	_sky = Node3D.new()
	_sky.name = "ElementsSky"
	add_child(_sky)
	_build_clouds()
	_build_fog_banks()
	_build_particle_fields()
	_build_lightning()
	_build_god_rays()
	_build_rainbow()
	_build_aurora()
	_build_stars_and_moon()
	_build_shooting_stars()


func _build_clouds() -> void:
	_cloud_mat = _soft_mat(Color(1, 1, 1, 0.5), false)  # puffs face focus in refresh; billboard drops MM scale
	var layers: Array = [
		{"h": 86.0, "clusters": 15, "puffs": 7, "scale": 34.0, "speed": 1.0},
		{"h": 118.0, "clusters": 11, "puffs": 6, "scale": 48.0, "speed": 0.65},
		{"h": 156.0, "clusters": 8, "puffs": 5, "scale": 68.0, "speed": 0.4},
	]
	for layer in layers:
		var puffs: Array = []
		for c in int(layer.clusters):
			var cx := _rng.randf_range(-430.0, 430.0)
			var cz := _rng.randf_range(-430.0, 430.0)
			var cs := float(layer.scale) * _rng.randf_range(0.7, 1.4)
			for p in int(layer.puffs):
				var off := Vector2(_rng.randf_range(-0.9, 0.9),
					_rng.randf_range(-0.45, 0.45)) * cs
				puffs.append(Vector4(cx + off.x,
					float(layer.h) + _rng.randf_range(-4.0, 5.0),
					cz + off.y, cs * _rng.randf_range(0.55, 1.05)))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.instance_count = puffs.size()
		var quad := QuadMesh.new()
		quad.size = Vector2(1.0, 0.52)
		quad.material = _cloud_mat
		mm.mesh = quad
		for i in puffs.size():
			var shade := _rng.randf_range(0.82, 1.0)
			mm.set_instance_color(i, Color(shade, shade, shade, 1.0))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "CloudLayer"
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.multimesh = mm
		mmi.custom_aabb = AABB(Vector3(-520, 40, -520), Vector3(1040, 220, 1040))
		_sky.add_child(mmi)
		_cloud_layers.append({"mm": mm, "puffs": puffs,
			"speed": float(layer.speed)})
	_refresh_cloud_transforms(0.0)


func _refresh_cloud_transforms(delta: float) -> void:
	var cover := float(CLOUD_COVER.get(_state, 0.3))
	for layer in _cloud_layers:
		var mm := layer.mm as MultiMesh
		var puffs: Array = layer.puffs
		var drift := _wind_dir * _wind_speed * (1.0 + _gust01 * 1.4) \
			* float(layer.speed) * delta
		for i in puffs.size():
			var p: Vector4 = puffs[i]
			p.x += drift.x
			p.z += drift.z
			# Wrap in a 900 m box around the focus (sky root follows focus).
			p.x = fposmod(p.x + 450.0, 900.0) - 450.0
			p.z = fposmod(p.z + 450.0, 900.0) - 450.0
			puffs[i] = p
			var pos := Vector3(p.x, p.y, p.z)
			var z_axis := (Vector3(0, 4, 0) - pos).normalized()
			var x_axis := Vector3.UP.cross(z_axis)
			x_axis = x_axis.normalized() if x_axis.length() > 0.01 \
				else Vector3.RIGHT
			var y_axis := z_axis.cross(x_axis).normalized()
			var basis := Basis(x_axis * p.w, y_axis * p.w, z_axis)
			mm.set_instance_transform(i, Transform3D(basis, pos))
		mm.visible_instance_count = int(round(float(puffs.size())
			* clampf(cover * 1.15, 0.08, 1.0) * quality))


func _build_fog_banks() -> void:
	_fog_mat = _soft_mat(Color(0.78, 0.83, 0.9, 0.16))
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 18
	sphere.rings = 8
	sphere.material = _fog_mat
	for i in 14:
		var mi := MeshInstance3D.new()
		mi.name = "FogBank"
		mi.mesh = sphere
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang := TAU * float(i) / 14.0 + _rng.randf_range(-0.2, 0.2)
		var dist := _rng.randf_range(85.0, 230.0)
		mi.position = Vector3(cos(ang) * dist, _rng.randf_range(1.0, 3.5),
			sin(ang) * dist)
		mi.scale = Vector3(_rng.randf_range(34.0, 62.0),
			_rng.randf_range(2.6, 5.0), _rng.randf_range(24.0, 55.0))
		mi.rotation.y = _rng.randf() * TAU
		_sky.add_child(mi)
		_fog_banks.append({"node": mi, "phase": _rng.randf() * TAU,
			"base_y": mi.position.y})


static func biome_particle_profile(biome: String, season: String) -> Dictionary:
	var leaf := 0.25
	var dust := 0.15
	var pollen := 0.4
	var leaf_col := Color(0.45, 0.65, 0.3, 0.9)
	var dust_col := Color(0.85, 0.78, 0.62, 0.35)
	var pollen_col := Color(1.0, 0.9, 0.45, 0.8)
	match biome:
		"forest":
			leaf = 0.8
			pollen = 0.6
			dust = 0.05
		"autumn":
			leaf = 1.0
			pollen = 0.05
			leaf_col = Color(0.9, 0.48, 0.16, 0.95)
		"snow":
			leaf = 0.0
			pollen = 0.0
			dust = 0.55
			dust_col = Color(0.95, 0.97, 1.0, 0.7)
		"arcane":
			leaf = 0.3
			pollen = 0.9
			leaf_col = Color(0.55, 0.4, 0.95, 0.9)
			pollen_col = Color(0.7, 0.55, 1.0, 0.9)
		"sand", "desert":
			leaf = 0.0
			pollen = 0.0
			dust = 1.0
		"farm":
			pollen = 0.85
			leaf = 0.2
			dust = 0.3
		"town":
			dust = 0.35
			leaf = 0.2
			pollen = 0.15
		"mill":
			dust = 0.6
			pollen = 0.3
			leaf = 0.25
		"palace":
			pollen = 0.35
			leaf = 0.1
			dust = 0.05
	var sv := season_visuals(season, biome)
	leaf *= 0.25 + float(sv.leaf_fall_rate)
	pollen *= float(sv.pollen_rate)
	if season == "autumn":
		leaf_col = leaf_col.lerp(Color(0.9, 0.45, 0.15), 0.7)
	return {"leaf": clampf(leaf, 0.0, 1.0), "dust": clampf(dust, 0.0, 1.0),
		"pollen": clampf(pollen, 0.0, 1.0), "leaf_color": leaf_col,
		"dust_color": dust_col, "pollen_color": pollen_col}


func _make_field(field_name: String, cap: int, lifetime: float,
		color: Color, quad_size: float, additive: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = field_name
	p.amount = maxi(16, int(round(float(cap) * quality)))
	p.lifetime = lifetime
	p.preprocess = lifetime
	p.local_coords = false
	p.amount_ratio = 0.0
	p.visibility_aabb = AABB(Vector3(-60, -30, -60), Vector3(120, 70, 120))
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(34, 7, 34)
	mat.direction = Vector3(1, -0.15, 0)
	mat.spread = 28.0
	mat.initial_velocity_min = 0.6
	mat.initial_velocity_max = 1.8
	mat.gravity = Vector3(0, -0.35, 0)
	mat.scale_min = 0.7
	mat.scale_max = 1.3
	mat.color = color
	p.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(quad_size, quad_size)
	quad.material = _soft_mat(color, true, additive)
	p.draw_pass_1 = quad
	add_child(p)
	return p


func _build_particle_fields() -> void:
	_leaf = _make_field("LeafField", 260, 7.0, Color(0.5, 0.65, 0.3, 0.9),
		0.22, false)
	_dust = _make_field("DustField", 320, 6.0, Color(0.85, 0.78, 0.62, 0.35),
		0.09, true)
	_pollen = _make_field("PollenField", 240, 8.0, Color(1, 0.9, 0.45, 0.8),
		0.07, true)


func _update_particle_fields() -> void:
	var profile := biome_particle_profile(_biome, _season)
	var suppress := 1.0
	if _state in ["rain", "storm"]:
		suppress = 0.12
	elif _state == "fog":
		suppress = 0.45
	var night := night_factor(_tod)
	var wind_boost := clampf(0.45 + _wind_speed * 0.09 + _gust01 * 0.7,
		0.3, 1.6)
	var fields: Array = [
		[_leaf, float(profile.leaf), profile.leaf_color, -0.55],
		[_dust, float(profile.dust), profile.dust_color, -0.08],
		[_pollen, float(profile.pollen) * (1.0 - night * 0.85),
			profile.pollen_color, 0.12],
	]
	for entry in fields:
		var p := entry[0] as GPUParticles3D
		var ratio := clampf(float(entry[1]) * suppress * wind_boost, 0.0, 1.0)
		p.amount_ratio = ratio
		p.emitting = ratio > 0.02
		p.position = _focus + Vector3(-_wind_dir.x * 18.0, 5.0,
			-_wind_dir.z * 18.0)
		var mat := p.process_material as ParticleProcessMaterial
		mat.color = entry[2]
		mat.direction = (_wind_dir + Vector3(0, float(entry[3]), 0)).normalized()
		mat.initial_velocity_min = 0.5 + _wind_speed * 0.22
		mat.initial_velocity_max = 1.2 + _wind_speed * (0.45 + _gust01 * 0.8)
		var quad := p.draw_pass_1 as QuadMesh
		(quad.material as StandardMaterial3D).albedo_color = entry[2]


# ------------------------------------------------------------------ lightning

func _build_lightning() -> void:
	_bolt_mat = _soft_mat(Color(0.85, 0.9, 1.0, 0.95), false, true)
	_bolt_mat.albedo_texture = null
	_bolt = MeshInstance3D.new()
	_bolt.name = "LightningBolt"
	# Real mesh up front: a meshless (or zero-surface) MeshInstance3D
	# in the tree makes the GLES3 renderer spam "Parameter mesh is
	# null" every frame (QA sweep 2026-12-20: 903 errors in
	# floors_test). Hidden until strike_now() swaps in a fresh bolt.
	_bolt.mesh = _build_bolt_mesh(Vector3.ZERO)
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.visible = false
	add_child(_bolt)
	_flash_light = OmniLight3D.new()
	_flash_light.name = "LightningFlash"
	_flash_light.light_color = Color(0.8, 0.87, 1.0)
	_flash_light.omni_range = 260.0
	_flash_light.light_energy = 0.0
	add_child(_flash_light)


## Strike now. Refused outside storm unless force=true (tests/set-pieces).
## Returns the strike distance in metres, or -1 if refused.
func strike_now(force: bool = false, at_pos: Vector3 = Vector3.INF) -> float:
	_ensure_built()
	if _state != "storm" and not force:
		return -1.0
	var distance_m := _rng.randf_range(120.0, 900.0)
	var strike := at_pos
	if strike == Vector3.INF:
		var ang := _rng.randf() * TAU
		var dist := _rng.randf_range(90.0, 260.0)
		strike = _focus + Vector3(cos(ang) * dist, 0, sin(ang) * dist)
	_bolt.mesh = _build_bolt_mesh(strike)
	_bolt.visible = true
	_bolt_life = 0.22
	_flash = _rng.randf_range(0.75, 1.0)
	_flash_light.position = strike + Vector3(0, 60, 0)
	_flash_light.light_energy = _flash * 3.2
	# Thunder lags the flash: 343 m/s, compressed for game feel.
	_thunder_distance = distance_m
	_thunder_in = clampf(distance_m / 343.0, 0.35, 2.6)
	thunder_due.emit(_thunder_in, distance_m)
	lightning_struck.emit(distance_m, strike)
	return distance_m


func _build_bolt_mesh(strike: Vector3) -> ArrayMesh:
	var verts := PackedVector3Array()
	var top := strike + Vector3(_rng.randf_range(-14.0, 14.0), 105.0,
		_rng.randf_range(-14.0, 14.0))
	var points: Array = [top]
	var steps := 11
	for i in range(1, steps):
		var f := float(i) / float(steps)
		var p := top.lerp(strike, f)
		var jitter := (1.0 - f) * 7.0 + 1.5
		p.x += _rng.randf_range(-jitter, jitter)
		p.z += _rng.randf_range(-jitter, jitter)
		points.append(p)
	points.append(strike)
	# Two crossed ribbons so the bolt reads from any camera angle.
	for plane in [Vector3.RIGHT, Vector3.BACK]:
		for i in range(points.size() - 1):
			var a: Vector3 = points[i]
			var b: Vector3 = points[i + 1]
			var w := lerpf(0.85, 0.22, float(i) / float(points.size() - 1))
			var side: Vector3 = plane * w
			verts.append_array([a - side, a + side, b + side,
				a - side, b + side, b - side])
	# Branch forks off two mid points.
	for fork_at in [3, 6]:
		var start: Vector3 = points[fork_at]
		var dir := Vector3(_rng.randf_range(-1.0, 1.0), -1.0,
			_rng.randf_range(-1.0, 1.0)).normalized()
		var prev := start
		for i in range(1, 5):
			var nxt := start + dir * float(i) * 7.0 \
				+ Vector3(_rng.randf_range(-2.0, 2.0), 0,
					_rng.randf_range(-2.0, 2.0))
			var side := Vector3.RIGHT * 0.3
			verts.append_array([prev - side, prev + side, nxt + side,
				prev - side, nxt + side, nxt - side])
			prev = nxt
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _bolt_mat)
	return mesh


func _update_lightning(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 3.2)
	_flash_light.light_energy = _flash * 3.2
	if _bolt_life > 0.0:
		_bolt_life -= delta
		_bolt_mat.albedo_color.a = clampf(_bolt_life / 0.22, 0.0, 1.0) * 0.95
		if _bolt_life <= 0.0:
			_bolt.visible = false
	if _thunder_in >= 0.0:
		_thunder_in -= delta
		if _thunder_in < 0.0:
			thunder_now.emit(_thunder_distance)
	if _state == "storm":
		_lightning_wait -= delta
		if _lightning_wait <= 0.0:
			_lightning_wait = _rng.randf_range(3.0, 9.0)
			strike_now()


# ----------------------------------------------------------------------- fire

## Register a fire source; returns its id (or -1 at the cap / bad kind).
## campfire/brazier/torch: flame cones + embers + flickering light.
## lava: glow disc + slow embers + heat-shimmer plane. ember_cave: dim
## orange glow + drifting embers, no flame cone.
func register_fire(pos: Vector3, kind: String = "campfire",
		scale_factor: float = 1.0) -> int:
	_ensure_built()
	if _fires.size() >= MAX_FIRES or not (kind in FIRE_KINDS):
		return -1
	var root := Node3D.new()
	root.name = "Fire_" + kind
	root.position = pos
	add_child(root)
	var s := clampf(scale_factor, 0.3, 4.0)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.22)
	light.omni_range = (16.0 if kind == "lava" else 11.0) * s
	light.position = Vector3(0, 1.1 * s, 0)
	root.add_child(light)
	var flames: Array = []
	if kind in ["campfire", "brazier", "torch"]:
		for spec in [[0.42, 1.25, Color(1.0, 0.45, 0.1, 0.75)],
				[0.26, 0.9, Color(1.0, 0.72, 0.22, 0.85)],
				[0.13, 0.55, Color(1.0, 0.92, 0.55, 0.95)]]:
			var cone := CylinderMesh.new()
			cone.top_radius = 0.01
			cone.bottom_radius = float(spec[0]) * s
			cone.height = float(spec[1]) * s
			cone.radial_segments = 10
			cone.material = _soft_mat(spec[2], false, true)
			cone.material.albedo_texture = null
			var mi := MeshInstance3D.new()
			mi.mesh = cone
			mi.position = Vector3(0, float(spec[1]) * s * 0.5, 0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
			flames.append(mi)
	if kind in ["lava", "ember_cave", "campfire"]:
		var glow := MeshInstance3D.new()
		var disc := QuadMesh.new()
		var glow_size := (7.0 if kind == "lava" else 3.2) * s
		disc.size = Vector2(glow_size, glow_size)
		disc.orientation = PlaneMesh.FACE_Y if kind == "lava" \
			else PlaneMesh.FACE_Z
		disc.material = _soft_mat(Color(1.0, 0.42, 0.1,
			0.55 if kind == "lava" else 0.4),
			kind != "lava", true)
		glow.mesh = disc
		glow.position = Vector3(0, 0.12 if kind == "lava" else 0.7 * s, 0)
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(glow)
	var embers := GPUParticles3D.new()
	embers.name = "Embers"
	embers.amount = maxi(12, int(round((90.0 if kind == "lava" else 55.0)
		* quality)))
	embers.lifetime = 2.6 if kind in ["lava", "ember_cave"] else 1.7
	embers.preprocess = 1.5
	embers.local_coords = false
	embers.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(16, 14, 16))
	var em := ParticleProcessMaterial.new()
	em.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	em.emission_sphere_radius = 0.45 * s
	em.direction = Vector3(0.15, 1, 0.05)
	em.spread = 24.0
	em.initial_velocity_min = 0.7
	em.initial_velocity_max = 1.9
	em.gravity = Vector3(0, 0.55, 0)  # embers rise, then drift with wind
	em.scale_min = 0.6
	em.scale_max = 1.4
	em.color = Color(1.0, 0.55, 0.15, 0.95)
	embers.process_material = em
	var equad := QuadMesh.new()
	equad.size = Vector2(0.07, 0.07)
	equad.material = _soft_mat(Color(1.0, 0.6, 0.18, 0.95), true, true)
	embers.draw_pass_1 = equad
	embers.position = Vector3(0, 0.5 * s, 0)
	root.add_child(embers)
	if kind == "lava":
		register_shimmer_plane(pos + Vector3(0, 1.6 * s, 0),
			Vector2(6.0 * s, 3.0 * s))
	var id := _next_fire_id
	_next_fire_id += 1
	_fires[id] = {"root": root, "kind": kind, "light": light,
		"flames": flames, "embers": embers, "phase": _rng.randf() * 100.0,
		"scale": s,
		"base_energy": 2.4 if kind == "lava" else (1.1 if kind == "ember_cave"
			else 1.7)}
	return id


func unregister_fire(id: int) -> void:
	if _fires.has(id):
		(_fires[id].root as Node).queue_free()
		_fires.erase(id)


func fire_count() -> int:
	return _fires.size()


func _update_fires() -> void:
	for id in _fires:
		var f: Dictionary = _fires[id]
		var ph := float(f.phase)
		var flicker := 0.82 + 0.18 * sin(_time * 11.0 + ph) \
			* sin(_time * 5.3 + ph * 1.7) + _gust01 * 0.12 \
			* sin(_time * 17.0 + ph)
		(f.light as OmniLight3D).light_energy = float(f.base_energy) \
			* clampf(flicker, 0.55, 1.25)
		var flames: Array = f.flames
		for i in flames.size():
			var mi := flames[i] as MeshInstance3D
			var wob := 1.0 + 0.16 * sin(_time * (9.0 + float(i) * 2.0) + ph) \
				+ _gust01 * 0.25
			mi.scale = Vector3(2.0 - wob, wob, 2.0 - wob)
			mi.rotation.z = _wind_dir.x * _gust01 * 0.35
			mi.rotation.x = -_wind_dir.z * _gust01 * 0.35
		var em := (f.embers as GPUParticles3D).process_material \
			as ParticleProcessMaterial
		em.direction = (_wind_dir * (0.25 + _gust01 * 0.9)
			+ Vector3(0, 1, 0)).normalized()


# ------------------------------------------------- god rays / rainbow / aurora

func _build_god_rays() -> void:
	_god_ray_mat = _soft_mat(Color(1.0, 0.78, 0.45, 0.0), false, true)
	_god_ray_mat.albedo_texture = null
	for i in 7:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.7
		cone.bottom_radius = 2.1
		cone.height = 58.0
		cone.radial_segments = 12
		cone.material = _god_ray_mat
		var mi := MeshInstance3D.new()
		mi.name = "GodRay"
		mi.mesh = cone
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sky.add_child(mi)
		_god_rays.append(mi)


func god_ray_factor() -> float:
	var clearish := 1.0 - float(CLOUD_COVER.get(_state, 0.3)) * 0.75
	if _state in ["rain", "storm"]:
		clearish = 0.0
	return dawn_dusk_factor(_tod) * clearish


func _update_god_rays() -> void:
	var factor := god_ray_factor()
	_god_ray_mat.albedo_color.a = factor * 0.05
	# Sun azimuth swings east (dawn) to west (dusk) like main.gd's sun.
	var sun_ang := (_tod - 0.25) * TAU
	var sun_dir := Vector3(cos(sun_ang), 0, -0.55).normalized()
	for i in _god_rays.size():
		var mi := _god_rays[i] as MeshInstance3D
		mi.visible = factor > 0.02
		var spread := (float(i) - 3.0) * 16.0
		var side := Vector3(-sun_dir.z, 0, sun_dir.x)
		mi.position = sun_dir * 95.0 + side * spread \
			+ Vector3(0, 26.0, 0)
		mi.rotation = Vector3(sun_dir.z * 0.85, 0, -sun_dir.x * 0.85)


func _build_rainbow() -> void:
	_rainbow_mat = StandardMaterial3D.new()
	_rainbow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rainbow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rainbow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_rainbow_mat.vertex_color_use_as_albedo = true
	_rainbow_mat.albedo_color = Color(1, 1, 1, 0)
	_rainbow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_rainbow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var band_colors: Array = [Color(1, 0.25, 0.2), Color(1, 0.55, 0.15),
		Color(1, 0.85, 0.2), Color(0.35, 0.85, 0.35), Color(0.25, 0.55, 1),
		Color(0.4, 0.3, 0.9), Color(0.65, 0.3, 0.9)]
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var segments := 48
	var radius := 150.0
	var band_w := 2.6
	for band in band_colors.size():
		var r0 := radius - float(band) * band_w
		var r1 := r0 - band_w
		for i in segments:
			var a0 := PI * float(i) / float(segments)
			var a1 := PI * float(i + 1) / float(segments)
			var fade0 := sin(a0)
			var fade1 := sin(a1)
			var quad: Array = [
				Vector3(cos(a0) * r0, sin(a0) * r0, 0),
				Vector3(cos(a1) * r0, sin(a1) * r0, 0),
				Vector3(cos(a1) * r1, sin(a1) * r1, 0),
				Vector3(cos(a0) * r0, sin(a0) * r0, 0),
				Vector3(cos(a1) * r1, sin(a1) * r1, 0),
				Vector3(cos(a0) * r1, sin(a0) * r1, 0)]
			var fades: Array = [fade0, fade1, fade1, fade0, fade1, fade0]
			for j in quad.size():
				verts.append(quad[j])
				var c: Color = band_colors[band]
				c.a = float(fades[j]) * 0.55
				colors.append(c)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _rainbow_mat)
	_rainbow = MeshInstance3D.new()
	_rainbow.name = "Rainbow"
	_rainbow.mesh = mesh
	_rainbow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rainbow.visible = false
	_rainbow.custom_aabb = AABB(Vector3(-220, -10, -220),
		Vector3(440, 240, 440))
	_sky.add_child(_rainbow)


## Rain/storm clearing in daylight starts a rainbow; also callable by hand.
func notify_weather_transition(from_state: String, to_state: String) -> void:
	if from_state in ["rain", "storm"] and to_state in ["clear", "cloudy"] \
			and sun_elevation(_tod) > 0.08:
		force_rainbow()


func force_rainbow() -> void:
	_ensure_built()
	if _rainbow_t < 0.0:
		rainbow_started.emit()
	_rainbow_t = 0.0
	_rainbow.visible = true


func rainbow_alpha() -> float:
	if _rainbow_t < 0.0:
		return 0.0
	var fade_in := clampf(_rainbow_t / 6.0, 0.0, 1.0)
	var fade_out := clampf((50.0 - _rainbow_t) / 12.0, 0.0, 1.0)
	return minf(fade_in, fade_out)


func _update_rainbow(delta: float) -> void:
	if _rainbow_t < 0.0:
		return
	_rainbow_t += delta
	if _rainbow_t >= 50.0:
		_rainbow_t = -1.0
		_rainbow.visible = false
		return
	_rainbow_mat.albedo_color.a = rainbow_alpha()
	# Arc stands opposite the sun, centred on the focus.
	var sun_ang := (_tod - 0.25) * TAU
	var away := Vector3(-cos(sun_ang), 0, 0.55).normalized()
	_rainbow.position = away * 130.0 + Vector3(0, -4.0, 0)
	_rainbow.rotation.y = atan2(away.x, away.z)


const AURORA_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float hue_shift = 0.0;
void vertex() {
	VERTEX.z += sin(UV.x * 9.0 + TIME * 0.35) * 14.0;
	VERTEX.y += sin(UV.x * 5.0 - TIME * 0.22) * 6.0;
}
void fragment() {
	float rays = 0.55 + 0.45 * sin(UV.x * 90.0 + sin(UV.x * 14.0 + TIME * 0.4) * 3.0);
	float vert = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.45, UV.y);
	float edge = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
	vec3 col = mix(vec3(0.15, 1.0, 0.55), vec3(0.55, 0.3, 1.0),
		clamp(UV.y + hue_shift, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = strength * rays * vert * edge * 0.6;
}
"""


func _build_aurora() -> void:
	for i in 3:
		var shader := Shader.new()
		shader.code = AURORA_SHADER
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("hue_shift", float(i) * 0.22)
		var plane := PlaneMesh.new()
		plane.size = Vector2(460.0 - float(i) * 70.0, 74.0)
		plane.subdivide_width = 48
		plane.subdivide_depth = 6
		plane.orientation = PlaneMesh.FACE_Z
		plane.material = mat
		var mi := MeshInstance3D.new()
		mi.name = "Aurora"
		mi.mesh = plane
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(float(i - 1) * 40.0, 150.0 + float(i) * 26.0,
			-330.0 - float(i) * 40.0)
		mi.rotation.x = deg_to_rad(-18.0)
		mi.custom_aabb = AABB(Vector3(-320, -90, -80), Vector3(640, 220, 160))
		_sky.add_child(mi)
		_aurora.append(mi)
		_aurora_mats.append(mat)


## Rare: roughly one clear night in nine (deterministic per day), stronger
## in winter / on high floors. force_aurora() overrides for events/tests.
func aurora_factor() -> float:
	var night := night_factor(_tod)
	if night < 0.55 or _state in ["rain", "storm", "fog"]:
		return _aurora_forced * night
	var rare := 1.0 if (_day * 7 + 3) % 9 == 0 else 0.0
	var season_boost := 1.0 if _season == "winter" else 0.55
	var floor_boost := 1.0 + float(maxi(0, _floor_num - 1)) * 0.2
	var cover := 1.0 - float(CLOUD_COVER.get(_state, 0.3)) * 0.7
	return clampf(maxf(rare * season_boost * floor_boost * cover,
		_aurora_forced) * night, 0.0, 1.0)


func force_aurora(strength: float = 1.0) -> void:
	_aurora_forced = clampf(strength, 0.0, 1.0)


# ------------------------------------------- stars / moon / shooting / shimmer

const MOON_SHADER := """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
uniform float phase : hint_range(0.0, 1.0) = 0.5;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0],
		INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	if (r > 1.0) { discard; }
	float c = cos(phase * 6.2831853);
	float term = c * sqrt(max(0.0, 1.0 - uv.y * uv.y));
	bool lit = phase < 0.5 ? uv.x > term : uv.x < -term;
	float crater = 0.975 + 0.025 * sin(uv.x * 13.0 + uv.y * 7.0) * sin(uv.y * 11.0 - uv.x * 5.0);
	vec3 lit_col = vec3(0.96, 0.94, 0.86) * crater;
	vec3 dark_col = vec3(0.10, 0.12, 0.20);
	ALBEDO = lit ? lit_col : dark_col;
	ALPHA = lit ? 1.0 : 0.35;
}
"""


func _build_stars_and_moon() -> void:
	_star_mat = _soft_mat(Color(0.9, 0.93, 1.0, 0.0), false, true)
	var count := int(round(420.0 * quality))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count
	var quad := QuadMesh.new()
	quad.size = Vector2(1.6, 1.6)
	quad.material = _star_mat
	mm.mesh = quad
	for i in count:
		var az := _rng.randf() * TAU
		var el := asin(_rng.randf_range(0.06, 1.0))
		var pos := Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el)) * 390.0
		var sc := _rng.randf_range(0.5, 1.6)
		var z_axis := -pos.normalized()
		var x_axis := Vector3.UP.cross(z_axis)
		x_axis = x_axis.normalized() if x_axis.length() > 0.01 \
			else Vector3.RIGHT
		var y_axis := z_axis.cross(x_axis).normalized()
		mm.set_instance_transform(i, Transform3D(
			Basis(x_axis * sc, y_axis * sc, z_axis), pos))
	_stars = MultiMeshInstance3D.new()
	_stars.name = "Stars"
	_stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stars.multimesh = mm
	_stars.custom_aabb = AABB(Vector3(-420, -60, -420), Vector3(840, 520, 840))
	_sky.add_child(_stars)
	var shader := Shader.new()
	shader.code = MOON_SHADER
	_moon_mat = ShaderMaterial.new()
	_moon_mat.shader = shader
	var moon_quad := QuadMesh.new()
	moon_quad.size = Vector2(30.0, 30.0)
	moon_quad.material = _moon_mat
	_moon = MeshInstance3D.new()
	_moon.name = "Moon"
	_moon.mesh = moon_quad
	_moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_moon.custom_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	_sky.add_child(_moon)


func _build_shooting_stars() -> void:
	for i in 6:
		var mi := MeshInstance3D.new()
		mi.name = "ShootingStar"
		var box := BoxMesh.new()
		box.size = Vector3(0.16, 0.16, 13.0)  # length on Z: look_at aims -Z
		box.material = _soft_mat(Color(0.95, 0.97, 1.0, 0.0), false, true)
		box.material.albedo_texture = null
		mi.mesh = box
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		_sky.add_child(mi)
		_shooting.append({"node": mi, "vel": Vector3.ZERO,
			"life": 0.0, "max_life": 1.0})


func force_shooting_star(start_azimuth: float = INF) -> bool:
	_ensure_built()
	for entry in _shooting:
		if float(entry.life) <= 0.0:
			var az := _rng.randf() * TAU if start_azimuth == INF else start_azimuth
			var start := Vector3(cos(az) * 240.0,
				_rng.randf_range(135.0, 205.0), sin(az) * 240.0)
			# Tangential heading: streak crosses the sky, never foreshortens.
			var side_sign := 1.0 if _rng.randf() < 0.5 else -1.0
			var heading := Vector3(-sin(az) * side_sign,
				_rng.randf_range(-0.4, -0.22),
				cos(az) * side_sign).normalized()
			entry.vel = heading * _rng.randf_range(150.0, 230.0)
			entry.life = 1.1
			entry.max_life = 1.1
			var node := entry.node as MeshInstance3D
			node.position = start
			node.visible = true
			var look := start + (entry.vel as Vector3)
			node.look_at_from_position(start, look, Vector3.UP)
			shooting_star_spawned.emit()
			return true
	return false


func _update_shooting_stars(delta: float) -> void:
	var active := 0
	for entry in _shooting:
		if float(entry.life) > 0.0:
			active += 1
			entry.life = float(entry.life) - delta
			var node := entry.node as MeshInstance3D
			node.position += (entry.vel as Vector3) * delta
			var f := clampf(float(entry.life) / float(entry.max_life), 0.0, 1.0)
			var mat := (node.mesh as BoxMesh).material as StandardMaterial3D
			mat.albedo_color.a = sin(f * PI) * 0.9
			if float(entry.life) <= 0.0:
				node.visible = false
	if night_factor(_tod) > 0.6 and _state in ["clear", "cloudy"]:
		_shoot_wait -= delta
		if _shoot_wait <= 0.0:
			_shoot_wait = _rng.randf_range(7.0, 22.0)
			force_shooting_star()


const SHIMMER_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float shimmer_strength : hint_range(0.0, 1.0) = 0.0;
uniform float shimmer_speed = 2.0;
uniform float shimmer_scale = 8.0;
void fragment() {
	float wave = sin(UV.y * shimmer_scale * 6.2831 - TIME * shimmer_speed * 4.0
		+ sin(UV.x * 12.0 + TIME) * 1.5);
	float edge = smoothstep(0.0, 0.25, UV.x) * smoothstep(1.0, 0.75, UV.x)
		* smoothstep(0.0, 0.2, UV.y) * smoothstep(1.0, 0.6, UV.y);
	ALBEDO = vec3(1.0, 0.9, 0.75);
	ALPHA = shimmer_strength * edge * (0.05 + 0.05 * wave);
}
"""


## Transparent wavy plane over hot sand / lava. Billboarded around Y by
## look_at in update when a camera position is supplied via focus.
func register_shimmer_plane(pos: Vector3, size: Vector2) -> MeshInstance3D:
	_ensure_built()
	var shader := Shader.new()
	shader.code = SHIMMER_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = mat
	var mi := MeshInstance3D.new()
	mi.name = "HeatShimmer"
	mi.mesh = quad
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_shimmer_planes.append(mi)
	return mi


# -------------------------------------------------------------------- update

func update_fx(delta: float, ctx: Dictionary = {}) -> Dictionary:
	_ensure_built()
	_apply_context(ctx)
	_time += delta
	_sky.position = Vector3(_focus.x, 0.0, _focus.z)
	_update_wind(delta)
	_update_sway_nodes()
	_cloud_accum += delta
	if _cloud_accum >= 0.1:
		_refresh_cloud_transforms(_cloud_accum)
		_cloud_accum = 0.0
	_update_cloud_look()
	_update_fog_banks(delta)
	_update_particle_fields()
	_update_lightning(delta)
	_update_fires()
	_update_god_rays()
	_update_rainbow(delta)
	_update_aurora_stars_moon()
	_update_shooting_stars(delta)
	_update_shimmer()
	return snapshot()


func _update_cloud_look() -> void:
	var cover := float(CLOUD_COVER.get(_state, 0.3))
	var storm_dark := 1.0 if _state == "storm" else (0.45 if _state == "rain"
		else 0.0)
	var night := night_factor(_tod)
	var dusk := dawn_dusk_factor(_tod)
	var base := Color(1, 1, 1).lerp(Color(0.23, 0.26, 0.36), storm_dark)
	base = base.lerp(Color(1.0, 0.72, 0.52), dusk * (1.0 - storm_dark) * 0.55)
	base = base.lerp(Color(0.16, 0.19, 0.30), night * 0.8)
	base.a = clampf(0.34 + cover * 0.42, 0.0, 0.82)
	_cloud_mat.albedo_color = base


func storm_darkening() -> float:
	match _state:
		"storm":
			return 1.0
		"rain":
			return 0.5
		"cloudy":
			return 0.22
		"fog":
			return 0.3
	return 0.0


func _update_fog_banks(delta: float) -> void:
	var target := 0.05
	match _state:
		"fog":
			target = 0.42
		"rain":
			target = 0.20
		"storm":
			target = 0.24
		"cloudy":
			target = 0.11
	target += dawn_dusk_factor(_tod) * 0.08
	if _biome in ["forest", "mill"]:
		target += 0.06
	_fog_mat.albedo_color = Color(0.78, 0.83, 0.9).lerp(
		Color(0.30, 0.34, 0.46), night_factor(_tod) * 0.75)
	_fog_mat.albedo_color.a = clampf(target * 0.62, 0.0, 0.36)
	for entry in _fog_banks:
		var node := entry.node as MeshInstance3D
		node.visible = target > 0.06
		node.position += _wind_dir * delta * (0.5 + _gust01 * 1.6)
		node.position.x = fposmod(node.position.x + 260.0, 520.0) - 260.0
		node.position.z = fposmod(node.position.z + 260.0, 520.0) - 260.0
		node.position.y = float(entry.base_y) \
			+ sin(_time * 0.16 + float(entry.phase)) * 1.1


func _update_aurora_stars_moon() -> void:
	var aurora := aurora_factor()
	for i in _aurora.size():
		(_aurora[i] as MeshInstance3D).visible = aurora > 0.02
		(_aurora_mats[i] as ShaderMaterial).set_shader_parameter(
			"strength", aurora * (1.0 - float(i) * 0.22))
	var cover := float(CLOUD_COVER.get(_state, 0.3))
	_star_mat.albedo_color.a = night_factor(_tod) * (1.0 - cover * 0.85) * 0.95
	var mp := moon_phase(_day)
	_moon_mat.set_shader_parameter("phase", float(mp.phase))
	var moon_ang := (_tod - 0.25) * TAU + PI
	var moon_pos := Vector3(cos(moon_ang) * 0.8, sin(moon_ang) * 0.62,
		-0.85).normalized() * 370.0
	_moon.position = moon_pos
	_moon.visible = moon_pos.y > -12.0


func _update_shimmer() -> void:
	var data := heat_shimmer_data()
	for mi in _shimmer_planes:
		var node := mi as MeshInstance3D
		if not is_instance_valid(node):
			continue
		node.visible = float(data.strength) > 0.03
		var mat := (node.mesh as QuadMesh).material as ShaderMaterial
		var u: Dictionary = data.uniforms
		for key in u:
			mat.set_shader_parameter(key, u[key])
		# Face the focus around Y so the sheet reads from the player side.
		var to_focus := _focus - node.position
		if Vector2(to_focus.x, to_focus.z).length() > 0.5:
			node.rotation.y = atan2(to_focus.x, to_focus.z)


## Everything the coordinator needs for one frame, in one dict.
func snapshot() -> Dictionary:
	var sway := sway_data()
	var season_v := season_visuals(_season, _biome, _floor_num)
	var mp := moon_phase(_day)
	return {
		"weather_state": _state, "biome": _biome, "season": _season,
		"wind_dir": sway.wind_dir, "wind_vector": sway.wind_vector,
		"wind_speed": sway.wind_speed, "gust01": _gust01,
		"grass_sway_amp": sway.grass_sway_amp,
		"grass_sway_freq": sway.grass_sway_freq,
		"tree_sway_amp": sway.tree_sway_amp,
		"tree_sway_freq": sway.tree_sway_freq,
		"cloud_cover": float(CLOUD_COVER.get(_state, 0.3)),
		"storm_darkening": storm_darkening(),
		"fog_bank_alpha": _fog_mat.albedo_color.a if _fog_mat else 0.0,
		"lightning_flash": _flash,
		"thunder_pending_s": maxf(_thunder_in, 0.0),
		"particle_profile": biome_particle_profile(_biome, _season),
		"season_visuals": season_v,
		"snow_cover": season_v.snow_cover,
		"leaf_color": season_v.leaf_color,
		"heat_shimmer": heat_shimmer_data(),
		"god_ray_factor": god_ray_factor(),
		"rainbow_alpha": rainbow_alpha(),
		"aurora_factor": aurora_factor(),
		"moon_phase": mp.phase, "moon_name": mp.name,
		"moon_illumination": mp.illumination, "moonlight": mp.moonlight,
		"night_factor": night_factor(_tod),
		"fire_count": _fires.size(),
		"item_count": item_count(),
	}
