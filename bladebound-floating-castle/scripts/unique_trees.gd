extends RefCounted
## UniqueTrees — every tree unique, like real life (Vidish, 20 Dec 2026).
## Reel restyle (20 Dec): umbrella/bonsai canopy wider than tall — 4-5
## flattened foliage pads with air gaps, jagged pointed leaf tufts, lime
## top / vivid mid / deep-teal underside, smooth honey-tan Y-fork trunk
## bare for the lower ~40%, root flare, no outlines, no bark detail.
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

const SA = preload("res://scripts/slope_aspect.gd")
const PaletteRef = preload("res://scripts/systems/palette.gd")

const SPECIES := ["oak", "pine", "birch", "willow", "ancient", "dead"]
const AGES := ["sapling", "mature", "ancient", "dead"]

## Canopy radius of each unit-height base mesh (fraction of height), and
## the canopy-diameter/height ratio used to derive instance XZ scale.
const CANOPY_R := {"oak": 0.57, "pine": 0.44, "birch": 0.48,
	"willow": 0.62, "ancient": 0.66, "dead": 0.30}
const WIDTH_RATIO := {"oak": 1.38, "pine": 1.44, "birch": 1.42,
	"willow": 1.50, "ancient": 1.62, "dead": 0.62}
## How strongly each species reacts to season (autumn colour / winter bare).
const SEASON_SUSC := {"oak": 0.78, "pine": 0.12, "birch": 0.92,
	"willow": 0.66, "ancient": 0.5, "dead": 0.0}
## Smooth warm honey-tan bark (reel); only value varies per species.
const BARK_COL := {"oak": Color(0.76, 0.55, 0.34), "pine": Color(0.70, 0.48, 0.30),
	"birch": Color(0.84, 0.65, 0.43), "willow": Color(0.72, 0.50, 0.30),
	"ancient": Color(0.68, 0.46, 0.28), "dead": Color(0.58, 0.48, 0.38)}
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
	for mat in _merged_materials:
		if is_instance_valid(mat):
			_apply_merged_season_tint(mat)
	var m := material()
	# leaf_a / leaf_b: deep shade green -> sunlit green (sRGB, source_color).
	# autumn_amt / snow_amt / bare_amt are scaled per instance in-shader by
	# seasonal susceptibility, so pine stays green while birch turns/bare.
	match _season:
		"spring":
			m.set_shader_parameter("u_leaf_a", PaletteRef.CANOPY_SHADE_SPRING)
			m.set_shader_parameter("u_leaf_b", PaletteRef.CANOPY_SUN_SPRING)
			m.set_shader_parameter("u_autumn_amt", 0.0)
			m.set_shader_parameter("u_snow_amt", 0.0)
			m.set_shader_parameter("u_bare_amt", 0.10)
		"autumn", "fall":
			m.set_shader_parameter("u_leaf_a", PaletteRef.CANOPY_SHADE_AUTUMN)
			m.set_shader_parameter("u_leaf_b", PaletteRef.CANOPY_SUN_AUTUMN)
			m.set_shader_parameter("u_autumn_amt", 0.88)
			m.set_shader_parameter("u_snow_amt", 0.0)
			m.set_shader_parameter("u_bare_amt", 0.16)
		"winter":
			m.set_shader_parameter("u_leaf_a", PaletteRef.CANOPY_SHADE_WINTER)
			m.set_shader_parameter("u_leaf_b", PaletteRef.CANOPY_SUN_WINTER)
			m.set_shader_parameter("u_autumn_amt", 0.12)
			m.set_shader_parameter("u_snow_amt", 0.78)
			m.set_shader_parameter("u_bare_amt", 0.58)
		_:  # summer
			m.set_shader_parameter("u_leaf_a", PaletteRef.CANOPY_SHADE_SUMMER)
			m.set_shader_parameter("u_leaf_b", PaletteRef.CANOPY_SUN_SUMMER)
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
	var merged_entries: Array = []  # per-tree geometry (town detailed layer)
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
		# Slope aspect: living trees thin out on sun-baked south
		# faces (placement shifts to shaded north faces); dead snags
		# do the opposite. Flat/authored ground stays neutral.
		var lush := SA.lushness_at(height_fn, pos.x, pos.z)
		var keep := SA.keep_probability(lush, 0.65) \
			if p["species"] != "dead" else 1.0 - 0.35 * maxf(lush, 0.0)
		if rng.randf() > keep:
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
		# North-face trees grow larger, south-face trees stunted
		# (applied to the instance, not params: uniqueness intact).
		var aspect_sc := SA.scale_factor(lush, 0.20) \
			if p["species"] != "dead" else 1.0
		var h := float(p["height"]) * aspect_sc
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
		per_mesh[key]["col"].append(SA.tint(
			Color(v * (1.0 + float(p["warm"])), v,
				v * (1.0 - float(p["warm"]))),
			# 0.55: instance colour also tints bark; full-strength
			# dry tint turned south-face trunks orange.
			lush * 0.55 if p["species"] != "dead" else 0.0))
		# Custom data: x morph seed, y moss/vine, z damage, w season susc.
		# Hue shift rides in the seed's fractional neighbourhood via a
		# second hash in-shader; seed01 already encodes it uniquely.
		per_mesh[key]["custom"].append(Color(float(p["seed01"]),
			clampf(float(p["moss"]) + 0.30 * maxf(lush, 0.0)
				- 0.20 * maxf(-lush, 0.0), 0.0, 1.0),
			float(p["damage"]), float(p["season_susc"])))
		# Detailed layer is real per-tree geometry (same merged method
		# as chunk forests), not 12 instanced base silhouettes: every
		# town tree gets its own branch/pad layout from its position.
		merged_entries.append({
			"pos": pos, "species": p["species"], "age": p["age"],
			"height": h, "width": w,
			"depth_ratio": float(p["depth_ratio"]),
			"lean": float(p["lean"]), "lean_dir": float(p["lean_dir"]),
			"rot_y": float(p["rot_y"]), "value": float(p["value"]),
			"warm": float(p["warm"]),
			"seed": int(absf(pos.x * 73856093.0 + pos.z * 19349663.0))
				% 2147483647 + seed_v * 131 + 7})
	# Detailed set (<=12 draws) + simplified LOD set (<=6), range-swapped.
	var detailed_draws := 0
	var lod_draws := 0
	var proxy_draws := 0
	var tris := 0
	var lod_by_species: Dictionary = {}
	# Detailed layer: ONE merged mesh of per-tree geometry (1 draw,
	# cast off — shadow proxies below carry the ground shadow).
	var merged := build_merged_unique_forest(parent, merged_entries,
		LOD_SWAP_DIST + radius * 0.35)
	if merged:
		detailed_draws = 1
		tris += int(merged.get_meta("tri_count", 0))
	for key in per_mesh:
		var bucket: Dictionary = per_mesh[key]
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
			shade = 0.86 + 0.22 * clampf(n.y * 0.5 + 0.5, 0.0, 1.0)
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

	## Flattened foliage pad (reel): jagged star rim, pointed tuft spikes
	## around the edge and on top, flat underside. Colour gradient
	## (lime top / vivid mid / deep teal under) is done in the shader
	## from the face normal, so pads need no vertex-colour work.
	func pad(centre: Vector3, radii: Vector3, yaw: float, col: Color,
			blob_id: float, rng: RandomNumberGenerator, tufts: bool = true) -> void:
		var n := 12
		var upper: Array = []
		var lower: Array = []
		for i in n:
			var a := yaw + TAU * float(i) / float(n)
			# Alternating long/short rim vertices = jagged pointed edge.
			var jag := rng.randf_range(1.02, 1.18) if i % 2 == 0 \
				else rng.randf_range(0.78, 0.92)
			var dir := Vector3(cos(a), 0, sin(a))
			upper.append(centre + Vector3(dir.x * radii.x * jag,
				radii.y * rng.randf_range(0.18, 0.52), dir.z * radii.z * jag))
			lower.append(centre + Vector3(dir.x * radii.x * jag * 0.86,
				-radii.y * rng.randf_range(0.5, 0.85),
				dir.z * radii.z * jag * 0.86))
		var inner: Array = []
		for i in n:
			var a2 := yaw + TAU * (float(i) + 0.5) / float(n)
			var rr2 := rng.randf_range(0.42, 0.56)
			inner.append(centre + Vector3(cos(a2) * radii.x * rr2,
				radii.y * rng.randf_range(0.62, 0.85),
				sin(a2) * radii.z * rr2))
		var top_c := centre + Vector3(0, radii.y, 0)
		var bot_c := centre + Vector3(0, -radii.y * 0.95, 0)
		for i in n:
			var j := (i + 1) % n
			tri(top_c, inner[j], inner[i], col, 1.0, blob_id)
			quad(inner[i], inner[j], upper[j], upper[i], col, 1.0, blob_id)
			quad(upper[i], upper[j], lower[j], lower[i], col, 1.0, blob_id)
			tri(bot_c, lower[i], lower[j], col, 1.0, blob_id)
		if not tufts:
			return
		# Pointed leaf tufts: small closed tetra spikes on the rim,
		# alternating tilt up/down so the silhouette stays spiky.
		for i in n:
			var a := yaw + TAU * float(i) / float(n)
			var dir := Vector3(cos(a), 0, sin(a))
			var tang := Vector3(-sin(a), 0, cos(a))
			var base: Vector3 = upper[i].lerp(lower[i], 0.4)
			var w := radii.x * 0.21
			var lft := base - tang * w + Vector3(0, radii.y * 0.3, 0)
			var rgt := base + tang * w + Vector3(0, radii.y * 0.3, 0)
			var inn := base - dir * radii.x * 0.30 + Vector3(0, radii.y * 0.9, 0)
			var tilt := rng.randf_range(0.5, 1.3) if i % 2 == 0 \
				else rng.randf_range(-0.55, -0.1)
			var tip := base + dir * radii.x * rng.randf_range(0.15, 0.26) \
				+ Vector3(0, radii.y * tilt, 0)
			tri(lft, rgt, tip, col, 1.0, blob_id)
			tri(rgt, inn, tip, col, 1.0, blob_id)
			tri(inn, lft, tip, col, 1.0, blob_id)
		# A few upright tufts on the pad top (lime highlights).
		for i in 3:
			var a := rng.randf() * TAU
			var rr := rng.randf_range(0.25, 0.7)
			var c := centre + Vector3(cos(a) * radii.x * rr, radii.y * 0.75,
				sin(a) * radii.z * rr)
			var w2 := radii.x * 0.13
			var tip2 := c + Vector3(rng.randf_range(-0.3, 0.3) * w2,
				radii.y * rng.randf_range(0.55, 0.95),
				rng.randf_range(-0.3, 0.3) * w2)
			tri(c + Vector3(-w2, 0, 0), c + Vector3(w2, 0, 0), tip2,
				col, 1.0, blob_id)
			tri(c + Vector3(w2, 0, 0), c + Vector3(0, 0, -w2), tip2,
				col, 1.0, blob_id)
			tri(c + Vector3(0, 0, -w2), c + Vector3(-w2, 0, 0), tip2,
				col, 1.0, blob_id)
			tri(c + Vector3(-w2, 0, 0), c + Vector3(0, 0, w2), tip2,
				col, 1.0, blob_id)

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
			_umbrella(b, rng, bark, leaf, 0.040, 5, 0.34, 0.86, 0.23)
		"birch":
			_umbrella(b, rng, bark, leaf, 0.027, 4, 0.29, 0.88, 0.20)
		"willow":
			_umbrella(b, rng, bark, leaf, 0.044, 5, 0.38, 0.84, 0.24)
		"ancient":
			_umbrella(b, rng, bark, leaf, 0.058, 5, 0.40, 0.85, 0.26)
		"pine":  # stone-pine umbrella: taller, narrower pads
			_umbrella(b, rng, bark, leaf, 0.032, 4, 0.26, 0.90, 0.19)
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
	b.tube([Vector3(0, -0.02, 0), Vector3(0, 0.42, 0)],
		[0.055, 0.034], 5, bark, 0.0, 0.0)
	if species == "dead":
		for i in 4:
			var a := rng.randf() * TAU
			b.tube([Vector3(0, 0.42, 0),
				Vector3(cos(a) * 0.26, 0.88, sin(a) * 0.26)],
				[0.022, 0.006], 4, bark, 0.0, float(i))
	else:
		var r := float(CANOPY_R[species])
		b.tube([Vector3(0, 0.42, 0), Vector3(r * 0.4, 0.78, 0)],
			[0.03, 0.012], 4, bark, 0.0, 0.0)
		b.tube([Vector3(0, 0.42, 0), Vector3(-r * 0.45, 0.66, r * 0.2)],
			[0.03, 0.012], 4, bark, 0.0, 1.0)
		b.pad(Vector3(r * 0.18, 0.86, 0), Vector3(r * 0.82, 0.075, r * 0.74),
			rng.randf() * TAU, leaf, 0.0, rng, false)
		b.pad(Vector3(-r * 0.42, 0.70, r * 0.18),
			Vector3(r * 0.55, 0.06, r * 0.5), rng.randf() * TAU, leaf,
			1.0, rng, false)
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


## Reel umbrella/bonsai tree: smooth honey trunk bare to the Y-fork at
## ~40% height, 2 thick + thinner limbs to 4-5 flattened pads at staggered
## heights with air gaps, canopy biased to one side (asymmetric, wider
## than tall). Pad layout/sizes/lean all come from the seeded rng, and
## the shader morphs pads per instance on top of that.
static func _umbrella(b: Builder, rng: RandomNumberGenerator, bark: Color,
		leaf: Color, trunk_r: float, pad_count: int, spread: float,
		top_y: float, pad_r: float) -> void:
	var lean_a := rng.randf() * TAU
	var lean := Vector2(cos(lean_a), sin(lean_a))
	var fork := Vector3(lean.x * rng.randf_range(0.01, 0.04), 0.40,
		lean.y * rng.randf_range(0.01, 0.04))
	# Bare smooth trunk to the fork + root flare.
	b.tube([Vector3(0, -0.03, 0),
		Vector3(fork.x * 0.35, 0.20, fork.z * 0.35), fork],
		[trunk_r * 1.22, trunk_r * 1.02, trunk_r * 0.80], 8, bark, 0.0, 0.0)
	var roots := rng.randi_range(5, 6)
	for i in roots:
		var a := TAU * float(i) / float(roots) + rng.randf_range(-0.35, 0.35)
		var rl := trunk_r * rng.randf_range(3.2, 4.6)
		b.tube([Vector3(0, 0.055, 0),
			Vector3(cos(a) * rl * 0.55, 0.012, sin(a) * rl * 0.55),
			Vector3(cos(a) * rl, -0.025, sin(a) * rl)],
			[trunk_r * 0.62, trunk_r * 0.34, trunk_r * 0.08], 5, bark,
			0.0, 0.0)
	# Pad layout: biggest pad high and pushed to the lean side, the rest
	# stepped down around it with clear vertical air gaps.
	var pads: Array = []
	for i in pad_count:
		var f := float(i) / float(maxi(pad_count - 1, 1))
		var a: float
		var dist: float
		var y: float
		var r: float
		if i == 0:
			a = lean_a + rng.randf_range(-0.4, 0.4)
			dist = spread * rng.randf_range(0.35, 0.6)
			y = top_y
			r = pad_r * rng.randf_range(0.95, 1.12)
		else:
			a = lean_a + TAU * float(i) / float(pad_count) \
				+ rng.randf_range(-0.55, 0.55)
			dist = spread * rng.randf_range(0.55, 1.0)
			y = top_y - lerpf(0.12, 0.36, f) * rng.randf_range(0.85, 1.15)
			r = pad_r * rng.randf_range(0.58, 0.88)
		y = maxf(y, 0.54)  # lowest pad stays clear of the bare trunk
		pads.append({"c": Vector3(fork.x + cos(a) * dist, y,
			fork.z + sin(a) * dist), "r": r})
	# Limbs: two thick Y arms to the largest pads, thinner to the rest.
	var order := [0, 1, 2, 3, 4]
	for i in pad_count:
		var c: Vector3 = pads[i]["c"]
		var thick := trunk_r * (0.62 if i < 2 else 0.42)
		var mid := fork.lerp(c, 0.45) + Vector3(
			rng.randf_range(-0.02, 0.02), rng.randf_range(-0.01, 0.035),
			rng.randf_range(-0.02, 0.02))
		b.tube([fork, mid, c + Vector3(0, -0.035, 0)],
			[thick, thick * 0.62, thick * 0.30], 6, bark, 0.0, float(i))
	for i in pad_count:
		var c: Vector3 = pads[i]["c"]
		var r: float = pads[i]["r"]
		b.pad(c, Vector3(r, r * rng.randf_range(0.46, 0.58),
			r * rng.randf_range(0.82, 1.0)), rng.randf() * TAU, leaf,
			float(i), rng)


static func _dead(b: Builder, rng: RandomNumberGenerator, bark: Color) -> void:
	var top := _trunk(b, rng, bark, 0.045, 0.42, rng.randf_range(0.02, 0.07))
	_branch(b, rng, bark, top, Vector3(rng.randf_range(-0.25, 0.25), 1.0,
		rng.randf_range(-0.25, 0.25)).normalized(), 0.34, 0.02, 0)
	for i in rng.randi_range(4, 6):
		var a := rng.randf() * TAU
		var from := Vector3(top.x * 0.6, rng.randf_range(0.30, 0.42),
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
		v.y = 0.72 + (v.y - 0.72) * (0.92 + hash1(seed * 74.7) * 0.18);
		// Each blob shifts as a whole, seeded by tree + blob id.
		float ba = hash1(seed * 53.3 + blob * 17.31) * 6.28318;
		float br = hash1(seed * 29.9 + blob * 41.17) * 0.045;
		v.xz += vec2(cos(ba), sin(ba)) * br;
		v.y += (hash1(seed * 67.9 + blob * 23.77) - 0.5) * 0.05;
		// Droop: outer canopy sags by a per-tree amount.
		v.y -= length(v.xz) * hash1(seed * 43.1) * 0.07;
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
		// Reel gradient by face direction: deep teal underside, vivid
		// mid-green flanks, lime top; per-tree/blob drift on top.
		float up = clamp(v_wnormal.y * 0.5 + 0.5, 0.0, 1.0);
		vec3 mid = mix(u_leaf_a.rgb, u_leaf_b.rgb, 0.48);
		mid = mix(mid, vec3(0.16, 0.56, 0.27), 0.45);  // BBPalette.CANOPY_MID
		albedo = mix(u_leaf_a.rgb, mid, smoothstep(0.12, 0.55, up));
		albedo = mix(albedo, u_leaf_b.rgb, smoothstep(0.55, 0.94, up));
		float h = hash1(seed * 37.7) * 0.16
			+ hash1(seed * 13.9 + blob * 11.13) * 0.14;
		albedo *= 0.92 + h;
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
		albedo *= 0.88 + sp * 0.24;
		// Inner-canopy AO: lower / inward faces darker (contact shade).
		albedo *= 0.97 + 0.03 * clamp(v_wnormal.y * 0.5 + 0.5, 0.0, 1.0);
		albedo = max(albedo, vec3(0.06, 0.20, 0.12));  // CANOPY_ALBEDO_FLOOR
	} else if (part > 0.25) {
		// Vines / moss curtains: greener where the tree is mossy.
		albedo = mix(vec3(0.16, 0.13, 0.08), vec3(0.10, 0.28, 0.09),
			clamp(v_custom.y * 1.4, 0.0, 1.0)) * COLOR.rgb * 1.6;
	} else {
		// Smooth honey-tan bark: soft vertical value gradient only,
		// no streaks / fissures / bands / moss / scar detail (reel).
		albedo = COLOR.rgb * (0.86 + 0.22 * v_hfrac);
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
		diffuse += ALBEDO * vec3(0.38, 0.80, 0.30) * back * 0.45;
	}
	DIFFUSE_LIGHT += diffuse * LIGHT_COLOR * ATTENUATION;
}
"""


# ---- Merged unique forest: per-tree geometry, 1 draw ------------------
## Town/non-chunk detailed layer. Each entry builds its own umbrella
## tree (branch/pad layout seeded per tree — no two silhouettes alike,
## same method as chunk forests) and bakes it into one ArrayMesh with
## vertex colours. Entries: {pos, species, age, height, width,
## depth_ratio, lean, lean_dir, rot_y, value, warm, seed}.
static var _merged_materials: Array = []


## Wind material for merged/chunk forests (21 Dec): vertex colour is
## albedo, colour ALPHA encodes sway weight (pads ~1, trunk ~0.25).
## Per-tree phase from world position so no two trees sway together.
const _WIND_SHADER := """
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;
varying vec4 vc;
void vertex() {
	vc = COLOR;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = wp.x * 0.37 + wp.z * 0.53;
	float gust = 0.6 + 0.4 * sin(TIME * 0.45 + phase * 0.3);
	float sway = sin(TIME * 1.35 + phase) + 0.5 * sin(TIME * 2.7 + phase * 1.7);
	VERTEX.x += sway * 0.045 * COLOR.a * gust;
	VERTEX.z += sway * 0.028 * COLOR.a * gust;
	VERTEX.y += sin(TIME * 2.1 + phase * 2.3) * 0.018 * COLOR.a;
}
void fragment() {
	ALBEDO = vc.rgb;
	ROUGHNESS = 0.94;
}
"""
static var _wind_mat: ShaderMaterial = null

static func _wind_material() -> ShaderMaterial:
	if _wind_mat == null:
		var sh := Shader.new()
		sh.code = _WIND_SHADER
		_wind_mat = ShaderMaterial.new()
		_wind_mat.shader = sh
	return _wind_mat

static func _merged_material() -> Material:
	return _wind_material()

## Falling leaves drifting down through a canopy volume.
static func _falling_leaves(parent: Node, centre: Vector3,
		extents: Vector3, count: int) -> void:
	if count <= 0:
		return
	var particles := GPUParticles3D.new()
	particles.name = "FallingLeaves"
	particles.amount = mini(count, 140)
	particles.lifetime = 5.0
	particles.preprocess = 5.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3(0.25, -1, 0.1)
	pm.spread = 28.0
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 0.75
	pm.gravity = Vector3(0.12, -0.35, 0.05)
	pm.angular_velocity_min = -160.0
	pm.angular_velocity_max = 160.0
	pm.scale_min = 0.7
	pm.scale_max = 1.3
	pm.color = Color(0.55, 0.85, 0.28, 0.9)
	particles.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.13)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.albedo_color = Color(0.55, 0.85, 0.28)
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.vertex_color_use_as_albedo = true
	quad.material = qm
	particles.draw_pass_1 = quad
	particles.position = centre
	particles.visibility_aabb = AABB(-extents - Vector3(0, 8, 0),
		extents * 2.0 + Vector3(0, 10, 0))
	parent.add_child(particles)


static func _apply_merged_season_tint(mat: StandardMaterial3D) -> void:
	# Baked colours can't run the season shader; a material tint keeps
	# autumn/winter from leaving town trees summer-green.
	match _season:
		"autumn", "fall":
			mat.albedo_color = Color(1.25, 0.72, 0.38)
		"winter":
			mat.albedo_color = Color(0.82, 0.88, 0.92)
		"spring":
			mat.albedo_color = Color(0.94, 1.05, 0.90)
		_:
			mat.albedo_color = Color.WHITE


static func build_merged_unique_forest(parent: Node, entries: Array,
		vis_end: float = 0.0) -> MeshInstance3D:
	if entries.is_empty():
		return null
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	for e in entries:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(e.get("seed", 7))
		var species: String = e.get("species", "oak")
		var b := Builder.new()
		var bark: Color = BARK_COL.get(species, BARK_COL["oak"])
		bark = bark.darkened(rng.randf_range(0.0, 0.16))
		var leaf := Color(0.9, 0.95, 0.88)
		# Species recipe (same as base_mesh) with per-tree jitter so
		# pad count/spread/height differ tree to tree, not just seed.
		match species:
			"dead":
				_dead(b, rng, bark)
			"birch":
				_umbrella(b, rng, bark, leaf, 0.027, rng.randi_range(4, 5),
					rng.randf_range(0.25, 0.34), rng.randf_range(0.84, 0.92),
					rng.randf_range(0.17, 0.23))
			"willow":
				_umbrella(b, rng, bark, leaf, 0.044, rng.randi_range(5, 6),
					rng.randf_range(0.34, 0.44), rng.randf_range(0.80, 0.88),
					rng.randf_range(0.21, 0.28))
			"ancient":
				_umbrella(b, rng, bark, leaf, 0.058, rng.randi_range(5, 6),
					rng.randf_range(0.36, 0.46), rng.randf_range(0.81, 0.89),
					rng.randf_range(0.23, 0.30))
			"pine":
				_umbrella(b, rng, bark, leaf, 0.032, rng.randi_range(4, 5),
					rng.randf_range(0.22, 0.31), rng.randf_range(0.86, 0.94),
					rng.randf_range(0.16, 0.22))
			_:
				_umbrella(b, rng, bark, leaf, 0.040, rng.randi_range(4, 6),
					rng.randf_range(0.30, 0.40), rng.randf_range(0.82, 0.90),
					rng.randf_range(0.20, 0.27))
		var h := float(e.get("height", 7.0))
		var w := float(e.get("width", h))
		var lean_axis := Vector3(sin(float(e.get("lean_dir", 0.0))), 0,
			-cos(float(e.get("lean_dir", 0.0))))
		var basis := Basis(lean_axis, float(e.get("lean", 0.0))) \
			* Basis(Vector3.UP, float(e.get("rot_y", 0.0))) \
			.scaled(Vector3(w, h, w * float(e.get("depth_ratio", 1.0))))
		var pos: Vector3 = e.get("pos", Vector3.ZERO)
		var value := float(e.get("value", 1.0))
		var warm := float(e.get("warm", 0.0))
		var hue := rng.randf_range(-0.05, 0.09)
		for i in b.verts.size():
			var part := b.uvs[i].x
			var n := (basis * b.normals[i]).normalized()
			verts.append(pos + basis * b.verts[i])
			norms.append(n)
			if part > 0.75:
				# Reel gradient baked: teal underside, vivid mid,
				# lime top, per-tree hue/value drift.
				var up := clampf(n.y * 0.5 + 0.5, 0.0, 1.0)
				var col := PaletteRef.CANOPY_SHADE_SUMMER.lerp(
					Color(PaletteRef.CANOPY_MID.r + hue,
						PaletteRef.CANOPY_MID.g, PaletteRef.CANOPY_MID.b),
					smoothstep(0.12, 0.55, up))
				col = col.lerp(Color(PaletteRef.CANOPY_SUN_SUMMER.r + hue,
						PaletteRef.CANOPY_SUN_SUMMER.g,
						PaletteRef.CANOPY_SUN_SUMMER.b),
					smoothstep(0.55, 0.94, up))
				var cc := col * value * Color(1.0 + warm, 1.0,
					1.0 - warm)
				cc.a = clampf(b.verts[i].y, 0.15, 1.0)
				cols.append(cc)
			elif part > 0.25:
				var mc := Color(0.12, 0.30, 0.10) * value
				mc.a = 0.45
				cols.append(mc)
			else:
				var tc := b.colors[i] * value
				tc.a = clampf(b.verts[i].y, 0.0, 1.0) * 0.30
				cols.append(tc)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _merged_material())
	var mi := MeshInstance3D.new()
	mi.name = "UniqueTreesMerged"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("tri_count", verts.size() / 3)
	mi.set_meta("tree_count", entries.size())
	if vis_end > 0.0:
		mi.visibility_range_end = vis_end
		mi.visibility_range_end_margin = 6.0
	parent.add_child(mi)
	# Falling leaves over the merged canopy bounds.
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for e in entries:
		var ep: Vector3 = e.get("pos", Vector3.ZERO)
		lo = lo.min(ep)
		hi = hi.max(ep)
	_falling_leaves(parent, (lo + hi) * 0.5 + Vector3(0, 6.5, 0),
		Vector3(maxf((hi.x - lo.x) * 0.5, 2.0), 2.2,
			maxf((hi.z - lo.z) * 0.5, 2.0)), entries.size() * 3)
	return mi


# ---- Chunk forest: merged umbrella-pad trees, every tree seeded ----
## One ArrayMesh per chunk (1 draw). Each tree: honey Y-fork trunk,
## visible branches, 4-5 flattened jagged pads (lime top, teal under),
## per-tree height/lean/yaw/pad offsets/hue from world-pos seed.
static func build_chunk_forest(parent: Node, local_pts: Array,
		world_pts: Array) -> MeshInstance3D:
	if local_pts.is_empty():
		return null
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	for i in local_pts.size():
		var wp: Vector3 = world_pts[i]
		var rng := RandomNumberGenerator.new()
		rng.seed = int(absf(wp.x * 73856093.0 + wp.z * 19349663.0)) % 2147483647 + 7
		_append_umbrella_tree(verts, norms, cols, local_pts[i], rng)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _wind_material())
	var mi := MeshInstance3D.new()
	mi.name = "UmbrellaForest"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for lp in local_pts:
		lo = lo.min(lp)
		hi = hi.max(lp)
	_falling_leaves(parent, (lo + hi) * 0.5 + Vector3(0, 6.5, 0),
		Vector3(maxf((hi.x - lo.x) * 0.5, 2.0), 2.2,
			maxf((hi.z - lo.z) * 0.5, 2.0)), local_pts.size() * 3)
	return mi


static func _tri(v: PackedVector3Array, n: PackedVector3Array,
		c: PackedColorArray, a: Vector3, b: Vector3, d: Vector3,
		col: Color) -> void:
	var nor := (b - a).cross(d - a)
	nor = nor.normalized() if nor.length() > 0.0001 else Vector3.UP
	for p in [a, b, d]:
		v.append(p)
		n.append(nor)
		c.append(col)


static func _limb(v: PackedVector3Array, n: PackedVector3Array,
		c: PackedColorArray, a: Vector3, b: Vector3, r0: float,
		r1: float, col: Color) -> void:
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.UP)
	if side.length() < 0.1:
		side = axis.cross(Vector3.RIGHT)
	side = side.normalized()
	var up2 := side.cross(axis).normalized()
	var seg := 6
	for i in seg:
		var a0 := TAU * float(i) / seg
		var a1 := TAU * float(i + 1) / seg
		var d0 := side * cos(a0) + up2 * sin(a0)
		var d1 := side * cos(a1) + up2 * sin(a1)
		_tri(v, n, c, a + d0 * r0, b + d0 * r1, b + d1 * r1, col)
		_tri(v, n, c, a + d0 * r0, b + d1 * r1, a + d1 * r0, col)


static func _pad(v: PackedVector3Array, n: PackedVector3Array,
		c: PackedColorArray, centre: Vector3, radius: float,
		rng: RandomNumberGenerator, hue: float) -> void:
	var seg := 11
	var top_col := Color(PaletteRef.CANOPY_SUN_SUMMER.r + hue,
		PaletteRef.CANOPY_SUN_SUMMER.g, PaletteRef.CANOPY_SUN_SUMMER.b, 1.0)
	var mid_col := Color(PaletteRef.CANOPY_MID.r + hue,
		PaletteRef.CANOPY_MID.g, PaletteRef.CANOPY_MID.b, 0.92)
	var under_col := Color(PaletteRef.CANOPY_SHADE_SUMMER.r,
		PaletteRef.CANOPY_SHADE_SUMMER.g,
		PaletteRef.CANOPY_SHADE_SUMMER.b, 0.85)
	var ring: Array = []
	for i in seg:
		var a := TAU * float(i) / seg + rng.randf_range(-0.08, 0.08)
		var rr := radius * rng.randf_range(0.72, 1.12)  # jagged tufts
		ring.append(centre + Vector3(cos(a) * rr,
			rng.randf_range(-0.16, 0.10), sin(a) * rr))
	var top := centre + Vector3(0, radius * 0.42, 0)
	var bot := centre + Vector3(0, -radius * 0.34, 0)
	for i in seg:
		var p0: Vector3 = ring[i]
		var p1: Vector3 = ring[(i + 1) % seg]
		_tri(v, n, c, top, p1, p0, top_col if i % 2 == 0 else mid_col)
		_tri(v, n, c, bot, p0, p1, under_col)


static func _append_umbrella_tree(v: PackedVector3Array,
		n: PackedVector3Array, c: PackedColorArray, base: Vector3,
		rng: RandomNumberGenerator) -> void:
	var h := rng.randf_range(5.2, 9.2)
	var lean := Vector3(rng.randf_range(-0.5, 0.5), 0,
		rng.randf_range(-0.5, 0.5))
	var hue := rng.randf_range(-0.06, 0.10)
	var bark := Color(0.76, 0.55, 0.34, 0.25).darkened(rng.randf_range(0.0, 0.18))
	var fork := base + lean * 0.4 + Vector3(0, h * 0.40, 0)
	_limb(v, n, c, base + Vector3(0, -0.25, 0), fork,
		rng.randf_range(0.20, 0.32), 0.13, bark)
	# Root flare
	for i in 4:
		var a := rng.randf() * TAU
		_limb(v, n, c, base + Vector3(0, 0.28, 0),
			base + Vector3(cos(a) * 0.55, -0.12, sin(a) * 0.55),
			0.10, 0.03, bark)
	var pads := rng.randi_range(4, 5)
	var widest := h * rng.randf_range(0.27, 0.36)
	for i in pads:
		var t := float(i) / float(maxi(1, pads - 1))
		var cy := h * lerpf(0.50, 0.90, t)
		var centre := base + lean * (0.5 + t) + Vector3(
			rng.randf_range(-0.7, 0.7), cy, rng.randf_range(-0.7, 0.7))
		var radius := widest * lerpf(1.0, 0.45, t) * rng.randf_range(0.85, 1.15)
		# Branch from fork (Y) / trunk to each pad — visible in gaps.
		_limb(v, n, c, fork if i < 2 else base + lean * 0.6 + Vector3(0, h * 0.55, 0),
			centre + Vector3(0, -radius * 0.12, 0), 0.09, 0.035, bark)
		_pad(v, n, c, centre, radius, rng, hue)
