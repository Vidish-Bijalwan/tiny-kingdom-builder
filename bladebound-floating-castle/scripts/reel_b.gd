extends RefCounted
## ReelB — vegetation / light / props detail batch (20 Dec 2026).
## Poisson-disk scatter, fake volumetric god-ray cones, contact-AO discs,
## hemisphere GI-bounce fill. Compatibility-safe, no per-frame code,
## no lambdas / WorkerThreadPool. All scatter is build-time only.
##
##   const ReelB = preload("res://scripts/reel_b.gd")
##   var pts := ReelB.poisson_disc(centre, radius, 1.6, 320, rng, avoid)
##   ReelB.god_rays(self, anchors, Vector3(0.45, -1.0, 0.25))
##   ReelB.contact_ao(self, [Vector3(...)], [1.4])

static var _ray_mat: ShaderMaterial = null
static var _ao_mat: ShaderMaterial = null
static var _ao_mesh: Mesh = null
static var _ray_mesh: Mesh = null

# ---------------------------------------------------------- Poisson disk --
## Bridson Poisson-disk sampling in a disc: blue-noise points, every pair
## >= min_dist apart (no clumps, no visible grid, no stamped copies).
## avoid: Array of Rect2 (world XZ) and/or {"pos": Vector3, "radius": f}.
## Returns Array[Vector3] at centre.y, at most max_count points.
static func poisson_disc(centre: Vector3, radius: float, min_dist: float,
		max_count: int, rng: RandomNumberGenerator,
		avoid: Array = []) -> Array:
	var pts: Array = []
	if radius <= 0.0 or min_dist <= 0.0 or max_count <= 0:
		return pts
	var cell := min_dist / sqrt(2.0)
	var grid: Dictionary = {}
	var active: Array = []
	var tries := 0
	while pts.is_empty() and tries < 64:
		tries += 1
		var a0 := rng.randf() * TAU
		var r0 := sqrt(rng.randf()) * radius
		var p0 := centre + Vector3(cos(a0) * r0, 0, sin(a0) * r0)
		if not _avoided(p0, avoid):
			_poisson_add(pts, active, grid, p0, centre, cell)
	while not active.is_empty() and pts.size() < max_count:
		var idx := rng.randi_range(0, active.size() - 1)
		var base: Vector3 = active[idx]
		var found := false
		for k in 24:
			var a := rng.randf() * TAU
			var r := min_dist * rng.randf_range(1.0, 2.0)
			var p := base + Vector3(cos(a) * r, 0, sin(a) * r)
			if Vector2(p.x - centre.x, p.z - centre.z).length() > radius:
				continue
			if _avoided(p, avoid):
				continue
			if _poisson_clear(p, pts, grid, centre, cell, min_dist):
				_poisson_add(pts, active, grid, p, centre, cell)
				found = true
				break
		if not found:
			active.remove_at(idx)
	return pts


static func _poisson_add(pts: Array, active: Array, grid: Dictionary,
		p: Vector3, centre: Vector3, cell: float) -> void:
	grid[_cell_key(p, centre, cell)] = pts.size()
	pts.append(p)
	active.append(p)


static func _cell_key(p: Vector3, centre: Vector3, cell: float) -> Vector2i:
	return Vector2i(int(floor((p.x - centre.x) / cell)),
		int(floor((p.z - centre.z) / cell)))


static func _poisson_clear(p: Vector3, pts: Array, grid: Dictionary,
		centre: Vector3, cell: float, min_dist: float) -> bool:
	var c := _cell_key(p, centre, cell)
	var md2 := min_dist * min_dist
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var key := c + Vector2i(dx, dy)
			if grid.has(key):
				var q: Vector3 = pts[int(grid[key])]
				if Vector2(p.x - q.x, p.z - q.z).length_squared() < md2:
					return false
	return true


static func _avoided(pos: Vector3, avoid: Array) -> bool:
	for a in avoid:
		if a is Rect2:
			if (a as Rect2).has_point(Vector2(pos.x, pos.z)):
				return true
		elif a is Dictionary:
			var d: Dictionary = a
			var c: Vector3 = d.get("pos", Vector3.ZERO)
			var r: float = d.get("radius", 4.0)
			if Vector2(pos.x - c.x, pos.z - c.z).length() < r:
				return true
	return false

# ------------------------------------------------------------- god rays --
## Fake volumetric light shafts: additive slanted cones through canopy.
## One MultiMesh draw, depth-write off, fresnel+height fade in shader so
## edges never read as solid geometry. anchors = canopy-gap points
## (top of each shaft); sun_dir = direction light travels (downward).
static func god_rays(parent: Node, anchors: Array, sun_dir: Vector3,
		seed_v: int = 717) -> MultiMeshInstance3D:
	if anchors.is_empty():
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var dir := sun_dir.normalized()
	var up := -dir
	var side := up.cross(Vector3.FORWARD)
	if side.length_squared() < 0.001:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	var fwd := side.cross(up).normalized()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _god_ray_mesh()
	mm.instance_count = anchors.size()
	for i in anchors.size():
		var top: Vector3 = anchors[i]
		var length := rng.randf_range(11.0, 17.0)
		var width := rng.randf_range(1.6, 3.4)
		var centre := top + dir * (length * 0.5)
		var basis := Basis(side, up, fwd).scaled(
			Vector3(width, length, width))
		mm.set_instance_transform(i, Transform3D(basis, centre))
		mm.set_instance_color(i,
			Color(1.0, 0.90, 0.68, rng.randf_range(0.35, 1.0)))
	var inst := MultiMeshInstance3D.new()
	inst.name = "ReelB_GodRays"
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.visibility_range_end = 150.0
	inst.visibility_range_end_margin = 20.0
	parent.add_child(inst)
	return inst


static func _god_ray_mesh() -> Mesh:
	if _ray_mesh:
		return _ray_mesh
	var cone := CylinderMesh.new()
	cone.top_radius = 0.32
	cone.bottom_radius = 1.0
	cone.height = 1.0
	cone.radial_segments = 10
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	cone.material = _god_ray_material()
	_ray_mesh = cone
	return _ray_mesh


static func _god_ray_material() -> ShaderMaterial:
	if _ray_mat:
		return _ray_mat
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
varying vec4 v_col;
varying vec2 v_uv;
void vertex() { v_col = COLOR; v_uv = UV; }
void fragment() {
	float ends = sin(v_uv.y * 3.14159);
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float body = pow(1.0 - facing, 2.4);
	float a = ends * ends * body * 0.075 * v_col.a;
	ALBEDO = v_col.rgb;
	ALPHA = a;
}
"""
	_ray_mat = ShaderMaterial.new()
	_ray_mat.shader = sh
	_ray_mat.render_priority = 2
	return _ray_mat

# ----------------------------------------------------------- contact AO --
## Baked-look contact shadow discs (tree/prop bases, log undersides):
## radial-gradient alpha, one MultiMesh draw, no shadow-map cost.
static func contact_ao(parent: Node, positions: Array, radii: Array,
		strength: float = 0.42) -> MultiMeshInstance3D:
	var n := mini(positions.size(), radii.size())
	if n <= 0:
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _contact_ao_mesh()
	mm.instance_count = n
	for i in n:
		var p: Vector3 = positions[i]
		var r := float(radii[i])
		mm.set_instance_transform(i, Transform3D(
			Basis.IDENTITY.scaled(Vector3(r, 1.0, r)),
			p + Vector3(0, 0.03, 0)))
		mm.set_instance_color(i, Color(0.05, 0.07, 0.04, strength))
	var inst := MultiMeshInstance3D.new()
	inst.name = "ReelB_ContactAO"
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.visibility_range_end = 130.0
	inst.visibility_range_end_margin = 16.0
	parent.add_child(inst)
	return inst


static func _contact_ao_mesh() -> Mesh:
	if _ao_mesh:
		return _ao_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 14
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		var p0 := Vector3(cos(a0), 0, sin(a0))
		var p1 := Vector3(cos(a1), 0, sin(a1))
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.5, 0.5))
		st.add_vertex(Vector3.ZERO)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(p0.x * 0.5 + 0.5, p0.z * 0.5 + 0.5))
		st.add_vertex(p0)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(p1.x * 0.5 + 0.5, p1.z * 0.5 + 0.5))
		st.add_vertex(p1)
	var mesh := st.commit()
	mesh.surface_set_material(0, _contact_ao_material())
	_ao_mesh = mesh
	return _ao_mesh


static func _contact_ao_material() -> ShaderMaterial:
	if _ao_mat:
		return _ao_mat
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
varying vec4 v_col;
varying vec2 v_uv;
void vertex() { v_col = COLOR; v_uv = UV; }
void fragment() {
	float d = length(v_uv - vec2(0.5)) * 2.0;
	float a = pow(clamp(1.0 - d, 0.0, 1.0), 1.7) * v_col.a;
	ALBEDO = v_col.rgb;
	ALPHA = a;
}
"""
	_ao_mat = ShaderMaterial.new()
	_ao_mat.shader = sh
	_ao_mat.render_priority = 1
	return _ao_mat

# ------------------------------------------------- hemisphere GI bounce --
## Fake GI: shadowless ground-bounce fill from below-opposite the sun
## (warm green bounce off grass/earth); cool sky hemisphere ambient is
## set on the Environment in WorldVisuals.apply_environment.
static func hemisphere_bounce(parent: Node) -> DirectionalLight3D:
	var fill := DirectionalLight3D.new()
	fill.name = "ReelB_HemisphereBounce"
	fill.light_color = Color(0.55, 0.72, 0.42)
	fill.light_energy = 0.16
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(58.0, 145.0, 0.0)
	fill.set_meta("reel_b_bounce", true)
	parent.add_child(fill)
	return fill

# ------------------------------------------- edge-wear planks / ropes --
## Plank walkway + rope fence dressing: wood texture carries baked edge
## wear / AO cracks (WorldVisuals._paint_wood); per-plank yaw/tilt/tint
## jitter + pale worn rope (twisted-strand UV stretch) so no two repeat.
## Materials passed in to avoid a preload cycle with world_visuals.
static func plank_rope_dressing(parent: Node, wood_mat: Material,
		rope_mat: Material, start: Vector3, end: Vector3,
		seed_v: int = 919) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	if wood_mat is StandardMaterial3D:
		wood_mat = (wood_mat as StandardMaterial3D).duplicate()
		(wood_mat as StandardMaterial3D).vertex_color_use_as_albedo = true
	var dir := (end - start)
	dir.y = 0.0
	var length := dir.length()
	dir = dir.normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	var yaw := atan2(dir.x, dir.z)
	# Planks: one MultiMesh, each plank jittered.
	var plank := BoxMesh.new()
	plank.size = Vector3(1.7, 0.09, 0.42)
	plank.material = wood_mat
	var n := int(length / 0.52)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = plank
	mm.instance_count = n
	for i in n:
		var p := start + dir * (float(i) * 0.52 + 0.26) \
			+ side * rng.randf_range(-0.05, 0.05)
		p.y = start.y + 0.06 + rng.randf_range(-0.012, 0.012)
		var b := Basis(Vector3.UP, yaw + rng.randf_range(-0.03, 0.03)) \
			* Basis(Vector3.RIGHT, rng.randf_range(-0.02, 0.02))
		mm.set_instance_transform(i, Transform3D(b, p))
		var v := rng.randf_range(0.78, 1.12)
		mm.set_instance_color(i, Color(v, v * rng.randf_range(0.92, 1.0),
			v * rng.randf_range(0.85, 0.98)))
	var inst := MultiMeshInstance3D.new()
	inst.name = "ReelB_PlankWalkway"
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	# Posts + sagging rope spans beside the walkway.
	var post := CylinderMesh.new()
	post.top_radius = 0.055
	post.bottom_radius = 0.07
	post.height = 0.95
	post.radial_segments = 7
	post.material = wood_mat
	var posts: Array = []
	var step := 2.6
	var np := int(length / step) + 1
	var pmm := MultiMesh.new()
	pmm.transform_format = MultiMesh.TRANSFORM_3D
	pmm.use_colors = true
	pmm.mesh = post
	pmm.instance_count = np
	for i in np:
		var p := start + dir * (float(i) * step) + side * 1.05
		p.y = start.y + 0.47
		posts.append(p + Vector3(0, 0.42, 0))
		var tilt := Basis(Vector3.RIGHT, rng.randf_range(-0.05, 0.05)) \
			* Basis(Vector3.BACK, rng.randf_range(-0.05, 0.05))
		pmm.set_instance_transform(i, Transform3D(tilt, p))
		var v2 := rng.randf_range(0.7, 1.05)
		pmm.set_instance_color(i, Color(v2, v2 * 0.94, v2 * 0.88))
	var pinst := MultiMeshInstance3D.new()
	pinst.name = "ReelB_RopePosts"
	pinst.multimesh = pmm
	parent.add_child(pinst)
	# Rope: 3 sagging segments per span, one MultiMesh of unit cylinders.
	var rope := CylinderMesh.new()
	rope.top_radius = 0.028
	rope.bottom_radius = 0.028
	rope.height = 1.0
	rope.radial_segments = 6
	rope.material = rope_mat
	var segs: Array = []
	for i in posts.size() - 1:
		var a: Vector3 = posts[i]
		var b2: Vector3 = posts[i + 1]
		var prev := a
		for k in range(1, 4):
			var f := float(k) / 3.0
			var p := a.lerp(b2, f)
			p.y -= sin(f * PI) * 0.16  # catenary-ish sag
			segs.append([prev, p])
			prev = p
	var rmm := MultiMesh.new()
	rmm.transform_format = MultiMesh.TRANSFORM_3D
	rmm.mesh = rope
	rmm.instance_count = segs.size()
	for i in segs.size():
		var a: Vector3 = segs[i][0]
		var b2: Vector3 = segs[i][1]
		var mid := (a + b2) * 0.5
		var d := (b2 - a)
		var basis := Basis.looking_at(d.normalized(), Vector3.UP) \
			* Basis(Vector3.RIGHT, PI / 2.0)
		rmm.set_instance_transform(i, Transform3D(
			basis.scaled(Vector3(1.0, d.length(), 1.0)), mid))
	var rinst := MultiMeshInstance3D.new()
	rinst.name = "ReelB_Ropes"
	rinst.multimesh = rmm
	rinst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(rinst)
	# Contact AO under posts.
	var ao_p: Array = []
	var ao_r: Array = []
	for p in posts:
		ao_p.append(Vector3(p.x, start.y, p.z))
		ao_r.append(0.42)
	contact_ao(parent, ao_p, ao_r, 0.36)
