class_name BBFloorThemes
extends RefCounted
## Bladebound floor themes, world-edge guard rails, Labyrinth Tower and the
## sunset-vista environment preset (round 4, Lane G).
##
## Data-first: nothing here touches main.gd state. The coordinator reads the
## theme dicts, places the builders, and owns colliders / boss logic.
##
## Coordinator usage:
##   const FT = preload("res://scripts/floor_themes.gd")
##   var theme := FT.theme_for_floor(floor_num)        # palette/fauna/climate
##   var rails := FT.build_guard_rails(self, centre, 85.0,
##       {"gaps": [[-0.12, 0.12]]})                   # gap at the north gate
##   colliders.append_array(rails.colliders)
##   if FT.fall_state(player.position, centre, 85.0).fallen: _on_fall_death()
##   var tower := FT.build_labyrinth_tower(self,
##       centre + FT.labyrinth_tower(floor_num).offset, {"floor": floor_num})
##   colliders.append_array(tower.colliders)
##   FT.apply_sunset(environment_ref, sun_light)      # vista / photo moments
##
## Floor 1 mirrors the live game (Verdant Town plains + forest, palette from
## main._floor_palette). Floor 2 Amber Wilds is LIVE (round 7 Lane W1:
## full zone in scripts/floor_zones.gd). Floor 3 Frostreach is LIVE.
## Floor 4 Verdant Ruins is LIVE (promoted from the content-round-2
## preview: full 6-quest chain + mini-boss + named Floor Boss in
## floor_zones.gd, return portal to Floor 3). Floor 5 Emberfall
## Caldera is LIVE (promoted from the preview: full 6-quest chain,
## Cinderwatch Camp + Ventkeeper's Rest, Vorath mini-boss, Pyrax
## Floor Boss, telegraphed lava hazard with basalt safe paths in
## floor_zones.gd, return portal to Floor 4). Floor 6 Skyreef
## Isles is LIVE (promoted from the preview: full 6-quest chain,
## Galehaven Roost + Kitewatch Rest, Vey mini-boss, Aureth Floor
## Boss, telegraphed wind gust lanes with lee-stone shelters in
## floor_zones.gd, return portal to Floor 5). Floor 7 the Sunken
## Choir is LIVE (promoted from the preview: full 6-quest chain,
## Cantor's Landing + Tidekeeper's Rest, Thren mini-boss, Vespera
## Floor Boss, telegraphed flood/tide hazard with safe pews and
## causeway in floor_zones.gd, return portal to Floor 6). Floor 8
## Starfall Observatory is a PREVIEW (sole settlement Lensfall Camp,
## 3-quest preview chain, Cael mini-boss, Nyxara boss preview in
## floor_zones.gd, return portal to Floor 7).
## All names are original to Bladebound.

## Top rail height. Player jump apex is 0.96 m (scale_config JUMP_VEL 6.5 at
## gravity 22), so 0.85 m reads as a real barrier yet stays jumpable — the
## fall beyond it is the player's own choice, never a soft-lock.
const RAIL_HEIGHT := 0.85
const RAIL_POST_SPACING := 4.0  # metres between posts along the ring
const FALL_KILL_Y := -18.0      # below this the fall is fatal
const EDGE_MARGIN := 1.2        # walkable ground stops this far inside radius

const THEMES: Dictionary = {
	1: {
		"floor": 1, "name": "Verdant Town", "status": "live",
		"epithet": "Plains and pine forest around the first town",
		"biome": "plains_forest",
		"palette": {
			"ground": Color(0.13, 0.32, 0.13), "tree": Color(0.16, 0.42, 0.20),
			"rock": Color(0.46, 0.45, 0.43), "water": Color(0.20, 0.45, 0.62),
			"path": Color(0.42, 0.34, 0.23), "accent": Color(0.90, 0.68, 0.30),
			"sky_horizon": Color(0.52, 0.66, 0.80),
			"fog": Color(0.62, 0.72, 0.85)},
		"flora": ["meadow grass", "pine", "oak", "wildflower drift",
			"river reed", "mushroom ring"],
		"fauna": [
			{"name": "Meadow Boar", "kind": "beast", "temperament": "hostile",
				"level_band": Vector2i(1, 4), "habitat": "plains"},
			{"name": "Thornback Wolf", "kind": "beast",
				"temperament": "hostile", "level_band": Vector2i(2, 6),
				"habitat": "forest edge"},
			{"name": "Skyfinch", "kind": "bird", "temperament": "passive",
				"level_band": Vector2i(1, 1), "habitat": "town roofs"},
			{"name": "Pond Tortoise", "kind": "beast",
				"temperament": "passive", "level_band": Vector2i(1, 2),
				"habitat": "river bank"},
			{"name": "Lantern Moth", "kind": "insect",
				"temperament": "passive", "level_band": Vector2i(1, 1),
				"habitat": "dusk meadows"}],
		"climate": {"temp_c": Vector2(9.0, 24.0), "humidity": 0.55,
			"rainfall": "regular", "wind_ms": Vector2(1.0, 6.0),
			"notes": "Mild four seasons; frost only on Quietfrost nights."},
		"settlements": ["Starter Town", "Emberfall", "Wheatmere",
			"Pinehollow", "Millbrook", "Aurelion"],
		"landmarks": ["Labyrinth Tower (north edge)", "Golden World-Tree",
			"Ruined Round Tower", "Aurelion Palace"],
		"hazards": ["world-edge fall", "forest wolves at night"],
		"ambience": "amb_birds_day / amb_crickets_night / amb_river",
	},
	2: {
		"floor": 2, "name": "Amber Wilds", "status": "live",
		"epithet": "Savanna grass and red canyon country",
		"biome": "savanna_canyon",
		"palette": {
			"ground": Color(0.55, 0.42, 0.20), "tree": Color(0.45, 0.42, 0.16),
			"rock": Color(0.62, 0.34, 0.20), "water": Color(0.25, 0.50, 0.55),
			"path": Color(0.58, 0.44, 0.28), "accent": Color(0.85, 0.45, 0.18),
			"sky_horizon": Color(0.85, 0.68, 0.48),
			"fog": Color(0.78, 0.66, 0.52)},
		"flora": ["dry savanna grass", "flat-top acacia", "canyon sage",
			"prickly pear", "baobab sapling", "dust lily"],
		"fauna": [
			{"name": "Dustmane Lion", "kind": "beast",
				"temperament": "hostile", "level_band": Vector2i(6, 10),
				"habitat": "savanna"},
			{"name": "Canyon Hyena", "kind": "beast",
				"temperament": "hostile", "level_band": Vector2i(5, 9),
				"habitat": "canyon floor"},
			{"name": "Amber Gazelle", "kind": "beast",
				"temperament": "passive", "level_band": Vector2i(4, 6),
				"habitat": "open grass"},
			{"name": "Cliff Kestrel", "kind": "bird",
				"temperament": "passive", "level_band": Vector2i(4, 4),
				"habitat": "canyon rim"},
			{"name": "Stoneback Tortoise", "kind": "beast",
				"temperament": "neutral", "level_band": Vector2i(5, 8),
				"habitat": "dry riverbed"}],
		"climate": {"temp_c": Vector2(16.0, 34.0), "humidity": 0.28,
			"rainfall": "scarce, seasonal downpours",
			"wind_ms": Vector2(2.0, 9.0),
			"notes": "Hot days, cool nights; rain arrives in short bursts."},
		"settlements": ["Canyon Rest", "Acacia Camp"],
		"landmarks": ["Labyrinth Tower (canyon head)", "Split Mesa",
			"Dry Falls", "The Waterhole", "Ambermaw's Arena"],
		"hazards": ["world-edge fall", "canyon drops", "midday heat"],
		"ambience": "amb_wind (dry) / distant kestrel",
	},
	3: {
		"floor": 3, "name": "Frostreach", "status": "live",
		"epithet": "Frozen lake and snow pine under the aurora",
		"biome": "snow_pine",
		"palette": {
			"ground": Color(0.88, 0.91, 0.96), "tree": Color(0.16, 0.34, 0.30),
			"rock": Color(0.62, 0.68, 0.76), "water": Color(0.62, 0.82, 0.94),
			"path": Color(0.72, 0.78, 0.86), "accent": Color(0.55, 0.85, 1.0),
			"sky_horizon": Color(0.70, 0.82, 0.95),
			"fog": Color(0.80, 0.88, 0.96)},
		"flora": ["snow pine", "frost fern", "ice crystal", "snowdrift",
			"winterberry"],
		"fauna": [
			{"name": "Frost Wolf", "kind": "beast",
				"temperament": "hostile", "level_band": Vector2i(9, 13),
				"habitat": "frozen lake shore"},
			{"name": "Ice Stag", "kind": "beast",
				"temperament": "passive", "level_band": Vector2i(8, 11),
				"habitat": "snow pine edge"},
			{"name": "Snow Hare", "kind": "beast",
				"temperament": "passive", "level_band": Vector2i(7, 8),
				"habitat": "drifts"},
			{"name": "Frostback Tortoise", "kind": "beast",
				"temperament": "neutral", "level_band": Vector2i(9, 12),
				"habitat": "gate road"},
			{"name": "Snow Owl", "kind": "bird",
				"temperament": "passive", "level_band": Vector2i(8, 8),
				"habitat": "aurora sky"}],
		"climate": {"temp_c": Vector2(-14.0, 2.0), "humidity": 0.40,
			"rainfall": "snow, frequent light falls",
			"wind_ms": Vector2(3.0, 11.0),
			"notes": "Cold deepens with altitude; aurora most clear nights."},
		"settlements": ["Lookout Camp", "Cairnkeeper Camp"],
		"landmarks": ["Labyrinth Tower (snow head)", "Frozen Lake",
			"Frozen Falls", "Aurora Cairns", "The Crystal Choir",
			"Sleetmother's Arena"],
		"hazards": ["world-edge fall", "thin ice", "frost wolves", "whiteout"],
		"ambience": "amb_wind (cold) / distant owl",
	},
	4: {
		"floor": 4, "name": "Verdant Ruins", "status": "live",
		"epithet": "Jungle-swallowed stone and rootbound kings",
		"biome": "jungle_ruins",
		"palette": {
			"ground": Color(0.16, 0.34, 0.18), "tree": Color(0.12, 0.42, 0.22),
			"rock": Color(0.48, 0.50, 0.44), "water": Color(0.16, 0.48, 0.42),
			"path": Color(0.52, 0.50, 0.42), "accent": Color(0.55, 0.95, 0.45),
			"sky_horizon": Color(0.55, 0.78, 0.62),
			"fog": Color(0.45, 0.65, 0.52)},
		"flora": ["kapok canopy", "hanging vine", "tree fern", "lily pad",
			"sporecap mushroom", "orchid drift"],
		"fauna": [
			{"name": "Fernback Boar", "kind": "beast",
				"temperament": "hostile", "level_band": Vector2i(12, 16),
				"habitat": "fern understory"},
			{"name": "Jade Serpent", "kind": "beast",
				"temperament": "hostile", "level_band": Vector2i(13, 17),
				"habitat": "broken colonnade"},
			{"name": "Ruin Macaque", "kind": "beast",
				"temperament": "passive", "level_band": Vector2i(11, 14),
				"habitat": "canopy edge"},
			{"name": "Mossback Tortoise", "kind": "beast",
				"temperament": "neutral", "level_band": Vector2i(12, 15),
				"habitat": "lily pond"},
			{"name": "Sunwing Parrot", "kind": "bird",
				"temperament": "passive", "level_band": Vector2i(11, 11),
				"habitat": "ruin canopy"}],
		"climate": {"temp_c": Vector2(21.0, 33.0), "humidity": 0.85,
			"rainfall": "daily warm showers",
			"wind_ms": Vector2(0.5, 4.0),
			"notes": "Humid and still; spore motes glow after rain."},
		"settlements": ["Fernshade Camp", "Vinebridge Post"],
		"landmarks": ["Labyrinth Tower (ruin head)", "Broken Colonnade",
			"Rootbound Ziggurat", "Lily Pond", "Sporecap Hollow",
			"Vesskar's Arena"],
		"hazards": ["world-edge fall", "jade serpent venom",
			"rootbound arena"],
		"ambience": "amb_birds_day / amb_rain (warm)",
	},
	5: {
		"floor": 5, "name": "Emberfall Caldera", "status": "live",
		"epithet": "Basalt, ash and a lake that burns",
		"biome": "volcanic_caldera",
		"palette": {
			"ground": Color(0.24, 0.20, 0.19), "tree": Color(0.10, 0.09, 0.09),
			"rock": Color(0.20, 0.18, 0.18), "water": Color(1.0, 0.38, 0.08),
			"path": Color(0.38, 0.34, 0.32), "accent": Color(1.0, 0.45, 0.15),
			"sky_horizon": Color(0.82, 0.52, 0.36),
			"fog": Color(0.62, 0.48, 0.42)},
		"flora": ["ash tuft", "charred pine", "ember crystal",
			"sulfur crust", "obsidian shard"],
		"fauna": [
			{"name": "Cinder Hound", "kind": "beast",
				"temperament": "hostile", "level_band": Vector2i(15, 19),
				"habitat": "magma shore"},
			{"name": "Emberback Boar", "kind": "beast",
				"temperament": "hostile", "level_band": Vector2i(14, 18),
				"habitat": "ash flats"},
			{"name": "Ash Hare", "kind": "beast",
				"temperament": "passive", "level_band": Vector2i(13, 14),
				"habitat": "camp ash drifts"},
			{"name": "Basalt Tortoise", "kind": "beast",
				"temperament": "neutral", "level_band": Vector2i(15, 18),
				"habitat": "basalt columns"},
			{"name": "Cinder Kite", "kind": "bird",
				"temperament": "passive", "level_band": Vector2i(14, 14),
				"habitat": "caldera updrafts"}],
		"climate": {"temp_c": Vector2(28.0, 46.0), "humidity": 0.18,
			"rainfall": "ashfall, no rain", "wind_ms": Vector2(2.0, 8.0),
			"notes": "Dry heat off the Magma Mirror; sulfur vents steam after eruptions."},
		"settlements": ["Cinderwatch Camp", "Ventkeeper's Rest"],
		"landmarks": ["Labyrinth Tower (caldera head)", "Magma Mirror",
			"Obsidian Spires", "Basalt Columns", "Sulfur Vents",
			"Pyrax's Arena"],
		"hazards": ["world-edge fall", "cinder hounds",
			"lava: Magma Mirror + channels (telegraphed, basalt "
			+ "stepping-stone safe paths)", "sulfur vents",
			"caldera arena quakes"],
		"ambience": "amb_wind (hot) / distant eruption rumble",
	},
	6: {
		"floor": 6, "name": "Skyreef Isles", "status": "live",
		"epithet": "Floating islets and sky-coral in a turning wind",
		"biome": "skyreef_isles",
		"palette": {
			"ground": Color(0.42, 0.72, 0.58), "tree": Color(0.20, 0.72, 0.72),
			"rock": Color(0.62, 0.66, 0.64), "water": Color(0.25, 0.78, 0.85),
			"path": Color(0.62, 0.66, 0.64), "accent": Color(0.55, 0.95, 1.0),
			"sky_horizon": Color(0.70, 0.90, 0.98),
			"fog": Color(0.78, 0.90, 0.96)},
		"flora": ["sky-coral tree", "anemone tuft", "sky flower",
			"cloud pine", "pool lily"],
		"fauna": [
			{"name": "Gale Hound", "kind": "beast",
				"temperament": "hostile", "level_band": Vector2i(18, 22),
				"habitat": "sky-pool shore"},
			{"name": "Cloudback Boar", "kind": "beast",
				"temperament": "hostile", "level_band": Vector2i(17, 21),
				"habitat": "windward grass"},
			{"name": "Mist Hare", "kind": "beast",
				"temperament": "passive", "level_band": Vector2i(16, 17),
				"habitat": "roost drifts"},
			{"name": "Coralback Tortoise", "kind": "beast",
				"temperament": "neutral", "level_band": Vector2i(18, 21),
				"habitat": "sky-coral shade"},
			{"name": "Skyreef Kite", "kind": "bird",
				"temperament": "passive", "level_band": Vector2i(17, 17),
				"habitat": "isle updrafts"}],
		"climate": {"temp_c": Vector2(12.0, 24.0), "humidity": 0.62,
			"rainfall": "sea-mist showers", "wind_ms": Vector2(6.0, 18.0),
			"notes": "Gust lanes blow on a cycle; banners snap before each gust, lee stones shelter."},
		"settlements": ["Galehaven Roost", "Kitewatch Rest"],
		"landmarks": ["Labyrinth Tower (skyreef head)", "The Sky-Pool",
			"Gale Spires", "Windward Lookout", "Banner Hollow",
			"Aureth's Arena"],
		"hazards": ["world-edge fall", "gale hounds",
			"wind: gust lanes (telegraphed, lee-stone shelters, "
			+ "brace to resist)", "gale bursts (telegraphed)",
			"boss cyclone (telegraphed)"],
		"ambience": "amb_wind (high) / distant kite cries",
	},
	7: {
		"floor": 7, "name": "the Sunken Choir", "status": "live",
		"epithet": "A flooded cathedral still singing under the water",
		"biome": "flooded_ruins",
		"palette": {
			"ground": Color(0.16, 0.32, 0.30), "tree": Color(0.18, 0.42, 0.34),
			"rock": Color(0.52, 0.58, 0.56), "water": Color(0.10, 0.55, 0.62),
			"path": Color(0.52, 0.58, 0.56), "accent": Color(0.35, 0.95, 0.90),
			"sky_horizon": Color(0.55, 0.82, 0.88),
			"fog": Color(0.62, 0.84, 0.86)},
		"flora": ["drowned cypress", "reed bed", "lily pad",
			"glow pearl", "hanging moss"],
		"fauna": [
			{"name": "Tide Hound", "kind": "beast",
				"temperament": "hostile", "level_band": Vector2i(20, 24),
				"habitat": "nave shallows"},
			{"name": "Mireback Boar", "kind": "beast",
				"temperament": "hostile", "level_band": Vector2i(19, 23),
				"habitat": "flooded grass"},
			{"name": "Pearl Hare", "kind": "beast",
				"temperament": "passive", "level_band": Vector2i(18, 19),
				"habitat": "landing drifts"},
			{"name": "Bellback Tortoise", "kind": "beast",
				"temperament": "neutral", "level_band": Vector2i(20, 23),
				"habitat": "colonnade shade"},
			{"name": "Choir Gull", "kind": "bird",
				"temperament": "passive", "level_band": Vector2i(19, 19),
				"habitat": "belfry updrafts"}],
		"climate": {"temp_c": Vector2(10.0, 21.0), "humidity": 0.92,
			"rainfall": "permanent mist, slow drizzle",
			"wind_ms": Vector2(1.0, 5.0),
			"notes": "Tide rises on a cycle; bells toll and water climbs before each flood, pews and causeway stay dry."},
		"settlements": ["Cantor's Landing", "Tidekeeper's Rest"],
		"landmarks": ["Labyrinth Tower (choir head)", "The Drowned Nave",
			"Sunken Belfry", "The Organ Steps", "The East Lagoon",
			"The Drowned Stalls", "Broken Colonnades",
			"Vespera's Arena"],
		"hazards": ["world-edge fall", "tide hounds",
			"flood/tide: rising-water zones (telegraphed, safe pews "
			+ "+ aisle + pearl stones + causeway)",
			"bell tolls (telegraphed)", "boss chime (telegraphed)"],
		"ambience": "amb_river / distant drowned bells",
	},
	8: {
		"floor": 8, "name": "Starfall Observatory", "status": "preview",
		"epithet": "A night dome of crystal lenses under falling stars",
		"biome": "crystal_night",
		"palette": {
			"ground": Color(0.13, 0.12, 0.26), "tree": Color(0.30, 0.22, 0.55),
			"rock": Color(0.34, 0.32, 0.48), "water": Color(0.35, 0.30, 0.85),
			"path": Color(0.42, 0.40, 0.58), "accent": Color(0.72, 0.55, 1.0),
			"sky_horizon": Color(0.16, 0.14, 0.38),
			"fog": Color(0.24, 0.20, 0.45)},
		"flora": ["crystal pine", "starfern", "lens crystal",
			"mooncap drift", "comet grass"],
		"fauna": [
			{"name": "Star Hound", "kind": "beast",
				"temperament": "hostile", "level_band": Vector2i(22, 26),
				"habitat": "meteor crater rim"},
			{"name": "Crystalback Boar", "kind": "beast",
				"temperament": "hostile", "level_band": Vector2i(21, 25),
				"habitat": "crystal garden"},
			{"name": "Moon Hare", "kind": "beast",
				"temperament": "passive", "level_band": Vector2i(20, 21),
				"habitat": "camp stargrass"},
			{"name": "Obsidian Tortoise", "kind": "beast",
				"temperament": "neutral", "level_band": Vector2i(22, 25),
				"habitat": "orrery shade"},
			{"name": "Comet Kite", "kind": "bird",
				"temperament": "passive", "level_band": Vector2i(21, 21),
				"habitat": "observatory updrafts"}],
		"climate": {"temp_c": Vector2(2.0, 14.0), "humidity": 0.35,
			"rainfall": "starfall showers, no rain",
			"wind_ms": Vector2(1.0, 6.0),
			"notes": "Perpetual twilight; crystals hum brighter before each starfall."},
		"settlements": ["Lensfall Camp"],
		"landmarks": ["Labyrinth Tower (observatory head)",
			"The Meteor Crater", "The Crystal Orrery",
			"Telescope Terrace", "Nyxara's Arena (Preview)"],
		"hazards": ["world-edge fall", "star hounds",
			"starfall shards (telegraphed)", "boss comet crown (telegraphed)"],
		"ambience": "amb_crickets_night / distant crystal chimes",
	},
}


## Theme dict for a floor. Floors above 8 reuse the Floor 3 shape with a
## shifted palette so the coordinator never gets an empty dict; their
## "status" stays "preview" until a real theme is authored.
static func theme_for_floor(floor_num: int) -> Dictionary:
	var n := maxi(1, floor_num)
	if THEMES.has(n):
		return (THEMES[n] as Dictionary).duplicate(true)
	var theme: Dictionary = (THEMES[3] as Dictionary).duplicate(true)
	theme.floor = n
	theme.status = "preview"
	theme.name = "Uncharted Floor %d" % n
	theme.epithet = "Preview palette — theme not yet authored"
	var shift := float(n - 4) * 0.07
	var palette: Dictionary = theme.palette
	for key in palette:
		var c: Color = palette[key]
		palette[key] = Color.from_hsv(fmod(c.h + shift, 1.0), c.s, c.v)
	return theme


## Labyrinth Tower definition for a floor: the tower that must be climbed to
## advance. `offset` is relative to the floor-zone centre (main.gd zone
## centre / Vector3.ZERO on Floor 1), at the north edge past the boss gate.
static func labyrinth_tower(floor_num: int) -> Dictionary:
	var n := maxi(1, floor_num)
	return {
		"name": "Labyrinth Tower — Floor %d" % n,
		"floor": n,
		"offset": Vector3(0, 0, -68),
		"facing_yaw": 0.0,  # door on local +Z faces the town / spawn
		"tiers": 5,
		"height_m": 34.0,
		"base_radius_m": 9.0,
		"boss_gate_at_top": true,
		"boss_gate_offset": Vector3(0, 34.0, 0),
		"advance_rule": "Climb the tower, defeat the Floor %d Boss behind "
			% n + "the gate at its top, and the way to Floor %d opens. "
			% (n + 1) + "The gate stays sealed until the boss falls; "
			+ "falling from the tower or the world edge is fatal.",
		"interior_floors": ["Entry Hall", "Thorn Gallery", "Bell Shaft",
			"Mirror Landing", "Boss Gate"],
	}


## Fall-death zone data for a circular floor edge.
static func fall_zone(centre: Vector3, radius: float) -> Dictionary:
	return {"centre": centre, "radius": radius,
		"walkable_radius": radius - EDGE_MARGIN, "kill_y": FALL_KILL_Y,
		"respawn_hint": "floor spawn / last town shrine"}


## Is this position falling to its death? `past_edge` = beyond the walkable
## ring (rail jumped or gap used); `fallen` = below the kill plane, which is
## when the coordinator should apply death. Terrain height is the
## coordinator's business — this only judges the edge and the drop.
static func fall_state(pos: Vector3, centre: Vector3,
		radius: float) -> Dictionary:
	var flat := Vector2(pos.x - centre.x, pos.z - centre.z).length()
	return {"distance": flat, "past_edge": flat > radius - EDGE_MARGIN,
		"fallen": pos.y < FALL_KILL_Y,
		"warning": flat > radius - EDGE_MARGIN - 3.0 and pos.y > FALL_KILL_Y}


static func _mat(color: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic_specular = clampf(0.55 - rough * 0.5, 0.08, 0.5)
	return m


static func _emissive(color: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func _box(parent: Node3D, pos: Vector3, size: Vector3,
		color: Color, yaw := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = yaw
	parent.add_child(mi)
	return mi


## Guard rails around a circular world edge: stone-and-timber posts with two
## horizontal rails, as two MultiMeshes (2 draw calls for the whole ring).
## opts: height (default RAIL_HEIGHT, keep <= 0.9 to stay jumpable),
## post_spacing, ground_y (float) or ground_height (Callable(Vector3)->float),
## gaps: Array of [start_angle, end_angle] radians (0 = +X, CCW toward +Z)
## where no rail is built (gates, bridges, the tower causeway).
## Returns {root, posts, rails, segments, colliders, fall_zone}. Colliders
## are sparse {pos, radius} hints for the coordinator's own collision list —
## rails are jumpable, so most coordinators will skip them and rely on
## fall_state(); they are provided for completeness.
static func build_guard_rails(parent: Node3D, centre: Vector3,
		radius: float, opts := {}) -> Dictionary:
	var height := clampf(float(opts.get("height", RAIL_HEIGHT)), 0.4, 1.4)
	var spacing := maxf(1.5, float(opts.get("post_spacing", RAIL_POST_SPACING)))
	var gaps: Array = opts.get("gaps", [])
	var ground_y := float(opts.get("ground_y", centre.y))
	var ground_fn: Callable = opts.get("ground_height", Callable())
	var root := Node3D.new()
	root.name = "GuardRails"
	parent.add_child(root)
	var segments := maxi(12, int(round(TAU * radius / spacing)))
	var post_tf: Array[Transform3D] = []
	var rail_tf: Array[Transform3D] = []
	var colliders: Array = []
	var kept := 0
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var mid := (a0 + a1) * 0.5
		if _in_gap(mid, gaps):
			continue
		kept += 1
		var p0 := centre + Vector3(cos(a0), 0, sin(a0)) * radius
		var p1 := centre + Vector3(cos(a1), 0, sin(a1)) * radius
		if ground_fn.is_valid():
			p0.y = float(ground_fn.call(p0))
			p1.y = float(ground_fn.call(p1))
		else:
			p0.y = ground_y
			p1.y = ground_y
		post_tf.append(Transform3D(Basis.IDENTITY,
			p0 + Vector3(0, height * 0.5, 0)))
		colliders.append({"pos": p0, "radius": 0.35})
		var chord := p1 - p0
		var length := chord.length()
		# Pitch rails with terrain so ends meet both posts (was yaw-only:
		# floating/sunk rail ends on slopes, Vidish 20 Dec screenshot).
		var x_axis := chord.normalized()
		var z_axis := x_axis.cross(Vector3.UP).normalized()
		if z_axis.length() < 0.5:
			z_axis = Vector3.FORWARD
		var y_axis := z_axis.cross(x_axis).normalized()
		for rail_frac in [0.55, 0.97]:
			var mid_pos := (p0 + p1) * 0.5 + Vector3(0, height * rail_frac, 0)
			var basis := Basis(x_axis * (length + 0.12), y_axis, z_axis)
			rail_tf.append(Transform3D(basis, mid_pos))
	var posts := _multimesh(root, Vector3(0.16, height, 0.16),
		Color(0.38, 0.33, 0.28), post_tf, "RailPosts")
	# Post caps read as dressed stone from a distance; same multimesh trick.
	var cap_tf: Array[Transform3D] = []
	for tf in post_tf:
		cap_tf.append(Transform3D(Basis.IDENTITY,
			tf.origin + Vector3(0, height * 0.5 + 0.05, 0)))
	_multimesh(root, Vector3(0.26, 0.1, 0.26), Color(0.52, 0.48, 0.42),
		cap_tf, "RailPostCaps")
	var rails := _multimesh(root, Vector3(1.0, 0.09, 0.07),
		Color(0.45, 0.30, 0.17), rail_tf, "RailBars")
	return {"root": root, "posts": posts, "rails": rails,
		"segments": kept, "height": height, "jumpable": height <= 0.92,
		"colliders": colliders, "fall_zone": fall_zone(centre, radius)}


static func _in_gap(angle: float, gaps: Array) -> bool:
	var a := fmod(angle + TAU, TAU)
	for gap in gaps:
		if gap is Array and (gap as Array).size() >= 2:
			var lo := fmod(float(gap[0]) + TAU, TAU)
			var hi := fmod(float(gap[1]) + TAU, TAU)
			if lo <= hi:
				if a >= lo and a <= hi:
					return true
			elif a >= lo or a <= hi:  # gap wraps past 0
				return true
	return false


static func _multimesh(parent: Node3D, box_size: Vector3, color: Color,
		transforms: Array[Transform3D], node_name: String) -> MultiMeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	mesh.material = _mat(color)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi


static var _tex_cache: Dictionary = {}


## Textured material from the project's existing texture set (stone/rock/
## cobble/wood + normal maps), cached. Falls back to flat colour if a
## texture is missing, so the builder never hard-fails on assets.
static func _tex_mat(tex_name: String, tint: Color, uv_scale: float,
		rough := 0.95) -> StandardMaterial3D:
	var key := "%s|%s|%.2f" % [tex_name, tint.to_html(), uv_scale]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	var path := "res://assets/textures/%s.jpg" % tex_name
	if ResourceLoader.exists(path):
		m.albedo_texture = load(path)
		m.texture_filter = BaseMaterial3D \
			.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
		var normal_path := "res://assets/textures/%s_n.png" % tex_name
		if ResourceLoader.exists(normal_path):
			m.normal_enabled = true
			m.normal_texture = load(normal_path)
	_tex_cache[key] = m
	return m


static func _cyl(parent: Node3D, pos: Vector3, r_top: float,
		r_bottom: float, height: float, material: Material,
		segments := 18) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r_top
	cyl.bottom_radius = r_bottom
	cyl.height = height
	cyl.radial_segments = segments
	cyl.material = material
	mi.mesh = cyl
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _tbox(parent: Node3D, pos: Vector3, size: Vector3,
		material: Material, yaw := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = yaw
	parent.add_child(mi)
	return mi


## Framed arched window / arrow slit on the tower wall at angle `a`,
## radius `r`, height `y`: stone frame, dark recess, emissive glass,
## cross mullion on the larger windows, projecting sill.
static func _tower_window(root: Node3D, a: float, r: float, y: float,
		s: float, large: bool, stone_dark: Material) -> void:
	var dir := Vector3(cos(a), 0, sin(a))
	var yaw := -a + PI * 0.5
	var w := (0.95 if large else 0.42) * s
	var h := (1.9 if large else 1.15) * s
	# Frame block proud of the wall, then recess, then glowing glass.
	_tbox(root, dir * (r - 0.10 * s) + Vector3(0, y, 0),
		Vector3(w + 0.34 * s, h + 0.34 * s, 0.42 * s), stone_dark, yaw)
	var recess := _tbox(root, dir * (r - 0.08 * s) + Vector3(0, y, 0),
		Vector3(w, h, 0.30 * s), _mat(Color(0.05, 0.04, 0.04)), yaw)
	recess.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glass := _tbox(root, dir * (r + 0.07 * s) + Vector3(0, y, 0),
		Vector3(w * 0.78, h * 0.86, 0.10 * s), _mat(Color.WHITE), yaw)
	glass.mesh.material = _emissive(Color(1.0, 0.70, 0.36),
		1.5 if large else 1.1)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Arched head: half-cylinder cap over the frame.
	var arch := _cyl(root, dir * (r - 0.10 * s)
		+ Vector3(0, y + h * 0.5 + 0.17 * s, 0),
		(w + 0.34 * s) * 0.5, (w + 0.34 * s) * 0.5, 0.42 * s, stone_dark, 12)
	arch.rotation = Vector3(PI * 0.5, 0, 0)
	arch.rotate_y(yaw)
	if large:
		_tbox(root, dir * (r + 0.16 * s) + Vector3(0, y, 0),
			Vector3(0.09 * s, h * 0.86, 0.06 * s),
			_mat(Color(0.16, 0.13, 0.10)), yaw)
		_tbox(root, dir * (r + 0.16 * s) + Vector3(0, y, 0),
			Vector3(w * 0.78, 0.09 * s, 0.06 * s),
			_mat(Color(0.16, 0.13, 0.10)), yaw)
	# Sill.
	_tbox(root, dir * (r + 0.08 * s)
		+ Vector3(0, y - h * 0.5 - 0.24 * s, 0),
		Vector3(w + 0.5 * s, 0.16 * s, 0.55 * s), stone_dark, yaw)


## Ancient Labyrinth Tower the coordinator places: textured stone tiers on
## a stepped plinth, six stepped buttresses, arched double-door entrance
## (~3.2 m doors) with voussoir arch and keystone, framed emissive windows,
## corbelled parapet with crenellations and corner turrets, banners,
## braziers (the only 2 OmniLights), a cobbled plaza with approach path,
## broken columns, rubble and ruined walls, and the emissive boss gate on
## the roof. 34 m tall against a 1.8 m player — properly imposing.
## opts: floor, scale (default 1), yaw (default 0: door faces +Z),
## torch_lights (bool, default true), label (bool, default true),
## plaza (bool, default true).
## Returns {root, door_pos, boss_gate_pos, boss_gate_node, colliders,
## prop_colliders, torch_positions, tiers, height_m, definition} with
## positions in world space (root already placed).
static func build_labyrinth_tower(parent: Node3D, position: Vector3,
		opts := {}) -> Dictionary:
	var floor_num := maxi(1, int(opts.get("floor", 1)))
	var s := clampf(float(opts.get("scale", 1.0)), 0.4, 2.5)
	var def := labyrinth_tower(floor_num)
	var theme := theme_for_floor(floor_num)
	var accent: Color = (theme.palette as Dictionary).accent
	var root := Node3D.new()
	root.name = "LabyrinthTower%d" % floor_num
	root.position = position
	root.rotation.y = float(opts.get("yaw", def.facing_yaw))
	parent.add_child(root)
	var tiers := int(def.tiers)
	var total_h := float(def.height_m) * s
	var tier_h := total_h / float(tiers)
	var base_r := float(def.base_radius_m) * s
	var stone := _tex_mat("stone", Color(0.92, 0.88, 0.82), 3.0)
	var stone_dark := _tex_mat("stone", Color(0.62, 0.58, 0.54), 2.2)
	var stone_pale := _tex_mat("stone", Color(1.05, 1.0, 0.92), 2.6)
	var rock := _tex_mat("rock", Color(0.80, 0.76, 0.70), 1.6)
	var wood := _tex_mat("wood", Color(0.95, 0.72, 0.48), 1.4, 0.85)
	var iron := _mat(Color(0.20, 0.20, 0.24), 0.55)
	var prop_colliders: Array = []

	# ---- Plaza, approach path, ruins (ground dressing) ----
	if bool(opts.get("plaza", true)):
		var plaza := _cyl(root, Vector3(0, 0.07 * s, 0), 17.0 * s,
			17.6 * s, 0.14 * s,
			_tex_mat("cobble", Color(0.85, 0.82, 0.78), 9.0), 36)
		plaza.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Approach path running south (+Z) from the door.
		var path := _tbox(root, Vector3(0, 0.06 * s, 30.0 * s),
			Vector3(5.2, 0.12, 30.0) * s,
			_tex_mat("cobble", Color(0.78, 0.74, 0.68), 5.0))
		path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for side in [-1.0, 1.0]:
			_tbox(root, Vector3(side * 2.85 * s, 0.22 * s, 30.0 * s),
				Vector3(0.5, 0.44, 30.0) * s, stone_dark)
		# Broken columns flanking the plaza, one fallen drum.
		var column_specs := [
			[Vector3(-12.5, 0, 10.5), 4.6, 0.05],
			[Vector3(12.5, 0, 10.5), 6.4, -0.04],
			[Vector3(-14.5, 0, -4.0), 2.8, 0.10],
			[Vector3(14.5, 0, -4.0), 5.4, 0.03]]
		for spec in column_specs:
			var cp: Vector3 = spec[0] * s
			var ch := float(spec[1]) * s
			_tbox(root, cp + Vector3(0, 0.35 * s, 0),
				Vector3(1.7, 0.7, 1.7) * s, stone_dark)
			var col := _cyl(root, cp + Vector3(0, 0.7 * s + ch * 0.5, 0),
				0.62 * s, 0.72 * s, ch, stone_pale, 14)
			col.rotation.z = float(spec[2])
			_tbox(root, cp + Vector3(0, 0.7 * s + ch + 0.25 * s, 0),
				Vector3(1.6, 0.5, 1.6) * s, stone_dark,
				float(spec[2]) * 4.0)
			prop_colliders.append({"pos": position + cp, "radius": 1.1 * s})
		var drum := _cyl(root, Vector3(-9.5, 0.65, 15.5) * s, 0.65 * s,
			0.65 * s, 1.7 * s, stone_pale, 14)
		drum.rotation = Vector3(0, 0.6, PI * 0.5)
		# Rubble clusters + ruined low walls.
		var rng := RandomNumberGenerator.new()
		rng.seed = 4400 + floor_num * 131
		for i in 26:
			var ra := rng.randf() * TAU
			var rr := rng.randf_range(11.5, 16.5) * s
			if absf(wrapf(ra - PI * 0.5, -PI, PI)) < 0.35:
				continue  # keep the approach path clear
			var rp := Vector3(cos(ra) * rr, 0, sin(ra) * rr)
			var rs := rng.randf_range(0.35, 1.05) * s
			var rubble := _tbox(root, rp + Vector3(0, rs * 0.32, 0),
				Vector3(rs * 1.5, rs * 0.75, rs), rock,
				rng.randf() * TAU)
			rubble.rotation.z = rng.randf_range(-0.25, 0.25)
		for spec in [[Vector3(-15.5, 0, 3.0), 0.5, 5.5],
				[Vector3(15.5, 0, 5.0), -0.4, 4.2]]:
			var wp: Vector3 = spec[0] * s
			var wall_len := float(spec[2]) * s
			_tbox(root, wp + Vector3(0, 0.85 * s, 0),
				Vector3(wall_len, 1.7, 0.8) * s, stone, float(spec[1]))
			_tbox(root, wp + Vector3(0, 1.85 * s, 0),
				Vector3(wall_len * 0.55, 0.7, 0.8) * s, stone,
				float(spec[1]))

	# ---- Stepped plinth ----
	_cyl(root, Vector3(0, 0.35 * s, 0), base_r + 2.4 * s, base_r + 3.0 * s,
		0.7 * s, stone_dark, 24)
	_cyl(root, Vector3(0, 0.95 * s, 0), base_r + 1.3 * s, base_r + 1.9 * s,
		0.6 * s, stone, 24)

	# ---- Tiers with cornices, pilasters, windows ----
	for t in tiers:
		var frac := float(t) / float(tiers)
		var r_bottom := base_r * (1.0 - frac * 0.40)
		var r_top := base_r * (1.0 - (frac + 1.0 / float(tiers)) * 0.40)
		var tier_mat := stone if t % 2 == 0 else stone_pale
		_cyl(root, Vector3(0, tier_h * (float(t) + 0.5), 0), r_top,
			r_bottom, tier_h, tier_mat, 24)
		# Cornice ring with a darker shadow line under it.
		_cyl(root, Vector3(0, tier_h * float(t + 1) - 0.32 * s, 0),
			r_top + 0.30 * s, r_top + 0.30 * s, 0.28 * s, stone_dark, 24)
		_cyl(root, Vector3(0, tier_h * float(t + 1) + 0.05 * s, 0),
			r_top + 0.55 * s, r_top + 0.40 * s, 0.5 * s, stone_pale, 24)
		# Pilaster strips give the wall vertical structure.
		for p in 8:
			var pa := TAU * float(p) / 8.0 + frac * 0.4
			if t == 0 and absf(wrapf(pa - PI * 0.5, -PI, PI)) < 0.45:
				continue  # keep the entrance bay clear
			var pr := (r_bottom + r_top) * 0.5
			_tbox(root, Vector3(cos(pa) * (pr - 0.12 * s),
				tier_h * (float(t) + 0.5), sin(pa) * (pr - 0.12 * s)),
				Vector3(0.85, tier_h * 0.94, 0.55) * Vector3(s, 1, s),
				stone_dark, -pa + PI * 0.5)
		# Windows: large arched on upper tiers, slits below.
		var win_count := 4 if t >= 2 else 3
		for w in win_count:
			var wa := TAU * float(w) / float(win_count) + frac * 1.15 + 0.4
			if t == 0 and absf(wrapf(wa - PI * 0.5, -PI, PI)) < 0.6:
				continue
			var wr := lerpf(r_bottom, r_top, 0.62)
			_tower_window(root, wa, wr, tier_h * (float(t) + 0.62), s,
				t >= 2, stone_dark)

	# ---- Six stepped buttresses ----
	for b in 6:
		var ba := TAU * float(b) / 6.0 + PI / 6.0
		if absf(wrapf(ba - PI * 0.5, -PI, PI)) < 0.55:
			continue  # entrance bay
		var dir := Vector3(cos(ba), 0, sin(ba))
		var yaw := -ba + PI * 0.5
		var steps := [[base_r + 1.7, 7.5, 2.6], [base_r + 1.05, 13.5, 2.2],
			[base_r + 0.45, 19.5, 1.8]]
		for step in steps:
			var sr := float(step[0]) * s
			var sh := float(step[1]) * s
			_tbox(root, dir * sr + Vector3(0, sh * 0.5, 0),
				Vector3(float(step[2]), sh, 2.1) * Vector3(s, 1, s),
				stone, yaw)
			# Sloped cap on each buttress step.
			var cap := _tbox(root, dir * (sr - 0.2 * s)
				+ Vector3(0, sh + 0.35 * s, 0),
				Vector3(float(step[2]) + 0.3, 0.7, 2.4)
				* Vector3(s, s, s), stone_dark, yaw)
			cap.rotate_object_local(Vector3.RIGHT, 0.42)

	# ---- Parapet: corbels, crenellations, corner turrets ----
	var roof_r := base_r * 0.60
	for c in 20:
		var ca := TAU * float(c) / 20.0
		_tbox(root, Vector3(cos(ca) * (roof_r + 0.25 * s),
			total_h - 0.55 * s, sin(ca) * (roof_r + 0.25 * s)),
			Vector3(0.55, 0.9, 0.8) * s, stone_dark, -ca + PI * 0.5)
	_cyl(root, Vector3(0, total_h + 0.45 * s, 0), roof_r + 0.55 * s,
		roof_r + 0.35 * s, 0.9 * s, stone, 24)
	for m in 18:
		var ma := TAU * float(m) / 18.0
		_tbox(root, Vector3(cos(ma) * (roof_r + 0.35 * s),
			total_h + 1.45 * s, sin(ma) * (roof_r + 0.35 * s)),
			Vector3(1.25, 1.15, 0.55) * s, stone_pale, -ma + PI * 0.5)
	for turret in 4:
		var ta := TAU * float(turret) / 4.0 + PI * 0.25
		var tp := Vector3(cos(ta) * (roof_r + 0.3 * s), 0,
			sin(ta) * (roof_r + 0.3 * s))
		_cyl(root, tp + Vector3(0, total_h + 1.6 * s, 0), 1.05 * s,
			1.25 * s, 3.4 * s, stone, 12)
		_cyl(root, tp + Vector3(0, total_h + 4.15 * s, 0), 0.12 * s,
			1.55 * s, 1.9 * s,
			_tex_mat("shingle", Color(0.55, 0.34, 0.26), 2.0), 12)
		var finial := MeshInstance3D.new()
		var finial_mesh := SphereMesh.new()
		finial_mesh.radius = 0.28 * s
		finial_mesh.height = 0.56 * s
		finial_mesh.material = _emissive(accent, 1.2)
		finial.mesh = finial_mesh
		finial.position = tp + Vector3(0, total_h + 5.35 * s, 0)
		root.add_child(finial)

	# ---- Boss gate on the roof ----
	var gate := MeshInstance3D.new()
	var gate_mesh := CylinderMesh.new()
	gate_mesh.top_radius = 3.0 * s
	gate_mesh.bottom_radius = 3.0 * s
	gate_mesh.height = 0.22 * s
	gate_mesh.radial_segments = 28
	gate_mesh.material = _emissive(Color(0.85, 0.30, 0.18), 1.8)
	gate.mesh = gate_mesh
	gate.rotation.x = PI * 0.5
	gate.position = Vector3(0, total_h + 4.7 * s, 0)
	gate.name = "BossGate"
	root.add_child(gate)
	var gate_frame := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 3.0 * s
	torus.outer_radius = 3.45 * s
	torus.rings = 28
	torus.ring_segments = 10
	torus.material = _tex_mat("stone", Color(0.45, 0.42, 0.40), 1.5)
	gate_frame.mesh = torus
	gate_frame.position = gate.position
	root.add_child(gate_frame)
	for side in [-1.0, 1.0]:
		_tbox(root, Vector3(side * 2.2 * s, total_h + 1.1 * s, 0),
			Vector3(0.8, 2.6, 0.8) * s, stone_dark)

	# ---- Arched double-door entrance (door ~3.2 m) ----
	var door_z := base_r - 0.55 * s
	var door_h := 3.2 * s
	var door_w := 2.9 * s
	# Recessed dark archway behind the doors.
	_tbox(root, Vector3(0, door_h * 0.5, door_z - 0.35 * s),
		Vector3(door_w + 0.7 * s, door_h + 0.6 * s, 0.7 * s),
		_mat(Color(0.06, 0.05, 0.045)))
	var arch_dark := _cyl(root, Vector3(0, door_h + 0.3 * s,
		door_z - 0.35 * s), (door_w + 0.7 * s) * 0.5,
		(door_w + 0.7 * s) * 0.5, 0.7 * s,
		_mat(Color(0.06, 0.05, 0.045)), 16)
	arch_dark.rotation.x = PI * 0.5
	# Double doors: wood planks, iron bands, studs, ring handles.
	for side in [-1.0, 1.0]:
		var leaf_x: float = side * door_w * 0.25
		_tbox(root, Vector3(leaf_x, door_h * 0.5, door_z),
			Vector3(door_w * 0.5 - 0.04 * s, door_h, 0.22 * s), wood)
		for plank in 3:
			_tbox(root, Vector3(leaf_x + (float(plank) - 1.0)
				* door_w * 0.16, door_h * 0.5, door_z + 0.13 * s),
				Vector3(0.07, door_h * 0.96, 0.05) * s,
				_mat(Color(0.20, 0.13, 0.08)))
		for band in 3:
			_tbox(root, Vector3(leaf_x,
				(0.55 + float(band) * 1.05) * s, door_z + 0.15 * s),
				Vector3(door_w * 0.48, 0.20, 0.07) * s, iron)
			for stud in 4:
				var stud_mi := MeshInstance3D.new()
				var stud_mesh := SphereMesh.new()
				stud_mesh.radius = 0.055 * s
				stud_mesh.height = 0.11 * s
				stud_mesh.material = iron
				stud_mi.mesh = stud_mesh
				stud_mi.position = Vector3(leaf_x
					+ (float(stud) - 1.5) * door_w * 0.11,
					(0.55 + float(band) * 1.05) * s, door_z + 0.20 * s)
				root.add_child(stud_mi)
		var ring := MeshInstance3D.new()
		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = 0.17 * s
		ring_mesh.outer_radius = 0.23 * s
		ring_mesh.rings = 16
		ring_mesh.ring_segments = 8
		ring_mesh.material = iron
		ring.mesh = ring_mesh
		ring.position = Vector3(side * 0.38 * s, 1.55 * s,
			door_z + 0.28 * s)
		root.add_child(ring)
	# Voussoir arch: wedge stones around the semicircle + keystone.
	var arch_r := door_w * 0.5 + 0.55 * s
	for v in 11:
		var va := PI * float(v) / 10.0
		var vp := Vector3(cos(va) * arch_r,
			door_h + 0.3 * s + sin(va) * arch_r * 0.82, door_z + 0.1 * s)
		var voussoir := _tbox(root, vp, Vector3(0.52, 0.95, 0.75) * s,
			stone_pale if v % 2 == 0 else stone_dark)
		voussoir.rotation.z = va - PI * 0.5
	_tbox(root, Vector3(0, door_h + 0.3 * s + arch_r * 0.82 + 0.25 * s,
		door_z + 0.12 * s), Vector3(0.62, 1.25, 0.85) * s, stone_pale)
	# Door jambs with capitals + threshold steps.
	for side in [-1.0, 1.0]:
		_tbox(root, Vector3(side * (door_w * 0.5 + 0.45 * s),
			door_h * 0.52, door_z + 0.05 * s),
			Vector3(0.75, door_h + 0.5, 0.9) * Vector3(s, s, s), stone)
		_tbox(root, Vector3(side * (door_w * 0.5 + 0.45 * s),
			door_h + 0.55 * s, door_z + 0.05 * s),
			Vector3(1.05, 0.42, 1.1) * s, stone_dark)
		_tbox(root, Vector3(side * (door_w * 0.5 + 0.45 * s), 0.35 * s,
			door_z + 0.05 * s), Vector3(1.05, 0.7, 1.1) * s, stone_dark)
	for step in 3:
		_tbox(root, Vector3(0, 0.16 * s + float(step) * 0.05 * s,
			door_z + (1.7 - float(step) * 0.5) * s),
			Vector3(5.4 - float(step) * 0.7, 0.32, 1.0) * s, stone_pale)
	# Emblem disc above the arch.
	var emblem := _cyl(root, Vector3(0, door_h + 3.15 * s, door_z + 0.25 * s),
		0.62 * s, 0.62 * s, 0.18 * s, _emissive(accent, 1.3), 20)
	emblem.rotation.x = PI * 0.5

	# ---- Banners with emblem, on poles either side of the door ----
	for side in [-1.0, 1.0]:
		var bx: float = side * 3.6 * s
		var bz := door_z - 0.9 * s
		_tbox(root, Vector3(bx, 7.9 * s, bz), Vector3(1.7, 0.14, 0.14) * s,
			iron)
		var banner := _tbox(root, Vector3(bx, 5.9 * s, bz),
			Vector3(1.35, 3.9, 0.07) * s,
			_mat(accent.darkened(0.18), 0.9))
		banner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tail := _tbox(root, Vector3(bx, 3.75 * s, bz),
			Vector3(0.95, 0.7, 0.07) * s, _mat(accent.darkened(0.30), 0.9))
		tail.rotation.z = 0.0
		var disc := _cyl(root, Vector3(bx, 6.5 * s, bz + 0.08 * s),
			0.42 * s, 0.42 * s, 0.06 * s,
			_mat(Color(0.96, 0.90, 0.74), 0.8), 18)
		disc.rotation.x = PI * 0.5

	# ---- Braziers flanking the steps (2 OmniLights max) ----
	var torch_positions: Array = []
	for side in [-1.0, 1.0]:
		var bp := Vector3(side * 3.1 * s, 0, door_z + 2.6 * s)
		_cyl(root, bp + Vector3(0, 0.55 * s, 0), 0.30 * s, 0.55 * s,
			1.1 * s, stone_dark, 10)
		_cyl(root, bp + Vector3(0, 1.28 * s, 0), 0.78 * s, 0.42 * s,
			0.42 * s, iron, 12)
		var flame := MeshInstance3D.new()
		var flame_mesh := SphereMesh.new()
		flame_mesh.radius = 0.42 * s
		flame_mesh.height = 1.15 * s
		flame_mesh.radial_segments = 10
		flame_mesh.rings = 6
		flame_mesh.material = _emissive(Color(1.0, 0.60, 0.20), 2.8)
		flame.mesh = flame_mesh
		flame.position = bp + Vector3(0, 1.95 * s, 0)
		root.add_child(flame)
		var core := MeshInstance3D.new()
		var core_mesh := SphereMesh.new()
		core_mesh.radius = 0.22 * s
		core_mesh.height = 0.62 * s
		core_mesh.material = _emissive(Color(1.0, 0.88, 0.52), 3.2)
		core.mesh = core_mesh
		core.position = bp + Vector3(0, 1.85 * s, 0)
		root.add_child(core)
		if bool(opts.get("torch_lights", true)):
			var light := OmniLight3D.new()
			light.position = flame.position
			light.light_color = Color(1.0, 0.68, 0.36)
			light.light_energy = 1.6
			light.omni_range = 15.0 * s
			root.add_child(light)
		torch_positions.append(position + flame.position)
		prop_colliders.append({"pos": position + bp, "radius": 0.85 * s})

	if bool(opts.get("label", true)):
		var plaque := Label3D.new()
		plaque.text = "LABYRINTH TOWER\nDefeat the Floor %d Boss at its top" \
			% floor_num
		plaque.font_size = 72
		plaque.pixel_size = 0.016 * s
		plaque.modulate = Color(1.0, 0.93, 0.76)
		plaque.outline_size = 14
		plaque.outline_modulate = Color(0.08, 0.05, 0.03, 0.95)
		plaque.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		plaque.no_depth_test = false
		plaque.position = Vector3(0, total_h + 10.6 * s, 0)
		root.add_child(plaque)
	var yaw := root.rotation.y
	var door_world := position + Basis(Vector3.UP, yaw) \
		* Vector3(0, 0, door_z + 2.2 * s)
	return {"root": root, "door_pos": door_world,
		"boss_gate_pos": position + Vector3(0, total_h + 4.7 * s, 0),
		"boss_gate_node": gate, "tiers": tiers, "height_m": total_h,
		"torch_positions": torch_positions,
		"colliders": [{"pos": position, "radius": base_r + 0.6}],
		"prop_colliders": prop_colliders,
		"definition": def}


## Sunset vista preset: low warm sun, amber horizon, soft fog. Data only —
## apply_sunset() writes it onto whatever the coordinator passes.
static func sunset_preset(floor_num: int = 1) -> Dictionary:
	var theme := theme_for_floor(floor_num)
	var fog: Color = (theme.palette as Dictionary).fog
	return {
		"name": "Sunset Vista — %s" % theme.name,
		"time_of_day": 0.735,  # just before main.gd's 0.75 sunset
		"sun_elevation_deg": 6.0, "sun_azimuth_deg": -35.0,
		"sun_color": Color(1.0, 0.58, 0.30), "sun_energy": 0.52,
		"sky_top": Color(0.16, 0.24, 0.48),
		"sky_horizon": Color(0.96, 0.55, 0.28),
		"ground_horizon": Color(0.55, 0.34, 0.24),
		"ground_bottom": Color(0.14, 0.10, 0.10),
		"ambient_color": Color(1.0, 0.72, 0.52), "ambient_energy": 0.20,
		"fog_color": fog.lerp(Color(0.95, 0.58, 0.34), 0.65),
		"fog_density": 0.0028,
		"tonemap_exposure": 0.72,
		"camera_hint": {"pitch_deg": 4.0, "fov": 50.0,
			"note": "Frame the tower / world edge against the horizon; "
				+ "keep the sun just out of frame for rim light."},
	}


## Apply the sunset preset (blended 0..1 toward it) to an Environment or
## WorldEnvironment and/or a DirectionalLight3D. Either argument may be
## null. Returns the preset used. Note: main._update_day_night rewrites sun
## and sky every frame, so the coordinator must either pause that update,
## re-apply after it, or drive time_of_day to preset.time_of_day and let
## the normal cycle paint the dusk (recommended for gameplay; this helper
## is for vistas, menus and screenshots).
static func apply_sunset(env_or_node: Variant, sun: DirectionalLight3D,
		preset := {}, blend := 1.0) -> Dictionary:
	var p: Dictionary = preset if not preset.is_empty() else sunset_preset(1)
	var t := clampf(blend, 0.0, 1.0)
	var env: Environment = null
	if env_or_node is WorldEnvironment:
		env = (env_or_node as WorldEnvironment).environment
	elif env_or_node is Environment:
		env = env_or_node
	if env:
		env.fog_enabled = true
		env.fog_light_color = env.fog_light_color.lerp(p.fog_color, t)
		env.fog_density = lerpf(env.fog_density, float(p.fog_density), t)
		env.ambient_light_color = env.ambient_light_color.lerp(
			p.ambient_color, t)
		env.ambient_light_energy = lerpf(env.ambient_light_energy,
			float(p.ambient_energy), t)
		env.tonemap_exposure = lerpf(env.tonemap_exposure,
			float(p.tonemap_exposure), t)
		if env.sky and env.sky.sky_material is ProceduralSkyMaterial:
			var sky := env.sky.sky_material as ProceduralSkyMaterial
			sky.sky_top_color = sky.sky_top_color.lerp(p.sky_top, t)
			sky.sky_horizon_color = sky.sky_horizon_color.lerp(
				p.sky_horizon, t)
			sky.ground_horizon_color = sky.ground_horizon_color.lerp(
				p.ground_horizon, t)
			sky.ground_bottom_color = sky.ground_bottom_color.lerp(
				p.ground_bottom, t)
	if sun:
		sun.light_color = sun.light_color.lerp(p.sun_color, t)
		sun.light_energy = lerpf(sun.light_energy, float(p.sun_energy), t)
		var target := Vector3(-float(p.sun_elevation_deg),
			float(p.sun_azimuth_deg), 0)
		sun.rotation_degrees = sun.rotation_degrees.lerp(target, t)
		sun.shadow_enabled = true
	return p


## Self-check used by tests: every authored theme complete, tower sane.
static func validate() -> Array[String]:
	var errors: Array[String] = []
	for floor_num in THEMES:
		var theme: Dictionary = THEMES[floor_num]
		for key in ["name", "epithet", "biome", "palette", "flora", "fauna",
				"climate", "settlements", "landmarks", "hazards", "status"]:
			if not theme.has(key):
				errors.append("floor %d missing %s" % [floor_num, key])
		for key in ["ground", "tree", "rock", "water", "path", "accent",
				"sky_horizon", "fog"]:
			if not (theme.palette as Dictionary).has(key):
				errors.append("floor %d palette missing %s" % [floor_num, key])
		if (theme.fauna as Array).size() < 4:
			errors.append("floor %d fauna too thin" % floor_num)
		for beast in theme.fauna:
			for key in ["name", "kind", "temperament", "level_band",
					"habitat"]:
				if not (beast as Dictionary).has(key):
					errors.append("floor %d fauna missing %s"
						% [floor_num, key])
		for key in ["temp_c", "humidity", "rainfall", "wind_ms", "notes"]:
			if not (theme.climate as Dictionary).has(key):
				errors.append("floor %d climate missing %s" % [floor_num, key])
	var def := labyrinth_tower(1)
	if not bool(def.boss_gate_at_top) or int(def.tiers) < 3:
		errors.append("labyrinth tower definition incomplete")
	if RAIL_HEIGHT > 0.92:
		errors.append("guard rail no longer jumpable")
	return errors
