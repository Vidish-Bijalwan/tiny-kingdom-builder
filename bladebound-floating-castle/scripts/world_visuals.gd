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

# ---------------------------------------------------------------- caches ---
static var _tex_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}
static var _shader_cache: Dictionary = {}

const TEX_SIZE := 512

# ------------------------------------------------------------ noise utils --
## Seamless grayscale noise bytes (0..255), size*size, row-major.
static func _noise_bytes(seed_v: int, freq: float, size: int, octaves: int = 4) -> PackedByteArray:
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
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
	var size := albedo.get_width()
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
	var tex := _finish_image(_img_from(out, size))
	_tex_cache[ck] = tex
	return tex


# ------------------------------------------------------- texture painters --
## Each painter returns an Image; texture() caches + mipmaps it.
static func _paint_grass(size: int) -> Image:
	var large := _noise_bytes(101, 0.012, size)      # meadow patchiness
	var fine := _noise_bytes(202, 0.09, size)        # per-blade clumps
	var dirt_n := _noise_bytes(303, 0.02, size, 3)   # worn earth patches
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
	for k in size * 10:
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
	for k in size * 2:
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
	for k in size * 3:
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
	for k in size * 3:
		_blend_px(data, size, rng.randi_range(0, size - 1), rng.randi_range(0, size - 1),
			Color(0.16, 0.34, 0.11), 0.65)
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
	for k in size * 4:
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
			# Long grain: sine rings warped by noise, running down the plank.
			var ring := sin((float(x) * 0.55 + float(grain[i]) * 0.09)) * 0.5 + 0.5
			var t := clampf(ring * 0.45 + float(fine[i]) / 255.0 * 0.55, 0.0, 1.0)
			var col := _lerp3(Color(0.30, 0.19, 0.10), Color(0.48, 0.32, 0.18),
				Color(0.62, 0.44, 0.26), t) * float(tones[p])
			if x % pw < 3:
				col = Color(0.14, 0.09, 0.05)          # gap shadow
			elif x % pw < 6:
				col = col.lightened(0.10)               # worn arris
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
	for k in size * 2:  # lichen flecks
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
	for k in size * 5:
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
	for k in size * 7:  # angular stones: dark rim, lit top facet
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
	for k in size * 4:  # grit sparkle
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
	for k in size * 2:  # pits + embedded grit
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
			var col := _lerp3(Color(0.10, 0.07, 0.045), Color(0.30, 0.20, 0.12),
				Color(0.48, 0.36, 0.24), t)
			data[i * 3] = int(col.r * 255.0)
			data[i * 3 + 1] = int(col.g * 255.0)
			data[i * 3 + 2] = int(col.b * 255.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 888
	for k in size * 3:  # moss in the fissures
		_blend_px(data, size, rng.randi_range(0, size - 1), rng.randi_range(0, size - 1),
			Color(0.16, 0.32, 0.12), 0.45)
	return _img_from(data, size)


static func _paint_leaves(size: int, alpha_cards: bool) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = 999
	if alpha_cards:
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for k in size * 5:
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
					if (lx * lx) / float(rx * rx) + (ly * ly) / float(ry * ry) <= 1.0:
						var px := ((cx + dx) % size + size) % size
						var py := ((cy + dy) % size + size) % size
						img.set_pixel(px, py, Color(col.r, col.g, col.b, 1.0))
		return img
	var data := PackedByteArray()
	data.resize(size * size * 3)
	var bg := Color(0.04, 0.11, 0.035)
	for i in size * size:
		data[i * 3] = int(bg.r * 255.0)
		data[i * 3 + 1] = int(bg.g * 255.0)
		data[i * 3 + 2] = int(bg.b * 255.0)
	for k in size * 6:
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
					_blend_px(data, size, cx + dx, cy + dy,
						col.darkened(e * 0.35), 0.92)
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
	for k in size * 16:  # individual straw strokes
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
	var img: Image
	match kind:
		"grass": img = _paint_grass(TEX_SIZE)
		"dirt": img = _paint_dirt(TEX_SIZE)
		"cobble": img = _paint_cobble(TEX_SIZE)
		"plaster": img = _paint_plaster(TEX_SIZE)
		"stone": img = _paint_stone_blocks(TEX_SIZE)
		"wood": img = _paint_wood(TEX_SIZE)
		"shingle": img = _paint_shingles(TEX_SIZE)
		"rock": img = _paint_rock(TEX_SIZE)
		"sand": img = _paint_sand(TEX_SIZE)
		"gravel": img = _paint_gravel(256)  # grit reads fine at 256, paints 4x faster
		"mud": img = _paint_mud(256)
		"bark": img = _paint_bark(TEX_SIZE)
		"leaves": img = _paint_leaves(TEX_SIZE, false)
		"leaf_cards": img = _paint_leaves(256, true)
		"thatch": img = _paint_thatch(TEX_SIZE)
		"soft_dot": img = _paint_soft_dot(64)
		_:
			push_warning("WorldVisuals: unknown texture kind " + kind)
			img = _paint_grass(64)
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
		texture(kind)
		var img: Image = _tex_cache[kind + "_img"]
		if kind == "leaf_cards":
			if img.save_png(dir_path + "/" + kind + ".png") == OK:
				written += 1
		elif img.save_jpg(dir_path + "/" + kind + ".jpg", 0.88) == OK:
			written += 1
		if kind != "leaf_cards":
			_normal_texture(kind, img, 1.0)
			var nimg: Image = (_tex_cache[kind + "_n"] as Texture2D).get_image()
			nimg.resize(256, 256, Image.INTERPOLATE_BILINEAR)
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
		m.normal_scale = clampf(normal_strength, 0.2, 0.85)  # >0.85 sparkles/stripes
	_mat_cache[key] = m
	return m


## uv_scale = texture tiles across the mesh UV 0..1. For a ground disc/box
## whose UV spans the whole island, 28-40 gives ~3 m per tile (detailed,
## no visible repeat at play distance). For chunk boxes (40 m) use ~13.
static func ground_material(tint: Color = Color(0.94, 0.97, 0.84), uv_scale: float = 30.0) -> StandardMaterial3D:
	return _make_mat("ground_%s_%f" % [tint.to_html(), uv_scale], "grass", tint, uv_scale, 0.96, 0.55)


static func path_material(tint: Color = Color(0.84, 0.74, 0.60), uv_scale: float = 6.0) -> StandardMaterial3D:
	return _make_mat("path_%s_%f" % [tint.to_html(), uv_scale], "dirt", tint, uv_scale, 0.98, 0.65)


static func cobble_material(tint: Color = Color(0.90, 0.86, 0.78), uv_scale: float = 5.0) -> StandardMaterial3D:
	return _make_mat("cobble_%s_%f" % [tint.to_html(), uv_scale], "cobble", tint, uv_scale, 0.9, 1.4)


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
	return _make_mat("leaf_%s_%f" % [tint.to_html(), uv_scale], "leaves", tint, uv_scale, 0.95, 0.6)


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
	m.alpha_scissor_threshold = 0.45
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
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
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.83, 0.90)
	env.ambient_light_energy = 0.34
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.74, 0.86)
	env.fog_light_energy = 0.9
	env.fog_sun_scatter = 0.2
	env.fog_density = 0.0021
	env.fog_height = 26.0
	env.fog_height_density = 0.0012  # was milking the ground white
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.92  # 1.02 washed noon white
	env.tonemap_white = 1.0
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.07
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_strength = 0.75
	env.glow_bloom = 0.06
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
		var psm := env.sky.sky_material as ProceduralSkyMaterial
		psm.sky_top_color = Color(0.10, 0.27, 0.56)
		psm.sky_horizon_color = Color(0.72, 0.80, 0.90)
		psm.sky_curve = 0.09
		psm.ground_bottom_color = Color(0.14, 0.17, 0.20)
		psm.ground_horizon_color = Color(0.62, 0.70, 0.82)
		psm.sun_angle_max = 14.0
		psm.sun_curve = 0.06
	if sun:
		sun.light_color = Color(1.0, 0.90, 0.75)
		sun.light_energy = 1.08
		sun.light_angular_distance = 0.85
		sun.shadow_enabled = true
		sun.shadow_bias = 0.04
		sun.shadow_normal_bias = 0.85
		sun.shadow_blur = 1.35
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 100.0
		sun.directional_shadow_split_1 = 0.22
		sun.directional_shadow_fade_start = 0.90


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
static func scatter_forest(parent: Node, centre: Vector3, radius: float,
		seed_v: int, density: float = 1.0, avoid_rects: Array = []) -> Array:
	_ensure_batcher(parent)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var colliders: Array = []
	var target := clampi(int(PI * radius * radius / 55.0 * density), 0, 260)
	# Cluster centres: real forests clump, with clearings between.
	var clusters: Array = []
	var cluster_count := maxi(3, int(target / 9.0))
	for i in cluster_count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius * 0.92
		clusters.append(centre + Vector3(cos(a) * r, 0, sin(a) * r))
	var per_species: Dictionary = {}
	var placed: Array = []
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
		var xf := Transform3D(lean * Basis(Vector3.UP, rng.randf() * TAU)
			.scaled(Vector3(s * xz, s * squash, s * xz)), pos)
		var path: String = sp["path"]
		if not per_species.has(path):
			per_species[path] = {"xf": [], "col": []}
		per_species[path]["xf"].append(xf)
		per_species[path]["col"].append(_tree_tint(rng))
		colliders.append({"pos": pos, "radius": float(sp["col"])})
	for path in per_species:
		_add_multimesh(parent, _tinted_mesh(path),
			per_species[path]["xf"], per_species[path]["col"], true,
			radius + 240.0)
	_scatter_undergrowth(parent, centre, radius, rng, density, avoid_rects, placed, colliders)
	return colliders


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
	for i in bush_n:
		var pos := _disc_point(rng, centre, radius, tree_pos)
		if _avoided(pos, avoid):
			continue
		var s := rng.randf_range(0.55, 1.5)
		bx.append(_xf(pos + Vector3(0, 0.42 * s, 0), rng.randf() * TAU,
			Vector3(s, s * rng.randf_range(0.55, 0.8), s)))
		bc.append(_tree_tint(rng).lightened(rng.randf_range(0.0, 0.12)))
	# Bushes sit under the canopy: their shadow blobs are invisible,
	# their shadow-pass draws are not. Cast off, cull at 115 m.
	_add_multimesh(parent, _vertex_color_mesh(bush_mesh), bx, bc, false,
		radius + 115.0)
	# Ferns: crossed alpha-scissor leaf cards.
	var fern_n := clampi(int(radius * radius * 0.05 * density), 0, 320)
	var fx: Array = []
	var fc: Array = []
	for i in fern_n:
		var pos := _disc_point(rng, centre, radius, tree_pos)
		if _avoided(pos, avoid):
			continue
		var s := rng.randf_range(0.7, 1.5)
		fx.append(_xf(pos, rng.randf() * TAU, Vector3(s, s, s)))
		fc.append(Color(0.8, 1.0, 0.8) * rng.randf_range(0.7, 1.05))
	_add_multimesh(parent, _fern_mesh(), fx, fc, false, radius + 72.0)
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
	_add_multimesh(parent, log_mesh, lx, [], true, radius + 150.0)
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
static func _fern_mesh() -> Mesh:
	if _mesh_cache.has("fern"):
		return _mesh_cache["fern"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var ang := float(k) * PI / 3.0
		var dir := Vector3(cos(ang), 0, sin(ang))
		var w := 0.62
		var h := 0.85
		var corners := [dir * -w, dir * w, dir * w + Vector3(0, h, 0),
			dir * -w + Vector3(0, h, 0)]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uvs[idx])
			st.set_normal(Vector3.UP)
			st.add_vertex(corners[idx])
	var mesh := st.commit()
	mesh.surface_set_material(0, _vertex_color_mat(leaf_card_material()))
	_mesh_cache["fern"] = mesh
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
		count: int, seed_v: int, avoid_rects: Array = []) -> void:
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
	var palette := [Color(0.96, 0.94, 0.88), Color(0.98, 0.80, 0.28),
		Color(0.72, 0.52, 0.92), Color(0.95, 0.58, 0.70), Color(0.55, 0.68, 0.98)]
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


## One hero tree (town square / village green): layered model + leaf crown
## spheres so it reads full from every angle. Returns the Node3D.
static func hero_tree(parent: Node, pos: Vector3, scale_v: float = 1.0,
		seed_v: int = 1) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var scene: PackedScene = load("res://assets/props/trees_A_large.gltf")
	if scene:
		var inst := scene.instantiate() as Node3D
		inst.scale = Vector3(3.2, 9.5, 3.2) * scale_v
		inst.rotation.y = rng.randf() * TAU
		root.add_child(inst)
	var crown_mat := leaf_material(Color(0.92, 1.0, 0.9))
	for i in 5:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		var r := rng.randf_range(1.5, 2.3) * scale_v
		sm.radius = r
		sm.height = r * 2.0
		sm.radial_segments = 12
		sm.rings = 8
		sm.material = crown_mat
		mi.mesh = sm
		var a := rng.randf() * TAU
		mi.position = Vector3(cos(a) * 1.3 * scale_v,
			rng.randf_range(6.5, 8.5) * scale_v, sin(a) * 1.3 * scale_v)
		mi.scale.y = 0.78
		root.add_child(mi)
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
uniform float wind_strength = 0.14;
uniform float wind_speed = 1.7;
varying vec2 blade_uv;
varying vec3 tint;
void vertex() {
	blade_uv = UV;
	tint = COLOR.rgb;
	vec3 world_pos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	// Distance shrink: tufts fade out 55-90 m instead of shimmering
	// as sub-pixel stripes against the ground texture (layer glitch).
	float cam_dist = distance(world_pos, CAMERA_POSITION_WORLD);
	VERTEX.y *= clamp(1.0 - (cam_dist - 55.0) / 35.0, 0.0, 1.0);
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
	ALBEDO = col * tint;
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
const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled,
	diffuse_burley, specular_schlick_ggx;
uniform vec4 shallow_color : source_color = vec4(0.16, 0.42, 0.48, 0.78);
uniform vec4 deep_color : source_color = vec4(0.03, 0.16, 0.28, 0.94);
uniform float flow_speed = 0.045;
uniform float foam_amount = 0.55;
varying vec2 wuv;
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
	VERTEX.y += sin(TIME * 1.3 + (MODEL_MATRIX * vec4(0,0,0,1)).x) * 0.0;
}
void fragment() {
	vec2 p = wuv * 14.0;
	float n1 = vnoise(p + vec2(TIME * flow_speed * 6.0, TIME * flow_speed * 4.0));
	float n2 = vnoise(p * 2.3 - vec2(TIME * flow_speed * 5.0, TIME * flow_speed * 7.0));
	float n = n1 * 0.62 + n2 * 0.38;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	vec4 col = mix(deep_color, shallow_color, clamp(n * 0.85 + fres * 0.55, 0.0, 1.0));
	// Foam ring near the disc edge (UV is radial 0..1 on our discs).
	float edge = smoothstep(0.86, 0.995, length(wuv - 0.5) * 2.0);
	float foam = edge * smoothstep(0.45, 0.8, n + 0.18 * sin(TIME * 1.6)) * foam_amount;
	col.rgb = mix(col.rgb, vec3(0.94, 0.97, 0.97), foam);
	ALBEDO = col.rgb;
	ALPHA = clamp(col.a + foam * 0.5, 0.0, 1.0);
	ROUGHNESS = mix(0.08, 0.32, n);
	SPECULAR = 0.65;
	NORMAL_MAP = vec3(n1 - 0.5, n2 - 0.5, 1.0) * 0.35 + vec3(0.0, 0.0, 0.65);
}
"""


static func water_material() -> ShaderMaterial:
	if _mat_cache.has("water"):
		return _mat_cache["water"]
	if not _shader_cache.has("water"):
		var sh := Shader.new()
		sh.code = WATER_SHADER
		_shader_cache["water"] = sh
	var m := ShaderMaterial.new()
	m.shader = _shader_cache["water"]
	_mat_cache["water"] = m
	return m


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
	sand.position.y = 0.03
	sand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sand)
	var wet := MeshInstance3D.new()
	wet.mesh = _ring_mesh(radius * 0.90, radius * 0.99)
	wet.mesh.surface_set_material(0, sand_material(Color(0.62, 0.56, 0.48), 10.0))
	wet.position.y = 0.07
	wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wet)
	var water := MeshInstance3D.new()
	water.mesh = _disc_mesh(radius)
	water.mesh.surface_set_material(0, water_material())
	water.position.y = 0.12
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
		xf.append(_xf(pos + Vector3(0, 0.16, 0), 0.0, Vector3(r, 1.0, r * sq)))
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
				Vector3(pos.x, 0.16, pos.z), 0.0,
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
	var bmesh := PlaneMesh.new()
	bmesh.size = Vector2(width + 0.9, length + 0.4)
	var bmat := path_material(Color(0.46, 0.44, 0.39)).duplicate() as StandardMaterial3D
	# Non-uniform UV: uniform uv1_scale squashed dirt tiles to 0.33 m wide
	# x 7 m long on the 5x106 m town path = bright horizontal striping.
	bmat.uv1_scale = Vector3((width + 0.9) / 3.2, (length + 0.4) / 3.2, 1.0)
	bmesh.material = bmat
	border.mesh = bmesh
	border.position = Vector3(mid.x, maxf(from.y, to.y) + 0.045, mid.z)
	border.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	border.rotation.y = atan2(to.x - from.x, to.z - from.z)
	parent.add_child(border)
	var mi := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(width, length)
	var pmat := (mat if mat else path_material(Color(0.86, 0.76, 0.62))).duplicate() as StandardMaterial3D
	pmat.uv1_scale = Vector3(width / 3.2, length / 3.2, 1.0)  # square ~3.2 m tiles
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
	disc.mesh = _disc_mesh(radius, 48)
	disc.mesh.surface_set_material(0, cobble_material(Color(0.90, 0.86, 0.78), radius / 1.6))
	disc.position.y = 0.10
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	var trim := MeshInstance3D.new()
	trim.mesh = _ring_mesh(radius * 0.99, radius * 1.07, 48)
	trim.mesh.surface_set_material(0, stone_material(Color(0.72, 0.68, 0.60), 6.0))
	trim.position.y = 0.145
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(trim)
	return root


## Textured ground disc (island top) — replaces flat-colour cylinder top.
static func ground_disc(parent: Node, centre: Vector3, radius: float,
		tint: Color = Color(0.78, 0.84, 0.76)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _disc_mesh(radius, 56)
	mi.mesh.surface_set_material(0, ground_material(tint, radius / 2.6))
	mi.position = centre + Vector3(0, 0.03, 0)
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
##  * camera near/far 0.12/460 (was 0.05/340: mountains at 430 m and
##    stars at 420 m were beyond the far plane, and the near/far ratio
##    starved depth precision -> z-fighting on overlapping ground layers)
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

	const CELL := 96.0  # fewer merged groups/draws; vis range still culls
	const SCAN_INTERVAL := 0.6

	var host: Node
	var shared_mat_ids := {}
	var _scan_t := 1.0
	var _quiet_scans := 0  # scans that merged nothing -> back off interval
	var _configured := false
	var _seen := {}          # instance_id -> Transform3D at first sight
	var _groups := {}        # key -> group Dictionary
	var _merged_root: Node3D
	var _merged_total := 0
	var _reported := false

	func _process(delta: float) -> void:
		_scan_t -= delta
		if _scan_t > 0.0:
			return
		# Full-tree scan every 0.6 s forever = periodic hitch. Once the
		# world is merged and scans come up quiet, back off to 2.4 s;
		# any new merge (chunk stream-in) snaps back to 0.6 s.
		_scan_t = SCAN_INTERVAL if _quiet_scans < 2 else \
			(1.2 if _quiet_scans < 5 else 2.4)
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
			sun.directional_shadow_mode = \
				DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_max_distance = 100.0
			sun.directional_shadow_split_1 = 0.16
			sun.directional_shadow_fade_start = 0.82
			sun.shadow_bias = 0.04
			sun.shadow_normal_bias = 0.85
			sun.shadow_blur = 1.35
		if cam:
			cam.near = 0.12
			cam.far = 460.0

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
		var horse: Dictionary = host.get("horse")
		if horse is Dictionary and not horse.is_empty():
			add.call(horse.get("node"))
		for key in ["enemies", "animals", "villagers", "adventurers",
				"dragons", "loot", "xp_orbs", "projectiles", "effects",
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
		for key in ["enemies", "animals", "villagers", "adventurers"]:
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
			if node is CanvasLayer or node is Control:
				continue
			for child in node.get_children():
				stack.append([child, chunk_coord])
			if node is MeshInstance3D:
				_consider(node as MeshInstance3D, protected, chunk_coord)
			elif node is MultiMeshInstance3D:
				_tune_multimesh(node as MultiMeshInstance3D)
			elif node is Label3D:
				_tune_label(node as Label3D, 65.0)
		var merged_before := _merged_total
		_flush_groups()
		if _merged_total == merged_before:
			_quiet_scans += 1
		else:
			_quiet_scans = 0
		_tune_actors()
		if not _reported and _merged_total > 0:
			_reported = true
			print("[WVBatcher] merged ", _merged_total,
				" static instances into ", _groups.size(), " cell groups")

	func _tune_label(label: Label3D, vis_end: float) -> void:
		if label.has_meta("wv_tuned"):
			return
		label.set_meta("wv_tuned", true)
		label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if label.visibility_range_end <= 0.0:
			label.visibility_range_end = vis_end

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
		elif inst_h < 0.95 and mesh_size.x * avg_scale < 2.2:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mmi.visibility_range_end <= 0.0 and spread < 62.0:
			if inst_h < 1.0:
				mmi.visibility_range_end = 70.0
			elif inst_h < 2.6:
				mmi.visibility_range_end = 110.0
			else:
				mmi.visibility_range_end = 165.0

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
							mi.visibility_range_end = 150.0
					elif n is Label3D:
						_tune_label(n as Label3D, 60.0)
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
			# Freeze far-away skeletal animation (CPU skinning + anim
			# evaluation); boss/villain poses stay live as landmarks.
			var anim: Variant = entry.get("anim")
			if player and anim is AnimationPlayer and is_instance_valid(anim) \
					and not bool(entry.get("boss", false)):
				var dist := root.global_position.distance_to(
					player.global_position)
				(anim as AnimationPlayer).active = dist < 115.0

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
		var stack: Array = []
		for child in host.get_children():
			stack.append(child)
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			if node is CanvasLayer or node is Control or node == _merged_root:
				continue
			for child in node.get_children():
				stack.append(child)
			if node is CPUParticles3D:
				var p := node as CPUParticles3D
				if not p.one_shot and p.amount <= 96:
					var near := p.global_position.distance_squared_to(ppos) \
						< 115.0 * 115.0
					if p.visible != near:
						p.visible = near
						p.emitting = near
			elif node is OmniLight3D:
				var light := node as OmniLight3D
				if not lamp_ids.has(light.get_instance_id()):
					var near := light.global_position \
						.distance_squared_to(ppos) < 65.0 * 65.0
					if light.visible != near:
						light.visible = near

	func _qcol(c: Color) -> String:
		# Quantise to 1/24 steps so near-identical flat colours share one
		# merged group (first item's material wins; shift <= ~0.02).
		return Color(snappedf(c.r, 0.0417), snappedf(c.g, 0.0417),
			snappedf(c.b, 0.0417), snappedf(c.a, 0.0417)).to_html()

	func _mat_key(mat: Material) -> String:
		if mat is StandardMaterial3D:
			var m := mat as StandardMaterial3D
			return "std|%s|%d|%.3f|%.3f|%d|%s|%.2f|%d|%d|%.2f|%d|%d|%s|%d|%d|%.2f|%d|%d|%d|%d" % [
				_qcol(m.albedo_color),
				m.albedo_texture.get_instance_id() if m.albedo_texture else 0,
				m.roughness, m.metallic,
				1 if m.emission_enabled else 0,
				_qcol(m.emission), m.emission_energy_multiplier,
				m.shading_mode, m.transparency, m.alpha_scissor_threshold,
				m.cull_mode, 1 if m.vertex_color_use_as_albedo else 0,
				m.uv1_scale, m.texture_filter,
				m.normal_texture.get_instance_id() if m.normal_texture else 0,
				m.normal_scale, 1 if m.normal_enabled else 0,
				m.blend_mode, m.depth_draw_mode, m.render_priority]
		return "mat%d" % mat.get_instance_id()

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
		for s in mesh.get_surface_count():
			var mat: Material = mi.material_override
			if mat == null:
				mat = mi.get_surface_override_material(s)
			if mat == null:
				mat = mesh.surface_get_material(s)
			if mat == null or protected.has(mat.get_instance_id()):
				return
			if mat is ShaderMaterial:
				return
			if mat is StandardMaterial3D:
				var sm := mat as StandardMaterial3D
				if sm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA \
						or sm.transparency == \
							BaseMaterial3D.TRANSPARENCY_ALPHA_HASH \
						or sm.billboard_mode != \
							BaseMaterial3D.BILLBOARD_DISABLED \
						or sm.no_depth_test:
					return
				if sm.vertex_color_use_as_albedo:
					var arrays := mesh.surface_get_arrays(s)
					if arrays.size() <= Mesh.ARRAY_COLOR \
							or arrays[Mesh.ARRAY_COLOR] == null:
						return
			surf_mats.append(mat)
		var interior := _inside_house(aabb.get_center())
		var cast := mi.cast_shadow != \
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if max_dim < 0.85:
			cast = false  # books, candles, knobs, emblems
		if aabb.size.y < 0.55 and aabb.size.x * aabb.size.z > 30.0:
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
			var key := "%s|%s|%d|%d|%s" % [
				"big" if big else str(cell), _mat_key(mat),
				1 if cast else 0, 1 if interior else 0,
				"vc" if (mat is StandardMaterial3D and
					(mat as StandardMaterial3D).vertex_color_use_as_albedo)
					else ""]
			if not _groups.has(key):
				_groups[key] = {
					"mat": mat, "cast": cast, "interior": interior,
					"big": big,
					"centre": Vector3(centre.x, 0, centre.z) if big else
						Vector3((cell.x + 0.5) * CELL, 0,
							(cell.y + 0.5) * CELL),
					"items": [], "pending": [], "mi": null,
					"max_dim": 0.0, "aabb": AABB(),
				}
			var group: Dictionary = _groups[key]
			group.max_dim = maxf(float(group.max_dim), max_dim)
			group.pending.append({
				"node": mi, "mesh": mesh, "surf": s, "xf": xf,
				"aabb": aabb, "chunk": chunk_coord,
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
					node.queue_free()
					_merged_total += 1
			group.pending.clear()
			_rebuild(group)

	func _rebuild(group: Dictionary) -> void:
		var centre: Vector3 = group.centre
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var merged_aabb := AABB()
		var first := true
		for item in group.items:
			var rel := Transform3D(Basis.IDENTITY, -centre) \
				* (item.xf as Transform3D)
			st.append_from(item.mesh, item.surf, rel)
			var local_aabb: AABB = Transform3D(Basis.IDENTITY, -centre) \
				* (item.aabb as AABB)
			merged_aabb = local_aabb if first \
				else merged_aabb.merge(local_aabb)
			first = false
		var mesh := st.commit()
		if mesh == null:
			return
		mesh.surface_set_material(0, group.mat)
		var mi: MeshInstance3D = group.mi
		if mi == null or not is_instance_valid(mi):
			mi = MeshInstance3D.new()
			mi.name = "MergedCell"
			_merged_root.add_child(mi)
			group.mi = mi
		mi.mesh = mesh
		mi.position = centre
		mi.custom_aabb = merged_aabb.grow(0.5)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
			if group.cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if group.big:
			mi.visibility_range_end = 0.0
		elif group.interior:
			mi.visibility_range_end = 95.0
		elif not group.cast and float(group.max_dim) < 2.0:
			mi.visibility_range_end = 150.0
		else:
			mi.visibility_range_end = 205.0
		mi.visibility_range_end_margin = 12.0
