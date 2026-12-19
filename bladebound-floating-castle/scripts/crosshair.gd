extends Control
## SAO-style crosshair: thin ring with gaps, four short ticks, centre dot,
## dark outline so it reads on sky and grass. Gold diamond on soft lock-on,
## expand pulse on cast, tighter in FPP, catapult power arc + bar while
## charging a power in first-person aim mode.

var locked := false
var fpp := false
var charging := false
var power := 0.0  # 0..1 catapult charge
var selected_name := ""
var expand := 0.0  # pulse, decays in main

var _font: Font


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()


func _text(txt: String, pos: Vector2, font_size: int, color: Color) -> void:
	if not _font:
		_font = get_theme_default_font()
	var w := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1,
		font_size).x
	draw_string_outline(_font, pos - Vector2(w * 0.5, 0) + Vector2(1, 1), txt,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color(0, 0, 0, 0.75))
	draw_string(_font, pos - Vector2(w * 0.5, 0), txt,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw() -> void:
	var c := size * 0.5
	var main_col := Color(1.0, 0.82, 0.30, 0.98) if locked \
		else Color(0.97, 0.98, 1.0, 0.95)
	var outline := Color(0.02, 0.03, 0.05, 0.85)
	var ring_r := (13.0 if fpp else 16.0) + expand
	# Ring: four arcs with gaps at the cardinal ticks.
	for pass_i in 2:
		var col := outline if pass_i == 0 else main_col
		var width := 4.6 if pass_i == 0 else 2.0
		for q in 4:
			var start := q * PI * 0.5 + 0.38
			draw_arc(c, ring_r, start, start + PI * 0.5 - 0.76, 20, col,
				width, true)
		# Ticks: short lines outside the ring, gap at centre.
		var inner := ring_r + 5.0
		var outer := ring_r + 13.0
		for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + dir * inner, c + dir * outer, col, width, true)
	# Centre dot with outline.
	draw_circle(c, 3.4, outline)
	draw_circle(c, 1.9, main_col)
	if locked:
		# Gold diamond accent above the ring.
		var d := 6.0
		var p := c + Vector2(0, -ring_r - 22.0)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -d),
			p + Vector2(d * 0.65, 0), p + Vector2(0, d),
			p + Vector2(-d * 0.65, 0)]), Color(1.0, 0.82, 0.30))
		draw_arc(p, d * 1.35, 0, TAU, 20, Color(1.0, 0.82, 0.30, 0.65),
			1.4, true)
	if fpp and selected_name != "":
		_text(selected_name, c + Vector2(0, -ring_r - 34.0), 16,
			Color(1.0, 0.92, 0.72))
	if charging or (fpp and power > 0.001):
		# Power arc around the ring.
		var arc_r := ring_r + 24.0
		draw_arc(c, arc_r, -PI * 0.5, PI * 1.5, 48,
			Color(0, 0, 0, 0.55), 6.0, true)
		var pcol := Color(0.45, 0.90, 0.40).lerp(Color(0.98, 0.35, 0.18),
			power)
		if power > 0.005:
			draw_arc(c, arc_r, -PI * 0.5, -PI * 0.5 + TAU * power, 48,
				pcol, 4.0, true)
		# Segmented power bar under the crosshair.
		var bw := 200.0
		var origin := c + Vector2(-bw * 0.5, 52.0)
		draw_rect(Rect2(origin - Vector2(3, 3), Vector2(bw + 6, 18)),
			Color(0.02, 0.03, 0.05, 0.78))
		for i in 10:
			var seg := Rect2(origin + Vector2(i * (bw / 10.0) + 1, 1),
				Vector2(bw / 10.0 - 2, 10))
			var filled := power * 10.0 > float(i)
			draw_rect(seg, pcol if filled else Color(1, 1, 1, 0.16))
		_text("POWER %d%%" % int(round(power * 100.0)),
			c + Vector2(0, 92.0), 16, Color(1, 1, 1))
		if charging:
			_text("pull mouse down to charge · release to launch",
				c + Vector2(0, 114.0), 14, Color(1, 1, 1, 0.85))
