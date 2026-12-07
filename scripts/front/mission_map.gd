extends VBoxContainer

const UI = preload("res://scripts/ui.gd")
const Engineering = preload("res://scripts/engineering.gd")

var app
var cases: Array
var selected: Dictionary
var guided := true
var cards := {}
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
	add_theme_constant_override("separation", 14)
	app.screen_title(self, "01", "Mission Map", "Choose a teaching case and how much guidance to show.")
	cases = Engineering.missions()
	var previous: Dictionary = app.state.get("case", {})
	guided = app.state.get("guided", true)

	var content := UI.hbox(16)
	UI.fill(content)
	add_child(content)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	UI.fill(grid)
	content.add_child(grid)
	for scenario in cases:
		var card := _make_card(scenario)
		grid.add_child(card)
		cards[scenario.id] = card

	var detail := _make_detail()
	detail.custom_minimum_size.x = 390
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(detail)
	_select_case(previous.get("id", "A"))
	_set_mode(guided)


func _make_card(scenario: Dictionary) -> Button:
	var card := Button.new()
	card.name = "Mission" + str(scenario.id)
	card.toggle_mode = true
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.tooltip_text = scenario.objective
	card.custom_minimum_size = Vector2(310, 160)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("normal", _card_style(Color("#14212a"), UI.LINE))
	card.add_theme_stylebox_override("hover", _card_style(Color("#1a2b35"), UI.MUTED))
	card.add_theme_stylebox_override("pressed", _card_style(Color("#233039"), UI.AMBER))
	card.add_theme_stylebox_override("hover_pressed", _card_style(Color("#25333c"), UI.AMBER))
	card.pressed.connect(_select_case.bind(str(scenario.id)))

	var layout := UI.vbox(7)
	card.add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = 17
	layout.offset_right = -17
	layout.offset_top = 13
	layout.offset_bottom = -13
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var art := CaseSection.new()
	art.case_id = scenario.id
	art.custom_minimum_size.y = 58
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(art)

	var card_title := UI.label("%s  /  %s" % [scenario.id, str(scenario.title)], 21)
	card_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(card_title)

	var card_caption := UI.label(_case_meta(scenario), 15, UI.MUTED)
	card_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(card_caption)
	return card


func _card_style(background: Color, outline: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = outline
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	return style


func _make_detail() -> Control:
	var detail := UI.vbox(7)
	var teaching := UI.label("SYNTHETIC TEACHING CASE", 14, UI.CYAN)
	detail.add_child(teaching)
	case_title = UI.heading("", 30)
	detail.add_child(case_title)
	case_meta = UI.label("", 16, UI.MUTED)
	detail.add_child(case_meta)
	case_brief = UI.wrap("", 16)
	detail.add_child(case_brief)
	detail.add_child(UI.label("Objective", 15, UI.AMBER))
	case_objective = UI.wrap("", 16)
	detail.add_child(case_objective)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_child(spacer)
	detail.add_child(UI.label("Instruction mode", 16, UI.MUTED))
	var options := UI.hbox(8)
	var mode_group := ButtonGroup.new()
	guided_button = UI.button("Guided Mode", _set_mode.bind(true))
	challenge_button = UI.button("Challenge Mode", _set_mode.bind(false))
	for option in [guided_button, challenge_button]:
		option.toggle_mode = true
		option.button_group = mode_group
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		options.add_child(option)
	detail.add_child(options)
	mode_copy = UI.wrap("", 15, UI.MUTED)
	mode_copy.custom_minimum_size.y = 29
	detail.add_child(mode_copy)
	var launch := UI.button("Open Well Intelligence  →", _launch, "primary")
	launch.name = "OpenWellIntelligence"
	detail.add_child(launch)
	return UI.panel(detail)


func _select_case(case_id: String) -> void:
	selected = Engineering.mission(case_id)
	if selected.is_empty():
		selected = cases[0]
	for id in cards:
		cards[id].set_pressed_no_signal(id == selected.id)
	case_title.text = str(selected.title)
	case_meta.text = _case_meta(selected)
	case_brief.text = selected.brief
	case_objective.text = selected.objective


func _case_meta(scenario: Dictionary) -> String:
	return "%s  ·  %s" % [str(scenario.trajectory).capitalize(), str(scenario.status).capitalize()]


func _set_mode(show_guidance: bool) -> void:
	guided = show_guidance
	guided_button.set_pressed_no_signal(guided)
	challenge_button.set_pressed_no_signal(not guided)
	if guided:
		mode_copy.text = "Follow one hint at a time and use log cues."
	else:
		mode_copy.text = "Interpret the logs without solution highlights."


func _launch() -> void:
	app.start_mission(selected.id, guided)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_4:
			var index: int = event.keycode - KEY_1
			_select_case(cases[index].id)
			get_viewport().set_input_as_handled()


class CaseSection extends Control:
	var case_id := "A"

	func _draw() -> void:
		var bounds := Rect2(Vector2.ZERO, size)
		draw_rect(bounds, Color("#10181f"))
		var rock := [Color("#604632"), Color("#8a6243"), Color("#a77750"), Color("#715644")]
		var thickness := size.y / 4.0
		for i in range(rock.size()):
			var y := i * thickness
			draw_rect(Rect2(0.0, y, size.x, thickness), rock[i])
			for j in range(9):
				if i == 2 and j % 3 == 0:
					continue
				var x: float = (j * 83 + i * 29) % maxi(1, int(size.x))
				draw_line(Vector2(x, y + thickness - 3.0), Vector2(minf(x + 30, size.x), y + thickness - 5.0), Color(0.96, 0.77, 0.57, 0.28), 1.0)
		var bore_x := size.x * 0.38
		var bore := PackedVector2Array([Vector2(bore_x, -2.0), Vector2(bore_x, size.y + 2.0)])
		if case_id == "B":
			draw_rect(Rect2(bore_x - 20, 0, 40, size.y), Color(0.27, 0.15, 0.12, 0.52))
		if case_id == "D":
			var elbow := size.y * 0.61
			bore = PackedVector2Array([Vector2(bore_x, -2.0), Vector2(bore_x, elbow - 10.0), Vector2(bore_x + 5.0, elbow - 2.0), Vector2(bore_x + 14.0, elbow), Vector2(size.x * 0.86, elbow)])
		draw_polyline(bore, Color("#d6c6ad"), 10.0, true)
		draw_polyline(bore, Color("#344a55"), 6.0, true)
		var highlight := Color("#f0c376")
		match case_id:
			"A":
				draw_rect(Rect2(bore_x - 13.0, thickness * 2.0, 26.0, thickness), highlight, false, 1.5)
			"B":
				draw_line(Vector2(bore_x, thickness * 2.55), Vector2(bore_x + 44.0, thickness * 2.4), highlight, 2.5, true)
			"C":
				for index in range(3):
					var y := thickness * 1.38 + index * 4.0
					draw_line(Vector2(bore_x - 20, y), Vector2(bore_x + 20, y), Color("#74ccd0"), 1.8, true)
				draw_rect(Rect2(bore_x - 13.0, thickness * 2.35, 26.0, thickness), highlight, false, 1.5)
			"D":
				draw_circle(Vector2(size.x * 0.68, size.y * 0.61), 10.0, highlight, false, 1.6, true)
				draw_line(Vector2(size.x * 0.68, size.y * 0.61), Vector2(size.x * 0.68 + 11.0, size.y * 0.61 - 12.0), highlight, 2.0, true)
