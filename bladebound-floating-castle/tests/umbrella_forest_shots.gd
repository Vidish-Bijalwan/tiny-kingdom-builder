extends Node3D
func _ready() -> void:
	var UT = load("res://scripts/unique_trees.gd")
	var ground := MeshInstance3D.new()
	var gm := PlaneMesh.new(); gm.size = Vector2(90, 60)
	var gmat := StandardMaterial3D.new(); gmat.albedo_color = Color(0.25, 0.55, 0.22)
	gm.material = gmat; ground.mesh = gm; add_child(ground)
	var local: Array = []; var world: Array = []
	var rng := RandomNumberGenerator.new(); rng.seed = 42
	for i in 26:
		var p := Vector3(rng.randf_range(-32, 32), 0, rng.randf_range(-20, 14))
		local.append(p); world.append(p + Vector3(500, 0, 500))
	UT.build_chunk_forest(self, local, world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0); sun.shadow_enabled = true
	add_child(sun)
	var env := WorldEnvironment.new()
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.45, 0.75, 0.95)
	e.ambient_light_energy = 0.55
	env.environment = e; add_child(env)
	var cam := Camera3D.new()
	cam.look_at_from_position(Vector3(0, 7.5, 34), Vector3(0, 3.5, 0))
	add_child(cam); cam.current = true
	await get_tree().create_timer(1.2).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png(OS.get_environment("HOME") + "/workspace/your_files/bladebound-umbrella-forest.png")
	print("SHOT saved ", img.get_size())
	get_tree().quit()
