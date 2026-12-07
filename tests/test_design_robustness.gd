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

func test_the_previous_joint_gets_a_rod_that_ends_at_the_new_joint() -> void:
	simulation.add_joint({"name": "Extra", "origin": [0.0, 0.06, 0.0]}, 3)
	var previous := simulation.get_definition()["joints"][2] as Dictionary
	var rod: Dictionary = previous["visual"]
	assert_eq(rod["type"], "rod", "the old fixed-size part is replaced by a rod")
	assert_eq(rod["color"], "7fb2e5", "same look as the custom joints")
	_assert_point(rod["to"], [0.0, 0.06, 0.0], "ending at the new joint")
	var joint := simulation.get_definition()["joints"][3] as Dictionary
	assert_true((joint["link_visual"] as Dictionary).is_empty(), "no second, overlapping link")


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


func test_a_prismatic_joint_gets_a_rail_and_no_block() -> void:
	simulation.add_joint({"name": "Slide", "kind": "prismatic", "axis": [0.0, 1.0, 0.0],
			"min": 0, "max": 80, "origin": [0.0, 0.05, 0.0]}, 5)
	var joint := simulation.get_definition()["joints"][5] as Dictionary
	var rail: Dictionary = joint["link_visual"]
	assert_eq(rail["type"], "rod", "rail")
	var end: Array = rail["to"]
	assert_almost_eq(float(end[1]), 0.13, "rail covers the 80 mm of travel", 0.0001)
	assert_false((joint["visual"] as Dictionary).has("parts"), "no extra blocks")
	assert_true((joint["visual"] as Dictionary)["type"] != "box", "no block around the joint")


func test_no_hubs_or_blocks_are_drawn_around_new_joints() -> void:
	simulation.add_joint({"name": "Extra", "origin": [0.0, 0.06, 0.0]}, 3)
	simulation.add_joint({"name": "Slide", "kind": "prismatic", "axis": [0.0, 1.0, 0.0], "max": 50}, 99)
	var view := _view()
	assert_true(view.find_child("hub_extra", true, false) == null, "no hub")
	assert_true(view.find_child("hub_slide", true, false) == null, "no hub")
	assert_true(view.find_child("mesh_slide_part_0", true, false) == null, "no block part")
	view.free()


func test_the_spec_carries_axis_and_link_visual() -> void:
	simulation.add_joint({"name": "Extra", "axis": [1.0, 0.0, 0.0], "origin": [0.0, 0.06, 0.0]}, 0)
	var entry := simulation.spec.joints[0]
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


func test_the_previous_joint_rod_is_drawn_to_the_new_joint() -> void:
	simulation.add_joint({"name": "Extra", "origin": [0.0, 0.06, 0.0]}, 3)
	var view := _view()
	var rod := view.find_child("mesh_elbow", true, false) as MeshInstance3D
	assert_true(rod != null, "the rod exists")
	assert_eq(rod.get_parent().name, &"joint_elbow", "it hangs on the previous joint")
	var ends := _rod_ends(rod)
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


func test_the_rod_stays_attached_when_the_new_joint_turns() -> void:
	simulation.add_joint({"name": "Extra", "axis": [0.0, 0.0, 1.0], "origin": [0.0, 0.06, 0.0],
			"min": -90, "max": 90}, 3)
	simulation.robot.get_joint(&"extra").snap_to(deg_to_rad(60.0))
	var view := _view()
	var rod := view.find_child("mesh_elbow", true, false) as MeshInstance3D
	assert_vec3(_rod_ends(rod)[1], Vector3(0.0, 0.06, 0.0), "still ends at the joint pivot", 0.0005)
	view.free()


func test_the_preexisting_arm_has_no_decorative_parts() -> void:
	var view := _view()
	for mesh in _meshes_under(view.find_child("joint_base", true, false)):
		if mesh.name == &"ToolView" or mesh.get_parent().name == &"ToolView":
			continue
		assert_true(mesh.mesh is BoxMesh, "only rods: %s" % mesh.name)
	for joint in simulation.spec.joints:
		assert_eq((joint["visual"] as Dictionary)["type"], "rod", "%s is a rod" % joint["id"])
	view.free()


func test_inserting_in_the_middle_leaves_no_overlapping_parts() -> void:
	simulation.add_joint({"name": "Extra", "origin": [0.0, 0.1, 0.0]}, 2)
	var definition := simulation.get_definition()
	var joints: Array = definition["joints"]
	for i in joints.size() - 1:
		var rod: Dictionary = (joints[i] as Dictionary)["visual"]
		_assert_point(rod["to"], (joints[i + 1] as Dictionary)["origin"], "joint %d reaches joint %d" % [i, i + 1])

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


# --- emergency stop ----------------------------------------------------------

func test_an_emergency_stop_survives_adding_a_joint() -> void:
	simulation.emergency_stop()
	assert_true(simulation.robot.is_frozen(), "frozen before")
	simulation.add_joint({"name": "Extra"}, 2)
	assert_true(simulation.robot.is_frozen(), "still frozen after the redesign")
	assert_eq(simulation.robot.get_state_id(), &"fault", "in the fault state")


func test_a_frozen_arm_does_not_move_after_a_redesign() -> void:
	simulation.set_manual_joint(&"base", deg_to_rad(40.0))
	run_for(simulation, 0.3)
	simulation.emergency_stop()
	simulation.add_joint({"name": "Extra"}, 2)
	var before := simulation.robot.get_joint(&"base").value
	simulation.set_manual_joint(&"base", deg_to_rad(-40.0))
	run_for(simulation, 1.0)
	assert_eq(simulation.robot.get_joint(&"base").value, before, "the base stays where it stopped")


func test_resetting_after_a_redesign_unfreezes_the_arm() -> void:
	simulation.emergency_stop()
	simulation.add_joint({"name": "Extra"}, 2)
	simulation.reset_emergency_stop()
	assert_false(simulation.robot.is_frozen(), "motion allowed again")
	assert_eq(simulation.robot.get_state_id(), &"idle", "idle after the reset")


func test_the_queue_stays_paused_after_an_emergency_stop_and_redesign() -> void:
	simulation.emergency_stop()
	simulation.add_joint({"name": "Extra"}, 2)
	assert_false(simulation.queue.is_running(), "the program does not restart by itself")


func test_without_an_emergency_stop_the_robot_stays_idle_after_a_redesign() -> void:
	simulation.add_joint({"name": "Extra"}, 2)
	assert_false(simulation.robot.is_frozen(), "not frozen")
