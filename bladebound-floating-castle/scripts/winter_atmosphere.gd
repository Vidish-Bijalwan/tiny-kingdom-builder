class_name BBWinterAtmosphere
extends Node3D
## Bladebound Reel2b winter atmosphere (FAST batch): five cold-air
## features, all Compatibility-safe (CPU particles, additive shader
## cones/planes, MultiMesh) and context-gated so summer daytime on
## Floor 1 costs ~zero draws.
##
##  1. Wispy Vapor chimneys — thin curling CPU-particle plumes over the
##     8 starter-town chimneys + 2 Frostreach shelter chimneys
##     (tangential accel curl + slow orbit, alpha <= 0.20, grows 7x).
##     Augments WV.chimney_smoke; emitting only within 200 m of focus.
##  2. Snow Flurry — one follow-focus CPU emitter (<= 520 flakes,
##     amount bucketed by intensity, never per-frame realloc) active
##     on Frostreach always, Floor 1 in winter, boosted by weather.
##  3. Volumetric lantern beams — fake additive cones (fresnel-soft
##     silhouette, bright at the orb, fading to a ground glow pool)
##     under the 6 plaza lantern pillars + 4 Frostreach path lanterns.
##     Night-gated, stronger in winter/fog. 4 MultiMesh draws total.
##  4. Auroral Curtain sky — 3 subdivided shader quads (2 over
##     Frostreach, 1 over town in winter) with animated curtain bands,
##     ray streaks and green->teal->violet gradient. Night + clear.
##  5. Vortex Field swirling snow — 4 orbit-velocity CPU emitters
##     (Frostreach lake/falls/path + winter plaza) over an animated
##     spiral ground-swirl shader disc (1 MultiMesh draw).
##
## Perf: no _process (shader TIME + particles only), no shadows,
## visibility_range_end culling, 25 draw nodes worst case all-on,
## ~0 when gated off. No colliders, no lambda, no WorkerThreadPool.
##
## Coordinator hook (main.gd):
##   winter_atmo = WinterAtmosphereRef.new(); add_child(winter_atmo)
##   for part in WinterAtmosphereRef.BUILD_PARTS:
##       _defer_step(..., Callable(self, "_build_winter_part").bind(part), 3)
##   winter_atmo.set_context({season, weather_state, time_of_day,
##       floor_num, focus})

const BUILD_PARTS := 5
const FROST_CENTRE := Vector3(1400, 0, 0)  # floor_zones centre_for_floor(3)
# Starter-town houses [pos, rot_y] mirroring main.gd town table; chimney
# local offset (3.1, 7.3, -1.4) is main._build_house's smoke anchor.
const TOWN_HOUSES := [
	[Vector3(-19, 0, 24), 0.75], [Vector3(19, 0, 24), -0.75],
	[Vector3(-21, 0, 4), 1.35], [Vector3(21, 0, 3), -1.35],
	[Vector3(-16, 0, 40), 0.35], [Vector3(16, 0, 40), -0.35],
	[Vector3(-30, 0, -12), 1.0], [Vector3(30, 0, -14), -1.0],
]
const FROST_HOUSES := [
	[Vector3(-18, 0, 26), 0.6], [Vector3(18, 0, 26), -0.6],
]
const CHIMNEY_LOCAL := Vector3(3.1, 7.3, -1.4)
const VORTEX_SITES := [  # [pos, frostreach?]
	[Vector3(1374, 0.3, -8), true],    # frozen lake edge
	[Vector3(1442, 0.3, 2), true],     # frozen falls
	[Vector3(1400, 0.3, -34), true],   # south path
	[Vector3(10, 0.3, 26), false],     # town plaza (winter only)
]

const BEAM_SHADER := """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.72, 0.42, 1.0);
uniform float strength = 0.0;
uniform float half_height = 2.1;
varying float h01;
void vertex() {
	h01 = clamp(VERTEX.y / half_height * 0.5 + 0.5, 0.0, 1.0);
}
void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float body = pow(h01, 1.5) * 0.75 + 0.10;
	float flicker = 0.92 + 0.08 * sin(TIME * 7.0 + VERTEX.x * 3.1);
	ALBEDO = tint.rgb;
	ALPHA = strength * body * pow(facing, 1.6) * 0.42 * flicker;
}
"""
const POOL_SHADER := """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.72, 0.42, 1.0);
uniform float strength = 0.0;
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = tint.rgb;
	ALPHA = strength * pow(smoothstep(1.0, 0.0, d), 2.0) * 0.30;
}
"""
const AURORA_SHADER := """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;
uniform float strength = 0.0;
uniform float seed = 0.0;
void vertex() {
	float sway = sin(UV.x * 12.566 + TIME * 0.11 + seed) * 7.0;
	VERTEX.z += sway * UV.y;
	VERTEX.y += sin(UV.x * 6.283 + TIME * 0.07 + seed * 2.0) * 3.0 * UV.y;
}
void fragment() {
	float drift = sin(UV.x * 9.0 + TIME * 0.06 + seed) * 0.55
		+ sin(UV.x * 23.0 - TIME * 0.045 + seed) * 0.25;
	float bands = 0.22 + 0.78 * pow(0.5 + 0.5
		* sin((UV.x * 7.0 + drift) * 6.2831), 1.8);
	float rays = 0.74 + 0.26 * sin((UV.x * 55.0 + drift * 6.0
		+ UV.y * 3.0) * 6.2831);
	float vert = smoothstep(1.0, 0.62, UV.y) * smoothstep(0.0, 0.30, UV.y);
	vec3 col = mix(vec3(0.15, 1.0, 0.50), vec3(0.10, 0.75, 0.85),
		smoothstep(0.75, 0.35, UV.y));
	col = mix(col, vec3(0.55, 0.25, 0.95), smoothstep(0.35, 0.02, UV.y));
	ALBEDO = col;
	float edge = smoothstep(0.0, 0.10, UV.x) * smoothstep(1.0, 0.90, UV.x);
	ALPHA = strength * bands * rays * vert * edge * 0.62;
}
"""
const SWIRL_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled;
uniform float strength = 0.0;
void fragment() {
	vec2 c = UV - 0.5;
	float r = length(c) * 2.0;
	float ang = atan(c.y, c.x);
	float spiral = pow(0.5 + 0.5 * sin(ang * 3.0 + r * 9.0 - TIME * 2.6), 1.4);
	ALBEDO = vec3(0.92, 0.96, 1.0);
	ALPHA = strength * spiral * smoothstep(1.0, 0.25, r) * 0.80;
}
"""

var _ctx: Dictionary = {}
var _built := [false, false, false, false, false]
var _vapor: Array = []        # CPUParticles3D
var _flurry: CPUParticles3D
var _flurry_bucket := -1
var _beam_mats: Array = []    # ShaderMaterial (strength driven)
var _beam_nodes: Array = []
var _aurora_mats: Array = []
var _aurora_nodes: Array = []  # [node, town_only]
var _vortex: Array = []       # [CPUParticles3D, frostreach?]
var _swirl_mat: ShaderMaterial
var _night := 0.0
var _winter01 := 0.0
var _frost := false
var _flurry01 := 0.0
var _aurora01 := 0.0
static var _dot_tex: Texture2D


static func feature_list() -> Array:
	return [
		"wispy vapor chimneys (curling CPU particle plumes)",
		"snow flurry (follow-focus flake emitter, weather-scaled)",
		"volumetric lantern beams (fake additive cones + glow pools)",
		"auroral curtain sky (Frostreach/night shader planes)",
		"vortex field swirling snow (orbit particle swirl + spiral disc)",
	]


func build() -> Array:
	for part in BUILD_PARTS:
		build_part(part)
	return []


func build_part(part: int) -> Array:
	if part < 0 or part >= BUILD_PARTS or _built[part]:
		return []
	_built[part] = true
	match part:
		0: _build_vapor()
		1: _build_flurry()
		2: _build_beams()
		3: _build_aurora()
		4: _build_vortex()
	if not _ctx.is_empty():
		set_context(_ctx)
	return []


func summary() -> Dictionary:
	var draws := 0
	var particles := 0
	var stack: Array = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is GeometryInstance3D and n != self:
			draws += 1
		if n is CPUParticles3D:
			particles += (n as CPUParticles3D).amount
		for c in n.get_children():
			stack.append(c)
	return {
		"features": feature_list().size(),
		"vapor_emitters": _vapor.size(),
		"flurry_amount": _flurry.amount if _flurry else 0,
		"beam_cones": 10, "aurora_planes": _aurora_nodes.size(),
		"vortex_emitters": _vortex.size(),
		"draw_nodes": draws, "cpu_particles_cap": particles,
		"night": _night, "winter01": _winter01, "frost": _frost,
		"flurry01": _flurry01, "aurora01": _aurora01,
	}


## 2 Hz context from main (same cadence as env rounds). All gating is
## here; no _process anywhere in this module.
func set_context(ctx: Dictionary) -> void:
	_ctx = ctx
	var tod := float(ctx.get("time_of_day", 0.5))
	_night = clampf(-sin((tod - 0.25) * TAU) * 2.0 + 0.3, 0.0, 1.0)
	var season := str(ctx.get("season", "spring"))
	_winter01 = {"winter": 1.0, "autumn": 0.35}.get(season, 0.0)
	var focus: Vector3 = ctx.get("focus", Vector3.ZERO)
	var floor_num := int(ctx.get("floor_num", 1))
	_frost = floor_num == 3 or focus.distance_to(FROST_CENTRE) < 320.0
	var state := str(ctx.get("weather_state", "clear"))
	var cold := 1.0 if _frost else _winter01
	# Vapor: chimneys breathe year-round, only near the focus.
	for p in _vapor:
		var e := p as CPUParticles3D
		e.emitting = e.global_position.distance_to(focus) < 200.0
	# Flurry intensity: Frostreach always snows lightly; town needs
	# winter. Weather scales it; amount bucketed to avoid reallocs.
	var wscale: float = {"clear": 0.45, "cloudy": 0.75, "fog": 0.6,
		"rain": 0.9, "storm": 1.0}.get(state, 0.5)
	_flurry01 = cold * wscale if _frost else _winter01 * wscale
	if _flurry:
		var bucket := 0
		if _flurry01 > 0.65: bucket = 520
		elif _flurry01 > 0.38: bucket = 340
		elif _flurry01 > 0.08: bucket = 180
		if bucket != _flurry_bucket:
			_flurry_bucket = bucket
			if bucket > 0:
				_flurry.amount = bucket
		_flurry.emitting = bucket > 0
		_flurry.visible = bucket > 0
		_flurry.global_position = focus + Vector3(0, 15, 0)
	# Lantern beams: any night, strongest in cold/fog air.
	var beam := _night * (0.45 + 0.55 * maxf(cold, 1.0 if state == "fog" else 0.0))
	for m in _beam_mats:
		(m as ShaderMaterial).set_shader_parameter("strength", beam)
	for n in _beam_nodes:
		(n as Node3D).visible = _night > 0.04
	# Aurora: Frostreach night sky; town only on winter nights; cloud
	# cover (rain/storm) mostly hides it.
	var clear_f: float = {"clear": 1.0, "fog": 0.35, "cloudy": 0.45,
		"rain": 0.12, "storm": 0.08}.get(state, 0.6)
	_aurora01 = _night * clear_f * (1.0 if _frost else _winter01 * 0.7)
	for m in _aurora_mats:
		(m as ShaderMaterial).set_shader_parameter("strength", _aurora01)
	for entry in _aurora_nodes:
		(entry[0] as Node3D).visible = _aurora01 > 0.03 \
			and (not bool(entry[1]) or _winter01 > 0.3)
	# Vortex fields: Frostreach sites near Frostreach, plaza in winter.
	var any_vortex := false
	for entry in _vortex:
		var e := entry[0] as CPUParticles3D
		var on: bool = (_frost if bool(entry[1]) else _winter01 > 0.3) \
			and e.global_position.distance_to(focus) < 240.0
		e.emitting = on
		e.visible = on
		any_vortex = any_vortex or on
	if _swirl_mat:
		_swirl_mat.set_shader_parameter("strength",
			0.4 + 0.6 * cold if any_vortex else 0.0)


# ------------------------------------------------------------- helpers --

static func _soft_dot() -> Texture2D:
	if _dot_tex:
		return _dot_tex
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	_dot_tex = ImageTexture.create_from_image(img)
	return _dot_tex


func _quad(size: float, additive: bool) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _soft_dot()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	return q


func _ramp(stops: Array) -> Gradient:
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	for s in stops:
		offs.append(float(s[0]))
		cols.append(s[1])
	g.offsets = offs
	g.colors = cols
	return g


func _grow_curve(from_v: float, to_v: float) -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, from_v))
	c.add_point(Vector2(0.45, lerpf(from_v, to_v, 0.45)))
	c.add_point(Vector2(1, to_v))
	return c


func _shader_mat(code: String, params: Dictionary) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


func _mm(mesh: Mesh, xforms: Array, range_end: float,
		node_name: String) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = range_end
	mmi.visibility_range_end_margin = 20.0
	add_child(mmi)
	return mmi


# -------------------------------------------------------------- vapor --

func _build_vapor() -> void:
	var root := Node3D.new()
	root.name = "WispyVaporChimneys"
	add_child(root)
	var quad := _quad(1.0, false)
	var ramp := _ramp([
		[0.0, Color(0.90, 0.93, 0.97, 0.0)],
		[0.18, Color(0.90, 0.93, 0.97, 0.25)],
		[0.65, Color(0.86, 0.90, 0.96, 0.11)],
		[1.0, Color(0.86, 0.90, 0.96, 0.0)]])
	var spots: Array = []
	for h in TOWN_HOUSES:
		spots.append(h[0] + Basis(Vector3.UP, float(h[1])) * CHIMNEY_LOCAL)
	for h in FROST_HOUSES:
		spots.append(FROST_CENTRE + h[0]
			+ Basis(Vector3.UP, float(h[1])) * CHIMNEY_LOCAL)
	for i in spots.size():
		var p := CPUParticles3D.new()
		p.name = "Vapor%d" % i
		p.position = spots[i]
		p.amount = 18
		p.lifetime = 8.0
		p.preprocess = 8.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.16
		p.direction = Vector3(0.18, 1.0, 0.06)
		p.spread = 6.0
		p.gravity = Vector3(0.30, 0.42, 0.05)  # buoyant + wind drift
		p.initial_velocity_min = 0.55
		p.initial_velocity_max = 0.85
		p.damping_min = 0.05
		p.damping_max = 0.12
		p.tangential_accel_min = 0.30  # the wisp curl
		p.tangential_accel_max = 0.65
		p.orbit_velocity_min = 0.03
		p.orbit_velocity_max = 0.09
		p.angle_min = -180.0
		p.angle_max = 180.0
		p.angular_velocity_min = -16.0
		p.angular_velocity_max = 16.0
		p.scale_amount_min = 0.45
		p.scale_amount_max = 0.75
		p.scale_amount_curve = _grow_curve(0.35, 3.4)
		p.color_ramp = ramp
		p.mesh = quad
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_range_end = 190.0
		p.visibility_range_end_margin = 20.0
		root.add_child(p)
		_vapor.append(p)


# ------------------------------------------------------------- flurry --

func _build_flurry() -> void:
	var p := CPUParticles3D.new()
	p.name = "SnowFlurry"
	p.amount = 340
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.local_coords = false  # flakes stay in world while emitter follows
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(30, 2, 30)
	p.direction = Vector3(0.28, -1.0, 0.12)
	p.spread = 16.0
	p.gravity = Vector3(0.35, -0.85, 0.10)
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 2.6
	p.damping_min = 0.25
	p.damping_max = 0.55
	p.tangential_accel_min = -0.35  # flutter, both ways
	p.tangential_accel_max = 0.35
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -40.0
	p.angular_velocity_max = 40.0
	p.scale_amount_min = 0.55
	p.scale_amount_max = 1.25
	p.color_ramp = _ramp([
		[0.0, Color(0.96, 0.98, 1.0, 0.0)],
		[0.12, Color(0.96, 0.98, 1.0, 0.85)],
		[0.85, Color(0.93, 0.96, 1.0, 0.75)],
		[1.0, Color(0.93, 0.96, 1.0, 0.0)]])
	p.mesh = _quad(0.15, false)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-42, -24, -42), Vector3(84, 30, 84))
	p.emitting = false
	p.visible = false
	add_child(p)
	_flurry = p


# -------------------------------------------------------------- beams --

func _build_beams() -> void:
	# Plaza lantern pillars: 6 orbs at r=13 around (0,16), y=3.95
	# (main._build_town_landmarks). Frostreach: 4 new path lanterns.
	var plaza: Array = []
	for i in 6:
		var a := i * TAU / 6.0
		plaza.append(Vector3(cos(a) * 13.0, 3.95, 16.0 + sin(a) * 13.0))
	var frost_orbs: Array = []
	for lp in [Vector3(-6, 0, 18), Vector3(6, 0, 18),
			Vector3(-6, 0, -16), Vector3(6, 0, -16)]:
		frost_orbs.append(FROST_CENTRE + lp + Vector3(0, 3.1, 0))
	# Frostreach lantern posts + orbs (plaza already has pillars/orbs).
	var post := CylinderMesh.new()
	post.top_radius = 0.07
	post.bottom_radius = 0.10
	post.height = 3.1
	post.radial_segments = 7
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.16, 0.18, 0.22)
	post_mat.roughness = 0.85
	post.material = post_mat
	var post_xf: Array = []
	var orb_xf: Array = []
	for o in frost_orbs:
		post_xf.append(Transform3D(Basis.IDENTITY,
			Vector3(o.x, 1.55, o.z)))
		orb_xf.append(Transform3D(Basis.IDENTITY.scaled(
			Vector3.ONE * 0.26), o))
	_beam_nodes.append(_mm(post, post_xf, 160.0, "FrostLanternPosts"))
	var orb := SphereMesh.new()
	orb.radius = 1.0
	orb.height = 2.0
	orb.radial_segments = 10
	orb.rings = 6
	var orb_mat := StandardMaterial3D.new()
	orb_mat.albedo_color = Color(0.65, 0.88, 1.0)
	orb_mat.emission_enabled = true
	orb_mat.emission = Color(0.55, 0.85, 1.0)
	orb_mat.emission_energy_multiplier = 2.0
	orb.material = orb_mat
	_beam_nodes.append(_mm(orb, orb_xf, 160.0, "FrostLanternOrbs"))
	# Fake volumetric cones: narrow at orb, wide at ground.
	var cone := CylinderMesh.new()
	cone.top_radius = 0.34
	cone.bottom_radius = 2.6
	cone.height = 4.2
	cone.radial_segments = 14
	var warm := _shader_mat(BEAM_SHADER,
		{"tint": Color(1.0, 0.72, 0.42), "half_height": 2.1})
	var icy := _shader_mat(BEAM_SHADER,
		{"tint": Color(0.55, 0.85, 1.0), "half_height": 2.1})
	_beam_mats.append(warm)
	_beam_mats.append(icy)
	var plaza_xf: Array = []
	for o in plaza:
		plaza_xf.append(Transform3D(Basis.IDENTITY,
			o + Vector3(0, -1.9, 0)))
	var frost_xf: Array = []
	for o in frost_orbs:
		frost_xf.append(Transform3D(
			Basis.IDENTITY.scaled(Vector3(0.82, 0.78, 0.82)),
			o + Vector3(0, -1.45, 0)))
	var cone_warm := cone.duplicate() as CylinderMesh
	cone_warm.material = warm
	var cone_icy := cone.duplicate() as CylinderMesh
	cone_icy.material = icy
	_beam_nodes.append(_mm(cone_warm, plaza_xf, 170.0, "LanternBeamsPlaza"))
	_beam_nodes.append(_mm(cone_icy, frost_xf, 170.0, "LanternBeamsFrost"))
	# Ground glow pools where the beams land.
	var disc := QuadMesh.new()
	disc.size = Vector2(5.6, 5.6)
	disc.orientation = QuadMesh.FACE_Y
	var pool_warm := _shader_mat(POOL_SHADER, {"tint": Color(1.0, 0.72, 0.42)})
	var pool_icy := _shader_mat(POOL_SHADER, {"tint": Color(0.55, 0.85, 1.0)})
	_beam_mats.append(pool_warm)
	_beam_mats.append(pool_icy)
	var pool_p: Array = []
	for o in plaza:
		pool_p.append(Transform3D(Basis.IDENTITY,
			Vector3(o.x, 0.06, o.z)))
	var pool_f: Array = []
	for o in frost_orbs:
		pool_f.append(Transform3D(
			Basis.IDENTITY.scaled(Vector3.ONE * 0.82),
			Vector3(o.x, 0.16, o.z)))
	var disc_w := disc.duplicate() as QuadMesh
	disc_w.material = pool_warm
	var disc_i := disc.duplicate() as QuadMesh
	disc_i.material = pool_icy
	_beam_nodes.append(_mm(disc_w, pool_p, 170.0, "LanternPoolsPlaza"))
	_beam_nodes.append(_mm(disc_i, pool_f, 170.0, "LanternPoolsFrost"))


# ------------------------------------------------------------- aurora --

func _build_aurora() -> void:
	var specs := [
		# [pos, size, rot_y, seed, town_only]
		[Vector3(1400, 108, -235), Vector2(540, 125), 0.0, 0.0, false],
		[Vector3(1245, 128, -255), Vector2(400, 95), 0.38, 2.7, false],
		[Vector3(0, 118, -265), Vector2(460, 105), 0.0, 5.1, true],
	]
	for i in specs.size():
		var s: Array = specs[i]
		var q := QuadMesh.new()
		q.size = s[1]
		q.subdivide_width = 64
		q.subdivide_depth = 8
		var mat := _shader_mat(AURORA_SHADER, {"seed": float(s[3])})
		q.material = mat
		var mi := MeshInstance3D.new()
		mi.name = "AuroralCurtain%d" % i
		mi.mesh = q
		mi.position = s[0]
		mi.rotation.y = float(s[2])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_aurora_mats.append(mat)
		_aurora_nodes.append([mi, bool(s[4])])


# ------------------------------------------------------------- vortex --

func _build_vortex() -> void:
	var quad := _quad(0.32, false)
	var ramp := _ramp([
		[0.0, Color(0.94, 0.97, 1.0, 0.0)],
		[0.15, Color(0.94, 0.97, 1.0, 0.95)],
		[0.80, Color(0.90, 0.95, 1.0, 0.55)],
		[1.0, Color(0.90, 0.95, 1.0, 0.0)]])
	for i in VORTEX_SITES.size():
		var site: Array = VORTEX_SITES[i]
		var p := CPUParticles3D.new()
		p.name = "VortexField%d" % i
		p.position = site[0]
		p.amount = 150
		p.lifetime = 5.5
		p.preprocess = 5.5
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 3.2
		p.direction = Vector3.UP
		p.spread = 24.0
		p.gravity = Vector3(0, 0.30, 0)
		p.initial_velocity_min = 1.6
		p.initial_velocity_max = 2.8
		p.damping_min = 0.08
		p.damping_max = 0.20
		p.orbit_velocity_min = 0.45  # the swirl
		p.orbit_velocity_max = 0.85
		p.tangential_accel_min = 1.1
		p.tangential_accel_max = 2.1
		p.radial_accel_min = -0.55  # tighten toward the column
		p.radial_accel_max = -0.20
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.3
		p.scale_amount_curve = _grow_curve(1.15, 0.45)
		p.color_ramp = ramp
		p.mesh = quad
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_range_end = 200.0
		p.visibility_range_end_margin = 20.0
		p.emitting = false
		p.visible = false
		add_child(p)
		_vortex.append([p, bool(site[1])])
	# Animated spiral ground-swirl under every vortex (1 draw).
	var disc := QuadMesh.new()
	disc.size = Vector2(13, 13)
	disc.orientation = QuadMesh.FACE_Y
	_swirl_mat = _shader_mat(SWIRL_SHADER, {})
	disc.material = _swirl_mat
	var xf: Array = []
	for site in VORTEX_SITES:
		var pos: Vector3 = site[0]
		xf.append(Transform3D(Basis.IDENTITY,
			Vector3(pos.x, 0.22, pos.z)))
	_mm(disc, xf, 200.0, "VortexGroundSwirl")
