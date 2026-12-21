class_name BBShopScreen
extends Control
## Bladebound shop screen (swarm round 2, Lane 3) — wired-ready, NOT yet
## hooked into main.gd (parallel lanes; coordinator applies patch below).
##
## API
##   var shop := BBShopScreen.new()          # or preload this script
##   ui_layer.add_child(shop)                # CanvasLayer layer 9 in main
##   shop.open("general", self)              # vendor_id, game_ref, opts={}
##   shop.close()
##   shop.is_open                            # bool property
##   signals: opened(vendor_id), closed(vendor_id),
##            transaction(result: Dictionary), gold_changed(new_gold: int),
##            open_failed(vendor_id, msg)
##   result = {ok, action:"buy"|"sell", item_id, qty, total, gold, msg}
##
## game_ref contract (duck-typed, main.gd already satisfies it):
##   gold: int                  read before every transaction, written back
##   inventory: Dictionary      item_id -> count, mutated IN PLACE
##   hp_potions / mp_potions    optional; folded into inventory on open and
##                              written back after every transaction + close
##                              (main.gd pickup/brew/drink only touch these)
##   audio                      optional AudioDirector (play_ui/play_sfx);
##                              falls back to built-in one-shot players
##   time_of_day: float         optional; closed vendors open in a locked
##                              "closed for the night" state (opts can skip)
##   reputation: int            optional; economy discount (opts override)
## With game_ref == null the screen runs standalone on opts gold/inventory.
##
## opts: {stock_limits: {item_id: int},  # session stock; absent = infinite
##        reputation: int, respect_hours: bool = true,
##        start_tab: "buy"|"sell", gold: int, inventory: Dictionary,
##        close_grace_ms: int = 250}      # ignore Esc/E right after opening
##                                        # (the same E press that opened it)
##
## Controls: click / hover select · ↑↓ move · ←→ quantity · Enter confirm ·
##           Esc or E close. Cursor: VISIBLE while open, CAPTURED on close —
##           same convention as inventory (I) / skills (K) panels. The tree
##           is NOT paused (like I/K); movement lock is the coordinator's
##           _process gate in the patch below (map/lore pattern).
##
## =====================================================================
## COORDINATOR INTEGRATION PATCH for scripts/main.gd (anchors = main
## 5019d917 line numbers; apply in order, no other main.gd changes needed)
## =====================================================================
## 1) After line 20  `const UiKitRef = preload("res://scripts/ui_kit.gd")`:
##      const BBShopScreen = preload("res://scripts/shop_screen.gd")
## 2) After line 209 `var pause_screen: Control`:
##      var shop_screen: Control
##      const SHOP_HOUSE_VENDORS := {"General Store": "general",
##          "Blacksmith": "blacksmith", "Tavern": "inn"}
## 3) In _init_swarm_systems(), after `ui_layer.add_child(fps_widget)`
##    (line 294):
##      shop_screen = BBShopScreen.new()
##      ui_layer.add_child(shop_screen)
##      shop_screen.transaction.connect(func(_r): _update_hud())
##      shop_screen.closed.connect(func(_v): _refresh_panel_hud())
## 4) In _nearest_interact(), just before `return best` (line 1407) — shop
##    counters are the interior counters built at local (2.2, 1.15, 1.6)
##    for Tavern/Blacksmith/General Store (main.gd ~line 661):
##      for house in houses:
##          var vendor_id: String = SHOP_HOUSE_VENDORS.get(house.name, "")
##          if vendor_id == "":
##              continue
##          var counter_pos := _house_world(house, Vector3(2.2, 0, 1.6))
##          var d_shop: float = player.position.distance_to(counter_pos)
##          if d_shop < 3.2 and d_shop < best_dist:
##              best_dist = d_shop
##              var v := EconomyRef.vendor_def(vendor_id)
##              best = {"kind": "shop", "vendor_id": vendor_id,
##                  "prompt": "[E] Trade — %s" % v.name
##                      if EconomyRef.is_open(vendor_id, time_of_day)
##                      else "%s is closed for the night" % v.name}
##    Village stalls (wheatmere_market / pinehollow_trader /
##    millbrook_chandlery / alchemist / aurelion_boutique) have no counter
##    entity yet: add anchor Vector3s near each village centre
##    (VILLAGE_DATA, line 2025) to a SHOP_STALLS table and loop it the
##    same way — positions need an in-game visual check before shipping.
## 5) In _interact(), add a match arm after the "animal" arm (~line 1466):
##          "shop":
##              inventory_layer.visible = false
##              skills_layer.visible = false
##              shop_screen.open(target.vendor_id, self)
##              _refresh_panel_hud()
##    Gold/inventory sync is internal: shop writes `gold` back, mutates
##    `inventory` in place, and syncs hp_potions/mp_potions both ways.
##    _save_game already persists gold+inventory, so saves stay correct.
## 6) Input lock, mirroring lore/map: in _unhandled_input() insert before
##    the lore guard (line 5623):
##          if shop_screen and shop_screen.is_open:
##              return  # shop handles Esc/E/arrows/Enter itself
##    and add `and not (shop_screen and shop_screen.is_open)` to the
##    left-click guard (line 5592, `game_state == "playing" and not
##    map_open`) so shop clicks never recapture the mouse or attack.
##    Mouse contract (pause-menu bug reinforcement): open() sets
##    Input.mouse_mode = MOUSE_MODE_VISIBLE (free cursor, hover/click,
##    keyboard nav), close() recaptures MOUSE_MODE_CAPTURED. Camera
##    cannot spin while open: main.gd mouse-motion look already requires
##    MOUSE_MODE_CAPTURED (or RMB drag), and the guard above returns
##    before any of it runs.
## 7) Movement lock: line 4935 gate becomes
##      elif not dead and not map_open and not lore_open \
##              and not (shop_screen and shop_screen.is_open) \
##              and not (chat_input and chat_input.visible):
## 8) HUD: add `or (shop_screen and shop_screen.is_open)` to panels_open
##    in _refresh_panel_hud() (line 3755) and _update_crosshair()
##    (line 4867). In _toggle_inventory()/_toggle_skills() add
##    `if shop_screen and shop_screen.is_open: shop_screen.close()`
##    before toggling, so panels never stack.
## =====================================================================

signal opened(vendor_id: String)
signal closed(vendor_id: String)
signal transaction(result: Dictionary)
signal gold_changed(new_gold: int)
signal open_failed(vendor_id: String, msg: String)

const EconomyRef = preload("res://scripts/economy.gd")
const DepthRef = preload("res://scripts/economy_depth.gd")  # Lane S3
const UiKitRef = preload("res://scripts/ui_kit.gd")

## Ancient parchment theme: every surface below is built from UiKit
## calls (panel_style/button/label/gold_rule/corner_brackets) and these
## UiKit-sourced colours — no hardcoded StyleBoxFlat in this file, so
## the ui_kit rebuild (wood/bronze plaques, ribbon, wax seal) restyles
## the shop at integration without touching this logic.
const INK := UiKitRef.INK
const INK_DIM := Color(0.42, 0.32, 0.20)
const BRONZE := Color(0.45, 0.30, 0.12)
const FEEDBACK_GOOD := Color(0.16, 0.42, 0.16)
const FEEDBACK_BAD := Color(0.62, 0.16, 0.12)

const PANEL_SIZE := Vector2(1000, 620)
const ROW_HEIGHT := 46.0
const MAX_QTY := 99

var is_open := false
var vendor_id := ""
var tab := "buy"  # "buy" | "sell"

var _game: Object = null
var _gold := 0
var _inventory: Dictionary = {}
var _reputation := 0
var _stock: Dictionary = {}  # item_id -> remaining (only limited items)
var _respect_hours := true
var _closed_for_night := false
var _rows: Array = []  # enriched row dicts for current tab
var _selected_id := ""
var _qty := 1
var _opened_msec := 0
var _close_grace_ms := 250
var _last_hover_msec := 0
var _built := false

# UI nodes
var _title_label: Label
var _keeper_label: Label
var _gold_label: Label
var _gold_pill: PanelContainer
var _buy_tab_btn: Button
var _sell_tab_btn: Button
var _list_box: VBoxContainer
var _scroll: ScrollContainer
var _detail_name: Label
var _detail_sub: Label
var _detail_desc: Label
var _detail_stats: Label
var _qty_label: Label
var _total_label: Label
var _action_btn: Button
var _feedback_label: Label
var _row_buttons := {}  # item_id -> Button
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_idx := 0


func _init() -> void:
	# Anchors must be set in _init (UiKitRef.Screen pattern): setting them in
	# _ready keeps the zero-size rect and the panel hugs the top-left.
	set_anchors_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	_build()
	visible = false


# ------------------------------------------------------------------ API --

## Open the shop for vendor_id. Returns false (and emits open_failed) for
## an unknown vendor. A vendor outside its hours opens locked with a
## "closed" notice instead of trading.
func open(p_vendor_id: String, game_ref: Object = null,
		opts: Dictionary = {}) -> bool:
	if not _built:
		_build()
	var vendor := EconomyRef.vendor_def(p_vendor_id)
	if vendor.is_empty():
		open_failed.emit(p_vendor_id, "No such vendor.")
		return false
	vendor_id = p_vendor_id
	_game = game_ref
	var raw_stock: Variant = opts.get("stock_limits", {})
	_stock = raw_stock.duplicate() if raw_stock is Dictionary else {}
	_respect_hours = bool(opts.get("respect_hours", true))
	_close_grace_ms = int(opts.get("close_grace_ms", 250))
	tab = "sell" if str(opts.get("start_tab", "buy")) == "sell" else "buy"
	_sync_from_game(opts)
	_closed_for_night = _respect_hours and _game != null \
		and "time_of_day" in _game \
		and not EconomyRef.is_open(vendor_id, float(_game.get("time_of_day")))
	_title_label.text = str(vendor.name).to_upper()
	_keeper_label.text = "%s — “%s”" % [vendor.keeper, vendor.greeting]
	is_open = true
	visible = true
	_opened_msec = Time.get_ticks_msec()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()
	if _closed_for_night:
		_set_feedback("%s is closed for the night. Come back after dawn."
			% vendor.keeper, true)
	else:
		_set_feedback("", false)
	_play_ui("open")
	opened.emit(vendor_id)
	return true


func close() -> void:
	if not is_open:
		return
	_sync_to_game()
	is_open = false
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_play_ui("close")
	closed.emit(vendor_id)


func set_tab(p_tab: String) -> void:
	if p_tab == tab or p_tab not in ["buy", "sell"]:
		return
	tab = p_tab
	_qty = 1
	_play_ui("click")
	_refresh()


func select_item(item_id: String) -> void:
	for row in _rows:
		if row.item_id == item_id:
			_selected_id = item_id
			_qty = 1
			_refresh_rows()
			_refresh_detail()
			return


func set_quantity(qty: int) -> void:
	_qty = clampi(qty, 1, _qty_cap())
	_refresh_detail()


func quantity() -> int:
	return _qty


func selected_item() -> String:
	return _selected_id


func gold() -> int:
	return _gold


## Enriched rows for the current tab (test/inspection access):
## {item_id, name, desc, kind, rarity, unit_price, owned, stock_left
##  (-1 = unlimited), sold_out, tradeable}
func current_rows() -> Array:
	return _rows.duplicate(true)


## Execute the pending buy/sell. Always returns a result Dictionary and
## emits transaction(); failures leave gold/inventory untouched and show
## feedback (insufficient gold, sold out, unsellable, closed).
func confirm() -> Dictionary:
	var row := _selected_row()
	if row.is_empty():
		return _fail("Nothing selected.")
	if _closed_for_night:
		return _fail("Closed for the night — no trading until dawn.")
	_sync_from_game({})  # gold may have changed outside the shop
	var result: Dictionary
	if tab == "buy":
		if row.sold_out:
			return _fail("%s is sold out." % row.name)
		if int(row.unit_price) < 0:
			return _fail("%s is not for sale." % row.name)
		result = _dynamic_trade(row, _qty) if _econ_state() != null \
			else EconomyRef.buy(vendor_id, row.item_id, _qty, _gold,
				_inventory, _reputation)
	else:
		if int(row.unit_price) < 0:
			return _fail("%s cannot be sold." % row.name)
		result = _dynamic_trade(row, _qty) if _econ_state() != null \
			else EconomyRef.sell(vendor_id, row.item_id, _qty, _gold,
				_inventory)
	result["action"] = tab
	result["item_id"] = row.item_id
	result["qty"] = _qty
	result["total"] = int(result.get("spent", result.get("earned", 0)))
	if bool(result.ok):
		_gold = int(result.gold)
		if _stock.has(row.item_id):
			_stock[row.item_id] = maxi(0, int(_stock[row.item_id]) \
				+ (-_qty if tab == "buy" else _qty))
		_sync_to_game()
		_set_feedback(str(result.msg), false)
		_play_sfx("coins")
		gold_changed.emit(_gold)
	else:
		_set_feedback(str(result.msg), true)
		_flash_gold()
		_play_ui("error")
	result["gold"] = _gold
	transaction.emit(result)
	_qty = clampi(_qty, 1, _qty_cap())
	_refresh()
	return result


## Lane S3: shared economy state from the game, or null = static prices
## (standalone/tests keep the exact pre-S3 behaviour).
func _econ_state() -> Variant:
	if _game != null and "economy_state" in _game:
		var st = _game.get("economy_state")
		if st is Dictionary:
			return DepthRef.ensure_state(st)
	return null


## Buy/sell at the live supply/demand price shown in the row, then let
## the market react. Same result shape as EconomyRef.buy/sell.
func _dynamic_trade(row: Dictionary, qty: int) -> Dictionary:
	var state: Dictionary = _econ_state()
	var item_id := str(row.item_id)
	var unit := int(row.unit_price)
	var row_name := str(row.name)
	if unit < 0:  # quest/unsellable: never mint or burn gold at -1/unit
		return {"ok": false, "gold": _gold,
			"msg": "%s cannot be traded." % row_name}
	if tab == "buy":
		var total := unit * qty
		if _gold < total:
			return {"ok": false, "gold": _gold,
				"msg": "Not enough gold: need %d, have %d." % [total, _gold]}
		_inventory[item_id] = int(_inventory.get(item_id, 0)) + qty
		DepthRef.record_trade(state, vendor_id, item_id, qty, "buy")
		return {"ok": true, "gold": _gold - total, "spent": total,
			"msg": "Bought %s x%d for %d gold (%s)." % [name, qty, total,
				DepthRef.trend_label(state, vendor_id, item_id)]}
	qty = clampi(qty, 1, maxi(1, int(_inventory.get(item_id, 0))))
	if int(_inventory.get(item_id, 0)) <= 0:
		return {"ok": false, "gold": _gold, "msg": "You do not carry any."}
	var earned := unit * qty
	_inventory[item_id] = int(_inventory[item_id]) - qty
	if int(_inventory[item_id]) <= 0:
		_inventory.erase(item_id)
	DepthRef.record_trade(state, vendor_id, item_id, qty, "sell")
	return {"ok": true, "gold": _gold + earned, "earned": earned,
		"msg": "Sold %s x%d for %d gold (%s)." % [name, qty, earned,
			DepthRef.trend_label(state, vendor_id, item_id)]}


## Rarity is presentation-only (economy.gd has no rarity field): derived
## deterministically from kind + price so colours stay stable.
static func rarity_for(item_id: String) -> String:
	var item := EconomyRef.item_def(item_id)
	if item.is_empty():
		return "common"
	match str(item.kind):
		"quest":
			return "quest"
		"rune":
			return "legendary" if int(item.buy) >= 250 else "epic"
		"tool":
			return "rare"
		"consumable":
			if int(item.buy) >= 90:
				return "rare"
			return "uncommon" if int(item.buy) >= 40 else "common"
		"material":
			if item_id == "gem_sky":
				return "legendary"
			if int(item.sell) >= 18:
				return "uncommon"
			return "common"
		"food":
			return "uncommon" if int(item.sell) >= 20 else "common"
	return "common"


static func kind_glyph(kind: String) -> String:
	match kind:
		"consumable":
			return "✚"
		"food":
			return "●"
		"material":
			return "◆"
		"rune":
			return "◈"
		"tool":
			return "▲"
		"quest":
			return "★"
	return "◆"


# ------------------------------------------------------------- syncing --

func _sync_from_game(opts: Dictionary) -> void:
	if _game == null:
		if opts.has("gold"):
			_gold = int(opts.gold)
		if opts.has("inventory"):
			_inventory = opts.inventory
		_reputation = int(opts.get("reputation", _reputation))
		return
	if "gold" in _game:
		_gold = int(_game.get("gold"))
	if "inventory" in _game and _game.get("inventory") is Dictionary:
		_inventory = _game.get("inventory")
	elif opts.has("inventory"):
		_inventory = opts.inventory
	# Potions: main.gd pickup/brew/drink only touch hp_potions/mp_potions,
	# so fold them in as the authoritative counts on every sync-in.
	if "hp_potions" in _game:
		_inventory["hp_potion"] = int(_game.get("hp_potions"))
	if "mp_potions" in _game:
		_inventory["mp_potion"] = int(_game.get("mp_potions"))
	if opts.has("reputation"):
		_reputation = int(opts.reputation)
	elif "reputation" in _game:
		_reputation = int(_game.get("reputation"))
	else:
		_reputation = 0


func _sync_to_game() -> void:
	if _game == null:
		return
	if "gold" in _game:
		_game.set("gold", _gold)
	if "inventory" in _game:
		_game.set("inventory", _inventory)
	if "hp_potions" in _game:
		_game.set("hp_potions", int(_inventory.get("hp_potion", 0)))
	if "mp_potions" in _game:
		_game.set("mp_potions", int(_inventory.get("mp_potion", 0)))


# -------------------------------------------------------------- input ---

func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	var key_event := event as InputEventKey
	if key_event != null and key_event.pressed and not key_event.echo:
		match key_event.keycode:
			KEY_ESCAPE, KEY_E:
				if Time.get_ticks_msec() - _opened_msec >= _close_grace_ms:
					close()
					get_viewport().set_input_as_handled()
			KEY_UP, KEY_W:
				_move_selection(-1)
				get_viewport().set_input_as_handled()
			KEY_DOWN, KEY_S:
				_move_selection(1)
				get_viewport().set_input_as_handled()
			KEY_LEFT, KEY_A:
				set_quantity(_qty - 1)
				get_viewport().set_input_as_handled()
			KEY_RIGHT, KEY_D:
				set_quantity(_qty + 1)
				get_viewport().set_input_as_handled()
			KEY_ENTER, KEY_KP_ENTER:
				confirm()
				get_viewport().set_input_as_handled()


func _move_selection(step: int) -> void:
	if _rows.is_empty():
		return
	var idx := 0
	for i in _rows.size():
		if _rows[i].item_id == _selected_id:
			idx = i
			break
	idx = clampi(idx + step, 0, _rows.size() - 1)
	select_item(str(_rows[idx].item_id))
	var btn: Button = _row_buttons.get(_selected_id)
	if btn:
		_scroll.ensure_control_visible(btn)


# ------------------------------------------------------------ refresh ---

func _refresh() -> void:
	_rebuild_rows()
	_refresh_tabs()
	_refresh_rows()
	_refresh_detail()
	_refresh_gold()


func _rebuild_rows() -> void:
	_rows.clear()
	var state = _econ_state()
	if tab == "buy":
		for r in EconomyRef.shop_rows(vendor_id, _inventory, _reputation):
			var price := int(r.price)
			if state != null:
				price = DepthRef.dynamic_buy_price(state, vendor_id,
					str(r.item_id), _reputation)
			_rows.append(_enrich(str(r.item_id), price))
	else:
		var ids: Array = []
		for item_id in _inventory:
			if int(_inventory[item_id]) > 0 \
					and not EconomyRef.item_def(str(item_id)).is_empty():
				ids.append(str(item_id))
		ids.sort_custom(func(a: String, b: String) -> bool:
			var pa := EconomyRef.sell_price(vendor_id, a)
			var pb := EconomyRef.sell_price(vendor_id, b)
			if (pa < 0) != (pb < 0):
				return pb < 0  # sellable first
			return str(EconomyRef.item_def(a).name) \
				< str(EconomyRef.item_def(b).name))
		for item_id in ids:
			var sell_unit := EconomyRef.sell_price(vendor_id, item_id)
			if state != null:
				sell_unit = DepthRef.dynamic_sell_price(state,
					vendor_id, item_id)
			_rows.append(_enrich(item_id, sell_unit))
	if _selected_id == "" or _selected_row().is_empty():
		_selected_id = str(_rows[0].item_id) if not _rows.is_empty() else ""
		_qty = 1


func _enrich(item_id: String, unit_price: int) -> Dictionary:
	var item := EconomyRef.item_def(item_id)
	var stock_left := int(_stock[item_id]) if _stock.has(item_id) else -1
	return {
		"item_id": item_id,
		"name": str(item.get("name", item_id)),
		"desc": str(item.get("desc", "")),
		"kind": str(item.get("kind", "")),
		"rarity": rarity_for(item_id),
		"unit_price": unit_price,
		"owned": int(_inventory.get(item_id, 0)),
		"stock_left": stock_left,
		"sold_out": tab == "buy" and stock_left == 0,
		"tradeable": unit_price >= 0 and not (tab == "buy" and stock_left == 0),
		"trend": DepthRef.trend_label(_econ_state(), vendor_id, item_id)
			if _econ_state() != null else "",
		"market_mult": DepthRef.price_mult(_econ_state(), vendor_id, item_id)
			if _econ_state() != null else 1.0,
	}


func _selected_row() -> Dictionary:
	for row in _rows:
		if row.item_id == _selected_id:
			return row
	return {}


func _qty_cap() -> int:
	var row := _selected_row()
	if row.is_empty():
		return 1
	if tab == "sell":
		return maxi(1, mini(MAX_QTY, int(row.owned)))
	var cap := MAX_QTY
	if int(row.stock_left) >= 0:
		cap = mini(cap, maxi(1, int(row.stock_left)))
	return cap


func _refresh_tabs() -> void:
	_style_tab(_buy_tab_btn, tab == "buy")
	_style_tab(_sell_tab_btn, tab == "sell")


func _style_tab(btn: Button, active: bool) -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(state,
			UiKitRef.button_style("pressed" if active and state == "normal"
				else state, active))
	btn.add_theme_color_override("font_color",
		UiKitRef.GOLD_BRIGHT if active else UiKitRef.TEXT)


func _refresh_rows() -> void:
	for child in _list_box.get_children():
		child.queue_free()
	_row_buttons.clear()
	if _rows.is_empty():
		var empty := UiKitRef.label(
			"Your pack holds nothing this keeper will buy."
			if tab == "sell" else "Nothing in stock.",
			16, INK_DIM, {"serif": true, "italic": true, "wrap": true})
		empty.custom_minimum_size = Vector2(500, 60)
		_list_box.add_child(empty)
		return
	for row in _rows:
		_list_box.add_child(_make_row(row))


func _make_row(row: Dictionary) -> Button:
	var rc: Color = UiKitRef.rarity_color(row.rarity)
	var btn := UiKitRef.button("", Vector2(520, ROW_HEIGHT), false, 16)
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.disabled = _closed_for_night
	var selected: bool = row.item_id == _selected_id
	for state in ["normal", "hover", "pressed"]:
		var s := UiKitRef.button_style(
			"pressed" if selected and state == "normal" else state, selected)
		s.border_color = rc if selected or state != "normal" else UiKitRef.GOLD_DIM
		s.set_border_width_all(2 if selected else 1)
		s.content_margin_left = 12.0
		s.content_margin_right = 12.0
		btn.add_theme_stylebox_override(state, s)
	btn.tooltip_text = UiKitRef.tooltip_text({
		"name": row.name, "rarity": row.rarity,
		"type": str(row.kind).capitalize(),
		"stats": [str(row.desc)],
		"value": str(int(row.unit_price)) if int(row.unit_price) >= 0 else "—",
		"count": int(row.owned)})
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12
	h.offset_right = -12
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(h)
	var dim: bool = _closed_for_night or bool(row.sold_out) \
		or int(row.unit_price) < 0
	var name_label := UiKitRef.label("%s  %s" % [kind_glyph(str(row.kind)),
		row.name], 17, Color(rc, 0.45) if dim else rc, {"bold": true})
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(name_label)
	var owned_label := UiKitRef.label("owned ×%d" % int(row.owned), 14,
		UiKitRef.TEXT_DIM)
	owned_label.custom_minimum_size.x = 84
	owned_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	owned_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(owned_label)
	var price_text: String
	var price_color := UiKitRef.GOLD_BRIGHT
	if row.sold_out:
		price_text = "SOLD OUT"
		price_color = UiKitRef.DANGER
	elif int(row.unit_price) < 0:
		price_text = "Not for sale" if tab == "buy" else "Not sellable"
		price_color = UiKitRef.TEXT_DIM
	else:
		price_text = "%d g" % int(row.unit_price)
		if tab == "buy" and int(row.unit_price) > _gold:
			price_color = UiKitRef.DANGER
	var price_label := UiKitRef.label(price_text, 16, price_color, {"bold": true})
	price_label.custom_minimum_size.x = 96
	price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(price_label)
	var item_id := str(row.item_id)
	btn.pressed.connect(func() -> void:
		select_item(item_id)
		_play_ui("click"))
	btn.mouse_entered.connect(func() -> void:
		if _selected_id != item_id:
			select_item(item_id)
			var now := Time.get_ticks_msec()
			if now - _last_hover_msec > 90:
				_last_hover_msec = now
				_play_ui("hover"))
	_row_buttons[item_id] = btn
	return btn


func _refresh_detail() -> void:
	var row := _selected_row()
	_qty = clampi(_qty, 1, _qty_cap())
	_qty_label.text = "× %d" % _qty
	if row.is_empty():
		_detail_name.text = "—"
		_detail_sub.text = ""
		_detail_desc.text = "Select an item to see its story and price."
		_detail_stats.text = ""
		_total_label.text = ""
		_action_btn.text = "BUY" if tab == "buy" else "SELL"
		_action_btn.disabled = true
		return
	var rc: Color = UiKitRef.rarity_color(row.rarity)
	_detail_name.text = str(row.name)
	# Rarity hues are tuned for dark panels; deepen for parchment.
	_detail_name.add_theme_color_override("font_color",
		rc.darkened(0.38))
	_detail_sub.text = "%s · %s" % [UiKitRef.rarity_name(row.rarity),
		str(row.kind).capitalize()]
	_detail_desc.text = str(row.desc)
	var lines: Array[String] = []
	if int(row.unit_price) >= 0:
		lines.append("%s price:  %d gold" % [
			"Buy" if tab == "buy" else "Sell", int(row.unit_price)])
	else:
		lines.append("Not for sale here." if tab == "buy"
			else "This keeper will not buy it.")
	if str(row.get("trend", "")) != "":
		lines.append("Market:  %s (x%.2f vs base price)" % [
			str(row.trend), float(row.market_mult)])
	lines.append("You carry:  ×%d" % int(row.owned))
	if tab == "buy":
		lines.append("In stock:  %s" % ("sold out" if row.sold_out
			else str(int(row.stock_left)) if int(row.stock_left) >= 0
			else "plenty"))
	_detail_stats.text = "\n".join(lines)
	var total := maxi(0, int(row.unit_price)) * _qty
	if tab == "buy":
		var after := _gold - total
		_total_label.text = "Total: %d gold   ·   after: %d" % [total, after]
		_total_label.add_theme_color_override("font_color",
			FEEDBACK_BAD if after < 0 else BRONZE)
	else:
		_total_label.text = "Total: +%d gold   ·   after: %d" % [total,
			_gold + total]
		_total_label.add_theme_color_override("font_color", FEEDBACK_GOOD)
	_action_btn.text = "%s ×%d" % ["BUY" if tab == "buy" else "SELL", _qty]
	# Sold-out / not-for-sale / closed disable the button; insufficient
	# gold deliberately does NOT, so clicking explains itself.
	_action_btn.disabled = _closed_for_night or row.sold_out \
		or int(row.unit_price) < 0
	if row.sold_out:
		_action_btn.text = "SOLD OUT"
	_refresh_gold()


func _refresh_gold() -> void:
	if _gold_label:
		_gold_label.text = "◉  %d gold" % _gold


func _set_feedback(msg: String, is_error: bool) -> void:
	_feedback_label.text = msg
	_feedback_label.add_theme_color_override("font_color",
		FEEDBACK_BAD if is_error else FEEDBACK_GOOD)


func _flash_gold() -> void:
	_gold_label.add_theme_color_override("font_color", UiKitRef.DANGER)
	var tween := create_tween()
	tween.tween_interval(0.45)
	tween.tween_callback(func() -> void:
		if is_instance_valid(_gold_label):
			_gold_label.add_theme_color_override("font_color",
				UiKitRef.GOLD_BRIGHT))


func _fail(msg: String) -> Dictionary:
	_set_feedback(msg, true)
	_flash_gold()
	_play_ui("error")
	var result := {"ok": false, "action": tab, "item_id": _selected_id,
		"qty": _qty, "total": 0, "gold": _gold, "msg": msg}
	transaction.emit(result)
	return result


func _max_qty() -> void:
	var row := _selected_row()
	if row.is_empty():
		return
	if tab == "sell":
		set_quantity(_qty_cap())
		return
	var unit := int(row.unit_price)
	if unit <= 0:
		return
	var affordable := int(_gold / float(unit))
	if affordable < 1:
		set_quantity(1)
		_set_feedback("Not enough gold: need %d, have %d." % [unit, _gold],
			true)
		_flash_gold()
		_play_ui("error")
		return
	set_quantity(mini(affordable, _qty_cap()))


# -------------------------------------------------------------- audio ---

func _play_ui(kind: String) -> void:
	var audio: Object = _game.get("audio") if _game != null \
		and "audio" in _game else null
	if audio != null and audio.has_method("play_ui"):
		audio.call("play_ui", kind)
		return
	_play_fallback("res://assets/audio/sfx/ui_%s.ogg" % kind)


func _play_sfx(sound_name: String) -> void:
	var audio: Object = _game.get("audio") if _game != null \
		and "audio" in _game else null
	if audio != null and audio.has_method("play_sfx"):
		audio.call("play_sfx", sound_name)
		return
	if sound_name == "coins":
		_play_fallback("res://assets/audio/handle_coins.ogg")


func _play_fallback(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	if _sfx_players.is_empty():
		for i in 4:
			var p := AudioStreamPlayer.new()
			p.volume_db = -14.0
			add_child(p)
			_sfx_players.append(p)
	var player := _sfx_players[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_players.size()
	player.stream = load(path) as AudioStream
	player.play()


# --------------------------------------------------------------- build --

func _build() -> void:
	if _built:
		return
	_built = true
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.07, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = PANEL_SIZE
	var style := UiKitRef.panel_style(true, true)  # parchment sheet
	# Margins clear the corner-bracket ornament (arm 20, inset 3).
	style.content_margin_left = 46.0
	style.content_margin_right = 46.0
	style.content_margin_top = 40.0
	style.content_margin_bottom = 36.0
	panel.add_theme_stylebox_override("panel", style)
	centre.add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	panel.add_child(root)

	# Header: vendor title + keeper greeting | gold pill | close.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	root.add_child(header)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	header.add_child(title_box)
	_title_label = UiKitRef.label("SHOP", 27, BRONZE,
		{"title": true, "weight": 700, "spacing": 1.5})
	_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_box.add_child(_title_label)
	_keeper_label = UiKitRef.label("", 15, INK_DIM,
		{"serif": true, "italic": true, "wrap": true})
	_keeper_label.max_lines_visible = 2
	title_box.add_child(_keeper_label)
	_gold_pill = PanelContainer.new()
	_gold_pill.add_theme_stylebox_override("panel",
		UiKitRef.panel_style(false, false, 0.92))
	_gold_pill.custom_minimum_size = Vector2(168, 46)
	_gold_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_gold_label = UiKitRef.label("◉  0 gold", 19, UiKitRef.GOLD_BRIGHT,
		{"bold": true, "align": HORIZONTAL_ALIGNMENT_CENTER})
	_gold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gold_pill.add_child(_gold_label)
	header.add_child(_gold_pill)
	var close_btn := UiKitRef.button("✕", Vector2(46, 46), false, 18)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.tooltip_text = "Close  [Esc]"
	close_btn.pressed.connect(close)
	header.add_child(close_btn)

	root.add_child(UiKitRef.gold_rule())

	# Tabs + hint.
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	root.add_child(tabs)
	_buy_tab_btn = UiKitRef.button("BUY", Vector2(150, 42), true, 17)
	_buy_tab_btn.focus_mode = Control.FOCUS_NONE
	_buy_tab_btn.pressed.connect(func() -> void: set_tab("buy"))
	tabs.add_child(_buy_tab_btn)
	_sell_tab_btn = UiKitRef.button("SELL", Vector2(150, 42), false, 17)
	_sell_tab_btn.focus_mode = Control.FOCUS_NONE
	_sell_tab_btn.pressed.connect(func() -> void: set_tab("sell"))
	tabs.add_child(_sell_tab_btn)
	var tab_hint := UiKitRef.label("Hover or ↑↓ to inspect · Enter to trade",
		14, INK_DIM, {"serif": true, "italic": true})
	tab_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tab_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tabs.add_child(tab_hint)

	# Body: stock list | detail pane.
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(548, 0)
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_scroll)
	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 6)
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list_box)

	var detail := PanelContainer.new()
	detail.custom_minimum_size = Vector2(348, 0)
	var dstyle := UiKitRef.panel_style(false, true, 0.92)
	dstyle.content_margin_left = 38.0
	dstyle.content_margin_right = 38.0
	dstyle.content_margin_top = 34.0
	dstyle.content_margin_bottom = 30.0
	detail.add_theme_stylebox_override("panel", dstyle)
	body.add_child(detail)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 7)
	detail.add_child(dv)
	_detail_name = UiKitRef.label("—", 22, INK,
		{"title": true, "weight": 700, "wrap": true})
	dv.add_child(_detail_name)
	_detail_sub = UiKitRef.label("", 14, INK_DIM, {"bold": true})
	dv.add_child(_detail_sub)
	dv.add_child(UiKitRef.gold_rule())
	_detail_desc = UiKitRef.label("", 16, INK,
		{"serif": true, "italic": true, "wrap": true})
	_detail_desc.custom_minimum_size.y = 66
	dv.add_child(_detail_desc)
	_detail_stats = UiKitRef.label("", 16, INK)
	_detail_stats.custom_minimum_size.y = 74
	dv.add_child(_detail_stats)

	var qty_row := HBoxContainer.new()
	qty_row.add_theme_constant_override("separation", 8)
	dv.add_child(qty_row)
	var qty_caption := UiKitRef.label("Quantity", 15, INK_DIM,
		{"bold": true})
	qty_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	qty_row.add_child(qty_caption)
	var minus := UiKitRef.button("−", Vector2(44, 42), false, 20)
	minus.focus_mode = Control.FOCUS_NONE
	minus.pressed.connect(func() -> void: set_quantity(_qty - 1))
	qty_row.add_child(minus)
	_qty_label = UiKitRef.label("× 1", 19, BRONZE,
		{"bold": true, "align": HORIZONTAL_ALIGNMENT_CENTER})
	_qty_label.custom_minimum_size.x = 62
	_qty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	qty_row.add_child(_qty_label)
	var plus := UiKitRef.button("+", Vector2(44, 42), false, 20)
	plus.focus_mode = Control.FOCUS_NONE
	plus.pressed.connect(func() -> void: set_quantity(_qty + 1))
	qty_row.add_child(plus)
	var max_btn := UiKitRef.button("Max", Vector2(66, 42), false, 15)
	max_btn.focus_mode = Control.FOCUS_NONE
	max_btn.pressed.connect(_max_qty)
	qty_row.add_child(max_btn)

	_total_label = UiKitRef.label("", 16, BRONZE, {"bold": true})
	dv.add_child(_total_label)
	_action_btn = UiKitRef.button("BUY", Vector2(0, 50), true, 19)
	_action_btn.focus_mode = Control.FOCUS_NONE
	_action_btn.pressed.connect(func() -> void: confirm())
	dv.add_child(_action_btn)
	_feedback_label = UiKitRef.label("", 15, FEEDBACK_GOOD, {"wrap": true})
	_feedback_label.custom_minimum_size.y = 42
	_feedback_label.max_lines_visible = 2
	dv.add_child(_feedback_label)

	var footer := UiKitRef.label(
		"[Esc] / [E] Close   ·   ↑↓ Select   ·   ←→ Quantity   ·   [Enter] Confirm trade",
		14, INK_DIM, {"align": HORIZONTAL_ALIGNMENT_CENTER})
	root.add_child(footer)

	panel.add_child(UiKitRef.corner_brackets(BRONZE))
