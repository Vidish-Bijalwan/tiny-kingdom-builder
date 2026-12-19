class_name UiKit
extends RefCounted
## Bladebound ANCIENT-FANTASY UI kit (Lane 7 redesign).
##
## Design standard = Vidish's references (references/REFERENCES.md):
##  batch6-ui  fantasy kit (segmented bar in metal frame, ornate panels,
##             celtic round frame, scroll/quest icon), Driftmoon parchment
##             skills panel + inventory grid + red/blue orbs, Valkyrie
##             character select (diamond class icons, stat rows, red
##             CHOOSE plaque), top-down HUD (framed HP/MP, currency
##             counters, round minimap, round menu buttons)
##  batch11-hud Witcher wolf-medallion HP + circular minimap + clock +
##             quest tracker under it; Dark Souls boss name + long bar,
##             item slots; party frames with weapon/shield slots
##  batch10    party portrait frames + segmented bars, XP strip top,
##             quest panel top-right, minimap
##  batch13    treasure-map parchment, banner cartouche, compass rose
##  batch5     SAO clean readable HUD text over the world
##
## Materials, not flat boxes: every panel/button/slot is a procedural
## texture (aged parchment / carved dark wood / tooled leather / bronze)
## generated ONCE and cached (static _tex_cache), drawn as 9-slice
## StyleBoxTexture. Ornaments (corner flourishes, rivets, wax seals,
## ribbons, compass ring, medallions) are vector _draw on controls that
## only redraw on resize or value change — no per-frame ornate redraw.
##
## Fonts (SIL OFL 1.1, assets/CREDITS-ui.md): Cinzel display serif,
## IM Fell English aged serif, Alegreya Sans body.
##
## COMPONENT API (all static factories unless noted):
##  panel_style(ornate, parchment, alpha) -> StyleBox   [compat]
##  button_style(state, accent) -> StyleBoxFlat         [compat: callers
##      mutate border_color, so this stays flat; button() uses plaques]
##  make_ancient_panel(kind="leather"|"parchment"|"wood"|"scroll")
##      -> PanelContainer with corner-ornament overlay
##  make_title_ribbon(text, width, accent=false) -> TitleRibbon
##  make_wax_seal(glyph="B", diameter=44) -> WaxSeal
##  button(text, min_size, accent, font_size) -> Button (wood plaque;
##      accent = deep-red Valkyrie plaque)
##  make_diamond_icon(glyph, selected, size) -> DiamondIcon (Button)
##  make_stat_bar(kind, frac, width, height) -> StatBar
##      kind hp|mp|stamina|xp|boss|gold ; bar.set_frac(f, ghost_f=-1)
##      bar.set_text("120 / 160")
##  make_xp_strip(frac, width) -> StatBar (thin rune strip)
##  make_medallion(glyph, level, diameter) -> Medallion
##      .set_level(n) .set_hp_arc(frac)
##  make_player_frame(name, level, glyph) -> PlayerFrame
##      .set_identity(name, level) .set_values({hp,mp,stamina,xp,
##        hp_text,mp_text,stamina_text})  fractions 0..1
##  make_hotbar_slot(key, icon, count) -> HotbarSlot (Button)
##      .set_cooldown(frac, seconds) .set_count(n) .set_selected(bool)
##  make_hotbar(specs) -> PanelContainer tray; specs [[key,icon,count]]
##      slots reachable via tray.get_meta("slots")
##  make_minimap_frame(diameter) -> MinimapFrame (mouse-ignore overlay;
##      place exactly over the map canvas) .set_clock(frac, "07:42")
##      .set_heading(radians)
##  make_quest_tracker(quests, width, max_shown) -> PanelContainer
##      (pinned parchment scroll) + update_quest_tracker(panel, quests)
##  make_party_frames(members, width) -> PanelContainer
##  make_chat_panel(width, height) -> PanelContainer
##      add_chat_line(panel, text, color) ; tabs in meta("tabs")
##  make_currency_pill(glyph, amount) -> CurrencyPill .set_amount(n)
##  make_boss_bar(name, phases, width) + set_boss_bar(panel, f, phase,
##      enraged)                                            [compat]
##  make_tooltip(item, width) / tooltip_text(item) / make_item_slot(...)
##  make_tutorial_pill / make_nameplate / make_damage_number [compat]
##  Screens: make_pause/settings/help/death/level_up/quest_log/loading/
##      main_menu/credits_screen(...) -> Screen (action/value_changed)
##  make_theme(ui_scale) / AutoQuality / make_fps_widget    [compat]

const GOLD := Color(0.85, 0.68, 0.35)
const GOLD_BRIGHT := Color(1.0, 0.88, 0.52)
const GOLD_DIM := Color(0.55, 0.43, 0.24)
const BRONZE := Color(0.66, 0.47, 0.24)
const BRONZE_DARK := Color(0.38, 0.26, 0.13)
const BRONZE_LIGHT := Color(0.92, 0.72, 0.40)
const WOOD := Color(0.34, 0.21, 0.11)
const WOOD_DARK := Color(0.20, 0.12, 0.06)
const LEATHER := Color(0.17, 0.12, 0.085)
const WAX := Color(0.55, 0.13, 0.11)
const WAX_LIGHT := Color(0.78, 0.26, 0.20)
const INK := Color(0.23, 0.16, 0.09)
const INK_SOFT := Color(0.42, 0.30, 0.16)
const PARCHMENT := Color(0.90, 0.81, 0.61)
const PARCHMENT_DARK := Color(0.78, 0.66, 0.45)
const PANEL_BG := Color(0.075, 0.065, 0.055, 0.96)
const PANEL_BG_SOFT := Color(0.10, 0.09, 0.075, 0.88)
const TEXT := Color(0.96, 0.92, 0.83)
const TEXT_DIM := Color(0.78, 0.74, 0.66)
const DANGER := Color(0.85, 0.30, 0.24)
const GOOD := Color(0.45, 0.85, 0.45)

const BAR_COLORS := {
	"hp": Color(0.30, 0.78, 0.32), "mp": Color(0.22, 0.50, 0.95),
	"stamina": Color(0.62, 0.85, 0.30), "xp": Color(0.72, 0.52, 0.98),
	"boss": Color(0.82, 0.18, 0.14), "gold": Color(0.95, 0.72, 0.25),
	"enemy": Color(0.85, 0.30, 0.22),
}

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
static var _tex_cache := {}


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


# ---- Procedural material textures (generated once, cached) ----------------
## One 288px panel texture per kind, 9-sliced at 34px: carved wood frame
## with grain, bronze inlay line, corner plates + rivets, and a parchment
## or tooled-leather field with blotches, fibres and burnt edges.

static func _noise(seed_v: int, freq: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = seed_v
	n.frequency = freq
	n.fractal_octaves = 4
	return n


static func _rivet_shade(x: float, y: float, cx: float, cy: float,
		r: float) -> float:
	var d := Vector2(x - cx, y - cy).length()
	if d > r:
		return -1.0
	var hl := clampf(1.0 - Vector2(x - cx + r * 0.35,
		y - cy + r * 0.35).length() / (r * 1.4), 0.0, 1.0)
	return 0.45 + 0.75 * hl - 0.35 * (d / r)


static func _panel_texture(kind: String) -> Texture2D:
	if kind == "scroll":
		kind = "parchment"  # same aged sheet, seal/pins differ
	var key := "panel_" + kind
	if _tex_cache.has(key):
		return _tex_cache[key]
	var S := 192
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var blotch := _noise(7101, 0.012)
	var grain := _noise(7102, 0.09)
	var fine := _noise(7103, 0.35)
	var rivets := [Vector2(17, 17), Vector2(S - 17, 17),
		Vector2(17, S - 17), Vector2(S - 17, S - 17),
		Vector2(S * 0.5, 15), Vector2(S * 0.5, S - 15),
		Vector2(15, S * 0.5), Vector2(S - 15, S * 0.5)]
	for y in S:
		for x in S:
			var d := float(mini(mini(x, y), mini(S - 1 - x, S - 1 - y)))
			var b := blotch.get_noise_2d(x, y) * 0.5 + 0.5
			var g := grain.get_noise_2d(x * 0.35, y * 2.6) * 0.5 + 0.5
			var f := fine.get_noise_2d(x, y) * 0.5 + 0.5
			var col: Color
			if d < 3.0:
				col = Color(0.08, 0.05, 0.03)  # outer shadow edge
			elif d < 24.0:
				# Carved wood frame: plank grain + bevel light top/left.
				var plank := 0.85 + 0.3 * sin(float(x + y) * 0.55
					+ g * 9.0)
				col = WOOD_DARK.lerp(WOOD, clampf(g * plank, 0.0, 1.0))
				col = col.lerp(Color(0.48, 0.32, 0.17), b * 0.35)
				if x < 24 or y < 24:
					col = col.lightened(0.16)
				if x > S - 25 or y > S - 25:
					col = col.darkened(0.22)
				# Corner plates (bronze L) inside 52px of a corner.
				var cx := mini(x, S - 1 - x)
				var cy := mini(y, S - 1 - y)
				if cx < 54 and cy < 54 and d > 5.0:
					var diag := absf(float(cx - cy))
					if diag < 7.0 or (cx < 34 and cy < 34 and d > 13.0):
						col = BRONZE_DARK.lerp(BRONZE, b)
			elif d < 28.0:
				col = BRONZE_DARK.lerp(BRONZE_LIGHT,
					clampf((d - 24.0) / 4.0, 0.0, 1.0) * (0.6 + 0.4 * f))
			elif d < 32.0:
				col = Color(0.10, 0.07, 0.04)  # groove
			else:
				if kind == "parchment" or kind == "scroll":
					col = PARCHMENT_DARK.lerp(
						Color(0.93, 0.85, 0.66), b)
					col = col.lerp(Color(0.72, 0.55, 0.34),
						pow(1.0 - b, 3.0) * 0.55)  # age stains
					if f > 0.86:
						col = col.darkened(0.10)  # fibres / flecks
					var burn := clampf(1.0 - (d - 32.0) / 26.0,
						0.0, 1.0)
					col = col.lerp(Color(0.55, 0.38, 0.20),
						burn * burn * 0.45)  # burnt/inked edge
				elif kind == "wood":
					col = WOOD_DARK.lerp(WOOD, g)
					if int(y) % 46 < 2:
						col = col.darkened(0.45)  # plank seams
					col = col.lerp(Color(0.45, 0.30, 0.16), b * 0.3)
				else:  # leather
					col = Color(0.115, 0.085, 0.06).lerp(
						Color(0.23, 0.17, 0.11), b)
					if f > 0.88:
						col = col.darkened(0.18)  # tooling pores
					var vig := clampf(1.0 - (d - 32.0) / 60.0,
						0.0, 1.0)
					col = col.darkened(vig * 0.25)
					# Stitched seam just inside the groove.
					if d >= 38.0 and d < 40.0 \
							and int(x + y) % 14 < 7:
						col = Color(0.62, 0.50, 0.30)
			for rv in (rivets if d < 26.0 else []):
				var sh := _rivet_shade(x, y, rv.x, rv.y, 5.5)
				if sh >= 0.0:
					col = BRONZE_DARK.lerp(BRONZE_LIGHT,
						clampf(sh, 0.0, 1.0))
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _plaque_texture(state: String, accent: bool) -> Texture2D:
	var key := "plaque_%s_%s" % [state, accent]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var W := 192
	var H := 72
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var blotch := _noise(7201, 0.02)
	var grain := _noise(7202, 0.08)
	for y in H:
		for x in W:
			var d := float(mini(mini(x, y), mini(W - 1 - x, H - 1 - y)))
			var b := blotch.get_noise_2d(x, y) * 0.5 + 0.5
			var g := grain.get_noise_2d(x * 0.3, y * 2.8) * 0.5 + 0.5
			var col: Color
			if accent:
				col = Color(0.30, 0.07, 0.06).lerp(
					Color(0.52, 0.13, 0.10), b)  # Valkyrie red
			else:
				col = WOOD_DARK.lerp(WOOD, g)
				col = col.lerp(Color(0.46, 0.31, 0.17), b * 0.35)
			# Vertical sheen: lit top, shadowed bottom (carved plaque).
			col = col.lightened(clampf(0.22 - float(y) / H * 0.34,
				-0.2, 0.25))
			if state == "hover":
				col = col.lerp(Color(0.85, 0.58, 0.22), 0.30)
			elif state == "pressed":
				col = col.darkened(0.28)
			elif state == "disabled":
				col = col.lerp(Color(0.22, 0.21, 0.20), 0.75)
			if d < 3.0:
				col = Color(0.07, 0.045, 0.03)
			elif d < 7.0:
				col = BRONZE_DARK.lerp(BRONZE_LIGHT,
					0.35 + 0.65 * float(y < int(H / 2.0)))
				if state == "hover" or state == "focus":
					col = col.lerp(GOLD_BRIGHT, 0.65)
				elif state == "disabled":
					col = col.lerp(Color(0.3, 0.3, 0.3), 0.7)
			elif d < 9.0:
				col = Color(0.09, 0.06, 0.035)
			for rv in ([Vector2(14, H * 0.5), Vector2(W - 14, H * 0.5)]
					if x < 26 or x > W - 26 else []):
				var sh := _rivet_shade(x, y, rv.x, rv.y, 4.5)
				if sh >= 0.0:
					col = BRONZE_DARK.lerp(BRONZE_LIGHT,
						clampf(sh, 0.0, 1.0))
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _slot_texture() -> Texture2D:
	if _tex_cache.has("slot"):
		return _tex_cache["slot"]
	var S := 96
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var blotch := _noise(7301, 0.03)
	var fine := _noise(7302, 0.3)
	for y in S:
		for x in S:
			var d := float(mini(mini(x, y), mini(S - 1 - x, S - 1 - y)))
			var b := blotch.get_noise_2d(x, y) * 0.5 + 0.5
			var f := fine.get_noise_2d(x, y) * 0.5 + 0.5
			var col: Color
			if d < 3.0:
				col = Color(0.06, 0.045, 0.03)
			elif d < 11.0:
				# Carved stone/bronze frame, lit top-left.
				col = Color(0.30, 0.27, 0.24).lerp(
					Color(0.48, 0.42, 0.34), b)
				col = col.lerp(BRONZE, 0.35)
				if x < 11 or y < 11:
					col = col.lightened(0.18)
				if x > S - 12 or y > S - 12:
					col = col.darkened(0.25)
			elif d < 14.0:
				col = BRONZE_DARK.lerp(BRONZE_LIGHT, f)
			else:
				# Recessed dark socket with inner shadow at top.
				col = Color(0.075, 0.06, 0.05).lerp(
					Color(0.16, 0.125, 0.09), b)
				var sh := clampf(1.0 - (d - 14.0) / 18.0, 0.0, 1.0)
				if y < int(S / 2.0):
					col = col.darkened(sh * 0.5)
				else:
					col = col.lightened(sh * 0.12)
			for rv in ([Vector2(11, 11), Vector2(S - 11, 11),
					Vector2(11, S - 11), Vector2(S - 11, S - 11)]
					if d < 22.0 else []):
				var sh2 := _rivet_shade(x, y, rv.x, rv.y, 4.0)
				if sh2 >= 0.0:
					col = BRONZE_DARK.lerp(BRONZE_LIGHT,
						clampf(sh2, 0.0, 1.0))
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache["slot"] = tex
	return tex


static func _style_from(tex: Texture2D, margin: float,
		alpha := 1.0) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = tex
	s.texture_margin_left = margin
	s.texture_margin_right = margin
	s.texture_margin_top = margin
	s.texture_margin_bottom = margin
	s.modulate_color = Color(1, 1, 1, alpha)
	# Content sits inside the carved frame + groove (~32px in texture).
	s.content_margin_left = margin + 2.0
	s.content_margin_right = margin + 2.0
	s.content_margin_top = margin - 2.0
	s.content_margin_bottom = margin - 2.0
	return s


# ---- Panel / button styles --------------------------------------------------

const AncientStyleBoxScript := preload(
	"res://scripts/ancient_style_box.gd")


static func _ancient_style(kind: String,
		alpha := 1.0) -> StyleBox:
	return AncientStyleBoxScript.new(_panel_texture(kind), 34.0, alpha)


## Ancient panel: carved wood frame + bronze inlay + rivets around a
## parchment (parchment=true) or tooled-leather field.
## AncientStyleBox (StyleBoxTexture) with bg_color/border_color
## compat properties — mutation by existing callers keeps working
## (bg_color tints the material). Not a StyleBoxFlat: typed
## `-> StyleBoxFlat` callers must widen to StyleBox (see
## scripts/ancient_style_box.gd).
static func panel_style(ornate := false, parchment := false,
		alpha := -1.0) -> StyleBox:
	var kind := "parchment" if parchment else "leather"
	var s := _ancient_style(kind, alpha if alpha >= 0.0 else 1.0)
	if not ornate:
		s.content_margin_left = 32.0
		s.content_margin_right = 32.0
		s.content_margin_top = 28.0
		s.content_margin_bottom = 28.0
	return s


static func panel_style_kind(kind: String,
		alpha := 1.0) -> StyleBox:
	return _ancient_style(kind, alpha)


## Flat fallback kept for callers that mutate border_color (shop rows,
## skill nodes). Still wood/bronze, never a thin gold box on black.
static func button_style(state := "normal", accent := false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	match state:
		"hover":
			s.bg_color = Color(0.36, 0.24, 0.12, 0.98)
			s.border_color = GOLD_BRIGHT
		"pressed":
			s.bg_color = Color(0.24, 0.15, 0.08, 1.0)
			s.border_color = GOLD_BRIGHT
		"disabled":
			s.bg_color = Color(0.13, 0.12, 0.11, 0.78)
			s.border_color = Color(0.38, 0.35, 0.31)
		"focus":
			s.bg_color = Color(0, 0, 0, 0)
			s.border_color = Color(GOLD_BRIGHT, 0.95)
		_:
			s.bg_color = Color(0.42, 0.13, 0.10, 0.98) if accent \
				else Color(0.23, 0.15, 0.09, 0.97)
			s.border_color = BRONZE_LIGHT if accent else BRONZE
	s.set_border_width_all(2)
	s.set_corner_radius_all(3)
	s.set_content_margin_all(10.0)
	s.content_margin_left = 16.0
	s.content_margin_right = 16.0
	s.shadow_color = Color(0, 0, 0, 0.55)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0, 2)
	return s


static func plaque_style(state := "normal",
		accent := false) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = _plaque_texture(state, accent)
	s.texture_margin_left = 22.0
	s.texture_margin_right = 22.0
	s.texture_margin_top = 16.0
	s.texture_margin_bottom = 16.0
	s.content_margin_left = 18.0
	s.content_margin_right = 18.0
	s.content_margin_top = 8.0
	s.content_margin_bottom = 8.0
	return s


static func slot_style(tint := Color.WHITE) -> StyleBoxTexture:
	var s := _style_from(_slot_texture(), 16.0)
	s.modulate_color = tint
	s.content_margin_left = 6.0
	s.content_margin_right = 6.0
	s.content_margin_top = 6.0
	s.content_margin_bottom = 6.0
	return s


# ---- Ornaments ---------------------------------------------------------------

## Bronze corner flourishes (double L + diamond + rivet), drawn once per
## resize. Replaces the old thin L brackets.
static func draw_corner_brackets(ci: CanvasItem, rect: Rect2,
		color := BRONZE_LIGHT, arm := 30.0, width := 2.5,
		inset := 5.0) -> void:
	var r := rect.grow(-inset)
	var corners := [r.position, Vector2(r.end.x, r.position.y),
		Vector2(r.position.x, r.end.y), r.end]
	var dirs := [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]
	for i in 4:
		var c: Vector2 = corners[i]
		var d: Vector2 = dirs[i]
		for off in [0.0, 6.0]:
			var o := Vector2(d.x * off, d.y * off)
			var a: float = arm - float(off) * 1.6
			ci.draw_line(c + o, c + o + Vector2(d.x * a, 0),
				Color(color, 0.95 - off * 0.06), width, true)
			ci.draw_line(c + o, c + o + Vector2(0, d.y * a),
				Color(color, 0.95 - off * 0.06), width, true)
		ci.draw_circle(c + Vector2(d.x * 3, d.y * 3), 3.2, color)
		ci.draw_circle(c + Vector2(d.x * 2, d.y * 2), 1.3,
			Color(1, 0.95, 0.8))
		var dia := c + Vector2(d.x * (arm + 4), d.y * 3)
		ci.draw_colored_polygon(PackedVector2Array([
			dia + Vector2(0, -4), dia + Vector2(3, 0),
			dia + Vector2(0, 4), dia + Vector2(-3, 0)]), color)


class Ornament:
	extends Control
	var mode := "rule"  # "rule" | "brackets"
	var color := Color(0.92, 0.72, 0.40)

	func _init(p_mode := "rule", p_color := Color(0.92, 0.72, 0.40)) -> void:
		mode = p_mode
		color = p_color
		mouse_filter = MOUSE_FILTER_IGNORE
		if mode == "rule":
			custom_minimum_size = Vector2(80, 16)
		resized.connect(queue_redraw)

	func _draw() -> void:
		if mode == "brackets":
			UiKit.draw_corner_brackets(self, Rect2(Vector2.ZERO, size),
				color, 30.0, 2.5, 6.0)
			return
		# Engraved rule: tapered bronze lines, centre + side diamonds.
		var y := size.y * 0.5
		var mid := size.x * 0.5
		for seg in [[6.0, mid - 16.0], [mid + 16.0, size.x - 6.0]]:
			draw_line(Vector2(seg[0], y + 1), Vector2(seg[1], y + 1),
				Color(0, 0, 0, 0.45), 2.2, true)
			draw_line(Vector2(seg[0], y), Vector2(seg[1], y),
				Color(color, 0.9), 1.8, true)
		for cx in [mid, 10.0, size.x - 10.0]:
			var d := 6.0 if cx == mid else 4.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx, y - d), Vector2(cx + d * 0.72, y),
				Vector2(cx, y + d), Vector2(cx - d * 0.72, y)]), color)
			draw_circle(Vector2(cx, y), 1.4, Color(0.2, 0.12, 0.05))


## Engraved bronze rule with centre diamond, for under titles.
static func gold_rule(width := 0.0) -> Control:
	var o := Ornament.new("rule", BRONZE_LIGHT)
	if width > 0.0:
		o.custom_minimum_size.x = width
	return o


## Full-rect corner-flourish overlay; add as last child of a panel.
static func corner_brackets(color := BRONZE_LIGHT) -> Control:
	var o := Ornament.new("brackets", color)
	o.set_anchors_preset(Control.PRESET_FULL_RECT)
	return o


class AncientPanel:
	extends PanelContainer
	## Material panel that draws its own corner flourishes (and an
	## optional wax seal) in _draw — a PanelContainer would otherwise
	## stretch overlay children to the content rect.
	var ornament_color := Color(0.92, 0.72, 0.40)
	var seal_glyph := ""

	func _init(kind := "leather", alpha := 1.0) -> void:
		add_theme_stylebox_override("panel",
			UiKit.panel_style_kind(kind, alpha))
		ornament_color = UiKit.BRONZE if kind in ["parchment", "scroll"] \
			else UiKit.BRONZE_LIGHT
		resized.connect(queue_redraw)

	func _draw() -> void:
		UiKit.draw_corner_brackets(self, Rect2(Vector2.ZERO, size),
			ornament_color, 30.0, 2.5, 6.0)
		if seal_glyph != "":
			UiKit.draw_wax_seal(self,
				Vector2(size.x - 30.0, 30.0), 19.0, seal_glyph)


## PanelContainer with material texture + corner flourishes.
## kind: leather | parchment | wood | scroll (pinned-quest parchment).
static func make_ancient_panel(kind := "leather",
		alpha := 1.0) -> PanelContainer:
	return AncientPanel.new(kind, alpha)


class WaxSeal:
	extends Control
	var glyph := "B"
	var diameter := 44.0

	func _init(p_glyph := "B", p_diameter := 44.0) -> void:
		glyph = p_glyph
		diameter = p_diameter
		custom_minimum_size = Vector2(diameter, diameter)
		mouse_filter = MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		UiKit.draw_wax_seal(self, size * 0.5,
			minf(size.x, size.y) * 0.46, glyph)


static func make_wax_seal(glyph := "B", diameter := 44.0) -> WaxSeal:
	return WaxSeal.new(glyph, diameter)


static func draw_wax_seal(ci: CanvasItem, c: Vector2, r: float,
		glyph: String) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * float(i) / 28.0
		var rr := r * (1.0 + 0.07 * sin(a * 3.0 + 1.7)
			+ 0.05 * sin(a * 7.0))
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(pts, WAX.darkened(0.25))
	var pts2 := PackedVector2Array()
	for i in 28:
		var a := TAU * float(i) / 28.0
		var rr := r * 0.92 * (1.0 + 0.06 * sin(a * 3.0 + 1.7))
		pts2.append(c + Vector2(cos(a), sin(a)) * rr + Vector2(-1, -1))
	ci.draw_colored_polygon(pts2, WAX)
	ci.draw_arc(c, r * 0.68, 0, TAU, 40, WAX_LIGHT.lightened(0.15),
		2.0, true)
	ci.draw_arc(c, r * 0.60, 0, TAU, 40, WAX.darkened(0.35), 1.6, true)
	var fs := int(r * 0.95)
	ci.draw_string(title_font(800),
		Vector2(c.x - r, c.y + fs * 0.36), glyph,
		HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs,
		Color(0.98, 0.80, 0.62, 0.95))


class TitleRibbon:
	extends Control
	## Banner cartouche (batch13 map title / batch6 registration plaque):
	## folded ribbon ends, stitched edges, Cinzel lettering.
	var text := ""
	var accent := false
	var font_size := 24
	var _label: Label

	func _init(p_text := "", width := 360.0, p_accent := false,
			p_font_size := 24) -> void:
		text = p_text
		accent = p_accent
		font_size = p_font_size
		custom_minimum_size = Vector2(width, 52)
		mouse_filter = MOUSE_FILTER_IGNORE
		_label = UiKit.label(text.to_upper(), font_size,
			Color(1.0, 0.90, 0.66),
			{"title": true, "weight": 800, "spacing": 3.0,
			"align": HORIZONTAL_ALIGNMENT_CENTER, "shadow": true,
			"outline": 4})
		_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(_label)
		resized.connect(queue_redraw)

	func set_text(t: String) -> void:
		text = t
		_label.text = t.to_upper()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var fold := 26.0
		var base := UiKit.WAX if accent else Color(0.30, 0.19, 0.10)
		var lite := base.lightened(0.35)
		# Folded tails behind.
		for s in [-1.0, 1.0]:
			var cx: float = w * 0.5 + float(s) * (w * 0.5 - fold * 0.4)
			var tail := PackedVector2Array([
				Vector2(cx, 10), Vector2(cx + float(s) * fold, 16),
				Vector2(cx + float(s) * (fold - 8), h * 0.5),
				Vector2(cx + float(s) * fold, h - 16), Vector2(cx, h - 10)])
			draw_colored_polygon(tail, base.darkened(0.45))
		# Main band with vertical sheen strips.
		var band := Rect2(fold * 0.55, 4, w - fold * 1.1, h - 8)
		for i in 10:
			var t := float(i) / 9.0
			var c := lite.lerp(base.darkened(0.3), t)
			draw_rect(Rect2(band.position.x,
				band.position.y + band.size.y * t,
				band.size.x, band.size.y / 9.0 + 1.0), c)
		draw_rect(band, UiKit.BRONZE_LIGHT, false, 2.0)
		draw_rect(band.grow(-4), Color(UiKit.BRONZE_LIGHT, 0.55),
			false, 1.2)
		# Stitch dashes + end rivets.
		var x := band.position.x + 10.0
		while x < band.end.x - 10.0:
			draw_line(Vector2(x, 10), Vector2(x + 6, 10),
				Color(0.95, 0.85, 0.6, 0.7), 1.6)
			draw_line(Vector2(x, h - 10), Vector2(x + 6, h - 10),
				Color(0.95, 0.85, 0.6, 0.7), 1.6)
			x += 13.0
		for rx in [band.position.x + 12.0, band.end.x - 12.0]:
			draw_circle(Vector2(rx, h * 0.5), 4.0, UiKit.BRONZE)
			draw_circle(Vector2(rx - 1, h * 0.5 - 1), 1.6,
				Color(1, 0.95, 0.8))


static func make_title_ribbon(text: String, width := 360.0,
		accent := false, font_size := 24) -> TitleRibbon:
	return TitleRibbon.new(text, width, accent, font_size)


# ---- Labels / buttons ---------------------------------------------------------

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


## Wood/bronze plaque button (accent = deep-red Valkyrie CHOOSE plaque).
static func button(text: String, min_size := Vector2(220, 44),
		accent := false, font_size := 17) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_override("font", title_font(700, 1.0))
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color(0.97, 0.90, 0.74))
	b.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color",
		Color(0.58, 0.55, 0.50))
	b.add_theme_color_override("font_focus_color", GOLD_BRIGHT)
	b.add_theme_color_override("font_outline_color",
		Color(0.05, 0.03, 0.02, 0.85))
	b.add_theme_constant_override("outline_size", 4)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, plaque_style(state, accent))
	return b


class DiamondIcon:
	extends Button
	## Valkyrie class-select diamond (batch6): rotated bronze frame,
	## leather field, glyph; selected = red glow + bright frame.
	var glyph := "◆"
	var selected := false

	func _init(p_glyph := "◆", p_selected := false,
			px := 56.0) -> void:
		glyph = p_glyph
		selected = p_selected
		custom_minimum_size = Vector2(px, px)
		focus_mode = Control.FOCUS_ALL
		for state in ["normal", "hover", "pressed", "focus"]:
			var s := StyleBoxEmpty.new()
			add_theme_stylebox_override(state, s)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		resized.connect(queue_redraw)

	func set_selected(v: bool) -> void:
		selected = v
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.46
		var dia := PackedVector2Array([c + Vector2(0, -r),
			c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
		if selected:
			var glow := PackedVector2Array()
			for p in dia:
				glow.append(c + (p - c) * 1.18)
			draw_colored_polygon(glow, Color(0.85, 0.25, 0.15, 0.35))
		draw_colored_polygon(dia, Color(0.13, 0.09, 0.07, 0.96))
		var frame := UiKit.GOLD_BRIGHT if selected or is_hovered() \
			else UiKit.BRONZE
		for i in 4:
			draw_line(dia[i], dia[(i + 1) % 4], frame, 2.6, true)
			var inner_a := c + (dia[i] - c) * 0.82
			var inner_b := c + (dia[(i + 1) % 4] - c) * 0.82
			draw_line(inner_a, inner_b, Color(frame, 0.45), 1.2, true)
		for p in dia:
			draw_circle(p, 2.6, frame)
		var fs := int(r * 0.85)
		draw_string(UiKit.title_font(700),
			Vector2(0, c.y + fs * 0.36), glyph,
			HORIZONTAL_ALIGNMENT_CENTER, size.x, fs,
			UiKit.GOLD_BRIGHT if selected else UiKit.TEXT)


static func make_diamond_icon(glyph := "◆", selected := false,
		px := 56.0) -> DiamondIcon:
	return DiamondIcon.new(glyph, selected, px)


## Ancient text field: dark tooled-leather inset, bronze rule border,
## parchment ink, gold caret. Used for creator name / host IP + chat.
static func style_line_edit(edit: LineEdit, font_size := 15) -> LineEdit:
	edit.add_theme_font_override("font", body_font())
	edit.add_theme_font_size_override("font_size", font_size)
	edit.add_theme_color_override("font_color", Color(0.97, 0.92, 0.80))
	edit.add_theme_color_override("font_placeholder_color",
		Color(0.80, 0.70, 0.52, 0.85))
	edit.add_theme_color_override("font_selected_color",
		Color(1.0, 0.96, 0.86))
	edit.add_theme_color_override("selection_color",
		Color(0.55, 0.20, 0.14, 0.85))
	edit.add_theme_color_override("caret_color", GOLD_BRIGHT)
	for state in ["normal", "focus", "read_only"]:
		var fs := StyleBoxFlat.new()
		fs.bg_color = Color(0.13, 0.09, 0.055, 0.97) \
			if state != "focus" else Color(0.19, 0.13, 0.075, 0.98)
		fs.border_color = GOLD_BRIGHT if state == "focus" else BRONZE
		fs.set_border_width_all(2)
		fs.set_corner_radius_all(3)
		fs.content_margin_left = 14.0
		fs.content_margin_right = 12.0
		fs.content_margin_top = 7.0
		fs.content_margin_bottom = 7.0
		fs.shadow_color = Color(0, 0, 0, 0.5)
		fs.shadow_size = 3
		fs.shadow_offset = Vector2(0, 2)
		edit.add_theme_stylebox_override(state, fs)
	return edit


## Valkyrie roster plaque: wood/bronze (wax-red when selected) button
## with a class diamond glyph + full name. Meta: "diamond", "name_label".
static func make_roster_plaque(char_name: String, glyph := "◆",
		selected := false, font_size := 15) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 38)
	b.clip_text = false
	b.add_theme_font_override("font", title_font(700, 0.5))
	b.add_theme_font_size_override("font_size", font_size)
	b.tooltip_text = char_name
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 10.0
	h.offset_right = -12.0
	h.offset_top = 4.0
	h.offset_bottom = -4.0
	h.add_theme_constant_override("separation", 9)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var dia := make_diamond_icon(glyph, selected, 28.0)
	dia.custom_minimum_size = Vector2(28, 28)
	dia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dia.focus_mode = Control.FOCUS_NONE
	dia.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(dia)
	var nl := label(char_name, font_size, Color(0.97, 0.90, 0.74),
		{"title": true, "weight": 700, "shadow": true, "outline": 3})
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nl.clip_text = false
	h.add_child(nl)
	b.set_meta("diamond", dia)
	b.set_meta("name_label", nl)
	set_roster_plaque_selected(b, selected)
	return b


static func set_roster_plaque_selected(b: Button,
		selected: bool) -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state,
			plaque_style(state, selected))
	var dia = b.get_meta("diamond", null)
	if dia:
		dia.set_selected(selected)
	var nl = b.get_meta("name_label", null)
	if nl:
		nl.add_theme_color_override("font_color",
			GOLD_BRIGHT if selected else Color(0.97, 0.90, 0.74))


static func key_cap(key_text: String) -> PanelContainer:
	var p := PanelContainer.new()
	var ks := plaque_style("normal", false)
	ks.content_margin_left = 10.0
	ks.content_margin_right = 10.0
	ks.content_margin_top = 5.0
	ks.content_margin_bottom = 5.0
	p.add_theme_stylebox_override("panel", ks)
	p.add_child(label(key_text, 14, GOLD_BRIGHT, {"bold": true,
		"align": HORIZONTAL_ALIGNMENT_CENTER}))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


# ---- Stat bars / medallion / player frame --------------------------------------

class StatBar:
	extends Control
	## Ornate framed bar (batch6 segmented green bar, batch11 Witcher /
	## Dark Souls bars): bronze frame, end-cap diamonds, dark trough,
	## gradient fill + shine, segment ticks, ghost (recent-loss) fill,
	## centred value text. Redraws only when the value actually moves.
	var kind := "hp"
	var frac := 1.0
	var ghost_frac := 1.0
	var segments := 10
	var bar_text := ""
	var fill_color := Color(0.3, 0.78, 0.32)

	func _init(p_kind := "hp", p_frac := 1.0, width := 260.0,
			height := 18.0) -> void:
		kind = p_kind
		frac = clampf(p_frac, 0.0, 1.0)
		ghost_frac = frac
		fill_color = UiKit.BAR_COLORS.get(kind, UiKit.GOOD)
		segments = 0 if kind == "xp" else 10
		custom_minimum_size = Vector2(width, height)
		mouse_filter = MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func set_frac(v: float, ghost := -1.0) -> void:
		var nv := clampf(v, 0.0, 1.0)
		var ng := ghost_frac if ghost < 0.0 else clampf(ghost, 0.0, 1.0)
		if absf(nv - frac) < 0.002 and absf(ng - ghost_frac) < 0.002:
			return
		frac = nv
		ghost_frac = ng
		queue_redraw()

	func set_text(t: String) -> void:
		if t != bar_text:
			bar_text = t
			queue_redraw()

	func set_fill_color(c: Color) -> void:
		fill_color = c
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var cap := h * 0.55
		var frame := Rect2(cap * 0.5, 1, w - cap, h - 2)
		# Shadow + bronze frame + dark trough.
		draw_rect(frame.grow(1.5).grow_side(SIDE_BOTTOM, 2),
			Color(0, 0, 0, 0.5))
		draw_rect(frame, UiKit.BRONZE_DARK)
		draw_rect(frame.grow(-1.5), UiKit.BRONZE)
		var trough := frame.grow(-3.5)
		draw_rect(trough, Color(0.07, 0.055, 0.045, 0.97))
		# Ghost (pale) then gradient fill with shine.
		if ghost_frac > frac:
			draw_rect(Rect2(trough.position,
				Vector2(trough.size.x * ghost_frac, trough.size.y)),
				Color(0.95, 0.85, 0.58, 0.75))
		var fw := trough.size.x * frac
		if fw > 1.0:
			var strips := 8
			for i in strips:
				var t := float(i) / float(strips - 1)
				var c := fill_color.lightened(0.38 * (1.0 - t)) \
					.darkened(0.30 * t)
				draw_rect(Rect2(trough.position.x,
					trough.position.y + trough.size.y * float(i) / strips,
					fw, trough.size.y / strips + 1.0), c)
			draw_rect(Rect2(trough.position,
				Vector2(fw, trough.size.y * 0.34)),
				Color(1, 1, 1, 0.20))  # shine
			draw_line(Vector2(trough.position.x + fw, trough.position.y),
				Vector2(trough.position.x + fw, trough.end.y),
				Color(1, 0.97, 0.85, 0.9), 1.6)
		# Segment ticks (batch6 segmented bar).
		if segments > 1:
			for i in range(1, segments):
				var tx := trough.position.x + trough.size.x \
					* float(i) / float(segments)
				draw_line(Vector2(tx, trough.position.y + 1),
					Vector2(tx, trough.end.y - 1),
					Color(0.05, 0.04, 0.03, 0.65), 2.0)
		# End-cap diamonds with rivet hearts.
		for cx_v in [cap * 0.5, w - cap * 0.5]:
			var c := Vector2(float(cx_v), h * 0.5)
			var r := h * 0.52
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -r), c + Vector2(r * 0.72, 0),
				c + Vector2(0, r), c + Vector2(-r * 0.72, 0)]),
				UiKit.BRONZE_DARK)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -r * 0.78), c + Vector2(r * 0.55, 0),
				c + Vector2(0, r * 0.78), c + Vector2(-r * 0.55, 0)]),
				UiKit.BRONZE_LIGHT)
			draw_circle(c, 2.2, fill_color)
		if bar_text != "" and h >= 13.0:
			var fs := int(clampf(h * 0.72, 11.0, 16.0))
			var font := UiKit.body_font(true)
			var pos := Vector2(0, h * 0.5 + fs * 0.36)
			draw_string_outline(font, pos, bar_text,
				HORIZONTAL_ALIGNMENT_CENTER, w, fs, 5,
				Color(0.03, 0.02, 0.015, 0.9))
			draw_string(font, pos, bar_text,
				HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color.WHITE)


static func make_stat_bar(kind := "hp", frac := 1.0, width := 260.0,
		height := 18.0) -> StatBar:
	return StatBar.new(kind, frac, width, height)


## Thin XP rune strip: violet fill, diamond runes along the trough.
static func make_xp_strip(frac := 0.0, width := 300.0) -> StatBar:
	var b := StatBar.new("xp", frac, width, 11.0)
	b.segments = 20
	return b


class Medallion:
	extends Control
	## Witcher-style portrait medallion: bronze ring with celtic ticks
	## (batch6 round frame), leather field, glyph/initial, HP arc,
	## level wax-seal badge.
	var glyph := "⚔"
	var level := 1
	var hp_arc := -1.0
	var diameter := 72.0

	func _init(p_glyph := "⚔", p_level := 1, p_diameter := 72.0) -> void:
		glyph = p_glyph
		level = p_level
		diameter = p_diameter
		custom_minimum_size = Vector2(diameter, diameter)
		mouse_filter = MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func set_level(v: int) -> void:
		level = v
		queue_redraw()

	func set_hp_arc(f: float) -> void:
		if absf(f - hp_arc) > 0.005:
			hp_arc = f
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.47
		draw_circle(c + Vector2(0, 2), r, Color(0, 0, 0, 0.5))
		draw_circle(c, r, UiKit.BRONZE_DARK)
		draw_circle(c, r * 0.94, UiKit.BRONZE)
		draw_circle(c, r * 0.84, Color(0.14, 0.10, 0.07))
		draw_circle(c + Vector2(-r * 0.18, -r * 0.22), r * 0.62,
			Color(0.24, 0.17, 0.11, 0.8))
		# Celtic tick ring.
		for i in 24:
			var a := TAU * float(i) / 24.0
			var p1 := c + Vector2(cos(a), sin(a)) * r * 0.885
			var p2 := c + Vector2(cos(a), sin(a)) * r * 0.965
			draw_line(p1, p2, UiKit.BRONZE_DARK, 2.2, true)
		draw_arc(c, r * 0.84, 0, TAU, 48, UiKit.BRONZE_LIGHT, 1.6, true)
		if hp_arc >= 0.0:
			var col := Color(0.85, 0.25, 0.2).lerp(
				Color(0.35, 0.85, 0.4), clampf(hp_arc, 0.0, 1.0))
			draw_arc(c, r * 0.985, -PI * 0.5,
				-PI * 0.5 + TAU * clampf(hp_arc, 0.0, 1.0), 48, col,
				3.0, true)
		var fs := int(r * 0.92)
		draw_string(UiKit.title_font(800),
			Vector2(0, c.y + fs * 0.36), glyph,
			HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, UiKit.GOLD_BRIGHT)
		# Level seal badge, bottom-right.
		var bc := c + Vector2(r * 0.72, r * 0.72)
		var br := r * 0.34
		draw_circle(bc, br, UiKit.WAX.darkened(0.2))
		draw_circle(bc + Vector2(-1, -1), br * 0.9, UiKit.WAX)
		draw_arc(bc, br * 0.72, 0, TAU, 28, UiKit.WAX_LIGHT, 1.4, true)
		var bfs := int(br * 1.05)
		draw_string(UiKit.body_font(true),
			Vector2(bc.x - br, bc.y + bfs * 0.36), str(level),
			HORIZONTAL_ALIGNMENT_CENTER, br * 2.0, bfs,
			Color(1.0, 0.92, 0.75))


static func make_medallion(glyph := "⚔", level := 1,
		diameter := 72.0) -> Medallion:
	return Medallion.new(glyph, level, diameter)


class PlayerFrame:
	extends PanelContainer
	## Top-left player frame: medallion + name/level plaque + HP/MP/
	## stamina bars + XP rune strip, on tooled leather.
	var medallion: Medallion
	var name_label: Label
	var hp_bar: StatBar
	var mp_bar: StatBar
	var stamina_bar: StatBar
	var xp_bar: StatBar

	func _init(player_name := "Hero", level := 1, glyph := "⚔",
			ui_scale := 1.0) -> void:
		var ps := UiKit.panel_style_kind("leather", 0.96)
		ps.content_margin_left = 16.0 * ui_scale + 4.0
		ps.content_margin_right = 16.0 * ui_scale + 4.0
		ps.content_margin_top = 12.0 * ui_scale + 3.0
		ps.content_margin_bottom = 12.0 * ui_scale + 3.0
		add_theme_stylebox_override("panel", ps)
		mouse_filter = MOUSE_FILTER_IGNORE
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation",
			int(round(10.0 * ui_scale)))
		add_child(h)
		medallion = UiKit.make_medallion(glyph, level, 76.0 * ui_scale)
		medallion.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(medallion)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		name_label = UiKit.label(player_name,
			maxi(13, int(round(19.0 * ui_scale))), UiKit.GOLD_BRIGHT,
			{"title": true, "weight": 800, "spacing": 1.0,
			"shadow": true, "outline": 4})
		name_label.clip_text = true
		v.add_child(name_label)
		hp_bar = UiKit.make_stat_bar("hp", 1.0, 240.0 * ui_scale,
			maxf(12.0, 19.0 * ui_scale))
		mp_bar = UiKit.make_stat_bar("mp", 1.0, 240.0 * ui_scale,
			maxf(10.0, 14.0 * ui_scale))
		stamina_bar = UiKit.make_stat_bar("stamina", 1.0,
			240.0 * ui_scale, maxf(9.0, 12.0 * ui_scale))
		xp_bar = UiKit.make_xp_strip(0.0, 240.0 * ui_scale)
		for b in [hp_bar, mp_bar, stamina_bar, xp_bar]:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.add_child(b)
		resized.connect(queue_redraw)

	func _draw() -> void:
		UiKit.draw_corner_brackets(self, Rect2(Vector2.ZERO, size),
			UiKit.BRONZE_LIGHT, 30.0, 2.5, 6.0)

	func set_identity(player_name: String, level: int) -> void:
		name_label.text = player_name
		medallion.set_level(level)

	## values: {hp,mp,stamina,xp fractions, hp_text,mp_text,
	## stamina_text, ghost_hp}
	func set_values(values: Dictionary) -> void:
		hp_bar.set_frac(float(values.get("hp", 1.0)),
			float(values.get("ghost_hp", -1.0)))
		mp_bar.set_frac(float(values.get("mp", 1.0)))
		stamina_bar.set_frac(float(values.get("stamina", 1.0)))
		xp_bar.set_frac(float(values.get("xp", 0.0)))
		hp_bar.set_text(str(values.get("hp_text", "")))
		mp_bar.set_text(str(values.get("mp_text", "")))
		stamina_bar.set_text(str(values.get("stamina_text", "")))
		medallion.set_hp_arc(float(values.get("hp", 1.0)))


static func make_player_frame(player_name := "Hero", level := 1,
		glyph := "⚔", ui_scale := 1.0) -> PlayerFrame:
	return PlayerFrame.new(player_name, level, glyph, ui_scale)


# ---- Hotbar ---------------------------------------------------------------------

class HotbarSlot:
	extends Button
	## Carved stone/bronze slot (Driftmoon hotbar, Dark Souls item
	## slots): icon, key plaque top-left, count wax-seal bottom-right,
	## cooldown sweep + seconds. A real Button (clickable).
	var key_text := "1"
	var count := -1
	var cooldown_frac := 0.0
	var cooldown_secs := 0.0
	var selected := false
	var _icon: Label
	var _cd_label: Label

	func _init(p_key := "1", p_icon := "✹", p_count := -1,
			px := 60.0) -> void:
		key_text = p_key
		count = p_count
		custom_minimum_size = Vector2(px, px)
		for state in ["normal", "hover", "pressed", "focus",
				"disabled"]:
			var tint := Color.WHITE
			if state == "hover":
				tint = Color(1.25, 1.12, 0.85)
			elif state == "pressed":
				tint = Color(0.8, 0.72, 0.6)
			elif state == "disabled":
				tint = Color(0.55, 0.55, 0.55)
			add_theme_stylebox_override(state, UiKit.slot_style(tint))
		_icon = UiKit.label(p_icon, int(px * 0.44), UiKit.TEXT,
			{"align": HORIZONTAL_ALIGNMENT_CENTER, "shadow": true,
			"outline": 5})
		_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(_icon)
		_cd_label = UiKit.label("", 17, Color.WHITE,
			{"bold": true, "outline": 5,
			"align": HORIZONTAL_ALIGNMENT_CENTER})
		_cd_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		_cd_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(_cd_label)
		resized.connect(queue_redraw)

	func set_icon(p_icon: String) -> void:
		_icon.text = p_icon

	func set_count(n: int) -> void:
		count = n
		queue_redraw()

	func set_selected(v: bool) -> void:
		selected = v
		queue_redraw()

	func set_cooldown(frac: float, secs := 0.0) -> void:
		if absf(frac - cooldown_frac) > 0.01 or secs != cooldown_secs:
			cooldown_frac = clampf(frac, 0.0, 1.0)
			cooldown_secs = secs
			_icon.modulate = Color(0.55, 0.55, 0.6) \
				if cooldown_frac > 0.0 else Color.WHITE
			_cd_label.text = str(int(ceilf(cooldown_secs))) \
				if cooldown_frac > 0.0 and cooldown_secs > 0.0 else ""
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if selected:
			draw_rect(Rect2(2, 2, w - 4, h - 4),
				Color(UiKit.GOLD_BRIGHT, 0.95), false, 2.6)
		if cooldown_frac > 0.0:
			# Sweep: dark veil from top + radial edge + seconds.
			draw_rect(Rect2(5, 5, w - 10, (h - 10) * cooldown_frac),
				Color(0.02, 0.02, 0.05, 0.72))
		# Key plaque, top-left.
		var kp := Rect2(3, 3, 19, 17)
		draw_rect(kp, Color(0.16, 0.11, 0.07, 0.95))
		draw_rect(kp, UiKit.BRONZE, false, 1.4)
		draw_string(UiKit.body_font(true), Vector2(3, 16), key_text,
			HORIZONTAL_ALIGNMENT_CENTER, 19, 12, UiKit.GOLD_BRIGHT)
		# Count seal, bottom-right.
		if count >= 0:
			var c := Vector2(w - 12, h - 12)
			draw_circle(c, 10.5, UiKit.WAX.darkened(0.2))
			draw_circle(c + Vector2(-0.7, -0.7), 9.5, UiKit.WAX)
			draw_arc(c, 7.2, 0, TAU, 24, UiKit.WAX_LIGHT, 1.2, true)
			draw_string(UiKit.body_font(true),
				Vector2(c.x - 10, c.y + 4.5), str(count),
				HORIZONTAL_ALIGNMENT_CENTER, 20, 12,
				Color(1.0, 0.93, 0.78))


static func make_hotbar_slot(key := "1", p_icon := "✹", count := -1,
		px := 60.0) -> HotbarSlot:
	return HotbarSlot.new(key, p_icon, count, px)


## Wooden tray holding slots. specs: [[key, icon, count], ...]
## Slots: tray.get_meta("slots") -> Array[HotbarSlot]
static func make_hotbar(specs: Array, px := 60.0) -> PanelContainer:
	var tray := make_ancient_panel("wood", 0.96)
	var ts := tray.get_theme_stylebox("panel") as StyleBox
	var pad := clampf(px / 60.0, 0.6, 1.0)
	ts.content_margin_left = 16.0 * pad
	ts.content_margin_right = 16.0 * pad
	ts.content_margin_top = 14.0 * pad
	ts.content_margin_bottom = 14.0 * pad
	tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation",
		maxi(4, int(round(7.0 * pad))))
	tray.add_child(h)
	var slots: Array = []
	for spec in specs:
		var slot := make_hotbar_slot(str(spec[0]), str(spec[1]),
			int(spec[2]) if spec.size() > 2 else -1, px)
		h.add_child(slot)
		slots.append(slot)
	tray.set_meta("slots", slots)
	return tray


# ---- Minimap compass frame -------------------------------------------------------

class MinimapFrame:
	extends Control
	## Bronze compass ring overlay for the circular minimap (Witcher
	## batch11 + batch6 round minimap + batch13 compass rose): double
	## ring, tick marks, cardinal plaques, heading needle, clock
	## medallion overlapping the bottom of the ring. Mouse-ignore;
	## place exactly over map_canvas (same position/size).
	var clock_frac := 0.35  # 0=midnight .. 0.5=noon
	var clock_text := "07:42"
	var heading := 0.0

	func _init(diameter := 200.0) -> void:
		custom_minimum_size = Vector2(diameter, diameter)
		mouse_filter = MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func set_clock(frac: float, text := "") -> void:
		clock_frac = frac
		if text != "":
			clock_text = text
		queue_redraw()

	func set_heading(radians: float) -> void:
		if absf(radians - heading) > 0.02:
			heading = radians
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.485
		draw_arc(c, r, 0, TAU, 72, UiKit.BRONZE_DARK, 7.0, true)
		draw_arc(c, r - 3.5, 0, TAU, 72, UiKit.BRONZE, 3.0, true)
		draw_arc(c, r - 7.5, 0, TAU, 72, UiKit.BRONZE_LIGHT, 1.6, true)
		for i in 36:
			var a := TAU * float(i) / 36.0
			var big := i % 9 == 0
			var p1 := c + Vector2(cos(a), sin(a)) * (r - (13.0 if big else 10.0))
			var p2 := c + Vector2(cos(a), sin(a)) * (r - 6.0)
			draw_line(p1, p2, UiKit.BRONZE_LIGHT if big
				else Color(UiKit.BRONZE, 0.7), 2.2 if big else 1.2, true)
		# Cardinal plaques N/E/S/W.
		var cards := [["N", -PI * 0.5], ["E", 0.0], ["S", PI * 0.5],
			["W", PI]]
		for card in cards:
			var a := float(card[1])
			var p := c + Vector2(cos(a), sin(a)) * (r - 1.0)
			draw_circle(p, 11.0, UiKit.BRONZE_DARK)
			draw_circle(p, 9.5, Color(0.20, 0.14, 0.09))
			draw_arc(p, 9.5, 0, TAU, 28, UiKit.BRONZE_LIGHT, 1.6, true)
			var col := Color(0.95, 0.35, 0.28) if card[0] == "N" \
				else UiKit.GOLD_BRIGHT
			draw_string(UiKit.title_font(800),
				Vector2(p.x - 11, p.y + 5), str(card[0]),
				HORIZONTAL_ALIGNMENT_CENTER, 22, 14, col)
		# Heading needle at top of ring.
		var na := -PI * 0.5 + heading
		var tip := c + Vector2(cos(na), sin(na)) * (r - 16.0)
		var base := c + Vector2(cos(na), sin(na)) * (r - 30.0)
		var side := Vector2(-sin(na), cos(na)) * 5.0
		draw_colored_polygon(PackedVector2Array(
			[tip, base + side, base - side]),
			Color(0.95, 0.80, 0.40, 0.95))
		# Clock medallion overlapping bottom ring (Witcher time).
		var mc := Vector2(c.x, c.y + r - 2.0)
		var mr := 21.0
		draw_circle(mc + Vector2(0, 2), mr, Color(0, 0, 0, 0.45))
		draw_circle(mc, mr, UiKit.BRONZE_DARK)
		draw_circle(mc, mr * 0.9, Color(0.16, 0.12, 0.08))
		draw_arc(mc, mr * 0.9, 0, TAU, 36, UiKit.BRONZE_LIGHT, 1.8, true)
		var day := clock_frac > 0.25 and clock_frac < 0.75
		var glyph := "☀" if day else "☾"
		var gcol := Color(1.0, 0.82, 0.35) if day \
			else Color(0.75, 0.82, 1.0)
		draw_string(UiKit.body_font(true),
			Vector2(mc.x - mr, mc.y + 1), glyph,
			HORIZONTAL_ALIGNMENT_CENTER, mr * 2.0, 17, gcol)
		draw_string(UiKit.body_font(true),
			Vector2(mc.x - mr, mc.y + 15), clock_text,
			HORIZONTAL_ALIGNMENT_CENTER, mr * 2.0, 11, UiKit.TEXT)


static func make_minimap_frame(diameter := 200.0) -> MinimapFrame:
	return MinimapFrame.new(diameter)


# ---- Quest scroll / party / chat / currency ---------------------------------------

## Pinned parchment quest tracker (Driftmoon quest text + Witcher
## tracker under minimap + batch13 parchment). Ink on parchment.
## quests: [{title, objective, distance_m, turn_in, progress, main}]
static func make_quest_tracker(quests: Array, width := 264.0,
		max_shown := 3) -> PanelContainer:
	var panel := make_ancient_panel("scroll", 0.97)
	var qs := panel.get_theme_stylebox("panel") as StyleBox
	qs.content_margin_left = 34.0
	qs.content_margin_right = 34.0
	qs.content_margin_top = 32.0
	qs.content_margin_bottom = 26.0
	panel.custom_minimum_size.x = width
	panel.set_meta("tracker_width", width)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Holder with zero min-height: wrapping row labels report a huge
	# min-height before the container first sorts them, which would
	# clamp the panel to ~700px tall. Rows clip inside the holder.
	var holder := Control.new()
	holder.clip_contents = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(holder)
	var v := VBoxContainer.new()
	v.name = "Rows"
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 5)
	holder.add_child(v)
	(panel as AncientPanel).seal_glyph = "Q"
	panel.set_meta("max_shown", max_shown)
	update_quest_tracker(panel, quests)
	return panel


static func update_quest_tracker(panel: PanelContainer,
		quests: Array) -> void:
	var v := panel.find_child("Rows", true, false) as VBoxContainer
	if v == null:
		return
	for child in v.get_children():
		v.remove_child(child)
		child.free()
	var max_shown := int(panel.get_meta("max_shown", 3))
	var compact: bool = float(panel.get_meta("tracker_width", 264.0)) < 220.0
	v.add_child(label("QUESTS", 12 if compact else 14, INK, {"title": true,
		"weight": 800, "spacing": 3.0}))
	v.add_child(gold_rule())
	if quests.is_empty():
		v.add_child(label("No active quests — explore.", 14, INK_SOFT,
			{"serif": true, "italic": true, "wrap": true}))
		return
	for i in mini(quests.size(), max_shown):
		var q: Dictionary = quests[i]
		var head := ("◆ " if q.get("main", false) else "◇ ") \
			+ str(q.get("title", "Quest"))
		v.add_child(label(head, 13 if compact else 15,
			WAX if q.get("main", false) else INK,
			{"title": true, "weight": 700, "wrap": true}))
		var obj := str(q.get("objective", ""))
		if q.has("progress") and str(q.progress) != "":
			obj += "  (%s)" % q.progress
		var dist := float(q.get("distance_m", -1.0))
		if dist >= 0.0:
			obj += "  ·  %dm" % int(round(dist))
		if q.get("turn_in", false):
			obj += "  ·  ◆ TURN IN"
		v.add_child(label(obj, 12 if compact else 14, INK_SOFT,
			{"serif": true, "wrap": true}))
	if quests.size() > max_shown:
		v.add_child(label("+%d more — [J] quest log" \
			% (quests.size() - max_shown), 12, INK_SOFT,
			{"serif": true, "italic": true}))


## Party frames (batch10 portraits + segmented bars, batch11 weapon/
## shield slots): medallion + name + HP/MP bars per member.
## members: [{name, level, hp_frac, mp_frac, distance_m, out_of_range,
##            glyph}]
static func make_party_frames(members: Array,
		width := 252.0) -> PanelContainer:
	var panel := make_ancient_panel("leather", 0.92)
	var pscale := clampf(width / 252.0, 0.68, 1.0)
	var pbs := panel.get_theme_stylebox("panel") as StyleBox
	pbs.content_margin_left = 18.0 * pscale + 2.0
	pbs.content_margin_right = 18.0 * pscale + 2.0
	pbs.content_margin_top = 20.0 * pscale + 6.0
	pbs.content_margin_bottom = 12.0 * pscale + 4.0
	panel.custom_minimum_size.x = width
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",
		maxi(4, int(round(7.0 * pscale))))
	panel.add_child(v)
	v.add_child(label("PARTY", maxi(11, int(round(13.0 * pscale))),
		GOLD, {"title": true,
		"weight": 800, "spacing": 3.0}))
	for m in members:
		var dim: bool = m.get("out_of_range", false)
		var a: float = 0.45 if dim else 1.0
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		h.modulate.a = a
		v.add_child(h)
		var med := make_medallion(str(m.get("glyph", "◆")),
			int(m.get("level", 1)), 44.0 * pscale)
		med.set_hp_arc(float(m.get("hp_frac", 1.0)))
		h.add_child(med)
		var mv := VBoxContainer.new()
		mv.add_theme_constant_override("separation", 3)
		mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(mv)
		var head := str(m.get("name", "?"))
		if float(m.get("distance_m", -1.0)) >= 0.0:
			head += "  ·  %dm" % int(m.distance_m)
		mv.add_child(label(head, maxi(12, int(round(14.0 * pscale))),
			TEXT, {"bold": true,
			"shadow": true, "outline": 3}))
		var hp := make_stat_bar("hp", float(m.get("hp_frac", 1.0)),
			width - 92.0 * pscale, maxf(9.0, 11.0 * pscale))
		hp.segments = 8
		hp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mv.add_child(hp)
		var mp := make_stat_bar("mp", float(m.get("mp_frac", 1.0)),
			width - 92.0 * pscale, maxf(7.0, 8.0 * pscale))
		mp.segments = 8
		mp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mv.add_child(mp)
	return panel


## Chat panel: tooled leather, channel tabs as banner plaques, lines
## area (meta "lines" VBox), styled input (meta "input" LineEdit).
static func make_chat_panel(width := 424.0,
		height := 150.0) -> PanelContainer:
	var panel := make_ancient_panel("leather", 0.88)
	panel.custom_minimum_size = Vector2(width, height)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	panel.add_child(v)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 5)
	v.add_child(tabs)
	var tab_btns: Array = []
	for i in ["All", "Party", "Guild", "Whisper"].size():
		var tname: String = ["All", "Party", "Guild", "Whisper"][i]
		var tb := button(tname, Vector2(82, 28), i == 0, 13)
		tb.toggle_mode = true
		tb.button_pressed = i == 0
		tabs.add_child(tb)
		tab_btns.append(tb)
	var lines := VBoxContainer.new()
	lines.name = "Lines"
	lines.add_theme_constant_override("separation", 1)
	lines.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(lines)
	var input := LineEdit.new()
	input.name = "Input"
	input.placeholder_text = "Press Enter to chat…"
	input.add_theme_font_override("font", body_font())
	input.add_theme_font_size_override("font_size", 14)
	input.add_theme_color_override("font_color", TEXT)
	input.add_theme_color_override("font_placeholder_color",
		Color(0.75, 0.68, 0.55, 0.8))
	var istyle := StyleBoxFlat.new()
	istyle.bg_color = Color(0.10, 0.075, 0.05, 0.95)
	istyle.border_color = BRONZE
	istyle.set_border_width_all(2)
	istyle.set_corner_radius_all(3)
	istyle.content_margin_left = 10.0
	istyle.content_margin_right = 10.0
	istyle.content_margin_top = 5.0
	istyle.content_margin_bottom = 5.0
	input.add_theme_stylebox_override("normal", istyle)
	input.add_theme_stylebox_override("focus", istyle)
	v.add_child(input)
	panel.set_meta("lines", lines)
	panel.set_meta("input", input)
	panel.set_meta("tabs", tab_btns)
	return panel


static func add_chat_line(panel: PanelContainer, text: String,
		color := TEXT, max_lines := 5) -> void:
	var lines := panel.get_meta("lines", null) as VBoxContainer
	if lines == null:
		return
	var l := label(text, 14, color, {"shadow": true, "outline": 3})
	l.clip_text = true
	lines.add_child(l)
	while lines.get_child_count() > max_lines:
		var old := lines.get_child(0)
		lines.remove_child(old)
		old.free()


class CurrencyPill:
	extends PanelContainer
	## Batch6 currency counter: coin medallion + amount on a plaque.
	var glyph := "◉"
	var _amount: Label
	var _coin: Control

	func _init(p_glyph := "◉", amount := 0) -> void:
		glyph = p_glyph
		var cs := UiKit.panel_style_kind("wood", 0.96) as StyleBox
		cs.content_margin_left = 16.0
		cs.content_margin_right = 18.0
		cs.content_margin_top = 10.0
		cs.content_margin_bottom = 10.0
		add_theme_stylebox_override("panel", cs)
		mouse_filter = MOUSE_FILTER_IGNORE
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 7)
		add_child(h)
		_coin = Control.new()
		_coin.custom_minimum_size = Vector2(30, 30)
		_coin.mouse_filter = MOUSE_FILTER_IGNORE
		_coin.draw.connect(_draw_coin)
		h.add_child(_coin)
		_amount = UiKit.label(str(amount), 17, UiKit.GOLD_BRIGHT,
			{"bold": true, "shadow": true, "outline": 3})
		h.add_child(_amount)

	func _draw_coin() -> void:
		var c := _coin.size * 0.5
		var r := 14.0
		_coin.draw_circle(c, r, UiKit.BRONZE_DARK)
		_coin.draw_circle(c, r * 0.88, Color(0.92, 0.70, 0.28))
		_coin.draw_circle(c + Vector2(-3, -3), r * 0.55,
			Color(1.0, 0.85, 0.45))
		_coin.draw_arc(c, r * 0.68, 0, TAU, 28,
			Color(0.62, 0.44, 0.16), 1.6, true)
		_coin.draw_string(UiKit.title_font(800),
			Vector2(c.x - r, c.y + 6), glyph,
			HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 16,
			Color(0.45, 0.30, 0.10))

	func set_amount(n: int) -> void:
		_amount.text = str(n)


static func make_currency_pill(glyph := "◉",
		amount := 0) -> CurrencyPill:
	return CurrencyPill.new(glyph, amount)


# ---- Rarity / inventory -------------------------------------------------------------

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


## Parchment tooltip card, ink text, rarity-coloured title + rule.
static func make_tooltip(item: Dictionary, width := 280.0) -> PanelContainer:
	var rc := rarity_color(item.get("rarity", "common"))
	var panel := make_ancient_panel("parchment", 0.98)
	panel.custom_minimum_size.x = width
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	v.add_child(label(str(item.get("name", "Item")), 19,
		rc.darkened(0.25), {"title": true, "weight": 800, "wrap": true}))
	var sub := "%s%s" % [rarity_name(item.get("rarity", "common")),
		(" · " + str(item.type)) if item.has("type") else ""]
	v.add_child(label(sub, 13, INK_SOFT, {"bold": true}))
	v.add_child(gold_rule())
	var stats = item.get("stats", {})
	if stats is Dictionary:
		for k in stats:
			v.add_child(label("%s:  %s" % [k, stats[k]], 15, INK,
				{"serif": true}))
	elif stats is Array:
		for row in stats:
			v.add_child(label(str(row), 15, INK, {"serif": true}))
	var compare: Dictionary = item.get("compare", {})
	for k in compare:
		var d := float(compare[k])
		var sign_str := "+" if d > 0 else ""
		v.add_child(label("(%s%s %s vs equipped)" % [sign_str,
			str(compare[k]), k], 13,
			Color(0.22, 0.48, 0.20) if d > 0 else WAX))
	if item.has("flavour"):
		v.add_child(label(str(item.flavour), 14, INK_SOFT,
			{"serif": true, "italic": true, "wrap": true}))
	if item.has("value"):
		v.add_child(label("Value: %s gold" % item.value, 13,
			Color(0.50, 0.36, 0.10), {"bold": true}))
	return panel


## Inventory slot: carved stone socket, rarity-tinted hover, count
## seal. Coordinator connects pressed/mouse_entered; slot meta "item".
static func make_item_slot(item: Dictionary, slot_size := 64.0) -> Button:
	var rc := rarity_color(item.get("rarity", "common"))
	var b := make_hotbar_slot("", str(item.get("icon_text", "◆")),
		int(item.get("count", -1)) if int(item.get("count", 1)) > 1
		else -1, slot_size)
	for state in ["hover", "focus"]:
		b.add_theme_stylebox_override(state,
			slot_style(Color(1, 1, 1).lerp(rc, 0.45).lightened(0.25)))
	b.tooltip_text = tooltip_text(item)
	b.set_meta("item", item)
	return b


# ---- Tutorial pill / boss bar / nameplate ---------------------------------------------

## Parchment scroll prompt pill. Coordinator positions/frees it;
## on_dismiss fires from the ✕ plaque.
static func make_tutorial_pill(text: String, key_text := "",
		on_dismiss := Callable()) -> PanelContainer:
	# Short pill: plaque texture (panel frame would crush at this height).
	var panel := PanelContainer.new()
	var ps := plaque_style("normal", false)
	ps.content_margin_left = 18.0
	ps.content_margin_right = 14.0
	ps.content_margin_top = 10.0
	ps.content_margin_bottom = 10.0
	panel.add_theme_stylebox_override("panel", ps)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	panel.add_child(h)
	if key_text != "":
		h.add_child(key_cap(key_text))
	var tl := label(text, 15, TEXT, {"serif": true, "wrap": true, "shadow": true})
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(tl)
	if on_dismiss.is_valid():
		var x := button("✕", Vector2(32, 32), true, 14)
		x.pressed.connect(on_dismiss)
		h.add_child(x)
	return panel


class GemPip:
	extends Control
	var lit := true
	var gem_color := Color(0.85, 0.25, 0.35)

	func _init(px := 16.0) -> void:
		custom_minimum_size = Vector2(px, px)
		mouse_filter = MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func set_lit(v: bool) -> void:
		lit = v
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.46
		var dia := PackedVector2Array([c + Vector2(0, -r),
			c + Vector2(r * 0.75, 0), c + Vector2(0, r),
			c + Vector2(-r * 0.75, 0)])
		draw_colored_polygon(dia, UiKit.BRONZE_DARK)
		var inner := PackedVector2Array()
		for p in dia:
			inner.append(c + (p - c) * 0.74)
		draw_colored_polygon(inner, gem_color if lit
			else Color(0.25, 0.23, 0.22))
		if lit:
			draw_circle(c + Vector2(-r * 0.2, -r * 0.25), r * 0.18,
				Color(1, 1, 1, 0.85))


## Dark Souls boss bar (batch11): name ribbon, wide carved frame,
## skull medallions, segmented crimson bar, gem phase pips.
static func make_boss_bar(boss_name: String, phases := 1,
		width := 560.0) -> PanelContainer:
	var panel := make_ancient_panel("leather", 0.94)
	var bs := panel.get_theme_stylebox("panel") as StyleBox
	bs.content_margin_left = 20.0
	bs.content_margin_right = 20.0
	bs.content_margin_top = 13.0
	bs.content_margin_bottom = 13.0
	panel.custom_minimum_size.x = width
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	panel.add_child(v)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	head.add_child(label("☠", 20, Color(0.92, 0.85, 0.72),
		{"shadow": true, "outline": 4}))
	var name_l := title_label(boss_name, 15 if width < 500.0 else 21, Color(1.0, 0.84, 0.64), 2.0)
	name_l.clip_text = true
	name_l.custom_minimum_size.x = 0.0
	name_l.name = "BossName"
	head.add_child(name_l)
	head.add_child(label("☠", 20, Color(0.92, 0.85, 0.72),
		{"shadow": true, "outline": 4}))
	var bar := make_stat_bar("boss", 1.0, width - 44.0, 16.0 if width < 500.0 else 20.0)
	bar.name = "Bar"
	bar.segments = 12
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(bar)
	var pips := HBoxContainer.new()
	pips.name = "Pips"
	pips.alignment = BoxContainer.ALIGNMENT_CENTER
	pips.add_theme_constant_override("separation", 7)
	for i in maxi(1, phases):
		pips.add_child(GemPip.new(16.0))
	v.add_child(pips)
	panel.set_meta("phases", maxi(1, phases))
	return panel


static func set_boss_bar(panel: PanelContainer, frac: float,
		phase := 1, enraged := false) -> void:
	var bar := panel.find_child("Bar", true, false) as StatBar
	if bar:
		bar.set_frac(frac)
		bar.set_fill_color(Color(1.0, 0.42, 0.12) if enraged
			else BAR_COLORS.boss)
	var pips := panel.find_child("Pips", true, false)
	if pips:
		for i in pips.get_child_count():
			(pips.get_child(i) as GemPip).set_lit(i < phase)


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

class Screen:
	extends Control
	signal action(id: String)
	signal value_changed(id: String, value: Variant)

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		process_mode = Node.PROCESS_MODE_ALWAYS
		mouse_filter = Control.MOUSE_FILTER_STOP

	# Lane 6 pause fix: main.gd cannot receive Esc while the tree is
	# paused (its process_mode is INHERIT), so the ALWAYS screen itself
	# handles Esc -> "back" callback, else "resume" (pause screen).
	func _unhandled_key_input(event: InputEvent) -> void:
		if not visible:
			return
		if event is InputEventKey and event.pressed \
				and event.keycode == KEY_ESCAPE:
			var callbacks: Dictionary = get_meta("callbacks", {})
			for id in ["back", "resume"]:
				var cb = callbacks.get(id, null)
				if cb is Callable and cb.is_valid():
					get_viewport().set_input_as_handled()
					cb.call()
					return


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
		track.bg_color = Color(0.16, 0.11, 0.07)
		track.set_corner_radius_all(3)
		track.content_margin_top = 3.0
		track.content_margin_bottom = 3.0
		var filled := track.duplicate() as StyleBoxFlat
		filled.bg_color = BRONZE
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
	var bar := make_stat_bar("gold", 0.0, 560.0, 18.0)
	bar.name = "LoadBar"
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	var bar := v.get_node_or_null("LoadBar") as StatBar
	if bar:
		bar.set_frac(frac)
		bar.set_text("%d%%" % int(round(clampf(frac, 0.0, 1.0) * 100.0)))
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
