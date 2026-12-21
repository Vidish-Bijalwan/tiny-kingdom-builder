# Palette & grade — locked values

Single source: `scripts/systems/palette.gd` (`BBPalette`). UI identity,
shared grade, and day/night sky/fog/ambient live there; per-floor biome
palettes stay in `scripts/floor_themes.gd`. Do not re-type these colours
in other files — reference the constants so the three writers
(`ui_kit`, `world_visuals.apply_environment`, `main._update_day_night`)
cannot drift apart again.

## Rules

- **Saturation budget:** environment muted, characters mid, skills /
  telegraphs / loot vivid. Global adjustment saturation stays near
  neutral (1.04); a global boost makes grass compete with sword skills.
- **Value structure:** darkest darks in UI panels and silhouettes,
  brightest brights reserved for sky, skills, loot, boss telegraphs.
- **Danger is one colour:** `DANGER` red-orange everywhere; player
  skills stay cyan/gold by school; interactables soft gold.
- **UI contrast:** every text colour clears WCAG 4.5:1 against its
  panel/parchment (enforced by `tests/palette_test.tscn`). Panels are
  dark navy with thin gold borders per `docs/DESIGN-RULE.md`.
- **Fog matched to sky:** fog colour follows the sky horizon, with a
  night floor (`FOG_NIGHT`) so distant islands stay readable
  silhouettes instead of black cutouts.
- **Night readability floor:** ambient energy never drops below 0.26;
  night reads as deep blue, never pitch black.
- **Exposure:** filmic tonemapping at 0.92 (1.02 washed noon white).

## Per-floor identity (from floor_themes.gd)

Floor 1 Verdant (fresh greens, warm stone, sky blue) · Floor 2 Amber
Wilds (amber, rust, dry grass) · Floor 3 Frostreach (ice blue, white,
deep teal, warm torch contrast) · later floors keep their authored
palettes. The navy/gold UI stays identical across floors for identity.
