extends RefCounted
## Deterministic teaching model shared by all screens. Measured depths are in feet.
## Model coefficients and schematic connection profiles are synthetic assumptions.

const MISSION_PATH := "res://data/missions.json"
const TOOL_PATH := "res://data/tools.json"
const ENTRY_SKIN := 2.0
const COVERAGE_SKIN := 7.0
const DAMAGE_SKIN := 6.0
const MIN_ORIENTATION_FACTOR := 0.20
const PRESSURE_MARGIN := 1.0

static var _missions: Array = []
static var _tools: Array = []


static func _read_table(path: String) -> Array:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Array:
		return data
	push_error("Could not load teaching data at " + path)
	return []


static func missions() -> Array:
	if _missions.is_empty():
		_missions = _read_table(MISSION_PATH)
	return _missions.duplicate(true)


static func tools() -> Array:
	if _tools.is_empty():
		_tools = _read_table(TOOL_PATH)
	return _tools.duplicate(true)


static func mission(id: String) -> Dictionary:
	for case in missions():
		if case.id == id.to_upper():
			return case
	return {}


static func tool(id: String) -> Dictionary:
	for method in tools():
		if method.id == id.to_lower():
			return method
	return {}


static func tool_effect(case: Dictionary, method: Dictionary) -> String:
	if case.id not in method.available:
		return "Unavailable for this teaching case."
	if case.trajectory == "horizontal":
		if method.oriented:
			return "Select a bearing to change segment connectivity at the same MD."
		return "This comparison uses a fixed bearing of 0° from the section reference."
	if float(method.reach) >= float(case.damage_radius):
		return "The schematic profile reaches beyond this case’s damaged annulus."
	return "The schematic profile ends inside this case’s damaged annulus."


static func active_interval(case: Dictionary, sensor_md: float) -> Vector2:
	var center := sensor_md + float(case.sensor_offset)
	var half_length := float(case.active_length) * 0.5
	return Vector2(center - half_length, center + half_length)


static func tvd(case: Dictionary, md: float) -> float:
	if case.trajectory == "horizontal":
		return float(case.ref_tvd) + (md - float(case.md_min)) * float(case.tvd_slope)
	return md


static func _noise(md: float, seed: int) -> float:
	var phase := float(seed % 4096) * 0.183
	return (sin(md * 0.93 + phase) + 0.55 * sin(md * 2.72 + phase * 1.7)) / 1.55


static func log_samples(case: Dictionary) -> Array:
	var samples: Array = []
	for unit in case.formation_units:
		var md := float(unit.top)
		while md < float(unit.base):
			var variation := _noise(md, int(case.seed))
			samples.append({
				"md": md,
				"gamma": float(unit.gamma) + variation * 7.0,
				"porosity": float(unit.porosity) + variation * 1.6,
				"interpretation": unit.label,
				"productive": unit.productive,
			})
			md += 0.5
	var end := float(case.md_max)
	var last: Dictionary = samples.back().duplicate()
	last.md = end
	samples.append(last)
	return samples


static func ccl(case: Dictionary, actual_md: float, include_noise: bool = true) -> float:
	var response := 0.0
	for index in case.collars.size():
		var distance := actual_md - float(case.collars[index])
		var strength := 0.83 + 0.075 * float((index * 2 + int(case.seed)) % 3) + 0.12 * sin(float(index) * 1.79)
		var peak := exp(-pow(distance / 0.69, 2.0))
		var flanks := exp(-pow((absf(distance) - 1.12) / 0.49, 2.0))
		response += strength * (peak - 0.23 * flanks)
	if include_noise:
		response += 0.027 * _noise(actual_md, int(case.seed))
	return response


static func reference_marker(case: Dictionary, index: int) -> float:
	if index < 0 or index >= case.collars.size():
		return NAN
	return float(case.collars[index])


static func align(case: Dictionary, sensor_md: float, marker_md: float) -> Dictionary:
	var marker_valid := false
	for collar in case.collars:
		if absf(float(collar) - marker_md) < 0.01:
			marker_valid = true
			break
	if not marker_valid:
		return {"ok": false, "offset": 0.0, "message": "Select a marker from the casing tally."}
	if absf(sensor_md - marker_md) > 0.8:
		return {"ok": false, "offset": 0.0, "message": "Move the sensor to the live peak matching that reference marker."}
	return {
		"ok": true,
		"offset": float(case.registration_error),
		"message": "Aligned the live response to the surveyed reference tally.",
	}


static func _overlap(top: float, base: float, other_top: float, other_base: float) -> float:
	return maxf(0.0, minf(base, other_base) - maxf(top, other_top))


static func placement(case: Dictionary, sensor_md: float, picked_top: float, picked_base: float) -> Dictionary:
	var active := active_interval(case, sensor_md)
	var half_band := float(case.collar_half_width)
	var conflicts: Array = []
	for collar in case.collars:
		var top := maxf(active.x, float(collar) - half_band)
		var base := minf(active.y, float(collar) + half_band)
		if top <= base:
			conflicts.append({"top": top, "base": base, "collar": float(collar)})
	var in_range := is_finite(sensor_md) and active.x >= float(case.md_min) and active.y <= float(case.md_max)
	var valid := in_range and conflicts.is_empty()
	var message := "Full active interval clears the casing collar bands."
	if not in_range:
		message = "Move the full active interval inside the surveyed range."
	elif not conflicts.is_empty():
		message = "A collar exclusion band overlaps the active interval."
	var span := float(case.active_length)
	var target_coverage := _overlap(active.x, active.y, float(case.target_top), float(case.target_base)) / span
	var picked_coverage := _overlap(active.x, active.y, picked_top, picked_base) / span
	return {
		"valid": valid,
		"top": active.x,
		"base": active.y,
		"center": (active.x + active.y) * 0.5,
		"sensor_md": sensor_md,
		"conflicts": conflicts,
		"target_coverage": target_coverage,
		"picked_coverage": picked_coverage,
		"picked_top": picked_top,
		"picked_base": picked_base,
		"message": message,
	}


static func initial_connections(case: Dictionary) -> Array:
	return case.get("baseline_connections", []).duplicate(true)


static func angle_distance(angle: float, reference: float) -> float:
	return absf(wrapf(angle - reference, -180.0, 180.0))


static func effective_angle(case: Dictionary, method: Dictionary, selected_angle: float) -> float:
	if case.trajectory == "horizontal" and method.get("oriented", false):
		return fposmod(selected_angle, 360.0)
	return 0.0


static func orientation_factor(case: Dictionary, angle_deg: float) -> float:
	var error := angle_distance(angle_deg, float(case.target_angle))
	var sector := float(case.sector_half_width)
	var falloff := clampf((error - sector) / (180.0 - sector), 0.0, 1.0)
	return lerpf(1.0, MIN_ORIENTATION_FACTOR, falloff)


static func _cuts(top: float, base: float, records: Array) -> Array[float]:
	var cuts: Array[float] = [top, base]
	for connection in records:
		if _overlap(top, base, float(connection.top), float(connection.base)) <= 0.0:
			continue
		var start := maxf(top, float(connection.top))
		var end := minf(base, float(connection.base))
		if start not in cuts:
			cuts.append(start)
		if end not in cuts:
			cuts.append(end)
	cuts.sort()
	return cuts


static func _best_at(case: Dictionary, md: float, records: Array) -> Dictionary:
	var best: Dictionary = {}
	var merit := -1.0
	for connection in records:
		if md < float(connection.top) or md > float(connection.base):
			continue
		var quality := float(connection.get("quality", 1.0))
		var candidate := quality
		if case.trajectory == "horizontal":
			candidate *= orientation_factor(case, float(connection.angle_deg))
		elif float(connection.reach) < float(case.damage_radius):
			candidate *= 0.5
		if candidate > merit:
			merit = candidate
			best = connection
	return best


static func _same_geometry(a: Dictionary, b: Dictionary) -> bool:
	return a.reach == b.reach and a.angle_deg == b.angle_deg and a.quality == b.quality


static func apply_completion(case: Dictionary, method: Dictionary, confirmed: Dictionary, angle_deg: float, connections: Array) -> Array:
	if not confirmed.get("valid", false) or case.id not in method.get("available", []):
		return connections.duplicate(true)
	if not is_finite(angle_deg):
		return connections.duplicate(true)
	var candidate := {
		"top": float(confirmed.top),
		"base": float(confirmed.base),
		"reach": float(method.reach),
		"angle_deg": effective_angle(case, method, angle_deg),
		"quality": 1.0,
	}
	var records := connections.duplicate(true)
	records.append(candidate)
	var merged: Array = []
	for interval in case.productive_intervals:
		var cuts := _cuts(float(interval.top), float(interval.base), records)
		for index in range(cuts.size() - 1):
			var top := cuts[index]
			var base := cuts[index + 1]
			var best := _best_at(case, (top + base) * 0.5, records)
			if best.is_empty():
				continue
			if not merged.is_empty() and merged.back().base == top and _same_geometry(merged.back(), best):
				merged.back().base = base
			else:
				var slice := best.duplicate()
				slice.top = top
				slice.base = base
				merged.append(slice)
	return merged


static func maximum_drawdown(case: Dictionary) -> float:
	return maxf(0.0, float(case.pressure_outer) - float(case.bubble_point) - PRESSURE_MARGIN)


static func _invalid(message: String) -> Dictionary:
	return {
		"valid": false, "message": message, "model": "unavailable", "drawdown": 0.0,
		"p_wf": 0.0, "geometry_log": 0.0, "j_ideal": 0.0, "j_actual": 0.0,
		"q_ideal": 0.0, "q_actual": 0.0, "fe": 0.0, "skin": null,
		"skin_label": "N/A — invalid inputs", "skin_components": {}, "segments": [],
		"coverage": 0.0, "damage_fraction": 0.0,
	}


static func radial(properties: Dictionary, drawdown: float, skin: Variant) -> Dictionary:
	var permeability := float(properties.get("k", 0.0))
	var net_pay := float(properties.get("h", 0.0))
	var viscosity := float(properties.get("mu_o", 0.0))
	var oil_fvf := float(properties.get("b_o", 0.0))
	var outer_radius := float(properties.get("r_e", 0.0))
	var well_radius := float(properties.get("r_w", 0.0))
	for value in [permeability, net_pay, viscosity, oil_fvf, outer_radius, well_radius]:
		if not is_finite(value) or value <= 0.0:
			return _invalid("All radial flow properties must be finite and positive.")
	if outer_radius <= well_radius:
		return _invalid("Drainage radius must exceed wellbore radius.")
	if not is_finite(drawdown) or drawdown < 0.0:
		return _invalid("Enter a finite, nonnegative drawdown.")
	var geometry_log := log(outer_radius / well_radius)
	var condition_factor := 141.2 * viscosity * oil_fvf
	var reference_resistance := condition_factor * geometry_log
	if not is_finite(reference_resistance) or reference_resistance <= 0.0:
		return _invalid("Reference flow resistance must be finite and positive.")
	var reference_pi := permeability * net_pay / reference_resistance
	var actual_pi := 0.0
	var skin_label := "N/A — no connection"
	if skin != null:
		if not (skin is float or skin is int) or not is_finite(float(skin)):
			return _invalid("Modeled skin must be a finite number.")
		var actual_resistance := condition_factor * (geometry_log + float(skin))
		if not is_finite(actual_resistance) or actual_resistance <= 0.0:
			return _invalid("The logarithmic term plus skin must give positive flow resistance.")
		actual_pi = permeability * net_pay / actual_resistance
		skin_label = "%.2f" % skin
	if not is_finite(reference_pi) or reference_pi <= 0.0 or not is_finite(actual_pi):
		return _invalid("Productivity is outside the supported numerical range.")
	var reference_rate := reference_pi * drawdown
	var actual_rate := actual_pi * drawdown
	var efficiency := 100.0 * actual_pi / reference_pi
	if not is_finite(reference_rate) or not is_finite(actual_rate) or not is_finite(efficiency):
		return _invalid("Modeled flow is outside the supported numerical range.")
	return {
		"valid": true, "message": "", "model": "radial", "drawdown": drawdown,
		"p_wf": 0.0, "geometry_log": geometry_log, "j_ideal": reference_pi, "j_actual": actual_pi,
		"q_ideal": reference_rate, "q_actual": actual_rate, "fe": efficiency,
		"skin": skin, "skin_label": skin_label, "skin_components": {}, "segments": [],
		"coverage": 0.0, "damage_fraction": 0.0,
	}


static func benchmark() -> Dictionary:
	return radial({"k": 100.0, "h": 20.0, "mu_o": 2.0, "b_o": 1.2, "r_e": 1000.0, "r_w": 1.0}, 500.0, 3.0)


static func _vertical(case: Dictionary, connections: Array, drawdown: float) -> Dictionary:
	var productive_length := 0.0
	var connected_length := 0.0
	var damaged_length := 0.0
	for interval in case.productive_intervals:
		var top := float(interval.top)
		var base := float(interval.base)
		productive_length += base - top
		var cuts := _cuts(top, base, connections)
		for index in range(cuts.size() - 1):
			var length := cuts[index + 1] - cuts[index]
			var connection := _best_at(case, (cuts[index] + cuts[index + 1]) * 0.5, connections)
			if connection.is_empty():
				continue
			connected_length += length
			if float(connection.reach) < float(case.damage_radius):
				damaged_length += length
	if productive_length <= 0.0:
		return _invalid("The case needs a positive productive depth interval.")
	var coverage := connected_length / productive_length
	var damage_fraction := 0.0
	var skin: Variant = null
	var components: Dictionary = {}
	if connected_length > 0.0:
		damage_fraction = damaged_length / connected_length
		components = {
			"Entry": ENTRY_SKIN,
			"Limited interval": COVERAGE_SKIN * (1.0 - coverage),
			"Damaged connection": DAMAGE_SKIN * coverage * damage_fraction,
		}
		skin = float(components.Entry) + float(components["Limited interval"]) + float(components["Damaged connection"])
	var result := radial(case.radial, drawdown, skin)
	result.coverage = coverage
	result.damage_fraction = damage_fraction
	result.skin_components = components
	return result


static func _horizontal(case: Dictionary, connections: Array, drawdown: float) -> Dictionary:
	var reference_pi := 0.0
	var actual_pi := 0.0
	var total_length := 0.0
	var connected_length := 0.0
	var prior_base := -INF
	var contributions: Array = []
	for segment in case.segments:
		var top := float(segment.top)
		var base := float(segment.base)
		var ideal_pi := float(segment.ideal_j)
		if prior_base > top or base <= top or not is_finite(ideal_pi) or ideal_pi <= 0.0:
			return _invalid("Segments must be ordered, disjoint, and have positive reference productivity.")
		prior_base = base
		var cuts := _cuts(top, base, connections)
		var covered := 0.0
		var effective := 0.0
		for index in range(cuts.size() - 1):
			var length := cuts[index + 1] - cuts[index]
			var connection := _best_at(case, (cuts[index] + cuts[index + 1]) * 0.5, connections)
			if connection.is_empty():
				continue
			covered += length
			effective += length * orientation_factor(case, float(connection.angle_deg))
		var segment_length := base - top
		var factor := effective / segment_length
		var segment_pi := ideal_pi * factor
		total_length += segment_length
		connected_length += covered
		reference_pi += ideal_pi
		actual_pi += segment_pi
		contributions.append({
			"id": segment.id, "top": top, "base": base, "ideal_j": ideal_pi,
			"coverage": covered / segment_length, "orientation_factor": effective / covered if covered > 0.0 else 0.0,
			"factor": factor, "actual_j": segment_pi, "q_actual": segment_pi * drawdown,
		})
	if reference_pi <= 0.0:
		return _invalid("The lateral needs positive reference productivity.")
	return {
		"valid": true, "message": "", "model": "segments", "drawdown": drawdown,
		"p_wf": 0.0, "geometry_log": 0.0, "j_ideal": reference_pi, "j_actual": actual_pi,
		"q_ideal": reference_pi * drawdown, "q_actual": actual_pi * drawdown,
		"fe": 100.0 * actual_pi / reference_pi, "skin": null,
		"skin_label": "N/A — segment productivity model", "skin_components": {},
		"coverage": connected_length / total_length, "damage_fraction": 0.0, "segments": contributions,
	}


static func production(case: Dictionary, connections: Array, drawdown: float) -> Dictionary:
	var pressure_outer := float(case.get("pressure_outer", NAN))
	var bubble_point := float(case.get("bubble_point", NAN))
	if not is_finite(pressure_outer) or not is_finite(bubble_point) or bubble_point < 0.0:
		return _invalid("Enter finite, physically valid pressure conditions.")
	var flowing_pressure := pressure_outer - drawdown
	if not is_finite(drawdown) or drawdown < 0.0 or flowing_pressure < bubble_point + PRESSURE_MARGIN:
		return _invalid("Flowing pressure must be within the case range above bubble point.")
	var result: Dictionary
	if case.trajectory == "horizontal":
		result = _horizontal(case, connections, drawdown)
	else:
		result = _vertical(case, connections, drawdown)
	result.p_wf = flowing_pressure
	return result
