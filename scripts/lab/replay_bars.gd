extends Control

const UI = preload("res://scripts/ui.gd")
const L = preload("res://scripts/i18n.gd")

var actual := Vector2.ZERO
var displayed := Vector2.ZERO
var available := Vector2i.ZERO


func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func set_rates(a: float, b: float, has_a: bool, has_b: bool, reduced_motion: bool) -> void:
	actual = Vector2(maxf(a, 0.0), maxf(b, 0.0))
	available = Vector2i(int(has_a), int(has_b))
	if reduced_motion:
		displayed = actual
		set_process(false)
	else:
		set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	displayed = displayed.lerp(actual, 1.0 - exp(-10.0 * delta))
	if displayed.distance_to(actual) < 0.03:
		displayed = actual
		set_process(false)
	queue_redraw()


func _draw() -> void:
	if size.x < 180.0 or size.y < 64.0:
		return
	var font := get_theme_default_font()
	var ceiling := maxf(maxf(actual.x, actual.y), maxf(displayed.x, displayed.y))
	var track_width := size.x - 107.0
	var left := 37.0
	var track_height := 11.0
	var background := Color("#132128")
	draw_rect(Rect2(Vector2.ZERO, size), background)
	draw_rect(Rect2(Vector2.ZERO, size), UI.LINE, false, 1.0)
	var title := L.t("Oil rate [STB/day]")
	draw_string(font, Vector2(9, 17), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UI.MUTED)
	for index in range(2):
		var center := 31.0 + 23.0 * index
		var color := UI.CYAN if index == 0 else UI.AMBER
		var ink := color if available[index] else UI.MUTED
		draw_string(font, Vector2(11, center + 5.0), "A" if index == 0 else "B", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)
		var track := Rect2(left, center - track_height / 2.0, track_width, track_height)
		draw_rect(track, UI.LINE.darkened(0.33))
		if available[index] and ceiling > 0.0:
			var length := track_width * displayed[index] / ceiling
			draw_rect(Rect2(track.position, Vector2(length, track_height)), color.darkened(0.18))
			draw_line(track.position, track.position + Vector2(length, 0.0), color, 1.0, true)
		var value := "%.1f" % actual[index] if available[index] else "—"
		draw_string(font, Vector2(size.x - 68.0, center + 5.0), value, HORIZONTAL_ALIGNMENT_RIGHT, 59, 15, ink)
