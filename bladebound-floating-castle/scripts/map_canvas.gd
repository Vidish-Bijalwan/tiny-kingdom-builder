extends Control
## Hand-drawn treasure map + parchment minimap. Static cartography is
## baked to textures once (see Baked static layers below); only dynamic
## markers/labels draw per frame. Procedural path kept as fallback.
## Style target (player references, batch13-maps): aged parchment, dense
## inked forest/mountain glyphs filling regions, painted biome washes with
## irregular edges, winding river, double-line roads, settlement icons,
## display-lettering region names, cartouche, compass rose, legend, scale.

var mode := "full"  # "full" | "minimap"
var center := Vector2.ZERO
var map_scale := 0.55
var points: Array = []  # {w:Vector2, label:String, kind:String, color:Color}
var player_pos := Vector2.ZERO
var waypoint := Vector2.INF
var facing := 0.0  # minimap arrow rotation

# ---- Baked static layers -------------------------------------------------
# The static cartography (parchment, terrain, region names, furniture) is
# rendered ONCE into textures by a hidden bake-owner instance driving a
# SubViewport, then blitted: full map = parchment + world + furniture +
# dynamic icons/labels/YOU/scale-bar (~60-90 draw calls vs ~25k procedural).
# Minimap = disc + circular world blit + markers + rings (~15 calls).
# Until a bake lands (first frames / bake failure) the original procedural
# drawing runs as fallback, so the map is never blank or wrong.
#
# World texture: 4096x3121 over WORLD_RECT (2100x1600 world units,
# 1.95 tex px/unit). Display scale range is 0.08..2.2, so at max zoom the
# texture is upscaled only 1.13x (crisp); at default 0.55 it is downscaled
# 3.5x with mipmaps (acts as supersampling AA). VRAM ~51MB + mipmaps ~68MB.
# Glyph sizes are baked as they appear at REF_SCALE and scale linearly with
# zoom (a real map zooming in), instead of the old screen-space clamps.
# Minimap world texture is a separate 2048px bake without region names.
#
# HILLSHADE HOOK (Lane 8 terrain): feed a height sampler and the world
# bake gains NW-light hillshade + contour lines under the forest/roads:
#     map_canvas.set_height_sampler(Callable(terrain, "height_at"))
# where the callable takes ONE Vector2 (world x,z) and returns float
# height in world units. Calling it invalidates + rebakes the world
# textures. With no sampler set, behaviour is exactly the pre-terrain map.

const WORLD_RECT := Rect2(-1025, -800, 2100, 1600)
const REF_SCALE := 0.55
const WORLD_TEX := Vector2i(4096, 3121)
const WORLD_K := 4096.0 / 1155.0  # bake transform scale (tex px per REF px)
const MINI_TEX := Vector2i(2048, 1560)
const MINI_K := 2048.0 / 1155.0
const SS := 2.0  # supersample for screen-space parchment/furniture/disc
const CONTOUR_INTERVAL := 4.0  # height units between contour lines

static var height_sampler: Callable
static var _tex_world: Texture2D
static var _tex_world_mini: Texture2D
static var _tex_parch: Texture2D
static var _tex_furn: Texture2D
static var _tex_disc: Texture2D
static var _tex_rings: Texture2D
static var _sprites := {}
static var _instances: Array = []
static var _bake_owner = null
static var _queued := {}
## B3: the 4096px world bake is deferred until first map-open (or 25 s
## idle) and disk-cached under user://map_cache. Boot only bakes what
## the minimap needs (mini/disc/rings/enemy+loot marks), in that
## priority order. Boot round: EVERY bake store is disk-cached (the 11
## full-map icon sprites, disc and rings used to rebake every boot —
## each job waits 2 game frames + a viewport readback, so 15 jobs
## dominated boot on slow frames), and the icon sprites are deferred
## with the world bake since only the full map uses them (procedural
## _draw_icon fallback covers the gap). Warm-cache boot = zero bake
## jobs, just worker-thread PNG loads.
static var _world_requested := false
static var _cache_tried := {}
const BAKE_CACHE_VERSION := 1

var _is_bake_owner := false
var _job_queue: Array = []
var _processing := false
## WorkerThreadPool task ids owned by the bake owner. EVERY task must be
## wait_for_task_completion()'d before teardown: an unwaited task (even a
## completed GDScript-lambda task, or a named task still running at quit)
## aborts the process at pool shutdown (heap corruption / SIGSEGV in
## pthread_mutex_lock, exit 134 — bisected 2026-12-20). Tasks therefore
## use named bound callables (never lambdas), completed ids are reaped in
## _process, and _exit_tree drains whatever is still in flight.
var _task_ids: Array[int] = []
var _pending_draw := {}  # job_name -> draw Callable awaiting cache verdict
var _view_size := Vector2.ZERO  # size in current draw space (bake-aware)
var _pos_scale := 0.55          # world->draw-space scale for positions
var _bake_mode := false
var _bake_xform := Transform2D.IDENTITY


class _Baker:
	extends Control
	var job: Callable

	func _draw() -> void:
		if job.is_valid():
			job.call(self)


## Lane 8 hook: see HILLSHADE HOOK note above. Safe to call any time;
## rebakes the world layers with hillshade/contours included.
func set_height_sampler(sampler: Callable) -> void:
	height_sampler = sampler
	_tex_world = null
	_tex_world_mini = null
	_ensure_bakes()
	queue_redraw()


## Lane 8 wiring: if scripts/terrain.gd is present with its static
## height(x, z) API, adopt it automatically (no main.gd change needed).
## Any failure leaves the sampler unset and the map bakes without
## hillshade, exactly as before terrain existed.
func _auto_height_sampler() -> void:
	if height_sampler.is_valid():
		return
	if not ResourceLoader.exists("res://scripts/terrain.gd"):
		return
	var terrain = load("res://scripts/terrain.gd")
	if terrain == null or not terrain.has_method("height"):
		return
	height_sampler = func(w: Vector2) -> float:
		return float(terrain.height(w.x, w.y))

func _ensure_bakes() -> void:
	_auto_height_sampler()
	if _bake_owner == null or not is_instance_valid(_bake_owner):
		var bake_node = get_script().new()
		bake_node._is_bake_owner = true
		_bake_owner = bake_node
		add_child(bake_node)
		bake_node.visible = false
		bake_node.mouse_filter = MOUSE_FILTER_IGNORE
	_bake_owner._queue_all(mode, size)


## B3: call on first full-map open. Until then the procedural fallback
## draws the full map correctly; the bake lands seconds later.
func request_world_bake() -> void:
	if _world_requested:
		return
	_world_requested = true
	_ensure_bakes()
	queue_redraw()


var _idle_bake_t := 0.0


func _process(delta: float) -> void:
	if not _is_bake_owner:
		return
	_reap_tasks()
	# Bake owner only: start the deferred world bake after 25 s so a
	# player who never opens the map still gets it before they do,
	# without competing with boot/first-play frames.
	if _world_requested:
		return
	_idle_bake_t += delta
	if _idle_bake_t >= 25.0:
		request_world_bake()


func _exit_tree() -> void:
	# Drain in-flight worker tasks before teardown (see _task_ids note):
	# quitting with a cache load / PNG save still running aborts at
	# WorkerThreadPool shutdown, and waiting also guarantees the disk
	# cache file is fully written instead of truncated.
	if _is_bake_owner:
		for task_id in _task_ids:
			WorkerThreadPool.wait_for_task_completion(task_id)
		_task_ids.clear()


func _add_task(callable: Callable) -> void:
	_task_ids.append(WorkerThreadPool.add_task(callable))


func _reap_tasks() -> void:
	# wait_for_task_completion on an already-completed task returns
	# immediately and releases the task; is_task_completed alone does
	# NOT (polling without waiting still aborted at exit).
	for i in range(_task_ids.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_task_ids[i]):
			WorkerThreadPool.wait_for_task_completion(_task_ids[i])
			_task_ids.remove_at(i)


static func _cache_path(store: String) -> String:
	# ":" (sprite:town) is illegal in Windows filenames; "_" it.
	return "user://map_cache/%s_v%d.png" % [
		store.replace(":", "_"), BAKE_CACHE_VERSION]


func _queue_job(job_name: String, tex_size: Vector2i, transparent: bool,
		mipmaps: bool, store: String, draw_fn: Callable) -> void:
	if _queued.has(job_name):
		return
	# Disk cache first for every store (size-keyed where the bake size
	# can vary: disc/rings/parch/furn). A hit never touches a
	# SubViewport or waits on game frames.
	if not _cache_tried.has(store):
		_cache_tried[store] = true
		if FileAccess.file_exists(_cache_path(store)):
			_queued[job_name] = true
			_pending_draw[job_name] = draw_fn
			_add_task(Callable(self, "_cache_load_worker").bind(
				store, job_name, tex_size, transparent, mipmaps))
			return
	_queued[job_name] = true
	_job_queue.append({"name": job_name, "size": tex_size,
		"transparent": transparent, "mipmaps": mipmaps, "store": store,
		"draw": draw_fn})
	_process_queue()


func _queue_all(for_mode: String, sz: Vector2) -> void:
	if _tex_world_mini == null:
		_queue_job("world_mini", MINI_TEX, true, true, "world_mini",
			func(ci: CanvasItem) -> void: _bake_world(ci, false))
	var disc_sz := sz if for_mode == "minimap" else Vector2(200, 200)
	var disc_tex := Vector2i(disc_sz * SS)
	if _tex_disc == null:
		_queue_job("disc", disc_tex, true, false,
			"disc_%dx%d" % [disc_tex.x, disc_tex.y],
			func(ci: CanvasItem) -> void: _bake_disc(ci, disc_sz, false))
	if _tex_rings == null:
		_queue_job("rings", disc_tex, true, false,
			"rings_%dx%d" % [disc_tex.x, disc_tex.y],
			func(ci: CanvasItem) -> void: _bake_disc(ci, disc_sz, true))
	# Full-map icon sprites: deferred with the world bake (first
	# map-open or 25 s idle). The minimap never draws them.
	if _world_requested:
		for kind in ["town", "farm", "forest", "mill", "palace", "gate",
				"tree", "temple", "tower", "ruin", "waypoint"]:
			if not _sprites.has(kind):
				var k: String = kind
				_queue_job("sprite:" + k, Vector2i(384, 384), true, true,
					"sprite:" + k,
					func(ci: CanvasItem) -> void: _bake_icon_sprite(ci, k))
	for kind in ["enemy", "loot"]:
		if not _sprites.has(kind):
			var k: String = kind
			_queue_job("sprite:" + k, Vector2i(192, 192), true, true,
				"sprite:" + k,
				func(ci: CanvasItem) -> void: _bake_mark_sprite(ci, k))
	if _world_requested and _tex_world == null:
		_queue_job("world", WORLD_TEX, true, true, "world",
			func(ci: CanvasItem) -> void: _bake_world(ci, true))
	if for_mode == "full" and sz.x > 0.0 and _world_requested:
		var want := Vector2i(sz * SS)
		if _tex_parch == null or Vector2i(_tex_parch.get_size()) != want:
			_queue_job("parch:%dx%d" % [want.x, want.y], want, false,
				false, "parch_%dx%d" % [want.x, want.y],
				func(ci: CanvasItem) -> void: _bake_parchment(ci, sz))
		if _tex_furn == null or Vector2i(_tex_furn.get_size()) != want:
			_queue_job("furn:%dx%d" % [want.x, want.y], want, true,
				false, "furn_%dx%d" % [want.x, want.y],
				func(ci: CanvasItem) -> void: _bake_furniture(ci, sz))


func _process_queue() -> void:
	if _processing:
		return
	_processing = true
	while not _job_queue.is_empty():
		var job: Dictionary = _job_queue.pop_front()
		var t0 := Time.get_ticks_msec()
		var vp := SubViewport.new()
		vp.size = job.size
		vp.transparent_bg = job.transparent
		# B3: UPDATE_ONCE (was ALWAYS: a 4096px viewport re-rendering
		# every frame until the job finished, competing with the game).
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		vp.gui_disable_input = true
		var baker := _Baker.new()
		baker.job = job.draw
		baker.size = Vector2(job.size)
		baker.mouse_filter = MOUSE_FILTER_IGNORE
		vp.add_child(baker)
		add_child(vp)
		baker.queue_redraw()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		vp.queue_free()
		_queued.erase(job.name)
		if img != null and not img.is_empty():
			if job.mipmaps:
				img.generate_mipmaps()
			_store_tex(job.store, ImageTexture.create_from_image(img))
			print("[map-bake] ", job.name, " ", job.size, " ",
				Time.get_ticks_msec() - t0, "ms")
			# Disk-cache every store on a worker: PNG encode (up to
			# a 4096px image) must not hitch the main thread. Next
			# boot loads it instead of rebaking (see _queue_job).
			var img_copy := img.duplicate() as Image
			var store_name := str(job.store)
			_add_task(Callable(self, "_cache_save_worker").bind(
				img_copy, store_name))
		_notify_instances()
	_processing = false


func _store_tex(store: String, tex: Texture2D) -> void:
	# disc/rings/parch/furn stores are size-keyed ("disc_300x300").
	if store == "world":
		_tex_world = tex
	elif store == "world_mini":
		_tex_world_mini = tex
	elif store.begins_with("parch"):
		_tex_parch = tex
	elif store.begins_with("furn"):
		_tex_furn = tex
	elif store.begins_with("disc"):
		_tex_disc = tex
	elif store.begins_with("rings"):
		_tex_rings = tex
	elif store.begins_with("sprite:"):
		_sprites[store.substr(7)] = tex


## Worker thread: load + mipmap the disk-cached bake. Named callable
## (never a lambda — see _task_ids note); result returns via deferred
## call so texture creation stays on the main thread.
func _cache_load_worker(store: String, job_name: String,
		tex_size: Vector2i, transparent: bool, mipmaps: bool) -> void:
	var img := Image.load_from_file(_cache_path(store))
	# Size must match the bake spec exactly: a stale/corrupt/wrong-size
	# cache file is a miss (rebake + overwrite), never a stretched or
	# blank texture. Mipmaps only where the bake asks for them.
	if img != null and not img.is_empty() \
			and img.get_size() == tex_size:
		if mipmaps:
			img.generate_mipmaps()
		call_deferred("_cache_loaded", store, job_name, img)
	else:
		call_deferred("_cache_missed", store, job_name, tex_size,
			transparent, mipmaps)


## Worker thread: PNG-encode a finished bake into the disk cache.
func _cache_save_worker(img_copy: Image, store_name: String) -> void:
	DirAccess.make_dir_recursive_absolute("user://map_cache")
	img_copy.save_png(_cache_path(store_name))


func _cache_loaded(store: String, job_name: String, img: Image) -> void:
	_queued.erase(job_name)
	_pending_draw.erase(job_name)
	_store_tex(store, ImageTexture.create_from_image(img))
	print("[map-bake] cache hit ", store, " ", img.get_size())
	_notify_instances()


func _cache_missed(store: String, job_name: String, tex_size: Vector2i,
		transparent: bool, mipmaps: bool) -> void:
	_queued.erase(job_name)
	var draw_fn: Callable = _pending_draw.get(job_name, Callable())
	_pending_draw.erase(job_name)
	if draw_fn.is_valid():
		_queue_job(job_name, tex_size, transparent, mipmaps, store,
			draw_fn)


func _notify_instances() -> void:
	var alive: Array = []
	for inst in _instances:
		if is_instance_valid(inst):
			alive.append(inst)
			inst.queue_redraw()
	_instances = alive


func _bake_setup(ci: CanvasItem, view: Vector2, k: float) -> void:
	_bake_mode = true
	_view_size = view
	center = WORLD_RECT.get_center()
	map_scale = REF_SCALE
	_pos_scale = REF_SCALE
	_bake_xform = Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO)
	ci.draw_set_transform_matrix(_bake_xform)


func _bake_done(ci: CanvasItem) -> void:
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	_bake_xform = Transform2D.IDENTITY
	_bake_mode = false


func _bake_world(ci: CanvasItem, with_names: bool) -> void:
	var tex := WORLD_TEX if with_names else MINI_TEX
	var k := WORLD_K if with_names else MINI_K
	_bake_setup(ci, Vector2(tex) / k, k)
	_draw_terrain(ci)
	if with_names:
		_draw_region_names(ci)
	_bake_done(ci)


func _bake_parchment(ci: CanvasItem, sz: Vector2) -> void:
	_bake_setup(ci, sz, SS)
	_draw_parchment(ci, Rect2(Vector2.ZERO, sz))
	_bake_done(ci)


func _bake_furniture(ci: CanvasItem, sz: Vector2) -> void:
	_bake_setup(ci, sz, SS)
	_draw_furniture(ci)
	_bake_done(ci)


func _bake_disc(ci: CanvasItem, sz: Vector2, rings: bool) -> void:
	_bake_setup(ci, sz, SS)
	if rings:
		_draw_minimap_rings(ci, sz * 0.5, sz.x * 0.5 - 3.0)
	else:
		_draw_minimap_disc(ci, sz * 0.5, sz.x * 0.5 - 3.0)
	_bake_done(ci)


func _bake_icon_sprite(ci: CanvasItem, kind: String) -> void:
	_bake_setup(ci, Vector2(96, 96), 4.0)
	_draw_icon(ci, kind, Vector2(48, 64))
	_bake_done(ci)


func _bake_mark_sprite(ci: CanvasItem, kind: String) -> void:
	_bake_setup(ci, Vector2(48, 48), 4.0)
	if kind == "enemy":
		_draw_enemy_mark(ci, Vector2(24, 24), 10.0)
	else:
		_draw_loot_mark(ci, Vector2(24, 24), 10.0)
	_bake_done(ci)


## Hillshade + contours from the Lane 8 height sampler. Bake-time only
## (called from _draw_terrain); no-op until set_height_sampler() is fed.
func _draw_hillshade(ci: CanvasItem) -> void:
	if not _bake_mode or not height_sampler.is_valid():
		return
	var step := 12.0
	var nx := int(WORLD_RECT.size.x / step) + 1
	var ny := int(WORLD_RECT.size.y / step) + 1
	var h := PackedFloat32Array()
	h.resize(nx * ny)
	var h_min := INF
	var h_max := -INF
	for gy in ny:
		for gx in nx:
			var w := WORLD_RECT.position + Vector2(gx * step, gy * step)
			var v := float(height_sampler.call(w))
			h[gy * nx + gx] = v
			h_min = minf(h_min, v)
			h_max = maxf(h_max, v)
	if h_max - h_min < 0.01:
		return
	# NW-light shading: slopes facing the light warm up, away slopes cool.
	var cell := step * _pos_scale
	for gy in range(1, ny - 1):
		for gx in range(1, nx - 1):
			var dzdx := (h[gy * nx + gx + 1] - h[gy * nx + gx - 1]) \
				/ (2.0 * step)
			var dzdy := (h[(gy + 1) * nx + gx] - h[(gy - 1) * nx + gx]) \
				/ (2.0 * step)
			var shade := clampf((-dzdx - dzdy) * 3.0, -1.0, 1.0)
			if absf(shade) < 0.04:
				continue
			var w := WORLD_RECT.position + Vector2(gx * step, gy * step)
			var col := Color(0.98, 0.90, 0.70, shade * 0.25) if shade > 0.0 \
				else Color(0.30, 0.26, 0.34, -shade * 0.28)
			ci.draw_rect(Rect2(_w2s(w) - Vector2(cell, cell) * 0.5,
				Vector2(cell, cell) * 1.05), col)
	# Contour lines (marching squares) in soft ink.
	var ink := Color(0.42, 0.32, 0.18, 0.38)
	var level := ceilf(h_min / CONTOUR_INTERVAL) * CONTOUR_INTERVAL
	while level < h_max:
		for gy in ny - 1:
			for gx in nx - 1:
				var corners := [h[gy * nx + gx], h[gy * nx + gx + 1],
					h[(gy + 1) * nx + gx + 1], h[(gy + 1) * nx + gx]]
				var pts: Array = []
				for e in 4:
					var a: float = corners[e]
					var b: float = corners[(e + 1) % 4]
					if (a - level) * (b - level) < 0.0:
						var t := (level - a) / (b - a)
						var pa := Vector2(gx + [0, 1, 1, 0][e],
							gy + [0, 0, 1, 1][e]) * step
						var pb := Vector2(gx + [1, 1, 0, 0][e],
							gy + [0, 1, 1, 0][e]) * step
						pts.append(_w2s(WORLD_RECT.position
							+ pa.lerp(pb, t)))
				if pts.size() >= 2:
					ci.draw_line(pts[0], pts[1], ink, 1.0, true)
					if pts.size() == 4:
						ci.draw_line(pts[2], pts[3], ink, 1.0, true)
		level += CONTOUR_INTERVAL


func _blit_world(tex: Texture2D) -> void:
	var d_pos := size * 0.5 + (WORLD_RECT.position - center) * map_scale
	var dest := Rect2(d_pos, WORLD_RECT.size * map_scale).intersection(
		Rect2(Vector2.ZERO, size))
	if dest.size.x <= 0.0 or dest.size.y <= 0.0:
		return
	var sb := tex.get_size().x / WORLD_RECT.size.x
	var src := Rect2((dest.position - d_pos) / map_scale * sb,
		dest.size / map_scale * sb)
	draw_texture_rect_region(tex, dest, src)


func _blit_icon(kind: String, p: Vector2) -> void:
	var tex: Texture2D = _sprites.get(kind)
	if tex == null:
		_draw_icon(self, kind, p)
		return
	var f := clampf(30.0 * map_scale, 13.0, 26.0) / 16.5
	draw_texture_rect(tex, Rect2(p - Vector2(48, 64) * f,
		Vector2(96, 96) * f), false)


func _blit_mark(kind: String, p: Vector2, s: float) -> void:
	var tex: Texture2D = _sprites.get(kind)
	if tex == null:
		if kind == "enemy":
			_draw_enemy_mark(self, p, s)
		else:
			_draw_loot_mark(self, p, s)
		return
	var f := s / 10.0
	draw_texture_rect(tex, Rect2(p - Vector2(24, 24) * f,
		Vector2(48, 48) * f), false)


func _draw_full_baked() -> void:
	if Vector2i(_tex_parch.get_size()) != Vector2i(size * SS):
		_ensure_bakes()  # size changed: rebake, stretch meanwhile
	draw_texture_rect(_tex_parch, Rect2(Vector2.ZERO, size), false)
	_blit_world(_tex_world)
	for pt in points:
		if pt.kind in ["enemy", "loot"]:
			continue
		var p := _w2s(pt.w)
		if _on_screen(p, 50.0):
			_blit_icon(pt.kind, p)
	_draw_labels()
	draw_texture_rect(_tex_furn, Rect2(Vector2.ZERO, size), false)
	_draw_scale_bar(self)


# Canvas mark batching: accumulate quads/polys into one ArrayMesh
# per texture (or vertex-coloured) and draw_mesh once.
func _new_batch() -> Dictionary:
	return {"verts": PackedVector2Array(), "uvs": PackedVector2Array(),
		"cols": PackedColorArray(), "index": PackedInt32Array()}


func _batch_vert(batch: Dictionary, v: Vector2, uv: Vector2,
		col: Color) -> int:
	var verts: PackedVector2Array = batch.verts
	var uvs: PackedVector2Array = batch.uvs
	var cols: PackedColorArray = batch.cols
	verts.append(v)
	uvs.append(uv)
	cols.append(col)
	batch.verts = verts
	batch.uvs = uvs
	batch.cols = cols
	return verts.size() - 1


func _batch_tri(batch: Dictionary, a: int, b: int, c: int) -> void:
	var index: PackedInt32Array = batch.index
	index.append_array(PackedInt32Array([a, b, c]))
	batch.index = index


func _batch_quad(batch: Dictionary, rect: Rect2) -> void:
	var a := _batch_vert(batch, rect.position, Vector2.ZERO, Color.WHITE)
	var b := _batch_vert(batch, rect.position + Vector2(rect.size.x, 0),
		Vector2.RIGHT, Color.WHITE)
	var c := _batch_vert(batch, rect.position + rect.size,
		Vector2.ONE, Color.WHITE)
	var d := _batch_vert(batch, rect.position + Vector2(0, rect.size.y),
		Vector2.DOWN, Color.WHITE)
	_batch_tri(batch, a, b, c)
	_batch_tri(batch, a, c, d)


func _batch_poly(batch: Dictionary, poly: PackedVector2Array,
		col: Color) -> void:
	if poly.size() < 3:
		return
	var first := _batch_vert(batch, poly[0], Vector2.ZERO, col)
	var prev := _batch_vert(batch, poly[1], Vector2.ZERO, col)
	for i in range(2, poly.size()):
		var cur := _batch_vert(batch, poly[i], Vector2.ZERO, col)
		_batch_tri(batch, first, prev, cur)
		prev = cur


func _batch_circle(batch: Dictionary, centre: Vector2, radius: float,
		col: Color) -> void:
	var poly := PackedVector2Array()
	for i in 16:
		var a := TAU * float(i) / 16.0
		poly.append(centre + Vector2(cos(a), sin(a)) * radius)
	_batch_poly(batch, poly, col)


func _batch_ring(batch: Dictionary, centre: Vector2, radius: float,
		width: float, col: Color) -> void:
	var inner := radius - width * 0.5
	var outer := radius + width * 0.5
	var prev_in := -1
	var prev_out := -1
	for i in 19:
		var a := TAU * float(i % 18) / 18.0
		var dir := Vector2(cos(a), sin(a))
		var vi := _batch_vert(batch, centre + dir * inner,
			Vector2.ZERO, col)
		var vo := _batch_vert(batch, centre + dir * outer,
			Vector2.ZERO, col)
		if prev_in >= 0:
			_batch_tri(batch, prev_in, prev_out, vo)
			_batch_tri(batch, prev_in, vo, vi)
		prev_in = vi
		prev_out = vo


## Meshes handed to draw_mesh must stay alive until the next redraw:
## the canvas item keeps only the RID, so a local ArrayMesh is freed
## when _draw returns and the renderer then spams "Parameter mesh is
## null" every frame (QA sweep 2026-12-20, 2/frame from minimap
## batches; marks also never rendered). Cleared at _draw start.
var _live_batch_meshes: Array = []


func _flush_batch(batch: Dictionary, tex: Texture2D) -> void:
	if (batch.index as PackedInt32Array).is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = batch.verts
	arrays[Mesh.ARRAY_TEX_UV] = batch.uvs
	arrays[Mesh.ARRAY_COLOR] = batch.cols
	arrays[Mesh.ARRAY_INDEX] = batch.index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_live_batch_meshes.append(mesh)
	draw_mesh(mesh, tex)


## Dashed route line player -> mark (full map + minimap, clamped).
func _draw_route() -> void:
	if waypoint == Vector2.INF:
		return
	var a := _w2s(player_pos)
	var b := _w2s(waypoint)
	if mode == "minimap":
		var c := size * 0.5
		b = c + (b - c).limit_length(size.x * 0.5 - 14.0)
		a = c
	var total := a.distance_to(b)
	if total < 4.0:
		return
	var dir := (b - a) / total
	var d := 0.0
	while d < total:
		var e := minf(d + 10.0, total)
		draw_line(a + dir * d, a + dir * e, Color(0.1, 0.85, 0.9, 0.95), 3.5)
		d += 17.0
	draw_circle(b, 7.0, Color(0.1, 0.85, 0.9))
	draw_circle(b, 3.0, Color.WHITE)


func _draw_minimap_baked() -> void:
	var c := size * 0.5
	var r := size.x * 0.5 - 3.0
	draw_texture_rect(_tex_disc, Rect2(Vector2.ZERO, size), false)
	# Circular world blit: 48-gon with world-mapped UVs.
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	for i in 49:
		var a := TAU * float(i) / 48.0
		var sp := c + Vector2(cos(a), sin(a)) * (r - 4.0)
		pts.append(sp)
		var w := center + (sp - c) / map_scale
		uvs.append((w - WORLD_RECT.position) / WORLD_RECT.size)
		cols.append(Color.WHITE)
	draw_polygon(pts, cols, uvs, _tex_world_mini)
	# Perf round 4: batch marks into 3 meshes (coloured diamonds/
	# gates, loot sprites, enemy sprites) instead of 1-2 canvas
	# draws per point (~30-50 points clamped to the rim).
	var batch_col := _new_batch()
	var batch_loot := _new_batch()
	var batch_enemy := _new_batch()
	for pt in points:
		var p := _w2s(pt.w)
		var clamped := c + (p - c).limit_length(r - 13.0)
		match pt.kind:
			"enemy":
				if _sprites.get("enemy") != null:
					var f := 5.0 / 10.0
					_batch_quad(batch_enemy, Rect2(
						clamped - Vector2(24, 24) * f,
						Vector2(48, 48) * f))
				else:
					_blit_mark("enemy", clamped, 5.0)
			"loot":
				if _sprites.get("loot") != null:
					var f := 3.8 / 10.0
					_batch_quad(batch_loot, Rect2(
						clamped - Vector2(24, 24) * f,
						Vector2(48, 48) * f))
				else:
					_blit_mark("loot", clamped, 3.8)
			"waypoint":
				var d := 7.0
				_batch_poly(batch_col, PackedVector2Array([
					clamped + Vector2(0, -d), clamped + Vector2(d * 0.6, 0),
					clamped + Vector2(0, d), clamped + Vector2(-d * 0.6, 0)]),
					Color(0.08, 0.62, 0.62))
			"gate":
				_batch_ring(batch_col, clamped, 6.0, 2.4,
					Color(0.20, 0.45, 0.75))
				_batch_circle(batch_col, clamped, 2.6,
					Color(0.35, 0.65, 1.0))
			_:
				var d := 6.0
				_batch_poly(batch_col, PackedVector2Array([
					clamped + Vector2(0, -d), clamped + Vector2(d, 0),
					clamped + Vector2(0, d), clamped + Vector2(-d, 0)]),
					Color(0.55, 0.38, 0.14))
				_batch_circle(batch_col, clamped, 2.0,
					Color(0.95, 0.85, 0.55))
	_flush_batch(batch_col, null)
	_flush_batch(batch_loot, _sprites.get("loot"))
	_flush_batch(batch_enemy, _sprites.get("enemy"))
	var arrow := PackedVector2Array([Vector2(0, -13), Vector2(8, 9),
		Vector2(0, 4), Vector2(-8, 9)])
	var rotated := PackedVector2Array()
	for v in arrow:
		rotated.append(c + v.rotated(facing))
	draw_colored_polygon(rotated, Color(0.96, 0.92, 0.80))
	draw_polyline(PackedVector2Array([rotated[0], rotated[1], rotated[2],
		rotated[3], rotated[0]]), Color(0.35, 0.22, 0.10), 1.6, true)
	if _tex_rings != null:
		draw_texture_rect(_tex_rings, Rect2(Vector2.ZERO, size), false)
	else:
		_draw_minimap_rings(self, c, r)


const UiKitRef = preload("res://scripts/ui_kit.gd")

var _font: Font          # body sans (legend/scale)
var _title_font: Font    # Cinzel display serif (cartouche, compass N, YOU)
var _serif_font: Font    # IM Fell English (settlement + region labels)
var _serif_italic: Font
# Seeded cartography data, generated ONCE and shared by minimap,
# full map and bake owner (was regenerated per instance at boot).
# Read-only after _generate_terrain().
static var _terrain_ready := false
static var _forest: Array = []  # Vector3(x, z, hash)
static var _peaks: Array = []  # Vector3(x, z, size)
static var _hills: Array = []
static var _speckles: Array = []
static var _stains: Array = []
static var _grain: Array = []  # paper grain, rect-relative Vector3(x, y, hash)
static var _fibers: Array = []  # paper fibres, rect-relative
static var _hatch: Array = []  # forest-floor hatching, world Vector3(x, z, hash)
static var _washes: Array = []  # {poly:PackedVector2Array, color:Color}
static var _fields: Array = []  # {poly, color}

const INK := Color(0.23, 0.16, 0.09)
const INK_SOFT := Color(0.35, 0.25, 0.14)
const PARCH := Color(0.82, 0.71, 0.52)
const SETTLEMENTS := [Vector2(0, 16), Vector2(195, 155), Vector2(-265, -195),
	Vector2(335, -275), Vector2(-430, 330), Vector2(0, -66)]
const RIVER := [Vector2(820, -600), Vector2(680, -500), Vector2(560, -430),
	Vector2(450, -360), Vector2(360, -300), Vector2(335, -272),
	Vector2(380, -205), Vector2(455, -140), Vector2(520, -70),
	Vector2(565, -5), Vector2(640, 80), Vector2(760, 190), Vector2(850, 300)]
const ROADS := [
	[Vector2(0, 16), Vector2(195, 155), Vector2(105, 70)],
	[Vector2(0, 16), Vector2(-265, -195), Vector2(-150, -70)],
	[Vector2(0, 16), Vector2(335, -275), Vector2(190, -150)],
	[Vector2(0, 16), Vector2(-430, 330), Vector2(-240, 215)],
	[Vector2(195, 155), Vector2(335, -275), Vector2(300, -60)],
	[Vector2(0, 16), Vector2(0, -66), Vector2(14, -28)],
	[Vector2(-265, -195), Vector2(-430, 330), Vector2(-395, 60)],
]


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_font = UiKitRef.body_font()
	_title_font = UiKitRef.title_font(700)
	_serif_font = UiKitRef.serif_font()
	_serif_italic = UiKitRef.serif_font(true)
	_generate_terrain()
	if _is_bake_owner:
		return
	_instances.append(self)
	_ensure_bakes()


func _hash01(n: float) -> float:
	var s := sin(n * 127.1 + 311.7) * 43758.5453
	return s - floor(s)


func _generate_terrain() -> void:
	if _terrain_ready:
		return
	_terrain_ready = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261219
	# Painted biome washes: irregular jittered ellipses (world-anchored).
	var wash_specs := [
		[Vector2(-300, -260), Vector2(430, 300), Color(0.45, 0.50, 0.34, 0.46)],
		[Vector2(-40, 60), Vector2(460, 330), Color(0.60, 0.62, 0.42, 0.38)],
		[Vector2(430, 300), Vector2(470, 340), Color(0.72, 0.60, 0.40, 0.42)],
		[Vector2(230, 190), Vector2(280, 210), Color(0.78, 0.67, 0.40, 0.40)],
		[Vector2(-450, 330), Vector2(330, 270), Color(0.55, 0.58, 0.40, 0.40)],
		[Vector2(560, -380), Vector2(360, 280), Color(0.54, 0.50, 0.52, 0.30)],
		[Vector2(120, -470), Vector2(420, 240), Color(0.50, 0.54, 0.42, 0.36)],
		[Vector2(-620, 40), Vector2(300, 420), Color(0.52, 0.56, 0.40, 0.34)],
	]
	for spec in wash_specs:
		for layer in 3:
			var shrink := 1.0 - layer * 0.22
			var poly := PackedVector2Array()
			var steps := 26
			for i in steps:
				var a := TAU * float(i) / steps
				var jitter := 0.78 + _hash01(spec[0].x + i * 7.3 + layer * 31.0) * 0.42
				poly.append(spec[0] + Vector2(cos(a) * spec[1].x,
					sin(a) * spec[1].y) * shrink * jitter)
			var c: Color = spec[2]
			c.a *= 0.55 if layer == 0 else 0.75
			_washes.append({"poly": poly, "color": c})
	# Dense forest clusters (the references are packed with tree glyphs).
	var clusters := [
		[Vector2(-265, -210), 185.0, 300], [Vector2(-90, -430), 210.0, 240],
		[Vector2(150, -360), 170.0, 190], [Vector2(-560, -120), 190.0, 200],
		[Vector2(-520, 180), 170.0, 150], [Vector2(620, 330), 230.0, 190],
		[Vector2(90, 430), 240.0, 170], [Vector2(-150, -350), 130.0, 150],
		[Vector2(480, -520), 200.0, 130], [Vector2(-40, -180), 150.0, 110],
	]
	for cl in clusters:
		for i in cl[2]:
			var a := rng.randf() * TAU
			var r: float = sqrt(rng.randf()) * float(cl[1])
			var p: Vector2 = cl[0] + Vector2(cos(a), sin(a) * 0.82) * r
			if _near_settlement(p, 58.0) or _near_road(p, 17.0) \
					or _near_river(p, 26.0):
				continue
			_forest.append(Vector3(p.x, p.y, rng.randf()))
	for i in 260:
		var p := Vector2(rng.randf_range(-820, 880), rng.randf_range(-680, 680))
		if _near_settlement(p, 62.0) or _near_road(p, 18.0) or _near_river(p, 28.0):
			continue
		_forest.append(Vector3(p.x, p.y, rng.randf()))
	# Mountain ranges: chains of peaks.
	var ranges := [
		[Vector2(-760, -560), Vector2(240, -620)], [Vector2(300, -600), Vector2(820, -480)],
		[Vector2(700, -260), Vector2(860, 60)], [Vector2(-780, 520), Vector2(-180, 620)],
		[Vector2(240, 600), Vector2(820, 520)], [Vector2(-800, -300), Vector2(-720, 240)],
		[Vector2(-520, -470), Vector2(-300, -560)],
	]
	for rg in ranges:
		var length: float = rg[0].distance_to(rg[1])
		var count := int(length / 46.0)
		for i in count + 1:
			var t := float(i) / maxf(1.0, float(count))
			var p: Vector2 = rg[0].lerp(rg[1], t)
			p += Vector2(rng.randf_range(-16, 16), rng.randf_range(-20, 20))
			if _near_settlement(p, 70.0):
				continue
			_peaks.append(Vector3(p.x, p.y, rng.randf_range(0.75, 1.35)))
			if rng.randf() < 0.65:
				_peaks.append(Vector3(p.x + rng.randf_range(-34, 34),
					p.y + rng.randf_range(18, 44), rng.randf_range(0.5, 0.85)))
	# Rolling hills in the amber east/south.
	for i in 150:
		var p := Vector2(rng.randf_range(180, 860), rng.randf_range(60, 640))
		if _near_settlement(p, 60.0) or _near_road(p, 16.0):
			continue
		_hills.append(Vector3(p.x, p.y, rng.randf()))
	# Patchwork fields around Wheatmere.
	var field_colors := [Color(0.76, 0.64, 0.40, 0.42), Color(0.68, 0.60, 0.38, 0.42),
		Color(0.60, 0.61, 0.40, 0.42), Color(0.80, 0.70, 0.46, 0.42)]
	for gx in range(-3, 4):
		for gz in range(-3, 4):
			if gx == 0 and gz == 0:
				continue
			var c := Vector2(195, 155) + Vector2(gx * 62.0, gz * 52.0)
			var rot := 0.18
			var hw := 25.0
			var hh := 20.0
			var poly := PackedVector2Array()
			for corner in [Vector2(-hw, -hh), Vector2(hw, -hh),
					Vector2(hw, hh), Vector2(-hw, hh)]:
				poly.append(c + corner.rotated(rot))
			_fields.append({"poly": poly,
				"color": field_colors[abs(gx * 3 + gz) % 4]})
	for i in 900:
		_speckles.append(Vector3(rng.randf_range(-850, 900),
			rng.randf_range(-700, 700), rng.randf()))
	for i in 14:
		_stains.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(50, 150)))
	# Paper grain + fibres (rect-relative: the paper itself, pan-proof).
	for i in 2400:
		_grain.append(Vector3(rng.randf(), rng.randf(), rng.randf()))
	for i in 260:
		_fibers.append(Vector4(rng.randf(), rng.randf(),
			rng.randf() * TAU, rng.randf_range(4.0, 11.0)))
	# Forest-floor hatching: short ink strokes seeded from tree positions.
	for tree in _forest:
		if tree.z < 0.42:
			_hatch.append(Vector3(tree.x + rng.randf_range(-14, 14),
				tree.y + rng.randf_range(2, 16), rng.randf()))


func _near_settlement(p: Vector2, dist: float) -> bool:
	for s in SETTLEMENTS:
		if p.distance_to(s) < dist:
			return true
	return false


func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(0.001, ab.length_squared()), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _near_road(p: Vector2, dist: float) -> bool:
	for road in ROADS:
		if _seg_dist(p, road[0], road[1]) < dist:
			return true
	return false


func _near_river(p: Vector2, dist: float) -> bool:
	for i in RIVER.size() - 1:
		if _seg_dist(p, RIVER[i], RIVER[i + 1]) < dist:
			return true
	return false


func _w2s(w: Vector2) -> Vector2:
	return _view_size * 0.5 + (w - center) * _pos_scale


func _on_screen(p: Vector2, margin := 30.0) -> bool:
	return p.x > -margin and p.y > -margin and p.x < _view_size.x + margin \
		and p.y < _view_size.y + margin


func _ensure_fonts() -> void:
	if not _font:
		_font = UiKitRef.body_font()
		_title_font = UiKitRef.title_font(700)
		_serif_font = UiKitRef.serif_font()
		_serif_italic = UiKitRef.serif_font(true)


func _text(ci: CanvasItem, txt: String, pos: Vector2, font_size: int, color: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0,
		font: Font = null) -> void:
	_ensure_fonts()
	var f: Font = font if font else _font
	ci.draw_string_outline(f, pos + Vector2(1, 1), txt, align, width,
		font_size, 4, Color(0.94, 0.88, 0.72, 0.70))
	ci.draw_string(f, pos, txt, align, width, font_size, color)


func _text_w(txt: String, font_size: int, font: Font = null) -> float:
	_ensure_fonts()
	var f: Font = font if font else _font
	return f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1,
		font_size).x


## Letter-spaced text along a shallow arc (region names, batch13 style).
## bend > 0 curves up at the ends, < 0 sags; spacing adds px per glyph.
func _draw_curved_text(ci: CanvasItem, txt: String, centre: Vector2, font_size: int,
		color: Color, font: Font, bend := 26.0, spacing := 5.0,
		base_angle := 0.0) -> void:
	_ensure_fonts()
	var widths: Array = []
	var total := 0.0
	for i in txt.length():
		var w := _text_w(txt[i], font_size, font) + spacing
		widths.append(w)
		total += w
	total -= spacing
	var x := -total * 0.5
	for i in txt.length():
		var w: float = widths[i]
		var t := (x + w * 0.5) / maxf(1.0, total)  # -0.5..0.5
		var y := -bend * (0.25 - t * t) * 4.0 * 0.25
		var slope := bend * t * 2.0 / maxf(1.0, total) * 2.0
		var pos := centre + Vector2(x, y).rotated(base_angle)
		ci.draw_set_transform_matrix(_bake_xform
			* Transform2D(base_angle + atan(slope), pos))
		_text(ci, txt[i], Vector2.ZERO, font_size, color,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font)
		x += w
	ci.draw_set_transform_matrix(_bake_xform)


func _draw() -> void:
	_live_batch_meshes.clear()
	_view_size = size
	_pos_scale = map_scale
	_bake_mode = false
	_bake_xform = Transform2D.IDENTITY
	if mode == "minimap":
		if _tex_world_mini != null and _tex_disc != null:
			_draw_minimap_baked()
		else:
			_draw_minimap_procedural()
		_draw_route()
	else:
		if _tex_world != null and _tex_parch != null and _tex_furn != null:
			_draw_full_baked()
		else:
			_draw_full_procedural()
	_draw_route()


func _draw_parchment(ci: CanvasItem, rect: Rect2) -> void:
	ci.draw_rect(rect, PARCH)
	# Aged tonal bands + stains + vignette.
	for i in 6:
		var t := float(i) / 6.0
		ci.draw_rect(Rect2(rect.position + Vector2(0, rect.size.y * t),
			Vector2(rect.size.x, rect.size.y / 6.0 + 1)),
			Color(0.78 - t * 0.06, 0.66 - t * 0.05, 0.46 - t * 0.03, 0.35))
	for stain in _stains:
		var c := rect.position + Vector2(stain.x * rect.size.x,
			stain.y * rect.size.y)
		ci.draw_circle(c, stain.z, Color(0.66, 0.52, 0.33, 0.10))
		ci.draw_circle(c + Vector2(18, 10), stain.z * 0.6,
			Color(0.60, 0.46, 0.28, 0.08))
		# Darker tide-line ring at the stain edge (aged-paper look).
		ci.draw_arc(c, stain.z * 0.92, 0, TAU, 36,
			Color(0.55, 0.42, 0.24, 0.10), 2.0, true)
	# Paper grain: thousands of faint specks + short fibres.
	for g in _grain:
		var gp := rect.position + Vector2(g.x * rect.size.x,
			g.y * rect.size.y)
		var gc := Color(0.52, 0.42, 0.26, 0.05 + g.z * 0.07) if g.z < 0.7 \
			else Color(0.97, 0.92, 0.78, 0.06)
		ci.draw_rect(Rect2(gp, Vector2(1.4, 1.4)), gc)
	for fb in _fibers:
		var fp := rect.position + Vector2(fb.x * rect.size.x,
			fb.y * rect.size.y)
		ci.draw_line(fp, fp + Vector2(cos(fb.z), sin(fb.z)) * fb.w,
			Color(0.60, 0.49, 0.31, 0.10), 0.8, true)
	for i in 10:
		var a := 0.05 + float(i) * 0.012
		var inset := float(i) * 3.0
		ci.draw_rect(Rect2(rect.position + Vector2(inset, inset),
			rect.size - Vector2(inset, inset) * 2), Color(0.30, 0.20, 0.10, a),
			false, 3.0)


func _draw_terrain(ci: CanvasItem) -> void:
	# Biome washes.
	for wash in _washes:
		var poly := PackedVector2Array()
		for w in wash.poly:
			poly.append(_w2s(w))
		ci.draw_colored_polygon(poly, wash.color)
	_draw_hillshade(ci)
	# Fields.
	for field in _fields:
		var poly := PackedVector2Array()
		for w in field.poly:
			poly.append(_w2s(w))
		ci.draw_colored_polygon(poly, field.color)
		var outline := poly.duplicate()
		outline.append(poly[0])
		ci.draw_polyline(outline, Color(0.45, 0.36, 0.18, 0.55), 1.2, true)
	# Speckle / grass strokes.
	for sp in _speckles:
		var p := _w2s(Vector2(sp.x, sp.y))
		if not _on_screen(p, 4.0):
			continue
		var l: float = 3.0 + sp.z * 4.0
		ci.draw_line(p, p + Vector2(l * 0.4, -l),
			Color(0.40, 0.42, 0.22, 0.35), 1.0, true)
	# Hills: little inked arcs.
	for hill in _hills:
		var p := _w2s(Vector2(hill.x, hill.y))
		if not _on_screen(p):
			continue
		var r: float = clampf(26.0 * map_scale, 7.0, 17.0) * (0.7 + hill.z * 0.6)
		ci.draw_arc(p, r, PI * 1.08, PI * 1.92, 10,
			Color(0.48, 0.36, 0.20, 0.65), 1.4, true)
		ci.draw_arc(p + Vector2(r * 0.5, 2), r * 0.55, PI * 1.1, PI * 1.9, 8,
			Color(0.48, 0.36, 0.20, 0.45), 1.1, true)
		# Slope hatching on the shaded side of each hill.
		for hi in 3:
			var hx := p + Vector2(r * (0.25 + hi * 0.28), -r * 0.28)
			ci.draw_line(hx, hx + Vector2(r * 0.16, r * 0.30),
				Color(0.46, 0.35, 0.20, 0.40), 0.9, true)
	# Forest-floor hatching under the tree glyphs.
	for h in _hatch:
		var hp := _w2s(Vector2(h.x, h.y))
		if not _on_screen(hp, 6.0):
			continue
		var hl: float = 5.0 + h.z * 6.0
		var hc := Color(0.34, 0.36, 0.22, 0.30)
		ci.draw_line(hp, hp + Vector2(hl, -hl * 0.45), hc, 0.9, true)
		ci.draw_line(hp + Vector2(2, 2.5), hp + Vector2(2 + hl * 0.8,
			2.5 - hl * 0.36), hc, 0.9, true)
	# River + lake.
	_draw_river(ci)
	# Forest glyphs.
	var tree_s := clampf(17.0 * map_scale, 5.5, 14.0)
	for tree in _forest:
		var p := _w2s(Vector2(tree.x, tree.y))
		if not _on_screen(p):
			continue
		_draw_tree(ci, p, tree_s * (0.75 + tree.z * 0.55), tree.z)
	# Mountains.
	for peak in _peaks:
		var p := _w2s(Vector2(peak.x, peak.y))
		if not _on_screen(p, 40.0):
			continue
		_draw_peak(ci, p, clampf(44.0 * map_scale, 13.0, 34.0) * peak.z)
	# Roads over terrain, under icons.
	for road in ROADS:
		_draw_road(ci, road[0], road[1], road[2])


func _draw_tree(ci: CanvasItem, p: Vector2, s: float, h: float) -> void:
	var trunk := Color(0.32, 0.22, 0.12)
	ci.draw_line(p, p + Vector2(0, -s * 0.35), trunk, maxf(1.0, s * 0.12), true)
	if h < 0.55:
		# Pine: stacked inked triangles.
		var green := Color(0.28, 0.38, 0.27).lerp(Color(0.38, 0.46, 0.31), h)
		for layer in 3:
			var w := s * (0.62 - layer * 0.16)
			var base_y := p.y - s * (0.25 + layer * 0.30)
			var tri := PackedVector2Array([p + Vector2(-w, base_y - p.y),
				p + Vector2(w, base_y - p.y),
				p + Vector2(0, base_y - p.y - s * 0.55)])
			ci.draw_colored_polygon(tri, green)
			ci.draw_polyline(PackedVector2Array([tri[0], tri[2], tri[1]]),
				Color(0.20, 0.28, 0.20, 0.8), 1.0, true)
	else:
		# Round canopy with inked edge + highlight.
		var c := p + Vector2(0, -s * 0.72)
		var green := Color(0.37, 0.47, 0.32).lerp(Color(0.48, 0.54, 0.36), h)
		ci.draw_circle(c, s * 0.52, green)
		ci.draw_circle(c + Vector2(-s * 0.16, -s * 0.16), s * 0.34,
			green.lightened(0.18))
		ci.draw_arc(c, s * 0.52, 0, TAU, 18, Color(0.24, 0.33, 0.23, 0.75),
			1.1, true)


func _draw_peak(ci: CanvasItem, p: Vector2, s: float) -> void:
	var left := p + Vector2(-s * 0.62, 0)
	var right := p + Vector2(s * 0.62, 0)
	var top := p + Vector2(0, -s * 1.05)
	ci.draw_colored_polygon(PackedVector2Array([left, top, p]),
		Color(0.56, 0.50, 0.42))
	ci.draw_colored_polygon(PackedVector2Array([top, right, p]),
		Color(0.45, 0.39, 0.33))
	ci.draw_polyline(PackedVector2Array([left, top, right]),
		Color(0.25, 0.19, 0.13, 0.9), 1.4, true)
	# Snow cap.
	var cap_l := top.lerp(left, 0.30)
	var cap_r := top.lerp(right, 0.30)
	var cap_m := top + Vector2(0, s * 0.20)
	ci.draw_colored_polygon(PackedVector2Array([cap_l, top, cap_r, cap_m]),
		Color(0.96, 0.95, 0.90))
	# Hatch shading on both faces (denser on the shadow side).
	for i in 5:
		var t := 0.28 + i * 0.15
		var a := top.lerp(right, t)
		ci.draw_line(a, a + Vector2(-s * (0.10 + i * 0.035), s * 0.10),
			Color(0.28, 0.22, 0.16, 0.55), 1.0, true)
	for i in 3:
		var t := 0.4 + i * 0.2
		var a := top.lerp(left, t)
		ci.draw_line(a, a + Vector2(s * 0.10, s * 0.09),
			Color(0.34, 0.27, 0.19, 0.40), 0.9, true)
	# Scree strokes at the base.
	for i in 3:
		var bx := p + Vector2(-s * 0.4 + i * s * 0.4, s * 0.06)
		ci.draw_line(bx, bx + Vector2(s * 0.16, -s * 0.05),
			Color(0.36, 0.29, 0.20, 0.45), 0.9, true)


func _draw_river(ci: CanvasItem) -> void:
	var pts := PackedVector2Array()
	for w in RIVER:
		pts.append(_w2s(w))
	var bank_w := clampf(24.0 * map_scale, 7.0, 18.0)
	ci.draw_polyline(pts, Color(0.62, 0.55, 0.38), bank_w + 4.0, true)
	ci.draw_polyline(pts, Color(0.47, 0.58, 0.60), bank_w, true)
	ci.draw_polyline(pts, Color(0.64, 0.74, 0.75, 0.75), bank_w * 0.45, true)
	# Lake where the river widens (south-east of Millbrook).
	var lake_c := _w2s(Vector2(585, 25))
	if _on_screen(lake_c, 160.0):
		var lake := PackedVector2Array()
		for i in 22:
			var a := TAU * float(i) / 22.0
			var jitter := 0.82 + _hash01(i * 3.7) * 0.36
			lake.append(lake_c + Vector2(cos(a) * 95.0, sin(a) * 58.0)
				* _pos_scale * jitter * 1.6)
		ci.draw_colored_polygon(lake, Color(0.50, 0.61, 0.63))
		var outline := lake.duplicate()
		outline.append(lake[0])
		ci.draw_polyline(outline, Color(0.30, 0.45, 0.50, 0.8), 1.6, true)
		for wi in 5:
			var wp := lake_c + Vector2(-50 + wi * 26, -18 + (wi % 3) * 20) * _pos_scale
			ci.draw_arc(wp, 9.0 * _pos_scale + 3.0, PI * 1.15, PI * 1.85, 8,
				Color(0.85, 0.92, 0.92, 0.55), 1.3, true)
		_draw_ship(ci, lake_c + Vector2(10, 4), clampf(30.0 * map_scale, 12.0, 26.0))


func _draw_ship(ci: CanvasItem, p: Vector2, s: float) -> void:
	var hull := PackedVector2Array([p + Vector2(-s, 0), p + Vector2(s, 0),
		p + Vector2(s * 0.65, s * 0.42), p + Vector2(-s * 0.65, s * 0.42)])
	ci.draw_colored_polygon(hull, Color(0.36, 0.24, 0.14))
	ci.draw_line(p, p + Vector2(0, -s * 1.5), INK, 1.6, true)
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 1.5),
		p + Vector2(0, -s * 0.15), p + Vector2(s * 0.8, -s * 0.15)]),
		Color(0.94, 0.89, 0.76))
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 1.35),
		p + Vector2(0, -s * 0.2), p + Vector2(-s * 0.65, -s * 0.2)]),
		Color(0.88, 0.80, 0.64))


func _draw_road(ci: CanvasItem, a: Vector2, b: Vector2, ctrl: Vector2) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var t := float(i) / 32.0
		var w := a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t)
		pts.append(_w2s(w))
	var wdt := clampf(7.0 * map_scale, 2.4, 6.0)
	ci.draw_polyline(pts, Color(0.45, 0.33, 0.19, 0.85), wdt + 1.6, true)
	ci.draw_polyline(pts, Color(0.88, 0.78, 0.58), wdt, true)
	# Dashed centre line.
	for i in range(0, pts.size() - 1, 2):
		ci.draw_line(pts[i], pts[i + 1], Color(0.50, 0.38, 0.22, 0.8), 1.2, true)


func _draw_house_icon(ci: CanvasItem, p: Vector2, s: float, roof: Color) -> void:
	ci.draw_rect(Rect2(p + Vector2(-s * 0.55, -s * 0.45),
		Vector2(s * 1.1, s * 0.85)), Color(0.93, 0.87, 0.72))
	ci.draw_rect(Rect2(p + Vector2(-s * 0.55, -s * 0.45),
		Vector2(s * 1.1, s * 0.85)), INK_SOFT, false, 1.2)
	ci.draw_colored_polygon(PackedVector2Array([
		p + Vector2(-s * 0.72, -s * 0.42), p + Vector2(s * 0.72, -s * 0.42),
		p + Vector2(0, -s * 1.05)]), roof)
	ci.draw_rect(Rect2(p + Vector2(-s * 0.14, -s * 0.05),
		Vector2(s * 0.28, s * 0.45)), Color(0.36, 0.24, 0.14))


func _draw_icon(ci: CanvasItem, kind: String, p: Vector2) -> void:
	var s := clampf(30.0 * map_scale, 13.0, 26.0)
	match kind:
		"town", "farm", "forest", "mill":
			_draw_house_icon(ci, p + Vector2(-s * 0.55, s * 0.25), s * 0.8,
				Color(0.58, 0.34, 0.26))
			_draw_house_icon(ci, p + Vector2(s * 0.55, s * 0.3), s * 0.72,
				Color(0.52, 0.31, 0.24))
			_draw_house_icon(ci, p + Vector2(0, -s * 0.15), s,
				Color(0.61, 0.38, 0.28))
			if kind == "mill":
				for i in 4:
					var a := PI / 4.0 + i * PI / 2.0
					ci.draw_line(p + Vector2(s * 1.05, -s * 0.5),
						p + Vector2(s * 1.05, -s * 0.5)
						+ Vector2(cos(a), sin(a)) * s * 0.55, INK_SOFT, 1.6, true)
			if kind == "farm":
				ci.draw_line(p + Vector2(-s * 1.2, -s * 0.9),
					p + Vector2(-s * 1.2, s * 0.4), INK_SOFT, 2.0, true)
				for i in 4:
					var a := i * PI / 2.0 + 0.4
					ci.draw_line(p + Vector2(-s * 1.2, -s * 0.9),
						p + Vector2(-s * 1.2, -s * 0.9)
						+ Vector2(cos(a), sin(a)) * s * 0.6, INK_SOFT, 1.8, true)
		"palace":
			ci.draw_rect(Rect2(p + Vector2(-s * 1.35, -s * 0.55),
				Vector2(s * 2.7, s * 0.95)), Color(0.86, 0.80, 0.68))
			ci.draw_rect(Rect2(p + Vector2(-s * 1.35, -s * 0.55),
				Vector2(s * 2.7, s * 0.95)), INK_SOFT, false, 1.2)
			for dx in [-0.95, 0.0, 0.95]:
				var th := s * (1.9 if dx == 0.0 else 1.45)
				ci.draw_rect(Rect2(p + Vector2(dx * s - s * 0.34, -th),
					Vector2(s * 0.68, th + s * 0.4)),
					Color(0.90, 0.86, 0.76))
				ci.draw_rect(Rect2(p + Vector2(dx * s - s * 0.34, -th),
					Vector2(s * 0.68, th + s * 0.4)), INK_SOFT, false, 1.2)
				ci.draw_colored_polygon(PackedVector2Array([
					p + Vector2(dx * s - s * 0.48, -th),
					p + Vector2(dx * s + s * 0.48, -th),
					p + Vector2(dx * s, -th - s * 0.75)]),
					Color(0.30, 0.38, 0.55))
			ci.draw_colored_polygon(PackedVector2Array([
				p + Vector2(0, -s * 2.65), p + Vector2(s * 0.75, -s * 2.45),
				p + Vector2(0, -s * 2.25)]), Color(0.80, 0.22, 0.20))
		"gate":
			for dx in [-0.7, 0.7]:
				ci.draw_rect(Rect2(p + Vector2(dx * s - s * 0.26, -s * 1.35),
					Vector2(s * 0.52, s * 1.75)), Color(0.55, 0.52, 0.50))
				ci.draw_rect(Rect2(p + Vector2(dx * s - s * 0.26, -s * 1.35),
					Vector2(s * 0.52, s * 1.75)), INK, false, 1.2)
			ci.draw_arc(p + Vector2(0, -s * 0.35), s * 0.7, PI, TAU, 16,
				Color(0.35, 0.55, 0.75), 3.2, true)
			ci.draw_circle(p + Vector2(0, -s * 0.35), s * 0.30,
				Color(0.55, 0.80, 1.0, 0.75))
		"tree":
			ci.draw_line(p + Vector2(0, s * 0.5), p + Vector2(0, -s * 0.6),
				Color(0.36, 0.25, 0.14), 4.0, true)
			ci.draw_circle(p + Vector2(0, -s * 1.05), s * 0.85,
				Color(0.72, 0.58, 0.20))
			ci.draw_circle(p + Vector2(-s * 0.3, -s * 1.3), s * 0.55,
				Color(0.85, 0.68, 0.26))
			ci.draw_arc(p + Vector2(0, -s * 1.05), s * 0.85, 0, TAU, 22,
				Color(0.45, 0.35, 0.12, 0.8), 1.4, true)
		"temple":
			for dx in [-0.8, -0.27, 0.27, 0.8]:
				ci.draw_rect(Rect2(p + Vector2(dx * s - 2.5, -s * 0.8),
					Vector2(5, s * 1.2)), Color(0.92, 0.90, 0.82))
			ci.draw_colored_polygon(PackedVector2Array([
				p + Vector2(-s * 1.15, -s * 0.8), p + Vector2(s * 1.15, -s * 0.8),
				p + Vector2(0, -s * 1.5)]), Color(0.40, 0.55, 0.42))
			ci.draw_rect(Rect2(p + Vector2(-s * 1.15, s * 0.4),
				Vector2(s * 2.3, 4)), INK_SOFT)
		"tower", "ruin":
			ci.draw_rect(Rect2(p + Vector2(-s * 0.42, -s * 1.6),
				Vector2(s * 0.84, s * 2.0)), Color(0.62, 0.58, 0.54))
			ci.draw_rect(Rect2(p + Vector2(-s * 0.42, -s * 1.6),
				Vector2(s * 0.84, s * 2.0)), INK_SOFT, false, 1.2)
			for dx in [-0.42, -0.05, 0.32]:
				ci.draw_rect(Rect2(p + Vector2(dx * s, -s * 1.85),
					Vector2(s * 0.2, s * 0.28)), Color(0.62, 0.58, 0.54))
			if kind == "ruin":
				ci.draw_line(p + Vector2(-s * 0.42, -s * 1.6),
					p + Vector2(s * 0.42, -s * 0.7), INK, 1.6, true)
				_draw_house_icon(ci, p + Vector2(s * 1.05, s * 0.3), s * 0.7,
					Color(0.45, 0.40, 0.36))
		"waypoint":
			var d := s * 0.55
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -d),
				p + Vector2(d * 0.6, 0), p + Vector2(0, d),
				p + Vector2(-d * 0.6, 0)]), Color(0.22, 0.58, 0.58))
			ci.draw_arc(p, d * 1.25, 0, TAU, 24, Color(0.22, 0.58, 0.58, 0.7),
				1.6, true)
		_:
			ci.draw_circle(p, 5.0, INK)


func _draw_region_names(ci: CanvasItem) -> void:
	_ensure_fonts()
	# [name, world pos, bend px, rotation] — curved display lettering.
	var regions := [
		["THE VERDANT FIELDS", Vector2(-300, -95), 30.0, -0.05],
		["EMBERFALL HEARTLAND", Vector2(-30, 300), -22.0, 0.02],
		["THE AMBER WILDS", Vector2(470, 470), 26.0, -0.04],
		["THE GILDED SOUTH", Vector2(-430, 520), -20.0, 0.04],
		["SKY-RIVER REACH", Vector2(455, -455), 34.0, 0.20],
	]
	for region in regions:
		var p := _w2s(region[1])
		var fs := 18
		var w := _text_w(region[0], fs, _title_font) \
			+ float(region[0].length()) * 5.0
		if not _bake_mode and (p.x - w * 0.5 < 24.0 \
				or p.x + w * 0.5 > _view_size.x - 24.0 \
				or p.y < 96.0 or p.y > _view_size.y - 56.0):
			continue
		_draw_curved_text(ci, region[0], p, fs,
			Color(0.36, 0.27, 0.15, 0.66), _title_font, region[2], 5.0,
			region[3])


## Small ink skull: cranium, eye sockets, jaw teeth, crossed bones.
func _draw_enemy_mark(ci: CanvasItem, p: Vector2, s: float) -> void:
	var ink := Color(0.30, 0.14, 0.10, 0.92)
	var bone := Color(0.93, 0.87, 0.72, 0.95)
	# Crossed bones behind.
	ci.draw_line(p + Vector2(-s, s * 0.95), p + Vector2(s, s * 0.35), ink,
		1.6, true)
	ci.draw_line(p + Vector2(s, s * 0.95), p + Vector2(-s, s * 0.35), ink,
		1.6, true)
	# Cranium + jaw.
	ci.draw_circle(p + Vector2(0, -s * 0.25), s * 0.72, bone)
	ci.draw_arc(p + Vector2(0, -s * 0.25), s * 0.72, 0, TAU, 18, ink, 1.2, true)
	ci.draw_rect(Rect2(p + Vector2(-s * 0.42, s * 0.28),
		Vector2(s * 0.84, s * 0.5)), bone)
	ci.draw_rect(Rect2(p + Vector2(-s * 0.42, s * 0.28),
		Vector2(s * 0.84, s * 0.5)), ink, false, 1.0)
	# Eye sockets + nose + teeth.
	ci.draw_circle(p + Vector2(-s * 0.30, -s * 0.28), s * 0.20, ink)
	ci.draw_circle(p + Vector2(s * 0.30, -s * 0.28), s * 0.20, ink)
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 0.05),
		p + Vector2(-s * 0.13, s * 0.22), p + Vector2(s * 0.13, s * 0.22)]),
		ink)
	for tx in [-0.22, 0.0, 0.22]:
		ci.draw_line(p + Vector2(tx * s, s * 0.34),
			p + Vector2(tx * s, s * 0.72), ink, 0.9, true)


## Loot: small inked diamond with a sparkle tick (muted gold).
func _draw_loot_mark(ci: CanvasItem, p: Vector2, s: float) -> void:
	var gold := Color(0.72, 0.54, 0.20, 0.95)
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s),
		p + Vector2(s * 0.65, 0), p + Vector2(0, s),
		p + Vector2(-s * 0.65, 0)]), gold)
	ci.draw_polyline(PackedVector2Array([p + Vector2(0, -s),
		p + Vector2(s * 0.65, 0), p + Vector2(0, s),
		p + Vector2(-s * 0.65, 0), p + Vector2(0, -s)]),
		Color(0.42, 0.30, 0.12, 0.9), 1.0, true)
	ci.draw_line(p + Vector2(s * 0.9, -s * 1.1), p + Vector2(s * 0.9, -s * 0.5),
		gold, 1.2, true)
	ci.draw_line(p + Vector2(s * 0.6, -s * 0.8), p + Vector2(s * 1.2, -s * 0.8),
		gold, 1.2, true)


func _draw_labels() -> void:
	# Enemy / loot marks under labels: ink skulls + ink diamonds, drawn
	# like a cartographer's warning rather than UI dots.
	for pt in points:
		if pt.kind == "enemy":
			var p := _w2s(pt.w)
			if _on_screen(p, 10.0):
				_blit_mark("enemy", p, 7.5 if pt.get("big", false) else 5.0)
		elif pt.kind == "loot":
			var p := _w2s(pt.w)
			if _on_screen(p, 8.0):
				_blit_mark("loot", p, 4.2)
	# Collision-avoiding labels: try offsets in order, keep inside the map,
	# never stack two labels; YOU is placed last with priority halo.
	var placed: Array = []
	# Seed with icon footprints so labels never sit on settlement art.
	for pt in points:
		if pt.kind in ["enemy", "loot", "waypoint"]:
			continue
		var ip := _w2s(pt.w)
		placed.append(Rect2(ip - Vector2(30, 52), Vector2(60, 68)))
	var items: Array = []
	for pt in points:
		if pt.kind in ["enemy", "loot"]:
			continue
		items.append(pt)
	for pt in items:
		var p := _w2s(pt.w)
		if not _on_screen(p, 60.0):
			continue
		_ensure_fonts()
		var fs := 21 if pt.kind in ["town", "palace"] else 19
		var label: String = pt.label
		var w := _text_w(label, fs, _serif_font)
		var lift := 68.0 if pt.kind in ["palace", "tree", "tower", "ruin"] else 42.0
		var offsets := [Vector2(-w * 0.5, -lift), Vector2(-w * 0.5, 44),
			Vector2(22, 6), Vector2(-w - 22, 6),
			Vector2(-w * 0.5, -lift - 24.0), Vector2(-w * 0.5, 68),
			Vector2(22, -30), Vector2(-w - 22, -30)]
		var chosen := Rect2()
		var found := false
		for off in offsets:
			var rect := Rect2(p + off - Vector2(4, fs), Vector2(w + 8, fs + 8))
			if rect.position.x < 14 or rect.position.y < 52 \
					or rect.end.x > size.x - 14 or rect.end.y > size.y - 14:
				continue
			var clash := false
			for other in placed:
				if rect.intersects(other):
					clash = true
					break
			if not clash:
				chosen = rect
				found = true
				break
		if not found:
			continue
		placed.append(chosen)
		_text(self, label, chosen.position + Vector2(4, fs), fs,
			Color(0.30, 0.20, 0.10), HORIZONTAL_ALIGNMENT_LEFT, -1,
			_serif_font)
	# YOU marker + label (never buried under a settlement label).
	var you := _w2s(player_pos)
	draw_circle(you, 13.0, Color(1, 1, 1, 0.35))
	draw_arc(you, 13.0, 0, TAU, 28, Color(0.65, 0.12, 0.10), 2.2, true)
	draw_colored_polygon(PackedVector2Array([you + Vector2(0, -11),
		you + Vector2(8, 8), you + Vector2(0, 3), you + Vector2(-8, 8)]),
		Color(0.78, 0.14, 0.12))
	_ensure_fonts()
	var yw := _text_w("YOU", 15, _title_font)
	var y_offsets := [Vector2(-yw * 0.5, 34), Vector2(18, 6),
		Vector2(-yw - 18, 6), Vector2(-yw * 0.5, -22)]
	for off in y_offsets:
		var rect := Rect2(you + off - Vector2(4, 16), Vector2(yw + 8, 24))
		if rect.position.x < 12 or rect.end.x > size.x - 12 \
				or rect.position.y < 50 or rect.end.y > size.y - 12:
			continue
		var clash := false
		for other in placed:
			if rect.intersects(other):
				clash = true
				break
		if clash:
			continue
		draw_rect(rect.grow(2), Color(0.96, 0.90, 0.74, 0.85))
		_text(self, "YOU", rect.position + Vector2(4, 16), 15,
			Color(0.58, 0.16, 0.12), HORIZONTAL_ALIGNMENT_LEFT, -1,
			_title_font)
		break


func _draw_cartouche(ci: CanvasItem) -> void:
	_ensure_fonts()
	var title := "FLOOR 1 — THE FLOATING KINGDOM"
	var fs := 24
	var tw := _text_w(title, fs, _title_font)
	var bw := tw + 90.0
	var c := Vector2(_view_size.x * 0.5, 34)
	# Ribbon banner with folded ends.
	for side in [-1.0, 1.0]:
		var fold := PackedVector2Array([
			c + Vector2(side * bw * 0.5, -16), c + Vector2(side * (bw * 0.5 + 34), -8),
			c + Vector2(side * (bw * 0.5 + 22), 8), c + Vector2(side * (bw * 0.5 + 34), 24),
			c + Vector2(side * bw * 0.5, 16)])
		ci.draw_colored_polygon(fold, Color(0.78, 0.66, 0.44))
		ci.draw_polyline(PackedVector2Array([fold[0], fold[1], fold[2], fold[3],
			fold[4]]), INK_SOFT, 1.4, true)
	var banner := Rect2(c - Vector2(bw * 0.5, 21), Vector2(bw, 42))
	ci.draw_rect(banner, Color(0.90, 0.80, 0.58))
	ci.draw_rect(banner, INK_SOFT, false, 1.8)
	ci.draw_rect(banner.grow(-4), Color(0.55, 0.40, 0.22, 0.7), false, 1.0)
	_text(ci, title, c + Vector2(-tw * 0.5, 9), fs, Color(0.32, 0.21, 0.10),
		HORIZONTAL_ALIGNMENT_LEFT, -1, _title_font)


func _draw_compass(ci: CanvasItem, p: Vector2, r: float) -> void:
	ci.draw_circle(p, r, Color(0.90, 0.81, 0.60, 0.55))
	ci.draw_arc(p, r, 0, TAU, 40, INK_SOFT, 1.6, true)
	ci.draw_arc(p, r * 0.78, 0, TAU, 36, Color(0.45, 0.34, 0.20, 0.7), 1.0, true)
	for i in 8:
		var a := i * PI / 4.0 - PI / 2.0
		var needle_len := r * (0.95 if i % 2 == 0 else 0.62)
		var needle_tip := p + Vector2(cos(a), sin(a)) * needle_len
		var side := Vector2(-sin(a), cos(a)) * r * 0.14
		ci.draw_colored_polygon(PackedVector2Array([p + side, needle_tip, p]),
			Color(0.30, 0.21, 0.12))
		ci.draw_colored_polygon(PackedVector2Array([p - side, needle_tip, p]),
			Color(0.88, 0.79, 0.58))
	ci.draw_circle(p, 3.5, INK)
	# Fleur-de-lis-ish north tip.
	var tip := p + Vector2(0, -r * 1.02)
	ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -9),
		tip + Vector2(4, 2), tip + Vector2(-4, 2)]), INK)
	_ensure_fonts()
	_text(ci, "N", p + Vector2(-8, -r - 14), 24, INK,
		HORIZONTAL_ALIGNMENT_LEFT, -1, _title_font)


func _draw_legend(ci: CanvasItem) -> void:
	var box := Rect2(Vector2(20, _view_size.y - 200), Vector2(196, 180))
	ci.draw_rect(box, Color(0.88, 0.78, 0.56, 0.92))
	ci.draw_rect(box, INK_SOFT, false, 1.6)
	ci.draw_rect(box.grow(-4), Color(0.55, 0.40, 0.22, 0.65), false, 1.0)
	_ensure_fonts()
	_text(ci, "LEGEND", box.position + Vector2(14, 24), 15, INK,
		HORIZONTAL_ALIGNMENT_LEFT, -1, _title_font)
	var rows := [["town", "Settlement"], ["palace", "Aurelion Palace"],
		["gate", "Boss Gate"], ["tree", "World-Tree"],
		["waypoint", "Waypoint"], ["enemy", "Danger"],
		["loot", "Treasure"]]
	for i in rows.size():
		var y := box.position.y + 46 + i * 19
		var saved := map_scale
		map_scale = 0.55
		var icon_pos := Vector2(box.position.x + 26, y - 2)
		ci.draw_set_transform_matrix(_bake_xform
			* Transform2D(0.0, Vector2(0.52, 0.52), 0.0, icon_pos))
		if rows[i][0] == "enemy":
			_draw_enemy_mark(ci, Vector2.ZERO, 11.0)
		elif rows[i][0] == "loot":
			_draw_loot_mark(ci, Vector2.ZERO, 9.0)
		else:
			_draw_icon(ci, rows[i][0], Vector2.ZERO)
		ci.draw_set_transform_matrix(_bake_xform)
		map_scale = saved
		_text(ci, rows[i][1], Vector2(box.position.x + 52, y + 3), 16,
			INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT, -1, _serif_font)


func _draw_scale_bar(ci: CanvasItem) -> void:
	var seg := 100.0 * map_scale
	var origin := Vector2(_view_size.x - 36 - seg * 2.0, _view_size.y - 34)
	ci.draw_rect(Rect2(origin + Vector2(-14, -24), Vector2(seg * 2.0 + 28, 40)),
		Color(0.88, 0.78, 0.56, 0.88))
	ci.draw_rect(Rect2(origin + Vector2(-14, -24), Vector2(seg * 2.0 + 28, 40)),
		INK_SOFT, false, 1.2)
	for i in 2:
		var rect := Rect2(origin + Vector2(seg * i, 0), Vector2(seg, 7))
		ci.draw_rect(rect, INK if i == 0 else Color(0.94, 0.89, 0.74))
		ci.draw_rect(rect, INK, false, 1.2)
	_text(ci, "0", origin + Vector2(-3, -6), 13, INK_SOFT)
	_text(ci, "100m", origin + Vector2(seg - 16, -6), 13, INK_SOFT)
	_text(ci, "200m", origin + Vector2(seg * 2.0 - 18, -6), 13, INK_SOFT)


func _draw_dragon(ci: CanvasItem, p: Vector2, s: float) -> void:
	# Ink margin doodle: winged serpent silhouette.
	var body := PackedVector2Array()
	for i in 17:
		var t := float(i) / 16.0
		body.append(p + Vector2((t - 0.5) * s * 2.4,
			sin(t * PI * 1.6) * s * 0.28))
	ci.draw_polyline(body, Color(0.30, 0.22, 0.14, 0.85), 3.0, true)
	for side in [-1.0, 1.0]:
		var wing := PackedVector2Array([p + Vector2(side * s * 0.1, -s * 0.1),
			p + Vector2(side * s * 1.15, -s * 0.95),
			p + Vector2(side * s * 0.75, -s * 0.25),
			p + Vector2(side * s * 1.0, -s * 0.05),
			p + Vector2(side * s * 0.35, s * 0.12)])
		ci.draw_colored_polygon(wing, Color(0.38, 0.28, 0.17, 0.55))
	var head := body[body.size() - 1]
	ci.draw_colored_polygon(PackedVector2Array([head + Vector2(-4, -5),
		head + Vector2(14, 0), head + Vector2(-4, 6)]),
		Color(0.30, 0.22, 0.14, 0.9))


func _draw_full_procedural() -> void:
	_draw_parchment(self, Rect2(Vector2.ZERO, size))
	_draw_terrain(self)
	_draw_region_names(self)
	for pt in points:
		if pt.kind in ["enemy", "loot"]:
			continue
		var p := _w2s(pt.w)
		if _on_screen(p, 50.0):
			_draw_icon(self, pt.kind, p)
	_draw_labels()
	_draw_furniture(self)
	_draw_scale_bar(self)



## Cartouche/compass/legend/dragon/border: screen-space furniture,
## baked into one texture (scale bar stays dynamic: zoom-sized).
func _draw_furniture(ci: CanvasItem) -> void:
	_draw_dragon(ci, Vector2(120, 92), 30.0)
	_draw_cartouche(ci)
	_draw_compass(ci, Vector2(_view_size.x - 74, 104), 40.0)
	_draw_legend(ci)
	# Decorative double border with corner diamonds; the inner rule is
	# hand-jittered (deckled ink line) instead of a perfect rectangle.
	ci.draw_rect(Rect2(Vector2(8, 8), _view_size - Vector2(16, 16)), INK, false, 2.6)
	var border_pts := PackedVector2Array()
	var per := 72
	for i in per + 1:
		var t := float(i) / per
		var bp: Vector2
		if t < 0.25:
			bp = Vector2(lerpf(15.0, _view_size.x - 15.0, t * 4.0), 15.0)
		elif t < 0.5:
			bp = Vector2(_view_size.x - 15.0,
				lerpf(15.0, _view_size.y - 15.0, (t - 0.25) * 4.0))
		elif t < 0.75:
			bp = Vector2(lerpf(_view_size.x - 15.0, 15.0, (t - 0.5) * 4.0),
				_view_size.y - 15.0)
		else:
			bp = Vector2(15.0,
				lerpf(_view_size.y - 15.0, 15.0, (t - 0.75) * 4.0))
		bp += Vector2(sin(i * 12.9898) * 1.1, cos(i * 7.233) * 1.1)
		border_pts.append(bp)
	ci.draw_polyline(border_pts, Color(0.45, 0.33, 0.19, 0.85), 1.2, true)
	for corner in [Vector2(8, 8), Vector2(_view_size.x - 8, 8),
			Vector2(8, _view_size.y - 8), Vector2(_view_size.x - 8, _view_size.y - 8)]:
		var d := 7.0
		ci.draw_colored_polygon(PackedVector2Array([corner + Vector2(0, -d),
			corner + Vector2(d, 0), corner + Vector2(0, d),
			corner + Vector2(-d, 0)]), Color(0.62, 0.44, 0.20))



func _draw_minimap_disc(ci: CanvasItem, c: Vector2, r: float) -> void:
	# Parchment disc with painted tint.
	ci.draw_circle(c, r, Color(0.76, 0.67, 0.48))
	ci.draw_circle(c + Vector2(-r * 0.3, -r * 0.25), r * 0.72,
		Color(0.56, 0.60, 0.42, 0.50))
	ci.draw_circle(c + Vector2(r * 0.35, r * 0.4), r * 0.62,
		Color(0.74, 0.63, 0.43, 0.42))
	# Paper grain on the minimap disc too.
	for g in _grain:
		if int(g.z * 1000.0) % 7 != 0:
			continue
		var gp := c + Vector2(g.x - 0.5, g.y - 0.5) * r * 1.9
		if gp.distance_to(c) < r - 4.0:
			ci.draw_rect(Rect2(gp, Vector2(1.3, 1.3)),
				Color(0.52, 0.42, 0.26, 0.10))

func _draw_minimap_procedural() -> void:
	var c := size * 0.5
	var r := size.x * 0.5 - 3.0
	_draw_minimap_disc(self, c, r)
	# Forest + river + roads in range (clipped to the disc by distance).
	for tree in _forest:
		var p := _w2s(Vector2(tree.x, tree.y))
		if p.distance_to(c) < r - 8.0:
			_draw_tree(self, p, 6.5, tree.z)
	var river_pts := PackedVector2Array()
	for w in RIVER:
		var p := _w2s(w)
		if p.distance_to(c) < r + 30.0:
			river_pts.append(c + (p - c).limit_length(r - 4.0))
	if river_pts.size() > 1:
		draw_polyline(river_pts, Color(0.48, 0.59, 0.61, 0.9), 6.0, true)
	for road in ROADS:
		var pts := PackedVector2Array()
		for i in 17:
			var t := float(i) / 16.0
			var w: Vector2 = road[0].lerp(road[2], t).lerp(
				road[2].lerp(road[1], t), t)
			var p := _w2s(w)
			if p.distance_to(c) < r + 20.0:
				pts.append(c + (p - c).limit_length(r - 4.0))
		if pts.size() > 1:
			draw_polyline(pts, Color(0.50, 0.38, 0.22, 0.75), 2.4, true)
	# Markers.
	for pt in points:
		var p := _w2s(pt.w)
		var off := p - c
		var clamped := c + off.limit_length(r - 13.0)
		match pt.kind:
			"enemy":
				_draw_enemy_mark(self, clamped, 5.0)
			"loot":
				_draw_loot_mark(self, clamped, 3.8)
			"waypoint":
				var d := 7.0
				draw_colored_polygon(PackedVector2Array([
					clamped + Vector2(0, -d), clamped + Vector2(d * 0.6, 0),
					clamped + Vector2(0, d), clamped + Vector2(-d * 0.6, 0)]),
					Color(0.08, 0.62, 0.62))
			"gate":
				draw_arc(clamped, 6.0, 0, TAU, 18, Color(0.20, 0.45, 0.75),
					2.4, true)
				draw_circle(clamped, 2.6, Color(0.35, 0.65, 1.0))
			_:
				var d := 6.0
				draw_colored_polygon(PackedVector2Array([
					clamped + Vector2(0, -d), clamped + Vector2(d, 0),
					clamped + Vector2(0, d), clamped + Vector2(-d, 0)]),
					Color(0.55, 0.38, 0.14))
				draw_circle(clamped, 2.0, Color(0.95, 0.85, 0.55))
	# Player arrow.
	var arrow := PackedVector2Array([Vector2(0, -13), Vector2(8, 9),
		Vector2(0, 4), Vector2(-8, 9)])
	var rotated := PackedVector2Array()
	for v in arrow:
		rotated.append(c + v.rotated(facing))
	draw_colored_polygon(rotated, Color(0.96, 0.92, 0.80))
	draw_polyline(PackedVector2Array([rotated[0], rotated[1], rotated[2],
		rotated[3], rotated[0]]), Color(0.35, 0.22, 0.10), 1.6, true)
	_draw_minimap_rings(self, c, r)


func _draw_minimap_rings(ci: CanvasItem, c: Vector2, r: float) -> void:
	# Ink rings + north.
	ci.draw_arc(c, r, 0, TAU, 56, Color(0.30, 0.21, 0.12), 4.0, true)
	ci.draw_arc(c, r - 6.0, 0, TAU, 52, Color(0.62, 0.46, 0.24), 1.6, true)
	ci.draw_circle(c + Vector2(0, -r + 16), 11.0, Color(0.90, 0.81, 0.60, 0.9))
	ci.draw_arc(c + Vector2(0, -r + 16), 11.0, 0, TAU, 20, INK_SOFT, 1.2, true)
	_ensure_fonts()
	_text(ci, "N", c + Vector2(-7, -r + 23), 17, Color(0.30, 0.21, 0.12),
		HORIZONTAL_ALIGNMENT_LEFT, -1, _title_font)
