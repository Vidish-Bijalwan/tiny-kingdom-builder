class_name Accessibility
extends Node
## Bladebound accessibility layer (Lane N3, IMPROVEMENTS item 87 + 72/123).
##
## One data object for every accessibility setting, a subtitle/caption
## overlay with a small queue, colourblind-safe rarity encoding
## (shape + pip count, never colour alone), and camera-shake / flash
## scaling. Deliberately standalone (no UiKit preload) so ui_kit.gd and
## audio_director.gd can both depend on it without a load cycle.
##
## Coordinator wiring (main.gd, ~6 lines):
##   const AccessibilityRef = preload("res://scripts/accessibility.gd")
##   var a11y = AccessibilityRef.new(); add_child(a11y)   # loads saved cfg
##   a11y.bind_audio(audio)                # bark/bell/etc -> captions
##   # settings screen: pass a11y.to_dict() as values, then
##   a11y.bind_settings_screen(settings_screen)  # value_changed -> apply+save
##   shake = a11y.scaled_shake(shake)      # where camera offset is applied
##   a11y.show_subtitle("Aria", "The gate is open.")  # dialogue/barks
## Until that wiring lands, the settings rows + rarity icons in ui_kit
## and the caption cues in audio_director are live but inert.

signal settings_changed(key: String, value: Variant)
signal subtitle_shown(speaker: String, text: String)

const SAVE_PATH := "user://accessibility.cfg"
const SECTION := "accessibility"

## Canonical defaults. Ranges live in RANGES; sanitize() is the only
## way values enter, so a hand-edited/corrupt cfg can never push the
## UI scale to 40x or the shake slider negative.
const DEFAULTS := {
	"subtitles": true,
	"subtitle_scale": 1.0,        # 0.8..1.6 caption font multiplier
	"subtitle_background": true,  # dark plate behind captions
	"text_scale": 1.0,            # 0.8..1.5 body-text multiplier (item 87)
	"ui_scale": 1.0,              # 0.8..1.4 whole-UI multiplier
	"camera_shake": 1.0,          # 0..1 slider data; 0 = no shake at all
	"reduce_motion": false,       # caps shake + flash even if slider is up
	"flash_reduction": false,     # caps full-screen flash alpha
	"colorblind_markers": false,  # legacy toggle (crosshair/markers)
	"colorblind_mode": "off",     # off|deuteranopia|protanopia|tritanopia
	"rarity_icons": true,         # shape+pips on slots/tooltips/legend
	"high_contrast_text": false,  # brighter caption text + stronger plate
}
const RANGES := {
	"subtitle_scale": [0.8, 1.6],
	"text_scale": [0.8, 1.5],
	"ui_scale": [0.8, 1.4],
	"camera_shake": [0.0, 1.0],
}
const COLORBLIND_MODES := ["off", "deuteranopia", "protanopia", "tritanopia"]

var save_path := SAVE_PATH
var settings: Dictionary = DEFAULTS.duplicate()

# Subtitle queue state. _current is {} when nothing is on screen.
var _current: Dictionary = {}
var _pending: Array[Dictionary] = []
var _time_left := 0.0
var _last_text := ""
var _last_at_msec := -100000
var _layer: CanvasLayer
var _plate: PanelContainer
var _caption: Label


func _init(p_save_path := SAVE_PATH) -> void:
	save_path = p_save_path
	process_mode = Node.PROCESS_MODE_ALWAYS  # captions survive pause


func _ready() -> void:
	load_settings()
	_build_overlay()
	_refresh_caption()


func _process(delta: float) -> void:
	tick(delta)


# ------------------------------------------------------------------ settings
static func sanitize(key: String, value: Variant) -> Variant:
	if not DEFAULTS.has(key):
		return null
	var dflt: Variant = DEFAULTS[key]
	if dflt is bool:
		return bool(value)
	if dflt is float:
		var r: Array = RANGES.get(key, [0.0, 1.0])
		return clampf(float(value), float(r[0]), float(r[1]))
	if key == "colorblind_mode":
		var m := str(value).to_lower().strip_edges()
		return m if COLORBLIND_MODES.has(m) else "off"
	return dflt


static func sanitized_dict(raw: Dictionary) -> Dictionary:
	var out := DEFAULTS.duplicate()
	for key in raw:
		var v: Variant = sanitize(str(key), raw[key])
		if v != null:
			out[str(key)] = v
	# Legacy toggle and mode stay consistent whichever one was set.
	if str(out.colorblind_mode) != "off":
		out.colorblind_markers = true
	return out


func get_setting(key: String) -> Variant:
	return settings.get(key, DEFAULTS.get(key))


## Apply one settings-screen value. Returns false for unknown ids so
## the coordinator can fall through to its own match (audio/quality).
func apply_setting(key: String, value: Variant, persist := true) -> bool:
	if not DEFAULTS.has(key):
		return false
	var v: Variant = sanitize(key, value)
	if key == "colorblind_markers" and bool(v) \
			and str(settings.colorblind_mode) == "off":
		settings.colorblind_mode = "deuteranopia"
	if key == "colorblind_mode":
		settings.colorblind_markers = str(v) != "off"
	settings[key] = v
	if key in ["subtitles", "subtitle_scale", "subtitle_background",
			"high_contrast_text"] and not bool(settings.subtitles):
		clear_subtitles()
	_refresh_caption()
	settings_changed.emit(key, v)
	if persist:
		save_settings()
	return true


func to_dict() -> Dictionary:
	return settings.duplicate()


func from_dict(raw: Dictionary, persist := false) -> void:
	settings = sanitized_dict(raw)
	_refresh_caption()
	if persist:
		save_settings()


func reset_defaults(persist := true) -> void:
	from_dict({}, persist)
	settings_changed.emit("reset", to_dict())


func save_settings() -> Error:
	var cfg := ConfigFile.new()
	for key in settings:
		cfg.set_value(SECTION, key, settings[key])
	return cfg.save(save_path)


func load_settings() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		settings = DEFAULTS.duplicate()
		return false
	var raw := {}
	for key in DEFAULTS:
		if cfg.has_section_key(SECTION, key):
			raw[key] = cfg.get_value(SECTION, key)
	settings = sanitized_dict(raw)
	return true


## Connect a UiKit settings Screen (value_changed signal) to this layer.
func bind_settings_screen(screen: Node) -> bool:
	if screen == null or not screen.has_signal("value_changed"):
		return false
	if not screen.value_changed.is_connected(_on_screen_value):
		screen.value_changed.connect(_on_screen_value)
	return true


func _on_screen_value(id: String, value: Variant) -> void:
	apply_setting(id, value)


## Connect AudioDirector caption cues (subtitle_cue signal) to overlay.
func bind_audio(audio: Node) -> bool:
	if audio == null or not audio.has_signal("subtitle_cue"):
		return false
	if not audio.subtitle_cue.is_connected(_on_audio_cue):
		audio.subtitle_cue.connect(_on_audio_cue)
	return true


func _on_audio_cue(speaker: String, text: String, priority: int) -> void:
	show_subtitle(speaker, text, -1.0, priority)


# ------------------------------------------------------------ derived values
## Camera shake after the slider + reduce-motion cap. Coordinator:
## replace `shake * 0.22` offset scale with scaled_shake(shake) * 0.22.
func scaled_shake(raw: float) -> float:
	var cap := 0.25 if bool(settings.reduce_motion) else 1.0
	return clampf(raw, 0.0, 1.0) * float(settings.camera_shake) * cap


## Full-screen flash alpha cap (hit vignette, lightning, level-up).
func capped_flash_alpha(alpha: float) -> float:
	var cap := 0.18 if (bool(settings.flash_reduction)
			or bool(settings.reduce_motion)) else 1.0
	return clampf(alpha, 0.0, cap)


## Body-text px after text_scale (ui_scale applied separately by theme).
func text_px(base_px: float) -> int:
	return maxi(9, int(round(base_px * float(settings.text_scale))))


func caption_px() -> int:
	return maxi(12, int(round(20.0 * float(settings.subtitle_scale)
			* float(settings.text_scale))))


# ----------------------------------------------------------------- subtitles
## Show a caption. duration < 0 = estimate from length. priority >= 2
## (boss roar, bell) interrupts; ordinary lines queue (max 2 waiting,
## oldest dropped). Identical line within 1.5 s is de-duplicated so a
## pack of grunting enemies does not flood the screen.
func show_subtitle(speaker: String, text: String, duration := -1.0,
		priority := 0) -> bool:
	var clean := text.strip_edges()
	if clean == "" or not bool(settings.subtitles):
		return false
	var now := Time.get_ticks_msec()
	if clean == _last_text and now - _last_at_msec < 1500:
		return false
	_last_text = clean
	_last_at_msec = now
	var entry := {"speaker": speaker.strip_edges(), "text": clean,
		"duration": duration if duration > 0.0 else estimate_duration(clean),
		"priority": priority}
	if _current.is_empty() or priority >= 2:
		_current = entry
		_time_left = float(entry.duration)
		_refresh_caption()
		subtitle_shown.emit(str(entry.speaker), clean)
	else:
		_pending.append(entry)
		while _pending.size() > 2:
			_pending.pop_front()
	return true


static func estimate_duration(text: String) -> float:
	return clampf(1.6 + float(text.length()) / 14.0, 2.0, 6.0)


func tick(delta: float) -> void:
	if _current.is_empty() or delta <= 0.0:
		return
	_time_left -= delta
	if _time_left > 0.0:
		return
	if _pending.is_empty():
		_current = {}
	else:
		_current = _pending.pop_front()
		_time_left = float(_current.duration)
		subtitle_shown.emit(str(_current.speaker), str(_current.text))
	_refresh_caption()


func clear_subtitles() -> void:
	_current = {}
	_pending.clear()
	_time_left = 0.0
	_refresh_caption()


func current_subtitle() -> Dictionary:
	return _current.duplicate()


func pending_count() -> int:
	return _pending.size()


func _build_overlay() -> void:
	if _layer != null:
		return
	_layer = CanvasLayer.new()
	_layer.layer = 90
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	_plate = PanelContainer.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_plate.anchor_left = 0.5
	_plate.anchor_right = 0.5
	_plate.offset_left = -380.0
	_plate.offset_right = 380.0
	_plate.offset_top = -118.0
	_plate.offset_bottom = -64.0
	_layer.add_child(_plate)
	_caption = Label.new()
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_child(_caption)


func _refresh_caption() -> void:
	if _plate == null:
		return
	var show := not _current.is_empty() and bool(settings.subtitles)
	_plate.visible = show
	if not show:
		return
	var speaker := str(_current.get("speaker", ""))
	_caption.text = (speaker + ":  " if speaker != "" else "") \
			+ str(_current.get("text", ""))
	_caption.add_theme_font_size_override("font_size", caption_px())
	_caption.add_theme_color_override("font_color",
			Color.WHITE if bool(settings.high_contrast_text)
			else Color(0.98, 0.96, 0.90))
	_caption.add_theme_constant_override("outline_size", 6)
	_caption.add_theme_color_override("font_outline_color",
			Color(0, 0, 0, 0.9))
	var sb := StyleBoxFlat.new()
	var plate_alpha := 0.0
	if bool(settings.subtitle_background):
		plate_alpha = 0.92 if bool(settings.high_contrast_text) else 0.72
	sb.bg_color = Color(0.03, 0.025, 0.02, plate_alpha)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	if bool(settings.high_contrast_text):
		sb.set_border_width_all(2)
		sb.border_color = Color(1.0, 0.88, 0.52)
	_plate.add_theme_stylebox_override("panel", sb)


# ------------------------------------------------- colourblind-safe rarity
## Rarity is NEVER colour alone: every tier has a distinct drawn shape
## and a pip count (1..7), so common/uncommon (grey/green, the classic
## deuteranopia confusion) differ as circle-1 vs triangle-2.
const RARITY_ORDER := ["common", "uncommon", "rare", "epic", "legendary",
	"mythic", "quest"]
const RARITY_SHAPES := ["circle", "triangle", "diamond", "pentagon",
	"star", "hexagon", "shield"]
const RARITY_COLORS := {
	"common": Color(0.82, 0.82, 0.80), "uncommon": Color(0.42, 0.82, 0.42),
	"rare": Color(0.35, 0.62, 1.0), "epic": Color(0.72, 0.42, 1.0),
	"legendary": Color(1.0, 0.62, 0.18), "mythic": Color(1.0, 0.35, 0.45),
	"quest": Color(1.0, 0.88, 0.45),
}
## Okabe-Ito based palettes: hues chosen to stay separable under each
## deficiency; shape+pips remain the primary channel in every mode.
const RARITY_CB := {
	"deuteranopia": {
		"common": Color(0.85, 0.85, 0.85), "uncommon": Color(0.00, 0.62, 0.45),
		"rare": Color(0.00, 0.45, 0.70), "epic": Color(0.80, 0.47, 0.65),
		"legendary": Color(0.90, 0.62, 0.00), "mythic": Color(0.84, 0.37, 0.00),
		"quest": Color(0.94, 0.89, 0.26)},
	"protanopia": {
		"common": Color(0.85, 0.85, 0.85), "uncommon": Color(0.00, 0.62, 0.45),
		"rare": Color(0.00, 0.45, 0.70), "epic": Color(0.80, 0.47, 0.65),
		"legendary": Color(0.90, 0.62, 0.00), "mythic": Color(0.35, 0.70, 0.90),
		"quest": Color(0.94, 0.89, 0.26)},
	"tritanopia": {
		"common": Color(0.85, 0.85, 0.85), "uncommon": Color(0.00, 0.62, 0.45),
		"rare": Color(0.84, 0.37, 0.00), "epic": Color(0.80, 0.47, 0.65),
		"legendary": Color(0.90, 0.62, 0.00), "mythic": Color(0.00, 0.45, 0.70),
		"quest": Color(0.94, 0.89, 0.26)},
}


static func rarity_index(rarity: Variant) -> int:
	if rarity is int:
		return clampi(rarity, 0, RARITY_ORDER.size() - 1)
	var i := RARITY_ORDER.find(str(rarity).to_lower())
	return i if i >= 0 else 0


static func rarity_key(rarity: Variant) -> String:
	return RARITY_ORDER[rarity_index(rarity)]


static func rarity_shape(rarity: Variant) -> String:
	return RARITY_SHAPES[rarity_index(rarity)]


static func rarity_pips(rarity: Variant) -> int:
	return rarity_index(rarity) + 1


static func rarity_color(rarity: Variant, mode := "off") -> Color:
	var key := rarity_key(rarity)
	var palette: Dictionary = RARITY_CB.get(str(mode).to_lower(), {})
	if palette.has(key):
		return palette[key]
	return RARITY_COLORS[key]


## Plain-text encoding for tooltips/screen-reader-ish surfaces:
## "Rare (diamond, 3 pips)" — survives greyscale and copy-paste.
static func rarity_text(rarity: Variant) -> String:
	return "%s (%s, %d pip%s)" % [rarity_key(rarity).capitalize(),
		rarity_shape(rarity), rarity_pips(rarity),
		"" if rarity_pips(rarity) == 1 else "s"]


## Threat/marker colour that stays separable: blue vs orange (the pair
## crosshair.gd already uses), never red vs green.
static func marker_color(hostile: bool, mode := "off") -> Color:
	if str(mode).to_lower() == "off":
		return Color(0.85, 0.30, 0.22) if hostile else Color(0.45, 0.85, 0.45)
	return Color(0.90, 0.62, 0.00) if hostile else Color(0.00, 0.45, 0.70)
