class_name BBControllerSupport
extends RefCounted
## Bladebound controller support (night round 2, Lane R3): the mapping
## table, per-pad prompt glyphs, deadzone math and a controls panel.
##
## Data-first: ACTIONS maps every gameplay verb to its keyboard key and
## joypad button/axis, so prompts, the help screen and any future input
## rebinding all read one table. prompt_for() renders the right glyph
## name per pad family (Xbox A/B/X/Y, PlayStation Cross/Circle/…,
## Switch B/A/Y/X positions). is_action_event() lets main.gd route
## InputEventJoypadButton through the same verbs as the keyboard.
##
## Wiring in main.gd (Lane R3): joypad buttons for housing/guild/
## friends/map/inventory/skills/quest/pause/interact/jump/dodge/potions
## dispatch to the existing toggle functions; left stick + right stick
## are exposed via stick_vector() for the movement/camera code.

const UiKitRef = preload("res://scripts/ui_kit.gd")

const PROFILES: Array = ["xbox", "playstation", "switch", "generic"]
const DEFAULT_DEADZONE := 0.22

## joy: JoyButton index, or -1 for axis-only. axis: JoyAxis or -1.
## keyboard: display text matching main.gd's real bindings.
const ACTIONS: Dictionary = {
	"move": {"label": "Move", "keyboard": "WASD", "joy": -1,
		"axis": JOY_AXIS_LEFT_X, "axis_label": "Left Stick"},
	"camera": {"label": "Camera", "keyboard": "Mouse", "joy": -1,
		"axis": JOY_AXIS_RIGHT_X, "axis_label": "Right Stick"},
	"attack": {"label": "Attack / Combo", "keyboard": "Left Click",
		"joy": JOY_BUTTON_X, "axis": -1},
	"aim": {"label": "Aim (hold)", "keyboard": "Right Click",
		"joy": JOY_BUTTON_LEFT_SHOULDER, "axis": -1},
	"interact": {"label": "Interact", "keyboard": "E",
		"joy": JOY_BUTTON_A, "axis": -1},
	"jump": {"label": "Jump", "keyboard": "Space",
		"joy": JOY_BUTTON_B, "axis": -1},
	"dodge": {"label": "Dodge Roll", "keyboard": "Alt",
		"joy": JOY_BUTTON_Y, "axis": -1},
	"sprint": {"label": "Sprint", "keyboard": "Shift",
		"joy": JOY_BUTTON_LEFT_STICK, "axis": -1},
	"skill_1": {"label": "Ember Blade", "keyboard": "1",
		"joy": JOY_BUTTON_RIGHT_SHOULDER, "axis": -1},
	"skill_2": {"label": "Glacial Arc", "keyboard": "2",
		"joy": JOY_BUTTON_RIGHT_STICK, "axis": -1},
	"skill_3": {"label": "Storm Edge", "keyboard": "3",
		"joy": JOY_BUTTON_DPAD_UP, "axis": -1},
	"dash_slash": {"label": "Dash Slash", "keyboard": "F",
		"joy": JOY_BUTTON_DPAD_RIGHT, "axis": -1},
	"potion_hp": {"label": "HP Potion", "keyboard": "4",
		"joy": JOY_BUTTON_DPAD_LEFT, "axis": -1},
	"potion_mp": {"label": "MP Potion", "keyboard": "5",
		"joy": JOY_BUTTON_DPAD_DOWN, "axis": -1},
	"map": {"label": "Map", "keyboard": "M",
		"joy": JOY_BUTTON_BACK, "axis": -1},
	"inventory": {"label": "Inventory", "keyboard": "I",
		"joy": JOY_BUTTON_START, "axis": -1},
	"skills": {"label": "Skills", "keyboard": "K",
		"joy": JOY_BUTTON_GUIDE, "axis": -1},
	"quest_log": {"label": "Quest Log", "keyboard": "J",
		"joy": JOY_BUTTON_MISC1, "axis": -1},
	"housing": {"label": "Housing", "keyboard": "Shift+H",
		"joy": JOY_BUTTON_PADDLE1, "axis": -1},
	"guild": {"label": "Guild", "keyboard": "G",
		"joy": JOY_BUTTON_PADDLE2, "axis": -1},
	"friends": {"label": "Friends", "keyboard": "O",
		"joy": JOY_BUTTON_PADDLE3, "axis": -1},
	"horse": {"label": "Horse", "keyboard": "H",
		"joy": JOY_BUTTON_PADDLE4, "axis": -1},
	"pause": {"label": "Pause", "keyboard": "Esc",
		"joy": JOY_BUTTON_TOUCHPAD, "axis": -1},
}

## Glyph names per pad family, keyed by JoyButton index. Godot reports
## buttons in Xbox positions; PlayStation/Switch labels differ (Switch
## swaps A/B and X/Y positions relative to Xbox).
const GLYPHS: Dictionary = {
	"xbox": {
		JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X",
		JOY_BUTTON_Y: "Y", JOY_BUTTON_BACK: "View",
		JOY_BUTTON_GUIDE: "Xbox", JOY_BUTTON_START: "Menu",
		JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
		JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
		JOY_BUTTON_DPAD_UP: "D-Pad ↑", JOY_BUTTON_DPAD_DOWN: "D-Pad ↓",
		JOY_BUTTON_DPAD_LEFT: "D-Pad ←", JOY_BUTTON_DPAD_RIGHT: "D-Pad →",
		JOY_BUTTON_MISC1: "Share", JOY_BUTTON_PADDLE1: "P1",
		JOY_BUTTON_PADDLE2: "P2", JOY_BUTTON_PADDLE3: "P3",
		JOY_BUTTON_PADDLE4: "P4", JOY_BUTTON_TOUCHPAD: "Menu",
	},
	"playstation": {
		JOY_BUTTON_A: "Cross", JOY_BUTTON_B: "Circle",
		JOY_BUTTON_X: "Square", JOY_BUTTON_Y: "Triangle",
		JOY_BUTTON_BACK: "Create", JOY_BUTTON_GUIDE: "PS",
		JOY_BUTTON_START: "Options", JOY_BUTTON_LEFT_STICK: "L3",
		JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_LEFT_SHOULDER: "L1",
		JOY_BUTTON_RIGHT_SHOULDER: "R1", JOY_BUTTON_DPAD_UP: "D-Pad ↑",
		JOY_BUTTON_DPAD_DOWN: "D-Pad ↓", JOY_BUTTON_DPAD_LEFT: "D-Pad ←",
		JOY_BUTTON_DPAD_RIGHT: "D-Pad →", JOY_BUTTON_MISC1: "Mic",
		JOY_BUTTON_PADDLE1: "P1", JOY_BUTTON_PADDLE2: "P2",
		JOY_BUTTON_PADDLE3: "P3", JOY_BUTTON_PADDLE4: "P4",
		JOY_BUTTON_TOUCHPAD: "Touchpad",
	},
	"switch": {
		JOY_BUTTON_A: "B", JOY_BUTTON_B: "A", JOY_BUTTON_X: "Y",
		JOY_BUTTON_Y: "X", JOY_BUTTON_BACK: "−", JOY_BUTTON_GUIDE: "Home",
		JOY_BUTTON_START: "+", JOY_BUTTON_LEFT_STICK: "L3",
		JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_LEFT_SHOULDER: "L",
		JOY_BUTTON_RIGHT_SHOULDER: "R", JOY_BUTTON_DPAD_UP: "D-Pad ↑",
		JOY_BUTTON_DPAD_DOWN: "D-Pad ↓", JOY_BUTTON_DPAD_LEFT: "D-Pad ←",
		JOY_BUTTON_DPAD_RIGHT: "D-Pad →", JOY_BUTTON_MISC1: "Capture",
		JOY_BUTTON_PADDLE1: "P1", JOY_BUTTON_PADDLE2: "P2",
		JOY_BUTTON_PADDLE3: "P3", JOY_BUTTON_PADDLE4: "P4",
		JOY_BUTTON_TOUCHPAD: "+",
	},
	"generic": {
		JOY_BUTTON_A: "Button 1", JOY_BUTTON_B: "Button 2",
		JOY_BUTTON_X: "Button 3", JOY_BUTTON_Y: "Button 4",
		JOY_BUTTON_BACK: "Select", JOY_BUTTON_GUIDE: "Home",
		JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_STICK: "L3",
		JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_LEFT_SHOULDER: "L1",
		JOY_BUTTON_RIGHT_SHOULDER: "R1", JOY_BUTTON_DPAD_UP: "D-Pad ↑",
		JOY_BUTTON_DPAD_DOWN: "D-Pad ↓", JOY_BUTTON_DPAD_LEFT: "D-Pad ←",
		JOY_BUTTON_DPAD_RIGHT: "D-Pad →", JOY_BUTTON_MISC1: "Misc",
		JOY_BUTTON_PADDLE1: "P1", JOY_BUTTON_PADDLE2: "P2",
		JOY_BUTTON_PADDLE3: "P3", JOY_BUTTON_PADDLE4: "P4",
		JOY_BUTTON_TOUCHPAD: "Touchpad",
	},
}


static func action_ids() -> Array:
	return ACTIONS.keys()


static func action_def(action_id: String) -> Dictionary:
	return ACTIONS.get(action_id, {})


## Pad family from Input.get_joy_name(device). Unknown pads stay generic
## rather than showing wrong glyphs.
static func detect_profile(joy_name: String) -> String:
	var n := joy_name.to_lower()
	if n.contains("playstation") or n.contains("dualsense") \
			or n.contains("dualshock") or n.contains("sony"):
		return "playstation"
	if n.contains("nintendo") or n.contains("switch") \
			or n.contains("joy-con") or n.contains("pro controller"):
		return "switch"
	if n.contains("xbox") or n.contains("xinput") \
			or n.contains("microsoft"):
		return "xbox"
	return "generic"


## Profile of the first connected pad, or "" if none is connected.
static func connected_profile() -> String:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return ""
	return detect_profile(Input.get_joy_name(int(pads[0])))


## Prompt text for one action, e.g. prompt_for("interact","xbox") = "A",
## prompt_for("interact","playstation") = "Cross". Profile "" or
## "keyboard" returns the keyboard binding. Unknown action -> "".
static func prompt_for(action_id: String, profile: String = "xbox") -> String:
	var d := action_def(action_id)
	if d.is_empty():
		return ""
	if profile == "" or profile == "keyboard":
		return str(d.keyboard)
	if int(d.joy) < 0:
		return str(d.get("axis_label", "Stick"))
	var glyphs: Dictionary = GLYPHS.get(profile, GLYPHS.generic)
	return str(glyphs.get(int(d.joy), "Button %d" % (int(d.joy) + 1)))


## "[A] Interact" style line for HUD hints.
static func prompt_line(action_id: String, profile: String = "xbox") -> String:
	var d := action_def(action_id)
	if d.is_empty():
		return ""
	return "[%s] %s" % [prompt_for(action_id, profile), d.label]


## True if this input event presses the action's joypad button.
static func is_action_event(event: InputEvent, action_id: String) -> bool:
	var d := action_def(action_id)
	if d.is_empty() or int(d.joy) < 0:
		return false
	return event is InputEventJoypadButton \
		and (event as InputEventJoypadButton).pressed \
		and int((event as InputEventJoypadButton).button_index) == int(d.joy)


## Which action (if any) a joypad button press means. "" if unmapped.
static func action_for_event(event: InputEvent) -> String:
	if not (event is InputEventJoypadButton) \
			or not (event as InputEventJoypadButton).pressed:
		return ""
	var button := int((event as InputEventJoypadButton).button_index)
	for action_id in ACTIONS:
		if int(ACTIONS[action_id].joy) == button:
			return str(action_id)
	return ""


## Radial deadzone with rescaling, so small tilts still walk slowly
## instead of jumping from 0 to deadzone speed.
static func apply_deadzone(vec: Vector2,
		deadzone: float = DEFAULT_DEADZONE) -> Vector2:
	var length := vec.length()
	if length <= deadzone:
		return Vector2.ZERO
	var scaled := clampf((length - deadzone) / (1.0 - deadzone), 0.0, 1.0)
	return vec.normalized() * scaled


## Live stick vector for a device ("left" move / "right" camera).
static func stick_vector(device: int, stick: String,
		deadzone: float = DEFAULT_DEADZONE) -> Vector2:
	var x_axis := JOY_AXIS_LEFT_X if stick == "left" else JOY_AXIS_RIGHT_X
	var y_axis := JOY_AXIS_LEFT_Y if stick == "left" else JOY_AXIS_RIGHT_Y
	return apply_deadzone(Vector2(
		Input.get_joy_axis(device, x_axis),
		Input.get_joy_axis(device, y_axis)), deadzone)


## Short rumble pulse; silently no-ops with no pad connected.
static func rumble(weak: float = 0.35, strong: float = 0.6,
		duration_sec: float = 0.18) -> void:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return
	Input.start_joy_vibration(int(pads[0]),
		clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), duration_sec)


## Mapping sanity: every action has a label + keyboard text, joypad
## buttons are unique (one button = one verb), glyphs exist for every
## mapped button in every profile. Returns error strings ([] = clean).
static func validate_mappings() -> Array:
	var errors: Array = []
	var seen_buttons: Dictionary = {}
	for action_id in ACTIONS:
		var d: Dictionary = ACTIONS[action_id]
		if str(d.get("label", "")) == "":
			errors.append("%s: missing label" % action_id)
		if str(d.get("keyboard", "")) == "":
			errors.append("%s: missing keyboard binding" % action_id)
		var joy := int(d.get("joy", -1))
		if joy >= 0:
			if seen_buttons.has(joy):
				errors.append("%s: joy button %d also used by %s"
					% [action_id, joy, seen_buttons[joy]])
			seen_buttons[joy] = action_id
			for profile in PROFILES:
				if not GLYPHS[profile].has(joy):
					errors.append("%s: no %s glyph for button %d"
						% [action_id, profile, joy])
	return errors


# ---- Prompt UI ---------------------------------------------------------

## Key-cap + label pill, e.g. [A] Interact. Matches UiKit tutorial pill.
static func make_prompt_pill(action_id: String,
		profile: String = "xbox") -> Control:
	var d := action_def(action_id)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(UiKitRef.key_cap(prompt_for(action_id, profile)))
	var label := UiKitRef.label(str(d.get("label", action_id)), 14,
		UiKitRef.TEXT, {"serif": true})
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(label)
	return h


class ControlsPanel:
	extends Control
	var close_cb: Callable

	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _unhandled_key_input(event: InputEvent) -> void:
		if visible and event is InputEventKey and event.pressed \
				and event.keycode == KEY_ESCAPE and close_cb.is_valid():
			get_viewport().set_input_as_handled()
			close_cb.call()


## Full controls listing for one profile (keyboard column always shown,
## so the panel is useful with no pad connected). callbacks: {close}.
static func make_controls_panel(profile: String = "xbox",
		callbacks: Dictionary = {}) -> Control:
	var root := ControlsPanel.new()
	var cb: Variant = callbacks.get("close", null)
	root.close_cb = cb if cb is Callable else Callable()
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.74)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := UiKitRef.make_ancient_panel("leather")
	panel.custom_minimum_size = Vector2(760, 648)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	margin.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	var title := UiKitRef.title_label("Controls", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close_btn := UiKitRef.button("Close [Esc]",
		Vector2(120, 38), false, 14)
	close_btn.disabled = not root.close_cb.is_valid()
	if root.close_cb.is_valid():
		close_btn.pressed.connect(root.close_cb)
	head.add_child(close_btn)
	var pad_text := "Keyboard + mouse"
	if profile != "" and profile != "keyboard":
		pad_text = "Controller: %s layout (keyboard shown too)" \
			% profile.capitalize()
	v.add_child(UiKitRef.label(pad_text, 14, UiKitRef.TEXT_DIM,
		{"serif": true, "italic": true}))
	v.add_child(UiKitRef.gold_rule())
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 5)
	scroll.add_child(rows)
	for action_id in ACTIONS:
		var d: Dictionary = ACTIONS[action_id]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var name_label := UiKitRef.label(str(d.label), 15, UiKitRef.TEXT)
		name_label.custom_minimum_size.x = 200
		h.add_child(name_label)
		h.add_child(UiKitRef.key_cap(str(d.keyboard)))
		if profile != "" and profile != "keyboard":
			h.add_child(UiKitRef.key_cap(
				prompt_for(str(action_id), profile)))
		rows.add_child(h)
	return root
