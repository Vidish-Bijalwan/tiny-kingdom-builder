class_name BBNodeFactory
extends RefCounted
## Node builders extracted from main.gd (structure round 2, Dec
## 2026): primitive meshes with the shared material cache, emissive
## materials, glow sprites, one-shot particle bursts, and the
## legacy HUD label/panel/bar builders. Bodies are verbatim from
## main.gd; the only changes are explicit parameters for what used
## to be member state -- the material cache Dictionary (owned by
## main, passed in so cached materials keep their lifetime) and
## the parent Node for bursts main added to itself. main.gd keeps
## same-name wrappers (_box, _sphere, _mat, ...) so the ~400 call
## sites are untouched. Shared meshes come from perf_core (B3
## dedup), panel/label styling from ui_kit -- read, never copied.
##
## Interface: static builders only, no state of its own.
##   grass_ramp() / mat(cache, color) / emissive(color, energy)
##   box(cache, parent, pos, size, color)
##   sphere(cache, parent, pos, radius, color)
##   glow_sprite(parent, pos, color, texture_path, size)
##   death_shards(parent, pos, color) / burst(parent, pos, color)
##   vfx_particles(parent, pos, color, texture_path, amount,
##       velocity, lifetime, spread, direction, gravity, scale)
##   label(parent, pos, size) / panel(parent, pos, size, bg)
##   make_bar(layer, pos, color, width, height) -> fill ColorRect
##   set_bar(fill, frac) / update_bar_ghost(fill, frac, delta)

const Perf = preload("res://scripts/perf_core.gd")
const UiKit = preload("res://scripts/ui_kit.gd")

static func grass_ramp() -> Gradient:
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.09, 0.26, 0.09))
	ramp.set_color(1, Color(0.26, 0.46, 0.19))
	return ramp


static func mat(cache: Dictionary, color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if cache.has(key):
		return cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	m.metallic_specular = 0.2
	cache[key] = m
	return m


static func box(cache: Dictionary, parent: Node, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Perf.shared_box(size)  # B3 dedup: one mesh per size
	mi.material_override = mat(cache, color)
	mi.position = pos
	if size.x * size.y * size.z < 0.08:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 190.0
	parent.add_child(mi)
	return mi


static func sphere(cache: Dictionary, parent: Node, pos: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Perf.shared_sphere(radius, 12, 6)  # B3 dedup
	mi.material_override = mat(cache, color)
	mi.position = pos
	mi.visibility_range_end = 160.0
	if radius < 0.35:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func emissive(color: Color, energy := 2.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func glow_sprite(parent: Node, pos: Vector3, color: Color,
		texture_path: String, size: float) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = load(texture_path)
	sprite.position = pos
	sprite.pixel_size = size / 512.0
	sprite.modulate = color
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.shaded = false
	sprite.no_depth_test = false
	parent.add_child(sprite)
	return sprite


static func death_shards(parent: Node, pos: Vector3, color: Color) -> void:
	var particles := CPUParticles3D.new()
	particles.position = pos
	particles.amount = 42
	particles.lifetime = 0.95
	particles.one_shot = true
	particles.explosiveness = 0.92
	particles.direction = Vector3.UP
	particles.spread = 180.0
	particles.initial_velocity_min = 1.6
	particles.initial_velocity_max = 4.2
	particles.gravity = Vector3(0, -5.5, 0)
	particles.angular_velocity_min = -540.0
	particles.angular_velocity_max = 540.0
	particles.color = color
	particles.visibility_aabb = AABB(Vector3(-4, -3, -4), Vector3(8, 8, 8))
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.16, 0.03, 0.1)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.6
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	particles.mesh = mesh
	parent.add_child(particles)
	particles.emitting = true
	parent.get_tree().create_timer(1.4).timeout.connect(particles.queue_free)


static func burst(parent: Node, pos: Vector3, color: Color) -> void:
	var particles := CPUParticles3D.new()
	particles.position = pos
	particles.visibility_aabb = AABB(Vector3(-4, -3, -4), Vector3(8, 8, 8))
	particles.amount = 22
	particles.lifetime = 0.55
	particles.one_shot = true
	particles.explosiveness = 0.9
	particles.direction = Vector3.UP
	particles.spread = 180.0
	particles.initial_velocity_min = 2.0
	particles.initial_velocity_max = 4.5
	particles.gravity = Vector3(0, -7, 0)
	particles.color = color
	var mesh := SphereMesh.new()
	mesh.radius = 0.08
	mesh.height = 0.16
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material = mat
	particles.mesh = mesh
	parent.add_child(particles)
	particles.emitting = true
	parent.get_tree().create_timer(0.9).timeout.connect(particles.queue_free)


var _sfx_cache := {}
var _step_timer := 0.0


static func vfx_particles(parent: Node, pos: Vector3, color: Color, texture_path: String,
		amount: int, velocity: float, lifetime: float, spread: float,
		direction: Vector3, gravity: Vector3, particle_scale: float) -> void:
	var particles := CPUParticles3D.new()
	particles.position = pos
	particles.amount = amount
	particles.lifetime = lifetime
	particles.one_shot = true
	particles.explosiveness = 0.85
	particles.direction = direction
	particles.spread = spread
	particles.initial_velocity_min = velocity * 0.5
	particles.initial_velocity_max = velocity
	particles.gravity = gravity
	particles.color = color
	particles.scale_amount_min = particle_scale * 0.6
	particles.scale_amount_max = particle_scale
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = color
	mat.albedo_texture = load(texture_path)
	quad.material = mat
	particles.mesh = quad
	parent.add_child(particles)
	particles.emitting = true
	parent.get_tree().create_timer(lifetime + 0.4).timeout.connect(particles.queue_free)


static func label(parent: Node, pos: Vector2, size: int) -> Label:
	# (shadow/outline applied below after creation)
	var label := Label.new()
	label.position = pos
	label.add_theme_font_override("font", UiKit.body_font())
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label


static func panel(parent: Node, pos: Vector2, size: Vector2,
		bg := Color(0.06, 0.08, 0.12, 0.78)) -> Panel:
	var panel := Panel.new()
	panel.position = pos
	panel.size = size
	# Ancient kit: parchment for light panels, tooled leather otherwise.
	panel.add_theme_stylebox_override("panel",
		UiKit.panel_style(false, bg.r > 0.5, clampf(bg.a, 0.35, 1.0)))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return panel


static func make_bar(layer: CanvasLayer, pos: Vector2, color: Color,
		width := 264.0, height := 16.0) -> ColorRect:
	var border := ColorRect.new()
	border.position = pos - Vector2(2, 2)
	border.size = Vector2(width + 4, height + 4)
	border.color = Color(0.05, 0.05, 0.08, 0.92)
	layer.add_child(border)
	var bg := ColorRect.new()
	bg.position = pos
	bg.size = Vector2(width, height)
	bg.color = Color(0.13, 0.12, 0.16, 0.88)
	layer.add_child(bg)
	var ghost := ColorRect.new()
	ghost.position = pos + Vector2(2, 2)
	ghost.size = Vector2(width - 4, height - 4)
	ghost.color = Color(0.98, 0.88, 0.6, 0.9)
	layer.add_child(ghost)
	var fill := ColorRect.new()
	fill.position = pos + Vector2(2, 2)
	fill.size = Vector2(width - 4, height - 4)
	fill.color = color
	fill.set_meta("full_width", width - 4)
	fill.set_meta("bg", bg)
	fill.set_meta("border", border)
	fill.set_meta("ghost", ghost)
	fill.set_meta("ghost_frac", 1.0)
	layer.add_child(fill)
	# Segment ticks.
	for i in range(1, 5):
		var tick := ColorRect.new()
		tick.position = pos + Vector2(width * i / 5.0, 1)
		tick.size = Vector2(2, height - 2)
		tick.color = Color(0.05, 0.05, 0.08, 0.55)
		layer.add_child(tick)
		fill.set_meta("tick%d" % i, tick)
	return fill


static func set_bar(fill: ColorRect, frac: float) -> void:
	if fill:
		fill.size.x = fill.get_meta("full_width") * clampf(frac, 0.0, 1.0)


static func update_bar_ghost(fill: ColorRect, frac: float, delta: float) -> void:
	if not fill or not fill.has_meta("ghost"):
		return
	var ghost_frac: float = fill.get_meta("ghost_frac")
	ghost_frac = move_toward(ghost_frac, clampf(frac, 0.0, 1.0), delta * 0.35)
	fill.set_meta("ghost_frac", ghost_frac)
	(fill.get_meta("ghost") as ColorRect).size.x = \
		fill.get_meta("full_width") * ghost_frac
