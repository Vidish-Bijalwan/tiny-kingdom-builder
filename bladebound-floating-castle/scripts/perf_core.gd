class_name BBPerf
extends RefCounted
## B3 optimization core: Minecraft-style streaming/perf primitives that
## main.gd / world_visuals.gd / save_system.gd share. Everything here is
## allocation-conscious and unit-testable without booting the world
## (tests/chunk_stream_test.gd). See docs/OPTIMIZATION.md for the
## technique-by-technique mapping.
##
## Threading contract: pure-data helpers (packet encode, scatter pack,
## save compression in save_system.gd) are WorkerThreadPool-safe.
## Scene-tree walks (audit_aabbs) and anything touching RenderingServer
## resources or Terrain's shared height cache stay on the main thread;
## chunk generation is time-sliced there instead (FrameBudget).

# ---------------------------------------------------------------- settings --
## Render distance (chunks, visual only) is deliberately separate from
## simulation distance (metres, entity ticking) like Minecraft's
## render-distance vs simulation-distance. Defaults match the pre-B3
## behaviour closely: 3-chunk radius, ~75 m full entity sim.
const SETTINGS_PATH := "user://perf.cfg"
const DEFAULTS := {
	"render_chunks": 3,       # 2..5, circular load, +1 sleep ring
	"sim_distance": 75.0,     # metres: full-rate entity tick inside
	"leaves_fast": false,     # true = opaque leaf cards (Minecraft Fast)
	"particle_density": 1.0,  # 0..1 multiplier on weather/ambient FX
}

static func load_settings(path: String = SETTINGS_PATH) -> Dictionary:
	var out := DEFAULTS.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		for key in DEFAULTS:
			out[key] = cfg.get_value("perf", key, DEFAULTS[key])
	return sanitize_settings(out)

static func save_settings(settings: Dictionary,
		path: String = SETTINGS_PATH) -> int:
	var clean := sanitize_settings(settings)
	var cfg := ConfigFile.new()
	for key in clean:
		cfg.set_value("perf", key, clean[key])
	return cfg.save(path)

static func sanitize_settings(s: Dictionary) -> Dictionary:
	return {
		"render_chunks": clampi(int(s.get("render_chunks", 3)), 2, 5),
		"sim_distance": clampf(float(s.get("sim_distance", 75.0)), 35.0, 140.0),
		"leaves_fast": bool(s.get("leaves_fast", false)),
		"particle_density": clampf(
			float(s.get("particle_density", 1.0)), 0.0, 1.0),
	}

# ------------------------------------------------------------- chunk rings --
## Circular (not square) chunk membership: corners of a 7x7 square sit
## ~170 m away, past fog/shadow range, yet cost full scatter draws.
## Ring 0..render = loaded, render+1 = sleep ring (terrain silhouette
## only, scatter/detail hidden, no LOD rebuilds), beyond = unload.
static func chunk_ring(coord: Vector2i, centre: Vector2i) -> int:
	var d := Vector2(coord - centre).length()
	return int(floor(d + 0.5))

static func chunk_wanted(coord: Vector2i, centre: Vector2i,
		render_chunks: int) -> bool:
	return Vector2(coord - centre).length() <= float(render_chunks) + 0.51

static func chunk_sleeping(coord: Vector2i, centre: Vector2i,
		render_chunks: int) -> bool:
	var d := Vector2(coord - centre).length()
	return d > float(render_chunks) + 0.51 \
		and d <= float(render_chunks) + 1.51

## LOD ring from chunk distance: 0 near (full scatter+detail),
## 1 mid (trees/rocks, half detail), 2 far/sleep (terrain+canopy only).
static func lod_for_ring(ring: int) -> int:
	return 0 if ring <= 1 else (1 if ring == 2 else 2)

## Scatter draw budget per LOD: which MultiMesh layers a chunk builds.
## Far chunks keep trunk+canopy silhouettes; tufts/flowers/rocks are
## subpixel there and were 3 of 8 draws per far chunk.
static func scatter_layers(lod: int) -> Dictionary:
	match lod:
		0:
			return {"trunk": true, "canopy": true, "rock": true,
				"tuft": true, "flower": true, "detail": true}
		1:
			# Ring-2 chunks sit 80-113 m out: rocks there are a few
			# pixels and detail is range-culled anyway, so only the
			# tree silhouette layers earn their draws.
			return {"trunk": true, "canopy": true, "rock": false,
				"tuft": false, "flower": false, "detail": true}
		_:
			return {"trunk": true, "canopy": true, "rock": false,
				"tuft": false, "flower": false, "detail": false}

## Visibility range (m) per scatter layer, from chunk centre. Godot
## culls the whole MultiMesh past this; custom_aabb (chunk box) gives
## frustum culling inside it.
static func scatter_vis_range(layer: String) -> float:
	match layer:
		"tuft", "flower":
			return 50.0
		"rock":
			return 82.0
		"trunk":
			# Perf round 3: render_chunks=3 loads chunk centres to
			# ~140 m; 158/172 kept far-ring trunk/canopy MultiMeshes
			# drawing from town for silhouette past the chunk edge.
			return 112.0
		"canopy":
			return 118.0
		_:
			return 0.0

# --------------------------------------------------------- entity throttling --
## Minecraft entity-activation-range analogue. Returns tick interval in
## seconds: 0 = every frame, INF = asleep (no tick at all).
static func tick_interval(dist: float, sim_distance: float,
		important: bool = false) -> float:
	if important:
		return 0.0  # boss / aggro / companion / duel: never throttled
	if dist <= sim_distance * 0.55:
		return 0.0
	if dist <= sim_distance:
		return 0.1          # 10 Hz
	if dist <= sim_distance * 1.8:
		return 0.25         # 4 Hz, scaled delta keeps motion honest
	if dist <= sim_distance * 3.0:
		return 1.0          # 1 Hz coarse (timers/schedules only)
	return INF              # asleep: frozen until player returns

## Accumulate delta on the entity dict; returns the scaled delta to tick
## with this frame, or 0.0 to skip. Phase is staggered by a caller seed
## (instance id) so a whole village does not tick on the same frame.
static func throttle_delta(entity: Dictionary, delta: float,
		dist: float, sim_distance: float, important: bool = false) -> float:
	var interval := tick_interval(dist, sim_distance, important)
	if interval == INF:
		entity["_tick_acc"] = 0.0
		return 0.0
	if interval <= 0.0:
		entity["_tick_acc"] = 0.0
		return delta
	var acc := float(entity.get("_tick_acc", -1.0))
	if acc < 0.0:
		# First sight: random-ish phase from node id, no RNG call.
		var seed_v := 0
		var node: Variant = entity.get("node")
		if node is Node:
			seed_v = (node as Node).get_instance_id()
		acc = float(seed_v % 97) / 97.0 * interval
	acc += delta
	if acc < interval:
		entity["_tick_acc"] = acc
		return 0.0
	entity["_tick_acc"] = 0.0
	return acc  # scaled: movement/timers advance by the full gap

# --------------------------------------------------------------- spatial hash --
## Uniform grid hash for static colliders / entity neighbour queries.
## Replaces O(n) scans of every authored collider per collision resolve
## and O(n^2) enemy separation. Queries write into a caller-owned array
## (cleared, capacity kept) so hot loops do not allocate.
class SpatialHash:
	extends RefCounted
	var cell_size := 20.0
	var _cells := {}  # Vector2i -> Array of entries (Dictionary)
	var count := 0

	func _init(p_cell_size: float = 20.0) -> void:
		cell_size = maxf(p_cell_size, 1.0)

	func clear() -> void:
		_cells.clear()
		count = 0

	func _cell(pos: Vector3) -> Vector2i:
		return Vector2i(floori(pos.x / cell_size),
			floori(pos.z / cell_size))

	## Entry must be a Dictionary with a Vector3 "pos".
	func insert(entry: Dictionary) -> void:
		var c := _cell(entry.pos)
		var bucket: Array = _cells.get(c, [])
		if bucket.is_empty():
			_cells[c] = bucket
		bucket.append(entry)
		count += 1

	func build(entries: Array) -> void:
		clear()
		for e in entries:
			if e is Dictionary and e.get("pos") is Vector3:
				insert(e)

	## Append entries within radius (XZ) of pos into `out`.
	func query_radius(pos: Vector3, radius: float, out: Array) -> Array:
		var r2 := radius * radius
		var span := int(ceil(radius / cell_size))
		var centre := _cell(pos)
		for dx in range(-span, span + 1):
			for dz in range(-span, span + 1):
				var bucket: Array = _cells.get(
					centre + Vector2i(dx, dz), [])
				for e in bucket:
					var p: Vector3 = e.pos
					var ddx := p.x - pos.x
					var ddz := p.z - pos.z
					if ddx * ddx + ddz * ddz <= r2:
						out.append(e)
		return out

# ------------------------------------------------------------ random ticking --
## Minecraft random-tick analogue: instead of updating every ambient
## system every frame, sample a fixed budget of loaded chunks per tick
## (deterministic RNG so tests/replays agree) for growth/ambient rolls.
static func random_tick_sample(coords: Array, budget: int,
		rng: RandomNumberGenerator) -> Array:
	if coords.is_empty() or budget <= 0:
		return []
	var out: Array = []
	var n := mini(budget, coords.size())
	var seen := {}
	var guard := 0
	while out.size() < n and guard < n * 8:
		guard += 1
		var idx := rng.randi_range(0, coords.size() - 1)
		if seen.has(idx):
			continue
		seen[idx] = true
		out.append(coords[idx])
	return out

# --------------------------------------------------------- compact scatter --
## Scatter instances as 5 floats (x,y,z,rot_y,scale) in one
## PackedFloat32Array instead of an Array of Transform3D/Dictionaries:
## 20 bytes/instance, cache-friendly, WorkerThreadPool-safe to build.
const SCATTER_STRIDE := 5

static func pack_scatter(items: Array) -> PackedFloat32Array:
	# items: Array of [Vector3 pos, float rot_y, float scale]
	var out := PackedFloat32Array()
	out.resize(items.size() * SCATTER_STRIDE)
	for i in items.size():
		var it: Array = items[i]
		var p: Vector3 = it[0]
		var o := i * SCATTER_STRIDE
		out[o] = p.x
		out[o + 1] = p.y
		out[o + 2] = p.z
		out[o + 3] = float(it[1])
		out[o + 4] = float(it[2])
	return out

static func scatter_transform(packed: PackedFloat32Array, i: int,
		y_scale: float = 1.0) -> Transform3D:
	var o := i * SCATTER_STRIDE
	var s := packed[o + 4]
	return Transform3D(
		Basis(Vector3.UP, packed[o + 3]).scaled(Vector3(s, s * y_scale, s)),
		Vector3(packed[o], packed[o + 1], packed[o + 2]))

static func scatter_count(packed: PackedFloat32Array) -> int:
	return packed.size() / SCATTER_STRIDE

# -------------------------------------------------------------- frame budget --
## Time-sliced generation budget: track EMA cost of chunk builds and
## refuse new work when the frame is already spent, so streaming never
## stacks a chunk build + LOD rebuild + batcher merge into one hitch.
class FrameBudget:
	extends RefCounted
	var budget_ms := 3.0
	var ema_ms := 2.0
	var _spent_ms := 0.0
	var builds := 0
	var deferred := 0

	func begin_frame() -> void:
		_spent_ms = 0.0

	func can_afford() -> bool:
		# Always allow one build if nothing ran yet this frame, even if
		# EMA says it is expensive: progress beats perfect pacing, but
		# never two expensive builds back to back.
		if _spent_ms <= 0.0:
			return true
		return _spent_ms + ema_ms <= budget_ms

	func record(cost_ms: float) -> void:
		_spent_ms += cost_ms
		builds += 1
		ema_ms = lerpf(ema_ms, clampf(cost_ms, 0.05, 50.0), 0.25)

	func note_deferred() -> void:
		deferred += 1

# ------------------------------------------------- shared mesh/material dedup --
## One shared primitive mesh per (kind, quantised size) instead of a new
## BoxMesh/SphereMesh per prop: fewer unique resources, batcher groups
## merge more, less VRAM churn. Materials are already cached in
## world_visuals._mat_cache; this covers main.gd's _box/_sphere helpers.
static var _mesh_cache := {}

static func shared_box(size: Vector3) -> BoxMesh:
	var key := "box|%.2f|%.2f|%.2f" % [size.x, size.y, size.z]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := BoxMesh.new()
	m.size = size
	_mesh_cache[key] = m
	return m

static func shared_sphere(radius: float, radial: int = 12,
		rings: int = 8) -> SphereMesh:
	var key := "sph|%.2f|%d|%d" % [radius, radial, rings]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = radial
	m.rings = rings
	_mesh_cache[key] = m
	return m

static func mesh_cache_size() -> int:
	return _mesh_cache.size()

# ------------------------------------------------------------ AABB / culling --
## Audit a subtree for culling hygiene (frustum + distance culling;
## Godot Compatibility has no occlusion culling, so tight AABBs and
## visibility ranges are the occlusion substitute — see OPTIMIZATION.md).
## Main-thread only. Returns counts a test/report can assert on.
static func audit_aabbs(root: Node) -> Dictionary:
	var r := {"geometry": 0, "mesh": 0, "multimesh": 0, "labels": 0,
		"lights": 0, "particles_cpu": 0, "particles_gpu": 0,
		"transparent": 0, "no_vis_range": 0, "huge_aabb": 0,
		"shadow_casters": 0, "visible_geometry": 0}
	if root == null:
		return r
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for c in node.get_children():
			stack.append(c)
		if node is Label3D:
			r.labels += 1
		elif node is Light3D:
			r.lights += 1
		elif node is CPUParticles3D:
			r.particles_cpu += 1
		elif node is GPUParticles3D:
			r.particles_gpu += 1
		if node is GeometryInstance3D:
			var gi := node as GeometryInstance3D
			r.geometry += 1
			if gi.is_visible_in_tree():
				r.visible_geometry += 1
			if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				r.shadow_casters += 1
			if gi.visibility_range_end <= 0.0:
				r.no_vis_range += 1
			if node is MeshInstance3D:
				r.mesh += 1
				var mi := node as MeshInstance3D
				if mi.mesh:
					var aabb := mi.global_transform * mi.mesh.get_aabb()
					if maxf(aabb.size.x, aabb.size.z) > 160.0:
						r.huge_aabb += 1
					for s in mi.mesh.get_surface_count():
						var mat: Material = mi.material_override
						if mat == null:
							mat = mi.get_surface_override_material(s)
						if mat == null:
							mat = mi.mesh.surface_get_material(s)
						if mat is StandardMaterial3D and (mat as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
							r.transparent += 1
							break
			elif node is MultiMeshInstance3D:
				r.multimesh += 1
	return r

## Apply distance culling to a geometry node if it has none (or a
## looser one). Returns true when changed.
static func apply_vis_range(gi: GeometryInstance3D, range_m: float,
		margin: float = 10.0) -> bool:
	if gi == null or range_m <= 0.0:
		return false
	if gi.visibility_range_end > 0.0 \
			and gi.visibility_range_end <= range_m:
		return false
	gi.visibility_range_end = range_m
	gi.visibility_range_end_margin = margin
	return true

# ---------------------------------------------------------------- MP batching --
## Coalesce player-sync into one quantised packet: position at cm
## precision as int32s, yaw as int16, anim name only when it changed,
## and a send gate (interval + movement epsilon) so idle players cost
## ~1 packet/sec instead of 10. Pure data: encode/decode are testable
## and thread-safe. Wire format v1:
##   u8 version, i32 x_cm, i32 y_cm, i32 z_cm, i16 yaw_mrad,
##   u8 anim_len, anim bytes (empty = unchanged)
class PacketBatcher:
	extends RefCounted
	var interval := 0.1
	var idle_interval := 1.0
	var _timer := 0.0
	var _last_pos := Vector3.INF
	var _last_anim := ""
	var sent := 0
	var suppressed := 0

	## Returns PackedByteArray to send, or empty to suppress this tick.
	func offer(delta: float, pos: Vector3, rot_y: float,
			anim: String) -> PackedByteArray:
		_timer -= delta
		var moved := _last_pos == Vector3.INF \
			or pos.distance_squared_to(_last_pos) > 0.0025  # 5 cm
		var anim_changed := anim != _last_anim
		var due := _timer <= 0.0
		if not due:
			suppressed += 1
			return PackedByteArray()
		if not moved and not anim_changed:
			# Idle heartbeat only.
			_timer = idle_interval
			suppressed += 1
			return PackedByteArray()
		_timer = interval
		_last_pos = pos
		var anim_to_send := anim if anim_changed else ""
		_last_anim = anim
		sent += 1
		return encode(pos, rot_y, anim_to_send)

	static func encode(pos: Vector3, rot_y: float,
			anim: String) -> PackedByteArray:
		var buf := StreamPeerBuffer.new()
		buf.big_endian = false
		buf.put_u8(1)
		buf.put_32(int(round(pos.x * 100.0)))
		buf.put_32(int(round(pos.y * 100.0)))
		buf.put_32(int(round(pos.z * 100.0)))
		buf.put_16(int(round(wrapf(rot_y, -PI, PI) * 1000.0)))
		var anim_bytes := anim.to_utf8_buffer()
		buf.put_u8(mini(anim_bytes.size(), 64))
		buf.put_data(anim_bytes.slice(0, 64))
		return buf.data_array

	static func decode(data: PackedByteArray) -> Dictionary:
		if data.size() < 16:
			return {}
		var buf := StreamPeerBuffer.new()
		buf.big_endian = false
		buf.data_array = data
		var version := buf.get_u8()
		if version != 1:
			return {}
		var pos := Vector3(buf.get_32() / 100.0, buf.get_32() / 100.0,
			buf.get_32() / 100.0)
		var rot_y := buf.get_16() / 1000.0
		var anim_len := buf.get_u8()
		var anim := ""
		if anim_len > 0 and buf.get_available_bytes() >= anim_len:
			anim = buf.get_data(anim_len)[1].get_string_from_utf8()
		return {"pos": pos, "rot_y": rot_y, "anim": anim}
