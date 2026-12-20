class_name CombatFX
extends RefCounted
## Bladebound combat FX + pure combat-logic helpers (Lane 4).
##
## All builders are static, Compatibility-renderer safe (CPUParticles3D,
## unshaded/additive materials, no GPU particles, no shaders), budgeted
## (see QUALITY_SCALE / per-effect caps) and auto-free unless documented
## persistent. The parent passed in must be inside the tree for auto-free
## timers; builders still return the node if it is not.
##
## Coordinator usage:
##   const CombatFX = preload("res://scripts/combat_fx.gd")  # or class_name
##   CombatFX.hit_spark(self, pos, dir)
##   var trail = CombatFX.weapon_trail(self, blade_tip, blade_base, color)
##   trail.start()  # on swing start; trail.stop() on swing end

## Global particle budget multiplier (settings quality): 0.4 low / 1.0 high.
static var quality_scale := 0.85  # UHD default; auto-quality overrides

const PARRY_WINDOW := 0.18          ## seconds after block press that parries
const PARRY_STAGGER := 1.6          ## enemy stagger seconds on parry
const DODGE_DURATION := 0.42
const DODGE_IFRAME_START := 0.04
const DODGE_IFRAME_END := 0.34
const COMBO_WINDOW := 2.6           ## seconds before combo rank decays away

const STATUS_COLORS := {
	"burn": Color(1.0, 0.45, 0.12), "freeze": Color(0.55, 0.85, 1.0),
	"poison": Color(0.45, 0.95, 0.35), "stun": Color(1.0, 0.9, 0.35),
}
const STATUS_ICONS := {"burn": "🔥", "freeze": "❄", "poison": "☠", "stun": "✦"}
const STATUS_NAMES := {"burn": "Burning", "freeze": "Frozen",
	"poison": "Poisoned", "stun": "Stunned"}


static func _budget(n: int) -> int:
	return maxi(2, int(round(n * clampf(quality_scale, 0.15, 1.5))))


static func _auto_free(node: Node, ttl: float) -> void:
	if ttl > 0.0 and node.is_inside_tree():
		node.get_tree().create_timer(ttl).timeout.connect(
			func() -> void: if is_instance_valid(node): node.queue_free())


static func _particle_mat(color: Color, tex_path := "") -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = color
	m.no_depth_test = false
	if tex_path != "" and ResourceLoader.exists(tex_path):
		m.albedo_texture = load(tex_path)
	return m


static func _burst(parent: Node, pos: Vector3, color: Color, amount: int,
		lifetime: float, velocity: float, spread: float, direction: Vector3,
		gravity: Vector3, size: float, tex := "res://assets/vfx/spark_05.png",
		one_shot := true) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = _budget(amount)
	p.lifetime = lifetime
	p.one_shot = one_shot
	p.explosiveness = 0.9 if one_shot else 0.0
	p.direction = direction
	p.spread = spread
	p.initial_velocity_min = velocity * 0.45
	p.initial_velocity_max = velocity
	p.gravity = gravity
	p.damping_min = 1.5
	p.damping_max = 3.5
	p.scale_amount_min = size * 0.55
	p.scale_amount_max = size
	p.color = color
	var quad := QuadMesh.new()
	quad.size = Vector2(0.55, 0.55)
	quad.material = _particle_mat(color, tex)
	p.mesh = quad
	parent.add_child(p)
	p.emitting = true
	if one_shot:
		_auto_free(p, lifetime + 0.45)
	return p


static func _ring(parent: Node, pos: Vector3, color: Color, radius: float,
		ttl: float, grow: float, flat := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.86
	torus.outer_radius = radius
	torus.rings = 40
	torus.ring_segments = 6
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = color
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	torus.material = m
	mi.mesh = torus
	mi.position = pos
	if not flat:
		mi.rotation_degrees.x = 90.0
	parent.add_child(mi)
	if mi.is_inside_tree() and ttl > 0.0:
		var tw := mi.create_tween().set_parallel(true)
		tw.tween_property(mi, "scale", Vector3.ONE * grow, ttl) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(m, "albedo_color:a", 0.0, ttl)
		tw.chain().tween_callback(mi.queue_free)
	return mi


# ---------------------------------------------------------------- weapon trail
## Juicy sword swipe (all melee): glowing crescent arc ribbon.
##   1. trace blade tip path  - tip+hilt markers sampled every frame,
##      sub-stepped when the tip moves fast so the arc stays smooth
##   2. arc ribbon tip-to-hilt - triangle strip, tip edge + hilt edge
##   3. mesh UVs              - u: tail 0 -> head 1, v: hilt 0 -> tip 1
##   4. fade tail alpha zero  - vertex alpha pow-fades and the oldest
##      point is forced to alpha exactly 0; points also age out
##   5. slash texture x-panning mask shader (sword_swipe.gdshader):
##      wispy streak texture panned along u, additive glowing crescent
## Call start(duration) on swing start; auto-stops + fades + frees.
## advance(delta) is the testable state machine (no lambdas/threads).
const SWIPE_SHADER := preload("res://assets/vfx/sword_swipe.gdshader")
static var _slash_tex: ImageTexture

## Procedural slash streak mask (white wisps on black), generated once.
## x = along the arc (panned by the shader), y = hilt -> tip.
static func slash_texture() -> ImageTexture:
	if _slash_tex:
		return _slash_tex
	var w := 256
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		var v := float(y) / float(h - 1)  # 0 hilt -> 1 tip
		for x in w:
			var u := float(x) / float(w - 1)
			# Layered sine streaks, stretched along x, wispy in y.
			var streak := 0.5 + 0.5 * sin(u * 44.0 + sin(v * 9.0) * 2.4)
			streak *= 0.55 + 0.45 * sin(u * 13.0 - v * 5.0)
			var taper := sin(PI * clampf(v, 0.02, 0.98))
			var val := clampf(pow(streak, 1.1) * taper * 1.9, 0.0, 1.0)
			img.set_pixel(x, y, Color(val, val, val))
	_slash_tex = ImageTexture.create_from_image(img)
	return _slash_tex


## Blade length (m, handslot local +Y) per weapon kind.
static func blade_length(kind: String) -> float:
	return float({"dagger": 0.85, "dual": 0.85, "sword": 1.4,
		"katana": 1.55, "greatsword": 1.8, "axe": 1.3, "mace": 1.15,
		"rapier": 1.5, "spear": 2.25, "glaive": 2.2,
		"scythe": 2.1}.get(kind, 1.4))


## Swipe tint per weapon kind / name keywords (ember, frost, umbral...).
static func swipe_color(kind: String, weapon_name := "") -> Color:
	var n := weapon_name.to_lower()
	if "ember" in n or "crimson" in n:
		return Color(1.0, 0.45, 0.16, 0.95)
	if "frost" in n or "crystal" in n or "glacial" in n:
		return Color(0.5, 0.85, 1.0, 0.95)
	if "umbral" in n or "night" in n:
		return Color(0.62, 0.42, 1.0, 0.95)
	if "tide" in n or "leaf" in n or "gale" in n:
		return Color(0.35, 0.95, 0.8, 0.95)
	if "rune" in n or "amethyst" in n:
		return Color(0.45, 0.9, 0.9, 0.95)
	if "sunspire" in n or "ornate" in n or "oathkeeper" in n:
		return Color(1.0, 0.82, 0.4, 0.95)
	return Color(0.42, 0.72, 1.0, 0.94)


class WeaponTrail:
	extends MeshInstance3D
	var tip: Node3D
	var base: Node3D  # hilt marker
	var color := Color(0.75, 0.9, 1.0, 0.9)
	var max_points := 30
	var lifetime := 0.24       # s a traced point lives (tail age-out)
	var keep_alive := false
	var _points: Array = []    # [{tip, base, age}] head first
	var _active := false
	var _time_left := 0.0      # swing duration remaining (auto-stop)
	var _fade := 1.0
	var _mat: ShaderMaterial
	# Test/debug readback of the last built ribbon.
	var dbg_points := 0
	var dbg_vertices := 0
	var dbg_tail_alpha := -1.0
	var dbg_head_uv := Vector2.ZERO
	var dbg_tail_uv := Vector2.ZERO
	var dbg_tip_path := 0.0    # total traced tip path length (m)

	func _init(p_tip: Node3D, p_base: Node3D, p_color: Color) -> void:
		tip = p_tip
		base = p_base
		color = p_color
		top_level = true  # vertices are world-space
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		custom_aabb = AABB(Vector3(-500, -500, -500),
			Vector3(1000, 1000, 1000))
		_mat = ShaderMaterial.new()
		_mat.shader = CombatFX.SWIPE_SHADER
		_mat.set_shader_parameter("slash_tex", CombatFX.slash_texture())
		_mat.set_shader_parameter("swipe_tint", color)
		_mat.set_shader_parameter("pan_speed", 2.6)
		_mat.set_shader_parameter("glow", 2.6)
		_mat.set_shader_parameter("fade", 1.0)
		material_override = _mat
		mesh = ImmediateMesh.new()

	func start(duration := 0.34) -> void:
		_active = true
		_time_left = duration
		_fade = 1.0
		_points.clear()
		dbg_tip_path = 0.0
		visible = true
		_sample(1.0)  # seed the head immediately

	func stop() -> void:
		_active = false

	func is_active() -> bool:
		return _active

	## Step 1: trace the blade tip path (tip + hilt, world space).
	## Fast swings are sub-stepped so the ribbon never chords across.
	func _sample(weight: float) -> void:
		if not (is_instance_valid(tip) and is_instance_valid(base)):
			return
		var tip_pos := tip.global_position
		var base_pos := base.global_position
		if not _points.is_empty():
			var prev: Vector3 = _points[0].tip
			var moved := tip_pos.distance_to(prev)
			if moved < 0.015:
				return  # blade barely moved: no new arc segment
			dbg_tip_path += moved
			var steps := clampi(int(moved / 0.16), 1, 5)
			for i in range(steps - 1, 0, -1):
				var f := float(i) / float(steps)
				_push(prev.lerp(tip_pos, 1.0 - f),
					(_points[0].base as Vector3).lerp(base_pos, 1.0 - f),
					weight)
		_push(tip_pos, base_pos, weight)

	func _push(tip_pos: Vector3, base_pos: Vector3, weight: float) -> void:
		_points.push_front({"tip": tip_pos, "base": base_pos,
			"age": 0.0, "w": weight})
		while _points.size() > max_points:
			_points.pop_back()

	func _process(delta: float) -> void:
		advance(delta)

	func advance(delta: float) -> void:
		if _active:
			_time_left -= delta
			_sample(1.0)
			if _time_left <= 0.0:
				_active = false
		else:
			_fade -= delta * 6.0
			if _fade <= 0.0:
				if keep_alive:
					visible = false
					_points.clear()
					_rebuild()
				else:
					queue_free()
				return
		for pt in _points:
			pt.age += delta
		while not _points.is_empty() \
				and float(_points[-1].age) > lifetime:
			_points.pop_back()
		if _mat:
			_mat.set_shader_parameter("fade", clampf(_fade, 0.0, 1.0))
		_rebuild()

	## Steps 2-4: arc ribbon tip-to-hilt, UVs, tail alpha exactly 0.
	func _rebuild() -> void:
		var im := mesh as ImmediateMesh
		im.clear_surfaces()
		dbg_points = _points.size()
		dbg_vertices = 0
		dbg_tail_alpha = 0.0
		if _points.size() < 2:
			return
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var n := _points.size()
		for i in n:
			var t := float(i) / float(n - 1)  # 0 head -> 1 tail
			var u := 1.0 - t                  # UV.x tail 0 -> head 1
			var age_fade := clampf(1.0 - float(_points[i].age)
				/ lifetime, 0.0, 1.0)
			# Tail alpha zero: pow fade, oldest point forced to 0.
			var a := color.a * pow(1.0 - t, 0.55) * sqrt(age_fade)
			if i == n - 1:
				a = 0.0
			if i == 0:
				dbg_head_uv = Vector2(u, 1.0)
			if i == n - 1:
				dbg_tail_uv = Vector2(u, 1.0)
				dbg_tail_alpha = a
			# Tip vertex (v=1, full alpha) then hilt vertex (v=0).
			im.surface_set_color(Color(color.r, color.g, color.b, a))
			im.surface_set_uv(Vector2(u, 1.0))
			im.surface_add_vertex(_points[i].tip)
			im.surface_set_color(Color(color.r, color.g, color.b,
				a * 0.8))
			im.surface_set_uv(Vector2(u, 0.0))
			im.surface_add_vertex(_points[i].base)
			dbg_vertices += 2
		im.surface_end()


static func weapon_trail(parent: Node, tip: Node3D, base: Node3D,
		color := Color(0.75, 0.9, 1.0, 0.9)) -> WeaponTrail:
	var trail := WeaponTrail.new(tip, base, color)
	parent.add_child(trail)
	return trail


## Spawn + start a swipe in one call (every melee swing uses this).
static func spawn_swipe(parent: Node, tip: Node3D, hilt: Node3D,
		color: Color, duration := 0.34,
		lifetime := 0.24) -> WeaponTrail:
	var trail := weapon_trail(parent, tip, hilt, color)
	trail.lifetime = lifetime
	trail.start(duration)
	return trail


# ------------------------------------------------------------------ hit feedback
static func hit_spark(parent: Node, pos: Vector3, dir := Vector3.UP,
		color := Color(1.0, 0.85, 0.45), heavy := false) -> CPUParticles3D:
	return _burst(parent, pos, color, 26 if heavy else 14, 0.38,
		6.5 if heavy else 4.5, 65.0, dir.normalized() if dir.length() > 0.01 else Vector3.UP,
		Vector3(0, -9, 0), 0.5 if heavy else 0.36)


static func block_spark(parent: Node, pos: Vector3, dir := Vector3.UP) -> CPUParticles3D:
	return _burst(parent, pos, Color(1.0, 0.92, 0.6), 18, 0.3, 5.0, 80.0,
		dir.normalized() if dir.length() > 0.01 else Vector3.UP,
		Vector3(0, -7, 0), 0.34)


## Expanding flash ring + sparks; face the attacker with `facing`.
static func parry_flash(parent: Node, pos: Vector3, facing := Vector3.FORWARD) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	_ring(root, Vector3.ZERO, Color(1.0, 0.95, 0.65, 0.95), 0.85, 0.32, 2.1, false)
	_burst(root, Vector3.ZERO, Color(1.0, 0.95, 0.7), 30, 0.42, 7.0, 90.0,
		facing.normalized() if facing.length() > 0.01 else Vector3.FORWARD,
		Vector3(0, -5, 0), 0.42, "res://assets/vfx/flare_01.png")
	_auto_free(root, 0.9)
	return root


static func crit_burst(parent: Node, pos: Vector3, dir := Vector3.UP) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	_burst(root, Vector3.ZERO, Color(1.0, 0.78, 0.25), 34, 0.5, 8.0, 100.0,
		dir.normalized() if dir.length() > 0.01 else Vector3.UP,
		Vector3(0, -8, 0), 0.55, "res://assets/vfx/star_01.png")
	_ring(root, Vector3.ZERO, Color(1.0, 0.8, 0.3, 0.9), 0.7, 0.3, 2.4, false)
	_auto_free(root, 1.0)
	return root


static func heal_sparkle(parent: Node, pos: Vector3) -> CPUParticles3D:
	return _burst(parent, pos, Color(0.55, 1.0, 0.65, 0.9), 26, 0.9, 1.6, 35.0,
		Vector3.UP, Vector3(0, 1.8, 0), 0.4, "res://assets/vfx/magic_01.png")


static func level_up_burst(parent: Node, pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	_burst(root, Vector3(0, 0.3, 0), Color(1.0, 0.88, 0.45), 56, 1.0, 6.5, 26.0,
		Vector3.UP, Vector3(0, 2.2, 0), 0.8, "res://assets/vfx/star_01.png")
	_ring(root, Vector3(0, 0.12, 0), Color(1.0, 0.88, 0.45, 0.9), 1.1, 0.7, 2.6)
	_ring(root, Vector3(0, 0.12, 0), Color(1.0, 0.95, 0.7, 0.7), 0.7, 0.9, 3.2)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.0, 0)
	light.light_color = Color(1.0, 0.88, 0.45)
	light.light_energy = 3.2
	light.omni_range = 12.0
	root.add_child(light)
	if root.is_inside_tree():
		root.create_tween().tween_property(light, "light_energy", 0.0, 0.8)
	_auto_free(root, 1.6)
	return root


## Dust kicked along the roll/dash direction. Call repeatedly or once with
## a longer lifetime; `dir` is travel direction (dust trails behind).
static func dodge_dust(parent: Node, pos: Vector3, dir: Vector3) -> CPUParticles3D:
	var back := -dir.normalized() if dir.length() > 0.01 else Vector3.BACK
	return _burst(parent, pos + Vector3(0, 0.25, 0), Color(0.85, 0.8, 0.7, 0.55),
		20, 0.6, 2.6, 55.0, back + Vector3.UP * 0.35, Vector3(0, 0.6, 0), 0.85,
		"res://assets/vfx/smoke_04.png")


static func landing_dust(parent: Node, pos: Vector3, fall_speed := 8.0) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var power := clampf(fall_speed / 14.0, 0.35, 1.6)
	_burst(root, Vector3(0, 0.2, 0), Color(0.85, 0.8, 0.7, 0.6),
		int(16 * power) + 6, 0.55, 3.4 * power, 78.0, Vector3.UP,
		Vector3(0, 0.5, 0), 0.8, "res://assets/vfx/smoke_04.png")
	_ring(root, Vector3(0, 0.06, 0), Color(0.9, 0.85, 0.75, 0.5), 0.8, 0.45, 2.2 * power)
	_auto_free(root, 1.1)
	return root


# ---------------------------------------------------------------- status effects
## Persistent status visual (particles + floating icon label). Free it with
## stop_status() when the effect ends, or pass duration > 0 to auto-free.
static func status_effect(parent: Node, pos: Vector3, kind: String,
		duration := 0.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Status_" + kind
	root.position = pos
	parent.add_child(root)
	var color: Color = STATUS_COLORS.get(kind, Color.WHITE)
	match kind:
		"burn":
			_burst(root, Vector3(0, 0.7, 0), color, 30, 0.7, 1.8, 30.0, Vector3.UP,
				Vector3(0, 2.6, 0), 0.65, "res://assets/vfx/flame_01.png", false)
		"freeze":
			_burst(root, Vector3(0, 0.9, 0), color, 22, 0.9, 0.7, 120.0, Vector3.UP,
				Vector3(0, -0.8, 0), 0.45, "res://assets/vfx/circle_05.png", false)
			_ring(root, Vector3(0, 0.08, 0), Color(color, 0.55), 0.75, 0.0, 1.0)
		"poison":
			_burst(root, Vector3(0, 0.6, 0), color, 20, 1.1, 1.0, 45.0, Vector3.UP,
				Vector3(0, 1.4, 0), 0.5, "res://assets/vfx/smoke_04.png", false)
		"stun":
			_burst(root, Vector3(0, 1.95, 0), color, 14, 0.8, 1.1, 90.0, Vector3.UP,
				Vector3.ZERO, 0.4, "res://assets/vfx/star_01.png", false)
		_:
			_burst(root, Vector3(0, 0.9, 0), color, 16, 0.8, 1.2, 60.0, Vector3.UP,
				Vector3.ZERO, 0.45, "res://assets/vfx/magic_03.png", false)
	root.add_child(status_icon_label(kind, Vector3(0, 2.35, 0)))
	if duration > 0.0:
		_auto_free(root, duration)
	return root


static func status_icon_label(kind: String, offset := Vector3(0, 2.35, 0)) -> Label3D:
	var label := Label3D.new()
	label.text = "%s %s" % [STATUS_ICONS.get(kind, "✦"), STATUS_NAMES.get(kind, kind)]
	label.font_size = 64
	label.pixel_size = 0.006
	label.modulate = STATUS_COLORS.get(kind, Color.WHITE)
	label.outline_size = 10
	label.outline_modulate = Color(0, 0, 0, 0.85)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = offset
	return label


static func stop_status(node: Node) -> void:
	if is_instance_valid(node):
		node.queue_free()


# -------------------------------------------------------------------- boss aura
class BossAura:
	extends Node3D
	var ring: MeshInstance3D
	var particles: CPUParticles3D
	var light: OmniLight3D
	var _t := 0.0
	var base_energy := 1.6

	func _process(delta: float) -> void:
		_t += delta
		if ring:
			ring.rotation.y += delta * 0.9
			var s := 1.0 + sin(_t * 2.4) * 0.05
			ring.scale = Vector3(s, 1.0, s)
		if light:
			light.light_energy = base_energy * (0.85 + 0.3 * sin(_t * 3.1))

	func set_enraged(on: bool) -> void:
		base_energy = 2.8 if on else 1.6
		if particles:
			particles.amount = CombatFX._budget(64 if on else 40)


## Persistent aura: rotating ground ring + rising particles + pulsing light.
## Parent it to the boss node (pos = local offset). Free when boss dies.
static func boss_aura(parent: Node, pos := Vector3.ZERO,
		color := Color(1.0, 0.4, 0.25), radius := 2.2) -> BossAura:
	var aura := BossAura.new()
	aura.position = pos
	parent.add_child(aura)
	aura.ring = _ring(aura, Vector3(0, 0.1, 0), Color(color, 0.8), radius, 0.0, 1.0)
	aura.particles = _burst(aura, Vector3(0, 0.4, 0), Color(color, 0.85), 40, 1.2,
		2.2, 38.0, Vector3.UP, Vector3(0, 1.6, 0), 0.6,
		"res://assets/vfx/flame_03.png", false)
	aura.particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	aura.particles.emission_sphere_radius = radius * 0.7
	aura.light = OmniLight3D.new()
	aura.light.position = Vector3(0, 1.8, 0)
	aura.light.light_color = color
	aura.light.light_energy = aura.base_energy
	aura.light.omni_range = radius * 4.5
	aura.add_child(aura.light)
	return aura


# --------------------------------------------------------------- dash afterimage
static func ghost_material(color := Color(0.55, 0.85, 1.0), alpha := 0.45) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Transparent duplicate of every MeshInstance3D under `source`, frozen at
## its current pose/transform, fading out over ttl. Call every 0.03-0.05 s
## during a dash for a trail of ghosts.
static func spawn_afterimage(parent: Node, source: Node3D,
		color := Color(0.55, 0.85, 1.0), ttl := 0.35) -> Node3D:
	var root := Node3D.new()
	root.global_transform = source.global_transform if source.is_inside_tree() else source.transform
	parent.add_child(root)
	var mat := ghost_material(color)
	_copy_meshes(source, source, root, mat)
	if root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_property(mat, "albedo_color:a", 0.0, ttl)
		tw.tween_callback(root.queue_free)
	return root


static func _copy_meshes(node: Node, source_root: Node3D, into: Node3D,
		mat: Material) -> void:
	if node is MeshInstance3D:
		var dup := MeshInstance3D.new()
		dup.mesh = (node as MeshInstance3D).mesh
		dup.material_override = mat
		dup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if node.is_inside_tree() and source_root.is_inside_tree():
			dup.transform = source_root.global_transform.affine_inverse() \
				* (node as Node3D).global_transform
		else:
			dup.transform = (node as Node3D).transform
		into.add_child(dup)
	for child in node.get_children():
		_copy_meshes(child, source_root, into, mat)


# ==================================================================== LOGIC ====
## Style rank from combo hits + accumulated score. Thresholds tuned so a
## 3-hit sword combo alone reaches C; sustained aggression reaches S.
static func rank_for(hits: int, score: float) -> String:
	var v := hits * 10.0 + score
	if v >= 420.0: return "S"
	if v >= 260.0: return "A"
	if v >= 150.0: return "B"
	if v >= 70.0: return "C"
	return "D"


static func rank_color(rank: String) -> Color:
	return {"D": Color(0.75, 0.78, 0.85), "C": Color(0.55, 0.9, 0.6),
		"B": Color(0.45, 0.75, 1.0), "A": Color(1.0, 0.75, 0.3),
		"S": Color(1.0, 0.45, 0.35)}.get(rank, Color.WHITE)


static func rank_multiplier(rank: String) -> float:
	return {"D": 1.0, "C": 1.05, "B": 1.12, "A": 1.2, "S": 1.35}.get(rank, 1.0)


## Stateful combo tracker (one per player). Feed hits with elapsed time;
## call tick() each frame to decay. Pure logic, no nodes.
class ComboTracker:
	extends RefCounted
	var hits := 0
	var score := 0.0
	var best_rank := "D"
	var _last_hit := -999.0

	func register_hit(now: float, damage: float, crit := false,
			kill := false) -> Dictionary:
		if now - _last_hit > CombatFX.COMBO_WINDOW:
			hits = 0
			score = 0.0
		_last_hit = now
		hits += 1
		score += damage * (2.0 if crit else 1.0) + (40.0 if kill else 0.0)
		var rank_name := CombatFX.rank_for(hits, score)
		if "DCBAS".find(rank_name) > "DCBAS".find(best_rank):
			best_rank = rank_name
		return {"hits": hits, "score": score, "rank": rank_name,
			"multiplier": CombatFX.rank_multiplier(rank_name)}

	func tick(now: float) -> bool:  # returns true if combo just expired
		if hits > 0 and now - _last_hit > CombatFX.COMBO_WINDOW:
			hits = 0
			score = 0.0
			return true
		return false

	func time_left(now: float) -> float:
		return clampf(CombatFX.COMBO_WINDOW - (now - _last_hit), 0.0,
			CombatFX.COMBO_WINDOW)

	func rank() -> String:
		return CombatFX.rank_for(hits, score)

	## Everything the combo HUD needs in one call (Lane R2): timer
	## fraction for the decay bar, rank, damage multiplier and
	## progress toward the next rank so the UI can show a goal.
	func ui_data(now: float) -> Dictionary:
		var left := time_left(now)
		var rank_name := rank()
		var value := hits * 10.0 + score
		var thresholds := [70.0, 150.0, 260.0, 420.0]
		var names := ["C", "B", "A", "S"]
		var next_rank := ""
		var progress := 1.0
		var floor_v := 0.0
		for i in thresholds.size():
			if value < thresholds[i]:
				next_rank = names[i]
				progress = clampf((value - floor_v)
					/ maxf(thresholds[i] - floor_v, 1.0), 0.0, 1.0)
				break
			floor_v = thresholds[i]
		return {"hits": hits, "score": score, "rank": rank_name,
			"multiplier": CombatFX.rank_multiplier(rank_name),
			"time_left": left, "frac": left / CombatFX.COMBO_WINDOW,
			"visible": hits >= 2 and left > 0.0,
			"next_rank": next_rank, "progress_to_next": progress,
			"best_rank": best_rank}


## True if a hit landing at hit_time is parried by a block pressed at
## block_press_time (fresh press only — holding block does not parry).
static func is_parry(block_press_time: float, hit_time: float,
		window := PARRY_WINDOW) -> bool:
	var dt := hit_time - block_press_time
	return dt >= 0.0 and dt <= window


## Full block resolution: {result: parry|block|hit, damage_mult, stagger}
static func resolve_block(blocking: bool, block_press_time: float,
		hit_time: float, shield_reduction := 0.78) -> Dictionary:
	if blocking and is_parry(block_press_time, hit_time):
		return {"result": "parry", "damage_mult": 0.0, "stagger": PARRY_STAGGER}
	if blocking:
		return {"result": "block", "damage_mult": 1.0 - shield_reduction,
			"stagger": 0.0}
	return {"result": "hit", "damage_mult": 1.0, "stagger": 0.0}


## Dodge-roll phase at elapsed seconds since roll start.
static func dodge_phase(elapsed: float) -> Dictionary:
	if elapsed < 0.0 or elapsed > DODGE_DURATION:
		return {"phase": "none", "invulnerable": false, "speed_mult": 1.0}
	var inv := elapsed >= DODGE_IFRAME_START and elapsed <= DODGE_IFRAME_END
	var speed := 2.1 if elapsed < DODGE_DURATION * 0.55 else 1.15
	return {"phase": "roll", "invulnerable": inv, "speed_mult": speed,
		"progress": elapsed / DODGE_DURATION}


static func dodge_invulnerable(elapsed: float) -> bool:
	return bool(dodge_phase(elapsed).invulnerable)


## Hit-stop seconds + camera shake (0..1) + knockback scale for a hit.
static func impact_feel(damage: float, crit := false, kill := false,
		boss_target := false) -> Dictionary:
	var w := clampf(damage / 60.0, 0.0, 1.6)
	if crit: w *= 1.5
	if kill: w *= 1.4
	return {
		"hitstop": clampf(0.02 + w * 0.045, 0.0, 0.11) if damage >= 18.0 else 0.0,
		"shake": clampf(0.08 + w * 0.4, 0.0, 0.85),
		"knockback_mult": (0.3 if boss_target else 1.0) * clampf(0.7 + w * 0.6, 0.7, 1.9),
	}


## Pure enemy-AI decision. ctx keys (all optional except dist):
##   dist, hp_frac, home_dist, aggro_range=17, leash_range=42, attack_range=1.7,
##   attack_cd, ranged=false, preferred_range=11, telegraph_time=0.9,
##   telegraph_elapsed=-1 (set while winding up), allies_near=0, pack_index=0,
##   pack_size=1, flee_threshold=0.18, stunned=false, boss=false, enraged=false
## Returns {state, speed_mult, face_player, slot_angle} where state is one of
## stunned|flee|leash_return|patrol|chase|pack_flank|attack|
## ranged_telegraph|ranged_fire|ranged_kite.
static func decide_enemy_state(ctx: Dictionary) -> Dictionary:
	var dist: float = ctx.get("dist", 999.0)
	var hp_frac: float = ctx.get("hp_frac", 1.0)
	var aggro: float = ctx.get("aggro_range", 26.0 if ctx.get("boss", false) else 17.0)
	var leash: float = ctx.get("leash_range", 46.0)
	var home_dist: float = ctx.get("home_dist", 0.0)
	var out := {"state": "patrol", "speed_mult": 0.35, "face_player": false,
		"slot_angle": 0.0}
	if ctx.get("stunned", false):
		out.state = "stunned"; out.speed_mult = 0.0; return out
	if home_dist > leash and dist > aggro * 0.6:
		out.state = "leash_return"; out.speed_mult = 1.15; return out
	if dist > aggro:
		return out  # patrol / idle around home
	out.face_player = true
	if hp_frac <= float(ctx.get("flee_threshold", 0.18)) and not ctx.get("boss", false):
		out.state = "flee"; out.speed_mult = 1.35; return out
	if ctx.get("ranged", false):
		var pref: float = ctx.get("preferred_range", 11.0)
		var tele: float = ctx.get("telegraph_elapsed", -1.0)
		if tele >= 0.0:
			out.state = "ranged_fire" if tele >= float(ctx.get("telegraph_time", 0.9)) \
				else "ranged_telegraph"
			out.speed_mult = 0.0
			return out
		if dist < pref * 0.55:
			out.state = "ranged_kite"; out.speed_mult = 1.1; return out
		if float(ctx.get("attack_cd", 0.0)) <= 0.0 and dist <= pref * 1.6:
			out.state = "ranged_telegraph"; out.speed_mult = 0.0; return out
		out.state = "chase"; out.speed_mult = 0.9; return out
	var attack_range: float = ctx.get("attack_range", 2.9 if ctx.get("boss", false) else 1.7)
	if dist <= attack_range and float(ctx.get("attack_cd", 0.0)) <= 0.0:
		out.state = "attack"; out.speed_mult = 0.0; return out
	var pack_size: int = ctx.get("pack_size", 1)
	if pack_size > 1 and dist > attack_range and dist < aggro * 0.8:
		out.state = "pack_flank"
		out.speed_mult = 1.0
		out.slot_angle = TAU * float(ctx.get("pack_index", 0)) / float(pack_size)
		return out
	out.state = "chase"
	out.speed_mult = 1.3 if ctx.get("enraged", false) else 1.0
	return out


## World offset for pack member i of n around the player (flank slots).
static func pack_slot_offset(index: int, count: int, radius: float,
		player_facing_yaw: float) -> Vector3:
	if count <= 1:
		return Vector3(sin(player_facing_yaw), 0, cos(player_facing_yaw)) * radius
	var a := player_facing_yaw + TAU * float(index) / float(count)
	return Vector3(sin(a), 0, cos(a)) * radius


static func flee_direction(enemy_pos: Vector3, player_pos: Vector3,
		home_pos: Vector3) -> Vector3:
	var away := enemy_pos - player_pos
	away.y = 0
	var home := home_pos - enemy_pos
	home.y = 0
	var dir := away.normalized() * 0.75 + home.normalized() * 0.45
	return dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD


## 0..1 telegraph progress + whether the shot should release this frame.
static func telegraph_progress(elapsed: float, duration := 0.9) -> Dictionary:
	var p := clampf(elapsed / maxf(duration, 0.01), 0.0, 1.0)
	return {"progress": p, "release": p >= 1.0,
		"flash": p > 0.75 and fmod(elapsed * 10.0, 2.0) < 1.0}


# =============================================== LANE R2: combat feel ====
## Hit-stop profile by event kind. Duration is REAL seconds (the
## caller counts down unscaled); time_scale is how deep the freeze
## goes. Crits/kills/parries punch hardest; chip hits barely tick.
static func hitstop_profile(kind: String, damage := 0.0) -> Dictionary:
	match kind:
		"kill":
			return {"duration": 0.11, "time_scale": 0.05}
		"crit":
			return {"duration": 0.085, "time_scale": 0.08}
		"parry":
			return {"duration": 0.09, "time_scale": 0.10}
		"perfect_dodge":
			return {"duration": 0.34, "time_scale": 0.32}
		"block":
			return {"duration": 0.035, "time_scale": 0.22}
		"hurt":
			var w := clampf(damage / 45.0, 0.25, 1.4)
			return {"duration": 0.03 + w * 0.035,
				"time_scale": clampf(0.3 - w * 0.14, 0.08, 0.3)}
		"boss_hit":
			return {"duration": 0.05, "time_scale": 0.14}
		_:
			if damage < 14.0:
				return {"duration": 0.0, "time_scale": 1.0}
			var w2 := clampf(damage / 60.0, 0.0, 1.4)
			return {"duration": 0.025 + w2 * 0.04,
				"time_scale": clampf(0.24 - w2 * 0.1, 0.1, 0.24)}


## Trauma-based screen shake: impacts add trauma (0..1), amplitude is
## trauma^2 so small hits whisper and big hits slam, offset is smooth
## layered sine noise (no per-frame white-noise jitter) plus a
## directional kick that decays fast. Caller scales by the a11y
## camera-shake setting before applying.
class ShakeRig:
	extends RefCounted
	var trauma := 0.0
	var kick := Vector3.ZERO
	var _t := 0.0
	var _phases := [0.0, 2.1, 4.4, 1.3, 5.2, 3.0]

	func add(amount: float, dir := Vector3.ZERO) -> void:
		trauma = clampf(trauma + amount, 0.0, 1.0)
		if dir.length() > 0.01:
			kick += dir.normalized() * amount * 0.16

	## Advance + sample. Returns {offset: Vector3, roll: float}.
	func sample(delta: float, scale := 1.0) -> Dictionary:
		_t += delta * 34.0
		trauma = maxf(0.0, trauma - delta * 1.7)
		kick = kick.lerp(Vector3.ZERO, 1.0 - exp(-9.0 * delta))
		var amp := trauma * trauma * 0.30 * clampf(scale, 0.0, 1.5)
		var offset := Vector3(
			sin(_t + _phases[0]) + 0.6 * sin(_t * 1.7 + _phases[1]),
			sin(_t * 1.3 + _phases[2]) + 0.6 * sin(_t * 2.3 + _phases[3]),
			sin(_t * 0.9 + _phases[4])) * amp * 0.62
		return {"offset": offset + kick * clampf(scale, 0.0, 1.5),
			"roll": sin(_t * 1.1 + _phases[5]) * amp * 0.16,
			"trauma": trauma}


## Bearing of the attacker relative to the camera, for the damage
## direction indicator: 0 = straight ahead (top of screen),
## +PI/2 = from the right, PI = from behind. `hit_travel_dir` is
## the direction the hit travelled (attacker -> player), matching
## main.gd's _hurt_player(from_dir) convention.
static func damage_bearing(hit_travel_dir: Vector3, cam_yaw: float) -> float:
	var attacker := -hit_travel_dir
	attacker.y = 0.0
	if attacker.length() < 0.01:
		return 0.0
	attacker = attacker.normalized()
	var forward := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
	var right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
	return atan2(attacker.dot(right), attacker.dot(forward))


## Screen-space damage direction wedges around the crosshair.
## Pool of fading arcs; strongest recent hit wins per direction.
class DamageDirectionIndicator:
	extends Control
	var _hits: Array = []  # {angle, alpha, strength}

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func show_hit(angle: float, strength := 1.0) -> void:
		_hits.append({"angle": angle, "alpha": 1.0,
			"strength": clampf(strength, 0.25, 1.4)})
		while _hits.size() > 6:
			_hits.pop_front()
		queue_redraw()

	func active_count() -> int:
		return _hits.size()

	func _process(delta: float) -> void:
		if _hits.is_empty():
			return
		for i in range(_hits.size() - 1, -1, -1):
			_hits[i].alpha -= delta * 0.85
			if _hits[i].alpha <= 0.0:
				_hits.remove_at(i)
		queue_redraw()

	func _draw() -> void:
		if _hits.is_empty():
			return
		var centre := size * 0.5
		var radius := minf(size.x, size.y) * 0.30
		for h in _hits:
			# angle 0 = ahead = up on screen; rotate clockwise.
			var a := float(h.angle) - PI * 0.5
			var span := 0.62
			var col := Color(1.0, 0.22, 0.16,
				0.95 * float(h.alpha) * float(h.strength))
			draw_arc(centre, radius, a - span * 0.5, a + span * 0.5,
				24, col, 16.0, true)
			var tip := centre + Vector2(cos(a), sin(a)) * (radius + 16.0)
			var side := Vector2(-sin(a), cos(a)) * 11.0
			draw_colored_polygon(PackedVector2Array(
				[tip, tip - Vector2(cos(a), sin(a)) * 20.0 + side,
				tip - Vector2(cos(a), sin(a)) * 20.0 - side]), col)


## Combo HUD: rank letter, hit count, decay bar + next-rank progress.
## Feed ComboTracker.ui_data() each frame; pulses on new hits.
class ComboUI:
	extends Control
	var _data := {}
	var _pulse := 0.0
	var _last_hits := 0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(190, 118)
		size = Vector2(190, 118)

	func set_data(data: Dictionary) -> void:
		_data = data
		var hits := int(data.get("hits", 0))
		if hits > _last_hits:
			_pulse = 1.0
		_last_hits = hits
		visible = bool(data.get("visible", false))
		queue_redraw()

	func _process(delta: float) -> void:
		if _pulse > 0.0:
			_pulse = maxf(0.0, _pulse - delta * 4.5)
			queue_redraw()

	func _draw() -> void:
		if _data.is_empty() or not bool(_data.get("visible", false)):
			return
		var font := get_theme_default_font()
		var rank_name := str(_data.get("rank", "D"))
		var col := CombatFX.rank_color(rank_name)
		var frac := clampf(float(_data.get("frac", 0.0)), 0.0, 1.0)
		var fade := clampf(frac / 0.22, 0.25, 1.0)
		var scale := 1.0 + _pulse * 0.22
		# Rank letter (right-aligned block, no panel chrome).
		draw_string(font, Vector2(112, 62 * scale), rank_name,
			HORIZONTAL_ALIGNMENT_LEFT, -1, int(58 * scale),
			Color(col, fade))
		draw_string(font, Vector2(8, 40), "%d HITS" % int(_data.hits),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 30,
			Color(1, 0.97, 0.9, fade))
		var mult := float(_data.get("multiplier", 1.0))
		if mult > 1.0:
			draw_string(font, Vector2(8, 64), "x%.2f damage" % mult,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 17,
				Color(col, fade))
		# Decay bar: drains with the combo timer, reddens when low.
		var bar := Rect2(8, 76, 168, 9)
		draw_rect(bar, Color(0.05, 0.04, 0.06, 0.72 * fade))
		var bar_col := Color(0.95, 0.3, 0.2) if frac < 0.3 else col
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)),
			Color(bar_col, fade))
		# Next-rank progress sliver.
		var nxt := str(_data.get("next_rank", ""))
		if nxt != "":
			draw_string(font, Vector2(8, 104), "next rank %s" % nxt,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 15,
				Color(0.9, 0.86, 0.75, 0.85 * fade))
			draw_rect(Rect2(96, 94, 80, 6),
				Color(0.05, 0.04, 0.06, 0.72 * fade))
			draw_rect(Rect2(96, 94, 80.0 * clampf(
				float(_data.get("progress_to_next", 0.0)), 0.0, 1.0), 6),
				Color(col, fade))


# -------------------------------------------------- parry / dodge polish
## Parry quality tiers: a press in the last instant before impact is
## a perfect parry (longer stagger, stamina refund, riposte window).
static func parry_tier(block_press_time: float, hit_time: float) -> Dictionary:
	var dt := hit_time - block_press_time
	if dt < 0.0 or dt > PARRY_WINDOW:
		return {"tier": "none", "stagger": 0.0, "stamina_refund": 0.0,
			"riposte_window": 0.0}
	if dt <= 0.08:
		return {"tier": "perfect", "stagger": PARRY_STAGGER * 1.5,
			"stamina_refund": 18.0, "riposte_window": 2.2}
	return {"tier": "parry", "stagger": PARRY_STAGGER,
		"stamina_refund": 8.0, "riposte_window": 1.4}


## Perfect dodge: the hit would have landed in the first slice of
## the roll. Rewards a brief slow-mo + stamina refund.
static func perfect_dodge(dodge_elapsed: float) -> Dictionary:
	var perfect := dodge_elapsed >= 0.0 and dodge_elapsed <= 0.16
	return {"perfect": perfect,
		"stamina_refund": 14.0 if perfect else 0.0,
		"slowmo": hitstop_profile("perfect_dodge") if perfect else {}}


## Dodge may cancel attack recovery (not the swing itself) so the
## player is never locked into eating a telegraphed strike.
static func dodge_can_cancel(attack_timer: float) -> bool:
	return attack_timer <= 0.20


## Afterimage ghost cadence during a roll (seconds between spawns).
const DODGE_GHOST_INTERVAL := 0.045
