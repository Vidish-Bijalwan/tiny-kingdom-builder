class_name AnimeHit
extends CanvasLayer
## Anime crit / finisher hit — 5-step impact sequence (FAST batch).
##
##   1 contact   freeze hit-stop (time_scale ~0.02) + impact star
##   2 silhouette black-on-white threshold frame
##   3 invert    negative frame
##   4 burst     radial spike / speed lines over a grey frame
##   5 punch     punch-in zoom (FOV dip) snapping back, colour returns
##
## Crits are gated by a cooldown (a 12% crit rate must not strobe);
## finishers (killing blows) always play, longer and deeper.
## Flash-reduction / reduce-motion: steps 2-3 are skipped, the freeze
## is shallow and the zoom is a nudge. Driven on UNSCALED time so the
## freeze stops the world, not the effect. No lambdas, no threads.
##
## Coordinator usage (main.gd):
##   var anime_hit := AnimeHit.new()          # own layer, under menus
##   if anime_hit.play("crit", screen_uv, reduced): ...  # owns time_scale
##   camera.fov = fov_target * anime_hit.fov_mult()      # while active
## While active this node owns Engine.time_scale; the caller's own
## hit-stop restore must not run until is_active() is false.

const MODE_NONE := 0
const MODE_SILHOUETTE := 1
const MODE_INVERT := 2
const MODE_GREY := 3

const CRIT_COOLDOWN := 2.5       ## min seconds between crit sequences
const FINISHER_COOLDOWN := 0.8   ## min seconds between finisher sequences
const SPIKE_COUNT := 28

# Phase windows as fractions of the total duration, in order.
const PHASES := ["contact", "silhouette", "invert", "burst", "punch"]
const PHASE_END := [0.17, 0.32, 0.47, 0.70, 1.0]

var _active := false
var _kind := ""
var _elapsed := 0.0
var _duration := 0.0
var _reduced := false
var _centre := Vector2(0.5, 0.5)  # impact point, viewport UV
var _since_last := 999.0          # unscaled seconds since last sequence
var _plays := 0
var _suppressed := 0
var _rect: ColorRect
var _spikes: Control
var _mat: ShaderMaterial


## Total real seconds for a sequence kind.
static func duration_for(kind: String) -> float:
	return 0.62 if kind == "finisher" else 0.42


## Pure timeline: everything the sequence does at time t (real seconds).
## Returns {phase, mode, time_scale, fov_mult, burst_alpha, star_alpha}.
static func timeline(kind: String, t: float, reduced := false) -> Dictionary:
	var dur := duration_for(kind)
	var fin := kind == "finisher"
	if t < 0.0 or t >= dur:
		return {"phase": "done", "mode": MODE_NONE, "time_scale": 1.0,
			"fov_mult": 1.0, "burst_alpha": 0.0, "star_alpha": 0.0}
	var frac := t / dur
	var idx := 0
	while idx < PHASE_END.size() - 1 and frac >= float(PHASE_END[idx]):
		idx += 1
	var phase: String = PHASES[idx]
	var start := 0.0 if idx == 0 else float(PHASE_END[idx - 1])
	var local := clampf((frac - start) / (float(PHASE_END[idx]) - start),
		0.0, 1.0)
	var mode := MODE_NONE
	var time_scale := 1.0
	var fov_mult := 1.0
	var burst_alpha := 0.0
	var star_alpha := 0.0
	match phase:
		"contact":
			# 1: hard freeze on the contact frame, impact star pops.
			time_scale = 0.02
			star_alpha = 1.0 - local * 0.35
			fov_mult = 1.0 - 0.05 * local
		"silhouette":
			# 2: black figures on white, still frozen.
			mode = MODE_SILHOUETTE
			time_scale = 0.03
			fov_mult = 0.95
		"invert":
			# 3: negative frame, still frozen.
			mode = MODE_INVERT
			time_scale = 0.05
			fov_mult = 0.94
		"burst":
			# 4: grey frame + radial spikes; time starts crawling back.
			mode = MODE_GREY
			time_scale = lerpf(0.10, 0.30, local)
			burst_alpha = sin(local * PI)  # in fast, out by punch
			fov_mult = lerpf(0.94, 0.88, local)
		"punch":
			# 5: colour snaps back, FOV punches in then eases home
			# with a small overshoot so the snap reads.
			var dip := 0.68 if fin else 0.74
			if local < 0.30:
				fov_mult = lerpf(0.88, dip, local / 0.30)
			else:
				var k := (local - 0.30) / 0.70
				fov_mult = lerpf(dip, 1.0, 1.0 - pow(1.0 - k, 3.0))
				fov_mult += sin(k * PI) * 0.025
			time_scale = lerpf(0.45, 1.0, local)
	if reduced:
		# No full-frame flash steps, shallow freeze, gentle zoom.
		if mode == MODE_SILHOUETTE or mode == MODE_INVERT:
			mode = MODE_NONE
		time_scale = maxf(time_scale, 0.35)
		fov_mult = lerpf(1.0, fov_mult, 0.35)
		burst_alpha *= 0.45
	return {"phase": phase, "mode": mode, "time_scale": time_scale,
		"fov_mult": fov_mult, "burst_alpha": burst_alpha,
		"star_alpha": star_alpha, "local": local, "frac": frac}


## Gate: only player crits / killing blows, never every hit, and the
## cooldowns keep back-to-back crits from strobing the screen.
static func should_trigger(crit: bool, kill: bool, by_player: bool,
		since_last: float, active: bool) -> String:
	if not by_player or (not crit and not kill):
		return ""
	if kill:
		if active or since_last >= FINISHER_COOLDOWN:
			return "finisher"
		return ""
	if active or since_last < CRIT_COOLDOWN:
		return ""
	return "crit"


## Deterministic radial spike geometry (testable, no RNG state):
## returns Array of {angle, inner, outer, width} in unit space.
static func spike_specs(count := SPIKE_COUNT) -> Array:
	var out: Array = []
	for i in range(count):
		var a := TAU * float(i) / float(count)
		# Fixed pseudo-random variation from the index alone.
		var v := fmod(sin(float(i) * 127.1) * 43758.5453, 1.0)
		if v < 0.0:
			v += 1.0
		out.append({"angle": a + (v - 0.5) * 0.10,
			"inner": 0.07 + v * 0.15,
			"outer": 0.85 + v * 0.45,
			"width": 0.006 + v * 0.016})
	return out


func _init() -> void:
	layer = 8  # over HUD/world, under menus (ui_layer = 9)


func _ready() -> void:
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.color = Color(1, 1, 1, 1)
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform int mode = 0;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	if (mode == 1) {
		float lum = dot(c, vec3(0.299, 0.587, 0.114));
		c = lum > 0.52 ? vec3(1.0) : vec3(0.0);
	} else if (mode == 2) {
		c = vec3(1.0) - c;
	} else if (mode == 3) {
		float lum = dot(c, vec3(0.299, 0.587, 0.114));
		c = mix(c, vec3(lum), 0.85);
	}
	COLOR = vec4(c, 1.0);
}
"""
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_rect.material = _mat
	_rect.visible = false
	add_child(_rect)
	_spikes = _SpikeLayer.new()
	_spikes.set_anchors_preset(Control.PRESET_FULL_RECT)
	_spikes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spikes.visible = false
	add_child(_spikes)


func _exit_tree() -> void:
	if _active:
		Engine.time_scale = 1.0
		_active = false


## Start a sequence. Returns false when gated/suppressed.
func play(kind: String, centre_uv := Vector2(0.5, 0.5),
		reduced := false) -> bool:
	if kind != "crit" and kind != "finisher":
		return false
	if _active and kind != "finisher":
		_suppressed += 1
		return false
	if not _active:
		var need := FINISHER_COOLDOWN if kind == "finisher" \
			else CRIT_COOLDOWN
		if _since_last < need:
			_suppressed += 1
			return false
	_kind = kind
	_reduced = reduced
	_centre = Vector2(clampf(centre_uv.x, 0.12, 0.88),
		clampf(centre_uv.y, 0.12, 0.88))
	_elapsed = 0.0
	_duration = duration_for(kind)
	_active = true
	_since_last = 0.0
	_plays += 1
	_apply()
	return true


func is_active() -> bool:
	return _active


func current() -> Dictionary:
	if not _active:
		return timeline(_kind, _duration, _reduced)
	return timeline(_kind, _elapsed, _reduced)


func fov_mult() -> float:
	return float(current().fov_mult) if _active else 1.0


func state() -> Dictionary:
	var cur := current()
	return {"active": _active, "kind": _kind, "phase": cur.phase,
		"mode": cur.mode, "time_scale": cur.time_scale,
		"fov_mult": cur.fov_mult, "burst_alpha": cur.burst_alpha,
		"star_alpha": cur.star_alpha, "elapsed": _elapsed,
		"duration": _duration, "plays": _plays,
		"suppressed": _suppressed, "since_last": _since_last,
		"reduced": _reduced, "centre": _centre}


## Advance on unscaled (real) seconds; also the deterministic test hook.
func advance(raw_delta: float) -> void:
	_since_last += raw_delta
	if not _active:
		return
	_elapsed += raw_delta
	if _elapsed >= _duration:
		_active = false
		_elapsed = _duration
		Engine.time_scale = 1.0
		if _rect:
			_rect.visible = false
		if _spikes:
			_spikes.visible = false
		return
	_apply()


func _apply() -> void:
	var cur := current()
	Engine.time_scale = float(cur.time_scale)
	if _mat:
		_mat.set_shader_parameter("mode", int(cur.mode))
	if _rect:
		_rect.visible = int(cur.mode) != MODE_NONE
	if _spikes:
		_spikes.visible = float(cur.burst_alpha) > 0.01 \
			or float(cur.star_alpha) > 0.01
		_spikes.set("specs", spike_specs())
		_spikes.set("centre", _centre)
		_spikes.set("burst_alpha", float(cur.burst_alpha))
		_spikes.set("star_alpha", float(cur.star_alpha))
		_spikes.queue_redraw()


func _process(delta: float) -> void:
	# delta arrives scaled by our own freeze; recover real seconds.
	advance(delta / maxf(Engine.time_scale, 0.01))


## Radial burst spikes + contact impact star, drawn over the frame.
class _SpikeLayer:
	extends Control
	var centre := Vector2(0.5, 0.5)
	var specs: Array = []
	var burst_alpha := 0.0
	var star_alpha := 0.0

	func _draw() -> void:
		var c := Vector2(size.x * centre.x, size.y * centre.y)
		var unit := maxf(size.x, size.y)
		if burst_alpha > 0.01:
			for spec in specs:
				var a := float(spec.angle)
				var dir := Vector2(cos(a), sin(a))
				var side := Vector2(-dir.y, dir.x)
				# Thin speed line: tip points at the impact, base at
				# the frame edge (classic radial burst lines).
				var tip := c + dir * float(spec.inner) * unit
				var base := c + dir * float(spec.outer) * unit
				var w := float(spec.width) * unit
				# White halo under a black core: reads on both the
				# grey burst frame and bright sky.
				draw_colored_polygon(PackedVector2Array([
					base + side * w * 2.0, tip,
					base - side * w * 2.0]),
					Color(1, 1, 1, 0.80 * burst_alpha))
				draw_colored_polygon(PackedVector2Array([
					base + side * w, tip,
					base - side * w]),
					Color(0.02, 0.02, 0.05, 0.90 * burst_alpha))
		if star_alpha > 0.01:
			# 8-point impact star at the contact point.
			var pts := PackedVector2Array()
			for i in range(16):
				var a := TAU * float(i) / 16.0 - PI * 0.5
				var r := (0.11 if i % 2 == 0 else 0.032) * unit
				pts.append(c + Vector2(cos(a), sin(a)) * r)
			draw_colored_polygon(pts,
				Color(1.0, 0.92, 0.45, star_alpha))
			draw_circle(c, 0.035 * unit,
				Color(1, 1, 1, star_alpha))
