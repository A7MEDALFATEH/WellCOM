extends Control

const GRID := Color("32434a")
const AXIS := Color("738891")
const TEXT := Color("bccdd1")
const ACTUAL := Color("73ebec")
const REFERENCE := Color("b4c1c5")
const BASELINE := Color("f1b96d")

var maximum_drawdown := 500.0
var drawdown := 0.0
var actual_pi := 0.0
var ideal_pi := 0.0
var baseline_pi := -1.0


func set_values(maximum: float, operating: float, actual: float, ideal: float, baseline := -1.0) -> void:
	maximum_drawdown = maxf(maximum, 1.0)
	drawdown = clampf(operating, 0.0, maximum_drawdown)
	actual_pi = maxf(actual, 0.0)
	ideal_pi = maxf(ideal, 0.0)
	baseline_pi = baseline
	queue_redraw()


func _draw() -> void:
	if size.x < 200.0 or size.y < 140.0:
		return
	var font := get_theme_default_font()
	var bounds := Rect2(Vector2(69, 27), size - Vector2(89, 81))
	var unrounded_max := maxf(1.0, maximum_drawdown * maxf(maxf(actual_pi, ideal_pi), baseline_pi))
	var magnitude := pow(10.0, floorf(log(unrounded_max / 4.0) / log(10.0)))
	var rate_max := ceilf(unrounded_max / (magnitude * 4.0)) * magnitude * 4.0
	var bottom_left := Vector2(bounds.position.x, bounds.end.y)
	for index in range(5):
		var fraction := float(index) / 4.0
		var y := lerpf(bounds.end.y, bounds.position.y, fraction)
		var x := lerpf(bounds.position.x, bounds.end.x, fraction)
		draw_line(Vector2(bounds.position.x, y), Vector2(bounds.end.x, y), GRID)
		draw_line(Vector2(x, bounds.position.y), Vector2(x, bounds.end.y), GRID)
		_caption(font, Vector2(0, y + 5), _number(rate_max * fraction), 13, TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 58)
		_caption(font, Vector2(x - 37, bounds.end.y + 20), _number(maximum_drawdown * fraction), 13, TEXT, HORIZONTAL_ALIGNMENT_CENTER, 74)
	draw_line(bottom_left, bounds.position, AXIS, 1.3, true)
	draw_line(bottom_left, bounds.end, AXIS, 1.3, true)
	_caption(font, Vector2(bounds.position.x, 16), "Oil rate [STB/day]", 14, TEXT)
	_caption(font, Vector2(bounds.position.x, bounds.end.y + 45), "Drawdown Δp [psi]", 14, TEXT, HORIZONTAL_ALIGNMENT_CENTER, int(bounds.size.x))
	var actual_end := _point(bounds, maximum_drawdown, maximum_drawdown * actual_pi, rate_max)
	var ideal_end := _point(bounds, maximum_drawdown, maximum_drawdown * ideal_pi, rate_max)
	if baseline_pi >= 0.0:
		var baseline_end := _point(bounds, maximum_drawdown, maximum_drawdown * baseline_pi, rate_max)
		draw_dashed_line(bottom_left, baseline_end, BASELINE, 2.0, 3.0, true, true)
	draw_line(bottom_left, actual_end, ACTUAL, 3.0, true)
	draw_dashed_line(bottom_left, ideal_end, REFERENCE, 1.8, 9.0, true, true)
	var operating := _point(bounds, drawdown, drawdown * actual_pi, rate_max)
	draw_dashed_line(Vector2(operating.x, bounds.end.y), operating, ACTUAL.darkened(0.32), 1.4, 5.0, true, true)
	draw_circle(operating, 8.0, Color("102027"), true, -1.0, true)
	draw_circle(operating, 5.0, ACTUAL, true, -1.0, true)
	var point_label := "Operating point  ·  %s STB/day" % _number(drawdown * actual_pi)
	var label_width := font.get_string_size(point_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 17.0
	var label_at := Vector2(clampf(operating.x + 12.0, bounds.position.x + 4.0, bounds.end.x - label_width), maxf(operating.y - 32.0, bounds.position.y + 3.0))
	draw_rect(Rect2(label_at, Vector2(label_width, 22.0)), Color("15282e"))
	_caption(font, label_at + Vector2(8.0, 15.0), point_label, 13, ACTUAL)


func _point(bounds: Rect2, x: float, y: float, rate_max: float) -> Vector2:
	return Vector2(bounds.position.x + bounds.size.x * x / maximum_drawdown, bounds.end.y - bounds.size.y * y / rate_max)


func _caption(font: Font, at: Vector2, value: String, font_size: int, color: Color, alignment := HORIZONTAL_ALIGNMENT_LEFT, width := -1) -> void:
	draw_string(font, at, value, alignment, width, font_size, color)


func _number(value: float) -> String:
	return "%d" % roundi(value) if is_equal_approx(value, roundf(value)) else "%.1f" % value
