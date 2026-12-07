extends SceneTree
## Run from the project root with Godot --headless --script tests/engineering_test.gd.

const Engineering = preload("res://scripts/engineering.gd")

var failures := 0
var assertions := 0


func _initialize() -> void:
	_radial_formulas()
	_depth_and_correlation()
	_damage_and_existing_producer()
	_lateral_orientation()
	print("%d engineering assertions, %d failures" % [assertions, failures])
	quit(1 if failures else 0)


func _expect(condition: bool, description: String) -> void:
	assertions += 1
	if not condition:
		failures += 1
		push_error(description)


func _radial_formulas() -> void:
	var a := Engineering.mission("A")
	var benchmark := Engineering.benchmark()
	_expect(benchmark.valid, "The required benchmark is valid.")
	_expect(absf(benchmark.geometry_log - 6.907755) < 0.00001, "Use natural logarithms.")
	_expect(absf(benchmark.q_ideal - 427.0) < 1.0, "Benchmark reference rate is about 427 STB/day.")
	_expect(absf(benchmark.q_actual - 298.0) < 1.0, "Benchmark actual rate is about 298 STB/day.")
	_expect(absf(benchmark.fe - 69.7) < 0.1, "Benchmark FE is about 69.7%.")
	var zero_skin := Engineering.radial(a.radial, 500.0, 0.0)
	var greater_skin := Engineering.radial(a.radial, 500.0, 6.0)
	var zero_drawdown := Engineering.radial(a.radial, 0.0, 3.0)
	_expect(is_equal_approx(zero_skin.fe, 100.0), "Zero skin yields 100% FE.")
	_expect(greater_skin.q_actual < benchmark.q_actual and benchmark.q_actual < zero_skin.q_actual, "Additional positive skin lowers rate.")
	_expect(zero_drawdown.q_actual == 0.0 and is_equal_approx(zero_drawdown.fe, benchmark.fe), "Zero drawdown gives zero rate with unchanged PI-based FE.")
	var disconnected := Engineering.production(a, [], 500.0)
	_expect(disconnected.q_actual == 0.0 and disconnected.skin == null and disconnected.fe == 0.0, "A new disconnected well has zero rate and undefined skin.")
	var bad_radii: Dictionary = a.radial.duplicate()
	bad_radii.r_w = bad_radii.r_e
	_expect(not Engineering.radial(bad_radii, 500.0, 3.0).valid, "Reject radii with no valid drainage region.")
	_expect(not Engineering.radial(a.radial, 500.0, -7.0).valid, "Reject a nonpositive actual denominator.")
	_expect(not Engineering.production(a, [], 1300.0).valid, "Reject flowing pressure at bubble point.")
	_expect(Engineering.production(a, [], Engineering.maximum_drawdown(a)).valid, "Allow the supported pressure limit above bubble point.")
	_expect(not Engineering.production(a, [], -1.0).valid, "Reject negative drawdown.")
	a.pressure_outer = a.bubble_point
	_expect(not Engineering.production(a, [], 0.0).valid, "Reject invalid pressure cases at zero drawdown.")


func _depth_and_correlation() -> void:
	var a := Engineering.mission("A")
	var conflict := Engineering.placement(a, 8041.0, a.target_top, a.target_base)
	_expect(not conflict.valid and conflict.conflicts.size() == 1, "Detect an end overlapping a collar while the center remains clear.")
	_expect(conflict.center == 8049.0 and conflict.conflicts[0].top > conflict.center, "Report the actual overlap rather than using the center.")
	var fixed := Engineering.placement(a, 8056.0, a.target_top, a.target_base)
	_expect(fixed.valid and fixed.top == 8058.0 and fixed.base == 8070.0, "Moving the sensor corrects the full-interval placement.")
	_expect(fixed.center - fixed.sensor_md == a.sensor_offset, "Sensor MD and active center differ by signed offset.")
	_expect(not Engineering.placement(a, a.md_max, a.target_top, a.target_base).valid, "Reject placement outside the surveyed range.")
	var b := Engineering.mission("B")
	var collar := Engineering.reference_marker(b, 2)
	_expect(collar == 9237.0 and Engineering.ccl(b, collar) > 0.65, "The surveyed fixed collar gives a recognizable seeded CCL peak.")
	_expect(Engineering.ccl(b, collar) == Engineering.ccl(b, collar), "The same depth and seed produce the same live response.")
	_expect(not Engineering.align(b, collar - 6.0, collar).ok, "Reject a live response at the wrong marker.")
	var alignment := Engineering.align(b, collar, collar)
	_expect(alignment.ok and alignment.offset == 4.0, "Match the reference collar to remove the synthetic +4-ft bias.")
	var logs := Engineering.log_samples(a)
	_expect(logs[0].md == a.md_min and logs.back().md == a.md_max, "Logs span the entire measured depth window.")


func _damage_and_existing_producer() -> void:
	var b := Engineering.mission("B")
	var valid_b := Engineering.placement(b, 9237.0, b.target_top, b.target_base)
	var bullet := Engineering.tool("bullet")
	var jet := Engineering.tool("jet")
	var short_link := Engineering.apply_completion(b, bullet, valid_b, 0.0, [])
	var long_link := Engineering.apply_completion(b, jet, valid_b, 0.0, [])
	var inside := Engineering.production(b, short_link, 500.0)
	var beyond := Engineering.production(b, long_link, 500.0)
	_expect(short_link[0].reach < b.damage_radius and long_link[0].reach > b.damage_radius, "B profiles end on opposite sides of the damage boundary.")
	_expect(inside.damage_fraction == 1.0 and beyond.damage_fraction == 0.0, "The same geometry controls the damage skin assumption.")
	_expect(beyond.skin < inside.skin and beyond.q_actual > inside.q_actual, "Clearing the annulus lowers modeled skin and increases modeled rate.")
	var laser := Engineering.apply_completion(b, Engineering.tool("laser"), valid_b, 0.0, [])
	_expect(is_equal_approx(Engineering.production(b, laser, 500.0).q_actual, beyond.q_actual), "Equal connectivity yields equal output regardless of method name.")
	var c := Engineering.mission("C")
	var initial := Engineering.initial_connections(c)
	var baseline := Engineering.production(c, initial, 500.0)
	var repeated_baseline := Engineering.placement(c, c.sensor_start, c.target_top, c.target_base)
	var ineffective := Engineering.apply_completion(c, jet, repeated_baseline, 0.0, initial)
	_expect(ineffective == initial and baseline.q_actual > 0.0, "Ineffective attempt preserves existing connections.")
	_expect(is_equal_approx(Engineering.production(c, ineffective, 500.0).q_actual, baseline.q_actual), "Failed improvement retains baseline rate.")
	var outside := Engineering.placement(c, 10012.0, c.target_top, c.target_base)
	_expect(outside.valid and Engineering.apply_completion(c, jet, outside, 0.0, initial) == initial, "A legal placement in sealing shale leaves the producer unchanged.")
	var candidate := Engineering.placement(c, 10053.0, c.target_top, c.target_base)
	var shallow := Engineering.apply_completion(c, bullet, candidate, 0.0, initial)
	var improved := Engineering.apply_completion(c, jet, candidate, 0.0, initial)
	var repeated := Engineering.apply_completion(c, jet, candidate, 0.0, improved)
	_expect(repeated == improved and improved.size() == 2, "Repeating a connected interval does not add a duplicate.")
	_expect(Engineering.production(c, improved, 500.0).q_actual > baseline.q_actual, "Connecting the candidate adds productivity.")
	_expect(Engineering.production(c, shallow, 500.0).q_actual >= baseline.q_actual, "Adding a shallow candidate connection cannot reduce original productivity.")


func _lateral_orientation() -> void:
	var d := Engineering.mission("D")
	var hops := Engineering.tool("hops")
	var placement := Engineering.placement(d, 12553.0, d.target_top, d.target_base)
	_expect(placement.valid and placement.top == 12539.0 and placement.base == 12553.0, "Lateral active interval uses the negative sensor offset.")
	_expect(Engineering.tvd(d, placement.sensor_md) < placement.sensor_md, "Lateral true vertical depth is separate from MD.")
	var poor_links := Engineering.apply_completion(d, hops, placement, 0.0, [])
	var good_links := Engineering.apply_completion(d, hops, placement, d.target_angle, [])
	var poor := Engineering.production(d, poor_links, 500.0)
	var good := Engineering.production(d, good_links, 500.0)
	_expect(poor.coverage == good.coverage and poor.fe < good.fe, "At the same MD and drawdown, rotation improves FE without changing coverage.")
	_expect(good.model == "segments" and good.skin == null and good.segments.size() == 4, "Lateral output uses the separate segment model and has no skin.")
	_expect(is_equal_approx(good.j_ideal, 0.80), "The lateral reference PI is the sum of unique segment PIs.")
	var duplicate := Engineering.apply_completion(d, hops, placement, d.target_angle, good_links)
	_expect(duplicate == good_links, "Repeating a lateral completion records no duplicate contribution.")
	var at_zero := Engineering.production(d, good_links, 0.0)
	_expect(at_zero.q_actual == 0.0 and is_equal_approx(at_zero.fe, good.fe), "Lateral zero drawdown gives zero rate with unchanged segment-model FE.")
	var fixed_method := Engineering.tool("jet")
	_expect(Engineering.effective_angle(d, fixed_method, d.target_angle) == 0.0, "A fixed carrier does not inherit HOPS orientation capability.")
