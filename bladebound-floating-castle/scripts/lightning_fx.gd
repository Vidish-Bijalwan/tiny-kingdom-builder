class_name BBLightningFx
extends Node3D
## Shared lightning bolt VFX (Storm Edge skill + storm weather).
##
## Seven-step recipe:
##  1. Squiggle path with SHARP corners (alternating lateral offsets,
##     never smoothed).
##  2. Width profile: THICK at bends, THIN between them (pinched
##     midpoints inserted between corner points).
##  3. Broad soft glow layer underneath (widest, softest falloff).
##  4. Narrower bright glow layer over it.
##  5. Tapered accent arcs: branch forks + impact arcs/sparks,
##     width tapering to a point at the tip.
##  6. White-hot core on top (narrowest, near-solid centre).
##  7. Animation: 4 pre-built squiggle variants swapped every 2 frames;
##     envelope starts thick+bright (flash), thins, breaks into
##     segments, and fades out in ~1/4 second.
##
## Geometry trick: VERTEX = path centre, NORMAL = side * half-width,
## UV.x = -1..1 across the ribbon, UV.y = distance along the path.
## The shader expands VERTEX += NORMAL * UV.x * width_scale, so the
## envelope can fatten/thin the whole bolt with one uniform, and the
## across-width falloff gives each glow layer its soft edge.
## Two crossed ribbon planes so the bolt reads from any camera angle.

signal finished

const VARIANT_COUNT := 4
const FRAMES_PER_VARIANT := 2
const DEFAULT_DURATION := 0.25  # ~1/4 second, start to gone

# name, width multiplier (vs core half-width), colour, falloff power.
# Drawn back-to-front via render_priority in list order.
const LAYERS: Array = [
	["BroadGlow", 4.2, Color(0.30, 0.44, 1.0, 0.19), 2.6],
	["BrightGlow", 2.0, Color(0.48, 0.72, 1.0, 0.40), 1.9],
	["AccentArcs", 0.95, Color(0.62, 0.90, 1.0, 0.80), 1.6],
	["WhiteCore", 0.50, Color(1.0, 1.0, 1.0, 0.95), 0.7],
]

const SHADER_CODE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float falloff = 1.5;
uniform float width_scale = 1.0;
uniform float alpha_mult = 1.0;
uniform float break_amt = 0.0;
void vertex() {
	VERTEX += NORMAL * UV.x * width_scale;
}
void fragment() {
	float edge = 1.0 - abs(UV.x);
	float a = pow(clamp(edge, 0.0, 1.0), falloff);
	// Break-up: whole along-path segments drop out as break_amt rises.
	float seg = floor(UV.y * 26.0);
	float h = abs(sin(seg * 78.233 + 12.9898));
	if (h < break_amt) {
		a = 0.0;
	}
	ALBEDO = tint.rgb;
	ALPHA = tint.a * a * alpha_mult;
}
"""

var duration: float = DEFAULT_DURATION
var auto_free: bool = true
var base_width: float = 0.16  # core half-width in metres (skill scale)

var _age: float = -1.0  # <0 idle
var _frame: int = 0
var _variant: int = 0
var _holders: Array = []  # one Node3D per variant
var _mats: Array = []  # one ShaderMaterial per layer
var _rng := RandomNumberGenerator.new()
# Exposed for tests: width at a bend vs width between bends (variant 0).
var debug_bend_width: float = 0.0
var debug_mid_width: float = 0.0
var debug_corner_count: int = 0


## Envelope over normalised life t01: thick bright flash -> thin ->
## break apart -> fade. Returns {width, alpha, break_amt}.
static func envelope(t01: float) -> Dictionary:
	var t := clampf(t01, 0.0, 1.0)
	if t < 0.12:  # flash: fattest + brightest, settling fast
		var f := t / 0.12
		return {"width": lerpf(1.50, 1.08, f),
			"alpha": lerpf(1.40, 1.05, f), "break_amt": 0.0}
	if t < 0.45:  # thinning, still whole
		var f := (t - 0.12) / 0.33
		return {"width": lerpf(1.08, 0.68, f),
			"alpha": lerpf(1.10, 0.82, f), "break_amt": 0.0}
	# breaking into segments and fading out
	var f := (t - 0.45) / 0.55
	return {"width": lerpf(0.68, 0.30, f),
		"alpha": lerpf(0.82, 0.0, f * f), "break_amt": f * 0.92}


## Fire a bolt from `from_pos` (sky) to `to_pos` (strike point).
## opts: duration, base_width, auto_free, seed, tint (Color, recolours
## the glow layers; the core stays white-hot).
func strike(from_pos: Vector3, to_pos: Vector3, opts: Dictionary = {}) -> void:
	duration = float(opts.get("duration", DEFAULT_DURATION))
	base_width = float(opts.get("base_width", 0.16))
	auto_free = bool(opts.get("auto_free", true))
	_rng.seed = int(opts.get("seed", 0))
	if _rng.seed == 0:
		_rng.randomize()
	_clear()
	_build_materials(opts.get("tint", Color(0, 0, 0, 0)))
	for v in VARIANT_COUNT:
		var holder := Node3D.new()
		holder.name = "Variant%d" % v
		add_child(holder)
		_holders.append(holder)
		_build_variant(holder, from_pos, to_pos, v == 0)
	_age = 0.0
	_frame = 0
	_variant = 0
	visible = true
	_apply_envelope()


func is_active() -> bool:
	return _age >= 0.0


func current_variant() -> int:
	return _variant


func layer_count() -> int:
	return LAYERS.size()


func _process(delta: float) -> void:
	advance(delta)


## Advance the animation. Called by _process; also callable by hand
## (tests, or a host that drives its own update loop with
## set_process(false) on this node).
func advance(delta: float) -> void:
	if _age < 0.0:
		return
	_age += delta
	_frame += 1
	_variant = int(_frame / FRAMES_PER_VARIANT) % VARIANT_COUNT
	if _age >= duration:
		_age = -1.0
		visible = false
		finished.emit()
		if auto_free:
			queue_free()
		return
	_apply_envelope()


func _apply_envelope() -> void:
	var env := envelope(_age / duration)
	for i in _holders.size():
		(_holders[i] as Node3D).visible = i == _variant
	for m in _mats:
		var mat := m as ShaderMaterial
		mat.set_shader_parameter("width_scale", env["width"])
		mat.set_shader_parameter("alpha_mult", env["alpha"])
		mat.set_shader_parameter("break_amt", env["break_amt"])


func _clear() -> void:
	for h in _holders:
		(h as Node).queue_free()
	_holders.clear()
	_mats.clear()


func _build_materials(tint: Color) -> void:
	var shader := Shader.new()
	shader.code = SHADER_CODE
	for i in LAYERS.size():
		var spec: Array = LAYERS[i]
		var col: Color = spec[2]
		if tint.a > 0.0 and i < LAYERS.size() - 1:
			# Recolour glow/accent layers, keep their alpha; core stays white.
			col = Color(tint.r, tint.g, tint.b, col.a)
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.render_priority = 10 + i
		mat.set_shader_parameter("tint", col)
		mat.set_shader_parameter("falloff", float(spec[3]))
		_mats.append(mat)


# ------------------------------------------------------------ path making

## Squiggle from a to b: alternating lateral offsets so every interior
## point is a sharp corner, amplitude pinched at both ends.
func _squiggle(a: Vector3, b: Vector3, steps: int, amp: float) -> Array:
	var dir := (b - a).normalized()
	var u := dir.cross(Vector3.UP)
	if u.length() < 0.1:
		u = dir.cross(Vector3.RIGHT)
	u = u.normalized()
	var v := dir.cross(u).normalized()
	var points: Array = [a]
	var sign_flip := 1.0
	if _rng.randf() < 0.5:
		sign_flip = -1.0
	for i in range(1, steps):
		var f := float(i) / float(steps)
		var envelope_amp := amp * sin(PI * clampf(f, 0.0, 1.0))
		# Mostly alternate sides (sharp zigzag), sometimes repeat.
		if _rng.randf() < 0.78:
			sign_flip = -sign_flip
		var ox := sign_flip * _rng.randf_range(0.45, 1.0) * envelope_amp
		var oz := _rng.randf_range(-0.7, 0.7) * envelope_amp
		points.append(a.lerp(b, f) + u * ox + v * oz)
	points.append(b)
	return points


## Width per corner point: thick where the path bends hard, tapered
## toward both tips of the path.
func _corner_widths(points: Array, taper_tip: bool) -> Array:
	var widths: Array = []
	var n := points.size()
	for i in n:
		var f := float(i) / float(maxi(n - 1, 1))
		var bend := 0.35
		if i > 0 and i < n - 1:
			var d1: Vector3 = (points[i] - points[i - 1]).normalized()
			var d2: Vector3 = (points[i + 1] - points[i]).normalized()
			bend = clampf(d1.angle_to(d2) / PI, 0.0, 1.0)
		var taper := 0.30 + 0.70 * pow(sin(PI * clampf(f, 0.02, 0.98)), 0.5)
		if taper_tip:
			taper = lerpf(1.0, 0.0, pow(f, 1.4))  # branch: root thick, tip point
		widths.append(base_width * taper * (0.65 + 1.35 * bend))
	return widths


## Expand corner points with pinched midpoints (thin between bends).
func _expand(points: Array, widths: Array) -> Array:
	var pts: Array = []
	var wds: Array = []
	for i in points.size():
		pts.append(points[i])
		wds.append(widths[i])
		if i < points.size() - 1:
			pts.append((points[i] + points[i + 1]) * 0.5)
			wds.append(minf(widths[i], widths[i + 1]) * 0.48)
	return [pts, wds]


func _append_ribbon(verts: PackedVector3Array, normals: PackedVector3Array,
		uvs: PackedVector2Array, points: Array, widths: Array,
		width_mult: float, along_offset: float) -> void:
	if points.size() < 2:
		return
	var overall: Vector3 = (points[points.size() - 1] - points[0]).normalized()
	var axis_a := overall.cross(Vector3.UP)
	if axis_a.length() < 0.1:
		axis_a = overall.cross(Vector3.RIGHT)
	axis_a = axis_a.normalized()
	var axis_b := overall.cross(axis_a).normalized()
	for side_axis in [axis_a, axis_b]:
		for i in range(points.size() - 1):
			var a: Vector3 = points[i]
			var b: Vector3 = points[i + 1]
			var wa := float(widths[i]) * width_mult
			var wb := float(widths[i + 1]) * width_mult
			var fa := along_offset + float(i) / float(points.size() - 1)
			var fb := along_offset + float(i + 1) / float(points.size() - 1)
			# Two triangles; VERTEX=centre, NORMAL=side*halfwidth, UV.x=-1..1.
			var quad := [
				[a, side_axis * wa, Vector2(-1.0, fa)],
				[a, side_axis * wa, Vector2(1.0, fa)],
				[b, side_axis * wb, Vector2(1.0, fb)],
				[a, side_axis * wa, Vector2(-1.0, fa)],
				[b, side_axis * wb, Vector2(1.0, fb)],
				[b, side_axis * wb, Vector2(-1.0, fb)],
			]
			for vert in quad:
				verts.append(vert[0])
				normals.append(vert[1])
				uvs.append(vert[2])


func _mesh_from(verts: PackedVector3Array, normals: PackedVector3Array,
		uvs: PackedVector2Array, mat: Material) -> MeshInstance3D:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Shader expands vertices; pad the cull box so it never pops out.
	mi.custom_aabb = AABB(Vector3(-80, -10, -80), Vector3(160, 200, 160))
	return mi


func _build_variant(holder: Node3D, from_pos: Vector3, to_pos: Vector3,
		record_debug: bool) -> void:
	var length := from_pos.distance_to(to_pos)
	var steps := clampi(int(length / 5.0), 9, 18)
	var amp := clampf(length * 0.045, 0.35, 5.0)
	var main_pts := _squiggle(from_pos, to_pos, steps, amp)
	var main_w := _corner_widths(main_pts, false)
	var expanded := _expand(main_pts, main_w)
	if record_debug:
		debug_corner_count = main_pts.size() - 2
		debug_bend_width = 0.0
		for w in main_w:
			debug_bend_width = maxf(debug_bend_width, float(w))
		debug_mid_width = 1e9
		for i in range(1, expanded[1].size(), 2):
			debug_mid_width = minf(debug_mid_width, float(expanded[1][i]))

	# Accent paths: branch forks off mid corners + impact arcs/sparks.
	var accent_paths: Array = []  # [points, widths]
	var forks := _rng.randi_range(3, 5)
	for k in forks:
		var at := _rng.randi_range(2, main_pts.size() - 3)
		var root: Vector3 = main_pts[at]
		var out := Vector3(_rng.randf_range(-1.0, 1.0), -1.0,
			_rng.randf_range(-1.0, 1.0)).normalized()
		var tip := root + out * length * _rng.randf_range(0.14, 0.30)
		var bp := _squiggle(root, tip, 5, amp * 0.35)
		accent_paths.append(_expand(bp, _corner_widths(bp, true)))
	for k in 5:  # arcs crawling out from the strike point
		var ang := _rng.randf() * TAU
		var reach := clampf(length * 0.10, 0.8, 4.5) * _rng.randf_range(0.6, 1.2)
		var tip2 := to_pos + Vector3(cos(ang) * reach, 0.05, sin(ang) * reach)
		var mid := to_pos.lerp(tip2, 0.45) + Vector3(0, reach * 0.28, 0)
		var ap := _squiggle(to_pos + Vector3(0, 0.25, 0), mid, 3, amp * 0.12)
		ap.append_array(_squiggle(mid, tip2, 3, amp * 0.12).slice(1))
		accent_paths.append(_expand(ap, _corner_widths(ap, true)))
	for k in 8:  # short tapered sparks at impact
		var dir := Vector3(_rng.randf_range(-1.0, 1.0),
			_rng.randf_range(0.2, 1.0), _rng.randf_range(-1.0, 1.0)).normalized()
		var sp := [to_pos + Vector3(0, 0.2, 0),
			to_pos + Vector3(0, 0.2, 0) + dir * clampf(length * 0.05, 0.4, 2.0)]
		accent_paths.append([sp, [base_width * 0.8, 0.0]])

	for li in LAYERS.size():
		var spec: Array = LAYERS[li]
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var uvs := PackedVector2Array()
		if spec[0] == "AccentArcs":
			for path in accent_paths:
				_append_ribbon(verts, normals, uvs, path[0], path[1],
					float(spec[1]), _rng.randf_range(0.0, 3.0))
		else:
			_append_ribbon(verts, normals, uvs, expanded[0], expanded[1],
				float(spec[1]), 0.0)
		var mi := _mesh_from(verts, normals, uvs, _mats[li])
		mi.name = String(spec[0])
		holder.add_child(mi)
