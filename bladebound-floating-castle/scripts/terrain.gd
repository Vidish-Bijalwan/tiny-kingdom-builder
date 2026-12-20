extends RefCounted
## Terrain — Lane 8 heightfield world for Bladebound: Floating Castle.
##
## Replaces the flat discs/boxes (y=0 everywhere) with a deterministic,
## seeded, infinite heightfield. Everything gameplay needs is sampled from
## ONE analytic function, so mesh, movement, scatter, map and projectiles
## can never disagree:
##
##   const Terrain = preload("res://scripts/terrain.gd")
##   var y: float = Terrain.height(x, z)            # terrain surface
##   var g: float = Terrain.ground_height(x, z, player.position.y)
##        # walkable ground: terrain, bridge deck, or cave floor
##   var n: Vector3 = Terrain.normal_at(x, z)
##   var s: float = Terrain.slope_deg_at(x, z)
##   var info: Dictionary = Terrain.surface_at(x, z)  # biome/water/road…
##   var mi: MeshInstance3D = Terrain.build_chunk(coord, lod)
##
## THE MATH (all distances/heights in metres, p = (x, z)):
##   Domain warp      q = 38 * (fbm(p), fbm(p + (5.2, 1.3)));  pw = p + q
##   Rolling hills    base = 4.2 + 6.0*fbm5(pw/220m) + 2.2*max(fbm,0)^2
##   Mountain mask    m = smoothstep(0.05, 0.55, fbm3(p/900m))
##   Ridged multifractal (4 octaves, octave i weighted by octave i-1):
##                    r_i = (1 - |simplex(pw * 2^i / 260m)|)^2
##                    ridge = sum(0.55^i * r_i * w_i) / sum(0.55^i)
##                    mountains = m * 38 * ridge^1.6
##   Authored massifs sum over peaks of H * exp(-(d/R)^2) * (0.35+0.65*ridge)
##                    (guaranteed snow peaks on the horizon, see MASSIFS)
##   Cliffs/plateaus  terrace(h, 5.5): flat benches, steep risers —
##                    t = floor(h/5.5)*5.5 + smoothstep(0.55,1,frac(h/5.5))*5.5
##                    blended in above h=11 m by a noise cliff mask.
##   Lake basin       blend to bed -3.2 m inside r=54 m at (120,345),
##                    raised rim ring, water plane at y=-0.7 (shore sand).
##   Settlement pads  h = lerp(h, 0, 1-smoothstep(flat_r, blend_r, d))
##                    All pads sit at y=0 so existing village/house/palace
##                    code (built around y=0) needs NO vertical changes;
##                    terrain rises around each town like a bowl rim and
##                    roads cut passes through the rim.
##   Roads            nearest-segment distance to densified polylines;
##                    profile heights = raw terrain, box-blurred and
##                    grade-clamped to <=0.18 (10 deg); cross-section
##                    h = lerp(h, road_h, (1-smoothstep(3.4,11,d))^1.5)
##   River valley     spline through Millbrook bridge (335,-313);
##                    channel bed = water_y-1.1, valley cap profile
##                    h = min(h, lerp(bed, water_y+2.2,
##                              smoothstep(0.4*half_w, half_w+4, d)))
##                    => gorge through hills, gentle banks on plains.
##                    Bridge corridors keep bank height; the deck itself
##                    is walkable via ground_height(), channel stays open.
##   Caves            authored hill bump (gaussian) + flattened entrance
##                    apron/notch in the heightfield; tunnel+chamber is a
##                    mesh inside the hill (heightfields can't overhang).
##                    ground_height() returns the cave floor when the
##                    caller is already below the terrain surface there.
##
## Performance (i3/UHD, 1280x720): one shared ShaderMaterial for every
## chunk; LOD 32/16/8 cells per 40 m chunk by ring (9+16+24 chunks =
## ~30k tris, 49 draw calls — the old flat chunks were 2 draws each =
## 98). Skirts hide LOD cracks; same-LOD neighbours share edge heights
## exactly because both sample height() at identical world positions.
## No physics bodies needed: movement is analytic (height + slope),
## matching main.gd's existing circle-collider movement. An optional
## HeightMapShape3D builder is provided for near-player physics.

const WV = preload("res://scripts/world_visuals.gd")
const SA = preload("res://scripts/slope_aspect.gd")

const CHUNK_SIZE := 40.0
const SEED := 7101
const MAX_WALK_SLOPE_DEG := 48.0   # steeper than this blocks movement
const SLOPE_SLOW_DEG := 26.0       # uphill slowdown starts here
const LAKE_CENTRE := Vector2(120.0, 345.0)
const LAKE_RADIUS := 54.0
const LAKE_WATER_Y := -0.7
const LAKE_BED_Y := -3.2

# Settlement / landmark pads. Coordinates copied from main.gd:
# VILLAGE_DATA, portal_pos (0,-66), _build_landmarks(), floor zones
# (700*(n-1), 0) handled procedurally in _pad_height().
# [name, centre, flat_radius, blend_radius, pad_height]
const PADS := [
	["Emberfall Town", Vector2(0, 16), 96.0, 168.0, 0.0],
	["Boss Gate", Vector2(0, -66), 20.0, 38.0, 0.0],
	["Wheatmere", Vector2(195, 155), 50.0, 110.0, 0.0],
	["Pinehollow", Vector2(-265, -195), 50.0, 110.0, 0.0],
	["Millbrook", Vector2(335, -275), 46.0, 108.0, 0.0],
	["Aurelion", Vector2(-430, 330), 72.0, 140.0, 0.0],
	["The Golden World-Tree", Vector2(120, -420), 24.0, 68.0, 0.0],
	["Temple of the Verdant Idol", Vector2(-150, -360), 22.0, 66.0, 0.0],
	["Ruined Tower", Vector2(520, 120), 16.0, 58.0, 0.0],
	["The Ruined City of Swords", Vector2(620, -300), 38.0, 88.0, 0.0],
]

# Authored mountain massifs: [centre, peak_height, radius].
# Placed so every settlement has a snow-capped backdrop, none sits on a pad.
const MASSIFS := [
	[Vector2(-640, -60), 58.0, 185.0],
	[Vector2(-90, -640), 66.0, 205.0],
	[Vector2(570, -540), 56.0, 175.0],
	[Vector2(250, 575), 48.0, 185.0],
	[Vector2(-575, 535), 54.0, 195.0],
	[Vector2(775, 315), 60.0, 205.0],
	[Vector2(-70, -215), 24.0, 125.0],   # hill beyond the Boss Gate
	[Vector2(430, 330), 34.0, 150.0],
]

# River spline: [point, water_y, half_width]. Passes exactly through the
# existing Millbrook bridge centre (335, -313) = village centre (335,-275)
# + local (0,-38) where main.gd builds its river strip + arched bridge.
const RIVER := [
	[Vector2(-660, -575), 4.5, 3.0],
	[Vector2(-490, -505), 3.6, 3.6],
	[Vector2(-325, -448), 2.4, 4.2],
	[Vector2(-185, -410), 1.5, 4.8],
	[Vector2(-25, -370), 0.7, 5.2],
	[Vector2(150, -340), -0.1, 5.4],
	[Vector2(335, -313), -1.15, 5.6],
	[Vector2(485, -300), -1.8, 5.8],
	[Vector2(620, -264), -2.4, 6.2],
	[Vector2(795, -192), -3.0, 6.4],
	[Vector2(930, -85), -3.6, 6.8],
]

# Roads between settlement gates (gate = centre + (0, radius*0.62) in
# main.gd). Authored control points; densified + grade-clamped at init.
const ROADS := [
	{"name": "Emberfall-Wheatmere", "pts": [Vector2(0, 58), Vector2(62, 118),
		Vector2(132, 163), Vector2(195, 187)]},
	{"name": "Emberfall-Pinehollow", "pts": [Vector2(-58, 8), Vector2(-142, -58),
		Vector2(-212, -118), Vector2(-265, -163)]},
	{"name": "Wheatmere-Millbrook", "pts": [Vector2(195, 187), Vector2(258, 62),
		Vector2(308, -92), Vector2(335, -241)]},
	{"name": "Millbrook-WorldTree", "pts": [Vector2(335, -241), Vector2(335, -288),
		Vector2(335, -340), Vector2(238, -398), Vector2(132, -414)]},
	{"name": "Emberfall-Aurelion", "pts": [Vector2(-58, 28), Vector2(-178, 118),
		Vector2(-318, 238), Vector2(-430, 378)]},
	{"name": "Wheatmere-RuinedCity", "pts": [Vector2(232, 138), Vector2(382, 42),
		Vector2(502, -118), Vector2(585, -232), Vector2(620, -288)]},
	{"name": "Pinehollow-Temple", "pts": [Vector2(-262, -222), Vector2(-212, -298),
		Vector2(-156, -346)]},
	{"name": "Aurelion-Pinehollow", "pts": [Vector2(-428, 298), Vector2(-382, 82),
		Vector2(-322, -98), Vector2(-272, -160)]},
	{"name": "Wheatmere-Lake", "pts": [Vector2(198, 192), Vector2(176, 252),
		Vector2(156, 298)]},
]

# Bridges: deck is walkable via ground_height(); terrain channel stays
# carved underneath. Millbrook bridge already exists in main.gd (arched
# stone deck, local z -44.5..-31.5); the Ruined City bridge is built by
# build_bridges(). [name, centre, direction, length, deck_rise, existing]
const BRIDGES := [
	["Millbrook Bridge", Vector2(335, -313), Vector2(0, 1), 21.0, 2.9, true],
	["Ruined City Bridge", Vector2(606, -266), Vector2(0.53, -0.85), 27.0, 2.2, false],
]

# Caves: entrance apron flattened to floor_y, gaussian hill behind it,
# tunnel mesh bends inward to a chamber. facing = outward direction.
const CAVES := [
	{"name": "Emberfall Cave", "entrance": Vector2(152, -118),
		"facing": Vector2(-0.98, 0.20), "floor_y": 3.4, "length": 27.0,
		"chamber_r": 7.5, "loot": "gold+gem", "enemy": "skeleton"},
	{"name": "Aurelion Road Cave", "entrance": Vector2(-148, 178),
		"facing": Vector2(0.82, 0.57), "floor_y": 4.6, "length": 30.0,
		"chamber_r": 8.5, "loot": "chest", "enemy": "goblin_pair"},
	{"name": "Eastwilds Cave", "entrance": Vector2(468, 34),
		"facing": Vector2(-0.88, -0.47), "floor_y": 5.2, "length": 25.0,
		"chamber_r": 7.0, "loot": "crystals+ore", "enemy": "skeleton"},
]

# ---- ENVIRONMENT-500 lane E1 authored features -------------------------
# Foot trails (desire lines): [a, b] segments. Worn dirt tread, slight
# depression; cave approaches, lake-shore path, summit path, ford path.
const TRAILS := [
	[Vector2(96, -84), Vector2(146, -112)],    # to Emberfall Cave
	[Vector2(-96, 128), Vector2(-140, 170)],   # to Aurelion Road Cave
	[Vector2(408, 6), Vector2(460, 30)],       # to Eastwilds Cave
	[Vector2(156, 298), Vector2(178, 330)],    # lake shore east
	[Vector2(178, 330), Vector2(168, 378)],
	[Vector2(66, 330), Vector2(58, 372)],      # lake shore west
	[Vector2(120, -396), Vector2(120, -420)],  # World-Tree approach
	[Vector2(96, -322), Vector2(146, -336)],   # to the ford
	[Vector2(-150, -336), Vector2(-150, -360)],# Temple approach
	[Vector2(470, 96), Vector2(512, 116)],     # Ruined Tower climb
]
# Tributary streams: [point, water_y] polylines joining river / lake.
const TRIBUTARIES := [
	{"name": "Pinehollow Brook", "pts": [[Vector2(-228, -286), 7.5],
		[Vector2(-206, -340), 4.6], [Vector2(-198, -378), 2.2],
		[Vector2(-185, -410), 1.5]]},
	{"name": "Eastwilds Beck", "pts": [[Vector2(548, -168), 3.4],
		[Vector2(584, -218), 0.6], [Vector2(620, -264), -2.4]]},
	{"name": "Mirror Lake Inlet", "pts": [[Vector2(52, 478), 3.2],
		[Vector2(78, 438), 1.2], [Vector2(104, 402), -0.7]]},
]
# Dry wash (wadi): gravel channel that only runs after storms.
const WADI := [Vector2(238, 84), Vector2(312, 18), Vector2(392, -52),
	Vector2(468, -128)]
# River fords: [centre, water_y]. Bed raised to a gravel bar so the
# crossing is wadeable; stepping stones are built on top.
const FORDS := [
	[Vector2(150, -340), -0.1],
	[Vector2(-25, -370), 0.7],
]
# Waterfalls: [top, base, drop_m, name]. Plunge pool carved at base.
const WATERFALLS := [
	[Vector2(-202, -362), Vector2(-198, -378), 2.4, "Pinehollow Falls"],
	[Vector2(574, -204), Vector2(584, -218), 2.8, "Eastwilds Falls"],
	[Vector2(70, 452), Vector2(78, 438), 2.0, "Mirror Inlet Falls"],
]
# Named mountain passes (saddles) for map / audio / mist data.
const PASSES := [
	{"name": "Boss Gate Pass", "pos": Vector2(-70, -215)},
	{"name": "Aurelion Col", "pos": Vector2(-505, 430)},
	{"name": "Eastwilds Saddle", "pos": Vector2(650, 215)},
	{"name": "Northwind Col", "pos": Vector2(-90, -520)},
]
# Cirque bowls carved into massif flanks: [centre, radius, depth].
const CIRQUES := [
	[Vector2(-585, -120), 30.0, 2.4],
	[Vector2(-140, -585), 34.0, 2.6],
	[Vector2(720, 270), 30.0, 2.2],
]
# Authored rock formations: [kind, pos, scale, rot_y]. Arches sit on
# cliff country, hoodoos on dry terraces; chunk scatter adds more.
const ROCK_FORMATIONS := [
	["arch", Vector2(-512, -158), 1.0, 0.6],
	["arch", Vector2(498, 88), 0.8, -0.4],
	["hoodoo", Vector2(452, 168), 1.0, 0.2],
	["hoodoo", Vector2(476, 142), 0.7, 1.1],
	["hoodoo", Vector2(-388, -318), 0.9, 0.0],
	["arch", Vector2(-96, -512), 1.15, 1.3],
]
# Prevailing wind (from NW): lee drifts, cornice side, particle drift.
const WIND_DIR := Vector2(0.78, 0.63)

static var _ready_done := false
static var _n_hills: FastNoiseLite
static var _n_warp: FastNoiseLite
static var _n_ridge: FastNoiseLite
static var _n_mask: FastNoiseLite
static var _n_detail: FastNoiseLite
static var _n_moist: FastNoiseLite
static var _n_micro: FastNoiseLite   # ground micro-relief (bumps/dips)
static var _n_gully: FastNoiseLite   # erosion channels on steep ground
static var _n_form: FastNoiseLite    # E1 spur/talus/chute landforms
static var _n_patch: FastNoiseLite   # E1 bog/litter/char/flower patches
static var _road_segs: Array = []    # {a,b,ha,hb} densified, grade-clamped
# Flat float arrays for the hot path (height() runs ~1k times per chunk;
# Dictionary/Array-of-Vector2 access in GDScript is the bottleneck).
static var _road_flat := PackedFloat32Array()   # ax,az,bx,bz,ha,hb per seg
static var _river_flat := PackedFloat32Array()  # ax,az,bx,bz,wa,wb,ha,hb
static var _pad_flat := PackedFloat32Array()    # cx,cz,flat_r,blend_r,h
static var _massif_flat := PackedFloat32Array() # cx,cz,peak,radius
static var _cave_flat := PackedFloat32Array()   # ex,ez,fx,fz,floor_y,hx,hz,ax,az
static var _grid_cache: Dictionary = {}
static var _road_buckets: Dictionary = {}   # Vector2i cell -> PackedInt32Array seg offsets
static var _river_buckets: Dictionary = {}
# E1 buckets: feature centres + trail/tributary/wadi segments, so the
# hot height() path never scans authored lists or hashes 3x3 grids.
static var _sink_buckets: Dictionary = {}   # cell(95m) -> PackedVector2Array
static var _pond_buckets: Dictionary = {}   # cell(135m) -> PackedVector2Array
static var _trail_flat := PackedFloat32Array()
static var _trail_buckets: Dictionary = {}
static var _trib_flat := PackedFloat32Array()
static var _trib_buckets: Dictionary = {}
static var _wadi_flat := PackedFloat32Array()
static var _wadi_buckets: Dictionary = {}
static var _material: ShaderMaterial
static var _tex_cache: Dictionary = {}


static func _noise(seed_off: int, freq: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = SEED + seed_off
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM if octaves > 1 \
		else FastNoiseLite.FRACTAL_NONE
	n.fractal_octaves = maxi(octaves, 1)
	n.fractal_lacunarity = 2.0
	n.fractal_gain = 0.5
	return n


static func _ensure() -> void:
	if _ready_done:
		return
	_ready_done = true
	_n_hills = _noise(1, 0.0045, 4)
	_n_warp = _noise(2, 0.0022, 2)
	_n_ridge = _noise(3, 0.0038, 1)
	_n_mask = _noise(4, 0.0011, 2)
	_n_detail = _noise(5, 0.045, 1)
	_n_moist = _noise(6, 0.0028, 2)
	_n_micro = _noise(7, 0.13, 3)    # ~8 m swell + ~2 m detail octaves
	_n_gully = _noise(8, 0.05, 2)
	_n_form = _noise(9, 0.016, 2)
	_n_patch = _noise(10, 0.021, 2)
	for pad in PADS:
		_pad_flat.append_array(PackedFloat32Array(
			[pad[1].x, pad[1].y, pad[2], pad[3], pad[4]]))
	for m in MASSIFS:
		_massif_flat.append_array(PackedFloat32Array(
			[m[0].x, m[0].y, m[1], m[2]]))
	var samples := river_samples()
	for i in samples.size() - 1:
		_river_flat.append_array(PackedFloat32Array([
			samples[i].pos.x, samples[i].pos.y, samples[i + 1].pos.x,
			samples[i + 1].pos.y, samples[i].water_y,
			samples[i + 1].water_y, samples[i].half_w,
			samples[i + 1].half_w]))
	for cave in CAVES:
		var facing: Vector2 = cave.facing.normalized()
		var hill: Vector2 = cave.entrance - facing * 13.0
		var apron: Vector2 = cave.entrance + facing * 6.0
		_cave_flat.append_array(PackedFloat32Array([
			cave.entrance.x, cave.entrance.y, facing.x, facing.y,
			cave.floor_y, hill.x, hill.y, apron.x, apron.y]))
	_build_road_profiles()
	for seg in _road_segs:
		_road_flat.append_array(PackedFloat32Array(
			[seg.a.x, seg.a.y, seg.b.x, seg.b.y, seg.ha, seg.hb]))
	_build_buckets(_road_flat, 6, 13.0, _road_buckets)
	_build_buckets(_river_flat, 8, 30.0, _river_buckets)
	_build_e1_buckets()


# Precompute sinkhole/pond centres over the authored extent (+-1500 m)
# and bucket trail/tributary/wadi segments. Outside the extent the
# public sinkhole_at/pond_at fall back to direct grid hashing.
static func _build_e1_buckets() -> void:
	for gx in range(-16, 17):
		for gz in range(-16, 17):
			if _cell_hash(gx, gz, 31) <= 0.34:
				var c := Vector2((float(gx) + 0.22
					+ 0.56 * _cell_hash(gx, gz, 32)) * 95.0,
					(float(gz) + 0.22 + 0.56 * _cell_hash(gx, gz, 33)) * 95.0)
				if 0.5 + 0.5 * _n_moist.get_noise_2d(c.x, c.y) <= 0.58:
					var arr: PackedVector2Array = _sink_buckets.get(
						Vector2i(gx, gz), PackedVector2Array())
					arr.append(c)
					_sink_buckets[Vector2i(gx, gz)] = arr
	for gx in range(-12, 13):
		for gz in range(-12, 13):
			if _cell_hash(gx, gz, 47) <= 0.40:
				var c := Vector2((float(gx) + 0.22
					+ 0.56 * _cell_hash(gx, gz, 48)) * 135.0,
					(float(gz) + 0.22 + 0.56 * _cell_hash(gx, gz, 49)) * 135.0)
				if 0.5 + 0.5 * _n_moist.get_noise_2d(c.x, c.y) >= 0.56:
					var arr: PackedVector2Array = _pond_buckets.get(
						Vector2i(gx, gz), PackedVector2Array())
					arr.append(c)
					pond_buckets_set(gx, gz, arr)
	for seg in TRAILS:
		_trail_flat.append_array(PackedFloat32Array(
			[seg[0].x, seg[0].y, seg[1].x, seg[1].y]))
	for trib in TRIBUTARIES:
		var pts: Array = trib.pts
		for i in pts.size() - 1:
			_trib_flat.append_array(PackedFloat32Array([
				pts[i][0].x, pts[i][0].y, pts[i + 1][0].x,
				pts[i + 1][0].y, pts[i][1], pts[i + 1][1]]))
	for i in WADI.size() - 1:
		_wadi_flat.append_array(PackedFloat32Array(
			[WADI[i].x, WADI[i].y, WADI[i + 1].x, WADI[i + 1].y]))
	_build_buckets(_trail_flat, 4, 7.0, _trail_buckets)
	_build_buckets(_trib_flat, 6, 12.0, _trib_buckets)
	_build_buckets(_wadi_flat, 4, 10.0, _wadi_buckets)


static func pond_buckets_set(gx: int, gz: int, arr: PackedVector2Array) -> void:
	_pond_buckets[Vector2i(gx, gz)] = arr


# Spatial buckets (64 m cells) so height() only tests the handful of
# road/river segments near the query point instead of all ~300.
static func _build_buckets(flat: PackedFloat32Array, stride: int,
		expand: float, buckets: Dictionary) -> void:
	for i in range(0, flat.size(), stride):
		var min_cx := floori((minf(flat[i], flat[i + 2]) - expand) / 64.0)
		var max_cx := floori((maxf(flat[i], flat[i + 2]) + expand) / 64.0)
		var min_cz := floori((minf(flat[i + 1], flat[i + 3]) - expand) / 64.0)
		var max_cz := floori((maxf(flat[i + 1], flat[i + 3]) + expand) / 64.0)
		for cx in range(min_cx, max_cx + 1):
			for cz in range(min_cz, max_cz + 1):
				var key := Vector2i(cx, cz)
				# Packed arrays are by-value: fetch, append, store back.
				var arr: PackedInt32Array = buckets.get(key,
					PackedInt32Array())
				arr.append(i)
				buckets[key] = arr


# Densify each road to <=40 m segments; profile height = raw terrain
# (pre-road/pre-river), box-blurred twice, grade-clamped to 0.18, and
# pinned to pad height inside settlement pads so roads meet towns flat.
static func _build_road_profiles() -> void:
	_road_segs.clear()
	for road in ROADS:
		var pts: Array = []
		var src: Array = road.pts
		for i in src.size() - 1:
			var a: Vector2 = src[i]
			var b: Vector2 = src[i + 1]
			var steps := maxi(1, int(ceil(a.distance_to(b) / 28.0)))
			for s in steps:
				pts.append(a.lerp(b, float(s) / float(steps)))
		pts.append(src[src.size() - 1])
		var hs: Array = []
		for p in pts:
			hs.append(_raw_height(p.x, p.y))
		for pass_i in 2:
			var blurred: Array = hs.duplicate()
			for i in hs.size():
				var lo: float = hs[maxi(i - 1, 0)]
				var hi: float = hs[mini(i + 1, hs.size() - 1)]
				blurred[i] = (lo + hs[i] * 2.0 + hi) * 0.25
			hs = blurred
		for i in range(1, pts.size()):
			var max_dh: float = pts[i].distance_to(pts[i - 1]) * 0.16
			hs[i] = clampf(hs[i], hs[i - 1] - max_dh, hs[i - 1] + max_dh)
		for i in range(pts.size() - 2, -1, -1):
			var max_dh: float = pts[i].distance_to(pts[i + 1]) * 0.16
			hs[i] = clampf(hs[i], hs[i + 1] - max_dh, hs[i + 1] + max_dh)
		for i in pts.size():
			# Blend profile into pad height across the whole rim AFTER
			# grade clamping (clamping after would raise rim points back
			# up and spike the grade at the settlement boundary).
			var pad := _pad_at(pts[i].x, pts[i].y)
			if pad[0] > 0.0:
				hs[i] = lerpf(hs[i], pad[1], pad[0])
		for i in pts.size() - 1:
			_road_segs.append({"a": pts[i], "b": pts[i + 1],
				"ha": hs[i], "hb": hs[i + 1], "road": road.name})


# ------------------------------------------------------------------ math --

static func _terrace(h: float, step: float) -> float:
	var f := h / step
	return (floorf(f) + smoothstep(0.55, 1.0, f - floorf(f))) * step


# Ridged multifractal: r = sum_i a^i (1-|n(2^i p)|)^2 w_i / sum_i a^i,
# w_{i+1} = clamp(r_i, 0, 1) so detail only grows on existing ridges.
static func _ridge(p: Vector2) -> float:
	var sum := 0.0
	var norm := 0.0
	var amp := 1.0
	var weight := 1.0
	var q := p
	for i in 4:
		var r := 1.0 - absf(_n_ridge.get_noise_2d(q.x, q.y))
		r = r * r * weight
		sum += amp * r
		norm += amp
		weight = clampf(r * 1.6, 0.0, 1.0)
		amp *= 0.55
		q = q * 2.03 + Vector2(17.3, 9.1)
	return clampf(sum / norm, 0.0, 1.0)


# Raw landscape before lake/pads/roads/river/caves. Road profiles and
# cave floor heights are derived from this so they sit naturally.
static func _raw_height(x: float, z: float) -> float:
	_ensure()
	var wx := x + _n_warp.get_noise_2d(x, z) * 38.0
	var wz := z + _n_warp.get_noise_2d(x + 131.0, z + 57.0) * 38.0
	var hills := _n_hills.get_noise_2d(wx, wz)
	var h := 4.2 + 6.0 * hills + 2.2 * pow(maxf(hills, 0.0), 2.0)
	var mask := smoothstep(0.05, 0.55, _n_mask.get_noise_2d(x, z))
	# Ridged term is exactly zero where mask==0 and no massif is near:
	# skip its 4 simplex evals there (most of the plains).
	var need_ridge := mask > 0.0
	if not need_ridge:
		for i in range(0, _massif_flat.size(), 4):
			var dx := x - _massif_flat[i]
			var dz := z - _massif_flat[i + 1]
			var rr: float = _massif_flat[i + 3] * 2.2
			if dx * dx + dz * dz < rr * rr:
				need_ridge = true
				break
	if need_ridge:
		var ridge := _ridge(Vector2(wx, wz))
		# Civilised lowland: mountains fade near settlements so towns sit
		# in gentle bowls and roads climb passes, not walls. Full height
		# returns 300 m+ from the nearest pad centre.
		var dmin2 := INF
		for i in range(0, _pad_flat.size(), 5):
			var pdx := x - _pad_flat[i]
			var pdz := z - _pad_flat[i + 1]
			dmin2 = minf(dmin2, pdx * pdx + pdz * pdz)
		var lowland := smoothstep(90.0, 300.0, sqrt(dmin2))
		h += mask * 38.0 * pow(ridge, 1.6) * (0.20 + 0.80 * lowland)
		for i in range(0, _massif_flat.size(), 4):
			var dx := x - _massif_flat[i]
			var dz := z - _massif_flat[i + 1]
			var r: float = _massif_flat[i + 3]
			var d2 := dx * dx + dz * dz
			if d2 < r * r * 4.84:
				h += _massif_flat[i + 2] * exp(-d2 / (r * r)) \
					* (0.35 + 0.65 * ridge) * (0.45 + 0.55 * lowland)
	h += _n_detail.get_noise_2d(x, z) * (0.35 + 0.8 * mask)
	if h > 48.0:
		h = 48.0 + (h - 48.0) * 0.45  # soft cap: peaks ~60 m, not 77 m
	if h > 11.0:
		var cliff_mask := smoothstep(11.0, 20.0, h) \
			* (0.45 + 0.55 * smoothstep(-0.2, 0.5,
				_n_moist.get_noise_2d(x + 311.0, z - 97.0)))
		h = lerpf(h, _terrace(h, 5.5), 0.62 * cliff_mask)
	return h


# Returns [weight 0..1, pad_height] of the strongest pad at (x, z).
static func _pad_at(x: float, z: float) -> Array:
	var best_w := 0.0
	var best_h := 0.0
	for i in range(0, _pad_flat.size(), 5):
		var dx := x - _pad_flat[i]
		var dz := z - _pad_flat[i + 1]
		var blend_r: float = _pad_flat[i + 3]
		var d2 := dx * dx + dz * dz
		if d2 < blend_r * blend_r:
			var w := 1.0 - smoothstep(_pad_flat[i + 2], blend_r, sqrt(d2))
			if w > best_w:
				best_w = w
				best_h = _pad_flat[i + 4]
	# Floor zones: plateau centres at (700*(n-1), 0), n >= 2.
	var fx := roundf(x / 700.0)
	if fx >= 1.0 and absf(z) < 98.0 and absf(x - fx * 700.0) < 98.0:
		var dx := x - fx * 700.0
		var d := sqrt(dx * dx + z * z)
		if d < 98.0:
			var w := 1.0 - smoothstep(62.0, 98.0, d)
			if w > best_w:
				best_w = w
				best_h = 0.0
	return [best_w, best_h]


# Nearest point on a segment: [distance, t].
static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> Array:
	var ab := b - a
	var len2 := ab.length_squared()
	var t := 0.0 if len2 < 0.0001 else clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return [p.distance_to(a + ab * t), t]


# Nearest river point: [distance, water_y, half_width, signed_lateral]
# (INF if far). Lateral > 0 = left bank (gravel point bar), < 0 = right
# bank (muddy cut bank) — the asymmetry real meanders have.
static func _river_near(x: float, z: float) -> Array:
	var best_d := INF
	var best_w := 0.0
	var best_hw := 5.0
	var best_lat := 0.0
	var bucket: PackedInt32Array = _river_buckets.get(
		Vector2i(floori(x / 64.0), floori(z / 64.0)), PackedInt32Array())
	for i in bucket:
		var ax: float = _river_flat[i]
		var az: float = _river_flat[i + 1]
		var bx: float = _river_flat[i + 2]
		var bz: float = _river_flat[i + 3]
		if x < minf(ax, bx) - 26.0 or x > maxf(ax, bx) + 26.0 \
				or z < minf(az, bz) - 26.0 or z > maxf(az, bz) + 26.0:
			continue
		var abx := bx - ax
		var abz := bz - az
		var t := clampf(((x - ax) * abx + (z - az) * abz)
			/ (abx * abx + abz * abz), 0.0, 1.0)
		var dx := x - (ax + abx * t)
		var dz := z - (az + abz * t)
		var d := sqrt(dx * dx + dz * dz)
		if d < best_d:
			best_d = d
			best_w = lerpf(_river_flat[i + 4], _river_flat[i + 5], t)
			best_hw = lerpf(_river_flat[i + 6], _river_flat[i + 7], t)
			var seg_len := sqrt(abx * abx + abz * abz)
			best_lat = (abx * dz - abz * dx) / seg_len if seg_len > 0.001 else 0.0
	return [best_d, best_w, best_hw, best_lat]


# Nearest road point: [distance, road_height, signed_lateral] (INF if
# far). Signed lateral > 0 = left of travel direction; wheel ruts sit
# at |lateral| ~= 0.78 m, the grassy crown at 0.
static func _road_near(x: float, z: float) -> Array:
	var best_d := INF
	var best_h := 0.0
	var best_lat := 0.0
	var bucket: PackedInt32Array = _road_buckets.get(
		Vector2i(floori(x / 64.0), floori(z / 64.0)), PackedInt32Array())
	for i in bucket:
		var ax: float = _road_flat[i]
		var az: float = _road_flat[i + 1]
		var bx: float = _road_flat[i + 2]
		var bz: float = _road_flat[i + 3]
		if x < minf(ax, bx) - 13.0 or x > maxf(ax, bx) + 13.0 \
				or z < minf(az, bz) - 13.0 or z > maxf(az, bz) + 13.0:
			continue
		var abx := bx - ax
		var abz := bz - az
		var t := clampf(((x - ax) * abx + (z - az) * abz)
			/ (abx * abx + abz * abz), 0.0, 1.0)
		var dx := x - (ax + abx * t)
		var dz := z - (az + abz * t)
		var d := sqrt(dx * dx + dz * dz)
		if d < best_d:
			best_d = d
			best_h = lerpf(_road_flat[i + 4], _road_flat[i + 5], t)
			var seg_len := sqrt(abx * abx + abz * abz)
			best_lat = (abx * dz - abz * dx) / seg_len if seg_len > 0.001 else 0.0
	return [best_d, best_h, best_lat]


static func _in_bridge_corridor(x: float, z: float) -> bool:
	# Millbrook (335,-313) dir (0,1) len 21; Ruined City (606,-266)
	# dir ~(0.53,-0.85) len 27. Quick-reject by centre distance first.
	var dx := x - 335.0
	var dz := z + 313.0
	if dx * dx + dz * dz < 400.0 and absf(dz) < 13.5 and absf(dx) < 4.6:
		return true
	dx = x - 606.0
	dz = z + 266.0
	if dx * dx + dz * dz < 625.0:
		var along := dx * 0.53 + dz * -0.85
		var across := absf(dx * 0.85 + dz * 0.53)
		if absf(along) < 16.5 and across < 4.6:
			return true
	return false


# ------------------------------------------------- E1 feature helpers --

# Deterministic 0..1 hash for jittered feature grids (sinkholes, ponds).
static func _cell_hash(cx: int, cz: int, salt: int) -> float:
	var v := sin(float(cx) * 127.1 + float(cz) * 311.7
		+ float(salt) * 74.7) * 43758.5453
	return v - floorf(v)


# Nearest jittered-grid feature centre within reach of (x, z), or
# [false, Vector2.ZERO, 0.0]. Eligibility (hash roll + moisture at the
# CENTRE) is centre-based so height() and water_level_at() agree.
static func _grid_feature(x: float, z: float, cell: float, salt: int,
		roll: float, moist_lo: float, moist_hi: float) -> Array:
	_ensure()
	var ccx := floori(x / cell)
	var ccz := floori(z / cell)
	var best: Array = [false, Vector2.ZERO, 0.0]
	var best_d := INF
	for gx in range(ccx - 1, ccx + 2):
		for gz in range(ccz - 1, ccz + 2):
			if _cell_hash(gx, gz, salt) > roll:
				continue
			var centre := Vector2(
				(float(gx) + 0.22 + 0.56 * _cell_hash(gx, gz, salt + 1)) * cell,
				(float(gz) + 0.22 + 0.56 * _cell_hash(gx, gz, salt + 2)) * cell)
			var moist := 0.5 + 0.5 * _n_moist.get_noise_2d(centre.x, centre.y)
			if moist < moist_lo or moist > moist_hi:
				continue
			var d := Vector2(x, z).distance_to(centre)
			if d < best_d:
				best_d = d
				best = [true, centre, d]
	return best


## Sinkhole (doline) at (x, z): [found, centre, dist]. Dry limestone
## country only; the depression + raised rim are carved in height().
static func sinkhole_at(x: float, z: float) -> Array:
	_ensure()
	if absf(x) > 1500.0 or absf(z) > 1500.0:
		return _grid_feature(x, z, 95.0, 31, 0.34, 0.0, 0.58)
	return _bucket_feature(x, z, 95.0, _sink_buckets, 17.0)


## Rain pond at (x, z): [found, centre, dist]. Moist lowland bowls;
## water_level_at() fills them, scatter/footing treat them as water.
static func pond_at(x: float, z: float) -> Array:
	_ensure()
	if absf(x) > 1500.0 or absf(z) > 1500.0:
		return _grid_feature(x, z, 135.0, 47, 0.40, 0.56, 1.0)
	return _bucket_feature(x, z, 135.0, _pond_buckets, 20.0)


static func _bucket_feature(x: float, z: float, cell: float,
		buckets: Dictionary, reach: float) -> Array:
	# Own cell always; neighbour cells only within reach of the border
	# (feature centres can sit across it). 1 dict get for most calls.
	var ccx := floori(x / cell)
	var ccz := floori(z / cell)
	var fx := x - float(ccx) * cell
	var fz := z - float(ccz) * cell
	var x0 := ccx - 1 if fx < reach else ccx
	var x1 := ccx + 1 if fx > cell - reach else ccx
	var z0 := ccz - 1 if fz < reach else ccz
	var z1 := ccz + 1 if fz > cell - reach else ccz
	var best: Array = [false, Vector2.ZERO, 0.0]
	var best_d2 := INF
	for gx in range(x0, x1 + 1):
		for gz in range(z0, z1 + 1):
			var arr = buckets.get(Vector2i(gx, gz))
			if arr == null:
				continue
			for c in arr:
				var dx: float = x - c.x
				var dz: float = z - c.y
				var d2: float = dx * dx + dz * dz
				if d2 < best_d2:
					best_d2 = d2
					best = [true, c, sqrt(d2)]
	return best


# Nearest segment in a bucketed flat array: [distance, t, offset].
static func _bucket_seg_near(x: float, z: float, flat: PackedFloat32Array,
		stride: int, buckets: Dictionary) -> Array:
	var best_d := INF
	var best_t := 0.0
	var best_i := -1
	var bucket = buckets.get(Vector2i(floori(x / 64.0), floori(z / 64.0)))
	if bucket == null:
		return [INF, 0.0, -1]
	for i in bucket:
		var ax: float = flat[i]
		var az: float = flat[i + 1]
		var abx: float = flat[i + 2] - ax
		var abz: float = flat[i + 3] - az
		var len2 := abx * abx + abz * abz
		var t := 0.0 if len2 < 0.0001 else clampf(
			((x - ax) * abx + (z - az) * abz) / len2, 0.0, 1.0)
		var dx := x - (ax + abx * t)
		var dz := z - (az + abz * t)
		var d := sqrt(dx * dx + dz * dz)
		if d < best_d:
			best_d = d
			best_t = t
			best_i = i
	return [best_d, best_t, best_i]


static func _trail_dist(x: float, z: float) -> float:
	if x < -175.0 or x > 535.0 or z < -435.0 or z > 395.0:
		return INF
	return _bucket_seg_near(x, z, _trail_flat, 4, _trail_buckets)[0]


# Nearest tributary point: [distance, water_y] (INF if far).
static func _tributary_near(x: float, z: float) -> Array:
	if x < -245.0 or x > 645.0 or z < -425.0 or z > 495.0:
		return [INF, 0.0]
	var near := _bucket_seg_near(x, z, _trib_flat, 6, _trib_buckets)
	if near[2] < 0:
		return [INF, 0.0]
	var i: int = near[2]
	return [near[0], lerpf(_trib_flat[i + 4], _trib_flat[i + 5], near[1])]


static func _wadi_dist(x: float, z: float) -> float:
	if x < 225.0 or x > 485.0 or z < -145.0 or z > 100.0:
		return INF
	return _bucket_seg_near(x, z, _wadi_flat, 4, _wadi_buckets)[0]


# Full height + surface weights:
# [height, sand_w, dirt_w, moisture, mud_w, gravel_w, rut_w, gully_w,
#  talus_w, bog_w, dune_w, flower_w, litter_w, avalanche_w, spring_w,
#  char_w]  (indices 8+ are ENVIRONMENT-500 lane E1).
# One pass so mesh vertex colours reuse the river/road queries.
# with_weights=false is the lean path for gameplay sampling (height is
# IDENTICAL either way: micro-relief/ruts/gullies always apply).
static func _height_info(x: float, z: float, with_weights: bool = true) -> Array:
	_ensure()
	var h := _raw_height(x, z)
	var sand_w := 0.0
	var dirt_w := 0.0
	var mud_w := 0.0
	var gravel_w := 0.0
	var rut_w := 0.0
	var gully_w := 0.0
	var talus_w := 0.0
	var bog_w := 0.0
	var dune_w := 0.0
	var flower_w := 0.0
	var litter_w := 0.0
	var avalanche_w := 0.0
	var spring_w := 0.0
	var char_w := 0.0
	# Moisture is needed by E1 landforms in BOTH paths (height must be
	# identical with/without weights), so sample it unconditionally.
	var moisture_val := 0.5 + 0.5 * _n_moist.get_noise_2d(x, z)
	# Lake basin + rim.
	var ldx := x - LAKE_CENTRE.x
	var ldz := z - LAKE_CENTRE.y
	var lake_d2 := ldx * ldx + ldz * ldz
	var lake_d := INF
	if lake_d2 < LAKE_RADIUS * LAKE_RADIUS * 2.89:
		lake_d = sqrt(lake_d2)
		var bed := LAKE_BED_Y + pow(clampf(lake_d / LAKE_RADIUS, 0.0, 1.0), 2.0) * 1.6
		var w := 1.0 - smoothstep(LAKE_RADIUS * 0.72, LAKE_RADIUS * 1.04, lake_d)
		h = lerpf(h, bed, w)
		h += 1.5 * exp(-pow((lake_d - LAKE_RADIUS * 1.16) / 13.0, 2.0)) * (1.0 - w)
		# E1 beach berm: storm ridge just above the waterline, broken
		# into cusps (scallops) around the shore.
		var shore_ang := atan2(ldz, ldx)
		var cusp := 0.72 + 0.28 * sin(shore_ang * 18.0
			+ _n_patch.get_noise_2d(x * 0.4, z * 0.4) * 2.0)
		h += 0.34 * cusp * exp(-pow((lake_d - LAKE_RADIUS * 1.035) / 3.4, 2.0))
		# E1 inlet delta: shallow sediment fan where the inlet stream
		# meets the lake (north shore), walkable gravel/sand shallows.
		var delta_d := Vector2(x, z).distance_to(Vector2(104, 402))
		if delta_d < 26.0:
			var fan := exp(-pow(delta_d / 15.0, 2.0))
			h = lerpf(h, LAKE_WATER_Y - 0.28, fan * 0.75)
			if with_weights:
				sand_w = maxf(sand_w, fan * 0.9)
				gravel_w = maxf(gravel_w, fan * 0.55)
		if with_weights:
			sand_w = maxf(sand_w, (1.0 - smoothstep(LAKE_RADIUS * 0.86,
				LAKE_RADIUS * 1.10, lake_d)) * smoothstep(LAKE_WATER_Y - 1.6,
				LAKE_WATER_Y + 0.5, h))
			# Wet mud ring at the waterline, gravel just above the sand.
			mud_w = maxf(mud_w, (1.0 - smoothstep(LAKE_RADIUS * 0.80,
				LAKE_RADIUS * 0.98, lake_d)) * smoothstep(LAKE_WATER_Y - 0.9,
				LAKE_WATER_Y + 0.15, h) * (1.0 - smoothstep(
				LAKE_WATER_Y + 0.25, LAKE_WATER_Y + 0.9, h)))
			gravel_w = maxf(gravel_w, 0.7 * smoothstep(LAKE_RADIUS * 1.02,
				LAKE_RADIUS * 1.14, lake_d) * (1.0 - smoothstep(
				LAKE_RADIUS * 1.18, LAKE_RADIUS * 1.38, lake_d)))
	var in_bridge := _in_bridge_corridor(x, z)
	# Roads cut/fill to their grade-clamped profile (not under bridges,
	# where the channel must stay open below the deck).
	var road := _road_near(x, z)
	var road_d: float = road[0]
	if road_d < 11.0:
		if not in_bridge:
			var w := pow(1.0 - smoothstep(3.4, 11.0, road_d), 1.5)
			h = lerpf(h, road[1], w)
		if with_weights:
			dirt_w = maxf(dirt_w, 1.0 - smoothstep(2.6, 5.2, road_d))
			# Gravel shoulder where carts throw stones off the track.
			gravel_w = maxf(gravel_w, 0.55 * smoothstep(2.8, 3.5, road_d)
				* (1.0 - smoothstep(4.2, 6.2, road_d)))
	# Settlement pads AFTER roads (all y=0: existing buildings need no
	# vertical change; road causeways must not ridge through towns).
	var pad := _pad_at(x, z)
	var pad_w: float = pad[0]
	if pad_w > 0.0:
		h = lerpf(h, pad[1], pad_w)
		if with_weights:
			# Worn village earth: patchy dirt trodden into the grass,
			# strongest near the pad centre, noise-broken edges.
			var worn := 0.5 + 0.5 * _n_moist.get_noise_2d(
				x * 2.7 + 517.0, z * 2.7 - 233.0)
			dirt_w = maxf(dirt_w, pad_w * smoothstep(0.42, 0.78, worn) * 0.75)
			gravel_w = maxf(gravel_w, pad_w * smoothstep(0.72, 0.95, worn) * 0.5)
	# River valley carve (last word: gorges through hills and pad rims).
	var river := _river_near(x, z)
	var river_d: float = river[0]
	if river_d < river[2] + 11.0:
		if river_d < river[2] + 5.0:
			var bed_y: float = river[1] - 1.1
			var cap: float
			if in_bridge:
				# Keep town-side banks at pad height beside the deck.
				cap = lerpf(bed_y, 0.2, smoothstep(river[2] * 0.7,
					river[2] + 1.6, river_d))
			else:
				var bank_y: float = river[1] + 2.2
				if pad_w > 0.5:
					bank_y = maxf(bank_y, pad[1])
				cap = lerpf(bed_y, bank_y, smoothstep(river[2] * 0.4,
					river[2] + 4.0, river_d))
			h = minf(h, cap)
		if not in_bridge and river_d > river[2] + 0.8 \
				and (pad_w < 0.85 or river[1] > pad[1] + 0.5):
			# Levee: raised natural bank so plains reaches don't flood
			# the towpath; no-op inside gorges (terrain already higher).
			var levee: float = river[1] + 1.45 * exp(
				-pow((river_d - (river[2] + 2.6)) / 5.2, 2.0))
			h = maxf(h, levee)
		# E1 floodplain: gentle flat bench beyond the levee where the
		# valley is low (spring floods spread here, not into towns).
		if not in_bridge and pad_w < 0.6 and road_d > 6.0 \
				and river_d > river[2] + 4.0 and river_d < river[2] + 22.0 \
				and h < river[1] + 3.4 and h > river[1] + 0.4:
			var fp_w := smoothstep(river[2] + 4.0, river[2] + 9.0, river_d) \
				* (1.0 - smoothstep(river[2] + 15.0, river[2] + 22.0, river_d))
			h = lerpf(h, river[1] + 1.55, fp_w * 0.38)
		# E1 fords: gravel bar raises the bed to wading depth.
		for ford in FORDS:
			var fdx: float = x - ford[0].x
			var fdz: float = z - ford[0].y
			var fd2 := fdx * fdx + fdz * fdz
			if fd2 < 56.25 and river_d < river[2] + 1.5:
				var fd := sqrt(fd2)
				var bar := exp(-pow(fd / 4.6, 2.0))
				h = maxf(h, lerpf(h, ford[1] - 0.36, bar))
				if with_weights:
					gravel_w = maxf(gravel_w, bar * 0.9)
		if with_weights:
			# E1 meander asymmetry: gravel point bar on the left bank,
			# muddy cut bank on the right.
			if river[3] > 0.0:
				gravel_w = maxf(gravel_w, 0.8 * smoothstep(river[2] - 0.5,
					river[2] + 1.2, river_d) * (1.0 - smoothstep(
					river[2] + 3.2, river[2] + 6.0, river_d)))
			elif h > river[1] + 1.1:
				mud_w = maxf(mud_w, 0.65 * (1.0 - smoothstep(river[2] + 0.4,
					river[2] + 3.4, river_d)))
		if with_weights:
			sand_w = maxf(sand_w, (1.0 - smoothstep(river[2] + 0.5,
				river[2] + 3.6, river_d)) * smoothstep(river[1] - 1.4,
				river[1] + 0.45, h))
			# Mud: the wet band right at/below bank waterline.
			mud_w = maxf(mud_w, (1.0 - smoothstep(river[2] - 0.4,
				river[2] + 2.4, river_d)) * smoothstep(river[1] - 1.2,
				river[1] - 0.1, h) * (1.0 - smoothstep(river[1] + 0.35,
				river[1] + 1.15, h)))
			gravel_w = maxf(gravel_w, 0.75 * smoothstep(river[2] + 1.8,
				river[2] + 3.4, river_d) * (1.0 - smoothstep(river[2] + 5.0,
				river[2] + 8.5, river_d)))
			dirt_w = maxf(dirt_w, 0.5 * (1.0 - smoothstep(river[2] + 2.0,
				river[2] + 6.0, river_d)))
	# Cave hills + entrance aprons.
	var cave_w := 0.0
	for i in range(0, _cave_flat.size(), 9):
		var hdx := x - _cave_flat[i + 5]
		var hdz := z - _cave_flat[i + 6]
		var hd2 := hdx * hdx + hdz * hdz
		if hd2 < 1600.0:
			h += 18.0 * exp(-hd2 / 289.0)
		var adx := x - _cave_flat[i + 7]
		var adz := z - _cave_flat[i + 8]
		var ad2 := adx * adx + adz * adz
		if ad2 < 169.0:
			var w := 1.0 - smoothstep(5.0, 13.0, sqrt(ad2))
			cave_w = maxf(cave_w, w)
			h = lerpf(h, _cave_flat[i + 4], w)
			if with_weights:
				dirt_w = maxf(dirt_w, w * 0.8)
				gravel_w = maxf(gravel_w, w * 0.45)
	# ---- ground detail (round 4: "ground too flat") -------------------
	# Wheel ruts + crown on dirt roads. Carved into height() itself so
	# feet/horse/loot dip into the ruts; faded out on settlement pads
	# (town streets stay level for buildings) and off bridge decks.
	if road_d < 3.4 and not in_bridge:
		var lat: float = road[2]
		var rut := exp(-pow((absf(lat) - 0.78) / 0.36, 2.0))
		var crown := exp(-pow(lat / 0.55, 2.0))
		var rut_depth := (1.0 - pad_w) * (1.0 - cave_w)
		h += (0.028 * crown - 0.078 * rut) * rut_depth
		rut_w = rut
		if with_weights:
			# Compacted dark dirt inside the ruts.
			dirt_w = maxf(dirt_w, rut * 0.95)
	# Erosion gullies: anisotropic ridged channels carved into high
	# ground (shader darkens the same channels on steep faces).
	if h > 13.0:
		var gn := 1.0 - absf(_n_gully.get_noise_2d(x * 0.55, z * 0.16))
		var channel := pow(smoothstep(0.62, 0.96, gn), 2.0)
		gully_w = channel * smoothstep(13.0, 24.0, h) * (1.0 - pad_w)
		h -= 0.42 * gully_w
		if with_weights:
			gravel_w = maxf(gravel_w, gully_w * 0.65)  # scree in gullies
	# ---- ENVIRONMENT-500 lane E1 landforms ----------------------------
	# All masked away from pads/cave aprons/bridges and faded off road
	# tread + river channel, so towns, grades and banks never change.
	var civ := (1.0 - pad_w) * (1.0 - cave_w)
	if in_bridge:
		civ = 0.0
	var road_fade := 1.0
	if road_d < 10.0:
		road_fade = smoothstep(3.6, 9.5, road_d)
	var river_fade := 1.0
	if river_d < river[2] + 8.0:
		river_fade = smoothstep(river[2] + 1.0, river[2] + 7.0, river_d)
	var wild := civ * road_fade * river_fade
	if wild > 0.003:
		# Shared E1 fields (2 noise evals feed ~10 landforms via
		# thresholds/transforms — per-feature noise calls tripled
		# chunk build time on the UHD target).
		var form_v := _n_form.get_noise_2d(x * 0.8, z * 0.8)
		var patch_v := _n_patch.get_noise_2d(x * 0.55, z * 0.55)
		# Ridge spurs: elongated ridged fingers running off the massifs
		# (rotated coords stretch the noise along the spur direction);
		# arête sharpening adds a crisper crest line above the snowline.
		if h > 9.0:
			var su := x * 0.8 + z * 0.6
			var sv := -x * 0.6 + z * 0.8
			var spur := pow(1.0 - absf(_n_form.get_noise_2d(
				su * 0.55, sv * 0.16)), 3.0)
			h += spur * 2.1 * smoothstep(9.0, 26.0, h) * wild
			if h > 30.0:
				h += (spur) * (spur) * 1.15 * smoothstep(30.0, 40.0, h) * wild
			# Fine terrace steps: a second, tighter benching on mid
			# slopes (strata ledges you can walk along), patch-masked.
			if h < 32.0:
				var bench_mask := 0.30 + 0.70 * smoothstep(-0.25, 0.55, patch_v)
				h = lerpf(h, _terrace(h, 2.3),
					0.30 * bench_mask * smoothstep(8.0, 15.0, h) * wild)
		# Scree / talus aprons: loose stone cones below cliff country —
		# slight raise, heavy gravel weight, slide data for footing.
		if h > 11.0 and h < 34.0:
			talus_w = smoothstep(12.0, 19.0, h) \
				* (1.0 - smoothstep(27.0, 34.0, h)) \
				* smoothstep(-0.15, 0.6, form_v) * wild
			h += talus_w * 0.34 * (0.55 + 0.45 * form_v)
			if with_weights:
				gravel_w = maxf(gravel_w, talus_w * 0.88)
		# Alluvial fans: sediment spreads where gullies leave the hills.
		if h > 5.0 and h < 17.0:
			var fan_w := smoothstep(0.25, 0.75, -patch_v) \
				* smoothstep(5.0, 8.0, h) * (1.0 - smoothstep(13.0, 17.0, h))
			h += fan_w * 0.16 * wild
			if with_weights:
				gravel_w = maxf(gravel_w, fan_w * 0.5 * wild)
				sand_w = maxf(sand_w, fan_w * 0.3 * wild)
		# Moraine ridges: glacial debris arcs ringing each massif.
		if h < 36.0 and patch_v > -0.35:
			for i in range(0, _massif_flat.size(), 4):
				var mdx := x - _massif_flat[i]
				var mdz := z - _massif_flat[i + 1]
				var mr: float = _massif_flat[i + 3]
				var md2 := mdx * mdx + mdz * mdz
				if md2 > mr * mr * 0.38 and md2 < mr * mr * 1.56:
					var md := sqrt(md2)
					h += 0.85 * exp(-pow((md - mr * 0.92) / 9.0, 2.0)) \
						* smoothstep(-0.35, 0.45, patch_v) * wild
		# Cirque bowls carved into three massif flanks.
		if h > 18.0:
			for cirque in CIRQUES:
				var cdx: float = x - cirque[0].x
				var cdz: float = z - cirque[0].y
				var cd2 := cdx * cdx + cdz * cdz
				if cd2 < cirque[1] * cirque[1] * 2.56:
					h -= cirque[2] * exp(-cd2 / (cirque[1] * cirque[1])) * wild
		# Snow cornices + lee drifts + crevasse slots above snowline.
		if h > 29.0:
			var snow_mask := smoothstep(29.0, 37.0, h)
			var drift := pow(1.0 - absf(_n_form.get_noise_2d(
				(x + WIND_DIR.x * 14.0) * 0.7,
				(z + WIND_DIR.y * 14.0) * 0.7)), 2.0)
			h += drift * 0.38 * snow_mask * wild  # cornice lip / drift
			var crev := pow(smoothstep(0.80, 0.97, 1.0 - absf(
				_n_gully.get_noise_2d(x * 0.22 - z * 0.5,
					z * 0.22 + x * 0.5))), 2.0)
			h -= crev * 0.30 * snow_mask * wild
			# Avalanche chutes: smooth steep tracks down snow slopes.
			avalanche_w = pow(smoothstep(0.55, 0.95, 1.0 - absf(
				_n_form.get_noise_2d(x * 0.16 + 97.0, z * 0.85))), 2.0) \
				* snow_mask * wild
			h -= avalanche_w * 0.22
		# Sinkholes: dry-country dolines with a raised rim lip.
		if h > 2.5 and h < 22.0 and moisture_val < 0.62:
			var sink := sinkhole_at(x, z)
			if sink[0] and sink[2] < 17.0:
				var sd: float = sink[2]
				h -= 1.15 * exp(-(sd / 6.0) * (sd / 6.0)) * wild
				h += 0.26 * exp(-pow((sd - 8.5) / 2.6, 2.0)) * wild
				if with_weights:
					gravel_w = maxf(gravel_w,
						exp(-(sd / 7.0) * (sd / 7.0)) * 0.45)
		# Rain ponds: moist lowland bowls (water_level_at fills them).
		if h < 9.5 and moisture_val > 0.52:
			var pond := pond_at(x, z)
			if pond[0] and pond[2] < 20.0:
				var pd: float = pond[2]
				h -= 0.85 * exp(-(pd / 9.0) * (pd / 9.0)) * wild
				if with_weights:
					mud_w = maxf(mud_w, exp(-(pd / 11.0) * (pd / 11.0)) * 0.8)
		# Dune ridges in dry patches: asymmetric slip-face profile.
		if h > 1.2 and h < 15.0 and moisture_val < 0.46:
			dune_w = smoothstep(0.05, 0.55, form_v) \
				* (1.0 - moisture_val * 1.6) * wild
			if dune_w > 0.01:
				var phase := fposmod((x * 0.55 + z * 1.35) * 0.16
					+ patch_v * 0.8, 1.0)
				var profile := pow(phase, 1.7) if phase < 0.82 \
					else 1.0 - (phase - 0.82) / 0.18 * 0.85
				h += dune_w * 0.30 * profile
				if with_weights:
					sand_w = maxf(sand_w, dune_w * 0.95)
		# Bog: waterlogged peat flats in moist hollows (soft footing).
		if h < 6.5 and moisture_val > 0.66:
			bog_w = smoothstep(0.66, 0.85, moisture_val) \
				* smoothstep(0.05, 0.6, patch_v) * wild
			h -= bog_w * 0.07
			if with_weights:
				mud_w = maxf(mud_w, bog_w * 0.75)
		# Frost-heave hummocks (moist lowland) + molehill bumps (meadow).
		if h < 9.0:
			var micro_v := _n_micro.get_noise_2d(x * 1.9 + 307.0, z * 1.9 - 113.0)
			var hum := (0.5 + 0.5 * micro_v) * (0.5 + 0.5 * micro_v)
			h += hum * 0.085 * smoothstep(0.55, 0.8, moisture_val) * wild
			var mole := pow(smoothstep(0.72, 0.97,
				fposmod(micro_v * 5.7 + patch_v, 1.0)), 2.0)
			h += mole * 0.055 * (1.0 - smoothstep(0.6, 0.85, moisture_val)) * wild
			if with_weights:
				dirt_w = maxf(dirt_w, mole * 0.55)
		# Badland rills (dry high dirt) + crossing erosion rill set:
		# one anisotropic gully sample, two channel transforms.
		if h > 11.0:
			var gully_v := 1.0 - absf(_n_gully.get_noise_2d(x * 0.9 + 53.0, z * 0.24))
			if moisture_val < 0.45:
				var rill := (smoothstep(0.6, 0.95, gully_v)) * (smoothstep(0.6, 0.95, gully_v))
				h -= rill * 0.13 * wild
				if with_weights:
					dirt_w = maxf(dirt_w, rill * 0.5)
			if h > 13.0:
				var rill2 := pow(smoothstep(0.66, 0.96,
					fposmod(gully_v * 3.1 + form_v * 0.5, 1.0)), 2.0)
				h -= rill2 * 0.20 * smoothstep(13.0, 24.0, h) * wild
				if with_weights:
					gravel_w = maxf(gravel_w, rill2 * 0.4)
		# Talus cones at cave-hill bases (rubble aprons by entrances).
		for i in range(0, _cave_flat.size(), 9):
			var tdx := x - _cave_flat[i + 5]
			var tdz := z - _cave_flat[i + 6]
			var td2 := tdx * tdx + tdz * tdz
			if td2 > 169.0 and td2 < 900.0:
				var td := sqrt(td2)
				var cone := exp(-pow((td - 19.0) / 6.5, 2.0)) * civ
				h += cone * 0.4
				if with_weights:
					gravel_w = maxf(gravel_w, cone * 0.6)
		# Waterfall plunge pools at each fall base.
		for fall in WATERFALLS:
			var wdx: float = x - fall[1].x
			var wdz: float = z - fall[1].y
			if wdx * wdx + wdz * wdz < 121.0:
				var wd := sqrt(wdx * wdx + wdz * wdz)
				h -= 0.8 * exp(-(wd / 5.0) * (wd / 5.0)) * civ
				if with_weights:
					mud_w = maxf(mud_w, exp(-(wd / 7.0) * (wd / 7.0)) * 0.7)
					gravel_w = maxf(gravel_w, exp(-(wd / 9.0) * (wd / 9.0)) * 0.5)
		# Tributary channels: shallow carved beds with their own water.
		var trib := _tributary_near(x, z)
		if trib[0] < 9.0:
			var cap := lerpf(trib[1] - 0.75, trib[1] + 1.5,
				smoothstep(0.9, 5.5, trib[0]))
			h = minf(h, lerpf(h, cap, civ))
			if with_weights:
				mud_w = maxf(mud_w, (1.0 - smoothstep(1.2, 3.6, trib[0])) * 0.8)
				gravel_w = maxf(gravel_w,
					smoothstep(2.0, 3.4, trib[0])
					* (1.0 - smoothstep(4.5, 7.5, trib[0])) * 0.6)
		# Dry wash (wadi): gravel bed, storm-carved, usually dry.
		var wadi_d := _wadi_dist(x, z)
		if wadi_d < 8.0:
			h -= 0.5 * exp(-(wadi_d / 3.2) * (wadi_d / 3.2)) * wild
			if with_weights:
				gravel_w = maxf(gravel_w,
					exp(-(wadi_d / 4.2) * (wadi_d / 4.2)) * 0.85)
				sand_w = maxf(sand_w, exp(-(wadi_d / 6.0) * (wadi_d / 6.0)) * 0.4)
		# Foot trails: worn tread depression + dirt (desire lines).
		var trail_d := _trail_dist(x, z)
		if trail_d < 6.0:
			var tread := exp(-(trail_d / 1.15) * (trail_d / 1.15))
			h -= tread * 0.045 * civ * road_fade
			if with_weights:
				dirt_w = maxf(dirt_w, tread * 0.92)
				gravel_w = maxf(gravel_w, exp(-pow((trail_d - 1.9) / 0.9, 2.0)) * 0.35)
		if with_weights:
			# Spring seeps: muddy slope-break patches (particle/audio
			# data via spring_w; feature points find the strongest).
			if h > 7.0 and h < 21.0 and moisture_val > 0.58:
				var spring_t := smoothstep(0.22, 0.72, patch_v * 0.6 + form_v * 0.4)
				spring_w = spring_t * spring_t * wild
				mud_w = maxf(mud_w, spring_w * 0.85)
			# Leaf litter under moist forest floor; pine-needle carpet
			# in the cooler upland band.
			if h < 24.0 and moisture_val > 0.52:
				litter_w = smoothstep(0.52, 0.78, moisture_val) \
					* smoothstep(0.0, 0.55, -form_v) * wild
				dirt_w = maxf(dirt_w, litter_w * 0.45)
			# Wildflower meadow weight (vegetation lane density data).
			if h > 0.5 and h < 22.0:
				flower_w = smoothstep(0.45, 0.72, moisture_val) \
					* (1.0 - smoothstep(0.78, 0.95, moisture_val)) \
					* smoothstep(0.15, 0.7, patch_v) * wild
			# Old burn scar: rare charcoal patches on dry slopes.
			if h > 4.0 and h < 26.0 and moisture_val < 0.52:
				var char_t := smoothstep(0.40, 0.80, -patch_v)
				char_w = char_t * char_t * wild
				dirt_w = maxf(dirt_w, char_w * 0.8)
	# Micro-relief: small bumps/dips everywhere EXCEPT where feet and
	# buildings need level ground (pads, road tread, river channel,
	# lake bed, cave aprons, bridge corridors).
	var micro_mask := (1.0 - pad_w) * (1.0 - cave_w)
	if road_d < 9.0:
		micro_mask *= smoothstep(2.4, 7.0, road_d)
	if river_d < river[2] + 9.0:
		micro_mask *= smoothstep(river[2] + 0.5, river[2] + 7.0, river_d)
	if lake_d < LAKE_RADIUS * 1.35:
		micro_mask *= smoothstep(LAKE_RADIUS * 0.92, LAKE_RADIUS * 1.30, lake_d)
	if in_bridge:
		micro_mask = 0.0
	if micro_mask > 0.003:
		# Amplitude grows slightly with altitude (rocky uplands rougher
		# than meadow), capped so slopes stay walkable.
		var amp := 0.085 + 0.05 * smoothstep(8.0, 30.0, h)
		h += _n_micro.get_noise_2d(x, z) * amp * micro_mask
		h += _n_micro.get_noise_2d(x * 3.1 + 91.0, z * 3.1 - 47.0) \
			* 0.026 * micro_mask
	var moisture := moisture_val
	if with_weights:
		# Dry sand patches: wind-blown drifts on dry, gentle lowland.
		if h > 1.5 and h < 15.0 and pad_w < 0.4:
			var dry := _n_moist.get_noise_2d(x * 0.8 - 733.0, z * 0.8 + 389.0)
			sand_w = maxf(sand_w, smoothstep(0.38, 0.72, dry)
				* (1.0 - moisture) * 1.15 * (1.0 - pad_w))
	return [h, sand_w, dirt_w, moisture, mud_w, gravel_w, rut_w, gully_w,
		talus_w, bog_w, dune_w, flower_w, litter_w, avalanche_w, spring_w,
		char_w]


# ------------------------------------------------------------- sampling --

## Terrain surface height at (x, z). Deterministic, infinite, seamless.
static func height(x: float, z: float) -> float:
	return _height_info(x, z, false)[0]


## Cached height for mesh grids (keys quantised to 0.25 m; chunk grids
## are aligned to 1.25/2.5/5 m so border vertices hit exactly and
## neighbouring chunks/LOD rebuilds share samples).
static func height_cached(x: float, z: float) -> float:
	return _info_cached(x, z)[0]


static func _info_cached(x: float, z: float) -> PackedFloat32Array:
	var key := Vector2i(roundi(x * 4.0), roundi(z * 4.0))
	if _grid_cache.has(key):
		return _grid_cache[key]
	if _grid_cache.size() > 240000:
		_grid_cache.clear()
	var info := _height_info(x, z, true)
	var packed := PackedFloat32Array(info)
	_grid_cache[key] = packed
	return packed


static func height_at(pos: Vector3) -> float:
	return height(pos.x, pos.z)


## Surface normal via central differences (eps = 1.2 m, matches LOD0 grid).
static func normal_at(x: float, z: float) -> Vector3:
	var e := 1.2
	var dx := height(x + e, z) - height(x - e, z)
	var dz := height(x, z + e) - height(x, z - e)
	return Vector3(-dx, 2.0 * e, -dz).normalized()


static func slope_deg_at(x: float, z: float) -> float:
	return rad_to_deg(acos(clampf(normal_at(x, z).y, -1.0, 1.0)))


## Slope-aspect lushness: +1 saturated north-facing (-Z face, shaded,
## moist), -1 saturated south-facing (sun-baked, dry), 0 flat or
## east/west. Vegetation placement/size/colour key off this
## (scripts/slope_aspect.gd); north = -Z as in the moss splat below.
static func aspect_lushness_at(x: float, z: float) -> float:
	var e := 1.6
	return SA.lushness_from_gz(
		(height(x, z + e) - height(x, z - e)) / (2.0 * e))


## Water surface Y at (x, z), or -9999 when there is no water here.
static func water_level_at(x: float, z: float) -> float:
	var p := Vector2(x, z)
	if p.distance_to(LAKE_CENTRE) < LAKE_RADIUS:
		return LAKE_WATER_Y
	var river := _river_near(x, z)
	if river[0] < river[2] + 1.0:
		return river[1]
	# E1 tributary streams carry their own water surface.
	var trib := _tributary_near(x, z)
	if trib[0] < 2.4:
		return trib[1]
	# E1 rain ponds: level sits 0.45 m over the carved bowl centre;
	# rejected near pads/roads so towns never flood.
	var pond := pond_at(x, z)
	if pond[0] and pond[2] < 17.0:
		var centre: Vector2 = pond[1]
		if _pad_at(centre.x, centre.y)[0] < 0.25 \
				and road_distance(centre.x, centre.y) > 15.0:
			var level := height(centre.x, centre.y) + 0.45
			if level < 9.5 and height(x, z) < level + 0.05:
				return level
	return -9999.0


## Depth of water over the terrain at pos (<= 0 when dry).
static func swim_depth(pos: Vector3) -> float:
	var wl := water_level_at(pos.x, pos.z)
	if wl < -9000.0:
		return -1.0
	return wl - height(pos.x, pos.z)


static func road_distance(x: float, z: float) -> float:
	_ensure()
	return _road_near(x, z)[0]


static func river_distance(x: float, z: float) -> float:
	return _river_near(x, z)[0]


## Bridge deck height at (x, z), or -9999 when not on a bridge.
static func bridge_deck_height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	for br in BRIDGES:
		var rel: Vector2 = p - br[1]
		var dir: Vector2 = br[2].normalized()
		var along := rel.dot(dir)
		var across := absf(rel.dot(Vector2(-dir.y, dir.x)))
		var half_len: float = br[3] * 0.5
		if absf(along) <= half_len and across <= 3.1:
			var t: float = (along + half_len) / br[3]
			var bank_h := 0.15
			return bank_h + sin(t * PI) * br[4]
	return -9999.0


# Cave centreline points (world XZ) + floor heights, entrance -> chamber.
static func _cave_centreline(cave: Dictionary) -> Array:
	var entrance: Vector2 = cave.entrance
	var facing: Vector2 = cave.facing.normalized()
	var inward := -facing
	var side := Vector2(-inward.y, inward.x)
	var pts: Array = []
	var steps := 8
	for i in steps + 1:
		var t := float(i) / float(steps)
		# Gentle S-bend so the chamber isn't visible from the entrance.
		var bend := sin(t * PI * 0.85) * 4.2
		var pos: Vector2 = entrance + inward * (t * cave.length) + side * bend
		var fy: float = cave.floor_y - t * 1.6
		pts.append([pos, fy])
	return pts


## Cave floor height at (x, z), or -9999 when not inside a cave.
static func cave_floor_height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	for cave in CAVES:
		if p.distance_to(cave.entrance) > cave.length + cave.chamber_r + 6.0:
			continue
		var line := _cave_centreline(cave)
		for i in line.size() - 1:
			var dt := _seg_dist(p, line[i][0], line[i + 1][0])
			if dt[0] < 2.6:
				return lerpf(line[i][1], line[i + 1][1], dt[1])
		var chamber: Vector2 = line[line.size() - 1][0]
		if p.distance_to(chamber) < cave.chamber_r:
			return line[line.size() - 1][1]
	return -9999.0


## THE walkable-ground query for player/enemies/NPCs/animals/horse/loot.
## from_y = caller's current Y: inside a cave footprint, a caller already
## below the terrain surface stays on the cave floor; a caller on the
## hill above stays on the terrain. On a bridge, the deck wins when the
## caller is above the channel. Default from_y = +INF (surface caller).
static func ground_height(x: float, z: float, from_y: float = INF) -> float:
	var terrain_y := height(x, z)
	var cave_y := cave_floor_height(x, z)
	if cave_y > -9000.0 and from_y < terrain_y - 2.0:
		return cave_y
	var deck_y := bridge_deck_height(x, z)
	if deck_y > -9000.0 and from_y > deck_y - 1.6:
		return maxf(terrain_y, deck_y)
	return terrain_y


## Full surface classification for scatter rules, footstep audio, AI, map.
## biome/surface is one of: water|mud|sand|gravel|dirt|grass|rock|snow|wood
## (wood = bridge deck under the caller's feet; needs pos.y, see
## surface_name_at). Order mirrors the terrain shader's blend stack.
static func surface_at(x: float, z: float) -> Dictionary:
	var info := _height_info(x, z)
	var h: float = info[0]
	var nrm := normal_at(x, z)
	var slope := rad_to_deg(acos(clampf(nrm.y, -1.0, 1.0)))
	var wl := water_level_at(x, z)
	var depth := (wl - h) if wl > -9000.0 else -1.0
	var biome := "grass"
	if depth > 0.06:
		biome = "water"
	elif h > 31.0 and slope < 36.0:
		biome = "snow"
	elif slope > 37.0:
		biome = "rock"
	elif info[4] > 0.42:
		biome = "mud"
	elif info[1] > 0.45:
		biome = "sand"
	elif info[2] > 0.45:
		biome = "dirt"
	elif info[5] > 0.5:
		biome = "gravel"
	return {"height": h, "slope_deg": slope, "normal": nrm,
		"aspect_lushness": SA.lushness_from_gradient(
			-nrm.x / maxf(nrm.y, 0.05), -nrm.z / maxf(nrm.y, 0.05)),
		"biome": biome, "surface": biome,
		"water_depth": depth, "water_level": wl,
		"road_dist": road_distance(x, z), "river_dist": river_distance(x, z),
		"moisture": info[3], "sand_w": info[1], "dirt_w": info[2],
		"mud_w": info[4], "gravel_w": info[5], "rut_w": info[6],
		"gully_w": info[7], "talus_w": info[8], "bog_w": info[9],
		"dune_w": info[10], "flower_w": info[11], "litter_w": info[12],
		"avalanche_w": info[13], "spring_w": info[14], "char_w": info[15],
		"strata_band": strata_band_at(x, z, h).band,
		"habitat": habitat_at(x, z, info),
		"walkable": slope <= MAX_WALK_SLOPE_DEG and depth < 1.1}


## Surface name at a world position (footsteps / speed / footprints).
## pos.y matters only for bridge decks ("wood") and shallow water.
static func surface_name_at(pos: Vector3) -> String:
	var deck := bridge_deck_height(pos.x, pos.z)
	if deck > -9000.0 and pos.y > deck - 1.2:
		return "wood"
	return surface_at(pos.x, pos.z).biome


## Slope rules for scatter: no trees on cliffs, rocks love steep ground,
## grass/flowers only on gentle moist ground, nothing in water/roads.
static func scatter_ok(x: float, z: float, kind: String) -> bool:
	# Lean placement check (called thousands of times per chunk):
	# forward-difference slope from 3 height samples.
	var h := height(x, z)
	var wl := water_level_at(x, z)
	if wl > -9000.0 and wl - h > 0.05:
		return false
	var rd := road_distance(x, z)
	if kind == "pebble":
		if rd < 3.1:  # not in the wheel tread itself
			return false
	elif kind == "clump" or kind == "twig":
		if rd < 3.3:
			return false
	elif rd < 5.5:
		return false
	for i in range(0, _cave_flat.size(), 9):
		var cdx := x - _cave_flat[i]
		var cdz := z - _cave_flat[i + 1]
		if cdx * cdx + cdz * cdz < 110.0:
			return false
	var e := 1.6
	var gx := (height(x + e, z) - h) / e
	var gz := (height(x, z + e) - h) / e
	var slope := rad_to_deg(atan(sqrt(gx * gx + gz * gz)))
	match kind:
		"boulder":  # E1: talus / boulder-field stones, steep ok
			return slope < 46.0 and h < 44.0
		"erratic":  # E1: glacial boulders stranded on gentle ground
			return slope < 16.0 and h < 26.0
		"reed":     # E1: shore reeds need wet feet, gentle slope
			return slope < 14.0 and h < 8.0
		"deadwood": # E1: fallen logs on forest floor
			return slope < 24.0 and h < 28.0
		"mushroom": # E1: moist shaded floor
			_ensure()
			return slope < 20.0 and h < 24.0 \
				and _n_moist.get_noise_2d(x, z) > 0.05
		"hoodoo":   # E1: dry terrace pillars
			return slope < 30.0 and h > 7.0 and h < 34.0
		"arch":     # E1: cliff-country arches
			return slope < 38.0 and h > 9.0
		"burrow":   # E1: animal burrow mouths in soft banks
			return slope > 8.0 and slope < 34.0 and h < 20.0
		"mound":    # E1: ant/termite mounds on dry grass
			return slope < 18.0 and h < 22.0
		"tree":
			return slope < 21.0 and h < 30.0 and river_distance(x, z) > 8.0
		"rock":
			return slope < 54.0
		"grass":
			return slope < 29.0
		"flower":
			_ensure()
			return slope < 17.5 and h < 24.0 \
				and _n_moist.get_noise_2d(x, z) > -0.24
		"bush":
			return slope < 27.0 and h < 32.0
		"pebble":
			return slope < 42.0 and h < 46.0
		"twig":
			return slope < 30.0 and h < 34.0
		"clump":
			return slope < 27.0 and h < 30.0
	return slope < 30.0


## Movement speed multiplier for walking in move_dir (XZ) at (x, z):
## uphill slows, downhill slightly speeds, beyond MAX_WALK_SLOPE the
## caller should block/slide (see integration spec).
static func slope_speed_factor(x: float, z: float, move_dir: Vector2) -> float:
	var e := 1.6
	var ahead := height(x + move_dir.x * e, z + move_dir.y * e)
	var grade := (ahead - height(x, z)) / e
	if grade > 0.0:
		return clampf(1.0 - grade * 0.85, 0.35, 1.0)
	return clampf(1.0 - grade * 0.25, 1.0, 1.18)


# -------------------------------------------------------------- material --

const TERRAIN_SHADER := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D grass_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mud_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_n : repeat_enable, filter_linear_mipmap;
uniform sampler2D rock_n : repeat_enable, filter_linear_mipmap;
uniform sampler2D dirt_n : repeat_enable, filter_linear_mipmap;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;      // rain-soaked ground
uniform float snowline_y = 30.0;                          // seasonal snowline
uniform vec3 season_tint : source_color = vec3(1.0);      // grass season tint
uniform float strata_strength : hint_range(0.0, 1.0) = 0.62;
uniform float cliff_displacement = 0.32;  // Reel A: vertex displacement, cliffs
uniform float moss_splat_strength = 0.85;  // Reel A: texture splatting, moss on stone
varying vec3 wp;
varying vec3 wn;
varying vec4 vcol;   // r=AO/gully shade, g=dirt, b=moisture, a=sand
varying vec2 vcol2;  // x=mud, y=gravel (UV2 channel)
float thash(vec2 p) {
	// Integer-style hash: fract(sin(dot())) loses precision at large
	// world coords and breaks into axis-aligned grid patches (B2).
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float tnoise(vec2 p) {
	p = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * p;  // break axis grid alignment
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(thash(i), thash(i + vec2(1, 0)), f.x),
		mix(thash(i + vec2(0, 1)), thash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// Reel A displacement cliffs: world-noise height displacement along
	// the normal, masked to steep faces only (flat ground/collision
	// untouched; world-space noise keeps chunk seams continuous).
	float cliff_mask = smoothstep(0.18, 0.45, 1.0 - clamp(wn.y, 0.0, 1.0));
	float disp_h = tnoise(wp.xz * 0.35) * 0.65
		+ tnoise(wp.xz * 1.15 + 7.3) * 0.35;
	VERTEX += NORMAL * (disp_h - 0.5) * 2.0 * cliff_displacement * cliff_mask;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vcol = COLOR;
	vcol2 = UV2;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}
void fragment() {
	float slope = 1.0 - clamp(wn.y, 0.0, 1.0);
	// Noise-broken blend edges: no straight colour-field boundaries.
	float edge_n = (tnoise(wp.xz * 0.21) - 0.5) * 0.42
		+ (tnoise(wp.xz * 0.83) - 0.5) * 0.18;
	float dirt_w = clamp(vcol.g + edge_n * 0.7, 0.0, 1.0);
	float sand_w = clamp(vcol.a + edge_n, 0.0, 1.0);
	float mud_w = clamp(vcol2.x + edge_n * 0.8, 0.0, 1.0);
	float gravel_w = clamp(vcol2.y + edge_n * 0.8, 0.0, 1.0);
	// Grass: two scales + moisture tint + dry/worn patch breakup.
	vec3 grass = mix(texture(grass_tex, wp.xz * 0.135).rgb,
		texture(grass_tex, wp.xz * 0.034 + 0.37).rgb, 0.45);
	grass *= mix(vec3(1.02, 0.94, 0.66), vec3(0.84, 1.16, 0.86), vcol.b);
	float patch = tnoise(wp.xz * 0.055 + 4.7);
	float patch2 = tnoise(wp.xz * 0.16 - 2.3);
	grass = mix(grass, grass * vec3(1.18, 1.08, 0.62),
		smoothstep(0.58, 0.85, patch) * (1.0 - vcol.b) * 0.8);  // dry meadow
	grass = mix(grass, grass * vec3(0.72, 0.88, 0.66),
		smoothstep(0.55, 0.85, patch2) * vcol.b * 0.55);        // lush hollow
	grass = mix(grass, vec3(dot(grass, vec3(0.333))), 0.14) * 0.94;
	grass *= season_tint;
	// Slope aspect: north faces (-Z normal) deeper/moister green,
	// south faces dry straw; flat ground untouched. Mirrors the
	// vegetation placement bias in slope_aspect.gd (gz = -wn.z/wn.y).
	float aspect_gz = -wn.z / max(wn.y, 0.30);
	float aspect_lush = sign(aspect_gz)
		* smoothstep(0.04, 0.30, abs(aspect_gz));
	grass *= mix(vec3(1.0), vec3(0.86, 1.10, 0.88),
			clamp(aspect_lush, 0.0, 1.0))
		* mix(vec3(1.0), vec3(1.18, 1.03, 0.70),
			clamp(-aspect_lush, 0.0, 1.0));
	// E1 alpine grass: meadow greens out to straw/olive with altitude.
	grass = mix(grass, grass * vec3(1.22, 1.05, 0.58),
		smoothstep(17.0, 29.0, wp.y) * 0.75);
	// E1 leaf litter: brown carpet patches on moist forest floor.
	float litter = smoothstep(0.58, 0.82, tnoise(wp.xz * 0.30 + 41.3))
		* smoothstep(0.45, 0.75, vcol.b) * (1.0 - smoothstep(20.0, 27.0, wp.y));
	grass = mix(grass, vec3(0.34, 0.24, 0.13), litter * 0.55);
	// E1 old burn scar: charcoal-black patches, rare and dry.
	float char_patch = pow(smoothstep(0.86, 0.985,
		tnoise(wp.xz * 0.045 + 91.7)), 2.0) * (1.0 - vcol.b);
	grass = mix(grass, vec3(0.05, 0.045, 0.04), char_patch * 0.9);
	// Rock: triplanar so cliffs don't stretch.
	vec3 bw = pow(abs(wn), vec3(4.0));
	bw /= (bw.x + bw.y + bw.z);
	vec3 rock = texture(rock_tex, wp.zy * 0.16).rgb * bw.x
		+ texture(rock_tex, wp.xz * 0.16).rgb * bw.y
		+ texture(rock_tex, wp.xy * 0.16).rgb * bw.z;
	rock *= vec3(0.74, 0.72, 0.70);
	// Reel A displacement height detail: rock albedo luminance as a
	// height field — crevices darken, raised faces catch light.
	float rock_height = dot(rock, vec3(0.333));
	rock *= mix(0.82, 1.16, smoothstep(0.10, 0.55, rock_height));
	// Erosion gully streaks running down steep faces.
	float streak = tnoise(vec2(wp.x * 0.52 + wp.z * 0.31, wp.y * 0.06));
	float gully = smoothstep(0.60, 0.92, streak)
		* smoothstep(0.10, 0.30, slope);
	rock *= 1.0 - gully * 0.25;
	// E1 strata bands: sedimentary layers wrap the cliffs, warped by
	// noise so they dip/fold instead of ruling straight lines; hard
	// bands stand pale, soft bands weather dark and warm.
	float strata_phase = wp.y * 0.92 + tnoise(wp.xz * 0.07) * 2.6
		+ tnoise(wp.xz * 0.23) * 0.7;
	float strata = sin(strata_phase);
	float hard_band = smoothstep(0.15, 0.85, strata);
	rock *= mix(1.0, mix(0.86, 1.09, hard_band), strata_strength
		* smoothstep(0.08, 0.28, slope));
	rock = mix(rock, rock * vec3(1.10, 0.94, 0.80),
		(1.0 - hard_band) * 0.24 * strata_strength);
	// E1 lichen colonies: orange/grey-green crust patches on rock.
	float lich = smoothstep(0.66, 0.85, tnoise(wp.xz * 0.85 + 13.1)
		* 0.6 + tnoise(vec2(wp.x + wp.y, wp.z - wp.y) * 0.5) * 0.4);
	rock = mix(rock, vec3(0.72, 0.42, 0.20), lich * 0.38
		* smoothstep(0.10, 0.35, slope));
	float lich2 = smoothstep(0.70, 0.88, tnoise(wp.xz * 1.15 - 7.3));
	rock = mix(rock, vec3(0.55, 0.62, 0.48), lich2 * 0.30
		* smoothstep(0.10, 0.35, slope));
	// E1 fresh rockfall scars: pale unweathered patches on steep faces.
	float scar = smoothstep(0.72, 0.90, tnoise(wp.xz * 0.16 + 29.7))
		* smoothstep(0.32, 0.55, slope);
	rock = mix(rock, rock * 1.22 + vec3(0.03), scar * 0.35);
	// E1 frost shattering: pale dusty rubble tint high on the mountain.
	rock = mix(rock, vec3(0.62, 0.64, 0.68),
		smoothstep(24.0, 36.0, wp.y) * 0.35);
	// Sand with wind ripples (albedo stripes + normal perturbation).
	float ripple = sin((wp.x * 0.9 + wp.z * 2.6)
		+ tnoise(wp.xz * 0.14) * 9.0) * 0.5 + 0.5;
	vec3 sand = texture(sand_tex, wp.xz * 0.16).rgb * vec3(1.02, 0.97, 0.84);
	sand *= 0.955 + ripple * 0.07;
	vec3 dirt = mix(texture(dirt_tex, wp.xz * 0.15).rgb,
		texture(dirt_tex, wp.xz * 0.045 + 0.61).rgb, 0.4);
	vec3 gravel = texture(gravel_tex, wp.xz * 0.22).rgb;
	vec3 mud = texture(mud_tex, wp.xz * 0.13).rgb;
	// E1 dried-mud cracks: polygonal crack lines on dry dirt/mud.
	float crack_n = abs(tnoise(wp.xz * 1.35) - 0.5);
	float cracks = smoothstep(0.045, 0.008, crack_n)
		* max(dirt_w, mud_w) * (1.0 - vcol.b) * (1.0 - wetness);
	dirt *= 1.0 - cracks * 0.45;
	mud *= 1.0 - cracks * 0.35;
	// E1 salt efflorescence: white mineral crust on dry sand flats.
	float salt = smoothstep(0.76, 0.92, tnoise(wp.xz * 0.42 - 17.9))
		* (1.0 - vcol.b);
	sand = mix(sand, vec3(0.88, 0.87, 0.82), salt * 0.32);
	// E1 badland rill striping on dry dirt slopes.
	float rill_stripe = 0.5 + 0.5 * sin(wp.x * 2.3 + wp.z * 0.8
		+ tnoise(wp.xz * 0.2) * 6.0);
	dirt *= 1.0 - smoothstep(0.65, 0.95, rill_stripe) * (1.0 - vcol.b)
		* smoothstep(0.06, 0.25, slope) * 0.22;
	// E1 scree sorting: coarse pale stones speckling gravel slopes.
	float scree_spk = smoothstep(0.62, 0.9, tnoise(wp.xz * 2.6 + 3.7));
	gravel = mix(gravel, gravel * 1.25 + vec3(0.03),
		scree_spk * smoothstep(0.08, 0.3, slope) * 0.6);
	float rock_w = smoothstep(0.16, 0.40, slope);
	rock_w = max(rock_w, smoothstep(24.0, 36.0, wp.y) * 0.55
		* smoothstep(0.05, 0.22, slope));
	rock_w = max(rock_w, gully * 0.35);
	// Blend stack (mirrors Terrain.surface_at classification order).
	vec3 col = mix(grass, dirt, dirt_w * 0.92);
	col = mix(col, gravel, gravel_w * 0.9);
	col = mix(col, sand, sand_w);
	col = mix(col, mud, mud_w * 0.95);
	col = mix(col, rock, rock_w);
	// Reel A texture splatting: moss splat layer over stone. Weight =
	// moisture x north-facing x ledge slope band x rock weight, broken
	// up by two noise scales so it creeps in patches, not a wash.
	// Strongest low (riverbanks/falls), fades with altitude, rain-fed.
	float moss_break = tnoise(wp.xz * 0.85 + 3.1) * 0.6
		+ tnoise(wp.xz * 2.7 - 5.2) * 0.4;
	float moss_splat = smoothstep(0.42, 0.72, moss_break)
		* smoothstep(0.35, 0.70, vcol.b + wetness * 0.35)
		* mix(0.45, 1.0, smoothstep(0.10, -0.45, wn.z))
		* smoothstep(0.03, 0.16, slope)
		* (1.0 - smoothstep(0.55, 0.82, slope))
		* max(rock_w, gravel_w * 0.7)
		* (1.0 - smoothstep(18.0, 30.0, wp.y));
	vec3 moss_col = texture(grass_tex, wp.xz * 0.55).rgb
		* mix(vec3(0.30, 0.58, 0.26), vec3(0.55, 0.78, 0.34), moss_break);
	col = mix(col, moss_col, clamp(moss_splat, 0.0, 0.92)
		* moss_splat_strength);
	// E1 mesa caprock: warm hard cap on flat high plateaus.
	float caprock = smoothstep(25.0, 31.0, wp.y)
		* smoothstep(0.16, 0.05, slope);
	col = mix(col, vec3(0.55, 0.42, 0.30), caprock * 0.45);
	// E1 meltwater streaks: dark wet runnels below the snowline.
	float melt = smoothstep(0.58, 0.9, streak)
		* smoothstep(snowline_y - 11.0, snowline_y - 3.0, wp.y)
		* (1.0 - smoothstep(snowline_y + 1.0, snowline_y + 5.0, wp.y))
		* smoothstep(0.08, 0.3, slope);
	col *= 1.0 - melt * 0.30;
	// Snow: seasonal snowline uniform, jittered line, sparkle.
	float snow_w = smoothstep(snowline_y, snowline_y + 11.0,
		wp.y + (vcol.b - 0.5) * 9.0 + edge_n * 3.0)
		* smoothstep(0.52, 0.26, slope);
	vec3 snow = vec3(0.86, 0.90, 0.96)
		* (0.94 + tnoise(wp.xz * 1.7) * 0.10);
	// E1 sastrugi: wind-carved snow ripples aligned to prevailing wind.
	float sast = 0.5 + 0.5 * sin((wp.x * 0.63 - wp.z * 0.78) * 2.4
		+ tnoise(wp.xz * 0.35) * 5.0);
	snow *= 0.93 + sast * 0.10;
	// E1 crevasse shadow lines + wind-scoured blue ice patches.
	float crev_line = smoothstep(0.035, 0.0,
		abs(tnoise(vec2(wp.x * 0.14 - wp.z * 0.32, wp.z * 0.14 + wp.x * 0.32)) - 0.5));
	snow = mix(snow, vec3(0.35, 0.52, 0.72), crev_line * 0.65);
	float scour = smoothstep(0.62, 0.88, tnoise(wp.xz * 0.18 - 23.1))
		* smoothstep(0.10, 0.35, slope);
	snow = mix(snow, vec3(0.62, 0.74, 0.86), scour * 0.5);
	col = mix(col, snow, snow_w);
	// E1 rain wetness: soaked ground darkens, flat ground sheens.
	col *= 1.0 - wetness * 0.30 * (1.0 - snow_w * 0.6);
	// Valley-floor / crevice / gully darkening baked in vertex red.
	col *= 0.78 + 0.22 * vcol.r;
	ALBEDO = col;
	// Wet mud is glossy, sand/dirt matte, snow soft-sheen.
	ROUGHNESS = mix(0.96, 0.38, mud_w * (1.0 - rock_w));
	ROUGHNESS = mix(ROUGHNESS, 0.99, moss_splat);  // moss is matte
	ROUGHNESS = mix(ROUGHNESS, 0.72, snow_w);
	ROUGHNESS *= 1.0 - wetness * 0.45;
	ROUGHNESS = max(ROUGHNESS, 0.45);
	SPECULAR = mix(0.10, 0.34, mud_w * (1.0 - rock_w));
	SPECULAR = max(SPECULAR, wetness * smoothstep(0.94, 0.995, wn.y) * 0.22);
	// Normal detail: two grass scales, dirt in ruts/paths, rock on
	// cliffs, ripple ridges on sand. Stronger than round 3 (flat look).
	vec3 n_grass = mix(texture(grass_n, wp.xz * 0.135).rgb,
		texture(grass_n, wp.xz * 0.42 + 0.23).rgb, 0.45);
	vec3 nmap = mix(n_grass, texture(dirt_n, wp.xz * 0.15).rgb,
		max(dirt_w, mud_w * 0.6));
	// Reel A: triplanar rock normal (was xz-only, stretched on cliffs).
	vec3 n_rock = texture(rock_n, wp.zy * 0.16).rgb * bw.x
		+ texture(rock_n, wp.xz * 0.16).rgb * bw.y
		+ texture(rock_n, wp.xy * 0.16).rgb * bw.z;
	nmap = mix(nmap, n_rock, max(rock_w, gravel_w * 0.7));
	vec3 n_sand = normalize(vec3((ripple - 0.5) * 0.55, 0.35, 0.85));
	nmap = mix(nmap, n_sand * 0.5 + 0.5, sand_w * 0.75);
	NORMAL_MAP = nmap;
	NORMAL_MAP_DEPTH = mix(0.30, 0.60, rock_w) * (1.0 - snow_w * 0.8)  // priority fix: deep normals = shadow-acne grid
		* (1.0 - mud_w * 0.45) * (1.0 - moss_splat * 0.55);
}
"""

const RIVER_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_disabled,
	diffuse_burley, specular_schlick_ggx;
uniform vec4 shallow_color : source_color = vec4(0.18, 0.46, 0.50, 0.80);
uniform vec4 deep_color : source_color = vec4(0.04, 0.20, 0.34, 0.94);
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
	// UV.x across the channel, UV.y downstream in metres.
	vec2 p = vec2(wuv.x * 3.0, wuv.y * 0.14);
	float n1 = vnoise(p + vec2(0.0, -TIME * 0.55));
	float n2 = vnoise(p * 2.4 + vec2(0.3, -TIME * 0.9));
	float n = n1 * 0.62 + n2 * 0.38;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	vec4 col = mix(deep_color, shallow_color,
		clamp(n * 0.8 + fres * 0.55, 0.0, 1.0));
	float edge = smoothstep(0.34, 0.5, abs(wuv.x - 0.5));
	float foam = edge * smoothstep(0.42, 0.78,
		n + 0.16 * sin(TIME * 1.7 + wuv.y * 0.8)) * 0.6;
	col.rgb = mix(col.rgb, vec3(0.94, 0.97, 0.97), foam);
	ALBEDO = col.rgb;
	ALPHA = clamp(col.a + foam * 0.5, 0.0, 1.0);
	ROUGHNESS = mix(0.08, 0.30, n);
	SPECULAR = 0.65;
	NORMAL_MAP = vec3(n1 - 0.5, n2 - 0.5, 1.0) * 0.35 + vec3(0.0, 0.0, 0.65);
}
"""


# Existing project textures (assets/textures/*.jpg via world_visuals),
# re-uploaded with mipmaps (the .import files have mipmaps off, which
# would shimmer badly on distant terrain).
static func _mip_texture(kind: String) -> Texture2D:
	if _tex_cache.has(kind):
		return _tex_cache[kind]
	var src: Texture2D = WV.texture(kind)
	var img := src.get_image()
	if img:
		img = img.duplicate()
		if img.get_format() != Image.FORMAT_RGB8 \
				and img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGB8)
		img.generate_mipmaps()
		var tex := ImageTexture.create_from_image(img)
		_tex_cache[kind] = tex
		return tex
	_tex_cache[kind] = src
	return src


static func _normal_texture(kind: String) -> Texture2D:
	var key := kind + "_n"
	if _tex_cache.has(key):
		return _tex_cache[key]
	var path := "res://assets/textures/" + key + ".png"
	if ResourceLoader.exists(path):
		var loaded: Texture2D = load(path)
		var img := loaded.get_image()
		if img:
			img = img.duplicate()
			img.generate_mipmaps()
			var tex := ImageTexture.create_from_image(img)
			_tex_cache[key] = tex
			return tex
	# Procedural kinds (gravel/mud) have no shipped normal map: derive
	# one from the albedo the same way world_visuals does.
	if kind == "gravel" or kind == "mud":
		var alb: Texture2D = WV.texture(kind)
		var aimg := alb.get_image()
		if aimg:
			var ntex: Texture2D = WV._normal_texture(kind,
				aimg.duplicate(), 1.0)
			_tex_cache[key] = ntex
			return ntex
	# Fallback: flat normal.
	var flat := Image.create(4, 4, false, Image.FORMAT_RGB8)
	flat.fill(Color(0.5, 0.5, 1.0))
	var tex2 := ImageTexture.create_from_image(flat)
	_tex_cache[key] = tex2
	return tex2


## The ONE shared terrain material (height/slope/moisture blending of
## grass/rock/sand/dirt/snow with normal detail). Every chunk uses it.
static func material() -> ShaderMaterial:
	if _material:
		return _material
	var sh := Shader.new()
	sh.code = TERRAIN_SHADER
	_material = ShaderMaterial.new()
	_material.shader = sh
	_material.set_shader_parameter("grass_tex", _mip_texture("grass"))
	_material.set_shader_parameter("rock_tex", _mip_texture("rock"))
	_material.set_shader_parameter("sand_tex", _mip_texture("sand"))
	_material.set_shader_parameter("dirt_tex", _mip_texture("dirt"))
	_material.set_shader_parameter("gravel_tex", _mip_texture("gravel"))
	_material.set_shader_parameter("mud_tex", _mip_texture("mud"))
	_material.set_shader_parameter("grass_n", _normal_texture("grass"))
	_material.set_shader_parameter("rock_n", _normal_texture("rock"))
	_material.set_shader_parameter("dirt_n", _normal_texture("dirt"))
	_material.set_shader_parameter("strata_strength", 0.62)
	_material.set_shader_parameter("cliff_displacement", 0.32)
	_material.set_shader_parameter("moss_splat_strength", 0.85)
	return _material


## E1 seasonal/weather hooks for the weather lane: rain-soaked ground,
## moving snowline and grass season tint on the shared material.
static func set_wetness(v: float) -> void:
	material().set_shader_parameter("wetness", clampf(v, 0.0, 1.0))


static func set_snowline(y: float) -> void:
	material().set_shader_parameter("snowline_y", y)


static func set_season_tint(c: Color) -> void:
	material().set_shader_parameter("season_tint",
		Vector3(c.r, c.g, c.b))


# ------------------------------------------------------------ chunk mesh --

## LOD by Chebyshev chunk distance from the player's chunk:
## ring 0-1 -> 24 cells (1.67 m), ring 2 -> 12, ring 3+ -> 6.
static func lod_for_distance(chunk_dist: int) -> int:
	if chunk_dist <= 1:
		return 0
	if chunk_dist == 2:
		return 1
	return 2


static func lod_cells(lod: int) -> int:
	return [20, 10, 5][clampi(lod, 0, 2)]  # -31% tris + gen samples


## Build one 40 m terrain chunk. Indexed mesh, shared material, skirt
## dropped 7 m around the border to hide LOD T-junction cracks.
## Node origin = chunk corner (coord * 40); vertices are local.
## Meta: "coord", "lod", "triangles".
static func build_chunk(coord: Vector2i, lod: int) -> MeshInstance3D:
	_ensure()
	var cells := lod_cells(lod)
	var step := CHUNK_SIZE / float(cells)
	var ox := float(coord.x) * CHUNK_SIZE
	var oz := float(coord.y) * CHUNK_SIZE
	var n := cells + 1
	# Single pass over the centre grid (height + colour weights together),
	# plus a one-vertex ring of cached heights for smooth border normals.
	var heights := PackedFloat32Array()
	heights.resize((n + 2) * (n + 2))
	var colors := PackedColorArray()
	colors.resize(n * n)
	var colors2 := PackedVector2Array()  # mud, gravel (shader UV2)
	colors2.resize(n * n)
	for j in n:
		for i in n:
			var wx := ox + float(i) * step
			var wz := oz + float(j) * step
			var info := _info_cached(wx, wz)
			heights[(j + 1) * (n + 2) + (i + 1)] = info[0]
			# r = AO (low ground + gully channels darker), g = dirt,
			# b = moisture, a = sand; UV2 = (mud, gravel).
			var ao := clampf(0.55 + info[0] * 0.045, 0.45, 1.0)
			ao *= 1.0 - info[7] * 0.45
			ao *= 1.0 - info[9] * 0.22 - info[12] * 0.12  # bog/litter
			ao *= 1.0 + info[13] * 0.18 + info[8] * 0.06  # chute/talus
			colors[j * n + i] = Color(ao, info[2], info[3], info[1])
			colors2[j * n + i] = Vector2(info[4], info[5])
	for i in n + 2:
		heights[i] = height_cached(ox + float(i - 1) * step, oz - step)
		heights[(n + 1) * (n + 2) + i] = height_cached(
			ox + float(i - 1) * step, oz + float(n) * step)
	for j in range(1, n + 1):
		heights[j * (n + 2)] = height_cached(ox - step,
			oz + float(j - 1) * step)
		heights[j * (n + 2) + n + 1] = height_cached(ox + float(n) * step,
			oz + float(j - 1) * step)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(n * n)
	normals.resize(n * n)
	uvs.resize(n * n)
	for j in n:
		for i in n:
			var idx := j * n + i
			var h: float = heights[(j + 1) * (n + 2) + (i + 1)]
			verts[idx] = Vector3(float(i) * step, h, float(j) * step)
			var dx: float = heights[(j + 1) * (n + 2) + (i + 2)] \
				- heights[(j + 1) * (n + 2) + i]
			var dz: float = heights[(j + 2) * (n + 2) + (i + 1)] \
				- heights[j * (n + 2) + (i + 1)]
			normals[idx] = Vector3(-dx, 2.0 * step, -dz).normalized()
			uvs[idx] = Vector2(ox + float(i) * step,
				oz + float(j) * step) * 0.135
	var indices := PackedInt32Array()
	indices.resize(cells * cells * 6)
	var k := 0
	for j in cells:
		for i in cells:
			var a := j * n + i
			var b := a + 1
			var c := a + n
			var d := c + 1
			indices[k] = a; indices[k + 1] = b; indices[k + 2] = c
			indices[k + 3] = b; indices[k + 4] = d; indices[k + 5] = c
			k += 6
	# Skirt: duplicate border ring dropped down, outward normals.
	var border: Array = []
	for i in n:
		border.append(i)
	for j in range(1, n):
		border.append(j * n + (n - 1))
	for i in range(n - 2, -1, -1):
		border.append((n - 1) * n + i)
	for j in range(n - 2, 0, -1):
		border.append(j * n)
	var skirt_start := verts.size()
	for bi in border.size():
		var src_idx: int = border[bi]
		var v := verts[src_idx]
		var out := Vector3(v.x - CHUNK_SIZE * 0.5, 0.0,
			v.z - CHUNK_SIZE * 0.5).normalized()
		# Bottom ring inset 0.4 m toward the chunk centre: neighbour
		# skirts used to be exactly coplanar vertical walls along every
		# chunk seam = grid-line z-fighting (B2). Slanted skirts only
		# meet at the top edge line.
		verts.append(Vector3(v.x, v.y - 7.0, v.z) - out * 0.4)
		normals.append(out)
		colors.append(Color(0.4, 0.0, 0.3, 0.0))
		colors2.append(Vector2.ZERO)
		uvs.append(uvs[src_idx])
	for bi in border.size():
		var a: int = border[bi]
		var b: int = border[(bi + 1) % border.size()]
		var a2 := skirt_start + bi
		var b2 := skirt_start + (bi + 1) % border.size()
		indices.append_array(PackedInt32Array([a, b, a2, b, b2, a2]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = colors2
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material())
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(ox, 0.0, oz)
	mi.set_meta("coord", coord)
	mi.set_meta("lod", lod)
	mi.set_meta("triangles", int(indices.size() / 3.0))
	return mi


## Optional physics collision for the player's chunk ring only.
## (main.gd movement is analytic and does not need this; provided for
## projectiles/ragdolls or a future CharacterBody3D migration.)
static func build_chunk_collision(coord: Vector2i) -> StaticBody3D:
	var cells := 24
	var step := CHUNK_SIZE / float(cells)
	var ox := float(coord.x) * CHUNK_SIZE
	var oz := float(coord.y) * CHUNK_SIZE
	var data := PackedFloat32Array()
	data.resize((cells + 1) * (cells + 1))
	for j in cells + 1:
		for i in cells + 1:
			data[j * (cells + 1) + i] = height(ox + float(i) * step,
				oz + float(j) * step)
	var shape := HeightMapShape3D.new()
	shape.map_width = cells + 1
	shape.map_depth = cells + 1
	shape.map_data = data
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.scale = Vector3(step, 1.0, step)
	var body := StaticBody3D.new()
	body.position = Vector3(ox + CHUNK_SIZE * 0.5, 0.0, oz + CHUNK_SIZE * 0.5)
	body.add_child(cs)
	return body


## Slope-aware scatter placement for one chunk, replacing the y=0
## placement in main.gd._generate_chunk(). Returns world positions
## (y = terrain height) per kind; counts match the old flat chunk
## (trees 12-20, rocks 3-7, tufts 130, flowers 18) after slope rules,
## so density drops naturally on cliffs/mountains instead of floating.
static func chunk_scatter_points(coord: Vector2i,
		rng: RandomNumberGenerator) -> Dictionary:
	_ensure()
	var centre := Vector2((coord.x + 0.5) * CHUNK_SIZE,
		(coord.y + 0.5) * CHUNK_SIZE)
	var out := {"trees": [], "rocks": [], "tufts": [], "flowers": [],
		"bushes": [], "pebbles": [], "twigs": [], "clumps": [],
		"boulders": [], "reeds": [], "deadwood": [], "mushrooms": []}
	var plan := [["trees", "tree", rng.randi_range(11, 16), 18.0],
		["rocks", "rock", rng.randi_range(4, 7), 18.0],
		["tufts", "grass", 80, 19.5],
		["flowers", "flower", 12, 19.0],  # bushes dropped: main never used them
		["pebbles", "pebble", 70, 19.5],
		["twigs", "twig", 22, 19.0],
		["clumps", "clump", 110, 19.5],
		["boulders", "boulder", 5, 19.0], ["reeds", "reed", 14, 19.5],
		["deadwood", "deadwood", 4, 19.0],
		["mushrooms", "mushroom", 8, 19.0]]
	for entry in plan:
		var placed := 0
		var attempts := 0
		while placed < entry[2] and attempts < entry[2] * 3:
			attempts += 1
			var px := centre.x + rng.randf_range(-entry[3], entry[3])
			var pz := centre.y + rng.randf_range(-entry[3], entry[3])
			if not scatter_ok(px, pz, entry[1]):
				continue
			# Slope aspect: vegetation thins on sun-baked south
			# faces, full density on shaded north faces (rejection
			# also shifts placement northward inside mixed chunks).
			# Rocks/boulders/reeds/deadwood are not aspect-driven.
			var aspect_strength: float = {"tree": 0.65, "grass": 1.0,
				"flower": 1.0, "bush": 0.85, "clump": 1.0,
				"mushroom": 1.0}.get(entry[1], 0.0)
			if aspect_strength > 0.0 and rng.randf() > SA.keep_probability(
					aspect_lushness_at(px, pz), aspect_strength):
				continue
			if entry[0] == "reeds":
				var wl := water_level_at(px, pz)
				var hh := height(px, pz)
				if wl < -9000.0 or hh > wl + 0.55 or hh < wl - 0.4:
					continue
			if entry[0] == "boulders" and height(px, pz) < 9.0 \
					and rng.randf() > 0.18:
				continue  # mostly upland; rare glacial erratic below
			out[entry[0]].append(Vector3(px, height(px, pz), pz))
			placed += 1
	return out


# ------------------------------------------------------- ground detail --
# Pebbles / twigs / grass clumps: the near-ground layer that stops the
# surface reading as a smooth painted sheet. Two MultiMesh draw calls
# per chunk (stones, vegetation), LOD-budgeted: full at LOD0 (player
# ring), half at LOD1, none at LOD2. Coordinator: add the returned
# node under the chunk root in _generate_chunk() and rebuild it with
# the terrain mesh on LOD refresh (see surface_fx integration notes).

static var _detail_meshes: Dictionary = {}


static func _detail_mesh(kind: String) -> Mesh:
	if _detail_meshes.has(kind):
		return _detail_meshes[kind]
	var mesh: Mesh
	if kind == "stone":
		# Angular pebble: squashed low-poly sphere, vertex-colour tinted.
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 0.62
		sm.radial_segments = 7
		sm.rings = 4
		var m := StandardMaterial3D.new()
		m.albedo_texture = _mip_texture("gravel")
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.97
		m.metallic_specular = 0.14
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		sm.material = m
		mesh = sm
	else:
		# Crossed tapered quads (grass clump / dry twig stalk by tint),
		# UV.y 0=root..1=tip for WV's wind grass shader.
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 3:
			var ang := float(k) * PI / 3.0
			var dir := Vector3(cos(ang), 0, sin(ang))
			var w := 0.20
			var h := 0.34
			var corners := [dir * -w, dir * w,
				dir * w * 0.5 + Vector3(0, h, 0),
				dir * -w * 0.5 + Vector3(0, h, 0)]
			var uvs := [Vector2(0, 0), Vector2(1, 0),
				Vector2(1, 1), Vector2(0, 1)]
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_uv(uvs[idx])
				st.set_normal(Vector3.UP)
				st.add_vertex(corners[idx])
		mesh = st.commit()
		mesh.surface_set_material(0, WV.grass_material())
	_detail_meshes[kind] = mesh
	return mesh


static func _detail_multimesh(mesh: Mesh, transforms: Array,
		colors: Array) -> MultiMeshInstance3D:
	if transforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 105.0
	mmi.visibility_range_end_margin = 12.0
	return mmi


## Build the ground-detail layer for one chunk. Deterministic per
## coord. Returns a Node3D positioned at the chunk centre (instances
## are local), or an empty Node3D at LOD2. Placement follows the
## surface classification: pebbles favour gravel/dirt/sand/road
## shoulders, clumps favour grass, twigs near trees/dirt.
static func build_ground_detail(coord: Vector2i, lod: int) -> Node3D:
	_ensure()
	var root := Node3D.new()
	root.name = "GroundDetail"
	var centre := Vector3((coord.x + 0.5) * CHUNK_SIZE, 0.0,
		(coord.y + 0.5) * CHUNK_SIZE)
	root.position = centre
	if lod >= 2:
		return root
	var scale_n := 1.0 if lod == 0 else 0.45
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(coord) * 1103515245 % 2147483647 + 977
	var stone_xf: Array = []
	var stone_col: Array = []
	var veg_xf: Array = []
	var veg_col: Array = []
	# Pre-sample an 11x11 surface grid over the chunk (121 weighted
	# samples) and reuse it for every placement attempt: per-attempt
	# _height_info() cost ~15 ms/chunk, the grid brings it under ~7.
	var grid: Array = []
	for gz_i in 11:
		for gx_i in 11:
			grid.append(_height_info(centre.x - 20.0 + float(gx_i) * 4.0,
				centre.z - 20.0 + float(gz_i) * 4.0))
	var targets := {"pebble": int(62.0 * scale_n),
		"clump": int(98.0 * scale_n), "twig": int(20.0 * scale_n)}
	for kind in targets:
		var placed := 0
		var attempts := 0
		while placed < targets[kind] and attempts < targets[kind] * 3:
			attempts += 1
			var px := centre.x + rng.randf_range(-19.5, 19.5)
			var pz := centre.z + rng.randf_range(-19.5, 19.5)
			if road_distance(px, pz) < 3.2:
				continue
			var cell_x := clampi(int((px - centre.x + 20.0) / 4.0), 0, 10)
			var cell_z := clampi(int((pz - centre.z + 20.0) / 4.0), 0, 10)
			var info: Array = grid[cell_z * 11 + cell_x]
			if info[0] > 34.0:
				continue
			# Slope from grid neighbours (4 m spacing).
			var hx: float = grid[cell_z * 11 + mini(cell_x + 1, 10)][0] \
				- grid[cell_z * 11 + maxi(cell_x - 1, 0)][0]
			var hz: float = grid[mini(cell_z + 1, 10) * 11 + cell_x][0] \
				- grid[maxi(cell_z - 1, 0) * 11 + cell_x][0]
			var slope_lim := 1.9 if kind == "pebble" else 1.05  # tan(deg)*8m
			if sqrt(hx * hx + hz * hz) > slope_lim * 4.0:
				continue
			# Lean classification from weights (surface_at() would
			# re-sample normals/distances ~1k times per chunk).
			var surf := "grass"
			if info[4] > 0.42:
				surf = "mud"
			elif info[1] > 0.45:
				surf = "sand"
			elif info[2] > 0.45:
				surf = "dirt"
			elif info[5] > 0.5:
				surf = "gravel"
			elif info[0] > 31.0:
				surf = "snow"
			# Biome affinity (rejection): pebbles off lush grass,
			# clumps off sand/rock/mud, twigs anywhere dry-ish.
			var keep := 1.0
			# Slope aspect from the grid gradient (hz spans 8 m):
			# clumps thin out on dry south faces; dry twig stalks do
			# the opposite and favour them. Pebbles are neutral.
			var lush := SA.lushness_from_gz(hz / 8.0)
			if kind == "pebble":
				keep = 1.0 if surf in ["gravel", "dirt", "sand", "rock"] \
					else 0.30
			elif kind == "clump":
				keep = (1.0 if surf == "grass" else \
					(0.35 if surf == "dirt" else 0.05)) \
					* SA.keep_probability(lush)
			elif surf == "mud" or surf == "water":
				keep = 0.0
			else:  # twig: dry stalks favour sun-baked south faces
				keep = 1.0 - 0.45 * maxf(lush, 0.0)
			if rng.randf() > keep:
				continue
			var py := height(px, pz)
			var wl := water_level_at(px, pz)
			if wl > -9000.0 and wl - py > 0.05:
				continue
			var local := Vector3(px, py, pz) - centre
			if kind == "pebble":
				var sc := rng.randf_range(0.10, 0.42)
				if rng.randf() < 0.08:
					sc *= 2.1  # occasional chunky stone
				var basis := Basis(Vector3.UP, rng.randf() * TAU) \
					.scaled(Vector3(sc * rng.randf_range(0.8, 1.5),
						sc * rng.randf_range(0.45, 0.8),
						sc * rng.randf_range(0.8, 1.3)))
				stone_xf.append(Transform3D(basis,
					local + Vector3(0, sc * 0.16, 0)))
				var g := rng.randf_range(0.95, 1.55)
				stone_col.append(Color(g, g * rng.randf_range(0.94, 1.0),
					g * rng.randf_range(0.85, 0.96)))
			elif kind == "clump":
				var sc2 := rng.randf_range(0.55, 1.15) \
					* SA.scale_factor(lush, 0.28)
				veg_xf.append(Transform3D(
					Basis(Vector3.UP, rng.randf() * TAU).scaled(
						Vector3(sc2, sc2 * rng.randf_range(0.8, 1.4), sc2)),
					local + Vector3(0, -0.02, 0)))
				var dry := clampf(1.0 - float(info[3]), 0.0, 1.0)
				var v := rng.randf_range(1.2, 1.7)
				veg_col.append(SA.tint(Color(
					v * (0.85 + dry * 0.45), v,
					v * (0.85 - dry * 0.25)), lush))
			else:  # twig: thin dry stalk, brown tint, leaning
				var sc3 := rng.randf_range(0.35, 0.8) \
					* SA.scale_factor(-lush, 0.18)
				var basis3 := Basis(Vector3.UP, rng.randf() * TAU) \
					* Basis(Vector3.RIGHT, rng.randf_range(0.5, 1.25))
				veg_xf.append(Transform3D(basis3.scaled(
					Vector3(sc3 * 0.35, sc3, sc3 * 0.35)),
					local + Vector3(0, 0.03, 0)))
				var b := rng.randf_range(0.7, 1.1)
				veg_col.append(Color(2.3 * b, 1.55 * b, 0.85 * b))
			placed += 1
	# E1 boulders + shore reeds (separate RNG stream so the existing
	# pebble/clump layout is unchanged). Boulders favour talus/gravel;
	# reeds stand in the shallows at lake/river/pond edges.
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = rng.seed + 555001
	var boulder_n := int(7.0 * scale_n)
	var placed_b := 0
	var tries_b := 0
	while placed_b < boulder_n and tries_b < boulder_n * 6:
		tries_b += 1
		var px := centre.x + rng2.randf_range(-19.0, 19.0)
		var pz := centre.z + rng2.randf_range(-19.0, 19.0)
		if road_distance(px, pz) < 4.5:
			continue
		var cell_x := clampi(int((px - centre.x + 20.0) / 4.0), 0, 10)
		var cell_z := clampi(int((pz - centre.z + 20.0) / 4.0), 0, 10)
		var info: Array = grid[cell_z * 11 + cell_x]
		var affinity := maxf(info[8], info[5] * 0.7)
		if info[0] > 10.0:
			affinity = maxf(affinity, 0.45)
		if rng2.randf() > affinity:
			continue
		var py := height(px, pz)
		var wl := water_level_at(px, pz)
		if wl > -9000.0 and wl - py > 0.3:
			continue
		var sc := rng2.randf_range(0.55, 1.5)
		var basis := Basis(Vector3.UP, rng2.randf() * TAU) \
			* Basis(Vector3.RIGHT, rng2.randf_range(-0.35, 0.35))
		stone_xf.append(Transform3D(
			basis.scaled(Vector3(sc * rng2.randf_range(0.85, 1.4),
				sc * rng2.randf_range(0.55, 0.95),
				sc * rng2.randf_range(0.85, 1.3))),
			Vector3(px, py, pz) - centre + Vector3(0, sc * 0.18, 0)))
		var g := rng2.randf_range(0.8, 1.25)
		stone_col.append(Color(g, g * 0.97, g * 0.92))
		placed_b += 1
	var reed_n := int(26.0 * scale_n)
	var placed_r := 0
	var tries_r := 0
	while placed_r < reed_n and tries_r < reed_n * 8:
		tries_r += 1
		var px := centre.x + rng2.randf_range(-19.5, 19.5)
		var pz := centre.z + rng2.randf_range(-19.5, 19.5)
		var py := height(px, pz)
		var wl := water_level_at(px, pz)
		if wl < -9000.0 or py > wl + 0.5 or py < wl - 0.45:
			continue
		var sc := rng2.randf_range(0.8, 1.5)
		veg_xf.append(Transform3D(
			Basis(Vector3.UP, rng2.randf() * TAU)
				.scaled(Vector3(sc * 0.45, sc * 2.6, sc * 0.45)),
			Vector3(px, py, pz) - centre + Vector3(0, 0.1, 0)))
		var v := rng2.randf_range(0.9, 1.3)
		veg_col.append(Color(v * 0.75, v * 1.15, v * 0.62))
		placed_r += 1
	var stones := _detail_multimesh(_detail_mesh("stone"), stone_xf, stone_col)
	if stones:
		root.add_child(stones)
	var veg := _detail_multimesh(_detail_mesh("veg"), veg_xf, veg_col)
	if veg:
		root.add_child(veg)
	root.set_meta("instances", stone_xf.size() + veg_xf.size())
	return root


# ------------------------------------------------- water / roads / bridges --

static var _river_material: ShaderMaterial


static func river_material() -> ShaderMaterial:
	if _river_material:
		return _river_material
	var sh := Shader.new()
	sh.code = RIVER_SHADER
	_river_material = ShaderMaterial.new()
	_river_material.shader = sh
	return _river_material


# Resample the river spline (Catmull-Rom through RIVER points) every
# ~7 m: [{pos: Vector2, water_y, half_w, dist_along}].
static func river_samples() -> Array:
	var samples: Array = []
	var dist := 0.0
	var prev := Vector2.ZERO
	for i in RIVER.size() - 1:
		var p0: Vector2 = RIVER[maxi(i - 1, 0)][0]
		var p1: Vector2 = RIVER[i][0]
		var p2: Vector2 = RIVER[i + 1][0]
		var p3: Vector2 = RIVER[mini(i + 2, RIVER.size() - 1)][0]
		var steps := maxi(2, int(p1.distance_to(p2) / 7.0))
		for s in steps:
			var t := float(s) / float(steps)
			var pos := p1 + (p2 - p0) * (0.5 * t) \
				+ (p0 * 2.0 - p1 * 5.0 + p2 * 4.0 - p3) * (0.5 * t * t) \
				+ (p3 - p0 + (p1 - p2) * 3.0) * (0.5 * t * t * t)
			if samples.size() > 0:
				dist += pos.distance_to(prev)
			prev = pos
			samples.append({"pos": pos,
				"water_y": lerpf(RIVER[i][1], RIVER[i + 1][1], t),
				"half_w": lerpf(RIVER[i][2], RIVER[i + 1][2], t),
				"dist": dist})
	var last: Array = RIVER[RIVER.size() - 1]
	samples.append({"pos": last[0], "water_y": last[1],
		"half_w": last[2], "dist": dist + 7.0})
	return samples


## River water ribbon (1 draw call) following the carved channel,
## descending with the spline. Build once; it spans the authored river.
static func build_river(parent: Node) -> MeshInstance3D:
	var samples := river_samples()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in samples.size():
		var s: Dictionary = samples[i]
		var tangent: Vector2
		if i == 0:
			tangent = (samples[1].pos - s.pos).normalized()
		elif i == samples.size() - 1:
			tangent = (s.pos - samples[i - 1].pos).normalized()
		else:
			tangent = (samples[i + 1].pos - samples[i - 1].pos).normalized()
		var side := Vector2(-tangent.y, tangent.x)
		var w: float = s.half_w + 1.6  # tuck edges under the banks
		var left: Vector2 = s.pos - side * w
		var right: Vector2 = s.pos + side * w
		verts.append(Vector3(left.x, s.water_y, left.y))
		verts.append(Vector3(right.x, s.water_y, right.y))
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
		uvs.append(Vector2(0.0, s.dist))
		uvs.append(Vector2(1.0, s.dist))
		if i > 0:
			var a := (i - 1) * 2
			indices.append_array(PackedInt32Array(
				[a, a + 2, a + 1, a + 1, a + 2, a + 3]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, river_material())
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Lake water disc at LAKE_WATER_Y (1 draw call, animated WV water).
static func build_lake(parent: Node) -> MeshInstance3D:
	var segments := 48
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	verts.append(Vector3(LAKE_CENTRE.x, LAKE_WATER_Y, LAKE_CENTRE.y))
	normals.append(Vector3.UP)
	uvs.append(Vector2(0.5, 0.5))
	for i in segments + 1:
		var a := TAU * float(i) / float(segments)
		var r := LAKE_RADIUS * 1.02
		verts.append(Vector3(LAKE_CENTRE.x + cos(a) * r, LAKE_WATER_Y,
			LAKE_CENTRE.y + sin(a) * r))
		normals.append(Vector3.UP)
		uvs.append(Vector2(0.5 + cos(a) * 0.5, 0.5 + sin(a) * 0.5))
		if i > 0:
			indices.append_array(PackedInt32Array([0, i, i + 1]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, WV.water_material())
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


const ROAD_SHADER := """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D dirt_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_n : repeat_enable, filter_linear_mipmap;
varying vec3 wp;
varying vec4 vcol;
varying vec2 ruv;  // x: 0..1 across track, y: metres along track
float rhash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float rnoise(vec2 p) {
	p = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * p;
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(rhash(i), rhash(i + vec2(1, 0)), f.x),
		mix(rhash(i + vec2(0, 1)), rhash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vcol = COLOR;
	ruv = UV;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}
void fragment() {
	vec3 dirt = mix(texture(dirt_tex, wp.xz * 0.17).rgb,
		texture(dirt_tex, wp.xz * 0.05 + 0.37).rgb, 0.45);
	vec3 gravel = texture(gravel_tex, wp.xz * 0.24).rgb;
	// Wheel ruts at |lateral| 0.78 m of a 5.8 m track -> uv.x 0.366/0.634.
	float rut = exp(-pow((abs(ruv.x - 0.5) - 0.134) / 0.052, 2.0));
	float crown = exp(-pow((ruv.x - 0.5) / 0.10, 2.0));
	// Longitudinal drag streaks + patchy wear along the track.
	float streak = rnoise(vec2(ruv.x * 26.0, ruv.y * 0.35));
	float wear = rnoise(vec2(ruv.y * 0.045, ruv.x * 3.0));
	vec3 col = mix(dirt, gravel, clamp(rut * 0.22 + wear * 0.08, 0.0, 0.5));
	col *= 1.0 - rut * 0.34;                    // compacted dark ruts
	col *= 1.0 + crown * 0.05;                  // pale dusty crown
	col *= 0.88 + streak * 0.22;
	col = mix(col, vec3(dot(col, vec3(0.333))), 0.10)
		* vec3(0.94, 0.90, 0.86);
	col *= vcol.rgb;                            // edge fade to grass tint
	ALBEDO = col;
	ROUGHNESS = 0.97;
	SPECULAR = 0.10;
	NORMAL_MAP = texture(dirt_n, wp.xz * 0.17).rgb;
	NORMAL_MAP_DEPTH = 0.5;
}
"""

static var _road_material: ShaderMaterial


static func road_material() -> ShaderMaterial:
	if _road_material:
		return _road_material
	var sh := Shader.new()
	sh.code = ROAD_SHADER
	_road_material = ShaderMaterial.new()
	_road_material.shader = sh
	_road_material.set_shader_parameter("dirt_tex", _mip_texture("dirt"))
	_road_material.set_shader_parameter("gravel_tex", _mip_texture("gravel"))
	_road_material.set_shader_parameter("dirt_n", _normal_texture("dirt"))
	return _road_material


## Dirt road ribbons with a real cross-section: twin wheel ruts at
## |lateral| = 0.78 m, pale crown between, gravel shoulders, edges
## tinted toward grass so the track melts into the terrain dirt blend.
## Vertices sample height() (which already carves the ruts), so the
## ribbon, feet and horse all agree. 1 draw call per road.
## only_index >= 0 builds just ROADS[only_index] (boot streaming:
## one road per deferred step in main.gd); -1 builds all.
static func build_roads(parent: Node, only_index := -1) -> Array:
	_ensure()
	var made: Array = []
	var mat: Material = road_material()
	# Cross-section offsets (m from centreline); dense near the ruts.
	var offsets := [-2.9, -2.05, -1.35, -0.78, -0.38, 0.0,
		0.38, 0.78, 1.35, 2.05, 2.9]
	var across := offsets.size()
	for road_i in ROADS.size():
		if only_index >= 0 and road_i != only_index:
			continue
		var road: Dictionary = ROADS[road_i]
		# Densify authored polyline to ~2.5 m steps (ruts follow curves).
		var pts: Array = []
		var src: Array = road.pts
		for i in src.size() - 1:
			var a: Vector2 = src[i]
			var b: Vector2 = src[i + 1]
			var steps := maxi(1, int(ceil(a.distance_to(b) / 1.25)))
			for s in steps:
				pts.append(a.lerp(b, float(s) / float(steps)))
		pts.append(src[src.size() - 1])
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var uvs := PackedVector2Array()
		var colors := PackedColorArray()
		var indices := PackedInt32Array()
		var dist := 0.0
		var row := 0
		var prev_ok := false
		for i in pts.size():
			var p: Vector2 = pts[i]
			if i > 0:
				dist += p.distance_to(pts[i - 1])
			if bridge_deck_height(p.x, p.y) > -9000.0:
				prev_ok = false  # deck covers this span; restart after
				continue
			var tangent: Vector2
			if i == 0:
				tangent = (pts[1] - p).normalized()
			elif i == pts.size() - 1:
				tangent = (p - pts[i - 1]).normalized()
			else:
				tangent = (pts[i + 1] - pts[i - 1]).normalized()
			var side := Vector2(-tangent.y, tangent.x)
			for oi in across:
				var off: float = offsets[oi]
				var edge: Vector2 = p + side * off
				# 90 mm lift (was 45): chunk triangles (2-8 m cells)
				# deviate from analytic height by more than 45 mm on
				# convex ground and poked through the ribbon (B2).
				verts.append(Vector3(edge.x,
					height(edge.x, edge.y) + 0.09, edge.y))
				normals.append(normal_at(edge.x, edge.y))
				uvs.append(Vector2((off + 2.9) / 5.8, dist))
				# Vertex tint: dark compacted rut, pale crown, grassy rim.
				var rut := exp(-pow((absf(off) - 0.78) / 0.36, 2.0))
				var rim := smoothstep(2.0, 2.9, absf(off))
				var tint := Color(1.04, 1.0, 0.94).lerp(
					Color(0.58, 0.50, 0.42), rut)
				tint = tint.lerp(Color(0.62, 0.74, 0.52), rim * 0.75)
				colors.append(tint)
			if prev_ok:
				var base := (row - 1) * across
				for oi in across - 1:
					indices.append_array(PackedInt32Array([
						base + oi, base + across + oi, base + oi + 1,
						base + oi + 1, base + across + oi,
						base + across + oi + 1]))
			row += 1
			prev_ok = true
		if indices.is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, mat)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		made.append(mi)
	return made


## Build bridges that don't exist yet (Millbrook's is in main.gd).
## Returns circle colliders for the parapets in main.gd's format.
static func build_bridges(parent: Node) -> Array:
	var colliders: Array = []
	var stone: Material = WV.stone_material(Color(0.85, 0.83, 0.80), 2.0)
	var wood: Material = WV.wood_material(Color(0.62, 0.46, 0.32), 1.2)
	for br in BRIDGES:
		if br[5]:
			continue  # existing bridge, built by main.gd village code
		var centre: Vector2 = br[1]
		var dir: Vector2 = br[2].normalized()
		var side := Vector2(-dir.y, dir.x)
		var length: float = br[3]
		var root := Node3D.new()
		root.position = Vector3(centre.x, 0.0, centre.y)
		root.rotation.y = atan2(dir.x, dir.y)
		parent.add_child(root)
		var planks := 14
		for i in planks:
			var t := (float(i) + 0.5) / float(planks)
			var along := (t - 0.5) * length
			var deck_y: float = 0.15 + sin(t * PI) * br[4]
			var plank := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(6.4, 0.35, length / float(planks) + 0.15)
			bm.material = wood
			plank.mesh = bm
			plank.position = Vector3(0.0, deck_y - 0.17, along)
			plank.rotation.x = -cos(t * PI) * PI * br[4] / length
			root.add_child(plank)
			for sgn in [-1.0, 1.0]:
				var post := MeshInstance3D.new()
				var pm := BoxMesh.new()
				pm.size = Vector3(0.32, 1.15, 0.32)
				pm.material = wood
				post.mesh = pm
				post.position = Vector3(sgn * 3.0, deck_y + 0.55, along)
				root.add_child(post)
		for sgn in [-1.0, 1.0]:
			for end_t in [0.04, 0.96]:
				var along: float = (end_t - 0.5) * length
				var pier := MeshInstance3D.new()
				var pm2 := BoxMesh.new()
				pm2.size = Vector3(1.6, 5.0, 1.6)
				pm2.material = stone
				pier.mesh = pm2
				pier.position = Vector3(sgn * 2.6, -1.6, along)
				root.add_child(pier)
			# Parapet colliders along both edges.
			for s in 7:
				var t := float(s) / 6.0
				var along := (t - 0.5) * length
				var wp: Vector2 = centre + dir * along + side * (sgn * 3.15)
				colliders.append({"pos": Vector3(wp.x, 0.0, wp.y),
					"radius": 0.55})
	return colliders


# ----------------------------------------------------------------- caves --

## Map markers for caves (entrance + chamber + contents) for Lane 1's
## map_canvas / minimap: [{name, pos, chamber_pos, enemy_pos,
## treasure_pos, icon}] with world Vector3 positions.
static func cave_markers() -> Array:
	var out: Array = []
	for cave in CAVES:
		var line := _cave_centreline(cave)
		var entrance: Vector2 = cave.entrance
		var chamber: Vector2 = line[line.size() - 1][0]
		out.append({
			"name": cave.name,
			"pos": Vector3(entrance.x, cave.floor_y, entrance.y),
			"chamber_pos": Vector3(chamber.x, line[line.size() - 1][1],
				chamber.y),
			"enemy_pos": Vector3(chamber.x, line[line.size() - 1][1],
				chamber.y),
			"treasure_pos": Vector3(chamber.x, line[line.size() - 1][1],
				chamber.y),
			"loot": cave.loot, "enemy": cave.enemy, "icon": "cave"})
	return out


static func _cave_rock_material() -> StandardMaterial3D:
	if _tex_cache.has("cave_rock_mat"):
		return _tex_cache["cave_rock_mat"]
	var m := StandardMaterial3D.new()
	m.albedo_texture = _mip_texture("rock")
	m.albedo_color = Color(0.52, 0.50, 0.52)
	m.roughness = 0.98
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.set("texture_repeat", 1)
	m.uv1_scale = Vector3(2.5, 2.5, 2.5)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.normal_enabled = true
	m.normal_texture = _normal_texture("rock")
	m.normal_scale = 1.2
	_tex_cache["cave_rock_mat"] = m
	return m


static func _emissive_mat(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.35
	return m


static func _box(parent: Node, pos: Vector3, size: Vector3,
		mat: Material, rot_y: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	return mi


## Build all 3 caves: entrance arch in the hillside, bending tunnel,
## chamber with stalactites, glowing crystals, ore, treasure chest,
## torches (2 OmniLights each, shadows off). Returns
## {colliders: [...main.gd circle format...], markers: cave_markers(),
##  lights: [OmniLight3D]} — coordinator distance-culls the lights.
static func build_caves(parent: Node) -> Dictionary:
	var colliders: Array = []
	var lights: Array = []
	var rock := _cave_rock_material()
	var dark_rock: Material = WV.rock_material(Color(0.45, 0.44, 0.47), 1.6)
	var wood: Material = WV.wood_material(Color(0.5, 0.36, 0.24), 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 99
	for cave in CAVES:
		var root := Node3D.new()
		root.name = cave.name.replace(" ", "")
		parent.add_child(root)
		var line := _cave_centreline(cave)
		var entrance: Vector2 = cave.entrance
		var facing: Vector2 = cave.facing.normalized()
		# --- tunnel tube: arch cross-section rings along the centreline,
		# radius swells into the chamber. Vertex colour darkens with depth.
		var ring_pts := 9  # arch from floor-left over the top to floor-right
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var uvs := PackedVector2Array()
		var indices := PackedInt32Array()
		for i in line.size():
			var t := float(i) / float(line.size() - 1)
			var centre2: Vector2 = line[i][0]
			var floor_y: float = line[i][1]
			var tangent: Vector2
			if i == 0:
				tangent = (line[1][0] - centre2).normalized()
			elif i == line.size() - 1:
				tangent = (centre2 - line[i - 1][0]).normalized()
			else:
				tangent = (line[i + 1][0] - line[i - 1][0]).normalized()
			var side := Vector2(-tangent.y, tangent.x)
			var radius := lerpf(2.7, cave.chamber_r,
				smoothstep(0.72, 1.0, t))
			var height_r := lerpf(3.4, 6.2, smoothstep(0.72, 1.0, t))
			var shade := lerpf(0.42, 0.26, t)
			for j in ring_pts:
				var a := PI * float(j) / float(ring_pts - 1)  # 0..PI
				var off: Vector2 = side * (cos(a) * radius)
				var y := floor_y + sin(a) * height_r
				# Slight rock noise on the arch so it isn't a perfect tube.
				var nse := 1.0 + 0.10 * sin(float(i) * 2.7 + float(j) * 1.9)
				verts.append(Vector3(centre2.x + off.x * nse, y,
					centre2.y + off.y * nse))
				normals.append(Vector3(-off.x, -sin(a) * 2.0,
					-off.y).normalized())
				colors.append(Color(shade, shade, shade * 1.04))
				uvs.append(Vector2(float(j) * 0.5, t * cave.length * 0.22))
			if i > 0:
				var base := (i - 1) * ring_pts
				for j in ring_pts - 1:
					indices.append_array(PackedInt32Array([
						base + j, base + ring_pts + j, base + j + 1,
						base + j + 1, base + ring_pts + j,
						base + ring_pts + j + 1]))
		# Chamber back wall: fan closing the final ring.
		var last: Array = line[line.size() - 1]
		var back_centre := verts.size()
		var back_pos: Vector2 = last[0] - facing * 1.5
		verts.append(Vector3(back_pos.x, last[1] + 2.6, back_pos.y))
		normals.append(Vector3(facing.x, 0.0, facing.y))
		colors.append(Color(0.34, 0.34, 0.36))
		uvs.append(Vector2(0.5, 0.5))
		var ring_base := (line.size() - 1) * ring_pts
		for j in ring_pts - 1:
			indices.append_array(PackedInt32Array(
				[ring_base + j, back_centre, ring_base + j + 1]))
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		var cave_mat := rock.duplicate() as StandardMaterial3D
		cave_mat.vertex_color_use_as_albedo = true
		cave_mat.albedo_color = Color(0.85, 0.83, 0.86)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, cave_mat)
		var tube := MeshInstance3D.new()
		tube.mesh = mesh
		root.add_child(tube)
		# --- cave floor ribbon (dirt/rock) along the centreline.
		var fverts := PackedVector3Array()
		var fnormals := PackedVector3Array()
		var fuvs := PackedVector2Array()
		var findices := PackedInt32Array()
		for i in line.size():
			var t := float(i) / float(line.size() - 1)
			var centre2: Vector2 = line[i][0]
			var tangent: Vector2
			if i == 0:
				tangent = (line[1][0] - centre2).normalized()
			elif i == line.size() - 1:
				tangent = (centre2 - line[i - 1][0]).normalized()
			else:
				tangent = (line[i + 1][0] - line[i - 1][0]).normalized()
			var side := Vector2(-tangent.y, tangent.x)
			var half_w := lerpf(2.7, cave.chamber_r, smoothstep(0.72, 1.0, t))
			for sgn in [-1.0, 1.0]:
				var edge: Vector2 = centre2 + side * (half_w * sgn)
				fverts.append(Vector3(edge.x, line[i][1] + 0.03, edge.y))
				fnormals.append(Vector3.UP)
				fuvs.append(Vector2(0.5 + 0.5 * sgn, t * cave.length * 0.2))
			if i > 0:
				var a := (i - 1) * 2
				findices.append_array(PackedInt32Array(
					[a, a + 1, a + 2, a + 1, a + 3, a + 2]))
		var farrays: Array = []
		farrays.resize(Mesh.ARRAY_MAX)
		farrays[Mesh.ARRAY_VERTEX] = fverts
		farrays[Mesh.ARRAY_NORMAL] = fnormals
		farrays[Mesh.ARRAY_TEX_UV] = fuvs
		farrays[Mesh.ARRAY_INDEX] = findices
		var fmesh := ArrayMesh.new()
		fmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, farrays)
		fmesh.surface_set_material(0, WV.path_material(
			Color(0.78, 0.72, 0.66), 3.0))
		var floor_mi := MeshInstance3D.new()
		floor_mi.mesh = fmesh
		root.add_child(floor_mi)
		# --- entrance arch: two rock pillars + lintel boulders framing the
		# opening, rubble at the sides. Colliders keep players out of walls.
		var side_dir := Vector2(-facing.y, facing.x)
		for sgn in [-1.0, 1.0]:
			var pillar_pos: Vector2 = entrance + side_dir * (sgn * 3.1)
			for lvl in 3:
				var b := _box(root, Vector3(pillar_pos.x,
					cave.floor_y + 0.8 + lvl * 1.5, pillar_pos.y),
					Vector3(1.9 - lvl * 0.25, 1.7, 1.9 - lvl * 0.25),
					dark_rock, rng.randf() * 0.7)
				b.rotation.z = sgn * 0.10
			colliders.append({"pos": Vector3(pillar_pos.x, 0.0, pillar_pos.y),
				"radius": 1.25})
			var rubble: Vector2 = entrance + facing * rng.randf_range(2.0, 4.5) \
				+ side_dir * (sgn * rng.randf_range(3.6, 5.0))
			_box(root, Vector3(rubble.x, height(rubble.x, rubble.y) + 0.35,
				rubble.y), Vector3.ONE * rng.randf_range(0.7, 1.2),
				dark_rock, rng.randf() * TAU)
		for i in 5:
			var t := float(i) / 4.0
			var arch_pos: Vector2 = entrance \
				+ side_dir * lerpf(-2.9, 2.9, t)
			var arch_y: float = cave.floor_y + 3.6 + sin(t * PI) * 1.15
			_box(root, Vector3(arch_pos.x, arch_y, arch_pos.y),
				Vector3(1.7, 1.5, 1.8), dark_rock, rng.randf() * 0.6)
		# --- tunnel wall colliders (both sides, every centreline step)
		# and a chamber ring with a gap where the tunnel enters.
		for i in line.size():
			var t := float(i) / float(line.size() - 1)
			var centre2: Vector2 = line[i][0]
			var radius := lerpf(2.7, cave.chamber_r,
				smoothstep(0.72, 1.0, t))
			var tangent: Vector2
			if i == 0:
				tangent = (line[1][0] - centre2).normalized()
			elif i == line.size() - 1:
				tangent = (centre2 - line[i - 1][0]).normalized()
			else:
				tangent = (line[i + 1][0] - line[i - 1][0]).normalized()
			var side := Vector2(-tangent.y, tangent.x)
			for sgn in [-1.0, 1.0]:
				var wp: Vector2 = centre2 + side * (sgn * (radius + 0.4))
				colliders.append({"pos": Vector3(wp.x, 0.0, wp.y),
					"radius": 1.15})
		var chamber: Vector2 = last[0]
		var chamber_y: float = last[1]
		for i in 12:
			var a := TAU * float(i) / 12.0
			var wp: Vector2 = chamber + Vector2(cos(a), sin(a)) \
				* (cave.chamber_r + 0.5)
			if wp.distance_to(line[line.size() - 3][0]) < 4.2:
				continue  # tunnel mouth gap
			colliders.append({"pos": Vector3(wp.x, 0.0, wp.y),
				"radius": 1.3})
		# --- stalactites, crystals, ore.
		for i in 16:
			var t := rng.randf_range(0.12, 1.0)
			var seg := int(t * float(line.size() - 1))
			var centre2: Vector2 = line[seg][0]
			var cone := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = rng.randf_range(0.22, 0.45)
			cm.bottom_radius = 0.02
			cm.height = rng.randf_range(1.0, 2.4)
			cm.radial_segments = 6
			cm.material = dark_rock
			cone.mesh = cm
			cone.position = Vector3(
				centre2.x + rng.randf_range(-1.6, 1.6),
				line[seg][1] + lerpf(3.4, 6.0, t) - cm.height * 0.5,
				centre2.y + rng.randf_range(-1.6, 1.6))
			root.add_child(cone)
		var crystal_mat := _emissive_mat(Color(0.30, 0.72, 0.95), 1.15)
		var amethyst_mat := _emissive_mat(Color(0.58, 0.34, 0.92), 1.0)
		for i in 9:
			var a := rng.randf() * TAU
			var r := rng.randf_range(2.2, cave.chamber_r - 1.2)
			var base := chamber + Vector2(cos(a), sin(a)) * r
			for j in rng.randi_range(2, 4):
				var cry := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.02
				cm.bottom_radius = rng.randf_range(0.14, 0.30)
				cm.height = rng.randf_range(0.7, 1.9)
				cm.radial_segments = 6
				cm.material = crystal_mat if (i + j) % 3 != 0 else amethyst_mat
				cry.mesh = cm
				cry.position = Vector3(base.x + rng.randf_range(-0.4, 0.4),
					chamber_y + cm.height * 0.42,
					base.y + rng.randf_range(-0.4, 0.4))
				cry.rotation = Vector3(rng.randf_range(-0.35, 0.35), 0.0,
					rng.randf_range(-0.35, 0.35))
				root.add_child(cry)
		var gold_mat := _emissive_mat(Color(1.0, 0.78, 0.30), 0.9)
		for i in 6:
			var a := rng.randf() * TAU
			var r := rng.randf_range(3.0, cave.chamber_r - 0.8)
			var base := chamber + Vector2(cos(a), sin(a)) * r
			var ore := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = rng.randf_range(0.55, 0.95)
			sm.height = sm.radius * 1.5
			sm.radial_segments = 7
			sm.rings = 4
			sm.material = dark_rock
			ore.mesh = sm
			ore.position = Vector3(base.x, chamber_y + sm.radius * 0.5, base.y)
			root.add_child(ore)
			for j in 4:
				var nug := MeshInstance3D.new()
				var nm := SphereMesh.new()
				nm.radius = 0.11
				nm.height = 0.22
				nm.radial_segments = 6
				nm.rings = 3
				nm.material = gold_mat
				nug.mesh = nm
				nug.position = ore.position + Vector3(
					rng.randf_range(-0.5, 0.5), rng.randf_range(0.1, 0.6),
					rng.randf_range(-0.5, 0.5))
				root.add_child(nug)
			colliders.append({"pos": Vector3(base.x, 0.0, base.y),
				"radius": 0.85})
		# --- treasure chest against the chamber back wall.
		var chest_pos: Vector2 = chamber - facing * (cave.chamber_r - 1.8)
		var _chest := _box(root, Vector3(chest_pos.x, chamber_y + 0.42,
			chest_pos.y), Vector3(1.5, 0.85, 0.95), wood,
			atan2(facing.x, facing.y))
		_box(root, Vector3(chest_pos.x, chamber_y + 0.98, chest_pos.y),
			Vector3(1.55, 0.28, 1.0), gold_mat, atan2(facing.x, facing.y))
		colliders.append({"pos": Vector3(chest_pos.x, 0.0, chest_pos.y),
			"radius": 0.95})
		# --- torches: entrance + chamber (the only cave lights).
		for spec in [[entrance - facing * 3.0, cave.floor_y],
				[chamber + side_dir * 2.5, chamber_y]]:
			var tp: Vector2 = spec[0]
			var ty: float = spec[1]
			var stick := MeshInstance3D.new()
			var stm := CylinderMesh.new()
			stm.top_radius = 0.06
			stm.bottom_radius = 0.09
			stm.height = 1.5
			stm.radial_segments = 6
			stm.material = wood
			stick.mesh = stm
			stick.position = Vector3(tp.x, ty + 0.75, tp.y)
			stick.rotation.z = 0.16
			root.add_child(stick)
			var flame := MeshInstance3D.new()
			var fm := SphereMesh.new()
			fm.radius = 0.22
			fm.height = 0.62
			fm.radial_segments = 8
			fm.rings = 5
			fm.material = _emissive_mat(Color(1.0, 0.62, 0.22), 2.6)
			flame.mesh = fm
			flame.position = Vector3(tp.x + 0.12, ty + 1.72, tp.y)
			root.add_child(flame)
			var light := OmniLight3D.new()
			light.position = flame.position
			light.light_color = Color(1.0, 0.66, 0.34)
			light.light_energy = 2.3
			light.omni_range = 15.0
			light.shadow_enabled = false
			root.add_child(light)
			lights.append(light)
	return {"colliders": colliders, "markers": cave_markers(),
		"lights": lights}


# ------------------------------------------------------------- map data --

## Height grid for the map lane: row-major PackedFloat32Array,
## px x px samples covering size_m metres centred on centre (world XZ).
static func height_grid(centre: Vector2, size_m: float, px: int) \
		-> PackedFloat32Array:
	var grid := PackedFloat32Array()
	grid.resize(px * px)
	var step := size_m / float(px - 1)
	for j in px:
		for i in px:
			grid[j * px + i] = height(centre.x - size_m * 0.5 + i * step,
				centre.y - size_m * 0.5 + j * step)
	return grid


## Hillshade colour at one world point (sun from NW, classic cartography):
## shaded relief + hypsometric tint + contour darkening every 10 m +
## water blue. Map lane can bake this into its parchment texture.
static func hillshade_color(x: float, z: float) -> Color:
	var h := height(x, z)
	var wl := water_level_at(x, z)
	if wl > -9000.0 and h < wl:
		return Color(0.36, 0.55, 0.72)
	var n := normal_at(x, z)
	var sun := Vector3(-0.55, 0.72, -0.42).normalized()
	var shade := clampf(n.dot(sun), 0.0, 1.0)
	var col: Color
	if h < 1.0:
		col = Color(0.76, 0.72, 0.52)       # shore / valley floor
	elif h < 12.0:
		col = Color(0.55, 0.66, 0.42)       # green lowland
	elif h < 24.0:
		col = Color(0.62, 0.58, 0.40)       # upland
	elif h < 34.0:
		col = Color(0.58, 0.54, 0.50)       # rock
	else:
		col = Color(0.92, 0.94, 0.97)       # snow
	col = col * (0.55 + 0.65 * shade)
	# Contour lines every 10 m (darken near the isoline).
	var frac := absf(fposmod(h, 10.0) - 5.0)
	if frac > 4.55:
		col = col.darkened(0.22)
	return col


## Baked hillshade Image for map_canvas (px x px over size_m metres).
static func hillshade_image(centre: Vector2, size_m: float, px: int) -> Image:
	var img := Image.create(px, px, false, Image.FORMAT_RGB8)
	var step := size_m / float(px - 1)
	for j in px:
		for i in px:
			img.set_pixel(i, j, hillshade_color(
				centre.x - size_m * 0.5 + i * step,
				centre.y - size_m * 0.5 + j * step))
	return img


## Settlement + landmark + cave + lake markers with terrain heights,
## for map/minimap/compass integration.
static func world_markers() -> Array:
	var out: Array = []
	for pad in PADS:
		out.append({"name": pad[0], "icon": "town",
			"pos": Vector3(pad[1].x, pad[4], pad[1].y)})
	out.append({"name": "Mirror Lake", "icon": "lake",
		"pos": Vector3(LAKE_CENTRE.x, LAKE_WATER_Y, LAKE_CENTRE.y)})
	for m in cave_markers():
		out.append(m)
	return out


## Distant terrain backdrop: one coarse heightfield mesh (default
## 2600 m across, 20 m cells, ~34k tris, 1 draw call) sitting >=1.2 m
## under the streamed chunks so mountains/valleys fill the horizon
## instead of void beyond the 7x7 chunk radius. Build once centred on
## the authored world; rebuild (spread over frames) if the player
## travels >400 m from its centre. Roads/river ribbon sit on it at
## distance instead of floating over sky.
## row_start/row_end select a vertex-row band (boot streaming: one
## band per deferred step in main.gd; bands share edge rows and
## heights are deterministic, so no cracks). -1 row_end = all rows.
static func build_distant_terrain(parent: Node,
		centre: Vector2 = Vector2.ZERO, size_m: float = 2600.0,
		cells: int = 130, row_start := 0,
		row_end := -1) -> MeshInstance3D:
	_ensure()
	if row_end < 0:
		row_end = cells
	var rows := row_end - row_start + 1
	var step := size_m / float(cells)
	var n := cells + 1
	var ox := centre.x - size_m * 0.5
	var oz := centre.y - size_m * 0.5
	var heights := PackedFloat32Array()
	heights.resize(rows * n)
	var colors := PackedColorArray()
	colors.resize(rows * n)
	for j in range(row_start, row_end + 1):
		for i in n:
			var wx := ox + float(i) * step
			var wz := oz + float(j) * step
			var info := _info_cached(wx, wz)
			# min-filter: coarse ring triangles must never poke through
			# sharp local features (cave hills, gorge walls) that the
			# streamed chunks render correctly
			var hmin: float = info[0]
			hmin = minf(hmin, _info_cached(wx - step * 0.5, wz)[0])
			hmin = minf(hmin, _info_cached(wx + step * 0.5, wz)[0])
			hmin = minf(hmin, _info_cached(wx, wz - step * 0.5)[0])
			hmin = minf(hmin, _info_cached(wx, wz + step * 0.5)[0])
			# Sink grows with local relief: a flat 0.6 m left coarse
			# 20 m triangles poking through streamed chunks on convex
			# ridges (B2). Minimum sink 1.2 m.
			var relief: float = info[0] - hmin
			heights[(j - row_start) * n + i] = hmin - 1.2 - relief * 0.6
			var ao := clampf(0.55 + info[0] * 0.045, 0.45, 1.0)
			colors[(j - row_start) * n + i] = Color(ao, info[2], info[3], info[1])
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(rows * n)
	normals.resize(rows * n)
	uvs.resize(rows * n)
	for j in range(row_start, row_end + 1):
		var jj := j - row_start
		for i in n:
			var idx := jj * n + i
			verts[idx] = Vector3(ox + float(i) * step, heights[idx],
				oz + float(j) * step)
			var dx: float = heights[jj * n + mini(i + 1, cells)] \
				- heights[jj * n + maxi(i - 1, 0)]
			# Band-edge normals clamp inside the band (20 m cells,
			# fogged horizon ring: seam is invisible).
			var dz: float = heights[mini(jj + 1, rows - 1) * n + i] \
				- heights[maxi(jj - 1, 0) * n + i]
			normals[idx] = Vector3(-dx, 2.0 * step, -dz).normalized()
			uvs[idx] = Vector2(ox + float(i) * step,
				oz + float(j) * step) * 0.135
	var indices := PackedInt32Array()
	indices.resize(cells * (rows - 1) * 6)
	var k := 0
	for j in rows - 1:
		for i in cells:
			var a := j * n + i
			var b := a + 1
			var c := a + n
			var d := c + 1
			indices[k] = a; indices[k + 1] = b; indices[k + 2] = c
			indices[k + 3] = b; indices[k + 4] = d; indices[k + 5] = c
			k += 6
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material())
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# ============================================ ENVIRONMENT-500 lane E1 ==
# Landform data + builders other lanes consume. Height/shader/scatter
# items above apply automatically through build_chunk/material/main's
# existing chunk loop; builders below need one call from main (or a
# lane) — docs/ENVIRONMENT-500.md marks those "partial" until wired.

## Registry of E1-implemented items (names match ENVIRONMENT-500.md).
const E1_FEATURES := [
	"ridge spur fingers", "arete crest sharpening", "fine terrace steps",
	"scree talus aprons", "alluvial fans", "moraine ridges",
	"cirque bowls", "snow cornice lips", "lee snow drifts",
	"crevasse slots", "avalanche chutes", "sinkhole dolines",
	"sinkhole rim lips", "rain ponds", "dune ridges", "dune slip faces",
	"peat bog flats", "frost-heave hummocks", "molehill bumps",
	"badland rills", "crossing erosion rills", "cave talus cones",
	"waterfall plunge pools", "tributary stream channels",
	"dry wash wadi", "foot trail desire lines", "trail tread depression",
	"spring seeps", "leaf litter carpet", "wildflower meadow weight",
	"burn scar charcoal", "beach berm ridge", "beach cusps",
	"lake inlet delta", "floodplain bench", "river ford gravel bars",
	"point bar gravel", "cut bank mud", "strata bands on cliffs",
	"strata hard/soft band tint", "lichen colonies", "rockfall scars",
	"frost-shattered rock tint", "alpine grass tint", "season grass tint",
	"dried mud cracks", "salt efflorescence", "badland rill striping",
	"scree stone sorting", "north-slope moss", "mesa caprock",
	"meltwater streaks", "seasonal snowline", "sastrugi snow ripples",
	"crevasse shadow lines", "wind-scoured blue ice", "rain wetness darkening",
	"wet ground sheen", "boulder field scatter", "glacial erratics",
	"shore reed scatter", "deadwood scatter", "mushroom scatter",
	"hoodoo scatter rules", "arch scatter rules", "burrow scatter rules",
	"mound scatter rules", "ground-detail boulders", "ground-detail reeds",
	"cave mouth dressing data", "cave stalactites", "cave stalagmites",
	"cave rubble aprons", "cave drip pools", "valley mist pockets",
	"rock arch builder", "hoodoo builder", "stepping stones",
	"summit cairns", "named mountain passes", "waterfall data",
	"habitat classification", "footing speed factors", "scree slide factor",
	"wind exposure", "slope shade factor", "snow depth estimate",
	"soil moisture estimate", "microclimate frost pockets",
	"environment audio cues", "strata band lookup", "env feature points",
]


## Strata band at (x, z): which sedimentary layer the surface sits in,
## its hardness (0 soft .. 1 hard) and a display tint. Mirrors the
## shader phase so gameplay (climbing/mining) matches the visuals.
static func strata_band_at(x: float, z: float, h_in: float = INF) -> Dictionary:
	_ensure()
	var h := height(x, z) if h_in == INF else h_in
	var phase := h * 0.92 + _n_patch.get_noise_2d(x * 0.24, z * 0.24) * 1.4
	var band := int(floorf(phase / PI))
	var hard := 0.5 + 0.5 * sin(phase)
	return {"band": band, "hardness": hard,
		"tint": Color(0.62, 0.55, 0.47).lerp(Color(0.78, 0.72, 0.64), hard)}


## Habitat class for vegetation/fauna/audio lanes.
static func habitat_at(x: float, z: float, info_in: Array = []) -> String:
	var info := info_in if not info_in.is_empty() else _height_info(x, z)
	var h: float = info[0]
	var wl := water_level_at(x, z)
	if wl > -9000.0 and wl - h > 0.25:
		return "open_water"
	if wl > -9000.0 and h < wl + 0.7:
		return "shore"
	if info[9] > 0.4:
		return "bog"
	if h > 33.0:
		return "snowfield"
	if h > 24.0:
		return "alpine_rock"
	if info[8] > 0.45:
		return "scree"
	if info[10] > 0.4:
		return "dry_dune"
	if info[3] > 0.62 and h < 24.0:
		return "forest_floor"
	if info[3] < 0.38:
		return "dry_scrub"
	if info[11] > 0.45:
		return "flower_meadow"
	return "meadow"


## Footing speed multiplier + reason (bog/scree/dune/snow/litter drag).
static func footing_at(x: float, z: float) -> Dictionary:
	var info := _height_info(x, z)
	var factor := 1.0
	var reason := "firm"
	if info[9] > 0.35:
		factor = minf(factor, 1.0 - info[9] * 0.38)
		reason = "bog"
	if info[8] > 0.4:
		factor = minf(factor, 1.0 - info[8] * 0.30)
		reason = "scree"
	if info[10] > 0.4:
		factor = minf(factor, 1.0 - info[10] * 0.26)
		reason = "soft_sand"
	if info[0] > 31.0:
		factor = minf(factor, 0.78)
		reason = "deep_snow"
	if info[12] > 0.55:
		factor = minf(factor, 0.94)
		if reason == "firm":
			reason = "leaf_litter"
	return {"factor": factor, "reason": reason}


## Loose-scree slide tendency 0..1 (surface_fx / movement lane).
static func scree_slide_factor(x: float, z: float) -> float:
	var info := _height_info(x, z)
	var slope := slope_deg_at(x, z)
	return clampf(info[8] * smoothstep(18.0, 38.0, slope) * 1.4, 0.0, 1.0)


## Wind exposure 0..1: altitude + slope facing the prevailing wind.
## Drives particle drift, tree lean, grass sway amplitude, audio.
static func wind_exposure(x: float, z: float) -> float:
	var h := height(x, z)
	var n := normal_at(x, z)
	var facing := clampf(Vector2(n.x, n.z).normalized().dot(-WIND_DIR)
		if Vector2(n.x, n.z).length() > 0.05 else 0.0, -1.0, 1.0)
	return clampf(0.18 + smoothstep(2.0, 42.0, h) * 0.62
		+ facing * 0.20, 0.0, 1.0)


## Shade factor 0..1 for a sun direction (aspect lighting / melt /
## frost persistence): north slopes stay shaded and cold.
static func shade_factor(x: float, z: float, sun_dir: Vector3) -> float:
	var n := normal_at(x, z)
	return clampf(1.0 - n.dot(sun_dir.normalized()), 0.0, 1.0)


## Snow depth estimate (m) by altitude/slope/drift, season 0..1
## (0 = high summer, 1 = deep winter).
static func snow_depth_at(x: float, z: float, season: float = 0.5) -> float:
	var h := height(x, z)
	var slope := slope_deg_at(x, z)
	var base := smoothstep(26.0 - season * 9.0, 44.0, h) * (0.25 + season * 1.1)
	return base * (1.0 - smoothstep(30.0, 52.0, slope) * 0.8)


## Soil moisture 0..1: climate noise + proximity to water + bog.
static func soil_moisture_at(x: float, z: float) -> float:
	var info := _height_info(x, z)
	var m: float = info[3]
	var wl := water_level_at(x, z)
	if wl > -9000.0:
		m = maxf(m, 0.92)
	var rd := river_distance(x, z)
	if rd < 26.0:
		m = maxf(m, lerpf(0.88, m, rd / 26.0))
	m = maxf(m, info[9])
	return clampf(m, 0.0, 1.0)


## Microclimate: temperature offset (deg C) vs regional — cold air
## pools in sinkholes/valley floors (frost pockets), summits lapse,
## south slopes warm. Weather/fog/frost lanes consume this.
static func microclimate_at(x: float, z: float) -> Dictionary:
	var h := height(x, z)
	var offset := -h * 0.055  # lapse rate ~5.5 C/km scaled to world
	var sink := sinkhole_at(x, z)
	if sink[0] and sink[2] < 12.0:
		offset -= 2.4 * exp(-pow(sink[2] / 8.0, 2.0))  # frost pocket
	var n := normal_at(x, z)
	offset += n.z * 1.1  # south-facing (n.z>0) warmer
	var wl := water_level_at(x, z)
	if wl > -9000.0:
		offset += 0.7  # water moderates
	return {"temp_offset_c": offset,
		"frost_pocket": sink[0] and sink[2] < 12.0,
		"mist_likelihood": clampf(soil_moisture_at(x, z) * 0.7
			+ (0.3 if h < 6.0 else 0.0), 0.0, 1.0)}


## Environment audio cues at (x, z): named sources + gain 0..1 for the
## audio lane (waterfall roar, cave drips, wind, shore lap, bog frogs
## habitat flag, spring trickle).
static func env_audio_cues(x: float, z: float) -> Array:
	var cues: Array = []
	for fall in WATERFALLS:
		var d := Vector2(x, z).distance_to(fall[1])
		if d < 90.0:
			cues.append({"cue": "waterfall", "name": fall[3],
				"gain": clampf(1.0 - d / 90.0, 0.0, 1.0),
				"pos": Vector3(fall[1].x, height(fall[1].x, fall[1].y), fall[1].y)})
	for cave in CAVES:
		var d := Vector2(x, z).distance_to(cave.entrance)
		if d < 45.0:
			cues.append({"cue": "cave_drips", "name": cave.name,
				"gain": clampf(1.0 - d / 45.0, 0.0, 1.0),
				"pos": Vector3(cave.entrance.x, cave.floor_y, cave.entrance.y)})
	var rd := river_distance(x, z)
	if rd < 40.0:
		cues.append({"cue": "river_flow", "name": "River",
			"gain": clampf(1.0 - rd / 40.0, 0.0, 1.0), "pos": Vector3(x, height(x, z), z)})
	var lake_d := Vector2(x, z).distance_to(LAKE_CENTRE)
	if lake_d < LAKE_RADIUS + 45.0:
		cues.append({"cue": "shore_lap", "name": "Mirror Lake",
			"gain": clampf(1.0 - maxf(lake_d - LAKE_RADIUS, 0.0) / 45.0, 0.0, 1.0),
			"pos": Vector3(LAKE_CENTRE.x, LAKE_WATER_Y, LAKE_CENTRE.y)})
	var info := _height_info(x, z)
	if info[14] > 0.3:
		cues.append({"cue": "spring_trickle", "name": "Spring seep",
			"gain": info[14], "pos": Vector3(x, info[0], z)})
	if info[9] > 0.4:
		cues.append({"cue": "bog_frogs", "name": "Bog",
			"gain": info[9], "pos": Vector3(x, info[0], z)})
	cues.append({"cue": "wind", "name": "Wind",
		"gain": wind_exposure(x, z), "pos": Vector3(x, info[0], z)})
	return cues


## Named passes with sampled heights (map labels / mist / audio).
static func passes_data() -> Array:
	var out: Array = []
	for pass_def in PASSES:
		var pos: Vector2 = pass_def.pos
		out.append({"name": pass_def.name,
			"pos": Vector3(pos.x, height(pos.x, pos.y), pos.y),
			"wind": wind_exposure(pos.x, pos.y)})
	return out


## Waterfalls with sampled top/base heights (particles/audio/map).
static func waterfall_data() -> Array:
	var out: Array = []
	for fall in WATERFALLS:
		out.append({"name": fall[3], "drop_m": fall[2],
			"top": Vector3(fall[0].x, height(fall[0].x, fall[0].y), fall[0].y),
			"base": Vector3(fall[1].x, height(fall[1].x, fall[1].y), fall[1].y)})
	return out


## Cave mouth dressing data: stalactite ring, stalagmites, rubble and
## drip-pool transforms per cave (deterministic). Builder consumes it;
## particle lane can drip from stalactite tips.
static func cave_dressing_data() -> Array:
	var out: Array = []
	for cave in CAVES:
		var entrance: Vector2 = cave.entrance
		var facing: Vector2 = cave.facing.normalized()
		var side := Vector2(-facing.y, facing.x)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(cave.name) & 0x7fffffff
		var stalactites: Array = []
		for i in 9:
			var t := (float(i) / 8.0 - 0.5) * 5.6
			var pos2: Vector2 = entrance - facing * rng.randf_range(0.5, 3.2) \
				+ side * t
			stalactites.append({
				"pos": Vector3(pos2.x, cave.floor_y + rng.randf_range(3.4, 4.6), pos2.y),
				"len": rng.randf_range(0.7, 1.9),
				"radius": rng.randf_range(0.14, 0.34)})
		var stalagmites: Array = []
		for i in 6:
			var pos2: Vector2 = entrance - facing * rng.randf_range(1.0, 5.5) \
				+ side * rng.randf_range(-2.4, 2.4)
			stalagmites.append({
				"pos": Vector3(pos2.x, cave.floor_y, pos2.y),
				"len": rng.randf_range(0.5, 1.4),
				"radius": rng.randf_range(0.2, 0.42)})
		var rubble: Array = []
		for i in 14:
			var pos2: Vector2 = entrance + facing * rng.randf_range(-1.5, 6.5) \
				+ side * rng.randf_range(-4.2, 4.2)
			rubble.append({"pos": Vector3(pos2.x, height(pos2.x, pos2.y), pos2.y),
				"scale": rng.randf_range(0.18, 0.65),
				"rot_y": rng.randf() * TAU})
		out.append({"name": cave.name, "entrance": entrance,
			"facing": facing, "floor_y": cave.floor_y,
			"stalactites": stalactites, "stalagmites": stalagmites,
			"rubble": rubble,
			"drip_pool": Vector3(entrance.x - facing.x * 2.6,
				cave.floor_y + 0.04, entrance.y - facing.y * 2.6),
			"moss_side": side})
	return out


## Valley mist pockets: deterministic low, moist, sheltered spots near
## water where dawn fog pools. density 0..1 for particle/fog lanes.
static func mist_pocket_points(centre: Vector2, radius: float = 260.0,
		count: int = 14) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(int(centre.x), int(centre.y))) & 0x7fffffff
	var scored: Array = []
	for i in 260:
		var px := centre.x + rng.randf_range(-radius, radius)
		var pz := centre.y + rng.randf_range(-radius, radius)
		var info := _height_info(px, pz)
		var h: float = info[0]
		if h > 9.0:
			continue
		var score: float = info[3] * 0.55 + info[9] * 0.5
		var rd := river_distance(px, pz)
		if rd < 60.0:
			score += (1.0 - rd / 60.0) * 0.45
		var lake_d := Vector2(px, pz).distance_to(LAKE_CENTRE)
		if lake_d < LAKE_RADIUS + 60.0:
			score += 0.4
		score += clampf(1.0 - h / 9.0, 0.0, 1.0) * 0.3
		if score > 0.72:
			scored.append([score, Vector3(px, h, pz)])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	var out: Array = []
	for entry in scored:
		if out.size() >= count:
			break
		var pos: Vector3 = entry[1]
		var too_close := false
		for kept in out:
			if Vector2(pos.x, pos.z).distance_to(
					Vector2(kept.pos.x, kept.pos.z)) < 34.0:
				too_close = true
				break
		if not too_close:
			out.append({"pos": pos + Vector3(0, 1.1, 0),
				"density": clampf(entry[0] - 0.55, 0.15, 1.0),
				"radius": rng.randf_range(13.0, 26.0)})
	return out


## Unified per-chunk environment feature points (deterministic):
## boulders, erratics, reeds, deadwood, mushrooms, burrows, mounds,
## springs, hoodoo/arch sites. Each {kind, pos, scale, rot_y}.
static func env_feature_points(coord: Vector2i) -> Array:
	_ensure()
	var centre := Vector2((coord.x + 0.5) * CHUNK_SIZE,
		(coord.y + 0.5) * CHUNK_SIZE)
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(coord) & 0x7fffffff) + 90210
	var out: Array = []
	for i in 240:
		var px := centre.x + rng.randf_range(-19.5, 19.5)
		var pz := centre.y + rng.randf_range(-19.5, 19.5)
		if road_distance(px, pz) < 4.2:
			continue
		var info := _height_info(px, pz)
		var h: float = info[0]
		var wl := water_level_at(px, pz)
		var slope := slope_deg_at(px, pz)
		var kind := ""
		var scale_v := 1.0
		if wl > -9000.0 and h > wl - 0.45 and h < wl + 0.55 and slope < 15.0:
			kind = "reed"
			scale_v = rng.randf_range(0.8, 1.5)
		elif info[14] > 0.45:
			kind = "spring"
		elif info[8] > 0.5 and slope > 14.0:
			kind = "boulder"
			scale_v = rng.randf_range(0.6, 1.8)
		elif h > 10.0 and slope > 24.0 and rng.randf() < 0.10:
			kind = "arch_site"
			scale_v = rng.randf_range(0.7, 1.2)
		elif h > 8.0 and h < 30.0 and info[3] < 0.42 and slope < 26.0 \
				and rng.randf() < 0.08:
			kind = "hoodoo"
			scale_v = rng.randf_range(0.6, 1.3)
		elif h < 24.0 and slope < 15.0 and rng.randf() < 0.035:
			kind = "erratic"
			scale_v = rng.randf_range(1.2, 2.4)
		elif info[12] > 0.5 and slope < 22.0 and rng.randf() < 0.16:
			kind = "deadwood"
			scale_v = rng.randf_range(0.8, 1.6)
		elif info[3] > 0.62 and h < 22.0 and slope < 18.0 and rng.randf() < 0.14:
			kind = "mushroom"
			scale_v = rng.randf_range(0.5, 1.1)
		elif slope > 10.0 and slope < 32.0 and h < 18.0 and rng.randf() < 0.07:
			kind = "burrow"
		elif info[3] < 0.45 and slope < 16.0 and h < 20.0 and rng.randf() < 0.07:
			kind = "mound"
			scale_v = rng.randf_range(0.5, 1.0)
		if kind != "":
			out.append({"kind": kind, "pos": Vector3(px, h, pz),
				"scale": scale_v, "rot_y": rng.randf() * TAU})
	# Authored formations inside this chunk join the same stream.
	for form in ROCK_FORMATIONS:
		var pos2: Vector2 = form[1]
		if absf(pos2.x - centre.x) < 20.0 and absf(pos2.y - centre.y) < 20.0:
			out.append({"kind": form[0],
				"pos": Vector3(pos2.x, height(pos2.x, pos2.y), pos2.y),
				"scale": form[2], "rot_y": form[3]})
	return out


# ---------------------------------------------------------- E1 builders --

static func _e1_rock_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _mip_texture("rock")
	m.albedo_color = Color(0.82, 0.78, 0.72)
	m.roughness = 0.96
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


## Build cave mouth dressing (stalactites/mites, rubble, drip pools).
## Returns counts. One call from main; ~90 small meshes, no shadows.
static func build_cave_dressing(parent: Node) -> Dictionary:
	var root := Node3D.new()
	root.name = "CaveDressing"
	parent.add_child(root)
	var rock_mat := _e1_rock_mat()
	var wet_mat := StandardMaterial3D.new()
	wet_mat.albedo_color = Color(0.16, 0.30, 0.34, 0.88)
	wet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet_mat.roughness = 0.12
	wet_mat.metallic_specular = 0.7
	var counts := {"stalactites": 0, "stalagmites": 0, "rubble": 0, "pools": 0}
	for cave in cave_dressing_data():
		for st in cave.stalactites:
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = st.radius
			cm.bottom_radius = 0.02
			cm.height = st.len
			cm.radial_segments = 7
			cm.material = rock_mat
			mi.mesh = cm
			mi.position = st.pos - Vector3(0, st.len * 0.5, 0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
			counts.stalactites += 1
		for st in cave.stalagmites:
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.03
			cm.bottom_radius = st.radius
			cm.height = st.len
			cm.radial_segments = 7
			cm.material = rock_mat
			mi.mesh = cm
			mi.position = st.pos + Vector3(0, st.len * 0.5, 0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
			counts.stalagmites += 1
		for rb in cave.rubble:
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = rb.scale
			sm.height = rb.scale * 1.25
			sm.radial_segments = 7
			sm.rings = 4
			sm.material = rock_mat
			mi.mesh = sm
			mi.position = rb.pos + Vector3(0, rb.scale * 0.3, 0)
			mi.rotation.y = rb.rot_y
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
			counts.rubble += 1
		var pool := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 1.5
		pm.bottom_radius = 1.5
		pm.height = 0.06
		pm.radial_segments = 14
		pm.material = wet_mat
		pool.mesh = pm
		pool.position = cave.drip_pool
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(pool)
		counts.pools += 1
	return counts


## Translucent mist pocket billboards (flattened spheres, alpha by
## density). Rebuild/refresh around the player at dawn; cheap.
static func build_mist_pockets(parent: Node, centre: Vector2,
		radius: float = 260.0) -> Dictionary:
	var root := Node3D.new()
	root.name = "MistPockets"
	parent.add_child(root)
	var points := mist_pocket_points(centre, radius)
	for pt in points:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = pt.radius
		sm.height = pt.radius * 0.34
		sm.radial_segments = 14
		sm.rings = 6
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.88, 0.92, 0.97, 0.05 + pt.density * 0.13)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.no_depth_test = false
		sm.material = m
		mi.mesh = sm
		mi.position = pt.pos
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return {"pockets": points.size(), "root": root}


## Rock arches (half-buried torus) + hoodoos (stacked tapered pillars
## with cap rocks) at authored sites. Returns counts.
static func build_rock_formations(parent: Node) -> Dictionary:
	var root := Node3D.new()
	root.name = "RockFormations"
	parent.add_child(root)
	var rock_mat := _e1_rock_mat()
	var warm_mat := StandardMaterial3D.new()
	warm_mat.albedo_texture = _mip_texture("rock")
	warm_mat.albedo_color = Color(0.96, 0.80, 0.64)
	warm_mat.roughness = 0.97
	var counts := {"arches": 0, "hoodoos": 0}
	for form in ROCK_FORMATIONS:
		var pos2: Vector2 = form[1]
		var base_y := height(pos2.x, pos2.y)
		var sc: float = form[2]
		if form[0] == "arch":
			var mi := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 2.6 * sc
			tm.outer_radius = 4.1 * sc
			tm.rings = 18
			tm.ring_segments = 9
			tm.material = rock_mat
			mi.mesh = tm
			# Torus ring lies in XZ by default; stand it up (ring in
			# XY, lower half buried) then yaw to the authored heading.
			mi.basis = Basis(Vector3.UP, form[3]) \
				* Basis(Vector3.RIGHT, PI / 2.0)
			mi.position = Vector3(pos2.x, base_y + 0.4 * sc, pos2.y)
			root.add_child(mi)
			counts.arches += 1
		else:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(pos2) & 0x7fffffff
			var y := base_y
			var r := 1.15 * sc
			for seg in 4:
				var seg_h := rng.randf_range(1.1, 1.9) * sc
				var mi := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = r * rng.randf_range(0.72, 0.95)
				cm.bottom_radius = r
				cm.height = seg_h
				cm.radial_segments = 9
				cm.material = warm_mat if seg % 2 == 0 else rock_mat
				mi.mesh = cm
				mi.position = Vector3(pos2.x + rng.randf_range(-0.14, 0.14),
					y + seg_h * 0.5, pos2.y + rng.randf_range(-0.14, 0.14))
				root.add_child(mi)
				y += seg_h
				r *= rng.randf_range(0.78, 0.92)
			var cap := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = r * 1.7
			sm.height = r * 1.5
			sm.radial_segments = 8
			sm.rings = 5
			sm.material = rock_mat
			cap.mesh = sm
			cap.position = Vector3(pos2.x, y + r * 0.5, pos2.y)
			root.add_child(cap)
			counts.hoodoos += 1
	return counts


## Stepping stones across each ford (flat-topped boulders in the flow).
static func build_stepping_stones(parent: Node) -> Dictionary:
	var root := Node3D.new()
	root.name = "SteppingStones"
	parent.add_child(root)
	var rock_mat := _e1_rock_mat()
	var total := 0
	for ford in FORDS:
		var centre: Vector2 = ford[0]
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(centre) & 0x7fffffff
		# River runs roughly east-west at both fords: stones step north.
		for i in 7:
			var t := float(i) / 6.0 - 0.5
			var pos2 := centre + Vector2(rng.randf_range(-0.7, 0.7), t * 11.0)
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			var r := rng.randf_range(0.55, 0.85)
			cm.top_radius = r
			cm.bottom_radius = r * 1.25
			cm.height = 0.9
			cm.radial_segments = 8
			cm.material = rock_mat
			mi.mesh = cm
			mi.position = Vector3(pos2.x, ford[1] + 0.18, pos2.y)
			mi.rotation.y = rng.randf() * TAU
			root.add_child(mi)
			total += 1
	return {"stones": total}


## Summit cairns on every massif peak (stacked stones, map landmark).
static func build_summit_cairns(parent: Node) -> Dictionary:
	var root := Node3D.new()
	root.name = "SummitCairns"
	parent.add_child(root)
	var rock_mat := _e1_rock_mat()
	var total := 0
	for m in MASSIFS:
		var pos2: Vector2 = m[0]
		var base_y := height(pos2.x, pos2.y)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(pos2) & 0x7fffffff
		var y := base_y
		for layer in 5:
			var r := lerpf(0.85, 0.28, float(layer) / 4.0)
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = r
			sm.height = r * 1.1
			sm.radial_segments = 7
			sm.rings = 4
			sm.material = rock_mat
			mi.mesh = sm
			mi.position = Vector3(pos2.x + rng.randf_range(-0.08, 0.08),
				y + r * 0.55, pos2.y + rng.randf_range(-0.08, 0.08))
			mi.rotation.y = rng.randf() * TAU
			root.add_child(mi)
			y += r * 0.95
		total += 1
	return {"cairns": total}

