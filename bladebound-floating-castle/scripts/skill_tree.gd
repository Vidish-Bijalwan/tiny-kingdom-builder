class_name BBSkillTree
extends RefCounted
## Bladebound skill tree (Lane 5): logic + parchment screen.
##
## Five branches x five tiers = 25 nodes, 1 skill point each:
##   Fireball [1] · Frost Nova [2] · Lightning [3] · Dash Slash [F]
##   Wayfarer (passives: HP / mana / stamina / speed / XP)
## A node needs the previous tier of its branch AND a minimum level
## (tiers unlock at Lv 1 / 2 / 4 / 6 / 8).
##
## Skill points: POINTS_PER_LEVEL (1) per character level, retroactive —
## total points = level, so a Lv1 climber can take a tier-1 node at once
## and an existing Lv9 save immediately has 9 points to spend. The
## coordinator calls set_level(level) on level-up / load; available
## points are always total - spent, never stored separately.
##
## Respec is FREE (RESPEC_GOLD_COST = 0): the prototype wants build
## experimentation, and gold stays owned by main.gd/economy. The screen
## asks for a confirming second click so a misclick cannot wipe a build.
##
## Effects are exposed ONLY as a modifiers dictionary (modifiers()).
## Every key defaults to identity (mults 1.0, flat bonuses 0.0), so with
## nothing unlocked the game balance is exactly today's main.gd numbers:
##   Fireball  mana 20, cd 1.2s, dmg 45+5/Lv, AoE 4.6
##   Frost     mana 30, cd 5.0s, dmg 26+4/Lv, AoE 7.5, slow 3.0s
##   Lightning mana 35, cd 6.0s, dmg 62+7/Lv, AoE 5.0
##   Dash      mana 10, stamina 25, cd 3.0s, dmg 42+6/Lv, hit r 2.4
## Coordinator caches the dict and refreshes it on modifiers_changed
## (exact main.gd patch anchors are in the Lane 5 report).
##
## Mouse contract (pause-menu bug lesson): Screen.open() forces
## Input.mouse_mode = VISIBLE (free cursor, hover/click, keyboard focus
## nav with arrows + Enter); close() recaptures (CAPTURED) unless
## screen.recapture_on_close = false (returning to a pause menu).
## The screen swallows mouse motion in _gui_input so the camera cannot
## spin while open; coordinator also guards main._unhandled_input.
##
## Usage:
##   var skill_tree = BBSkillTree.new(level)
##   var screen = skill_tree.make_screen({"close": func(): ...,
##       "unlocked": func(id): ..., "respec": func(n): ...})
##   ui_layer.add_child(screen)  # toggle .visible; Esc/K closes itself
##   skill_tree.set_level(level) # on level-up
##   state["skill_tree"] = skill_tree.to_dict()        # save
##   skill_tree.from_dict(state.get("skill_tree", {}), level)  # load

const UiKitRef = preload("res://scripts/ui_kit.gd")

signal points_changed(available: int, total: int)
signal node_unlocked(node_id: String)
signal modifiers_changed(modifiers: Dictionary)
signal respec_done(refunded: int)

const POINTS_PER_LEVEL := 1
const NODE_COST := 1
const RESPEC_GOLD_COST := 0  # free respec, see header
const TIER_LEVELS := [1, 2, 4, 6, 8]  # min level per tier 1..5

## Branch order is the left-to-right column order on screen.
const BRANCHES := [
	{"id": "fire", "title": "Fireball", "key": "1", "icon": "✹",
		"color": [0.78, 0.32, 0.10]},
	{"id": "frost", "title": "Frost Nova", "key": "2", "icon": "❄",
		"color": [0.20, 0.45, 0.72]},
	{"id": "lightning", "title": "Lightning", "key": "3", "icon": "⚡",
		"color": [0.62, 0.48, 0.08]},
	{"id": "dash", "title": "Dash Slash", "key": "F", "icon": "➤",
		"color": [0.16, 0.52, 0.42]},
	{"id": "wayfarer", "title": "Wayfarer", "key": "passive", "icon": "◆",
		"color": [0.45, 0.30, 0.55]},
]

## Identity defaults: nothing unlocked == current balance, exactly.
const DEFAULT_MODIFIERS := {
	"fire_damage_mult": 1.0, "fire_cooldown_mult": 1.0,
	"fire_mana_mult": 1.0, "fire_aoe_mult": 1.0,
	"frost_damage_mult": 1.0, "frost_cooldown_mult": 1.0,
	"frost_mana_mult": 1.0, "frost_aoe_mult": 1.0,
	"frost_slow_mult": 1.0,
	"lightning_damage_mult": 1.0, "lightning_cooldown_mult": 1.0,
	"lightning_mana_mult": 1.0, "lightning_aoe_mult": 1.0,
	"dash_damage_mult": 1.0, "dash_cooldown_mult": 1.0,
	"dash_mana_mult": 1.0, "dash_stamina_mult": 1.0,
	"dash_aoe_mult": 1.0, "dash_distance_mult": 1.0,
	"max_hp_bonus": 0.0, "max_mana_bonus": 0.0, "max_stamina_bonus": 0.0,
	"mana_regen_mult": 1.0, "stamina_regen_mult": 1.0,
	"move_speed_mult": 1.0, "xp_mult": 1.0,
}

## Node effects: *_mult keys multiply, *_bonus keys add (flat).
const NODES := {
	# --- Fireball [1]: dmg / AoE / mana / cooldown / capstone ---
	"fire_1": {"branch": "fire", "tier": 1, "requires": "",
		"name": "Ember Heart",
		"desc": "+15% Fireball damage.",
		"effects": {"fire_damage_mult": 1.15}},
	"fire_2": {"branch": "fire", "tier": 2, "requires": "fire_1",
		"name": "Wide Blast",
		"desc": "+25% Fireball blast radius (4.6m to 5.8m).",
		"effects": {"fire_aoe_mult": 1.25}},
	"fire_3": {"branch": "fire", "tier": 3, "requires": "fire_2",
		"name": "Kindled Mind",
		"desc": "Fireball mana cost -25% (20 to 15).",
		"effects": {"fire_mana_mult": 0.75}},
	"fire_4": {"branch": "fire", "tier": 4, "requires": "fire_3",
		"name": "Swift Flame",
		"desc": "Fireball cooldown -25% (1.2s to 0.9s).",
		"effects": {"fire_cooldown_mult": 0.75}},
	"fire_5": {"branch": "fire", "tier": 5, "requires": "fire_4",
		"name": "Inferno Crown",
		"desc": "+25% Fireball damage and +15% blast radius.",
		"effects": {"fire_damage_mult": 1.25, "fire_aoe_mult": 1.15}},
	# --- Frost Nova [2]: dmg / slow / AoE / economy / capstone ---
	"frost_1": {"branch": "frost", "tier": 1, "requires": "",
		"name": "Rime Edge",
		"desc": "+15% Frost Nova damage.",
		"effects": {"frost_damage_mult": 1.15}},
	"frost_2": {"branch": "frost", "tier": 2, "requires": "frost_1",
		"name": "Deep Chill",
		"desc": "Frost Nova slow lasts +50% longer (3.0s to 4.5s).",
		"effects": {"frost_slow_mult": 1.50}},
	"frost_3": {"branch": "frost", "tier": 3, "requires": "frost_2",
		"name": "Wide Winter",
		"desc": "+20% Frost Nova radius (7.5m to 9.0m).",
		"effects": {"frost_aoe_mult": 1.20}},
	"frost_4": {"branch": "frost", "tier": 4, "requires": "frost_3",
		"name": "Cold Economy",
		"desc": "Frost Nova mana -25% (30 to 22.5), cooldown -20% (5.0s to 4.0s).",
		"effects": {"frost_mana_mult": 0.75, "frost_cooldown_mult": 0.80}},
	"frost_5": {"branch": "frost", "tier": 5, "requires": "frost_4",
		"name": "Absolute Zero",
		"desc": "+25% Frost Nova damage, slow +35% longer (about 6s total).",
		"effects": {"frost_damage_mult": 1.25, "frost_slow_mult": 1.35}},
	# --- Lightning [3]: dmg / mana / cooldown / AoE / capstone ---
	"lightning_1": {"branch": "lightning", "tier": 1, "requires": "",
		"name": "Storm Sigil",
		"desc": "+15% Lightning damage.",
		"effects": {"lightning_damage_mult": 1.15}},
	"lightning_2": {"branch": "lightning", "tier": 2,
		"requires": "lightning_1", "name": "Efficient Storm",
		"desc": "Lightning mana cost -25% (35 to 26.3).",
		"effects": {"lightning_mana_mult": 0.75}},
	"lightning_3": {"branch": "lightning", "tier": 3,
		"requires": "lightning_2", "name": "Rapid Thunder",
		"desc": "Lightning cooldown -25% (6.0s to 4.5s).",
		"effects": {"lightning_cooldown_mult": 0.75}},
	"lightning_4": {"branch": "lightning", "tier": 4,
		"requires": "lightning_3", "name": "Forked Sky",
		"desc": "+30% Lightning strike radius (5.0m to 6.5m).",
		"effects": {"lightning_aoe_mult": 1.30}},
	"lightning_5": {"branch": "lightning", "tier": 5,
		"requires": "lightning_4", "name": "Heaven's Verdict",
		"desc": "+30% Lightning damage.",
		"effects": {"lightning_damage_mult": 1.30}},
	# --- Dash Slash [F]: dmg / stamina / distance / recovery / capstone ---
	"dash_1": {"branch": "dash", "tier": 1, "requires": "",
		"name": "Keen Edge",
		"desc": "+15% Dash Slash damage.",
		"effects": {"dash_damage_mult": 1.15}},
	"dash_2": {"branch": "dash", "tier": 2, "requires": "dash_1",
		"name": "Light Step",
		"desc": "Dash Slash stamina cost -30% (25 to 17.5).",
		"effects": {"dash_stamina_mult": 0.70}},
	"dash_3": {"branch": "dash", "tier": 3, "requires": "dash_2",
		"name": "Long Lunge",
		"desc": "+25% Dash Slash distance, +15% hit radius.",
		"effects": {"dash_distance_mult": 1.25, "dash_aoe_mult": 1.15}},
	"dash_4": {"branch": "dash", "tier": 4, "requires": "dash_3",
		"name": "Swift Recovery",
		"desc": "Dash Slash cooldown -25% (3.0s to 2.3s), mana -30% (10 to 7).",
		"effects": {"dash_cooldown_mult": 0.75, "dash_mana_mult": 0.70}},
	"dash_5": {"branch": "dash", "tier": 5, "requires": "dash_4",
		"name": "Phantom Blade",
		"desc": "+25% Dash Slash damage, +15% distance.",
		"effects": {"dash_damage_mult": 1.25, "dash_distance_mult": 1.15}},
	# --- Wayfarer passives: HP / mana / stamina / speed+XP / capstone ---
	"wayfarer_1": {"branch": "wayfarer", "tier": 1, "requires": "",
		"name": "Vitality",
		"desc": "+20 max HP.",
		"effects": {"max_hp_bonus": 20.0}},
	"wayfarer_2": {"branch": "wayfarer", "tier": 2,
		"requires": "wayfarer_1", "name": "Deep Well",
		"desc": "+20 max mana, +20% mana regen.",
		"effects": {"max_mana_bonus": 20.0, "mana_regen_mult": 1.20}},
	"wayfarer_3": {"branch": "wayfarer", "tier": 3,
		"requires": "wayfarer_2", "name": "Endurance",
		"desc": "+25 max stamina, +25% stamina regen.",
		"effects": {"max_stamina_bonus": 25.0,
			"stamina_regen_mult": 1.25}},
	"wayfarer_4": {"branch": "wayfarer", "tier": 4,
		"requires": "wayfarer_3", "name": "Fleetfoot",
		"desc": "+8% move speed, +10% XP gained.",
		"effects": {"move_speed_mult": 1.08, "xp_mult": 1.10}},
	"wayfarer_5": {"branch": "wayfarer", "tier": 5,
		"requires": "wayfarer_4", "name": "Ascendant",
		"desc": "+30 max HP, +20 max mana, +10% XP gained.",
		"effects": {"max_hp_bonus": 30.0, "max_mana_bonus": 20.0,
			"xp_mult": 1.10}},
}

var player_level := 1
var unlocked := {}  # node_id -> true


func _init(p_level := 1) -> void:
	player_level = maxi(1, p_level)


# ---- Points / level ---------------------------------------------------------

## Retroactive: total points are derived from level, never banked.
func total_points() -> int:
	return player_level * POINTS_PER_LEVEL


func spent_points() -> int:
	return unlocked.size() * NODE_COST


func available_points() -> int:
	return maxi(0, total_points() - spent_points())


## Call on level-up and after load. Returns available points.
func set_level(p_level: int) -> int:
	var before := total_points()
	player_level = maxi(1, p_level)
	if total_points() != before:
		points_changed.emit(available_points(), total_points())
	return available_points()


# ---- Node queries -----------------------------------------------------------

static func branch_def(branch_id: String) -> Dictionary:
	for b in BRANCHES:
		if b.id == branch_id:
			return b
	return {}


static func node_def(node_id: String) -> Dictionary:
	return NODES.get(node_id, {})


static func min_level_for(node_id: String) -> int:
	var def := node_def(node_id)
	if def.is_empty():
		return 999
	return TIER_LEVELS[clampi(int(def.tier) - 1, 0, TIER_LEVELS.size() - 1)]


## Node ids in branch-then-tier order (screen columns, save order).
static func ordered_node_ids() -> Array:
	var out: Array = []
	for b in BRANCHES:
		for tier in range(1, 6):
			for node_id in NODES:
				var def: Dictionary = NODES[node_id]
				if def.branch == b.id and int(def.tier) == tier:
					out.append(node_id)
	return out


func is_unlocked(node_id: String) -> bool:
	return unlocked.has(node_id)


## {ok: bool, reason: String} — reason is player-facing when blocked.
func can_unlock(node_id: String) -> Dictionary:
	var def := node_def(node_id)
	if def.is_empty():
		return {"ok": false, "reason": "Unknown skill."}
	if is_unlocked(node_id):
		return {"ok": false, "reason": "%s is already unlocked." % def.name}
	var req := str(def.requires)
	if req != "" and not is_unlocked(req):
		return {"ok": false, "reason": "Unlock %s first."
			% node_def(req).name}
	if player_level < min_level_for(node_id):
		return {"ok": false, "reason": "%s needs Level %d (you are Lv%d)."
			% [def.name, min_level_for(node_id), player_level]}
	if available_points() < NODE_COST:
		return {"ok": false,
			"reason": "No skill points left — gain a level for +1 point."}
	return {"ok": true, "reason": ""}


## Spend a point. Returns {ok, msg}; emits on success.
func unlock(node_id: String) -> Dictionary:
	var check := can_unlock(node_id)
	if not check.ok:
		return {"ok": false, "msg": check.reason}
	unlocked[node_id] = true
	var def := node_def(node_id)
	node_unlocked.emit(node_id)
	points_changed.emit(available_points(), total_points())
	modifiers_changed.emit(modifiers())
	return {"ok": true, "msg": "Unlocked %s — %s" % [def.name, def.desc]}


## Free respec: refund every spent point. Returns {ok, refunded, msg}.
func respec() -> Dictionary:
	var refunded := spent_points()
	if refunded == 0:
		return {"ok": false, "refunded": 0,
			"msg": "Nothing to respec — no points spent."}
	unlocked.clear()
	respec_done.emit(refunded)
	points_changed.emit(available_points(), total_points())
	modifiers_changed.emit(modifiers())
	return {"ok": true, "refunded": refunded,
		"msg": "Respec complete — %d point%s refunded."
			% [refunded, "" if refunded == 1 else "s"]}


# ---- Modifiers --------------------------------------------------------------

## Fresh dictionary every call; coordinator caches + refreshes on
## modifiers_changed. *_mult keys multiply, *_bonus keys add.
func modifiers() -> Dictionary:
	var out := DEFAULT_MODIFIERS.duplicate()
	for node_id in unlocked:
		var effects: Dictionary = node_def(node_id).get("effects", {})
		for key in effects:
			if key.ends_with("_bonus"):
				out[key] = float(out[key]) + float(effects[key])
			else:
				out[key] = float(out[key]) * float(effects[key])
	return out


func modifier(key: String) -> float:
	return float(modifiers().get(key, DEFAULT_MODIFIERS.get(key, 1.0)))


# ---- Save / load (save_system pattern: plain dict, unknown-safe) -----------

func to_dict() -> Dictionary:
	var ids: Array = []
	for node_id in ordered_node_ids():
		if is_unlocked(node_id):
			ids.append(node_id)
	return {"version": 1, "unlocked": ids}


## Accepts to_dict() output (also {unlocked: {id: true}}). Unknown ids
## and nodes whose prerequisite is missing are dropped and reported,
## never silently kept. Level gate is NOT re-checked on load (a save
## keeps its build; available points clamp at 0 until levels catch up).
## Returns {loaded: int, dropped: Array}.
func from_dict(data: Dictionary, p_level := -1) -> Dictionary:
	if p_level > 0:
		player_level = maxi(1, p_level)
	var raw = data.get("unlocked", [])
	var candidates: Array = []
	if raw is Array:
		candidates = raw.duplicate()
	elif raw is Dictionary:
		candidates = raw.keys()
	unlocked.clear()
	var dropped: Array = []
	# Accept in tier order so prerequisites land before dependents.
	for node_id in ordered_node_ids():
		if not candidates.has(node_id):
			continue
		var req := str(node_def(node_id).requires)
		if req != "" and not unlocked.has(req):
			dropped.append(node_id)
		else:
			unlocked[node_id] = true
	for node_id in candidates:
		if not NODES.has(str(node_id)):
			dropped.append(str(node_id))
	points_changed.emit(available_points(), total_points())
	modifiers_changed.emit(modifiers())
	return {"loaded": unlocked.size(), "dropped": dropped}


## Static sanity check for tests: every node wired, every effect key real.
static func validate_tree() -> Array:
	var problems: Array = []
	if ordered_node_ids().size() != NODES.size():
		problems.append("ordered ids %d != nodes %d"
			% [ordered_node_ids().size(), NODES.size()])
	for node_id in NODES:
		var def: Dictionary = NODES[node_id]
		if branch_def(str(def.branch)).is_empty():
			problems.append("%s: unknown branch" % node_id)
		if int(def.tier) < 1 or int(def.tier) > 5:
			problems.append("%s: tier out of range" % node_id)
		var req := str(def.requires)
		if int(def.tier) == 1 and req != "":
			problems.append("%s: tier 1 must have no prerequisite" % node_id)
		if int(def.tier) > 1 and not NODES.has(req):
			problems.append("%s: missing prerequisite %s" % [node_id, req])
		for key in def.effects:
			if not DEFAULT_MODIFIERS.has(key):
				problems.append("%s: unknown modifier %s" % [node_id, key])
	return problems


# ---- Screen -----------------------------------------------------------------
# Fixed 1280x720 layout, absolute rects, zero text overlap by construction:
#   title 20..56 · points 58..82 · branch headers 90..116
#   node rows y=122/206/290/374/458, h=66 (pitch 84) · columns x=40+i*242 w=230
#   detail strip 536..624 · footer 636..682 (respec | status | close)
# Hover/focus/click updates the detail strip; nodes also carry native
# tooltips. Esc/K closes (handled in _input + accept_event, so main.gd's
# _unhandled_input never also toggles skills / opens pause).
# Coordinator owns pause + mouse restore on close (UiKit screen pattern);
# open() sets mouse visible and refreshes, visibility toggle also refreshes.

class ConnectorLayer:
	extends Control
	var segments: Array = []  # {a: Vector2, b: Vector2, color: Color, width: float}

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for seg in segments:
			draw_line(seg.a, seg.b, seg.color, seg.width, true)
			draw_circle(seg.a, seg.width * 1.15, seg.color)
			draw_circle(seg.b, seg.width * 1.15, seg.color)


class Screen:
	extends Control
	signal closed
	signal node_unlocked(node_id: String)
	signal respec_done(refunded: int)

	var tree  # BBSkillTree (untyped: inner class, avoids cyclic type ref)
	var callbacks := {}
	var _buttons := {}  # node_id -> Button
	var _points_label: Label
	var _detail_title: Label
	var _detail_body: Label
	var _status_label: Label
	var _respec_button: Button
	var _connectors: ConnectorLayer
	var _selected_id := ""
	var _confirming_respec := false
	var _built := false
	var _opened_once := false
	## Set false only if closing returns to another menu (pause).
	var recapture_on_close := true

	const COL_X := 40.0
	const COL_PITCH := 242.0
	const NODE_W := 230.0
	const NODE_H := 66.0
	const ROW_Y := 122.0
	const ROW_PITCH := 84.0

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		process_mode = Node.PROCESS_MODE_ALWAYS
		mouse_filter = MOUSE_FILTER_STOP

	func setup(p_tree, p_callbacks := {}) -> void:
		tree = p_tree
		callbacks = p_callbacks
		_build()
		refresh()

	func open() -> void:
		_opened_once = true
		visible = true
		# Free cursor BEFORE anything else: hover/click/focus must work
		# and the captured-mouse camera must not spin behind the panel.
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		refresh()
		_grab_initial_focus()

	func close() -> void:
		if not visible:
			return
		visible = false
		_confirming_respec = false
		if recapture_on_close:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		closed.emit()
		var cb = callbacks.get("close", null)
		if cb is Callable and cb.is_valid():
			cb.call()

	func _notification(what: int) -> void:
		if what != NOTIFICATION_VISIBILITY_CHANGED or not _built:
			return
		if visible:
			# Direct .visible toggle by coordinator gets the same
			# mouse contract as open().
			_opened_once = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			refresh()
			_grab_initial_focus()
		elif _opened_once and recapture_on_close:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	## Swallow mouse motion/buttons that miss the node buttons so they
	## never reach main.gd _unhandled_input (camera spin / attacks).
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion \
				or event is InputEventMouseButton:
			accept_event()

	## Keyboard nav: arrows move between medallions (focus neighbours
	## wired in _build), Enter/Space activates the focused node.
	func _grab_initial_focus() -> void:
		if not _built or tree == null:
			return
		for node_id in BBSkillTree.ordered_node_ids():
			if tree.can_unlock(node_id).ok:
				_buttons[node_id].grab_focus()
				show_node(node_id)
				return
		_buttons["fire_1"].grab_focus()
		show_node("fire_1")

	func _input(event: InputEvent) -> void:
		if not visible:
			return
		var key_event := event as InputEventKey
		if key_event != null and key_event.pressed and not key_event.echo \
				and key_event.keycode in [KEY_ESCAPE, KEY_K]:
			close()
			get_viewport().set_input_as_handled()

	func _col_x(branch_index: int) -> float:
		return COL_X + branch_index * COL_PITCH

	func _place(control: Control, x: float, y: float, w: float,
			h: float) -> Control:
		control.position = Vector2(x, y)
		control.size = Vector2(w, h)
		add_child(control)
		return control

	func _build() -> void:
		var bg := ColorRect.new()
		bg.color = Color(0.02, 0.02, 0.03, 0.72)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel",
			UiKitRef.panel_style(true, true))
		_place(panel, 16, 12, 1248, 696)
		panel.mouse_filter = MOUSE_FILTER_IGNORE
		var brackets := UiKitRef.corner_brackets(UiKitRef.GOLD_DIM)
		brackets.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_place(brackets, 16, 12, 1248, 696)

		# Ribbon title (dark banner over parchment) + wax seal.
		# All surfaces go through UiKit builders/styles/fonts so the
		# Lane 7 ui_kit restyle flows through at integration.
		var ribbon := PanelContainer.new()
		var ribbon_style := UiKitRef.panel_style(true) as AncientStyleBox
		ribbon_style.bg_color = Color(0.16, 0.10, 0.06, 0.98)
		ribbon_style.set_corner_radius_all(4)
		ribbon.add_theme_stylebox_override("panel", ribbon_style)
		ribbon.mouse_filter = MOUSE_FILTER_IGNORE
		_place(ribbon, 330, 12, 620, 42)
		var title := UiKitRef.label("SKILL TREE", 30, UiKitRef.GOLD_BRIGHT,
			{"title": true, "weight": 700, "spacing": 6.0,
				"align": HORIZONTAL_ALIGNMENT_CENTER, "shadow": true})
		_place(title, 330, 16, 620, 36)
		var seal := PanelContainer.new()
		var seal_style := UiKitRef.panel_style(true) as AncientStyleBox
		seal_style.bg_color = Color(0.55, 0.12, 0.10, 0.98)
		seal_style.border_color = Color(0.35, 0.07, 0.06)
		seal_style.set_corner_radius_all(23)
		seal_style.set_content_margin_all(0.0)
		seal.add_theme_stylebox_override("panel", seal_style)
		seal.mouse_filter = MOUSE_FILTER_IGNORE
		_place(seal, 1192, 10, 46, 46)
		var seal_mark := UiKitRef.label("✦", 22, Color(0.95, 0.82, 0.60),
			{"serif": true, "align": HORIZONTAL_ALIGNMENT_CENTER})
		seal_mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_place(seal_mark, 1192, 10, 46, 46)
		# Lane V1 tab strip (only when main wires the slots panel):
		# Skill Slots | Skill Tree (active), left of the ribbon.
		if callbacks.has("slots"):
			var tab_slots := UiKitRef.button("◈ Skill Slots",
				Vector2(140, 36), false, 14)
			tab_slots.pressed.connect(func() -> void:
				var cb = callbacks.get("slots", null)
				if cb is Callable and cb.is_valid():
					visible = false  # main shows slots; no recapture
					cb.call())
			_place(tab_slots, 24, 18, 140, 36)
			var tab_tree := UiKitRef.button("✦ Skill Tree",
				Vector2(140, 36), true, 14)
			# active tab: accent style, not disabled (no grey-out)
			_place(tab_tree, 170, 18, 140, 36)
		_points_label = UiKitRef.label("", 17, Color(0.42, 0.30, 0.12),
			{"serif": true, "align": HORIZONTAL_ALIGNMENT_CENTER})
		_place(_points_label, 40, 57, 1200, 24)

		_connectors = ConnectorLayer.new()
		add_child(_connectors)

		for bi in BBSkillTree.BRANCHES.size():
			var branch: Dictionary = BBSkillTree.BRANCHES[bi]
			var c: Array = branch.color
			var branch_color := Color(c[0], c[1], c[2])
			var key_text := "[%s]" % branch.key \
				if branch.key != "passive" else "(passive)"
			var header := UiKitRef.label("%s %s %s" % [branch.icon,
				str(branch.title).to_upper(), key_text], 17, branch_color,
				{"title": true, "weight": 700, "spacing": 1.0,
					"align": HORIZONTAL_ALIGNMENT_CENTER})
			_place(header, _col_x(bi), 90, NODE_W, 26)
			for tier in range(1, 6):
				var node_id := "%s_%d" % [branch.id, tier]
				var def := BBSkillTree.node_def(node_id)
				var b := Button.new()
				b.add_theme_font_override("font", UiKitRef.body_font(true))
				b.add_theme_font_size_override("font_size", 15)
				b.add_theme_constant_override("line_spacing", 2)
				b.clip_text = true
				var nid := node_id
				b.pressed.connect(func() -> void: _on_node_pressed(nid))
				b.mouse_entered.connect(func() -> void: show_node(nid))
				b.focus_entered.connect(func() -> void: show_node(nid))
				_place(b, _col_x(bi), ROW_Y + (tier - 1) * ROW_PITCH,
					NODE_W, NODE_H)
				_buttons[node_id] = b
				# Unused var guard: def read again in refresh().
				assert(not def.is_empty())

		_wire_focus_neighbours()
		var detail_panel := PanelContainer.new()
		var detail_style := UiKitRef.panel_style(false, false, 0.92)
		detail_panel.add_theme_stylebox_override("panel", detail_style)
		detail_panel.mouse_filter = MOUSE_FILTER_IGNORE
		_place(detail_panel, 40, 536, 1198, 88)
		_detail_title = UiKitRef.label("", 18, UiKitRef.GOLD_BRIGHT,
			{"title": true, "weight": 700})
		_place(_detail_title, 88, 548, 1102, 26)
		_detail_body = UiKitRef.label("", 15, UiKitRef.TEXT, {"wrap": true})
		_detail_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_place(_detail_body, 88, 576, 1102, 44)

		_respec_button = UiKitRef.button("Respec (free)",
			Vector2(270, 46), false, 16)
		_respec_button.pressed.connect(_on_respec_pressed)
		_place(_respec_button, 40, 636, 270, 46)
		_status_label = UiKitRef.label(
			"Click an available node to unlock it.", 15,
			Color(0.42, 0.30, 0.12),
			{"serif": true, "italic": true,
				"align": HORIZONTAL_ALIGNMENT_CENTER})
		_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_status_label.clip_text = true
		_place(_status_label, 330, 636, 620, 46)
		var close_button := UiKitRef.button("Close  [Esc / K]",
			Vector2(268, 46), true, 16)
		close_button.pressed.connect(close)
		_place(close_button, 970, 636, 268, 46)
		_built = true
		_show_default_detail()

	func _wire_focus_neighbours() -> void:
		var branches := BBSkillTree.BRANCHES
		for bi in branches.size():
			for tier in range(1, 6):
				var b: Button = _buttons["%s_%d" % [branches[bi].id, tier]]
				b.focus_mode = Control.FOCUS_ALL
				if tier > 1:
					b.focus_neighbor_top = b.get_path_to(
						_buttons["%s_%d" % [branches[bi].id, tier - 1]])
				if tier < 5:
					b.focus_neighbor_bottom = b.get_path_to(
						_buttons["%s_%d" % [branches[bi].id, tier + 1]])
				if bi > 0:
					b.focus_neighbor_left = b.get_path_to(
						_buttons["%s_%d" % [branches[bi - 1].id, tier]])
				if bi < branches.size() - 1:
					b.focus_neighbor_right = b.get_path_to(
						_buttons["%s_%d" % [branches[bi + 1].id, tier]])

	func _show_default_detail() -> void:
		_selected_id = ""
		_detail_title.text = "How it works"
		_detail_body.text = "1 skill point per level (retroactive). " \
			+ "Each node needs the one above it and its minimum level. " \
			+ "Hover a node for detail, click to unlock.  " \
			+ "[1] Fireball · [2] Frost Nova · [3] Lightning · " \
			+ "[F] Dash Slash · hold RMB for FPP catapult aim " \
			+ "(pull LMB down to charge, release to launch)."

	func show_node(node_id: String) -> void:
		if not _built:
			return
		var def := BBSkillTree.node_def(node_id)
		if def.is_empty():
			return
		_selected_id = node_id
		var branch := BBSkillTree.branch_def(str(def.branch))
		_detail_title.text = "%s %s — %s, Tier %d" % [branch.icon,
			def.name, branch.title, int(def.tier)]
		var req := str(def.requires)
		var req_text := "No prerequisite." if req == "" else \
			"Requires %s." % BBSkillTree.node_def(req).name
		_detail_body.text = "%s  %s Needs Level %d · Costs %d point.  %s" \
			% [def.desc, req_text, BBSkillTree.min_level_for(node_id),
				BBSkillTree.NODE_COST, _status_text(node_id)]

	func _status_text(node_id: String) -> String:
		if tree.is_unlocked(node_id):
			return "Status: UNLOCKED."
		var check: Dictionary = tree.can_unlock(node_id)
		if check.ok:
			return "Status: AVAILABLE — click to unlock."
		return "Status: LOCKED — %s" % check.reason

	## Bronze medallion: UiKit button style as the base surface, pill
	## radius + bronze rim. Lane 7 restyle replaces the base here only.
	func _node_style(bg: Color, border: Color, width: int) -> StyleBoxFlat:
		var s := UiKitRef.button_style("normal")
		s.bg_color = bg
		s.border_color = border
		s.set_border_width_all(width)
		s.set_corner_radius_all(33)
		s.set_content_margin_all(6.0)
		s.shadow_color = Color(0, 0, 0, 0.40)
		s.shadow_size = 5
		s.shadow_offset = Vector2(0, 2)
		return s

	func refresh() -> void:
		if not _built or tree == null:
			return
		_points_label.text = "Level %d   ·   Skill points: %d available" \
			% [tree.player_level, tree.available_points()] \
			+ "   (%d spent / %d total · 1 per level)" \
			% [tree.spent_points(), tree.total_points()]
		_connectors.segments.clear()
		for bi in BBSkillTree.BRANCHES.size():
			var branch: Dictionary = BBSkillTree.BRANCHES[bi]
			var c: Array = branch.color
			var branch_color := Color(c[0], c[1], c[2])
			for tier in range(1, 6):
				var node_id := "%s_%d" % [branch.id, tier]
				var def := BBSkillTree.node_def(node_id)
				var b: Button = _buttons[node_id]
				var unlocked_node: bool = tree.is_unlocked(node_id)
				var available: bool = tree.can_unlock(node_id).ok
				var line2: String
				if unlocked_node:
					line2 = "Tier %d · Unlocked ✓" % tier
				elif available:
					line2 = "Tier %d · Lv %d · 1 pt — click" \
						% [tier, BBSkillTree.min_level_for(node_id)]
				else:
					var req := str(def.requires)
					if req != "" and not tree.is_unlocked(req):
						line2 = "Tier %d · needs %s" \
							% [tier, BBSkillTree.node_def(req).name]
					elif tree.player_level \
							< BBSkillTree.min_level_for(node_id):
						line2 = "Tier %d · needs Level %d" \
							% [tier, BBSkillTree.min_level_for(node_id)]
					else:
						line2 = "Tier %d · no points left" % tier
				b.text = "%s %s\n%s" % [branch.icon, def.name, line2]
				b.tooltip_text = "%s — %s Tier %d\n%s\n%s" % [def.name,
					branch.title, tier, def.desc, _status_text(node_id)]
				var bg: Color
				var border: Color
				var font_color: Color
				if unlocked_node:
					# Lit bronze medallion, gold rim.
					bg = Color(0.23, 0.30, 0.14, 0.98)
					border = UiKitRef.GOLD_BRIGHT
					font_color = Color(0.98, 0.94, 0.82)
				elif available:
					# Dark bronze, branch-colour rim: ready to claim.
					bg = Color(0.26, 0.17, 0.09, 0.98)
					border = branch_color.lightened(0.35)
					font_color = Color(0.98, 0.94, 0.82)
				else:
					# Tarnished / unstruck medallion on parchment.
					bg = Color(0.76, 0.66, 0.48, 0.95)
					border = Color(0.50, 0.38, 0.22)
					font_color = Color(0.38, 0.30, 0.20)
				for state in ["normal", "hover", "pressed", "focus"]:
					var style := _node_style(
						bg.lightened(0.10) if state == "hover" else bg,
						UiKitRef.GOLD_BRIGHT if state in ["hover", "focus"]
							else border,
						2 if unlocked_node or state != "normal" else 1)
					b.add_theme_stylebox_override(state, style)
				b.add_theme_color_override("font_color", font_color)
				b.add_theme_color_override("font_hover_color",
					Color.WHITE if unlocked_node or available
						else Color(0.25, 0.18, 0.10))
				b.add_theme_color_override("font_pressed_color", Color.WHITE)
				b.add_theme_color_override("font_focus_color", font_color)
				if tier < 5:
					var cx := _col_x(bi) + NODE_W * 0.5
					var y0 := ROW_Y + (tier - 1) * ROW_PITCH + NODE_H
					_connectors.segments.append({
						"a": Vector2(cx, y0 + 1.0),
						"b": Vector2(cx, y0 + ROW_PITCH - NODE_H - 1.0),
						"color": UiKitRef.GOLD if unlocked_node
							else Color(0.55, 0.45, 0.30, 0.75),
						"width": 3.0 if unlocked_node else 2.0})
		_connectors.queue_redraw()
		if not _confirming_respec:
			_respec_button.text = "Respec (free)" \
				if tree.spent_points() == 0 else \
				"Respec (free) — refund %d" % tree.spent_points()
		if _selected_id != "":
			show_node(_selected_id)

	func _on_node_pressed(node_id: String) -> void:
		_confirming_respec = false
		var result: Dictionary = tree.unlock(node_id)
		_status_label.text = str(result.msg)
		if result.ok:
			node_unlocked.emit(node_id)
			var cb = callbacks.get("unlocked", null)
			if cb is Callable and cb.is_valid():
				cb.call(node_id)
		refresh()
		show_node(node_id)

	func _on_respec_pressed() -> void:
		if tree.spent_points() == 0:
			_status_label.text = "Nothing to respec — no points spent."
			return
		if not _confirming_respec:
			_confirming_respec = true
			_respec_button.text = "Confirm respec? Refund %d" \
				% tree.spent_points()
			_status_label.text = "Click Respec again to refund every point."
			return
		_confirming_respec = false
		var result: Dictionary = tree.respec()
		_status_label.text = str(result.msg)
		if result.ok:
			respec_done.emit(int(result.refunded))
			var cb = callbacks.get("respec", null)
			if cb is Callable and cb.is_valid():
				cb.call(int(result.refunded))
		refresh()
		if _selected_id != "":
			show_node(_selected_id)


## Build the screen (add to a CanvasLayer, toggle via open()/close()).
## callbacks: {"close": Callable, "unlocked": func(id), "respec": func(n)}
func make_screen(callbacks := {}) -> Screen:
	var screen := Screen.new()
	screen.visible = false  # coordinator calls open() (mouse contract)
	screen.setup(self, callbacks)
	return screen
