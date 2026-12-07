extends VBoxContainer

const UI = preload("res://scripts/ui.gd")
const Engineering = preload("res://scripts/engineering.gd")
const FormationPlot = preload("res://scripts/front/formation_plot.gd")

var app
var scenario: Dictionary
var guided := true
var picking_top := true
var top_pick := -1.0
var base_pick := -1.0
var chart: Control
var top_button: Button
var base_button: Button
var hint: Label
var status: Label
var proceed: Button


func setup(host: Control) -> void:
	app = host


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	scenario = app.state.case
	guided = app.state.guided
	top_pick = _restored_pick("picked_top")
	base_pick = _restored_pick("picked_base")
	picking_top = top_pick < 0.0 or base_pick >= 0.0
	app.screen_title(self, "02", "Well Intelligence", "%s  /  Synthetic teaching case" % str(scenario.title))
	var content := UI.hbox(16)
	UI.fill(content)
	add_child(content)

	var log_layout := UI.vbox(10)
	log_layout.add_child(UI.label("Formation logs", 21))
	chart = FormationPlot.new()
	chart.name = "FormationTracks"
	chart.configure(scenario, Engineering.log_samples(scenario), guided)
	chart.depth_picked.connect(_record_pick)
	chart.custom_minimum_size = Vector2(620, 320)
	UI.fill(chart)
	log_layout.add_child(chart)
	log_layout.add_child(UI.wrap("Gamma ray and porosity describe rock properties. Use the supplied interpretation to identify the target interval.", 15, UI.MUTED))
	var log_panel := UI.panel(log_layout)
	UI.fill(log_panel)
	content.add_child(log_panel)

	var right := _make_controls()
	right.custom_minimum_size.x = 375
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(right)
	_refresh()


func _restored_pick(key: String) -> float:
	var value: Variant = app.state.get(key)
	if value is float or value is int:
		if float(value) >= scenario.md_min and float(value) <= scenario.md_max:
			return float(value)
	return -1.0


func _make_controls() -> Control:
	var layout := UI.vbox(8)
	layout.add_child(UI.label("Mark the productive interval", 23))
	hint = UI.wrap("", 17, UI.MUTED)
	hint.custom_minimum_size.y = 42
	layout.add_child(hint)
	top_button = UI.button("", _pick_boundary.bind(true))
	top_button.name = "MarkTop"
	top_button.toggle_mode = true
	layout.add_child(top_button)
	base_button = UI.button("", _pick_boundary.bind(false))
	base_button.name = "MarkBase"
	base_button.toggle_mode = true
	layout.add_child(base_button)

	var fine := UI.hbox(8)
	var shallower := UI.button("−1 ft", _adjust_pick.bind(-1.0))
	shallower.tooltip_text = "Move the selected pick one foot toward shallower measured depth."
	var deeper := UI.button("+1 ft", _adjust_pick.bind(1.0))
	deeper.tooltip_text = "Move the selected pick one foot toward deeper measured depth."
	for button in [shallower, deeper]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fine.add_child(button)
	layout.add_child(fine)
	status = UI.wrap("", 16, UI.MUTED)
	status.custom_minimum_size.y = 37
	layout.add_child(status)

	var divider := HSeparator.new()
	layout.add_child(divider)
	if scenario.trajectory == "horizontal":
		layout.add_child(UI.label("Lateral reference", 17, UI.CYAN))
		layout.add_child(UI.wrap("Logs and picks are in measured depth. Reference true vertical depth is %.0f ft. Orientation is assessed separately." % float(scenario.ref_tvd), 16))
	else:
		layout.add_child(UI.label("Rock properties", 17, UI.CYAN))
		layout.add_child(UI.wrap("Target permeability %.0f md. Rock hardness: %s. Permeability describes flow. Hardness describes cutting resistance." % [float(scenario.permeability), scenario.hardness], 16))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(spacer)
	proceed = UI.button("Open Tool Workshop  →", _continue, "primary")
	proceed.name = "OpenToolWorkshop"
	layout.add_child(proceed)
	return UI.panel(layout)


func _pick_boundary(top: bool) -> void:
	picking_top = top
	_refresh()


func _record_pick(depth: float, advance: bool = true) -> void:
	if picking_top:
		top_pick = depth
		app.state.picked_top = depth
		if advance and base_pick < 0.0:
			picking_top = false
	else:
		base_pick = depth
		app.state.picked_base = depth
	_refresh()


func _adjust_pick(delta: float) -> void:
	var current := top_pick if picking_top else base_pick
	if current < 0.0:
		current = roundf((float(scenario.md_min) + float(scenario.md_max)) * 0.5)
	_record_pick(clampf(current + delta, scenario.md_min, scenario.md_max), false)


func _refresh() -> void:
	top_button.text = "Top [T]     " + _pick_text(top_pick)
	base_button.text = "Base [B]     " + _pick_text(base_pick)
	top_button.set_pressed_no_signal(picking_top)
	base_button.set_pressed_no_signal(not picking_top)
	chart.set_picks(top_pick, base_pick)
	var complete := top_pick >= 0.0 and base_pick >= 0.0 and top_pick < base_pick
	proceed.disabled = not complete

	var active := "top" if picking_top else "base"
	if guided:
		if top_pick < 0.0 or base_pick < 0.0:
			hint.text = "Click the " + active + " boundary of the bracketed interval on the logs."
		else:
			hint.text = "Check both picks against the bracketed interval."
	else:
		hint.text = "Read the interpretation and click the logs to mark the " + active + "."

	if top_pick < 0.0 or base_pick < 0.0:
		status.text = "Selecting " + active + "  ·  Click the logs or use the fine controls."
		status.add_theme_color_override("font_color", UI.MUTED)
	elif not complete:
		status.text = "The top must be shallower than the base."
		status.add_theme_color_override("font_color", UI.RED)
	else:
		status.text = "%.0f ft marked along the well  ·  Selecting %s" % [base_pick - top_pick, active]
		status.add_theme_color_override("font_color", UI.CYAN)


func _pick_text(depth: float) -> String:
	if depth < 0.0:
		return "Unmarked"
	return "%.0f ft MD" % depth


func _continue() -> void:
	app.go("workshop")


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_T:
				_pick_boundary(true)
				get_viewport().set_input_as_handled()
			KEY_B:
				_pick_boundary(false)
				get_viewport().set_input_as_handled()
