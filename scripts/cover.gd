extends HBoxContainer

const UI = preload("res://scripts/ui.gd")
const L = preload("res://scripts/i18n.gd")
const FIELD_VIEW := "res://scripts/field/field_view.gd"
const TITLES := [
	"University of Kirkuk",
	"College of Engineering",
	"Department of Petroleum Engineering",
]
const PREPARED_BY := [
	"Issa Majid", "Saud Khalaf", "Ali Ibrahim", "Ayman Saadoun",
	"Abdullah Mahmoud", "Saba Alaa", "Farah Mohammed", "Maryam Kamal",
]

var _app: Control
var _stage: Control
var _surface_button: Button
var _well_button: Button
var _preview_caption: Label
var _assembly: Node3D
var _collar_light: OmniLight3D
var _status: Label
var _elapsed := 0.0


func setup(app: Control) -> void:
	_app = app


func _ready() -> void:
	add_theme_constant_override("separation", 24)
	var identity := UI.vbox(10)
	identity.custom_minimum_size.x = 551
	identity.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(identity)
	_add_identity(identity)
	_add_preview()


func _add_identity(parent: VBoxContainer) -> void:
	var crest_row := UI.hbox(10)
	parent.add_child(crest_row)
	_add_crest(crest_row, "university", TITLES[0])
	_add_crest(crest_row, "college", TITLES[1])
	var institution := UI.vbox(0)
	institution.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	institution.add_child(UI.heading(L.t(TITLES[0]), 23))
	institution.add_child(UI.label(L.t(TITLES[1]), 17))
	institution.add_child(UI.label(L.t(TITLES[2]), 15, UI.MUTED))
	crest_row.add_child(institution)

	var title := UI.heading(L.t("Perforation &\nEfficiency Optimizer"), 54 if L.is_ar() else 63)
	title.add_theme_constant_override("line_spacing", -9)
	parent.add_child(title)
	parent.add_child(UI.heading(L.t("Well Completion and simulation"), 25 if L.is_ar() else 28, UI.CYAN))

	var divider := ColorRect.new()
	divider.color = UI.CORAL
	divider.custom_minimum_size = Vector2(63, 2)
	divider.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(divider)

	parent.add_child(UI.label(L.t("Presented to: Dr.Faaiz Hadi"), 18, UI.AMBER))
	var roster := UI.vbox(3)
	roster.add_child(UI.label(L.t("Prepared by:"), 15, UI.MUTED))
	var names := UI.hbox(31)
	for column in range(2):
		var name_list := UI.vbox(0)
		name_list.custom_minimum_size.x = 194
		for i in range(4):
			name_list.add_child(UI.label(L.t(PREPARED_BY[column * 4 + i]), 17))
		names.add_child(name_list)
	roster.add_child(names)
	parent.add_child(roster)

	var actions := UI.hbox(7)
	parent.add_child(actions)
	var start := UI.button(L.t("Start Simulation  →"), func() -> void: _app.go("map"), "primary")
	start.name = "StartSimulation"
	start.custom_minimum_size = Vector2(161, 43)
	actions.add_child(start)
	actions.add_child(UI.button(L.t("How to Play"), _app.open_help))
	actions.add_child(UI.button(L.t("Engineering Notes"), _app.open_notes))
	actions.add_child(UI.button(L.t("Exit"), func() -> void: get_tree().quit(), "quiet"))


func _add_crest(row: HBoxContainer, file_name: String, institution: String) -> void:
	var tile := UI.panel()
	tile.custom_minimum_size = Vector2(61, 66)
	tile.add_theme_stylebox_override("panel", UI.box(Color("#f8f4eb"), Color("#fffaf0"), 5, 5))
	tile.tooltip_text = L.t(institution)
	var path := "res://assets/logos/%s.png" % file_name
	if ResourceLoader.exists(path):
		var logo := TextureRect.new()
		logo.texture = load(path)
		logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tile.add_child(logo)
	else:
		tile.add_child(UI.wrap(L.t(institution), 12, UI.BG))
	row.add_child(tile)


func _add_preview() -> void:
	var layout := UI.vbox(7)
	var panel := UI.panel(layout)
	panel.add_theme_stylebox_override("panel", UI.box(Color("#101e2a"), Color("#415764"), 9, 9))
	UI.fill(panel)
	add_child(panel)

	var toolbar := UI.hbox(6)
	layout.add_child(toolbar)
	var heading := UI.heading(L.t("Kirkuk Training Field"), 22)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(heading)
	var presentations := ButtonGroup.new()
	_surface_button = UI.button(L.t("Surface"), _replace_preview.bind(false), "quiet")
	_well_button = UI.button(L.t("Downhole"), _replace_preview.bind(true), "quiet")
	for button in [_surface_button, _well_button]:
		button.toggle_mode = true
		button.button_group = presentations
		toolbar.add_child(button)

	_stage = Control.new()
	_stage.clip_contents = true
	_stage.layout_direction = Control.LAYOUT_DIRECTION_LTR
	UI.fill(_stage)
	layout.add_child(_stage)

	var caption_row := UI.hbox(10)
	layout.add_child(caption_row)
	_preview_caption = UI.label("", 14, UI.MUTED)
	_preview_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption_row.add_child(_preview_caption)
	_status = UI.mono("", 12, UI.AMBER)
	caption_row.add_child(_status)
	_replace_preview(bool(_app.state.get("cover_downhole", false)))


func _replace_preview(downhole: bool) -> void:
	_app.state["cover_downhole"] = downhole
	for child in _stage.get_children():
		_stage.remove_child(child)
		child.queue_free()
	_assembly = null
	_collar_light = null
	_surface_button.set_pressed_no_signal(not downhole)
	_well_button.set_pressed_no_signal(downhole)
	var script: Script = load(FIELD_VIEW) if ResourceLoader.exists(FIELD_VIEW) else null
	if not downhole and script != null:
		var field: Control = script.new()
		_stage.add_child(field)
		field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		field.setup(_app, "cover")
		_preview_caption.text = L.t("Drilling pad · Wellhead · Control station")
		_status.text = L.t("SURFACE")
	else:
		_add_well_preview()
		_preview_caption.text = L.t("Casing · Cement · Sandstone")
		_status.text = L.t("CCL / SCANNING")


func _add_well_preview() -> void:
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	viewport.msaa_3d = Viewport.MSAA_2X
	holder.add_child(viewport)

	var world := Node3D.new()
	viewport.add_child(world)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#101b28")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#b5cada")
	environment.environment.ambient_light_energy = 0.66
	world.add_child(environment)
	var key := DirectionalLight3D.new()
	key.light_color = Color("#fff0de")
	key.light_energy = 1.25
	key.rotation_degrees = Vector3(-32, -28, 0)
	world.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("#8adcff")
	rim.light_energy = 0.85
	rim.rotation_degrees = Vector3(-8, 126, 0)
	world.add_child(rim)

	_add_model(world, "well_cutaway", Vector3.ZERO)
	_add_model(world, "collar", Vector3(0, 0.7, 0))
	_assembly = _add_model(world, "assembly", Vector3(0, 1.85, 0))
	_collar_light = OmniLight3D.new()
	_collar_light.position = Vector3(0, 0.7, 0.48)
	_collar_light.light_color = UI.CYAN
	_collar_light.light_energy = 0.0
	_collar_light.omni_range = 1.55
	world.add_child(_collar_light)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 6.65
	world.add_child(camera)
	camera.position = Vector3(4.0, 1.7, 9.0)
	camera.look_at(Vector3.ZERO)
	camera.current = true


func _add_model(parent: Node3D, name_part: String, location: Vector3) -> Node3D:
	var path := "res://assets/models/%s.glb" % name_part
	if not ResourceLoader.exists(path):
		return null
	var source: PackedScene = load(path)
	var model := source.instantiate() as Node3D
	parent.add_child(model)
	model.position = location
	return model


func _process(delta: float) -> void:
	if not is_instance_valid(_assembly):
		return
	if _app.settings["reduced_motion"]:
		_assembly.position.y = 0.7
		_collar_light.light_energy = 0.0
		_status.text = L.t("CCL / SENSOR")
		return
	_elapsed += delta
	_assembly.position.y = 0.55 + 1.35 * cos(_elapsed * 0.72)
	var proximity := 1.0 - clampf(absf(_assembly.position.y - 0.7) / 0.27, 0.0, 1.0)
	_collar_light.light_energy = proximity * 2.6
	_status.text = L.t("CCL / COLLAR" if proximity > 0.48 else "CCL / SCANNING")
