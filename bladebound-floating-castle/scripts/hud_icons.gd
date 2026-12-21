class_name BBHudIcon
extends Control
## Hand-drawn HUD symbols (no font glyphs, no external assets):
## heart / droplet / bolt / star / drumstick / moon / sword /
## shield / cross / skull / spiral / feather / rock / drop-plus.
## Drawn with polygons, circles and lines so they read at 14-20px.

var kind := "heart"
var tint := Color.WHITE

func _init(p_kind := "heart", p_tint := Color.WHITE, px := 18.0) -> void:
	kind = p_kind
	tint = p_tint
	custom_minimum_size = Vector2(px, px)
	size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func set_icon(p_kind: String, p_tint: Color) -> void:
	if p_kind != kind or p_tint != tint:
		kind = p_kind
		tint = p_tint
		queue_redraw()

func _p(fx: float, fy: float) -> Vector2:
	return Vector2(size.x * fx, size.y * fy)

func _poly(pts: Array, col: Color) -> void:
	var packed := PackedVector2Array()
	for p in pts:
		packed.append(p)
	draw_colored_polygon(packed, col)

func _draw() -> void:
	if size.x < 6.0:
		return
	var c := tint
	var dark := Color(0.05, 0.03, 0.02, 0.85)
	match kind:
		"heart":
			draw_circle(_p(0.34, 0.36), size.x * 0.20, c)
			draw_circle(_p(0.66, 0.36), size.x * 0.20, c)
			_poly([_p(0.16, 0.42), _p(0.84, 0.42), _p(0.50, 0.92)], c)
			draw_circle(_p(0.34, 0.30), size.x * 0.07,
				Color(1, 1, 1, 0.75))
		"droplet":
			_poly([_p(0.50, 0.06), _p(0.78, 0.52), _p(0.72, 0.78),
				_p(0.50, 0.92), _p(0.28, 0.78), _p(0.22, 0.52)], c)
			draw_circle(_p(0.50, 0.66), size.x * 0.24, c)
			draw_circle(_p(0.40, 0.60), size.x * 0.07,
				Color(1, 1, 1, 0.8))
		"bolt":
			_poly([_p(0.58, 0.04), _p(0.24, 0.56), _p(0.46, 0.56),
				_p(0.36, 0.96), _p(0.78, 0.42), _p(0.54, 0.42)], c)
		"star":
			var pts: Array = []
			for i in 10:
				var ang := -PI * 0.5 + TAU * float(i) / 10.0
				var r := 0.46 if i % 2 == 0 else 0.20
				pts.append(Vector2(size.x * (0.5 + cos(ang) * r),
					size.y * (0.5 + sin(ang) * r)))
			_poly(pts, c)
		"drumstick":
			draw_circle(_p(0.40, 0.40), size.x * 0.30, c)
			draw_line(_p(0.58, 0.58), _p(0.82, 0.82), Color(0.96, 0.92, 0.84),
				size.x * 0.16, true)
			draw_circle(_p(0.86, 0.78), size.x * 0.11,
				Color(0.96, 0.92, 0.84))
			draw_circle(_p(0.78, 0.88), size.x * 0.11,
				Color(0.96, 0.92, 0.84))
			draw_circle(_p(0.32, 0.30), size.x * 0.09,
				Color(1, 1, 1, 0.55))
		"moon":
			draw_circle(_p(0.46, 0.50), size.x * 0.40, c)
			draw_circle(_p(0.68, 0.38), size.x * 0.34,
				Color(0.07, 0.055, 0.04, 1.0))
		"sword":
			_poly([_p(0.72, 0.06), _p(0.84, 0.18), _p(0.42, 0.62),
				_p(0.30, 0.50)], c)
			draw_line(_p(0.24, 0.56), _p(0.46, 0.78),
				Color(0.85, 0.65, 0.25), size.x * 0.13, true)
			draw_line(_p(0.34, 0.68), _p(0.16, 0.86),
				Color(0.45, 0.28, 0.14), size.x * 0.14, true)
			draw_circle(_p(0.14, 0.88), size.x * 0.08,
				Color(0.85, 0.65, 0.25))
		"shield":
			_poly([_p(0.50, 0.06), _p(0.84, 0.18), _p(0.84, 0.50),
				_p(0.50, 0.94), _p(0.16, 0.50), _p(0.16, 0.18)], c)
			_poly([_p(0.50, 0.18), _p(0.72, 0.27), _p(0.72, 0.48),
				_p(0.50, 0.80), _p(0.28, 0.48), _p(0.28, 0.27)],
				c.lightened(0.25))
			draw_line(_p(0.50, 0.18), _p(0.50, 0.80), dark,
				size.x * 0.06, true)
		"cross":
			draw_rect(Rect2(_p(0.40, 0.14), Vector2(size.x * 0.20,
				size.y * 0.72)), c)
			draw_rect(Rect2(_p(0.14, 0.40), Vector2(size.x * 0.72,
				size.y * 0.20)), c)
		"skull":
			draw_circle(_p(0.50, 0.42), size.x * 0.34, c)
			draw_rect(Rect2(_p(0.34, 0.62), Vector2(size.x * 0.32,
				size.y * 0.24)), c)
			draw_circle(_p(0.38, 0.44), size.x * 0.09, dark)
			draw_circle(_p(0.62, 0.44), size.x * 0.09, dark)
		"spiral":
			draw_arc(_p(0.50, 0.50), size.x * 0.36, 0.4, 5.6, 32, c,
				size.x * 0.11, true)
			draw_arc(_p(0.50, 0.50), size.x * 0.18, 2.4, 7.6, 24, c,
				size.x * 0.10, true)
		"feather":
			_poly([_p(0.78, 0.08), _p(0.86, 0.40), _p(0.52, 0.78),
				_p(0.20, 0.86), _p(0.34, 0.44), _p(0.56, 0.18)], c)
			draw_line(_p(0.24, 0.82), _p(0.76, 0.16), dark,
				size.x * 0.06, true)
		"rock":
			_poly([_p(0.18, 0.78), _p(0.28, 0.34), _p(0.56, 0.16),
				_p(0.84, 0.42), _p(0.78, 0.78)], c)
			draw_line(_p(0.28, 0.34), _p(0.56, 0.54), dark,
				size.x * 0.05, true)
			draw_line(_p(0.84, 0.42), _p(0.56, 0.54), dark,
				size.x * 0.05, true)
		"drop_plus":
			_poly([_p(0.42, 0.06), _p(0.66, 0.48), _p(0.60, 0.74),
				_p(0.42, 0.86), _p(0.24, 0.74), _p(0.18, 0.48)], c)
			draw_circle(_p(0.42, 0.62), size.x * 0.20, c)
			draw_rect(Rect2(_p(0.72, 0.58), Vector2(size.x * 0.10,
				size.y * 0.34)), Color(0.55, 1.0, 0.6))
			draw_rect(Rect2(_p(0.60, 0.70), Vector2(size.x * 0.34,
				size.y * 0.10)), Color(0.55, 1.0, 0.6))
		_:
			draw_circle(_p(0.5, 0.5), size.x * 0.36, c)
