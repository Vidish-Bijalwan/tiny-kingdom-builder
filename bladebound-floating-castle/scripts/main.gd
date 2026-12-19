extends Node3D
## Bladebound: Floating Castle — Floor 1 prototype.
## Original floating-castle action RPG: clear the field, level up,
## defeat the Floor Boss to open the gate to Floor 2.
## Controls: WASD move · Shift sprint (stamina) · Space jump · Left-click sword combo
##           1 Fireball · 2 Frost Nova · 3 Lightning · F Dash Slash (mana)
##           Mouse look (can look up at sky) · wheel zoom · Q/E rotate · R restart

const WORLD_RADIUS := 85.0

var camera: Camera3D
var cam_yaw := 0.6
var cam_pitch := 0.32
var cam_distance := 9.5
var dragging := false

var player: Node3D
var player_model: Node3D
var player_anim: AnimationPlayer
var player_anim_name := ""
var music_day: AudioStreamPlayer
var music_night: AudioStreamPlayer
var move_velocity := Vector3.ZERO
var walk_phase := 0.0
var player_vel := Vector3.ZERO
var vertical_vel := 0.0
var grounded := true
var sprint_toggled := false
var _shift_was_down := false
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
var stamina := 100.0
var stamina_max := 100.0
var stamina_regen_delay := 0.0
var exhausted := false
var mana := 100.0
var mana_max := 100.0
var cooldowns := {"fire": 0.0, "frost": 0.0, "lightning": 0.0, "dash": 0.0}
var projectiles: Array = []
var effects: Array = []  # {node, ttl, max_ttl, grow}
var dash_timer := 0.0
var dash_dir := Vector3.ZERO
var dash_hit: Array = []
var cast_timer := 0.0
var shake := 0.0
var hitstop_timer := 0.0
var hurt_flash: ColorRect
var hurt_flash_alpha := 0.0
var damage_numbers: Array = []
var knockback_vel := Vector3.ZERO
var cam_dip := 0.0
var cape_node: Node3D

var enemies: Array = []  # {node, hp, max_hp, speed, damage, xp, boss, attack_cd, phase}
var gems: Array = []
var clouds: Array = []
var sun_light: DirectionalLight3D
var moon_light: DirectionalLight3D
var sky_material: ProceduralSkyMaterial
var environment_ref: Environment
var star_material: StandardMaterial3D
var moon_node: Node3D
var time_of_day := 0.35  # 0=midnight 0.25=sunrise 0.5=noon 0.75=sunset
var colliders: Array = []  # {pos: Vector3, radius: float}
var cam_pos := Vector3.ZERO
var elapsed := 0.0

var game_state := "creator"  # creator -> dive -> playing
var appearance := {"character": 0, "weapon": 0, "cape": 1}
const CHARACTER_NAMES := ["Knight", "Rogue (Hooded)"]
const CHARACTER_PATHS := ["res://assets/characters/Knight.glb",
	"res://assets/characters/Rogue_Hooded.glb"]
const WEAPON_NAMES := [["1H Sword", "2H Sword", "Sword + Shield"],
	["Knife", "Dual Knives", "Crossbow"]]
const ATTACK_ANIMS := ["1H_Melee_Attack_Chop", "1H_Melee_Attack_Slice_Diagonal",
	"1H_Melee_Attack_Slice_Horizontal"]
var creator_layer: CanvasLayer
var creator_info: Label
var dive_label: Label
var respawn_button: Button
var dive_overlay: ColorRect
var dive_timer := 0.0

var hud_label: Label
var hp_fill: ColorRect
var xp_fill: ColorRect
var boss_bar_fill: ColorRect
var boss_bar_bg: ColorRect
var boss_bar_label: Label
var stamina_fill: ColorRect
var mana_fill: ColorRect
var stamina_label: Label
var power_label: Label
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
	_start_music()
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
	_build_moon()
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

	_build_props()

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


func _build_props() -> void:
	# Town props (KayKit CC0): well, fences, barrels, crates, tent.
	var props := [
		["building_well_blue", Vector3(-8, 0, 16), 0.4, 3.2, 1.6],
		["tent", Vector3(24, 0, 30), -0.8, 2.6, 2.2],
		["tent", Vector3(-25, 0, 32), 0.9, 2.6, 2.2],
		["barrel", Vector3(-13.5, 0, 18), 0.0, 1.6, 0.7],
		["barrel", Vector3(-12.4, 0, 17.2), 1.0, 1.6, 0.7],
		["barrel", Vector3(13.8, 0, 24), 0.5, 1.6, 0.7],
		["crate_A_big", Vector3(14.5, 0, 12), 0.4, 1.8, 0.9],
		["crate_open", Vector3(15.8, 0, 10.8), -0.3, 1.8, 0.9],
		["crate_A_big", Vector3(-15.5, 0, 9), 0.9, 1.8, 0.9],
		["fence_wood_straight", Vector3(-10, 0, 30), 0.0, 2.2, 0.0],
		["fence_wood_straight", Vector3(-6.2, 0, 30), 0.0, 2.2, 0.0],
		["fence_wood_straight_gate", Vector3(-2.4, 0, 30), 0.0, 2.2, 0.0],
		["fence_wood_straight", Vector3(6.2, 0, 30), 0.0, 2.2, 0.0],
		["fence_wood_straight", Vector3(10, 0, 30), 0.0, 2.2, 0.0],
		["fence_stone_straight", Vector3(-7, 0, -30), 1.57, 2.2, 0.0],
		["fence_stone_straight", Vector3(7, 0, -30), 1.57, 2.2, 0.0],
		["wall_straight", Vector3(-9, 0, -58), 0.0, 2.4, 0.0],
		["wall_straight", Vector3(9, 0, -58), 0.0, 2.4, 0.0],
		["wall_straight_gate", Vector3(-13.5, 0, -58), 0.0, 2.4, 0.0],
		["wall_straight_gate", Vector3(13.5, 0, -58), 0.0, 2.4, 0.0],
	]
	for entry in props:
		_model("res://assets/props/%s.gltf" % entry[0], entry[1], entry[2], entry[3])
		if entry[4] > 0.0:
			colliders.append({"pos": entry[1], "radius": entry[4]})
		if entry[0].begins_with("fence") or entry[0].begins_with("wall"):
			# Segment colliders along the fence/wall length (was missing).
			var dir := Vector3(cos(entry[2]), 0, -sin(entry[2]))
			for offset in [-1.4, 0.0, 1.4]:
				colliders.append({"pos": entry[1] + dir * offset, "radius": 0.5})
	# Big nature at the island edge: landmark trees, hills, a mountain.
	var landmarks := [
		["trees_A_large", Vector3(-58, 0, -38), 0.5, 3.2],
		["trees_B_large", Vector3(60, 0, -30), 1.4, 3.2],
		["trees_A_medium", Vector3(-64, 0, 18), 2.2, 3.0],
		["trees_B_medium", Vector3(55, 0, 42), 0.2, 3.0],
		["hills_A_trees", Vector3(-48, 0, -62), 0.8, 4.0],
		["hills_A_trees", Vector3(50, 0, 62), 2.6, 4.0],
		["mountain_A_grass_trees", Vector3(38, 0, -68), 0.3, 4.5],
	]
	for entry in landmarks:
		_model("res://assets/props/%s.gltf" % entry[0], entry[1], entry[2], entry[3])
		colliders.append({"pos": entry[1], "radius": 4.5})


func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_anim(child)
		if found:
			return found
	return null


func _play_anim(anim: AnimationPlayer, anim_name: String, speed := 1.0) -> void:
	if anim and anim.has_animation(anim_name) and anim.current_animation != anim_name:
		anim.speed_scale = speed
		anim.play(anim_name, 0.15)
	elif anim:
		anim.speed_scale = speed


func _build_player() -> void:
	var keep_pos := Vector3(0, 0, 16)
	var keep_rot := 0.0
	if player:
		keep_pos = player.position
		keep_rot = player.rotation.y
		player.queue_free()
	player = Node3D.new()
	player.position = keep_pos
	player.rotation.y = keep_rot
	add_child(player)
	var scene: PackedScene = load(CHARACTER_PATHS[appearance.character])
	player_model = scene.instantiate()
	player_model.scale = Vector3.ONE * 1.15
	player.add_child(player_model)
	player_anim = _find_anim(player_model)
	if player_anim:
		for loop_name in ["Idle", "Running_A", "Running_B", "Walking_A", "Jump_Idle"]:
			if player_anim.has_animation(loop_name):
				player_anim.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
		player_anim.play("Idle")
	player_anim_name = "Idle"
	cape_node = player_model.find_child("Knight_Cape", true, false)
	if not cape_node:
		cape_node = player_model.find_child("Rogue_Cape", true, false)
	_apply_weapon_visibility()


func _apply_weapon_visibility() -> void:
	if not player_model:
		return
	var knight: bool = appearance.character == 0
	var show := {}
	if knight:
		match appearance.weapon:
			0: show = {"1H_Sword": true}
			1: show = {"2H_Sword": true}
			2: show = {"1H_Sword": true, "Round_Shield": true}
	else:
		match appearance.weapon:
			0: show = {"Knife": true}
			1: show = {"Knife": true, "Knife_Offhand": true}
			2: show = {"1H_Crossbow": true}
	var attachments := ["1H_Sword", "1H_Sword_Offhand", "2H_Sword", "Round_Shield",
		"Badge_Shield", "Rectangle_Shield", "Spike_Shield", "Knife", "Knife_Offhand",
		"1H_Crossbow", "2H_Crossbow", "Throwable"]
	for node_name in attachments:
		var node := player_model.find_child(node_name, true, false)
		if node:
			node.visible = show.has(node_name)
	for cape_name in ["Knight_Cape", "Rogue_Cape"]:
		var cape := player_model.find_child(cape_name, true, false)
		if cape:
			cape.visible = appearance.cape == 1


func _spawn_enemy(boss: bool) -> void:
	var node := Node3D.new()
	if boss:
		node.position = Vector3(0, 0, -60)
	else:
		var angle := randf() * TAU
		var radius := randf_range(20.0, 62.0)
		node.position = Vector3(cos(angle) * radius, 0, sin(angle) * radius - 6.0)
	var path := "res://assets/enemies/Skeleton_Warrior.glb" if boss \
		else "res://assets/enemies/Skeleton_Minion.glb"
	var scene: PackedScene = load(path)
	var model: Node3D = scene.instantiate()
	model.scale = Vector3.ONE * (1.7 if boss else 1.1)
	node.add_child(model)
	add_child(node)
	var anim := _find_anim(model)
	if anim:
		for loop_name in ["Idle", "Running_A", "Walking_A"]:
			if anim.has_animation(loop_name):
				anim.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
		anim.play("Idle")
	var bar_bg := _enemy_bar_quad(node, 1.5, 0.2, Color(0.05, 0.05, 0.08, 0.85),
		4.1 if boss else 2.75)
	var bar_fg := _enemy_bar_quad(node, 1.42, 0.13, Color(0.4, 0.9, 0.4, 0.95),
		4.1 if boss else 2.75)
	bar_bg.visible = false
	bar_fg.visible = false
	enemies.append({
		"node": node, "boss": boss, "anim": anim,
		"bar_bg": bar_bg, "bar_fg": bar_fg,
		"hp": 320.0 if boss else 42.0, "max_hp": 320.0 if boss else 42.0,
		"speed": 2.1 if boss else randf_range(2.6, 3.6),
		"damage": 22.0 if boss else 8.0,
		"xp": 120 if boss else 12,
		"attack_cd": 0.0, "phase": randf() * TAU, "slow_timer": 0.0,
	})


func _enemy_bar_quad(parent: Node, width: float, height: float,
		color: Color, y: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(width, height)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = color
	mat.no_depth_test = true
	quad.material = mat
	mi.mesh = quad
	mi.position = Vector3(0, y, 0)
	parent.add_child(mi)
	return mi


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
	var rows := [["Character", "character"], ["Weapon", "weapon"], ["Cape", "cape"]]
	for i in rows.size():
		var button := Button.new()
		button.position = Vector2(520, 560 + i * 0)  # replaced below
		button.custom_minimum_size = Vector2(240, 44)
		button.add_theme_font_size_override("font_size", 19)
		button.text = "Change %s" % rows[i][0]
		button.position = Vector2(220 + i * 300, 600)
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
	_set_bars_visible(false)


func _cycle_appearance(key: String) -> void:
	var count := 2
	if key == "weapon":
		count = WEAPON_NAMES[appearance.character].size()
	appearance[key] = (appearance[key] + 1) % count
	_build_player()
	_refresh_creator_info()
	hud_label.visible = false
	boss_label.visible = false
	_set_bars_visible(false)
	_play_sfx("ui_click")


func _refresh_creator_info() -> void:
	creator_info.text = "%s\nWeapon: %s · Cape: %s" % [
		CHARACTER_NAMES[appearance.character],
		WEAPON_NAMES[appearance.character][appearance.weapon],
		"On" if appearance.cape == 1 else "Off"]


func _start_dive() -> void:
	game_state = "dive"
	dive_timer = 0.0
	for child in creator_layer.get_children():
		if child != dive_label and child != dive_overlay:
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
		_set_bars_visible(true)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		cam_yaw = 0.0
		cam_pitch = 0.32
		player.rotation.y = PI
		_show_message("Floor 1 — defeat monsters to gain XP, level up, then face the Floor Boss at the gate!")
		_burst(player.position + Vector3(0, 1.6, 0), Color(0.5, 0.85, 1.0))


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hurt_flash = ColorRect.new()
	hurt_flash.color = Color(0.9, 0.1, 0.08, 0.0)
	hurt_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hurt_flash)
	hud_label = _label(layer, Vector2(24, 16), 26)
	boss_label = _label(layer, Vector2(340, 16), 24)
	boss_label.size = Vector2(600, 36)
	boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_fill = _make_bar(layer, Vector2(24, 50), Color(0.35, 0.85, 0.4), 300.0, 18.0)
	stamina_fill = _make_bar(layer, Vector2(24, 74), Color(0.55, 0.9, 0.35), 264.0, 14.0)
	mana_fill = _make_bar(layer, Vector2(24, 94), Color(0.3, 0.55, 1.0), 264.0, 14.0)
	xp_fill = _make_bar(layer, Vector2(24, 114), Color(0.85, 0.65, 0.95), 264.0, 10.0)
	stamina_label = _label(layer, Vector2(24, 128), 17)
	boss_bar_label = _label(layer, Vector2(340, 42), 22)
	boss_bar_label.size = Vector2(600, 30)
	boss_bar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_bar_label.text = "SKELETON WARRIOR — FLOOR BOSS"
	boss_bar_fill = _make_bar(layer, Vector2(390, 74), Color(0.9, 0.25, 0.25), 500.0, 20.0)
	boss_bar_bg = boss_bar_fill.get_meta("bg")
	power_label = _label(layer, Vector2(290, 676), 20)
	power_label.size = Vector2(700, 32)
	power_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label = _label(layer, Vector2(140, 640), 23)
	message_label.size = Vector2(1000, 40)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_update_hud()


func _make_bar(layer: CanvasLayer, pos: Vector2, color: Color,
		width := 264.0, height := 16.0) -> ColorRect:
	var border := ColorRect.new()
	border.position = pos - Vector2(2, 2)
	border.size = Vector2(width + 4, height + 4)
	border.color = Color(0.08, 0.08, 0.12, 0.9)
	layer.add_child(border)
	var bg := ColorRect.new()
	bg.position = pos
	bg.size = Vector2(width, height)
	bg.color = Color(0.16, 0.16, 0.2, 0.85)
	layer.add_child(bg)
	var fill := ColorRect.new()
	fill.position = pos + Vector2(2, 2)
	fill.size = Vector2(width - 4, height - 4)
	fill.color = color
	fill.set_meta("full_width", width - 4)
	fill.set_meta("bg", bg)
	fill.set_meta("border", border)
	layer.add_child(fill)
	return fill


func _set_bar(fill: ColorRect, frac: float) -> void:
	if fill:
		fill.size.x = fill.get_meta("full_width") * clampf(frac, 0.0, 1.0)


func _set_bars_visible(v: bool) -> void:
	for node in [hp_fill, stamina_fill, mana_fill, xp_fill, stamina_label, power_label,
			boss_bar_fill, boss_bar_bg, boss_bar_label]:
		if node:
			node.visible = v
	for fill in [hp_fill, stamina_fill, mana_fill, xp_fill, boss_bar_fill]:
		if fill and fill.has_meta("bg"):
			fill.get_meta("bg").visible = v
			fill.get_meta("border").visible = v


func _update_bars() -> void:
	if not stamina_fill:
		return
	_set_bar(hp_fill, player_hp / player_max_hp)
	if hp_fill:
		var hp_frac := clampf(player_hp / player_max_hp, 0.0, 1.0)
		hp_fill.color = Color(0.9, 0.25, 0.2).lerp(Color(0.35, 0.85, 0.4), hp_frac)
	_set_bar(xp_fill, float(xp) / float(maxi(1, xp_next)))
	_set_bar(stamina_fill, stamina / stamina_max)
	stamina_fill.color = Color(0.95, 0.25, 0.2) if exhausted else Color(0.35, 0.85, 0.4)
	if exhausted and int(elapsed * 6.0) % 2 == 0:
		stamina_fill.color = Color(1.0, 0.6, 0.3)
	_set_bar(mana_fill, mana / mana_max)
	stamina_label.text = "HP %d/%d  Stamina %d%s  Mana %d  XP %d/%d" % [int(player_hp), int(player_max_hp), int(stamina),
		" EXHAUSTED" if exhausted else "", int(mana), xp, xp_next]
	var boss: Dictionary = {}
	for enemy in enemies:
		if enemy.boss:
			boss = enemy
	var show_boss: bool = not boss.is_empty() and (boss.hp < boss.max_hp or
		boss.node.position.distance_to(player.position) < 26.0)
	for node in [boss_bar_fill, boss_bar_bg, boss_bar_label]:
		if node:
			node.visible = show_boss
	if boss_bar_fill and boss_bar_fill.has_meta("border"):
		boss_bar_fill.get_meta("border").visible = show_boss
	if show_boss:
		_set_bar(boss_bar_fill, boss.hp / boss.max_hp)
	power_label.text = "[1] Fireball %s   [2] Frost Nova %s   [3] Lightning %s   [F] Dash Slash %s" % [
		_cd_text("fire"), _cd_text("frost"), _cd_text("lightning"), _cd_text("dash")]


func _cd_text(key: String) -> String:
	return "READY" if cooldowns[key] <= 0.0 else "%.1fs" % cooldowns[key]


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
	if hitstop_timer > 0.0:
		hitstop_timer -= delta / maxf(Engine.time_scale, 0.01)
		if hitstop_timer <= 0.0:
			Engine.time_scale = 1.0
	shake = maxf(0.0, shake - delta * 2.6)
	cam_dip = maxf(0.0, cam_dip - delta * 2.2)
	hurt_flash_alpha = maxf(0.0, hurt_flash_alpha - delta * 1.6)
	if hurt_flash:
		var low_hp := 0.0
		if game_state == "playing" and player_hp / player_max_hp < 0.25 and not dead:
			low_hp = 0.16 + sin(elapsed * 6.0) * 0.09
		hurt_flash.color.a = maxf(hurt_flash_alpha, low_hp)
	for entry in damage_numbers.duplicate():
		entry.ttl -= delta
		entry.node.position.y += delta * 1.7
		entry.node.modulate.a = clampf(entry.ttl / 0.9, 0.0, 1.0)
		if entry.ttl <= 0.0:
			damage_numbers.erase(entry)
			entry.node.queue_free()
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
	_update_projectiles(delta)
	_update_effects(delta)
	_update_gems(delta)
	for cloud in clouds:
		cloud.position.x += delta * 0.7
		if cloud.position.x > 140.0:
			cloud.position.x = -140.0
	_update_camera(delta)


func _resolve_collisions(node: Node3D, body_radius: float) -> void:
	for pass_index in 6:
		_resolve_collisions_once(node, body_radius)


func _resolve_collisions_once(node: Node3D, body_radius: float) -> void:
	# Push out of the deepest-penetrating collider only (avoids oscillation
	# between overlapping segment colliders like fences/walls).
	var worst: Dictionary = {}
	var worst_pen := 0.0
	for collider in colliders:
		var offset: Vector3 = node.position - collider.pos
		offset.y = 0
		var min_dist: float = collider.radius + body_radius
		var pen := min_dist - offset.length()
		if pen > worst_pen:
			worst_pen = pen
			worst = collider
	if not worst.is_empty():
		var offset: Vector3 = node.position - worst.pos
		offset.y = 0
		var min_dist: float = worst.radius + body_radius
		var dir := offset.normalized() if offset.length() > 0.001 else Vector3.RIGHT
		var pushed: Vector3 = worst.pos + dir * min_dist
		node.position.x = pushed.x
		node.position.z = pushed.z


func _update_player(delta: float) -> void:
	var input_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): input_dir.y -= 1
	if Input.is_key_pressed(KEY_S): input_dir.y += 1
	if Input.is_key_pressed(KEY_A): input_dir.x -= 1
	if Input.is_key_pressed(KEY_D): input_dir.x += 1
	# Sprint: tap Shift to toggle (no holding), or hold Shift.
	var shift_down := Input.is_key_pressed(KEY_SHIFT)
	if shift_down and not _shift_was_down:
		sprint_toggled = not sprint_toggled
	_shift_was_down = shift_down
	if Input.is_key_pressed(KEY_Q): cam_yaw += 1.6 * delta
	if Input.is_key_pressed(KEY_E): cam_yaw -= 1.6 * delta
	var forward := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
	var move := (right * input_dir.x - forward * input_dir.y)
	var target_velocity := Vector3.ZERO
	var wants_sprint := sprint_toggled or Input.is_key_pressed(KEY_SHIFT)
	var sprinting := wants_sprint and not exhausted and stamina > 0.0 and move.length() > 0.01
	if sprinting:
		stamina = maxf(0.0, stamina - 22.0 * delta)
		stamina_regen_delay = 0.8
		if stamina <= 0.0:
			exhausted = true
			sprint_toggled = false
			_show_message("Exhausted! Stamina must recover past 30 to sprint again.")
	else:
		stamina_regen_delay = maxf(0.0, stamina_regen_delay - delta)
		if stamina_regen_delay <= 0.0:
			stamina = minf(stamina_max, stamina + 16.0 * delta)
		if exhausted and stamina > 30.0:
			exhausted = false
	mana = minf(mana_max, mana + 9.0 * delta)
	for key in cooldowns:
		cooldowns[key] = maxf(0.0, cooldowns[key] - delta)
	cast_timer = maxf(0.0, cast_timer - delta)
	if move.length() > 0.01:
		move = move.normalized()
		var speed := 12.5 if sprinting else 6.8
		target_velocity = move * speed
		player.rotation.y = lerp_angle(player.rotation.y, atan2(move.x, move.z), 1.0 - exp(-9.0 * delta))
	# Acceleration / deceleration instead of instant start-stop.
	var accel := 7.0 if target_velocity.length() > 0.01 else 9.0
	move_velocity = move_velocity.lerp(target_velocity, 1.0 - exp(-accel * delta))
	if dash_timer > 0.0:
		dash_timer -= delta
		move_velocity = dash_dir * 27.0
		_vfx_particles(player.position + Vector3(0, 1.0, 0), Color(0.55, 0.85, 1.0),
			"res://assets/vfx/trace_05.png" if false else "res://assets/vfx/light_01.png",
			6, 1.2, 0.35, 60.0, -dash_dir, Vector3.ZERO, 0.5)
		for enemy in enemies.duplicate():
			if enemy in dash_hit:
				continue
			var d: Vector3 = enemy.node.position - player.position
			d.y = 0
			if d.length() < 2.4:
				dash_hit.append(enemy)
				_damage_enemy(enemy, 42.0 + level * 6.0, d.normalized() * 1.4,
					Color(0.6, 0.9, 1.0))
	player.position += move_velocity * delta
	var speed_now := move_velocity.length()
	# Jump (Space) with gravity.
	if grounded and Input.is_key_pressed(KEY_SPACE):
		grounded = false
		vertical_vel = 8.5
		_play_sfx("footstep")
	if not grounded:
		vertical_vel -= 22.0 * delta
		player.position.y += vertical_vel * delta
		if player.position.y <= 0.0:
			player.position.y = 0.0
			vertical_vel = 0.0
			grounded = true
			_play_anim(player_anim, "Jump_Land")
			_play_sfx("footstep")
			cam_dip = 0.35
			_vfx_particles(player.position + Vector3(0, 0.25, 0),
				Color(0.85, 0.8, 0.7, 0.8), "res://assets/vfx/smoke_04.png",
				16, 3.2, 0.55, 70.0, Vector3.UP, Vector3(0, 0.5, 0), 0.7)
	elif player.position.y != 0.0:
		player.position.y = 0.0
	player.rotation.z = 0.0
	# Animation state (attack/hit animations take priority while playing).
	if attack_timer > 0.05 or hurt_cooldown > 0.32 or cast_timer > 0.05:
		pass
	elif not grounded:
		_play_anim(player_anim, "Jump_Idle")
	elif speed_now > 0.4:
		# Ninja sprint: faster cycle + forward lean + FOV kick.
		var ninja := speed_now > 9.0
		_play_anim(player_anim, "Running_B" if ninja else "Running_A", clampf(speed_now / 6.8, 0.6, 1.9))
		if player_model:
			player_model.rotation.x = lerpf(player_model.rotation.x, 0.42 if ninja else 0.0, 1.0 - exp(-8.0 * delta))
		camera.fov = lerpf(camera.fov, 66.0 if ninja else 55.0, 1.0 - exp(-5.0 * delta))
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 2.9 / speed_now
			_play_sfx("footstep")
	else:
		_play_anim(player_anim, "Idle")
		if player_model:
			player_model.rotation.x = lerpf(player_model.rotation.x, 0.0, 1.0 - exp(-8.0 * delta))
		camera.fov = lerpf(camera.fov, 55.0, 1.0 - exp(-5.0 * delta))
	var flat := Vector2(player.position.x, player.position.z)
	if flat.length() > WORLD_RADIUS - 2.0:
		flat = flat.normalized() * (WORLD_RADIUS - 2.0)
		player.position.x = flat.x
		player.position.z = flat.y
	_resolve_collisions(player, 0.55)
	# Body collision: cannot walk through skeletons / boss.
	for enemy in enemies:
		var offset: Vector3 = player.position - enemy.node.position
		offset.y = 0
		var min_dist := 1.85 if enemy.boss else 1.25
		if offset.length() < min_dist:
			var dir := offset.normalized() if offset.length() > 0.001 else Vector3.RIGHT
			player.position.x = enemy.node.position.x + dir.x * min_dist
			player.position.z = enemy.node.position.z + dir.z * min_dist
	if knockback_vel.length() > 0.05:
		player.position += knockback_vel * delta
		knockback_vel = knockback_vel.lerp(Vector3.ZERO, 1.0 - exp(-8.0 * delta))
	attack_timer = maxf(0.0, attack_timer - delta)
	hurt_cooldown = maxf(0.0, hurt_cooldown - delta)
	if player_hp < player_max_hp:
		player_hp = minf(player_max_hp, player_hp + delta * 1.2)
		_update_hud()
	_update_bars()
	# Cape cloth sway: wind + speed flare (stronger sprinting / airborne).
	if cape_node and cape_node.visible:
		var flare := clampf(speed_now / 12.5, 0.0, 1.0) * 0.85
		if not grounded:
			flare += 0.45
		cape_node.rotation.x = -0.12 - flare + sin(elapsed * 3.2) * 0.09 \
			+ sin(elapsed * 7.1) * 0.04 * (0.4 + flare)
		cape_node.rotation.z = sin(elapsed * 2.3) * 0.08


func _damage_number(pos: Vector3, amount: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = str(int(amount))
	label.font_size = 96
	label.pixel_size = 0.008
	label.modulate = color
	label.outline_size = 12
	label.outline_modulate = Color(0, 0, 0, 0.8)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = pos + Vector3(randf_range(-0.4, 0.4), 0, 0)
	add_child(label)
	damage_numbers.append({"node": label, "ttl": 0.9})


func _hitstop(duration: float) -> void:
	hitstop_timer = maxf(hitstop_timer, duration)
	Engine.time_scale = 0.12


func _damage_enemy(enemy: Dictionary, damage: float, knockback: Vector3,
		burst_color: Color) -> void:
	enemy.hp -= damage
	_damage_number(enemy.node.position + Vector3(0, 2.6, 0), damage,
		Color(1.0, 0.9, 0.45))
	if damage >= 40.0:
		_hitstop(0.055)
	if enemy.hp > 0.0:
		_play_anim(enemy.anim, "Hit_A", 1.4)
	enemy.node.position += knockback * (0.3 if enemy.boss else 1.0)
	_burst(enemy.node.position + Vector3(0, 1.0, 0), burst_color)
	if enemy.hp <= 0.0:
		_kill_enemy(enemy)
	_update_hud()


func _attack() -> void:
	if game_state != "playing" or attack_timer > 0.08 or dead or won:
		return
	if stamina < 8.0:
		_show_message("Not enough stamina to attack!")
		return
	stamina -= 8.0
	stamina_regen_delay = 0.8
	attack_timer = 0.38
	var swing := combo
	combo = (combo + 1) % 3
	_play_anim(player_anim, ATTACK_ANIMS[swing], 1.35)
	var swing_facing := Vector3(sin(player.rotation.y), 0, cos(player.rotation.y))
	_vfx_particles(player.position + Vector3(0, 1.4, 0) + swing_facing * 1.2,
		Color(0.75, 0.9, 1.0, 0.85), "res://assets/vfx/circle_05.png",
		14, 3.0, 0.32, 55.0, swing_facing, Vector3.ZERO, 0.75)
	_play_sfx("sword_swing" if swing < 2 else "melee_swing")
	var facing := Vector3(sin(player.rotation.y), 0, cos(player.rotation.y))
	var hit_any := false
	for enemy in enemies.duplicate():
		var to_enemy: Vector3 = enemy.node.position - player.position
		to_enemy.y = 0
		var reach := 3.4 if enemy.boss else 2.7
		if to_enemy.length() < reach and facing.dot(to_enemy.normalized()) > 0.25:
			hit_any = true
			var damage := 16.0 + level * 4.0 + (10.0 if swing == 2 else 0.0)
			_damage_enemy(enemy, damage, to_enemy.normalized() * 0.8,
				Color(0.95, 0.8, 0.35))
	if hit_any:
		_play_sfx("hit_metal")
	_update_hud()


func _kill_enemy(enemy: Dictionary) -> void:
	_burst(enemy.node.position + Vector3(0, 1.2, 0), Color(0.6, 0.9, 1.0))
	_gain_xp(enemy.xp)
	enemies.erase(enemy)
	if enemy.has("bar_bg"):
		enemy.bar_bg.visible = false
		enemy.bar_fg.visible = false
	_play_anim(enemy.anim, "Death_C_Skeletons")
	var corpse: Node3D = enemy.node
	get_tree().create_timer(1.2).timeout.connect(
		func() -> void: if is_instance_valid(corpse): corpse.queue_free())
	if enemy.boss:
		won = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		creator_layer.visible = true
		dive_label.visible = false
		respawn_button.text = "PLAY AGAIN"
		respawn_button.visible = true
		_show_message("FLOOR 1 CLEARED! The gate to Floor 2 is open. Press R to play again.")
		_play_sfx("victory")
	else:
		_drop_gem(enemy.node.position)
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
		_play_sfx("levelup")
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
		enemy.slow_timer = maxf(0.0, enemy.get("slow_timer", 0.0) - delta)
		if enemy.has("bar_fg"):
			var frac: float = clampf(enemy.hp / enemy.max_hp, 0.0, 1.0)
			var show_bar: bool = enemy.hp < enemy.max_hp or dist < aggro
			enemy.bar_bg.visible = show_bar
			enemy.bar_fg.visible = show_bar
			enemy.bar_fg.scale.x = maxf(frac, 0.001)
			enemy.bar_fg.position.x = -(1.0 - frac) * 0.71
			(enemy.bar_fg.mesh.material as StandardMaterial3D).albedo_color = \
				Color(0.9, 0.25, 0.2, 0.95).lerp(Color(0.4, 0.9, 0.4, 0.95), frac)
		var eff_speed: float = enemy.speed * (0.35 if enemy.slow_timer > 0.0 else 1.0)
		if dist < aggro and dist > (2.6 if enemy.boss else 1.45):
			node.position += to_player.normalized() * eff_speed * delta
			node.rotation.y = lerp_angle(node.rotation.y,
				atan2(to_player.x, to_player.z), 1.0 - exp(-6.0 * delta))
			if enemy.attack_cd < 0.75:
				_play_anim(enemy.anim, "Running_A", clampf(enemy.speed / 3.2, 0.7, 1.3))
		if dist >= aggro and enemy.attack_cd < 0.75:
			_play_anim(enemy.anim, "Idle")
		node.position.y = 0.0
		_resolve_collisions(node, 1.6 if enemy.boss else 0.6)
		# Separation: don't stack into the player or each other.
		var from_player: Vector3 = node.position - player.position
		from_player.y = 0
		var min_p := 1.85 if enemy.boss else 1.25
		if from_player.length() < min_p and from_player.length() > 0.001:
			node.position.x = player.position.x + from_player.normalized().x * min_p
			node.position.z = player.position.z + from_player.normalized().z * min_p
		for other in enemies:
			if other == enemy:
				continue
			var sep: Vector3 = node.position - other.node.position
			sep.y = 0
			var min_s := 1.5 if (enemy.boss or other.boss) else 1.1
			if sep.length() < min_s and sep.length() > 0.001:
				node.position += sep.normalized() * (min_s - sep.length()) * 0.5
		if dist <= (2.9 if enemy.boss else 1.7) and enemy.attack_cd <= 0.0 \
				and hurt_cooldown <= 0.0 and dash_timer <= 0.0:
			enemy.attack_cd = 1.15
			hurt_cooldown = 0.45
			_play_anim(enemy.anim, "1H_Melee_Attack_Chop", 1.25)
			_play_sfx("enemy_attack")
			player_hp -= enemy.damage
			shake = minf(shake + 0.55, 1.0)
			hurt_flash_alpha = 0.42
			_hitstop(0.045)
			knockback_vel = -to_player.normalized() * 5.5
			_damage_number(player.position + Vector3(0, 2.7, 0), enemy.damage,
				Color(1.0, 0.35, 0.3))
			_burst(player.position + Vector3(0, 1.3, 0), Color(0.95, 0.3, 0.25))
			_play_anim(player_anim, "Hit_A", 1.4)
			_play_sfx("hurt")
			if player_hp <= 0.0:
				player_hp = 0.0
				dead = true
				_play_anim(player_anim, "Death_A")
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
	cam_pos.y = maxf(cam_pos.y, 0.5)
	camera.position = cam_pos + Vector3(
		randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake * 0.22 \
		+ Vector3(0, -cam_dip * 0.5, 0)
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
		cam_pitch = clampf(cam_pitch + event.relative.y * 0.0032, -0.65, 1.1)
	if event is InputEventKey and event.pressed and game_state == "playing":
		match event.keycode:
			KEY_1: _cast_fireball()
			KEY_2: _cast_frost_nova()
			KEY_3: _cast_lightning()
			KEY_F: _dash_slash()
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

const SFX_PATHS := {
	"sword_swing": "res://assets/audio/sfx/sword_swing.wav",
	"melee_swing": "res://assets/audio/sfx/melee_swing.wav",
	"enemy_attack": "res://assets/audio/sfx/enemy_attack.wav",
	"hit_metal": "res://assets/audio/sfx/impact_metal_medium_000.ogg",
	"hurt": "res://assets/audio/sfx/impact_punch_medium_000.ogg",
	"levelup": "res://assets/audio/sfx/jingle_levelup.ogg",
	"victory": "res://assets/audio/sfx/jingle_victory.ogg",
	"ui_click": "res://assets/audio/metal_click.ogg",
	"door_open_1": "res://assets/audio/door_open_1.ogg",
}


func _play_sfx(sfx_name: String, pitch := 1.0) -> void:
	var path: String
	if sfx_name == "footstep":
		path = "res://assets/audio/sfx/footstep_grass_%03d.ogg" % randi_range(0, 4)
	elif SFX_PATHS.has(sfx_name):
		path = SFX_PATHS[sfx_name]
	elif sfx_name.begins_with("res://"):
		path = sfx_name
	else:
		path = "res://assets/audio/%s.ogg" % sfx_name
	if not _sfx_cache.has(path):
		_sfx_cache[path] = load(path)
	var stream: AudioStream = _sfx_cache[path]
	if not stream:
		return
	var player_node := AudioStreamPlayer.new()
	player_node.stream = stream
	var volumes := {"hurt": -10.0, "ui_click": -12.0, "door_open_1": -10.0,
		"levelup": -8.0, "victory": -6.0, "hit_metal": -9.0, "enemy_attack": -14.0}
	player_node.volume_db = -17.0 if sfx_name == "footstep" else volumes.get(sfx_name, -11.0)
	player_node.pitch_scale = pitch * randf_range(0.94, 1.06)
	add_child(player_node)
	player_node.play()
	player_node.finished.connect(player_node.queue_free)


func _start_music() -> void:
	music_day = AudioStreamPlayer.new()
	var day_stream: AudioStream = load("res://assets/audio/music/story_time.ogg")
	if day_stream is AudioStreamOggVorbis:
		day_stream.loop = true
	music_day.stream = day_stream
	music_day.volume_db = -60.0
	add_child(music_day)
	music_day.play()
	music_night = AudioStreamPlayer.new()
	var night_stream: AudioStream = load("res://assets/audio/music/shrine_loop.ogg")
	if night_stream is AudioStreamOggVorbis:
		night_stream.loop = true
	music_night.stream = night_stream
	music_night.volume_db = -60.0
	add_child(music_night)
	music_night.play()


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
		moon_light.light_energy = clampf(-elevation, 0.0, 1.0) * 0.5
	var day := clampf(elevation * 2.2 + 0.25, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(elevation) * 3.5, 0.0, 1.0)
	if sky_material:
		sky_material.sky_top_color = Color(0.02, 0.04, 0.12).lerp(Color(0.25, 0.5, 0.85), day)
		sky_material.sky_horizon_color = Color(0.05, 0.07, 0.16).lerp(Color(0.75, 0.85, 0.95), day).lerp(Color(0.98, 0.55, 0.3), dusk * 0.75)
		sky_material.ground_bottom_color = Color(0.02, 0.03, 0.06).lerp(Color(0.3, 0.38, 0.45), day)
		sky_material.ground_horizon_color = sky_material.sky_horizon_color
	if environment_ref:
		environment_ref.ambient_light_energy = lerpf(0.2, 0.36, day)
		environment_ref.ambient_light_color = Color(0.35, 0.42, 0.65).lerp(Color(0.9, 0.93, 0.97), day).lerp(Color(1.0, 0.7, 0.5), dusk * 0.4)
		environment_ref.fog_light_color = sky_material.sky_horizon_color if sky_material else Color(0.5, 0.6, 0.8)
	if star_material:
		star_material.albedo_color.a = clampf(-elevation * 2.5, 0.0, 0.95)
	if moon_node:
		# Moon opposite the sun, arcing across the night sky.
		var moon_angle := sun_angle + PI
		moon_node.position = Vector3(cos(moon_angle) * 0.8,
			sin(moon_angle) * 0.52, -0.85).normalized() * 340.0
		moon_node.visible = sin(moon_angle) > -0.08
	if music_day and music_night:
		var night_mix := clampf(-elevation * 2.0 + 0.15, 0.0, 1.0)
		music_day.volume_db = lerpf(-18.0, -60.0, night_mix)
		music_night.volume_db = lerpf(-60.0, -18.0, night_mix)


# ---- Magic powers + sword skill -------------------------------------------

func _emissive(color: Color, energy := 2.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _vfx_particles(pos: Vector3, color: Color, texture_path: String,
		amount: int, velocity: float, lifetime: float, spread: float,
		direction: Vector3, gravity: Vector3, particle_scale: float) -> void:
	var particles := CPUParticles3D.new()
	particles.position = pos
	particles.amount = amount
	particles.lifetime = lifetime
	particles.one_shot = true
	particles.explosiveness = 0.85
	particles.direction = direction
	particles.spread = spread
	particles.initial_velocity_min = velocity * 0.5
	particles.initial_velocity_max = velocity
	particles.gravity = gravity
	particles.color = color
	particles.scale_amount_min = particle_scale * 0.6
	particles.scale_amount_max = particle_scale
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = color
	mat.albedo_texture = load(texture_path)
	quad.material = mat
	particles.mesh = quad
	add_child(particles)
	particles.emitting = true
	get_tree().create_timer(lifetime + 0.4).timeout.connect(particles.queue_free)


func _glow_sprite(parent: Node, pos: Vector3, color: Color,
		texture_path: String, size: float) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = load(texture_path)
	sprite.position = pos
	sprite.pixel_size = size / 512.0
	sprite.modulate = color
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.shaded = false
	sprite.no_depth_test = false
	parent.add_child(sprite)
	return sprite


func _flash_light(pos: Vector3, color: Color, energy: float, range_m: float,
		ttl: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = range_m
	add_child(light)
	effects.append({"node": light, "ttl": ttl, "max_ttl": ttl, "grow": 0.0,
		"light_energy": energy})


func _try_cast(key: String, mana_cost: float, cooldown: float) -> bool:
	if game_state != "playing" or dead or won:
		return false
	if cooldowns[key] > 0.0:
		_show_message("%s is on cooldown (%.1fs)." % [key.capitalize(), cooldowns[key]])
		return false
	if mana < mana_cost:
		_show_message("Not enough mana!")
		return false
	mana -= mana_cost
	cooldowns[key] = cooldown
	cast_timer = 0.5
	_update_bars()
	return true


func _cast_fireball() -> void:
	if not _try_cast("fire", 20.0, 1.2):
		return
	_play_anim(player_anim, "Spellcast_Shoot", 1.3)
	_play_sfx("melee_swing", 0.7)
	var facing := Vector3(sin(player.rotation.y), 0, cos(player.rotation.y))
	var node := Node3D.new()
	node.position = player.position + Vector3(0, 1.5, 0) + facing * 0.9
	add_child(node)
	var core := _sphere(node, Vector3.ZERO, 0.34, Color(1.0, 0.45, 0.1))
	core.mesh.material = _emissive(Color(1.0, 0.5, 0.12), 3.5)
	_glow_sprite(node, Vector3.ZERO, Color(1.0, 0.6, 0.2, 0.95),
		"res://assets/vfx/flame_01.png", 2.4)
	_glow_sprite(node, Vector3.ZERO, Color(1.0, 0.85, 0.4, 0.8),
		"res://assets/vfx/light_01.png", 3.2)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.2)
	light.light_energy = 2.2
	light.omni_range = 9.0
	node.add_child(light)
	var trail := CPUParticles3D.new()
	trail.amount = 36
	trail.lifetime = 0.45
	trail.local_coords = false
	trail.direction = -facing
	trail.spread = 24.0
	trail.initial_velocity_min = 1.0
	trail.initial_velocity_max = 2.6
	trail.gravity = Vector3(0, 2.5, 0)
	trail.color = Color(1.0, 0.55, 0.15)
	trail.scale_amount_min = 0.35
	trail.scale_amount_max = 0.7
	var quad := QuadMesh.new()
	quad.size = Vector2(0.8, 0.8)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(1.0, 0.6, 0.2)
	mat.albedo_texture = load("res://assets/vfx/flame_03.png")
	quad.material = mat
	trail.mesh = quad
	node.add_child(trail)
	projectiles.append({"node": node, "vel": facing * 26.0, "ttl": 2.2})
	_show_message("Fireball!")


func _explode_fireball(pos: Vector3) -> void:
	_vfx_particles(pos, Color(1.0, 0.55, 0.15), "res://assets/vfx/flame_01.png",
		46, 7.5, 0.7, 180.0, Vector3.UP, Vector3(0, 3, 0), 1.1)
	_vfx_particles(pos, Color(1.0, 0.85, 0.4), "res://assets/vfx/spark_05.png",
		26, 10.0, 0.55, 180.0, Vector3.UP, Vector3(0, -6, 0), 0.6)
	_flash_light(pos, Color(1.0, 0.55, 0.2), 4.0, 14.0, 0.4)
	_play_sfx("hit_metal", 0.55)
	for enemy in enemies.duplicate():
		var d: Vector3 = enemy.node.position - pos
		d.y = 0
		if d.length() < 4.6:
			_damage_enemy(enemy, 45.0 + level * 5.0,
				d.normalized() * 1.6, Color(1.0, 0.55, 0.15))


func _update_projectiles(delta: float) -> void:
	for proj in projectiles.duplicate():
		proj.ttl -= delta
		proj.node.position += proj.vel * delta
		var hit: bool = proj.ttl <= 0.0 or proj.node.position.y < 0.25
		if not hit:
			for enemy in enemies:
				if proj.node.position.distance_to(
						enemy.node.position + Vector3(0, 1.1, 0)) < 1.25:
					hit = true
					break
		if hit:
			_explode_fireball(proj.node.position)
			projectiles.erase(proj)
			proj.node.queue_free()


func _cast_frost_nova() -> void:
	if not _try_cast("frost", 30.0, 5.0):
		return
	_play_anim(player_anim, "Spellcast_Raise", 1.25)
	_play_sfx("levelup", 1.7)
	var pos := player.position + Vector3(0, 0.9, 0)
	_vfx_particles(pos, Color(0.55, 0.85, 1.0), "res://assets/vfx/magic_01.png",
		64, 11.0, 0.8, 12.0, Vector3.RIGHT, Vector3(0, -1, 0), 0.85)
	_vfx_particles(pos, Color(0.85, 0.95, 1.0), "res://assets/vfx/star_01.png",
		36, 8.0, 0.9, 180.0, Vector3.UP, Vector3(0, -4, 0), 0.5)
	# Expanding ice ring.
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.93
	torus.outer_radius = 1.0
	torus.rings = 48
	torus.ring_segments = 8
	torus.material = _emissive(Color(0.5, 0.85, 1.0), 2.2)
	ring.mesh = torus
	ring.position = player.position + Vector3(0, 0.35, 0)
	add_child(ring)
	effects.append({"node": ring, "ttl": 0.65, "max_ttl": 0.65, "grow": 11.0})
	_flash_light(pos, Color(0.5, 0.8, 1.0), 3.0, 13.0, 0.45)
	for enemy in enemies.duplicate():
		var d: Vector3 = enemy.node.position - player.position
		d.y = 0
		if d.length() < 7.5:
			enemy.slow_timer = 3.0
			_damage_enemy(enemy, 26.0 + level * 4.0,
				d.normalized() * 1.8, Color(0.55, 0.85, 1.0))
	_show_message("Frost Nova! Enemies slowed.")


func _cast_lightning() -> void:
	var target: Dictionary = {}
	var best := 32.0
	for enemy in enemies:
		var d: float = enemy.node.position.distance_to(player.position)
		if d < best:
			best = d
			target = enemy
	if target.is_empty():
		_show_message("No enemy in lightning range!")
		return
	if not _try_cast("lightning", 35.0, 6.0):
		return
	_play_anim(player_anim, "Spellcast_Shoot", 1.4)
	_play_sfx("hit_metal", 2.1)
	var base: Vector3 = target.node.position
	# Jagged bolt: stacked emissive segments from sky to target.
	var prev := base + Vector3(0, 22.0, 0)
	for i in 7:
		var t := float(i + 1) / 7.0
		var point := base + Vector3(randf_range(-0.9, 0.9) * (1.0 - t),
			22.0 * (1.0 - t), randf_range(-0.9, 0.9) * (1.0 - t))
		if i == 6:
			point = base + Vector3(0, 0.6, 0)
		var seg := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.14
		cyl.bottom_radius = 0.14
		cyl.height = prev.distance_to(point)
		cyl.radial_segments = 6
		cyl.material = _emissive(Color(0.75, 0.88, 1.0), 4.5)
		seg.mesh = cyl
		seg.position = (prev + point) * 0.5
		add_child(seg)
		seg.look_at(point, Vector3.RIGHT)
		seg.rotate_object_local(Vector3.RIGHT, PI / 2.0)
		effects.append({"node": seg, "ttl": 0.32, "max_ttl": 0.32, "grow": 0.0})
		prev = point
	_glow_sprite(self, base + Vector3(0, 1.4, 0), Color(0.8, 0.9, 1.0, 0.95),
		"res://assets/vfx/flare_01.png", 6.0)
	_vfx_particles(base + Vector3(0, 1.0, 0), Color(0.7, 0.85, 1.0),
		"res://assets/vfx/spark_05.png", 42, 9.0, 0.6, 180.0, Vector3.UP,
		Vector3(0, -9, 0), 0.65)
	_flash_light(base + Vector3(0, 2.5, 0), Color(0.7, 0.85, 1.0), 5.0, 18.0, 0.35)
	_damage_enemy(target, 62.0 + level * 7.0, Vector3.ZERO, Color(0.75, 0.88, 1.0))
	_show_message("Lightning Strike!")


func _dash_slash() -> void:
	if game_state != "playing" or dead or won:
		return
	if cooldowns.dash > 0.0:
		_show_message("Dash Slash on cooldown (%.1fs)." % cooldowns.dash)
		return
	if stamina < 25.0:
		_show_message("Not enough stamina for Dash Slash!")
		return
	if mana < 10.0:
		_show_message("Not enough mana for Dash Slash!")
		return
	stamina -= 25.0
	mana -= 10.0
	cooldowns.dash = 3.0
	stamina_regen_delay = 0.8
	dash_dir = Vector3(sin(player.rotation.y), 0, cos(player.rotation.y))
	dash_timer = 0.24
	dash_hit.clear()
	attack_timer = 0.3
	_play_anim(player_anim, "2H_Melee_Attack_Spin", 1.6)
	_play_sfx("sword_swing", 1.35)
	_vfx_particles(player.position + Vector3(0, 1.1, 0), Color(0.55, 0.85, 1.0),
		"res://assets/vfx/circle_05.png", 24, 4.5, 0.45, 180.0, Vector3.UP,
		Vector3.ZERO, 0.8)
	_show_message("Dash Slash!")
	_update_bars()


func _update_effects(delta: float) -> void:
	for fx in effects.duplicate():
		fx.ttl -= delta
		if fx.grow > 0.0 and is_instance_valid(fx.node):
			var scale_now: float = 1.0 + (1.0 - fx.ttl / fx.max_ttl) * fx.grow
			fx.node.scale = Vector3(scale_now, 1.0, scale_now)
		if fx.has("light_energy") and is_instance_valid(fx.node):
			fx.node.light_energy = fx.light_energy * clampf(fx.ttl / fx.max_ttl, 0.0, 1.0)
		if fx.ttl <= 0.0:
			effects.erase(fx)
			if is_instance_valid(fx.node):
				fx.node.queue_free()


func _build_moon() -> void:
	moon_node = Node3D.new()
	add_child(moon_node)
	var disc := _sphere(moon_node, Vector3.ZERO, 13.0, Color(0.92, 0.95, 1.0))
	disc.mesh.material = _emissive(Color(0.9, 0.94, 1.0), 1.6)
	# Craters: a few darker patches on the face.
	for crater in [Vector3(-5, 4, 15.5), Vector3(6, -3, 15.8), Vector3(1, 8, 15.2),
			Vector3(-8, -6, 14.8)]:
		var patch := _sphere(moon_node, crater, 3.2, Color(0.72, 0.78, 0.88))
		patch.mesh.material = _emissive(Color(0.7, 0.76, 0.87), 1.1)
	_glow_sprite(moon_node, Vector3.ZERO, Color(0.75, 0.85, 1.0, 0.55),
		"res://assets/vfx/light_01.png", 52.0)
