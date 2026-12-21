extends Node3D
## GrassChunks — the "grass trick": instanced grass ONLY near the player.
##
## Before: two whole-island MultiMeshes (3,200 kit tufts + 3,400
## SimpleGrass textured tufts) drawn every frame wherever the camera
## looked — one giant AABB, so frustum culling never fired and all
## ~6,600 instances / ~33k tris were vertex-processed always, even
## behind the camera or 80 m away as sub-pixel shimmer.
##
## Now: the same placements are bucketed into 32 m chunks, one
## MultiMesh per chunk per grass type, each with a tight custom_aabb
## so the engine frustum-culls chunks off-screen/behind the camera.
## A throttled ring update (6-7 Hz, only when the focus moved or a
## transition is running) sets MultiMesh.visible_instance_count by
## distance to the player: full density near, sparse mid, a whisper
## far, zero beyond ~78 m where the colour-matched green ground
## texture carries the meadow on its own. Instances are shuffled
## inside each chunk, so any visible prefix is a uniform thinning,
## never a bald half-chunk. Density is a smooth function of distance
## and counts ease toward their target over ~0.5 s, and the kit
## shader shrinks + fades tufts toward the ground colour with
## distance — together these hide pop-in: grass sprinkles/grows in
## at the ring edge instead of snapping.
##
## Cost: a few extra draw calls for visible chunks (each is tiny),
## in exchange for most grass primitives never being submitted.
## No per-frame allocation, no lambdas, no threads.

const WV = preload("res://scripts/world_visuals.gd")
const EXT = preload("res://scripts/external_assets.gd")
const SA = preload("res://scripts/slope_aspect.gd")

const CHUNK := 32.0  # 32 m: ~28 chunks/type; 24 m cost +15 draws
## Density rings (distance from player to nearest chunk edge):
## full to NEAR, MID_FRAC at MID, FAR_FRAC at FAR, zero at CUTOFF.
const RING_NEAR := 26.0
const RING_MID := 42.0
const RING_FAR := 58.0
const RING_CUTOFF := 78.0
const MID_FRAC := 0.38
const FAR_FRAC := 0.14
const TICK := 0.15  # ring-update period (s)

var _chunks: Array = []  # {node,total,centre,rect,current,target}
var _placed_kit := 0
var _placed_textured := 0
var _focus_fn := Callable()
var _timer := 0.0
var _last_focus := Vector3(1e9, 0, 1e9)
var _transitioning := false
var density_scale := 1.0  # AutoQuality grass_density multiplier
var _pending: Array = []  # deferred build args (singleton race)


## Smooth density falloff: 1 near -> MID_FRAC -> FAR_FRAC -> 0.
func density_for_distance(d: float) -> float:
	if d <= RING_NEAR:
		return 1.0
	if d >= RING_CUTOFF:
		return 0.0
	if d < RING_MID:
		var t := smoothstep(RING_NEAR, RING_MID, d)
		return lerpf(1.0, MID_FRAC, t)
	if d < RING_FAR:
		var t2 := smoothstep(RING_MID, RING_FAR, d)
		return lerpf(MID_FRAC, FAR_FRAC, t2)
	var t3 := smoothstep(RING_FAR, RING_CUTOFF, d)
	return lerpf(FAR_FRAC, 0.0, t3)


## Build all chunks. height_fn(x,z)->y, focus_fn()->Vector3 (player).
func build(centre: Vector3, radius: float, kit_count: int,
		textured_count: int, seed_v: int, avoid: Array,
		height_fn: Callable, focus_fn: Callable) -> void:
	# SimpleGrass nodes look up /root/SimpleGrass in _ready; if the
	# singleton had to be deferred (build during scene setup), defer
	# the whole build one frame so it lands first. In game this runs
	# from deferred world streaming and never defers.
	EXT.ensure_grass_runtime(get_tree())
	if get_tree().root.get_node_or_null("SimpleGrass") == null:
		_pending = [centre, radius, kit_count, textured_count, seed_v,
			avoid, height_fn, focus_fn]
		call_deferred("_build_pending")
		return
	_focus_fn = focus_fn
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	# Kit tufts: patchy meadow clumping (same recipe as the old
	# whole-island WV.grass_field, so the look is unchanged near).
	var kit: Array = []  # [pos, rot, scale, colour]
	var patches: Array = []
	for i in 26:
		patches.append(_disc_point(rng, centre, radius - 3.0))
	var attempts := 0
	while kit.size() < kit_count and attempts < kit_count * 3:
		attempts += 1
		var pos := _disc_point(rng, centre, radius - 3.0)
		if _avoided(pos, avoid):
			continue
		var nearest := 1e18
		for p in patches:
			nearest = minf(nearest, pos.distance_squared_to(p))
		if rng.randf() > clampf(
				1.15 - sqrt(nearest) / (radius * 0.42), 0.12, 1.0):
			continue
		# Slope aspect: full density + larger/lusher on shaded
		# north faces, thinned + smaller/straw on baked south faces.
		var lush := SA.lushness_at(height_fn, pos.x, pos.z)
		if rng.randf() > SA.keep_probability(lush):
			continue
		pos.y = _ground_y(height_fn, pos)
		var s := rng.randf_range(0.55, 1.45) * SA.scale_factor(lush, 0.30)
		var v := rng.randf_range(0.72, 1.14)
		var warm := rng.randf_range(-0.08, 0.16)
		kit.append([pos, rng.randf() * TAU,
			Vector3(s, s * rng.randf_range(0.65, 1.25), s),
			SA.tint(Color(v * (0.94 + warm), v,
				v * (0.84 - warm * 0.4)), lush)])
	# Textured tufts: uniform softer layer (old textured_grass_field
	# recipe, radius a touch smaller than the kit layer).
	var tex: Array = []
	attempts = 0
	while tex.size() < textured_count \
			and attempts < textured_count * 3 + 40:
		attempts += 1
		var pos2 := _disc_point(rng, centre, radius - 8.0)
		if _avoided(pos2, avoid):
			continue
		var lush2 := SA.lushness_at(height_fn, pos2.x, pos2.z)
		if rng.randf() > SA.keep_probability(lush2):
			continue
		pos2.y = _ground_y(height_fn, pos2)
		var s2 := rng.randf_range(0.7, 1.25) * SA.scale_factor(lush2, 0.30)
		tex.append([pos2, rng.randf() * TAU, Vector3(s2, s2, s2),
			Color.WHITE])
	_placed_kit = kit.size()
	_placed_textured = tex.size()
	_bucket(kit, true, rng)
	_bucket(tex, false, rng)
	refresh(true)  # snap: no sprinkle-in on first load / respawn


func _build_pending() -> void:
	if _pending.is_empty():
		return
	var a := _pending
	_pending = []
	build(a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7])


func stats() -> Dictionary:
	var visible_count := 0
	var visible_chunks := 0
	for c in _chunks:
		visible_count += int(c.current)
		if int(c.current) > 0:
			visible_chunks += 1
	return {
		"chunks": _chunks.size(),
		"visible_chunks": visible_chunks,
		"placed_kit": _placed_kit,
		"placed_textured": _placed_textured,
		"placed_total": _placed_kit + _placed_textured,
		"visible_instances": visible_count,
	}


func _process(delta: float) -> void:
	_timer += delta
	if _timer < TICK:
		return
	_timer = 0.0
	var focus := _focus()
	if _transitioning or focus.distance_squared_to(_last_focus) > 2.25:
		refresh(false)


## AutoQuality grass_density: uniform thinning multiplier on ring
## targets (instances are shuffled per chunk, so a prefix thins evenly).
func set_density_scale(v: float) -> void:
	density_scale = clampf(v, 0.0, 1.5)
	if not _chunks.is_empty():
		refresh(true)


## Recompute ring targets; snap=true applies instantly (build,
## teleport/respawn), otherwise counts ease toward target so tufts
## sprinkle in/out over ~0.5 s instead of popping.
func refresh(snap: bool) -> void:
	var focus := _focus()
	_last_focus = focus
	_transitioning = false
	for c in _chunks:
		var rect: Rect2 = c.rect
		var dx := maxf(maxf(rect.position.x - focus.x,
			focus.x - rect.end.x), 0.0)
		var dz := maxf(maxf(rect.position.y - focus.z,
			focus.z - rect.end.y), 0.0)
		# Closest-edge distance + span bias: a 32 m chunk whose near
		# edge is at ring distance extends well past it, so thin a
		# little earlier than the raw edge distance suggests.
		var d := sqrt(dx * dx + dz * dz) + CHUNK * 0.18
		var target := int(round(float(c.total)
			* density_for_distance(d) * density_scale))
		c.target = target
		if snap:
			c.current = target
		elif int(c.current) != target:
			var step := maxi(6, int(float(c.total) * 0.3))
			c.current = move_toward(int(c.current), target, step)
			if int(c.current) != target:
				_transitioning = true
		var node: MultiMeshInstance3D = c.node
		node.visible = int(c.current) > 0
		if node.multimesh:
			node.multimesh.visible_instance_count = int(c.current)


func _focus() -> Vector3:
	if _focus_fn.is_valid():
		var v: Variant = _focus_fn.call()
		if v is Vector3:
			return v
	var cam := get_viewport().get_camera_3d()
	return cam.global_position if cam else Vector3.ZERO


func _bucket(items: Array, is_kit: bool,
		rng: RandomNumberGenerator) -> void:
	var by_chunk := {}
	for it in items:
		var pos: Vector3 = it[0]
		var key := Vector2i(floori(pos.x / CHUNK), floori(pos.z / CHUNK))
		if not by_chunk.has(key):
			by_chunk[key] = []
		by_chunk[key].append(it)
	for key in by_chunk:
		var list: Array = by_chunk[key]
		# Shuffle: any visible prefix = uniform thinning of the chunk.
		for i in range(list.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp: Variant = list[i]
			list[i] = list[j]
			list[j] = tmp
		_make_chunk(key, list, is_kit)


func _make_chunk(key: Vector2i, list: Array, is_kit: bool) -> void:
	var centre := Vector3((float(key.x) + 0.5) * CHUNK, 0,
		(float(key.y) + 0.5) * CHUNK)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	if is_kit:
		mm.use_colors = true
		mm.mesh = WV.tuft_mesh()
	else:
		mm.mesh = EXT.grass_tuft_mesh()
	mm.instance_count = list.size()
	var min_y := 1e9
	var max_y := -1e9
	for i in list.size():
		var pos: Vector3 = list[i][0]
		min_y = minf(min_y, pos.y)
		max_y = maxf(max_y, pos.y)
		var basis := Basis(Vector3.UP, float(list[i][1])) \
			.scaled(list[i][2])
		mm.set_instance_transform(i,
			Transform3D(basis, pos - centre))
		if is_kit:
			mm.set_instance_color(i, list[i][3])
	var node: MultiMeshInstance3D
	if is_kit:
		node = MultiMeshInstance3D.new()
	else:
		node = EXT.textured_grass_node(self)
	node.name = ("GrassKit_%d_%d" if is_kit else "GrassTex_%d_%d") \
		% [key.x, key.y]
	node.position = centre
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Tight AABB = the frustum-culling win. Height spans the chunk's
	# terrain so tufts never clip out on a slope.
	node.custom_aabb = AABB(
		Vector3(-CHUNK * 0.5 - 1.0, min_y - 0.5, -CHUNK * 0.5 - 1.0),
		Vector3(CHUNK + 2.0, max_y - min_y + 2.0, CHUNK + 2.0))
	add_child(node)
	_chunks.append({
		"node": node, "total": list.size(), "centre": centre,
		"rect": Rect2(centre.x - CHUNK * 0.5, centre.z - CHUNK * 0.5,
			CHUNK, CHUNK),
		"current": list.size(), "target": list.size(),
	})


func _disc_point(rng: RandomNumberGenerator, centre: Vector3,
		radius: float) -> Vector3:
	var ang := rng.randf() * TAU
	var r := radius * sqrt(rng.randf())
	return centre + Vector3(cos(ang) * r, 0, sin(ang) * r)


func _avoided(pos: Vector3, avoid: Array) -> bool:
	for a in avoid:
		if a is Rect2:
			if (a as Rect2).has_point(Vector2(pos.x, pos.z)):
				return true
		elif a is Dictionary:
			var c: Vector3 = a.get("pos", Vector3.ZERO)
			var r: float = a.get("radius", 4.0)
			if Vector2(pos.x - c.x, pos.z - c.z).length() < r:
				return true
	return false


func _ground_y(height_fn: Callable, pos: Vector3) -> float:
	if height_fn.is_valid():
		return float(height_fn.call(pos.x, pos.z))
	return pos.y
