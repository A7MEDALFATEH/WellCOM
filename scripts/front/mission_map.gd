extends VBoxContainer

const UI = preload("res://scripts/ui.gd")
const L = preload("res://scripts/i18n.gd")
const Engineering = preload("res://scripts/engineering.gd")

const PADS := {
	"A": Vector2(0.27, 0.34),
	"B": Vector2(0.71, 0.25),
	"C": Vector2(0.70, 0.72),
	"D": Vector2(0.28, 0.73),
}

var app
var cases: Array
var selected: Dictionary
var guided := true
var cards: Dictionary = {}
var pads: Dictionary = {}
var map_art: FieldDrawing
var case_title: Label
var case_meta: Label
var case_brief: Label
var case_objective: Label
var mode_copy: Label
var guided_button: Button
var challenge_button: Button


func setup(host: Control) -> void:
	app = host


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	app.screen_title(self, "01", "Mission Map", "Pick a well on the field map and receive your assignment.")
	cases = Engineering.missions()
	var previous: Dictionary = app.state.get("case", {})
	guided = app.state.get("map_guided", app.state.get("guided", true))

	var content := UI.hbox(14)
	UI.fill(content)
	add_child(content)
	content.add_child(_make_field())

	var detail := _make_detail()
	detail.custom_minimum_size.x = 377
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(detail)
	_select_case(app.state.get("map_preview_case", previous.get("id", "A")))
	_set_mode(guided)


func _make_field() -> Control:
	var field := Control.new()
	field.layout_direction = Control.LAYOUT_DIRECTION_LTR
	field.clip_contents = true
	field.custom_minimum_size = Vector2(620, 395)
	UI.fill(field)

	map_art = FieldDrawing.new()
	map_art.pads = PADS
	map_art.settings = app.settings
	map_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.add_child(map_art)
	map_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var field_name := UI.heading(L.t("Kirkuk training field"), 24, Color("#fff2d5"))
	field_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.add_child(field_name)
	field_name.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	field_name.offset_left = 18
	field_name.offset_right = -68
	field_name.offset_top = 9
	field_name.offset_bottom = 45
	field_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var compass := UI.mono(L.t("▲ N"), 14, Color("#fff2d5"))
	compass.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	compass.offset_left = -54
	compass.offset_right = -12
	compass.offset_top = 18
	compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.add_child(compass)

	var legend := UI.label(L.t("Select a pad    ·    Keyboard 1–4"), 15, Color("#e0d2b0"))
	legend.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	legend.offset_left = 18
	legend.offset_bottom = -11
	legend.offset_top = -41
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.add_child(legend)

	for scenario in cases:
		var card := _make_card(scenario)
		var pad := Button.new()
		pad.name = "Pad" + str(scenario.id)
		pad.flat = true
		pad.focus_mode = Control.FOCUS_NONE
		pad.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pad.tooltip_text = card.tooltip_text
		pad.pressed.connect(_select_case.bind(str(scenario.id)))
		pad.add_theme_stylebox_override("hover", UI.box(Color(0.48, 0.88, 0.92, 0.18), UI.CYAN, 0, 2))
		field.add_child(pad)
		pads[scenario.id] = pad
		field.add_child(card)
		cards[scenario.id] = card

	field.resized.connect(_position_cards.bind(field))
	_position_cards(field)
	return field


func _make_card(scenario: Dictionary) -> Button:
	var short_name := {
		"A": "Find the Pay",
		"B": "Damage Zone",
		"C": "Producer Upgrade",
		"D": "Horizontal Well",
	}
	var card := UI.button("%s  /  %s" % [scenario.id, L.t(short_name[scenario.id])], _select_case.bind(str(scenario.id)))
	card.name = "Mission" + str(scenario.id)
	card.toggle_mode = true
	card.tooltip_text = L.t(scenario.objective)
	card.custom_minimum_size = Vector2(187, 40)
	card.add_theme_stylebox_override("normal", UI.box(Color("#16302c"), Color("#a9976a"), 6, 5))
	card.add_theme_stylebox_override("hover", UI.box(Color("#233e31"), Color("#d5b378"), 6, 5))
	card.add_theme_stylebox_override("pressed", UI.box(Color("#173b3b"), UI.CYAN, 6, 5))
	card.add_theme_stylebox_override("hover_pressed", UI.box(Color("#22534b"), UI.CYAN, 6, 5))
	return card


func _position_cards(field: Control) -> void:
	for id in cards:
		var card: Button = cards[id]
		var pad: Button = pads[id]
		var center: Vector2 = field.size * PADS[id]
		pad.size = Vector2(74.0, 54.0)
		pad.position = (center - pad.size * 0.5).round()
		card.size = card.custom_minimum_size
		card.position = (center + Vector2(-card.size.x * 0.5, 31.0)).round()


func _make_detail() -> Control:
	var detail := UI.vbox(5)
	detail.add_child(UI.label(L.t("FIELD BRIEFING"), 14, UI.AMBER))

	case_title = UI.wrap("", 27)
	case_title.add_theme_font_override("font", L.font(true) if L.is_ar() else UI.HEADING)
	detail.add_child(case_title)
	case_meta = UI.label("", 15, UI.CYAN)
	detail.add_child(case_meta)
	detail.add_child(UI.label(L.t("Synthetic teaching case"), 14, UI.MUTED))

	case_brief = UI.wrap("", 15)
	detail.add_child(case_brief)
	detail.add_child(HSeparator.new())
	detail.add_child(UI.label(L.t("Your objective"), 16, UI.AMBER))
	case_objective = UI.wrap("", 15)
	detail.add_child(case_objective)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_child(spacer)
	detail.add_child(UI.label(L.t("Instruction mode"), 15, UI.MUTED))

	var options := UI.hbox(7)
	var mode_group := ButtonGroup.new()
	guided_button = UI.button(L.t("Guided Mode"), _set_mode.bind(true))
	guided_button.name = "GuidedMode"
	challenge_button = UI.button(L.t("Challenge Mode"), _set_mode.bind(false))
	challenge_button.name = "ChallengeMode"
	for option in [guided_button, challenge_button]:
		option.toggle_mode = true
		option.button_group = mode_group
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		options.add_child(option)
	detail.add_child(options)

	mode_copy = UI.wrap("", 14, UI.MUTED)
	mode_copy.custom_minimum_size.y = 27
	detail.add_child(mode_copy)
	var launch := UI.button(L.t("Open Well Intelligence  →"), _launch, "primary")
	launch.custom_minimum_size.y = 40
	launch.name = "OpenWellIntelligence"
	detail.add_child(launch)

	return UI.panel(detail)


func _select_case(case_id: String) -> void:
	var previous: String = selected.get("id", "")
	selected = Engineering.mission(case_id)
	if selected.is_empty():
		selected = cases[0]
	app.state["map_preview_case"] = selected.id
	for id in cards:
		cards[id].set_pressed_no_signal(id == selected.id)
	map_art.selected = selected.id
	map_art.queue_redraw()
	case_title.text = L.t(selected.title)
	case_meta.text = "%s  ·  %s" % [L.t(str(selected.trajectory).capitalize()), L.t(selected.status)]
	case_brief.text = L.t(selected.brief)
	case_objective.text = L.t(selected.objective)
	if not previous.is_empty() and previous != selected.id:
		app.sound("step")


func _set_mode(show_guidance: bool) -> void:
	guided = show_guidance
	app.state["map_guided"] = guided
	guided_button.set_pressed_no_signal(guided)
	challenge_button.set_pressed_no_signal(not guided)
	if guided:
		mode_copy.text = L.t("Follow one hint at a time and use log cues.")
	else:
		mode_copy.text = L.t("Interpret the logs without solution highlights.")


func _launch() -> void:
	app.start_mission(selected.id, guided)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_4:
			var index: int = event.keycode - KEY_1
			_select_case(cases[index].id)
			get_viewport().set_input_as_handled()


class FieldDrawing extends Control:
	var pads: Dictionary
	var settings: Dictionary
	var selected := "A"
	var phase := 0.0

	func _process(delta: float) -> void:
		if settings.get("reduced_motion", false):
			if not is_zero_approx(phase):
				phase = 0.0
				queue_redraw()
			return
		phase = fposmod(phase + delta, 2.0)
		queue_redraw()

	func _draw() -> void:
		if size.x < 20.0:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color("#463f2c"))
		_draw_contours()
		_draw_grid()
		var control_pad := size * Vector2(0.49, 0.51)
		for id in pads:
			_draw_road(control_pad, size * pads[id], id == selected)
		_draw_control_pad(control_pad)
		for id in pads:
			_draw_well_pad(size * pads[id], id == selected, id == "D")

	func _draw_contours() -> void:
		var colors := ["#514633", "#594a32", "#605134", "#695736", "#735d3b", "#78623c", "#7e6843", "#886e45", "#8f7448", "#94794c", "#9a7e4e"]
		var center := size * Vector2(0.20, 0.60)
		for i in range(colors.size()):
			var developed := PackedVector2Array()
			var radius := (1.23 - float(i) * 0.095) * size.x
			for step in 96:
				var angle := float(step) * TAU / 96.0
				var ridge := 1.0 + 0.15 * cos(3.0 * angle + float(i) * 0.18) + 0.08 * sin(angle * 5.0 + float(i) * 0.25)
				developed.append(center + Vector2(cos(angle), sin(angle) * 0.64) * radius * ridge)
			draw_colored_polygon(developed, Color(colors[i]))
			developed.append(developed[0])
			draw_polyline(developed, Color(0.82, 0.70, 0.46, 0.18), 1.0, true)

		for i in 165:
			var x := fposmod(float(i * 61 + 23), maxf(1.0, size.x - 20.0)) + 10.0
			var y := fposmod(float(i * 149 + 37), maxf(1.0, size.y - 20.0)) + 10.0
			draw_circle(Vector2(x, y), 1.0 + float(i % 4) * 0.42, Color(0.19, 0.15, 0.10, 0.23))

	func _draw_grid() -> void:
		var grid := Color(0.98, 0.87, 0.64, 0.09)
		for step in range(1, 8):
			var x := size.x * float(step) / 8.0
			draw_line(Vector2(x, 0), Vector2(x, size.y), grid)
		for step in range(1, 7):
			var y := size.y * float(step) / 7.0
			draw_line(Vector2(0, y), Vector2(size.x, y), grid)
		var edge := Color(0.15, 0.19, 0.13, 0.6)
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, 52)), edge)
		draw_rect(Rect2(Vector2(0, size.y - 44), Vector2(size.x, 44)), edge)

	func _draw_road(start: Vector2, finish: Vector2, active: bool) -> void:
		var knuckle := Vector2(lerpf(start.x, finish.x, 0.33), start.y)
		var bend := Vector2(knuckle.x, lerpf(start.y, finish.y, 0.86))
		var trail := PackedVector2Array([start, knuckle, bend, finish])
		draw_polyline(trail, Color("#332d22"), 8.0, true)
		draw_polyline(trail, Color("#b3a07a"), 3.0, true)
		if active:
			draw_polyline(trail, Color("#70cfca"), 2.0, true)

	func _draw_control_pad(center: Vector2) -> void:
		draw_rect(Rect2(center - Vector2(30, 19), Vector2(60, 38)), Color("#c1a970"))
		draw_rect(Rect2(center - Vector2(25, 14), Vector2(50, 28)), Color("#3e4c39"))
		for x in [-16.0, 0.0, 16.0]:
			draw_rect(Rect2(center + Vector2(x - 3.0, -8), Vector2(6.0, 16.0)), Color("#c8d0a9"))

	func _draw_well_pad(center: Vector2, active: bool, lateral: bool) -> void:
		var pad := Rect2(center - Vector2(37.0, 27.0), Vector2(74.0, 54.0))
		draw_rect(pad.grow(3.0), Color("#473d28"))
		draw_rect(pad, Color("#ac945f"))
		draw_rect(pad.grow(-5.0), Color("#6d6746"))
		draw_rect(pad.grow(-5.0), UI.CYAN if active else Color("#c6ac73"), false, 1.5)
		if active:
			var radius := 23.0 + phase * 13.0
			draw_arc(center, radius, 0.0, TAU, 48, Color(0.43, 0.94, 0.85, 0.70 - phase * 0.26), 2.0, true)
		var ink := Color("#d5ede5") if active else Color("#f1d8a0")
		var tower := PackedVector2Array([center + Vector2(-10, 14), center + Vector2(-2, -19), center + Vector2(2, -19), center + Vector2(10, 14)])
		draw_polyline(tower, ink, 2.5, true)
		for y in [-7.0, 1.0, 9.0]:
			draw_line(center + Vector2(-7, y), center + Vector2(7, y), ink, 1.5, true)
		if lateral:
			draw_polyline(PackedVector2Array([center + Vector2(3, 12), center + Vector2(12, 20), center + Vector2(29, 20)]), UI.CYAN, 2.0, true)
