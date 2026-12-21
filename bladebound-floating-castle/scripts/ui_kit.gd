class_name UiKit
extends RefCounted
const HudIconRef := preload("res://scripts/hud_icons.gd")
const PaletteRef := preload("res://scripts/systems/palette.gd")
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
##  batch5     clean readable HUD text over the world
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
##      meta("label") RichTextLabel, meta("input") LineEdit
##      set_chat_active(panel, bool) idle fade + input toggle
##  HUD round 4 (batch14): spiked medallion + angled plate player/
##      party frames, book-page quest log + tracker, stone tray
##      hotbar, dark-bronze boss/minimap. Textures cached.
##  make_currency_pill(glyph, amount) -> CurrencyPill .set_amount(n)
##  make_boss_bar(name, phases, width) + set_boss_bar(panel, f, phase,
##      enraged)                                            [compat]
##  make_tooltip(item, width) / tooltip_text(item) / make_item_slot(...)
##  make_tutorial_pill / make_nameplate / make_damage_number [compat]
##  Screens: make_pause/settings/help/death/level_up/quest_log/loading/
##      main_menu/credits_screen(...) -> Screen (action/value_changed)
##  make_theme(ui_scale) / AutoQuality / make_fps_widget    [compat]

# Shared identity colours live in systems/palette.gd (BBPalette);
# names kept here so existing call sites are unchanged.
const GOLD := PaletteRef.GOLD
const GOLD_BRIGHT := PaletteRef.GOLD_BRIGHT
const GOLD_DIM := PaletteRef.GOLD_DIM
const BRONZE := Color(0.66, 0.47, 0.24)
const BRONZE_DARK := Color(0.38, 0.26, 0.13)
const BRONZE_LIGHT := Color(0.92, 0.72, 0.40)
const WOOD := Color(0.34, 0.21, 0.11)
const WOOD_DARK := Color(0.20, 0.12, 0.06)
const LEATHER := Color(0.17, 0.12, 0.085)
const WAX := Color(0.55, 0.13, 0.11)
const WAX_LIGHT := Color(0.78, 0.26, 0.20)
const INK := PaletteRef.INK
const INK_SOFT := PaletteRef.INK_SOFT
const PARCHMENT := PaletteRef.PARCHMENT
const PARCHMENT_DARK := PaletteRef.PARCHMENT_DARK
const PANEL_BG := PaletteRef.PANEL_BG
const PANEL_BG_SOFT := PaletteRef.PANEL_BG_SOFT
const TEXT := PaletteRef.TEXT
const TEXT_DIM := PaletteRef.TEXT_DIM
const DANGER := PaletteRef.DANGER
const GOOD := PaletteRef.GOOD

const BAR_COLORS := {
	"hp": Color(0.82, 0.18, 0.14), "mp": Color(0.22, 0.50, 0.95),
	"stamina": Color(0.72, 0.78, 0.28), "xp": Color(0.72, 0.52, 0.98),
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

## Lane V3: main sets this to func(kind, pitch): audio.play_ui(kind, pitch).
## Every kit button/slider/toggle then sounds without callers wiring it.
static var ui_sound_hook: Callable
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
	if f is FontFile:
		f = (f as FontFile).duplicate() as FontFile
		(f as FontFile).oversampling = 2.0
		(f as FontFile).generate_mipmaps = true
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
	var S := 384  # LOW-RES: was 192, centre field stretched ~5x on panels
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var blotch := _noise(7101, 0.012)
	var grain := _noise(7102, 0.09)
	var fine := _noise(7103, 0.35)
	var rivets := [Vector2(8, 8), Vector2(S - 8, 8),
		Vector2(8, S - 8), Vector2(S - 8, S - 8),
		Vector2(S * 0.5, 7), Vector2(S * 0.5, S - 7),
		Vector2(7, S * 0.5), Vector2(S - 7, S * 0.5)]
	for y in S:
		for x in S:
			var d := float(mini(mini(x, y), mini(S - 1 - x, S - 1 - y)))
			var b := blotch.get_noise_2d(x * 0.5, y * 0.5) * 0.5 + 0.5
			var g := grain.get_noise_2d(x * 0.175, y * 1.3) * 0.5 + 0.5
			var f := fine.get_noise_2d(x, y) * 0.5 + 0.5
			var col: Color
			if d < 3.0:
				col = Color(0.08, 0.05, 0.03)  # outer shadow edge
			elif d < 6.0:
				# Thin carved wood frame (lane K single border): grain + bevel.
				var plank := 0.85 + 0.3 * sin(float(x + y) * 0.55
					+ g * 9.0)
				col = WOOD_DARK.lerp(WOOD, clampf(g * plank, 0.0, 1.0))
				col = col.lerp(Color(0.48, 0.32, 0.17), b * 0.35)
				if x < 6 or y < 6:
					col = col.lightened(0.16)
				if x > S - 7 or y > S - 7:
					col = col.darkened(0.22)
				# Corner plates (bronze L) inside 52px of a corner.
				var cx := mini(x, S - 1 - x)
				var cy := mini(y, S - 1 - y)
				if cx < 30 and cy < 30 and d > 4.0:
					var diag := absf(float(cx - cy))
					if diag < 4.0 or (cx < 18 and cy < 18 and d > 7.0):
						col = BRONZE_DARK.lerp(BRONZE, b)
			elif d < 14.0:
				col = BRONZE_DARK.lerp(BRONZE_LIGHT,
					clampf((d - 11.0) / 3.0, 0.0, 1.0) * (0.6 + 0.4 * f))
			elif d < 16.0:
				col = Color(0.10, 0.07, 0.04)  # groove
			else:
				if kind == "parchment" or kind == "scroll":
					col = PARCHMENT_DARK.lerp(
						Color(0.93, 0.85, 0.66), b)
					col = col.lerp(Color(0.72, 0.55, 0.34),
						pow(1.0 - b, 3.0) * 0.55)  # age stains
					if f > 0.86:
						col = col.darkened(0.10)  # fibres / flecks
					var burn := clampf(1.0 - (d - 16.0) / 22.0,
						0.0, 1.0)
					col = col.lerp(Color(0.55, 0.38, 0.20),
						burn * burn * 0.45)  # burnt/inked edge
				elif kind == "wood":
					col = WOOD_DARK.lerp(WOOD, g)
					if int(y) % 92 < 3:
						col = col.darkened(0.45)  # plank seams
					col = col.lerp(Color(0.45, 0.30, 0.16), b * 0.3)
				else:  # leather
					col = Color(0.115, 0.085, 0.06).lerp(
						Color(0.23, 0.17, 0.11), b)
					if f > 0.88:
						col = col.darkened(0.18)  # tooling pores
					var vig := clampf(1.0 - (d - 16.0) / 60.0,
						0.0, 1.0)
					col = col.darkened(vig * 0.25)
					# Stitched seam just inside the groove.
					if d >= 22.0 and d < 24.0 \
							and int(x + y) % 14 < 7:
						col = Color(0.62, 0.50, 0.30)
			for rv in (rivets if d < 14.0 else []):
				var sh := _rivet_shade(x, y, rv.x, rv.y, 3.2)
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
	var W := 384  # LOW-RES: was 192x72
	var H := 144
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var blotch := _noise(7201, 0.02)
	var grain := _noise(7202, 0.08)
	for y in H:
		for x in W:
			var d := float(mini(mini(x, y), mini(W - 1 - x, H - 1 - y)))
			var b := blotch.get_noise_2d(x * 0.5, y * 0.5) * 0.5 + 0.5
			var g := grain.get_noise_2d(x * 0.15, y * 1.4) * 0.5 + 0.5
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
			elif d < 5.0:
				col = BRONZE_DARK.lerp(BRONZE_LIGHT,
					0.35 + 0.65 * float(y < int(H / 2.0)))
				if state == "hover" or state == "focus":
					col = col.lerp(GOLD_BRIGHT, 0.65)
				elif state == "disabled":
					col = col.lerp(Color(0.3, 0.3, 0.3), 0.7)
			elif d < 6.5:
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
	var S := 192  # LOW-RES: was 96
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var blotch := _noise(7301, 0.03)
	var fine := _noise(7302, 0.3)
	for y in S:
		for x in S:
			var d := float(mini(mini(x, y), mini(S - 1 - x, S - 1 - y)))
			var b := blotch.get_noise_2d(x * 0.5, y * 0.5) * 0.5 + 0.5
			var f := fine.get_noise_2d(x, y) * 0.5 + 0.5
			var col: Color
			if d < 3.0:
				col = Color(0.06, 0.045, 0.03)
			elif d < 11.0:
				# Thin carved stone/bronze frame, lit top-left.
				col = Color(0.30, 0.27, 0.24).lerp(
					Color(0.48, 0.42, 0.34), b)
				col = col.lerp(BRONZE, 0.35)
				if x < 11 or y < 11:
					col = col.lightened(0.18)
				if x > S - 12 or y > S - 12:
					col = col.darkened(0.25)
			elif d < 8.0:
				col = BRONZE_DARK.lerp(BRONZE_LIGHT, f)
			else:
				# Recessed dark socket with inner shadow at top.
				col = Color(0.075, 0.06, 0.05).lerp(
					Color(0.16, 0.125, 0.09), b)
				var sh := clampf(1.0 - (d - 8.0) / 16.0, 0.0, 1.0)
				if y < int(S / 2.0):
					col = col.darkened(sh * 0.5)
				else:
					col = col.lightened(sh * 0.12)
			for rv in ([Vector2(7, 7), Vector2(S - 7, 7),
					Vector2(7, S - 7), Vector2(S - 7, S - 7)]
					if d < 14.0 else []):
				var sh2 := _rivet_shade(x, y, rv.x, rv.y, 2.6)
				if sh2 >= 0.0:
					col = BRONZE_DARK.lerp(BRONZE_LIGHT,
						clampf(sh2, 0.0, 1.0))
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache["slot"] = tex
	return tex


# ---- HUD round 4 material textures (batch14: medallion + plate + book) ----
## All generated once and cached in _tex_cache; components only blit them.

static func _in_poly(x: float, y: float, pts: Array) -> bool:
	var inside := false
	var j := pts.size() - 1
	for i in pts.size():
		var pi: Vector2 = pts[i]
		var pj: Vector2 = pts[j]
		if (pi.y > y) != (pj.y > y):
			var xint := pi.x + (y - pi.y) / (pj.y - pi.y) * (pj.x - pi.x)
			if x < xint:
				inside = not inside
		j = i
	return inside


## Spiked dark-bronze portrait medallion (batch14 player/party panel):
## eight triangular spikes, studded ring, amber gems, dark portrait disc.
static func _medallion_texture() -> Texture2D:
	if _tex_cache.has("medallion"):
		return _tex_cache["medallion"]
	var S := 288
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var blotch := _noise(7401, 0.02)
	var fine := _noise(7402, 0.3)
	var c := Vector2(S * 0.5, S * 0.5)
	var gems: Array = []
	for i in 4:
		var ga := PI * 0.25 + TAU * float(i) / 4.0
		gems.append(c + Vector2(cos(ga), sin(ga)) * 107.0)
	for y in S:
		for x in S:
			var p := Vector2(x, y) - c
			var d := p.length()
			var a := atan2(p.y, p.x)
			var t := fmod(a + TAU, TAU / 8.0) / (TAU / 8.0)
			var tri := 1.0 - absf(2.0 * t - 1.0)
			var limit := 114.0 + 27.0 * pow(tri, 5.0) \
				+ 5.0 * pow(1.0 - tri, 6.0)
			if d > limit:
				continue
			var b := blotch.get_noise_2d(x, y) * 0.5 + 0.5
			var f := fine.get_noise_2d(x, y) * 0.5 + 0.5
			var light := 0.5 + 0.5 * cos(a + 2.35)
			var col: Color
			if d > 97.0:
				# Bronze ring + spikes, lit from top-left.
				col = BRONZE_DARK.lerp(BRONZE_LIGHT,
					clampf(0.18 + 0.62 * light + 0.25 * b, 0.0, 1.0))
				if d > 110.0 and d < 114.0:
					col = col.lightened(0.22)
				if d > 97.0 and d < 101.0:
					col = col.darkened(0.35)
				if d > limit - 3.0:
					col = col.darkened(0.45)
				# Radial groove ticks on the ring.
				if absf(sin(a * 24.0)) > 0.93 and d > 102.0 \
						and d < 110.0:
					col = col.darkened(0.30)
			else:
				# Dark portrait disc, warm centre glow, vignette.
				var glow := clampf(1.0 - Vector2(x - c.x + 22.0,
					y - c.y + 26.0).length() / 105.0, 0.0, 1.0)
				col = Color(0.055, 0.042, 0.035).lerp(
					Color(0.30, 0.20, 0.12), glow * glow * 0.85)
				col = col.lerp(Color(0.16, 0.11, 0.07), b * 0.35)
				if f > 0.90:
					col = col.darkened(0.15)
				if d > 92.0:
					col = GOLD_DIM.lerp(GOLD_BRIGHT, light)
				elif d > 89.0:
					col = col.darkened(0.4)
			for gv in gems:
				var gd := Vector2(x, y).distance_to(gv)
				if gd < 8.5:
					col = BRONZE_DARK
				if gd < 6.0:
					col = Color(0.85, 0.45, 0.10).lerp(
						Color(1.0, 0.80, 0.35),
						clampf(1.0 - gd / 6.0, 0.0, 1.0))
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache["medallion"] = tex
	return tex


## Angled dark name plate (batch14): chamfered right end, bronze border
## band, brushed near-black field. Stretched (not 9-sliced) by frames.
static func _plate_texture() -> Texture2D:
	if _tex_cache.has("plate"):
		return _tex_cache["plate"]
	var W := 512
	var H := 192
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var blotch := _noise(7501, 0.015)
	var brush := _noise(7502, 0.06)
	var outer := [Vector2(4, 8), Vector2(468, 8), Vector2(508, 48),
		Vector2(508, 138), Vector2(462, 184), Vector2(4, 184)]
	var inner := [Vector2(8, 12), Vector2(466, 12), Vector2(503, 50),
		Vector2(503, 136), Vector2(460, 180), Vector2(8, 180)]
	var rivets := [Vector2(24, 28), Vector2(24, 164),
		Vector2(486, 96)]
	for y in H:
		for x in W:
			if not _in_poly(x, y, outer):
				continue
			var b := blotch.get_noise_2d(x, y) * 0.5 + 0.5
			var g := brush.get_noise_2d(x * 0.25, y * 3.0) * 0.5 + 0.5
			var col: Color
			if not _in_poly(x, y, inner):
				var lt := clampf(1.0 - float(y) / H, 0.0, 1.0)
				col = BRONZE_DARK.lerp(BRONZE_LIGHT,
					0.25 + 0.55 * lt + 0.2 * b)
			else:
				col = Color(0.075, 0.062, 0.052).lerp(
					Color(0.16, 0.125, 0.095), b * 0.7 + g * 0.3)
				col = col.lightened(clampf(
					0.10 - float(y) / H * 0.16, -0.08, 0.10))
				if y < 16:
					col = col.lightened(0.18)
				if y > H - 18:
					col = col.darkened(0.25)
			for rv in rivets:
				var sh := _rivet_shade(x, y, rv.x, rv.y, 5.0)
				if sh >= 0.0:
					col = BRONZE_DARK.lerp(BRONZE_LIGHT,
						clampf(sh, 0.0, 1.0))
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache["plate"] = tex
	return tex


## Open quest book (batch14 quest-log-book): dark wood cover, aged
## parchment page, layered page edges, wide right cover strip for the
## iron straps (drawn vector by the screen). Fixed-aspect stretch.
static func _book_texture() -> Texture2D:
	if _tex_cache.has("book"):
		return _tex_cache["book"]
	var W := 600
	var H := 672
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var blotch := _noise(7601, 0.008)
	var grain := _noise(7602, 0.05)
	var fine := _noise(7603, 0.3)
	var page := Rect2(36, 32, 440, 608)
	for y in H:
		for x in W:
			var b := blotch.get_noise_2d(x, y) * 0.5 + 0.5
			var g := grain.get_noise_2d(x * 2.6, y * 0.35) * 0.5 + 0.5
			var f := fine.get_noise_2d(x, y) * 0.5 + 0.5
			var col: Color
			var d_edge := float(mini(mini(x, y),
				mini(W - 1 - x, H - 1 - y)))
			if page.has_point(Vector2(x, y)):
				col = PARCHMENT_DARK.lerp(Color(0.94, 0.86, 0.67), b)
				col = col.lerp(Color(0.72, 0.55, 0.34),
					pow(1.0 - b, 3.0) * 0.5)
				if f > 0.87:
					col = col.darkened(0.09)
				var pd := minf(minf(x - page.position.x,
					page.end.x - x), minf(y - page.position.y,
					page.end.y - y))
				var burn := clampf(1.0 - pd / 30.0, 0.0, 1.0)
				col = col.lerp(Color(0.56, 0.39, 0.20),
					burn * burn * 0.42)
				# Spine shadow down the left of the page.
				var spine := clampf(1.0 - (x - page.position.x) / 46.0,
					0.0, 1.0)
				col = col.darkened(spine * spine * 0.28)
			elif x > page.end.x and x < page.end.x + 16 \
					and y > page.position.y + 4 \
					and y < page.end.y - 4:
				# Layered page edges.
				col = Color(0.80, 0.70, 0.50).darkened(
					0.25 if int(y) % 5 < 2 else 0.0)
			else:
				# Dark wood cover, vertical planks.
				col = WOOD_DARK.lerp(WOOD, clampf(g * 0.8 + b * 0.35,
					0.0, 1.0))
				col = col.lerp(Color(0.42, 0.27, 0.14), b * 0.3)
				if int(x) % 92 < 3:
					col = col.darkened(0.5)
				if d_edge < 4.0:
					col = col.darkened(0.55)
				elif d_edge < 9.0:
					col = col.lightened(0.14)
				# Shadow the page casts on the cover.
				if x >= page.position.x - 8 and x < page.position.x \
						and y > page.position.y and y < page.end.y:
					col = col.darkened(0.4)
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache["book"] = tex
	return tex


## Carved stone/bronze hotbar tray with ornate end caps (9-slice,
## caps live inside the 72px side margins).
static func _tray_texture() -> Texture2D:
	if _tex_cache.has("tray"):
		return _tex_cache["tray"]
	var W := 512
	var H := 112
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var blotch := _noise(7701, 0.02)
	var fine := _noise(7702, 0.3)
	var caps := [Vector2(38, 56), Vector2(W - 38, 56)]
	for y in H:
		for x in W:
			var d := float(mini(mini(x, y), mini(W - 1 - x, H - 1 - y)))
			var b := blotch.get_noise_2d(x, y) * 0.5 + 0.5
			var f := fine.get_noise_2d(x, y) * 0.5 + 0.5
			var col: Color
			if d < 3.0:
				col = Color(0.05, 0.04, 0.03)
			elif d < 7.0:
				col = Color(0.34, 0.29, 0.23).lerp(
					Color(0.52, 0.44, 0.33), b).lerp(BRONZE, 0.4)
				if y < 7:
					col = col.lightened(0.20)
				if y > H - 8:
					col = col.darkened(0.28)
			elif d < 9.0:
				col = BRONZE_DARK.lerp(BRONZE_LIGHT, f)
			else:
				col = Color(0.10, 0.075, 0.055).lerp(
					Color(0.19, 0.14, 0.095), b)
				if y < 24:
					col = col.darkened(0.30)
			for cv in caps:
				var cd := Vector2(x, y).distance_to(cv)
				if cd < 24.0:
					var a := atan2(y - cv.y, x - cv.x)
					var lt := 0.5 + 0.5 * cos(a + 2.35)
					if cd > 19.0:
						col = BRONZE_DARK.lerp(BRONZE_LIGHT,
							0.2 + 0.65 * lt)
					elif cd > 15.0:
						col = Color(0.13, 0.10, 0.07)
					else:
						col = Color(0.30, 0.24, 0.17).lerp(
							Color(0.48, 0.38, 0.24), b)
						var dia := absf(x - cv.x) + absf(y - cv.y)
						if dia < 11.0:
							col = Color(0.72, 0.16, 0.12).lerp(
								Color(1.0, 0.55, 0.35),
								clampf(1.0 - dia / 11.0, 0.0, 1.0))
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache["tray"] = tex
	return tex


## Dark wood + deep-brown chat field with bronze corner plates
## (9-slice 40px). Field carries alpha so idle fade reads through.
static func _chat_texture() -> Texture2D:
	if _tex_cache.has("chat"):
		return _tex_cache["chat"]
	var W := 384
	var H := 192
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var blotch := _noise(7801, 0.015)
	var grain := _noise(7802, 0.07)
	var rivets := [Vector2(9, 9), Vector2(W - 9, 9),
		Vector2(9, H - 9), Vector2(W - 9, H - 9)]
	for y in H:
		for x in W:
			var d := float(mini(mini(x, y), mini(W - 1 - x, H - 1 - y)))
			var b := blotch.get_noise_2d(x, y) * 0.5 + 0.5
			var g := grain.get_noise_2d(x * 0.35, y * 2.6) * 0.5 + 0.5
			var col: Color
			if d < 3.0:
				col = Color(0.06, 0.04, 0.025, 0.97)
			elif d < 10.0:
				col = WOOD_DARK.lerp(WOOD, clampf(g + b * 0.3,
					0.0, 1.0))
				col.a = 0.97
				var cx := mini(x, W - 1 - x)
				var cy := mini(y, H - 1 - y)
				if cx < 28 and cy < 28 and d > 4.0 \
						and absf(float(cx - cy)) < 4.0:
					col = BRONZE_DARK.lerp(BRONZE, b)
					col.a = 0.97
			elif d < 13.0:
				col = BRONZE_DARK.lerp(BRONZE_LIGHT, b)
				col.a = 0.97
			else:
				col = Color(0.085, 0.065, 0.05, 0.90).lerp(
					Color(0.15, 0.11, 0.075, 0.92), b)
				if y < 34:
					col = col.darkened(0.18)
			for rv in (rivets if d < 15.0 else []):
				var sh := _rivet_shade(x, y, rv.x, rv.y, 4.5)
				if sh >= 0.0:
					col = BRONZE_DARK.lerp(BRONZE_LIGHT,
						clampf(sh, 0.0, 1.0))
					col.a = 0.97
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache["chat"] = tex
	return tex


## Gold filigree corner: spiral scrolls + leaves + glowing gem.
## dir = inward direction from the corner (e.g. Vector2(1, 1) top-left).
static func draw_filigree_corner(ci: CanvasItem, corner: Vector2,
		dir: Vector2, s := 1.0) -> void:
	var gold := Color(0.82, 0.62, 0.28)
	var gold_hi := Color(1.0, 0.85, 0.45)
	for pass_i in 2:
		var col := Color(0.25, 0.16, 0.06, 0.85) if pass_i == 0 \
			else gold
		var off := Vector2(1.5, 2.0) if pass_i == 0 else Vector2.ZERO
		var wdt := 3.4 * s if pass_i == 0 else 2.4 * s
		# Main scroll arms along both edges.
		ci.draw_arc(corner + off + Vector2(dir.x * 34, dir.y * 34) * s,
			26.0 * s, 0, TAU, 40, col, wdt, true)
		ci.draw_arc(corner + off + Vector2(dir.x * 34, dir.y * 34) * s,
			15.0 * s, 0, TAU, 32, col, wdt * 0.8, true)
		ci.draw_arc(corner + off + Vector2(dir.x * 78, dir.y * 16) * s,
			13.0 * s, 0, TAU, 28, col, wdt * 0.8, true)
		ci.draw_arc(corner + off + Vector2(dir.x * 16, dir.y * 78) * s,
			13.0 * s, 0, TAU, 28, col, wdt * 0.8, true)
		ci.draw_line(corner + off + Vector2(dir.x * 8, dir.y * 30) * s,
			corner + off + Vector2(dir.x * 96, dir.y * 12) * s,
			col, wdt * 0.75, true)
		ci.draw_line(corner + off + Vector2(dir.x * 30, dir.y * 8) * s,
			corner + off + Vector2(dir.x * 12, dir.y * 96) * s,
			col, wdt * 0.75, true)
		# Leaves along the diagonal.
		for i in 3:
			var lp := corner + off + Vector2(dir.x, dir.y) \
				* (30.0 + 22.0 * float(i)) * s
			var lr := (9.0 - 2.0 * float(i)) * s
			ci.draw_colored_polygon(PackedVector2Array([
				lp + Vector2(0, -lr), lp + Vector2(dir.x * lr * 0.55, 0),
				lp + Vector2(0, lr), lp + Vector2(-dir.x * lr * 0.55, 0)]),
				col)
	# Glowing amber gem at the corner heart.
	var gc := corner + Vector2(dir.x * 20, dir.y * 20) * s
	ci.draw_circle(gc, 15.0 * s, Color(1.0, 0.62, 0.15, 0.20))
	ci.draw_circle(gc, 10.0 * s, Color(1.0, 0.66, 0.18, 0.32))
	ci.draw_circle(gc, 6.5 * s, Color(0.92, 0.52, 0.12))
	ci.draw_circle(gc + Vector2(-2, -2) * s, 2.6 * s, gold_hi)


## Faint glowing rune: hand-drawn strokes (font-independent).
static func draw_rune(ci: CanvasItem, pos: Vector2, s: float,
		variant: int, alpha := 0.55) -> void:
	var col := Color(1.0, 0.72, 0.25, alpha)
	var glow := Color(1.0, 0.62, 0.15, alpha * 0.35)
	var top := pos + Vector2(0, -s)
	var bot := pos + Vector2(0, s)
	ci.draw_line(top, bot, glow, 4.5, true)
	ci.draw_line(top, bot, col, 2.0, true)
	match variant % 4:
		0:
			ci.draw_line(top, pos + Vector2(s * 0.7, -s * 0.35),
				col, 2.0, true)
			ci.draw_line(pos + Vector2(0, -s * 0.3),
				pos + Vector2(s * 0.7, s * 0.05), col, 2.0, true)
		1:
			ci.draw_line(top, pos + Vector2(s * 0.75, 0), col, 2.0, true)
			ci.draw_line(pos + Vector2(s * 0.75, 0), bot, col, 2.0, true)
		2:
			ci.draw_line(pos + Vector2(-s * 0.6, -s * 0.5),
				pos + Vector2(s * 0.6, s * 0.1), col, 2.0, true)
			ci.draw_line(pos + Vector2(s * 0.6, -s * 0.5),
				pos + Vector2(-s * 0.6, s * 0.1), col, 2.0, true)
		_:
			ci.draw_line(pos, pos + Vector2(s * 0.7, -s * 0.6),
				col, 2.0, true)
			ci.draw_line(pos, pos + Vector2(s * 0.7, s * 0.6),
				col, 2.0, true)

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
## Lane N3: rarity shape/pip/palette data lives in accessibility.gd so
## settings, tooltips and slots can never disagree about a tier.
const AccessibilityRef := preload("res://scripts/accessibility.gd")


static func _ancient_style(kind: String,
		alpha := 1.0) -> StyleBox:
	return AncientStyleBoxScript.new(_panel_texture(kind), 18.0, alpha)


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
		s.content_margin_left = 20.0
		s.content_margin_right = 20.0
		s.content_margin_top = 17.0
		s.content_margin_bottom = 17.0
	return s


static func panel_style_kind(kind: String,
		alpha := 1.0) -> StyleBox:
	if kind == "navy":
		# Design rule (21 Dec): dark navy translucent, thin gold.
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.015, 0.035, 0.075, 0.92 * alpha)
		s.border_color = Color(0.85, 0.68, 0.35, 0.85)
		s.set_border_width_all(1)
		s.set_corner_radius_all(6)
		s.shadow_color = Color(0, 0, 0, 0.55)
		s.shadow_size = 14
		s.shadow_offset = Vector2(0, 5)
		return s
	return _ancient_style(kind, alpha)


## Flat fallback kept for callers that mutate border_color (shop rows,
## skill nodes). Still wood/bronze, never a thin gold box on black.
static func button_style(state := "normal", accent := false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	match state:
		"hover":
			s.bg_color = Color(0.62, 0.14, 0.10, 0.98) if accent \
				else Color(0.06, 0.12, 0.23, 0.97)
			s.border_color = GOLD_BRIGHT
		"pressed":
			s.bg_color = Color(0.40, 0.08, 0.06, 1.0) if accent \
				else Color(0.02, 0.05, 0.11, 1.0)
			s.border_color = GOLD_BRIGHT
		"disabled":
			s.bg_color = Color(0.13, 0.12, 0.11, 0.78)
			s.border_color = Color(0.38, 0.35, 0.31)
		"focus":
			s.bg_color = Color(0, 0, 0, 0)
			s.border_color = Color(GOLD_BRIGHT, 0.95)
		_:
			s.bg_color = Color(0.48, 0.10, 0.08, 0.98) if accent \
				else Color(0.03, 0.07, 0.14, 0.94)
			s.border_color = GOLD_BRIGHT if accent \
				else Color(0.85, 0.68, 0.35, 0.65)
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.set_content_margin_all(10.0)
	s.content_margin_left = 16.0
	s.content_margin_right = 16.0
	s.shadow_color = Color(0, 0, 0, 0.55)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0, 2)
	return s


static func plaque_style(state := "normal",
		accent := false) -> StyleBox:
	# Navy/gold roster card (concept): selected glows gold.
	var s := StyleBoxFlat.new()
	match state:
		"hover":
			s.bg_color = Color(0.07, 0.14, 0.26, 0.97)
			s.border_color = GOLD_BRIGHT
			s.set_border_width_all(2)
		"pressed":
			s.bg_color = Color(0.10, 0.18, 0.34, 0.98)
			s.border_color = GOLD_BRIGHT
			s.set_border_width_all(2)
		"focus":
			s.bg_color = Color(0, 0, 0, 0)
			s.border_color = Color(GOLD_BRIGHT, 0.95)
			s.set_border_width_all(1)
		_:
			s.bg_color = Color(0.05, 0.11, 0.22, 0.96) if accent \
				else Color(0.02, 0.05, 0.11, 0.92)
			s.border_color = GOLD_BRIGHT if accent \
				else Color(0.85, 0.68, 0.35, 0.45)
			s.set_border_width_all(2 if accent else 1)
	s.set_corner_radius_all(5)
	s.content_margin_left = 18.0
	s.content_margin_right = 18.0
	s.content_margin_top = 8.0
	s.content_margin_bottom = 8.0
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 3)
	return s


static func slot_style(tint := Color.WHITE) -> StyleBoxTexture:
	var s := _style_from(_slot_texture(), 9.0)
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
		color := BRONZE_LIGHT, arm := 20.0, width := 1.6,
		inset := 4.0) -> void:
	var r := rect.grow(-inset)
	var corners := [r.position, Vector2(r.end.x, r.position.y),
		Vector2(r.position.x, r.end.y), r.end]
	var dirs := [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]
	for i in 4:
		var c: Vector2 = corners[i]
		var d: Vector2 = dirs[i]
		for off in [0.0]:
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
				color, 20.0, 1.6, 4.0)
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
		if has_meta("baked_static_meta"):
			return  # brackets+stylebox are in the baked texture
		UiKit.draw_corner_brackets(self, Rect2(Vector2.ZERO, size),
			ornament_color, 20.0, 1.6, 4.0)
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
	# Perf: shadow+outline = two extra glyph passes per label; the
	# outline alone separates text from the world, so shadow only
	# applies when no outline was requested.
	if opts.get("shadow", false) and outline <= 0:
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
		# Accent = red primary (Dive In / Step Through), else navy.
		b.add_theme_stylebox_override(state,
			button_style(state, true) if accent
			else plaque_style(state, false))
	b.mouse_entered.connect(func() -> void:
		if not b.disabled and ui_sound_hook.is_valid():
			ui_sound_hook.call("hover", 1.0))
	b.pressed.connect(func() -> void:
		if ui_sound_hook.is_valid():
			ui_sound_hook.call("click", 1.0))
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
	## Framed bar (batch14): chamfered dark-bronze frame, deep trough,
	## gradient fill + gloss, ghost (recent-loss) fill, segment ticks.
	## Value text centred, or right-aligned inside the bar when
	## align_right (player/party HP + MP numbers). Redraws only when
	## the value actually moves.
	var kind := "hp"
	var frac := 1.0
	var ghost_frac := 1.0
	var segments := 10
	var bar_text := ""
	var fill_color := Color(0.82, 0.18, 0.14)
	var align_right := false
	var baked_static := false  # frame/trough in baked texture
	var bake_capture := false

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

	func _chamfer_pts(r: Rect2, ch_in: float) -> PackedVector2Array:
		var ch := minf(ch_in, minf(r.size.x, r.size.y) * 0.49)
		return PackedVector2Array([
			r.position, Vector2(r.end.x - ch, r.position.y),
			Vector2(r.end.x, r.position.y + ch),
			Vector2(r.end.x, r.end.y - ch),
			Vector2(r.end.x - ch, r.end.y),
			Vector2(r.position.x, r.end.y)])

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 6.0 or h < 4.0:
			return
		var ch := minf(h * 0.42, 9.0)
		var frame := Rect2(1, 1, w - 2, h - 2)
		var trough := frame.grow(-3.5)
		if not baked_static:
			draw_colored_polygon(_chamfer_pts(
				Rect2(frame.position + Vector2(0, 2), frame.size), ch),
				Color(0, 0, 0, 0.55))
			draw_colored_polygon(_chamfer_pts(frame, ch),
				UiKit.BRONZE_DARK)
			draw_colored_polygon(_chamfer_pts(frame.grow(-1.5), ch),
				UiKit.BRONZE)
			draw_colored_polygon(_chamfer_pts(trough, ch * 0.8),
				Color(0.06, 0.045, 0.04, 0.98))
		if bake_capture:
			return
		if ghost_frac > frac:
			draw_rect(Rect2(trough.position,
				Vector2(trough.size.x * ghost_frac, trough.size.y)),
				Color(0.95, 0.82, 0.55, 0.70))
		var fw := trough.size.x * frac
		if fw > 1.0:
			var strips := 4
			for i in strips:
				var t := float(i) / float(strips - 1)
				var c := fill_color.lightened(0.42 * (1.0 - t)) \
					.darkened(0.34 * t)
				draw_rect(Rect2(trough.position.x,
					trough.position.y + trough.size.y * float(i) / strips,
					fw, trough.size.y / strips + 1.0), c)
			draw_rect(Rect2(trough.position,
				Vector2(fw, trough.size.y * 0.36)),
				Color(1, 1, 1, 0.22))
			draw_line(Vector2(trough.position.x + fw, trough.position.y),
				Vector2(trough.position.x + fw, trough.end.y),
				Color(1, 0.97, 0.85, 0.9), 1.6)
		if segments > 1:
			# One multiline command instead of segments-1 draw_lines.
			var tick_pts := PackedVector2Array()
			for i in range(1, segments):
				var tx := trough.position.x + trough.size.x \
					* float(i) / float(segments)
				tick_pts.append(Vector2(tx, trough.position.y + 1))
				tick_pts.append(Vector2(tx, trough.end.y - 1))
			draw_multiline(tick_pts,
				Color(0.04, 0.03, 0.025, 0.55), 1.6)
		if kind == "xp":
			# Rune diamonds along the strip, lit up to the fill edge.
			var n := maxi(6, int(w / 26.0))
			for i in n:
				var cx := trough.position.x + trough.size.x \
					* (float(i) + 0.5) / float(n)
				var lit := float(i) / float(n) < frac
				var r := minf(h * 0.30, 4.0)
				var cy := h * 0.5
				draw_colored_polygon(PackedVector2Array([
					Vector2(cx, cy - r), Vector2(cx + r * 0.7, cy),
					Vector2(cx, cy + r), Vector2(cx - r * 0.7, cy)]),
					Color(1.0, 0.88, 0.52, 0.95) if lit
					else Color(0.45, 0.38, 0.30, 0.6))
		if bar_text != "" and h >= 12.0:
			var fs := int(clampf(h * 0.74, 11.0, 17.0))
			var font := UiKit.body_font(true)
			var pos := Vector2(0, h * 0.5 + fs * 0.36)
			var align := HORIZONTAL_ALIGNMENT_CENTER
			var tw := w
			if align_right:
				align = HORIZONTAL_ALIGNMENT_RIGHT
				tw = w - 10.0
			draw_string_outline(font, pos, bar_text, align, tw, fs, 5,
				Color(0.03, 0.02, 0.015, 0.92))
			draw_string(font, pos, bar_text, align, tw, fs, Color.WHITE)


static func make_stat_bar(kind := "hp", frac := 1.0, width := 260.0,
		height := 18.0) -> StatBar:
	return StatBar.new(kind, frac, width, height)


## Thin XP rune strip: violet fill, diamond runes along the trough.
static func make_xp_strip(frac := 0.0, width := 300.0) -> StatBar:
	var b := StatBar.new("xp", frac, width, 11.0)
	b.segments = 0
	return b


class Medallion:
	extends Control
	## Spiked dark-bronze portrait medallion (batch14): cached ring
	## texture, class glyph / initial on the dark disc, level gem
	## badge at the bottom, optional HP arc on the ring.
	var glyph := "⚔"
	var level := 1
	var hp_arc := -1.0
	var diameter := 72.0
	var show_level := true
	var baked_static := false  # ring/glyph/badge in baked texture

	func _init(p_glyph := "⚔", p_level := 1, p_diameter := 72.0) -> void:
		glyph = p_glyph
		level = p_level
		diameter = p_diameter
		custom_minimum_size = Vector2(diameter, diameter)
		mouse_filter = MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func set_level(v: int) -> void:
		if v != level:
			level = v
			queue_redraw()

	func set_glyph(g: String) -> void:
		if g != glyph:
			glyph = g
			queue_redraw()

	func set_hp_arc(f: float) -> void:
		if absf(f - hp_arc) > 0.005:
			hp_arc = f
			queue_redraw()

	func _draw() -> void:
		if size.x < 8.0 or size.y < 8.0:
			return
		var side := minf(size.x, size.y)
		var c := size * 0.5
		var r := side * 0.5
		if baked_static:
			if hp_arc >= 0.0:
				var acol := Color(0.88, 0.22, 0.16).lerp(
					Color(0.98, 0.72, 0.30), clampf(hp_arc, 0.0, 1.0))
				draw_arc(c, r * 0.845, -PI * 0.5,
					-PI * 0.5 + TAU * clampf(hp_arc, 0.0, 1.0), 56,
					acol, maxf(2.0, side * 0.028), true)
			return
		draw_circle(c + Vector2(0, side * 0.03), r * 0.96,
			Color(0, 0, 0, 0.5))
		draw_texture_rect(UiKit._medallion_texture(),
			Rect2(c - Vector2(r, r), Vector2(side, side)), false)
		if hp_arc >= 0.0:
			var col := Color(0.88, 0.22, 0.16).lerp(
				Color(0.98, 0.72, 0.30), clampf(hp_arc, 0.0, 1.0))
			draw_arc(c, r * 0.845, -PI * 0.5,
				-PI * 0.5 + TAU * clampf(hp_arc, 0.0, 1.0), 56, col,
				maxf(2.0, side * 0.028), true)
		if glyph != "":
			var fs := int(side * 0.40)
			var font := UiKit.title_font(800)
			var pos := Vector2(0, c.y + fs * 0.36)
			draw_string(font, pos + Vector2(0, 2), glyph,
				HORIZONTAL_ALIGNMENT_CENTER, size.x, fs,
				Color(0, 0, 0, 0.75))
			draw_string(font, pos, glyph, HORIZONTAL_ALIGNMENT_CENTER,
				size.x, fs, UiKit.GOLD_BRIGHT)
		if show_level:
			# Level gem badge, bottom centre of the ring.
			var bc := c + Vector2(0, r * 0.86)
			var br := side * 0.155
			var dia := PackedVector2Array([
				bc + Vector2(0, -br), bc + Vector2(br * 0.82, 0),
				bc + Vector2(0, br), bc + Vector2(-br * 0.82, 0)])
			draw_colored_polygon(dia, UiKit.BRONZE_DARK)
			var inner := PackedVector2Array()
			for p in dia:
				inner.append(bc + (p - bc) * 0.80)
			draw_colored_polygon(inner, Color(0.62, 0.12, 0.14))
			var inner2 := PackedVector2Array()
			for p in dia:
				inner2.append(bc + (p - bc) * 0.58)
			draw_colored_polygon(inner2, Color(0.85, 0.24, 0.20))
			draw_circle(bc + Vector2(-br * 0.22, -br * 0.30),
				br * 0.16, Color(1, 1, 1, 0.85))
			var bfs := int(br * 1.02)
			draw_string(UiKit.body_font(true),
				Vector2(bc.x - br, bc.y + bfs * 0.37), str(level),
				HORIZONTAL_ALIGNMENT_CENTER, br * 2.0, bfs,
				Color(1.0, 0.94, 0.80))


static func make_medallion(glyph := "⚔", level := 1,
		diameter := 72.0) -> Medallion:
	return Medallion.new(glyph, level, diameter)


class PlayerFrame:
	extends PanelContainer
	## Batch14 player frame: NO rectangular box. Large spiked portrait
	## medallion left, angled dark name plate right with gold serif
	## name, thick red HP + blue MP bars (numbers right-aligned
	## inside), thin stamina bar, XP rune strip. Design space
	## 372x153; ~268x110 at ui_scale 0.72. Manual layout so it fits
	## whatever rect the coordinator assigns.
	var medallion: Medallion
	var name_label: Label
	var hp_bar: StatBar
	var mp_bar: StatBar
	var stamina_bar: StatBar
	var xp_bar: StatBar
	var _icons: Array = []
	var _ui_scale := 1.0
	var _holder: Control
	var _identity_name := ""
	var _identity_level := -1

	func _init(player_name := "Hero", level := 1, glyph := "⚔",
			ui_scale := 1.0) -> void:
		_ui_scale = ui_scale
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		mouse_filter = MOUSE_FILTER_PASS
		custom_minimum_size = Vector2(304, 108) * ui_scale
		# PanelContainer would stretch manual children; one holder
		# child takes the stretch, its children lay out manually.
		_holder = Control.new()
		_holder.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_holder)
		medallion = UiKit.make_medallion(glyph, level, 76.0 * ui_scale)
		medallion.show_level = false  # level lives on the name line
		_holder.add_child(medallion)
		name_label = UiKit.label(player_name, 17, UiKit.GOLD_BRIGHT,
			{"title": true, "weight": 800, "spacing": 0.5,
			"shadow": true, "outline": 4})
		name_label.clip_text = true
		_holder.add_child(name_label)
		hp_bar = UiKit.make_stat_bar("hp", 1.0, 200.0, 26.0)
		mp_bar = UiKit.make_stat_bar("mp", 1.0, 200.0, 20.0)
		stamina_bar = UiKit.make_stat_bar("stamina", 1.0, 200.0, 11.0)
		xp_bar = UiKit.make_xp_strip(0.0, 200.0)
		hp_bar.align_right = true
		mp_bar.align_right = true
		for b in [hp_bar, mp_bar, stamina_bar, xp_bar]:
			b.custom_minimum_size = Vector2.ZERO
			_holder.add_child(b)
		# Hand-drawn symbols replace HP/MP/ST/XP text labels.
		for spec in [["heart", Color(1.0, 0.38, 0.34), "Health"],
				["droplet", Color(0.45, 0.70, 1.0), "Mana"],
				["bolt", Color(0.65, 1.0, 0.45), "Stamina"],
				["star", Color(1.0, 0.85, 0.40), "Experience"]]:
			var icon = HudIconRef.new(spec[0], spec[1], 18.0)
			icon.tooltip_text = spec[2]
			icon.mouse_filter = Control.MOUSE_FILTER_STOP
			_holder.add_child(icon)
			_icons.append(icon)
		resized.connect(_layout)
		_layout()

	func _layout() -> void:
		# Clean compact frame (304x108 design): portrait left, one
		# name+level line, HP, MP, thin stamina, thin XP. No overlap.
		var w := size.x if size.x > 10.0 else custom_minimum_size.x
		var h := size.y if size.y > 10.0 else custom_minimum_size.y
		var ky := h / 108.0
		var med := 76.0 * ky
		medallion.position = Vector2(8.0, 8.0 * ky)
		medallion.size = Vector2(med, med)
		var tx := 92.0
		var tw := w - tx - 10.0
		name_label.position = Vector2(tx, 6.0 * ky)
		name_label.size = Vector2(tw, 24.0 * ky)
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var nfs := maxi(13, int(round(17.0 * ky)))
		var font := UiKit.title_font(800, 0.5)
		while nfs > 11 and font.get_string_size(name_label.text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > tw:
			nfs -= 1
		name_label.add_theme_font_size_override("font_size", nfs)
		var bx := tx + 22.0
		var bw := tw - 22.0
		hp_bar.position = Vector2(bx, 34.0 * ky)
		hp_bar.size = Vector2(bw, 20.0 * ky)
		mp_bar.position = Vector2(bx, 58.0 * ky)
		mp_bar.size = Vector2(bw, 16.0 * ky)
		stamina_bar.position = Vector2(bx, 79.0 * ky)
		stamina_bar.size = Vector2(bw, 7.0 * ky)
		xp_bar.position = Vector2(bx, 91.0 * ky)
		xp_bar.size = Vector2(bw, 8.0 * ky)
		var icon_ys := [36.0, 58.0, 76.0, 90.0]
		for i in _icons.size():
			_icons[i].position = Vector2(tx, icon_ys[i] * ky)
			_icons[i].size = Vector2(15, 15) * ky
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 10.0 or h < 10.0:
			return
		draw_rect(Rect2(2, 3, w - 2, h - 2), Color(0, 0, 0, 0.45))
		draw_rect(Rect2(0, 0, w, h), Color(0.07, 0.055, 0.04, 0.92))
		draw_rect(Rect2(0, 0, w, h), Color(0.62, 0.48, 0.24, 0.95), false, 1.5)

	func set_identity(player_name: String, level: int) -> void:
		# Called every frame by main; only touch layout/theme (and
		# the baked medallion badge) when identity actually changes.
		if player_name == _identity_name and level == _identity_level:
			return
		var level_changed := level != _identity_level
		_identity_name = player_name
		_identity_level = level
		name_label.text = "%s   Lv %d" % [player_name, level]
		medallion.set_level(level)
		_layout()
		if level_changed and has_meta("bake_refresh"):
			(get_meta("bake_refresh") as Callable).call()

	## values: {hp,mp,stamina,xp fractions, hp_text,mp_text,
	## stamina_text, ghost_hp}
	func set_values(values: Dictionary) -> void:
		hp_bar.set_frac(float(values.get("hp", 1.0)),
			float(values.get("ghost_hp", -1.0)))
		var mp_f := float(values.get("mp", 1.0))
		mp_bar.set_frac(mp_f, mp_f)
		var st_f := float(values.get("stamina", 1.0))
		stamina_bar.set_frac(st_f, st_f)
		var xp_f := float(values.get("xp", 0.0))
		xp_bar.set_frac(xp_f, xp_f)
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
	## Bevelled stone/bronze slot: painted-look glyph icon with glow,
	## key plaque top-left, count wax-seal bottom-right, radial
	## cooldown sweep + seconds, selected = gold glow + raised icon.
	## A real Button (clickable). Works at px 44-60.
	var key_text := "1"
	var count := -1
	var cooldown_frac := 0.0
	var cooldown_secs := 0.0
	var selected := false
	var baked_static := false  # icon/key plaque in baked texture
	var _px := 60.0
	var _icon: Label
	var _glow: Label
	var _cd_label: Label

	func _init(p_key := "1", p_icon := "✹", p_count := -1,
			px := 60.0) -> void:
		key_text = p_key
		count = p_count
		_px = px
		custom_minimum_size = Vector2(px, px)
		for state in ["normal", "hover", "pressed", "focus",
				"disabled"]:
			var tint := Color.WHITE
			if state == "hover":
				tint = Color(1.28, 1.14, 0.86)
			elif state == "pressed":
				tint = Color(0.8, 0.72, 0.6)
			elif state == "disabled":
				tint = Color(0.55, 0.55, 0.55)
			add_theme_stylebox_override(state, UiKit.slot_style(tint))
		var fs := int(px * 0.46)
		_glow = UiKit.label(p_icon, fs, Color(1.0, 0.72, 0.25, 0.40),
			{"align": HORIZONTAL_ALIGNMENT_CENTER})
		_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
		_glow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(_glow)
		_icon = UiKit.label(p_icon, fs, Color(1.0, 0.96, 0.88),
			{"align": HORIZONTAL_ALIGNMENT_CENTER, "shadow": true,
			"outline": 5})
		_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(_icon)
		_cd_label = UiKit.label("", maxi(12, int(px * 0.30)),
			Color.WHITE, {"bold": true, "outline": 5,
			"align": HORIZONTAL_ALIGNMENT_CENTER})
		_cd_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		_cd_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(_cd_label)
		resized.connect(_on_resized)

	func _on_resized() -> void:
		pivot_offset = size * 0.5
		queue_redraw()

	func set_icon(p_icon: String) -> void:
		_icon.text = p_icon
		_glow.text = p_icon

	func set_count(n: int) -> void:
		if n != count:
			count = n
			queue_redraw()

	func set_selected(v: bool) -> void:
		if v == selected:
			return
		selected = v
		scale = Vector2(1.07, 1.07) if selected else Vector2.ONE
		_icon.offset_top = -3.0 if selected else 0.0
		_glow.offset_top = -3.0 if selected else 0.0
		_glow.modulate.a = 1.6 if selected else 1.0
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
		if w < 8.0 or h < 8.0:
			return
		if selected:
			for i in 3:
				var g := float(i) * 2.0
				draw_rect(Rect2(1.0 + g, 1.0 + g,
					w - 2.0 - g * 2.0, h - 2.0 - g * 2.0),
					Color(UiKit.GOLD_BRIGHT, 0.30 - 0.09 * float(i)),
					false, 3.0)
			draw_rect(Rect2(2, 2, w - 4, h - 4),
				Color(UiKit.GOLD_BRIGHT, 0.98), false, 2.4)
		if cooldown_frac > 0.0:
			# Radial sweep veil from twelve o'clock.
			var c := Vector2(w, h) * 0.5
			var rad := minf(w, h) * 0.46
			var pts := PackedVector2Array([c])
			var steps := maxi(4, int(40.0 * cooldown_frac))
			for i in steps + 1:
				var a := -PI * 0.5 + TAU * cooldown_frac \
					* float(i) / float(steps)
				pts.append(c + Vector2(cos(a), sin(a)) * rad)
			draw_colored_polygon(pts, Color(0.02, 0.02, 0.06, 0.74))
			var ea := -PI * 0.5 + TAU * cooldown_frac
			draw_line(c, c + Vector2(cos(ea), sin(ea)) * rad,
				Color(1.0, 0.90, 0.60, 0.9), 1.8, true)
		if baked_static:
			_draw_count_seal(w, h)
			return
		# Key plaque, top-left.
		var kp := Rect2(2.5, 2.5, _px * 0.34, _px * 0.30)
		draw_rect(Rect2(kp.position + Vector2(0, 1.5), kp.size),
			Color(0, 0, 0, 0.5))
		draw_rect(kp, Color(0.15, 0.105, 0.065, 0.97))
		draw_rect(kp, UiKit.BRONZE, false, 1.4)
		draw_string(UiKit.body_font(true),
			Vector2(kp.position.x, kp.position.y + kp.size.y * 0.80),
			key_text, HORIZONTAL_ALIGNMENT_CENTER, kp.size.x,
			maxi(10, int(_px * 0.22)), UiKit.GOLD_BRIGHT)
		_draw_count_seal(w, h)

	func _draw_count_seal(w: float, h: float) -> void:
		# Count wax seal, bottom-right.
		if count >= 0:
			var c := Vector2(w - _px * 0.20, h - _px * 0.20)
			var sr := _px * 0.185
			draw_circle(c + Vector2(0, 1.5), sr, Color(0, 0, 0, 0.5))
			draw_circle(c, sr, UiKit.WAX.darkened(0.2))
			draw_circle(c + Vector2(-0.7, -0.7), sr * 0.9, UiKit.WAX)
			draw_arc(c, sr * 0.68, 0, TAU, 24, UiKit.WAX_LIGHT, 1.2,
				true)
			draw_string(UiKit.body_font(true),
				Vector2(c.x - sr, c.y + sr * 0.42), str(count),
				HORIZONTAL_ALIGNMENT_CENTER, sr * 2.0,
				maxi(10, int(_px * 0.24)), Color(1.0, 0.93, 0.78))


static func make_hotbar_slot(key := "1", p_icon := "✹", count := -1,
		px := 60.0) -> HotbarSlot:
	return HotbarSlot.new(key, p_icon, count, px)


class HotbarTray:
	extends PanelContainer
	## Carved stone/bronze tray; ornate end caps are baked into the
	## cached tray texture's 9-slice margins.
	func _init(px := 60.0) -> void:
		var s := StyleBoxTexture.new()
		s.texture = UiKit._tray_texture()
		s.texture_margin_left = 72.0
		s.texture_margin_right = 72.0
		s.texture_margin_top = 14.0
		s.texture_margin_bottom = 14.0
		var pad := clampf(px / 60.0, 0.7, 1.0)
		s.content_margin_left = 30.0 * pad
		s.content_margin_right = 30.0 * pad
		s.content_margin_top = 7.0 * pad
		s.content_margin_bottom = 7.0 * pad
		add_theme_stylebox_override("panel", s)
		mouse_filter = MOUSE_FILTER_IGNORE


## Stone/bronze tray holding slots. specs: [[key, icon, count], ...]
## Slots: tray.get_meta("slots") -> Array[HotbarSlot]
static func make_hotbar(specs: Array, px := 60.0) -> PanelContainer:
	var tray := HotbarTray.new(px)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation",
		maxi(4, int(round(6.0 * clampf(px / 60.0, 0.7, 1.0)))))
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
	## Dark-bronze spiked compass ring overlay for the circular
	## minimap (batch14 language): spike accents, double ring, tick
	## marks, cardinal plaques, heading needle, clock medallion
	## overlapping the bottom. Mouse-ignore; place over map_canvas.
	var clock_frac := 0.35  # 0=midnight .. 0.5=noon
	var clock_text := "07:42"
	var heading := 0.0
	var baked_static := false  # ring/ticks/cardinals in baked texture
	var bake_capture := false  # duplicate being rendered into texture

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
		if not baked_static:
			_draw_ring_static(c, r)
		if not bake_capture:
			_draw_dynamic(c, r)

	func _draw_ring_static(c: Vector2, r: float) -> void:
		# Spiked accents behind the ring (medallion language).
		for i in 8:
			var a := TAU * float(i) / 8.0 + PI / 8.0
			var dir := Vector2(cos(a), sin(a))
			var side := Vector2(-dir.y, dir.x)
			draw_colored_polygon(PackedVector2Array([
				c + dir * (r + 7.0),
				c + dir * (r - 6.0) + side * 7.0,
				c + dir * (r - 6.0) - side * 7.0]),
				UiKit.BRONZE_DARK)
			draw_colored_polygon(PackedVector2Array([
				c + dir * (r + 4.0),
				c + dir * (r - 5.0) + side * 4.5,
				c + dir * (r - 5.0) - side * 4.5]),
				UiKit.BRONZE)
		draw_arc(c, r, 0, TAU, 72, UiKit.BRONZE_DARK, 4.5, true)
		draw_arc(c, r - 2.5, 0, TAU, 72, UiKit.BRONZE, 1.8, true)
		for i in 36:
			var a := TAU * float(i) / 36.0
			var big := i % 9 == 0
			var p1 := c + Vector2(cos(a), sin(a)) \
				* (r - (13.0 if big else 10.0))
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
			draw_circle(p, 9.5, Color(0.17, 0.12, 0.08))
			draw_arc(p, 9.5, 0, TAU, 28, UiKit.BRONZE_LIGHT, 1.6, true)
			var col := Color(0.95, 0.35, 0.28) if card[0] == "N" \
				else UiKit.GOLD_BRIGHT
			draw_string(UiKit.title_font(800),
				Vector2(p.x - 11, p.y + 5), str(card[0]),
				HORIZONTAL_ALIGNMENT_CENTER, 22, 14, col)
	func _draw_dynamic(c: Vector2, r: float) -> void:
		# Heading needle at top of ring.
		var na := -PI * 0.5 + heading
		var tip := c + Vector2(cos(na), sin(na)) * (r - 16.0)
		var base := c + Vector2(cos(na), sin(na)) * (r - 30.0)
		var side2 := Vector2(-sin(na), cos(na)) * 5.0
		draw_colored_polygon(PackedVector2Array(
			[tip, base + side2, base - side2]),
			Color(0.95, 0.80, 0.40, 0.95))
		# Clock medallion overlapping bottom ring.
		var mc := Vector2(c.x, c.y + r - 2.0)
		var mr := 21.0
		draw_circle(mc + Vector2(0, 2), mr, Color(0, 0, 0, 0.45))
		draw_circle(mc, mr, UiKit.BRONZE_DARK)
		draw_circle(mc, mr * 0.9, Color(0.14, 0.105, 0.07))
		draw_arc(mc, mr * 0.9, 0, TAU, 36, UiKit.BRONZE_LIGHT, 1.8,
			true)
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


# ---- Quest tracker / party / chat / currency ---------------------------------------

class QuestTracker:
	extends PanelContainer
	## Mini parchment book page (batch14 echo): dark wood cover edge,
	## parchment field, gold filigree corners, iron strap on the
	## right, faint runes. Rows VBox is a DIRECT child (name "Rows").
	func _init() -> void:
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		mouse_filter = MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		if has_meta("baked_static_meta"):
			return  # parchment/filigree are in the baked texture
		if size.x < 20.0 or size.y < 20.0:
			return
		var s := clampf(size.x / 264.0, 0.65, 1.3)
		# Wood cover + shadow.
		draw_rect(Rect2(2, 4, size.x - 4, size.y - 4),
			Color(0, 0, 0, 0.45))
		draw_texture_rect_region(UiKit._panel_texture("wood"),
			Rect2(0, 0, size.x, size.y), Rect2(6, 6, 180, 180))
		# Parchment page, wider wood strip on the right.
		var page := Rect2(7.0 * s, 7.0 * s,
			size.x - 30.0 * s, size.y - 14.0 * s)
		draw_rect(Rect2(page.position + Vector2(0, 2), page.size),
			Color(0, 0, 0, 0.4))
		draw_texture_rect_region(UiKit._panel_texture("parchment"),
			page, Rect2(30, 30, 132, 132))
		draw_rect(page, Color(0.45, 0.32, 0.16, 0.8), false, 1.6)
		# Iron strap + rivets on the right wood strip.
		var sx := size.x - 15.0 * s
		for fy in [0.22, 0.78]:
			var strap := Rect2(sx - 9.0 * s,
				size.y * fy - 6.0 * s, 18.0 * s, 12.0 * s)
			draw_rect(strap, Color(0.16, 0.15, 0.16))
			draw_rect(strap, Color(0.38, 0.36, 0.38), false, 1.4)
			draw_circle(strap.get_center(), 3.4 * s,
				Color(0.55, 0.52, 0.50))
			draw_circle(strap.get_center() + Vector2(-1, -1),
				1.4 * s, Color(0.85, 0.82, 0.78))
		# Gold filigree at the page corners + faint runes.
		UiKit.draw_filigree_corner(self, page.position,
			Vector2(1, 1), 0.34 * s)
		UiKit.draw_filigree_corner(self,
			Vector2(page.end.x, page.position.y), Vector2(-1, 1),
			0.34 * s)
		UiKit.draw_filigree_corner(self,
			Vector2(page.position.x, page.end.y), Vector2(1, -1),
			0.34 * s)
		UiKit.draw_filigree_corner(self, page.end,
			Vector2(-1, -1), 0.34 * s)
		UiKit.draw_rune(self, Vector2(page.end.x - 12.0 * s,
			page.position.y + 34.0 * s), 7.0 * s, 0, 0.40)
		UiKit.draw_rune(self, Vector2(page.position.x + 12.0 * s,
			page.end.y - 34.0 * s), 7.0 * s, 2, 0.35)


## Mini book-page quest tracker. quests: [{title, objective,
## distance_m, turn_in, progress, main}]
static func make_quest_tracker(quests: Array, width := 264.0,
		max_shown := 3) -> PanelContainer:
	var panel := QuestTracker.new()
	panel.custom_minimum_size.x = width
	panel.set_meta("tracker_width", width)
	panel.set_meta("max_shown", max_shown)
	var s := clampf(width / 264.0, 0.65, 1.3)
	var margins := StyleBoxEmpty.new()
	margins.content_margin_left = 18.0 * s
	margins.content_margin_right = 38.0 * s
	margins.content_margin_top = 16.0 * s
	margins.content_margin_bottom = 14.0 * s
	panel.add_theme_stylebox_override("panel", margins)
	var v := VBoxContainer.new()
	v.name = "Rows"
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.clip_contents = true
	panel.add_child(v)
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
	var tw := float(panel.get_meta("tracker_width", 264.0))
	var compact: bool = tw < 220.0
	var text_w := tw - 56.0 * clampf(tw / 264.0, 0.65, 1.3)
	var head := label("QUESTS", 12 if compact else 14, INK,
		{"title": true, "weight": 800, "spacing": 3.0,
		"align": HORIZONTAL_ALIGNMENT_CENTER})
	v.add_child(head)
	v.add_child(gold_rule())
	if quests.is_empty():
		var none := label("No active quests — explore.", 14, INK_SOFT,
			{"serif": true, "italic": true, "wrap": true,
			"align": HORIZONTAL_ALIGNMENT_CENTER})
		none.custom_minimum_size.x = text_w
		v.add_child(none)
		panel.custom_minimum_size.y = 128.0
		return
	var est := 58.0
	for i in mini(quests.size(), max_shown):
		var q: Dictionary = quests[i]
		var head_t := ("◆ " if q.get("main", false) else "◇ ") \
			+ str(q.get("title", "Quest"))
		var hl := label(head_t, 13 if compact else 15,
			WAX if q.get("main", false) else INK,
			{"title": true, "weight": 700, "wrap": true,
			"align": HORIZONTAL_ALIGNMENT_CENTER})
		hl.custom_minimum_size.x = text_w
		v.add_child(hl)
		var obj := str(q.get("objective", ""))
		if q.has("progress") and str(q.progress) != "":
			obj += "  (%s)" % q.progress
		var dist := float(q.get("distance_m", -1.0))
		if dist >= 0.0:
			obj += "  ·  %dm" % int(round(dist))
		if q.get("turn_in", false):
			obj += "  ·  ◆ TURN IN"
		var ol := label(obj, 12 if compact else 14, INK_SOFT,
			{"serif": true, "italic": true, "wrap": true,
			"align": HORIZONTAL_ALIGNMENT_CENTER})
		ol.custom_minimum_size.x = text_w
		v.add_child(ol)
		est += 52.0
	if quests.size() > max_shown:
		v.add_child(label("+%d more — [J] quest log"
			% (quests.size() - max_shown), 12, INK_SOFT,
			{"serif": true, "italic": true,
			"align": HORIZONTAL_ALIGNMENT_CENTER}))
		est += 20.0
	panel.custom_minimum_size.y = est


class PartyRow:
	extends Control
	## One party member: small spiked medallion + angled dark plate,
	## name + level, red HP / blue MP bars (batch14, ~190 wide).
	var medallion: Medallion
	var name_label: Label
	var hp_bar: StatBar
	var mp_bar: StatBar

	func _init(member: Dictionary, width: float) -> void:
		var row_h := clampf(width * 0.30, 50.0, 60.0)
		custom_minimum_size = Vector2(width, row_h)
		mouse_filter = MOUSE_FILTER_IGNORE
		var glyph := str(member.get("glyph", ""))
		if glyph == "":
			var nm := str(member.get("name", "?"))
			glyph = nm.substr(0, 1).to_upper() if nm.length() > 0 \
				else "◆"
		medallion = UiKit.make_medallion(glyph,
			int(member.get("level", 1)), row_h)
		medallion.set_hp_arc(float(member.get("hp_frac", 1.0)))
		add_child(medallion)
		var head := str(member.get("name", "?"))
		head += "  ·  Lv%d" % int(member.get("level", 1))
		if float(member.get("distance_m", -1.0)) >= 0.0:
			head += "  ·  %dm" % int(member.distance_m)
		name_label = UiKit.label(head, 14, UiKit.GOLD_BRIGHT,
			{"title": true, "weight": 800, "shadow": true,
			"outline": 4})
		name_label.clip_text = true
		add_child(name_label)
		hp_bar = UiKit.make_stat_bar("hp",
			float(member.get("hp_frac", 1.0)), 100.0, 13.0)
		hp_bar.segments = 8
		hp_bar.custom_minimum_size = Vector2.ZERO
		add_child(hp_bar)
		mp_bar = UiKit.make_stat_bar("mp",
			float(member.get("mp_frac", 1.0)), 100.0, 10.0)
		mp_bar.segments = 8
		mp_bar.custom_minimum_size = Vector2.ZERO
		add_child(mp_bar)
		if member.get("out_of_range", false):
			modulate.a = 0.45
		resized.connect(_layout)
		_layout()

	func _layout() -> void:
		var w := size.x if size.x > 10.0 else custom_minimum_size.x
		var h := size.y if size.y > 10.0 else custom_minimum_size.y
		var med := h * 1.02
		medallion.position = Vector2(0, (h - med) * 0.5)
		medallion.size = Vector2(med, med)
		var tx := med * 0.98
		var tw := w - tx - 8.0
		name_label.position = Vector2(tx, h * 0.04)
		name_label.size = Vector2(tw, h * 0.34)
		var nfs := maxi(11, int(round(h * 0.26)))
		var font := UiKit.title_font(800)
		while nfs > 10 and font.get_string_size(name_label.text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > tw:
			nfs -= 1
		name_label.add_theme_font_size_override("font_size", nfs)
		hp_bar.position = Vector2(tx, h * 0.40)
		hp_bar.size = Vector2(tw, h * 0.24)
		mp_bar.position = Vector2(tx, h * 0.68)
		mp_bar.size = Vector2(tw, h * 0.19)
		queue_redraw()

	func _draw() -> void:
		if size.x < 10.0 or size.y < 10.0:
			return
		var plate := Rect2(size.y * 0.42, size.y * 0.05,
			size.x - size.y * 0.46, size.y * 0.90)
		draw_texture_rect(UiKit._plate_texture(),
			Rect2(plate.position + Vector2(0, 2), plate.size), false,
			Color(0, 0, 0, 0.45))
		draw_texture_rect(UiKit._plate_texture(), plate, false)


## Party frames (batch14): medallion + plate per member, no box.
## members: [{name, level, hp_frac, mp_frac, distance_m,
##            out_of_range, glyph}]
static func make_party_frames(members: Array,
		width := 252.0) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	panel.custom_minimum_size.x = width
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	for m in members:
		v.add_child(PartyRow.new(m, width))
	return panel


class ChatPanel:
	extends PanelContainer
	## Dark wood/parchment chat panel (batch14 fix for the plain
	## translucent box): baked wood+bronze texture, channel tab
	## ribbon plaques, readable RichText area, carved input plaque.
	## Background alpha fades when idle (set_chat_active) while the
	## text stays readable.
	var bg_alpha := 1.0
	var holder: Control
	var tabs_box: HBoxContainer
	var rich: RichTextLabel
	var input: LineEdit

	func _init(width := 424.0, height := 150.0) -> void:
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		custom_minimum_size = Vector2(width, height)
		holder = Control.new()
		holder.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(holder)
		resized.connect(_layout)

	func _ready() -> void:
		# Second pass once theme overrides settle: the size setter
		# clamps to the stale combined minimum on the first pass,
		# inflating tabs/input past their allocated heights.
		call_deferred("_layout")

	func _layout() -> void:
		var w := size.x if size.x > 10.0 else custom_minimum_size.x
		var h := size.y if size.y > 10.0 else custom_minimum_size.y
		# Font line-height is the real min-height floor: shrink tab /
		# input / rich fonts at small heights so 340x118 fits with
		# zero overlap (tabs 24 + rich ~46 + input 26 + pads = 118).
		var small := h < 130.0
		var tab_h := 24.0 if small else 26.0
		var in_h := 26.0 if small else 30.0
		if tabs_box:
			# Overrides first: size setter clamps to the combined
			# minimum at call time (stale font => inflated height).
			for tb in tabs_box.get_children():
				(tb as Control).custom_minimum_size.y = tab_h
				(tb as Button).add_theme_font_size_override(
					"font_size", 11 if small else 13)
			tabs_box.position = Vector2(14, 7)
			tabs_box.size = Vector2(w - 28, tab_h)
		if rich:
			rich.add_theme_font_size_override("normal_font_size",
				12 if small else 14)
			rich.add_theme_font_size_override("bold_font_size",
				12 if small else 14)
			rich.position = Vector2(16, 10 + tab_h)
			rich.size = Vector2(w - 32,
				maxf(18.0, h - tab_h - in_h - 22.0))
		if input:
			input.add_theme_font_size_override("font_size",
				12 if small else 14)
			input.custom_minimum_size.y = in_h
			input.position = Vector2(14, h - in_h - 9)
			input.size = Vector2(w - 28, in_h)
		queue_redraw()

	func _draw() -> void:
		if size.x < 10.0 or size.y < 10.0:
			return
		var tex := UiKit._chat_texture()
		var m := 22.0
		# 9-slice blit of the baked chat material.
		var srcs := [0.0, m, tex.get_width() - m, float(tex.get_width())]
		var dsts := [0.0, m, size.x - m, size.x]
		var srcy := [0.0, m, tex.get_height() - m,
			float(tex.get_height())]
		var dsty := [0.0, m, size.y - m, size.y]
		var tint := Color(1, 1, 1, bg_alpha)
		for yi in 3:
			for xi in 3:
				draw_texture_rect_region(tex,
					Rect2(dsts[xi], dsty[yi],
						dsts[xi + 1] - dsts[xi],
						dsty[yi + 1] - dsty[yi]),
					Rect2(srcs[xi], srcy[yi],
						srcs[xi + 1] - srcs[xi],
						srcy[yi + 1] - srcy[yi]), tint)


## Chat panel. Metas: "label" RichTextLabel (visible text area),
## "lines" VBoxContainer (compat line store), "input" LineEdit,
## "tabs" Array[Button], "active" bool.
static func make_chat_panel(width := 424.0,
		height := 150.0) -> PanelContainer:
	var panel := ChatPanel.new(width, height)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 5)
	panel.holder.add_child(tabs)
	panel.tabs_box = tabs
	var tab_btns: Array = []
	var group := ButtonGroup.new()
	var tab_names := ["All", "Party", "Guild", "System"]
	for i in tab_names.size():
		var tb := button(tab_names[i], Vector2(72, 22), i == 0, 13)
		for state in ["normal", "hover", "pressed", "disabled",
				"focus"]:
			var tsb := tb.get_theme_stylebox(state)
			tsb.content_margin_top = 1.0
			tsb.content_margin_bottom = 1.0
			tsb.content_margin_left = 8.0
			tsb.content_margin_right = 8.0
		tb.toggle_mode = true
		tb.button_group = group
		tb.button_pressed = i == 0
		tb.focus_mode = Control.FOCUS_NONE
		tabs.add_child(tb)
		tab_btns.append(tb)
	var rich := RichTextLabel.new()
	rich.name = "Label"
	rich.bbcode_enabled = true
	rich.scroll_active = false
	rich.scroll_following = true
	rich.selection_enabled = false
	rich.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rich.add_theme_font_override("normal_font", body_font())
	rich.add_theme_font_override("bold_font", body_font(true))
	rich.add_theme_font_size_override("normal_font_size", 14)
	rich.add_theme_font_size_override("bold_font_size", 14)
	rich.add_theme_color_override("default_color", TEXT)
	rich.add_theme_color_override("font_shadow_color",
		Color(0, 0, 0, 0.8))
	rich.add_theme_constant_override("shadow_offset_x", 1)
	rich.add_theme_constant_override("shadow_offset_y", 1)
	rich.add_theme_constant_override("line_separation", 2)
	panel.holder.add_child(rich)
	panel.rich = rich
	# Compat line store (hidden; the RichTextLabel is what shows).
	var lines := VBoxContainer.new()
	lines.name = "Lines"
	lines.visible = false
	panel.holder.add_child(lines)
	var input := LineEdit.new()
	input.name = "Input"
	input.placeholder_text = "Press Enter to chat…"
	style_line_edit(input, 14)
	var carved := plaque_style("normal", false)
	carved.content_margin_left = 14.0
	carved.content_margin_right = 12.0
	carved.content_margin_top = 2.0
	carved.content_margin_bottom = 2.0
	input.add_theme_stylebox_override("normal", carved)
	var carved_f := plaque_style("focus", false)
	carved_f.content_margin_left = 14.0
	carved_f.content_margin_right = 12.0
	carved_f.content_margin_top = 2.0
	carved_f.content_margin_bottom = 2.0
	input.add_theme_stylebox_override("focus", carved_f)
	panel.holder.add_child(input)
	panel.input = input
	panel.set_meta("label", rich)
	panel.set_meta("lines", lines)
	panel.set_meta("input", input)
	panel.set_meta("tabs", tab_btns)
	panel.set_meta("active", true)
	panel.set_meta("_chat_entries", [])
	panel._layout()
	return panel


static func add_chat_line(panel: PanelContainer, text: String,
		color := TEXT, max_lines := 5) -> void:
	var lines := panel.get_meta("lines", null) as VBoxContainer
	var rich := panel.get_meta("label", null) as RichTextLabel
	if lines == null and rich == null:
		return
	if lines:
		var l := label(text, 14, color, {"shadow": true, "outline": 3})
		l.clip_text = true
		lines.add_child(l)
		while lines.get_child_count() > max_lines:
			var old := lines.get_child(0)
			lines.remove_child(old)
			old.free()
	if rich:
		var entries: Array = panel.get_meta("_chat_entries", [])
		entries.append([text, color])
		while entries.size() > max_lines:
			entries.pop_front()
		panel.set_meta("_chat_entries", entries)
		var bb := ""
		for e in entries:
			var esc := str(e[0]).replace("[", "[lb]")
			bb += "[color=#%s]%s[/color]\n" \
				% [(e[1] as Color).to_html(false), esc]
		rich.text = bb.strip_edges()


## Idle fade: background drops to ~0.45 alpha and the input hides,
## while chat text stays readable. Active restores full opacity.
static func set_chat_active(panel: PanelContainer,
		active: bool) -> void:
	panel.set_meta("active", active)
	if panel is ChatPanel:
		(panel as ChatPanel).bg_alpha = 1.0 if active else 0.86  # 0.45 washed white over bright ground
		panel.queue_redraw()
	else:
		panel.modulate.a = 1.0 if active else 0.92
	var input := panel.get_meta("input", null) as LineEdit
	if input:
		input.visible = active
	var rich := panel.get_meta("label", null) as RichTextLabel
	if rich:
		rich.modulate.a = 1.0
	var tabs: Array = panel.get_meta("tabs", [])
	for tb in tabs:
		(tb as Button).modulate.a = 1.0 if active else 0.82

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


## Colourblind-safe rarity icon (item 87): distinct SHAPE per tier
## (circle/triangle/diamond/pentagon/star/hexagon/shield) + pip count
## under it, dark outline so it reads on parchment and leather alike.
## Colour is the third channel, never the only one.
class RarityIcon:
	extends Control
	var rarity := "common"
	var colorblind_mode := "off"
	var show_pips := true

	func _init(p_rarity := "common", px := 22.0, mode := "off") -> void:
		rarity = str(p_rarity)
		colorblind_mode = mode
		custom_minimum_size = Vector2(px, px + 7.0)
		mouse_filter = MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func set_rarity(p_rarity: String, mode := "") -> void:
		rarity = p_rarity
		if mode != "":
			colorblind_mode = mode
		queue_redraw()

	func _poly(c: Vector2, r: float, sides: int, rot := -PI / 2.0) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in sides:
			var a := rot + TAU * float(i) / float(sides)
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		return pts

	func _draw() -> void:
		var shape := UiKit.AccessibilityRef.rarity_shape(rarity)
		var col: Color = UiKit.AccessibilityRef.rarity_color(
				rarity, colorblind_mode)
		var ink := Color(0.08, 0.06, 0.04)
		var c := Vector2(size.x * 0.5, (size.y - 7.0) * 0.5)
		var r := minf(size.x, size.y - 7.0) * 0.44
		if r <= 1.0:
			return
		var pts := PackedVector2Array()
		match shape:
			"circle":
				draw_circle(c, r, ink)
				draw_circle(c, r * 0.78, col)
			"triangle":
				pts = _poly(c, r, 3)
			"diamond":
				pts = PackedVector2Array([c + Vector2(0, -r),
					c + Vector2(r * 0.72, 0), c + Vector2(0, r),
					c + Vector2(-r * 0.72, 0)])
			"pentagon":
				pts = _poly(c, r, 5)
			"hexagon":
				pts = _poly(c, r, 6, 0.0)
			"star":
				for i in 10:
					var a := -PI / 2.0 + TAU * float(i) / 10.0
					var rr := r if i % 2 == 0 else r * 0.48
					pts.append(c + Vector2(cos(a), sin(a)) * rr)
			"shield":
				pts = PackedVector2Array([c + Vector2(-r * 0.8, -r * 0.8),
					c + Vector2(r * 0.8, -r * 0.8),
					c + Vector2(r * 0.8, r * 0.1), c + Vector2(0, r),
					c + Vector2(-r * 0.8, r * 0.1)])
		if not pts.is_empty():
			draw_colored_polygon(pts, ink)
			var inner := PackedVector2Array()
			for q in pts:
				inner.append(c + (q - c) * 0.74)
			draw_colored_polygon(inner, col)
		if show_pips:
			var pips: int = UiKit.AccessibilityRef.rarity_pips(rarity)
			var gap := 5.0
			var x0 := c.x - gap * float(pips - 1) * 0.5
			for i in pips:
				draw_circle(Vector2(x0 + gap * i, size.y - 3.5), 1.9, ink)
				draw_circle(Vector2(x0 + gap * i, size.y - 3.5), 1.3, col)


static func make_rarity_icon(rarity, px := 22.0,
		colorblind_mode := "off") -> RarityIcon:
	return RarityIcon.new(AccessibilityRef.rarity_key(rarity), px,
			colorblind_mode)


## Legend row teaching the shape/pip code (settings + inventory help).
static func make_rarity_legend(colorblind_mode := "off") -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	for key in AccessibilityRef.RARITY_ORDER:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 1)
		var icon := make_rarity_icon(key, 24.0, colorblind_mode)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cell.add_child(icon)
		var name_l := label(str(key).capitalize(), 11, TEXT_DIM,
				{"align": HORIZONTAL_ALIGNMENT_CENTER})
		cell.add_child(name_l)
		h.add_child(cell)
	return h


## item: {name, rarity, type, stats:{k:v}|[String], flavour, value,
##        compare:{k:delta}, count, icon_text}
static func tooltip_text(item: Dictionary) -> String:
	var lines := [str(item.get("name", "Item")),
		"%s %s" % [AccessibilityRef.rarity_text(
			item.get("rarity", "common")),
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
	if bool(item.get("rarity_icons", true)):
		var sub_row := HBoxContainer.new()
		sub_row.add_theme_constant_override("separation", 7)
		sub_row.add_child(make_rarity_icon(item.get("rarity", "common"),
				20.0, str(item.get("colorblind_mode", "off"))))
		var sub_l := label(sub, 14, INK_SOFT, {"bold": true})
		sub_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sub_row.add_child(sub_l)
		v.add_child(sub_row)
	else:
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
	if bool(item.get("rarity_icons", true)):
		var icon := make_rarity_icon(item.get("rarity", "common"), 17.0,
				str(item.get("colorblind_mode", "off")))
		icon.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		icon.offset_left = 3.0
		icon.offset_top = -27.0
		icon.offset_right = 20.0
		icon.offset_bottom = -3.0
		b.add_child(icon)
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


class BossPanel:
	extends PanelContainer
	## Angled dark plate behind the boss name/bar (batch14 language).
	func _init() -> void:
		var margins := StyleBoxEmpty.new()
		margins.content_margin_left = 26.0
		margins.content_margin_right = 26.0
		margins.content_margin_top = 12.0
		margins.content_margin_bottom = 10.0
		add_theme_stylebox_override("panel", margins)
		mouse_filter = MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		if size.x < 10.0 or size.y < 10.0:
			return
		draw_texture_rect(UiKit._plate_texture(),
			Rect2(0, 3, size.x, size.y), false, Color(0, 0, 0, 0.45))
		draw_texture_rect(UiKit._plate_texture(),
			Rect2(0, 0, size.x, size.y), false)


## Boss bar (batch14): skull medallions, gold serif name, thick
## segmented crimson bar, gem phase pips on the angled dark plate.
static func make_boss_bar(boss_name: String, phases := 1,
		width := 560.0) -> PanelContainer:
	var panel := BossPanel.new()
	panel.custom_minimum_size = Vector2(width, 88.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	var skull_l := make_medallion("☠", 1, 30.0)
	skull_l.show_level = false
	head.add_child(skull_l)
	var name_l := title_label(boss_name,
		14 if width < 500.0 else 21, Color(1.0, 0.84, 0.64),
		1.0 if width < 500.0 else 2.0)
	name_l.clip_text = true
	# clip_text zeroes a Label's min width in an HBox; reserve room.
	name_l.custom_minimum_size.x = maxf(120.0, width - 150.0)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.name = "BossName"
	name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(name_l)
	var skull_r := make_medallion("☠", 1, 30.0)
	skull_r.show_level = false
	head.add_child(skull_r)
	var bar := make_stat_bar("boss", 1.0, width - 52.0,
		17.0 if width < 500.0 else 20.0)
	bar.name = "Bar"
	bar.segments = 12
	bar.custom_minimum_size.x = 0.0
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(bar)
	var pips := HBoxContainer.new()
	pips.name = "Pips"
	pips.alignment = BoxContainer.ALIGNMENT_CENTER
	pips.add_theme_constant_override("separation", 7)
	for i in maxi(1, phases):
		pips.add_child(GemPip.new(15.0))
	v.add_child(pips)
	panel.set_meta("phases", maxi(1, phases))
	return panel


static func set_boss_bar(panel: PanelContainer, frac: float,
		phase := 1, enraged := false) -> void:
	var bar := panel.find_child("Bar", true, false) as StatBar
	if bar:
		bar.set_frac(frac, frac)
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
## master/music/sfx/ambient 0..1 · language display name · ui_scale · quality
## "auto|low|medium|high" · resolution "1280x720"... · fullscreen bool ·
## invert_y bool · subtitles bool · colorblind_markers bool ·
## mouse_sens 0.5..2.0 · bindings {action_id: "W", ...}
## Lane N3: text_scale 0.8..1.5 · camera_shake 0..1 · reduce_motion ·
## subtitle_scale 0.8..1.6 · subtitle_background · high_contrast_text ·
## colorblind_mode "Off|Deuteranopia|Protanopia|Tritanopia" ·
## rarity_icons bool. Defaults match Accessibility.DEFAULTS; feed
## Accessibility.to_dict() merged with audio volumes as `values`.
## Emits value_changed(id, value); action ids: back apply reset
## rebind_<action_id> (coordinator captures next key, then rebuilds).
## ---- Settings concept style (dark navy + thin gold, 21 Dec) -------------
const NAVY := Color(0.016, 0.045, 0.09, 0.97)
const NAVY_SOFT := Color(0.03, 0.07, 0.13, 0.88)
const NAVY_ROW := Color(0.05, 0.10, 0.18, 0.55)
const SET_GOLD := Color(0.83, 0.65, 0.36)
const SET_GOLD_B := Color(1.0, 0.86, 0.55)
const SET_TEXT := Color(0.94, 0.90, 0.80)
const SET_DIM := Color(0.62, 0.70, 0.84)

static func _navy_style(bg: Color, border: Color, radius := 6,
		bw := 1, pad_h := 14.0, pad_v := 8.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 2)
	return s

static func _diamond_tex(bright: bool) -> Texture2D:
	var key := "set_diamond_b" if bright else "set_diamond"
	if _tex_cache.has(key):
		return _tex_cache[key]
	var S := 28
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var c := Vector2(S * 0.5, S * 0.5)
	for y in S:
		for x in S:
			var d := absf(x - c.x) + absf(y - c.y)
			if d < 12.0:
				var col := Color(0.10, 0.07, 0.03)
				if d > 9.5:
					col = SET_GOLD_B if bright else SET_GOLD
				elif d > 7.5:
					col = Color(0.45, 0.32, 0.14)
				img.set_pixel(x, y, col)
			if Vector2(x, y).distance_to(c) < 2.2:
				img.set_pixel(x, y, SET_GOLD_B)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

class SetOrnament:
	extends Control
	var mode := "crest"  # crest | corners | dev | audio | display
	func _init(p_mode := "crest") -> void:
		mode = p_mode
		mouse_filter = MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _dia(c: Vector2, r: float, col: Color, fill := false) -> void:
		var pts := PackedVector2Array([c + Vector2(0, -r),
			c + Vector2(r * 0.72, 0), c + Vector2(0, r),
			c + Vector2(-r * 0.72, 0)])
		if fill:
			draw_colored_polygon(pts, col)
		for i in 4:
			draw_line(pts[i], pts[(i + 1) % 4], col, 1.6, true)
	func _draw() -> void:
		var g := UiKit.SET_GOLD
		var gb := UiKit.SET_GOLD_B
		if mode == "corners":
			var r := Rect2(Vector2.ZERO, size).grow(-5)
			draw_rect(r, Color(g, 0.85), false, 1.4)
			draw_rect(r.grow(-4), Color(g, 0.35), false, 1.0)
			var cs := [r.position, Vector2(r.end.x, r.position.y),
				Vector2(r.position.x, r.end.y), r.end]
			var ds := [Vector2(1, 1), Vector2(-1, 1),
				Vector2(1, -1), Vector2(-1, -1)]
			for i in 4:
				var c: Vector2 = cs[i]
				var d: Vector2 = ds[i]
				# Corner flourish: double L + arc + diamond.
				draw_line(c, c + Vector2(d.x * 46, 0), gb, 2.0, true)
				draw_line(c, c + Vector2(0, d.y * 46), gb, 2.0, true)
				draw_line(c + Vector2(d.x * 7, d.y * 7),
					c + Vector2(d.x * 34, d.y * 7), Color(g, 0.7), 1.2, true)
				draw_line(c + Vector2(d.x * 7, d.y * 7),
					c + Vector2(d.x * 7, d.y * 34), Color(g, 0.7), 1.2, true)
				draw_arc(c + Vector2(d.x * 16, d.y * 16), 10.0,
					0, TAU, 24, Color(g, 0.75), 1.3, true)
				_dia(c + Vector2(d.x * 52, d.y * 3), 5.0, gb, true)
				_dia(c + Vector2(d.x * 3, d.y * 52), 5.0, gb, true)
			_dia(Vector2(size.x * 0.5, 5), 6.0, gb, true)
			_dia(Vector2(size.x * 0.5, size.y - 5), 6.0, gb, true)
			return
		if mode == "crest":
			var c := Vector2(size.x * 0.5, size.y * 0.52)
			# Wing flourishes either side of a shield diamond.
			for sgn in [-1.0, 1.0]:
				var pts := PackedVector2Array()
				for i in 17:
					var t := float(i) / 16.0
					pts.append(c + Vector2(sgn * (16.0 + t * 86.0),
						6.0 - sin(t * PI) * 13.0 + t * 7.0))
				draw_polyline(pts, g, 1.8, true)
				var pts2 := PackedVector2Array()
				for i in 17:
					var t := float(i) / 16.0
					pts2.append(c + Vector2(sgn * (16.0 + t * 64.0),
						12.0 - sin(t * PI) * 8.0 + t * 5.0))
				draw_polyline(pts2, Color(g, 0.6), 1.2, true)
				_dia(c + Vector2(sgn * 108, 13), 4.5, gb, true)
			_dia(c, 17.0, gb)
			_dia(c, 10.0, g)
			draw_circle(c, 3.0, gb)
			draw_line(c + Vector2(0, -24), c + Vector2(0, -17), gb, 2.0)
			_dia(c + Vector2(0, -27), 4.0, gb, true)
			return
		# Section icons in a diamond frame.
		var c2 := size * 0.5
		var r2 := minf(size.x, size.y) * 0.46
		_dia(c2, r2, g)
		_dia(c2, r2 * 0.82, Color(g, 0.45))
		if mode == "dev":
			draw_string(UiKit.title_font(700),
				Vector2(0, c2.y + 7), "</>",
				HORIZONTAL_ALIGNMENT_CENTER, size.x, 19, gb)
		elif mode == "audio":
			# Speaker + sound arcs.
			draw_colored_polygon(PackedVector2Array([
				c2 + Vector2(-11, -4), c2 + Vector2(-5, -4),
				c2 + Vector2(2, -10), c2 + Vector2(2, 10),
				c2 + Vector2(-5, 4), c2 + Vector2(-11, 4)]), gb)
			draw_arc(c2 + Vector2(3, 0), 7.0, -0.9, 0.9, 16, gb, 2.0, true)
			draw_arc(c2 + Vector2(3, 0), 12.0, -0.9, 0.9, 20, g, 1.8, true)
		elif mode == "display":
			draw_rect(Rect2(c2 + Vector2(-12, -9), Vector2(24, 17)),
				gb, false, 2.0)
			draw_line(c2 + Vector2(0, 8), c2 + Vector2(0, 13), gb, 2.0)
			draw_line(c2 + Vector2(-7, 13), c2 + Vector2(7, 13), gb, 2.0)
		else:  # access: person-ish diamond + dot
			draw_circle(c2 + Vector2(0, -7), 4.5, gb)
			draw_arc(c2 + Vector2(0, 12), 10.0, PI * 1.15, PI * 1.85,
				20, gb, 2.4, true)

static func make_settings_screen(values := {}, callbacks := {}) -> Screen:
	var s := _screen(callbacks, 0.16)  # backdrop/world stays visible
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(920, 686)
	panel.add_theme_stylebox_override("panel",
		_navy_style(NAVY, Color(SET_GOLD, 0.9), 8, 1, 36, 14))
	center.add_child(panel)
	var corners := SetOrnament.new("corners")
	corners.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(corners)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	panel.add_child(v)
	s.resized.connect(func() -> void:
		if s.size.x > 100.0:
			panel.custom_minimum_size = Vector2(
				minf(920.0, s.size.x - 28.0),
				minf(686.0, s.size.y - 14.0)))
	# Crest + title + engraved rule (concept header).
	var crest := SetOrnament.new("crest")
	crest.custom_minimum_size = Vector2(280, 28)
	crest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(crest)
	v.add_child(title_label("Settings", 34, SET_GOLD_B, 7.0))
	var rule := gold_rule(540)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(rule)

	var emit_val := func(id: String, val: Variant) -> void:
		s.value_changed.emit(id, val)
		var cb = callbacks.get(id, null)
		if cb is Callable and cb.is_valid():
			cb.call(val)

	var make_pill := func(id: String, dflt: bool) -> Button:
		var b := Button.new()
		b.toggle_mode = true
		b.button_pressed = bool(values.get(id, dflt))
		b.custom_minimum_size = Vector2(96, 34)
		b.add_theme_font_override("font", title_font(700, 1.5))
		b.add_theme_font_size_override("font_size", 14)
		var paint := func() -> void:
			var on := b.button_pressed
			b.text = "ON  ●" if on else "○  OFF"
			b.add_theme_color_override("font_color",
				Color(0.12, 0.08, 0.02) if on else SET_TEXT)
			b.add_theme_color_override("font_hover_color",
				Color(0.12, 0.08, 0.02) if on else SET_GOLD_B)
			b.add_theme_color_override("font_pressed_color",
				Color(0.12, 0.08, 0.02))
			var bg := Color(0.85, 0.66, 0.36, 0.98) if on \
				else Color(0.05, 0.09, 0.16, 0.95)
			for st in ["normal", "hover", "pressed", "focus"]:
				var bd := SET_GOLD_B if st in ["hover", "focus"] \
					else Color(SET_GOLD, 0.85)
				b.add_theme_stylebox_override(st,
					_navy_style(bg, bd, 17, 1, 12, 4))
		paint.call()
		b.toggled.connect(func(on: bool) -> void:
			if ui_sound_hook.is_valid():
				ui_sound_hook.call("toggle_on" if on else "toggle_off", 1.0)
			paint.call()
			emit_val.call(id, on))
		b.mouse_entered.connect(func() -> void:
			if ui_sound_hook.is_valid():
				ui_sound_hook.call("hover", 1.0))
		return b

	var row_panel := func() -> PanelContainer:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", _navy_style(
			Color(0, 0, 0, 0), Color(0, 0, 0, 0), 6, 1, 10, 3))
		p.mouse_entered.connect(func() -> void:
			p.add_theme_stylebox_override("panel", _navy_style(
				NAVY_ROW, Color(SET_GOLD, 0.45), 6, 1, 10, 3)))
		p.mouse_exited.connect(func() -> void:
			p.add_theme_stylebox_override("panel", _navy_style(
				Color(0, 0, 0, 0), Color(0, 0, 0, 0), 6, 1, 10, 3)))
		return p

	var row_label := func(text: String, w: float) -> Label:
		var l := label(text, 16, SET_TEXT, {"serif": true})
		l.custom_minimum_size.x = w
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return l

	# Dev Mode banner (concept top row).
	var dev_panel := PanelContainer.new()
	dev_panel.add_theme_stylebox_override("panel", _navy_style(
		NAVY_SOFT, Color(SET_GOLD, 0.55), 8, 1, 18, 10))
	v.add_child(dev_panel)
	var dev_h := HBoxContainer.new()
	dev_h.add_theme_constant_override("separation", 16)
	dev_panel.add_child(dev_h)
	var dev_icon := SetOrnament.new("dev")
	dev_icon.custom_minimum_size = Vector2(48, 48)
	dev_h.add_child(dev_icon)
	var dev_text := VBoxContainer.new()
	dev_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dev_text.alignment = BoxContainer.ALIGNMENT_CENTER
	dev_text.add_theme_constant_override("separation", 2)
	dev_text.add_child(label("Dev Mode", 23, Color(0.97, 0.90, 0.74),
		{"serif": true}))
	dev_text.add_child(label(
		"Creative mode — fly, invincible, F8 panel. "
		+ "Enable developer tools and debug overlays.",
		14, SET_DIM, {"serif": true}))
	dev_h.add_child(dev_text)
	var dev_pill: Button = make_pill.call("dev_creative", false)
	dev_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dev_h.add_child(dev_pill)

	# Scrolling body: Audio | Display columns, then accessibility.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 240
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	scroll.add_child(body)

	var cols_panel := PanelContainer.new()
	cols_panel.add_theme_stylebox_override("panel", _navy_style(
		Color(0.02, 0.05, 0.10, 0.72), Color(SET_GOLD, 0.45),
		8, 1, 20, 14))
	body.add_child(cols_panel)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	cols_panel.add_child(cols)
	var audio_col := VBoxContainer.new()
	audio_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	audio_col.add_theme_constant_override("separation", 5)
	cols.add_child(audio_col)
	var vsep := VSeparator.new()
	vsep.add_theme_stylebox_override("separator", _navy_style(
		Color(SET_GOLD, 0.35), Color(0, 0, 0, 0), 0, 0, 0, 0))
	cols.add_child(vsep)
	var disp_col := VBoxContainer.new()
	disp_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	disp_col.add_theme_constant_override("separation", 5)
	cols.add_child(disp_col)

	var section_head := func(col: VBoxContainer, icon: String,
			text: String) -> void:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var ic := SetOrnament.new(icon)
		ic.custom_minimum_size = Vector2(36, 36)
		h.add_child(ic)
		var t := label(text, 25, Color(0.97, 0.90, 0.74),
			{"serif": true})
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(t)
		col.add_child(h)
		col.add_child(gold_rule())

	var add_slider := func(col: VBoxContainer, id: String, text: String,
			lo: float, hi: float, step: float, fmt: String,
			dflt := -999.0, scale := 1.0, label_w := 118.0) -> void:
		var p: PanelContainer = row_panel.call()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		p.add_child(h)
		h.add_child(row_label.call(text, label_w))
		var slider := HSlider.new()
		slider.min_value = lo
		slider.max_value = hi
		slider.step = step
		slider.value = float(values.get(id,
				dflt if dflt > -900.0 else (lo + hi) * 0.5))
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size.y = 26
		var track := _navy_style(Color(0.04, 0.06, 0.10, 0.95),
			Color(SET_GOLD, 0.5), 3, 1, 0, 2)
		var filled := _navy_style(Color(0.78, 0.58, 0.28, 0.98),
			Color(SET_GOLD_B, 0.8), 3, 1, 0, 2)
		slider.add_theme_stylebox_override("slider", track)
		slider.add_theme_stylebox_override("grabber_area", filled)
		slider.add_theme_stylebox_override("grabber_area_highlight",
			_navy_style(Color(0.95, 0.74, 0.38, 1.0), SET_GOLD_B,
				3, 1, 0, 2))
		slider.add_theme_icon_override("grabber", _diamond_tex(false))
		slider.add_theme_icon_override("grabber_highlight",
			_diamond_tex(true))
		h.add_child(slider)
		var val_panel := PanelContainer.new()
		val_panel.add_theme_stylebox_override("panel", _navy_style(
			Color(0.03, 0.06, 0.12, 0.95), Color(SET_GOLD, 0.6),
			5, 1, 8, 4))
		var val_l := label(fmt % (slider.value * scale), 15,
			Color(0.97, 0.90, 0.74),
			{"serif": true, "align": HORIZONTAL_ALIGNMENT_CENTER})
		val_l.custom_minimum_size.x = 38
		val_panel.add_child(val_l)
		h.add_child(val_panel)
		slider.value_changed.connect(func(val: float) -> void:
			if ui_sound_hook.is_valid():
				ui_sound_hook.call("slider", 0.8 + val * 0.5)
			val_l.text = fmt % (val * scale)
			emit_val.call(id, val))
		col.add_child(p)

	var add_toggle := func(col: VBoxContainer, id: String, text: String,
			dflt := false, label_w := 0.0) -> void:
		var p: PanelContainer = row_panel.call()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		p.add_child(h)
		var l: Label = row_label.call(text, label_w)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(make_pill.call(id, dflt))
		col.add_child(p)

	var add_choice := func(col: VBoxContainer, id: String, text: String,
			options: Array, label_w := 128.0) -> void:
		var p: PanelContainer = row_panel.call()
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		p.add_child(h)
		h.add_child(row_label.call(text, label_w))
		var opt := OptionButton.new()
		opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		opt.custom_minimum_size.y = 31
		opt.add_theme_font_override("font", serif_font())
		opt.add_theme_font_size_override("font_size", 16)
		opt.add_theme_color_override("font_color", SET_TEXT)
		opt.add_theme_color_override("font_hover_color", SET_GOLD_B)
		opt.add_theme_color_override("font_pressed_color", SET_GOLD_B)
		opt.add_theme_color_override("font_focus_color", SET_GOLD_B)
		for st in ["normal", "hover", "pressed", "focus"]:
			var bd := SET_GOLD_B if st in ["hover", "focus"] \
				else Color(SET_GOLD, 0.6)
			var bg := Color(0.06, 0.11, 0.20, 0.97) if st == "hover" \
				else Color(0.03, 0.06, 0.12, 0.97)
			opt.add_theme_stylebox_override(st,
				_navy_style(bg, bd, 5, 1, 12, 5))
		for o in options:
			opt.add_item(str(o))
		var cur := str(values.get(id, options[0]))
		for i in options.size():
			if str(options[i]).to_lower() == cur.to_lower():
				opt.selected = i
		var pop := opt.get_popup()
		pop.add_theme_font_override("font", serif_font())
		pop.add_theme_font_size_override("font_size", 16)
		pop.add_theme_color_override("font_color", SET_TEXT)
		pop.add_theme_color_override("font_hover_color", SET_GOLD_B)
		pop.add_theme_stylebox_override("panel", _navy_style(
			Color(0.02, 0.05, 0.10, 0.98), Color(SET_GOLD, 0.7),
			6, 1, 6, 6))
		pop.add_theme_stylebox_override("hover", _navy_style(
			Color(0.10, 0.16, 0.28, 0.98), Color(SET_GOLD, 0.5),
			4, 1, 8, 4))
		opt.item_selected.connect(func(i: int) -> void:
			if ui_sound_hook.is_valid():
				ui_sound_hook.call("click", 1.0)
			emit_val.call(id, str(options[i])))
		opt.mouse_entered.connect(func() -> void:
			if ui_sound_hook.is_valid():
				ui_sound_hook.call("hover", 1.0))
		h.add_child(opt)
		col.add_child(p)

	section_head.call(audio_col, "audio", "Audio")
	add_slider.call(audio_col, "master", "Master Volume",
		0.0, 1.0, 0.01, "%d", 0.9, 100.0)
	add_slider.call(audio_col, "music", "Music",
		0.0, 1.0, 0.01, "%d", 0.8, 100.0)
	add_slider.call(audio_col, "sfx", "Sound Effects",
		0.0, 1.0, 0.01, "%d", 0.9, 100.0)
	add_slider.call(audio_col, "ambient", "Ambience",
		0.0, 1.0, 0.01, "%d", 0.8, 100.0)
	add_slider.call(audio_col, "ui", "Interface",
		0.0, 1.0, 0.01, "%d", 0.8, 100.0)
	add_choice.call(audio_col, "audio_preset", "Audio Preset",
		["Balanced", "Music Focus", "Quiet Night", "Combat"], 118.0)

	section_head.call(disp_col, "display", "Display")
	add_choice.call(disp_col, "resolution", "Resolution",
		["1280x720", "1600x900", "1920x1080", "2560x1440"])
	add_toggle.call(disp_col, "fullscreen", "Fullscreen")
	add_choice.call(disp_col, "quality", "Graphics Quality",
		["Auto", "Low", "Medium", "High"])
	add_choice.call(disp_col, "language", "Language",
		["English", "Hindi — हिन्दी", "Japanese — 日本語",
		"Spanish — Español", "German — Deutsch"])
	add_slider.call(disp_col, "render_chunks", "Render Distance",
		2.0, 5.0, 1.0, "%.0f", 3.0, 1.0, 128.0)
	add_slider.call(disp_col, "sim_distance", "Simulation (m)",
		35.0, 140.0, 5.0, "%.0f", 75.0, 1.0, 128.0)
	add_choice.call(disp_col, "leaves", "Leaves", ["Fancy", "Fast"])
	add_slider.call(disp_col, "particle_density", "Particles",
		0.0, 1.0, 0.1, "%d", 1.0, 100.0, 128.0)

	# Accessibility & controls (scrolls below, same navy/gold styling).
	var acc_panel := PanelContainer.new()
	acc_panel.add_theme_stylebox_override("panel", _navy_style(
		Color(0.02, 0.05, 0.10, 0.72), Color(SET_GOLD, 0.45),
		8, 1, 20, 14))
	body.add_child(acc_panel)
	var acc := VBoxContainer.new()
	acc.add_theme_constant_override("separation", 5)
	acc_panel.add_child(acc)
	section_head.call(acc, "access", "Accessibility & Controls")
	var acc_slider := func(id: String, text: String, lo: float, hi: float,
			step: float, fmt: String, dflt: float) -> void:
		add_slider.call(acc, id, text, lo, hi, step, fmt, dflt,
			1.0, 300.0)
	acc_slider.call("ui_scale", "UI scale", 0.8, 1.4, 0.05, "%0.2f×", 1.0)
	acc_slider.call("text_scale", "Text scale", 0.8, 1.5, 0.05,
		"%0.2f×", 1.0)
	acc_slider.call("camera_shake", "Camera shake", 0.0, 1.0, 0.05,
		"%0.2f", 1.0)
	add_toggle.call(acc, "reduce_motion",
		"Reduce motion (caps shake/flash)", false, 300.0)
	acc_slider.call("mouse_sens", "Mouse sensitivity", 0.5, 2.0, 0.05,
		"%0.2f×", 1.0)
	add_toggle.call(acc, "invert_y", "Invert mouse Y", false, 300.0)
	add_toggle.call(acc, "subtitles", "Subtitles & sound captions",
		true, 300.0)
	acc_slider.call("subtitle_scale", "Subtitle size", 0.8, 1.6, 0.05,
		"%0.2f×", 1.0)
	add_toggle.call(acc, "subtitle_background",
		"Subtitle background plate", true, 300.0)
	add_toggle.call(acc, "high_contrast_text",
		"High-contrast caption text", false, 300.0)
	add_toggle.call(acc, "colorblind_markers",
		"Colourblind-safe markers", false, 300.0)
	add_choice.call(acc, "colorblind_mode", "Colour vision palette",
		["Off", "Deuteranopia", "Protanopia", "Tritanopia"], 300.0)
	add_toggle.call(acc, "rarity_icons",
		"Rarity shape icons (not colour only)", true, 300.0)
	acc.add_child(label("RARITY CODE \u2014 shape + pips, colour optional",
		12, SET_DIM, {"bold": true}))
	var legend := make_rarity_legend(
			str(values.get("colorblind_mode", "off")).to_lower())
	legend.alignment = BoxContainer.ALIGNMENT_CENTER
	acc.add_child(legend)
	var bindings: Dictionary = values.get("bindings", {})
	if not bindings.is_empty():
		acc.add_child(label("KEY BINDINGS  (click to rebind)", 14,
			SET_GOLD, {"title": true, "spacing": 2.0}))
		for action_id in bindings:
			var p: PanelContainer = row_panel.call()
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 12)
			p.add_child(h)
			var name_l: Label = row_label.call(
				str(action_id).replace("_", " ").capitalize(), 300.0)
			h.add_child(name_l)
			var b := button(str(bindings[action_id]), Vector2(140, 36),
				false, 15)
			var aid := str(action_id)
			b.pressed.connect(func() -> void:
				_fire(s, callbacks, "rebind_" + aid))
			h.add_child(b)
			acc.add_child(p)

	# Footer buttons (concept): red Apply, navy Reset / Back.
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 16)
	v.add_child(btns)
	for spec in [["Apply", "apply", true], ["↻  Reset", "reset", false],
			["←  Back      Esc", "back", false]]:
		var b := Button.new()
		b.text = str(spec[0])
		b.custom_minimum_size = Vector2(0, 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_override("font", title_font(700, 1.5))
		b.add_theme_font_size_override("font_size", 19)
		var accent := bool(spec[2])
		b.add_theme_color_override("font_color",
			Color(0.98, 0.90, 0.76))
		b.add_theme_color_override("font_hover_color", SET_GOLD_B)
		b.add_theme_color_override("font_pressed_color", Color.WHITE)
		b.add_theme_color_override("font_focus_color", SET_GOLD_B)
		for st in ["normal", "hover", "pressed", "focus"]:
			var bg: Color
			if accent:
				bg = Color(0.62, 0.14, 0.10, 0.98) if st == "hover" \
					else Color(0.45, 0.09, 0.07, 0.98)
				if st == "pressed":
					bg = Color(0.34, 0.06, 0.05, 0.98)
			else:
				bg = Color(0.07, 0.13, 0.24, 0.98) if st == "hover" \
					else Color(0.03, 0.07, 0.14, 0.98)
				if st == "pressed":
					bg = Color(0.02, 0.04, 0.09, 0.98)
			var bd := SET_GOLD_B if st in ["hover", "focus"] \
				else Color(SET_GOLD, 0.85)
			b.add_theme_stylebox_override(st,
				_navy_style(bg, bd, 6, 1, 16, 8))
		var id := str(spec[1])
		b.mouse_entered.connect(func() -> void:
			if ui_sound_hook.is_valid():
				ui_sound_hook.call("hover", 1.0)
			var tw := b.create_tween()
			b.pivot_offset = b.size * 0.5
			tw.tween_property(b, "scale", Vector2(1.025, 1.06), 0.12))
		b.mouse_exited.connect(func() -> void:
			var tw := b.create_tween()
			tw.tween_property(b, "scale", Vector2.ONE, 0.12))
		b.pressed.connect(func() -> void:
			if ui_sound_hook.is_valid():
				ui_sound_hook.call("click", 1.0)
			_fire(s, callbacks, id))
		btns.add_child(b)
	var note := label("Changes require confirmation to take effect.",
		13, SET_DIM, {"serif": true, "italic": true,
		"align": HORIZONTAL_ALIGNMENT_CENTER})
	note.custom_minimum_size.y = 28
	note.clip_text = false
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.add_child(note)
	# Bottom-left key hints (concept).
	var hints := label("[Esc]  Back        ◉  Select", 14,
		Color(0.90, 0.84, 0.70), {"serif": true, "shadow": true})
	hints.position = Vector2(18, -34)
	hints.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	s.add_child(hints)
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
		["1 / 2 / 3 / F", "Ember Blade · Glacial Arc · Storm Edge · Dash Slash"],
		["Ctrl / C", "Block"], ["E", "Interact / talk / pet"],
		["4 / 5", "Drink HP / MP potion"], ["M", "World map (drag pan, "
		+ "wheel zoom, click = waypoint, right-click clears)"],
		["Tab / MMB swipe-down", "Main menu — circular categories, equipment, items (Lane U3)"],
		["I", "Inventory"], ["K", "Skills"], ["J", "Quest log (new)"],
		["H", "Whistle / mount / dismount horse (gallop = horse energy)"],
		["W into cliff", "Climb handhold cliffs (stamina; Shift fast, Space leap)"],
		["V / hold Space falling", "Glider (W dive, S flare, A/D bank, updrafts lift)"],
		["X", "Grapple to a glowing anchor ring"],
		["E at boat/cart/shrine", "Board / drive / attune + fast-travel (gold by distance)"],
		["Ctrl / C in water", "Dive (breath meter; Space surfaces / leaps out)"],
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
class BookPage:
	extends Control
	## Open quest book (batch14): baked wood-cover + parchment page
	## texture, gold filigree corners with glowing gems, iron straps
	## with rivets on the right cover strip, faint glowing runes.
	## Children (title / scroll / close) are laid out by the maker
	## inside page_rect().
	func _init() -> void:
		custom_minimum_size = Vector2(600, 672)
		mouse_filter = MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func page_rect() -> Rect2:
		var kx := maxf(size.x, 600.0) / 600.0
		var ky := maxf(size.y, 672.0) / 672.0
		return Rect2(58.0 * kx, 52.0 * ky,
			396.0 * kx, 556.0 * ky)

	func _draw() -> void:
		if size.x < 20.0 or size.y < 20.0:
			return
		var kx := size.x / 600.0
		var ky := size.y / 672.0
		draw_rect(Rect2(6, 10, size.x - 6, size.y - 6),
			Color(0, 0, 0, 0.55))
		draw_texture_rect(UiKit._book_texture(),
			Rect2(0, 0, size.x, size.y), false)
		# Iron straps wrapping the right cover strip.
		for fy in [0.16, 0.84]:
			var strap := Rect2(468.0 * kx, size.y * fy - 17.0 * ky,
				132.0 * kx, 34.0 * ky)
			draw_rect(Rect2(strap.position + Vector2(0, 3), strap.size),
				Color(0, 0, 0, 0.5))
			draw_rect(strap, Color(0.15, 0.145, 0.155))
			draw_rect(Rect2(strap.position,
				Vector2(strap.size.x, strap.size.y * 0.4)),
				Color(0.24, 0.23, 0.25))
			draw_rect(strap, Color(0.42, 0.40, 0.42), false, 1.6)
			for fx in [0.16, 0.84]:
				var rp := Vector2(strap.position.x
					+ strap.size.x * fx, strap.get_center().y)
				draw_circle(rp, 7.0 * kx, Color(0.10, 0.10, 0.11))
				draw_circle(rp, 5.4 * kx, Color(0.48, 0.46, 0.45))
				draw_circle(rp + Vector2(-1.6, -1.6) * kx, 2.0 * kx,
					Color(0.88, 0.85, 0.80))
		# Gold filigree corners of the parchment page.
		var page := Rect2(36.0 * kx, 32.0 * ky,
			440.0 * kx, 608.0 * ky)
		UiKit.draw_filigree_corner(self, page.position,
			Vector2(1, 1), kx)
		UiKit.draw_filigree_corner(self,
			Vector2(page.end.x, page.position.y), Vector2(-1, 1), kx)
		UiKit.draw_filigree_corner(self,
			Vector2(page.position.x, page.end.y), Vector2(1, -1), kx)
		UiKit.draw_filigree_corner(self, page.end,
			Vector2(-1, -1), kx)
		# Faint glowing runes scattered on the page margins.
		var runes := [[92, 150, 0], [438, 190, 1], [84, 330, 2],
			[444, 400, 3], [96, 520, 1], [430, 560, 0],
			[250, 84, 2], [260, 604, 3]]
		for i in runes.size():
			var rp2: Array = runes[i]
			UiKit.draw_rune(self,
				Vector2(float(rp2[0]) * kx, float(rp2[1]) * ky),
				11.0 * kx, int(rp2[2]), 0.42)


## Quest log as an open book page (batch14): calligraphic serif
## title, centred serif-italic quest entries, scrolls when many.
## Callbacks: "back", "track_<id>", "untrack_<id>".
static func make_quest_log_screen(quests: Array,
		callbacks := {}) -> Screen:
	var s := _screen(callbacks, 0.80)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.add_child(center)
	var book := BookPage.new()
	book.custom_minimum_size = Vector2(600, 672)
	center.add_child(book)
	var page := book.page_rect()
	# Calligraphic title (serif italic, not upper-cased).
	var title := label("Quest Log", 44, Color(0.42, 0.28, 0.10),
		{"serif": true, "italic": true,
		"align": HORIZONTAL_ALIGNMENT_CENTER, "shadow": true})
	title.position = Vector2(page.position.x, 44.0)
	title.size = Vector2(page.size.x, 56.0)
	book.add_child(title)
	var rule := gold_rule()
	rule.position = Vector2(page.position.x + 60.0, 108.0)
	rule.size = Vector2(page.size.x - 120.0, 16.0)
	book.add_child(rule)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(page.position.x, 130.0)
	scroll.size = Vector2(page.size.x, 428.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = Color(0.45, 0.33, 0.17, 0.35)
	sb_bg.set_corner_radius_all(4)
	var sb_grab := StyleBoxFlat.new()
	sb_grab.bg_color = BRONZE
	sb_grab.border_color = BRONZE_DARK
	sb_grab.set_border_width_all(1)
	sb_grab.set_corner_radius_all(4)
	var vsb := scroll.get_v_scroll_bar()
	vsb.add_theme_stylebox_override("scroll", sb_bg)
	vsb.add_theme_stylebox_override("grabber", sb_grab)
	vsb.add_theme_stylebox_override("grabber_highlight", sb_grab)
	vsb.add_theme_stylebox_override("grabber_pressed", sb_grab)
	book.add_child(scroll)
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = page.size.x - 14.0
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	if quests.is_empty():
		var none := label("No quests yet.\n"
			+ "Speak with the folk of Emberfall to begin.", 19,
			INK_SOFT, {"serif": true, "italic": true, "wrap": true,
			"align": HORIZONTAL_ALIGNMENT_CENTER})
		none.custom_minimum_size.x = page.size.x - 40.0
		list.add_child(none)
	for q in quests:
		var quest: Dictionary = q
		var is_main: bool = quest.get("main", false) \
			or str(quest.get("kind", "")) == "main"
		var complete: bool = quest.get("complete", false) \
			or str(quest.get("state", "")) in ["complete", "done"]
		var prefix := "✓ " if complete else ("◆ " if is_main else "◇ ")
		var qt := label(prefix + str(quest.get("title", "Quest")), 23,
			WAX if is_main else INK,
			{"serif": true, "italic": true, "wrap": true,
			"align": HORIZONTAL_ALIGNMENT_CENTER})
		qt.custom_minimum_size.x = page.size.x - 40.0
		list.add_child(qt)
		var tag := "Main quest" if is_main else "Side quest"
		if complete:
			tag += " · Complete ✓"
		if str(quest.get("giver", "")) != "":
			tag += " · " + str(quest.giver)
		list.add_child(label(tag, 13, Color(0.48, 0.36, 0.18),
			{"bold": true, "align": HORIZONTAL_ALIGNMENT_CENTER}))
		if str(quest.get("story", "")) != "":
			var story := label(str(quest.story), 17,
				Color(0.30, 0.21, 0.11),
				{"serif": true, "italic": true, "wrap": true,
				"align": HORIZONTAL_ALIGNMENT_CENTER})
			story.custom_minimum_size.x = page.size.x - 56.0
			list.add_child(story)
		for obj in quest.get("objectives", []):
			var otext := ""
			var done := false
			if obj is Dictionary:
				done = bool(obj.get("done", false))
				otext = str(obj.get("text", ""))
			else:
				otext = str(obj)
			var ol := label(("✓ " if done else "◇ ") + otext, 16,
				Color(0.35, 0.45, 0.25) if done
				else Color(0.30, 0.21, 0.11),
				{"serif": true, "wrap": true,
				"align": HORIZONTAL_ALIGNMENT_CENTER})
			ol.custom_minimum_size.x = page.size.x - 56.0
			list.add_child(ol)
		var rewards := str(quest.get("rewards_text",
			quest.get("rewards", "")))
		if rewards != "":
			list.add_child(label("Rewards: " + rewards, 15,
				Color(0.50, 0.36, 0.12),
				{"bold": true, "wrap": true,
				"align": HORIZONTAL_ALIGNMENT_CENTER}))
		var tracked: bool = quest.get("tracked", false)
		var track_b := button("Untrack" if tracked else "Track Quest",
			Vector2(190, 38), not tracked, 15)
		track_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var qid := str(quest.get("id", ""))
		track_b.pressed.connect(func() -> void:
			_fire(s, callbacks,
				("untrack_" if tracked else "track_") + qid))
		list.add_child(track_b)
		list.add_child(gold_rule())
	var close_b := button("Close  [J]", Vector2(220, 44), true, 17)
	close_b.position = Vector2(
		page.position.x + (page.size.x - 220.0) * 0.5, 574.0)
	close_b.size = Vector2(220, 44)
	close_b.pressed.connect(func() -> void:
		_fire(s, callbacks, "back"))
	book.add_child(close_b)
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
static func make_theme(ui_scale := 1.0, text_scale := 1.0) -> Theme:
	var t := Theme.new()
	# Text scale multiplies body text only (item 87): a player can
	# enlarge reading text without inflating every panel with ui_scale.
	var body_px := int(round(16.0 * clampf(ui_scale, 0.8, 1.4)
			* clampf(text_scale, 0.8, 1.5)))
	t.default_font = body_font()
	t.default_font_size = body_px
	t.set_font("font", "Label", body_font())
	t.set_font_size("font_size", "Label", body_px)
	t.set_color("font_color", "Label", TEXT)
	t.set_font("font", "Button", body_font(true))
	t.set_font_size("font_size", "Button", body_px)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", GOLD_BRIGHT)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		t.set_stylebox(state, "Button", button_style(state))
	t.set_stylebox("panel", "PanelContainer", panel_style(false))
	t.set_stylebox("panel", "Panel", panel_style(false))
	t.set_font("font", "LineEdit", body_font())
	t.set_font_size("font_size", "LineEdit", body_px)
	t.set_font_size("font_size", "CheckBox", body_px)
	t.set_font_size("font_size", "OptionButton", body_px)
	t.set_font_size("font_size", "RichTextLabel", body_px)
	return t


# ---- FPS widget + auto-quality tuner (item 88) --------------------------------

# ---- HUD static-cluster baking (perf) ---------------------------------------
## Ornament _draw primitives (AA arcs/lines, filigree, brackets) each
## cost a canvas draw call: quest tracker alone was ~172, compass
## plaque ~30. bake_static renders a cluster's static parts ONCE into
## a texture (SubViewport, UPDATE_ONCE) and swaps them for a single
## TextureRect; dynamic descendants (bars, labels, buttons) stay live
## on top. Pixels are identical at bake size; on resize the rect
## stretches until sync_baked() triggers a rebake at the new size.
##
## dynamic_roots: descendants (or ctrl itself for overlay classes
## like Medallion/MinimapFrame/ClockDial) that stay live. Everything
## else under ctrl is hidden in the original and shown in the bake.
## prepare_dup(dup): neutralise dynamic state in the duplicate
## (cooldown/count/arc) so only static art lands in the texture.
## rect_mode: "sibling" (rect behind ctrl in same parent; for
## CanvasLayer/plain parents), "child_behind" (rect child of ctrl
## with show_behind_parent; for container parents), "holder" (rect
## first child of ctrl's first child, e.g. PlayerFrame holder).
## empty_stylebox: ctrl's panel stylebox is baked; original gets
## StyleBoxEmpty (original kept in meta for rebakes).

static func bake_static(ctrl: Control, dynamic_roots: Array = [],
		prepare_dup := Callable(), rect_mode := "sibling",
		empty_stylebox := false) -> TextureRect:
	if ctrl == null or not is_instance_valid(ctrl) \
			or ctrl.size.x < 2.0 or ctrl.size.y < 2.0 \
			or not ctrl.is_inside_tree():
		return null
	if ctrl.has_meta("bake_pending"):
		return ctrl.get_meta("baked_rect") as TextureRect \
			if ctrl.has_meta("baked_rect") else null
	ctrl.set_meta("bake_pending", true)
	var dyn_paths: Array = []
	for d in dynamic_roots:
		if d == ctrl:
			dyn_paths.append(NodePath("."))
		elif d is Node and ctrl.is_ancestor_of(d):
			dyn_paths.append(ctrl.get_path_to(d))
	var dup := ctrl.duplicate() as Control
	if dup.has_meta("baked_static_meta"):
		dup.remove_meta("baked_static_meta")
	if dup.get("baked_static") != null:
		dup.set("baked_static", false)
	if empty_stylebox and ctrl.has_meta("bake_stylebox"):
		dup.add_theme_stylebox_override("panel",
			ctrl.get_meta("bake_stylebox"))
	_bake_dup_visibility(dup, NodePath("."), dyn_paths)
	if prepare_dup.is_valid():
		prepare_dup.call(dup)
	dup.position = Vector2.ZERO
	dup.scale = Vector2.ONE
	dup.rotation = 0.0
	dup.modulate = Color.WHITE
	dup.self_modulate = Color.WHITE  # rebake after self-alpha-0 hide
	dup.visible = true
	var vp := SubViewport.new()
	vp.size = Vector2i(ceili(ctrl.size.x), ceili(ctrl.size.y))
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.gui_disable_input = true
	vp.handle_input_locally = false
	ctrl.get_tree().root.add_child(vp)
	vp.add_child(dup)
	dup.size = ctrl.size
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = null
	if is_instance_valid(vp):
		img = vp.get_texture().get_image()
		vp.queue_free()
	if not is_instance_valid(ctrl):
		return null
	ctrl.remove_meta("bake_pending")
	if img == null or img.is_empty():
		return null  # bake failed: original cluster stays untouched
	var rect: TextureRect = null
	if ctrl.has_meta("baked_rect"):
		rect = ctrl.get_meta("baked_rect") as TextureRect
	if rect == null or not is_instance_valid(rect):
		rect = TextureRect.new()
		rect.name = "BakedStatic"
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		match rect_mode:
			"child_behind":
				rect.show_behind_parent = true
				rect.set_anchors_preset(Control.PRESET_FULL_RECT)
				ctrl.add_child(rect)
				ctrl.move_child(rect, 0)
			"holder":
				var holder := ctrl.get_child(0) as Control
				holder.add_child(rect)
				holder.move_child(rect, 0)
			_:
				var parent := ctrl.get_parent()
				parent.add_child(rect)
				parent.move_child(rect, ctrl.get_index())
	rect.texture = ImageTexture.create_from_image(img)
	ctrl.set_meta("baked_rect", rect)
	ctrl.set_meta("baked_size", ctrl.size)
	ctrl.set_meta("baked_static_meta", true)
	if ctrl.get("baked_static") != null:
		ctrl.set("baked_static", true)
		ctrl.queue_redraw()
	_bake_hide_static(ctrl, NodePath("."), dyn_paths)
	if empty_stylebox:
		if not ctrl.has_meta("bake_stylebox"):
			ctrl.set_meta("bake_stylebox",
				ctrl.get_theme_stylebox("panel"))
		ctrl.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	if rect_mode == "sibling" and not ctrl.has_meta("bake_sync_connected"):
		ctrl.set_meta("bake_sync_connected", true)
		var c := ctrl
		ctrl.visibility_changed.connect(func() -> void:
			UiKit.sync_baked(c))
		ctrl.resized.connect(func() -> void:
			UiKit.sync_baked(c))
	sync_baked(ctrl)
	return rect


## Keep a sibling baked rect glued to its cluster (position/size/
## visibility/modulate). Call after manual layout moves too.
static func sync_baked(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl) \
			or not ctrl.has_meta("baked_rect"):
		return
	var rect := ctrl.get_meta("baked_rect") as TextureRect
	if rect == null or not is_instance_valid(rect):
		return
	if rect.get_parent() == ctrl.get_parent():
		rect.position = ctrl.position
		rect.size = ctrl.size
		rect.visible = ctrl.visible
		rect.modulate = ctrl.modulate
	elif rect.get_parent() != ctrl:
		# Holder mode: rect fills the cluster rect inside the holder.
		rect.position = Vector2.ZERO
		rect.size = ctrl.size
		rect.visible = true


static func _bake_path_in(path: NodePath, dyn_paths: Array) -> bool:
	# True if path is a dynamic root or inside one.
	for dp in dyn_paths:
		var d := str(dp)
		if d == "." or str(path) == d \
				or str(path).begins_with(d + "/"):
			return true
	return false


static func _bake_dup_visibility(node: Node, path: NodePath,
		dyn_paths: Array) -> void:
	# In the duplicate: static art visible, dynamic subtrees hidden
	# (their live originals draw on top of the baked texture).
	for child in node.get_children():
		var cp := NodePath(str(path) + "/" + child.name) \
			if str(path) != "." else NodePath(child.name)
		if child is CanvasItem:
			(child as CanvasItem).visible = child.name != "BakedStatic" \
				and not _bake_path_in(cp, dyn_paths)
		_bake_dup_visibility(child, cp, dyn_paths)


static func _bake_hide_static(node: Node, path: NodePath,
		dyn_paths: Array) -> void:
	# In the original: hide static descendants; keep dynamic roots,
	# their subtrees, and their ancestors visible.
	for child in node.get_children():
		if child.name == "BakedStatic":
			continue
		var cp := NodePath(str(path) + "/" + child.name) \
			if str(path) != "." else NodePath(child.name)
		var keep := _bake_path_in(cp, dyn_paths)
		if not keep:
			for dp in dyn_paths:
				if str(dp).begins_with(str(cp) + "/"):
					keep = true
					break
		if child is CanvasItem and not keep:
			(child as CanvasItem).visible = false
		_bake_hide_static(child, cp, dyn_paths)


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
		if _slow_time >= 1.0 and quality_level > 0:
			return _set_level(quality_level - 1)
		if _fast_time >= 8.0 and quality_level < 3:
			return _set_level(quality_level + 1)
		return false

	func _set_level(level: int) -> bool:
		quality_level = clampi(level, 0, 3)
		_slow_time = 0.0
		_fast_time = 0.0
		_cooldown = 2.5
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
	## LOW-RES lane: msaa (0/2/4), fxaa, render_scale (+FSR1 when <1),
	## fsr_sharpness, mip_bias and shadow_size are applied by
	## apply_to_viewport(); aniso is data only (project setting, restart).
	## Medium == project.godot defaults, so boot needs no apply call.
	## Presets sized for i3 / Intel UHD / 8 GB at 1920x1080 Compatibility.
	func settings() -> Dictionary:
		match quality_level:
			0:
				return {"level": 0, "name": "Low", "grass_density": 0.25,
					"tree_density": 0.55, "prop_density": 0.6,
					"particle_scale": 0.4, "shadow_enabled": false,
					"shadow_size": 1024, "view_distance": 220.0,
					"chunk_radius": 2, "sim_distance": 45.0, "leaves_fast": true, "msaa": 0, "fxaa": true,
					"render_scale": 0.70, "fsr_sharpness": 0.15,
					"mip_bias": 0.0, "aniso": 2, "glow": false}
			1:
				return {"level": 1, "name": "Balanced",
					"grass_density": 0.5, "tree_density": 0.75,
					"prop_density": 0.8, "particle_scale": 0.65,
					"shadow_enabled": true, "shadow_size": 1024,
					"view_distance": 260.0, "chunk_radius": 2, "sim_distance": 55.0, "leaves_fast": false,
					"msaa": 0, "fxaa": true, "render_scale": 0.80,
					"fsr_sharpness": 0.2, "mip_bias": -0.15,
					"aniso": 4, "glow": false}
			3:
				return {"level": 3, "name": "High", "grass_density": 1.25,
					"tree_density": 1.0, "prop_density": 1.0,
					"particle_scale": 1.0, "shadow_enabled": true,
					"shadow_size": 4096, "view_distance": 460.0,
					"chunk_radius": 5, "sim_distance": 110.0, "leaves_fast": false, "msaa": 4, "fxaa": false,
					"render_scale": 1.0, "fsr_sharpness": 0.2,
					"mip_bias": -0.5, "aniso": 16, "glow": true}
			_:
				return {"level": 2, "name": "Medium",
					"grass_density": 0.85, "tree_density": 0.9,
					"prop_density": 0.95, "particle_scale": 0.85,
					"shadow_enabled": true, "shadow_size": 2048,
					"view_distance": 380.0, "chunk_radius": 4, "sim_distance": 85.0, "leaves_fast": false,
					"msaa": 2, "fxaa": false, "render_scale": 1.0,
					"fsr_sharpness": 0.2, "mip_bias": -0.25,
					"aniso": 8, "glow": true}

	## Applies the viewport-side knobs directly; density/shadow-enabled/
	## view-distance knobs are the coordinator's (main.gd chunk/light
	## code). NOTE: manual preset changes must call this too — sample()
	## only returns true for auto changes. See docs/LOW-RES.md hook.
	func apply_to_viewport(viewport: Viewport) -> void:
		var q := settings()
		var msaa := int(q.get("msaa", 0))
		viewport.msaa_3d = (Viewport.MSAA_4X if msaa >= 4
			else Viewport.MSAA_2X if msaa >= 2
			else Viewport.MSAA_DISABLED) as Viewport.MSAA
		viewport.screen_space_aa = (Viewport.SCREEN_SPACE_AA_FXAA
			if bool(q.get("fxaa", false))
			else Viewport.SCREEN_SPACE_AA_DISABLED) as Viewport.ScreenSpaceAA
		var scale := clampf(float(q.get("render_scale", 1.0)), 0.5, 1.0)
		viewport.scaling_3d_scale = scale
		# FSR1 upscales sharper than bilinear in Compatibility; at 1.0
		# bilinear is a no-op and avoids FSR ringing on text-free 3D.
		# FSR1 is Forward+-only; in Compatibility it errors and the
		# mode is ignored, so use bilinear there (render_scale still
		# applies). This game ships gl_compatibility.
		var fsr_ok: bool = str(ProjectSettings.get_setting(
			"rendering/renderer/rendering_method", "")) \
			!= "gl_compatibility"
		viewport.scaling_3d_mode = (Viewport.SCALING_3D_MODE_FSR
			if scale < 0.999 and fsr_ok
			else Viewport.SCALING_3D_MODE_BILINEAR) \
			as Viewport.Scaling3DMode
		viewport.fsr_sharpness = float(q.get("fsr_sharpness", 0.2))
		viewport.texture_mipmap_bias = float(q.get("mip_bias", 0.0))
		var shadow := int(q.get("shadow_size", 2048))
		RenderingServer.directional_shadow_atlas_set_size(shadow, true)
		viewport.positional_shadow_atlas_size = mini(shadow * 2, 4096)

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
		# Priority fix: main._update_swarm already samples the tuner
		# every frame; sampling here too double-counted slow time and
		# dropped quality twice as fast as designed.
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
