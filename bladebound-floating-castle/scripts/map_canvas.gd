extends Control
## Hand-drawn treasure map + parchment minimap, rendered procedurally.
## Style target (player references, batch13-maps): aged parchment, dense
## inked forest/mountain glyphs filling regions, painted biome washes with
## irregular edges, winding river, double-line roads, settlement icons,
## display-lettering region names, cartouche, compass rose, legend, scale.

var mode := "full"  # "full" | "minimap"
var center := Vector2.ZERO
var map_scale := 0.55
var points: Array = []  # {w:Vector2, label:String, kind:String, color:Color}
var player_pos := Vector2.ZERO
var waypoint := Vector2.INF
var facing := 0.0  # minimap arrow rotation

var _font: Font
var _forest: Array = []  # Vector3(x, z, hash)
var _peaks: Array = []  # Vector3(x, z, size)
var _hills: Array = []
var _speckles: Array = []
var _stains: Array = []
var _washes: Array = []  # {poly:PackedVector2Array, color:Color}
var _fields: Array = []  # {poly, color}

const INK := Color(0.23, 0.16, 0.09)
const INK_SOFT := Color(0.35, 0.25, 0.14)
const PARCH := Color(0.82, 0.71, 0.52)
const SETTLEMENTS := [Vector2(0, 16), Vector2(195, 155), Vector2(-265, -195),
	Vector2(335, -275), Vector2(-430, 330), Vector2(0, -66)]
const RIVER := [Vector2(820, -600), Vector2(680, -500), Vector2(560, -430),
	Vector2(450, -360), Vector2(360, -300), Vector2(335, -272),
	Vector2(380, -205), Vector2(455, -140), Vector2(520, -70),
	Vector2(565, -5), Vector2(640, 80), Vector2(760, 190), Vector2(850, 300)]
const ROADS := [
	[Vector2(0, 16), Vector2(195, 155), Vector2(105, 70)],
	[Vector2(0, 16), Vector2(-265, -195), Vector2(-150, -70)],
	[Vector2(0, 16), Vector2(335, -275), Vector2(190, -150)],
	[Vector2(0, 16), Vector2(-430, 330), Vector2(-240, 215)],
	[Vector2(195, 155), Vector2(335, -275), Vector2(300, -60)],
	[Vector2(0, 16), Vector2(0, -66), Vector2(14, -28)],
	[Vector2(-265, -195), Vector2(-430, 330), Vector2(-395, 60)],
]


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()
	_generate_terrain()


func _hash01(n: float) -> float:
	var s := sin(n * 127.1 + 311.7) * 43758.5453
	return s - floor(s)


func _generate_terrain() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261219
	# Painted biome washes: irregular jittered ellipses (world-anchored).
	var wash_specs := [
		[Vector2(-300, -260), Vector2(430, 300), Color(0.42, 0.52, 0.30, 0.50)],
		[Vector2(-40, 60), Vector2(460, 330), Color(0.62, 0.66, 0.38, 0.42)],
		[Vector2(430, 300), Vector2(470, 340), Color(0.78, 0.62, 0.34, 0.48)],
		[Vector2(230, 190), Vector2(280, 210), Color(0.85, 0.70, 0.32, 0.45)],
		[Vector2(-450, 330), Vector2(330, 270), Color(0.55, 0.62, 0.34, 0.45)],
		[Vector2(560, -380), Vector2(360, 280), Color(0.55, 0.48, 0.55, 0.34)],
		[Vector2(120, -470), Vector2(420, 240), Color(0.48, 0.55, 0.36, 0.40)],
		[Vector2(-620, 40), Vector2(300, 420), Color(0.50, 0.58, 0.33, 0.38)],
	]
	for spec in wash_specs:
		for layer in 3:
			var shrink := 1.0 - layer * 0.22
			var poly := PackedVector2Array()
			var steps := 26
			for i in steps:
				var a := TAU * float(i) / steps
				var jitter := 0.78 + _hash01(spec[0].x + i * 7.3 + layer * 31.0) * 0.42
				poly.append(spec[0] + Vector2(cos(a) * spec[1].x,
					sin(a) * spec[1].y) * shrink * jitter)
			var c: Color = spec[2]
			c.a *= 0.55 if layer == 0 else 0.75
			_washes.append({"poly": poly, "color": c})
	# Dense forest clusters (the references are packed with tree glyphs).
	var clusters := [
		[Vector2(-265, -210), 185.0, 300], [Vector2(-90, -430), 210.0, 240],
		[Vector2(150, -360), 170.0, 190], [Vector2(-560, -120), 190.0, 200],
		[Vector2(-520, 180), 170.0, 150], [Vector2(620, 330), 230.0, 190],
		[Vector2(90, 430), 240.0, 170], [Vector2(-150, -350), 130.0, 150],
		[Vector2(480, -520), 200.0, 130], [Vector2(-40, -180), 150.0, 110],
	]
	for cl in clusters:
		for i in cl[2]:
			var a := rng.randf() * TAU
			var r: float = sqrt(rng.randf()) * float(cl[1])
			var p: Vector2 = cl[0] + Vector2(cos(a), sin(a) * 0.82) * r
			if _near_settlement(p, 58.0) or _near_road(p, 17.0) \
					or _near_river(p, 26.0):
				continue
			_forest.append(Vector3(p.x, p.y, rng.randf()))
	for i in 260:
		var p := Vector2(rng.randf_range(-820, 880), rng.randf_range(-680, 680))
		if _near_settlement(p, 62.0) or _near_road(p, 18.0) or _near_river(p, 28.0):
			continue
		_forest.append(Vector3(p.x, p.y, rng.randf()))
	# Mountain ranges: chains of peaks.
	var ranges := [
		[Vector2(-760, -560), Vector2(240, -620)], [Vector2(300, -600), Vector2(820, -480)],
		[Vector2(700, -260), Vector2(860, 60)], [Vector2(-780, 520), Vector2(-180, 620)],
		[Vector2(240, 600), Vector2(820, 520)], [Vector2(-800, -300), Vector2(-720, 240)],
		[Vector2(-520, -470), Vector2(-300, -560)],
	]
	for rg in ranges:
		var length: float = rg[0].distance_to(rg[1])
		var count := int(length / 46.0)
		for i in count + 1:
			var t := float(i) / maxf(1.0, float(count))
			var p: Vector2 = rg[0].lerp(rg[1], t)
			p += Vector2(rng.randf_range(-16, 16), rng.randf_range(-20, 20))
			if _near_settlement(p, 70.0):
				continue
			_peaks.append(Vector3(p.x, p.y, rng.randf_range(0.75, 1.35)))
			if rng.randf() < 0.65:
				_peaks.append(Vector3(p.x + rng.randf_range(-34, 34),
					p.y + rng.randf_range(18, 44), rng.randf_range(0.5, 0.85)))
	# Rolling hills in the amber east/south.
	for i in 150:
		var p := Vector2(rng.randf_range(180, 860), rng.randf_range(60, 640))
		if _near_settlement(p, 60.0) or _near_road(p, 16.0):
			continue
		_hills.append(Vector3(p.x, p.y, rng.randf()))
	# Patchwork fields around Wheatmere.
	var field_colors := [Color(0.82, 0.66, 0.30, 0.48), Color(0.70, 0.62, 0.28, 0.48),
		Color(0.60, 0.64, 0.32, 0.48), Color(0.88, 0.74, 0.40, 0.48)]
	for gx in range(-3, 4):
		for gz in range(-3, 4):
			if gx == 0 and gz == 0:
				continue
			var c := Vector2(195, 155) + Vector2(gx * 62.0, gz * 52.0)
			var rot := 0.18
			var hw := 25.0
			var hh := 20.0
			var poly := PackedVector2Array()
			for corner in [Vector2(-hw, -hh), Vector2(hw, -hh),
					Vector2(hw, hh), Vector2(-hw, hh)]:
				poly.append(c + corner.rotated(rot))
			_fields.append({"poly": poly,
				"color": field_colors[abs(gx * 3 + gz) % 4]})
	for i in 900:
		_speckles.append(Vector3(rng.randf_range(-850, 900),
			rng.randf_range(-700, 700), rng.randf()))
	for i in 14:
		_stains.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(50, 150)))


func _near_settlement(p: Vector2, dist: float) -> bool:
	for s in SETTLEMENTS:
		if p.distance_to(s) < dist:
			return true
	return false


func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(0.001, ab.length_squared()), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _near_road(p: Vector2, dist: float) -> bool:
	for road in ROADS:
		if _seg_dist(p, road[0], road[1]) < dist:
			return true
	return false


func _near_river(p: Vector2, dist: float) -> bool:
	for i in RIVER.size() - 1:
		if _seg_dist(p, RIVER[i], RIVER[i + 1]) < dist:
			return true
	return false


func _w2s(w: Vector2) -> Vector2:
	return size * 0.5 + (w - center) * map_scale


func _on_screen(p: Vector2, margin := 30.0) -> bool:
	return p.x > -margin and p.y > -margin and p.x < size.x + margin \
		and p.y < size.y + margin


func _text(txt: String, pos: Vector2, font_size: int, color: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	if not _font:
		_font = get_theme_default_font()
	draw_string_outline(_font, pos + Vector2(1, 1), txt, align, width,
		font_size, 4, Color(0.96, 0.90, 0.74, 0.75))
	draw_string(_font, pos, txt, align, width, font_size, color)


func _text_w(txt: String, font_size: int) -> float:
	if not _font:
		_font = get_theme_default_font()
	return _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1,
		font_size).x


func _draw() -> void:
	if mode == "minimap":
		_draw_minimap()
	else:
		_draw_full()


func _draw_parchment(rect: Rect2) -> void:
	draw_rect(rect, PARCH)
	# Aged tonal bands + stains + vignette.
	for i in 6:
		var t := float(i) / 6.0
		draw_rect(Rect2(rect.position + Vector2(0, rect.size.y * t),
			Vector2(rect.size.x, rect.size.y / 6.0 + 1)),
			Color(0.78 - t * 0.06, 0.66 - t * 0.05, 0.46 - t * 0.03, 0.35))
	for stain in _stains:
		var c := rect.position + Vector2(stain.x * rect.size.x,
			stain.y * rect.size.y)
		draw_circle(c, stain.z, Color(0.66, 0.52, 0.33, 0.10))
		draw_circle(c + Vector2(18, 10), stain.z * 0.6,
			Color(0.60, 0.46, 0.28, 0.08))
	for i in 10:
		var a := 0.05 + float(i) * 0.012
		var inset := float(i) * 3.0
		draw_rect(Rect2(rect.position + Vector2(inset, inset),
			rect.size - Vector2(inset, inset) * 2), Color(0.30, 0.20, 0.10, a),
			false, 3.0)


func _draw_terrain() -> void:
	# Biome washes.
	for wash in _washes:
		var poly := PackedVector2Array()
		for w in wash.poly:
			poly.append(_w2s(w))
		draw_colored_polygon(poly, wash.color)
	# Fields.
	for field in _fields:
		var poly := PackedVector2Array()
		for w in field.poly:
			poly.append(_w2s(w))
		draw_colored_polygon(poly, field.color)
		var outline := poly.duplicate()
		outline.append(poly[0])
		draw_polyline(outline, Color(0.45, 0.36, 0.18, 0.55), 1.2, true)
	# Speckle / grass strokes.
	for sp in _speckles:
		var p := _w2s(Vector2(sp.x, sp.y))
		if not _on_screen(p, 4.0):
			continue
		var l: float = 3.0 + sp.z * 4.0
		draw_line(p, p + Vector2(l * 0.4, -l),
			Color(0.40, 0.42, 0.22, 0.35), 1.0, true)
	# Hills: little inked arcs.
	for hill in _hills:
		var p := _w2s(Vector2(hill.x, hill.y))
		if not _on_screen(p):
			continue
		var r: float = clampf(26.0 * map_scale, 7.0, 17.0) * (0.7 + hill.z * 0.6)
		draw_arc(p, r, PI * 1.08, PI * 1.92, 10,
			Color(0.48, 0.36, 0.20, 0.65), 1.4, true)
		draw_arc(p + Vector2(r * 0.5, 2), r * 0.55, PI * 1.1, PI * 1.9, 8,
			Color(0.48, 0.36, 0.20, 0.45), 1.1, true)
	# River + lake.
	_draw_river()
	# Forest glyphs.
	var tree_s := clampf(17.0 * map_scale, 5.5, 14.0)
	for tree in _forest:
		var p := _w2s(Vector2(tree.x, tree.y))
		if not _on_screen(p):
			continue
		_draw_tree(p, tree_s * (0.75 + tree.z * 0.55), tree.z)
	# Mountains.
	for peak in _peaks:
		var p := _w2s(Vector2(peak.x, peak.y))
		if not _on_screen(p, 40.0):
			continue
		_draw_peak(p, clampf(44.0 * map_scale, 13.0, 34.0) * peak.z)
	# Roads over terrain, under icons.
	for road in ROADS:
		_draw_road(road[0], road[1], road[2])


func _draw_tree(p: Vector2, s: float, h: float) -> void:
	var trunk := Color(0.32, 0.22, 0.12)
	draw_line(p, p + Vector2(0, -s * 0.35), trunk, maxf(1.0, s * 0.12), true)
	if h < 0.55:
		# Pine: stacked inked triangles.
		var green := Color(0.20, 0.36, 0.20).lerp(Color(0.32, 0.46, 0.24), h)
		for layer in 3:
			var w := s * (0.62 - layer * 0.16)
			var base_y := p.y - s * (0.25 + layer * 0.30)
			var tri := PackedVector2Array([p + Vector2(-w, base_y - p.y),
				p + Vector2(w, base_y - p.y),
				p + Vector2(0, base_y - p.y - s * 0.55)])
			draw_colored_polygon(tri, green)
			draw_polyline(PackedVector2Array([tri[0], tri[2], tri[1]]),
				Color(0.13, 0.24, 0.13, 0.8), 1.0, true)
	else:
		# Round canopy with inked edge + highlight.
		var c := p + Vector2(0, -s * 0.72)
		var green := Color(0.30, 0.46, 0.24).lerp(Color(0.44, 0.55, 0.28), h)
		draw_circle(c, s * 0.52, green)
		draw_circle(c + Vector2(-s * 0.16, -s * 0.16), s * 0.34,
			green.lightened(0.18))
		draw_arc(c, s * 0.52, 0, TAU, 18, Color(0.16, 0.28, 0.15, 0.75),
			1.1, true)


func _draw_peak(p: Vector2, s: float) -> void:
	var left := p + Vector2(-s * 0.62, 0)
	var right := p + Vector2(s * 0.62, 0)
	var top := p + Vector2(0, -s * 1.05)
	draw_colored_polygon(PackedVector2Array([left, top, p]),
		Color(0.55, 0.47, 0.38))
	draw_colored_polygon(PackedVector2Array([top, right, p]),
		Color(0.42, 0.35, 0.28))
	draw_polyline(PackedVector2Array([left, top, right]),
		Color(0.25, 0.19, 0.13, 0.9), 1.4, true)
	# Snow cap.
	var cap_l := top.lerp(left, 0.30)
	var cap_r := top.lerp(right, 0.30)
	var cap_m := top + Vector2(0, s * 0.20)
	draw_colored_polygon(PackedVector2Array([cap_l, top, cap_r, cap_m]),
		Color(0.96, 0.95, 0.90))
	# Hatch shading.
	for i in 3:
		var t := 0.35 + i * 0.18
		var a := top.lerp(right, t)
		draw_line(a, a + Vector2(-s * 0.16, s * 0.10),
			Color(0.28, 0.22, 0.16, 0.55), 1.0, true)


func _draw_river() -> void:
	var pts := PackedVector2Array()
	for w in RIVER:
		pts.append(_w2s(w))
	var bank_w := clampf(24.0 * map_scale, 7.0, 18.0)
	draw_polyline(pts, Color(0.62, 0.55, 0.38), bank_w + 4.0, true)
	draw_polyline(pts, Color(0.42, 0.58, 0.62), bank_w, true)
	draw_polyline(pts, Color(0.62, 0.78, 0.82, 0.8), bank_w * 0.45, true)
	# Lake where the river widens (south-east of Millbrook).
	var lake_c := _w2s(Vector2(585, 25))
	if _on_screen(lake_c, 160.0):
		var lake := PackedVector2Array()
		for i in 22:
			var a := TAU * float(i) / 22.0
			var jitter := 0.82 + _hash01(i * 3.7) * 0.36
			lake.append(lake_c + Vector2(cos(a) * 95.0, sin(a) * 58.0)
				* map_scale * jitter * 1.6)
		draw_colored_polygon(lake, Color(0.46, 0.62, 0.66))
		var outline := lake.duplicate()
		outline.append(lake[0])
		draw_polyline(outline, Color(0.30, 0.45, 0.50, 0.8), 1.6, true)
		for wi in 5:
			var wp := lake_c + Vector2(-50 + wi * 26, -18 + (wi % 3) * 20) * map_scale
			draw_arc(wp, 9.0 * map_scale + 3.0, PI * 1.15, PI * 1.85, 8,
				Color(0.85, 0.92, 0.92, 0.55), 1.3, true)
		_draw_ship(lake_c + Vector2(10, 4), clampf(30.0 * map_scale, 12.0, 26.0))


func _draw_ship(p: Vector2, s: float) -> void:
	var hull := PackedVector2Array([p + Vector2(-s, 0), p + Vector2(s, 0),
		p + Vector2(s * 0.65, s * 0.42), p + Vector2(-s * 0.65, s * 0.42)])
	draw_colored_polygon(hull, Color(0.36, 0.24, 0.14))
	draw_line(p, p + Vector2(0, -s * 1.5), INK, 1.6, true)
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 1.5),
		p + Vector2(0, -s * 0.15), p + Vector2(s * 0.8, -s * 0.15)]),
		Color(0.94, 0.89, 0.76))
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 1.35),
		p + Vector2(0, -s * 0.2), p + Vector2(-s * 0.65, -s * 0.2)]),
		Color(0.88, 0.80, 0.64))


func _draw_road(a: Vector2, b: Vector2, ctrl: Vector2) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var t := float(i) / 32.0
		var w := a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t)
		pts.append(_w2s(w))
	var wdt := clampf(7.0 * map_scale, 2.4, 6.0)
	draw_polyline(pts, Color(0.45, 0.33, 0.19, 0.85), wdt + 1.6, true)
	draw_polyline(pts, Color(0.88, 0.78, 0.58), wdt, true)
	# Dashed centre line.
	for i in range(0, pts.size() - 1, 2):
		draw_line(pts[i], pts[i + 1], Color(0.50, 0.38, 0.22, 0.8), 1.2, true)


func _draw_house_icon(p: Vector2, s: float, roof: Color) -> void:
	draw_rect(Rect2(p + Vector2(-s * 0.55, -s * 0.45),
		Vector2(s * 1.1, s * 0.85)), Color(0.93, 0.87, 0.72))
	draw_rect(Rect2(p + Vector2(-s * 0.55, -s * 0.45),
		Vector2(s * 1.1, s * 0.85)), INK_SOFT, false, 1.2)
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(-s * 0.72, -s * 0.42), p + Vector2(s * 0.72, -s * 0.42),
		p + Vector2(0, -s * 1.05)]), roof)
	draw_rect(Rect2(p + Vector2(-s * 0.14, -s * 0.05),
		Vector2(s * 0.28, s * 0.45)), Color(0.36, 0.24, 0.14))


func _draw_icon(kind: String, p: Vector2) -> void:
	var s := clampf(30.0 * map_scale, 13.0, 26.0)
	match kind:
		"town", "farm", "forest", "mill":
			_draw_house_icon(p + Vector2(-s * 0.55, s * 0.25), s * 0.8,
				Color(0.62, 0.30, 0.20))
			_draw_house_icon(p + Vector2(s * 0.55, s * 0.3), s * 0.72,
				Color(0.55, 0.26, 0.18))
			_draw_house_icon(p + Vector2(0, -s * 0.15), s,
				Color(0.68, 0.34, 0.22))
			if kind == "mill":
				for i in 4:
					var a := PI / 4.0 + i * PI / 2.0
					draw_line(p + Vector2(s * 1.05, -s * 0.5),
						p + Vector2(s * 1.05, -s * 0.5)
						+ Vector2(cos(a), sin(a)) * s * 0.55, INK_SOFT, 1.6, true)
			if kind == "farm":
				draw_line(p + Vector2(-s * 1.2, -s * 0.9),
					p + Vector2(-s * 1.2, s * 0.4), INK_SOFT, 2.0, true)
				for i in 4:
					var a := i * PI / 2.0 + 0.4
					draw_line(p + Vector2(-s * 1.2, -s * 0.9),
						p + Vector2(-s * 1.2, -s * 0.9)
						+ Vector2(cos(a), sin(a)) * s * 0.6, INK_SOFT, 1.8, true)
		"palace":
			draw_rect(Rect2(p + Vector2(-s * 1.35, -s * 0.55),
				Vector2(s * 2.7, s * 0.95)), Color(0.86, 0.80, 0.68))
			draw_rect(Rect2(p + Vector2(-s * 1.35, -s * 0.55),
				Vector2(s * 2.7, s * 0.95)), INK_SOFT, false, 1.2)
			for dx in [-0.95, 0.0, 0.95]:
				var th := s * (1.9 if dx == 0.0 else 1.45)
				draw_rect(Rect2(p + Vector2(dx * s - s * 0.34, -th),
					Vector2(s * 0.68, th + s * 0.4)),
					Color(0.90, 0.86, 0.76))
				draw_rect(Rect2(p + Vector2(dx * s - s * 0.34, -th),
					Vector2(s * 0.68, th + s * 0.4)), INK_SOFT, false, 1.2)
				draw_colored_polygon(PackedVector2Array([
					p + Vector2(dx * s - s * 0.48, -th),
					p + Vector2(dx * s + s * 0.48, -th),
					p + Vector2(dx * s, -th - s * 0.75)]),
					Color(0.30, 0.38, 0.55))
			draw_colored_polygon(PackedVector2Array([
				p + Vector2(0, -s * 2.65), p + Vector2(s * 0.75, -s * 2.45),
				p + Vector2(0, -s * 2.25)]), Color(0.80, 0.22, 0.20))
		"gate":
			for dx in [-0.7, 0.7]:
				draw_rect(Rect2(p + Vector2(dx * s - s * 0.26, -s * 1.35),
					Vector2(s * 0.52, s * 1.75)), Color(0.55, 0.52, 0.50))
				draw_rect(Rect2(p + Vector2(dx * s - s * 0.26, -s * 1.35),
					Vector2(s * 0.52, s * 1.75)), INK, false, 1.2)
			draw_arc(p + Vector2(0, -s * 0.35), s * 0.7, PI, TAU, 16,
				Color(0.35, 0.55, 0.75), 3.2, true)
			draw_circle(p + Vector2(0, -s * 0.35), s * 0.30,
				Color(0.55, 0.80, 1.0, 0.75))
		"tree":
			draw_line(p + Vector2(0, s * 0.5), p + Vector2(0, -s * 0.6),
				Color(0.36, 0.25, 0.14), 4.0, true)
			draw_circle(p + Vector2(0, -s * 1.05), s * 0.85,
				Color(0.72, 0.58, 0.20))
			draw_circle(p + Vector2(-s * 0.3, -s * 1.3), s * 0.55,
				Color(0.85, 0.68, 0.26))
			draw_arc(p + Vector2(0, -s * 1.05), s * 0.85, 0, TAU, 22,
				Color(0.45, 0.35, 0.12, 0.8), 1.4, true)
		"temple":
			for dx in [-0.8, -0.27, 0.27, 0.8]:
				draw_rect(Rect2(p + Vector2(dx * s - 2.5, -s * 0.8),
					Vector2(5, s * 1.2)), Color(0.92, 0.90, 0.82))
			draw_colored_polygon(PackedVector2Array([
				p + Vector2(-s * 1.15, -s * 0.8), p + Vector2(s * 1.15, -s * 0.8),
				p + Vector2(0, -s * 1.5)]), Color(0.40, 0.55, 0.42))
			draw_rect(Rect2(p + Vector2(-s * 1.15, s * 0.4),
				Vector2(s * 2.3, 4)), INK_SOFT)
		"tower", "ruin":
			draw_rect(Rect2(p + Vector2(-s * 0.42, -s * 1.6),
				Vector2(s * 0.84, s * 2.0)), Color(0.62, 0.58, 0.54))
			draw_rect(Rect2(p + Vector2(-s * 0.42, -s * 1.6),
				Vector2(s * 0.84, s * 2.0)), INK_SOFT, false, 1.2)
			for dx in [-0.42, -0.05, 0.32]:
				draw_rect(Rect2(p + Vector2(dx * s, -s * 1.85),
					Vector2(s * 0.2, s * 0.28)), Color(0.62, 0.58, 0.54))
			if kind == "ruin":
				draw_line(p + Vector2(-s * 0.42, -s * 1.6),
					p + Vector2(s * 0.42, -s * 0.7), INK, 1.6, true)
				_draw_house_icon(p + Vector2(s * 1.05, s * 0.3), s * 0.7,
					Color(0.45, 0.40, 0.36))
		"waypoint":
			var d := s * 0.55
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -d),
				p + Vector2(d * 0.6, 0), p + Vector2(0, d),
				p + Vector2(-d * 0.6, 0)]), Color(0.10, 0.65, 0.65))
			draw_arc(p, d * 1.25, 0, TAU, 24, Color(0.10, 0.65, 0.65, 0.7),
				1.6, true)
		_:
			draw_circle(p, 5.0, INK)


func _draw_region_names() -> void:
	var regions := [
		["T H E   V E R D A N T   F I E L D S", Vector2(-300, -95), -0.06],
		["E M B E R F A L L   H E A R T L A N D", Vector2(-30, 300), 0.03],
		["T H E   A M B E R   W I L D S", Vector2(470, 470), -0.04],
		["T H E   G I L D E D   S O U T H", Vector2(-430, 520), 0.05],
		["S K Y - R I V E R   R E A C H", Vector2(455, -455), 0.22],
	]
	for region in regions:
		var p := _w2s(region[1])
		var fs := 17
		var w := _text_w(region[0], fs)
		if p.x - w * 0.5 < 24.0 or p.x + w * 0.5 > size.x - 24.0 \
				or p.y < 86.0 or p.y > size.y - 46.0:
			continue
		draw_set_transform(p, region[2], Vector2.ONE)
		_text(region[0], Vector2(-w * 0.5, 0), fs,
			Color(0.38, 0.28, 0.15, 0.62))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_labels() -> void:
	# Enemy / loot dots under labels.
	for pt in points:
		if pt.kind == "enemy":
			var p := _w2s(pt.w)
			if _on_screen(p, 8.0):
				draw_circle(p, 3.4, Color(0.75, 0.18, 0.14, 0.9))
				draw_arc(p, 3.4, 0, TAU, 12, Color(0.4, 0.08, 0.06, 0.8),
					1.0, true)
		elif pt.kind == "loot":
			var p := _w2s(pt.w)
			if _on_screen(p, 8.0):
				draw_circle(p, 2.6, Color(0.85, 0.62, 0.15, 0.9))
	# Collision-avoiding labels: try offsets in order, keep inside the map,
	# never stack two labels; YOU is placed last with priority halo.
	var placed: Array = []
	var items: Array = []
	for pt in points:
		if pt.kind in ["enemy", "loot"]:
			continue
		items.append(pt)
	for pt in items:
		var p := _w2s(pt.w)
		if not _on_screen(p, 60.0):
			continue
		var fs := 19 if pt.kind in ["town", "palace"] else 17
		var label: String = pt.label
		var w := _text_w(label, fs)
		var lift := 68.0 if pt.kind in ["palace", "tree", "tower", "ruin"] else 42.0
		var offsets := [Vector2(-w * 0.5, -lift), Vector2(-w * 0.5, 44),
			Vector2(22, 6), Vector2(-w - 22, 6),
			Vector2(-w * 0.5, -lift - 24.0), Vector2(-w * 0.5, 68),
			Vector2(22, -30), Vector2(-w - 22, -30)]
		var chosen := Rect2()
		var found := false
		for off in offsets:
			var rect := Rect2(p + off - Vector2(4, fs), Vector2(w + 8, fs + 8))
			if rect.position.x < 14 or rect.position.y < 52 \
					or rect.end.x > size.x - 14 or rect.end.y > size.y - 14:
				continue
			var clash := false
			for other in placed:
				if rect.intersects(other):
					clash = true
					break
			if not clash:
				chosen = rect
				found = true
				break
		if not found:
			continue
		placed.append(chosen)
		_text(label, chosen.position + Vector2(4, fs), fs,
			Color(0.30, 0.20, 0.10))
	# YOU marker + label (never buried under a settlement label).
	var you := _w2s(player_pos)
	draw_circle(you, 13.0, Color(1, 1, 1, 0.35))
	draw_arc(you, 13.0, 0, TAU, 28, Color(0.65, 0.12, 0.10), 2.2, true)
	draw_colored_polygon(PackedVector2Array([you + Vector2(0, -11),
		you + Vector2(8, 8), you + Vector2(0, 3), you + Vector2(-8, 8)]),
		Color(0.78, 0.14, 0.12))
	var yw := _text_w("YOU", 16)
	var y_offsets := [Vector2(-yw * 0.5, 34), Vector2(18, 6),
		Vector2(-yw - 18, 6), Vector2(-yw * 0.5, -22)]
	for off in y_offsets:
		var rect := Rect2(you + off - Vector2(4, 16), Vector2(yw + 8, 24))
		if rect.position.x < 12 or rect.end.x > size.x - 12 \
				or rect.position.y < 50 or rect.end.y > size.y - 12:
			continue
		var clash := false
		for other in placed:
			if rect.intersects(other):
				clash = true
				break
		if clash:
			continue
		draw_rect(rect.grow(2), Color(0.96, 0.90, 0.74, 0.85))
		_text("YOU", rect.position + Vector2(4, 16), 16,
			Color(0.62, 0.10, 0.08))
		break


func _draw_cartouche() -> void:
	var title := "Floor 1 — The Floating Kingdom"
	var fs := 27
	var tw := _text_w(title, fs)
	var bw := tw + 90.0
	var c := Vector2(size.x * 0.5, 34)
	# Ribbon banner with folded ends.
	for side in [-1.0, 1.0]:
		var fold := PackedVector2Array([
			c + Vector2(side * bw * 0.5, -16), c + Vector2(side * (bw * 0.5 + 34), -8),
			c + Vector2(side * (bw * 0.5 + 22), 8), c + Vector2(side * (bw * 0.5 + 34), 24),
			c + Vector2(side * bw * 0.5, 16)])
		draw_colored_polygon(fold, Color(0.78, 0.66, 0.44))
		draw_polyline(PackedVector2Array([fold[0], fold[1], fold[2], fold[3],
			fold[4]]), INK_SOFT, 1.4, true)
	var banner := Rect2(c - Vector2(bw * 0.5, 21), Vector2(bw, 42))
	draw_rect(banner, Color(0.90, 0.80, 0.58))
	draw_rect(banner, INK_SOFT, false, 1.8)
	draw_rect(banner.grow(-4), Color(0.55, 0.40, 0.22, 0.7), false, 1.0)
	_text(title, c + Vector2(-tw * 0.5, 10), fs, Color(0.32, 0.21, 0.10))


func _draw_compass(p: Vector2, r: float) -> void:
	draw_circle(p, r, Color(0.90, 0.81, 0.60, 0.55))
	draw_arc(p, r, 0, TAU, 40, INK_SOFT, 1.6, true)
	draw_arc(p, r * 0.78, 0, TAU, 36, Color(0.45, 0.34, 0.20, 0.7), 1.0, true)
	for i in 8:
		var a := i * PI / 4.0 - PI / 2.0
		var len := r * (0.95 if i % 2 == 0 else 0.62)
		var tip := p + Vector2(cos(a), sin(a)) * len
		var side := Vector2(-sin(a), cos(a)) * r * 0.14
		draw_colored_polygon(PackedVector2Array([p + side, tip, p]),
			Color(0.30, 0.21, 0.12))
		draw_colored_polygon(PackedVector2Array([p - side, tip, p]),
			Color(0.88, 0.79, 0.58))
	draw_circle(p, 3.5, INK)
	_text("N", p + Vector2(-7, -r - 8), 22, INK)


func _draw_legend() -> void:
	var box := Rect2(Vector2(20, size.y - 162), Vector2(196, 142))
	draw_rect(box, Color(0.88, 0.78, 0.56, 0.92))
	draw_rect(box, INK_SOFT, false, 1.6)
	draw_rect(box.grow(-4), Color(0.55, 0.40, 0.22, 0.65), false, 1.0)
	_text("LEGEND", box.position + Vector2(14, 24), 15, INK)
	var rows := [["town", "Settlement"], ["palace", "Aurelion Palace"],
		["gate", "Boss Gate"], ["tree", "World-Tree"], ["waypoint", "Waypoint"]]
	for i in rows.size():
		var y := box.position.y + 46 + i * 19
		var saved := map_scale
		map_scale = 0.55
		var icon_pos := Vector2(box.position.x + 26, y - 2)
		draw_set_transform(icon_pos, 0.0, Vector2(0.52, 0.52))
		_draw_icon(rows[i][0], Vector2.ZERO)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		map_scale = saved
		_text(rows[i][1], Vector2(box.position.x + 52, y + 2), 14, INK_SOFT)


func _draw_scale_bar() -> void:
	var seg := 100.0 * map_scale
	var origin := Vector2(size.x - 36 - seg * 2.0, size.y - 34)
	draw_rect(Rect2(origin + Vector2(-14, -24), Vector2(seg * 2.0 + 28, 40)),
		Color(0.88, 0.78, 0.56, 0.88))
	draw_rect(Rect2(origin + Vector2(-14, -24), Vector2(seg * 2.0 + 28, 40)),
		INK_SOFT, false, 1.2)
	for i in 2:
		var rect := Rect2(origin + Vector2(seg * i, 0), Vector2(seg, 7))
		draw_rect(rect, INK if i == 0 else Color(0.94, 0.89, 0.74))
		draw_rect(rect, INK, false, 1.2)
	_text("0", origin + Vector2(-3, -6), 13, INK_SOFT)
	_text("100m", origin + Vector2(seg - 16, -6), 13, INK_SOFT)
	_text("200m", origin + Vector2(seg * 2.0 - 18, -6), 13, INK_SOFT)


func _draw_dragon(p: Vector2, s: float) -> void:
	# Ink margin doodle: winged serpent silhouette.
	var body := PackedVector2Array()
	for i in 17:
		var t := float(i) / 16.0
		body.append(p + Vector2((t - 0.5) * s * 2.4,
			sin(t * PI * 1.6) * s * 0.28))
	draw_polyline(body, Color(0.30, 0.22, 0.14, 0.85), 3.0, true)
	for side in [-1.0, 1.0]:
		var wing := PackedVector2Array([p + Vector2(side * s * 0.1, -s * 0.1),
			p + Vector2(side * s * 1.15, -s * 0.95),
			p + Vector2(side * s * 0.75, -s * 0.25),
			p + Vector2(side * s * 1.0, -s * 0.05),
			p + Vector2(side * s * 0.35, s * 0.12)])
		draw_colored_polygon(wing, Color(0.38, 0.28, 0.17, 0.55))
	var head := body[body.size() - 1]
	draw_colored_polygon(PackedVector2Array([head + Vector2(-4, -5),
		head + Vector2(14, 0), head + Vector2(-4, 6)]),
		Color(0.30, 0.22, 0.14, 0.9))


func _draw_full() -> void:
	_draw_parchment(Rect2(Vector2.ZERO, size))
	_draw_terrain()
	_draw_region_names()
	for pt in points:
		if pt.kind in ["enemy", "loot"]:
			continue
		var p := _w2s(pt.w)
		if _on_screen(p, 50.0):
			_draw_icon(pt.kind, p)
	_draw_labels()
	# Margin doodles + furniture.
	_draw_dragon(Vector2(120, 92), 30.0)
	_draw_cartouche()
	_draw_compass(Vector2(size.x - 74, 104), 40.0)
	_draw_legend()
	_draw_scale_bar()
	# Decorative double border with corner diamonds.
	draw_rect(Rect2(Vector2(8, 8), size - Vector2(16, 16)), INK, false, 2.6)
	draw_rect(Rect2(Vector2(15, 15), size - Vector2(30, 30)),
		Color(0.45, 0.33, 0.19), false, 1.2)
	for corner in [Vector2(8, 8), Vector2(size.x - 8, 8),
			Vector2(8, size.y - 8), Vector2(size.x - 8, size.y - 8)]:
		var d := 7.0
		draw_colored_polygon(PackedVector2Array([corner + Vector2(0, -d),
			corner + Vector2(d, 0), corner + Vector2(0, d),
			corner + Vector2(-d, 0)]), Color(0.62, 0.44, 0.20))


func _draw_minimap() -> void:
	var c := size * 0.5
	var r := size.x * 0.5 - 3.0
	# Parchment disc with painted tint.
	draw_circle(c, r, Color(0.76, 0.67, 0.48))
	draw_circle(c + Vector2(-r * 0.3, -r * 0.25), r * 0.72,
		Color(0.55, 0.62, 0.38, 0.55))
	draw_circle(c + Vector2(r * 0.35, r * 0.4), r * 0.62,
		Color(0.78, 0.64, 0.38, 0.45))
	# Forest + river + roads in range (clipped to the disc by distance).
	for tree in _forest:
		var p := _w2s(Vector2(tree.x, tree.y))
		if p.distance_to(c) < r - 8.0:
			_draw_tree(p, 6.5, tree.z)
	var river_pts := PackedVector2Array()
	for w in RIVER:
		var p := _w2s(w)
		if p.distance_to(c) < r + 30.0:
			river_pts.append(c + (p - c).limit_length(r - 4.0))
	if river_pts.size() > 1:
		draw_polyline(river_pts, Color(0.45, 0.62, 0.68, 0.9), 6.0, true)
	for road in ROADS:
		var pts := PackedVector2Array()
		for i in 17:
			var t := float(i) / 16.0
			var w: Vector2 = road[0].lerp(road[2], t).lerp(
				road[2].lerp(road[1], t), t)
			var p := _w2s(w)
			if p.distance_to(c) < r + 20.0:
				pts.append(c + (p - c).limit_length(r - 4.0))
		if pts.size() > 1:
			draw_polyline(pts, Color(0.50, 0.38, 0.22, 0.75), 2.4, true)
	# Markers.
	for pt in points:
		var p := _w2s(pt.w)
		var off := p - c
		var clamped := c + off.limit_length(r - 13.0)
		match pt.kind:
			"enemy":
				draw_circle(clamped, 3.6, Color(0.78, 0.18, 0.14))
				draw_arc(clamped, 3.6, 0, TAU, 12,
					Color(0.4, 0.08, 0.06, 0.85), 1.0, true)
			"loot":
				draw_circle(clamped, 2.6, Color(0.85, 0.62, 0.15))
			"waypoint":
				var d := 7.0
				draw_colored_polygon(PackedVector2Array([
					clamped + Vector2(0, -d), clamped + Vector2(d * 0.6, 0),
					clamped + Vector2(0, d), clamped + Vector2(-d * 0.6, 0)]),
					Color(0.08, 0.62, 0.62))
			"gate":
				draw_arc(clamped, 6.0, 0, TAU, 18, Color(0.20, 0.45, 0.75),
					2.4, true)
				draw_circle(clamped, 2.6, Color(0.35, 0.65, 1.0))
			_:
				var d := 6.0
				draw_colored_polygon(PackedVector2Array([
					clamped + Vector2(0, -d), clamped + Vector2(d, 0),
					clamped + Vector2(0, d), clamped + Vector2(-d, 0)]),
					Color(0.55, 0.38, 0.14))
				draw_circle(clamped, 2.0, Color(0.95, 0.85, 0.55))
	# Player arrow.
	var arrow := PackedVector2Array([Vector2(0, -13), Vector2(8, 9),
		Vector2(0, 4), Vector2(-8, 9)])
	var rotated := PackedVector2Array()
	for v in arrow:
		rotated.append(c + v.rotated(facing))
	draw_colored_polygon(rotated, Color(0.96, 0.92, 0.80))
	draw_polyline(PackedVector2Array([rotated[0], rotated[1], rotated[2],
		rotated[3], rotated[0]]), Color(0.35, 0.22, 0.10), 1.6, true)
	# Ink rings + north.
	draw_arc(c, r, 0, TAU, 56, Color(0.30, 0.21, 0.12), 4.0, true)
	draw_arc(c, r - 6.0, 0, TAU, 52, Color(0.62, 0.46, 0.24), 1.6, true)
	draw_circle(c + Vector2(0, -r + 16), 11.0, Color(0.90, 0.81, 0.60, 0.9))
	draw_arc(c + Vector2(0, -r + 16), 11.0, 0, TAU, 20, INK_SOFT, 1.2, true)
	_text("N", c + Vector2(-6, -r + 22), 16, Color(0.30, 0.21, 0.12))
