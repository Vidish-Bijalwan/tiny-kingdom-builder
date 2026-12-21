extends Node3D
## GrassChunks — ONE grass system, ONE tuft budget, near the player.
##
## Environment slice 2 (asset audit E3): the island used to run two
## tuft systems at once — 3,200 shader "kit" tufts (crossed quads,
## 6 tris, patchy placement, instance colours) plus 3,400
## SimpleGrassTextured tufts (textured crossed quads, 4 tris, uniform
## placement, fixed bright albedo) — 6,600 placed, 64 chunk draws,
## ~32.8k tris, two looks fighting in the same meadow and no single
## place enforcing the documented combined budget (docs/ASSETS.md:
## combined tufts <=7,000 on UHD).
##
## Now: textured tufts are the only system. They keep the kit
## layer's better placement recipe (patchy clumping + slope-aspect
## lushness) and the textured layer's softer alpha-blade look, wind
## sway and distance shrink. Same placed count, half the chunk
## draws (one layer), ~26.4k tris. The kit shader tufts remain in
## world_visuals for terrain ground detail; they no longer scatter
## as a second meadow layer.
##
## Budget: MAX_TUFTS is the single cap. build() takes the legacy
## (kit_count, textured_count) request so main.gd is unchanged, but
## only their sum matters and it is clamped to MAX_TUFTS — no caller
## can exceed the budget by asking twice. AutoQuality density_scale
## still thins visible instances below the cap.
##
## Colour: palette-locked albedo per floor (GRASS_ALBEDO_*), muted
## to the saturation budget so grass never competes with sword
## skills; per-chunk value variation +/-5% breaks up the flat tint
## the old fixed (0.55, 0.72, 0.42) albedo gave every tuft.
##
## Placement is bucketed into 32 m chunks, one MultiMesh per chunk
## with a tight custom_aabb for frustum culling. A throttled ring
## update (6-7 Hz) sets visible_instance_count by distance: full
## near, sparse mid, a whisper far, zero beyond ~78 m where the
## colour-matched ground texture carries the meadow. Instances are
## shuffled per chunk, so any visible prefix is uniform thinning;
## counts ease toward target and the shader shrinks tufts with
## distance, hiding pop-in.
##
## No per-frame allocation, no lambdas, no threads.

const EXT = preload("res://scripts/external_assets.gd")
const SA = preload("res://scripts/slope_aspect.gd")

const CHUNK := 32.0  # 32 m: ~32 chunks island-wide, one layer
## Density rings (distance from player to nearest chunk edge):
## full to NEAR, MID_FRAC at MID, FAR_FRAC at FAR, zero at CUTOFF.
const RING_NEAR := 26.0
const RING_MID := 42.0
const RING_FAR := 58.0
const RING_CUTOFF := 78.0
const MID_FRAC := 0.38
const FAR_FRAC := 0.14
const TICK := 0.15  # ring-update period (s)

## The single tuft budget (placed instances, whole island).
## 6,600 = today's placed count, under the docs/ASSETS.md UHD
## ceiling of <=7,000 combined tufts.
const MAX_TUFTS := 6600
const TUFT_TRIS := 4  # textured crossed quad: 2 quads
## Palette-locked grass albedo per floor identity (docs/PALETTE.md
## saturation budget: environment muted). Verdant replaces the old
## fixed (0.55, 0.72, 0.42), which read brighter than the ground
## texture it sits on; Amber is dry straw, Frost pale sparse.
const GRASS_ALBEDO_VERDANT := Color(0.46, 0.62, 0.36)
const GRASS_ALBEDO_AMBER := Color(0.62, 0.54, 0.30)
const GRASS_ALBEDO_FROST := Color(0.52, 0.62, 0.56)


## Legacy two-count request -> one clamped budget total.
static func budget_total(kit_count: int, textured_count: int) -> int:
	return clampi(kit_count + textured_count, 0, MAX_TUFTS)

var _chunks: Array = []  # {node,total,centre,rect,current,target}
var _placed := 0
var _albedo := GRASS_ALBEDO_VERDANT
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
## kit_count/textured_count are the legacy two-system request; only
## their sum is used, clamped to MAX_TUFTS (see header). albedo
## picks the floor identity (GRASS_ALBEDO_*).
func build(centre: Vector3, radius: float, kit_count: int,
		textured_count: int, seed_v: int, avoid: Array,
		height_fn: Callable, focus_fn: Callable,
		albedo := GRASS_ALBEDO_VERDANT) -> void:
	# SimpleGrass nodes look up /root/SimpleGrass in _ready; if the
	# singleton had to be deferred (build during scene setup), defer
	# the whole build one frame so it lands first. In game this runs
	# from deferred world streaming and never defers.
	EXT.ensure_grass_runtime(get_tree())
	if get_tree().root.get_node_or_null("SimpleGrass") == null:
		_pending = [centre, radius, kit_count, textured_count, seed_v,
			avoid, height_fn, focus_fn, albedo]
		call_deferred("_build_pending")
		return
	_focus_fn = focus_fn
	_albedo = albedo
	var total := budget_total(kit_count, textured_count)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	# One placement recipe: patchy meadow clumping (the old kit
	# layer's recipe — the uniform textured scatter read as evenly
	# sprinkled) + slope aspect: full density, larger/lusher on
	# shaded north faces; thinned, smaller/straw on baked south.
	var items: Array = []  # [pos, rot, scale]
	var patches: Array = []
	for i in 26:
		patches.append(_disc_point(rng, centre, radius - 3.0))
	var attempts := 0
	while items.size() < total and attempts < total * 4 + 40:
		attempts += 1
		var pos := _disc_point(rng, centre, radius - 3.0)
		if _avoided(pos, avoid):
			continue
		var nearest := 1e18
		for q in patches:
			nearest = minf(nearest, pos.distance_squared_to(q))
		if rng.randf() > clampf(
				1.15 - sqrt(nearest) / (radius * 0.42), 0.12, 1.0):
			continue
		var lush := SA.lushness_at(height_fn, pos.x, pos.z)
		if rng.randf() > SA.keep_probability(lush):
			continue
		pos.y = _ground_y(height_fn, pos)
		var sc := rng.randf_range(0.7, 1.35) \
			* SA.scale_factor(lush, 0.30)
		items.append([pos, rng.randf() * TAU,
			Vector3(sc, sc * rng.randf_range(0.8, 1.2), sc)])
	_placed = items.size()
	_bucket(items, rng)
	refresh(true)  # snap: no sprinkle-in on first load / respawn


func _build_pending() -> void:
	if _pending.is_empty():
		return
	var a := _pending
	_pending = []
	build(a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8])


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
		"placed_kit": 0,  # retired layer; key kept for old callers
		"placed_textured": _placed,
		"placed_total": _placed,
		"placed_tris": _placed * TUFT_TRIS,
		"budget": MAX_TUFTS,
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


func _bucket(items: Array, rng: RandomNumberGenerator) -> void:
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
		_make_chunk(key, list)


func _make_chunk(key: Vector2i, list: Array) -> void:
	var centre := Vector3((float(key.x) + 0.5) * CHUNK, 0,
		(float(key.y) + 0.5) * CHUNK)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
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
	# Per-chunk albedo variation (+/-5% value, slight warm/cool
	# shift, deterministic by chunk key): the addon shader has no
	# instance colour, and one flat tint for the whole island read
	# as a single plastic sheet. Material is duplicated per node
	# by the addon, so chunks tint independently.
	var h := float(posmod(key.x * 73856093 ^ key.y * 19349663, 1000)) \
		/ 1000.0
	var v := 0.95 + h * 0.10
	var tint := Color(_albedo.r * v * (0.98 + h * 0.04),
		_albedo.g * v, _albedo.b * v * (1.02 - h * 0.04))
	var node: MultiMeshInstance3D = EXT.textured_grass_node(self, tint)
	node.name = "GrassTex_%d_%d" % [key.x, key.y]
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
