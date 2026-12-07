extends SubViewportContainer
## Shared surface establishing shot. The well pad and animated part pivots come from Blender.

const FIELD := "res://assets/models/surface_field.glb"
const DAWN_SKY := preload("res://scripts/field/dawn_sky.gdshader")
const SANDSTONE := preload("res://scripts/field/sandstone_ground.gdshader")

var application: Node
var mode := "cover"
var phase := 0.0
var camera: Camera3D
var sky_dome: MeshInstance3D
var walking_beam: Node3D
var flywheel: Node3D
var beacon: OmniLight3D
var dust: CPUParticles3D
var camera_location := Vector3(15.2, 7.0, 21.4)
var camera_target := Vector3(0.30, 3.85, -0.65)
var has_stage := false


func setup(app: Node, view_mode := "cover") -> void:
	application = app
	mode = view_mode
	if has_stage:
		_frame_view()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true
	clip_contents = true

	var viewport := SubViewport.new()
	viewport.name = "SurfaceViewport"
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	viewport.msaa_3d = Viewport.MSAA_2X
	add_child(viewport)

	var world := Node3D.new()
	world.name = "SurfaceStage"
	viewport.add_child(world)
	var field := load(FIELD) as PackedScene
	if field:
		var surface := field.instantiate() as Node3D
		world.add_child(surface)
		var ground := surface.find_child("Dune*", true, false) as MeshInstance3D
		if ground:
			var stone := ShaderMaterial.new()
			stone.shader = SANDSTONE
			ground.material_override = stone
		walking_beam = surface.find_child("PumpBeam", true, false) as Node3D
		flywheel = surface.find_child("PumpFlywheel", true, false) as Node3D
		var beacon_mount := surface.find_child("DerrickBeacon", true, false) as Node3D
		if beacon_mount:
			beacon = _lamp(beacon_mount, Vector3.ZERO, Color("#ff9769"), 0.5, 1.4)

	_create_light(world)
	_create_sky(world)
	_create_dust(world)
	camera = Camera3D.new()
	camera.name = "FieldCamera"
	camera.near = 0.1
	camera.far = 220.0
	world.add_child(camera)
	camera.current = true
	has_stage = true
	_frame_view()


func _frame_view() -> void:
	match mode:
		"briefing":
			camera_location = Vector3(11.4, 5.5, 16.9)
			camera_target = Vector3(0.25, 4.4, -0.4)
			camera.fov = 47.0
		"map":
			camera_location = Vector3(14.4, 9.2, 24.0)
			camera_target = Vector3(0.0, 3.2, -1.3)
			camera.fov = 42.0
		_:
			camera_location = Vector3(13.7, 6.9, 19.8)
			camera_target = Vector3(0.27, 4.1, -0.3)
			camera.fov = 42.0
	_update_camera(0.0)


func _create_light(world: Node3D) -> void:
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#bac9e6")
	environment.ambient_light_energy = 0.67
	environment.set_fog_enabled(true)
	environment.fog_light_color = Color("#b7a19a")
	environment.fog_density = 0.0060

	var atmosphere := WorldEnvironment.new()
	atmosphere.environment = environment
	world.add_child(atmosphere)

	var sunlight := DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-26, -45, 0)
	sunlight.light_color = Color("#ffd4a3")
	sunlight.light_energy = 1.42
	sunlight.shadow_enabled = true
	sunlight.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sunlight.directional_shadow_max_distance = 49.0
	sunlight.directional_shadow_blend_splits = true
	sunlight.shadow_blur = 1.45
	world.add_child(sunlight)

	_lamp(world, Vector3(-9.4, 4.1, 5.3), Color("#ffe3a6"), 0.37, 5.1)
	_lamp(world, Vector3(9.3, 4.1, 4.9), Color("#ffe3a6"), 0.39, 4.4)
	_lamp(world, Vector3(2.9, 1.55, 0.77), Color("#ffd79b"), 0.55, 3.1)


func _create_sky(world: Node3D) -> void:
	var dome := SphereMesh.new()
	dome.radius = 180.0
	dome.height = dome.radius * 2.0
	dome.radial_segments = 48
	dome.rings = 24
	var material := ShaderMaterial.new()
	material.shader = DAWN_SKY
	sky_dome = MeshInstance3D.new()
	sky_dome.name = "Dawn sky"
	sky_dome.mesh = dome
	sky_dome.material_override = material
	sky_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(sky_dome)


func _lamp(parent: Node3D, point: Vector3, ink: Color, energy: float, radius: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = point
	lamp.light_color = ink
	lamp.light_energy = energy
	lamp.omni_range = radius
	parent.add_child(lamp)
	return lamp


func _create_dust(world: Node3D) -> void:
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.albedo_color = Color(0.94, 0.82, 0.64, 0.22)
	ink.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var grain := QuadMesh.new()
	grain.size = Vector2(0.023, 0.023)
	grain.material = ink

	dust = CPUParticles3D.new()
	dust.name = "Windborne sand"
	dust.amount = 38
	dust.lifetime = 6.0
	dust.preprocess = 5.0
	dust.mesh = grain
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(14.0, 1.1, 10.0)
	dust.position = Vector3(-3.0, 1.30, 4.0)
	dust.direction = Vector3(0.95, 0.05, 0.25)
	dust.gravity = Vector3.ZERO
	dust.spread = 16.0
	dust.initial_velocity_min = 0.25
	dust.initial_velocity_max = 1.3
	dust.emitting = not _reduce_motion()
	world.add_child(dust)


func _reduce_motion() -> bool:
	return is_instance_valid(application) and bool(application.settings.get("reduced_motion", false))


func _process(delta: float) -> void:
	if not has_stage:
		return
	var reduced := _reduce_motion()
	if dust.emitting == reduced:
		dust.emitting = not reduced
	if reduced:
		_update_camera(0.0)
		return
	phase += delta
	_update_camera(phase)
	if walking_beam:
		walking_beam.rotation.z = 0.17 * sin(phase * 0.96)
	if flywheel:
		flywheel.rotation.z = -phase * 0.96
	if beacon:
		beacon.light_energy = 0.17 + 0.83 * pow(maxf(0.0, sin(phase * 2.8)), 6.0)


func _update_camera(time: float) -> void:
	var orbit := Vector3(sin(time * 0.43) * 0.64, sin(time * 0.31) * 0.15, sin(time * 0.38) * 0.34)
	var approach := Vector3(0.0, 0.0, (1.0 - smoothstep(0.0, 2.3, time)) * 1.06) if mode == "briefing" else Vector3.ZERO
	camera.position = camera_location + orbit + approach
	sky_dome.position = camera.position
	camera.look_at(camera_target + Vector3(0.18 * sin(time * 0.26), 0, 0))
