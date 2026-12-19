extends Node3D
## SurfaceFx — ground surface physics + feedback (round 4, Lane C).
##
## Coordinator integration (main.gd, ~6 lines):
##   const SurfaceFx = preload("res://scripts/surface_fx.gd")
##   var surface_fx = SurfaceFx.new()
##   # in _ready, after player + audio exist:
##   add_child(surface_fx)
##   surface_fx.setup(player, audio)
##   # movement: multiply target speed (next to slope_speed_factor):
##   speed *= surface_fx.speed_factor_at(player.position)
##   # per frame after position update (footsteps + landing, automatic):
##   surface_fx.update_movement(player.position, _smoothed_speed,
##       grounded, -player.global_transform.basis.z, vertical_vel, delta,
##       mounted)
##   # steep-slope slide, added to move_velocity before position += :
##   move_velocity += surface_fx.slope_slide(
##       Terrain.normal_at(player.position.x, player.position.z)) * delta
## Or drive events manually: on_footstep / on_hoofstep / on_land.
##
## Surfaces: sand|dirt|mud|grass|gravel|rock|snow|water|wood.
## Footstep audio uses the existing recorded variants (grass/stone/
## wood/water/leaves/mud in assets/audio/sfx) via AudioDirector when
## provided; surfaces without a recording are pitch/filter variants:
##   sand   = leaves @0.72 pitch (dry crunch)   snow = grass @0.58, -5 dB
##   gravel = stone  @1.28 pitch (small stones) dirt = mud @1.18 (dry pack)
##   rock   = stone  @0.95                      mud  = mud @0.92 (wet suck)
## Without an AudioDirector it falls back to its own pooled players.
##
## Budgets: footprints 1 MultiMesh draw (cap 120, fade ~20 s), dust
## pool 8 one-shot CPUParticles3D (<=28 particles each, only emitting
## on steps/landings), audio pool 6. No per-frame allocations: fade
## loop touches preallocated arrays and only runs while prints live.

const Terrain = preload("res://scripts/terrain.gd")

const MAX_PRINTS := 120
const PRINT_LIFE := 20.0
const PRINT_SURFACES := ["sand", "mud", "snow", "dirt"]
const SPEED_FACTOR := {
	"sand": 0.82, "mud": 0.72, "water": 0.65, "snow": 0.85,
	"gravel": 0.92, "dirt": 0.97, "grass": 1.0, "rock": 0.95,
	"wood": 1.0,
}
# surface -> [audio key, pitch, volume_db, dust colour, dust amount]
const SURFACE_FX := {
	"grass": ["footstep_grass", 1.0, 0.0, Color(0.45, 0.52, 0.30, 0.35), 5],
	"dirt": ["footstep_mud", 1.18, -2.0, Color(0.62, 0.50, 0.36, 0.55), 9],
	"sand": ["footstep_leaves", 0.72, -1.0, Color(0.85, 0.74, 0.52, 0.65), 14],
	"mud": ["footstep_mud", 0.92, 1.0, Color(0.30, 0.23, 0.16, 0.70), 10],
	"gravel": ["footstep_stone", 1.28, -3.0, Color(0.62, 0.60, 0.56, 0.45), 8],
	"rock": ["footstep_stone", 0.95, -2.0, Color(0.58, 0.57, 0.54, 0.30), 4],
	"snow": ["footstep_grass", 0.58, -5.0, Color(0.92, 0.95, 1.0, 0.75), 12],
	"water": ["footstep_water", 1.0, 0.0, Color(0.65, 0.82, 0.90, 0.70), 16],
	"wood": ["footstep_wood", 1.0, -1.0, Color(0.60, 0.50, 0.38, 0.25), 3],
}
const SFX_FILES := {
	"footstep_grass": ["footstep_grass_000.ogg", "footstep_grass_001.ogg",
		"footstep_grass_002.ogg", "footstep_grass_003.ogg",
		"footstep_grass_004.ogg"],
	"footstep_stone": ["footstep_stone_0.ogg", "footstep_stone_1.ogg"],
	"footstep_wood": ["footstep_wood_0.ogg", "footstep_wood_1.ogg",
		"footstep_wood_2.ogg"],
	"footstep_water": ["footstep_water_0.ogg", "footstep_water_1.ogg"],
	"footstep_leaves": ["footstep_leaves_0.ogg"],
	"footstep_mud": ["footstep_mud_0.ogg"],
}

var _player: Node3D
var _audio: Node
var _built := false
var _foot_side := 1.0  # alternates +1/-1 (right/left)
var _stride_acc := 0.0
var _was_grounded := true
var _prev_vy := 0.0

# Footprint pool (ring buffer over one MultiMesh).
var _print_mm: MultiMesh
var _print_ages := PackedFloat32Array()
var _print_base_alpha := PackedFloat32Array()
var _print_next := 0
var _prints_alive := 0

# Dust pool.
var _dust_pool: Array = []
var _dust_next := 0
var _gradients: Dictionary = {}

# Fallback audio pool (only used without an AudioDirector).
var _sfx_pool: Array = []
var _sfx_next := 0
var _streams: Dictionary = {}


func setup(player_ref: Node3D = null, audio_ref: Node = null) -> void:
	_player = player_ref
	_audio = audio_ref
	_build()


func _ready() -> void:
	_build()


# ------------------------------------------------------------ queries --

## Surface name at a world position: sand|dirt|mud|grass|gravel|rock|
## snow|water|wood. Consistent with the terrain shader blend stack.
func surface_at(pos: Vector3) -> String:
	return Terrain.surface_name_at(pos)


## Movement speed multiplier for a surface (sand drags, mud worse,
## shallow water worst). Unknown surfaces are neutral.
func speed_factor(surface: String) -> float:
	return float(SPEED_FACTOR.get(surface, 1.0))


func speed_factor_at(pos: Vector3) -> float:
	return speed_factor(surface_at(pos))


## 0 = grippy flat, 1 = full slide (slope >= ~48 deg, the walk limit).
func slope_slide_factor(normal: Vector3) -> float:
	var slope := rad_to_deg(acos(clampf(normal.y, -1.0, 1.0)))
	return smoothstep(31.0, 48.0, slope)


## Downhill slide acceleration (m/s^2) for steep ground; ZERO on
## walkable slopes. Add `slope_slide(n) * delta` to velocity.
func slope_slide(normal: Vector3) -> Vector3:
	var f := slope_slide_factor(normal)
	if f <= 0.0:
		return Vector3.ZERO
	var down := Vector3.DOWN - normal * normal.dot(Vector3.DOWN)
	if down.length_squared() < 0.0001:
		return Vector3.ZERO
	return down.normalized() * (4.0 + 13.0 * f)


# ------------------------------------------------------------- events --

## One footstep: sound + dust puff + footprint (soft surfaces only).
## facing = horizontal move/look direction (for print orientation).
func on_footstep(pos: Vector3, surface: String = "", speed: float = 6.8,
		facing: Vector3 = Vector3.ZERO) -> void:
	_build()
	var surf := surface if surface != "" else surface_at(pos)
	_foot_side = -_foot_side
	_play_step_sound(surf, speed, 1.0)
	_puff(pos, surf, clampf(speed / 7.0, 0.35, 1.5), 1.0)
	if surf in PRINT_SURFACES:
		_stamp_print(pos, surf, facing, _foot_side, 1.0)


## Horse hoofbeat: bigger dust, rounder/deeper print, lower thud.
func on_hoofstep(pos: Vector3, surface: String = "", speed: float = 11.0,
		facing: Vector3 = Vector3.ZERO) -> void:
	_build()
	var surf := surface if surface != "" else surface_at(pos)
	_foot_side = -_foot_side
	_play_step_sound(surf, speed, 0.68)
	_puff(pos, surf, clampf(speed / 7.0, 0.6, 1.9), 1.9)
	if surf in PRINT_SURFACES:
		_stamp_print(pos, surf, facing, _foot_side * 0.7, 0.72)


## Landing after a fall/jump. impact = downward speed at touchdown.
func on_land(pos: Vector3, surface: String = "", impact: float = 6.0,
		facing: Vector3 = Vector3.ZERO) -> void:
	_build()
	var surf := surface if surface != "" else surface_at(pos)
	var k := clampf(impact / 7.0, 0.4, 2.2)
	_play_step_sound(surf, 6.8 + impact, 0.8)
	_puff(pos, surf, k * 1.6, 1.5)
	_puff(pos + Vector3(0.25, 0, 0.1), surf, k * 1.2, 1.3)
	if surf in PRINT_SURFACES:
		_stamp_print(pos, surf, facing, 1.0, 1.15)
		_stamp_print(pos, surf, facing, -1.0, 1.15)


## Per-frame helper: stride-timed footsteps while grounded+moving and
## landing detection on the airborne->grounded edge. Returns the
## surface underfoot (for HUD/debug). vy = vertical velocity.
func update_movement(pos: Vector3, speed: float, grounded: bool,
		facing: Vector3, vy: float, delta: float,
		mounted: bool = false) -> String:
	_build()
	var surf := surface_at(pos)
	if grounded and not _was_grounded:
		on_land(pos, surf, maxf(-_prev_vy, 2.5), facing)
		_stride_acc = 0.0
	elif grounded and speed > 0.6:
		_stride_acc += speed * delta
		var stride := (2.6 if mounted else lerpf(1.35, 2.3,
			clampf(speed / 12.5, 0.0, 1.0)))
		if _stride_acc >= stride:
			_stride_acc = 0.0
			if mounted:
				on_hoofstep(pos, surf, speed, facing)
			else:
				on_footstep(pos, surf, speed, facing)
	else:
		_stride_acc = 0.0
	_was_grounded = grounded
	_prev_vy = vy
	return surf


# -------------------------------------------------------------- pools --

func _build() -> void:
	if _built:
		return
	_built = true
	# Footprints: one MultiMesh, horizontal quads, instance-colour fade.
	_print_ages.resize(MAX_PRINTS)
	_print_base_alpha.resize(MAX_PRINTS)
	for i in MAX_PRINTS:
		_print_ages[i] = PRINT_LIFE + 1.0
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.23, 0.42)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _footprint_texture()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = false
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	_print_mm = MultiMesh.new()
	_print_mm.transform_format = MultiMesh.TRANSFORM_3D
	_print_mm.use_colors = true
	_print_mm.mesh = quad
	_print_mm.instance_count = MAX_PRINTS
	for i in MAX_PRINTS:
		_print_mm.set_instance_transform(i,
			Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001),
				Vector3(0, -100, 0)))
		_print_mm.set_instance_color(i, Color(0, 0, 0, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Footprints"
	mmi.multimesh = _print_mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-400, -60, -400), Vector3(800, 160, 800))
	add_child(mmi)
	# Dust: pooled one-shot CPU emitters (soft-dot billboards).
	for i in 8:
		var p := CPUParticles3D.new()
		p.name = "Dust%d" % i
		p.amount = 28
		p.lifetime = 0.85
		p.one_shot = true
		p.explosiveness = 0.92
		p.local_coords = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.16
		p.direction = Vector3(0, 1, 0)
		p.spread = 55.0
		p.gravity = Vector3(0, -0.55, 0)
		p.initial_velocity_min = 0.5
		p.initial_velocity_max = 1.5
		p.damping_min = 1.2
		p.damping_max = 2.2
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.1
		p.mesh = _dust_quad()
		p.emitting = false
		add_child(p)
		_dust_pool.append(p)
	# Fallback audio players.
	for i in 6:
		var ap := AudioStreamPlayer.new()
		ap.bus = "SFX"
		add_child(ap)
		_sfx_pool.append(ap)


func _footprint_texture() -> ImageTexture:
	# Sole + heel ellipses with toe pads, soft edges (alpha mask).
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var u := float(x) / size
			var v := float(y) / size
			var sole := _ellipse(u, v, 0.5, 0.36, 0.38, 0.34)
			var heel := _ellipse(u, v, 0.5, 0.84, 0.30, 0.16)
			var toes := 0.0
			for t in 4:
				toes = maxf(toes, _ellipse(u, v,
					0.30 + float(t) * 0.14, 0.08, 0.075, 0.06))
			var a := clampf(maxf(maxf(sole, heel), toes), 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


func _ellipse(u: float, v: float, cx: float, cy: float,
		rx: float, ry: float) -> float:
	var d := pow((u - cx) / rx, 2.0) + pow((v - cy) / ry, 2.0)
	return clampf(1.15 - d, 0.0, 1.0)


func _dust_quad() -> Mesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.55, 0.55)
	var m := StandardMaterial3D.new()
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(float(x) - 31.5, float(y) - 31.5).length() / 31.5
			img.set_pixel(x, y, Color(1, 1, 1,
				pow(clampf(1.0 - d, 0.0, 1.0), 1.8)))
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	quad.material = m
	return quad


func _stamp_print(pos: Vector3, surface: String, facing: Vector3,
		side: float, scale_v: float) -> void:
	var nrm := Terrain.normal_at(pos.x, pos.z)
	var fwd := facing
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		fwd = Vector3(0, 0, -1)
	fwd = (fwd.normalized() - nrm * fwd.normalized().dot(nrm)).normalized()
	var right := fwd.cross(nrm).normalized()  # right-handed basis (det +1) or prints cull
	var ground_y := Terrain.ground_height(pos.x, pos.z, pos.y)
	var origin := Vector3(pos.x, ground_y + 0.085, pos.z) \
		+ right * (0.14 * side)
	# Basis columns: x=right, y=normal, z=-fwd (PlaneMesh faces +Y,
	# toe direction is -Z in UV space after the texture layout).
	var basis := Basis(right, nrm, -fwd).scaled(
		Vector3(scale_v, 1.0, scale_v))
	var idx := _print_next
	_print_next = (_print_next + 1) % MAX_PRINTS
	_print_mm.set_instance_transform(idx, Transform3D(basis, origin))
	var alpha := 0.85 if surface == "dirt" else 0.9
	_print_ages[idx] = 0.0
	_print_base_alpha[idx] = alpha
	_prints_alive = mini(_prints_alive + 1, MAX_PRINTS)
	var shade := Color(0.09, 0.07, 0.05, alpha)
	if surface == "snow":
		shade = Color(0.62, 0.70, 0.88, alpha)
	elif surface == "sand":
		shade = Color(0.42, 0.34, 0.22, alpha)
	_print_mm.set_instance_color(idx, shade)


func _process(delta: float) -> void:
	if _prints_alive <= 0 or _print_mm == null:
		return
	var alive := 0
	for i in MAX_PRINTS:
		if _print_ages[i] > PRINT_LIFE:
			continue
		_print_ages[i] += delta
		if _print_ages[i] > PRINT_LIFE:
			_print_mm.set_instance_color(i, Color(0, 0, 0, 0))
			continue
		alive += 1
		# Hold full strength, fade over the last 35% of life.
		var t := _print_ages[i] / PRINT_LIFE
		var a := _print_base_alpha[i] * (1.0 - smoothstep(0.65, 1.0, t))
		var c := _print_mm.get_instance_color(i)
		c.a = a
		_print_mm.set_instance_color(i, c)
	_prints_alive = alive


func _puff(pos: Vector3, surface: String, strength: float,
		scale_v: float) -> void:
	var spec: Array = SURFACE_FX.get(surface, SURFACE_FX["grass"])
	var p: CPUParticles3D = _dust_pool[_dust_next]
	_dust_next = (_dust_next + 1) % _dust_pool.size()
	var ground_y := Terrain.ground_height(pos.x, pos.z, pos.y)
	p.global_position = Vector3(pos.x, ground_y + 0.10, pos.z)
	p.amount = clampi(int(float(spec[4]) * strength), 2, 28)
	p.scale_amount_min = 0.45 * scale_v
	p.scale_amount_max = 1.05 * scale_v
	p.initial_velocity_min = 0.4 * strength
	p.initial_velocity_max = 1.4 * strength
	p.gravity = Vector3(0, -1.6, 0) if surface == "water" \
		else Vector3(0, -0.5, 0)
	p.color_ramp = _gradient_for(surface, spec[3])
	p.restart()


func _gradient_for(surface: String, col: Color) -> Gradient:
	if _gradients.has(surface):
		return _gradients[surface]
	var g := Gradient.new()
	g.set_color(0, col)
	g.set_color(1, Color(col.r, col.g, col.b, 0.0))
	_gradients[surface] = g
	return g


func _play_step_sound(surface: String, speed: float,
		pitch_mul: float) -> void:
	var spec: Array = SURFACE_FX.get(surface, SURFACE_FX["grass"])
	var key: String = spec[0]
	var t := clampf(speed / 12.5, 0.3, 1.15)
	var pitch := float(spec[1]) * pitch_mul * lerpf(0.92, 1.10, t)
	var vol := float(spec[2]) + lerpf(-7.0, 0.0, t)
	if _audio != null and is_instance_valid(_audio) \
			and _audio.has_method("play_sfx"):
		_audio.play_sfx(key, pitch, vol)
		return
	# Fallback: own pooled players over the same recorded files.
	var files: Array = SFX_FILES.get(key, SFX_FILES["footstep_grass"])
	var path := "res://assets/audio/sfx/" \
		+ String(files[randi() % files.size()])
	if not _streams.has(path):
		_streams[path] = load(path) if ResourceLoader.exists(path) else null
	var stream: AudioStream = _streams[path]
	if stream == null:
		return
	var ap: AudioStreamPlayer = _sfx_pool[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx_pool.size()
	ap.stream = stream
	ap.volume_db = -14.0 + vol
	ap.pitch_scale = pitch * randf_range(0.95, 1.05)
	ap.play()
