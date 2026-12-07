extends Control

const UI := preload("res://scripts/ui.gd")
const L := preload("res://scripts/i18n.gd")
const Engineering := preload("res://scripts/engineering.gd")
const WellView := preload("res://scripts/depth/well_view.gd")
const RevealOverlay := preload("res://scripts/depth/reveal_overlay.gd")

var app
var data: Dictionary
var method: Dictionary
var placement: Dictionary
var baseline: Array
var angle := 0.0
var well
var end_well
var reveal_overlay: RevealOverlay
var status: Label
var view_status: Label
var bearing_value: Label
var bearing_slider: HSlider
var before_button: Button
var after_button: Button
var proceed_button: Button
var segment_values: Array[Label] = []
var segment_bars: Array[ProgressBar] = []
var showing_after := false
var layer_state: Dictionary


func setup(application) -> void:
	app = application
	data = app.state.case
	method = Engineering.tool(str(app.state.method))
	placement = app.state.placement
	baseline = Engineering.initial_connections(data)
	angle = Engineering.effective_angle(data, method, float(app.state.angle))
	showing_after = bool(app.state.get("applied", false)) and bool(app.state.get("formation_after_view", true))
	layer_state = app.state.get("formation_layers", {})


func _ready() -> void:
	var page: VBoxContainer = UI.vbox(10)
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app.screen_title(page, "05 / 07", "Formation Cutaway", "Inspect the confirmed placement and its modeled connections.")
	var rows: HBoxContainer = UI.hbox(10)
	rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(rows)
	_build_cutaway(rows)
	if data.trajectory == "horizontal":
		_build_end_on(rows)
	_build_controls(rows)
	_update_visuals()
	_set_status(_applied_status() if showing_after else "Inspect the layers at this confirmed depth, then apply the simulated completion.")


func _build_cutaway(parent: HBoxContainer) -> void:
	var rendered: VBoxContainer = UI.vbox(7)
	var panel: PanelContainer = UI.panel(rendered)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 1.68
	panel.custom_minimum_size.x = 345.0
	parent.add_child(panel)

	var strip: HBoxContainer = UI.hbox(6)
	rendered.add_child(strip)
	var title: Label = UI.heading(L.t("Lateral section" if data.trajectory == "horizontal" else "Longitudinal section"), 23)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.add_child(title)
	view_status = UI.mono(L.t("BEFORE"), 13, UI.AMBER)
	strip.add_child(view_status)

	var frame := Control.new()
	frame.clip_contents = true
	frame.custom_minimum_size.y = 180.0
	UI.fill(frame)
	rendered.add_child(frame)
	well = WellView.new()
	frame.add_child(well)
	well.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	well.setup(data, "lateral" if data.trajectory == "horizontal" else "oblique")
	well.reduced_motion = bool(app.settings.get("reduced_motion", false))
	reveal_overlay = RevealOverlay.new()
	frame.add_child(reveal_overlay)
	reveal_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if data.trajectory == "horizontal":
		rendered.add_child(UI.wrap(L.t("Heel → toe • measured depth increases to the right"), 13, UI.MUTED))
	rendered.add_child(UI.wrap(L.t("Illustrative geometry • radial dimensions exaggerated"), 13, UI.MUTED))
	rendered.add_child(UI.wrap(L.t("Cyan motes indicate inflow from connected productive rock."), 13, UI.MUTED))


func _build_end_on(parent: HBoxContainer) -> void:
	var rendered: VBoxContainer = UI.vbox(6)
	var panel: PanelContainer = UI.panel(rendered)
	panel.custom_minimum_size.x = 285.0
	panel.size_flags_horizontal = Control.SIZE_FILL
	parent.add_child(panel)
	rendered.add_child(UI.heading(L.t("End-on orientation"), 22))
	rendered.add_child(UI.label(L.t("0° at top · clockwise"), 13, UI.MUTED))
	end_well = WellView.new()
	UI.fill(end_well)
	end_well.custom_minimum_size.y = 150.0
	rendered.add_child(end_well)
	end_well.setup(data, "end")
	end_well.reduced_motion = bool(app.settings.get("reduced_motion", false))
	if bool(app.state.get("guided", true)):
		end_well.show_sector(float(data.target_angle), float(data.sector_half_width))

	rendered.add_child(UI.label(L.t("Segment productivity"), 16, UI.TEXT))
	rendered.add_child(UI.label(L.t("Modeled PI [STB/day/psi]"), 13, UI.MUTED))
	for segment in data.segments:
		var row: HBoxContainer = UI.hbox(7)
		rendered.add_child(row)
		row.add_child(UI.mono(str(segment.id), 13, UI.MUTED))
		var track := ProgressBar.new()
		track.layout_direction = Control.LAYOUT_DIRECTION_LTR
		track.show_percentage = false
		track.min_value = 0.0
		track.max_value = 0.25
		track.step = 0.0001
		track.custom_minimum_size.y = 12.0
		track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		track.add_theme_stylebox_override("background", UI.box(Color("#283945"), UI.LINE, 1, 2))
		track.add_theme_stylebox_override("fill", UI.box(UI.CYAN, UI.CYAN, 1, 2))
		row.add_child(track)
		segment_bars.append(track)
		var value: Label = UI.mono("0.000", 13)
		row.add_child(value)
		segment_values.append(value)


func _build_controls(parent: HBoxContainer) -> void:
	var lateral: bool = data.trajectory == "horizontal"
	var controls: VBoxContainer = UI.vbox(5 if lateral else 7)
	var panel: PanelContainer = UI.panel(controls)
	panel.size_flags_horizontal = Control.SIZE_FILL if lateral else Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 1.05
	panel.custom_minimum_size.x = 390.0
	parent.add_child(panel)

	controls.add_child(UI.heading(L.t("Confirmed assembly position"), 21))
	var readings := L.t("Sensor %.1f ft MD · Active %.1f–%.1f ft MD", [float(placement.sensor_md), float(placement.top), float(placement.base)])
	if lateral:
		readings = L.t("Sensor %.1f ft MD · %.1f ft TVD\nActive interval %.1f–%.1f ft MD", [float(placement.sensor_md), Engineering.tvd(data, float(placement.sensor_md)), float(placement.top), float(placement.base)])
	controls.add_child(UI.wrap(readings, 15, UI.CYAN))
	controls.add_child(UI.wrap(L.t(str(method.get("label", ""))), 15, UI.TEXT))

	if data.trajectory == "horizontal":
		_build_orientation_controls(controls)
	else:
		controls.add_child(UI.wrap(L.t(Engineering.tool_effect(data, method)), 14, UI.MUTED))
		controls.add_child(UI.wrap(L.t("Profile %.2f · damage thickness %.2f  [schematic radial units]", [float(method.reach), float(data.damage_radius)]), 14, UI.MUTED))

	controls.add_child(UI.label(L.t("Inspect Layers"), 17))
	var layer_row: HBoxContainer = UI.hbox(5)
	controls.add_child(layer_row)
	for name in ["Casing", "Cement", "Damage", "Rock"]:
		var layer := _small_button(layer_row, name, Callable())
		layer.toggle_mode = true
		var layer_visible := bool(layer_state.get(name, true))
		layer.set_pressed_no_signal(layer_visible)
		layer.toggled.connect(_toggle_layer.bind(name))
		layer.tooltip_text = L.t("Show or hide this layer. A pressed button means visible.")
		well.set_layer(name, layer_visible)
		if is_instance_valid(end_well):
			end_well.set_layer(name, layer_visible)

	var view_modes: HBoxContainer = UI.hbox(6)
	controls.add_child(view_modes)
	var comparisons := ButtonGroup.new()
	before_button = _small_button(view_modes, "Before", func(): _show_after(false))
	after_button = _small_button(view_modes, "After", func(): _show_after(true))
	before_button.name = "BeforeCompletion"
	after_button.name = "AfterCompletion"
	for button in [before_button, after_button]:
		button.toggle_mode = true
		button.button_group = comparisons
	before_button.tooltip_text = L.t("Show the baseline connections from this same camera.")
	after_button.tooltip_text = L.t("Show the simulated result from this same camera.")
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	controls.add_child(spacer)
	status = UI.wrap("", 14, UI.MUTED)
	status.custom_minimum_size.y = 38.0
	controls.add_child(status)
	var apply := UI.button(L.t("Apply Simulated Completion"), _apply, "primary")
	apply.name = "ApplyCompletion"
	controls.add_child(apply)
	proceed_button = UI.button(L.t("Open Production Lab"), func(): app.go("lab"))
	proceed_button.name = "OpenProductionLab"
	controls.add_child(proceed_button)


func _build_orientation_controls(parent: VBoxContainer) -> void:
	var half := float(data.sector_half_width)
	var target := float(data.target_angle)
	parent.add_child(UI.wrap(L.t("Interpreted sector %.0f°–%.0f° from reference", [target - half, target + half]), 14, UI.MUTED))
	bearing_value = UI.mono("", 15)
	bearing_value.tooltip_text = L.t("Keyboard shortcuts are comma and period to rotate 10°.")
	parent.add_child(bearing_value)
	var can_rotate := bool(method.oriented)
	if not can_rotate:
		parent.add_child(UI.wrap(L.t("This system holds 0°. Choose HOPS in the workshop to adjust bearing."), 14, UI.MUTED))
		return
	bearing_slider = HSlider.new()
	bearing_slider.layout_direction = Control.LAYOUT_DIRECTION_LTR
	bearing_slider.min_value = 0.0
	bearing_slider.max_value = 359.0
	bearing_slider.step = 1.0
	bearing_slider.value = angle
	bearing_slider.tooltip_text = L.t("Set the clockwise bearing without changing measured depth.")
	bearing_slider.custom_minimum_size.y = 23.0
	parent.add_child(bearing_slider)
	bearing_slider.value_changed.connect(_rotate)
	var controls: HBoxContainer = UI.hbox(6)
	parent.add_child(controls)
	_small_button(controls, "Rotate −10°", func(): _rotate(angle - 10.0))
	_small_button(controls, "Rotate +10°", func(): _rotate(angle + 10.0))


func _small_button(parent: HBoxContainer, title: String, action: Callable) -> Button:
	var button: Button = UI.button(L.t(title), action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 14)
	parent.add_child(button)
	return button


func _process(_delta: float) -> void:
	well.reduced_motion = bool(app.settings.get("reduced_motion", false))
	if is_instance_valid(end_well):
		end_well.reduced_motion = well.reduced_motion


func _unhandled_key_input(event: InputEvent) -> void:
	if data.trajectory != "horizontal" or not bool(method.oriented):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_COMMA:
				_rotate(angle - 10.0)
			KEY_PERIOD:
				_rotate(angle + 10.0)
			_:
				return
		get_viewport().set_input_as_handled()


func _rotate(value: float) -> void:
	var bearing := Engineering.effective_angle(data, method, value)
	if is_equal_approx(bearing, angle):
		return
	angle = bearing
	app.state.angle = angle
	if is_instance_valid(bearing_slider):
		bearing_slider.set_value_no_signal(angle)
	if bool(app.state.get("applied", false)):
		app.state.applied = false
		app.state.connections = baseline.duplicate(true)
		app.state.erase("outcome")
		showing_after = false
		app.state.formation_after_view = false
	_update_visuals()
	_set_status("Bearing changed. Confirmed sensor and active depths remain fixed.", UI.CYAN)
	app.sound("step")


func _toggle_layer(enabled: bool, layer: String) -> void:
	well.set_layer(layer, enabled)
	if is_instance_valid(end_well):
		end_well.set_layer(layer, enabled)
	layer_state[layer] = enabled
	app.state.formation_layers = layer_state
	if not well.reduced_motion:
		reveal_overlay.sweep(UI.AMBER)
	_set_status(L.t("%s layer visible." if enabled else "%s layer hidden.", L.t(layer)), UI.CYAN)


func _show_after(after: bool) -> void:
	showing_after = after and bool(app.state.get("applied", false))
	app.state.formation_after_view = showing_after
	_update_visuals()
	if showing_after:
		_set_status(_applied_status(), UI.CYAN)
	else:
		var before_text := "Before • pre-existing connections in the original productive interval." if not baseline.is_empty() else "Before • this well has no existing connections."
		_set_status(before_text)


func _apply() -> void:
	var confirmed := placement.duplicate(true)
	confirmed.angle_deg = angle
	var connections: Array = Engineering.apply_completion(data, method, confirmed, angle, baseline)
	app.state.placement = confirmed
	app.state.angle = angle
	app.state.connections = connections
	app.state.outcome = Engineering.production(data, connections, float(app.state.drawdown))
	app.state.applied = true
	showing_after = true
	app.state.formation_after_view = true
	_update_visuals(true)
	if not well.reduced_motion:
		reveal_overlay.sweep(UI.CYAN)
	_set_status(_applied_status(), UI.CYAN)
	app.sound("confirm")


func _applied_status() -> String:
	if app.state.connections == baseline:
		if baseline.is_empty():
			return "Applied. The placed interval contacted no productive rock."
		return "Applied. Existing connectivity and baseline production were preserved."
	if data.trajectory == "horizontal":
		return L.t("Applied at %.0f°. Compare segment PI at this same measured depth.", angle)
	return "Applied. Cyan flow markers lead from connected productive rock into the well."


func _unproductive_profiles() -> Array:
	var result: Array = []
	var cursor := float(placement.top)
	var base := float(placement.base)
	for interval in data.productive_intervals:
		var next_top := float(interval.top)
		var next_base := float(interval.base)
		if cursor < next_top:
			result.append(_no_flow_sample(cursor, minf(next_top, base)))
		cursor = maxf(cursor, next_base)
		if cursor >= base:
			return result
	if cursor < base:
		result.append(_no_flow_sample(cursor, base))
	return result


func _no_flow_sample(top: float, base: float) -> Dictionary:
	return {"top": top, "base": base, "angle_deg": angle, "reach": float(method.reach), "quality": 0.0}


func _update_visuals(reveal: bool = false) -> void:
	var applied := bool(app.state.get("applied", false))
	var connections: Array = app.state.connections if showing_after else baseline
	var geometry := connections.duplicate()
	if showing_after:
		geometry.append_array(_unproductive_profiles())
	well.set_placement(float(placement.sensor_md), float(placement.top), float(placement.base), angle)
	well.set_connections(geometry, reveal)
	if is_instance_valid(end_well):
		end_well.set_placement(float(placement.sensor_md), float(placement.top), float(placement.base), angle)
		end_well.set_connections(connections, reveal)
		var result: Dictionary = Engineering.production(data, connections, float(app.state.drawdown))
		for index in segment_bars.size():
			var segment: Dictionary = result.segments[index]
			segment_bars[index].value = float(segment.actual_j)
			segment_bars[index].tooltip_text = L.t("Covered %.0f%% · orientation factor %.2f · reference PI %.3f", [100.0 * float(segment.coverage), float(segment.orientation_factor), float(segment.ideal_j)])
			segment_values[index].text = "%.3f" % float(segment.actual_j)
		bearing_value.text = L.t("Bearing %03d°", roundi(angle))
		if not bool(method.oriented):
			bearing_value.text += "  ·  " + L.t("fixed")
		if bool(app.state.get("guided", true)):
			var inside := Engineering.angle_distance(angle, float(data.target_angle)) <= float(data.sector_half_width)
			bearing_value.text += "  ▸ " + L.t("In target sector") if inside else ""

	view_status.text = L.t("AFTER" if showing_after else "BEFORE")
	before_button.set_pressed_no_signal(not showing_after)
	after_button.set_pressed_no_signal(showing_after)
	after_button.disabled = not applied
	proceed_button.disabled = not applied


func _set_status(content: String, color: Color = UI.MUTED) -> void:
	status.text = L.t(content)
	status.add_theme_color_override("font_color", color)
