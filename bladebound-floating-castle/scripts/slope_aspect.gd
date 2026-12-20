extends RefCounted
## SlopeAspect — vegetation by slope aspect (north- vs south-facing).
##
## Northern-hemisphere ecology, matching the terrain shader's moss
## splat and world_visuals' north-side rock moss: north is -Z, so a
## north-facing slope (normal tilted toward -Z, ground rising toward
## +Z/south, dh/dz > 0) is shaded, holds moisture, and grows denser,
## larger, lusher vegetation. A south-facing slope (dh/dz < 0) bakes
## in the sun: sparser, smaller, drier/straw-coloured growth. Flat
## ground and pure east/west slopes stay neutral.
##
## Leaf module (no preloads) so terrain / grass_chunks / unique_trees
## can all use it without preload cycles (terrain -> world_visuals ->
## unique_trees). Pure functions, deterministic, build-time only.
##
##   const SA = preload("res://scripts/slope_aspect.gd")
##   var lush := SA.lushness_at(height_fn, x, z)  # -1 south .. +1 north
##   if rng.randf() > SA.keep_probability(lush): continue
##   scale *= SA.scale_factor(lush)
##   colour = SA.tint(colour, lush)


## Lushness from the terrain gradient (gx = dh/dx, gz = dh/dz).
## gz is the northness projection of the gradient: a pure north-facing
## 17-degree slope has gz = tan(17 deg) ~= 0.31 and saturates at +1;
## a north-east slope projects less and lands in between; flat or
## east/west ground (gz ~= 0) is neutral. Sign: gz > 0 means the
## ground rises to the south, so the face looks north (-Z).
static func lushness_from_gradient(gx: float, gz: float) -> float:
	# gx only dilutes: on a steep east/west face a small gz is a
	# slight tilt of a mostly side-facing slope, not a north face.
	var steep := sqrt(gx * gx + gz * gz)
	if steep < 0.02:
		return 0.0
	var northness := clampf(gz / steep, -1.0, 1.0)
	return northness * smoothstep(0.04, 0.30, steep)


## Lushness from the southward gradient alone (gz = dh/dz). Cheaper
## where only dh/dz is sampled: gz already carries the projection,
## so side-facing slopes naturally score near zero.
static func lushness_from_gz(gz: float) -> float:
	return signf(gz) * smoothstep(0.04, 0.30, absf(gz))


## Lushness at (x, z) via a height callable height_fn(x, z) -> y.
## Two extra height samples (z +/- 1.6 m, the scatter slope span).
## Invalid callable (flat authored ground) is neutral.
static func lushness_at(height_fn: Callable, x: float, z: float) -> float:
	if not height_fn.is_valid():
		return 0.0
	var e := 1.6
	var gz := (float(height_fn.call(x, z + e))
		- float(height_fn.call(x, z - e))) / (2.0 * e)
	return lushness_from_gz(gz)


## Placement keep-probability for rejection sampling. North-facing
## and flat ground keep everything (full density, no perf change);
## south-facing ground thins out. strength 1.0 = full effect
## (grass/flowers/clumps: keep 0.25 on a saturated south face, so
## the usual 3x attempt budget cannot refill it); lower strength
## for trees (0.65 -> keep ~0.51, mostly redistributes northward
## within the chunk/forest instead of deleting the canopy).
static func keep_probability(lush: float, strength: float = 1.0) -> float:
	return clampf(1.0 + minf(lush, 0.0) * 0.75 * strength, 0.15, 1.0)


## Size multiplier: north-facing plants grow larger, south-facing
## stay stunted. amt 0.22 -> x1.22 north / x0.78 south at saturation.
static func scale_factor(lush: float, amt: float = 0.22) -> float:
	return 1.0 + lush * amt


## Colour shift: deep moist green on north faces, dry straw on south
## faces, untouched on flat ground. Multiplies the base colour so it
## composes with existing per-instance value/warm variation.
static func tint(base: Color, lush: float) -> Color:
	var f: Color
	if lush >= 0.0:
		f = Color(1.0, 1.0, 1.0).lerp(Color(0.80, 1.13, 0.84), lush)
	else:
		f = Color(1.0, 1.0, 1.0).lerp(Color(1.30, 1.04, 0.58), -lush)
	return Color(base.r * f.r, base.g * f.g, base.b * f.b, base.a)
