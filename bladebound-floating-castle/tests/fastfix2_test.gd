extends Node
## Fast-fix batch 2 probe: death/respawn/quit, save/load, dynamic
## shop sell guard, creator layout, AutoQuality, cape/armour.
## Headless: godot --headless --path . res://tests/fastfix2_test.tscn
## Shot: xvfb-run godot --resolution 1280x720 --path . \
##   res://tests/fastfix2_test.tscn -- --shot
var passes := 0
var fails: Array[String] = []
var g: Node3D

func check(n: String, ok: bool) -> void:
	if ok:
		passes += 1
		print("PASS: ", n)
	else:
		fails.append(n)
		print("FAIL: ", n)

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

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
	if OS.get_cmdline_user_args().has("--shot"):
		g._on_dive_intro_finished({})
		await frames(30)
		print("INFO label size=", g.creator_info.size, " min=",
			g.creator_info.get_combined_minimum_size(),
			" textlen=", g.creator_info.text.length())
		var img := get_viewport().get_texture().get_image()
		img.save_png("/tmp/fastfix2-creator-1280x720.png")
		print("SHOT saved ", img.get_size())
		get_tree().quit(0)
		return
	await _run()
	print("FASTFIX2 TEST: %d passed, %d failed" % [passes, fails.size()])
	for f in fails:
		print("  FAILED: ", f)
	get_tree().quit(0 if fails.is_empty() else 1)

func _run() -> void:
	# --- Creator layout rects (1280x720 logical) ---
	g._on_dive_intro_finished({})
	await frames(5)
	var ui: Dictionary = g.creator_layer.get_meta("ui")
	var gear: Control = ui.gear_box
	var start: Control = ui.start
	var info: Control = ui.info_panel
	print("RECT gear=", gear.get_global_rect(), " choose=",
		start.get_global_rect(), " info=", info.get_global_rect(),
		" viewport=", get_viewport().get_visible_rect().size)
	check("creator gear_h real 112", absf(gear.size.y - 112.0) < 1.0)
	check("creator CHOOSE below gear row2 no overlap",
		start.position.y >= gear.position.y + gear.size.y)
	var vh := get_viewport().get_visible_rect().size.y
	check("creator info panel onscreen",
		info.position.y + info.size.y <= vh)
	check("creator gear buttons clip",
		(g.creator_buttons[0] as Button).clip_text)

	# --- AutoQuality boot lever ---
	check("quality starts Balanced", g.auto_quality.quality_level == 1)
	var low = g.auto_quality.settings()
	g.auto_quality.set_preset("low")
	check("low render_scale 0.70 glow off",
		absf(float(g.auto_quality.settings().render_scale) - 0.70) < 0.001
		and not bool(g.auto_quality.settings().glow))
	g._apply_quality_settings()
	check("low glow wired off", not g.environment_ref.glow_enabled)
	check("low grass_density wired", absf(g._grass_density - 0.25) < 0.001
		and (g.grass_chunks == null
			or absf(g.grass_chunks.density_scale - 0.25) < 0.001))
	g.auto_quality.set_preset("auto")
	g.auto_quality.quality_level = 1
	check("balanced render_scale 0.80",
		absf(float(g.auto_quality.settings().render_scale) - 0.80) < 0.001)
	g._apply_quality_settings()
	check("fps widget visible", g.fps_widget.visible)

	# --- Dynamic shop: quest item sell rejected, no -1 gold ---
	var shop = g.shop_screen
	if shop == null:
		g._ensure_deferred("shop_screen")
		shop = g.shop_screen
	g.inventory["wheatmere_signet"] = 1
	g.gold = 500
	shop.open("general", g)
	shop.set_tab("sell")
	var rows: Array = shop.current_rows()
	var qi := -1
	for i in rows.size():
		if int(rows[i].unit_price) < 0:
			qi = i
	check("shop quest row present", qi >= 0)
	if qi >= 0:
		shop.select_item(str(rows[qi].item_id))
		var res: Dictionary = shop.confirm()
		check("dynamic quest sell rejected", not bool(res.ok))
		check("dynamic quest sell no gold change", g.gold == 500
			and int(g.inventory.get("wheatmere_signet", 0)) == 1)
	shop.close()

	# --- Save/load restore ---
	g.player_name = "Probe"
	g.level = 7
	g.xp = 11
	g.xp_next = 999
	g.time_of_day = 0.62
	g.hp_potions = 5
	g.mp_potions = 4
	g.inventory["bread_loaf"] = 9
	g.stats.deaths = 3
	g.stats.kills = 42
	g.achievements.from_dict({"unlocked": {"first_blood": true},
		"found": {}})
	g._save_game()
	# Clobber live state, then load.
	g.player_name = "Clobbered"
	g.xp_next = 30
	g.time_of_day = 0.35
	g.hp_potions = 0
	g.mp_potions = 0
	g.inventory.clear()
	g.stats.deaths = 0
	g.stats.kills = 0
	g.achievements.from_dict({"unlocked": {}, "found": {}})
	g._load_game()
	await frames(3)
	check("load character name", g.player_name == "Probe")
	check("load xp_next", g.xp_next == 999)
	check("load time_of_day", absf(g.time_of_day - 0.62) < 0.01)
	check("load potions", g.hp_potions == 5 and g.mp_potions == 4)
	check("load inventory", int(g.inventory.get("bread_loaf", 0)) == 9)
	check("load stats merge", int(g.stats.deaths) == 3
		and int(g.stats.kills) == 42)
	check("load achievements", bool(g.achievements.to_dict()
		.unlocked.get("first_blood", false)))

	# --- Death -> in-place respawn ---
	g._start_dive()
	g.dive_timer = 99.0
	await frames(20)
	check("playing after dive", g.game_state == "playing")
	g.player.position = Vector3(60, 2, -60)
	g.mana = 1.0
	g.stamina = 1.0
	if g.survival:
		g.survival.apply_effect("poison", 30.0)
	var deaths0: int = int(g.stats.deaths)
	g._die_player("probe")
	await frames(2)
	check("death screen shown", g.dead and g.death_screen.visible)
	check("deaths incremented", int(g.stats.deaths) == deaths0 + 1)
	g._respawn_player()
	await frames(2)
	check("respawn in-place playing", g.game_state == "playing"
		and not g.dead and not g.death_screen.visible)
	check("respawn vitals restored", g.player_hp == g.player_max_hp
		and g.mana == g.mana_max and g.stamina == g.stamina_max)
	check("respawn debuffs cleared",
		g.survival == null or g.survival.effects.is_empty())
	check("respawn teleported to spawn/shrine",
		g.player.position.distance_to(Vector3(60, 2, -60)) > 20.0)
	# Deaths persist through the respawn save.
	g.stats.deaths = 0
	g._load_game()
	check("deaths persist via save", int(g.stats.deaths) == deaths0 + 1)

	# --- Quit to menu from pause + death ---
	g._open_pause()
	await frames(2)
	check("pause shown", g.pause_screen.visible)
	g._quit_to_menu()
	await frames(2)
	check("quit to menu creator", g.game_state == "creator"
		and g.creator_layer.visible and not get_tree().paused)
	g._start_dive()
	g.dive_timer = 99.0
	await frames(20)
	g._die_player("probe2")
	g._quit_to_menu()
	await frames(2)
	check("death quit to menu", g.game_state == "creator" and not g.dead
		and g.player_hp == g.player_max_hp)

	# --- Cape override + armour shell FPP ---
	g.appearance.cape = 0
	g._build_player()
	g.fpp_blend = 0.0
	g._player_fade = 0.0
	g._update_camera(0.016)
	check("cape off stays off in camera pass",
		g.cape_node == null or not g.cape_node.visible)
	g.appearance.cape = 1
	g._build_player()
	g._update_camera(0.016)
	check("cape on visible third person",
		g.cape_node != null and g.cape_node.visible)
	g.fpp_blend = 1.0
	g._update_camera(0.016)
	check("cape hidden FPP", g.cape_node == null or not g.cape_node.visible)
	check("armour shell hidden FPP",
		g._armour_shell == null or not g._armour_shell.visible)
	g.fpp_blend = 0.0
