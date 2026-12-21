class_name BBDiveIntro
extends Control
## Bladebound dive-in intro sequence (round 4, Lane G). Original text and
## ritual throughout — no borrowed command phrases or UI.
##
## Sequence (STATES, in order):
##   command    main menu — voice hook + button/Enter
##   tunnel     cinematic fly-in through clouds to the castle gate
##   welcome    "Welcome to Bladebound" + floor/date line
## (Senses Check + language screens removed 21 Dec, user order;
##  language now lives in Settings.)
##   appearance hair colour/style, eye colour, height slider + preview
##   done       finished(result) emitted; coordinator shows character creator
##
## Signals:
##   state_changed(state)                 every transition
##   voice_command_requested(phrase)      coordinator may open the mic; feed
##                                        the transcript to
##                                        submit_voice_transcript(text)
##   language_selected(code)
##   appearance_changed(appearance)       live, on every tweak
##   character_creation_requested(result) at welcome -> appearance (or done
##                                        when stop_at_creator is set)
##   finished(result)                     sequence over; result dict below
##
## Coordinator usage (replaces / precedes the creator screen):
##   const Dive = preload("res://scripts/dive_intro.gd")
##   var dive := Dive.new()
##   dive.finished.connect(func(result):
##       appearance.merge(result.appearance, true)  # hair/eyes/height keys
##       creator_layer.visible = true
##       dive.queue_free())
##   creator_layer.add_child(dive)
##   dive.start({"player_name": player_name, "floor": 1,
##       "model_path": _current_character().path,
##       "date_text": calendar.date_text(),
##       "on_appearance": func(a): _preview_appearance(a)})
## With opts.stop_at_creator = true the built-in appearance step is skipped
## and finished() fires right after welcome, for coordinators that fold
## appearance into their own creator screen via build_appearance_panel().
##
## result = {language, appearance:{hair_colour, hair_colour_name,
##   hair_style, eye_colour, eye_colour_name, height_m, height_scale},
##   senses_checked:[...], command_phrase, skipped:bool}
## height_scale is relative to the 1.80 m reference figure, ready to
## multiply into the player model scale.

signal state_changed(state: String)
signal voice_command_requested(phrase: String)
signal language_selected(code: String)
signal appearance_changed(appearance: Dictionary)
signal character_creation_requested(result: Dictionary)
signal finished(result: Dictionary)
signal menu_action(action: String)  # "settings" | "exit_title"

const UiKitRef = preload("res://scripts/ui_kit.gd")

const STATES: Array = ["command", "tunnel", "welcome",
	"appearance", "done"]
## The threshold words. Original to Bladebound; spoken, typed or tapped.
const COMMAND_PHRASE := "Open, Skygate"
const REFERENCE_HEIGHT_M := 1.80
const HEIGHT_RANGE := Vector2(1.50, 1.95)

const LANGUAGES: Array = [
	{"code": "en", "name": "English", "native": "English"},
	{"code": "hi", "name": "Hindi", "native": "हिन्दी"},
	{"code": "ja", "name": "Japanese", "native": "日本語"},
	{"code": "es", "name": "Spanish", "native": "Español"},
	{"code": "de", "name": "German", "native": "Deutsch"},
]

const HAIR_COLOURS: Array = [
	{"name": "Raven", "color": Color(0.10, 0.09, 0.11)},
	{"name": "Chestnut", "color": Color(0.35, 0.20, 0.11)},
	{"name": "Ember", "color": Color(0.72, 0.30, 0.12)},
	{"name": "Wheat", "color": Color(0.85, 0.68, 0.38)},
	{"name": "Silver", "color": Color(0.82, 0.84, 0.88)},
	{"name": "Verdant", "color": Color(0.22, 0.55, 0.30)},
	{"name": "Sky", "color": Color(0.30, 0.55, 0.85)},
	{"name": "Violet", "color": Color(0.50, 0.32, 0.75)},
]
const HAIR_STYLES: Array = ["Crop", "Swept", "Long", "Topknot", "Braided",
	"Wild"]
const EYE_COLOURS: Array = [
	{"name": "Brown", "color": Color(0.30, 0.18, 0.10)},
	{"name": "Amber", "color": Color(0.80, 0.52, 0.16)},
	{"name": "Green", "color": Color(0.22, 0.58, 0.32)},
	{"name": "Blue", "color": Color(0.25, 0.48, 0.85)},
	{"name": "Grey", "color": Color(0.58, 0.62, 0.68)},
	{"name": "Violet", "color": Color(0.55, 0.36, 0.80)},
]

## Seconds each auto-advancing state holds (command/appearance wait
## for the player; tunnel/welcome run on the clock).
const DURATIONS: Dictionary = {"tunnel": 3.4, "welcome": 2.6}

var state: String = "command"
var language: String = "en"
var appearance: Dictionary = {}
var senses_checked: Array = []

var _opts: Dictionary = {}
var _elapsed: float = 0.0
var _skipped: bool = false
var _started: bool = false
var _on_appearance: Callable = Callable()

var _title: Label
var _subtitle: Label
var _panel: PanelContainer
var _panel_style: StyleBoxFlat
var _panel_box: VBoxContainer
var _tunnel: DiveView
var _backdrop: TextureRect
var _backdrop_fx: BackdropFX
var _frame: MenuFrame
var _anim_t: float = 0.0
var _parallax: Vector2 = Vector2.ZERO
var _fx_acc: float = 0.0
var _redraw_acc: float = 0.0
var _preview: AppearancePreview
var _welcome_enter: MenuOption
# Creator ("Your Reflection") full-screen concept plate + live overlay.
var _creator_root: Control
var _creator_stage: Control
var _creator_hero: TextureRect
var _creator_hero_mat: ShaderMaterial
var _creator_drag: float = 0.0
var _creator_dragging: bool = false
var _c_hair_value: Label
var _c_style_value: Label
var _c_eye_value: Label
var _c_height_value: Label
var _c_pager: Label
var _c_hair_btns: Array = []
var _c_eye_btns: Array = []
var _c_thumb_btns: Array = []
var _c_height_slider: CreatorHeight


class DiveView:
	extends Control
	## Cinematic dive transition (21 Dec): the generated concept art
	## (assets/ui/dive-transition.jpg — flying through clouds toward
	## the glowing castle gate) zooms in like a camera dive, real
	## cloud-texture layers rush past the edges, gold particles
	## stream outward, and a warm light bloom fades into the next
	## screen. No flat shapes, no streak lines, no core circle.
	## On non-tunnel screens it is the same art, held still + dimmed
	## behind the panel so every dive screen matches.
	var progress: float = 0.0  # 0..1 through the dive
	var diving: bool = false
	var fade: float = 0.0  # white bloom fade-out on the next screen
	var welcome_art: bool = false
	var _tex: Texture2D = preload("res://assets/ui/dive-transition.jpg")
	var _welcome_tex: Texture2D = preload(
		"res://assets/ui/welcome-backdrop.jpg")
	var _cloud_tex: Texture2D = preload(
		"res://assets/ui/menu-cloud-layer.png")

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _hash01(n: int) -> float:
		var x := sin(float(n) * 127.1) * 43758.5453
		return x - floorf(x)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 10.0 or h < 10.0:
			return
		var p := clampf(progress, 0.0, 1.0)
		# Fly-in: ease-in zoom toward the gate (centre, slightly
		# above middle in the art) + gentle downward drift.
		var zoom := 1.06
		var drift := Vector2.ZERO
		if diving:
			var e := p * p * (3.0 - 2.0 * p)  # smoothstep
			zoom = lerpf(1.04, 1.55, e)
			drift = Vector2(0.0, lerpf(0.0, h * 0.045, e))
		var tex: Texture2D = _welcome_tex if welcome_art else _tex
		var tex_size := tex.get_size()
		var cover := maxf(w / tex_size.x, h / tex_size.y) * zoom
		var dw := tex_size.x * cover
		var dh := tex_size.y * cover
		var focus := Vector2(w * 0.5, h * 0.46)
		var rect := Rect2(focus - Vector2(dw, dh) * 0.5 + drift,
			Vector2(dw, dh))
		draw_texture_rect(tex, rect, false)
		if not diving:
			# Welcome art stays bright (concept); other screens dim.
			if not welcome_art:
				draw_rect(Rect2(Vector2.ZERO, size),
					Color(0.01, 0.02, 0.05, 0.42))
			if fade > 0.001:
				draw_rect(Rect2(Vector2.ZERO, size),
					Color(1.0, 0.95, 0.86, clampf(fade, 0.0, 1.0)))
			return
		# Cloud layers rushing past the edges: real cloud pixels,
		# growing + sliding outward as the camera dives through.
		for layer in 3:
			var phase := fmod(p * 1.35 + float(layer) / 3.0, 1.0)
			var cw := w * lerpf(0.55, 1.7, phase)
			var ch := cw * 168.0 / 760.0
			var alpha := 0.34 * sin(phase * PI)
			var y := h * lerpf(0.62, 1.02, phase)
			for side in [-1.0, 1.0]:
				var cx: float = w * 0.5 + float(side) * w * lerpf(0.18, 0.62, phase)
				draw_texture_rect(_cloud_tex,
					Rect2(cx - cw * 0.5, y - ch * 0.5, cw, ch),
					false, Color(1, 1, 1, alpha))
		# Gold particles streaming outward past the camera.
		var c := Vector2(w * 0.5, h * 0.46)
		var max_r := size.length() * 0.58
		for i in 110:
			var a := TAU * _hash01(i * 3 + 1)
			var ph := fmod(_hash01(i * 3 + 2) + p * 1.9, 1.0)
			var r := max_r * pow(ph, 2.4)
			var pos := c + Vector2(cos(a), sin(a) * 0.72) * r
			var rad := lerpf(0.8, 3.4, ph)
			var alpha := 0.75 * sin(ph * PI) * clampf(p * 4.0, 0.0, 1.0)
			var col := Color(1.0, 0.84, 0.48, alpha) if i % 3 \
				else Color(0.85, 0.92, 1.0, alpha * 0.8)
			draw_circle(pos, rad, col)
		# Fade in from black, bloom out to warm light at the gate.
		if p < 0.10:
			draw_rect(Rect2(Vector2.ZERO, size),
				Color(0, 0, 0, 1.0 - p / 0.10))
		if p > 0.70:
			var b := (p - 0.70) / 0.30
			draw_rect(Rect2(Vector2.ZERO, size),
				Color(1.0, 0.94, 0.84, b * b * 0.96))


class BackdropFX:
	## Subtle living-menu layer. NO drawn shapes: the clouds are real
	## pixels cropped from the backdrop art (menu-cloud-layer.png,
	## luminance alpha, feathered edges) drifting slowly, and the
	## waterfalls get thin falling streaks inside the painted falls.
	## No ovals, no foliage silhouettes, no glow circles, no motes.
	extends Control
	var t: float = 0.0
	var parallax: Vector2 = Vector2.ZERO
	var _cloud_tex: Texture2D = preload(
		"res://assets/ui/menu-cloud-layer.png")

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _hash01(n: int) -> float:
		var x := sin(float(n) * 127.1) * 43758.5453
		return x - floorf(x)

	## One painted waterfall: short bright streaks falling inside the
	## fall's own column (fx/width are fractions of the backdrop art).
	func _fall(fx: float, top: float, bottom: float, width: float,
			seed_i: int, strength: float) -> void:
		var w := size.x
		var h := size.y
		for i in 10:
			var off := (_hash01(seed_i * 31 + i * 5 + 1) - 0.5) * width * w
			var fall := fmod(_hash01(seed_i * 31 + i * 5 + 2) + t * 0.22, 1.0)
			var y0 := h * lerpf(top, bottom, fall)
			var a := strength * 0.16 * sin(fall * PI)
			draw_line(Vector2(w * fx + off, y0),
				Vector2(w * fx + off, y0 + h * 0.04),
				Color(0.78, 0.90, 1.0, a), 1.6, true)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 10.0:
			return
		# Genuine cloud texture drifting over the painted cloud sea:
		# two copies at different scales/speeds, wrapping seamlessly.
		# Kept low and faint so it reads as mist moving, not a shape.
		for layer in 2:
			var cw: float = w * [1.05, 0.78][layer]
			var ch: float = cw * 168.0 / 760.0
			var speed: float = [7.0, 12.0][layer]
			var alpha: float = [0.20, 0.14][layer]
			var base_y: float = h * [0.80, 0.86][layer] - ch * 0.5
			var drift := fmod(t * speed + float(layer) * cw * 0.55, cw)
			for k in 2:
				var x := drift - cw + float(k) * cw \
					+ parallax.x * (3.0 + float(layer) * 3.0)
				draw_texture_rect(_cloud_tex,
					Rect2(x, base_y + parallax.y * 2.0, cw, ch),
					false, Color(1, 1, 1, alpha))
		# Waterfall streaks aligned to the falls in the backdrop art
		# (x measured on threshold-backdrop-clean.jpg, 1600x900).
		_fall(0.327, 0.40, 0.78, 0.012, 1, 0.8)
		_fall(0.424, 0.43, 0.80, 0.016, 2, 1.0)
		_fall(0.575, 0.40, 0.82, 0.013, 3, 1.0)
		_fall(0.602, 0.40, 0.82, 0.014, 4, 1.0)
		_fall(0.676, 0.58, 0.84, 0.008, 5, 0.7)
		_fall(0.752, 0.40, 0.80, 0.015, 6, 1.0)
		_fall(0.782, 0.40, 0.76, 0.011, 7, 0.85)
		_fall(0.822, 0.42, 0.72, 0.008, 8, 0.7)

class MenuFrame:
	extends Control
	## Ornate gold frame drawn around the menu panel: double border,
	## corner flourishes with diamonds, centre top/bottom ornaments.
	var target: Control

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _diamond(c: Vector2, r: float, col: Color) -> void:
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0, -r), c + Vector2(r * 0.72, 0),
			c + Vector2(0, r), c + Vector2(-r * 0.72, 0)]), col)

	func _draw() -> void:
		if target == null or not target.visible:
			return
		var r := target.get_rect()
		var gold := Color(0.92, 0.72, 0.40)
		var bright := Color(1.0, 0.88, 0.52)
		draw_rect(r, Color(gold, 0.85), false, 1.6, true)
		draw_rect(r.grow(-5.0), Color(gold, 0.40), false, 1.0, true)
		var corners := [r.position, Vector2(r.end.x, r.position.y),
			Vector2(r.position.x, r.end.y), r.end]
		var dirs := [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]
		for i in 4:
			var c: Vector2 = corners[i]
			var d: Vector2 = dirs[i]
			# Double L flourish + corner diamond + rivet dots.
			for arm in [38.0, 26.0]:
				var o := Vector2(d.x, d.y) * (0.0 if arm > 30.0 else 5.0)
				draw_line(c + o, c + o + Vector2(d.x * arm, 0), bright, 2.2, true)
				draw_line(c + o, c + o + Vector2(0, d.y * arm), bright, 2.2, true)
			_diamond(c + Vector2(d.x * 10, d.y * 10), 6.0, bright)
			draw_circle(c + Vector2(d.x * 44, d.y * 2), 2.2, gold)
			draw_circle(c + Vector2(d.x * 2, d.y * 44), 2.2, gold)
		# Centre top/bottom ornaments.
		for cy in [r.position.y, r.end.y]:
			var c := Vector2(r.get_center().x, cy)
			draw_line(c + Vector2(-52, 0), c + Vector2(-14, 0), gold, 1.6, true)
			draw_line(c + Vector2(14, 0), c + Vector2(52, 0), gold, 1.6, true)
			_diamond(c, 9.0, bright)
			_diamond(c, 4.0, Color(0.35, 0.08, 0.06))


class MenuOption:
	extends Button
	## Concept-styled menu option. Primary = red banner with pointed
	## ends, diamond emblem, chevron. Secondary = spaced serif text
	## over a hairline divider. Hover/focus: gold glow + border,
	## scale-up tween, side diamonds, brightened text, hover sound.
	const UiKitRef = preload("res://scripts/ui_kit.gd")
	var primary: bool = false
	var navy: bool = false
	var _label: Label
	var _hovered: bool = false
	var _tween: Tween

	func _init(p_text: String, p_primary: bool, font_size: int,
			p_navy := false) -> void:
		primary = p_primary
		navy = p_navy
		custom_minimum_size = Vector2(380, 64) if primary else Vector2(380, 52)
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		_label = UiKitRef.label(p_text, font_size,
			Color(1.0, 0.90, 0.68) if primary else Color(0.93, 0.87, 0.72),
			{"title": true, "weight": 700, "spacing": 3.0,
			"align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 4})
		_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(_label)
		mouse_entered.connect(func() -> void: _set_hover(true))
		mouse_exited.connect(func() -> void: _set_hover(false))
		focus_entered.connect(func() -> void: _set_hover(true))
		focus_exited.connect(func() -> void: _set_hover(false))
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)
		pressed.connect(func() -> void:
			if UiKitRef.ui_sound_hook.is_valid():
				UiKitRef.ui_sound_hook.call("click", 1.0))

	func _set_hover(on: bool) -> void:
		if _hovered == on:
			return
		_hovered = on
		if on and UiKitRef.ui_sound_hook.is_valid():
			UiKitRef.ui_sound_hook.call("hover", 1.0)
		pivot_offset = size * 0.5
		if _tween and _tween.is_valid():
			_tween.kill()
		_tween = create_tween().set_parallel(true)
		_tween.tween_property(self, "scale",
			Vector2.ONE * (1.045 if on else 1.0), 0.16) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_label, "modulate",
			Color(1.30, 1.18, 0.92) if on else Color.WHITE, 0.16)
		queue_redraw()

	func _diamond(c: Vector2, r: float, col: Color) -> void:
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0, -r), c + Vector2(r * 0.72, 0),
			c + Vector2(0, r), c + Vector2(-r * 0.72, 0)]), col)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var gold := Color(0.92, 0.72, 0.40)
		var bright := Color(1.0, 0.88, 0.52)
		if primary:
			var tip := 20.0
			var banner := PackedVector2Array([
				Vector2(tip, 3), Vector2(w - tip, 3), Vector2(w - 2, h * 0.5),
				Vector2(w - tip, h - 3), Vector2(tip, h - 3), Vector2(2, h * 0.5)])
			if _hovered:
				var glow := PackedVector2Array()
				for pt in banner:
					glow.append(size * 0.5 + (pt - size * 0.5) * Vector2(1.03, 1.28))
				draw_colored_polygon(glow, Color(1.0, 0.62, 0.25, 0.30))
			var base := Color(0.62, 0.13, 0.10) if _hovered else Color(0.48, 0.10, 0.09)
			if navy:
				base = Color(0.05, 0.10, 0.20, 0.92) if _hovered \
					else Color(0.015, 0.03, 0.07, 0.88)
			if is_pressed():
				base = base.darkened(0.25)
			draw_colored_polygon(banner, base)
			# Top sheen band.
			draw_colored_polygon(PackedVector2Array([
				Vector2(tip, 3), Vector2(w - tip, 3),
				Vector2(w - tip - 8, h * 0.42), Vector2(tip + 8, h * 0.42)]),
				Color(1.0, 0.55, 0.35, 0.20 if _hovered else 0.12))
			var outline := banner.duplicate()
			outline.append(banner[0])
			draw_polyline(outline, bright if _hovered else gold, 2.2, true)
			var inner := PackedVector2Array()
			for pt in banner:
				inner.append(size * 0.5 + (pt - size * 0.5) * Vector2(0.975, 0.82))
			inner.append(inner[0])
			draw_polyline(inner, Color(gold, 0.55), 1.0, true)
			# Diamond emblem left, chevron right.
			var ec := Vector2(40, h * 0.5)
			_diamond(ec, 13.0, Color(0, 0, 0, 0.25))
			draw_polyline(PackedVector2Array([
				ec + Vector2(0, -13), ec + Vector2(9, 0), ec + Vector2(0, 13),
				ec + Vector2(-9, 0), ec + Vector2(0, -13)]), bright, 1.8, true)
			_diamond(ec, 4.5, bright)
			var ch := Vector2(w - 42, h * 0.5)
			draw_polyline(PackedVector2Array([
				ch + Vector2(-5, -9), ch + Vector2(5, 0), ch + Vector2(-5, 9)]),
				bright, 2.6, true)
		else:
			if _hovered:
				draw_rect(Rect2(6, 2, w - 12, h - 4), Color(0.92, 0.72, 0.40, 0.13))
				draw_rect(Rect2(6, 2, w - 12, h - 4),
					Color(bright, 0.90), false, 1.6, true)
				_diamond(Vector2(30, h * 0.5), 6.0, bright)
				_diamond(Vector2(w - 30, h * 0.5), 6.0, bright)
				draw_circle(Vector2(w * 0.5 - 92, h * 0.5), 3.0, bright)
			# Hairline divider under every secondary option.
			draw_line(Vector2(24, h - 1), Vector2(w - 24, h - 1),
				Color(gold, 0.65 if _hovered else 0.32), 1.2, true)



class CreatorSwatch:
	extends Button
	## Circular glossy hair swatch / eye disc (concept creator panel).
	var swatch_color: Color = Color.WHITE
	var eye_tex: Texture2D
	var selected: bool = false:
		set(v):
			selected = v
			queue_redraw()
	var _hovered: bool = false

	func _init() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		mouse_entered.connect(func() -> void:
			_hovered = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 3.0
		var gold := Color(0.92, 0.72, 0.40)
		var bright := Color(1.0, 0.88, 0.52)
		if selected or _hovered or has_focus():
			draw_arc(c, r + 2.5, 0, TAU, 48,
				bright if selected else Color(gold, 0.75),
				2.4 if selected else 1.6, true)
		if eye_tex:
			# Eye art cropped from the concept, clipped to a disc by
			# drawing it then ringing it; corners are panel-navy.
			draw_texture_rect(eye_tex, Rect2(c - Vector2(r, r),
				Vector2(r, r) * 2.0), false)
			draw_arc(c, r, 0, TAU, 48, Color(gold, 0.55), 1.4, true)
		else:
			draw_circle(c, r, swatch_color.darkened(0.32))
			draw_circle(c + Vector2(-r * 0.14, -r * 0.20), r * 0.84,
				swatch_color)
			draw_circle(c + Vector2(-r * 0.30, -r * 0.38), r * 0.42,
				Color(1, 1, 1, 0.30))
			draw_circle(c + Vector2(-r * 0.38, -r * 0.48), r * 0.18,
				Color(1, 1, 1, 0.55))
			draw_arc(c, r - 1.5, PI * 0.15, PI * 0.85, 24,
				Color(1, 1, 1, 0.28), 2.0, true)
			draw_arc(c, r, 0, TAU, 48, Color(gold, 0.45), 1.2, true)
		if selected and not eye_tex:
			# Concept check mark on the chosen hair colour.
			var ink := Color(0.10, 0.08, 0.05, 0.85) \
				if swatch_color.get_luminance() > 0.45 \
				else Color(1.0, 0.94, 0.80, 0.95)
			draw_polyline(PackedVector2Array([
				c + Vector2(-r * 0.42, 0), c + Vector2(-r * 0.12, r * 0.34),
				c + Vector2(r * 0.48, -r * 0.38)]), ink, 3.2, true)


class CreatorThumb:
	extends Button
	## Hair-style thumbnail cropped from the concept art.
	var thumb_tex: Texture2D
	var selected: bool = false:
		set(v):
			selected = v
			queue_redraw()
	var _hovered: bool = false

	func _init() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		mouse_entered.connect(func() -> void:
			_hovered = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _draw() -> void:
		var gold := Color(0.92, 0.72, 0.40)
		var bright := Color(1.0, 0.88, 0.52)
		if thumb_tex:
			draw_texture_rect(thumb_tex, Rect2(Vector2.ZERO, size), false,
				Color.WHITE if selected or _hovered
				else Color(0.72, 0.74, 0.82, 0.92))
		if selected:
			draw_rect(Rect2(Vector2.ZERO, size), bright, false, 2.4, true)
			draw_rect(Rect2(Vector2(3, 3), size - Vector2(6, 6)),
				Color(gold, 0.55), false, 1.0, true)
		elif _hovered or has_focus():
			draw_rect(Rect2(Vector2.ZERO, size), Color(gold, 0.85),
				false, 1.8, true)
		else:
			draw_rect(Rect2(Vector2.ZERO, size), Color(gold, 0.35),
				false, 1.0, true)


class CreatorHeight:
	extends Control
	## Concept height slider: gold track, diamond knob, drag/click.
	signal value_changed(v: float)
	var min_value: float = 1.50
	var max_value: float = 1.95
	var value: float = 1.80:
		set(v):
			value = clampf(v, min_value, max_value)
			queue_redraw()
	var _dragging: bool = false

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_ALL

	func _frac() -> float:
		return (value - min_value) / (max_value - min_value)

	func _set_from_x(x: float) -> void:
		var v := min_value + clampf(x / maxf(size.x, 1.0), 0.0, 1.0) \
			* (max_value - min_value)
		v = snappedf(v, 0.01)
		if absf(v - value) > 0.0001:
			value = v
			value_changed.emit(value)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_dragging = mb.pressed
				if mb.pressed:
					_set_from_x(mb.position.x)
				accept_event()
		elif event is InputEventMouseMotion and _dragging:
			_set_from_x((event as InputEventMouseMotion).position.x)
			accept_event()
		elif event is InputEventKey and event.pressed:
			var k := (event as InputEventKey).keycode
			if k in [KEY_LEFT, KEY_RIGHT]:
				value = snappedf(value + (0.01 if k == KEY_RIGHT
					else -0.01), 0.01)
				value_changed.emit(value)
				accept_event()

	func _draw() -> void:
		var gold := Color(0.92, 0.72, 0.40)
		var bright := Color(1.0, 0.88, 0.52)
		var y := size.y * 0.5
		draw_line(Vector2(0, y), Vector2(size.x, y),
			Color(gold, 0.35), 2.0, true)
		var kx := size.x * _frac()
		draw_line(Vector2(0, y), Vector2(kx, y), bright, 2.6, true)
		for i in 9:  # ruler ticks
			var tx := size.x * float(i) / 8.0
			draw_line(Vector2(tx, y - 4), Vector2(tx, y + 4),
				Color(gold, 0.45), 1.0, true)
		var c := Vector2(kx, y)
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0, -10), c + Vector2(7, 0), c + Vector2(0, 10),
			c + Vector2(-7, 0)]), Color(0.16, 0.10, 0.04))
		draw_polyline(PackedVector2Array([
			c + Vector2(0, -10), c + Vector2(7, 0), c + Vector2(0, 10),
			c + Vector2(-7, 0), c + Vector2(0, -10)]), bright, 1.8, true)
		draw_circle(c, 2.4, bright)


class CreatorHotspot:
	extends Button
	## Transparent live button over baked concept art (Step Through
	## banner, Random/Reset, gear). Hover/focus = warm gold glow.
	var glow_rect: bool = false
	var _hovered: bool = false

	func _init(p_glow_rect := false) -> void:
		glow_rect = p_glow_rect
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		mouse_entered.connect(func() -> void:
			_hovered = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)

	func _draw() -> void:
		if not (_hovered or has_focus() or is_pressed()):
			return
		var bright := Color(1.0, 0.88, 0.52)
		if glow_rect:
			draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)),
				Color(1.0, 0.62, 0.25, 0.20 if is_pressed() else 0.13))
			draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)),
				Color(bright, 0.85), false, 1.8, true)
		else:
			draw_arc(size * 0.5, minf(size.x, size.y) * 0.5 - 2.0,
				0, TAU, 40, Color(bright, 0.80), 1.8, true)


class AppearancePreview:
	extends Control
	## Real 3D character preview: the selected roster model (GLB from
	## assets/characters, same paths main.gd's CHARACTER_REGISTRY uses) in
	## its own SubViewport world — lit, idling, swaying front
	## three-quarter (drag to turn, clamped), on a pedestal before a
	## halo backdrop; the height slider scales the figure in a fixed
	## frame. Hair is a fitted shell mesh per style on the head bone,
	## coloured on hair meshes only; eye colour shows as iris discs. If the model fails to load, an honest fallback label shows
	## instead of a fake figure.
	const NATIVE_H: Dictionary = {"Knight": 2.31, "Barbarian": 2.19,
		"Mage": 2.20, "Rogue": 2.19, "Rogue_Hooded": 2.25, "Ranger": 2.20}
	const HIDE_NODES: Array = ["1H_Sword", "1H_Sword_Offhand", "2H_Sword",
		"Round_Shield", "Badge_Shield", "Rectangle_Shield", "Spike_Shield",
		"Knife", "Knife_Offhand", "1H_Crossbow", "2H_Crossbow",
		"Throwable", "Knight_Helmet", "Rogue_Cape",
		"Barbarian_Cape", "Mage_Cape", "Ranger_Cape", "Staff", "Wand",
		"Bow", "1H_Axe", "2H_Axe", "1H_Axe_Offhand", "Mug", "Mage_Hat",
		"Barbarian_Hat", "Spellbook", "Spellbook_open", "1H_Wand",
		"2H_Staff", "Barbarian_Round_Shield"]
	const DEFAULT_MODEL := "res://assets/characters/Knight.glb"

	var model_path: String = DEFAULT_MODEL
	var model_loaded: bool = false
	var _appearance: Dictionary = {}
	var _turntable: Node3D
	var _model: Node3D
	var _hair: Node3D
	var _fallback: Label
	var _height_label: Label
	var _yaw: float = 0.48
	var _sway_t: float = 1.85
	var _dragging: bool = false
	var _resume_at: float = 0.0
	var _anim_t: float = 0.0
	var _base_scale := Vector3.ONE
	var _cape: Node3D
	var _eyes: Array = []

	func _init() -> void:
		custom_minimum_size = Vector2(392, 412)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		mouse_filter = MOUSE_FILTER_STOP
		var container := SubViewportContainer.new()
		container.set_anchors_preset(Control.PRESET_FULL_RECT)
		container.stretch = true
		container.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(container)
		var viewport := SubViewport.new()
		viewport.size = Vector2i(712, 824)
		viewport.own_world_3d = true
		viewport.transparent_bg = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		viewport.msaa_3d = Viewport.MSAA_DISABLED
		container.add_child(viewport)
		_build_stage(viewport)
		_fallback = UiKitRef.label("", 15, UiKitRef.TEXT,
			{"align": HORIZONTAL_ALIGNMENT_CENTER, "wrap": true,
			"outline": 6})
		_fallback.set_anchors_preset(Control.PRESET_CENTER)
		_fallback.offset_left = -120
		_fallback.offset_right = 120
		_fallback.offset_top = -40
		_fallback.offset_bottom = 40
		_fallback.visible = false
		add_child(_fallback)
		_height_label = UiKitRef.label("1.80 m", 16, UiKitRef.GOLD_BRIGHT,
			{"title": true, "align": HORIZONTAL_ALIGNMENT_LEFT,
			"outline": 6})
		_height_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		_height_label.offset_left = 12
		_height_label.offset_right = 112
		_height_label.offset_top = -30
		_height_label.offset_bottom = -4
		add_child(_height_label)

	func _build_stage(viewport: SubViewport) -> void:
		var env_node := WorldEnvironment.new()
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.05, 0.045, 0.05, 0.0)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.45, 0.55, 0.85)
		env.ambient_light_energy = 0.42
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 0.92
		env_node.environment = env
		viewport.add_child(env_node)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-42, -32, 0)
		sun.light_color = Color(0.82, 0.88, 1.0)
		sun.light_energy = 1.0
		sun.shadow_enabled = true
		viewport.add_child(sun)
		var fill := OmniLight3D.new()
		fill.position = Vector3(-1.4, 1.7, 2.8)
		fill.light_color = Color(0.65, 0.75, 1.0)
		fill.light_energy = 0.65
		fill.omni_range = 7.0
		viewport.add_child(fill)
		var rim := OmniLight3D.new()
		rim.position = Vector3(1.4, 2.2, -1.8)
		rim.light_color = Color(1.0, 0.72, 0.42)
		rim.light_energy = 1.1
		rim.omni_range = 7.0
		viewport.add_child(rim)
		# Glowing navy/gold platform (concept): dark disc, emissive
		# gold rings, rising gold particles. No halo disc, no brown.
		var stage := Node3D.new()
		viewport.add_child(stage)
		_disc(stage, Vector3(0, -0.07, 0), 0.78,
			Color(0.02, 0.04, 0.09))
		_disc(stage, Vector3(0, -0.02, 0), 0.64,
			Color(0.04, 0.07, 0.14))
		for ring_r in [0.62, 0.46]:
			var ring := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = ring_r - 0.012
			torus.outer_radius = ring_r + 0.012
			torus.rings = 64
			torus.ring_segments = 8
			var gm := StandardMaterial3D.new()
			gm.albedo_color = Color(1.0, 0.80, 0.42)
			gm.emission_enabled = true
			gm.emission = Color(1.0, 0.72, 0.30)
			gm.emission_energy_multiplier = 1.6
			torus.material = gm
			ring.mesh = torus
			ring.position = Vector3(0, 0.015, 0)
			stage.add_child(ring)
		var particles := GPUParticles3D.new()
		particles.amount = 90
		particles.lifetime = 2.6
		particles.preprocess = 2.6
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pm.emission_ring_axis = Vector3.UP
		pm.emission_ring_radius = 0.58
		pm.emission_ring_inner_radius = 0.30
		pm.emission_ring_height = 0.05
		pm.direction = Vector3.UP
		pm.spread = 14.0
		pm.initial_velocity_min = 0.18
		pm.initial_velocity_max = 0.42
		pm.gravity = Vector3.ZERO
		pm.scale_min = 0.6
		pm.scale_max = 1.4
		pm.color = Color(1.0, 0.84, 0.48, 0.85)
		particles.process_material = pm
		var quad := QuadMesh.new()
		quad.size = Vector2(0.02, 0.02)
		var qm := StandardMaterial3D.new()
		qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qm.albedo_color = Color(1.0, 0.84, 0.48)
		qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		qm.vertex_color_use_as_albedo = true
		quad.material = qm
		particles.draw_pass_1 = quad
		particles.position = Vector3(0, 0.03, 0)
		stage.add_child(particles)
		_turntable = Node3D.new()
		viewport.add_child(_turntable)
		var cam := Camera3D.new()
		cam.fov = 35.0
		viewport.add_child(cam)
		# Framed for the tallest figure (1.95 m + hair) so the height
		# slider visibly scales the model inside a fixed frame.
		cam.look_at_from_position(Vector3(0, 1.32, 4.15),
			Vector3(0, 1.05, 0), Vector3.UP)
		cam.current = true

	static func _flat(color: Color) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.85
		return m

	func _disc(parent: Node3D, pos: Vector3, radius: float,
			color: Color) -> void:
		var mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius
		cyl.bottom_radius = radius * 1.06
		cyl.height = 0.12
		cyl.radial_segments = 36
		cyl.material = _flat(color)
		mi.mesh = cyl
		mi.position = pos
		parent.add_child(mi)

	func _box3(parent: Node3D, pos: Vector3, size: Vector3,
			material: Material) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		mesh.material = material
		mi.mesh = mesh
		mi.position = pos
		parent.add_child(mi)
		return mi

	func _sphere3(parent: Node3D, pos: Vector3, radius: float,
			material: Material) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0
		mesh.radial_segments = 18
		mesh.rings = 10
		mesh.material = material
		mi.mesh = mesh
		mi.position = pos
		parent.add_child(mi)
		return mi

	func set_model_path(path: String) -> void:
		if path == "":
			path = DEFAULT_MODEL
		if path == model_path and model_loaded:
			return
		model_path = path
		_load_model()

	func _load_model() -> void:
		if _model:
			_turntable.remove_child(_model)
			_model.queue_free()
			_model = null
		model_loaded = false
		var scene: PackedScene = null
		if ResourceLoader.exists(model_path):
			scene = load(model_path)
		if scene == null:
			_fallback.text = "Character model unavailable\n%s" % model_path
			_fallback.visible = true
			return
		_fallback.visible = false
		_model = scene.instantiate() as Node3D
		_turntable.add_child(_model)
		for node_name in HIDE_NODES:
			var node := _model.find_child(node_name, true, false)
			if node:
				(node as Node3D).visible = false
		_cape = _model.find_child("Knight_Cape", true, false) as Node3D
		if _cape == null:
			_cape = _model.find_child("Mage_Cape", true, false) as Node3D
		var anim := _model.find_child("AnimationPlayer", true, false) \
			as AnimationPlayer
		if anim and anim.has_animation("Idle"):
			anim.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
			anim.play("Idle")
		model_loaded = true
		_apply_appearance()

	func set_appearance(a: Dictionary) -> void:
		_appearance = a.duplicate()
		_height_label.text = "%.2f m" % float(a.get("height_m", 1.80))
		if not model_loaded:
			_load_model()
		else:
			_apply_appearance()

	func _native_height() -> float:
		var base := model_path.get_file().get_basename()
		return float(NATIVE_H.get(base, 2.25))

	func _apply_appearance() -> void:
		if _model == null:
			return
		var height_m := float(_appearance.get("height_m", 1.80))
		var factor := height_m / _native_height()
		# De-chibi: tall + slender (concept proportions), not a
		# uniform scale-up of the chibi KayKit figure.
		_base_scale = Vector3(factor * 0.78, factor * 1.24, factor * 0.78)
		_model.scale = _base_scale
		_rebuild_hair_and_eyes()

	## Parametric hair shell: a smooth dome whose hairline is high at
	## the forehead, lower at the sides and lowest at the nape — one
	## continuous mesh fitted to the KayKit head (centre y+0.50 rel.
	## head bone, half-extents ~0.54/0.55/0.51), never floating blobs.
	func _hair_shell(parent: Node3D, mat: Material, radii: Vector3,
			front_deg: float, side_deg: float, back_deg: float) -> void:
		var centre := Vector3(0, 0.51, 0.015)
		var around := 36
		var down := 14
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var uvs := PackedVector2Array()
		var indices := PackedInt32Array()
		for j in down + 1:
			for i in around + 1:
				var az := TAU * float(i) / float(around)  # 0 = +Z (face)
				# Hairline polar angle by azimuth: front->side->back.
				var facing := cos(az)  # 1 front, 0 side, -1 back
				var limit := side_deg
				if facing > 0.0:
					limit = lerpf(side_deg, front_deg, facing)
				else:
					limit = lerpf(side_deg, back_deg, -facing)
				var polar := deg_to_rad(limit) * float(j) / float(down)
				var dir := Vector3(sin(polar) * sin(az), cos(polar),
					sin(polar) * cos(az))
				verts.append(centre + Vector3(dir.x * radii.x,
					dir.y * radii.y, dir.z * radii.z))
				normals.append(dir.normalized())
				uvs.append(Vector2(float(i) / around, float(j) / down))
		for j in down:
			for i in around:
				var a := j * (around + 1) + i
				var b := a + around + 1
				indices.append_array([a, b, a + 1, a + 1, b, b + 1])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.name = "HairShell"
		mi.mesh = mesh
		mi.material_override = mat
		parent.add_child(mi)

	func _tapered(parent: Node3D, pos: Vector3, top_r: float,
			bottom_r: float, height: float, mat: Material,
			rot := Vector3.ZERO) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = top_r
		cyl.bottom_radius = bottom_r
		cyl.height = height
		cyl.radial_segments = 12
		cyl.material = mat
		mi.mesh = cyl
		mi.position = pos
		mi.rotation = rot
		parent.add_child(mi)
		return mi

	func _rebuild_hair_and_eyes() -> void:
		_eyes.clear()
		if _hair:
			_hair.get_parent().remove_child(_hair)
			_hair.queue_free()
			_hair = null
		var head := _model.find_child("DiveHeadAttach", true, false) \
			as Node3D
		if head == null:
			var skeleton := _model.find_child("Skeleton3D", true, false) \
				as Skeleton3D
			if skeleton and skeleton.find_bone("head") >= 0:
				var attach := BoneAttachment3D.new()
				attach.name = "DiveHeadAttach"
				attach.bone_name = "head"
				skeleton.add_child(attach)
				head = attach
			else:
				head = Node3D.new()
				head.name = "DiveHeadAttach"
				head.position = Vector3(0, _native_height() * 0.54, 0)
				_model.add_child(head)
		var hair_color: Color = _appearance.get("hair_colour",
			Color(0.35, 0.20, 0.11))
		var eye_color: Color = _appearance.get("eye_colour",
			Color(0.30, 0.18, 0.10))
		var style := str(_appearance.get("hair_style", "Swept"))
		# Colour applies to hair meshes ONLY — body/head materials are
		# never touched here.
		var hair_mat := _flat(hair_color)
		hair_mat.roughness = 0.88
		hair_mat.metallic_specular = 0.05
		hair_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var hair_dark := _flat(hair_color.darkened(0.28))
		hair_dark.roughness = 0.9
		hair_dark.metallic_specular = 0.05
		hair_dark.cull_mode = BaseMaterial3D.CULL_DISABLED
		_hair = Node3D.new()
		_hair.name = "DiveHair"
		_hair.set_meta("style", style)
		_hair.set_meta("hair_colour", hair_color)
		head.add_child(_hair)
		match style:
			"Crop":
				_hair_shell(_hair, hair_mat, Vector3(0.622, 0.657, 0.592),
					54.0, 84.0, 98.0)
			"Wild":
				_hair_shell(_hair, hair_mat, Vector3(0.647, 0.692, 0.617),
					66.0, 108.0, 122.0)
				for i in 9:
					var a := -1.25 + float(i) * 0.3125
					var spike := _tapered(_hair, Vector3(sin(a) * 0.38,
						1.04 - absf(a) * 0.16, -0.10 + cos(a) * 0.16),
						0.012, 0.12, 0.60, hair_mat,
						Vector3(-0.28, 0, -a * 0.8))
					spike.scale.z = 0.55
				for side in [-1.0, 1.0]:
					var side_spike := _tapered(_hair,
						Vector3(side * 0.52, 0.72, -0.02), 0.01, 0.09,
						0.38, hair_mat, Vector3(0, 0, side * -1.15))
					side_spike.scale.z = 0.55
			"Topknot":
				_hair_shell(_hair, hair_mat, Vector3(0.627, 0.662, 0.597),
					58.0, 92.0, 108.0)
				var knot := _sphere3(_hair, Vector3(0, 1.26, -0.14),
					0.17, hair_mat)
				knot.name = "HairKnot"
				knot.scale = Vector3(1.0, 0.88, 1.0)
				_tapered(_hair, Vector3(0, 0.72, -0.50), 0.085, 0.03,
					0.78, hair_dark, Vector3(0.22, 0, 0))
			"Long":
				_hair_shell(_hair, hair_mat, Vector3(0.642, 0.682, 0.612),
					62.0, 118.0, 138.0)
				# Back curtain: one tapered fall to the shoulder blades.
				var fall := _tapered(_hair, Vector3(0, -0.05, -0.47),
					0.34, 0.26, 1.25, hair_mat, Vector3(0.06, 0, 0))
				fall.name = "HairFall"
				fall.scale = Vector3(1.45, 1.0, 0.42)
				for side in [-1.0, 1.0]:
					var lock := _tapered(_hair,
						Vector3(side * 0.50, 0.05, 0.10), 0.11, 0.055,
						0.95, hair_mat, Vector3(0.05, 0, side * 0.06))
					lock.scale.z = 0.6
			"Braided":
				_hair_shell(_hair, hair_mat, Vector3(0.637, 0.672, 0.607),
					60.0, 110.0, 126.0)
				# Plait over one shoulder: overlapping angled segments.
				for i in 7:
					var seg := _sphere3(_hair, Vector3(
						0.34 + (0.045 if i % 2 == 0 else -0.045),
						0.28 - float(i) * 0.17, 0.30 - float(i) * 0.015),
						0.125 - float(i) * 0.009,
						hair_mat if i % 2 == 0 else hair_dark)
					seg.name = "BraidSegment"
					seg.scale = Vector3(1.15, 0.78, 0.72)
					seg.rotation.z = 0.55 if i % 2 == 0 else -0.55
				_tapered(_hair, Vector3(0.34, -0.82, 0.20), 0.045,
					0.012, 0.22, hair_dark)
			_:  # Swept: shell + flattened fringe swept across forehead.
				_hair_shell(_hair, hair_mat, Vector3(0.637, 0.677, 0.607),
					64.0, 106.0, 124.0)
				var fringe := _sphere3(_hair, Vector3(0.12, 0.82, 0.37),
					0.30, hair_mat)
				fringe.name = "HairFringe"
				fringe.scale = Vector3(1.15, 0.26, 0.42)
				fringe.rotation.z = -0.22
				fringe.rotation.y = 0.18
		# Eyes: white + coloured iris proud of the face surface
		# (baked eyes sit at x±0.24, face front z≈0.45 at that height),
		# so the chosen eye colour actually reads from the front.
		var white_mat := _flat(Color(0.97, 0.96, 0.94))
		var eye_mat := StandardMaterial3D.new()
		eye_mat.albedo_color = eye_color
		eye_mat.emission_enabled = true
		eye_mat.emission = eye_color
		eye_mat.emission_energy_multiplier = 0.55
		eye_mat.roughness = 0.25
		for side in [-1.0, 1.0]:
			var white := _sphere3(_hair, Vector3(side * 0.225, 0.30,
				0.425), 0.072, white_mat)
			white.name = "EyeWhite"
			white.scale = Vector3(0.88, 1.12, 0.38)
			_eyes.append(white)
			var iris := _sphere3(_hair, Vector3(side * 0.225, 0.30,
				0.452), 0.050, eye_mat)
			iris.name = "EyeIris"
			iris.set_meta("eye_colour", eye_color)
			iris.scale = Vector3(0.85, 1.15, 0.35)
			_eyes.append(iris)
			var pupil := _sphere3(_hair, Vector3(side * 0.225, 0.30,
				0.472), 0.022, _flat(Color(0.04, 0.03, 0.03)))
			pupil.name = "EyePupil"
			pupil.scale = Vector3(0.85, 1.2, 0.3)

	func _process(delta: float) -> void:
		if _turntable == null:
			return
		_anim_t += delta
		# Front three-quarter sway; drag turns further, then resumes.
		if not _dragging and Time.get_ticks_msec() > _resume_at:
			_sway_t += delta
			_yaw = 0.38 * sin(_sway_t * 0.45)
		_turntable.rotation.y = _yaw
		if _model:
			# Idle breathing: gentle rise + chest-scale pulse.
			var breath := sin(_anim_t * 1.7)
			_model.position.y = 0.012 * breath
			_model.scale = _base_scale * Vector3(
				1.0 + 0.006 * breath, 1.0 + 0.010 * breath,
				1.0 + 0.006 * breath)
		if _hair and is_instance_valid(_hair):
			# Hair sway in a slow breeze.
			_hair.rotation.z = 0.035 * sin(_anim_t * 1.3)
			_hair.rotation.x = 0.025 * sin(_anim_t * 1.1 + 0.7)
		if _cape and is_instance_valid(_cape):
			_cape.rotation.x = 0.06 * sin(_anim_t * 1.25 + 1.2)
			_cape.rotation.z = 0.04 * sin(_anim_t * 0.9)
		# Blink every ~3.4 s (120 ms lid close via eye squash).
		var blink_phase := fmod(_anim_t, 3.4)
		var lid := 1.0
		if blink_phase > 3.28:
			lid = 0.12
		for eye in _eyes:
			if is_instance_valid(eye):
				(eye as Node3D).scale.y = 1.12 * lid

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_dragging = mb.pressed
				if not mb.pressed:
					_resume_at = Time.get_ticks_msec() + 2500
				_sway_t = asin(clampf(_yaw / 0.38, -1.0, 1.0)) / 0.45
				accept_event()
		elif event is InputEventMouseMotion and _dragging:
			_yaw = clampf(_yaw + (event as InputEventMouseMotion).relative.x * 0.012, -1.45, 1.45)
			accept_event()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	appearance = default_appearance()


static func default_appearance() -> Dictionary:
	return {
		"hair_colour": HAIR_COLOURS[4].color,
		"hair_colour_name": HAIR_COLOURS[4].name,
		"hair_style": "Long",
		"eye_colour": EYE_COLOURS[3].color,
		"eye_colour_name": EYE_COLOURS[3].name,
		"height_m": REFERENCE_HEIGHT_M,
		"height_scale": 1.0,
	}


## Begin the sequence. opts: player_name, floor, date_text,
## stop_at_creator (bool), on_appearance (Callable), appearance (dict to
## start from), durations scale via "speed" (default 1; tests use advance()).
func start(opts := {}) -> void:
	_opts = opts.duplicate()
	language = str(opts.get("language", language))
	if opts.has("appearance"):
		set_appearance(opts.appearance, false)
	_on_appearance = opts.get("on_appearance", Callable())
	_build_ui()
	_started = true
	_enter_state("command")


func _build_ui() -> void:
	for child in get_children():
		child.queue_free()
	_backdrop = TextureRect.new()
	# Full concept plate (menu painted out): castle, moon, waterfalls
	# and title all visible behind a small translucent panel.
	_backdrop.texture = load("res://assets/ui/threshold-backdrop-clean.jpg")
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)
	_backdrop.resized.connect(func() -> void:
		_backdrop.pivot_offset = _backdrop.size * 0.5)
	_backdrop_fx = BackdropFX.new()
	add_child(_backdrop_fx)
	_tunnel = DiveView.new()
	add_child(_tunnel)
	_title = UiKitRef.title_label("", 34, UiKitRef.GOLD_BRIGHT, 4.0)
	_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title.offset_left = -420
	_title.offset_right = 420
	_title.offset_top = 30
	_title.offset_bottom = 78
	add_child(_title)
	_subtitle = UiKitRef.label("", 19, Color(1.0, 0.97, 0.90),
		{"serif": true, "italic": true, "align": HORIZONTAL_ALIGNMENT_CENTER,
		"shadow": true, "outline": 7})
	_subtitle.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_subtitle.offset_left = -420
	_subtitle.offset_right = 420
	_subtitle.offset_top = 80
	_subtitle.offset_bottom = 108
	add_child(_subtitle)
	_panel = PanelContainer.new()
	var panel_style := StyleBoxFlat.new()
	_panel_style = panel_style
	panel_style.bg_color = Color(0.015, 0.03, 0.06, 0.90)
	panel_style.border_color = Color(0.85, 0.68, 0.35, 0.75)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(2)
	panel_style.shadow_color = Color(0, 0, 0, 0.55)
	panel_style.shadow_size = 18
	panel_style.shadow_offset = Vector2(0, 6)
	_panel.add_theme_stylebox_override("panel", panel_style)
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -330
	_panel.offset_right = 330
	_panel.offset_top = -150
	_panel.offset_bottom = 210
	add_child(_panel)
	_frame = MenuFrame.new()
	_frame.target = _panel
	add_child(_frame)
	_panel.resized.connect(_frame.queue_redraw)
	_panel_box = VBoxContainer.new()
	_panel_box.add_theme_constant_override("separation", 12)
	_panel.add_child(_panel_box)
	_build_creator()



func _divider() -> HSeparator:
	var sep := HSeparator.new()
	var style := StyleBoxLine.new()
	style.color = Color(UiKitRef.GOLD, 0.65)
	style.thickness = 2
	sep.add_theme_stylebox_override("separator", style)
	sep.mouse_filter = MOUSE_FILTER_IGNORE
	return sep


func _thin_rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(UiKitRef.GOLD, 0.55)
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _set_hint(_text: String) -> void:
	# Bottom hint bar removed entirely (user order) — no-op.
	pass


func _clear_panel() -> void:
	for child in _panel_box.get_children():
		_panel_box.remove_child(child)
		child.queue_free()
	# _preview is the creator's hidden sync preview; keep it alive.


func _enter_state(next: String) -> void:
	state = next
	_elapsed = 0.0
	if _title == null:
		state_changed.emit(state)
		return
	_clear_panel()
	if _welcome_enter and is_instance_valid(_welcome_enter):
		_welcome_enter.queue_free()
	_welcome_enter = null
	_panel_box.add_theme_constant_override("separation", 12)
	var is_command := state == "command"
	_backdrop.visible = is_command
	if _backdrop_fx:
		_backdrop_fx.visible = is_command
	if _frame:
		_frame.visible = state in ["command", "welcome"]
		_frame.queue_redraw()
	if _creator_root:
		_creator_root.visible = state == "appearance"
	_tunnel.visible = not is_command and state != "appearance"
	_tunnel.welcome_art = state == "welcome"
	_tunnel.fade = 0.96 if state == "welcome" else 0.0
	_tunnel.queue_redraw()
	# Welcome title is baked into the concept art; hide ours there.
	_title.visible = false
	_subtitle.visible = false
	_panel.visible = state in ["command", "welcome"]
	if is_command:
		# Smaller, lower, translucent: backdrop stays the hero.
		_panel.offset_left = -205
		_panel.offset_right = 205
		_panel.offset_top = -95
		_panel.offset_bottom = 235
		_panel_style.bg_color = Color(0.015, 0.03, 0.06, 0.44)
	else:
		_panel_style.bg_color = Color(0.015, 0.03, 0.06, 0.90)
		_panel.offset_left = -330
		_panel.offset_right = 330
		_panel.offset_top = -150
		_panel.offset_bottom = 210
	match state:
		"command":
			_panel_box.add_theme_constant_override("separation", 9)
			_panel_box.add_child(UiKitRef.label("MAIN MENU",
				13, Color(0.93, 0.87, 0.72), {"title": true,
				"weight": 600, "spacing": 5.0,
				"align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 4}))
			_panel_box.add_child(UiKitRef.gold_rule())
			var speak := MenuOption.new("OPEN SKYGATE", true, 25)
			speak.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			speak.pressed.connect(submit_command)
			_panel_box.add_child(speak)
			var cont := MenuOption.new("CONTINUE", false, 19)
			cont.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			cont.pressed.connect(submit_command)
			_panel_box.add_child(cont)
			var settings := MenuOption.new("SETTINGS", false, 19)
			settings.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			settings.pressed.connect(func() -> void:
				menu_action.emit("settings"))
			_panel_box.add_child(settings)
			var exit_btn := MenuOption.new("EXIT TO TITLE", false, 19)
			exit_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			exit_btn.pressed.connect(func() -> void:
				menu_action.emit("exit_title"))
			_panel_box.add_child(exit_btn)
			_panel_box.add_child(UiKitRef.label(
				"Speak the threshold words: “%s”" % COMMAND_PHRASE,
				14, UiKitRef.TEXT_DIM, {"serif": true, "italic": true,
				"align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 4}))
			_panel_box.add_child(UiKitRef.label("—  THE SKY AWAITS  —",
				11, UiKitRef.TEXT_DIM, {"title": true, "spacing": 3.0,
				"align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 4}))
			voice_command_requested.emit(COMMAND_PHRASE)
		"tunnel":
			_title.text = ""
			_subtitle.text = ""
			_set_hint("Crossing the sky…")
		"welcome":
			# Concept screen: dawn castle art, navy/gold floor plaque
			# over the baked panel, wax seal, navy ENTER banner.
			var floor_num := int(_opts.get("floor", 1))
			var floor_name: String = {1: "THE SKYWARD CITADEL",
				2: "THE AMBER WILDS", 3: "FROSTREACH"}.get(
				floor_num, "THE FLOATING CASTLE")
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 22)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			_panel_box.add_child(row)
			var left := VBoxContainer.new()
			left.add_theme_constant_override("separation", 5)
			left.alignment = BoxContainer.ALIGNMENT_CENTER
			left.add_child(UiKitRef.title_label(
				"FLOOR %d" % floor_num, 34, UiKitRef.GOLD_BRIGHT, 4.0))
			left.add_child(UiKitRef.gold_rule(210))
			left.add_child(UiKitRef.label(floor_name, 15,
				Color(0.93, 0.87, 0.72), {"title": true, "spacing": 2.0,
				"align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 4}))
			var date_line := str(_opts.get("date_text", ""))
			if date_line != "":
				left.add_child(UiKitRef.label(date_line, 14,
					UiKitRef.TEXT_DIM, {"serif": true, "italic": true,
					"align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 4}))
			row.add_child(left)
			var seal := UiKitRef.make_wax_seal("B", 92.0)
			seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(seal)
			var right := VBoxContainer.new()
			right.alignment = BoxContainer.ALIGNMENT_CENTER
			right.add_child(UiKitRef.label(
				"Begin your journey\nabove the clouds.", 17,
				UiKitRef.TEXT, {"serif": true,
				"align": HORIZONTAL_ALIGNMENT_CENTER, "outline": 4}))
			row.add_child(right)
			_welcome_enter = MenuOption.new("ENTER", true, 22, true)
			_welcome_enter.custom_minimum_size = Vector2(340, 56)
			_welcome_enter.set_anchors_preset(Control.PRESET_CENTER)
			_welcome_enter.offset_left = -170
			_welcome_enter.offset_right = 170
			_welcome_enter.offset_top = 232
			_welcome_enter.offset_bottom = 288
			_welcome_enter.pressed.connect(advance)
			add_child(_welcome_enter)
			_set_hint("")
		"appearance":
			# Concept creator screen: plate + live overlay (title,
			# hero and class are baked into the art).
			if _preview and is_instance_valid(_preview):
				_preview.set_model_path(str(_opts.get("model_path",
					_opts.get("character_path", ""))))
				_preview.set_appearance(appearance)
			_creator_refresh()
			_set_hint("Shape yourself, then step through")
		"done":
			_title.text = ""
			_subtitle.text = ""
			_panel.visible = false
			_set_hint("")
	if state != "appearance":
		_title.offset_top = 30
		_title.offset_bottom = 78
		_subtitle.offset_top = 80
		_subtitle.offset_bottom = 108
	# Appearance content sits well inside the carved border so the
	# first heading is never struck through / clipped by the frame.
	var pstyle := _panel.get_theme_stylebox("panel") as StyleBox
	if pstyle:
		var inset := 28.0 if state == "appearance" else 20.0
		pstyle.content_margin_left = inset
		pstyle.content_margin_right = inset
		pstyle.content_margin_top = inset - 2.0
		pstyle.content_margin_bottom = inset - 2.0
	match state:
		"welcome":
			_panel.offset_left = -300
			_panel.offset_right = 300
			_panel.offset_top = 6
			_panel.offset_bottom = 164
			_panel_style.bg_color = Color(0.015, 0.03, 0.06, 0.88)
		"command":
			_panel.offset_left = -240
			_panel.offset_right = 240
			_panel.offset_top = -145
			_panel.offset_bottom = 245
		_:
			_panel.offset_left = -320
			_panel.offset_right = 320
			_panel.offset_top = -55
			_panel.offset_bottom = 155
	state_changed.emit(state)
	if state == "done":
		finished.emit(result_dict())


## Move to the next state in STATES order. Returns the new state.
func advance() -> String:
	var idx := STATES.find(state)
	if idx < 0 or idx >= STATES.size() - 1:
		return state
	var next: String = STATES[idx + 1]
	if state == "welcome":
		character_creation_requested.emit(result_dict())
		if bool(_opts.get("stop_at_creator", false)):
			next = "done"
	_enter_state(next)
	return state


## Skip straight to a later state (marks the run as skipped).
func skip_to(target: String) -> String:
	if not target in STATES:
		return state
	_skipped = true
	_enter_state(target)
	return state


## The threshold words were spoken/tapped. Only valid in "command".
func submit_command() -> bool:
	if state != "command":
		return false
	advance()
	return true


## Voice hook: feed a speech transcript; a fuzzy match on the threshold
## words crosses the threshold. Returns whether it matched.
func submit_voice_transcript(text: String) -> bool:
	if state != "command":
		return false
	var heard := text.to_lower()
	for mark in [",", ".", "!", "?", ":", ";", "\"", "'"]:
		heard = heard.replace(mark, " ")
	var words := heard.split(" ", false)
	if "skygate" in words and "open" in words:
		return submit_command()
	return false


func select_language(code: String) -> bool:
	for lang in LANGUAGES:
		if lang.code == code:
			language = code
			language_selected.emit(code)
			return true
	return false


func set_appearance(data: Dictionary, notify := true) -> void:
	var merged := default_appearance()
	merged.merge(appearance, true)
	merged.merge(data, true)
	merged.height_m = clampf(float(merged.height_m),
		HEIGHT_RANGE.x, HEIGHT_RANGE.y)
	merged.height_scale = float(merged.height_m) / REFERENCE_HEIGHT_M
	appearance = merged
	if _started and state == "appearance":
		_creator_refresh()
	if _preview and is_instance_valid(_preview):
		_preview.set_appearance(appearance)
	if notify:
		_on_appearance_changed(appearance)


func _on_appearance_changed(data: Dictionary) -> void:
	appearance = data.duplicate()
	if _preview and is_instance_valid(_preview):
		_preview.set_appearance(appearance)
	appearance_changed.emit(appearance.duplicate())
	if _on_appearance.is_valid():
		_on_appearance.call(appearance.duplicate())


func result_dict() -> Dictionary:
	return {"language": language, "appearance": appearance.duplicate(),
		"senses_checked": senses_checked.duplicate(),
		"command_phrase": COMMAND_PHRASE, "skipped": _skipped}


func _process(delta: float) -> void:
	if not _started or state == "done":
		return
	var speed := maxf(0.1, float(_opts.get("speed", 1.0)))
	_elapsed += delta * speed
	if state == "command" and _backdrop and _backdrop.visible:
		# Animated backdrop: slow pan + breathing zoom (overscaled so
		# edges never show), FX layer redrawn at 20 Hz. Cheap: one
		# texture transform + ~150 primitive draws, no shaders.
		_anim_t += delta
		# Mouse parallax: backdrop drifts against the cursor, FX
		# layers shift by depth (see BackdropFX).
		var vp := get_viewport_rect().size
		var mp := get_global_mouse_position()
		var target := Vector2(
			clampf(mp.x / maxf(vp.x, 1.0), 0.0, 1.0) - 0.5,
			clampf(mp.y / maxf(vp.y, 1.0), 0.0, 1.0) - 0.5) * 2.0
		_parallax = _parallax.lerp(target, minf(delta * 3.0, 1.0))
		# Breathing zoom about the centre + a whisper of vertical
		# drift only. NO horizontal pan/parallax: the title is baked
		# into the backdrop, so any x shift knocks it off the menu
		# panel's centre axis (user defect, 21 Dec).
		var zoom := 1.035 + 0.008 * sin(_anim_t * 0.11)
		_backdrop.scale = Vector2.ONE * zoom
		_backdrop.position = Vector2(0.0,
			cos(_anim_t * 0.05) * 4.0 - _parallax.y * 3.0)
		_fx_acc += delta
		if _fx_acc >= 1.0 / 30.0 and _backdrop_fx:
			_fx_acc = 0.0
			_backdrop_fx.t = _anim_t
			_backdrop_fx.parallax = _parallax
			_backdrop_fx.queue_redraw()
	if _tunnel and _tunnel.visible:
		_tunnel.diving = state == "tunnel"
		if state == "tunnel":
			_tunnel.progress = clampf(
				_elapsed / float(DURATIONS.tunnel), 0.0, 1.0)
			_tunnel.queue_redraw()
		elif state == "welcome":
			# Bloom from the dive fades out over the welcome screen.
			var f := clampf(1.0 - _elapsed / 0.8, 0.0, 1.0) * 0.96
			if absf(f - _tunnel.fade) > 0.001:
				_tunnel.fade = f
				_tunnel.queue_redraw()
	if state == "appearance" and _creator_root and _creator_root.visible:
		_anim_t += delta
		# Fit the 1280x720 stage into the window (letterboxed).
		var vp := get_viewport_rect().size
		var fit := minf(vp.x / 1280.0, vp.y / 720.0)
		_creator_stage.scale = Vector2.ONE * fit
		# Living hero: breathing + sway + drag-turn + mouse parallax
		# + height-slider scale, all about his feet on the platform.
		if not _creator_dragging:
			_creator_drag = lerpf(_creator_drag, 0.0, minf(delta * 0.7, 1.0))
		var mp := get_global_mouse_position()
		var target := Vector2(
			clampf(mp.x / maxf(vp.x, 1.0), 0.0, 1.0) - 0.5,
			clampf(mp.y / maxf(vp.y, 1.0), 0.0, 1.0) - 0.5) * 2.0
		_parallax = _parallax.lerp(target, minf(delta * 2.5, 1.0))
		var height_factor := 1.0 + (float(appearance.height_m)
			- REFERENCE_HEIGHT_M) * 0.14
		var breath := 1.0 + 0.0035 * sin(_anim_t * 1.55)
		_creator_hero.scale = Vector2.ONE * height_factor * breath
		_creator_hero.rotation = 0.0028 * sin(_anim_t * 0.62) \
			+ _creator_drag
		_creator_hero.position = Vector2(
			-_parallax.x * 5.0 + _creator_drag * 260.0,
			-_parallax.y * 3.0 + 1.6 * sin(_anim_t * 1.55))
	match state:
		"tunnel":
			if _elapsed >= float(DURATIONS.tunnel):
				advance()
		"welcome":
			pass  # waits for ENTER, like the concept


func _unhandled_input(event: InputEvent) -> void:
	if not _started or not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if state == "welcome" and key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			advance()
			get_viewport().set_input_as_handled()
		elif state == "command" and key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			submit_command()
			get_viewport().set_input_as_handled()
		elif key == KEY_ESCAPE and state in ["tunnel", "welcome"]:
			_skipped = true
			advance()
			get_viewport().set_input_as_handled()
		elif state == "appearance" and key == KEY_R:
			_creator_randomize()
			get_viewport().set_input_as_handled()
		elif state == "appearance" and key == KEY_ESCAPE:
			_enter_state("welcome")  # baked "Esc Back" hint
			get_viewport().set_input_as_handled()
		elif state == "appearance" and key in [KEY_ENTER, KEY_KP_ENTER]:
			advance()
			get_viewport().set_input_as_handled()


## --- Creator ("Your Reflection") concept screen -------------------
## Full-bleed plate from the generated concept art (panel interior
## repainted navy; hero/title/class/APPEARANCE header/Step Through
## banner kept) with live controls at the concept's exact positions.
## Stage is authored at 1280x720 and scaled to fit, so overlay and
## plate never drift apart. Hero layer = same plate masked to the
## swordsman, breathing/swaying/parallaxing over the identical base.
const CREATOR_HAIR_DISPLAY := {"Silver": "Silver White",
	"Raven": "Raven Black", "Chestnut": "Chestnut", "Ember": "Ember",
	"Wheat": "Wheat Gold", "Verdant": "Verdant", "Sky": "Sky Blue",
	"Violet": "Violet"}
const CREATOR_STYLE_DISPLAY := {"Long": "Flowing Long",
	"Swept": "Swept", "Braided": "Braided", "Topknot": "Topknot",
	"Crop": "Crop", "Wild": "Wild"}
const CREATOR_EYE_DISPLAY := {"Blue": "Moon Blue", "Brown": "Umber",
	"Amber": "Amber", "Green": "Verdant", "Grey": "Moon Grey",
	"Violet": "Violet"}
## Thumbnail order (concept crops) -> hair styles; Topknot is reached
## with the pager arrows, which cycle all six styles.
const CREATOR_THUMB_STYLES: Array = ["Long", "Braided", "Swept",
	"Crop", "Wild"]
## Eye crops in atlas order: blue, grey, amber, green, red, purple,
## near-black. Map each game eye colour to its closest crop.
const CREATOR_HAIR_ORDER: Array = [4, 0, 1, 2, 3, 6, 7, 5]
const CREATOR_EYE_ORDER: Array = [3, 4, 1, 2, 5, 0]
const CREATOR_EYE_CROP := {"Blue": 0, "Grey": 1, "Amber": 2,
	"Green": 3, "Violet": 5, "Brown": 6}

const CREATOR_HERO_SHADER := """
shader_type canvas_item;
uniform vec4 hair_tint : source_color = vec4(0.82, 0.84, 0.88, 1.0);
uniform float tint_strength = 0.0;
float feather(float v, float a, float b) {
	return smoothstep(a, b, v);
}
void fragment() {
	vec4 col = texture(TEXTURE, UV);
	// Mask to the swordsman (feathered box, title zone excluded).
	float m = feather(UV.x, 0.055, 0.10) * (1.0 - feather(UV.x, 0.50, 0.555));
	m *= feather(UV.y, 0.075, 0.13) * (1.0 - feather(UV.y, 0.965, 0.995));
	// Keep baked title (top-left) and CLASS block (bottom-left)
	// out of the moving layer so they never ghost.
	m *= mix(feather(UV.y, 0.24, 0.295), 1.0, feather(UV.x, 0.25, 0.315));
	m *= mix(1.0 - feather(UV.y, 0.585, 0.65), 1.0, feather(UV.x, 0.195, 0.265));
	// Hair tint: bright, desaturated pixels inside the hair zones
	// (flowing hair + head; white shirt sits outside both).
	bool hair_zone = (UV.x > 0.125 && UV.x < 0.318 && UV.y > 0.165 && UV.y < 0.50)
		|| (UV.x > 0.29 && UV.x < 0.39 && UV.y > 0.085 && UV.y < 0.24);
	// Never tint the moon.
	if (distance(UV * vec2(1.778, 1.0), vec2(0.24 * 1.778, 0.10)) < 0.108) {
		hair_zone = false;
	}
	if (hair_zone && tint_strength > 0.001) {
		float lum = dot(col.rgb, vec3(0.299, 0.587, 0.114));
		float sat = max(col.r, max(col.g, col.b)) - min(col.r, min(col.g, col.b));
		float w = smoothstep(0.32, 0.72, lum) * (1.0 - smoothstep(0.10, 0.30, sat));
		vec3 tinted = hair_tint.rgb * (0.35 + lum * 1.05);
		col.rgb = mix(col.rgb, tinted, w * tint_strength);
	}
	col.a *= m;
	COLOR = col;
}
"""


func _c_label(text: String, pos: Vector2, width: float,
		align := HORIZONTAL_ALIGNMENT_LEFT, serif := false,
		font_size := 14) -> Label:
	var l := UiKitRef.label(text, font_size,
		Color(0.95, 0.91, 0.82),
		{"serif": serif, "title": not serif, "spacing": 2.0,
		"align": align, "outline": 4})
	l.position = pos
	l.size = Vector2(width, 24)
	_creator_stage.add_child(l)
	return l


func _c_atlas(path: String, region: Rect2) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = load(path)
	at.region = region
	return at


func _build_creator() -> void:
	_creator_root = Control.new()
	_creator_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_creator_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_creator_root.visible = false
	add_child(_creator_root)
	# Letterbox fill: same plate, dimmed, covered.
	var fill := TextureRect.new()
	fill.texture = load("res://assets/ui/creator-reflection.jpg")
	fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fill.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fill.modulate = Color(0.35, 0.38, 0.48)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_creator_root.add_child(fill)
	_creator_stage = Control.new()
	_creator_stage.size = Vector2(1280, 720)
	_creator_stage.set_anchors_preset(Control.PRESET_CENTER)
	_creator_stage.offset_left = -640
	_creator_stage.offset_right = 640
	_creator_stage.offset_top = -360
	_creator_stage.offset_bottom = 360
	_creator_stage.pivot_offset = Vector2(640, 360)
	_creator_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_creator_root.add_child(_creator_stage)
	var plate := TextureRect.new()
	plate.texture = load("res://assets/ui/creator-reflection.jpg")
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.set_anchors_preset(Control.PRESET_FULL_RECT)
	plate.stretch_mode = TextureRect.STRETCH_SCALE
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_creator_stage.add_child(plate)
	# Living hero layer over the identical base plate.
	_creator_hero = TextureRect.new()
	_creator_hero.texture = plate.texture
	_creator_hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_creator_hero.set_anchors_preset(Control.PRESET_FULL_RECT)
	_creator_hero.stretch_mode = TextureRect.STRETCH_SCALE
	_creator_hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_creator_hero.pivot_offset = Vector2(405, 662)
	var shader := Shader.new()
	shader.code = CREATOR_HERO_SHADER
	_creator_hero_mat = ShaderMaterial.new()
	_creator_hero_mat.shader = shader
	_creator_hero.material = _creator_hero_mat
	_creator_stage.add_child(_creator_hero)
	# Drag on the hero = "rotate" sway (baked hint, bottom-left).
	var drag := Control.new()
	drag.position = Vector2(70, 90)
	drag.size = Vector2(620, 590)
	drag.mouse_default_cursor_shape = Control.CURSOR_DRAG
	drag.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_creator_dragging = mb.pressed
		elif event is InputEventMouseMotion and _creator_dragging:
			_creator_drag = clampf(_creator_drag
				+ (event as InputEventMouseMotion).relative.x * 0.0016,
				-0.055, 0.055))
	_creator_stage.add_child(drag)
	# --- APPEARANCE panel controls (concept positions, 1280x720) ---
	_c_label("HAIR COLOUR", Vector2(752, 114), 220)
	_c_hair_value = _c_label("", Vector2(972, 112), 232,
		HORIZONTAL_ALIGNMENT_RIGHT, true, 16)
	_c_hair_btns.clear()
	for i in CREATOR_HAIR_ORDER.size():
		var entry: Dictionary = HAIR_COLOURS[CREATOR_HAIR_ORDER[i]]
		var btn := CreatorSwatch.new()
		btn.set_meta("entry_name", entry.name)
		btn.swatch_color = entry.color
		btn.position = Vector2(752 + i * 58.5, 143)
		btn.size = Vector2(50, 50)
		btn.tooltip_text = entry.name
		var captured: Dictionary = entry
		btn.pressed.connect(func() -> void:
			appearance.hair_colour = captured.color
			appearance.hair_colour_name = captured.name
			_creator_commit())
		_creator_stage.add_child(btn)
		_c_hair_btns.append(btn)
	_c_label("HAIR STYLE", Vector2(752, 220), 220)
	_c_style_value = _c_label("", Vector2(972, 218), 232,
		HORIZONTAL_ALIGNMENT_RIGHT, true, 16)
	_c_thumb_btns.clear()
	for i in CREATOR_THUMB_STYLES.size():
		var style_name: String = CREATOR_THUMB_STYLES[i]
		var btn := CreatorThumb.new()
		btn.thumb_tex = _c_atlas(
			"res://assets/ui/creator-hair-thumbs.jpg",
			Rect2(i * 80, 0, 80, 70))
		btn.position = Vector2(752 + i * 92, 248)
		btn.size = Vector2(80, 72)
		btn.tooltip_text = style_name
		var captured_style := style_name
		btn.pressed.connect(func() -> void:
			appearance.hair_style = captured_style
			_creator_commit())
		_creator_stage.add_child(btn)
		_c_thumb_btns.append(btn)
	_c_label("EYE COLOUR", Vector2(752, 340), 220)
	_c_eye_value = _c_label("", Vector2(972, 338), 232,
		HORIZONTAL_ALIGNMENT_RIGHT, true, 16)
	_c_eye_btns.clear()
	for i in CREATOR_EYE_ORDER.size():
		var entry: Dictionary = EYE_COLOURS[CREATOR_EYE_ORDER[i]]
		var btn := CreatorSwatch.new()
		btn.set_meta("entry_name", entry.name)
		btn.eye_tex = _c_atlas("res://assets/ui/creator-eyes.png",
			Rect2(int(CREATOR_EYE_CROP.get(entry.name, 0)) * 56, 0, 56, 56))
		btn.position = Vector2(753 + i * 82, 368)
		btn.size = Vector2(52, 52)
		btn.tooltip_text = entry.name
		var captured: Dictionary = entry
		btn.pressed.connect(func() -> void:
			appearance.eye_colour = captured.color
			appearance.eye_colour_name = captured.name
			_creator_commit())
		_creator_stage.add_child(btn)
		_c_eye_btns.append(btn)
	_c_label("HEIGHT", Vector2(752, 442), 220)
	_c_height_value = _c_label("", Vector2(972, 440), 232,
		HORIZONTAL_ALIGNMENT_RIGHT, true, 16)
	_c_label("Short", Vector2(752, 466), 60,
		HORIZONTAL_ALIGNMENT_LEFT, true, 14)
	_c_label("Tall", Vector2(1144, 466), 60,
		HORIZONTAL_ALIGNMENT_RIGHT, true, 14)
	_c_height_slider = CreatorHeight.new()
	_c_height_slider.position = Vector2(812, 464)
	_c_height_slider.size = Vector2(330, 26)
	_c_height_slider.min_value = HEIGHT_RANGE.x
	_c_height_slider.max_value = HEIGHT_RANGE.y
	_c_height_slider.value_changed.connect(func(v: float) -> void:
		appearance.height_m = v
		_creator_commit())
	_creator_stage.add_child(_c_height_slider)
	var sil := TextureRect.new()
	sil.texture = load("res://assets/ui/creator-silhouettes.png")
	sil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sil.position = Vector2(838, 492)
	sil.size = Vector2(204, 54)
	sil.stretch_mode = TextureRect.STRETCH_SCALE
	sil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_creator_stage.add_child(sil)
	# Pager: cycles all six hair styles.
	var prev_btn := CreatorHotspot.new()
	prev_btn.position = Vector2(854, 546)
	prev_btn.size = Vector2(30, 30)
	prev_btn.tooltip_text = "Previous hair style"
	prev_btn.pressed.connect(func() -> void: _creator_cycle_style(-1))
	_creator_stage.add_child(prev_btn)
	_c_label("‹", Vector2(854, 546), 30,
		HORIZONTAL_ALIGNMENT_CENTER, true, 22)
	_c_pager = _c_label("", Vector2(888, 550), 84,
		HORIZONTAL_ALIGNMENT_CENTER, true, 16)
	var next_btn := CreatorHotspot.new()
	next_btn.position = Vector2(976, 546)
	next_btn.size = Vector2(30, 30)
	next_btn.tooltip_text = "Next hair style"
	next_btn.pressed.connect(func() -> void: _creator_cycle_style(1))
	_creator_stage.add_child(next_btn)
	_c_label("›", Vector2(976, 546), 30,
		HORIZONTAL_ALIGNMENT_CENTER, true, 22)
	# Baked-art hotspots: Random / Reset / Step Through / gear / help.
	var random_btn := CreatorHotspot.new()
	random_btn.position = Vector2(1104, 44)
	random_btn.size = Vector2(54, 56)
	random_btn.tooltip_text = "Randomize appearance (R)"
	random_btn.pressed.connect(_creator_randomize)
	_creator_stage.add_child(random_btn)
	var reset_btn := CreatorHotspot.new()
	reset_btn.position = Vector2(1164, 44)
	reset_btn.size = Vector2(54, 56)
	reset_btn.tooltip_text = "Reset appearance"
	reset_btn.pressed.connect(func() -> void:
		appearance = default_appearance()
		_creator_commit())
	_creator_stage.add_child(reset_btn)
	var step_btn := CreatorHotspot.new(true)
	step_btn.position = Vector2(762, 586)
	step_btn.size = Vector2(436, 58)
	step_btn.tooltip_text = "Step Through"
	step_btn.pressed.connect(func() -> void:
		if state == "appearance":
			advance())
	_creator_stage.add_child(step_btn)
	var gear_btn := CreatorHotspot.new()
	gear_btn.position = Vector2(1146, 6)
	gear_btn.size = Vector2(38, 38)
	gear_btn.tooltip_text = "Settings"
	gear_btn.pressed.connect(func() -> void:
		menu_action.emit("settings"))
	_creator_stage.add_child(gear_btn)
	var help_btn := CreatorHotspot.new()
	help_btn.position = Vector2(1190, 6)
	help_btn.size = Vector2(38, 38)
	help_btn.tooltip_text = "Drag the swordsman to turn him. " \
		+ "R randomizes, Esc goes back."
	_creator_stage.add_child(help_btn)
	# Hidden 3D preview kept in sync (coordinator/tests may read it);
	# the concept hero is the visible figure on this screen.
	_preview = AppearancePreview.new()
	_preview.visible = false
	_preview.process_mode = Node.PROCESS_MODE_DISABLED
	_creator_root.add_child(_preview)
	_creator_refresh()


func _creator_cycle_style(dir: int) -> void:
	var i := HAIR_STYLES.find(appearance.hair_style)
	appearance.hair_style = HAIR_STYLES[
		posmod(i + dir, HAIR_STYLES.size())]
	_creator_commit()


func _creator_randomize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var hair: Dictionary = HAIR_COLOURS[rng.randi_range(
		0, HAIR_COLOURS.size() - 1)]
	var eye: Dictionary = EYE_COLOURS[rng.randi_range(
		0, EYE_COLOURS.size() - 1)]
	appearance.hair_colour = hair.color
	appearance.hair_colour_name = hair.name
	appearance.eye_colour = eye.color
	appearance.eye_colour_name = eye.name
	appearance.hair_style = HAIR_STYLES[rng.randi_range(
		0, HAIR_STYLES.size() - 1)]
	appearance.height_m = snappedf(rng.randf_range(1.60, 1.92), 0.01)
	_creator_commit()


func _creator_commit() -> void:
	appearance.height_m = clampf(float(appearance.height_m),
		HEIGHT_RANGE.x, HEIGHT_RANGE.y)
	appearance.height_scale = float(appearance.height_m) \
		/ REFERENCE_HEIGHT_M
	_creator_refresh()
	_on_appearance_changed(appearance)


func _creator_refresh() -> void:
	if _creator_root == null:
		return
	_c_hair_value.text = str(CREATOR_HAIR_DISPLAY.get(
		appearance.hair_colour_name, appearance.hair_colour_name))
	_c_style_value.text = str(CREATOR_STYLE_DISPLAY.get(
		appearance.hair_style, appearance.hair_style))
	_c_eye_value.text = str(CREATOR_EYE_DISPLAY.get(
		appearance.eye_colour_name, appearance.eye_colour_name))
	_c_height_value.text = "%d cm" % int(round(
		float(appearance.height_m) * 100.0))
	_c_pager.text = "%02d  /  %02d" % [
		HAIR_STYLES.find(appearance.hair_style) + 1, HAIR_STYLES.size()]
	for btn in _c_hair_btns:
		(btn as CreatorSwatch).selected = \
			btn.get_meta("entry_name") == appearance.hair_colour_name
	for btn in _c_eye_btns:
		(btn as CreatorSwatch).selected = \
			btn.get_meta("entry_name") == appearance.eye_colour_name
	for i in _c_thumb_btns.size():
		(_c_thumb_btns[i] as CreatorThumb).selected = \
			CREATOR_THUMB_STYLES[i] == appearance.hair_style
	if absf(_c_height_slider.value - float(appearance.height_m)) > 0.0001:
		_c_height_slider.value = float(appearance.height_m)
	# Hair tint feedback on the hero (silver = untinted concept).
	var hair_col: Color = appearance.hair_colour
	_creator_hero_mat.set_shader_parameter("hair_tint",
		hair_col.lightened(0.25))
	_creator_hero_mat.set_shader_parameter("tint_strength",
		0.0 if appearance.hair_colour_name == "Silver" else 0.62)


## Standalone appearance customisation panel (also used inside the dive):
## rotating 3D model preview (model_path = roster GLB, default Knight) +
## hair colour swatches, hair style cycler, eye colour swatches, height
## slider. on_change(appearance_dict) fires on every tweak.
## Returns an HBoxContainer; read the live dict via its "appearance" meta
## after each change, or just use the callback.
func build_appearance_panel(initial: Dictionary,
		on_change: Callable, model_path := "") -> HBoxContainer:
	var current := default_appearance()
	current.merge(initial, true)
	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 24)
	root.set_meta("appearance", current.duplicate())
	_preview = AppearancePreview.new()
	_preview.set_model_path(model_path if model_path != ""
		else str(initial.get("model_path", "")))
	_preview.set_appearance(current)
	root.add_child(_preview)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 9)
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(col)

	var emit_change := func() -> void:
		current.height_m = clampf(float(current.height_m),
			HEIGHT_RANGE.x, HEIGHT_RANGE.y)
		current.height_scale = float(current.height_m) / REFERENCE_HEIGHT_M
		root.set_meta("appearance", current.duplicate())
		if _preview:
			_preview.set_appearance(current)
		if on_change.is_valid():
			on_change.call(current.duplicate())

	var hair_label := UiKitRef.label(
		"HAIR COLOUR — %s" % str(current.hair_colour_name).to_upper(),
		14, UiKitRef.GOLD, {"title": true, "spacing": 1.5})
	col.add_child(hair_label)
	col.add_child(_swatch_row(HAIR_COLOURS, current.hair_colour_name,
		func(entry: Dictionary) -> void:
			current.hair_colour = entry.color
			current.hair_colour_name = entry.name
			hair_label.text = "HAIR COLOUR — %s" % entry.name.to_upper()
			emit_change.call()))
	col.add_child(UiKitRef.label("HAIR STYLE", 14, UiKitRef.GOLD,
		{"title": true, "spacing": 1.5}))
	var style_btn := UiKitRef.button("◂  %s  ▸" % current.hair_style,
		Vector2(320, 46), false, 17)
	style_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	style_btn.pressed.connect(func() -> void:
		var i := HAIR_STYLES.find(current.hair_style)
		current.hair_style = HAIR_STYLES[(i + 1) % HAIR_STYLES.size()]
		style_btn.text = "◂  %s  ▸" % current.hair_style
		emit_change.call())
	col.add_child(style_btn)
	var eye_label := UiKitRef.label(
		"EYE COLOUR — %s" % str(current.eye_colour_name).to_upper(),
		14, UiKitRef.GOLD, {"title": true, "spacing": 1.5})
	col.add_child(eye_label)
	col.add_child(_swatch_row(EYE_COLOURS, current.eye_colour_name,
		func(entry: Dictionary) -> void:
			current.eye_colour = entry.color
			current.eye_colour_name = entry.name
			eye_label.text = "EYE COLOUR — %s" % entry.name.to_upper()
			emit_change.call()))
	var height_label := UiKitRef.label(
		"HEIGHT  %.2f m" % float(current.height_m), 14, UiKitRef.GOLD,
		{"title": true, "spacing": 1.5})
	col.add_child(height_label)
	var slider := HSlider.new()
	slider.min_value = HEIGHT_RANGE.x
	slider.max_value = HEIGHT_RANGE.y
	slider.step = 0.01
	slider.value = float(current.height_m)
	slider.custom_minimum_size = Vector2(440, 30)
	slider.value_changed.connect(func(v: float) -> void:
		current.height_m = v
		height_label.text = "HEIGHT  %.2f m" % v
		emit_change.call())
	col.add_child(slider)
	var done_btn := UiKitRef.button("STEP THROUGH", Vector2(320, 54),
		true, 17)
	done_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done_btn.pressed.connect(func() -> void:
		if state == "appearance":
			advance())
	col.add_child(done_btn)
	return root


func _swatch_row(entries: Array, selected_name: String,
		on_pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	for entry in entries:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(48, 48)
		btn.tooltip_text = entry.name
		btn.focus_mode = Control.FOCUS_ALL
		var style := StyleBoxFlat.new()
		style.bg_color = entry.color
		style.border_color = UiKitRef.GOLD_BRIGHT \
			if entry.name == selected_name else UiKitRef.BRONZE_DARK
		style.set_border_width_all(3 if entry.name == selected_name else 1)
		style.set_corner_radius_all(8)
		btn.add_theme_stylebox_override("normal", style)
		var hover := style.duplicate() as StyleBoxFlat
		hover.border_color = UiKitRef.GOLD_BRIGHT
		hover.set_border_width_all(3)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("pressed", hover)
		btn.add_theme_stylebox_override("focus", hover)
		var captured: Dictionary = entry
		btn.pressed.connect(func() -> void:
			for other in row.get_children():
				var ob := other as Button
				var os := (ob.get_theme_stylebox("normal") as StyleBoxFlat) \
					.duplicate() as StyleBoxFlat
				os.border_color = UiKitRef.BRONZE_DARK
				os.set_border_width_all(1)
				ob.add_theme_stylebox_override("normal", os)
			var mine := (btn.get_theme_stylebox("normal") as StyleBoxFlat) \
				.duplicate() as StyleBoxFlat
			mine.border_color = UiKitRef.GOLD_BRIGHT
			mine.set_border_width_all(3)
			btn.add_theme_stylebox_override("normal", mine)
			on_pick.call(captured))
		row.add_child(btn)
	return row


## Self-check used by tests.
static func validate() -> Array[String]:
	var errors: Array[String] = []
	if STATES != ["command", "tunnel", "welcome", "appearance", "done"]:
		errors.append("dive state order changed")
	if LANGUAGES.size() < 3 or HAIR_COLOURS.size() < 4 \
			or HAIR_STYLES.size() < 3 or EYE_COLOURS.size() < 3:
		errors.append("appearance/language data too thin")
	if HEIGHT_RANGE.x >= REFERENCE_HEIGHT_M \
			or HEIGHT_RANGE.y <= REFERENCE_HEIGHT_M:
		errors.append("height range must bracket the reference height")
	return errors
