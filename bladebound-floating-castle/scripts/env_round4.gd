class_name BBEnvRound4
extends Node3D
## Bladebound environment round 4 (Lane T1): the final ENVIRONMENT-500
## items — 106 planned + 21 partials = 127 flips to done. 126 are
## authored sites/drivers here (visible geometry, particles, sky/light
## rigs, procedural audio); #344 ecosystem catalog is flipped by main.gd
## populating the forest/mountain/cave biomes (PARTIALS_WIRED).
## Conditional features are context-gated in set_context (weather,
## season, time of day, wetness, wind, day-of-year): hail/sleet/
## snow/ash follow the player, sky sites ride the focus, light items
## (429-436, 445-448) drive one shared fill light + adaptation overlay
## with a named factor each, snowfall accumulates/melts as state,
## stream babble pitch follows flow, pine-wind gain follows gusts.
##
## Perf: 1-3 draw nodes per site, visibility_range_end culling
## (140-220 m ground, sky/follow sites conditional), shadows only on
## hero formations, one _process over a small anim registry skipped
## beyond 240 m, 8 procedural audio players distance-faded.
##
## Coordinator hook (main.gd):
##   env_round4 = EnvRound4Ref.new(); add_child(env_round4)
##   colliders.append_array(env_round4.build())
##   env_round4.set_context({season, weather_state, rain01,
##       time_of_day, focus, wetness, wind_exposure, day_of_year,
##       temperature_c, lightning_flash})

const Terrain = preload("res://scripts/terrain.gd")

const ITEMS := [
	# Terrain (12 planned)
	[98, "playa cracked flats"], [99, "yardang wind ridges"],
	[101, "canyon side alcoves"], [102, "amphitheatre cliff bowls"],
	[103, "scree runout tongues"], [104, "rock glacier creep lobes"],
	[105, "protalus ramparts"], [106, "nivation hollows"],
	[107, "blockfield felsenmeer"], [108, "tors and clitter slopes"],
	[109, "dry valley chalk coombes"],
	[110, "spring-line scarp foot benches"],
	# Ground (2 partial + 2 planned)
	[152, "boulder field scatter"], [153, "glacial erratics"],
	[173, "rock varnish desert patina"],
	[178, "alpine cushion plant mats ground"],
	# Water (1 partial + 7 planned)
	[199, "waterfall data"], [257, "heron stalking shallows"],
	[258, "kingfisher dive splashes"], [259, "water boatmen rowing"],
	[260, "snail trails on wet rock"],
	[261, "algae slick green stones"],
	[262, "iron bacteria orange seeps"],
	[263, "spring boil sand volcanoes"],
	# Elements / weather (4 partial + 24 planned)
	[275, "heat shimmer over hot ground"],
	[302, "tree crown sway gusts"], [307, "prescribed burn patchwork"],
	[314, "hail showers bouncing"],
	[315, "sleet and freezing rain glaze"],
	[316, "snowfall accumulation rate"],
	[317, "rime ice on windward trees"],
	[318, "hoar frost crystal fields"],
	[319, "spring thaw drip everywhere"],
	[320, "summer heat haze distance"],
	[321, "autumn first frost mornings"],
	[322, "winter short day light angle"],
	[323, "monsoon cloudburst deluge"],
	[324, "dry lightning fire starts"],
	[325, "temperature inversion smoke layer"],
	[326, "katabatic cold drainage winds"],
	[327, "sea breeze front clouds"],
	[328, "mountain wave rotor clouds"],
	[329, "pollen allergy haze valleys"],
	[330, "dust motes in sun shafts"],
	[331, "ash fall from distant eruption"],
	[332, "meteor shower nights"], [334, "zodiacal light dawn"],
	[335, "green flash sunset"], [336, "belt of venus twilight arch"],
	[337, "earth shadow rising east"], [338, "fog bow white rainbows"],
	[339, "brocken spectre on mist"],
	# Vegetation (8 partial incl. 344 wired in main + 27 planned)
	[352, "deadwood scatter"], [353, "mushroom scatter"],
	[354, "burrow scatter rules"], [355, "mound scatter rules"],
	[373, "moss carpets forest floor"],
	[377, "orchid meadows chalk"], [382, "rice terrace green steps"],
	[384, "olive groves silver leaves"],
	[389, "wind pruned flag trees"], [391, "alpine flower cushions"],
	[392, "edelweiss rock ledges"], [393, "saxifrage cliff rosettes"],
	[395, "wisteria draped pergolas"],
	[396, "mistletoe balls winter trees"],
	[397, "fungal brackets on logs"], [399, "puffball spore clouds"],
	[400, "lichen beards old pines"], [401, "tree root buttresses"],
	[402, "fallen nurse logs seedlings"],
	[403, "stump sprout coppice stools"],
	[404, "pollarded willow rows"],
	[405, "charcoal burn platforms flora"],
	[406, "grazing lawns short turf"], [407, "rabbit cropped banks"],
	[408, "deer browse line hedges"], [409, "wild boar rootled soil"],
	[411, "ant hill thatch mounds"], [412, "termite cathedral mounds"],
	[413, "bee orchid mimic flowers"],
	[414, "night scented jasmine hedges"],
	[416, "touch-me-not seed pods"], [417, "burdock burrs on paths"],
	[418, "nettle beds nutrient soil"],
	[420, "dandelion clock seed heads"],
	# Sky / light (2 partial + 19 planned)
	[429, "twilight blue hour"], [430, "golden hour long shadows"],
	[431, "midday white light"], [432, "overcast diffuse soft light"],
	[433, "storm green-grey light"], [434, "snow bounce fill light"],
	[435, "forest canopy dapple light"],
	[436, "cave darkness adaptation"],
	[438, "lantern glow pools night"],
	[439, "village window lights dusk"],
	[445, "eclipse shadow events"],
	[446, "solstice sun path extremes"],
	[447, "equinox equal day night"],
	[448, "polar day summer nights"], [449, "alpenglow pink peaks"],
	[450, "earthshine crescent moon"],
	[451, "sun pillar ice crystals"], [452, "parhelion mock suns"],
	[453, "sky gradient pollution glow towns"],
	[454, "lightning lit cloud interiors"],
	[455, "rainbow opposite sun position"],
	# Particles (2 partial + 9 planned)
	[467, "snowflake particles"], [468, "blowing sand particles"],
	[471, "butterfly swarm particles"],
	[472, "midge clouds over water"], [473, "bat flight dusk particles"],
	[474, "bird flock murmuration"], [476, "spray at wave impacts"],
	[477, "drip splash cave pools"],
	[478, "dust devil particle column"],
	[479, "heat shimmer particle distortion"],
	[480, "magic arcane motes zones"],
	# Sound / life (2 partial + 6 planned)
	[491, "cuckoo calls spring"], [492, "woodpecker drumming"],
	[493, "cicada summer chorus"], [495, "wolf howls distant hills"],
	[496, "deer bark alarm calls"],
	[497, "stream babble pitch by flow"],
	[499, "cave drip echo reverb"], [500, "wind gusts in pines sound"],
]

## Partial flipped by main.gd wiring in this lane (not a site here):
## 344 ecosystem catalog — main populates forest/mountain/cave biomes.
const PARTIALS_WIRED := [344]

const FLOW_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 tint : source_color = vec4(0.9, 0.97, 1.0, 0.75);
uniform float speed = 1.6;
uniform float density = 7.0;
void fragment() {
	float streak = sin((UV.y * density - TIME * speed) * 6.2831
		+ sin(UV.x * 22.0) * 1.4) * 0.5 + 0.5;
	float edge = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * edge * (0.35 + 0.65 * streak * streak);
}
"""
const SOFT_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 tint : source_color = vec4(0.95, 0.95, 0.97, 0.3);
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = tint.rgb;
	ALPHA = tint.a * smoothstep(1.0, 0.2, d);
}
"""
## Heat shimmer: wavy transparent sheet (refraction fake) whose
## strength uniform is driven by the shimmer factor in set_context.
const SHIMMER_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 tint : source_color = vec4(1.0, 0.96, 0.88, 0.16);
uniform float strength = 0.0;
void fragment() {
	float w = sin(UV.x * 46.0 + TIME * 3.1 + sin(UV.y * 30.0
		- TIME * 2.2) * 2.4) * 0.5 + 0.5;
	float edge = smoothstep(0.0, 0.25, UV.x) * smoothstep(1.0, 0.75, UV.x)
		* smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.7, UV.y);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * strength * edge * (0.35 + 0.65 * w * w);
}
"""
## Crown sway: vertex sway scaled by gust uniform (302).
const SWAY_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float gust = 0.08;
void vertex() {
	float ph = MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.53;
	float lift = max(VERTEX.y + 0.5, 0.0);
	VERTEX.x += sin(TIME * 1.7 + ph) * gust * lift;
	VERTEX.z += cos(TIME * 1.3 + ph) * gust * 0.6 * lift;
}
void fragment() { ALBEDO = tint.rgb * COLOR.rgb; ROUGHNESS = 0.9; }
"""

var _built := false
var _t := 0.0
var _focus := Vector3.ZERO
var _ctx := {"season": "spring", "weather_state": "clear", "rain01": 0.0,
	"time_of_day": 0.42, "wetness": 0.0, "wind_exposure": 0.4,
	"day_of_year": 80, "temperature_c": 18.0, "lightning_flash": 0.0}
var _anim: Array = []
var _ctx_nodes: Dictionary = {}
var _ctx_mats: Dictionary = {}
var _sites: Dictionary = {}
var _colliders: Array = []
var _mat_cache: Dictionary = {}
var _mesh_cache: Dictionary = {}
var _sky_sites: Dictionary = {}    # register -> direction (unit)
var _follow_sites: Dictionary = {} # register -> offset from focus
var _audio: Dictionary = {}        # kind -> AudioStreamPlayer3D
var _factors: Dictionary = {}
var _fill: DirectionalLight3D
var _overlay: ColorRect
var _adapt := 0.0        # cave darkness adaptation 0..1 (436)
var _snow_accum := 0.0   # snowfall accumulation state 0..1 (316)
var _snow_caps: Array = []
var _shimmer_mats: Array = []
var _sway_mat: ShaderMaterial
var _cloud_lit_mat: StandardMaterial3D
var _lantern_lights: Array = []


func validate() -> Dictionary:
	var seen := {}
	var dupes := 0
	for it in ITEMS:
		if seen.has(it[0]):
			dupes += 1
		seen[it[0]] = true
	return {"items": ITEMS.size(), "dupes": dupes,
		"sites_built": _sites.size(), "built": _built,
		"anim_entries": _anim.size(), "colliders": _colliders.size(),
		"partials_wired": PARTIALS_WIRED.size(),
		"audio_players": _audio.size(), "factors": _factors.duplicate(),
		"snow_accum": _snow_accum, "adapt": _adapt}


func summary() -> Dictionary:
	var draws := 0
	var nodes := 0
	var stack: Array = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		nodes += 1
		if n is MeshInstance3D or n is MultiMeshInstance3D \
				or n is GPUParticles3D:
			draws += 1
		for c in n.get_children():
			stack.append(c)
	var v := validate()
	v["nodes"] = nodes
	v["draw_nodes_total"] = draws
	return v


func site_for(register_no: int) -> Node3D:
	return _sites.get(register_no, null)


func audio_for(kind: String) -> AudioStreamPlayer3D:
	return _audio.get(kind, null)


func factor(kind: String) -> float:
	return float(_factors.get(kind, 0.0))


# ---- shared helpers ---------------------------------------------------

func _mat(color: Color, rough: float = 0.92, emission: float = 0.0,
		vc: bool = false) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%s" % [color, rough, emission, vc]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	# Default metallic_specular 0.5 = white sun sheen on flat ground
	# discs/patches at grazing angles (B2). Glossy (low rough) keeps
	# some sheen for water/ice.
	m.metallic_specular = clampf(0.55 - rough * 0.5, 0.08, 0.5)
	if color.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.render_priority = 1
	if vc:
		m.vertex_color_use_as_albedo = true
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = Color(color.r, color.g, color.b)
		m.emission_energy_multiplier = emission
	_mat_cache[key] = m
	return m


func _vc(rough: float = 0.92, emission: float = 0.0) -> StandardMaterial3D:
	return _mat(Color.WHITE, rough, emission, true)


func _unshaded(color: Color, vc: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.vertex_color_use_as_albedo = vc
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _shader_mat(code: String, tint: Color,
		extra: Dictionary = {}) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tint", tint)
	for k in extra:
		m.set_shader_parameter(k, extra[k])
	return m


func _box() -> BoxMesh:
	if not _mesh_cache.has("box"):
		var b := BoxMesh.new()
		b.size = Vector3.ONE
		_mesh_cache["box"] = b
	return _mesh_cache["box"]


func _sph() -> SphereMesh:
	if not _mesh_cache.has("sph"):
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		s.radial_segments = 10
		s.rings = 6
		_mesh_cache["sph"] = s
	return _mesh_cache["sph"]


func _cyl(top_r: float, sides: int = 9) -> CylinderMesh:
	var key := "cyl|%.3f|%d" % [top_r, sides]
	if not _mesh_cache.has(key):
		var c := CylinderMesh.new()
		c.top_radius = top_r
		c.bottom_radius = 0.5
		c.height = 1.0
		c.radial_segments = sides
		_mesh_cache[key] = c
	return _mesh_cache[key]


func _disc(sides: int = 18) -> CylinderMesh:
	return _cyl(0.5, sides)


func _quad() -> PlaneMesh:
	if not _mesh_cache.has("quad"):
		var q := PlaneMesh.new()
		q.size = Vector2.ONE
		_mesh_cache["quad"] = q
	return _mesh_cache["quad"]


func _torus(inner: float, outer: float) -> TorusMesh:
	var key := "tor|%.2f|%.2f" % [inner, outer]
	if not _mesh_cache.has(key):
		var t := TorusMesh.new()
		t.inner_radius = inner
		t.outer_radius = outer
		t.rings = 40
		t.ring_segments = 8
		_mesh_cache[key] = t
	return _mesh_cache[key]


func _xf(pos: Vector3, scale: Vector3, rot := Vector3.ZERO) -> Transform3D:
	# R*S (local-axis scale). Basis.scaled() scales in parent axes and
	# stretches rotated elongated instances (fallen logs) vertically.
	return Transform3D(Basis.from_euler(rot) * Basis.from_scale(scale), pos)


func _site(register_no: int, site_name: String, pos: Vector3,
		range_m: float = 180.0) -> Node3D:
	var s := Node3D.new()
	s.name = "R4_%d_%s" % [register_no, site_name]
	s.position = pos
	s.set_meta("visibility_range", range_m)
	add_child(s)
	_sites[register_no] = s
	return s


func _gy(x: float, z: float) -> float:
	return Terrain.height(x, z)


func _site_g(register_no: int, site_name: String, xz: Vector2,
		range_m: float = 180.0, dy: float = 0.0) -> Node3D:
	return _site(register_no, site_name,
		Vector3(xz.x, _gy(xz.x, xz.y) + dy, xz.y), range_m)


func _range_of(parent: Node) -> float:
	var p: Node = parent
	while p:
		if p.has_meta("visibility_range"):
			return float(p.get_meta("visibility_range"))
		p = p.get_parent()
	return 180.0


func _mm(parent: Node3D, mesh: Mesh, xforms: Array, colors: Array,
		mat: Material, shadow: bool = false) -> MultiMeshInstance3D:
	if xforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i % colors.size()])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	# Instance colours with alpha < 1 (glow pools, shadow strips,
	# foam, chalk) were rendered SOLID because the shared _vc
	# material is opaque: pale discs/strips on the ground (B2).
	# Swap in a transparent duplicate for those batches only.
	if mat is StandardMaterial3D \
			and (mat as StandardMaterial3D).transparency \
				== BaseMaterial3D.TRANSPARENCY_DISABLED:
		for c in colors:
			if (c as Color).a < 0.999:
				var dup := (mat as StandardMaterial3D).duplicate() \
					as StandardMaterial3D
				dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				dup.depth_draw_mode = \
					BaseMaterial3D.DEPTH_DRAW_DISABLED
				dup.render_priority = 1
				mat = dup
				break
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
		if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = _range_of(parent)
	mmi.visibility_range_end_margin = 18.0
	var aabb := AABB()
	for i in xforms.size():
		aabb = aabb.expand((xforms[i] as Transform3D).origin)
	mmi.custom_aabb = aabb.grow(16.0)
	parent.add_child(mmi)
	return mmi


func _one(parent: Node3D, mesh: Mesh, pos: Vector3, scale: Vector3,
		mat: Material, rot := Vector3.ZERO,
		shadow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
		if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = _range_of(parent)
	mi.visibility_range_end_margin = 18.0
	parent.add_child(mi)
	return mi


func _particles(parent: Node3D, pos: Vector3, amount: int, color: Color,
		size: float, vel: Vector3, gravity: Vector3, spread: float,
		lifetime: float, extents: Vector3) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.position = pos
	gp.amount = amount
	gp.lifetime = lifetime
	gp.preprocess = lifetime
	gp.visibility_aabb = AABB(-extents - Vector3(8, 8, 8),
		(extents + Vector3(8, 8, 8)) * 2.0)
	var pm := ParticleProcessMaterial.new()
	pm.direction = vel.normalized() if vel.length() > 0.01 else Vector3.UP
	pm.initial_velocity_min = vel.length() * 0.7
	pm.initial_velocity_max = vel.length() * 1.3
	pm.spread = spread
	pm.gravity = gravity
	pm.scale_min = size * 0.7
	pm.scale_max = size * 1.4
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.color = color
	gp.process_material = pm
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 7
	sm.rings = 4
	sm.material = _mat(Color(1, 1, 1, color.a), 1.0)
	gp.draw_pass_1 = sm
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gp.visibility_range_end = _range_of(parent)
	parent.add_child(gp)
	return gp


func _scatter(site: Node3D, count: int, radius: float, seed_off: int,
		smin: float, smax: float, y_lift: float = 0.0,
		flat_y: bool = false, squash_y: float = 1.0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 83000 + seed_off
	var out: Array = []
	for i in count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius
		var lx := cos(a) * r
		var lz := sin(a) * r
		var wy := site.position.y if flat_y else \
			_gy(site.position.x + lx, site.position.z + lz)
		var s := rng.randf_range(smin, smax)
		out.append(_xf(Vector3(lx, wy - site.position.y + y_lift, lz),
			Vector3(s, s * squash_y, s), Vector3(0, rng.randf() * TAU, 0)))
	return out


func _vary(base: Color, count: int, seed_off: int,
		amt: float = 0.11) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 84000 + seed_off
	var out: Array = []
	for i in count:
		var f := 1.0 + rng.randf_range(-amt, amt)
		out.append(Color(clampf(base.r * f, 0, 1), clampf(base.g * f, 0, 1),
			clampf(base.b * f, 0, 1), base.a))
	return out


func _ctx_add(kind: String, node: Node3D, mat: Material = null,
		base_alpha: float = 1.0) -> void:
	if not _ctx_nodes.has(kind):
		_ctx_nodes[kind] = []
	_ctx_nodes[kind].append(node)
	if mat:
		if not _ctx_mats.has(kind):
			_ctx_mats[kind] = []
		_ctx_mats[kind].append([mat, base_alpha])


func _anim_add(kind: String, node: Node3D, amp: float = 1.0,
		radius: float = 0.0, phase: float = 0.0) -> void:
	_anim.append({"kind": kind, "node": node, "base": node.position,
		"base_scale": node.scale, "amp": amp, "radius": radius,
		"phase": phase})


func _collide(pos: Vector3, radius: float) -> void:
	_colliders.append({"pos": pos, "radius": radius})


## Flat patch field (ground material / soil / crust / carpet).
func _patch(register_no: int, site_name: String, xz: Vector2, count: int,
		radius: float, base: Color, patch: float, rough: float = 0.92,
		range_m: float = 170.0, alpha: float = 0.88) -> Node3D:
	var s := _site_g(register_no, site_name, xz, range_m)
	var xf := _scatter(s, count, radius, register_no, patch * 0.6,
		patch * 1.5, 0.10, false, 0.07)
	var pm := _mat(Color(1, 1, 1, alpha), rough, 0.0, true).duplicate() \
		as StandardMaterial3D
	# Depth-write: overlapping patches resolve by depth instead of
	# flipping draw order as the camera moves (B2).
	pm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	_mm(s, _disc(12), xf, _vary(base, count, register_no, 0.14), pm)
	return s


## Grove: trunk MM + canopy MM (+ accent). kind: cone/sphere/flat/bush/
## flag (wind-pruned one-sided)/pollard (knob heads)/olive (silver).
func _grove(register_no: int, site_name: String, xz: Vector2, count: int,
		radius: float, trunk_c: Color, canopy_c: Color, kind: String,
		height: float, accent_c: Color = Color(0, 0, 0, 0),
		range_m: float = 190.0, canopy_mat: Material = null) -> Node3D:
	var s := _site_g(register_no, site_name, xz, range_m)
	var rng := RandomNumberGenerator.new()
	rng.seed = 85000 + register_no
	var trunks: Array = []
	var trunk_cols: Array = []
	var canopies: Array = []
	var canopy_cols: Array = []
	var accents: Array = []
	var accent_cols: Array = []
	for i in count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius
		var lx := cos(a) * r
		var lz := sin(a) * r
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		var h := height * rng.randf_range(0.78, 1.25)
		var lean := rng.randf_range(-0.06, 0.06)
		match kind:
			"cone":
				trunks.append(_xf(Vector3(lx, wy + h * 0.22, lz),
					Vector3(0.5, h * 0.45, 0.5), Vector3(lean, 0, lean)))
				canopies.append(_xf(Vector3(lx, wy + h * 0.68, lz),
					Vector3(h * 0.52, h * 0.85, h * 0.52),
					Vector3(lean, rng.randf() * TAU, lean)))
			"flag":
				# Wind-pruned: trunk bent leeward, canopy only downwind.
				trunks.append(_xf(Vector3(lx + h * 0.14, wy + h * 0.42, lz),
					Vector3(0.42, h * 0.9, 0.42), Vector3(0, 0, -0.3)))
				canopies.append(_xf(Vector3(lx + h * 0.42, wy + h * 0.82, lz),
					Vector3(h * 0.72, h * 0.34, h * 0.5),
					Vector3(0, rng.randf() * 0.6, -0.22)))
			"pollard":
				trunks.append(_xf(Vector3(lx, wy + h * 0.34, lz),
					Vector3(0.85, h * 0.68, 0.85)))
				for k in 5:
					var pa := TAU * float(k) / 5.0
					canopies.append(_xf(Vector3(lx + cos(pa) * 0.7,
						wy + h * 0.78, lz + sin(pa) * 0.7),
						Vector3(1.15, 1.0, 1.15)))
					canopy_cols.append(canopy_c.lightened(
						rng.randf() * 0.2))
			"bush":
				canopies.append(_xf(Vector3(lx, wy + h * 0.42, lz),
					Vector3(h * 1.25, h * 0.85, h * 1.25),
					Vector3(0, rng.randf() * TAU, 0)))
			_:  # sphere / olive
				trunks.append(_xf(Vector3(lx, wy + h * 0.3, lz),
					Vector3(0.6, h * 0.6, 0.6), Vector3(lean, 0, lean)))
				canopies.append(_xf(Vector3(lx, wy + h * 0.82, lz),
					Vector3(h * 0.74, h * 0.58, h * 0.74),
					Vector3(0, rng.randf() * TAU, 0)))
		trunk_cols.append(trunk_c.lerp(Color.WHITE, rng.randf() * 0.1))
		if kind != "pollard":
			canopy_cols.append(canopy_c.lerp(
				canopy_c.lightened(0.25), rng.randf()))
		if accent_c.a > 0.0:
			for k in 3:
				accents.append(_xf(Vector3(
					lx + rng.randf_range(-0.34, 0.34) * h,
					wy + h * rng.randf_range(0.55, 0.98),
					lz + rng.randf_range(-0.34, 0.34) * h),
					Vector3.ONE * rng.randf_range(0.3, 0.58)))
				accent_cols.append(accent_c)
	if not trunks.is_empty():
		_mm(s, _cyl(0.36, 7), trunks, trunk_cols, _vc())
	var canopy_mesh: Mesh = _sph()
	if kind == "cone":
		canopy_mesh = _cyl(0.04, 9)
	_mm(s, canopy_mesh, canopies, canopy_cols,
		canopy_mat if canopy_mat else _vc())
	if not accents.is_empty():
		_mm(s, _sph(), accents, accent_cols, _vc(0.8))
	return s


## Soft translucent puffs (clouds / fog / haze / smoke).
func _puffs(parent: Node3D, specs: Array, base: Color,
		soft: bool = true) -> void:
	var xf: Array = []
	var cols: Array = []
	for sp in specs:
		xf.append(_xf(sp[0], sp[1], sp[2] if sp.size() > 2 else Vector3.ZERO))
		cols.append(base)
	_mm(parent, _sph(), xf, cols,
		_mat(Color(1, 1, 1, base.a), 1.0, 0.0, true))


# ---- terrain -----------------------------------------------------------

func _build_terrain() -> void:
	var rock := Color(0.52, 0.5, 0.47)
	var rock_d := Color(0.38, 0.37, 0.36)
	var rng := RandomNumberGenerator.new()
	# 98 playa cracked flats: pale cracked plates with curled edges and
	# dark crack seams on the east dry flat.
	var s := _site_g(98, "playa", Vector2(430, 210), 200.0)
	var xf: Array = []
	var cols: Array = []
	rng.seed = 9801
	for gx in 9:
		for gz in 9:
			var lx := (gx - 4) * 3.1 + rng.randf_range(-0.5, 0.5)
			var lz := (gz - 4) * 3.1 + rng.randf_range(-0.5, 0.5)
			var wy := _gy(s.position.x + lx, s.position.z + lz) \
				- s.position.y
			xf.append(_xf(Vector3(lx, wy + 0.07, lz),
				Vector3(2.75, 0.14, 2.75),
				Vector3(rng.randf_range(-0.05, 0.05), rng.randf() * 0.5,
					rng.randf_range(-0.05, 0.05))))
			cols.append(Color(0.86, 0.8, 0.68).lerp(
				Color(0.74, 0.66, 0.52), rng.randf()))
	_mm(s, _box(), xf, cols, _vc(0.95))
	# 99 yardang wind ridges: streamlined whaleback ridges aligned to
	# the prevailing wind (WIND_DIR), grooved flanks.
	s = _site_g(99, "yardangs", Vector2(472, -92), 220.0)
	xf = []
	cols = []
	rng.seed = 9901
	for i in 11:
		var lx := rng.randf_range(-20, 20)
		var lz := rng.randf_range(-15, 15)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		var len_m := rng.randf_range(9, 17)
		xf.append(_xf(Vector3(lx, wy + rng.randf_range(0.9, 1.7), lz),
			Vector3(len_m, rng.randf_range(2.2, 3.6), rng.randf_range(2.4, 3.6)),
			Vector3(0, -atan2(Terrain.WIND_DIR.y, Terrain.WIND_DIR.x), 0)))
		cols.append(Color(0.66, 0.55, 0.42).lerp(
			Color(0.78, 0.66, 0.5), rng.randf()))
	_mm(s, _sph(), xf, cols, _vc(), true)
	_collide(s.position, 8.0)
	# 101 canyon side alcoves: scooped hollows in a cliff wall, dark
	# backs, talus lips.
	s = _site_g(101, "canyon_alcoves", Vector2(242, -232), 210.0)
	_one(s, _box(), Vector3(0, 5.5, -3.5), Vector3(34, 13, 5),
		_mat(Color(0.58, 0.46, 0.36)), Vector3(0.06, 0.25, 0), true)
	xf = []
	cols = []
	for spec in [[-11.0, 2.6, 4.6], [-3.5, 3.6, 6.0], [4.5, 2.2, 4.0],
			[11.5, 4.4, 5.2]]:
		xf.append(_xf(Vector3(spec[0], spec[1], -0.7),
			Vector3(spec[2], spec[2] * 0.92, 1.4),
			Vector3(0, 0.25, 0)))
		cols.append(Color(0.16, 0.12, 0.1))
	_mm(s, _sph(), xf, cols, _vc(1.0))
	_mm(s, _sph(), _scatter(s, 22, 15.0, 101, 0.7, 1.8, 0.3),
		_vary(Color(0.6, 0.5, 0.4), 22, 101), _vc(), true)
	_collide(s.position + Vector3(0, 0, -3), 9.0)
	# 102 amphitheatre cliff bowl: curved tiered cliff arc, flat floor.
	s = _site_g(102, "amphitheatre", Vector2(-362, 122), 240.0)
	xf = []
	cols = []
	for tier in 3:
		for i in 15:
			var a := lerpf(-1.25, 1.25, float(i) / 14.0)
			var rad := 21.0 + tier * 4.5
			var lx := sin(a) * rad
			var lz := -cos(a) * rad + 8.0
			var h := 4.5 + tier * 4.2
			xf.append(_xf(Vector3(lx, h * 0.5 - 0.6, lz),
				Vector3(6.4, h, 4.6), Vector3(0, -a, 0)))
			cols.append(Color(0.55, 0.5, 0.44).lerp(
				Color(0.66, 0.6, 0.52), float(tier) / 2.0))
	_mm(s, _box(), xf, cols, _vc(), true)
	_one(s, _disc(20), Vector3(0, 0.12, 2), Vector3(34, 0.24, 26),
		_mat(Color(0.52, 0.6, 0.4)))
	_collide(s.position + Vector3(0, 0, -16), 10.0)
	# 103 scree runout tongues: long lobate stone tongues below cliffs,
	# coarse clasts at the toe.
	s = _site_g(103, "scree_tongues", Vector2(-182, -468), 210.0)
	xf = []
	cols = []
	rng.seed = 10301
	for tongue in 4:
		var bx := (tongue - 1.5) * 8.0
		for i in 16:
			var t := float(i) / 15.0
			var lx := bx + sin(t * 4.0 + tongue) * 1.6 \
				+ rng.randf_range(-1.2, 1.2) * (0.4 + t)
			var lz := lerpf(-11.0, 13.0, t)
			var wy := _gy(s.position.x + lx, s.position.z + lz) \
				- s.position.y
			var sz := lerpf(0.45, 1.5, t) * rng.randf_range(0.7, 1.3)
			xf.append(_xf(Vector3(lx, wy + sz * 0.3, lz),
				Vector3(sz, sz * 0.7, sz),
				Vector3(0, rng.randf() * TAU, 0)))
			cols.append(rock.lerp(rock_d, rng.randf()))
	_mm(s, _sph(), xf, cols, _vc(), true)
	# 104 rock glacier creep lobes: ridged debris tongue with
	# transverse pressure ridges and a steep front.
	s = _site_g(104, "rock_glacier", Vector2(-522, -222), 230.0)
	xf = []
	cols = []
	for i in 12:
		var t := float(i) / 11.0
		var lz := lerpf(-17.0, 15.0, t)
		var h := lerpf(5.5, 2.2, t) + sin(t * PI * 7.0) * 0.55
		xf.append(_xf(Vector3(sin(t * 3.0) * 2.5, h * 0.42, lz),
			Vector3(15.0 - t * 4.0, h, 4.4), Vector3(0, 0.5, 0)))
		cols.append(Color(0.5, 0.5, 0.52).lerp(
			Color(0.62, 0.64, 0.68), rng.randf()))
	_mm(s, _box(), xf, cols, _vc(), true)
	_mm(s, _sph(), _scatter(s, 30, 13.0, 104, 0.8, 2.0, 1.6),
		_vary(Color(0.56, 0.57, 0.6), 30, 104), _vc())
	_collide(s.position, 9.0)
	# 105 protalus ramparts: arcuate boulder ridge at a snowpatch foot.
	s = _site_g(105, "protalus", Vector2(-468, 242), 210.0)
	xf = []
	cols = []
	rng.seed = 10501
	for i in 46:
		var a := lerpf(-1.15, 1.15, float(i) / 45.0)
		var lx := sin(a) * 16.0 + rng.randf_range(-1, 1)
		var lz := cos(a) * 9.0 + rng.randf_range(-1, 1)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		var sz := rng.randf_range(0.9, 2.1)
		xf.append(_xf(Vector3(lx, wy + sz * 0.35, lz),
			Vector3(sz, sz * 0.8, sz), Vector3(0, rng.randf() * TAU, 0)))
		cols.append(rock.lerp(Color(0.66, 0.64, 0.6), rng.randf()))
	_mm(s, _sph(), xf, cols, _vc(), true)
	_one(s, _disc(16), Vector3(0, 0.3, -7), Vector3(26, 0.5, 13),
		_mat(Color(0.92, 0.95, 1.0, 0.95), 0.35))
	# 106 nivation hollows: snow-filled scoops with green flush rims.
	s = _site_g(106, "nivation", Vector2(-302, -558), 210.0)
	xf = []
	cols = []
	for spec in [[-10.0, -4.0, 13.0], [4.0, 3.0, 16.0], [13.0, -7.0, 10.0]]:
		xf.append(_xf(Vector3(spec[0], 0.22, spec[1]),
			Vector3(spec[2], 0.45, spec[2] * 0.72)))
		cols.append(Color(0.93, 0.96, 1.0))
	_mm(s, _disc(18), xf, cols, _vc(0.3))
	_mm(s, _disc(12), _scatter(s, 30, 17.0, 106, 1.6, 3.4, 0.08, false, 0.08),
		_vary(Color(0.34, 0.62, 0.34), 30, 106),
		_mat(Color(1, 1, 1, 0.85), 0.9, 0.0, true))
	# 107 blockfield felsenmeer: sea of angular frost-shattered blocks.
	s = _site_g(107, "felsenmeer", Vector2(562, 302), 220.0)
	xf = []
	cols = []
	rng.seed = 10701
	for i in 90:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 19.0
		var lx := cos(a) * r
		var lz := sin(a) * r
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		var sz := rng.randf_range(0.8, 2.4)
		xf.append(_xf(Vector3(lx, wy + sz * 0.3, lz),
			Vector3(sz, sz * rng.randf_range(0.55, 0.95), sz),
			Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU,
				rng.randf_range(-0.3, 0.3))))
		cols.append(Color(0.55, 0.54, 0.52).lerp(
			Color(0.44, 0.46, 0.5), rng.randf()))
	_mm(s, _box(), xf, cols, _vc(), true)
	_collide(s.position, 7.0)
	# 108 tors and clitter: stacked granite tor pillars + clitter apron.
	s = _site_g(108, "tors_clitter", Vector2(-422, -422), 220.0)
	xf = []
	cols = []
	rng.seed = 10801
	for tor in [[-8.0, -3.0, 7.5], [2.0, 2.0, 9.5], [10.0, -5.0, 6.0]]:
		var layers := int(tor[2] / 1.5)
		for i in layers:
			var w := lerpf(4.6, 2.4, float(i) / maxf(layers - 1, 1))
			xf.append(_xf(Vector3(tor[0] + rng.randf_range(-0.3, 0.3),
				0.8 + i * 1.45, tor[1] + rng.randf_range(-0.3, 0.3)),
				Vector3(w, 1.6, w * 0.85),
				Vector3(0, rng.randf_range(-0.16, 0.16), 0)))
			cols.append(Color(0.6, 0.58, 0.55).lerp(
				Color(0.5, 0.5, 0.52), rng.randf()))
	_mm(s, _box(), xf, cols, _vc(), true)
	_mm(s, _box(), _scatter(s, 55, 16.0, 108, 0.5, 1.5, 0.25),
		_vary(Color(0.57, 0.56, 0.54), 55, 108), _vc())
	_collide(s.position + Vector3(2, 0, 2), 4.5)
	# 109 dry valley chalk coombes: smooth U coombe, white chalk
	# exposures, short turf.
	s = _site_g(109, "chalk_coombe", Vector2(182, 522), 220.0)
	xf = []
	cols = []
	for i in 11:
		var t := float(i) / 10.0 - 0.5
		var h := 1.2 + pow(absf(t) * 2.0, 2.0) * 7.5
		xf.append(_xf(Vector3(t * 46.0, h * 0.5 - 0.8, 0),
			Vector3(5.4, h, 40.0), Vector3(0, -0.3, t * -0.42)))
		cols.append(Color(0.55, 0.68, 0.42).lerp(
			Color(0.94, 0.93, 0.88), clampf(absf(t) * 1.5 - 0.35, 0, 1)))
	_mm(s, _box(), xf, cols, _vc(), true)
	_mm(s, _sph(), _scatter(s, 24, 15.0, 109, 0.5, 1.1, 0.2),
		_vary(Color(0.95, 0.94, 0.9), 24, 109), _vc(0.9))
	# 110 spring-line scarp foot benches: stepped benches with spring
	# seep pools and lush flush vegetation at the scarp foot.
	s = _site_g(110, "spring_benches", Vector2(-92, 472), 210.0)
	xf = []
	cols = []
	for i in 4:
		xf.append(_xf(Vector3(0, 0.7 + i * 1.5, -i * 4.6),
			Vector3(38.0 - i * 3.0, 1.6 + i * 0.7, 5.2),
			Vector3(0, 0.18, 0)))
		cols.append(Color(0.5, 0.58, 0.4).lerp(
			Color(0.62, 0.58, 0.48), float(i) / 3.0))
	_mm(s, _box(), xf, cols, _vc(), true)
	xf = []
	cols = []
	for i in 6:
		xf.append(_xf(Vector3(-15.0 + i * 6.0, 0.28, 3.4 + sin(i * 2.1)),
			Vector3(3.6, 0.3, 2.4)))
		cols.append(Color(0.45, 0.75, 0.8, 0.9))
	_mm(s, _disc(14), xf, cols, _vc(0.2))
	_mm(s, _cyl(0.05, 6), _scatter(s, 40, 16.0, 110, 0.8, 1.6, 0.5),
		_vary(Color(0.3, 0.62, 0.32), 40, 110), _vc())
	# 152 boulder field scatter (partial): dense mixed boulders with
	# size sorting, mossy tops.
	s = _site_g(152, "boulder_field", Vector2(382, -342), 210.0)
	_mm(s, _sph(), _scatter(s, 80, 20.0, 152, 0.9, 3.2, 0.55),
		_vary(rock, 80, 152), _vc(), true)
	_mm(s, _disc(10), _scatter(s, 36, 18.0, 152, 1.0, 2.2, 1.15, false, 0.16),
		_vary(Color(0.36, 0.55, 0.3), 36, 152),
		_mat(Color(1, 1, 1, 0.8), 0.95, 0.0, true))
	_collide(s.position, 8.0)
	# 153 glacial erratics (partial): huge foreign granite boulders
	# perched on unlike bedrock plinths.
	s = _site_g(153, "erratics", Vector2(-242, 302), 210.0)
	xf = []
	cols = []
	var plinths: Array = []
	var plinth_cols: Array = []
	for spec in [[-9.0, -4.0, 5.2], [3.0, 3.0, 6.8], [11.0, -6.0, 4.2],
			[-2.0, -11.0, 3.6]]:
		var wy := _gy(s.position.x + spec[0], s.position.z + spec[1]) \
			- s.position.y
		xf.append(_xf(Vector3(spec[0], wy + spec[2] * 0.52, spec[1]),
			Vector3(spec[2], spec[2] * 0.82, spec[2] * 0.9),
			Vector3(0.08, spec[0] * 0.4, -0.06)))
		cols.append(Color(0.72, 0.6, 0.55))  # pink granite, foreign
		plinths.append(_xf(Vector3(spec[0], wy + 0.35, spec[1]),
			Vector3(spec[2] * 1.25, 0.8, spec[2] * 1.1)))
		plinth_cols.append(Color(0.42, 0.46, 0.5))  # local grey bedrock
	_mm(s, _sph(), xf, cols, _vc(), true)
	_mm(s, _disc(14), plinths, plinth_cols, _vc())
	_collide(s.position + Vector3(3, 0, 3), 4.2)
	# 173 rock varnish desert patina: dark manganese-varnished slabs
	# with pale undersides on the dry east.
	s = _site_g(173, "rock_varnish", Vector2(502, -162), 200.0)
	xf = []
	cols = []
	rng.seed = 17301
	for i in 42:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 16.0
		var lx := cos(a) * r
		var lz := sin(a) * r
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		var sz := rng.randf_range(1.2, 3.0)
		xf.append(_xf(Vector3(lx, wy + 0.32, lz),
			Vector3(sz, 0.55, sz * 0.8),
			Vector3(rng.randf_range(-0.14, 0.14), rng.randf() * TAU, 0)))
		cols.append(Color(0.2, 0.16, 0.14).lerp(
			Color(0.34, 0.24, 0.18), rng.randf()))
	_mm(s, _box(), xf, cols, _vc(0.55), true)
	# 178 alpine cushion plant mats: tight domed cushions with tiny
	# flowers on high ground.
	s = _site_g(178, "cushion_mats", Vector2(-352, -502), 200.0)
	_mm(s, _sph(), _scatter(s, 60, 16.0, 178, 0.9, 2.0, 0.22, false, 0.42),
		_vary(Color(0.3, 0.52, 0.3), 60, 178), _vc())
	_mm(s, _sph(), _scatter(s, 90, 15.0, 178, 0.16, 0.3, 0.55),
		_vary(Color(0.95, 0.75, 0.85), 90, 178, 0.2), _vc(0.8, 0.25))


# ---- water life --------------------------------------------------------

func _build_water() -> void:
	var rng := RandomNumberGenerator.new()
	# 199 waterfall data (partial): built FROM Terrain.WATERFALLS —
	# each named fall gets a flow ribbon + plunge mist ring scaled by
	# its recorded drop, at its recorded top/base.
	var first: Array = Terrain.WATERFALLS[0]
	var s := _site_g(199, "waterfall_data",
		Vector2(first[1].x, first[1].y), 210.0)
	for fall in Terrain.WATERFALLS:
		var top: Vector2 = fall[0]
		var base: Vector2 = fall[1]
		var drop := float(fall[2])
		var sub := Node3D.new()
		sub.name = "Fall_" + str(fall[3]).replace(" ", "_")
		sub.position = Vector3(base.x, _gy(base.x, base.y), base.y) \
			- s.position
		sub.set_meta("visibility_range", 210.0)
		s.add_child(sub)
		var dir := (top - base)
		var yaw := atan2(dir.x, dir.y)
		_one(sub, _box(), Vector3(dir.x * 0.5, drop * 0.55, dir.y * 0.5),
			Vector3(2.6, drop * 1.5, 0.35),
			_shader_mat(FLOW_SHADER, Color(0.75, 0.9, 0.98, 0.85),
				{"speed": 2.4, "density": 9.0}),
			Vector3(0.5, yaw, 0))
		var ring := _one(sub, _torus(2.2, 3.1), Vector3(0, 0.35, 0),
			Vector3.ONE * (0.8 + drop * 0.22),
			_unshaded(Color(0.92, 0.97, 1.0, 0.5)),
			Vector3(PI * 0.5, 0, 0))
		_anim_add("ring", ring, 1.0, 0.0, drop)
		_particles(sub, Vector3(0, 0.7, 0), 40,
			Color(0.9, 0.96, 1.0, 0.55), 0.3, Vector3(0.4, 1.6, 0.3),
			Vector3(0, -0.7, 0), 38.0, 2.6, Vector3(2.2, 0.5, 2.2))
	# 257 heron stalking shallows: grey heron, slow stalk + neck strike
	# animation in the Mirror Lake shallows.
	s = _site(257, "heron", Vector3(86, -0.55, 318), 170.0)
	var heron := Node3D.new()
	heron.position = Vector3(0, 0, 0)
	s.add_child(heron)
	_one(heron, _sph(), Vector3(0, 0.95, 0), Vector3(0.55, 0.6, 1.05),
		_mat(Color(0.62, 0.68, 0.75)))
	_one(heron, _cyl(0.3, 7), Vector3(0, 1.45, 0.42), Vector3(0.2, 0.85, 0.2),
		_mat(Color(0.9, 0.92, 0.94)), Vector3(0.5, 0, 0))
	_one(heron, _cyl(0.04, 6), Vector3(0, 1.72, 0.85),
		Vector3(0.09, 0.62, 0.09), _mat(Color(0.95, 0.75, 0.25)),
		Vector3(PI * 0.52, 0, 0))
	for side in [-0.16, 0.16]:
		_one(heron, _cyl(0.5, 6), Vector3(side, 0.4, 0),
			Vector3(0.07, 0.85, 0.07), _mat(Color(0.3, 0.3, 0.3)))
	_anim_add("stalk", heron, 1.0, 3.2, 0.0)
	_mm(s, _cyl(0.05, 6), _scatter(s, 30, 9.0, 257, 1.0, 1.9, 0.4, true),
		_vary(Color(0.35, 0.6, 0.34), 30, 257), _vc())
	_ctx_add("day", s)
	# 258 kingfisher dive splashes: jewel bird on a perch, periodic
	# dive arc + splash ring at the lake edge.
	s = _site(258, "kingfisher", Vector3(152, -0.4, 332), 170.0)
	_one(s, _cyl(0.3, 7), Vector3(0, 1.1, 0), Vector3(0.16, 2.6, 0.16),
		_mat(Color(0.4, 0.32, 0.24)), Vector3(0, 0, 0.35))
	var kf := Node3D.new()
	kf.position = Vector3(0.45, 2.35, 0)
	s.add_child(kf)
	_one(kf, _sph(), Vector3.ZERO, Vector3(0.34, 0.36, 0.55),
		_mat(Color(0.1, 0.55, 0.75), 0.6, 0.35))
	_one(kf, _sph(), Vector3(0, -0.1, 0.16), Vector3(0.28, 0.26, 0.4),
		_mat(Color(0.95, 0.5, 0.18), 0.7, 0.2))
	_one(kf, _cyl(0.04, 6), Vector3(0, 0.02, 0.48), Vector3(0.07, 0.42, 0.07),
		_mat(Color(0.15, 0.15, 0.18)), Vector3(PI * 0.5, 0, 0))
	_anim_add("dive", kf, 1.0, 2.6, 1.3)
	var splash := _one(s, _torus(0.5, 0.72), Vector3(2.4, 0.12, 1.2),
		Vector3.ONE, _unshaded(Color(0.9, 0.97, 1.0, 0.65)),
		Vector3(PI * 0.5, 0, 0))
	_anim_add("ring", splash, 1.0, 0.0, 2.2)
	_ctx_add("day", s)
	# 259 water boatmen rowing: tiny oar-legged insects skating in
	# jerky rows on the lake surface.
	s = _site(259, "boatmen", Vector3(134, -0.58, 362), 150.0)
	var xf: Array = []
	var cols: Array = []
	rng.seed = 25901
	for i in 26:
		xf.append(_xf(Vector3(rng.randf_range(-9, 9), 0.06,
			rng.randf_range(-7, 7)), Vector3(0.3, 0.1, 0.5),
			Vector3(0, rng.randf() * TAU, 0)))
		cols.append(Color(0.35, 0.3, 0.22))
	var boat := _mm(s, _sph(), xf, cols, _vc(0.5))
	_anim_add("skate", boat, 1.0, 0.0, 0.7)
	xf = []
	cols = []
	for i in 26:
		xf.append(_xf(Vector3(rng.randf_range(-9, 9), 0.03,
			rng.randf_range(-7, 7)), Vector3(1.1, 0.05, 1.1)))
		cols.append(Color(0.85, 0.93, 0.97, 0.5))
	_mm(s, _disc(12), xf, cols, _vc(0.3))
	_ctx_add("day", s)
	# 260 snail trails on wet rock: silvery meandering trails + snails
	# at the shore rocks (brighten when wet).
	s = _site_g(260, "snail_trails", Vector2(104, 298), 150.0)
	_mm(s, _sph(), _scatter(s, 16, 8.0, 260, 1.0, 2.2, 0.4),
		_vary(Color(0.5, 0.52, 0.5), 16, 260), _vc(0.45), true)
	xf = []
	cols = []
	rng.seed = 26001
	for trail in 7:
		var px := rng.randf_range(-6, 6)
		var pz := rng.randf_range(-6, 6)
		for i in 12:
			px += rng.randf_range(-0.5, 0.9)
			pz += rng.randf_range(-0.4, 0.4)
			xf.append(_xf(Vector3(px, 0.95 + sin(i * 0.8) * 0.25, pz),
				Vector3(0.55, 0.05, 0.22), Vector3(0, rng.randf(), 0)))
			cols.append(Color(0.92, 0.95, 0.97, 0.75))
	_mm(s, _box(), xf, cols, _vc(0.15, 0.3))
	xf = []
	cols = []
	for i in 9:
		xf.append(_xf(Vector3(rng.randf_range(-6, 6), 1.05,
			rng.randf_range(-6, 6)), Vector3(0.34, 0.3, 0.34)))
		cols.append(Color(0.72, 0.58, 0.4))
	_mm(s, _sph(), xf, cols, _vc(0.6))
	# 261 algae slick green stones: glossy green-slimed shore stones.
	s = _site_g(261, "algae_stones", Vector2(170, 316), 160.0)
	_mm(s, _sph(), _scatter(s, 44, 11.0, 261, 0.7, 1.9, 0.3),
		_vary(Color(0.24, 0.52, 0.3), 44, 261, 0.2), _vc(0.18), true)
	_mm(s, _disc(12), _scatter(s, 20, 10.0, 261, 1.4, 2.6, 0.08, false, 0.08),
		_vary(Color(0.3, 0.62, 0.34, 0.8), 20, 261),
		_mat(Color(1, 1, 1, 0.8), 0.25, 0.0, true))
	# 262 iron bacteria orange seeps: rusty orange floc mats and
	# rainbow sheen at a seep.
	s = _site_g(262, "iron_seeps", Vector2(242, -182), 160.0)
	_mm(s, _disc(14), _scatter(s, 26, 9.0, 262, 1.6, 3.4, 0.07, false, 0.07),
		_vary(Color(0.85, 0.45, 0.14, 0.9), 26, 262, 0.18),
		_mat(Color(1, 1, 1, 0.9), 0.35, 0.0, true))
	_mm(s, _disc(12), _scatter(s, 14, 7.0, 262, 1.0, 2.0, 0.14, false, 0.06),
		_vary(Color(0.55, 0.6, 0.85, 0.55), 14, 262, 0.25),
		_mat(Color(1, 1, 1, 0.55), 0.1, 0.2, true))
	_mm(s, _sph(), _scatter(s, 18, 9.0, 262, 0.6, 1.4, 0.3),
		_vary(Color(0.62, 0.4, 0.26), 18, 262), _vc(0.7))
	# 263 spring boil sand volcanoes: little sand cones with bubbling
	# craters at a spring line.
	s = _site_g(263, "sand_volcanoes", Vector2(98, 394), 160.0)
	xf = []
	cols = []
	rng.seed = 26301
	for i in 18:
		var lx := rng.randf_range(-9, 9)
		var lz := rng.randf_range(-7, 7)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		var h := rng.randf_range(0.5, 1.1)
		xf.append(_xf(Vector3(lx, wy + h * 0.5, lz),
			Vector3(h * 1.9, h, h * 1.9)))
		cols.append(Color(0.82, 0.74, 0.58).lerp(
			Color(0.7, 0.6, 0.46), rng.randf()))
	_mm(s, _cyl(0.16, 10), xf, cols, _vc(0.95))
	_particles(s, Vector3(0, 0.8, 0), 50, Color(0.85, 0.93, 0.97, 0.7),
		0.14, Vector3(0.2, 1.1, 0.15), Vector3(0, -1.4, 0), 30.0, 1.6,
		Vector3(8.0, 0.4, 6.0))
	_mm(s, _disc(14), _scatter(s, 10, 9.0, 263, 2.0, 3.6, 0.06, false, 0.07),
		_vary(Color(0.55, 0.78, 0.82, 0.85), 10, 263),
		_mat(Color(1, 1, 1, 0.85), 0.2, 0.0, true))


# ---- elements / weather ------------------------------------------------

func _follow_site(register_no: int, site_name: String, offset: Vector3,
		range_m: float = 320.0) -> Node3D:
	var s := _site(register_no, site_name, offset, range_m)
	_follow_sites[register_no] = offset
	return s


func _build_elements() -> void:
	var rng := RandomNumberGenerator.new()
	# 275 heat shimmer over hot ground (partial): shimmer sheets over
	# the playa, strength driven by summer-midday factor.
	var s := _site_g(275, "heat_shimmer", Vector2(448, 228), 200.0)
	for i in 3:
		var m := _shader_mat(SHIMMER_SHADER, Color(1, 0.96, 0.88, 0.2))
		_shimmer_mats.append(m)
		_one(s, _quad(), Vector3((i - 1) * 9.0, 1.6, (i % 2) * 6.0 - 3.0),
			Vector3(17, 3.2, 1), m, Vector3(PI * 0.5, 0.4 * i, 0))
	_ctx_add("shimmer", s)
	# 302 tree crown sway gusts (partial): forest grove whose canopy
	# vertex-sways with the gust uniform (wind exposure + weather).
	_sway_mat = _shader_mat(SWAY_SHADER, Color.WHITE, {"gust": 0.08})
	s = _grove(302, "crown_sway", Vector2(298, 298), 26, 17.0,
		Color(0.4, 0.32, 0.24), Color(0.3, 0.55, 0.3), "sphere", 7.5,
		Color(0, 0, 0, 0), 200.0, _sway_mat)
	# 307 prescribed burn patchwork: blackened strips beside green
	# unburnt strips, smoke wisps, fresh shoots.
	s = _site_g(307, "prescribed_burn", Vector2(252, 62), 200.0)
	var xf: Array = []
	var cols: Array = []
	for i in 8:
		var burnt := i % 2 == 0
		xf.append(_xf(Vector3((i - 3.5) * 5.2, 0.14, 0),
			Vector3(4.9, 0.26, 30.0), Vector3(0, 0.22, 0)))
		cols.append(Color(0.14, 0.12, 0.11) if burnt
			else Color(0.45, 0.62, 0.34))
	_mm(s, _box(), xf, cols, _vc(0.95))
	_mm(s, _cyl(0.05, 6), _scatter(s, 60, 15.0, 307, 0.5, 1.1, 0.3),
		_vary(Color(0.42, 0.78, 0.36), 60, 307), _vc())
	_particles(s, Vector3(-8, 1.2, 0), 36, Color(0.75, 0.75, 0.78, 0.4),
		0.55, Vector3(0.8, 1.5, 0.5), Vector3(0, 0.35, 0), 26.0, 5.0,
		Vector3(11.0, 0.8, 12.0))
	# 314 hail showers bouncing: player-following hail, bouncing
	# pellets + white accumulation speckle (cold storm).
	s = _follow_site(314, "hail", Vector3(0, 9, 0))
	_particles(s, Vector3.ZERO, 420, Color(0.95, 0.98, 1.0, 0.95), 0.13,
		Vector3(2.5, -13.0, 1.6), Vector3(0, -16.0, 0), 9.0, 1.5,
		Vector3(17.0, 5.0, 17.0))
	_particles(s, Vector3(0, -8.4, 0), 160, Color(0.96, 0.98, 1.0, 0.9),
		0.11, Vector3(0.6, 2.6, 0.4), Vector3(0, -9.0, 0), 55.0, 0.8,
		Vector3(15.0, 0.4, 15.0))
	_ctx_add("hail", s)
	# 315 sleet / freezing rain glaze: icy streaks + glaze sheen discs
	# on the ground around the player.
	s = _follow_site(315, "sleet_glaze", Vector3(0, 8, 0))
	_particles(s, Vector3.ZERO, 320, Color(0.85, 0.92, 1.0, 0.8), 0.09,
		Vector3(3.2, -11.0, 2.0), Vector3(0, -12.0, 0), 7.0, 1.6,
		Vector3(16.0, 4.5, 16.0))
	xf = []
	cols = []
	rng.seed = 31501
	for i in 22:
		xf.append(_xf(Vector3(rng.randf_range(-15, 15), -7.7,
			rng.randf_range(-15, 15)), Vector3(rng.randf_range(2.5, 5.5),
			0.1, rng.randf_range(2.5, 5.5))))
		cols.append(Color(0.82, 0.9, 0.98, 0.6))
	_mm(s, _disc(14), xf, cols, _vc(0.08, 0.25))
	_ctx_add("sleet", s)
	# 316 snowfall accumulation rate: snow caps whose scale/opacity
	# track the integrated _snow_accum state (grows in winter precip,
	# melts in spring/summer).
	s = _site_g(316, "snow_accum", Vector2(-122, -302), 200.0)
	_mm(s, _sph(), _scatter(s, 26, 15.0, 316, 1.2, 2.6, 0.5),
		_vary(Color(0.5, 0.5, 0.48), 26, 316), _vc(), true)
	var cap_mm := _mm(s, _disc(14),
		_scatter(s, 40, 16.0, 316, 2.2, 4.6, 0.85, false, 0.16),
		_vary(Color(0.95, 0.97, 1.0, 0.96), 40, 316),
		_mat(Color(1, 1, 1, 0.96), 0.35, 0.0, true))
	_snow_caps.append(cap_mm)
	_ctx_add("snow_accum", s)
	# 317 rime ice on windward trees: white feathered rime on the
	# windward side of Pinehollow pines.
	s = _grove(317, "rime_trees", Vector2(-268, -158), 18, 15.0,
		Color(0.38, 0.3, 0.24), Color(0.26, 0.44, 0.3), "cone", 8.0)
	xf = []
	cols = []
	rng.seed = 31701
	for i in 70:
		var lx := rng.randf_range(-14, 14)
		var lz := rng.randf_range(-14, 14)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		xf.append(_xf(Vector3(lx - 0.9, wy + rng.randf_range(2.5, 6.5), lz - 0.7),
			Vector3(1.5, 0.55, 1.1), Vector3(0, 0.7, 0.35)))
		cols.append(Color(0.94, 0.97, 1.0, 0.92))
	_mm(s, _sph(), xf, cols, _vc(0.3, 0.2))
	_ctx_add("rime", s)
	# 318 hoar frost crystal fields: sparkling crystal carpet at dawn.
	s = _site_g(318, "hoar_frost", Vector2(62, 182), 190.0)
	_mm(s, _disc(12), _scatter(s, 46, 16.0, 318, 2.0, 4.2, 0.07, false, 0.07),
		_vary(Color(0.92, 0.96, 1.0, 0.9), 46, 318),
		_mat(Color(1, 1, 1, 0.9), 0.25, 0.15, true))
	_mm(s, _cyl(0.04, 5), _scatter(s, 120, 15.0, 318, 0.35, 0.8, 0.3),
		_vary(Color(0.96, 0.98, 1.0), 120, 318), _vc(0.2, 0.5))
	_ctx_add("hoar", s)
	# 319 spring thaw drip everywhere: icicles + drip particles under
	# a rock ledge, spring daytime.
	s = _site_g(319, "thaw_drips", Vector2(-42, -92), 180.0)
	_one(s, _box(), Vector3(0, 4.4, -1.5), Vector3(17, 2.2, 4.5),
		_mat(Color(0.52, 0.5, 0.47)), Vector3(0.1, 0.2, 0), true)
	xf = []
	cols = []
	rng.seed = 31901
	for i in 26:
		var lx := rng.randf_range(-7.5, 7.5)
		var h := rng.randf_range(0.6, 1.7)
		xf.append(_xf(Vector3(lx, 3.4 - h * 0.5, 0.6),
			Vector3(0.3, h, 0.3), Vector3(PI, 0, 0)))
		cols.append(Color(0.85, 0.93, 1.0, 0.92))
	_mm(s, _cyl(0.05, 6), xf, cols, _vc(0.15, 0.3))
	_particles(s, Vector3(0, 2.6, 0.7), 90, Color(0.8, 0.92, 1.0, 0.85),
		0.09, Vector3(0, -2.2, 0), Vector3(0, -7.0, 0), 4.0, 1.1,
		Vector3(7.5, 0.3, 0.5))
	_mm(s, _disc(12), _scatter(s, 14, 8.0, 319, 1.2, 2.4, 0.06, false, 0.07),
		_vary(Color(0.6, 0.8, 0.88, 0.85), 14, 319),
		_mat(Color(1, 1, 1, 0.85), 0.15, 0.0, true))
	_ctx_add("thaw", s)
	# 320 summer heat haze distance (partial): distant wavy haze band
	# riding the focus to the north, summer midday.
	s = _follow_site(320, "heat_haze", Vector3(30, 16, -250), 520.0)
	var hm := _shader_mat(SHIMMER_SHADER, Color(0.98, 0.95, 0.88, 0.34))
	_shimmer_mats.append(hm)
	_one(s, _quad(), Vector3.ZERO, Vector3(340, 42, 1), hm,
		Vector3(PI * 0.5, 0, 0))
	_puffs(s, [[Vector3(-70, -6, 12), Vector3(150, 20, 26)],
		[Vector3(80, -9, 8), Vector3(170, 16, 24)]],
		Color(0.96, 0.93, 0.85, 0.3))
	_ctx_add("haze", s)
	# 321 autumn first frost mornings: frost-rimmed leaves + pale
	# ground frost, autumn dawn.
	s = _site_g(321, "first_frost", Vector2(142, 122), 190.0)
	_mm(s, _disc(12), _scatter(s, 40, 16.0, 321, 2.0, 4.0, 0.07, false, 0.07),
		_vary(Color(0.9, 0.94, 0.98, 0.85), 40, 321),
		_mat(Color(1, 1, 1, 0.85), 0.3, 0.1, true))
	_mm(s, _sph(), _scatter(s, 70, 15.0, 321, 0.4, 0.8, 0.18, false, 0.4),
		_vary(Color(0.85, 0.5, 0.22), 70, 321, 0.25), _vc(0.9))
	_ctx_add("first_frost", s)
	# 322 winter short day light angle: low sun-path arc + long shadow
	# strips; factor also lowers the shared fill light in winter.
	s = _site(322, "short_day", Vector3(0, 60, -300), 700.0)
	_sky_sites[322] = Vector3(0.15, 0.34, -0.92).normalized()
	var arc := _one(s, _torus(120.0, 122.5), Vector3(0, -78, 0),
		Vector3.ONE, _unshaded(Color(1.0, 0.82, 0.55, 0.3)))
	arc.rotation_degrees = Vector3(108, 0, 0)
	_one(s, _sph(), Vector3(-96, -6, 0), Vector3.ONE * 9.0,
		_unshaded(Color(1.0, 0.8, 0.5, 0.95)))
	_ctx_add("short_day", s)
	# 323 monsoon cloudburst deluge: player-following deluge sheets +
	# ground splash crowns (heavy rain state).
	s = _follow_site(323, "monsoon", Vector3(0, 11, 0))
	_particles(s, Vector3.ZERO, 900, Color(0.78, 0.87, 0.97, 0.85), 0.1,
		Vector3(4.5, -17.0, 3.0), Vector3(0, -14.0, 0), 6.0, 1.5,
		Vector3(19.0, 6.0, 19.0))
	for i in 3:
		_one(s, _quad(), Vector3((i - 1) * 13.0, -2.0, -14.0 - i * 4.0),
			Vector3(26, 17, 1),
			_shader_mat(FLOW_SHADER, Color(0.72, 0.83, 0.94, 0.4),
				{"speed": 3.4, "density": 16.0}),
			Vector3(PI * 0.5, 0.15 * i, 0))
	_particles(s, Vector3(0, -10.4, 0), 220, Color(0.88, 0.94, 1.0, 0.85),
		0.12, Vector3(0.5, 3.0, 0.4), Vector3(0, -10.0, 0), 60.0, 0.7,
		Vector3(17.0, 0.4, 17.0))
	_ctx_add("monsoon", s)
	# 324 dry lightning fire starts: lightning-struck snag with ember
	# glow + scorched ring, hot dry storm.
	s = _site_g(324, "dry_lightning_fire", Vector2(522, -62), 200.0)
	_one(s, _cyl(0.22, 7), Vector3(0, 3.4, 0), Vector3(0.8, 7.0, 0.8),
		_mat(Color(0.16, 0.13, 0.11)), Vector3(0.06, 0, 0.1), true)
	xf = []
	cols = []
	for k in 6:
		var a := TAU * float(k) / 6.0
		xf.append(_xf(Vector3(cos(a) * 1.5, 5.6 + sin(k * 2.3) * 0.9,
			sin(a) * 1.5), Vector3(0.24, 2.6, 0.24),
			Vector3(sin(a) * 0.8, 0, cos(a) * -0.8)))
		cols.append(Color(0.14, 0.11, 0.1))
	_mm(s, _cyl(0.25, 6), xf, cols, _vc(1.0))
	_one(s, _disc(16), Vector3(0, 0.14, 0), Vector3(13, 0.26, 13),
		_mat(Color(0.18, 0.15, 0.13, 0.92)))
	_particles(s, Vector3(0, 2.2, 0), 70, Color(1.0, 0.55, 0.2, 0.9),
		0.14, Vector3(0.7, 2.4, 0.5), Vector3(0, 0.8, 0), 30.0, 2.8,
		Vector3(1.4, 2.2, 1.4))
	_ctx_add("dry_fire", s)
	# 325 temperature inversion smoke layer: flat smoke sheet trapped
	# over the town at calm dawn, chimney columns flattening into it.
	s = _site(325, "inversion_smoke", Vector3(0, 17, 30), 320.0)
	_one(s, _disc(24), Vector3.ZERO, Vector3(150, 1.6, 120),
		_mat(Color(0.82, 0.8, 0.78, 0.34), 1.0))
	_puffs(s, [[Vector3(-38, 1.5, -14), Vector3(66, 7, 44)],
		[Vector3(42, 1.0, 18), Vector3(74, 6, 48)],
		[Vector3(2, 2.2, -34), Vector3(58, 6, 38)]],
		Color(0.85, 0.83, 0.8, 0.4))
	_ctx_add("inversion", s)
	# 326 katabatic cold drainage winds: cold fog ribbons flowing
	# downhill off the north massif at night/dawn.
	s = _site_g(326, "katabatic", Vector2(-202, -432), 240.0)
	for i in 4:
		var ribbon := _one(s, _box(),
			Vector3((i - 1.5) * 9.0, 1.1 + i * 0.35, 0),
			Vector3(5.5, 1.1, 52.0),
			_shader_mat(FLOW_SHADER, Color(0.88, 0.93, 1.0, 0.42),
				{"speed": 2.6, "density": 20.0}),
			Vector3(0.1, 0.24, 0))
		_anim_add("drift", ribbon, 1.0, 0.0, float(i) * 1.7)
	_puffs(s, [[Vector3(-12, 2.4, 16), Vector3(34, 5, 22)],
		[Vector3(14, 2.0, -12), Vector3(38, 5, 24)]],
		Color(0.9, 0.94, 1.0, 0.38))
	_ctx_add("katabatic", s)
	# 327 sea breeze front clouds: cloud line advancing from the lake.
	s = _site(327, "sea_breeze_front", Vector3(120, 46, 478), 420.0)
	var specs: Array = []
	rng.seed = 32701
	for i in 13:
		specs.append([Vector3((i - 6) * 21.0 + rng.randf_range(-5, 5),
			rng.randf_range(-3, 5), rng.randf_range(-9, 9)),
			Vector3(rng.randf_range(30, 46), rng.randf_range(9, 15),
				rng.randf_range(18, 26))])
	_puffs(s, specs, Color(0.97, 0.98, 1.0, 0.82))
	_ctx_add("sea_breeze", s)
	# 328 mountain wave rotor clouds: stacked lens clouds + rotor roll
	# over Aurelion, windy clear.
	s = _site(328, "rotor_clouds", Vector3(-432, 74, 332), 460.0)
	specs = []
	for i in 4:
		specs.append([Vector3(i * 13.0 - 20.0, i * 8.5, 0),
			Vector3(88.0 - i * 13.0, 6.5, 24.0)])
	specs.append([Vector3(6, -17, 10), Vector3(52, 11, 26)])
	_puffs(s, specs, Color(0.95, 0.96, 0.99, 0.8))
	_ctx_add("rotor", s)
	# 329 pollen allergy haze valleys: yellow-green haze pooling in
	# the Wheatmere valley, spring/summer day.
	s = _site(329, "pollen_haze", Vector3(212, 9, 152), 300.0)
	_one(s, _disc(22), Vector3.ZERO, Vector3(120, 5.5, 92),
		_mat(Color(0.88, 0.9, 0.55, 0.3), 1.0))
	_particles(s, Vector3(0, -4, 0), 200, Color(0.95, 0.94, 0.6, 0.75),
		0.13, Vector3(1.6, 0.35, 1.1), Vector3(0, -0.05, 0), 40.0, 9.0,
		Vector3(42.0, 3.5, 32.0))
	_ctx_add("pollen_haze", s)
	# 330 dust motes in sun shafts: mote field inside slanted light
	# shafts in the east forest.
	s = _site_g(330, "dust_motes", Vector2(304, 322), 170.0)
	for i in 3:
		_one(s, _box(), Vector3((i - 1) * 5.5, 4.2, (i % 2) * 4.0 - 2.0),
			Vector3(1.7, 11.0, 1.7),
			_shader_mat(SOFT_SHADER, Color(1.0, 0.94, 0.78, 0.15)),
			Vector3(0.42, 0, 0.3))
	_particles(s, Vector3(0, 3.4, 0), 160, Color(1.0, 0.95, 0.8, 0.85),
		0.07, Vector3(0.25, -0.12, 0.18), Vector3(0, -0.02, 0), 50.0, 11.0,
		Vector3(8.0, 3.6, 7.0))
	_ctx_add("dust_motes", s)
	# 331 ash fall from distant eruption: grey ash drifting down
	# around the player after dry-fire / volcanic weather.
	s = _follow_site(331, "ash_fall", Vector3(0, 10, 0))
	_particles(s, Vector3.ZERO, 380, Color(0.62, 0.6, 0.58, 0.9), 0.12,
		Vector3(1.8, -1.7, 1.2), Vector3(0, -0.55, 0), 34.0, 9.0,
		Vector3(18.0, 5.5, 18.0))
	xf = []
	cols = []
	rng.seed = 33101
	for i in 18:
		xf.append(_xf(Vector3(rng.randf_range(-15, 15), -9.7,
			rng.randf_range(-15, 15)), Vector3(rng.randf_range(2.5, 5.0),
			0.1, rng.randf_range(2.5, 5.0))))
		cols.append(Color(0.58, 0.56, 0.54, 0.65))
	_mm(s, _disc(14), xf, cols, _vc(1.0))
	_ctx_add("ash_fall", s)
	# 332 meteor shower nights (partial): radiant streak field,
	# animated falling meteors on clear nights.
	s = _site(332, "meteor_shower", Vector3(180, 210, -240), 720.0)
	_sky_sites[332] = Vector3(0.45, 0.66, -0.6).normalized()
	xf = []
	cols = []
	rng.seed = 33201
	for i in 34:
		xf.append(_xf(Vector3(rng.randf_range(-150, 150),
			rng.randf_range(-55, 70), rng.randf_range(-14, 14)),
			Vector3(rng.randf_range(16, 34), 0.85, 0.85),
			Vector3(0, 0, -0.62)))
		cols.append(Color(0.95, 0.97, 1.0, rng.randf_range(0.5, 0.95)))
	var meteors := _mm(s, _box(), xf, cols, _vc(1.0, 1.4))
	_anim_add("meteor", meteors, 1.0, 0.0, 0.0)
	_ctx_add("meteor", s)
	# 334 zodiacal light dawn: faint triangular cone above the east
	# horizon before sunrise.
	s = _site(334, "zodiacal", Vector3(330, 70, -60), 720.0)
	_sky_sites[334] = Vector3(0.92, 0.3, -0.16).normalized()
	_one(s, _cyl(0.05, 14), Vector3(0, 26, 0), Vector3(64, 150, 20),
		_unshaded(Color(0.98, 0.94, 0.82, 0.3)), Vector3(0, 0, -0.34))
	_ctx_add("zodiacal", s)
	# 335 green flash sunset: emerald sliver at the west horizon in
	# the last moment of sunset, clear.
	s = _site(335, "green_flash", Vector3(-340, 26, 40), 720.0)
	_sky_sites[335] = Vector3(-0.95, 0.1, 0.12).normalized()
	_one(s, _sph(), Vector3.ZERO, Vector3(30, 5.5, 7),
		_unshaded(Color(0.25, 1.0, 0.55, 0.95)))
	_one(s, _sph(), Vector3(0, -4.5, 0), Vector3(52, 4.5, 8),
		_unshaded(Color(1.0, 0.62, 0.3, 0.7)))
	_ctx_add("green_flash", s)
	# 336 belt of venus twilight arch: pink anti-twilight arch east.
	s = _site(336, "belt_of_venus", Vector3(335, 62, 30), 720.0)
	_sky_sites[336] = Vector3(0.93, 0.34, 0.1).normalized()
	var belt := _one(s, _torus(105.0, 113.0), Vector3(0, -52, 0),
		Vector3.ONE, _unshaded(Color(0.98, 0.62, 0.72, 0.5)))
	belt.rotation_degrees = Vector3(90, 0, 0)
	_ctx_add("belt_venus", s)
	# 337 earth shadow rising east: blue-grey shadow band under the
	# belt of Venus at dusk.
	s = _site(337, "earth_shadow", Vector3(338, 34, 34), 720.0)
	_sky_sites[337] = Vector3(0.94, 0.16, 0.1).normalized()
	_one(s, _box(), Vector3(0, 0, 0), Vector3(230, 34, 8),
		_unshaded(Color(0.32, 0.42, 0.66, 0.55)))
	_ctx_add("earth_shadow", s)
	# 338 fog bow white rainbows: pale white arc in dawn fog at lake.
	s = _site(338, "fog_bow", Vector3(120, 16, 292), 340.0)
	var bow := _one(s, _torus(38.0, 42.5), Vector3(0, -6, 0),
		Vector3.ONE, _unshaded(Color(0.96, 0.97, 0.98, 0.36)))
	bow.rotation_degrees = Vector3(0, 0, 0)
	_puffs(s, [[Vector3(-30, -9, 6), Vector3(52, 8, 20)],
		[Vector3(32, -10, 4), Vector3(56, 8, 22)]],
		Color(0.94, 0.96, 0.98, 0.26))
	_ctx_add("fog_bow", s)
	# 339 brocken spectre on mist: glory rings + observer silhouette
	# projected on mist below the north peak at dawn.
	s = _site(339, "brocken", Vector3(-92, 30, -502), 380.0)
	for i in 3:
		_one(s, _torus(7.0 + i * 3.4, 8.1 + i * 3.4),
			Vector3(0, 0, -i * 0.7), Vector3.ONE,
			_unshaded(Color(1.0, 0.85 - i * 0.14, 0.62, 0.55 - i * 0.13)),
			Vector3(PI * 0.5, 0, 0))
	_one(s, _cyl(0.3, 8), Vector3(0, -1.2, 0.6), Vector3(1.1, 4.6, 0.7),
		_unshaded(Color(0.2, 0.22, 0.3, 0.8)))
	_one(s, _sph(), Vector3(0, 1.7, 0.6), Vector3.ONE * 1.15,
		_unshaded(Color(0.2, 0.22, 0.3, 0.8)))
	_puffs(s, [[Vector3(0, -8, -6), Vector3(66, 11, 26)]],
		Color(0.93, 0.95, 0.98, 0.5))
	_ctx_add("brocken", s)


# ---- vegetation ----------------------------------------------------------

func _build_vegetation() -> void:
	var rng := RandomNumberGenerator.new()
	var trunk := Color(0.42, 0.33, 0.24)
	# 352 deadwood scatter (partial): fallen trunks, snags, branch litter.
	var s := _site_g(352, "deadwood", Vector2(322, 282), 190.0)
	var xf: Array = []
	var cols: Array = []
	rng.seed = 35201
	for i in 22:
		var lx := rng.randf_range(-15, 15)
		var lz := rng.randf_range(-15, 15)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		xf.append(_xf(Vector3(lx, wy + 0.4, lz),
			Vector3(rng.randf_range(0.5, 0.9), rng.randf_range(4, 8),
				rng.randf_range(0.5, 0.9)),
			Vector3(0, rng.randf() * TAU, PI * 0.5)))
		cols.append(Color(0.55, 0.48, 0.4).lerp(
			Color(0.4, 0.34, 0.28), rng.randf()))
	_mm(s, _cyl(0.55, 8), xf, cols, _vc(), true)
	xf = []
	cols = []
	for i in 9:
		var lx := rng.randf_range(-14, 14)
		var lz := rng.randf_range(-14, 14)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		var h := rng.randf_range(3.5, 6.5)
		xf.append(_xf(Vector3(lx, wy + h * 0.5, lz),
			Vector3(0.55, h, 0.55), Vector3(rng.randf_range(-0.09, 0.09),
				0, rng.randf_range(-0.09, 0.09))))
		cols.append(Color(0.62, 0.58, 0.52))
	_mm(s, _cyl(0.3, 7), xf, cols, _vc(), true)
	# 353 mushroom scatter (partial): toadstool clusters on the floor.
	s = _site_g(353, "mushrooms", Vector2(286, 336), 170.0)
	xf = []
	cols = []
	var stems: Array = []
	var stem_cols: Array = []
	rng.seed = 35301
	for cluster in 12:
		var cx := rng.randf_range(-13, 13)
		var cz := rng.randf_range(-13, 13)
		for i in rng.randi_range(3, 7):
			var lx := cx + rng.randf_range(-1.4, 1.4)
			var lz := cz + rng.randf_range(-1.4, 1.4)
			var wy := _gy(s.position.x + lx, s.position.z + lz) \
				- s.position.y
			var h := rng.randf_range(0.35, 0.8)
			stems.append(_xf(Vector3(lx, wy + h * 0.5, lz),
				Vector3(0.16, h, 0.16)))
			stem_cols.append(Color(0.92, 0.88, 0.8))
			xf.append(_xf(Vector3(lx, wy + h + 0.1, lz),
				Vector3(h * 1.15, h * 0.55, h * 1.15)))
			cols.append(Color(0.78, 0.3, 0.22).lerp(
				Color(0.85, 0.62, 0.35), rng.randf()))
	_mm(s, _cyl(0.5, 7), stems, stem_cols, _vc())
	_mm(s, _cyl(0.12, 9), xf, cols, _vc(0.75))
	# 354 burrow scatter rules (partial): burrow mouths with spoil
	# fans on a sunny bank (slope-facing entrances).
	s = _site_g(354, "burrows", Vector2(182, 92), 180.0)
	xf = []
	cols = []
	var fans: Array = []
	var fan_cols: Array = []
	rng.seed = 35401
	for i in 16:
		var lx := rng.randf_range(-14, 14)
		var lz := rng.randf_range(-12, 12)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		xf.append(_xf(Vector3(lx, wy + 0.55, lz),
			Vector3(1.15, 0.95, 0.5), Vector3(0.35, rng.randf() * TAU, 0)))
		cols.append(Color(0.1, 0.08, 0.06))
		fans.append(_xf(Vector3(lx + 0.8, wy + 0.12, lz + 0.8),
			Vector3(2.2, 0.24, 1.7)))
		fan_cols.append(Color(0.66, 0.55, 0.4))
	_mm(s, _disc(12), xf, cols, _vc(1.0))
	_mm(s, _disc(12), fans, fan_cols, _vc(0.95))
	_mm(s, _sph(), _scatter(s, 30, 15.0, 354, 0.7, 1.4, 0.3, false, 0.6),
		_vary(Color(0.48, 0.64, 0.36), 30, 354), _vc())
	# 355 mound scatter rules (partial): regular grassy mound field.
	s = _site_g(355, "mounds", Vector2(232, 212), 190.0)
	xf = []
	cols = []
	for gx in 6:
		for gz in 6:
			var lx := (gx - 2.5) * 5.6 + rng.randf_range(-1, 1)
			var lz := (gz - 2.5) * 5.6 + rng.randf_range(-1, 1)
			var wy := _gy(s.position.x + lx, s.position.z + lz) \
				- s.position.y
			xf.append(_xf(Vector3(lx, wy + 0.35, lz),
				Vector3(rng.randf_range(2.6, 3.8), 1.15,
					rng.randf_range(2.6, 3.8))))
			cols.append(Color(0.5, 0.66, 0.38).lerp(
				Color(0.62, 0.7, 0.42), rng.randf()))
	_mm(s, _sph(), xf, cols, _vc(), true)
	# 373 moss carpets forest floor (partial): deep green carpet
	# patches + mossy boulders in shade.
	s = _patch(373, "moss_carpets", Vector2(316, 316), 52, 16.0,
		Color(0.24, 0.5, 0.26), 3.2, 0.98, 180.0, 0.92)
	_mm(s, _sph(), _scatter(s, 22, 14.0, 373, 0.8, 1.8, 0.4),
		_vary(Color(0.34, 0.55, 0.32), 22, 373), _vc(0.95))
	# 377 orchid meadows chalk (partial): orchid spikes on chalk turf.
	s = _site_g(377, "orchid_meadow", Vector2(92, 522), 180.0)
	_mm(s, _disc(12), _scatter(s, 34, 15.0, 377, 2.2, 4.0, 0.07, false, 0.07),
		_vary(Color(0.62, 0.74, 0.46, 0.9), 34, 377),
		_mat(Color(1, 1, 1, 0.9), 0.92, 0.0, true))
	xf = []
	cols = []
	rng.seed = 37701
	for i in 90:
		var lx := rng.randf_range(-14, 14)
		var lz := rng.randf_range(-14, 14)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		xf.append(_xf(Vector3(lx, wy + rng.randf_range(0.4, 0.75), lz),
			Vector3(0.3, rng.randf_range(0.7, 1.15), 0.3)))
		cols.append(Color(0.78, 0.42, 0.78).lerp(
			Color(0.95, 0.75, 0.9), rng.randf()))
	_mm(s, _cyl(0.3, 7), xf, cols, _vc(0.8, 0.15))
	_ctx_add("spring_summer", s)
	# 382 rice terrace green steps: flooded stepped terraces with
	# bunds and young rice green.
	s = _site_g(382, "rice_terraces", Vector2(58, 442), 210.0)
	xf = []
	cols = []
	var water_xf: Array = []
	var water_cols: Array = []
	for i in 6:
		var w := 34.0 - i * 3.4
		xf.append(_xf(Vector3(0, 0.5 + i * 1.15, -i * 4.8),
			Vector3(w, 1.25, 5.0), Vector3(0, 0.14, 0)))
		cols.append(Color(0.42, 0.72, 0.32).lerp(
			Color(0.55, 0.8, 0.36), float(i) / 5.0))
		water_xf.append(_xf(Vector3(0, 1.16 + i * 1.15, -i * 4.8 + 1.2),
			Vector3(w - 1.6, 0.14, 2.6), Vector3(0, 0.14, 0)))
		water_cols.append(Color(0.62, 0.82, 0.86, 0.9))
	_mm(s, _box(), xf, cols, _vc(), true)
	_mm(s, _box(), water_xf, water_cols, _vc(0.15))
	# 384 olive groves silver leaves: gnarled trunks, silver-green
	# canopies in rows.
	s = _grove(384, "olive_grove", Vector2(-332, 392), 22, 17.0,
		Color(0.52, 0.46, 0.4), Color(0.58, 0.68, 0.55), "sphere", 5.2,
		Color(0.3, 0.36, 0.26), 200.0)
	# 389 wind pruned flag trees: one-sided canopies on the west ridge.
	_grove(389, "flag_trees", Vector2(-502, 62), 16, 16.0,
		trunk, Color(0.28, 0.48, 0.3), "flag", 6.5)
	# 391 alpine flower cushions: flowering cushions high up.
	s = _site_g(391, "alpine_cushions", Vector2(-382, -522), 190.0)
	_mm(s, _sph(), _scatter(s, 54, 15.0, 391, 0.8, 1.7, 0.2, false, 0.45),
		_vary(Color(0.32, 0.55, 0.32), 54, 391), _vc())
	_mm(s, _sph(), _scatter(s, 130, 14.0, 391, 0.15, 0.28, 0.5),
		_vary(Color(0.95, 0.55, 0.75), 130, 391, 0.3), _vc(0.8, 0.3))
	_ctx_add("spring_summer", s)
	# 392 edelweiss rock ledges: white star flowers on ledges.
	s = _site_g(392, "edelweiss", Vector2(-322, -482), 180.0)
	_mm(s, _box(), _scatter(s, 20, 13.0, 392, 1.4, 2.8, 0.5),
		_vary(Color(0.56, 0.55, 0.53), 20, 392), _vc(), true)
	xf = []
	cols = []
	rng.seed = 39201
	for i in 70:
		var lx := rng.randf_range(-12, 12)
		var lz := rng.randf_range(-12, 12)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		xf.append(_xf(Vector3(lx, wy + rng.randf_range(0.7, 1.5), lz),
			Vector3(0.42, 0.16, 0.42), Vector3(0, rng.randf() * TAU, 0)))
		cols.append(Color(0.97, 0.96, 0.92))
	_mm(s, _disc(8), xf, cols, _vc(0.85, 0.25))
	_ctx_add("spring_summer", s)
	# 393 saxifrage cliff rosettes: rosette mats in cliff cracks.
	s = _site_g(393, "saxifrage", Vector2(-262, -522), 190.0)
	_one(s, _box(), Vector3(0, 5.0, -3.0), Vector3(30, 12, 5),
		_mat(Color(0.54, 0.52, 0.5)), Vector3(0.05, -0.2, 0), true)
	xf = []
	cols = []
	rng.seed = 39301
	for i in 80:
		xf.append(_xf(Vector3(rng.randf_range(-13, 13),
			rng.randf_range(0.8, 9.0), -0.2),
			Vector3(rng.randf_range(0.5, 1.0), rng.randf_range(0.5, 1.0),
				0.3), Vector3(0, -0.2, 0)))
		cols.append(Color(0.4, 0.66, 0.38).lerp(
			Color(0.95, 0.8, 0.88), rng.randf() * 0.55))
	_mm(s, _sph(), xf, cols, _vc(0.85))
	_collide(s.position + Vector3(0, 0, -3), 8.0)
	# 395 wisteria draped pergolas: posts, beams, hanging purple
	# racemes at the town garden edge.
	s = _site_g(395, "wisteria", Vector2(38, 60), 180.0)
	xf = []
	cols = []
	for px in [-5.0, 5.0]:
		for pz in [-3.2, 3.2]:
			xf.append(_xf(Vector3(px, 1.7, pz), Vector3(0.34, 3.4, 0.34)))
			cols.append(Color(0.45, 0.34, 0.24))
	for i in 5:
		xf.append(_xf(Vector3(-5.6 + i * 2.8, 3.55, 0),
			Vector3(0.28, 0.28, 7.6)))
		cols.append(Color(0.5, 0.38, 0.27))
	_mm(s, _box(), xf, cols, _vc(), true)
	xf = []
	cols = []
	rng.seed = 39501
	for i in 90:
		xf.append(_xf(Vector3(rng.randf_range(-5.6, 5.6),
			rng.randf_range(2.1, 3.3), rng.randf_range(-3.4, 3.4)),
			Vector3(0.34, rng.randf_range(0.8, 1.5), 0.34)))
		cols.append(Color(0.62, 0.5, 0.92).lerp(
			Color(0.85, 0.78, 1.0), rng.randf()))
	_mm(s, _cyl(0.25, 7), xf, cols, _vc(0.85, 0.18))
	_mm(s, _sph(), _scatter(s, 24, 7.0, 395, 1.2, 2.2, 3.7, true, 0.4),
		_vary(Color(0.36, 0.58, 0.34), 24, 395), _vc())
	_ctx_add("spring_summer", s)
	# 396 mistletoe balls winter trees: green balls in bare crowns.
	s = _site_g(396, "mistletoe", Vector2(-62, 92), 190.0)
	xf = []
	cols = []
	var balls: Array = []
	var ball_cols: Array = []
	rng.seed = 39601
	for i in 12:
		var lx := rng.randf_range(-15, 15)
		var lz := rng.randf_range(-15, 15)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		var h := rng.randf_range(5.5, 8.0)
		xf.append(_xf(Vector3(lx, wy + h * 0.5, lz),
			Vector3(0.55, h, 0.55), Vector3(rng.randf_range(-0.08, 0.08),
				0, rng.randf_range(-0.08, 0.08))))
		cols.append(Color(0.4, 0.34, 0.28))
		for k in 4:
			balls.append(_xf(Vector3(lx + rng.randf_range(-1.8, 1.8),
				wy + h * rng.randf_range(0.72, 1.0),
				lz + rng.randf_range(-1.8, 1.8)),
				Vector3.ONE * rng.randf_range(0.9, 1.5)))
			ball_cols.append(Color(0.3, 0.55, 0.28).lerp(
				Color(0.45, 0.68, 0.34), rng.randf()))
	_mm(s, _cyl(0.35, 7), xf, cols, _vc(), true)
	_mm(s, _sph(), balls, ball_cols, _vc(0.9))
	_ctx_add("winter", s)
	# 397 fungal brackets on logs (partial): tiered bracket shelves.
	s = _site_g(397, "fungal_brackets", Vector2(332, 302), 170.0)
	xf = []
	cols = []
	rng.seed = 39701
	for log_i in 8:
		var lx := rng.randf_range(-12, 12)
		var lz := rng.randf_range(-12, 12)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		var yaw := rng.randf() * TAU
		xf.append(_xf(Vector3(lx, wy + 0.45, lz), Vector3(0.8, 5.5, 0.8),
			Vector3(0, yaw, PI * 0.5)))
		cols.append(Color(0.48, 0.4, 0.32))
	_mm(s, _cyl(0.6, 8), xf, cols, _vc(), true)
	xf = []
	cols = []
	for i in 110:
		var lx := rng.randf_range(-13, 13)
		var lz := rng.randf_range(-13, 13)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		xf.append(_xf(Vector3(lx, wy + rng.randf_range(0.5, 1.15), lz),
			Vector3(rng.randf_range(0.5, 0.95), 0.14,
				rng.randf_range(0.4, 0.7)),
			Vector3(0.25, rng.randf() * TAU, 0)))
		cols.append(Color(0.78, 0.62, 0.42).lerp(
			Color(0.55, 0.4, 0.28), rng.randf()))
	_mm(s, _disc(10), xf, cols, _vc(0.9))
	# 399 puffball spore clouds: puffballs + spore puffs when ripe.
	s = _site_g(399, "puffballs", Vector2(202, 262), 170.0)
	_mm(s, _sph(), _scatter(s, 42, 14.0, 399, 0.5, 1.1, 0.3, false, 0.85),
		_vary(Color(0.9, 0.86, 0.76), 42, 399), _vc(0.9))
	_particles(s, Vector3(0, 0.9, 0), 90, Color(0.72, 0.66, 0.52, 0.65),
		0.2, Vector3(0.9, 0.8, 0.6), Vector3(0, -0.08, 0), 42.0, 5.5,
		Vector3(12.0, 0.7, 12.0))
	_ctx_add("autumn", s)
	# 400 lichen beards old pines: pale hanging strands.
	s = _grove(400, "lichen_beards", Vector2(-292, -232), 16, 15.0,
		trunk, Color(0.27, 0.46, 0.3), "cone", 8.5)
	xf = []
	cols = []
	rng.seed = 40001
	for i in 110:
		var lx := rng.randf_range(-14, 14)
		var lz := rng.randf_range(-14, 14)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		xf.append(_xf(Vector3(lx, wy + rng.randf_range(2.6, 6.2), lz),
			Vector3(0.3, rng.randf_range(0.9, 1.9), 0.3),
			Vector3(rng.randf_range(-0.14, 0.14), 0,
				rng.randf_range(-0.14, 0.14))))
		cols.append(Color(0.78, 0.85, 0.72).lerp(
			Color(0.62, 0.72, 0.6), rng.randf()))
	_mm(s, _cyl(0.3, 6), xf, cols, _vc(0.95))
	# 401 tree root buttresses: fin roots on great forest trees.
	s = _site_g(401, "buttress_roots", Vector2(362, 362), 200.0)
	xf = []
	cols = []
	var canopies: Array = []
	var canopy_cols: Array = []
	rng.seed = 40101
	for i in 9:
		var lx := rng.randf_range(-15, 15)
		var lz := rng.randf_range(-15, 15)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		var h := rng.randf_range(9.0, 12.5)
		xf.append(_xf(Vector3(lx, wy + h * 0.5, lz),
			Vector3(1.15, h, 1.15)))
		cols.append(Color(0.45, 0.36, 0.27))
		canopies.append(_xf(Vector3(lx, wy + h * 1.02, lz),
			Vector3(h * 0.72, h * 0.5, h * 0.72)))
		canopy_cols.append(Color(0.3, 0.54, 0.3).lerp(
			Color(0.42, 0.62, 0.32), rng.randf()))
		for k in 5:
			var a := TAU * float(k) / 5.0 + rng.randf() * 0.4
			xf.append(_xf(Vector3(lx + cos(a) * 1.35, wy + 1.05,
				lz + sin(a) * 1.35), Vector3(2.3, 2.3, 0.34),
				Vector3(0, -a, 0.32)))
			cols.append(Color(0.5, 0.4, 0.3))
	_mm(s, _cyl(0.42, 8), xf, cols, _vc(), true)
	_mm(s, _sph(), canopies, canopy_cols, _vc())
	_collide(s.position, 6.0)
	# 402 fallen nurse logs seedlings: mossy logs with seedling rows.
	s = _site_g(402, "nurse_logs", Vector2(296, 272), 180.0)
	xf = []
	cols = []
	var seedlings: Array = []
	var seed_cols: Array = []
	rng.seed = 40201
	for log_i in 7:
		var lx := rng.randf_range(-12, 12)
		var lz := rng.randf_range(-12, 12)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		var yaw := rng.randf() * TAU
		xf.append(_xf(Vector3(lx, wy + 0.5, lz), Vector3(0.95, 6.5, 0.95),
			Vector3(0, yaw, PI * 0.5)))
		cols.append(Color(0.42, 0.52, 0.34))
		for k in 6:
			var t := (k - 2.5) * 1.05
			seedlings.append(_xf(Vector3(lx + sin(yaw) * t,
				wy + 1.35, lz + cos(yaw) * t),
				Vector3(0.55, rng.randf_range(0.8, 1.5), 0.55)))
			seed_cols.append(Color(0.36, 0.68, 0.34).lerp(
				Color(0.5, 0.8, 0.4), rng.randf()))
	_mm(s, _cyl(0.6, 8), xf, cols, _vc(), true)
	_mm(s, _cyl(0.08, 7), seedlings, seed_cols, _vc())
	# 403 stump sprout coppice stools: cut stools with wand regrowth.
	s = _site_g(403, "coppice_stools", Vector2(-122, 142), 180.0)
	xf = []
	cols = []
	var wands: Array = []
	var wand_cols: Array = []
	rng.seed = 40301
	for i in 14:
		var lx := rng.randf_range(-14, 14)
		var lz := rng.randf_range(-14, 14)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		xf.append(_xf(Vector3(lx, wy + 0.35, lz), Vector3(1.5, 0.7, 1.5)))
		cols.append(Color(0.72, 0.6, 0.44))
		for k in 7:
			var a := rng.randf() * TAU
			wands.append(_xf(Vector3(lx + cos(a) * 0.55,
				wy + rng.randf_range(1.4, 2.2), lz + sin(a) * 0.55),
				Vector3(0.14, rng.randf_range(2.4, 3.8), 0.14),
				Vector3(sin(a) * 0.24, 0, cos(a) * -0.24)))
			wand_cols.append(Color(0.45, 0.62, 0.34).lerp(
				Color(0.6, 0.74, 0.4), rng.randf()))
	_mm(s, _cyl(0.85, 9), xf, cols, _vc(), true)
	_mm(s, _cyl(0.3, 6), wands, wand_cols, _vc())
	# 404 pollarded willow rows: knob-headed willows along the lake.
	_grove(404, "pollarded_willows", Vector2(152, 302), 13, 15.0,
		Color(0.48, 0.4, 0.3), Color(0.44, 0.66, 0.36), "pollard", 5.6)
	# 405 charcoal burn platforms flora: circular platforms, charcoal
	# flecks, pioneer flora.
	s = _site_g(405, "charcoal_platforms", Vector2(-182, -142), 190.0)
	xf = []
	cols = []
	for spec in [[-9.0, -5.0], [4.0, 4.0], [12.0, -8.0]]:
		var wy := _gy(s.position.x + spec[0], s.position.z + spec[1]) \
			- s.position.y
		xf.append(_xf(Vector3(spec[0], wy + 0.22, spec[1]),
			Vector3(9.5, 0.45, 9.5)))
		cols.append(Color(0.3, 0.28, 0.26))
	_mm(s, _disc(18), xf, cols, _vc(1.0))
	_mm(s, _box(), _scatter(s, 70, 15.0, 405, 0.25, 0.6, 0.5),
		_vary(Color(0.12, 0.11, 0.1), 70, 405), _vc(0.9))
	_mm(s, _cyl(0.06, 6), _scatter(s, 60, 15.0, 405, 0.6, 1.3, 0.5),
		_vary(Color(0.5, 0.74, 0.38), 60, 405), _vc())
	# 406 grazing lawns short turf: closely cropped bright lawn with
	# dung patches and longer roughs at edges.
	s = _patch(406, "grazing_lawn", Vector2(216, 176), 48, 16.0,
		Color(0.52, 0.74, 0.38), 3.6, 0.95, 180.0, 0.92)
	_mm(s, _sph(), _scatter(s, 26, 15.0, 406, 0.5, 0.9, 0.16, false, 0.5),
		_vary(Color(0.45, 0.36, 0.24), 26, 406), _vc(1.0))
	_mm(s, _sph(), _scatter(s, 30, 17.0, 406, 0.9, 1.7, 0.4, false, 0.7),
		_vary(Color(0.44, 0.62, 0.34), 30, 406), _vc())
	# 407 rabbit cropped banks: short turf bank, scrapes, pellets.
	s = _site_g(407, "rabbit_banks", Vector2(166, 66), 180.0)
	_one(s, _box(), Vector3(0, 1.0, -2.0), Vector3(30, 2.6, 7),
		_mat(Color(0.55, 0.7, 0.4)), Vector3(0.32, 0.15, 0), true)
	_mm(s, _disc(12), _scatter(s, 30, 14.0, 407, 1.4, 2.6, 0.75, false, 0.12),
		_vary(Color(0.68, 0.58, 0.42), 30, 407),
		_mat(Color(1, 1, 1, 0.9), 0.95, 0.0, true))
	_mm(s, _sph(), _scatter(s, 60, 13.0, 407, 0.16, 0.3, 0.55),
		_vary(Color(0.42, 0.34, 0.24), 60, 407), _vc(1.0))
	# 408 deer browse line hedges: hedge clipped flat at browse height.
	s = _site_g(408, "browse_hedge", Vector2(-152, 62), 190.0)
	xf = []
	cols = []
	rng.seed = 40801
	for i in 26:
		var lx := (i - 12.5) * 1.65
		var wy := _gy(s.position.x + lx, s.position.z) - s.position.y
		xf.append(_xf(Vector3(lx, wy + 1.55, sin(i * 0.7) * 1.2),
			Vector3(2.1, 2.5, 2.1)))
		cols.append(Color(0.34, 0.56, 0.3).lerp(
			Color(0.44, 0.64, 0.34), rng.randf()))
	_mm(s, _box(), xf, cols, _vc(), true)
	xf = []
	cols = []
	for i in 26:
		var lx := (i - 12.5) * 1.65
		var wy := _gy(s.position.x + lx, s.position.z) - s.position.y
		xf.append(_xf(Vector3(lx, wy + 3.15, sin(i * 0.7) * 1.2),
			Vector3(0.22, 1.1, 0.22)))
		cols.append(Color(0.5, 0.42, 0.32))
	_mm(s, _cyl(0.4, 6), xf, cols, _vc())
	# 409 wild boar rootled soil: churned earth patches, hoof prints.
	s = _patch(409, "boar_rootle", Vector2(342, 242), 44, 15.0,
		Color(0.42, 0.33, 0.24), 3.0, 1.0, 180.0, 0.95)
	_mm(s, _sph(), _scatter(s, 70, 14.0, 409, 0.4, 0.9, 0.3, false, 0.6),
		_vary(Color(0.5, 0.4, 0.3), 70, 409), _vc(1.0))
	# 411 ant hill thatch mounds: domed thatch mounds with entrances.
	s = _site_g(411, "ant_hills", Vector2(192, 132), 180.0)
	xf = []
	cols = []
	rng.seed = 41101
	for i in 16:
		var lx := rng.randf_range(-14, 14)
		var lz := rng.randf_range(-14, 14)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		var sz := rng.randf_range(1.4, 2.6)
		xf.append(_xf(Vector3(lx, wy + sz * 0.32, lz),
			Vector3(sz, sz * 0.72, sz)))
		cols.append(Color(0.72, 0.62, 0.4).lerp(
			Color(0.6, 0.5, 0.34), rng.randf()))
	_mm(s, _sph(), xf, cols, _vc(1.0), true)
	_particles(s, Vector3(0, 0.7, 0), 70, Color(0.4, 0.28, 0.18, 0.9),
		0.07, Vector3(0.5, 0.25, 0.4), Vector3(0, -0.1, 0), 55.0, 4.5,
		Vector3(13.0, 0.5, 13.0))
	# 412 termite cathedral mounds: tall spired mounds on dry east.
	s = _site_g(412, "termite_mounds", Vector2(482, 142), 210.0)
	xf = []
	cols = []
	rng.seed = 41201
	for spec in [[-10.0, -4.0, 6.5], [2.0, 3.0, 8.5], [11.0, -6.0, 5.5],
			[-3.0, -11.0, 4.5]]:
		var wy := _gy(s.position.x + spec[0], s.position.z + spec[1]) \
			- s.position.y
		for k in 5:
			var a := TAU * float(k) / 5.0
			var h: float = float(spec[2]) * rng.randf_range(0.55, 1.0)
			xf.append(_xf(Vector3(spec[0] + cos(a) * 1.3, wy + h * 0.5,
				spec[1] + sin(a) * 1.3),
				Vector3(1.9, h, 1.9), Vector3(sin(a) * 0.16, 0,
					cos(a) * -0.16)))
			cols.append(Color(0.72, 0.52, 0.36).lerp(
				Color(0.82, 0.62, 0.44), rng.randf()))
	_mm(s, _cyl(0.14, 8), xf, cols, _vc(0.95), true)
	_collide(s.position + Vector3(2, 0, 3), 3.6)
	# 413 bee orchid mimic flowers: bee-mimic blooms on chalk grass.
	s = _site_g(413, "bee_orchids", Vector2(112, 502), 170.0)
	xf = []
	cols = []
	rng.seed = 41301
	for i in 70:
		var lx := rng.randf_range(-13, 13)
		var lz := rng.randf_range(-13, 13)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		xf.append(_xf(Vector3(lx, wy + rng.randf_range(0.35, 0.65), lz),
			Vector3(0.34, 0.3, 0.42)))
		cols.append(Color(0.55, 0.36, 0.2).lerp(
			Color(0.92, 0.72, 0.85), rng.randf() * 0.6))
	_mm(s, _sph(), xf, cols, _vc(0.8, 0.12))
	_mm(s, _cyl(0.05, 6), _scatter(s, 70, 13.0, 413, 0.6, 1.0, 0.35),
		_vary(Color(0.42, 0.66, 0.36), 70, 413), _vc())
	_ctx_add("spring_summer", s)
	# 414 night scented jasmine hedges: white blooms + scent motes at
	# dusk/night by the town garden.
	s = _grove(414, "jasmine_hedge", Vector2(-38, 64), 14, 8.0,
		trunk, Color(0.3, 0.52, 0.32), "bush", 2.2,
		Color(0.98, 0.97, 0.92), 170.0)
	_particles(s, Vector3(0, 1.6, 0), 60, Color(0.98, 0.96, 0.88, 0.8),
		0.09, Vector3(0.7, 0.4, 0.5), Vector3(0, -0.03, 0), 45.0, 7.0,
		Vector3(8.0, 1.2, 8.0))
	_ctx_add("dusk_night", s)
	# 416 touch-me-not seed pods: translucent pods that burst — pod
	# clusters + periodic seed spray particles.
	s = _site_g(416, "touch_me_not", Vector2(262, 332), 170.0)
	_mm(s, _sph(), _scatter(s, 40, 13.0, 416, 0.9, 1.7, 0.5, false, 0.75),
		_vary(Color(0.38, 0.64, 0.36), 40, 416), _vc())
	xf = []
	cols = []
	rng.seed = 41601
	for i in 90:
		var lx := rng.randf_range(-12, 12)
		var lz := rng.randf_range(-12, 12)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		xf.append(_xf(Vector3(lx, wy + rng.randf_range(0.7, 1.5), lz),
			Vector3(0.2, 0.52, 0.2), Vector3(0.4, rng.randf() * TAU, 0)))
		cols.append(Color(0.66, 0.85, 0.5, 0.9))
	_mm(s, _cyl(0.3, 7), xf, cols, _vc(0.5, 0.2))
	_particles(s, Vector3(0, 1.2, 0), 80, Color(0.6, 0.5, 0.34, 0.9),
		0.08, Vector3(1.8, 1.6, 1.4), Vector3(0, -5.5, 0), 65.0, 1.1,
		Vector3(11.0, 0.8, 11.0))
	_ctx_add("summer_autumn", s)
	# 417 burdock burrs on paths: hooked burr heads along the path.
	s = _site_g(417, "burdock", Vector2(42, -42), 170.0)
	_mm(s, _sph(), _scatter(s, 34, 13.0, 417, 0.9, 1.6, 0.45, false, 0.7),
		_vary(Color(0.4, 0.6, 0.34), 34, 417), _vc())
	xf = []
	cols = []
	rng.seed = 41701
	for i in 100:
		var lx := rng.randf_range(-12, 12)
		var lz := rng.randf_range(-12, 12)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		xf.append(_xf(Vector3(lx, wy + rng.randf_range(0.8, 1.6), lz),
			Vector3.ONE * rng.randf_range(0.26, 0.4)))
		cols.append(Color(0.52, 0.44, 0.3).lerp(
			Color(0.66, 0.5, 0.66), rng.randf() * 0.5))
	_mm(s, _sph(), xf, cols, _vc(1.0))
	# 418 nettle beds nutrient soil: dense nettle bed, dark rich soil.
	s = _patch(418, "nettle_beds", Vector2(-72, 32), 36, 13.0,
		Color(0.3, 0.26, 0.2), 3.0, 1.0, 170.0, 0.92)
	_mm(s, _cyl(0.1, 7), _scatter(s, 130, 12.0, 418, 0.9, 1.6, 0.6),
		_vary(Color(0.28, 0.55, 0.28), 130, 418, 0.16), _vc())
	# 420 dandelion clock seed heads: white clocks + drifting seeds.
	s = _site_g(420, "dandelion_clocks", Vector2(122, 82), 170.0)
	xf = []
	cols = []
	rng.seed = 42001
	for i in 80:
		var lx := rng.randf_range(-13, 13)
		var lz := rng.randf_range(-13, 13)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		xf.append(_xf(Vector3(lx, wy + rng.randf_range(0.55, 0.95), lz),
			Vector3.ONE * rng.randf_range(0.34, 0.52)))
		cols.append(Color(0.97, 0.97, 0.94, 0.92))
	_mm(s, _sph(), xf, cols, _vc(0.95, 0.2))
	_mm(s, _cyl(0.05, 6), _scatter(s, 80, 13.0, 420, 0.7, 1.1, 0.35),
		_vary(Color(0.45, 0.66, 0.36), 80, 420), _vc())
	_particles(s, Vector3(0, 1.1, 0), 70, Color(0.98, 0.98, 0.95, 0.85),
		0.09, Vector3(1.7, 0.55, 1.2), Vector3(0, -0.06, 0), 40.0, 8.0,
		Vector3(12.0, 0.8, 12.0))
	_ctx_add("spring_summer", s)


# ---- sky / light ---------------------------------------------------------
# Light items 429-436 + 445-448 each own a named factor in set_context
# and a visible sky/site prop; together they drive ONE shared fill
# DirectionalLight3D + the cave-adaptation overlay (no light spam).

func _build_sky() -> void:
	var rng := RandomNumberGenerator.new()
	# 429 twilight blue hour: deep blue dome band west/east + fill.
	var s := _site(429, "blue_hour", Vector3(-300, 90, -120), 720.0)
	_sky_sites[429] = Vector3(-0.82, 0.42, -0.32).normalized()
	_one(s, _quad(), Vector3.ZERO, Vector3(340, 120, 1),
		_shader_mat(SOFT_SHADER, Color(0.3, 0.42, 0.82, 0.55)),
		Vector3(PI * 0.5, 0, 0))
	_ctx_add("blue_hour", s)
	# 430 golden hour long shadows: warm low sun glow + long shadow
	# strips cast across the town green.
	s = _site(430, "golden_hour", Vector3(-320, 44, 90), 720.0)
	_sky_sites[430] = Vector3(-0.9, 0.2, 0.28).normalized()
	_one(s, _sph(), Vector3.ZERO, Vector3(64, 30, 12),
		_unshaded(Color(1.0, 0.72, 0.38, 0.75)))
	_ctx_add("golden", s)
	var strips := _site_g(430, "golden_shadows", Vector2(8, 34), 190.0)
	_sites[430] = s
	var xf: Array = []
	var cols: Array = []
	for i in 9:
		xf.append(_xf(Vector3((i - 4) * 6.5 + 9.0, 0.09, (i % 3) * 5.0 - 5.0),
			Vector3(15.0, 0.12, 1.5), Vector3(0, 0.5, 0)))
		cols.append(Color(0.24, 0.26, 0.38, 0.3))
	_mm(strips, _box(), xf, cols, _vc(1.0))
	_ctx_add("golden", strips)
	# 431 midday white light: white sun glare disc high overhead.
	s = _site(431, "midday", Vector3(60, 300, -80), 720.0)
	_sky_sites[431] = Vector3(0.18, 0.94, -0.28).normalized()
	_one(s, _sph(), Vector3.ZERO, Vector3.ONE * 26.0,
		_unshaded(Color(1.0, 0.99, 0.96, 0.9)))
	_one(s, _torus(30.0, 36.0), Vector3.ZERO, Vector3.ONE,
		_unshaded(Color(1.0, 0.98, 0.9, 0.4)))
	_ctx_add("midday", s)
	# 432 overcast diffuse soft light: grey cloud ceiling following
	# the player, fill light flattens.
	s = _follow_site(432, "overcast", Vector3(0, 85, 0), 520.0)
	var specs: Array = []
	rng.seed = 43201
	for i in 10:
		specs.append([Vector3(rng.randf_range(-150, 150),
			rng.randf_range(-7, 7), rng.randf_range(-130, 130)),
			Vector3(rng.randf_range(90, 150), 13.0,
				rng.randf_range(70, 110))])
	_puffs(s, specs, Color(0.78, 0.8, 0.84, 0.78))
	_ctx_add("overcast", s)
	# 433 storm green-grey light: green-grey storm ceiling + fill tint.
	s = _follow_site(433, "storm_light", Vector3(0, 78, -40), 520.0)
	specs = []
	rng.seed = 43301
	for i in 9:
		specs.append([Vector3(rng.randf_range(-150, 150),
			rng.randf_range(-8, 8), rng.randf_range(-110, 110)),
			Vector3(rng.randf_range(90, 145), 15.0,
				rng.randf_range(70, 105))])
	_puffs(s, specs, Color(0.42, 0.52, 0.48, 0.82))
	_ctx_add("storm_light", s)
	# 434 snow bounce fill light: bright snowfield glare patches +
	# upward fill in winter.
	s = _site_g(434, "snow_bounce", Vector2(-152, -322), 230.0)
	_mm(s, _disc(16), _scatter(s, 30, 22.0, 434, 5.0, 9.0, 0.1, false, 0.06),
		_vary(Color(0.96, 0.98, 1.0, 0.95), 30, 434),
		_mat(Color(1, 1, 1, 0.95), 0.3, 0.35, true))
	_ctx_add("snow_bounce", s)
	# 435 forest canopy dapple light: moving light pools under canopy.
	s = _site_g(435, "dapple", Vector2(306, 306), 180.0)
	xf = []
	cols = []
	rng.seed = 43501
	for i in 42:
		xf.append(_xf(Vector3(rng.randf_range(-15, 15), 0.1,
			rng.randf_range(-15, 15)),
			Vector3(rng.randf_range(1.6, 3.4), 0.12,
				rng.randf_range(1.6, 3.4))))
		cols.append(Color(1.0, 0.94, 0.72, 0.62))
	var dapple := _mm(s, _disc(12), xf, cols, _vc(0.9, 0.45))
	_anim_add("dapple", dapple, 1.0, 0.0, 0.4)
	_ctx_add("dapple", s)
	# 436 cave darkness adaptation: dark cave mouth + adaptation
	# overlay state (darkens on entry, eyes adapt over seconds).
	s = _site_g(436, "cave_adapt", Vector2(152, -118), 190.0)
	_one(s, _disc(18), Vector3(0, 2.6, 0), Vector3(7.5, 5.6, 0.6),
		_mat(Color(0.03, 0.03, 0.05)), Vector3(0, 1.37, 0))
	_mm(s, _sph(), _scatter(s, 20, 9.0, 436, 0.9, 2.2, 0.5),
		_vary(Color(0.5, 0.49, 0.47), 20, 436), _vc(), true)
	# 438 lantern glow pools night: lantern posts along the town path
	# with glow pools + 3 real omni lights, dusk/night.
	s = _site_g(438, "lanterns", Vector2(0, 8), 200.0)
	xf = []
	cols = []
	var heads: Array = []
	var head_cols: Array = []
	var pools: Array = []
	var pool_cols: Array = []
	var lantern_xz := [Vector2(-4.5, -34), Vector2(4.5, -18),
		Vector2(-4.5, -2), Vector2(4.5, 14), Vector2(-4.5, 30),
		Vector2(4.5, 46)]
	for i in lantern_xz.size():
		var p: Vector2 = lantern_xz[i]
		var wy := _gy(p.x, p.y) - s.position.y
		xf.append(_xf(Vector3(p.x, wy + 1.55, p.y - 8.0),
			Vector3(0.2, 3.1, 0.2)))
		cols.append(Color(0.3, 0.24, 0.18))
		heads.append(_xf(Vector3(p.x, wy + 3.3, p.y - 8.0),
			Vector3.ONE * 0.62))
		head_cols.append(Color(1.0, 0.78, 0.42))
		pools.append(_xf(Vector3(p.x, wy + 0.09, p.y - 8.0),
			Vector3(5.6, 0.12, 5.6)))
		pool_cols.append(Color(1.0, 0.8, 0.45, 0.34))
		if i % 2 == 0:
			var omni := OmniLight3D.new()
			omni.position = Vector3(p.x, wy + 3.3, p.y - 8.0)
			omni.light_color = Color(1.0, 0.78, 0.45)
			omni.light_energy = 0.0
			omni.omni_range = 11.0
			s.add_child(omni)
			_lantern_lights.append(omni)
	_mm(s, _box(), xf, cols, _vc(), true)
	_mm(s, _box(), heads, head_cols, _vc(0.6, 1.6))
	_mm(s, _disc(16), pools, pool_cols, _vc(0.9, 0.4))
	_ctx_add("lantern", s)
	# 439 village window lights dusk: emissive windows on the five
	# authored town houses (positions mirror main.gd house list).
	s = _site_g(439, "window_lights", Vector2(0, 16), 210.0)
	xf = []
	cols = []
	var houses := [[Vector3(21, 0, 3), -1.35], [Vector3(-16, 0, 40), 0.35],
		[Vector3(16, 0, 40), -0.35], [Vector3(-30, 0, -12), 1.0],
		[Vector3(30, 0, -14), -1.0]]
	for house in houses:
		var hp: Vector3 = house[0]
		var rot_y := float(house[1])
		var basis := Basis(Vector3.UP, rot_y)
		for local in [Vector3(-2.2, 2.1, 4.62), Vector3(2.2, 2.1, 4.62),
				Vector3(-2.2, 4.3, 4.62), Vector3(2.2, 4.3, 4.62),
				Vector3(4.62, 2.6, 0.0), Vector3(-4.62, 2.6, 0.0)]:
			var wp: Vector3 = hp + basis * local \
				- Vector3(s.position.x, 0, s.position.z)
			var side := absf(local.x) > 4.0
			xf.append(_xf(Vector3(wp.x, local.y, wp.z),
				Vector3(1.05, 1.35, 0.14),
				Vector3(0, rot_y + (PI * 0.5 if side else 0.0), 0)))
			cols.append(Color(1.0, 0.8, 0.45).lerp(
				Color(1.0, 0.66, 0.32), rng.randf()))
	_mm(s, _box(), xf, cols, _vc(0.5, 1.8))
	_ctx_add("window", s)
	# 445 eclipse shadow events: dark disc + corona crossing the sun
	# on scheduled eclipse days; dims the fill light.
	s = _site(445, "eclipse", Vector3(40, 260, -140), 720.0)
	_sky_sites[445] = Vector3(0.24, 0.82, -0.52).normalized()
	_one(s, _sph(), Vector3.ZERO, Vector3.ONE * 30.0,
		_unshaded(Color(0.05, 0.05, 0.08, 1.0)))
	_one(s, _torus(31.0, 37.0), Vector3(0, 0, -2), Vector3.ONE,
		_unshaded(Color(0.95, 0.96, 1.0, 0.85)))
	_ctx_add("eclipse", s)
	# 446 solstice sun path extremes: high summer / low winter arc.
	s = _site(446, "solstice_arc", Vector3(0, 120, -320), 720.0)
	_sky_sites[446] = Vector3(0.0, 0.52, -0.86).normalized()
	var sol := _one(s, _torus(150.0, 153.0), Vector3(0, -98, 0),
		Vector3.ONE, _unshaded(Color(1.0, 0.86, 0.5, 0.26)))
	sol.rotation_degrees = Vector3(114, 0, 0)
	_ctx_add("solstice", s)
	# 447 equinox equal day night: mid-height arc, due-east sunrise
	# marker.
	s = _site(447, "equinox_arc", Vector3(0, 105, -320), 720.0)
	_sky_sites[447] = Vector3(0.06, 0.46, -0.89).normalized()
	var equ := _one(s, _torus(150.0, 153.0), Vector3(0, -98, 0),
		Vector3.ONE, _unshaded(Color(0.85, 0.92, 1.0, 0.24)))
	equ.rotation_degrees = Vector3(132, 0, 0)
	_one(s, _sph(), Vector3(148, -92, 0), Vector3.ONE * 8.0,
		_unshaded(Color(1.0, 0.9, 0.62, 0.9)))
	_ctx_add("equinox", s)
	# 448 polar day summer nights: midnight-sun glow that never sets
	# (north horizon, summer night).
	s = _site(448, "polar_day", Vector3(0, 40, -340), 720.0)
	_sky_sites[448] = Vector3(0.0, 0.22, -0.98).normalized()
	_one(s, _sph(), Vector3.ZERO, Vector3(90, 26, 14),
		_unshaded(Color(1.0, 0.82, 0.55, 0.7)))
	_ctx_add("polar_day", s)
	# 449 alpenglow pink peaks: pink-lit caps on the west massif.
	s = _site(449, "alpenglow", Vector3(-560, 44, -60), 520.0)
	xf = []
	cols = []
	for spec in [[-40.0, 8.0, -30.0, 46.0], [6.0, 16.0, 4.0, 58.0],
			[48.0, 6.0, 30.0, 40.0]]:
		xf.append(_xf(Vector3(spec[0], spec[1], spec[2]),
			Vector3(spec[3], spec[3] * 0.62, spec[3])))
		cols.append(Color(0.98, 0.62, 0.72))
	_mm(s, _cyl(0.05, 10), xf, cols, _vc(0.85, 0.55))
	_ctx_add("alpenglow", s)
	# 450 earthshine crescent moon: faint full disc inside the
	# crescent, tracking the ElementsFx moon orbit.
	s = _site(450, "earthshine", Vector3(140, 190, -300), 720.0)
	_one(s, _sph(), Vector3.ZERO, Vector3.ONE * 21.0,
		_unshaded(Color(0.55, 0.62, 0.78, 0.42)))
	_one(s, _sph(), Vector3(7.5, 1.5, 2.0), Vector3.ONE * 19.0,
		_unshaded(Color(0.96, 0.97, 1.0, 0.95)))
	_ctx_add("earthshine", s)
	# 451 sun pillar ice crystals: vertical light column above the
	# low sun, cold clear dawn/dusk.
	s = _site(451, "sun_pillar", Vector3(-330, 80, -40), 720.0)
	_sky_sites[451] = Vector3(-0.93, 0.36, -0.1).normalized()
	_one(s, _box(), Vector3.ZERO, Vector3(9, 150, 6),
		_unshaded(Color(1.0, 0.85, 0.6, 0.55)))
	_ctx_add("sun_pillar", s)
	# 452 parhelion mock suns: bright spots flanking the low sun.
	s = _site(452, "parhelion", Vector3(-325, 62, 30), 720.0)
	_sky_sites[452] = Vector3(-0.92, 0.3, 0.16).normalized()
	for side in [-1.0, 1.0]:
		_one(s, _sph(), Vector3(side * 78.0, 0, 0),
			Vector3(30, 19, 9), _unshaded(Color(1.0, 0.88, 0.66, 0.8)))
	_one(s, _torus(76.0, 79.0), Vector3.ZERO, Vector3.ONE,
		_unshaded(Color(0.95, 0.92, 0.88, 0.35)), Vector3(PI * 0.5, 0, 0))
	_ctx_add("parhelion", s)
	# 453 sky gradient pollution glow towns: amber dome over Emberfall
	# at night.
	s = _site(453, "pollution_glow", Vector3(0, 26, 16), 420.0)
	_one(s, _sph(), Vector3.ZERO, Vector3(190, 52, 170),
		_mat(Color(1.0, 0.72, 0.38, 0.2), 1.0))
	_ctx_add("pollution", s)
	# 454 lightning lit cloud interiors (partial): storm cloud mass
	# whose emission flashes with the lightning_flash context.
	s = _follow_site(454, "lit_clouds", Vector3(20, 72, -70), 520.0)
	_cloud_lit_mat = StandardMaterial3D.new()
	_cloud_lit_mat.albedo_color = Color(0.4, 0.44, 0.52, 0.9)
	_cloud_lit_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cloud_lit_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_cloud_lit_mat.emission_enabled = true
	_cloud_lit_mat.emission = Color(0.85, 0.9, 1.0)
	_cloud_lit_mat.emission_energy_multiplier = 0.0
	xf = []
	cols = []
	rng.seed = 45401
	for i in 11:
		xf.append(_xf(Vector3(rng.randf_range(-95, 95),
			rng.randf_range(-9, 10), rng.randf_range(-45, 45)),
			Vector3(rng.randf_range(55, 95), rng.randf_range(16, 26),
				rng.randf_range(40, 65))))
		cols.append(Color.WHITE)
	_mm(s, _sph(), xf, cols, _cloud_lit_mat)
	_ctx_add("lit_clouds", s)
	# 455 rainbow opposite sun position (partial): arc placed opposite
	# the sun azimuth from time-of-day, after rain while clearing.
	s = _follow_site(455, "rainbow_opp", Vector3(0, 26, -190), 560.0)
	var band_cols := [Color(0.95, 0.35, 0.3, 0.55),
		Color(0.97, 0.62, 0.28, 0.55), Color(0.98, 0.9, 0.4, 0.55),
		Color(0.45, 0.85, 0.45, 0.55), Color(0.4, 0.6, 0.95, 0.55),
		Color(0.62, 0.45, 0.9, 0.55)]
	for i in band_cols.size():
		_one(s, _torus(86.0 + i * 3.6, 89.2 + i * 3.6),
			Vector3(0, -34, -i * 0.8), Vector3.ONE,
			_unshaded(band_cols[i]), Vector3(PI * 0.5, 0, 0))
	_ctx_add("rainbow", s)


# ---- particles -----------------------------------------------------------

func _build_particles() -> void:
	var rng := RandomNumberGenerator.new()
	# 467 snowflake particles: player-following snowfall (winter precip).
	var s := _follow_site(467, "snowflakes", Vector3(0, 10, 0))
	_particles(s, Vector3.ZERO, 520, Color(0.97, 0.98, 1.0, 0.95), 0.14,
		Vector3(1.6, -2.6, 1.1), Vector3(0, -0.9, 0), 30.0, 6.5,
		Vector3(18.0, 6.0, 18.0))
	_ctx_add("snowfall", s)
	# 468 blowing sand particles: ground-hugging sand streamers.
	s = _follow_site(468, "blowing_sand", Vector3(0, 1.6, 0))
	_particles(s, Vector3.ZERO, 460, Color(0.88, 0.76, 0.55, 0.8), 0.11,
		Vector3(9.5, 0.7, 6.5), Vector3(0, -1.6, 0), 16.0, 3.2,
		Vector3(18.0, 1.6, 18.0))
	_ctx_add("blowing_sand", s)
	# 471 butterfly swarm particles: fluttering swarm over meadow.
	s = _site_g(471, "butterfly_swarm", Vector2(92, 62), 180.0)
	var xf: Array = []
	var cols: Array = []
	rng.seed = 47101
	for i in 46:
		xf.append(_xf(Vector3(rng.randf_range(-13, 13),
			rng.randf_range(0.7, 2.6), rng.randf_range(-13, 13)),
			Vector3(0.42, 0.1, 0.34), Vector3(0, rng.randf() * TAU, 0.5)))
		cols.append(Color(0.95, 0.6, 0.25).lerp(
			Color(0.55, 0.65, 0.98), rng.randf()))
	var swarm := _mm(s, _box(), xf, cols, _vc(0.8, 0.3))
	_anim_add("flutter", swarm, 1.0, 0.0, 1.1)
	_mm(s, _sph(), _scatter(s, 60, 14.0, 471, 0.3, 0.55, 0.35),
		_vary(Color(0.95, 0.75, 0.85), 60, 471, 0.3), _vc(0.85))
	_ctx_add("day", s)
	# 472 midge clouds over water: dancing midge columns at dusk.
	s = _site(472, "midges", Vector3(122, 0.6, 348), 170.0)
	for i in 4:
		_particles(s, Vector3((i - 1.5) * 7.0, 1.2, sin(i * 2.2) * 5.0),
			110, Color(0.35, 0.32, 0.28, 0.85), 0.07,
			Vector3(0.3, 0.9, 0.25), Vector3(0, -0.25, 0), 48.0, 3.6,
			Vector3(1.6, 1.5, 1.6))
	_ctx_add("dusk", s)
	# 473 bat flight dusk particles: bats streaming from the cave.
	s = _site_g(473, "bats", Vector2(150, -112), 190.0)
	xf = []
	cols = []
	rng.seed = 47301
	for i in 38:
		xf.append(_xf(Vector3(rng.randf_range(-16, 16),
			rng.randf_range(2.5, 9.0), rng.randf_range(-12, 14)),
			Vector3(0.85, 0.12, 0.4), Vector3(0, rng.randf() * TAU, 0.4)))
		cols.append(Color(0.22, 0.2, 0.26))
	var bats := _mm(s, _box(), xf, cols, _vc(0.95))
	_anim_add("flutter", bats, 1.6, 0.0, 2.4)
	_ctx_add("dusk", s)
	# 474 bird flock murmuration: wheeling flock over the fields.
	s = _site(474, "murmuration", Vector3(202, 34, 202), 420.0)
	xf = []
	cols = []
	rng.seed = 47401
	for i in 130:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 26.0
		xf.append(_xf(Vector3(cos(a) * r, rng.randf_range(-6, 6),
			sin(a) * r * 0.6), Vector3(0.95, 0.16, 0.45),
			Vector3(0, -a, 0.35)))
		cols.append(Color(0.2, 0.2, 0.26).lerp(
			Color(0.38, 0.38, 0.46), rng.randf()))
	var flock := _mm(s, _box(), xf, cols, _vc(0.95))
	_anim_add("murmuration", flock, 1.0, 0.0, 0.0)
	_ctx_add("dusk", s)
	# 476 spray at wave impacts (partial): spray bursts + foam at
	# lake-shore rocks.
	s = _site(476, "wave_spray", Vector3(72, -0.3, 332), 180.0)
	_mm(s, _sph(), _scatter(s, 18, 10.0, 476, 1.0, 2.4, 0.4, true),
		_vary(Color(0.5, 0.52, 0.5), 18, 476), _vc(0.5), true)
	_particles(s, Vector3(0, 1.0, 0), 190, Color(0.92, 0.97, 1.0, 0.85),
		0.16, Vector3(1.2, 3.6, 0.9), Vector3(0, -6.5, 0), 42.0, 1.5,
		Vector3(9.0, 0.7, 8.0))
	var foam := _one(s, _torus(5.5, 6.6), Vector3(0, 0.18, 0),
		Vector3.ONE, _unshaded(Color(0.94, 0.98, 1.0, 0.6)),
		Vector3(PI * 0.5, 0, 0))
	_anim_add("ring", foam, 1.0, 0.0, 0.9)
	# 477 drip splash cave pools: drips + splash rings in cave pool.
	s = _site_g(477, "cave_drip_splash", Vector2(146, -108), 170.0)
	_one(s, _disc(16), Vector3(0, 0.16, 0), Vector3(8.5, 0.3, 6.5),
		_mat(Color(0.16, 0.34, 0.48, 0.94), 0.15, 0.25))
	_particles(s, Vector3(0, 4.6, 0), 70, Color(0.82, 0.92, 1.0, 0.9),
		0.1, Vector3(0, -1.6, 0), Vector3(0, -8.0, 0), 3.0, 1.15,
		Vector3(3.4, 0.3, 2.6))
	for i in 3:
		var ring := _one(s, _torus(0.55, 0.75),
			Vector3((i - 1) * 2.2, 0.36, sin(i * 2.4) * 1.4),
			Vector3.ONE, _unshaded(Color(0.88, 0.96, 1.0, 0.7)),
			Vector3(PI * 0.5, 0, 0))
		_anim_add("ring", ring, 1.0, 0.0, float(i) * 2.1)
	_mm(s, _cyl(0.05, 6), _scatter(s, 16, 6.0, 477, 0.8, 1.8, 4.6, true),
		_vary(Color(0.7, 0.74, 0.78), 16, 477), _vc(0.6))
	# 478 dust devil particle column: spinning dust column, hot dry.
	s = _site_g(478, "dust_devil", Vector2(456, 196), 220.0)
	var devil := Node3D.new()
	s.add_child(devil)
	_particles(devil, Vector3(0, 5.5, 0), 320,
		Color(0.85, 0.74, 0.55, 0.75), 0.34, Vector3(0.4, 4.6, 0.3),
		Vector3(0, 1.2, 0), 26.0, 3.4, Vector3(2.4, 5.5, 2.4))
	_one(devil, _cyl(0.42, 12), Vector3(0, 5.5, 0), Vector3(6.5, 12.0, 6.5),
		_shader_mat(FLOW_SHADER, Color(0.86, 0.75, 0.56, 0.34),
			{"speed": 3.2, "density": 12.0}))
	_anim_add("spin_wander", devil, 1.0, 5.0, 0.0)
	_ctx_add("dust_devil", s)
	# 479 heat shimmer particle distortion (partial): rising distorted
	# air particles over the playa.
	s = _site_g(479, "shimmer_particles", Vector2(438, 218), 190.0)
	_particles(s, Vector3(0, 1.4, 0), 240, Color(1.0, 0.97, 0.9, 0.5),
		0.3, Vector3(0.5, 2.2, 0.4), Vector3(0, 0.7, 0), 30.0, 3.2,
		Vector3(14.0, 1.2, 12.0))
	_ctx_add("shimmer", s)
	# 480 magic arcane motes zones: drifting arcane motes at the temple.
	s = _site_g(480, "arcane_motes", Vector2(-150, -360), 200.0)
	_particles(s, Vector3(0, 2.6, 0), 220, Color(0.62, 0.85, 1.0, 0.9),
		0.13, Vector3(0.6, 0.55, 0.45), Vector3(0, 0.06, 0), 48.0, 8.5,
		Vector3(15.0, 3.0, 13.0))
	_particles(s, Vector3(0, 1.6, 0), 110, Color(0.85, 0.62, 1.0, 0.85),
		0.1, Vector3(-0.5, 0.45, 0.6), Vector3(0, 0.05, 0), 48.0, 9.5,
		Vector3(12.0, 2.4, 11.0))
	_one(s, _torus(7.5, 8.1), Vector3(0, 0.22, 0), Vector3.ONE,
		_unshaded(Color(0.6, 0.85, 1.0, 0.55)), Vector3(PI * 0.5, 0, 0))
	_ctx_add("arcane", s)


# ---- sound / life ----------------------------------------------------------
## Procedural audio: 16-bit mono WAV loops generated in code (no assets).
## cuckoo two-note, woodpecker drum rolls, cicada shimmer, wolf howl,
## deer bark, stream babble (filtered noise, pitch by flow), cave drip
## echo (drips + decaying repeats), pine wind gusts (swelling noise).

func _stream(kind: String) -> AudioStreamWAV:
	var rate := 22050
	var dur := 6.0
	var frames := int(rate * dur)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91000 + kind.hash() % 10000
	var notes: Array = []  # [start, len, f0, f1, gain]
	match kind:
		"cuckoo":
			for start in [0.3, 2.4, 4.5]:
				notes.append([start, 0.32, 740.0, 700.0, 0.75])
				notes.append([start + 0.42, 0.42, 587.0, 560.0, 0.8])
		"woodpecker":
			for start in [0.4, 2.2, 4.1]:
				for k in 14:
					notes.append([start + k * 0.055, 0.035, 1150.0,
						820.0, 0.85 - k * 0.03])
		"wolf":
			notes.append([0.5, 2.6, 392.0, 587.0, 0.7])
			notes.append([3.4, 2.2, 440.0, 659.0, 0.55])
		"deer":
			for start in [0.6, 1.15, 3.2, 3.75, 4.3]:
				notes.append([start, 0.22, 620.0, 310.0, 0.95])
		"cave_drip":
			for start in [0.4, 1.9, 3.3, 4.8]:
				for echo in 4:
					notes.append([start + echo * 0.34, 0.16,
						1450.0 - echo * 130.0, 880.0,
						0.8 * pow(0.55, echo)])
	var lp := 0.0
	for i in frames:
		var tt := float(i) / rate
		var v := 0.0
		for note in notes:
			var lt := tt - float(note[0])
			var ln := float(note[1])
			if lt >= 0.0 and lt < ln:
				var f := lerpf(float(note[2]), float(note[3]), lt / ln)
				var env := sin(PI * lt / ln)
				# Wolf howl: vibrato + slow swell instead of a pluck.
				if kind == "wolf":
					f *= 1.0 + sin(TAU * 5.5 * lt) * 0.012
					env = pow(sin(PI * lt / ln), 0.6)
				v += sin(TAU * f * lt) * env * env * float(note[4])
		match kind:
			"cicada":
				var pulse := 0.55 + 0.45 * sin(TAU * 23.0 * tt)
				var swell := 0.6 + 0.4 * sin(TAU * tt / dur)
				v += (sin(TAU * 5200.0 * tt) * 0.32
					+ sin(TAU * 6800.0 * tt + sin(TAU * 31.0 * tt)) * 0.22) \
					* pulse * swell
			"stream":
				lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.16
				v += lp * 0.85 + sin(TAU * 900.0 * tt
					+ sin(TAU * 7.0 * tt) * 3.0) * 0.05
			"pine_wind":
				lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.045
				var gust := pow(0.5 + 0.5 * sin(TAU * tt / dur
					+ sin(TAU * tt / 2.3) * 0.8), 1.6)
				v += lp * (0.25 + gust * 1.15)
		var sample := int(clampf(v, -1.0, 1.0) * 11500.0)
		data.encode_s16(i * 2, sample)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = frames
	return stream


func _audio_site(register_no: int, site_name: String, xz: Vector2,
		kind: String, perch: String) -> Node3D:
	var s := _site_g(register_no, site_name, xz, 220.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 86000 + register_no
	match perch:
		"trees":
			var xf: Array = []
			var cols: Array = []
			var canopies: Array = []
			var canopy_cols: Array = []
			for i in 9:
				var lx := rng.randf_range(-14, 14)
				var lz := rng.randf_range(-14, 14)
				var wy := _gy(s.position.x + lx, s.position.z + lz) \
					- s.position.y
				var h := rng.randf_range(5.5, 8.5)
				xf.append(_xf(Vector3(lx, wy + h * 0.5, lz),
					Vector3(0.55, h, 0.55)))
				cols.append(Color(0.42, 0.34, 0.26))
				canopies.append(_xf(Vector3(lx, wy + h * 0.92, lz),
					Vector3(h * 0.66, h * 0.5, h * 0.66)))
				canopy_cols.append(Color(0.3, 0.52, 0.3).lerp(
					Color(0.44, 0.62, 0.32), rng.randf()))
			_mm(s, _cyl(0.36, 7), xf, cols, _vc())
			_mm(s, _sph(), canopies, canopy_cols, _vc())
		"rocks":
			_mm(s, _sph(), _scatter(s, 20, 13.0, register_no, 1.0, 2.6, 0.5),
				_vary(Color(0.53, 0.52, 0.5), 20, register_no), _vc(), true)
		"water":
			_one(s, _box(), Vector3(0, 0.22, 0), Vector3(16, 0.3, 4.2),
				_shader_mat(FLOW_SHADER, Color(0.55, 0.8, 0.88, 0.92),
					{"speed": 2.0, "density": 15.0}), Vector3(0, 0.35, 0))
			_mm(s, _sph(), _scatter(s, 22, 11.0, register_no, 0.6, 1.6, 0.35),
				_vary(Color(0.54, 0.53, 0.5), 22, register_no), _vc())
		"cave":
			_one(s, _disc(16), Vector3(0, 2.4, 0), Vector3(6.8, 5.0, 0.6),
				_mat(Color(0.05, 0.05, 0.07)), Vector3(0, 1.2, 0))
			_mm(s, _cyl(0.06, 6),
				_scatter(s, 18, 7.0, register_no, 0.9, 2.0, 4.4, true),
				_vary(Color(0.72, 0.75, 0.78), 18, register_no), _vc(0.6))
	var player := AudioStreamPlayer3D.new()
	player.stream = _stream(kind)
	player.position = Vector3(0, 4.5, 0)
	player.unit_size = 15.0
	player.max_distance = 145.0
	player.volume_db = -60.0
	s.add_child(player)
	_audio[kind] = player
	return s


func _build_sound() -> void:
	# 491 cuckoo spring woods / 492 woodpecker / 493 cicada summer /
	# 495 wolf distant hills / 496 deer bark / 497 stream babble /
	# 499 cave drip echo / 500 pine wind gusts.
	_audio_site(491, "cuckoo", Vector2(-242, -182), "cuckoo", "trees")
	_audio_site(492, "woodpecker", Vector2(332, 322), "woodpecker", "trees")
	_audio_site(493, "cicada", Vector2(252, 122), "cicada", "trees")
	_audio_site(495, "wolf", Vector2(-452, -352), "wolf", "rocks")
	_audio_site(496, "deer_bark", Vector2(282, 202), "deer", "trees")
	_audio_site(497, "stream_babble", Vector2(150, -336), "stream", "water")
	_audio_site(499, "cave_drip", Vector2(154, -114), "cave_drip", "cave")
	_audio_site(500, "pine_wind", Vector2(-266, -196), "pine_wind", "trees")


func _build_sound_part(i: int) -> void:
	match i:
		0:
			_audio_site(491, "cuckoo", Vector2(-242, -182), "cuckoo", "trees")
		1:
			_audio_site(492, "woodpecker", Vector2(332, 322), "woodpecker", "trees")
		2:
			_audio_site(493, "cicada", Vector2(252, 122), "cicada", "trees")
		3:
			_audio_site(495, "wolf", Vector2(-452, -352), "wolf", "rocks")
		4:
			_audio_site(496, "deer_bark", Vector2(282, 202), "deer", "trees")
		5:
			_audio_site(497, "stream_babble", Vector2(150, -336), "stream", "water")
		6:
			_audio_site(499, "cave_drip", Vector2(154, -114), "cave_drip", "cave")
		7:
			_audio_site(500, "pine_wind", Vector2(-266, -196), "pine_wind", "trees")


# ---- build / context / animation -------------------------------------------

## Boot streaming: build_part() builds one category per call
## (main.gd deferred steps, parts in order 0..15);
## colliders return from the final part only. build() = all.
const BUILD_PARTS := 16


func build() -> Array:
	if _built:
		return _colliders
	for part in BUILD_PARTS:
		build_part(part)
	return _colliders


func build_part(part: int) -> Array:
	match part:
		0:
			set_meta("wv_no_batch", true)
			# Shared fill light for the light-register items (429-436, 445-448).
			_fill = DirectionalLight3D.new()
			_fill.name = "EnvRound4Fill"
			_fill.light_energy = 0.0
			_fill.shadow_enabled = false
			_fill.rotation_degrees = Vector3(-38, -30, 0)
			add_child(_fill)
			# Cave darkness adaptation overlay (436): vignette-dark sheet whose
			# alpha follows _adapt; mouse-transparent, below HUD layers.
			var layer := CanvasLayer.new()
			layer.layer = 1
			add_child(layer)
			_overlay = ColorRect.new()
			_overlay.color = Color(0.01, 0.01, 0.03, 0.0)
			_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
			layer.add_child(_overlay)
		1:
			_build_terrain()
		2:
			_build_water()
		3:
			_build_elements()
		4:
			_build_vegetation()
		5:
			_build_sky()
		6:
			_build_particles()
		7, 8, 9, 10, 11, 12, 13, 14:
			# Procedural audio synthesis is ~350 ms/site (VM): one
			# site per part so boot streaming never hitches on it.
			_build_sound_part(part - 7)
		15:
			_built = true
			set_context(_ctx)
			return _colliders
	return []


## 2 Hz context from main. Every conditional feature gates on a named
## factor; light factors blend into the shared fill light.
func set_context(ctx: Dictionary) -> void:
	for k in ctx:
		_ctx[k] = ctx[k]
	if ctx.has("focus"):
		_focus = ctx["focus"]
	if not _built:
		return
	var tod := float(_ctx.get("time_of_day", 0.42))
	var rain := float(_ctx.get("rain01", 0.0))
	var wet := float(_ctx.get("wetness", 0.0))
	var season := str(_ctx.get("season", "spring"))
	var state := str(_ctx.get("weather_state", "clear"))
	var wind := float(_ctx.get("wind_exposure", 0.4))
	var temp := float(_ctx.get("temperature_c", 18.0))
	var doy := int(_ctx.get("day_of_year", 80))
	var flash := float(_ctx.get("lightning_flash", 0.0))
	var dawn := clampf(1.0 - absf(tod - 0.27) / 0.1, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(tod - 0.73) / 0.1, 0.0, 1.0)
	var day := clampf(sin((tod - 0.25) * TAU) * 1.7 + 0.35, 0.0, 1.0)
	var night := clampf(1.0 - day * 2.2, 0.0, 1.0)
	var midday := clampf(1.0 - absf(tod - 0.5) / 0.13, 0.0, 1.0)
	var afternoon := clampf(1.0 - absf(tod - 0.62) / 0.14, 0.0, 1.0)
	var storm := 1.0 if state == "storm" else clampf(rain * 1.6 - 0.55,
		0.0, 1.0)
	var clear := clampf(1.0 - rain * 2.4, 0.0, 1.0)
	var winter := 1.0 if season == "winter" else 0.0
	var summer := 1.0 if season == "summer" else 0.0
	var spring := 1.0 if season == "spring" else 0.0
	var autumn := 1.0 if season == "autumn" else 0.0
	var cold := clampf(winter + dawn * 0.7 * clear + autumn * 0.4, 0.0, 1.0)
	var golden := clampf(dawn + dusk, 0.0, 1.0) * clear
	var heat := summer * clampf(midday + afternoon * 0.6, 0.0, 1.0) \
		* clear * clampf((temp - 16.0) / 14.0 + 0.45, 0.0, 1.0)
	# Snowfall accumulation state (316): grows in winter precip, melts
	# with warmth/spring. 2 Hz tick assumed (step 0.5 s of game time
	# scaled for visible change over a storm).
	if winter > 0.0 and rain > 0.05:
		_snow_accum = clampf(_snow_accum + rain * 0.012, 0.0, 1.0)
	elif season in ["spring", "summer"]:
		_snow_accum = clampf(_snow_accum - 0.008, 0.0, 1.0)
	# Eclipse (445): scheduled every 28 days near midday, or forced.
	var eclipse := float(_ctx.get("eclipse01", -1.0))
	if eclipse < 0.0:
		eclipse = midday * clear if doy % 28 == 14 else 0.0
	# Sun-path declination from day-of-year (446/447/448).
	var decl := -cos(TAU * float(doy - 355) / 365.0)  # +1 summer solstice
	var solstice := clampf(absf(decl) * 1.6 - 0.55, 0.0, 1.0) \
		* clampf(dawn + dusk + 0.25, 0.0, 1.0)
	var equinox := clampf(1.0 - absf(decl) * 2.6, 0.0, 1.0) \
		* clampf(dawn + dusk + 0.25, 0.0, 1.0)
	_factors = {
		"day": day, "dusk": dusk, "dawn": dawn, "night": night,
		"winter": winter, "autumn": autumn,
		"spring_summer": clampf(spring + summer, 0.0, 1.0),
		"summer_autumn": clampf(summer + autumn, 0.0, 1.0),
		"dusk_night": clampf(dusk + night, 0.0, 1.0),
		"shimmer": heat, "haze": heat * 0.9,
		"hail": storm * cold * clampf(rain + 0.35, 0.0, 1.0),
		"sleet": clampf(rain * 1.4 - 0.15, 0.0, 1.0) * cold
			* clampf(1.0 - storm * 0.5, 0.0, 1.0),
		"snow_accum": clampf(_snow_accum + winter * 0.35, 0.0, 1.0),
		"snowfall": winter * clampf(rain * 1.5 + storm * 0.5, 0.0, 1.0),
		"rime": cold * clampf(wet + dawn * 0.7, 0.0, 1.0) * clear,
		"hoar": dawn * clear * cold,
		"thaw": spring * day * clampf(0.45 + wet, 0.0, 1.0),
		"first_frost": autumn * dawn * clear,
		"short_day": winter * clampf(day + dawn + dusk, 0.0, 1.0),
		"monsoon": clampf(rain * 1.7 - 0.62, 0.0, 1.0)
			* clampf(summer + spring * 0.6, 0.0, 1.0),
		"dry_fire": summer * afternoon * clampf(storm + 0.3, 0.0, 1.0)
			* clampf(1.0 - wet * 1.8, 0.0, 1.0),
		"inversion": dawn * clear * clampf(1.0 - wind * 1.4, 0.0, 1.0),
		"katabatic": clampf(night + dawn, 0.0, 1.0) * clear,
		"sea_breeze": afternoon * clear * clampf(spring + summer, 0.0, 1.0),
		"rotor": day * clear * clampf(wind * 1.6 - 0.35, 0.0, 1.0),
		"pollen_haze": clampf(spring + summer, 0.0, 1.0) * day * clear,
		"dust_motes": day * clear,
		"ash_fall": clampf(summer * storm * clampf(1.0 - wet * 1.5,
			0.0, 1.0) + float(_ctx.get("ash01", 0.0)), 0.0, 1.0),
		"meteor": night * clear,
		"zodiacal": clampf(1.0 - absf(tod - 0.21) / 0.07, 0.0, 1.0) * clear,
		"green_flash": clampf(1.0 - absf(tod - 0.755) / 0.035, 0.0, 1.0)
			* clear,
		"belt_venus": dusk * clear, "earth_shadow": dusk * clear,
		"fog_bow": dawn * clampf(wet + (0.7 if state == "fog" else 0.0),
			0.0, 1.0),
		"brocken": dawn * clear * clampf(wet + 0.35, 0.0, 1.0),
		"blue_hour": clampf(1.0 - absf(tod - 0.79) / 0.07, 0.0, 1.0)
			+ clampf(1.0 - absf(tod - 0.21) / 0.07, 0.0, 1.0),
		"golden": golden, "midday": midday * clear,
		"overcast": clampf((0.85 if state == "cloudy" else 0.0)
			+ (0.6 if state == "fog" else 0.0)
			+ rain * 0.45 - storm * 0.5, 0.0, 1.0) * day,
		"storm_light": storm * day,
		"snow_bounce": winter * day * clear,
		"dapple": day * clear,
		"lantern": clampf(dusk + night, 0.0, 1.0),
		"window": clampf(dusk * 1.2 + night * 0.85, 0.0, 1.0),
		"eclipse": eclipse, "solstice": solstice, "equinox": equinox,
		"polar_day": summer * clampf(night + dusk, 0.0, 1.0),
		"alpenglow": golden, "earthshine": night * clear,
		"sun_pillar": golden * cold, "parhelion": golden * cold,
		"pollution": night,
		"lit_clouds": storm,
		"rainbow": day * clampf(wet * 1.3 - rain * 1.6, 0.0, 1.0)
			* clampf(dawn + dusk + afternoon * 0.7, 0.0, 1.0),
		"blowing_sand": clampf(wind * 1.5 - 0.3, 0.0, 1.0)
			* clampf(summer + autumn * 0.5, 0.0, 1.0) * clear * day,
		"dust_devil": heat * clampf(wind + 0.35, 0.0, 1.0),
		"arcane": clampf(dusk + night * 0.8 + 0.22, 0.0, 1.0),
		"declination": decl,
	}
	for kind in _factors:
		var f := float(_factors[kind])
		for raw_node in _ctx_nodes.get(kind, []):
			if is_instance_valid(raw_node):
				(raw_node as Node3D).visible = f > 0.04
		for entry in _ctx_mats.get(kind, []):
			var m: Material = entry[0]
			if m is ShaderMaterial:
				var c: Color = (m as ShaderMaterial) \
					.get_shader_parameter("tint")
				c.a = float(entry[1]) * clampf(f * 1.5, 0.0, 1.0)
				(m as ShaderMaterial).set_shader_parameter("tint", c)
	# Sky sites ride the focus; follow sites track the player.
	for reg in _sky_sites:
		var site: Node3D = _sites.get(reg, null)
		if site:
			site.position = _focus + (_sky_sites[reg] as Vector3) * 340.0
			if is_inside_tree():
				site.look_at(_focus + Vector3(0, 2, 0), Vector3.UP)
	for reg in _follow_sites:
		var fsite: Node3D = _sites.get(reg, null)
		if fsite:
			fsite.position = _focus + (_follow_sites[reg] as Vector3)
	# Earthshine tracks the ElementsFx moon orbit (same formula).
	var moon_site: Node3D = _sites.get(450, null)
	if moon_site:
		var moon_ang := (tod - 0.25) * TAU + PI
		var moon_dir := Vector3(cos(moon_ang) * 0.8, sin(moon_ang) * 0.62,
			-0.85).normalized()
		moon_site.position = _focus + moon_dir * 350.0
		if is_inside_tree() and moon_dir.y > -0.05:
			moon_site.look_at(_focus + Vector3(0, 2, 0), Vector3.UP)
		moon_site.visible = night > 0.25 and moon_dir.y > -0.02 \
			and clear > 0.3
	# Rainbow opposite the sun (455): sun azimuth from time-of-day,
	# arc placed on the anti-solar side of the player.
	var rb: Node3D = _sites.get(455, null)
	if rb:
		var sun_az := (tod - 0.25) * TAU
		var anti := Vector3(-cos(sun_az), 0, -sin(sun_az))
		rb.position = _focus + anti * 195.0 + Vector3(0, 24, 0)
		if is_inside_tree():
			rb.look_at(_focus + Vector3(0, 10, 0), Vector3.UP)
	# Shared fill light: blend named light factors (429-434, 445, 448).
	if _fill:
		var col := Color(0, 0, 0)
		var energy := 0.0
		var blends := [
			["blue_hour", Color(0.35, 0.48, 0.95), 0.34],
			["golden", Color(1.0, 0.68, 0.38), 0.42],
			["midday", Color(1.0, 0.99, 0.95), 0.3],
			["overcast", Color(0.82, 0.85, 0.9), 0.36],
			["storm_light", Color(0.45, 0.58, 0.5), 0.4],
			["snow_bounce", Color(0.9, 0.95, 1.05), 0.38],
			["polar_day", Color(1.0, 0.82, 0.58), 0.3],
			["short_day", Color(1.0, 0.8, 0.55), 0.26],
		]
		for b in blends:
			var f := float(_factors.get(b[0], 0.0))
			col += (b[1] as Color) * f * float(b[2])
			energy += f * float(b[2])
		energy *= 1.0 - eclipse * 0.85
		_fill.light_energy = clampf(energy, 0.0, 0.30)  # shadowless fill at dusk lit through trees = white patches vs sun shadow
		if energy > 0.01:
			_fill.light_color = Color(
				clampf(col.r / energy, 0, 1.2),
				clampf(col.g / energy, 0, 1.2),
				clampf(col.b / energy, 0, 1.2))
		# Winter short day (322) + solstice declination lower the sun.
		_fill.rotation_degrees = Vector3(
			-38.0 + winter * 17.0 - decl * 9.0, -30, 0)
	# Heat shimmer strength + crown sway gust uniforms (275/320/302).
	for m in _shimmer_mats:
		(m as ShaderMaterial).set_shader_parameter("strength",
			clampf(heat * 1.4, 0.0, 1.0))
	if _sway_mat:
		_sway_mat.set_shader_parameter("gust",
			clampf(0.03 + wind * 0.16 + storm * 0.12, 0.03, 0.34))
	# Lightning-lit cloud interiors flash (454).
	if _cloud_lit_mat:
		_cloud_lit_mat.emission_energy_multiplier = \
			clampf(flash * 2.4 + storm * 0.12, 0.0, 2.6)
	# Snow caps scale with accumulation (316).
	for cap in _snow_caps:
		if is_instance_valid(cap):
			var k := 0.35 + _snow_accum * 0.85 + winter * 0.25
			(cap as Node3D).scale = Vector3(k, 0.5 + _snow_accum, k)
	# Lantern omni energy (438).
	for omni in _lantern_lights:
		(omni as OmniLight3D).light_energy = \
			float(_factors["lantern"]) * 1.15
	# Audio factors + distance fade. Stream pitch follows flow (497):
	# rain + spring melt raise flow, pitch and gain follow.
	var flow := clampf(0.35 + rain * 0.9 + spring * 0.3
		+ _snow_accum * 0.2, 0.0, 1.6)
	_factors["stream_flow"] = flow
	_set_audio("cuckoo", spring * clampf(dawn + day * 0.6, 0.0, 1.0) * clear)
	_set_audio("woodpecker", day * clear
		* clampf(spring + autumn + 0.3, 0.0, 1.0))
	_set_audio("cicada", summer * clampf(midday + afternoon, 0.0, 1.0)
		* clear)
	_set_audio("wolf", night * clear)
	_set_audio("deer", clampf(dawn + dusk, 0.0, 1.0) * clear)
	_set_audio("stream", clampf(0.4 + flow * 0.45, 0.0, 1.0))
	_set_audio("cave_drip", clampf(0.35 + wet * 0.65, 0.0, 1.0))
	_set_audio("pine_wind", clampf(0.25 + wind * 0.85 + storm * 0.4,
		0.0, 1.0))
	var stream_p := audio_for("stream")
	if stream_p:
		stream_p.pitch_scale = clampf(0.82 + flow * 0.34, 0.8, 1.4)


func _set_audio(kind: String, factor: float) -> void:
	var player: AudioStreamPlayer3D = _audio.get(kind, null)
	if not player:
		return
	var site := player.get_parent() as Node3D
	var dist := _focus.distance_to(site.position) if site else 999.0
	var near := clampf(1.0 - dist / 145.0, 0.0, 1.0)
	var gain := factor * near
	player.volume_db = lerpf(-60.0, -13.0, gain) if gain > 0.03 else -60.0
	if gain > 0.03 and not player.playing:
		player.play()
	elif gain <= 0.03 and player.playing:
		player.stop()


func _process(delta: float) -> void:
	if not _built:
		return
	_t += delta
	# Cave darkness adaptation (436): near a cave mouth the overlay
	# darkens, then eyes adapt (alpha eases down) over ~6 s; leaving
	# resets adaptation so re-entry darkens again.
	var near_cave := false
	for cave in Terrain.CAVES:
		var e: Vector2 = cave.entrance
		if Vector2(_focus.x, _focus.z).distance_to(e) < 13.0:
			near_cave = true
			break
	var target := 0.62 if near_cave else 0.0
	var rate := 0.1 if near_cave else 0.55
	_adapt = move_toward(_adapt, target, delta * rate)
	if _overlay:
		_overlay.color.a = _adapt * (0.55 if near_cave else 1.0)
	# Pine wind gusts (500): gain swells with a gust envelope.
	var pine := audio_for("pine_wind")
	if pine and pine.playing:
		var gust := 0.72 + 0.28 * sin(_t * 0.55) * sin(_t * 0.23 + 1.7)
		pine.volume_db = clampf(pine.volume_db + (gust - 0.86) * 0.6,
			-60.0, -9.0)
	for e in _anim:
		var raw = e["node"]
		if not is_instance_valid(raw):
			continue
		var node := raw as Node3D
		if _focus.distance_squared_to(node.global_position) > 260.0 * 260.0 \
				and e["kind"] != "meteor":
			continue
		var kind: String = e["kind"]
		var phase := float(e["phase"])
		var amp := float(e["amp"])
		match kind:
			"ring":
				var cyc := fmod(_t * 0.32 + phase / TAU, 1.0)
				node.scale = Vector3.ONE * (0.4 + cyc * 1.9) * amp
				node.visible = cyc < 0.92
			"stalk":
				# Heron: slow stalk circle, periodic neck-strike dip.
				var a := _t * 0.14 + phase
				node.position = Vector3(cos(a) * float(e["radius"]), 0,
					sin(a) * float(e["radius"]))
				node.rotation.y = -a
				var strike := pow(maxf(sin(_t * 0.55 + phase), 0.0), 8.0)
				node.rotation.x = strike * 0.42
			"dive":
				# Kingfisher: perch, dive arc to water, return.
				var cyc2 := fmod(_t * 0.16 + phase / TAU, 1.0)
				if cyc2 < 0.62:
					node.position = e["base"]
					node.rotation.x = sin(_t * 2.4) * 0.14
				else:
					var t := (cyc2 - 0.62) / 0.38
					var arc := sin(t * PI)
					node.position = (e["base"] as Vector3) + Vector3(
						1.95 * t, -2.1 * arc + 0.4 * t, 1.2 * t)
					node.rotation.x = lerpf(0.9, -0.7, t)
			"skate":
				node.position.x = sin(_t * 0.7 + phase) * 1.6
				node.position.z = cos(_t * 0.53 + phase) * 1.3
			"drift":
				node.position.x = (e["base"] as Vector3).x \
					+ sin(_t * 0.09 + phase) * 2.6
			"meteor":
				var cyc3 := fmod(_t * 0.11 + phase, 1.0)
				node.position = Vector3(lerpf(60.0, -90.0, cyc3),
					lerpf(46.0, -34.0, cyc3), 0)
			"flutter":
				node.position.y = sin(_t * 2.6 + phase) * 0.45 * amp
				node.position.x = sin(_t * 0.4 + phase) * 2.2 * amp
				node.rotation.y = sin(_t * 0.31 + phase) * 0.5
			"murmuration":
				node.rotation.y = _t * 0.16
				node.position.y = (e["base"] as Vector3).y \
					+ sin(_t * 0.42) * 4.5
				var breathe := 1.0 + sin(_t * 0.8) * 0.13
				node.scale = Vector3(breathe, 1.0, 2.0 - breathe)
			"dapple":
				node.position.x = sin(_t * 0.35 + phase) * 1.1
				node.position.z = cos(_t * 0.27 + phase) * 0.9
			"spin_wander":
				node.rotation.y = _t * 5.2
				node.position.x = sin(_t * 0.21) * float(e["radius"])
				node.position.z = cos(_t * 0.17) * float(e["radius"]) * 0.8
