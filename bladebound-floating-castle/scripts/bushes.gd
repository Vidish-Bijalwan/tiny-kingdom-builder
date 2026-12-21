extends RefCounted
## Bushes — layered fern bushes for Bladebound (20 Dec 2026).
## Three frond layers (low drooping skirt / mid fan / upright crown),
## every frond a curved spine with paired tapered leaflets. Bright
## lime-green tops, teal undersides (FRONT_FACING in one shared
## shader), gentle wind sway, dark core mound so no hollow see-through,
## soft blob shadow disc under every bush (reads at any sun angle).
## Variants: 0 plain fern · 1 pink flowers · 2 yellow flowers ·
## 3 mixed pink+yellow. Flowers baked into the variant mesh (surface 1).
## Compatibility-safe, build-time only, no textures, no per-frame code.
## Ferns are soft: no colliders, walk-through dressing.
##
##   const Bushes = preload("res://scripts/bushes.gd")
##   Bushes.bush(self, pos, 1.4, 0.7, 5, 1, height_fn)      # pink, 1.4 m
##   Bushes.cluster(self, centre, 9, 7.0, 421, height_fn)
##   Bushes.scatter(self, Vector3.ZERO, 80, 70, 13, avoid, height_fn)
##
## Unit bush ~1 m tall, ~1.6 m wide; instance scale gives real size.
## 4 variant meshes cached; scatter = one MultiMesh per variant + one
## blob-shadow MultiMesh.

const ROOT_GREEN := Color(0.08, 0.34, 0.12)
const MID_GREEN := Color(0.12, 0.48, 0.16)
const TIP_LIME := Color(0.36, 0.74, 0.22)
const TEAL_DEEP := Color(0.06, 0.46, 0.41)
const TEAL_LIT := Color(0.10, 0.64, 0.53)
const PINK := Color(0.98, 0.45, 0.68)
const PINK_DEEP := Color(0.88, 0.24, 0.50)
const YELLOW := Color(1.00, 0.80, 0.16)
const YELLOW_DEEP := Color(0.95, 0.58, 0.08)
const FLOWER_CORE := Color(1.00, 0.95, 0.75)
const BLOB := Color(0.02, 0.07, 0.03, 0.50)

const SHADER := """
shader_type spatial;
render_mode diffuse_burley, specular_disabled, cull_disabled;
varying vec4 vc;
varying float ly;
void vertex() {
	vc = COLOR;
	ly = VERTEX.y;
	// Gentle wind: crown sways, skirt barely moves. Phase from the
	// instance origin so neighbours never sway in lockstep.
	float w = clamp(VERTEX.y * 1.3, 0.0, 1.0);
	float ph = MODEL_MATRIX[3].x * 0.7 + MODEL_MATRIX[3].z * 1.1;
	VERTEX.x += sin(TIME * 1.7 + ph + VERTEX.z * 2.2) * 0.022 * w;
	VERTEX.z += cos(TIME * 1.35 + ph + VERTEX.x * 2.0) * 0.016 * w;
}
void fragment() {
	vec3 col = vc.rgb;
	if (!FRONT_FACING) {
		// Teal underside: deep in the skirt, lit teal at the crown.
		col = mix(vec3(0.06, 0.46, 0.41), vec3(0.10, 0.64, 0.53),
			clamp(ly, 0.0, 1.0));
	}
	ALBEDO = col;
	ROUGHNESS = 0.92;
}
"""

static var _mat: ShaderMaterial = null
static var _flower_mat: StandardMaterial3D = null
static var _blob_mat: ShaderMaterial = null
static var _blob_mesh: Mesh = null
static var _bushes: Array = []
static var _seq := 0


static func palette() -> Dictionary:
	return {"root": ROOT_GREEN, "mid": MID_GREEN, "tip": TIP_LIME,
		"teal_deep": TEAL_DEEP, "teal_lit": TEAL_LIT, "pink": PINK,
		"yellow": YELLOW, "blob": BLOB}


static func material() -> ShaderMaterial:
	if _mat == null:
		var sh := Shader.new()
		sh.code = SHADER
		_mat = ShaderMaterial.new()
		_mat.shader = sh
	return _mat


static func flower_material() -> StandardMaterial3D:
	if _flower_mat == null:
		_flower_mat = StandardMaterial3D.new()
		_flower_mat.vertex_color_use_as_albedo = true
		_flower_mat.roughness = 0.75
		_flower_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _flower_mat


static func blob_material() -> ShaderMaterial:
	if _blob_mat == null:
		var sh := Shader.new()
		sh.code = "shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() { ALBEDO = COLOR.rgb; ALPHA = COLOR.a; }
"
		_blob_mat = ShaderMaterial.new()
		_blob_mat.shader = sh
		_blob_mat.render_priority = 2
	return _blob_mat


# ------------------------------------------------------------- geometry --
static func _tri(st: Dictionary, a: Vector3, b: Vector3, c: Vector3,
		ca: Color, cb: Color, cc: Color, n: Vector3) -> void:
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


static func _arrays(st: Dictionary) -> Array:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = st["v"]
	arrays[Mesh.ARRAY_NORMAL] = st["n"]
	arrays[Mesh.ARRAY_TEX_UV] = st["uv"]
	arrays[Mesh.ARRAY_COLOR] = st["c"]
	return arrays


static func face_count(mesh: Mesh, surface: int = 0) -> int:
	if surface >= mesh.get_surface_count():
		return 0
	var arrays := mesh.surface_get_arrays(surface)
	return int((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3.0)


## One fern frond: broad arched leaf ribbon with serrated edges and a
## V-fold along the spine, so it reads as a solid lush leaf from every
## angle (top bright lime, underside teal via the shader).
static func _frond(st: Dictionary, rng: RandomNumberGenerator,
		angle: float, base_y: float, length: float, lift: float,
		droop: float, width: float, tint: Color) -> void:
	var dir := Vector3(cos(angle), 0, sin(angle))
	var side := Vector3(-sin(angle), 0, cos(angle))
	var segs := 8
	var spine: Array = []
	var left: Array = []
	var right: Array = []
	var cols: Array = []
	for i in segs + 1:
		var t := float(i) / float(segs)
		var y := base_y + sin(t * PI * 0.62) * lift - droop * t * t * t
		var c := dir * (length * t) + Vector3(0, y, 0)
		# Width profile: narrow root, broad middle, pointed tip;
		# alternating pinch = fern serration.
		var w := width * sin(PI * clampf(0.12 + t * 0.88, 0.0, 1.0))
		if i % 2 == 1 and i < segs:
			w *= 0.72
		var fold := w * 0.45
		spine.append(c)
		left.append(c + side * w + Vector3(0, -fold, 0))
		right.append(c - side * w + Vector3(0, -fold, 0))
		cols.append(ROOT_GREEN.lerp(MID_GREEN, clampf(t * 1.5, 0.0, 1.0))
			.lerp(TIP_LIME, clampf((t - 0.4) * 1.5, 0.0, 1.0)) * tint)
	var n_up := (Vector3.UP + dir * 0.45).normalized()
	for i in segs:
		var edge0: Color = (cols[i] as Color).lerp(TIP_LIME, 0.18)
		var edge1: Color = (cols[i + 1] as Color).lerp(TIP_LIME, 0.18)
		_tri(st, spine[i], left[i], spine[i + 1],
			cols[i], edge0, cols[i + 1], n_up)
		_tri(st, left[i], left[i + 1], spine[i + 1],
			edge0, edge1, cols[i + 1], n_up)
		_tri(st, spine[i], spine[i + 1], right[i],
			cols[i], cols[i + 1], edge0, n_up)
		_tri(st, right[i], spine[i + 1], right[i + 1],
			edge0, cols[i + 1], edge1, n_up)


## Dark core mound: hides the hollow centre, grounds the fronds.
static func _core(st: Dictionary, rng: RandomNumberGenerator) -> void:
	var sides := 10
	var profile := [[-0.04, 0.44], [0.14, 0.42], [0.32, 0.33],
		[0.46, 0.20]]
	var rings: Array = []
	for r in profile.size():
		var ring: Array = []
		for s in sides:
			var a := TAU * float(s) / float(sides) \
				+ rng.randf_range(-0.06, 0.06)
			var rad: float = float(profile[r][1]) \
				* rng.randf_range(0.9, 1.1)
			ring.append(Vector3(cos(a) * rad, float(profile[r][0]),
				sin(a) * rad))
		rings.append(ring)
	var dark := Color(0.04, 0.26, 0.16)
	var lite := Color(0.08, 0.42, 0.22)
	for r in rings.size() - 1:
		var base_col := dark.lerp(lite, float(r) / float(rings.size() - 1))
		for s in sides:
			var s2 := (s + 1) % sides
			var col := base_col * rng.randf_range(0.85, 1.18)
			var a: Vector3 = rings[r][s]
			var b: Vector3 = rings[r + 1][s]
			var c: Vector3 = rings[r][s2]
			var d: Vector3 = rings[r + 1][s2]
			_tri(st, a, b, c, col, col, col,
				(b - a).cross(c - a).normalized())
			_tri(st, c, b, d, col, col, col,
				(b - c).cross(d - c).normalized())
	var top := Vector3(0, 0.58, 0)
	var last: Array = rings[rings.size() - 1]
	for s in sides:
		_tri(st, last[s], top, last[(s + 1) % sides],
			lite, lite, lite, Vector3.UP)


## One blossom cluster: 5 chunky octahedron buds, pale tops, deep
## bases — reads as flowers from every angle in the low-poly style.
static func _bud(st: Dictionary, centre: Vector3, r: float,
		petal: Color, deep: Color) -> void:
	var top := centre + Vector3(0, r * 1.25, 0)
	var bot := centre + Vector3(0, -r * 0.9, 0)
	var ring: Array = []
	for k in 4:
		var a := TAU * float(k) / 4.0 + 0.4
		ring.append(centre + Vector3(cos(a) * r, 0, sin(a) * r))
	var apex_col := petal.lerp(FLOWER_CORE, 0.35)
	for k in 4:
		var k2 := (k + 1) % 4
		var a: Vector3 = ring[k]
		var b: Vector3 = ring[k2]
		_tri(st, a, b, top, petal, petal, apex_col,
			(b - a).cross(top - a).normalized())
		_tri(st, a, bot, b, deep, deep, deep,
			(bot - a).cross(b - a).normalized())


static func _flower(st: Dictionary, centre: Vector3, n: Vector3,
		size: float, petal: Color, deep: Color,
		rng: RandomNumberGenerator) -> void:
	_bud(st, centre + n * size * 0.3, size * 0.62, petal, deep)
	for k in 4:
		var a := rng.randf() * TAU
		var off := Vector3(cos(a), rng.randf_range(-0.25, 0.3),
			sin(a)) * size * 0.95
		_bud(st, centre + off, size * rng.randf_range(0.38, 0.52),
			petal, deep)


## Variant bush mesh. 0 plain · 1 pink · 2 yellow · 3 mixed.
static func bush_mesh(variant: int) -> Mesh:
	variant = absi(variant) % 4
	if _bushes.size() == 4:
		return _bushes[variant]
	_bushes.clear()
	for var_i in 4:
		var rng := RandomNumberGenerator.new()
		rng.seed = 4200 + var_i * 317
		var st := _new_st()
		_core(st, rng)
		# layer: [count, base_y, length, lift, droop, leaflet width]
		var layers := [
			[12, 0.06, 0.96, 0.27, 0.44, 0.21],  # drooping skirt
			[10, 0.20, 0.82, 0.50, 0.27, 0.19],  # mid fan
			[8, 0.36, 0.60, 0.62, 0.09, 0.16],   # upright crown
		]
		for li in layers.size():
			var lay: Array = layers[li]
			var count := int(lay[0])
			var phase := rng.randf() * TAU
			for i in count:
				var a := phase + TAU * float(i) / float(count) \
					+ rng.randf_range(-0.16, 0.16)
				var tint := Color(rng.randf_range(0.88, 1.05),
					rng.randf_range(0.95, 1.08),
					rng.randf_range(0.82, 1.0))
				_frond(st, rng, a, float(lay[1]),
					float(lay[2]) * rng.randf_range(0.85, 1.15),
					float(lay[3]) * rng.randf_range(0.85, 1.15),
					float(lay[4]), float(lay[5]), tint)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(st))
		mesh.surface_set_material(0, material())
		if var_i > 0:
			var fst := _new_st()
			var n_flowers := 12 if var_i < 3 else 15
			for i in n_flowers:
				var a := rng.randf() * TAU
				var r := rng.randf_range(0.22, 0.58)
				var y := 0.98 - r * rng.randf_range(0.45, 0.75) \
					+ rng.randf_range(-0.05, 0.05)
				var pos := Vector3(cos(a) * r, y, sin(a) * r)
				var n := (Vector3(cos(a), 0, sin(a)) * 0.8
					+ Vector3.UP).normalized()
				var pink := var_i == 1 or (var_i == 3 and i % 2 == 0)
				_flower(fst, pos, n, rng.randf_range(0.09, 0.13),
					PINK if pink else YELLOW,
					PINK_DEEP if pink else YELLOW_DEEP, rng)
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,
				_arrays(fst))
			mesh.surface_set_material(1, flower_material())
		_bushes.append(mesh)
	return _bushes[variant]


## Soft blob shadow: radial-alpha disc, unit radius, y=0 plane.
static func blob_mesh() -> Mesh:
	if _blob_mesh != null:
		return _blob_mesh
	var st := _new_st()
	var segs := 24
	var rings := [[0.0, 0.50], [0.55, 0.40], [0.82, 0.18], [1.0, 0.0]]
	for r in rings.size() - 1:
		var r0: float = rings[r][0]
		var r1: float = rings[r + 1][0]
		var c0 := Color(BLOB.r, BLOB.g, BLOB.b, float(rings[r][1]))
		var c1 := Color(BLOB.r, BLOB.g, BLOB.b, float(rings[r + 1][1]))
		for s in segs:
			var a0 := TAU * float(s) / float(segs)
			var a1 := TAU * float(s + 1) / float(segs)
			var p00 := Vector3(cos(a0) * r0, 0, sin(a0) * r0)
			var p01 := Vector3(cos(a1) * r0, 0, sin(a1) * r0)
			var p10 := Vector3(cos(a0) * r1, 0, sin(a0) * r1)
			var p11 := Vector3(cos(a1) * r1, 0, sin(a1) * r1)
			_tri(st, p00, p10, p01, c0, c1, c0, Vector3.UP)
			_tri(st, p01, p10, p11, c0, c1, c1, Vector3.UP)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(st))
	mesh.surface_set_material(0, blob_material())
	_blob_mesh = mesh
	return _blob_mesh


# ------------------------------------------------------------- placing --
static func _ground_y(pos: Vector3, height_fn: Callable) -> float:
	if height_fn.is_valid():
		return float(height_fn.call(pos.x, pos.z))
	return pos.y


static func _blob(parent: Node, pos: Vector3, radius: float) -> void:
	_seq += 1
	var mi := MeshInstance3D.new()
	mi.name = "BushBlob" + str(_seq)
	mi.mesh = blob_mesh()
	mi.position = pos + Vector3(0, 0.03, 0)
	mi.scale = Vector3(radius, 1.0, radius)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## One bush + blob shadow. size = height in metres (~1.6x as wide).
static func bush(parent: Node, pos: Vector3, size: float = 1.2,
		rot_y: float = 0.0, seed_v: int = 1, variant: int = 0,
		height_fn: Callable = Callable()) -> Node3D:
	var ground := _ground_y(pos, height_fn)
	var at := Vector3(pos.x, ground - 0.02, pos.z)
	_blob(parent, Vector3(pos.x, ground, pos.z), size * 0.95)
	_seq += 1
	var mi := MeshInstance3D.new()
	mi.name = "Bush" + str(_seq)
	mi.mesh = bush_mesh(variant)
	mi.position = at
	mi.scale = Vector3(size, size, size)
	mi.rotation.y = rot_y + float(seed_v % 7) * 0.37
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


## Garden cluster: big mixed-variant centre, shrinking satellites,
## one shared blob MultiMesh. Returns bushes placed.
static func cluster(parent: Node, centre: Vector3, count: int = 9,
		radius: float = 7.0, seed_v: int = 421,
		height_fn: Callable = Callable()) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var root := Node3D.new()
	root.name = "BushCluster"
	parent.add_child(root)
	var blobs: Array = []
	for i in maxi(1, count):
		var t := float(i) / float(maxi(1, count))
		var a := rng.randf() * TAU
		var dist := 0.0 if i == 0 else radius * rng.randf_range(0.3, 1.0)
		var p := centre + Vector3(cos(a) * dist, 0, sin(a) * dist)
		var size := lerpf(1.9, 0.8, t) * rng.randf_range(0.85, 1.2)
		var ground := _ground_y(p, height_fn)
		_seq += 1
		var mi := MeshInstance3D.new()
		mi.name = "Bush" + str(_seq)
		mi.mesh = bush_mesh(rng.randi_range(0, 3))
		mi.position = Vector3(p.x, ground - 0.02, p.z)
		mi.scale = Vector3(size * rng.randf_range(0.9, 1.15), size,
			size * rng.randf_range(0.9, 1.15))
		mi.rotation.y = rng.randf() * TAU
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(mi)
		blobs.append(Transform3D(
			Basis().scaled(Vector3(size * 0.95, 1, size * 0.95)),
			Vector3(p.x, ground + 0.03, p.z)))
	_blob_mm(root, blobs)
	return count


static func _blob_mm(parent: Node, xfs: Array) -> void:
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = blob_mesh()
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	_seq += 1
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "BushBlobs" + str(_seq)
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


## Wide scatter via MultiMesh (one draw per variant + one blob draw).
## avoid = Array of Rect2 (world XZ). Returns bushes placed.
static func scatter(parent: Node, centre: Vector3, radius: float,
		count: int, seed_v: int, avoid: Array = [],
		height_fn: Callable = Callable()) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var per: Dictionary = {}
	var blobs: Array = []
	var placed := 0
	var guard := 0
	while placed < count and guard < count * 12:
		guard += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius
		var p := centre + Vector3(cos(a) * r, 0, sin(a) * r)
		var blocked := false
		for rect in avoid:
			if rect is Rect2 and (rect as Rect2).has_point(
					Vector2(p.x, p.z)):
				blocked = true
				break
		if blocked:
			continue
		placed += 1
		var size := rng.randf_range(0.7, 1.6)
		if rng.randf() < 0.12:
			size = rng.randf_range(1.6, 2.2)  # occasional hero bush
		# Flowers are the accent, plain fern is the field default.
		var roll := rng.randf()
		var variant := 0
		if roll > 0.82:
			variant = 3
		elif roll > 0.62:
			variant = 1
		elif roll > 0.45:
			variant = 2
		var ground := _ground_y(p, height_fn)
		if not per.has(variant):
			per[variant] = []
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(
			Vector3(size * rng.randf_range(0.9, 1.15), size,
				size * rng.randf_range(0.9, 1.15)))
		(per[variant] as Array).append(Transform3D(basis,
			Vector3(p.x, ground - 0.02, p.z)))
		blobs.append(Transform3D(
			Basis().scaled(Vector3(size * 0.95, 1, size * 0.95)),
			Vector3(p.x, ground + 0.03, p.z)))
	for variant in per:
		var list: Array = per[variant]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = bush_mesh(int(variant))
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Bushes%d" % int(variant)
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		parent.add_child(mmi)
	_blob_mm(parent, blobs)
	return placed
