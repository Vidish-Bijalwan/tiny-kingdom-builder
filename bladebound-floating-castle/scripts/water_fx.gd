extends Node3D
## WaterFx — Lane E2 environment water (river/lake/waterfall/rain/ice).
##
## Coordinator integration (main.gd, ~8 lines; NOT wired yet):
##   const WaterFx = preload("res://scripts/water_fx.gd")
##   var water_fx = WaterFx.new()
##   add_child(water_fx)
##   water_fx.setup({"audio": audio, "environment": environment_ref,
##       "camera": camera})
##   var river_mi := Terrain.build_river(self)   # was: bare call
##   water_fx.apply_river(river_mi)              # flow/foam/reflection
##   water_fx.apply_lake(Terrain.build_lake(self))
##   colliders.append_array(water_fx.build_all(self))
##   # per frame (after weather tick so fog restore wins):
##   water_fx.update(delta, player.position, move_velocity,
##       float(wp.rain_amount), calendar.season_key(), time_of_day)
##   # movement, next to swim slow-down:
##   move_velocity += water_fx.current_at(player.position) * delta * 2.2
## Signals: splashed(pos, strength), entered_water, exited_water,
## underwater_changed(on) — audio/UI hooks; splash SFX also plays via
## AudioDirector.play_sfx("footstep_water") when setup() got audio.
##
## Budgets (UHD): rings 1 MultiMesh (cap 160), dragonflies 3 draws
## (cap 28), striders 1 draw (cap 16), splash pool 6 one-shot CPU
## emitters, waterfall/hot-spring steam 3 emitters, static dressing
## ~40 draws with visibility ranges. No per-frame allocation in
## update(): pools are preallocated ring buffers / packed arrays.

signal splashed(pos: Vector3, strength: float)
signal entered_water(pos: Vector3)
signal exited_water(pos: Vector3)
signal underwater_changed(on: bool)

const WV = preload("res://scripts/world_visuals.gd")

const MAX_RINGS := 160
const MAX_DRAGONFLIES := 28
const MAX_STRIDERS := 16
const SPLASH_POOL := 6
const LAKE_CENTRE := Vector2(120.0, 345.0)
const LAKE_RADIUS := 54.0
const LAKE_WATER_Y := -0.7
## Authored dressing spots (world XZ; Y sampled from Terrain).
const WATERFALL_BASE := Vector3(424.0, -1.55, -314.0)  # N bank, E of Millbrook
const WATERFALL_FACING := Vector3(0.0, 0.0, 1.0)       # falls into the river
const HOT_SPRING_XZ := Vector2(72.0, 352.0)            # west Mirror Lake sand terrace
const PUDDLE_SPOTS := [
	Vector2(6, 30), Vector2(-12, 44), Vector2(97, 140), Vector2(62, 118),
	Vector2(330, -252), Vector2(156, 298), Vector2(200, 180),
	Vector2(18, -40), Vector2(338, -288),
]

var _terrain: GDScript  # lazy load: terrain.gd preloads world_visuals
var _audio: Node
var _environment: Environment
var _camera: Camera3D
var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _rain := 0.0
var _wetness := 0.0
var _ice := 0.0
var _ice_target := 0.0
var _season := "summer"
var _tod := 0.5
var _bodies: Array = []        # registered round bodies (pool/spring/pond)
var _puddles: Array = []       # {node, pos, radius, base_scale}
var _ice_patches: Array = []   # {node, pos, radius, base_scale}
var _bobbers: Array = []       # {node, offset, amp}
var _river_samples: Array = []
var _waterfall: Dictionary = {}
var _hot_spring: Dictionary = {}
var _glint: MeshInstance3D
var _built := false

# Ring pool (rain ripples / splash rings / wake / bubbles / strider darts).
var _ring_mm: MultiMesh
var _ring_pos := PackedVector3Array()
var _ring_age := PackedFloat32Array()
var _ring_life := PackedFloat32Array()
var _ring_max_r := PackedFloat32Array()
var _ring_col: Array = []
var _ring_next := 0
var _ring_alive := 0
var _rain_acc := 0.0
var _pool_ring_acc := 0.0
var _bubble_acc := 0.0

# Splash particle pool.
var _splash_pool: Array = []
var _splash_next := 0
var _actor_wet := false
var _wake_acc := 0.0

# Ambient life.
var _dfly_mm: MultiMesh
var _dfly_wing_l: MultiMesh
var _dfly_wing_r: MultiMesh
var _dfly: Array = []  # {centre, pos, target, vel, phase, hue, state_t}
var _strider_mm: MultiMesh
var _striders: Array = []

# Underwater.
var _uw_layer: CanvasLayer
var _uw_rect: ColorRect
var _uw_strength := 0.0
var _uw_on := false
var _saved_fog := {}


static func feature_list() -> Array:
	return [
		"river flow-direction shader scroll (channel UV, downstream)",
		"lake calm preset (slow drift, high sky reflection)",
		"river current preset (fast scroll, whitecaps, bank foam)",
		"foam at river banks (both edges, pulsing)",
		"foam at lake shore (radial rim pulse)",
		"foam collars around in-channel rocks",
		"downstream foam streaks behind rocks",
		"shore wet band ring (lake/hot spring, glossy dark mud)",
		"river bank wet-band ribbons (alpha-faded, both banks)",
		"waterfall cliff rock stack + lip",
		"waterfall falling sheet shader (streak scroll, edge fade)",
		"waterfall inner sheet (parallax depth layer)",
		"waterfall source stream + lip pool",
		"waterfall mist particles at plunge base",
		"waterfall foam pool (churn preset + collar + rings)",
		"waterfall spatial sound hook (looped river ambience, falloff)",
		"rain ripple rings pooled MultiMesh (rate by rain amount)",
		"rain ripple rings in water shader (hashed cells)",
		"underwater fog swap + restore (Environment)",
		"underwater tint overlay (depth-graded)",
		"underwater caustics fake (overlay interference pattern)",
		"surface caustic sparkle in shallows (water shader)",
		"fake sky reflection (fresnel sky-colour mix, per time of day)",
		"mirrored-tint reflection blobs (shore tree/cliff smears)",
		"sun glint flecks in shader + lake glint strip",
		"splash particles pooled (enter/exit/wade, strength-scaled)",
		"splash + wake rings on enter/exit/wading",
		"splash sound hook (AudioDirector footstep_water + signal)",
		"current push helper current_at() (downstream tangent)",
		"current centre-fast / edge-slow profile + gradient speed-up",
		"lake gentle circular drift current",
		"waterfall plunge-pool push-away current",
		"wave_height_at() analytic surface for bobbing/swim",
		"register_bob() bobbing nodes (lilies/buoys/crates)",
		"ice patches on lake (winter, cracks in shader)",
		"ice edge patches along river banks (centre stays open)",
		"season-driven freeze/thaw (edge-first shader mask)",
		"ice_at() slippery query hook for movement",
		"puddles after rain (grow with wetness, dry out slowly)",
		"puddle near-mirror reflection + rain rings in puddles",
		"hot spring pool (milky turquoise, mineral crust ring)",
		"hot spring steam particles (two emitters)",
		"hot spring bubble rings",
		"generic steam_at() vent builder",
		"dragonfly ambient points (dart/hover/skid, flapping wings)",
		"dragonfly skid ripples when touching the surface",
		"water striders gliding + dart ripples",
		"registered water bodies registry (level/depth/current queries)",
		"apply_river()/apply_lake() material swap for Terrain meshes",
		"time-of-day sky palettes driving reflection colour",
		"Reel A displacement cliffs (terrain vertex + height/normal detail)",
		"Reel A planar reflection water (fake mirrored env/shore, lake+river)",
		"Reel A flow map distortion (two-phase, river + waterfall sheet)",
		"Reel A turbulence waterfall strands (domain-warped fall sheet)",
		"Reel A particle spray at falls (ballistic plunge-base emitter)",
		"Reel A texture splatting moss on stone (terrain splat layer)",
	]


func _init() -> void:
	_rng.seed = 20261220
	name = "WaterFx"


func _ready() -> void:
	_ensure_pools()


func _exit_tree() -> void:
	if not _waterfall.is_empty():
		(_waterfall.audio as AudioStreamPlayer3D).stop()


func _terrain_script() -> GDScript:
	if _terrain == null:
		_terrain = load("res://scripts/terrain.gd")
	return _terrain


func _ground_y(x: float, z: float, fallback: float = 0.0) -> float:
	var t := _terrain_script()
	if t and t.has_method("height"):
		return float(t.call("height", x, z))
	return fallback


## opts: {audio: Node, environment: Environment, camera: Camera3D}
func setup(opts: Dictionary = {}) -> void:
	_audio = opts.get("audio", null)
	_environment = opts.get("environment", null)
	_camera = opts.get("camera", null)
	_ensure_pools()


# ------------------------------------------------------------- materials --

const FALL_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float speed = 2.6;
uniform float strength = 0.92;
uniform float turbulence = 1.0;       // Reel A strand warp amount
uniform float flow_map_strength = 1.0;  // Reel A flow-map distortion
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
	// UV.y: 0 at lip, 1 at plunge pool. Streaks race downward.
	// Reel A flow map: procedural flow field points down-sheet and
	// converges toward centre; two-phase sampling (crossfaded phases)
	// distorts streaks along it without stretching, classic flow-map.
	vec2 flow = normalize(vec2((0.5 - wuv.x) * 0.55, 1.0));
	float phase = fract(TIME * speed * 0.22);
	vec2 fuv = vec2(wuv.x * 22.0, wuv.y * 3.0);
	vec2 foff = flow * flow_map_strength * vec2(3.0, 1.4);
	float streak = mix(vnoise(fuv - foff * phase),
		vnoise(fuv - foff * (phase - 1.0)), phase);
	// Reel A turbulence: fbm domain warp grows down the fall, tearing
	// the sheet into separated strands with per-strand speed variation.
	float turb = vnoise(vec2(wuv.x * 9.0, wuv.y * 2.2 - TIME * speed * 0.8))
		* 0.65 + vnoise(vec2(wuv.x * 23.0 + 4.0,
		wuv.y * 5.0 - TIME * speed * 1.3)) * 0.35;
	float warp = (turb - 0.5) * 0.16 * turbulence
		* smoothstep(0.05, 0.85, wuv.y);
	float strand_id = floor((wuv.x + warp) * 26.0);
	float strand_speed = 0.75 + hash(vec2(strand_id, 3.7)) * 0.7;
	float strand = vnoise(vec2((wuv.x + warp) * 26.0,
		wuv.y * 1.6 - TIME * speed * strand_speed));
	float gaps = smoothstep(0.30, 0.62, strand
		+ (1.0 - wuv.y) * 0.35);  // solid at lip, strands below
	float streak2 = vnoise(vec2((wuv.x + warp) * 47.0 + 8.0,
		wuv.y * 6.0 - TIME * speed * 1.5));
	float body = smoothstep(0.28, 0.72, streak * 0.55 + streak2 * 0.30
		+ strand * 0.30) * mix(1.0, gaps, 0.55 * turbulence);
	float edge = smoothstep(0.0, 0.16, wuv.x) * smoothstep(1.0, 0.84, wuv.x);
	float head = smoothstep(0.0, 0.10, wuv.y);
	float foot = smoothstep(0.72, 1.0, wuv.y);  // foam burst at base
	vec3 col = mix(vec3(0.55, 0.78, 0.84), vec3(0.96, 0.99, 0.99),
		clamp(body * 0.7 + foot * 0.6, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp((0.35 + body * 0.65) * edge * head + foot * edge * 0.5,
		0.0, 1.0) * strength;
}
"""

const WET_RIBBON_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
uniform vec4 tint : source_color = vec4(0.30, 0.27, 0.22, 0.62);
varying vec2 wuv;
void vertex() { wuv = UV; }
void fragment() {
	float a = sin(wuv.x * 3.14159);  // fade both ribbon edges
	ALBEDO = tint.rgb;
	ALPHA = tint.a * a * a;
	ROUGHNESS = 0.18;
	SPECULAR = 0.85;
}
"""

const GLINT_SHADER := """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform float strength = 0.5;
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
	float lane = exp(-pow((wuv.x - 0.5) / 0.20, 2.0));
	float sparkle = pow(vnoise(vec2(wuv.x * 30.0, wuv.y * 90.0 - TIME * 1.4)), 6.0);
	float ends = smoothstep(0.0, 0.25, wuv.y) * smoothstep(1.0, 0.7, wuv.y);
	ALBEDO = vec3(1.0, 0.95, 0.82);
	ALPHA = lane * sparkle * ends * strength;
}
"""

const UNDERWATER_SHADER := """
shader_type canvas_item;
uniform float strength = 0.0;
uniform vec4 tint : source_color = vec4(0.04, 0.28, 0.34, 1.0);
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 uv = UV;
	float ca = vnoise(uv * vec2(14.0, 9.0) + vec2(TIME * 0.35, TIME * 0.22))
		* vnoise(uv * vec2(19.0, 12.0) - vec2(TIME * 0.28, TIME * 0.4) + 5.0);
	float vig = smoothstep(1.15, 0.35, length(uv - 0.5) * 1.6);
	vec3 col = tint.rgb * (0.55 + 0.45 * vig)
		+ vec3(0.65, 0.9, 0.92) * pow(ca, 2.0) * 0.55;
	COLOR = vec4(col, strength * (0.62 + 0.30 * (1.0 - vig)));
}
"""

## Reel A water: WV presets + planar reflection (fake mirrored env:
## reflected-view gradient, mirrored shore smear, sun disc) + flow-map
## distortion (procedural flow field, two-phase sampling). Applied to
## river/lake/falls pool+lip+stream; other bodies keep WV presets.
const REEL_WATER_SHADER := """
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
uniform float planar_reflection_strength = 0.7;
uniform float flow_map_strength = 0.8;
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
	// Reel A flow map: procedural flow field. River bends downstream
	// around the channel centre; lake drifts along flow_dir, rotated
	// by low-frequency noise. Two-phase sampling crossfades phases so
	// the pattern advects along the field without stretching.
	vec2 fd = normalize(flow_dir + vec2(0.0001));
	if (uv_mode == 1) {
		fd = normalize(vec2(sin(wuv.y * 0.07) * 0.30
			+ (vnoise(vec2(wuv.y * 0.045, 1.7)) - 0.5) * 0.8
			+ (wuv.x - 0.5) * 0.35, 1.0));
	} else {
		float ang = (vnoise(p * 0.16 + 6.1) - 0.5) * 1.5;
		float ca = cos(ang);
		float sa = sin(ang);
		fd = mat2(vec2(ca, -sa), vec2(sa, ca)) * fd;
	}
	float phase = fract(TIME * flow_speed * 0.85);
	vec2 foff = fd * flow_map_strength;
	float n1 = mix(vnoise(p - foff * phase),
		vnoise(p - foff * (phase - 1.0)), phase);
	float n2 = mix(vnoise(p * 2.3 - foff * phase * 1.7 + 4.7),
		vnoise(p * 2.3 - foff * (phase - 1.0) * 1.7 + 4.7), phase);
	float n = n1 * 0.62 + n2 * 0.38;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	vec4 col = mix(deep_color, shallow_color,
		clamp(n * 0.72 + edge * 0.38 - centre * 0.22, 0.0, 1.0));
	// Reel A planar reflection (fake mirrored env): reflect the view
	// ray about the wave-perturbed plane normal; sample an analytic
	// mirrored environment — zenith/horizon sky gradient, dark shore
	// silhouette smeared near the horizon, sun disc. No render target.
	vec3 wn = normalize(vec3((n1 - 0.5) * 0.16, 1.0, (n2 - 0.5) * 0.16));
	vec3 refl = reflect(normalize(wp - CAMERA_POSITION_WORLD), wn);
	vec3 zenith = sky_color.rgb * vec3(0.42, 0.62, 1.05);
	vec3 env = mix(sky_color.rgb, zenith,
		pow(clamp(refl.y, 0.0, 1.0), 0.55));
	float shore_n = vnoise(vec2(atan(refl.x, refl.z) * 7.0,
		(wp.x + wp.z) * 0.035));
	vec3 shore = mix(vec3(0.16, 0.24, 0.17), vec3(0.34, 0.32, 0.25),
		shore_n);
	shore = mix(shore, sky_color.rgb, 0.45);  // hazy mirrored shore
	env = mix(shore, env, smoothstep(-0.02, 0.10, refl.y));
	env += vec3(1.0, 0.94, 0.80)
		* pow(max(dot(refl, normalize(vec3(-0.45, 0.60, -0.38))), 0.0), 90.0)
		* 0.85;
	col.rgb = mix(col.rgb, env, clamp(fres * planar_reflection_strength
		+ planar_reflection_strength * 0.10, 0.0, 0.92)
		* (0.35 + reflection_strength));
	float ca = vnoise(p * 3.1 + vec2(TIME * 0.35, -TIME * 0.27))
		* vnoise(p * 3.9 - vec2(TIME * 0.29, TIME * 0.22) + 9.1);
	col.rgb += vec3(0.75, 0.92, 0.95) * pow(ca, 2.0)
		* caustic_strength * (0.25 + edge * 0.75);
	col.rgb += vec3(1.0, 0.97, 0.88) * pow(n, 9.0) * glint_strength * 0.35;
	float pulse = 0.16 * sin(TIME * 1.6 + p.y * 1.7 + p.x * 0.8);
	float foam = edge * smoothstep(0.42, 0.8, n + pulse) * foam_amount;
	foam += smoothstep(0.80, 0.94, n) * foam_amount * 0.30 * centre;
	if (rain_ripple > 0.001) {
		vec2 gp = p * 2.6;
		vec2 cell = floor(gp);
		float h = hash(cell);
		vec2 cpos = vec2(hash(cell + 17.0), hash(cell + 43.0)) * 0.6 + 0.2;
		float rphase = fract(TIME * 0.65 + h);
		float ring = smoothstep(0.07, 0.0,
			abs(length(fract(gp) - cpos) - rphase * 0.42)) * (1.0 - rphase);
		col.rgb = mix(col.rgb, vec3(0.92, 0.97, 1.0), ring * rain_ripple * 0.5);
		foam += ring * rain_ripple * 0.25;
	}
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
	col.rgb = mix(col.rgb, vec3(0.94, 0.97, 0.97), clamp(foam, 0.0, 1.0));
	ALBEDO = col.rgb;
	float alpha = clamp(mix(col.a, 0.97, ice_mask) + foam * 0.5
		- edge * 0.10, 0.0, 1.0);
	if (uv_mode == 0) {
		float r2 = length(wuv - 0.5) * 2.0;
		alpha *= 1.0 - smoothstep(0.76, 1.0, r2) * 0.97;
	}
	ALPHA = alpha;
	ROUGHNESS = mix(mix(0.06, 0.30, n), 0.5, ice_mask);
	SPECULAR = mix(0.7, 0.35, ice_mask);
	NORMAL_MAP = vec3(n1 - 0.5, n2 - 0.5, 1.0) * (0.35 * (1.0 - ice_mask))
		+ vec3(0.0, 0.0, 0.65);
}
"""

var _reel_mats: Dictionary = {}


## Reel A material for a WV preset kind: copies preset params, adds
## planar-reflection / flow-map strengths per body.
func reel_water_material(kind: String) -> ShaderMaterial:
	if _reel_mats.has(kind):
		return _reel_mats[kind]
	var src := WV.water_material(kind)
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = REEL_WATER_SHADER
	m.shader = sh
	for param in ["shallow_color", "deep_color", "sky_color", "flow_dir",
			"flow_speed", "wave_scale", "foam_amount",
			"reflection_strength", "caustic_strength", "glint_strength",
			"uv_mode"]:
		var v: Variant = src.get_shader_parameter(param)
		if v != null:
			m.set_shader_parameter(param, v)
	var planar: float = {"lake": 0.95, "river": 0.65, "pool": 0.40,
		"pond": 0.85}.get(kind, 0.6)
	var flow: float = {"lake": 0.55, "river": 1.15, "pool": 1.30,
		"pond": 0.35}.get(kind, 0.7)
	m.set_shader_parameter("planar_reflection_strength", planar)
	m.set_shader_parameter("flow_map_strength", flow)
	_reel_mats[kind] = m
	return m


var _mat_cache: Dictionary = {}


func _shader_mat(key: String, code: String) -> ShaderMaterial:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	_mat_cache[key] = m
	return m


func _soft_quad(size: float, tint: Color) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.albedo_texture = WV.texture("soft_dot")
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	quad.material = m
	return quad


func _disc(radius: float, mat: Material, segments: int = 36) -> MeshInstance3D:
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
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.mesh.surface_set_material(0, mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _rock(parent: Node, pos: Vector3, scale_v: Vector3, rot_y: float,
		tint: Color = Color(0.92, 0.90, 0.86)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 8
	sm.rings = 5
	sm.material = WV.rock_material(tint, 1.4)
	mi.mesh = sm
	mi.position = pos
	mi.scale = scale_v
	mi.rotation.y = rot_y
	parent.add_child(mi)
	return mi


# ------------------------------------------------------------ apply hooks --

## Swap Terrain's river ribbon onto the E2 river preset (flow scroll
## downstream, bank foam, whitecaps, sky reflection, rain rings).
func apply_river(river_mi: MeshInstance3D) -> MeshInstance3D:
	if river_mi and river_mi.mesh:
		river_mi.mesh.surface_set_material(0, reel_water_material("river"))
		river_mi.name = "RiverWater"
	return river_mi


## Lake disc already uses the lake preset via WV; call anyway so the
## coordinator has one obvious wiring point for both bodies.
func apply_lake(lake_mi: MeshInstance3D) -> MeshInstance3D:
	if lake_mi and lake_mi.mesh:
		lake_mi.mesh.surface_set_material(0, reel_water_material("lake"))
		lake_mi.name = "LakeWater"
	return lake_mi


## Register a round body for level/depth/current/ripple queries.
## kind: pond|pool|hotspring|puddle. Returns the body dictionary.
func register_body(centre: Vector3, radius: float, kind: String,
		current_dir: Vector3 = Vector3.ZERO,
		current_speed: float = 0.0) -> Dictionary:
	var body := {"centre": centre, "radius": radius, "kind": kind,
		"current_dir": current_dir, "current_speed": current_speed}
	_bodies.append(body)
	return body


# ---------------------------------------------------------------- builders --

## Everything authored: waterfall, hot spring, foam rocks, wet bands,
## reflections, ice patches, puddles, dragonflies, striders.
## Returns colliders [{pos, radius}] for rocks/cliff (main.gd format).
func build_all(parent: Node) -> Array:
	_ensure_pools()
	var colliders: Array = []
	colliders.append_array(build_waterfall(parent, WATERFALL_BASE,
		WATERFALL_FACING, 9.0, 4.6))
	colliders.append_array(build_hot_spring(parent,
		Vector3(HOT_SPRING_XZ.x, 0.0, HOT_SPRING_XZ.y), 4.2))
	colliders.append_array(build_foam_rocks(parent))
	build_wet_bands(parent)
	build_reflections(parent)
	build_ice_patches(parent)
	build_puddles(parent)
	build_dragonflies(parent, [
		Vector3(95, LAKE_WATER_Y, 318), Vector3(335, -1.15, -313),
		Vector3(HOT_SPRING_XZ.x, 0.4, HOT_SPRING_XZ.y),
		WATERFALL_BASE + Vector3(0, 0.6, 3.0)])
	build_striders(parent, Vector3(120, LAKE_WATER_Y, 345), 34.0, 8)
	build_striders(parent, Vector3(300, -0.9, -318), 10.0, 5)
	_built = true
	return colliders


## Cliff waterfall: rock stack + lip, two falling sheets, source
## stream, plunge foam pool, mist, spatial loop sound. base = pool
## centre at water level; facing = direction the water falls toward.
func build_waterfall(parent: Node, base: Vector3, facing: Vector3,
		height: float = 9.0, width: float = 4.6) -> Array:
	_ensure_pools()
	var root := Node3D.new()
	root.name = "Waterfall"
	root.position = base
	root.rotation.y = atan2(facing.x, facing.z)
	parent.add_child(root)
	var colliders: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	# Cliff rock stack behind the sheet (local -Z), staggered ledges.
	for i in 9:
		var t := float(i) / 8.0
		var y := lerpf(0.4, height + 1.2, t)
		var x := sin(t * 5.1) * width * 0.34 + rng.randf_range(-0.5, 0.5)
		var s := lerpf(width * 1.0, width * 0.62, t)
		_rock(root, Vector3(x, y, -1.7 - t * 1.6),
			Vector3(s, height * 0.20, s * 0.85), rng.randf() * TAU,
			Color(0.74, 0.76, 0.72))
	for side in [-1.0, 1.0]:  # flanking boulders frame the fall
		_rock(root, Vector3(side * width * 0.72, height * 0.34, -0.7),
			Vector3(width * 0.42, height * 0.42, width * 0.5),
			rng.randf() * TAU, Color(0.78, 0.80, 0.76))
		_rock(root, Vector3(side * width * 0.62, 0.3, 1.6),
			Vector3(1.3, 0.9, 1.2), rng.randf() * TAU)
		colliders.append({"pos": base + Vector3(side * width * 0.62, 0, 1.6)
			.rotated(Vector3.UP, root.rotation.y), "radius": 1.4})
	colliders.append({"pos": base - facing.normalized() * 2.4,
		"radius": width * 0.62})
	# Lip rock + source pool + stream strip feeding the fall.
	_rock(root, Vector3(0, height + 0.25, -1.9),
		Vector3(width * 0.66, 0.85, 2.3), 0.2, Color(0.80, 0.83, 0.78))
	var lip_pool := _disc(width * 0.42, reel_water_material("pond"))
	lip_pool.name = "WaterfallLipPool"
	lip_pool.position = Vector3(0, height + 0.38, -2.7)
	lip_pool.scale = Vector3(1.0, 1.0, 1.25)
	root.add_child(lip_pool)
	var stream := MeshInstance3D.new()
	stream.name = "WaterfallSourceStream"
	var sp := PlaneMesh.new()
	sp.size = Vector2(width * 0.52, 2.6)
	sp.material = reel_water_material("river")
	stream.mesh = sp
	stream.position = Vector3(0, height + 0.40, -1.45)
	stream.rotation.x = deg_to_rad(7.0)
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(stream)
	# Falling sheets (outer + inner parallax layer), bowed outward.
	for layer in 2:
		var sheet := MeshInstance3D.new()
		sheet.name = "WaterfallSheet" + str(layer)
		sheet.mesh = _fall_sheet_mesh(width * (1.0 - layer * 0.22),
			height, 0.55 + layer * 0.35)
		var mat := _shader_mat("fall", FALL_SHADER).duplicate() as ShaderMaterial
		mat.set_shader_parameter("speed", 2.6 + layer * 0.7)
		mat.set_shader_parameter("strength", 0.92 - layer * 0.30)
		mat.set_shader_parameter("turbulence", 1.0 - layer * 0.35)
		mat.set_shader_parameter("flow_map_strength", 1.0 + layer * 0.4)
		mat.render_priority = 4 + layer
		sheet.mesh.surface_set_material(0, mat)
		sheet.position = Vector3(0, height + 0.45, -0.25 - layer * 0.38)
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(sheet)
	# Plunge foam pool + collar + wet band.
	var pool := _disc(width * 1.05, reel_water_material("pool"))
	pool.name = "WaterfallFoamPool"
	pool.position = Vector3(0, 0.07, 0.9)
	pool.scale = Vector3(1.0, 1.0, 1.25)
	root.add_child(pool)
	WV.foam_collar(root, Vector3(0, 0.14, 0.9), width * 0.95, 1.3)
	WV.wet_shore_ring(root, Vector3(0, 0.03, 0.9), width * 1.12, 1.8)
	# Mist at the plunge base, drifting with the fall direction.
	var mist := _mist_emitter(width * 0.55, 18, 0.42)
	mist.name = "WaterfallMist"
	mist.position = Vector3(0, 0.5, 1.1)
	root.add_child(mist)
	# Reel A particle spray: ballistic droplets kicked up where the
	# sheet hits the plunge pool (distinct from the buoyant mist).
	var spray := _spray_emitter(width)
	spray.name = "WaterfallSpray"
	spray.position = Vector3(0, 0.25, 1.0)
	root.add_child(spray)
	# Spatial sound hook: looped river ambience, distance falloff.
	var player := AudioStreamPlayer3D.new()
	player.name = "WaterfallAudio"
	var stream_res: AudioStream = load(
		"res://assets/audio/ambience/amb_river.ogg")
	if stream_res is AudioStreamOggVorbis:
		# Shared ambience loop (AudioDirector loops the same file);
		# duplicating it leaks the playback at exit under dummy audio.
		(stream_res as AudioStreamOggVorbis).loop = true
	player.stream = stream_res
	player.position = Vector3(0, height * 0.35, 0.6)
	player.max_distance = 95.0
	player.unit_size = 6.0
	player.volume_db = -7.0
	root.add_child(player)
	player.play()
	var pool_centre := base + facing.normalized() * 0.9 + Vector3(0, 0.07, 0)
	_waterfall = {"root": root, "base": base, "pool": pool_centre,
		"radius": width * 1.1, "height": height, "mist": mist, "spray": spray,
		"audio": player, "facing": facing.normalized()}
	register_body(pool_centre, width * 1.1, "pool",
		facing.normalized(), 1.3)
	return colliders


func _fall_sheet_mesh(width: float, height: float, bow: float) -> ArrayMesh:
	var cols := 10
	var rows := 16
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for r in rows + 1:
		var t := float(r) / float(rows)  # 0 lip -> 1 pool
		var w := width * lerpf(0.82, 1.22, t)  # sheet widens as it falls
		var y := -height * t
		var z := bow * sin(t * PI * 0.62) + t * t * 0.9
		for c in cols + 1:
			var u := float(c) / float(cols)
			verts.append(Vector3((u - 0.5) * w, y, z))
			normals.append(Vector3(0, 0, 1))
			uvs.append(Vector2(u, t))
	for r in rows:
		for c in cols:
			var a := r * (cols + 1) + c
			var b := a + cols + 1
			indices.append_array(PackedInt32Array([a, b, a + 1,
				a + 1, b, b + 1]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	return _array_mesh(arrays)


func _array_mesh(arrays: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _mist_emitter(radius: float, amount: int, alpha: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 3.2
	p.preprocess = 3.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3(0.12, 1.0, 0.30)
	p.spread = 26.0
	p.gravity = Vector3(0.25, 0.35, 0.45)  # buoyant drift, no fall
	p.initial_velocity_min = 0.55
	p.initial_velocity_max = 1.15
	p.damping_min = 0.25
	p.damping_max = 0.5
	p.scale_amount_min = 0.35
	p.scale_amount_max = 0.72
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.94, 0.97, 0.98, alpha * 0.22))
	ramp.set_color(1, Color(0.94, 0.97, 0.98, 0.0))
	p.color_ramp = ramp
	p.mesh = _soft_quad(2.4, Color.WHITE)
	p.visibility_aabb = AABB(Vector3(-14, -4, -14), Vector3(28, 18, 28))
	return p


## Reel A falls spray: fast ballistic droplets, gravity arc, short
## life, small bright quads. One draw, distance-gated with the mist.
func _spray_emitter(width: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 56
	p.lifetime = 0.85
	p.preprocess = 0.85
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(width * 0.34, 0.12, 0.55)
	p.direction = Vector3(0.0, 1.0, 0.45)  # up + out with the fall
	p.spread = 34.0
	p.gravity = Vector3(0.0, -9.8, 0.0)
	p.initial_velocity_min = 2.6
	p.initial_velocity_max = 5.2
	p.damping_min = 0.4
	p.damping_max = 0.9
	p.scale_amount_min = 0.10
	p.scale_amount_max = 0.30
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.96, 0.99, 1.0, 0.80))
	ramp.set_color(1, Color(0.92, 0.97, 0.99, 0.0))
	p.color_ramp = ramp
	p.mesh = _soft_quad(0.55, Color.WHITE)
	p.visibility_aabb = AABB(Vector3(-10, -3, -10), Vector3(20, 14, 20))
	return p


## Generic steam vent (hot spring, geyser, bathhouse, dragon breath).
func steam_at(parent: Node, pos: Vector3, scale_v: float = 1.0) -> CPUParticles3D:
	var p := _mist_emitter(0.7 * scale_v, 8, 0.5)
	p.name = "SteamVent"
	p.position = pos
	p.direction = Vector3(0.08, 1.0, 0.05)
	p.gravity = Vector3(0.18, 0.55, 0.05)
	p.initial_velocity_min = 0.7 * scale_v
	p.initial_velocity_max = 1.3 * scale_v
	parent.add_child(p)
	return p


## Hot spring: milky pool, mineral crust, rock ring, steam, bubbles.
## centre.y is ignored — Y sampled from Terrain so it sits on shore.
func build_hot_spring(parent: Node, centre: Vector3,
		radius: float = 4.2) -> Array:
	_ensure_pools()
	var y := _ground_y(centre.x, centre.z, centre.y)
	var root := Node3D.new()
	root.name = "HotSpring"
	root.position = Vector3(centre.x, y + 0.10, centre.z)
	parent.add_child(root)
	var crust := _disc(radius * 1.28, WV.sand_material(
		Color(0.96, 0.90, 0.76), 5.0))
	crust.name = "MineralCrust"
	crust.position.y = 0.02
	root.add_child(crust)
	WV.wet_shore_ring(root, Vector3(0, 0.05, 0), radius, 1.5)
	var pool := _disc(radius, WV.water_material("hotspring"))
	pool.name = "HotSpringPool"
	pool.position.y = 0.14
	root.add_child(pool)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var colliders: Array = []
	for i in 11:
		var a := TAU * float(i) / 11.0 + rng.randf_range(-0.12, 0.12)
		var rp := Vector3(cos(a) * radius * 1.12, 0.28,
			sin(a) * radius * 1.12)
		var s := rng.randf_range(0.65, 1.15)
		_rock(root, rp, Vector3(s, s * 0.72, s), rng.randf() * TAU,
			Color(0.88, 0.84, 0.76))
		colliders.append({"pos": root.position + rp, "radius": s * 0.9})
	steam_at(root, Vector3(0, 0.35, 0), radius * 0.42)
	steam_at(root, Vector3(radius * 0.4, 0.3, radius * 0.25), radius * 0.3)
	_hot_spring = {"root": root, "centre": root.position + Vector3(0, 0.14, 0),
		"radius": radius}
	register_body(_hot_spring.centre, radius, "hotspring")
	return colliders


## Rocks in the river channel with foam collars + downstream streaks,
## spaced along the spline (skips the Millbrook bridge reach).
func build_foam_rocks(parent: Node, spacing_m: float = 52.0) -> Array:
	var samples := _samples()
	var root := Node3D.new()
	root.name = "RiverFoamRocks"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	var colliders: Array = []
	var next_at := 30.0
	for i in range(2, samples.size() - 2):
		var s: Dictionary = samples[i]
		if float(s.dist) < next_at:
			continue
		next_at = float(s.dist) + spacing_m * rng.randf_range(0.8, 1.3)
		var pos2: Vector2 = s.pos
		if pos2.distance_to(Vector2(335, -313)) < 26.0:
			continue  # keep the bridge/waterwheel reach clear
		var tangent: Vector2 = (samples[i + 1].pos - s.pos).normalized()
		var side := Vector2(-tangent.y, tangent.x)
		var lat := rng.randf_range(-0.55, 0.55) * float(s.half_w)
		var p2 := pos2 + side * lat
		var wy := float(s.water_y)
		var r := rng.randf_range(0.7, 1.5)
		_rock(root, Vector3(p2.x, wy + r * 0.18, p2.y),
			Vector3(r, r * 0.78, r * rng.randf_range(0.8, 1.2)),
			rng.randf() * TAU, Color(0.80, 0.82, 0.78))
		var rot_y := atan2(tangent.x, tangent.y)
		WV.foam_collar(root, Vector3(p2.x, wy + 0.06, p2.y), r * 1.55)
		var streak_pos := p2 + tangent * r * 2.6
		WV.foam_collar(root, Vector3(streak_pos.x, wy + 0.05, streak_pos.y),
			r * 1.15, 3.2, rot_y)  # elongated downstream foam trail
		colliders.append({"pos": Vector3(p2.x, wy, p2.y),
			"radius": r * 0.95})
	return colliders


## Wet bands: lake shore ring + alpha-faded ribbons along both river
## banks following the spline at water level.
func build_wet_bands(parent: Node) -> void:
	var root := Node3D.new()
	root.name = "WetBands"
	parent.add_child(root)
	WV.wet_shore_ring(root, Vector3(LAKE_CENTRE.x, LAKE_WATER_Y + 0.05,
		LAKE_CENTRE.y), LAKE_RADIUS * 0.90, 3.2)  # visible waterline, inside rim
	var samples := _samples()
	for sign_v in [-1.0, 1.0]:
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var uvs := PackedVector2Array()
		var indices := PackedInt32Array()
		var row := 0
		for i in range(0, samples.size(), 2):
			var s: Dictionary = samples[i]
			var j := mini(i + 1, samples.size() - 1)
			var tangent: Vector2 = (samples[j].pos - s.pos)
			if tangent.length() < 0.01:
				tangent = Vector2(1, 0)
			tangent = tangent.normalized()
			var side: Vector2 = Vector2(-tangent.y, tangent.x) * float(sign_v)
			var inner: Vector2 = s.pos + side * (float(s.half_w) + 0.2)
			var outer: Vector2 = s.pos + side * (float(s.half_w) + 2.3)
			var wy := float(s.water_y)
			verts.append(Vector3(inner.x, wy + 0.07, inner.y))
			verts.append(Vector3(outer.x, wy + 0.42, outer.y))
			normals.append(Vector3.UP)
			normals.append(Vector3.UP)
			uvs.append(Vector2(0.0, float(s.dist) * 0.1))
			uvs.append(Vector2(1.0, float(s.dist) * 0.1))
			if row > 0:
				var a := (row - 1) * 2
				indices.append_array(PackedInt32Array(
					[a, a + 2, a + 1, a + 1, a + 2, a + 3]))
			row += 1
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		var mi := MeshInstance3D.new()
		mi.name = "RiverWetBand"
		mi.mesh = _array_mesh(arrays)
		var mat := _shader_mat("wet_ribbon", WET_RIBBON_SHADER)
		mat.render_priority = 1
		mi.mesh.surface_set_material(0, mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


## Mirrored-tint blobs (shore trees/cliffs smeared into the water)
## + additive sun-glint lane across Mirror Lake.
func build_reflections(parent: Node) -> void:
	var root := Node3D.new()
	root.name = "WaterReflections"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 60606
	var tree_tint := Color(0.10, 0.20, 0.12, 0.30)
	var cliff_tint := Color(0.22, 0.20, 0.17, 0.26)
	for i in 16:  # lake tree-line reflections pointing to centre
		var a := TAU * float(i) / 16.0 + rng.randf_range(-0.1, 0.1)
		var r := LAKE_RADIUS * rng.randf_range(0.70, 0.85)
		var pos := Vector3(LAKE_CENTRE.x + cos(a) * r, LAKE_WATER_Y + 0.045,
			LAKE_CENTRE.y + sin(a) * r)
		WV.reflection_blob(root, pos, rng.randf_range(2.2, 4.2),
			tree_tint if i % 3 else cliff_tint,
			rng.randf_range(2.0, 3.4), atan2(-cos(a), -sin(a)))
	var samples := _samples()  # river bank reflections, sparse
	for i in range(4, samples.size() - 4, 9):
		var s: Dictionary = samples[i]
		var tangent: Vector2 = (samples[i + 1].pos - s.pos).normalized()
		var side := Vector2(-tangent.y, tangent.x)
		for sign_v in [-1.0, 1.0]:
			var p2: Vector2 = s.pos + side * sign_v * float(s.half_w) * 0.78
			WV.reflection_blob(root, Vector3(p2.x, float(s.water_y) + 0.04,
				p2.y), rng.randf_range(1.4, 2.4), tree_tint, 2.6,
				atan2(-side.x * sign_v, -side.y * sign_v))
	_glint = MeshInstance3D.new()
	_glint.name = "LakeSunGlint"
	var gp := PlaneMesh.new()
	gp.size = Vector2(13.0, LAKE_RADIUS * 1.55)
	var gmat := _shader_mat("glint", GLINT_SHADER)
	gmat.render_priority = 2
	gp.material = gmat
	_glint.mesh = gp
	_glint.position = Vector3(LAKE_CENTRE.x - 6.0, LAKE_WATER_Y + 0.06,
		LAKE_CENTRE.y)
	_glint.rotation.y = deg_to_rad(24.0)
	_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(_glint)


## Winter ice: cracked patches on the lake + river-bank edge sheets.
## Scale/visibility driven by season via update()/set_season().
func build_ice_patches(parent: Node) -> void:
	var root := Node3D.new()
	root.name = "IcePatches"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1212
	for i in 18:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * LAKE_RADIUS * 0.82
		var pos := Vector3(LAKE_CENTRE.x + cos(a) * r, LAKE_WATER_Y + 0.05,
			LAKE_CENTRE.y + sin(a) * r)
		var rad := rng.randf_range(2.6, 6.0)
		var patch := _disc(rad, WV.water_material("ice"))
		patch.name = "LakeIcePatch"
		patch.position = pos
		patch.rotation.y = rng.randf() * TAU
		patch.scale = Vector3(1.0, 1.0, rng.randf_range(0.55, 0.9))
		root.add_child(patch)
		_ice_patches.append({"node": patch, "pos": pos, "radius": rad,
			"base_scale": patch.scale})
	var samples := _samples()
	for i in range(3, samples.size() - 3, 7):
		var s: Dictionary = samples[i]
		var tangent: Vector2 = (samples[i + 1].pos - s.pos).normalized()
		var side := Vector2(-tangent.y, tangent.x)
		for sign_v in [-1.0, 1.0]:
			if rng.randf() < 0.35:
				continue  # patchy: current keeps gaps open
			var p2: Vector2 = s.pos + side * sign_v \
				* (float(s.half_w) - 0.7)
			var pos := Vector3(p2.x, float(s.water_y) + 0.05, p2.y)
			var rad := rng.randf_range(1.8, 3.2)
			var patch := _disc(rad, WV.water_material("ice"), 24)
			patch.name = "RiverIcePatch"
			patch.position = pos
			patch.rotation.y = atan2(tangent.x, tangent.y)
			patch.scale = Vector3(0.62, 1.0, 1.7)  # elongated along bank
			root.add_child(patch)
			_ice_patches.append({"node": patch, "pos": pos,
				"radius": rad * 1.4, "base_scale": patch.scale})
	_apply_ice_visual()


## Rain puddles on paths/plaza: near-mirror discs that grow with
## wetness and shrink as the ground dries (update()).
func build_puddles(parent: Node, spots: Array = PUDDLE_SPOTS) -> void:
	var root := Node3D.new()
	root.name = "Puddles"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90909
	for spot in spots:
		var xz: Vector2 = spot
		var y := _ground_y(xz.x, xz.y, 0.0)
		var rad := rng.randf_range(1.1, 2.3)
		var puddle := _disc(rad, WV.water_material("puddle"), 28)
		puddle.name = "Puddle"
		puddle.position = Vector3(xz.x, y + 0.045, xz.y)
		puddle.rotation.y = rng.randf() * TAU
		var base_scale := Vector3(1.0, 1.0, rng.randf_range(0.55, 0.85))
		puddle.scale = base_scale * 0.2
		puddle.visible = false
		root.add_child(puddle)
		_puddles.append({"node": puddle, "pos": puddle.position,
			"radius": rad, "base_scale": base_scale})
		register_body(puddle.position, rad, "puddle")


# ------------------------------------------------------------ ambient life --

## Dragonflies/skimmers: iridescent bodies + flapping wing pairs,
## darting and hovering over water; skids spawn surface ripples.
func build_dragonflies(parent: Node, centres: Array,
		per_centre: int = 6) -> void:
	_ensure_pools()
	var body_mesh := SphereMesh.new()
	body_mesh.radius = 0.055
	body_mesh.height = 0.11
	body_mesh.radial_segments = 6
	body_mesh.rings = 3
	var body_mat := StandardMaterial3D.new()
	body_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	body_mat.vertex_color_use_as_albedo = true
	body_mesh.material = body_mat
	var wing_mesh := PlaneMesh.new()
	wing_mesh.size = Vector2(0.36, 0.13)
	var wing_mat := StandardMaterial3D.new()
	wing_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wing_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wing_mat.albedo_color = Color(0.85, 0.94, 1.0, 0.42)
	wing_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wing_mesh.material = wing_mat
	var dfly_mmi := _make_mm(parent, body_mesh, MAX_DRAGONFLIES, true)
	dfly_mmi.name = "Dragonflies"
	_dfly_mm = dfly_mmi.multimesh
	_dfly_wing_l = _make_mm(parent, wing_mesh, MAX_DRAGONFLIES, false).multimesh
	_dfly_wing_r = _make_mm(parent, wing_mesh, MAX_DRAGONFLIES, false).multimesh
	var hues := [Color(0.10, 0.75, 0.80), Color(0.15, 0.45, 0.95),
		Color(0.95, 0.55, 0.15), Color(0.35, 0.85, 0.35)]
	var idx := 0
	for centre in centres:
		for k in per_centre:
			if idx >= MAX_DRAGONFLIES:
				break
			var c: Vector3 = centre
			var pos := c + Vector3(_rng.randf_range(-7, 7),
				_rng.randf_range(0.4, 1.6), _rng.randf_range(-7, 7))
			_dfly.append({"centre": c, "pos": pos, "target": pos,
				"vel": Vector3.ZERO, "phase": _rng.randf() * TAU,
				"hue": hues[idx % hues.size()], "state_t": _rng.randf() * 2.0,
				"skid": false})
			idx += 1


## Water striders: dark gliders that pause, dart, and ring the surface.
func build_striders(parent: Node, centre: Vector3, radius: float,
		count: int = 8) -> void:
	_ensure_pools()
	if _strider_mm == null:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.16, 0.13, 0.10, 0.92)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var strider_mmi := _make_mm(parent, _strider_mesh(mat),
			MAX_STRIDERS, false)
		strider_mmi.name = "WaterStriders"
		_strider_mm = strider_mmi.multimesh
	for k in count:
		if _striders.size() >= MAX_STRIDERS:
			break
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * radius
		var pos := centre + Vector3(cos(a) * r, 0.05, sin(a) * r)
		_striders.append({"centre": centre, "radius": radius, "pos": pos,
			"target": pos, "vel": Vector3.ZERO,
			"state_t": _rng.randf_range(0.5, 3.0), "yaw": _rng.randf() * TAU})


func _strider_mesh(mat: Material) -> ArrayMesh:
	# Body diamond + 4 splayed leg quads, flat on the surface.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quads := [
		[Vector3(0, 0, 0.30), Vector3(0.07, 0, 0), Vector3(0, 0, -0.34),
			Vector3(-0.07, 0, 0)],  # body
	]
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var hip := Vector3(sx * 0.05, 0, sz * 0.10)
			var foot := Vector3(sx * 0.42, -0.01, sz * 0.38)
			var perp := Vector3(sz * 0.016, 0, -sx * 0.016)
			quads.append([hip + perp, hip - perp, foot - perp, foot + perp])
	for q in quads:
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.add_vertex(q[idx])
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	return mesh


func _make_mm(parent: Node, mesh: Mesh, cap: int,
		use_colors: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = use_colors
	mm.mesh = mesh
	mm.instance_count = cap
	for i in cap:
		mm.set_instance_transform(i, Transform3D(
			Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0, -60, 0)))
		if use_colors:
			mm.set_instance_color(i, Color.WHITE)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-900, -20, -900), Vector3(1800, 60, 1800))
	parent.add_child(mmi)
	return mmi


# ------------------------------------------------------------------- pools --

func _ensure_pools() -> void:
	if _ring_mm != null:
		return
	# Ring annulus (unit radius), instance colour carries fade.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 28
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var pts := [
			Vector3(cos(a0) * 0.86, 0, sin(a0) * 0.86),
			Vector3(cos(a1) * 0.86, 0, sin(a1) * 0.86),
			Vector3(cos(a1), 0, sin(a1)),
			Vector3(cos(a0), 0, sin(a0))]
		for idx in [0, 2, 1, 0, 3, 2]:
			st.set_normal(Vector3.UP)
			st.add_vertex(pts[idx])
	var ring_mesh := st.commit()
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ring_mat.vertex_color_use_as_albedo = true
	ring_mat.albedo_color = Color.WHITE
	ring_mat.render_priority = 5
	ring_mesh.surface_set_material(0, ring_mat)
	var mmi := _make_mm(self, ring_mesh, MAX_RINGS, true)
	mmi.name = "RippleRings"
	_ring_mm = mmi.multimesh
	_ring_pos.resize(MAX_RINGS)
	_ring_age.resize(MAX_RINGS)
	_ring_life.resize(MAX_RINGS)
	_ring_max_r.resize(MAX_RINGS)
	_ring_col.resize(MAX_RINGS)
	for i in MAX_RINGS:
		_ring_life[i] = 0.0
		_ring_col[i] = Color.WHITE
	# Splash emitters.
	for i in SPLASH_POOL:
		var p := CPUParticles3D.new()
		p.name = "SplashPool"
		p.amount = 44
		p.lifetime = 0.7
		p.one_shot = true
		p.explosiveness = 0.92
		p.emitting = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.32
		p.direction = Vector3(0, 1, 0)
		p.spread = 42.0
		p.gravity = Vector3(0, -10.5, 0)
		p.initial_velocity_min = 1.6
		p.initial_velocity_max = 3.4
		p.scale_amount_min = 0.55
		p.scale_amount_max = 1.25
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.88, 0.96, 1.0, 0.9))
		ramp.set_color(1, Color(0.88, 0.96, 1.0, 0.0))
		p.color_ramp = ramp
		p.mesh = _soft_quad(0.30, Color.WHITE)
		p.visibility_aabb = AABB(Vector3(-6, -3, -6), Vector3(12, 9, 12))
		add_child(p)
		_splash_pool.append(p)
	# Underwater tint + caustics overlay.
	_uw_layer = CanvasLayer.new()
	_uw_layer.layer = 4
	_uw_layer.visible = false
	add_child(_uw_layer)
	_uw_rect = ColorRect.new()
	_uw_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_uw_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var uw_mat := _shader_mat("underwater", UNDERWATER_SHADER)
	_uw_rect.material = uw_mat
	_uw_layer.add_child(_uw_rect)


## Spawn one expanding ripple ring (rain/splash/wake/bubble/skid).
func spawn_ring(pos: Vector3, max_radius: float = 0.85,
		life: float = 1.15, col: Color = Color(0.92, 0.97, 1.0, 0.55)) -> void:
	_ensure_pools()
	var i := _ring_next
	_ring_next = (_ring_next + 1) % MAX_RINGS
	_ring_pos[i] = pos
	_ring_age[i] = 0.0
	_ring_life[i] = life
	_ring_max_r[i] = max_radius
	_ring_col[i] = col


## Splash burst + ring + sound hook at a surface point.
## strength ~0.4 wading step, 1.0 jump-in, 1.8 big fall.
func splash(pos: Vector3, strength: float = 1.0) -> void:
	_ensure_pools()
	var p: CPUParticles3D = _splash_pool[_splash_next]
	_splash_next = (_splash_next + 1) % SPLASH_POOL
	p.global_position = pos + Vector3(0, 0.08, 0)
	p.amount = clampi(int(26.0 + strength * 30.0), 12, 70)
	p.initial_velocity_min = 1.3 * strength
	p.initial_velocity_max = 3.2 * strength
	p.emission_sphere_radius = 0.22 + strength * 0.22
	p.restart()
	spawn_ring(pos + Vector3(0, 0.05, 0), 0.7 + strength * 0.9,
		1.0 + strength * 0.4, Color(0.94, 0.98, 1.0, 0.75))
	spawn_ring(pos + Vector3(0, 0.06, 0), 0.4 + strength * 0.5,
		0.75, Color(0.94, 0.98, 1.0, 0.6))
	if _audio and _audio.has_method("play_sfx"):
		_audio.call("play_sfx", "footstep_water",
			_rng.randf_range(0.85, 1.1), clampf(-9.0 + strength * 7.0,
			-12.0, 2.0))
	splashed.emit(pos, strength)


# ----------------------------------------------------------------- queries --

func _samples() -> Array:
	if _river_samples.is_empty():
		var t := _terrain_script()
		if t and t.has_method("river_samples"):
			_river_samples = t.call("river_samples")
	return _river_samples


## Nearest river sample: {index, dist, lateral, tangent, water_y, half_w}
func _river_near(pos: Vector3) -> Dictionary:
	var samples := _samples()
	if samples.is_empty():
		return {}
	var p := Vector2(pos.x, pos.z)
	var best_i := 0
	var best_d := INF
	var i := 0
	while i < samples.size():  # coarse stride, then refine
		var d: float = p.distance_squared_to(samples[i].pos)
		if d < best_d:
			best_d = d
			best_i = i
		i += 4
	for j in range(maxi(0, best_i - 4), mini(samples.size(), best_i + 5)):
		var d2: float = p.distance_squared_to(samples[j].pos)
		if d2 < best_d:
			best_d = d2
			best_i = j
	var s: Dictionary = samples[best_i]
	var a: Dictionary = samples[maxi(0, best_i - 1)]
	var b: Dictionary = samples[mini(samples.size() - 1, best_i + 1)]
	var tangent: Vector2 = (b.pos - a.pos)
	tangent = tangent.normalized() if tangent.length() > 0.01 \
		else Vector2(1, 0)
	var side := Vector2(-tangent.y, tangent.x)
	var rel: Vector2 = p - s.pos
	return {"index": best_i, "dist": sqrt(best_d),
		"lateral": rel.dot(side), "tangent": tangent,
		"water_y": float(s.water_y), "half_w": float(s.half_w),
		"gradient": (float(a.water_y) - float(b.water_y))
			/ maxf(a.pos.distance_to(b.pos), 1.0)}


## Water surface Y at pos, or -9999 when dry. Terrain river/lake
## plus registered bodies (pool/hot spring/puddles).
func water_level_at(pos: Vector3) -> float:
	var best := -9999.0
	var t := _terrain_script()
	if t and t.has_method("water_level_at"):
		best = float(t.call("water_level_at", pos.x, pos.z))
	for body in _bodies:
		var c: Vector3 = body.centre
		if Vector2(pos.x - c.x, pos.z - c.z).length() <= float(body.radius):
			if body.kind == "puddle" and _wetness < 0.04:
				continue
			best = maxf(best, c.y)
	return best


func depth_at(pos: Vector3) -> float:
	var wl := water_level_at(pos)
	if wl < -9000.0:
		return -1.0
	return wl - _ground_y(pos.x, pos.z, pos.y)


func is_in_water(pos: Vector3, margin: float = 0.0) -> bool:
	var wl := water_level_at(pos)
	return wl > -9000.0 and pos.y < wl + 0.55 + margin \
		and depth_at(pos) > 0.04


## Downstream flow direction (unit, XZ) or ZERO when not in a current.
func flow_direction_at(pos: Vector3) -> Vector3:
	var c := current_at(pos)
	return c.normalized() if c.length() > 0.01 else Vector3.ZERO


## Current push velocity (m/s) at pos: river downstream (centre-fast,
## faster on steeper gradient), gentle lake drift, plunge-pool push.
## Add to actor velocity (scaled) or integrate into position.
func current_at(pos: Vector3) -> Vector3:
	var push := Vector3.ZERO
	var near := _river_near(pos)
	if not near.is_empty():
		var half_w: float = near.half_w
		var lateral: float = absf(near.lateral)
		if lateral < half_w + 0.4 and pos.y < float(near.water_y) + 1.15:
			var profile := clampf(1.0 - pow(lateral / half_w, 2.0), 0.0, 1.0)
			var speed := (0.45 + profile * 1.05) \
				* (1.0 + clampf(float(near.gradient) * 22.0, 0.0, 0.8))
			speed *= 1.0 - _ice * 0.55  # winter: sluggish under ice
			var tan2: Vector2 = near.tangent
			push += Vector3(tan2.x, 0, tan2.y) * speed
	var lake_rel := Vector2(pos.x - LAKE_CENTRE.x, pos.z - LAKE_CENTRE.y)
	var lake_d := lake_rel.length()
	if lake_d < LAKE_RADIUS and pos.y < LAKE_WATER_Y + 1.15:
		# Slow circular drift + faint pull toward the north outlet.
		var circ := Vector2(-lake_rel.y, lake_rel.x).normalized() \
			if lake_d > 1.0 else Vector2.ZERO
		push += Vector3(circ.x, 0, circ.y) * 0.09 \
			+ Vector3(0, 0, -0.035)
	for body in _bodies:
		if float(body.current_speed) <= 0.0:
			continue
		var c: Vector3 = body.centre
		var rel := Vector3(pos.x - c.x, 0, pos.z - c.z)
		var d := rel.length()
		var r: float = body.radius
		if d < r and pos.y < c.y + 1.2:
			var away := rel.normalized() if d > 0.2 \
				else (body.current_dir as Vector3)
			push += away * float(body.current_speed) * (1.0 - d / r)
	return push


## Analytic surface height (level + waves) for swim/bob alignment.
func wave_height_at(pos: Vector3) -> float:
	var wl := water_level_at(pos)
	if wl < -9000.0:
		return wl
	var amp := 0.035
	var freq := 0.55
	var near := _river_near(pos)
	if not near.is_empty() and absf(near.lateral) < float(near.half_w):
		amp = 0.055
		freq = 0.9
	for body in _bodies:
		var c: Vector3 = body.centre
		if Vector2(pos.x - c.x, pos.z - c.z).length() <= float(body.radius):
			if body.kind == "pool":
				amp = 0.10
				freq = 1.7
			elif body.kind == "hotspring":
				amp = 0.02
				freq = 0.8
	return wl + sin(_time * 1.9 + pos.x * freq + pos.z * freq * 0.8) * amp \
		+ sin(_time * 2.7 - pos.z * freq * 1.3) * amp * 0.5


## Keep a node riding the surface (lily pads, buoys, crates, boats).
func register_bob(node: Node3D, offset_y: float = 0.05,
		amp: float = 1.0) -> void:
	_bobbers.append({"node": node, "offset": offset_y, "amp": amp})


## Slippery-ice query: 0..1 at pos (movement slide hook).
func ice_at(pos: Vector3) -> float:
	if _ice < 0.05:
		return 0.0
	for patch in _ice_patches:
		var p: Vector3 = patch.pos
		if Vector2(pos.x - p.x, pos.z - p.z).length() \
				<= float(patch.radius) and absf(pos.y - p.y) < 1.6:
			return _ice
	var lake_d := Vector2(pos.x - LAKE_CENTRE.x,
		pos.z - LAKE_CENTRE.y).length()
	if lake_d > LAKE_RADIUS * 0.78 and lake_d < LAKE_RADIUS * 1.02 \
			and absf(pos.y - LAKE_WATER_Y) < 1.6:
		return _ice * 0.8  # frozen lake rim
	return 0.0


# ----------------------------------------------------------------- setters --

func set_rain(amount01: float) -> void:
	_rain = clampf(amount01, 0.0, 1.0)
	WV.set_water_rain(_rain)
	for kind in _reel_mats:
		(_reel_mats[kind] as ShaderMaterial).set_shader_parameter(
			"rain_ripple", _rain)


func set_wetness(amount01: float) -> void:
	_wetness = clampf(amount01, 0.0, 1.0)
	_apply_puddle_visual()


func set_season(season: String) -> void:
	_season = season
	_ice_target = {"winter": 1.0, "autumn": 0.18, "spring": 0.22,
		"summer": 0.0}.get(season, 0.0)


## tod: 0 midnight, 0.5 noon (main.gd convention). Drives the fake
## sky-reflection colour on every water preset + glint strength.
func set_time_of_day(tod: float) -> void:
	_tod = tod
	var sky := _sky_color(tod)
	WV.apply_water_sky(sky)
	for kind in _reel_mats:
		(_reel_mats[kind] as ShaderMaterial).set_shader_parameter(
			"sky_color", sky)
	if _glint:
		var day := clampf(sin(tod * TAU - PI * 0.5) * 0.5 + 0.5, 0.0, 1.0)
		(_glint.mesh.material as ShaderMaterial) \
			.set_shader_parameter("strength", 0.08 + day * 0.5)


func _sky_color(tod: float) -> Color:
	var night := Color(0.10, 0.16, 0.28)
	var dawn := Color(0.98, 0.62, 0.42)
	var noon := Color(0.55, 0.74, 0.90)
	var dusk := Color(0.92, 0.52, 0.38)
	if tod < 0.25:
		return night.lerp(dawn, smoothstep(0.16, 0.27, tod))
	if tod < 0.5:
		return dawn.lerp(noon, smoothstep(0.27, 0.42, tod))
	if tod < 0.75:
		return noon.lerp(dusk, smoothstep(0.60, 0.73, tod))
	return dusk.lerp(night, smoothstep(0.73, 0.86, tod))


func _apply_puddle_visual() -> void:
	for puddle in _puddles:
		var node: MeshInstance3D = puddle.node
		var k := 0.22 + 0.78 * _wetness
		node.scale = (puddle.base_scale as Vector3) * k
		node.visible = _wetness > 0.04


func _apply_ice_visual() -> void:
	WV.set_water_ice(_ice)
	var ice_scale := {"lake": 0.55, "river": 0.16, "pool": 0.05,
		"pond": 0.8}
	for kind in _reel_mats:
		(_reel_mats[kind] as ShaderMaterial).set_shader_parameter(
			"ice_amount", _ice * float(ice_scale.get(kind, 0.3)))
	for patch in _ice_patches:
		var node: MeshInstance3D = patch.node
		node.visible = _ice > 0.03
		node.scale = (patch.base_scale as Vector3) \
			* (0.35 + 0.65 * _ice)


# ------------------------------------------------------------------ update --

## Per-frame driver. focus = player pos (rain rings, audio, life).
## actor_vel used for splash strength + wading wake.
func update(delta: float, focus: Vector3, actor_vel: Vector3 = Vector3.ZERO,
		rain01: float = -1.0, season: String = "",
		tod: float = -1.0) -> void:
	_ensure_pools()
	_time += delta
	if rain01 >= 0.0 and absf(rain01 - _rain) > 0.01:
		set_rain(rain01)
	if season != "" and season != _season:
		set_season(season)
	if tod >= 0.0 and absf(tod - _tod) > 0.004:
		set_time_of_day(tod)
	# Wetness: rain soaks fast, ground dries over ~3 minutes.
	if _rain > 0.02:
		_wetness = clampf(_wetness + _rain * delta / 22.0, 0.0, 1.0)
	else:
		_wetness = clampf(_wetness - delta / 180.0, 0.0, 1.0)
	_apply_puddle_visual()
	# Freeze/thaw is slow (season change reads as weather, not a pop).
	if absf(_ice - _ice_target) > 0.001:
		_ice = move_toward(_ice, _ice_target, delta / 45.0)
		_apply_ice_visual()
	# Clamp simulation step: a hitch (or a test's 50 s season jump)
	# must not explode the dragonfly spring / ring ages.
	var step := minf(delta, 0.05)
	_update_actor(step, focus, actor_vel)
	_update_rain_rings(step, focus)
	_update_ambient_rings(step, focus)
	_update_rings(step)
	_update_life(step, focus)
	_update_bobbers()
	_update_underwater(step)


func _update_actor(delta: float, pos: Vector3, vel: Vector3) -> void:
	var wl := water_level_at(pos)
	var depth := depth_at(pos)
	var wet := wl > -9000.0 and depth > 0.10 and pos.y < wl + 0.6
	if wet and not _actor_wet:
		var strength := clampf(0.55 + absf(vel.y) * 0.16
			+ Vector2(vel.x, vel.z).length() * 0.05, 0.5, 1.9)
		splash(Vector3(pos.x, wl, pos.z), strength)
		entered_water.emit(pos)
	elif not wet and _actor_wet and wl > -9000.0 and depth > 0.05:
		splash(Vector3(pos.x, wl, pos.z), 0.65)
		exited_water.emit(pos)
	elif not wet and _actor_wet:
		exited_water.emit(pos)
	_actor_wet = wet
	if wet:  # wading wake: rings + mini splashes at stride rate
		var speed := Vector2(vel.x, vel.z).length()
		_wake_acc -= delta * speed
		if speed > 1.1 and _wake_acc <= 0.0:
			_wake_acc = 1.35
			spawn_ring(Vector3(pos.x, wl + 0.05, pos.z),
				0.55 + speed * 0.10, 1.05,
				Color(0.93, 0.97, 1.0, 0.5))
			if depth > 0.28:
				splash(Vector3(pos.x, wl, pos.z),
					clampf(speed * 0.09, 0.3, 0.8))


func _update_rain_rings(delta: float, focus: Vector3) -> void:
	if _rain < 0.03:
		return
	_rain_acc += delta * 30.0 * _rain
	while _rain_acc >= 1.0:
		_rain_acc -= 1.0
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * 17.0
		var p := focus + Vector3(cos(a) * r, 0, sin(a) * r)
		var wl := water_level_at(p)
		if wl > -9000.0 and depth_at(p) > 0.03:
			spawn_ring(Vector3(p.x, wl + 0.05, p.z),
				_rng.randf_range(0.35, 0.7), _rng.randf_range(0.8, 1.3),
				Color(0.92, 0.97, 1.0, 0.5))
		elif _wetness > 0.15:  # rings in nearby puddles instead
			for puddle in _puddles:
				var pp: Vector3 = puddle.pos
				if pp.distance_to(focus) < 26.0 and _rng.randf() < 0.5:
					var off := Vector3(_rng.randf_range(-0.6, 0.6), 0.05,
						_rng.randf_range(-0.6, 0.6)) \
						* float(puddle.radius)
					spawn_ring(pp + off, 0.32, 0.9,
						Color(0.92, 0.97, 1.0, 0.55))
					break


func _update_ambient_rings(delta: float, focus: Vector3) -> void:
	if not _waterfall.is_empty():
		var pool: Vector3 = _waterfall.pool
		if pool.distance_to(focus) < 70.0:
			_pool_ring_acc += delta * 3.2
			while _pool_ring_acc >= 1.0:
				_pool_ring_acc -= 1.0
				var a := _rng.randf() * TAU
				var r := sqrt(_rng.randf()) * float(_waterfall.radius) * 0.8
				spawn_ring(pool + Vector3(cos(a) * r, 0.10, sin(a) * r),
					_rng.randf_range(0.8, 1.7), 1.5,
					Color(0.96, 0.99, 1.0, 0.65))
	if not _hot_spring.is_empty():
		var c: Vector3 = _hot_spring.centre
		if c.distance_to(focus) < 55.0:
			_bubble_acc += delta * 2.4
			while _bubble_acc >= 1.0:
				_bubble_acc -= 1.0
				var a := _rng.randf() * TAU
				var r := sqrt(_rng.randf()) * float(_hot_spring.radius) * 0.75
				spawn_ring(c + Vector3(cos(a) * r, 0.06, sin(a) * r),
					_rng.randf_range(0.25, 0.55), 1.1,
					Color(0.90, 1.0, 0.98, 0.6))


func _update_rings(delta: float) -> void:
	_ring_alive = 0
	for i in MAX_RINGS:
		if _ring_life[i] <= 0.0:
			continue
		_ring_age[i] += delta
		var t := _ring_age[i] / _ring_life[i]
		if t >= 1.0:
			_ring_life[i] = 0.0
			_ring_mm.set_instance_transform(i, Transform3D(
				Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0, -60, 0)))
			continue
		_ring_alive += 1
		var r := _ring_max_r[i] * (0.18 + 0.82 * sqrt(t))
		_ring_mm.set_instance_transform(i, Transform3D(
			Basis.IDENTITY.scaled(Vector3(r, 1.0, r)), _ring_pos[i]))
		var col: Color = _ring_col[i]
		col.a *= (1.0 - t) * smoothstep(0.0, 0.12, t)
		_ring_mm.set_instance_color(i, col)


func _update_life(delta: float, focus: Vector3) -> void:
	# Dragonflies: dart between hover points, occasional surface skid.
	if _dfly_mm:
		for i in _dfly.size():
			var d: Dictionary = _dfly[i]
			var pos: Vector3 = d.pos
			var centre: Vector3 = d.centre
			d.state_t = float(d.state_t) - delta
			if float(d.state_t) <= 0.0:
				d.state_t = _rng.randf_range(0.7, 2.4)
				d.skid = _rng.randf() < 0.22
				var wl := water_level_at(centre)
				var base_y := wl if wl > -9000.0 else centre.y
				d.target = centre + Vector3(_rng.randf_range(-9, 9),
					(base_y - centre.y) + (0.12 if d.skid
						else _rng.randf_range(0.4, 2.0)),
					_rng.randf_range(-9, 9))
			var to: Vector3 = d.target - pos
			var vel: Vector3 = d.vel
			vel += (to * 6.0 - vel * 3.2) * delta
			pos += vel * delta
			pos.y += sin(_time * 7.0 + float(d.phase)) * delta * 0.35
			d.pos = pos
			d.vel = vel
			if d.skid and to.length() < 0.7:
				var wl2 := water_level_at(pos)
				if wl2 > -9000.0:
					spawn_ring(Vector3(pos.x, wl2 + 0.05, pos.z),
						0.5, 0.95, Color(0.93, 0.98, 1.0, 0.55))
				d.skid = false
				d.state_t = 0.05
			var yaw := atan2(vel.x, vel.z) if vel.length() > 0.2 else 0.0
			var basis := Basis(Vector3.UP, yaw) \
				.scaled(Vector3(1.0, 0.75, 3.4))
			_dfly_mm.set_instance_transform(i, Transform3D(basis, pos))
			_dfly_mm.set_instance_color(i, d.hue)
			var flap := sin(_time * 46.0 + float(d.phase)) * 0.85
			var fwd := Vector3(sin(yaw), 0, cos(yaw))
			var right := Vector3(fwd.z, 0, -fwd.x)
			for side in 2:
				var sgn := -1.0 if side == 0 else 1.0
				var wb := Basis(Vector3.UP, yaw) \
					* Basis(Vector3(0, 0, 1), sgn * flap)
				var wp := pos + right * sgn * 0.21 + Vector3(0, 0.04, 0)
				var mm := _dfly_wing_l if side == 0 else _dfly_wing_r
				mm.set_instance_transform(i, Transform3D(wb, wp))
	# Striders: pause, then dart across the surface leaving a ring.
	if _strider_mm:
		for i in _striders.size():
			var s: Dictionary = _striders[i]
			var pos: Vector3 = s.pos
			s.state_t = float(s.state_t) - delta
			var to: Vector3 = s.target - pos
			if to.length() > 0.15:
				var step := to.normalized() * minf(delta * 3.4, to.length())
				pos += step
				s.yaw = atan2(step.x, step.z)
			elif float(s.state_t) <= 0.0:
				s.state_t = _rng.randf_range(0.8, 3.2)
				var c: Vector3 = s.centre
				var a := _rng.randf() * TAU
				var r := sqrt(_rng.randf()) * float(s.radius)
				s.target = Vector3(c.x + cos(a) * r, pos.y,
					c.z + sin(a) * r)
				spawn_ring(pos + Vector3(0, 0.03, 0), 0.42, 0.9,
					Color(0.92, 0.97, 1.0, 0.45))
			s.pos = pos
			_strider_mm.set_instance_transform(i, Transform3D(
				Basis(Vector3.UP, float(s.yaw)), pos))
	# Waterfall mist/audio only near the player (budget + sanity).
	if not _waterfall.is_empty():
		var near := (_waterfall.base as Vector3).distance_to(focus) < 110.0
		(_waterfall.mist as CPUParticles3D).emitting = near
		(_waterfall.spray as CPUParticles3D).emitting = near
		var audio := _waterfall.audio as AudioStreamPlayer3D
		if near and not audio.playing:
			audio.play()
		elif not near and audio.playing:
			audio.stop()


func _update_bobbers() -> void:
	for b in _bobbers:
		var node: Node3D = b.node
		if not is_instance_valid(node):
			continue
		var wl := wave_height_at(node.global_position)
		if wl > -9000.0:
			node.global_position.y = wl + float(b.offset) * float(b.amp)


func _update_underwater(delta: float) -> void:
	var target := 0.0
	if _camera:
		var cam_pos := _camera.global_position
		var wl := water_level_at(cam_pos)
		if wl > -9000.0 and cam_pos.y < wl - 0.04:
			target = clampf(0.45 + (wl - cam_pos.y) * 0.35, 0.45, 1.0)
	_uw_strength = move_toward(_uw_strength, target, delta * 2.6)
	var on := _uw_strength > 0.02
	_uw_layer.visible = on
	if on:
		(_uw_rect.material as ShaderMaterial) \
			.set_shader_parameter("strength", _uw_strength)
	if on != _uw_on:
		_uw_on = on
		if _environment:
			if on:
				_saved_fog = {"density": _environment.fog_density,
					"color": _environment.fog_light_color,
					"enabled": _environment.fog_enabled}
				_environment.fog_enabled = true
				_environment.fog_density = 0.045
				_environment.fog_light_color = Color(0.05, 0.30, 0.36)
			elif not _saved_fog.is_empty():
				_environment.fog_density = _saved_fog.density
				_environment.fog_light_color = _saved_fog.color
				_environment.fog_enabled = _saved_fog.enabled
		underwater_changed.emit(on)


## Manual underwater override (cutscenes / dive camera without setup).
func set_underwater(on: bool, strength: float = 0.85) -> void:
	_ensure_pools()
	_uw_strength = strength if on else 0.0
	_uw_layer.visible = on
	(_uw_rect.material as ShaderMaterial) \
		.set_shader_parameter("strength", _uw_strength)
	if on != _uw_on:
		_uw_on = on
		underwater_changed.emit(on)


func stats() -> Dictionary:
	return {"features": feature_list().size(), "bodies": _bodies.size(),
		"puddles": _puddles.size(), "ice_patches": _ice_patches.size(),
		"dragonflies": _dfly.size(), "striders": _striders.size(),
		"rings_alive": _ring_alive, "wetness": _wetness, "ice": _ice,
		"rain": _rain, "built": _built,
		"waterfall": not _waterfall.is_empty(),
		"hot_spring": not _hot_spring.is_empty()}
