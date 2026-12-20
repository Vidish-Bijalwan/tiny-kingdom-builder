extends RefCounted
## ReelRocks — chunky stylized low-poly boulders + stepped mesa cliffs
## matching the reference reel (20 Dec 2026): large flat facets, white /
## pale-lavender tops melting into periwinkle then cobalt-blue bases, one
## bold diagonal white streak, soft marbling, sparse thin cracks, grass
## tufts hugging every base. Compatibility-safe, build-time only, no
## per-frame code, no textures (one shared shader, vertex-colour facets).
##
##   const ReelRocks = preload("res://scripts/reel_rocks.gd")
##   colliders.append(ReelRocks.boulder(self, pos, Vector3(3,2.4,3), 0.7, 5))
##   colliders.append_array(ReelRocks.cluster(self, centre, 7, 9.0, 421, hfn))
##   colliders.append(ReelRocks.mesa(self, pos, Vector3(16,11,14), 0.4, 9, hfn))
##   colliders.append_array(ReelRocks.scatter(self, Vector3.ZERO, 80, 40, 13, avoid, hfn))
##
## Meshes are unit height (y 0..1, xz radius ~0.55) so the shader gradient
## is scale-free; instance scale gives real metres. 6 boulder variants +
## 3 mesa variants are cached; scatter/cluster grass is one MultiMesh.

const TOP := Color(0.97, 0.98, 1.00)
const PALE := Color(0.82, 0.88, 1.00)
const PERI := Color(0.48, 0.60, 0.94)
const COBALT := Color(0.16, 0.28, 0.66)
const DEEP := Color(0.10, 0.18, 0.48)

const SHADER := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 lp;
varying vec3 ln;
varying vec4 vc;
void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	vc = COLOR;
}
void fragment() {
	float h = clamp(lp.y, 0.0, 1.0);
	vec3 col = mix(vec3(0.10, 0.18, 0.48), vec3(0.16, 0.28, 0.66),
		smoothstep(0.0, 0.30, h));
	col = mix(col, vec3(0.48, 0.60, 0.94), smoothstep(0.26, 0.58, h));
	col = mix(col, vec3(0.82, 0.88, 1.00), smoothstep(0.54, 0.84, h));
	col = mix(col, vec3(0.97, 0.98, 1.00), smoothstep(0.82, 1.0, h));
	// Up-facing facets go pale/white early (snowy reel tops + mesa ledges).
	float up = clamp(ln.y, 0.0, 1.0);
	col = mix(col, vec3(0.95, 0.97, 1.00),
		up * up * smoothstep(0.30, 0.85, h) * 0.80);
	// Soft marbling: broad lavender-white veins wandering through the blue.
	float m = sin(lp.x * 6.5 + lp.y * 10.0 + lp.z * 4.5
		+ sin(lp.z * 8.0 + lp.y * 5.0) * 1.8) * 0.5 + 0.5;
	float m2 = sin(lp.z * 9.0 - lp.y * 7.0 + sin(lp.x * 7.0) * 1.5) * 0.5 + 0.5;
	col = mix(col, col * vec3(1.06, 1.03, 1.10) + vec3(0.03, 0.02, 0.05),
		smoothstep(0.62, 0.95, m) * 0.55);
	col *= 0.95 + m2 * 0.08;
	// The signature diagonal white streak (plus one fainter echo).
	float d = lp.x * 0.85 + lp.y * 1.30 + lp.z * 0.35;
	float streak = smoothstep(0.17, 0.03, abs(d - 0.98));
	float echo = smoothstep(0.09, 0.02, abs(d - 0.58)) * 0.22;
	col = mix(col, vec3(0.99, 0.99, 1.00),
		clamp(streak + echo, 0.0, 1.0) * 0.88 * (1.0 - up * 0.45));
	// Sparse thin cracks, only where marbling peaks, mid-height band.
	float c1 = abs(sin(lp.x * 14.0 + lp.y * 8.0 + sin(lp.z * 11.0) * 2.2));
	float crack = smoothstep(0.05, 0.0, c1) * smoothstep(0.80, 0.94, m)
		* smoothstep(0.18, 0.35, h) * smoothstep(0.85, 0.65, h);
	col = mix(col, vec3(0.13, 0.20, 0.45), crack * 0.55);
	ALBEDO = col * vc.rgb;
	ROUGHNESS = 0.92;
	SPECULAR = 0.22;
}
"""

static var _mat: ShaderMaterial = null
static var _grass_mat: StandardMaterial3D = null
static var _grass_mesh: Mesh = null
static var _boulders: Array = []
static var _mesas: Array = []
static var _seq := 0


static func palette() -> Dictionary:
	return {"top": TOP, "pale": PALE, "peri": PERI,
		"cobalt": COBALT, "deep": DEEP}


static func material() -> ShaderMaterial:
	if _mat == null:
		var sh := Shader.new()
		sh.code = SHADER
		_mat = ShaderMaterial.new()
		_mat.shader = sh
	return _mat


# ------------------------------------------------------------- geometry --
static func _tri(st: Dictionary, a: Vector3, b: Vector3, c: Vector3,
		col: Color) -> void:
	_tri_c(st, a, b, c, col, col, col, Vector3.ZERO)


static func _tri_c(st: Dictionary, a: Vector3, b: Vector3, c: Vector3,
		ca: Color, cb: Color, cc: Color, n_override: Vector3) -> void:
	var n := n_override
	if n == Vector3.ZERO:
		n = (b - a).cross(c - a)
		if n.length_squared() < 0.0000001:
			return
		n = n.normalized()
	var vs: PackedVector3Array = st["v"]
	var ns: PackedVector3Array = st["n"]
	var uvs: PackedVector2Array = st["uv"]
	var cs: PackedColorArray = st["c"]
	for v in [a, b, c]:
		vs.append(v)
		ns.append(n)
		uvs.append(Vector2(v.x, v.y))
	for col in [ca, cb, cc]:
		cs.append(col)
	st["v"] = vs
	st["n"] = ns
	st["uv"] = uvs
	st["c"] = cs


static func _new_st() -> Dictionary:
	return {"v": PackedVector3Array(), "n": PackedVector3Array(),
		"uv": PackedVector2Array(), "c": PackedColorArray()}


static func _commit(st: Dictionary, mat: Material) -> Mesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = st["v"]
	arrays[Mesh.ARRAY_NORMAL] = st["n"]
	arrays[Mesh.ARRAY_TEX_UV] = st["uv"]
	arrays[Mesh.ARRAY_COLOR] = st["c"]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, mat)
	return mesh


static func _facet(rng: RandomNumberGenerator, lo: float, hi: float) -> Color:
	var g := rng.randf_range(lo, hi)
	return Color(g, g * rng.randf_range(0.98, 1.01),
		g * rng.randf_range(0.99, 1.05))


## Chunky boulder: 6 irregular rings x 8 sides, flattened pale top,
## buried base. ~88 large flat facets, no smooth normals anywhere.
static func boulder_mesh(variant: int) -> Mesh:
	variant = absi(variant) % 6
	if _boulders.size() == 6:
		return _boulders[variant]
	_boulders.clear()
	for v in 6:
		var rng := RandomNumberGenerator.new()
		rng.seed = 9100 + v * 137
		var sides := 8
		var profile := [[-0.10, 0.50], [0.05, 0.56], [0.32, 0.54],
			[0.56, 0.46], [0.78, 0.35], [0.93, 0.22]]
		var rings: Array = []
		for r in profile.size():
			var ring: Array = []
			var off := rng.randf_range(-0.10, 0.10)
			var cx := rng.randf_range(-0.05, 0.05)
			var cz := rng.randf_range(-0.05, 0.05)
			for s in sides:
				var a := TAU * float(s) / float(sides) + off \
					+ rng.randf_range(-0.07, 0.07)
				var rad: float = profile[r][1] \
					* rng.randf_range(0.86, 1.14)
				ring.append(Vector3(cx + cos(a) * rad,
					float(profile[r][0]) + rng.randf_range(-0.02, 0.02),
					cz + sin(a) * rad))
			rings.append(ring)
		var st := _new_st()
		for r in rings.size() - 1:
			for s in sides:
				var s2 := (s + 1) % sides
				var a: Vector3 = rings[r][s]
				var b: Vector3 = rings[r][s2]
				var c: Vector3 = rings[r + 1][s2]
				var d: Vector3 = rings[r + 1][s]
				_tri(st, a, d, b, _facet(rng, 0.86, 1.02))
				_tri(st, b, d, c, _facet(rng, 0.86, 1.02))
		var top := Vector3(rng.randf_range(-0.04, 0.04), 1.0,
			rng.randf_range(-0.04, 0.04))
		var last: Array = rings[rings.size() - 1]
		for s in sides:
			_tri(st, last[s], top, last[(s + 1) % sides],
				_facet(rng, 0.98, 1.05))
		_boulders.append(_commit(st, material()))
	return _boulders[variant]


## Stepped mesa: 4 shrinking irregular-prism tiers, pale ledge rings
## between tiers, flat white top. Same shader = same reel gradient.
static func mesa_mesh(variant: int) -> Mesh:
	variant = absi(variant) % 3
	if _mesas.size() == 3:
		return _mesas[variant]
	_mesas.clear()
	for v in 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7300 + v * 211
		var sides := 9
		var tiers := [[0.0, 0.36, 0.58], [0.36, 0.60, 0.50],
			[0.60, 0.82, 0.42], [0.82, 1.0, 0.335]]
		var st := _new_st()
		var prev_top: Array = []
		for t in tiers.size():
			var y0: float = tiers[t][0]
			var y1: float = tiers[t][1]
			var rad: float = tiers[t][2]
			var cx := rng.randf_range(-0.03, 0.03) * float(t)
			var cz := rng.randf_range(-0.03, 0.03) * float(t)
			var off := rng.randf_range(-0.08, 0.08)
			var bot: Array = []
			var top_ring: Array = []
			for s in sides:
				var a := TAU * float(s) / float(sides) + off \
					+ rng.randf_range(-0.05, 0.05)
				var jr := rng.randf_range(0.84, 1.16)
				bot.append(Vector3(cx + cos(a) * rad * jr, y0,
					cz + sin(a) * rad * jr))
				top_ring.append(Vector3(cx + cos(a) * rad * jr * 0.93,
					y1, cz + sin(a) * rad * jr * 0.93))
			for s in sides:
				var s2 := (s + 1) % sides
				_tri(st, bot[s], top_ring[s], bot[s2],
					_facet(rng, 0.84, 1.0))
				_tri(st, bot[s2], top_ring[s], top_ring[s2],
					_facet(rng, 0.84, 1.0))
			if not prev_top.is_empty():
				for s in sides:  # pale ledge annulus
					var s2 := (s + 1) % sides
					_tri(st, prev_top[s], bot[s], prev_top[s2],
						_facet(rng, 0.99, 1.06))
					_tri(st, prev_top[s2], bot[s], bot[s2],
						_facet(rng, 0.99, 1.06))
			prev_top = top_ring
		var centre := Vector3(0, 1.0, 0)
		for s in sides:
			_tri(st, prev_top[s], centre, prev_top[(s + 1) % sides],
				_facet(rng, 0.99, 1.06))
		_mesas.append(_commit(st, material()))
	return _mesas[variant]


## Grass tuft: 7 tapered blades fanned out, dark root -> bright tip,
## up-normals so it lights soft like the reel's painterly grass.
static func grass_mesh() -> Mesh:
	if _grass_mesh != null:
		return _grass_mesh
	var rng := RandomNumberGenerator.new()
	rng.seed = 515
	var st := _new_st()
	var root := Color(0.10, 0.30, 0.08)
	var tip := Color(0.42, 0.68, 0.20)
	for i in 7:
		var a := TAU * float(i) / 7.0 + rng.randf_range(-0.2, 0.2)
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a)) * 0.045
		var lean := rng.randf_range(0.10, 0.24)
		var h := rng.randf_range(0.34, 0.52)
		var base := dir * rng.randf_range(0.0, 0.05)
		_tri_c(st, base - side, base + side,
			base + dir * lean + Vector3(0, h, 0),
			root, root, tip, Vector3.UP)
	if _grass_mat == null:
		_grass_mat = StandardMaterial3D.new()
		_grass_mat.vertex_color_use_as_albedo = true
		_grass_mat.roughness = 0.95
		_grass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_grass_mesh = _commit(st, _grass_mat)
	return _grass_mesh


static func face_count(mesh: Mesh) -> int:
	var arrays := mesh.surface_get_arrays(0)
	return (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3


# ------------------------------------------------------------- placing --
static func _ground_y(pos: Vector3, height_fn: Callable) -> float:
	if height_fn.is_valid():
		return float(height_fn.call(pos.x, pos.z))
	return pos.y


static func _instance(parent: Node, mesh: Mesh, pos: Vector3,
		size: Vector3, rot_y: float, node_name: String) -> MeshInstance3D:
	_seq += 1
	var mi := MeshInstance3D.new()
	mi.name = node_name + str(_seq)
	mi.mesh = mesh
	mi.position = pos
	mi.scale = size
	mi.rotation.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


static func _grass_xf(rng: RandomNumberGenerator, centre: Vector3,
		radius: float, count: int, height_fn: Callable,
		out: Array) -> void:
	for i in count:
		var a := rng.randf() * TAU
		var r := radius * rng.randf_range(0.82, 1.18)
		var p := centre + Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = _ground_y(p, height_fn) - 0.02
		var s := rng.randf_range(0.7, 1.35)
		var basis := Basis(Vector3.UP, rng.randf() * TAU) \
			.scaled(Vector3(s, s * rng.randf_range(0.85, 1.3), s))
		out.append(Transform3D(basis, p))


static func _grass_mm(parent: Node, xfs: Array) -> MultiMeshInstance3D:
	if xfs.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = grass_mesh()
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	_seq += 1
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "ReelRockGrass" + str(_seq)
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi


## One hero boulder + grass ring. size = full metres (w, h, d).
static func boulder(parent: Node, pos: Vector3, size: Vector3,
		rot_y: float = 0.0, seed_v: int = 1,
		height_fn: Callable = Callable()) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var ground := _ground_y(pos, height_fn)
	var at := Vector3(pos.x, ground - size.y * 0.05, pos.z)
	_instance(parent, boulder_mesh(seed_v), at, size, rot_y, "ReelBoulder")
	var xfs: Array = []
	_grass_xf(rng, Vector3(pos.x, ground, pos.z),
		maxf(size.x, size.z) * 0.55, 26, height_fn, xfs)
	_grass_mm(parent, xfs)
	return {"pos": Vector3(pos.x, ground, pos.z),
		"radius": maxf(size.x, size.z) * 0.44,
		"top": ground + size.y * 0.95}


## Stepped mesa cliff + base grass + sparse tufts on the white top rim.
static func mesa(parent: Node, pos: Vector3, size: Vector3,
		rot_y: float = 0.0, seed_v: int = 1,
		height_fn: Callable = Callable()) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 31 + 7
	var ground := _ground_y(pos, height_fn)
	var at := Vector3(pos.x, ground - size.y * 0.03, pos.z)
	_instance(parent, mesa_mesh(seed_v), at, size, rot_y, "ReelMesa")
	var xfs: Array = []
	_grass_xf(rng, Vector3(pos.x, ground, pos.z),
		maxf(size.x, size.z) * 0.58, 70, height_fn, xfs)
	for i in 10:  # top-rim tufts (local top radius ~0.31 of size)
		var a := rng.randf() * TAU
		var p := Vector3(pos.x + cos(a) * size.x * 0.27,
			ground + size.y * 0.955, pos.z + sin(a) * size.z * 0.27)
		var s := rng.randf_range(0.6, 1.0)
		xfs.append(Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), p))
	_grass_mm(parent, xfs)
	return {"pos": Vector3(pos.x, ground, pos.z),
		"radius": maxf(size.x, size.z) * 0.50,
		"top": ground + size.y * 0.97}


## Reel composition: one hero boulder, satellites shrinking outward,
## pebbles between, one shared grass MultiMesh. Returns colliders.
static func cluster(parent: Node, centre: Vector3, count: int = 7,
		radius: float = 9.0, seed_v: int = 421,
		height_fn: Callable = Callable()) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var colliders: Array = []
	var xfs: Array = []
	var root := Node3D.new()
	root.name = "ReelRockCluster"
	parent.add_child(root)
	for i in maxi(1, count):
		var t := float(i) / float(maxi(1, count))
		var a := rng.randf() * TAU
		var dist := 0.0 if i == 0 else radius * rng.randf_range(0.35, 1.0)
		var p := centre + Vector3(cos(a) * dist, 0, sin(a) * dist)
		var w := lerpf(4.6, 1.1, t) * rng.randf_range(0.85, 1.2)
		var size := Vector3(w, w * rng.randf_range(0.62, 0.85),
			w * rng.randf_range(0.8, 1.05))
		var ground := _ground_y(p, height_fn)
		_instance(root, boulder_mesh(seed_v + i),
			Vector3(p.x, ground - size.y * 0.05, p.z), size,
			rng.randf() * TAU, "ReelBoulder")
		_grass_xf(rng, Vector3(p.x, ground, p.z), w * 0.55,
			22 if i == 0 else 12, height_fn, xfs)
		colliders.append({"pos": Vector3(p.x, ground, p.z),
			"radius": w * 0.44, "top": ground + size.y * 0.95})
	_grass_mm(root, xfs)
	return colliders


## Wide scatter via MultiMesh (one draw per variant + one grass draw).
## avoid = Array of Rect2 (world XZ). Colliders only for big rocks.
static func scatter(parent: Node, centre: Vector3, radius: float,
		count: int, seed_v: int, avoid: Array = [],
		height_fn: Callable = Callable()) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var per: Dictionary = {}
	var xfs: Array = []
	var colliders: Array = []
	var placed := 0
	var guard := 0
	while placed < count and guard < count * 12:
		guard += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius
		var p := centre + Vector3(cos(a) * r, 0, sin(a) * r)
		var blocked := false
		for rect in avoid:
			if rect is Rect2 and (rect as Rect2).has_point(Vector2(p.x, p.z)):
				blocked = true
				break
		if blocked:
			continue
		placed += 1
		var w := rng.randf_range(0.9, 3.4)
		if rng.randf() < 0.14:
			w = rng.randf_range(3.4, 5.2)  # occasional hero
		var size := Vector3(w, w * rng.randf_range(0.6, 0.85),
			w * rng.randf_range(0.8, 1.05))
		var ground := _ground_y(p, height_fn)
		var variant := rng.randi_range(0, 5)
		if not per.has(variant):
			per[variant] = []
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(size)
		(per[variant] as Array).append(Transform3D(basis,
			Vector3(p.x, ground - size.y * 0.05, p.z)))
		_grass_xf(rng, Vector3(p.x, ground, p.z), w * 0.55, 10,
			height_fn, xfs)
		colliders.append({"pos": Vector3(p.x, ground, p.z),
			"radius": w * 0.44, "top": ground + size.y * 0.95})
	for variant in per:
		var list: Array = per[variant]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = boulder_mesh(int(variant))
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "ReelBoulders%d" % int(variant)
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		parent.add_child(mmi)
	_grass_mm(parent, xfs)
	return colliders
