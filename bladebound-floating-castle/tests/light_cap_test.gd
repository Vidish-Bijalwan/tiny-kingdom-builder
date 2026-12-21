extends Node
## Issue #2: live omni light cap. Pure logic (BBPerf.omni_active_mask)
## plus a synthetic town census: 51 omnis like the QA-AUDIT town plaza
## count, old rule (all within 42 m live) vs capped rule.
## godot --headless --path . res://tests/light_cap_test.tscn
const Perf = preload("res://scripts/perf_core.gd")

var passes := 0
var fails: Array[String] = []


func check(n: String, ok: bool) -> void:
	if ok:
		passes += 1
		print("PASS: ", n)
	else:
		fails.append(n)
		print("FAIL: ", n)


func _count(mask: Array) -> int:
	var n := 0
	for v in mask:
		if bool(v):
			n += 1
	return n


func _ready() -> void:
	# Budget constants are the documented town light budget.
	check("cap is 12", Perf.MAX_ACTIVE_OMNI == 12)
	check("active range is 42m", Perf.OMNI_ACTIVE_RANGE == 42.0)

	# Empty / degenerate inputs.
	check("empty input", Perf.omni_active_mask([], []).is_empty())
	check("cap 0 selects none",
		_count(Perf.omni_active_mask([1.0, 2.0], [10.0, 10.0], 0)) == 0)
	check("all beyond range selects none",
		_count(Perf.omni_active_mask([50.0, 90.0], [10.0, 10.0])) == 0)

	# Nearest wins when ranges are equal.
	var m := Perf.omni_active_mask([30.0, 5.0, 20.0],
		[10.0, 10.0, 10.0], 2)
	check("nearest two win", m == [false, true, true])

	# Wide-range light outranks a small one at the same distance:
	# lava light (24m range) at 20m beats candle (6m) at 20m.
	m = Perf.omni_active_mask([20.0, 20.0], [6.0, 24.0], 1)
	check("wide-range light wins tie distance", m == [false, true])

	# Deterministic ties: identical score -> lower index first,
	# same result on repeat (no flicker between cull passes).
	var dists := [10.0, 10.0, 10.0, 10.0]
	var ranges := [12.0, 12.0, 12.0, 12.0]
	var m1 := Perf.omni_active_mask(dists, ranges, 2)
	var m2 := Perf.omni_active_mask(dists, ranges, 2)
	check("ties deterministic by index",
		m1 == [true, true, false, false] and m1 == m2)

	# Under cap: everything in range stays live (night look intact
	# in a small village: 5 lamps are main-managed, plus a few omnis).
	m = Perf.omni_active_mask([3.0, 8.0, 15.0, 40.0],
		[13.0, 11.0, 15.0, 13.0])
	check("under cap all in-range live", _count(m) == 4)

	# Synthetic town census (issue #2 baseline: 51 live lights).
	# 51 omnis on deterministic rings around the plaza player at
	# origin: torches/fireplaces/chandeliers/glow, ranges 8-15m.
	var town_dists: Array = []
	var town_ranges: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261221
	for i in 51:
		var ang := TAU * float(i) / 51.0
		var radius := 6.0 + 34.0 * rng.randf()  # 6-40m, all < 42m
		var pos := Vector2(cos(ang), sin(ang)) * radius
		town_dists.append(pos.length())
		town_ranges.append(rng.randf_range(8.0, 15.0))
	var old_active := 0
	for d in town_dists:
		if float(d) < 42.0:
			old_active += 1
	var town_mask := Perf.omni_active_mask(town_dists, town_ranges)
	var new_active := _count(town_mask)
	print("CENSUS town omnis=51 old_rule_active=%d capped_active=%d"
		% [old_active, new_active])
	check("census old rule reproduces 51 live", old_active == 51)
	check("census capped at budget", new_active == Perf.MAX_ACTIVE_OMNI)
	# Every winner is in range; no winner is farther (relatively)
	# than a loser it displaced.
	var worst_win := 0.0
	var best_lose := INF
	for i in 51:
		var score := float(town_dists[i]) / float(town_ranges[i])
		if bool(town_mask[i]):
			worst_win = maxf(worst_win, score)
		else:
			best_lose = minf(best_lose, score)
	check("census winners outscore losers", worst_win <= best_lose)

	print("LIGHT CAP TEST: %d passed, %d failed" % [passes, fails.size()])
	for f in fails:
		print("  FAILED: ", f)
	get_tree().quit(0 if fails.is_empty() else 1)
