extends RefCounted
## UniqueTrees — every tree unique, like real life (Vidish, 20 Dec 2026).
##
##   const UT = preload("res://scripts/unique_trees.gd")
##   var colliders: Array = UT.scatter_unique_forest(self, Vector3.ZERO,
##       70.0, 42, 1.0, [Rect2(-8, -80, 16, 130)], height_fn, "summer")
##   UT.set_season("autumn")   # live seasonal tint / snow / bare canopy
##
## How uniqueness works (three stacked layers, all seeded by position):
##  1. A pool of 48 variant definitions (species x age x structural base,
##     each with its own height / girth / lean / canopy / moss ranges).
##  2. Per-tree continuous parameters sampled from the variant's ranges
##     with an RNG seeded by the tree's world position — species, height,
##     trunk thickness/lean/curve, branch structure (via base variant),
##     canopy shape/size/density, leaf hue, age (sapling/mature/ancient/
##     dead), moss/vines/damage, seasonal susceptibility. No two trees
##     share a parameter set (asserted in tests/unique_trees_test.gd).
##  3. Per-instance MultiMesh transform (non-uniform scale, lean, yaw) +
##     instance colour (value / warm-cool drift) + INSTANCE_CUSTOM shader
##     morph seeded per tree: trunk curve bend, canopy asymmetry, per-blob
##     offsets, droop, trunk girth, moss, damage scar, wind phase. Even
##     two trees sharing a base mesh never share a silhouette.
##
## Draw calls: 48 separate MultiMeshes would be 48 draws, so the pool is
## built over 12 generated base meshes (6 species x 2 structural variants,
## ArrayMesh trunk + branches + canopy blobs/cones, one surface, vertex
## colours) = <=12 detailed draws for the whole forest, plus a <=6-draw
## simplified LOD set swapped in by visibility range when the camera is
## far from the forest centre (only one set is in range at a time).
## Colliders are returned as {"pos", "radius"} dicts, same contract as
## world_visuals.scatter_forest / external_assets.scatter_nature.

const SPECIES := ["oak", "pine", "birch", "willow", "ancient", "dead"]
const AGES := ["sapling", "mature", "ancient", "dead"]

## Canopy radius of each unit-height base mesh (fraction of height), and
## the canopy-diameter/height ratio used to derive instance XZ scale.
const CANOPY_R := {"oak": 0.40, "pine": 0.21, "birch": 0.30,
	"willow": 0.36, "ancient": 0.46, "dead": 0.30}
const WIDTH_RATIO := {"oak": 0.78, "pine": 0.44, "birch": 0.52,
	"willow": 0.82, "ancient": 0.98, "dead": 0.62}
## How strongly each species reacts to season (autumn colour / winter bare).
const SEASON_SUSC := {"oak": 0.78, "pine": 0.12, "birch": 0.92,
	"willow": 0.66, "ancient": 0.5, "dead": 0.0}
const BARK_COL := {"oak": Color(0.36, 0.26, 0.18), "pine": Color(0.34, 0.23, 0.16),
	"birch": Color(0.83, 0.81, 0.75), "willow": Color(0.38, 0.30, 0.20),
	"ancient": Color(0.30, 0.22, 0.15), "dead": Color(0.55, 0.52, 0.48)}
## Mature height range (m) per species; age scales it.
const HEIGHT_RANGE := {"oak": Vector2(6.5, 10.5), "pine": Vector2(8.0, 13.0),
	"birch": Vector2(6.0, 9.5), "willow": Vector2(5.5, 8.5),
	"ancient": Vector2(9.0, 13.5), "dead": Vector2(5.0, 9.0)}

const VARIANT_COUNT := 48
const MAX_TREES := 260
const LOD_SWAP_DIST := 105.0  # detailed < this from centre, LOD beyond

static var _pool: Array = []
static var _mesh_cache: Dictionary = {}
static var _material: ShaderMaterial = null
static var _season := "summer"
static var last_stats: Dictionary = {}


# ------------------------------------------------------------- variant pool --
## The 48 variant definitions. Composition is hand-weighted so a forest
## reads mostly mature oak/pine with birch/willow mixed in, a sapling
## understorey, a few ancients and the odd dead snag. Ranges are jittered
## per variant so variants of one species still differ from each other.
static func variant_pool() -> Array:
	if not _pool.is_empty():
		return _pool
	# [species, age, count] — sums to VARIANT_COUNT.
	var composition := [
		["oak", "mature", 10], ["pine", "mature", 9], ["birch", "mature", 6],
		["willow", "mature", 6], ["ancient", "ancient", 5], ["dead", "dead", 4],
		["oak", "sapling", 3], ["pine", "sapling", 3], ["birch", "sapling", 2],
	]
	var idx := 0
	for entry in composition:
		var species: String = entry[0]
		var age: String = entry[1]
		for k in int(entry[2]):
			var rng := RandomNumberGenerator.new()
			rng.seed = 48048 + idx * 131
			var hr: Vector2 = HEIGHT_RANGE[species]
			var age_scale := 1.0
			if age == "sapling":
				age_scale = rng.randf_range(0.26, 0.38)
			elif age == "ancient":
				age_scale = rng.randf_range(1.0, 1.12)
			_pool.append({
				"id": idx, "species": species, "age": age,
				"base_variant": idx % 2,
				"height_min": hr.x * age_scale * rng.randf_range(0.9, 1.0),
				"height_max": hr.y * age_scale * rng.randf_range(1.0, 1.1),
				"width_ratio": float(WIDTH_RATIO[species]) * rng.randf_range(0.85, 1.18),
				"lean_max": rng.randf_range(0.02, 0.09) * (1.6 if age == "ancient" else 1.0),
				"curve": rng.randf_range(0.3, 1.0),
				"canopy_scale": rng.randf_range(0.85, 1.2),
				"girth": rng.randf_range(0.8, 1.3) * (1.3 if age == "ancient" else 1.0),
				"hue_shift": rng.randf_range(-1.0, 1.0),
				"moss_max": rng.randf_range(0.25, 0.95),
				"damage_chance": rng.randf_range(0.05, 0.4),
				"weight": 0.55 if age == "dead" else (0.8 if age != "mature" else 1.0),
			})
			idx += 1
	return _pool


## Full per-tree parameter set, deterministic from world position + seed.
## This is the uniqueness contract: distinct positions -> distinct params.
static func params_for_position(pos: Vector3, seed_v: int) -> Dictionary:
	var q := Vector3i(int(round(pos.x * 4.0)), seed_v, int(round(pos.z * 4.0)))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(q)
	var pool := variant_pool()
	var total_w := 0.0
	for v in pool:
		total_w += float(v["weight"])
	var roll := rng.randf() * total_w
	var variant: Dictionary = pool[0]
	for v in pool:
		roll -= float(v["weight"])
		if roll <= 0.0:
			variant = v
			break
	var species: String = variant["species"]
	var age: String = variant["age"]
	var height := rng.randf_range(float(variant["height_min"]),
		float(variant["height_max"]))
	var lean := rng.randf_range(0.0, float(variant["lean_max"]))
	var lean_dir := rng.randf() * TAU
	var moss := rng.randf_range(0.0, float(variant["moss_max"]))
	if species == "willow" or species == "ancient":
		moss = clampf(moss + 0.25, 0.0, 1.0)
	var damage := 0.0
	if rng.randf() < float(variant["damage_chance"]):
		damage = rng.randf_range(0.45, 1.0)
	if age == "dead":
		damage = rng.randf_range(0.6, 1.0)
	var width_ratio := float(variant["width_ratio"]) * rng.randf_range(0.88, 1.14)
	var canopy_r := height * width_ratio * 0.5
	var girth := float(variant["girth"]) * rng.randf_range(0.85, 1.2)
	var trunk_r := height * 0.032 * girth
	if species == "ancient":
		trunk_r *= 1.7
	elif species == "birch" or age == "sapling":
		trunk_r *= 0.62
	trunk_r = clampf(trunk_r, 0.05, 0.72)
	return {
		"variant_id": int(variant["id"]), "species": species, "age": age,
		"base_variant": int(variant["base_variant"]),
		"height": height, "width_ratio": width_ratio,
		"canopy_radius": canopy_r, "canopy_scale": float(variant["canopy_scale"])
			* rng.randf_range(0.9, 1.12),
		"depth_ratio": rng.randf_range(0.82, 1.18),
		"trunk_radius": trunk_r, "girth": girth,
		"lean": lean, "lean_dir": lean_dir,
		"curve": float(variant["curve"]) * rng.randf_range(0.6, 1.3),
		"rot_y": rng.randf() * TAU,
		"hue_shift": clampf(float(variant["hue_shift"])
			+ rng.randf_range(-0.6, 0.6), -1.0, 1.0),
		"value": rng.randf_range(0.82, 1.14),
		"warm": rng.randf_range(-0.07, 0.09),
		"moss": moss, "vine": clampf(moss * rng.randf_range(0.4, 1.2), 0.0, 1.0),
		"damage": damage,
		"season_susc": clampf(float(SEASON_SUSC[species])
			* rng.randf_range(0.7, 1.15), 0.0, 1.0),
		"seed01": rng.randf(),
		"collider_radius": maxf(0.16, trunk_r + 0.16),
	}


## Compact identity string for a parameter set (uniqueness assertions).
static func signature(p: Dictionary) -> String:
	return "%d|%s|%s|%.3f|%.3f|%.3f|%.3f|%.3f|%.3f|%.3f|%.3f|%.4f" % [
		int(p["variant_id"]), p["species"], p["age"], float(p["height"]),
		float(p["width_ratio"]), float(p["lean"]), float(p["lean_dir"]),
		float(p["curve"]), float(p["hue_shift"]), float(p["moss"]),
		float(p["damage"]), float(p["seed01"])]


# ------------------------------------------------------------------- season --
static func set_season(season: String) -> void:
	_season = season.to_lower()
	var m := material()
	# leaf_a / leaf_b: deep shade green -> sunlit green (sRGB, source_color).
	# autumn_amt / snow_amt / bare_amt are scaled per instance in-shader by
	# seasonal susceptibility, so pine stays green while birch turns/bare.
	match _season:
		"spring":
			m.set_shader_parameter("u_leaf_a", Color(0.11, 0.28, 0.09))
			m.set_shader_parameter("u_leaf_b", Color(0.34, 0.52, 0.17))
			m.set_shader_parameter("u_autumn_amt", 0.0)
			m.set_shader_parameter("u_snow_amt", 0.0)
			m.set_shader_parameter("u_bare_amt", 0.10)
		"autumn", "fall":
			m.set_shader_parameter("u_leaf_a", Color(0.15, 0.23, 0.07))
			m.set_shader_parameter("u_leaf_b", Color(0.32, 0.36, 0.11))
			m.set_shader_parameter("u_autumn_amt", 0.88)
			m.set_shader_parameter("u_snow_amt", 0.0)
			m.set_shader_parameter("u_bare_amt", 0.16)
		"winter":
			m.set_shader_parameter("u_leaf_a", Color(0.09, 0.19, 0.10))
			m.set_shader_parameter("u_leaf_b", Color(0.17, 0.28, 0.14))
			m.set_shader_parameter("u_autumn_amt", 0.12)
			m.set_shader_parameter("u_snow_amt", 0.78)
			m.set_shader_parameter("u_bare_amt", 0.58)
		_:  # summer
			m.set_shader_parameter("u_leaf_a", Color(0.06, 0.21, 0.07))
			m.set_shader_parameter("u_leaf_b", Color(0.19, 0.37, 0.11))
			m.set_shader_parameter("u_autumn_amt", 0.0)
			m.set_shader_parameter("u_snow_amt", 0.0)
			m.set_shader_parameter("u_bare_amt", 0.0)


static func season() -> String:
	return _season


static func material() -> ShaderMaterial:
	if _material:
		return _material
	var sh := Shader.new()
	sh.code = _SHADER_CODE
	_material = ShaderMaterial.new()
	_material.shader = sh
	set_season(_season)
	return _material


# ------------------------------------------------------------------ scatter --
## Clumped unique-tree forest. density 1.0 ~= 1 tree / 55 m^2 (radius 60
## ~= 200 trees, capped MAX_TREES) — same budget as scatter_forest.
## avoid: Array of Rect2 (world XZ) and/or {"pos", "radius"} dicts.
## height_fn: optional Callable(x, z) -> ground y. count_override >= 0
## forces the tree count (mix helpers split a budget between layers).
## Returns collider dicts {"pos": Vector3, "radius": float}.
static func scatter_unique_forest(parent: Node, centre: Vector3,
		radius: float, seed_v: int, density: float = 1.0,
		avoid: Array = [], height_fn := Callable(),
		season_name: String = "", count_override: int = -1) -> Array:
	if season_name != "":
		set_season(season_name)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var target := count_override if count_override >= 0 else clampi(
		int(PI * radius * radius / 55.0 * density), 0, MAX_TREES)
	# Cluster centres: real forests clump, with clearings between.
	var clusters: Array = []
	var cluster_count := maxi(3, int(target / 9.0))
	for i in cluster_count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius * 0.92
		clusters.append(centre + Vector3(cos(a) * r, 0, sin(a) * r))
	var placed: Array = []       # Vector3 positions
	var placed_r: Array = []     # canopy radii (spacing)
	var colliders: Array = []
	var per_mesh: Dictionary = {}  # "species/variant" -> {xf, col, custom}
	var species_counts: Dictionary = {}
	var age_counts: Dictionary = {}
	var variants_used: Dictionary = {}
	var attempts := 0
	while placed.size() < target and attempts < target * 16 + 40:
		attempts += 1
		var c: Vector3 = clusters[rng.randi_range(0, clusters.size() - 1)]
		var spread := radius * rng.randf_range(0.10, 0.24)
		var pos := c + Vector3(rng.randfn(0.0, spread), 0,
			rng.randfn(0.0, spread))
		if Vector2(pos.x - centre.x, pos.z - centre.z).length() > radius:
			continue
		if _avoided(pos, avoid):
			continue
		var p := params_for_position(pos, seed_v)
		var min_gap := 1.6 + float(p["canopy_radius"]) * 0.55
		var too_close := false
		for i in placed.size():
			var need := min_gap + float(placed_r[i]) * 0.55
			if (placed[i] as Vector3).distance_squared_to(pos) < need * need:
				too_close = true
				break
		if too_close:
			continue
		pos.y = (float(height_fn.call(pos.x, pos.z)) if height_fn.is_valid()
			else centre.y) - 0.06
		placed.append(pos)
		placed_r.append(float(p["canopy_radius"]))
		colliders.append({"pos": pos, "radius": float(p["collider_radius"])})
		species_counts[p["species"]] = int(species_counts.get(p["species"], 0)) + 1
		age_counts[p["age"]] = int(age_counts.get(p["age"], 0)) + 1
		variants_used[int(p["variant_id"])] = true
		# Instance transform: lean about the axis facing lean_dir, yaw,
		# non-uniform scale (unit-height mesh -> world height / canopy).
		var h := float(p["height"])
		var w := h * float(p["width_ratio"]) * float(p["canopy_scale"]) \
			* 0.5 / float(CANOPY_R[p["species"]])
		var lean_axis := Vector3(sin(float(p["lean_dir"])), 0,
			-cos(float(p["lean_dir"])))
		var basis := Basis(lean_axis, float(p["lean"])) \
			* Basis(Vector3.UP, float(p["rot_y"])) \
			.scaled(Vector3(w, h, w * float(p["depth_ratio"])))
		var key := "%s/%d" % [p["species"], int(p["base_variant"])]
		if not per_mesh.has(key):
			per_mesh[key] = {"xf": [], "col": [], "custom": [],
				"species": p["species"], "variant": int(p["base_variant"])}
		per_mesh[key]["xf"].append(Transform3D(basis, pos))
		var v := float(p["value"])
		per_mesh[key]["col"].append(Color(v * (1.0 + float(p["warm"])), v,
			v * (1.0 - float(p["warm"]))))
		# Custom data: x morph seed, y moss/vine, z damage, w season susc.
		# Hue shift rides in the seed's fractional neighbourhood via a
		# second hash in-shader; seed01 already encodes it uniquely.
		per_mesh[key]["custom"].append(Color(float(p["seed01"]),
			float(p["moss"]), float(p["damage"]), float(p["season_susc"])))
	# Detailed set (<=12 draws) + simplified LOD set (<=6), range-swapped.
	var detailed_draws := 0
	var lod_draws := 0
	var proxy_draws := 0
	var tris := 0
	var lod_by_species: Dictionary = {}
	for key in per_mesh:
		var bucket: Dictionary = per_mesh[key]
		var mesh := base_mesh(bucket["species"], int(bucket["variant"]))
		tris += _mesh_tris(mesh) * bucket["xf"].size()
		# Perf round 3: detailed trees never cast. The shadow pass was
		# re-drawing every detailed tree in both splits; a shadow-only
		# LOD-proxy MultiMesh per species (below, ~60 tris/tree vs
		# ~700) carries the ground shadow instead.
		if _add_multimesh(parent, mesh, bucket, false, 0.0,
				LOD_SWAP_DIST + radius * 0.35):
			detailed_draws += 1
		var sp: String = bucket["species"]
		if not lod_by_species.has(sp):
			lod_by_species[sp] = {"xf": [], "col": [], "custom": []}
		lod_by_species[sp]["xf"].append_array(bucket["xf"])
		lod_by_species[sp]["col"].append_array(bucket["col"])
		lod_by_species[sp]["custom"].append_array(bucket["custom"])
	for sp in lod_by_species:
		if _add_multimesh(parent, lod_mesh(sp), lod_by_species[sp], false,
				LOD_SWAP_DIST + radius * 0.35 - 6.0, radius + 280.0):
			lod_draws += 1
		# Shadow proxy: same transforms as the detailed set, LOD mesh,
		# shadows-only, same range as detailed (far LOD set cast off,
		# so no double shadow when the LOD swap engages).
		var proxy := _add_multimesh(parent, lod_mesh(sp),
			lod_by_species[sp], true, 0.0,
			LOD_SWAP_DIST + radius * 0.35)
		if proxy:
			proxy.cast_shadow = \
				GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			proxy.name = "UniqueTreeShadowProxy_" + sp
			proxy.set_meta("wv_tuned", true)  # batcher: leave cast mode
			proxy_draws += 1
	last_stats = {
		"trees": placed.size(), "detailed_draws": detailed_draws,
		"lod_draws": lod_draws, "proxy_draws": proxy_draws, "variants_used": variants_used.size(),
		"species_counts": species_counts, "age_counts": age_counts,
		"tris_estimate": tris, "season": _season,
	}
	return colliders


static func _add_multimesh(parent: Node, mesh: Mesh, bucket: Dictionary,
		cast_shadow: bool, vis_begin: float, vis_end: float) \
		-> MultiMeshInstance3D:
	var transforms: Array = bucket["xf"]
	if mesh == null or transforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, bucket["col"][i])
		mm.set_instance_custom_data(i, bucket["custom"][i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "UniqueTrees" + ("LOD" if vis_begin > 0.0 else "")
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
		if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_begin > 0.0:
		mmi.visibility_range_begin = vis_begin
		mmi.visibility_range_begin_margin = 6.0
	if vis_end > 0.0:
		mmi.visibility_range_end = vis_end
		mmi.visibility_range_end_margin = 6.0
	parent.add_child(mmi)
	return mmi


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


static func _mesh_tris(mesh: Mesh) -> int:
	if mesh == null or mesh.get_surface_count() == 0:
		return 0
	var arrays := mesh.surface_get_arrays(0)
	return (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3


# ------------------------------------------------------------ mesh builder --
## Accumulates flat-shaded triangles. UV.x = part (0 bark, 0.5 vine/moss,
## 1 leaf), UV.y = blob/branch id; UV2.x = height fraction, UV2.y = radial.
class Builder:
	extends RefCounted
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()

	func tri(a: Vector3, b: Vector3, c: Vector3, col: Color,
			part: float, blob_id: float) -> void:
		var n := (b - a).cross(c - a)
		if n.length_squared() < 1e-10:
			return
		n = n.normalized()
		# Baked canopy AO: faces pointing down / inward read darker.
		var shade := 1.0
		if part > 0.75:
			shade = 0.74 + 0.34 * clampf(n.y * 0.5 + 0.5, 0.0, 1.0)
		var cc := Color(col.r * shade, col.g * shade, col.b * shade)
		for v in [a, b, c]:
			verts.append(v)
			normals.append(n)
			colors.append(cc)
			uvs.append(Vector2(part, blob_id))
			uv2s.append(Vector2(clampf(v.y, 0.0, 1.0),
				clampf(Vector2(v.x, v.z).length() * 2.2, 0.0, 1.0)))

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color,
			part: float, blob_id: float) -> void:
		tri(a, b, c, col, part, blob_id)
		tri(a, c, d, col, part, blob_id)

	## Tapered tube along points (trunk segments, branches, roots, vines).
	func tube(points: Array, radii: Array, sides: int, col: Color,
			part: float, blob_id: float, twist: float = 0.0) -> void:
		var rings: Array = []
		for i in points.size():
			var p: Vector3 = points[i]
			var tangent: Vector3
			if i == 0:
				tangent = (points[1] as Vector3 - p).normalized()
			elif i == points.size() - 1:
				tangent = (p - points[i - 1] as Vector3).normalized()
			else:
				tangent = ((points[i + 1] as Vector3)
					- (points[i - 1] as Vector3)).normalized()
			var ref := Vector3.FORWARD if absf(tangent.y) > 0.9 else Vector3.UP
			var side := tangent.cross(ref).normalized()
			var up := side.cross(tangent).normalized()
			var ring: Array = []
			for s in sides:
				var ang := TAU * float(s) / float(sides) + twist * float(i)
				ring.append(p + (side * cos(ang) + up * sin(ang))
					* float(radii[i]))
			rings.append(ring)
		for i in points.size() - 1:
			for s in sides:
				var s2 := (s + 1) % sides
				quad(rings[i][s], rings[i][s2], rings[i + 1][s2],
					rings[i + 1][s], col, part, blob_id)

	## Jittered icosphere canopy blob (subdiv 1 = 80 tris, 0 = 20).
	func blob(centre: Vector3, radii: Vector3, col: Color, blob_id: float,
			rng: RandomNumberGenerator, subdiv: int = 1) -> void:
		var t := (1.0 + sqrt(5.0)) * 0.5
		var base := [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0),
			Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
			Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1),
			Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
		var faces := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
			[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
			[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
			[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
		var pts: Array = []
		for v in base:
			pts.append((v as Vector3).normalized()
				* rng.randf_range(0.86, 1.14))
		for _pass in subdiv:
			var cache: Dictionary = {}
			var new_faces: Array = []
			for f in faces:
				var mids: Array = []
				for e in [[f[0], f[1]], [f[1], f[2]], [f[2], f[0]]]:
					var key := "%d_%d" % [mini(e[0], e[1]), maxi(e[0], e[1])]
					if not cache.has(key):
						var mid := ((pts[e[0]] as Vector3)
							+ (pts[e[1]] as Vector3)).normalized() \
							* rng.randf_range(0.9, 1.1)
						cache[key] = pts.size()
						pts.append(mid)
					mids.append(cache[key])
				new_faces.append([f[0], mids[0], mids[2]])
				new_faces.append([f[1], mids[1], mids[0]])
				new_faces.append([f[2], mids[2], mids[1]])
				new_faces.append([mids[0], mids[1], mids[2]])
			faces = new_faces
		for f in faces:
			var vs: Array = []
			for vi in f:
				var p: Vector3 = pts[vi]
				vs.append(centre + Vector3(p.x * radii.x, p.y * radii.y,
					p.z * radii.z))
			tri(vs[0], vs[1], vs[2], col, 1.0, blob_id)

	## Pine tier: jittered cone with an underside skirt (never see-through).
	func cone_tier(apex: Vector3, radius: float, drop: float, sides: int,
			col: Color, blob_id: float, rng: RandomNumberGenerator) -> void:
		var rim: Array = []
		var skirt: Array = []
		for s in sides:
			var ang := TAU * float(s) / float(sides)
			var r := radius * rng.randf_range(0.88, 1.12)
			var y := apex.y - drop * rng.randf_range(0.85, 1.15)
			rim.append(Vector3(apex.x + cos(ang) * r, y, apex.z + sin(ang) * r))
			skirt.append(Vector3(apex.x + cos(ang) * r * 0.45,
				y - drop * 0.35, apex.z + sin(ang) * r * 0.45))
		for s in sides:
			var s2 := (s + 1) % sides
			tri(rim[s], rim[s2], apex, col, 1.0, blob_id)
			quad(rim[s2], rim[s], skirt[s], skirt[s2],
				col.darkened(0.08), 1.0, blob_id)

	func build() -> ArrayMesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_TEX_UV2] = uv2s
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh


## One of the 12 structural base meshes (unit height, origin at ground).
static func base_mesh(species: String, variant: int) -> Mesh:
	var key := "base_%s_%d" % [species, variant]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(species) + variant * 7919
	var b := Builder.new()
	var bark: Color = BARK_COL[species]
	var leaf := Color(0.9, 0.95, 0.88)  # value only; hue comes from shader
	match species:
		"oak":
			_broadleaf(b, rng, bark, leaf, 0.035, 7, 0.34, 0.76, 0.125)
		"birch":
			_broadleaf(b, rng, bark, leaf, 0.021, 6, 0.23, 0.78, 0.115)
		"willow":
			_willow(b, rng, bark, leaf)
		"ancient":
			_ancient(b, rng, bark, leaf)
		"pine":
			_pine(b, rng, bark, leaf)
		"dead":
			_dead(b, rng, bark)
	var mesh := b.build()
	mesh.surface_set_material(0, material())
	_mesh_cache[key] = mesh
	return mesh


## Simplified far LOD per species (trunk + one canopy mass, same shader).
static func lod_mesh(species: String) -> Mesh:
	var key := "lod_" + species
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(species) + 4242
	var b := Builder.new()
	var bark: Color = BARK_COL[species]
	var leaf := Color(0.9, 0.95, 0.88)
	b.tube([Vector3(0, -0.02, 0), Vector3(0, 0.55, 0)],
		[0.05, 0.028], 5, bark, 0.0, 0.0)
	if species == "pine":
		b.cone_tier(Vector3(0, 1.0, 0), 0.20, 0.42, 7, leaf, 0.0, rng)
		b.cone_tier(Vector3(0, 0.72, 0), 0.27, 0.34, 7, leaf, 1.0, rng)
	elif species == "dead":
		for i in 4:
			var a := rng.randf() * TAU
			b.tube([Vector3(0, 0.55, 0),
				Vector3(cos(a) * 0.22, 0.85, sin(a) * 0.22)],
				[0.02, 0.006], 4, bark, 0.0, float(i))
	else:
		var r := float(CANOPY_R[species])
		b.blob(Vector3(0, 0.74, 0), Vector3(r, 0.27, r), leaf, 0.0, rng, 0)
	var mesh := b.build()
	mesh.surface_set_material(0, material())
	_mesh_cache[key] = mesh
	return mesh


static func _trunk(b: Builder, rng: RandomNumberGenerator, bark: Color,
		base_r: float, top_y: float, curve_amt: float) -> Vector3:
	var dir := rng.randf() * TAU
	var off := Vector2(cos(dir), sin(dir)) * curve_amt
	var pts := [Vector3(0, -0.03, 0),
		Vector3(off.x * 0.3, top_y * 0.45, off.y * 0.3),
		Vector3(off.x, top_y, off.y)]
	b.tube(pts, [base_r * 1.18, base_r, base_r * 0.55], 7, bark, 0.0, 0.0,
		rng.randf_range(-0.2, 0.2))
	# Root flare.
	var roots := rng.randi_range(4, 6)
	for i in roots:
		var a := TAU * float(i) / float(roots) + rng.randf_range(-0.3, 0.3)
		b.tube([Vector3(0, 0.05, 0),
			Vector3(cos(a) * base_r * 2.6, -0.02, sin(a) * base_r * 2.6)],
			[base_r * 0.55, base_r * 0.12], 4, bark, 0.0, 0.0)
	return pts[2]


static func _broadleaf(b: Builder, rng: RandomNumberGenerator, bark: Color,
		leaf: Color, trunk_r: float, blob_count: int, spread: float,
		crown_y: float, blob_r: float) -> void:
	var top := _trunk(b, rng, bark, trunk_r, crown_y - 0.12,
		rng.randf_range(0.01, 0.045))
	for i in blob_count:
		var a := TAU * float(i) / float(blob_count) + rng.randf_range(-0.5, 0.5)
		var dist := spread * rng.randf_range(0.45, 1.0) if i > 0 else 0.0
		var centre := Vector3(top.x + cos(a) * dist,
			crown_y + rng.randf_range(-0.07, 0.13) + (0.08 if i == 0 else 0.0),
			top.z + sin(a) * dist)
		if i > 0:
			var mid := top.lerp(centre, 0.55) + Vector3(0, 0.03, 0)
			b.tube([top, mid, top.lerp(centre, 0.82)],
				[trunk_r * 0.46, trunk_r * 0.28, trunk_r * 0.12], 5, bark,
				0.0, float(i))
		var r := blob_r * rng.randf_range(0.8, 1.25)
		b.blob(centre, Vector3(r, r * rng.randf_range(0.72, 0.95), r),
			leaf, float(i), rng)
		# Fractal canopy (reelB): 2 satellite sub-blobs per main blob
		# (subdiv 0 = 20 tris) break the smooth lollipop silhouette.
		for sat in 2:
			var sa := rng.randf() * TAU
			var sr := r * rng.randf_range(0.38, 0.55)
			var sc := centre + Vector3(cos(sa) * r * 0.78,
				rng.randf_range(-0.35, 0.55) * r, sin(sa) * r * 0.78)
			b.blob(sc, Vector3(sr, sr * 0.8, sr), leaf, float(i), rng, 0)


static func _willow(b: Builder, rng: RandomNumberGenerator, bark: Color,
		leaf: Color) -> void:
	var top := _trunk(b, rng, bark, 0.042, 0.52, rng.randf_range(0.04, 0.09))
	var vine_col := Color(0.45, 0.58, 0.38)
	for i in 6:
		var a := TAU * float(i) / 6.0 + rng.randf_range(-0.4, 0.4)
		var dist := 0.20 * rng.randf_range(0.4, 1.0) if i > 0 else 0.0
		var centre := Vector3(top.x + cos(a) * dist,
			0.74 + rng.randf_range(-0.05, 0.09), top.z + sin(a) * dist)
		if i > 0:
			b.tube([top, centre], [0.02, 0.008], 5, bark, 0.0, float(i))
		var r := 0.145 * rng.randf_range(0.85, 1.2)
		b.blob(centre, Vector3(r, r * 1.25, r), leaf, float(i), rng)
	# Hanging vine strands from the canopy rim (part 0.5, moss-tinted).
	for i in 14:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(0.16, 0.32)
		var start := Vector3(top.x + cos(a) * rr, rng.randf_range(0.62, 0.8),
			top.z + sin(a) * rr)
		var len_v := rng.randf_range(0.13, 0.29)
		b.tube([start, start + Vector3(rng.randf_range(-0.02, 0.02),
			-len_v * 0.55, rng.randf_range(-0.02, 0.02)),
			start + Vector3(rng.randf_range(-0.04, 0.04), -len_v,
			rng.randf_range(-0.04, 0.04))],
			[0.0032, 0.0022, 0.0008], 3, vine_col, 0.5, float(i))


static func _ancient(b: Builder, rng: RandomNumberGenerator, bark: Color,
		leaf: Color) -> void:
	var top := _trunk(b, rng, bark, 0.085, 0.5, rng.randf_range(0.03, 0.08))
	for i in 7:
		var a := TAU * float(i) / 7.0 + rng.randf_range(-0.45, 0.45)
		var dist := 0.30 * rng.randf_range(0.5, 1.05) if i > 0 else 0.0
		var centre := Vector3(top.x + cos(a) * dist,
			0.76 + rng.randf_range(-0.06, 0.1), top.z + sin(a) * dist)
		if i > 0:
			var mid := top.lerp(centre, 0.5) + Vector3(
				rng.randf_range(-0.04, 0.04), 0.05, rng.randf_range(-0.04, 0.04))
			b.tube([top, mid, centre], [0.038, 0.026, 0.011], 6, bark,
				0.0, float(i))
		var r := 0.165 * rng.randf_range(0.85, 1.3)
		b.blob(centre, Vector3(r, r * 0.68, r), leaf, float(i), rng)
		for sat in 2:  # reelB fractal sub-canopy
			var sa := rng.randf() * TAU
			var sr := r * rng.randf_range(0.36, 0.52)
			b.blob(centre + Vector3(cos(sa) * r * 0.82,
				rng.randf_range(-0.3, 0.5) * r, sin(sa) * r * 0.82),
				Vector3(sr, sr * 0.75, sr), leaf, float(i), rng, 0)
	# Moss curtains hanging from the big limbs.
	var moss_col := Color(0.32, 0.46, 0.26)
	for i in 8:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(0.14, 0.34)
		var start := Vector3(top.x + cos(a) * rr, rng.randf_range(0.6, 0.76),
			top.z + sin(a) * rr)
		b.tube([start, start + Vector3(0, -rng.randf_range(0.12, 0.26), 0)],
			[0.004, 0.0012], 3, moss_col, 0.5, float(i))


static func _pine(b: Builder, rng: RandomNumberGenerator, bark: Color,
		leaf: Color) -> void:
	var top := _trunk(b, rng, bark, 0.03, 0.92, rng.randf_range(0.0, 0.02))
	var tiers := rng.randi_range(4, 5)
	for i in tiers:
		var f := float(i) / float(tiers - 1)
		var apex_y := lerpf(0.50, 1.0, f)
		var radius := lerpf(0.195, 0.05, f) * rng.randf_range(0.9, 1.1)
		b.cone_tier(Vector3(top.x * f, apex_y, top.z * f), radius,
			lerpf(0.23, 0.14, f), 9, leaf, float(i), rng)
	# A few bare stub branches below the lowest tier.
	for i in 3:
		var a := rng.randf() * TAU
		var y := rng.randf_range(0.2, 0.38)
		b.tube([Vector3(0, y, 0),
			Vector3(cos(a) * 0.13, y + rng.randf_range(-0.02, 0.05),
			sin(a) * 0.13)], [0.011, 0.004], 4, bark, 0.0, float(i))


static func _dead(b: Builder, rng: RandomNumberGenerator, bark: Color) -> void:
	var top := _trunk(b, rng, bark, 0.04, 0.62, rng.randf_range(0.02, 0.07))
	_branch(b, rng, bark, top, Vector3(rng.randf_range(-0.25, 0.25), 1.0,
		rng.randf_range(-0.25, 0.25)).normalized(), 0.34, 0.02, 0)
	for i in rng.randi_range(4, 6):
		var a := rng.randf() * TAU
		var from := Vector3(top.x * 0.6, rng.randf_range(0.38, 0.6),
			top.z * 0.6)
		_branch(b, rng, bark, from, Vector3(cos(a) * rng.randf_range(0.6, 1.0),
			rng.randf_range(0.35, 0.8), sin(a) * rng.randf_range(0.6, 1.0))
			.normalized(), rng.randf_range(0.24, 0.36), 0.016, 0)


static func _branch(b: Builder, rng: RandomNumberGenerator, bark: Color,
		from: Vector3, dir: Vector3, length: float, radius: float,
		depth: int) -> void:
	var end := from + dir * length
	var mid := from + dir * length * 0.55 + Vector3(
		rng.randf_range(-0.02, 0.02), 0.015, rng.randf_range(-0.02, 0.02))
	b.tube([from, mid, end], [radius, radius * 0.68, radius * 0.4], 5,
		bark, 0.0, float(depth))
	if depth >= 2:
		return
	for i in rng.randi_range(2, 3):
		var nd := (dir + Vector3(rng.randf_range(-0.65, 0.65),
			rng.randf_range(0.05, 0.55), rng.randf_range(-0.65, 0.65))) \
			.normalized()
		_branch(b, rng, bark, end, nd, length * rng.randf_range(0.5, 0.72),
			radius * 0.55, depth + 1)


# ------------------------------------------------------------------- shader --
const _SHADER_CODE := """
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;

uniform vec4 u_leaf_a : source_color = vec4(0.06, 0.21, 0.07, 1.0);
uniform vec4 u_leaf_b : source_color = vec4(0.19, 0.37, 0.11, 1.0);
uniform float u_autumn_amt = 0.0;
uniform float u_snow_amt = 0.0;
uniform float u_bare_amt = 0.0;
uniform float u_wind = 1.0;

varying vec4 v_custom;
varying vec2 v_part;
varying vec3 v_local;
varying vec3 v_wnormal;
varying float v_hfrac;

float hash1(float n) { return fract(sin(n) * 43758.5453123); }

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	v_part = UV;
	v_hfrac = UV2.x;
	float seed = INSTANCE_CUSTOM.x;
	float part = UV.x;
	float blob = UV.y;
	vec3 v = VERTEX;
	// Trunk / branch girth varies per tree.
	if (part < 0.25) {
		v.xz *= 0.80 + hash1(seed * 91.7) * 0.5;
	}
	if (part > 0.75) {
		// Canopy asymmetry + vertical stretch: silhouette never repeats.
		v.x *= 0.82 + hash1(seed * 127.1) * 0.40;
		v.z *= 0.82 + hash1(seed * 311.7) * 0.40;
		v.y = 0.70 + (v.y - 0.70) * (0.86 + hash1(seed * 74.7) * 0.34);
		// Each blob shifts as a whole, seeded by tree + blob id.
		float ba = hash1(seed * 53.3 + blob * 17.31) * 6.28318;
		float br = hash1(seed * 29.9 + blob * 41.17) * 0.045;
		v.xz += vec2(cos(ba), sin(ba)) * br;
		v.y += (hash1(seed * 67.9 + blob * 23.77) - 0.5) * 0.05;
		// Droop: outer canopy sags by a per-tree amount.
		v.y -= length(v.xz) * hash1(seed * 43.1) * 0.16;
		// Winter bare: deciduous canopy deflates toward the crown centre.
		float bare = u_bare_amt * INSTANCE_CUSTOM.w;
		v = mix(v, vec3(0.0, 0.72, 0.0), bare * 0.72);
	}
	// Trunk curve: quadratic bend, direction/amount seeded per tree.
	float bend_a = hash1(seed * 17.13) * 6.28318;
	float bend_amt = (0.012 + hash1(seed * 23.71) * 0.05);
	v.xz += vec2(cos(bend_a), sin(bend_a)) * bend_amt * v_hfrac * v_hfrac;
	// Wind sway (whole tree) + leaf flutter, phase seeded per tree.
	float sway = sin(TIME * 1.25 + seed * 43.0 + v_hfrac * 2.2);
	v.xz += vec2(sway, sway * 0.6) * 0.006 * v_hfrac * v_hfrac * u_wind;
	if (part > 0.75) {
		v.xz += vec2(sin(TIME * 2.6 + seed * 91.0 + blob * 5.0)) * 0.004 * u_wind;
	}
	VERTEX = v;
	v_local = v;
	v_wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float seed = v_custom.x;
	float part = v_part.x;
	float blob = v_part.y;
	vec3 albedo;
	if (part > 0.75) {
		// Leaf hue: per-tree + per-blob mix across the season palette.
		float h = clamp(0.18 + hash1(seed * 37.7) * 0.45 + hash1(seed * 13.9 + blob * 11.13) * 0.37, 0.0, 1.0);
		albedo = mix(u_leaf_a.rgb, u_leaf_b.rgb, h);
		// Autumn patchwork: susceptible trees turn, blob by blob.
		float turn = clamp(u_autumn_amt * v_custom.w
			* (0.45 + hash1(seed * 59.3 + blob * 7.77) * 0.9), 0.0, 1.0);
		vec3 autumn = mix(vec3(0.55, 0.16, 0.03), vec3(0.72, 0.38, 0.05),
			hash1(seed * 83.1 + blob * 3.31));
		autumn = mix(autumn, vec3(0.78, 0.55, 0.10),
			hash1(seed * 97.3 + blob * 5.57) * 0.6);
		albedo = mix(albedo, autumn, turn);
		albedo *= COLOR.rgb * 1.06;
		// Fractal leaf speckle (reelB): 3 octaves of cell hash so
		// blobs read as layered foliage at every distance.
		float sp = 0.0;
		sp += hash1(floor(v_local.x * 22.0) + floor(v_local.y * 22.0) * 57.0
			+ floor(v_local.z * 22.0) * 131.0) * 0.5;
		sp += hash1(floor(v_local.x * 55.0) + floor(v_local.y * 55.0) * 57.0
			+ floor(v_local.z * 55.0) * 131.0) * 0.32;
		sp += hash1(floor(v_local.x * 130.0) + floor(v_local.y * 130.0) * 57.0
			+ floor(v_local.z * 130.0) * 131.0) * 0.18;
		albedo *= 0.80 + sp * 0.42;
		// Inner-canopy AO: lower / inward faces darker (contact shade).
		albedo *= 0.82 + 0.18 * clamp(v_wnormal.y * 0.5 + 0.5, 0.0, 1.0);
	} else if (part > 0.25) {
		// Vines / moss curtains: greener where the tree is mossy.
		albedo = mix(vec3(0.16, 0.13, 0.08), vec3(0.10, 0.28, 0.09),
			clamp(v_custom.y * 1.4, 0.0, 1.0)) * COLOR.rgb * 1.6;
	} else {
		// Bark: baked species colour x instance value, vertical streaks.
		albedo = COLOR.rgb;
		float ang = atan(v_local.z, v_local.x);
		float streak = hash1(floor(ang * 7.0) * 13.7
			+ floor(v_local.y * 26.0) * 3.1);
		albedo *= 0.82 + streak * 0.36;
		// AO cracks (reelB): dark fissure cores between bark plates.
		float fiss = smoothstep(0.16, 0.02, abs(fract(ang * 2.2
			+ streak * 0.8) - 0.5));
		albedo *= 1.0 - fiss * 0.45;
		// Pale bark (birch) gets dark horizontal lenticel bands.
		float lum = dot(COLOR.rgb, vec3(0.333));
		if (lum > 0.55) {
			float band = step(0.82, fract(v_local.y * 30.0 + streak * 0.7));
			albedo *= 1.0 - band * 0.55;
		}
		// Moss creeping up the shaded (north) side of the trunk.
		float north = 0.55 + 0.45 * clamp(-v_wnormal.z, -1.0, 1.0);
		float moss = v_custom.y * smoothstep(0.55, 0.04, v_hfrac) * north
			* (0.5 + streak * 0.8);
		albedo = mix(albedo, vec3(0.09, 0.24, 0.07), clamp(moss, 0.0, 0.85));
		// Damage scar: pale torn wood band on one side of the trunk.
		if (v_custom.z > 0.5) {
			float scar_a = hash1(seed * 113.9) * 6.28318;
			float da = abs(mod(ang - scar_a + 3.14159, 6.28318) - 3.14159);
			float scar = smoothstep(0.42, 0.12, da)
				* smoothstep(0.08, 0.2, v_hfrac)
				* smoothstep(0.68, 0.45, v_hfrac) * v_custom.z;
			albedo = mix(albedo, vec3(0.52, 0.42, 0.28), clamp(scar, 0.0, 0.9));
		}
	}
	// Snow settling on upward faces (canopy + limbs).
	float snow = u_snow_amt * smoothstep(0.35, 0.85, v_wnormal.y)
		* (0.55 + hash1(seed * 71.3 + blob * 9.17) * 0.45);
	albedo = mix(albedo, vec3(0.92, 0.94, 0.97), clamp(snow, 0.0, 0.92));
	ALBEDO = albedo;
	ROUGHNESS = 0.96;
}

// Subsurface fake (reelB): sun behind canopy -> leaves transmit warm
// green light (wrap/backlight term), bark gets none.
void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float wrap = clamp((ndotl + 0.65) / 1.65, 0.0, 1.0);
	vec3 diffuse = ALBEDO * wrap;
	if (v_part.x > 0.75) {
		float back = pow(clamp(dot(-LIGHT, NORMAL) * 0.5 + 0.5, 0.0, 1.0), 3.0);
		diffuse += ALBEDO * vec3(0.55, 0.85, 0.30) * back * 0.85;
	}
	DIFFUSE_LIGHT += diffuse * LIGHT_COLOR * ATTENUATION;
}
"""
