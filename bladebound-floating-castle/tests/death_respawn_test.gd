extends Node
## Death/respawn regression probe: stale death screen, dead-state input,
## transient-state reset, enemy/boss reset scope, panel stacking.
## Headless: godot --headless --path . res://tests/death_respawn_test.tscn
var passes := 0
var fails: Array[String] = []
var g: Node3D

func check(n: String, ok: bool, detail := "") -> void:
	if ok:
		passes += 1
		print("PASS: ", n)
	else:
		fails.append(n)
		print("FAIL: ", n, "  ", detail)

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _labels_text(root: Node) -> String:
	var out := ""
	var stack: Array = [root]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		for c in nd.get_children():
			stack.append(c)
		if nd is Label:
			out += (nd as Label).text + "\n"
	return out

func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	g._unhandled_input(ev)

func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	g._flush_deferred_world()
	var stack: Array = [g]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		for c in nd.get_children():
			stack.append(c)
		if nd.get("_is_bake_owner") == true:
			nd.queue_free()
	await frames(20)
	g._on_dive_intro_finished({})
	await frames(5)
	g._start_dive()
	g.dive_timer = 99.0
	await frames(20)
	check("playing after dive", g.game_state == "playing", g.game_state)

	# --- Death screen must describe THIS death, not the first one ---
	g.floor_num = 1
	g._die_player("battle")
	await frames(2)
	check("first death screen floor/cause",
		_labels_text(g.death_screen).contains("Floor 1"))
	g._respawn_player()
	await frames(2)
	g.floor_num = 3
	g._die_player("the caldera's lava")
	await frames(2)
	var txt := _labels_text(g.death_screen)
	check("second death screen fresh floor/cause",
		txt.contains("Floor 3") and txt.contains("lava"), txt)
	# Double-death is idempotent.
	var deaths0: int = int(g.stats.deaths)
	g._die_player("battle")
	check("double death counted once", int(g.stats.deaths) == deaths0)

	# --- A corpse cannot act: potions, casts, interact, save ---
	g.hp_potions = 2
	_key(KEY_4)
	check("dead cannot drink potion",
		g.hp_potions == 2 and g.player_hp == 0.0,
		"potions=%d hp=%s" % [g.hp_potions, g.player_hp])
	var mana0: float = g.mana
	_key(KEY_1)
	check("dead cannot cast", g.mana == mana0 and g.cooldowns.fire <= 0.0)
	g._respawn_player()
	await frames(2)
	g.floor_num = 1

	# --- Transient state cleared on death/respawn ---
	g.player.position = Vector3(40, 30, -40)
	g.charging = true
	g.aiming = true
	g.locked_target = {"node": g.player}
	g.vertical_vel = -38.0
	g.grounded = false
	g.dash_timer = 0.3
	g.dodge_timer = 0.3
	g.attack_timer = 0.5
	g.cast_timer = 0.5
	g.hurt_cooldown = 0.5
	g.sprint_toggled = true
	g.mounted = true
	g.gliding = true
	g.submerged = true
	g.breath = 3.0
	g.climbing = {"face": true}
	g.grappling = {"point": Vector3.ZERO}
	g.active_vehicle = {"kind": "boat"}
	g.inside_house = {"name": "probe"}
	g._die_player("battle")
	check("death cancels charge/aim/lock",
		not g.charging and not g.aiming and g.locked_target.is_empty())
	g._respawn_player()
	await frames(2)
	check("respawn clears motion timers",
		g.vertical_vel == 0.0 and g.grounded and g.dash_timer == 0.0
		and g.dodge_timer == 0.0 and g.attack_timer == 0.0
		and g.cast_timer == 0.0 and not g.sprint_toggled,
		"vvel=%s dash=%s" % [g.vertical_vel, g.dash_timer])
	check("respawn clears travel states",
		not g.mounted and not g.gliding and not g.submerged
		and g.breath >= 99.0 and g.climbing.is_empty()
		and g.grappling.is_empty() and g.active_vehicle.is_empty()
		and g.inside_house.is_empty())

	# --- Enemy reset: engaged enemies reset fully, distant ones untouched ---
	var near_node := Node3D.new()
	near_node.position = g.player.position + Vector3(6, 0, 0)
	g.add_child(near_node)
	var near_enemy := {"node": near_node, "hp": 10.0, "max_hp": 100.0,
		"home": near_node.position + Vector3(20, 0, 0), "attack_cd": 0.0,
		"boss": true, "enraged": true, "speed": 5.4, "damage": 26.0,
		"base_speed": 4.0, "base_damage": 20.0,
		"windup_timer": 0.4, "ability_windup": 0.5,
		"flee_until": g.elapsed + 9.0, "slow_timer": 2.0,
		"stagger_timer": 2.0}
	g.enemies.append(near_enemy)
	var far_node := Node3D.new()
	far_node.position = g.player.position + Vector3(300, 0, 300)
	g.add_child(far_node)
	var far_enemy := {"node": far_node, "hp": 10.0, "max_hp": 100.0,
		"home": far_node.position, "attack_cd": 0.0, "boss": false}
	g.enemies.append(far_enemy)
	g._die_player("battle")
	g._respawn_player()
	check("engaged boss reset home/full/unenraged",
		near_enemy.hp == 100.0 and not near_enemy.enraged
		and absf(float(near_enemy.speed) - 4.0) < 0.01
		and absf(float(near_enemy.damage) - 20.0) < 0.01
		and float(near_enemy.windup_timer) == 0.0
		and float(near_enemy.ability_windup) == 0.0,
		str(near_enemy))
	check("distant damaged enemy untouched", far_enemy.hp == 10.0)
	g.enemies.erase(near_enemy)
	g.enemies.erase(far_enemy)
	near_node.queue_free()
	far_node.queue_free()

	# --- Death with a panel open must not stack/soft-lock ---
	if g.shop_screen == null:
		g._ensure_deferred("shop_screen")
	g.shop_screen.open("general", g)
	await frames(2)
	check("shop open before death", g.shop_screen.is_open)
	g._die_player("battle")
	await frames(2)
	check("death closes shop panel", not g.shop_screen.is_open)
	g._respawn_player()
	await frames(2)
	check("respawn after panel death playable",
		g.game_state == "playing" and not g.dead
		and not g.death_screen.visible)

	# --- Quit to menu also clears transient state ---
	g.charging = true
	g.vertical_vel = -20.0
	g.mounted = true
	g._die_player("battle")
	g._quit_to_menu()
	await frames(2)
	check("quit to menu clears transient state",
		g.game_state == "creator" and not g.charging
		and g.vertical_vel == 0.0 and not g.mounted)

	print("DEATH_RESPAWN TEST: %d passed, %d failed" % [passes, fails.size()])
	for f in fails:
		print("  FAILED: ", f)
	get_tree().quit(0 if fails.is_empty() else 1)
