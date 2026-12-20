class_name BBWorldCalendar
extends RefCounted
## Bladebound world calendar + seasonal weather tables + clock HUD
## (round 4, Lane G). All month/season names are original.
##
## The castle year: 12 months x 30 days = 360 days, four MILD seasons of
## three months each. Seasons tint and nudge the weather; they never freeze
## Floor 1 solid or bake it — the floating castle's climate is temperate by
## design (Quietfrost nights frost, Highsun afternoons warm, nothing worse).
##
## Coordinator usage:
##   const Cal = preload("res://scripts/world_calendar.gd")
##   var calendar := Cal.new()               # Year 1, Thawmere 1, 08:24
##   # in _process, beside the existing 600 s day cycle:
##   calendar.advance_game_seconds(delta)     # default 600 s = 1 day
##   time_of_day = calendar.time_of_day()    # or keep main's and set_from
##   weather.day = calendar.day_of_year()    # feeds weather.season_for_day
##   # when weather.gd re-rolls, bias it with the seasonal table:
##   var next := calendar.roll_weather(rng, floor_num)
##   weather.force(next)
##   clock_hud.set_calendar(calendar, weather.current)
##
## Weather state names match weather.gd exactly (clear/cloudy/rain/fog/
## storm) so roll_weather() output feeds BBWeather.force() directly.

signal hour_changed(hour: int)
signal day_changed(date: Dictionary)
signal month_changed(month_name: String)
signal season_changed(season_name: String)

const DAYS_PER_MONTH := 30
const MONTHS_PER_YEAR := 12
const DAYS_PER_YEAR := DAYS_PER_MONTH * MONTHS_PER_YEAR
const DEFAULT_DAY_SECONDS := 600.0  # matches main._update_day_night

## Original month names, three per season, in year order.
const MONTHS: Array = [
	{"name": "Thawmere", "season": "spring", "note": "First thaw, new grass"},
	{"name": "Seedfall", "season": "spring", "note": "Sowing rains"},
	{"name": "Bloomtide", "season": "spring", "note": "Meadows in flower"},
	{"name": "Longlight", "season": "summer", "note": "Longest evenings"},
	{"name": "Sunheight", "season": "summer", "note": "Warmest days"},
	{"name": "Goldfield", "season": "summer", "note": "Harvest begins"},
	{"name": "Copperfall", "season": "autumn", "note": "Leaves turn copper"},
	{"name": "Mistmere", "season": "autumn", "note": "River mists"},
	{"name": "Lastfruit", "season": "autumn", "note": "Final harvest"},
	{"name": "Firstfrost", "season": "winter", "note": "First light frost"},
	{"name": "Deepquiet", "season": "winter", "note": "Still, pale days"},
	{"name": "Starwane", "season": "winter", "note": "Long nights, bright stars"},
]

## Season keys match weather.gd (spring/summer/autumn/winter); display names
## and climate are Bladebound's own, deliberately mild. sunrise/sunset are
## time_of_day fractions (0.25 = 06:00, 0.75 = 18:00) and move only a
## little across the year.
const SEASONS: Dictionary = {
	"spring": {"name": "Verdant", "temp_c": Vector2(10.0, 19.0),
		"sunrise": 0.26, "sunset": 0.75, "tint": Color(0.62, 0.85, 0.50)},
	"summer": {"name": "Highsun", "temp_c": Vector2(17.0, 26.0),
		"sunrise": 0.235, "sunset": 0.785, "tint": Color(0.95, 0.80, 0.35)},
	"autumn": {"name": "Emberfall", "temp_c": Vector2(9.0, 18.0),
		"sunrise": 0.27, "sunset": 0.72, "tint": Color(0.90, 0.52, 0.24)},
	"winter": {"name": "Quietfrost", "temp_c": Vector2(2.0, 10.0),
		"sunrise": 0.30, "sunset": 0.69, "tint": Color(0.65, 0.78, 0.95)},
}
const SEASON_ORDER: Array = ["spring", "summer", "autumn", "winter"]

const WEATHER_STATES: Array = ["clear", "cloudy", "rain", "fog", "storm"]
const WEATHER_LABELS: Dictionary = {"clear": "Clear", "cloudy": "Cloudy",
	"rain": "Rain", "fog": "Fog", "storm": "Storm"}

## Realistic seasonal base weights (rows sum to 1). Rain is commonest in
## spring/autumn, storms peak in summer, fog in autumn, clear skies in
## summer; winter is grey and still rather than brutal.
const SEASON_WEATHER: Dictionary = {
	"spring": {"clear": 0.34, "cloudy": 0.30, "rain": 0.24, "fog": 0.07,
		"storm": 0.05},
	"summer": {"clear": 0.52, "cloudy": 0.24, "rain": 0.13, "fog": 0.03,
		"storm": 0.08},
	"autumn": {"clear": 0.30, "cloudy": 0.32, "rain": 0.22, "fog": 0.12,
		"storm": 0.04},
	"winter": {"clear": 0.36, "cloudy": 0.38, "rain": 0.14, "fog": 0.09,
		"storm": 0.03},
}

## Per-floor multipliers on the seasonal table (renormalised after).
## Floor 1 is the temperate baseline. Floor 2 (savanna/canyon preview) is
## drier and clearer, with rarer but heavier downpours. Higher floors get
## a generic wilder profile until their themes are authored.
const FLOOR_WEATHER_MULT: Dictionary = {
	1: {"clear": 1.0, "cloudy": 1.0, "rain": 1.0, "fog": 1.0, "storm": 1.0},
	2: {"clear": 1.45, "cloudy": 0.80, "rain": 0.45, "fog": 0.35,
		"storm": 0.80},
	5: {"clear": 1.30, "cloudy": 0.90, "rain": 0.15, "fog": 0.60,
		"storm": 0.70},  # caldera: dry, ash haze over rain
}
const HIGH_FLOOR_MULT: Dictionary = {"clear": 0.85, "cloudy": 1.10,
	"rain": 1.05, "fog": 1.25, "storm": 1.30}

var year: int = 1
var month_index: int = 0        # 0..11
var day: int = 1                # 1..30
var minutes: float = 504.0      # minutes since midnight (08:24 start)


func _init(start_year := 1, start_month := 0, start_day := 1,
		start_minutes := 504.0) -> void:
	year = maxi(1, start_year)
	month_index = clampi(start_month, 0, MONTHS_PER_YEAR - 1)
	day = clampi(start_day, 1, DAYS_PER_MONTH)
	minutes = fmod(maxf(0.0, start_minutes), 1440.0)


# ---- Queries ---------------------------------------------------------------

func month_name() -> String:
	return MONTHS[month_index].name


func season_key() -> String:
	return MONTHS[month_index].season


func season_name() -> String:
	return SEASONS[season_key()].name


func season_data() -> Dictionary:
	return (SEASONS[season_key()] as Dictionary).duplicate()


func day_of_year() -> int:
	return month_index * DAYS_PER_MONTH + day


func hour() -> int:
	return int(minutes / 60.0) % 24


func minute() -> int:
	return int(minutes) % 60


## 0 = midnight, 0.25 = 06:00, 0.5 = noon, 0.75 = 18:00 (main.gd convention).
func time_of_day() -> float:
	return minutes / 1440.0


func is_daytime() -> bool:
	var s: Dictionary = SEASONS[season_key()]
	var t := time_of_day()
	return t >= float(s.sunrise) and t <= float(s.sunset)


func date_dict() -> Dictionary:
	return {"year": year, "month": month_name(), "month_index": month_index,
		"day": day, "day_of_year": day_of_year(), "season": season_name(),
		"season_key": season_key(), "hour": hour(), "minute": minute(),
		"time_of_day": time_of_day()}


func date_text() -> String:
	return "%s %d, Year %d" % [month_name(), day, year]


func time_text() -> String:
	return "%02d:%02d" % [hour(), minute()]


func full_text() -> String:
	return "%s · %s · %s" % [date_text(), time_text(), season_name()]


## Estimated air temperature for HUD/flavour: seasonal range shaped by the
## hour (coldest before dawn, warmest mid-afternoon), floor-adjusted.
func temperature_c(floor_num: int = 1) -> float:
	var range_c: Vector2 = SEASONS[season_key()].temp_c
	var day_curve := 0.5 + 0.5 * sin((time_of_day() - 0.29) * TAU)
	var temp := lerpf(range_c.x, range_c.y, clampf(day_curve, 0.0, 1.0))
	if floor_num == 2:
		temp += 7.0
	elif floor_num == 5:  # Emberfall Caldera: volcanic heat
		temp += 18.0
	elif floor_num > 2:
		temp -= float(floor_num - 2) * 2.0
	return temp


# ---- Advancing time --------------------------------------------------------

## Advance by real/game seconds at the given day length (600 s default, the
## live cycle). Emits hour/day/month/season signals as boundaries pass.
func advance_game_seconds(delta: float,
		day_seconds := DEFAULT_DAY_SECONDS) -> void:
	if delta <= 0.0 or day_seconds <= 0.0:
		return
	advance_minutes(delta / day_seconds * 1440.0)


func advance_minutes(amount: float) -> void:
	if amount == 0.0:
		return
	var old_hour := hour()
	var old_season := season_key()
	minutes += amount
	while minutes >= 1440.0:
		minutes -= 1440.0
		_advance_one_day()
	while minutes < 0.0:
		minutes += 1440.0
		_retreat_one_day()
	if hour() != old_hour:
		hour_changed.emit(hour())
	if season_key() != old_season:
		season_changed.emit(season_name())


func advance_days(days: int) -> void:
	advance_minutes(float(days) * 1440.0)


## Jump the clock to a time_of_day fraction (same date). Lets the
## coordinator keep main.gd's time_of_day authoritative and mirror it here.
func set_time_of_day(frac: float) -> void:
	minutes = fmod(clampf(frac, 0.0, 0.9999) * 1440.0, 1440.0)


func _advance_one_day() -> void:
	day += 1
	if day > DAYS_PER_MONTH:
		day = 1
		month_index += 1
		if month_index >= MONTHS_PER_YEAR:
			month_index = 0
			year += 1
		month_changed.emit(month_name())
	day_changed.emit(date_dict())


func _retreat_one_day() -> void:
	day -= 1
	if day < 1:
		day = DAYS_PER_MONTH
		month_index -= 1
		if month_index < 0:
			month_index = MONTHS_PER_YEAR - 1
			year = maxi(1, year - 1)
		month_changed.emit(month_name())
	day_changed.emit(date_dict())


func to_dict() -> Dictionary:
	return {"year": year, "month_index": month_index, "day": day,
		"minutes": minutes}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	year = maxi(1, int(data.get("year", 1)))
	month_index = clampi(int(data.get("month_index", 0)), 0,
		MONTHS_PER_YEAR - 1)
	day = clampi(int(data.get("day", 1)), 1, DAYS_PER_MONTH)
	minutes = fmod(maxf(0.0, float(data.get("minutes", 504.0))), 1440.0)


# ---- Seasonal weather ------------------------------------------------------

## Normalised weather weights for a season key + floor. Always sums to 1,
## every weather.gd state present and > 0.
static func weather_weights(season: String, floor_num: int = 1) -> Dictionary:
	var base: Dictionary = SEASON_WEATHER.get(season, SEASON_WEATHER.spring)
	var mult: Dictionary = FLOOR_WEATHER_MULT.get(floor_num, HIGH_FLOOR_MULT)
	var out := {}
	var total := 0.0
	for state in WEATHER_STATES:
		var w := float(base.get(state, 0.0)) * float(mult.get(state, 1.0))
		out[state] = w
		total += w
	if total <= 0.0:
		return {"clear": 1.0, "cloudy": 0.0, "rain": 0.0, "fog": 0.0,
		"storm": 0.0}
	for state in WEATHER_STATES:
		out[state] = float(out[state]) / total
	return out


## Roll the next weather state from the current season + floor, with the
## realistic touches weather.gd already uses: fog favours dawn/dusk, storms
## favour afternoon/evening. Pass a seeded RNG for deterministic tests.
func roll_weather(rng: RandomNumberGenerator, floor_num: int = 1) -> String:
	var weights := weather_weights(season_key(), floor_num)
	var t := time_of_day()
	var dawn_dusk := t < 0.33 or t > 0.68
	weights.fog = float(weights.fog) * (2.0 if dawn_dusk else 0.55)
	var afternoon := t > 0.55 and t < 0.85
	weights.storm = float(weights.storm) * (1.6 if afternoon else 0.7)
	var total := 0.0
	for state in WEATHER_STATES:
		total += float(weights[state])
	var roll := rng.randf() * total
	for state in WEATHER_STATES:
		roll -= float(weights[state])
		if roll <= 0.0:
			return state
	return "clear"


static func weather_label(state: String) -> String:
	return WEATHER_LABELS.get(state, state.capitalize())


## Self-check used by tests.
static func validate() -> Array[String]:
	var errors: Array[String] = []
	if MONTHS.size() != 12:
		errors.append("calendar must have 12 months")
	var seen := {}
	for month in MONTHS:
		if seen.has(month.name):
			errors.append("duplicate month %s" % month.name)
		seen[month.name] = true
		if not SEASONS.has(month.season):
			errors.append("month %s has unknown season" % month.name)
	for season in SEASON_ORDER:
		for floor_num in [1, 2, 3, 5]:
			var weights := weather_weights(season, floor_num)
			var total := 0.0
			for state in WEATHER_STATES:
				var w := float(weights.get(state, -1.0))
				if w <= 0.0:
					errors.append("%s floor %d weight %s not > 0"
						% [season, floor_num, state])
				total += w
			if absf(total - 1.0) > 0.001:
				errors.append("%s floor %d weights sum %.4f"
					% [season, floor_num, total])
	return errors


# ---- Clock HUD -------------------------------------------------------------
## Ancient-style clock plate for the bottom-left: sun/moon dial with a drawn
## weather glyph, big time, date, season + weather + temperature line.
## NOTE for the coordinator: main.gd's chat panel already owns the
## bottom-left corner (340x118 at margin 16). Either stack this plate above
## the chat with opts.y_offset = 134, or fade the chat while it is idle
## (already implemented) and let the clock sit under it. Default placement
## is the true corner, as briefed.

const UiKitRef = preload("res://scripts/ui_kit.gd")


class ClockDial:
	extends Control
	## Drawn dial: bronze ring, sun/moon arc marker, weather glyph centre.
	var time_frac := 0.35
	var weather := "clear"
	var season_tint := Color(0.62, 0.85, 0.50)
	var baked_static := false  # ring/ticks/day-arc in baked texture
	var bake_capture := false  # duplicate being rendered into texture

	func _init() -> void:
		custom_minimum_size = Vector2(66, 66)
		mouse_filter = MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func set_state(frac: float, weather_state: String, tint: Color) -> void:
		time_frac = frac
		weather = weather_state
		if baked_static and absf(tint.r - season_tint.r) + absf(tint.g - season_tint.g) + absf(tint.b - season_tint.b) > 0.24 \
				and has_meta("bake_refresh"):
			season_tint = tint
			(get_meta("bake_refresh") as Callable).call()
		season_tint = tint
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.46
		if not baked_static:
			_draw_static(c, r)
		if bake_capture:
			return
		# Sun/moon marker: midnight at bottom, noon at top.
		var ang := -PI * 0.5 + (time_frac - 0.5) * TAU
		var marker := c + Vector2(cos(ang), sin(ang)) * r * 0.90
		var daytime := time_frac > 0.25 and time_frac < 0.75
		if daytime:
			draw_circle(marker, 6.5, Color(1.0, 0.82, 0.40))
			draw_circle(marker, 4.2, Color(1.0, 0.93, 0.66))
		else:
			draw_circle(marker, 5.5, Color(0.88, 0.90, 0.98))
			draw_circle(marker + Vector2(2.4, -1.6), 4.6,
				Color(0.10, 0.09, 0.07, 0.92))
		_draw_weather(c, r * 0.52)

	func _draw_static(c: Vector2, r: float) -> void:
		draw_circle(c, r, Color(0.10, 0.09, 0.07, 0.92))
		draw_arc(c, r, 0, TAU, 48, UiKitRef.BRONZE, 3.0, true)
		draw_arc(c, r * 0.82, 0, TAU, 48, Color(UiKitRef.GOLD, 0.45),
			1.4, true)
		for i in 12:
			var a := TAU * float(i) / 12.0
			var inner := c + Vector2(cos(a), sin(a)) * r * 0.82
			var outer := c + Vector2(cos(a), sin(a)) * r * 0.94
			draw_line(inner, outer, UiKitRef.GOLD_DIM, 1.6, true)
		# Day arc (sunrise..sunset approximated 06:00..18:00) in season tint.
		draw_arc(c, r * 0.90, -PI * 0.5, PI * 0.5, 32,
			Color(season_tint, 0.55), 3.0, true)

	func _draw_weather(c: Vector2, r: float) -> void:
		match weather:
			"clear":
				for i in 8:
					var a := TAU * float(i) / 8.0
					draw_line(c + Vector2(cos(a), sin(a)) * r * 0.62,
						c + Vector2(cos(a), sin(a)) * r * 0.92,
						Color(1.0, 0.80, 0.38), 2.4, true)
				draw_circle(c, r * 0.52, Color(1.0, 0.86, 0.46))
				draw_circle(c, r * 0.38, Color(1.0, 0.94, 0.70))
			"cloudy", "rain", "storm", "fog":
				var cloud := Color(0.78, 0.80, 0.84) if weather != "storm" \
					else Color(0.45, 0.47, 0.55)
				if weather == "fog":
					for i in 4:
						var y := c.y - r * 0.45 + float(i) * r * 0.32
						draw_line(Vector2(c.x - r * 0.85, y),
							Vector2(c.x + r * 0.85, y),
							Color(0.80, 0.84, 0.88, 0.85), 3.4, true)
					return
				draw_circle(c + Vector2(-r * 0.42, r * 0.10), r * 0.46, cloud)
				draw_circle(c + Vector2(r * 0.05, -r * 0.22), r * 0.58, cloud)
				draw_circle(c + Vector2(r * 0.48, r * 0.12), r * 0.42, cloud)
				draw_rect(Rect2(c.x - r * 0.85, c.y + r * 0.05,
					r * 1.7, r * 0.42), cloud)
				if weather == "rain" or weather == "storm":
					for i in 3:
						var x := c.x - r * 0.5 + float(i) * r * 0.5
						draw_line(Vector2(x, c.y + r * 0.62),
							Vector2(x - r * 0.16, c.y + r * 1.0),
							Color(0.45, 0.68, 1.0), 2.6, true)
				if weather == "storm":
					var bolt := PackedVector2Array([
						c + Vector2(r * 0.12, r * 0.45),
						c + Vector2(-r * 0.22, r * 0.95),
						c + Vector2(r * 0.02, r * 0.95),
						c + Vector2(-r * 0.14, r * 1.35),
						c + Vector2(r * 0.34, r * 0.82),
						c + Vector2(r * 0.08, r * 0.82)])
					draw_colored_polygon(bolt, Color(1.0, 0.85, 0.30))
			_:
				draw_circle(c, r * 0.4, UiKitRef.GOLD)


class ClockHud:
	extends PanelContainer
	var _dial: ClockDial
	var _time_label: Label
	var _date_label: Label
	var _detail_label: Label
	var _calendar: RefCounted
	var _weather := "clear"
	var _floor_num := 1

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		add_theme_stylebox_override("panel",
			UiKitRef.panel_style(true, false, 0.94))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(row)
		_dial = ClockDial.new()
		row.add_child(_dial)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 1)
		col.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(col)
		_time_label = UiKitRef.label("08:24", 30, UiKitRef.GOLD_BRIGHT,
			{"title": true, "weight": 700, "spacing": 2.0, "shadow": true})
		col.add_child(_time_label)
		_date_label = UiKitRef.label("Thawmere 1, Year 1", 16, UiKitRef.TEXT,
			{"serif": true})
		col.add_child(_date_label)
		_detail_label = UiKitRef.label("Verdant · Clear · 14°C", 14,
			UiKitRef.TEXT_DIM, {"bold": true})
		col.add_child(_detail_label)

	## Refresh from a calendar + weather.gd state name. Cheap; call when the
	## minute changes or every frame — labels only rewrite on change.
	func set_calendar(calendar: RefCounted, weather_state := "clear",
			floor_num := 1) -> void:
		_calendar = calendar
		_weather = weather_state
		_floor_num = floor_num
		refresh()

	func refresh() -> void:
		if _calendar == null:
			return
		var time_text: String = _calendar.time_text()
		if _time_label.text != time_text:
			_time_label.text = time_text
		var date_text: String = _calendar.date_text()
		if _date_label.text != date_text:
			_date_label.text = date_text
		var detail := "%s · %s · %d°C" % [_calendar.season_name(),
			str({"clear": "Clear", "cloudy": "Cloudy", "rain": "Rain", "fog": "Fog", "storm": "Storm"}.get(_weather, _weather.capitalize())),
			int(round(_calendar.temperature_c(_floor_num)))]
		if _detail_label.text != detail:
			_detail_label.text = detail
		_dial.set_state(_calendar.time_of_day(), _weather,
			_calendar.season_data().tint)


## Build the clock HUD anchored bottom-left. opts: margin (16), y_offset
## (extra lift above the bottom edge, e.g. 134 to sit above the chat
## panel), width (330), height (128). Returns the ClockHud; the caller adds
## it to a CanvasLayer (or passes parent here).
static func build_clock_hud(parent: Node = null, opts := {}) -> ClockHud:
	var hud := ClockHud.new()
	hud.name = "ClockHud"
	var margin := float(opts.get("margin", 16.0))
	var y_offset := float(opts.get("y_offset", 0.0))
	var w := float(opts.get("width", 330.0))
	var h := float(opts.get("height", 128.0))
	hud.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hud.offset_left = margin
	hud.offset_right = margin + w
	hud.offset_top = -margin - y_offset - h
	hud.offset_bottom = -margin - y_offset
	hud.custom_minimum_size = Vector2(w, h)
	if parent:
		parent.add_child(hud)
	return hud
