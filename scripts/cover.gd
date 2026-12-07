extends HBoxContainer

const UI = preload("res://scripts/ui.gd")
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
var _assembly: Node3D
var _collar_light: OmniLight3D
var _status: Label
var _elapsed := 0.0


func setup(app: Control) -> void:
	_app = app


func _ready() -> void:
	add_theme_constant_override("separation", 31)
	var identity := UI.vbox(11)
	identity.custom_minimum_size.x = 633
	identity.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(identity)
	_add_identity(identity)
	_add_well_preview()


func _add_identity(parent: VBoxContainer) -> void:
	var crest_row := UI.hbox(11)
	parent.add_child(crest_row)
	_add_crest(crest_row, "university", "University of Kirkuk")
	_add_crest(crest_row, "college", "College of Engineering")
	var institution := UI.vbox(0)
	institution.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	institution.add_child(UI.heading(TITLES[0], 24))
	institution.add_child(UI.label(TITLES[1], 17))
	institution.add_child(UI.label(TITLES[2], 15, UI.MUTED))
	crest_row.add_child(institution)

	var title := UI.heading("Perforation &\nEfficiency Optimizer", 72)
	title.add_theme_constant_override("line_spacing", -12)
	parent.add_child(title)
	parent.add_child(UI.heading("Well Completion and simulation", 30, UI.CYAN))

	var divider := HSeparator.new()
	parent.add_child(divider)

	var lecturer := UI.label("Presented to: Dr.Faaiz Hadi", 19, UI.AMBER)
	parent.add_child(lecturer)
	var roster := UI.vbox(3)
	roster.add_child(UI.label("Prepared by:", 15, UI.MUTED))
	var names := UI.hbox(35)
	for column in range(2):
		var name_list := UI.vbox(2)
		name_list.custom_minimum_size.x = 206
		for i in range(4):
			name_list.add_child(UI.label(PREPARED_BY[column * 4 + i], 18))
		names.add_child(name_list)
	roster.add_child(names)
	parent.add_child(roster)

	var actions := UI.hbox(8)
	parent.add_child(actions)
	var start := UI.button("Start Simulation  →", func() -> void: _app.go("map"), "primary")
	start.custom_minimum_size = Vector2(194, 43)
	actions.add_child(start)
	actions.add_child(UI.button("How to Play", _app.open_help))
	actions.add_child(UI.button("Engineering Notes", _app.open_notes))
	actions.add_child(UI.button("Exit", func() -> void: get_tree().quit(), "quiet"))


func _add_crest(row: HBoxContainer, file_name: String, institution: String) -> void:
	var tile := UI.panel()
	tile.custom_minimum_size = Vector2(70, 74)
	tile.add_theme_stylebox_override("panel", UI.box(Color("#f8f4eb"), Color("#fffaf0"), 5, 4))
	tile.tooltip_text = institution
	var path := "res://assets/logos/%s.png" % file_name
	if ResourceLoader.exists(path):
		var logo := TextureRect.new()
		logo.texture = load(path)
		logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tile.add_child(logo)
	else:
		tile.add_child(UI.wrap(institution + " logo", 12, UI.BG))
	row.add_child(tile)


func _add_well_preview() -> void:
	var preview := UI.vbox(8)
	var panel := UI.panel(preview)
	panel.add_theme_stylebox_override("panel", UI.box(Color("#141f29"), UI.LINE, 13, 8))
	UI.fill(panel)
	add_child(panel)

	var top := UI.hbox(12)
	var title := UI.mono("CASED WELL  /  CUTAWAY", 13)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(UI.mono("ILLUSTRATIVE GEOMETRY", 11, UI.MUTED))
	preview.add_child(top)

	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.custom_minimum_size = Vector2(160, 260)
	UI.fill(holder)
	preview.add_child(holder)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_2X
	holder.add_child(viewport)

	var world := Node3D.new()
	viewport.add_child(world)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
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

	var footer := UI.hbox(15)
	var caption := UI.wrap("Casing · cement · sandstone", 15, UI.MUTED)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(caption)
	_status = UI.mono("CCL  /  SCANNING", 12)
	footer.add_child(_status)
	preview.add_child(footer)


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
		_status.text = "CCL  /  SENSOR"
		return
	_elapsed += delta
	_assembly.position.y = 0.55 + 1.35 * cos(_elapsed * 0.72)
	var proximity := 1.0 - clampf(absf(_assembly.position.y - 0.7) / 0.27, 0.0, 1.0)
	_collar_light.light_energy = proximity * 2.6
	_status.text = "CCL  /  COLLAR" if proximity > 0.48 else "CCL  /  SCANNING"
