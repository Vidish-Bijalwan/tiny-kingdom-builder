class_name BBEnvRound2
extends Node3D
## Bladebound environment round 2 (Lane R1): 91 ENVIRONMENT-500 items
## across terrain formations, ground materials, water dressing,
## elements/sky and vegetation groves. Every item is a real, visible,
## authored site in the world (no data-only rows).
##
## Perf contract (UHD budget): each feature is a site Node3D holding
## 1-4 MultiMeshInstance3D / merged meshes, distance-culled by
## visibility_range_end from the site origin, shadows off except a
## few hero formations. Far sites cost zero draws; town/forest only
## pay for the handful of sites in range. Animation is one _process
## over a small registry, skipped beyond 220 m from the focus.
##
## Coordinator hook (main.gd):
##   env_round2 = EnvRound2Ref.new(); add_child(env_round2)
##   colliders.append_array(env_round2.build())
##   # in the 2 Hz env context tick:
##   env_round2.set_context({season, weather_state, rain01,
##       time_of_day, focus, wind_speed, wetness})

const Terrain = preload("res://scripts/terrain.gd")

## [register #, name] — must match docs/ENVIRONMENT-500.md rows flipped
## to done by this lane. validate() proves uniqueness; the QA test
## asserts the count and that every site node exists.
const ITEMS := [
	# Terrain formations (20)
	[55, "hanging valleys above gorges"], [57, "knife-edge cols with wind gaps"],
	[58, "fault scarp cliff lines"], [59, "columnar basalt jointing"],
	[60, "slot canyon narrows"], [61, "natural rock bridges over gorges"],
	[62, "sea-stack style isolated pinnacles"], [63, "balanced rocking stones"],
	[64, "tor granite outcrops"], [65, "karst limestone pavement"],
	[66, "cliff overhang shelters"], [70, "cave crystal grottos"],
	[73, "stalactite curtains and flowstone"], [75, "erosion pedestal mushrooms rocks"],
	[78, "patterned ground stone circles"], [86, "oxbow scar depressions"],
	[90, "volcanic cinder cones"], [94, "hot spring travertine terraces"],
	[97, "salt pan polygons terrain"], [100, "mesa and butte plateaus"],
	# Ground materials (14)
	[157, "clay slick patches after rain"], [158, "laterite red earth zones"],
	[160, "chalk white path dust"], [162, "shell sand beaches"],
	[163, "black volcanic sand shores"], [165, "shingle storm ridges"],
	[166, "cobble armoured river beds"], [167, "silt flood deposits"],
	[174, "iron oxide red cliff staining"], [175, "copper green mineral staining"],
	[176, "sulfur yellow spring crusts"], [177, "moss cushions on boulders"],
	[179, "lichen crust on old walls ground"], [180, "root plate soil mounds"],
	# Water (23)
	[211, "dripping eaves and leaf drip"], [212, "gutter streams in villages"],
	[213, "flood rise after storms"], [215, "rapids whitewater chutes"],
	[216, "standing waves below boulders"], [217, "eddies behind bridge piers"],
	[218, "whirlpool below falls"], [219, "underwater caustics"],
	[220, "underwater god rays"], [228, "mangrove root tangles"],
	[230, "rock pool tide pools"], [231, "wave surf foam lines"],
	[233, "wind ripple catspaws on lake"], [234, "mirror calm dawn lake"],
	[235, "ice sheet freeze-over winter"], [236, "ice crack patterns and bubbles"],
	[238, "glacial milk turquoise water"], [244, "waterfall rainbow in spray"],
	[247, "submerged log jams"], [249, "mill leat channels"],
	[251, "terraced rice paddy water"], [252, "salt evaporation pans"],
	[264, "artesian fountain jets"], [265, "geyser eruptions"],
	# Elements / sky (14) — 249 above makes water 24, total 90
	[279, "dawn mist over river"], [282, "cloud shadows sweeping terrain"],
	[286, "lenticular caps over peaks"], [287, "banner clouds streaming summits"],
	[290, "double rainbows"], [293, "dust devils on dry flats"],
	[296, "spindrift off cornices"], [298, "seed parachutes drifting"],
	[301, "grass seed head shimmer wind"], [303, "banner and flag flutter wind"],
	[304, "smoke columns bending wind"], [309, "glow worms cave ceilings"],
	[310, "bioluminescent shore plankton"], [311, "will-o-wisp bog lights"],
	# Vegetation groves (19)
	[356, "pine forest altitude band"], [358, "birch groves white bark"],
	[359, "willow carr wet woodland"], [362, "rhododendron thickets"],
	[363, "bamboo groves swaying"], [367, "cactus stands desert"],
	[369, "heather moorland purple"], [371, "bracken fern banks"],
	[380, "sunflower field edges"], [381, "wheat field golden waves"],
	[383, "vineyard rows hillsides"], [385, "orchard blossom spring"],
	[386, "hedgerow networks fields"], [387, "ancient hollow oak landmarks"],
	[388, "lightning struck dead trees"], [390, "krummholz stunted treeline"],
	[398, "fairy ring mushrooms"], [415, "moonflower opening dusk"],
	[419, "wild garlic woodland carpet"],
]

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
const CAUSTIC_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 tint : source_color = vec4(0.65, 0.95, 1.0, 0.5);
void fragment() {
	vec2 p = UV * 46.0;
	float c = sin(p.x + sin(p.y * 1.3 + TIME * 0.9) * 2.0 + TIME * 0.7)
		* sin(p.y + sin(p.x * 1.1 - TIME * 0.8) * 2.0);
	c = pow(max(c, 0.0), 3.0);
	float edge = smoothstep(0.5, 0.32, length(UV - 0.5));
	ALBEDO = tint.rgb;
	ALPHA = tint.a * c * edge;
}
"""
const SWAY_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 tint : source_color = vec4(0.85, 0.68, 0.3, 1.0);
uniform float sway = 0.06;
void vertex() {
	float ph = MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.53;
	VERTEX.x += sin(TIME * 2.1 + ph) * sway * max(VERTEX.y, 0.0);
	VERTEX.z += cos(TIME * 1.7 + ph) * sway * 0.6 * max(VERTEX.y, 0.0);
}
void fragment() {
	ALBEDO = tint.rgb * COLOR.rgb;
	ROUGHNESS = 0.9;
}
"""
const FLAG_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 tint : source_color = vec4(0.62, 0.16, 0.18, 1.0);
uniform vec4 stripe : source_color = vec4(0.92, 0.8, 0.45, 1.0);
void vertex() {
	float k = UV.x;
	VERTEX.z += sin(UV.x * 9.0 - TIME * 7.0) * 0.16 * k;
	VERTEX.y += sin(UV.x * 6.0 - TIME * 5.2) * 0.05 * k;
}
void fragment() {
	float band = step(0.42, UV.y) * step(UV.y, 0.62);
	ALBEDO = mix(tint.rgb, stripe.rgb, band);
	ROUGHNESS = 0.85;
}
"""

const SOFT_DISC_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 tint : source_color = vec4(0.16, 0.2, 0.26, 0.16);
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = tint.rgb;
	ALPHA = tint.a * smoothstep(1.0, 0.25, d);
}
"""

var _built := false
var _t := 0.0
var _focus := Vector3.ZERO
var _ctx := {"season": "spring", "weather_state": "clear", "rain01": 0.0,
	"time_of_day": 0.42, "wind_speed": 1.5, "wetness": 0.0}
var _anim: Array = []        # {kind, node, base, phase, amp, radius}
var _ctx_nodes: Dictionary = {}  # kind -> Array[Node3D]
var _ctx_mats: Dictionary = {}   # kind -> Array[Material] w/ base alpha
var _sites: Dictionary = {}      # register # -> site Node3D
var _colliders: Array = []
var _mat_cache: Dictionary = {}
var _mesh_cache: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func validate() -> Dictionary:
	var seen := {}
	var dupes := 0
	for it in ITEMS:
		if seen.has(it[0]):
			dupes += 1
		seen[it[0]] = true
	return {"items": ITEMS.size(), "dupes": dupes,
		"sites_built": _sites.size(), "built": _built,
		"anim_entries": _anim.size(), "colliders": _colliders.size()}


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
	v["draw_nodes_total"] = draws  # before distance culling
	return v


func site_for(register_no: int) -> Node3D:
	return _sites.get(register_no, null)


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


func _vc_mat(rough: float = 0.92, emission: float = 0.0) -> StandardMaterial3D:
	return _mat(Color.WHITE, rough, emission, true)


func _shader_mat(code: String, tint: Color, extra: Dictionary = {}) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tint", tint)
	for k in extra:
		m.set_shader_parameter(k, extra[k])
	return m


func _box_mesh() -> BoxMesh:
	if not _mesh_cache.has("box"):
		var b := BoxMesh.new()
		b.size = Vector3.ONE
		_mesh_cache["box"] = b
	return _mesh_cache["box"]


func _sphere_mesh() -> SphereMesh:
	if not _mesh_cache.has("sphere"):
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		s.radial_segments = 10
		s.rings = 6
		_mesh_cache["sphere"] = s
	return _mesh_cache["sphere"]


func _cyl_mesh(top_r: float, sides: int = 9) -> CylinderMesh:
	var key := "cyl|%.3f|%d" % [top_r, sides]
	if not _mesh_cache.has(key):
		var c := CylinderMesh.new()
		c.top_radius = top_r
		c.bottom_radius = 0.5
		c.height = 1.0
		c.radial_segments = sides
		_mesh_cache[key] = c
	return _mesh_cache[key]


func _disc_mesh(sides: int = 18) -> CylinderMesh:
	return _cyl_mesh(0.5, sides)


func _quad_mesh(sub: int = 1) -> PlaneMesh:
	var key := "quad|%d" % sub
	if not _mesh_cache.has(key):
		var q := PlaneMesh.new()
		q.size = Vector2.ONE
		q.subdivide_width = sub
		q.subdivide_depth = sub
		_mesh_cache[key] = q
	return _mesh_cache[key]


func _xf(pos: Vector3, scale: Vector3, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot).scaled(scale), pos)


## Site root at a world position; children use local offsets and the
## whole site distance-culls from this origin.
func _site(register_no: int, site_name: String, pos: Vector3,
		range_m: float = 170.0) -> Node3D:
	var s := Node3D.new()
	s.name = "R2_%d_%s" % [register_no, site_name]
	s.position = pos
	s.set_meta("visibility_range", range_m)
	add_child(s)
	_sites[register_no] = s
	return s


func _ground_y(x: float, z: float) -> float:
	return Terrain.height(x, z)


func _site_ground(register_no: int, site_name: String, xz: Vector2,
		range_m: float = 170.0, dy: float = 0.0) -> Node3D:
	return _site(register_no, site_name,
		Vector3(xz.x, _ground_y(xz.x, xz.y) + dy, xz.y), range_m)


## MultiMesh from parallel transform/color arrays (instance colours).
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
	var range_m := 170.0
	var p: Node = parent
	while p:
		if p.has_meta("visibility_range"):
			range_m = float(p.get_meta("visibility_range"))
			break
		p = p.get_parent()
	mmi.visibility_range_end = range_m
	mmi.visibility_range_end_margin = 18.0
	# Instances are local to the site; give an honest local AABB so
	# frustum culling works without hiding the whole site.
	var aabb := AABB()
	for i in xforms.size():
		aabb = aabb.expand((xforms[i] as Transform3D).origin)
	mmi.custom_aabb = aabb.grow(14.0)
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
	var range_m := 170.0
	var p: Node = parent
	while p:
		if p.has_meta("visibility_range"):
			range_m = float(p.get_meta("visibility_range"))
			break
		p = p.get_parent()
	mi.visibility_range_end = range_m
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
	gp.visibility_aabb = AABB(-extents - Vector3(6, 6, 6),
		(extents + Vector3(6, 6, 6)) * 2.0)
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
	var range_m := 170.0
	var p: Node = parent
	while p:
		if p.has_meta("visibility_range"):
			range_m = float(p.get_meta("visibility_range"))
			break
		p = p.get_parent()
	gp.visibility_range_end = range_m
	parent.add_child(gp)
	return gp


## Scatter transforms in a disc around a site, y conformed to terrain.
func _scatter(site: Node3D, count: int, radius: float, seed_off: int,
		scale_min: float, scale_max: float, y_lift: float = 0.0,
		flat_y: bool = false, squash_y: float = 1.0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + seed_off
	var out: Array = []
	for i in count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius
		var lx := cos(a) * r
		var lz := sin(a) * r
		var wy := site.position.y if flat_y else \
			_ground_y(site.position.x + lx, site.position.z + lz)
		var s := rng.randf_range(scale_min, scale_max)
		out.append(_xf(Vector3(lx, wy - site.position.y + y_lift, lz),
			Vector3(s, s * squash_y, s),
			Vector3(0, rng.randf() * TAU, 0)))
	return out


func _vary(base: Color, count: int, seed_off: int,
		amt: float = 0.10) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5200 + seed_off
	var out: Array = []
	for i in count:
		var f := 1.0 + rng.randf_range(-amt, amt)
		out.append(Color(clampf(base.r * f, 0, 1), clampf(base.g * f, 0, 1),
			clampf(base.b * f, 0, 1), base.a))
	return out


func _register_ctx(kind: String, node: Node3D, mat: Material = null,
		base_alpha: float = 1.0) -> void:
	if not _ctx_nodes.has(kind):
		_ctx_nodes[kind] = []
		_ctx_nodes[kind].append(node)
	else:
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


# ---- terrain formations ----------------------------------------------

func _build_terrain() -> void:
	var rock := Color(0.52, 0.50, 0.47)
	var rock_dark := Color(0.38, 0.37, 0.36)
	# 55 hanging valley: raised shelf + lip stream above Pinehollow gorge
	var s := _site_ground(55, "hanging_valley", Vector2(-228, -348), 220.0)
	_one(s, _box_mesh(), Vector3(0, 1.6, 0), Vector3(26, 3.2, 18),
		_mat(Color(0.45, 0.52, 0.36)), Vector3(0, 0.4, 0), true)
	_one(s, _box_mesh(), Vector3(6, 3.35, 4), Vector3(16, 0.3, 3.2),
		_mat(Color(0.35, 0.62, 0.72, 0.85), 0.25), Vector3(0, 0.4, 0))
	_one(s, _box_mesh(), Vector3(13, 1.8, 8), Vector3(2.2, 3.4, 0.25),
		_shader_mat(FLOW_SHADER, Color(0.85, 0.95, 1.0, 0.8)),
		Vector3(0.15, 0.4, 0))
	_mm(s, _sphere_mesh(), _scatter(s, 14, 12.0, 55, 1.2, 3.0, 2.6),
		_vary(Color(0.4, 0.55, 0.32), 14, 55), _vc_mat())
	# 57 knife-edge col: crest wedges + wind gap at Northwind Col
	s = _site_ground(57, "knife_col", Vector2(-90, -520), 300.0)
	var xf: Array = []
	var cols: Array = []
	for i in 11:
		if i == 5:
			continue  # the wind gap itself
		var lx := (i - 5) * 4.2
		xf.append(_xf(Vector3(lx, 2.2 - absf(i - 5) * 0.22, sin(i * 1.7) * 1.5),
			Vector3(4.6, 5.5 - absf(i - 5) * 0.4, 1.1),
			Vector3(0, 0.25, 0.5 if i % 2 else -0.5)))
		cols.append(rock.lerp(Color(0.9, 0.93, 0.97), 0.45))
	_mm(s, _box_mesh(), xf, cols, _vc_mat(), true)
	# 58 fault scarp: stepped cliff line near Aurelion Col
	s = _site_ground(58, "fault_scarp", Vector2(-470, 405), 280.0)
	xf = []
	cols = []
	for i in 16:
		var t := float(i) / 15.0
		xf.append(_xf(Vector3((t - 0.5) * 70.0, 2.6 + sin(t * 9.0) * 0.7,
			sin(t * 5.0) * 6.0), Vector3(5.4, 6.5, 3.2),
			Vector3(0, 0.5 + sin(t * 7.0) * 0.15, 0.08)))
		cols.append(rock.lerp(Color(0.62, 0.45, 0.34), t * 0.6))
	_mm(s, _box_mesh(), xf, cols, _vc_mat(), true)
	# 59 columnar basalt: hex columns of varied height, Eastwilds
	s = _site_ground(59, "basalt_columns", Vector2(505, 96), 220.0)
	xf = []
	cols = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5901
	for gx in 7:
		for gz in 6:
			var h := rng.randf_range(1.5, 6.5) * (1.0 - absf(gx - 3) * 0.09)
			xf.append(_xf(Vector3((gx - 3) * 1.55 + (gz % 2) * 0.75,
				h * 0.5 - 0.4, (gz - 2.5) * 1.4), Vector3(1.7, h, 1.7),
				Vector3(0, rng.randf() * 0.4, 0)))
			cols.append(rock_dark.lerp(Color(0.3, 0.32, 0.38), rng.randf()))
	_mm(s, _cyl_mesh(0.5, 6), xf, cols, _vc_mat(), true)
	_collide(s.position, 7.0)
	# 60 slot canyon: two tall converging walls, dry east terraces
	s = _site_ground(60, "slot_canyon", Vector2(452, 196), 220.0)
	for side in [-1.0, 1.0]:
		xf = []
		cols = []
		for i in 9:
			var t := float(i) / 8.0
			xf.append(_xf(Vector3(side * lerpf(3.4, 1.7, t), 4.4,
				(t - 0.5) * 30.0), Vector3(3.0, 9.5, 4.2),
				Vector3(0, side * 0.06, side * -0.07)))
			cols.append(Color(0.66, 0.47, 0.33).lerp(
				Color(0.55, 0.36, 0.26), t))
		_mm(s, _box_mesh(), xf, cols, _vc_mat(), true)
	_one(s, _box_mesh(), Vector3(0, 0.12, 0), Vector3(3.4, 0.24, 30),
		_mat(Color(0.72, 0.58, 0.42)))
	# 61 natural rock bridge arching the river at the ford
	s = _site(61, "rock_bridge", Vector3(150, 0.4, -340), 240.0)
	xf = []
	cols = []
	for i in 13:
		var t := float(i) / 12.0
		var a := lerpf(PI, 0.0, t)
		xf.append(_xf(Vector3(cos(a) * 11.0, sin(a) * 5.2, 0),
			Vector3(3.4, 1.7, 3.6), Vector3(0, 0, a - PI * 0.5)))
		cols.append(rock.lerp(Color(0.6, 0.57, 0.5), t))
	_mm(s, _box_mesh(), xf, cols, _vc_mat(), true)
	for side in [-1.0, 1.0]:
		_one(s, _sphere_mesh(), Vector3(side * 11.5, -0.6, 0),
			Vector3(5, 4, 5), _mat(rock_dark), Vector3.ZERO, true)
		_collide(s.position + Vector3(side * 11.5, 0, 0), 2.6)
	# 62 lake pinnacles (sea stacks) rising from Mirror Lake
	s = _site(62, "lake_pinnacles", Vector3(120, -0.7, 345), 260.0)
	xf = []
	cols = []
	for spec in [[-26.0, -22.0, 7.5], [30.0, 18.0, 9.5], [8.0, -38.0, 5.5]]:
		xf.append(_xf(Vector3(spec[0], spec[2] * 0.32, spec[1]),
			Vector3(4.2, spec[2], 4.2), Vector3(0.06, spec[0], -0.05)))
		cols.append(rock)
		xf.append(_xf(Vector3(spec[0] + 2.6, spec[2] * 0.2, spec[1] + 1.8),
			Vector3(2.4, spec[2] * 0.62, 2.4), Vector3(-0.08, 1.0, 0.07)))
		cols.append(rock_dark)
		_collide(s.position + Vector3(spec[0], 0, spec[1]), 2.4)
	_mm(s, _cyl_mesh(0.16, 8), xf, cols, _vc_mat(), true)
	# 63 balanced rocking stone (slow rock animation)
	s = _site_ground(63, "balanced_stone", Vector2(252, 468), 220.0)
	_one(s, _cyl_mesh(0.3, 8), Vector3(0, 1.1, 0), Vector3(2.2, 2.4, 2.2),
		_mat(rock_dark), Vector3.ZERO, true)
	var boulder := _one(s, _sphere_mesh(), Vector3(0, 3.6, 0),
		Vector3(4.6, 3.4, 4.2), _mat(Color(0.58, 0.54, 0.48)),
		Vector3.ZERO, true)
	_anim_add("rock_tilt", boulder, 0.045, 0.0, 0.7)
	_collide(s.position, 2.4)
	# 64 tor: stacked granite blocks, west hills
	s = _site_ground(64, "tor", Vector2(-322, 62), 240.0)
	xf = []
	cols = []
	rng.seed = 6401
	for i in 17:
		var layer := i / 6
		xf.append(_xf(Vector3(rng.randf_range(-3.4, 3.4) * (1.0 - layer * 0.22),
			0.9 + layer * 1.75, rng.randf_range(-3.0, 3.0)),
			Vector3(rng.randf_range(2.4, 4.2), 1.9, rng.randf_range(2.2, 3.6)),
			Vector3(rng.randf_range(-0.12, 0.12), rng.randf() * TAU,
				rng.randf_range(-0.12, 0.12))))
		cols.append(Color(0.6, 0.58, 0.55).lerp(rock_dark, rng.randf() * 0.5))
	_mm(s, _sphere_mesh(), xf, cols, _vc_mat(), true)
	_collide(s.position, 4.6)
	# 65 karst limestone pavement: cracked slab grid, temple west
	s = _site_ground(65, "karst_pavement", Vector2(-392, -300), 200.0)
	xf = []
	cols = []
	rng.seed = 6501
	for gx in 8:
		for gz in 7:
			xf.append(_xf(Vector3((gx - 3.5) * 2.3, 0.22, (gz - 3) * 2.3),
				Vector3(2.05, 0.45, 2.05),
				Vector3(rng.randf_range(-0.05, 0.05), rng.randf() * 0.3,
					rng.randf_range(-0.05, 0.05))))
			cols.append(Color(0.78, 0.77, 0.72).lerp(
				Color(0.62, 0.64, 0.6), rng.randf()))
	_mm(s, _box_mesh(), xf, cols, _vc_mat())
	# 66 cliff overhang shelter at Emberfall Cave approach
	s = _site_ground(66, "overhang_shelter", Vector2(138, -104), 200.0)
	_one(s, _box_mesh(), Vector3(0, 2.6, -2.2), Vector3(9, 5.4, 2.4),
		_mat(rock), Vector3(0, 0.5, 0), true)
	_one(s, _box_mesh(), Vector3(0.8, 5.1, 0.4), Vector3(10, 1.1, 6.4),
		_mat(rock_dark), Vector3(0.14, 0.5, 0), true)
	_one(s, _disc_mesh(), Vector3(0.8, 0.1, 1.6), Vector3(6.5, 0.2, 6.5),
		_mat(Color(0.3, 0.26, 0.22)))
	_collide(s.position + Vector3(0, 0, -2.2), 3.4)
	# 70 crystal grotto at Eastwilds Cave mouth (emissive clusters)
	s = _site_ground(70, "crystal_grotto", Vector2(456, 26), 200.0)
	xf = []
	cols = []
	rng.seed = 7001
	for i in 26:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.6, 4.6)
		var h := rng.randf_range(0.7, 2.8)
		xf.append(_xf(Vector3(cos(a) * r, h * 0.42, sin(a) * r),
			Vector3(0.55, h, 0.55),
			Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU,
				rng.randf_range(-0.4, 0.4))))
		cols.append(Color(0.45, 0.85, 0.95).lerp(
			Color(0.65, 0.5, 0.95), rng.randf()))
	_mm(s, _cyl_mesh(0.02, 6), xf, cols, _vc_mat(0.25, 1.15))
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.5, 0.85, 0.95)
	glow.light_energy = 0.7
	glow.omni_range = 11.0
	glow.position = Vector3(0, 2.0, 0)
	s.add_child(glow)
	# 73 flowstone curtains at Aurelion Road Cave mouth
	s = _site_ground(73, "flowstone", Vector2(-140, 166), 200.0)
	xf = []
	cols = []
	rng.seed = 7301
	for i in 22:
		var lx := (i - 10.5) * 0.62
		var h := rng.randf_range(1.6, 3.6)
		xf.append(_xf(Vector3(lx, 4.6 - h * 0.5, sin(i * 0.8) * 0.5),
			Vector3(0.85, h, 0.4), Vector3(0.1, 0.6, 0)))
		cols.append(Color(0.82, 0.74, 0.6).lerp(
			Color(0.66, 0.55, 0.42), rng.randf()))
	_mm(s, _cyl_mesh(0.5, 7), xf, cols, _vc_mat(0.55))
	_one(s, _box_mesh(), Vector3(0, 5.0, -0.8), Vector3(15, 1.6, 3.4),
		_mat(rock), Vector3(0, 0.6, 0), true)
	# 75 mushroom pedestal rocks, dry terraces
	s = _site_ground(75, "mushroom_rocks", Vector2(438, 232), 220.0)
	xf = []
	cols = []
	for spec in [[0.0, 0.0, 1.0], [7.0, 3.0, 0.7], [-6.0, 5.0, 0.55]]:
		xf.append(_xf(Vector3(spec[0], 1.5 * spec[2], spec[1]),
			Vector3(1.5 * spec[2], 3.2 * spec[2], 1.5 * spec[2])))
		cols.append(Color(0.68, 0.52, 0.4))
		xf.append(_xf(Vector3(spec[0], 3.4 * spec[2], spec[1]),
			Vector3(4.6 * spec[2], 1.5 * spec[2], 4.2 * spec[2]),
			Vector3(0.08, spec[0], -0.06)))
		cols.append(Color(0.58, 0.42, 0.32))
		_collide(s.position + Vector3(spec[0], 0, spec[1]), 1.6 * spec[2])
	_mm(s, _sphere_mesh(), xf, cols, _vc_mat(), true)
	# 78 patterned stone circles, west meadow
	s = _site_ground(78, "stone_circles", Vector2(-182, 302), 200.0)
	xf = []
	cols = []
	for ring in [[0.0, 0.0, 6.5, 22], [13.0, 6.0, 4.0, 16], [-11.0, 8.0, 3.0, 13]]:
		for i in int(ring[3]):
			var a := TAU * float(i) / float(ring[3])
			var lx: float = ring[0] + cos(a) * ring[2]
			var lz: float = ring[1] + sin(a) * ring[2]
			var wy := _ground_y(s.position.x + lx, s.position.z + lz)
			xf.append(_xf(Vector3(lx, wy - s.position.y + 0.28, lz),
				Vector3(0.85, 0.6, 0.7), Vector3(0, a, 0)))
			cols.append(rock.lerp(Color(0.7, 0.68, 0.62), 0.4))
	_mm(s, _sphere_mesh(), xf, cols, _vc_mat())
	# 86 oxbow scar: crescent pond + silt bank south of the river
	s = _site(86, "oxbow", Vector3(262, -0.9, -368), 220.0)
	xf = []
	cols = []
	for i in 15:
		var a := lerpf(-0.4, PI + 0.4, float(i) / 14.0)
		xf.append(_xf(Vector3(cos(a) * 13.0, 0.06, sin(a) * 7.5),
			Vector3(5.6, 0.14, 4.6), Vector3(0, -a, 0)))
		cols.append(Color(0.3, 0.55, 0.6, 0.88))
	_mm(s, _disc_mesh(14), xf, cols, _vc_mat(0.2))
	_one(s, _disc_mesh(20), Vector3(0, -0.05, 0), Vector3(24, 0.16, 15),
		_mat(Color(0.55, 0.52, 0.4)))
	# 90 cinder cone with crater rim, south-east dry country
	s = _site_ground(90, "cinder_cone", Vector2(432, -428), 300.0)
	_one(s, _cyl_mesh(0.22, 14), Vector3(0, 5.2, 0), Vector3(34, 11, 34),
		_mat(Color(0.34, 0.28, 0.26)), Vector3.ZERO, true)
	_one(s, _disc_mesh(14), Vector3(0, 10.6, 0), Vector3(8.5, 0.5, 8.5),
		_mat(Color(0.2, 0.16, 0.15)))
	_one(s, _disc_mesh(12), Vector3(0, 10.75, 0), Vector3(4.6, 0.3, 4.6),
		_mat(Color(0.85, 0.38, 0.14), 0.6, 0.55))
	_mm(s, _sphere_mesh(), _scatter(s, 26, 17.0, 90, 0.7, 2.0, 0.3),
		_vary(Color(0.3, 0.25, 0.24), 26, 90), _vc_mat())
	_collide(s.position, 12.0)
	# 94 travertine terraces stepping down from the hot spring
	s = _site(94, "travertine", Vector3(66, 0.1, 360), 200.0)
	xf = []
	cols = []
	for i in 5:
		xf.append(_xf(Vector3(-i * 2.6, 0.55 - i * 0.34, i * 3.4),
			Vector3(7.5 - i * 0.7, 0.5, 5.6), Vector3(0, 0.5, 0)))
		cols.append(Color(0.93, 0.9, 0.82))
		xf.append(_xf(Vector3(-i * 2.6, 0.86 - i * 0.34, i * 3.4),
			Vector3(6.4 - i * 0.7, 0.16, 4.6), Vector3(0, 0.5, 0)))
		cols.append(Color(0.55, 0.85, 0.82, 0.9))
	_mm(s, _disc_mesh(16), xf, cols, _vc_mat(0.35))
	# 97 salt pan polygons: white cracked pan, east dry flats
	s = _site_ground(97, "salt_pan", Vector2(692, 92), 240.0)
	_one(s, _disc_mesh(24), Vector3(0, 0.08, 0), Vector3(46, 0.18, 36),
		_mat(Color(0.94, 0.93, 0.89), 0.7))
	xf = []
	cols = []
	rng.seed = 9701
	for i in 42:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 18.0
		xf.append(_xf(Vector3(cos(a) * r * 1.2, 0.2, sin(a) * r),
			Vector3(rng.randf_range(2.2, 4.4), 0.1, 0.22),
			Vector3(0, rng.randf() * TAU, 0)))
		cols.append(Color(0.72, 0.68, 0.6))
	_mm(s, _box_mesh(), xf, cols, _vc_mat())
	# 100 mesa + butte plateaus, east
	s = _site_ground(100, "mesa", Vector2(566, 178), 320.0)
	_one(s, _cyl_mesh(0.78, 12), Vector3(0, 6.5, 0), Vector3(52, 14, 40),
		_mat(Color(0.66, 0.47, 0.34)), Vector3(0, 0.4, 0), true)
	_one(s, _cyl_mesh(0.82, 12), Vector3(0, 13.4, 0), Vector3(42, 1.4, 32),
		_mat(Color(0.55, 0.52, 0.36)), Vector3(0, 0.4, 0), true)
	_one(s, _cyl_mesh(0.7, 10), Vector3(44, 4.2, 22), Vector3(22, 9, 19),
		_mat(Color(0.62, 0.44, 0.32)), Vector3(0, 1.1, 0), true)
	_collide(s.position, 20.0)
	_collide(s.position + Vector3(44, 0, 22), 9.0)


# ---- ground materials --------------------------------------------------

func _patch_field(register_no: int, site_name: String, xz: Vector2,
		count: int, radius: float, base: Color, patch: float,
		rough: float = 0.92, range_m: float = 170.0) -> Node3D:
	var s := _site_ground(register_no, site_name, xz, range_m)
	var xf := _scatter(s, count, radius, register_no, patch * 0.6,
		patch * 1.5, 0.09, false, 0.06)
	var pm := _mat(Color(1, 1, 1, 0.82), rough, 0.0, true).duplicate() \
		as StandardMaterial3D
	pm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	_mm(s, _disc_mesh(12), xf, _vary(base, count, register_no, 0.13), pm)
	return s


func _build_ground() -> void:
	# 157 clay slicks (gloss rises with wetness via ctx material)
	var clay := _patch_field(157, "clay_slicks", Vector2(318, -238), 22,
		26.0, Color(0.42, 0.32, 0.24), 4.2, 0.35)
	var _clay_site := clay  # patches stay visible dry; gloss is baked
	# 158 laterite red earth, east dry country
	_patch_field(158, "laterite", Vector2(520, -60), 26, 34.0,
		Color(0.62, 0.3, 0.2), 6.0)
	# 160 chalk dust along the town path
	var s := _site(160, "chalk_dust", Vector3(0, 0.14, -20), 150.0)  # disc top 0.18, clear of path 0.095 (B2)
	var xf: Array = []
	var cols: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 16001
	for i in 30:
		xf.append(_xf(Vector3(rng.randf_range(-2.2, 2.2), 0,
			rng.randf_range(-52, 48)), Vector3(rng.randf_range(1.1, 2.2),
			0.08, rng.randf_range(2.2, 4.6)), Vector3(0, rng.randf(), 0)))
		cols.append(Color(0.9, 0.89, 0.84, 0.8))
	_mm(s, _disc_mesh(12), xf, cols, _vc_mat(0.95))
	# 162 shell sand + 163 black volcanic sand on opposite lake shores
	_patch_field(162, "shell_sand", Vector2(172, 372), 20, 20.0,
		Color(0.94, 0.88, 0.78), 3.4, 0.8, 200.0)
	_patch_field(163, "black_sand", Vector2(70, 318), 20, 18.0,
		Color(0.24, 0.23, 0.24), 3.2, 0.65, 200.0)
	# 165 shingle storm ridges: pebble banks, lake east shore
	s = _site(165, "shingle_ridges", Vector3(178, -0.3, 330), 200.0)
	xf = []
	cols = []
	rng.seed = 16501
	for ridge in 3:
		for i in 34:
			var t := float(i) / 33.0
			xf.append(_xf(Vector3(ridge * 2.4 + rng.randf_range(-0.5, 0.5),
				0.32 + ridge * 0.22, (t - 0.5) * 44.0),
				Vector3.ONE * rng.randf_range(0.35, 0.8),
				Vector3(0, rng.randf() * TAU, 0)))
			cols.append(Color(0.62, 0.6, 0.56).lerp(
				Color(0.42, 0.4, 0.4), rng.randf()))
	_mm(s, _sphere_mesh(), xf, cols, _vc_mat())
	# 166 cobble-armoured river bed at the ford
	s = _site(166, "cobble_bed", Vector3(150, -0.35, -340), 180.0)
	xf = []
	cols = []
	rng.seed = 16601
	for i in 90:
		xf.append(_xf(Vector3(rng.randf_range(-9, 9), rng.randf_range(-0.1, 0.12),
			rng.randf_range(-4.6, 4.6)),
			Vector3.ONE * rng.randf_range(0.4, 1.0),
			Vector3(0, rng.randf() * TAU, 0)))
		cols.append(Color(0.55, 0.53, 0.5).lerp(
			Color(0.38, 0.4, 0.42), rng.randf()))
	_mm(s, _sphere_mesh(), xf, cols, _vc_mat(0.45))
	# 167 silt flood deposits on the inside bend
	_patch_field(167, "silt_deposits", Vector2(238, -322), 18, 22.0,
		Color(0.76, 0.7, 0.58), 5.4, 0.85, 200.0)
	# 174 iron-oxide + 175 copper staining streaks on cave cliffs
	s = _site_ground(174, "iron_stain", Vector2(146, -112), 180.0)
	xf = []
	cols = []
	for i in 12:
		xf.append(_xf(Vector3((i - 5.5) * 0.9, 2.2, -1.4 - absf(i - 5.5) * 0.12),
			Vector3(0.55, 4.4 - absf(i - 5.5) * 0.3, 0.16),
			Vector3(0.06, 0.5, 0)))
		cols.append(Color(0.66, 0.3, 0.16, 0.85))
	_mm(s, _box_mesh(), xf, cols, _vc_mat(0.8))
	s = _site_ground(175, "copper_stain", Vector2(462, 20), 180.0)
	xf = []
	cols = []
	for i in 12:
		xf.append(_xf(Vector3((i - 5.5) * 0.85, 2.0, -1.2),
			Vector3(0.5, 3.8 - absf(i - 5.5) * 0.28, 0.16),
			Vector3(0.05, -0.7, 0)))
		cols.append(Color(0.3, 0.66, 0.55, 0.85))
	_mm(s, _box_mesh(), xf, cols, _vc_mat(0.7))
	# 176 sulfur crusts around the hot spring
	s = _site(176, "sulfur_crusts", Vector3(72, 0.15, 352), 170.0)
	xf = _scatter(s, 24, 8.5, 176, 0.8, 2.2, 0.06, true, 0.12)
	_mm(s, _disc_mesh(10), xf, _vary(Color(0.92, 0.78, 0.22), 24, 176),
		_vc_mat(0.85))
	# 177 moss cushions on forest boulders
	s = _site_ground(177, "moss_cushions", Vector2(292, 292), 170.0)
	var rocks := _scatter(s, 16, 20.0, 177, 1.0, 2.4, 0.3, false, 0.75)
	_mm(s, _sphere_mesh(), rocks, _vary(Color(0.5, 0.5, 0.48), 16, 177),
		_vc_mat())
	xf = []
	for t in rocks:
		var tr := t as Transform3D
		xf.append(_xf(tr.origin + Vector3(0, tr.basis.y.length() * 0.42, 0),
			Vector3(tr.basis.x.length() * 0.95, 0.35,
				tr.basis.z.length() * 0.95)))
	_mm(s, _sphere_mesh(), xf, _vary(Color(0.3, 0.52, 0.26), xf.size(), 178),
		_vc_mat(1.0))
	# 179 lichen crust discs on the gate pillars
	s = _site(179, "lichen_walls", Vector3(0, 2.6, -66), 150.0)
	xf = []
	cols = []
	rng.seed = 17901
	for px in [-3.4, 3.4]:
		for i in 26:
			xf.append(_xf(Vector3(px + rng.randf_range(-0.45, 0.45),
				rng.randf_range(-2.2, 2.6), 0.63),
				Vector3(rng.randf_range(0.25, 0.6), 0.05,
					rng.randf_range(0.25, 0.6)),
				Vector3(PI * 0.5, 0, 0)))
			cols.append([Color(0.62, 0.78, 0.6), Color(0.85, 0.55, 0.3),
				Color(0.75, 0.75, 0.7)][i % 3])
	_mm(s, _disc_mesh(9), xf, cols, _vc_mat(1.0))
	# 180 root-plate soil mounds, forest edge
	s = _site_ground(180, "root_plates", Vector2(268, 322), 170.0)
	xf = []
	cols = []
	var roots: Array = []
	var root_cols: Array = []
	rng.seed = 18001
	for i in 9:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 18.0
		var lx := cos(a) * r
		var lz := sin(a) * r
		var wy := _ground_y(s.position.x + lx, s.position.z + lz) \
			- s.position.y
		xf.append(_xf(Vector3(lx, wy + 0.35, lz), Vector3(2.6, 0.8, 2.6),
			Vector3(rng.randf_range(-0.3, 0.3), a, 0)))
		cols.append(Color(0.4, 0.3, 0.22))
		for k in 5:
			var ra := a + k * TAU / 5.0
			roots.append(_xf(Vector3(lx + cos(ra) * 1.1, wy + 0.55,
				lz + sin(ra) * 1.1), Vector3(0.22, 1.7, 0.22),
				Vector3(sin(ra) * 0.9, 0, cos(ra) * 0.9)))
			root_cols.append(Color(0.36, 0.26, 0.18))
	_mm(s, _disc_mesh(12), xf, cols, _vc_mat())
	_mm(s, _cyl_mesh(0.32, 6), roots, root_cols, _vc_mat())


# ---- water -------------------------------------------------------------

func _arc_mesh(radius: float, width: float, bands: Array,
		alpha: float) -> ArrayMesh:
	# Rainbow-style ribbon arc in XY plane, vertex-coloured bands.
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var norms := PackedVector3Array()
	var segs := 28
	for b in bands.size():
		var r0 := radius + b * width
		var c: Color = bands[b]
		c.a = alpha
		for i in segs:
			var a0 := PI * float(i) / segs
			var a1 := PI * float(i + 1) / segs
			var p := [Vector3(cos(a0) * r0, sin(a0) * r0, 0),
				Vector3(cos(a0) * (r0 + width), sin(a0) * (r0 + width), 0),
				Vector3(cos(a1) * (r0 + width), sin(a1) * (r0 + width), 0),
				Vector3(cos(a1) * r0, sin(a1) * r0, 0)]
			for idx in [0, 1, 2, 0, 2, 3]:
				verts.append(p[idx])
				cols.append(c)
				norms.append(Vector3(0, 0, 1))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_NORMAL] = norms
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


func _rainbow_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _build_water() -> void:
	var rng := RandomNumberGenerator.new()
	# 211 dripping eaves: animated drop columns under town roof edges
	# + leaf drip under the hero tree. One MM, transforms updated in
	# _process only when the focus is near town.
	var s := _site(211, "dripping_eaves", Vector3(0, 0, 16), 130.0)
	var drops: Array = []
	var dcols: Array = []
	var anchors: Array = []
	for hx in [-19.0, 19.0, -21.0, 21.0, -16.0, 16.0]:
		for k in 7:
			anchors.append(Vector3(hx + rng.randf_range(-3.6, 3.6),
				4.1, (24.0 if absf(hx) > 18.0 else 8.0)
				+ rng.randf_range(-3.0, 3.0) - 16.0))
	for k in 14:
		anchors.append(Vector3(-38.0 + rng.randf_range(-4, 4), 5.2,
			18.0 + rng.randf_range(-4, 4)))
	for a in anchors:
		drops.append(_xf(a, Vector3(0.09, 0.34, 0.09)))
		dcols.append(Color(0.75, 0.9, 1.0, 0.85))
	var drop_mm := _mm(s, _sphere_mesh(), drops, dcols, _vc_mat(0.15))
	_anim.append({"kind": "drips", "node": drop_mm, "anchors": anchors,
		"base": Vector3.ZERO, "base_scale": Vector3.ONE, "amp": 1.0,
		"radius": 0.0, "phase": 0.0})
	_register_ctx("rain_only", s)
	# 212 gutter streams: animated flow strips flanking the town path
	s = _site(212, "gutter_streams", Vector3(0, 0.1, -14), 140.0)
	for side in [-1.0, 1.0]:
		var strip := _one(s, _quad_mesh(1), Vector3(side * 3.1, 0, 0),
			Vector3(0.85, 1, 96),
			_shader_mat(FLOW_SHADER, Color(0.55, 0.75, 0.9, 0.8),
				{"speed": 2.6, "density": 26.0}))
		strip.rotation.y = 0.0
	_register_ctx("rain_only", s)
	# 213 flood rise: translucent sheet over lake shore, rises in rain
	s = _site(213, "flood_rise", Vector3(120, -0.55, 345), 240.0)
	var flood := _one(s, _disc_mesh(28), Vector3.ZERO,
		Vector3(106, 0.12, 106),
		_mat(Color(0.4, 0.62, 0.72, 0.3), 0.15))
	_register_ctx("flood", flood, flood.material_override, 0.3)
	# 215 rapids whitewater chute below Millbrook bridge
	s = _site(215, "rapids", Vector3(372, -1.45, -308), 200.0)
	for k in 3:
		_one(s, _quad_mesh(1), Vector3((k - 1) * 2.6, 0.12 + k * 0.03,
			(k - 1) * 1.2), Vector3(2.4, 1, 26),
			_shader_mat(FLOW_SHADER, Color(0.95, 0.99, 1.0, 0.9),
				{"speed": 3.4, "density": 9.0}),
			Vector3(0, PI * 0.5 + 0.12, 0))
	_mm(s, _sphere_mesh(), _scatter(s, 16, 11.0, 215, 0.7, 1.6, 0.1,
		true, 0.6), _vary(Color(0.5, 0.5, 0.48), 16, 215), _vc_mat(0.4))
	# 216 standing waves below ford boulders (pulsing crests)
	s = _site(216, "standing_waves", Vector3(158, -0.2, -338), 180.0)
	for k in 5:
		var crest := _one(s, _sphere_mesh(),
			Vector3(k * 2.4 - 4.0, 0.1, (k % 2) * 2.6 - 1.3),
			Vector3(2.2, 0.5, 0.9),
			_mat(Color(0.9, 0.97, 1.0, 0.75), 0.2))
		_anim_add("pulse", crest, 0.22, 0.0, k * 1.1)
	# 217 eddies behind Millbrook bridge piers (rotating swirl discs)
	s = _site(217, "eddies", Vector3(335, -1.0, -313), 180.0)
	for px in [-3.4, 3.4]:
		var eddy := Node3D.new()
		eddy.position = Vector3(px, 0, 5.5)
		s.add_child(eddy)
		var xf: Array = []
		var cols: Array = []
		for i in 12:
			var a := TAU * float(i) / 12.0
			xf.append(_xf(Vector3(cos(a) * 1.7, 0, sin(a) * 1.7),
				Vector3(0.9, 0.1, 0.4), Vector3(0, -a + 0.7, 0)))
			cols.append(Color(0.92, 0.97, 1.0, 0.8))
		_mm(eddy, _disc_mesh(10), xf, cols, _vc_mat(0.2))
		_anim_add("spin", eddy, 0.55, 0.0, px)
	# 218 whirlpool below the big waterfall (spiral, faster spin)
	s = _site(218, "whirlpool", Vector3(424, -1.35, -306), 200.0)
	var whirl := Node3D.new()
	s.add_child(whirl)
	var xf2: Array = []
	var cols2: Array = []
	for i in 26:
		var t := float(i) / 25.0
		var a := t * TAU * 2.2
		var r := lerpf(0.5, 3.6, t)
		xf2.append(_xf(Vector3(cos(a) * r, 0, sin(a) * r),
			Vector3(1.1, 0.12, 0.5), Vector3(0, -a + 0.9, 0)))
		cols2.append(Color(0.85, 0.95, 1.0, 0.85))
	_mm(whirl, _disc_mesh(10), xf2, cols2, _vc_mat(0.2))
	_one(s, _disc_mesh(18), Vector3(0, -0.08, 0), Vector3(7.6, 0.14, 7.6),
		_mat(Color(0.25, 0.5, 0.62, 0.85), 0.15))
	_anim_add("spin", whirl, -1.15)
	# 219 underwater caustics on the lake bed
	s = _site(219, "caustics", Vector3(120, -2.85, 345), 220.0)
	_one(s, _disc_mesh(28), Vector3.ZERO, Vector3(96, 0.1, 96),
		_shader_mat(CAUSTIC_SHADER, Color(0.65, 0.95, 1.0, 0.55)))
	# 220 underwater god rays: slanted light shafts in the lake
	s = _site(220, "god_rays", Vector3(112, -1.6, 338), 200.0)
	var ray_mat := _mat(Color(0.85, 0.95, 0.9, 0.16), 1.0)
	ray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for k in 6:
		_one(s, _box_mesh(), Vector3(k * 5.5 - 14, 0, (k % 3) * 7.0 - 7),
			Vector3(2.6, 4.6, 0.3), ray_mat, Vector3(0, 0.4, 0.42))
	_register_ctx("day_only", s)
	# 228 mangrove root tangles, lake south shore
	s = _site(228, "mangrove_roots", Vector3(132, -0.7, 396), 200.0)
	xf2 = []
	cols2 = []
	var canopies: Array = []
	var can_cols: Array = []
	rng.seed = 22801
	for tree in 7:
		var cx := (tree - 3) * 6.5 + rng.randf_range(-1.5, 1.5)
		var cz := rng.randf_range(-3.0, 3.0)
		for k in 7:
			var a := TAU * float(k) / 7.0
			xf2.append(_xf(Vector3(cx + cos(a) * 1.15, 0.75,
				cz + sin(a) * 1.15), Vector3(0.2, 1.9, 0.2),
				Vector3(sin(a) * 0.62, 0, cos(a) * -0.62)))
			cols2.append(Color(0.38, 0.3, 0.24))
		xf2.append(_xf(Vector3(cx, 2.4, cz), Vector3(0.55, 2.6, 0.55)))
		cols2.append(Color(0.42, 0.34, 0.26))
		canopies.append(_xf(Vector3(cx, 4.4, cz), Vector3(4.6, 2.2, 4.6)))
		can_cols.append(Color(0.24, 0.48, 0.3))
	_mm(s, _cyl_mesh(0.4, 6), xf2, cols2, _vc_mat())
	_mm(s, _sphere_mesh(), canopies, can_cols, _vc_mat())
	# 230 rock pools: blue discs ringed with stone, lake shore
	s = _site(230, "rock_pools", Vector3(66, -0.2, 382), 180.0)
	xf2 = []
	cols2 = []
	var pool_xf: Array = []
	var pool_cols: Array = []
	for spec in [[0.0, 0.0, 2.6], [7.0, 4.0, 1.9], [-6.0, 6.0, 1.5]]:
		pool_xf.append(_xf(Vector3(spec[0], 0.16, spec[1]),
			Vector3(spec[2] * 2.0, 0.16, spec[2] * 2.0)))
		pool_cols.append(Color(0.35, 0.68, 0.78, 0.92))
		for i in 11:
			var a := TAU * float(i) / 11.0
			xf2.append(_xf(Vector3(spec[0] + cos(a) * spec[2] * 1.12, 0.3,
				spec[1] + sin(a) * spec[2] * 1.12),
				Vector3.ONE * 0.85, Vector3(0, a, 0)))
			cols2.append(Color(0.52, 0.52, 0.5))
	_mm(s, _disc_mesh(16), pool_xf, pool_cols, _vc_mat(0.15))
	_mm(s, _sphere_mesh(), xf2, cols2, _vc_mat(0.5))
	# 231 surf foam lines: expanding foam arcs on the lake shore
	s = _site(231, "surf_foam", Vector3(120, -0.58, 345), 240.0)
	for k in 3:
		var ring := Node3D.new()
		s.add_child(ring)
		xf2 = []
		cols2 = []
		for i in 30:
			var a := TAU * float(i) / 30.0
			if sin(a) < -0.55:
				continue
			xf2.append(_xf(Vector3(cos(a) * 52.0, 0, sin(a) * 52.0),
				Vector3(4.6, 0.1, 1.1), Vector3(0, -a, 0)))
			cols2.append(Color(0.96, 0.99, 1.0, 0.8))
		_mm(ring, _disc_mesh(10), xf2, cols2, _vc_mat(0.25))
		_anim_add("surf", ring, 0.035, 0.0, k * 2.1)
	# 233 catspaw wind ripples drifting across the lake
	s = _site(233, "catspaws", Vector3(120, -0.52, 345), 240.0)
	var cat := _one(s, _disc_mesh(28), Vector3.ZERO, Vector3(104, 0.08, 104),
		_shader_mat(CAUSTIC_SHADER, Color(0.2, 0.42, 0.55, 0.34)))
	_anim_add("drift_disc", cat, 1.0)
	# 234 mirror-calm dawn lake sheet (ctx: dawn + low rain)
	s = _site(234, "mirror_lake", Vector3(120, -0.48, 345), 260.0)
	var mirror := _one(s, _disc_mesh(28), Vector3.ZERO,
		Vector3(106, 0.08, 106),
		_mat(Color(0.98, 0.82, 0.66, 0.42), 0.05))
	_register_ctx("dawn_mirror", mirror, mirror.material_override, 0.42)
	# 235 winter ice sheet + 236 cracks/bubbles (ctx: winter)
	s = _site(235, "ice_sheet", Vector3(120, -0.42, 345), 260.0)
	var ice := _one(s, _disc_mesh(28), Vector3.ZERO, Vector3(108, 0.16, 108),
		_mat(Color(0.86, 0.93, 0.98, 0.92), 0.35))
	_register_ctx("winter", ice, ice.material_override, 0.92)
	s = _site(236, "ice_cracks", Vector3(120, -0.3, 345), 240.0)
	xf2 = []
	cols2 = []
	rng.seed = 23601
	for i in 46:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 46.0
		xf2.append(_xf(Vector3(cos(a) * r, 0, sin(a) * r),
			Vector3(rng.randf_range(2.5, 7.0), 0.06, 0.16),
			Vector3(0, rng.randf() * TAU, 0)))
		cols2.append(Color(1, 1, 1, 0.9))
	for i in 60:
		var a2 := rng.randf() * TAU
		var r2 := sqrt(rng.randf()) * 48.0
		xf2.append(_xf(Vector3(cos(a2) * r2, 0.02, sin(a2) * r2),
			Vector3.ONE * rng.randf_range(0.18, 0.45)))
		cols2.append(Color(0.95, 0.99, 1.0, 0.85))
	_mm(s, _box_mesh(), xf2, cols2, _vc_mat(0.3))
	_register_ctx("winter", s)
	# 238 glacial-milk turquoise plume at the lake inlet
	s = _site(238, "glacial_milk", Vector3(104, -0.55, 398), 200.0)
	_one(s, _disc_mesh(20), Vector3.ZERO, Vector3(30, 0.1, 22),
		_mat(Color(0.45, 0.85, 0.82, 0.62), 0.2), Vector3(0, 0.5, 0))
	_one(s, _disc_mesh(16), Vector3(2, 0.06, -4), Vector3(17, 0.1, 13),
		_mat(Color(0.6, 0.92, 0.88, 0.55), 0.2), Vector3(0, 0.9, 0))
	# 244 rainbow in the waterfall spray
	s = _site(244, "falls_rainbow", Vector3(424, -1.2, -300), 220.0)
	var bands := [Color(0.95, 0.3, 0.25), Color(0.95, 0.6, 0.25),
		Color(0.95, 0.88, 0.35), Color(0.4, 0.8, 0.4),
		Color(0.35, 0.55, 0.95), Color(0.6, 0.4, 0.85)]
	_one(s, _arc_mesh(4.6, 0.42, bands, 0.55), Vector3(0, 0.4, 2.5),
		Vector3.ONE, _rainbow_mat(), Vector3(0, 0.25, 0))
	_register_ctx("day_only", s)
	# 247 submerged log jam, east river
	s = _site(247, "log_jam", Vector3(488, -1.7, -298), 200.0)
	xf2 = []
	cols2 = []
	rng.seed = 24701
	for i in 13:
		xf2.append(_xf(Vector3(rng.randf_range(-4.5, 4.5),
			rng.randf_range(-0.15, 0.45), rng.randf_range(-2.6, 2.6)),
			Vector3(0.55, rng.randf_range(4.5, 7.5), 0.55),
			Vector3(PI * 0.5 + rng.randf_range(-0.25, 0.25),
				rng.randf_range(-0.5, 0.5), 0)))
		cols2.append(Color(0.4, 0.3, 0.2).lerp(Color(0.3, 0.42, 0.26),
			rng.randf() * 0.6))
	_mm(s, _cyl_mesh(0.42, 7), xf2, cols2, _vc_mat(0.6))
	# 249 mill leat channel at Millbrook (straight cut + banks + flow)
	s = _site_ground(249, "mill_leat", Vector2(322, -262), 180.0)
	_one(s, _box_mesh(), Vector3(0, 0.16, 0), Vector3(2.2, 0.3, 34),
		_shader_mat(FLOW_SHADER, Color(0.45, 0.7, 0.85, 0.9),
			{"speed": 1.8, "density": 16.0}), Vector3(0, 0.35, 0))
	for side in [-1.0, 1.0]:
		_one(s, _box_mesh(), Vector3(side * 1.7, 0.4, 0),
			Vector3(0.9, 0.8, 34), _mat(Color(0.45, 0.5, 0.34)),
			Vector3(0, 0.35, 0))
	# 251 terraced rice paddies, Wheatmere south
	s = _site_ground(251, "rice_paddies", Vector2(214, 222), 220.0)
	xf2 = []
	cols2 = []
	for row in 4:
		for col in 3:
			var px := (col - 1) * 11.5
			var pz := (row - 1.5) * 8.5
			xf2.append(_xf(Vector3(px, 0.5 - row * 0.42, pz),
				Vector3(10.6, 0.7, 7.8), Vector3(0, 0.18, 0)))
			cols2.append(Color(0.5, 0.48, 0.36))
			xf2.append(_xf(Vector3(px, 0.92 - row * 0.42, pz),
				Vector3(9.8, 0.14, 7.0), Vector3(0, 0.18, 0)))
			cols2.append(Color(0.55, 0.78, 0.62, 0.92))
	_mm(s, _box_mesh(), xf2, cols2, _vc_mat(0.18))
	# 252 salt evaporation pans, lake south-east flats
	s = _site_ground(252, "salt_pans", Vector2(198, 428), 220.0)
	xf2 = []
	cols2 = []
	var pan_cols := [Color(0.96, 0.94, 0.9), Color(0.95, 0.78, 0.72),
		Color(0.9, 0.62, 0.6), Color(0.75, 0.85, 0.88)]
	for row in 3:
		for col in 4:
			var px := (col - 1.5) * 9.5
			var pz := (row - 1) * 8.0
			xf2.append(_xf(Vector3(px, 0.3, pz), Vector3(8.8, 0.6, 7.4),
				Vector3(0, -0.12, 0)))
			cols2.append(Color(0.62, 0.56, 0.46))
			xf2.append(_xf(Vector3(px, 0.66, pz), Vector3(8.0, 0.14, 6.6),
				Vector3(0, -0.12, 0)))
			cols2.append(pan_cols[(row * 4 + col) % 4])
	_mm(s, _box_mesh(), xf2, cols2, _vc_mat(0.3))
	# 264 artesian fountain jets beside the hot spring
	s = _site(264, "artesian_jets", Vector3(80, 0.2, 344), 180.0)
	for k in 3:
		var jet := _one(s, _cyl_mesh(0.12, 8),
			Vector3(k * 3.4 - 3.4, 1.5, (k % 2) * 2.6),
			Vector3(0.7, 3.2, 0.7),
			_mat(Color(0.8, 0.94, 1.0, 0.65), 0.15))
		_anim_add("jet", jet, 0.3, 0.0, k * 1.9)
		_one(s, _disc_mesh(12), Vector3(k * 3.4 - 3.4, 0.08, (k % 2) * 2.6),
			Vector3(2.6, 0.16, 2.6), _mat(Color(0.55, 0.82, 0.86, 0.9), 0.2))
	_particles(s, Vector3(0, 3.0, 1.3), 42, Color(0.85, 0.95, 1.0, 0.75),
		0.22, Vector3(0, 2.2, 0), Vector3(0, -5.5, 0), 34.0, 1.1,
		Vector3(4.5, 0.4, 2.0))
	# 265 geyser: cone mound + periodic eruption column + steam
	s = _site(265, "geyser", Vector3(58, 0.0, 368), 220.0)
	_one(s, _cyl_mesh(0.3, 12), Vector3(0, 0.9, 0), Vector3(7.5, 2.0, 7.5),
		_mat(Color(0.88, 0.85, 0.78)), Vector3.ZERO, true)
	_one(s, _disc_mesh(14), Vector3(0, 1.95, 0), Vector3(3.2, 0.2, 3.2),
		_mat(Color(0.55, 0.85, 0.88, 0.92), 0.2))
	var column := _one(s, _cyl_mesh(0.55, 10), Vector3(0, 6.0, 0),
		Vector3(1.9, 9.0, 1.9), _mat(Color(0.9, 0.97, 1.0, 0.5), 0.2))
	_anim_add("geyser", column, 1.0)
	_particles(s, Vector3(0, 8.5, 0), 36, Color(0.95, 0.97, 1.0, 0.4),
		1.1, Vector3(0.7, 1.6, 0.5), Vector3(0, 0.35, 0), 30.0, 2.6,
		Vector3(1.6, 0.8, 1.6))
	_collide(s.position, 3.6)


# ---- elements / sky ------------------------------------------------------

func _build_elements() -> void:
	var rng := RandomNumberGenerator.new()
	# 279 dawn mist sheets over the river ford (ctx: dawn)
	var s := _site(279, "dawn_mist", Vector3(150, 1.2, -340), 220.0)
	var mist_mat := _shader_mat(SOFT_DISC_SHADER,
		Color(0.96, 0.9, 0.86, 0.34))
	for k in 5:
		var sheet := _one(s, _quad_mesh(1),
			Vector3(k * 9.0 - 18, k * 0.35, sin(k * 2.0) * 5.0),
			Vector3(24 - k * 2.0, 1, 13), mist_mat, Vector3(0, k * 0.6, 0))
		_anim_add("mist_drift", sheet, 1.6, 0.0, k * 1.3)
	_register_ctx("dawn_mist", s, mist_mat, 0.34)
	# 282 cloud shadows sweeping the town fields
	s = _site(282, "cloud_shadows", Vector3(0, 0.22, 30), 320.0)
	var shadow_mat := _shader_mat(SOFT_DISC_SHADER,
		Color(0.16, 0.2, 0.26, 0.17))
	for k in 3:
		var disc := _one(s, _quad_mesh(1),
			Vector3(k * 55.0 - 55, 0, k * 26.0 - 20),
			Vector3(46 - k * 7.0, 1, 34 - k * 5.0), shadow_mat)
		_anim_add("cloud_shadow", disc, 2.6, 95.0, k * 37.0)
	_register_ctx("day_only", s)
	# 286 lenticular cap over the Boss Gate hill summit
	var peak_y := _ground_y(-70, -215)
	s = _site(286, "lenticular", Vector3(-70, peak_y + 26.0, -215), 420.0)
	var cloud_mat := _mat(Color(0.97, 0.96, 0.98, 0.82), 1.0)
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for k in 3:
		_one(s, _sphere_mesh(), Vector3(k * 1.6, k * 1.7, 0),
			Vector3(34 - k * 8.0, 3.2, 17 - k * 3.5), cloud_mat)
	_anim_add("bob", s, 0.5, 0.0, 0.4)
	# 287 banner cloud streaming off the same summit (wind plume)
	s = _site(287, "banner_cloud", Vector3(-70, peak_y + 9.0, -215), 420.0)
	var xf: Array = []
	var cols: Array = []
	for i in 12:
		var t := float(i) / 11.0
		xf.append(_xf(Vector3(t * 42.0, sin(t * 5.0) * 1.2 - t * 2.0,
			t * 30.0), Vector3(lerpf(7.0, 17.0, t), lerpf(2.6, 4.4, t),
			lerpf(5.0, 11.0, t))))
		cols.append(Color(0.97, 0.96, 0.98, lerpf(0.85, 0.3, t)))
	_mm(s, _sphere_mesh(), xf, cols, _mat(Color.WHITE, 1.0, 0.0, true))
	_anim_add("banner_pulse", s, 0.05)
	# 290 double rainbow over Mirror Lake (ctx: after rain, daytime)
	s = _site(290, "double_rainbow", Vector3(120, -0.5, 398), 460.0)
	var bands := [Color(0.95, 0.3, 0.25), Color(0.95, 0.6, 0.25),
		Color(0.95, 0.88, 0.35), Color(0.4, 0.8, 0.4),
		Color(0.35, 0.55, 0.95), Color(0.6, 0.4, 0.85)]
	_one(s, _arc_mesh(52.0, 1.9, bands, 0.5), Vector3.ZERO, Vector3.ONE,
		_rainbow_mat(), Vector3(0, 0.35, 0))
	var bands_rev := bands.duplicate()
	bands_rev.reverse()
	_one(s, _arc_mesh(68.0, 1.4, bands_rev, 0.3), Vector3.ZERO, Vector3.ONE,
		_rainbow_mat(), Vector3(0, 0.35, 0))
	_register_ctx("rainbow", s)
	# 293 dust devil wandering the east dry flat
	s = _site_ground(293, "dust_devil", Vector2(528, 36), 240.0)
	var devil := Node3D.new()
	s.add_child(devil)
	_one(devil, _cyl_mesh(1.5, 12), Vector3(0, 4.2, 0), Vector3(2.6, 8.6, 2.6),
		_mat(Color(0.78, 0.66, 0.5, 0.34), 1.0))
	_particles(devil, Vector3(0, 1.2, 0), 30,
		Color(0.8, 0.68, 0.52, 0.55), 0.5, Vector3(0, 3.2, 0),
		Vector3(0, 1.2, 0), 40.0, 1.6, Vector3(1.4, 0.5, 1.4))
	_anim_add("orbit_spin", devil, 7.5, 13.0)
	_register_ctx("day_only", s)
	# 296 spindrift blowing off the Boss Gate hill cornice
	s = _site(296, "spindrift", Vector3(-70, peak_y + 2.0, -215), 300.0)
	_particles(s, Vector3.ZERO, 70, Color(0.97, 0.98, 1.0, 0.7), 0.55,
		Vector3(6.5, 0.8, 5.0), Vector3(0, -1.4, 0), 22.0, 2.2,
		Vector3(9.0, 1.2, 4.0))
	# 298 seed parachutes drifting over the town meadow
	s = _site(298, "seed_parachutes", Vector3(24, 1.6, 52), 150.0)
	_particles(s, Vector3.ZERO, 60, Color(0.98, 0.97, 0.92, 0.85), 0.09,
		Vector3(1.1, 0.25, 0.8), Vector3(0, -0.12, 0), 45.0, 7.0,
		Vector3(20.0, 2.2, 16.0))
	_register_ctx("day_only", s)
	# 301 grass seed-head shimmer: golden heads swaying in wind shader
	s = _site_ground(301, "seed_heads", Vector2(42, 66), 150.0)
	xf = []
	cols = []
	rng.seed = 30101
	for i in 240:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 17.0
		var lx := cos(a) * r
		var lz := sin(a) * r
		var wy := _ground_y(s.position.x + lx, s.position.z + lz) \
			- s.position.y
		xf.append(_xf(Vector3(lx, wy + 0.55, lz),
			Vector3(0.16, 1.15, 0.16),
			Vector3(rng.randf_range(-0.14, 0.14), 0,
				rng.randf_range(-0.14, 0.14))))
		cols.append(Color(0.88, 0.7, 0.34).lerp(
			Color(0.72, 0.54, 0.24), rng.randf()))
	_mm(s, _cyl_mesh(0.28, 6), xf, cols,
		_shader_mat(SWAY_SHADER, Color(1, 1, 1, 1), {"sway": 0.09}))
	# 303 fluttering banners on the boss-gate pillars
	s = _site(303, "gate_banners", Vector3(0, 0, -66), 170.0)
	for px in [-3.4, 3.4]:
		_one(s, _cyl_mesh(0.42, 7), Vector3(px, 7.6, 0),
			Vector3(0.16, 3.4, 0.16), _mat(Color(0.35, 0.26, 0.18)))
		var flag := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(2.3, 1.25)
		pm.subdivide_width = 14
		pm.subdivide_depth = 4
		pm.orientation = PlaneMesh.FACE_Z
		flag.mesh = pm
		flag.material_override = _shader_mat(FLAG_SHADER,
			Color(0.62, 0.16, 0.18, 1))
		flag.position = Vector3(px + (1.18 if px > 0 else -1.18), 8.6, 0)
		if px < 0:
			flag.rotation.y = PI
		flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flag.visibility_range_end = 170.0
		s.add_child(flag)
	# 304 chimney smoke columns bending with the wind
	s = _site(304, "chimney_smoke", Vector3(0, 0, 16), 190.0)
	for spec in [[-19.0, 8.0], [19.0, 8.0], [-21.0, -12.0], [16.0, 24.0]]:
		_particles(s, Vector3(spec[0] + 2.2, 6.6, spec[1]),
			20, Color(0.82, 0.82, 0.85, 0.2), 0.42,
			Vector3(1.5, 2.0, 1.1), Vector3(0.55, 0.5, 0.4), 16.0, 4.5,
			Vector3(0.35, 0.3, 0.35))
	# 309 glow worms on the Emberfall Cave mouth ceiling
	s = _site_ground(309, "glow_worms", Vector2(150, -116), 150.0)
	xf = []
	cols = []
	rng.seed = 30901
	for i in 70:
		xf.append(_xf(Vector3(rng.randf_range(-4.5, 4.5),
			rng.randf_range(2.6, 4.6), rng.randf_range(-2.5, 1.5)),
			Vector3.ONE * rng.randf_range(0.1, 0.22)))
		cols.append(Color(0.62, 0.98, 0.72))
	var worms := _mm(s, _sphere_mesh(), xf, cols, _vc_mat(1.0, 1.6))
	_anim_add("glow_pulse", worms, 1.0)
	_register_ctx("night_only", s)
	# 310 bioluminescent plankton along the lake shore (night)
	s = _site(310, "plankton", Vector3(120, -0.5, 345), 240.0)
	xf = []
	cols = []
	rng.seed = 31001
	for i in 130:
		var a := rng.randf() * TAU
		var r := rng.randf_range(44.0, 52.0)
		xf.append(_xf(Vector3(cos(a) * r, 0.04, sin(a) * r),
			Vector3.ONE * rng.randf_range(0.16, 0.4)))
		cols.append(Color(0.35, 0.85, 0.98))
	var plank := _mm(s, _sphere_mesh(), xf, cols, _vc_mat(1.0, 1.5))
	_anim_add("glow_pulse", plank, 1.0, 0.0, 2.0)
	_register_ctx("night_only", s)
	# 311 will-o-wisps wandering the south marsh
	s = _site(311, "will_o_wisp", Vector3(150, 0.4, 408), 200.0)
	for k in 4:
		var wisp := _one(s, _sphere_mesh(), Vector3(k * 6.0 - 9, 1.1, k * 3.0),
			Vector3.ONE * 0.55,
			_mat(Color(0.62, 0.98, 0.8, 0.85), 1.0, 1.8))
		_anim_add("wisp", wisp, 1.0, 7.0 + k * 2.0, k * 1.7)
	_register_ctx("night_only", s)


# ---- vegetation groves ---------------------------------------------------

## Generic grove: trunk MM + canopy MM (+ optional accent MM).
## kind selects silhouette: cone / sphere / flat / bush / culm / cactus.
func _grove(register_no: int, site_name: String, xz: Vector2, count: int,
		radius: float, trunk_c: Color, canopy_c: Color, kind: String,
		height: float, accent_c: Color = Color(0, 0, 0, 0),
		range_m: float = 190.0) -> Node3D:
	var s := _site_ground(register_no, site_name, xz, range_m)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31000 + register_no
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
		var wy := _ground_y(s.position.x + lx, s.position.z + lz) \
			- s.position.y
		var h := height * rng.randf_range(0.78, 1.25)
		var lean := rng.randf_range(-0.05, 0.05)
		match kind:
			"cone":
				trunks.append(_xf(Vector3(lx, wy + h * 0.22, lz),
					Vector3(0.5, h * 0.45, 0.5), Vector3(lean, 0, lean)))
				canopies.append(_xf(Vector3(lx, wy + h * 0.68, lz),
					Vector3(h * 0.52, h * 0.85, h * 0.52),
					Vector3(lean, rng.randf() * TAU, lean)))
			"sphere":
				trunks.append(_xf(Vector3(lx, wy + h * 0.3, lz),
					Vector3(0.55, h * 0.6, 0.55), Vector3(lean, 0, lean)))
				canopies.append(_xf(Vector3(lx, wy + h * 0.82, lz),
					Vector3(h * 0.72, h * 0.58, h * 0.72),
					Vector3(0, rng.randf() * TAU, 0)))
			"flat":
				trunks.append(_xf(Vector3(lx, wy + h * 0.34, lz),
					Vector3(0.6, h * 0.68, 0.6), Vector3(lean, 0, lean)))
				canopies.append(_xf(Vector3(lx, wy + h * 0.92, lz),
					Vector3(h * 0.8, h * 0.46, h * 0.8),
					Vector3(0, rng.randf() * TAU, 0)))
			"bush":
				canopies.append(_xf(Vector3(lx, wy + h * 0.42, lz),
					Vector3(h * 1.15, h * 0.85, h * 1.15),
					Vector3(0, rng.randf() * TAU, 0)))
			"culm":
				trunks.append(_xf(Vector3(lx, wy + h * 0.5, lz),
					Vector3(0.22, h, 0.22),
					Vector3(rng.randf_range(-0.09, 0.09), 0,
						rng.randf_range(-0.09, 0.09))))
				canopies.append(_xf(Vector3(lx, wy + h * 0.94, lz),
					Vector3(h * 0.34, h * 0.42, h * 0.34),
					Vector3(0.25, rng.randf() * TAU, 0.15)))
			"cactus":
				canopies.append(_xf(Vector3(lx, wy + h * 0.5, lz),
					Vector3(0.85, h, 0.85)))
				for arm in 2:
					var dir := 1.0 if arm == 0 else -1.0
					canopies.append(_xf(Vector3(lx + dir * 0.75,
						wy + h * rng.randf_range(0.55, 0.75), lz),
						Vector3(0.5, h * 0.42, 0.5)))
					canopy_cols.append(canopy_c)
		trunk_cols.append(trunk_c.lerp(Color.WHITE, rng.randf() * 0.12))
		canopy_cols.append(canopy_c.lerp(
			canopy_c.lightened(0.25), rng.randf()))
		if accent_c.a > 0.0:
			for k in 3:
				accents.append(_xf(Vector3(
					lx + rng.randf_range(-0.32, 0.32) * h,
					wy + h * rng.randf_range(0.62, 1.0),
					lz + rng.randf_range(-0.32, 0.32) * h),
					Vector3.ONE * rng.randf_range(0.32, 0.6)))
				accent_cols.append(accent_c)
	if not trunks.is_empty():
		_mm(s, _cyl_mesh(0.34, 7), trunks, trunk_cols, _vc_mat())
	var canopy_mesh: Mesh = _sphere_mesh()
	if kind == "cone" or kind == "culm":
		canopy_mesh = _cyl_mesh(0.04, 9)
	elif kind == "cactus":
		canopy_mesh = _cyl_mesh(0.5, 9)
	_mm(s, canopy_mesh, canopies, canopy_cols, _vc_mat())
	if not accents.is_empty():
		_mm(s, _sphere_mesh(), accents, accent_cols, _vc_mat(0.8))
	return s


func _build_vegetation() -> void:
	var rng := RandomNumberGenerator.new()
	# 356 pine altitude band on the Pinehollow slopes
	_grove(356, "pine_band", Vector2(-238, -238), 34, 34.0,
		Color(0.36, 0.26, 0.18), Color(0.16, 0.36, 0.24), "cone", 8.5)
	# 358 birch grove, white bark, lake road
	_grove(358, "birch_grove", Vector2(182, 258), 22, 24.0,
		Color(0.92, 0.9, 0.86), Color(0.5, 0.72, 0.36), "sphere", 6.5)
	# 359 willow carr on the lake west shore
	_grove(359, "willow_carr", Vector2(64, 322), 14, 20.0,
		Color(0.42, 0.34, 0.26), Color(0.42, 0.62, 0.32), "flat", 6.0,
		Color(0, 0, 0, 0), 210.0)
	# 362 rhododendron thickets at the temple approach
	_grove(362, "rhododendron", Vector2(-172, -332), 26, 22.0,
		Color(0.36, 0.28, 0.2), Color(0.2, 0.42, 0.26), "bush", 1.9,
		Color(0.92, 0.45, 0.68, 1))
	# 363 bamboo grove by the Millbrook river (gentle node sway)
	var bamboo := _grove(363, "bamboo", Vector2(314, -248), 70, 15.0,
		Color(0.55, 0.72, 0.34), Color(0.36, 0.62, 0.3), "culm", 7.5)
	_anim_add("sway_node", bamboo, 0.012)
	# 367 cactus stands, east dry country
	_grove(367, "cactus_stand", Vector2(556, 118), 18, 26.0,
		Color(0.3, 0.5, 0.32), Color(0.3, 0.55, 0.34), "cactus", 3.4,
		Color(0.95, 0.6, 0.3, 1))
	# 369 heather moorland, west hills
	var s := _site_ground(369, "heather", Vector2(-348, 182), 190.0)
	_mm(s, _sphere_mesh(), _scatter(s, 90, 26.0, 369, 1.2, 2.6, 0.22,
		false, 0.42), _vary(Color(0.58, 0.36, 0.66), 90, 369, 0.16),
		_vc_mat())
	# 371 bracken fern banks in the forest
	s = _site_ground(371, "bracken", Vector2(284, 284), 170.0)
	var xf := _scatter(s, 110, 20.0, 371, 0.8, 1.35, 0.3, false, 0.5)
	_mm(s, _cyl_mesh(0.06, 7), xf, _vary(Color(0.27, 0.48, 0.24), 110, 371),
		_vc_mat())
	# 380 sunflower field edge, Wheatmere
	s = _site_ground(380, "sunflowers", Vector2(228, 118), 190.0)
	var stems: Array = []
	var heads: Array = []
	var head_cols: Array = []
	rng.seed = 38001
	for row in 4:
		for col in 14:
			var lx := (col - 6.5) * 1.7
			var lz := (row - 1.5) * 2.2
			var wy := _ground_y(s.position.x + lx, s.position.z + lz) \
				- s.position.y
			var h := rng.randf_range(1.7, 2.3)
			stems.append(_xf(Vector3(lx, wy + h * 0.5, lz),
				Vector3(0.14, h, 0.14)))
			heads.append(_xf(Vector3(lx, wy + h, lz),
				Vector3(0.85, 0.22, 0.85), Vector3(0.7, 0.4, 0)))
			head_cols.append(Color(0.96, 0.72, 0.16).lerp(
				Color(0.55, 0.36, 0.16), rng.randf() * 0.45))
	_mm(s, _cyl_mesh(0.4, 6), stems,
		_vary(Color(0.34, 0.54, 0.28), stems.size(), 380), _vc_mat())
	_mm(s, _disc_mesh(12), heads, head_cols, _vc_mat())
	# 381 wheat field golden waves (wind-sway shader)
	s = _site_ground(381, "wheat_field", Vector2(232, 188), 200.0)
	xf = []
	var cols: Array = []
	rng.seed = 38101
	for i in 420:
		var lx := rng.randf_range(-17, 17)
		var lz := rng.randf_range(-12, 12)
		var wy := _ground_y(s.position.x + lx, s.position.z + lz) \
			- s.position.y
		xf.append(_xf(Vector3(lx, wy + 0.55, lz), Vector3(0.2, 1.15, 0.2),
			Vector3(rng.randf_range(-0.1, 0.1), 0,
				rng.randf_range(-0.1, 0.1))))
		cols.append(Color(0.9, 0.72, 0.34).lerp(
			Color(0.76, 0.56, 0.22), rng.randf()))
	_mm(s, _cyl_mesh(0.3, 6), xf, cols,
		_shader_mat(SWAY_SHADER, Color(1, 1, 1, 1), {"sway": 0.13}))
	# 383 vineyard rows on the hillside
	s = _site_ground(383, "vineyard", Vector2(262, 214), 200.0)
	var posts: Array = []
	var vines: Array = []
	var vine_cols: Array = []
	for row in 5:
		for col in 9:
			var lx := (col - 4) * 3.4
			var lz := (row - 2) * 4.2
			var wy := _ground_y(s.position.x + lx, s.position.z + lz) \
				- s.position.y
			posts.append(_xf(Vector3(lx, wy + 0.85, lz),
				Vector3(0.16, 1.7, 0.16)))
			vines.append(_xf(Vector3(lx + 1.4, wy + 1.25, lz),
				Vector3(3.0, 0.85, 0.7), Vector3(0, 0.1, 0)))
			vine_cols.append(Color(0.3, 0.52, 0.26).lerp(
				Color(0.45, 0.6, 0.28), rng.randf()))
	_mm(s, _cyl_mesh(0.45, 6), posts,
		_vary(Color(0.4, 0.3, 0.2), posts.size(), 383), _vc_mat())
	_mm(s, _sphere_mesh(), vines, vine_cols, _vc_mat())
	# 385 orchard blossom at the town edge
	_grove(385, "orchard", Vector2(64, 42), 16, 18.0,
		Color(0.4, 0.3, 0.22), Color(0.94, 0.72, 0.8), "sphere", 4.2,
		Color(0.98, 0.88, 0.92, 1), 180.0)
	# 386 hedgerow network across the fields
	s = _site_ground(386, "hedgerows", Vector2(148, 118), 210.0)
	xf = []
	cols = []
	for spec in [[0.0, 0.0, 44.0, 0.3], [8.0, 16.0, 34.0, 1.75],
			[-14.0, -10.0, 28.0, 1.1]]:
		var n := int(spec[2] / 2.2)
		for i in n:
			var t := float(i) / maxf(n - 1, 1) - 0.5
			var lx: float = spec[0] + cos(spec[3]) * t * spec[2]
			var lz: float = spec[1] + sin(spec[3]) * t * spec[2]
			var wy := _ground_y(s.position.x + lx, s.position.z + lz) \
				- s.position.y
			xf.append(_xf(Vector3(lx, wy + 0.85, lz),
				Vector3(2.7, 1.8, 1.9), Vector3(0, -spec[3], 0)))
			cols.append(Color(0.26, 0.46, 0.24).lerp(
				Color(0.4, 0.56, 0.28), rng.randf()))
	_mm(s, _sphere_mesh(), xf, cols, _vc_mat())
	# 387 ancient hollow oak landmark
	s = _site_ground(387, "hollow_oak", Vector2(-56, 86), 210.0)
	_one(s, _cyl_mesh(0.62, 10), Vector3(0, 3.0, 0), Vector3(3.6, 6.2, 3.6),
		_mat(Color(0.42, 0.32, 0.24)), Vector3(0.04, 0, -0.03), true)
	_one(s, _disc_mesh(12), Vector3(0.4, 2.2, 1.72), Vector3(1.7, 0.2, 2.4),
		_mat(Color(0.1, 0.08, 0.06)), Vector3(PI * 0.5, 0, 0))
	xf = []
	cols = []
	for k in 7:
		var a := TAU * float(k) / 7.0
		xf.append(_xf(Vector3(cos(a) * 3.4, 7.6 + sin(k * 2.2) * 0.9,
			sin(a) * 3.4), Vector3(6.4, 3.6, 6.4)))
		cols.append(Color(0.3, 0.52, 0.26).lerp(
			Color(0.45, 0.62, 0.3), rng.randf()))
	xf.append(_xf(Vector3(0, 9.2, 0), Vector3(7.6, 4.2, 7.6)))
	cols.append(Color(0.36, 0.56, 0.28))
	_mm(s, _sphere_mesh(), xf, cols, _vc_mat())
	_collide(s.position, 2.2)
	# 388 lightning-struck dead tree, split bare branches
	s = _site_ground(388, "dead_tree", Vector2(-122, -82), 200.0)
	xf = []
	cols = []
	xf.append(_xf(Vector3(0, 3.2, 0), Vector3(0.9, 6.6, 0.9),
		Vector3(0.06, 0, -0.05)))
	cols.append(Color(0.24, 0.22, 0.2))
	for k in 9:
		var a := TAU * float(k) / 9.0
		xf.append(_xf(Vector3(cos(a) * 1.7, 5.4 + (k % 3) * 0.8,
			sin(a) * 1.7), Vector3(0.3, 3.6, 0.3),
			Vector3(sin(a) * 0.85, 0, cos(a) * -0.85)))
		cols.append(Color(0.3, 0.28, 0.26))
	_mm(s, _cyl_mesh(0.25, 7), xf, cols, _vc_mat())
	_collide(s.position, 1.0)
	# 390 krummholz: wind-pruned stunted pines on the gate hill
	s = _site_ground(390, "krummholz", Vector2(-58, -196), 200.0)
	xf = []
	cols = []
	var trunks: Array = []
	var trunk_cols: Array = []
	rng.seed = 39001
	for i in 20:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 16.0
		var lx := cos(a) * r
		var lz := sin(a) * r
		var wy := _ground_y(s.position.x + lx, s.position.z + lz) \
			- s.position.y
		trunks.append(_xf(Vector3(lx + 0.5, wy + 0.7, lz),
			Vector3(0.4, 1.7, 0.4), Vector3(0.2, 0, -0.55)))
		trunk_cols.append(Color(0.36, 0.28, 0.2))
		xf.append(_xf(Vector3(lx + 1.5, wy + 1.5, lz),
			Vector3(2.9, 1.25, 1.9), Vector3(0, 0.7, -0.18)))
		cols.append(Color(0.18, 0.38, 0.26))
	_mm(s, _cyl_mesh(0.35, 7), trunks, trunk_cols, _vc_mat())
	_mm(s, _sphere_mesh(), xf, cols, _vc_mat())
	# 398 fairy ring of mushrooms, forest clearing
	s = _site_ground(398, "fairy_ring", Vector2(316, 320), 170.0)
	var stems2: Array = []
	var caps: Array = []
	var cap_cols: Array = []
	for i in 26:
		var a := TAU * float(i) / 26.0
		var lx := cos(a) * 4.6
		var lz := sin(a) * 4.6
		var wy := _ground_y(s.position.x + lx, s.position.z + lz) \
			- s.position.y
		stems2.append(_xf(Vector3(lx, wy + 0.3, lz), Vector3(0.22, 0.62, 0.22)))
		caps.append(_xf(Vector3(lx, wy + 0.66, lz), Vector3(0.72, 0.4, 0.72)))
		cap_cols.append(Color(0.82, 0.3, 0.24) if i % 3 else
			Color(0.9, 0.82, 0.68))
	_mm(s, _cyl_mesh(0.4, 7), stems2,
		_vary(Color(0.92, 0.88, 0.8), stems2.size(), 398), _vc_mat())
	_mm(s, _cyl_mesh(0.12, 9), caps, cap_cols, _vc_mat(0.7, 0.25))
	_one(s, _disc_mesh(20), Vector3(0, 0.06, 0), Vector3(8.6, 0.12, 8.6),
		_mat(Color(0.34, 0.56, 0.3)))
	# 415 moonflower vine on the gate pillar (opens at dusk, ctx)
	s = _site(415, "moonflower", Vector3(-4.6, 0, -64.8), 150.0)
	xf = []
	cols = []
	rng.seed = 41501
	for i in 34:
		var t := float(i) / 33.0
		xf.append(_xf(Vector3(sin(t * 12.0) * 0.55, 0.4 + t * 5.2,
			cos(t * 12.0) * 0.55), Vector3(0.42, 0.3, 0.42)))
		cols.append(Color(0.26, 0.5, 0.3))
	_mm(s, _sphere_mesh(), xf, cols, _vc_mat())
	var blooms := Node3D.new()
	s.add_child(blooms)
	xf = []
	cols = []
	for i in 16:
		var t := rng.randf()
		xf.append(_xf(Vector3(sin(t * 12.0) * 0.75, 0.8 + t * 4.8,
			cos(t * 12.0) * 0.75 + 0.3), Vector3(0.55, 0.16, 0.55),
			Vector3(0.9, 0, 0)))
		cols.append(Color(0.97, 0.96, 0.92))
	_mm(blooms, _disc_mesh(10), xf, cols, _vc_mat(0.6, 0.5))
	_register_ctx("moonflower", blooms)
	# 419 wild garlic carpet, forest floor
	s = _site_ground(419, "wild_garlic", Vector2(296, 306), 170.0)
	_mm(s, _sphere_mesh(), _scatter(s, 130, 15.0, 419, 0.5, 1.1, 0.2,
		false, 0.5), _vary(Color(0.29, 0.5, 0.26), 130, 419), _vc_mat())
	xf = _scatter(s, 90, 14.0, 420, 0.3, 0.55, 0.48, false, 0.7)
	_mm(s, _sphere_mesh(), xf, _vary(Color(0.97, 0.96, 0.92), 90, 420),
		_vc_mat(0.7))


# ---- build / context / animation -----------------------------------------

## Boot streaming: build_part() builds one category per call
## (main.gd deferred steps, parts in order 0..6);
## colliders return from the final part only. build() = all.
const BUILD_PARTS := 7


func build() -> Array:
	if _built:
		return _colliders
	for part in BUILD_PARTS:
		build_part(part)
	return _colliders


func build_part(part: int) -> Array:
	match part:
		0:
			set_meta("wv_no_batch", true)  # batcher must not merge+free anim nodes
		1:
			_build_terrain()
		2:
			_build_ground()
		3:
			_build_water()
		4:
			_build_elements()
		5:
			_build_vegetation()
		6:
			_built = true
			set_context(_ctx)
			return _colliders
	return []


## 2 Hz context from main: season/weather/time drive conditional
## features (dawn mist, mirror lake, winter ice, flood, rainbows,
## night glow, moonflower, rain-only drips/gutters).
func set_context(ctx: Dictionary) -> void:
	for k in ctx:
		_ctx[k] = ctx[k]
	if ctx.has("focus"):
		_focus = ctx["focus"]
	if not _built:
		return
	var tod := float(_ctx.get("time_of_day", 0.42))
	var rain := float(_ctx.get("rain01", 0.0))
	var season := str(_ctx.get("season", "spring"))
	# time_of_day: 0.25 dawn, 0.5 noon, 0.75 dusk (main convention)
	var dawn := clampf(1.0 - absf(tod - 0.27) / 0.09, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(tod - 0.73) / 0.09, 0.0, 1.0)
	var day := clampf(sin((tod - 0.25) * TAU) * 1.7 + 0.35, 0.0, 1.0)
	var night := clampf(1.0 - day * 2.2, 0.0, 1.0)
	var winter := 1.0 if season == "winter" else 0.0
	var factors := {
		"dawn_mist": dawn * (1.0 - rain * 0.7),
		"dawn_mirror": dawn * clampf(1.0 - rain * 2.5, 0.0, 1.0),
		"winter": winter,
		"flood": clampf(rain * 1.4 + float(_ctx.get("wetness", 0.0)) * 0.5
			- 0.25, 0.0, 1.0),
		"rainbow": clampf(rain * 2.2, 0.0, 1.0) * day
			* clampf(1.2 - rain, 0.0, 1.0),
		"night_only": night,
		"day_only": day,
		"rain_only": clampf(rain * 2.0
			+ float(_ctx.get("wetness", 0.0)) * 0.6, 0.0, 1.0),
		"moonflower": clampf(dusk + night, 0.0, 1.0),
	}
	for kind in factors:
		var f := float(factors[kind])
		for raw_node in _ctx_nodes.get(kind, []):
			if not is_instance_valid(raw_node):
				continue
			var node := raw_node as Node3D
			node.visible = f > 0.03
			if kind == "moonflower":
				node.scale = Vector3.ONE * (0.25 + 0.75 * f)
			if kind == "flood":
				node.position.y = -0.1 + f * 0.55
		for entry in _ctx_mats.get(kind, []):
			var m: Material = entry[0]
			var base_alpha := float(entry[1])
			if m is StandardMaterial3D:
				var c := (m as StandardMaterial3D).albedo_color
				c.a = base_alpha * clampf(f * 1.4, 0.0, 1.0)
				(m as StandardMaterial3D).albedo_color = c
			elif m is ShaderMaterial:
				var c2: Color = (m as ShaderMaterial) \
					.get_shader_parameter("tint")
				c2.a = base_alpha * clampf(f * 1.4, 0.0, 1.0)
				(m as ShaderMaterial).set_shader_parameter("tint", c2)


func _process(delta: float) -> void:
	if not _built:
		return
	_t += delta
	for e in _anim:
		var raw = e["node"]
		if not is_instance_valid(raw):
			continue
		var node := raw as Node3D
		if _focus.distance_squared_to(node.global_position) > 160.0 * 160.0:
			continue
		var kind: String = e["kind"]
		var phase := float(e["phase"])
		var amp := float(e["amp"])
		match kind:
			"spin":
				node.rotation.y += amp * delta
			"rock_tilt":
				node.rotation.z = sin(_t * 0.45 + phase) * amp
				node.rotation.x = cos(_t * 0.33 + phase) * amp * 0.6
			"pulse":
				var k := 1.0 + sin(_t * 2.4 + phase) * amp
				node.scale = (e["base_scale"] as Vector3) * Vector3(k, 1.0, k)
			"surf":
				var k2 := 1.0 + sin(_t * 0.55 + phase) * amp
				node.scale = Vector3(k2, 1.0, k2)
			"jet":
				node.scale.y = (e["base_scale"] as Vector3).y \
					* (1.0 + sin(_t * 3.1 + phase) * amp)
			"geyser":
				# erupt ~7 s of every 24 s cycle, ease in/out
				var cyc := fmod(_t, 24.0)
				var k3 := clampf(sin(clampf(cyc / 7.0, 0.0, 1.0) * PI),
					0.02, 1.0) if cyc < 7.0 else 0.02
				node.scale = Vector3(1.9 * (0.5 + k3 * 0.6), 9.0 * k3,
					1.9 * (0.5 + k3 * 0.6))
				node.position.y = 1.9 + 4.5 * k3
			"orbit_spin":
				var a := _t * 0.22 + phase
				node.position = Vector3(cos(a) * float(e["radius"]), 0,
					sin(a) * float(e["radius"]))
				node.rotation.y += amp * delta
			"wisp":
				var a2 := _t * 0.3 + phase
				node.position = (e["base"] as Vector3) + Vector3(
					cos(a2) * float(e["radius"]) * 0.6,
					sin(_t * 1.3 + phase) * 0.45,
					sin(a2 * 0.8) * float(e["radius"]) * 0.6)
			"cloud_shadow":
				var bx := fmod((e["base"] as Vector3).x + _t * amp
					+ float(e["radius"]), float(e["radius"]) * 2.0) \
					- float(e["radius"])
				node.position.x = bx
			"mist_drift":
				node.position.x = (e["base"] as Vector3).x \
					+ sin(_t * 0.12 + phase) * amp * 2.0
			"bob":
				node.position.y = (e["base"] as Vector3).y \
					+ sin(_t * 0.25 + phase) * amp
			"banner_pulse", "sway_node":
				node.rotation.z = sin(_t * 0.8 + phase) * amp
			"glow_pulse":
				var k4 := 1.0 + sin(_t * 1.8 + phase) * 0.12
				node.scale = Vector3.ONE * k4
			"drift_disc":
				node.rotation.y += delta * 0.02
			"drips":
				var mmi := node as MultiMeshInstance3D
				if mmi and mmi.multimesh:
					var anchors: Array = e["anchors"]
					for i in anchors.size():
						var anchor: Vector3 = anchors[i]
						var fall := fmod(_t * 2.6 + i * 0.37, 1.0)
						mmi.multimesh.set_instance_transform(i,
							_xf(anchor - Vector3(0, fall * anchor.y, 0),
								Vector3(0.09, 0.34, 0.09)))
