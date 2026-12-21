extends RefCounted
## WorldVisuals — Lane 1 world-visuals module for Bladebound: Floating Castle.
##
## Self-contained, preload-only:
##   const WV = preload("res://scripts/world_visuals.gd")
##   ground.mesh.material = WV.ground_material()
##   var colliders: Array = WV.scatter_forest(self, Vector3.ZERO, 70.0, 42, 1.0,
##       [Rect2(-8, -80, 16, 130)])   # keep the path/plaza clear
##   WV.grass_field(self, Vector3.ZERO, 60.0, 6000, 7)
##   WV.apply_environment(env, sun_light)
##
## Design targets (user complaint: "trees look like candy, ground low class,
## wants HD properly rendered, no see-through, proper forest"; references
## batch8-world / batch10-vistas / batch12-cities = moody, desaturated,
## aerial-perspective AAA vistas):
##  * No flat saturated colour anywhere: every surface gets a detailed
##    procedural seamless texture (generated in code, cached, mipmapped,
##    anisotropic) + a derived normal map where relief matters.
##  * Trees are real CC0 models already in the project (KayKit + Kenney,
##    see assets/CREDITS-world-visuals.md), instanced per species with
##    MultiMesh, clumped like a real forest, dark desaturated instance
##    tints, undergrowth underneath so the ground never reads bare.
##  * Performance first (i3 / 8 GB / Intel UHD, 1280x720, Compatibility):
##    one draw call per species/material type, capped instance counts,
##    no per-frame code at all (wind/water animate in shaders), particles
##    are tiny CPU budgets. Nothing here allocates per frame.
##  * Opaque by default ("no see-through"): alpha is used only where it
##    belongs (water, smoke, fireflies, leaf cards with alpha-scissor).

const UT = preload("res://scripts/unique_trees.gd")
const ReelB = preload("res://scripts/reel_b.gd")
const PaletteRef = preload("res://scripts/systems/palette.gd")

## Sun shadow budget (perf round 3): ONE place owns mode/distance/bias
## so apply_environment, the batcher and main's quality path cannot
## drift apart (they previously set 100 m / 52 m / min(view,64) in
## three places, so a quality preset silently re-stretched the map).
## 40 m max (was 52): casters past ~40 m are a few shadow texels and
## fade_start already fades 37-40 m. Single orthogonal split (was
## PSSM 2 splits): every caster was drawn into both splits, which
## cost ~74 extra draws at town in the perf_harness --shadow-ab
## A/B (920 -> 846 draws, prims 880k -> 842k) with no visible
## noon/dusk quality change at 40 m / 2048 atlas (~2 cm texels).
## The dusk acne fix is unchanged: bias 0.08 / normal_bias 1.2 /
## elevation fade in main._update_day_night.
const SHADOW_MAX_DIST := 34.0  # priority fix: denser texels, fewer casters (was 40)
const SHADOW_SPLIT_1 := 0.32  # kept set for a one-line PSSM revert


static func configure_sun_shadow(sun: DirectionalLight3D) -> void:
	if sun == null:
		return
	sun.shadow_bias = 0.15
	sun.shadow_normal_bias = 3.0
	sun.shadow_blur = 1.5
	# PSSM 2 splits: denser texels near camera. Single ortho over
	# 34 m gave grey stripe acne bands on town ground (21 Dec).
	sun.directional_shadow_mode = \
		DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = SHADOW_MAX_DIST
	sun.directional_shadow_split_1 = SHADOW_SPLIT_1
	sun.directional_shadow_fade_start = 0.86

# ---------------------------------------------------------------- caches ---
static var _tex_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}
static var _shader_cache: Dictionary = {}
## B3 leaves setting: false=Fancy (double-sided alpha-scissor cards),
## true=Fast (single-sided, higher scissor threshold: ~half the leaf
## fragment/overdraw cost, Minecraft Fast-leaves analogue). Canopy
## blobs are already opaque in both modes. Set before world build or
## call set_leaves_fast() to retune cached card materials in place.
static var leaves_fast := false

static func set_leaves_fast(fast: bool) -> void:
	leaves_fast = fast
	for key in _mat_cache:
		if str(key).begins_with("leafcard_"):
			var m := _mat_cache[key] as StandardMaterial3D
			m.cull_mode = BaseMaterial3D.CULL_BACK if fast \
				else BaseMaterial3D.CULL_DISABLED
			m.alpha_scissor_threshold = 0.62 if fast else 0.45
			# Scissor materials write depth (opaque queue): no
			# transparent sorting/overdraw pass for leaves either way.
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY

## Texture tiers (LOW-RES lane): hero surfaces the player stands next to
## (ground/path/cobble/wood/stone/roof) paint/ship at 1024, the rest at
## 512. Normals ship at half the albedo size. See docs/LOW-RES.md.
const TEX_SIZE := 512
const HERO_TEX_SIZE := 1024

# ------------------------------------------------------------ noise utils --
## Seamless grayscale noise bytes (0..255), size*size, row-major.
static func _noise_bytes(seed_v: int, freq: float, size: int, octaves: int = 6) -> PackedByteArray:
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	# Freq is per-pixel: scale by 512/size so a 1024 tile keeps the authored
	# world-space feature size; the 2 extra fbm octaves then add genuinely
	# finer detail instead of just shrinking every feature (blurry->busy).
	n.frequency = freq * 512.0 / float(size)
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	var img := n.get_seamless_image(size, size)
	img.convert(Image.FORMAT_L8)
	return img.get_data()


static func _lerp3(a: Color, b: Color, c: Color, t: float) -> Color:
	if t < 0.5:
		return a.lerp(b, t * 2.0)
	return b.lerp(c, t * 2.0 - 1.0)


## 256-entry colour LUT (r,g,b bytes) — per-pixel loops index this instead
## of building Colors, ~4x faster texture generation.
static func _lut(a: Color, b: Color, c: Color) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(256 * 3)
	for i in 256:
		var col := _lerp3(a, b, c, float(i) / 255.0)
		out[i * 3] = int(col.r * 255.0)
		out[i * 3 + 1] = int(col.g * 255.0)
		out[i * 3 + 2] = int(col.b * 255.0)
	return out


static func _finish_image(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Wrapped pixel write so stamped detail stays seamless.
static func _put(data: PackedByteArray, size: int, x: int, y: int, col: Color) -> void:
	var px := ((x % size) + size) % size
	var py := ((y % size) + size) % size
	var i := (py * size + px) * 3
	data[i] = int(clampf(col.r, 0.0, 1.0) * 255.0)
	data[i + 1] = int(clampf(col.g, 0.0, 1.0) * 255.0)
	data[i + 2] = int(clampf(col.b, 0.0, 1.0) * 255.0)


static func _blend_px(data: PackedByteArray, size: int, x: int, y: int, col: Color, amt: float) -> void:
	var px := ((x % size) + size) % size
	var py := ((y % size) + size) % size
	var i := (py * size + px) * 3
	data[i] = int(lerpf(float(data[i]), col.r * 255.0, amt))
	data[i + 1] = int(lerpf(float(data[i + 1]), col.g * 255.0, amt))
	data[i + 2] = int(lerpf(float(data[i + 2]), col.b * 255.0, amt))


static func _img_from(data: PackedByteArray, size: int) -> Image:
	return Image.create_from_data(size, size, false, Image.FORMAT_RGB8, data)


## Sobel normal image from albedo luminance. Strength scales with size:
## a 1px kernel on a 1024 tile sees half the gradient of the 512 original.
static func _make_normal_image(albedo: Image, strength: float) -> Image:
	var size := albedo.get_width()
	strength *= clampf(float(size) / 512.0, 1.0, 2.0)
	var src := albedo.duplicate() as Image
	src.convert(Image.FORMAT_L8)
	var h := src.get_data()
	var out := PackedByteArray()
	out.resize(size * size * 3)
	for y in size:
		var yu := ((y - 1 + size) % size) * size
		var yd := ((y + 1) % size) * size
		var yc := y * size
		for x in size:
			var xl := (x - 1 + size) % size
			var xr := (x + 1) % size
			var dx := (float(h[yc + xr]) - float(h[yc + xl])) / 255.0 * strength
			var dy := (float(h[yd + x]) - float(h[yu + x])) / 255.0 * strength
			var inv := 1.0 / sqrt(dx * dx + dy * dy + 1.0)
			var i := (yc + x) * 3
			out[i] = int((-dx * inv * 0.5 + 0.5) * 255.0)
			out[i + 1] = int((dy * inv * 0.5 + 0.5) * 255.0)
			out[i + 2] = int((inv * 0.5 + 0.5) * 255.0)
	return _img_from(out, size)


## Sobel normal map from albedo luminance (dark mortar/grooves read as low).
static func _normal_texture(key: String, albedo: Image, strength: float) -> Texture2D:
	var ck := key + "_n"
	if _tex_cache.has(ck):
		return _tex_cache[ck]
	var png_path := "res://assets/textures/" + key + "_n.png"
	if ResourceLoader.exists(png_path):
		var loaded: Texture2D = load(png_path)
		if loaded:
			# Shipped .import has mipmaps off: re-upload with a mip chain
			# or normal detail aliases into bright striping at grazing angles.
			var nimg := loaded.get_image()
			if nimg:
				nimg = nimg.duplicate()
				nimg.generate_mipmaps()
				var ntex := ImageTexture.create_from_image(nimg)
				_tex_cache[ck] = ntex
				return ntex
			_tex_cache[ck] = loaded
			return loaded
	var tex := _finish_image(_make_normal_image(albedo, strength))
	_tex_cache[ck] = tex
	return tex


# ------------------------------------------------------- texture painters --
## Each painter returns an Image; texture() caches + mipmaps it.
static func _paint_grass(size: int) -> Image:
	var large := _noise_bytes(101, 0.012, size)      # meadow patchiness
	var fine := _noise_bytes(202, 0.09, size)        # per-blade clumps
	var dirt_n := _noise_bytes(303, 0.02, size, 5)   # worn earth patches
	var data := PackedByteArray()
	data.resize(size * size * 3)
	var deep := Color(0.075, 0.19, 0.055)
	var mid := Color(0.17, 0.36, 0.115)
	var lit := Color(0.40, 0.54, 0.21)
	var dry := Color(0.45, 0.46, 0.20)
	var earth := Color(0.30, 0.22, 0.13)
	var lut := _lut(deep, mid, lit)
	var dry_i := [int(dry.r * 255.0), int(dry.g * 255.0), int(dry.b * 255.0)]
	var earth_i := [int(earth.r * 255.0), int(earth.g * 255.0), int(earth.b * 255.0)]
	for i in size * size:
		var t := clampf(float(large[i]) * 0.72 + float(fine[i]) * 0.38 - 13.0, 0.0, 255.0)
		var li := int(t) * 3
		var r := float(lut[li])
		var g := float(lut[li + 1])
		var b := float(lut[li + 2])
		if t > 209.0:
			var k := (t - 209.0) / 46.0 * 0.62
			r = lerpf(r, float(dry_i[0]), k)
			g = lerpf(g, float(dry_i[1]), k)
			b = lerpf(b, float(dry_i[2]), k)
		var d := float(dirt_n[i])
		if d > 189.0:
			var k2 := clampf((d - 189.0) / 66.0, 0.0, 0.85)
			r = lerpf(r, float(earth_i[0]), k2)
			g = lerpf(g, float(earth_i[1]), k2)
			b = lerpf(b, float(earth_i[2]), k2)
		data[i * 3] = int(r)
		data[i * 3 + 1] = int(g)
		data[i * 3 + 2] = int(b)
	# Blade speckle: thousands of short vertical strokes, light + dark.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for k in int(size * size * 10 / float(512)):
		var x := rng.randi_range(0, size - 1)
		var y := rng.randi_range(0, size - 1)
		var h := rng.randi_range(2, 5)
		var shade := rng.randf()
		var col := Color(0.42, 0.58, 0.21) if shade > 0.55 else Color(0.10, 0.24, 0.075)
		if shade > 0.93:
			col = Color(0.55, 0.58, 0.26)  # dry seed-head fleck
		for j in h:
			_blend_px(data, size, x + int(j / 3.0), y - j, col, 0.75)
	# Clover / tiny leaf dots.
	for k in int(size * size * 2 / float(512)):
		_blend_px(data, size, rng.randi_range(0, size - 1), rng.randi_range(0, size - 1),
			Color(0.20, 0.44, 0.16), 0.8)
	return _img_from(data, size)


static func _paint_dirt(size: int) -> Image:
	var large := _noise_bytes(404, 0.016, size)
	var fine := _noise_bytes(505, 0.11, size)
	var data := PackedByteArray()
	data.resize(size * size * 3)
	var dark := Color(0.27, 0.19, 0.115)
	var mid := Color(0.48, 0.36, 0.22)
	var worn := Color(0.66, 0.53, 0.36)
	var lut := _lut(dark, mid, worn)
	for i in size * size:
		var li := int(clampf(float(large[i]) * 0.7 + float(fine[i]) * 0.45 - 20.0, 0.0, 255.0)) * 3
		data[i * 3] = lut[li]
		data[i * 3 + 1] = lut[li + 1]
		data[i * 3 + 2] = lut[li + 2]
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	# Embedded pebbles with a lit top edge.
	for k in int(size * size * 3 / float(512)):
		var x := rng.randi_range(0, size - 1)
		var y := rng.randi_range(0, size - 1)
		var r := rng.randi_range(1, 3)
		var g := rng.randf_range(0.38, 0.62)
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if dx * dx + dy * dy <= r * r:
					_blend_px(data, size, x + dx, y + dy, Color(g, g * 0.97, g * 0.9), 0.9)
		_blend_px(data, size, x, y - r, Color(0.75, 0.72, 0.66), 0.8)
	# Sparse grass flecks creeping in from the edges of the worn track.
	for k in int(size * size * 3 / float(512)):
		_blend_px(data, size, rng.randi_range(0, size - 1), rng.randi_range(0, size - 1),
			Color(0.16, 0.34, 0.11), 0.65)
	# Micro grit / dry crumbs at close range.
	for k in int(size * size * 5 / float(512)):
		var gv := rng.randf_range(0.3, 0.85)
		_blend_px(data, size, rng.randi_range(0, size - 1),
			rng.randi_range(0, size - 1), Color(gv, gv * 0.88, gv * 0.7), 0.5)
	return _img_from(data, size)


static func _paint_cobble(size: int) -> Image:
	var fine := _noise_bytes(606, 0.10, size)
	var data := PackedByteArray()
	data.resize(size * size * 3)
	var mortar := Color(0.16, 0.145, 0.125)
	for i in size * size:
		var v := 0.85 + float(fine[i]) / 255.0 * 0.3
		data[i * 3] = int(mortar.r * v * 255.0)
		data[i * 3 + 1] = int(mortar.g * v * 255.0)
		data[i * 3 + 2] = int(mortar.b * v * 255.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var rows := 6
	var rh := int(size / float(rows))
	for row in rows:
		var cols := 5
		var cw := int(size / float(cols))
		var off := int(cw / 2.0) if row % 2 == 1 else 0
		for c in cols + 1:
			var x0 := c * cw + off - int(cw / 2.0)
			var y0 := row * rh
			var inset := rng.randi_range(3, 6)
			var warm := rng.randf_range(-0.03, 0.05)
			var base := Color(0.46 + warm, 0.44 + warm * 0.6, 0.41) \
				.darkened(rng.randf_range(0.0, 0.22))
			for y in range(y0 + inset, y0 + rh - inset):
				for x in range(x0 + inset, x0 + cw - inset):
					# Rounded corners + domed shading (bright centre-top).
					var fx := float(x - x0) / float(cw)
					var fy := float(y - y0) / float(rh)
					var dome := 1.0 - (absf(fx - 0.5) * 0.55 + absf(fy - 0.38) * 0.7)
					var sp := 0.88 + float(fine[((y % size) * size) + (x % size)]) / 255.0 * 0.24
					var col := base * clampf(dome * sp, 0.45, 1.18)
					_put(data, size, x, y, col)
			# Moss in a few joints.
			if rng.randf() < 0.4:
				for k in 14:
					_blend_px(data, size, x0 + rng.randi_range(0, cw),
						y0 + rh - rng.randi_range(0, 5), Color(0.14, 0.30, 0.10), 0.7)
	# Micro grit so stone faces keep detail at 1024 close range.
	for k in int(size * size * 6 / float(512)):
		var gv := rng.randf_range(0.25, 0.8)
		_blend_px(data, size, rng.randi_range(0, size - 1),
			rng.randi_range(0, size - 1), Color(gv, gv * 0.97, gv * 0.92), 0.45)
	return _img_from(data, size)


static func _paint_plaster(size: int) -> Image:
	var large := _noise_bytes(707, 0.014, size)
	var fine := _noise_bytes(808, 0.13, size)
	var data := PackedByteArray()
	data.resize(size * size * 3)
	var shadow := Color(0.62, 0.55, 0.44)
	var mid := Color(0.80, 0.73, 0.60)
	var lit := Color(0.90, 0.84, 0.71)
	var lut := _lut(shadow, mid, lit)
	for i in size * size:
		var li := int(clampf(float(large[i]) * 0.65 + float(fine[i]) * 0.4 - 8.0, 0.0, 255.0)) * 3
		data[i * 3] = lut[li]
		data[i * 3 + 1] = lut[li + 1]
		data[i * 3 + 2] = lut[li + 2]
	var rng := RandomNumberGenerator.new()
	rng.seed = 111
	# Rain stains running down + hairline cracks + exposed grit.
	for k in 26:
		var x := rng.randi_range(0, size - 1)
		var y := rng.randi_range(0, size - 1)
		var len_v := rng.randi_range(30, 130)
		for j in len_v:
			_blend_px(data, size, x + int(sin(float(j) * 0.08) * 2.0), y + j,
				Color(0.52, 0.46, 0.37), 0.16)
	for k in 9:
		var x := rng.randi_range(0, size - 1)
		var y := rng.randi_range(0, size - 1)
		for j in rng.randi_range(20, 70):
			x += rng.randi_range(-1, 1)
			y += 1
			_blend_px(data, size, x, y, Color(0.40, 0.35, 0.28), 0.55)
	for k in int(size * size * 4 / float(512)):
		var g := rng.randf_range(0.5, 0.85)
		_blend_px(data, size, rng.randi_range(0, size - 1), rng.randi_range(0, size - 1),
			Color(g, g * 0.94, g * 0.82), 0.5)
	return _img_from(data, size)


static func _paint_stone_blocks(size: int) -> Image:
	var fine := _noise_bytes(1212, 0.09, size)
	var data := PackedByteArray()
	data.resize(size * size * 3)
	var joint := Color(0.20, 0.19, 0.17)
	for i in size * size:
		var v := 0.85 + float(fine[i]) / 255.0 * 0.3
		data[i * 3] = int(joint.r * v * 255.0)
		data[i * 3 + 1] = int(joint.g * v * 255.0)
		data[i * 3 + 2] = int(joint.b * v * 255.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 222
	var rows := 5
	var rh := int(size / float(rows))
	for row in rows:
		var cols := 3
		var cw := int(size / float(cols))
		var off := int(cw / 2.0) if row % 2 == 1 else 0
		for c in cols + 1:
			var x0 := c * cw + off - int(cw / 2.0)
			var y0 := row * rh
			var warm := rng.randf_range(-0.02, 0.045)
			var base := Color(0.52 + warm, 0.50 + warm * 0.5, 0.46) \
				.darkened(rng.randf_range(0.0, 0.20))
			for y in range(y0 + 3, y0 + rh - 3):
				for x in range(x0 + 3, x0 + cw - 3):
					var sp := 0.86 + float(fine[((y % size) * size) + (x % size)]) / 255.0 * 0.28
					var edge := 1.0
					if y < y0 + 7:
						edge = 1.14        # lit top arris
					elif y > y0 + rh - 8:
						edge = 0.72        # shadow under the course
					_put(data, size, x, y, base * sp * edge)
			# Chisel pits + moss at the foot of some blocks.
			for k in 60:
				_blend_px(data, size, x0 + rng.randi_range(4, cw - 4),
					y0 + rng.randi_range(4, rh - 4), base.darkened(0.35), 0.6)
			if rng.randf() < 0.5:
				for k in 22:
					_blend_px(data, size, x0 + rng.randi_range(0, cw),
						y0 + rh - rng.randi_range(0, 7), Color(0.15, 0.32, 0.11), 0.65)
	return _img_from(data, size)


static func _paint_wood(size: int) -> Image:
	var grain := _noise_bytes(1313, 0.05, size)
	var fine := _noise_bytes(1414, 0.16, size)
	var data := PackedByteArray()
	data.resize(size * size * 3)
	var planks := 5
	var pw := int(size / float(planks))
	var rng := RandomNumberGenerator.new()
	rng.seed = 333
	var tones: Array = []
	for p in planks:
		tones.append(rng.randf_range(0.82, 1.12))
	for y in size:
		for x in size:
			var p := mini(int(x / float(pw)), planks - 1)
			var i := y * size + x
			# Procedural grain (reelB): 3 ring octaves warped by noise,
			# dark latewood lines, pore speckle, running down the plank.
			var warp := float(grain[i]) * 0.09 + float(fine[i]) * 0.012
			var ring := sin(float(x) * 0.55 + warp) * 0.5 + 0.5
			var ring2 := sin(float(x) * 1.7 + warp * 2.3) * 0.5 + 0.5
			var ring3 := sin(float(x) * 4.6 + warp * 4.0) * 0.5 + 0.5
			var late := smoothstep(0.78, 0.97, ring)  # latewood band
			var t := clampf(ring * 0.34 + ring2 * 0.18 + ring3 * 0.10
				+ float(fine[i]) / 255.0 * 0.42 - late * 0.30, 0.0, 1.0)
			var col := _lerp3(Color(0.20, 0.115, 0.06), Color(0.40, 0.25, 0.135),
				Color(0.57, 0.39, 0.22), t) * float(tones[p])
			# AO in the plank gap, feathered; pale edge wear on both
			# arrises (foot/hand-polished), strongest mid-plank height.
			var edge := mini(x % pw, pw - 1 - (x % pw))
			if edge < 2:
				col = col.lerp(Color(0.10, 0.065, 0.035), 0.88)  # gap AO
			elif edge < 5:
				col = col.lerp(Color(0.16, 0.10, 0.055), 0.45)
			elif edge < 9:
				col = col.lerp(Color(0.78, 0.62, 0.42), 0.30)  # edge wear
			elif edge < 13:
				col = col.lerp(Color(0.72, 0.56, 0.38), 0.12)
			data[i * 3] = int(col.r * 255.0)
			data[i * 3 + 1] = int(col.g * 255.0)
			data[i * 3 + 2] = int(col.b * 255.0)
	# Knots with dark hearts + nail heads at plank ends.
	for k in 14:
		var x := rng.randi_range(8, size - 8)
		var y := rng.randi_range(8, size - 8)
		for dy in range(-5, 6):
			for dx in range(-4, 5):
				var d := sqrt(float(dx * dx) + float(dy * dy) * 0.6)
				if d < 5.0:
					_blend_px(data, size, x + dx, y + dy,
						Color(0.22, 0.13, 0.07).lightened(d * 0.06), 0.85)
	# AO cracks (reelB): thin dark checks wandering with the grain.
	for k in 26:
		var cx := rng.randi_range(6, size - 7)
		var cy := rng.randi_range(0, size - 1)
		var clen := rng.randi_range(40, 180)
		for j in clen:
			cx += rng.randi_range(-1, 1)
			_blend_px(data, size, cx, cy + j, Color(0.13, 0.08, 0.04), 0.75)
			_blend_px(data, size, cx + 1, cy + j,
				Color(0.70, 0.54, 0.36), 0.28)  # worn crack lip
	# Scuffed edge-wear patches (pale, low alpha) on plank faces.
	for k in 90:
		var sx := rng.randi_range(4, size - 5)
		var sy := rng.randi_range(4, size - 5)
		for j in rng.randi_range(6, 26):
			_blend_px(data, size, sx + rng.randi_range(-1, 1), sy + j,
				Color(0.76, 0.60, 0.40), 0.16)
	for p in planks:
		for yy in [14, size - 14]:
			_put(data, size, p * pw + int(pw / 2.0), yy, Color(0.12, 0.11, 0.11))
	return _img_from(data, size)


static func _paint_shingles(size: int) -> Image:
	var fine := _noise_bytes(1515, 0.10, size)
	var data := PackedByteArray()
	data.resize(size * size * 3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 444
	var rows := 7
	var rh := int(size / float(rows))
	for row in rows:
		var cols := 6
		var cw := int(size / float(cols))
		var off := int(cw / 2.0) if row % 2 == 1 else 0
		for c in cols + 1:
			var x0 := c * cw + off - int(cw / 2.0)
			var y0 := row * rh
			# Neutral warm grey-brown; roof colour comes from material tint.
			var base := Color(0.62, 0.55, 0.50).darkened(rng.randf_range(0.0, 0.28))
			for y in range(y0, y0 + rh + int(rh / 3.0)):
				for x in range(x0 + 2, x0 + cw - 2):
					var fy := float(y - y0) / float(rh)
					var shade := lerpf(1.08, 0.62, clampf(fy, 0.0, 1.25))  # overlap shadow
					var sp := 0.88 + float(fine[(((y % size) + size) % size) * size
						+ ((x % size) + size) % size]) / 255.0 * 0.24
					_put(data, size, x, y, base * shade * sp)
			# Weather streaks + a few mossy shingles.
			if rng.randf() < 0.35:
				for k in 26:
					_blend_px(data, size, x0 + rng.randi_range(2, cw - 2),
						y0 + rng.randi_range(0, rh), Color(0.20, 0.34, 0.14), 0.55)
	return _img_from(data, size)


static func _paint_rock(size: int) -> Image:
	var large := _noise_bytes(1616, 0.018, size)
	var fine := _noise_bytes(1717, 0.12, size)
	var data := PackedByteArray()
	data.resize(size * size * 3)
	for y in size:
		for x in size:
			var i := y * size + x
			# Diagonal strata warped by noise.
			var strata := sin((float(x) * 0.35 + float(y) * 0.9
				+ float(large[i]) * 0.14) * 0.11) * 0.5 + 0.5
			var t := clampf(strata * 0.4 + float(large[i]) / 255.0 * 0.45
				+ float(fine[i]) / 255.0 * 0.3 - 0.08, 0.0, 1.0)
			var col := _lerp3(Color(0.24, 0.23, 0.22), Color(0.45, 0.43, 0.40),
				Color(0.64, 0.61, 0.55), t)
			data[i * 3] = int(col.r * 255.0)
			data[i * 3 + 1] = int(col.g * 255.0)
			data[i * 3 + 2] = int(col.b * 255.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 555
	for k in 16:  # cracks
		var x := rng.randi_range(0, size - 1)
		var y := rng.randi_range(0, size - 1)
		for j in rng.randi_range(25, 90):
			x += rng.randi_range(-1, 1)
			y += rng.randi_range(0, 1)
			_blend_px(data, size, x, y, Color(0.13, 0.12, 0.11), 0.6)
	for k in int(size * size * 2 / float(512)):  # lichen flecks
		_blend_px(data, size, rng.randi_range(0, size - 1), rng.randi_range(0, size - 1),
			Color(0.42, 0.50, 0.30), 0.5)
	return _img_from(data, size)


static func _paint_sand(size: int) -> Image:
	var large := _noise_bytes(1818, 0.02, size)
	var fine := _noise_bytes(1919, 0.18, size)
	var data := PackedByteArray()
	data.resize(size * size * 3)
	for y in size:
		for x in size:
			var i := y * size + x
			var ripple := sin((float(y) + float(large[i]) * 0.12) * 0.35) * 0.5 + 0.5
			var t := clampf(ripple * 0.3 + float(large[i]) / 255.0 * 0.4
				+ float(fine[i]) / 255.0 * 0.45 - 0.06, 0.0, 1.0)
			var col := _lerp3(Color(0.62, 0.52, 0.36), Color(0.78, 0.68, 0.48),
				Color(0.90, 0.82, 0.62), t)
			data[i * 3] = int(col.r * 255.0)
			data[i * 3 + 1] = int(col.g * 255.0)
			data[i * 3 + 2] = int(col.b * 255.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 666
	for k in int(size * size * 5 / float(512)):
		var g := rng.randf_range(0.45, 0.95)
		_blend_px(data, size, rng.randi_range(0, size - 1), rng.randi_range(0, size - 1),
			Color(g, g * 0.95, g * 0.85), 0.7)
	return _img_from(data, size)


## Gravel: packed angular stones in sandy grit (road edges, scree, banks).
static func _paint_gravel(size: int) -> Image:
	var large := _noise_bytes(2121, 0.02, size)
	var fine := _noise_bytes(2222, 0.16, size)
	var data := PackedByteArray()
	data.resize(size * size * 3)
	for i in size * size:
		var t := clampf(float(large[i]) / 255.0 * 0.45
			+ float(fine[i]) / 255.0 * 0.5, 0.0, 1.0)
		var col := _lerp3(Color(0.30, 0.27, 0.23), Color(0.48, 0.44, 0.39),
			Color(0.66, 0.62, 0.55), t)
		data[i * 3] = int(col.r * 255.0)
		data[i * 3 + 1] = int(col.g * 255.0)
		data[i * 3 + 2] = int(col.b * 255.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3131
	for k in int(size * size * 7 / float(256)):  # angular stones: dark rim, lit top facet
		var x := rng.randi_range(0, size - 1)
		var y := rng.randi_range(0, size - 1)
		var r := rng.randi_range(2, 5)
		var g := rng.randf_range(0.34, 0.72)
		var warm := rng.randf_range(-0.04, 0.07)
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) + absi(dy) <= r:
					var shade := g * (1.12 if dy < 0 else 0.78)
					_blend_px(data, size, x + dx, y + dy,
						Color(shade + warm, shade, shade * 0.94), 0.92)
	for k in int(size * size * 4 / float(256)):  # grit sparkle
		var g2 := rng.randf_range(0.5, 0.9)
		_blend_px(data, size, rng.randi_range(0, size - 1),
			rng.randi_range(0, size - 1), Color(g2, g2 * 0.97, g2 * 0.9), 0.7)
	return _img_from(data, size)


## Mud: dark wet silt, puddle-sheen patches, bubble pits, drag streaks.
static func _paint_mud(size: int) -> Image:
	var large := _noise_bytes(2323, 0.014, size)
	var fine := _noise_bytes(2424, 0.07, size)
	var data := PackedByteArray()
	data.resize(size * size * 3)
	for y in size:
		for x in size:
			var i := y * size + x
			var streak := sin((float(x) * 0.22
				+ float(large[i]) * 0.16)) * 0.5 + 0.5
			var t := clampf(float(large[i]) / 255.0 * 0.5
				+ float(fine[i]) / 255.0 * 0.35 + streak * 0.18 - 0.08,
				0.0, 1.0)
			var col := _lerp3(Color(0.13, 0.10, 0.07),
				Color(0.26, 0.20, 0.14), Color(0.42, 0.34, 0.24), t)
			if large[i] > 205:  # standing-water sheen patch (lighter, cooler)
				col = col.lerp(Color(0.36, 0.38, 0.36),
					clampf((float(large[i]) - 205.0) / 50.0, 0.0, 0.55))
			data[i * 3] = int(col.r * 255.0)
			data[i * 3 + 1] = int(col.g * 255.0)
			data[i * 3 + 2] = int(col.b * 255.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4141
	for k in int(size * size * 2 / float(256)):  # pits + embedded grit
		var x := rng.randi_range(0, size - 1)
		var y := rng.randi_range(0, size - 1)
		var r := rng.randi_range(1, 3)
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if dx * dx + dy * dy <= r * r:
					_blend_px(data, size, x + dx, y + dy,
						Color(0.09, 0.07, 0.05), 0.8)
	return _img_from(data, size)


static func _paint_bark(size: int) -> Image:
	var warp := _noise_bytes(2020, 0.03, size)
	var fine := _noise_bytes(2121, 0.14, size)
	var data := PackedByteArray()
	data.resize(size * size * 3)
	for y in size:
		for x in size:
			var i := y * size + x
			# Vertical fissures: ridged sine warped sideways by noise.
			var fiss := absf(sin((float(x) + float(warp[i]) * 0.22) * 0.32))
			var t := clampf(pow(fiss, 0.6) * 0.75 + float(fine[i]) / 255.0 * 0.4 - 0.1, 0.0, 1.0)
			t *= 0.45 + 0.55 * smoothstep(0.0, 0.38, fiss)  # reelB AO crack cores
			var col := _lerp3(Color(0.10, 0.07, 0.045), Color(0.30, 0.20, 0.12),
				Color(0.48, 0.36, 0.24), t)
			data[i * 3] = int(col.r * 255.0)
			data[i * 3 + 1] = int(col.g * 255.0)
			data[i * 3 + 2] = int(col.b * 255.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 888
	for k in int(size * size * 3 / float(512)):  # moss in the fissures
		_blend_px(data, size, rng.randi_range(0, size - 1), rng.randi_range(0, size - 1),
			Color(0.16, 0.32, 0.12), 0.45)
	return _img_from(data, size)


static func _paint_leaves(size: int, alpha_cards: bool) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = 999
	if alpha_cards:
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for k in int(size * size * 5 / float(256)):
			var cx := rng.randi_range(0, size - 1)
			var cy := rng.randi_range(0, size - 1)
			var rx := rng.randi_range(4, 9)
			var ry := rng.randi_range(2, 4)
			var ang := rng.randf() * TAU
			var t := rng.randf()
			var col := _lerp3(Color(0.05, 0.15, 0.04), Color(0.13, 0.34, 0.10),
				Color(0.34, 0.52, 0.18), t)
			for dy in range(-ry - 2, ry + 3):
				for dx in range(-rx - 2, rx + 3):
					var lx := cos(ang) * dx + sin(ang) * dy
					var ly := -sin(ang) * dx + cos(ang) * dy
					var ell := (lx * lx) / float(rx * rx) + (ly * ly) / float(ry * ry)
					if ell <= 1.0:
						# Alpha-mask leaf slits (reelB): narrow cuts
						# between leaflets + centre vein gap, so cards
						# read as fronds, not solid blobs, against sky.
						var slit := absf(fposmod(lx * 0.42 + 0.5, 1.0) - 0.5)
						if slit < 0.07 and ell > 0.18:
							continue
						if absf(ly) < 0.35 and lx > 0.0:
							continue
						var px := ((cx + dx) % size + size) % size
						var py := ((cy + dy) % size + size) % size
						# Sunlit tip / shaded base gradient per leaflet.
						var shade := 0.78 + 0.34 * clampf(lx / float(rx) * 0.5 + 0.5, 0.0, 1.0)
						img.set_pixel(px, py, Color(col.r * shade,
							col.g * shade, col.b * shade, 1.0))
		return img
	var data := PackedByteArray()
	data.resize(size * size * 3)
	var bg := Color(0.04, 0.11, 0.035)
	for i in size * size:
		data[i * 3] = int(bg.r * 255.0)
		data[i * 3 + 1] = int(bg.g * 255.0)
		data[i * 3 + 2] = int(bg.b * 255.0)
	for k in int(size * size * 6 / float(512)):
		var cx := rng.randi_range(0, size - 1)
		var cy := rng.randi_range(0, size - 1)
		var rx := rng.randi_range(4, 10)
		var ry := rng.randi_range(2, 5)
		var ang := rng.randf() * TAU
		var col := _lerp3(Color(0.06, 0.17, 0.05), Color(0.15, 0.37, 0.11),
			Color(0.38, 0.55, 0.20), rng.randf())
		for dy in range(-ry - 2, ry + 3):
			for dx in range(-rx - 2, rx + 3):
				var lx := cos(ang) * dx + sin(ang) * dy
				var ly := -sin(ang) * dx + cos(ang) * dy
				var e := (lx * lx) / float(rx * rx) + (ly * ly) / float(ry * ry)
				if e <= 1.0:
					var slit2 := absf(fposmod(lx * 0.42 + 0.5, 1.0) - 0.5)
					var cc := col.darkened(e * 0.35)
					if slit2 < 0.08 and e > 0.15:
						cc = cc.darkened(0.55)  # reelB slit AO between leaflets
					_blend_px(data, size, cx + dx, cy + dy, cc, 0.92)
	return _img_from(data, size)


static func _paint_thatch(size: int) -> Image:
	var fine := _noise_bytes(2323, 0.15, size)
	var data := PackedByteArray()
	data.resize(size * size * 3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1010
	for y in size:
		for x in size:
			var i := y * size + x
			var t := clampf(float(fine[i]) / 255.0 * 0.7
				+ sin(float(x) * 1.7) * 0.12 + 0.12, 0.0, 1.0)
			var col := _lerp3(Color(0.34, 0.26, 0.13), Color(0.55, 0.44, 0.24),
				Color(0.72, 0.60, 0.36), t)
			if y % int(size / 6.0) < 4:
				col = col.darkened(0.38)   # layer shadow line
			data[i * 3] = int(col.r * 255.0)
			data[i * 3 + 1] = int(col.g * 255.0)
			data[i * 3 + 2] = int(col.b * 255.0)
	for k in int(size * size * 16 / float(512)):  # individual straw strokes
		var x := rng.randi_range(0, size - 1)
		var y := rng.randi_range(0, size - 1)
		var col := Color(0.78, 0.66, 0.40) if rng.randf() > 0.5 else Color(0.28, 0.21, 0.10)
		for j in rng.randi_range(6, 16):
			_blend_px(data, size, x + int(j / 6.0), y + j, col, 0.6)
	return _img_from(data, size)


## Soft radial sprite (smoke / firefly / pollen billboards).
static func _paint_soft_dot(size: int) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := size / 2.0
	for y in size:
		for x in size:
			var d := Vector2(x - c, y - c).length() / c
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
	return img


## Paint one kind at its tier size (hero 1024 / standard 512).
static func _paint_kind(kind: String) -> Image:
	match kind:
		"grass": return _paint_grass(HERO_TEX_SIZE)
		"dirt": return _paint_dirt(HERO_TEX_SIZE)
		"cobble": return _paint_cobble(HERO_TEX_SIZE)
		"stone": return _paint_stone_blocks(HERO_TEX_SIZE)
		"wood": return _paint_wood(HERO_TEX_SIZE)
		"shingle": return _paint_shingles(HERO_TEX_SIZE)
		"plaster": return _paint_plaster(TEX_SIZE)
		"rock": return _paint_rock(TEX_SIZE)
		"sand": return _paint_sand(TEX_SIZE)
		"gravel": return _paint_gravel(TEX_SIZE)
		"mud": return _paint_mud(TEX_SIZE)
		"bark": return _paint_bark(TEX_SIZE)
		"leaves": return _paint_leaves(TEX_SIZE, false)
		"leaf_cards": return _paint_leaves(TEX_SIZE, true)
		"thatch": return _paint_thatch(TEX_SIZE)
		"soft_dot": return _paint_soft_dot(64)
	push_warning("WorldVisuals: unknown texture kind " + kind)
	return _paint_grass(64)


static func texture(kind: String) -> Texture2D:
	if _tex_cache.has(kind):
		return _tex_cache[kind]
	# Shipped PNG cache (assets/textures/<kind>.png, written by
	# export_textures) loads in milliseconds; procedural generation is
	# the fallback so the module works with no assets at all.
	var png_path := "res://assets/textures/" + kind + ".jpg"
	if not ResourceLoader.exists(png_path):
		png_path = "res://assets/textures/" + kind + ".png"
	if ResourceLoader.exists(png_path):
		var loaded: Texture2D = load(png_path)
		if loaded:
			# Shipped .import files have mipmaps/generate=false while the
			# materials request LINEAR_WITH_MIPMAPS_ANISOTROPIC: without a
			# mip chain, path/plaza/ground minify-alias into bright white
			# horizontal striping. Re-upload once with mipmaps generated.
			var limg := loaded.get_image()
			if limg:
				limg = limg.duplicate()
				if limg.get_format() != Image.FORMAT_RGB8 \
						and limg.get_format() != Image.FORMAT_RGBA8:
					limg.convert(Image.FORMAT_RGBA8)
				limg.generate_mipmaps()
				var ltex := ImageTexture.create_from_image(limg)
				_tex_cache[kind] = ltex
				_tex_cache[kind + "_img"] = limg
				return ltex
			_tex_cache[kind] = loaded
			_tex_cache[kind + "_img"] = loaded.get_image()
			return loaded
	var img := _paint_kind(kind)
	var tex := _finish_image(img)
	_tex_cache[kind] = tex
	_tex_cache[kind + "_img"] = img
	return tex


## Save every procedural texture as PNG under assets/textures/ (optional;
## the game does not need the files — textures regenerate in code).
static func export_textures(dir_path: String = "res://assets/textures") -> int:
	var kinds := ["grass", "dirt", "cobble", "plaster", "stone", "wood",
		"shingle", "rock", "sand", "gravel", "mud", "bark", "leaves",
		"leaf_cards", "thatch"]
	var written := 0
	for kind in kinds:
		# Paint fresh: texture() would just re-save the shipped files.
		var img := _paint_kind(kind)
		if kind == "leaf_cards":
			if img.save_png(dir_path + "/" + kind + ".png") == OK:
				written += 1
		elif img.save_jpg(dir_path + "/" + kind + ".jpg", 0.92) == OK:
			written += 1
		if kind != "leaf_cards":
			var nimg := _make_normal_image(img, 1.0)
			var nsize := maxi(256, img.get_width() / 2)
			nimg.resize(nsize, nsize, Image.INTERPOLATE_BILINEAR)
			if nimg.save_png(dir_path + "/" + kind + "_n.png") == OK:
				written += 1
	return written


# ------------------------------------------------------------- materials ---
static func _make_mat(key: String, kind: String, tint: Color, uv_scale: float,
		rough: float, normal_strength: float = 0.0) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = texture(kind)
	m.albedo_color = tint
	m.roughness = rough
	m.metallic = 0.0
	# Default metallic_specular 0.5 puts a white sun sheen on flat matte
	# ground/path/plaza at grazing angles (washed-white look). Matte = low.
	m.metallic_specular = 0.16
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.set("texture_repeat", 1)  # TEXTURE_REPEAT_ENABLED (enum absent in 4.3)
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	if normal_strength > 0.0:
		m.normal_enabled = true
		m.normal_texture = _normal_texture(kind, _tex_cache[kind + "_img"], normal_strength)
		m.normal_scale = clampf(normal_strength, 0.2, 0.55)  # >0.55 sparkles/stripes at low sun (dusk moire)
	_mat_cache[key] = m
	return m


## uv_scale = texture tiles across the mesh UV 0..1. For a ground disc/box
## whose UV spans the whole island, 28-40 gives ~3 m per tile (detailed,
## no visible repeat at play distance). For chunk boxes (40 m) use ~13.
## Real PBR set from assets/kavex/textures (Poly Haven CC0, via kavex
## gamedev-resources): diffuse + OpenGL normal + roughness map at
## proper texel scale. Falls back to the painted texture if missing.
static func _pbr_mat(key: String, set_name: String, tint: Color,
		uv_scale: float) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var base := "res://assets/kavex/textures/%s/%s" % [set_name, set_name]
	if not ResourceLoader.exists(base + "_diff_512.jpg"):
		return _make_mat(key, "grass" if set_name == "grass_ground" else "dirt",
			tint, uv_scale, 0.96, 0.55)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(base + "_diff_512.jpg")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load(base + "_nor_gl_512.jpg")
	m.normal_scale = 0.55
	m.roughness = 1.0
	m.roughness_texture = load(base + "_rough_512.jpg")
	m.metallic = 0.0
	m.metallic_specular = 0.16
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.set("texture_repeat", 1)
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	_mat_cache[key] = m
	return m


static func ground_material(tint: Color = Color(0.94, 0.97, 0.84), uv_scale: float = 30.0) -> StandardMaterial3D:
	return _pbr_mat("ground_pbr_%s_%f" % [tint.to_html(), uv_scale], "grass_ground", tint, uv_scale)


static func path_material(tint: Color = Color(0.84, 0.74, 0.60), uv_scale: float = 6.0) -> StandardMaterial3D:
	return _pbr_mat("path_pbr_%s_%f" % [tint.to_html(), uv_scale], "cliff_side", tint, uv_scale)


static func cobble_material(tint: Color = Color(0.90, 0.86, 0.78), uv_scale: float = 5.0) -> StandardMaterial3D:
	return _pbr_mat("cobble_pbr_%s_%f" % [tint.to_html(), uv_scale], "cliff_side", tint, uv_scale)


static func plaster_material(tint: Color = Color.WHITE, uv_scale: float = 1.6) -> StandardMaterial3D:
	return _make_mat("plaster_%s_%f" % [tint.to_html(), uv_scale], "plaster", tint, uv_scale, 0.94, 0.5)


static func stone_material(tint: Color = Color.WHITE, uv_scale: float = 1.8) -> StandardMaterial3D:
	return _make_mat("stone_%s_%f" % [tint.to_html(), uv_scale], "stone", tint, uv_scale, 0.92, 1.2)


static func wood_material(tint: Color = Color.WHITE, uv_scale: float = 1.4) -> StandardMaterial3D:
	return _make_mat("wood_%s_%f" % [tint.to_html(), uv_scale], "wood", tint, uv_scale, 0.85, 0.8)


static func shingle_material(tint: Color = Color(0.72, 0.42, 0.34), uv_scale: float = 2.2) -> StandardMaterial3D:
	return _make_mat("shingle_%s_%f" % [tint.to_html(), uv_scale], "shingle", tint, uv_scale, 0.9, 1.1)


static func rock_material(tint: Color = Color.WHITE, uv_scale: float = 1.6) -> StandardMaterial3D:
	return _make_mat("rock_%s_%f" % [tint.to_html(), uv_scale], "rock", tint, uv_scale, 0.97, 1.3)


static func sand_material(tint: Color = Color.WHITE, uv_scale: float = 8.0) -> StandardMaterial3D:
	return _make_mat("sand_%s_%f" % [tint.to_html(), uv_scale], "sand", tint, uv_scale, 0.99, 0.6)


static func gravel_material(tint: Color = Color.WHITE, uv_scale: float = 7.0) -> StandardMaterial3D:
	return _make_mat("gravel_%s_%f" % [tint.to_html(), uv_scale], "gravel", tint, uv_scale, 0.97, 0.8)


## Wet mud: low roughness so banks catch a specular sheen.
static func mud_material(tint: Color = Color.WHITE, uv_scale: float = 6.0) -> StandardMaterial3D:
	var m := _make_mat("mud_%s_%f" % [tint.to_html(), uv_scale], "mud", tint, uv_scale, 0.42, 0.45)
	m.metallic_specular = 0.55
	return m


static func bark_material(tint: Color = Color.WHITE, uv_scale: float = 1.2) -> StandardMaterial3D:
	return _make_mat("bark_%s_%f" % [tint.to_html(), uv_scale], "bark", tint, uv_scale, 0.98, 1.4)


static func thatch_material(tint: Color = Color.WHITE, uv_scale: float = 2.0) -> StandardMaterial3D:
	return _make_mat("thatch_%s_%f" % [tint.to_html(), uv_scale], "thatch", tint, uv_scale, 0.99, 0.9)


## Opaque leaf canopy (bushes / hero-tree crowns). Never see-through.
static func leaf_material(tint: Color = Color.WHITE, uv_scale: float = 2.4) -> StandardMaterial3D:
	var m := _make_mat("leaf_%s_%f" % [tint.to_html(), uv_scale], "leaves", tint, uv_scale, 0.95, 0.6)
	# Subsurface fake (reelB): backlight wrap = sun through leaves.
	m.backlight_enabled = true
	m.backlight = Color(0.30, 0.48, 0.14)
	return m


## Alpha-scissor leaf cards (ferns / reed fronds). Scissor = no sorting
## artefacts, still opaque-looking, cheap in Compatibility.
static func leaf_card_material(tint: Color = Color.WHITE) -> StandardMaterial3D:
	var key := "leafcard_" + tint.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = texture("leaf_cards")
	m.albedo_color = tint
	m.roughness = 0.95
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.62 if leaves_fast else 0.45
	m.cull_mode = BaseMaterial3D.CULL_BACK if leaves_fast \
		else BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# Subsurface fake (reelB): backlit fronds glow yellow-green.
	m.backlight_enabled = true
	m.backlight = Color(0.36, 0.55, 0.16)
	_mat_cache[key] = m
	return m


static func window_material(night: bool) -> StandardMaterial3D:
	var key := "window_night" if night else "window_day"
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	if night:
		m.albedo_color = Color(1.0, 0.72, 0.34)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.62, 0.26)
		m.emission_energy_multiplier = 2.2
		m.roughness = 0.4
	else:
		m.albedo_color = Color(0.16, 0.24, 0.32)
		m.metallic = 0.55
		m.roughness = 0.18
	_mat_cache[key] = m
	return m


## Ready-made house/palace palette. Keys: plaster, plaster_warm, plaster_rose,
## stone, stone_dark, timber (dark beams), wood, door, roof_red, roof_brown,
## roof_slate, roof_green, thatch, cobble, window_day, window_night.
static func building_materials() -> Dictionary:
	return {
		"plaster": plaster_material(),
		"plaster_warm": plaster_material(Color(1.04, 0.95, 0.80)),
		"plaster_rose": plaster_material(Color(1.04, 0.86, 0.78)),
		"stone": stone_material(),
		"stone_dark": stone_material(Color(0.66, 0.63, 0.58)),
		"timber": wood_material(Color(0.52, 0.38, 0.28)),
		"wood": wood_material(),
		"door": wood_material(Color(0.66, 0.46, 0.32), 0.9),
		"roof_red": shingle_material(Color(0.78, 0.40, 0.30)),
		"roof_brown": shingle_material(Color(0.62, 0.46, 0.36)),
		"roof_slate": shingle_material(Color(0.46, 0.50, 0.56)),
		"roof_green": shingle_material(Color(0.40, 0.58, 0.44)),
		"thatch": thatch_material(),
		"cobble": cobble_material(),
		"window_day": window_material(false),
		"window_night": window_material(true),
	}


static func cloud_material() -> StandardMaterial3D:
	if _mat_cache.has("cloud"):
		return _mat_cache["cloud"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.96, 0.97, 0.99, 0.88)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = -1
	m.roughness = 1.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.emission_enabled = true
	m.emission = Color(0.92, 0.94, 0.98)
	m.emission_energy_multiplier = 0.14
	m.disable_fog = false
	_mat_cache["cloud"] = m
	return m


# ------------------------------------------------------- environment tune --
## Aerial-perspective grade matching the references: warm sun, blue-warm
## fog so distance melts instead of ending, filmic tonemap at honest
## exposure (the old 0.66 exposure + 0.62 sun is why noon looked murky),
## mild glow for windows/fireflies (Compatibility-safe), soft 2-split
## shadows sized for UHD. Call once after creating env + sun; day/night
## code can keep driving sun energy/colour afterwards.
static func apply_environment(env: Environment, sun: DirectionalLight3D) -> void:
	# GI bounce fake (reelB): sky-hemisphere ambient (cool sky above,
	# warm ground horizon below via ProceduralSkyMaterial) instead of
	# flat colour; day/night still drives energy/colour tint.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_BG
	env.ambient_light_sky_contribution = 0.85
	env.ambient_light_color = Color(0.78, 0.85, 0.88)
	env.ambient_light_energy = 0.36
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	# Reel3 aerial perspective: bluer fog, exponential curve keeps the
	# near field sharp (~1% at 50 m) while distant islands melt blue
	# (~40% at 300 m, ~65% at 450 m). Sky only partly fogged so the
	# horizon stays luminous instead of washing to fog colour.
	env.fog_light_color = PaletteRef.SKY_HORIZON_DAY  # fog matched to sky horizon
	env.fog_light_energy = 0.95
	env.fog_sun_scatter = 0.35
	env.fog_density = PaletteRef.FOG_DENSITY
	env.fog_sky_affect = PaletteRef.FOG_SKY_AFFECT
	# Reel3 height fog: density pools BELOW the island rim (y=-8), so
	# the cloud sea under the pads thickens without milking the ground.
	env.fog_height = -8.0
	env.fog_height_density = 0.012
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = PaletteRef.TONEMAP_EXPOSURE  # 1.02 washed noon white
	env.tonemap_white = 1.0
	env.adjustment_enabled = true
	env.adjustment_brightness = PaletteRef.ADJUSTMENT_BRIGHTNESS
	env.adjustment_contrast = PaletteRef.ADJUSTMENT_CONTRAST
	env.adjustment_saturation = PaletteRef.ADJUSTMENT_SATURATION  # env muted, skills vivid
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_strength = 0.75
	env.glow_bloom = 0.06
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
		var psm := env.sky.sky_material as ProceduralSkyMaterial
		psm.sky_top_color = PaletteRef.SKY_TOP_DAY
		psm.sky_horizon_color = PaletteRef.SKY_HORIZON_DAY
		psm.sky_curve = 0.09
		psm.ground_bottom_color = Color(0.42, 0.52, 0.68)  # Reel3 cloud-sea haze, not black
		psm.ground_horizon_color = Color(0.62, 0.70, 0.82)
		psm.sun_angle_max = 14.0
		psm.sun_curve = 0.06
	if sun:
		sun.light_color = Color(1.0, 0.90, 0.75)
		sun.light_energy = 1.08
		sun.light_angular_distance = 1.35  # reelB softer shadow penumbra
		sun.shadow_enabled = true
		sun.shadow_opacity = 0.82
		configure_sun_shadow(sun)


# ------------------------------------------------------------- mesh utils --
## Extract the first Mesh from a model scene (for MultiMesh instancing).
## Returns null if the scene has no mesh. Cached.
static func model_mesh(path: String) -> Mesh:
	if _mesh_cache.has(path):
		return _mesh_cache[path]
	var scene: PackedScene = load(path)
	var found: Mesh = null
	if scene:
		var inst := scene.instantiate()
		var stack: Array = [inst]
		while not stack.is_empty() and found == null:
			var node: Node = stack.pop_back()
			if node is MeshInstance3D and (node as MeshInstance3D).mesh:
				found = (node as MeshInstance3D).mesh
			for child in node.get_children():
				stack.append(child)
		inst.free()
	_mesh_cache[path] = found
	return found


## One MultiMesh draw call. transforms: Array[Transform3D],
## colors: Array[Color] or [] (instance tint multiplies the model atlas
## when the material opts into vertex colour — handled by _tinted_mesh).
## vis_end: visibility_range_end for the whole MultiMesh. Scatter
## helpers pass scatter_radius + view_distance: the range is measured
## from the node origin, so this culls the batch only once the camera
## is view_distance beyond the nearest possible instance.
static func _add_multimesh(parent: Node, mesh: Mesh, transforms: Array,
		colors: Array = [], cast_shadow: bool = true,
		vis_end: float = 0.0) -> MultiMeshInstance3D:
	if mesh == null or transforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	if not colors.is_empty():
		mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if not colors.is_empty():
			mm.set_instance_color(i, colors[i % colors.size()])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_end > 0.0:
		mmi.visibility_range_end = vis_end
		mmi.visibility_range_end_margin = 10.0
	parent.add_child(mmi)
	return mmi


## Duplicate a model mesh with its material set to multiply instance colour,
## so per-tree tint variation works on the shared atlas texture.
static func _tinted_mesh(path: String) -> Mesh:
	var key := path + "#tinted"
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var src := model_mesh(path)
	if src == null:
		_mesh_cache[key] = null
		return null
	var mesh := src.duplicate() as Mesh
	for s in mesh.get_surface_count():
		var mat := mesh.surface_get_material(s)
		if mat is StandardMaterial3D:
			var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			dup.vertex_color_use_as_albedo = true
			dup.metallic = 0.0  # Kenney glTFs ship metallic=1 (candy shine)
			dup.roughness = 0.95
			dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			mesh.surface_set_material(s, dup)
	_mesh_cache[key] = mesh
	return mesh


static func _avoided(pos: Vector3, avoid: Array) -> bool:
	for a in avoid:
		if a is Rect2:
			if (a as Rect2).has_point(Vector2(pos.x, pos.z)):
				return true
		elif a is Dictionary:
			var d: Dictionary = a
			var c: Vector3 = d.get("pos", Vector3.ZERO)
			var r: float = d.get("radius", 4.0)
			if Vector2(pos.x - c.x, pos.z - c.z).length() < r:
				return true
	return false


static func _xf(pos: Vector3, rot_y: float, scale_v: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rot_y).scaled(scale_v), pos)


# ---------------------------------------------------------------- forest ---
## Species already in the project (all CC0 — see CREDITS-world-visuals.md).
## scale = world height multiplier (models are ~1.1-1.7 units tall, dead
## tree ~5). weight = relative frequency. tint = instance colour range
## (dark, desaturated — the anti-candy fix).
const SPECIES := [
	{"path": "res://assets/kaykit/nature/tree_single_A.gltf", "weight": 22.0,
		"smin": 5.8, "smax": 8.3, "col": 0.7, "xz": 1.0},
	{"path": "res://assets/kaykit/nature/tree_single_B.gltf", "weight": 22.0,
		"smin": 5.8, "smax": 8.3, "col": 0.7, "xz": 1.0},
	{"path": "res://assets/props/trees_A_medium.gltf", "weight": 14.0,
		"smin": 4.6, "smax": 6.5, "col": 0.8, "xz": 0.5},
	{"path": "res://assets/props/trees_B_medium.gltf", "weight": 14.0,
		"smin": 5.1, "smax": 7.3, "col": 0.8, "xz": 0.5},
	{"path": "res://assets/props/trees_A_large.gltf", "weight": 8.0,
		"smin": 9.7, "smax": 12.9, "col": 0.9, "xz": 0.35},
	{"path": "res://assets/props/trees_B_large.gltf", "weight": 8.0,
		"smin": 7.7, "smax": 10.3, "col": 0.9, "xz": 0.4},
	{"path": "res://assets/floor2/kenney-nature-kit/tree_pineTallA.glb", "weight": 7.0,
		"smin": 6.5, "smax": 9.2, "col": 0.7, "xz": 1.0},
	{"path": "res://assets/floor2/kenney-nature-kit/tree_pineRoundA.glb", "weight": 5.0,
		"smin": 5.1, "smax": 7.3, "col": 0.7, "xz": 1.0},
	{"path": "res://assets/floor2/kenney-nature-kit/tree_default_fall.glb", "weight": 2.0,
		"smin": 4.1, "smax": 5.6, "col": 0.8, "xz": 1.0},
	{"path": "res://assets/floor2/kenney-nature-kit/tree_oak_fall.glb", "weight": 1.2,
		"smin": 4.9, "smax": 6.9, "col": 0.8, "xz": 1.0},
	{"path": "res://assets/floor2/kaykit-halloween-bits/tree_dead_large.gltf", "weight": 1.0,
		"smin": 1.2, "smax": 1.6, "col": 0.6, "xz": 1.0},
]


static func _pick_species(rng: RandomNumberGenerator) -> Dictionary:
	var total := 0.0
	for sp in SPECIES:
		total += float(sp["weight"])
	var roll := rng.randf() * total
	for sp in SPECIES:
		roll -= float(sp["weight"])
		if roll <= 0.0:
			return sp
	return SPECIES[0]


## Tree tint: deep forest greens with warm/cool drift, never neon.
static func _tree_tint(rng: RandomNumberGenerator) -> Color:
	# Wide per-instance range (lane K): neighbouring pines must not read
	# as one stamped cone army — value, warmth and a rare sun-gold tree.
	var v := rng.randf_range(0.30, 0.60)
	var warm := rng.randf_range(-0.09, 0.17)
	if rng.randf() < 0.06:
		warm += 0.22
		v *= 1.08
	# Atlas greens are mint; push red up / blue down to land in deep forest.
	return Color(v * (1.20 + warm), v, v * (0.52 - warm * 0.35))


## Dense clumped forest + undergrowth. One draw call per species present
## (<=11) + ~6 undergrowth calls, regardless of tree count.
## density 1.0 ≈ 1 tree / 55 m² before clumping (radius 60 ≈ 200 trees,
## capped 260). avoid_rects: Array of Rect2 (world XZ) and/or
## {"pos": Vector3, "radius": float}. Returns collider dicts
## {"pos": Vector3, "radius": float} in world space (parent assumed at
## origin or centre given in parent space — colliders use centre space).
## unique_mix: fraction of trees from the procedural unique-tree system
## (scripts/unique_trees.gd — every tree seeded by position, <=12 draws);
## the rest are the CC0 species below as hero accents. Default 0.75 keeps
## the forest mostly unique without losing the modelled trees; 1.0 is a
## full replacement (forest tree draws <=12), 0.0 is the legacy forest.
## season_name: "" leaves the current unique-tree season untouched.
static func scatter_forest(parent: Node, centre: Vector3, radius: float,
		seed_v: int, density: float = 1.0, avoid_rects: Array = [],
		unique_mix: float = 0.75, season_name: String = "",
		height_fn := Callable()) -> Array:
	_ensure_batcher(parent)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var colliders: Array = []
	var target := clampi(int(PI * radius * radius / 55.0 * density), 0, 260)
	var placed: Array = []
	var mix := clampf(unique_mix, 0.0, 1.0)
	if mix > 0.0 and target > 0:
		colliders.append_array(UT.scatter_unique_forest(parent, centre,
			radius, seed_v + 101, density, avoid_rects, height_fn,
			season_name, int(round(float(target) * mix))))
		for c in colliders:
			placed.append(c["pos"])
	target = int(round(float(target) * (1.0 - mix)))
	# Cluster centres: real forests clump, with clearings between.
	var clusters: Array = []
	var cluster_count := maxi(3, int(target / 9.0))
	for i in cluster_count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius * 0.92
		clusters.append(centre + Vector3(cos(a) * r, 0, sin(a) * r))
	var per_species: Dictionary = {}
	var proxy_xf := {}  # shadow-proxy kind -> transforms (perf round 3)
	var attempts := 0
	while placed.size() < target and attempts < target * 14:
		attempts += 1
		var c: Vector3 = clusters[rng.randi_range(0, clusters.size() - 1)]
		var spread := radius * rng.randf_range(0.10, 0.24)
		var pos := c + Vector3(rng.randfn(0.0, spread), 0, rng.randfn(0.0, spread))
		pos.y = centre.y
		if Vector2(pos.x - centre.x, pos.z - centre.z).length() > radius:
			continue
		if _avoided(pos, avoid_rects):
			continue
		var too_close := false
		for q in placed:
			if (q as Vector3).distance_squared_to(pos) < 16.0:  # ~4 m spacing (real tree scale)
				too_close = true
				break
		if too_close:
			continue
		placed.append(pos)
		var sp := _pick_species(rng)
		var s := rng.randf_range(float(sp["smin"]), float(sp["smax"]))
		var squash := rng.randf_range(0.80, 1.24)
		var xz := float(sp.get("xz", 1.0)) * rng.randf_range(0.88, 1.14)
		# Slight lean breaks the stamped-cone read (rotation variation).
		var lean := Basis(Vector3.RIGHT, rng.randf_range(-0.035, 0.035)) \
			* Basis(Vector3.BACK, rng.randf_range(-0.035, 0.035))
		var yaw := rng.randf() * TAU
		var xf := Transform3D(lean * Basis(Vector3.UP, yaw)
			.scaled(Vector3(s * xz, s * squash, s * xz)), pos)
		var path: String = sp["path"]
		if not per_species.has(path):
			per_species[path] = {"xf": [], "col": []}
		per_species[path]["xf"].append(xf)
		per_species[path]["col"].append(_tree_tint(rng))
		colliders.append({"pos": pos, "radius": float(sp["col"])})
		# Shadow proxy sizing: kit models are ~1.2 units tall (dead
		# tree ~5.1) with s as height multiplier; LOD proxy mesh is
		# unit height, canopy radius UT.CANOPY_R[kind].
		var kind := "dead" if "dead" in path else \
			("pine" if "pine" in path else "oak")
		var ph := s * (5.0 if kind == "dead" else 1.2 * squash)
		var pw := s * (2.0 if kind == "dead" else xz * 1.1)
		var pxz := pw / (2.0 * float(UT.CANOPY_R[kind]))
		if not proxy_xf.has(kind):
			proxy_xf[kind] = []
		proxy_xf[kind].append(Transform3D(
			Basis(Vector3.UP, yaw).scaled(Vector3(pxz, ph, pxz)), pos))
	for path in per_species:
		# Perf round 3: kit trees never cast detailed; <=3 shadow-only
		# LOD proxies replace ~11 species MultiMeshes x 2 shadow splits.
		_add_multimesh(parent, _tinted_mesh(path),
			per_species[path]["xf"], per_species[path]["col"], false,
			radius + 240.0)
	for kind in proxy_xf:
		var proxy := _add_multimesh(parent, UT.lod_mesh(kind),
			proxy_xf[kind], [], true, radius + 240.0)
		if proxy:
			proxy.cast_shadow = \
				GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			proxy.name = "KitTreeShadowProxy_" + kind
			proxy.set_meta("wv_tuned", true)
	_scatter_undergrowth(parent, centre, radius, rng, density, avoid_rects, placed, colliders)
	return colliders


## Full unique-tree forest + undergrowth (no CC0 species layer).
## Same contract as scatter_forest; forest tree draws <=12 detailed
## (+ <=6 far LOD, range-swapped). See scripts/unique_trees.gd.
static func scatter_forest_unique(parent: Node, centre: Vector3,
		radius: float, seed_v: int, density: float = 1.0,
		avoid_rects: Array = [], height_fn := Callable(),
		season_name: String = "") -> Array:
	_ensure_batcher(parent)
	var colliders: Array = UT.scatter_unique_forest(parent, centre, radius,
		seed_v, density, avoid_rects, height_fn, season_name)
	var placed: Array = []
	for c in colliders:
		placed.append(c["pos"])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v + 777
	_scatter_undergrowth(parent, centre, radius, rng, density, avoid_rects,
		placed, colliders)
	return colliders


## Live seasonal tint for every unique tree (spring/summer/autumn/winter):
## autumn patchwork, winter snow + bare deciduous canopy, pine stays green.
static func set_forest_season(season_name: String) -> void:
	UT.set_season(season_name)


## Bushes, ferns, fallen logs, mushrooms, rocks, flower drifts — the layer
## that stops a forest reading as cones on a lawn.
static func _scatter_undergrowth(parent: Node, centre: Vector3, radius: float,
		rng: RandomNumberGenerator, density: float, avoid: Array,
		tree_pos: Array, colliders: Array) -> void:
	# Bushes: flattened leaf-textured spheres, instance-tinted.
	var bush_mesh := SphereMesh.new()
	bush_mesh.radius = 0.85
	bush_mesh.height = 1.7
	bush_mesh.radial_segments = 10
	bush_mesh.rings = 6
	bush_mesh.material = leaf_material()
	var bx: Array = []
	var bc: Array = []
	var bush_n := clampi(int(radius * radius * 0.035 * density), 0, 240)
	# Poisson-disk bushes (reelB): blue-noise spacing, no clump copies;
	# per-instance non-uniform scale + hue drift so none repeat.
	var bush_pts := ReelB.poisson_disc(centre, radius, 2.6, bush_n, rng, avoid)
	var ao_pos: Array = []
	var ao_rad: Array = []
	for pos in bush_pts:
		var s := rng.randf_range(0.55, 1.5)
		bx.append(_xf(pos + Vector3(0, 0.42 * s, 0), rng.randf() * TAU,
			Vector3(s * rng.randf_range(0.8, 1.25),
				s * rng.randf_range(0.5, 0.85),
				s * rng.randf_range(0.8, 1.25))))
		bc.append(_tree_tint(rng).lightened(rng.randf_range(0.0, 0.12)))
		ao_pos.append(pos)
		ao_rad.append(1.15 * s)
	# Ferns/plants (reelB): Poisson-disk placement (min 1.7 m, blue
	# noise) split over 3 frond variants, each instance unique scale/
	# squash/yaw/tint — no stamped copies. +2 draws total.
	var fern_n := clampi(int(radius * radius * 0.05 * density), 0, 320)
	var fern_pts := ReelB.poisson_disc(centre, radius, 1.7, fern_n, rng, avoid)
	var fx: Array = [[], [], []]
	var fc: Array = [[], [], []]
	for pos in fern_pts:
		# Bias a share toward trunks is lost with pure Poisson; keep
		# blue noise (clearings read natural) and vary everything else.
		var s := rng.randf_range(0.85, 1.9)
		var v := rng.randi_range(0, 2)
		fx[v].append(_xf(pos, rng.randf() * TAU,
			Vector3(s * rng.randf_range(0.75, 1.3),
				s * rng.randf_range(0.7, 1.25),
				s * rng.randf_range(0.75, 1.3))))
		var warm := rng.randf_range(-0.10, 0.16)
		fc[v].append(Color(0.78 + warm, 1.0, 0.76 - warm * 0.5)
			* rng.randf_range(0.62, 1.08))
	for v in 3:
		_add_multimesh(parent, _fern_mesh(v), fx[v], fc[v], false,
			radius + 72.0)
	# Contact AO (reelB): soft discs under bushes + tree bases, 1 draw.
	for tp in tree_pos:
		ao_pos.append(tp)
		ao_rad.append(rng.randf_range(1.5, 2.3))
	ReelB.contact_ao(parent, ao_pos, ao_rad, 0.40)
	# Fallen logs (bark cylinders lying down) + colliders.
	var log_mesh := CylinderMesh.new()
	log_mesh.top_radius = 0.30
	log_mesh.bottom_radius = 0.36
	log_mesh.height = 3.4
	log_mesh.radial_segments = 9
	log_mesh.material = bark_material()
	var lx: Array = []
	var log_n := clampi(int(radius * 0.16 * density), 0, 26)
	for i in log_n:
		var pos := _disc_point(rng, centre, radius, [])
		if _avoided(pos, avoid):
			continue
		var basis := Basis(Vector3.UP, rng.randf() * TAU) \
			* Basis(Vector3.RIGHT, PI / 2.0)
		var s := rng.randf_range(0.8, 1.5)
		lx.append(Transform3D(basis.scaled(Vector3(s, s, s)),
			pos + Vector3(0, 0.30 * s, 0)))
		colliders.append({"pos": pos, "radius": 0.9 * s})
	# Fallen logs lie flat under canopy: cast off (shadow blob invisible).
	_add_multimesh(parent, log_mesh, lx, [], false, radius + 150.0)
	# Mushroom clusters at tree feet.
	var mush := _tinted_mesh("res://assets/floor2/kenney-nature-kit/mushroom_redTall.glb")
	if mush:
		var mx: Array = []
		for i in clampi(int(radius * 0.5 * density), 0, 90):
			var pos := _disc_point(rng, centre, radius, tree_pos)
			if _avoided(pos, avoid):
				continue
			var s := rng.randf_range(1.4, 2.6)
			mx.append(_xf(pos, rng.randf() * TAU, Vector3(s, s, s)))
		_add_multimesh(parent, mush, mx, [], false, radius + 60.0)
	# Rocks mixed into the forest floor.
	colliders.append_array(_rock_instances(parent, centre, radius,
		clampi(int(radius * 0.35 * density), 0, 60), rng, avoid))
	# Flower drifts in the clearings.
	scatter_meadow_flowers(parent, centre, radius * 0.9,
		clampi(int(radius * radius * 0.03 * density), 0, 260),
		rng.randi(), avoid)


static func _disc_point(rng: RandomNumberGenerator, centre: Vector3,
		radius: float, near: Array) -> Vector3:
	# 60% near a tree (undergrowth hugs trunks), else anywhere in the disc.
	if not near.is_empty() and rng.randf() < 0.6:
		var base: Vector3 = near[rng.randi_range(0, near.size() - 1)]
		var a := rng.randf() * TAU
		var r := rng.randf_range(1.2, 4.2)
		return Vector3(base.x + cos(a) * r, centre.y, base.z + sin(a) * r)
	var a2 := rng.randf() * TAU
	var r2 := sqrt(rng.randf()) * radius
	return centre + Vector3(cos(a2) * r2, 0, sin(a2) * r2)


static func _vertex_color_mesh(src: Mesh) -> Mesh:
	var mesh := src.duplicate() as Mesh
	for s in mesh.get_surface_count():
		var mat := mesh.surface_get_material(s)
		if mat is StandardMaterial3D:
			var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			dup.vertex_color_use_as_albedo = true
			mesh.surface_set_material(s, dup)
	return mesh


## Crossed-quad fern (3 planes at 60°) with leaf-card texture.
static func _fern_mesh(variant: int = 0) -> Mesh:
	var key := "fern_%d" % variant
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	# 3 frond variants (reelB): plane count / width / height / droop.
	var planes: int = [3, 4, 5][variant]
	var w: float = [0.62, 0.50, 0.74][variant]
	var h: float = [0.85, 1.05, 0.68][variant]
	var droop: float = [0.0, 0.10, 0.20][variant]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in planes:
		var ang := float(k) * PI / float(planes) + float(variant) * 0.37
		var dir := Vector3(cos(ang), 0, sin(ang))
		var corners := [dir * -w, dir * w,
			dir * (w + droop) + Vector3(0, h, 0),
			dir * (-w - droop) + Vector3(0, h, 0)]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uvs[idx])
			st.set_normal(Vector3.UP)
			st.add_vertex(corners[idx])
	var mesh := st.commit()
	mesh.surface_set_material(0, _vertex_color_mat(leaf_card_material()))
	_mesh_cache[key] = mesh
	return mesh


static func _vertex_color_mat(src: StandardMaterial3D) -> StandardMaterial3D:
	var dup := src.duplicate() as StandardMaterial3D
	dup.vertex_color_use_as_albedo = true
	return dup


## Rocks: KayKit rock + Kenney tall rock, instance-tinted greys.
static func _rock_instances(parent: Node, centre: Vector3, radius: float,
		count: int, rng: RandomNumberGenerator, avoid: Array) -> Array:
	var colliders: Array = []
	var paths := ["res://assets/kaykit/nature/rock_single_A.gltf",
		"res://assets/floor2/kenney-nature-kit/rock_tallA.glb"]
	var per: Dictionary = {}
	for i in count:
		var pos := _disc_point(rng, centre, radius, [])
		if _avoided(pos, avoid):
			continue
		var path: String = paths[rng.randi_range(0, paths.size() - 1)]
		var s := rng.randf_range(2.2, 6.0) if path.contains("rock_single") \
			else rng.randf_range(0.9, 2.4)
		if not per.has(path):
			per[path] = {"xf": [], "col": []}
		per[path]["xf"].append(_xf(pos, rng.randf() * TAU,
			Vector3(s, s * rng.randf_range(0.7, 1.25), s)))
		var g := rng.randf_range(0.72, 1.05)
		per[path]["col"].append(Color(g, g * 0.99, g * 0.96))
		if s > 3.4 or (path.contains("rock_tall") and s > 1.6):
			colliders.append({"pos": pos, "radius": 0.42 * s})
	for path in per:
		_add_multimesh(parent, _tinted_mesh(path), per[path]["xf"],
			per[path]["col"], true, radius + 175.0)
	return colliders


static func scatter_rocks(parent: Node, centre: Vector3, radius: float,
		count: int, seed_v: int, avoid_rects: Array = []) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	return _rock_instances(parent, centre, radius, clampi(count, 0, 300), rng, avoid_rects)


## Meadow flowers: thin stems + coloured heads, 2 draw calls.
static func scatter_meadow_flowers(parent: Node, centre: Vector3, radius: float,
		count: int, seed_v: int, avoid_rects: Array = [],
		season: String = "summer") -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	count = clampi(count, 0, 900)
	var stem_mesh := CylinderMesh.new()
	stem_mesh.top_radius = 0.016
	stem_mesh.bottom_radius = 0.024
	stem_mesh.height = 0.42
	stem_mesh.radial_segments = 5
	var stem_mat := StandardMaterial3D.new()
	stem_mat.albedo_color = Color(0.16, 0.34, 0.12)
	stem_mat.roughness = 0.95
	stem_mesh.material = stem_mat
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.058
	head_mesh.height = 0.15
	head_mesh.radial_segments = 8
	head_mesh.rings = 5
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color.WHITE
	head_mat.vertex_color_use_as_albedo = true
	head_mat.roughness = 0.8
	head_mat.emission_enabled = true
	head_mat.emission = Color(0.25, 0.22, 0.2)
	head_mat.emission_energy_multiplier = 0.14
	head_mesh.material = head_mat
	# E4: heads follow the seasonal flower set (spring violets, summer
	# poppies, autumn asters, sparse winter aconite).
	var palette: Array = (SEASON_FLOWERS.get(season,
		SEASON_FLOWERS["summer"]) as Dictionary)["colors"]
	var sx: Array = []
	var hx: Array = []
	var hc: Array = []
	# Drift centres so flowers grow in patches, not confetti.
	var drifts: Array = []
	for i in maxi(2, int(count / 40.0)):
		drifts.append(_disc_point(rng, centre, radius * 0.9, []))
	for i in count:
		var base: Vector3 = drifts[rng.randi_range(0, drifts.size() - 1)]
		var pos := base + Vector3(rng.randfn(0.0, 2.4), 0, rng.randfn(0.0, 2.4))
		pos.y = centre.y
		if _avoided(pos, avoid_rects):
			continue
		var s := rng.randf_range(0.75, 1.45)
		sx.append(_xf(pos + Vector3(0, 0.21 * s, 0), 0.0, Vector3(s, s, s)))
		hx.append(_xf(pos + Vector3(0, 0.45 * s, 0), 0.0, Vector3(s, s * 0.8, s)))
		hc.append(palette[rng.randi_range(0, palette.size() - 1)])
	_add_multimesh(parent, stem_mesh, sx, [], false, radius + 78.0)
	_add_multimesh(parent, head_mesh, hx, hc, false, radius + 78.0)


## One hero tree (town square / village green): a single merged unique
## umbrella tree (real Y-fork branches + pads, seeded — no sphere
## lollipop crowns). Returns the Node3D.
static func hero_tree(parent: Node, pos: Vector3, scale_v: float = 1.0,
		seed_v: int = 1) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	UT.build_merged_unique_forest(root, [{
		"pos": Vector3.ZERO, "species": "ancient", "age": "ancient",
		"height": 10.5 * scale_v, "width": 11.0 * scale_v,
		"depth_ratio": rng.randf_range(0.85, 1.1),
		"lean": rng.randf_range(0.01, 0.05),
		"lean_dir": rng.randf() * TAU, "rot_y": rng.randf() * TAU,
		"value": 1.0, "warm": 0.0, "seed": seed_v * 7919 + 13}])
	# Trunk flare + root mound so it sits in the ground, not on it.
	var mound := MeshInstance3D.new()
	var mm := CylinderMesh.new()
	mm.top_radius = 0.55 * scale_v
	mm.bottom_radius = 1.5 * scale_v
	mm.height = 0.5 * scale_v
	mm.radial_segments = 12
	mm.material = ground_material(Color(0.8, 0.78, 0.7), 3.0)
	mound.mesh = mm
	mound.position.y = 0.18 * scale_v
	root.add_child(mound)
	return root


# ------------------------------------------------------------------ grass --
const GRASS_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform vec4 root_color : source_color = vec4(0.085, 0.21, 0.065, 1.0);
uniform vec4 tip_color : source_color = vec4(0.32, 0.50, 0.17, 1.0);
// Bare-ground colour the far sparse ring melts into (terrain meadow
// mid tone, _paint_grass "mid"): past the grass cutoff the ground
// texture alone reads as the same green, so no bald-earth edge.
uniform vec4 ground_color : source_color = vec4(0.17, 0.36, 0.115, 1.0);
uniform float wind_strength = 0.14;
uniform float wind_speed = 1.7;
varying vec2 blade_uv;
varying vec3 tint;
varying float ground_fade;
void vertex() {
	blade_uv = UV;
	tint = COLOR.rgb;
	vec3 world_pos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	// Distance shrink (grass-chunk rings): tufts grow/shrink smoothly
	// 50-74 m, matching the chunk density cutoff (~78 m), instead of
	// popping at a ring boundary or shimmering as sub-pixel stripes.
	float cam_dist = distance(world_pos, CAMERA_POSITION_WORLD);
	VERTEX.y *= clamp(1.0 - (cam_dist - 50.0) / 24.0, 0.0, 1.0);
	ground_fade = smoothstep(28.0, 68.0, cam_dist) * 0.55;
	float phase = world_pos.x * 0.35 + world_pos.z * 0.27;
	float sway = sin(TIME * wind_speed + phase) + 0.5 * sin(TIME * wind_speed * 2.3 + phase * 1.7);
	float bend = UV.y * UV.y;
	VERTEX.x += sway * wind_strength * bend;
	VERTEX.z += sway * wind_strength * 0.6 * bend;
}
void fragment() {
	// Tapered blade stripes across the quad; scissor keeps it opaque.
	float stripe = fract(blade_uv.x * 7.0);
	float half_w = mix(0.47, 0.10, blade_uv.y);
	if (abs(stripe - 0.5) > half_w) {
		discard;
	}
	vec3 col = mix(root_color.rgb, tip_color.rgb, blade_uv.y);
	ALBEDO = mix(col * tint, ground_color.rgb, ground_fade);
	ROUGHNESS = 0.95;
}
"""


static func grass_material() -> ShaderMaterial:
	if _mat_cache.has("grass_shader"):
		return _mat_cache["grass_shader"]
	if not _shader_cache.has("grass"):
		var sh := Shader.new()
		sh.code = GRASS_SHADER
		_shader_cache["grass"] = sh
	var m := ShaderMaterial.new()
	m.shader = _shader_cache["grass"]
	_mat_cache["grass_shader"] = m
	return m


## Public tuft mesh for grass_chunks.gd (shared, cached).
static func tuft_mesh() -> Mesh:
	return _tuft_mesh()


## Crossed tapered tuft (3 quads), UV.y 0 at root, 1 at tip.
static func _tuft_mesh() -> Mesh:
	if _mesh_cache.has("tuft"):
		return _mesh_cache["tuft"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var ang := float(k) * PI / 3.0
		var dir := Vector3(cos(ang), 0, sin(ang))
		var w := 0.52
		var h := 0.42
		var corners := [dir * -w, dir * w,
			dir * w * 0.55 + Vector3(0, h, 0), dir * -w * 0.55 + Vector3(0, h, 0)]
		var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uvs[idx])
			st.set_normal(Vector3.UP)
			st.add_vertex(corners[idx])
	var mesh := st.commit()
	mesh.surface_set_material(0, grass_material())
	_mesh_cache["tuft"] = mesh
	return mesh


## Wind-swaying grass field: ONE draw call for up to 20000 tufts.
## count 6000 over radius 60 reads lush at 720p on UHD; shadows off.
static func grass_field(parent: Node, centre: Vector3, radius: float,
		count: int, seed_v: int, avoid_rects: Array = []) -> MultiMeshInstance3D:
	_ensure_batcher(parent)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	count = clampi(count, 0, 5200)  # UHD prim budget
	var xf: Array = []
	var cols: Array = []
	# Patchiness: density noise via rejection against cluster centres.
	var patches: Array = []
	for i in 26:
		patches.append(_disc_point(rng, centre, radius, []))
	var attempts := 0
	while xf.size() < count and attempts < count * 3:
		attempts += 1
		var pos := _disc_point(rng, centre, radius, [])
		if _avoided(pos, avoid_rects):
			continue
		var nearest := 1e9
		for p in patches:
			nearest = minf(nearest, pos.distance_squared_to(p))
		if rng.randf() > clampf(1.15 - sqrt(nearest) / (radius * 0.42), 0.12, 1.0):
			continue
		var s := rng.randf_range(0.55, 1.45)
		xf.append(_xf(pos, rng.randf() * TAU,
			Vector3(s, s * rng.randf_range(0.65, 1.25), s)))
		var v := rng.randf_range(0.72, 1.14)
		var warm := rng.randf_range(-0.08, 0.16)
		cols.append(Color(v * (0.94 + warm), v, v * (0.84 - warm * 0.4)))
	return _add_multimesh(parent, _tuft_mesh(), xf, cols, false,
		radius + 60.0)


# ------------------------------------------------------------------ water --
## Lane E2 water: ONE shader, per-body presets. uv_mode: 0 = radial disc
## (UV 0..1, foam at rim), 1 = river channel (UV.x 0..1 across,
## UV.y metres downstream, foam at both banks, pattern scrolls
## downstream along flow_dir), 2 = world-XZ plane (puddles/pools).
## Fake reflection = fresnel mix toward sky_color (set per time of day
## via apply_water_sky); caustics = moving interference sparkle in the
## shallows; ice = edge-first freeze mask with crack lines; rain_ripple
## = procedural expanding rings in shader cells (pooled ring meshes for
## hero ripples live in scripts/water_fx.gd).
const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled,
	diffuse_burley, specular_schlick_ggx;
uniform vec4 shallow_color : source_color = vec4(0.16, 0.42, 0.48, 0.78);
uniform vec4 deep_color : source_color = vec4(0.03, 0.16, 0.28, 0.94);
uniform vec4 sky_color : source_color = vec4(0.55, 0.72, 0.88, 1.0);
uniform vec2 flow_dir = vec2(0.83, 0.55);
uniform float flow_speed = 0.22;
uniform float wave_scale = 14.0;
uniform float wave_height = 0.0;
uniform float foam_amount = 0.55;
uniform float reflection_strength = 0.55;
uniform float caustic_strength = 0.35;
uniform float ice_amount = 0.0;
uniform float rain_ripple = 0.0;
uniform float glint_strength = 0.5;
uniform int uv_mode = 0;
varying vec2 wuv;
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	wuv = UV;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 1.4 + wp.x * 0.35 + wp.z * 0.27) * wave_height;
}
void fragment() {
	vec2 p;
	float edge;
	float centre;
	if (uv_mode == 1) {
		p = vec2(wuv.x * 3.0, wuv.y * 0.14);
		edge = smoothstep(0.32, 0.5, abs(wuv.x - 0.5));
		centre = 1.0 - abs(wuv.x - 0.5) * 2.0;
	} else if (uv_mode == 2) {
		p = wp.xz * wave_scale * 0.08;
		edge = 0.0;
		centre = 0.45;
	} else {
		p = wuv * wave_scale;
		float r = length(wuv - 0.5) * 2.0;
		edge = smoothstep(0.80, 0.995, r);
		centre = clamp(1.0 - r, 0.0, 1.0);
	}
	vec2 fd = normalize(flow_dir + vec2(0.0001));
	float n1 = vnoise(p - fd * TIME * flow_speed);
	float n2 = vnoise(p * 2.3 + vec2(fd.y, -fd.x) * TIME * flow_speed * 0.7 + 4.7);
	float n = n1 * 0.62 + n2 * 0.38;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	vec4 col = mix(deep_color, shallow_color,
		clamp(n * 0.72 + edge * 0.38 - centre * 0.22, 0.0, 1.0));
	// Fake sky reflection: grazing angles mirror the sky colour.
	col.rgb = mix(col.rgb, sky_color.rgb, fres * reflection_strength);
	// Caustic sparkle, strongest in the shallows near the edge.
	float ca = vnoise(p * 3.1 + vec2(TIME * 0.35, -TIME * 0.27))
		* vnoise(p * 3.9 - vec2(TIME * 0.29, TIME * 0.22) + 9.1);
	col.rgb += vec3(0.75, 0.92, 0.95) * pow(ca, 2.0)
		* caustic_strength * (0.25 + edge * 0.75);
	// Sun glint flecks on wave crests.
	col.rgb += vec3(1.0, 0.97, 0.88) * pow(n, 9.0) * glint_strength * 0.35;
	// Foam: pulsing bank/shore band + sparse whitecaps mid-current.
	float pulse = 0.16 * sin(TIME * 1.6 + p.y * 1.7 + p.x * 0.8);
	float foam = edge * smoothstep(0.42, 0.8, n + pulse) * foam_amount;
	foam += smoothstep(0.80, 0.94, n) * foam_amount * 0.30 * centre;
	// Rain rings: one expanding ring per hashed cell.
	if (rain_ripple > 0.001) {
		vec2 gp = p * 2.6;
		vec2 cell = floor(gp);
		float h = hash(cell);
		vec2 cpos = vec2(hash(cell + 17.0), hash(cell + 43.0)) * 0.6 + 0.2;
		float phase = fract(TIME * 0.65 + h);
		float ring = smoothstep(0.07, 0.0,
			abs(length(fract(gp) - cpos) - phase * 0.42)) * (1.0 - phase);
		col.rgb = mix(col.rgb, vec3(0.92, 0.97, 1.0), ring * rain_ripple * 0.5);
		foam += ring * rain_ripple * 0.25;
	}
	// Ice: freezes from the edge inward, crack lines in the sheet.
	float ice_n = vnoise(p * 1.35 + 7.3) + edge * 0.30;
	float ice_mask = smoothstep(1.02 - ice_amount, 1.20 - ice_amount, ice_n)
		* step(0.001, ice_amount);
	float crack = smoothstep(0.030, 0.0, abs(vnoise(p * 2.4 + 3.1) - 0.5))
		* ice_mask;
	vec3 ice_col = mix(vec3(0.62, 0.78, 0.88), vec3(0.90, 0.95, 0.99),
		vnoise(p * 4.0));
	col.rgb = mix(col.rgb, vec3(0.42, 0.60, 0.70),
		ice_amount * 0.5 * (1.0 - ice_mask));
	col.rgb = mix(col.rgb, ice_col, ice_mask * 0.92);
	col.rgb = mix(col.rgb, vec3(0.98), crack * 0.35);
	foam *= 1.0 - ice_mask;
	col.rgb = mix(col.rgb, vec3(0.72, 0.84, 0.86), clamp(foam, 0.0, 1.0) * 0.75);
	ALBEDO = col.rgb;
	float alpha = clamp(mix(col.a, 0.97, ice_mask) + foam * 0.5
		- edge * 0.10, 0.0, 1.0);
	if (uv_mode == 0) {
		float r2 = length(wuv - 0.5) * 2.0;
		alpha *= 1.0 - smoothstep(0.76, 1.0, r2) * 0.97;
	}
	ALPHA = alpha;
	ROUGHNESS = mix(mix(0.22, 0.42, n), 0.5, ice_mask);
	SPECULAR = mix(0.32, 0.22, ice_mask);
	NORMAL_MAP = vec3(n1 - 0.5, n2 - 0.5, 1.0) * (0.35 * (1.0 - ice_mask))
		+ vec3(0.0, 0.0, 0.65);
}
"""

## Per-body presets: lake = calm/slow/high reflection, river = fast
## downstream scroll + bank foam + whitecaps, pool = churn under a
## fall, puddle = near-mirror, hotspring = milky + steamy caustics,
## ice = mostly frozen sheet, pond = still.
const WATER_PRESETS := {
	"lake": {"uv_mode": 0, "flow_dir": Vector2(0.83, 0.55),
		"flow_speed": 0.20, "wave_scale": 14.0, "foam_amount": 0.55,
		"reflection_strength": 0.70, "caustic_strength": 0.35,
		"glint_strength": 0.55,
		"shallow_color": Color(0.22, 0.52, 0.56, 0.78),
		"deep_color": Color(0.07, 0.30, 0.42, 0.94)},
	"river": {"uv_mode": 1, "flow_dir": Vector2(0.0, 1.0),
		"flow_speed": 0.62, "wave_scale": 14.0, "foam_amount": 0.85,
		"reflection_strength": 0.55, "caustic_strength": 0.22,
		"glint_strength": 0.65,
		"shallow_color": Color(0.24, 0.56, 0.58, 0.80),
		"deep_color": Color(0.08, 0.32, 0.44, 0.94)},
	"pond": {"uv_mode": 0, "flow_speed": 0.09, "wave_scale": 9.0,
		"foam_amount": 0.35, "reflection_strength": 0.7,
		"caustic_strength": 0.3, "glint_strength": 0.4},
	"pool": {"uv_mode": 0, "flow_speed": 0.85, "wave_scale": 18.0,
		"foam_amount": 1.0, "reflection_strength": 0.3,
		"caustic_strength": 0.15, "glint_strength": 0.5,
		"shallow_color": Color(0.45, 0.72, 0.74, 0.88),
		"deep_color": Color(0.10, 0.34, 0.42, 0.95)},
	"puddle": {"uv_mode": 2, "flow_speed": 0.03, "wave_scale": 6.0,
		"foam_amount": 0.0, "reflection_strength": 0.45,
		"caustic_strength": 0.05, "glint_strength": 0.25,
		"shallow_color": Color(0.30, 0.42, 0.50, 0.72),
		"deep_color": Color(0.16, 0.26, 0.34, 0.82)},
	"hotspring": {"uv_mode": 0, "flow_speed": 0.16, "wave_scale": 10.0,
		"foam_amount": 0.25, "reflection_strength": 0.45,
		"caustic_strength": 0.55, "glint_strength": 0.35,
		"shallow_color": Color(0.55, 0.85, 0.80, 0.82),
		"deep_color": Color(0.12, 0.48, 0.50, 0.94)},
	"ice": {"uv_mode": 0, "flow_speed": 0.02, "wave_scale": 11.0,
		"foam_amount": 0.0, "reflection_strength": 0.35,
		"caustic_strength": 0.0, "glint_strength": 0.3,
		"ice_amount": 0.92},
}


static func water_material(kind: String = "lake") -> ShaderMaterial:
	var key := "water_" + kind
	if _mat_cache.has(key):
		return _mat_cache[key]
	if not _shader_cache.has("water"):
		var sh := Shader.new()
		sh.code = WATER_SHADER
		_shader_cache["water"] = sh
	var m := ShaderMaterial.new()
	m.shader = _shader_cache["water"]
	var preset: Dictionary = WATER_PRESETS.get(kind, WATER_PRESETS["lake"])
	for param in preset:
		m.set_shader_parameter(param, preset[param])
	_mat_cache[key] = m
	if kind == "lake":
		_mat_cache["water"] = m  # legacy cache key
	return m


## Push one uniform to one preset material (season/rain hooks).
static func set_water_param(kind: String, param: String, value: Variant) -> void:
	water_material(kind).set_shader_parameter(param, value)


## Time-of-day hook: every water preset mirrors the same sky colour.
static func apply_water_sky(sky: Color) -> void:
	for kind in WATER_PRESETS:
		water_material(kind).set_shader_parameter("sky_color", sky)


## Winter hook: edge-first freeze on still water, thin on the river.
static func set_water_ice(amount01: float) -> void:
	var a := clampf(amount01, 0.0, 1.0)
	set_water_param("lake", "ice_amount", a * 0.55)
	set_water_param("pond", "ice_amount", a * 0.8)
	set_water_param("puddle", "ice_amount", a * 0.7)
	set_water_param("river", "ice_amount", a * 0.16)
	set_water_param("pool", "ice_amount", a * 0.05)
	set_water_param("hotspring", "ice_amount", 0.0)


## Rain hook: procedural ripple rings on every open surface.
static func set_water_rain(amount01: float) -> void:
	var a := clampf(amount01, 0.0, 1.0)
	for kind in ["lake", "river", "pond", "puddle"]:
		set_water_param(kind, "rain_ripple", a)


## Shore wet band: dark, glossy, semi-transparent sand/mud that reads
## as soaked ground at the waterline (roughness low = sky sheen).
static func wet_band_material() -> StandardMaterial3D:
	if _mat_cache.has("wet_band"):
		return _mat_cache["wet_band"]
	var m := StandardMaterial3D.new()
	m.albedo_texture = texture("mud")
	m.albedo_color = Color(0.42, 0.38, 0.33, 0.88)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	# Specular 0.85/rough 0.22 was a white sun sheet at grazing angles;
	# priority 1 sorts it over water (0), under blob shadows (2)/foam (3).
	m.roughness = 0.38
	m.metallic_specular = 0.40
	m.render_priority = 1
	m.uv1_scale = Vector3(6.0, 6.0, 1.0)
	_mat_cache["wet_band"] = m
	return m


## Wet shore ring around a round body (lake/pond/hot spring).
static func wet_shore_ring(parent: Node, centre: Vector3, radius: float,
		width: float = 2.2) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "WetShoreBand"
	mi.mesh = _ring_mesh(radius - width * 0.35, radius + width * 0.65, 56)
	mi.mesh.surface_set_material(0, wet_band_material())
	mi.position = centre
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


const FOAM_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float strength = 0.62;
varying vec2 wuv;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wuv = UV; }
void fragment() {
	float r = length(wuv - 0.5) * 2.0;
	float n = vnoise(wuv * 16.0 + vec2(0.0, -TIME * 0.9));
	float ring = smoothstep(0.25, 0.72, r) * smoothstep(1.0, 0.82, r);
	float a = ring * smoothstep(0.35, 0.75, n + 0.14 * sin(TIME * 2.1))
		* strength;
	ALBEDO = vec3(0.95, 0.98, 0.98);
	ALPHA = a;
}
"""


static func foam_material() -> ShaderMaterial:
	if _mat_cache.has("foam_collar"):
		return _mat_cache["foam_collar"]
	if not _shader_cache.has("foam_collar"):
		var sh := Shader.new()
		sh.code = FOAM_SHADER
		_shader_cache["foam_collar"] = sh
	var m := ShaderMaterial.new()
	m.shader = _shader_cache["foam_collar"]
	m.render_priority = 3
	_mat_cache["foam_collar"] = m
	return m


## Foam collar around a rock/post at the waterline; stretch > 1 makes
## a downstream foam streak (rotate so +Z points downstream).
static func foam_collar(parent: Node, pos: Vector3, radius: float,
		stretch: float = 1.0, rot_y: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "FoamCollar"
	mi.mesh = _disc_mesh(radius, 28)
	mi.mesh.surface_set_material(0, foam_material())
	mi.position = pos
	mi.rotation.y = rot_y
	mi.scale = Vector3(1.0, 1.0, stretch)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Mirrored-tint fake reflection: elongated dark glossy blob smeared
## from the shore toward open water (tree/cliff silhouette in water).
static func reflection_blob(parent: Node, pos: Vector3, radius: float,
		tint: Color, stretch: float = 2.4,
		rot_y: float = 0.0) -> MeshInstance3D:
	var key := "refl_" + str(tint.to_html())
	if not _mat_cache.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.albedo_texture = texture("soft_dot")
		m.albedo_color = tint
		m.render_priority = 1
		_mat_cache[key] = m
	var mi := MeshInstance3D.new()
	mi.name = "ReflectionBlob"
	mi.mesh = _disc_mesh(radius, 24)
	mi.mesh.surface_set_material(0, _mat_cache[key])
	mi.position = pos
	mi.rotation.y = rot_y
	mi.scale = Vector3(1.0, 1.0, stretch)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Flat annulus mesh (sand ring / plaza trim), UV radial.
static func _ring_mesh(inner_r: float, outer_r: float, segments: int = 40) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var p := [
			Vector3(cos(a0) * inner_r, 0, sin(a0) * inner_r),
			Vector3(cos(a1) * inner_r, 0, sin(a1) * inner_r),
			Vector3(cos(a1) * outer_r, 0, sin(a1) * outer_r),
			Vector3(cos(a0) * outer_r, 0, sin(a0) * outer_r)]
		var uv := [Vector2(0.5 + cos(a0) * 0.36, 0.5 + sin(a0) * 0.36),
			Vector2(0.5 + cos(a1) * 0.36, 0.5 + sin(a1) * 0.36),
			Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5),
			Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5)]
		for idx in [0, 2, 1, 0, 3, 2]:
			st.set_uv(uv[idx])
			st.set_normal(Vector3.UP)
			st.add_vertex(p[idx])
	return st.commit()


## Disc mesh with radial UV 0..1 (water foam edge + plaza cobbles).
static func _disc_mesh(radius: float, segments: int = 44) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var pts := [Vector3.ZERO,
			Vector3(cos(a0) * radius, 0, sin(a0) * radius),
			Vector3(cos(a1) * radius, 0, sin(a1) * radius)]
		var uvs := [Vector2(0.5, 0.5),
			Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5),
			Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5)]
		for idx in [0, 1, 2]:
			st.set_uv(uvs[idx])
			st.set_normal(Vector3.UP)
			st.add_vertex(pts[idx])
	return st.commit()


## Lake: animated water disc, sand shore ring, reeds, lily pads, shore
## rocks. ~6 draw calls. Returns colliders for the shore rocks.
static func lake_shore(parent: Node, centre: Vector3, radius: float,
		seed_v: int = 5) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var root := Node3D.new()
	root.position = centre
	parent.add_child(root)
	var sand := MeshInstance3D.new()
	sand.mesh = _ring_mesh(radius * 0.94, radius * 1.22)
	sand.mesh.surface_set_material(0, sand_material(Color.WHITE, 10.0))
	sand.position.y = 0.05
	sand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sand)
	var wet := MeshInstance3D.new()
	wet.mesh = _ring_mesh(radius * 0.90, radius * 0.99)
	wet.name = "WetShoreBand"
	wet.mesh.surface_set_material(0, wet_band_material())
	wet.position.y = 0.10
	wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wet)
	var water := MeshInstance3D.new()
	water.mesh = _disc_mesh(radius)
	water.name = "LakeWater"
	water.mesh.surface_set_material(0, water_material("lake"))
	water.position.y = 0.16
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(water)
	# Reeds around the waterline (crossed leaf cards, tall + thin).
	var rx: Array = []
	var rc: Array = []
	for i in clampi(int(radius * 7.0), 24, 220):
		var a := rng.randf() * TAU
		var r := radius * rng.randf_range(0.96, 1.05)
		var pos := Vector3(cos(a) * r, 0, sin(a) * r)
		var s := rng.randf_range(1.1, 2.0)
		rx.append(_xf(pos, rng.randf() * TAU, Vector3(s * 0.4, s * 1.05, s * 0.4)))
		rc.append(Color(0.75, 0.95, 0.62) * rng.randf_range(0.75, 1.05))
	_add_multimesh(root, _fern_mesh(), rx, rc, false, radius + 72.0)
	# Lily pads + a few blooms.
	var pad_mesh := CylinderMesh.new()
	pad_mesh.top_radius = 0.42
	pad_mesh.bottom_radius = 0.42
	pad_mesh.height = 0.035
	pad_mesh.radial_segments = 12
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_texture = texture("leaves")
	pad_mat.albedo_color = Color(0.55, 0.85, 0.5)
	pad_mat.roughness = 0.55
	pad_mesh.material = pad_mat
	var px: Array = []
	for i in clampi(int(radius * 1.6), 6, 48):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius * 0.82
		var s := rng.randf_range(0.6, 1.5)
		px.append(_xf(Vector3(cos(a) * r, 0.155, sin(a) * r),
			rng.randf() * TAU, Vector3(s, 1.0, s)))
	_add_multimesh(root, pad_mesh, px, [], false, radius + 90.0)
	scatter_meadow_flowers(root, Vector3.ZERO, radius * 0.7, 10, rng.randi())
	return _rock_instances(parent, centre, radius * 1.15,
		clampi(int(radius * 0.8), 4, 30), rng, [])


# ------------------------------------------------- contact / AO shadows --
## Lane K grounding: soft radial blob discs so actors/props stop
## floating under flat Compatibility lighting. Static sets and the
## pooled actor set are each ONE MultiMesh draw call (instance colour
## carries per-disc alpha); cast_shadow off, depth-write off so discs
## layer over path/plaza/ground without z-fighting.
static func _blob_material() -> StandardMaterial3D:
	if _mat_cache.has("blob_shadow"):
		return _mat_cache["blob_shadow"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.albedo_texture = texture("soft_dot")
	m.albedo_color = Color(0.05, 0.07, 0.04, 1.0)
	m.vertex_color_use_as_albedo = true
	m.render_priority = 2
	_mat_cache["blob_shadow"] = m
	return m


static func _blob_mesh() -> Mesh:
	if _mesh_cache.has("blob_disc"):
		return _mesh_cache["blob_disc"]
	var mesh := _disc_mesh(1.0, 28)
	mesh.surface_set_material(0, _blob_material())
	_mesh_cache["blob_disc"] = mesh
	return mesh


## entries: [{pos: Vector3, radius: float, alpha: float=0.42,
## squash: float=0.82}] — static fake-AO/contact discs (building
## bases, fountain, fences, props). One draw call for the whole set.
static func contact_shadow_field(parent: Node, entries: Array) -> MultiMeshInstance3D:
	var xf: Array = []
	var cols: Array = []
	for e in entries:
		var pos: Vector3 = e.get("pos", Vector3.ZERO)
		var r := float(e.get("radius", 1.0))
		var sq := float(e.get("squash", 0.82))
		# +0.20 over the entry height clears plaza trim (0.175); the old
		# absolute y=0.16 buried discs on any raised terrain (B2).
		xf.append(_xf(pos + Vector3(0, 0.20, 0), 0.0, Vector3(r, 1.0, r * sq)))
		cols.append(Color(1, 1, 1, float(e.get("alpha", 0.42))))
	var mmi := _add_multimesh(parent, _blob_mesh(), xf, cols, false, 0.0)
	if mmi:
		mmi.name = "ContactShadows"
		mmi.visibility_range_end = 190.0
	return mmi


## Pooled actor blob shadows: create once, then update_blob_shadows()
## each frame with [{pos, radius, alpha}] for player/NPCs/enemies.
## Unused instances collapse to zero scale. One draw call total.
static func make_blob_shadow_pool(parent: Node, capacity := 96) -> MultiMeshInstance3D:
	var xf: Array = []
	var cols: Array = []
	for i in capacity:
		xf.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO),
			Vector3(0, -50, 0)))
		cols.append(Color(1, 1, 1, 0.0))
	var mmi := _add_multimesh(parent, _blob_mesh(), xf, cols, false, 0.0)
	if mmi:
		mmi.name = "ActorBlobShadows"
		mmi.set_meta("blob_capacity", capacity)
		# Instances move with actors: never let range culling (measured
		# from the pool origin) hide a live disc.
		mmi.custom_aabb = AABB(Vector3(-600, -10, -600),
			Vector3(1200, 20, 1200))
	return mmi


static func update_blob_shadows(pool: MultiMeshInstance3D,
		entries: Array) -> void:
	if pool == null or pool.multimesh == null:
		return
	var mm := pool.multimesh
	var cap := int(pool.get_meta("blob_capacity", mm.instance_count))
	var n := mini(entries.size(), cap)
	for i in cap:
		if i < n:
			var e: Dictionary = entries[i]
			var pos: Vector3 = e.get("pos", Vector3.ZERO)
			var r := float(e.get("radius", 0.85))
			mm.set_instance_transform(i, _xf(
				Vector3(pos.x, pos.y + 0.20, pos.z), 0.0,
				Vector3(r, 1.0, r * 0.82)))
			mm.set_instance_color(i,
				Color(1, 1, 1, float(e.get("alpha", 0.45))))
		else:
			mm.set_instance_transform(i,
				Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO),
					Vector3(0, -50, 0)))
			mm.set_instance_color(i, Color(1, 1, 1, 0.0))


# ------------------------------------------------- paths / plaza helpers ---
## Textured path strip between two points (dirt by default). Slight y lift
## avoids z-fighting; edges get a darker worn border strip underneath.
static func path_strip(parent: Node, from: Vector3, to: Vector3, width: float,
		mat: Material = null) -> MeshInstance3D:
	var mid := (from + to) * 0.5
	var length := Vector2(to.x - from.x, to.z - from.z).length()
	var border := MeshInstance3D.new()
	border.name = "PathBorder"
	var bmesh := PlaneMesh.new()
	bmesh.size = Vector2(width + 0.9, length + 0.4)
	var bmat := path_material(Color(0.46, 0.44, 0.39)).duplicate() as StandardMaterial3D
	# Non-uniform UV: uniform uv1_scale squashed dirt tiles to 0.33 m wide
	# x 7 m long on the 5x106 m town path = bright horizontal striping.
	bmat.uv1_scale = Vector3((width + 0.9) / 2.4, (length + 0.4) / 2.4, 1.0)
	bmesh.material = bmat
	border.mesh = bmesh
	border.position = Vector3(mid.x, maxf(from.y, to.y) + 0.045, mid.z)
	border.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	border.rotation.y = atan2(to.x - from.x, to.z - from.z)
	parent.add_child(border)
	var mi := MeshInstance3D.new()
	mi.name = "PathStrip"
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(width, length)
	var pmat := (mat if mat else path_material(Color(0.72, 0.62, 0.50))).duplicate() as StandardMaterial3D
	pmat.uv1_scale = Vector3(width / 2.4, length / 2.4, 1.0)  # square ~2.4 m PBR tiles
	mesh.material = pmat
	mi.mesh = mesh
	# 95 mm proud of the ground with a 45 mm border step: reads as a
	# built path edge, and the 50 mm layer gap survives depth-buffer
	# precision at plaza viewing distances (7 mm did not: flicker).
	mi.position = Vector3(mid.x, maxf(from.y, to.y) + 0.095, mid.z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation.y = atan2(to.x - from.x, to.z - from.z)
	parent.add_child(mi)
	return mi


## Cobblestone plaza disc with a stone trim ring.
static func plaza_disc(parent: Node, centre: Vector3, radius: float) -> Node3D:
	var root := Node3D.new()
	root.position = centre
	parent.add_child(root)
	var disc := MeshInstance3D.new()
	disc.name = "PlazaDisc"
	disc.mesh = _disc_mesh(radius, 48)
	disc.mesh.surface_set_material(0, cobble_material(Color(0.90, 0.86, 0.78), radius / 1.6))
	# 0.135: the town path strip (top 0.095) crosses the plaza; at the
	# old 0.10 the 5 mm gap z-fought across the whole overlap (B2).
	disc.position.y = 0.135
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	var trim := MeshInstance3D.new()
	trim.name = "PlazaTrim"
	trim.mesh = _ring_mesh(radius * 0.99, radius * 1.07, 48)
	trim.mesh.surface_set_material(0, stone_material(Color(0.72, 0.68, 0.60), 6.0))
	trim.position.y = 0.175
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(trim)
	return root


## Textured ground disc (island top) — replaces flat-colour cylinder top.
static func ground_disc(parent: Node, centre: Vector3, radius: float,
		tint: Color = Color(0.78, 0.84, 0.76)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _disc_mesh(radius, 56)
	mi.mesh.surface_set_material(0, ground_material(tint, radius / 2.6))
	mi.position = centre + Vector3(0, 0.06, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# ---------------------------------------------- mountains / clouds / sky ---
## Distant silhouette mountain ring: two ridges, vertex-coloured
## blue-grey with snow above the line, one draw call, fog does the rest.
## Sits far outside gameplay; cast/receive shadow off.
static func distant_mountains(parent: Node, radius: float = 295.0,
		seed_v: int = 31, height: float = 54.0) -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var noise := FastNoiseLite.new()
	noise.seed = seed_v
	noise.frequency = 0.9
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 128
	var heights: Array = []
	for i in segments + 1:
		var t := float(i % segments) / float(segments)
		var h := pow(0.18 + 0.82 * absf(noise.get_noise_2d(cos(t * TAU) * 2.2, sin(t * TAU) * 2.2)), 1.35)
		heights.append(h * height * rng.randf_range(0.85, 1.15))
	var rock_col := Color(0.20, 0.26, 0.37)
	var snow_col := Color(0.92, 0.95, 1.0)
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var h0: float = heights[i]
		var h1: float = heights[i + 1]
		# Front face (base -> peak) + back slope to a farther base.
		var quad := [
			[d0 * radius + Vector3(0, -6, 0), rock_col.darkened(0.25)],
			[d1 * radius + Vector3(0, -6, 0), rock_col.darkened(0.25)],
			[d1 * (radius + 26.0) + Vector3(0, h1, 0),
				snow_col if h1 > height * 0.80 else rock_col],
			[d0 * (radius + 26.0) + Vector3(0, h0, 0),
				snow_col if h0 > height * 0.80 else rock_col]]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_color(quad[idx][1])
			st.set_normal(Vector3.UP)
			st.add_vertex(quad[idx][0])
		var back := [
			[d0 * (radius + 26.0) + Vector3(0, h0, 0), quad[3][1]],
			[d1 * (radius + 26.0) + Vector3(0, h1, 0), quad[2][1]],
			[d1 * (radius + 90.0) + Vector3(0, -6, 0), rock_col.darkened(0.4)],
			[d0 * (radius + 90.0) + Vector3(0, -6, 0), rock_col.darkened(0.4)]]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_color(back[idx][1])
			st.set_normal(Vector3.UP)
			st.add_vertex(back[idx][0])
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Instanced KayKit clouds with the soft cloud material (2 draw calls).
## Returns the MultiMeshInstance3D nodes so day/night/drift code can move
## the whole bank instead of 14 individual models.
static func cloud_bank(parent: Node, count: int = 22, radius: float = 240.0,
		seed_v: int = 17, height: float = 52.0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var out: Array = []
	for path in ["res://assets/kaykit/nature/cloud_big.gltf",
			"res://assets/kaykit/nature/cloud_small.gltf"]:
		var src := model_mesh(path)
		if src == null:
			continue
		var mesh := src.duplicate() as Mesh
		for s in mesh.get_surface_count():
			mesh.surface_set_material(s, cloud_material())
		var xf: Array = []
		var cols: Array = []
		for i in int(count / 2.0):
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * radius
			var y := height + rng.randf_range(-9.0, 16.0)
			if i % 5 == 4:
				y = -rng.randf_range(20.0, 34.0)  # a few below the island
			var s := rng.randf_range(2.0, 4.4)
			xf.append(_xf(Vector3(cos(a) * r, y, sin(a) * r),
				rng.randf() * TAU, Vector3(s, s * 0.62, s)))
			cols.append(Color(1, 1, 1, 1))
		var mmi := _add_multimesh(parent, mesh, xf, cols, false)
		if mmi:
			out.append(mmi)
	return out


# ------------------------------------------- Reel3 floating kingdom -----
## 1) Displacement island underside: faceted tapered rock cone under a
## floor pad — noise-displaced rings, strata banding, crevice AO baked
## into vertex colour, flat per-face normals (normal detail). 1 draw.
static func rugged_underside(parent: Node, pos: Vector3, radius: float,
		depth: float, seed_v: int) -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var noise := FastNoiseLite.new()
	noise.seed = seed_v
	noise.frequency = 1.0
	var rings := 11
	var segs := 30
	var grid: Array = []  # grid[ring][seg] = [Vector3, Color]
	var tip_off := Vector3(rng.randf_range(-0.14, 0.14) * radius, 0.0,
		rng.randf_range(-0.14, 0.14) * radius)
	for ri in rings + 1:
		var t := float(ri) / float(rings)
		var prof := pow(1.0 - t, 0.55)
		var row: Array = []
		for si in segs:
			var a := TAU * float(si) / float(segs)
			var dir := Vector3(cos(a), 0.0, sin(a))
			# Displacement: big lobes + finer crags, zero at rim and tip.
			var amp := sin(PI * minf(t * 1.12, 1.0))
			var disp := noise.get_noise_2d(dir.x * 2.3 + seed_v, dir.z * 2.3 + t * 3.1) * 0.27 \
				+ noise.get_noise_2d(dir.x * 5.7 - seed_v, dir.z * 5.7 - t * 6.0) * 0.11
			# Strata ledges: alternate rings jut / tuck.
			var strata := (0.025 if ri % 2 == 0 else -0.025) * (1.0 - t)
			var r := maxf(radius * prof * (1.0 + disp * amp) + radius * strata, 0.12)
			var y := -depth * pow(t, 1.12) + noise.get_noise_2d(a * 3.0, seed_v + t * 4.0) * depth * 0.03 * amp
			var p := dir * r + Vector3(0.0, y, 0.0) + tip_off * t * t
			# Colour: mossy rim -> warm rock -> blue-shadow tip, banded,
			# crevices (negative displacement) darkened = baked AO.
			var col := Color(0.13, 0.12, 0.10).lerp(Color(0.18, 0.16, 0.14), clampf(t * 2.2, 0.0, 1.0))
			col = col.lerp(Color(0.10, 0.13, 0.21), clampf((t - 0.45) * 1.6, 0.0, 1.0))
			var shade := (0.90 if ri % 2 == 1 else 1.0) * clampf(0.86 + disp * 1.1, 0.68, 1.10)
			row.append([p, Color(col.r * shade, col.g * shade, col.b * shade)])
		grid.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in rings:
		for si in segs:
			var sj := (si + 1) % segs
			var p00: Vector3 = grid[ri][si][0]
			var p01: Vector3 = grid[ri][sj][0]
			var p10: Vector3 = grid[ri + 1][si][0]
			var p11: Vector3 = grid[ri + 1][sj][0]
			var quad := [[p00, grid[ri][si][1]], [p01, grid[ri][sj][1]],
				[p10, grid[ri + 1][si][1]], [p01, grid[ri][sj][1]],
				[p11, grid[ri + 1][sj][1]], [p10, grid[ri + 1][si][1]]]
			var flat_n: Vector3 = (quad[1][0] - quad[0][0]).cross(quad[2][0] - quad[0][0]).normalized()
			var mid_a := TAU * (float(si) + 0.5) / float(segs)
			var smooth_n := Vector3(cos(mid_a), 0.55, sin(mid_a)).normalized()
			# Blend: flat shelves alone read as dark checker patches.
			var n: Vector3 = (flat_n * 0.35 + smooth_n * 0.65).normalized()
			for v in quad:
				st.set_normal(n)  # flat facet normal = rugged read
				st.set_color(v[1])
				st.add_vertex(v[0])
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.40, 0.42, 0.47)  # underside sits in shade
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "RuggedUnderside"
	mi.mesh = mesh
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("reel3_tris", rings * segs * 2)
	parent.add_child(mi)
	return mi


## 3) Height-fog cloud sea beneath the islands: 3 layered translucent
## noise planes (slow drift, radial edge fade) + 1 MultiMesh of flattened
## puffs ringing the rim. 4 draws total, Compatibility-safe shader.
static func height_fog_layer(parent: Node) -> Array:
	var out: Array = []
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
uniform vec4 tint : source_color = vec4(0.84, 0.89, 0.97, 1.0);
uniform float alpha_max = 0.55;
uniform float noise_scale = 20.0;
uniform float drift = 0.006;
uniform float seed_off = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.55;
	for (int i = 0; i < 4; i++) { v += a * vnoise(p); p = p * 2.13 + 17.3; a *= 0.5; }
	return v;
}
void fragment() {
	vec2 p = UV * noise_scale + seed_off + vec2(TIME * drift, TIME * drift * 0.37);
	float cover = smoothstep(0.24, 0.66, fbm(p));
	float radial = smoothstep(0.50, 0.20, length(UV - 0.5));
	ALBEDO = tint.rgb;
	ALPHA = cover * radial * alpha_max;
}
"""
	var layers := [[-16.0, 0.72, 24.0, 0.0, Color(0.88, 0.91, 0.98)],
		[-25.0, 0.86, 16.0, 31.7, Color(0.83, 0.88, 0.97)],
		[-36.0, 0.96, 11.0, 73.1, Color(0.78, 0.85, 0.95)]]
	for li in layers.size():
		var L: Array = layers[li]
		var plane := PlaneMesh.new()
		plane.size = Vector2(1500.0, 1500.0)
		var m := ShaderMaterial.new()
		m.shader = shader
		m.render_priority = -3 + li
		m.set_shader_parameter("tint", L[4])
		m.set_shader_parameter("alpha_max", L[1])
		m.set_shader_parameter("noise_scale", L[2])
		m.set_shader_parameter("seed_off", L[3])
		plane.material = m
		var mi := MeshInstance3D.new()
		mi.name = "HeightFogPlane%d" % li
		mi.mesh = plane
		mi.position = Vector3(0.0, L[0], 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		out.append(mi)
	# Rim puffs: flattened spheres, one MultiMesh draw.
	var puff := SphereMesh.new()
	puff.radius = 1.0
	puff.height = 2.0
	puff.radial_segments = 12
	puff.rings = 6
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.90, 0.93, 0.99, 0.24)
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	puff.material = pm
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var xf: Array = []
	for i in 56:
		var a := rng.randf() * TAU
		var r := rng.randf_range(110.0, 430.0)
		xf.append(_xf(Vector3(cos(a) * r, rng.randf_range(-30.0, -13.0), sin(a) * r),
			rng.randf() * TAU,
			Vector3(rng.randf_range(12.0, 28.0), rng.randf_range(4.0, 7.0), rng.randf_range(9.0, 19.0))))
	var mmi := _add_multimesh(parent, puff, xf, [], false)
	if mmi:
		mmi.name = "HeightFogPuffs"
		mmi.set_meta("reel3_puffs", xf.size())
		out.append(mmi)
	return out


## 4) Fake volumetric sun shafts: additive fresnel-softened cones,
## tilted along the sun, one MultiMesh draw for every shaft.
## specs: Array of [centre Vector3, height float, radius float].
static func sun_shafts(parent: Node, specs: Array) -> MultiMeshInstance3D:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.32
	cone.bottom_radius = 1.0
	cone.height = 1.0
	cone.radial_segments = 20
	cone.rings = 4
	cone.cap_top = false
	cone.cap_bottom = false
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, blend_add, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.82, 0.54, 1.0);
uniform float strength = 0.33;
void fragment() {
	float vert = smoothstep(0.0, 0.28, UV.y) * smoothstep(1.0, 0.52, UV.y);
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float soft = pow(facing, 1.25);
	float streak = 0.78 + 0.22 * sin(UV.x * 44.0 + TIME * 0.12);
	ALBEDO = tint.rgb;
	ALPHA = strength * vert * soft * streak;
}
"""
	var m := ShaderMaterial.new()
	m.shader = shader
	m.render_priority = 2
	cone.material = m
	var tilt := Basis.from_euler(Vector3(0.46, 0.0, 0.33))
	var xf: Array = []
	for spec in specs:
		xf.append(Transform3D(tilt.scaled(Vector3(spec[2], spec[1], spec[2])), spec[0]))
	var mmi := _add_multimesh(parent, cone, xf, [], false)
	if mmi:
		mmi.name = "SunShafts"
		mmi.set_meta("reel3_shafts", specs.size())
	return mmi


# -------------------------------------------------------------- particles --
## Billboard quad for CPU particles with the soft-dot sprite.
static func _particle_quad(size: float, tint: Color, additive: bool) -> Mesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.albedo_texture = texture("soft_dot")
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad.material = m
	return quad


## Chimney smoke: 22 CPU particles, slow rise + drift + fade. ~free.
static func chimney_smoke(parent: Node, pos: Vector3, scale_v: float = 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = 16
	p.lifetime = 4.5
	p.preprocess = 4.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.16 * scale_v
	p.direction = Vector3(0.22, 1.0, 0.08)
	p.spread = 7.0
	p.gravity = Vector3(0.35, 0.55, 0.0)
	p.initial_velocity_min = 0.85 * scale_v
	p.initial_velocity_max = 1.25 * scale_v
	p.scale_amount_min = 0.55 * scale_v
	p.scale_amount_max = 1.0 * scale_v
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.82, 0.83, 0.86, 0.34))
	ramp.set_color(1, Color(0.88, 0.89, 0.92, 0.0))
	p.color_ramp = ramp
	p.mesh = _particle_quad(1.15, Color.WHITE, false)
	parent.add_child(p)
	return p


## Fireflies for dusk/night: 42 additive motes drifting in a volume.
## Toggle .emitting from day/night code.
static func fireflies(parent: Node, centre: Vector3, radius: float = 26.0,
		count: int = 42) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = centre + Vector3(0, 1.6, 0)
	p.amount = clampi(count, 4, 60)
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.12
	p.initial_velocity_max = 0.42
	p.damping_min = 0.05
	p.damping_max = 0.2
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	ramp.colors = PackedColorArray([
		Color(0.85, 1.0, 0.45, 0.0), Color(0.85, 1.0, 0.45, 0.95),
		Color(0.85, 1.0, 0.45, 0.08), Color(0.85, 1.0, 0.45, 0.9),
		Color(0.85, 1.0, 0.45, 0.0)])
	p.color_ramp = ramp
	p.mesh = _particle_quad(0.17, Color(0.9, 1.0, 0.5, 1.0), true)
	parent.add_child(p)
	return p


## Daytime pollen / dust motes in sunbeams around the player or a meadow.
static func pollen(parent: Node, centre: Vector3, radius: float = 20.0,
		count: int = 60) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = centre + Vector3(0, 2.0, 0)
	p.amount = clampi(count, 4, 80)
	p.lifetime = 8.0
	p.preprocess = 8.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3(0.4, 0.25, 0.1)
	p.spread = 160.0
	p.gravity = Vector3(0.05, -0.015, 0.0)
	p.initial_velocity_min = 0.08
	p.initial_velocity_max = 0.3
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.96, 0.82, 0.0))
	ramp.add_point(0.3, Color(1.0, 0.96, 0.82, 0.5))
	ramp.set_color(1, Color(1.0, 0.96, 0.82, 0.0))
	p.color_ramp = ramp
	p.mesh = _particle_quad(0.09, Color(1.0, 0.96, 0.82, 1.0), true)
	parent.add_child(p)
	return p


## Falling leaves under a hero tree / in a forest clearing (autumn accent).
static func falling_leaves(parent: Node, centre: Vector3, radius: float = 9.0,
		count: int = 36) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = centre + Vector3(0, 6.5, 0)
	p.amount = clampi(count, 4, 80)
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3(0.3, -1.0, 0.1)
	p.spread = 24.0
	p.gravity = Vector3(0.12, -0.32, 0.0)
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.4
	p.angular_velocity_min = -140.0
	p.angular_velocity_max = 140.0
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.4
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.85, 0.55, 0.20, 0.0))
	ramp.add_point(0.15, Color(0.85, 0.55, 0.20, 0.95))
	ramp.set_color(1, Color(0.75, 0.42, 0.16, 0.0))
	p.color_ramp = ramp
	p.mesh = _particle_quad(0.22, Color(0.9, 0.58, 0.22, 1.0), false)
	parent.add_child(p)
	return p

# ------------------------------------------------- E4 vegetation/ecology --
## ENVIRONMENT-500 lane E4 (vegetation sections only; water untouched).
## Biome plant palettes, seasonal flower patches, harvestable berry/herb
## nodes, fallen logs/stumps, ruin vines, north-side moss + lichen, and
## shore vegetation (reeds/cattails/lily/kelp). Everything is MultiMesh:
## one draw call per plant part per scatter, capped counts, no per-frame
## code. Orchestration (critters, harvest state, ambient sound zones)
## lives in scripts/ecosystem.gd, which calls biome_undergrowth() +
## flower_patches() / shore_vegetation() and registers the returned
## harvest nodes and critter anchors.
##
## opts Dictionary understood by every scatter below:
##   "avoid": Array of Rect2 / {"pos","radius"} (same as scatter_forest)
##   "height_fn": Callable(x, z) -> float ground height (terrain hook)
##   "density": float multiplier on counts (default 1.0)

const BIOME_PALETTES := {
	"forest": {
		"leaf": Color(0.16, 0.34, 0.14), "leaf_dark": Color(0.09, 0.22, 0.10),
		"accent": Color(0.45, 0.62, 0.24), "stem": Color(0.13, 0.28, 0.10),
		"flower": [Color(0.92, 0.90, 0.80), Color(0.72, 0.52, 0.92),
			Color(0.95, 0.58, 0.70), Color(0.98, 0.80, 0.28)],
		"berry": Color(0.55, 0.10, 0.28), "berry_item": "wild_berries",
		"herb_item": "healing_herb", "ground_tint": Color(0.72, 0.80, 0.60)},
	"meadow": {
		"leaf": Color(0.28, 0.52, 0.18), "leaf_dark": Color(0.17, 0.38, 0.13),
		"accent": Color(0.62, 0.78, 0.30), "stem": Color(0.20, 0.42, 0.14),
		"flower": [Color(0.98, 0.80, 0.28), Color(0.96, 0.94, 0.88),
			Color(0.95, 0.58, 0.70), Color(0.55, 0.68, 0.98),
			Color(0.98, 0.45, 0.30)],
		"berry": Color(0.85, 0.22, 0.16), "berry_item": "sunberries",
		"herb_item": "stamina_sage", "ground_tint": Color(0.95, 0.98, 0.82)},
	"shore": {
		"leaf": Color(0.22, 0.50, 0.28), "leaf_dark": Color(0.12, 0.34, 0.22),
		"accent": Color(0.55, 0.78, 0.42), "stem": Color(0.24, 0.46, 0.22),
		"flower": [Color(0.98, 0.72, 0.82), Color(0.96, 0.94, 0.88),
			Color(0.98, 0.85, 0.35)],
		"berry": Color(0.20, 0.25, 0.65), "berry_item": "shoreberries",
		"herb_item": "mana_mint", "ground_tint": Color(0.88, 0.92, 0.74)},
	"mountain": {
		"leaf": Color(0.30, 0.44, 0.30), "leaf_dark": Color(0.18, 0.30, 0.22),
		"accent": Color(0.58, 0.66, 0.42), "stem": Color(0.28, 0.36, 0.24),
		"flower": [Color(0.85, 0.70, 0.98), Color(0.96, 0.94, 0.88),
			Color(0.98, 0.80, 0.28)],
		"berry": Color(0.35, 0.45, 0.85), "berry_item": "frostberries",
		"herb_item": "frost_mint", "ground_tint": Color(0.82, 0.86, 0.76)},
	"cave": {
		"leaf": Color(0.14, 0.36, 0.30), "leaf_dark": Color(0.08, 0.24, 0.22),
		"accent": Color(0.35, 0.85, 0.78), "stem": Color(0.16, 0.30, 0.26),
		"flower": [Color(0.45, 0.95, 0.90), Color(0.70, 0.60, 0.98)],
		"berry": Color(0.45, 0.95, 0.90), "berry_item": "glowberries",
		"herb_item": "cave_moss_herb", "ground_tint": Color(0.55, 0.62, 0.58)},
}

## Seasonal flower sets: name + head colours + relative bloom density.
const SEASON_FLOWERS := {
	"spring": {"names": ["snowdrop", "violet", "primrose", "bluebell"],
		"colors": [Color(0.96, 0.96, 0.92), Color(0.62, 0.45, 0.95),
			Color(0.98, 0.85, 0.40), Color(0.45, 0.55, 0.98)],
		"bloom": 1.30, "berry_ripe": 0.25},
	"summer": {"names": ["poppy", "daisy", "cornflower", "buttercup"],
		"colors": [Color(0.95, 0.30, 0.22), Color(0.97, 0.95, 0.88),
			Color(0.35, 0.50, 0.98), Color(0.98, 0.80, 0.25)],
		"bloom": 1.00, "berry_ripe": 0.80},
	"autumn": {"names": ["aster", "marigold", "heather", "seedhead"],
		"colors": [Color(0.72, 0.52, 0.92), Color(0.98, 0.62, 0.20),
			Color(0.85, 0.45, 0.65), Color(0.78, 0.64, 0.42)],
		"bloom": 0.55, "berry_ripe": 1.00},
	"winter": {"names": ["winter_aconite", "frost_seedhead"],
		"colors": [Color(0.98, 0.85, 0.35), Color(0.85, 0.82, 0.74)],
		"bloom": 0.14, "berry_ripe": 0.45},
}


## Biome palette with the season folded in (leaf warmth/value, bloom and
## berry-ripeness factors). Unknown biome/season fall back to meadow/summer
## so a bad string from a caller never crashes world building.
static func biome_palette(biome: String, season: String = "summer") -> Dictionary:
	var base: Dictionary = BIOME_PALETTES.get(biome, BIOME_PALETTES["meadow"])
	var out := base.duplicate(true)
	var sf: Dictionary = SEASON_FLOWERS.get(season, SEASON_FLOWERS["summer"])
	out["biome"] = biome if BIOME_PALETTES.has(biome) else "meadow"
	out["season"] = season if SEASON_FLOWERS.has(season) else "summer"
	out["bloom"] = float(sf["bloom"])
	out["berry_ripe"] = float(sf["berry_ripe"])
	out["flower_names"] = (sf["names"] as Array).duplicate()
	# Seasonal leaf shift: spring fresh-light, autumn copper, winter pale.
	var leaf: Color = out["leaf"]
	match out["season"]:
		"spring":
			leaf = leaf.lerp(Color(0.45, 0.72, 0.28), 0.35)
		"autumn":
			leaf = leaf.lerp(Color(0.72, 0.42, 0.16), 0.45)
		"winter":
			leaf = leaf.lerp(Color(0.62, 0.68, 0.60), 0.40)
	out["leaf"] = leaf
	out["leaf_dark"] = (out["leaf_dark"] as Color).lerp(leaf, 0.25)
	# Ripe berries take the biome colour; unripe stay green-pale.
	out["berry_color"] = Color(0.55, 0.70, 0.35).lerp(
		out["berry"] as Color, clampf(float(sf["berry_ripe"]), 0.0, 1.0))
	return out


static func _veg_opts(opts: Dictionary) -> Dictionary:
	return {"avoid": opts.get("avoid", []),
		"height_fn": opts.get("height_fn", null),
		"density": clampf(float(opts.get("density", 1.0)), 0.0, 3.0)}


static func _veg_ground_y(opts: Dictionary, pos: Vector3) -> float:
	var fn: Variant = opts.get("height_fn", null)
	if fn is Callable and (fn as Callable).is_valid():
		return float((fn as Callable).call(pos.x, pos.z))
	return pos.y


static func _veg_mat(color: Color, vertex_color: bool = false,
		emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
	m.metallic_specular = 0.12  # default 0.5 = white sheen on flat discs
	m.vertex_color_use_as_albedo = vertex_color
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


static func _veg_sphere(radius: float, mat: Material,
		segments: int = 10) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = maxi(4, int(segments / 2.0))
	mesh.material = mat
	return mesh


static func _veg_cyl(r_top: float, r_bottom: float, height: float,
		mat: Material, segments: int = 7) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.material = mat
	return mesh


## Named MultiMesh add (names make draw-call audits + tests readable).
static func _veg_mm(parent: Node, mesh: Mesh, transforms: Array,
		colors: Array, node_name: String,
		vis_end: float = 130.0) -> MultiMeshInstance3D:
	var mmi := _add_multimesh(parent, mesh, transforms, colors, false, vis_end)
	if mmi:
		mmi.name = node_name
	return mmi


## Seasonal flower patches: tinted petal-carpet disc + stems + heads with
## contrasting centres, grown in drifts. Returns counts, patch centres
## (butterfly/bee anchors) and the root node so ecosystem.gd can rebuild
## the patches when the season changes. 4 draw calls total.
static func flower_patches(parent: Node, centre: Vector3, radius: float,
		patch_count: int, season: String, seed_v: int,
		opts: Dictionary = {}) -> Dictionary:
	var o := _veg_opts(opts)
	var pal := biome_palette(str(opts.get("biome", "meadow")), season)
	var sf: Dictionary = SEASON_FLOWERS.get(season, SEASON_FLOWERS["summer"])
	var colors: Array = sf["colors"]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var root := Node3D.new()
	root.name = "FlowerPatches_" + season
	parent.add_child(root)
	patch_count = clampi(int(float(patch_count) * float(o["density"])), 0, 40)
	var carpet_x: Array = []
	var carpet_c: Array = []
	var stem_x: Array = []
	var head_x: Array = []
	var head_c: Array = []
	var centre_x: Array = []
	var centres: Array = []
	var flowers := 0
	for p in patch_count:
		var pc := _disc_point(rng, centre, radius * 0.92, [])
		pc.y = _veg_ground_y(o, pc)
		if _avoided(pc, o["avoid"]):
			continue
		centres.append(pc)
		var patch_r := rng.randf_range(1.6, 3.4)
		var tint: Color = colors[rng.randi_range(0, colors.size() - 1)]
		carpet_x.append(_xf(pc + Vector3(0, 0.09, 0), rng.randf() * TAU,
			Vector3(patch_r, 1.0, patch_r * rng.randf_range(0.7, 1.0))))
		var carpet_col := tint.lerp(pal["leaf_dark"] as Color, 0.78)
		carpet_col.a = 0.62
		carpet_c.append(carpet_col)
		var n := int(rng.randf_range(20.0, 44.0) * float(pal["bloom"]))
		for i in n:
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * patch_r
			var pos := pc + Vector3(cos(a) * r, 0, sin(a) * r)
			pos.y = _veg_ground_y(o, pos)
			if _avoided(pos, o["avoid"]):
				continue
			var s := rng.randf_range(0.8, 1.5)
			stem_x.append(_xf(pos + Vector3(0, 0.21 * s, 0), 0.0,
				Vector3(s, s, s)))
			head_x.append(_xf(pos + Vector3(0, 0.45 * s, 0), rng.randf() * TAU,
				Vector3(s, s * 0.72, s)))
			head_c.append(colors[rng.randi_range(0, colors.size() - 1)])
			centre_x.append(_xf(pos + Vector3(0, 0.50 * s, 0), 0.0,
				Vector3(s, s, s)))
			flowers += 1
	var carpet_mesh := _disc_mesh(1.0, 24)
	# Soft radial alpha so patch edges melt into the grass, no hard disc.
	var carpet_mat := _veg_mat(Color.WHITE, true)
	carpet_mat.albedo_texture = texture("soft_dot")
	carpet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	carpet_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	carpet_mat.render_priority = 1  # over terrain, under blob shadows
	carpet_mesh.surface_set_material(0, carpet_mat)
	_veg_mm(root, carpet_mesh, carpet_x, carpet_c, "PetalCarpets", radius + 90.0)
	_veg_mm(root, _veg_cyl(0.014, 0.022, 0.42, _veg_mat(pal["stem"]), 5),
		stem_x, [], "FlowerStems", radius + 80.0)
	_veg_mm(root, _veg_sphere(0.09, _veg_mat(Color.WHITE, true, 0.10), 8),
		head_x, head_c, "FlowerHeads", radius + 80.0)
	_veg_mm(root, _veg_sphere(0.032, _veg_mat(Color(0.98, 0.78, 0.25)), 6),
		centre_x, [], "FlowerCentres", radius + 70.0)
	return {"flowers": flowers, "patches": centres.size(),
		"centres": centres, "root": root, "season": season,
		"species": (sf["names"] as Array).duplicate()}


## Harvestable berry bushes: leafy triple-lobe bush + ripe berry dots.
## Each returned node carries everything ecosystem.gd needs to hide the
## berries on harvest and restore them on respawn.
static func berry_bushes(parent: Node, centre: Vector3, radius: float,
		count: int, seed_v: int, opts: Dictionary = {}) -> Dictionary:
	var o := _veg_opts(opts)
	var pal := biome_palette(str(opts.get("biome", "forest")),
		str(opts.get("season", "summer")))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	count = clampi(int(float(count) * float(o["density"])), 0, 60)
	var bush_x: Array = []
	var bush_c: Array = []
	var berry_x: Array = []
	var nodes: Array = []
	var colliders: Array = []
	for i in count:
		var pos := _disc_point(rng, centre, radius, [])
		pos.y = _veg_ground_y(o, pos)
		if _avoided(pos, o["avoid"]):
			continue
		var s := rng.randf_range(0.75, 1.25)
		for lobe in 3:
			var a := TAU * float(lobe) / 3.0 + rng.randf()
			var off := Vector3(cos(a) * 0.38, 0.52, sin(a) * 0.38) * s
			bush_x.append(_xf(pos + off, rng.randf() * TAU,
				Vector3(s, s * 0.78, s)))
			bush_c.append((pal["leaf"] as Color).lerp(pal["accent"] as Color,
				rng.randf() * 0.5))
		var start := berry_x.size()
		var berry_n := rng.randi_range(10, 16)
		for b in berry_n:
			var a2 := rng.randf() * TAU
			var y := rng.randf_range(0.35, 0.95) * s
			var rr := rng.randf_range(0.45, 0.72) * s
			berry_x.append(_xf(pos + Vector3(cos(a2) * rr, y, sin(a2) * rr),
				0.0, Vector3.ONE * rng.randf_range(0.8, 1.25)))
		nodes.append({"kind": "berry", "pos": pos + Vector3(0, 0.6 * s, 0),
			"item": pal["berry_item"], "yield": rng.randi_range(2, 4),
			"respawn_s": 180.0, "berry_start": start,
			"berry_count": berry_n, "ready": true, "timer": 0.0,
			# Transforms returned, not read back: MultiMesh readback is
			# unreliable headless, and harvest/respawn needs exact values.
			"berry_xf": berry_x.slice(start, start + berry_n)})
		colliders.append({"pos": pos, "radius": 0.55 * s})
	var bush_mesh := _veg_sphere(0.62, _vertex_color_mat(leaf_material()), 10)
	_veg_mm(parent, bush_mesh, bush_x, bush_c, "BerryBushes", radius + 110.0)
	var berry_mmi := _veg_mm(parent,
		_veg_sphere(0.055, _veg_mat(pal["berry_color"], false, 0.18), 7),
		berry_x, [], "Berries", radius + 80.0)
	for node in nodes:
		node["berry_mmi"] = berry_mmi
	return {"count": nodes.size(), "nodes": nodes, "colliders": colliders,
		"berries": berry_x.size()}


## Harvestable herb nodes: fern clump + softly glowing buds + a faint
## ground ring so players can spot them. Item rotates by biome palette
## plus two alternates, so one scatter stocks three herb types.
static func herb_nodes(parent: Node, centre: Vector3, radius: float,
		count: int, seed_v: int, opts: Dictionary = {}) -> Dictionary:
	var o := _veg_opts(opts)
	var pal := biome_palette(str(opts.get("biome", "meadow")),
		str(opts.get("season", "summer")))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	count = clampi(int(float(count) * float(o["density"])), 0, 60)
	var items := [str(pal["herb_item"]), "healing_herb", "mana_mint"]
	var fern_x: Array = []
	var fern_c: Array = []
	var bud_x: Array = []
	var bud_c: Array = []
	var ring_x: Array = []
	var nodes: Array = []
	var bud_colors := [Color(0.55, 0.95, 0.45), Color(0.45, 0.80, 0.98),
		Color(0.85, 0.70, 0.98)]
	for i in count:
		var pos := _disc_point(rng, centre, radius, [])
		pos.y = _veg_ground_y(o, pos)
		if _avoided(pos, o["avoid"]):
			continue
		var s := rng.randf_range(0.8, 1.3)
		fern_x.append(_xf(pos, rng.randf() * TAU, Vector3(s, s * 0.8, s)))
		fern_c.append((pal["accent"] as Color).lerp(Color.WHITE, 0.15))
		var start := bud_x.size()
		for b in 5:
			var a := rng.randf() * TAU
			bud_x.append(_xf(pos + Vector3(cos(a) * 0.22 * s,
				rng.randf_range(0.35, 0.62) * s, sin(a) * 0.22 * s),
				0.0, Vector3.ONE))
			bud_c.append(bud_colors[i % bud_colors.size()])
		ring_x.append(_xf(pos + Vector3(0, 0.08, 0), 0.0,
			Vector3(0.55 * s, 1.0, 0.55 * s)))
		nodes.append({"kind": "herb", "pos": pos + Vector3(0, 0.45, 0),
			"item": items[i % items.size()], "yield": rng.randi_range(1, 3),
			"respawn_s": 150.0, "berry_start": start, "berry_count": 5,
			"ready": true, "timer": 0.0,
			"berry_xf": bud_x.slice(start, start + 5)})
	_veg_mm(parent, _fern_mesh(), fern_x, fern_c, "HerbFerns", radius + 90.0)
	var bud_mmi := _veg_mm(parent,
		_veg_sphere(0.06, _veg_mat(Color.WHITE, true, 0.55), 7),
		bud_x, bud_c, "HerbBuds", radius + 80.0)
	var ring_mesh := _ring_mesh(0.78, 1.0, 24)
	ring_mesh.surface_set_material(0,
		_veg_mat(Color(0.65, 0.95, 0.55), false, 0.25))
	_veg_mm(parent, ring_mesh, ring_x, [], "HerbRings", radius + 70.0)
	for node in nodes:
		node["berry_mmi"] = bud_mmi
	return {"count": nodes.size(), "nodes": nodes, "buds": bud_x.size()}


## Fallen logs (bark body, pale end caps, moss strip on top, shelf
## mushrooms) and stumps (bark drum, ringed top, root flares).
static func fallen_logs_stumps(parent: Node, centre: Vector3, radius: float,
		count: int, seed_v: int, opts: Dictionary = {}) -> Dictionary:
	var o := _veg_opts(opts)
	var pal := biome_palette(str(opts.get("biome", "forest")),
		str(opts.get("season", "summer")))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	count = clampi(int(float(count) * float(o["density"])), 0, 48)
	var log_x: Array = []
	var cap_x: Array = []
	var moss_x: Array = []
	var mush_x: Array = []
	var stump_x: Array = []
	var top_x: Array = []
	var root_x: Array = []
	var colliders: Array = []
	var logs := 0
	var stumps := 0
	for i in count:
		var pos := _disc_point(rng, centre, radius, [])
		pos.y = _veg_ground_y(o, pos)
		if _avoided(pos, o["avoid"]):
			continue
		var yaw := rng.randf() * TAU
		if i % 2 == 0:  # fallen log
			logs += 1
			var s := rng.randf_range(0.8, 1.4)
			var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI / 2.0)
			var mid := pos + Vector3(0, 0.30 * s, 0)
			log_x.append(Transform3D(basis.scaled(Vector3(s, s, s)), mid))
			var axis := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)
			for end_sign in [-1.0, 1.0]:
				var cap_basis := Basis(Vector3.UP, yaw) \
					* Basis(Vector3.RIGHT, PI / 2.0)
				cap_x.append(Transform3D(cap_basis.scaled(
					Vector3(s, 0.06, s)),
					mid + axis * (1.72 * s * end_sign)))
			moss_x.append(_xf(mid + Vector3(0, 0.26 * s, 0), yaw,
				Vector3(0.38 * s, 0.14 * s, 1.7 * s)))
			for m in rng.randi_range(2, 4):
				var t := rng.randf_range(-1.3, 1.3) * s
				mush_x.append(_xf(mid + axis * t
					+ Vector3(0.30 * s, 0.10 * s, 0), rng.randf() * TAU,
					Vector3.ONE * rng.randf_range(0.7, 1.2)))
			colliders.append({"pos": pos, "radius": 1.1 * s})
		else:  # stump
			stumps += 1
			var s2 := rng.randf_range(0.8, 1.3)
			stump_x.append(_xf(pos + Vector3(0, 0.32 * s2, 0), yaw,
				Vector3(s2, s2, s2)))
			top_x.append(_xf(pos + Vector3(0, 0.65 * s2, 0), yaw,
				Vector3(s2, 1.0, s2)))
			for r in 4:
				var a := yaw + TAU * float(r) / 4.0
				root_x.append(_xf(pos + Vector3(cos(a) * 0.48 * s2, 0.08,
					sin(a) * 0.48 * s2), a,
					Vector3(0.55 * s2, 0.16, 0.28 * s2)))
			moss_x.append(_xf(pos + Vector3(0, 0.58 * s2, -0.30 * s2), yaw,
				Vector3(0.45 * s2, 0.14 * s2, 0.45 * s2)))
			colliders.append({"pos": pos, "radius": 0.55 * s2})
	_veg_mm(parent, _veg_cyl(0.28, 0.34, 3.4, bark_material(), 9),
		log_x, [], "FallenLogs", radius + 130.0)
	_veg_mm(parent, _veg_cyl(0.30, 0.30, 1.0,
		_veg_mat(Color(0.82, 0.68, 0.48)), 9), cap_x, [], "LogEndCaps",
		radius + 110.0)
	_veg_mm(parent, _veg_sphere(0.5, _veg_mat(pal["leaf"]), 8),
		moss_x, [], "LogMoss", radius + 100.0)
	_veg_mm(parent, _veg_sphere(0.09, _veg_mat(Color(0.85, 0.55, 0.30)), 7),
		mush_x, [], "LogMushrooms", radius + 80.0)
	_veg_mm(parent, _veg_cyl(0.42, 0.52, 0.64, bark_material(), 10),
		stump_x, [], "Stumps", radius + 120.0)
	var top_mesh := _disc_mesh(0.42, 16)
	top_mesh.surface_set_material(0, _veg_mat(Color(0.85, 0.72, 0.52)))
	_veg_mm(parent, top_mesh, top_x, [], "StumpTops", radius + 100.0)
	_veg_mm(parent, _veg_sphere(0.5, bark_material(), 7),
		root_x, [], "StumpRoots", radius + 90.0)
	return {"logs": logs, "stumps": stumps, "colliders": colliders}


## Segment transform for a unit cylinder (r=1, h=1) stretched a->b.
static func _veg_segment_xf(a: Vector3, b: Vector3, r: float) -> Transform3D:
	var dir := b - a
	var len := maxf(dir.length(), 0.001)
	var basis := Basis(Quaternion(Vector3.UP, dir / len))
	return Transform3D(basis.scaled(Vector3(r, len, r)), (a + b) * 0.5)


## Vines climbing a ruin wall: zig-zag stems from the base, leaf cards
## denser toward the top, hanging tendrils off the top edge, sparse
## vine flowers. base_pos = wall base centre, yaw = wall facing.
static func vine_wall(parent: Node, base_pos: Vector3, width: float,
		height: float, yaw: float, seed_v: int,
		opts: Dictionary = {}) -> Dictionary:
	var pal := biome_palette("forest", str(opts.get("season", "summer")))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var root := Node3D.new()
	root.name = "VineWall"
	root.position = base_pos
	root.rotation.y = yaw
	parent.add_child(root)
	var stem_x: Array = []
	var leaf_x: Array = []
	var leaf_c: Array = []
	var flower_x: Array = []
	var vines := clampi(int(width * 1.6 * float(opts.get("density", 1.0))),
		2, 40)
	for v in vines:
		var x := rng.randf_range(-width * 0.48, width * 0.48)
		var top := height * rng.randf_range(0.55, 1.02)
		var prev := Vector3(x, 0.0, 0.10)
		var steps := maxi(3, int(top / 0.55))
		for s in steps:
			var t := float(s + 1) / float(steps)
			var next := Vector3(x + sin(t * 5.0 + float(v)) * 0.22,
				top * t, 0.10 + rng.randf_range(0.0, 0.08))
			stem_x.append(_veg_segment_xf(prev, next, 0.028))
			var leaf_n := 1 + (1 if rng.randf() < t else 0)
			for l in leaf_n:
				leaf_x.append(_xf(next + Vector3(
					rng.randf_range(-0.24, 0.24), rng.randf_range(-0.1, 0.15),
					0.10), rng.randf() * TAU,
					Vector3.ONE * rng.randf_range(0.45, 0.85)))
				leaf_c.append((pal["leaf"] as Color).lerp(
					pal["accent"] as Color, rng.randf()))
			if rng.randf() < 0.16:
				flower_x.append(_xf(next + Vector3(0, 0.05, 0.16), 0.0,
					Vector3.ONE))
			prev = next
	# Hanging tendrils from the top edge.
	var tendrils := clampi(int(width * 0.9), 2, 24)
	for t in tendrils:
		var x2 := rng.randf_range(-width * 0.48, width * 0.48)
		var drop := rng.randf_range(0.6, height * 0.45)
		var prev2 := Vector3(x2, height, 0.14)
		for s in 3:
			var next2 := Vector3(x2 + sin(float(s) * 1.7 + float(t)) * 0.12,
				height - drop * float(s + 1) / 3.0, 0.16)
			stem_x.append(_veg_segment_xf(prev2, next2, 0.020))
			leaf_x.append(_xf(next2, rng.randf() * TAU,
				Vector3.ONE * rng.randf_range(0.4, 0.7)))
			leaf_c.append(pal["accent"])
			prev2 = next2
	_veg_mm(root, _veg_cyl(1.0, 1.0, 1.0, _veg_mat(pal["stem"]), 5),
		stem_x, [], "VineStems", 150.0)
	_veg_mm(root, _fern_mesh(), leaf_x, leaf_c, "VineLeaves", 130.0)
	_veg_mm(root, _veg_sphere(0.06, _veg_mat(Color(0.95, 0.62, 0.78),
		false, 0.15), 7), flower_x, [], "VineFlowers", 110.0)
	return {"vines": vines, "tendrils": tendrils, "leaves": leaf_x.size(),
		"flowers": flower_x.size(), "root": root}


## Vine spiralling a ruin pillar/column.
static func vine_pillar(parent: Node, pos: Vector3, pillar_radius: float,
		height: float, seed_v: int, opts: Dictionary = {}) -> Dictionary:
	var pal := biome_palette("forest", str(opts.get("season", "summer")))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var stem_x: Array = []
	var leaf_x: Array = []
	var leaf_c: Array = []
	var turns := rng.randf_range(2.2, 3.4)
	var steps := maxi(10, int(height * 3.0))
	var prev := pos + Vector3(pillar_radius + 0.06, 0.0, 0.0)
	for s in steps:
		var t := float(s + 1) / float(steps)
		var a := t * turns * TAU
		var next := pos + Vector3(cos(a) * (pillar_radius + 0.06),
			height * t, sin(a) * (pillar_radius + 0.06))
		stem_x.append(_veg_segment_xf(prev, next, 0.030))
		if s % 2 == 0:
			leaf_x.append(_xf(next, rng.randf() * TAU,
				Vector3.ONE * rng.randf_range(0.45, 0.8)))
			leaf_c.append((pal["leaf"] as Color).lerp(
				pal["accent"] as Color, rng.randf()))
		prev = next
	_veg_mm(parent, _veg_cyl(1.0, 1.0, 1.0, _veg_mat(pal["stem"]), 5),
		stem_x, [], "VinePillarStems", 150.0)
	_veg_mm(parent, _fern_mesh(), leaf_x, leaf_c, "VinePillarLeaves", 130.0)
	return {"leaves": leaf_x.size(), "segments": stem_x.size()}


## Rocks with moss on their shaded NORTH side (-Z) and pale lichen
## crusts. moss_offsets are returned so tests can prove the north bias.
static func moss_lichen_rocks(parent: Node, centre: Vector3, radius: float,
		count: int, seed_v: int, opts: Dictionary = {}) -> Dictionary:
	var o := _veg_opts(opts)
	var pal := biome_palette(str(opts.get("biome", "forest")),
		str(opts.get("season", "summer")))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	count = clampi(int(float(count) * float(o["density"])), 0, 80)
	var rock_x: Array = []
	var rock_c: Array = []
	var moss_x: Array = []
	var moss_offsets: Array = []
	var lichen_x: Array = []
	var lichen_c: Array = []
	var colliders: Array = []
	var lichen_colors := [Color(0.72, 0.85, 0.62), Color(0.88, 0.62, 0.35),
		Color(0.78, 0.80, 0.74)]
	var rocks := 0
	for i in count:
		var pos := _disc_point(rng, centre, radius, [])
		pos.y = _veg_ground_y(o, pos)
		if _avoided(pos, o["avoid"]):
			continue
		rocks += 1
		var s := rng.randf_range(0.55, 1.5)
		rock_x.append(_xf(pos + Vector3(0, 0.34 * s, 0), rng.randf() * TAU,
			Vector3(s, s * rng.randf_range(0.65, 0.95), s)))
		var g := rng.randf_range(0.62, 0.92)
		rock_c.append(Color(g, g * 0.99, g * 0.94))
		# Moss cap: top of the rock, pushed to the north (-Z) face.
		for m in rng.randi_range(2, 3):
			var off := Vector3(rng.randf_range(-0.30, 0.30) * s,
				rng.randf_range(0.55, 0.82) * s,
				-rng.randf_range(0.25, 0.55) * s)
			moss_offsets.append(off)
			moss_x.append(_xf(pos + off, rng.randf() * TAU,
				Vector3(0.55 * s, 0.20 * s, 0.55 * s)))
		for l in rng.randi_range(2, 4):
			var a := rng.randf() * TAU
			lichen_x.append(_xf(pos + Vector3(cos(a) * 0.62 * s,
				rng.randf_range(0.25, 0.70) * s, sin(a) * 0.62 * s),
				rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.7, 1.4)))
			lichen_c.append(lichen_colors[rng.randi_range(0, 2)])
		if s > 1.0:
			colliders.append({"pos": pos, "radius": 0.55 * s})
	_veg_mm(parent, _veg_sphere(0.72, _vertex_color_mat(rock_material()), 9),
		rock_x, rock_c, "MossyRocks", radius + 140.0)
	_veg_mm(parent, _veg_sphere(0.5, _veg_mat(pal["leaf_dark"].lerp(
		pal["accent"], 0.35)), 8), moss_x, [], "NorthMoss", radius + 110.0)
	var lichen_mesh := _disc_mesh(0.16, 10)
	lichen_mesh.surface_set_material(0, _veg_mat(Color.WHITE, true))
	_veg_mm(parent, lichen_mesh, lichen_x, lichen_c, "Lichen",
		radius + 90.0)
	return {"rocks": rocks, "moss_patches": moss_x.size(),
		"lichen_patches": lichen_x.size(), "moss_offsets": moss_offsets,
		"colliders": colliders}


## Shore vegetation around a water disc. centre.y = water level.
## Reeds + cattails at the waterline, lily pads + blooms on the surface,
## kelp ribbons below it, grass tufts on the bank. (Water surface itself
## is lane E2 / lake_shore — this only adds the plants.)
static func shore_vegetation(parent: Node, centre: Vector3, radius: float,
		seed_v: int, opts: Dictionary = {}) -> Dictionary:
	var pal := biome_palette("shore", str(opts.get("season", "summer")))
	var density := clampf(float(opts.get("density", 1.0)), 0.0, 3.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var root := Node3D.new()
	root.name = "ShoreVegetation"
	root.position = centre
	parent.add_child(root)
	var reed_x: Array = []
	var reed_c: Array = []
	var cattail_stem_x: Array = []
	var cattail_head_x: Array = []
	var pad_x: Array = []
	var bloom_x: Array = []
	var bloom_c: Array = []
	var kelp_x: Array = []
	var kelp_c: Array = []
	var tuft_x: Array = []
	var tuft_c: Array = []
	var frog_anchors: Array = []
	var fish_anchors: Array = []
	var reed_n := clampi(int(radius * 5.0 * density), 0, 200)
	for i in reed_n:
		var a := rng.randf() * TAU
		var r := radius * rng.randf_range(0.95, 1.07)
		var s := rng.randf_range(1.0, 1.9)
		reed_x.append(_xf(Vector3(cos(a) * r, -0.15, sin(a) * r),
			rng.randf() * TAU, Vector3(s * 0.20, s * 0.88, s * 0.20)))
		reed_c.append((pal["leaf"] as Color).lerp(pal["accent"] as Color,
			rng.randf()))
		if i % 4 == 0:  # cattail among the reeds
			var pos := Vector3(cos(a) * r, 0.0, sin(a) * r)
			var h := rng.randf_range(1.15, 1.55)
			cattail_stem_x.append(_xf(pos + Vector3(0, h * 0.5 - 0.1, 0),
				0.0, Vector3(1, h, 1)))
			cattail_head_x.append(_xf(pos + Vector3(0, h - 0.05, 0), 0.0,
				Vector3(1, 1, 1)))
	var pad_n := clampi(int(radius * 1.8 * density), 0, 64)
	for i in pad_n:
		var a2 := rng.randf() * TAU
		var r2 := sqrt(rng.randf()) * radius * 0.85
		var s2 := rng.randf_range(0.55, 1.35)
		var pos2 := Vector3(cos(a2) * r2, 0.035, sin(a2) * r2)
		pad_x.append(_xf(pos2, rng.randf() * TAU, Vector3(s2, 1.0, s2)))
		if rng.randf() < 0.30:
			bloom_x.append(_xf(pos2 + Vector3(0.18, 0.10, 0.10), 0.0,
				Vector3.ONE * rng.randf_range(0.8, 1.2)))
			bloom_c.append((pal["flower"] as Array)[
				rng.randi_range(0, 2)])
	var kelp_n := clampi(int(radius * 2.6 * density), 0, 110)
	var kelp_top_y := -99.0
	for i in kelp_n:
		var a3 := rng.randf() * TAU
		var r3 := sqrt(rng.randf()) * radius * 0.88
		var s3 := rng.randf_range(1.4, 2.4)
		# Rooted on the bed, tips just under the surface (y < 0 local).
		kelp_x.append(_xf(Vector3(cos(a3) * r3, -2.05, sin(a3) * r3),
			rng.randf() * TAU, Vector3(s3 * 0.5, s3, s3 * 0.5)))
		kelp_c.append(Color(0.10, 0.42, 0.30).lerp(Color(0.25, 0.62, 0.38),
			rng.randf()))
		# Fern card is 0.85 tall: tip height relative to water level.
		kelp_top_y = maxf(kelp_top_y, -2.05 + 0.85 * s3)
	for i in clampi(int(radius * 4.0 * density), 0, 160):
		var a4 := rng.randf() * TAU
		var r4 := radius * rng.randf_range(1.05, 1.22)
		var s4 := rng.randf_range(0.8, 1.5)
		tuft_x.append(_xf(Vector3(cos(a4) * r4, 0.02, sin(a4) * r4),
			rng.randf() * TAU, Vector3(s4, s4, s4)))
		tuft_c.append((pal["leaf"] as Color).lerp(pal["accent"] as Color,
			rng.randf()))
	for i in 8:
		var a5 := TAU * float(i) / 8.0 + rng.randf_range(-0.2, 0.2)
		frog_anchors.append(centre + Vector3(cos(a5) * radius * 1.02, 0.05,
			sin(a5) * radius * 1.02))
		fish_anchors.append(centre + Vector3(
			cos(a5 + 0.4) * radius * rng.randf_range(0.35, 0.7), 0.0,
			sin(a5 + 0.4) * radius * rng.randf_range(0.35, 0.7)))
	_veg_mm(root, _fern_mesh(), reed_x, reed_c, "Reeds", radius + 90.0)
	_veg_mm(root, _veg_cyl(0.018, 0.026, 1.0, _veg_mat(pal["stem"]), 5),
		cattail_stem_x, [], "CattailStems", radius + 90.0)
	_veg_mm(root, _veg_cyl(0.055, 0.055, 0.34,
		_veg_mat(Color(0.36, 0.22, 0.12)), 7), cattail_head_x, [],
		"CattailHeads", radius + 90.0)
	var pad_mesh := _disc_mesh(0.42, 14)
	pad_mesh.surface_set_material(0, _veg_mat(Color(0.20, 0.48, 0.24)))
	_veg_mm(root, pad_mesh, pad_x, [], "LilyPads", radius + 100.0)
	_veg_mm(root, _veg_sphere(0.11, _veg_mat(Color.WHITE, true, 0.12), 8),
		bloom_x, bloom_c, "LilyBlooms", radius + 90.0)
	_veg_mm(root, _fern_mesh(), kelp_x, kelp_c, "Kelp", radius + 80.0)
	_veg_mm(root, _tuft_mesh(), tuft_x, tuft_c, "ShoreTufts", radius + 80.0)
	return {"reeds": reed_x.size(), "cattails": cattail_head_x.size(),
		"lily_pads": pad_x.size(), "lily_blooms": bloom_x.size(),
		"kelp": kelp_x.size(), "shore_tufts": tuft_x.size(),
		"frog_anchors": frog_anchors, "fish_anchors": fish_anchors,
		"kelp_root_y": -2.05, "kelp_top_y": kelp_top_y,
		"root": root}


## Biome undergrowth dispatch: the right plant mix per biome, with
## harvest nodes, critter anchors and colliders aggregated for
## ecosystem.gd. Flower patches are added separately (season rebuilds).
static func biome_undergrowth(parent: Node, centre: Vector3, radius: float,
		biome: String, season: String, seed_v: int,
		opts: Dictionary = {}) -> Dictionary:
	var pal := biome_palette(biome, season)
	var o := opts.duplicate()
	o["biome"] = pal["biome"]
	o["season"] = season
	var counts := {}
	var harvest: Array = []
	var colliders: Array = []
	var anchors := {"butterfly": [], "bee": [], "frog": [], "fish": [],
		"bird": [centre + Vector3(0, 16.0, 0)], "firefly": [centre]}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v + 777
	match str(pal["biome"]):
		"forest":
			var berry := berry_bushes(parent, centre, radius,
				clampi(int(radius * 0.22), 4, 22), seed_v + 1, o)
			var herb := herb_nodes(parent, centre, radius,
				clampi(int(radius * 0.20), 4, 20), seed_v + 2, o)
			var logs := fallen_logs_stumps(parent, centre, radius,
				clampi(int(radius * 0.20), 4, 20), seed_v + 3, o)
			var rocks := moss_lichen_rocks(parent, centre, radius,
				clampi(int(radius * 0.30), 5, 26), seed_v + 4, o)
			harvest.append_array(berry["nodes"])
			harvest.append_array(herb["nodes"])
			colliders.append_array(berry["colliders"])
			colliders.append_array(logs["colliders"])
			colliders.append_array(rocks["colliders"])
			counts["berry_bushes"] = berry["count"]
			counts["herb_nodes"] = herb["count"]
			counts["fallen_logs"] = logs["logs"]
			counts["stumps"] = logs["stumps"]
			counts["mossy_rocks"] = rocks["rocks"]
			counts["moss_patches"] = rocks["moss_patches"]
			counts["lichen_patches"] = rocks["lichen_patches"]
		"meadow":
			var berry2 := berry_bushes(parent, centre, radius,
				clampi(int(radius * 0.14), 3, 14), seed_v + 1, o)
			var herb2 := herb_nodes(parent, centre, radius,
				clampi(int(radius * 0.24), 4, 22), seed_v + 2, o)
			harvest.append_array(berry2["nodes"])
			harvest.append_array(herb2["nodes"])
			colliders.append_array(berry2["colliders"])
			counts["berry_bushes"] = berry2["count"]
			counts["herb_nodes"] = herb2["count"]
			# Clover carpets + dandelion clocks.
			var clover_x: Array = []
			var clover_c: Array = []
			for i in clampi(int(radius * 1.2), 8, 90):
				var pos := _disc_point(rng, centre, radius, [])
				pos.y = _veg_ground_y(o, pos)
				if _avoided(pos, o.get("avoid", [])):
					continue
				var s := rng.randf_range(0.8, 1.9)
				clover_x.append(_xf(pos + Vector3(0, 0.09, 0),
					rng.randf() * TAU, Vector3(s, 1.0, s)))
				var clover_col := (pal["leaf_dark"] as Color).lerp(
					pal["leaf"] as Color, rng.randf())
				clover_col.a = 0.55
				clover_c.append(clover_col)
			var clover_mesh := _disc_mesh(0.7, 14)
			var clover_mat := _veg_mat(Color.WHITE, true)
			clover_mat.albedo_texture = texture("soft_dot")
			clover_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			clover_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			clover_mat.render_priority = 1
			clover_mesh.surface_set_material(0, clover_mat)
			_veg_mm(parent, clover_mesh, clover_x, clover_c, "CloverCarpets",
				radius + 80.0)
			counts["clover_carpets"] = clover_x.size()
			var clock_x: Array = []
			var clock_stem_x: Array = []
			for i in clampi(int(radius * 0.9), 6, 70):
				var pos2 := _disc_point(rng, centre, radius, [])
				pos2.y = _veg_ground_y(o, pos2)
				if _avoided(pos2, o.get("avoid", [])):
					continue
				var s2 := rng.randf_range(0.8, 1.3)
				clock_stem_x.append(_xf(pos2 + Vector3(0, 0.24 * s2, 0),
					0.0, Vector3(s2, s2, s2)))
				clock_x.append(_xf(pos2 + Vector3(0, 0.52 * s2, 0), 0.0,
					Vector3.ONE * s2))
			_veg_mm(parent, _veg_cyl(0.012, 0.018, 0.48,
				_veg_mat(pal["stem"]), 5), clock_stem_x, [],
				"DandelionStems", radius + 70.0)
			_veg_mm(parent, _veg_sphere(0.075,
				_veg_mat(Color(0.96, 0.95, 0.90), false, 0.10), 8),
				clock_x, [], "DandelionClocks", radius + 70.0)
			counts["dandelion_clocks"] = clock_x.size()
		"shore":
			var shore := shore_vegetation(parent, centre, radius,
				seed_v + 5, o)
			for key in ["reeds", "cattails", "lily_pads", "lily_blooms",
					"kelp", "shore_tufts"]:
				counts[key] = shore[key]
			anchors["frog"] = shore["frog_anchors"]
			anchors["fish"] = shore["fish_anchors"]
			var herb3 := herb_nodes(parent,
				centre + Vector3(radius * 1.15, 0, 0), radius * 0.4,
				6, seed_v + 2, o)
			harvest.append_array(herb3["nodes"])
			counts["herb_nodes"] = herb3["count"]
		"mountain":
			var rocks2 := moss_lichen_rocks(parent, centre, radius,
				clampi(int(radius * 0.45), 6, 34), seed_v + 4, o)
			var berry3 := berry_bushes(parent, centre, radius,
				clampi(int(radius * 0.12), 3, 12), seed_v + 1, o)
			harvest.append_array(berry3["nodes"])
			colliders.append_array(rocks2["colliders"])
			colliders.append_array(berry3["colliders"])
			counts["mossy_rocks"] = rocks2["rocks"]
			counts["moss_patches"] = rocks2["moss_patches"]
			counts["lichen_patches"] = rocks2["lichen_patches"]
			counts["berry_bushes"] = berry3["count"]
			# Alpine cushion plants + pine saplings.
			var cushion_x: Array = []
			var cushion_c: Array = []
			for i in clampi(int(radius * 1.4), 10, 110):
				var pos3 := _disc_point(rng, centre, radius, [])
				pos3.y = _veg_ground_y(o, pos3)
				if _avoided(pos3, o.get("avoid", [])):
					continue
				var s3 := rng.randf_range(0.5, 1.1)
				cushion_x.append(_xf(pos3 + Vector3(0, 0.10 * s3, 0),
					rng.randf() * TAU, Vector3(s3, s3 * 0.35, s3)))
				cushion_c.append((pal["leaf"] as Color).lerp(
					pal["accent"] as Color, rng.randf()))
			_veg_mm(parent, _veg_sphere(0.55, _veg_mat(Color.WHITE, true), 9),
				cushion_x, cushion_c, "AlpineCushions", radius + 90.0)
			counts["alpine_cushions"] = cushion_x.size()
			var trunk_x: Array = []
			var cone_x: Array = []
			var cone_c: Array = []
			for i in clampi(int(radius * 0.35), 4, 30):
				var pos4 := _disc_point(rng, centre, radius, [])
				pos4.y = _veg_ground_y(o, pos4)
				if _avoided(pos4, o.get("avoid", [])):
					continue
				var s4 := rng.randf_range(0.7, 1.4)
				trunk_x.append(_xf(pos4 + Vector3(0, 0.35 * s4, 0), 0.0,
					Vector3(s4, s4, s4)))
				cone_x.append(_xf(pos4 + Vector3(0, 1.15 * s4, 0),
					rng.randf() * TAU, Vector3(s4, s4, s4)))
				cone_c.append((pal["leaf_dark"] as Color).lerp(
					pal["leaf"] as Color, rng.randf()))
			_veg_mm(parent, _veg_cyl(0.05, 0.08, 0.7, bark_material(), 6),
				trunk_x, [], "SaplingTrunks", radius + 100.0)
			_veg_mm(parent, _veg_cyl(0.02, 0.55, 1.7,
				_veg_mat(Color.WHITE, true), 8), cone_x, cone_c,
				"PineSaplings", radius + 110.0)
			counts["pine_saplings"] = cone_x.size()
		"cave":
			# Glowcap mushroom clusters, moss floor discs, lichen rocks,
			# hanging moss strands (ceiling_y opt, default +4 m).
			var cap_x: Array = []
			var cap_c: Array = []
			var stalk_x: Array = []
			var glow_colors := [Color(0.40, 0.95, 0.88),
				Color(0.65, 0.55, 0.98), Color(0.45, 0.85, 0.55)]
			for i in clampi(int(radius * 1.6), 10, 120):
				var pos5 := _disc_point(rng, centre, radius, [])
				pos5.y = _veg_ground_y(o, pos5)
				if _avoided(pos5, o.get("avoid", [])):
					continue
				var s5 := rng.randf_range(0.7, 1.6)
				stalk_x.append(_xf(pos5 + Vector3(0, 0.16 * s5, 0), 0.0,
					Vector3(s5, s5, s5)))
				cap_x.append(_xf(pos5 + Vector3(0, 0.36 * s5, 0),
					rng.randf() * TAU, Vector3(s5, s5 * 0.55, s5)))
				cap_c.append(glow_colors[rng.randi_range(0, 2)])
			_veg_mm(parent, _veg_cyl(0.035, 0.05, 0.32,
				_veg_mat(Color(0.82, 0.84, 0.78)), 6), stalk_x, [],
				"GlowcapStalks", radius + 80.0)
			_veg_mm(parent, _veg_sphere(0.16, _veg_mat(Color.WHITE, true,
				0.85), 9), cap_x, cap_c, "Glowcaps", radius + 90.0)
			counts["glowcaps"] = cap_x.size()
			var moss_floor_x: Array = []
			for i in clampi(int(radius * 1.1), 8, 80):
				var pos6 := _disc_point(rng, centre, radius, [])
				pos6.y = _veg_ground_y(o, pos6)
				var s6 := rng.randf_range(0.7, 1.8)
				moss_floor_x.append(_xf(pos6 + Vector3(0, 0.08, 0),
					rng.randf() * TAU, Vector3(s6, 1.0, s6)))
			var moss_mesh := _disc_mesh(0.8, 14)
			moss_mesh.surface_set_material(0, _veg_mat(pal["leaf_dark"]))
			_veg_mm(parent, moss_mesh, moss_floor_x, [], "CaveMossFloor",
				radius + 80.0)
			counts["cave_moss_discs"] = moss_floor_x.size()
			var ceiling_y := float(opts.get("ceiling_y", centre.y + 4.0))
			var strand_x: Array = []
			for i in clampi(int(radius * 0.8), 6, 60):
				var pos7 := _disc_point(rng, centre, radius * 0.9, [])
				var drop := rng.randf_range(0.7, 1.8)
				strand_x.append(_veg_segment_xf(
					Vector3(pos7.x, ceiling_y, pos7.z),
					Vector3(pos7.x + rng.randf_range(-0.15, 0.15),
						ceiling_y - drop, pos7.z), 0.035))
			_veg_mm(parent, _veg_cyl(1.0, 1.0, 1.0, _veg_mat(pal["leaf"]), 5),
				strand_x, [], "HangingMoss", radius + 80.0)
			counts["hanging_moss"] = strand_x.size()
			var rocks3 := moss_lichen_rocks(parent, centre, radius,
				clampi(int(radius * 0.3), 5, 24), seed_v + 4, o)
			counts["mossy_rocks"] = rocks3["rocks"]
			counts["lichen_patches"] = rocks3["lichen_patches"]
			colliders.append_array(rocks3["colliders"])
			var herb4 := herb_nodes(parent, centre, radius, 6,
				seed_v + 2, o)
			harvest.append_array(herb4["nodes"])
			counts["herb_nodes"] = herb4["count"]
	return {"biome": pal["biome"], "season": season, "counts": counts,
		"harvest_nodes": harvest, "colliders": colliders,
		"anchors": anchors, "palette": pal}


# ------------------------------------------------------- static batching --
## Lane 2 (world performance): runtime static-geometry batcher.
##
## Why runtime instead of editing every builder in main.gd: houses,
## villages, the palace, landmarks, chunk ruins and props are all built
## by main.gd (coordinator-owned, parallel lanes) from hundreds of
## individual _box()/_sphere()/_model() MeshInstance3D nodes. Each one is
## a draw call in the main pass AND in every directional-shadow split,
## which is how the town reached ~5.6k draw calls. This batcher is
## hooked from grass_field()/scatter_forest() (calls main.gd already
## makes), scans the host tree a few times a second, and merges every
## *static* MeshInstance3D into one ArrayMesh per (40 m cell, material,
## shadow-casting flag, interior flag). Dynamic content (player,
## enemies, villagers, adventurers, animals, dragons, horse, doors,
## windmill/waterwheel, loot, projectiles, trajectory, bars, moon) is
## excluded via the host's own registries plus a two-scan transform
## stability check, so nothing that moves is ever merged. Merging is
## lossless: same meshes, same materials, same world transforms, same
## UVs/normals; only the node count changes.
##
## It also applies the cheap culling the builders never set:
##  * sun shadow: 2 splits (was engine-default 4), 125 m max distance
##  * camera near/far 0.15/520, set at creation in main.gd and kept
##    here (was 0.05/700 for the first second, then 0.12/460: the
##    near/far ratio starved depth precision -> z-fighting on
##    overlapping ground layers, B2)
##  * shadow casters off for small props, flat ground slabs, island
##    undersides and house interiors (roof already shadows those)
##  * visibility ranges on merged cells, labels, actor models and
##    small-instance MultiMeshes (chunk tufts/flowers)
##  * distance toggling for chimney smoke / fireflies / pollen and for
##    fireplace/chandelier omni lights (lamp lights are main.gd-managed)
##  * AnimationPlayer.active off for far NPCs/enemies (poses freeze at
##    >110 m where they are a few pixels; boss/villains excluded)

static var _batcher_inst: Node = null


static func _ensure_batcher(parent: Node) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	if _batcher_inst != null and is_instance_valid(_batcher_inst):
		return
	for child in parent.get_children():
		if child.name == "WVBatcher":
			_batcher_inst = child
			return
	var b := Batcher.new()
	b.name = "WVBatcher"
	b.host = parent
	for m in building_materials().values():
		if m is Material:
			b.shared_mat_ids[(m as Material).get_instance_id()] = true
	parent.add_child(b)
	_batcher_inst = b


class Batcher:
	extends Node

	# Inner classes cannot see outer statics unqualified (parse error in
	# 4.3); alias the outer script to reach configure_sun_shadow().
	const _WV = preload("res://scripts/world_visuals.gd")
	const _Perf = preload("res://scripts/perf_core.gd")
	const CELL := 96.0  # B3: was 320 (frustum culling useless); 96 culls prims
	const SCAN_INTERVAL := 0.6

	var host: Node
	var shared_mat_ids := {}
	var _scan_t := 1.0
	var _hud_t := 0.3
	var _bake_busy := false
	var _quiet_scans := 0  # scans that merged nothing -> back off interval
	var _configured := false
	var _seen := {}          # instance_id -> Transform3D at first sight
	var _groups := {}        # key -> group Dictionary
	var _merged_root: Node3D
	var _merged_total := 0
	var _reported := false

	func _process(delta: float) -> void:
		_hud_t -= delta
		if _hud_t <= 0.0:
			_hud_t = 0.25
			if host != null and is_instance_valid(host):
				_tune_hud()
		_scan_t -= delta
		if _scan_t > 0.0:
			return
		# Full-tree scan every 0.6 s forever = periodic hitch. Once the
		# world is merged and scans come up quiet, back off to 2.4 s;
		# any new merge (chunk stream-in) snaps back to 0.6 s.
		_scan_t = SCAN_INTERVAL if _quiet_scans < 2 else \
			(1.2 if _quiet_scans < 5 else 5.0)
		if host == null or not is_instance_valid(host):
			return
		if not _configured:
			_configure()
		_scan()
		_cull_by_distance()

	# -- one-time renderer setup the builders left at engine defaults --
	func _configure() -> void:
		var sun: DirectionalLight3D = host.get("sun_light")
		var cam: Camera3D = host.get("camera")
		if sun == null and cam == null:
			return  # host not built yet; retry next scan
		_configured = true
		if sun:
			# Perf round 3: shared shadow budget (40 m, 1 ortho split);
			# see configure_sun_shadow. main's quality path caps at
			# the same SHADOW_MAX_DIST instead of re-stretching to 64.
			_WV.configure_sun_shadow(sun)
			sun.shadow_opacity = 0.85
		if cam:
			cam.near = 0.15
			cam.far = 520.0

	func _excluded_roots() -> Dictionary:
		var roots := {}
		var add := func(n: Variant) -> void:
			if n is Node and is_instance_valid(n):
				roots[(n as Node).get_instance_id()] = true
		add.call(host.get("player"))
		add.call(host.get("moon_node"))
		add.call(host.get("_windmill_blades"))
		add.call(host.get("_waterwheel"))
		add.call(host.get("waypoint_marker"))
		add.call(host.get("traj_ring"))
		add.call(host.get("traj_aoe_ring"))
		add.call(host.get("traj_beam"))
		add.call(host.get("lock_marker"))
		add.call(host.get("portal_node"))
		add.call(host.get("cape_node"))
		var horse: Variant = host.get("horse")  # nil on non-main hosts
		if horse is Dictionary and not horse.is_empty():
			add.call(horse.get("node"))
		for key in ["enemies", "animals", "villagers", "adventurers",
				"guards", "dragons", "loot", "xp_orbs", "projectiles", "effects",
				"player_projectiles", "enemy_projectiles"]:
			var arr: Variant = host.get(key)
			if arr is Array:
				for entry in arr:
					if entry is Dictionary:
						add.call(entry.get("node"))
						add.call(entry.get("bar_root"))
		var dots: Variant = host.get("traj_dots")
		if dots is Array:
			for d in dots:
				add.call(d)
		var houses: Variant = host.get("houses")
		if houses is Array:
			for h in houses:
				if h is Dictionary:
					add.call(h.get("door_pivot"))
		var gates: Variant = host.get("gates")
		if gates is Array:
			for g in gates:
				if g is Dictionary and g.get("doors") is Array:
					for pivot in g.doors:
						add.call(pivot)
		var remote: Variant = host.get("remote_players")
		if remote is Dictionary:
			for k in remote:
				if remote[k] is Dictionary:
					add.call(remote[k].get("node"))
		return roots

	func _actor_roots() -> Array:
		var out: Array = []
		# Guards included: they were missing, so every KayKit part
		# cast shadows and no part-LOD/label range applied to them.
		for key in ["enemies", "animals", "villagers", "adventurers",
				"guards"]:
			var arr: Variant = host.get(key)
			if arr is Array:
				for entry in arr:
					if entry is Dictionary and entry.get("node") is Node:
						out.append(entry)
		return out

	func _protected_materials() -> Dictionary:
		# Materials main.gd mutates at runtime (roof fade, glow pulse):
		# merging would freeze one house's roof state into a shared mesh.
		var mats := {}
		var glow: Variant = host.get("glow_mats")
		if glow is Array:
			for m in glow:
				if m is Material:
					mats[(m as Material).get_instance_id()] = true
		var shared := shared_mat_ids
		var houses: Variant = host.get("houses")
		if houses is Array:
			for h in houses:
				if h is Dictionary and h.get("roof_mats") is Array:
					for m in h.roof_mats:
						if m is Material and not shared.has(
								(m as Material).get_instance_id()):
							mats[(m as Material).get_instance_id()] = true
		return mats

	# Live needle + clock medallion over the baked minimap ring
	# (the ring/ticks/plaques bake; these two bits move).
	class NeedleOverlay:
		extends Control
		var heading := 0.0
		var clock_frac := 0.35
		var clock_text := ""
		func _init() -> void:
			mouse_filter = Control.MOUSE_FILTER_IGNORE
		func _draw() -> void:
			var c := size * 0.5
			var r := minf(size.x, size.y) * 0.485
			var na := -PI * 0.5 + heading
			var tip := c + Vector2(cos(na), sin(na)) * (r - 16.0)
			var base := c + Vector2(cos(na), sin(na)) * (r - 30.0)
			var side := Vector2(-sin(na), cos(na)) * 5.0
			draw_colored_polygon(PackedVector2Array(
				[tip, base + side, base - side]),
				Color(0.95, 0.80, 0.40, 0.95))
			var mc := Vector2(c.x, c.y + r - 2.0)
			var mr := 21.0
			draw_circle(mc + Vector2(0, 2), mr, Color(0, 0, 0, 0.45))
			draw_circle(mc, mr, Color(0.35, 0.24, 0.12))
			draw_circle(mc, mr * 0.9, Color(0.14, 0.105, 0.07))
			draw_arc(mc, mr * 0.9, 0, TAU, 36,
				Color(0.85, 0.68, 0.35), 1.8, true)
			var day := clock_frac > 0.25 and clock_frac < 0.75
			if day:
				draw_circle(mc + Vector2(0, -6), 5.0,
					Color(1.0, 0.82, 0.35))
			else:
				draw_circle(mc + Vector2(0, -6), 5.0,
					Color(0.75, 0.82, 1.0))
				draw_circle(mc + Vector2(2.5, -7.5), 4.2,
					Color(0.14, 0.105, 0.07))
			draw_string(ThemeDB.fallback_font,
				Vector2(mc.x - mr, mc.y + 15), clock_text,
				HORIZONTAL_ALIGNMENT_CENTER, mr * 2.0, 11,
				Color(0.93, 0.88, 0.78))

	# GL Compatibility canvas: a Label/Button font shadow breaks glyph
	# batching -- every character becomes its own draw call (measured:
	# 52-char power hint = 104 draws, plain = 1, outline-only = 3).
	# The HUD's ~780 canvas draws were mostly shadowed text. Strip the
	# shadow, keep/add a dark outline for the same contrast (outline
	# batches). Runs on a 0.25 s timer so chat/quest rows created at
	# runtime are caught quickly; tuned nodes are meta-marked.
	func _tune_hud() -> void:
		var stack: Array = []
		for child in host.get_children():
			if child is CanvasLayer:
				stack.append(child)
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			for child in node.get_children():
				stack.append(child)
			if not (node is Control) or node.has_meta("wv_hud_tuned"):
				continue
			var ctl := node as Control
			if not ctl.has_theme_color_override("font_shadow_color"):
				continue
			var sh := ctl.get_theme_color("font_shadow_color")
			if sh.a <= 0.01:
				continue
			ctl.set_meta("wv_hud_tuned", true)
			ctl.add_theme_color_override("font_shadow_color",
				Color(0, 0, 0, 0))
			ctl.add_theme_constant_override("shadow_offset_x", 0)
			ctl.add_theme_constant_override("shadow_offset_y", 0)
			if ctl.get_theme_constant("outline_size") <= 0:
				ctl.add_theme_constant_override("outline_size", 4)
				if not ctl.has_theme_color_override(
						"font_outline_color"):
					ctl.add_theme_color_override("font_outline_color",
						Color(0.05, 0.03, 0.01, 0.9))

		_sync_decor_bakes()

	# Static HUD panel decor (quest book, chat 9-slice, hotbar tray,
	# compass plate) is dozens of canvas commands per frame. Bake each
	# panel's own drawing (children hidden in the capture) to a texture
	# once, show it as a sibling TextureRect behind the panel, and set
	# panel self_modulate.a=0 (own drawing only; children stay live).
	# Rebakes when the panel size changes; rect syncs pos/size/visible/
	# modulate on the HUD timer (chat idle fade included via bg_alpha).
	func _sync_decor_bakes() -> void:
		for key in ["compass_panel_ui", "quest_tracker_ui", "chat_panel",
				"hotbar_tray_ui", "minimap_frame_ui"]:
			var panel: Variant = host.get(key)
			if not (panel is Control) or not is_instance_valid(panel):
				continue
			var ctl := panel as Control
			if ctl.size.x < 20.0 or ctl.size.y < 20.0 \
					or ctl.get_parent() == null:
				continue
			var rect: TextureRect = ctl.get_meta("wv_bake_rect") if ctl.has_meta("wv_bake_rect") else null
			if rect != null and is_instance_valid(rect):
				rect.position = ctl.position
				rect.size = ctl.size
				rect.visible = ctl.visible
				if key == "minimap_frame_ui":
					# Baked ring + live needle overlay replace the
					# original frame (vars still update via setters).
					rect.visible = true
					ctl.visible = false
					var ov: NeedleOverlay = ctl.get_meta("wv_needle") if ctl.has_meta("wv_needle") else null
					if ov == null or not is_instance_valid(ov):
						ov = NeedleOverlay.new()
						ctl.get_parent().add_child(ov)
						ctl.set_meta("wv_needle", ov)
					ov.position = ctl.position
					ov.size = ctl.size
					var h := float(ctl.get("heading"))
					var cf := float(ctl.get("clock_frac"))
					var ct := str(ctl.get("clock_text"))
					if absf(h - ov.heading) > 0.01 \
							or cf != ov.clock_frac \
							or ct != ov.clock_text:
						ov.heading = h
						ov.clock_frac = cf
						ov.clock_text = ct
						ov.queue_redraw()
				var a := ctl.modulate.a
				var bg: Variant = ctl.get("bg_alpha")
				if bg is float:
					a *= float(bg)
				rect.modulate = Color(ctl.modulate, a)
			var baked_size: Vector2 = ctl.get_meta("wv_baked_size") if ctl.has_meta("wv_baked_size") else Vector2.ZERO
			if baked_size.distance_to(ctl.size) > 2.0 and not _bake_busy:
				_bake_decor(ctl)

	func _bake_decor(ctl: Control) -> void:
		_bake_busy = true
		ctl.set_meta("wv_baked_size", ctl.size)
		var dup := ctl.duplicate() as Control
		var stack: Array = []
		for child in dup.get_children():
			stack.append(child)
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is CanvasItem:
				(n as CanvasItem).visible = false
			for child in n.get_children():
				stack.append(child)
		dup.position = Vector2.ZERO
		dup.size = ctl.size
		dup.modulate = Color.WHITE
		dup.self_modulate = Color.WHITE
		dup.visible = true
		var bg: Variant = dup.get("bg_alpha")
		if bg is float:
			dup.set("bg_alpha", 1.0)
		var vp := SubViewport.new()
		vp.size = Vector2i(ctl.size * 2.0)
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.gui_disable_input = true
		dup.scale = Vector2(2.0, 2.0)
		vp.add_child(dup)
		add_child(vp)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		vp.queue_free()
		_bake_busy = false
		if img == null or img.is_empty() or not is_instance_valid(ctl):
			return
		var rect: TextureRect = ctl.get_meta("wv_bake_rect") if ctl.has_meta("wv_bake_rect") else null
		if rect == null or not is_instance_valid(rect):
			rect = TextureRect.new()
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			rect.stretch_mode = TextureRect.STRETCH_SCALE
			ctl.get_parent().add_child(rect)
			ctl.get_parent().move_child(rect, ctl.get_index())
			ctl.set_meta("wv_bake_rect", rect)
		rect.texture = ImageTexture.create_from_image(img)
		rect.position = ctl.position
		rect.size = ctl.size
		rect.visible = ctl.visible
		ctl.self_modulate.a = 0.0

	func _scan() -> void:
		if _merged_root == null or not is_instance_valid(_merged_root):
			_merged_root = Node3D.new()
			_merged_root.name = "WVMergedStatic"
			host.add_child(_merged_root)
		var excluded := _excluded_roots()
		var protected := _protected_materials()
		var chunk_roots := {}
		var chunks: Variant = host.get("chunks")
		if chunks is Dictionary:
			for coord in chunks:
				if chunks[coord] is Dictionary \
						and chunks[coord].get("node") is Node:
					chunk_roots[(chunks[coord].node as Node)
						.get_instance_id()] = coord
		_prune_unloaded_chunks(chunks if chunks is Dictionary else {})
		var stack: Array = []
		for child in host.get_children():
			stack.append([child, null])
		while not stack.is_empty():
			var entry: Array = stack.pop_back()
			var node: Node = entry[0]
			var chunk_coord: Variant = entry[1]
			if chunk_roots.has(node.get_instance_id()):
				chunk_coord = chunk_roots[node.get_instance_id()]
			if node == self or node == _merged_root:
				continue
			if excluded.has(node.get_instance_id()):
				continue
			# E4: living/animated subtrees (ecosystem critters — frogs sit
			# still, so the stability check alone would merge + free them).
			if node.has_meta("wv_no_batch"):
				# Perf round 3: never merge these, but still cap their
				# authored visibility ranges once (env sites default
				# 170 m; 165 sites drawing individually at town).
				if not node.has_meta("wv_range_capped"):
					node.set_meta("wv_range_capped", true)
					_cap_subtree_ranges(node)
				continue
			if node is CanvasLayer or node is Control:
				continue
			for child in node.get_children():
				stack.append([child, chunk_coord])
			if node is MeshInstance3D:
				_consider(node as MeshInstance3D, protected, chunk_coord)
			elif node is MultiMeshInstance3D:
				_tune_multimesh(node as MultiMeshInstance3D)
			elif node is Label3D:
				_tune_label(node as Label3D, 20.0)  # signs (perf round 3)
		var merged_before := _merged_total
		_flush_groups()
		if _merged_total == merged_before:
			_quiet_scans += 1
		else:
			_quiet_scans = 0
		_tune_actors()
		if not _reported and _merged_total > 0:
			_reported = true
			var bake_groups := 0
			var bake_items := 0
			for key in _groups:
				if bool(_groups[key].get("bake", false)):
					bake_groups += 1
					bake_items += _groups[key].items.size()
			print("[WVBatcher] merged ", _merged_total,
				" static instances into ", _groups.size(),
				" cell groups (", bake_groups, " vertex-colour-baked, ",
				bake_items, " baked items)")

	# Cap geometry visibility ranges inside a no-batch subtree at
	# 118 m and trim small shadow casters, same rules as merged
	# statics. One walk per subtree root (meta-marked by caller).
	func _cap_subtree_ranges(root: Node) -> void:
		var stack: Array = [root]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			for child in n.get_children():
				stack.append(child)
			if n is GeometryInstance3D:
				var gi := n as GeometryInstance3D
				if gi.visibility_range_end > 118.0:
					gi.visibility_range_end = 118.0
					gi.visibility_range_end_margin = 14.0
				if n is MeshInstance3D and (n as MeshInstance3D).mesh:
					var aabb := (n as MeshInstance3D).global_transform \
						* (n as MeshInstance3D).mesh.get_aabb()
					if maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z)) < 3.5:
						gi.cast_shadow = \
							GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif n is Label3D:
				_tune_label(n as Label3D, 20.0)

	func _tune_label(label: Label3D, vis_end: float) -> void:
		if label.has_meta("wv_tuned"):
			return
		label.set_meta("wv_tuned", true)
		label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if label.visibility_range_end <= 0.0:
			label.visibility_range_end = vis_end

	# Ambient particle caps (once per emitter): camera-distance range
	# so culling does not wait for the scan timer, and an amount-ratio
	# ceiling so one emitter cannot exceed ~64 live particles.
	# One-shot/combat emitters and weather never reach here.
	func _tune_particle(node: GeometryInstance3D, range_m: float) -> void:
		if node.has_meta("wv_particle_tuned"):
			return
		node.set_meta("wv_particle_tuned", true)
		if node.visibility_range_end <= 0.0 \
				or node.visibility_range_end > range_m:
			node.visibility_range_end = range_m
			node.visibility_range_end_margin = 8.0
		var amount := int(node.get("amount"))
		if amount <= 64:
			return
		if node is GPUParticles3D:
			# amount_ratio exists on GPU particles only in 4.3;
			# CPUParticles3D.get("amount_ratio") returns null.
			var gp := node as GPUParticles3D
			if gp.amount_ratio >= 0.999:
				gp.amount_ratio = 64.0 / float(amount)
		elif node is CPUParticles3D:
			(node as CPUParticles3D).amount = 64

	func _tune_multimesh(mmi: MultiMeshInstance3D) -> void:
		if mmi.has_meta("wv_tuned") or mmi.multimesh == null:
			return
		var mm := mmi.multimesh
		if mm.mesh == null or mm.instance_count == 0:
			return
		mmi.set_meta("wv_tuned", true)
		# Sample instance origins/scales: spread decides whether a
		# visibility range is safe (range is measured from node origin).
		var lo := Vector3.INF
		var hi := -Vector3.INF
		var scale_sum := 0.0
		var samples := mini(mm.instance_count, 96)
		for i in samples:
			var xf := mm.get_instance_transform(
				int(float(i) / float(samples) * float(mm.instance_count - 1))
				if mm.instance_count > 1 else 0)
			lo = lo.min(xf.origin)
			hi = hi.max(xf.origin)
			scale_sum += xf.basis.get_scale().length() / sqrt(3.0)
		var avg_scale := scale_sum / float(samples)
		var mesh_size := mm.mesh.get_aabb().size
		var inst_h := mesh_size.y * avg_scale
		var spread := Vector2(hi.x - lo.x, hi.z - lo.z).length()
		var centre_dist := Vector2((lo.x + hi.x) * 0.5,
			(lo.z + hi.z) * 0.5).length()
		# Sky layers (stars) and other far-flung instances never cast.
		if centre_dist > 220.0 or lo.y > 60.0:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Small ground detail (chunk tufts/flowers, ferns, mushrooms):
		# shadow blobs are invisible, shadow-pass draws are not.
		elif inst_h < 3.4 and mesh_size.x * avg_scale < 4.2:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Small detail caps even when the builder set a loose range
		# (chunk detail shipped 105 m, env sites 170 m): pebbles,
		# clumps, tufts and flowers are subpixel past ~44 m, rocks
		# past ~68 m. Spread guard keeps island-wide batches (origin
		# at world centre, range would cull near instances) untouched;
		# tall batches (trees/landmarks) keep their builder range.
		if spread < 62.0 and inst_h < 2.6:
			var cap := 44.0 if inst_h < 1.0 else 68.0
			if mmi.visibility_range_end <= 0.0 \
					or mmi.visibility_range_end > cap:
				mmi.visibility_range_end = cap
				mmi.visibility_range_end_margin = 10.0
		elif mmi.visibility_range_end <= 0.0 and spread < 62.0:
			mmi.visibility_range_end = 100.0

	func _tune_actors() -> void:
		var player: Node3D = host.get("player")
		for entry in _actor_roots():
			var root: Node3D = entry.node
			if not is_instance_valid(root):
				continue
			if not root.has_meta("wv_actor_tuned"):
				root.set_meta("wv_actor_tuned", true)
				var stack: Array = [root]
				var parts: Array = []
				while not stack.is_empty():
					var n: Node = stack.pop_back()
					for c in n.get_children():
						stack.append(c)
					if n is MeshInstance3D:
						var mi := n as MeshInstance3D
						parts.append(mi)
						if mi.visibility_range_end <= 0.0:
							mi.visibility_range_end = 88.0  # actor parts (perf round 3)
					elif n is Label3D:
						_tune_label(n as Label3D, 16.0)  # nameplates (perf round 3)
				# Shadow-pass trim: a KayKit actor is 10-20 meshes, each
				# drawn again in both shadow splits. Keep casting on the
				# single largest part (body) only; the silhouette shadow
				# survives, ~90% of actor shadow draws do not.
				var biggest: MeshInstance3D = null
				var biggest_vol := -1.0
				for mi in parts:
					if mi.mesh:
						var sz: Vector3 = mi.mesh.get_aabb().size
						var vol := sz.x * sz.y * sz.z
						if vol > biggest_vol:
							biggest_vol = vol
							biggest = mi
				for mi in parts:
					if mi != biggest:
						mi.cast_shadow = \
							GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var lod_parts: Array = []
				for mi in parts:
					if mi.mesh:
						var sz2: Vector3 = mi.mesh.get_aabb().size \
							* mi.global_transform.basis.get_scale()
						lod_parts.append([mi, maxf(sz2.x,
							maxf(sz2.y, sz2.z)), mi == biggest])
				root.set_meta("wv_lod_parts", lod_parts)
			# Part LOD: small accessories/face bits are subpixel past
			# 15 m; hide them (restore when near). Body cast shadow
			# only inside 24 m (blob shadow carries beyond that).
			# Perf round 3 tightened 20/45/28 -> 15/34/24: town
			# actor parts were ~130 near meshes, most at 15-45 m.
			if player and root.has_meta("wv_lod_parts"):
				var adist := root.global_position.distance_to(
					player.global_position)
				for part in root.get_meta("wv_lod_parts"):
					var pmi: MeshInstance3D = part[0]
					if not is_instance_valid(pmi):
						continue
					var pdim := float(part[1])
					var show := adist < 15.0 or pdim >= 0.45
					if adist >= 34.0 and pdim < 0.8:
						show = false
					if pmi.visible != show:
						pmi.visible = show
					if bool(part[2]):
						var want_cast := \
							GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
							if adist < 24.0 else \
							GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						if pmi.cast_shadow != want_cast:
							pmi.cast_shadow = want_cast
			# Freeze far-away skeletal animation (CPU skinning + anim
			# evaluation); boss/villain poses stay live as landmarks.
			var anim: Variant = entry.get("anim")
			if player and anim is AnimationPlayer and is_instance_valid(anim) \
					and not bool(entry.get("boss", false)):
				var dist := root.global_position.distance_to(
					player.global_position)
				(anim as AnimationPlayer).active = dist < 115.0

	var _cull_cache: Array = []
	var _cull_cache_age := 99

	func _cull_by_distance() -> void:
		var player: Node3D = host.get("player")
		if player == null or not is_instance_valid(player):
			return
		var ppos := player.global_position
		var lamp_ids := {}
		var lamps: Variant = host.get("lamp_lights")
		if lamps is Array:
			for e in lamps:
				if e is Dictionary and e.get("light") is Node:
					lamp_ids[(e.light as Node).get_instance_id()] = true
		# B3: full-tree walk only to refresh the cache every ~10 culls
		# (new chunk FX/lights appear slowly); steady state iterates
		# just particles+lights. GPU particles culled too (was CPU only).
		_cull_cache_age += 1
		if _cull_cache_age >= 10:
			_cull_cache_age = 0
			_cull_cache.clear()
			var walk: Array = []
			for child in host.get_children():
				walk.append(child)
			while not walk.is_empty():
				var wn: Node = walk.pop_back()
				if wn is CanvasLayer or wn is Control or wn == _merged_root:
					continue
				for child in wn.get_children():
					walk.append(child)
				if wn is CPUParticles3D or wn is GPUParticles3D \
						or wn is OmniLight3D:
					_cull_cache.append(wn)
		var stack: Array = _cull_cache.duplicate()
		var omni_candidates: Array = []  # issue #2 light cap, applied below
		while not stack.is_empty():
			var node = stack.pop_back()  # untyped: freed cache entries must not error on assign
			if not is_instance_valid(node):
				continue
			if node is GPUParticles3D:
				var gp := node as GPUParticles3D
				# Particles never cast: GeometryInstance3D defaults to
				# cast ON, so ambient emitters were paying shadow-pass
				# draws for smoke/pollen blobs nobody can see.
				gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if not gp.one_shot and gp.amount <= 256 \
						and gp.name != "WeatherRain":
					_tune_particle(gp, 48.0)
					var near_g := gp.global_position.distance_squared_to(ppos) \
						< 42.0 * 42.0
					if gp.visible != near_g:
						gp.visible = near_g
						gp.emitting = near_g
			elif node is CPUParticles3D:
				var p := node as CPUParticles3D
				p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if not p.one_shot and p.amount <= 96:
					_tune_particle(p, 40.0)
					var near := p.global_position.distance_squared_to(ppos) \
						< 34.0 * 34.0
					if p.visible != near:
						p.visible = near
						p.emitting = near
			elif node is OmniLight3D:
				var light := node as OmniLight3D
				# Town lamps stay main.gd-managed (night-only, 65 m).
				# Zero-energy omnis (daytime lanterns) cost no shading
				# and must not eat a cap slot; their owner drives them.
				if not lamp_ids.has(light.get_instance_id()) \
						and light.light_energy > 0.01:
					omni_candidates.append(light)
		# Issue #2: cap live non-lamp omnis at BBPerf.MAX_ACTIVE_OMNI
		# nearest-by-relative-range within 42 m (was: all of them --
		# 51 live at town plaza). Losers hide only the light node;
		# emissive bulb/flame meshes stay, so distant glow survives.
		if not omni_candidates.is_empty():
			var dists: Array = []
			var ranges: Array = []
			for light in omni_candidates:
				dists.append((light as OmniLight3D).global_position
					.distance_to(ppos))
				ranges.append((light as OmniLight3D).omni_range)
			var mask := _Perf.omni_active_mask(dists, ranges)
			for i in omni_candidates.size():
				var light := omni_candidates[i] as OmniLight3D
				if is_instance_valid(light) and light.visible != bool(mask[i]):
					light.visible = bool(mask[i])

	func _qcol(c: Color) -> String:
		# Quantise to 1/10 steps so near-identical flat colours share one
		# merged group (first item's material wins; shift <= ~0.05).
		return Color(snappedf(c.r, 0.1), snappedf(c.g, 0.1),
			snappedf(c.b, 0.1), snappedf(c.a, 0.1)).to_html()

	func _mat_key(mat: Material, bake: bool = false) -> String:
		if mat is StandardMaterial3D:
			var m := mat as StandardMaterial3D
			# bake: albedo colour moves into vertex colours, so it
			# leaves the key and every tint of the same surface type
			# shares one merged group per cell (perf round 3).
			return "std|%s|%d|%.3f|%.3f|%d|%s|%.2f|%d|%d|%.2f|%d|%d|%s|%s|%d|%d|%.2f|%d|%d|%d|%d" % [
				"vcbake" if bake else _qcol(m.albedo_color),
				m.albedo_texture.get_instance_id() if m.albedo_texture else 0,
				# Roughness/specular MUST split groups: first material
				# wins, so a glossy disc merged into a matte group (or
				# vice versa) changed sheen = white patches (B2).
				snappedf(m.roughness, 0.1),
				snappedf(m.metallic_specular, 0.1),
				1 if m.emission_enabled else 0,
				_qcol(m.emission), snappedf(m.emission_energy_multiplier, 0.5),
				m.shading_mode, m.transparency, m.alpha_scissor_threshold,
				m.cull_mode, 1 if (bake or m.vertex_color_use_as_albedo) else 0,
				m.uv1_scale, m.uv1_offset, m.texture_filter,
				m.normal_texture.get_instance_id() if m.normal_texture else 0,
				m.normal_scale, 1 if m.normal_enabled else 0,
				m.blend_mode, m.depth_draw_mode, m.render_priority]
		return "mat%d" % mat.get_instance_id()

	# Vertex-colour bake eligibility (perf round 3): opaque or
	# alpha-scissor standard material (never alpha-blended: sorting),
	# no UV2. The item's albedo tint is baked per-vertex (multiplied
	# into existing vertex colours when present); the group material
	# is a white vertex-colour duplicate, so texture x tint is kept.
	# Emission is allowed: emission colour/energy stay in the group
	# key, only albedo moves to vertex colours. Scissor bake needs
	# tint alpha ~1 or the baked alpha would scissor extra texels.
	func _bake_eligible(mat: Material, mesh: Mesh, surf: int) -> bool:
		if not (mat is StandardMaterial3D):
			return false
		var m := mat as StandardMaterial3D
		if m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
			if m.albedo_color.a < 0.99:
				return false
		elif m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return false
		var arrays := mesh.surface_get_arrays(surf)
		if arrays.size() <= Mesh.ARRAY_INDEX:
			return false
		if arrays[Mesh.ARRAY_TEX_UV2] != null:
			return false
		# Existing vertex colours only bake when the material already
		# used them as albedo; otherwise they were ignored before and
		# baking would suddenly apply them (colour shift).
		if arrays[Mesh.ARRAY_COLOR] != null \
				and not m.vertex_color_use_as_albedo:
			return false
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if verts.is_empty() or verts.size() > 6000:
			return false
		if m.albedo_texture and arrays[Mesh.ARRAY_TEX_UV] == null:
			return false
		return true

	func _inside_house(pos: Vector3) -> bool:
		var houses: Variant = host.get("houses")
		if not (houses is Array):
			return false
		for h in houses:
			if not (h is Dictionary) or not h.has("pos"):
				continue
			var local: Vector3 = Basis(Vector3.UP,
				-float(h.get("rot_y", 0.0))) * (pos - (h.pos as Vector3))
			if absf(local.x) < 4.6 and absf(local.z) < 4.1 \
					and pos.y > -0.5 and pos.y < 4.2:
				return true
		return false

	# Statics that cannot merge (shader/transparent/protected material)
	# still get distance culling + shadow trim by size. Origin-based
	# range, so skip huge/offset meshes (water, terrain sheets).
	func _tune_unmerged(mi: MeshInstance3D, aabb: AABB) -> void:
		var max_dim := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
		if max_dim > 40.0:
			return
		if max_dim < 3.5:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var want := 38.0 if max_dim < 1.0 else (56.0 if max_dim < 3.0 \
			else 96.0)  # perf round 3 (was 42/64/132)
		if mi.visibility_range_end <= 0.0 \
				or mi.visibility_range_end > want:
			mi.visibility_range_end = want
			mi.visibility_range_end_margin = 10.0

	func _consider(mi: MeshInstance3D, protected: Dictionary,
			chunk_coord: Variant = null) -> void:
		if mi.has_meta("wv_done") or mi.mesh == null or not mi.visible:
			return
		if not mi.is_visible_in_tree():
			return
		var id := mi.get_instance_id()
		var xf := mi.global_transform
		if not _seen.has(id):
			_seen[id] = xf
			return  # first sight: let builder code finish mutating it
		var prev: Transform3D = _seen[id]
		if prev.origin.distance_squared_to(xf.origin) > 0.000001 \
				or not prev.basis.is_equal_approx(xf.basis):
			_seen[id] = xf
			return  # moved between scans: not static (yet)
		mi.set_meta("wv_done", true)
		_seen.erase(id)
		if mi.skin != null:
			return
		var mesh := mi.mesh
		if mesh is ArrayMesh \
				and (mesh as ArrayMesh).get_blend_shape_count() > 0:
			return
		if xf.basis.determinant() <= 0.0:
			return
		var aabb := xf * mesh.get_aabb()
		var max_dim := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
		# Effective material per surface; bail on anything dynamic,
		# transparent-sorted, billboarded or shader-driven.
		var surf_mats: Array = []
		var surf_bake: Array = []
		for s in mesh.get_surface_count():
			var mat: Material = mi.material_override
			if mat == null:
				mat = mi.get_surface_override_material(s)
			if mat == null:
				mat = mesh.surface_get_material(s)
			if mat == null or protected.has(mat.get_instance_id()):
				_tune_unmerged(mi, aabb)
				return
			if mat is ShaderMaterial:
				_tune_unmerged(mi, aabb)
				return
			if mat is StandardMaterial3D:
				var sm := mat as StandardMaterial3D
				if sm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA \
						or sm.transparency == \
							BaseMaterial3D.TRANSPARENCY_ALPHA_HASH \
						or sm.billboard_mode != \
							BaseMaterial3D.BILLBOARD_DISABLED \
						or sm.no_depth_test:
					_tune_unmerged(mi, aabb)
					return
				if sm.vertex_color_use_as_albedo:
					var arrays := mesh.surface_get_arrays(s)
					if arrays.size() <= Mesh.ARRAY_COLOR \
							or arrays[Mesh.ARRAY_COLOR] == null:
						_tune_unmerged(mi, aabb)
						return
			surf_mats.append(mat)
			surf_bake.append(_bake_eligible(mat, mesh, s))
		var interior := _inside_house(aabb.get_center())
		var cast := mi.cast_shadow != \
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if max_dim < 3.5:
			cast = false  # small props: shadow blob invisible, pass is not
		if aabb.size.y < 0.55 and aabb.size.x * aabb.size.z > 18.0:
			cast = false  # ground/path/plaza/courtyard slabs
		if aabb.get_center().y < -1.5 and aabb.size.y > 4.0:
			cast = false  # island underside cones
		if interior:
			cast = false  # roof shadows the interior already
		var centre := aabb.get_center()
		var big := aabb.size.x > 55.0 or aabb.size.z > 55.0
		var cell := Vector2i(floori(centre.x / CELL), floori(centre.z / CELL))
		for s in mesh.get_surface_count():
			var mat: Material = surf_mats[s]
			var bake: bool = surf_bake[s]
			# Cast/interior are group aggregates, not key splits:
			# splitting doubled groups for the same material+cell.
			var key := "%s|%s|%s" % [
				"big" if big else str(cell), _mat_key(mat, bake),
				"vc" if (mat is StandardMaterial3D and
					(mat as StandardMaterial3D).vertex_color_use_as_albedo)
					else ""]
			if not _groups.has(key):
				var group_mat: Material = mat
				if bake:
					var dup := (mat as StandardMaterial3D).duplicate() \
						as StandardMaterial3D
					dup.albedo_color = Color.WHITE
					dup.vertex_color_use_as_albedo = true
					group_mat = dup
				_groups[key] = {
					"mat": group_mat, "bake": bake,
					"cast": cast, "interior": interior,
					"big": big,
					"centre": Vector3(centre.x, 0, centre.z) if big else
						Vector3((cell.x + 0.5) * CELL, 0,
							(cell.y + 0.5) * CELL),
					"items": [], "pending": [], "mi": null,
					"max_dim": 0.0, "aabb": AABB(),
				}
			var group: Dictionary = _groups[key]
			group.max_dim = maxf(float(group.max_dim), max_dim)
			group.cast = bool(group.cast) or cast
			group.interior = bool(group.interior) and interior
			group.pending.append({
				"node": mi, "mesh": mesh, "surf": s, "xf": xf,
				"aabb": aabb, "chunk": chunk_coord, "bake": bake,
				"tint": (mat as StandardMaterial3D).albedo_color
					if mat is StandardMaterial3D else Color.WHITE,
				"baked": {},
			})

	func _prune_unloaded_chunks(chunks: Dictionary) -> void:
		# Chunk ground/ruins merged into cell groups must not outlive
		# their chunk: on unload, drop those items and rebuild, or the
		# regenerated chunk would double-draw (z-fight) forever.
		for key in _groups:
			var group: Dictionary = _groups[key]
			var kept: Array = []
			var dropped := false
			for item in group.items:
				if item.chunk != null and not chunks.has(item.chunk):
					dropped = true
				else:
					kept.append(item)
			if dropped:
				group.items = kept
				if kept.is_empty():
					if group.mi != null and is_instance_valid(group.mi):
						(group.mi as Node3D).visible = false
						(group.mi as Node).queue_free()
					group.mi = null
				else:
					_rebuild(group)

	func _flush_groups() -> void:
		for key in _groups:
			var group: Dictionary = _groups[key]
			if group.pending.is_empty():
				continue
			# Lone items merge too: same draw count, but they gain the
			# cast/visibility tuning, and multi-surface models never
			# end up half-merged (original freed, one surface pending).
			for item in group.pending:
				group.items.append(item)
				var node: Node = item.node
				if is_instance_valid(node) and not node.has_meta("wv_freed"):
					node.set_meta("wv_freed", true)
					# Merged copy renders this frame; hide the original now
					# or both draw once = z-fight flash every scan (B2).
					(node as Node3D).visible = false
					node.queue_free()
					_merged_total += 1
			group.pending.clear()
			_rebuild(group)

	# Bake one item's surface into cell-relative arrays with the
	# material tint as vertex colour. Cached on the item: rebuilds
	# (chunk stream-in) then only concatenate + offset indices.
	# SurfaceTool.append_from cannot do this (set_color is ignored
	# and colourless sources commit black vertex colours).
	func _bake_item(item: Dictionary, centre: Vector3) -> Dictionary:
		if not (item.baked as Dictionary).is_empty():
			return item.baked
		var arrays: Array = (item.mesh as Mesh).surface_get_arrays(item.surf)
		var rel := Transform3D(Basis.IDENTITY, -centre) \
			* (item.xf as Transform3D)
		var nmat := rel.basis.inverse().transposed()
		var src_v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var src_n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var n := src_v.size()
		var verts := PackedVector3Array()
		verts.resize(n)
		var normals := PackedVector3Array()
		normals.resize(n)
		var tangents := PackedFloat32Array()
		tangents.resize(n * 4)
		var src_t: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] \
			if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
		for i in n:
			verts[i] = rel * src_v[i]
			normals[i] = (nmat * src_n[i]).normalized() \
				if src_n.size() == n else Vector3.UP
			if src_t.size() == n * 4:
				var tv := (rel.basis * Vector3(
					src_t[i * 4], src_t[i * 4 + 1], src_t[i * 4 + 2])).normalized()
				tangents[i * 4] = tv.x
				tangents[i * 4 + 1] = tv.y
				tangents[i * 4 + 2] = tv.z
				tangents[i * 4 + 3] = src_t[i * 4 + 3]
			else:
				tangents[i * 4] = 1.0
				tangents[i * 4 + 3] = 1.0
		var cols := PackedColorArray()
		cols.resize(n)
		var src_c: PackedColorArray = arrays[Mesh.ARRAY_COLOR] \
			if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		if src_c.size() == n:
			for i in n:
				cols[i] = src_c[i] * (item.tint as Color)
		else:
			cols.fill(item.tint)
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] \
			if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		if uvs.size() != n:
			uvs = PackedVector2Array()
			uvs.resize(n)
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] \
			if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(n)
			for i in n:
				idx[i] = i
		item.baked = {"verts": verts, "normals": normals,
			"tangents": tangents, "cols": cols, "uvs": uvs, "idx": idx}
		return item.baked

	func _rebuild_baked(group: Dictionary, centre: Vector3) -> Mesh:
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var tangents := PackedFloat32Array()
		var cols := PackedColorArray()
		var uvs := PackedVector2Array()
		var idx := PackedInt32Array()
		for item in group.items:
			var b := _bake_item(item, centre)
			var base := verts.size()
			verts.append_array(b.verts)
			normals.append_array(b.normals)
			tangents.append_array(b.tangents)
			cols.append_array(b.cols)
			uvs.append_array(b.uvs)
			var src_idx: PackedInt32Array = b.idx
			var off := idx.size()
			idx.resize(off + src_idx.size())
			for i in src_idx.size():
				idx[off + i] = src_idx[i] + base
		if verts.is_empty():
			return null
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = tangents
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh

	func _rebuild(group: Dictionary) -> void:
		var centre: Vector3 = group.centre
		var merged_aabb := AABB()
		var first := true
		for item in group.items:
			var local_aabb: AABB = Transform3D(Basis.IDENTITY, -centre) \
				* (item.aabb as AABB)
			merged_aabb = local_aabb if first \
				else merged_aabb.merge(local_aabb)
			first = false
		var mesh: Mesh = null
		if bool(group.get("bake", false)):
			mesh = _rebuild_baked(group, centre)
		else:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for item in group.items:
				var rel := Transform3D(Basis.IDENTITY, -centre) \
					* (item.xf as Transform3D)
				st.append_from(item.mesh, item.surf, rel)
			mesh = st.commit()
		if mesh == null:
			return
		mesh.surface_set_material(0, group.mat)
		var mi: MeshInstance3D = group.mi
		if mi == null or not is_instance_valid(mi):
			mi = MeshInstance3D.new()
			mi.name = "MergedCell"
			# force_readable_name: duplicates otherwise become
			# @MeshInstance3D@N and name-based census/attribution
			# silently misses every merged cell but the first.
			_merged_root.add_child(mi, true)
			group.mi = mi
		mi.mesh = mesh
		mi.position = centre
		mi.custom_aabb = merged_aabb.grow(0.5)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
			if group.cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if group.big:
			mi.visibility_range_end = 0.0
		elif group.interior:
			mi.visibility_range_end = 72.0
		elif not group.cast and float(group.max_dim) < 2.0:
			mi.visibility_range_end = 76.0  # perf round 3
		else:
			mi.visibility_range_end = 124.0  # perf round 3 (was 182)
		mi.visibility_range_end_margin = 12.0
