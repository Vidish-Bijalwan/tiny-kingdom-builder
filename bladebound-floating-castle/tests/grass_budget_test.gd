extends Node
## Environment slice 2: one grass system, one tuft budget.
## Builds GrassChunks headless with a flat height fn and checks the
## budget clamp, single-system placement, avoid-rect exclusion,
## ring density, and palette-locked albedo.
## godot --headless --path . res://tests/grass_budget_test.tscn
const GrassChunks = preload("res://scripts/grass_chunks.gd")

var passes := 0
var fails: Array[String] = []


func check(n: String, ok: bool) -> void:
	if ok:
		passes += 1
		print("PASS: ", n)
	else:
		fails.append(n)
		print("FAIL: ", n)


func _flat_height(_x: float, _z: float) -> float:
	return 0.0


func _origin() -> Vector3:
	return Vector3.ZERO


func _ready() -> void:
	# Budget constant is the documented UHD ceiling (docs/ASSETS.md
	# combined tufts ≲7,000; placed count stays at today's 6,600).
	check("budget is 6600", GrassChunks.MAX_TUFTS == 6600)
	check("budget under doc ceiling", GrassChunks.MAX_TUFTS <= 7000)
	check("clamp over-budget request",
		GrassChunks.budget_total(3200, 3400) == 6600)
	check("clamp huge request",
		GrassChunks.budget_total(9000, 9000) == GrassChunks.MAX_TUFTS)
	check("clamp negative request",
		GrassChunks.budget_total(-5, -1) == 0)
	check("under-budget request kept",
		GrassChunks.budget_total(100, 200) == 300)

	# Palette: green-dominant, muted (saturation budget), not black.
	for pair in [["verdant", GrassChunks.GRASS_ALBEDO_VERDANT],
			["amber", GrassChunks.GRASS_ALBEDO_AMBER],
			["frost", GrassChunks.GRASS_ALBEDO_FROST]]:
		var c: Color = pair[1]
		var spread := maxf(c.r, maxf(c.g, c.b)) \
			- minf(c.r, minf(c.g, c.b))
		check(pair[0] + " albedo muted", spread <= 0.32)
		check(pair[0] + " albedo readable",
			c.g > 0.35 and c.g < 0.75)
	check("verdant green-dominant",
		GrassChunks.GRASS_ALBEDO_VERDANT.g
			> GrassChunks.GRASS_ALBEDO_VERDANT.r
		and GrassChunks.GRASS_ALBEDO_VERDANT.g
			> GrassChunks.GRASS_ALBEDO_VERDANT.b)
	check("amber dry (red >= green)",
		GrassChunks.GRASS_ALBEDO_AMBER.r
			>= GrassChunks.GRASS_ALBEDO_AMBER.g)

	# Build the real island field: main.gd's exact request + avoid.
	var gc = GrassChunks.new()
	add_child(gc)
	var avoid: Array = [Rect2(-3.4, -80, 6.8, 130),
		{"pos": Vector3(0, 0, 16), "radius": 9.0}]
	gc.build(Vector3.ZERO, 85.0, 3200, 3400, 7, avoid,
		Callable(self, "_flat_height"), Callable(self, "_origin"))
	# Build may defer one frame for the SimpleGrass singleton.
	await get_tree().process_frame
	await get_tree().process_frame
	var s: Dictionary = gc.stats()
	print("STATS: ", s)
	check("placed within budget",
		int(s.placed_total) <= GrassChunks.MAX_TUFTS)
	check("placed near budget (field still lush)",
		int(s.placed_total) >= 5500)
	check("single system: no kit tufts", int(s.placed_kit) == 0)
	check("all tufts textured",
		int(s.placed_textured) == int(s.placed_total))
	check("one chunk layer (draws halved)",
		int(s.chunks) <= 32)
	check("placed tris within budget",
		int(s.placed_tris) <= GrassChunks.MAX_TUFTS * 4)

	# No tuft inside the path rect or plaza disc.
	var bad := 0
	var total := 0
	for child in gc.get_children():
		var node := child as MultiMeshInstance3D
		if node == null or node.multimesh == null:
			continue
		for i in node.multimesh.instance_count:
			total += 1
			var p: Vector3 = node.position \
				+ node.multimesh.get_instance_transform(i).origin
			if Rect2(-3.4, -80, 6.8, 130).has_point(Vector2(p.x, p.z)):
				bad += 1
			if Vector2(p.x, p.z - 16.0).length() < 9.0:
				bad += 1
	print("instances scanned: ", total, " in avoid zones: ", bad)
	check("no grass through path/plaza", bad == 0)
	check("scanned == placed", total == int(s.placed_total))

	# Ring density: full near, zero past cutoff, monotone.
	check("ring full near", gc.density_for_distance(10.0) == 1.0)
	check("ring zero past cutoff",
		gc.density_for_distance(90.0) == 0.0)
	var mono := true
	var prev := 1.1
	for d in range(0, 100, 5):
		var v: float = gc.density_for_distance(float(d))
		if v > prev + 0.001:
			mono = false
		prev = v
	check("ring density monotone", mono)

	# Over-budget build request is clamped, not honoured.
	var gc2 = GrassChunks.new()
	add_child(gc2)
	gc2.build(Vector3.ZERO, 85.0, 9000, 9000, 7, avoid,
		Callable(self, "_flat_height"), Callable(self, "_origin"))
	await get_tree().process_frame
	await get_tree().process_frame
	var s2: Dictionary = gc2.stats()
	print("STATS over-budget: ", s2)
	check("over-budget build clamped",
		int(s2.placed_total) <= GrassChunks.MAX_TUFTS)

	print("grass_budget_test: %d passed, %d failed"
		% [passes, fails.size()])
	get_tree().quit(0 if fails.is_empty() else 1)
