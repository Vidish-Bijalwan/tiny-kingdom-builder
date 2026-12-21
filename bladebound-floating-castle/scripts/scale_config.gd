class_name ScaleConfig
extends RefCounted
## LANE 9 scale audit — single source of truth for world scale.
## 1 unit = 1 metre. ROOT CAUSE of "player way too big": KayKit chibi
## models are natively ~2.2 m tall (head top, measured from GLB AABBs
## 2026-12-19), NOT ~1.7 m as the old comments assumed. At the old
## 1.15x the player was 2.52-2.66 m (2.84 m in the Knight helmet,
## 3.45 m in the Mage hat) vs a 2.3 m door and 1.1x villagers.
## Every humanoid is now normalised by its measured native height.
##
## Coordinator wiring: preload this, replace literal scale factors
## per docs/SCALE-PATCHES.md (exact anchors + before/after).

# ---- Real-world targets (metres) ----
const HUMAN_H := 1.80        # player + roster (dwarf = 0.78x = 1.40)
const NPC_H := 1.74          # villagers (slightly under player)
const ADVENTURER_H := 1.80   # named NPC "other players" = player size
const GUARD_H := 1.86        # palace guards, imposing but human
const MINION_H := 1.78       # skeleton minion
const BOSS_H := 2.95         # floor boss: intentionally ~1.65x human
const GOBLIN_SCALE := 0.70   # code goblin 1.78 m -> 1.25 m
const HORSE_SCALE := 0.72    # code horse withers 2.25 -> 1.62 m
const DOOR_H := 2.30         # house door panel (already correct)
const DOOR_W := 1.25
const STOREY_H := 3.54       # house floor 0.42 -> wall top 3.96
const TABLE_H := 0.75        # above interior floor (abs y 1.17)
const BED_LEN := 2.10
const COUNTER_H := 1.00      # above interior floor (abs y 1.42)
const FENCE_H := 1.10
const LAMP_H := 3.00
const HOUSE_FLOOR_Y := 0.42  # interior floor top; player must stand on it

# ---- Movement / camera retune for a 1.80 m character ----
const RUN_SPEED := 5.2       # was 6.8 (3.8 body-lengths/s -> 2.9)
const SPRINT_SPEED := 9.5    # was 12.5; mounted x1.85 = 17.6 gallop
const JUMP_VEL := 6.5        # was 8.5; apex 0.96 m at gravity 22
const CAM_DISTANCE := 7.5    # was 9.5 (same framing, 0.78x character)
const CAM_TARGET_Y := 1.55   # was 1.8
const CAM_TARGET_Y_INSIDE := 1.35
const EYE_Y := 1.45          # was 1.62 (chibi eye line ~1.4)
const BODY_RADIUS := 0.38    # was 0.55 collision radius
const NAMEPLATE_Y := 2.15    # was 2.85
const BAR_Y := 2.05          # enemy hp bar, was 2.85
const BAR_Y_BOSS := 3.35     # was 4.35

## Measured native head-top heights (GLB mesh AABB, excl. hat/helmet/
## weapons — those add: Knight helmet 2.47, Barbarian hat 2.40,
## Mage hat 3.00, Skeleton_Warrior helmet 2.59).
const NATIVE_H := {
	"Knight": 2.31, "Barbarian": 2.19, "Mage": 2.20,
	"Rogue": 2.19, "Rogue_Hooded": 2.25, "Ranger": 2.20,
	"Skeleton_Minion": 2.17, "Skeleton_Warrior": 2.17,
}

## Measured native heights of tree/prop models (GLB/glTF AABB).
const NATIVE_PROP_H := {
	"tree_single_A": 1.20, "tree_single_B": 1.21,
	"trees_A_medium": 1.30, "trees_B_medium": 1.17,
	"trees_A_large": 0.93, "trees_B_large": 1.17,
	"tree_pineTallA": 1.53, "tree_pineRoundA": 1.37,
	"tree_default_fall": 1.71, "tree_oak_fall": 1.23,
	"tree_dead_large": 5.07,
	"barrel": 0.21, "crate_A_big": 0.21, "crate_open": 0.21,
	"building_well_blue": 0.83, "tent": 0.52,
	"fence_wood_straight": 0.55, "fence_wood_straight_gate": 0.65,
	"fence_stone_straight": 0.27, "wall_straight": 1.10,
	"post_lantern": 3.30, "stall-red": 1.24,
}

## Animal template: body top (withers) = 1.56 * s in _spawn_animal.
## s chosen so withers match real animals.
const ANIMAL_S := {
	"Deer": 0.80,    # withers 1.25 (was 1.56, antlers 2.57 -> 2.06)
	"Boar": 0.61,    # withers 0.95 (was 1.33)
	"Wolf": 0.54,    # withers 0.84 (was 1.40)
	"Fox": 0.29,     # withers 0.45 (was 0.97)
	"Rabbit": 0.21,  # back 0.33 (was 0.65 — dog-sized rabbit)
	"Sky Finch": 0.40,
}

## Villain data.scale (1.2-1.6) was authored against the giant
## baseline; multiply by this so humanoid villains land 2.05-2.45 m
## (intentionally larger than the 1.80 m player, documented).
const VILLAIN_SCALE_MULT := 0.68
const TREE_SPIRIT_SCALE := 0.72  # code spirit ~5.0 m -> 3.6 m
const TREE_ENT_SCALE := 1.30     # Elderbark ~5.0 m -> 6.5 m (giant, intended)
# Golem is code-built 4.4 m: keep, documented giant boss.


static func model_key(path: String) -> String:
	return path.get_file().get_basename()


## Scale factor that makes the model at `path` exactly `target_h`
## metres tall (head top for humanoids).
static func scale_for(path: String, target_h: float) -> float:
	var native: float = NATIVE_H.get(model_key(path),
		NATIVE_PROP_H.get(model_key(path), 0.0))
	if native <= 0.0:
		push_warning("ScaleConfig: no native height for " + path)
		return 1.0
	return target_h / native


## Apply a target height to an instanced model node. Returns factor.
static func apply_height(model: Node3D, path: String,
		target_h: float) -> float:
	var f := scale_for(path, target_h)
	model.scale = Vector3.ONE * f
	return f


## Player/roster: 1.80 m, dwarf entry keeps its 0.78 relative scale.
static func character_scale(path: String, roster_scale: float = 1.0) -> float:
	return scale_for(path, HUMAN_H) * roster_scale


## De-chibi proportions (2026-12-21 model evaluation, docs/HERO-MODEL.md):
## no free licence-clean fantasy-anime animated model exists that can
## replace KayKit's 76-clip rig, so proportions are pushed on the real
## model: slender body scale + head-bone shrink. Hair/helmet attached
## to the head bone inherits the shrink. Verified vs Idle animation.
const HEAD_SHRINK := 0.62
const BODY_SLENDER := Vector3(0.72, 1.18, 0.72)

static func dechibi(model: Node3D) -> void:
	var sk := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk == null:
		return
	for bone in ["head", "Head"]:
		var idx := sk.find_bone(bone)
		if idx >= 0:
			sk.set_bone_pose_scale(idx, Vector3.ONE * HEAD_SHRINK)
			return
