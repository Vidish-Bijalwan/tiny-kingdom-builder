extends CanvasLayer
## Bladebound crafting screen (Lane 4): alchemy/crafting + blacksmith upgrade.
##
## One screen, two modes:
##   open("alchemy", game)    — recipe list from BBEconomy.RECIPES (brewing,
##                              cooking, milling), ingredient owned/needed
##                              with green/red feedback, Craft button.
##   open("blacksmith", game) — weapon / armour upgrade tracks from
##                              BBEconomy.UPGRADE_TIERS, materials + gold cost,
##                              stat before -> after, Upgrade button.
##
## `game` is duck-typed (main.gd in production, a mock in tests). Contract:
##   vars:  inventory: Dictionary (item_id -> count, mutated in place),
##          gold: int (written back), hp_potions / mp_potions: int (synced
##          both ways — main.gd's vars are authoritative on open, the
##          inventory dict is authoritative after a craft),
##          level: int (for the sword-hit estimate; optional),
##          weapon_tier / armor_tier: int (optional; internal fallback kept
##          if absent, but the coordinator should add them — see patch).
##   funcs (all optional): _add_xp(int), _show_message(String), _update_hud()
##
## Display names: set `weapon_label_text` / `armour_label_text` before open()
## (e.g. from WEAPON_REGISTRY / SHIELD_REGISTRY in main.gd).
##
## Free-brew compatibility: the old cauldron behaviour (E = free random
## potion, 45s cooldown, +XP orbs) is preserved as the "Cauldron gift"
## button in alchemy mode. Set `free_brew_ready` / `free_brew_seconds_left`
## before open(); pressing it emits `free_brew_requested` so the coordinator
## runs its existing logic, then calls refresh() + show_feedback(...).
## If nothing is connected to the signal, a standalone default brew happens
## (random HP/MP potion +1) so the screen works on its own.
##
## Input: opening pauses the tree (like pause/quest screens) and shows the
## cursor; this layer runs PROCESS_MODE_ALWAYS. Esc or E closes (E is
## ignored for 300ms after open so the opening keypress can't re-close it),
## restoring the previous pause state and capturing the mouse again.

signal closed
signal crafted(recipe_id: String, result_item_id: String, xp: int)
signal upgraded(track: String, new_tier: int)
signal action_failed(message: String)
signal free_brew_requested
signal gear_changed(track: String)  # Lane S3: repair/reforge/enchant

const Economy = preload("res://scripts/economy.gd")
const Depth = preload("res://scripts/economy_depth.gd")  # Lane S3
const UiKitRef = preload("res://scripts/ui_kit.gd")

const MODE_ALCHEMY := "alchemy"
const MODE_BLACKSMITH := "blacksmith"

const PANEL_SIZE := Vector2(980, 600)
const COL_ENOUGH := Color(0.15, 0.42, 0.13)   # dark green on parchment
const COL_MISSING := Color(0.64, 0.13, 0.09)  # dark red on parchment
const COL_INK_SOFT := Color(0.38, 0.29, 0.17)

var weapon_label_text := "Your Weapon"
var armour_label_text := "Your Armour"
var free_brew_ready := true
var free_brew_seconds_left := 0

var _mode := MODE_ALCHEMY
var _game: Object = null
var _is_open := false
var _selected_recipe := "potion_brewed_hp"
var _selected_track := "weapon"  # "weapon" | "armour"
var _opened_msec := 0
var _was_paused := false
var _feedback_text := ""
var _feedback_good := true
var _fallback_tiers := {"weapon": 0, "armour": 0}
var _fallback_econ_state := {}  # used only if game has no economy_state
var _selected_enchant := {"weapon": "ember", "armour": "guardian"}

var _root: Control
var _panel: PanelContainer
var _title_label: Label
var _subtitle_label: Label
var _gold_label: Label
var _list_title: Label
var _list_box: VBoxContainer
var _list_scroll: ScrollContainer
var _detail_box: VBoxContainer
var _free_brew_button: Button
var _sfx: AudioStreamPlayer
var _sfx2: AudioStreamPlayer


func _ready() -> void:
	layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false



# ---- Style (RESTYLE POINTS for Lane 7 ui_kit) -------------------------------
# Ancient parchment/wood/bronze look, built only from UiKit primitives
# (panel_style / button / label / gold_rule / corner_brackets + UiKit
# colours & serif fonts). When Lane 7's rebuilt ui_kit lands, the
# coordinator swaps these four helpers for its plaque/ribbon/seal builders;
# no layout code changes needed.

const COL_WOOD := Color(0.23, 0.15, 0.09)
const COL_WOOD_DARK := Color(0.16, 0.10, 0.06)
const COL_BRONZE := Color(0.55, 0.38, 0.18)
const COL_WAX := Color(0.55, 0.12, 0.10)


## Outer screen panel: aged parchment, ornate bronze border.
func _outer_panel_style() -> StyleBox:
	return UiKitRef.panel_style(true, true)


## Recipe/track list inset: dark wood plaque.
func _wood_plaque_style() -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(COL_WOOD_DARK, 0.97)
	st.border_color = COL_BRONZE
	st.set_border_width_all(2)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(10.0)
	st.shadow_color = Color(0, 0, 0, 0.45)
	st.shadow_size = 6
	st.shadow_offset = Vector2(0, 2)
	return st


## Detail inset: lighter parchment sheet on the outer parchment.
func _detail_sheet_style() -> StyleBox:
	var st := UiKitRef.panel_style(true, true) as AncientStyleBox
	st.bg_color = Color(0.93, 0.85, 0.66, 0.98)
	st.border_color = COL_BRONZE
	return st


## Ribbon banner behind the screen title.
func _ribbon_style() -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = COL_WOOD
	st.border_color = UiKitRef.GOLD
	st.set_border_width_all(2)
	st.set_corner_radius_all(4)
	st.content_margin_left = 18.0
	st.content_margin_right = 18.0
	st.content_margin_top = 6.0
	st.content_margin_bottom = 6.0
	st.shadow_color = Color(0, 0, 0, 0.4)
	st.shadow_size = 5
	st.shadow_offset = Vector2(0, 2)
	return st


## Red wax seal with a stamped star.
func _wax_seal() -> PanelContainer:
	var seal := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = COL_WAX
	st.border_color = Color(0.38, 0.08, 0.07)
	st.set_border_width_all(2)
	st.set_corner_radius_all(24)
	st.set_content_margin_all(2.0)
	st.shadow_color = Color(0, 0, 0, 0.45)
	st.shadow_size = 4
	st.shadow_offset = Vector2(0, 2)
	seal.add_theme_stylebox_override("panel", st)
	seal.custom_minimum_size = Vector2(48, 48)
	var star := UiKitRef.label("✦", 24, Color(0.96, 0.82, 0.55),
		{"align": HORIZONTAL_ALIGNMENT_CENTER})
	star.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	seal.add_child(star)
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return seal


# ---- Public API -------------------------------------------------------------

## mode: "alchemy" (aliases "crafting"/"cooking") or "blacksmith"
## (alias "smith"/"upgrade"). game: see contract in the header comment.
func open(p_mode: String, game: Object) -> void:
	if _root == null:
		_build()
	_mode = MODE_BLACKSMITH if p_mode in [MODE_BLACKSMITH, "smith", "upgrade"] \
		else MODE_ALCHEMY
	_game = game
	_feedback_text = ""
	_sync_from_game()
	if not _is_open:
		_was_paused = get_tree().paused
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	visible = true
	_is_open = true
	_opened_msec = Time.get_ticks_msec()
	refresh()
	_play_sfx("res://assets/audio/sfx/ui_open.ogg", 1.0, -14.0)


func close() -> void:
	if not _is_open:
		return
	_is_open = false
	visible = false
	get_tree().paused = _was_paused
	if not _was_paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_play_sfx("res://assets/audio/sfx/ui_close.ogg", 1.0, -14.0)
	closed.emit()


func is_open() -> bool:
	return _is_open


func mode() -> String:
	return _mode


func select_recipe(recipe_id: String) -> void:
	if Economy.RECIPES.has(recipe_id):
		_selected_recipe = recipe_id
		refresh()


func select_track(track: String) -> void:
	if track in ["weapon", "armour", "armor"]:
		_selected_track = "armour" if track == "armor" else track
		refresh()


## Show a message in the detail pane (used by the coordinator after a
## free brew, and internally after craft/upgrade attempts).
func show_feedback(text: String, good := true) -> void:
	_feedback_text = text
	_feedback_good = good
	refresh()


## Attempt to craft a recipe through BBEconomy.cook(). Returns the economy
## result dict ({ok, result, xp, msg} or {ok:false, msg}); on failure the
## inventory is untouched and the reason is shown in red with a shake.
func try_craft(recipe_id: String) -> Dictionary:
	if _game == null:
		return {"ok": false, "msg": "No game state bound."}
	_selected_recipe = recipe_id
	var inv := _inventory()
	var res: Dictionary = Depth.craft_with_quality(_econ_state(),
		recipe_id, inv)
	if bool(res.get("ok", false)):
		_sync_to_game()
		var xp := int(res.get("xp", 0))
		if xp > 0:
			if _game.has_method("_add_xp"):
				_game.call("_add_xp", xp)
			elif _game.get("xp") != null:
				_game.set("xp", int(_game.get("xp")) + xp)
		_feedback_text = str(res.get("msg", "Crafted!"))
		_feedback_good = true
		refresh()
		_celebrate("+1 %s %s" % [str(res.get("quality_name", "")),
			_item_name(str(res.get("result", "")))],
			Color(0.45, 0.95, 0.5))
		_play_sfx("res://assets/audio/sfx/loot_potion.ogg", 1.05, -10.0)
		_play_sfx("res://assets/audio/metal_pot_1.ogg", 1.0, -13.0, true)
		crafted.emit(recipe_id, str(res.get("result", "")), xp)
	else:
		_feedback_text = str(res.get("msg", "Cannot craft that."))
		_feedback_good = false
		refresh()
		_shake()
		_play_sfx("res://assets/audio/sfx/ui_error.ogg", 1.0, -12.0)
		action_failed.emit(_feedback_text)
	return res


## Attempt to upgrade a track ("weapon"/"armour") through
## BBEconomy.apply_upgrade(). Gold and tier are written back to the game.
func try_upgrade(track: String) -> Dictionary:
	if _game == null:
		return {"ok": false, "msg": "No game state bound."}
	_selected_track = "armour" if track == "armor" else track
	var inv := _inventory()
	var res: Dictionary = Economy.apply_upgrade(_tier(_selected_track),
		_gold(), inv)
	if bool(res.get("ok", false)):
		_game.set("gold", int(res.get("gold", _gold())))
		_set_tier(_selected_track, int(res.get("tier", _tier(_selected_track))))
		Depth.gear(_econ_state(), _selected_track)["durability"] = 100.0
		_sync_to_game()
		_feedback_text = str(res.get("msg", "Upgraded!"))
		_feedback_good = true
		refresh()
		_celebrate("Tier %d — %s" % [int(res.get("tier", 0)),
			str(Economy.UPGRADE_TIERS[int(res.get("tier", 0))].name)],
			Color(1.0, 0.85, 0.4))
		_play_sfx("res://assets/audio/sfx/clank_heavy.ogg", 1.0, -8.0)
		_play_sfx("res://assets/audio/sfx/jingle_levelup.ogg", 1.15, -14.0, true)
		upgraded.emit(_selected_track, int(res.get("tier", 0)))
	else:
		_feedback_text = str(res.get("msg", "Cannot upgrade."))
		_feedback_good = false
		refresh()
		_shake()
		_play_sfx("res://assets/audio/sfx/ui_error.ogg", 1.0, -12.0)
		action_failed.emit(_feedback_text)
	return res


## Lane S3 gear actions (blacksmith): repair / reforge / enchant.
## All write gold back to the game and emit gear_changed on success.
func try_repair(track: String, self_repair: bool = false) -> Dictionary:
	if _game == null:
		return {"ok": false, "msg": "No game state bound."}
	_selected_track = "armour" if track == "armor" else track
	var res: Dictionary = Depth.apply_repair(_econ_state(),
		_selected_track, _tier(_selected_track), _gold(), _inventory(),
		self_repair)
	return _gear_result(res, "res://assets/audio/sfx/clank_light.ogg")


func try_reforge(track: String) -> Dictionary:
	if _game == null:
		return {"ok": false, "msg": "No game state bound."}
	_selected_track = "armour" if track == "armor" else track
	var res: Dictionary = Depth.apply_reforge(_econ_state(),
		_selected_track, _gold(), _inventory())
	return _gear_result(res, "res://assets/audio/sfx/clank_heavy.ogg")


func try_enchant(track: String, enchant_id: String = "") -> Dictionary:
	if _game == null:
		return {"ok": false, "msg": "No game state bound."}
	_selected_track = "armour" if track == "armor" else track
	var eid := enchant_id if enchant_id != "" \
		else str(_selected_enchant[_selected_track])
	var res: Dictionary = Depth.apply_enchant(_econ_state(),
		_selected_track, eid, _gold(), _inventory())
	return _gear_result(res, "res://assets/audio/sfx/jingle_levelup.ogg")


## Cycle the enchantment the Enchant button will apply for this track.
func cycle_enchant(track: String) -> String:
	var t := "armour" if track == "armor" else track
	var options: Array = []
	for eid in Depth.ENCHANTMENTS:
		var def: Dictionary = Depth.ENCHANTMENTS[eid]
		if str(def.track) == "both" or str(def.track) == t:
			options.append(eid)
	options.sort()
	var idx := options.find(str(_selected_enchant[t]))
	_selected_enchant[t] = options[(idx + 1) % options.size()]
	refresh()
	return str(_selected_enchant[t])


func _gear_result(res: Dictionary, sfx: String) -> Dictionary:
	if bool(res.get("ok", false)):
		_game.set("gold", int(res.get("gold", _gold())))
		_sync_to_game()
		_feedback_text = str(res.get("msg", "Done."))
		_feedback_good = true
		refresh()
		_play_sfx(sfx, 1.05, -10.0)
		gear_changed.emit(_selected_track)
	else:
		_feedback_text = str(res.get("msg", "Cannot do that."))
		_feedback_good = false
		refresh()
		_shake()
		_play_sfx("res://assets/audio/sfx/ui_error.ogg", 1.0, -12.0)
		action_failed.emit(_feedback_text)
	return res


## Shared Lane S3 state: main.gd owns `economy_state` (saved); tests /
## standalone use get a screen-local fallback so the UI still works.
func _econ_state() -> Dictionary:
	if _game != null and "economy_state" in _game:
		var st = _game.get("economy_state")
		if st is Dictionary:
			return Depth.ensure_state(st)
	if _fallback_econ_state.is_empty():
		_fallback_econ_state = Depth.default_state()
	return Depth.ensure_state(_fallback_econ_state)


## Rebuild list + detail from current game state. Call after external
## changes (free brew, loot, gold) while the screen is open.
func refresh() -> void:
	if _root == null or _game == null:
		return
	var scroll_pos := _list_scroll.scroll_vertical if _list_scroll else 0
	_title_label.text = "THE BUBBLING CAULDRON" if _mode == MODE_ALCHEMY \
		else "EMBERFALL SMITHY"
	_subtitle_label.text = \
		"Alchemy & crafting — brew, cook and prepare for the climb." \
		if _mode == MODE_ALCHEMY else \
		"Halla Ironhand's anvil — steel remembers every blow."
	_gold_label.text = "Gold:  %d" % _gold()
	_list_title.text = "RECIPES" if _mode == MODE_ALCHEMY else "UPGRADE TRACK"
	_clear(_list_box)
	_clear(_detail_box)
	if _mode == MODE_ALCHEMY:
		_build_recipe_list()
		_build_recipe_detail()
	else:
		_build_track_list()
		_build_upgrade_detail()
	_free_brew_button.visible = _mode == MODE_ALCHEMY
	if _free_brew_button.visible:
		_free_brew_button.disabled = not free_brew_ready
		_free_brew_button.text = "Cauldron gift: free brew (45s)" \
			if free_brew_ready else \
			"Cauldron gift bubbling… %ds" % maxi(1, free_brew_seconds_left)
	if scroll_pos > 0:
		_list_scroll.set_deferred("scroll_vertical", scroll_pos)


# ---- Input ------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	var key_event := event as InputEventKey
	if key_event != null and key_event.pressed and not key_event.echo \
			and key_event.keycode in [KEY_ESCAPE, KEY_E]:
		# Ignore the very keypress that opened us (E at the cauldron/anvil).
		if Time.get_ticks_msec() - _opened_msec < 300:
			return
		get_viewport().set_input_as_handled()
		close()


# ---- Game-state helpers -----------------------------------------------------

func _inventory() -> Dictionary:
	var inv = _game.get("inventory")
	if inv is Dictionary:
		return inv
	var fresh := {}
	_game.set("inventory", fresh)
	return fresh


func _gold() -> int:
	var g = _game.get("gold")
	return int(g) if g != null else 0


func _tier(track: String) -> int:
	var v = _game.get("weapon_tier" if track == "weapon" else "armor_tier")
	if v == null:
		v = _game.get("armour_tier") if track == "armour" else null
	return int(v) if v != null else int(_fallback_tiers[track])


func _set_tier(track: String, tier: int) -> void:
	_fallback_tiers[track] = tier
	_game.set("weapon_tier" if track == "weapon" else "armor_tier", tier)


func _owned(item_id: String) -> int:
	return int(_inventory().get(item_id, 0))


func _item_name(item_id: String) -> String:
	var def: Dictionary = Economy.item_def(item_id)
	return str(def.get("name", item_id))


## main.gd keeps hp_potions/mp_potions as the live counters (drinking and
## loot touch only those), so on open they overwrite the inventory entries.
func _sync_from_game() -> void:
	if _game == null:
		return
	var inv := _inventory()
	for pair in [["hp_potions", "hp_potion"], ["mp_potions", "mp_potion"]]:
		var v = _game.get(pair[0])
		if v != null:
			if int(v) > 0:
				inv[pair[1]] = int(v)
			else:
				inv.erase(pair[1])


## After a craft/upgrade the inventory dict is truth; push potion counts
## back into main.gd's counters and refresh its HUD.
func _sync_to_game() -> void:
	if _game == null:
		return
	if _game.get("hp_potions") != null:
		_game.set("hp_potions", _owned("hp_potion"))
	if _game.get("mp_potions") != null:
		_game.set("mp_potions", _owned("mp_potion"))
	if _game.has_method("_update_hud"):
		_game.call("_update_hud")


# ---- UI construction --------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.07, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _outer_panel_style())
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -PANEL_SIZE.x / 2.0
	_panel.offset_top = -PANEL_SIZE.y / 2.0
	_panel.offset_right = PANEL_SIZE.x / 2.0
	_panel.offset_bottom = PANEL_SIZE.y / 2.0
	_root.add_child(_panel)
	_panel.add_child(UiKitRef.corner_brackets(COL_BRONZE))

	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 26)
	_panel.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	margin.add_child(col)

	# Header: title | gold | close
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	col.add_child(header)
	var ribbon := PanelContainer.new()
	ribbon.add_theme_stylebox_override("panel", _ribbon_style())
	ribbon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(ribbon)
	_title_label = UiKitRef.label("", 27, UiKitRef.GOLD_BRIGHT,
		{"title": true, "weight": 700, "spacing": 1.5})
	ribbon.add_child(_title_label)
	header.add_child(_wax_seal())
	_gold_label = UiKitRef.label("", 19, UiKitRef.INK, {"bold": true})
	_gold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_gold_label)
	var close_btn := UiKitRef.button("Close  [Esc]", Vector2(132, 40), false, 15)
	close_btn.pressed.connect(close)
	header.add_child(close_btn)

	_subtitle_label = UiKitRef.label("", 16, COL_INK_SOFT,
		{"serif": true, "italic": true})
	col.add_child(_subtitle_label)
	col.add_child(UiKitRef.gold_rule())

	# Body: list (left) + parchment detail (right)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 408
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)
	_list_title = UiKitRef.label("", 15, COL_BRONZE,
		{"title": true, "weight": 700, "spacing": 2.0})
	left.add_child(_list_title)
	var wood := PanelContainer.new()
	wood.add_theme_stylebox_override("panel", _wood_plaque_style())
	wood.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(wood)
	_list_scroll = ScrollContainer.new()
	_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	wood.add_child(_list_scroll)
	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 6)
	_list_scroll.add_child(_list_box)
	_free_brew_button = UiKitRef.button("", Vector2(408, 44), true, 15)
	_free_brew_button.pressed.connect(_on_free_brew)
	left.add_child(_free_brew_button)

	var detail_panel := PanelContainer.new()
	detail_panel.add_theme_stylebox_override("panel", _detail_sheet_style())
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(detail_panel)
	detail_panel.add_child(UiKitRef.corner_brackets(COL_BRONZE))
	var dmargin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		dmargin.add_theme_constant_override(side, 20)
	detail_panel.add_child(dmargin)
	_detail_box = VBoxContainer.new()
	_detail_box.add_theme_constant_override("separation", 5)
	dmargin.add_child(_detail_box)

	var footer := UiKitRef.label(
		"[Esc] or [E] close  ·  red means missing  ·  crafting is free, upgrades cost gold + materials",
		13, COL_INK_SOFT, {"align": HORIZONTAL_ALIGNMENT_CENTER})
	col.add_child(footer)

	_sfx = AudioStreamPlayer.new()
	add_child(_sfx)
	_sfx2 = AudioStreamPlayer.new()
	add_child(_sfx2)


func _clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _recipe_category(recipe_id: String) -> String:
	if recipe_id.begins_with("potion_"):
		return "Brew"
	if recipe_id in ["flour_milled", "bread_baked", "aether_shard_cut",
			"repair_kit_assembled"]:
		return "Prepare"
	return "Cook"


const CATEGORY_RANK := {"Brew": 0, "Cook": 1, "Prepare": 2}

## Where an ingredient comes from (gather nodes / vendors in economy.gd).
const SOURCE_HINTS := {
	"sunpetal_herb": "Gather: sunpetal patches (Emberfall east, Millbrook river)",
	"mooncap_mushroom": "Gather: mooncap rings (Pinehollow, temple woods)",
	"pine_resin": "Gather: resinous pines · Trader: Pinehollow",
	"pine_wood": "Gather: straight pines · Trader: Pinehollow",
	"skyiron_ore": "Mine: skyiron veins (Millbrook west, tower, ruin)",
	"hide_tough": "Hunt boar/wolf · Trader: Pinehollow / smithy",
	"raw_meat": "Hunt animals in the wilds",
	"riverfish": "Fish: Millbrook brook (needs a rod)",
	"wheat_sheaf": "Gather: Wheatmere fields",
	"flour_sack": "Mill wheat x3 here, or buy at Wheatmere market",
	"apple_sky": "Buy: general store / inn / Wheatmere market",
	"gem_sky": "Castle heart crystal · Boutique: Aurelion",
	"rune_crystal": "Buy: smithy / Aurelion boutique",
}


func _build_recipe_list() -> void:
	var ids: Array = Economy.RECIPES.keys()
	ids.sort_custom(func(a, b) -> bool:
		var ra := int(CATEGORY_RANK[_recipe_category(a)])
		var rb := int(CATEGORY_RANK[_recipe_category(b)])
		if ra != rb:
			return ra < rb
		return str(Economy.RECIPES[a].name) < str(Economy.RECIPES[b].name))
	for recipe_id in ids:
		var recipe: Dictionary = Economy.RECIPES[recipe_id]
		var check: Dictionary = Economy.can_cook(recipe_id, _inventory())
		var can_craft := bool(check.get("ok", false))
		var marker := "▸ " if recipe_id == _selected_recipe else "   "
		var status := "✓ Ready" if can_craft else "✗ Missing ingredients"
		var btn := UiKitRef.button(
			"%s%s · %s\n%s  ·  +%d XP  ·  owned x%d" % [marker,
				_recipe_category(recipe_id), str(recipe.name), status,
				int(recipe.xp), _owned(str(recipe.result))],
			Vector2(392, 56), recipe_id == _selected_recipe, 15)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if not can_craft and recipe_id != _selected_recipe:
			btn.add_theme_color_override("font_color",
				Color(0.72, 0.66, 0.58))
		var rid: String = recipe_id
		btn.pressed.connect(func() -> void:
			_play_sfx("res://assets/audio/sfx/ui_click.ogg", 1.0, -14.0)
			select_recipe(rid))
		_list_box.add_child(btn)


func _build_recipe_detail() -> void:
	var recipe: Dictionary = Economy.RECIPES.get(_selected_recipe, {})
	if recipe.is_empty():
		_detail_box.add_child(UiKitRef.label("No recipe selected.", 17,
			UiKitRef.INK, {"serif": true}))
		return
	var result_id := str(recipe.result)
	var result_def: Dictionary = Economy.item_def(result_id)
	_detail_title(str(recipe.name))
	_detail_box.add_child(UiKitRef.label(
		"%s  ·  you carry x%d  ·  +%d XP" % [_recipe_category(_selected_recipe),
			_owned(result_id), int(recipe.xp)],
		15, COL_INK_SOFT, {"serif": true, "italic": true}))
	_detail_box.add_child(UiKitRef.label(str(result_def.get("desc", "")), 16,
		UiKitRef.INK, {"serif": true, "wrap": true}))
	_detail_box.add_child(UiKitRef.label(
		"Crafting Lv%d — quality rolls Crude→Legendary; finer work sells "
		% Depth.craft_level(_econ_state())
		+ "for more and its buffs hit harder.",
		13, COL_BRONZE, {"serif": true, "italic": true, "wrap": true}))
	_detail_box.add_child(_spacer(4))
	_detail_box.add_child(UiKitRef.label("INGREDIENTS", 14, COL_INK_SOFT,
		{"title": true, "weight": 700, "spacing": 2.0}))
	for item_id in recipe.ingredients:
		_detail_box.add_child(_requirement_row(str(item_id),
			int(recipe.ingredients[item_id])))
		_source_hint(str(item_id))
	_detail_box.add_child(_spacer(0, true))
	_feedback_row()
	var check: Dictionary = Economy.can_cook(_selected_recipe, _inventory())
	var can_craft := bool(check.get("ok", false))
	var action := UiKitRef.button(
		"Craft %s" % str(recipe.name) if can_craft else "Missing ingredients",
		Vector2(0, 44), true, 17)
	action.pressed.connect(func() -> void: try_craft(_selected_recipe))
	_detail_box.add_child(action)


func _build_track_list() -> void:
	for track in ["weapon", "armour"]:
		var tier := _tier(track)
		var tier_def: Dictionary = Economy.UPGRADE_TIERS[tier]
		var marker := "▸ " if track == _selected_track else "   "
		var stat := "Damage x%.2f" % float(tier_def.damage_mult) \
			if track == "weapon" else \
			"Defense +%d" % int(tier_def.defense_bonus)
		var btn := UiKitRef.button(
			"%s%s — %s\nTier %d · %s · %s" % [marker,
				"Weapon" if track == "weapon" else "Armour",
				weapon_label_text if track == "weapon" else armour_label_text,
				tier, str(tier_def.name), stat],
			Vector2(392, 64), track == _selected_track, 16)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var t: String = track
		btn.pressed.connect(func() -> void:
			_play_sfx("res://assets/audio/sfx/ui_click.ogg", 1.0, -14.0)
			select_track(t))
		_list_box.add_child(btn)
	_list_box.add_child(UiKitRef.label(
		"Both tracks share Halla's tier ladder (0–5).\nRunes socket separately at the smithy.",
		14, UiKitRef.TEXT_DIM, {"serif": true, "italic": true, "wrap": true}))
	var ladder_lines: Array = ["TIER LADDER"]
	for t in Economy.UPGRADE_TIERS:
		ladder_lines.append("Tier %d · %s — Damage x%.2f · Defense +%d" % [
			int(t.tier), str(t.name), float(t.damage_mult),
			int(t.defense_bonus)])
	var ladder := UiKitRef.label("\n".join(ladder_lines), 14, UiKitRef.TEXT_DIM,
		{"serif": true})
	ladder.add_theme_constant_override("line_spacing", 2)
	_list_box.add_child(ladder)


func _build_upgrade_detail() -> void:
	var track := _selected_track
	var tier := _tier(track)
	var cur: Dictionary = Economy.UPGRADE_TIERS[tier]
	var quote: Dictionary = Economy.upgrade_quote(tier)
	_detail_title("%s — %s" % [
		"Weapon" if track == "weapon" else "Armour",
		weapon_label_text if track == "weapon" else armour_label_text])
	if not bool(quote.get("ok", false)):
		_detail_box.add_child(UiKitRef.label(
			"Tier %d · %s — the finest tier. Nothing left to teach it." % [
				tier, str(cur.name)], 17, UiKitRef.INK, {"serif": true, "wrap": true}))
		_stat_lines(track, cur, cur)
		_build_gear_section(track)
		_detail_box.add_child(_spacer(0, true))
		_feedback_row()
		var done := UiKitRef.button("Finest tier reached", Vector2(0, 44), false, 16)
		done.disabled = true
		_detail_box.add_child(done)
		return
	var nxt: Dictionary = Economy.UPGRADE_TIERS[int(quote.next_tier)]
	_detail_box.add_child(UiKitRef.label(
		"Tier %d · %s   →   Tier %d · %s" % [tier, str(cur.name),
			int(quote.next_tier), str(nxt.name)],
		17, UiKitRef.INK, {"serif": true, "bold": true}))
	_stat_lines(track, cur, nxt)
	_detail_box.add_child(_spacer(4))
	_detail_box.add_child(UiKitRef.label("MATERIALS & COST", 14, COL_INK_SOFT,
		{"title": true, "weight": 700, "spacing": 2.0}))
	for item_id in quote.materials:
		_detail_box.add_child(_requirement_row(str(item_id),
			int(quote.materials[item_id])))
	_detail_box.add_child(_gold_row(int(quote.cost_gold)))
	_build_gear_section(track)
	_detail_box.add_child(_spacer(0, true))
	_feedback_row()
	var afford := _gold() >= int(quote.cost_gold)
	for item_id in quote.materials:
		if _owned(str(item_id)) < int(quote.materials[item_id]):
			afford = false
	var action := UiKitRef.button(
		"Upgrade to %s — %d gold" % [str(nxt.name), int(quote.cost_gold)]
			if afford else "Missing materials or gold",
		Vector2(0, 44), true, 17)
	action.pressed.connect(func() -> void: try_upgrade(_selected_track))
	_detail_box.add_child(action)


## Lane S3: quality / durability / enchantment + repair, reforge and
## enchant actions for the selected track.
func _build_gear_section(track: String) -> void:
	var state := _econ_state()
	var g := Depth.gear(state, track)
	var ench := "no enchantment"
	if str(g.enchant) != "":
		ench = "%s %s" % [Depth.ENCHANTMENTS[str(g.enchant)].name,
			["", "I", "II", "III"][int(g.enchant_level)]]
	_detail_box.add_child(UiKitRef.label(
		"%s quality · durability %d%% (%s) · %s · effectiveness x%.2f" % [
			Depth.quality_def(str(g.quality)).name,
			int(round(float(g.durability))),
			Depth.durability_label(float(g.durability)), ench,
			Depth.gear_effectiveness(state, track)],
		14, COL_BRONZE, {"serif": true, "bold": true, "wrap": true}))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_detail_box.add_child(row)
	var rq: Dictionary = Depth.repair_quote(state, track, _tier(track))
	var repair_btn := UiKitRef.button(
		"Repair %dg" % int(rq.get("cost_gold", 0))
			if bool(rq.get("ok", false)) else "Repair — pristine",
		Vector2(0, 34), false, 13)
	repair_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	repair_btn.disabled = not bool(rq.get("ok", false))
	repair_btn.pressed.connect(func() -> void: try_repair(track))
	row.add_child(repair_btn)
	var fq: Dictionary = Depth.reforge_quote(state, track)
	var reforge_btn := UiKitRef.button(
		"Reforge → %s (%dg, %d%%)" % [
			Depth.quality_def(str(fq.get("to", "common"))).name,
			int(fq.get("cost_gold", 0)),
			int(round(float(fq.get("chance", 0.0)) * 100.0))]
			if bool(fq.get("ok", false)) else "Reforge — Legendary",
		Vector2(0, 34), false, 13)
	reforge_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reforge_btn.disabled = not bool(fq.get("ok", false))
	reforge_btn.pressed.connect(func() -> void: try_reforge(track))
	row.add_child(reforge_btn)
	var eid := str(_selected_enchant[track])
	var eq: Dictionary = Depth.enchant_quote(state, track, eid)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	_detail_box.add_child(row2)
	var cycle_btn := UiKitRef.button("Enchant: %s ▸" % [
		Depth.ENCHANTMENTS[eid].name], Vector2(0, 34), false, 13)
	cycle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cycle_btn.pressed.connect(func() -> void: cycle_enchant(track))
	row2.add_child(cycle_btn)
	var enchant_btn := UiKitRef.button(
		"Bind %s (%dg)" % [["", "I", "II", "III"][
			int(eq.get("next_level", 1))], int(eq.get("cost_gold", 0))]
			if bool(eq.get("ok", false)) else "Bind — peak",
		Vector2(0, 34), true, 13)
	enchant_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enchant_btn.disabled = not bool(eq.get("ok", false))
	enchant_btn.pressed.connect(func() -> void: try_enchant(track))
	row2.add_child(enchant_btn)
	if bool(eq.get("ok", false)):
		var mats := PackedStringArray()
		for item_id in eq.materials:
			mats.append("%s x%d (have %d)" % [_item_name(str(item_id)),
				int(eq.materials[item_id]), _owned(str(item_id))])
		_detail_box.add_child(UiKitRef.label(
			"Needs %s" % ", ".join(mats),
			12, COL_INK_SOFT, {"serif": true, "italic": true,
				"wrap": true}))


func _stat_lines(track: String, cur: Dictionary, nxt: Dictionary) -> void:
	if track == "weapon":
		_detail_box.add_child(_stat_row("Damage multiplier",
			"x%.2f" % float(cur.damage_mult), "x%.2f" % float(nxt.damage_mult)))
		var level_v = _game.get("level")
		var base := 16.0 + 4.0 * float(int(level_v) if level_v != null else 1)
		_detail_box.add_child(_stat_row("Sword hit (base, before combo)",
			"%.0f" % (base * float(cur.damage_mult)),
			"%.0f" % (base * float(nxt.damage_mult))))
	else:
		_detail_box.add_child(_stat_row("Defense bonus",
			"+%d" % int(cur.defense_bonus), "+%d" % int(nxt.defense_bonus)))
		_detail_box.add_child(_stat_row("Damage taken per hit",
			"-%d" % int(cur.defense_bonus), "-%d" % int(nxt.defense_bonus)))


func _detail_title(text: String) -> void:
	_detail_box.add_child(UiKitRef.label(text, 24, UiKitRef.INK,
		{"title": true, "weight": 700, "spacing": 0.5}))


func _requirement_row(item_id: String, needed: int) -> HBoxContainer:
	var owned := _owned(item_id)
	var enough := owned >= needed
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var name_label := UiKitRef.label(
		"%s %s" % ["✓" if enough else "✗", _item_name(item_id)],
		15, UiKitRef.INK, {"serif": true})
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	row.add_child(UiKitRef.label("%d / %d" % [owned, needed], 15,
		COL_ENOUGH if enough else COL_MISSING, {"bold": true}))
	return row


func _source_hint(item_id: String) -> void:
	if SOURCE_HINTS.has(item_id):
		var hint := UiKitRef.label("      " + str(SOURCE_HINTS[item_id]), 13,
			COL_INK_SOFT, {"serif": true, "italic": true, "wrap": true})
		_detail_box.add_child(hint)


func _gold_row(cost: int) -> HBoxContainer:
	var enough := _gold() >= cost
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var name_label := UiKitRef.label("%s Gold" % ("✓" if enough else "✗"),
		15, UiKitRef.INK, {"serif": true})
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	row.add_child(UiKitRef.label("%d / %d" % [_gold(), cost], 15,
		COL_ENOUGH if enough else COL_MISSING, {"bold": true}))
	return row


func _stat_row(label_text: String, before: String, after: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var name_label := UiKitRef.label(label_text, 16, UiKitRef.INK, {"serif": true})
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var changed := before != after
	row.add_child(UiKitRef.label("%s  →  %s" % [before, after], 17,
		COL_ENOUGH if changed else COL_INK_SOFT, {"bold": changed}))
	return row


func _feedback_row() -> void:
	var label := UiKitRef.label(_feedback_text, 16,
		COL_ENOUGH if _feedback_good else COL_MISSING,
		{"serif": true, "italic": true, "wrap": true})
	label.custom_minimum_size.y = 28
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_detail_box.add_child(label)


func _spacer(height: float, expand := false) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = height
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


# ---- Free brew (legacy cauldron behaviour) ----------------------------------

func _on_free_brew() -> void:
	if not free_brew_ready:
		return
	if not free_brew_requested.get_connections().is_empty():
		free_brew_requested.emit()
		return
	# Standalone default: mirrors main.gd's old E-brew (random potion).
	var inv := _inventory()
	var item_id := "hp_potion" if randf() < 0.5 else "mp_potion"
	inv[item_id] = int(inv.get(item_id, 0)) + 1
	_sync_to_game()
	free_brew_ready = false
	free_brew_seconds_left = 45
	_feedback_text = "Brewed a free %s! (%d carried)" % [
		_item_name(item_id), _owned(item_id)]
	_feedback_good = true
	refresh()
	_celebrate("+1 %s" % _item_name(item_id), Color(0.45, 0.95, 0.5))
	_play_sfx("res://assets/audio/sfx/loot_potion.ogg", 1.0, -10.0)


# ---- Juice ------------------------------------------------------------------

func _celebrate(text: String, color: Color) -> void:
	if _root == null:
		return
	var float_label := UiKitRef.label(text, 24, color,
		{"title": true, "weight": 700, "outline": 5,
			"align": HORIZONTAL_ALIGNMENT_CENTER})
	float_label.size = Vector2(420, 36)
	# Rise from just above the detail pane's action button area.
	float_label.position = Vector2(640, 470)
	_root.add_child(float_label)
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_parallel(true)
	tween.tween_property(float_label, "position:y", 392.0, 1.1) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(float_label, "modulate:a", 0.0, 1.1) \
		.set_delay(0.25)
	tween.chain().tween_callback(float_label.queue_free)

	var burst := CPUParticles2D.new()
	burst.position = Vector2(850, 500)
	burst.amount = 36
	burst.lifetime = 0.8
	burst.one_shot = true
	burst.explosiveness = 0.9
	burst.direction = Vector2(0, -1)
	burst.spread = 55.0
	burst.initial_velocity_min = 90.0
	burst.initial_velocity_max = 190.0
	burst.gravity = Vector2(0, 260)
	burst.scale_amount_min = 2.0
	burst.scale_amount_max = 3.5
	burst.color = color
	_root.add_child(burst)
	burst.emitting = true
	var cleanup := create_tween()
	cleanup.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	cleanup.tween_interval(1.2)
	cleanup.tween_callback(burst.queue_free)

	# Gentle panel pulse (offsets, since the panel is anchor-centred).
	var pulse := create_tween()
	pulse.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	pulse.tween_property(_panel, "offset_top", _panel.offset_top - 4.0, 0.09)
	pulse.tween_property(_panel, "offset_top", -PANEL_SIZE.y / 2.0, 0.16)


func _shake() -> void:
	if _panel == null:
		return
	var base := -PANEL_SIZE.x / 2.0
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	for dx in [10.0, -8.0, 5.0, -3.0, 0.0]:
		tween.tween_property(_panel, "offset_left", base + dx, 0.045)
	tween.tween_property(_panel, "offset_right", PANEL_SIZE.x / 2.0, 0.01)


func _play_sfx(path: String, pitch := 1.0, volume_db := -11.0,
		second := false) -> void:
	var player := _sfx2 if second else _sfx
	if player == null or not ResourceLoader.exists(path):
		return
	player.stream = load(path)
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.play()
