class_name BBDiveIntro
extends Control
## Bladebound dive-in intro sequence (round 4, Lane G). Original text and
## ritual throughout — no borrowed command phrases or UI.
##
## Sequence (STATES, in order):
##   command    "Speak the threshold words" — voice hook + button/Enter
##   tunnel     colour-ring dive tunnel (drawn, animated)
##   senses     five-senses calibration checklist, ticked one by one
##   language   language select
##   welcome    "Welcome to Bladebound" + floor/date line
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

const STATES: Array = ["command", "tunnel", "senses", "language",
	"welcome", "appearance", "done"]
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

const SENSES: Array = [
	{"key": "sight", "name": "Sight", "glyph": "◉",
		"prompt": "Follow the drifting light with your eyes"},
	{"key": "hearing", "name": "Hearing", "glyph": "♪",
		"prompt": "Listen for the bell on your left, then your right"},
	{"key": "touch", "name": "Touch", "glyph": "✚",
		"prompt": "Feel the warmth spread through your fingertips"},
	{"key": "smell", "name": "Smell", "glyph": "✽",
		"prompt": "Breathe in — pine, rain and woodsmoke"},
	{"key": "taste", "name": "Taste", "glyph": "◆",
		"prompt": "A hint of honey and cold spring water"},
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

## Seconds each auto-advancing state holds (command/language/appearance
## wait for the player; tunnel/senses/welcome run on the clock).
const DURATIONS: Dictionary = {"tunnel": 3.2, "welcome": 2.6}
const SENSE_SECONDS := 0.85  # per sense check

var state: String = "command"
var language: String = "en"
var appearance: Dictionary = {}
var senses_checked: Array = []

var _opts: Dictionary = {}
var _elapsed: float = 0.0
var _sense_index: int = -1
var _skipped: bool = false
var _started: bool = false
var _on_appearance: Callable = Callable()

var _title: Label
var _subtitle: Label
var _panel: PanelContainer
var _panel_style: StyleBoxFlat
var _panel_box: VBoxContainer
var _tunnel: TunnelView
var _backdrop: TextureRect
var _backdrop_fx: BackdropFX
var _frame: MenuFrame
var _anim_t: float = 0.0
var _parallax: Vector2 = Vector2.ZERO
var _fx_acc: float = 0.0
var _sense_rows: Array = []
var _redraw_acc: float = 0.0
var _preview: AppearancePreview


class TunnelView:
	extends Control
	## Premium static backdrop for every dive screen: deep-navy sky,
	## floating-castle silhouette, drifting cloud banks, gold horizon.
	## Drawn ONCE (resize only) — the old rainbow rings redrew 26
	## antialiased arcs + streaks every frame behind every screen.
	## Only the tunnel state animates, throttled by the parent, and
	## only with thin gold/cyan light streaks (no rainbow rings).
	var progress: float = 0.0  # 0..1 through the dive
	var spin: float = 0.0
	var diving: bool = false

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _hash01(n: int) -> float:
		var x := sin(float(n) * 127.1) * 43758.5453
		return x - floorf(x)

	func _cloud(c: Vector2, w: float, col: Color) -> void:
		# Flattened soft bank, not giant circles.
		draw_set_transform(c, 0.0, Vector2(1.0, 0.32))
		draw_circle(Vector2.ZERO, w * 0.30, col)
		draw_circle(Vector2(w * 0.34, w * 0.05), w * 0.24, col)
		draw_circle(Vector2(-w * 0.34, w * 0.04), w * 0.22, col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _island(c: Vector2, w: float, dark: Color, lit: Color) -> void:
		# Rocky underside tapering to a point, grassy rim on top.
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(-w * 0.5, 0), c + Vector2(w * 0.5, 0),
			c + Vector2(w * 0.20, w * 0.34), c + Vector2(0, w * 0.62),
			c + Vector2(-w * 0.24, w * 0.30)]), dark)
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(-w * 0.5, 0), c + Vector2(0, 0),
			c + Vector2(-w * 0.10, w * 0.42), c + Vector2(-w * 0.24, w * 0.30)]), lit)
		draw_rect(Rect2(c - Vector2(w * 0.52, w * 0.035),
			Vector2(w * 1.04, w * 0.05)), Color(0.16, 0.30, 0.24))

	func _tower(base: Vector2, w: float, h: float, wall: Color,
			roof: Color) -> void:
		draw_rect(Rect2(base - Vector2(w * 0.5, h), Vector2(w, h)), wall)
		draw_colored_polygon(PackedVector2Array([
			base + Vector2(-w * 0.68, -h), base + Vector2(w * 0.68, -h),
			base + Vector2(0, -h - w * 1.05)]), roof)
		# Lit windows.
		var rows := int(h / (w * 0.85))
		for r in rows:
			var wy := base.y - h + w * 0.55 + float(r) * w * 0.85
			if _hash01(int(base.x) + r * 7) > 0.35:
				draw_rect(Rect2(Vector2(base.x - w * 0.09, wy),
					Vector2(w * 0.18, w * 0.30)),
					Color(1.0, 0.78, 0.42, 0.95))

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 10.0 or h < 10.0:
			return
		# Vertical sky gradient (static strips).
		var top := Color(0.015, 0.03, 0.09)
		var mid := Color(0.05, 0.13, 0.24)
		var horizon := Color(0.13, 0.30, 0.38)
		var bottom := Color(0.02, 0.04, 0.10)
		for i in 48:
			var t := float(i) / 47.0
			var col: Color
			if t < 0.55:
				col = top.lerp(mid, t / 0.55)
			elif t < 0.78:
				col = mid.lerp(horizon, (t - 0.55) / 0.23)
			else:
				col = horizon.lerp(bottom, (t - 0.78) / 0.22)
			draw_rect(Rect2(0, t * h, w, h / 48.0 + 1.0), col)
		# Stars (deterministic, upper sky only).
		for i in 130:
			var sx := _hash01(i * 3 + 1) * w
			var sy := pow(_hash01(i * 3 + 2), 1.6) * h * 0.62
			var a := 0.25 + _hash01(i * 3 + 3) * 0.65
			draw_circle(Vector2(sx, sy), 1.1 if i % 5 else 1.8,
				Color(0.92, 0.96, 1.0, a))
		# Moon glow, upper right.
		var moon := Vector2(w * 0.86, h * 0.14)
		draw_circle(moon, h * 0.085, Color(0.75, 0.85, 1.0, 0.05))
		draw_circle(moon, h * 0.045, Color(0.88, 0.93, 1.0, 0.08))
		draw_circle(moon, h * 0.028, Color(0.94, 0.97, 1.0, 0.95))
		var dark := Color(0.045, 0.07, 0.13)
		var lit := Color(0.08, 0.12, 0.20)
		var wall := Color(0.13, 0.17, 0.26)
		var roof := Color(0.30, 0.16, 0.22)
		# Distant side islands.
		_island(Vector2(w * 0.13, h * 0.40), w * 0.17, dark, lit)
		_tower(Vector2(w * 0.13, h * 0.40), w * 0.022, h * 0.10, wall, roof)
		_island(Vector2(w * 0.90, h * 0.47), w * 0.14, dark, lit)
		_tower(Vector2(w * 0.90, h * 0.47), w * 0.018, h * 0.08, wall, roof)
		# Hero floating castle, centred above the panel.
		var cx := w * 0.5
		var base_y := h * 0.365
		var u := minf(w, h * 1.7)
		_island(Vector2(cx, base_y), u * 0.38, dark, lit)
		_tower(Vector2(cx - u * 0.105, base_y), u * 0.040, h * 0.105, wall, roof)
		_tower(Vector2(cx + u * 0.105, base_y), u * 0.040, h * 0.125, wall, roof)
		_tower(Vector2(cx, base_y), u * 0.058, h * 0.165, wall, roof)
		# Gate arch glow + waterfall off the island point.
		draw_circle(Vector2(cx, base_y - h * 0.022), u * 0.011,
			Color(1.0, 0.80, 0.45, 0.90))
		draw_line(Vector2(cx, base_y + u * 0.27),
			Vector2(cx, base_y + u * 0.27 + h * 0.16),
			Color(0.55, 0.80, 0.95, 0.35), 3.0, true)
		# Cloud banks (soft layered ellipses via circles).
		var cloud := Color(0.55, 0.68, 0.85, 0.07)
		var cloud2 := Color(0.70, 0.80, 0.95, 0.06)
		_cloud(Vector2(w * 0.20, h * 0.58), w * 0.30, cloud)
		_cloud(Vector2(w * 0.82, h * 0.64), w * 0.34, cloud)
		_cloud(Vector2(w * 0.50, h * 0.86), w * 0.55, cloud2)
		_cloud(Vector2(w * 0.08, h * 0.88), w * 0.36, cloud)
		_cloud(Vector2(w * 0.94, h * 0.90), w * 0.36, cloud)
		# Thin gold horizon rule.
		draw_line(Vector2(w * 0.06, h * 0.735), Vector2(w * 0.94, h * 0.735),
			Color(0.85, 0.68, 0.35, 0.28), 1.5, true)
		if diving:
			# Crossing: light streaks rushing past + bright core.
			var c := size * 0.5
			var max_r := size.length() * 0.55
			for i in 36:
				var a := TAU * float(i) / 36.0 + spin * 0.15
				var r0 := max_r * (0.10 + 0.25 * _hash01(i))
				var r1 := r0 + max_r * (0.25 + progress * 0.45)
				var col := Color(0.85, 0.90, 1.0, 0.10 + progress * 0.30) \
					if i % 3 else Color(1.0, 0.85, 0.50, 0.12 + progress * 0.30)
				draw_line(c + Vector2(cos(a), sin(a)) * r0,
					c + Vector2(cos(a), sin(a)) * r1, col, 2.0, true)
			var core_r := lerpf(8.0, max_r * 0.26, pow(progress, 2.2))
			draw_circle(c, core_r * 1.9, Color(0.65, 0.82, 1.0, 0.16))
			draw_circle(c, core_r, Color(0.94, 0.97, 1.0, 0.95))
		# Vignette.
		for i in 6:
			var a := 0.05 * float(6 - i)
			var m := float(i) * 14.0
			draw_rect(Rect2(m, m, w - m * 2.0, 14.0), Color(0, 0, 0, a))
			draw_rect(Rect2(m, h - m - 14.0, w - m * 2.0, 14.0),
				Color(0, 0, 0, a))


class BackdropFX:
	## Living menu backdrop overlays (cheap primitives, 30 Hz redraw,
	## command state only): layered drifting clouds, flowing waterfall
	## streaks + mist at the real falls, swaying foreground plants,
	## twinkling stars, pulsing moon glow, rising motes. Mouse
	## parallax shifts each layer by its depth.
	extends Control
	var t: float = 0.0
	var parallax: Vector2 = Vector2.ZERO

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _hash01(n: int) -> float:
		var x := sin(float(n) * 127.1) * 43758.5453
		return x - floorf(x)

	func _cloud(c: Vector2, w: float, col: Color) -> void:
		draw_set_transform(c, 0.0, Vector2(1.0, 0.30))
		draw_circle(Vector2.ZERO, w * 0.30, col)
		draw_circle(Vector2(w * 0.34, w * 0.05), w * 0.24, col)
		draw_circle(Vector2(-w * 0.34, w * 0.04), w * 0.22, col)
		draw_circle(Vector2(w * 0.12, -w * 0.06), w * 0.20, col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _leaf(c: Vector2, r: float, ang: float, col: Color) -> void:
		draw_set_transform(c, ang, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, r, col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	## Swaying foreground foliage: overlapping leaf silhouettes
	## clustered at a corner, whole cluster breathing with wind.
	func _foliage(base: Vector2, width: float, height: float,
			phase: float, col: Color, seed_i: int) -> void:
		for i in 95:
			var fx := _hash01(seed_i * 41 + i * 3 + 1)
			var fy := pow(_hash01(seed_i * 41 + i * 3 + 2), 1.9)
			var sway := sin(t * 0.9 + phase + fy * 2.2) * width * 0.05 * fy \
				+ sin(t * 2.4 + float(i) * 1.3) * 2.0 * fy
			var c := base + Vector2((fx - 0.5) * width + sway,
				-fy * height)
			var r := height * (0.055 + 0.065 * _hash01(seed_i * 41 + i * 3 + 3)) \
				* (1.15 - fy * 0.45)
			_leaf(c, r, fx * 2.4 - 1.2 + sway * 0.01, col)


	## One waterfall: falling bright streaks + foam mist at its base.
	func _fall(fx: float, top: float, bottom: float, width: float,
			seed_i: int, strength: float) -> void:
		var w := size.x
		var h := size.y
		for i in 16:
			var off := (_hash01(seed_i * 31 + i * 5 + 1) - 0.5) * width
			var fall := fmod(_hash01(seed_i * 31 + i * 5 + 2) + t * 0.30, 1.0)
			var y0 := h * lerpf(top, bottom, fall)
			var a := strength * 0.34 * sin(fall * PI) \
				* (0.65 + 0.35 * sin(t * 4.0 + float(i) * 1.3))
			draw_line(Vector2(w * fx + off, y0),
				Vector2(w * fx + off, y0 + h * 0.055),
				Color(0.72, 0.88, 1.0, a), 2.2, true)
		# Mist pulsing where the fall lands.
		var mist := 0.10 + 0.045 * sin(t * 1.7 + float(seed_i))
		_cloud(Vector2(w * fx, h * bottom), w * width * 3.2,
			Color(0.75, 0.86, 1.0, mist * strength))
		_cloud(Vector2(w * fx + sin(t * 0.8 + float(seed_i)) * 8.0,
			h * (bottom - 0.035)), w * width * 2.2,
			Color(0.82, 0.90, 1.0, mist * 0.7 * strength))

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 10.0:
			return
		# Twinkling stars, upper sky (far layer: tiny parallax).
		var far := parallax * 4.0
		for i in 110:
			var sx := _hash01(i * 3 + 1) * w + far.x
			var sy := pow(_hash01(i * 3 + 2), 1.5) * h * 0.55 + far.y
			var tw := 0.35 + 0.65 * (0.5 + 0.5 * sin(t * (1.2 + _hash01(i) * 2.0) + float(i)))
			draw_circle(Vector2(sx, sy), 1.7 if i % 7 == 0 else 1.0,
				Color(0.92, 0.96, 1.0, 0.65 * tw))
		# Pulsing moon glow + halo, upper right (backdrop moon).
		var moon := Vector2(w * 0.815, h * 0.15) + far
		var pulse := 0.07 + 0.03 * sin(t * 0.6)
		draw_circle(moon, h * 0.16, Color(0.70, 0.82, 1.0, pulse * 0.55))
		draw_circle(moon, h * 0.11, Color(0.75, 0.85, 1.0, pulse))
		draw_circle(moon, h * 0.065, Color(0.88, 0.93, 1.0, pulse + 0.04))
		# Cloud layers: far slow/faint, mid, near faster/brighter.
		for layer in 3:
			var depth: float = [5.0, 11.0, 20.0][layer]
			var speed: float = [5.0, 11.0, 19.0][layer]
			var alpha: float = [0.05, 0.085, 0.13][layer]
			var count: int = [5, 5, 4][layer]
			for i in count:
				var cx := fmod(_hash01(layer * 101 + i * 7 + 3) * (w + 600.0)
					+ t * speed, w + 600.0) - 300.0 + parallax.x * depth
				var cy := h * (0.34 + 0.15 * float(layer)
					+ 0.10 * _hash01(layer * 101 + i * 7 + 4)) \
					+ parallax.y * depth * 0.6 \
					+ sin(t * 0.25 + float(i + layer * 3)) * 5.0
				_cloud(Vector2(cx, cy),
					w * (0.24 + 0.07 * float(layer) + 0.04 * _hash01(i * 3 + layer)),
					Color(0.66, 0.77, 0.95, alpha))
		# Waterfalls at their real spots in the backdrop art.
		_fall(0.738, 0.42, 0.86, 0.030, 1, 1.0)
		_fall(0.845, 0.44, 0.78, 0.014, 2, 0.85)
		_fall(0.315, 0.63, 0.90, 0.012, 3, 0.7)
		_fall(0.945, 0.60, 0.86, 0.010, 4, 0.65)
		# Island tree canopies shimmer (right island + left isle).
		for i in 22:
			var tx := w * (0.835 + 0.075 * _hash01(i * 13 + 1))
			var ty := h * (0.40 + 0.045 * _hash01(i * 13 + 2))
			var sh := 0.10 + 0.08 * sin(t * 1.6 + float(i) * 2.1)
			draw_circle(Vector2(tx + sin(t * 0.9 + float(i)) * 2.0, ty),
				3.2, Color(0.55, 0.85, 0.65, sh))
		# Swaying foreground plants, bottom corners (nearest layer).
		var near := parallax * 26.0
		var plant := Color(0.015, 0.05, 0.06, 0.82)
		_foliage(Vector2(w * 0.045 + near.x, h + 10.0 + near.y),
			w * 0.19, h * 0.20, 0.0, plant, 7)
		_foliage(Vector2(w * 0.965 + near.x, h + 10.0 + near.y),
			w * 0.16, h * 0.17, 3.1, plant, 11)
		# Rising gold motes.
		for i in 34:
			var mx := _hash01(i * 11 + 4) * w + sin(t * 0.5 + float(i)) * 16.0 \
				+ parallax.x * 14.0
			var my := h - fmod(_hash01(i * 11 + 5) * h + t * (10.0 + _hash01(i) * 12.0), h)
			draw_circle(Vector2(mx, my), 1.6,
				Color(1.0, 0.85, 0.50, 0.20 + 0.16 * sin(t * 2.0 + float(i) * 1.7)))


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
	var _label: Label
	var _hovered: bool = false
	var _tween: Tween

	func _init(p_text: String, p_primary: bool, font_size: int) -> void:
		primary = p_primary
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
		"Throwable", "Knight_Helmet", "Knight_Cape", "Rogue_Cape",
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
		env.ambient_light_color = Color(0.82, 0.80, 0.88)
		env.ambient_light_energy = 0.42
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 0.92
		env_node.environment = env
		viewport.add_child(env_node)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-42, -32, 0)
		sun.light_color = Color(1.0, 0.92, 0.80)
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
		rim.light_energy = 0.6
		rim.omni_range = 7.0
		viewport.add_child(rim)
		# Pedestal + halo backdrop only — no door frame / stray ruler
		# ticks competing with the figure. Height reads from the model
		# scaling on the pedestal plus the height chip below.
		var stage := Node3D.new()
		viewport.add_child(stage)
		_disc(stage, Vector3(0, -0.07, 0), 0.72, Color(0.20, 0.16, 0.13))
		_disc(stage, Vector3(0, -0.02, 0), 0.60, Color(0.36, 0.29, 0.21))
		var halo := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.86
		torus.outer_radius = 0.915
		torus.rings = 48
		torus.ring_segments = 10
		torus.material = _flat(Color(0.55, 0.42, 0.22))
		halo.mesh = torus
		halo.position = Vector3(0, 1.04, -0.62)
		halo.rotation_degrees.x = 90.0
		stage.add_child(halo)
		var backdrop := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.86
		disc.bottom_radius = 0.86
		disc.height = 0.04
		disc.radial_segments = 48
		disc.material = _flat(Color(0.13, 0.10, 0.09))
		backdrop.mesh = disc
		backdrop.position = Vector3(0, 1.04, -0.68)
		backdrop.rotation_degrees.x = 90.0
		stage.add_child(backdrop)
		_turntable = Node3D.new()
		viewport.add_child(_turntable)
		var cam := Camera3D.new()
		cam.fov = 35.0
		viewport.add_child(cam)
		# Framed for the tallest figure (1.95 m + hair) so the height
		# slider visibly scales the model inside a fixed frame.
		cam.look_at_from_position(Vector3(0, 1.24, 3.85),
			Vector3(0, 0.99, 0), Vector3.UP)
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
		_model.scale = Vector3(factor, factor * 1.10, factor)  # de-chibi stretch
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
			var iris := _sphere3(_hair, Vector3(side * 0.225, 0.30,
				0.452), 0.050, eye_mat)
			iris.name = "EyeIris"
			iris.set_meta("eye_colour", eye_color)
			iris.scale = Vector3(0.85, 1.15, 0.35)
			var pupil := _sphere3(_hair, Vector3(side * 0.225, 0.30,
				0.472), 0.022, _flat(Color(0.04, 0.03, 0.03)))
			pupil.name = "EyePupil"
			pupil.scale = Vector3(0.85, 1.2, 0.3)

	func _process(delta: float) -> void:
		if _turntable == null:
			return
		# Front three-quarter sway (±30°) — face, hair and eyes stay
		# visible; never a full spin that parks the model side-on.
		if not _dragging and Time.get_ticks_msec() > _resume_at:
			_sway_t += delta
			_yaw = 0.38 * sin(_sway_t * 0.45)
		_turntable.rotation.y = _yaw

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
			_yaw = clampf(_yaw + (event as InputEventMouseMotion).relative.x * 0.012, -1.0, 1.0)
			accept_event()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	appearance = default_appearance()


static func default_appearance() -> Dictionary:
	return {
		"hair_colour": HAIR_COLOURS[1].color,
		"hair_colour_name": HAIR_COLOURS[1].name,
		"hair_style": "Swept",
		"eye_colour": EYE_COLOURS[0].color,
		"eye_colour_name": EYE_COLOURS[0].name,
		"height_m": REFERENCE_HEIGHT_M,
		"height_scale": 1.0,
	}


## Begin the sequence. opts: player_name, floor, date_text,
## stop_at_creator (bool), on_appearance (Callable), appearance (dict to
## start from), durations scale via "speed" (default 1; tests use advance()).
func start(opts := {}) -> void:
	_opts = opts.duplicate()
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
	_tunnel = TunnelView.new()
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
	_sense_rows.clear()
	_preview = null


func _enter_state(next: String) -> void:
	state = next
	_elapsed = 0.0
	if _title == null:
		state_changed.emit(state)
		return
	_clear_panel()
	_panel_box.add_theme_constant_override("separation", 12)
	var is_command := state == "command"
	_backdrop.visible = is_command
	if _backdrop_fx:
		_backdrop_fx.visible = is_command
	if _frame:
		_frame.visible = state != "tunnel"
		_frame.queue_redraw()
	_tunnel.visible = not is_command
	_title.visible = not is_command
	_subtitle.visible = not is_command
	_panel.visible = state != "tunnel"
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
		"senses":
			_title.text = "SENSES CHECK"
			_subtitle.text = "Let the castle settle into you, one sense at a time."
			_sense_index = -1
			senses_checked.clear()
			for sense in SENSES:
				var row_panel := PanelContainer.new()
				var row_style := StyleBoxFlat.new()
				row_style.bg_color = Color(0.05, 0.08, 0.14, 0.75)
				row_style.border_color = Color(0.85, 0.68, 0.35, 0.35)
				row_style.set_border_width_all(1)
				row_style.set_corner_radius_all(10)
				row_style.content_margin_left = 16
				row_style.content_margin_right = 16
				row_style.content_margin_top = 8
				row_style.content_margin_bottom = 8
				row_panel.add_theme_stylebox_override("panel", row_style)
				row_panel.mouse_filter = MOUSE_FILTER_IGNORE
				var row := UiKitRef.label(
					"○  %s  %s — %s" % [sense.glyph, sense.name, sense.prompt],
					17, UiKitRef.TEXT, {"wrap": true})
				row_panel.add_child(row)
				_panel_box.add_child(row_panel)
				_sense_rows.append(row_panel)
			_set_hint("Breathe. This takes a few seconds.")
		"language":
			_title.text = "CHOOSE YOUR TONGUE"
			_subtitle.text = "The castle will speak to you in this language."
			for lang in LANGUAGES:
				var btn := UiKitRef.button(
					"%s  ·  %s" % [lang.native, lang.name],
					Vector2(340, 46), lang.code == language, 17)
				btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				var code: String = lang.code
				btn.pressed.connect(func() -> void: select_language(code))
				_panel_box.add_child(btn)
			_set_hint("You can change this later in Settings")
		"welcome":
			var who := str(_opts.get("player_name", "Climber"))
			_title.text = "WELCOME TO BLADEBOUND"
			_subtitle.text = "Welcome, %s." % who
			var floor_num := int(_opts.get("floor", 1))
			var date_line := str(_opts.get("date_text", ""))
			var lines := "Floor %d awaits below the clouds." % floor_num
			if date_line != "":
				lines += "\n%s" % date_line
			lines += "\nClimb the Labyrinth Tower. Defeat its boss. Rise."
			_panel_box.add_child(UiKitRef.title_label(
				"FLOOR %d" % floor_num, 22, UiKitRef.GOLD_BRIGHT, 3.0))
			var seal := UiKitRef.make_wax_seal("B", 62.0)
			seal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			_panel_box.add_child(seal)
			_panel_box.add_child(_divider())
			_panel_box.add_child(UiKitRef.label(lines, 19, UiKitRef.TEXT,
				{"serif": true, "align": HORIZONTAL_ALIGNMENT_CENTER,
				"wrap": true}))
			_panel_box.add_child(_divider())
			_set_hint("")
		"appearance":
			_title.text = "YOUR REFLECTION"
			_subtitle.text = "This is how the castle will know you."
			_panel_box.add_child(build_appearance_panel(appearance,
				_on_appearance_changed,
				str(_opts.get("model_path",
					_opts.get("character_path", "")))))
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
		"appearance":
			_panel.offset_left = -478
			_panel.offset_right = 478
			_panel.offset_top = -208
			_panel.offset_bottom = 268
			_title.offset_top = 34
			_title.offset_bottom = 90
			_subtitle.offset_top = 92
			_subtitle.offset_bottom = 122
		"language":
			_panel.offset_left = -290
			_panel.offset_right = 290
			_panel.offset_top = -120
			_panel.offset_bottom = 235
		"senses":
			_panel.offset_left = -340
			_panel.offset_right = 340
			_panel.offset_top = -95
			_panel.offset_bottom = 195
		"welcome":
			_panel.offset_left = -320
			_panel.offset_right = 320
			_panel.offset_top = -105
			_panel.offset_bottom = 185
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
	if state == "senses":
		# Advancing early still records every sense as checked.
		senses_checked = SENSES.map(func(s: Dictionary) -> String:
			return str(s.key))
	_enter_state(next)
	return state


## Skip straight to a later state (marks the run as skipped).
func skip_to(target: String) -> String:
	if not target in STATES:
		return state
	_skipped = true
	if STATES.find(target) > STATES.find("senses"):
		senses_checked = SENSES.map(func(s: Dictionary) -> String:
			return str(s.key))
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
			if state == "language":
				advance()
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
	if _started and state == "appearance" and _panel_box:
		_clear_panel()
		_panel_box.add_child(build_appearance_panel(appearance,
			_on_appearance_changed,
			str(_opts.get("model_path",
				_opts.get("character_path", "")))))
	elif _preview:
		_preview.set_appearance(appearance)
	if notify:
		_on_appearance_changed(appearance)


func _on_appearance_changed(data: Dictionary) -> void:
	appearance = data.duplicate()
	if _preview:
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
		var zoom := 1.045 + 0.010 * sin(_anim_t * 0.11)
		_backdrop.scale = Vector2.ONE * zoom
		_backdrop.position = Vector2(
			sin(_anim_t * 0.07) * 11.0 - _parallax.x * 14.0,
			cos(_anim_t * 0.05) * 7.0 - _parallax.y * 9.0)
		_fx_acc += delta
		if _fx_acc >= 1.0 / 30.0 and _backdrop_fx:
			_fx_acc = 0.0
			_backdrop_fx.t = _anim_t
			_backdrop_fx.parallax = _parallax
			_backdrop_fx.queue_redraw()
	if _tunnel and _tunnel.visible:
		# Static backdrop on every screen except the crossing itself;
		# even there, redraw at ~30 Hz, not every frame.
		_tunnel.diving = state == "tunnel"
		if state == "tunnel":
			_tunnel.spin += delta * speed * 1.6
			_tunnel.progress = clampf(
				_elapsed / float(DURATIONS.tunnel), 0.0, 1.0)
			_redraw_acc += delta
			if _redraw_acc >= 1.0 / 30.0:
				_redraw_acc = 0.0
				_tunnel.queue_redraw()
	match state:
		"tunnel":
			if _elapsed >= float(DURATIONS.tunnel):
				advance()
		"senses":
			var idx := mini(int(_elapsed / SENSE_SECONDS),
				SENSES.size() - 1)
			while _sense_index < idx:
				_sense_index += 1
				_tick_sense(_sense_index)
			if _elapsed >= SENSE_SECONDS * float(SENSES.size()) + 0.35:
				advance()
		"welcome":
			if _elapsed >= float(DURATIONS.welcome):
				advance()


func _tick_sense(idx: int) -> void:
	var sense: Dictionary = SENSES[idx]
	if not sense.key in senses_checked:
		senses_checked.append(sense.key)
	if idx < _sense_rows.size():
		var row_panel := _sense_rows[idx] as PanelContainer
		var row := row_panel.get_child(0) as Label
		row.text = "✔  %s  %s — %s" % [sense.glyph, sense.name, sense.prompt]
		row.add_theme_color_override("font_color",
			Color(0.62, 0.95, 0.62))
		var done_style := (row_panel.get_theme_stylebox("panel")
			as StyleBoxFlat).duplicate() as StyleBoxFlat
		done_style.border_color = Color(0.45, 0.85, 0.45)
		done_style.set_border_width_all(2)
		row_panel.add_theme_stylebox_override("panel", done_style)


func _unhandled_input(event: InputEvent) -> void:
	if not _started or not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if state == "command" and key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			submit_command()
			get_viewport().set_input_as_handled()
		elif key == KEY_ESCAPE and state in ["tunnel", "senses", "welcome"]:
			_skipped = true
			advance()
			get_viewport().set_input_as_handled()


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
	if STATES != ["command", "tunnel", "senses", "language", "welcome",
			"appearance", "done"]:
		errors.append("dive state order changed")
	if SENSES.size() != 5:
		errors.append("dive must check five senses")
	var keys := {}
	for sense in SENSES:
		keys[sense.key] = true
	for key in ["sight", "hearing", "touch", "smell", "taste"]:
		if not keys.has(key):
			errors.append("missing sense %s" % key)
	if LANGUAGES.size() < 3 or HAIR_COLOURS.size() < 4 \
			or HAIR_STYLES.size() < 3 or EYE_COLOURS.size() < 3:
		errors.append("appearance/language data too thin")
	if HEIGHT_RANGE.x >= REFERENCE_HEIGHT_M \
			or HEIGHT_RANGE.y <= REFERENCE_HEIGHT_M:
		errors.append("height range must bracket the reference height")
	return errors
