extends Node3D
## Juicy ice power ("Glacier Lance"): one advance(delta) state machine, 8 beats:
##   1 charge gather (rings contract, motes spiral in, core swells) -> burst
##   2 ground spikes erupt sequentially from caster toward the enemy
##   3 each spike grows bigger than the last as it nears the enemy
##   4 fan of tilted side spikes flanking every main spike
##   5 floor cracks zig-zag out + stone chunks lift and tilt beside spikes
##   6 big crystal cluster at the enemy: flash light, ring, camera shake
##   7 shatter + melt: shards fly/fall/spin while spikes sink and shrink
##   8 frost sheet, falling snow, ground mist and twinkling sparkles linger
## Compatibility-safe: CPUParticles3D, additive/unshaded FX materials.
## No lambdas, no WorkerThreadPool. Tests drive advance() with fixed steps
## and set_process(false); in game _process just forwards to advance().

const T_BURST := 0.65
const T_SPIKE0 := 0.72
const SPIKE_GAP := 0.13
const SPIKE_COUNT := 7
const T_CLUSTER := 2.0
const T_SHATTER := 2.75
const T_END := 4.5
const ICE := Color(0.55, 0.85, 1.0)
const ICE_DEEP := Color(0.18, 0.45, 0.85)

var _active := false
var _t := 0.0
var _from := Vector3.ZERO
var _to := Vector3(0, 0, -9)
var _dir := Vector3(0, 0, -1)
var _side := Vector3(1, 0, 0)
var _root: Node3D
var _rings: Array = []      # {node, mat, phase}
var _motes: Array = []      # {node, angle, radius, speed, y}
var _core: MeshInstance3D
var _core_light: OmniLight3D
var _burst_flash: Sprite3D
var _burst_ring: MeshInstance3D
var _spikes: Array = []     # {node, start, height, width, base, kind}
var _cracks: Array = []     # {node, start}
var _chunks: Array = []     # {node, start, base, lift, tilt}
var _shards: Array = []     # {node, origin, vel, spin}
var _cluster_flash: Sprite3D
var _cluster_ring: MeshInstance3D
var _cluster_light: OmniLight3D
var _frost: MeshInstance3D
var _frost_mat: StandardMaterial3D
var _snow: CPUParticles3D
var _mist: Array = []       # {node, mat, phase, base}
var _sparkles: Array = []   # {node, mat, phase, speed}
var _fired := {}            # one-shot event flags
var _shake := 0.0
var _flash_energy := 0.0


func _process(delta: float) -> void:
	advance(delta)


func _hash(i: int, salt: float) -> float:
	return fposmod(sin(float(i) * 12.9898 + salt * 78.233) * 43758.5453, 1.0)


func _ice_mat(alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(ICE.r, ICE.g, ICE.b, alpha)
	m.roughness = 0.12
	m.metallic = 0.1
	m.emission_enabled = true
	m.emission = ICE_DEEP
	m.emission_energy_multiplier = 0.55
	return m


func _fx_mat(color: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var c := color
	c.a = alpha
	m.albedo_color = c
	return m


func _spike_node(width: float, alpha: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 6
	cone.material = _ice_mat(alpha)
	mi.mesh = cone
	mi.scale = Vector3(width, 0.001, width)
	return mi


func _ring_node(radius: float, color: Color, alpha: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.86
	torus.outer_radius = radius
	torus.rings = 40
	torus.ring_segments = 6
	torus.material = _fx_mat(color, alpha)
	mi.mesh = torus
	return mi


func _sprite(path: String, color: Color, alpha: float, size: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = load(path)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.no_depth_test = false
	s.modulate = Color(color.r, color.g, color.b, alpha)
	s.pixel_size = size
	return s


func cast(from_pos: Vector3, to_pos: Vector3) -> bool:
	if _active:
		return false
	_active = true
	_t = 0.0
	_fired.clear()
	_from = from_pos
	_to = to_pos
	_dir = (to_pos - from_pos)
	_dir.y = 0.0
	if _dir.length() < 0.5:
		_dir = Vector3(0, 0, -1)
	_dir = _dir.normalized()
	_side = Vector3(-_dir.z, 0, _dir.x)
	_rings.clear(); _motes.clear(); _spikes.clear(); _cracks.clear()
	_chunks.clear(); _shards.clear(); _mist.clear(); _sparkles.clear()
	_root = Node3D.new()
	add_child(_root)
	_build_charge()
	_build_spikes()
	_build_floor()
	_build_cluster()
	_build_shards()
	_build_frost()
	_apply()
	return true


func _hand() -> Vector3:
	return _from + Vector3(0, 1.35, 0) + _dir * 0.55


func _build_charge() -> void:
	for i in 3:
		var ring := _ring_node(1.0, ICE, 0.5)
		ring.position = _hand()
		ring.rotation_degrees = Vector3(90.0, 0.0, float(i) * 30.0)
		_root.add_child(ring)
		_rings.append({"node": ring, "phase": float(i) / 3.0})
	for i in 26:
		var mote := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.05
		sph.height = 0.1
		sph.radial_segments = 8
		sph.rings = 4
		sph.material = _fx_mat(Color(0.8, 0.95, 1.0), 0.95)
		mote.mesh = sph
		_root.add_child(mote)
		_motes.append({"node": mote, "angle": _hash(i, 1.0) * TAU,
			"radius": 1.1 + _hash(i, 2.0) * 1.1,
			"speed": 2.6 + _hash(i, 3.0) * 2.4,
			"y": (_hash(i, 4.0) - 0.5) * 1.5})
	_core = MeshInstance3D.new()
	var cs := SphereMesh.new()
	cs.radius = 0.5
	cs.height = 1.0
	cs.radial_segments = 16
	cs.rings = 8
	cs.material = _fx_mat(Color(0.75, 0.93, 1.0), 0.9)
	_core.mesh = cs
	_core.position = _hand()
	_root.add_child(_core)
	_core_light = OmniLight3D.new()
	_core_light.position = _hand()
	_core_light.light_color = ICE
	_core_light.omni_range = 6.0
	_root.add_child(_core_light)
	_burst_flash = _sprite("res://assets/vfx/flare_01.png", ICE, 0.0, 0.008)
	_burst_flash.position = _hand()
	_root.add_child(_burst_flash)
	_burst_ring = _ring_node(1.0, ICE, 0.0)
	_burst_ring.position = _from + Vector3(0, 0.08, 0)
	_root.add_child(_burst_ring)


func _spike_pos(i: int) -> Vector3:
	var f := float(i + 1) / float(SPIKE_COUNT + 1)
	return _from.lerp(_to, f) + _side * sin(float(i) * 1.7) * 0.22


func _build_spikes() -> void:
	for i in SPIKE_COUNT:
		var grow := float(i) / float(SPIKE_COUNT - 1)
		var height := lerpf(0.85, 3.1, grow * grow * 0.6 + grow * 0.4)
		var base := _spike_pos(i)
		var main := _spike_node(lerpf(0.55, 1.15, grow), 0.88)
		main.position = base
		main.rotation_degrees = Vector3(
			(_hash(i, 5.0) - 0.5) * 14.0, _hash(i, 6.0) * 60.0,
			(_hash(i, 7.0) - 0.5) * 14.0)
		_root.add_child(main)
		_spikes.append({"node": main, "start": T_SPIKE0 + float(i) * SPIKE_GAP,
			"height": height, "width": lerpf(0.55, 1.15, grow),
			"base": base, "kind": "main"})
		# Beat 4: fan of tilted side spikes, splayed outward + forward.
		for s in [-1.0, 1.0]:
			var fan_base: Vector3 = base + _side * s * (0.42 + grow * 0.3) \
				+ _dir * 0.18
			var fan := _spike_node(lerpf(0.34, 0.66, grow), 0.8)
			fan.position = fan_base
			var tilt := Basis(_dir, deg_to_rad(30.0 * s)) \
				* Basis(_side, deg_to_rad(-10.0))
			fan.basis = tilt
			_root.add_child(fan)
			_spikes.append({"node": fan,
				"start": T_SPIKE0 + float(i) * SPIKE_GAP + 0.05,
				"height": height * 0.58, "width": lerpf(0.34, 0.66, grow),
				"base": fan_base, "kind": "fan", "tilt_deg": 30.0})


func _build_floor() -> void:
	# Beat 5a: zig-zag crack strips between consecutive spike bases.
	var crack_mat := StandardMaterial3D.new()
	crack_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	crack_mat.albedo_color = Color(0.02, 0.05, 0.10)
	var prev := _from + _dir * 0.4
	for i in SPIKE_COUNT + 1:
		var nxt: Vector3 = _spike_pos(mini(i, SPIKE_COUNT - 1)) if i < SPIKE_COUNT \
			else _to
		for k in 3:
			var a: Vector3 = prev.lerp(nxt, float(k) / 3.0) \
				+ _side * sin(float(i * 3 + k) * 2.3) * 0.16
			var b: Vector3 = prev.lerp(nxt, float(k + 1) / 3.0) \
				+ _side * sin(float(i * 3 + k + 1) * 2.3) * 0.16
			var seg := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.09, 0.03, a.distance_to(b) + 0.08)
			box.material = crack_mat
			seg.mesh = box
			seg.position = (a + b) * 0.5 + Vector3(0, 0.02, 0)
			seg.look_at_from_position(seg.position, b + Vector3(0, 0.02, 0),
				Vector3.UP)
			seg.visible = false
			_root.add_child(seg)
			_cracks.append({"node": seg,
				"start": T_SPIKE0 + float(i) * SPIKE_GAP - 0.04})
		prev = nxt
	# Beat 5b: stone chunks that heave up beside each main spike.
	var chunk_mat := StandardMaterial3D.new()
	chunk_mat.albedo_color = Color(0.32, 0.38, 0.48)
	chunk_mat.roughness = 0.95
	for i in SPIKE_COUNT * 3:
		var near := _spike_pos(int(i / 3.0))
		var base: Vector3 = near + _side * ((_hash(i, 8.0) - 0.5) * 1.7) \
			+ _dir * ((_hash(i, 9.0) - 0.5) * 0.9)
		var chunk := MeshInstance3D.new()
		var box := BoxMesh.new()
		var s := 0.22 + _hash(i, 10.0) * 0.34
		box.size = Vector3(s, s * 0.55, s * (0.7 + _hash(i, 11.0) * 0.6))
		box.material = chunk_mat
		chunk.mesh = box
		chunk.position = base + Vector3(0, -0.32, 0)
		chunk.rotation_degrees = Vector3(_hash(i, 12.0) * 30.0,
			_hash(i, 13.0) * 180.0, _hash(i, 14.0) * 30.0)
		_root.add_child(chunk)
		_chunks.append({"node": chunk,
			"start": T_SPIKE0 + float(int(i / 3.0)) * SPIKE_GAP + 0.16,
			"base": base, "lift": 0.30 + _hash(i, 15.0) * 0.28,
			"tilt": 18.0 + _hash(i, 16.0) * 30.0})


func _build_cluster() -> void:
	# Beat 6: big cluster erupting at the enemy.
	for i in 6:
		var ang := float(i) / 6.0 * TAU
		var base: Vector3 = _to + Vector3(cos(ang), 0, sin(ang)) \
			* (0.25 if i > 0 else 0.0)
		var height := 4.3 if i == 0 else 2.5 + _hash(i, 17.0) * 1.3
		var node := _spike_node(1.25 if i == 0 else 0.8, 0.92)
		node.position = base
		if i > 0:
			node.basis = Basis(Vector3(-sin(ang), 0, cos(ang)),
				deg_to_rad(20.0))
		_root.add_child(node)
		_spikes.append({"node": node, "start": T_CLUSTER + float(i) * 0.035,
			"height": height, "width": 1.25 if i == 0 else 0.8,
			"base": base, "kind": "cluster"})
	_cluster_flash = _sprite("res://assets/vfx/flare_01.png",
		Color(0.85, 0.96, 1.0), 0.0, 0.010)
	_cluster_flash.position = _to + Vector3(0, 1.6, 0)
	_root.add_child(_cluster_flash)
	_cluster_ring = _ring_node(1.0, ICE, 0.0)
	_cluster_ring.position = _to + Vector3(0, 0.1, 0)
	_root.add_child(_cluster_ring)
	_cluster_light = OmniLight3D.new()
	_cluster_light.position = _to + Vector3(0, 2.0, 0)
	_cluster_light.light_color = ICE
	_cluster_light.omni_range = 11.0
	_cluster_light.light_energy = 0.0
	_root.add_child(_cluster_light)


func _build_shards() -> void:
	for i in 40:
		var src: Dictionary = _spikes[i % _spikes.size()]
		var origin: Vector3 = src.base + Vector3(0, float(src.height) * 0.55, 0)
		var node := _spike_node(0.16 + _hash(i, 18.0) * 0.16, 0.9)
		node.visible = false
		_root.add_child(node)
		var ang := _hash(i, 19.0) * TAU
		_shards.append({"node": node, "origin": origin,
			"vel": Vector3(cos(ang) * (1.2 + _hash(i, 20.0) * 2.2),
				2.2 + _hash(i, 21.0) * 2.6,
				sin(ang) * (1.2 + _hash(i, 22.0) * 2.2)),
			"spin": Vector3(_hash(i, 23.0) * 9.0, _hash(i, 24.0) * 9.0,
				_hash(i, 25.0) * 9.0),
			"delay": _hash(i, 26.0) * 0.25})


func _build_frost() -> void:
	_frost_mat = _fx_mat(Color(0.65, 0.88, 1.0), 0.0)
	_frost = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.03
	disc.radial_segments = 40
	disc.material = _frost_mat
	_frost.mesh = disc
	var mid := _from.lerp(_to, 0.55)
	_frost.position = mid + Vector3(0, 0.035, 0)
	_frost.rotation.y = atan2(_dir.x, _dir.z)
	_root.add_child(_frost)
	_snow = CPUParticles3D.new()
	_snow.amount = 170
	_snow.lifetime = 2.2
	_snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_snow.emission_box_extents = Vector3(2.4, 0.2, 4.6)
	_snow.direction = Vector3(0, -1, 0)
	_snow.spread = 14.0
	_snow.initial_velocity_min = 0.7
	_snow.initial_velocity_max = 1.5
	_snow.gravity = Vector3(0, -0.55, 0)
	_snow.scale_amount_min = 0.55
	_snow.scale_amount_max = 1.15
	_snow.color = Color(0.92, 0.98, 1.0, 0.9)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.13, 0.13)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.albedo_texture = load("res://assets/vfx/star_01.png")
	qm.albedo_color = Color(0.9, 0.97, 1.0, 0.85)
	quad.material = qm
	_snow.mesh = quad
	_snow.position = mid + Vector3(0, 3.6, 0)
	_snow.rotation.y = atan2(_dir.x, _dir.z)
	_snow.emitting = false
	_root.add_child(_snow)
	for i in 12:
		var f := float(i) / 11.0
		var base: Vector3 = _from.lerp(_to, f) \
			+ _side * ((_hash(i, 27.0) - 0.5) * 2.2) + Vector3(0, 0.45, 0)
		var mist := _sprite("res://assets/vfx/smoke_04.png",
			Color(0.75, 0.9, 1.0), 0.0, 0.006)
		mist.position = base
		_root.add_child(mist)
		_mist.append({"node": mist, "phase": _hash(i, 28.0) * TAU,
			"base": base})
	for i in 30:
		var f := _hash(i, 29.0)
		var pos: Vector3 = _from.lerp(_to, f) \
			+ _side * ((_hash(i, 30.0) - 0.5) * 3.0) \
			+ Vector3(0, 0.25 + _hash(i, 31.0) * 2.4, 0)
		var sp := _sprite("res://assets/vfx/star_01.png",
			Color(0.85, 0.96, 1.0), 0.0, 0.00045)
		sp.position = pos
		_root.add_child(sp)
		_sparkles.append({"node": sp, "phase": _hash(i, 32.0),
			"speed": 0.7 + _hash(i, 33.0) * 1.3})


func _ease_out(p: float) -> float:
	return 1.0 - pow(1.0 - p, 3.0) + sin(p * PI) * 0.13 * (1.0 - p)


func advance(delta: float) -> Array:
	var events: Array = []
	if not _active:
		return events
	_t += delta
	for key in ["burst", "cluster", "shatter"]:
		var at: float = {"burst": T_BURST, "cluster": T_CLUSTER,
			"shatter": T_SHATTER}[key]
		if _t >= at and not _fired.has(key):
			_fired[key] = true
			var ev := {"type": "ice_" + key, "t": _t}
			if key == "cluster":
				ev["shake"] = 0.55
				ev["hitstop"] = 0.07
			events.append(ev)
	_apply()
	if _t >= T_END:
		_active = false
		if is_instance_valid(_root):
			_root.queue_free()
		_root = null
	return events


func _apply() -> void:
	var t := _t
	# Beat 1: charge gather, then burst.
	var cp := clampf(t / T_BURST, 0.0, 1.0)
	for r in _rings:
		var node: MeshInstance3D = r.node
		var local := fposmod(cp * 1.6 + float(r.phase), 1.0)
		var radius := lerpf(1.15, 0.26, local)
		node.scale = Vector3.ONE * radius
		node.visible = t < T_BURST
		node.rotate_object_local(Vector3.FORWARD, 0.03)
	for m in _motes:
		var node: MeshInstance3D = m.node
		var ang: float = float(m.angle) + t * float(m.speed)
		var radius: float = float(m.radius) * (1.0 - cp * 0.88)
		node.position = _hand() + Vector3(cos(ang) * radius,
			float(m.y) * (1.0 - cp) + sin(t * 5.0 + ang) * 0.08,
			sin(ang) * radius)
		node.visible = t < T_BURST
	var pulse := 1.0 + sin(t * 22.0) * 0.1 * cp
	_core.scale = Vector3.ONE * lerpf(0.12, 0.95, cp * cp) * pulse if t < T_BURST else Vector3.ZERO
	_core.visible = t < T_BURST
	_core_light.light_energy = lerpf(0.4, 3.2, cp) if t < T_BURST else 0.0
	var bp := clampf((t - T_BURST) / 0.32, 0.0, 1.0)
	_burst_flash.modulate.a = (1.0 - bp) * 0.95 if t >= T_BURST else 0.0
	_burst_flash.scale = Vector3.ONE * lerpf(1.0, 6.0, bp)
	var br_mat: StandardMaterial3D = _burst_ring.mesh.material
	br_mat.albedo_color.a = (1.0 - bp) * 0.8 if t >= T_BURST else 0.0
	_burst_ring.scale = Vector3.ONE * lerpf(0.4, 3.4, _ease_out(bp))
	# Beats 2-4 + 6: spikes rise with overshoot, then beat 7 melt/sink.
	var melt := clampf((t - T_SHATTER) / 0.85, 0.0, 1.0)
	for s in _spikes:
		var node: MeshInstance3D = s.node
		var p := clampf((t - float(s.start)) / 0.24, 0.0, 1.0)
		var rise := _ease_out(p) * (1.0 - melt * 0.92)
		node.visible = p > 0.0 and rise > 0.01
		var w: float = float(s.width) * (1.0 - melt * 0.35)
		node.scale = Vector3(w, maxf(float(s.height) * rise, 0.001), w)
		node.position = s.base + Vector3(0,
			float(s.height) * rise * 0.5 - melt * 0.25, 0)
	# Beat 5: cracks appear, chunks heave (second wave settles by ~1.9s).
	for c in _cracks:
		c.node.visible = t >= float(c.start)
	for c in _chunks:
		var node: MeshInstance3D = c.node
		var p := clampf((t - float(c.start)) / 0.3, 0.0, 1.0)
		node.position = c.base + Vector3(0,
			-0.32 + float(c.lift) * _ease_out(p), 0)
		node.rotation_degrees.x = float(c.tilt) * _ease_out(p)
	# Beat 6: cluster flash, ring, shake (decaying).
	var fp := clampf((t - T_CLUSTER) / 0.45, 0.0, 1.0)
	_flash_energy = (1.0 - fp) * 6.0 if t >= T_CLUSTER else 0.0
	_cluster_light.light_energy = _flash_energy
	_cluster_flash.modulate.a = (1.0 - fp) * 0.95 if t >= T_CLUSTER else 0.0
	_cluster_flash.scale = Vector3.ONE * lerpf(2.0, 9.0, fp)
	var cr_mat: StandardMaterial3D = _cluster_ring.mesh.material
	cr_mat.albedo_color.a = (1.0 - fp) * 0.85 if t >= T_CLUSTER else 0.0
	_cluster_ring.scale = Vector3.ONE * lerpf(0.5, 5.2, _ease_out(fp))
	_shake = 0.55 * exp(-3.2 * maxf(t - T_CLUSTER, 0.0)) \
		if t >= T_CLUSTER else 0.0
	# Beat 7: shards ballistic + spin + shrink.
	for sh in _shards:
		var node: MeshInstance3D = sh.node
		var dt: float = t - T_SHATTER - float(sh.delay)
		node.visible = dt > 0.0 and dt < 0.95
		if node.visible:
			node.position = sh.origin + sh.vel * dt \
				+ Vector3(0, -4.4, 0) * dt * dt
			node.rotation = sh.spin * dt
			var sc := clampf(1.15 - dt, 0.05, 1.0)
			node.scale = Vector3(0.24, 0.7, 0.24) * sc
	# Beat 8: frost sheet, snow, mist, sparkles.
	var frost_in := clampf((t - 0.9) / 1.1, 0.0, 1.0)
	var frost_out := clampf((t - 3.7) / 0.8, 0.0, 1.0)
	_frost_mat.albedo_color.a = 0.20 * frost_in * (1.0 - frost_out)
	var flen := _from.distance_to(_to)
	_frost.scale = Vector3(lerpf(0.6, 1.7, frost_in), 1.0,
		lerpf(0.8, flen * 0.58, frost_in))
	_snow.emitting = t > 1.15 and t < 3.9
	for m in _mist:
		var node: Sprite3D = m.node
		var a := clampf((t - 1.3) / 1.2, 0.0, 1.0) * (1.0 - frost_out)
		node.modulate.a = 0.17 * a
		node.scale = Vector3.ONE * (1.9 + sin(t * 0.7 + float(m.phase)) * 0.45)
		node.position = m.base + _side * sin(t * 0.35 + float(m.phase)) * 0.35
	for sp in _sparkles:
		var node: Sprite3D = sp.node
		var tw := fposmod(t * float(sp.speed) + float(sp.phase), 1.0)
		var glow := sin(tw * PI)
		node.modulate.a = glow * 0.95 * frost_in * (1.0 - frost_out)
		node.scale = Vector3.ONE * (0.5 + glow * 1.1)


func state() -> Dictionary:
	var phase := "idle"
	if _active or _t > 0.0:
		if _t < T_BURST:
			phase = "charge"
		elif _t < T_CLUSTER:
			phase = "spikes"
		elif _t < T_SHATTER:
			phase = "cluster"
		elif _t < 3.6:
			phase = "shatter"
		elif _t < T_END:
			phase = "frost"
		else:
			phase = "done"
	var main_up := 0
	var fan_up := 0
	var cluster_up := 0
	var heights: Array = []
	var max_h := 0.0
	for s in _spikes:
		if is_instance_valid(s.node) and s.node.visible and float(s.node.scale.y) > 0.05:
			match str(s.kind):
				"main":
					main_up += 1
					heights.append(float(s.height))
				"fan":
					fan_up += 1
				"cluster":
					cluster_up += 1
			max_h = maxf(max_h, float(s.node.scale.y))
	var chunks_up := 0
	for c in _chunks:
		if is_instance_valid(c.node) and c.node.position.y > float(c.base.y) - 0.05:
			chunks_up += 1
	var cracks_on := 0
	for c in _cracks:
		if is_instance_valid(c.node) and c.node.visible:
			cracks_on += 1
	var shards_on := 0
	for sh in _shards:
		if is_instance_valid(sh.node) and sh.node.visible:
			shards_on += 1
	var mist_a := 0.0
	if not _mist.is_empty() and is_instance_valid(_mist[0].node):
		mist_a = _mist[0].node.modulate.a
	var spark_on := 0
	for sp in _sparkles:
		if is_instance_valid(sp.node) and sp.node.modulate.a > 0.25:
			spark_on += 1
	return {
		"phase": phase, "t": _t, "active": _active,
		"core_scale": _core.scale.x if is_instance_valid(_core) else 0.0,
		"main_up": main_up, "fan_up": fan_up, "cluster_up": cluster_up,
		"main_heights": heights, "max_height": max_h,
		"cracks_on": cracks_on, "chunks_up": chunks_up,
		"shake": _shake, "flash_energy": _flash_energy,
		"shards_on": shards_on,
		"frost_alpha": _frost_mat.albedo_color.a if _frost_mat else 0.0,
		"snow_emitting": _snow.emitting if is_instance_valid(_snow) else false,
		"mist_alpha": mist_a, "sparkles_on": spark_on,
	}
