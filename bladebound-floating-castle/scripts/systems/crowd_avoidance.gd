extends RefCounted
## Crowd avoidance via the engine's built-in NavigationServer3D RVO
## (Recast/Detour + RVO2 ship inside Godot — no addon, no download).
## See docs/REPOS.md §5 for why this is staged, not yet wired into
## main.gd: enemy/villager movement runs in _process with PerfRef
## throttling and already has separation + flank slots, while RVO
## answers asynchronously once per physics frame. Wiring it in means
## moving that movement to physics cadence — a deliberate refactor,
## not a drop-in. This helper is the tested bridge for that refactor:
##
##   var crowd = preload("res://scripts/systems/crowd_avoidance.gd").new()
##   crowd.setup(get_world_3d().navigation_map)
##   crowd.register(enemy, node.position, 0.55, enemy.speed)
##   # once per physics frame, per actor:
##   crowd.submit(enemy, node.position, desired_velocity)
##   var vel: Vector3 = crowd.safe_velocity(enemy, desired_velocity)
##   node.position += vel * delta   # then Terrain.ground_height snap
##   crowd.unregister(enemy)        # on death/despawn; clear() on exit
##
## Keys are any hashable (the enemy/villager Dictionary itself works).
## Avoidance only: no navmesh needed, RVO does not pathfind around
## buildings — the existing {pos, radius} colliders still do that.

var _map: RID
var _agents: Dictionary = {}  # key -> {rid, safe: Vector3, has_safe: bool}


func setup(map_rid: RID) -> void:
	_map = map_rid


func agent_count() -> int:
	return _agents.size()


func register(key: Variant, pos: Vector3, radius := 0.55,
		max_speed := 6.0) -> bool:
	if not _map.is_valid() or _agents.has(key):
		return false
	var rid := NavigationServer3D.agent_create()
	NavigationServer3D.agent_set_map(rid, _map)
	NavigationServer3D.agent_set_radius(rid, radius)
	NavigationServer3D.agent_set_neighbor_distance(rid, 10.0)
	NavigationServer3D.agent_set_max_neighbors(rid, 10)
	# Names split/renamed across 4.3 -> 4.8; call dynamically so the
	# script parses on both (static calls to missing methods don't).
	if NavigationServer3D.has_method("agent_set_time_horizon_agents"):
		NavigationServer3D.call("agent_set_time_horizon_agents", rid, 1.5)
	elif NavigationServer3D.has_method("agent_set_time_horizon"):
		NavigationServer3D.call("agent_set_time_horizon", rid, 1.5)
	NavigationServer3D.agent_set_max_speed(rid, max_speed)
	NavigationServer3D.agent_set_position(rid, pos)
	if NavigationServer3D.has_method("agent_set_avoidance_enabled"):
		NavigationServer3D.call("agent_set_avoidance_enabled", rid, true)
	_agents[key] = {"rid": rid, "safe": Vector3.ZERO, "has_safe": false}
	var cb := Callable(self, "_on_safe_velocity").bind(key)
	if NavigationServer3D.has_method("agent_set_avoidance_callback"):
		NavigationServer3D.call("agent_set_avoidance_callback", rid, cb)
	else:
		NavigationServer3D.call("agent_set_callback", rid, cb)
	return true


func unregister(key: Variant) -> void:
	if not _agents.has(key):
		return
	NavigationServer3D.free_rid(_agents[key].rid)
	_agents.erase(key)


func clear() -> void:
	for key in _agents.keys():
		NavigationServer3D.free_rid(_agents[key].rid)
	_agents.clear()


## Feed current position + desired velocity. Call at most once per
## physics frame per agent; the answer lands in safe_velocity().
func submit(key: Variant, pos: Vector3, desired_velocity: Vector3) -> void:
	if not _agents.has(key):
		return
	var rid: RID = _agents[key].rid
	NavigationServer3D.agent_set_position(rid, pos)
	NavigationServer3D.agent_set_velocity(rid, desired_velocity)
	if NavigationServer3D.has_method("agent_set_target_velocity"):
		NavigationServer3D.call("agent_set_target_velocity", rid,
			desired_velocity)


## Last RVO-computed velocity, or `fallback` until the first callback
## (one physics frame after the first submit).
func safe_velocity(key: Variant, fallback: Vector3) -> Vector3:
	if _agents.has(key) and _agents[key].has_safe:
		return _agents[key].safe
	return fallback


func _on_safe_velocity(safe: Vector3, key: Variant) -> void:
	if _agents.has(key):
		_agents[key].safe = safe
		_agents[key].has_safe = true
