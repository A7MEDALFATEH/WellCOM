extends Control
## A short sectional sweep for layer inspection and opening a new connection.

var elapsed := 1.0
var ink := Color("#76e2e7")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_process(false)


func sweep(color: Color) -> void:
	elapsed = 0.0
	ink = color
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	elapsed = minf(elapsed + delta / 0.58, 1.0)
	queue_redraw()
	if elapsed >= 1.0:
		set_process(false)


func _draw() -> void:
	if elapsed >= 1.0:
		return
	var y := lerpf(0.0, size.y, elapsed)
	var decay := sin(elapsed * PI)
	var start := size.x * 0.12
	var end := size.x * 0.88
	for line in 6:
		var strip := y - float(line) * 4.0
		var opacity := decay * (0.34 / float(line + 1))
		draw_line(Vector2(start, strip), Vector2(end, strip), Color(ink, opacity), 1.3, true)
