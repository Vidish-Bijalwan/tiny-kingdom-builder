extends RefCounted
## External free-asset integration (Lane I, round 4). See docs/ASSETS.md
## for licences/sources. Self-contained, preload-only:
##   const EXT = preload("res://scripts/external_assets.gd")
##   EXT.scatter_nature(self, Vector3.ZERO, 60.0, 7)          # Quaternius trees
##   EXT.scatter_mushrooms(self, Vector3.ZERO, 40.0, 120, 7)  # Kyle Fuji fungi
##   EXT.textured_grass_field(self, Vector3.ZERO, 45.0, 4000, 7)
##   EXT.apply_flowing_sky(env)                               # ELF32bit sky
##
## Everything here is MultiMesh-batched (one draw call per species) and
## Compatibility-renderer / UHD safe. Models are real-world scale
## (Quaternius trees 5.7-9.9 m at scale 1.0), unlike the KayKit/Kenney
## palette in world_visuals.gd whose smin/smax are absolute heights —
## here smin/smax are plain multipliers. NATURE_SPECIES dicts otherwise
## match world_visuals SPECIES shape so the coordinator can merge the
## two palettes if desired (adjusting scale semantics per entry).

const UT = preload("res://scripts/unique_trees.gd")

const NATURE_DIR := "res://assets/external/quaternius-nature/"
const MUSHROOM_DIR := "res://assets/external/kyle-mushrooms/"

## Quaternius Stylized Nature MegaKit (CC0). weight = relative frequency.
## h/w = model AABB height/width at scale 1 (shadow-proxy sizing);
## proxy = unique_trees LOD species used for the shadow-only proxy.
const NATURE_SPECIES := [
	{"path": NATURE_DIR + "CommonTree_1.gltf", "weight": 20.0,
		"smin": 0.9, "smax": 1.35, "col": 0.85, "xz": 1.0, "h": 7.26, "w": 4.45, "proxy": "oak"},
	{"path": NATURE_DIR + "CommonTree_2.gltf", "weight": 20.0,
		"smin": 0.9, "smax": 1.35, "col": 0.85, "xz": 1.0, "h": 7.64, "w": 4.37, "proxy": "oak"},
	{"path": NATURE_DIR + "CommonTree_3.gltf", "weight": 14.0,
		"smin": 0.85, "smax": 1.25, "col": 0.85, "xz": 1.0, "h": 9.43, "w": 4.15, "proxy": "oak"},
	{"path": NATURE_DIR + "CommonTree_5.gltf", "weight": 14.0,
		"smin": 1.0, "smax": 1.5, "col": 0.85, "xz": 1.0, "h": 7.01, "w": 3.95, "proxy": "oak"},
	{"path": NATURE_DIR + "Pine_1.gltf", "weight": 12.0,
		"smin": 0.9, "smax": 1.4, "col": 0.8, "xz": 1.0, "h": 7.32, "w": 4.74, "proxy": "pine"},
	{"path": NATURE_DIR + "Pine_3.gltf", "weight": 10.0,
		"smin": 0.9, "smax": 1.4, "col": 0.8, "xz": 1.0, "h": 7.39, "w": 3.80, "proxy": "pine"},
	{"path": NATURE_DIR + "Pine_5.gltf", "weight": 8.0,
		"smin": 0.9, "smax": 1.35, "col": 0.8, "xz": 1.0, "h": 8.72, "w": 6.32, "proxy": "pine"},
	{"path": NATURE_DIR + "DeadTree_1.gltf", "weight": 2.0,
		"smin": 0.8, "smax": 1.1, "col": 0.7, "xz": 1.0, "h": 9.50, "w": 5.95, "proxy": "dead"},
]

## Hero tree (15.5 m at scale 1.0) — place singly, never in bulk scatter.
const TWISTED_TREE := NATURE_DIR + "TwistedTree_1.gltf"

## Quaternius undergrowth (CC0): bushes, fern, clover, flowers, grass
## tufts, rocks, pebbles. scale = multiplier range (models 0.1-2.7 m).
const UNDERGROWTH := [
	{"path": NATURE_DIR + "Bush_Common.gltf", "weight": 16.0, "smin": 0.7, "smax": 1.3},
	{"path": NATURE_DIR + "Bush_Common_Flowers.gltf", "weight": 10.0, "smin": 0.7, "smax": 1.2},
	{"path": NATURE_DIR + "Fern_1.gltf", "weight": 14.0, "smin": 0.35, "smax": 0.6},
	{"path": NATURE_DIR + "Clover_1.gltf", "weight": 12.0, "smin": 0.3, "smax": 0.55},
	{"path": NATURE_DIR + "Flower_3_Group.gltf", "weight": 8.0, "smin": 0.35, "smax": 0.6},
	{"path": NATURE_DIR + "Flower_4_Group.gltf", "weight": 8.0, "smin": 0.3, "smax": 0.55},
	{"path": NATURE_DIR + "Grass_Wispy_Tall.gltf", "weight": 14.0, "smin": 0.4, "smax": 0.7},
	{"path": NATURE_DIR + "Grass_Common_Tall.gltf", "weight": 12.0, "smin": 0.35, "smax": 0.6},
	{"path": NATURE_DIR + "Rock_Medium_1.gltf", "weight": 5.0, "smin": 0.5, "smax": 1.1},
	{"path": NATURE_DIR + "Rock_Medium_2.gltf", "weight": 5.0, "smin": 0.5, "smax": 1.1},
	{"path": NATURE_DIR + "Rock_Medium_3.gltf", "weight": 5.0, "smin": 0.5, "smax": 1.1},
	{"path": NATURE_DIR + "Pebble_Round_1.gltf", "weight": 8.0, "smin": 1.5, "smax": 3.5},
	{"path": NATURE_DIR + "Pebble_Round_2.gltf", "weight": 8.0, "smin": 1.5, "smax": 3.5},
	{"path": NATURE_DIR + "Mushroom_Common.gltf", "weight": 6.0, "smin": 0.8, "smax": 1.6},
]

## Kyle Fuji mushroom pack (CC0). Models are ~0.1-0.25 m tall; scale
## range below lands them at readable 0.25-0.6 m. jack_o_lantern has an
## emissive material (cave/night glow). Material .tres paths rewritten
## to this project; textures downscaled to 256 px (see docs/ASSETS.md).
const MUSHROOMS := [
	{"models": ["amanita_muscaria_1", "amanita_muscaria_2", "amanita_muscaria_3"],
		"material": "M_amanita_muscaria", "weight": 20.0, "glow": false},
	{"models": ["bolete_1", "bolete_2"],
		"material": "M_bolete", "weight": 16.0, "glow": false},
	{"models": ["chanterelle_1", "chanterelle_2"],
		"material": "M_chanterelle", "weight": 14.0, "glow": false},
	{"models": ["morel_1", "morel_2"],
		"material": "M_morel", "weight": 12.0, "glow": false},
	{"models": ["oyster_pearl_1", "oyster_pearl_2"],
		"material": "M_oyster", "weight": 10.0, "glow": false},
	{"models": ["shiitake_1", "shiitake_2"],
		"material": "M_shiitake", "weight": 10.0, "glow": false},
	{"models": ["jack_o_lantern_1", "jack_o_lantern_2"],
		"material": "M_jack_o_lantern", "weight": 18.0, "glow": true},
]

static var _mesh_cache := {}
static var _grass_globals_ready := false
static var _grass_singleton_pending := false


# ------------------------------------------------------------- mesh utils --
## First Mesh of a model scene, materials fixed for MultiMesh tinting
## (vertex-colour albedo multiply, no metallic shine, mipmapped filter).
## Cached. Returns null when the scene has no mesh.
static func model_mesh(path: String) -> Mesh:
	if _mesh_cache.has(path):
		return _mesh_cache[path]
	var scene: PackedScene = load(path)
	var found: Mesh = null
	if scene:
		var inst := scene.instantiate()
		var stack: Array = [inst]
		while not stack.is_empty() and found == null:
			var node: Node = stack.pop_back()
			if node is MeshInstance3D and (node as MeshInstance3D).mesh:
				found = (node as MeshInstance3D).mesh
			for child in node.get_children():
				stack.append(child)
		inst.free()
	if found:
		found = found.duplicate() as Mesh
		for s in found.get_surface_count():
			var mat := found.surface_get_material(s)
			if mat is StandardMaterial3D:
				var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				dup.vertex_color_use_as_albedo = true
				dup.metallic = 0.0
				dup.roughness = 0.95
				dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				found.surface_set_material(s, dup)
	_mesh_cache[path] = found
	return found


static func _add_multimesh(parent: Node, mesh: Mesh, transforms: Array,
		colors: Array, cast_shadow: bool, vis_end: float) -> MultiMeshInstance3D:
	if mesh == null or transforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	if not colors.is_empty():
		mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if not colors.is_empty():
			mm.set_instance_color(i, colors[i % colors.size()])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_end > 0.0:
		mmi.visibility_range_end = vis_end
		mmi.visibility_range_end_margin = 10.0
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


static func _disc_point(rng: RandomNumberGenerator, centre: Vector3,
		radius: float) -> Vector3:
	var ang := rng.randf() * TAU
	var r := radius * sqrt(rng.randf())
	return centre + Vector3(cos(ang) * r, 0.0, sin(ang) * r)


static func _pick(rng: RandomNumberGenerator, table: Array) -> Dictionary:
	var total := 0.0
	for e in table:
		total += float(e["weight"])
	var roll := rng.randf() * total
	for e in table:
		roll -= float(e["weight"])
		if roll <= 0.0:
			return e
	return table[0]


static func _ground_y(height_fn: Callable, pos: Vector3, fallback: float) -> float:
	if height_fn.is_valid():
		return float(height_fn.call(pos.x, pos.z))
	return fallback


# ----------------------------------------------------------------- nature --
## Quaternius tree scatter: one draw call per species present (<=8).
## density 1.0 ≈ 1 tree / 55 m² (radius 60 ≈ 200 trees, capped 240) —
## same budget as world_visuals.scatter_forest; use INSTEAD of it in a
## zone, or at low density mixed, not both at full density (UHD prims).
## height_fn: optional Callable(x, z) -> ground y. Returns collider
## dicts {"pos": Vector3, "radius": float} like scatter_forest.
## unique_mix: fraction of trees replaced by the procedural unique-tree
## system (scripts/unique_trees.gd, <=12 draws for that layer). Default
## 0.0 = legacy Quaternius-only, so existing callers' draw counts are
## unchanged until the coordinator opts in (e.g. 0.5 mix, or 1.0 to make
## this layer fully unique and drop the modelled repeats).
static func scatter_nature(parent: Node, centre: Vector3, radius: float,
		seed_v: int, density: float = 1.0, avoid_rects: Array = [],
		height_fn := Callable(), unique_mix: float = 0.0,
		season_name: String = "") -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var count := clampi(int(PI * radius * radius / 55.0 * density), 0, 240)
	var mix := clampf(unique_mix, 0.0, 1.0)
	var unique_count := int(round(float(count) * mix))
	count -= unique_count
	var per_species := {}
	var proxy_xf := {}  # proxy kind -> shadow-only LOD transforms
	var placed: Array = []
	var colliders: Array = []
	var attempts := 0
	while placed.size() < count and attempts < count * 4 + 40:
		attempts += 1
		var pos := _disc_point(rng, centre, radius)
		if _avoided(pos, avoid_rects):
			continue
		var crowded := false
		for q in placed:
			if (q as Vector3).distance_squared_to(pos) < 16.0:
				crowded = true
				break
		if crowded:
			continue
		pos.y = _ground_y(height_fn, pos, centre.y) - 0.05
		placed.append(pos)
		var sp := _pick(rng, NATURE_SPECIES)
		var s := rng.randf_range(float(sp["smin"]), float(sp["smax"]))
		var yaw := rng.randf() * TAU
		var xf := Transform3D(
			Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), pos)
		# Shadow proxy transform: unique-tree LOD mesh is unit height
		# with canopy radius CANOPY_R[kind]; scale it to this tree's
		# real height/canopy so the ground shadow keeps its size.
		var kind: String = sp.get("proxy", "oak")
		var pxz := float(sp.get("w", 4.4)) * s \
			/ (2.0 * float(UT.CANOPY_R[kind]))
		if not proxy_xf.has(kind):
			proxy_xf[kind] = []
		proxy_xf[kind].append(Transform3D(
			Basis(Vector3.UP, yaw).scaled(
				Vector3(pxz, float(sp.get("h", 7.5)) * s, pxz)), pos))
		var v := rng.randf_range(0.72, 1.0) * float(sp["col"]) / 0.85
		var tint := Color(v, v * rng.randf_range(0.96, 1.04), v * rng.randf_range(0.9, 1.0))
		if not per_species.has(sp["path"]):
			per_species[sp["path"]] = {"xf": [], "col": []}
		per_species[sp["path"]]["xf"].append(xf)
		per_species[sp["path"]]["col"].append(tint)
		colliders.append({"pos": pos, "radius": 0.45 * s})
	for path in per_species:
		# Perf round 3: detailed Quaternius trees (3.2-6.3k tris)
		# never cast; the shadow-only LOD proxies below (~60 tris
		# per tree, <=3 draws) carry the shadow. This was ~600k
		# shadow prims at town for a ground blob.
		_add_multimesh(parent, model_mesh(path), per_species[path]["xf"],
			per_species[path]["col"], false, radius + 90.0)
	for kind in proxy_xf:
		var proxy := _add_multimesh(parent, UT.lod_mesh(kind),
			proxy_xf[kind], [], true, radius + 90.0)
		if proxy:
			proxy.cast_shadow = \
				GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			proxy.name = "QuaterniusShadowProxy_" + kind
			proxy.set_meta("wv_tuned", true)
	if unique_count > 0:
		var avoid2: Array = avoid_rects.duplicate()
		for q in placed:
			avoid2.append({"pos": q, "radius": 3.2})
		colliders.append_array(UT.scatter_unique_forest(parent, centre,
			radius, seed_v + 202, density, avoid2, height_fn, season_name,
			unique_count))
	return colliders


## Fully unique-tree version of scatter_nature (no modelled repeats):
## <=12 detailed draws + <=6 far LOD. Same collider contract.
static func scatter_nature_unique(parent: Node, centre: Vector3,
		radius: float, seed_v: int, density: float = 1.0,
		avoid_rects: Array = [], height_fn := Callable(),
		season_name: String = "") -> Array:
	return UT.scatter_unique_forest(parent, centre, radius, seed_v, density,
		avoid_rects, height_fn, season_name)


## Live seasonal tint for unique trees (see world_visuals.set_forest_season).
static func set_nature_season(season_name: String) -> void:
	UT.set_season(season_name)


## Quaternius undergrowth layer (bushes/ferns/flowers/rocks/pebbles):
## one draw call per kind present (<=14), shadows off. count is the
## total across all kinds; 600 over radius 50 reads lush on UHD.
static func scatter_undergrowth(parent: Node, centre: Vector3, radius: float,
		count: int, seed_v: int, avoid_rects: Array = [],
		height_fn := Callable()) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	count = clampi(count, 0, 1500)
	var per_kind := {}
	var attempts := 0
	var placed := 0
	while placed < count and attempts < count * 3 + 40:
		attempts += 1
		var pos := _disc_point(rng, centre, radius)
		if _avoided(pos, avoid_rects):
			continue
		pos.y = _ground_y(height_fn, pos, centre.y) - 0.02
		placed += 1
		var kind := _pick(rng, UNDERGROWTH)
		var s := rng.randf_range(float(kind["smin"]), float(kind["smax"]))
		var xf := Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), pos)
		var v := rng.randf_range(0.75, 1.05)
		if not per_kind.has(kind["path"]):
			per_kind[kind["path"]] = {"xf": [], "col": []}
		per_kind[kind["path"]]["xf"].append(xf)
		per_kind[kind["path"]]["col"].append(Color(v, v, v))
	for path in per_kind:
		_add_multimesh(parent, model_mesh(path), per_kind[path]["xf"],
			per_kind[path]["col"], false, radius + 60.0)


## Single hero twisted tree (town square / boss arena landmark).
static func twisted_tree(parent: Node, pos: Vector3, scale_v: float = 1.0,
		rot_y: float = 0.0) -> MultiMeshInstance3D:
	var xf := Transform3D(
		Basis(Vector3.UP, rot_y).scaled(Vector3.ONE * scale_v), pos)
	return _add_multimesh(parent, model_mesh(TWISTED_TREE), [xf],
		[Color.WHITE], true, 220.0)


# -------------------------------------------------------------- mushrooms --
## Kyle Fuji mushroom scatter: one draw call per model variant used.
## glow_only=true keeps only emissive jack-o'-lanterns (caves, night
## floors). Clusters of 3-7 around random centres, like real fungi.
static func scatter_mushrooms(parent: Node, centre: Vector3, radius: float,
		count: int, seed_v: int, glow_only: bool = false,
		avoid_rects: Array = [], height_fn := Callable()) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	count = clampi(count, 0, 800)
	var table: Array = []
	for e in MUSHROOMS:
		if not glow_only or bool(e["glow"]):
			table.append(e)
	var per_model := {}
	var placed := 0
	var attempts := 0
	while placed < count and attempts < count * 3 + 40:
		attempts += 1
		var cluster := _disc_point(rng, centre, radius)
		if _avoided(cluster, avoid_rects):
			continue
		var sp := _pick(rng, table)
		var n := mini(rng.randi_range(3, 7), count - placed)
		for i in n:
			var pos := cluster + Vector3(rng.randf_range(-0.7, 0.7), 0.0,
				rng.randf_range(-0.7, 0.7))
			pos.y = _ground_y(height_fn, pos, centre.y) - 0.01
			var model: String = sp["models"][rng.randi() % sp["models"].size()]
			var s := rng.randf_range(1.4, 2.8)
			var xf := Transform3D(
				Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), pos)
			if not per_model.has(model):
				per_model[model] = {"xf": [], "material": sp["material"]}
			per_model[model]["xf"].append(xf)
			placed += 1
	for model in per_model:
		var mesh := model_mesh(MUSHROOM_DIR + "models/" + model + ".glb")
		if mesh == null:
			continue
		mesh = mesh.duplicate() as Mesh
		var mat: Material = load(MUSHROOM_DIR + "materials/"
			+ per_model[model]["material"] + ".tres")
		for s in mesh.get_surface_count():
			mesh.surface_set_material(s, mat)
		_add_multimesh(parent, mesh, per_model[model]["xf"], [],
			false, radius + 45.0)


# ------------------------------------------------------------------- grass --
## SimpleGrassTextured (IcterusGames, MIT) runtime setup without the
## editor plugin or autoload: registers the sgt_* shader globals the
## grass shader needs (same values plugin.gd writes into project.godot)
## and parks the addon's singleton scene at /root/SimpleGrass, which
## grass.gd _ready() looks up. Interactive (player-push) mode stays OFF
## — it costs 6 SubViewports of height/motion rendering; wind sway is
## in the shader and works without it. Call once before first grass
## field; textured_grass_field() calls it for you.
static func ensure_grass_runtime(tree: SceneTree) -> void:
	if not _grass_globals_ready:
		_grass_globals_ready = true
		var legacy := 1 if ProjectSettings.get_setting_with_override(
			"rendering/renderer/rendering_method") == "gl_compatibility" else 0
		_add_global("sgt_legacy_renderer", RenderingServer.GLOBAL_VAR_TYPE_INT, legacy)
		_add_global("sgt_player_position", RenderingServer.GLOBAL_VAR_TYPE_VEC3,
			Vector3(1000000, 1000000, 1000000))
		_add_global("sgt_player_mov", RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3.ZERO)
		_add_global("sgt_wind_direction", RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(1, 0, 0))
		_add_global("sgt_wind_movement", RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3.ZERO)
		_add_global("sgt_wind_strength", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.15)
		_add_global("sgt_wind_turbulence", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0)
		_add_global("sgt_normal_displacement", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D,
			load("res://addons/simplegrasstextured/images/normal.png"))
		_add_global("sgt_motion_texture", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D,
			load("res://addons/simplegrasstextured/images/motion.png"))
		_add_global("sgt_wind_pattern", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D,
			load("res://addons/simplegrasstextured/images/wind_pattern.png"))
	if tree.root.get_node_or_null("SimpleGrass") == null \
			and not _grass_singleton_pending:
		var singleton: Node = load(
			"res://addons/simplegrasstextured/singleton.tscn").instantiate()
		singleton.name = "SimpleGrass"
		if tree.root.is_node_ready():
			tree.root.add_child(singleton)
		else:
			# Called during scene setup (root busy): adding now errors
			# and the singleton never lands, so every grass node's
			# _ready then fails its /root/SimpleGrass lookup. Defer it;
			# callers that need it present (grass_chunks) defer too.
			_grass_singleton_pending = true
			tree.root.add_child.call_deferred(singleton)


static func _add_global(param: String, type: RenderingServer.GlobalShaderParameterType,
		value: Variant) -> void:
	# global_shader_parameter_get() errors outside the editor on GLES3 and
	# duplicate add() errors too; if the editor plugin was ever enabled it
	# wrote shader_globals/* into project.godot and the engine registers
	# them itself, so only add when no such setting exists.
	if not ProjectSettings.has_setting("shader_globals/" + param):
		RenderingServer.global_shader_parameter_add(param, type, value)


static func grass_runtime_ready() -> bool:
	return _grass_globals_ready


## Textured grass via SimpleGrassTextured: wind sway + distance
## optimisation in shader. This is THE meadow grass system
## (grass_chunks.gd owns placement + the MAX_TUFTS budget; the old
## shader kit tufts no longer scatter as a second layer).
## albedo tints the addon's grass texture toward the game's palette
## (grass_chunks GRASS_ALBEDO_* per floor; default = Verdant).
## One configured SimpleGrass node with no instances yet — the chunk
## builder (grass_chunks.gd) fills its MultiMesh per 32 m chunk.
## Distance optimisation matches the chunk rings: full size to 30 m,
## shrinking to nothing by 74 m (density cutoff ~78 m), so ring
## transitions grow/shrink instead of popping.
static func textured_grass_node(owner: Node,
		albedo := Color(0.46, 0.62, 0.36)) -> MultiMeshInstance3D:
	ensure_grass_runtime(owner.get_tree())
	var grass: MultiMeshInstance3D = load(
		"res://addons/simplegrasstextured/grass.gd").new()
	grass.set("interactive", false)
	grass.set("albedo", albedo)
	grass.set("scale_h", 0.55)
	grass.set("scale_w", 0.8)
	grass.set("grass_strength", 0.45)
	grass.set("optimization_by_distance", true)
	grass.set("optimization_dist_min", 30.0)
	grass.set("optimization_dist_max", 74.0)
	# Addon's default_mesh.tres is saved in Godot 4.6 format; supply an
	# equivalent crossed-quad tuft (1x1 m, UV.y 0 root -> 1 tip).
	grass.set("mesh", _grass_tuft_mesh())
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return grass


## Public tuft mesh for grass_chunks.gd (shared, cached).
static func grass_tuft_mesh() -> Mesh:
	return _grass_tuft_mesh()


static func textured_grass_field(parent: Node, centre: Vector3, radius: float,
		count: int, seed_v: int, avoid_rects: Array = [],
		height_fn := Callable(),
		albedo := Color(0.46, 0.62, 0.36)) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	count = clampi(count, 0, 6000)
	var grass := textured_grass_node(parent, albedo)
	grass.visibility_range_end = radius + 70.0
	grass.visibility_range_end_margin = 10.0
	parent.add_child(grass)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _grass_tuft_mesh()
	var transforms: Array = []
	var attempts := 0
	while transforms.size() < count and attempts < count * 3 + 40:
		attempts += 1
		var pos := _disc_point(rng, centre, radius)
		if _avoided(pos, avoid_rects):
			continue
		pos.y = _ground_y(height_fn, pos, centre.y)
		var s := rng.randf_range(0.7, 1.25)
		transforms.append(Transform3D(
			Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), pos))
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	grass.multimesh = mm
	return grass


static func _grass_tuft_mesh() -> Mesh:
	if _mesh_cache.has("#grass_tuft"):
		return _mesh_cache["#grass_tuft"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 2:
		var ang := float(k) * PI / 2.0
		var dir := Vector3(cos(ang), 0, sin(ang)) * 0.5
		var corners := [-dir, dir, dir + Vector3.UP, -dir + Vector3.UP]
		var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uvs[idx])
			st.set_normal(Vector3.UP)
			st.add_vertex(corners[idx])
	var mesh := st.commit()
	_mesh_cache["#grass_tuft"] = mesh
	return mesh


# --------------------------------------------------------------------- sky --
## Seamless painted panorama for the flowing sky: vertical gradient +
## cylindrical-noise cloud puffs + warm horizon glow. The addon's own
## template panorama.png is a numbered test pattern, not a sky, so the
## helper generates this instead (cached, 1024x512, ~one-time 0.5M px).
static func panorama_texture() -> Texture2D:
	if _mesh_cache.has("#panorama"):
		return _mesh_cache["#panorama"]
	var w := 1024
	var h := 512
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 1.6
	noise.fractal_octaves = 4
	var top := Color(0.10, 0.27, 0.56)
	var mid := Color(0.36, 0.55, 0.78)
	var horizon := Color(0.78, 0.84, 0.90)
	var ground := Color(0.42, 0.47, 0.42)
	for y in h:
		var v := float(y) / float(h - 1)  # 0 top .. 1 bottom
		var base: Color
		if v < 0.42:
			base = top.lerp(mid, v / 0.42)
		elif v < 0.52:
			base = mid.lerp(horizon, (v - 0.42) / 0.10)
		else:
			base = horizon.lerp(ground, clampf((v - 0.52) / 0.10, 0.0, 1.0))
		# Cloud band: strongest just above the horizon, none at zenith.
		var band := clampf(1.0 - absf(v - 0.40) / 0.22, 0.0, 1.0)
		for x in w:
			var ang := float(x) / float(w) * TAU
			var n := noise.get_noise_3d(cos(ang) * 2.2, sin(ang) * 2.2,
				v * 7.0) * 0.5 + 0.5
			var cloud := smoothstep(0.52, 0.78, n) * band * 0.85
			var col := base.lerp(Color(0.98, 0.99, 1.0), cloud)
			# Soft warm glow around the sun azimuth (u=0.25).
			var du := absf(float(x) / float(w) - 0.25)
			du = minf(du, 1.0 - du)
			var glow := exp(-du * du * 60.0) * exp(-pow(v - 0.44, 2.0) * 90.0)
			col = col.lerp(Color(1.0, 0.88, 0.66), glow * 0.55)
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_mesh_cache["#panorama"] = tex
	return tex


## Flowing Sky (ELF32bit, MIT): panorama sky shader with wind flow-map
## drift — clouds move without a skybox repaint. Returns a ready Sky;
## pass texture to override the generated panorama.
static func flowing_sky(wind_direction := Vector2(-1.0, 1.0),
		wind_intensity: float = 0.035, wind_speed: float = 0.12,
		sun_rotation := Vector2(60.0, 30.0),
		texture: Texture2D = null) -> Sky:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://addons/flowing-sky/shaders/panorama.gdshader")
	mat.set_shader_parameter("sky_texture",
		texture if texture else panorama_texture())
	mat.set_shader_parameter("wind_direction", wind_direction)
	mat.set_shader_parameter("wind_intensity", wind_intensity)
	mat.set_shader_parameter("wind_speed", wind_speed)
	mat.set_shader_parameter("sun_enabled", true)
	mat.set_shader_parameter("sun_rotation", sun_rotation)
	mat.set_shader_parameter("sun_show", true)
	var sky := Sky.new()
	sky.sky_material = mat
	sky.process_mode = Sky.PROCESS_MODE_AUTOMATIC
	return sky


## Drives the sky shader's flow_time uniform (TIME does not exist in
## Compatibility sky shaders on Godot 4.3 — shader patched, see
## docs/ASSETS.md). One tiny node, one uniform write per frame.
class FlowDriver:
	extends Node
	var material: ShaderMaterial
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		if material:
			material.set_shader_parameter("flow_time", t)


## Drop-in alternative to the ProceduralSkyMaterial in
## world_visuals.setup_environment: call after it, env keeps fog/tonemap.
## Pass parent (any in-tree node) to get the flow_time driver attached;
## without it the sky is static unless the caller updates flow_time.
static func apply_flowing_sky(env: Environment, parent: Node = null,
		wind_direction := Vector2(-1.0, 1.0),
		wind_intensity: float = 0.035, wind_speed: float = 0.12,
		sun_rotation := Vector2(60.0, 30.0)) -> void:
	env.background_mode = Environment.BG_SKY
	env.sky = flowing_sky(wind_direction, wind_intensity, wind_speed, sun_rotation)
	if parent:
		var driver := FlowDriver.new()
		driver.name = "FlowingSkyDriver"
		driver.material = env.sky.sky_material as ShaderMaterial
		parent.add_child(driver)
