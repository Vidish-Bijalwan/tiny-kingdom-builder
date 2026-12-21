class_name BBHudHelpers
extends RefCounted
## HUD text/style helpers extracted from main.gd (structure round 3,
## Dec 2026): cooldown/power/creator/raid labels, banner styling,
## safe-ring panel, compass maths. Bodies are verbatim from main.gd
## (compass functions are the calculation blocks lifted out of
## _update_compass, which keeps owning the labels); member state
## (cooldowns, selected power, camera yaw) arrives as explicit
## parameters and compass tables are read from game_config -- never
## copied. main.gd keeps same-name wrappers (_cd_text, ...) so call
## sites and tests are untouched.
##
## Interface: static helpers only, no state of its own.
##   cd_text(cooldowns, key) / power_display_name(selected_power)
##   creator_glyph(char_name) / raid_column_text(frame)
##   style_banner(banner) / make_safe_ring(parent) -> Panel
##   compass_heading(cam_yaw) -> float (degrees, 0..360)
##   compass_strip(heading) -> String
##   compass_arrow(heading, to_obj) -> String
##   ticker_rect(viewport, tray) -> Rect2 (pouch/armoury chip)

const Cfg = preload("res://scripts/systems/game_config.gd")
const Party = preload("res://scripts/party_raid.gd")
const UiKit = preload("res://scripts/ui_kit.gd")


## Pouch/armoury ticker chip (issue #5): sits right of the hotbar
## tray, same baseline, width capped to the space actually free so
## it can never clip the right edge or overlap the tray. On narrow
## viewports with <240px free it stacks above the tray instead,
## right-aligned inside the safe margin. Pure math, unit-tested in
## tests/hud_layout_test.gd.
static func ticker_rect(viewport: Vector2, tray: Rect2) -> Rect2:
	const MARGIN := 16.0
	const GAP := 8.0
	const MAX_W := 504.0
	var free_w := viewport.x - MARGIN - (tray.end.x + GAP)
	if free_w >= 240.0:
		var w := minf(MAX_W, free_w)
		return Rect2(viewport.x - MARGIN - w, tray.position.y,
			w, tray.size.y)
	var w2 := minf(MAX_W, viewport.x - MARGIN * 2.0)
	return Rect2(viewport.x - MARGIN - w2,
		tray.position.y - GAP - 36.0, w2, 36.0)


static func compass_heading(cam_yaw: float) -> float:
	var forward := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var heading := rad_to_deg(atan2(forward.x, -forward.z))
	if heading < 0.0:
		heading += 360.0
	return heading


static func compass_strip(heading: float) -> String:
	var strip := ""
	for offset in Cfg.COMPASS_OFFSETS:
		var bearing := fmod(heading + offset + 360.0, 360.0)
		var nearest := int(round(bearing / 45.0)) % 8
		var diff := absf(fmod(bearing - nearest * 45.0 + 540.0, 360.0) - 180.0)
		if diff < 8.0:
			strip += " [%s] " % Cfg.COMPASS_DIRS[nearest]
		else:
			strip += " \u00b7 "
	return strip


static func compass_arrow(heading: float, to_obj: Vector3) -> String:
	var obj_bearing := rad_to_deg(atan2(to_obj.x, -to_obj.z))
	var rel := fmod(obj_bearing - heading + 540.0, 360.0) - 180.0
	return Cfg.COMPASS_ARROWS[wrapi(int(round(rel / 45.0)), 0, 8)]


static func cd_text(cooldowns: Dictionary, key: String) -> String:
	return "READY" if cooldowns[key] <= 0.0 else "%.1fs" % cooldowns[key]


static func power_display_name(selected_power: String) -> String:
	match selected_power:
		"frost": return "❄ GLACIAL ARC"
		"lightning": return "⚡ STORM EDGE"
		"dash": return "➤ DASH SLASH"
		_: return "⚔ EMBER BLADE"


static func creator_glyph(char_name: String) -> String:
	var n := char_name.to_lower()
	if "mage" in n or "sorceress" in n or "gunner" in n:
		return "✹"
	if "rogue" in n or "rapier" in n:
		return "➤"
	if "barbarian" in n or "dwarf" in n:
		return "▲"
	if "ranger" in n or "elf" in n:
		return "❄"
	if "catfolk" in n:
		return "✚"
	if "raven" in n:
		return "☾"
	if "mercenary" in n:
		return "◈"
	return "⚔"


static func raid_column_text(frame: Dictionary) -> String:
	var lines := ["%s · %s" % [frame.letter,
		str(frame.name).split(" ")[0]]]
	for m in frame.members:
		lines.append("%s %s %d%%" % [Party.role_glyph(str(m.role)),
			str(m.name).substr(0, 9),
			int(float(m.hp_frac) * 100.0)])
	return "\n".join(lines)


static func style_banner(banner: Label) -> void:
	banner.add_theme_font_override("font", UiKit.title_font(800, 2.0))
	banner.add_theme_color_override("font_color", UiKit.GOLD_BRIGHT)
	banner.add_theme_color_override("font_shadow_color",
		Color(0, 0, 0, 0.8))
	banner.add_theme_constant_override("shadow_offset_x", 2)
	banner.add_theme_constant_override("shadow_offset_y", 3)
	banner.add_theme_constant_override("outline_size", 6)
	banner.add_theme_color_override("font_outline_color",
		Color(0.05, 0.03, 0.01, 0.9))


static func make_safe_ring(parent: Node) -> Panel:
	var ring := Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.35, 0.85, 0.45, 0.10)
	st.border_color = Color(0.45, 0.95, 0.55, 0.85)
	st.set_border_width_all(2)
	st.set_corner_radius_all(999)
	st.anti_aliasing = true
	ring.add_theme_stylebox_override("panel", st)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(ring)
	return ring
