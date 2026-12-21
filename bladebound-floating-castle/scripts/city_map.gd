extends Control
## Watabou-STYLE settlement map (original implementation; no Watabou
## code/assets): a seeded procedural Floor 1 town plan on parchment —
## dense inked building footprints packed along winding streets, a
## thick black towered city wall with gates, a meandering river with
## bridges, hatched fields outside the walls, curved serif district
## labels, compass rose, scale bar and title cartouche.
##
## The static plan is baked once per settlement into a 2x texture
## (static cache), so in-game it costs one blit + the player marker.
## Until the bake lands the same drawing runs procedurally, so the
## map is never blank. API: set_settlement(name), ensure_baked(),
## player_design (Vector2 in 1140x600 design space, INF = hidden),
## stats {buildings, towers, fields, bridges, streets}.

const UiKitRef = preload("res://scripts/ui_kit.gd")

const DESIGN := Vector2(1140, 600)
const BAKE_SCALE := 2.0
const INK := Color(0.16, 0.12, 0.08)
const INK_SOFT := Color(0.34, 0.26, 0.16)
const PARCH := Color(0.86, 0.76, 0.57)
const STREET := Color(0.93, 0.86, 0.68)

const SETTLEMENTS := {
	"Emberfall": {"seed": 1101, "sub": "Town of the First Step",
		"districts": ["OLD TOWN", "TEMPLE CLOSE", "SMITHS' ROW",
			"MARKET WARD", "RIVERFRONT", "GATE WARD", "MILL QUARTER"]},
	"Wheatmere": {"seed": 2207, "sub": "Village of the Golden Mere",
		"districts": ["GRANARY ROW", "MILLERS' CLOSE", "THRESHING YARD",
			"MARKET WARD", "RIVERFRONT", "SOUTH GATE", "FERRY QUARTER"]},
	"Pinehollow": {"seed": 3313, "sub": "Homes Beneath the Hollow Pine",
		"districts": ["PINE SHADE", "WOODCUTTERS' ROW", "ROOT CLOSE",
			"MARKET WARD", "RIVERFRONT", "GATE WARD", "SAWMILL QUARTER"]},
	"Millbrook": {"seed": 4421, "sub": "Where the River Turns the Wheel",
		"districts": ["OLD TOWN", "WHEELWRIGHTS' ROW", "TEMPLE CLOSE",
			"MARKET WARD", "RIVERFRONT", "BRIDGE WARD", "MILL QUARTER"]},
}
const ORDER := ["Emberfall", "Wheatmere", "Pinehollow", "Millbrook"]

var settlement_name := "Emberfall"
var seed_value := 1101
var player_design := Vector2.INF
var stats := {}

static var _tex_cache := {}

var _tex: Texture2D
var _baking := false
var _bake_pending := false
var _xform := Transform2D.IDENTITY
var _font_title: Font
var _font_serif: Font
var _font_italic: Font

# Generated plan (design space).
var _wall: PackedVector2Array = []
var _towers: Array = []        # {p, r}
var _gates: Array = []         # {p, angle, name}
var _river: PackedVector2Array = []
var _streets: Array = []       # {pts, w, artery}
var _bridges: Array = []       # {p, angle}
var _buildings: Array = []     # {poly, fill, ridge_a, ridge_b, civic}
var _fields: Array = []        # {poly, fill, hatch_angle}
var _trees: Array = []         # Vector3(x, y, r)
var _plaza := Vector2(500, 302)
var _center := Vector2(535, 305)


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	_font_title = UiKitRef.title_font(700)
	_font_serif = UiKitRef.serif_font()
	_font_italic = UiKitRef.serif_font(true)
	_generate()


func set_settlement(name: String) -> void:
	if not SETTLEMENTS.has(name):
		return
	settlement_name = name
	seed_value = int(SETTLEMENTS[name]["seed"])
	_tex = _tex_cache.get(name)
	_generate()
	queue_redraw()
	if visible:
		ensure_baked()


func next_settlement() -> String:
	var i := ORDER.find(settlement_name)
	set_settlement(ORDER[(i + 1) % ORDER.size()])
	return settlement_name


## Bake the static plan to a texture (once per settlement, cached).
func ensure_baked() -> void:
	if _tex != null:
		return
	if _baking:
		_bake_pending = true
		return
	_baking = true
	var vp := SubViewport.new()
	vp.size = Vector2i(DESIGN * BAKE_SCALE)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.gui_disable_input = true
	var baker := _Baker.new()
	baker.owner_map = self
	baker.size = DESIGN * BAKE_SCALE
	baker.mouse_filter = MOUSE_FILTER_IGNORE
	vp.add_child(baker)
	add_child(vp)
	baker.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	_baking = false
	if img != null and not img.is_empty():
		img.generate_mipmaps()
		_tex = ImageTexture.create_from_image(img)
		_tex_cache[settlement_name] = _tex
		print("[city-map] baked ", settlement_name, " seed=", seed_value,
			" ", stats)
	queue_redraw()
	if _bake_pending:
		_bake_pending = false
		ensure_baked()


class _Baker:
	extends Control
	var owner_map: Control

	func _draw() -> void:
		if owner_map != null:
			owner_map._draw_baked(self)


func _draw_baked(ci: CanvasItem) -> void:
	_xform = Transform2D(0.0, Vector2(BAKE_SCALE, BAKE_SCALE), 0.0,
		Vector2.ZERO)
	ci.draw_set_transform_matrix(_xform)
	_draw_all(ci)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	_xform = Transform2D.IDENTITY


func _draw() -> void:
	if _tex != null:
		draw_texture_rect(_tex, Rect2(Vector2.ZERO, size), false)
	else:
		# Procedural fallback, scaled from design space to our rect.
		var s := size / DESIGN
		_xform = Transform2D(0.0, s, 0.0, Vector2.ZERO)
		draw_set_transform_matrix(_xform)
		_draw_all(self)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		_xform = Transform2D.IDENTITY
	if player_design != Vector2.INF:
		var p := player_design / DESIGN * size
		draw_circle(p, 9.0, Color(0.75, 0.16, 0.12, 0.25))
		draw_circle(p, 5.0, Color(0.78, 0.18, 0.13))
		draw_arc(p, 5.0, 0, TAU, 20, Color(0.98, 0.94, 0.84), 1.8, true)
		if _font_serif:
			draw_string_outline(_font_serif, p + Vector2(9, 4), "You",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4,
				Color(0.95, 0.90, 0.74, 0.9))
			draw_string(_font_serif, p + Vector2(9, 4), "You",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)


# ------------------------------------------------------------------
# Procedural generation (seeded, deterministic per settlement)
# ------------------------------------------------------------------

func _generate() -> void:
	var t0 := Time.get_ticks_msec()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_wall.clear()
	_towers.clear()
	_gates.clear()
	_streets.clear()
	_bridges.clear()
	_buildings.clear()
	_fields.clear()
	_trees.clear()
	_plaza = _center + Vector2(rng.randf_range(-25, 15),
		rng.randf_range(-12, 12))

	# Irregular wall blob: polar radius with seeded sine harmonics.
	var phases := [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
	var radii := Vector2(rng.randf_range(385, 415), rng.randf_range(222, 240))
	var wall_pts := 72
	for i in wall_pts:
		var a := TAU * float(i) / wall_pts
		var wob := 1.0 + 0.08 * sin(a * 3.0 + phases[0]) \
			+ 0.055 * sin(a * 5.0 + phases[1]) \
			+ 0.025 * sin(a * 8.0 + phases[2])
		_wall.append(_center + Vector2(cos(a) * radii.x,
			sin(a) * radii.y) * wob)
	# Towers along the wall, slightly irregular spacing.
	var ti := 0
	while ti < wall_pts:
		_towers.append({"p": _wall[ti], "r": rng.randf_range(9.5, 13.0)})
		ti += rng.randi_range(4, 6)
	# Gates at fixed bearings (W, N, S, E across the river).
	var gate_defs := [[PI, "West Gate"], [-PI * 0.52, "North Gate"],
		[PI * 0.46, "South Gate"], [0.06, "River Gate"]]
	for gd in gate_defs:
		var gp := _wall_point_at(float(gd[0]))
		_gates.append({"p": gp, "angle": float(gd[0]), "name": gd[1]})

	# River: meander down the eastern third (Catmull-Rom sampled).
	var river_ctrl := [
		Vector2(690 + rng.randf_range(-30, 30), -30),
		Vector2(790 + rng.randf_range(-25, 25), 105),
		Vector2(725 + rng.randf_range(-25, 25), 225),
		Vector2(820 + rng.randf_range(-25, 25), 350),
		Vector2(745 + rng.randf_range(-25, 25), 475),
		Vector2(845 + rng.randf_range(-30, 30), 630)]
	_river = _catmull(river_ctrl, 14)

	# Streets: gate arteries to the plaza, ring streets, spokes.
	for g in _gates:
		var gp: Vector2 = g["p"]
		var mid1 := gp.lerp(_plaza, 0.34) + Vector2(
			rng.randf_range(-38, 38), rng.randf_range(-30, 30))
		var mid2 := gp.lerp(_plaza, 0.68) + Vector2(
			rng.randf_range(-30, 30), rng.randf_range(-24, 24))
		_streets.append({"pts": _catmull([gp, mid1, mid2, _plaza], 12),
			"w": 13.0, "artery": true})
		# Road continuing outside the gate to the map edge.
		var out_dir := Vector2(cos(g["angle"]), sin(g["angle"]))
		var out_end := gp + out_dir * 260.0 + Vector2(
			rng.randf_range(-40, 40), rng.randf_range(-30, 30))
		_streets.append({"pts": _catmull([gp,
			gp + out_dir * 90.0, out_end], 8), "w": 10.0, "artery": true})
	for ring in [0.40, 0.63, 0.84]:
		var pts := PackedVector2Array()
		var rp := [rng.randf() * TAU, rng.randf() * TAU]
		for i in 65:
			var a := TAU * float(i % 64) / 64.0
			var wob := 1.0 + 0.07 * sin(a * 3.0 + rp[0]) \
				+ 0.05 * sin(a * 6.0 + rp[1])
			pts.append(_plaza + Vector2(cos(a) * radii.x,
				sin(a) * radii.y) * ring * wob)
		_streets.append({"pts": pts, "w": 9.0 if ring > 0.5 else 8.0,
			"artery": false})
	for s in 9:
		var a := TAU * float(s) / 9.0 + rng.randf_range(-0.12, 0.12)
		var end := _plaza + Vector2(cos(a) * radii.x,
			sin(a) * radii.y) * rng.randf_range(0.80, 0.94)
		var mid := _plaza.lerp(end, 0.5) + Vector2(cos(a + PI / 2),
			sin(a + PI / 2)) * rng.randf_range(-26, 26)
		_streets.append({"pts": _catmull([_plaza, mid, end], 10),
			"w": 7.5, "artery": false})

	# Bridges where streets cross the river.
	for st in _streets:
		var pts: PackedVector2Array = st["pts"]
		for i in pts.size() - 1:
			for j in _river.size() - 1:
				var hit = Geometry2D.segment_intersects_segment(
					pts[i], pts[i + 1], _river[j], _river[j + 1])
				if hit != null:
					var ang := (pts[i + 1] - pts[i]).angle()
					var dup := false
					for b in _bridges:
						if (b["p"] as Vector2).distance_to(hit) < 46.0:
							dup = true
					if not dup:
						_bridges.append({"p": hit, "angle": ang})

	_gen_fields(rng)
	_gen_buildings(rng)
	_gen_trees(rng)
	stats = {"gen_ms": Time.get_ticks_msec() - t0, "buildings": _buildings.size(), "towers": _towers.size(),
		"fields": _fields.size(), "bridges": _bridges.size(),
		"streets": _streets.size(), "trees": _trees.size()}


func _wall_point_at(angle: float) -> Vector2:
	var best := _wall[0]
	var best_d := INF
	for p in _wall:
		var d := absf(angle_difference(angle, (p - _center).angle()))
		if d < best_d:
			best_d = d
			best = p
	return best


func _catmull(ctrl: Array, steps_per: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	if ctrl.size() < 2:
		return out
	var pts: Array = [ctrl[0] * 2.0 - ctrl[1]]
	pts.append_array(ctrl)
	pts.append(ctrl[ctrl.size() - 1] * 2.0 - ctrl[ctrl.size() - 2])
	for i in range(1, pts.size() - 2):
		for s in steps_per:
			var t := float(s) / steps_per
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((pts[i] * 2.0)
				+ (pts[i + 1] - pts[i - 1]) * t
				+ (pts[i - 1] * 2.0 - pts[i] * 5.0 + pts[i + 1] * 4.0
					- pts[i + 2]) * t2
				+ (pts[i + 2] - pts[i - 1] + (pts[i] - pts[i + 1]) * 3.0)
					* t3))
	out.append(ctrl[ctrl.size() - 1])
	return out


func _inside_wall(p: Vector2, shrink := 1.0) -> bool:
	if shrink == 1.0:
		return Geometry2D.is_point_in_polygon(p, _wall)
	var poly := PackedVector2Array()
	for w in _wall:
		poly.append(_center + (w - _center) * shrink)
	return Geometry2D.is_point_in_polygon(p, poly)


func _dist_to_polyline(p: Vector2, pts: PackedVector2Array) -> float:
	var best := INF
	for i in pts.size() - 1:
		var ab := pts[i + 1] - pts[i]
		var t := clampf((p - pts[i]).dot(ab)
			/ maxf(0.001, ab.length_squared()), 0.0, 1.0)
		best = minf(best, p.distance_to(pts[i] + ab * t))
	return best


func _gen_fields(rng: RandomNumberGenerator) -> void:
	# Hatched patchwork outside the walls, in rotated strips.
	var fills := [Color(0.78, 0.66, 0.40, 0.55), Color(0.66, 0.64, 0.40, 0.55),
		Color(0.72, 0.58, 0.36, 0.55), Color(0.60, 0.62, 0.42, 0.55)]
	var tries := 0
	while _fields.size() < 28 and tries < 380:
		tries += 1
		var c := Vector2(rng.randf_range(40, 1100), rng.randf_range(35, 565))
		if _inside_wall(c, 1.10) or _dist_to_polyline(c, _river) < 70.0:
			continue
		var rot := rng.randf_range(-0.5, 0.5) \
			+ (PI / 2.0 if rng.randf() < 0.35 else 0.0)
		var hw := rng.randf_range(36, 64)
		var hh := rng.randf_range(20, 38)
		var poly := PackedVector2Array()
		for corner in [Vector2(-hw, -hh), Vector2(hw, -hh),
				Vector2(hw, hh), Vector2(-hw, hh)]:
			poly.append(c + corner.rotated(rot))
		var overlap := false
		for f in _fields:
			if Geometry2D.intersect_polygons(poly, f["poly"]).size() > 0:
				overlap = true
				break
		if overlap:
			continue
		_fields.append({"poly": poly,
			"fill": fills[rng.randi() % fills.size()],
			"hatch": rot + rng.randf_range(-0.25, 0.25)})


func _gen_trees(rng: RandomNumberGenerator) -> void:
	var tries := 0
	while _trees.size() < 210 and tries < 1600:
		tries += 1
		var p := Vector2(rng.randf_range(30, 1110), rng.randf_range(30, 570))
		if _inside_wall(p, 1.03):
			continue
		if _dist_to_polyline(p, _river) < 24.0:
			continue
		var on_field := false
		for f in _fields:
			if Geometry2D.is_point_in_polygon(p, f["poly"]):
				on_field = true
				break
		if on_field:
			continue
		_trees.append(Vector3(p.x, p.y, rng.randf_range(4.5, 8.5)))


func _gen_buildings(rng: RandomNumberGenerator) -> void:
	# Street sample hash: position + tangent, for clearance + alignment.
	var cell := 18.0
	var street_hash := {}
	for st in _streets:
		var pts: PackedVector2Array = st["pts"]
		var half_w := float(st["w"]) * 0.5
		for i in pts.size() - 1:
			var seg := pts[i + 1] - pts[i]
			var n := maxi(1, int(seg.length() / 9.0))
			for s in n:
				var p := pts[i] + seg * (float(s) / n)
				var key := Vector2i(floori(p.x / cell), floori(p.y / cell))
				if not street_hash.has(key):
					street_hash[key] = []
				street_hash[key].append([p, seg.angle(), half_w])
	var occupied := {}
	var fills := [Color(0.92, 0.84, 0.66), Color(0.89, 0.78, 0.58),
		Color(0.85, 0.72, 0.52), Color(0.94, 0.87, 0.72),
		Color(0.82, 0.68, 0.50), Color(0.88, 0.74, 0.60)]
	var civic_fills := [Color(0.78, 0.62, 0.44), Color(0.70, 0.58, 0.46)]
	var tries := 0
	while _buildings.size() < 1200 and tries < 20000:
		tries += 1
		var p := Vector2(rng.randf_range(120, 960), rng.randf_range(70, 545))
		var ell := Vector2((p.x - _center.x) / 400.0,
			(p.y - _center.y) / 232.0).length()
		if ell > 1.02 or (ell > 0.84 and not _inside_wall(p, 0.965)):
			continue
		if p.distance_to(_plaza) < 52.0:
			continue
		if p.x > 600.0 and _dist_to_polyline(p, _river) < 30.0:
			continue
		var density := lerpf(1.0, 0.72,
			clampf(p.distance_to(_plaza) / 420.0, 0.0, 1.0))
		if rng.randf() > density:
			continue
		# Nearest street sample (3x3 cells): clearance + orientation.
		var key := Vector2i(floori(p.x / cell), floori(p.y / cell))
		var near_d := INF
		var near_ang := (p - _plaza).angle() + PI / 2.0
		var clear := 0.0
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for smp in street_hash.get(key + Vector2i(dx, dy), []):
					var d: float = p.distance_to(smp[0])
					if d < near_d:
						near_d = d
						near_ang = smp[1]
						clear = smp[2]
		if near_d < clear + 5.0:
			continue
		var civic := p.distance_to(_plaza) < 130.0 and rng.randf() < 0.10
		var w := rng.randf_range(26, 38) if civic \
			else rng.randf_range(11.5, 20)
		var h := rng.randf_range(17, 25) if civic \
			else rng.randf_range(8, 13)
		# Occupancy: no other centre within the footprint's reach.
		var okey := Vector2i(floori(p.x / 22.0), floori(p.y / 22.0))
		var blocked := false
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for q in occupied.get(okey + Vector2i(dx, dy), []):
					if p.distance_to(q[0]) < (w + q[1]) * 0.34:
						blocked = true
		if blocked:
			continue
		if not occupied.has(okey):
			occupied[okey] = []
		occupied[okey].append([p, w])
		var ang := near_ang + rng.randf_range(-0.10, 0.10)
		if rng.randf() < 0.22:
			ang += PI / 2.0
		var dir := Vector2(cos(ang), sin(ang))
		var nor := Vector2(-dir.y, dir.x)
		var poly := PackedVector2Array()
		if rng.randf() < 0.16 and not civic:
			# L-shaped footprint.
			var local := [Vector2(-0.5, -0.5), Vector2(0.5, -0.5),
				Vector2(0.5, 0.05), Vector2(0.12, 0.05),
				Vector2(0.12, 0.5), Vector2(-0.5, 0.5)]
			for lc in local:
				poly.append(p + dir * lc.x * w + nor * lc.y * h)
		else:
			for lc in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5),
					Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
				poly.append(p + dir * lc.x * w + nor * lc.y * h)
		_buildings.append({"poly": poly,
			"fill": civic_fills[rng.randi() % civic_fills.size()] if civic
				else fills[rng.randi() % fills.size()],
			"ridge_a": p - dir * w * 0.38, "ridge_b": p + dir * w * 0.38,
			"civic": civic})
	# Landmarks: temple north of plaza, market hall, mill on the river.
	_add_landmark(_plaza + Vector2(-95, -105), 46, 30, 0.12,
		Color(0.72, 0.64, 0.52))
	_add_landmark(_plaza + Vector2(88, 62), 52, 28, -0.08,
		Color(0.76, 0.60, 0.42))
	var mill_p := _river[int(_river.size() / 3.0)] + Vector2(-46, 6)
	_add_landmark(mill_p, 34, 26, 0.3, Color(0.70, 0.56, 0.44))


func _add_landmark(p: Vector2, w: float, h: float, ang: float,
		fill: Color) -> void:
	var dir := Vector2(cos(ang), sin(ang))
	var nor := Vector2(-dir.y, dir.x)
	var poly := PackedVector2Array()
	for lc in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5),
			Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		poly.append(p + dir * lc.x * w + nor * lc.y * h)
	_buildings.append({"poly": poly, "fill": fill,
		"ridge_a": p - dir * w * 0.4, "ridge_b": p + dir * w * 0.4,
		"civic": true})


# ------------------------------------------------------------------
# Drawing (design space; _xform carries bake/fallback scaling)
# ------------------------------------------------------------------

func _draw_all(ci: CanvasItem) -> void:
	if not _font_title:
		_font_title = UiKitRef.title_font(700)
		_font_serif = UiKitRef.serif_font()
		_font_italic = UiKitRef.serif_font(true)
	_draw_parchment(ci)
	_draw_fields(ci)
	_draw_trees(ci)
	# City ground wash inside the wall.
	ci.draw_colored_polygon(_wall, Color(0.90, 0.81, 0.62, 0.85))
	_draw_river(ci)
	_draw_streets(ci)
	_draw_bridges(ci)
	_draw_buildings(ci)
	_draw_plaza(ci)
	_draw_wall(ci)
	_draw_labels(ci)
	_draw_furniture(ci)


func _draw_parchment(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, DESIGN), PARCH)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7 + 13
	for i in 7:
		var t := float(i) / 7.0
		ci.draw_rect(Rect2(0, DESIGN.y * t, DESIGN.x, DESIGN.y / 7.0 + 1),
			Color(0.82 - t * 0.07, 0.70 - t * 0.06, 0.50 - t * 0.04, 0.32))
	for i in 12:
		var c := Vector2(rng.randf() * DESIGN.x, rng.randf() * DESIGN.y)
		var r := rng.randf_range(45, 140)
		ci.draw_circle(c, r, Color(0.66, 0.52, 0.33, 0.09))
		ci.draw_arc(c, r * 0.92, 0, TAU, 36, Color(0.55, 0.42, 0.24, 0.10),
			2.0, true)
	for i in 2200:
		var gp := Vector2(rng.randf() * DESIGN.x, rng.randf() * DESIGN.y)
		var gc := Color(0.52, 0.42, 0.26, rng.randf_range(0.04, 0.11)) \
			if rng.randf() < 0.7 else Color(0.97, 0.92, 0.78, 0.07)
		ci.draw_rect(Rect2(gp, Vector2(1.4, 1.4)), gc)
	for i in 9:
		var inset := float(i) * 3.0
		ci.draw_rect(Rect2(Vector2(inset, inset),
			DESIGN - Vector2(inset, inset) * 2),
			Color(0.30, 0.20, 0.10, 0.05 + float(i) * 0.012), false, 3.0)


func _draw_fields(ci: CanvasItem) -> void:
	for f in _fields:
		var poly: PackedVector2Array = f["poly"]
		ci.draw_colored_polygon(poly, f["fill"])
		# Furrow hatching: lines parallel to the hatch angle, clipped
		# to the quad by intersecting with its edges.
		var dir := Vector2(cos(f["hatch"]), sin(f["hatch"]))
		var nor := Vector2(-dir.y, dir.x)
		var centre := Vector2.ZERO
		for p in poly:
			centre += p
		centre /= poly.size()
		var extent := 0.0
		for p in poly:
			extent = maxf(extent, absf((p - centre).dot(nor)))
		var off := -extent
		while off <= extent:
			var a := centre + nor * off - dir * 220.0
			var b := centre + nor * off + dir * 220.0
			var hits: Array = []
			for i in poly.size():
				var hit = Geometry2D.segment_intersects_segment(
					a, b, poly[i], poly[(i + 1) % poly.size()])
				if hit != null:
					hits.append(hit)
			if hits.size() >= 2:
				ci.draw_line(hits[0], hits[1],
					Color(0.42, 0.34, 0.18, 0.38), 1.1, true)
			off += 7.0
		var outline := poly.duplicate()
		outline.append(poly[0])
		ci.draw_polyline(outline, Color(0.40, 0.31, 0.17, 0.65), 1.4, true)


func _draw_trees(ci: CanvasItem) -> void:
	for t in _trees:
		var p := Vector2(t.x, t.y)
		ci.draw_circle(p, t.z, Color(0.42, 0.48, 0.32, 0.75))
		ci.draw_arc(p, t.z, 0, TAU, 14, Color(0.28, 0.34, 0.22, 0.7),
			1.1, true)
		ci.draw_circle(p + Vector2(-t.z * 0.25, -t.z * 0.25), t.z * 0.4,
			Color(0.55, 0.60, 0.40, 0.7))


func _draw_river(ci: CanvasItem) -> void:
	ci.draw_polyline(_river, Color(0.60, 0.52, 0.36), 34.0, true)
	ci.draw_polyline(_river, Color(0.46, 0.58, 0.61), 27.0, true)
	ci.draw_polyline(_river, Color(0.62, 0.73, 0.74, 0.8), 15.0, true)
	# Bank hatching ticks + flow marks.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 3 + 5
	for i in range(0, _river.size() - 1, 2):
		var seg := _river[i + 1] - _river[i]
		var nor := Vector2(-seg.y, seg.x).normalized()
		for side in [-1.0, 1.0]:
			var base: Vector2 = _river[i] + nor * side * 17.0
			ci.draw_line(base, base + nor * side * 6.0,
				Color(0.36, 0.42, 0.40, 0.55), 1.2, true)
		if i % 6 == 0:
			var fp := _river[i] + nor * rng.randf_range(-6, 6)
			ci.draw_arc(fp, 7.0, PI * 1.1, PI * 1.9, 8,
				Color(0.88, 0.93, 0.92, 0.6), 1.4, true)


func _draw_streets(ci: CanvasItem) -> void:
	for pass_i in 2:
		for st in _streets:
			var w := float(st["w"])
			if pass_i == 0:
				ci.draw_polyline(st["pts"], Color(0.45, 0.36, 0.22, 0.75),
					w + 2.6, true)
			else:
				ci.draw_polyline(st["pts"], STREET, w, true)
	# Dashed centre line on the arteries.
	for st in _streets:
		if not st["artery"]:
			continue
		var pts: PackedVector2Array = st["pts"]
		for i in range(0, pts.size() - 1, 2):
			ci.draw_line(pts[i], pts[i + 1],
				Color(0.52, 0.40, 0.24, 0.55), 1.2, true)


func _draw_bridges(ci: CanvasItem) -> void:
	for b in _bridges:
		var p: Vector2 = b["p"]
		var dir := Vector2(cos(b["angle"]), sin(b["angle"]))
		var nor := Vector2(-dir.y, dir.x)
		var deck := PackedVector2Array([
			p - dir * 24 - nor * 8, p + dir * 24 - nor * 8,
			p + dir * 24 + nor * 8, p - dir * 24 + nor * 8])
		ci.draw_colored_polygon(deck, Color(0.80, 0.68, 0.48))
		for side in [-8.0, 8.0]:
			ci.draw_line(p - dir * 24 + nor * side,
				p + dir * 24 + nor * side, INK, 2.2, true)
		for i in range(-3, 4):
			ci.draw_line(p + dir * i * 6.0 - nor * 8,
				p + dir * i * 6.0 + nor * 8,
				Color(0.45, 0.34, 0.20, 0.7), 1.3, true)


func _draw_buildings(ci: CanvasItem) -> void:
	for b in _buildings:
		var poly: PackedVector2Array = b["poly"]
		# Soft drop shadow, then footprint, ink outline, roof ridge.
		var shadow := PackedVector2Array()
		for p in poly:
			shadow.append(p + Vector2(2.5, 3.0))
		ci.draw_colored_polygon(shadow, Color(0.35, 0.26, 0.15, 0.28))
		ci.draw_colored_polygon(poly, b["fill"])
		var outline := poly.duplicate()
		outline.append(poly[0])
		ci.draw_polyline(outline, Color(0.20, 0.15, 0.10, 0.92),
			1.7 if b["civic"] else 1.25, true)
		ci.draw_line(b["ridge_a"], b["ridge_b"],
			Color(0.38, 0.28, 0.17, 0.65), 1.2, true)
		if b["civic"]:
			var c: Vector2 = (b["ridge_a"] + b["ridge_b"]) * 0.5
			ci.draw_circle(c, 3.2, Color(0.55, 0.36, 0.18))
			ci.draw_arc(c, 3.2, 0, TAU, 12, INK, 1.1, true)


func _draw_plaza(ci: CanvasItem) -> void:
	ci.draw_circle(_plaza, 38.0, Color(0.94, 0.88, 0.70))
	ci.draw_arc(_plaza, 38.0, 0, TAU, 40, Color(0.45, 0.35, 0.20, 0.8),
		1.8, true)
	ci.draw_arc(_plaza, 29.0, 0, TAU, 36, Color(0.52, 0.42, 0.26, 0.45),
		1.2, true)
	for i in 12:
		var a := TAU * float(i) / 12.0
		ci.draw_line(_plaza + Vector2(cos(a), sin(a)) * 30.0,
			_plaza + Vector2(cos(a), sin(a)) * 37.0,
			Color(0.52, 0.42, 0.26, 0.5), 1.2, true)
	# Fountain.
	ci.draw_circle(_plaza, 11.0, Color(0.52, 0.65, 0.68))
	ci.draw_arc(_plaza, 11.0, 0, TAU, 24, Color(0.30, 0.42, 0.46), 1.8, true)
	ci.draw_circle(_plaza, 3.0, Color(0.90, 0.94, 0.92))


func _draw_wall(ci: CanvasItem) -> void:
	var closed := _wall.duplicate()
	closed.append(_wall[0])
	# Thick black wall with a pale inner parapet line.
	ci.draw_polyline(closed, Color(0.10, 0.09, 0.08), 8.5, true)
	ci.draw_polyline(closed, Color(0.88, 0.80, 0.62, 0.55), 1.4, true)
	# Towers: black discs, parchment core, crenellation ticks.
	for t in _towers:
		var p: Vector2 = t["p"]
		var r := float(t["r"])
		ci.draw_circle(p, r, Color(0.10, 0.09, 0.08))
		ci.draw_circle(p, r * 0.42, Color(0.88, 0.80, 0.62))
		for i in 8:
			var a := TAU * float(i) / 8.0
			ci.draw_line(p + Vector2(cos(a), sin(a)) * r * 0.78,
				p + Vector2(cos(a), sin(a)) * r * 1.02,
				Color(0.88, 0.80, 0.62, 0.8), 1.6, true)
	# Gates: parchment gap in the wall, twin black gate towers, arch.
	for g in _gates:
		var p: Vector2 = g["p"]
		var dir := Vector2(cos(g["angle"]), sin(g["angle"]))
		var nor := Vector2(-dir.y, dir.x)
		ci.draw_line(p - nor * 13.0, p + nor * 13.0, STREET, 10.0, true)
		for side in [-15.0, 15.0]:
			var tp: Vector2 = p + nor * side
			ci.draw_circle(tp, 11.5, Color(0.10, 0.09, 0.08))
			ci.draw_circle(tp, 4.8, Color(0.88, 0.80, 0.62))
		ci.draw_arc(p, 13.0, g["angle"] + PI / 2.0,
			g["angle"] + PI * 1.5, 16, INK, 2.0, true)


func _text(ci: CanvasItem, txt: String, pos: Vector2, font: Font,
		font_size: int, color: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	ci.draw_string_outline(font, pos + Vector2(1, 1), txt, align, -1,
		font_size, 7, Color(0.95, 0.89, 0.73, 0.92))
	ci.draw_string(font, pos, txt, align, -1, font_size, color)


## Letter-spaced serif text along a shallow arc (district labels).
func _curved_text(ci: CanvasItem, txt: String, centre: Vector2,
		font: Font, font_size: int, color: Color, bend: float,
		spacing: float, base_angle: float) -> void:
	var widths: Array = []
	var total := 0.0
	for i in txt.length():
		var w := font.get_string_size(txt[i], HORIZONTAL_ALIGNMENT_LEFT,
			-1, font_size).x + spacing
		widths.append(w)
		total += w
	total -= spacing
	var x := -total * 0.5
	for i in txt.length():
		var w: float = widths[i]
		var t := (x + w * 0.5) / maxf(1.0, total)
		var y := -bend * (0.25 - t * t)
		var slope := bend * t * 2.0 / maxf(1.0, total)
		var pos := centre + Vector2(x, y).rotated(base_angle)
		ci.draw_set_transform_matrix(_xform
			* Transform2D(base_angle + atan(slope), pos))
		_text(ci, txt[i], Vector2.ZERO, font, font_size, color)
		x += w
	ci.draw_set_transform_matrix(_xform)


func _draw_labels(ci: CanvasItem) -> void:
	var districts: Array = SETTLEMENTS[settlement_name]["districts"]
	# [offset from plaza, bend, base angle] per district slot.
	var slots := [
		[Vector2(-228, -92), 20.0, -0.10],    # NW
		[Vector2(-105, -168), 16.0, 0.0],     # N
		[Vector2(-232, 98), -16.0, 0.08],     # SW
		[Vector2(-6, 82), -14.0, 0.0],        # centre S
		[Vector2(292, -6), 10.0, 1.22],       # riverfront, along river
		[Vector2(40, 182), -18.0, -0.04],     # S gate
		[Vector2(298, -122), 16.0, 0.10]]     # NE across river
	for i in mini(districts.size(), slots.size()):
		_curved_text(ci, districts[i], _plaza + slots[i][0], _font_serif,
			19, Color(0.24, 0.17, 0.10, 0.92), slots[i][1], 2.5,
			slots[i][2])
	# Landmark + gate labels, small italic serif.
	_text(ci, "Temple", _plaza + Vector2(-95, -132), _font_italic, 16,
		INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	_text(ci, "Market Hall", _plaza + Vector2(88, 98), _font_italic, 16,
		INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	_text(ci, "Mill", _river[int(_river.size() / 3.0)] + Vector2(-46, -22),
		_font_italic, 16, INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	_text(ci, "the Sky-River", _river[int(_river.size() * 3.0 / 4.0)]
		+ Vector2(-4, 0), _font_italic, 17, Color(0.24, 0.38, 0.42, 0.9),
		HORIZONTAL_ALIGNMENT_CENTER)
	for g in _gates:
		var dir := Vector2(cos(g["angle"]), sin(g["angle"]))
		var lp: Vector2 = g["p"] + dir * 30.0 + Vector2(0, 5)
		lp.x = clampf(lp.x, 62.0, DESIGN.x - 62.0)
		lp.y = clampf(lp.y, 34.0, DESIGN.y - 26.0)
		_text(ci, g["name"], lp,
			_font_italic, 15, INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_furniture(ci: CanvasItem) -> void:
	# Double-rule border.
	ci.draw_rect(Rect2(12, 12, DESIGN.x - 24, DESIGN.y - 24), INK,
		false, 2.4)
	ci.draw_rect(Rect2(19, 19, DESIGN.x - 38, DESIGN.y - 38),
		Color(0.30, 0.22, 0.13, 0.8), false, 1.1)
	for corner in [Vector2(12, 12), Vector2(DESIGN.x - 12, 12),
			Vector2(12, DESIGN.y - 12), Vector2(DESIGN.x - 12, DESIGN.y - 12)]:
		ci.draw_circle(corner, 4.5, INK)
		ci.draw_circle(corner, 1.8, PARCH)
	# Title cartouche, top-left.
	var box := Rect2(28, 26, 332, 86)
	ci.draw_rect(box, Color(0.90, 0.82, 0.64))
	ci.draw_rect(box, INK, false, 2.2)
	ci.draw_rect(box.grow(-5), Color(0.35, 0.26, 0.15, 0.85), false, 1.0)
	_text(ci, settlement_name.to_upper(), box.position + Vector2(166, 40),
		_font_title, 34, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(ci, "%s · Floor 1" % SETTLEMENTS[settlement_name]["sub"],
		box.position + Vector2(166, 64), _font_italic, 15, INK_SOFT,
		HORIZONTAL_ALIGNMENT_CENTER)
	_text(ci, "surveyed seed %d" % seed_value,
		box.position + Vector2(166, 81), _font_italic, 13,
		Color(0.45, 0.36, 0.22, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	_draw_compass(ci, Vector2(DESIGN.x - 82, 92), 46.0)
	_draw_scale_bar(ci, Vector2(DESIGN.x - 252, DESIGN.y - 52))


func _draw_compass(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_circle(c, r + 9, Color(0.90, 0.82, 0.64))
	ci.draw_arc(c, r + 9, 0, TAU, 40, INK, 1.8, true)
	ci.draw_arc(c, r * 0.72, 0, TAU, 36, Color(0.40, 0.31, 0.18, 0.7),
		1.1, true)
	for i in 8:
		var a := -PI / 2.0 + TAU * float(i) / 8.0
		var len_r := r if i % 2 == 0 else r * 0.62
		var tip := c + Vector2(cos(a), sin(a)) * len_r
		var side := Vector2(cos(a + PI / 2), sin(a + PI / 2)) * r * 0.13
		ci.draw_colored_polygon(PackedVector2Array(
			[c - side, tip, c]), INK)
		ci.draw_colored_polygon(PackedVector2Array(
			[c + side, tip, c]), Color(0.92, 0.85, 0.68))
		ci.draw_polyline(PackedVector2Array([c - side, tip, c + side]),
			Color(0.30, 0.22, 0.13, 0.8), 1.0, true)
	ci.draw_circle(c, 4.5, INK)
	ci.draw_circle(c, 1.9, PARCH)
	_text(ci, "N", c + Vector2(0, -r - 14), _font_title, 24, INK,
		HORIZONTAL_ALIGNMENT_CENTER)
	_text(ci, "E", c + Vector2(r + 16, 6), _font_serif, 16, INK_SOFT,
		HORIZONTAL_ALIGNMENT_CENTER)
	_text(ci, "S", c + Vector2(0, r + 26), _font_serif, 16, INK_SOFT,
		HORIZONTAL_ALIGNMENT_CENTER)
	_text(ci, "W", c + Vector2(-r - 16, 6), _font_serif, 16, INK_SOFT,
		HORIZONTAL_ALIGNMENT_CENTER)


func _draw_scale_bar(ci: CanvasItem, origin: Vector2) -> void:
	var seg := 46.0
	ci.draw_rect(Rect2(origin - Vector2(10, 26), Vector2(seg * 4 + 20, 58)),
		Color(0.90, 0.82, 0.64))
	ci.draw_rect(Rect2(origin - Vector2(10, 26), Vector2(seg * 4 + 20, 58)),
		Color(0.35, 0.26, 0.15, 0.8), false, 1.1)
	for i in 4:
		ci.draw_rect(Rect2(origin + Vector2(i * seg, 0), Vector2(seg, 8)),
			INK if i % 2 == 0 else Color(0.94, 0.89, 0.74))
		ci.draw_rect(Rect2(origin + Vector2(i * seg, 0), Vector2(seg, 8)),
			INK, false, 1.2)
	for i in 5:
		_text(ci, str(i * 50), origin + Vector2(i * seg, 24),
			_font_serif, 14, INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
	_text(ci, "paces", origin + Vector2(seg * 2, -8), _font_italic, 14,
		INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER)
