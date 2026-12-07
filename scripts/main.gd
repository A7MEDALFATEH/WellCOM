extends Control

signal motion_changed(reduced: bool)

const UI = preload("res://scripts/ui.gd")
const L = preload("res://scripts/i18n.gd")
const StageWipe = preload("res://scripts/cinematic/stage_wipe.gd")
const PREFERENCES := "user://preferences.cfg"
const SHELL_ORDER := ["cover", "map", "intel", "workshop", "depth", "formation", "lab", "results"]
const PATHS := {
	"cover": "res://scripts/cover.gd",
	"map": "res://scripts/front/mission_map.gd",
	"intel": "res://scripts/front/intelligence.gd",
	"workshop": "res://scripts/front/workshop.gd",
	"depth": "res://scripts/depth/depth_console.gd",
	"formation": "res://scripts/depth/formation_cutaway.gd",
	"lab": "res://scripts/lab/production_lab.gd",
	"results": "res://scripts/lab/results_replay.gd",
}
const STAGES := ["Academic Cover", "Mission Map", "Well Intelligence", "Tool Workshop", "Depth-Control Console", "Formation Cutaway", "Production Lab", "Results and Replay"]
const REFERENCES := [
	["SLB • Perforating Fundamentals", "https://www.slb.com/resource-library/oilfield-review/defining-series/defining-perforating"],
	["Baker Hughes • HOPS", "https://www.bakerhughes.com/integrated-well-services/integrated-well-construction/completions/perforating/tubingconveyed-perforating/horizontal-oriented-perforating-system-hops"],
	["US EPA • Casing Perforating Overview", "https://www.epa.gov/sites/default/files/documents/casingperforatedoverview.pdf#page=21"],
	["L. P. Dake • Fundamentals of Reservoir Engineering", "https://portal.tpu.ru/SHARED/n/NAV281087/eng/academics/Tab/Fundamentals%20of%20Reservoir%20Engineering%20%28L.P.%20Dake%29.pdf#page=199"],
]

var state: Dictionary = {}
var settings := {"mute": false, "reduced_motion": false, "language": "en"}
var current_id := ""
var screen: Control
var _body: MarginContainer
var _stage: Label
var _mission: Label
var _progress: HBoxContainer
var _brand_caption: Label
var _language_button: Button
var _back_button: Button
var _map_button: Button
var _pause_button: Button
var _notes_button: Button
var _mute_button: Button
var _motion_button: Button
var _modal: Control
var _audio: AudioStreamPlayer
var _previous_focus: Control
var _tones: Dictionary = {}
var _wipe: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_preferences()
	_apply_locale()
	set_process_unhandled_key_input(true)
	_build_frame()
	_wipe = StageWipe.new()
	add_child(_wipe)
	_wipe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_audio = AudioStreamPlayer.new()
	_audio.volume_db = -24.0
	add_child(_audio)
	_tones = {
		"step": _tone(485.0, 0.045), "confirm": _tone(760.0, 0.095),
		"conflict": _tone(187.0, 0.12), "collar": _tone(1010.0, 0.085),
	}
	go("cover")


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UI.BG)


func _build_frame() -> void:
	var frame := UI.vbox(0)
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var header := _bar(frame, 53)
	var brand := UI.heading("WELLCOM", 25)
	brand.add_theme_font_override("font", UI.HEADING)
	header.add_child(brand)
	_brand_caption = UI.label("", 13, UI.MUTED)
	header.add_child(_brand_caption)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(gap)
	_progress = UI.hbox(4)
	_progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_progress)
	_stage = UI.mono("", 13)
	_stage.custom_minimum_size.x = 162
	header.add_child(_stage)
	_language_button = UI.button("", _toggle_language, "quiet")
	_language_button.name = "LanguageSwitch"
	_language_button.custom_minimum_size.x = 78
	header.add_child(_language_button)

	_body = MarginContainer.new()
	_body.process_mode = Node.PROCESS_MODE_PAUSABLE
	UI.fill(_body)
	for side in ["left", "right"]:
		_body.add_theme_constant_override("margin_" + side, 35)
	_body.add_theme_constant_override("margin_top", 16)
	_body.add_theme_constant_override("margin_bottom", 12)
	frame.add_child(_body)

	var footer := _bar(frame, 43)
	_back_button = UI.button("‹ Back", back, "quiet")
	_back_button.tooltip_text = "Go to the preceding screen (Alt + Left)."
	footer.add_child(_back_button)
	_map_button = UI.button("Mission Map", func() -> void: go("map"), "quiet")
	_map_button.tooltip_text = "Return to the mission selector."
	footer.add_child(_map_button)
	_pause_button = UI.button("Pause", pause, "quiet")
	_pause_button.tooltip_text = "Pause and show mission controls (Escape)."
	footer.add_child(_pause_button)
	_mission = UI.mono("", 12, UI.MUTED)
	_mission.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_mission)
	_notes_button = UI.button("Engineering Notes", open_notes, "quiet")
	footer.add_child(_notes_button)
	_mute_button = UI.button("Sound: On", _toggle_mute, "quiet")
	_mute_button.tooltip_text = "Toggle audio feedback (M)."
	footer.add_child(_mute_button)
	_motion_button = UI.button("Motion: Full", _toggle_motion, "quiet")
	_motion_button.tooltip_text = "Reduce decorative motion. Manual controls remain active."
	footer.add_child(_motion_button)


func _bar(parent: VBoxContainer, height: int) -> HBoxContainer:
	var bar := PanelContainer.new()
	var style := UI.box(Color("#101f2c"), UI.LINE, 0, 0)
	style.set_border_width_all(0)
	if height > 50:
		style.border_width_bottom = 1
	else:
		style.border_width_top = 1
	style.content_margin_left = 35
	style.content_margin_right = 35
	bar.add_theme_stylebox_override("panel", style)
	bar.custom_minimum_size.y = height
	parent.add_child(bar)
	var row := UI.hbox(13)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(row)
	return row


func go(id: String) -> void:
	if not PATHS.has(id):
		return
	close_overlay()
	var previous := current_id
	_render_screen(id)
	if not previous.is_empty() and previous != id and not settings["reduced_motion"]:
		_wipe.play(SHELL_ORDER.find(id) >= SHELL_ORDER.find(previous), L.is_ar())
	sound("step")


func _render_screen(id: String) -> void:
	if is_instance_valid(screen):
		_body.remove_child(screen)
		screen.queue_free()
	current_id = id
	_update_frame()
	var script: Script = load(PATHS[id])
	if script == null or not script.can_instantiate():
		screen = UI.wrap(L.t("This screen could not be loaded."), 22, UI.RED)
	else:
		screen = script.new()
		screen.name = STAGES[SHELL_ORDER.find(id)].replace(" ", "")
		screen.setup(self)
	_body.add_child(screen)


func _update_frame() -> void:
	var index := SHELL_ORDER.find(current_id)
	_stage.text = L.t(STAGES[index])
	_stage.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if L.is_ar() else HORIZONTAL_ALIGNMENT_RIGHT
	_brand_caption.text = L.t("Well completion field lab")
	_language_button.text = "English" if L.is_ar() else "العربية"
	_language_button.add_theme_font_override("font", L.font(true))
	_language_button.tooltip_text = L.t("Change the interface language.")
	_back_button.text = L.t("‹ Back")
	_back_button.tooltip_text = L.t("Go to the preceding screen (Alt + Left).")
	_map_button.text = L.t("Mission Map")
	_map_button.tooltip_text = L.t("Return to the mission selector.")
	_pause_button.text = L.t("Pause")
	_pause_button.tooltip_text = L.t("Pause and show mission controls (Escape).")
	_notes_button.text = L.t("Engineering Notes")
	_update_settings_buttons()
	for item in _progress.get_children():
		_progress.remove_child(item)
		item.queue_free()
	for i in range(SHELL_ORDER.size()):
		var tick := ColorRect.new()
		tick.color = UI.CYAN if i == index else (Color("#518a93") if i < index else UI.LINE)
		tick.custom_minimum_size = Vector2(15, 4 if i == index else 2)
		tick.size_flags_vertical = SIZE_SHRINK_CENTER
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_progress.add_child(tick)
	_back_button.visible = index > 0
	_map_button.visible = index > 1
	_pause_button.visible = index > 1
	_notes_button.visible = index > 0
	var case_data: Dictionary = state.get("case", {})
	var mode := L.t("Guided Mode" if state.get("guided", true) else "Challenge Mode")
	_mission.text = L.t("Well %s  /  %s", [case_data.get("id", ""), mode]) if index > 1 else ""


func screen_title(parent: Control, _step: Variant, title: String, subtitle: String) -> void:
	var strip := UI.vbox(1)
	strip.add_child(UI.heading(L.t(title), 32 if L.is_ar() else 37))
	strip.add_child(UI.wrap(L.t(subtitle), 15 if L.is_ar() else 16, UI.MUTED))
	parent.add_child(strip)


func start_mission(case_id: String, guided: bool) -> void:
	var engineering: Script = load("res://scripts/engineering.gd")
	var case_data: Dictionary = engineering.mission(case_id)
	if case_data.is_empty():
		return
	state = {
		"case": case_data,
		"guided": guided,
		"method": "",
		"sensor_md": case_data.get("sensor_start", case_data.get("md_min", 0.0)),
		"correction": 0.0,
		"angle": 0.0,
		"placement": {},
		"connections": engineering.initial_connections(case_data),
		"applied": false,
		"drawdown": case_data.get("default_drawdown", 500.0),
		"attempts": [],
		"attempt_slot": 0,
		"same_drawdown": false,
	}
	go("intel")


func retry(id: String) -> void:
	var case_data: Dictionary = state.get("case", {})
	if case_data.is_empty():
		go("map")
		return
	var engineering: Script = load("res://scripts/engineering.gd")
	state["connections"] = engineering.initial_connections(case_data)
	state["applied"] = false
	state.erase("outcome")
	go(id)


func restart_mission() -> void:
	var case_data: Dictionary = state.get("case", {})
	if case_data.is_empty():
		go("map")
		return
	start_mission(case_data.get("id", ""), state.get("guided", true))


func back() -> void:
	if is_instance_valid(_modal):
		close_overlay()
		return
	var index := SHELL_ORDER.find(current_id)
	if index > 0:
		go(SHELL_ORDER[index - 1])


func pause() -> void:
	if current_id in ["cover", "map"]:
		return
	var content := _overlay("Simulation paused", "Your position and decisions are saved while this panel is open.")
	_add_overlay_action(content, "Resume")
	content.add_child(UI.button(L.t("Restart Mission"), restart_mission))
	content.add_child(UI.button(L.t("Return to Mission Map"), func() -> void: go("map")))
	content.add_child(UI.button(L.t("Engineering Notes"), open_notes, "quiet"))


func open_help() -> void:
	var content := _overlay("How to Play", "One well. One completion decision. Then use the model to explain your result.")
	for line in [
		"01  Choose a synthetic well and a guidance mode.",
		"02  Read the formation tracks and mark the interpreted top and base.",
		"03  Compare workshop methods and choose an available option.",
		"04  Move the assembly, match a CCL feature and check both interval ends.",
		"05  Inspect the formation and apply the simulated completion.",
		"06  Compare production at the same drawdown, then replay a decision.",
	]:
		content.add_child(UI.wrap(L.t(line), 17))
	content.add_child(UI.wrap(L.t("Shortcuts   Esc pause or resume  ·  Alt+Left back  ·  M mute  ·  F1 help"), 15, UI.MUTED))
	_add_overlay_action(content, "Return")


func open_notes() -> void:
	var content := _overlay("Engineering Notes", "Synthetic teaching cases for interpreting logs, placing an interval and comparing productivity.")
	for line in [
		"CCL locates casing connections. Use the supplied formation interpretation to identify the intended pay.",
		"The active interval has a signed offset from the sensor. Check its top and base against the synthetic collar exclusion bands.",
		"Vertical cases use single-phase steady-state radial oil inflow and an illustrative skin mapping. The horizontal case uses independent segment contributions at common drawdown.",
		"The cutaways exaggerate radial dimensions. The connections and tool profiles illustrate modeled reservoir access.",
	]:
		content.add_child(UI.wrap(L.t(line), 16))
	var links := UI.hbox(7)
	for i in range(REFERENCES.size()):
		var reference: Array = REFERENCES[i]
		var button := UI.button(L.t(["SLB", "Baker Hughes", "US EPA", "Dake"][i]), func() -> void: OS.shell_open(reference[1]), "quiet")
		button.tooltip_text = L.t(reference[0])
		links.add_child(button)
	content.add_child(links)
	_add_overlay_action(content, "Return")


func _add_overlay_action(content: VBoxContainer, text: String) -> void:
	var button := UI.button(L.t(text), close_overlay, "primary")
	content.add_child(button)
	button.grab_focus()


func _overlay(title: String, subtitle: String) -> VBoxContainer:
	close_overlay()
	_previous_focus = get_viewport().gui_get_focus_owner()
	get_tree().paused = true
	var scrim := ColorRect.new()
	scrim.color = Color(0.015, 0.026, 0.036, 0.83)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(scrim)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal = scrim
	var center := CenterContainer.new()
	scrim.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content := UI.vbox(12)
	var panel := UI.panel(content)
	panel.custom_minimum_size.x = 640
	panel.add_theme_stylebox_override("panel", UI.box(Color("#1b2a36"), Color("#567482"), 22, 8))
	center.add_child(panel)
	content.add_child(UI.heading(L.t(title), 34 if L.is_ar() else 36))
	content.add_child(UI.wrap(L.t(subtitle), 18, UI.CYAN))
	return content


func close_overlay() -> void:
	if not is_instance_valid(_modal):
		return
	remove_child(_modal)
	_modal.queue_free()
	_modal = null
	get_tree().paused = false
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	_previous_focus = null


func _toggle_mute() -> void:
	settings["mute"] = not settings["mute"]
	_update_settings_buttons()
	_save_preferences()
	if settings["mute"]:
		_audio.stop()
	else:
		sound("step")


func _toggle_motion() -> void:
	settings["reduced_motion"] = not settings["reduced_motion"]
	_update_settings_buttons()
	_save_preferences()
	if settings["reduced_motion"]:
		_wipe.finish()
	motion_changed.emit(settings["reduced_motion"])


func _update_settings_buttons() -> void:
	_mute_button.text = L.t("Sound: Off" if settings["mute"] else "Sound: On")
	_mute_button.tooltip_text = L.t("Toggle audio feedback (M).")
	_motion_button.text = L.t("Motion: Reduced" if settings["reduced_motion"] else "Motion: Full")
	_motion_button.tooltip_text = L.t("Reduce decorative motion. Manual controls remain active.")


func _toggle_language() -> void:
	set_language("en" if L.is_ar() else "ar")


func set_language(language: String) -> void:
	if language not in ["ar", "en"] or language == settings["language"]:
		return
	settings["language"] = language
	_save_preferences()
	_apply_locale()
	if not current_id.is_empty():
		close_overlay()
		_wipe.finish()
		_render_screen(current_id)
		_language_button.grab_focus()


func _apply_locale() -> void:
	L.set_locale(settings["language"])
	layout_direction = LAYOUT_DIRECTION_RTL if L.is_ar() else LAYOUT_DIRECTION_LTR
	theme = UI.make_theme()
	if is_instance_valid(_stage):
		_stage.add_theme_font_override("font", L.font() if L.is_ar() else UI.MONO)
	if is_instance_valid(_mission):
		_mission.add_theme_font_override("font", L.font() if L.is_ar() else UI.MONO)


func _load_preferences() -> void:
	var config := ConfigFile.new()
	if config.load(PREFERENCES) != OK:
		return
	for setting in settings:
		settings[setting] = config.get_value("interface", setting, settings[setting])
	settings["language"] = "ar" if settings["language"] == "ar" else "en"


func _save_preferences() -> void:
	var config := ConfigFile.new()
	for setting in settings:
		config.set_value("interface", setting, settings[setting])
	config.save(PREFERENCES)


func sound(kind: String = "step") -> void:
	if settings["mute"] or not is_instance_valid(_audio):
		return
	_audio.stream = _tones.get(kind, _tones.get("step"))
	_audio.play()


func _tone(hz: float, duration: float) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var sample_count := int(duration * stream.mix_rate)
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	for i in range(sample_count):
		var fraction := float(i) / sample_count
		var envelope := minf(fraction * 12.0, 1.0) * (1.0 - fraction)
		var wave := sin(TAU * hz * float(i) / stream.mix_rate)
		samples.encode_s16(i * 2, int(18000.0 * envelope * wave))
	stream.data = samples
	return stream


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_ESCAPE:
			if is_instance_valid(_modal):
				close_overlay()
			elif current_id in ["cover", "map"]:
				back()
			else:
				pause()
		KEY_F1:
			open_help()
		KEY_M:
			_toggle_mute()
		KEY_LEFT:
			if event.alt_pressed:
				back()
			else:
				return
		_:
			return
	get_viewport().set_input_as_handled()
