extends VBoxContainer

const UI = preload("res://scripts/ui.gd")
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
var spin := 0.0
var dragging := false


func setup(host: Control) -> void:
	app = host


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	scenario = app.state.case
	choices = Engineering.tools()
	app.screen_title(self, "03", "Tool Workshop", "%s  /  Synthetic teaching case" % str(scenario.title))
	var content := UI.hbox(14)
	UI.fill(content)
	add_child(content)

	var chooser := _make_chooser()
	chooser.custom_minimum_size.x = 239
	chooser.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(chooser)

	var stage := _make_stage()
	UI.fill(stage)
	content.add_child(stage)

	var details := _make_details()
	details.custom_minimum_size.x = 362
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(details)

	var last_method: String = app.state.get("method", "jet")
	var remembered := Engineering.tool(last_method)
	if remembered.is_empty() or not scenario.id in remembered.available:
		last_method = "jet"
	_choose(last_method)


func _make_chooser() -> Control:
	var layout := UI.vbox(10)
	layout.add_child(UI.label("Methods and systems", 18))
	var group := ButtonGroup.new()
	for method in choices:
		var text := str(method.label)
		if not _available(method):
			text += "  ◇"
		var option := UI.button(text, _choose.bind(str(method.id)))
		option.name = "Method_" + str(method.id)
		option.tooltip_text = "Inspect the " + str(method.label) + " teaching model."
		option.toggle_mode = true
		option.button_group = group
		option.alignment = HORIZONTAL_ALIGNMENT_LEFT
		option.custom_minimum_size.y = 49
		layout.add_child(option)
		buttons[method.id] = option
	layout.add_child(UI.wrap("◇  Available to inspect only in this case.", 15, UI.MUTED))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(spacer)
	if app.state.guided:
		layout.add_child(UI.wrap(_guide(), 16, UI.AMBER))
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
	title.add_child(UI.label("External model", 21))
	angle_readout = UI.label("0°", 16, UI.CYAN)
	angle_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	angle_readout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(angle_readout)
	layout.add_child(title)

	preview = SubViewportContainer.new()
	preview.name = "WorkshopModelPreview"
	preview.custom_minimum_size = Vector2(360, 305)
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

	model_status = UI.wrap("Drag to rotate the preview. Geometry is illustrative.", 15, UI.MUTED)
	layout.add_child(model_status)

	var controls := UI.hbox(7)
	var rotate_left := UI.button("−15°", _turn.bind(-15.0))
	rotate_left.name = "RotatePreviewLeft"
	rotate_left.tooltip_text = "Rotate preview 15° to the left. Keyboard Q."
	var rotate_right := UI.button("+15°", _turn.bind(15.0))
	rotate_right.name = "RotatePreviewRight"
	rotate_right.tooltip_text = "Rotate preview 15° to the right. Keyboard E."
	var reset := UI.button("Reset View", _set_spin.bind(0.0))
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


func _make_details() -> Control:
	var layout := UI.vbox(9)
	name_readout = UI.wrap("", 25)
	layout.add_child(name_readout)
	availability = UI.label("", 15)
	layout.add_child(availability)
	method_description = UI.wrap("", 16)
	layout.add_child(method_description)
	layout.add_child(HSeparator.new())

	layout.add_child(UI.label("Advantage", 15, UI.CYAN))
	advantage = UI.wrap("", 16)
	layout.add_child(advantage)
	layout.add_child(UI.label("Limitation", 15, UI.CYAN))
	limitation = UI.wrap("", 16)
	layout.add_child(limitation)
	layout.add_child(UI.label("Effect in this case", 15, UI.AMBER))
	effect = UI.wrap("", 16)
	layout.add_child(effect)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(spacer)
	proceed = UI.button("Open Depth-Control Console  →", _continue, "primary")
	proceed.name = "OpenDepthConsole"
	layout.add_child(proceed)
	return UI.panel(layout)


func _available(method: Dictionary) -> bool:
	return scenario.id in method.available


func _choose(method_id: String) -> void:
	selected = Engineering.tool(method_id)
	for id in buttons:
		buttons[id].set_pressed_no_signal(id == method_id)
	name_readout.text = selected.label
	method_description.text = selected.description
	advantage.text = selected.advantage
	limitation.text = selected.limitation
	effect.text = Engineering.tool_effect(scenario, selected)
	var allowed := _available(selected)
	availability.text = "Available for this case" if allowed else "Inspection only in this case"
	availability.add_theme_color_override("font_color", UI.CYAN if allowed else UI.AMBER)
	proceed.disabled = not allowed
	_show_model(method_id)


func _show_model(method_id: String) -> void:
	if is_instance_valid(sample_model):
		model_pivot.remove_child(sample_model)
		sample_model.queue_free()
		sample_model = null
	var model_path := MODEL_DIR + "workshop_" + method_id + ".glb"
	if ResourceLoader.exists(model_path, "PackedScene"):
		var asset := load(model_path) as PackedScene
		sample_model = asset.instantiate() as Node3D
		model_pivot.add_child(sample_model)
		model_status.text = "Drag to rotate the preview. Geometry is illustrative."
	else:
		model_status.text = "Preview file unavailable."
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
	model_pivot.rotation_degrees.y = spin
	angle_readout.text = "%.0f°" % spin


func _continue() -> void:
	if _available(selected):
		app.state.method = selected.id
		app.go("depth")


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Q:
				_turn(-15.0)
				get_viewport().set_input_as_handled()
			KEY_E:
				_turn(15.0)
				get_viewport().set_input_as_handled()
