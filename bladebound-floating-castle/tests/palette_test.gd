extends Node
# Pure-logic test for systems/palette.gd (BBPalette): UI text contrast,
# night readability floors, saturation budget. No world boot.
# Run: godot --path . --headless res://tests/palette_test.tscn
const PaletteRef = preload("res://scripts/systems/palette.gd")

var _passed := 0
var _failed := 0


func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("PASS: ", name, "  ", detail)
	else:
		_failed += 1
		print("FAIL: ", name, "  ", detail)


func _contrast(name: String, fg: Color, bg: Color, floor_ratio: float) -> void:
	var ratio := PaletteRef.contrast_ratio(fg, bg)
	_check(name, ratio >= floor_ratio,
		"ratio %.2f >= %.2f" % [ratio, floor_ratio])


func _ready() -> void:
	# Text on panels must clear WCAG AA 4.5:1 at 720p.
	_contrast("TEXT on PANEL_BG", PaletteRef.TEXT,
		PaletteRef.PANEL_BG, 4.5)
	_contrast("TEXT_DIM on PANEL_BG", PaletteRef.TEXT_DIM,
		PaletteRef.PANEL_BG, 4.5)
	_contrast("TEXT_DIM on PANEL_BG_SOFT", PaletteRef.TEXT_DIM,
		PaletteRef.PANEL_BG_SOFT, 4.5)
	_contrast("GOLD_DIM on PANEL_BG", PaletteRef.GOLD_DIM,
		PaletteRef.PANEL_BG, 4.5)
	_contrast("DANGER on PANEL_BG", PaletteRef.DANGER,
		PaletteRef.PANEL_BG, 4.5)
	_contrast("INK on PARCHMENT", PaletteRef.INK,
		PaletteRef.PARCHMENT, 4.5)
	_contrast("INK_SOFT on PARCHMENT_DARK", PaletteRef.INK_SOFT,
		PaletteRef.PARCHMENT_DARK, 4.5)
	# Panels follow docs/DESIGN-RULE.md: dark navy, not brown-black.
	_check("panel is navy (blue channel dominant)",
		PaletteRef.PANEL_BG.b > PaletteRef.PANEL_BG.r
		and PaletteRef.PANEL_BG.b > PaletteRef.PANEL_BG.g,
		str(PaletteRef.PANEL_BG))
	# Night readability floors.
	_check("ambient night floor >= 0.25",
		PaletteRef.AMBIENT_ENERGY_NIGHT >= 0.25,
		str(PaletteRef.AMBIENT_ENERGY_NIGHT))
	_check("night fog luminance above old near-black horizon",
		PaletteRef.luminance(PaletteRef.FOG_NIGHT)
		> PaletteRef.luminance(PaletteRef.SKY_HORIZON_NIGHT) * 3.0,
		"fog %.4f vs horizon %.4f" % [
			PaletteRef.luminance(PaletteRef.FOG_NIGHT),
			PaletteRef.luminance(PaletteRef.SKY_HORIZON_NIGHT)])
	# Saturation budget: global grade near neutral so skills/telegraphs
	# stay the most saturated thing on screen.
	_check("adjustment saturation <= 1.05",
		PaletteRef.ADJUSTMENT_SATURATION <= 1.05,
		str(PaletteRef.ADJUSTMENT_SATURATION))
	# Day horizon brighter than night horizon (sanity, catches swaps).
	_check("day horizon brighter than night horizon",
		PaletteRef.luminance(PaletteRef.SKY_HORIZON_DAY)
		> PaletteRef.luminance(PaletteRef.SKY_HORIZON_NIGHT))
	print("RESULT: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)
