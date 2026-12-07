extends VBoxContainer

const UI = preload("res://scripts/ui.gd")
const L = preload("res://scripts/i18n.gd")
const Engineering = preload("res://scripts/engineering.gd")
const FormationPlot = preload("res://scripts/front/formation_plot.gd")

var app
var scenario: Dictionary
var guided := true
var picking_top := true
var top_pick := -1.0
var base_pick := -1.0
var chart: Control
var core: SampleCore
var top_button: Button
var base_button: Button
var hint: Label
var status: Label
var proceed: Button


func setup(host: Control) -> void:
	app = host


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	scenario = app.state.case
	guided = app.state.guided
	top_pick = _restored_pick("picked_top")
	base_pick = _restored_pick("picked_base")
	picking_top = app.state.get("pick_boundary_top", top_pick < 0.0 or base_pick >= 0.0)
	app.screen_title(self, "02", "Well Intelligence", L.t("%s  /  Synthetic teaching case", L.t(scenario.title)))
	var content := UI.hbox(14)
	UI.fill(content)
	add_child(content)

	var log_layout := UI.vbox(7)
	log_layout.add_child(UI.heading(L.t("Formation logs"), 23))
	chart = FormationPlot.new()
	chart.layout_direction = Control.LAYOUT_DIRECTION_LTR
	chart.name = "FormationTracks"
	chart.motion_settings = app.settings
	chart.configure(scenario, Engineering.log_samples(scenario), guided)
	chart.depth_picked.connect(_record_pick)
	chart.custom_minimum_size = Vector2(607, 308)
	UI.fill(chart)
	log_layout.add_child(chart)
	log_layout.add_child(UI.wrap(L.t("Gamma ray and porosity describe rock properties. Use the supplied interpretation to identify the target interval."), 15, UI.MUTED))
	var log_panel := UI.panel(log_layout)
	UI.fill(log_panel)
	content.add_child(log_panel)

	var right := _make_controls()
	right.custom_minimum_size.x = 370
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(right)
	chart.depth_focused.connect(core.show_depth)
	_refresh()


func _restored_pick(key: String) -> float:
	var value: Variant = app.state.get(key)
	if value is float or value is int:
		if float(value) >= scenario.md_min and float(value) <= scenario.md_max:
			return float(value)
	return -1.0


func _make_controls() -> Control:
	var layout := UI.vbox(6)
	layout.add_child(UI.heading(L.t("Mark the productive interval"), 24))
	hint = UI.wrap("", 16, UI.MUTED)
	hint.custom_minimum_size.y = 39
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
	fine.layout_direction = Control.LAYOUT_DIRECTION_LTR
	var shallower := UI.button(L.t("−1 ft"), _adjust_pick.bind(-1.0))
	shallower.tooltip_text = L.t("Move the selected pick one foot toward shallower measured depth.")
	var deeper := UI.button(L.t("+1 ft"), _adjust_pick.bind(1.0))
	deeper.tooltip_text = L.t("Move the selected pick one foot toward deeper measured depth.")
	for button in [shallower, deeper]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fine.add_child(button)
	layout.add_child(fine)
	status = UI.wrap("", 15, UI.MUTED)
	status.custom_minimum_size.y = 35
	layout.add_child(status)

	layout.add_child(HSeparator.new())
	if scenario.trajectory == "horizontal":
		layout.add_child(UI.label(L.t("Lateral reference"), 16, UI.CYAN))
		layout.add_child(UI.wrap(L.t("Picks are measured depth. The true vertical reference depth is %.0f ft.", float(scenario.ref_tvd)), 15))
	else:
		layout.add_child(UI.label(L.t("Rock properties"), 16, UI.CYAN))
		layout.add_child(UI.wrap(L.t("Permeability %.0f md describes flow. Rock hardness describes resistance. %s.", [float(scenario.permeability), L.t(scenario.hardness)]), 15))

	core = SampleCore.new()
	core.scenario = scenario
	core.custom_minimum_size.y = 43
	layout.add_child(core)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(spacer)
	proceed = UI.button(L.t("Open Tool Workshop  →"), _continue, "primary")
	proceed.custom_minimum_size.y = 39
	proceed.name = "OpenToolWorkshop"
	layout.add_child(proceed)
	return UI.panel(layout)


func _pick_boundary(top: bool) -> void:
	picking_top = top
	app.state["pick_boundary_top"] = picking_top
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
	if advance:
		app.sound("step")
	app.state["pick_boundary_top"] = picking_top
	_refresh()


func _adjust_pick(delta: float) -> void:
	var current := top_pick if picking_top else base_pick
	if current < 0.0:
		current = roundf((float(scenario.md_min) + float(scenario.md_max)) * 0.5)
	_record_pick(clampf(current + delta, scenario.md_min, scenario.md_max), false)


func _refresh() -> void:
	top_button.text = L.t("Top [T]     %s", _pick_text(top_pick))
	base_button.text = L.t("Base [B]     %s", _pick_text(base_pick))
	top_button.set_pressed_no_signal(picking_top)
	base_button.set_pressed_no_signal(not picking_top)
	chart.set_picks(top_pick, base_pick)
	core.set_markers(top_pick, base_pick)
	var complete := top_pick >= 0.0 and base_pick >= 0.0 and top_pick < base_pick
	proceed.disabled = not complete

	var active := L.t("top" if picking_top else "base")
	if guided:
		if top_pick < 0.0 or base_pick < 0.0:
			hint.text = L.t("Click the %s boundary of the bracketed interval on the logs.", active)
		else:
			hint.text = L.t("Check both picks against the bracketed interval.")
	else:
		hint.text = L.t("Read the interpretation and click the logs to mark the %s.", active)

	if top_pick < 0.0 or base_pick < 0.0:
		status.text = L.t("Selecting %s. Click the logs or use the fine controls.", active)
		status.add_theme_color_override("font_color", UI.MUTED)
	elif not complete:
		status.text = L.t("The top must be shallower than the base.")
		status.add_theme_color_override("font_color", UI.RED)
	else:
		status.text = L.t("%.0f ft marked along the well.", base_pick - top_pick)
		status.add_theme_color_override("font_color", UI.CYAN)


func _pick_text(depth: float) -> String:
	if depth < 0.0:
		return L.t("Unmarked")
	return L.t("%.0f ft MD", depth)


func _continue() -> void:
	app.go("workshop")


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode if event.physical_keycode else event.keycode:
			KEY_T:
				_pick_boundary(true)
				get_viewport().set_input_as_handled()
			KEY_B:
				_pick_boundary(false)
				get_viewport().set_input_as_handled()


class SampleCore extends Control:
	var scenario: Dictionary
	var cursor := -1.0
	var top := -1.0
	var base := -1.0

	func show_depth(depth: float) -> void:
		cursor = depth
		queue_redraw()

	func set_markers(top_depth: float, base_depth: float) -> void:
		top = top_depth
		base = base_depth
		queue_redraw()

	func _draw() -> void:
		var height := size.y - 10.0
		for sample in scenario.formation_units:
			var left := _x(sample.top)
			var right := _x(sample.base)
			var color := Color("#9f754b") if sample.productive else Color("#584a43")
			draw_rect(Rect2(left, 5.0, right - left, height), color)
			for i in 4:
				var y := 10.0 + i * (height - 13.0) / 3.0
				draw_line(Vector2(left, y + 1.0), Vector2(right, y - 1.0), color.lightened(0.13), 1.0, true)
		draw_rect(Rect2(2.0, 5.0, size.x - 4.0, height), UI.LINE, false, 1.0)
		if top >= float(scenario.md_min):
			_marker(top, UI.AMBER)
		if base >= float(scenario.md_min):
			_marker(base, UI.CYAN)
		if cursor >= float(scenario.md_min):
			_marker(cursor, Color("#e0ddd3"))

	func _marker(depth: float, color: Color) -> void:
		var x := _x(depth)
		draw_line(Vector2(x, 2.0), Vector2(x, size.y - 2.0), color, 2.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 5.0, 0.0), Vector2(x + 5.0, 0.0), Vector2(x, 7.0)]), color)

	func _x(depth: float) -> float:
		return lerpf(2.0, size.x - 2.0, inverse_lerp(float(scenario.md_min), float(scenario.md_max), depth))
