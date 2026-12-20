class_name BBEconomyHelpers
extends RefCounted
## Economy/loot/XP arithmetic extracted from main.gd (structure
## round 2, Dec 2026). Pure helpers only: market simulation stays
## in scripts/economy_depth.gd, item definitions in
## scripts/economy.gd, and every RNG draw stays in main.gd (callers
## pass the rolled value in), so the global RNG sequence and all
## message/HUD side effects are exactly as before extraction.
##
## Interface:
##   stall_list_price(fair)        -- fair price +15%, min 1 gold
##   is_stall_sellable(kind)       -- material/food stacks only
##   brew_ready(cooldown, elapsed) / brew_seconds_left(...)
##   loot_gold(roll, is_boss)      -- rolled gold + boss bonus
##   apply_grants(inventory, loot_items, hp_potions, mp_potions,
##       name_fn, collect_fn) -> {names, hp_potions, mp_potions}
##       name_fn(item_id) -> display name; collect_fn(item_id,
##       count) fires per granted item, interleaved with the
##       inventory mutation exactly as main's loop did
##   xp_gain(amount, xp_mult, rested_mult, survival_mult)
##   rested_mult_at(mult, elapsed, rested_until)
##   xp_next_after(current)        -- next level threshold
##   orb_split(total) -> {count, per, remainder}

const STALL_MARKUP := 1.15
const BREW_COOLDOWN_SEC := 45.0
const BOSS_GOLD_BONUS := 40
const XP_GROWTH := 1.45


static func stall_list_price(fair: int) -> int:
	return maxi(1, int(round(float(fair) * STALL_MARKUP)))


static func is_stall_sellable(kind: String) -> bool:
	return kind in ["material", "food"]


static func brew_ready(cooldown: float, elapsed: float) -> bool:
	return elapsed >= cooldown


static func brew_seconds_left(cooldown: float, elapsed: float) -> int:
	return maxi(0, int(ceil(cooldown - elapsed)))


static func loot_gold(roll: int, is_boss: bool) -> int:
	return roll + (BOSS_GOLD_BONUS if is_boss else 0)


## Grant rolled loot-table items into `inventory` (mutated in
## place; hp/mp potions also sync their counters, which are
## returned for the caller to assign back). Non-positive counts
## are skipped. Display names come from name_fn so this module
## stays free of the item registry.
static func apply_grants(inventory: Dictionary,
		loot_items: Dictionary, hp_potions: int, mp_potions: int,
		name_fn: Callable, collect_fn: Callable) -> Dictionary:
	var names: Array = []
	for item_id in loot_items:
		var count := int(loot_items[item_id])
		if count <= 0:
			continue
		inventory[item_id] = int(inventory.get(item_id, 0)) + count
		if item_id == "hp_potion":
			hp_potions += count
			inventory[item_id] = hp_potions
		elif item_id == "mp_potion":
			mp_potions += count
			inventory[item_id] = mp_potions
		names.append("%s x%d" % [str(name_fn.call(str(item_id))), count])
		collect_fn.call(str(item_id), count)
	return {"names": names, "hp_potions": hp_potions,
		"mp_potions": mp_potions}


static func rested_mult_at(mult: float, elapsed: float,
		rested_until: float) -> float:
	return mult if elapsed < rested_until else 1.0


static func xp_gain(amount: int, xp_mult: float, rested_mult: float,
		survival_mult: float) -> int:
	return int(round(float(amount) * xp_mult * rested_mult
		* survival_mult))


static func xp_next_after(current: int) -> int:
	return int(current * XP_GROWTH)


## XP orb split: 3..9 orbs, even share each, remainder on the
## first orb (caller adds it at index 0).
static func orb_split(total: int) -> Dictionary:
	var count := clampi(int(total / 4.0), 3, 9)
	var per := int(total / float(count))
	return {"count": count, "per": per,
		"remainder": total - per * count}
