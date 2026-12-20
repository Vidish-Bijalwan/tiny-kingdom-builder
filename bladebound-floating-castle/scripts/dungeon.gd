class_name BBDungeon
extends Node3D
## Bladebound Labyrinth Tower interior (night round 3, Lane S2).
##
## Three hand-authored interior levels (rooms + corridors on a 2 m grid,
## walls auto-derived from the walkable-rect union), reached by pressing
## [E] at the Labyrinth Tower door outside. The interior lives far from
## the town island (ORIGIN) with each level offset +100 m on X, so the
## circle colliders of one level can never block another (main's
## collision resolve is XZ-only). Levels are built lazily on first
## entry and only the current level is visible.
##
## main.gd owns: teleporting the player, granting loot (gold/XP/items),
## spawning guard/boss enemies, trap damage, HUD messages, minimap
## drawing. This module owns layout, geometry, colliders, keys, doors,
## chests, traps, fog-of-war data, loot tables and save state.
##
## Progression (key order is enforced by locked doors):
##   L1 Entry Hall   brass key (east guard room) -> locked north door
##                   -> stair room -> up
##   L2 Thorn Gallery iron key (south-east shrine) -> vault door
##                   -> vault stairs -> up
##   L3 Bell Shaft   boss key (west crypt) -> boss gate -> arena boss
##                   -> boss chest + return crystal
##
## Save shape (to_dict/from_dict, stored under "dungeon" in the save):
##   {keys:[ids], opened_chests:[ids], doors_open:[ids],
##    revealed:{"1":[room_ids],...}, boss_gate_open:bool,
##    boss_cleared_flag:bool, current_level:int, active:bool,
##    return_pos:[x,y,z], game_floor:int}

signal entered(level: int)
signal exited
signal level_changed(level: int)
signal chest_opened(chest_id: String, loot: Dictionary)
signal key_taken(key_id: String)
signal door_opened(door_id: String)
signal boss_gate_opened
signal boss_cleared

const ORIGIN := Vector3(2400, 0, 2400)  # far from town/floor zones
const LEVEL_DX := 100.0                 # per-level X offset (colliders)
const CELL := 2.0                       # layout grid, metres
const WALL_H := 4.6
const INTERACT_R := 3.6

const KEY_DEFS := {
	"brass_key": {"name": "Brass Key", "color": Color(0.95, 0.72, 0.28)},
	"iron_key": {"name": "Iron Key", "color": Color(0.72, 0.76, 0.82)},
	"boss_key": {"name": "Boss Key", "color": Color(0.95, 0.35, 0.30)},
}

## Weighted loot tables. Item ids are real economy.gd ITEMS ids.
## gold/xp are [min, max] inclusive, scaled by game floor at roll time.
const LOOT_TABLES := {
	"common": {"gold": [18, 42], "xp": [10, 20], "rolls": 2, "entries": [
		{"item": "hp_potion", "min": 1, "max": 2, "weight": 30},
		{"item": "mp_potion", "min": 1, "max": 2, "weight": 26},
		{"item": "bread_loaf", "min": 1, "max": 3, "weight": 18},
		{"item": "apple_sky", "min": 1, "max": 2, "weight": 14},
		{"item": "skyiron_ore", "min": 1, "max": 2, "weight": 12}]},
	"rare": {"gold": [55, 110], "xp": [30, 55], "rolls": 3, "entries": [
		{"item": "hp_potion", "min": 2, "max": 3, "weight": 24},
		{"item": "mp_potion", "min": 2, "max": 3, "weight": 20},
		{"item": "elixir_might", "min": 1, "max": 1, "weight": 14},
		{"item": "elixir_swift", "min": 1, "max": 1, "weight": 12},
		{"item": "bomb_skyfire", "min": 1, "max": 2, "weight": 14},
		{"item": "skyiron_ore", "min": 2, "max": 4, "weight": 16}]},
	"boss": {"gold": [220, 340], "xp": [120, 180], "rolls": 4, "entries": [
		{"item": "elixir_might", "min": 1, "max": 2, "weight": 22},
		{"item": "elixir_stone", "min": 1, "max": 2, "weight": 20},
		{"item": "hp_potion", "min": 3, "max": 5, "weight": 22},
		{"item": "mp_potion", "min": 3, "max": 5, "weight": 18},
		{"item": "skyiron_ore", "min": 4, "max": 7, "weight": 18}]},
}

## Layout. Rects are [x, z, w, d] (min corner, local metres, +z south).
## rooms carry fog ids; corridors are unnamed connectors. Doors sit
## across a corridor at `pos`, blocking along `axis` ("x" = slab spans
## X, blocks travel in Z). Traps: spike|dart|flame|pendulum.
const LEVELS := {
	1: {
		"name": "Labyrinth Tower — Entry Hall",
		"short": "Entry Hall",
		"wall": Color(0.42, 0.46, 0.55), "floor": Color(0.30, 0.32, 0.38),
		"accent": Color(0.95, 0.72, 0.28), "rug": Color(0.45, 0.16, 0.18),
		"spawn": Vector2(0, 21),
		"rooms": [
			{"id": "entry", "name": "Entry Hall", "rect": [-6, 14, 12, 10]},
			{"id": "hall", "name": "Sentry Hall", "rect": [-10, -6, 20, 12]},
			{"id": "west", "name": "West Cache", "rect": [-30, -8, 12, 12]},
			{"id": "east", "name": "Key Guard Room", "rect": [18, -8, 12, 12]},
			{"id": "stairs", "name": "Stair Room", "rect": [-7, -24, 14, 10]}],
		"corridors": [[-2, 6, 4, 8], [-18, -2, 8, 4], [10, -2, 8, 4],
			[-2, -14, 4, 8]],
		"doors": [{"id": "l1_north", "key": "brass_key",
			"pos": Vector2(0, -10), "axis": "x",
			"name": "Brass Door"}],
		"chests": [
			{"id": "l1_west", "tier": "common", "pos": Vector2(-27, -2)},
			{"id": "l1_stairs", "tier": "rare", "pos": Vector2(5, -21)}],
		"keys": [{"id": "brass_key", "pos": Vector2(27, -2)}],
		"traps": [
			{"id": "l1_spike_w", "kind": "spike", "pos": Vector2(-14, 0),
				"damage": 10.0, "period": 2.6},
			{"id": "l1_spike_hall", "kind": "spike", "pos": Vector2(0, 0),
				"damage": 10.0, "period": 3.1}],
		"guards": [Vector2(22, 0), Vector2(26, 3), Vector2(-4, -19),
			Vector2(-6, 0)],
		"guard_mult": 1.15,
		"stairs_up": Vector2(0, -21), "stairs_down": Vector2.INF,
		"exit": Vector2(0, 23),
	},
	2: {
		"name": "Labyrinth Tower — Thorn Gallery",
		"short": "Thorn Gallery",
		"wall": Color(0.36, 0.44, 0.36), "floor": Color(0.27, 0.32, 0.27),
		"accent": Color(0.55, 0.95, 0.45), "rug": Color(0.14, 0.34, 0.20),
		"spawn": Vector2(0, 21),
		"rooms": [
			{"id": "entry", "name": "Gallery Landing", "rect": [-6, 14, 12, 10]},
			{"id": "gallery", "name": "Thorn Gallery", "rect": [-22, -4, 44, 10]},
			{"id": "nw", "name": "Thorn Cache", "rect": [-28, -24, 16, 12]},
			{"id": "shrine", "name": "Iron Shrine", "rect": [8, 14, 16, 12]},
			{"id": "vault", "name": "Iron Vault", "rect": [8, -26, 20, 14]}],
		"corridors": [[-2, 6, 4, 8], [-20, -12, 4, 8], [14, 6, 4, 8],
			[16, -12, 4, 8]],
		"doors": [{"id": "l2_vault", "key": "iron_key",
			"pos": Vector2(18, -8), "axis": "x",
			"name": "Iron Vault Door"}],
		"chests": [
			{"id": "l2_gallery", "tier": "common", "pos": Vector2(-20, 1)},
			{"id": "l2_nw", "tier": "rare", "pos": Vector2(-24, -20)},
			{"id": "l2_vault", "tier": "rare", "pos": Vector2(12, -22)}],
		"keys": [{"id": "iron_key", "pos": Vector2(20, 22)}],
		"traps": [
			{"id": "l2_dart_w", "kind": "dart", "pos": Vector2(-14, 1),
				"damage": 9.0, "period": 2.2, "dir": Vector2(0, 1)},
			{"id": "l2_dart_e", "kind": "dart", "pos": Vector2(10, 1),
				"damage": 9.0, "period": 2.7, "dir": Vector2(0, 1)},
			{"id": "l2_flame_nw", "kind": "flame", "pos": Vector2(-20, -16),
				"damage": 13.0, "period": 3.4}],
		"guards": [Vector2(14, 18), Vector2(20, 17), Vector2(18, -18),
			Vector2(-10, 1), Vector2(4, 1)],
		"guard_mult": 1.45,
		"stairs_up": Vector2(24, -22), "stairs_down": Vector2(-4, 21),
		"exit": Vector2.INF,
	},
	3: {
		"name": "Labyrinth Tower — Bell Shaft",
		"short": "Bell Shaft",
		"wall": Color(0.38, 0.34, 0.48), "floor": Color(0.26, 0.24, 0.34),
		"accent": Color(0.95, 0.45, 0.35), "rug": Color(0.32, 0.14, 0.38),
		"spawn": Vector2(0, 21),
		"rooms": [
			{"id": "entry", "name": "Bell Landing", "rect": [-6, 14, 12, 10]},
			{"id": "hall", "name": "Bell Hall", "rect": [-14, -8, 28, 12]},
			{"id": "crypt", "name": "West Crypt", "rect": [-34, -10, 12, 12]},
			{"id": "east", "name": "Ember Cache", "rect": [22, -10, 12, 12]},
			{"id": "ante", "name": "Boss Antechamber", "rect": [-8, -26, 16, 10]},
			{"id": "arena", "name": "Boss Arena", "rect": [-16, -52, 32, 22]}],
		"corridors": [[-2, 4, 4, 10], [-22, -4, 8, 4], [14, -4, 8, 4],
			[-2, -16, 4, 8], [-2, -30, 4, 4]],
		"doors": [],
		"chests": [
			{"id": "l3_east", "tier": "rare", "pos": Vector2(31, -4)},
			{"id": "l3_boss", "tier": "boss", "pos": Vector2(0, -49),
				"needs_boss": true}],
		"keys": [{"id": "boss_key", "pos": Vector2(-31, -4)}],
		"traps": [
			{"id": "l3_pend_w", "kind": "pendulum", "pos": Vector2(-7, -2),
				"damage": 16.0, "period": 3.0},
			{"id": "l3_pend_e", "kind": "pendulum", "pos": Vector2(7, -2),
				"damage": 16.0, "period": 3.6},
			{"id": "l3_spike_crypt", "kind": "spike", "pos": Vector2(-18, -2),
				"damage": 13.0, "period": 2.4},
			{"id": "l3_flame_east", "kind": "flame", "pos": Vector2(18, -2),
				"damage": 15.0, "period": 3.0}],
		"guards": [Vector2(-28, 0), Vector2(-28, -7), Vector2(0, -20),
			Vector2(-10, -2)],
		"guard_mult": 1.8,
		"stairs_up": Vector2.INF, "stairs_down": Vector2(-4, 21),
		"exit": Vector2.INF,
		"boss_gate": Vector2(0, -27), "boss_spawn": Vector2(0, -43),
		"return_crystal": Vector2(12, -49),
	},
}

var active := false
var current_level := 1
var game_floor := 1
var return_pos := Vector3.ZERO
var keys: Dictionary = {}            # key_id -> true
var opened_chests: Dictionary = {}   # chest_id -> true
var doors_open: Dictionary = {}      # door_id -> true
var revealed: Dictionary = {1: {}, 2: {}, 3: {}}  # level -> {room_id:true}
var boss_gate_open := false
var boss_cleared_flag := false
var boss_spawned := false

var _built := false
var _elapsed := 0.0
var _level_roots: Dictionary = {}    # level -> Node3D
var _colliders: Dictionary = {}      # level -> Array[{pos,radius,tag?}]
var _chest_nodes: Dictionary = {}    # chest_id -> {lid, gem, def, level}
var _key_nodes: Dictionary = {}      # key_id -> {node, def, level}
var _door_nodes: Dictionary = {}     # door_id -> {slab, def, level, open01}
var _trap_nodes: Dictionary = {}     # trap_id -> {def, level, nodes, cd, phase}
var _gate_bars: Node3D
var _gate_open01 := 0.0
var _flames: Array = []              # torch flame meshes (flicker)
var _torch_lights: Array = []        # {light, level} distance-culled
var merge_stats: Dictionary = {}     # level -> {from, into} static merge
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	visible = false
	# WVBatcher merges+free static meshes scene-wide on a timer; the
	# dungeon's doors/chests/traps/flames are animated, so opt the
	# whole subtree out (meta checked per node, children not pushed).
	set_meta("wv_no_batch", true)


# ---- Static data / loot -----------------------------------------------------

static func level_def(level: int) -> Dictionary:
	return LEVELS.get(clampi(level, 1, 3), {})


static func loot_table(tier: String) -> Dictionary:
	return LOOT_TABLES.get(tier, LOOT_TABLES.common)


## Roll one chest. `scale` multiplies gold/xp (game-floor scaling).
## Returns {gold, xp, items:{item_id:count}, tier}.
static func roll_loot(tier: String, rng: RandomNumberGenerator,
		scale := 1.0) -> Dictionary:
	var table: Dictionary = loot_table(tier)
	var gold_range: Array = table.gold
	var xp_range: Array = table.xp
	var items: Dictionary = {}
	var total_weight := 0
	for entry in table.entries:
		total_weight += int(entry.weight)
	for i in int(table.rolls):
		var pick := rng.randi_range(1, maxi(1, total_weight))
		for entry in table.entries:
			pick -= int(entry.weight)
			if pick <= 0:
				var id := str(entry.item)
				items[id] = int(items.get(id, 0)) + rng.randi_range(
					int(entry.min), int(entry.max))
				break
	return {"tier": tier,
		"gold": int(round(rng.randi_range(int(gold_range[0]),
			int(gold_range[1])) * scale)),
		"xp": int(round(rng.randi_range(int(xp_range[0]),
			int(xp_range[1])) * scale)),
		"items": items}


## Walkable grid cells (Vector2i, cell = 2 m) for a level: union of
## room + corridor rects. Locked doors/gate are NOT subtracted here;
## they are collider slabs, so connectivity tests layer key order on
## top of this raw reachability.
static func walkable_cells(level: int) -> Dictionary:
	var def := level_def(level)
	var cells: Dictionary = {}
	var rects: Array = []
	for room in def.rooms:
		rects.append(room.rect)
	for corridor in def.corridors:
		rects.append(corridor)
	for rect in rects:
		var x0 := int(floor(float(rect[0]) / CELL))
		var z0 := int(floor(float(rect[1]) / CELL))
		var x1 := int(ceil((float(rect[0]) + float(rect[2])) / CELL))
		var z1 := int(ceil((float(rect[1]) + float(rect[3])) / CELL))
		for cx in range(x0, x1):
			for cz in range(z0, z1):
				var centre := Vector2((cx + 0.5) * CELL, (cz + 0.5) * CELL)
				if centre.x >= float(rect[0]) and centre.y >= float(rect[1]) \
						and centre.x < float(rect[0]) + float(rect[2]) \
						and centre.y < float(rect[1]) + float(rect[3]):
					cells[Vector2i(cx, cz)] = true
	return cells


static func cell_of(local: Vector2) -> Vector2i:
	return Vector2i(int(floor(local.x / CELL)), int(floor(local.y / CELL)))


## BFS over walkable cells; `blocked` cells (Vector2i -> true) are
## impassable (used to model a locked door before its key is held).
static func reachable(level: int, from_local: Vector2, to_local: Vector2,
		blocked: Dictionary = {}) -> bool:
	var cells := walkable_cells(level)
	var start := cell_of(from_local)
	var goal := cell_of(to_local)
	if not cells.has(start) or not cells.has(goal):
		return false
	var seen: Dictionary = {start: true}
	var queue: Array = [start]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if cur == goal:
			return true
		for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1),
				Vector2i(0, -1)]:
			var nxt: Vector2i = cur + step
			if cells.has(nxt) and not seen.has(nxt) \
					and not blocked.has(nxt):
				seen[nxt] = true
				queue.append(nxt)
	return false


# ---- Coordinates --------------------------------------------------------------

func level_origin(level: int) -> Vector3:
	return ORIGIN + Vector3(LEVEL_DX * float(level - 1), 0, 0)


func to_world(level: int, local: Vector2) -> Vector3:
	var o := level_origin(level)
	return Vector3(o.x + local.x, o.y, o.z + local.y)


func level_local(level: int, world: Vector3) -> Vector2:
	var o := level_origin(level)
	return Vector2(world.x - o.x, world.z - o.z)


func floor_y_at(_world: Vector3) -> float:
	return ORIGIN.y


func level_name(level: int) -> String:
	return str(level_def(level).get("name", "Labyrinth Tower"))


func spawn_pos(level: int) -> Vector3:
	return to_world(level, level_def(level).spawn)


func guard_spawns(level: int) -> Array:
	var def := level_def(level)
	var out: Array = []
	for local in def.guards:
		out.append({"pos": to_world(level, local),
			"mult": float(def.guard_mult) * _floor_scale()})
	return out


func boss_spawn_pos() -> Vector3:
	return to_world(3, level_def(3).boss_spawn)


func _floor_scale() -> float:
	return 1.0 + 0.6 * float(maxi(1, game_floor) - 1)


# ---- Building (lazy, once) ----------------------------------------------------

func ensure_built() -> void:
	if _built:
		return
	_built = true
	for level in [1, 2, 3]:
		_build_level(level)
	_refresh_state_visuals()


func _mat(color: Color, rough := 0.92) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic_specular = clampf(0.55 - rough * 0.5, 0.08, 0.5)
	return m


func _emissive(color: Color, energy := 2.2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _box(parent: Node3D, pos: Vector3, size: Vector3,
		mat: Material, yaw := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = yaw
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, pos: Vector3, radius: float, height: float,
		mat: Material, sides := 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


func _sphere(parent: Node3D, pos: Vector3, radius: float,
		mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 8
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


func _label(parent: Node3D, pos: Vector3, text: String,
		color: Color, size := 64) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.008
	l.modulate = color
	l.outline_size = 10
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = pos
	# Interior labels are unreadable past ~30 m (and walls block them
	# sooner); cull instead of drawing text+outline through the level.
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.visibility_range_end = 30.0
	l.visibility_range_end_margin = 6.0
	parent.add_child(l)
	return l


func _add_collider(level: int, world_pos: Vector3, radius: float,
		tag := "") -> Dictionary:
	var c := {"pos": world_pos, "radius": radius}
	if tag != "":
		c["tag"] = tag
	(_colliders[level] as Array).append(c)
	return c


func colliders_for_current() -> Array:
	if not active or not _colliders.has(current_level):
		return []
	return _colliders[current_level]


func _build_level(level: int) -> void:
	var def := level_def(level)
	var root := Node3D.new()
	root.name = "DungeonLevel%d" % level
	root.position = level_origin(level)
	root.visible = false
	add_child(root)
	_level_roots[level] = root
	_colliders[level] = []
	var wall_mat := _mat(def.wall)
	var wall_dark := _mat((def.wall as Color).darkened(0.28))
	var floor_mat := _mat(def.floor)
	var accent_mat := _emissive(def.accent, 1.6)
	var wood_mat := _mat(Color(0.42, 0.28, 0.16), 0.85)
	var iron_mat := _mat(Color(0.20, 0.20, 0.24), 0.55)

	# Floors: slab per rect + rug/runner inset in rooms.
	var rects: Array = []
	for room in def.rooms:
		rects.append(room.rect)
	for corridor in def.corridors:
		rects.append(corridor)
	for rect in rects:
		var cx := float(rect[0]) + float(rect[2]) * 0.5
		var cz := float(rect[1]) + float(rect[3]) * 0.5
		var slab := _box(root, Vector3(cx, -0.21, cz),
			Vector3(float(rect[2]) + 0.6, 0.42, float(rect[3]) + 0.6),
			floor_mat)
		slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Ceiling: real interior (camera dist is capped at 4.6 inside,
		# eye height stays well under WALL_H).
		var ceiling := _box(root, Vector3(cx, WALL_H + 0.32, cz),
			Vector3(float(rect[2]) + 0.6, 0.35, float(rect[3]) + 0.6),
			wall_dark)
		ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for corridor in def.corridors:
		var ccx := float(corridor[0]) + float(corridor[2]) * 0.5
		var ccz := float(corridor[1]) + float(corridor[3]) * 0.5
		var runner_size := Vector3(float(corridor[2]) - 1.2, 0.06, 2.6) \
			if float(corridor[2]) > float(corridor[3]) \
			else Vector3(2.6, 0.06, float(corridor[3]) - 1.2)
		var runner := _box(root, Vector3(ccx, 0.03, ccz), runner_size,
			_mat(def.rug, 1.0))
		runner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for room in def.rooms:
		var rect: Array = room.rect
		var cx := float(rect[0]) + float(rect[2]) * 0.5
		var cz := float(rect[1]) + float(rect[3]) * 0.5
		var rug := _box(root, Vector3(cx, 0.03, cz),
			Vector3(float(rect[2]) - 3.0, 0.06, float(rect[3]) - 3.0),
			_mat(def.rug, 1.0))
		rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Corner pillars + ceiling beams (no ceiling: camera stays free).
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var px: float = cx + sx * (float(rect[2]) * 0.5 - 0.7)
				var pz: float = cz + sz * (float(rect[3]) * 0.5 - 0.7)
				_box(root, Vector3(px, WALL_H * 0.5, pz),
					Vector3(0.9, WALL_H, 0.9), wall_dark)
				_box(root, Vector3(px, WALL_H - 0.25, pz),
					Vector3(1.2, 0.5, 1.2), wall_mat)
		var beams := maxi(1, int(float(rect[3]) / 5.0))
		for i in beams:
			var bz := float(rect[1]) + float(rect[3]) * \
				(float(i) + 0.5) / float(beams)
			_box(root, Vector3(cx, WALL_H + 0.15, bz),
				Vector3(float(rect[2]) + 0.6, 0.35, 0.55), wood_mat)

	_build_walls(level, root, wall_mat, wall_dark)
	_build_torches(level, root, def)
	_build_props(level, root, def, wood_mat, wall_dark)

	for chest in def.chests:
		_build_chest(level, root, chest, wood_mat, iron_mat)
	for key_def in def.keys:
		_build_key(level, root, key_def, wall_dark)
	for door in def.doors:
		_build_door(level, root, door, wood_mat, iron_mat)
	for trap in def.traps:
		_build_trap(level, root, trap, iron_mat, accent_mat)

	if def.stairs_up != Vector2.INF:
		_build_stairs(root, def.stairs_up, true, def.accent,
			"TO LEVEL %d" % (level + 1))
	if def.stairs_down != Vector2.INF:
		_build_stairs(root, def.stairs_down, false, def.accent,
			"DOWN TO LEVEL %d" % (level - 1))
	if def.exit != Vector2.INF:
		_build_exit(root, def.exit, def.accent)
	if level == 3:
		_build_boss_gate(root, def, iron_mat)
		_build_return_crystal(root, def.return_crystal)
	_label(root, Vector3(def.spawn.x, 3.6, def.spawn.y + 3.0),
		str(def.short).to_upper(), Color(1.0, 0.9, 0.65), 72)
	_merge_static(level, root)


## Interior static merge: the whole dungeon opts out of WVBatcher
## (merged cells there would outlive level visibility), so merge here
## under the level root instead — visibility follows the level.
## Groups are (32 m cell, material properties, cast flag): tight
## custom_aabb gives frustum culling per cell, visibility_range_end
## culls far rooms behind walls (no occlusion culling in
## Compatibility). Animated/referenced subtrees (chest lids/gems,
## whole key pedestals — hidden on pickup, door slabs, trap parts,
## boss-gate bars, flames/crystal) and transparent glow slabs are
## excluded; everything else is lossless (same mesh/material/xf).
const MERGE_CELL := 32.0

func _merge_mat_key(mat: Material) -> String:
	if mat is StandardMaterial3D:
		var m := mat as StandardMaterial3D
		return "std|%s|%.2f|%.2f|%d|%s|%.2f|%d|%d" % [
			m.albedo_color.to_html(), snappedf(m.roughness, 0.05),
			snappedf(m.metallic_specular, 0.05),
			1 if m.emission_enabled else 0, m.emission.to_html(),
			snappedf(m.emission_energy_multiplier, 0.5),
			m.shading_mode, m.transparency]
	return "mat%d" % mat.get_instance_id()


func _merge_static(level: int, root: Node3D) -> void:
	var excluded := {}
	var excl := func(n: Variant) -> void:
		if n is Node:
			excluded[(n as Node).get_instance_id()] = true
	for chest_id in _chest_nodes:
		var chest: Dictionary = _chest_nodes[chest_id]
		if int(chest.level) == level:
			excl.call(chest.lid)
			excl.call(chest.gem)
	for key_id in _key_nodes:
		var key_entry: Dictionary = _key_nodes[key_id]
		if int(key_entry.level) == level:
			excl.call(key_entry.node)
	for door_id in _door_nodes:
		var door: Dictionary = _door_nodes[door_id]
		if int(door.level) == level:
			excl.call(door.slab)
	for trap_id in _trap_nodes:
		var trap: Dictionary = _trap_nodes[trap_id]
		if int(trap.level) == level:
			for part in trap.parts.values():
				excl.call(part)
	if level == 3:
		excl.call(_gate_bars)
	for flame_entry in _flames:
		if int(flame_entry.level) == level:
			excl.call(flame_entry.node)
	var groups := {}
	var from_count := 0
	var stack: Array = []
	for child in root.get_children():
		stack.append(child)
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if excluded.has(node.get_instance_id()):
			continue
		for child in node.get_children():
			stack.append(child)
		if not (node is MeshInstance3D):
			continue
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() != 1:
			continue
		var mat: Material = mi.material_override
		if mat == null:
			mat = mi.mesh.surface_get_material(0)
		if mat == null:
			continue
		if mat is StandardMaterial3D and (mat as StandardMaterial3D) \
				.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue  # glow slabs keep their own sorted draw
		# Local transform chain up to the level root (global_transform
		# errors and returns identity if built outside the tree).
		var xf := mi.transform
		var ancestor: Node = mi.get_parent()
		while ancestor != null and ancestor != root:
			if ancestor is Node3D:
				xf = (ancestor as Node3D).transform * xf
			ancestor = ancestor.get_parent()
		if xf.basis.determinant() <= 0.0:
			continue
		var aabb := xf * mi.mesh.get_aabb()
		var max_dim := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
		var cast := mi.cast_shadow \
			!= GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if max_dim < 1.4:
			cast = false  # rubble/barrels/crates: shadow blob invisible
		if aabb.size.y < 0.55 and aabb.size.x * aabb.size.z > 18.0:
			cast = false  # rugs/runners/wall stripes/trim bands
		var centre := aabb.get_center()
		var cell := Vector2i(floori(centre.x / MERGE_CELL),
			floori(centre.z / MERGE_CELL))
		var key := "%s|%s|%d" % [str(cell), _merge_mat_key(mat),
			1 if cast else 0]
		if not groups.has(key):
			groups[key] = {"mat": mat, "cast": cast,
				"centre": Vector3((cell.x + 0.5) * MERGE_CELL, 0,
					(cell.y + 0.5) * MERGE_CELL),
				"items": []}
		(groups[key].items as Array).append(
			{"node": mi, "mesh": mi.mesh, "xf": xf, "aabb": aabb})
		from_count += 1
	for key in groups:
		var group: Dictionary = groups[key]
		var centre: Vector3 = group.centre
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var merged_aabb := AABB()
		var first := true
		for item in group.items:
			var rel := Transform3D(Basis.IDENTITY, -centre) \
				* (item.xf as Transform3D)
			st.append_from(item.mesh, 0, rel)
			var local_aabb: AABB = Transform3D(Basis.IDENTITY, -centre) \
				* (item.aabb as AABB)
			merged_aabb = local_aabb if first \
				else merged_aabb.merge(local_aabb)
			first = false
			var orig: Node3D = item.node
			orig.visible = false
			orig.queue_free()
		var mesh := st.commit()
		if mesh == null:
			continue
		mesh.surface_set_material(0, group.mat)
		var merged := MeshInstance3D.new()
		merged.name = "DungeonMerged"
		merged.mesh = mesh
		merged.position = centre
		merged.custom_aabb = merged_aabb.grow(0.5)
		merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
			if group.cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Longest real sightline is the 44 m gallery / arena diagonal;
		# past 58 m from a cell centre its rooms are behind walls.
		merged.visibility_range_end = 58.0
		merged.visibility_range_end_margin = 10.0
		root.add_child(merged, true)  # readable unique names (census/tests)
	merge_stats[level] = {"from": from_count, "into": groups.size()}
	print("[DungeonMerge] level ", level, ": ", from_count,
		" static instances -> ", groups.size(), " cell groups")


## Walls from the walkable-cell union: every cell edge facing a
## non-walkable cell gets a wall run (collinear edges merged into one
## box) plus circle colliders spaced 1.1 m for main's resolver.
func _build_walls(level: int, root: Node3D, wall_mat: Material,
		trim_mat: Material) -> void:
	var cells := walkable_cells(level)
	# Edge keys: "h:x:z" = horizontal wall on the north edge of cell
	# (x,z); "v:x:z" = vertical wall on its west edge. South/east
	# edges are the north/west edges of the neighbouring cell.
	var hedges: Dictionary = {}
	var vedges: Dictionary = {}
	for cell in cells:
		var c: Vector2i = cell
		if not cells.has(c + Vector2i(0, -1)):
			hedges[c] = true
		if not cells.has(c + Vector2i(0, 1)):
			hedges[c + Vector2i(0, 1)] = true
		if not cells.has(c + Vector2i(-1, 0)):
			vedges[c] = true
		if not cells.has(c + Vector2i(1, 0)):
			vedges[c + Vector2i(1, 0)] = true
	# Merge horizontal runs along X per row.
	var rows: Dictionary = {}
	for cell in hedges:
		var c: Vector2i = cell
		if not rows.has(c.y):
			rows[c.y] = []
		(rows[c.y] as Array).append(c.x)
	for row_z in rows:
		var xs: Array = rows[row_z]
		xs.sort()
		var start := int(xs[0])
		var prev := start
		for i in range(1, xs.size() + 1):
			if i == xs.size() or int(xs[i]) != prev + 1:
				_wall_run(level, root, wall_mat, trim_mat, true,
					start, prev, int(row_z))
				if i < xs.size():
					start = int(xs[i])
					prev = start
			else:
				prev = int(xs[i])
	var cols: Dictionary = {}
	for cell in vedges:
		var c: Vector2i = cell
		if not cols.has(c.x):
			cols[c.x] = []
		(cols[c.x] as Array).append(c.y)
	for col_x in cols:
		var zs: Array = cols[col_x]
		zs.sort()
		var start := int(zs[0])
		var prev := start
		for i in range(1, zs.size() + 1):
			if i == zs.size() or int(zs[i]) != prev + 1:
				_wall_run(level, root, wall_mat, trim_mat, false,
					start, prev, int(col_x))
				if i < zs.size():
					start = int(zs[i])
					prev = start
			else:
				prev = int(zs[i])


func _wall_run(level: int, root: Node3D, wall_mat: Material,
		trim_mat: Material, horizontal: bool, from_cell: int,
		to_cell: int, line: int) -> void:
	var length := float(to_cell - from_cell + 1) * CELL
	var mid := (float(from_cell) + float(to_cell + 1)) * 0.5 * CELL
	var edge := float(line) * CELL
	var pos := Vector3(mid, WALL_H * 0.5, edge) if horizontal \
		else Vector3(edge, WALL_H * 0.5, mid)
	var size := Vector3(length, WALL_H, 0.6) if horizontal \
		else Vector3(0.6, WALL_H, length)
	_box(root, pos, size, wall_mat)
	# Dark wainscot band + thin accent stripe break up the flat wall.
	var band_size := Vector3(length, 1.15, 0.72) if horizontal \
		else Vector3(0.72, 1.15, length)
	_box(root, Vector3(pos.x, 0.58, pos.z), band_size, trim_mat)
	var stripe_size := Vector3(length, 0.14, 0.68) if horizontal \
		else Vector3(0.68, 0.14, length)
	_box(root, Vector3(pos.x, 2.35, pos.z), stripe_size,
		_mat(Color(0.72, 0.58, 0.32), 0.6))
	# Stone trim along the top + skirting, reads as built masonry.
	var trim_size := Vector3(length, 0.4, 0.85) if horizontal \
		else Vector3(0.85, 0.4, length)
	_box(root, Vector3(pos.x, WALL_H - 0.2, pos.z), trim_size, trim_mat)
	_box(root, Vector3(pos.x, 0.25, pos.z), trim_size, trim_mat)
	var steps := maxi(1, int(length / 1.1))
	for i in steps + 1:
		var t := -length * 0.5 + length * float(i) / float(steps)
		var local := Vector2(pos.x + t, pos.z) if horizontal \
			else Vector2(pos.x, pos.z + t)
		_add_collider(level, to_world(level, local), 0.62)


func _build_torches(level: int, root: Node3D, def: Dictionary) -> void:
	var bracket := _mat(Color(0.25, 0.18, 0.12), 0.7)
	var flame_mat := _emissive(Color(1.0, 0.62, 0.22), 3.0)
	var lights := 0
	for corridor in def.corridors:
		var spot := Vector2(float(corridor[0]) + float(corridor[2]) * 0.5,
			float(corridor[1]) + float(corridor[3]) * 0.5)
		var flame_c := _sphere(root, Vector3(spot.x, 3.3, spot.y), 0.24,
			flame_mat)
		flame_c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame_c.visibility_range_end = 42.0
		flame_c.visibility_range_end_margin = 8.0
		_flames.append({"node": flame_c, "level": level,
			"phase": randf() * TAU})
		if lights < 9:
			lights += 1
			var light_c := OmniLight3D.new()
			light_c.position = Vector3(spot.x, 3.3, spot.y)
			light_c.light_color = Color(1.0, 0.72, 0.42)
			light_c.light_energy = 1.0
			light_c.omni_range = 11.0
			root.add_child(light_c)
			_torch_lights.append({"light": light_c, "level": level})
	for room in def.rooms:
		var rect: Array = room.rect
		var spots: Array = [
			Vector2(float(rect[0]) + 1.2, float(rect[1]) + float(rect[3]) * 0.5),
			Vector2(float(rect[0]) + float(rect[2]) - 1.2,
				float(rect[1]) + float(rect[3]) * 0.5)]
		for spot in spots:
			_cyl(root, Vector3(spot.x, 2.5, spot.y), 0.09, 0.9, bracket, 8)
			var flame := _sphere(root, Vector3(spot.x, 3.15, spot.y),
				0.22, flame_mat)
			flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flame.visibility_range_end = 42.0
			flame.visibility_range_end_margin = 8.0
			_flames.append({"node": flame, "level": level,
				"phase": randf() * TAU})
			if lights < 11:
				lights += 1
				var light := OmniLight3D.new()
				light.position = Vector3(spot.x, 3.2, spot.y)
				light.light_color = Color(1.0, 0.72, 0.42)
				light.light_energy = 1.15
				light.omni_range = 13.0
				light.shadow_enabled = false
				root.add_child(light)
				_torch_lights.append({"light": light, "level": level})


func _build_props(level: int, root: Node3D, def: Dictionary,
		wood_mat: Material, stone_mat: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + level * 137
	for room in def.rooms:
		var rect: Array = room.rect
		# Barrels + crates tucked into two corners of every room.
		for corner in [Vector2(float(rect[0]) + 1.6, float(rect[1]) + 1.6),
				Vector2(float(rect[0]) + float(rect[2]) - 1.6,
					float(rect[1]) + float(rect[3]) - 1.6)]:
			if rng.randf() < 0.5:
				_cyl(root, Vector3(corner.x, 0.55, corner.y), 0.52, 1.1,
					wood_mat, 12)
				_cyl(root, Vector3(corner.x + 0.9, 0.4, corner.y + 0.3),
					0.4, 0.8, wood_mat, 12)
			else:
				_box(root, Vector3(corner.x, 0.5, corner.y),
					Vector3(1.0, 1.0, 1.0), wood_mat, rng.randf() * 0.6)
				_box(root, Vector3(corner.x, 1.35, corner.y),
					Vector3(0.7, 0.7, 0.7), wood_mat, rng.randf() * 0.6)
			_add_collider(level, to_world(level, corner), 0.85)
		# Rubble drift (visual only, walkable).
		for i in 3:
			var rx := rng.randf_range(float(rect[0]) + 2.0,
				float(rect[0]) + float(rect[2]) - 2.0)
			var rz := rng.randf_range(float(rect[1]) + 2.0,
				float(rect[1]) + float(rect[3]) - 2.0)
			var rock := _sphere(root, Vector3(rx, 0.12, rz),
				rng.randf_range(0.22, 0.45), stone_mat)
			rock.scale.y = 0.55
	if level == 3:
		# Hanging bells over Bell Hall + arena braziers.
		for bx in [-10.0, 0.0, 10.0]:
			_cyl(root, Vector3(bx, WALL_H - 0.5, -2), 0.05, 1.4,
				stone_mat, 6)
			var bell := _cyl(root, Vector3(bx, WALL_H - 1.5, -2), 0.85,
				1.1, _mat(Color(0.78, 0.62, 0.30), 0.4), 14)
			bell.scale.x = 1.0
		for spot in [Vector2(-13, -33), Vector2(13, -33),
				Vector2(-13, -49), Vector2(13, -49)]:
			_cyl(root, Vector3(spot.x, 0.7, spot.y), 0.55, 1.4,
				stone_mat, 10)
			var flame := _sphere(root, Vector3(spot.x, 1.7, spot.y), 0.42,
				_emissive(Color(1.0, 0.5, 0.18), 3.2))
			flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_flames.append({"node": flame, "level": level,
				"phase": randf() * TAU})
			_add_collider(level, to_world(level, spot), 0.8)


func _build_chest(level: int, root: Node3D, def: Dictionary,
		wood_mat: Material, iron_mat: Material) -> void:
	var pos: Vector2 = def.pos
	var node := Node3D.new()
	node.position = Vector3(pos.x, 0, pos.y)
	root.add_child(node)
	var gold_mat := _mat(Color(0.85, 0.66, 0.28), 0.35)
	_box(node, Vector3(0, 0.42, 0), Vector3(1.5, 0.84, 1.0), wood_mat)
	_box(node, Vector3(0, 0.42, 0.52), Vector3(0.24, 0.5, 0.08), gold_mat)
	var lid_pivot := Node3D.new()
	lid_pivot.position = Vector3(0, 0.84, -0.5)
	node.add_child(lid_pivot)
	_box(lid_pivot, Vector3(0, 0.2, 0.5), Vector3(1.5, 0.4, 1.0), wood_mat)
	_box(lid_pivot, Vector3(0, 0.42, 0.5), Vector3(1.54, 0.1, 0.3), iron_mat)
	var tier_color := Color(0.95, 0.8, 0.35) if str(def.tier) != "boss" \
		else Color(1.0, 0.4, 0.3)
	var gem := _sphere(node, Vector3(0, 1.55, 0), 0.2,
		_emissive(tier_color, 2.6))
	gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.6, 0)
	light.light_color = tier_color
	light.light_energy = 0.7
	light.omni_range = 6.0
	node.add_child(light)
	_add_collider(level, to_world(level, pos), 0.95)
	_chest_nodes[str(def.id)] = {"node": node, "lid": lid_pivot,
		"gem": gem, "light": light, "def": def, "level": level,
		"open01": 0.0, "juice_t": -1.0, "slammed": false, "fx": {}}


func _build_key(level: int, root: Node3D, def: Dictionary,
		stone_mat: Material) -> void:
	var pos: Vector2 = def.pos
	var key_id := str(def.id)
	var color: Color = KEY_DEFS[key_id].color
	var node := Node3D.new()
	node.position = Vector3(pos.x, 0, pos.y)
	root.add_child(node)
	_cyl(node, Vector3(0, 0.55, 0), 0.55, 1.1, stone_mat, 12)
	_cyl(node, Vector3(0, 1.18, 0), 0.72, 0.16, stone_mat, 12)
	var key_node := Node3D.new()
	key_node.position = Vector3(0, 1.95, 0)
	node.add_child(key_node)
	var key_mat := _emissive(color, 2.0)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.16
	torus.outer_radius = 0.30
	torus.material = key_mat
	ring.mesh = torus
	key_node.add_child(ring)
	_box(key_node, Vector3(0, -0.48, 0), Vector3(0.11, 0.55, 0.11), key_mat)
	_box(key_node, Vector3(0.13, -0.66, 0), Vector3(0.26, 0.1, 0.1), key_mat)
	_label(node, Vector3(0, 2.9, 0),
		str(KEY_DEFS[key_id].name).to_upper(), color, 52)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.1, 0)
	light.light_color = color
	light.light_energy = 0.9
	light.omni_range = 7.0
	node.add_child(light)
	_add_collider(level, to_world(level, pos), 0.85)
	_key_nodes[key_id] = {"node": node, "key": key_node, "def": def,
		"level": level}


func _build_door(level: int, root: Node3D, def: Dictionary,
		wood_mat: Material, iron_mat: Material) -> void:
	var pos: Vector2 = def.pos
	var key_color: Color = KEY_DEFS[str(def.key)].color
	var node := Node3D.new()
	node.position = Vector3(pos.x, 0, pos.y)
	root.add_child(node)
	# Frame posts + lintel; slab slides down into the floor when opened.
	for sx in [-2.1, 2.1]:
		_box(node, Vector3(sx, 2.3, 0), Vector3(0.7, 4.6, 0.9),
			_mat(Color(0.34, 0.34, 0.38)))
	_box(node, Vector3(0, 4.35, 0), Vector3(4.9, 0.6, 0.9),
		_mat(Color(0.34, 0.34, 0.38)))
	var slab := Node3D.new()
	node.add_child(slab)
	_box(slab, Vector3(0, 2.0, 0), Vector3(3.9, 4.0, 0.42), wood_mat)
	for band_y in [0.8, 2.0, 3.2]:
		_box(slab, Vector3(0, band_y, 0.26), Vector3(3.9, 0.3, 0.1),
			iron_mat)
		_box(slab, Vector3(0, band_y, -0.26), Vector3(3.9, 0.3, 0.1),
			iron_mat)
	var gem := _sphere(slab, Vector3(0, 2.0, 0.42), 0.3,
		_emissive(key_color, 2.4))
	gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_label(node, Vector3(0, 5.15, 0), str(def.name).to_upper(),
		key_color, 52)
	var colliders: Array = []
	for cx in [-1.5, 0.0, 1.5]:
		colliders.append(_add_collider(level,
			to_world(level, pos + Vector2(cx, 0)), 0.85,
			"door:" + str(def.id)))
	_door_nodes[str(def.id)] = {"node": node, "slab": slab, "def": def,
		"level": level, "open01": 0.0, "colliders": colliders}


func _build_trap(level: int, root: Node3D, def: Dictionary,
		iron_mat: Material, accent_mat: Material) -> void:
	var pos: Vector2 = def.pos
	var kind := str(def.kind)
	var node := Node3D.new()
	node.position = Vector3(pos.x, 0, pos.y)
	root.add_child(node)
	var parts: Dictionary = {}
	match kind:
		"spike":
			var plate := _box(node, Vector3(0, 0.05, 0),
				Vector3(3.4, 0.1, 3.4), _mat(Color(0.22, 0.22, 0.26), 0.6))
			plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var spikes := Node3D.new()
			node.add_child(spikes)
			for sx in [-1.2, -0.4, 0.4, 1.2]:
				for sz in [-1.2, -0.4, 0.4, 1.2]:
					var cone := MeshInstance3D.new()
					var cm := CylinderMesh.new()
					cm.top_radius = 0.0
					cm.bottom_radius = 0.16
					cm.height = 1.15
					cm.radial_segments = 8
					cm.material = iron_mat
					cone.mesh = cm
					cone.position = Vector3(sx, 0.58, sz)
					spikes.add_child(cone)
			spikes.position.y = -1.2
			parts["spikes"] = spikes
		"dart":
			# Wall slot north of the plate; darts fly +z across the lane.
			_box(node, Vector3(0, 0.05, 0), Vector3(3.0, 0.1, 3.0),
				_mat(Color(0.30, 0.26, 0.20), 0.8))
			_box(node, Vector3(0, 1.5, -3.4), Vector3(1.6, 1.1, 0.5),
				_mat(Color(0.34, 0.30, 0.26)))
			_box(node, Vector3(0, 1.5, -3.1), Vector3(1.1, 0.28, 0.2),
				_mat(Color(0.08, 0.08, 0.1)))
			var dart := _box(node, Vector3(0, 1.5, -3.0),
				Vector3(0.09, 0.09, 0.85), accent_mat)
			dart.visible = false
			parts["dart"] = dart
		"flame":
			_cyl(node, Vector3(0, 0.3, 0), 0.7, 0.6, iron_mat, 12)
			var flame := _sphere(node, Vector3(0, 1.5, 0), 0.85,
				_emissive(Color(1.0, 0.48, 0.14), 3.0))
			flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flame.visible = false
			parts["flame"] = flame
			var light := OmniLight3D.new()
			light.position = Vector3(0, 1.8, 0)
			light.light_color = Color(1.0, 0.55, 0.2)
			light.light_energy = 1.4
			light.omni_range = 9.0
			light.visible = false
			node.add_child(light)
			parts["light"] = light
			_add_collider(level, to_world(level, pos), 0.85)
		"pendulum":
			_box(node, Vector3(0, WALL_H + 0.1, 0), Vector3(0.4, 0.4, 4.4),
				_mat(Color(0.30, 0.22, 0.14), 0.85))
			var pivot := Node3D.new()
			pivot.position = Vector3(0, WALL_H, 0)
			node.add_child(pivot)
			_cyl(pivot, Vector3(0, -1.7, 0), 0.07, 3.4, iron_mat, 8)
			var blade := _box(pivot, Vector3(0, -3.55, 0),
				Vector3(2.6, 1.15, 0.16), iron_mat)
			_box(pivot, Vector3(0, -4.18, 0), Vector3(2.6, 0.14, 0.2),
				accent_mat)
			parts["pivot"] = pivot
			parts["blade"] = blade
	_trap_nodes[str(def.id)] = {"node": node, "def": def, "level": level,
		"parts": parts, "cd": 0.0, "phase": randf() * float(def.period)}


func _build_stairs(root: Node3D, pos: Vector2, up: bool,
		accent: Color, text: String) -> void:
	var node := Node3D.new()
	node.position = Vector3(pos.x, 0, pos.y)
	root.add_child(node)
	var stone := _mat(Color(0.40, 0.40, 0.45))
	var dir_z := -1.0 if up else 1.0
	for i in 6:
		_box(node, Vector3(0, 0.22 + float(i) * 0.34,
			dir_z * float(i) * 0.62),
			Vector3(3.2, 0.44, 0.68), stone)
	var glow := _box(node, Vector3(0, 2.1, dir_z * 3.9),
		Vector3(3.0, 4.2, 0.18), _emissive(accent, 1.1))
	(glow.mesh.material as StandardMaterial3D).transparency = \
		BaseMaterial3D.TRANSPARENCY_ALPHA
	(glow.mesh.material as StandardMaterial3D).albedo_color.a = 0.4
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_label(node, Vector3(0, 4.7, dir_z * 3.4), text,
		Color(1.0, 0.92, 0.7), 54)


func _build_exit(root: Node3D, pos: Vector2, accent: Color) -> void:
	var node := Node3D.new()
	node.position = Vector3(pos.x, 0, pos.y + 0.6)
	root.add_child(node)
	for sx in [-1.9, 1.9]:
		_box(node, Vector3(sx, 2.3, 0), Vector3(0.7, 4.6, 0.9),
			_mat(Color(0.34, 0.34, 0.38)))
	_box(node, Vector3(0, 4.35, 0), Vector3(4.5, 0.6, 0.9),
		_mat(Color(0.34, 0.34, 0.38)))
	var glow := _box(node, Vector3(0, 2.0, 0), Vector3(3.1, 4.0, 0.16),
		_emissive(accent, 1.2))
	(glow.mesh.material as StandardMaterial3D).transparency = \
		BaseMaterial3D.TRANSPARENCY_ALPHA
	(glow.mesh.material as StandardMaterial3D).albedo_color.a = 0.45
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_label(node, Vector3(0, 5.15, 0), "EXIT — TOWER DOOR",
		Color(1.0, 0.92, 0.7), 54)


func _build_boss_gate(root: Node3D, def: Dictionary,
		iron_mat: Material) -> void:
	var pos: Vector2 = def.boss_gate
	var node := Node3D.new()
	node.position = Vector3(pos.x, 0, pos.y)
	root.add_child(node)
	var stone := _mat(Color(0.30, 0.27, 0.38))
	for sx in [-2.3, 2.3]:
		_box(node, Vector3(sx, 2.6, 0), Vector3(0.9, 5.2, 1.1), stone)
		_sphere(node, Vector3(sx, 5.5, 0), 0.42,
			_emissive(Color(1.0, 0.4, 0.3), 2.6))
	_box(node, Vector3(0, 4.95, 0), Vector3(5.5, 0.7, 1.1), stone)
	_gate_bars = Node3D.new()
	node.add_child(_gate_bars)
	for bx in [-1.65, -0.99, -0.33, 0.33, 0.99, 1.65]:
		_cyl(_gate_bars, Vector3(bx, 2.3, 0), 0.13, 4.6, iron_mat, 10)
	for band_y in [1.1, 2.3, 3.5]:
		_box(_gate_bars, Vector3(0, band_y, 0), Vector3(3.9, 0.32, 0.3),
			iron_mat)
	var gem := _sphere(_gate_bars, Vector3(0, 2.3, 0.35), 0.38,
		_emissive(Color(1.0, 0.35, 0.3), 2.8))
	gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_label(node, Vector3(0, 6.1, 0), "BOSS GATE",
		Color(1.0, 0.55, 0.45), 72)
	for cx in [-1.5, 0.0, 1.5]:
		_add_collider(3, to_world(3, pos + Vector2(cx, 0)), 0.9,
			"boss_gate")


func _build_return_crystal(root: Node3D, pos: Vector2) -> void:
	var node := Node3D.new()
	node.position = Vector3(pos.x, 0, pos.y)
	root.add_child(node)
	_cyl(node, Vector3(0, 0.5, 0), 0.6, 1.0, _mat(Color(0.34, 0.34, 0.38)), 10)
	var crystal := _sphere(node, Vector3(0, 2.0, 0), 0.55,
		_emissive(Color(0.45, 0.9, 1.0), 2.6))
	crystal.scale = Vector3(0.7, 1.6, 0.7)
	crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flames.append({"node": crystal, "level": 3, "phase": 1.0,
		"crystal": true})
	_label(node, Vector3(0, 3.6, 0), "RETURN CRYSTAL",
		Color(0.7, 0.95, 1.0), 52)
	_add_collider(3, to_world(3, pos), 0.85)


# ---- Enter / exit / levels ------------------------------------------------------

## Enter from the tower door. Returns {spawn, level, name, msg}.
func enter(p_game_floor: int, p_return_pos: Vector3) -> Dictionary:
	ensure_built()
	game_floor = maxi(1, p_game_floor)
	return_pos = p_return_pos
	active = true
	visible = true
	current_level = 1
	_show_level(1)
	_reveal_at(spawn_pos(1))
	entered.emit(1)
	return {"spawn": spawn_pos(1), "level": 1, "name": level_name(1),
		"msg": "%s — find the Brass Key. [M] map · exit behind you." \
			% level_name(1)}


## Re-activate after a save load that left the player inside.
func restore_inside(level: int) -> void:
	ensure_built()
	active = true
	visible = true
	current_level = clampi(level, 1, 3)
	_show_level(current_level)


func exit() -> Dictionary:
	active = false
	visible = false
	for level in _level_roots:
		(_level_roots[level] as Node3D).visible = false
	exited.emit()
	return {"spawn": return_pos, "msg": "You step out of the Labyrinth Tower."}


func go_to_level(level: int) -> Dictionary:
	current_level = clampi(level, 1, 3)
	_show_level(current_level)
	_reveal_at(spawn_pos(current_level))
	level_changed.emit(current_level)
	var hint := ""
	match current_level:
		2:
			hint = "Find the Iron Key in the south-east shrine."
		3:
			hint = "Take the Boss Key from the west crypt."
	return {"spawn": spawn_pos(current_level), "level": current_level,
		"name": level_name(current_level),
		"msg": "%s — %s" % [level_name(current_level), hint]}


func _show_level(level: int) -> void:
	for key in _level_roots:
		(_level_roots[key] as Node3D).visible = int(key) == level


func mark_boss_cleared() -> void:
	if boss_cleared_flag:
		return
	boss_cleared_flag = true
	boss_cleared.emit()


# ---- Fog of war / minimap data --------------------------------------------------

func room_at(world: Vector3) -> Dictionary:
	var def := level_def(current_level)
	var local := level_local(current_level, world)
	for room in def.rooms:
		var rect: Array = room.rect
		if local.x >= float(rect[0]) - 1.0 and local.y >= float(rect[1]) - 1.0 \
				and local.x < float(rect[0]) + float(rect[2]) + 1.0 \
				and local.y < float(rect[1]) + float(rect[3]) + 1.0:
			return room
	return {}


func _reveal_at(world: Vector3) -> String:
	var room := room_at(world)
	if room.is_empty():
		return ""
	var id := str(room.id)
	var level_revealed: Dictionary = revealed[current_level]
	if level_revealed.has(id):
		return ""
	level_revealed[id] = true
	return str(room.name)


func is_revealed(level: int, room_id: String) -> bool:
	return (revealed.get(level, {}) as Dictionary).has(room_id)


## Minimap points in main's _map_points format ({pos,w,color,kind,
## label,big}). Fog rule: only revealed rooms and the interactables
## inside them are reported; unrevealed rooms never leak a label.
func minimap_points() -> Array:
	var def := level_def(current_level)
	var points: Array = []
	for room in def.rooms:
		if not is_revealed(current_level, str(room.id)):
			continue
		var rect: Array = room.rect
		var centre := Vector2(float(rect[0]) + float(rect[2]) * 0.5,
			float(rect[1]) + float(rect[3]) * 0.5)
		var world := to_world(current_level, centre)
		points.append({"pos": world, "w": Vector2(world.x, world.z),
			"color": Color(0.85, 0.78, 0.55), "kind": "room",
			"label": str(room.name), "big": true})
	for chest in def.chests:
		if opened_chests.has(str(chest.id)):
			continue
		if not _point_revealed(chest.pos):
			continue
		var world := to_world(current_level, chest.pos)
		points.append({"pos": world, "w": Vector2(world.x, world.z),
			"color": Color(1.0, 0.82, 0.3), "kind": "chest",
			"label": "Chest", "big": false})
	for key_def in def.keys:
		if keys.has(str(key_def.id)) or not _point_revealed(key_def.pos):
			continue
		var world := to_world(current_level, key_def.pos)
		points.append({"pos": world, "w": Vector2(world.x, world.z),
			"color": KEY_DEFS[str(key_def.id)].color, "kind": "key",
			"label": str(KEY_DEFS[str(key_def.id)].name), "big": true})
	if def.stairs_up != Vector2.INF and _point_revealed(def.stairs_up):
		var world := to_world(current_level, def.stairs_up)
		points.append({"pos": world, "w": Vector2(world.x, world.z),
			"color": Color(0.6, 0.95, 0.7), "kind": "stairs",
			"label": "Stairs up", "big": true})
	if current_level == 3 and _point_revealed(level_def(3).boss_gate):
		var world := to_world(3, level_def(3).boss_gate)
		points.append({"pos": world, "w": Vector2(world.x, world.z),
			"color": Color(1.0, 0.4, 0.32), "kind": "gate",
			"label": "Boss Gate", "big": true})
	return points


func _point_revealed(local: Vector2) -> bool:
	var def := level_def(current_level)
	for room in def.rooms:
		var rect: Array = room.rect
		if local.x >= float(rect[0]) and local.y >= float(rect[1]) \
				and local.x < float(rect[0]) + float(rect[2]) \
				and local.y < float(rect[1]) + float(rect[3]):
			return is_revealed(current_level, str(room.id))
	return false


## ASCII fog grid for a level (tests / full-map debugging):
## '#' unknown or wall, '.' revealed floor, '?' unrevealed floor.
func fog_rows(level: int) -> Array:
	var cells := walkable_cells(level)
	var min_c := Vector2i(999, 999)
	var max_c := Vector2i(-999, -999)
	for cell in cells:
		var c: Vector2i = cell
		min_c.x = mini(min_c.x, c.x)
		min_c.y = mini(min_c.y, c.y)
		max_c.x = maxi(max_c.x, c.x)
		max_c.y = maxi(max_c.y, c.y)
	var def := level_def(level)
	var rows: Array = []
	for cz in range(min_c.y, max_c.y + 1):
		var row := ""
		for cx in range(min_c.x, max_c.x + 1):
			if not cells.has(Vector2i(cx, cz)):
				row += "#"
				continue
			var centre := Vector2((cx + 0.5) * CELL, (cz + 0.5) * CELL)
			var shown := false
			for room in def.rooms:
				var rect: Array = room.rect
				if centre.x >= float(rect[0]) and centre.y >= float(rect[1]) \
						and centre.x < float(rect[0]) + float(rect[2]) \
						and centre.y < float(rect[1]) + float(rect[3]) \
						and is_revealed(level, str(room.id)):
					shown = true
			row += "." if shown else "?"
		rows.append(row)
	return rows


# ---- Interaction ------------------------------------------------------------------

## Nearest dungeon interactable within INTERACT_R, in main's target
## shape: {kind:"dungeon", action, id, prompt}. {} when none.
func nearest_interact(world: Vector3) -> Dictionary:
	if not active:
		return {}
	var def := level_def(current_level)
	var local := level_local(current_level, world)
	var best: Dictionary = {}
	var best_dist := INTERACT_R
	var candidates: Array = []
	for chest in def.chests:
		var prompt := "[E] Open chest"
		if opened_chests.has(str(chest.id)):
			continue
		if bool(chest.get("needs_boss", false)) and not boss_cleared_flag:
			prompt = "Boss chest — sealed until the boss falls"
		candidates.append({"action": "chest", "id": str(chest.id),
			"pos": chest.pos, "prompt": prompt})
	for key_def in def.keys:
		if keys.has(str(key_def.id)):
			continue
		candidates.append({"action": "key", "id": str(key_def.id),
			"pos": key_def.pos,
			"prompt": "[E] Take the %s" % KEY_DEFS[str(key_def.id)].name})
	for door in def.doors:
		if doors_open.has(str(door.id)):
			continue
		var has_key := keys.has(str(door.key))
		candidates.append({"action": "door", "id": str(door.id),
			"pos": door.pos,
			"prompt": "[E] Unlock the %s" % str(door.name) if has_key
				else "%s — needs the %s" % [str(door.name),
					KEY_DEFS[str(door.key)].name]})
	if def.stairs_up != Vector2.INF:
		candidates.append({"action": "stairs_up", "id": "",
			"pos": def.stairs_up,
			"prompt": "[E] Climb to Level %d" % (current_level + 1)})
	if def.stairs_down != Vector2.INF:
		candidates.append({"action": "stairs_down", "id": "",
			"pos": def.stairs_down,
			"prompt": "[E] Descend to Level %d" % (current_level - 1)})
	if def.exit != Vector2.INF:
		candidates.append({"action": "exit", "id": "", "pos": def.exit,
			"prompt": "[E] Leave the Labyrinth Tower"})
	if current_level == 3:
		if not boss_gate_open:
			candidates.append({"action": "boss_gate", "id": "",
				"pos": def.boss_gate,
				"prompt": "[E] Open the Boss Gate" if keys.has("boss_key")
					else "Boss Gate — needs the Boss Key"})
		candidates.append({"action": "return_crystal", "id": "",
			"pos": def.return_crystal,
			"prompt": "[E] Return Crystal — leave the tower"})
	for cand in candidates:
		var d: float = local.distance_to(cand.pos)
		if d < best_dist:
			best_dist = d
			best = {"kind": "dungeon", "action": cand.action,
				"id": cand.id, "prompt": cand.prompt}
	return best


## Perform the nearest interaction. Result dict for main to apply:
## {ok, action, msg, loot?, spawn?, exit?}. Teleports/loot are NOT
## applied here (main owns the player and inventory).
func interact(world: Vector3) -> Dictionary:
	var target := nearest_interact(world)
	if target.is_empty():
		return {"ok": false, "action": "", "msg": ""}
	var action := str(target.action)
	var id := str(target.id)
	match action:
		"chest":
			var entry: Dictionary = _chest_nodes.get(id, {})
			var chest_def: Dictionary = entry.get("def", {})
			if bool(chest_def.get("needs_boss", false)) and not boss_cleared_flag:
				return {"ok": false, "action": action,
					"msg": "The boss chest is sealed. Defeat the boss first."}
			opened_chests[id] = true
			_start_chest_juice(id)
			var loot := roll_loot(str(chest_def.get("tier", "common")),
				_rng, _floor_scale())
			chest_opened.emit(id, loot)
			return {"ok": true, "action": action, "loot": loot,
				"msg": "Chest opened!"}
		"key":
			keys[id] = true
			if _key_nodes.has(id):
				(_key_nodes[id].node as Node3D).visible = false
			key_taken.emit(id)
			return {"ok": true, "action": action,
				"msg": "Took the %s." % KEY_DEFS[id].name}
		"door":
			var entry: Dictionary = _door_nodes.get(id, {})
			var door_def: Dictionary = entry.get("def", {})
			if not keys.has(str(door_def.get("key", ""))):
				return {"ok": false, "action": action,
					"msg": "Locked. You need the %s." \
						% KEY_DEFS[str(door_def.key)].name}
			doors_open[id] = true
			_remove_tagged_colliders(current_level, "door:" + id)
			door_opened.emit(id)
			return {"ok": true, "action": action,
				"msg": "The %s grinds open." % str(door_def.name)}
		"boss_gate":
			if not keys.has("boss_key"):
				return {"ok": false, "action": action,
					"msg": "The Boss Gate needs the Boss Key (west crypt)."}
			boss_gate_open = true
			_remove_tagged_colliders(3, "boss_gate")
			boss_gate_opened.emit()
			return {"ok": true, "action": action,
				"msg": "The Boss Gate rises. Something huge wakes beyond it."}
		"stairs_up":
			var result := go_to_level(current_level + 1)
			result["ok"] = true
			result["action"] = action
			return result
		"stairs_down":
			var result := go_to_level(current_level - 1)
			result["ok"] = true
			result["action"] = action
			return result
		"exit", "return_crystal":
			var result := exit()
			result["ok"] = true
			result["action"] = action
			result["exit"] = true
			return result
	return {"ok": false, "action": action, "msg": ""}


func _remove_tagged_colliders(level: int, tag: String) -> void:
	if not _colliders.has(level):
		return
	var kept: Array = []
	for c in _colliders[level]:
		if str(c.get("tag", "")) != tag:
			kept.append(c)
	_colliders[level] = kept


# ---- Per-frame update: traps, fog, animation -------------------------------------

## Returns event dicts for main: {type:"trap_hit", damage, from} and
## {type:"message", text} (room discovery). Trap damage respects a
## per-trap cooldown; main's hurt_cooldown is the second gate.
func update(delta: float, player_world: Vector3) -> Array:
	var events: Array = []
	if not active:
		return events
	_elapsed += delta
	# Torch omni lights: range is 11-13 m, so past 34 m they cannot
	# light anything near the player — toggling them off drops their
	# per-object light cost in far rooms (Compatibility has no
	# light culling by distance). Chest/key/trap lights keep their
	# state-driven visibility and are not touched here.
	for entry in _torch_lights:
		if int(entry.level) != current_level:
			continue
		var light: OmniLight3D = entry.light
		if is_instance_valid(light):
			var near := light.global_position.distance_squared_to(
				player_world) < 34.0 * 34.0
			if light.visible != near:
				light.visible = near
	var discovered := _reveal_at(player_world)
	if discovered != "":
		events.append({"type": "message",
			"text": "Discovered: %s" % discovered})
	var local := level_local(current_level, player_world)
	for trap_id in _trap_nodes:
		var trap: Dictionary = _trap_nodes[trap_id]
		if int(trap.level) != current_level:
			continue
		trap.cd = maxf(0.0, float(trap.cd) - delta)
		var def: Dictionary = trap.def
		var period := float(def.period)
		var cycle := fmod(_elapsed + float(trap.phase), period)
		var pos: Vector2 = def.pos
		var hit := false
		match str(def.kind):
			"spike":
				var up := cycle < 0.9
				var spikes: Node3D = trap.parts.spikes
				var target_y := 0.0 if up else -1.2
				spikes.position.y = move_toward(spikes.position.y,
					target_y, delta * 7.0)
				hit = up and spikes.position.y > -0.25 \
					and absf(local.x - pos.x) < 1.7 \
					and absf(local.y - pos.y) < 1.7
			"dart":
				var dart: MeshInstance3D = trap.parts.dart
				if cycle < 0.55:
					dart.visible = true
					dart.position.z = -3.0 + (cycle / 0.55) * 6.5
					hit = absf(local.x - pos.x) < 0.75 \
						and absf(local.y - (pos.y + dart.position.z)) < 0.8
				else:
					dart.visible = false
			"flame":
				var on := cycle < 1.3
				(trap.parts.flame as MeshInstance3D).visible = on
				(trap.parts.light as OmniLight3D).visible = on
				if on:
					var s := 1.0 + sin(_elapsed * 17.0) * 0.16
					(trap.parts.flame as MeshInstance3D).scale = \
						Vector3(s, 1.25 * s, s)
				hit = on and local.distance_to(pos) < 1.9
			"pendulum":
				var swing := sin((_elapsed + float(trap.phase)) \
					* TAU / period)
				(trap.parts.pivot as Node3D).rotation.z = swing * 0.62
				# Blade sweeps X at the trap's z; dangerous near centre
				# crossing (fast) when the player is in the blade lane.
				hit = absf(local.y - pos.y) < 1.1 \
					and absf(local.x - (pos.x + swing * 2.6)) < 1.5 \
					and absf(cos((_elapsed + float(trap.phase)) \
						* TAU / period)) > 0.45
		if hit and float(trap.cd) <= 0.0:
			trap.cd = 1.1
			events.append({"type": "trap_hit",
				"damage": float(def.damage) * _floor_scale(),
				"from": to_world(current_level, pos),
				"trap": trap_id})
	# Door/gate/chest/key animation.
	for door_id in _door_nodes:
		var door: Dictionary = _door_nodes[door_id]
		var want := 1.0 if doors_open.has(door_id) else 0.0
		if float(door.open01) != want:
			door.open01 = move_toward(float(door.open01), want, delta * 0.7)
			(door.slab as Node3D).position.y = -4.05 * float(door.open01)
	if _gate_bars:
		var gate_want := 1.0 if boss_gate_open else 0.0
		if _gate_open01 != gate_want:
			_gate_open01 = move_toward(_gate_open01, gate_want, delta * 0.55)
			_gate_bars.position.y = 4.7 * _gate_open01
	for chest_id in _chest_nodes:
		var chest: Dictionary = _chest_nodes[chest_id]
		if float(chest.get("juice_t", -1.0)) >= 0.0:
			_update_chest_juice(str(chest_id), chest, delta, events)
			continue
		var want := 1.0 if opened_chests.has(chest_id) else 0.0
		if float(chest.open01) != want:
			chest.open01 = move_toward(float(chest.open01), want, delta * 2.2)
			(chest.lid as Node3D).rotation.x = -1.85 * float(chest.open01)
			(chest.gem as MeshInstance3D).visible = want < 0.5
			(chest.light as OmniLight3D).visible = want < 0.5
	for key_id in _key_nodes:
		if keys.has(key_id):
			continue
		var key_node: Node3D = _key_nodes[key_id].key
		key_node.rotation.y += delta * 2.2
		key_node.position.y = 1.95 + sin(_elapsed * 2.6) * 0.12
	for flame_entry in _flames:
		if int(flame_entry.level) != current_level:
			continue
		if not is_instance_valid(flame_entry.node):
			continue
		var node: MeshInstance3D = flame_entry.node
		if bool(flame_entry.get("crystal", false)):
			node.rotation.y += delta * 1.4
			node.position.y = 2.0 + sin(_elapsed * 2.0) * 0.14
		else:
			var s := 1.0 + sin(_elapsed * 11.0 \
				+ float(flame_entry.phase)) * 0.18
			node.scale = Vector3(s, 1.35 * s, s)
	return events


# ---- Juicy chest open -------------------------------------------------------
# 7-step sequence on interact (boss chests run 1.5x amp):
#  1 wobble+squash anticipation (0-.45s, lid rattles, gem pulses)
#  2 stretch spring bounce (.45-.78s, elastic overshoot, hop, lid flies)
#  3 slam lid at .78s -> "chest_slam" event (main: hit-stop freeze +
#    camera shake), body lands in a squash wobble
#  4 inner gold light + slow rotating rays from the cavity
#  5 shockwave ring expanding across the floor
#  6 big stars pop, rise and spin out
#  7 magic dust: floating gold sparks drifting up, then a soft
#    residual treasure glow stays in the opened chest.
# Driven on UNSCALED time so the hit-stop freezes the world, not the chest.

const JUICE_SLAM_T := 0.78
const JUICE_END_T := 3.6


static func _ease_out_back(p: float, c := 1.70158) -> float:
	var q := clampf(p, 0.0, 1.0) - 1.0
	return 1.0 + (c + 1.0) * q * q * q + c * q * q


static func _additive_mat(color: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _build_chest_fx(chest: Dictionary) -> Dictionary:
	if not (chest.fx as Dictionary).is_empty():
		return chest.fx
	var node: Node3D = chest.node
	var boss := str((chest.def as Dictionary).get("tier", "")) == "boss"
	var gold := Color(1.0, 0.78, 0.28)
	var fx_root := Node3D.new()
	fx_root.name = "ChestJuiceFX"
	node.add_child(fx_root)
	# Treasure pile + glowing cavity slab (revealed at the slam).
	var treasure := Node3D.new()
	treasure.visible = false
	fx_root.add_child(treasure)
	var slab := _box(treasure, Vector3(0, 0.80, 0),
		Vector3(1.28, 0.20, 0.78), _emissive(gold, 2.4))
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var coin_mat := _mat(Color(0.95, 0.74, 0.30), 0.3)
	for i in 11:
		var coin := _sphere(treasure, Vector3(
			_rng.randf_range(-0.52, 0.52), 0.90 + _rng.randf() * 0.10,
			_rng.randf_range(-0.28, 0.28)), _rng.randf_range(0.09, 0.15),
			coin_mat if i % 3 else _emissive(gold, 1.8))
		coin.scale.y = 0.55
		coin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 4: inner gold light.
	var inner := OmniLight3D.new()
	inner.position = Vector3(0, 1.35, 0)
	inner.light_color = gold
	inner.light_energy = 0.0
	inner.omni_range = 8.0
	inner.visible = false
	fx_root.add_child(inner)
	# 4b: slow rotating rays fanning out of the cavity.
	var rays := Node3D.new()
	rays.position = Vector3(0, 0.92, 0)
	rays.visible = false
	fx_root.add_child(rays)
	var ray_mat := _additive_mat(gold, 0.0)
	for i in 8:
		var pivot := Node3D.new()
		pivot.rotation.y = float(i) * TAU / 8.0
		rays.add_child(pivot)
		var ray := _box(pivot, Vector3(0, 1.25, 0.52),
			Vector3(0.17, 2.7, 0.02), ray_mat)
		ray.rotation.x = 0.40
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 5: shockwave ring.
	var ring_mat := _additive_mat(Color(1.0, 0.85, 0.40), 0.0)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.84
	torus.outer_radius = 1.0
	torus.rings = 40
	torus.ring_segments = 8
	torus.material = ring_mat
	ring.mesh = torus
	ring.position = Vector3(0, 0.14, 0)
	ring.scale = Vector3(0.6, 0.35, 0.6)
	ring.visible = false
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx_root.add_child(ring)
	# 6: big pop stars (crossed sparkle blades + hot core).
	var stars: Array = []
	var star_gold := _emissive(gold, 3.2)
	var star_white := _emissive(Color(1.0, 0.97, 0.85), 3.6)
	for i in (13 if boss else 9):
		var star := Node3D.new()
		var ang := _rng.randf() * TAU
		var rad := _rng.randf_range(0.35, 1.35)
		var base := Vector3(cos(ang) * rad,
			_rng.randf_range(1.25, 2.35), sin(ang) * rad)
		star.position = base
		star.scale = Vector3.ZERO
		star.visible = false
		fx_root.add_child(star)
		var mat: Material = star_white if i % 3 == 0 else star_gold
		var blade_v := _box(star, Vector3.ZERO,
			Vector3(0.10, 0.72, 0.10), mat)
		var blade_h := _box(star, Vector3.ZERO,
			Vector3(0.72, 0.10, 0.10), mat)
		var core := _sphere(star, Vector3.ZERO, 0.11, star_white)
		for part in [blade_v, blade_h, core]:
			(part as MeshInstance3D).cast_shadow = \
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stars.append({"node": star, "base": base,
			"delay": _rng.randf_range(0.0, 0.12),
			"size": _rng.randf_range(0.55, 1.05),
			"spin": _rng.randf_range(2.2, 4.6)
				* (1.0 if i % 2 == 0 else -1.0)})
	# 7: magic dust — floating sparks drifting up out of the chest.
	var dust := CPUParticles3D.new()
	dust.position = Vector3(0, 1.0, 0)
	dust.amount = 64 if boss else 48
	dust.lifetime = 2.4
	dust.explosiveness = 0.12
	dust.randomness = 0.7
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 0.55
	dust.direction = Vector3(0, 1, 0)
	dust.spread = 30.0
	dust.gravity = Vector3(0, 0.42, 0)
	dust.initial_velocity_min = 0.35
	dust.initial_velocity_max = 0.9
	dust.damping_min = 0.35
	dust.damping_max = 0.85
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.5
	dust.color = Color(1.0, 0.84, 0.38, 0.95)
	var spark := SphereMesh.new()
	spark.radius = 0.058
	spark.height = 0.116
	spark.radial_segments = 6
	spark.rings = 4
	spark.material = _emissive(gold, 3.0)
	dust.mesh = spark
	dust.emitting = false
	fx_root.add_child(dust)
	var fx := {"root": fx_root, "treasure": treasure, "inner": inner,
		"rays": rays, "ray_mat": ray_mat, "ring": ring,
		"ring_mat": ring_mat, "stars": stars, "dust": dust,
		"amp": 1.5 if boss else 1.0}
	chest.fx = fx
	return fx


func _start_chest_juice(chest_id: String) -> void:
	var chest: Dictionary = _chest_nodes.get(chest_id, {})
	if chest.is_empty():
		return
	_build_chest_fx(chest)
	chest.juice_t = 0.0
	chest.slammed = false


func _update_chest_juice(chest_id: String, chest: Dictionary,
		delta: float, events: Array) -> void:
	var fx: Dictionary = _build_chest_fx(chest)
	var amp := float(fx.amp)
	var raw := delta / maxf(Engine.time_scale, 0.01)
	chest.juice_t = float(chest.juice_t) + minf(raw, 0.1)
	var t := float(chest.juice_t)
	var node: Node3D = chest.node
	var lid: Node3D = chest.lid
	if t < 0.45:
		# 1: wobble + squash anticipation, lid rattling against the latch.
		var p := t / 0.45
		var squash := 0.17 * sin(p * PI * 0.5) * amp
		node.scale = Vector3(1.0 + squash * 0.7, 1.0 - squash,
			1.0 + squash * 0.7)
		node.rotation.z = sin(t * 40.0) * 0.055 * p * amp
		node.position.y = 0.0
		lid.rotation.x = -0.07 * absf(sin(t * 34.0)) * p
		var gem := chest.gem as MeshInstance3D
		var gs := 1.0 + sin(t * 30.0) * 0.22 * p
		gem.scale = Vector3(gs, gs, gs)
	elif t < JUICE_SLAM_T:
		# 2: stretch spring bounce — elastic overshoot, hop, lid flies open.
		var p := (t - 0.45) / (JUICE_SLAM_T - 0.45)
		var sy := 1.0 + 0.22 * amp * sin(p * PI * 0.85) \
			- 0.17 * amp * (1.0 - p) * (1.0 - p)
		node.scale = Vector3(1.0 - (sy - 1.0) * 0.55, sy,
			1.0 - (sy - 1.0) * 0.55)
		node.rotation.z = sin(t * 40.0) * 0.04 * (1.0 - p)
		node.position.y = sin(p * PI) * 0.22 * amp
		lid.rotation.x = -1.90 * _ease_out_back(p, 1.2)
		(chest.gem as MeshInstance3D).visible = false
		(chest.light as OmniLight3D).visible = false
	else:
		# 3: slam — lid hits the open stop, body lands, world freezes.
		if not bool(chest.slammed):
			chest.slammed = true
			(fx.treasure as Node3D).visible = true
			(fx.inner as OmniLight3D).visible = true
			(fx.rays as Node3D).visible = true
			(fx.ring as MeshInstance3D).visible = true
			(fx.dust as CPUParticles3D).emitting = true
			for star in fx.stars:
				(star.node as Node3D).visible = true
			events.append({"type": "chest_slam", "id": chest_id,
				"hitstop": 0.09 * amp, "shake": 0.55 * amp,
				"pos": node.global_position})
		var s := t - JUICE_SLAM_T
		var decay := exp(-s * 6.0)
		lid.rotation.x = -1.85 - 0.15 * sin(s * 15.0) * decay
		var sy := 1.0 - 0.20 * amp * decay * cos(s * 17.0)
		node.scale = Vector3(1.0 + (1.0 - sy) * 0.6, sy,
			1.0 + (1.0 - sy) * 0.6)
		node.rotation.z = sin(s * 22.0) * 0.03 * decay
		node.position.y = 0.0
		# 4: inner gold light ramps, pulses, settles to a residual glow.
		var inner := fx.inner as OmniLight3D
		if s < 0.35:
			inner.light_energy = lerpf(0.0, 2.8 * amp, s / 0.35)
		elif t < 2.8:
			inner.light_energy = 1.9 * amp + sin(t * 5.0) * 0.3
		else:
			inner.light_energy = maxf(0.9,
				inner.light_energy - raw * 1.6)
		# 4b: rays rotate slowly, fade in then out.
		var rays := fx.rays as Node3D
		rays.rotation.y += raw * 0.45
		var ray_a := 0.34 * clampf(s / 0.35, 0.0, 1.0) \
			* clampf((3.4 - t) / 0.8, 0.0, 1.0)
		(fx.ray_mat as StandardMaterial3D).albedo_color.a = ray_a
		var rp := 1.0 + sin(t * 3.2) * 0.06
		rays.scale = Vector3(rp, rp, rp)
		rays.visible = ray_a > 0.004
		# 5: shockwave ring.
		var ring := fx.ring as MeshInstance3D
		var ring_p := s / 0.7
		if ring_p < 1.0:
			var e := 1.0 - pow(1.0 - ring_p, 3.0)
			var rs := 0.6 + e * 4.8 * amp
			ring.scale = Vector3(rs, 0.35, rs)
			(fx.ring_mat as StandardMaterial3D).albedo_color.a = \
				0.85 * (1.0 - ring_p)
			ring.visible = true
		else:
			ring.visible = false
		# 6: big stars pop, rise, spin, shrink out.
		for star in fx.stars:
			var sp := (s - float(star.delay)) / 0.95
			var snode := star.node as Node3D
			if sp <= 0.0 or sp >= 1.0:
				snode.scale = Vector3.ZERO
				snode.visible = sp < 1.0
				continue
			snode.visible = true
			var pop := _ease_out_back(clampf(sp * 2.4, 0.0, 1.0), 2.6)
			var shrink := 1.0 - smoothstep(0.68, 1.0, sp)
			var sc := float(star.size) * pop * shrink
			snode.scale = Vector3(sc, sc, sc)
			snode.position = (star.base as Vector3) \
				+ Vector3(0, sp * 1.0, 0)
			snode.rotation.y += raw * float(star.spin)
			snode.rotation.z += raw * float(star.spin) * 0.6
		# 7: magic dust floats up, then stops spawning.
		(fx.dust as CPUParticles3D).emitting = t < 2.7
	if t >= JUICE_END_T:
		chest.juice_t = -1.0
		chest.open01 = 1.0
		node.scale = Vector3.ONE
		node.rotation.z = 0.0
		node.position.y = 0.0
		lid.rotation.x = -1.85
		(fx.rays as Node3D).visible = false
		(fx.ring as MeshInstance3D).visible = false
		(fx.dust as CPUParticles3D).emitting = false
		(fx.inner as OmniLight3D).light_energy = 0.9
		for star in fx.stars:
			(star.node as Node3D).visible = false


## Test/QA snapshot of one chest's juice sequence.
func chest_juice_state(chest_id: String) -> Dictionary:
	var chest: Dictionary = _chest_nodes.get(chest_id, {})
	if chest.is_empty():
		return {}
	var t := float(chest.get("juice_t", -1.0))
	var phase := "idle"
	if t >= 0.0 and t < 0.45:
		phase = "anticipation"
	elif t >= 0.45 and t < JUICE_SLAM_T:
		phase = "stretch"
	elif t >= JUICE_SLAM_T:
		phase = "slam_fx"
	elif opened_chests.has(chest_id):
		phase = "open"
	var out := {"phase": phase, "t": t,
		"lid_rot": (chest.lid as Node3D).rotation.x,
		"scale_y": (chest.node as Node3D).scale.y,
		"rot_z": (chest.node as Node3D).rotation.z,
		"slammed": bool(chest.get("slammed", false)),
		"ring_visible": false, "ring_scale": 0.0,
		"rays_visible": false, "rays_rot_y": 0.0, "ray_alpha": 0.0,
		"stars_popped": 0, "dust_emitting": false,
		"inner_energy": 0.0, "treasure_visible": false}
	var fx: Dictionary = chest.get("fx", {})
	if not fx.is_empty():
		out.ring_visible = (fx.ring as MeshInstance3D).visible
		out.ring_scale = (fx.ring as MeshInstance3D).scale.x
		out.rays_visible = (fx.rays as Node3D).visible
		out.rays_rot_y = (fx.rays as Node3D).rotation.y
		out.ray_alpha = (fx.ray_mat as StandardMaterial3D) \
			.albedo_color.a
		out.dust_emitting = (fx.dust as CPUParticles3D).emitting
		out.inner_energy = (fx.inner as OmniLight3D).light_energy
		out.treasure_visible = (fx.treasure as Node3D).visible
		var popped := 0
		for star in fx.stars:
			if (star.node as Node3D).visible \
					and (star.node as Node3D).scale.x > 0.05:
				popped += 1
		out.stars_popped = popped
	return out


func _refresh_state_visuals() -> void:
	for key_id in _key_nodes:
		(_key_nodes[key_id].node as Node3D).visible = not keys.has(key_id)
	for door_id in _door_nodes:
		var door: Dictionary = _door_nodes[door_id]
		door.open01 = 1.0 if doors_open.has(door_id) else 0.0
		(door.slab as Node3D).position.y = -4.05 * float(door.open01)
		if doors_open.has(door_id):
			_remove_tagged_colliders(int(door.level), "door:" + door_id)
	_gate_open01 = 1.0 if boss_gate_open else 0.0
	if _gate_bars:
		_gate_bars.position.y = 4.7 * _gate_open01
	if boss_gate_open:
		_remove_tagged_colliders(3, "boss_gate")
	for chest_id in _chest_nodes:
		var chest: Dictionary = _chest_nodes[chest_id]
		chest.open01 = 1.0 if opened_chests.has(chest_id) else 0.0
		chest.juice_t = -1.0
		chest.slammed = opened_chests.has(chest_id)
		(chest.node as Node3D).scale = Vector3.ONE
		(chest.node as Node3D).rotation.z = 0.0
		(chest.node as Node3D).position.y = 0.0
		(chest.lid as Node3D).rotation.x = -1.85 * float(chest.open01)
		(chest.gem as MeshInstance3D).visible = \
			not opened_chests.has(chest_id)
		(chest.gem as MeshInstance3D).scale = Vector3.ONE
		(chest.light as OmniLight3D).visible = \
			not opened_chests.has(chest_id)
		var fx: Dictionary = chest.get("fx", {})
		if not fx.is_empty():
			(fx.treasure as Node3D).visible = \
				opened_chests.has(chest_id)
			(fx.inner as OmniLight3D).visible = \
				opened_chests.has(chest_id)
			(fx.inner as OmniLight3D).light_energy = 0.9
			(fx.rays as Node3D).visible = false
			(fx.ring as MeshInstance3D).visible = false
			(fx.dust as CPUParticles3D).emitting = false
			for star in fx.stars:
				(star.node as Node3D).visible = false


# ---- Save state -------------------------------------------------------------------

func to_dict() -> Dictionary:
	var revealed_out: Dictionary = {}
	for level in revealed:
		revealed_out[str(level)] = (revealed[level] as Dictionary).keys()
	return {"keys": keys.keys(), "opened_chests": opened_chests.keys(),
		"doors_open": doors_open.keys(), "revealed": revealed_out,
		"boss_gate_open": boss_gate_open, "boss_cleared": boss_cleared_flag,
		"current_level": current_level, "active": active,
		"game_floor": game_floor,
		"return_pos": [return_pos.x, return_pos.y, return_pos.z]}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	keys.clear()
	for id in data.get("keys", []):
		keys[str(id)] = true
	opened_chests.clear()
	for id in data.get("opened_chests", []):
		opened_chests[str(id)] = true
	doors_open.clear()
	for id in data.get("doors_open", []):
		doors_open[str(id)] = true
	revealed = {1: {}, 2: {}, 3: {}}
	var revealed_in: Dictionary = data.get("revealed", {})
	for level_key in revealed_in:
		var level := clampi(int(level_key), 1, 3)
		for room_id in revealed_in[level_key]:
			(revealed[level] as Dictionary)[str(room_id)] = true
	boss_gate_open = bool(data.get("boss_gate_open", false))
	boss_cleared_flag = bool(data.get("boss_cleared", false))
	current_level = clampi(int(data.get("current_level", 1)), 1, 3)
	game_floor = maxi(1, int(data.get("game_floor", 1)))
	var rp: Array = data.get("return_pos", [])
	if rp.size() == 3:
		return_pos = Vector3(float(rp[0]), float(rp[1]), float(rp[2]))
	if _built:
		_refresh_state_visuals()
