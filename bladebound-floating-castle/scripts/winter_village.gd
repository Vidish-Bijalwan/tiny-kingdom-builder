extends RefCounted
## WinterVillage — Reel2a winter-village architecture for Bladebound.
##
## Applied by main._build_house to the Emberfall town houses (Floor 1
## plaza) and the Frostreach houses (Lookout Cabin / Frostreach Shelter,
## Floor 3) only; every other village/floor house keeps its plaster look.
##
##   const WVillage = preload("res://scripts/winter_village.gd")
##   var kind := WVillage.is_winter(house_name, pos)  # 0 none 1 town 2 frost
##
## Features:
##  * Knotted Pine walls — procedural 512px horizontal pine-log texture
##    (grain, concentric knots, chinking gaps, butt joints, frost speckle)
##    + Sobel normal map. Two cached tints (warm town / weathered frost).
##  * Snow Accumulation roofs — per-house shader over the shingle texture:
##    snow mask from world-space up-facing normal x drift noise, sparkle
##    glints, fade_alpha uniform so the inside-house roof fade still works.
##    Replaces the already-unmerged per-house roof material: zero new draws.
##  * Emissive windows/lanterns — side panes keep the shared emissive
##    material (batcher-merged); door lanterns are emissive glass + an
##    additive halo MultiMesh (1 draw/house), no extra OmniLights.
##  * Interior Mapping window rooms — front panes are ONE MultiMesh with a
##    ray-box fake-room shader (back wall, fireplace, hanging lamp, floor,
##    ceiling beams, curtains, mullions, frost corners). Seed comes from
##    the instance origin, so each window shows a different room and the
##    parallax shifts correctly as the camera moves. No real geometry.
##  * Stained Glass — gable window: leaded rose medallion + diamond lattice,
##    emissive backlit, one quad/house.
##  * Dressing (all opaque shared-material, batcher-merged): eave icicles,
##    snow sills/lintel/chimney cap, foundation drifts, firewood stack.
##
## Perf (i3/UHD Compatibility): ShaderMaterials never merge in WVBatcher,
## so shader geometry is rationed — interior MM 1 + stained 1 + halo MM 1
## per house, roof slabs unchanged at 2. Everything else merges by cell.
## No per-frame code, no lights, no WorkerThreadPool, no lambdas.

## Standalone by design: no world_visuals preload (shingle texture loads
## from the shipped asset; emissive/wood mats are local), so this module
## parses and tests even while sibling lanes edit world_visuals.gd.

const KIND_NONE := 0
const KIND_TOWN := 1
const KIND_FROST := 2

static var _tex_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}


static func feature_list() -> Array:
	return [
		"knotted pine walls (procedural texture + normal map)",
		"snow accumulation roofs (top-facing snow shader, sparkle, drift noise)",
		"emissive windows and door lanterns (halo MultiMesh, no extra lights)",
		"interior mapping window rooms (ray-box fake depth, per-window seed)",
		"stained glass gable windows (leaded rose, emissive backlit)",
		"eave icicles, snow sills, foundation drifts, firewood stacks",
	]


## Which houses get the winter treatment. Town = Emberfall plaza houses
## near the origin; Frostreach = the two Floor 3 houses by name (their
## world x is 2*FLOOR_OFFSET, far from every other named house).
static func is_winter(house_name: String, pos: Vector3) -> int:
	if house_name in ["Lookout Cabin", "Frostreach Shelter"]:
		return KIND_FROST
	if house_name in ["Tavern", "Blacksmith", "General Store", "House"] \
			and Vector2(pos.x, pos.z).length() < 48.0:
		return KIND_TOWN
	return KIND_NONE


# ------------------------------------------------------------ pine walls --
static func _noise_bytes(seed_v: int, freq: float, size: int) -> PackedByteArray:
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq * 512.0 / float(size)
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 5
	var img := n.get_seamless_image(size, size)
	img.convert(Image.FORMAT_L8)
	return img.get_data()


static func _lerp3(a: Color, b: Color, c: Color, t: float) -> Color:
	if t < 0.5:
		return a.lerp(b, t * 2.0)
	return b.lerp(c, t * 2.0 - 1.0)


## Knotted pine: horizontal logs/planks, long grain, dark-hearted knots
## with concentric rings, chinking shadow gaps, butt joints + nails,
## frost speckle settling in the gaps. Seamless in x (grain/knots wrap
## via modulo writes); rows tile in y by construction.
static func _paint_knotted_pine(size: int) -> Image:
	var warp := _noise_bytes(7101, 0.016, size)
	var fine := _noise_bytes(7202, 0.11, size)
	var frost_n := _noise_bytes(7303, 0.05, size)
	var data := PackedByteArray()
	data.resize(size * size * 3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7404
	var rows := 7
	var rh := float(size) / float(rows)
	var tones: Array = []
	var joints: Array = []
	for r in rows:
		tones.append(rng.randf_range(0.86, 1.1))
		joints.append([rng.randi_range(30, size - 30),
			rng.randi_range(30, size - 30)])
	var deep := Color(0.32, 0.22, 0.14)
	var mid := Color(0.52, 0.38, 0.25)
	var lit := Color(0.68, 0.53, 0.37)
	for y in size:
		var row := mini(int(float(y) / rh), rows - 1)
		var fy := fmod(float(y), rh) / rh
		# Log shading: lit crown, shaded belly, dark chink gap at base.
		var log_shade := 0.82 + 0.30 * sin(fy * PI)
		if fy > 0.93:
			log_shade = 0.34
		elif fy < 0.045:
			log_shade *= 1.12
		for x in size:
			var i := y * size + x
			var grain := sin(float(y) * 0.85 + float(warp[i]) * 0.055) * 0.5 + 0.5
			var streak := sin(float(x) * 0.012 + float(warp[i]) * 0.05) * 0.5 + 0.5
			var t := clampf(grain * 0.30 + float(fine[i]) / 255.0 * 0.42
				+ streak * 0.16 + 0.06, 0.0, 1.0)
			var col := _lerp3(deep, mid, lit, t) * float(tones[row]) * log_shade
			for jx in joints[row]:
				if absi(x - int(jx)) <= 1:
					col = col.darkened(0.55)
			# Frost dusting, heaviest in the chink gaps.
			var frost_amt := clampf((float(frost_n[i]) - 196.0) / 59.0, 0.0, 1.0)
			frost_amt *= 0.30 + (0.55 if fy > 0.88 else 0.0)
			if frost_amt > 0.01:
				col = col.lerp(Color(0.82, 0.89, 0.98), frost_amt * 0.6)
			data[i * 3] = int(clampf(col.r, 0.0, 1.0) * 255.0)
			data[i * 3 + 1] = int(clampf(col.g, 0.0, 1.0) * 255.0)
			data[i * 3 + 2] = int(clampf(col.b, 0.0, 1.0) * 255.0)
	# Knots: concentric rings around a near-black heart, grain-dark halo.
	for k in 24:
		var kx := rng.randi_range(0, size - 1)
		var ky := rng.randi_range(10, size - 10)
		var kr := rng.randf_range(4.5, 9.0)
		var span := int(kr * 2.2)
		for dy in range(-span, span + 1):
			for dx in range(-span, span + 1):
				var d := sqrt(float(dx * dx) * 0.62 + float(dy * dy)) / kr
				if d > 2.1:
					continue
				var px := ((kx + dx) % size + size) % size
				var py := ((ky + dy) % size + size) % size
				var i := (py * size + px) * 3
				var cur := Color(data[i] / 255.0, data[i + 1] / 255.0,
					data[i + 2] / 255.0)
				var ring := sin(d * 7.0) * 0.5 + 0.5
				var knot_col := _lerp3(Color(0.10, 0.05, 0.02),
					Color(0.34, 0.20, 0.10), Color(0.58, 0.40, 0.22), ring)
				var amt := clampf(1.15 - d * 0.55, 0.0, 0.96)
				if d < 0.32:
					knot_col = Color(0.07, 0.04, 0.02)
					amt = 0.97
				var out := cur.lerp(knot_col, amt)
				data[i] = int(out.r * 255.0)
				data[i + 1] = int(out.g * 255.0)
				data[i + 2] = int(out.b * 255.0)
	return Image.create_from_data(size, size, false, Image.FORMAT_RGB8, data)


static func _normal_from(albedo: Image, strength: float) -> Image:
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
	return Image.create_from_data(size, size, false, Image.FORMAT_RGB8, out)


static func pine_texture() -> Texture2D:
	if _tex_cache.has("pine"):
		return _tex_cache["pine"]
	var img := _paint_knotted_pine(512)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_tex_cache["pine"] = tex
	_tex_cache["pine_img"] = img
	return tex


static func wall_material(kind: int) -> StandardMaterial3D:
	var key := "pine_wall_%d" % kind
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = pine_texture()
	# Town: warm honey pine. Frostreach: pale weathered blue-grey pine.
	m.albedo_color = Color(0.94, 0.87, 0.78) if kind == KIND_TOWN \
		else Color(0.84, 0.90, 1.00)
	m.roughness = 0.88
	m.metallic_specular = 0.18
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.set("texture_repeat", 1)  # TEXTURE_REPEAT_ENABLED (enum absent in 4.3)
	m.uv1_scale = Vector3(1.6, 1.0, 1.0)
	var nimg := _normal_from(_tex_cache["pine_img"], 1.1)
	nimg.generate_mipmaps()
	m.normal_enabled = true
	m.normal_texture = ImageTexture.create_from_image(nimg)
	m.normal_scale = 0.5
	_mat_cache[key] = m
	return m


# ------------------------------------------------------------- materials --
static func _std(key: String, albedo: Color, rough: float,
		emission: Color = Color.BLACK, energy: float = 0.0) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic_specular = 0.2
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	_mat_cache[key] = m
	return m


static func snow_material() -> StandardMaterial3D:
	return _std("snow", Color(0.93, 0.96, 1.0), 0.58,
		Color(0.72, 0.82, 1.0), 0.10)


static func ice_material() -> StandardMaterial3D:
	return _std("ice", Color(0.72, 0.87, 0.98), 0.24,
		Color(0.65, 0.82, 1.0), 0.16)


static func lantern_glass_material() -> StandardMaterial3D:
	return _std("lantern_glass", Color(1.0, 0.72, 0.34), 0.35,
		Color(1.0, 0.60, 0.22), 3.4)


static func dark_metal_material() -> StandardMaterial3D:
	return _std("dark_metal", Color(0.15, 0.14, 0.17), 0.55)


const ROOF_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert;
uniform sampler2D shingle_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 roof_tint : source_color = vec4(0.45, 0.22, 0.16, 1.0);
uniform float snow_amount : hint_range(0.0, 1.0) = 0.6;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
varying vec3 wpos;
varying vec3 wnormal;
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.13 + 7.0) * 0.30
		+ vnoise(p * 4.41 + 13.0) * 0.15;
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 shingle = texture(shingle_tex, UV * vec2(3.0, 2.2)).rgb
		* roof_tint.rgb * 1.55;
	// Snow accumulation: only up-facing surfaces hold snow; drift noise
	// breaks the edge so shingles show through in wind-scoured patches.
	float up = smoothstep(0.30, 0.72, wnormal.y);
	float drift = fbm(wpos.xz * 0.85) * 0.72 + fbm(wpos.xz * 3.2 + 3.0) * 0.28;
	float thresh = 1.12 - snow_amount * 1.08;
	float mask = up * smoothstep(thresh - 0.20, thresh + 0.20, drift);
	vec3 snow_col = vec3(0.90, 0.94, 1.0) * (0.92 + 0.10 * fbm(wpos.xz * 5.0));
	ALBEDO = mix(shingle, snow_col, mask);
	ROUGHNESS = mix(0.90, 0.52, mask);
	SPECULAR = mix(0.22, 0.42, mask);
	// Sparkle glints in the snowpack + a faint blue ambient lift.
	float glint = step(0.9965, hash12(floor(wpos.xz * 38.0)
		+ floor(wpos.yy * 38.0)));
	EMISSION = mask * (vec3(0.015, 0.025, 0.05) + glint * vec3(0.55, 0.62, 0.75));
	ALPHA = fade_alpha;
}
"""


static func _shingle_texture() -> Texture2D:
	if _tex_cache.has("shingle"):
		return _tex_cache["shingle"]
	var tex: Texture2D = null
	var path := "res://assets/textures/shingle.jpg"
	if ResourceLoader.exists(path):
		var loaded: Texture2D = load(path)
		if loaded:
			var img := loaded.get_image()
			if img:
				img = img.duplicate()
				if img.get_format() != Image.FORMAT_RGB8 \
						and img.get_format() != Image.FORMAT_RGBA8:
					img.convert(Image.FORMAT_RGBA8)
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
	if tex == null:  # fallback: neutral warm tile, snow still reads
		var img2 := Image.create(64, 64, false, Image.FORMAT_RGB8)
		img2.fill(Color(0.55, 0.48, 0.44))
		img2.generate_mipmaps()
		tex = ImageTexture.create_from_image(img2)
	_tex_cache["shingle"] = tex
	return tex


## Per-house roof material (fade_alpha is driven by main._update_houses).
static func roof_material(roof_color: Color, kind: int) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = ROOF_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("shingle_tex", _shingle_texture())
	m.set_shader_parameter("roof_tint", roof_color)
	m.set_shader_parameter("snow_amount", 0.80 if kind == KIND_TOWN else 0.95)
	m.set_shader_parameter("fade_alpha", 1.0)
	return m


const INTERIOR_SHADER := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
uniform float glow : hint_range(0.0, 3.0) = 1.55;
uniform float room_depth : hint_range(0.5, 3.0) = 1.7;
varying vec3 wpos;
varying vec3 wnormal;
varying float seed;
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// Per-instance seed from the pane origin: every window, a new room.
	vec3 origin = MODEL_MATRIX[3].xyz;
	seed = hash12(origin.xz * 1.37 + origin.yy * 2.91);
}
void fragment() {
	vec3 n = normalize(wnormal);
	if (!FRONT_FACING) { n = -n; }
	vec3 up_ref = abs(n.y) > 0.9 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	vec3 tang = normalize(cross(up_ref, n));
	vec3 bitang = cross(n, tang);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 d = vec3(dot(v, tang), dot(v, bitang), dot(v, n));
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	p.x *= 0.82;
	vec3 o = vec3(p, 0.0);
	// Ray-box interior mapping: room spans x[-0.82,0.82] y[-1,1] z[-D,0].
	float hx = 0.82;
	float best_t = 1e5;
	int face = 0; // 0 back, 1 floor, 2 ceiling, 3 side
	if (d.z < -0.0001) {
		best_t = -room_depth / d.z;
		face = 0;
	}
	if (d.y < -0.0001) {
		float t = (-1.0 - o.y) / d.y;
		if (t > 0.0 && t < best_t) { best_t = t; face = 1; }
	}
	if (d.y > 0.0001) {
		float t = (1.0 - o.y) / d.y;
		if (t > 0.0 && t < best_t) { best_t = t; face = 2; }
	}
	if (abs(d.x) > 0.0001) {
		float wall_x = d.x > 0.0 ? hx : -hx;
		float t = (wall_x - o.x) / d.x;
		if (t > 0.0 && t < best_t) { best_t = t; face = 3; }
	}
	vec3 h = o + d * best_t;
	float hue_shift = seed * 0.35;
	vec3 col = vec3(0.0);
	if (face == 0) {
		// Back wall: warm plaster, wainscot, picture, fireplace, lamp.
		col = mix(vec3(0.50, 0.33, 0.19), vec3(0.68, 0.47, 0.27),
			h.y * 0.5 + 0.5);
		col = mix(col, col * vec3(0.9, 0.75, 1.05), hue_shift);
		if (h.y < -0.35) { col *= 0.55; } // wainscot
		vec2 pic_c = vec2(mix(-0.45, 0.45, fract(seed * 7.0)), 0.38);
		vec2 pic_d = abs(h.xy - pic_c);
		if (pic_d.x < 0.26 && pic_d.y < 0.32) {
			col = (pic_d.x > 0.21 || pic_d.y > 0.27)
				? vec3(0.30, 0.20, 0.10)
				: mix(vec3(0.20, 0.34, 0.48), vec3(0.85, 0.62, 0.34),
					clamp(h.y - pic_c.y + 0.3, 0.0, 1.0));
		}
		float fire_x = seed > 0.5 ? 0.42 : -0.42;
		vec2 fire_d = h.xy - vec2(fire_x, -0.68);
		if (abs(fire_d.x) < 0.30 && fire_d.y > -0.34 && fire_d.y < 0.30) {
			col = vec3(0.36, 0.30, 0.28); // stone surround
			if (abs(fire_d.x) < 0.20 && fire_d.y > -0.30 && fire_d.y < 0.16) {
				float flick = 0.82 + 0.30 * sin(TIME * 9.0 + seed * 40.0)
					* sin(TIME * 23.0 + h.x * 30.0);
				float flame = clamp(1.0 - length(fire_d * vec2(2.6, 1.7)), 0.0, 1.0);
				col = mix(vec3(0.16, 0.05, 0.02),
					vec3(1.0, 0.48, 0.14) * flick * 1.8, flame);
			}
		}
		vec2 lamp_p = vec2(mix(-0.25, 0.25, fract(seed * 13.0)), 0.62);
		float lamp_d = length(h.xy - lamp_p);
		col += vec3(1.0, 0.72, 0.38) * exp(-lamp_d * lamp_d * 9.0) * 0.85;
		if (lamp_d < 0.07) { col = vec3(1.0, 0.82, 0.50) * 1.9; }
	} else if (face == 1) {
		// Floor: boards running away + a red rug.
		float plank = step(0.5, fract(h.x * 3.2));
		col = mix(vec3(0.34, 0.21, 0.11), vec3(0.46, 0.30, 0.17), plank);
		if (abs(h.x) < 0.42 && h.z < -0.45 && h.z > -1.45) {
			col = vec3(0.48, 0.14, 0.15);
		}
	} else if (face == 2) {
		// Ceiling: dark beams across pale boards.
		col = vec3(0.52, 0.42, 0.30);
		if (fract(h.z * 1.4 + 0.5) < 0.22) { col = vec3(0.24, 0.15, 0.09); }
	} else {
		// Side walls: striped wallpaper + sconce glow.
		float stripe = step(0.5, fract(h.z * 2.6));
		col = mix(vec3(0.55, 0.40, 0.26), vec3(0.66, 0.50, 0.34), stripe);
		col = mix(col, col * vec3(0.85, 0.9, 1.1), hue_shift);
		if (h.y < -0.35) { col *= 0.55; }
		float sconce = length(h.yz - vec2(0.25, -room_depth * 0.55));
		col += vec3(1.0, 0.68, 0.34) * exp(-sconce * sconce * 14.0) * 0.7;
	}
	col *= 1.0 / (1.0 + best_t * 0.16); // depth falloff sells the room
	// Curtains + valance in the pane plane.
	float curtain = smoothstep(0.16, 0.10, UV.x)
		+ smoothstep(0.84, 0.90, UV.x);
	float folds = 0.75 + 0.25 * sin(UV.x * 110.0);
	col = mix(col, vec3(0.34, 0.07, 0.10) * folds, clamp(curtain, 0.0, 1.0));
	if (UV.y < 0.11) {
		col = mix(col, vec3(0.38, 0.09, 0.12)
			* (0.8 + 0.2 * sin(UV.x * 90.0)), smoothstep(0.11, 0.05, UV.y));
	}
	// Frost creeping in from the corners.
	vec2 corner = min(UV, 1.0 - UV);
	float frost = smoothstep(0.20, 0.0, min(corner.x, corner.y)
		+ hash12(floor(UV * 46.0)) * 0.05);
	col = mix(col, vec3(0.78, 0.87, 0.98), frost * 0.55);
	// Mullion cross + frame border sit in front of the room.
	float mullion = step(abs(p.x), 0.045) + step(abs(p.y), 0.04);
	float border = step(min(corner.x, corner.y), 0.035);
	col = mix(col, vec3(0.16, 0.10, 0.06), clamp(mullion + border, 0.0, 1.0));
	ALBEDO = col * 0.22;
	EMISSION = col * glow;
	ROUGHNESS = 0.4;
}
"""


static func interior_material() -> ShaderMaterial:
	if _mat_cache.has("interior"):
		return _mat_cache["interior"]
	var sh := Shader.new()
	sh.code = INTERIOR_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("glow", 1.55)
	m.set_shader_parameter("room_depth", 1.7)
	_mat_cache["interior"] = m
	return m


const STAINED_SHADER := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
uniform float glow : hint_range(0.0, 3.0) = 1.25;
varying vec3 wpos;
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
vec3 jewel(float h) {
	if (h < 0.22) { return vec3(0.62, 0.08, 0.14); }       // ruby
	if (h < 0.44) { return vec3(0.92, 0.55, 0.12); }       // amber
	if (h < 0.64) { return vec3(0.08, 0.42, 0.48); }       // teal
	if (h < 0.82) { return vec3(0.30, 0.16, 0.58); }       // violet
	return vec3(0.10, 0.48, 0.26);                          // emerald
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 uv = UV;
	vec3 col;
	float lead = 0.0;
	if (uv.y < 0.68) {
		// Rose medallion: polar cells in the upper field.
		vec2 c = (uv - vec2(0.5, 0.34)) * vec2(0.82, 1.0);
		float r = length(c);
		float ang = atan(c.y, c.x) / 6.28318 + 0.5;
		float ring = floor(r * 7.0);
		float seg = floor(ang * (8.0 + ring * 4.0));
		col = jewel(hash12(vec2(ring * 3.1, seg * 7.7)
			+ floor(wpos.xz) * 0.01));
		if (r < 0.075) { col = vec3(0.98, 0.72, 0.20); }   // gold heart
		lead = max(step(fract(r * 7.0), 0.10),
			step(fract(ang * (8.0 + ring * 4.0)), 0.07));
		if (r > 0.34) {
			// Spandrel corners: deep blue with amber quarrels.
			vec2 g = floor(uv * vec2(5.0, 6.0));
			col = hash12(g) > 0.72 ? vec3(0.92, 0.55, 0.12)
				: vec3(0.10, 0.18, 0.52);
			lead = max(step(fract(uv.x * 5.0), 0.06),
				step(fract(uv.y * 6.0), 0.06));
		}
	} else {
		// Diamond lattice lower field.
		vec2 duv = vec2(uv.x + uv.y, uv.x - uv.y) * 3.4;
		vec2 cell = floor(duv);
		col = jewel(hash12(cell * 1.93));
		vec2 f = fract(duv);
		lead = step(min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)), 0.055);
	}
	// Hand-blown glass: per-pane brightness + seed bubbles.
	col *= 0.82 + 0.36 * hash12(floor(uv * vec2(5.0, 6.0)) + 3.0);
	col *= 0.94 + 0.06 * hash12(floor(uv * 90.0));
	vec2 corner = min(uv, 1.0 - uv);
	lead = max(lead, step(min(corner.x, corner.y), 0.03));
	col = mix(col, vec3(0.10, 0.10, 0.12), lead);
	ALBEDO = col * 0.25;
	EMISSION = col * glow;
	ROUGHNESS = 0.35;
}
"""


static func stained_material() -> ShaderMaterial:
	if _mat_cache.has("stained"):
		return _mat_cache["stained"]
	var sh := Shader.new()
	sh.code = STAINED_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("glow", 1.25)
	_mat_cache["stained"] = m
	return m


const HALO_SHADER := """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;
uniform vec4 halo_color : source_color = vec4(1.0, 0.62, 0.28, 0.50);
varying float seed;
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	seed = hash12(origin.xz * 3.7 + origin.yy);
}
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float fall = pow(clamp(1.0 - d, 0.0, 1.0), 2.4);
	float flick = 0.90 + 0.10 * sin(TIME * 11.0 + seed * 60.0);
	ALBEDO = halo_color.rgb;
	ALPHA = fall * halo_color.a * flick;
}
"""


static func halo_material() -> ShaderMaterial:
	if _mat_cache.has("halo"):
		return _mat_cache["halo"]
	var sh := Shader.new()
	sh.code = HALO_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	_mat_cache["halo"] = m
	return m


# ------------------------------------------------------------ mesh utils --
static func _mesh(key: String) -> Mesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var mesh: Mesh
	match key:
		"box":
			var b := BoxMesh.new()
			b.size = Vector3.ONE
			mesh = b
		"sphere":
			var s := SphereMesh.new()
			s.radius = 1.0
			s.height = 2.0
			s.radial_segments = 12
			s.rings = 7
			mesh = s
		"icicle":
			var c := CylinderMesh.new()
			c.top_radius = 0.05
			c.bottom_radius = 0.004
			c.height = 1.0
			c.radial_segments = 7
			mesh = c
		"cone":
			var c2 := CylinderMesh.new()
			c2.top_radius = 0.03
			c2.bottom_radius = 0.5
			c2.height = 1.0
			c2.radial_segments = 10
			mesh = c2
		"cylinder":
			var c3 := CylinderMesh.new()
			c3.top_radius = 0.5
			c3.bottom_radius = 0.5
			c3.height = 1.0
			c3.radial_segments = 10
			mesh = c3
		"quad":
			var q := QuadMesh.new()
			q.size = Vector2.ONE
			mesh = q
	_mesh_cache[key] = mesh
	return mesh


static func _part(parent: Node, key: String, pos: Vector3, scale_v: Vector3,
		mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(key)
	mi.position = pos
	mi.scale = scale_v
	mi.rotation = rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _multimesh(parent: Node, key: String, mat: Material,
		transforms: Array, vis_end: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _mesh(key)
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = vis_end
	mmi.visibility_range_end_margin = 8.0
	parent.add_child(mmi)
	return mmi


# --------------------------------------------------------------- windows --
## Winter window set for the standard 9x8 house shell (front +z):
## front pair = interior-mapping MultiMesh, gable = stained glass,
## sides = shared emissive panes. Frames/sills are merged statics.
static func build_windows(root: Node3D, timber_mat: Material) -> void:
	var front := [Vector3(-2.7, 2.3, 4.2), Vector3(2.7, 2.3, 4.2)]
	var sides := [[Vector3(-4.72, 2.3, 0), PI / 2.0],
		[Vector3(4.72, 2.3, 0), PI / 2.0]]
	for pos in front:
		_part(root, "box", pos, Vector3(1.15, 1.35, 0.14), timber_mat)
		_part(root, "box", pos + Vector3(0, -0.72, 0.08),
			Vector3(1.32, 0.12, 0.32), snow_material())
	var transforms: Array = []
	for pos in front:
		transforms.append(Transform3D(
			Basis.from_scale(Vector3(0.95, 1.15, 1.0)),
			pos + Vector3(0, 0, 0.09)))
	_multimesh(root, "quad", interior_material(), transforms, 64.0)
	var win_mat: Material = _std("side_window", Color(1.0, 0.72, 0.34), 0.4, Color(1.0, 0.62, 0.26), 2.2)
	for entry in sides:
		var pos: Vector3 = entry[0]
		var rot_y: float = entry[1]
		_part(root, "box", pos, Vector3(1.15, 1.35, 0.14), timber_mat,
			Vector3(0, rot_y, 0))
		var out := Vector3(signf(pos.x) * 0.06, 0, 0)  # outward, both sides
		_part(root, "box", pos + out, Vector3(0.95, 1.15, 0.1), win_mat,
			Vector3(0, rot_y, 0))
		_part(root, "box", pos + Vector3(signf(pos.x) * 0.08, -0.72, 0),
			Vector3(0.32, 0.12, 1.32), snow_material())
	# Gable: stained-glass rose over the door.
	_part(root, "box", Vector3(0, 4.45, 4.14), Vector3(1.15, 1.35, 0.14),
		timber_mat)
	var gable := _part(root, "quad", Vector3(0, 4.45, 4.23),
		Vector3(0.95, 1.15, 1.0), stained_material())
	gable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gable.visibility_range_end = 64.0
	gable.visibility_range_end_margin = 8.0


# ---------------------------------------------------------------- extras --
## Lanterns, icicles, snow caps/drifts, firewood. All opaque shared
## materials (batcher merges them into cell groups) except the halo
## MultiMesh. Deterministic per-house jitter from the root position.
static func build_extras(root: Node3D, kind: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(root.position.x) * 131.0 + absf(root.position.z) * 17.0
		+ float(kind) * 7919.0) + 13
	var snow := snow_material()
	var ice := ice_material()
	# Door lanterns: bracket, cap, emissive glass, base + halo cross-quads.
	var halo_tf: Array = []
	for sx in [-1.2, 1.2]:
		_part(root, "box", Vector3(sx, 2.72, 4.24), Vector3(0.10, 0.42, 0.08),
			dark_metal_material())
		_part(root, "box", Vector3(sx, 2.90, 4.40), Vector3(0.07, 0.07, 0.42),
			dark_metal_material())
		_part(root, "cone", Vector3(sx, 2.80, 4.58), Vector3(0.52, 0.22, 0.52),
			dark_metal_material())
		_part(root, "box", Vector3(sx, 2.92, 4.58), Vector3(0.34, 0.07, 0.34),
			snow)
		_part(root, "cylinder", Vector3(sx, 2.55, 4.58),
			Vector3(0.30, 0.34, 0.30), lantern_glass_material())
		_part(root, "cylinder", Vector3(sx, 2.36, 4.58),
			Vector3(0.34, 0.06, 0.34), dark_metal_material())
		for rot_y in [0.0, PI / 2.0]:
			halo_tf.append(Transform3D(
				Basis(Vector3.UP, rot_y).scaled(Vector3(1.7, 1.7, 1.0)),
				Vector3(sx, 2.55, 4.58)))
	_multimesh(root, "quad", halo_material(), halo_tf, 48.0)
	# Snow on the door lintel + chimney cap.
	_part(root, "box", Vector3(0, 2.80, 4.30), Vector3(1.75, 0.15, 0.38), snow)
	_part(root, "box", Vector3(3.1, 7.26, -1.4), Vector3(1.04, 0.15, 1.04), snow)
	# Eave icicles, front and back (longer at Frostreach).
	var max_len := 0.55 if kind == KIND_TOWN else 0.95
	for side in [1.0, -1.0]:
		var x := -4.8
		while x <= 4.8:
			var len := rng.randf_range(0.22, max_len)
			_part(root, "icicle",
				Vector3(x + rng.randf_range(-0.15, 0.15),
					3.66 - len * 0.5, side * 4.78),
				Vector3(1.0, len, 1.0), ice)
			x += rng.randf_range(0.55, 1.05)
	# Foundation drifts banked against the walls.
	for dx in [-3.4, 3.4]:
		_part(root, "sphere", Vector3(dx, 0.02, 4.42),
			Vector3(1.9, 0.42, 0.85), snow)
		_part(root, "sphere", Vector3(dx, 0.02, -4.42),
			Vector3(1.9, 0.42, 0.85), snow)
	for dz in [-2.6, 2.6]:
		_part(root, "sphere", Vector3(-4.85, 0.02, dz),
			Vector3(0.85, 0.42, 1.7), snow)
		_part(root, "sphere", Vector3(4.85, 0.02, dz),
			Vector3(0.85, 0.42, 1.7), snow)
	_part(root, "sphere", Vector3(0, 0.0, 4.85),
		Vector3(1.1, 0.26, 0.7), snow)  # doorstep drift (low, walkable read)
	# Firewood stack against the east wall, snow-capped.
	var log_mat: Material = _std("firewood", Color(0.45, 0.30, 0.18), 0.9)
	for row in 3:
		for i in 4 - row:
			_part(root, "cylinder",
				Vector3(4.95, 0.30 + float(row) * 0.34,
					1.95 + float(i) * 0.36 + float(row) * 0.18),
				Vector3(0.34, 1.7, 0.34), log_mat, Vector3(PI / 2.0, 0, 0))
	_part(root, "box", Vector3(4.95, 1.28, 2.55), Vector3(0.55, 0.14, 1.85),
		snow)
