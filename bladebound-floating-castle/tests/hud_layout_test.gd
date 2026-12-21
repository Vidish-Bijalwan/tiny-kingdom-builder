extends Node
## Issue #5: pouch/armoury ticker must stay inside the viewport and
## never overlap the hotbar tray at 720p (target) and 1080p.
## Pure layout math (BBHudHelpers.ticker_rect), no world boot:
## godot --headless --path . res://tests/hud_layout_test.tscn
const Hud = preload("res://scripts/systems/hud_helpers.gd")

var passes := 0
var fails: Array[String] = []


func check(n: String, ok: bool) -> void:
	if ok:
		passes += 1
		print("PASS: ", n)
	else:
		fails.append(n)
		print("FAIL: ", n)


func _ready() -> void:
	# Tray as _layout_hud places it: min size ~403x68 (6x54px slots
	# + separation + tray padding), centred, 16px bottom margin.
	for v in [Vector2(1280, 720), Vector2(1920, 1080),
			Vector2(1024, 720), Vector2(800, 720)]:
		var tray := Rect2((v.x - 403.0) * 0.5, v.y - 16.0 - 68.0,
			403.0, 68.0)
		var t := Hud.ticker_rect(v, tray)
		var tag := "%dx%d" % [int(v.x), int(v.y)]
		print("RECT ", tag, " tray=", tray, " ticker=", t)
		check(tag + " ticker inside viewport",
			t.position.x >= 0.0 and t.position.y >= 0.0
			and t.end.x <= v.x and t.end.y <= v.y)
		check(tag + " ticker keeps 16px right margin",
			absf(t.end.x - (v.x - 16.0)) < 0.01)
		check(tag + " ticker does not overlap hotbar tray",
			not t.intersects(tray))
		check(tag + " ticker usable width", t.size.x >= 240.0)
	# Regression: the old fixed rect (v.x-520, v.y-52, 504x36) DID
	# overlap the tray at 720p -- guard the math that proved it.
	var v := Vector2(1280, 720)
	var tray := Rect2((v.x - 403.0) * 0.5, v.y - 84.0, 403.0, 68.0)
	var old := Rect2(v.x - 520.0, v.y - 52.0, 504.0, 36.0)
	check("old fixed rect overlapped tray (bug repro)",
		old.intersects(tray))
	print("HUD LAYOUT TEST: %d passed, %d failed" % [passes, fails.size()])
	for f in fails:
		print("  FAILED: ", f)
	get_tree().quit(0 if fails.is_empty() else 1)
