class_name BBEnvRound3
extends Node3D
## Bladebound environment round 3 (Lane S1): 78 ENVIRONMENT-500 planned
## items built as authored, distance-culled MultiMesh sites, plus the
## context/animation/audio drivers for them. The other 12 flips in this
## lane are the E1 partial data APIs wired in main.gd (strata/habitat/
## footing/scree/wind/shade/snow/soil/microclimate/audio-cues/passes/
## feature-points); they are listed in PARTIALS_WIRED for the register
## audit test. No data-only rows: every ITEMS entry has a visible (or,
## for 489/490, audible + visible perch) site in the world.
##
## Perf: 1-4 draw nodes per site, visibility_range_end culling, shadows
## only on hero formations, one _process over a small anim registry
## skipped beyond 220 m. Sky sites follow the focus at 2 Hz.
##
## Coordinator hook (main.gd):
##   env_round3 = EnvRound3Ref.new(); add_child(env_round3)
##   colliders.append_array(env_round3.build())
##   env_round3.set_context({season, weather_state, rain01,
##       time_of_day, focus, wetness, wind_exposure})

const Terrain = preload("res://scripts/terrain.gd")

const ITEMS := [
	# Terrain (24)
	[56, "U-shaped glacial valley floors"],
	[67, "talus cave voids between boulders"],
	[68, "ice cave blue chambers"], [69, "lava tube caves"],
	[71, "underground river passages"],
	[72, "cave collapse doline skylights"],
	[74, "cave guano mounds"], [76, "wind-abraded ventifacts"],
	[77, "desert pavement stone fields"],
	[79, "solifluction lobes on tundra slopes"],
	[80, "permafrost pingos"], [81, "thermokarst thaw ponds terrain"],
	[82, "beach cliff wave-cut notches"],
	[83, "raised beach terraces"], [84, "river terrace staircases"],
	[85, "incised meander bends"], [87, "yazoo backwater channels"],
	[88, "braided channel bars terrain"],
	[89, "delta distributary channels"],
	[91, "caldera rim lakes terrain"], [92, "ash plain undulations"],
	[93, "obsidian flow ridges"], [95, "geyser cone mounds"],
	[96, "mud volcano cones"],
	# Ground materials (8)
	[159, "black cotton soil flats"], [161, "peat hag erosion banks"],
	[164, "pink granite sand coves"], [168, "loess dust blankets"],
	[169, "ash grey soil near vents"],
	[170, "snow ice crust breakable layer"],
	[171, "firn transition zone tint"],
	[172, "glacier ice debris cover"],
	# Water (14)
	[229, "tidal mudflat channels"], [232, "lake shore lap waves"],
	[237, "snow melt streamlets spring"],
	[239, "mineral spring colour pools"],
	[240, "bog pool dark tea water"], [241, "dew ponds on hilltops"],
	[242, "dew sparkle on grass dawn"],
	[243, "frost rime on shore rocks"],
	[245, "double waterfall tiers"],
	[246, "horsetail falls over strata"], [248, "beaver dam ponds"],
	[250, "irrigation canal networks"], [253, "fish rise rings at dusk"],
	[256, "otter slide mud banks"],
	# Elements / weather (12)
	[280, "sea fog rolling in"],
	[281, "radiation frost hollows fog"],
	[283, "cumulus towers building afternoon"],
	[284, "anvil thunderheads"], [285, "mammatus cloud pouches"],
	[288, "virga rain curtains aloft"], [291, "sun dogs and halos"],
	[292, "crepuscular rays through clouds"],
	[294, "sandstorm wall approach"],
	[295, "blowing snow ground blizzard"],
	[300, "leaf litter wind rows"], [306, "wildfire front and smoke"],
	# Vegetation (12)
	[357, "oak woodland lowland"], [360, "alder along streams"],
	[361, "juniper scrub dry slopes"], [364, "palm clusters oasis"],
	[365, "baobab silhouettes savanna"], [366, "acacia umbrella trees"],
	[368, "agave rosettes rocky"], [370, "gorse yellow scrub"],
	[372, "fern gullies shaded"], [374, "sphagnum bog cushions"],
	[375, "cotton grass bog heads"],
	[376, "sundew carnivorous bog plants"],
	# Sky (4)
	[440, "milky way band"], [441, "constellation patterns"],
	[443, "planet evening star"], [444, "moon halo ice ring"],
	# Particles (2)
	[464, "spore puff particles"], [465, "seed fluff particles"],
	# Sound / life (2)
	[489, "dawn chorus birdsong"], [490, "owl hoots night woods"],
]

## E1 partials flipped by main.gd wiring in this lane (not sites here).
const PARTIALS_WIRED := [33, 43, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54]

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
const SWAY_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float sway = 0.08;
void vertex() {
	float ph = MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.53;
	VERTEX.x += sin(TIME * 2.0 + ph) * sway * max(VERTEX.y, 0.0);
	VERTEX.z += cos(TIME * 1.6 + ph) * sway * 0.6 * max(VERTEX.y, 0.0);
}
void fragment() { ALBEDO = tint.rgb * COLOR.rgb; ROUGHNESS = 0.9; }
"""

var _built := false
var _t := 0.0
var _focus := Vector3.ZERO
var _ctx := {"season": "spring", "weather_state": "clear", "rain01": 0.0,
	"time_of_day": 0.42, "wetness": 0.0, "wind_exposure": 0.4}
var _anim: Array = []
var _ctx_nodes: Dictionary = {}
var _ctx_mats: Dictionary = {}
var _sites: Dictionary = {}
var _colliders: Array = []
var _mat_cache: Dictionary = {}
var _mesh_cache: Dictionary = {}
var _sky_sites: Dictionary = {}   # register -> direction (unit)
var _audio: Dictionary = {}       # kind -> AudioStreamPlayer3D
var _factors: Dictionary = {}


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
		"audio_players": _audio.size(), "factors": _factors.duplicate()}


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


func _xf(pos: Vector3, scale: Vector3, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot).scaled(scale), pos)


func _site(register_no: int, site_name: String, pos: Vector3,
		range_m: float = 180.0) -> Node3D:
	var s := Node3D.new()
	s.name = "R3_%d_%s" % [register_no, site_name]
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
	rng.seed = 73000 + seed_off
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
	rng.seed = 74000 + seed_off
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


## Flat patch field (ground material / soil / crust).
func _patch(register_no: int, site_name: String, xz: Vector2, count: int,
		radius: float, base: Color, patch: float, rough: float = 0.92,
		range_m: float = 180.0, alpha: float = 0.85) -> Node3D:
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
## palm/baobab/acacia/rosette.
func _grove(register_no: int, site_name: String, xz: Vector2, count: int,
		radius: float, trunk_c: Color, canopy_c: Color, kind: String,
		height: float, accent_c: Color = Color(0, 0, 0, 0),
		range_m: float = 200.0) -> Node3D:
	var s := _site_g(register_no, site_name, xz, range_m)
	var rng := RandomNumberGenerator.new()
	rng.seed = 75000 + register_no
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
			"sphere":
				trunks.append(_xf(Vector3(lx, wy + h * 0.3, lz),
					Vector3(0.6, h * 0.6, 0.6), Vector3(lean, 0, lean)))
				canopies.append(_xf(Vector3(lx, wy + h * 0.82, lz),
					Vector3(h * 0.74, h * 0.58, h * 0.74),
					Vector3(0, rng.randf() * TAU, 0)))
			"flat":
				trunks.append(_xf(Vector3(lx, wy + h * 0.34, lz),
					Vector3(0.55, h * 0.68, 0.55), Vector3(lean, 0, lean)))
				canopies.append(_xf(Vector3(lx, wy + h * 0.94, lz),
					Vector3(h * 0.95, h * 0.3, h * 0.95),
					Vector3(0, rng.randf() * TAU, 0)))
			"bush":
				canopies.append(_xf(Vector3(lx, wy + h * 0.42, lz),
					Vector3(h * 1.2, h * 0.85, h * 1.2),
					Vector3(0, rng.randf() * TAU, 0)))
			"palm":
				trunks.append(_xf(Vector3(lx + h * 0.12, wy + h * 0.5, lz),
					Vector3(0.42, h, 0.42), Vector3(0, 0, -0.24)))
				for k in 7:
					var fa := TAU * float(k) / 7.0
					canopies.append(_xf(Vector3(lx + h * 0.24
						+ cos(fa) * h * 0.3, wy + h * 1.02, lz
						+ sin(fa) * h * 0.3),
						Vector3(h * 0.62, 0.16, h * 0.2),
						Vector3(sin(fa) * 0.55, -fa, cos(fa) * -0.55)))
					canopy_cols.append(canopy_c.lightened(
						rng.randf() * 0.18))
			"baobab":
				trunks.append(_xf(Vector3(lx, wy + h * 0.36, lz),
					Vector3(h * 0.42, h * 0.72, h * 0.42)))
				for k in 6:
					var ba := TAU * float(k) / 6.0
					trunks.append(_xf(Vector3(lx + cos(ba) * h * 0.3,
						wy + h * 0.86, lz + sin(ba) * h * 0.3),
						Vector3(0.5, h * 0.42, 0.5),
						Vector3(sin(ba) * 0.8, 0, cos(ba) * -0.8)))
					trunk_cols.append(trunk_c)
				canopies.append(_xf(Vector3(lx, wy + h * 1.02, lz),
					Vector3(h * 0.85, h * 0.34, h * 0.85)))
			"rosette":
				for k in 9:
					var ra := TAU * float(k) / 9.0
					canopies.append(_xf(Vector3(lx + cos(ra) * h * 0.3,
						wy + h * 0.32, lz + sin(ra) * h * 0.3),
						Vector3(0.34, h * 0.85, 0.34),
						Vector3(sin(ra) * 0.72, 0, cos(ra) * -0.72)))
					canopy_cols.append(canopy_c.lightened(
						rng.randf() * 0.2))
		trunk_cols.append(trunk_c.lerp(Color.WHITE, rng.randf() * 0.1))
		if kind != "palm" and kind != "rosette":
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
	elif kind == "rosette":
		canopy_mesh = _cyl(0.05, 6)
	_mm(s, canopy_mesh, canopies, canopy_cols, _vc())
	if not accents.is_empty():
		_mm(s, _sph(), accents, accent_cols, _vc(0.8))
	return s


# ---- terrain -----------------------------------------------------------

func _build_terrain() -> void:
	var rock := Color(0.52, 0.5, 0.47)
	var rock_d := Color(0.38, 0.37, 0.36)
	var rng := RandomNumberGenerator.new()
	# 56 U-shaped glacial valley: broad flat floor, steep parabolic
	# walls, truncated spurs, melt stream down the middle (NW).
	var s := _site_g(56, "u_valley", Vector2(-330, -470), 300.0)
	var xf: Array = []
	var cols: Array = []
	for i in 13:
		var t := float(i) / 12.0 - 0.5
		var wall_h := 3.0 + pow(absf(t) * 2.0, 2.2) * 15.0
		xf.append(_xf(Vector3(t * 62.0, wall_h * 0.5 - 1.2, 0),
			Vector3(6.4, wall_h, 58.0), Vector3(0, 0.35, t * -0.5)))
		cols.append(Color(0.46, 0.52, 0.38).lerp(
			Color(0.6, 0.58, 0.55), absf(t) * 1.6))
	_mm(s, _box(), xf, cols, _vc(), true)
	_one(s, _box(), Vector3(0, 0.32, 0), Vector3(2.6, 0.24, 56),
		_shader_mat(FLOW_SHADER, Color(0.6, 0.85, 0.9, 0.9),
			{"speed": 1.4, "density": 18.0}), Vector3(0, 0.35, 0))
	# 67 talus cave voids: boulder pile with dark void mouths between.
	s = _site_g(67, "talus_voids", Vector2(196, -150), 200.0)
	xf = _scatter(s, 30, 9.0, 67, 1.6, 3.6, 0.8, false, 0.85)
	_mm(s, _sph(), xf, _vary(rock, 30, 67), _vc(), true)
	xf = []
	cols = []
	for spec in [[-2.6, 1.0, 2.2], [2.8, 0.8, 1.6], [0.4, 2.0, -2.4]]:
		xf.append(_xf(Vector3(spec[0], spec[1], spec[2]),
			Vector3(2.4, 1.9, 0.5), Vector3(0.2, spec[0], 0)))
		cols.append(Color(0.05, 0.05, 0.06))
	_mm(s, _disc(12), xf, cols, _vc(1.0))
	_collide(s.position, 6.0)
	# 68 ice cave blue chamber at Eastwilds cave shoulder: blue arch,
	# icicles, glowing ice floor (winter-bright, always present).
	s = _site_g(68, "ice_cave", Vector2(492, 58), 200.0)
	_one(s, _sph(), Vector3(0, 2.6, -2.4), Vector3(11, 7.5, 6),
		_mat(Color(0.62, 0.82, 0.94, 0.92), 0.3), Vector3.ZERO, true)
	_one(s, _disc(16), Vector3(0, 2.3, 0.7), Vector3(6.4, 0.4, 4.6),
		_mat(Color(0.1, 0.32, 0.55), 0.25, 0.5), Vector3(PI * 0.5, 0, 0))
	xf = []
	cols = []
	rng.seed = 6801
	for i in 20:
		var lx := rng.randf_range(-3.0, 3.0)
		var h := rng.randf_range(0.8, 2.4)
		xf.append(_xf(Vector3(lx, 4.6 - h * 0.5, 0.9),
			Vector3(0.42, h, 0.42), Vector3(PI, 0, 0)))
		cols.append(Color(0.8, 0.93, 1.0, 0.95))
	_mm(s, _cyl(0.03, 6), xf, cols, _vc(0.2, 0.55))
	_one(s, _disc(16), Vector3(0, 0.14, 2.6), Vector3(7.5, 0.22, 6),
		_mat(Color(0.75, 0.9, 0.98, 0.95), 0.18))
	_collide(s.position + Vector3(0, 0, -2.4), 4.2)
	# 69 lava tube: dark basalt tube mouth, ropy flow floor, ember glow.
	s = _site_g(69, "lava_tube", Vector2(452, -392), 220.0)
	_one(s, _cyl(0.5, 14), Vector3(0, 2.2, 0), Vector3(9, 5.5, 16),
		_mat(Color(0.26, 0.24, 0.24)), Vector3(PI * 0.5, 0.4, 0), true)
	_one(s, _disc(16), Vector3(-2.9, 2.1, 5.4), Vector3(5.6, 0.4, 4.2),
		_mat(Color(0.08, 0.05, 0.04), 0.9, 0.35), Vector3(PI * 0.5, 0.4, 0))
	xf = []
	cols = []
	for i in 9:
		xf.append(_xf(Vector3(-3.4 + i * 0.85, 0.3 + sin(i * 1.9) * 0.14,
			6.8 + i * 0.9), Vector3(1.5, 0.5, 1.1),
			Vector3(0, 0.4 + sin(i * 2.2) * 0.5, 0)))
		cols.append(Color(0.2, 0.18, 0.18).lerp(
			Color(0.9, 0.4, 0.14), 0.22 if i % 3 == 0 else 0.0))
	_mm(s, _sph(), xf, cols, _vc(0.7, 0.3))
	_collide(s.position, 5.0)
	# 71 underground river passage: sunken channel vanishing under a
	# rock lintel, animated flow, stepping slabs.
	s = _site_g(71, "underground_river", Vector2(240, -196), 200.0)
	_one(s, _box(), Vector3(0, -0.5, 0), Vector3(4.4, 0.5, 30),
		_shader_mat(FLOW_SHADER, Color(0.35, 0.65, 0.8, 0.92),
			{"speed": 2.2, "density": 14.0}), Vector3(0, -0.3, 0))
	for side in [-1.0, 1.0]:
		_one(s, _box(), Vector3(side * 3.4, 0.7, 0), Vector3(2.6, 2.2, 30),
			_mat(rock_d), Vector3(0, -0.3, side * 0.1), true)
	_one(s, _box(), Vector3(2.2, 3.1, -9.5), Vector3(11, 2.0, 5.5),
		_mat(rock), Vector3(0.06, -0.3, 0.05), true)
	_one(s, _disc(14), Vector3(3.4, 1.6, -12.2), Vector3(4.6, 0.4, 3.4),
		_mat(Color(0.04, 0.06, 0.08)), Vector3(PI * 0.5, -0.3, 0))
	# 72 collapse doline skylight: rim ring, shaft walls, light pool,
	# rubble cone below the opening.
	s = _site_g(72, "doline_skylight", Vector2(-196, 128), 210.0)
	xf = []
	cols = []
	for i in 18:
		var a := TAU * float(i) / 18.0
		xf.append(_xf(Vector3(cos(a) * 7.4, 0.9, sin(a) * 7.4),
			Vector3(3.4, 2.6, 2.6), Vector3(0.25, -a, 0.18)))
		cols.append(rock.lerp(rock_d, 0.4))
	_mm(s, _box(), xf, cols, _vc(), true)
	_one(s, _cyl(0.32, 14), Vector3(0, 0.7, 0), Vector3(7.5, 2.2, 7.5),
		_mat(Color(0.55, 0.5, 0.44)), Vector3.ZERO, true)
	var shaft := _one(s, _cyl(0.55, 14), Vector3(0, 5.2, 0),
		Vector3(6.5, 9.0, 6.5), _unshaded(Color(1.0, 0.95, 0.8, 0.13)))
	_ctx_add("day", shaft)
	_collide(s.position, 7.8)
	# 74 guano mounds under the Emberfall cave mouth roost.
	s = _site_g(74, "guano_mounds", Vector2(158, -108), 160.0)
	xf = _scatter(s, 14, 6.5, 74, 1.2, 2.8, 0.25, false, 0.4)
	_mm(s, _sph(), xf, _vary(Color(0.78, 0.74, 0.66), 14, 74), _vc(1.0))
	_particles(s, Vector3(0, 3.6, 0), 16, Color(0.85, 0.82, 0.72, 0.5),
		0.16, Vector3(0.3, -0.7, 0.2), Vector3(0, -0.5, 0), 30.0, 2.4,
		Vector3(3.4, 0.6, 3.4))
	# 76 ventifacts: wind-faceted grooved stones aligned to wind.
	s = _site_g(76, "ventifacts", Vector2(612, 64), 200.0)
	xf = []
	cols = []
	rng.seed = 7601
	for i in 22:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 15.0
		var lx := cos(a) * r
		var lz := sin(a) * r
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		xf.append(_xf(Vector3(lx, wy + 0.55, lz),
			Vector3(rng.randf_range(1.4, 2.6), 1.15, 0.9),
			Vector3(0.12, 0.78 + rng.randf_range(-0.12, 0.12), 0.3)))
		cols.append(Color(0.66, 0.55, 0.44).lerp(
			Color(0.5, 0.4, 0.33), rng.randf()))
	_mm(s, _box(), xf, cols, _vc(0.65))
	# 77 desert pavement: tightly packed varnished stone mosaic.
	s = _site_g(77, "desert_pavement", Vector2(648, 150), 210.0)
	_one(s, _disc(24), Vector3(0, 0.07, 0), Vector3(40, 0.16, 32),
		_mat(Color(0.72, 0.58, 0.44)))
	xf = []
	cols = []
	rng.seed = 7701
	for i in 190:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		xf.append(_xf(Vector3(cos(a) * r * 18.0, 0.22, sin(a) * r * 14.0),
			Vector3.ONE * rng.randf_range(0.55, 1.15),
			Vector3(0, rng.randf() * TAU, 0)))
		cols.append(Color(0.42, 0.32, 0.26).lerp(
			Color(0.62, 0.48, 0.36), rng.randf()))
	_mm(s, _sph(), xf, cols, _vc(0.6))
	# 79 solifluction lobes: overlapping soil tongues creeping downhill
	# on the gate-hill tundra slope, stone fronts.
	s = _site_g(79, "solifluction", Vector2(-96, -168), 200.0)
	xf = []
	cols = []
	var fronts: Array = []
	var front_cols: Array = []
	for row in 4:
		for col in 3:
			var lx := (col - 1) * 7.5 + row * 1.6
			var lz := (row - 1.5) * 5.2
			var wy := _gy(s.position.x + lx, s.position.z + lz) \
				- s.position.y
			xf.append(_xf(Vector3(lx, wy + 0.32, lz),
				Vector3(6.8, 0.75, 4.6), Vector3(0.16, 0.3, 0)))
			cols.append(Color(0.42, 0.5, 0.34).lerp(
				Color(0.55, 0.52, 0.38), row * 0.2))
			for k in 6:
				fronts.append(_xf(Vector3(lx - 2.6 + k * 1.05,
					wy + 0.3, lz + 2.5), Vector3.ONE * 0.62))
				front_cols.append(rock)
	_mm(s, _sph(), xf, cols, _vc())
	_mm(s, _sph(), fronts, front_cols, _vc())
	# 80 pingos: ice-cored domes with summit cracks, north tundra.
	s = _site_g(80, "pingos", Vector2(-150, -556), 260.0)
	for spec in [[0.0, 0.0, 13.0, 5.5], [22.0, 8.0, 9.0, 3.8],
			[-19.0, 11.0, 7.0, 3.0]]:
		_one(s, _sph(), Vector3(spec[0], spec[3] * 0.32, spec[1]),
			Vector3(spec[2], spec[3], spec[2]),
			_mat(Color(0.88, 0.92, 0.95)), Vector3.ZERO, true)
		_collide(s.position + Vector3(spec[0], 0, spec[1]), spec[2] * 0.42)
	xf = []
	cols = []
	for i in 12:
		var a := TAU * float(i) / 12.0
		xf.append(_xf(Vector3(cos(a) * 2.6, 3.62, sin(a) * 2.6),
			Vector3(3.4, 0.14, 0.3), Vector3(0, -a, 0)))
		cols.append(Color(0.55, 0.72, 0.85))
	_mm(s, _box(), xf, cols, _vc(0.4))
	# 81 thermokarst thaw ponds: slumped polygonal ponds, tilted slabs.
	s = _site_g(81, "thermokarst", Vector2(-112, -592), 240.0)
	xf = []
	cols = []
	var slabs: Array = []
	var slab_cols: Array = []
	rng.seed = 8101
	for i in 9:
		var lx := rng.randf_range(-17, 17)
		var lz := rng.randf_range(-12, 12)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		xf.append(_xf(Vector3(lx, wy + 0.16, lz),
			Vector3(rng.randf_range(4.5, 8.0), 0.2,
				rng.randf_range(3.6, 6.0)), Vector3(0, rng.randf() * TAU, 0)))
		cols.append(Color(0.32, 0.55, 0.62, 0.92))
		slabs.append(_xf(Vector3(lx + 3.4, wy + 0.5, lz + 1.8),
			Vector3(3.2, 0.55, 2.4),
			Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, 0.3)))
		slab_cols.append(Color(0.9, 0.93, 0.95))
	_mm(s, _disc(10), xf, cols, _vc(0.2))
	_mm(s, _box(), slabs, slab_cols, _vc(0.5))
	# 82 wave-cut notch: undercut cliff base + shore platform, lake E.
	s = _site(82, "wave_notch", Vector3(186, -0.4, 302), 210.0)
	_one(s, _box(), Vector3(2.5, 3.4, 0), Vector3(6, 7.5, 34),
		_mat(Color(0.6, 0.55, 0.48)), Vector3(0, 0.22, 0), true)
	_one(s, _box(), Vector3(0.4, 1.15, 0), Vector3(3.4, 1.5, 34),
		_mat(Color(0.3, 0.28, 0.26)), Vector3(0, 0.22, 0))
	_one(s, _box(), Vector3(-2.8, 0.18, 0), Vector3(6.5, 0.4, 36),
		_mat(Color(0.66, 0.62, 0.54), 0.5), Vector3(0, 0.22, 0))
	_collide(s.position + Vector3(2.5, 0, 0), 7.0)
	# 83 raised beach terraces: stepped shingle benches above shore.
	s = _site_g(83, "raised_beach", Vector2(204, 386), 210.0)
	xf = []
	cols = []
	for i in 4:
		xf.append(_xf(Vector3(i * 3.6, 0.5 + i * 0.85, 0),
			Vector3(4.2, 1.0 + i * 0.5, 38.0 - i * 4.0),
			Vector3(0, 0.5, 0)))
		cols.append(Color(0.8, 0.74, 0.62).lerp(
			Color(0.58, 0.62, 0.42), i * 0.24))
	_mm(s, _box(), xf, cols, _vc(), true)
	_mm(s, _sph(), _scatter(s, 60, 15.0, 83, 0.35, 0.8, 0.9, true, 0.7),
		_vary(Color(0.68, 0.64, 0.58), 60, 83), _vc())
	# 84 river terrace staircases flanking the ford reach.
	s = _site(84, "river_terraces", Vector3(196, -0.6, -352), 230.0)
	xf = []
	cols = []
	for side in [-1.0, 1.0]:
		for i in 4:
			xf.append(_xf(Vector3(side * (7.0 + i * 4.4),
				0.6 + i * 1.15, 0), Vector3(4.8, 1.3 + i * 0.8, 46.0),
				Vector3(0, 0.12, 0)))
			cols.append(Color(0.55, 0.6, 0.4).lerp(
				Color(0.7, 0.62, 0.46), i * 0.22))
	_mm(s, _box(), xf, cols, _vc(), true)
	# 85 incised meander: deep S-bend channel cut into a bench.
	s = _site_g(85, "incised_meander", Vector2(300, -392), 240.0)
	xf = []
	cols = []
	var banks: Array = []
	var bank_cols: Array = []
	for i in 17:
		var t := float(i) / 16.0
		var lx := (t - 0.5) * 52.0
		var lz := sin(t * TAU * 1.15) * 9.0
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		xf.append(_xf(Vector3(lx, wy + 0.22, lz), Vector3(4.6, 0.26, 3.6),
			Vector3(0, -cos(t * TAU * 1.15) * 0.9, 0)))
		cols.append(Color(0.36, 0.62, 0.72, 0.92))
		for side in [-1.0, 1.0]:
			banks.append(_xf(Vector3(lx, wy + 1.1, lz + side * 3.6),
				Vector3(4.4, 2.6, 2.2), Vector3(0, 0, side * 0.24)))
			bank_cols.append(Color(0.62, 0.52, 0.4))
	_mm(s, _disc(12), xf, cols, _vc(0.2))
	_mm(s, _box(), banks, bank_cols, _vc(), true)
	# 87 yazoo backwater: still channel parallel to the river behind
	# its levee, reed fringe, mirror surface.
	s = _site(87, "yazoo", Vector3(104, -0.75, -306), 210.0)
	_one(s, _box(), Vector3(0, 0, 0), Vector3(46, 0.22, 4.6),
		_mat(Color(0.42, 0.66, 0.66, 0.9), 0.12), Vector3(0, 0.16, 0))
	_one(s, _box(), Vector3(0, 0.75, 4.4), Vector3(46, 1.6, 3.0),
		_mat(Color(0.5, 0.58, 0.38)), Vector3(0, 0.16, 0))
	_mm(s, _cyl(0.08, 6), _scatter(s, 70, 20.0, 87, 0.9, 1.5, 0.5, true),
		_vary(Color(0.36, 0.58, 0.3), 70, 87), _vc())
	# 88 braided bars: interlaced gravel bars + split channels.
	s = _site(88, "braided_bars", Vector3(428, -1.5, -330), 230.0)
	xf = []
	cols = []
	rng.seed = 8801
	for i in 14:
		var lx := rng.randf_range(-24, 24)
		var lz := rng.randf_range(-7, 7)
		xf.append(_xf(Vector3(lx, 0.32, lz),
			Vector3(rng.randf_range(6, 12), 0.75, rng.randf_range(2.4, 4.2)),
			Vector3(0, rng.randf_range(-0.35, 0.35), 0)))
		cols.append(Color(0.7, 0.66, 0.58).lerp(
			Color(0.55, 0.52, 0.46), rng.randf()))
	_mm(s, _sph(), xf, cols, _vc(0.55))
	for k in 3:
		_one(s, _box(), Vector3(0, 0.1, (k - 1) * 5.5),
			Vector3(56, 0.2, 2.6),
			_shader_mat(FLOW_SHADER, Color(0.55, 0.8, 0.88, 0.85),
				{"speed": 2.4, "density": 22.0}),
			Vector3(0, PI * 0.5 + (k - 1) * 0.07, 0))
	# 89 delta distributaries fanning into Mirror Lake inlet.
	s = _site(89, "delta", Vector3(96, -0.65, 404), 230.0)
	for k in 5:
		var ang := -0.65 + k * 0.32
		_one(s, _box(), Vector3(sin(ang) * 13.0, 0.08, -cos(ang) * 13.0),
			Vector3(2.4 - absf(k - 2) * 0.35, 0.2, 27),
			_shader_mat(FLOW_SHADER, Color(0.5, 0.78, 0.82, 0.88),
				{"speed": 1.5, "density": 12.0}), Vector3(0, ang, 0))
	_mm(s, _sph(), _scatter(s, 26, 17.0, 89, 1.4, 3.2, 0.18, true, 0.32),
		_vary(Color(0.62, 0.6, 0.46), 26, 89), _vc(0.7))
	# 91 caldera rim lake: ring ridge + crater lake disc, SE.
	s = _site_g(91, "caldera_lake", Vector2(500, -470), 320.0)
	xf = []
	cols = []
	for i in 22:
		var a := TAU * float(i) / 22.0
		xf.append(_xf(Vector3(cos(a) * 21.0, 3.4 + sin(i * 2.7) * 0.8,
			sin(a) * 21.0), Vector3(7.5, 7.5, 5.5), Vector3(0.18, -a, 0.12)))
		cols.append(Color(0.44, 0.38, 0.34).lerp(
			Color(0.6, 0.5, 0.42), 0.5 + 0.5 * sin(i * 1.7)))
	_mm(s, _box(), xf, cols, _vc(), true)
	_one(s, _disc(24), Vector3(0, 4.4, 0), Vector3(34, 0.3, 34),
		_mat(Color(0.3, 0.68, 0.72, 0.94), 0.12))
	_collide(s.position, 19.0)
	# 92 ash plain undulations: soft grey swells + ash drifts.
	s = _site_g(92, "ash_plain", Vector2(472, -428), 240.0)
	xf = _scatter(s, 20, 26.0, 92, 5.0, 11.0, 0.2, false, 0.24)
	_mm(s, _sph(), xf, _vary(Color(0.62, 0.6, 0.58), 20, 92, 0.08), _vc(1.0))
	# 93 obsidian flow ridges: black glassy pressure ridges.
	s = _site_g(93, "obsidian_flow", Vector2(410, -452), 230.0)
	xf = []
	cols = []
	rng.seed = 9301
	for i in 26:
		var t := float(i) / 25.0
		xf.append(_xf(Vector3((t - 0.5) * 44.0,
			0.7 + sin(t * 21.0) * 0.45, sin(t * 6.0) * 6.0),
			Vector3(2.6, rng.randf_range(1.2, 2.4), 4.6),
			Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * 0.8,
				rng.randf_range(-0.35, 0.35))))
		cols.append(Color(0.1, 0.1, 0.13).lerp(
			Color(0.24, 0.2, 0.28), rng.randf()))
	_mm(s, _box(), xf, cols, _vc(0.22))
	# 95 geyser cone mounds cluster (dry cones, mineral rims).
	s = _site(95, "geyser_cones", Vector3(42, 0.0, 392), 210.0)
	xf = []
	cols = []
	var rims: Array = []
	var rim_cols: Array = []
	for spec in [[0.0, 0.0, 6.5, 2.4], [11.0, 6.0, 4.6, 1.7],
			[-10.0, 8.0, 3.8, 1.4], [5.0, -9.0, 3.0, 1.1]]:
		xf.append(_xf(Vector3(spec[0], spec[3] * 0.5, spec[1]),
			Vector3(spec[2], spec[3], spec[2])))
		cols.append(Color(0.88, 0.84, 0.76))
		rims.append(_xf(Vector3(spec[0], spec[3] + 0.08, spec[1]),
			Vector3(spec[2] * 0.42, 0.22, spec[2] * 0.42)))
		rim_cols.append(Color(0.55, 0.82, 0.85, 0.92))
		_collide(s.position + Vector3(spec[0], 0, spec[1]), spec[2] * 0.45)
	_mm(s, _cyl(0.3, 12), xf, cols, _vc(), true)
	_mm(s, _disc(12), rims, rim_cols, _vc(0.25))
	# 96 mud volcano cones: grey mud cones, bubbling summit pools,
	# mudflow aprons.
	s = _site_g(96, "mud_volcanoes", Vector2(548, -330), 230.0)
	xf = []
	cols = []
	var pools: Array = []
	var pool_cols: Array = []
	for spec in [[0.0, 0.0, 8.0, 3.2], [14.0, 7.0, 5.6, 2.2],
			[-12.0, 9.0, 4.4, 1.7]]:
		xf.append(_xf(Vector3(spec[0], spec[3] * 0.5, spec[1]),
			Vector3(spec[2], spec[3], spec[2])))
		cols.append(Color(0.55, 0.52, 0.5))
		pools.append(_xf(Vector3(spec[0], spec[3] + 0.06, spec[1]),
			Vector3(spec[2] * 0.4, 0.2, spec[2] * 0.4)))
		pool_cols.append(Color(0.42, 0.4, 0.38, 0.95))
		_collide(s.position + Vector3(spec[0], 0, spec[1]), spec[2] * 0.45)
	_mm(s, _cyl(0.34, 12), xf, cols, _vc(0.55), true)
	var pool_mm := _mm(s, _disc(12), pools, pool_cols, _vc(0.3))
	_anim_add("pulse", pool_mm, 0.06)
	_mm(s, _disc(14), _scatter(s, 12, 16.0, 96, 3.0, 6.5, 0.08, false, 0.09),
		_vary(Color(0.5, 0.48, 0.45, 0.9), 12, 96), _vc(0.45))


# ---- ground materials ----------------------------------------------------

func _build_ground() -> void:
	# 159 black cotton soil flats: dark cracked clay plain, Wheatmere S.
	var s := _patch(159, "black_cotton", Vector2(268, 268), 30, 34.0,
		Color(0.24, 0.22, 0.2), 7.0, 0.95, 210.0, 0.92)
	var xf: Array = []
	var cols: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 15901
	for i in 44:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 28.0
		xf.append(_xf(Vector3(cos(a) * r, 0.3, sin(a) * r),
			Vector3(rng.randf_range(2.0, 4.6), 0.1, 0.24),
			Vector3(0, rng.randf() * TAU, 0)))
		cols.append(Color(0.12, 0.11, 0.1))
	_mm(s, _box(), xf, cols, _vc(1.0))
	# 161 peat hag banks: eroded peat haggs with bare faces, marsh W.
	s = _site_g(161, "peat_hags", Vector2(-238, 392), 200.0)
	xf = []
	cols = []
	rng.seed = 16101
	for i in 16:
		var lx := rng.randf_range(-18, 18)
		var lz := rng.randf_range(-12, 12)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		xf.append(_xf(Vector3(lx, wy + 0.85, lz),
			Vector3(rng.randf_range(3.4, 6.0), 1.8, 2.6),
			Vector3(0, rng.randf() * TAU, rng.randf_range(-0.12, 0.12))))
		cols.append(Color(0.3, 0.22, 0.16).lerp(
			Color(0.42, 0.5, 0.3), rng.randf() * 0.55))
	_mm(s, _box(), xf, cols, _vc(1.0), true)
	# 164 pink granite sand cove on the lake NE shore.
	_patch(164, "pink_sand", Vector2(182, 318), 22, 19.0,
		Color(0.94, 0.76, 0.7), 3.6, 0.8, 200.0, 0.9)
	# 168 loess dust blankets: pale silt drapes over east terraces.
	_patch(168, "loess", Vector2(492, 252), 28, 36.0,
		Color(0.85, 0.76, 0.58), 8.0, 1.0, 220.0, 0.8)
	# 169 ash grey soil near the cinder cone vents.
	_patch(169, "ash_soil", Vector2(452, -404), 26, 30.0,
		Color(0.58, 0.56, 0.54), 6.5, 1.0, 220.0, 0.88)
	# 170 breakable snow-ice crust: tilted crust plates on the gate
	# hill (winter + cold dawn), cracks between plates.
	s = _site_g(170, "ice_crust", Vector2(-46, -188), 200.0)
	xf = []
	cols = []
	rng.seed = 17001
	for gx in 7:
		for gz in 6:
			var lx := (gx - 3) * 3.1 + rng.randf_range(-0.5, 0.5)
			var lz := (gz - 2.5) * 3.1 + rng.randf_range(-0.5, 0.5)
			var wy := _gy(s.position.x + lx, s.position.z + lz) \
				- s.position.y
			xf.append(_xf(Vector3(lx, wy + 0.22, lz),
				Vector3(2.7, 0.22, 2.7),
				Vector3(rng.randf_range(-0.16, 0.16), rng.randf() * 0.5,
					rng.randf_range(-0.16, 0.16))))
			cols.append(Color(0.9, 0.95, 0.99).lerp(
				Color(0.72, 0.85, 0.94), rng.randf()))
	_mm(s, _box(), xf, cols, _vc(0.3))
	_ctx_add("cold", s)
	# 171 firn transition tint band below the snowline, Pinehollow.
	_patch(171, "firn_band", Vector2(-268, -322), 24, 30.0,
		Color(0.86, 0.9, 0.92), 7.5, 0.6, 230.0, 0.85)
	# 172 glacier debris cover: dirty ice with rock debris stripes.
	s = _site_g(172, "glacier_debris", Vector2(-300, -428), 260.0)
	_one(s, _box(), Vector3(0, 0.5, 0), Vector3(38, 1.6, 26),
		_mat(Color(0.78, 0.86, 0.9), 0.35), Vector3(0.1, 0.45, 0.06), true)
	xf = _scatter(s, 90, 17.0, 172, 0.5, 1.7, 1.5, true, 0.8)
	_mm(s, _sph(), xf, _vary(Color(0.45, 0.42, 0.4), 90, 172), _vc(0.8))
	xf = []
	cols = []
	for i in 5:
		xf.append(_xf(Vector3((i - 2) * 5.5, 1.45, 0), Vector3(1.6, 0.3, 24),
			Vector3(0.1, 0.45, 0)))
		cols.append(Color(0.4, 0.38, 0.36, 0.9))
	_mm(s, _box(), xf, cols, _vc(0.9))


# ---- water ---------------------------------------------------------------

func _build_water() -> void:
	var rng := RandomNumberGenerator.new()
	# 229 tidal mudflat channels: dendritic creeks in wet mud, lake S.
	var s := _site(229, "mudflat_channels", Vector3(150, -0.55, 424), 220.0)
	_one(s, _disc(24), Vector3(0, 0, 0), Vector3(52, 0.18, 34),
		_mat(Color(0.48, 0.4, 0.32), 0.45))
	for k in 6:
		var ang := -0.9 + k * 0.36
		_one(s, _box(), Vector3(sin(ang) * 11.0, 0.14, cos(ang) * 8.0),
			Vector3(1.5, 0.16, 24),
			_shader_mat(FLOW_SHADER, Color(0.55, 0.78, 0.85, 0.9),
				{"speed": 0.9, "density": 10.0}), Vector3(0, ang, 0))
	_mm(s, _sph(), _scatter(s, 40, 20.0, 229, 0.4, 1.0, 0.22, true, 0.5),
		_vary(Color(0.52, 0.44, 0.36), 40, 229), _vc(0.5))
	# 232 lake shore lap waves: small expanding lap arcs at the beach.
	s = _site(232, "lap_waves", Vector3(172, -0.5, 360), 200.0)
	for k in 4:
		var arc := Node3D.new()
		arc.position = Vector3(k * 1.8, 0, k * 2.6 - 4.0)
		s.add_child(arc)
		var xf: Array = []
		var cols: Array = []
		for i in 13:
			var a := lerpf(-1.1, 1.1, float(i) / 12.0)
			xf.append(_xf(Vector3(sin(a) * 7.0, 0, cos(a) * 3.2),
				Vector3(1.7, 0.09, 0.55), Vector3(0, -a, 0)))
			cols.append(Color(0.96, 0.99, 1.0, 0.85))
		_mm(arc, _disc(10), xf, cols, _vc(0.2))
		_anim_add("lap", arc, 1.0, 0.0, k * 1.57)
	# 237 snowmelt streamlets: spring threads off the gate hill.
	s = _site_g(237, "melt_streamlets", Vector2(-62, -176), 200.0)
	for k in 5:
		_one(s, _box(), Vector3((k - 2) * 4.6, 0.4 - absf(k - 2) * 0.2,
			(k % 2) * 5.0), Vector3(0.85, 0.16, 30),
			_shader_mat(FLOW_SHADER, Color(0.75, 0.92, 0.97, 0.9),
				{"speed": 2.8, "density": 16.0}),
			Vector3(0.22, 0.25 + (k - 2) * 0.09, 0))
	_ctx_add("spring_melt", s)
	# 239 mineral spring colour pools: turquoise/amber/rust terraces.
	s = _site(239, "mineral_pools", Vector3(88, 0.12, 376), 200.0)
	var pool_cols := [Color(0.35, 0.85, 0.82, 0.94),
		Color(0.95, 0.72, 0.3, 0.94), Color(0.85, 0.45, 0.25, 0.94),
		Color(0.55, 0.9, 0.6, 0.94), Color(0.4, 0.65, 0.95, 0.94)]
	var xf: Array = []
	var cols: Array = []
	for i in 5:
		var px := (i - 2) * 6.4
		var pz := sin(i * 1.8) * 4.0
		xf.append(_xf(Vector3(px, 0.3, pz), Vector3(6.2, 0.65, 5.4)))
		cols.append(Color(0.9, 0.86, 0.78))
		xf.append(_xf(Vector3(px, 0.68, pz), Vector3(5.2, 0.18, 4.5)))
		cols.append(pool_cols[i])
	_mm(s, _disc(16), xf, cols, _vc(0.2))
	_particles(s, Vector3(0, 1.2, 0), 26, Color(0.96, 0.97, 0.98, 0.35),
		0.85, Vector3(0.5, 1.3, 0.4), Vector3(0, 0.4, 0), 24.0, 2.8,
		Vector3(11.0, 0.5, 4.0))
	# 240 bog pool dark tea water in the south marsh.
	s = _site_g(240, "bog_pools", Vector2(-206, 366), 200.0)
	xf = []
	cols = []
	rng.seed = 24001
	for i in 8:
		var lx := rng.randf_range(-16, 16)
		var lz := rng.randf_range(-11, 11)
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		xf.append(_xf(Vector3(lx, wy + 0.14, lz),
			Vector3(rng.randf_range(4.5, 8.5), 0.18,
				rng.randf_range(3.5, 6.0)), Vector3(0, rng.randf() * TAU, 0)))
		cols.append(Color(0.24, 0.18, 0.1, 0.94))
	_mm(s, _disc(14), xf, cols, _vc(0.12))
	_mm(s, _sph(), _scatter(s, 50, 18.0, 240, 0.8, 1.7, 0.3, false, 0.45),
		_vary(Color(0.45, 0.52, 0.28), 50, 240), _vc(1.0))
	# 241 dew ponds: clay-lined hilltop ponds, west hills.
	s = _site_g(241, "dew_ponds", Vector2(-322, 108), 210.0)
	xf = []
	cols = []
	for spec in [[0.0, 0.0, 7.5], [13.0, 7.0, 5.0], [-11.0, 9.0, 4.2]]:
		var wy := _gy(s.position.x + spec[0], s.position.z + spec[1]) \
			- s.position.y
		xf.append(_xf(Vector3(spec[0], wy + 0.22, spec[1]),
			Vector3(spec[2] + 1.6, 0.55, spec[2] + 1.6)))
		cols.append(Color(0.55, 0.48, 0.38))
		xf.append(_xf(Vector3(spec[0], wy + 0.52, spec[1]),
			Vector3(spec[2], 0.18, spec[2])))
		cols.append(Color(0.45, 0.72, 0.82, 0.94))
	_mm(s, _disc(18), xf, cols, _vc(0.18))
	# 242 dew sparkle on grass at dawn: glinting droplet field, town.
	s = _site_g(242, "dew_sparkle", Vector2(36, 84), 150.0)
	xf = _scatter(s, 220, 17.0, 242, 0.12, 0.3, 0.42, false, 0.8)
	var dew := _mm(s, _sph(), xf, _vary(Color(0.9, 0.97, 1.0), 220, 242),
		_vc(0.1, 0.9))
	_anim_add("glow_pulse", dew, 1.0)
	_ctx_add("dawn", s)
	# 243 frost rime on shore rocks: white rime caps, lake west shore.
	s = _site(243, "rime_rocks", Vector3(64, -0.35, 340), 190.0)
	var rocks := _scatter(s, 20, 15.0, 243, 1.0, 2.6, 0.35, true, 0.8)
	_mm(s, _sph(), rocks, _vary(Color(0.5, 0.5, 0.48), 20, 243), _vc(0.6))
	xf = []
	for tr_v in rocks:
		var tr := tr_v as Transform3D
		xf.append(_xf(tr.origin + Vector3(-0.3, tr.basis.y.length() * 0.4, 0),
			Vector3(tr.basis.x.length() * 0.9, 0.4,
				tr.basis.z.length() * 0.9)))
	_mm(s, _sph(), xf, _vary(Color(0.96, 0.98, 1.0), xf.size(), 244),
		_vc(0.45))
	_ctx_add("cold", s)
	# 245 double waterfall tiers at Pinehollow Falls: two sheets,
	# mid ledge pool, plunge foam.
	s = _site(245, "double_falls", Vector3(-198, 0.5, -372), 230.0)
	_one(s, _box(), Vector3(0, 5.6, -3.4), Vector3(5.5, 6.5, 0.35),
		_shader_mat(FLOW_SHADER, Color(0.88, 0.96, 1.0, 0.85),
			{"speed": 3.2, "density": 8.0}), Vector3(0.1, 0.2, 0))
	_one(s, _disc(14), Vector3(0, 2.5, -2.2), Vector3(7.0, 0.35, 4.6),
		_mat(Color(0.55, 0.8, 0.85, 0.92), 0.2))
	_one(s, _box(), Vector3(0.6, 1.1, -0.4), Vector3(6.5, 3.4, 0.35),
		_shader_mat(FLOW_SHADER, Color(0.92, 0.98, 1.0, 0.9),
			{"speed": 3.8, "density": 8.0}), Vector3(0.14, 0.2, 0))
	_one(s, _disc(16), Vector3(0.8, -0.5, 1.6), Vector3(10, 0.25, 7),
		_mat(Color(0.94, 0.98, 1.0, 0.8), 0.3))
	_particles(s, Vector3(0.8, 0.2, 1.6), 34,
		Color(0.95, 0.98, 1.0, 0.5), 0.7, Vector3(0.4, 1.6, 0.8),
		Vector3(0, 0.3, 0), 34.0, 2.2, Vector3(3.6, 0.6, 2.2))
	# 246 horsetail falls: thin strands fanning over strata, east.
	s = _site(246, "horsetail_falls", Vector3(584, 0.5, -212), 230.0)
	xf = []
	cols = []
	for i in 9:
		var lx := (i - 4) * 0.95
		xf.append(_xf(Vector3(lx, 3.4, absf(i - 4) * 0.35),
			Vector3(0.5, 7.6 - absf(i - 4) * 0.55, 0.22),
			Vector3(0.16 + absf(i - 4) * 0.05, 0.5, (i - 4) * 0.06)))
		cols.append(Color(0.9, 0.97, 1.0, 0.8))
	_mm(s, _box(), xf, cols, _vc(0.2))
	_one(s, _box(), Vector3(0, 4.2, -2.6), Vector3(11, 9.5, 2.6),
		_mat(Color(0.62, 0.52, 0.42)), Vector3(0, 0.5, 0), true)
	_one(s, _disc(16), Vector3(0, -0.4, 2.4), Vector3(11, 0.25, 7),
		_mat(Color(0.6, 0.84, 0.88, 0.9), 0.2))
	# 248 beaver dam pond: stick dam arc, pond, lodge mound, gnawed
	# stumps on the Millbrook tributary.
	s = _site_g(248, "beaver_dam", Vector2(296, -214), 200.0)
	xf = []
	cols = []
	rng.seed = 24801
	for i in 46:
		var a := lerpf(-1.15, 1.15, float(i) / 45.0)
		xf.append(_xf(Vector3(sin(a) * 9.0, 0.55 + rng.randf() * 0.5,
			cos(a) * 4.6), Vector3(0.24, rng.randf_range(1.8, 3.0), 0.24),
			Vector3(rng.randf_range(-0.7, 0.7), rng.randf() * TAU,
				rng.randf_range(-0.7, 0.7))))
		cols.append(Color(0.42, 0.32, 0.22).lerp(
			Color(0.55, 0.44, 0.3), rng.randf()))
	_mm(s, _cyl(0.4, 6), xf, cols, _vc(1.0))
	_one(s, _disc(20), Vector3(0, 0.42, -6.5), Vector3(19, 0.22, 13),
		_mat(Color(0.42, 0.68, 0.72, 0.92), 0.15))
	_one(s, _sph(), Vector3(4.5, 0.9, -7.5), Vector3(4.6, 2.4, 4.6),
		_mat(Color(0.45, 0.36, 0.26)), Vector3.ZERO, true)
	xf = []
	cols = []
	for i in 7:
		xf.append(_xf(Vector3(rng.randf_range(-11, 11), 0.45,
			rng.randf_range(-13, -2)), Vector3(0.55, 0.95, 0.55),
			Vector3(0, 0, rng.randf_range(-0.14, 0.14))))
		cols.append(Color(0.85, 0.76, 0.6))
	_mm(s, _cyl(0.32, 7), xf, cols, _vc(0.9))
	# 250 irrigation canals: straight channels + sluice gates, fields.
	s = _site_g(250, "irrigation", Vector2(186, 158), 220.0)
	for k in 3:
		_one(s, _box(), Vector3((k - 1) * 13.0, 0.22, 0),
			Vector3(1.9, 0.3, 52),
			_shader_mat(FLOW_SHADER, Color(0.5, 0.78, 0.85, 0.9),
				{"speed": 1.6, "density": 20.0}), Vector3(0, 0.28, 0))
		for gz in [-16.0, 0.0, 16.0]:
			_one(s, _box(), Vector3((k - 1) * 13.0 + gz * -0.28, 0.85,
				gz), Vector3(2.6, 1.5, 0.4),
				_mat(Color(0.45, 0.34, 0.22)), Vector3(0, 0.28, 0))
	# 253 fish rise rings at dusk on Mirror Lake.
	s = _site(253, "fish_rings", Vector3(104, -0.42, 330), 210.0)
	for k in 6:
		var ring := Node3D.new()
		ring.position = Vector3((k % 3 - 1) * 13.0 + sin(k * 2.4) * 4.0, 0,
			int(k / 3.0) * 16.0 - 8.0)
		s.add_child(ring)
		var xf2: Array = []
		var cols2: Array = []
		for i in 16:
			var a := TAU * float(i) / 16.0
			xf2.append(_xf(Vector3(cos(a) * 1.5, 0, sin(a) * 1.5),
				Vector3(0.85, 0.07, 0.3), Vector3(0, -a, 0)))
			cols2.append(Color(0.95, 0.98, 1.0, 0.8))
		_mm(ring, _disc(8), xf2, cols2, _vc(0.2))
		_anim_add("ring_expand", ring, 1.0, 0.0, k * 1.13)
	_ctx_add("dusk", s)
	# 256 otter slide mud banks: polished chutes into the river.
	s = _site(256, "otter_slides", Vector3(236, -0.9, -330), 190.0)
	for k in 3:
		_one(s, _box(), Vector3(k * 5.0 - 5.0, 0.75, 0),
			Vector3(1.7, 0.24, 8.5), _mat(Color(0.4, 0.3, 0.22), 0.28),
			Vector3(0.42, 0.18 * (k - 1), 0))
		_one(s, _disc(12), Vector3(k * 5.0 - 5.0, -0.55, 5.2),
			Vector3(3.4, 0.16, 3.0),
			_mat(Color(0.55, 0.78, 0.85, 0.85), 0.2))
	_mm(s, _sph(), _scatter(s, 18, 10.0, 256, 0.5, 1.1, 0.5, true, 0.6),
		_vary(Color(0.48, 0.4, 0.3), 18, 256), _vc(0.6))


# ---- elements / weather --------------------------------------------------

func _cloud_puffs(parent: Node3D, specs: Array, base: Color) -> void:
	var xf: Array = []
	var cols: Array = []
	for spec in specs:
		xf.append(_xf(Vector3(spec[0], spec[1], spec[2]),
			Vector3(spec[3], spec[4], spec[3] * 0.72)))
		cols.append(base)
	_mm(parent, _sph(), xf, cols, _mat(Color(1, 1, 1, base.a), 1.0, 0.0,
		true))


func _build_elements() -> void:
	var rng := RandomNumberGenerator.new()
	# 280 sea fog rolling in off Mirror Lake: layered fog sheets
	# drifting shoreward (dawn + wet/storm context).
	var s := _site(280, "sea_fog", Vector3(120, 1.6, 392), 300.0)
	var fog_mat := _shader_mat(SOFT_SHADER, Color(0.94, 0.96, 0.98, 0.4))
	for k in 6:
		var sheet := _one(s, _quad(), Vector3(k * 14.0 - 35, k * 0.55,
			sin(k * 1.9) * 9.0), Vector3(38 - k * 3.0, 1, 20),
			fog_mat, Vector3(0, k * 0.5, 0))
		_anim_add("fog_roll", sheet, 2.2, 0.0, k * 1.4)
	_ctx_add("sea_fog", s, fog_mat, 0.4)
	# 281 radiation frost hollow fog: low mist pool in the sinkhole
	# hollow west of town, clear calm dawns only.
	s = _site_g(281, "frost_hollow_fog", Vector2(-118, 42), 200.0)
	var hf_mat := _shader_mat(SOFT_SHADER, Color(0.9, 0.94, 0.99, 0.42))
	for k in 4:
		var sheet2 := _one(s, _quad(), Vector3(k * 6.0 - 9, 0.7 + k * 0.4,
			sin(k * 2.3) * 5.0), Vector3(24 - k * 3.0, 1, 15),
			hf_mat, Vector3(0, k * 0.7, 0))
		_anim_add("mist_drift", sheet2, 1.2, 0.0, k * 1.1)
	_mm(s, _sph(), _scatter(s, 40, 14.0, 281, 0.5, 1.2, 0.3, false, 0.4),
		_vary(Color(0.94, 0.97, 1.0), 40, 281), _vc(0.5))
	_ctx_add("frost_fog", s, hf_mat, 0.42)
	# 283 cumulus towers building on summer afternoons.
	s = _site(283, "cumulus_towers", Vector3(260, 118, -260), 520.0)
	_cloud_puffs(s, [[0, 0, 0, 46, 17], [-16, 8, 4, 34, 15],
		[14, 11, -3, 30, 14], [0, 21, 0, 24, 13], [-6, 31, 2, 16, 10],
		[52, -4, 18, 36, 14], [58, 7, 14, 24, 12]],
		Color(0.99, 0.98, 0.97, 0.92))
	_anim_add("bob", s, 1.4, 0.0, 0.6)
	_ctx_add("afternoon", s)
	# 284 anvil thunderhead in storms: tower + spreading anvil + rain
	# shaft beneath.
	s = _site(284, "thunderhead", Vector3(-280, 126, -340), 560.0)
	_cloud_puffs(s, [[0, -16, 0, 52, 20], [-8, -2, 3, 42, 18],
		[4, 12, -2, 34, 16], [0, 24, 0, 74, 13], [26, 27, 4, 44, 11],
		[-28, 26, -4, 40, 11]], Color(0.62, 0.64, 0.72, 0.95))
	_one(s, _box(), Vector3(0, -52, 0), Vector3(38, 62, 22),
		_unshaded(Color(0.55, 0.62, 0.75, 0.2)))
	_anim_add("bob", s, 0.8, 0.0, 2.1)
	_ctx_add("storm", s)
	# 285 mammatus pouches under the storm cloud base.
	s = _site(285, "mammatus", Vector3(-240, 92, -300), 520.0)
	var xf: Array = []
	var cols: Array = []
	rng.seed = 28501
	for gx in 8:
		for gz in 5:
			xf.append(_xf(Vector3((gx - 3.5) * 11.0
				+ rng.randf_range(-2, 2), rng.randf_range(-2.5, 0.5),
				(gz - 2) * 10.0), Vector3(11.5, 7.5, 10.0)))
			cols.append(Color(0.7, 0.68, 0.76, 0.92).lerp(
				Color(0.85, 0.76, 0.74, 0.92), rng.randf()))
	_mm(s, _sph(), xf, cols, _mat(Color(1, 1, 1, 0.92), 1.0, 0.0, true))
	_anim_add("bob", s, 0.6, 0.0, 1.2)
	_ctx_add("storm", s)
	# 288 virga curtains: rain streaks evaporating aloft, dry east.
	s = _site(288, "virga", Vector3(520, 64, -140), 480.0)
	_cloud_puffs(s, [[0, 16, 0, 58, 13], [-22, 20, 6, 38, 11],
		[24, 19, -4, 36, 11]], Color(0.88, 0.88, 0.92, 0.9))
	xf = []
	cols = []
	rng.seed = 28801
	for i in 34:
		xf.append(_xf(Vector3(rng.randf_range(-30, 30),
			rng.randf_range(-16, 4), rng.randf_range(-12, 12)),
			Vector3(0.7, rng.randf_range(16, 30), 0.7),
			Vector3(0, 0, 0.14)))
		cols.append(Color(0.78, 0.84, 0.94, 0.34))
	_mm(s, _box(), xf, cols, _mat(Color(1, 1, 1, 0.34), 1.0, 0.0, true))
	_ctx_add("virga", s)
	# 291 sun dogs: paired bright spots + halo arc beside the sun
	# (positioned from time_of_day in set_context, cold clear days).
	s = _site(291, "sun_dogs", Vector3(300, 90, -300), 620.0)
	_sky_sites[291] = Vector3(0.75, 0.42, -0.55).normalized()
	for side in [-1.0, 1.0]:
		_one(s, _sph(), Vector3(side * 42.0, 0, 0), Vector3(17, 10, 4),
			_unshaded(Color(1.0, 0.82, 0.6, 0.75)))
		_one(s, _sph(), Vector3(side * 42.0, 0, 0), Vector3(8, 5, 3),
			_unshaded(Color(1.0, 0.95, 0.85, 0.95)))
	var halo := TorusMesh.new()
	halo.inner_radius = 40.0
	halo.outer_radius = 43.5
	halo.rings = 40
	halo.ring_segments = 8
	_one(s, halo, Vector3.ZERO, Vector3.ONE,
		_unshaded(Color(0.95, 0.9, 0.82, 0.4)))
	_ctx_add("sun_dog", s)
	# 292 crepuscular rays fanning through cloud gaps at dawn/dusk.
	s = _site(292, "crepuscular_rays", Vector3(-320, 70, -380), 620.0)
	_sky_sites[292] = Vector3(-0.68, 0.3, -0.62).normalized()
	for k in 7:
		var ang := (k - 3) * 0.3
		_one(s, _box(), Vector3(sin(ang) * 62.0, -cos(ang) * 26.0, 0),
			Vector3(11.0 - absf(k - 3) * 1.2, 92, 1.2),
			_unshaded(Color(1.0, 0.86, 0.62, 0.11)), Vector3(0, 0, ang))
	_ctx_add("golden", s)
	# 294 sandstorm wall approaching the east dry country.
	s = _site_g(294, "sandstorm_wall", Vector2(700, 210), 460.0)
	xf = []
	cols = []
	rng.seed = 29401
	for i in 46:
		var t := float(i) / 45.0
		xf.append(_xf(Vector3(sin(t * 9.0) * 8.0,
			14.0 + sin(t * 13.0) * 5.0 + rng.randf_range(-2.5, 2.5),
			(t - 0.5) * 150.0),
			Vector3(34, 34 - absf(t - 0.5) * 24.0, 17)))
		cols.append(Color(0.82, 0.64, 0.44, 0.42).lerp(
			Color(0.7, 0.5, 0.34, 0.42), rng.randf()))
	_mm(s, _sph(), xf, cols, _unshaded(Color(1, 1, 1, 0.42), true))
	_particles(s, Vector3(-8, 5, 0), 90, Color(0.85, 0.68, 0.48, 0.6),
		0.55, Vector3(-7.5, 1.2, 2.5), Vector3(0, -0.4, 0), 26.0, 2.6,
		Vector3(6.0, 6.0, 55.0))
	_anim_add("wall_advance", s, 6.0)
	_ctx_add("sandstorm", s)
	# 295 blowing-snow ground blizzard across the north tundra.
	s = _site_g(295, "ground_blizzard", Vector2(-130, -520), 300.0)
	_particles(s, Vector3(0, 1.6, 0), 150, Color(0.97, 0.98, 1.0, 0.75),
		0.5, Vector3(8.5, 0.7, 4.5), Vector3(0, -1.1, 0), 20.0, 2.8,
		Vector3(30.0, 1.6, 22.0))
	var drift_mat := _shader_mat(SOFT_SHADER, Color(0.96, 0.97, 1.0, 0.34))
	for k in 4:
		var sheet3 := _one(s, _quad(), Vector3(k * 13.0 - 20, 1.0 + k * 0.4,
			sin(k * 2.0) * 8.0), Vector3(34, 1, 17), drift_mat,
			Vector3(0, 0.5, 0))
		_anim_add("fog_roll", sheet3, 3.4, 0.0, k * 1.6)
	_ctx_add("blizzard", s, drift_mat, 0.34)
	# 300 leaf-litter wind rows banked along the forest edge fences.
	s = _site_g(300, "leaf_rows", Vector2(262, 252), 190.0)
	xf = []
	cols = []
	rng.seed = 30001
	for row in 4:
		for i in 26:
			var lx := (i - 12.5) * 1.9
			var lz := row * 6.5 + sin(i * 0.7 + row) * 1.3
			var wy := _gy(s.position.x + lx, s.position.z + lz) \
				- s.position.y
			xf.append(_xf(Vector3(lx, wy + 0.32, lz),
				Vector3(1.7, 0.42, 1.15), Vector3(0, 0.22, 0)))
			cols.append(Color(0.58, 0.36, 0.18).lerp(
				Color(0.74, 0.5, 0.22), rng.randf()))
	_mm(s, _sph(), xf, cols, _vc(1.0))
	_ctx_add("autumn", s)
	# 306 wildfire front + smoke on the far east scrub (hot dry summer
	# context only; distant, no gameplay fire).
	s = _site_g(306, "wildfire", Vector2(618, -262), 420.0)
	xf = []
	cols = []
	rng.seed = 30601
	for i in 40:
		var t := float(i) / 39.0
		xf.append(_xf(Vector3(sin(t * 7.0) * 6.0,
			rng.randf_range(1.2, 3.4), (t - 0.5) * 86.0),
			Vector3(rng.randf_range(2.6, 4.6), rng.randf_range(3.2, 6.4),
				3.2), Vector3(0, 0, rng.randf_range(-0.2, 0.2))))
		cols.append(Color(0.98, 0.48, 0.16).lerp(
			Color(0.98, 0.78, 0.28), rng.randf()))
	var flames := _mm(s, _cyl(0.05, 7), xf, cols, _vc(0.8, 1.5))
	_anim_add("glow_pulse", flames, 1.0, 0.0, 0.8)
	_particles(s, Vector3(3, 8, 0), 70, Color(0.4, 0.38, 0.4, 0.42),
		2.2, Vector3(3.2, 4.6, 1.8), Vector3(1.2, 0.8, 0.6), 22.0, 5.5,
		Vector3(5.0, 2.0, 38.0))
	_particles(s, Vector3(0, 3, 0), 60, Color(1.0, 0.62, 0.24, 0.85),
		0.34, Vector3(1.8, 3.4, 1.0), Vector3(0, 1.4, 0), 34.0, 2.2,
		Vector3(3.0, 1.6, 38.0))
	_one(s, _box(), Vector3(-9, 0.25, 0), Vector3(16, 0.4, 92),
		_mat(Color(0.16, 0.14, 0.13), 1.0))
	_ctx_add("wildfire", s)


# ---- vegetation ------------------------------------------------------------

func _build_vegetation() -> void:
	# 357 oak woodland lowland west of town.
	_grove(357, "oak_woodland", Vector2(-104, -34), 26, 30.0,
		Color(0.4, 0.32, 0.24), Color(0.3, 0.52, 0.26), "sphere", 7.5,
		Color(0.55, 0.42, 0.24, 1))
	# 360 alder along the Millbrook stream banks.
	_grove(360, "alder_stream", Vector2(330, -232), 20, 24.0,
		Color(0.46, 0.4, 0.34), Color(0.36, 0.58, 0.3), "sphere", 6.0)
	# 361 juniper scrub on dry east slopes, blue berries.
	_grove(361, "juniper_scrub", Vector2(486, 150), 30, 28.0,
		Color(0.42, 0.34, 0.28), Color(0.26, 0.46, 0.36), "cone", 3.2,
		Color(0.35, 0.45, 0.75, 1))
	# 364 palm cluster at the east oasis pool.
	var s := _grove(364, "palm_oasis", Vector2(586, 262), 13, 17.0,
		Color(0.55, 0.45, 0.34), Color(0.3, 0.62, 0.32), "palm", 8.5,
		Color(0.9, 0.62, 0.26, 1), 230.0)
	_one(s, _disc(18), Vector3(0, 0.3, 0), Vector3(17, 0.25, 13),
		_mat(Color(0.4, 0.75, 0.8, 0.94), 0.15))
	# 365 baobab silhouettes on the SE savanna.
	_grove(365, "baobabs", Vector2(470, 330), 7, 34.0,
		Color(0.62, 0.5, 0.42), Color(0.42, 0.58, 0.3), "baobab", 11.0,
		Color(0, 0, 0, 0), 300.0)
	# 366 acacia umbrella trees, east dry country.
	_grove(366, "acacias", Vector2(536, 330), 15, 36.0,
		Color(0.44, 0.34, 0.26), Color(0.48, 0.6, 0.3), "flat", 6.5,
		Color(0, 0, 0, 0), 280.0)
	# 368 agave rosettes on rocky terraces.
	_grove(368, "agave", Vector2(466, 206), 26, 24.0,
		Color(0.4, 0.55, 0.5), Color(0.42, 0.66, 0.58), "rosette", 1.7,
		Color(0.9, 0.85, 0.55, 1))
	# 370 gorse yellow scrub, west hills.
	_grove(370, "gorse", Vector2(-296, 226), 34, 28.0,
		Color(0.3, 0.42, 0.24), Color(0.28, 0.5, 0.26), "bush", 1.8,
		Color(0.98, 0.8, 0.18, 1))
	# 372 fern gullies in shaded forest hollows (sway shader fronds).
	s = _site_g(372, "fern_gully", Vector2(326, 272), 180.0)
	var xf := _scatter(s, 130, 19.0, 372, 0.9, 1.6, 0.42, false, 0.62)
	_mm(s, _cyl(0.05, 7), xf, _vary(Color(0.24, 0.52, 0.3), 130, 372, 0.16),
		_shader_mat(SWAY_SHADER, Color(1, 1, 1, 1), {"sway": 0.05}))
	# 374 sphagnum bog cushions: red-green moss hummocks, south marsh.
	s = _site_g(374, "sphagnum", Vector2(-222, 348), 190.0)
	xf = _scatter(s, 110, 21.0, 374, 1.1, 2.4, 0.3, false, 0.42)
	var cols: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 37401
	for i in 110:
		cols.append(Color(0.55, 0.62, 0.3).lerp(
			Color(0.72, 0.4, 0.3), rng.randf()))
	_mm(s, _sph(), xf, cols, _vc(1.0))
	# 375 cotton grass bog heads: white fluffy heads on thin stems.
	s = _site_g(375, "cotton_grass", Vector2(-196, 392), 190.0)
	var stems: Array = []
	var heads: Array = []
	rng.seed = 37501
	for i in 150:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 18.0
		var lx := cos(a) * r
		var lz := sin(a) * r
		var wy := _gy(s.position.x + lx, s.position.z + lz) - s.position.y
		var h := rng.randf_range(0.55, 0.95)
		stems.append(_xf(Vector3(lx, wy + h * 0.5, lz),
			Vector3(0.07, h, 0.07),
			Vector3(rng.randf_range(-0.14, 0.14), 0,
				rng.randf_range(-0.14, 0.14))))
		heads.append(_xf(Vector3(lx, wy + h + 0.14, lz),
			Vector3(0.34, 0.5, 0.34)))
	_mm(s, _cyl(0.4, 5), stems, _vary(Color(0.42, 0.55, 0.3), 150, 375),
		_vc())
	_mm(s, _sph(), heads, _vary(Color(0.98, 0.97, 0.94), 150, 376, 0.04),
		_vc(1.0))
	# 376 sundew bog plants: red rosettes with glistening tentacles.
	s = _site_g(376, "sundew", Vector2(-238, 372), 170.0)
	xf = _scatter(s, 90, 15.0, 376, 0.4, 0.75, 0.2, false, 0.35)
	_mm(s, _disc(9), xf, _vary(Color(0.78, 0.3, 0.28), 90, 376, 0.15),
		_vc(0.6, 0.3))
	xf = _scatter(s, 130, 15.0, 377, 0.1, 0.2, 0.42, false, 0.8)
	var drops := _mm(s, _sph(), xf,
		_vary(Color(0.95, 0.98, 1.0), 130, 377, 0.03), _vc(0.1, 0.8))
	_anim_add("glow_pulse", drops, 1.0, 0.0, 1.4)


# ---- sky / particles / sound ----------------------------------------------

func _build_sky() -> void:
	# 440 milky way band: dense star ribbon + soft glow core (night).
	var s := _site(440, "milky_way", Vector3(0, 190, -300), 700.0)
	_sky_sites[440] = Vector3(-0.25, 0.62, -0.74).normalized()
	var xf: Array = []
	var cols: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 44001
	for i in 420:
		var t := rng.randf_range(-1.0, 1.0)
		var spread := rng.randf_range(-1.0, 1.0)
		spread = spread * absf(spread) * 26.0
		xf.append(_xf(Vector3(t * 230.0, t * 62.0 + spread * 0.55,
			spread), Vector3.ONE * rng.randf_range(0.7, 2.1)))
		cols.append(Color(0.92, 0.94, 1.0).lerp(
			Color(0.75, 0.82, 1.0), rng.randf()))
	_mm(s, _sph(), xf, cols, _mat(Color(1, 1, 1, 1), 1.0, 1.3, true))
	for k in 5:
		_one(s, _sph(), Vector3((k - 2) * 78.0, (k - 2) * 21.0, 0),
			Vector3(88, 26, 8), _unshaded(Color(0.82, 0.86, 1.0, 0.1)),
			Vector3(0, 0, 0.26))
	_ctx_add("night", s)
	# 441 constellation patterns: bright stars joined by faint lines.
	s = _site(441, "constellations", Vector3(-260, 210, -260), 700.0)
	_sky_sites[441] = Vector3(-0.58, 0.6, -0.55).normalized()
	var patterns := [
		[Vector2(-70, 26), Vector2(-44, 8), Vector2(-18, 18),
			Vector2(4, -2), Vector2(30, 12), Vector2(56, -8),
			Vector2(80, 6)],
		[Vector2(-58, -52), Vector2(-30, -38), Vector2(-34, -66),
			Vector2(-6, -56), Vector2(16, -74), Vector2(38, -58)]]
	xf = []
	cols = []
	var lines: Array = []
	var line_cols: Array = []
	for pat in patterns:
		for i in pat.size():
			var p: Vector2 = pat[i]
			xf.append(_xf(Vector3(p.x, p.y, 0), Vector3.ONE * 3.4))
			cols.append(Color(0.96, 0.97, 1.0))
			if i > 0:
				var q: Vector2 = pat[i - 1]
				var mid := (p + q) * 0.5
				lines.append(_xf(Vector3(mid.x, mid.y, -1.0),
					Vector3(p.distance_to(q), 0.55, 0.55),
					Vector3(0, 0, atan2(p.y - q.y, p.x - q.x))))
				line_cols.append(Color(0.7, 0.8, 1.0, 0.5))
	_mm(s, _sph(), xf, cols, _mat(Color(1, 1, 1, 1), 1.0, 1.6, true))
	_mm(s, _box(), lines, line_cols, _mat(Color(1, 1, 1, 0.5), 1.0, 0.7,
		true))
	_ctx_add("night", s)
	# 443 planet evening star: brilliant point + cross glint at dusk.
	s = _site(443, "evening_star", Vector3(-330, 120, -220), 700.0)
	_sky_sites[443] = Vector3(-0.78, 0.3, -0.45).normalized()
	_one(s, _sph(), Vector3.ZERO, Vector3.ONE * 7.5,
		_unshaded(Color(1.0, 0.97, 0.9, 1.0)))
	_one(s, _box(), Vector3(0, 0, -1), Vector3(30, 1.4, 1.4),
		_unshaded(Color(1.0, 0.95, 0.85, 0.55)))
	_one(s, _box(), Vector3(0, 0, -1), Vector3(1.4, 30, 1.4),
		_unshaded(Color(1.0, 0.95, 0.85, 0.55)))
	_ctx_add("dusk", s)
	# 444 moon halo ice ring: follows the ElementsFx moon position
	# (same formula) in set_context; night + clear.
	s = _site(444, "moon_halo", Vector3(120, 180, -300), 700.0)
	var ring := TorusMesh.new()
	ring.inner_radius = 46.0
	ring.outer_radius = 49.5
	ring.rings = 44
	ring.ring_segments = 8
	_one(s, ring, Vector3.ZERO, Vector3.ONE,
		_unshaded(Color(0.88, 0.92, 1.0, 0.42)))
	_ctx_add("night", s)
	# 464 spore puffs drifting in the forest clearing.
	s = _site_g(464, "spore_puffs", Vector2(308, 330), 170.0)
	_particles(s, Vector3(0, 1.1, 0), 80, Color(0.92, 0.88, 0.72, 0.65),
		0.2, Vector3(0.7, 0.55, 0.5), Vector3(0, -0.06, 0), 42.0, 6.5,
		Vector3(15.0, 1.6, 13.0))
	_mm(s, _sph(), _scatter(s, 26, 13.0, 464, 0.5, 1.0, 0.35, false, 0.7),
		_vary(Color(0.85, 0.72, 0.55), 26, 464), _vc(0.85))
	# 465 seed fluff over the Wheatmere meadows (spring/summer).
	s = _site_g(465, "seed_fluff", Vector2(212, 96), 180.0)
	_particles(s, Vector3(0, 1.8, 0), 90, Color(0.99, 0.98, 0.94, 0.8),
		0.16, Vector3(1.5, 0.4, 1.0), Vector3(0, -0.1, 0), 40.0, 8.0,
		Vector3(20.0, 2.4, 16.0))
	_ctx_add("seed_season", s)


## Procedural bird audio: dawn chorus chirp loop / owl hoot loop.
## 16-bit mono WAV generated in code (no asset files).
func _bird_stream(kind: String) -> AudioStreamWAV:
	var rate := 22050
	var dur := 5.0 if kind == "chorus" else 6.0
	var frames := int(rate * dur)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 48901 if kind == "chorus" else 49001
	# Note schedule: [start_s, len_s, f0, f1, gain]
	var notes: Array = []
	if kind == "chorus":
		var t := 0.1
		while t < dur - 0.4:
			var base := rng.randf_range(2400.0, 4200.0)
			for k in rng.randi_range(2, 5):
				notes.append([t, rng.randf_range(0.07, 0.14), base,
					base * rng.randf_range(0.75, 1.35), 0.5])
				t += rng.randf_range(0.12, 0.2)
			t += rng.randf_range(0.25, 0.7)
	else:
		for start in [0.4, 1.5, 3.4, 4.5]:
			notes.append([start, 0.42, 392.0, 349.0, 0.85])
			notes.append([start + 0.55, 0.6, 392.0, 330.0, 0.95])
	for i in frames:
		var tt := float(i) / rate
		var v := 0.0
		for note in notes:
			var lt := tt - float(note[0])
			var ln := float(note[1])
			if lt >= 0.0 and lt < ln:
				var f := lerpf(float(note[2]), float(note[3]), lt / ln)
				var env := sin(PI * lt / ln)
				v += sin(TAU * f * lt) * env * env * float(note[4])
		var sample := int(clampf(v, -1.0, 1.0) * 12000.0)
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


func _build_sound() -> void:
	_build_sound_a()
	_build_sound_b()


func _build_sound_a() -> void:
	# 489 dawn chorus: perch trees + chorus player at the oak woodland
	# edge; volume driven by dawn factor + focus distance.
	var s := _site_g(489, "dawn_chorus", Vector2(-84, 18), 220.0)
	_grove_perch(s, 489)
	var player := AudioStreamPlayer3D.new()
	player.stream = _bird_stream("chorus")
	player.position = Vector3(0, 5.5, 0)
	player.unit_size = 14.0
	player.max_distance = 130.0
	player.volume_db = -60.0
	s.add_child(player)
	_audio["chorus"] = player


func _build_sound_b() -> void:
	# 490 owl hoots: dead perch snag + hoot player in the deep forest.
	var s := _site_g(490, "owl_woods", Vector2(338, 344), 220.0)
	_grove_perch(s, 490)
	var player := AudioStreamPlayer3D.new()
	player.stream = _bird_stream("owl")
	player.position = Vector3(0, 6.0, 0)
	player.unit_size = 16.0
	player.max_distance = 150.0
	player.volume_db = -60.0
	s.add_child(player)
	_audio["owl"] = player


func _grove_perch(site: Node3D, seed_off: int) -> void:
	var xf: Array = []
	var cols: Array = []
	var canopies: Array = []
	var canopy_cols: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 76000 + seed_off
	for i in 9:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 15.0
		var lx := cos(a) * r
		var lz := sin(a) * r
		var wy := _gy(site.position.x + lx, site.position.z + lz) \
			- site.position.y
		var h := rng.randf_range(5.5, 8.5)
		xf.append(_xf(Vector3(lx, wy + h * 0.5, lz),
			Vector3(0.55, h, 0.55), Vector3(0, 0, rng.randf_range(-0.07, 0.07))))
		cols.append(Color(0.4, 0.32, 0.24))
		canopies.append(_xf(Vector3(lx, wy + h * 0.92, lz),
			Vector3(h * 0.72, h * 0.5, h * 0.72)))
		canopy_cols.append(Color(0.28, 0.5, 0.28).lerp(
			Color(0.42, 0.6, 0.3), rng.randf()))
	_mm(site, _cyl(0.36, 7), xf, cols, _vc())
	_mm(site, _sph(), canopies, canopy_cols, _vc())
	# Visible birds: small bodies on branches (dawn) / owl silhouette.
	var birds: Array = []
	var bird_cols: Array = []
	for i in 7:
		var a := rng.randf() * TAU
		var bx := cos(a) * rng.randf_range(2, 9)
		var bz := sin(a) * rng.randf_range(2, 9)
		# Intentional perching, but on the branches: perch height is
		# terrain-relative like the trees above. A flat local Y buried
		# these birds in the hillside at the owl-woods site.
		var by := _gy(site.position.x + bx, site.position.z + bz) \
			- site.position.y + rng.randf_range(4.2, 6.8)
		birds.append(_xf(Vector3(bx, by, bz),
			Vector3(0.42, 0.36, 0.62), Vector3(-0.3, rng.randf() * TAU, 0)))
		bird_cols.append(Color(0.35, 0.3, 0.34) if seed_off == 490
			else Color(0.55, 0.42, 0.3).lerp(Color(0.4, 0.55, 0.75),
				rng.randf()))
	_mm(site, _sph(), birds, bird_cols, _vc(0.9))


# ---- build / context / animation -------------------------------------------

## Boot streaming: build_part() builds one category per call
## (main.gd deferred steps, parts in order 0..9);
## colliders return from the final part only. build() = all.
const BUILD_PARTS := 10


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
			_build_sky()
		7:
			_build_sound_a()  # bird-stream synthesis: split per site
		8:
			_build_sound_b()
		9:
			_built = true
			set_context(_ctx)
			return _colliders
	return []


## 2 Hz context from main. Factors gate conditional features honestly:
## sea/frost fog, storm clouds, virga, sun dogs, rays, sandstorm,
## blizzard, wildfire, dew/fish/evening-star at dawn/dusk, night sky,
## spring melt, autumn leaf rows, seed fluff, bird audio volumes.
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
	var dawn := clampf(1.0 - absf(tod - 0.27) / 0.1, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(tod - 0.73) / 0.1, 0.0, 1.0)
	var day := clampf(sin((tod - 0.25) * TAU) * 1.7 + 0.35, 0.0, 1.0)
	var night := clampf(1.0 - day * 2.2, 0.0, 1.0)
	var afternoon := clampf(1.0 - absf(tod - 0.62) / 0.14, 0.0, 1.0)
	var storm := 1.0 if state == "storm" else clampf(rain * 1.6 - 0.55,
		0.0, 1.0)
	var clear := clampf(1.0 - rain * 2.4, 0.0, 1.0)
	var winter := 1.0 if season == "winter" else 0.0
	var summer := 1.0 if season == "summer" else 0.0
	var cold := clampf(winter + dawn * 0.75 * clear
		+ (0.45 if season == "autumn" else 0.0), 0.0, 1.0)
	_factors = {
		"dawn": dawn, "dusk": dusk, "day": day, "night": night * clear,
		"afternoon": afternoon * summer * clear,
		"storm": storm, "cold": cold,
		"sea_fog": clampf(dawn * 0.85 + wet * 0.55 + storm * 0.3
			- rain * 0.4, 0.0, 1.0),
		"frost_fog": dawn * clear * clampf(cold + wet * 0.4, 0.0, 1.0),
		"virga": clampf(afternoon * 0.8 + storm * 0.5, 0.0, 1.0)
			* clampf(1.0 - rain * 2.0, 0.0, 1.0) * day,
		"sun_dog": day * clear * clampf(cold + 0.35, 0.0, 1.0),
		"golden": clampf(dawn + dusk, 0.0, 1.0) * clear,
		"sandstorm": summer * afternoon
			* clampf(float(_ctx.get("wind_exposure", 0.4)) * 1.5 - 0.25,
				0.0, 1.0) * clear,
		"blizzard": winter * clampf(storm + rain, 0.0, 1.0),
		"autumn": 1.0 if season == "autumn" else 0.0,
		"wildfire": summer * afternoon * clear
			* clampf(1.0 - wet * 1.6, 0.0, 1.0),
		"spring_melt": clampf((1.0 if season == "spring" else 0.0)
			+ winter * day * 0.6, 0.0, 1.0),
		"seed_season": (1.0 if season in ["spring", "summer"] else 0.0)
			* day,
	}
	for kind in _factors:
		var f := float(_factors[kind])
		for raw_node in _ctx_nodes.get(kind, []):
			if not is_instance_valid(raw_node):
				continue
			(raw_node as Node3D).visible = f > 0.04
		for entry in _ctx_mats.get(kind, []):
			var m: Material = entry[0]
			var base_alpha := float(entry[1])
			if m is ShaderMaterial:
				var c: Color = (m as ShaderMaterial) \
					.get_shader_parameter("tint")
				c.a = base_alpha * clampf(f * 1.5, 0.0, 1.0)
				(m as ShaderMaterial).set_shader_parameter("tint", c)
	# Sky sites ride with the focus so they read as sky, not terrain.
	for reg in _sky_sites:
		var site: Node3D = _sites.get(reg, null)
		if site:
			site.position = _focus + (_sky_sites[reg] as Vector3) * 340.0
			if is_inside_tree():
				site.look_at(_focus + Vector3(0, 2, 0), Vector3.UP)
	# Moon halo tracks the ElementsFx moon (same orbit formula).
	var halo_site: Node3D = _sites.get(444, null)
	if halo_site:
		var moon_ang := (tod - 0.25) * TAU + PI
		var moon_dir := Vector3(cos(moon_ang) * 0.8, sin(moon_ang) * 0.62,
			-0.85).normalized()
		halo_site.position = _focus + moon_dir * 355.0
		if is_inside_tree() and moon_dir.y > -0.05:
			halo_site.look_at(_focus + Vector3(0, 2, 0), Vector3.UP)
		halo_site.visible = night > 0.25 and moon_dir.y > -0.02 \
			and clear > 0.3
	# Bird audio: dawn chorus at dawn, owl at night; distance-faded.
	_set_audio("chorus", clampf(dawn + day * 0.25, 0.0, 1.0) * clear)
	_set_audio("owl", night * clear)


func _set_audio(kind: String, factor: float) -> void:
	var player: AudioStreamPlayer3D = _audio.get(kind, null)
	if not player:
		return
	var site := player.get_parent() as Node3D
	var dist := _focus.distance_to(site.position) if site else 999.0
	var near := clampf(1.0 - dist / 140.0, 0.0, 1.0)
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
			"pulse", "glow_pulse":
				var k := 1.0 + sin(_t * 2.2 + phase) * 0.07 * amp
				node.scale = (e["base_scale"] as Vector3) * k
			"lap":
				var cyc := fmod(_t * 0.45 + phase / TAU, 1.0)
				node.scale = Vector3.ONE * (0.72 + cyc * 0.55)
				node.position.y = sin(cyc * PI) * 0.12
			"ring_expand":
				var cyc2 := fmod(_t * 0.3 + phase / TAU, 1.0)
				node.scale = Vector3.ONE * (0.35 + cyc2 * 2.1)
				node.visible = cyc2 < 0.92
			"fog_roll":
				node.position.x = (e["base"] as Vector3).x \
					+ sin(_t * 0.07 + phase) * amp * 3.2
				node.position.z = (e["base"] as Vector3).z \
					+ cos(_t * 0.05 + phase) * amp * 1.6
			"mist_drift":
				node.position.x = (e["base"] as Vector3).x \
					+ sin(_t * 0.1 + phase) * amp * 1.8
			"bob":
				node.position.y = (e["base"] as Vector3).y \
					+ sin(_t * 0.16 + phase) * amp
			"wall_advance":
				node.position.x = (e["base"] as Vector3).x \
					- (0.5 + 0.5 * sin(_t * 0.045)) * amp * 2.2
