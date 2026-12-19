class_name BBSocialScreens
extends RefCounted
## Bladebound guild + friends (night round 2, Lane R3) — original data
## and panel builders. No copied names/text from any other game: the
## guilds are Floor 1 institutions and the friends are the named NPC
## climbers who already wander Emberfall (main.gd _spawn_adventurers),
## so the panels describe people who actually exist in the world.
##
## State: one guild at a time (rank grows with donated gold), a friends
## list seeded with those climbers, pending requests you can accept or
## decline. Perks are returned as data for main.gd to apply/chat; this
## file never touches gold directly (passed in, new balance returned).
##
## Builders: make_guild_panel(ctx, callbacks), make_friends_panel(...)
## ctx: {gold, level, player_name, feedback}
## callbacks: close() · join_guild(id) · leave_guild() · donate(id)
##   add_friend(name) · remove_friend(name) · accept_request(name)
##   decline_request(name) · message_friend(name)
## Panels are snapshots (ALWAYS, Esc closes); main rebuilds after actions.

const UiKitRef = preload("res://scripts/ui_kit.gd")

## perk_xp: rested-style XP bonus fraction at full rank scaling (see
## guild_perks). min_level gates joining, not viewing.
const GUILDS: Dictionary = {
	"ember_watch": {"name": "The Ember Watch", "tag": "EMBR",
		"leader": "SirLootalot", "hall": "Emberfall Town",
		"min_level": 1, "members": 24, "perk_xp": 0.03,
		"motto": "We watch the plaza so new climbers can sleep.",
		"desc": "Town guard and first-response swords. Patrols, "
			+ "escorts, and a warm hall by the gate."},
	"thornbound": {"name": "Thornbound Circle", "tag": "THRN",
		"leader": "MiraThorn", "hall": "Pinehollow",
		"min_level": 3, "members": 17, "perk_xp": 0.04,
		"motto": "The forest provides. We merely invoice — kindly.",
		"desc": "Hunters, herbalists and tree-shield wardens who keep "
			+ "Pinehollow's paths clear of wolves and worse."},
	"golden_mere": {"name": "Golden Mere Cooperative", "tag": "MERE",
		"leader": "TankBhai", "hall": "Wheatmere",
		"min_level": 2, "members": 31, "perk_xp": 0.03,
		"motto": "Full bellies climb higher.",
		"desc": "Farmers, millers and the climbers who guard the "
			+ "harvest caravans between villages."},
	"sky_river": {"name": "Sky-River Ferrymen", "tag": "RIVR",
		"leader": "FenwickFox", "hall": "Millbrook",
		"min_level": 4, "members": 14, "perk_xp": 0.05,
		"motto": "Every river on this floor flows uphill to us.",
		"desc": "Bridge wardens and boat hands. If it floats, falls, "
			+ "or floods, the Ferrymen are already there."},
	"gilded_throne": {"name": "Order of the Gilded Throne", "tag": "GILD",
		"leader": "HealzPls", "hall": "Aurelion",
		"min_level": 8, "members": 9, "perk_xp": 0.07,
		"motto": "The throne is empty. The duty is not.",
		"desc": "Palace knights and healers sworn to Aurelion until "
			+ "the Queen's successor climbs down to claim it."},
	"shadow_fox": {"name": "Shadow Foxes", "tag": "FOX",
		"leader": "ShadowFox", "hall": "No fixed hall",
		"min_level": 5, "members": 11, "perk_xp": 0.05,
		"motto": "You saw us. That was the point. Probably.",
		"desc": "Scouts and lockpicks who map the wilds beyond the "
			+ "town island and sell the maps back to everyone else."},
}

## The named climbers of Floor 1 (mirrors main.gd adventurer specs).
const CLIMBERS: Dictionary = {
	"FenwickFox": {"level": 12, "role": "Rogue", "where": "Emberfall plaza",
		"note": "Knows every shortcut off the town island."},
	"MiraThorn": {"level": 14, "role": "Rogue", "where": "Emberfall west gate",
		"note": "Thornbound leader. Owes nobody anything."},
	"TankBhai": {"level": 10, "role": "Barbarian", "where": "Emberfall market",
		"note": "Will tank anything. Charges in snacks."},
	"HealzPls": {"level": 11, "role": "Mage", "where": "Emberfall inn steps",
		"note": "Healer. Tips in potions appreciated."},
	"ShadowFox": {"level": 9, "role": "Rogue", "where": "East wilds road",
		"note": "Appears when loot drops. Vanishes after."},
	"SirLootalot": {"level": 13, "role": "Knight", "where": "Emberfall north road",
		"note": "Ember Watch captain. Loot goblin, but honourable."},
}

## Rank ladder by total donated gold.
const RANKS: Array = [
	{"name": "Initiate", "donated": 0},
	{"name": "Member", "donated": 100},
	{"name": "Veteran", "donated": 400},
	{"name": "Officer", "donated": 1000},
	{"name": "Champion", "donated": 2500},
]

var guild_id := ""
var donated_total := 0
var friends: Array = []  # climber names
var requests: Array = []  # pending incoming friend requests (names)
var blocked: Array = []


func _init() -> void:
	# Two starting friends + one pending request, so the panel is alive
	# on first open; everything after that is the player's choice.
	friends = ["TankBhai", "HealzPls"]
	requests = ["FenwickFox"]


static func guild_def(gid: String) -> Dictionary:
	return GUILDS.get(gid, {})


static func climber_def(climber_name: String) -> Dictionary:
	return CLIMBERS.get(climber_name, {})


func rank_name() -> String:
	var current := "Initiate"
	for rank in RANKS:
		if donated_total >= int(rank.donated):
			current = str(rank.name)
	return current


func rank_index() -> int:
	var idx := 0
	for i in RANKS.size():
		if donated_total >= int(RANKS[i].donated):
			idx = i
	return idx


## Perks scale with rank: Initiate gets half the guild XP perk,
## Champion the full amount. Returned as data; main applies/chats it.
func guild_perks() -> Dictionary:
	if guild_id == "" or not GUILDS.has(guild_id):
		return {"xp_mult": 1.0, "rank": "", "guild": ""}
	var frac := 0.5 + 0.125 * float(rank_index())
	return {
		"xp_mult": 1.0 + float(GUILDS[guild_id].perk_xp) * frac,
		"rank": rank_name(), "guild": str(GUILDS[guild_id].name),
		"tag": str(GUILDS[guild_id].tag),
	}


func guild_rows(level: int) -> Array:
	var out: Array = []
	for gid in GUILDS:
		var d: Dictionary = GUILDS[gid]
		out.append({
			"guild_id": gid, "name": d.name, "tag": d.tag,
			"leader": d.leader, "hall": d.hall, "motto": d.motto,
			"desc": d.desc, "members": int(d.members),
			"min_level": int(d.min_level),
			"perk_xp": float(d.perk_xp),
			"joined": guild_id == gid,
			"can_join": guild_id != gid and level >= int(d.min_level),
		})
	return out


func join_guild(gid: String, level: int) -> Dictionary:
	var d := guild_def(gid)
	if d.is_empty():
		return {"ok": false, "msg": "No such guild."}
	if guild_id == gid:
		return {"ok": false, "msg": "You are already in %s." % d.name}
	if level < int(d.min_level):
		return {"ok": false,
			"msg": "%s recruits from Level %d." % [d.name, int(d.min_level)]}
	var leaving := ""
	if guild_id != "":
		leaving = " Left %s." % guild_def(guild_id).name
	guild_id = gid
	donated_total = 0
	return {"ok": true,
		"msg": "Joined %s [%s] as Initiate.%s" % [d.name, d.tag, leaving]}


func leave_guild() -> Dictionary:
	if guild_id == "":
		return {"ok": false, "msg": "You are not in a guild."}
	var name := str(guild_def(guild_id).name)
	guild_id = ""
	donated_total = 0
	return {"ok": true, "msg": "Left %s. The hall door stays open." % name}


## Donate gold to the guild hall; rank (and perk) grows with the total.
func donate(gold: int, amount: int = 50) -> Dictionary:
	if guild_id == "":
		return {"ok": false, "gold": gold, "msg": "Join a guild first."}
	amount = maxi(1, amount)
	if gold < amount:
		return {"ok": false, "gold": gold,
			"msg": "Not enough gold to donate %d." % amount}
	var before := rank_name()
	donated_total += amount
	var after := rank_name()
	var msg := "Donated %d gold to %s (%d total)." \
		% [amount, guild_def(guild_id).name, donated_total]
	if after != before:
		msg += " Promoted to %s!" % after
	return {"ok": true, "gold": gold - amount, "msg": msg,
		"rank": after, "promoted": after != before}


func friend_rows() -> Array:
	var out: Array = []
	for climber_name in CLIMBERS:
		var d: Dictionary = CLIMBERS[climber_name]
		out.append({
			"name": climber_name, "level": int(d.level), "role": d.role,
			"where": d.where, "note": d.note,
			"friend": climber_name in friends,
			"requested": climber_name in requests,
			"blocked": climber_name in blocked,
		})
	return out


func add_friend(climber_name: String) -> Dictionary:
	if not CLIMBERS.has(climber_name):
		return {"ok": false, "msg": "No climber by that name on Floor 1."}
	if climber_name in friends:
		return {"ok": false, "msg": "%s is already your friend."
			% climber_name}
	if climber_name in blocked:
		return {"ok": false, "msg": "%s is blocked." % climber_name}
	requests.erase(climber_name)
	friends.append(climber_name)
	return {"ok": true, "msg": "%s added to friends. Find them at %s."
		% [climber_name, CLIMBERS[climber_name].where]}


func remove_friend(climber_name: String) -> Dictionary:
	if climber_name not in friends:
		return {"ok": false, "msg": "%s is not on your friends list."
			% climber_name}
	friends.erase(climber_name)
	return {"ok": true, "msg": "Removed %s from friends." % climber_name}


func accept_request(climber_name: String) -> Dictionary:
	if climber_name not in requests:
		return {"ok": false, "msg": "No pending request from %s."
			% climber_name}
	return add_friend(climber_name)


func decline_request(climber_name: String) -> Dictionary:
	if climber_name not in requests:
		return {"ok": false, "msg": "No pending request from %s."
			% climber_name}
	requests.erase(climber_name)
	return {"ok": true, "msg": "Declined %s's friend request."
		% climber_name}


func block_climber(climber_name: String) -> Dictionary:
	if not CLIMBERS.has(climber_name):
		return {"ok": false, "msg": "No climber by that name on Floor 1."}
	friends.erase(climber_name)
	requests.erase(climber_name)
	if climber_name not in blocked:
		blocked.append(climber_name)
	return {"ok": true, "msg": "Blocked %s." % climber_name}


func to_dict() -> Dictionary:
	return {"guild_id": guild_id, "donated_total": donated_total,
		"friends": friends.duplicate(), "requests": requests.duplicate(),
		"blocked": blocked.duplicate()}


func from_dict(data: Dictionary) -> Dictionary:
	guild_id = str(data.get("guild_id", ""))
	if not GUILDS.has(guild_id):
		guild_id = ""
	donated_total = maxi(0, int(data.get("donated_total", 0))) \
		if guild_id != "" else 0
	friends = _clean_names(data.get("friends", []))
	blocked = _clean_names(data.get("blocked", []))
	requests = []
	for climber_name in _clean_names(data.get("requests", [])):
		if climber_name not in friends and climber_name not in blocked:
			requests.append(climber_name)
	return {"ok": true, "msg": "Social loaded (%d friend(s))."
		% friends.size()}


func _clean_names(raw: Variant) -> Array:
	var out: Array = []
	if raw is Array:
		for entry in raw:
			var climber_name := str(entry)
			if CLIMBERS.has(climber_name) and climber_name not in out:
				out.append(climber_name)
	return out


# ---- Panel builders ----------------------------------------------------

class SocialPanel:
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


func _cb(callbacks: Dictionary, id: String) -> Callable:
	var cb: Variant = callbacks.get(id, null)
	return cb if cb is Callable else Callable()


func _small_button(text: String, cb: Callable, arg: String = "",
		enabled: bool = true) -> Button:
	var b := UiKitRef.button(text, Vector2(96, 34), false, 14)
	b.disabled = not enabled or not cb.is_valid()
	if cb.is_valid():
		if arg == "":
			b.pressed.connect(cb)
		else:
			b.pressed.connect(cb.bind(arg))
	return b


func _shell(title_text: String, ctx: Dictionary,
		callbacks: Dictionary, panel_size: Vector2) -> Array:
	var root := SocialPanel.new()
	root.close_cb = _cb(callbacks, "close")
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.74)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := UiKitRef.make_ancient_panel("leather")
	panel.custom_minimum_size = panel_size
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
	var title := UiKitRef.title_label(title_text, 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiKitRef.label("◉ %d gold · Lv%d"
		% [int(ctx.get("gold", 0)), int(ctx.get("level", 1))],
		16, UiKitRef.GOLD_BRIGHT, {"bold": true}))
	head.add_child(_small_button("Close [Esc]", _cb(callbacks, "close")))
	var feedback := str(ctx.get("feedback", ""))
	if feedback != "":
		v.add_child(UiKitRef.label(feedback, 14, UiKitRef.TEXT_DIM,
			{"serif": true, "italic": true, "wrap": true}))
	v.add_child(UiKitRef.gold_rule())
	return [root, v]


func make_guild_panel(ctx: Dictionary, callbacks: Dictionary) -> Control:
	var parts := _shell("Guilds", ctx, callbacks, Vector2(920, 648))
	var root: Control = parts[0]
	var v: VBoxContainer = parts[1]
	if guild_id != "":
		var perks := guild_perks()
		v.add_child(UiKitRef.label(
			"Your guild: %s [%s] · Rank %s · Donated %d◉ · Perk +%d%% XP"
			% [perks.guild, perks.tag, perks.rank, donated_total,
				int(round((float(perks.xp_mult) - 1.0) * 100.0))],
			15, UiKitRef.GOLD_BRIGHT, {"bold": true}))
	else:
		v.add_child(UiKitRef.label(
			"No guild yet — join one for a small XP perk and a hall "
			+ "that knows your name. [G]", 14, UiKitRef.TEXT_DIM,
			{"serif": true, "italic": true}))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 8)
	scroll.add_child(rows)
	for row in guild_rows(int(ctx.get("level", 1))):
		rows.add_child(_guild_row(row, ctx, callbacks))
	return root


func _guild_row(row: Dictionary, ctx: Dictionary,
		callbacks: Dictionary) -> Control:
	var card := UiKitRef.make_ancient_panel("wood")
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	card.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	margin.add_child(v)
	v.add_child(UiKitRef.label("%s [%s]%s"
		% [row.name, row.tag, " · YOUR GUILD" if bool(row.joined) else ""],
		16, UiKitRef.TEXT, {"bold": true}))
	v.add_child(UiKitRef.label("“%s”" % row.motto, 13, UiKitRef.GOLD,
		{"serif": true, "italic": true, "wrap": true}))
	v.add_child(UiKitRef.label(str(row.desc), 13, UiKitRef.TEXT_DIM,
		{"serif": true, "wrap": true}))
	v.add_child(UiKitRef.label(
		"Leader %s · Hall %s · %d members · Lv%d+ · Perk up to +%d%% XP"
		% [row.leader, row.hall, int(row.members), int(row.min_level),
			int(round(float(row.perk_xp) * 100.0))],
		13, UiKitRef.TEXT))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	v.add_child(buttons)
	var gid := str(row.guild_id)
	if bool(row.joined):
		buttons.add_child(_small_button("Donate 50◉",
			_cb(callbacks, "donate"), gid,
			int(ctx.get("gold", 0)) >= 50))
		buttons.add_child(_small_button("Leave",
			_cb(callbacks, "leave_guild")))
	else:
		buttons.add_child(_small_button("Join",
			_cb(callbacks, "join_guild"), gid, bool(row.can_join)))
	return card


func make_friends_panel(ctx: Dictionary, callbacks: Dictionary) -> Control:
	var parts := _shell("Friends", ctx, callbacks, Vector2(820, 648))
	var root: Control = parts[0]
	var v: VBoxContainer = parts[1]
	v.add_child(UiKitRef.label(
		"The named climbers of Floor 1 — find them where the panel says. [O]",
		14, UiKitRef.TEXT_DIM, {"serif": true, "italic": true}))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 8)
	scroll.add_child(rows)
	for row in friend_rows():
		rows.add_child(_friend_row(row, callbacks))
	return root


func _friend_row(row: Dictionary, callbacks: Dictionary) -> Control:
	var card := UiKitRef.make_ancient_panel("wood")
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	card.add_child(margin)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	margin.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 3)
	h.add_child(v)
	var status := ""
	if bool(row.friend):
		status = " · FRIEND"
	elif bool(row.requested):
		status = " · REQUEST PENDING"
	elif bool(row.blocked):
		status = " · BLOCKED"
	v.add_child(UiKitRef.label("%s · Lv%d %s%s"
		% [row.name, int(row.level), row.role, status],
		16, UiKitRef.TEXT, {"bold": true}))
	v.add_child(UiKitRef.label("At %s. %s" % [row.where, row.note],
		13, UiKitRef.TEXT_DIM, {"serif": true, "wrap": true}))
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	h.add_child(buttons)
	var climber_name := str(row.name)
	if bool(row.requested):
		buttons.add_child(_small_button("Accept",
			_cb(callbacks, "accept_request"), climber_name))
		buttons.add_child(_small_button("Decline",
			_cb(callbacks, "decline_request"), climber_name))
	elif bool(row.friend):
		buttons.add_child(_small_button("Message",
			_cb(callbacks, "message_friend"), climber_name))
		buttons.add_child(_small_button("Remove",
			_cb(callbacks, "remove_friend"), climber_name))
	elif not bool(row.blocked):
		buttons.add_child(_small_button("Add Friend",
			_cb(callbacks, "add_friend"), climber_name))
	return card
