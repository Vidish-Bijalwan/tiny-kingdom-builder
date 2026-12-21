extends Node3D
## Lane T3 (night round 4) — traversal & transport.
##
## Climbing (stamina) · glider (+updrafts) · swimming depth tiers /
## breath / dive · mounts (horse gait/energy helpers + rowboat + horse
## cart) · fast-travel shrines (attune to unlock, distance gold cost) ·
## grapple anchor points.
##
## Split of duties, same pattern as dungeon.gd / economy_depth.gd:
## this module owns the DATA, the pure rules (static, unit-tested
## headless), the world visuals (shrines, climb cliffs, anchors,
## updrafts, boat, cart, glider wing, rope) and its HUD chip / travel
## panel. main.gd owns the player: it polls the rules inside
## _update_player, moves the player, spends stamina/gold and routes
## [E]/[V]/[X]/[H] here. No main.gd types are referenced, so the test
## scene can build the whole module against a flat ground callable.
##
## Controls (wired in main.gd):
##   Climb   walk into a glowing-handhold cliff holding W to attach;
##           W/S up/down, A/D traverse, Shift climb fast (more drain),
##           Space leap off, reach the top to mantle onto the ledge.
##   Glider  V (or hold Space while falling) deploy/stow; W dive,
##           S flare, A/D bank. Stamina drains; updrafts refill it.
##   Swim    depth tiers wading/swimming/deep; Shift sprint-swim,
##           Ctrl/C dive under, Space surface / leap out at shore.
##           Breath drains submerged; empty breath = drowning ticks.
##   Horse   H whistle (horse trots to you) / mount / dismount;
##           gallop drains horse energy, grazing restores it.
##   Boat    E board/alight at the Lakeside dock; W row, S brake/
##           reverse, A/D rudder. Beaches in the shallows.
##   Cart    E board/alight; W drive, S brake/reverse, A/D steer.
##   Shrine  E attune (unlock, free, +XP, heal) then E opens travel;
##           cost = 5 + distance * 0.04 gold, rounded up.
##   Grapple X fires at the highlighted anchor in range/cone; X or
##           Space lets go with a boost.

# ------------------------------------------------------------------ data --

const SHRINE_DEFS := [
	{"id": "emberfall", "name": "Emberfall Shrine", "pos": Vector2(-11, 26)},
	{"id": "wheatmere", "name": "Wheatmere Shrine", "pos": Vector2(186, 146)},
	{"id": "pinehollow", "name": "Pinehollow Shrine", "pos": Vector2(-256, -186)},
	{"id": "millbrook", "name": "Millbrook Shrine", "pos": Vector2(326, -266)},
	{"id": "aurelion", "name": "Aurelion Shrine", "pos": Vector2(-421, 321)},
	{"id": "lakeside", "name": "Lakeside Shrine", "pos": Vector2(96, 290)},
]

## normal = outward face direction (toward the approaching climber).
const CLIMB_DEFS := [
	{"id": "watch_rock", "name": "Emberfall Watch Rock",
		"pos": Vector2(46, -30), "normal": Vector3(-0.29, 0, 0.96),
		"width": 11.0, "height": 9.0},
	{"id": "hollow_pine", "name": "Hollow Pine Climb",
		"pos": Vector2(-248, -178), "normal": Vector3(0.6, 0, 0.8),
		"width": 9.0, "height": 12.0},
	{"id": "millbrook_falls", "name": "Millbrook Falls Cliff",
		"pos": Vector2(318, -252), "normal": Vector3(-0.7, 0, 0.71),
		"width": 10.0, "height": 11.0},
	{"id": "aurelion_wall", "name": "Aurelion Palace Wall",
		"pos": Vector2(-406, 306), "normal": Vector3(0.8, 0, -0.6),
		"width": 12.0, "height": 14.0},
]

const GRAPPLE_DEFS := [
	{"id": "clock_tower", "name": "Clock Tower Anchor", "pos": Vector3(-26, 15.5, -13)},
	{"id": "watch_rock", "name": "Watch Rock Anchor", "pos": Vector3(46, 12.5, -26)},
	{"id": "temple", "name": "Verdant Temple Anchor", "pos": Vector3(-150, 13, -350)},
	{"id": "hollow_pine", "name": "Hollow Pine Anchor", "pos": Vector3(-265, 19, -188)},
	{"id": "millbrook", "name": "Millbrook Anchor", "pos": Vector3(335, 15, -266)},
	{"id": "world_tree", "name": "World-Tree Anchor", "pos": Vector3(112, 29, -410)},
	{"id": "ruined_tower", "name": "Ruined Tower Anchor", "pos": Vector3(520, 29, 112)},
	{"id": "aurelion", "name": "Aurelion Anchor", "pos": Vector3(-418, 23, 316)},
	{"id": "lake_mast", "name": "Lake Mast Anchor", "pos": Vector3(120, 10, 345)},
]

const UPDRAFT_DEFS := [
	{"id": "lake_thermal", "pos": Vector2(120, 345), "radius": 17.0, "height": 42.0},
	{"id": "watch_rock", "pos": Vector2(46, -30), "radius": 11.0, "height": 30.0},
	{"id": "millbrook_falls", "pos": Vector2(335, -275), "radius": 12.0, "height": 34.0},
	{"id": "world_tree", "pos": Vector2(120, -420), "radius": 15.0, "height": 44.0},
]

const BOAT_START := Vector3(120, 0, 311)   # Lakeside dock, lake north shore
const BOAT_HEADING := 0.0                  # bow +Z, into the lake (centre z=345)
const CART_STARTS := [
	{"id": "emberfall_cart", "pos": Vector3(21, 0, 40), "heading": PI * 0.5},
	{"id": "wheatmere_cart", "pos": Vector3(206, 0, 166), "heading": -PI * 0.5},
]

# ------------------------------------------------------------- rule tuning --

const CLIMB_ATTACH_DIST := 1.9     # max plane distance to grab on
const CLIMB_OFFSET := 0.62         # body distance from the face plane
const CLIMB_SPEED := 2.1           # m/s vertical / traverse
const CLIMB_FAST_MULT := 1.65
const CLIMB_LEAP_COST := 12.0
const GLIDE_MIN_HEIGHT := 2.4      # metres above ground to deploy
const GLIDE_CRUISE := 11.0
const GLIDE_MIN_SPEED := 6.5       # stall floor
const GLIDE_MAX_SPEED := 19.0
const GLIDE_SINK := 1.55
const GLIDE_DRAIN := 7.0           # stamina / s
const UPDRAFT_LIFT := 3.6
const SWIM_WADE_DEPTH := 0.55
const SWIM_DEEP_DEPTH := 1.45
const BREATH_MAX := 100.0
const BREATH_DRAIN := 11.0         # /s submerged (~9 s of air)
const BREATH_REFILL := 45.0
const DROWN_DPS := 6.0
const GRAPPLE_RANGE := 38.0
const GRAPPLE_COST := 10.0
const GRAPPLE_PULL_SPEED := 16.0
const GRAPPLE_COOLDOWN := 0.8
const SHRINE_BASE_COST := 5
const SHRINE_COST_PER_M := 0.04
const ATTUNE_XP := 25

# ------------------------------------------------------------ pure rules --

## Stamina/s while climbing. Hanging still is cheap, moving costs,
## Shift-climbing fast costs a lot; steeper faces (steep01) tax all.
static func climb_drain(moving: bool, fast: bool, steep01: float = 0.5) -> float:
	var base := 3.5 if not moving else (17.0 if fast else 8.5)
	return base * (0.8 + 0.6 * clampf(steep01, 0.0, 1.0))


## Face-local coordinates of a world point: x = lateral metres from
## centre, y = height above the face base. Plane distance is separate.
static func climb_local(face: Dictionary, pos: Vector3) -> Vector2:
	var rel: Vector3 = pos - face.origin
	return Vector2(rel.dot(face.tangent), rel.y)


static func climb_plane_dist(face: Dictionary, pos: Vector3) -> float:
	return (pos - face.origin).dot(face.normal)


## World point on the face at (lateral, height), offset out by the
## body distance so the model hugs the rock without clipping it.
static func climb_world(face: Dictionary, lateral: float, height: float) -> Vector3:
	return face.origin + face.tangent * lateral \
		+ Vector3(0, height, 0) + face.normal * CLIMB_OFFSET


## Can the player grab this face from pos? Inside the width, below the
## top, on the front side and close to the plane.
static func can_attach(face: Dictionary, pos: Vector3) -> bool:
	var local := climb_local(face, pos)
	var dist := climb_plane_dist(face, pos)
	return absf(local.x) <= float(face.width) * 0.5 \
		and local.y >= -0.6 and local.y <= float(face.height) - 0.4 \
		and dist >= -0.4 and dist <= CLIMB_ATTACH_DIST


## One glider step. pitch_input: +1 dive (W), -1 flare (S).
## Returns {speed, sink (positive = descending), drain}.
static func glide_step(speed: float, pitch_input: float,
		in_updraft: bool, delta: float) -> Dictionary:
	var target := GLIDE_CRUISE + pitch_input * 6.0
	var new_speed := move_toward(speed, target, delta * 5.0)
	new_speed = clampf(new_speed, GLIDE_MIN_SPEED, GLIDE_MAX_SPEED)
	var sink := GLIDE_SINK + pitch_input * 1.7
	if new_speed <= GLIDE_MIN_SPEED + 0.4 and pitch_input < 0.0:
		sink += 1.6  # flaring at stall speed drops you
	if in_updraft:
		sink -= UPDRAFT_LIFT
	return {"speed": new_speed, "sink": sink,
		"drain": 0.0 if in_updraft else GLIDE_DRAIN}


static func swim_tier(depth: float) -> String:
	if depth <= 0.06:
		return "dry"
	if depth < SWIM_WADE_DEPTH:
		return "wading"
	if depth < SWIM_DEEP_DEPTH:
		return "swimming"
	return "deep"


static func swim_speed_factor(depth: float, sprinting: bool) -> float:
	match swim_tier(depth):
		"wading":
			return 0.72
		"swimming":
			return 0.62 if sprinting else 0.5
		"deep":
			return 0.55 if sprinting else 0.42
	return 1.0


## Extra stamina/s for swimming (on top of any sprint drain main does).
static func swim_drain(depth: float, sprinting: bool, submerged: bool) -> float:
	var drain := 0.0
	if swim_tier(depth) == "deep":
		drain += 3.0
	if sprinting and depth >= SWIM_WADE_DEPTH:
		drain += 6.0
	if submerged:
		drain += 2.0
	return drain


## Breath step: returns {breath, drowning}.
static func breath_step(breath: float, submerged: bool, delta: float) -> Dictionary:
	var b := breath + (-BREATH_DRAIN if submerged else BREATH_REFILL) * delta
	b = clampf(b, 0.0, BREATH_MAX)
	return {"breath": b, "drowning": submerged and b <= 0.0}


static func shrine_cost(from_pos: Vector3, to_pos: Vector3) -> int:
	var d := Vector2(from_pos.x, from_pos.z).distance_to(
		Vector2(to_pos.x, to_pos.z))
	return SHRINE_BASE_COST + int(ceil(d * SHRINE_COST_PER_M))


## {ok, msg} gate for one fast-travel hop.
static func can_travel(gold: int, cost: int, dest_unlocked: bool,
		same_shrine: bool) -> Dictionary:
	if same_shrine:
		return {"ok": false, "msg": "You are already at this shrine."}
	if not dest_unlocked:
		return {"ok": false,
			"msg": "That shrine is dormant — attune it in person first."}
	if gold < cost:
		return {"ok": false,
			"msg": "Fast travel costs %d gold — you carry %d." % [cost, gold]}
	return {"ok": true, "msg": ""}


## Best grapple anchor index from `points` (Array of Vector3), or -1.
## In range, above the player, and inside the view cone (dot > 0.3);
## scored by distance with a bonus for centred anchors.
static func grapple_pick(points: Array, pos: Vector3, forward: Vector3,
		max_dist: float = GRAPPLE_RANGE) -> int:
	var best := -1
	var best_score := INF
	var fwd := forward.normalized()
	for i in points.size():
		var p: Vector3 = points[i]
		var to := p - pos
		var dist := to.length()
		if dist > max_dist or dist < 2.5 or p.y < pos.y + 1.8:
			continue
		var dot := to.normalized().dot(fwd)
		if dot < 0.3:
			continue
		var score := dist - dot * 9.0
		if score < best_score:
			best_score = score
			best = i
	return best


## Vehicle speed step. throttle +1/-1/0, brake held. kind boat|cart.
## grade = rise/run ahead (cart only; boats pass 0). shallow01 = how
## beached a boat is (0 floating, 1 hard aground).
static func vehicle_step(speed: float, throttle: float, brake: bool,
		kind: String, delta: float, grade: float = 0.0,
		shallow01: float = 0.0) -> float:
	var max_fwd := 8.5 if kind == "boat" else 7.5
	var max_rev := 2.2 if kind == "boat" else 2.6
	var accel := 2.6 if kind == "boat" else 3.4
	var drag := 0.55 if kind == "boat" else 0.9
	if brake:
		speed = move_toward(speed, 0.0, delta * 6.0)
	elif throttle != 0.0:
		speed += throttle * accel * delta
	speed = move_toward(speed, 0.0, delta * drag * absf(speed) * 0.22)
	if kind == "cart":
		speed -= grade * 7.0 * delta  # hills bite; downhill rolls
	if kind == "boat" and shallow01 > 0.0:
		speed = move_toward(speed, 0.0, delta * 9.0 * shallow01)
	return clampf(speed, -max_rev, max_fwd)


## Horse gait from ground speed: name, energy/s (+ = regen), leg
## swing frequency/amp multipliers for the procedural animation.
static func horse_gait(speed: float) -> Dictionary:
	if speed < 0.4:
		return {"name": "idle", "energy": 6.0, "freq": 0.0, "amp": 0.0}
	if speed < 3.2:
		return {"name": "walk", "energy": 1.5, "freq": 1.5, "amp": 0.42}
	if speed < 8.0:
		return {"name": "trot", "energy": -2.5, "freq": 2.3, "amp": 0.62}
	return {"name": "gallop", "energy": -7.0, "freq": 1.9, "amp": 0.95}


# ------------------------------------------------------------- instance --

var shrines: Array = []        # def + {pos3, unlocked, crystal, beam, light}
var climb_faces: Array = []    # def + {origin, normal, tangent, top_pos}
var grapple_points: Array = [] # def + {ring, mat, core}
var updrafts: Array = []       # def + {centre, rings: []}
var vehicles: Array = []       # {kind, id, name, node, heading, speed, ...}
var colliders: Array = []      # {pos, radius, climb_id?} for main
var built := false
var _elapsed := 0.0
var _mat_cache := {}
var _rope: MeshInstance3D
var _hud_panel: PanelContainer
var _hud_label: Label
var _breath_bg: ColorRect
var _breath_fill: ColorRect
var _underwater: ColorRect
var _travel_layer: CanvasLayer
var highlight_grapple := -1    # index main wants lit (valid target)


func _mat(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	m.metallic_specular = 0.14
	_mat_cache[key] = m
	return m


func _emissive(color: Color, energy: float = 1.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _box(parent: Node, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = pos
	if size.x * size.y * size.z < 0.08:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 210.0
	parent.add_child(mi)
	return mi


func _sphere(parent: Node, pos: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = pos
	mi.visibility_range_end = 190.0
	if radius < 0.35:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _cyl(parent: Node, pos: Vector3, r_top: float, r_bot: float,
		height: float, color: Color, segments: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bot
	mesh.height = height
	mesh.radial_segments = segments
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = pos
	mi.visibility_range_end = 210.0
	parent.add_child(mi)
	return mi


func _label3d(parent: Node, pos: Vector3, text: String,
		color: Color = Color(1, 0.93, 0.78)) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = 0.0058
	l.modulate = color
	l.outline_size = 10
	l.outline_modulate = Color(0.1, 0.07, 0.03, 0.9)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = pos
	l.visibility_range_end = 90.0
	parent.add_child(l)
	return l


## Build every world object. ground_fn(x, z) -> terrain height;
## water_y = lake surface height for the boat/dock.
func build_world(ground_fn: Callable, water_y: float = -0.7) -> void:
	if built:
		return
	built = true
	# WV static batcher must not merge+hide this subtree: vehicles
	# drive away from their parked spot, crystals/rings animate and
	# beams toggle — merged copies would freeze all of that.
	set_meta("wv_no_batch", true)
	for def in SHRINE_DEFS:
		_build_shrine(def, ground_fn)
	for def in CLIMB_DEFS:
		_build_climb_face(def, ground_fn)
	for def in GRAPPLE_DEFS:
		_build_grapple(def, ground_fn)
	for def in UPDRAFT_DEFS:
		_build_updraft(def, ground_fn)
	_build_boat(ground_fn, water_y)
	for def in CART_STARTS:
		_build_cart(def, ground_fn)
	# Grapple rope: unit cylinder scaled/oriented by update_rope().
	_rope = MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.035
	rm.bottom_radius = 0.035
	rm.height = 1.0
	rm.radial_segments = 6
	rm.material = _emissive(Color(0.55, 0.9, 1.0), 1.2)
	_rope.mesh = rm
	_rope.visible = false
	_rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rope)


func _build_shrine(def: Dictionary, ground_fn: Callable) -> void:
	var p2: Vector2 = def.pos
	var gy: float = ground_fn.call(p2.x, p2.y)
	var root := Node3D.new()
	root.position = Vector3(p2.x, gy, p2.y)
	add_child(root)
	var stone := Color(0.55, 0.53, 0.5)
	var dark_stone := Color(0.42, 0.4, 0.38)
	_cyl(root, Vector3(0, 0.14, 0), 2.5, 2.8, 0.28, dark_stone, 18)
	_cyl(root, Vector3(0, 0.36, 0), 1.7, 2.0, 0.2, stone, 18)
	for i in 4:
		var a := i * TAU / 4.0 + PI / 4.0
		var px := cos(a) * 1.85
		var pz := sin(a) * 1.85
		_box(root, Vector3(px, 1.55, pz), Vector3(0.42, 3.1, 0.42), stone)
		_box(root, Vector3(px, 3.2, pz), Vector3(0.62, 0.22, 0.62), dark_stone)
		colliders.append({"pos": root.position + Vector3(px, 0, pz),
			"radius": 0.42})
	# Architrave ring + floating crystal (grey dormant, gold attuned).
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.55
	tm.outer_radius = 1.85
	tm.rings = 24
	tm.ring_segments = 8
	tm.material = _mat(dark_stone)
	ring.mesh = tm
	ring.position = Vector3(0, 3.45, 0)
	ring.rotation.x = PI / 2.0
	root.add_child(ring)
	var crystal := _sphere(root, Vector3(0, 2.0, 0), 0.42, Color.WHITE)
	crystal.scale = Vector3(0.75, 1.7, 0.75)
	crystal.mesh.material = _emissive(Color(0.45, 0.48, 0.55), 0.55)
	var beam := _cyl(root, Vector3(0, 16, 0), 0.5, 0.9, 26.0, Color.WHITE, 12)
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(1.0, 0.82, 0.4, 0.13)
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.no_depth_test = false
	beam.mesh.material = beam_mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.visible = false
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.4, 0)
	light.light_color = Color(1.0, 0.8, 0.45)
	light.light_energy = 0.0
	light.omni_range = 11.0
	light.visible = false
	root.add_child(light)
	_label3d(root, Vector3(0, 4.35, 0), str(def.name))
	colliders.append({"pos": root.position, "radius": 0.75})
	var shrine := def.duplicate()
	shrine["pos3"] = root.position
	shrine["root"] = root
	shrine["crystal"] = crystal
	shrine["beam"] = beam
	shrine["light"] = light
	shrine["unlocked"] = str(def.id) == "emberfall"
	shrines.append(shrine)
	_refresh_shrine(shrine)


func _refresh_shrine(shrine: Dictionary) -> void:
	var on: bool = shrine.unlocked
	(shrine.crystal as MeshInstance3D).mesh.material = _emissive(
		Color(1.0, 0.8, 0.35) if on else Color(0.45, 0.48, 0.55),
		2.0 if on else 0.55)
	(shrine.beam as MeshInstance3D).visible = on


## Attune a shrine. Returns true only the first time.
func attune(id: String) -> bool:
	for shrine in shrines:
		if str(shrine.id) == id and not bool(shrine.unlocked):
			shrine["unlocked"] = true
			_refresh_shrine(shrine)
			return true
	return false


func shrine_by_id(id: String) -> Dictionary:
	for shrine in shrines:
		if str(shrine.id) == id:
			return shrine
	return {}


func nearest_shrine(pos: Vector3, max_dist: float) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_dist
	for shrine in shrines:
		var d: float = pos.distance_to(shrine.pos3)
		if d < best_d:
			best_d = d
			best = shrine
	return best


func unlocked_shrines() -> Array:
	var out: Array = []
	for shrine in shrines:
		if bool(shrine.unlocked):
			out.append(shrine)
	return out


func to_dict() -> Dictionary:
	var ids: Array = []
	for shrine in shrines:
		if bool(shrine.unlocked):
			ids.append(str(shrine.id))
	return {"shrines_unlocked": ids}


func from_dict(data: Dictionary) -> void:
	var ids: Array = data.get("shrines_unlocked", ["emberfall"])
	for shrine in shrines:
		shrine["unlocked"] = str(shrine.id) in ids
		_refresh_shrine(shrine)


func _build_climb_face(def: Dictionary, ground_fn: Callable) -> void:
	var p2: Vector2 = def.pos
	var gy: float = ground_fn.call(p2.x, p2.y)
	var normal: Vector3 = (def.normal as Vector3).normalized()
	var tangent := Vector3(-normal.z, 0, normal.x)
	var width: float = def.width
	var height: float = def.height
	var origin := Vector3(p2.x, gy, p2.y)
	var root := Node3D.new()
	root.position = origin
	root.rotation.y = atan2(normal.x, normal.z)
	add_child(root)
	# Stacked rock slabs: each course juts/recedes a little so the face
	# reads as a cliff, not a wall panel. Local +Z is the outward normal.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(def.id))
	var courses := int(height / 1.35)
	for c in courses:
		var y := 0.65 + c * 1.35
		var segs := 4
		for s in segs:
			var lx := -width * 0.5 + width * (float(s) + 0.5) / float(segs)
			var shade := 0.9 + rng.randf() * 0.25
			var rock := _box(root, Vector3(lx, y, -0.85 + rng.randf_range(-0.16, 0.16)),
				Vector3(width / float(segs) + 0.25, 1.45, 1.7),
				Color(0.48 * shade, 0.45 * shade, 0.42 * shade))
			rock.rotation.z = rng.randf_range(-0.03, 0.03)
	# Back mass + top ledge platform (the mantle target) + banner.
	_box(root, Vector3(0, height * 0.32, -3.4),
		Vector3(width * 0.92, height * 0.72, 3.6), Color(0.42, 0.4, 0.37))
	_box(root, Vector3(0, height + 0.12, -1.7),
		Vector3(width * 0.8, 0.35, 3.6), Color(0.5, 0.48, 0.44))
	_box(root, Vector3(0, height + 0.42, -1.7),
		Vector3(width * 0.8, 0.1, 3.6), Color(0.34, 0.52, 0.3))
	var pole := _cyl(root, Vector3(width * 0.32, height + 1.5, -2.6),
		0.05, 0.05, 2.6, Color(0.3, 0.2, 0.12), 6)
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(root, Vector3(width * 0.32 + 0.55, height + 2.25, -2.6),
		Vector3(1.1, 0.65, 0.06), Color(0.72, 0.3, 0.22))
	# Glowing handholds in a loose zig-zag — the "climb me" language.
	var hold_mat := _emissive(Color(1.0, 0.72, 0.3), 1.5)
	var rows := int(height / 1.15)
	for r in rows:
		for k in 3:
			var lx := -width * 0.36 + k * width * 0.36 \
				+ sin(float(r) * 1.7 + float(k)) * 0.5
			var hold := _sphere(root, Vector3(lx, 0.9 + r * 1.15, 0.06),
				0.13, Color.WHITE)
			hold.mesh.material = hold_mat
	_label3d(root, Vector3(0, height + 3.4, 0.5), str(def.name))
	# Segment colliders tagged with the climb id: main skips them while
	# the player is attached (otherwise they'd shove the climber off).
	var n := int(width / 2.0)
	for i in n + 1:
		var lx2 := -width * 0.5 + width * float(i) / float(maxi(n, 1))
		colliders.append({
			"pos": origin + tangent * lx2 - normal * 0.4,
			"radius": 0.95, "climb_id": str(def.id)})
	var face := def.duplicate()
	face["origin"] = origin
	face["normal"] = normal
	face["tangent"] = tangent
	face["top_pos"] = origin - normal * 1.9 + Vector3(0, height + 0.55, 0)
	face["root"] = root
	climb_faces.append(face)


## Nearest climb face the player could grab right now, or {}.
func attachable_face(pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	for face in climb_faces:
		if can_attach(face, pos):
			var d := absf(climb_plane_dist(face, pos))
			if d < best_d:
				best_d = d
				best = face
	return best


func _build_grapple(def: Dictionary, _ground_fn: Callable) -> void:
	var pos: Vector3 = def.pos
	# Anchor heights in the defs are authored above local ground for the
	# tall landmarks; keep them absolute so rings sit on the structures.
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.55
	tm.outer_radius = 0.78
	tm.rings = 20
	tm.ring_segments = 8
	var mat := _emissive(Color(0.4, 0.85, 1.0), 1.7)
	tm.material = mat
	ring.mesh = tm
	root.add_child(ring)
	var core := _sphere(root, Vector3.ZERO, 0.2, Color.WHITE)
	core.mesh.material = _emissive(Color(0.75, 0.95, 1.0), 2.2)
	# Hanging bracket so the ring reads as mounted, not floating UI.
	_box(root, Vector3(0, 1.05, 0), Vector3(0.14, 1.4, 0.14),
		Color(0.35, 0.28, 0.2))
	_label3d(root, Vector3(0, 1.9, 0), str(def.name),
		Color(0.75, 0.92, 1.0))
	var point := def.duplicate()
	point["root"] = root
	point["ring"] = ring
	point["mat"] = mat
	grapple_points.append(point)


func grapple_positions() -> Array:
	var out: Array = []
	for point in grapple_points:
		out.append(point.pos)
	return out


func _build_updraft(def: Dictionary, ground_fn: Callable) -> void:
	var p2: Vector2 = def.pos
	var gy: float = ground_fn.call(p2.x, p2.y)
	var root := Node3D.new()
	root.position = Vector3(p2.x, gy, p2.y)
	add_child(root)
	var radius: float = def.radius
	var height: float = def.height
	var column := _cyl(root, Vector3(0, height * 0.5, 0),
		radius * 0.72, radius, height, Color.WHITE, 20)
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.75, 0.9, 1.0, 0.032)
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	column.mesh.material = cm
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rings: Array = []
	for i in 4:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = radius * 0.62
		tm.outer_radius = radius * 0.68
		tm.rings = 28
		tm.ring_segments = 6
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.8, 0.93, 1.0, 0.14)
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tm.material = rmat
		ring.mesh = tm
		ring.rotation.x = PI / 2.0
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)
		rings.append(ring)
	var up := def.duplicate()
	up["centre"] = root.position
	up["rings"] = rings
	up["root"] = root
	updrafts.append(up)


func updraft_at(pos: Vector3) -> Dictionary:
	for up in updrafts:
		var c: Vector3 = up.centre
		var flat := Vector2(pos.x - c.x, pos.z - c.z).length()
		if flat <= float(up.radius) and pos.y >= c.y - 2.0 \
				and pos.y <= c.y + float(up.height):
			return up
	return {}


func _build_boat(ground_fn: Callable, water_y: float) -> void:
	# Dock: planks + posts from the south shore out to the boat.
	var dock := Node3D.new()
	add_child(dock)
	for i in 7:
		var z := 290.0 + i * 1.9
		var gy: float = ground_fn.call(116.0, z)
		var plank := _box(dock, Vector3(116.0, maxf(water_y + 0.45, gy + 0.25), z),
			Vector3(2.4, 0.16, 1.8), Color(0.45, 0.32, 0.2))
		plank.rotation.y = 0.02 * sin(float(i))
		for side in [-1.0, 1.0]:
			_cyl(dock, Vector3(116.0 + side * 1.05, water_y - 0.4, z),
				0.11, 0.11, 1.9, Color(0.36, 0.25, 0.16), 7)
	_label3d(dock, Vector3(116, water_y + 2.6, 292), "Lakeside Dock")
	var node := Node3D.new()
	node.position = Vector3(BOAT_START.x, water_y + 0.12, BOAT_START.z)
	node.rotation.y = BOAT_HEADING
	add_child(node)
	var hull := Color(0.48, 0.32, 0.19)
	var trim := Color(0.62, 0.42, 0.24)
	# Hull from angled slabs: floor, flared sides, bow/stern wedges.
	_box(node, Vector3(0, 0.18, 0), Vector3(1.5, 0.22, 4.4), hull)
	for side in [-1.0, 1.0]:
		var wall := _box(node, Vector3(side * 0.82, 0.55, 0),
			Vector3(0.16, 0.75, 4.5), hull)
		wall.rotation.z = -side * 0.32
		_box(node, Vector3(side * 0.98, 0.92, 0),
			Vector3(0.24, 0.12, 4.6), trim)
		var bow := _box(node, Vector3(side * 0.42, 0.55, 2.45),
			Vector3(0.16, 0.75, 1.5), hull)
		bow.rotation.y = side * 0.62
		bow.rotation.z = -side * 0.25
	_box(node, Vector3(0, 0.55, -2.3), Vector3(1.55, 0.75, 0.16), hull)
	_box(node, Vector3(0, 0.62, -0.9), Vector3(1.45, 0.12, 0.5), trim)  # bench
	_box(node, Vector3(0, 0.62, 1.15), Vector3(1.45, 0.12, 0.5), trim)
	_box(node, Vector3(0, 0.95, 2.95), Vector3(0.14, 0.5, 0.14), trim)  # prow post
	var lantern := _sphere(node, Vector3(0, 1.32, 2.95), 0.16, Color.WHITE)
	lantern.mesh.material = _emissive(Color(1.0, 0.75, 0.4), 1.8)
	var oars: Array = []
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(side * 0.95, 0.85, -0.9)
		node.add_child(pivot)
		var shaft := _box(pivot, Vector3(side * 0.95, -0.18, 0),
			Vector3(1.9, 0.08, 0.08), trim)
		shaft.rotation.z = side * 0.18
		_box(pivot, Vector3(side * 1.95, -0.34, 0),
			Vector3(0.55, 0.05, 0.3), trim)
		oars.append(pivot)
	vehicles.append({"kind": "boat", "id": "lake_boat", "name": "Rowboat",
		"node": node, "heading": BOAT_HEADING, "speed": 0.0,
		"phase": 0.0, "oars": oars, "water_y": water_y,
		"seat": Vector3(0, 0.72, -0.9)})


func _build_cart(def: Dictionary, ground_fn: Callable) -> void:
	var start: Vector3 = def.pos
	var gy: float = ground_fn.call(start.x, start.z)
	var node := Node3D.new()
	node.position = Vector3(start.x, gy, start.z)
	node.rotation.y = float(def.heading)
	add_child(node)
	var wood := Color(0.5, 0.36, 0.22)
	var dark := Color(0.36, 0.25, 0.15)
	# Draft horse in the shafts (simple cousin of the rideable horse;
	# legs are hip pivots so the trot reads correctly).
	var horse_root := Node3D.new()
	horse_root.position = Vector3(0, 0, 3.1)
	node.add_child(horse_root)
	var coat := Color(0.35, 0.24, 0.16)
	var body := _sphere(horse_root, Vector3(0, 1.32, 0), 0.72, coat)
	body.scale = Vector3(0.72, 0.78, 1.55)
	var neck := _box(horse_root, Vector3(0, 1.78, 1.05),
		Vector3(0.42, 0.9, 0.5), coat)
	neck.rotation.x = -0.55
	var head := _box(horse_root, Vector3(0, 2.12, 1.5),
		Vector3(0.36, 0.42, 0.8), coat)
	head.rotation.x = 0.35
	_box(horse_root, Vector3(0, 1.95, 0.85), Vector3(0.14, 1.0, 0.42),
		Color(0.18, 0.12, 0.08)).rotation.x = -0.55
	var tail := _box(horse_root, Vector3(0, 1.45, -1.3),
		Vector3(0.16, 0.95, 0.16), Color(0.18, 0.12, 0.08))
	tail.rotation.x = 0.45
	var legs: Array = []
	for lx in [-0.32, 0.32]:
		for lz in [-0.72, 0.72]:
			var pivot := Node3D.new()
			pivot.position = Vector3(lx, 1.05, lz)
			horse_root.add_child(pivot)
			_box(pivot, Vector3(0, -0.5, 0), Vector3(0.2, 1.05, 0.2), coat)
			_box(pivot, Vector3(0, -1.0, 0.03), Vector3(0.24, 0.13, 0.28),
				Color(0.16, 0.11, 0.08))
			legs.append(pivot)
	for side in [-1.0, 1.0]:
		_box(node, Vector3(side * 0.62, 0.95, 1.7),
			Vector3(0.09, 0.09, 2.6), dark)  # shafts
	# Cart bed, rails, cargo, driver bench.
	_box(node, Vector3(0, 0.92, -0.4), Vector3(1.9, 0.16, 2.9), wood)
	for side in [-1.0, 1.0]:
		_box(node, Vector3(side * 0.92, 1.32, -0.4),
			Vector3(0.1, 0.7, 2.9), wood)
	_box(node, Vector3(0, 1.32, -1.82), Vector3(1.9, 0.7, 0.1), wood)
	_box(node, Vector3(0, 1.18, 0.95), Vector3(1.7, 0.14, 0.55), dark)
	_box(node, Vector3(-0.45, 1.35, -1.1), Vector3(0.75, 0.75, 0.75),
		Color(0.58, 0.44, 0.28))
	_box(node, Vector3(0.42, 1.28, -0.95), Vector3(0.62, 0.62, 0.62),
		Color(0.5, 0.38, 0.24))
	var sack := _sphere(node, Vector3(0.1, 1.3, -0.25), 0.42,
		Color(0.66, 0.58, 0.42))
	sack.scale = Vector3(1, 0.85, 1)
	var wheels: Array = []
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(side * 1.02, 0.72, -0.55)
		node.add_child(pivot)
		var tyre := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.55
		tm.outer_radius = 0.72
		tm.rings = 18
		tm.ring_segments = 7
		tm.material = _mat(dark)
		tyre.mesh = tm
		tyre.rotation.y = PI / 2.0
		pivot.add_child(tyre)
		for s in 3:
			var spoke := _box(pivot, Vector3.ZERO,
				Vector3(0.09, 1.3, 0.09), wood)
			spoke.rotation.x = s * PI / 3.0
		wheels.append(pivot)
	vehicles.append({"kind": "cart", "id": str(def.id), "name": "Horse Cart",
		"node": node, "heading": float(def.heading), "speed": 0.0,
		"phase": 0.0, "wheels": wheels, "legs": legs,
		"seat": Vector3(0, 1.28, 0.95)})


func nearest_vehicle(pos: Vector3, max_dist: float) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_dist
	for vehicle in vehicles:
		var node: Node3D = vehicle.node
		var d := pos.distance_to(node.position)
		if d < best_d:
			best_d = d
			best = vehicle
	return best


## Animate a vehicle's moving parts from its speed (oars/wheels/legs).
func animate_vehicle(vehicle: Dictionary, delta: float) -> void:
	var speed: float = vehicle.speed
	vehicle["phase"] = float(vehicle.phase) + delta * (1.2 + absf(speed) * 1.15)
	var phase: float = vehicle.phase
	if str(vehicle.kind) == "boat":
		var rowing := clampf(absf(speed) / 5.0, 0.0, 1.0)
		for oar in vehicle.oars:
			(oar as Node3D).rotation.x = sin(phase * 1.6) * 0.5 * rowing
			(oar as Node3D).rotation.z = cos(phase * 1.6) * 0.16 * rowing
	else:
		for wheel in vehicle.wheels:
			(wheel as Node3D).rotation.x += delta * speed / 0.72
		var gait := horse_gait(absf(speed) * 1.15)
		for i in vehicle.legs.size():
			var leg: Node3D = vehicle.legs[i]
			leg.rotation.x = sin(phase * float(gait.freq)
				+ (PI if i % 2 == 0 else 0.0)
				+ (PI * 0.5 if i >= 2 else 0.0)) * float(gait.amp) * 0.8


## Glider wing, built under the player by main. Two cambered panels,
## kingpost + struts; main tilts it with bank/pitch and toggles visible.
func build_glider(parent: Node) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(0, 2.35, -0.1)
	parent.add_child(root)
	var cloth := Color(0.78, 0.42, 0.2)
	var cloth2 := Color(0.92, 0.78, 0.5)
	for side in [-1.0, 1.0]:
		var wing := _box(root, Vector3(side * 1.55, 0, -0.25),
			Vector3(3.1, 0.07, 1.15), cloth)
		wing.rotation.z = side * 0.13
		wing.rotation.y = -side * 0.16
		var tip := _box(root, Vector3(side * 3.05, 0.22, -0.55),
			Vector3(0.7, 0.06, 0.8), cloth2)
		tip.rotation.z = side * 0.3
		var strut := _box(root, Vector3(side * 0.75, -0.55, 0),
			Vector3(0.06, 1.25, 0.06), Color(0.3, 0.22, 0.14))
		strut.rotation.z = side * 0.85
	_box(root, Vector3(0, 0.02, 0.32), Vector3(0.5, 0.08, 0.7), cloth2)
	_cyl(root, Vector3(0, 0.32, -0.1), 0.04, 0.04, 0.65,
		Color(0.3, 0.22, 0.14), 6)
	var fin := _box(root, Vector3(0, 0.3, -0.85), Vector3(0.06, 0.55, 0.6),
		cloth)
	fin.rotation.x = -0.2
	root.visible = false
	return root


func update_rope(from_pos: Vector3, to_pos: Vector3, show: bool) -> void:
	if not _rope:
		return
	_rope.visible = show
	if not show:
		return
	var mid := (from_pos + to_pos) * 0.5
	_rope.position = mid
	_rope.scale = Vector3(1, from_pos.distance_to(to_pos), 1)
	var dir := (to_pos - from_pos).normalized()
	if absf(dir.dot(Vector3.UP)) < 0.999:
		_rope.transform.basis = Basis.looking_at(dir, Vector3.UP) \
			* Basis(Vector3.RIGHT, PI / 2.0)
		_rope.position = mid
		_rope.scale = Vector3(1, from_pos.distance_to(to_pos), 1)


# ------------------------------------------------------------------- HUD --

## Traversal chip (right side, under the quest tracker — its own zone,
## never over chat/hotbar/compass) + breath bar + underwater tint.
func build_hud(layer: CanvasLayer) -> void:
	_underwater = ColorRect.new()
	_underwater.color = Color(0.08, 0.3, 0.45, 0.0)
	_underwater.set_anchors_preset(Control.PRESET_FULL_RECT)
	_underwater.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_underwater.visible = false  # alpha-0 full-rect still draws
	layer.add_child(_underwater)
	_hud_panel = PanelContainer.new()
	_hud_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_hud_panel.position = Vector2(-368, 300)
	_hud_panel.size = Vector2(352, 58)
	_hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.09, 0.13, 0.82)
	style.border_color = Color(0.72, 0.55, 0.3, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	_hud_panel.add_theme_stylebox_override("panel", style)
	layer.add_child(_hud_panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_hud_panel.add_child(vbox)
	_hud_label = Label.new()
	_hud_label.add_theme_font_size_override("font_size", 14)
	_hud_label.add_theme_color_override("font_color",
		Color(0.96, 0.92, 0.82))
	_hud_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_hud_label)
	_breath_bg = ColorRect.new()
	_breath_bg.custom_minimum_size = Vector2(320, 8)
	_breath_bg.color = Color(0.1, 0.14, 0.2, 0.9)
	_breath_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_breath_bg)
	_breath_fill = ColorRect.new()
	_breath_fill.size = Vector2(320, 8)
	_breath_fill.color = Color(0.45, 0.8, 1.0)
	_breath_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_breath_bg.add_child(_breath_fill)
	_hud_panel.visible = false


## text "" hides the chip. breath_frac < 0 hides the breath bar.
func set_hud(text: String, breath_frac: float = -1.0,
		underwater_alpha: float = 0.0) -> void:
	if _underwater:
		_underwater.color.a = clampf(underwater_alpha, 0.0, 0.62)
		_underwater.visible = _underwater.color.a > 0.001
	if not _hud_panel:
		return
	_hud_panel.visible = text != ""
	if text != "":
		_hud_label.text = text
		_breath_bg.visible = breath_frac >= 0.0
		if breath_frac >= 0.0:
			_breath_fill.size.x = 320.0 * clampf(breath_frac, 0.0, 1.0)
			_breath_fill.color = Color(0.9, 0.35, 0.3) \
				if breath_frac < 0.3 else Color(0.45, 0.8, 1.0)


# ----------------------------------------------------------- travel panel --

## Fast-travel panel. callbacks: {"travel": func(id), "close": func()}.
## rows precomputed by main: [{id, name, cost, unlocked, same, afford}].
func open_travel_panel(from_name: String, gold: int, rows: Array,
		callbacks: Dictionary) -> void:
	close_travel_panel()
	_travel_layer = CanvasLayer.new()
	_travel_layer.layer = 11
	add_child(_travel_layer)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.06, 0.72)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_travel_layer.add_child(bg)
	var panel := PanelContainer.new()
	panel.position = Vector2(390, 130)
	panel.size = Vector2(500, 460)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.08, 0.06, 0.98)
	style.border_color = Color(0.78, 0.6, 0.32)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 26
	style.content_margin_right = 26
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", style)
	_travel_layer.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 9)
	panel.add_child(vbox)
	var title := Label.new()
	title.text = "✦ FAST TRAVEL — %s" % from_name
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color(0.95, 0.82, 0.5))
	vbox.add_child(title)
	var sub := Label.new()
	sub.text = "Gold: ◉ %d · cost grows with distance · attune shrines in person to unlock them" % gold
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(sub)
	for row in rows:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(448, 46)
		btn.add_theme_font_size_override("font_size", 16)
		if bool(row.same):
			btn.text = "%s — you are here" % row.name
			btn.disabled = true
		elif not bool(row.unlocked):
			btn.text = "%s — dormant (attune in person)" % row.name
			btn.disabled = true
		else:
			btn.text = "%s — ◉ %d gold" % [row.name, int(row.cost)]
			btn.disabled = not bool(row.afford)
			if btn.disabled:
				btn.text += " (not enough gold)"
		var dest_id := str(row.id)
		btn.pressed.connect(func() -> void:
			if callbacks.has("travel"):
				callbacks.travel.call(dest_id))
		vbox.add_child(btn)
	var close_btn := Button.new()
	close_btn.text = "Close [Esc]"
	close_btn.custom_minimum_size = Vector2(448, 42)
	close_btn.pressed.connect(func() -> void:
		if callbacks.has("close"):
			callbacks.close.call())
	vbox.add_child(close_btn)
	close_btn.grab_focus()


func close_travel_panel() -> void:
	if _travel_layer:
		_travel_layer.queue_free()
		_travel_layer = null


func travel_panel_open() -> bool:
	return _travel_layer != null


# -------------------------------------------------------------- per-frame --

## Ambient animation: crystal bob/spin, shrine light near player,
## grapple ring pulse + highlight, updraft rings rising. Cheap: a
## handful of nodes, no allocations.
func update_visuals(delta: float, player_pos: Vector3) -> void:
	_elapsed += delta
	for shrine in shrines:
		var crystal: MeshInstance3D = shrine.crystal
		crystal.position.y = 2.0 + sin(_elapsed * 1.8
			+ float(hash(str(shrine.id)) % 10)) * 0.14
		crystal.rotation.y += delta * (0.9 if bool(shrine.unlocked) else 0.25)
		var light: OmniLight3D = shrine.light
		var near: bool = bool(shrine.unlocked) \
			and player_pos.distance_to(shrine.pos3) < 42.0
		light.visible = near
		if near:
			light.light_energy = 1.15 + sin(_elapsed * 3.0) * 0.2
	for i in grapple_points.size():
		var point: Dictionary = grapple_points[i]
		var ring: MeshInstance3D = point.ring
		ring.rotation.y += delta * 1.4
		ring.rotation.x = sin(_elapsed * 1.3 + float(i)) * 0.35
		var lit := i == highlight_grapple
		var s := 1.3 + sin(_elapsed * 6.0) * 0.12 if lit else 1.0
		ring.scale = Vector3.ONE * s
		(point.mat as StandardMaterial3D).emission_energy_multiplier = \
			3.2 if lit else 1.7
	for up in updrafts:
		var height: float = up.height
		for i in up.rings.size():
			var ring2: MeshInstance3D = up.rings[i]
			var t := fmod(_elapsed * 0.14 + float(i) * 0.25, 1.0)
			ring2.position.y = 1.0 + t * (height - 2.0)
			var sc := 0.75 + t * 0.45
			ring2.scale = Vector3(sc, 1, sc)
			ring2.visible = player_pos.distance_to(up.centre) < 130.0
