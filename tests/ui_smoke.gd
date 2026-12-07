extends SceneTree
## Run against the real main scene. Pass -- --capture=/absolute/directory for native screenshots.

const PREFERENCES := "user://preferences.cfg"
const START_DEPTH := 8030.0
const SAFE_DEPTH := 8056.0

var app: Control
var locale: Script
var entry: PackedScene
var checks := 0
var failures := 0
var screenshot_dir := ""
var arabic := RegEx.new()
var had_preferences: bool
var original_preferences: PackedByteArray


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	had_preferences = FileAccess.file_exists(PREFERENCES)
	if had_preferences:
		original_preferences = FileAccess.get_file_as_bytes(PREFERENCES)
	arabic.compile("[\\x{0621}-\\x{064A}]")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			screenshot_dir = argument.trim_prefix("--capture=")
	if not screenshot_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(screenshot_dir)
	locale = load("res://scripts/i18n.gd")
	entry = load(ProjectSettings.get_setting("application/run/main_scene"))
	if _check(locale != null and entry != null, "locale and configured main scene load"):
		await _playthrough()
	_restore_preferences()
	print("UI smoke: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _playthrough() -> void:
	if not await _boot("en"):
		return
	await _verify_screen("cover", false)
	if not await _switch_to("ar"):
		return
	await _verify_screen("cover", true)
	_check(app.screen.find_child("PumpBeam", true, false) != null, "surface cinematic loads the original field model")
	_click("", "Downhole")
	await _settle()
	_check(app.screen.find_child("SteelCasing", true, false) != null, "cover opens the interactive downhole preview")
	_click("", "Surface")
	_click("StartSimulation", "Start Simulation")
	if not await _verify_screen("map", true):
		return
	_click("MissionA")
	_click("OpenWellIntelligence")
	if not await _verify_screen("intel", true):
		return
	var scenario: Dictionary = app.state.case
	var chart: Control = app.screen.chart
	_check(not chart.is_layout_rtl(), "formation plot preserves the technical axis direction")
	_pick(chart, float(scenario.target_top))
	if not _check(app.state.get("picked_top", -1.0) == scenario.target_top, "RTL mouse click picks the correct top"):
		return
	if not await _switch_to("en"):
		return
	await _verify_screen("intel", false)
	_check(app.state.picked_top == scenario.target_top, "first pick survives the live language change")
	_pick(app.screen.chart, float(scenario.target_base))
	if not _check(app.state.get("picked_base", -1.0) == scenario.target_base, "second pick goes to the base after changing language"):
		return
	_click("OpenToolWorkshop")
	if not await _verify_screen("workshop", false):
		return
	if not await _switch_to("ar"):
		return
	await _verify_screen("workshop", true)
	_click("Method_jet")
	_click("OpenDepthConsole")
	if not await _verify_screen("depth", true):
		return
	var depth = app.screen
	var movement := _button("", "Lower / Advance")
	if not _check(movement != null and is_instance_valid(depth.chart), "localized lowering control and live trace are present"):
		return
	var center := movement.get_global_rect().get_center()
	_mouse(center, true)
	await create_timer(0.26).timeout
	_mouse(center, false)
	_check(depth.sensor_md > START_DEPTH, "holding the localized control moves the assembly")
	var held_md: float = depth.sensor_md
	_check(is_equal_approx(depth.chart.sensor_md, held_md), "the live trace follows the moving sensor")
	if not await _switch_to("en"):
		return
	await _verify_screen("depth", false)
	_check(is_equal_approx(float(app.screen.sensor_md), held_md), "live depth survives the language change")
	_click("", "Reset Position")
	_click("ConfirmPlacement", "Confirm Placement")
	await _settle()
	if not _check(app.current_id == "depth" and app.state.placement.is_empty(), "conflict blocks confirmation in the live console"):
		return
	for step in roundi((SAFE_DEPTH - START_DEPTH) * 2.0):
		_click("", "Fine Step +")
	_click("ConfirmPlacement", "Confirm Placement")
	if not await _verify_screen("formation", false):
		return
	_check(is_equal_approx(app.state.placement.sensor_md, SAFE_DEPTH), "safe correction reaches the formation view")
	if not await _switch_to("ar"):
		return
	await _verify_screen("formation", true)
	_click("ApplyCompletion", "Apply Simulated Completion")
	await _settle()
	if not _check(app.state.applied and not app.state.connections.is_empty(), "completion changes the modeled connection"):
		return
	var camera: Camera3D = app.screen.well.scene_root.find_children("*", "Camera3D", true, false)[0]
	var camera_transform := camera.transform
	_click("BeforeCompletion", "Before")
	await _settle()
	_check(camera.transform.is_equal_approx(camera_transform), "comparison retains the same camera")
	_click("AfterCompletion", "After")
	await _settle()
	await _capture("ar", "flow")
	_click("OpenProductionLab", "Open Production Lab")
	if not await _verify_screen("lab", true):
		return
	await _calculation_popup()
	var modeled: Dictionary = app.screen.current.duplicate(true)
	if not await _switch_to("en"):
		return
	await _verify_screen("lab", false)
	_check(app.screen.current == modeled, "translating the lab keeps the calculated production")
	_click("SaveAttempt", "Save Attempt & View Results")
	if not await _verify_screen("results", false):
		return
	if not _check(app.state.attempts.size() == 1, "production result is saved"):
		return
	var first: Dictionary = app.state.attempts[0].duplicate(true)
	if not await _switch_to("ar"):
		return
	await _verify_screen("results", true)
	_check(app.state.attempts[0] == first, "saved attempt survives live language change")
	_click("RetryPlacement", "Retry Placement")
	if not await _verify_screen("depth", true):
		return
	_check(app.state.attempts[0] == first, "localized retry preserves the first attempt")
	_check(FileAccess.file_exists(PREFERENCES), "language switch writes preferences")
	root.remove_child(app)
	app.queue_free()
	app = null
	if await _boot(""):
		_check(app.settings.language == "ar" and app.is_layout_rtl() and locale.is_ar(),
			"subsequent launch reads Arabic preferences back from disk")


func _boot(language: String) -> bool:
	app = entry.instantiate()
	root.add_child(app)
	await _settle()
	if not _check(app.has_method("set_language"), "main scene has a live language setting"):
		return false
	if not language.is_empty():
		app.set_language(language)
		await _settle()
	return true


func _switch_to(language: String) -> bool:
	var screen_id: String = app.current_id
	_click("LanguageSwitch")
	await _settle()
	return _check(app.settings.language == language and app.current_id == screen_id,
		"visible language switch sets %s and stays on %s" % [language, screen_id])


func _verify_screen(id: String, is_arabic: bool) -> bool:
	await _settle()
	if not _check(app.current_id == id and is_instance_valid(app.screen), "opened screen " + id):
		return false
	_check(app.is_layout_rtl() == is_arabic and locale.is_ar() == is_arabic, id + " follows the selected UI direction")
	var displayed := _visible_text(app.screen)
	_check((arabic.search(displayed) != null) == is_arabic, id + " renders the selected language")
	var content := root.get_visible_rect().intersection(app._body.get_global_rect())
	var outside := _outside_buttons(app.screen, content)
	_check(outside.is_empty(), id + " controls fit before the footer: " + str(outside))
	await _capture("ar" if is_arabic else "en", id)
	return true


func _calculation_popup() -> void:
	_click("", "Show the Math")
	await _settle()
	var dialog: AcceptDialog = null
	for item in app.screen.find_children("*", "AcceptDialog", true, false):
		if item.visible:
			dialog = item
			break
	if not _check(dialog != null, "Arabic calculation dialog opens"):
		return
	var details := dialog.find_children("*", "RichTextLabel", true, false)
	_check(not details.is_empty() and details[0].text.contains("141.2"), "calculation dialog shows the live radial-flow calculation")
	dialog.get_ok_button().pressed.emit()
	await _settle()


func _outside_buttons(content: Control, inside: Rect2) -> Array[String]:
	var outside: Array[String] = []
	for target in content.find_children("*", "Button", true, false):
		var button := target as Button
		if button.is_visible_in_tree() and not inside.grow(1).encloses(button.get_global_rect()):
			outside.append(button.text)
	return outside


func _button(node_name: String, caption: String) -> Button:
	var english := caption
	var localized: String = locale.t(english)
	var candidates := app.find_children("*", "Button", true, false)
	candidates.reverse()
	for item in candidates:
		var button := item as Button
		if not button.is_visible_in_tree():
			continue
		if not node_name.is_empty() and button.name == node_name:
			return button
		if not caption.is_empty() and (button.text.begins_with(localized) or button.text.begins_with(english)):
			return button
	return null


func _click(node_name: String, caption: String = "") -> void:
	var control := _button(node_name, caption)
	if control == null or control.disabled:
		_check(false, "enabled visible button " + (node_name if not node_name.is_empty() else caption))
		return
	_click_at(control.get_global_rect().get_center())


func _pick(chart: Control, depth: float) -> void:
	var bounds := chart.get_global_rect()
	_click_at(bounds.position + Vector2(bounds.size.x * 0.25, chart._y(depth)))


func _click_at(position: Vector2) -> void:
	_mouse(position, true)
	_mouse(position, false)


func _mouse(position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	root.push_input(event, true)


func _visible_text(content: Control) -> String:
	var text := PackedStringArray()
	for caption in content.find_children("*", "Label", true, false):
		if caption.is_visible_in_tree():
			text.append(caption.text)
	for button in content.find_children("*", "Button", true, false):
		if button.is_visible_in_tree():
			text.append(button.text)
	return "\n".join(text)


func _settle() -> void:
	await create_timer(0.18, true, false, true).timeout
	await process_frame


func _capture(language: String, id: String) -> void:
	if screenshot_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame == null or frame.is_empty():
		_check(false, "native frame available for " + id)
		return
	var extent := "%dx%d" % [frame.get_width(), frame.get_height()]
	var path := screenshot_dir.path_join("%s-%s-%s.png" % [extent, language, id])
	_check(frame.save_png(path) == OK, "wrote screenshot " + path)


func _restore_preferences() -> void:
	if is_instance_valid(app):
		root.remove_child(app)
		app.queue_free()
	if had_preferences:
		FileAccess.open(PREFERENCES, FileAccess.WRITE).store_buffer(original_preferences)
	elif FileAccess.file_exists(PREFERENCES):
		DirAccess.remove_absolute(PREFERENCES)


func _check(condition: bool, description: String) -> bool:
	checks += 1
	if condition:
		print("PASS " + description)
	else:
		printerr("FAIL " + description)
		failures += 1
	return condition
