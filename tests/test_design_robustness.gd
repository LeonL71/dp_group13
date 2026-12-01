## Regression tests for redesigned robots: joints must be visible and connected in the
## 3D view, and an automatic cycle that cannot be planned must not make the app crawl.
class_name TestDesignRobustness
extends TestCase

var simulation: Simulation


func before_each() -> void:
	simulation = make_simulation()
	PickAndPlacePlanner.plans_made = 0


func _assert_point(actual: Array, expected: Array, message: String) -> void:
	for i in 3:
		assert_almost_eq(float(actual[i]), float(expected[i]), message, 0.0001)


func _view() -> RobotView:
	var view := RobotView.new()
	view.build(simulation)
	return view


func _meshes_under(node: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for child in node.get_children():
		if child is MeshInstance3D:
			found.append(child)
		found.append_array(_meshes_under(child))
	return found


## The rod a node draws: its length (box size along Y) and the two end points in the
## frame of its parent.
func _rod_ends(rod: MeshInstance3D) -> Array[Vector3]:
	var half := (rod.mesh as BoxMesh).size.y * 0.5
	var axis := rod.basis.y.normalized()
	return [rod.position - axis * half, rod.position + axis * half]


# --- the visuals the designer makes ------------------------------------------

func test_a_joint_with_a_link_gets_a_rod_back_to_the_previous_joint() -> void:
	simulation.add_joint({"name": "Extra", "origin": [0.0, 0.06, 0.0]}, 3)
	var joint := simulation.get_definition()["joints"][3] as Dictionary
	var link: Dictionary = joint["link_visual"]
	assert_eq(link["type"], "rod", "the incoming link is a rod")
	assert_eq(link["from"], [0.0, 0.0, 0.0], "from the previous joint")
	_assert_point(link["to"], [0.0, 0.06, 0.0], "to the new joint")


func test_the_link_after_a_new_joint_reaches_the_next_joint() -> void:
	simulation.add_joint({"name": "Extra"}, 3)
	var definition := simulation.get_definition()
	var own: Dictionary = (definition["joints"][3] as Dictionary)["visual"]
	var next_origin: Array = (definition["joints"][4] as Dictionary)["origin"]
	assert_eq(own["type"], "rod", "a rod after the joint")
	_assert_point(own["to"], next_origin, "ending at the origin of the next joint")


func test_the_last_joint_reaches_the_tool() -> void:
	simulation.add_joint({"name": "Last"}, 99)
	var definition := simulation.get_definition()
	var own: Dictionary = (definition["joints"].back() as Dictionary)["visual"]
	var tool_mount: Array = definition["tool_mount"]
	_assert_point(own["to"], tool_mount, "ends at the tool mount")


func test_a_joint_without_any_link_still_has_a_visible_hub() -> void:
	simulation.add_joint({"name": "Zero", "origin": [0.0, 0.0, 0.0]}, 99)
	simulation.apply_design(_with_tool_mount_zero(simulation.get_definition()))
	var view := _view()
	var hub := view.find_child("hub_zero", true, false) as MeshInstance3D
	assert_true(hub != null, "the hub exists")
	assert_true(hub.mesh != null, "and has a mesh")
	view.free()


func _with_tool_mount_zero(definition: Dictionary) -> Dictionary:
	definition["tool_mount"] = [0.0, 0.0, 0.0]
	return definition


func test_a_prismatic_joint_gets_a_rail_and_a_block() -> void:
	simulation.add_joint({"name": "Slide", "kind": "prismatic", "axis": [0.0, 1.0, 0.0],
			"min": 0, "max": 80, "origin": [0.0, 0.05, 0.0]}, 5)
	var joint := simulation.get_definition()["joints"][5] as Dictionary
	var rail: Dictionary = joint["link_visual"]
	assert_eq(rail["type"], "rod", "rail")
	var end: Array = rail["to"]
	assert_almost_eq(float(end[1]), 0.13, "rail covers the 80 mm of travel", 0.0001)
	var parts: Array = (joint["visual"] as Dictionary).get("parts", [])
	var has_block: bool = (joint["visual"] as Dictionary)["type"] == "box"
	for part in parts:
		has_block = has_block or part["type"] == "box"
	assert_true(has_block, "a block marks the sliding part")


func test_the_spec_carries_axis_and_link_visual() -> void:
	simulation.add_joint({"name": "Extra", "axis": [1.0, 0.0, 0.0], "origin": [0.0, 0.06, 0.0]}, 3)
	var entry := simulation.spec.joints[3]
	assert_eq(entry["axis"], Vector3.RIGHT, "axis for the hub")
	assert_false((entry["link_visual"] as Dictionary).is_empty(), "link for the view")


# --- the 3D view -------------------------------------------------------------

func test_every_joint_of_a_redesigned_arm_is_drawn() -> void:
	simulation.add_joint({"name": "A", "origin": [0.0, 0.06, 0.0]}, 3)
	simulation.add_joint({"name": "B", "axis": [0.0, 1.0, 0.0]}, 0)
	simulation.add_joint({"name": "C", "kind": "prismatic", "axis": [0.0, 1.0, 0.0], "min": 0, "max": 50}, 99)
	var view := _view()
	for joint in simulation.spec.joints:
		var pivot := view.find_child("joint_" + String(joint["id"]), true, false) as Node3D
		assert_true(pivot != null, "pivot for %s" % joint["id"])
		assert_true(_meshes_under(pivot).size() > 0, "%s has geometry" % joint["id"])
	view.free()


func test_the_incoming_link_hangs_on_the_previous_joint() -> void:
	simulation.add_joint({"name": "Extra", "origin": [0.0, 0.06, 0.0]}, 3)
	var view := _view()
	var link := view.find_child("link_extra", true, false) as MeshInstance3D
	assert_true(link != null, "the link exists")
	assert_eq(link.get_parent().name, &"joint_elbow", "it belongs to the previous joint, not the new one")
	var ends := _rod_ends(link)
	assert_vec3(ends[0], Vector3.ZERO, "starts at the previous joint", 0.0005)
	assert_vec3(ends[1], Vector3(0.0, 0.06, 0.0), "ends at the new joint", 0.0005)
	view.free()


func test_a_joint_at_the_base_gets_its_link_from_the_ground() -> void:
	simulation.add_joint({"name": "Riser", "axis": [0.0, 1.0, 0.0], "origin": [0.0, 0.1, 0.0]}, 0)
	var view := _view()
	var link := view.find_child("link_riser", true, false) as MeshInstance3D
	assert_true(link != null, "the link exists")
	assert_eq(link.get_parent(), view, "drawn in the world frame")
	view.free()


func test_the_new_link_follows_the_joint_when_it_turns() -> void:
	simulation.add_joint({"name": "Extra", "axis": [0.0, 0.0, 1.0], "origin": [0.0, 0.06, 0.0],
			"min": -90, "max": 90}, 3)
	simulation.get_definition()
	simulation.robot.get_joint(&"extra").snap_to(deg_to_rad(60.0))
	var view := _view()
	var link := view.find_child("link_extra", true, false) as MeshInstance3D
	var ends := _rod_ends(link)
	assert_vec3(ends[1], Vector3(0.0, 0.06, 0.0), "the incoming rod stays attached to the previous joint", 0.0005)
	view.free()


func test_a_hub_lies_along_the_joint_axis() -> void:
	simulation.add_joint({"name": "Extra", "axis": [1.0, 0.0, 0.0], "origin": [0.0, 0.06, 0.0]}, 3)
	var view := _view()
	var hub := view.find_child("hub_extra", true, false) as MeshInstance3D
	assert_true(hub != null, "hub exists")
	assert_true(absf(hub.basis.y.dot(Vector3.RIGHT)) > 0.999, "the cylinder points along X")
	view.free()


func test_rods_can_point_in_any_direction() -> void:
	var view := RobotView.new()
	for direction in [Vector3.UP, Vector3.DOWN, Vector3.RIGHT, Vector3(1, 1, 0), Vector3(0, 0, -1)]:
		var basis := view._basis_along(direction)
		assert_true(basis.y.dot(direction.normalized()) > 0.999, "Y axis along %s" % str(direction))
		assert_almost_eq(basis.determinant(), 1.0, "a proper rotation for %s" % str(direction), 0.001)
	assert_eq(view._basis_along(Vector3.ZERO), Basis(), "no direction, no rotation")
	view.free()


func test_the_view_is_rebuilt_without_leftovers() -> void:
	var view := _view()
	var first := view.get_child_count()
	simulation.add_joint({"name": "Extra"}, 2)
	view.build(simulation)
	view.build(simulation)
	var pivots := 0
	for child in view.get_children():
		if String(child.name).begins_with("joint_"):
			pivots += 1
	assert_eq(pivots, 1, "only the first pivot hangs on the view, the others are nested")
	assert_true(view.get_child_count() <= first + 3, "no pile-up of old nodes")
	view.free()


# --- lag: plans that cannot work ------------------------------------------------

## A joint below the base lifts the whole arm 8 cm; the cube on the floor is out of reach.
func _make_the_cube_unreachable() -> void:
	assert_eq(simulation.add_joint({"name": "Riser", "axis": [0.0, 1.0, 0.0], "origin": [0.0, 0.08, 0.0]}, 0), "", "design applied")


func test_an_impossible_plan_is_not_retried_every_step() -> void:
	_make_the_cube_unreachable()
	simulation.set_strategy(&"auto_cycle")
	PickAndPlacePlanner.plans_made = 0
	run_for(simulation, 5.0)
	assert_true(PickAndPlacePlanner.plans_made <= 2, "planned %d times in 600 steps" % PickAndPlacePlanner.plans_made)
	assert_false(simulation.queue.is_running(), "nothing is running")


func test_an_impossible_plan_is_explained() -> void:
	_make_the_cube_unreachable()
	simulation.set_strategy(&"auto_cycle")
	run_for(simulation, 0.1)
	assert_false(simulation.snapshot().strategy_note.is_empty(), "the GUI is told why nothing happens")


func test_the_note_disappears_when_planning_works_again() -> void:
	_make_the_cube_unreachable()
	simulation.set_strategy(&"auto_cycle")
	run_for(simulation, 0.1)
	simulation.apply_design(RobotLoader.load_definition(&"dobot_magician"))
	simulation.set_strategy(&"auto_cycle")
	assert_eq(simulation.snapshot().strategy_note, "", "no note for a workable arm")
	assert_true(simulation.queue.is_running(), "and the cycle runs")


func test_an_impossible_plan_costs_little_time() -> void:
	_make_the_cube_unreachable()
	simulation.set_strategy(&"auto_cycle")
	var started := Time.get_ticks_msec()
	run_for(simulation, 5.0)
	var elapsed := Time.get_ticks_msec() - started
	assert_true(elapsed < 1500, "600 steps took %d ms" % elapsed)


func test_a_far_away_target_is_rejected_at_once() -> void:
	simulation.add_joint({"name": "Extra"}, 2)
	var tool := simulation.robot.get_active_tool()
	var started := Time.get_ticks_msec()
	for i in 50:
		assert_true(ArmKinematics.solve_tool_down(simulation.robot, Vector3(-3.0, 0.0, 1.0), tool.grip_offset()).is_empty(),
				"out of reach")
	assert_true(Time.get_ticks_msec() - started < 500, "50 rejections are quick")


func test_the_planner_runs_again_when_the_situation_changes() -> void:
	_make_the_cube_unreachable()
	simulation.set_strategy(&"auto_cycle")
	run_for(simulation, 0.1)
	var plans := PickAndPlacePlanner.plans_made
	simulation.robot.get_joint(&"base").snap_to(deg_to_rad(10.0))
	run_for(simulation, 0.1)
	assert_true(PickAndPlacePlanner.plans_made > plans, "a different pose is a new situation")


# --- random designs ----------------------------------------------------------------

func _random_joint(rng: RandomNumberGenerator, name: String) -> Dictionary:
	var axes := [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]]
	var lengths := [0.0, 0.03, 0.08, 0.2]
	return {
		"name": name,
		"kind": "prismatic" if rng.randf() < 0.3 else "rotational",
		"axis": axes[rng.randi_range(0, 2)],
		"origin": [0.0, lengths[rng.randi_range(0, 3)], 0.0],
		"min": 0.0 if rng.randf() < 0.5 else -45.0,
		"max": 60.0,
	}


func test_random_designs_never_stall_the_automatic_cycle() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	for round_index in 12:
		var sim := make_simulation()
		for k in rng.randi_range(1, 4):
			sim.add_joint(_random_joint(rng, "J%d_%d" % [round_index, k]), rng.randi_range(0, sim.robot.joints.size()))
		sim.set_strategy(&"auto_cycle")
		PickAndPlacePlanner.plans_made = 0
		var started := Time.get_ticks_msec()
		for i in 360:
			sim.tick(Simulation.FIXED_DT)
		var elapsed := Time.get_ticks_msec() - started
		assert_true(PickAndPlacePlanner.plans_made <= 4, "round %d planned %d times" % [round_index, PickAndPlacePlanner.plans_made])
		assert_true(elapsed < 2500, "round %d took %d ms for 360 steps" % [round_index, elapsed])
		var snap := sim.snapshot()
		assert_eq(snap.joint_values.size(), sim.robot.joints.size(), "round %d: snapshot matches the arm" % round_index)
		assert_true(sim.queue.is_running() or not snap.strategy_note.is_empty(),
				"round %d: either it runs or it says why not" % round_index)


func test_random_designs_are_drawn_completely() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for round_index in 8:
		var sim := make_simulation()
		for k in rng.randi_range(1, 4):
			sim.add_joint(_random_joint(rng, "J%d_%d" % [round_index, k]), rng.randi_range(0, sim.robot.joints.size()))
		var view := RobotView.new()
		view.build(sim)
		for joint in sim.spec.joints:
			var pivot := view.find_child("joint_" + String(joint["id"]), true, false) as Node3D
			assert_true(pivot != null and _meshes_under(pivot).size() > 0,
					"round %d: %s is drawn" % [round_index, joint["id"]])
		view.free()


func test_redesigning_while_the_cycle_runs_is_safe() -> void:
	simulation.set_strategy(&"auto_cycle")
	run_for(simulation, 3.0)
	for i in 5:
		simulation.add_joint({"name": "Extra %d" % i}, 2)
		run_for(simulation, 0.5)
	assert_eq(simulation.get_strategy_id(), &"manual", "each redesign stops the cycle")
	assert_eq(simulation.robot.joints.size(), 10, "all joints are there")
	simulation.set_strategy(&"auto_cycle")
	run_for(simulation, 0.5)
	assert_true(simulation.queue.is_running() or not simulation.snapshot().strategy_note.is_empty(), "it can start again")
