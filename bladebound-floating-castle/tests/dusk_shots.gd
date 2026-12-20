extends Node3D
func _ready() -> void:
	var g = load("res://main.tscn").instantiate(); add_child(g)
	for i in 90: await get_tree().process_frame
	g._on_dive_intro_finished({})
	for i in 10: await get_tree().process_frame
	g._start_dive(); g.dive_timer = 99.0
	g.time_of_day = 17.45 / 24.0  # 17:27 dusk
	g.player.position = Vector3(40, 3, 40)
	g.cam_yaw = 0.8; g.cam_pitch = 0.32; g.cam_distance = 9.0
	for i in 30: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/home/hatch/workspace/your_files/bladebound-dusk-1727.png")
	print("DUSK_SHOT shadow=", g.sun_light.shadow_enabled)
	get_tree().quit()
