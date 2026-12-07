extends Control

const DURATION := 0.38
var _progress := 1.0
var _dir := 1.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	layout_direction = LAYOUT_DIRECTION_LTR
	finish()


func play(forward: bool, rtl: bool) -> void:
	_dir = 1.0 if forward != rtl else -1.0
	_progress = 0.0
	show()
	set_process(true)
	queue_redraw()


func finish() -> void:
	_progress = 1.0
	set_process(false)
	hide()


func _process(delta: float) -> void:
	_progress = minf(1.0, _progress + delta / DURATION)
	if _progress >= 1.0:
		finish()
		return
	queue_redraw()


func _draw() -> void:
	if _progress >= 1.0:
		return
	var fade := pow(1.0 - _progress, 1.8)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.036, 0.08, 0.12, fade * 0.66))
	var edge := lerpf(-size.x * 0.12, size.x * 1.12, ease(_progress, 0.65))
	if _dir < 0.0:
		edge = size.x - edge
	for band in range(3):
		var x := edge - _dir * float(band) * 22.0
		var start := Vector2(x + 64.0 * _dir, 0.0)
		var end := Vector2(x - 64.0 * _dir, size.y)
		draw_line(start, end, Color(0.49, 0.89, 0.93, fade * 0.30 / (band + 1)), 2.0, true)
