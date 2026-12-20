extends RefCounted
## Kavex GameDev-Resources sourced assets (2026-12-20). Licences/credits:
## assets/kavex/CREDITS-*.md and docs/ASSETS.md. CC0 models/textures/audio;
## game-icons CC BY 3.0 (credit required); 3 audio CC-BY (see credits).
## Preload-only registry; spawn() normalises scale via target_height.

const ICONS := [
	"res://assets/kavex/icons/delapouite-backpack.svg",
	"res://assets/kavex/icons/delapouite-bow-arrow.svg",
	"res://assets/kavex/icons/delapouite-chest.svg",
	"res://assets/kavex/icons/delapouite-gauntlet.svg",
	"res://assets/kavex/icons/delapouite-gold-stack.svg",
	"res://assets/kavex/icons/delapouite-health-potion.svg",
	"res://assets/kavex/icons/delapouite-herbs-bundle.svg",
	"res://assets/kavex/icons/delapouite-katana.svg",
	"res://assets/kavex/icons/delapouite-magic-potion.svg",
	"res://assets/kavex/icons/delapouite-spell-book.svg",
	"res://assets/kavex/icons/delapouite-wooden-crate.svg",
	"res://assets/kavex/icons/lorc-angel-wings.svg",
	"res://assets/kavex/icons/lorc-battle-axe.svg",
	"res://assets/kavex/icons/lorc-boots.svg",
	"res://assets/kavex/icons/lorc-breastplate.svg",
	"res://assets/kavex/icons/lorc-broadsword.svg",
	"res://assets/kavex/icons/lorc-crossed-swords.svg",
	"res://assets/kavex/icons/lorc-crown.svg",
	"res://assets/kavex/icons/lorc-crystal-ball.svg",
	"res://assets/kavex/icons/lorc-dragon-head.svg",
	"res://assets/kavex/icons/lorc-fireball.svg",
	"res://assets/kavex/icons/lorc-gems.svg",
	"res://assets/kavex/icons/lorc-magic-swirl.svg",
	"res://assets/kavex/icons/lorc-plain-dagger.svg",
	"res://assets/kavex/icons/lorc-snowflake-1.svg",
	"res://assets/kavex/icons/lorc-sun.svg",
	"res://assets/kavex/icons/lorc-thunder-blade.svg",
	"res://assets/kavex/icons/lorc-tornado.svg",
	"res://assets/kavex/icons/lorc-treasure-map.svg",
	"res://assets/kavex/icons/lorc-visored-helm.svg",
	"res://assets/kavex/icons/lorc-wizard-staff.svg",
	"res://assets/kavex/icons/skoll-open-treasure-chest.svg",
]

const MODELS := [
	"res://assets/kavex/models/animals/chicken.glb",
	"res://assets/kavex/models/animals/cow.glb",
	"res://assets/kavex/models/animals/dog.glb",
	"res://assets/kavex/models/animals/pig.glb",
	"res://assets/kavex/models/animals/sheep.glb",
	"res://assets/kavex/models/kenney/castle-kit/kenney_castle_flag_banner.glb",
	"res://assets/kavex/models/kenney/castle-kit/kenney_castle_gate.glb",
	"res://assets/kavex/models/kenney/castle-kit/kenney_castle_rocks_large.glb",
	"res://assets/kavex/models/kenney/castle-kit/kenney_castle_tower_square.glb",
	"res://assets/kavex/models/kenney/castle-kit/kenney_siege_catapult.glb",
	"res://assets/kavex/models/kenney/mini-characters/kenney_character_knight.glb",
	"res://assets/kavex/models/kenney/mini-characters/kenney_character_zombie.glb",
	"res://assets/kavex/models/kenney/mini-characters/kenney_shield_round.glb",
	"res://assets/kavex/models/kenney/mini-characters/kenney_weapon_bow.glb",
	"res://assets/kavex/models/kenney/mini-characters/kenney_weapon_spear.glb",
	"res://assets/kavex/models/kenney/mini-characters/kenney_weapon_sword.glb",
	"res://assets/kavex/models/kenney/mini-dungeon/kenney_dungeon_barrel.glb",
	"res://assets/kavex/models/kenney/mini-dungeon/kenney_dungeon_chest.glb",
	"res://assets/kavex/models/kenney/mini-dungeon/kenney_dungeon_human.glb",
	"res://assets/kavex/models/kenney/mini-dungeon/kenney_dungeon_orc.glb",
	"res://assets/kavex/models/kenney/mini-dungeon/kenney_dungeon_potion.glb",
	"res://assets/kavex/models/monsters/bat.glb",
	"res://assets/kavex/models/monsters/dragon_evolved.glb",
	"res://assets/kavex/models/monsters/giant.glb",
	"res://assets/kavex/models/monsters/goblin.glb",
	"res://assets/kavex/models/monsters/skeleton.glb",
	"res://assets/kavex/models/monsters/slime.glb",
	"res://assets/kavex/models/nature/mushroom.glb",
	"res://assets/kavex/models/nature/rock.glb",
	"res://assets/kavex/models/nature/rock_large.glb",
	"res://assets/kavex/models/nature/rocks.glb",
	"res://assets/kavex/models/npc/woman_dress.glb",
	"res://assets/kavex/models/props_buildings/bonfire.glb",
	"res://assets/kavex/models/props_buildings/crate.glb",
	"res://assets/kavex/models/props_buildings/fantasy_inn.glb",
	"res://assets/kavex/models/props_buildings/fence.glb",
	"res://assets/kavex/models/props_buildings/fireplace.glb",
	"res://assets/kavex/models/props_buildings/guard_tower.glb",
	"res://assets/kavex/models/props_buildings/house.glb",
	"res://assets/kavex/models/props_buildings/lantern_kay.glb",
	"res://assets/kavex/models/props_buildings/market_stand.glb",
	"res://assets/kavex/models/props_buildings/post_lantern_kay.glb",
	"res://assets/kavex/models/props_buildings/torch.glb",
	"res://assets/kavex/models/props_buildings/well.glb",
	"res://assets/kavex/models/props_buildings/windmill.glb",
	"res://assets/kavex/models/weapons_armour/armor_golden.glb",
	"res://assets/kavex/models/weapons_armour/armor_leather.glb",
	"res://assets/kavex/models/weapons_armour/armor_metal.glb",
	"res://assets/kavex/models/weapons_armour/axe_double.glb",
	"res://assets/kavex/models/weapons_armour/bow_wooden.glb",
	"res://assets/kavex/models/weapons_armour/dagger.glb",
	"res://assets/kavex/models/weapons_armour/shield.glb",
	"res://assets/kavex/models/weapons_armour/shield_celtic_golden.glb",
	"res://assets/kavex/models/weapons_armour/shield_round.glb",
	"res://assets/kavex/models/weapons_armour/staff.glb",
	"res://assets/kavex/models/weapons_armour/sword.glb",
	"res://assets/kavex/models/weapons_armour/sword_b.glb",
]

const TEXTURES := [
	"res://assets/kavex/textures/cliff_side/cliff_side_diff_512.jpg",
	"res://assets/kavex/textures/cliff_side/cliff_side_nor_gl_512.jpg",
	"res://assets/kavex/textures/cliff_side/cliff_side_rough_512.jpg",
	"res://assets/kavex/textures/grass_ground/grass_ground_diff_512.jpg",
	"res://assets/kavex/textures/grass_ground/grass_ground_nor_gl_512.jpg",
	"res://assets/kavex/textures/grass_ground/grass_ground_rough_512.jpg",
	"res://assets/kavex/textures/japanese_cedar_planks/japanese_cedar_planks_diff_512.jpg",
	"res://assets/kavex/textures/japanese_cedar_planks/japanese_cedar_planks_nor_gl_512.jpg",
	"res://assets/kavex/textures/japanese_cedar_planks/japanese_cedar_planks_rough_512.jpg",
	"res://assets/kavex/textures/snow_02/snow_02_diff_512.jpg",
	"res://assets/kavex/textures/snow_02/snow_02_nor_gl_512.jpg",
	"res://assets/kavex/textures/snow_02/snow_02_rough_512.jpg",
]

const AUDIO := [
	"res://assets/kavex/audio/ambience/water_stream.ogg",
	"res://assets/kavex/audio/music/forest_frolic_loop.ogg",
	"res://assets/kavex/audio/music/forest_yellow_witch_loop.ogg",
	"res://assets/kavex/audio/music/town_new_hero_in_town.ogg",
	"res://assets/kavex/audio/sfx/chest_open.ogg",
	"res://assets/kavex/audio/sfx/coin.ogg",
	"res://assets/kavex/audio/sfx/levelup.ogg",
	"res://assets/kavex/audio/sfx/magic_cast1.ogg",
	"res://assets/kavex/audio/sfx/magic_cast2.ogg",
	"res://assets/kavex/audio/sfx/sword_swing1.ogg",
	"res://assets/kavex/audio/sfx/sword_swing2.ogg",
	"res://assets/kavex/audio/sfx/sword_swing3.ogg",
]

static func icon(name: String) -> Texture2D:
	for p in ICONS:
		if p.ends_with("/" + name + ".svg") or p.contains(name):
			return load(p)
	return null

static func spawn(path: String, target_height: float = 0.0) -> Node3D:
	var scene: PackedScene = load(path)
	if scene == null:
		return null
	var node := scene.instantiate() as Node3D
	if node != null and target_height > 0.0:
		var aabb := _aabb(node)
		if aabb.size.y > 0.01:
			var s := target_height / aabb.size.y
			node.scale = Vector3.ONE * s
	return node

static func _aabb(node: Node) -> AABB:
	var result := AABB()
	var first := true
	var stack: Array = [[node, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var xf: Transform3D = item[1]
		if n is Node3D and n != node:
			xf = xf * (n as Node3D).transform
		if n is MeshInstance3D:
			var box: AABB = xf * (n as MeshInstance3D).get_aabb()
			if first:
				result = box
				first = false
			else:
				result = result.merge(box)
		for c in n.get_children():
			stack.append([c, xf])
	return result
