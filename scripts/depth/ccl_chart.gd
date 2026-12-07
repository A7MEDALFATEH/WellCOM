extends Control

signal reference_selected(index: int)

const Engineering := preload("res://scripts/engineering.gd")
const UI := preload("res://scripts/ui.gd")
const L := preload("res://scripts/i18n.gd")

var case_data: Dictionary
var correction := 0.0
var sensor_md := 0.0
var live_readout := 0.0
var selected := -1
var guided := false
var picked_top := 0.0
var picked_base := 0.0
var active := Vector2.ZERO
var conflicts: Array = []
var inspection := true
var collar_strength := 0.0


func setup(data: Dictionary, show_guidance: bool, mark_top: float, mark_base: float) -> void:
	case_data = data
	guided = show_guidance
	picked_top = mark_top
	picked_base = mark_base
	custom_minimum_size = Vector2(292.0, 300.0)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = L.t("Click a collar in the reference track to select it.")
	layout_direction = Control.LAYOUT_DIRECTION_LTR


func _gui_input(event: InputEvent) -> void:
	if case_data.is_empty():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.position.x < size.x * 0.53:
			return
		var index := -1
		var smallest_gap := 24.0
		for candidate in case_data.collars.size():
			var gap := absf(event.position.y - _y(float(case_data.collars[candidate])))
			if gap < smallest_gap:
				index = candidate
				smallest_gap = gap
		if index >= 0:
			reference_selected.emit(index)
			accept_event()


func _draw() -> void:
	if case_data.is_empty() or size.y <= 80.0:
		return
	var font := get_theme_default_font()
	var plot := Rect2(48.0, 54.0, size.x - 54.0, size.y - 88.0)
	var live_x := plot.position.x + plot.size.x * 0.30
	var ref_x := plot.position.x + plot.size.x * 0.76
	var guide_alpha := Color(UI.CYAN, 0.10)
	var divider := (live_x + ref_x) * 0.5
	draw_rect(plot, Color("#091820"))
	draw_rect(Rect2(divider, plot.position.y, plot.end.x - divider, plot.size.y), Color("#101f2a"))
	draw_string(font, Vector2(4, 21), L.t("Casing Collar Locator"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UI.TEXT)
	_track_header(font, live_x, L.t("LIVE RUN"), UI.CYAN)
	_track_header(font, ref_x, L.t("REFERENCE"), UI.MUTED)
	if guided:
		var top := _y(picked_top)
		var base := _y(picked_base)
		draw_rect(Rect2(plot.position.x, top, plot.size.x, maxf(base - top, 1.0)), guide_alpha)
		draw_line(Vector2(plot.position.x, top), Vector2(plot.end.x, top), Color(UI.AMBER, 0.78), 1.0)
		draw_line(Vector2(plot.position.x, base), Vector2(plot.end.x, base), Color(UI.AMBER, 0.78), 1.0)

	var minimum := float(case_data.md_min)
	var maximum := float(case_data.md_max)
	for tick in range(0, 11):
		var md := roundf(lerpf(minimum, maximum, float(tick) / 10.0))
		var y := _y(md)
		var major := tick % 2 == 0
		var grid := Color(UI.LINE, 1.0 if major else 0.34)
		draw_line(Vector2(plot.position.x - 5.0, y), Vector2(plot.end.x, y), grid)
		if major:
			draw_string(font, Vector2(4.0, y + 4.0), "%d" % md, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UI.MUTED)
	draw_line(Vector2(plot.position.x, plot.position.y), Vector2(plot.position.x, plot.end.y), UI.LINE)
	draw_line(Vector2(divider, plot.position.y), Vector2(divider, plot.end.y), UI.LINE)
	draw_string(font, Vector2(4, size.y - 7.0), L.t("ft MD"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UI.MUTED)
	draw_string(font, Vector2(plot.position.x + 5.0, size.y - 7.0), L.t("Peak amplitude • relative units"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UI.MUTED)

	var live := PackedVector2Array()
	var reference := PackedVector2Array()
	var amplitude := minf(50.0, plot.size.x * 0.19)
	var bias := float(case_data.registration_error) - correction
	for step in range(0, 221):
		var md := lerpf(minimum, maximum, float(step) / 220.0)
		var y := _y(md)
		live.append(Vector2(live_x + amplitude * Engineering.ccl(case_data, md - bias), y))
		reference.append(Vector2(ref_x + amplitude * Engineering.ccl(case_data, md, false), y))
	draw_polyline(reference, Color("#97aabc"), 1.8, true)
	draw_polyline(live, Color(UI.CYAN, 0.12), 6.2, true)
	draw_polyline(live, UI.CYAN, 2.0, true)

	for index in case_data.collars.size():
		var reference_md := float(case_data.collars[index])
		var y := _y(reference_md)
		var is_selected: bool = selected == index
		var color: Color = UI.AMBER if is_selected else UI.MUTED
		var start_x := ref_x - 28.0
		draw_line(Vector2(start_x, y), Vector2(plot.end.x, y), Color(color, 0.46), 1.0)
		draw_circle(Vector2(start_x, y), 4.5 if is_selected else 3.0, color)
		draw_string(font, Vector2(start_x - 23.0, y + 4.0), "%02d" % (index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)
	if inspection:
		var top := _y(active.x)
		var base := _y(active.y)
		draw_line(Vector2(plot.position.x + 4.0, top), Vector2(plot.position.x + 4.0, base), UI.AMBER, 4.0)
		draw_line(Vector2(plot.position.x + 4.0, top), Vector2(plot.position.x + 12.0, top), UI.AMBER, 2.0)
		draw_line(Vector2(plot.position.x + 4.0, base), Vector2(plot.position.x + 12.0, base), UI.AMBER, 2.0)
	for overlap in conflicts:
		var top := _y(float(overlap.top))
		var base := _y(float(overlap.base))
		var overlap_band := Rect2(plot.position.x + 13.0, top, plot.size.x - 15.0, maxf(3.0, base - top))
		draw_rect(overlap_band, Color(UI.RED, 0.32))
		draw_rect(overlap_band, Color(UI.RED, 0.85), false, 1.0)
	var cursor_y := _y(live_readout)
	draw_line(Vector2(plot.position.x + 13.0, cursor_y), Vector2(divider - 2.0, cursor_y), Color(UI.CYAN, 0.64))
	var cursor := Vector2(live_x + amplitude * Engineering.ccl(case_data, sensor_md), cursor_y)
	if collar_strength > 0.18:
		draw_circle(cursor, 9.0 + 5.0 * collar_strength, Color(UI.CYAN, 0.14 * collar_strength), true, -1, true)
		draw_circle(cursor, 8.5, Color(UI.CYAN, collar_strength * 0.84), false, 1.5, true)
	draw_circle(cursor, 4.7, UI.CYAN, true, -1, true)


func _track_header(font: Font, center: float, title: String, ink: Color) -> void:
	var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(font, Vector2(center - width * 0.5, 43), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)


func _y(md: float) -> float:
	var depth_fraction := inverse_lerp(float(case_data.md_min), float(case_data.md_max), md)
	return lerpf(54.0, size.y - 34.0, clampf(depth_fraction, 0.0, 1.0))
