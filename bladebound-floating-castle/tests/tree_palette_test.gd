extends Node
# Tree unification regression test (environment slice 1): canopy
# palette floors (no black-blob crush), retired KayKit lollipop
# species stay out of scatter, Quaternius accent species resolve.
# Pure logic + path checks, no world boot.
# Run: godot --path . --headless res://tests/tree_palette_test.tscn
const PaletteRef = preload("res://scripts/systems/palette.gd")
const WV = preload("res://scripts/world_visuals.gd")
const EXT = preload("res://scripts/external_assets.gd")

var _passed := 0
var _failed := 0


func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("PASS: ", name, "  ", detail)
	else:
		_failed += 1
		print("FAIL: ", name, "  ", detail)


func _ready() -> void:
	var shades := {
		"spring": PaletteRef.CANOPY_SHADE_SPRING,
		"summer": PaletteRef.CANOPY_SHADE_SUMMER,
		"autumn": PaletteRef.CANOPY_SHADE_AUTUMN,
		"winter": PaletteRef.CANOPY_SHADE_WINTER,
	}
	var suns := {
		"spring": PaletteRef.CANOPY_SUN_SPRING,
		"summer": PaletteRef.CANOPY_SUN_SUMMER,
		"autumn": PaletteRef.CANOPY_SUN_AUTUMN,
		"winter": PaletteRef.CANOPY_SUN_WINTER,
	}
	for season in shades:
		var shade: Color = shades[season]
		var sun: Color = suns[season]
		# Old summer shade (0.05,0.39,0.34) luminance 0.098 crushed
		# to black under baked AO x instance value x shadow ambient.
		# Growing seasons clear 0.14; autumn/winter may sit darker
		# but still above the old summer shade.
		var lum_floor := 0.14 if season in ["spring", "summer"] else 0.09
		_check(season + " canopy shade luminance floor",
			PaletteRef.luminance(shade) >= lum_floor,
			"lum %.3f" % PaletteRef.luminance(shade))
		_check(season + " canopy shade green-dominant (not teal)",
			shade.g > shade.b + 0.08, str(shade))
		_check(season + " canopy sun brighter than shade",
			PaletteRef.luminance(sun) > PaletteRef.luminance(shade),
			"sun %.3f shade %.3f" % [PaletteRef.luminance(sun),
				PaletteRef.luminance(shade)])
		# Saturation budget: sun side must not out-shout skills.
		_check(season + " canopy sun saturation bounded",
			sun.s <= 0.78, "s %.2f" % sun.s)
	_check("canopy albedo floor green luminance",
		PaletteRef.luminance(PaletteRef.CANOPY_ALBEDO_FLOOR) >= 0.018
		and PaletteRef.CANOPY_ALBEDO_FLOOR.g
			> PaletteRef.CANOPY_ALBEDO_FLOOR.b,
		str(PaletteRef.CANOPY_ALBEDO_FLOOR))
	# Retired lollipops must not creep back into scatter.
	for sp in WV.SPECIES:
		var path: String = sp["path"]
		_check("species not retired lollipop: " + path.get_file(),
			not ("tree_single" in path or "trees_A" in path
				or "trees_B" in path))
		_check("species path exists: " + path.get_file(),
			ResourceLoader.exists(path))
	# Quaternius accent layer: every species is Quaternius + resolves.
	_check("quaternius species present", EXT.NATURE_SPECIES.size() >= 6,
		str(EXT.NATURE_SPECIES.size()))
	for sp in EXT.NATURE_SPECIES:
		var path: String = sp["path"]
		_check("quaternius path: " + path.get_file(),
			"quaternius-nature" in path and ResourceLoader.exists(path))
	print("RESULT: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)
