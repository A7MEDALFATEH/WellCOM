extends Control

const UI = preload("res://scripts/ui.gd")
const L = preload("res://scripts/i18n.gd")
const Engineering = preload("res://scripts/engineering.gd")
const InflowChart = preload("res://scripts/lab/inflow_chart.gd")
const SegmentChart = preload("res://scripts/lab/segment_chart.gd")
const FlowChamber = preload("res://scripts/lab/flow_chamber.gd")

var app
var case_data: Dictionary
var connections: Array
var baseline_connections: Array
var current: Dictionary
var horizontal := false
var drawdown_readout: Label
var rate_readout: Label
var fe_readout: Label
var pi_readout: Label
var skin_readout: Label
var baseline_readout: Label
var issue_readout: Label
var results_button: Button
var max_drawdown := 0.0
var chart: Control
var segments_chart: Control
var chamber: Control


func setup(application) -> void:
	app = application


func _ready() -> void:
	case_data = app.state.get("case", {})
	connections = app.state.get("connections", [])
	horizontal = case_data.get("trajectory") == "horizontal"
	baseline_connections = Engineering.initial_connections(case_data)
	max_drawdown = Engineering.maximum_drawdown(case_data)

	var content := UI.vbox(12)
	add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var subtitle := L.t("%s  ·  Synthetic teaching case", L.t(str(case_data.get("title", "Completion response"))))
	if app.state.get("guided", false):
		subtitle += L.t("  ·  Move the drawdown slider to compare rate and PI.")
	app.screen_title(content, "07", "Production Lab", subtitle)
	var columns := UI.hbox(13)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(columns)

	var chart_content := UI.vbox(4)
	var chart_panel := UI.panel(chart_content)
	chart_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(chart_panel)
	chart_content.add_child(UI.heading(L.t("Inflow response"), 26))
	var legend := UI.hbox(17)
	chart_content.add_child(legend)
	legend.add_child(UI.label(L.t("●  Current"), 15, UI.CYAN))
	legend.add_child(UI.label(L.t("┄  Ideal segments" if horizontal else "┄  Zero-skin reference"), 15, UI.MUTED))
	if not baseline_connections.is_empty():
		legend.add_child(UI.label(L.t("┈  Existing baseline"), 15, UI.AMBER))
	chart = InflowChart.new()
	chart.custom_minimum_size.y = 165.0
	chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chart_content.add_child(chart)
	if horizontal:
		chart_content.add_child(UI.wrap(L.t("Segment PI [STB/day/psi]   ·   Filled actual   ·   Outlined ideal"), 14, UI.MUTED))
		segments_chart = SegmentChart.new()
		segments_chart.custom_minimum_size.y = 105.0
		chart_content.add_child(segments_chart)
	else:
		chart_content.add_child(UI.wrap(L.t("In this linear model, drawdown changes the oil rate. Flow efficiency stays constant because it compares productivity indices."), 16, UI.MUTED))

	var controls := UI.vbox(4 if L.is_ar() else 6)
	var controls_panel := UI.panel(controls)
	controls_panel.custom_minimum_size.x = 416.0
	columns.add_child(controls_panel)
	controls.add_child(UI.heading(L.t("Operating conditions"), 26))
	var flow_caption := UI.label(L.t("Flow into the well"), 14, UI.MUTED)
	flow_caption.tooltip_text = L.t("Illustration of flow through connected rock. Read the modeled rate from the chart.")
	controls.add_child(flow_caption)
	chamber = FlowChamber.new()
	chamber.custom_minimum_size.y = 72.0 if L.is_ar() else 88.0
	controls.add_child(chamber)
	controls.add_child(UI.label(L.t("Drawdown Δp [psi]"), 16, UI.MUTED))
	var drawdown_slider := HSlider.new()
	drawdown_slider.layout_direction = Control.LAYOUT_DIRECTION_LTR
	drawdown_slider.min_value = 0.0
	drawdown_slider.max_value = max_drawdown
	drawdown_slider.step = 1.0
	drawdown_slider.custom_minimum_size.y = 27.0
	drawdown_slider.tooltip_text = L.t("Drawdown equals outer-boundary pressure minus flowing bottomhole pressure. Use the arrow keys to change it after focusing the slider.")
	controls.add_child(drawdown_slider)
	drawdown_readout = UI.label("", 17, UI.CYAN)
	drawdown_readout.text_direction = Control.TEXT_DIRECTION_LTR
	controls.add_child(drawdown_readout)
	var metrics := UI.hbox(8)
	controls.add_child(metrics)
	rate_readout = _metric_tile(metrics, "Modeled actual oil rate", Color("#153037"), UI.CYAN)
	var efficiency := "Flow efficiency relative to ideal segment PI" if horizontal else "Flow efficiency relative to the zero-skin reference"
	fe_readout = _metric_tile(metrics, efficiency, Color("#30291f"), UI.AMBER)
	pi_readout = UI.wrap("", 15)
	controls.add_child(pi_readout)
	skin_readout = UI.wrap("", 15)
	controls.add_child(skin_readout)
	baseline_readout = UI.wrap("", 15, UI.AMBER)
	baseline_readout.visible = not baseline_connections.is_empty()
	controls.add_child(baseline_readout)
	issue_readout = UI.wrap("", 15, UI.RED)
	issue_readout.hide()
	controls.add_child(issue_readout)

	var actions := UI.hbox(10)
	content.add_child(actions)
	var math_button := UI.button(L.t("Show the Math"), _show_math)
	math_button.name = "ShowMath"
	math_button.tooltip_text = L.t("Open the equations and current numerical substitution (F2).")
	_set_shortcut(math_button, KEY_F2)
	actions.add_child(math_button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)
	results_button = UI.button(L.t("Save Attempt & View Results"), _save_attempt, "primary")
	results_button.name = "SaveAttempt"
	results_button.tooltip_text = L.t("Save this placement and operating point (Enter).")
	_set_shortcut(results_button, KEY_ENTER)
	actions.add_child(results_button)

	drawdown_slider.value = clampf(float(app.state.get("drawdown", case_data.get("default_drawdown", 0.0))), 0.0, max_drawdown)
	drawdown_slider.value_changed.connect(_update)
	chart.drawdown_requested.connect(func(value: float) -> void: drawdown_slider.value = value)
	if app.has_signal("motion_changed"):
		app.motion_changed.connect(func(_reduced: bool) -> void: _update(drawdown_slider.value))
	_update(drawdown_slider.value)


func _metric_tile(parent: Control, title: String, background: Color, accent: Color) -> Label:
	var tile_body := UI.vbox(4)
	var panel := UI.panel(tile_body)
	panel.add_theme_stylebox_override("panel", UI.box(background, accent.darkened(0.55), 8))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var title_label := UI.wrap(L.t(title), 13, UI.MUTED)
	title_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tile_body.add_child(title_label)
	var number := UI.heading("", 26, accent)
	tile_body.add_child(number)
	return number


func _update(drawdown: float) -> void:
	app.state.drawdown = drawdown
	current = Engineering.production(case_data, connections, drawdown)
	var valid: bool = current.get("valid", false)
	var pressure: float = current.get("p_wf", case_data.get("pressure_outer", 0.0))
	drawdown_readout.text = "Δp %.0f psi   ·   p_wf %.0f psi" % [drawdown, pressure]
	rate_readout.text = "%.1f STB/day" % current.get("q_actual", 0.0) if valid else L.t("N/A")
	fe_readout.text = "%.1f%%" % current.get("fe", 0.0) if valid else L.t("N/A")
	pi_readout.text = "PI %.3f STB/day/psi" % current.get("j_actual", 0.0) if valid else L.t("PI N/A")
	skin_readout.text = L.t("Skin Sₜ  ·  %s", L.t(str(current.get("skin_label", "N/A"))))
	issue_readout.visible = not valid
	issue_readout.text = L.t(str(current.get("message", "The case inputs do not support this calculation.")))
	var baseline_pi := -1.0
	if not baseline_connections.is_empty():
		var baseline := Engineering.production(case_data, baseline_connections, drawdown)
		baseline_pi = baseline.get("j_actual", -1.0)
		baseline_readout.text = L.t("Baseline at same drawdown %.1f STB/day", baseline.get("q_actual", 0.0))
	var reduced_motion := bool(app.settings.get("reduced_motion", false))
	chart.set_values(max_drawdown, drawdown, current.get("j_actual", 0.0), current.get("j_ideal", 0.0), baseline_pi, reduced_motion)
	chamber.set_conditions(current, horizontal, reduced_motion)
	if horizontal:
		var segments: Array = []
		for segment: Dictionary in current.get("segments", []):
			segments.append({"label": segment.get("id", "Segment"), "ideal": segment.get("ideal_j", 0.0), "actual": segment.get("actual_j", 0.0), "factor": segment.get("factor", 0.0)})
		segments_chart.set_segments(segments)
	results_button.disabled = not valid or not app.state.get("applied", false)


func _save_attempt() -> void:
	if results_button.disabled:
		return
	var attempts: Array = app.state.get("attempts", [])
	var slot := clampi(int(app.state.get("attempt_slot", 0)), 0, attempts.size())
	var previous: Dictionary = attempts[slot] if slot < attempts.size() else {}
	var method: String = app.state.get("method", "")
	var angle := Engineering.effective_angle(case_data, Engineering.tool(method), app.state.get("angle", 0.0))
	var explained: bool = previous.get("explained", false) and previous.get("connections", []) == connections
	var attempt := {
		"seed": case_data.get("seed"),
		"method": method,
		"placement": app.state.get("placement", {}).duplicate(true),
		"angle": angle,
		"picked_top": app.state.get("picked_top", 0.0),
		"picked_base": app.state.get("picked_base", 0.0),
		"drawdown": app.state.drawdown,
		"connections": connections.duplicate(true),
		"outcome": current.duplicate(true),
		"explained": explained,
	}
	if slot == attempts.size():
		attempts.append(attempt)
	else:
		attempts[slot] = attempt
	app.state.attempts = attempts
	app.go("results")


func _show_math() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = L.t("Show the Math")
	dialog.ok_button_text = L.t("Return to Lab")
	var dialog_theme := UI.make_theme()
	dialog_theme.set_stylebox("panel", "AcceptDialog", UI.box(UI.PANEL, UI.LINE, 17))
	var border := UI.box(UI.PANEL, UI.LINE, 0)
	border.set_expand_margin(SIDE_TOP, 29.0)
	dialog_theme.set_stylebox("embedded_border", "Window", border)
	dialog_theme.set_stylebox("embedded_unfocused_border", "Window", border)
	dialog_theme.set_color("title_color", "Window", UI.TEXT)
	dialog.theme = dialog_theme
	var ok_button := dialog.get_ok_button()
	ok_button.theme_type_variation = &"PrimaryButton"
	ok_button.layout_direction = Control.LAYOUT_DIRECTION_RTL if L.is_ar() else Control.LAYOUT_DIRECTION_LTR
	var copy := RichTextLabel.new()
	copy.layout_direction = ok_button.layout_direction
	copy.language = L.locale()
	copy.bbcode_enabled = true
	copy.add_theme_font_size_override("normal_font_size", 17)
	copy.add_theme_font_size_override("bold_font_size", 19)
	copy.custom_minimum_size = Vector2(815.0, 435.0)
	var equations := _math_text()
	copy.text = "[right]" + equations + "[/right]" if L.is_ar() else equations
	dialog.add_child(copy)
	add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(860, 510))


func _math_text() -> String:
	if not current.get("valid", false):
		return L.t("[b]Calculation unavailable[/b]\n%s", L.t(str(current.get("message", "The case inputs do not support this calculation."))))
	var delta: float = current.get("drawdown", 0.0)
	var ideal: float = current.get("j_ideal", 0.0)
	var actual: float = current.get("j_actual", 0.0)
	var outer: float = case_data.get("pressure_outer", 0.0)
	var pressure: float = current.get("p_wf", outer)
	var bubble: float = case_data.get("bubble_point", 0.0)
	var text := L.t("[b]Pressure conditions[/b]\nΔp = p_e − p_wf = %.0f − %.0f = %.0f psi. Bubble point %.0f psi. The slider keeps p_wf at least 1 psi above bubble point.\n\n", [outer, pressure, delta, bubble])
	if horizontal:
		text += L.t("[b]Synthetic segment-productivity model[/b]\nEvery segment has the same drawdown. The segment contributions are independent and wellbore friction is negligible. f_i = productive segment coverage × orientation factor. Within the target sector the orientation factor is 1. It decreases linearly outside the sector to 0.20 opposite its center. Each segment contributes once.\n\n")
		for segment: Dictionary in current.get("segments", []):
			text += L.t("%s  ·  MD %.1f–%.1f ft  ·  J_i %.3f  ·  coverage %.2f × orientation %.2f = f_i %.2f  ·  actual J_i %.3f  ·  %.1f STB/day\n", [segment.id, segment.top, segment.base, segment.ideal_j, segment.coverage, segment.orientation_factor, segment.factor, segment.actual_j, segment.q_actual])
		text += L.t("\nJ_ideal = Σ J_i = %.3f STB/day/psi\nJ_actual = Σ (J_i × f_i) = %.3f STB/day/psi\nTotal modeled skin Sₜ is N/A for the segment-productivity model.\n\n", [ideal, actual])
	else:
		var radial: Dictionary = case_data.get("radial", {})
		var log_geometry: float = current.get("geometry_log", 0.0)
		text += L.t("[b]Steady-state radial oil flow[/b]\nSingle-phase undersaturated oil, constant outer-boundary pressure, and fixed reference net pay. The case inputs and illustrative skin assumptions are synthetic.\n\n")
		text += L.t("k %.1f md  ·  h %.1f ft  ·  μ_o %.2f cP  ·  B_o %.2f rb/STB  ·  r_e %.1f ft  ·  r_w %.2f ft\nD = ln(r_e / r_w) = ln(%.1f / %.2f) = %.3f\n", [radial.k, radial.h, radial.mu_o, radial.b_o, radial.r_e, radial.r_w, radial.r_e, radial.r_w, log_geometry])
		text += L.t("J_ideal = k h / (141.2 × μ_o × B_o × D) = %.1f × %.1f / (141.2 × %.2f × %.2f × %.3f) = %.3f STB/day/psi\n", [radial.k, radial.h, radial.mu_o, radial.b_o, log_geometry, ideal])
		if current.get("skin") == null:
			text += L.t("No connected productive rock. J_actual = 0 STB/day/psi and finite skin is undefined.\n\n")
		else:
			var coverage: float = current.get("coverage", 0.0)
			var damaged_fraction: float = current.get("damage_fraction", 0.0)
			text += L.t("Sₜ = entry + incomplete coverage + damaged connection = %.1f + %.1f × (1 − %.2f) + %.1f × %.2f × %.2f = %.2f. The damaged fraction is the share of connected length reached only within the annulus.\n", [Engineering.ENTRY_SKIN, Engineering.COVERAGE_SKIN, coverage, Engineering.DAMAGE_SKIN, coverage, damaged_fraction, current.skin])
			text += L.t("J_actual = k h / (141.2 × μ_o × B_o × (D + Sₜ)) = %.1f × %.1f / (141.2 × %.2f × %.2f × (%.3f + %.2f)) = %.3f STB/day/psi\n\n", [radial.k, radial.h, radial.mu_o, radial.b_o, log_geometry, current.skin, actual])
	text += L.t("[b]Oil rate and flow efficiency[/b]\nq_actual = J_actual × Δp = %.3f × %.0f = %.1f STB/day\nq_ideal = J_ideal × Δp = %.3f × %.0f = %.1f STB/day\nFE = 100 × J_actual / J_ideal = %.1f%%\n\nChanging drawdown scales the oil rate while the ratio of productivity indices stays constant, including at zero drawdown.\n", [actual, delta, current.get("q_actual", 0.0), ideal, delta, current.get("q_ideal", 0.0), current.get("fe", 0.0)])
	var benchmark := Engineering.benchmark()
	text += L.t("\n[b]Vertical benchmark[/b]\nAt k = 100 md, h = 20 ft, μ_o = 2 cP, B_o = 1.2 rb/STB, r_e = 1,000 ft, r_w = 1 ft, Δp = 500 psi and skin 3, D = %.3f, q_ideal = %.1f STB/day, q_actual = %.1f STB/day and FE = %.1f%%.", [benchmark.get("geometry_log", 0.0), benchmark.get("q_ideal", 0.0), benchmark.get("q_actual", 0.0), benchmark.get("fe", 0.0)])
	return text


func _set_shortcut(button: Button, keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	button.shortcut = Shortcut.new()
	button.shortcut.events = [event]
