class_name BBSaveCodec
extends RefCounted
## Save-state encode/decode helpers extracted from main.gd (structure
## round 2, Dec 2026). Pure Dictionary transforms: no scene access, no
## file IO (that stays in scripts/save_system.gd), no subsystem calls.
## main.gd resolves every subsystem to_dict() itself, in the original
## order, and passes the results in as `fields`; it likewise assigns
## decoded scalars back at the original points in _load_game, so load
## ordering (floor restore, character rebuild, stat re-apply) is
## unchanged. Only the shape of the saved Dictionary lives here.
##
## Interface:
##   BBSaveCodec.build_state(fields)      -- fields -> saved state dict
##   BBSaveCodec.decode_scalars(state, current)
##       state + current {level, xp, gold, hp} fallbacks -> typed
##       scalars (level/xp/gold/hp/floor/weapon_tier/armor_tier/
##       horse_energy/rested_xp_mult/rested_left_sec)
##   BBSaveCodec.decode_position(state)   -- Vector3, or null
##   BBSaveCodec.encode_bosses(dict)      -- int floor keys -> String
##   BBSaveCodec.decode_bosses(dict)      -- String floor keys -> int


static func encode_bosses(bosses_defeated: Dictionary) -> Dictionary:
	var out := {}
	for f in bosses_defeated:
		out[str(f)] = bool(bosses_defeated[f])
	return out


static func decode_bosses(saved_bosses: Dictionary) -> Dictionary:
	var out := {}
	for f in saved_bosses:
		out[int(f)] = bool(saved_bosses[f])
	return out


## Assemble the slot-1 state Dictionary. `fields` carries every value
## main.gd gathered (appearance index, player position as Vector3,
## subsystem dicts already resolved, raw bosses_defeated, rested
## deadline + elapsed clock); key set and order match the
## pre-extraction literal exactly, including the duplicated
## "floor"/"floor_num" pair older saves rely on.
static func build_state(fields: Dictionary) -> Dictionary:
	var pos: Vector3 = fields.position
	return {"character": fields.character, "level": fields.level,
		"xp": fields.xp, "xp_next": int(fields.get("xp_next", 30)),
		"time_of_day": float(fields.get("time_of_day", 0.35)),
		"mp": float(fields.get("mp", 100.0)),
		"hp_potions": int(fields.get("hp_potions", 0)),
		"mp_potions": int(fields.get("mp_potions", 0)),
		"gold": fields.gold,
		"floor": fields.floor_num, "floor_num": fields.floor_num,
		"hp": fields.hp,
		"position": [pos.x, pos.y, pos.z],
		"inventory": fields.inventory, "stats": fields.stats,
		"quests": fields.quests, "story": fields.story,
		"achievements": fields.achievements,
		"weapon_tier": fields.weapon_tier,
		"armor_tier": fields.armor_tier,
		"menu_appraised": fields.menu_appraised,
		"economy_state": fields.economy_state,
		"calendar": fields.calendar,
		"dive_appearance": fields.dive_appearance,
		"dive_language": fields.dive_language,
		"skill_tree": fields.skill_tree,
		"skill_slots": fields.skill_slots,
		"housing": fields.housing, "dungeon": fields.dungeon,
		"social": fields.social, "traversal": fields.traversal,
		"horse_energy": fields.horse_energy, "pvp": fields.pvp,
		"bosses_defeated": encode_bosses(fields.bosses_defeated),
		"rested_xp_mult": fields.rested_xp_mult,
		"rested_left_sec": maxf(0.0,
			float(fields.rested_until) - float(fields.elapsed)),
		"survival": fields.survival, "w2_state": fields.w2_state,
		"party": fields.party}


## Typed scalar decode with the pre-extraction defaults: level/xp/
## gold/hp fall back to the live values in `current`, gear tiers to
## 0, horse energy to a full 100 (clamped 0..100), rested bonus to
## none. HP is floored at 1 so a save written at 0 HP never loads
## as a walking corpse (B1). Floor prefers "floor_num", then the
## legacy "floor", then 1.
static func decode_scalars(state: Dictionary,
		current: Dictionary) -> Dictionary:
	return {
		"level": int(state.get("level", current.level)),
		"xp": int(state.get("xp", current.xp)),
		"xp_next": maxi(1, int(state.get("xp_next", 30))),
		"time_of_day": fmod(clampf(
			float(state.get("time_of_day", 0.35)), 0.0, 1.0), 1.0),
		"mp": maxf(0.0, float(state.get("mp", 100.0))),
		"gold": int(state.get("gold", current.gold)),
		"hp": maxf(1.0, float(state.get("hp", current.hp))),
		"floor": int(state.get("floor_num", state.get("floor", 1))),
		"weapon_tier": int(state.get("weapon_tier", 0)),
		"armor_tier": int(state.get("armor_tier", 0)),
		"horse_energy": clampf(
			float(state.get("horse_energy", 100.0)), 0.0, 100.0),
		"rested_xp_mult": float(state.get("rested_xp_mult", 1.0)),
		"rested_left_sec": float(state.get("rested_left_sec", 0.0)),
	}


## Saved [x, y, z] -> Vector3; null when absent or malformed, so the
## caller leaves the player where they stand (pre-extraction
## behaviour for any position that was not a 3-element Array).
static func decode_position(state: Dictionary) -> Variant:
	var pos: Variant = state.get("position", [])
	if pos is Array and pos.size() == 3:
		return Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
	return null
