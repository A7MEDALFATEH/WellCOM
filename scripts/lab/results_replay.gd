extends Control

const UI = preload("res://scripts/ui.gd")
const L = preload("res://scripts/i18n.gd")
const Engineering = preload("res://scripts/engineering.gd")
const ReplayBars = preload("res://scripts/lab/replay_bars.gd")

var app
var case_data: Dictionary
var attempts: Array
var horizontal := false
var table: GridContainer
var rates: Control
var pressure_note: Label
var score_label: Label
var checks: Label
var answer_feedback: Label
var comparison_button: Button


func setup(application) -> void:
	app = application


func _ready() -> void:
	case_data = app.state.get("case", {})
	attempts = app.state.get("attempts", [])
	horizontal = case_data.get("trajectory") == "horizontal"

	var content := UI.vbox(12)
	add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var subtitle := L.t("%s  ·  Synthetic teaching case", L.t(str(case_data.get("title", "Completion response"))))
	if app.state.get("guided", false):
		subtitle += L.t("  ·  Choose one decision to replay.")
	app.screen_title(content, "08", "Results and Replay", subtitle)
	var row := UI.hbox(13)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)

	var comparison := UI.vbox(7)
	var comparison_panel := UI.panel(comparison)
	comparison_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(comparison_panel)
	var table_scroll := ScrollContainer.new()
	table_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	table_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	comparison.add_child(table_scroll)
	table = GridContainer.new()
	table.columns = 3
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.add_theme_constant_override("h_separation", 14)
	table.add_theme_constant_override("v_separation", 5)
	table_scroll.add_child(table)
	pressure_note = UI.wrap("", 14, UI.AMBER)
	comparison.add_child(pressure_note)

	var review := UI.vbox(6)
	var review_panel := UI.panel(review)
	review_panel.custom_minimum_size.x = 377.0
	row.add_child(review_panel)
	review.add_child(UI.heading(L.t("What changed?" if attempts.size() > 1 else "What happened?"), 25))
	rates = ReplayBars.new()
	rates.custom_minimum_size.y = 69.0
	review.add_child(rates)
	review.add_child(UI.wrap(_cause(), 15))
	review.add_child(HSeparator.new())
	score_label = UI.label("", 19, UI.CYAN)
	review.add_child(score_label)
	checks = UI.wrap("", 15, UI.MUTED)
	review.add_child(checks)
	review.add_child(UI.label(L.t("Explain the outcome"), 16))
	var answers := _answers()
	var answer_buttons := [UI.button(L.t(answers.correct), _check_answer.bind(true)), UI.button(L.t(answers.incorrect), _check_answer.bind(false))]
	if case_data.get("id", "A") in ["A", "C"]:
		answer_buttons.reverse()
	for button: Button in answer_buttons:
		button.add_theme_font_size_override("font_size", 14)
		review.add_child(button)
	answer_feedback = UI.wrap("", 14, UI.MUTED)
	review.add_child(answer_feedback)
	_refresh_score()

	var actions := UI.hbox(8)
	content.add_child(actions)
	var retry_placement := UI.button(L.t("Retry Placement"), _retry.bind("depth"), "primary")
	retry_placement.name = "RetryPlacement"
	actions.add_child(retry_placement)
	var retry_tool := UI.button(L.t("Try Another Tool"), _retry.bind("workshop"))
	retry_tool.name = "RetryTool"
	actions.add_child(retry_tool)
	if horizontal:
		var retry_orientation := UI.button(L.t("Retry Orientation at Same Depth"), _retry.bind("formation"))
		retry_orientation.name = "RetryOrientation"
		actions.add_child(retry_orientation)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)
	comparison_button = UI.button(L.t("Compare at Same Drawdown"))
	comparison_button.name = "CompareAtSameDrawdown"
	comparison_button.toggle_mode = true
	comparison_button.disabled = attempts.size() < 2
	comparison_button.set_pressed_no_signal(app.state.get("same_drawdown", false) and not comparison_button.disabled)
	comparison_button.tooltip_text = L.t("Recalculate both saved connection states at Attempt A's drawdown. The original recorded drawdowns remain in the table.")
	comparison_button.toggled.connect(_change_comparison)
	actions.add_child(comparison_button)
	if app.has_signal("motion_changed"):
		app.motion_changed.connect(func(_reduced: bool) -> void: _refresh_table())
	_refresh_table()


func _row(name: String, a: String, b: String, heading := false, highlighted := false) -> void:
	var label_size := 17 if heading else 14
	var name_widget := UI.label(L.t(name), label_size, UI.CYAN if highlighted else UI.MUTED)
	name_widget.custom_minimum_size.x = 194.0
	table.add_child(name_widget)
	var technical_value := not heading and name not in ["Selected method / system", "Modeled skin Sₜ"]
	var a_widget := UI.label(L.t(a), label_size, UI.CYAN if highlighted or heading else UI.TEXT)
	a_widget.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	a_widget.tooltip_text = a_widget.text
	if technical_value:
		a_widget.text_direction = Control.TEXT_DIRECTION_LTR
	a_widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.add_child(a_widget)
	var b_widget := UI.label(L.t(b), label_size, UI.AMBER if highlighted or heading else UI.TEXT)
	b_widget.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b_widget.tooltip_text = b_widget.text
	if technical_value:
		b_widget.text_direction = Control.TEXT_DIRECTION_LTR
	b_widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.add_child(b_widget)


func _refresh_table() -> void:
	for child in table.get_children():
		table.remove_child(child)
		child.queue_free()
	var a: Dictionary = attempts[0] if not attempts.is_empty() else {}
	var b: Dictionary = attempts[1] if attempts.size() > 1 else {}
	var a_result: Dictionary = a.get("outcome", {})
	var b_result: Dictionary = b.get("outcome", {})
	var shared_pressure: bool = not b.is_empty() and app.state.get("same_drawdown", false)
	if shared_pressure:
		a_result = Engineering.production(case_data, a.get("connections", []), a.drawdown)
		b_result = Engineering.production(case_data, b.get("connections", []), a.drawdown)

	_row("Decision", "Attempt A", "Attempt B", true)
	_row("Scenario seed", _metric(a, "seed", "%.0f"), _metric(b, "seed", "%.0f"))
	_row("Selected method / system", _tool_name(a), _tool_name(b))
	_row("Marked pay [ft MD]", _marked(a), _marked(b))
	_row("CCL sensor [ft MD]", _depth(a), _depth(b))
	_row("Full active interval [ft MD]", _active(a), _active(b))
	if horizontal:
		_row("Orientation", _angle(a), _angle(b))
	_row("Connected productive coverage", _percent(a_result, "coverage", 100.0), _percent(b_result, "coverage", 100.0))
	if horizontal:
		_row("Connection factors L1–L4", _segment_factors(a_result), _segment_factors(b_result))
	if case_data.get("id") == "B":
		_row("Connection length ending in damage", _percent(a_result, "damage_fraction", 100.0), _percent(b_result, "damage_fraction", 100.0))
	_row("Modeled skin Sₜ", a_result.get("skin_label", "—"), b_result.get("skin_label", "—"))
	_row("Recorded drawdown [psi]", _metric(a, "drawdown", "%.0f"), _metric(b, "drawdown", "%.0f"))
	_row("Recorded flowing BHP [psi]", _metric(a.get("outcome", {}), "p_wf", "%.0f"), _metric(b.get("outcome", {}), "p_wf", "%.0f"))
	_row("Actual PI [STB/day/psi]", _metric(a_result, "j_actual", "%.3f"), _metric(b_result, "j_actual", "%.3f"))
	_row("Flow efficiency", _percent(a_result, "fe"), _percent(b_result, "fe"), false, true)
	_row("Modeled oil rate [STB/day]", _metric(a_result, "q_actual", "%.1f"), _metric(b_result, "q_actual", "%.1f"), false, true)
	var a_rate := float(a_result.get("q_actual", 0.0))
	var b_rate := float(b_result.get("q_actual", 0.0))
	rates.set_rates(a_rate, b_rate, not a.is_empty(), not b.is_empty(), bool(app.settings.get("reduced_motion", false)))
	if b.is_empty():
		pressure_note.text = L.t("Attempt A is saved. Replay a decision to create Attempt B.")
	elif shared_pressure:
		pressure_note.text = L.t("Both displayed rates use Attempt A drawdown of %.0f psi. Original pressures appear above.", a.drawdown)
	elif not is_equal_approx(a.drawdown, b.drawdown):
		pressure_note.text = L.t("Recorded drawdowns differ by %.0f psi. Compare at the same drawdown to isolate changes in productivity.", absf(a.drawdown - b.drawdown))
	else:
		pressure_note.text = L.t("Both attempts use the same recorded drawdown of %.0f psi.", a.drawdown)


func _change_comparison(enabled: bool) -> void:
	app.state.same_drawdown = enabled
	_refresh_table()


func _retry(screen_id: String) -> void:
	app.state.attempt_slot = 1
	app.retry(screen_id)


func _cause() -> String:
	if attempts.is_empty():
		return L.t("Complete a simulation to record the first attempt.")
	var latest: Dictionary = attempts.back()
	var outcome: Dictionary = latest.outcome
	if attempts.size() == 1:
		if outcome.get("coverage", 0.0) <= 0.0:
			return L.t("The active interval created no productive connection. Revisit the log interpretation and place the entire interval clear of collar bands.")
		if case_data.get("id") == "C":
			var baseline := Engineering.production(case_data, Engineering.initial_connections(case_data), latest.drawdown)
			if is_equal_approx(outcome.j_actual, baseline.j_actual):
				return L.t("Existing connections retained their baseline productivity. This attempt added no effective new productive interval.")
			return L.t("The additional connected pay raised PI from %.3f to %.3f STB/day/psi at the same drawdown.", [baseline.j_actual, outcome.j_actual])
		if horizontal:
			return L.t("The active interval connected %.1f%% of the productive lateral length. Rotation can change the individual segment factors at this same depth.", [100.0 * outcome.coverage])
		if case_data.get("id") == "B" and outcome.damage_fraction > 0.0:
			return L.t("%.0f%% of the connected length terminates within the damaged annulus. A profile that reaches farther can lower modeled skin.", [100.0 * outcome.damage_fraction])
		return L.t("The active interval connected %.1f%% of the productive target. Compare a replay at the same drawdown to isolate the effect of placement or reach.", [100.0 * outcome.coverage])
	var first: Dictionary = attempts[0]
	var initial: Dictionary = first.outcome
	var change := _change_kind()
	if change == "orientation":
		return L.t("Rotation from %.0f° to %.0f° changed the segment orientation factors at the same measured depth. PI changed from %.3f to %.3f STB/day/psi.", [first.angle, latest.angle, initial.j_actual, outcome.j_actual])
	if change == "damage":
		return L.t("The share of connected productive length ending in the damage zone changed from %.1f%% to %.1f%%. The radial model carries that change into skin.", [100.0 * initial.damage_fraction, 100.0 * outcome.damage_fraction])
	if change == "coverage":
		return L.t("The replay changed connected productive coverage from %.1f%% to %.1f%%. The model counts each piece of productive formation once.", [100.0 * initial.coverage, 100.0 * outcome.coverage])
	if change == "segment":
		return L.t("The replay changed the contributing segments or their orientation factors. Their summed actual PI moved from %.3f to %.3f STB/day/psi.", [initial.j_actual, outcome.j_actual])
	if change == "pressure":
		return L.t("The same productivity index operated at two drawdowns. The rate changed in proportion to drawdown while flow efficiency stayed fixed.")
	if case_data.get("id") == "C":
		return L.t("The replay produced the same PI and the same modeled rate at the recorded drawdowns. Already-connected formation contributes once.")
	return L.t("Both attempts have the same modeled PI and operating drawdown. They produce the same modeled oil rate.")


func _change_kind() -> String:
	if attempts.size() < 2:
		return "initial"
	var first: Dictionary = attempts[0]
	var second: Dictionary = attempts[1]
	var a: Dictionary = first.outcome
	var b: Dictionary = second.outcome
	if horizontal and is_equal_approx(first.placement.get("sensor_md", 0.0), second.placement.get("sensor_md", 0.0)) and not is_equal_approx(first.angle, second.angle) and not is_equal_approx(a.j_actual, b.j_actual):
		return "orientation"
	if not is_equal_approx(a.coverage, b.coverage):
		return "coverage"
	if not horizontal and not is_equal_approx(a.damage_fraction, b.damage_fraction):
		return "damage"
	if horizontal and not is_equal_approx(a.j_actual, b.j_actual):
		return "segment"
	if not is_equal_approx(first.drawdown, second.drawdown):
		return "pressure"
	return "same"


func _answers() -> Dictionary:
	match _change_kind():
		"orientation", "segment":
			return {"correct": "Segment factors changed", "incorrect": "Lateral pay thickness changed"}
		"coverage":
			return {"correct": "Connected productive coverage changed", "incorrect": "The scenario seed changed"}
		"damage":
			return {"correct": "Connection reach changed the damage term", "incorrect": "The reference wellbore radius changed"}
		"pressure":
			return {"correct": "Same PI at a different drawdown", "incorrect": "Flow efficiency changed with drawdown"}
		"same":
			return {"correct": "Both attempts had the same PI", "incorrect": "The baseline was added twice"}
	return {"correct": "Connected rock determines PI", "incorrect": "The tool name determines PI"}


func _check_answer(correct: bool) -> void:
	if attempts.is_empty():
		return
	if correct:
		var latest: Dictionary = attempts.back()
		latest.explained = true
		_refresh_score()
	else:
		answer_feedback.text = L.t("Review the recorded decision and the model explanation above.")
		answer_feedback.modulate = UI.AMBER


func _refresh_score() -> void:
	var latest: Dictionary = attempts.back() if not attempts.is_empty() else {}
	var placement: Dictionary = latest.get("placement", {})
	var top: float = case_data.get("target_top", 0.0)
	var base: float = case_data.get("target_base", 0.0)
	var picked_top: float = latest.get("picked_top", 0.0)
	var picked_base: float = latest.get("picked_base", 0.0)
	var shared := maxf(0.0, minf(base, picked_base) - maxf(top, picked_top))
	var interpretation := shared / maxf(0.1, maxf(base - top, picked_base - picked_top)) >= 0.85
	var placed: bool = placement.get("valid", false) and placement.get("target_coverage", 0.0) > 0.0
	var explained: bool = latest.get("explained", false)
	score_label.text = L.t("Decision checks  %d / 3", int(interpretation) + int(placed) + int(explained))
	checks.text = L.t("%s pay interpretation  ·  %s placement\n%s explanation", ["✓" if interpretation else L.t("Review"), "✓" if placed else L.t("Review"), "✓" if explained else L.t("Pending")])
	answer_feedback.text = L.t("Explanation recorded." if explained else "Choose the explanation supported by the attempt.")
	answer_feedback.modulate = Color.WHITE


func _metric(values: Dictionary, key: String, format: String) -> String:
	return format % values[key] if values.has(key) else "—"


func _percent(values: Dictionary, key: String, scale := 1.0) -> String:
	return "%.1f%%" % [values[key] * scale] if values.has(key) else "—"


func _tool_name(attempt: Dictionary) -> String:
	return Engineering.tool(attempt.method).get("label", attempt.method) if not attempt.is_empty() else "—"


func _marked(attempt: Dictionary) -> String:
	return "%.1f–%.1f" % [attempt.picked_top, attempt.picked_base] if not attempt.is_empty() else "—"


func _active(attempt: Dictionary) -> String:
	var placement: Dictionary = attempt.get("placement", {})
	return "%.1f–%.1f" % [placement.top, placement.base] if placement.has("top") and placement.has("base") else "—"


func _depth(attempt: Dictionary) -> String:
	return _metric(attempt.get("placement", {}), "sensor_md", "%.1f")


func _angle(attempt: Dictionary) -> String:
	return _metric(attempt, "angle", "%.0f°")


func _segment_factors(outcome: Dictionary) -> String:
	var values := PackedStringArray()
	for segment: Dictionary in outcome.get("segments", []):
		values.append("%.2f" % segment.factor)
	return " / ".join(values) if not values.is_empty() else "—"
