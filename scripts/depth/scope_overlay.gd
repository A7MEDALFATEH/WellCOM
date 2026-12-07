extends Control
## Screen-space markers that stay on actual 3D sensor coordinates.

const UI := preload("res://scripts/ui.gd")

var well: SubViewportContainer
var tracking := false
var alarm := false
var time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR


func _process(delta: float) -> void:
	time += delta
	queue_redraw()


func _draw() -> void:
	var inset := Vector2(11, 11)
	var frame := Rect2(inset, size - inset * 2)
	for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
		var point: Vector2 = frame.position + frame.size * corner
		var horizontal: float = 1.0 - 2.0 * corner.x
		var vertical: float = 1.0 - 2.0 * corner.y
		var accent := Color(UI.CYAN, 0.55 if tracking else 0.27)
		draw_line(point, point + Vector2(horizontal * 16.0, 0), accent, 1.0)
		draw_line(point, point + Vector2(0, vertical * 13.0), accent, 1.0)

	if not is_instance_valid(well) or not well.visible or not is_instance_valid(well.tool):
		return
	var point: Vector2 = well.camera.unproject_position(well.tool.global_position + Vector3(0.0, 0.0, 0.56))
	if not frame.has_point(point):
		return
	var marker_color := UI.RED if alarm else UI.CYAN
	draw_line(point - Vector2(32, 0), point - Vector2(20, 0), Color(marker_color, 0.72), 1.25)
	draw_line(point + Vector2(20, 0), point + Vector2(32, 0), Color(marker_color, 0.72), 1.25)
	if well.collar_signal > 0.20:
		var ripple := 1.0 if well.reduced_motion else 0.5 + sin(time * 12.0) * 0.5
		draw_arc(point, 16.0 + ripple * 8.0, 0.0, TAU, 32, Color(UI.CYAN, well.collar_signal * 0.78), 1.8, true)
