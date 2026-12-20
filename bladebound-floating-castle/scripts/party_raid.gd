extends RefCounted
## Lane V2 — party / raid / Switch.
##
## Party: the leader plus up to MAX_COMPANIONS (6) recruited NPC
## companions — the six named town adventurers. Each has a role
## (tank / dps / healer / support) that drives companion AI:
## follow in formation, attack the leader's fight, heal the lowest
## ally, taunt, retreat when badly hurt.
##
## Switch (the SAO-style aggro swap): the leader calls "Switch!" and
## the nearest ready companion dashes in, strikes the leader's
## target and takes its aggro — threat is transferred, the leader's
## threat drops, and the leader gets a short window where the enemy
## will not re-target them. Per-companion + global cooldowns stop
## Switch spam; tanks hold the transferred threat best.
##
## Raid: up to MAX_RAID_PARTIES (8) parties, A–H. Party A is the
## player's own party (live data from main.gd); B–H are named NPC
## squads whose frame data (names/roles/levels/HP/MP) is simulated
## here so raid frames always have honest, moving data to show.
##
## This module owns rules/state only; main.gd owns nodes, HP and UI.
## tick() returns event dicts main turns into banners/chat/sfx.

const MAX_COMPANIONS := 6          # recruited NPC companions
const MAX_PARTY_MEMBERS := 7       # leader + 6 companions
const MAX_RAID_PARTIES := 8        # parties A..H
const RAID_PARTY_SIZE := 6         # members per NPC raid squad
const RECRUIT_RANGE := 15.0        # metres to recruit face-to-face
const SWITCH_GLOBAL_CD := 5.0      # s between Switch calls
const SWITCH_COMPANION_CD := 9.0   # s before the same companion again
const SWITCH_WINDOW := 4.0         # s enemy won't re-target leader
const SWITCH_RANGE := 30.0         # companion must be this close
const HEAL_THRESHOLD := 0.68       # heal ally at/below this HP frac
const HEAL_CD := 3.2
const HEAL_RANGE := 18.0
const TAUNT_CD := 8.0
const RETREAT_FRAC := 0.22         # companion falls back below this
const FOLLOW_TELEPORT := 55.0      # catch-up teleport beyond this
const AGGRO_LEASH := 48.0          # threat ignored beyond this range
const THREAT_DECAY := 0.012        # fraction/sec threat decay
const ORDERS := ["follow", "attack", "hold"]
const ORDER_LABELS := {
	"follow": "Follow — formation, fight what attacks us",
	"attack": "Attack — hunt nearby monsters freely",
	"hold": "Hold — stay put, only heal/taunt",
}
const ROLE_GLYPHS := {"tank": "⛨", "dps": "⚔", "healer": "✚",
	"support": "◆", "leader": "★"}
const ROLE_COLORS := {
	"tank": Color(0.45, 0.70, 1.0), "dps": Color(1.0, 0.55, 0.40),
	"healer": Color(0.45, 0.95, 0.55), "support": Color(0.85, 0.70, 1.0),
	"leader": Color(1.0, 0.88, 0.45),
}
# Threat generated per point of damage/healing, by role.
const THREAT_MULT := {"tank": 2.4, "dps": 1.0, "healer": 0.55,
	"support": 0.8, "leader": 1.0}
## The six recruitable town adventurers (names match main.gd spawns).
const ROSTER := {
	"TankBhai": {"role": "tank", "class_label": "Shield Barbarian",
		"dmg": 0.75, "heal": 0.0, "speed": 4.4, "blurb": "Holds the line; taunts monsters off you."},
	"SirLootalot": {"role": "tank", "class_label": "Knight",
		"dmg": 0.85, "heal": 0.0, "speed": 4.5, "blurb": "Armoured wall with a greedy streak."},
	"FenwickFox": {"role": "dps", "class_label": "Hooded Rogue",
		"dmg": 1.25, "heal": 0.0, "speed": 5.4, "blurb": "Fast blades, faster feet."},
	"MiraThorn": {"role": "dps", "class_label": "Thorn Rogue",
		"dmg": 1.15, "heal": 0.0, "speed": 5.2, "blurb": "Poisoned daggers, no mercy."},
	"ShadowFox": {"role": "dps", "class_label": "Shadow Rogue",
		"dmg": 1.35, "heal": 0.0, "speed": 5.6, "blurb": "Strikes from the blind side."},
	"HealzPls": {"role": "healer", "class_label": "Field Mage",
		"dmg": 0.55, "heal": 26.0, "speed": 4.8, "blurb": "Keeps the party standing. Mostly."},
}
## Raid squads B..H: [squad name, [[member, role, level], ...]].
const RAID_SQUADS := [
	["Emberfall Regulars", [["Captain Brann", "tank", 15], ["Pell", "dps", 12],
		["Sister Wren", "healer", 13], ["Oddo", "dps", 11],
		["Marla", "support", 12], ["Fen", "dps", 10]]],
	["Thornwall Company", [["Ser Aldis", "tank", 16], ["Vex", "dps", 14],
		["Mother Sable", "healer", 15], ["Rook", "dps", 13],
		["Ilya", "support", 13], ["Tam", "dps", 12]]],
	["Riverlight Guild", [["Borin", "tank", 14], ["Sella", "dps", 13],
		["Brother Ansel", "healer", 14], ["Kite", "dps", 12],
		["Noor", "support", 12], ["Pip", "dps", 10]]],
	["Ashen Vow", [["Dame Corvane", "tank", 17], ["Hex", "dps", 15],
		["Father Lumen", "healer", 16], ["Strix", "dps", 14],
		["Vesna", "support", 14], ["Garr", "dps", 13]]],
	["Copper Kettle Crew", [["Big Marta", "tank", 13], ["Juno", "dps", 11],
		["Old Tamlin", "healer", 12], ["Rex", "dps", 11],
		["Bibi", "support", 11], ["Sprocket", "dps", 9]]],
	["Night Cartographers", [["Warden Isolde", "tank", 15], ["Quill", "dps", 13],
		["Sister Noct", "healer", 14], ["Atlas", "support", 13],
		["Moth", "dps", 12], ["Vela", "dps", 12]]],
	["Last Lantern", [["Ser Ember", "tank", 18], ["Ash", "dps", 16],
		["Mother Dawn", "healer", 17], ["Cinder", "dps", 15],
		["Solace", "support", 15], ["Brand", "dps", 14]]],
]
const RAID_LETTERS := ["A", "B", "C", "D", "E", "F", "G", "H"]

var companions: Array = []         # recruited names, slot order
var order := "follow"
var clock := 0.0
var threat: Dictionary = {}        # enemy_key -> {member_id: float}
var switch_ready_at := 0.0         # global Switch cooldown (clock)
var _switch_cd: Dictionary = {}    # companion name -> ready clock
var switch_window_until := -1.0    # leader untargetable until clock
var switch_count := 0
var recruits_total := 0
var raid_active := false
var raid_squads: Array = []        # simulated B..H frame state
var _raid_phase := 0.0


static func role_of(name: String) -> String:
	return str(ROSTER.get(name, {}).get("role", "dps"))


static func roster_entry(name: String) -> Dictionary:
	return (ROSTER.get(name, {}) as Dictionary).duplicate()


static func role_glyph(role: String) -> String:
	return str(ROLE_GLYPHS.get(role, "◆"))


static func role_color(role: String) -> Color:
	return ROLE_COLORS.get(role, Color.WHITE)


static func threat_mult(role: String) -> float:
	return float(THREAT_MULT.get(role, 1.0))


## Formation slot offset in leader-local space: x = right,
## z = behind the leader (so main rotates it by facing). A shallow
## V: tanks front corners, dps wings, healer centre-back.
static func formation_offset(slot: int) -> Vector3:
	var slots := [Vector3(-2.2, 0, 2.4), Vector3(2.2, 0, 2.4),
		Vector3(-3.6, 0, 4.2), Vector3(3.6, 0, 4.2),
		Vector3(-1.8, 0, 5.6), Vector3(1.8, 0, 5.6)]
	return slots[clampi(slot, 0, slots.size() - 1)]


func is_companion(name: String) -> bool:
	return companions.has(name)


func slot_of(name: String) -> int:
	return companions.find(name)


func party_size() -> int:
	return 1 + companions.size()


func party_full() -> bool:
	return companions.size() >= MAX_COMPANIONS


func recruit(name: String) -> Dictionary:
	if not ROSTER.has(name):
		return {"ok": false, "msg": "%s cannot be recruited." % name}
	if is_companion(name):
		return {"ok": false, "msg": "%s is already in your party." % name}
	if party_full():
		return {"ok": false,
			"msg": "Party full — %d companions max. Dismiss someone first [F2]." % MAX_COMPANIONS}
	companions.append(name)
	recruits_total += 1
	return {"ok": true, "msg": "%s (%s · %s) joins your party! (%d/%d companions)" % [
		name, str(ROSTER[name].class_label), role_of(name),
		companions.size(), MAX_COMPANIONS]}


func dismiss(name: String) -> Dictionary:
	if not is_companion(name):
		return {"ok": false, "msg": "%s is not in your party." % name}
	companions.erase(name)
	_switch_cd.erase(name)
	for key in threat:
		(threat[key] as Dictionary).erase(name)
	return {"ok": true, "msg": "%s leaves the party and returns to town life." % name}


func cycle_order() -> String:
	order = ORDERS[(ORDERS.find(order) + 1) % ORDERS.size()]
	return order


# ---- threat / aggro -------------------------------------------------

func add_threat(enemy_key: String, member_id: String, amount: float,
		role := "dps") -> float:
	if enemy_key == "" or amount <= 0.0:
		return 0.0
	if not threat.has(enemy_key):
		threat[enemy_key] = {}
	var table: Dictionary = threat[enemy_key]
	table[member_id] = float(table.get(member_id, 0.0)) \
		+ amount * threat_mult(role)
	return float(table[member_id])


func threat_of(enemy_key: String, member_id: String) -> float:
	return float((threat.get(enemy_key, {}) as Dictionary).get(member_id, 0.0))


## Highest-threat member among `alive_ids`; "" if nobody has threat.
## During the Switch window the leader is skipped (aggro stays put).
func top_threat(enemy_key: String, alive_ids: Array) -> String:
	var table: Dictionary = threat.get(enemy_key, {})
	var best := ""
	var best_v := 0.0
	for member_id in alive_ids:
		if str(member_id) == "player" and clock < switch_window_until \
				and alive_ids.size() > 1:
			continue
		var v := float(table.get(member_id, 0.0))
		if v > best_v:
			best_v = v
			best = str(member_id)
	return best


func clear_enemy(enemy_key: String) -> void:
	threat.erase(enemy_key)


func in_switch_window() -> bool:
	return clock < switch_window_until


func switch_ready(name: String) -> bool:
	return clock >= switch_ready_at \
		and clock >= float(_switch_cd.get(name, 0.0))


func switch_cooldown_left() -> float:
	return maxf(0.0, switch_ready_at - clock)


## Best ready, standing companion from candidate dicts
## [{name, dist, hp_frac, downed}]; "" if none can Switch.
## Tanks are preferred (they hold the transferred aggro), then DPS;
## a healer only Switches when nobody else can.
func pick_switch_companion(candidates: Array) -> String:
	var best := ""
	var best_score := 1e9
	for c in candidates:
		var nm := str(c.get("name", ""))
		if nm == "" or bool(c.get("downed", false)) \
				or float(c.get("hp_frac", 1.0)) <= RETREAT_FRAC \
				or not switch_ready(nm):
			continue
		var d := float(c.get("dist", 999.0))
		if d > SWITCH_RANGE:
			continue
		var penalty: float = {"tank": 0.0, "dps": 6.0,
			"support": 9.0, "healer": 14.0}.get(role_of(nm), 6.0)
		if d + penalty < best_score:
			best_score = d + penalty
			best = nm
	return best


## Execute a Switch on `enemy_key` with companion `name`: they take
## the enemy's aggro outright, leader threat drops to 35%, and the
## Switch window opens. Returns the transfer for UI/tests.
func do_switch(enemy_key: String, name: String) -> Dictionary:
	if not is_companion(name):
		return {"ok": false, "msg": "%s is not in your party." % name}
	if not switch_ready(name):
		return {"ok": false,
			"msg": "Switch not ready (%.1fs)." % switch_cooldown_left()}
	if not threat.has(enemy_key):
		threat[enemy_key] = {}
	var table: Dictionary = threat[enemy_key]
	var leader_before := float(table.get("player", 0.0))
	var comp_before := float(table.get(name, 0.0))
	var transferred := maxf(comp_before,
		leader_before * 1.6 + 30.0) * threat_mult(role_of(name)) \
		if role_of(name) == "tank" else maxf(comp_before,
		leader_before * 1.6 + 30.0)
	table[name] = transferred
	table["player"] = leader_before * 0.35
	switch_ready_at = clock + SWITCH_GLOBAL_CD
	_switch_cd[name] = clock + SWITCH_COMPANION_CD
	switch_window_until = clock + SWITCH_WINDOW
	switch_count += 1
	return {"ok": true, "companion": name, "enemy_key": enemy_key,
		"leader_threat_before": leader_before,
		"leader_threat_after": float(table["player"]),
		"companion_threat": transferred,
		"msg": "SWITCH! %s takes the aggro — strike now!" % name}


# ---- companion AI decision (pure; main moves the bodies) ------------

## member: {role, hp_frac, downed}; ctx: {order, enemy_dist (-1 =
## none), dist_to_leader, lowest_ally_frac, heal_ready, taunt_ready,
## enemy_on_leader}. Returns {action, reason}.
static func decide_ai(member: Dictionary, ctx: Dictionary) -> Dictionary:
	if bool(member.get("downed", false)):
		return {"action": "downed", "reason": "waiting to recover"}
	var role := str(member.get("role", "dps"))
	var hp := float(member.get("hp_frac", 1.0))
	var ord := str(ctx.get("order", "follow"))
	var enemy_dist := float(ctx.get("enemy_dist", -1.0))
	var leader_dist := float(ctx.get("dist_to_leader", 0.0))
	if hp <= RETREAT_FRAC and role != "tank":
		return {"action": "retreat", "reason": "badly hurt, falling back"}
	if role == "healer" and bool(ctx.get("heal_ready", false)) \
			and float(ctx.get("lowest_ally_frac", 1.0)) <= HEAL_THRESHOLD:
		return {"action": "heal", "reason": "ally below heal threshold"}
	if role == "tank" and bool(ctx.get("taunt_ready", false)) \
			and enemy_dist >= 0.0 and enemy_dist <= 16.0 \
			and bool(ctx.get("enemy_on_leader", false)):
		return {"action": "taunt", "reason": "monster is on the leader"}
	if ord == "hold":
		return {"action": "hold", "reason": "holding position"}
	if leader_dist > 26.0 and ord == "follow":
		return {"action": "follow", "reason": "too far from leader"}
	if enemy_dist >= 0.0:
		var leash := 30.0 if ord == "attack" else 20.0
		if enemy_dist <= leash or bool(ctx.get("enemy_on_leader", false)):
			return {"action": "attack", "reason": "engaging monster"}
	return {"action": "follow", "reason": "formation"}


# ---- raid ------------------------------------------------------------

func form_raid() -> Dictionary:
	if raid_active:
		return {"ok": false, "msg": "A raid is already formed [F4] to disband."}
	raid_active = true
	raid_squads.clear()
	for i in RAID_SQUADS.size():
		var squad: Array = RAID_SQUADS[i]
		var members: Array = []
		for j in (squad[1] as Array).size():
			var m: Array = squad[1][j]
			members.append({"name": str(m[0]), "role": str(m[1]),
				"level": int(m[2]), "hp_frac": 1.0, "mp_frac": 1.0,
				"downed": false, "leader": j == 0,
				"seed": float(i * 7 + j) * 1.37})
		raid_squads.append({"letter": RAID_LETTERS[i + 1],
			"name": str(squad[0]), "members": members})
	return {"ok": true,
		"msg": "RAID FORMED — %d parties (A–%s), %d climbers. Raid frames [F2]." % [
			raid_party_count(), RAID_LETTERS[raid_party_count() - 1],
			raid_member_count()]}


func disband_raid() -> Dictionary:
	if not raid_active:
		return {"ok": false, "msg": "No raid is formed."}
	raid_active = false
	raid_squads.clear()
	return {"ok": true, "msg": "Raid disbanded. Party A fights on alone."}


func raid_party_count() -> int:
	return 1 + raid_squads.size() if raid_active else 0


func raid_member_count() -> int:
	if not raid_active:
		return 0
	var n := party_size()
	for squad in raid_squads:
		n += (squad.members as Array).size()
	return n


## Full raid frame data. `party_a_members` is main's live party:
## [{name, role, level, hp_frac, mp_frac, downed, leader, aggro}].
func raid_frames(party_a_members: Array) -> Array:
	if not raid_active:
		return []
	var frames := [{"letter": "A", "name": "Your Party",
		"members": party_a_members}]
	for squad in raid_squads:
		var members: Array = []
		for m in squad.members:
			members.append({"name": m.name, "role": m.role,
				"level": m.level, "hp_frac": m.hp_frac,
				"mp_frac": m.mp_frac, "downed": m.downed,
				"leader": m.leader, "aggro": false})
		frames.append({"letter": squad.letter, "name": squad.name,
			"members": members})
	return frames


## Simulate NPC squad frames: in combat HP ebbs and healers pull it
## back (never below 30% — squads hold their own); out of combat
## everyone mends to full. Deterministic per-member phase.
func _tick_raid(delta: float, in_combat: bool) -> void:
	if not raid_active:
		return
	_raid_phase += delta
	for squad in raid_squads:
		for m in squad.members:
			var target := 1.0
			if in_combat:
				target = 0.55 + 0.38 * (0.5 + 0.5 * sin(
					_raid_phase * 0.35 + float(m.seed)))
				if str(m.role) == "tank":
					target -= 0.18
				elif str(m.role) == "healer":
					target += 0.12
			m.hp_frac = clampf(move_toward(float(m.hp_frac), target,
				delta * (0.05 if in_combat else 0.12)), 0.30, 1.0)
			m.mp_frac = clampf(move_toward(float(m.mp_frac),
				0.45 if in_combat else 1.0, delta * 0.04), 0.2, 1.0)
			m.downed = float(m.hp_frac) <= 0.31 and in_combat


func tick(delta: float, in_combat := false) -> Array:
	clock += delta
	# Threat decays so stale aggro fades; prune empty tables.
	for key in threat.keys():
		var table: Dictionary = threat[key]
		for member_id in table.keys():
			table[member_id] = float(table[member_id]) \
				* maxf(0.0, 1.0 - THREAT_DECAY * delta)
			if float(table[member_id]) < 0.5:
				table.erase(member_id)
		if table.is_empty():
			threat.erase(key)
	_tick_raid(delta, in_combat)
	return []


func status_line() -> String:
	var raid := " · RAID %d parties/%d climbers" % [
		raid_party_count(), raid_member_count()] if raid_active else ""
	return "Party %d/%d (leader + %d companions) · Order: %s%s" % [
		party_size(), MAX_PARTY_MEMBERS, companions.size(),
		order.capitalize(), raid]


func to_dict() -> Dictionary:
	return {"companions": companions.duplicate(), "order": order,
		"raid_active": raid_active, "switch_count": switch_count,
		"recruits_total": recruits_total}


func from_dict(data: Dictionary) -> void:
	companions.clear()
	for name in data.get("companions", []):
		if ROSTER.has(str(name)) and companions.size() < MAX_COMPANIONS \
				and not companions.has(str(name)):
			companions.append(str(name))
	order = str(data.get("order", "follow"))
	if not ORDERS.has(order):
		order = "follow"
	switch_count = int(data.get("switch_count", 0))
	recruits_total = int(data.get("recruits_total", 0))
	threat.clear()
	_switch_cd.clear()
	switch_ready_at = 0.0
	switch_window_until = -1.0
	if bool(data.get("raid_active", false)) and not raid_active:
		form_raid()
	elif not bool(data.get("raid_active", false)) and raid_active:
		disband_raid()
