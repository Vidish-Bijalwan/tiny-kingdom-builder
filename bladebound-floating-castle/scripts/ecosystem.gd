class_name BBEcosystem
extends Node3D
## Bladebound ecosystem layer (ENVIRONMENT-500 lane E4): vegetation
## orchestration, living critters, harvestable nodes and ambient sound
## zones on top of the biome plant scatter in world_visuals.gd.
##
## Coordinator hook (main.gd, ~6 lines, no other wiring needed):
##   const EcosystemRef = preload("res://scripts/ecosystem.gd")
##   var eco := EcosystemRef.new()
##   add_child(eco)
##   eco.populate(Vector3.ZERO, 80.0, "meadow", season_key, 4242,
##       {"avoid": avoid, "height_fn": height_fn})   # town island
##   eco.populate(Vector3(120, -0.7, 345), 54.0, "shore", season_key, 5151)
##   eco.add_vine_wall(ruin_wall_base, 8.0, 4.5, wall_yaw, 99)
##   # per frame / on clock change:
##   eco.set_day_factor(day_factor)      # 0 night .. 1 noon
##   eco.set_season(calendar.season_key())  # rebuilds flower patches
##   # player interaction (E key): eco.harvest_near(player.global_position)
## populate() returns colliders to append to the host collider list.
## Ambience follows the active camera automatically (auto_listener);
## set eco.listener_pos + auto_listener=false to drive it manually.
## All sound uses existing project audio with pitch variants — no new
## audio assets. Critter counts are capped for the UHD budget and every
## animated thing updates from one _process with plain math.

signal harvested(result: Dictionary)
signal harvest_ready(node: Dictionary)

const WV = preload("res://scripts/world_visuals.gd")

## Countable E4 items actually implemented in this lane (id, category,
## name). validate() proves the ids are unique; the test asserts the
## count. Keep this list honest: one entry per shipped feature.
const ITEM_CATALOG := [
	["E4-001", "palette", "forest plant palette"],
	["E4-002", "palette", "meadow plant palette"],
	["E4-003", "palette", "shore plant palette"],
	["E4-004", "palette", "mountain plant palette"],
	["E4-005", "palette", "cave plant palette"],
	["E4-006", "palette", "seasonal leaf tint shift"],
	["E4-007", "palette", "seasonal bloom density factor"],
	["E4-008", "palette", "berry ripeness by season"],
	["E4-009", "flowers", "spring flower set (snowdrop/violet/primrose/bluebell)"],
	["E4-010", "flowers", "summer flower set (poppy/daisy/cornflower/buttercup)"],
	["E4-011", "flowers", "autumn flower set (aster/marigold/heather/seedhead)"],
	["E4-012", "flowers", "winter flower set (aconite/frost seedhead)"],
	["E4-013", "flowers", "flower patch petal carpets"],
	["E4-014", "flowers", "contrasting flower centres"],
	["E4-015", "flowers", "season rebuild of flower patches"],
	["E4-016", "flowers", "clover carpets"],
	["E4-017", "flowers", "dandelion clocks"],
	["E4-018", "harvest", "berry bushes with ripe berry dots"],
	["E4-019", "harvest", "wild_berries (forest)"],
	["E4-020", "harvest", "sunberries (meadow)"],
	["E4-021", "harvest", "shoreberries (shore)"],
	["E4-022", "harvest", "frostberries (mountain)"],
	["E4-023", "harvest", "herb nodes with glowing buds"],
	["E4-024", "harvest", "three herb types per scatter"],
	["E4-025", "harvest", "herb ground ring marker"],
	["E4-026", "harvest", "harvest_near interaction + yield data"],
	["E4-027", "harvest", "berries/buds hide on harvest"],
	["E4-028", "harvest", "respawn timers restore nodes"],
	["E4-029", "forest-floor", "fallen logs with pale end caps"],
	["E4-030", "forest-floor", "moss strip on fallen logs"],
	["E4-031", "forest-floor", "shelf mushrooms on logs"],
	["E4-032", "forest-floor", "stumps with ringed tops"],
	["E4-033", "forest-floor", "stump root flares"],
	["E4-034", "ruins", "vine stems zig-zag up ruin walls"],
	["E4-035", "ruins", "vine leaf cards denser at top"],
	["E4-036", "ruins", "hanging vine tendrils"],
	["E4-037", "ruins", "vine flowers"],
	["E4-038", "ruins", "vine spiralling a pillar"],
	["E4-039", "rocks", "moss caps on north side of rocks"],
	["E4-040", "rocks", "lichen crusts (mint/orange/grey)"],
	["E4-041", "shore", "reeds at the waterline"],
	["E4-042", "shore", "cattails among reeds"],
	["E4-043", "shore", "lily pads"],
	["E4-044", "shore", "lily blooms"],
	["E4-045", "shore", "underwater kelp ribbons"],
	["E4-046", "shore", "shore grass tufts"],
	["E4-047", "mountain", "alpine cushion plants"],
	["E4-048", "mountain", "pine saplings"],
	["E4-049", "cave", "glowcap mushroom clusters"],
	["E4-050", "cave", "cave moss floor discs"],
	["E4-051", "cave", "hanging moss strands"],
	["E4-052", "critters", "fireflies gated to dusk/night"],
	["E4-053", "critters", "butterflies with flapping wings"],
	["E4-054", "critters", "butterfly wander around flower patches"],
	["E4-055", "critters", "bees orbiting flower anchors"],
	["E4-056", "critters", "bee wing flutter + striped bodies"],
	["E4-057", "critters", "bird flock in V formation"],
	["E4-058", "critters", "bird flap/glide cycles circling"],
	["E4-059", "critters", "fish jumps on parabolic arcs"],
	["E4-060", "critters", "expanding fish jump rings"],
	["E4-061", "critters", "frogs at shore anchors"],
	["E4-062", "critters", "frog throat-sac croak pulse"],
	["E4-063", "critters", "day/night critter visibility gating"],
	["E4-064", "sound", "forest birds zone (amb_birds_day)"],
	["E4-065", "sound", "meadow birds zone (pitch variant)"],
	["E4-066", "sound", "river zone (amb_river)"],
	["E4-067", "sound", "shore lap zone (river pitch variant)"],
	["E4-068", "sound", "wind zone (amb_wind)"],
	["E4-069", "sound", "mountain wind zone (pitch variant)"],
	["E4-070", "sound", "cave drips one-shots (water pitch variant)"],
	["E4-071", "sound", "cave air zone (wind pitch variant)"],
	["E4-072", "sound", "night crickets zone"],
	["E4-073", "sound", "owl hoots at night (pitch variant)"],
	["E4-074", "sound", "frog chorus at dusk (pitch variant)"],
	["E4-075", "sound", "bee buzz zone (pitch variant)"],
	["E4-076", "sound", "distance falloff + day/night gating"],
	["E4-077", "sound", "one-shot pitch jitter + intervals"],
	["E4-078", "hooks", "populate() per-biome one-call hook"],
	["E4-079", "hooks", "summary() counts for HUD/debug"],
	["E4-080", "hooks", "auto camera listener for ambience"],
]

## Ambient sound zone definitions. Every stream is an existing project
## asset; character comes from pitch/volume/gating, not new recordings.
const SOUND_ZONE_DEFS := {
	"forest_birds": {"stream": "res://assets/audio/ambience/amb_birds_day.ogg",
		"pitch": 1.0, "volume_db": -17.0, "radius": 60.0, "loop": true,
		"gate": "day"},
	"meadow_birds": {"stream": "res://assets/audio/ambience/amb_birds_day.ogg",
		"pitch": 1.14, "volume_db": -19.0, "radius": 55.0, "loop": true,
		"gate": "day"},
	"river": {"stream": "res://assets/audio/ambience/amb_river.ogg",
		"pitch": 1.0, "volume_db": -15.0, "radius": 48.0, "loop": true,
		"gate": "always"},
	"shore_lap": {"stream": "res://assets/audio/ambience/amb_river.ogg",
		"pitch": 0.82, "volume_db": -18.0, "radius": 42.0, "loop": true,
		"gate": "always"},
	"wind": {"stream": "res://assets/audio/ambience/amb_wind.ogg",
		"pitch": 1.0, "volume_db": -21.0, "radius": 90.0, "loop": true,
		"gate": "always"},
	"mountain_wind": {"stream": "res://assets/audio/ambience/amb_wind.ogg",
		"pitch": 0.78, "volume_db": -16.0, "radius": 80.0, "loop": true,
		"gate": "always"},
	"cave_air": {"stream": "res://assets/audio/ambience/amb_wind.ogg",
		"pitch": 0.55, "volume_db": -24.0, "radius": 36.0, "loop": true,
		"gate": "always"},
	"cave_drips": {"stream": "res://assets/audio/sfx/footstep_water_0.ogg",
		"pitch": 1.75, "volume_db": -13.0, "radius": 26.0, "loop": false,
		"gate": "always", "interval": Vector2(2.5, 6.0)},
	"night_crickets": {"stream": "res://assets/audio/ambience/amb_crickets_night.ogg",
		"pitch": 1.0, "volume_db": -18.0, "radius": 65.0, "loop": true,
		"gate": "night"},
	"owl": {"stream": "res://assets/audio/sfx/bark_grunt_0.ogg",
		"pitch": 0.42, "volume_db": -14.0, "radius": 70.0, "loop": false,
		"gate": "night", "interval": Vector2(9.0, 18.0)},
	"frog_chorus": {"stream": "res://assets/audio/sfx/bark_grunt_1.ogg",
		"pitch": 0.68, "volume_db": -16.0, "radius": 40.0, "loop": false,
		"gate": "dusk", "interval": Vector2(3.0, 7.0)},
	"bee_buzz": {"stream": "res://assets/audio/sfx/dash_slash.ogg",
		"pitch": 0.30, "volume_db": -27.0, "radius": 13.0, "loop": true,
		"gate": "day"},
}

const BUTTERFLY_COLORS := [Color(0.95, 0.55, 0.20), Color(0.55, 0.65, 0.98),
	Color(0.95, 0.85, 0.35), Color(0.92, 0.55, 0.75), Color(0.96, 0.94, 0.88)]
const MAX_CRITTERS := 96

var season := "summer"
var day_factor := 1.0  # 0 = night, 1 = noon (host clock feeds this)
var listener_pos := Vector3.ZERO
var auto_listener := true

var _time := 0.0
var _rng := RandomNumberGenerator.new()
var _counts := {}
var _harvest_nodes: Array = []
var _sound_zones: Array = []
var _critters: Array = []
var _flower_specs: Array = []
var _firefly_nodes: Array = []
var _mat_cache := {}
var _amb_t := 0.0
var _zone_seq := 0
## Terrain heightfield sampler from populate() opts (x, z) -> ground Y.
## Bird flight altitude is ground + offset along the flock path; without
## a sampler (standalone vignettes) the populate centre Y is the ground.
var _height_fn := Callable()


func _ready() -> void:
	_rng.seed = 20261220


static func catalog_count() -> int:
	return ITEM_CATALOG.size()


## Static sanity: catalog ids unique, every sound stream exists, all
## five biome palettes and four seasonal flower sets present.
static func validate() -> Array:
	var errors: Array = []
	var seen := {}
	for entry in ITEM_CATALOG:
		if seen.has(entry[0]):
			errors.append("duplicate catalog id " + str(entry[0]))
		seen[entry[0]] = true
	for kind in SOUND_ZONE_DEFS:
		var path: String = SOUND_ZONE_DEFS[kind]["stream"]
		if not ResourceLoader.exists(path):
			errors.append("missing audio asset " + path)
	for biome in ["forest", "meadow", "shore", "mountain", "cave"]:
		if not WV.BIOME_PALETTES.has(biome):
			errors.append("missing biome palette " + biome)
	for s in ["spring", "summer", "autumn", "winter"]:
		if not WV.SEASON_FLOWERS.has(s):
			errors.append("missing seasonal flowers " + s)
	return errors


## One-call biome population: undergrowth + seasonal flower patches +
## critters + ambient sound zones. Safe to call once per biome/area;
## everything appends. opts: avoid, height_fn, density, critters (bool),
## sounds (bool), flowers (patch count override), ceiling_y (cave).
## Returns {counts, colliders, harvest_nodes, anchors, biome, season}.
func populate(centre: Vector3, radius: float, biome: String,
		season_key: String = "summer", seed_v: int = 1,
		opts: Dictionary = {}) -> Dictionary:
	season = season_key
	if opts.get("height_fn") is Callable:
		_height_fn = opts["height_fn"]
	var under: Dictionary = WV.biome_undergrowth(self, centre, radius,
		biome, season_key, seed_v, opts)
	for key in under["counts"]:
		_counts[key] = int(_counts.get(key, 0)) + int(under["counts"][key])
	for node in under["harvest_nodes"]:
		_register_harvest(node)
	var anchors: Dictionary = under["anchors"]
	# Seasonal flower patches (cave grows glowcaps instead).
	var patch_default := {"meadow": 14, "forest": 6, "mountain": 5,
		"shore": 4, "cave": 0}
	var patches := int(opts.get("flowers",
		patch_default.get(str(under["biome"]), 6)))
	if patches > 0:
		var flower_centre := centre
		var flower_radius := radius * 0.85
		if str(under["biome"]) == "shore":
			# Bank strip only — patches must not land in the water.
			flower_centre = centre + Vector3(radius + 7.0, 0.35, 0)
			flower_radius = minf(radius * 0.35, 9.0)
		var spec := {"centre": flower_centre, "radius": flower_radius,
			"patches": patches, "seed": seed_v + 31,
			"biome": str(under["biome"]), "opts": opts}
		_build_flower_spec(spec)
		anchors["butterfly"] = spec["centres"]
		anchors["bee"] = spec["centres"]
	if bool(opts.get("critters", true)):
		_spawn_critters(str(under["biome"]), centre, radius, anchors,
			seed_v, opts)
	if bool(opts.get("sounds", true)):
		_spawn_sound_zones(str(under["biome"]), centre, radius, anchors)
	_apply_day_gating()
	return {"counts": (under["counts"] as Dictionary).duplicate(),
		"colliders": under["colliders"],
		"harvest_nodes": under["harvest_nodes"], "anchors": anchors,
		"biome": under["biome"], "season": season_key}


func _build_flower_spec(spec: Dictionary) -> void:
	var fopts: Dictionary = (spec["opts"] as Dictionary).duplicate()
	fopts["biome"] = spec["biome"]
	var built: Dictionary = WV.flower_patches(self, spec["centre"],
		float(spec["radius"]), int(spec["patches"]), season,
		int(spec["seed"]), fopts)
	spec["root"] = built["root"]
	spec["centres"] = built["centres"]
	spec["flowers"] = int(built["flowers"])
	spec["patch_count"] = int(built["patches"])
	_counts["flowers"] = int(_counts.get("flowers", 0)) + int(built["flowers"])
	_counts["flower_patches"] = int(_counts.get("flower_patches", 0)) \
		+ int(built["patches"])
	if not _flower_specs.has(spec):
		_flower_specs.append(spec)


## Season change: flower patches rebuild in the new seasonal set
## (spring violets -> summer poppies -> autumn asters -> winter sparse).
func set_season(season_key: String) -> void:
	if season_key == season or not WV.SEASON_FLOWERS.has(season_key):
		season = season_key if WV.SEASON_FLOWERS.has(season_key) else season
		return
	season = season_key
	for spec in _flower_specs:
		_counts["flowers"] = int(_counts.get("flowers", 0)) \
			- int(spec.get("flowers", 0))
		_counts["flower_patches"] = int(_counts.get("flower_patches", 0)) \
			- int(spec.get("patch_count", 0))
		var old_root: Node = spec.get("root", null)
		if old_root and is_instance_valid(old_root):
			old_root.queue_free()
		_build_flower_spec(spec)


## Ruin vines (thin wrappers so the coordinator only talks to ecosystem).
func add_vine_wall(base_pos: Vector3, width: float, height: float,
		yaw: float, seed_v: int = 99) -> Dictionary:
	var built: Dictionary = WV.vine_wall(self, base_pos, width, height,
		yaw, seed_v, {"season": season})
	_counts["vine_walls"] = int(_counts.get("vine_walls", 0)) + 1
	_counts["vine_leaves"] = int(_counts.get("vine_leaves", 0)) \
		+ int(built["leaves"])
	return built


func add_vine_pillar(pos: Vector3, pillar_radius: float, height: float,
		seed_v: int = 98) -> Dictionary:
	var built: Dictionary = WV.vine_pillar(self, pos, pillar_radius,
		height, seed_v, {"season": season})
	_counts["vine_pillars"] = int(_counts.get("vine_pillars", 0)) + 1
	_counts["vine_leaves"] = int(_counts.get("vine_leaves", 0)) \
		+ int(built["leaves"])
	return built


# ------------------------------------------------------------- harvest --

func _register_harvest(node: Dictionary) -> void:
	node["id"] = "harvest_%d" % _harvest_nodes.size()
	# Capture berry/bud instance transforms so harvest can hide and
	# respawn can restore exactly what was scattered.
	# Exact scattered transforms come back from world_visuals;
	# MultiMesh readback returns zeros in headless/dummy rendering.
	node["saved_xf"] = (node.get("berry_xf", []) as Array).duplicate()
	_harvest_nodes.append(node)


func harvest_nodes() -> Array:
	return _harvest_nodes


func nearest_harvest(pos: Vector3, max_dist: float = 2.6) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_dist
	for node in _harvest_nodes:
		var d := pos.distance_to(node["pos"])
		if d < best_d:
			best_d = d
			best = node
	return best


## Player interaction hook: harvest the nearest ready node in reach.
## Returns {ok, item, yield, kind, pos} or {ok:false, reason, ...}.
func harvest_near(pos: Vector3, max_dist: float = 2.6) -> Dictionary:
	var node := nearest_harvest(pos, max_dist)
	if node.is_empty():
		return {"ok": false, "reason": "nothing_in_reach"}
	if not bool(node.get("ready", true)):
		return {"ok": false, "reason": "depleted", "item": node["item"],
			"respawn_in": float(node.get("timer", 0.0))}
	node["ready"] = false
	node["timer"] = float(node.get("respawn_s", 180.0))
	_set_node_visible(node, false)
	var result := {"ok": true, "item": node["item"],
		"yield": int(node["yield"]), "kind": node["kind"],
		"pos": node["pos"], "id": node["id"]}
	harvested.emit(result)
	return result


func _set_node_visible(node: Dictionary, visible: bool) -> void:
	var mmi: MultiMeshInstance3D = node.get("berry_mmi", null)
	if mmi == null or mmi.multimesh == null:
		return
	var saved: Array = node.get("saved_xf", [])
	for i in saved.size():
		var xf: Transform3D = saved[i]
		if not visible:
			xf = Transform3D(xf.basis.scaled(Vector3.ONE * 0.001),
				xf.origin)
		mmi.multimesh.set_instance_transform(int(node["berry_start"]) + i, xf)


# -------------------------------------------------------------- critters --

func _mat(color: Color, emission: float = 0.0,
		alpha: float = 1.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [color.to_html(), emission, alpha]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.roughness = 0.9
	m.metallic_specular = 0.12
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_mat_cache[key] = m
	return m


func _part(parent: Node, mesh: Mesh, pos: Vector3,
		scale_v: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scale_v
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _sphere(radius: float, color: Color, emission: float = 0.0) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 6
	mesh.material = _mat(color, emission)
	return mesh


func _box(size: Vector3, color: Color, alpha: float = 1.0) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(color, 0.0, alpha)
	return mesh


func _spawn_critters(biome: String, centre: Vector3, radius: float,
		anchors: Dictionary, seed_v: int, opts: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v + 4242
	var density := clampf(float(opts.get("density", 1.0)), 0.0, 2.0)
	var plan := {"forest": {"butterfly": 6, "bee": 6, "bird": 5, "firefly": 48},
		"meadow": {"butterfly": 10, "bee": 14, "bird": 7, "firefly": 24},
		"shore": {"butterfly": 4, "bee": 4, "frog": 6, "fish": 4,
			"firefly": 20},
		"mountain": {"butterfly": 3, "bird": 9},
		"cave": {"firefly": 24}}
	var kinds: Dictionary = plan.get(biome, {})
	# One flock per populate: shared altitude offset, orbit radius and
	# clock, so the V holds together. (Per-bird random centre heights
	# scattered the formation vertically by up to 6 m.)
	var flock := {"altitude": rng.randf_range(13.0, 17.0),
		"radius": clampf(radius * 0.75, 18.0, 55.0),
		"phase0": rng.randf() * TAU,
		"dir": 1.0 if rng.randf() < 0.5 else -1.0}
	for kind in kinds:
		var n := int(round(float(kinds[kind]) * density))
		for i in n:
			if _critters.size() >= MAX_CRITTERS and kind != "firefly":
				break
			match kind:
				"butterfly":
					_spawn_butterfly(_anchor(anchors, "butterfly", centre, rng),
						rng)
				"bee":
					_spawn_bee(_anchor(anchors, "bee", centre, rng), rng)
				"bird":
					_spawn_bird(centre, i, rng, flock)
				"frog":
					_spawn_frog(_anchor(anchors, "frog", centre, rng),
						centre, rng)
				"fish":
					_spawn_fish(_anchor(anchors, "fish", centre, rng), rng)
				"firefly":
					if i == 0:
						var ff: CPUParticles3D = WV.fireflies(self,
							centre + Vector3(0, 0.6, 0),
							minf(radius, 34.0), n)
						ff.name = "EcosystemFireflies"
						_firefly_nodes.append(ff)
						_counts["fireflies"] = int(_counts.get(
							"fireflies", 0)) + n


func _anchor(anchors: Dictionary, key: String, fallback: Vector3,
		rng: RandomNumberGenerator) -> Vector3:
	var list: Array = anchors.get(key, [])
	if list.is_empty():
		return fallback
	return list[rng.randi_range(0, list.size() - 1)]


func _spawn_butterfly(anchor: Vector3, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.name = "Butterfly"
	root.set_meta("wv_no_batch", true)  # batcher must not merge critters
	add_child(root)
	var color: Color = BUTTERFLY_COLORS[rng.randi_range(
		0, BUTTERFLY_COLORS.size() - 1)]
	_part(root, _sphere(0.035, Color(0.16, 0.12, 0.10)), Vector3.ZERO,
		Vector3(0.8, 0.8, 2.4))
	var wings: Array = []
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		root.add_child(pivot)
		_part(pivot, _box(Vector3(0.20, 0.008, 0.15), color, 0.92),
			Vector3(side * 0.11, 0.01, 0))
		wings.append(pivot)
	_critters.append({"kind": "butterfly", "root": root, "anchor": anchor,
		"phase": rng.randf() * TAU, "radius": rng.randf_range(2.5, 6.0),
		"wing_l": wings[0], "wing_r": wings[1]})
	_counts["butterflies"] = int(_counts.get("butterflies", 0)) + 1


func _spawn_bee(anchor: Vector3, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.name = "Bee"
	root.set_meta("wv_no_batch", true)  # batcher must not merge critters
	add_child(root)
	_part(root, _sphere(0.065, Color(0.95, 0.72, 0.18)), Vector3.ZERO,
		Vector3(0.9, 0.9, 1.35))
	_part(root, _sphere(0.062, Color(0.14, 0.11, 0.08)),
		Vector3(0, 0, 0.015), Vector3(0.95, 0.95, 0.45))
	var wings: Array = []
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(0, 0.05, 0)
		root.add_child(pivot)
		_part(pivot, _box(Vector3(0.11, 0.004, 0.06),
			Color(0.95, 0.97, 1.0), 0.45), Vector3(side * 0.06, 0, 0))
		wings.append(pivot)
	_critters.append({"kind": "bee", "root": root, "anchor": anchor,
		"phase": rng.randf() * TAU, "radius": rng.randf_range(0.8, 2.2),
		"speed": rng.randf_range(1.6, 2.6),
		"wing_l": wings[0], "wing_r": wings[1]})
	_counts["bees"] = int(_counts.get("bees", 0)) + 1


func _spawn_bird(centre: Vector3, index: int,
		rng: RandomNumberGenerator, flock: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "Bird"
	root.set_meta("wv_no_batch", true)  # batcher must not merge critters
	add_child(root)
	var body_color := Color(0.30, 0.38, 0.50).lerp(Color(0.55, 0.48, 0.40),
		rng.randf())
	_part(root, _sphere(0.16, body_color), Vector3.ZERO,
		Vector3(0.85, 0.8, 1.9))
	_part(root, _sphere(0.10, body_color.lightened(0.15)),
		Vector3(0, 0.05, -0.30))
	_part(root, _box(Vector3(0.16, 0.02, 0.22), body_color.darkened(0.2)),
		Vector3(0, 0.02, 0.36))
	var wings: Array = []
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		root.add_child(pivot)
		_part(pivot, _box(Vector3(0.62, 0.015, 0.24),
			body_color.darkened(0.12)), Vector3(side * 0.34, 0.04, 0))
		wings.append(pivot)
	# V formation slot: leader at 0, pairs trailing out and back.
	var row := float((index + 1) / 2)
	var side_sign := 1.0 if index % 2 == 1 else -1.0
	var slot := Vector3(side_sign * row * 1.5, row * 0.25, row * 1.7)
	if index == 0:
		slot = Vector3.ZERO
	var bird := {"kind": "bird", "root": root,
		# Centre XZ + fallback ground Y only: flight altitude is the
		# heightfield under the bird + flock altitude, sampled per step.
		# (A flat centre.y + 13..19 put the forest flock, centre terrain
		# ~19 m and path max ~27 m, underground / inside the hillside.)
		"centre": centre, "phase": rng.randf() * TAU,
		"radius": float(flock["radius"]),
		"altitude": float(flock["altitude"]),
		"phase0": float(flock["phase0"]), "dir": float(flock["dir"]),
		"slot": slot, "wing_l": wings[0], "wing_r": wings[1]}
	_critters.append(bird)
	# Airborne from birth: never sit at the origin (town ground) while
	# the distance cull in advance_time() skips far flocks.
	_step_bird(bird)
	_counts["birds"] = int(_counts.get("birds", 0)) + 1


func _spawn_frog(anchor: Vector3, water_centre: Vector3,
		rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.name = "Frog"
	root.set_meta("wv_no_batch", true)  # batcher must not merge critters
	root.position = anchor + Vector3(0, 0.10, 0)
	add_child(root)
	var green := Color(0.28, 0.55, 0.24).lerp(Color(0.45, 0.62, 0.28),
		rng.randf())
	_part(root, _sphere(0.17, green), Vector3.ZERO, Vector3(1.0, 0.72, 1.15))
	var throat := _part(root, _sphere(0.10, Color(0.88, 0.90, 0.70)),
		Vector3(0, -0.03, -0.15), Vector3(0.9, 0.7, 0.9))
	for side in [-1.0, 1.0]:
		_part(root, _sphere(0.045, Color(0.95, 0.93, 0.85)),
			Vector3(side * 0.09, 0.12, -0.12))
		_part(root, _sphere(0.022, Color(0.08, 0.08, 0.08)),
			Vector3(side * 0.09, 0.13, -0.16))
		_part(root, _sphere(0.09, green.darkened(0.15)),
			Vector3(side * 0.17, -0.05, 0.10), Vector3(0.6, 0.5, 1.2))
	if root.position.distance_to(water_centre) > 0.5:
		root.look_at(Vector3(water_centre.x, root.position.y,
			water_centre.z), Vector3.UP)
	_critters.append({"kind": "frog", "root": root, "anchor": anchor,
		"phase": rng.randf() * TAU, "throat": throat,
		"croak_t": rng.randf_range(2.0, 7.0), "croak_pulse": 0.0})
	_counts["frogs"] = int(_counts.get("frogs", 0)) + 1


func _spawn_fish(anchor: Vector3, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.name = "Fish"
	root.set_meta("wv_no_batch", true)  # batcher must not merge critters
	root.visible = false
	add_child(root)
	var silver := Color(0.62, 0.72, 0.78).lerp(Color(0.45, 0.62, 0.72),
		rng.randf())
	_part(root, _sphere(0.14, silver, 0.08), Vector3.ZERO,
		Vector3(0.55, 0.75, 2.0))
	_part(root, _box(Vector3(0.02, 0.20, 0.16), silver.darkened(0.2)),
		Vector3(0, 0, 0.32))
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.92, 0.97, 0.98, 0.55)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var torus := TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.50
	torus.rings = 24
	torus.ring_segments = 6
	torus.material = ring_mat
	var ring := MeshInstance3D.new()
	ring.name = "FishJumpRing"
	ring.set_meta("wv_no_batch", true)
	ring.mesh = torus
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	add_child(ring)
	_critters.append({"kind": "fish", "root": root, "anchor": anchor,
		"phase": rng.randf_range(0.0, 6.0), "period": rng.randf_range(6.0, 11.0),
		"ring": ring, "ring_mat": ring_mat,
		"dir": Vector3(cos(rng.randf() * TAU), 0, sin(rng.randf() * TAU))})
	_counts["fish"] = int(_counts.get("fish", 0)) + 1


## Force the next fish jump / frog croak now (interaction + test hook).
func trigger_fish_jump() -> bool:
	for c in _critters:
		if c["kind"] == "fish":
			c["phase"] = 0.0
			return true
	return false


func trigger_frog_croak() -> bool:
	for c in _critters:
		if c["kind"] == "frog":
			c["croak_pulse"] = 1.0
			return true
	return false


# ---------------------------------------------------------- sound zones --

func _spawn_sound_zones(biome: String, centre: Vector3, radius: float,
		anchors: Dictionary) -> void:
	match biome:
		"forest":
			add_sound_zone("forest_birds", centre + Vector3(0, 6, 0))
			add_sound_zone("wind", centre + Vector3(0, 10, 0))
			add_sound_zone("night_crickets", centre)
			add_sound_zone("owl", centre + Vector3(radius * 0.4, 7, -radius * 0.3))
		"meadow":
			add_sound_zone("meadow_birds", centre + Vector3(0, 5, 0))
			add_sound_zone("wind", centre + Vector3(0, 10, 0))
			add_sound_zone("night_crickets", centre)
			var bee_at: Vector3 = _anchor(anchors, "bee", centre, _rng)
			add_sound_zone("bee_buzz", bee_at + Vector3(0, 0.8, 0))
		"shore":
			add_sound_zone("shore_lap", centre)
			add_sound_zone("river", centre + Vector3(radius * 0.5, 1, 0))
			add_sound_zone("frog_chorus",
				centre + Vector3(radius * 0.9, 0.5, 0))
			add_sound_zone("night_crickets",
				centre + Vector3(-radius * 0.9, 0.5, 0))
		"mountain":
			add_sound_zone("mountain_wind", centre + Vector3(0, 8, 0))
			add_sound_zone("forest_birds", centre + Vector3(0, 6, 0),
				{"pitch": 0.92, "volume_db": -22.0})
		"cave":
			add_sound_zone("cave_drips", centre + Vector3(3, 2.5, 0))
			add_sound_zone("cave_drips", centre + Vector3(-4, 2.5, 2))
			add_sound_zone("cave_air", centre + Vector3(0, 2, 0))


## Add one ambient zone; overrides may set pitch/volume_db/radius.
## Returns the zone Dictionary (kind, pos, player, play_count, ...).
func add_sound_zone(kind: String, pos: Vector3,
		overrides: Dictionary = {}) -> Dictionary:
	var def: Dictionary = SOUND_ZONE_DEFS.get(kind, {})
	if def.is_empty():
		return {}
	var player := AudioStreamPlayer3D.new()
	_zone_seq += 1
	player.name = "AmbZone_%s_%d" % [kind, _zone_seq]
	player.position = pos
	var stream: AudioStream = load(str(def["stream"]))
	if stream and bool(def["loop"]) and stream is AudioStreamOggVorbis:
		var dup := (stream as AudioStreamOggVorbis).duplicate() \
			as AudioStreamOggVorbis
		dup.loop = true
		stream = dup
	player.stream = stream
	player.pitch_scale = float(overrides.get("pitch", def["pitch"]))
	player.max_distance = float(overrides.get("radius", def["radius"])) * 1.7
	player.unit_size = 6.0
	player.volume_db = -60.0
	if AudioServer.get_bus_index("Ambient") >= 0:
		player.bus = "Ambient"
	add_child(player)
	var zone := {"kind": kind, "pos": pos, "player": player,
		"pitch": player.pitch_scale,
		"volume_db": float(overrides.get("volume_db", def["volume_db"])),
		"radius": float(overrides.get("radius", def["radius"])),
		"loop": bool(def["loop"]), "gate": str(def["gate"]),
		"interval": def.get("interval", Vector2(4.0, 9.0)),
		"timer": _rng.randf_range(1.0, 4.0), "play_count": 0,
		"gate_factor": 0.0, "audible_db": -60.0}
	_sound_zones.append(zone)
	_counts["sound_zones"] = int(_counts.get("sound_zones", 0)) + 1
	return zone


func sound_zones() -> Array:
	return _sound_zones


static func gate_factor(gate: String, day: float) -> float:
	match gate:
		"day":
			return smoothstep(0.22, 0.55, day)
		"night":
			return 1.0 - smoothstep(0.12, 0.45, day)
		"dusk":
			return clampf(1.0 - absf(day - 0.32) / 0.30, 0.0, 1.0)
	return 1.0


## Recompute zone volumes from listener distance + day/night gating and
## start/stop loops. Called automatically ~4x/s; also public so the
## host can force it after a teleport.
func update_ambience(listener: Vector3) -> void:
	listener_pos = listener
	for zone in _sound_zones:
		var gate := gate_factor(str(zone["gate"]), day_factor)
		zone["gate_factor"] = gate
		var dist := listener.distance_to(zone["pos"])
		var falloff := clampf(1.0 - dist / float(zone["radius"]), 0.0, 1.0)
		var level := falloff * gate
		var db := -60.0
		if level > 0.001:
			db = clampf(float(zone["volume_db"])
				+ 24.0 * log(level) / log(10.0), -60.0, 0.0)
		zone["audible_db"] = db
		var player: AudioStreamPlayer3D = zone["player"]
		if bool(zone["loop"]):
			player.volume_db = db
			if level > 0.02 and not player.playing:
				player.play()
			elif level <= 0.005 and player.playing:
				player.stop()


# ------------------------------------------------------------ day/night --

func set_day_factor(value: float) -> void:
	day_factor = clampf(value, 0.0, 1.0)
	_apply_day_gating()


func _apply_day_gating() -> void:
	var day_critters := day_factor > 0.18
	for c in _critters:
		var root: Node3D = c["root"]
		match str(c["kind"]):
			"butterfly", "bee", "bird":
				root.visible = day_critters
			"frog":
				root.visible = true
			"fish":
				pass  # visibility driven by the jump cycle
	for ff in _firefly_nodes:
		(ff as CPUParticles3D).emitting = day_factor < 0.45


# --------------------------------------------------------------- update --

func _process(delta: float) -> void:
	advance_time(delta)


## Deterministic step (also the test hook): critters, respawn timers,
## one-shot ambience scheduling, throttled ambience volumes.
func advance_time(delta: float) -> void:
	_time += delta
	for node in _harvest_nodes:
		if not bool(node.get("ready", true)):
			node["timer"] = float(node.get("timer", 0.0)) - delta
			if float(node["timer"]) <= 0.0:
				node["ready"] = true
				_set_node_visible(node, true)
				harvest_ready.emit(node)
	for c in _critters:
		# B3: critters far from the listener do not tick (butterfly/bee
		# wing math every frame for an invisible anchor is pure waste).
		var anchor: Vector3 = c.get("anchor", c.get("centre", Vector3.ZERO))
		if anchor.distance_squared_to(listener_pos) > 110.0 * 110.0:
			continue
		match str(c["kind"]):
			"butterfly":
				_step_butterfly(c)
			"bee":
				_step_bee(c)
			"bird":
				_step_bird(c)
			"frog":
				_step_frog(c, delta)
			"fish":
				_step_fish(c, delta)
	# One-shot zones (drips, owl, frog chorus).
	for zone in _sound_zones:
		if bool(zone["loop"]):
			continue
		zone["timer"] = float(zone["timer"]) - delta
		if float(zone["timer"]) <= 0.0:
			var iv: Vector2 = zone["interval"]
			zone["timer"] = _rng.randf_range(iv.x, iv.y)
			var gate := gate_factor(str(zone["gate"]), day_factor)
			var dist := listener_pos.distance_to(zone["pos"])
			if gate > 0.25 and dist < float(zone["radius"]):
				var player: AudioStreamPlayer3D = zone["player"]
				player.pitch_scale = float(zone["pitch"]) \
					* _rng.randf_range(0.92, 1.08)
				player.volume_db = float(zone["audible_db"]) \
					if float(zone["audible_db"]) > -59.0 \
					else float(zone["volume_db"]) - 8.0
				player.play()
				zone["play_count"] = int(zone["play_count"]) + 1
				zone["last_played"] = _time
	_amb_t -= delta
	if _amb_t <= 0.0:
		_amb_t = 0.25
		if auto_listener and is_inside_tree():
			var cam := get_viewport().get_camera_3d()
			if cam:
				listener_pos = cam.global_position
		update_ambience(listener_pos)


func _face(root: Node3D, target: Vector3) -> void:
	if root.global_position.distance_squared_to(target) > 0.0004:
		root.look_at(target, Vector3.UP)


func _step_butterfly(c: Dictionary) -> void:
	var root: Node3D = c["root"]
	if not root.visible:
		return
	var t := _time
	var ph := float(c["phase"])
	var r := float(c["radius"])
	var anchor: Vector3 = c["anchor"]
	var pos := anchor + Vector3(sin(t * 0.37 + ph) * r,
		1.05 + sin(t * 1.7 + ph) * 0.35, cos(t * 0.29 + ph * 1.3) * r)
	var ahead := anchor + Vector3(sin((t + 0.12) * 0.37 + ph) * r,
		1.05 + sin((t + 0.12) * 1.7 + ph) * 0.35,
		cos((t + 0.12) * 0.29 + ph * 1.3) * r)
	root.position = pos
	_face(root, ahead)
	var flap := 0.20 + sin(t * 13.0 + ph) * 0.85
	(c["wing_l"] as Node3D).rotation.z = flap
	(c["wing_r"] as Node3D).rotation.z = -flap


func _step_bee(c: Dictionary) -> void:
	var root: Node3D = c["root"]
	if not root.visible:
		return
	var t := _time * float(c["speed"]) + float(c["phase"])
	var r := float(c["radius"])
	var anchor: Vector3 = c["anchor"]
	root.position = anchor + Vector3(cos(t) * r,
		0.75 + sin(_time * 3.1 + float(c["phase"])) * 0.22, sin(t) * r)
	_face(root, anchor + Vector3(cos(t + 0.15) * r, root.position.y,
		sin(t + 0.15) * r))
	var flap := sin(_time * 42.0 + float(c["phase"])) * 0.55
	(c["wing_l"] as Node3D).rotation.z = 0.35 + flap
	(c["wing_r"] as Node3D).rotation.z = -0.35 - flap


## Ground Y at (x, z) from the host heightfield sampler, or the
## populate centre Y when no sampler was given (flat vignettes).
func _ground_y_at(x: float, z: float, fallback: float) -> float:
	if _height_fn.is_valid():
		return float(_height_fn.call(x, z))
	return fallback


func _step_bird(c: Dictionary) -> void:
	var root: Node3D = c["root"]
	if not root.visible:
		return
	# Whole flock shares one circling clock; slots keep the V shape.
	var dir_sign := float(c.get("dir", 1.0))
	var a := float(c.get("phase0", 0.0)) + _time * 0.14 * dir_sign
	var centre: Vector3 = c["centre"]
	var r := float(c["radius"])
	var tangent := Vector3(-sin(a), 0, cos(a)) * dir_sign
	var basis := Basis.looking_at(tangent, Vector3.UP)
	var pos := centre + Vector3(cos(a) * r, 0, sin(a) * r) \
		+ basis * (c["slot"] as Vector3)
	# Altitude = heightfield under the bird + flock offset. Sample the
	# path ahead too (two look-ahead points on the orbit) and take the
	# max, so the flock climbs before a hillside instead of clipping
	# through it; bob/slot stay far above the clearance floor.
	var ground := _ground_y_at(pos.x, pos.z, centre.y)
	for lead in [0.07, 0.14]:
		var la: float = a + float(lead) * dir_sign
		ground = maxf(ground, _ground_y_at(
			centre.x + cos(la) * r, centre.z + sin(la) * r, centre.y))
	pos.y = ground + float(c.get("altitude", 15.0)) \
		+ (c["slot"] as Vector3).y \
		+ sin(_time * 0.5 + float(c["phase"])) * 0.8
	root.position = pos
	_face(root, root.position + tangent)
	root.rotate_object_local(Vector3.FORWARD, -0.28 * dir_sign)
	var glide := 0.12 + 0.80 * maxf(0.0, sin(_time * 0.45
		+ float(c["phase"])))
	var flap := sin(_time * 7.0 + float(c["phase"])) * glide
	(c["wing_l"] as Node3D).rotation.z = flap
	(c["wing_r"] as Node3D).rotation.z = -flap


func _step_frog(c: Dictionary, delta: float) -> void:
	c["croak_t"] = float(c["croak_t"]) - delta
	if float(c["croak_t"]) <= 0.0:
		c["croak_t"] = _rng.randf_range(3.0, 8.0)
		if day_factor < 0.55:
			c["croak_pulse"] = 1.0
	var pulse := float(c.get("croak_pulse", 0.0))
	if pulse > 0.0:
		pulse = maxf(0.0, pulse - delta * 1.6)
		c["croak_pulse"] = pulse
	var throat: MeshInstance3D = c["throat"]
	if throat == null or not is_instance_valid(throat):
		return
	var swell := 1.0 + sin(clampf(pulse, 0.0, 1.0) * PI) * 0.85
	throat.scale = Vector3(0.9, 0.7, 0.9) * swell


func _step_fish(c: Dictionary, delta: float) -> void:
	c["phase"] = float(c["phase"]) + delta
	var period := float(c["period"])
	if float(c["phase"]) > period:
		c["phase"] = 0.0
		c["dir"] = Vector3(cos(_rng.randf() * TAU), 0,
			sin(_rng.randf() * TAU))
	var root: Node3D = c["root"]
	var ring: MeshInstance3D = c["ring"]
	var jump_t := float(c["phase"]) / 0.95  # 0..1 during the leap
	if jump_t > 1.0:
		root.visible = false
		ring.visible = false
		return
	var anchor: Vector3 = c["anchor"]
	var dir: Vector3 = c["dir"]
	var start := anchor - dir * 0.9
	var end := anchor + dir * 0.9
	var pos := start.lerp(end, jump_t)
	pos.y = anchor.y + sin(jump_t * PI) * 0.85 - 0.08
	root.visible = true
	root.position = pos
	_face(root, pos + dir + Vector3(0, cos(jump_t * PI) * 0.9, 0))
	# Splash ring: at takeoff for the first half, landing for the second.
	var ring_t := jump_t * 2.0 if jump_t < 0.5 else (jump_t - 0.5) * 2.0
	ring.visible = true
	ring.position = (start if jump_t < 0.5 else end) + Vector3(0, 0.04, 0)
	var ring_scale := 0.5 + ring_t * 2.6
	ring.scale = Vector3(ring_scale, 0.25, ring_scale)
	(c["ring_mat"] as StandardMaterial3D).albedo_color.a = \
		0.55 * (1.0 - ring_t)


# --------------------------------------------------------------- summary --

func critter_counts() -> Dictionary:
	var out := {}
	for c in _critters:
		out[c["kind"]] = int(out.get(c["kind"], 0)) + 1
	out["firefly"] = int(_counts.get("fireflies", 0))
	return out


func summary() -> Dictionary:
	var ready := 0
	for node in _harvest_nodes:
		if bool(node.get("ready", true)):
			ready += 1
	var zone_kinds := {}
	for zone in _sound_zones:
		zone_kinds[zone["kind"]] = int(zone_kinds.get(zone["kind"], 0)) + 1
	return {"counts": _counts.duplicate(), "critters": critter_counts(),
		"harvest_total": _harvest_nodes.size(), "harvest_ready": ready,
		"sound_zone_kinds": zone_kinds,
		"sound_zones": _sound_zones.size(),
		"catalog_items": ITEM_CATALOG.size(),
		"season": season, "day_factor": day_factor}
