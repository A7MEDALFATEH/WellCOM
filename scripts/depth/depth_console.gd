extends Control

const UI := preload("res://scripts/ui.gd")
const Engineering := preload("res://scripts/engineering.gd")
const WellView := preload("res://scripts/depth/well_view.gd")
const CclChart := preload("res://scripts/depth/ccl_chart.gd")
const TRAVEL_RATE := 14.0
const FINE_STEP := 0.5

var app
var data: Dictionary
var chart
var well
var end_well
var measurements: Label
var sensor_caption: Label
var marker_button: Button
var end_toggle: Button
var message: Label
var guide: Label
var hold_direction := 0
var hold_key := KEY_NONE
var sensor_md := 0.0
var correction := 0.0
var marker_index := -1
var inspection := true
var show_end := false
var placement: Dictionary


func setup(application) -> void:
	app = application
	data = app.state.case
	sensor_md = float(app.state.get("sensor_md", data.sensor_start))
	correction = float(app.state.get("correction", 0.0))
	marker_index = int(app.state.get("marker_index", -1))


func _ready() -> void:
	var page: VBoxContainer = UI.vbox(10)
	UI.fill(page)
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app.screen_title(page, "04 / 07", "Depth-Control Console", "Correlate casing depth, then place the full active span.")
	var columns: HBoxContainer = UI.hbox(10)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(columns)

	var physical: VBoxContainer = UI.vbox(6)
	var physical_panel: PanelContainer = UI.panel(physical)
	physical_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	physical_panel.size_flags_stretch_ratio = 1.08
	physical_panel.custom_minimum_size.x = 320.0
	columns.add_child(physical_panel)

	var physical_title: HBoxContainer = UI.hbox(6)
	physical.add_child(physical_title)
	sensor_caption = UI.label("Lateral cutaway" if data.trajectory == "horizontal" else "Cased well cutaway", 17)
	sensor_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	physical_title.add_child(sensor_caption)
	if data.trajectory == "horizontal":
		end_toggle = UI.button("End-on view", _toggle_end_view)
		end_toggle.tooltip_text = "Switch between the lateral section and the end-on bearing view."
		physical_title.add_child(end_toggle)
	var view_host := Control.new()
	view_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view_host.custom_minimum_size.y = 245.0
	physical.add_child(view_host)
	well = WellView.new()
	UI.fill(well)
	view_host.add_child(well)
	well.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	well.setup(data, "lateral" if data.trajectory == "horizontal" else "side")
	well.reduced_motion = bool(app.settings.get("reduced_motion", false))
	if data.trajectory == "horizontal":
		end_well = WellView.new()
		UI.fill(end_well)
		view_host.add_child(end_well)
		end_well.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		end_well.setup(data, "end")
		end_well.hide()
	physical.add_child(UI.label("● CCL sensor    ▮ Active interval    ═ Collar band", 14, UI.MUTED))
	physical.add_child(UI.label("Radial dimensions exaggerated • synthetic collar bands", 13, UI.MUTED))

	chart = CclChart.new()
	chart.setup(data, bool(app.state.get("guided", true)), float(app.state.picked_top), float(app.state.picked_base))
	chart.reference_selected.connect(_select_reference)
	var trace_panel: PanelContainer = UI.panel(chart)
	trace_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trace_panel.size_flags_stretch_ratio = 1.02
	columns.add_child(trace_panel)

	var controls: VBoxContainer = UI.vbox(6)
	var control_panel: PanelContainer = UI.panel(controls)
	control_panel.custom_minimum_size.x = 332.0
	control_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control_panel.size_flags_stretch_ratio = 0.92
	columns.add_child(control_panel)
	_build_controls(controls)
	_refresh()
	if placement.conflicts.is_empty():
		_set_message("Ready. Hold a travel control or use the fine steps.", UI.MUTED)


func _build_controls(controls: VBoxContainer) -> void:
	controls.add_child(UI.label("Placement controls", 17))
	measurements = UI.label("", 15, UI.CYAN)
	controls.add_child(measurements)

	var move: HBoxContainer = UI.hbox(5)
	controls.add_child(move)
	_hold_button(move, "Raise / Retract", -1)
	_hold_button(move, "Lower / Advance", 1)
	var steps: HBoxContainer = UI.hbox(5)
	controls.add_child(steps)
	_row_button(steps, "Fine Step −", func(): _fine(-1), "Move −0.5 ft MD.")
	_row_button(steps, "Stop", _stop_button, "Stop any continuous motion.")
	_row_button(steps, "Fine Step +", func(): _fine(1), "Move +0.5 ft MD.")

	var correlation_row: HBoxContainer = UI.hbox(5)
	controls.add_child(correlation_row)
	marker_button = _row_button(correlation_row, "Select Reference Marker", _cycle_reference)
	marker_button.tooltip_text = "Cycle the casing tally. You can also click a marker on the reference track."
	_row_button(correlation_row, "Align Correlation", _align, "Stop on the matching live CCL feature and align it to the selected casing-tally marker.")

	var inspect: HBoxContainer = UI.hbox(5)
	controls.add_child(inspect)
	var interval_button := _row_button(inspect, "Inspect Active Interval", _toggle_active)
	interval_button.toggle_mode = true
	interval_button.set_pressed_no_signal(true)
	interval_button.tooltip_text = "Show or hide the full active interval on the physical cutaway and depth plot."
	_row_button(inspect, "Reset Position", _reset, "Return the assembly to its starting position.")

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	controls.add_child(spacer)
	guide = UI.wrap("", 14, UI.MUTED)
	guide.custom_minimum_size.y = 34.0
	controls.add_child(guide)
	message = UI.wrap("", 14, UI.TEXT)
	message.custom_minimum_size.y = 36.0
	controls.add_child(message)
	var confirm: Button = UI.button("Confirm Placement", _confirm, "primary")
	confirm.tooltip_text = "Check the entire active span against the casing bands before continuing."
	controls.add_child(confirm)
	controls.add_child(UI.label("Hold W / S to travel  ·  Space to stop", 13, UI.MUTED))


func _hold_button(row: HBoxContainer, title: String, direction: int) -> void:
	var button := _row_button(row, title, Callable())
	button.tooltip_text = "Press and hold for continuous movement. Release to stop."
	button.button_down.connect(func(): _start_motion(direction))
	button.button_up.connect(_stop_motion)


func _row_button(row: HBoxContainer, title: String, action: Callable, help: String = "") -> Button:
	var button: Button = UI.button(title, action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 14)
	button.custom_minimum_size.y = 32.0
	button.tooltip_text = help
	row.add_child(button)
	return button


func _start_motion(direction: int) -> void:
	hold_direction = direction
	_set_message("Assembly travelling toward greater MD." if direction > 0 else "Assembly travelling toward smaller MD.", UI.CYAN)


func _stop_motion() -> void:
	if hold_direction != 0:
		hold_direction = 0
		if placement.get("conflicts", []).is_empty():
			_set_message("Motion stopped.", UI.MUTED)
	hold_key = KEY_NONE


func _stop_button() -> void:
	_stop_motion()
	_set_message("Assembly held at %.1f ft MD." % _indicated_depth(), UI.CYAN)


func _process(delta: float) -> void:
	if hold_direction != 0:
		_move(float(hold_direction) * delta * TRAVEL_RATE)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if hold_key == KEY_NONE:
			_stop_motion()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or event.echo:
		return
	var pressed_key: Key = event.physical_keycode
	if not event.pressed and pressed_key == hold_key:
		_stop_motion()
		return
	if not event.pressed:
		return
	match pressed_key:
		KEY_W, KEY_S:
			_start_motion(-1 if pressed_key == KEY_W else 1)
			hold_key = pressed_key
			get_viewport().set_input_as_handled()
		KEY_SPACE:
			_stop_button()
			get_viewport().set_input_as_handled()
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
			_fine(-1 if pressed_key == KEY_BRACKETLEFT else 1)
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_PAUSED] and is_instance_valid(message):
		_stop_motion()


func _move(distance: float) -> void:
	var moved := clampf(sensor_md + distance, float(data.md_min), float(data.md_max))
	if moved == sensor_md:
		_stop_motion()
		_set_message("Assembly has reached the displayed depth limit.", UI.AMBER)
		return
	sensor_md = moved
	_refresh()


func _fine(direction: int) -> void:
	_stop_motion()
	_move(float(direction) * FINE_STEP)
	app.sound("step")
	if placement.conflicts.is_empty():
		_set_message("Fine step %s0.5 ft MD." % ["+" if direction > 0 else "−"], UI.CYAN)


func _reset() -> void:
	_stop_motion()
	sensor_md = float(data.sensor_start)
	_refresh()
	_set_message("Assembly returned to its starting position.", UI.CYAN)


func _toggle_active() -> void:
	inspection = not inspection
	well.set_inspection(inspection)
	chart.inspection = inspection
	chart.queue_redraw()
	_set_message("Full active span is highlighted." if inspection else "Active interval highlight hidden. Depth readouts remain visible.", UI.MUTED)


func _toggle_end_view() -> void:
	show_end = not show_end
	well.visible = not show_end
	end_well.visible = show_end
	sensor_caption.text = "End-on view • ref. 0° at top" if show_end else "Lateral cutaway"
	end_toggle.text = "Lateral view" if show_end else "End-on view"
	_set_message("End-on bearing %.0f°. Adjust orientation on the Formation Cutaway." % float(app.state.angle) if show_end else "Showing the lateral cutaway.", UI.MUTED)


func _cycle_reference() -> void:
	_select_reference((marker_index + 1) % data.collars.size())


func _select_reference(index: int) -> void:
	marker_index = index
	_refresh()
	_set_message("Marker %02d selected at %.1f ft MD." % [marker_index + 1, float(data.collars[marker_index])], UI.AMBER)


func _align() -> void:
	_stop_motion()
	if marker_index < 0:
		_set_message("Select a casing-tally marker in the reference track first.", UI.AMBER)
		return
	var result: Dictionary = Engineering.align(data, sensor_md, float(data.collars[marker_index]))
	if bool(result.ok):
		correction = float(result.offset)
		_refresh()
		app.sound("step")
	_set_message(str(result.message), UI.CYAN if bool(result.ok) else UI.RED)


func _indicated_depth() -> float:
	return sensor_md + float(data.registration_error) - correction


func _refresh() -> void:
	app.state.sensor_md = sensor_md
	app.state.correction = correction
	app.state.marker_index = marker_index
	placement = Engineering.placement(data, sensor_md, float(app.state.picked_top), float(app.state.picked_base))
	var estimated_bias := _indicated_depth() - sensor_md
	var angle := float(app.state.angle)
	well.set_placement(sensor_md, float(placement.top), float(placement.base), angle, placement.conflicts)
	if is_instance_valid(end_well):
		end_well.set_placement(sensor_md, float(placement.top), float(placement.base), angle)
	chart.sensor_md = sensor_md
	chart.correction = correction
	chart.live_readout = _indicated_depth()
	chart.active = Vector2(float(placement.top) + estimated_bias, float(placement.base) + estimated_bias)
	chart.conflicts = placement.conflicts
	chart.selected = marker_index
	chart.queue_redraw()
	var status := "CCL sensor MD    %.1f ft    ·    CCL %+.2f" % [_indicated_depth(), Engineering.ccl(data, sensor_md)]
	if data.trajectory == "horizontal":
		status += "\nSensor TVD   %.1f ft    ·    lateral" % Engineering.tvd(data, sensor_md)
	status += "\nSensor → active center    %+.1f ft" % float(data.sensor_offset)
	status += "\nActive top / base    %.1f / %.1f ft MD" % [float(placement.top) + estimated_bias, float(placement.base) + estimated_bias]
	if not is_zero_approx(estimated_bias):
		status += "\nRegistration pending • indicated depths"
	measurements.text = status
	marker_button.text = "Reference %02d · %.0f ft" % [marker_index + 1, float(data.collars[marker_index])] if marker_index >= 0 else "Select Reference Marker"
	if bool(app.state.get("guided", true)):
		if not is_zero_approx(estimated_bias):
			guide.text = "Match a peak in the live run to its casing-tally peak and select Align Correlation."
		elif not placement.conflicts.is_empty():
			guide.text = "Move until both ends of the amber active span clear the collar."
		else:
			guide.text = "Place the amber active span inside your marked pay and clear of all collars."
	else:
		guide.text = "Marked interval %.0f–%.0f ft MD. Collar bands ±%.2f ft from tally centers." % [float(app.state.picked_top), float(app.state.picked_base), float(data.collar_half_width)]
	if not placement.conflicts.is_empty():
		var overlap: Dictionary = placement.conflicts[0]
		_set_message("× Collar overlap %.2f–%.2f ft MD." % [float(overlap.top), float(overlap.base)], UI.RED)


func _confirm() -> void:
	_stop_motion()
	if not is_equal_approx(correction, float(data.registration_error)):
		_set_message("× Align the live run to the casing tally before confirming placement.", UI.RED)
		return
	if not bool(placement.valid):
		_set_message(str(placement.message), UI.RED)
		return
	app.state.placement = placement.duplicate(true)
	app.state.applied = false
	app.state.connections = Engineering.initial_connections(data)
	app.state.erase("outcome")
	app.sound("step")
	app.go("formation")


func _set_message(content: String, color: Color) -> void:
	message.text = content
	message.add_theme_color_override("font_color", color)
