class_name BBWeaponsArmour
extends RefCounted
## Bladebound weapons / armour variety (round 7, Lane W2).
##
## Four systems, all original names/data, wired live in main.gd:
##  1. WEAPON MOVESETS — every weapon kind (sword, greatsword, katana,
##     axe, spear, dagger, dual, bow, crossbow + new rapier / mace /
##     glaive / scythe) has its own swing time, stamina, reach, arc,
##     damage, knockback, crit, 3-hit combo multipliers + names, and a
##     finisher effect on hit 3 (bleed / stagger / pierce / launch /
##     sunder / focus). main.gd _attack() reads moveset(kind) instead
##     of the old hardcoded dicts, so a dagger really is fast+short and
##     a greatsword really is slow, wide and launching.
##  2. THROWING WEAPONS — an off-hand pouch independent of the main
##     weapon: Throwing Knives (fast, bleed, consumable), Shuriken
##     (3-star fan, high crit, consumable) and a Boomerang (no ammo,
##     flies out, curves back, can hit on both legs, must be caught).
##     Throw: middle-mouse TAP or [F7]; cycle: Shift+tap / Shift+[F7].
##     (Every letter key is already bound in main.gd and [Q] rotates
##     the camera, so the pouch lives on the mouse + F-row. [F6] is
##     the Armoury.) Ammo is bought in the Armoury and drops from
##     fallen enemies; the boomerang is never consumed.
##  3. ARMOUR SETS — 6 sets x 5 pieces (helm/chest/gloves/legs/boots).
##     Pieces are bought with real gold in the Armoury, equipped per
##     slot (mixing sets is allowed), and 2 / 4 / 5-piece set bonuses
##     stack into one mods dict main.gd folds into HP/mana/stamina,
##     defence, damage, crit, move speed, regen, throw damage and
##     blocking. Equipped pieces also render as a coloured armour
##     shell on the player (build_armour_shell).
##  4. SHIELDS — 9 shields with real stats: block reduction, parry
##     window, block stamina cost, move-speed while equipped, shield
##     bash damage (block + left-click) and a special (spike thorns,
##     buckler riposte, tower wall, crystal mana refund...). Creator
##     cycling and the Armoury both select from the same registry.
##
## State is one JSON-safe Dictionary (default_state/ensure_state),
## saved verbatim by main.gd like economy_state. All builders are
## code-built meshes (no external assets), matching _code_weapon.

const UiKitRef = preload("res://scripts/ui_kit.gd")
const SelfRef = preload("res://scripts/weapons_armour.gd")
const PerfRef = preload("res://scripts/perf_core.gd")

# ---- 1. Weapon movesets ----------------------------------------------------
## swing: seconds between attacks · stamina: per swing · reach: metres
## arc_dot: facing dot needed to hit (lower = wider arc) · dmg: damage
## multiplier vs the 16+4*level base · combo: per-hit multipliers
## kb: knockback · crit: added crit chance · lunge: lock-on lunge reach
## finisher: effect id applied on combo hit 3 (see FINISHERS).
const MOVESETS := {
	"sword": {"label": "One-Handed Sword", "swing": 0.38, "anim_speed": 1.35,
		"stamina": 8.0, "reach": 2.7, "arc_dot": 0.25, "dmg": 1.0, "kb": 0.8,
		"crit": 0.0, "lunge": 2.7, "combo": [1.0, 1.0, 1.45],
		"combo_names": ["Horizontal Arc", "Diagonal Fang", "Vertical Starfall"],
		"finisher": "focus",
		"desc": "Balanced arcs; the finisher refunds stamina."},
	"greatsword": {"label": "Greatsword", "swing": 0.52, "anim_speed": 1.02,
		"stamina": 13.0, "reach": 3.15, "arc_dot": -0.05, "dmg": 1.38, "kb": 1.7,
		"crit": 0.0, "lunge": 2.4, "combo": [1.0, 1.05, 1.6],
		"combo_names": ["Avalanche", "Cyclone", "Cathedral Fall"],
		"finisher": "launch",
		"desc": "Slow, huge, wide. The finisher launches everything it touches."},
	"katana": {"label": "Katana", "swing": 0.30, "anim_speed": 1.65,
		"stamina": 7.0, "reach": 2.8, "arc_dot": 0.35, "dmg": 1.06, "kb": 0.55,
		"crit": 0.06, "lunge": 3.1, "combo": [1.0, 1.0, 1.5],
		"combo_names": ["Iai Draw", "Falling Petal", "Moonlit Sever"],
		"finisher": "bleed",
		"desc": "Fast drawn cuts, extra crit; the finisher opens a bleeding wound."},
	"axe": {"label": "Axe & Hammer", "swing": 0.50, "anim_speed": 1.0,
		"stamina": 12.0, "reach": 2.6, "arc_dot": 0.05, "dmg": 1.3, "kb": 1.35,
		"crit": 0.0, "lunge": 2.3, "combo": [1.0, 1.1, 1.55],
		"combo_names": ["Whirlwind", "Armor Splitter", "Worldsplitter"],
		"finisher": "sunder",
		"desc": "Heavy heads. The finisher sunders armour (+damage taken)."},
	"spear": {"label": "Spear & Lance", "swing": 0.42, "anim_speed": 1.25,
		"stamina": 8.0, "reach": 3.6, "arc_dot": 0.55, "dmg": 1.08, "kb": 0.7,
		"crit": 0.02, "lunge": 3.4, "combo": [1.0, 1.0, 1.5],
		"combo_names": ["Thrust", "Spiral Pierce", "Heaven Piercer"],
		"finisher": "pierce",
		"desc": "Longest reach, narrow line; the finisher pierces for bonus damage."},
	"dagger": {"label": "Dagger", "swing": 0.23, "anim_speed": 1.95,
		"stamina": 5.0, "reach": 2.15, "arc_dot": 0.4, "dmg": 0.72, "kb": 0.3,
		"crit": 0.12, "lunge": 2.9, "combo": [1.0, 1.0, 1.35],
		"combo_names": ["Rapid Bite", "Shadow Stitch", "Thousand Cuts"],
		"finisher": "bleed",
		"desc": "Fastest blade, shortest reach, highest crit; finisher bleeds."},
	"dual": {"label": "Dual Blades", "swing": 0.27, "anim_speed": 1.8,
		"stamina": 6.0, "reach": 2.45, "arc_dot": 0.1, "dmg": 0.85, "kb": 0.45,
		"crit": 0.07, "lunge": 3.0, "combo": [1.0, 1.05, 1.45],
		"combo_names": ["Double Circular", "Cross Fang", "Eclipse Requiem"],
		"finisher": "focus",
		"desc": "Two blades, wide fast arcs; the finisher refunds stamina."},
	"rapier": {"label": "Rapier", "swing": 0.26, "anim_speed": 1.85,
		"stamina": 6.0, "reach": 3.0, "arc_dot": 0.62, "dmg": 0.88, "kb": 0.35,
		"crit": 0.10, "lunge": 3.5, "combo": [1.0, 1.05, 1.55],
		"combo_names": ["Linear", "Fleche", "Starlight Thrust"],
		"finisher": "pierce",
		"desc": "Needle thrusts on a line, long lunge; finisher pierces."},
	"mace": {"label": "Mace", "swing": 0.46, "anim_speed": 1.08,
		"stamina": 11.0, "reach": 2.5, "arc_dot": 0.15, "dmg": 1.18, "kb": 1.5,
		"crit": 0.0, "lunge": 2.2, "combo": [1.0, 1.05, 1.5],
		"combo_names": ["Judgement", "Bell Toll", "Oathbreaker"],
		"finisher": "stagger",
		"desc": "Crushing blunt hits; the finisher staggers and cancels wind-ups."},
	"glaive": {"label": "Glaive", "swing": 0.44, "anim_speed": 1.18,
		"stamina": 9.0, "reach": 3.4, "arc_dot": 0.0, "dmg": 1.12, "kb": 0.9,
		"crit": 0.03, "lunge": 3.0, "combo": [1.0, 1.05, 1.5],
		"combo_names": ["Gale Sweep", "Crescent Moon", "Storm Harvest"],
		"finisher": "bleed",
		"desc": "Polearm sweeps: spear reach with a sword's arc; finisher bleeds."},
	"scythe": {"label": "War Scythe", "swing": 0.48, "anim_speed": 1.1,
		"stamina": 11.0, "reach": 3.2, "arc_dot": -0.15, "dmg": 1.22, "kb": 1.0,
		"crit": 0.08, "lunge": 2.6, "combo": [1.0, 1.1, 1.6],
		"combo_names": ["Reaping Arc", "Soul Harvest", "Final Moon"],
		"finisher": "sunder",
		"desc": "Widest arc in the game; the finisher sunders armour."},
	"bow": {"label": "Bow", "swing": 0.45, "anim_speed": 1.3,
		"stamina": 6.0, "reach": 42.0, "arc_dot": 1.0, "dmg": 1.15, "kb": 0.5,
		"crit": 0.05, "lunge": 0.0, "combo": [1.0, 1.0, 1.3],
		"combo_names": ["Quick Shot", "Quick Shot", "Piercing Arrow"],
		"finisher": "pierce", "ranged": true, "proj_speed": 34.0,
		"desc": "Fast arrows; every third shot pierces harder."},
	"crossbow": {"label": "Crossbow", "swing": 0.72, "anim_speed": 0.95,
		"stamina": 9.0, "reach": 46.0, "arc_dot": 1.0, "dmg": 1.55, "kb": 0.9,
		"crit": 0.03, "lunge": 0.0, "combo": [1.0, 1.0, 1.35],
		"combo_names": ["Heavy Bolt", "Heavy Bolt", "Sundering Bolt"],
		"finisher": "sunder", "ranged": true, "proj_speed": 40.0,
		"desc": "Slow reload, brutal bolts; every third bolt sunders."},
}

## Finisher status effects (applied by main.gd to the enemy dict and
## ticked in _w2_tick_status; magnitudes scale with player level there).
const FINISHERS := {
	"bleed": {"label": "Bleeding", "seconds": 4.0, "dps_frac": 0.35,
		"desc": "Wound bleeds for 4s."},
	"stagger": {"label": "Staggered", "seconds": 1.1, "dps_frac": 0.0,
		"desc": "Staggers the foe, cancelling its wind-up."},
	"pierce": {"label": "Pierced", "seconds": 0.0, "dps_frac": 0.0,
		"bonus_frac": 0.45, "desc": "+45% damage on the finisher itself."},
	"launch": {"label": "Launched", "seconds": 0.9, "dps_frac": 0.0,
		"desc": "Knocks the foe back and staggers it."},
	"sunder": {"label": "Sundered", "seconds": 6.0, "dps_frac": 0.0,
		"taken_mult": 1.25, "desc": "Foe takes +25% damage for 6s."},
	"focus": {"label": "Focused", "seconds": 0.0, "dps_frac": 0.0,
		"stamina_refund": 14.0, "desc": "Refunds 14 stamina on a landed finisher."},
}


static func moveset(kind: String) -> Dictionary:
	return MOVESETS.get(kind, MOVESETS["sword"])


static func is_ranged(kind: String) -> bool:
	return bool(moveset(kind).get("ranged", false))


static func combo_name(kind: String, swing: int) -> String:
	var names: Array = moveset(kind).combo_names
	return str(names[clampi(swing, 0, names.size() - 1)])


static func combo_mult(kind: String, swing: int) -> float:
	var mults: Array = moveset(kind).combo
	return float(mults[clampi(swing, 0, mults.size() - 1)])


static func moveset_line(kind: String) -> String:
	var m := moveset(kind)
	return "%s · %.2fs swing · reach %.1fm · dmg x%.2f · finisher %s" % [
		str(m.label), float(m.swing), float(m.reach), float(m.dmg),
		str(FINISHERS[str(m.finisher)].label)]


# ---- 2. Throwing weapons ---------------------------------------------------
## count: projectiles per throw (shuriken fans 3) · fan_deg: spread
## ammo: consumable (boomerang returns instead) · effect: status on hit.
const THROWABLES := {
	"knife": {"name": "Throwing Knives", "glyph": "🗡", "count": 1,
		"fan_deg": 0.0, "speed": 30.0, "dmg": 0.85, "crit": 0.08,
		"cooldown": 0.38, "stamina": 4.0, "ammo": true, "effect": "bleed",
		"pack": 6, "pack_price": 30, "color": Color(0.82, 0.86, 0.92),
		"desc": "Fast knife, bleeding wound."},
	"shuriken": {"name": "Shuriken", "glyph": "✦", "count": 3,
		"fan_deg": 9.0, "speed": 27.0, "dmg": 0.42, "crit": 0.16,
		"cooldown": 0.55, "stamina": 5.0, "ammo": true, "effect": "",
		"pack": 9, "pack_price": 36, "color": Color(0.55, 0.85, 0.95),
		"desc": "Fan of 3 stars, high crit."},
	"boomerang": {"name": "Skywood Boomerang", "glyph": "◠", "count": 1,
		"fan_deg": 0.0, "speed": 24.0, "dmg": 1.0, "crit": 0.04,
		"cooldown": 0.9, "stamina": 6.0, "ammo": false, "effect": "stagger",
		"pack": 0, "pack_price": 0, "color": Color(0.85, 0.62, 0.3),
		"desc": "Out and back, hits both ways."},
}
const THROWABLE_ORDER := ["knife", "shuriken", "boomerang"]


static func throwable_def(id: String) -> Dictionary:
	return THROWABLES.get(id, THROWABLES["knife"])


# ---- 4. Shields ------------------------------------------------------------
## Keyed by the code/name main.gd's SHIELD_REGISTRY carries.
## reduction: fraction of blocked damage negated · parry_mult: parry
## window scale (base 0.18s) · stamina_mult: block stamina cost scale
## move_mult: move speed while equipped · bash: shield-bash damage base
## special: thorns / riposte / wall / mana / none.
const SHIELDS := {
	"none": {"name": "No Shield", "reduction": 0.45, "parry_mult": 1.15,
		"stamina_mult": 0.8, "move_mult": 1.0, "bash": 0.0, "special": "none",
		"desc": "Bare-arm guard. Weak block, nimble parry, no bash."},
	"Round_Shield": {"name": "Round Shield", "reduction": 0.78, "parry_mult": 1.0,
		"stamina_mult": 1.0, "move_mult": 0.99, "bash": 10.0, "special": "none",
		"desc": "The balanced climber's shield. Bash: block + click."},
	"heater_shield": {"name": "Teal Heater Shield", "reduction": 0.82,
		"parry_mult": 0.9, "stamina_mult": 0.9, "move_mult": 0.98, "bash": 12.0,
		"special": "none", "desc": "Sturdy heater plate; cheaper blocks."},
	"viking_shield": {"name": "Viking Round Shield", "reduction": 0.74,
		"parry_mult": 1.1, "stamina_mult": 0.95, "move_mult": 0.99, "bash": 14.0,
		"special": "riposte", "desc": "Wide parry window; parries hit back harder."},
	"Spike_Shield": {"name": "Spike Shield", "reduction": 0.76, "parry_mult": 0.95,
		"stamina_mult": 1.0, "move_mult": 0.98, "bash": 16.0, "special": "thorns",
		"desc": "Blocked blows bite the attacker (thorns); savage bash."},
	"buckler": {"name": "Duelist Buckler", "reduction": 0.62, "parry_mult": 1.6,
		"stamina_mult": 0.65, "move_mult": 1.0, "bash": 8.0, "special": "riposte",
		"desc": "Tiny, fast, made for parries. Weak passive block."},
	"kite_shield": {"name": "Aurelion Kite Shield", "reduction": 0.86,
		"parry_mult": 0.85, "stamina_mult": 0.85, "move_mult": 0.96, "bash": 13.0,
		"special": "none", "desc": "Palace-guard kite plate. Strong, slightly slow."},
	"tower_shield": {"name": "Warden Tower Shield", "reduction": 0.92,
		"parry_mult": 0.6, "stamina_mult": 0.7, "move_mult": 0.9, "bash": 20.0,
		"special": "wall", "desc": "A walking wall. Best block, slowest feet, huge bash."},
	"crystal_aegis": {"name": "Crystal Aegis", "reduction": 0.8, "parry_mult": 1.05,
		"stamina_mult": 0.9, "move_mult": 0.98, "bash": 11.0, "special": "mana",
		"desc": "Sky-crystal aegis; blocks and parries refund mana."},
}


static func shield_stats(key: String) -> Dictionary:
	return SHIELDS.get(key, SHIELDS["none"])


## Resolve a blocked hit. dt = seconds since block was pressed.
## Returns {result: parry|block, damage_mult, reduction}.
static func shield_block_result(key: String, dt: float,
		block_bonus := 0.0) -> Dictionary:
	var s := shield_stats(key)
	var window := 0.18 * float(s.parry_mult)
	if dt >= 0.0 and dt <= window:
		return {"result": "parry", "damage_mult": 0.0,
			"reduction": 1.0, "window": window}
	var reduction := clampf(float(s.reduction) + block_bonus, 0.0, 0.97)
	return {"result": "block", "damage_mult": 1.0 - reduction,
		"reduction": reduction, "window": window}


static func shield_line(key: String) -> String:
	var s := shield_stats(key)
	return "Block %d%% · parry x%.2f · bash %d · spd %d%%" % [
		int(round(float(s.reduction) * 100.0)), float(s.parry_mult),
		int(s.bash), int(round(float(s.move_mult) * 100.0))]


# ---- 3. Armour sets --------------------------------------------------------
## 6 sets x 5 slots. Piece defence/weight/price derive from set tier +
## slot (piece_def), so the table stays honest and compact. Bonuses at
## 2 / 4 / 5 equipped pieces of the same set; mixing sets stacks the
## tiers you actually reach. Bonus values feed mods_for_state().
const ARMOUR_SLOTS := ["helm", "chest", "gloves", "legs", "boots"]
const SLOT_LABELS := {"helm": "Helm", "chest": "Chest", "gloves": "Gloves",
	"legs": "Legs", "boots": "Boots"}
const SLOT_DEF_FRAC := {"helm": 0.55, "chest": 1.0, "gloves": 0.4,
	"legs": 0.8, "boots": 0.45}
const SLOT_PRICE_FRAC := {"helm": 0.7, "chest": 1.0, "gloves": 0.45,
	"legs": 0.8, "boots": 0.5}

const ARMOUR_SETS := {
	"militia": {"name": "Emberfall Militia Mail", "tier": 1,
		"primary": Color(0.55, 0.6, 0.66), "accent": Color(0.12, 0.5, 0.52),
		"pieces": {"helm": "Militia Coif", "chest": "Militia Mail",
			"gloves": "Militia Gloves", "legs": "Militia Greaves",
			"boots": "Militia Boots"},
		"desc": "Starter-town issue. Honest steel, teal trim.",
		"bonus2": {"max_stamina": 15.0}, "bonus2_text": "+15 max stamina",
		"bonus4": {"defense_flat": 2.0}, "bonus4_text": "+2 defence",
		"bonus5": {"block_bonus": 0.06}, "bonus5_text": "+6% block reduction"},
	"stalker": {"name": "Pinehollow Stalker Leathers", "tier": 2,
		"primary": Color(0.32, 0.42, 0.28), "accent": Color(0.55, 0.4, 0.22),
		"pieces": {"helm": "Stalker Hood", "chest": "Stalker Leathers",
			"gloves": "Stalker Gloves", "legs": "Stalker Leggings",
			"boots": "Stalker Boots"},
		"desc": "Forest leathers for quiet feet and thrown steel.",
		"bonus2": {"move_mult": 0.04}, "bonus2_text": "+4% move speed",
		"bonus4": {"crit_chance": 0.05}, "bonus4_text": "+5% crit chance",
		"bonus5": {"throw_mult": 0.25}, "bonus5_text": "+25% throwing damage"},
	"tideweave": {"name": "Millbrook Tideweave", "tier": 2,
		"primary": Color(0.2, 0.45, 0.62), "accent": Color(0.75, 0.9, 0.95),
		"pieces": {"helm": "Tideweave Circlet", "chest": "Tideweave Robe",
			"gloves": "Tideweave Gloves", "legs": "Tideweave Skirt",
			"boots": "Tideweave Slippers"},
		"desc": "River-mage weave that drinks mana back.",
		"bonus2": {"max_mana": 25.0}, "bonus2_text": "+25 max mana",
		"bonus4": {"mana_regen_mult": 0.3}, "bonus4_text": "+30% mana regen",
		"bonus5": {"hp_regen": 0.8}, "bonus5_text": "Regenerate 0.8 HP/s"},
	"ronin": {"name": "Ashen Ronin Garb", "tier": 3,
		"primary": Color(0.16, 0.15, 0.18), "accent": Color(0.82, 0.18, 0.2),
		"pieces": {"helm": "Ronin Headband", "chest": "Ronin Gi",
			"gloves": "Ronin Wraps", "legs": "Ronin Hakama",
			"boots": "Ronin Sandals"},
		"desc": "Ash-black duelist garb with a crimson streak.",
		"bonus2": {"crit_chance": 0.04}, "bonus2_text": "+4% crit chance",
		"bonus4": {"damage_mult": 0.07}, "bonus4_text": "+7% weapon damage",
		"bonus5": {"stamina_regen_mult": 0.35},
		"bonus5_text": "+35% stamina regen"},
	"gilded": {"name": "Aurelion Gilded Plate", "tier": 4,
		"primary": Color(0.85, 0.7, 0.38), "accent": Color(0.96, 0.92, 0.82),
		"pieces": {"helm": "Gilded Great Helm", "chest": "Gilded Cuirass",
			"gloves": "Gilded Gauntlets", "legs": "Gilded Cuisses",
			"boots": "Gilded Sabatons"},
		"desc": "Palace-guard plate. Heavy, radiant, unmistakable.",
		"bonus2": {"max_hp": 25.0}, "bonus2_text": "+25 max HP",
		"bonus4": {"defense_flat": 3.0}, "bonus4_text": "+3 defence",
		"bonus5": {"damage_mult": 0.08, "move_mult": -0.03},
		"bonus5_text": "+8% weapon damage, -3% move speed"},
	"warden": {"name": "Frostmere Warden Plate", "tier": 4,
		"primary": Color(0.62, 0.74, 0.85), "accent": Color(0.25, 0.4, 0.6),
		"pieces": {"helm": "Warden Helm", "chest": "Warden Plate",
			"gloves": "Warden Gauntlets", "legs": "Warden Greaves",
			"boots": "Warden Boots"},
		"desc": "Ice-lake warden plate, built to hold a gate alone.",
		"bonus2": {"defense_flat": 2.5}, "bonus2_text": "+2.5 defence",
		"bonus4": {"max_hp": 35.0}, "bonus4_text": "+35 max HP",
		"bonus5": {"block_bonus": 0.08}, "bonus5_text": "+8% block reduction"},
}
const ARMOUR_SET_ORDER := ["militia", "stalker", "tideweave", "ronin",
	"gilded", "warden"]


static func piece_id(set_id: String, slot: String) -> String:
	return "%s:%s" % [set_id, slot]


static func piece_def(pid: String) -> Dictionary:
	var parts := pid.split(":")
	if parts.size() != 2 or not ARMOUR_SETS.has(parts[0]) \
			or not ARMOUR_SLOTS.has(parts[1]):
		return {}
	var set_id: String = parts[0]
	var slot: String = parts[1]
	var s: Dictionary = ARMOUR_SETS[set_id]
	var tier := int(s.tier)
	return {"id": pid, "set_id": set_id, "slot": slot,
		"name": str(s.pieces[slot]), "set_name": str(s.name), "tier": tier,
		"defense": snappedf((1.1 + tier * 0.55)
			* float(SLOT_DEF_FRAC[slot]), 0.1),
		"weight": snappedf((1.2 + tier * 0.9)
			* float(SLOT_DEF_FRAC[slot]) * 2.2, 0.1),
		"price": int(round((70.0 + tier * tier * 55.0)
			* float(SLOT_PRICE_FRAC[slot]))),
		"primary": s.primary, "accent": s.accent}


static func all_piece_ids() -> Array:
	var out: Array = []
	for set_id in ARMOUR_SET_ORDER:
		for slot in ARMOUR_SLOTS:
			out.append(piece_id(set_id, slot))
	return out


# ---- State (JSON-safe) -----------------------------------------------------
static func default_state() -> Dictionary:
	var owned: Array = []
	var equipped := {}
	for slot in ARMOUR_SLOTS:
		owned.append(piece_id("militia", slot))
		equipped[slot] = piece_id("militia", slot)
	return {"throwable": "knife",
		"ammo": {"knife": 12, "shuriken": 18},
		"owned": owned, "equipped": equipped}


static func ensure_state(state: Dictionary) -> Dictionary:
	var d := default_state()
	for key in d:
		if not state.has(key):
			state[key] = d[key]
	if not THROWABLES.has(str(state.throwable)):
		state.throwable = "knife"
	if not (state.ammo is Dictionary):
		state.ammo = d.ammo
	for id in ["knife", "shuriken"]:
		state.ammo[id] = maxi(0, int(state.ammo.get(id, 0)))
	if not (state.owned is Array):
		state.owned = d.owned
	if not (state.equipped is Dictionary):
		state.equipped = d.equipped
	# Drop unknown pieces; an equipped piece is always owned.
	var owned: Array = []
	for pid in state.owned:
		if not piece_def(str(pid)).is_empty() and not owned.has(str(pid)):
			owned.append(str(pid))
	for slot in ARMOUR_SLOTS:
		var pid := str(state.equipped.get(slot, ""))
		if piece_def(pid).is_empty() or str(piece_def(pid).slot) != slot:
			state.equipped[slot] = ""
		elif not owned.has(pid):
			owned.append(pid)
	state.owned = owned
	return state


static func ammo_of(state: Dictionary, id: String) -> int:
	if not bool(throwable_def(id).ammo):
		return -1  # infinite (boomerang)
	return int(state.ammo.get(id, 0))


static func cycle_throwable(state: Dictionary, dir := 1) -> String:
	var idx := THROWABLE_ORDER.find(str(state.throwable))
	idx = wrapi(idx + dir, 0, THROWABLE_ORDER.size())
	state.throwable = THROWABLE_ORDER[idx]
	return str(state.throwable)


## Consume one throw. Returns {ok, msg}.
static func consume_throw(state: Dictionary) -> Dictionary:
	var id := str(state.throwable)
	var def := throwable_def(id)
	if bool(def.ammo):
		if int(state.ammo.get(id, 0)) <= 0:
			return {"ok": false,
				"msg": "Out of %s — buy a pack in the Armoury [F6]." % def.name}
		state.ammo[id] = int(state.ammo[id]) - 1
	return {"ok": true, "msg": ""}


static func buy_ammo(state: Dictionary, id: String, gold: int) -> Dictionary:
	var def := throwable_def(id)
	if not bool(def.ammo):
		return {"ok": false, "gold": gold, "msg": "%s needs no ammo." % def.name}
	if gold < int(def.pack_price):
		return {"ok": false, "gold": gold,
			"msg": "Need %d gold for %s x%d." % [int(def.pack_price),
				def.name, int(def.pack)]}
	state.ammo[id] = int(state.ammo.get(id, 0)) + int(def.pack)
	return {"ok": true, "gold": gold - int(def.pack_price),
		"msg": "Bought %s x%d (%d in pouch)." % [def.name, int(def.pack),
			int(state.ammo[id])]}


static func add_ammo_drop(state: Dictionary, id: String, n: int) -> void:
	if bool(throwable_def(id).ammo) and n > 0:
		state.ammo[id] = int(state.ammo.get(id, 0)) + n


static func buy_piece(state: Dictionary, pid: String, gold: int) -> Dictionary:
	var def := piece_def(pid)
	if def.is_empty():
		return {"ok": false, "gold": gold, "msg": "Unknown armour piece."}
	if state.owned.has(pid):
		return {"ok": false, "gold": gold, "msg": "Already owned: %s." % def.name}
	if gold < int(def.price):
		return {"ok": false, "gold": gold,
			"msg": "Need %d gold for %s." % [int(def.price), def.name]}
	state.owned.append(pid)
	return {"ok": true, "gold": gold - int(def.price),
		"msg": "Bought %s (%s)." % [def.name, def.set_name]}


## Equip an owned piece (or unequip with pid=""). Returns {ok,msg}.
static func equip_piece(state: Dictionary, pid: String) -> Dictionary:
	if pid == "":
		return {"ok": false, "msg": "Pick a piece to equip."}
	var def := piece_def(pid)
	if def.is_empty():
		return {"ok": false, "msg": "Unknown armour piece."}
	if not state.owned.has(pid):
		return {"ok": false, "msg": "Buy %s first (%d gold)." % [def.name,
			int(def.price)]}
	state.equipped[str(def.slot)] = pid
	return {"ok": true, "msg": "Equipped %s." % def.name}


static func set_counts(state: Dictionary) -> Dictionary:
	var counts := {}
	for slot in ARMOUR_SLOTS:
		var pid := str(state.equipped.get(slot, ""))
		if pid != "":
			var set_id := str(piece_def(pid).set_id)
			counts[set_id] = int(counts.get(set_id, 0)) + 1
	return counts


static func default_mods() -> Dictionary:
	return {"max_hp": 0.0, "max_mana": 0.0, "max_stamina": 0.0,
		"defense_flat": 0.0, "damage_mult": 1.0, "crit_chance": 0.0,
		"move_mult": 1.0, "stamina_regen_mult": 1.0,
		"mana_regen_mult": 1.0, "hp_regen": 0.0, "throw_mult": 1.0,
		"block_bonus": 0.0, "weight": 0.0}


## Fold equipped piece defence + every reached set tier into one mods
## dict. *_mult keys are additive bonuses on a 1.0 base in the tables.
static func mods_for_state(state: Dictionary) -> Dictionary:
	var mods := default_mods()
	for slot in ARMOUR_SLOTS:
		var pid := str(state.equipped.get(slot, ""))
		if pid == "":
			continue
		var def := piece_def(pid)
		mods.defense_flat = float(mods.defense_flat) + float(def.defense)
		mods.weight = float(mods.weight) + float(def.weight)
	var counts := set_counts(state)
	for set_id in counts:
		var n := int(counts[set_id])
		var s: Dictionary = ARMOUR_SETS[set_id]
		for tier_n in [2, 4, 5]:
			if n >= tier_n:
				var bonus: Dictionary = s["bonus%d" % tier_n]
				for key in bonus:
					mods[key] = float(mods[key]) + float(bonus[key])
	return mods


## Human lines: active set tiers + what the next tier needs.
static func set_bonus_lines(state: Dictionary) -> Array:
	var lines: Array = []
	var counts := set_counts(state)
	for set_id in ARMOUR_SET_ORDER:
		var n := int(counts.get(set_id, 0))
		if n == 0:
			continue
		var s: Dictionary = ARMOUR_SETS[set_id]
		var active: Array = []
		for tier_n in [2, 4, 5]:
			if n >= tier_n:
				active.append("%dpc %s" % [tier_n, str(s["bonus%d_text" % tier_n])])
		var next_text := "full set"
		for tier_n in [2, 4, 5]:
			if n < tier_n:
				next_text = "next %dpc: %s" % [tier_n,
					str(s["bonus%d_text" % tier_n])]
				break
		lines.append("%s %d/5 — %s (%s)" % [str(s.name), n,
			" · ".join(PackedStringArray(active)) if not active.is_empty()
				else "no bonus yet", next_text])
	return lines


static func summary_line(state: Dictionary) -> String:
	var id := str(state.throwable)
	var ammo := ammo_of(state, id)
	var ammo_text := "∞" if ammo < 0 else "x%d" % ammo
	var counts := set_counts(state)
	var best := ""
	var best_n := 0
	for set_id in counts:
		if int(counts[set_id]) > best_n:
			best_n = int(counts[set_id])
			best = str(ARMOUR_SETS[set_id].name)
	return "%s %s %s · %s %d/5 · Armoury [F6] · Throw [MMB tap/F7]" % [
		str(throwable_def(id).glyph), str(throwable_def(id).name), ammo_text,
		best if best != "" else "No armour set", best_n]


# ---- Code-built visuals ----------------------------------------------------
static func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	m.metallic_specular = 0.25
	return m


static func _emissive(color: Color, energy := 1.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


static func _box(parent: Node, pos: Vector3, size: Vector3,
		color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _sphere(parent: Node, pos: Vector3, radius: float,
		color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 14
	mesh.rings = 8
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _cyl(parent: Node, pos: Vector3, r_top: float, r_bot: float,
		height: float, color: Color, segments := 14) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bot
	mesh.height = height
	mesh.radial_segments = segments
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _torus(parent: Node, pos: Vector3, inner: float, outer: float,
		color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 28
	mesh.ring_segments = 8
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


## New W2 weapons. Root rotated PI like main._code_weapon so the blade
## (+Y) sits correctly in handslot.r. Returns null for unknown codes.
static func build_weapon(code: String) -> Node3D:
	var root := Node3D.new()
	root.rotation.y = PI
	var steel := Color(0.8, 0.84, 0.9)
	var gold_col := Color(0.85, 0.62, 0.22)
	var dark := Color(0.16, 0.13, 0.15)
	match code:
		"crimson_rapier":
			var blade := _box(root, Vector3(0, 0.95, 0),
				Vector3(0.035, 1.3, 0.07), steel)
			blade.mesh.material = _emissive(Color(0.9, 0.92, 0.98), 0.7)
			var tip := _cyl(root, Vector3(0, 1.68, 0), 0.001, 0.035, 0.18, steel)
			tip.scale.z = 0.6
			# Swept cup guard: torus + crimson quillons.
			var cup := _sphere(root, Vector3(0, 0.34, 0), 0.17, gold_col)
			cup.scale = Vector3(1, 0.55, 1)
			for side in [-1.0, 1.0]:
				var q := _box(root, Vector3(side * 0.2, 0.3, 0),
					Vector3(0.26, 0.045, 0.045), Color(0.8, 0.16, 0.2))
				q.rotation.z = side * -0.35
			_box(root, Vector3(0, 0.14, 0), Vector3(0.07, 0.3, 0.07), dark)
			_sphere(root, Vector3(0, -0.04, 0), 0.07, Color(0.8, 0.16, 0.2))
		"oathkeeper_mace":
			_cyl(root, Vector3(0, 0.45, 0), 0.045, 0.055, 1.0,
				Color(0.35, 0.24, 0.14))
			for i in 3:
				_torus(root, Vector3(0, 0.1 + i * 0.14, 0), 0.055, 0.085,
					gold_col)  # B1: ring around Y handle, no rotation
			var head := _sphere(root, Vector3(0, 1.12, 0), 0.24, steel)
			head.scale = Vector3(1, 1.12, 1)
			for i in 8:
				var a := TAU * float(i) / 8.0
				var spike := _cyl(root, Vector3(sin(a) * 0.3, 1.12,
					cos(a) * 0.3), 0.001, 0.05, 0.24, gold_col, 8)
				spike.rotation.z = PI / 2.0
				spike.rotation.y = -a
			var top := _cyl(root, Vector3(0, 1.48, 0), 0.001, 0.07, 0.3,
				gold_col, 8)
			top.mesh.material = _emissive(Color(1.0, 0.75, 0.3), 1.4)
		"gale_glaive":
			_cyl(root, Vector3(0, 0.8, 0), 0.04, 0.05, 2.0,
				Color(0.3, 0.42, 0.3))
			var blade := _box(root, Vector3(0, 2.05, 0.14),
				Vector3(0.045, 0.85, 0.3), steel)
			blade.rotation.x = -0.22
			blade.mesh.material = _emissive(Color(0.65, 0.95, 0.8), 1.1)
			var edge := _box(root, Vector3(0, 2.12, 0.31),
				Vector3(0.03, 0.8, 0.05), Color(0.92, 0.98, 0.95))
			edge.rotation.x = -0.22
			_torus(root, Vector3(0, 1.66, 0), 0.06, 0.1, gold_col)  # B1: XZ ring
			var tassel := _box(root, Vector3(0.09, 1.45, 0),
				Vector3(0.05, 0.4, 0.05), Color(0.2, 0.7, 0.45))
			tassel.rotation.z = 0.18
		"frostbrand_scythe":
			_cyl(root, Vector3(0, 0.85, 0), 0.04, 0.05, 2.1, dark)
			for i in 5:
				var seg := _box(root, Vector3(0, 1.95 - i * 0.07,
					0.24 + i * 0.34),
					Vector3(0.045, 0.24 - i * 0.03, 0.48), steel)
				seg.rotation.x = 0.1 + i * 0.26
				seg.mesh.material = _emissive(Color(0.6, 0.85, 1.0),
					1.5 - i * 0.2)
			var gem := _sphere(root, Vector3(0, 1.9, 0), 0.1, Color.WHITE)
			gem.mesh.material = _emissive(Color(0.45, 0.8, 1.0), 2.4)
			_box(root, Vector3(0, 0.5, 0.12), Vector3(0.06, 0.3, 0.06),
				Color(0.4, 0.3, 0.18)).rotation.x = 0.5
		"sunspire_crossbow":
			_box(root, Vector3(0, 0.45, 0), Vector3(0.1, 0.95, 0.14),
				Color(0.45, 0.3, 0.16))
			_box(root, Vector3(0, 0.86, 0.1), Vector3(0.07, 0.07, 0.5), steel)
			for side in [-1.0, 1.0]:
				var limb := _box(root, Vector3(side * 0.42, 0.82, -0.05),
					Vector3(0.8, 0.06, 0.09), Color(0.6, 0.42, 0.2))
				limb.rotation.z = side * 0.16
				limb.rotation.y = side * -0.3
			_box(root, Vector3(0, 0.8, -0.24), Vector3(1.15, 0.025, 0.025),
				Color(0.92, 0.9, 0.85))
			var sun := _sphere(root, Vector3(0, 0.55, 0.1), 0.09, Color.WHITE)
			sun.mesh.material = _emissive(Color(1.0, 0.72, 0.25), 2.2)
			_box(root, Vector3(0, 0.1, -0.08), Vector3(0.09, 0.3, 0.12), dark)
		"thornwood_longbow":
			for i in 9:
				var t := (float(i) / 8.0 - 0.5) * 2.0
				var seg := _box(root, Vector3(0, 0.8 + t * 0.85,
					-absf(t) * 0.4 + 0.12), Vector3(0.055, 0.34, 0.08),
					Color(0.38, 0.3, 0.18))
				seg.rotation.x = t * 0.6
				if i % 2 == 0:
					var thorn := _cyl(root, Vector3(0.07, 0.8 + t * 0.85,
						-absf(t) * 0.4 + 0.12), 0.001, 0.03, 0.16,
						Color(0.45, 0.65, 0.3), 6)
					thorn.rotation.z = -PI / 2.4
			_box(root, Vector3(0, 0.8, -0.3), Vector3(0.02, 1.78, 0.02),
				Color(0.92, 0.9, 0.85))
			var leaf := _sphere(root, Vector3(0, 0.8, 0.16), 0.08, Color.WHITE)
			leaf.mesh.material = _emissive(Color(0.5, 0.95, 0.45), 1.9)
		"longsword", "greatsword":
			# B1 fallback: registry node weapons (1H_Sword/2H_Sword) only
			# exist in Knight.glb; every other character got an invisible
			# weapon. Code-built equivalent, same +Y blade convention.
			var big := code == "greatsword"
			var bl := 1.55 if big else 1.18
			_box(root, Vector3(0, 0.32 + bl * 0.5, 0),
				Vector3(0.065, bl, 0.19 if big else 0.16), steel)
			var tip2 := _cyl(root, Vector3(0, 0.36 + bl, 0), 0.001,
				0.085 if big else 0.07, 0.2, steel, 4)
			tip2.scale.z = 0.45
			_box(root, Vector3(0, 0.3, 0),
				Vector3(0.46 if big else 0.38, 0.07, 0.12), gold_col)
			_cyl(root, Vector3(0, 0.13, 0), 0.045, 0.05,
				0.42 if big else 0.3, dark)
			_sphere(root, Vector3(0, -0.06, 0), 0.08, gold_col)
		"knife_plain":
			# B1 fallback: Knife/Knife_Offhand only exist in Rogue GLBs.
			_box(root, Vector3(0, 0.55, 0), Vector3(0.05, 0.55, 0.13), steel)
			var ktip := _cyl(root, Vector3(0, 0.9, 0), 0.001, 0.06, 0.16, steel, 4)
			ktip.scale.z = 0.5
			_box(root, Vector3(0, 0.26, 0), Vector3(0.24, 0.05, 0.09), gold_col)
			_cyl(root, Vector3(0, 0.12, 0), 0.04, 0.045, 0.26, dark)
		"crossbow_plain":
			# B1 fallback: 1H_Crossbow only exists in Rogue GLBs.
			_box(root, Vector3(0, 0.42, 0), Vector3(0.1, 0.9, 0.14),
				Color(0.45, 0.3, 0.16))
			_box(root, Vector3(0, 0.8, 0.08), Vector3(0.06, 0.06, 0.46), steel)
			for side in [-1.0, 1.0]:
				var limb := _box(root, Vector3(side * 0.4, 0.78, -0.04),
					Vector3(0.76, 0.055, 0.085), Color(0.6, 0.42, 0.2))
				limb.rotation.z = side * 0.14
				limb.rotation.y = side * -0.28
			_box(root, Vector3(0, 0.76, -0.22), Vector3(1.08, 0.022, 0.022),
				Color(0.92, 0.9, 0.85))
			_box(root, Vector3(0, 0.08, -0.07), Vector3(0.09, 0.28, 0.11), dark)
		_:
			root.free()
			return null
	PerfRef.merge_static_children(root)  # perf: parts -> 1-3 draws
	return root


## New W2 shields, built facing +Z like main._code_shield.
static func build_shield(code: String) -> Node3D:
	var root := Node3D.new()
	var steel := Color(0.72, 0.77, 0.84)
	var gold_col := Color(0.85, 0.62, 0.22)
	match code:
		"buckler":
			var disc := _cyl(root, Vector3.ZERO, 0.3, 0.3, 0.06, steel, 24)
			disc.rotation.x = PI / 2.0
			_torus(root, Vector3(0, 0, 0.02), 0.27, 0.33, gold_col) \
				.rotation.x = PI / 2.0
			var boss := _sphere(root, Vector3(0, 0, 0.07), 0.12,
				Color(0.8, 0.16, 0.2))
			boss.scale = Vector3(1, 1, 0.6)
			for i in 6:
				var a := TAU * float(i) / 6.0
				_sphere(root, Vector3(sin(a) * 0.22, cos(a) * 0.22, 0.05),
					0.028, gold_col)
		"kite_shield":
			_box(root, Vector3(0, 0.22, 0), Vector3(0.72, 0.62, 0.09),
				Color(0.88, 0.82, 0.66))
			var taper := _box(root, Vector3(0, -0.3, 0),
				Vector3(0.5, 0.55, 0.09), Color(0.88, 0.82, 0.66))
			taper.rotation.z = 0.0
			var tip := _box(root, Vector3(0, -0.66, 0),
				Vector3(0.34, 0.34, 0.09), Color(0.88, 0.82, 0.66))
			tip.rotation.z = PI / 4.0
			_box(root, Vector3(0, 0.52, 0.03), Vector3(0.8, 0.12, 0.1),
				gold_col)
			_box(root, Vector3(0, 0.02, 0.06), Vector3(0.14, 1.05, 0.05),
				gold_col)
			_box(root, Vector3(0, 0.28, 0.06), Vector3(0.56, 0.13, 0.05),
				gold_col)
			var gem := _sphere(root, Vector3(0, 0.28, 0.11), 0.08, Color.WHITE)
			gem.mesh.material = _emissive(Color(0.3, 0.6, 1.0), 2.0)
		"tower_shield":
			_box(root, Vector3(0, 0, 0), Vector3(0.85, 1.55, 0.1),
				Color(0.5, 0.58, 0.68))
			_box(root, Vector3(0, 0.72, 0.04), Vector3(0.92, 0.14, 0.12),
				steel)
			_box(root, Vector3(0, -0.72, 0.04), Vector3(0.92, 0.14, 0.12),
				steel)
			for sx in [-0.4, 0.4]:
				_box(root, Vector3(sx, 0, 0.04), Vector3(0.12, 1.5, 0.12),
					steel)
			_box(root, Vector3(0, 0, 0.07), Vector3(0.16, 1.3, 0.06),
				Color(0.25, 0.4, 0.6))
			for ry in [-0.55, -0.2, 0.2, 0.55]:
				for rx in [-0.4, 0.4]:
					_sphere(root, Vector3(rx, ry, 0.11), 0.035, gold_col)
			var boss := _sphere(root, Vector3(0, 0.1, 0.12), 0.14, gold_col)
			boss.scale = Vector3(1, 1, 0.6)
		"crystal_aegis":
			var disc := _cyl(root, Vector3.ZERO, 0.52, 0.52, 0.07,
				Color.WHITE, 6)
			disc.rotation.x = PI / 2.0
			disc.mesh.material = _emissive(Color(0.45, 0.8, 1.0), 1.2)
			_torus(root, Vector3(0, 0, 0.02), 0.48, 0.56, gold_col) \
				.rotation.x = PI / 2.0
			var core := _sphere(root, Vector3(0, 0, 0.09), 0.16, Color.WHITE)
			core.mesh.material = _emissive(Color(0.7, 0.95, 1.0), 2.6)
			core.scale = Vector3(1, 1, 0.55)
			for i in 6:
				var a := TAU * float(i) / 6.0 + PI / 6.0
				var shard := _cyl(root, Vector3(sin(a) * 0.42, cos(a) * 0.42,
					0.06), 0.001, 0.05, 0.22, Color.WHITE, 6)
				shard.mesh.material = _emissive(Color(0.55, 0.9, 1.0), 1.8)
				shard.rotation.x = PI / 2.0
		"round_shield_plain", "spike_shield_plain":
			# B1 fallback: Round_Shield/Spike_Shield only exist in
			# Knight.glb; other characters carried an invisible shield.
			var disc2 := _cyl(root, Vector3.ZERO, 0.52, 0.52, 0.08,
				Color(0.52, 0.36, 0.2), 24)
			disc2.rotation.x = PI / 2.0
			_torus(root, Vector3(0, 0, 0.02), 0.47, 0.56, steel) \
				.rotation.x = PI / 2.0
			var boss2 := _sphere(root, Vector3(0, 0, 0.09), 0.16, steel)
			boss2.scale = Vector3(1, 1, 0.65)
			if code == "spike_shield_plain":
				var spike := _cyl(root, Vector3(0, 0, 0.3), 0.001, 0.09,
					0.42, steel, 10)
				spike.rotation.x = PI / 2.0
				for i in 8:
					var a2 := TAU * float(i) / 8.0
					var rim_spike := _cyl(root,
						Vector3(sin(a2) * 0.52, cos(a2) * 0.52, 0.05),
						0.001, 0.04, 0.2, steel, 6)
					rim_spike.rotation.x = PI / 2.0
		_:
			root.free()
			return null
	PerfRef.merge_static_children(root)  # perf: parts -> 1-3 draws
	return root


## Throwable projectile visuals. Knife tip points -Z (look_at forward);
## shuriken/boomerang lie in XZ so main can spin them around Y.
static func build_throwable(id: String) -> Node3D:
	var root := Node3D.new()
	match id:
		"knife":
			var blade := _box(root, Vector3(0, 0, -0.16),
				Vector3(0.045, 0.09, 0.34), Color(0.85, 0.89, 0.95))
			blade.mesh.material = _emissive(Color(0.85, 0.9, 1.0), 0.55)
			var tip := _cyl(root, Vector3(0, 0, -0.4), 0.001, 0.045, 0.16,
				Color(0.9, 0.93, 0.98), 8)
			tip.rotation.x = -PI / 2.0
			tip.scale.x = 0.55
			_box(root, Vector3(0, 0, 0.05), Vector3(0.16, 0.05, 0.05),
				Color(0.85, 0.62, 0.22))
			_cyl(root, Vector3(0, 0, 0.17), 0.035, 0.04, 0.2,
				Color(0.2, 0.14, 0.1), 8).rotation.x = PI / 2.0
		"shuriken":
			for i in 4:
				var a := TAU * float(i) / 4.0
				var point := _box(root, Vector3(sin(a) * 0.17, 0,
					cos(a) * 0.17), Vector3(0.09, 0.03, 0.3),
					Color(0.6, 0.88, 0.98))
				point.rotation.y = a
				point.mesh.material = _emissive(Color(0.55, 0.9, 1.0), 1.0)
			_cyl(root, Vector3.ZERO, 0.09, 0.09, 0.045,
				Color(0.3, 0.4, 0.5), 12)
			var gem := _sphere(root, Vector3(0, 0.03, 0), 0.045, Color.WHITE)
			gem.mesh.material = _emissive(Color(0.5, 0.95, 1.0), 2.2)
		"boomerang":
			for i in 7:
				var t := float(i) / 6.0
				var a := lerpf(-1.15, 1.15, t)
				var seg := _box(root, Vector3(sin(a) * 0.42, 0,
					-cos(a) * 0.42 + 0.42), Vector3(0.3, 0.045, 0.13),
					Color(0.85, 0.62, 0.3))
				seg.rotation.y = -a
			for side in [-1.0, 1.0]:
				var tip := _sphere(root, Vector3(side * 0.38, 0, 0.72), 0.08,
					Color.WHITE)
				tip.mesh.material = _emissive(Color(1.0, 0.6, 0.2), 1.9)
				tip.scale = Vector3(1, 0.45, 1)
			var core := _sphere(root, Vector3(0, 0.03, 0.02), 0.07,
				Color.WHITE)
			core.mesh.material = _emissive(Color(1.0, 0.75, 0.3), 2.2)
	PerfRef.merge_static_children(root)  # perf: parts -> 1-3 draws
	return root


## Armour shell worn over the player model: only equipped slots render,
## each in its set colours. Origin at the feet, facing +Z.
static func build_armour_shell(state: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "ArmourShell"
	for slot in ARMOUR_SLOTS:
		var pid := str(state.equipped.get(slot, ""))
		if pid == "":
			continue
		var def := piece_def(pid)
		var primary: Color = def.primary
		var accent: Color = def.accent
		match slot:
			"helm":
				var band := _torus(root, Vector3(0, 1.84, 0), 0.23, 0.3,
					primary)
				band.rotation.x = 0.1
				var crest := _box(root, Vector3(0, 2.04, -0.04),
					Vector3(0.07, 0.26, 0.56), accent)
				crest.rotation.x = -0.1
				var gem := _sphere(root, Vector3(0, 1.84, 0.29), 0.055,
					Color.WHITE)
				gem.mesh.material = _emissive(accent.lightened(0.35), 1.8)
			"chest":
				_box(root, Vector3(0, 1.34, 0), Vector3(0.58, 0.58, 0.42),
					primary)
				_box(root, Vector3(0, 1.56, 0.22), Vector3(0.46, 0.09, 0.04),
					accent)
				_box(root, Vector3(0, 1.18, 0.22), Vector3(0.46, 0.07, 0.04),
					accent.darkened(0.1))
				var chest_gem := _sphere(root, Vector3(0, 1.4, 0.23), 0.07,
					Color.WHITE)
				chest_gem.mesh.material = _emissive(
					accent.lightened(0.3), 1.7)
				chest_gem.scale = Vector3(1, 1.25, 0.55)
				_box(root, Vector3(0, 1.02, 0), Vector3(0.54, 0.14, 0.4),
					accent.darkened(0.15))
				for side in [-1.0, 1.0]:
					var pauldron := _sphere(root,
						Vector3(side * 0.4, 1.56, 0), 0.17,
						primary.darkened(0.08))
					pauldron.scale = Vector3(1.05, 0.72, 1.05)
					_sphere(root, Vector3(side * 0.4, 1.63, 0), 0.08, accent) \
						.scale = Vector3(1.2, 0.5, 1.2)
			"gloves":
				for side in [-1.0, 1.0]:
					var glove := _sphere(root, Vector3(side * 0.58, 1.02, 0),
						0.13, primary)
					glove.scale = Vector3(0.9, 1.15, 0.9)
					_torus(root, Vector3(side * 0.58, 1.14, 0), 0.09, 0.14,
						accent)
			"legs":
				for side in [-1.0, 1.0]:
					_box(root, Vector3(side * 0.19, 0.72, 0),
						Vector3(0.26, 0.52, 0.3), primary)
					_box(root, Vector3(side * 0.19, 0.5, 0.14),
						Vector3(0.2, 0.16, 0.06), accent)
				_box(root, Vector3(0, 0.98, 0), Vector3(0.56, 0.12, 0.4),
					accent.darkened(0.1))
			"boots":
				for side in [-1.0, 1.0]:
					_box(root, Vector3(side * 0.19, 0.2, 0.03),
						Vector3(0.24, 0.4, 0.3), primary)
					_box(root, Vector3(side * 0.19, 0.06, 0.12),
						Vector3(0.24, 0.12, 0.42), accent.darkened(0.2))
	# Perf: 25 static shell parts -> vertex-colour merge + 2 gems.
	PerfRef.merge_static_children(root)
	return root


# ---- Armoury panel [F6] ----------------------------------------------------
## Snapshot panel (main rebuilds after every action, like menu_equipment).
## ctx: {gold, level, weapons: [{name, kind}], weapon_idx,
##       shields: [{name, key}], shield_idx, state}
## callbacks: equip_weapon(i), equip_shield(i), select_throwable(id),
##   buy_ammo(id), buy_piece(pid), equip_piece(pid), close()
static func _row_button(text: String, selected: bool, height := 54.0) -> Button:
	var b := UiKitRef.button(text, Vector2(0, height), selected, 13)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	return b


static func _column(title: String, width: float) -> Array:
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(width, 0)
	v.add_theme_constant_override("separation", 6)
	v.add_child(UiKitRef.label(title, 16, UiKitRef.GOLD_BRIGHT,
		{"title": true, "weight": 800, "spacing": 1.0, "shadow": true}))
	v.add_child(UiKitRef.gold_rule())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 5)
	scroll.add_child(list)
	v.add_child(scroll)
	return [v, list]


static func make_panel(ctx: Dictionary, callbacks: Dictionary) -> Control:
	var state: Dictionary = ctx.state
	var root := Control.new()
	root.name = "ArmouryPanel"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var panel := UiKitRef.make_ancient_panel("leather")
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -620.0
	panel.offset_right = 620.0
	panel.offset_top = -345.0
	panel.offset_bottom = 345.0
	root.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	margin.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	var title := UiKitRef.title_label("◆  Armoury", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.add_child(title)
	var mods := mods_for_state(state)
	head.add_child(UiKitRef.label("Gold %d · Lv%d · armour def +%.1f · %.1f kg" % [
		int(ctx.gold), int(ctx.level), float(mods.defense_flat),
		float(mods.weight)], 15, UiKitRef.TEXT, {"bold": true, "shadow": true}))
	var close_btn := UiKitRef.button("Close [F6]", Vector2(130, 40), false, 14)
	close_btn.pressed.connect(func() -> void:
		if callbacks.has("close"):
			callbacks.close.call())
	head.add_child(close_btn)
	v.add_child(head)
	v.add_child(UiKitRef.gold_rule())
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cols)

	# Weapons column: every registry weapon with its moveset.
	var wcol := _column("WEAPONS — MOVESETS", 350.0)
	cols.add_child(wcol[0])
	var weapons: Array = ctx.weapons
	for i in weapons.size():
		var w: Dictionary = weapons[i]
		var m := moveset(str(w.kind))
		var equipped := i == int(ctx.weapon_idx)
		var b := _row_button("%s%s\n%.2fs swing · reach %.1fm · dmg x%.2f\nfinisher: %s" % [
			"◆ " if equipped else "", str(w.name), float(m.swing),
			float(m.reach), float(m.dmg),
			str(FINISHERS[str(m.finisher)].label)], equipped, 66.0)
		var idx := i
		b.pressed.connect(func() -> void:
			if callbacks.has("equip_weapon"):
				callbacks.equip_weapon.call(idx))
		wcol[1].add_child(b)

	# Middle column: throwing pouch + shields.
	var mcol := _column("THROWING POUCH · SHIELDS", 350.0)
	cols.add_child(mcol[0])
	for id in THROWABLE_ORDER:
		var def := throwable_def(id)
		var selected: bool = str(state.throwable) == id
		var ammo := ammo_of(state, id)
		var ammo_text := "returns to hand" if ammo < 0 else "x%d in pouch" % ammo
		var b := _row_button("%s%s %s — %s\n%s" % [
			"◆ " if selected else "", str(def.glyph), str(def.name),
			ammo_text, str(def.desc)], selected, 58.0)
		var tid: String = id
		b.pressed.connect(func() -> void:
			if callbacks.has("select_throwable"):
				callbacks.select_throwable.call(tid))
		mcol[1].add_child(b)
		if bool(def.ammo):
			var buy := _row_button("Buy %s x%d — %d gold" % [str(def.name),
				int(def.pack), int(def.pack_price)], false, 36.0)
			buy.disabled = int(ctx.gold) < int(def.pack_price)
			buy.pressed.connect(func() -> void:
				if callbacks.has("buy_ammo"):
					callbacks.buy_ammo.call(tid))
			mcol[1].add_child(buy)
	mcol[1].add_child(UiKitRef.label("SHIELDS — block + click = bash", 14,
		UiKitRef.GOLD_BRIGHT, {"title": true, "weight": 800, "shadow": true}))
	var shields: Array = ctx.shields
	for i in shields.size():
		var s: Dictionary = shields[i]
		var equipped := i == int(ctx.shield_idx)
		var b := _row_button("%s%s\n%s" % [
			"◆ " if equipped else "", str(s.name),
			shield_line(str(s.key))], equipped, 54.0)
		var idx := i
		b.pressed.connect(func() -> void:
			if callbacks.has("equip_shield"):
				callbacks.equip_shield.call(idx))
		mcol[1].add_child(b)

	# Armour column: sets, bonus progress, buy/equip per piece.
	var acol := _column("ARMOUR SETS — 2/4/5-PIECE BONUSES", 440.0)
	cols.add_child(acol[0])
	var counts := set_counts(state)
	for set_id in ARMOUR_SET_ORDER:
		var s: Dictionary = ARMOUR_SETS[set_id]
		var n := int(counts.get(set_id, 0))
		acol[1].add_child(UiKitRef.label("%s  %d/5" % [str(s.name), n], 15,
			UiKitRef.GOLD_BRIGHT, {"bold": true, "shadow": true, "wrap": true}))
		acol[1].add_child(UiKitRef.label(
			"%s\n2pc %s · 4pc %s · 5pc %s" % [str(s.desc),
				str(s.bonus2_text), str(s.bonus4_text), str(s.bonus5_text)],
			12, UiKitRef.TEXT_DIM, {"wrap": true, "shadow": true}))
		for slot in ARMOUR_SLOTS:
			var pid := piece_id(set_id, slot)
			var def := piece_def(pid)
			var owned: bool = state.owned.has(pid)
			var equipped: bool = str(state.equipped.get(slot, "")) == pid
			var status := "◆ EQUIPPED" if equipped else \
				("owned — click to equip" if owned else
					"buy %d gold" % int(def.price))
			var b := _row_button("%s — %s · def +%.1f · %.1f kg\n%s" % [
				str(def.name), str(SLOT_LABELS[slot]), float(def.defense),
				float(def.weight), status], equipped, 50.0)
			if not owned and int(ctx.gold) < int(def.price):
				b.disabled = true
			var piece: String = pid
			var is_owned := owned
			b.pressed.connect(func() -> void:
				if is_owned:
					if callbacks.has("equip_piece"):
						callbacks.equip_piece.call(piece)
				elif callbacks.has("buy_piece"):
					callbacks.buy_piece.call(piece))
			acol[1].add_child(b)

	var active := set_bonus_lines(state)
	v.add_child(UiKitRef.label(
		"Active: %s" % (" · ".join(PackedStringArray(active))
			if not active.is_empty() else "no set bonus yet")
		+ "   |   Throw: middle-mouse tap / [F7] · Cycle pouch: Shift+tap / Shift+[F7]"
		+ " · Shield bash: hold Ctrl/C + click",
		13, UiKitRef.TEXT, {"wrap": true, "shadow": true}))
	return root
