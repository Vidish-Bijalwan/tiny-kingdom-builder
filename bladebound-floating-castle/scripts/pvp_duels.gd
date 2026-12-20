extends RefCounted
## Lane U2 — colour cursors, safe havens, NPC duels, crime, wardens/jail.
##
## Original Bladebound law system (no borrowed names/terms):
##   ◆ GREEN  — law-abiding climber / townsperson.
##   ◆ YELLOW — caution: a duel is challenged/counting down/fought, or a
##              haven ward just stopped your swing. Not a crime.
##   ◆ ORANGE — criminal: you struck a green cursor outside a duel.
##              Restores to green by timer, paying the warden fine, or
##              serving time in the lockup.
##   ◆ RED    — killer: you killed a green cursor, or struck again while
##              already orange. Longer timer, bigger fine, wardens hunt.
##
## Safe havens: no HP can be lost inside one (enemy, fall-splash and
## unsanctioned PvP damage are all warded). A consented duel is the one
## exception — duel damage lands, but the haven clamps it at 1 HP so a
## haven duel can never kill.
##
## Duel modes vs NPC adventurers (consented, cursor stays lawful):
##   first_strike — first clean hit wins.
##   half         — first to drop the other to half HP wins.
##   full         — fight to the end (1 HP inside a haven; death outside).
## Every duel starts with a 3-2-1 countdown; hits before "FIGHT" don't count.
##
## This module owns the rules/state only; main.gd owns nodes, HP and UI.
## tick() returns event dicts main turns into banners/chat/sfx.

const CURSOR_COLORS := {
	"green": Color(0.30, 0.95, 0.40),
	"yellow": Color(1.0, 0.85, 0.20),
	"orange": Color(1.0, 0.52, 0.10),
	"red": Color(1.0, 0.16, 0.14),
}
const CURSOR_LABELS := {
	"green": "Law-abiding",
	"yellow": "Caution — duel",
	"orange": "Criminal",
	"red": "Killer",
}
const MODES := ["first_strike", "half", "full"]
const MODE_LABELS := {
	"first_strike": "First-Strike",
	"half": "Half-Loss",
	"full": "Full-Loss",
}
const MODE_BLURBS := {
	"first_strike": "First clean hit wins. Nobody bleeds for long.",
	"half": "First to drop the other to half HP wins.",
	"full": "Fight to the end. A haven stops it at 1 HP; the wilds do not.",
}
const COUNTDOWN_SEC := 3.0
const ORANGE_SEC := 90.0        # criminal timer before green restores
const RED_SEC := 300.0          # killer timer
const YELLOW_SEC := 6.0         # caution flash after a warded swing
const ORANGE_FINE := 120        # gold to restore green at a warden
const RED_FINE := 450
const JAIL_SEC := 20.0          # lockup time (basic, deliberately short)
const DUEL_RANGE := 4.5         # metres to challenge an NPC
const DUEL_LEASH := 26.0        # stray further than this and the duel voids

var cursor := "green"           # player's effective cursor (see below)
var crime := ""                 # "" | "orange" | "red" (underlying record)
var crime_timer := 0.0          # seconds until the record clears
var yellow_timer := 0.0         # caution flash (never overrides crime)
var fine_due := 0
var offences := 0
var kills_of_green := 0
var duels_won := 0
var duels_lost := 0
var in_safe := false
var safe_name := ""
var jailed := false
var jail_timer := 0.0
# {state: idle|countdown|active|done, mode, opponent (Dictionary ref),
#  opponent_name, countdown, last_count, player_start_hp, opp_start_hp,
#  anchor: Vector3}
var duel: Dictionary = {"state": "idle"}


static func cursor_color(name: String) -> Color:
	return CURSOR_COLORS.get(name, CURSOR_COLORS.green)


static func mode_label(mode: String) -> String:
	return str(MODE_LABELS.get(mode, mode))


## HP at/below which `mode` is decided for a fighter with `max_hp`.
## first_strike has no HP floor — any landed hit decides it.
static func mode_floor(mode: String, max_hp: float) -> float:
	match mode:
		"half":
			return max_hp * 0.5
		"full":
			return 0.0
		_:
			return max_hp  # first strike: any damage crosses the line


## Would dropping to `hp_after` (from `hp_before`) decide this duel?
static func duel_decided(mode: String, hp_before: float, hp_after: float,
		max_hp: float, in_haven := false) -> bool:
	if mode == "first_strike":
		return hp_after < hp_before
	if mode == "full" and in_haven:
		return hp_after <= 1.0  # haven clamps the loser at 1 HP
	return hp_after <= mode_floor(mode, max_hp)


## Clamp a duel hit so the loser stops at the mode floor (half), at 1 HP
## for a haven full-loss duel, or truly dies for a wild full-loss duel.
static func clamp_duel_hp(mode: String, hp_after: float, max_hp: float,
		in_haven: bool) -> float:
	match mode:
		"half":
			return maxf(hp_after, mode_floor(mode, max_hp))
		"full":
			return maxf(hp_after, 1.0) if in_haven else hp_after
		_:
			return maxf(hp_after, 1.0)  # first-strike never maims


## Cursor after an unsanctioned act. Striking green = orange; striking
## again while orange, or killing green, = red. Striking an orange/red
## cursor (bounty justice) or a yellow duel opponent is lawful.
static func crime_after(current_crime: String, act: String,
		victim_cursor: String) -> String:
	if victim_cursor in ["orange", "red", "yellow"]:
		return current_crime
	if act == "kill":
		return "red"
	if act == "strike":
		return "red" if current_crime == "orange" else \
			("red" if current_crime == "red" else "orange")
	return current_crime


func effective_cursor() -> String:
	if crime != "":
		return crime
	if str(duel.get("state", "idle")) in ["countdown", "active"]:
		return "yellow"
	if yellow_timer > 0.0:
		return "yellow"
	return "green"


func _sync_cursor() -> void:
	cursor = effective_cursor()


## Record an unsanctioned strike/kill. Returns event dicts for main.
func commit_crime(act: String, victim_name: String,
		victim_cursor: String = "green") -> Array:
	var before := crime
	crime = crime_after(crime, act, victim_cursor)
	if crime == before:
		_sync_cursor()
		return []
	offences += 1
	if act == "kill":
		kills_of_green += 1
	if crime == "red":
		crime_timer = RED_SEC
		fine_due = RED_FINE
	else:
		crime_timer = ORANGE_SEC
		fine_due = ORANGE_FINE
	_sync_cursor()
	return [{"type": "crime", "cursor": crime, "act": act,
		"victim": victim_name, "timer": crime_timer, "fine": fine_due}]


## A haven ward stopped a swing at a green cursor: caution, not crime.
func warded_swing() -> Array:
	if crime != "":
		return []
	yellow_timer = YELLOW_SEC
	_sync_cursor()
	return [{"type": "warded", "cursor": "yellow"}]


## Restore green by paying the fine. Returns {ok, gold, msg}.
func pay_fine(gold: int) -> Dictionary:
	if crime == "":
		return {"ok": false, "gold": gold, "msg": "Your cursor is already green."}
	if gold < fine_due:
		return {"ok": false, "gold": gold,
			"msg": "The wardens want %d gold; you carry %d." % [fine_due, gold]}
	var paid := fine_due
	_clear_record()
	return {"ok": true, "gold": gold - paid,
		"msg": "Fine paid (%d gold). Your cursor is green again." % paid}


func _clear_record() -> void:
	crime = ""
	crime_timer = 0.0
	fine_due = 0
	yellow_timer = 0.0
	_sync_cursor()


## Begin serving lockup time; finishing it clears the record.
func start_jail() -> Array:
	jailed = true
	jail_timer = JAIL_SEC
	return [{"type": "jailed", "seconds": JAIL_SEC}]


func duel_active() -> bool:
	return str(duel.get("state", "idle")) == "active"


func duel_busy() -> bool:
	return str(duel.get("state", "idle")) in ["countdown", "active"]


## Challenge accepted: enter countdown. `opponent` is main's NPC dict.
func start_duel(mode: String, opponent: Dictionary, player_hp: float,
		anchor: Vector3) -> Dictionary:
	if duel_busy():
		return {"ok": false, "msg": "A duel is already under way."}
	if jailed:
		return {"ok": false, "msg": "No duelling from the lockup."}
	if mode not in MODES:
		return {"ok": false, "msg": "Unknown duel mode."}
	duel = {"state": "countdown", "mode": mode, "opponent": opponent,
		"opponent_name": str(opponent.get("name", "Rival")),
		"countdown": COUNTDOWN_SEC, "last_count": 99,
		"player_start_hp": player_hp,
		"opp_start_hp": float(opponent.get("hp", 100.0)),
		"anchor": anchor}
	_sync_cursor()
	return {"ok": true, "msg": "%s duel vs %s — ready..." % [
		mode_label(mode), duel.opponent_name]}


## End the duel. winner: "player" | "opponent" | "" (void/forfeit).
func end_duel(winner: String, reason: String) -> Array:
	if not duel_busy():
		return []
	var mode := str(duel.get("mode", ""))
	var opp := str(duel.get("opponent_name", "Rival"))
	duel = {"state": "idle"}
	if winner == "player":
		duels_won += 1
	elif winner == "opponent":
		duels_lost += 1
	_sync_cursor()
	return [{"type": "duel_end", "winner": winner, "mode": mode,
		"opponent": opp, "reason": reason}]


## Advance timers. Returns events: countdown ticks, fight, crime cleared,
## jail released, yellow expired.
func tick(delta: float) -> Array:
	var events: Array = []
	if yellow_timer > 0.0:
		yellow_timer = maxf(0.0, yellow_timer - delta)
		if yellow_timer == 0.0 and crime == "" and not duel_busy():
			events.append({"type": "cursor", "cursor": "green"})
	if crime != "" and not jailed:
		crime_timer -= delta
		if crime_timer <= 0.0:
			_clear_record()
			events.append({"type": "crime_cleared", "how": "timer"})
	if jailed:
		jail_timer -= delta
		if jail_timer <= 0.0:
			jailed = false
			_clear_record()
			events.append({"type": "jail_released"})
	if str(duel.get("state", "idle")) == "countdown":
		duel.countdown = float(duel.countdown) - delta
		var count := int(ceil(float(duel.countdown)))
		if count != int(duel.last_count) and count >= 1:
			duel.last_count = count
			events.append({"type": "countdown", "count": count,
				"opponent": str(duel.opponent_name),
				"mode": str(duel.mode)})
		if float(duel.countdown) <= 0.0:
			duel.state = "active"
			events.append({"type": "fight",
				"opponent": str(duel.opponent_name),
				"mode": str(duel.mode)})
	_sync_cursor()
	return events


## Safe-haven membership transition. Returns banner event or [].
func set_safe(inside: bool, zone_name: String) -> Array:
	if inside == in_safe and (not inside or zone_name == safe_name):
		return []
	in_safe = inside
	safe_name = zone_name if inside else ""
	return [{"type": "safe_enter" if inside else "safe_leave",
		"zone": zone_name}]


func status_line() -> String:
	var c := effective_cursor()
	var line := "◆ %s" % c.to_upper()
	if jailed:
		line += " · LOCKUP %ds" % int(ceil(jail_timer))
	elif crime != "":
		line += " · %ds / %d gold [L]" % [int(ceil(crime_timer)), fine_due]
	elif duel_busy():
		line += " · %s vs %s" % [mode_label(str(duel.mode)),
			str(duel.opponent_name)]
	line += " · %s" % ("HAVEN: " + safe_name if in_safe else "The wilds")
	return line


func to_dict() -> Dictionary:
	return {"crime": crime, "crime_timer": crime_timer,
		"fine_due": fine_due, "offences": offences,
		"kills_of_green": kills_of_green, "duels_won": duels_won,
		"duels_lost": duels_lost}


func from_dict(data: Dictionary) -> void:
	crime = str(data.get("crime", ""))
	if crime not in ["orange", "red"]:
		crime = ""
	crime_timer = float(data.get("crime_timer", 0.0))
	fine_due = int(data.get("fine_due", 0))
	offences = int(data.get("offences", 0))
	kills_of_green = int(data.get("kills_of_green", 0))
	duels_won = int(data.get("duels_won", 0))
	duels_lost = int(data.get("duels_lost", 0))
	_sync_cursor()
