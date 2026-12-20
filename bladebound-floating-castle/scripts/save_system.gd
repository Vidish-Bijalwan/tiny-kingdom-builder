class_name BBSaveSystem
extends RefCounted
## Bladebound save system (Lane 3, improvement items 74/115/136).
##
## Versioned JSON slots with corruption backup. All static; no scene
## dependency. Default location user://saves/slot_N.json (+ .bak). Every
## function takes an optional base_dir so tests / coordinator can redirect.
##
## Safety model:
##  - save: previous good file is copied to .bak first, new data is written
##    to slot_N.json.tmp and renamed over the slot (no half-written saves).
##  - load: JSON parse + checksum + schema validation; on any failure the
##    .bak is tried and `recovered_from_backup` reports it honestly.
##  - old versions migrate forward (v1 -> v2 -> v3); unknown fields are
##    preserved, missing fields get defaults, wrong types are coerced.
##
## State schema (v3) — coordinator maps main.gd vars in/out:
##   character {name, class, appearance{character,weapon,shield,helmet,
##              cape,pauldrons}}   <- player_name, appearance
##   level, xp, xp_next, gold, floor_num, position [x,y,z], rotation_y,
##   time_of_day, day, playtime_sec, hp, mp, hp_potions, mp_potions,
##   inventory {item_id: count}, quests (BBQuests.to_dict()),
##   achievements (BBAchievements.to_dict()), collectibles (same),
##   stats {kills, villain_kills, ...}, weather (BBWeather.to_dict()),
##   economy {weapon_tier, armor_tier, socketed_rune, gather_nodes{}},
##   bosses_defeated {"1": true} (string keys: JSON), villages_discovered [],
##   settings {}

const SAVE_VERSION := 3
const MAX_SLOTS := 6
const DEFAULT_DIR := "user://saves"


static func default_state() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"character": {"name": "Climber", "class": "Knight",
			"appearance": {"character": 0, "weapon": 0, "shield": 1,
				"helmet": 0, "cape": 1, "pauldrons": 0}},
		"level": 1, "xp": 0, "xp_next": 30, "gold": 0,
		"floor_num": 1, "position": [0.0, 0.0, 27.0], "rotation_y": PI,
		"time_of_day": 0.35, "day": 1, "playtime_sec": 0.0,
		"hp": 100.0, "mp": 100.0, "hp_potions": 2, "mp_potions": 2,
		"inventory": {}, "quests": {}, "achievements": {},
		"collectibles": {}, "stats": {}, "weather": {},
		"economy": {"weapon_tier": 0, "armor_tier": 0, "socketed_rune": "",
			"gather_nodes": {}},
		"bosses_defeated": {}, "villages_discovered": ["Emberfall Town"],
		"settings": {},
		"saved_at_unix": 0,
	}


static func slot_path(slot: int, base_dir: String = DEFAULT_DIR) -> String:
	return "%s/slot_%d.json" % [base_dir, slot]


static func _ensure_dir(base_dir: String) -> bool:
	if DirAccess.dir_exists_absolute(base_dir):
		return true
	return DirAccess.make_dir_recursive_absolute(base_dir) == OK


static func _checksum(payload_json: String) -> int:
	return payload_json.hash()


## Save state to a slot. Returns {ok, path, msg}.
static func save_game(slot: int, state: Dictionary,
		base_dir: String = DEFAULT_DIR) -> Dictionary:
	if slot < 1 or slot > MAX_SLOTS:
		return {"ok": false, "msg": "Slot must be 1-%d." % MAX_SLOTS}
	if not _ensure_dir(base_dir):
		return {"ok": false, "msg": "Cannot create save directory %s." % base_dir}
	var clean := sanitize(state)
	clean["version"] = SAVE_VERSION
	clean["saved_at_unix"] = int(Time.get_unix_time_from_system())
	var payload := JSON.stringify(clean)
	# B3: gzip+b64 envelope (JSON saves compress ~4-6x; quests/story/
	# economy dicts are highly repetitive). Loader still reads the old
	# plain-payload envelope, so existing slots/.bak keep working.
	var packed := payload.to_utf8_buffer().compress(
		FileAccess.COMPRESSION_GZIP)
	var envelope := {"version": SAVE_VERSION, "checksum": _checksum(payload),
		"codec": "gzip+b64", "raw_bytes": payload.to_utf8_buffer().size(),
		"payload_gz": Marshalls.raw_to_base64(packed)}
	var path := slot_path(slot, base_dir)
	var tmp_path := path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return {"ok": false, "msg": "Cannot open %s for writing (error %d)."
			% [tmp_path, FileAccess.get_open_error()]}
	file.store_string(JSON.stringify(envelope))
	file.close()
	# Rotate the previous good save into .bak before replacing it.
	if FileAccess.file_exists(path):
		var old := FileAccess.get_file_as_string(path)
		if _parse_envelope(old).ok:
			var bak := FileAccess.open(path + ".bak", FileAccess.WRITE)
			if bak:
				bak.store_string(old)
				bak.close()
	var dir := DirAccess.open(base_dir)
	if dir == null or dir.rename(tmp_path.get_file(), path.get_file()) != OK:
		return {"ok": false, "msg": "Cannot finalise save at %s." % path}
	return {"ok": true, "path": path,
		"raw_bytes": payload.to_utf8_buffer().size(),
		"stored_bytes": JSON.stringify(envelope).length(),
		"msg": "Saved to slot %d (%s, Lv%d, Floor %d)." % [slot,
			clean.character.name, int(clean.level), int(clean.floor_num)]}


## Load a slot. Returns {ok, state, recovered_from_backup, msg}.
## Empty slot: ok=false, msg explains; never returns a fabricated state.
static func load_game(slot: int, base_dir: String = DEFAULT_DIR) -> Dictionary:
	if slot < 1 or slot > MAX_SLOTS:
		return {"ok": false, "msg": "Slot must be 1-%d." % MAX_SLOTS}
	var path := slot_path(slot, base_dir)
	if FileAccess.file_exists(path):
		var parsed := _parse_envelope(FileAccess.get_file_as_string(path))
		if parsed.ok:
			return {"ok": true, "state": sanitize(parsed.state),
				"recovered_from_backup": false,
				"msg": "Loaded slot %d." % slot}
		# Corrupt main file: fall through to the backup, and say so.
		if FileAccess.file_exists(path + ".bak"):
			var backup := _parse_envelope(
				FileAccess.get_file_as_string(path + ".bak"))
			if backup.ok:
				return {"ok": true, "state": sanitize(backup.state),
					"recovered_from_backup": true,
					"msg": "Slot %d was corrupt (%s); recovered the backup save."
						% [slot, parsed.msg]}
		return {"ok": false,
			"msg": "Slot %d is corrupt (%s) and no valid backup exists."
				% [slot, parsed.msg]}
	return {"ok": false, "msg": "Slot %d is empty." % slot}


static func _parse_envelope(text: String) -> Dictionary:
	if text.strip_edges() == "":
		return {"ok": false, "msg": "empty file"}
	var json := JSON.new()
	if json.parse(text) != OK:
		return {"ok": false, "msg": "invalid JSON"}
	var data: Variant = json.data
	if not (data is Dictionary):
		return {"ok": false, "msg": "not a save object"}
	# B3 compressed envelope: decompress, then fall through to the
	# same checksum + payload validation as plain envelopes.
	if data.has("payload_gz"):
		var raw := Marshalls.base64_to_raw(str(data.payload_gz))
		var want := int(data.get("raw_bytes", 0))
		if raw.is_empty() or want <= 0:
			return {"ok": false, "msg": "corrupt compressed payload"}
		var plain := raw.decompress(want, FileAccess.COMPRESSION_GZIP)
		if plain.is_empty():
			return {"ok": false, "msg": "decompression failed"}
		data = {"version": data.get("version", SAVE_VERSION),
			"checksum": data.get("checksum", -1),
			"payload": plain.get_string_from_utf8()}
	# v1 saves were the bare state dict (no envelope/checksum).
	if not data.has("payload"):
		if data.has("level") or data.has("character"):
			return {"ok": true, "state": _migrate(data)}
		return {"ok": false, "msg": "unrecognised save format"}
	var payload := str(data.payload)
	if int(data.get("checksum", -1)) != _checksum(payload):
		return {"ok": false, "msg": "checksum mismatch"}
	var inner := JSON.new()
	if inner.parse(payload) != OK or not (inner.data is Dictionary):
		return {"ok": false, "msg": "corrupt payload"}
	return {"ok": true, "state": _migrate(inner.data)}


## Forward migrations. v1: bare state, "floor" instead of floor_num, no
## quests/weather/economy. v2: envelope, but position as {x,y,z} dict and
## no collectibles/stats. Anything newer than us loads best-effort.
static func _migrate(state: Dictionary) -> Dictionary:
	var out := state.duplicate(true)
	var version := int(out.get("version", 1))
	if version < 2:
		if out.has("floor") and not out.has("floor_num"):
			out["floor_num"] = out["floor"]
			out.erase("floor")
		version = 2
	if version < 3:
		if out.get("position") is Dictionary:
			var p: Dictionary = out.position
			out["position"] = [float(p.get("x", 0)), float(p.get("y", 0)),
				float(p.get("z", 27))]
		version = 3
	out["version"] = SAVE_VERSION
	return out


## Merge state over defaults with type coercion. Unknown fields survive
## (forward compatibility); known fields are guaranteed present and typed.
static func sanitize(state: Dictionary) -> Dictionary:
	var out := default_state()
	for key in state:
		out[key] = state[key]
	var character: Dictionary = out.character if out.character is Dictionary else {}
	var default_character: Dictionary = default_state().character
	for key in default_character:
		if not character.has(key):
			character[key] = default_character[key]
	character.name = str(character.name)
	character["class"] = str(character["class"])
	if not (character.appearance is Dictionary):
		character.appearance = {}
	var appearance: Dictionary = character.appearance
	for key in default_character.appearance:
		appearance[key] = int(appearance.get(
			key, default_character.appearance[key]))
	character.appearance = appearance
	out.character = character
	out.level = maxi(1, int(out.level))
	out.xp = maxi(0, int(out.xp))
	out.xp_next = maxi(1, int(out.xp_next))
	out.gold = maxi(0, int(out.gold))
	out.floor_num = maxi(1, int(out.floor_num))
	out.day = maxi(1, int(out.day))
	out.time_of_day = fmod(clampf(float(out.time_of_day), 0.0, 1.0), 1.0)
	out.playtime_sec = maxf(0.0, float(out.playtime_sec))
	out.hp = maxf(0.0, float(out.hp))
	out.mp = maxf(0.0, float(out.mp))
	out.hp_potions = maxi(0, int(out.hp_potions))
	out.mp_potions = maxi(0, int(out.mp_potions))
	out.rotation_y = float(out.rotation_y)
	var pos: Array = out.position if out.position is Array else []
	if pos.size() != 3:
		out.position = [0.0, 0.0, 27.0]
	else:
		out.position = [float(out.position[0]), float(out.position[1]),
			float(out.position[2])]
	for dict_key in ["inventory", "quests", "achievements", "collectibles",
			"stats", "weather", "economy", "bosses_defeated", "settings"]:
		if not (out[dict_key] is Dictionary):
			out[dict_key] = {}
	var inventory: Dictionary = {}
	for item_id in out.inventory:
		var count := int(out.inventory[item_id])
		if count > 0:
			inventory[str(item_id)] = count
	out.inventory = inventory
	if not (out.villages_discovered is Array):
		out.villages_discovered = []
	out.saved_at_unix = int(out.get("saved_at_unix", 0))
	return out


## Schema validation for diagnostics: returns an Array of problem strings
## (empty = valid). sanitize() already fixes these; validate() reports them.
static func validate(state: Dictionary) -> Array:
	var problems: Array = []
	var defaults := default_state()
	for key in defaults:
		if not state.has(key):
			problems.append("missing field: %s" % key)
	if state.has("level") and int(state.level) < 1:
		problems.append("level below 1")
	if state.has("gold") and int(state.gold) < 0:
		problems.append("negative gold")
	var state_pos: Array = state.position if state.get("position") is Array else []
	if state.has("position") and state_pos.size() != 3:
		problems.append("position must be [x, y, z]")
	if state.has("version") and int(state.version) > SAVE_VERSION:
		problems.append("save version %d is newer than supported %d"
			% [int(state.version), SAVE_VERSION])
	return problems


## Slot metadata for a load screen (item 74). Every slot 1..MAX_SLOTS is
## listed; empty/corrupt slots are labelled, never hidden or faked.
static func list_slots(base_dir: String = DEFAULT_DIR) -> Array:
	var out: Array = []
	for slot in range(1, MAX_SLOTS + 1):
		var path := slot_path(slot, base_dir)
		if not FileAccess.file_exists(path):
			out.append({"slot": slot, "exists": false, "label": "Empty"})
			continue
		var parsed := _parse_envelope(FileAccess.get_file_as_string(path))
		if not parsed.ok:
			var has_backup: bool = FileAccess.file_exists(path + ".bak") \
				and _parse_envelope(
					FileAccess.get_file_as_string(path + ".bak")).ok
			out.append({"slot": slot, "exists": true, "corrupt": true,
				"has_backup": has_backup,
				"label": "Corrupt save%s" % (" (backup available)"
					if has_backup else "")})
			continue
		var state := sanitize(parsed.state)
		out.append({"slot": slot, "exists": true, "corrupt": false,
			"name": state.character.name, "class": state.character["class"],
			"level": int(state.level), "floor_num": int(state.floor_num),
			"gold": int(state.gold), "day": int(state.day),
			"playtime_sec": float(state.playtime_sec),
			"playtime_text": format_playtime(float(state.playtime_sec)),
			"saved_at_unix": int(state.saved_at_unix),
			"label": "%s · %s Lv%d · Floor %d · %s" % [state.character.name,
				state.character["class"], int(state.level),
				int(state.floor_num),
				format_playtime(float(state.playtime_sec))]})
	return out


static func delete_slot(slot: int, base_dir: String = DEFAULT_DIR) -> Dictionary:
	if slot < 1 or slot > MAX_SLOTS:
		return {"ok": false, "msg": "Slot must be 1-%d." % MAX_SLOTS}
	var path := slot_path(slot, base_dir)
	var dir := DirAccess.open(base_dir)
	if dir == null:
		return {"ok": false, "msg": "No save directory."}
	var removed := false
	for suffix in ["", ".bak", ".tmp"]:
		var file_name: String = (path + suffix).get_file()
		if dir.file_exists(file_name):
			removed = dir.remove(file_name) == OK or removed
	return {"ok": removed,
		"msg": "Deleted slot %d." % slot if removed else "Slot %d was empty." % slot}


static func format_playtime(seconds: float) -> String:
	var total := int(seconds)
	var hours := int(total / 3600.0)
	var minutes := int((total % 3600) / 60.0)
	if hours > 0:
		return "%dh %02dm" % [hours, minutes]
	return "%dm %02ds" % [minutes, total % 60]


## Convenience: position Vector3 <-> save array.
static func position_to_array(pos: Vector3) -> Array:
	return [pos.x, pos.y, pos.z]


static func position_from_array(arr: Array) -> Vector3:
	if arr.size() != 3:
		return Vector3(0, 0, 27)
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


# ------------------------------------------------------------ async IO (B3) --
## Save on a worker thread so F5/autosave never hitches a frame.
## Sanitise/stringify happen on the caller thread (state may reference
## live game dicts); compression + file IO run on the pool. Poll with
## async_done(task_id) or just fire-and-forget for autosave.
## Returns WorkerThreadPool task id, or -1 on immediate validation error
## (result then available synchronously via last_async_result).
static var _async_results := {}
static var _async_mutex := Mutex.new()
## Every async-save task id, main-thread bookkeeping only. EVERY task
## must be wait_for_task_completion()'d before process teardown: an
## unwaited task (even a completed GDScript-lambda task, or a named
## task still running at quit) aborts at WorkerThreadPool shutdown
## (heap corruption / SIGSEGV, exit 134 — bisected 2026-12-20). So the
## worker is a named bound callable (never a lambda), completed ids
## are reaped on every async entry point, and drain_async() (called
## from main.gd _exit_tree) waits out anything still in flight — which
## also guarantees the save file is fully written before quit.
static var _pending_tasks: Array[int] = []
## Ids already waited/released, so async_done(task) stays true (and
## valid) when polled again after reaping — is_task_completed on a
## released id errors "Invalid Task ID". One int per save; negligible.
static var _completed_tasks := {}

static func save_game_async(slot: int, state: Dictionary,
		base_dir: String = DEFAULT_DIR) -> int:
	if slot < 1 or slot > MAX_SLOTS:
		return -1
	_reap_async()
	# Deep-copy on the main thread: the worker must never read dicts
	# the game is still mutating.
	var snapshot := sanitize(state.duplicate(true))
	var task_id := WorkerThreadPool.add_task(
		Callable(BBSaveSystem, "_save_worker").bind(
			slot, snapshot, base_dir))
	_pending_tasks.append(task_id)
	return task_id

static func _save_worker(slot: int, snapshot: Dictionary,
		base_dir: String) -> void:
	var res := save_game(slot, snapshot, base_dir)
	_async_mutex.lock()
	_async_results[slot] = res
	_async_mutex.unlock()

## Release ids of tasks that already finished. wait on a completed
## task returns immediately; is_task_completed alone does not release
## it (polling without waiting still aborted at exit).
static func _reap_async() -> void:
	for i in range(_pending_tasks.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_pending_tasks[i]):
			WorkerThreadPool.wait_for_task_completion(_pending_tasks[i])
			_completed_tasks[_pending_tasks[i]] = true
			_pending_tasks.remove_at(i)

## Block until every in-flight async save has landed. Call before
## quit / scene teardown (main.gd _exit_tree).
static func drain_async() -> void:
	for task_id in _pending_tasks:
		WorkerThreadPool.wait_for_task_completion(task_id)
		_completed_tasks[task_id] = true
	_pending_tasks.clear()

static func async_done(task_id: int) -> bool:
	if task_id < 0 or _completed_tasks.has(task_id):
		return true
	var done := WorkerThreadPool.is_task_completed(task_id)
	if done:
		_reap_async()
	return done

static func async_result(slot: int) -> Dictionary:
	_reap_async()
	_async_mutex.lock()
	var res: Dictionary = _async_results.get(slot, {})
	_async_mutex.unlock()
	return res
