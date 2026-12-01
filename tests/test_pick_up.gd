## Picking objects up: workspace, tool grasp rules, inverse kinematics, planner and
## the automatic pick-and-place cycle.
class_name TestPickUp
extends TestCase

var simulation: Simulation


func before_each() -> void:
	simulation = make_simulation()


# --- helpers ----------------------------------------------------------------

func _spot(spot_id: StringName) -> Vector3:
	return simulation.workspace.get_spot(spot_id)["position"]


func _cube() -> Workpiece:
	return simulation.workspace.pieces[0]


## Puts the arm into a pose at once (no motion), without touching the tool.
func _pose(pose: Dictionary) -> void:
	for joint_id in pose.keys():
		simulation.robot.get_joint(StringName(joint_id)).snap_to(deg_to_rad(float(pose[joint_id])))


func _grasp_pose(point: Vector3) -> Dictionary:
	var tool := simulation.robot.get_active_tool()
	return ArmKinematics.solve_tool_down(simulation.robot, point, tool.grip_offset())


func _above_pick() -> Vector3:
	return _spot(&"pick") + Vector3(0.0, _cube().rest_height(), 0.0)


# --- workspace --------------------------------------------------------------

func test_the_cube_starts_resting_on_the_pick_spot() -> void:
	assert_eq(simulation.workspace.pieces.size(), 1, "one workpiece")
	assert_eq(simulation.workspace.spots.size(), 2, "two marked spots")
	var cube := _cube()
	assert_almost_eq(cube.position.y, cube.size * 0.5, "rests on the floor")
	assert_almost_eq(cube.position.x, _spot(&"pick").x, "on the pick spot (x)")
	assert_almost_eq(cube.position.z, _spot(&"pick").z, "on the pick spot (z)")


func test_spec_and_snapshot_describe_the_workspace() -> void:
	assert_eq(simulation.spec.pieces.size(), 1, "piece in the spec")
	assert_eq(simulation.spec.spots.size(), 2, "spots in the spec")
	var snap := simulation.snapshot()
	assert_eq(snap.piece_positions.size(), 1, "piece position in the snapshot")
	assert_eq(snap.held_piece, &"", "nothing held at the start")


# --- inverse kinematics -----------------------------------------------------

func test_inverse_kinematics_puts_the_grip_point_on_the_target() -> void:
	for tool_index in simulation.robot.tools.size():
		simulation.select_tool(tool_index)
		for spot_id in [&"pick", &"place"]:
			for height in [0.015, 0.115]:
				var target := _spot(spot_id) + Vector3(0.0, height, 0.0)
				var pose := _grasp_pose(target)
				assert_false(pose.is_empty(), "pose found for %s at %.3f" % [spot_id, height])
				_pose(pose)
				assert_vec3(simulation.robot.get_grip_point(), target,
						"grip point reaches %s at %.3f" % [spot_id, height], 0.002)


func test_inverse_kinematics_points_the_tool_down() -> void:
	_pose(_grasp_pose(_above_pick()))
	var tool_axis := simulation.robot.get_end_effector_transform().basis.y
	assert_true(tool_axis.dot(Vector3.DOWN) > 0.999, "tool axis points straight down")


func test_inverse_kinematics_rejects_unreachable_points() -> void:
	var tool := simulation.robot.get_active_tool()
	assert_true(ArmKinematics.solve_tool_down(simulation.robot, Vector3(-2.0, 0.0, 0.0), tool.grip_offset()).is_empty(),
			"far away is out of reach")
	assert_true(ArmKinematics.solve_tool_down(simulation.robot, Vector3(0.0, 0.0, 0.0), tool.grip_offset()).is_empty(),
			"straight under the base is out of reach")


# --- grasp rules of the tools ----------------------------------------------

func test_gripper_closing_on_the_cube_picks_it_up() -> void:
	_pose(_grasp_pose(_above_pick()))
	run_for(simulation, 0.1)
	assert_true(simulation.workspace.get_held() == null, "an open gripper does not take the cube")
	simulation.trigger_tool_action(&"close")
	run_for(simulation, 0.5)
	assert_true(simulation.workspace.get_held() == _cube(), "closed gripper holds the cube")
	assert_eq(simulation.snapshot().held_piece, &"cube", "snapshot reports the held piece")


func test_a_held_cube_follows_the_arm_and_drops_when_released() -> void:
	_pose(_grasp_pose(_above_pick()))
	simulation.trigger_tool_action(&"close")
	run_for(simulation, 0.5)
	_pose(_grasp_pose(_above_pick() + Vector3(0.0, 0.1, 0.0)))
	run_for(simulation, 0.02)
	assert_vec3(_cube().position, simulation.robot.get_grip_point(), "cube travels with the grip point", 0.002)
	assert_true(_cube().position.y > 0.1, "cube was lifted")

	simulation.trigger_tool_action(&"open")
	run_for(simulation, 1.0)
	assert_true(simulation.workspace.get_held() == null, "open gripper lets go")
	assert_almost_eq(_cube().position.y, _cube().rest_height(), "cube fell to the floor", 0.0005)


func test_closing_away_from_the_cube_picks_nothing() -> void:
	_pose(_grasp_pose(_above_pick() + Vector3(0.0, 0.1, 0.0)))
	simulation.trigger_tool_action(&"close")
	run_for(simulation, 0.6)
	assert_true(simulation.workspace.get_held() == null, "the cube is too far away")


func test_suction_cup_picks_up_and_releases() -> void:
	simulation.select_tool(1)
	_pose(_grasp_pose(_above_pick()))
	simulation.trigger_tool_action(&"on")
	run_for(simulation, 0.8)
	assert_true(simulation.workspace.get_held() == _cube(), "vacuum holds the cube")
	simulation.trigger_tool_action(&"off")
	run_for(simulation, 1.0)
	assert_true(simulation.workspace.get_held() == null, "vacuum off releases it")


func test_grip_and_release_work_with_every_tool() -> void:
	var gripper := simulation.robot.tools[0]
	gripper.trigger(&"grip")
	assert_eq(gripper.get_state_id(), &"closing", "gripper: grip closes")
	gripper.trigger(&"release")
	assert_eq(gripper.get_state_id(), &"opening", "gripper: release opens")
	var suction := simulation.robot.tools[1]
	suction.trigger(&"grip")
	assert_eq(suction.get_state_id(), &"spinning_up", "suction: grip starts the vacuum")
	suction.trigger(&"release")
	assert_eq(suction.get_state_id(), &"spinning_down", "suction: release stops it")


func test_a_closed_gripper_is_drawn_no_tighter_than_the_cube() -> void:
	var gripper := simulation.robot.tools[0] as GripperTool
	gripper.amount = 0.0
	var width := _cube().size
	assert_almost_eq(gripper.visual_open_amount(width), GripperTool.amount_for_width(width),
			"fingers stop at the cube")
	assert_almost_eq(gripper.visual_open_amount(0.0), 0.0, "fully closed without a piece")


func test_emergency_stop_keeps_the_piece_in_the_gripper() -> void:
	_pose(_grasp_pose(_above_pick()))
	simulation.trigger_tool_action(&"close")
	run_for(simulation, 0.5)
	simulation.emergency_stop()
	run_for(simulation, 0.5)
	assert_true(simulation.workspace.get_held() == _cube(), "a frozen arm keeps holding")


func test_pickup_events_are_relayed() -> void:
	var events := EventCollector.new()
	simulation.attach(events)
	_pose(_grasp_pose(_above_pick()))
	simulation.trigger_tool_action(&"close")
	run_for(simulation, 0.5)
	simulation.trigger_tool_action(&"open")
	run_for(simulation, 0.5)
	assert_eq(events.count(&"piece_grabbed"), 1, "one grab relayed")
	assert_eq(events.count(&"piece_released"), 1, "one release relayed")


func test_reset_workpieces_brings_the_cube_home() -> void:
	_cube().position = Vector3(0.1, 0.5, 0.1)
	simulation.reset_workpieces()
	assert_vec3(_cube().position, _cube().home_position, "back on the pick spot")


# --- planner ---------------------------------------------------------------

func test_planner_builds_a_program_every_command_accepts() -> void:
	for tool_index in simulation.robot.tools.size():
		simulation.select_tool(tool_index)
		var program := simulation.demo_program(&"pick_and_place")
		assert_true(program.size() > 10, "program planned")
		assert_eq(simulation.enqueue_program(program), 0, "no command rejected")
		simulation.clear_queue()


func test_planner_gives_up_when_the_piece_is_out_of_reach() -> void:
	_cube().position = Vector3(3.0, _cube().rest_height(), 3.0)
	assert_true(simulation.demo_program(&"pick_and_place").is_empty(), "nothing to plan")


func test_demo_list_offers_the_planned_program() -> void:
	var ids := simulation.demo_program_ids()
	assert_true(ids.has(&"pick_and_place"), "planned demo listed")
	assert_true(ids.has(&"square"), "static demo listed")
	assert_eq(simulation.demo_program(&"square").size(), Programs.square_program().size(), "static demo unchanged")


# --- the automatic cycle ----------------------------------------------------

## Runs the automatic strategy until `done` is true or `limit` seconds passed.
## Returns the simulated seconds, or -1 when the limit was hit.
func _run_cycle_until(done: Callable, limit: float) -> float:
	var steps := int(limit / Simulation.FIXED_DT)
	for i in steps:
		simulation.tick(Simulation.FIXED_DT)
		if done.call():
			return simulation.time
	return -1.0


func _cube_is_at(spot_id: StringName) -> bool:
	var spot := _spot(spot_id)
	var cube := _cube()
	return not cube.held and absf(cube.position.x - spot.x) < 0.01 \
			and absf(cube.position.z - spot.z) < 0.01 \
			and absf(cube.position.y - cube.rest_height()) < 0.001


func test_automatic_cycle_carries_the_cube_to_the_place_spot_and_back() -> void:
	simulation.set_strategy(&"auto_cycle")
	var there := _run_cycle_until(func() -> bool: return _cube_is_at(&"place"), 40.0)
	assert_true(there > 0.0, "the cube reached the place spot")
	var back := _run_cycle_until(func() -> bool: return _cube_is_at(&"pick"), 60.0)
	assert_true(back > 0.0, "the next pass brought it back to the pick spot")


func test_automatic_cycle_really_lifts_the_cube() -> void:
	simulation.set_strategy(&"auto_cycle")
	var highest := 0.0
	for i in int(30.0 / Simulation.FIXED_DT):
		simulation.tick(Simulation.FIXED_DT)
		highest = maxf(highest, _cube().position.y)
	assert_true(highest > 0.08, "cube was carried through the air (max %.3f m)" % highest)


func test_automatic_cycle_works_with_the_suction_cup() -> void:
	simulation.select_tool(1)
	simulation.set_strategy(&"auto_cycle")
	var there := _run_cycle_until(func() -> bool: return _cube_is_at(&"place"), 40.0)
	assert_true(there > 0.0, "the suction cup carried the cube too")


func test_automatic_cycle_picks_the_cube_up_where_it_was_moved_to() -> void:
	var elsewhere := (_spot(&"pick") + _spot(&"place")) * 0.5 + Vector3(-0.05, 0.0, 0.0)
	_cube().position = Vector3(elsewhere.x, _cube().rest_height(), elsewhere.z)
	simulation.set_strategy(&"auto_cycle")
	assert_true(simulation.queue.size() > 0, "a program was planned for that position")
	var delivered := _run_cycle_until(func() -> bool: return _cube_is_at(&"pick") or _cube_is_at(&"place"), 40.0)
	assert_true(delivered > 0.0, "the cube ended up on a marked spot")


func test_automatic_cycle_recovers_when_the_cube_is_out_of_reach() -> void:
	_cube().position = Vector3(3.0, _cube().rest_height(), 3.0)
	simulation.set_strategy(&"auto_cycle")
	assert_vec3(_cube().position.snapped(Vector3(0.001, 0.001, 0.001)),
			_cube().home_position.snapped(Vector3(0.001, 0.001, 0.001)), "cube was put back on its spot")
	assert_true(simulation.queue.is_running(), "and the cycle started")


func test_pause_stops_the_automatic_cycle_mid_carry() -> void:
	simulation.set_strategy(&"auto_cycle")
	run_for(simulation, 6.0)
	simulation.pause_queue()
	var frozen_at := simulation.queue.get_index()
	run_for(simulation, 2.0)
	assert_eq(simulation.queue.get_index(), frozen_at, "program did not advance while paused")
