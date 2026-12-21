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
	# Preserve the overshoot past the interval instead of discarding
	# it: resetting to 0 made every tick late by up to a frame (4 Hz
	# throttling actually ticked at ~3.75 Hz at 60 fps) while the
	# returned delta still included the stagger phase + overshoot, so
	# scaled deltas summed to MORE than the real elapsed time
	# (chunk_stream_test: 1.06 s returned over a 1.0 s window).
	# Returning whole intervals with the remainder carried over keeps
	# both the tick rate and the summed delta honest.
	var remainder := fmod(acc, interval)
	entity["_tick_acc"] = remainder
	return acc - remainder  # scaled: movement/timers advance by the gap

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

# ------------------------------------------------------------- omni light cap --
## Issue #2: town plaza measured 51 live lights (QA-AUDIT §3). The old
## rule only distance-culled non-lamp omnis past 42 m, so every torch,
## fireplace, chandelier and glow omni inside 42 m stayed live at once
## and multiplied forward-renderer shading cost on the i3/UHD target.
## Budget: at most MAX_ACTIVE_OMNI non-lamp omnis live at any time
## (town lamps are main.gd-managed, night-only, 65 m, 5 per village).
## Winners are scored by distance relative to each light's own range,
## so a wide lava/torch light outranks a small candle at the same
## distance; losers keep their emissive bulb/flame mesh, only the
## OmniLight3D node hides, so the night look survives at distance.
const MAX_ACTIVE_OMNI := 12
const OMNI_ACTIVE_RANGE := 42.0

## Pure selection: dists/ranges are parallel Arrays of floats (metres).
## Returns an Array[bool] mask, true for the `cap` best-scoring lights
## within max_dist. Ties break by index so the set is deterministic
## between cull passes (no flicker from sort instability).
static func omni_active_mask(dists: Array, ranges: Array,
		cap: int = MAX_ACTIVE_OMNI,
		max_dist: float = OMNI_ACTIVE_RANGE) -> Array:
	var mask: Array = []
	mask.resize(dists.size())
	mask.fill(false)
	if cap <= 0:
		return mask
	var order: Array = []
	for i in dists.size():
		var d := float(dists[i])
		if d <= max_dist:
			var r := maxf(float(ranges[i]) if i < ranges.size() else 0.0, 1.0)
			order.append([d / r, i])
	order.sort_custom(func(a: Array, b: Array) -> bool:
		if a[0] != b[0]:
			return float(a[0]) < float(b[0])
		return int(a[1]) < int(b[1]))
	for k in mini(cap, order.size()):
		mask[int(order[k][1])] = true
	return mask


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
	var _since_send := 0.0  # seconds since last packet actually sent
	var _last_pos := Vector3.INF
	var _last_anim := ""
	var sent := 0
	var suppressed := 0

	## Returns PackedByteArray to send, or empty to suppress this tick.
	func offer(delta: float, pos: Vector3, rot_y: float,
			anim: String) -> PackedByteArray:
		_timer -= delta
		_since_send += delta
		var moved := _last_pos == Vector3.INF \
			or pos.distance_squared_to(_last_pos) > 0.0025  # 5 cm
		var anim_changed := anim != _last_anim
		var due := _timer <= 0.0
		if not due:
			suppressed += 1
			return PackedByteArray()
		if not moved and not anim_changed \
				and _since_send < idle_interval:
			# Idle: suppress until the heartbeat is due. Recheck at
			# the normal interval, NOT idle_interval -- parking the
			# timer for a full idle_interval here also held back a
			# move/anim change starting right after this check for
			# up to ~1 s (chunk_stream_test "moved packet sent").
			# Once idle_interval has elapsed since the last send,
			# fall through and send one heartbeat packet.
			_timer = interval
			suppressed += 1
			return PackedByteArray()
		_timer = interval
		_since_send = 0.0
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


# ------------------------------------------------------------ actor merging --
## Actor part merging (perf round 4): a KayKit actor is ~21 skinned
## body meshes + attachments, the armour shell 25 code boxes, an animal
## ~13 primitives. Each part is a draw call in the colour pass AND the
## shadow pass, so town actors alone were ~130 near meshes. Merging is
## exact: same vertices/normals/UVs/bone weights, same effective
## material; flat-colour statics collapse further via vertex colours.
## Anything dynamic (legs, wings, toggleable gear, glow-pulsed
## materials referenced elsewhere) stays a separate node: callers pass
## keep/exclude lists, emissive/textured statics group only by exact
## material instance so shared-material animation still works.

static func _effective_material(mi: MeshInstance3D, surf: int) -> Material:
	if mi.material_override:
		return mi.material_override
	var sm := mi.get_surface_override_material(surf)
	if sm:
		return sm
	return mi.mesh.surface_get_material(surf) if mi.mesh else null


static func _surface_arrays(mesh: Mesh, surf: int) -> Array:
	if mesh is PrimitiveMesh:
		return (mesh as PrimitiveMesh).get_mesh_arrays()
	return mesh.surface_get_arrays(surf)


static func _arr(arrays: Array, idx: int) -> Variant:
	return arrays[idx] if idx < arrays.size() else null


static func _append_surface(acc: Dictionary, arrays: Array,
		xform: Transform3D, tint: Color) -> void:
	var verts: PackedVector3Array = _arr(arrays, Mesh.ARRAY_VERTEX)
	var out_verts: PackedVector3Array = acc.verts
	var out_normals: PackedVector3Array = acc.normals
	var out_colors: PackedColorArray = acc.colors
	var out_uvs: PackedVector2Array = acc.uvs
	var out_uv2s: PackedVector2Array = acc.uv2s
	var out_tangents: PackedFloat32Array = acc.tangents
	var out_bones: PackedInt32Array = acc.bones
	var out_weights: PackedFloat32Array = acc.weights
	var out_index: PackedInt32Array = acc.index
	var base := out_verts.size()
	var nmat := xform.basis.inverse().transposed()
	var normals: PackedVector3Array = _arr(arrays, Mesh.ARRAY_NORMAL) \
		if _arr(arrays, Mesh.ARRAY_NORMAL) != null else PackedVector3Array()
	var colors: PackedColorArray = _arr(arrays, Mesh.ARRAY_COLOR) \
		if _arr(arrays, Mesh.ARRAY_COLOR) != null else PackedColorArray()
	var uvs: PackedVector2Array = _arr(arrays, Mesh.ARRAY_TEX_UV) \
		if _arr(arrays, Mesh.ARRAY_TEX_UV) != null else PackedVector2Array()
	var uv2s: PackedVector2Array = _arr(arrays, Mesh.ARRAY_TEX_UV2) \
		if _arr(arrays, Mesh.ARRAY_TEX_UV2) != null else PackedVector2Array()
	var tangents: PackedFloat32Array = _arr(arrays, Mesh.ARRAY_TANGENT) \
		if _arr(arrays, Mesh.ARRAY_TANGENT) != null else PackedFloat32Array()
	var bones: PackedInt32Array = _arr(arrays, Mesh.ARRAY_BONES) \
		if _arr(arrays, Mesh.ARRAY_BONES) != null else PackedInt32Array()
	var weights: PackedFloat32Array = _arr(arrays, Mesh.ARRAY_WEIGHTS) \
		if _arr(arrays, Mesh.ARRAY_WEIGHTS) != null else PackedFloat32Array()
	for i in verts.size():
		out_verts.append(xform * verts[i])
		var n := normals[i] if i < normals.size() else Vector3.UP
		out_normals.append((nmat * n).normalized())
		out_colors.append(tint * (colors[i] if i < colors.size()
			else Color.WHITE))
		out_uvs.append(uvs[i] if i < uvs.size() else Vector2.ZERO)
		if acc.has_uv2:
			out_uv2s.append(uv2s[i] if i < uv2s.size() else Vector2.ZERO)
		if acc.has_tangent:
			if tangents.size() >= (i + 1) * 4:
				var t := (nmat * Vector3(tangents[i * 4],
					tangents[i * 4 + 1], tangents[i * 4 + 2])).normalized()
				out_tangents.append_array(PackedFloat32Array(
					[t.x, t.y, t.z, tangents[i * 4 + 3]]))
			else:
				out_tangents.append_array(PackedFloat32Array(
					[1.0, 0.0, 0.0, 1.0]))
	if acc.has_bones:
		out_bones.append_array(bones)
		out_weights.append_array(weights)
	var index: PackedInt32Array = _arr(arrays, Mesh.ARRAY_INDEX) \
		if _arr(arrays, Mesh.ARRAY_INDEX) != null else PackedInt32Array()
	var flip := xform.basis.determinant() < 0.0
	if index.is_empty():
		for i in verts.size():
			out_index.append(base + i)
	else:
		for j in range(0, index.size(), 3):
			if flip and j + 2 < index.size():
				out_index.append(base + index[j])
				out_index.append(base + index[j + 2])
				out_index.append(base + index[j + 1])
			else:
				for k in 3:
					if j + k < index.size():
						out_index.append(base + index[j + k])
	acc.verts = out_verts
	acc.normals = out_normals
	acc.colors = out_colors
	acc.uvs = out_uvs
	acc.uv2s = out_uv2s
	acc.tangents = out_tangents
	acc.bones = out_bones
	acc.weights = out_weights
	acc.index = out_index


static func _build_merged(entries: Array) -> ArrayMesh:
	var has_uv2 := true
	var has_tangent := true
	var has_bones := true
	var bones_per_vert := 0
	for e in entries:
		var a: Array = e.arrays
		has_uv2 = has_uv2 and _arr(a, Mesh.ARRAY_TEX_UV2) != null
		has_tangent = has_tangent and _arr(a, Mesh.ARRAY_TANGENT) != null
		var b: Variant = _arr(a, Mesh.ARRAY_BONES)
		has_bones = has_bones and b != null \
			and _arr(a, Mesh.ARRAY_WEIGHTS) != null
		if b != null and (_arr(a, Mesh.ARRAY_VERTEX) as PackedVector3Array).size() > 0:
			bones_per_vert = maxi(bones_per_vert,
				(b as PackedInt32Array).size()
				/ (_arr(a, Mesh.ARRAY_VERTEX) as PackedVector3Array).size())
	var acc := {"verts": PackedVector3Array(),
		"normals": PackedVector3Array(), "colors": PackedColorArray(),
		"uvs": PackedVector2Array(), "uv2s": PackedVector2Array(),
		"tangents": PackedFloat32Array(), "bones": PackedInt32Array(),
		"weights": PackedFloat32Array(), "index": PackedInt32Array(),
		"has_uv2": has_uv2, "has_tangent": has_tangent,
		"has_bones": has_bones}
	for e in entries:
		_append_surface(acc, e.arrays, e.xform, e.tint)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = acc.verts
	out[Mesh.ARRAY_NORMAL] = acc.normals
	out[Mesh.ARRAY_COLOR] = acc.colors
	out[Mesh.ARRAY_TEX_UV] = acc.uvs
	if has_uv2:
		out[Mesh.ARRAY_TEX_UV2] = acc.uv2s
	if has_tangent:
		out[Mesh.ARRAY_TANGENT] = acc.tangents
	if has_bones:
		out[Mesh.ARRAY_BONES] = acc.bones
		out[Mesh.ARRAY_WEIGHTS] = acc.weights
	out[Mesh.ARRAY_INDEX] = acc.index
	var mesh := ArrayMesh.new()
	var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS \
		if has_bones and bones_per_vert > 4 else 0
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out,
		[], {}, flags)
	return mesh


static func _flat_vc_material(mat: Material) -> bool:
	# Flat opaque StandardMaterial: albedo can move into vertex colour.
	if not (mat is StandardMaterial3D):
		return false
	var sm := mat as StandardMaterial3D
	return sm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
		and sm.albedo_texture == null and not sm.emission_enabled \
		and not sm.no_depth_test and sm.render_priority == 0 \
		and sm.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED


## Merge static MeshInstance3D descendants of root (armour shell, code
## weapons, animal bodies, golems). keep_nodes subtrees are untouched
## (animated legs/wings). Returns {before, after, groups} mesh counts.
static func merge_static_children(root: Node3D,
		keep_nodes: Array = []) -> Dictionary:
	var entries: Array = []
	var before := 0
	var stack: Array = []
	for child in root.get_children():
		stack.append([child, Transform3D.IDENTITY])
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var node: Node = item[0]
		if node in keep_nodes or not (node is Node3D):
			continue
		var xform: Transform3D = item[1] * (node as Node3D).transform
		for child in node.get_children():
			stack.append([child, xform])
		if not (node is MeshInstance3D):
			continue
		before += 1
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi.skin != null \
				or (mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).get_blend_shape_count() > 0) \
				or mi.transparency > 0.01:
			continue
		var ok := true
		var mine: Array = []
		for s in mi.mesh.get_surface_count():
			var mat := _effective_material(mi, s)
			if mat == null or mat is ShaderMaterial \
					or (mat is StandardMaterial3D and (
						(mat as StandardMaterial3D).transparency
							!= BaseMaterial3D.TRANSPARENCY_DISABLED
						or (mat as StandardMaterial3D).no_depth_test
						or mat.render_priority != 0)):
				ok = false
				break
			var arrays := _surface_arrays(mi.mesh, s)
			if arrays.is_empty() \
					or _arr(arrays, Mesh.ARRAY_VERTEX) == null:
				ok = false
				break
			var vc := _flat_vc_material(mat)
			var sm := mat as StandardMaterial3D
			var key: String
			var tint := Color.WHITE
			if vc:
				key = "vc|%.3f|%.3f|%.3f|%d|%d|%d|%d" % [
					sm.roughness, sm.metallic, sm.metallic_specular,
					sm.shading_mode, sm.cull_mode, mi.cast_shadow,
					1 if mi.visible else 0]
				tint = sm.albedo_color
			else:
				key = "mat|%d|%d|%d" % [mat.get_instance_id(),
					mi.cast_shadow, 1 if mi.visible else 0]
			mine.append({"mi": mi, "arrays": arrays, "xform": xform,
				"tint": tint, "key": key, "mat": mat, "vc": vc})
		if ok:
			entries.append_array(mine)
	var groups := {}
	for e in entries:
		if not groups.has(e.key):
			groups[e.key] = []
		groups[e.key].append(e)
	var removed := {}
	var made := 0
	for key in groups:
		var grp: Array = groups[key]
		var distinct := {}
		for e in grp:
			distinct[e.mi] = true
		if distinct.size() < 2:
			continue
		var first: Dictionary = grp[0]
		var merged := MeshInstance3D.new()
		merged.name = "MergedStatic"
		merged.mesh = _build_merged(grp)
		if first.vc:
			var src := first.mat as StandardMaterial3D
			var vm := StandardMaterial3D.new()
			vm.vertex_color_use_as_albedo = true
			vm.roughness = src.roughness
			vm.metallic = src.metallic
			vm.metallic_specular = src.metallic_specular
			vm.shading_mode = src.shading_mode
			vm.cull_mode = src.cull_mode
			merged.material_override = vm
		else:
			merged.material_override = first.mat
		merged.cast_shadow = (first.mi as MeshInstance3D).cast_shadow
		merged.visible = (first.mi as MeshInstance3D).visible
		var vis_end := 0.0
		var any_infinite := false
		for e in grp:
			var gi := e.mi as MeshInstance3D
			merged.extra_cull_margin = maxf(merged.extra_cull_margin,
				gi.extra_cull_margin)
			if gi.visibility_range_end <= 0.0:
				any_infinite = true
			elif vis_end <= 0.0:
				vis_end = gi.visibility_range_end
			else:
				vis_end = minf(vis_end, gi.visibility_range_end)
			removed[gi] = true
		if not any_infinite and vis_end > 0.0:
			merged.visibility_range_end = vis_end
			merged.visibility_range_end_margin = 10.0
		merged.set_meta("actor_merged", true)
		merged.set_meta("merged_count", distinct.size())
		root.add_child(merged)
		made += 1
	for mi in removed:
		if is_instance_valid(mi) and (mi as Node).get_parent():
			(mi as Node).get_parent().remove_child(mi)
			(mi as Node).free()
	return {"before": before, "after": before - removed.size() + made,
		"groups": made, "removed": removed.size()}


## Merge skinned body parts of a GLB actor by (skeleton, skin,
## effective material, visible, cast). Rigid BoneAttachment meshes
## (weapons/shields/helmet/cape) merge too: vertices are baked into
## bind space (bone global rest transform) with 100% weight on the
## attachment bone, so animation is identical. exclude_names stay
## separate (toggleable gear on the player). vis_range > 0 is the
## part LOD: merged body culls past it (0 = never, for the player);
## attachment_range culls excluded parts sooner when > 0.
static func merge_skinned_parts(model: Node,
		exclude_names: Array = [], vis_range := 0.0,
		attachment_range := 0.0) -> Dictionary:
	# Skin donor per skeleton (rigid attachments have no skin).
	var skins := {}
	var scan: Array = [model]
	while not scan.is_empty():
		var sn: Node = scan.pop_back()
		for child in sn.get_children():
			scan.append(child)
		if sn is MeshInstance3D and (sn as MeshInstance3D).skin != null \
				and sn.get_parent() is Skeleton3D:
			skins[sn.get_parent().get_instance_id()] = \
				(sn as MeshInstance3D).skin
	var entries: Array = []
	var before := 0
	var stack: Array = [model]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		if not (node is MeshInstance3D):
			continue
		before += 1
		var mi := node as MeshInstance3D
		if str(mi.name) in exclude_names \
				or mi.has_meta("actor_merged"):
			if attachment_range > 0.0:
				mi.visibility_range_end = attachment_range
				mi.visibility_range_end_margin = 10.0
			continue
		var skeleton: Skeleton3D = null
		var xform := Transform3D.IDENTITY
		var rigid_bone := -1
		if mi.skin != null and mi.get_parent() is Skeleton3D:
			skeleton = mi.get_parent() as Skeleton3D
		elif mi.skin == null and mi.get_parent() is BoneAttachment3D:
			var attach := mi.get_parent() as BoneAttachment3D
			if attach.get_parent() is Skeleton3D:
				skeleton = attach.get_parent() as Skeleton3D
				rigid_bone = skeleton.find_bone(attach.bone_name)
				if rigid_bone >= 0:
					xform = skeleton.get_bone_global_rest(rigid_bone)
		if skeleton == null or mi.mesh == null \
				or (mi.mesh is ArrayMesh
					and (mi.mesh as ArrayMesh).get_blend_shape_count() > 0) \
				or mi.position.length() > 0.001 \
				or not mi.basis.is_equal_approx(Basis.IDENTITY) \
				or not skins.has(skeleton.get_instance_id()):
			continue
		var skin: Skin = skins[skeleton.get_instance_id()]
		var ok := true
		var mine: Array = []
		for s in mi.mesh.get_surface_count():
			var mat := _effective_material(mi, s)
			var arrays := _surface_arrays(mi.mesh, s).duplicate()
			if mat == null or arrays.is_empty() \
					or _arr(arrays, Mesh.ARRAY_VERTEX) == null \
					or (rigid_bone < 0
						and _arr(arrays, Mesh.ARRAY_BONES) == null):
				ok = false
				break
			if rigid_bone >= 0:
				var vcount := (_arr(arrays, Mesh.ARRAY_VERTEX)
					as PackedVector3Array).size()
				var bones := PackedInt32Array()
				var weights := PackedFloat32Array()
				bones.resize(vcount * 4)
				weights.resize(vcount * 4)
				for vi in vcount:
					bones[vi * 4] = rigid_bone
					weights[vi * 4] = 1.0
				while arrays.size() < Mesh.ARRAY_MAX:
					arrays.append(null)
				arrays[Mesh.ARRAY_BONES] = bones
				arrays[Mesh.ARRAY_WEIGHTS] = weights
			mine.append({"mi": mi, "arrays": arrays, "xform": xform,
				"tint": Color.WHITE, "skeleton": skeleton, "skin": skin,
				"key": "sk|%d|%d|%d|%d|%d" % [
					skeleton.get_instance_id(), skin.get_instance_id(),
					mat.get_instance_id(), mi.cast_shadow,
					1 if mi.visible else 0],
				"mat": mat, "vc": false})
		if ok:
			entries.append_array(mine)
	var groups := {}
	for e in entries:
		if not groups.has(e.key):
			groups[e.key] = []
		groups[e.key].append(e)
	var removed := {}
	var made := 0
	for key in groups:
		var grp: Array = groups[key]
		var distinct := {}
		for e in grp:
			distinct[e.mi] = true
		if distinct.size() < 2:
			continue
		var first_mi := grp[0].mi as MeshInstance3D
		var merged := MeshInstance3D.new()
		merged.name = "MergedBody"
		merged.mesh = _build_merged(grp)
		merged.material_override = grp[0].mat
		merged.skin = grp[0].skin
		merged.skeleton = NodePath("..")
		merged.cast_shadow = first_mi.cast_shadow
		merged.visible = first_mi.visible
		merged.extra_cull_margin = 2.5
		merged.custom_aabb = AABB(Vector3(-2.5, -1.0, -2.5),
			Vector3(5.0, 5.5, 5.0))
		if vis_range > 0.0:
			merged.visibility_range_end = vis_range
			merged.visibility_range_end_margin = 12.0
		merged.set_meta("actor_merged", true)
		merged.set_meta("merged_count", distinct.size())
		(grp[0].skeleton as Node).add_child(merged)
		made += 1
		for e in grp:
			removed[e.mi] = true
	for mi in removed:
		if is_instance_valid(mi) and (mi as Node).get_parent():
			(mi as Node).get_parent().remove_child(mi)
			(mi as Node).free()
	return {"before": before, "after": before - removed.size() + made,
		"groups": made, "removed": removed.size()}


## Part LOD for actors that stay unmerged (code villains, remote
## players before merge): distance-cull every mesh part.
static func apply_actor_lod(model: Node, vis_range: float) -> int:
	if model == null or vis_range <= 0.0:
		return 0
	var n := 0
	var stack: Array = [model]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		if node is GeometryInstance3D:
			var gi := node as GeometryInstance3D
			if gi.visibility_range_end <= 0.0 \
					or gi.visibility_range_end > vis_range:
				gi.visibility_range_end = vis_range
				gi.visibility_range_end_margin = 12.0
				n += 1
	return n
