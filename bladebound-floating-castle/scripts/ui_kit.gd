class_name UiKit
extends RefCounted
## Bladebound UI kit (Lane 2): fonts, ornate panels, buttons, tooltips,
## quest tracker/log, tutorial pills, pause/settings/help/death/level-up/
## loading/main-menu screen builders, FPS widget + auto-quality tuner.
##
## Fonts (all SIL OFL 1.1, see assets/CREDITS-ui.md):
##   Cinzel (display serif) · IM Fell English (map/flavour serif)
##   Alegreya Sans (clean body sans)
##
## Screen builders return a UiKit.Screen (Control, full-rect overlay).
## Wire either way:
##   var s = UiKit.make_pause_screen({"resume": func(): ..., ...})
##   layer.add_child(s)
## or connect signals:  s.action.connect(_on_ui_action)  # id: String
##                        s.value_changed.connect(...)    # (id, value)
## Screens set process_mode = ALWAYS so they work while the tree is paused;
## the coordinator owns pausing/freezing the world and mouse mode.

const GOLD := Color(0.85, 0.68, 0.35)
const GOLD_BRIGHT := Color(1.0, 0.88, 0.52)
const GOLD_DIM := Color(0.55, 0.43, 0.24)
const INK := Color(0.23, 0.16, 0.09)
const PARCHMENT := Color(0.90, 0.81, 0.61)
const PARCHMENT_DARK := Color(0.78, 0.66, 0.45)
const PANEL_BG := Color(0.075, 0.065, 0.055, 0.96)
const PANEL_BG_SOFT := Color(0.10, 0.09, 0.075, 0.88)
const TEXT := Color(0.96, 0.92, 0.83)
const TEXT_DIM := Color(0.78, 0.74, 0.66)
const DANGER := Color(0.85, 0.30, 0.24)
const GOOD := Color(0.45, 0.85, 0.45)

const RARITY_COLORS := {
	"common": Color(0.82, 0.82, 0.80),
	"uncommon": Color(0.42, 0.82, 0.42),
	"rare": Color(0.35, 0.62, 1.0),
	"epic": Color(0.72, 0.42, 1.0),
	"legendary": Color(1.0, 0.62, 0.18),
	"mythic": Color(1.0, 0.35, 0.45),
	"quest": Color(1.0, 0.88, 0.45),
}
const RARITY_ORDER := ["common", "uncommon", "rare", "epic", "legendary",
	"mythic", "quest"]

static var _font_cache := {}


# ---- Fonts ---------------------------------------------------------------

static func _load_font(path: String) -> Font:
	if _font_cache.has(path):
		return _font_cache[path]
	var f: Font = null
	if ResourceLoader.exists(path):
		f = load(path) as Font
	if f == null:
		f = ThemeDB.fallback_font
	_font_cache[path] = f
	return f


## Cinzel display serif. weight 400..900 (variable font), spacing = extra
## letter-spacing in px (region names / banners).
static func title_font(weight := 700, spacing := 0.0) -> Font:
	var key := "title_%d_%.1f" % [weight, spacing]
	if _font_cache.has(key):
		return _font_cache[key]
	var base := _load_font("res://assets/fonts/Cinzel.ttf")
	var fv := FontVariation.new()
	fv.base_font = base
	# OpenType variation axes are keyed by int tag in Godot 4.3:
	# 2003265652 == "wght" (string keys are silently ignored).
	fv.variation_opentype = {2003265652: clampi(weight, 400, 900)}
	if spacing != 0.0:
		fv.set_spacing(TextServer.SPACING_GLYPH, int(round(spacing)))
	_font_cache[key] = fv
	return fv


## IM Fell English — aged-print serif for map labels and flavour text.
static func serif_font(italic := false) -> Font:
	return _load_font("res://assets/fonts/IMFellEnglish-Italic.ttf" if italic
		else "res://assets/fonts/IMFellEnglish-Regular.ttf")


## Alegreya Sans — clean body sans for HUD/settings/tooltips.
static func body_font(bold := false) -> Font:
	return _load_font("res://assets/fonts/AlegreyaSans-Bold.ttf" if bold
		else "res://assets/fonts/AlegreyaSans-Regular.ttf")


# ---- Styles / ornaments ---------------------------------------------------

static func panel_style(ornate := false, parchment := false,
		alpha := -1.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(PARCHMENT, 0.97) if parchment else PANEL_BG
	if alpha >= 0.0:
		s.bg_color.a = alpha
	s.border_color = GOLD if ornate else GOLD_DIM
	s.set_border_width_all(2 if ornate else 1)
	s.set_corner_radius_all(6 if ornate else 4)
	s.set_content_margin_all(14.0)
	s.shadow_color = Color(0, 0, 0, 0.55)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 3)
	return s


static func button_style(state := "normal", accent := false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	match state:
		"hover":
			s.bg_color = Color(0.30, 0.23, 0.12, 0.98)
			s.border_color = GOLD_BRIGHT
		"pressed":
			s.bg_color = Color(0.42, 0.31, 0.14, 1.0)
			s.border_color = GOLD_BRIGHT
		"disabled":
			s.bg_color = Color(0.10, 0.10, 0.10, 0.75)
			s.border_color = Color(0.35, 0.33, 0.30)
		"focus":
			s.bg_color = Color(0, 0, 0, 0)
			s.border_color = Color(GOLD_BRIGHT, 0.9)
		_:
			s.bg_color = Color(0.16, 0.13, 0.09, 0.96) if accent \
				else Color(0.11, 0.10, 0.085, 0.94)
			s.border_color = GOLD if accent else GOLD_DIM
	s.set_border_width_all(2 if state in ["hover", "pressed", "focus"] else 1)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(10.0)
	s.content_margin_left = 16.0
	s.content_margin_right = 16.0
	return s


## Draw L-shaped corner brackets (HUD frame ornament, item 62) from any
## Control._draw():  UiKit.draw_corner_brackets(self, Rect2(...))
static func draw_corner_brackets(ci: CanvasItem, rect: Rect2,
		color := GOLD, arm := 18.0, width := 2.0, inset := 0.0) -> void:
	var r := rect.grow(-inset)
	var corners := [r.position, Vector2(r.end.x, r.position.y),
		Vector2(r.position.x, r.end.y), r.end]
	var dirs := [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]
	for i in 4:
		var c: Vector2 = corners[i]
		var d: Vector2 = dirs[i]
		ci.draw_line(c, c + Vector2(d.x * arm, 0), color, width, true)
		ci.draw_line(c, c + Vector2(0, d.y * arm), color, width, true)
		ci.draw_circle(c, width * 1.1, color)


class Ornament:
	extends Control
	var mode := "rule"  # "rule" | "brackets"
	var color := Color(0.85, 0.68, 0.35)

	func _init(p_mode := "rule", p_color := Color(0.85, 0.68, 0.35)) -> void:
		mode = p_mode
		color = p_color
		mouse_filter = MOUSE_FILTER_IGNORE
		if mode == "rule":
			custom_minimum_size = Vector2(80, 14)

	func _draw() -> void:
		if mode == "brackets":
			UiKit.draw_corner_brackets(self, Rect2(Vector2.ZERO, size),
				color, 20.0, 2.0, 3.0)
			return
		var y := size.y * 0.5
		var mid := size.x * 0.5
		draw_line(Vector2(0, y), Vector2(mid - 12, y), Color(color, 0.85),
			1.6, true)
		draw_line(Vector2(mid + 12, y), Vector2(size.x, y),
			Color(color, 0.85), 1.6, true)
		var d := 5.0
		draw_colored_polygon(PackedVector2Array([Vector2(mid, y - d),
			Vector2(mid + d * 0.7, y), Vector2(mid, y + d),
			Vector2(mid - d * 0.7, y)]), color)


## Thin gold rule with centre diamond, for under titles.
static func gold_rule(width := 0.0) -> Control:
	var o := Ornament.new("rule", GOLD)
	if width > 0.0:
		o.custom_minimum_size.x = width
	return o


## Full-rect corner-bracket overlay; add as last child of a panel.
static func corner_brackets(color := GOLD) -> Control:
	var o := Ornament.new("brackets", color)
	o.set_anchors_preset(Control.PRESET_FULL_RECT)
	return o


# ---- Labels / buttons ------------------------------------------------------

## opts: title(bool) serif(bool) italic bold align wrap outline(int)
##       shadow(bool) spacing(float, title only)
static func label(text: String, font_size := 16, color := TEXT,
		opts := {}) -> Label:
	var l := Label.new()
	l.text = text
	var font: Font
	if opts.get("title", false):
		font = title_font(int(opts.get("weight", 700)),
			float(opts.get("spacing", 0.0)))
	elif opts.get("serif", false):
		font = serif_font(bool(opts.get("italic", false)))
	else:
		font = body_font(bool(opts.get("bold", false)))
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	var outline := int(opts.get("outline", 0))
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color",
			Color(0.03, 0.025, 0.02, 0.9))
	if opts.get("shadow", false):
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 2)
	l.horizontal_alignment = int(opts.get("align",
		HORIZONTAL_ALIGNMENT_LEFT)) as HorizontalAlignment
	if opts.get("wrap", false):
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func title_label(text: String, font_size := 30,
		color := GOLD_BRIGHT, spacing := 2.0) -> Label:
	return label(text.to_upper(), font_size, color,
		{"title": true, "weight": 700, "spacing": spacing,
		"align": HORIZONTAL_ALIGNMENT_CENTER, "shadow": true, "outline": 4})


static func button(text: String, min_size := Vector2(220, 44),
		accent := false, font_size := 17) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_override("font", body_font(true))
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color",
		Color(0.55, 0.53, 0.50))
	b.add_theme_color_override("font_focus_color", GOLD_BRIGHT)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, button_style(state, accent))
	return b


static func key_cap(key_text: String) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.16, 0.15, 0.13, 0.98)
	s.border_color = GOLD_DIM
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(4.0)
	s.content_margin_left = 8.0
	s.content_margin_right = 8.0
	s.shadow_color = Color(0, 0, 0, 0.6)
	s.shadow_size = 3
	s.shadow_offset = Vector2(0, 2)
	p.add_theme_stylebox_override("panel", s)
	p.add_child(label(key_text, 14, GOLD_BRIGHT, {"bold": true,
		"align": HORIZONTAL_ALIGNMENT_CENTER}))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


# ---- Rarity / inventory -----------------------------------------------------

static func rarity_color(rarity) -> Color:
	if rarity is int:
		var i := clampi(rarity, 0, RARITY_ORDER.size() - 1)
		return RARITY_COLORS[RARITY_ORDER[i]]
	return RARITY_COLORS.get(str(rarity).to_lower(), RARITY_COLORS.common)


static func rarity_name(rarity) -> String:
	if rarity is int:
		return RARITY_ORDER[clampi(rarity, 0,
			RARITY_ORDER.size() - 1)].capitalize()
	return str(rarity).capitalize()


## item: {name, rarity, type, stats:{k:v}|[String], flavour, value,
##        compare:{k:delta}, count, icon_text}
static func tooltip_text(item: Dictionary) -> String:
	var lines := [str(item.get("name", "Item")),
		"%s %s" % [rarity_name(item.get("rarity", "common")),
		str(item.get("type", ""))]]
	var stats = item.get("stats", {})
	if stats is Dictionary:
		for k in stats:
			lines.append("%s: %s" % [k, stats[k]])
	elif stats is Array:
		for row in stats:
			lines.append(str(row))
	if item.has("flavour"):
		lines.append(str(item.flavour))
	if item.has("value"):
		lines.append("Value: %s gold" % item.value)
	return "\n".join(lines)


static func make_tooltip(item: Dictionary, width := 280.0) -> PanelContainer:
	var rc := rarity_color(item.get("rarity", "common"))
	var panel := PanelContainer.new()
	var style := panel_style(true)
	style.border_color = rc
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size.x = width
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	v.add_child(label(str(item.get("name", "Item")), 19, rc,
		{"title": true, "weight": 700, "wrap": true}))
	var sub := "%s%s" % [rarity_name(item.get("rarity", "common")),
		(" · " + str(item.type)) if item.has("type") else ""]
	v.add_child(label(sub, 13, TEXT_DIM, {"bold": true}))
	v.add_child(gold_rule())
	var stats = item.get("stats", {})
	if stats is Dictionary:
		for k in stats:
			v.add_child(label("%s:  %s" % [k, stats[k]], 15, TEXT))
	elif stats is Array:
		for row in stats:
			v.add_child(label(str(row), 15, TEXT))
	var compare: Dictionary = item.get("compare", {})
	for k in compare:
		var d := float(compare[k])
		var sign := "+" if d > 0 else ""
		v.add_child(label("(%s%s %s vs equipped)" % [sign,
			str(compare[k]), k], 13, GOOD if d > 0 else DANGER))
	if item.has("flavour"):
		v.add_child(label(str(item.flavour), 14, Color(0.88, 0.80, 0.62),
			{"serif": true, "italic": true, "wrap": true}))
	if item.has("value"):
		v.add_child(label("Value: %s gold" % item.value, 13, GOLD,
			{"bold": true}))
	return panel


## Inventory slot button with rarity border + native tooltip text.
## Coordinator: connect pressed / mouse_entered for drag-drop & rich tooltip
## (make_tooltip) — slot.get_meta("item") returns the item dict.
static func make_item_slot(item: Dictionary, slot_size := 64.0) -> Button:
	var b := button("", Vector2(slot_size, slot_size), false, 13)
	var rc := rarity_color(item.get("rarity", "common"))
	for state in ["normal", "hover", "pressed"]:
		var s := button_style(state)
		s.border_color = rc
		s.set_border_width_all(2)
		b.add_theme_stylebox_override(state, s)
	var icon := str(item.get("icon_text", "◆"))
	var count := int(item.get("count", 1))
	b.text = icon + ("\n×%d" % count if count > 1 else "")
	b.tooltip_text = tooltip_text(item)
	b.set_meta("item", item)
	return b


# ---- Quest tracker / tutorial pill ------------------------------------------

## quests: [{title, objective, distance_m(float,-1=hide), turn_in(bool),
##           progress:String, main(bool)}]
static func make_quest_tracker(quests: Array, width := 264.0,
		max_shown := 3) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",
		panel_style(false, false, 0.78))
	panel.custom_minimum_size.x = width
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.name = "Rows"
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	panel.set_meta("max_shown", max_shown)
	update_quest_tracker(panel, quests)
	return panel


static func update_quest_tracker(panel: PanelContainer,
		quests: Array) -> void:
	var v := panel.get_node_or_null("Rows") as VBoxContainer
	if v == null:
		return
	for child in v.get_children():
		child.queue_free()
	var max_shown := int(panel.get_meta("max_shown", 3))
	v.add_child(label("QUESTS", 13, GOLD, {"title": true, "spacing": 3.0}))
	if quests.is_empty():
		v.add_child(label("No active quests — explore.", 14, TEXT_DIM,
			{"serif": true, "italic": true, "wrap": true}))
		return
	for i in mini(quests.size(), max_shown):
		var q: Dictionary = quests[i]
		var head := ("◆ " if q.get("main", false) else "◇ ") \
			+ str(q.get("title", "Quest"))
		v.add_child(label(head, 15, GOLD_BRIGHT if q.get("main", false)
			else TEXT, {"bold": true, "wrap": true}))
		var obj := str(q.get("objective", ""))
		if q.has("progress") and str(q.progress) != "":
			obj += "  (%s)" % q.progress
		var dist := float(q.get("distance_m", -1.0))
		if dist >= 0.0:
			obj += "  ·  %dm" % int(round(dist))
		if q.get("turn_in", false):
			obj += "  ·  ◆ TURN IN"
		v.add_child(label(obj, 14, TEXT_DIM, {"wrap": true}))
	if quests.size() > max_shown:
		v.add_child(label("+%d more — [J] quest log" \
			% (quests.size() - max_shown), 12, TEXT_DIM))


## Contextual tutorial prompt pill (item 78). Coordinator positions it in
## its own zone and frees/hides it; on_dismiss fires from the ✕ button.
static func make_tutorial_pill(text: String, key_text := "",
		on_dismiss := Callable()) -> PanelContainer:
	var panel := PanelContainer.new()
	var s := panel_style(false, false, 0.85)
	s.set_corner_radius_all(18)
	s.content_margin_left = 14.0
	s.content_margin_right = 8.0
	s.content_margin_top = 7.0
	s.content_margin_bottom = 7.0
	panel.add_theme_stylebox_override("panel", s)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	panel.add_child(h)
	if key_text != "":
		h.add_child(key_cap(key_text))
	h.add_child(label(text, 15, TEXT, {"wrap": true}))
	if on_dismiss.is_valid():
		var x := button("✕", Vector2(30, 30), false, 14)
		x.pressed.connect(on_dismiss)
		h.add_child(x)
	return panel


# ---- HUD extras: boss bar, nameplate, damage number, party -----------------

static func make_boss_bar(boss_name: String, phases := 1,
		width := 520.0) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",
		panel_style(true, false, 0.82))
	panel.custom_minimum_size.x = width
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	var name_l := title_label(boss_name, 20, Color(1.0, 0.82, 0.62), 3.0)
	name_l.name = "BossName"
	v.add_child(name_l)
	var bar := ProgressBar.new()
	bar.name = "Bar"
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.value = 1.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(width - 28, 16)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.05, 0.05, 0.95)
	bg.border_color = GOLD_DIM
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.78, 0.20, 0.16)
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	v.add_child(bar)
	var pips := HBoxContainer.new()
	pips.name = "Pips"
	pips.alignment = BoxContainer.ALIGNMENT_CENTER
	pips.add_theme_constant_override("separation", 6)
	for i in maxi(1, phases):
		pips.add_child(label("◆", 13, GOLD_BRIGHT,
			{"align": HORIZONTAL_ALIGNMENT_CENTER}))
	v.add_child(pips)
	panel.set_meta("phases", maxi(1, phases))
	return panel


static func set_boss_bar(panel: PanelContainer, frac: float,
		phase := 1, enraged := false) -> void:
	var bar := panel.get_node_or_null("Bar") as ProgressBar
	# Bar/Pips live under the VBox child.
	if bar == null and panel.get_child_count() > 0:
		bar = panel.get_child(0).get_node_or_null("Bar") as ProgressBar
	if bar:
		bar.value = clampf(frac, 0.0, 1.0)
		var fill := bar.get_theme_stylebox("fill") as StyleBoxFlat
		if fill:
			fill.bg_color = Color(1.0, 0.42, 0.12) if enraged \
				else Color(0.78, 0.20, 0.16)
	if panel.get_child_count() > 0:
		var pips := panel.get_child(0).get_node_or_null("Pips")
		if pips:
			for i in pips.get_child_count():
				var pip := pips.get_child(i) as Label
				pip.add_theme_color_override("font_color",
					GOLD_BRIGHT if i < phase else Color(0.4, 0.38, 0.34))


## threat: -1 grey (trivial) · 0 white · 1 yellow · 2 orange · 3 red skull
static func make_nameplate(player_name: String, level: int, title := "",
		threat := 0) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cols := [Color(0.65, 0.65, 0.65), Color.WHITE,
		Color(1.0, 0.9, 0.45), Color(1.0, 0.62, 0.25), Color(1.0, 0.35, 0.3)]
	var col: Color = cols[clampi(threat + 1, 0, 4)]
	var skull := "☠ " if threat >= 3 else ""
	v.add_child(label("%s%s  Lv%d" % [skull, player_name, level], 16, col,
		{"bold": true, "outline": 6,
		"align": HORIZONTAL_ALIGNMENT_CENTER}))
	if title != "":
		v.add_child(label("〈%s〉" % title, 13, GOLD,
			{"serif": true, "italic": true, "outline": 5,
			"align": HORIZONTAL_ALIGNMENT_CENTER}))
	return v


static func make_damage_number(amount: int, crit := false,
		on_player := false) -> Label:
	var col := Color(1.0, 0.35, 0.28) if on_player else \
		(GOLD_BRIGHT if crit else Color.WHITE)
	var text := ("%d!" % amount) if crit else str(amount)
	return label(text, 30 if crit else 20, col,
		{"title": crit, "bold": true, "outline": 8,
		"align": HORIZONTAL_ALIGNMENT_CENTER})


## members: [{name, level, hp_frac, mp_frac, distance_m, out_of_range}]
static func make_party_frames(members: Array,
		width := 220.0) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",
		panel_style(false, false, 0.78))
	panel.custom_minimum_size.x = width
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	v.add_child(label("PARTY", 13, GOLD, {"title": true, "spacing": 3.0}))
	for m in members:
		var dim: bool = m.get("out_of_range", false)
		var a := 0.45 if dim else 1.0
		var head := "◆ %s  Lv%d" % [m.get("name", "?"), int(m.get("level", 1))]
		if float(m.get("distance_m", -1.0)) >= 0.0:
			head += "  ·  %dm" % int(m.distance_m)
		v.add_child(label(head, 14, Color(TEXT, a), {"bold": true}))
		for spec in [["hp_frac", Color(0.35, 0.85, 0.4)],
				["mp_frac", Color(0.3, 0.55, 1.0)]]:
			var bar := ProgressBar.new()
			bar.min_value = 0.0
			bar.max_value = 1.0
			bar.value = clampf(float(m.get(spec[0], 1.0)), 0.0, 1.0)
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(width - 28, 8)
			var bg := StyleBoxFlat.new()
			bg.bg_color = Color(0.05, 0.05, 0.06, 0.9 * a)
			bg.set_corner_radius_all(2)
			var fill := StyleBoxFlat.new()
			fill.bg_color = Color(spec[1], a)
			fill.set_corner_radius_all(2)
			bar.add_theme_stylebox_override("background", bg)
			bar.add_theme_stylebox_override("fill", fill)
			v.add_child(bar)
	return panel


# ---- Screens -----------------------------------------------------------------

class Screen:
	extends Control
	signal action(id: String)
	signal value_changed(id: String, value: Variant)

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		process_mode = Node.PROCESS_MODE_ALWAYS
		mouse_filter = Control.MOUSE_FILTER_STOP


static func _screen(callbacks: Dictionary, dim := 0.72) -> Screen:
	var s := Screen.new()
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.03, dim)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.add_child(bg)
	s.set_meta("callbacks", callbacks)
	return s


static func _fire(screen: Screen, callbacks: Dictionary, id: String) -> void:
	screen.action.emit(id)
	var cb = callbacks.get(id, null)
	if cb is Callable and cb.is_valid():
		cb.call()


static func _center_panel(screen: Screen, panel_size: Vector2,
		parchment := false) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = panel_size
	panel.add_theme_stylebox_override("panel", panel_style(true, parchment))
	center.add_child(panel)
	panel.add_child(corner_brackets(GOLD if not parchment else GOLD_DIM))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	return v


static func _screen_button(screen: Screen, callbacks: Dictionary,
		v: VBoxContainer, text: String, id: String,
		accent := false) -> Button:
	var b := button(text, Vector2(300, 46), accent, 18)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func() -> void: _fire(screen, callbacks, id))
	v.add_child(b)
	return b


## Pause (item 73). ids: resume settings help save quit_menu quit_game.
## Coordinator: get_tree().paused = true on open (screen is ALWAYS),
## mouse visible; reverse on resume. info: {title, subtitle}
static func make_pause_screen(callbacks := {}, info := {}) -> Screen:
	var s := _screen(callbacks, 0.66)
	var v := _center_panel(s, Vector2(420, 0))
	v.add_child(title_label(str(info.get("title", "Paused")), 36))
	if info.has("subtitle"):
		v.add_child(label(str(info.subtitle), 15, TEXT_DIM,
			{"serif": true, "italic": true,
			"align": HORIZONTAL_ALIGNMENT_CENTER}))
	v.add_child(gold_rule())
	_screen_button(s, callbacks, v, "Resume  [Esc]", "resume", true)
	_screen_button(s, callbacks, v, "Settings", "settings")
	_screen_button(s, callbacks, v, "Help & Controls", "help")
	_screen_button(s, callbacks, v, "Save Game", "save")
	_screen_button(s, callbacks, v, "Quit to Menu", "quit_menu")
	_screen_button(s, callbacks, v, "Quit Game", "quit_game")
	return s


## Settings (item 72 + 87 accessibility). values keys (all optional):
## master/music/sfx/ambient 0..1 · ui_scale 0.8..1.4 · quality
## "auto|low|medium|high" · resolution "1280x720"... · fullscreen bool ·
## invert_y bool · subtitles bool · colorblind_markers bool ·
## mouse_sens 0.5..2.0 · bindings {action_id: "W", ...}
## Emits value_changed(id, value); action ids: back apply reset
## rebind_<action_id> (coordinator captures next key, then rebuilds).
static func make_settings_screen(values := {}, callbacks := {}) -> Screen:
	var s := _screen(callbacks, 0.78)
	var v := _center_panel(s, Vector2(640, 0))
	v.add_child(title_label("Settings", 32))
	v.add_child(gold_rule())
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(596, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 8)
	scroll.add_child(rows)

	var add_slider := func(id: String, text: String, lo: float, hi: float,
			step: float, fmt: String) -> void:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var name_l := label(text, 16, TEXT)
		name_l.custom_minimum_size.x = 210
		h.add_child(name_l)
		var slider := HSlider.new()
		slider.min_value = lo
		slider.max_value = hi
		slider.step = step
		slider.value = float(values.get(id, (lo + hi) * 0.5))
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size.y = 28
		var track := StyleBoxFlat.new()
		track.bg_color = Color(0.22, 0.19, 0.14)
		track.set_corner_radius_all(3)
		track.content_margin_top = 3.0
		track.content_margin_bottom = 3.0
		var filled := track.duplicate() as StyleBoxFlat
		filled.bg_color = GOLD_DIM
		slider.add_theme_stylebox_override("slider", track)
		slider.add_theme_stylebox_override("grabber_area", filled)
		slider.add_theme_stylebox_override("grabber_area_highlight", filled)
		h.add_child(slider)
		var val_l := label(fmt % slider.value, 15, GOLD_BRIGHT,
			{"bold": true})
		val_l.custom_minimum_size.x = 64
		h.add_child(val_l)
		slider.value_changed.connect(func(val: float) -> void:
			val_l.text = fmt % val
			s.value_changed.emit(id, val)
			var cb = callbacks.get(id, null)
			if cb is Callable and cb.is_valid():
				cb.call(val))
		rows.add_child(h)

	var add_toggle := func(id: String, text: String) -> void:
		var h := HBoxContainer.new()
		var name_l := label(text, 16, TEXT)
		name_l.custom_minimum_size.x = 210
		h.add_child(name_l)
		var check := CheckBox.new()
		check.button_pressed = bool(values.get(id, false))
		check.add_theme_font_override("font", body_font())
		check.add_theme_font_size_override("font_size", 15)
		check.text = "On" if check.button_pressed else "Off"
		check.toggled.connect(func(on: bool) -> void:
			check.text = "On" if on else "Off"
			s.value_changed.emit(id, on)
			var cb = callbacks.get(id, null)
			if cb is Callable and cb.is_valid():
				cb.call(on))
		h.add_child(check)
		rows.add_child(h)

	var add_choice := func(id: String, text: String, options: Array) -> void:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var name_l := label(text, 16, TEXT)
		name_l.custom_minimum_size.x = 210
		h.add_child(name_l)
		var opt := OptionButton.new()
		opt.add_theme_font_override("font", body_font())
		opt.add_theme_font_size_override("font_size", 15)
		for o in options:
			opt.add_item(str(o))
		var cur := str(values.get(id, options[0]))
		for i in options.size():
			if str(options[i]).to_lower() == cur.to_lower():
				opt.selected = i
		opt.item_selected.connect(func(i: int) -> void:
			s.value_changed.emit(id, str(options[i]))
			var cb = callbacks.get(id, null)
			if cb is Callable and cb.is_valid():
				cb.call(str(options[i])))
		h.add_child(opt)
		rows.add_child(h)

	rows.add_child(label("AUDIO", 14, GOLD, {"title": true, "spacing": 2.0}))
	add_slider.call("master", "Master volume", 0.0, 1.0, 0.01, "%0.2f")
	add_slider.call("music", "Music", 0.0, 1.0, 0.01, "%0.2f")
	add_slider.call("sfx", "Sound effects", 0.0, 1.0, 0.01, "%0.2f")
	add_slider.call("ambient", "Ambience", 0.0, 1.0, 0.01, "%0.2f")
	rows.add_child(label("DISPLAY & QUALITY", 14, GOLD,
		{"title": true, "spacing": 2.0}))
	add_choice.call("resolution", "Resolution",
		["1280x720", "1600x900", "1920x1080", "2560x1440"])
	add_toggle.call("fullscreen", "Fullscreen")
	add_choice.call("quality", "Quality preset",
		["Auto", "Low", "Medium", "High"])
	rows.add_child(label("ACCESSIBILITY & CONTROLS", 14, GOLD,
		{"title": true, "spacing": 2.0}))
	add_slider.call("ui_scale", "UI scale", 0.8, 1.4, 0.05, "%0.2f×")
	add_slider.call("mouse_sens", "Mouse sensitivity", 0.5, 2.0, 0.05,
		"%0.2f×")
	add_toggle.call("invert_y", "Invert mouse Y")
	add_toggle.call("subtitles", "Subtitles for barks")
	add_toggle.call("colorblind_markers", "Colourblind-safe markers")
	var bindings: Dictionary = values.get("bindings", {})
	if not bindings.is_empty():
		rows.add_child(label("KEY BINDINGS  (click to rebind)", 14, GOLD,
			{"title": true, "spacing": 2.0}))
		for action_id in bindings:
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 12)
			var name_l := label(str(action_id).replace("_", " ").capitalize(),
				16, TEXT)
			name_l.custom_minimum_size.x = 210
			h.add_child(name_l)
			var b := button(str(bindings[action_id]), Vector2(140, 36),
				false, 15)
			var aid := str(action_id)
			b.pressed.connect(func() -> void:
				_fire(s, callbacks, "rebind_" + aid))
			h.add_child(b)
			rows.add_child(h)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 12)
	v.add_child(btns)
	for spec in [["Apply", "apply", true], ["Reset Defaults", "reset", false],
			["Back  [Esc]", "back", false]]:
		var b := button(spec[0], Vector2(180, 44), bool(spec[2]), 16)
		var id := str(spec[1])
		b.pressed.connect(func() -> void: _fire(s, callbacks, id))
		btns.add_child(b)
	return s


## Default control list for the help screen — mirrors main.gd today.
## NOTE conflicts for coordinator: H is horse in main.gd today, so help is
## F1 (H only if horse is remapped); Esc is pause (also closes map/lore/
## cancels FPP charge first); J quest log and F3 FPS are new/unbound.
static func default_bindings() -> Array:
	return [
		["W A S D", "Move"], ["Mouse", "Camera (up = look at sky)"],
		["Shift (tap)", "Toggle sprint"], ["Space", "Jump"],
		["LMB", "Attack / hold-RMB FPP aim: pull down + release = launch"],
		["RMB (hold)", "First-person catapult aim"],
		["1 / 2 / 3 / F", "Fireball · Frost Nova · Lightning · Dash Slash"],
		["Ctrl / C", "Block"], ["E", "Interact / talk / pet"],
		["4 / 5", "Drink HP / MP potion"], ["M", "World map (drag pan, "
		+ "wheel zoom, click = waypoint, right-click clears)"],
		["I", "Inventory"], ["K", "Skills"], ["J", "Quest log (new)"],
		["H", "Summon / mount / dismount horse"],
		["Enter", "Chat"], ["Esc", "Pause menu (new) / close panel"],
		["F1", "This help screen (new)"], ["F3", "FPS counter (new)"],
		["R", "Respawn after death"],
	]


## Help (item 160). bindings: [[key, action], ...] (default_bindings()).
## ids: back.
static func make_help_screen(bindings := [], callbacks := {}) -> Screen:
	if bindings.is_empty():
		bindings = default_bindings()
	var s := _screen(callbacks, 0.78)
	var v := _center_panel(s, Vector2(620, 0))
	v.add_child(title_label("Help & Controls", 32))
	v.add_child(gold_rule())
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(576, 440)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 7)
	scroll.add_child(rows)
	for row in bindings:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		var cap := key_cap(str(row[0]))
		cap.custom_minimum_size.x = 150
		h.add_child(cap)
		var desc := label(str(row[1]), 16, TEXT, {"wrap": true})
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(desc)
		rows.add_child(h)
	_screen_button(s, callbacks, v, "Back  [Esc]", "back", true)
	return s


## Death (item 75). info: {floor, cause, xp_penalty, gold_penalty,
## respawn_label}. Penalty lines show exactly the values passed (honest —
## pass 0/absent for none). ids: respawn respawn_shrine quit_menu.
static func make_death_screen(info := {}, callbacks := {}) -> Screen:
	var s := _screen(callbacks, 0.82)
	var v := _center_panel(s, Vector2(480, 0))
	v.add_child(title_label("You Died", 44, Color(0.92, 0.38, 0.32), 6.0))
	var sub := "Floor %d" % int(info.get("floor", 1))
	if info.has("cause") and str(info.cause) != "":
		sub += " — slain by %s" % info.cause
	v.add_child(label(sub, 16, TEXT_DIM, {"serif": true, "italic": true,
		"align": HORIZONTAL_ALIGNMENT_CENTER}))
	v.add_child(gold_rule())
	var xp_pen := int(info.get("xp_penalty", 0))
	var gold_pen := int(info.get("gold_penalty", 0))
	if xp_pen > 0 or gold_pen > 0:
		var pen := "Death toll:"
		if xp_pen > 0:
			pen += "  −%d XP" % xp_pen
		if gold_pen > 0:
			pen += "  −%d gold" % gold_pen
		v.add_child(label(pen, 16, DANGER,
			{"bold": true, "align": HORIZONTAL_ALIGNMENT_CENTER}))
	else:
		v.add_child(label("No XP or gold lost.", 15, TEXT_DIM,
			{"align": HORIZONTAL_ALIGNMENT_CENTER}))
	_screen_button(s, callbacks, v,
		str(info.get("respawn_label", "Respawn  [R]")), "respawn", true)
	if info.get("shrine", false):
		_screen_button(s, callbacks, v, "Respawn at Shrine",
			"respawn_shrine")
	_screen_button(s, callbacks, v, "Quit to Menu", "quit_menu")
	return s


## Level-up (item 76). info: {level, points, stats:[{id,name,value,desc}]}
## +/- buttons emit action "stat_plus_<id>" / "stat_minus_<id>" and update
## the points/value labels optimistically only via set_level_up_state().
## ids: confirm later.
static func make_level_up_screen(info := {}, callbacks := {}) -> Screen:
	var s := _screen(callbacks, 0.70)
	var v := _center_panel(s, Vector2(520, 0))
	v.add_child(title_label("Level Up!", 40))
	v.add_child(label("You reached Level %d" % int(info.get("level", 2)),
		18, TEXT, {"serif": true, "italic": true,
		"align": HORIZONTAL_ALIGNMENT_CENTER}))
	var points_l := label("Skill points: %d" % int(info.get("points", 1)),
		17, GOLD_BRIGHT, {"bold": true,
		"align": HORIZONTAL_ALIGNMENT_CENTER})
	points_l.name = "Points"
	v.add_child(points_l)
	v.add_child(gold_rule())
	var stats: Array = info.get("stats", [
		{"id": "power", "name": "Power", "value": 10,
			"desc": "Weapon & skill damage"},
		{"id": "vitality", "name": "Vitality", "value": 10,
			"desc": "Max HP"},
		{"id": "focus", "name": "Focus", "value": 10, "desc": "Max MP"},
		{"id": "agility", "name": "Agility", "value": 10,
			"desc": "Move & sprint speed"},
	])
	for st in stats:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var name_l := label("%s — %s" % [st.get("name", "?"),
			st.get("desc", "")], 15, TEXT, {"wrap": true})
		name_l.custom_minimum_size.x = 300
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(name_l)
		var minus := button("−", Vector2(40, 40), false, 18)
		var val_l := label(str(st.get("value", 0)), 18, GOLD_BRIGHT,
			{"bold": true, "align": HORIZONTAL_ALIGNMENT_CENTER})
		val_l.custom_minimum_size.x = 48
		val_l.name = "Val_" + str(st.get("id", ""))
		var plus := button("+", Vector2(40, 40), true, 18)
		var sid := str(st.get("id", ""))
		minus.pressed.connect(func() -> void:
			_fire(s, callbacks, "stat_minus_" + sid))
		plus.pressed.connect(func() -> void:
			_fire(s, callbacks, "stat_plus_" + sid))
		h.add_child(minus)
		h.add_child(val_l)
		h.add_child(plus)
		v.add_child(h)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 12)
	v.add_child(btns)
	for spec in [["Confirm", "confirm", true], ["Later", "later", false]]:
		var b := button(spec[0], Vector2(180, 46), bool(spec[2]), 17)
		var id := str(spec[1])
		b.pressed.connect(func() -> void: _fire(s, callbacks, id))
		btns.add_child(b)
	s.set_meta("vbox", v)
	return s


static func set_level_up_state(screen: Screen, points: int,
		values: Dictionary) -> void:
	var v = screen.get_meta("vbox", null) as VBoxContainer
	if v == null:
		return
	var points_l := v.get_node_or_null("Points") as Label
	if points_l:
		points_l.text = "Skill points: %d" % points
	for id in values:
		# Val labels are nested in HBox rows; find recursively.
		var val_l := v.find_child("Val_" + str(id), true, false) as Label
		if val_l:
			val_l.text = str(values[id])


## Quest log (item 66, key J). quests: [{id,title,story,objectives:[String]
## or [{text,done}], rewards:String, main, tracked, complete}]
## Selecting a quest updates the detail pane internally.
## ids: back, track_<id>, untrack_<id> (button label flips on rebuild).
static func make_quest_log_screen(quests: Array,
		callbacks := {}) -> Screen:
	var s := _screen(callbacks, 0.78)
	var v := _center_panel(s, Vector2(860, 0), true)
	v.add_child(title_label("Quest Log", 34, INK, 4.0))
	v.add_child(gold_rule())
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 18)
	split.custom_minimum_size = Vector2(816, 430)
	v.add_child(split)
	var list_scroll := ScrollContainer.new()
	list_scroll.custom_minimum_size = Vector2(290, 430)
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(list_scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	list_scroll.add_child(list)
	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation", 8)
	split.add_child(detail)

	var show_detail := func(q: Dictionary) -> void:
		for child in detail.get_children():
			child.queue_free()
		detail.add_child(label(str(q.get("title", "Quest")), 24, INK,
			{"title": true, "weight": 700, "wrap": true}))
		var tag := "Main quest" if q.get("main", false) else "Side quest"
		if q.get("complete", false):
			tag += " · Complete ✓"
		detail.add_child(label(tag, 13, Color(0.45, 0.34, 0.18),
			{"bold": true}))
		if q.has("story"):
			detail.add_child(label(str(q.story), 16,
				Color(0.30, 0.21, 0.11),
				{"serif": true, "wrap": true}))
		detail.add_child(gold_rule())
		for obj in q.get("objectives", []):
			if obj is Dictionary:
				var done: bool = obj.get("done", false)
				detail.add_child(label(("✓ " if done else "◇ ")
					+ str(obj.get("text", "")), 15,
					Color(0.35, 0.45, 0.25) if done
					else Color(0.30, 0.21, 0.11), {"wrap": true}))
			else:
				detail.add_child(label("◇ " + str(obj), 15,
					Color(0.30, 0.21, 0.11), {"wrap": true}))
		if q.has("rewards") and str(q.rewards) != "":
			detail.add_child(label("Rewards: " + str(q.rewards), 15,
				Color(0.50, 0.36, 0.12), {"bold": true, "wrap": true}))
		var tracked: bool = q.get("tracked", false)
		var track_b := button("Untrack" if tracked else "Track Quest",
			Vector2(200, 42), not tracked, 16)
		track_b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var qid := str(q.get("id", ""))
		track_b.pressed.connect(func() -> void:
			_fire(s, callbacks,
				("untrack_" if tracked else "track_") + qid))
		detail.add_child(track_b)

	if quests.is_empty():
		list.add_child(label("No quests yet.", 16, INK, {"serif": true}))
		show_detail.call({"title": "The road awaits",
			"story": "Speak with the folk of Emberfall to begin."})
	else:
		for q in quests:
			var prefix := "◆ " if q.get("main", false) else "◇ "
			if q.get("complete", false):
				prefix = "✓ "
			var b := button(prefix + str(q.get("title", "Quest")),
				Vector2(270, 42), bool(q.get("tracked", false)), 15)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			var quest: Dictionary = q
			b.pressed.connect(func() -> void: show_detail.call(quest))
			list.add_child(b)
		show_detail.call(quests[0])
	_screen_button(s, callbacks, v, "Close  [J]", "back", true)
	return s


## Loading (item 84) — progress is whatever the coordinator reports via
## set_loading_progress(); nothing is faked here.
static func make_loading_screen(tip := "", title := "Bladebound") -> Screen:
	var s := _screen({}, 1.0)
	var v := _center_panel(s, Vector2(620, 0))
	v.add_child(title_label(title, 42, GOLD_BRIGHT, 6.0))
	v.add_child(label("Floating Castle", 18, TEXT_DIM,
		{"serif": true, "italic": true,
		"align": HORIZONTAL_ALIGNMENT_CENTER}))
	v.add_child(gold_rule())
	var bar := ProgressBar.new()
	bar.name = "LoadBar"
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.value = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(560, 14)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.07, 0.06)
	bg.border_color = GOLD_DIM
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = GOLD
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	v.add_child(bar)
	var status := label("Loading…", 15, TEXT_DIM,
		{"align": HORIZONTAL_ALIGNMENT_CENTER})
	status.name = "LoadStatus"
	v.add_child(status)
	if tip != "":
		v.add_child(label("Tip: " + tip, 15, Color(0.88, 0.80, 0.62),
			{"serif": true, "italic": true, "wrap": true,
			"align": HORIZONTAL_ALIGNMENT_CENTER}))
	s.set_meta("vbox", v)
	return s


static func set_loading_progress(screen: Screen, frac: float,
		status_text := "") -> void:
	var v = screen.get_meta("vbox", null) as VBoxContainer
	if v == null:
		return
	var bar := v.get_node_or_null("LoadBar") as ProgressBar
	if bar:
		bar.value = clampf(frac, 0.0, 1.0)
	if status_text != "":
		var status := v.get_node_or_null("LoadStatus") as Label
		if status:
			status.text = status_text


## Main menu (item 85, panel only — animated bg scene is coordinator's).
## ids: continue new_game settings help credits quit.
static func make_main_menu_screen(callbacks := {},
		can_continue := false) -> Screen:
	var s := _screen(callbacks, 0.45)
	var v := _center_panel(s, Vector2(440, 0))
	v.add_child(title_label("Bladebound", 48, GOLD_BRIGHT, 6.0))
	v.add_child(label("Floating Castle", 19, TEXT_DIM,
		{"serif": true, "italic": true,
		"align": HORIZONTAL_ALIGNMENT_CENTER}))
	v.add_child(gold_rule())
	var cont := _screen_button(s, callbacks, v, "Continue", "continue",
		can_continue)
	cont.disabled = not can_continue
	_screen_button(s, callbacks, v, "New Game", "new_game", not can_continue)
	_screen_button(s, callbacks, v, "Settings", "settings")
	_screen_button(s, callbacks, v, "Help & Controls", "help")
	_screen_button(s, callbacks, v, "Credits", "credits")
	_screen_button(s, callbacks, v, "Quit", "quit")
	return s


## Credits (item 159). entries: [[heading, body], ...] — coordinator passes
## the honest CC0/CC-BY/OFL list. ids: back.
static func make_credits_screen(entries: Array,
		callbacks := {}) -> Screen:
	var s := _screen(callbacks, 0.85)
	var v := _center_panel(s, Vector2(640, 0))
	v.add_child(title_label("Credits", 34))
	v.add_child(gold_rule())
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(596, 440)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 10)
	scroll.add_child(rows)
	for e in entries:
		rows.add_child(label(str(e[0]), 17, GOLD_BRIGHT, {"bold": true}))
		rows.add_child(label(str(e[1]), 14, TEXT_DIM, {"wrap": true}))
	_screen_button(s, callbacks, v, "Back", "back", true)
	return s


## Whole-UI theme (fonts + button/panel defaults) at a UI scale (item 87).
## Coordinator: get_tree().root.theme = UiKit.make_theme(ui_scale) — or set
## on a CanvasLayer's top Control. Existing explicit overrides still win.
static func make_theme(ui_scale := 1.0) -> Theme:
	var t := Theme.new()
	t.default_font = body_font()
	t.default_font_size = int(round(16.0 * ui_scale))
	t.set_font("font", "Label", body_font())
	t.set_font_size("font_size", "Label", int(round(16.0 * ui_scale)))
	t.set_color("font_color", "Label", TEXT)
	t.set_font("font", "Button", body_font(true))
	t.set_font_size("font_size", "Button", int(round(16.0 * ui_scale)))
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", GOLD_BRIGHT)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		t.set_stylebox(state, "Button", button_style(state))
	t.set_stylebox("panel", "PanelContainer", panel_style(false))
	t.set_stylebox("panel", "Panel", panel_style(false))
	t.set_font("font", "LineEdit", body_font())
	t.set_font_size("font_size", "LineEdit", int(round(16.0 * ui_scale)))
	return t


# ---- FPS widget + auto-quality tuner (item 88) --------------------------------

class AutoQuality:
	extends RefCounted
	## Frame-time EMA tuner with hysteresis. Coordinator polls each frame:
	##   if tuner.sample(delta): apply(tuner.settings())
	## or connects quality_changed(level, settings). Levels 0..3.
	signal quality_changed(level: int, settings: Dictionary)

	var target_fps := 60.0
	var quality_level := 2  # start Medium; steps down fast, up slowly
	var ema_ms := 16.7
	var enabled := true
	var _slow_time := 0.0
	var _fast_time := 0.0
	var _cooldown := 0.0
	var _warmup := 2.0  # ignore scene-load hitches

	func _init(start_level := 2, p_target_fps := 60.0) -> void:
		quality_level = clampi(start_level, 0, 3)
		target_fps = p_target_fps

	## Feed real frame delta. Returns true when the level changed.
	func sample(delta: float) -> bool:
		if not enabled or delta <= 0.0:
			return false
		if _warmup > 0.0:
			_warmup -= delta
			ema_ms = lerpf(ema_ms, delta * 1000.0, 0.05)
			return false
		# Clamp tab-out / hitch spikes so one frame can't tank quality.
		var ms := clampf(delta * 1000.0, 1.0, 100.0)
		ema_ms = lerpf(ema_ms, ms, 0.04)
		_cooldown = maxf(0.0, _cooldown - delta)
		var budget := 1000.0 / target_fps
		if ema_ms > budget * 1.18:
			_slow_time += delta
			_fast_time = 0.0
		elif ema_ms < budget * 0.68:
			_fast_time += delta
			_slow_time = 0.0
		else:
			_slow_time = 0.0
			_fast_time = 0.0
		if _cooldown > 0.0:
			return false
		if _slow_time >= 2.0 and quality_level > 0:
			return _set_level(quality_level - 1)
		if _fast_time >= 8.0 and quality_level < 3:
			return _set_level(quality_level + 1)
		return false

	func _set_level(level: int) -> bool:
		quality_level = clampi(level, 0, 3)
		_slow_time = 0.0
		_fast_time = 0.0
		_cooldown = 5.0
		quality_changed.emit(quality_level, settings())
		return true

	## Manual preset (settings screen): "auto|low|medium|high".
	func set_preset(preset: String) -> void:
		match preset.to_lower():
			"low":
				enabled = false
				_set_level(0)
			"medium":
				enabled = false
				_set_level(2)
			"high":
				enabled = false
				_set_level(3)
			_:
				enabled = true

	func level_name() -> String:
		return ["Low", "Balanced", "Medium", "High"][quality_level]

	func fps() -> float:
		return 1000.0 / maxf(0.01, ema_ms)

	## Knobs the coordinator maps onto chunk density / shadows / particles.
	## density values are multipliers against the current authored counts.
	func settings() -> Dictionary:
		match quality_level:
			0:
				return {"level": 0, "name": "Low", "grass_density": 0.25,
					"tree_density": 0.55, "prop_density": 0.6,
					"particle_scale": 0.4, "shadow_enabled": false,
					"shadow_size": 1024, "view_distance": 220.0,
					"chunk_radius": 3, "msaa": 0, "glow": false}
			1:
				return {"level": 1, "name": "Balanced",
					"grass_density": 0.5, "tree_density": 0.75,
					"prop_density": 0.8, "particle_scale": 0.65,
					"shadow_enabled": true, "shadow_size": 2048,
					"view_distance": 300.0, "chunk_radius": 4,
					"msaa": 0, "glow": true}
			3:
				return {"level": 3, "name": "High", "grass_density": 1.25,
					"tree_density": 1.0, "prop_density": 1.0,
					"particle_scale": 1.0, "shadow_enabled": true,
					"shadow_size": 4096, "view_distance": 460.0,
					"chunk_radius": 6, "msaa": 2, "glow": true}
			_:
				return {"level": 2, "name": "Medium", "grass_density": 0.85,
					"tree_density": 0.9, "prop_density": 0.95,
					"particle_scale": 0.85, "shadow_enabled": true,
					"shadow_size": 2048, "view_distance": 380.0,
					"chunk_radius": 5, "msaa": 0, "glow": true}

	## Applies the viewport-side knobs directly; density/shadow knobs are
	## the coordinator's (they live in main.gd's chunk/light code).
	func apply_to_viewport(viewport: Viewport) -> void:
		var msaa := int(settings().msaa)
		viewport.msaa_3d = (Viewport.MSAA_2X if msaa >= 2
			else Viewport.MSAA_DISABLED) as Viewport.MSAA


class FpsWidget:
	extends PanelContainer
	## Small FPS / frame-ms / quality readout. Toggle with F3 (coordinator
	## flips .visible). Optionally attach an AutoQuality to also drive it:
	## widget.tuner = tuner  → sample() is called for you each frame.
	var tuner: AutoQuality = null
	var show_quality := true
	var _label: Label
	var _accum := 0.0
	var _frames := 0
	var _ema_ms := 16.7

	func _init() -> void:
		add_theme_stylebox_override("panel",
			UiKit.panel_style(false, false, 0.72))
		mouse_filter = MOUSE_FILTER_IGNORE
		_label = UiKit.label("— FPS", 14, UiKit.TEXT, {"bold": true})
		add_child(_label)
		custom_minimum_size = Vector2(168, 34)

	func _process(delta: float) -> void:
		if tuner:
			tuner.sample(delta)
		if not visible:
			return
		_ema_ms = lerpf(_ema_ms, clampf(delta * 1000.0, 0.1, 100.0), 0.06)
		_accum += delta
		_frames += 1
		if _accum >= 0.25:
			var fps := float(_frames) / _accum
			_accum = 0.0
			_frames = 0
			var col := UiKit.GOOD if fps >= 55.0 else \
				(Color(1.0, 0.85, 0.4) if fps >= 30.0 else UiKit.DANGER)
			_label.add_theme_color_override("font_color", col)
			var text := "%d FPS · %.1f ms" % [int(round(fps)), _ema_ms]
			if show_quality and tuner:
				text += " · %s" % tuner.level_name()
			_label.text = text


static func make_fps_widget(tuner: AutoQuality = null) -> FpsWidget:
	var w := FpsWidget.new()
	w.tuner = tuner
	return w
