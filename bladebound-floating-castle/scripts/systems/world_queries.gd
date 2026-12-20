class_name BBWorldQueries
extends RefCounted
## World/spatial queries extracted from main.gd (structure round 3,
## Dec 2026): chunk/biome/floor-zone lookups, safe zones, map points,
## camera/aim/formation vectors. Bodies are verbatim from main.gd;
## member state (villages, enemies, loot, player, camera angles, ...)
## arrives as explicit parameters, constants are read from
## game_config/content_data -- never copied. No RNG draws here, so the
## global RNG sequence is exactly what it was before extraction.
## main.gd keeps same-name wrappers (_chunk_of, _map_points, ...) so
## call sites and tests are untouched.
##
## Interface: static queries only, no state of its own.
##   chunk_of(pos) / biome_at(pos) / in_floor_zone(pos, radius)
##   floor_palette(n) / safe_zone_at(pos, villages)
##   village_anchor_near(pos, extra) / house_world(house, local)
##   bird_flight_y(x, z, offset, ahead)
##   view_forward(cam_yaw, cam_pitch)
##   aim_direction(aim_point, player_pos, player_rot_y)
##   formation_slot_pos(slot, cam_yaw, player_pos)
##   map_points(for_minimap, villages, portal_pos, waypoint_pos,
##       env_snapshot, enemies, loot, player_pos, has_player)

const Cfg = preload("res://scripts/systems/game_config.gd")
const Content = preload("res://scripts/systems/content_data.gd")
const Terrain = preload("res://scripts/terrain.gd")
const Party = preload("res://scripts/party_raid.gd")


static func chunk_of(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / Cfg.CHUNK_SIZE), floori(pos.z / Cfg.CHUNK_SIZE))


static func biome_at(world_pos: Vector3) -> Dictionary:
	var n := FastNoiseLite.new()
	n.seed = 1337
	n.frequency = 0.0016
	var v := n.get_noise_2d(world_pos.x, world_pos.z)
	if v > 0.42:
		return {"ground": Color(0.62, 0.58, 0.52), "tree": Color(0.75, 0.8, 0.85),
			"name": "snow"}
	if v > 0.14:
		return {"ground": Color(0.4, 0.3, 0.16), "tree": Color(0.72, 0.36, 0.14),
			"name": "autumn"}
	if v < -0.45:
		return {"ground": Color(0.3, 0.26, 0.38), "tree": Color(0.4, 0.3, 0.62),
			"name": "arcane"}
	return {"ground": Color(0.13, 0.32, 0.13), "tree": Color(0.16, 0.42, 0.2),
		"name": "grass"}


## Authored floor pads (floors 2-8 at x = 700..4900) keep chunk
## scatter/detail/wild spawns out so each floor's theme owns the
## ground. (Was fx 1..2 from the Floor 2/3 round: floors 4/5 got
## green grass-biome trees over the ruins/caldera.)
static func in_floor_zone(pos: Vector3, radius := 74.0) -> bool:
	var fx := roundf(pos.x / Cfg.FLOOR_OFFSET)
	if fx < 1.0 or fx > 7.0:
		return false
	return Vector2(pos.x - fx * Cfg.FLOOR_OFFSET, pos.z).length() < radius


static func floor_palette(n: int) -> Dictionary:
	var palettes := [
		{"ground": Color(0.13, 0.32, 0.13), "tree": Color(0.16, 0.42, 0.2), "name": "Verdant Town"},
		{"ground": Color(0.38, 0.27, 0.14), "tree": Color(0.72, 0.36, 0.14), "name": "Amber Wilds"},
		{"ground": Color(0.88, 0.91, 0.96), "tree": Color(0.16, 0.34, 0.30), "name": "Frostreach"},
		{"ground": Color(0.16, 0.34, 0.18), "tree": Color(0.12, 0.42, 0.22), "name": "Verdant Ruins"},
		{"ground": Color(0.24, 0.20, 0.19), "tree": Color(0.10, 0.09, 0.09), "name": "Emberfall Caldera"},
		{"ground": Color(0.42, 0.72, 0.58), "tree": Color(0.20, 0.72, 0.72), "name": "Skyreef Isles"},
		{"ground": Color(0.16, 0.32, 0.30), "tree": Color(0.18, 0.42, 0.34), "name": "the Sunken Choir"},
		{"ground": Color(0.13, 0.12, 0.26), "tree": Color(0.30, 0.22, 0.55), "name": "Starfall Observatory"},
	]
	return palettes[(n - 1) % palettes.size()]


static func safe_zone_at(pos: Vector3, villages: Array) -> Dictionary:
	if Vector2(pos.x - Cfg.SAFE_CENTER.x, pos.z - Cfg.SAFE_CENTER.z).length() \
			< Cfg.SAFE_RADIUS:
		return {"name": "Emberfall Town", "center": Cfg.SAFE_CENTER,
			"radius": Cfg.SAFE_RADIUS}
	for v in villages:
		if v.kind == "town":
			continue
		var centre: Vector3 = v.pos
		if Vector2(pos.x - centre.x, pos.z - centre.z).length() < 30.0:
			return {"name": str(v.name), "center": centre, "radius": 30.0}
	return {}


static func village_anchor_near(pos: Vector3, extra: float) -> bool:
	for v in Content.VILLAGE_DATA:
		if pos.distance_to(v.pos) < v.radius + extra:
			return true
	return false


static func house_world(house: Dictionary, local: Vector3) -> Vector3:
	return house.pos + Basis(Vector3.UP, house.rot_y) * local


static func bird_flight_y(x: float, z: float, offset: float,
		ahead: Vector2 = Vector2.ZERO) -> float:
	var ground := Terrain.height_cached(x, z)
	if ahead != Vector2.ZERO:
		ground = maxf(ground,
			Terrain.height_cached(x + ahead.x, z + ahead.y))
	return ground + offset


static func view_forward(cam_yaw: float, cam_pitch: float) -> Vector3:
	return Vector3(-sin(cam_yaw) * cos(cam_pitch), -sin(cam_pitch),
		-cos(cam_yaw) * cos(cam_pitch)).normalized()


static func aim_direction(aim_point: Vector3, player_pos: Vector3,
		player_rot_y: float) -> Vector3:
	var dir := aim_point - player_pos
	dir.y = 0
	if dir.length() < 0.1:
		return Vector3(sin(player_rot_y), 0, cos(player_rot_y))
	return dir.normalized()


static func formation_slot_pos(slot: int, cam_yaw: float,
		player_pos: Vector3) -> Vector3:
	var off := Party.formation_offset(slot)
	var forward := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
	var right := forward.cross(Vector3.UP)
	return player_pos + right * off.x - forward * off.z


static func map_points(for_minimap: bool, villages: Array,
		portal_pos: Vector3, waypoint_pos: Vector3,
		env_snapshot: Dictionary, enemies: Array, loot: Array,
		player_pos: Vector3, has_player: bool) -> Array:
	# {pos, w, color, label, kind, big}
	var points: Array = []
	for v in villages:
		points.append({"pos": v.pos, "w": Vector2(v.pos.x, v.pos.z),
			"color": Color(1.0, 0.85, 0.4), "kind": v.kind,
			"label": v.name if v.discovered else "???", "big": true})
	points.append({"pos": portal_pos, "w": Vector2(portal_pos.x, portal_pos.z),
		"color": Color(0.5, 0.85, 1.0), "kind": "gate",
		"label": "Boss Gate", "big": true})
	for spec in [[Vector3(120, 0, -420), "tree", "Golden World-Tree"],
			[Vector3(-150, 0, -360), "temple", "Verdant Temple"],
			[Vector3(520, 0, 120), "tower", "Ruined Tower"],
			[Vector3(620, 0, -300), "ruin", "Ruined City"]]:
		points.append({"pos": spec[0], "w": Vector2(spec[0].x, spec[0].z),
			"color": Color(0.9, 0.8, 0.5), "kind": spec[1],
			"label": spec[2], "big": true})
	if waypoint_pos != Vector3.INF:
		points.append({"pos": waypoint_pos,
			"w": Vector2(waypoint_pos.x, waypoint_pos.z),
			"color": Color(0.4, 1.0, 0.95), "kind": "waypoint",
			"label": "Waypoint", "big": true})
	for cave in Terrain.cave_markers():
		points.append({"pos": cave.pos, "w": Vector2(cave.pos.x, cave.pos.z),
			"color": Color(0.75, 0.6, 0.45), "kind": "cave",
			"label": cave.name, "big": true})
	for pass_def in env_snapshot.get("passes", []):
		points.append({"pos": pass_def.pos,
			"w": Vector2(pass_def.pos.x, pass_def.pos.z),
			"color": Color(0.85, 0.8, 0.95), "kind": "pass",
			"label": pass_def.name, "big": true})
	for feat in env_snapshot.get("feature_points", []):
		if str(feat.get("kind", "")) in ["spring", "arch_site", "hoodoo"]:
			points.append({"pos": feat.pos,
				"w": Vector2(feat.pos.x, feat.pos.z),
				"color": Color(0.6, 0.9, 0.85), "kind": feat.kind,
				"label": str(feat.kind).replace("_site", "").capitalize(),
				"big": false})
	points.append({"pos": Vector3(120, 0, 345), "w": Vector2(120, 345),
		"color": Color(0.35, 0.65, 0.95), "kind": "lake",
		"label": "Mirror Lake", "big": true})
	for enemy in enemies:
		var ep: Vector3 = enemy.node.position
		# Safe town: no enemy skulls inside the safe ring (lane K).
		if Vector2(ep.x - Cfg.SAFE_CENTER.x, ep.z - Cfg.SAFE_CENTER.z).length() \
				< Cfg.SAFE_RADIUS:
			continue
		if for_minimap and has_player \
				and ep.distance_to(player_pos) > 95.0:
			continue  # no rim-clamped skull ring from far danger
		points.append({"pos": ep, "w": Vector2(ep.x, ep.z),
			"color": Color(1.0, 0.25, 0.2), "kind": "enemy",
			"label": "", "big": enemy.boss})
	for item in loot:
		var lp: Vector3 = item.node.position
		points.append({"pos": lp, "w": Vector2(lp.x, lp.z),
			"color": Color(1.0, 0.85, 0.3), "kind": "loot",
			"label": "", "big": false})
	return points
