extends Node3D
## Tiny Kingdom Builder v0.1 — grid placement, resources, villagers.
##
## Design: see DESIGN.md. Building meshes live in scripts/buildings.gd.
## Controls: mouse place · 1-5 select building · WASD pan · Q/E rotate
##           wheel zoom · right-click/Esc cancel · B demolish

const BuildingsScript := preload("res://scripts/buildings.gd")

const GRID := 16          # 16 x 16 buildable cells
const CELL := 2.0         # metres per cell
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
var cam_target := Vector3.ZERO
var cam_yaw := 0.0
var cam_distance := 34.0

var resource_label: Label
var objective_label: Label
var message_label: Label
var build_buttons := {}


func _ready() -> void:
	randomize()
	_build_world()
	_build_camera()
	_build_hud()
	# Starting kingdom: keep in the middle, a few buildings around it.
	_place("keep", Vector2i(7, 7), true)
	_place("house", Vector2i(6, 8), true)
	_place("house", Vector2i(9, 8), true)
	_place("lumber", Vector2i(5, 6), true)
	_place("farm", Vector2i(10, 6), true)
	_place("quarry", Vector2i(10, 10), true)
	for i in 6:
		_spawn_villager()
	_recount()
	_update_hud()
	_show_message("Welcome, founder! Pick a building below (keys 1-5), click a tile to build.")


# ------------------------------------------------------------------ grid math

func _cell_to_world(cell: Vector2i) -> Vector3:
	var half := GRID * CELL / 2.0
	return Vector3(cell.x * CELL - half + CELL / 2.0, 0, cell.y * CELL - half + CELL / 2.0)


func _world_to_cell(pos: Vector3) -> Vector2i:
	var half := GRID * CELL / 2.0
	return Vector2i(floori((pos.x + half) / CELL), floori((pos.z + half) / CELL))


func _in_grid(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < GRID and cell.y < GRID


# ------------------------------------------------------------------ world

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


func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.7, 0.92)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.82, 0.95)
	env.ambient_light_energy = 0.45
	env.fog_enabled = true
	env.fog_light_color = Color(0.45, 0.7, 0.92)
	env.fog_density = 0.006
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)

	# Sea, island slab, checker grass tiles.
	_box(self, Vector3(0, -1.4, 0), Vector3(220, 1, 220), Color(0.1, 0.38, 0.66))
	_box(self, Vector3(0, -0.55, 0), Vector3(GRID * CELL + 3, 1.1, GRID * CELL + 3),
		Color(0.76, 0.66, 0.45))
	for x in GRID:
		for z in GRID:
			var color := Color(0.15, 0.43, 0.23) if (x + z) % 2 == 0 else Color(0.18, 0.49, 0.26)
			_box(self, _cell_to_world(Vector2i(x, z)) + Vector3(0, 0.02, 0),
				Vector3(CELL - 0.06, 0.05, CELL - 0.06), color)

	# Cone trees + rocks around the island edge.
	for i in 26:
		var angle := TAU * float(i) / 26.0 + randf_range(-0.06, 0.06)
		var radius := GRID * CELL / 2.0 + randf_range(2.2, 4.2)
		_make_tree(Vector3(cos(angle) * radius, 0, sin(angle) * radius), randf_range(0.6, 1.0))
	for i in 8:
		var angle := randf() * TAU
		var radius := GRID * CELL / 2.0 + randf_range(1.6, 3.4)
		var rock_mesh := SphereMesh.new()
		rock_mesh.radius = randf_range(0.4, 0.8)
		rock_mesh.height = rock_mesh.radius * 1.4
		rock_mesh.radial_segments = 10
		rock_mesh.rings = 5
		var rock := MeshInstance3D.new()
		rock.mesh = rock_mesh
		rock.material_override = _mat(Color(0.55, 0.58, 0.62))
		rock.position = Vector3(cos(angle) * radius, 0.1, sin(angle) * radius)
		add_child(rock)

	# Blocky clouds.
	for i in 7:
		var cloud := Node3D.new()
		cloud.position = Vector3(randf_range(-42, 42), randf_range(17, 23), randf_range(-46, -14))
		add_child(cloud)
		for j in 3:
			var puff := SphereMesh.new()
			puff.radius = randf_range(1.4, 2.2)
			puff.height = puff.radius * 2.0
			puff.radial_segments = 12
			puff.rings = 6
			var node := MeshInstance3D.new()
			node.mesh = puff
			node.material_override = _mat(Color.WHITE)
			node.position = Vector3(j * 2.1 - 2.1, randf_range(-0.3, 0.3), 0)
			cloud.add_child(node)


func _make_tree(pos: Vector3, scale_factor: float) -> void:
	var tree := Node3D.new()
	tree.position = pos
	tree.scale = Vector3.ONE * scale_factor
	add_child(tree)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.2
	trunk.bottom_radius = 0.28
	trunk.height = 1.5
	trunk.radial_segments = 8
	var trunk_node := MeshInstance3D.new()
	trunk_node.mesh = trunk
	trunk_node.material_override = _mat(Color(0.4, 0.27, 0.16))
	trunk_node.position.y = 0.75
	tree.add_child(trunk_node)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.45
	cone.height = 3.4
	cone.radial_segments = 10
	var cone_node := MeshInstance3D.new()
	cone_node.mesh = cone
	cone_node.material_override = _mat(Color(0.1, 0.38, 0.2))
	cone_node.position.y = 3.1
	tree.add_child(cone_node)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 50.0
	add_child(camera)
	_update_camera()


func _update_camera() -> void:
	var pitch := 0.85  # fixed tilt, classic city-builder angle
	var offset := Vector3(
		sin(cam_yaw) * cos(pitch),
		sin(pitch),
		cos(cam_yaw) * cos(pitch)) * cam_distance
	camera.position = cam_target + offset
	camera.look_at(cam_target, Vector3.UP)


# ------------------------------------------------------------------ HUD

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
	if type == "house":
		_spawn_villager()
		_spawn_villager()
	_recount()
	_update_hud()
	if not free:
		_play_tone(520.0, 0.1)
		_burst(node.position + Vector3(0, 0.6, 0), Color(0.85, 0.75, 0.5))
	return true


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
	var half := GRID * CELL / 2.0 - 1.5
	return Vector3(randf_range(-half, half), 0, randf_range(-half, half))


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
	if Input.is_key_pressed(KEY_Q):
		cam_yaw += 1.4 * delta
	if Input.is_key_pressed(KEY_E):
		cam_yaw -= 1.4 * delta
	if input_dir != Vector2.ZERO:
		var forward := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
		var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
		cam_target += (right * input_dir.x - forward * input_dir.y) * 18.0 * delta
		var limit := GRID * CELL / 2.0
		cam_target.x = clampf(cam_target.x, -limit, limit)
		cam_target.z = clampf(cam_target.z, -limit, limit)
	_update_camera()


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
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				cam_distance = clampf(cam_distance - 3.0, 15.0, 58.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				cam_distance = clampf(cam_distance + 3.0, 15.0, 58.0)
			MOUSE_BUTTON_RIGHT:
				_cancel_selection()
			MOUSE_BUTTON_LEFT:
				var cell := _mouse_cell()
				if demolish_mode:
					_demolish(cell)
				elif selected != "" and _in_grid(cell):
					_place(selected, cell)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: _select_building("house")
			KEY_2: _select_building("lumber")
			KEY_3: _select_building("quarry")
			KEY_4: _select_building("farm")
			KEY_5: _select_building("tower")
			KEY_B: _toggle_demolish()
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
	particles.draw_pass_1 = mesh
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
