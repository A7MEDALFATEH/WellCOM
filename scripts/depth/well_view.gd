extends SubViewportContainer
## Cameras and physical parts shared by the console, completion and cover.

const MODEL_DIR := "res://assets/models/"
const CASING_RADIUS := 0.45
const FORMATION_INTERFACE := 0.665
const CYAN := Color("#54ddd3")
const AMBER := Color("#ffc36a")
const RED := Color("#ff786f")

var case_data: Dictionary
var view_kind := "side"
var scene_root: Node3D
var well: Node3D
var tool: Node3D
var active_part: Node3D
var collars: Array[Node3D] = []
var collar_alerts: Array[Node3D] = []
var collar_beacons: Array[MeshInstance3D] = []
var collar_beacon_material: StandardMaterial3D
var camera: Camera3D
var detector_light: OmniLight3D
var camera_home := Vector3.ZERO
var camera_field := 0.0
var follow_sensor := false
var collar_signal := 0.0
var collar_capture := -1
var tunnels: Node3D
var end_cursor: Node3D
var end_rotor: Node3D
var end_model: Node3D
var flows: Node3D
var flow_dots: Array[Dictionary] = []
var inspection := true
var reduced_motion := false
var phase := 0.0
var reveal_remaining := 0.0


func setup(data: Dictionary, kind: String = "side") -> void:
	case_data = data
	view_kind = kind
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_2X
	add_child(viewport)
	scene_root = Node3D.new()
	viewport.add_child(scene_root)
	_build_environment()

	tunnels = Node3D.new()
	scene_root.add_child(tunnels)
	flows = Node3D.new()
	scene_root.add_child(flows)

	if kind == "end":
		end_model = _instance_glb("end_view")
		scene_root.add_child(end_model)
		end_rotor = end_model.find_child("OrientationRotor", true, false) as Node3D
		_remap_radial(end_model, ["EndDamagedAnnulus", "EndSandstone"], 0.976, 1.36)
		_build_end_cursor()
		return

	well = _instance_glb("well_cutaway")
	scene_root.add_child(well)
	_fit_formation()
	_remap_radial(well, ["DamagedAnnulus", "Sandstone_Upper", "Sandstone_Target", "Sandstone_Lower"], 0.98, 2.43)
	_build_collars()
	tool = _instance_glb("assembly")
	scene_root.add_child(tool)
	active_part = tool.find_child("ActiveInterval", true, false) as Node3D
	detector_light = OmniLight3D.new()
	detector_light.light_color = CYAN
	detector_light.light_energy = 0.0
	detector_light.omni_range = 1.6
	detector_light.position.z = 0.71
	tool.add_child(detector_light)


func _build_environment() -> void:
	var environment := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("#091820")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("#e5effa")
	settings.ambient_light_energy = 0.72
	environment.environment = settings
	scene_root.add_child(environment)

	var key := DirectionalLight3D.new()
	key.light_color = Color("#ffe4c8")
	key.light_energy = 1.12
	key.rotation_degrees = Vector3(-38.0, -30.0, 0.0)
	scene_root.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("#92d5f4")
	fill.light_energy = 0.68
	fill.rotation_degrees = Vector3(-12.0, 42.0, 0.0)
	scene_root.add_child(fill)

	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 6.75
	camera.near = 0.05
	camera.far = 60.0
	scene_root.add_child(camera)

	if view_kind == "end":
		camera.size = 3.67
		camera.keep_aspect = Camera3D.KEEP_WIDTH
		camera.position = Vector3(0.0, 10.0, 0.0)
		camera.look_at(Vector3.ZERO, Vector3.FORWARD)
	elif view_kind == "lateral":
		camera.size = 7.12
		camera.keep_aspect = Camera3D.KEEP_WIDTH
		camera.position = Vector3(0.0, 0.0, 10.0)
		camera.look_at(Vector3.ZERO, Vector3.RIGHT)
	elif view_kind == "side":
		camera.position = Vector3(0.0, 0.0, 10.0)
		camera.look_at(Vector3.ZERO)
	else:
		camera.size = 7.0
		camera.position = Vector3(4.0, 2.2, 10.5)
		camera.look_at(Vector3.ZERO)
	camera_home = camera.position
	camera_field = camera.size


func _instance_glb(stem: String) -> Node3D:
	var path := MODEL_DIR + stem + ".glb"
	if ResourceLoader.exists(path, "PackedScene"):
		var model := load(path) as PackedScene
		if model:
			return model.instantiate() as Node3D
	return Node3D.new()


func _mesh_bounds_in_parent(part: Node3D) -> AABB:
	var bounds := AABB()
	var mesh_nodes: Array[Node] = part.find_children("*", "MeshInstance3D", true, false)
	if part is MeshInstance3D:
		mesh_nodes.push_front(part)
	for node in mesh_nodes:
		var mesh_node := node as MeshInstance3D
		var mesh_transform := part.get_parent_node_3d().global_transform.affine_inverse() * mesh_node.global_transform
		var mesh_bounds: AABB = mesh_transform * mesh_node.get_aabb()
		bounds = bounds.merge(mesh_bounds) if bounds.has_volume() else mesh_bounds
	return bounds


func _fit_formation() -> void:
	var top := _md_to_y(case_data.target_top)
	var base := _md_to_y(case_data.target_base)
	_fit_bed("Sandstone_Upper", 3.0, top)
	_fit_bed("Sandstone_Target", top, base)
	_fit_bed("Sandstone_Lower", base, -3.0)


func _fit_bed(part_name: String, top: float, base: float) -> void:
	var part := well.find_child(part_name, true, false) as Node3D
	if part == null:
		return
	var bounds := _mesh_bounds_in_parent(part)
	if bounds.size.y < 0.01:
		return
	var offset := part.position.y
	var multiplier := (top - base) / bounds.size.y
	part.scale.y *= multiplier
	part.position.y = base + (offset - bounds.position.y) * multiplier


func _remap_radial(model: Node3D, parts: Array[String], source_boundary: float, outer: float) -> void:
	var case_boundary := FORMATION_INTERFACE + float(case_data.damage_radius)
	for part_name in parts:
		var part := model.find_child(part_name, true, false) as Node3D
		if part == null:
			continue
		var nodes: Array[Node] = part.find_children("*", "MeshInstance3D", true, false)
		if part is MeshInstance3D:
			nodes.push_front(part)
		for child in nodes:
			var instance := child as MeshInstance3D
			var source := instance.mesh as ArrayMesh
			if source == null:
				continue
			var resized := ArrayMesh.new()
			for index in source.get_surface_count():
				var vertices_and_attributes := source.surface_get_arrays(index)
				var vertices: PackedVector3Array = vertices_and_attributes[Mesh.ARRAY_VERTEX]
				for point_index in vertices.size():
					var vertex := vertices[point_index]
					var radius := Vector2(vertex.x, vertex.z).length()
					if radius < FORMATION_INTERFACE:
						continue
					var new_radius: float
					if radius <= source_boundary:
						new_radius = remap(radius, FORMATION_INTERFACE, source_boundary, FORMATION_INTERFACE, case_boundary)
					else:
						new_radius = remap(radius, source_boundary, outer, case_boundary, outer)
					var multiplier := new_radius / radius
					vertices[point_index] = Vector3(vertex.x * multiplier, vertex.y, vertex.z * multiplier)
				vertices_and_attributes[Mesh.ARRAY_VERTEX] = vertices
				resized.add_surface_from_arrays(source.surface_get_primitive_type(index), vertices_and_attributes)
				resized.surface_set_material(index, source.surface_get_material(index))
			instance.mesh = resized


func _build_collars() -> void:
	collar_beacon_material = StandardMaterial3D.new()
	collar_beacon_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	collar_beacon_material.albedo_color = CYAN
	var ring := TorusMesh.new()
	ring.inner_radius = 0.47
	ring.outer_radius = 0.53
	ring.rings = 28
	ring.ring_segments = 12
	for marker in case_data.collars:
		var collar := _instance_glb("collar")
		collar.position.y = _md_to_y(float(marker))
		collar.scale.y = maxf(0.17, _height(float(case_data.collar_half_width) * 2.0)) / 0.18
		scene_root.add_child(collar)
		collars.append(collar)

		var cut := BoxMesh.new()
		cut.size = Vector3(0.92, maxf(0.043, _height(float(case_data.collar_half_width) * 2.0)), 0.04)
		var alert := _mesh(cut, RED, scene_root)
		alert.position = Vector3(0.0, collar.position.y, 0.58)
		alert.hide()
		collar_alerts.append(alert)

		var beacon := MeshInstance3D.new()
		beacon.mesh = ring
		beacon.material_override = collar_beacon_material
		beacon.position = Vector3(0.0, collar.position.y, 0.07)
		beacon.hide()
		scene_root.add_child(beacon)
		collar_beacons.append(beacon)


func set_placement(sensor_md: float, top: float, base: float, angle: float, conflicts: Array = []) -> void:
	if view_kind == "end":
		end_cursor.rotation.y = -deg_to_rad(angle)
		if end_rotor:
			end_rotor.rotation.y = PI * 0.5 - deg_to_rad(angle)
		return
	tool.position.y = _md_to_y(sensor_md)
	tool.rotation.y = -deg_to_rad(angle)
	if active_part:
		active_part.position.y = _md_to_y((top + base) * 0.5) - tool.position.y
		active_part.scale.y = _height(base - top) / 0.64
		active_part.visible = inspection
	collar_capture = -1
	collar_signal = 0.0
	for index in case_data.collars.size():
		var distance := absf(sensor_md - float(case_data.collars[index]))
		var signal_strength := exp(-pow(distance / 1.08, 2))
		if signal_strength > collar_signal and signal_strength >= 0.18:
			collar_capture = index
			collar_signal = signal_strength
	for index in collar_beacons.size():
		collar_beacons[index].visible = index == collar_capture and collars[index].visible
	collar_beacon_material.albedo_color = CYAN.lerp(Color("#d5ffff"), collar_signal * 0.7)
	detector_light.light_energy = 0.10 + collar_signal * 2.4
	for index in collar_alerts.size():
		var alert := collar_alerts[index]
		alert.hide()
		for conflict in conflicts:
			if is_equal_approx(float(conflict.collar), float(case_data.collars[index])):
				alert.position.y = _md_to_y((float(conflict.top) + float(conflict.base)) * 0.5)
				var cut := (alert as MeshInstance3D).mesh as BoxMesh
				cut.size.y = maxf(0.035, _height(float(conflict.base) - float(conflict.top)))
				alert.show()


func set_layer(label: String, enabled: bool) -> void:
	if view_kind == "end":
		var part_name: String = {"Casing": "EndSteelCasing", "Cement": "EndCementSheath",
				"Damage": "EndDamagedAnnulus", "Rock": "EndSandstone"}[label]
		var part := end_model.find_child(part_name, true, false) as Node3D
		if part:
			part.visible = enabled
		return
	match label:
		"Casing":
			_set_well_part("SteelCasing", enabled)
			_set_well_part("CasingInnerFinish", enabled)
			for collar in collars:
				collar.visible = enabled
			for index in collar_beacons.size():
				collar_beacons[index].visible = enabled and index == collar_capture
		"Cement":
			_set_well_part("CementSheath", enabled)
		"Damage":
			_set_well_part("DamagedAnnulus", enabled)
		"Rock":
			for part in ["Sandstone_Upper", "Sandstone_Target", "Sandstone_Lower"]:
				_set_well_part(part, enabled)


func set_inspection(enabled: bool) -> void:
	inspection = enabled
	if active_part:
		active_part.visible = enabled


func _set_well_part(part_name: String, enabled: bool) -> void:
	if well:
		var part := well.find_child(part_name, true, false) as Node3D
		if part:
			part.visible = enabled


func _build_end_cursor() -> void:
	end_cursor = Node3D.new()
	scene_root.add_child(end_cursor)
	var shaft := BoxMesh.new()
	shaft.size = Vector3(0.065, 0.05, 1.53)
	_mesh(shaft, CYAN, end_cursor).position = Vector3(0.0, 0.17, -0.71)
	var point := CylinderMesh.new()
	point.top_radius = 0.0
	point.bottom_radius = 0.13
	point.height = 0.32
	point.radial_segments = 12
	var tip := _mesh(point, CYAN, end_cursor)
	tip.rotation.x = -PI / 2.0
	tip.position = Vector3(0.0, 0.17, -1.58)


func show_sector(center: float, half_width: float) -> void:
	if view_kind != "end":
		return
	var marker := SphereMesh.new()
	marker.radius = 0.031
	marker.height = 0.062
	marker.radial_segments = 8
	marker.rings = 4
	for i in range(25):
		var bearing := lerpf(center - half_width, center + half_width, float(i) / 24.0)
		_mesh(marker, AMBER, scene_root).position = _end_direction(bearing) * 1.54 + Vector3.UP * 0.14


func set_connections(connections: Array, reveal: bool = false) -> void:
	for node in tunnels.get_children():
		tunnels.remove_child(node)
		node.queue_free()
	for node in flows.get_children():
		flows.remove_child(node)
		node.queue_free()
	flow_dots.clear()
	var grow := reveal and not reduced_motion
	reveal_remaining = 0.44 if grow else 0.0

	for item in connections:
		var angle := float(item.get("angle_deg", 0.0))
		if view_kind == "end":
			var direction := _end_direction(angle)
			_make_tunnel(direction, Vector3(0.0, 0.08, 0.0), float(item.reach), grow)
			continue
		var axis := Vector3(1.0, 0.0, 0.30).normalized()
		if case_data.trajectory == "horizontal":
			axis = _end_direction(angle)
		var top := float(item.top)
		var base := float(item.base)
		var tunnel_count := clampi(ceili((base - top) / 4.0), 1, 4)
		for index in tunnel_count:
			var y := _md_to_y(lerpf(top, base, (0.5 + float(index)) / float(tunnel_count)))
			var center := Vector3(0.0, y, 0.0)
			_make_tunnel(axis, center, float(item.reach), grow)
			if float(item.get("quality", 1.0)) > 0.0:
				_make_flow(axis, center, float(item.reach), index)


func _make_tunnel(direction: Vector3, center: Vector3, reach: float, grow: bool) -> void:
	var pivot := Node3D.new()
	pivot.position = center
	pivot.rotation.y = atan2(-direction.z, direction.x)
	tunnels.add_child(pivot)
	var component := _instance_glb("tunnel")
	pivot.add_child(component)
	# The Blender profile starts at x = 0.45 and ends at x = 1.65.
	var length_scale := (FORMATION_INTERFACE + reach - CASING_RADIUS) / 1.2
	if grow:
		component.scale.x = 0.02
		component.position.x = CASING_RADIUS * 0.98
		var reveal := component.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		reveal.tween_property(component, "scale:x", length_scale, 0.44)
		reveal.tween_property(component, "position:x", CASING_RADIUS * (1.0 - length_scale), 0.44)
	else:
		component.scale.x = length_scale
		component.position.x = CASING_RADIUS * (1.0 - length_scale)


func _make_flow(direction: Vector3, center: Vector3, reach: float, index: int) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.038
	sphere.height = 0.076
	sphere.radial_segments = 8
	sphere.rings = 4
	var origin := center + direction * (FORMATION_INTERFACE + reach) + Vector3(0.0, 0.0, 0.05)
	var destination := center + direction * 0.37 + Vector3(0.0, 0.0, 0.05)
	for bead in 3:
		var dot := _mesh(sphere, CYAN.lerp(Color.WHITE, float(bead) * 0.16), flows)
		var offset := fposmod(float(index) * 0.13 + float(bead) / 3.0, 1.0)
		dot.position = origin.lerp(destination, offset)
		dot.visible = reveal_remaining <= 0.10
		flow_dots.append({"dot": dot, "origin": origin, "destination": destination, "phase": offset})


func _end_direction(angle: float) -> Vector3:
	var bearing := deg_to_rad(angle)
	return Vector3(sin(bearing), 0.0, -cos(bearing))


func _mesh(shape: Mesh, color: Color, parent: Node3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	instance.material_override = material
	parent.add_child(instance)
	return instance


func _md_to_y(md: float) -> float:
	return lerpf(3.0, -3.0, inverse_lerp(float(case_data.md_min), float(case_data.md_max), md))


func _height(length: float) -> float:
	return 6.0 * length / (float(case_data.md_max) - float(case_data.md_min))


func _process(delta: float) -> void:
	if is_instance_valid(camera) and is_instance_valid(tool):
		var tracking := follow_sensor and not reduced_motion
		var target := camera_home
		if tracking:
			target.y += clampf(tool.position.y * 0.7, -2.15, 2.15)
		var blend := 1.0 if reduced_motion else 1.0 - exp(-6.2 * delta)
		camera.position = camera.position.lerp(target, blend)
		camera.size = lerpf(camera.size, camera_field * (0.74 if tracking else 1.0), blend)
	reveal_remaining = maxf(0.0, reveal_remaining - delta)
	if reduced_motion:
		return
	phase = fposmod(phase + delta * 0.62, 1.0)
	for flow in flow_dots:
		var dot := flow.dot as Node3D
		var origin: Vector3 = flow.origin
		dot.visible = reveal_remaining <= 0.10
		dot.position = origin.lerp(flow.destination, fposmod(phase + float(flow.phase), 1.0))
