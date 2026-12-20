extends Node3D
## Juicy spell sequence for ALL powers (fire / frost / lightning / dash),
## shared by charged casts and quick casts. 8 beats:
##   1 charge gather rings (+ motes spiralling in)
##   2 glowing core swell (grows + pulses with charge power)
##   3 trail (particles + fading ghost sprites behind the projectile)
##   4 burst flash + sparks + shockwave ring + flash light on impact
##   5 enemy white flash + flinch squash (knockback/health in main.gd)
##   6 sound: cast whoosh layer + impact boom layer (under main's SFX)
##   7 aftermath lingering zone (burning / chill / sparking / slash echo)
##   8 damage numbers: crit much larger, pop-overshoot (make_damage_number)
## Compatibility-safe: CPUParticles3D, unshaded/additive materials only.
## No lambdas, no WorkerThreadPool: one _process/advance() state machine.
## Tests drive advance(delta) directly with set_process(false).

const COLORS := {
	"fire": Color(1.0, 0.52, 0.14),
	"frost": Color(0.55, 0.85, 1.0),
	"lightning": Color(0.78, 0.88, 1.0),
	"dash": Color(0.55, 0.95, 0.90),
}
const TEX := {
	"fire": "res://assets/vfx/flame_01.png",
	"frost": "res://assets/vfx/magic_01.png",
	"lightning": "res://assets/vfx/spark_05.png",
	"dash": "res://assets/vfx/circle_05.png",
}
const LINGER_TTL := {"fire": 3.4, "frost": 2.8, "lightning": 1.9, "dash": 1.3}
# Beat 6 layers (main.gd still plays the signature cast/impact SFX).
const WHOOSH := "res://assets/audio/sfx/swing_heavy.ogg"
const BOOM := "res://assets/audio/sfx/impact_soft_heavy_000.ogg"
const CRACKLE := "res://assets/audio/sfx/fireball_impact.ogg"

var sound_log: Array = []  # "whoosh:fire" / "boom:fire" ... (testable)

# Beat 1+2 charge state
var _charge_root: Node3D
var _charge_rings: Array = []  # {node, mat, phase}
var _charge_motes: Array = []  # {node, angle, radius, speed, y}
var _core: MeshInstance3D
var _core_glow: Sprite3D
var _core_light: OmniLight3D
var _charge_kind := ""
var _charge_power := 0.0
var _charge_t := 0.0
var _core_scale := 0.0
var _full_flash_done := false

var _trails: Array = []  # {node, kind, ttl, spawn_t, particles}
var _ghosts: Array = []  # {node, ttl, max_ttl, mat}
var _bursts: Array = []  # {flash, flash_mat, ring, ring_mat, light, t, ttl, size}
var _flashes: Array = []  # {root, meshes:[{mi, prev}], mat, t, ttl, base_scale}
var _zones: Array = []  # {node, disc_mat, light, kind, pos, radius, t, ttl, tick}
var _pops: Array = []  # quick-cast core swell {node, mat, glow, t, ttl, kind}


static func color_of(kind: String) -> Color:
	return COLORS.get(kind, Color(1.0, 0.8, 0.4))


func _mat(color: Color, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var c := color
	c.a = alpha
	m.albedo_color = c
	return m


func _ring_mesh(radius: float, color: Color, alpha: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.88
	torus.outer_radius = radius
	torus.rings = 40
	torus.ring_segments = 6
	torus.material = _mat(color, alpha)
	mi.mesh = torus
	return mi


func _glow(pos: Vector3, kind: String, size: float, alpha := 0.95) -> Sprite3D:
	var s := Sprite3D.new()
	var path: String = TEX.get(kind, TEX.fire)
	if ResourceLoader.exists(path):
		s.texture = load(path)
	s.pixel_size = 0.01
	s.scale = Vector3.ONE * size
	s.modulate = Color(color_of(kind), alpha)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.no_depth_test = false
	s.position = pos
	return s


func _particles(pos: Vector3, kind: String, amount: int, lifetime: float,
		velocity: float, spread: float, direction: Vector3,
		gravity: Vector3, size: float, one_shot: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = one_shot
	p.explosiveness = 0.92 if one_shot else 0.0
	p.local_coords = false
	p.direction = direction
	p.spread = spread
	p.initial_velocity_min = velocity * 0.4
	p.initial_velocity_max = velocity
	p.gravity = gravity
	p.damping_min = 1.2
	p.damping_max = 3.0
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size
	p.color = color_of(kind)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.6, 0.6)
	var m := _mat(color_of(kind))
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var path: String = TEX.get(kind, TEX.fire)
	if ResourceLoader.exists(path):
		m.albedo_texture = load(path)
	quad.material = m
	p.mesh = quad
	add_child(p)
	p.emitting = true
	return p


# ------------------------------------------------------------ beat 6 sound
func _play(path: String, volume_db: float, pitch: float, tag: String) -> void:
	sound_log.append(tag)
	if not ResourceLoader.exists(path):
		return
	var player := AudioStreamPlayer.new()
	player.stream = load(path)
	player.volume_db = volume_db
	player.pitch_scale = pitch
	add_child(player)
	player.play()
	player.finished.connect(player.queue_free)


func cast_sound(kind: String) -> void:
	# Whoosh layer under the signature cast SFX; pitch per element.
	var pitch: float = {"fire": 0.82, "frost": 1.25, "lightning": 1.45,
		"dash": 1.1}.get(kind, 1.0)
	_play(WHOOSH, -13.0, pitch, "whoosh:" + kind)


func impact_sound(kind: String) -> void:
	# Boom layer under the signature impact SFX (+ crackle for fire).
	_play(BOOM, -7.0, 0.72 if kind == "fire" else 0.95, "boom:" + kind)
	if kind == "fire":
		_play(CRACKLE, -12.0, 0.8, "crackle:fire")


# ------------------------------------------------- beats 1+2 charge / core
func begin_charge(kind: String, pos: Vector3) -> void:
	end_charge(false)
	_charge_kind = kind
	_charge_power = 0.12
	_charge_t = 0.0
	_full_flash_done = false
	var col := color_of(kind)
	_charge_root = Node3D.new()
	_charge_root.position = pos
	add_child(_charge_root)
	for i in 3:
		var ring := _ring_mesh(1.0, col, 0.0)
		ring.rotation_degrees = Vector3(72.0 - i * 26.0, i * 40.0, 0.0)
		_charge_root.add_child(ring)
		_charge_rings.append({"node": ring,
			"mat": (ring.mesh as TorusMesh).material,
			"phase": float(i) / 3.0})
	for i in 14:
		var mote := _glow(Vector3.ZERO, kind, 0.55, 0.9)
		_charge_root.add_child(mote)
		_charge_motes.append({"node": mote, "angle": TAU * float(i) / 14.0,
			"radius": 1.9, "speed": 2.6 + 0.35 * float(i % 4),
			"y": sin(float(i) * 2.4) * 0.45})
	_core = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.30
	sphere.height = 0.60
	sphere.radial_segments = 18
	sphere.rings = 10
	var cm := _mat(col.lightened(0.35))
	cm.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	sphere.material = cm
	_core.mesh = sphere
	_charge_root.add_child(_core)
	_core_glow = _glow(Vector3.ZERO, kind, 1.6)
	_charge_root.add_child(_core_glow)
	_core_light = OmniLight3D.new()
	_core_light.light_color = col
	_core_light.light_energy = 1.2
	_core_light.omni_range = 7.0
	_charge_root.add_child(_core_light)
	_core_scale = 0.35


func update_charge(pos: Vector3, power: float, kind: String) -> void:
	if _charge_root == null or not is_instance_valid(_charge_root):
		begin_charge(kind, pos)
		return
	if kind != _charge_kind:
		begin_charge(kind, pos)
		return
	_charge_root.position = pos
	_charge_power = clampf(power, 0.0, 1.0)


func end_charge(launched: bool) -> void:
	if _charge_root != null and is_instance_valid(_charge_root):
		if launched:
			# Core pops outward as it leaves the hand.
			burst(_charge_root.position, _charge_kind, 0.55)
		_charge_root.queue_free()
	_charge_root = null
	_charge_rings.clear()
	_charge_motes.clear()
	_core = null
	_core_glow = null
	_core_light = null
	_charge_kind = ""
	_core_scale = 0.0


## Quick (uncharged) casts still get beats 1+2 as a fast gather-swell.
func cast_pop(pos: Vector3, kind: String) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var ring := _ring_mesh(1.0, color_of(kind), 0.85)
	ring.rotation_degrees.x = 78.0
	ring.scale = Vector3.ONE * 1.9
	root.add_child(ring)
	var glow := _glow(Vector3.ZERO, kind, 0.8)
	root.add_child(glow)
	_pops.append({"node": root, "ring": ring,
		"ring_mat": (ring.mesh as TorusMesh).material, "glow": glow,
		"t": 0.0, "ttl": 0.26, "kind": kind})


# ------------------------------------------------------------ beat 3 trail
func attach_trail(node: Node3D, kind: String, ttl := 4.5) -> void:
	var p := _particles(node.position, kind, 42, 0.5, 1.6, 26.0,
		Vector3.UP, Vector3(0, 2.2, 0) if kind == "fire" else Vector3(0, -0.6, 0),
		0.75, false)
	_trails.append({"node": node, "kind": kind, "ttl": ttl, "spawn_t": 0.0,
		"particles": p})


# ------------------------------------------- beat 4 burst flash + sparks
func burst(pos: Vector3, kind: String, size := 1.0) -> void:
	var col := color_of(kind)
	var flash := _glow(pos + Vector3(0, 0.25, 0), kind, 1.2 * size, 1.0)
	flash.modulate = Color(1.0, 0.97, 0.9, 1.0)
	add_child(flash)
	var ring := _ring_mesh(1.0, col, 0.9)
	ring.position = pos + Vector3(0, 0.18, 0)
	ring.scale = Vector3.ONE * 0.5 * size
	add_child(ring)
	var light := OmniLight3D.new()
	light.position = pos + Vector3(0, 0.8, 0)
	light.light_color = col
	light.light_energy = 4.5 * size
	light.omni_range = 13.0 * size
	add_child(light)
	_particles(pos + Vector3(0, 0.4, 0), kind, int(44 * size), 0.65, 9.5,
		180.0, Vector3.UP, Vector3(0, -7, 0), 0.62, true)
	_particles(pos + Vector3(0, 0.4, 0), kind, int(24 * size), 0.9, 4.5,
		180.0, Vector3.UP, Vector3(0, 2.5, 0), 1.05, true)
	_bursts.append({"flash": flash, "ring": ring,
		"ring_mat": (ring.mesh as TorusMesh).material, "light": light,
		"t": 0.0, "ttl": 0.42, "size": size, "kind": kind})


# -------------------------------------- beat 5 white flash + flinch squash
func hit_enemy(root: Node3D, _kind: String) -> void:
	if root == null or not is_instance_valid(root):
		return
	for entry in _flashes:
		if entry.root == root:
			entry.t = 0.0  # refresh, keep original overlays/base scale
			return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1, 0.95)
	var meshes: Array = []
	_collect_meshes(root, meshes, mat)
	_flashes.append({"root": root, "meshes": meshes, "mat": mat,
		"t": 0.0, "ttl": 0.30, "base_scale": root.scale})


func _collect_meshes(node: Node, out: Array, mat: Material) -> void:
	if out.size() >= 28:
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		out.append({"mi": mi, "prev": mi.material_overlay})
		mi.material_overlay = mat
	for child in node.get_children():
		_collect_meshes(child, out, mat)


# ------------------------------------------------- beat 7 lingering aftermath
func lingering(pos: Vector3, kind: String, radius := 3.6) -> Dictionary:
	var col := color_of(kind)
	var root := Node3D.new()
	root.position = Vector3(pos.x, pos.y + 0.06, pos.z)
	add_child(root)
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.08
	cyl.radial_segments = 36
	var dm := _mat(col, 0.22)
	cyl.material = dm
	disc.mesh = cyl
	root.add_child(disc)
	var rim := _ring_mesh(radius, col, 0.75)
	root.add_child(rim)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 0.7, 0)
	light.light_color = col
	light.light_energy = 1.5
	light.omni_range = radius * 2.2
	root.add_child(light)
	var rise := 3.2 if kind == "fire" else 1.4
	var p := _particles(root.position + Vector3(0, 0.15, 0), kind, 46, 1.1,
		rise, 34.0, Vector3.UP,
		Vector3(0, 1.6, 0) if kind == "fire" else Vector3(0, -0.4, 0),
		1.0, false)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius * 0.8
	var zone := {"node": root, "disc_mat": dm,
		"rim_mat": (rim.mesh as TorusMesh).material, "light": light,
		"particles": p, "kind": kind, "pos": root.position,
		"radius": radius, "t": 0.0, "ttl": float(LINGER_TTL.get(kind, 2.0)),
		"tick": 0.45}
	_zones.append(zone)
	return zone


func zones() -> Array:
	return _zones


# ------------------------------------------- beat 8 damage numbers (crit)
static func make_damage_number(parent: Node, pos: Vector3, amount: float,
		color: Color, crit: bool) -> Dictionary:
	var label := Label3D.new()
	label.text = str(int(amount)) + ("!" if crit else "")
	label.font_size = 176 if crit else 96
	label.pixel_size = 0.0085 if crit else 0.008
	label.modulate = Color(1.0, 0.82, 0.22) if crit else color
	label.outline_size = 18 if crit else 12
	label.outline_modulate = Color(0.25, 0.05, 0.0, 0.92) if crit \
		else Color(0, 0, 0, 0.8)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = pos + Vector3(randf_range(-0.4, 0.4), 0, 0)
	label.scale = Vector3.ONE * 0.25
	parent.add_child(label)
	var ttl := 1.25 if crit else 0.9
	return {"node": label, "ttl": ttl, "max_ttl": ttl, "crit": crit, "age": 0.0}


## Pop-overshoot scale for a damage-number entry; call from main's loop.
static func damage_number_scale(age: float, crit: bool) -> float:
	var peak := 1.45 if crit else 1.22
	if age < 0.10:
		return lerpf(0.25, peak, age / 0.10)
	if age < 0.24:
		return lerpf(peak, 1.0, (age - 0.10) / 0.14)
	return 1.0


# ------------------------------------------------------------------- update
func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_advance_charge(delta)
	_advance_pops(delta)
	_advance_trails(delta)
	_advance_bursts(delta)
	_advance_flashes(delta)
	_advance_zones(delta)


func _advance_charge(delta: float) -> void:
	if _charge_root == null or not is_instance_valid(_charge_root):
		return
	_charge_t += delta
	# Beat 1: rings gather inward, staggered loop, faster as power rises.
	var speed := lerpf(0.9, 1.9, _charge_power)
	for entry in _charge_rings:
		var f: float = fmod(_charge_t * speed + float(entry.phase), 1.0)
		var s := lerpf(2.3, 0.38, f * f)
		entry.node.scale = Vector3.ONE * s
		entry.node.rotation.y += delta * (2.0 + 3.0 * _charge_power)
		entry.mat.albedo_color.a = sin(f * PI) * (0.35 + 0.6 * _charge_power)
	for mote in _charge_motes:
		mote.angle += delta * float(mote.speed) * (1.0 + _charge_power)
		mote.radius = move_toward(float(mote.radius), 0.30,
			delta * (0.9 + 1.6 * _charge_power))
		if float(mote.radius) <= 0.32:
			mote.radius = 2.0
		mote.node.position = Vector3(cos(mote.angle) * mote.radius,
			mote.y * (mote.radius / 2.0), sin(mote.angle) * mote.radius)
	# Beat 2: core swells with power + heartbeat pulse; full-charge flare.
	var pulse := 1.0 + sin(_charge_t * lerpf(6.0, 15.0, _charge_power)) * 0.10
	_core_scale = lerpf(0.35, 1.55, _charge_power) * pulse
	if _core:
		_core.scale = Vector3.ONE * _core_scale
	if _core_glow:
		_core_glow.scale = Vector3.ONE * (1.1 + 2.6 * _charge_power) * pulse
		_core_glow.modulate.a = 0.65 + 0.35 * _charge_power
	if _core_light:
		_core_light.light_energy = lerpf(1.0, 3.6, _charge_power) * pulse
	if _charge_power >= 0.99 and not _full_flash_done:
		_full_flash_done = true
		burst(_charge_root.position, _charge_kind, 0.7)


func _advance_pops(delta: float) -> void:
	for i in range(_pops.size() - 1, -1, -1):
		var pop: Dictionary = _pops[i]
		pop.t += delta
		var f: float = clampf(pop.t / pop.ttl, 0.0, 1.0)
		pop.ring.scale = Vector3.ONE * lerpf(1.9, 0.35, f)
		pop.ring_mat.albedo_color.a = 0.85 * (1.0 - f)
		pop.glow.scale = Vector3.ONE * lerpf(0.8, 2.6, f)
		pop.glow.modulate.a = 1.0 - f * 0.6
		if f >= 1.0:
			pop.node.queue_free()
			_pops.remove_at(i)


func _advance_trails(delta: float) -> void:
	for i in range(_trails.size() - 1, -1, -1):
		var trail: Dictionary = _trails[i]
		trail.ttl -= delta
		var alive: bool = is_instance_valid(trail.node) and trail.ttl > 0.0
		if is_instance_valid(trail.particles):
			trail.particles.emitting = alive
			if alive:
				trail.particles.position = trail.node.position
			elif trail.ttl <= -0.6:
				trail.particles.queue_free()
		if alive:
			trail.spawn_t -= delta
			if trail.spawn_t <= 0.0:
				trail.spawn_t = 0.035
				var ghost := _glow(trail.node.position, trail.kind, 2.5, 0.72)
				add_child(ghost)
				_ghosts.append({"node": ghost, "ttl": 0.34, "max_ttl": 0.34})
		elif trail.ttl <= -0.6:
			_trails.remove_at(i)
	for i in range(_ghosts.size() - 1, -1, -1):
		var ghost: Dictionary = _ghosts[i]
		ghost.ttl -= delta
		var f: float = clampf(ghost.ttl / ghost.max_ttl, 0.0, 1.0)
		if is_instance_valid(ghost.node):
			ghost.node.modulate.a = 0.72 * f
			ghost.node.scale = Vector3.ONE * lerpf(0.7, 2.5, f)
			if ghost.ttl <= 0.0:
				ghost.node.queue_free()
		if ghost.ttl <= 0.0:
			_ghosts.remove_at(i)


func _advance_bursts(delta: float) -> void:
	for i in range(_bursts.size() - 1, -1, -1):
		var b: Dictionary = _bursts[i]
		b.t += delta
		var f: float = clampf(b.t / b.ttl, 0.0, 1.0)
		if is_instance_valid(b.flash):
			b.flash.scale = Vector3.ONE * lerpf(1.2, 6.5, sqrt(f)) * b.size
			b.flash.modulate.a = 1.0 - f
		if is_instance_valid(b.ring):
			var rs: float = lerpf(0.5, 4.6, 1.0 - pow(1.0 - f, 2.0)) * b.size
			b.ring.scale = Vector3(rs, 1.0, rs)
			b.ring_mat.albedo_color.a = 0.9 * (1.0 - f)
		if is_instance_valid(b.light):
			b.light.light_energy = 4.5 * b.size * (1.0 - f)
		if f >= 1.0:
			for key in ["flash", "ring", "light"]:
				if is_instance_valid(b[key]):
					b[key].queue_free()
			_bursts.remove_at(i)


func _advance_flashes(delta: float) -> void:
	for i in range(_flashes.size() - 1, -1, -1):
		var entry: Dictionary = _flashes[i]
		entry.t += delta
		var f: float = clampf(entry.t / entry.ttl, 0.0, 1.0)
		entry.mat.albedo_color.a = 0.95 * (1.0 - f)
		if is_instance_valid(entry.root):
			# Flinch squash: fast compress, spring back with overshoot.
			var squash := sin(f * PI)
			var base: Vector3 = entry.base_scale
			entry.root.scale = Vector3(base.x * (1.0 + 0.10 * squash),
				base.y * (1.0 - 0.14 * squash),
				base.z * (1.0 + 0.10 * squash))
		if f >= 1.0:
			for m in entry.meshes:
				if is_instance_valid(m.mi):
					m.mi.material_overlay = m.prev
			if is_instance_valid(entry.root):
				entry.root.scale = entry.base_scale
			_flashes.remove_at(i)


func _advance_zones(delta: float) -> void:
	for i in range(_zones.size() - 1, -1, -1):
		var zone: Dictionary = _zones[i]
		zone.t += delta
		var remain: float = zone.ttl - zone.t
		var fade := clampf(remain / 0.7, 0.0, 1.0)
		var pulse := 0.85 + sin(zone.t * 7.0) * 0.15
		zone.disc_mat.albedo_color.a = 0.22 * fade * pulse
		zone.rim_mat.albedo_color.a = 0.75 * fade
		if is_instance_valid(zone.light):
			zone.light.light_energy = 1.5 * fade * pulse
		if is_instance_valid(zone.particles):
			zone.particles.emitting = remain > 0.35
		if remain <= 0.0:
			if is_instance_valid(zone.node):
				zone.node.queue_free()
			if is_instance_valid(zone.particles):
				zone.particles.queue_free()
			_zones.remove_at(i)


## Test/debug snapshot of every beat's live state.
func state() -> Dictionary:
	var ring_scale := -1.0
	var ring_alpha := 0.0
	if not _charge_rings.is_empty():
		ring_scale = _charge_rings[0].node.scale.x
		ring_alpha = _charge_rings[0].mat.albedo_color.a
	var flash_alpha := 0.0
	var flinch_y := 1.0
	if not _flashes.is_empty():
		flash_alpha = _flashes[0].mat.albedo_color.a
		if is_instance_valid(_flashes[0].root):
			flinch_y = _flashes[0].root.scale.y
	var burst_scale := 0.0
	var burst_alpha := 0.0
	if not _bursts.is_empty() and is_instance_valid(_bursts[-1].flash):
		burst_scale = _bursts[-1].flash.scale.x
		burst_alpha = _bursts[-1].flash.modulate.a
	return {
		"charging": _charge_root != null, "charge_kind": _charge_kind,
		"charge_power": _charge_power, "ring_scale": ring_scale,
		"ring_alpha": ring_alpha, "motes": _charge_motes.size(),
		"core_scale": _core_scale,
		"core_light": _core_light.light_energy if _core_light else 0.0,
		"trails": _trails.size(), "ghosts": _ghosts.size(),
		"bursts": _bursts.size(), "burst_scale": burst_scale,
		"burst_alpha": burst_alpha, "flashes": _flashes.size(),
		"flash_alpha": flash_alpha, "flinch_y": flinch_y,
		"zones": _zones.size(),
		"zone_kind": str(_zones[0].kind) if not _zones.is_empty() else "",
		"sounds": sound_log.duplicate(),
	}
