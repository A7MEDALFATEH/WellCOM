extends Control

const UI = preload("res://scripts/ui.gd")
const L = preload("res://scripts/i18n.gd")

signal depth_picked(depth: float)
signal depth_focused(depth: float)

const GRAPH_TOP := 56.0
const GRAPH_BOTTOM := 24.0
const RULER := 91.0
const GAMMA := Color("#a1d4a9")
const POROSITY := Color("#72d3d7")

var scenario: Dictionary
var samples: Array
var guided := true
var top_pick := -1.0
var base_pick := -1.0
var hover_depth := -1.0
var motion_settings: Dictionary
var pulse := 0.0


func configure(data: Dictionary, formation_samples: Array, show_guidance: bool) -> void:
	scenario = data
	samples = formation_samples
	guided = show_guidance
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	mouse_exited.connect(_clear_hover)
	queue_redraw()


func set_picks(top: float, base: float) -> void:
	if (top != top_pick or base != base_pick) and not motion_settings.get("reduced_motion", false):
		pulse = 1.0
		set_process(true)
	top_pick = top
	base_pick = base
	queue_redraw()


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	pulse = move_toward(pulse, 0.0, delta * 3.0)
	if is_zero_approx(pulse) or motion_settings.get("reduced_motion", false):
		pulse = 0.0
		set_process(false)
	queue_redraw()


func _clear_hover() -> void:
	hover_depth = -1.0
	depth_focused.emit(hover_depth)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if scenario.is_empty():
		return
	var valid_area := Rect2(4, GRAPH_TOP, size.x - 10, _plot_height())
	if event is InputEventMouseMotion:
		if valid_area.has_point(event.position):
			hover_depth = _depth_at(event.position.y)
		else:
			hover_depth = -1.0
		depth_focused.emit(hover_depth)
		queue_redraw()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if valid_area.has_point(event.position):
			depth_picked.emit(_depth_at(event.position.y))
			accept_event()


func _plot_height() -> float:
	return maxf(1.0, size.y - GRAPH_TOP - GRAPH_BOTTOM)


func _depth_at(y: float) -> float:
	var fraction := clampf((y - GRAPH_TOP) / _plot_height(), 0.0, 1.0)
	return roundf(lerpf(scenario.md_min, scenario.md_max, fraction))


func _y(depth: float) -> float:
	return GRAPH_TOP + inverse_lerp(scenario.md_min, scenario.md_max, depth) * _plot_height()


func _draw() -> void:
	if scenario.is_empty() or size.x < 100:
		return
	var font := get_theme_default_font()
	var interpretation_width := clampf(size.x * 0.31, 161.0, 230.0)
	var track_width := (size.x - RULER - interpretation_width - 9.0) * 0.5
	var borders := [RULER, RULER + track_width, RULER + track_width * 2.0, size.x - 9.0]
	var interpret_x: float = borders[2]
	var plot_bottom := size.y - GRAPH_BOTTOM
	var background := Color("#0e171d")
	draw_rect(Rect2(RULER, GRAPH_TOP, size.x - RULER - 9.0, _plot_height()), background)
	_draw_formations(font, interpret_x, interpretation_width)
	_draw_grid(font, borders, track_width, plot_bottom)
	_draw_traces(borders[0], borders[1], track_width)

	_title(font, L.t("Depth"), L.t("ft MD"), 10.0)
	_title(font, L.t("Gamma ray"), "0 – 140 API", RULER + 10.0)
	_title(font, L.t("Porosity"), "0 – 30 %", borders[1] + 10.0)
	_title(font, L.t("Supplied interpretation"), L.t("Formation units"), interpret_x + 10.0)

	if guided:
		var top_y := _y(scenario.target_top)
		var base_y := _y(scenario.target_base)
		var bracket_x: float = borders[3] - 10.0
		draw_rect(Rect2(RULER, top_y, size.x - RULER - 9.0, base_y - top_y), Color(1.0, 0.75, 0.36, 0.08))
		draw_line(Vector2(bracket_x, top_y), Vector2(bracket_x, base_y), UI.AMBER, 2.0)
		draw_line(Vector2(bracket_x - 9.0, top_y), Vector2(bracket_x, top_y), UI.AMBER, 2.0)
		draw_line(Vector2(bracket_x - 9.0, base_y), Vector2(bracket_x, base_y), UI.AMBER, 2.0)
	if top_pick >= scenario.md_min and base_pick > top_pick:
		var selection_y := _y(top_pick)
		draw_rect(Rect2(RULER, selection_y, size.x - RULER - 9.0, _y(base_pick) - selection_y), Color(0.21, 0.83, 0.81, 0.065 + pulse * 0.12))
	if hover_depth >= scenario.md_min:
		_draw_marker(font, hover_depth, " ", Color(0.70, 0.78, 0.81, 0.65))
		draw_string(font, Vector2(7.0, size.y - 4.0), L.t("Cursor  %.0f ft MD", hover_depth), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UI.CYAN)
	if top_pick >= scenario.md_min:
		_draw_marker(font, top_pick, "T", UI.AMBER)
	if base_pick >= scenario.md_min:
		_draw_marker(font, base_pick, "B", UI.CYAN)


func _title(font: Font, heading: String, unit: String, x: float) -> void:
	draw_string(font, Vector2(x, 20.0), heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UI.TEXT)
	draw_string(font, Vector2(x, 41.0), unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UI.MUTED)


func _draw_formations(font: Font, left: float, width: float) -> void:
	for unit in scenario.formation_units:
		var top_y := _y(unit.top)
		var base_y := _y(unit.base)
		var color := Color("#282a28")
		if unit.productive:
			color = Color("#584538")
		var bounds := Rect2(left, top_y, width, base_y - top_y)
		draw_rect(bounds, color)
		draw_line(Vector2(left, top_y), Vector2(left + width, top_y), Color("#796b56"), 1.0)
		var row_height := base_y - top_y
		for ridge in range(1, int(row_height / 6.0)):
			var line_y := top_y + float(ridge) * 6.0
			var offset := float(ridge % 3) - 1.0
			var layer_color := color.lightened(0.09) if ridge % 2 == 0 else color.darkened(0.14)
			draw_line(Vector2(left + 1.0, line_y), Vector2(left + width - 1.0, line_y + offset), layer_color, 1.0, true)
		if row_height >= 15.0:
			_draw_formation_label(font, L.t(unit.label), Rect2(left + 9.0, top_y, width - 25.0, row_height))


func _draw_formation_label(font: Font, words: String, bounds: Rect2) -> void:
	var line := ""
	var lines := PackedStringArray()
	for word in words.split(" "):
		var candidate := word if line.is_empty() else line + " " + word
		if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x > bounds.size.x and not line.is_empty():
			lines.append(line)
			line = word
		else:
			line = candidate
	lines.append(line)
	var baseline := bounds.position.y + (bounds.size.y - (lines.size() - 1) * 18.0) / 2.0 + 5.0
	for content in lines:
		var align := HORIZONTAL_ALIGNMENT_RIGHT if L.is_ar() else HORIZONTAL_ALIGNMENT_LEFT
		draw_string(font, Vector2(bounds.position.x, baseline), content, align, int(bounds.size.x), 15, UI.TEXT)
		baseline += 18.0


func _draw_grid(font: Font, borders: Array, track_width: float, bottom: float) -> void:
	var faint := Color(0.65, 0.73, 0.77, 0.12)
	for border in borders:
		draw_line(Vector2(border, GRAPH_TOP), Vector2(border, bottom), UI.LINE, 1.25)
	for track in 2:
		for division in range(1, 4):
			var x: float = borders[track] + track_width * division / 4.0
			draw_line(Vector2(x, GRAPH_TOP), Vector2(x, bottom), faint, 1.0)
	var span: float = scenario.md_max - scenario.md_min
	var tick_spacing := maxf(5.0, ceilf(span / 55.0) * 5.0)
	var depth := ceilf(float(scenario.md_min) / tick_spacing) * tick_spacing
	while depth <= scenario.md_max:
		var y := _y(depth)
		draw_line(Vector2(RULER - 7.0, y), Vector2(borders[2], y), faint, 1.0)
		draw_string(font, Vector2(7.0, y + 5.0), "%d" % int(depth), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UI.MUTED)
		depth += tick_spacing
	draw_line(Vector2(RULER, bottom), Vector2(borders[3], bottom), UI.LINE, 1.0)


func _draw_traces(gamma_x: float, porosity_x: float, width: float) -> void:
	if samples.size() < 2:
		return
	var gamma_line := PackedVector2Array()
	var porosity_line := PackedVector2Array()
	for sample in samples:
		var py := _y(sample.md)
		gamma_line.append(Vector2(gamma_x + clampf(sample.gamma / 140.0, 0.0, 1.0) * width, py))
		porosity_line.append(Vector2(porosity_x + clampf(sample.porosity / 30.0, 0.0, 1.0) * width, py))
	draw_polyline(gamma_line, GAMMA, 2.0, true)
	draw_polyline(porosity_line, POROSITY, 2.0, true)


func _draw_marker(font: Font, depth: float, code: String, color: Color) -> void:
	var y := _y(depth)
	draw_line(Vector2(RULER - 26.0, y), Vector2(size.x - 9.0, y), color, 1.65)
	if code != " ":
		draw_rect(Rect2(RULER - 26.0, y - 11.0, 19.0, 22.0), color)
		draw_string(font, Vector2(RULER - 22.5, y + 5.0), code, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UI.BG)
