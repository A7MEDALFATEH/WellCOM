extends Control

const GRID := Color("32434a")
const TEXT := Color("bccdd1")
const ACTUAL := Color("73ebec")
const REFERENCE := Color("91a3a9")

var segments: Array = []
func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_segments(values: Array) -> void:
	segments = values
	queue_redraw()


func _draw() -> void:
	if segments.is_empty() or size.x < 200.0 or size.y < 92.0:
		return
	var font := get_theme_default_font()
	var bounds := Rect2(Vector2(42.0, 13.0), size - Vector2(53.0, 45.0))
	var max_pi := 0.001
	for segment: Dictionary in segments:
		max_pi = maxf(max_pi, maxf(segment.ideal, segment.actual))
	var slot := bounds.size.x / float(segments.size())
	var half_width := minf(37.0, slot / 4.0)
	for line in range(3):
		var fraction := float(line) / 2.0
		var y := bounds.end.y - fraction * bounds.size.y
		draw_line(Vector2(bounds.position.x, y), Vector2(bounds.end.x, y), GRID)
		draw_string(font, Vector2(1.0, y + 4.0), "%.2f" % [fraction * max_pi], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, TEXT)
	for index in range(segments.size()):
		var segment: Dictionary = segments[index]
		var center := bounds.position.x + slot * (float(index) + 0.5)
		var reference_height: float = bounds.size.y * segment.ideal / max_pi
		var actual_height: float = bounds.size.y * segment.actual / max_pi
		draw_rect(Rect2(center - half_width, bounds.end.y - reference_height, half_width * 2.0, reference_height), Color("23363d"))
		draw_rect(Rect2(center - half_width, bounds.end.y - reference_height, half_width * 2.0, reference_height), REFERENCE, false, 1.2)
		draw_rect(Rect2(center - half_width + 2.0, bounds.end.y - maxf(actual_height, 1.0), half_width * 2.0 - 4.0, maxf(actual_height, 1.0)), ACTUAL)
		draw_string(font, Vector2(center - slot / 2.0, bounds.end.y + 20.0), "%s  ·  f %.2f" % [segment.label, segment.factor], HORIZONTAL_ALIGNMENT_CENTER, slot, 12, TEXT)
