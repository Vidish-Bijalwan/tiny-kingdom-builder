extends Node3D
## Bladebound: Floating Castle — Floor 1 prototype.
## Original floating-castle action RPG: clear the field, level up,
## defeat the Floor Boss to open the gate to Floor 2.
## Controls: WASD move · Shift sprint · Space jump · Left-click sword combo
##           Right-drag camera · wheel zoom · Q/E rotate · R restart

const WORLD_RADIUS := 85.0

var camera: Camera3D
var cam_yaw := 0.6
var cam_pitch := 0.32
var cam_distance := 9.5
var dragging := false

var player: Node3D
var sword_arm: Node3D
var left_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var body_root: Node3D
var move_velocity := Vector3.ZERO
var walk_phase := 0.0
var player_vel := Vector3.ZERO
var vertical_vel := 0.0
var grounded := true
var player_hp := 100.0
var player_max_hp := 100.0
var level := 1
var xp := 0
var xp_next := 30
var attack_timer := 0.0
var combo := 0
var hurt_cooldown := 0.0
var dead := false
var won := false

var enemies: Array = []  # {node, hp, max_hp, speed, damage, xp, boss, attack_cd, phase}
var gems: Array = []
var clouds: Array = []
var sun_light: DirectionalLight3D
var moon_light: DirectionalLight3D
var sky_material: ProceduralSkyMaterial
var environment_ref: Environment
var star_material: StandardMaterial3D
var time_of_day := 0.35  # 0=midnight 0.25=sunrise 0.5=noon 0.75=sunset
var colliders: Array = []  # {pos: Vector3, radius: float}
var cam_pos := Vector3.ZERO
var elapsed := 0.0

var game_state := "creator"  # creator -> dive -> playing
var appearance := {"hair": 0, "coat": 0, "skin": 0, "weapon": 0}
const HAIR_COLORS := [Color(0.08,0.08,0.1), Color(0.45,0.28,0.14), Color(0.85,0.7,0.4),
	Color(0.75,0.25,0.2), Color(0.35,0.55,0.9), Color(0.9,0.9,0.92)]
const COAT_COLORS := [Color(0.13,0.14,0.2), Color(0.45,0.16,0.16), Color(0.16,0.32,0.2),
	Color(0.2,0.3,0.55), Color(0.55,0.45,0.3), Color(0.35,0.2,0.45)]
const SKIN_COLORS := [Color(0.96,0.8,0.66), Color(0.92,0.72,0.56), Color(0.78,0.55,0.4),
	Color(0.58,0.4,0.28)]
const WEAPON_NAMES := ["Longsword", "Katana", "Battle Axe"]
var creator_layer: CanvasLayer
var creator_info: Label
var dive_label: Label
var respawn_button: Button
var dive_overlay: ColorRect
var dive_timer := 0.0

var hud_label: Label
var message_label: Label
var boss_label: Label


func _ready() -> void:
	randomize()
	_build_world()
	_build_player()
	_build_hud()
	for i in 13:
		_spawn_enemy(false)
	_spawn_enemy(true)  # Floor Boss near the gate
	_build_creator()
	_show_message("Create your swordsman, then dive in.")


func _grass_ramp() -> Gradient:
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.16, 0.38, 0.14))
	ramp.set_color(1, Color(0.42, 0.66, 0.3))
	return ramp


func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	return m


func _box(parent: Node, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


func _sphere(parent: Node, pos: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


func _model(path: String, pos: Vector3, rot_y: float, scale_factor: float) -> Node3D:
	var scene: PackedScene = load(path)
	if not scene:
		return null
	var node := scene.instantiate()
	node.position = pos
	node.rotation.y = rot_y
	node.scale = Vector3.ONE * scale_factor
	add_child(node)
	return node


func _build_world() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	sky_material = ProceduralSkyMaterial.new()
	sky_material.sun_angle_max = 12.0
	sky_material.sun_curve = 0.08
	var sky := Sky.new()
	sky.sky_material = sky_material
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.93, 0.97)
	env.ambient_light_energy = 0.5
	env.fog_enabled = true
	env.fog_light_color = Color(0.55, 0.74, 0.92)
	env.fog_density = 0.0028
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.82
	env_node.environment = env
	environment_ref = env
	add_child(env_node)

	sun_light = DirectionalLight3D.new()
	sun_light.light_energy = 1.2
	sun_light.shadow_enabled = true
	add_child(sun_light)
	moon_light = DirectionalLight3D.new()
	moon_light.light_color = Color(0.55, 0.65, 0.9)
	moon_light.light_energy = 0.0
	add_child(moon_light)
	_build_stars()
	_update_day_night(0.0)

	camera = Camera3D.new()
	camera.fov = 55.0
	add_child(camera)

	# Floating island: grass disc, rock underside tapering into the sky.
	var ground := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = WORLD_RADIUS
	disc.bottom_radius = WORLD_RADIUS * 0.96
	disc.height = 2.0
	disc.radial_segments = 48
	disc.material = _mat(Color(0.16, 0.38, 0.19))
	ground.mesh = disc
	ground.position.y = -1.0
	add_child(ground)
	var underside := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = WORLD_RADIUS * 0.96
	cone.bottom_radius = 3.0
	cone.height = 26.0
	cone.radial_segments = 32
	cone.material = _mat(Color(0.42, 0.36, 0.32))
	underside.mesh = cone
	underside.position.y = -15.0
	add_child(underside)

	# Visible island boundary: pale stone rim ring at the edge.
	var rim := MeshInstance3D.new()
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = WORLD_RADIUS - 1.6
	rim_mesh.outer_radius = WORLD_RADIUS - 0.2
	rim_mesh.rings = 64
	rim_mesh.ring_segments = 6
	rim_mesh.material = _mat(Color(0.72, 0.68, 0.6))
	rim.mesh = rim_mesh
	rim.position.y = 0.12
	add_child(rim)

	# Grass texture on the ground disc (procedural noise, tiled).
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.08
	var noise_tex := NoiseTexture2D.new()
	noise_tex.width = 256
	noise_tex.height = 256
	noise_tex.noise = noise
	noise_tex.color_ramp = _grass_ramp()
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_texture = noise_tex
	ground_mat.uv1_scale = Vector3(40, 40, 40)
	ground_mat.set("texture_repeat", 1)
	ground.mesh.material = ground_mat

	# Grass tufts everywhere (one MultiMesh draw call).
	var tuft_mesh := CylinderMesh.new()
	tuft_mesh.top_radius = 0.02
	tuft_mesh.bottom_radius = 0.32
	tuft_mesh.height = 0.85
	tuft_mesh.radial_segments = 5
	tuft_mesh.material = _mat(Color(0.18, 0.42, 0.16))
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = tuft_mesh
	multimesh.instance_count = 1400
	for i in 1400:
		var a := randf() * TAU
		var r := sqrt(randf()) * (WORLD_RADIUS - 3.0)
		var tuft_pos := Vector3(cos(a) * r, 0.4, sin(a) * r)
		if absf(tuft_pos.x) < 3.2 and tuft_pos.z < 24.0:
			tuft_pos.x += 6.0
		var tuft_basis := Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * randf_range(0.7, 1.6))
		multimesh.set_instance_transform(i, Transform3D(tuft_basis, tuft_pos))
	var tufts := MultiMeshInstance3D.new()
	tufts.multimesh = multimesh
	add_child(tufts)

	# Dirt path from spawn plaza to the boss gate.
	_box(self, Vector3(0, 0.03, -24), Vector3(5, 0.06, 104), Color(0.45, 0.36, 0.24))
	var plaza := MeshInstance3D.new()
	var plaza_mesh := CylinderMesh.new()
	plaza_mesh.top_radius = 8.0
	plaza_mesh.bottom_radius = 8.0
	plaza_mesh.height = 0.08
	plaza_mesh.radial_segments = 32
	plaza_mesh.material = _mat(Color(0.42, 0.39, 0.34))
	plaza.mesh = plaza_mesh
	plaza.position = Vector3(0, 0.04, 16)
	add_child(plaza)

	# Starter town around the plaza (KayKit CC0 models, natural palette).
	var town := [
		["building_tavern_blue", Vector3(-17, 0, 22), 0.7],
		["building_blacksmith_blue", Vector3(17, 0, 22), -0.7],
		["building_market_blue", Vector3(-19, 0, 6), 1.2],
		["building_home_A_blue", Vector3(19, 0, 5), -1.2],
		["building_home_B_blue", Vector3(-15, 0, 36), 0.3],
		["building_home_A_blue", Vector3(15, 0, 36), -0.3],
		["building_home_B_blue", Vector3(-26, 0, -8), 0.9],
		["building_home_A_blue", Vector3(26, 0, -10), -0.9],
	]
	for entry in town:
		_model("res://assets/kaykit/buildings/%s.gltf" % entry[0], entry[1], entry[2], 6.5)
		colliders.append({"pos": entry[1], "radius": 4.2})

	# The gate to Floor 2, guarded by the boss.
	_model("res://assets/kaykit/buildings/building_castle_blue.gltf",
		Vector3(0, 0, -74), 0.0, 7.0)
	colliders.append({"pos": Vector3(0, 0, -74), "radius": 9.0})
	colliders.append({"pos": Vector3(-3.4, 0, -66), "radius": 0.8})
	colliders.append({"pos": Vector3(3.4, 0, -66), "radius": 0.8})
	_box(self, Vector3(-3.4, 3.2, -66), Vector3(1.2, 6.4, 1.2), Color(0.45, 0.45, 0.5))
	_box(self, Vector3(3.4, 3.2, -66), Vector3(1.2, 6.4, 1.2), Color(0.45, 0.45, 0.5))
	_box(self, Vector3(0, 6.8, -66), Vector3(8.0, 1.0, 1.2), Color(0.4, 0.4, 0.46))
	var portal := _box(self, Vector3(0, 3.0, -66), Vector3(5.6, 6.0, 0.25),
		Color(0.35, 0.65, 0.95, 0.45))
	(portal.mesh.material as StandardMaterial3D).transparency = \
		BaseMaterial3D.TRANSPARENCY_ALPHA
	(portal.mesh.material as StandardMaterial3D).shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED

	# Trees, rocks, clouds below and around the island.
	for i in 110:
		var angle := randf() * TAU
		var radius := randf_range(16.0, WORLD_RADIUS - 4.0)
		var pos := Vector3(cos(angle) * radius, 0, sin(angle) * radius)
		if absf(pos.x) < 7.0:
			continue
		_model("res://assets/kaykit/nature/tree_single_%s.gltf" % ("A" if i % 2 == 0 else "B"),
			pos, randf() * TAU, randf_range(5.0, 7.5))
		colliders.append({"pos": pos, "radius": 0.6})
	for i in 26:
		var angle := randf() * TAU
		var radius := randf_range(14.0, WORLD_RADIUS - 6.0)
		var rock_pos := Vector3(cos(angle) * radius, 0, sin(angle) * radius)
		_model("res://assets/kaykit/nature/rock_single_A.gltf",
			rock_pos, randf() * TAU, randf_range(2.5, 4.0))
		colliders.append({"pos": rock_pos, "radius": 0.8})
	for i in 14:
		var cloud_y := randf_range(38.0, 55.0) if i % 3 != 0 else randf_range(-34.0, -24.0)
		var cloud := _model("res://assets/kaykit/nature/cloud_%s.gltf" % ("big" if i % 2 == 0 else "small"),
			Vector3(randf_range(-130, 130), cloud_y, randf_range(-130, 130)),
			0.0, randf_range(2.5, 4.5))
		if cloud:
			clouds.append(cloud)


func _build_player() -> void:
	if player:
		player.queue_free()
	player = Node3D.new()
	player.position = Vector3(0, 0, 16)
	add_child(player)
	var coat: Color = COAT_COLORS[appearance.coat]
	var skin: Color = SKIN_COLORS[appearance.skin]
	var hair: Color = HAIR_COLORS[appearance.hair]
	_box(player, Vector3(0, 0.95, 0), Vector3(0.62, 1.05, 0.4), coat)
	_box(player, Vector3(0, 1.52, 0), Vector3(0.66, 0.18, 0.44), coat.lightened(0.18))
	_box(player, Vector3(0, 0.62, 0.21), Vector3(0.5, 0.12, 0.03), Color(0.55, 0.42, 0.2))
	_sphere(player, Vector3(0, 1.85, 0), 0.27, skin)
	_box(player, Vector3(0, 2.06, -0.06), Vector3(0.56, 0.2, 0.54), hair)
	_box(player, Vector3(0, 1.88, -0.25), Vector3(0.54, 0.44, 0.1), hair)
	_sphere(player, Vector3(-0.1, 1.87, 0.24), 0.035, Color(0.05, 0.05, 0.05))
	_sphere(player, Vector3(0.1, 1.87, 0.24), 0.035, Color(0.05, 0.05, 0.05))
	left_leg = Node3D.new()
	left_leg.position = Vector3(-0.18, 0.56, 0)
	player.add_child(left_leg)
	_box(left_leg, Vector3(0, -0.28, 0), Vector3(0.24, 0.56, 0.3), Color(0.16, 0.16, 0.22))
	right_leg = Node3D.new()
	right_leg.position = Vector3(0.18, 0.56, 0)
	player.add_child(right_leg)
	_box(right_leg, Vector3(0, -0.28, 0), Vector3(0.24, 0.56, 0.3), Color(0.16, 0.16, 0.22))
	left_arm = Node3D.new()
	left_arm.position = Vector3(-0.44, 1.38, 0)
	player.add_child(left_arm)
	_box(left_arm, Vector3(0, -0.34, 0), Vector3(0.2, 0.75, 0.24), coat)
	sword_arm = Node3D.new()
	sword_arm.position = Vector3(0.44, 1.38, 0)
	player.add_child(sword_arm)
	_box(sword_arm, Vector3(0, -0.32, 0), Vector3(0.2, 0.7, 0.24), coat)
	match appearance.weapon:
		0:  # Longsword
			_box(sword_arm, Vector3(0, -0.68, 0.58), Vector3(0.07, 0.07, 1.2), Color(0.82, 0.86, 0.92))
			_box(sword_arm, Vector3(0, -0.68, 0.02), Vector3(0.3, 0.06, 0.08), Color(0.55, 0.42, 0.2))
		1:  # Katana
			_box(sword_arm, Vector3(0, -0.68, 0.62), Vector3(0.045, 0.045, 1.3), Color(0.9, 0.92, 0.96))
			_box(sword_arm, Vector3(0, -0.68, 0.0), Vector3(0.16, 0.16, 0.05), Color(0.2, 0.2, 0.24))
		2:  # Battle axe
			_box(sword_arm, Vector3(0, -0.68, 0.4), Vector3(0.07, 0.07, 0.95), Color(0.45, 0.32, 0.18))
			_box(sword_arm, Vector3(0.16, -0.68, 0.82), Vector3(0.34, 0.42, 0.06), Color(0.75, 0.78, 0.84))


func _spawn_enemy(boss: bool) -> void:
	var node := Node3D.new()
	if boss:
		node.position = Vector3(0, 0, -60)
		_box(node, Vector3(0, 1.9, 0), Vector3(2.4, 3.4, 1.6), Color(0.36, 0.34, 0.4))
		_sphere(node, Vector3(0, 4.1, 0), 0.75, Color(0.44, 0.42, 0.48))
		_sphere(node, Vector3(-0.28, 4.25, 0.62), 0.13, Color(0.95, 0.25, 0.2))
		_sphere(node, Vector3(0.28, 4.25, 0.62), 0.13, Color(0.95, 0.25, 0.2))
		_box(node, Vector3(-1.7, 2.2, 0), Vector3(0.8, 2.8, 0.9), Color(0.32, 0.3, 0.36))
		_box(node, Vector3(1.7, 2.2, 0), Vector3(0.8, 2.8, 0.9), Color(0.32, 0.3, 0.36))
		_box(node, Vector3(-0.65, 0.5, 0), Vector3(0.85, 1.0, 1.0), Color(0.3, 0.28, 0.34))
		_box(node, Vector3(0.65, 0.5, 0), Vector3(0.85, 1.0, 1.0), Color(0.3, 0.28, 0.34))
	else:
		var angle := randf() * TAU
		var radius := randf_range(20.0, 62.0)
		node.position = Vector3(cos(angle) * radius, 0, sin(angle) * radius - 6.0)
		var slime := randf() < 0.55
		if slime:
			var body := _sphere(node, Vector3(0, 0.5, 0), 0.62, Color(0.3, 0.72, 0.42))
			body.scale.y = 0.75
			_sphere(node, Vector3(-0.2, 0.68, 0.52), 0.09, Color(0.05, 0.05, 0.05))
			_sphere(node, Vector3(0.2, 0.68, 0.52), 0.09, Color(0.05, 0.05, 0.05))
		else:  # wolf
			_box(node, Vector3(0, 0.62, 0), Vector3(0.55, 0.55, 1.15), Color(0.42, 0.4, 0.44))
			_box(node, Vector3(0, 0.85, 0.78), Vector3(0.45, 0.45, 0.55), Color(0.48, 0.46, 0.5))
			_sphere(node, Vector3(-0.14, 0.95, 1.02), 0.07, Color(0.95, 0.3, 0.2))
			_sphere(node, Vector3(0.14, 0.95, 1.02), 0.07, Color(0.95, 0.3, 0.2))
			for leg in [Vector3(-0.18, 0.2, 0.4), Vector3(0.18, 0.2, 0.4),
					Vector3(-0.18, 0.2, -0.4), Vector3(0.18, 0.2, -0.4)]:
				_box(node, leg, Vector3(0.16, 0.42, 0.16), Color(0.36, 0.34, 0.38))
	add_child(node)
	enemies.append({
		"node": node, "boss": boss,
		"hp": 320.0 if boss else 42.0, "max_hp": 320.0 if boss else 42.0,
		"speed": 2.1 if boss else randf_range(2.6, 3.6),
		"damage": 22.0 if boss else 8.0,
		"xp": 120 if boss else 12,
		"attack_cd": 0.0, "phase": randf() * TAU,
	})


func _build_creator() -> void:
	creator_layer = CanvasLayer.new()
	add_child(creator_layer)
	var title := _label(creator_layer, Vector2(390, 40), 40)
	title.text = "BLADEBOUND"
	var sub := _label(creator_layer, Vector2(340, 92), 21)
	sub.text = "Floating Castle — Character Creation"
	creator_info = _label(creator_layer, Vector2(440, 500), 20)
	creator_info.size = Vector2(400, 110)
	creator_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rows := [["Hair", "hair"], ["Coat", "coat"], ["Skin", "skin"], ["Weapon", "weapon"]]
	for i in rows.size():
		var button := Button.new()
		button.position = Vector2(520, 560 + i * 0)  # replaced below
		button.custom_minimum_size = Vector2(240, 44)
		button.add_theme_font_size_override("font_size", 19)
		button.text = "Change %s" % rows[i][0]
		button.position = Vector2(90 + i * 260, 600)
		var key: String = rows[i][1]
		button.pressed.connect(func() -> void: _cycle_appearance(key))
		creator_layer.add_child(button)
	var start := Button.new()
	start.position = Vector2(490, 656)
	start.custom_minimum_size = Vector2(300, 54)
	start.add_theme_font_size_override("font_size", 24)
	start.text = "PUT ON HEADSET — DIVE IN"
	start.pressed.connect(_start_dive)
	creator_layer.add_child(start)
	dive_overlay = ColorRect.new()
	dive_overlay.color = Color(0.02, 0.05, 0.12, 0.0)
	dive_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	dive_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	creator_layer.add_child(dive_overlay)
	respawn_button = Button.new()
	respawn_button.position = Vector2(490, 560)
	respawn_button.custom_minimum_size = Vector2(300, 56)
	respawn_button.add_theme_font_size_override("font_size", 24)
	respawn_button.text = "RESPAWN"
	respawn_button.visible = false
	respawn_button.pressed.connect(func() -> void: get_tree().reload_current_scene())
	creator_layer.add_child(respawn_button)
	dive_label = _label(creator_layer, Vector2(240, 300), 54)
	dive_label.size = Vector2(800, 80)
	dive_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_refresh_creator_info()
	hud_label.visible = false
	boss_label.visible = false


func _cycle_appearance(key: String) -> void:
	var count := 6
	match key:
		"skin": count = SKIN_COLORS.size()
		"weapon": count = WEAPON_NAMES.size()
	appearance[key] = (appearance[key] + 1) % count
	_build_player()
	_refresh_creator_info()
	hud_label.visible = false
	boss_label.visible = false
	_play_sfx("metal_click")


func _refresh_creator_info() -> void:
	creator_info.text = "Weapon: %s\nHair %d · Coat %d · Skin %d" % [
		WEAPON_NAMES[appearance.weapon], appearance.hair + 1,
		appearance.coat + 1, appearance.skin + 1]


func _start_dive() -> void:
	game_state = "dive"
	dive_timer = 0.0
	for child in creator_layer.get_children():
		if child != dive_label:
			child.visible = false
	_play_sfx("door_open_1")


func _update_dive(delta: float) -> void:
	dive_timer += delta
	# Fade to deep blue, hold, then fade back in as you arrive.
	var fade := sin(clampf(dive_timer / 3.4, 0.0, 1.0) * PI)
	dive_overlay.color.a = fade * 0.92
	dive_label.modulate.a = clampf(dive_timer * 2.0, 0.0, 1.0)
	var lines := ["HEADSET CONNECTED", "CALIBRATING SENSES...",
		"LOADING FLOOR 1 — STARTER TOWN", "WELCOME TO BLADEBOUND"]
	var idx := mini(int(dive_timer / 0.85), lines.size() - 1)
	dive_label.text = lines[idx]
	cam_distance = lerpf(26.0, 9.5, clampf(dive_timer / 3.4, 0.0, 1.0))
	cam_pitch = lerpf(0.85, 0.32, clampf(dive_timer / 3.4, 0.0, 1.0))
	cam_yaw += delta * 0.7
	if dive_timer > 3.4:
		game_state = "playing"
		dive_overlay.color.a = 0.0
		dive_label.visible = false
		creator_layer.visible = false
		hud_label.visible = true
		boss_label.visible = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		cam_yaw = 0.0
		cam_pitch = 0.32
		player.rotation.y = PI
		_show_message("Floor 1 — defeat monsters to gain XP, level up, then face the Floor Boss at the gate!")
		_burst(player.position + Vector3(0, 1.6, 0), Color(0.5, 0.85, 1.0))


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud_label = _label(layer, Vector2(24, 16), 26)
	boss_label = _label(layer, Vector2(340, 16), 24)
	boss_label.size = Vector2(600, 36)
	boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label = _label(layer, Vector2(140, 640), 23)
	message_label.size = Vector2(1000, 40)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_update_hud()


func _label(parent: Node, pos: Vector2, size: int) -> Label:
	var label := Label.new()
	label.position = pos
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label


func _update_hud() -> void:
	hud_label.text = "Lv %d    HP %d/%d    XP %d/%d" % [
		level, int(player_hp), int(player_max_hp), xp, xp_next]
	var boss_text := ""
	for enemy in enemies:
		if enemy.boss:
			boss_text = "FLOOR BOSS  HP %d/%d" % [maxi(0, int(enemy.hp)), int(enemy.max_hp)]
	boss_label.text = boss_text


func _show_message(text: String) -> void:
	message_label.text = text
	message_label.visible = game_state == "playing"


func _process(delta: float) -> void:
	elapsed += delta
	_update_day_night(delta)
	if Input.is_key_pressed(KEY_R) and (dead or won):
		get_tree().reload_current_scene()
		return
	if game_state == "creator":
		cam_yaw += delta * 0.35
		cam_distance = 6.5
		cam_pitch = 0.18
	elif game_state == "dive":
		_update_dive(delta)
	elif not dead and not won:
		_update_player(delta)
		_update_enemies(delta)
	_update_gems(delta)
	for cloud in clouds:
		cloud.position.x += delta * 0.7
		if cloud.position.x > 140.0:
			cloud.position.x = -140.0
	_update_camera(delta)


func _resolve_collisions(node: Node3D, body_radius: float) -> void:
	for pass_index in 3:
		_resolve_collisions_once(node, body_radius)


func _resolve_collisions_once(node: Node3D, body_radius: float) -> void:
	for collider in colliders:
		var offset: Vector3 = node.position - collider.pos
		offset.y = 0
		var min_dist: float = collider.radius + body_radius
		if offset.length() < min_dist:
			var dir := offset.normalized() if offset.length() > 0.001 else Vector3.RIGHT
			var pushed: Vector3 = collider.pos + dir * min_dist
			node.position.x = pushed.x
			node.position.z = pushed.z


func _update_player(delta: float) -> void:
	var input_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): input_dir.y -= 1
	if Input.is_key_pressed(KEY_S): input_dir.y += 1
	if Input.is_key_pressed(KEY_A): input_dir.x -= 1
	if Input.is_key_pressed(KEY_D): input_dir.x += 1
	if Input.is_key_pressed(KEY_Q): cam_yaw += 1.6 * delta
	if Input.is_key_pressed(KEY_E): cam_yaw -= 1.6 * delta
	var forward := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var move := (right * input_dir.x - forward * input_dir.y)
	var target_velocity := Vector3.ZERO
	if move.length() > 0.01:
		move = move.normalized()
		var speed := 10.5 if Input.is_key_pressed(KEY_SHIFT) else 6.8
		target_velocity = move * speed
		player.rotation.y = lerp_angle(player.rotation.y, atan2(move.x, move.z), 1.0 - exp(-9.0 * delta))
	# Acceleration / deceleration instead of instant start-stop.
	var accel := 7.0 if target_velocity.length() > 0.01 else 9.0
	move_velocity = move_velocity.lerp(target_velocity, 1.0 - exp(-accel * delta))
	player.position += move_velocity * delta
	var speed_now := move_velocity.length()
	if speed_now > 0.4 and grounded:
		walk_phase += delta * speed_now * 1.55
		var swing := sin(walk_phase) * clampf(speed_now / 7.0, 0.3, 1.0) * 0.75
		left_leg.rotation.x = swing
		right_leg.rotation.x = -swing
		left_arm.rotation.x = -swing * 0.8
		if attack_timer <= 0.08:
			sword_arm.rotation.x = swing * 0.45
		player.position.y = absf(cos(walk_phase)) * 0.06
		player.rotation.z = sin(walk_phase) * 0.03
	else:
		left_leg.rotation.x = lerpf(left_leg.rotation.x, 0.0, 1.0 - exp(-10.0 * delta))
		right_leg.rotation.x = lerpf(right_leg.rotation.x, 0.0, 1.0 - exp(-10.0 * delta))
		left_arm.rotation.x = lerpf(left_arm.rotation.x, sin(elapsed * 1.6) * 0.05, 1.0 - exp(-6.0 * delta))
		player.rotation.z = lerpf(player.rotation.z, 0.0, 1.0 - exp(-8.0 * delta))
		if grounded:
			player.position.y = sin(elapsed * 1.6) * 0.015
	# Jump (Space) with gravity.
	if grounded and Input.is_key_pressed(KEY_SPACE):
		grounded = false
		vertical_vel = 8.5
		_play_sfx("footstep_1")
	if not grounded:
		vertical_vel -= 22.0 * delta
		player.position.y += vertical_vel * delta
		left_leg.rotation.x = -0.45
		right_leg.rotation.x = 0.3
		left_arm.rotation.x = -0.7
		if player.position.y <= 0.0:
			player.position.y = 0.0
			vertical_vel = 0.0
			grounded = true
			_play_sfx("footstep_0")
	var flat := Vector2(player.position.x, player.position.z)
	if flat.length() > WORLD_RADIUS - 2.0:
		flat = flat.normalized() * (WORLD_RADIUS - 2.0)
		player.position.x = flat.x
		player.position.z = flat.y
	_resolve_collisions(player, 0.55)
	attack_timer = maxf(0.0, attack_timer - delta)
	hurt_cooldown = maxf(0.0, hurt_cooldown - delta)
	# Sword swing animation: fast arc, then recover.
	if attack_timer > 0.22:
		var t := (0.38 - attack_timer) / 0.16
		sword_arm.rotation.x = lerpf(-2.2, 0.9, clampf(t, 0.0, 1.0))
	else:
		sword_arm.rotation.x = lerpf(sword_arm.rotation.x, 0.0, 1.0 - exp(-10.0 * delta))
	if player_hp < player_max_hp:
		player_hp = minf(player_max_hp, player_hp + delta * 1.2)
		_update_hud()


func _attack() -> void:
	if game_state != "playing" or attack_timer > 0.08 or dead or won:
		return
	attack_timer = 0.38
	var swing := combo
	combo = (combo + 1) % 3
	_play_sfx("draw_knife_%d" % (1 + swing % 2))
	var facing := Vector3(sin(player.rotation.y), 0, cos(player.rotation.y))
	var hit_any := false
	for enemy in enemies.duplicate():
		var to_enemy: Vector3 = enemy.node.position - player.position
		to_enemy.y = 0
		var reach := 3.4 if enemy.boss else 2.7
		if to_enemy.length() < reach and facing.dot(to_enemy.normalized()) > 0.25:
			hit_any = true
			var damage := 16.0 + level * 4.0 + (10.0 if swing == 2 else 0.0)
			enemy.hp -= damage
			enemy.node.position += to_enemy.normalized() * (0.25 if enemy.boss else 0.8)
			_burst(enemy.node.position + Vector3(0, 1.0, 0), Color(0.95, 0.8, 0.35))
			if enemy.hp <= 0.0:
				_kill_enemy(enemy)
	if hit_any:
		_play_sfx("knife_slice" if swing < 2 else "chop")
	_update_hud()


func _kill_enemy(enemy: Dictionary) -> void:
	_burst(enemy.node.position + Vector3(0, 1.2, 0), Color(0.6, 0.9, 1.0))
	_gain_xp(enemy.xp)
	if enemy.boss:
		won = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		creator_layer.visible = true
		dive_label.visible = false
		respawn_button.text = "PLAY AGAIN"
		respawn_button.visible = true
		enemies.erase(enemy)
		enemy.node.queue_free()
		_show_message("FLOOR 1 CLEARED! The gate to Floor 2 is open. Press R to play again.")
		_play_sfx("handle_coins")
	else:
		_drop_gem(enemy.node.position)
		enemies.erase(enemy)
		enemy.node.queue_free()
		get_tree().create_timer(4.0).timeout.connect(
			func() -> void: if not won: _spawn_enemy(false))


func _gain_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_next:
		xp -= xp_next
		level += 1
		xp_next = int(xp_next * 1.45)
		player_max_hp += 18.0
		player_hp = player_max_hp
		_show_message("LEVEL UP! You are now level %d. Sword damage increased." % level)
		_burst(player.position + Vector3(0, 1.6, 0), Color(1.0, 0.9, 0.4))
		_play_sfx("handle_coins")
	_update_hud()


func _drop_gem(pos: Vector3) -> void:
	var gem := _sphere(self, pos + Vector3(0, 0.55, 0), 0.24, Color(0.35, 0.9, 0.55))
	gems.append(gem)


func _update_gems(delta: float) -> void:
	for gem in gems.duplicate():
		gem.rotation.y += delta * 3.0
		gem.position.y = 0.55 + sin(elapsed * 3.0) * 0.12
		if gem.position.distance_to(player.position + Vector3(0, 0.8, 0)) < 1.7:
			player_hp = minf(player_max_hp, player_hp + 14.0)
			_show_message("+14 HP")
			gems.erase(gem)
			gem.queue_free()
			_update_hud()


func _update_enemies(delta: float) -> void:
	for enemy in enemies:
		var node: Node3D = enemy.node
		var to_player: Vector3 = player.position - node.position
		to_player.y = 0
		var dist := to_player.length()
		var aggro := 26.0 if enemy.boss else 17.0
		enemy.attack_cd = maxf(0.0, enemy.attack_cd - delta)
		if dist < aggro and dist > (2.6 if enemy.boss else 1.45):
			node.position += to_player.normalized() * enemy.speed * delta
			node.rotation.y = lerp_angle(node.rotation.y,
				atan2(to_player.x, to_player.z), 1.0 - exp(-6.0 * delta))
			node.position.y = absf(sin(elapsed * 7.0 + enemy.phase)) * (0.1 if enemy.boss else 0.16)
		_resolve_collisions(node, 1.6 if enemy.boss else 0.6)
		if dist <= (2.9 if enemy.boss else 1.7) and enemy.attack_cd <= 0.0 \
				and hurt_cooldown <= 0.0:
			enemy.attack_cd = 1.15
			hurt_cooldown = 0.45
			player_hp -= enemy.damage
			_burst(player.position + Vector3(0, 1.3, 0), Color(0.95, 0.3, 0.25))
			_play_sfx("metal_pot_1")
			if player_hp <= 0.0:
				player_hp = 0.0
				dead = true
				player.rotation.z = PI / 2.0
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				creator_layer.visible = true
				dive_label.visible = false
				respawn_button.visible = true
				_show_message("YOU DIED on Floor 1. Press R to respawn.")
			_update_hud()


func _update_camera(delta: float = 0.016) -> void:
	var target := player.position + Vector3(0, 1.8, 0)
	var offset := Vector3(
		sin(cam_yaw) * cos(cam_pitch),
		sin(cam_pitch),
		cos(cam_yaw) * cos(cam_pitch)) * cam_distance
	var desired := target + offset
	if cam_pos == Vector3.ZERO or game_state != "playing":
		cam_pos = desired
	else:
		cam_pos = cam_pos.lerp(desired, 1.0 - exp(-14.0 * delta))
	camera.position = cam_pos
	camera.look_at(target, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					_attack()
			MOUSE_BUTTON_RIGHT:
				dragging = event.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed:
					cam_distance = clampf(cam_distance * 0.9, 7.0, 24.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					cam_distance = clampf(cam_distance * 1.11, 7.0, 24.0)
	if event is InputEventMouseMotion and (dragging or
			(game_state == "playing" and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)):
		cam_yaw -= event.relative.x * 0.0042
		cam_pitch = clampf(cam_pitch + event.relative.y * 0.0032, 0.05, 1.1)
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE \
			and game_state == "playing":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE \
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			else Input.MOUSE_MODE_CAPTURED


func _burst(pos: Vector3, color: Color) -> void:
	var particles := CPUParticles3D.new()
	particles.position = pos
	particles.amount = 22
	particles.lifetime = 0.55
	particles.one_shot = true
	particles.explosiveness = 0.9
	particles.direction = Vector3.UP
	particles.spread = 180.0
	particles.initial_velocity_min = 2.0
	particles.initial_velocity_max = 4.5
	particles.gravity = Vector3(0, -7, 0)
	particles.color = color
	var mesh := SphereMesh.new()
	mesh.radius = 0.08
	mesh.height = 0.16
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material = mat
	particles.mesh = mesh
	add_child(particles)
	particles.emitting = true
	get_tree().create_timer(0.9).timeout.connect(particles.queue_free)


var _sfx_cache := {}
var _step_timer := 0.0
var _step_flip := false


func _play_sfx(sfx_name: String) -> void:
	if not _sfx_cache.has(sfx_name):
		_sfx_cache[sfx_name] = load("res://assets/audio/%s.ogg" % sfx_name)
	var stream: AudioStream = _sfx_cache[sfx_name]
	if not stream:
		return
	var player_node := AudioStreamPlayer.new()
	player_node.stream = stream
	player_node.volume_db = -4.0
	add_child(player_node)
	player_node.play()
	player_node.finished.connect(player_node.queue_free)


func _build_stars() -> void:
	var star_mesh := SphereMesh.new()
	star_mesh.radius = 0.9
	star_mesh.height = 1.8
	star_mesh.radial_segments = 6
	star_mesh.rings = 4
	star_material = StandardMaterial3D.new()
	star_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_material.albedo_color = Color(1, 1, 1, 0)
	star_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	star_mesh.material = star_material
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = star_mesh
	multimesh.instance_count = 700
	for i in 700:
		var dir := Vector3(randf_range(-1, 1), randf_range(0.08, 1), randf_range(-1, 1)).normalized()
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * randf_range(0.5, 1.6)), dir * 420.0))
	var stars := MultiMeshInstance3D.new()
	stars.multimesh = multimesh
	add_child(stars)


func _update_day_night(delta: float) -> void:
	# Full 24h cycle in 10 minutes.
	time_of_day = fmod(time_of_day + delta / 600.0, 1.0)
	var sun_angle := (time_of_day - 0.25) * TAU  # sunrise at 0.25
	var elevation := sin(sun_angle)
	if sun_light:
		sun_light.rotation_degrees = Vector3(-rad_to_deg(sun_angle), -35.0, 0)
		sun_light.light_energy = clampf(elevation, 0.0, 1.0) * 0.82
		sun_light.light_color = Color(1.0, 0.55 + clampf(elevation, 0.0, 1.0) * 0.42, 0.35 + clampf(elevation, 0.0, 1.0) * 0.6)
		sun_light.shadow_enabled = elevation > 0.02
	if moon_light:
		moon_light.rotation_degrees = Vector3(-rad_to_deg(sun_angle) + 180.0, 145.0, 0)
		moon_light.light_energy = clampf(-elevation, 0.0, 1.0) * 0.28
	var day := clampf(elevation * 2.2 + 0.25, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(elevation) * 3.5, 0.0, 1.0)
	if sky_material:
		sky_material.sky_top_color = Color(0.02, 0.04, 0.12).lerp(Color(0.25, 0.5, 0.85), day)
		sky_material.sky_horizon_color = Color(0.05, 0.07, 0.16).lerp(Color(0.75, 0.85, 0.95), day).lerp(Color(0.98, 0.55, 0.3), dusk * 0.75)
		sky_material.ground_bottom_color = Color(0.02, 0.03, 0.06).lerp(Color(0.3, 0.38, 0.45), day)
		sky_material.ground_horizon_color = sky_material.sky_horizon_color
	if environment_ref:
		environment_ref.ambient_light_energy = lerpf(0.12, 0.36, day)
		environment_ref.ambient_light_color = Color(0.35, 0.42, 0.65).lerp(Color(0.9, 0.93, 0.97), day).lerp(Color(1.0, 0.7, 0.5), dusk * 0.4)
		environment_ref.fog_light_color = sky_material.sky_horizon_color if sky_material else Color(0.5, 0.6, 0.8)
	if star_material:
		star_material.albedo_color.a = clampf(-elevation * 2.5, 0.0, 0.95)
