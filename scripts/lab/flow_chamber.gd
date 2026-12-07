extends Control
## Schematic of connected flow. The pressure chart carries the quantitative data.

const CASING := Color("#9eb6bc")
const SHADE := Color("#111d24")
const FLOW := Color("#78edec")
const ROCK := [Color("#553728"), Color("#77482f"), Color("#a06945"), Color("#6a432d")]

var horizontal := false
var tracks := PackedFloat32Array()
var phase := 0.0
var speed := 0.0
var show_flow := false
var reduced_motion := false


func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func set_conditions(outcome: Dictionary, lateral: bool, reduce: bool) -> void:
	horizontal = lateral
	reduced_motion = reduce
	var actual := float(outcome.get("q_actual", 0.0))
	var ideal := float(outcome.get("q_ideal", 0.0))
	var efficiency := clampf(actual / ideal, 0.0, 1.0) if ideal > 0.0 else 0.0
	tracks.clear()
	if horizontal:
		for segment: Dictionary in outcome.get("segments", []):
			tracks.push_back(clampf(float(segment.get("factor", 0.0)), 0.0, 1.0))
	else:
		var coverage := float(outcome.get("coverage", 0.0))
		for index in range(4):
			tracks.push_back(clampf(coverage * 4.0 - index, 0.0, 1.0))
	speed = lerpf(0.30, 1.05, efficiency)
	show_flow = actual > 0.0
	set_process(show_flow and not reduced_motion)
	queue_redraw()


func _process(delta: float) -> void:
	phase = fposmod(phase + delta * speed, 1.0)
	queue_redraw()


func _draw() -> void:
	if size.x < 120.0 or size.y < 45.0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), SHADE)
	var rock_bounds := Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0))
	var strata_step := rock_bounds.size.y / ROCK.size()
	for index in range(ROCK.size()):
		var strip := Rect2(rock_bounds.position + Vector2(0.0, strata_step * index), Vector2(rock_bounds.size.x, strata_step))
		draw_rect(strip, ROCK[index])
		for point in range(13):
			var cell := strip.size.x / 13.0
			var x := strip.position.x + cell * point
			var y := strip.position.y + 3.0 + float((point * 11 + index * 7) % 11) * (strata_step - 6.0) / 11.0
			var glint: Color = ROCK[index].lightened(0.13) if point % 2 == 0 else ROCK[index].darkened(0.17)
			draw_line(Vector2(x, y), Vector2(x + cell * 0.83, minf(strip.end.y, y + 2.0)), glint, 1.0, true)

	var bore_center := rock_bounds.get_center()
	var bore_rect := Rect2(bore_center.x - 19.0, rock_bounds.position.y, 38.0, rock_bounds.size.y)
	if horizontal:
		bore_rect = Rect2(rock_bounds.position.x, bore_center.y - 12.0, rock_bounds.size.x, 24.0)
	draw_rect(bore_rect.grow(5.0), Color("#cab49b"))
	draw_rect(bore_rect, CASING)
	draw_rect(bore_rect.grow(-4.0), Color("#315764"))
	draw_rect(bore_rect.grow(-7.0), SHADE)

	for index in range(tracks.size()):
		var strength := tracks[index]
		if strength <= 0.0:
			continue
		var spread := (float(index) + 1.0) / (tracks.size() + 1.0)
		for side: float in [-1.0, 1.0]:
			var tip := Vector2(bore_center.x + side * (34.0 + strength * 34.0), size.y * spread + side * 2.0)
			var mouth := Vector2(bore_center.x + side * 11.0, size.y * spread)
			if horizontal:
				tip = Vector2(size.x * spread - side * 8.0, bore_center.y + side * (17.0 + strength * (size.y * 0.24)))
				mouth = Vector2(size.x * spread, bore_center.y + side * 5.5)
			_draw_track(tip, mouth, index, strength)

	draw_rect(rock_bounds.grow(1.0), Color("#54636a"), false, 1.0)


func _draw_track(tip: Vector2, mouth: Vector2, index: int, strength: float) -> void:
	draw_line(tip, mouth, Color("#2e221b"), 6.0, true)
	draw_line(tip, mouth, Color("#bc916a"), 1.2, true)
	if not show_flow:
		return
	var points := 2 if strength > 0.43 else 1
	for marker in range(points):
		var travel := fposmod(phase + 0.23 * index + float(marker) / points, 1.0)
		var at := tip.lerp(mouth, travel)
		draw_circle(at, 5.0, Color(FLOW, 0.19), true, -1.0, true)
		draw_line(tip.lerp(mouth, maxf(travel - 0.13, 0.0)), at, Color(FLOW, 0.64), 2.0, true)
		draw_circle(at, 2.3, FLOW, true, -1.0, true)
