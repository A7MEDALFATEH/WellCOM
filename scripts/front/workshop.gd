extends VBoxContainer

const UI = preload("res://scripts/ui.gd")
const L = preload("res://scripts/i18n.gd")
const Engineering = preload("res://scripts/engineering.gd")
const MODEL_DIR := "res://assets/models/"

var app
var scenario: Dictionary
var selected: Dictionary
var choices: Array
var buttons := {}
var model_pivot: Node3D
var sample_model: Node3D
var preview: SubViewportContainer
var angle_readout: Label
var model_status: Label
var name_readout: Label
var method_description: Label
var availability: Label
var advantage: Label
var limitation: Label
var effect: Label
var proceed: Button
var profile: ConnectionProfile
var spin := 0.0
var dragging := false
var arrival: Tween


func setup(host: Control) -> void:
	app = host


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	scenario = app.state.case
	choices = Engineering.tools()
	app.screen_title(self, "03", "Tool Workshop", L.t("%s  /  Synthetic teaching case", L.t(scenario.title)))
	var content := UI.hbox(14)
	UI.fill(content)
	add_child(content)

	var chooser := _make_chooser()
	chooser.custom_minimum_size.x = 227
	chooser.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(chooser)

	var stage := _make_stage()
	UI.fill(stage)
	content.add_child(stage)

	var details := _make_details()
	details.custom_minimum_size.x = 367
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(details)

	var last_method: String = app.state.get("preview_method", app.state.get("method", "jet"))
	var remembered := Engineering.tool(last_method)
	if remembered.is_empty():
		last_method = "jet"
	var saved_spin := float(app.state.get("preview_spin", 0.0))
	_choose(last_method)
	_set_spin(saved_spin)


func _make_chooser() -> Control:
	var layout := UI.vbox(8)
	layout.add_child(UI.heading(L.t("Methods and systems"), 23))
	var group := ButtonGroup.new()
	for method in choices:
		var text := L.t(method.label)
		if not _available(method):
			text += "  ◇"
		var option := UI.button(text, _choose.bind(str(method.id)))
		option.name = "Method_" + str(method.id)
		option.tooltip_text = L.t("Inspect the %s teaching model.", L.t(method.label))
		option.toggle_mode = true
		option.button_group = group
		option.alignment = HORIZONTAL_ALIGNMENT_RIGHT if L.is_ar() else HORIZONTAL_ALIGNMENT_LEFT
		option.custom_minimum_size.y = 46
		layout.add_child(option)
		buttons[method.id] = option
	layout.add_child(UI.wrap(L.t("◇  Available to inspect only in this case."), 15, UI.MUTED))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(spacer)
	if app.state.guided:
		layout.add_child(UI.wrap(L.t(_guide()), 15, UI.AMBER))
	return UI.panel(layout)


func _guide() -> String:
	match scenario.id:
		"B":
			return "Start with a short connection profile."
		"C":
			return "Select a connection profile for the candidate bed."
		"D":
			return "Choose a system that lets you adjust orientation in the lateral."
	return "Inspect a profile and choose a method for your placement."


func _make_stage() -> Control:
	var layout := UI.vbox(9)
	var title := UI.hbox(8)
	title.add_child(UI.heading(L.t("Inspection bay"), 23))
	angle_readout = UI.label("0°", 16, UI.CYAN)
	angle_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	angle_readout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(angle_readout)
	layout.add_child(title)

	preview = SubViewportContainer.new()
	preview.name = "WorkshopModelPreview"
	preview.custom_minimum_size = Vector2(340, 279)
	preview.stretch = true
	preview.mouse_default_cursor_shape = Control.CURSOR_DRAG
	preview.gui_input.connect(_preview_input)
	preview.mouse_exited.connect(_stop_dragging)
	UI.fill(preview)
	layout.add_child(preview)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(460, 380)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	viewport.msaa_3d = Viewport.MSAA_2X
	preview.add_child(viewport)

	var world := Node3D.new()
	viewport.add_child(world)
	_set_lighting(world)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.35
	var camera_position := Vector3(2.8, 1.55, 6.2)
	camera.transform = Transform3D(Basis.looking_at(Vector3(0, -0.05, 0) - camera_position), camera_position)
	world.add_child(camera)
	model_pivot = Node3D.new()
	model_pivot.name = "WorkbenchTurntable"
	world.add_child(model_pivot)
	_make_stand(world)

	model_status = UI.wrap(L.t("Drag to rotate the preview. Geometry is illustrative."), 15, UI.MUTED)
	layout.add_child(model_status)

	var controls := UI.hbox(7)
	controls.layout_direction = Control.LAYOUT_DIRECTION_LTR
	var rotate_left := UI.button("−15°", _turn.bind(-15.0))
	rotate_left.text_direction = Control.TEXT_DIRECTION_LTR
	rotate_left.name = "RotatePreviewLeft"
	rotate_left.tooltip_text = L.t("Rotate preview 15° to the left. Keyboard Q.")
	var rotate_right := UI.button("+15°", _turn.bind(15.0))
	rotate_right.text_direction = Control.TEXT_DIRECTION_LTR
	rotate_right.name = "RotatePreviewRight"
	rotate_right.tooltip_text = L.t("Rotate preview 15° to the right. Keyboard E.")
	var reset := UI.button(L.t("Reset View"), _set_spin.bind(0.0))
	for button in [rotate_left, rotate_right, reset]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		controls.add_child(button)
	layout.add_child(controls)
	return UI.panel(layout)


func _set_lighting(world: Node3D) -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#0c171f")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#abc8d7")
	environment.ambient_light_energy = 0.66
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	world.add_child(world_environment)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-28, 37, 0)
	key.light_energy = 1.3
	key.light_color = Color("#e4edf0")
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(23, -150, 0)
	fill.light_energy = 1.2
	fill.light_color = Color("#dfa77a")
	world.add_child(fill)


func _make_stand(world: Node3D) -> void:
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(80, 80)
	var floor := _stage_mesh(floor_mesh, Color("#29373e"))
	floor.position.y = -1.36
	world.add_child(floor)

	var grid_mesh := ImmediateMesh.new()
	var grid_ink := StandardMaterial3D.new()
	grid_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	grid_ink.albedo_color = Color("#344951")
	grid_mesh.surface_begin(Mesh.PRIMITIVE_LINES, grid_ink)
	for axis in range(-8, 9):
		var coordinate := float(axis) * 0.42
		grid_mesh.surface_add_vertex(Vector3(coordinate, -1.355, -6))
		grid_mesh.surface_add_vertex(Vector3(coordinate, -1.355, 6))
		grid_mesh.surface_add_vertex(Vector3(-6, -1.355, coordinate))
		grid_mesh.surface_add_vertex(Vector3(6, -1.355, coordinate))
	grid_mesh.surface_end()
	var floor_grid := MeshInstance3D.new()
	floor_grid.mesh = grid_mesh
	world.add_child(floor_grid)

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.887
	ring_mesh.outer_radius = 0.912
	ring_mesh.rings = 32
	ring_mesh.ring_segments = 8
	var ring := _stage_mesh(ring_mesh, Color("#64bbc5"))
	ring.position.y = -1.296
	world.add_child(ring)

	var stand := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.height = 0.09
	mesh.top_radius = 0.84
	mesh.bottom_radius = 0.88
	mesh.radial_segments = 48
	stand.mesh = mesh
	var surface := StandardMaterial3D.new()
	surface.albedo_color = Color("#2d424e")
	surface.metallic = 0.35
	surface.roughness = 0.76
	stand.material_override = surface
	stand.position.y = -1.29
	world.add_child(stand)


func _stage_mesh(mesh: Mesh, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.84
	instance.material_override = material
	return instance


func _make_details() -> Control:
	var layout := UI.vbox(6)
	name_readout = UI.wrap("", 25)
	layout.add_child(name_readout)
	availability = UI.label("", 15)
	layout.add_child(availability)
	method_description = UI.wrap("", 16)
	layout.add_child(method_description)
	layout.add_child(HSeparator.new())

	layout.add_child(UI.label(L.t("Advantage"), 15, UI.CYAN))
	advantage = UI.wrap("", 15)
	layout.add_child(advantage)
	layout.add_child(UI.label(L.t("Limitation"), 15, UI.CYAN))
	limitation = UI.wrap("", 15)
	layout.add_child(limitation)
	layout.add_child(UI.label(L.t("Effect in this case"), 15, UI.AMBER))
	effect = UI.wrap("", 15)
	layout.add_child(effect)
	profile = ConnectionProfile.new()
	profile.custom_minimum_size.y = 45.0
	profile.mouse_filter = Control.MOUSE_FILTER_PASS
	profile.tooltip_text = L.t("Connection reach crosses the orange damage boundary when the tip extends beyond the shaded near-well zone.")
	layout.add_child(profile)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(spacer)
	proceed = UI.button(L.t("Open Depth-Control Console  →"), _continue, "primary")
	proceed.name = "OpenDepthConsole"
	layout.add_child(proceed)
	return UI.panel(layout)


func _available(method: Dictionary) -> bool:
	return scenario.id in method.available


func _choose(method_id: String) -> void:
	selected = Engineering.tool(method_id)
	app.state["preview_method"] = method_id
	for id in buttons:
		buttons[id].set_pressed_no_signal(id == method_id)
	name_readout.text = L.t(selected.label)
	method_description.text = L.t(selected.description)
	advantage.text = L.t(selected.advantage)
	limitation.text = L.t(selected.limitation)
	effect.text = L.t(Engineering.tool_effect(scenario, selected))
	profile.set_profile(float(selected.reach), float(scenario.damage_radius))
	var allowed := _available(selected)
	availability.text = L.t("Available for this case" if allowed else "Inspection only in this case")
	availability.add_theme_color_override("font_color", UI.CYAN if allowed else UI.AMBER)
	proceed.disabled = not allowed
	_show_model(method_id)


func _show_model(method_id: String) -> void:
	if is_instance_valid(sample_model):
		if is_instance_valid(arrival):
			arrival.kill()
		model_pivot.remove_child(sample_model)
		sample_model.queue_free()
		sample_model = null
	var model_path := MODEL_DIR + "workshop_" + method_id + ".glb"
	if ResourceLoader.exists(model_path, "PackedScene"):
		var asset := load(model_path) as PackedScene
		sample_model = asset.instantiate() as Node3D
		model_pivot.add_child(sample_model)
		if not app.settings.get("reduced_motion", false):
			sample_model.position.y = -0.26
			arrival = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			arrival.tween_property(sample_model, "position:y", 0.0, 0.34)
		model_status.text = L.t("Drag to rotate the preview. Geometry is illustrative.")
	else:
		model_status.text = L.t("Preview file unavailable.")
	_set_spin(0.0)


func _preview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		preview.accept_event()
	if event is InputEventMouseMotion and dragging:
		_turn(event.relative.x * 0.55)
		preview.accept_event()


func _stop_dragging() -> void:
	dragging = false


func _turn(delta: float) -> void:
	_set_spin(spin + delta)


func _set_spin(degrees: float) -> void:
	spin = fposmod(degrees, 360.0)
	app.state["preview_spin"] = spin
	model_pivot.rotation_degrees.y = spin
	angle_readout.text = "%.0f°" % spin


func _continue() -> void:
	if _available(selected):
		app.state.method = selected.id
		app.go("depth")


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode if event.physical_keycode else event.keycode:
			KEY_Q:
				_turn(-15.0)
				get_viewport().set_input_as_handled()
			KEY_E:
				_turn(15.0)
				get_viewport().set_input_as_handled()


class ConnectionProfile extends Control:
	var reach := 0.0
	var damage := 0.0

	func set_profile(profile_reach: float, damage_distance: float) -> void:
		reach = profile_reach
		damage = damage_distance
		queue_redraw()

	func _draw() -> void:
		var origin := Vector2(5.0, 14.0)
		var distance := size.x - 10.0
		var endpoint := origin.x + distance * reach
		var damage_edge := origin.x + distance * damage
		var alignment := HORIZONTAL_ALIGNMENT_RIGHT if L.is_ar() else HORIZONTAL_ALIGNMENT_LEFT
		draw_string(get_theme_default_font(), Vector2(origin.x, 10.0), L.t("Shaded area · damage     Line · connection"), alignment, int(distance), 12, UI.MUTED)
		draw_rect(Rect2(origin, Vector2(distance, 23.0)), Color("#504c3d"))
		draw_rect(Rect2(origin, Vector2(damage_edge - origin.x, 23.0)), Color("#805342"))
		for division in range(1, 9):
			var x := origin.x + (damage_edge - origin.x) * division / 9.0
			draw_line(Vector2(x - 2.0, origin.y + 22.0), Vector2(x + 2.0, origin.y + 1.0), Color("#a87155"), 1.0)
		draw_line(Vector2(damage_edge, origin.y - 4.0), Vector2(damage_edge, origin.y + 26.0), UI.AMBER, 1.0, true)
		var path_color := UI.CYAN if reach > damage else UI.AMBER
		draw_line(origin + Vector2(0, 11.0), Vector2(endpoint, origin.y + 11.0), path_color, 3.0, true)
		draw_circle(Vector2(endpoint, origin.y + 11.0), 4.0, path_color, true, -1.0, true)
