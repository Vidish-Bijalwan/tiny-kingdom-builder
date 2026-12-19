extends Node3D
## Tiny Kingdom Builder v0.3 — hex island placement, resources, villagers.
##
## Design: see DESIGN.md. Building meshes live in scripts/buildings.gd.
## Controls: mouse place · 1-5 select · WASD/edge/middle-drag pan
##           Q/E or right-drag rotate · wheel zoom-to-cursor · F focus keep

const BuildingsScript := preload("res://scripts/buildings.gd")

const GRID_W := 13
const GRID_H := 11
const TILE := 1.7  # KayKit hex tile scale
const HEX_W := 2.0 * TILE
const HEX_D := 1.732 * TILE
const TICK_SECONDS := 2.0 # production tick
const DAY_TICKS := 15     # 15 ticks = 1 day (30 seconds)

const CATALOG := {
	"house":  {"name": "House",       "wood": 30, "stone": 0,  "key": "1", "desc": "+4 pop"},
	"lumber": {"name": "Lumber Camp", "wood": 40, "stone": 0,  "key": "2", "desc": "+2 wood"},
	"quarry": {"name": "Quarry",      "wood": 30, "stone": 0,  "key": "3", "desc": "+2 stone"},
	"farm":   {"name": "Farm",        "wood": 25, "stone": 0,  "key": "4", "desc": "+3 food"},
	"tower":  {"name": "Tower",       "wood": 50, "stone": 30, "key": "5", "desc": "defence"},
}

var resources := {"wood": 160, "stone": 40, "gold": 50, "food": 60}
var population := 4
var pop_cap := 4
var day := 1
var tick_count := 0
var tick_timer := 0.0
var won := false

var occupied := {}        # Vector2i cell -> {"type": String, "node": Node3D}
var counts := {}          # building type -> how many built
var villagers: Array = [] # {"node": Node3D, "target": Vector3}

var selected := ""        # building type being placed, "" = none
var demolish_mode := false
var ghost: Node3D = null
var ghost_cell := Vector2i(-1, -1)
var ghost_valid := false

var camera: Camera3D
# Camera: desired state is set by input, current state eases toward it
# every frame, so pan/rotate/zoom all glide instead of snapping.
var cam_target := Vector3(0, 0, 1)
var cam_yaw := 0.0
var cam_distance := 36.0
var cam_pitch_offset := 0.0
var desired_target := Vector3(0, 0, 1)
var desired_yaw := 0.0
var desired_distance := 36.0
var desired_pitch_offset := 0.0
var _dragging_pan := false
var _dragging_rotate := false
var _right_press_pos := Vector2.ZERO
var _right_dragged := false

var resource_label: Label
var objective_label: Label
var message_label: Label
var build_buttons := {}
var animated_parts: Array = []  # {node, kind, phase} windmill fans, saws, tower tops
var sway_trees: Array = []
var drifting_clouds: Array = []


func _ready() -> void:
	randomize()
	_build_world()
	_build_camera()
	_build_hud()
	# Starting kingdom: keep in the middle, a few buildings around it.
	_place("keep", Vector2i(6, 5), true)
	_place("house", Vector2i(4, 5), true)
	_place("house", Vector2i(7, 6), true)
	_place("lumber", Vector2i(5, 6), true)
	_place("farm", Vector2i(8, 5), true)
	_place("quarry", Vector2i(6, 3), true)
	for i in 6:
		_spawn_villager()
	_recount()
	_update_hud()
	_show_message("Welcome, founder! Pick a building below (keys 1-5), click a tile to build.")


# ------------------------------------------------------------------ grid math

func _cell_to_world(cell: Vector2i) -> Vector3:
	# Axial hex coordinates (q, r), pointy-top KayKit tiles.
	return Vector3(HEX_W * (cell.x + 0.5 * cell.y - 6.5), 0.0, HEX_D * (cell.y - 5))


func _world_to_cell(pos: Vector3) -> Vector2i:
	var r := pos.z / HEX_D + 5.0
	var q := pos.x / HEX_W + 6.5 - 0.5 * r
	# Cube rounding for axial coordinates.
	var x := q
	var z := r
	var y := -x - z
	var rx := roundf(x)
	var ry := roundf(y)
	var rz := roundf(z)
	var dx := absf(rx - x)
	var dy := absf(ry - y)
	var dz := absf(rz - z)
	if dx > dy and dx > dz:
		rx = -ry - rz
	elif dy > dz:
		ry = -rx - rz
	else:
		rz = -rx - ry
	return Vector2i(int(rx), int(rz))


func _in_grid(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= GRID_W or cell.y >= GRID_H:
		return false
	var nx := (cell.x + 0.5 * cell.y - 6.5) / 6.2
	var nz := (cell.y - 5.0) / 5.0
	return nx * nx + nz * nz <= 1.0


func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	return mat


func _box(parent: Node, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _mat(color)
	node.position = pos
	parent.add_child(node)
	return node


func _tile_model(path: String, pos: Vector3, rot_y := 0.0, scale_factor := TILE, tint := Color.TRANSPARENT) -> void:
	var scene: PackedScene = load(path)
	if not scene:
		return
	var tile := scene.instantiate()
	tile.position = pos
	tile.rotation.y = rot_y
	tile.scale = Vector3.ONE * scale_factor
	if tint.a > 0.0:
		for node in tile.find_children("*", "MeshInstance3D", true, false):
			(node as MeshInstance3D).material_override = _mat(tint)
	add_child(tile)
	if "tree_single" in path:
		sway_trees.append({"node": tile, "phase": randf() * TAU})
	elif "cloud" in path:
		drifting_clouds.append(tile)


func _build_world() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.76, 0.88)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.92, 0.94, 0.96)
	env.ambient_light_energy = 0.32
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.76, 0.88)
	env.fog_density = 0.004
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.0
	env.adjustment_brightness = 0.95
	env.adjustment_contrast = 1.05
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	add_child(sun)

	# Deep sea under everything.
	_box(self, Vector3(0, -2.2, 0), Vector3(220, 0.5, 220), Color(0.08, 0.3, 0.42))

	# Hex island: KayKit grass tiles, a road through the middle,
	# water hexes as the coast ring.
	var road_row := 6
	for r in range(-2, GRID_H + 2):
		for q in range(-3, GRID_W + 3):
			var cell := Vector2i(q, r)
			var pos := _cell_to_world(cell)
			if _in_grid(cell):
				if r == road_row and q >= 2 and q <= 10:
					_tile_model("res://assets/kaykit/tiles/hex_road_A.gltf", pos, 0.0, TILE, Color(0.55, 0.45, 0.32))
				else:
					_tile_model("res://assets/kaykit/tiles/hex_grass.gltf", pos)
			else:
				var nx := (q + 0.5 * r - 6.5) / 7.6
				var nz := (r - 5.0) / 6.2
				if nx * nx + nz * nz <= 1.0:
					_tile_model("res://assets/kaykit/tiles/hex_water.gltf", pos + Vector3(0, 0.55, 0), 0.0, TILE, Color(0.09, 0.3, 0.42))

	# Nature dressing on the island rim (outside the buildable area):
	# pine clusters, rocks, and banner-style mountains at the back.
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 46:
		var angle := rng.randf() * TAU
		var radius := rng.randf_range(0.92, 1.04)
		var pos := Vector3(cos(angle) * 21.5 * radius, 0, sin(angle) * 15.5 * radius + 1.0)
		if pos.z > 13.0:
			continue
		_make_tree(pos, rng.randf_range(0.8, 1.3))
	for i in 8:
		_tile_model("res://assets/kaykit/nature/rock_single_A.gltf" if i % 2 == 0
			else "res://assets/kaykit/nature/rock_single_C.gltf",
			Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-14, 12)),
			rng.randf() * TAU, rng.randf_range(1.2, 2.0))

	# KayKit clouds drifting over the island.
	for i in 6:
		_tile_model("res://assets/kaykit/nature/cloud_big.gltf" if i % 2 == 0
			else "res://assets/kaykit/nature/cloud_small.gltf",
			Vector3(randf_range(-42, 42), randf_range(17, 23), randf_range(-46, -18)),
			0.0, randf_range(2.2, 3.4))


func _make_tree(pos: Vector3, scale_factor: float) -> void:
	_tile_model("res://assets/kaykit/nature/tree_single_A.gltf" if randf() < 0.5
		else "res://assets/kaykit/nature/tree_single_B.gltf",
		pos, randf() * TAU, scale_factor * 2.6)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 50.0
	add_child(camera)
	_update_camera()


func _update_camera(delta := 0.0) -> void:
	if delta > 0.0:
		var k := 1.0 - exp(-5.5 * delta)  # frame-rate independent smoothing
		cam_target = cam_target.lerp(desired_target, k)
		cam_yaw = lerp_angle(cam_yaw, desired_yaw, k)
		cam_distance = lerpf(cam_distance, desired_distance, k)
		cam_pitch_offset = lerpf(cam_pitch_offset, desired_pitch_offset, k)
	# Pitch eases with zoom: low and cinematic up close, steep overview far out.
	var zoom_t := clampf((cam_distance - 12.0) / 43.0, 0.0, 1.0)
	var pitch := lerpf(0.62, 0.98, zoom_t) + cam_pitch_offset
	pitch = clampf(pitch, 0.35, 1.25)
	var offset := Vector3(
		sin(cam_yaw) * cos(pitch),
		sin(pitch),
		cos(cam_yaw) * cos(pitch)) * cam_distance
	camera.position = cam_target + offset
	camera.look_at(cam_target, Vector3.UP)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	resource_label = _make_label(layer, Vector2(24, 16), 27)
	objective_label = _make_label(layer, Vector2(24, 54), 20)
	message_label = _make_label(layer, Vector2(190, 96), 24)
	message_label.size = Vector2(900, 40)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.position = Vector2(-475, -86)
	bar.size = Vector2(950, 70)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 10)
	layer.add_child(bar)

	for type in CATALOG:
		var info: Dictionary = CATALOG[type]
		var button := Button.new()
		button.custom_minimum_size = Vector2(142, 64)
		button.add_theme_font_size_override("font_size", 17)
		button.text = "%s  %s\n%sw%s · %s" % [info.key, info.name, info.wood,
			("+%ss" % info.stone) if info.stone > 0 else "", info.desc]
		button.pressed.connect(_select_building.bind(type))
		bar.add_child(button)
		build_buttons[type] = button

	var demolish := Button.new()
	demolish.custom_minimum_size = Vector2(118, 64)
	demolish.add_theme_font_size_override("font_size", 17)
	demolish.text = "B  Demolish\n50% refund"
	demolish.pressed.connect(_toggle_demolish)
	bar.add_child(demolish)


func _make_label(parent: Node, pos: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.position = pos
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label


func _update_hud() -> void:
	resource_label.text = "Wood %d   Stone %d   Gold %d   Food %d   Pop %d/%d   Day %d" % [
		resources.wood, resources.stone, resources.gold, resources.food,
		population, pop_cap, day]
	objective_label.text = "Objective: grow to 40 population" + (
		"  ·  placing: %s (click a tile)" % CATALOG[selected].name if selected != "" else "") + (
		"  ·  DEMOLISH: click a building" if demolish_mode else "")
	for type in build_buttons:
		var info: Dictionary = CATALOG[type]
		build_buttons[type].disabled = resources.wood < info.wood or resources.stone < info.stone


func _show_message(text: String) -> void:
	message_label.text = text


# ------------------------------------------------------------------ building

func _select_building(type: String) -> void:
	demolish_mode = false
	selected = type
	_refresh_ghost()
	_update_hud()


func _toggle_demolish() -> void:
	demolish_mode = not demolish_mode
	selected = ""
	_refresh_ghost()
	_update_hud()


func _cancel_selection() -> void:
	selected = ""
	demolish_mode = false
	_refresh_ghost()
	_update_hud()


func _refresh_ghost() -> void:
	if ghost:
		ghost.queue_free()
		ghost = null
	if selected == "":
		return
	ghost = BuildingsScript.make(selected)
	add_child(ghost)
	_tint_ghost(Color(0.4, 1, 0.4, 0.55))


func _tint_ghost(color: Color) -> void:
	if not ghost:
		return
	for node in ghost.find_children("*", "MeshInstance3D", true, false):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		node.material_override = mat


func _can_afford(type: String) -> bool:
	var info: Dictionary = CATALOG[type]
	return resources.wood >= info.wood and resources.stone >= info.stone


func _place(type: String, cell: Vector2i, free := false) -> bool:
	if not _in_grid(cell) or occupied.has(cell):
		return false
	if not free:
		if not _can_afford(type):
			_show_message("Not enough resources for %s." % CATALOG[type].name)
			_play_tone(140.0, 0.18)
			return false
		resources.wood -= CATALOG[type].wood
		resources.stone -= CATALOG[type].stone
	var node: Node3D = BuildingsScript.make(type)
	node.position = _cell_to_world(cell)
	node.rotation.y = [0.0, PI / 2, PI, -PI / 2][randi() % 4] if type == "house" else 0.0
	add_child(node)
	occupied[cell] = {"type": type, "node": node}
	if not free:
		node.scale = Vector3.ONE * 0.05
		var tween := create_tween()
		tween.tween_property(node, "scale", Vector3.ONE, 0.45) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_register_animated_parts(node, type)
	if type == "house":
		_spawn_villager()
		_spawn_villager()
	_recount()
	_update_hud()
	if not free:
		_play_tone(520.0, 0.1)
		_burst(node.position + Vector3(0, 0.6, 0), Color(0.85, 0.75, 0.5))
	return true


func _register_animated_parts(node: Node3D, type: String) -> void:
	for child in node.find_children("*", "Node3D", true, false):
		var n := child as Node3D
		if "fan" in n.name:
			animated_parts.append({"node": n, "kind": "fan", "phase": randf() * TAU})
		elif "saw" in n.name:
			animated_parts.append({"node": n, "kind": "saw", "phase": randf() * TAU})
		elif "tower" in n.name and "top" in n.name:
			animated_parts.append({"node": n, "kind": "tower_top", "phase": randf() * TAU})
	# Chimney smoke for lived-in / working buildings.
	match type:
		"house":
			_add_smoke(node, Vector3(0.35, 1.75, 0.1))
		"keep":
			_add_smoke(node, Vector3(0.6, 5.6, 0.2))
		"lumber", "quarry":
			_add_smoke(node, Vector3(-0.4, 1.6, -0.3))
		"tavern", "blacksmith":
			_add_smoke(node, Vector3(0.3, 2.0, 0.0))


func _add_smoke(parent: Node3D, pos: Vector3) -> void:
	var particles := CPUParticles3D.new()
	particles.position = pos
	particles.amount = 9
	particles.lifetime = 2.4
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.12
	particles.direction = Vector3(0.25, 1, 0.05)
	particles.spread = 14.0
	particles.initial_velocity_min = 0.55
	particles.initial_velocity_max = 0.85
	particles.gravity = Vector3(0.18, 0.25, 0)
	particles.scale_amount_min = 0.14
	particles.scale_amount_max = 0.3
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.92, 0.92, 0.94, 0.5))
	ramp.set_color(1, Color(0.92, 0.92, 0.94, 0.0))
	particles.color_ramp = ramp
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1, 0.55)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	particles.mesh = mesh
	parent.add_child(particles)
	particles.emitting = true


func _update_animations(delta: float) -> void:
	for part in animated_parts:
		var node: Node3D = part.node
		if not is_instance_valid(node):
			continue
		match part.kind:
			"fan":  # windmill blades
				node.rotate_object_local(Vector3.FORWARD, delta * 1.6)
			"saw":  # lumbermill saw blade
				node.rotate_object_local(Vector3.RIGHT, delta * 7.0)
			"tower_top":  # lookout slowly scanning
				node.rotation.y = sin(_elapsed * 0.45 + part.phase) * 0.7
	for tree in sway_trees:
		var node: Node3D = tree.node
		if is_instance_valid(node):
			node.rotation.z = sin(_elapsed * 1.1 + tree.phase) * 0.022
	for cloud in drifting_clouds:
		if is_instance_valid(cloud):
			cloud.position.x += delta * 0.55
			if cloud.position.x > 55.0:
				cloud.position.x = -55.0


func _demolish(cell: Vector2i) -> void:
	if not occupied.has(cell):
		return
	var entry: Dictionary = occupied[cell]
	if entry.type == "keep":
		_show_message("The Keep cannot be demolished.")
		_play_tone(140.0, 0.18)
		return
	resources.wood += int(CATALOG[entry.type].wood / 2)
	_burst(entry.node.position + Vector3(0, 0.8, 0), Color(0.7, 0.6, 0.5))
	entry.node.queue_free()
	occupied.erase(cell)
	_recount()
	population = mini(population, pop_cap)
	_update_hud()
	_play_tone(220.0, 0.15)


func _recount() -> void:
	counts.clear()
	pop_cap = 4
	for cell in occupied:
		var type: String = occupied[cell].type
		counts[type] = int(counts.get(type, 0)) + 1
		if type == "house":
			pop_cap += 4


# ------------------------------------------------------------------ villagers

func _spawn_villager() -> void:
	if villagers.size() >= 42:
		return
	var node := Node3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.2
	body_mesh.height = 0.85
	body_mesh.radial_segments = 10
	var body := MeshInstance3D.new()
	body.mesh = body_mesh
	var tunic: Color = [Color(0.75, 0.4, 0.3), Color(0.35, 0.55, 0.8), Color(0.45, 0.7, 0.4),
		Color(0.8, 0.65, 0.3), Color(0.6, 0.45, 0.75)][randi() % 5]
	body.material_override = _mat(tunic)
	body.position.y = 0.45
	node.add_child(body)
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.19
	head_mesh.height = 0.38
	head_mesh.radial_segments = 10
	head_mesh.rings = 5
	var head := MeshInstance3D.new()
	head.mesh = head_mesh
	head.material_override = _mat(Color(0.96, 0.76, 0.6))
	head.position.y = 1.05
	node.add_child(head)
	node.position = _random_walk_point()
	add_child(node)
	villagers.append({"node": node, "target": _random_walk_point(),
		"speed": randf_range(1.1, 1.7), "phase": randf() * TAU})


func _random_walk_point() -> Vector3:
	if occupied.is_empty():
		return Vector3.ZERO
	var cells := occupied.keys()
	var cell: Vector2i = cells[randi() % cells.size()]
	return _cell_to_world(cell) + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2))


func _update_villagers(delta: float, elapsed: float) -> void:
	for villager in villagers:
		var node: Node3D = villager.node
		var to_target: Vector3 = villager.target - node.position
		to_target.y = 0
		if to_target.length() < 0.4:
			villager.target = _random_walk_point()
			continue
		var dir := to_target.normalized()
		node.position += dir * villager.speed * delta
		node.rotation.y = lerp_angle(node.rotation.y, atan2(dir.x, dir.z), 8.0 * delta)
		node.position.y = absf(sin(elapsed * 8.0 + villager.phase)) * 0.06


# ------------------------------------------------------------------ economy

func _tick() -> void:
	tick_count += 1
	if tick_count % DAY_TICKS == 0:
		day += 1
	resources.wood += 2 * int(counts.get("lumber", 0))
	resources.stone += 2 * int(counts.get("quarry", 0))
	resources.food += 3 * int(counts.get("farm", 0))
	resources.gold += 1 * int(counts.get("house", 0))
	# People eat; hungry kingdoms shrink, fed kingdoms grow.
	resources.food -= ceili(population / 6.0)
	if resources.food < 0:
		resources.food = 0
		if population > 2:
			population -= 1
			_show_message("Food shortage! Build more Farms — a villager left.")
	elif population < pop_cap and randf() < 0.55:
		population += 1
	if population >= 40 and not won:
		won = true
		_show_message("40 population! Your tiny kingdom is thriving. Keep growing!")
		_play_tone(880.0, 0.3)
	_update_hud()


# ------------------------------------------------------------------ input/loop

var _elapsed := 0.0


func _process(delta: float) -> void:
	_elapsed += delta
	tick_timer += delta
	if tick_timer >= TICK_SECONDS:
		tick_timer = 0.0
		_tick()
	_update_villagers(delta, _elapsed)
	_update_animations(delta)
	_pan_camera(delta)
	_update_ghost()


func _pan_camera(delta: float) -> void:
	var input_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input_dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input_dir.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input_dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input_dir.y += 1
	# Screen-edge panning (not over the build bar at the bottom).
	var mouse := get_viewport().get_mouse_position()
	var view := get_viewport().get_visible_rect().size
	var edge := 14.0
	if mouse.x >= 0.0 and mouse.y >= 0.0 and mouse.x < view.x and mouse.y < view.y - 96.0:
		if mouse.x < edge:
			input_dir.x -= 1
		elif mouse.x > view.x - edge:
			input_dir.x += 1
		if mouse.y < edge:
			input_dir.y -= 1
		elif mouse.y > view.y - 96.0 - edge:
			input_dir.y += 1
	if Input.is_key_pressed(KEY_Q):
		desired_yaw += 1.5 * delta
	if Input.is_key_pressed(KEY_E):
		desired_yaw -= 1.5 * delta
	if input_dir != Vector2.ZERO:
		input_dir = input_dir.normalized()
		var forward := Vector3(-sin(desired_yaw), 0, -cos(desired_yaw))
		var right := Vector3(cos(desired_yaw), 0, -sin(desired_yaw))
		var speed := desired_distance * 0.55
		if Input.is_key_pressed(KEY_SHIFT):
			speed *= 2.2
		desired_target += (right * input_dir.x - forward * input_dir.y) * speed * delta
		desired_target.x = clampf(desired_target.x, -24.0, 24.0)
		desired_target.z = clampf(desired_target.z, -24.0, 24.0)
	_update_camera(delta)


func _ground_point() -> Vector3:
	var mouse := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(mouse)
	var direction := camera.project_ray_normal(mouse)
	if absf(direction.y) < 0.0001:
		return desired_target
	var t := -origin.y / direction.y
	if t < 0.0:
		return desired_target
	return origin + direction * t


func _mouse_cell() -> Vector2i:
	var mouse := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(mouse)
	var direction := camera.project_ray_normal(mouse)
	if absf(direction.y) < 0.0001:
		return Vector2i(-1, -1)
	var t := -origin.y / direction.y
	if t < 0:
		return Vector2i(-1, -1)
	return _world_to_cell(origin + direction * t)


func _update_ghost() -> void:
	if not ghost:
		return
	ghost_cell = _mouse_cell()
	if _in_grid(ghost_cell):
		ghost.visible = true
		ghost.position = _cell_to_world(ghost_cell)
		ghost_valid = not occupied.has(ghost_cell) and _can_afford(selected)
		_tint_ghost(Color(0.4, 1, 0.4, 0.55) if ghost_valid else Color(1, 0.35, 0.35, 0.55))
	else:
		ghost.visible = false
		ghost_valid = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed:
					var before := _ground_point()
					desired_distance = clampf(desired_distance * 0.87, 12.0, 55.0)
					# Zoom toward the cursor, not just the island centre.
					desired_target = desired_target.lerp(before, 0.16)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					desired_distance = clampf(desired_distance * 1.15, 12.0, 55.0)
			MOUSE_BUTTON_MIDDLE:
				_dragging_pan = event.pressed
			MOUSE_BUTTON_RIGHT:
				if event.pressed:
					_dragging_rotate = true
					_right_dragged = false
					_right_press_pos = event.position
				else:
					_dragging_rotate = false
					if not _right_dragged:
						_cancel_selection()
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					var cell := _mouse_cell()
					if demolish_mode:
						_demolish(cell)
					elif selected != "" and _in_grid(cell):
						_place(selected, cell)
	if event is InputEventMouseMotion:
		if _dragging_pan:
			var forward := Vector3(-sin(desired_yaw), 0, -cos(desired_yaw))
			var right := Vector3(cos(desired_yaw), 0, -sin(desired_yaw))
			var k := desired_distance * 0.0016
			desired_target -= right * event.relative.x * k
			desired_target += forward * event.relative.y * k
			desired_target.x = clampf(desired_target.x, -24.0, 24.0)
			desired_target.z = clampf(desired_target.z, -24.0, 24.0)
		elif _dragging_rotate:
			if event.position.distance_to(_right_press_pos) > 5.0:
				_right_dragged = true
			if _right_dragged:
				desired_yaw -= event.relative.x * 0.005
				desired_pitch_offset = clampf(
					desired_pitch_offset + event.relative.y * 0.003, -0.28, 0.28)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: _select_building("house")
			KEY_2: _select_building("lumber")
			KEY_3: _select_building("quarry")
			KEY_4: _select_building("farm")
			KEY_5: _select_building("tower")
			KEY_B: _toggle_demolish()
			KEY_F: desired_target = _cell_to_world(Vector2i(6, 5))  # focus the keep
			KEY_HOME:
				desired_target = Vector3(0, 0, 1)
				desired_yaw = 0.0
				desired_distance = 36.0
				desired_pitch_offset = 0.0
			KEY_ESCAPE: _cancel_selection()


# ------------------------------------------------------------------ juice

func _burst(pos: Vector3, color: Color) -> void:
	var particles := CPUParticles3D.new()
	particles.position = pos
	particles.amount = 24
	particles.lifetime = 0.6
	particles.one_shot = true
	particles.explosiveness = 0.9
	particles.direction = Vector3.UP
	particles.spread = 180.0
	particles.initial_velocity_min = 2.0
	particles.initial_velocity_max = 4.5
	particles.gravity = Vector3(0, -7, 0)
	particles.color = color
	var mesh := SphereMesh.new()
	mesh.radius = 0.09
	mesh.height = 0.18
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material = mat
	particles.mesh = mesh
	add_child(particles)
	particles.emitting = true
	get_tree().create_timer(0.9).timeout.connect(particles.queue_free)


func _play_tone(frequency: float, seconds: float) -> void:
	var sample_rate := 22050
	var frames := int(sample_rate * seconds)
	var data := PackedByteArray()
	data.resize(frames)
	for i in frames:
		var t := float(i) / sample_rate
		var fade := 1.0 - float(i) / frames
		data[i] = int(128.0 + 65.0 * fade * sin(TAU * frequency * t))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = sample_rate
	stream.data = data
	var player_node := AudioStreamPlayer.new()
	player_node.stream = stream
	add_child(player_node)
	player_node.play()
	player_node.finished.connect(player_node.queue_free)
