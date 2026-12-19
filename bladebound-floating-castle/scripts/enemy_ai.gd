class_name EnemyAI
extends RefCounted
## Bladebound enemy AI feel (Lane R2): pack tactics / flanking slots,
## attack tokens, flee-at-low-HP, boss phases, telegraphs and soft
## lock-on scoring. Pure decision helpers (unit-testable, no tree
## needed) plus one node builder: the ground telegraph ring.
##
## Coordinator usage (main.gd):
##   const EnemyAIRef = preload("res://scripts/enemy_ai.gd")
##   var pack := EnemyAIRef.assign_pack(candidates, player.position)
##   var phase := EnemyAIRef.boss_phase(enemy.hp / enemy.max_hp)
##   var tele := EnemyAIRef.telegraph(self, pos, radius, duration)
##   tele.set_progress(0.5)  # each frame; tele.finish() on release

# ------------------------------------------------------------ boss phases
## Phase thresholds: >66% phase 1, 33-66% phase 2, <=33% phase 3.
## Multipliers are cumulative targets (apply ratio vs previous phase
## if mutating live stats, so re-entry never double-applies).
static func boss_phase(hp_frac: float) -> Dictionary:
	var f := clampf(hp_frac, 0.0, 1.0)
	if f > 0.66:
		return {"phase": 1, "name": "Opening", "speed_mult": 1.0,
			"damage_mult": 1.0, "ability_cd_mult": 1.0,
			"telegraph_mult": 1.0, "attack_cd_mult": 1.0}
	if f > 0.33:
		return {"phase": 2, "name": "Pressing", "speed_mult": 1.12,
			"damage_mult": 1.12, "ability_cd_mult": 0.85,
			"telegraph_mult": 0.88, "attack_cd_mult": 0.88}
	return {"phase": 3, "name": "Desperate", "speed_mult": 1.28,
		"damage_mult": 1.28, "ability_cd_mult": 0.68,
		"telegraph_mult": 0.74, "attack_cd_mult": 0.75}


## True only on the frame the phase number increases (never on heal).
static func phase_transition(prev_phase: int, hp_frac: float) -> Dictionary:
	var now := boss_phase(hp_frac)
	return {"changed": int(now.phase) > prev_phase, "phase": int(now.phase),
		"data": now}


# ------------------------------------------------------------------- flee
## Non-boss enemies break at low HP; a pack makes them braver, a lone
## survivor runs sooner. Villains/bosses never flee.
static func flee_threshold(allies_near: int) -> float:
	if allies_near >= 3:
		return 0.08
	if allies_near >= 1:
		return 0.14
	return 0.20


static func should_flee(hp_frac: float, is_boss: bool, allies_near: int) -> bool:
	return not is_boss and hp_frac > 0.0 \
		and hp_frac <= flee_threshold(allies_near)


## Flee heading: mostly away from the player, biased home so runners
## regroup at their spawn instead of streaming across the map.
static func flee_direction(enemy_pos: Vector3, player_pos: Vector3,
		home_pos: Vector3) -> Vector3:
	var away := enemy_pos - player_pos
	away.y = 0.0
	var home := home_pos - enemy_pos
	home.y = 0.0
	var dir := Vector3.ZERO
	if away.length() > 0.01:
		dir += away.normalized() * 0.8
	if home.length() > 0.01:
		dir += home.normalized() * 0.45
	return dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD


# --------------------------------------------------------- pack / flanking
## Assign flank slots around the player. `candidates` is an Array of
## Dictionaries with at least {pos: Vector3}; boss entries are skipped
## (they hold the centre). Slots are ordered by bearing around the
## player so neighbours keep neighbouring slots (no crossing paths).
## Returns {index: {slot, count, slot_angle}} for pack members only.
static func assign_pack(candidates: Array, player_pos: Vector3,
		aggro_range := 20.0) -> Dictionary:
	var members: Array = []
	for i in candidates.size():
		var c: Dictionary = candidates[i]
		if c.get("boss", false):
			continue
		var p: Vector3 = c.get("pos", Vector3.ZERO)
		var d := Vector2(p.x - player_pos.x, p.z - player_pos.z).length()
		if d <= aggro_range:
			members.append({"index": i,
				"bearing": atan2(p.x - player_pos.x, p.z - player_pos.z)})
	members.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.bearing) < float(b.bearing))
	var out := {}
	var n := members.size()
	for s in n:
		out[int(members[s].index)] = {"slot": s, "count": n,
			"slot_angle": TAU * float(s) / float(maxi(1, n))}
	return out


## World point a pack member should move to: a ring slot around the
## player whose radius tightens as the pack closes in, so distant
## members converge and near members spread around the player instead
## of queueing in a conga line behind the leader.
static func flank_target(player_pos: Vector3, slot_angle: float,
		count: int, dist_to_player: float) -> Vector3:
	if count <= 1:
		return player_pos
	var radius := clampf(dist_to_player * 0.72, 2.4, 5.6)
	return player_pos + Vector3(sin(slot_angle), 0.0, cos(slot_angle)) * radius


## Attack tokens: at most `max_attackers` pack members may start a
## swing at once (closest + ready first); the rest circle. Bosses
## always hold a token. candidates: [{index, dist, ready, boss}].
static func assign_attack_tokens(candidates: Array,
		max_attackers := 2) -> Dictionary:
	var ready: Array = []
	var out := {}
	for c in candidates:
		var idx := int(c.get("index", -1))
		if c.get("boss", false):
			out[idx] = true
		elif c.get("ready", false):
			ready.append(c)
		else:
			out[idx] = false
	ready.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("dist", 999.0)) < float(b.get("dist", 999.0)))
	for i in ready.size():
		out[int(ready[i].index)] = i < max_attackers
	return out


## Tangential circling direction for a token-less member (alternates
## by slot parity so the ring counter-rotates and feels alive).
static func strafe_direction(enemy_pos: Vector3, player_pos: Vector3,
		slot: int) -> Vector3:
	var radial := enemy_pos - player_pos
	radial.y = 0.0
	if radial.length() < 0.01:
		return Vector3.RIGHT
	radial = radial.normalized()
	var tangent := Vector3(-radial.z, 0.0, radial.x)
	return tangent if slot % 2 == 0 else -tangent


# -------------------------------------------------------------- telegraphs
## Melee wind-up seconds before the strike lands. Long enough to
## read + dodge/parry, shorter for bosses in late phases.
static func melee_windup(is_boss: bool, phase := 1) -> float:
	var base := 0.58 if is_boss else 0.46
	return base * float(boss_phase(1.0 if phase == 1 else
		(0.5 if phase == 2 else 0.2)).telegraph_mult)


static func ability_windup(phase := 1) -> float:
	return 0.72 * float(boss_phase(1.0 if phase == 1 else
		(0.5 if phase == 2 else 0.2)).telegraph_mult)


## 0..1 progress + release + late-flash flag for a wind-up.
static func telegraph_progress(elapsed: float, duration: float) -> Dictionary:
	var p := clampf(elapsed / maxf(duration, 0.01), 0.0, 1.0)
	return {"progress": p, "release": p >= 1.0,
		"flash": p > 0.72 and fmod(elapsed * 12.0, 2.0) < 1.0}


## Ground telegraph: outer ring marks the danger radius, an inner
## ring shrinks onto it as the strike approaches, "!" overhead.
## Colour ramps amber -> red; flashes in the last quarter.
class Telegraph:
	extends Node3D
	var outer: MeshInstance3D
	var inner: MeshInstance3D
	var mark: Label3D
	var radius := 2.0
	var _outer_mat: StandardMaterial3D
	var _inner_mat: StandardMaterial3D

	func setup(p_radius: float, color := Color(1.0, 0.62, 0.15)) -> void:
		radius = maxf(p_radius, 0.4)
		_outer_mat = _mat(color)
		_inner_mat = _mat(Color(color, 0.9))
		outer = _ring(radius, _outer_mat)
		inner = _ring(radius * 1.35, _inner_mat)
		add_child(outer)
		add_child(inner)
		mark = Label3D.new()
		mark.text = "!"
		mark.font_size = 128
		mark.pixel_size = 0.01
		mark.modulate = Color(1.0, 0.75, 0.25)
		mark.outline_size = 16
		mark.outline_modulate = Color(0, 0, 0, 0.9)
		mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mark.no_depth_test = true
		mark.position = Vector3(0, 3.1, 0)
		add_child(mark)

	func _mat(color: Color) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(color.r, color.g, color.b, 0.75)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = true
		return m

	func _ring(r: float, mat: Material) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = r * 0.94
		torus.outer_radius = r
		torus.rings = 44
		torus.ring_segments = 6
		torus.material = mat
		mi.mesh = torus
		mi.position = Vector3(0, 0.09, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi

	func set_progress(p: float) -> void:
		var t := clampf(p, 0.0, 1.0)
		if inner:
			var s := lerpf(1.35, 1.0, t)
			inner.scale = Vector3(s / 1.35, 1.0, s / 1.35)
		var hot := Color(1.0, 0.62, 0.15).lerp(Color(1.0, 0.16, 0.1), t)
		var flash := t > 0.72 and fmod(Time.get_ticks_msec() * 0.012, 2.0) < 1.0
		if _outer_mat:
			_outer_mat.albedo_color = Color(hot, 0.95 if flash else 0.7)
		if _inner_mat:
			_inner_mat.albedo_color = Color(hot, 0.9)
		if mark:
			mark.modulate = Color(1.0, 0.3, 0.2) if flash \
				else Color(1.0, 0.75, 0.25)
			var ms := 1.0 + t * 0.45
			mark.scale = Vector3.ONE * ms

	func finish() -> void:
		queue_free()


static func telegraph(parent: Node, pos: Vector3, radius: float,
		color := Color(1.0, 0.62, 0.15)) -> Telegraph:
	var t := Telegraph.new()
	t.position = pos
	parent.add_child(t)
	t.setup(radius, color)
	t.set_progress(0.0)
	return t


# ------------------------------------------------------------- soft lock-on
## Lower is better. Angle dominates, distance breaks ties, the current
## target gets a hysteresis bonus so lock does not flicker between
## two enemies standing side by side.
static func lock_score(angle: float, dist: float, is_current: bool) -> float:
	return angle - dist * 0.0012 - (0.09 if is_current else 0.0)


## Acquire inside `acquire_angle`; once held, keep until the wider
## `keep_angle` / `keep_range` (hysteresis cone).
static func lock_kept(angle: float, dist: float, is_current: bool,
		acquire_angle := 0.30, keep_angle := 0.55,
		acquire_range := 46.0, keep_range := 54.0) -> bool:
	if is_current:
		return angle <= keep_angle and dist <= keep_range
	return angle <= acquire_angle and dist <= acquire_range


## Gentle camera yaw assist toward the locked target: capped turn
## rate, dead-zone near centre, never fights a deliberate mouse move
## harder than `max_rate` rad/s.
static func aim_assist_yaw(cam_yaw: float, target_yaw: float,
		delta: float, max_rate := 0.85) -> float:
	var diff := wrapf(target_yaw - cam_yaw, -PI, PI)
	if absf(diff) < 0.012:
		return cam_yaw
	return cam_yaw + clampf(diff, -max_rate * delta, max_rate * delta)


## Melee magnetism: step the player toward a locked enemy that is
## just out of reach so swings connect instead of whiffing at 3.5 m.
## Returns the (possibly unchanged) player position.
static func melee_lunge(player_pos: Vector3, enemy_pos: Vector3,
		reach: float, max_lunge := 1.6) -> Vector3:
	var to := enemy_pos - player_pos
	to.y = 0.0
	var d := to.length()
	if d <= reach * 0.82 or d > reach + max_lunge or d < 0.01:
		return player_pos
	return player_pos + to.normalized() * (d - reach * 0.82)
