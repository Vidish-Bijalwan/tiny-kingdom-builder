class_name BBPalette
extends RefCounted
## Bladebound locked palette + grade (art/palette-lighting-ui-contrast).
##
## Single source for the colours that used to be re-typed in three
## places and drift apart: ui_kit panel/text colours, world_visuals
## apply_environment, and main._update_day_night (which rewrites sky,
## fog and ambient every frame, so its values are the ones players
## actually see). Per-floor biome palettes stay in floor_themes.gd;
## this file owns the shared grade and the UI identity.
##
## Saturation budget: environment muted, characters mid, skills /
## telegraphs / loot vivid. That is why ADJUSTMENT_SATURATION sits
## near neutral instead of boosting everything at once -- a global
## boost makes grass compete with sword skills.
##
## Contrast rule: every text colour below clears WCAG 4.5:1 against
## the panel/parchment it sits on (checked in tests/palette_test).
## Night rule: fog and ambient have a readability floor, so night
## reads as deep blue, never pitch black.
##
## Interface: consts only, plus pure static luminance/contrast
## helpers for tests. No scene access, no state.

# ---- UI identity (docs/DESIGN-RULE.md: dark navy, thin gold) ----
const PANEL_BG := Color(0.030, 0.055, 0.110, 0.96)
const PANEL_BG_SOFT := Color(0.045, 0.075, 0.140, 0.90)
const TEXT := Color(0.96, 0.92, 0.83)
const TEXT_DIM := Color(0.82, 0.79, 0.71)
const GOLD := Color(0.85, 0.68, 0.35)
const GOLD_BRIGHT := Color(1.0, 0.88, 0.52)
const GOLD_DIM := Color(0.72, 0.57, 0.33)
const DANGER := Color(0.92, 0.42, 0.34)
const GOOD := Color(0.45, 0.85, 0.45)
const INK := Color(0.23, 0.16, 0.09)
const INK_SOFT := Color(0.30, 0.20, 0.10)
const PARCHMENT := Color(0.90, 0.81, 0.61)
const PARCHMENT_DARK := Color(0.78, 0.66, 0.45)

# ---- Shared grade (world_visuals + main day/night must agree) ----
const TONEMAP_EXPOSURE := 0.92
const ADJUSTMENT_BRIGHTNESS := 1.0
const ADJUSTMENT_CONTRAST := 1.08
const ADJUSTMENT_SATURATION := 1.04
const FOG_DENSITY := 0.0024
const FOG_SKY_AFFECT := 0.55

# ---- Day/night sky, fog, ambient ----
const SKY_TOP_NIGHT := Color(0.015, 0.03, 0.09)
const SKY_TOP_DAY := Color(0.10, 0.27, 0.56)
const SKY_HORIZON_NIGHT := Color(0.04, 0.06, 0.13)
# Brighter than the old day horizon (0.52, 0.66, 0.80) so gameplay
# matches the horizon world_visuals paints at build time instead of
# visibly darkening on the first _update_day_night frame.
const SKY_HORIZON_DAY := Color(0.62, 0.74, 0.88)
const SKY_HORIZON_DUSK := Color(0.90, 0.45, 0.24)
const GROUND_BOTTOM_NIGHT := Color(0.05, 0.07, 0.12)
const GROUND_BOTTOM_DAY := Color(0.45, 0.55, 0.70)
# Fog colour floor at night: fog lerps toward this as day -> 0, so
# distant islands stay readable silhouettes instead of black cutouts
# against a near-black horizon.
const FOG_NIGHT := Color(0.16, 0.20, 0.32)
const AMBIENT_NIGHT := Color(0.35, 0.42, 0.65)
const AMBIENT_DAY := Color(0.80, 0.85, 0.92)
const AMBIENT_DUSK := Color(1.0, 0.72, 0.52)
# Ambient energy floor/ceiling. Floor raised 0.18 -> 0.26 (night
# readability); ceiling 0.38 -> 0.42 keeps noon from going muddy
# under filmic tonemapping at exposure 0.92.
const AMBIENT_ENERGY_NIGHT := 0.26
const AMBIENT_ENERGY_DAY := 0.42

# ---- Canopy (unique_trees shader + baked chunk/merged forests) ----
# Shade side of the canopy gradient. The old summer shade
# (0.05, 0.39, 0.34) was a dark teal: multiplied by baked AO (x0.74),
# instance value (x0.82) and shadowed ambient it crushed to the
# "giant black blob" read in forest screenshots. Shade colours now
# keep green dominant over blue and clear a luminance floor
# (tests/tree_palette_test); sun side stays below skill saturation.
const CANOPY_SHADE_SPRING := Color(0.16, 0.48, 0.32)
const CANOPY_SUN_SPRING := Color(0.42, 0.78, 0.26)
const CANOPY_SHADE_SUMMER := Color(0.15, 0.50, 0.30)
const CANOPY_SUN_SUMMER := Color(0.36, 0.72, 0.22)
const CANOPY_SHADE_AUTUMN := Color(0.30, 0.38, 0.14)
const CANOPY_SUN_AUTUMN := Color(0.45, 0.48, 0.16)
const CANOPY_SHADE_WINTER := Color(0.13, 0.40, 0.30)
const CANOPY_SUN_WINTER := Color(0.34, 0.52, 0.26)
const CANOPY_MID := Color(0.16, 0.56, 0.27)
# Hard albedo floor in the canopy shader (keep the vec3 in
# unique_trees._SHADER_CODE in sync): no canopy fragment may crush
# below this, whatever AO/speckle/instance value stack on top.
const CANOPY_ALBEDO_FLOOR := Color(0.06, 0.20, 0.12)


## WCAG relative luminance of an sRGB colour (alpha ignored).
static func luminance(c: Color) -> float:
	return 0.2126 * _linear(c.r) + 0.7152 * _linear(c.g) \
		+ 0.0722 * _linear(c.b)


## WCAG contrast ratio between two colours, 1.0 .. 21.0.
static func contrast_ratio(a: Color, b: Color) -> float:
	var la := luminance(a)
	var lb := luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _linear(v: float) -> float:
	if v <= 0.04045:
		return v / 12.92
	return pow((v + 0.055) / 1.055, 2.4)
