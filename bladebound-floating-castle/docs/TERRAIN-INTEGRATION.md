# Terrain integration spec (Lane 8 → coordinator)

`scripts/terrain.gd` is self-contained (preload-only, like world_visuals).
This lane did **not** edit `main.gd` or `world_visuals.gd` (Lane 2 owns the
latter this round). Everything below is an exact patch with an anchor.
Standalone proof: `tests/terrain_test.tscn` (assertions + screenshots),
all assertions pass, zero script errors.

## Design decisions the coordinator must know

- **All settlement pads are at y=0** (Emberfall, Wheatmere, Pinehollow,
  Millbrook, Aurelion, Boss Gate, landmarks, floor zones at x=700k).
  Existing houses/palace/villagers/props built around y=0 need **no
  vertical changes**. Terrain rises around each town; roads cut passes.
- One analytic function is the source of truth:
  `Terrain.height(x,z)` (surface), `Terrain.ground_height(x,z,from_y)`
  (walkable: terrain / bridge deck / cave floor), `normal_at`,
  `slope_deg_at`, `surface_at`, `water_level_at`, `swim_depth`,
  `slope_speed_factor`, `scatter_ok`, `chunk_scatter_points`,
  `build_chunk(coord,lod)`, `build_river/lake/roads/bridges/caves`,
  `cave_markers()`, `world_markers()`, `height_grid()`,
  `hillshade_color()`, `hillshade_image()` (for Lane 1's map_canvas).
- Max elevation ≈ **58 m** (massif at (-620,-60)), min ≈ -4.1 m (river
  bed). Snow above ~30 m. Walk limit **48°** (`MAX_WALK_SLOPE_DEG`),
  uphill slowdown from 26° via `slope_speed_factor`.
- Caves: Emberfall Cave entrance (152,-118) floor 3.4; Aurelion Road
  Cave (-148,178) floor 4.6; Eastwilds Cave (468,34) floor 5.2.
  `build_caves()` returns `{colliders, markers, lights}` — colliders are
  main.gd's `{pos, radius}` format; distance-cull the 6 torch lights
  like `lamp_lights` (visible < 70 m).
- River passes through the existing Millbrook bridge (335,-313), bed
  -2.25, water -1.15, deck walkable via `ground_height`. Second bridge
  (Ruined City, (606,-266)) is built by `build_bridges()` (returns
  parapet colliders). Lake "Mirror Lake" at (120,345), water y=-0.7.

## Patch 1 — preload (anchor: `const WV = preload(...)`, main.gd:14)

```gdscript
const Terrain = preload("res://scripts/terrain.gd")
var cave_lights: Array = []
```

## Patch 2 — world build (anchor: `# Floating island: grass disc…`)

Delete the town ground disc + underside cone, `ground.mesh.material = …`,
and `WV.distant_mountains(self)` (real massifs replace the silhouette
ring; the ring is centred on origin and would intersect terrain when
travelling). Keep grass_field/path/plaza/scatter (town pad is flat y=0).
Add after `_build_props()` / before the boss-gate model:

```gdscript
Terrain.build_distant_terrain(self)  # horizon backdrop, 1 draw
Terrain.build_river(self)
Terrain.build_lake(self)
Terrain.build_roads(self)
colliders.append_array(Terrain.build_bridges(self))
var caves := Terrain.build_caves(self)
colliders.append_array(caves.colliders)
cave_lights = caves.lights
camera.far = 700.0   # was 340; mountains need the draw distance
```

Also delete in `_build_village()`: plateau disc + cone (terrain pad
replaces them; keep cobble/paths/houses). In the `"mill"` branch delete
the river strip box (`var river := _box(root, Vector3(0, 0.06, -38)…`)
— the carved channel + `build_river` ribbon replace it; keep bridge +
waterwheel (deck arc already matches `bridge_deck_height`).
In `_build_floor_zone()` delete disc + cone (pad at (700k,0) is flat).

## Patch 3 — chunk streaming (anchor: `_update_chunks` / `_generate_chunk`)

Replace the flat ground box + underside cone with a terrain chunk, and
**remove the early-return** for under_town/under_floor/village chunks
(terrain must exist under towns too — pads make it flat there).
Scatter placement switches to slope-aware points (y = terrain height):

```gdscript
func _generate_chunk(coord: Vector2i) -> void:
	var centre := Vector3((coord.x + 0.5) * CHUNK_SIZE, 0, (coord.y + 0.5) * CHUNK_SIZE)
	var root := Node3D.new()
	root.position = centre
	add_child(root)
	var chunk := {"node": root, "colliders": []}
	chunks[coord] = chunk
	var pc := _chunk_of(player.position)
	var lod := Terrain.lod_for_distance(
		maxi(absi(coord.x - pc.x), absi(coord.y - pc.y)))
	var terrain_mi := Terrain.build_chunk(coord, lod)
	terrain_mi.position -= centre   # build_chunk returns world-origin node
	root.add_child(terrain_mi)
	chunk.terrain = terrain_mi
	chunk.lod = lod
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(coord) * 2654435761 % 2147483647
	var biome := _biome_at(centre)
	var pts := Terrain.chunk_scatter_points(coord, rng)
	# trees: pts.trees (Vector3, y=height) -> trunk/canopy transforms at
	# p + Vector3(0, 1.1*s, 0) / p + Vector3(0, 3.3*s, 0), collider
	# {"pos": p, "radius": 0.55}; rocks/tufts/flowers likewise from
	# pts.rocks / pts.tufts / pts.flowers. (Same meshes/materials as now.)
	# …keep ruins/crystal/goblin/animal/enemy spawning, but set every
	# spawn y via Terrain.ground_height(x, z) and skip spawns where
	# not Terrain.surface_at(x, z).walkable.
```

LOD refresh: in `_update_chunks`, when the player crosses a chunk
border, existing chunks whose `lod_for_distance` changed need a rebuild.
**Time-slice it**: queue rebuilds sorted nearest-first, spend ≤ ~6 ms
per frame (LOD0 build ≈ 40 ms on this throttled VM, expect ~12–18 ms on
the i3; LOD1 ≈ 10 ms, LOD2 ≈ 1–8 ms). Build new far chunks at LOD2
first, upgrade as budget allows — never build 2× LOD0 in one frame.
Initial 7×7 fill ≈ 0.7 s spread over the dive/loading is fine.

Draw calls: terrain = 49 chunks × 1 = **49 draws, 21,120 tris**
(measured, LOD 24/12/6 cells, skirts included) vs old flat chunks
49 × 2 = 98 draws (box+cone, ~2k tris) — terrain is *cheaper* in
draws, +~19k tris. Distant backdrop +1 draw / ~34k tris, river 1,
lake 1, roads 9, bridges ~30 small boxes (one-off), caves ~120 small
meshes total across 3 caves (hide cave roots > 160 m; in the test
scene with every cave/settlement marker built and visible the frame
was 67–533 draws depending on spot — that is test-scene overhead,
not terrain).

## Patch 4 — player movement (anchor: `_update_player`, jump/gravity block)

```gdscript
	# Slope: slow uphill, block/slide beyond the walk limit.
	var ground_y := Terrain.ground_height(player.position.x,
		player.position.z, player.position.y)
	if grounded and move.length() > 0.01:
		var ahead := player.position + move * 1.4
		var ahead_y := Terrain.ground_height(ahead.x, ahead.z,
			player.position.y)
		if ahead_y - player.position.y > 1.05:   # step/cliff wall
			move_velocity = move_velocity.slide(
				Vector3(move.x, 0, move.z).normalized())
	# (apply slope_speed_factor to `speed` where target_velocity is set:)
	# speed *= Terrain.slope_speed_factor(player.position.x,
	#     player.position.z, Vector2(move.x, move.z))
	if grounded and Input.is_key_pressed(KEY_SPACE):
		grounded = false
		vertical_vel = 8.5
		_play_sfx("footstep")
	if not grounded:
		vertical_vel -= 22.0 * delta
		player.position.y += vertical_vel * delta
		if player.position.y <= ground_y:
			player.position.y = ground_y
			vertical_vel = 0.0
			grounded = true
			# …existing landing anim/sfx/dip/particles…
	elif player.position.y != ground_y:
		# Walked off a ledge / down a slope: fall if far above ground,
		# snap if close (stairs, bridge deck, cave floor).
		if player.position.y - ground_y > 0.85:
			grounded = false
			vertical_vel = 0.0
		else:
			player.position.y = ground_y
	# Swimming: slow + bob when the water is chest-deep.
	var depth := Terrain.swim_depth(player.position)
	if depth > 0.55 and grounded:
		player.position.y = Terrain.water_level_at(player.position.x,
			player.position.z) - 0.55 + sin(elapsed * 2.2) * 0.08
		move_velocity *= 0.55
```

Horse: `_update_horse` sets `player.position.y = 1.55` — change to
`Terrain.ground_height(player.position.x, player.position.z, player.position.y - 1.55) + 1.55`
and horse node y to ground height + bob (currently `absf(sin…)*0.14`).
Dismount `player.position.y = 0.0` (line ~3801) → ground_height.

## Patch 5 — camera clamp (anchor: `_update_camera`)

Replace `desired.y = maxf(desired.y, 0.45)` and `eye.y = maxf(eye.y, 0.55)`
with terrain-aware clamps (sky-look shrink logic stays, but its
`max_drop` must use ground under the camera, not y=0):

```gdscript
	var cam_ground := Terrain.ground_height(desired.x, desired.z,
		player.position.y)
	desired.y = maxf(desired.y, cam_ground + 0.45)
	# eye: eye.y = maxf(eye.y, Terrain.ground_height(eye.x, eye.z,
	#     player.position.y) + 0.55)
```

## Patch 6 — NPCs / enemies / animals / loot / projectiles

- `_update_enemies`: replace `node.position.y = 0.0` with
  `node.position.y = Terrain.ground_height(node.position.x, node.position.z, node.position.y)`.
  Same pattern in `_update_villager` (after move), `_update_animals`
  (ground animals; birds keep altitude + add terrain height to the
  9.5 m cruise), goblin/enemy/animal/villager **spawn** positions
  (set y from ground_height at spawn).
- Loot: `"base_y": 0.75` → `"base_y": Terrain.ground_height(pos.x, pos.z) + 0.75`
  in `_spawn_loot` (pos is in scope there). XP orbs likewise.
- FPP arc: `_arc_flight_time` solves for y=0.3 — replace with a stepped
  simulation stopping at `Terrain.ground_height(p.x, p.z, p.y) + 0.3`
  (41 points already sampled in `_simulate_arc`; extend t until the
  arc crosses ground, cap 4 s). `_update_trajectory` landing
  `landing.y = 0.3` → `Terrain.ground_height(landing.x, landing.z) + 0.3`.
  Real projectiles (fireball etc.): despawn/impact when
  `pos.y <= Terrain.ground_height(pos.x, pos.z, pos.y) + 0.2`.
- Teleports/respawn/save-load: after setting `player.position`, snap
  `player.position.y = Terrain.ground_height(x, z)` (spawn (0,27) and
  floor spawns are on pads, y=0 already correct).

## Patch 7 — map (Lane 1 owns map_canvas; API only)

```gdscript
var img := Terrain.hillshade_image(map_center, 1600.0, 256)  # bake once, cache
var grid := Terrain.height_grid(map_center, 1600.0, 128)     # contours
var markers := Terrain.world_markers()  # towns/lake/caves, icon field set
```
Hillshade = NW-sun shaded relief + hypsometric tint + 10 m contours +
water blue. Bake at map-open (256² ≈ 65k samples ≈ 3–5 s on this VM —
bake once at startup behind the dive, or 128² and upscale; do not bake
per frame). `hillshade_color(x,z)` is available for per-pixel custom work.

## Known limits (honest)

- Heightfield: no overhangs; caves are mesh tunnels inside authored
  hills, entrances framed by rock arches. Cave interiors are dark only
  via material/lighting (no lightmap); sun shadow may leak at the mouth.
- Chunk build is GDScript-bound (~40 ms LOD0 on this VM). Time-sliced
  streaming (Patch 3) is required; do not build synchronously in a loop.
- `height()` ≈ 40–75 µs on this throttled VM (expect ~15–25 µs on i3):
  fine per-frame for gameplay sampling, not for per-particle loops.
- Roads are dirt ribbons + terrain cut/fill; no retaining walls on
  steep cut sides. River has no waterfalls/rapids mesh; flow is shader.
- Scatter in town uses existing world_visuals calls (flat pad, fine);
  chunk scatter must switch to `chunk_scatter_points` or trees float.
