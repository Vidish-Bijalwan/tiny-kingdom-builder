extends Node3D
# Priority-fix proof: camera collision/min-distance, character scale,
# swept movement into tree/house/prop colliders, FPS widget default,
# forest day+dusk + town screenshots, draw-call/frame-ms spots.
# Usage: xvfb-run ... godot --path . --resolution 1111x625 \
#   res://tests/priority_fix_test.tscn -- --label=before|after
var g: Node3D
var failures := 0
var label := "after"
const OUT := "/home/hatch/workspace/your_files/"

func _check(n: String, ok: bool, detail: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + n + ("  " + detail if detail != "" else ""))
	if not ok:
		failures += 1

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_jpg(OUT + file_name, 0.82)
	print("SHOT ", file_name, " ", img.get_size())

func _measure(spot: String) -> void:
	await _frames(6)
	var draws := 0.0
	var prims := 0.0
	var t0 := Time.get_ticks_usec()
	var n := 24
	for i in n:
		await get_tree().process_frame
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / float(n)
	print("PERF ", label, " ", spot, " draws=", int(draws / n),
		" prims=", int(prims / n), " frame_ms_llvmpipe=", snappedf(ms, 0.1))

func _nearest_collider(near: Vector3, min_r: float, max_r: float) -> Dictionary:
	var best: Dictionary = {}
	var best_d := 1e9
	for c in g.colliders:
		var r := float(c.radius)
		if r < min_r or r > max_r:
			continue
		var d: float = (c.pos as Vector3).distance_to(near)
		if d < best_d:
			best_d = d
			best = c
	return best

# Walk straight at a collider in big low-FPS steps (sprint 9.5 m/s at
# 10 fps = 0.95 m/step; dash is worse). Player must end blocked on the
# near side, never past the centre.
func _walk_into(c: Dictionary, tag: String) -> void:
	var centre: Vector3 = c.pos
	var start := centre + Vector3(0, 0, float(c.radius) + 3.2)
	start.y = g.player.position.y
	g.player.position = start
	g.move_velocity = Vector3.ZERO
	var step := Vector3(0, 0, -0.95)
	for i in 12:
		if g.has_method("_move_player_swept"):
			g._move_player_swept(step)
		else:
			g.player.position += step
			g._resolve_collisions(g.player, 0.38)
	var off: Vector3 = g.player.position - centre
	off.y = 0
	var min_d := float(c.radius) + 0.38
	_check("walk_blocked_" + tag,
		off.z > 0.0 and off.length() >= min_d - 0.06,
		"centre=%s end_off=%s dist=%.2f min=%.2f" % [centre, off, off.length(), min_d])

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--label="):
			label = a.trim_prefix("--label=")
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	g = load("res://main.tscn").instantiate()
	add_child(g)
	g._flush_deferred_world()
	# Map-bake SubViewports (4096px UPDATE_ALWAYS) dominate llvmpipe
	# frames; free bake owners like perf_harness --skip-map-bake.
	# Same both labels, so before/after draws stay comparable.
	var bake_stack: Array = [g]
	while not bake_stack.is_empty():
		var n: Node = bake_stack.pop_back()
		for c in n.get_children():
			bake_stack.append(c)
		if n.get("_is_bake_owner") == true:
			n.queue_free()
			print("skip-map-bake: bake owner freed")
	await _frames(10)
	g._start_dive()
	g.dive_timer = 99.0
	await _frames(10)
	print("STATE ", g.game_state, " colliders=", g.colliders.size(),
		" chunks=", g.chunks.size())

	# --- FPS widget visible by default (small, F3 toggles) ---
	_check("fps_visible_default", g.fps_widget != null and g.fps_widget.visible,
		"visible=%s" % (g.fps_widget.visible if g.fps_widget else "null"))

	# --- character scale: measured AABB height vs 1.8 m / 2.3 m door ---
	g.player.position = Vector3(0, 0, 24)
	g.cam_yaw = 0.0
	g.cam_pitch = 0.30
	g.cam_distance = 7.5
	g.time_of_day = 0.42
	await _frames(8)
	var h := 0.0
	var stack: Array = [g.player_model]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for ch in n.get_children():
			stack.append(ch)
		if n is MeshInstance3D:
			var aabb: AABB = (n as MeshInstance3D).global_transform \
				* (n as MeshInstance3D).get_aabb()
			h = maxf(h, aabb.position.y + aabb.size.y - g.player.position.y)
	print("PLAYER_AABB_HEIGHT=", snappedf(h, 0.01),
		" model_scale=", g.player_model.scale)
	_check("player_height_sane", h > 1.55 and h < 2.15, "h=%.2f" % h)
	await _measure("town")
	await _shot("bladebound-priority-%s-town.jpg" % label)

	# --- camera never inside a collider / model ---
	# Back the player up to a town house wall, camera orbit pointing
	# straight into the wall: desired cam sits inside the house.
	var house_c := _nearest_collider(Vector3(-19, 0, 24), 0.4, 0.65)
	print("HOUSE_COLLIDER ", house_c)
	if not house_c.is_empty():
		var hc: Vector3 = house_c.pos
		g.player.position = hc + Vector3(0, 0, 2.6)
		g.cam_yaw = PI  # camera offset toward -Z, into the wall
		g.cam_pitch = 0.30
		g.cam_distance = 7.5
		g.cam_pos = Vector3.ZERO
		for i in 6:
			g._update_camera(0.016)
		var cam_off: Vector3 = g.camera.position - hc
		cam_off.y = 0
		var cam_to_player: float = g.camera.position.distance_to(
			g.player.position + Vector3(0, 1.55, 0))
		print("CAM house_off=", cam_off, " cam_dist_player=",
			snappedf(cam_to_player, 0.01), " model_vis=", g.player_model.visible)
		# Player stands at hc+2.6z; camera must stay on that side of
		# the wall (before fix it orbited 4.6 m past it, inside house).
		_check("camera_not_inside_house",
			cam_off.z > 0.0
				and cam_off.length() >= float(house_c.radius) + 0.15,
			"off=%s r=%.2f cam_y=%.2f" % [cam_off,
				float(house_c.radius), g.camera.position.y])
		_check("camera_not_inside_model",
			cam_to_player >= 2.2 or not g.player_model.visible,
			"dist=%.2f vis=%s" % [cam_to_player, g.player_model.visible])
	# Sky-look: pitch hard up shrinks orbit; model must hide or stay clear.
	g.player.position = Vector3(0, 0, 24)
	g.cam_yaw = 0.0
	g.cam_pitch = -1.0
	g.cam_distance = 7.5
	g.cam_pos = Vector3.ZERO
	for i in 6:
		g._update_camera(0.016)
	var sky_dist: float = g.camera.position.distance_to(
		g.player.position + Vector3(0, 1.55, 0))
	_check("skylook_camera_clear", sky_dist >= 2.2 or not g.player_model.visible,
		"dist=%.2f vis=%s" % [sky_dist, g.player_model.visible])
	g.cam_pitch = 0.30

	# --- movement proof: tree / house wall / prop ---
	# Isolated small collider (no neighbour within 3.5 m to slide around)
	var tree_c: Dictionary = {}
	var tree_best := 1e9
	for c in g.colliders:
		if float(c.radius) < 0.35 or float(c.radius) > 1.2:
			continue
		var isolated := true
		for o in g.colliders:
			if o != c and (o.pos as Vector3).distance_to(c.pos) < 3.5:
				isolated = false
				break
		if not isolated:
			continue
		var d: float = (c.pos as Vector3).distance_to(Vector3(2, 0, 44))
		if d < tree_best:
			tree_best = d
			tree_c = c
	print("TREE_COLLIDER ", tree_c)
	if not tree_c.is_empty():
		_walk_into(tree_c, "tree")
	if not house_c.is_empty():
		_walk_into(house_c, "house")
	var prop_c := _nearest_collider(Vector3(0, 0, 16), 0.8, 4.5)
	print("PROP_COLLIDER ", prop_c)
	if not prop_c.is_empty():
		_walk_into(prop_c, "prop")

	# --- forest day + dusk (white-grid evidence spots) ---
	g.player.position = Vector3(2, 0, 44)
	g.cam_yaw = 0.15
	g.cam_pitch = 0.30
	g.cam_distance = 7.5
	g.cam_pos = Vector3.ZERO
	g.time_of_day = 0.42
	await _frames(10)
	await _measure("forest-day")
	await _shot("bladebound-priority-%s-forest-day.jpg" % label)
	g.time_of_day = 17.67 / 24.0
	await _frames(10)
	print("SUN dusk energy=", g.sun_light.light_energy,
		" shadow=", g.sun_light.shadow_enabled,
		" bias=", g.sun_light.shadow_bias,
		" nbias=", g.sun_light.shadow_normal_bias,
		" blur=", g.sun_light.shadow_blur,
		" maxdist=", g.sun_light.directional_shadow_max_distance,
		" opacity=", g.sun_light.shadow_opacity)
	await _shot("bladebound-priority-%s-forest-dusk.jpg" % label)
	# Night sky (green-blob evidence): pitch up toward aurora/moon.
	g.time_of_day = 0.96
	# Green-blob scan: greenish emissive/albedo mesh instances in world
	var scan: Array = [g]
	var found := 0
	while not scan.is_empty() and found < 25:
		var n: Node = scan.pop_back()
		for ch in n.get_children():
			scan.append(ch)
		if n is MeshInstance3D and (n as MeshInstance3D).is_visible_in_tree():
			var mi := n as MeshInstance3D
			var mat := mi.material_override
			if mat == null and mi.mesh and mi.mesh.get_surface_count() > 0:
				mat = mi.mesh.surface_get_material(0)
			if mat is StandardMaterial3D:
				var sm := mat as StandardMaterial3D
				var col := sm.albedo_color
				if sm.emission_enabled:
					col = sm.emission
				if col.g > 0.75 and col.r < 0.55 and col.b < 0.75:
					print("GREENBLOB_CANDIDATE ", mi.get_path(),
						" pos=", mi.global_position,
						" scale=", mi.global_transform.basis.get_scale(),
						" col=", col, " emission=", sm.emission_enabled)
					found += 1
	g.cam_pitch = -0.55
	g.cam_pos = Vector3.ZERO
	await _frames(10)
	await _shot("bladebound-priority-%s-night-sky.jpg" % label)
	g.cam_pitch = 0.30

	print("PRIORITY_TEST_DONE label=", label, " failures=", failures)
	get_tree().quit(1 if failures > 0 else 0)
