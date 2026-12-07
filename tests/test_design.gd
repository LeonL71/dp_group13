## Adding joints, sensors and grips to a running simulation.
class_name TestDesign
extends TestCase

var simulation: Simulation


func before_each() -> void:
	simulation = make_simulation()


func _joint_ids() -> Array[StringName]:
	return simulation.robot.get_joint_ids()


# --- joints -----------------------------------------------------------------

func test_a_joint_can_be_inserted_anywhere_in_the_chain() -> void:
	var error := simulation.add_joint({"name": "Wrist roll", "axis": [0.0, 1.0, 0.0]}, 3)
	assert_eq(error, "", "no error")
	assert_eq(simulation.robot.joints.size(), 6, "six joints now")
	assert_eq(_joint_ids().find(&"wrist_roll"), 3, "inserted at position 3")
	assert_eq(_joint_ids()[2], &"elbow", "the joints before it are unchanged")
	assert_eq(_joint_ids()[4], &"wrist", "the joints after it moved up")
	assert_eq(simulation.spec.joints.size(), 6, "the spec describes the new joint")
	assert_eq(simulation.snapshot().joint_values.size(), 6, "so does the snapshot")


func test_a_joint_can_be_added_at_both_ends() -> void:
	assert_eq(simulation.add_joint({"name": "Turntable", "axis": [0.0, 1.0, 0.0]}, 0), "", "at the base")
	assert_eq(_joint_ids()[0], &"turntable", "first in the chain")
	assert_eq(simulation.add_joint({"name": "Last"}, 99), "", "an index past the end is clamped")
	assert_eq(_joint_ids().back(), &"last", "last in the chain")


func test_the_new_joint_is_homed_and_can_be_driven() -> void:
	simulation.add_joint({"name": "Wrist roll", "axis": [0.0, 1.0, 0.0], "min": -90, "max": 90}, 4)
	assert_true(simulation.set_manual_joint_display(&"wrist_roll", 40.0), "slider value accepted")
	run_for(simulation, 2.0)
	assert_almost_eq(simulation.robot.get_joint_value_deg(&"wrist_roll"), 40.0, "moved to the target", 0.1)
	simulation.home()
	run_for(simulation, 3.0)
	assert_almost_eq(simulation.robot.get_joint_value_deg(&"wrist_roll"), 0.0, "home pose includes it", 0.1)


func test_a_redesign_keeps_pose_queue_pieces_and_tool() -> void:
	simulation.set_manual_joint(&"base", deg_to_rad(30.0))
	run_for(simulation, 1.0)
	var base_before := simulation.robot.get_joint_value_deg(&"base")
	simulation.enqueue_program(Programs.square_program())
	var queued := simulation.queue.size()
	simulation.select_tool(1)
	simulation.workspace.pieces[0].position = Vector3(-0.1, 0.015, 0.1)
	simulation.set_strategy(&"queue")
	var time_before := simulation.time

	simulation.add_joint({"name": "Extra"}, 2)

	assert_almost_eq(simulation.robot.get_joint_value_deg(&"base"), base_before, "pose kept", 0.01)
	assert_eq(simulation.queue.size(), queued, "queued commands kept")
	assert_false(simulation.queue.is_running(), "but the queue is stopped")
	assert_eq(simulation.robot.active_tool_index, 1, "active grip kept")
	assert_vec3(simulation.workspace.pieces[0].position, Vector3(-0.1, 0.015, 0.1), "cube kept")
	assert_eq(simulation.get_strategy_id(), &"manual", "back in manual mode")
	assert_almost_eq(simulation.time, time_before, "clock kept", 0.0001)


func test_design_changed_is_announced_once() -> void:
	var events := EventCollector.new()
	simulation.attach(events)
	simulation.add_joint({"name": "Extra"}, 1)
	assert_eq(events.count(&"design_changed"), 1, "one event")
	simulation.add_joint({"name": "Extra"}, 1)
	assert_eq(events.count(&"design_changed"), 1, "a refused change announces nothing")


func test_bad_joints_are_refused_and_change_nothing() -> void:
	var before := simulation.get_definition()
	var bad := [
		{},
		{"name": "Base"},
		{"name": "Ok", "id": "Bad Id"},
		{"name": "Ok", "kind": "screw"},
		{"name": "Ok", "axis": [0.0, 0.0, 0.0]},
		{"name": "Ok", "axis": [1.0, 0.0]},
		{"name": "Ok", "min": 10, "max": 10},
		{"name": "Ok", "min": -400, "max": 10},
		{"name": "Ok", "max_speed": 0},
		{"name": "Ok", "max_speed": "fast"},
		{"name": "Ok", "origin": [0.0, 9.0, 0.0]},
	]
	for config in bad:
		var error := simulation.add_joint(config, 1)
		assert_false(error.is_empty(), "refused: %s" % str(config))
	assert_eq(simulation.get_definition(), before, "the definition is untouched")
	assert_eq(simulation.robot.joints.size(), 5, "so is the robot")


func test_the_joint_limit_is_enforced() -> void:
	var added := 0
	for i in 20:
		if simulation.add_joint({"name": "Joint %d" % i}, 1).is_empty():
			added += 1
	assert_eq(simulation.robot.joints.size(), RobotDesigner.MAX_JOINTS, "capped")
	assert_eq(added, RobotDesigner.MAX_JOINTS - 5, "the rest were refused")


func test_slug_makes_ids_from_names() -> void:
	assert_eq(RobotDesigner.slug("Wrist roll"), "wrist_roll", "spaces")
	assert_eq(RobotDesigner.slug("  Elbow #2 "), "elbow_2", "punctuation")
	assert_eq(RobotDesigner.slug("2nd arm"), "j_2nd_arm", "must start with a letter")
	assert_eq(RobotDesigner.slug("???"), "", "nothing usable")


# --- prismatic joints -------------------------------------------------------

func test_a_prismatic_joint_works_in_millimetres() -> void:
	simulation.add_joint({"name": "Slide", "kind": "prismatic", "axis": [0.0, 1.0, 0.0],
			"min": 0, "max": 80, "max_speed": 100}, 5)
	var joint := simulation.robot.get_joint(&"slide")
	assert_almost_eq(joint.max_value, 0.08, "80 mm are 0.08 m", 0.0001)
	assert_eq(joint.unit_label(), " mm", "unit label")
	simulation.set_manual_joint_display(&"slide", 50.0)
	run_for(simulation, 1.0)
	assert_almost_eq(simulation.robot.get_joint_value_deg(&"slide"), 50.0, "display value in mm", 0.01)
	var snap := simulation.snapshot()
	assert_eq(snap.joint_units[5], " mm", "snapshot carries the unit")
	assert_almost_eq(snap.joint_values[5], 50.0, "and the value in mm", 0.01)
	assert_eq(simulation.spec.joints[5]["unit"], " mm", "spec carries the unit")
	assert_almost_eq(float(simulation.spec.joints[5]["max"]), 80.0, "limits in mm", 0.01)


func test_a_prismatic_joint_moves_the_tool() -> void:
	var before := simulation.robot.get_end_effector_position()
	simulation.add_joint({"name": "Slide", "kind": "prismatic", "axis": [0.0, 1.0, 0.0],
			"min": 0, "max": 100}, 5)
	simulation.set_manual_joint_display(&"slide", 100.0)
	run_for(simulation, 2.0)
	var moved := simulation.robot.get_end_effector_position() - before
	assert_almost_eq(moved.length(), 0.1, "slid 10 cm along its axis", 0.002)


func test_commands_use_the_joints_own_unit() -> void:
	simulation.add_joint({"name": "Slide", "kind": "prismatic", "axis": [0.0, 1.0, 0.0],
			"min": 0, "max": 100}, 5)
	assert_true(simulation.enqueue_dict({"type": "joint_move", "targets": {"slide": 60.0, "base": 20.0}}), "accepted")
	var line := simulation.get_queue_lines()[0]
	assert_true(line.contains("slide 60 mm"), "prismatic target shown in mm: %s" % line)
	assert_true(line.contains("base 20°"), "rotational target shown in degrees: %s" % line)
	simulation.set_strategy(&"queue")
	simulation.start_queue()
	run_for(simulation, 3.0)
	assert_almost_eq(simulation.robot.get_joint_value_deg(&"slide"), 60.0, "executed in mm", 0.05)
	assert_almost_eq(simulation.robot.get_joint_value_deg(&"base"), 20.0, "and in degrees", 0.05)
	assert_eq(simulation.export_program()[0]["targets"]["slide"], 60.0, "saved with the same numbers")


# --- sensors ----------------------------------------------------------------

func test_a_sensor_can_be_added_and_feeds_the_telemetry() -> void:
	assert_eq(simulation.add_sensor({"type": "joint_error", "joint": "shoulder"}), "", "added")
	assert_eq(simulation.sensors.size(), 4, "four sensors now")
	assert_true(simulation.telemetry.get_channel_ids().has(&"error.shoulder"), "new channel")
	assert_false(simulation.telemetry.get_channel_ids().has(&"error.base"), "only for the chosen joint")
	simulation.set_manual_joint(&"shoulder", deg_to_rad(60.0))
	run_for(simulation, 0.1)
	assert_true(absf(simulation.telemetry.get_latest(&"error.shoulder")) > 1.0, "reports the remaining travel")


func test_a_sensor_for_a_joint_added_later_sees_it() -> void:
	simulation.add_joint({"name": "Extra"}, 2)
	assert_true(simulation.telemetry.get_channel_ids().has(&"angle.extra"), "angle sensor covers the new joint")
	assert_true(simulation.telemetry.get_channel_ids().has(&"load.extra"), "so does the load sensor")


func test_the_tool_opening_sensor_reports_the_grip() -> void:
	assert_eq(simulation.add_sensor({"type": "tool_opening"}), "", "added")
	run_for(simulation, 0.05)
	assert_almost_eq(simulation.telemetry.get_latest(&"tool.open"), 100.0, "an open gripper is at 100 %", 0.5)
	simulation.trigger_tool_action(&"close")
	run_for(simulation, 0.5)
	assert_almost_eq(simulation.telemetry.get_latest(&"tool.open"), 0.0, "a closed one at 0 %", 0.5)


func test_bad_sensors_are_refused() -> void:
	assert_false(simulation.add_sensor({"type": "no_such_sensor"}).is_empty(), "unknown type")
	assert_false(simulation.add_sensor({"type": "joint_error", "joint": "nope"}).is_empty(), "unknown joint")
	assert_false(simulation.add_sensor({"type": "tool_opening", "joint": "base"}).is_empty(), "no joint filter")
	assert_eq(simulation.add_sensor({"type": "joint_error"}), "", "first one is fine")
	assert_false(simulation.add_sensor({"type": "joint_error"}).is_empty(), "the same sensor twice")


func test_overlapping_sensors_do_not_double_the_samples() -> void:
	simulation.add_sensor({"type": "joint_position", "joint": "base"})
	for i in 10:
		simulation.tick(Simulation.FIXED_DT)
	assert_eq(simulation.telemetry.get_history(&"angle.base").size(), 10, "one value per sample")


# --- grips ------------------------------------------------------------------

func test_a_grip_can_be_added_and_selected() -> void:
	assert_eq(simulation.add_tool({"type": "gripper", "name": "Fast gripper", "speed": 9.0}), "", "added")
	assert_eq(simulation.robot.tools.size(), 3, "three grips")
	assert_eq(simulation.spec.tools[2]["name"], "Fast gripper", "listed in the spec")
	assert_true(simulation.select_tool(2), "can be selected")
	assert_eq(simulation.snapshot().tool_type, &"gripper", "it is a gripper")


func test_a_new_grip_uses_its_own_speed() -> void:
	simulation.add_tool({"type": "gripper", "name": "Fast gripper", "speed": 12.0})
	var slow := simulation.robot.tools[0] as GripperTool
	var fast := simulation.robot.tools[2] as GripperTool
	slow.trigger(&"close")
	fast.trigger(&"close")
	slow.update(0.05)
	fast.update(0.05)
	assert_true(fast.amount < slow.amount - 0.2, "the fast gripper closes much sooner")


func test_a_new_grip_can_pick_up_the_cube() -> void:
	simulation.add_tool({"type": "suction", "name": "Second cup", "speed": 6.0})
	simulation.select_tool(2)
	simulation.set_strategy(&"auto_cycle")
	var spot: Vector3 = simulation.workspace.get_spot(&"place")["position"]
	var arrived := false
	for i in int(40.0 / Simulation.FIXED_DT):
		simulation.tick(Simulation.FIXED_DT)
		var cube := simulation.workspace.pieces[0]
		if not cube.held and absf(cube.position.x - spot.x) < 0.01 and absf(cube.position.z - spot.z) < 0.01:
			arrived = true
			break
	assert_true(arrived, "the added suction cup carried the cube")


func test_bad_grips_are_refused() -> void:
	assert_false(simulation.add_tool({"type": "magic"}).is_empty(), "unknown type")
	assert_false(simulation.add_tool({"type": "gripper", "speed": 0}).is_empty(), "zero speed")
	assert_false(simulation.add_tool({"type": "gripper", "speed": 500}).is_empty(), "absurd speed")
	assert_false(simulation.add_tool({"type": "gripper", "name": "gripper"}).is_empty(), "id already used")
	assert_eq(simulation.robot.tools.size(), 2, "nothing was added")


# --- kinematics and the automatic cycle with a changed arm --------------------

func test_inverse_kinematics_copes_with_an_inserted_joint() -> void:
	simulation.add_joint({"name": "Wrist spacer", "axis": [0.0, 1.0, 0.0], "origin": [0.0, 0.03, 0.0]}, 4)
	var tool := simulation.robot.get_active_tool()
	var target: Vector3 = simulation.workspace.get_spot(&"pick")["position"] + Vector3(0.0, 0.015, 0.0)
	var pose := ArmKinematics.solve_tool_down(simulation.robot, target, tool.grip_offset())
	assert_false(pose.is_empty(), "a pose is found although the arm changed")
	for joint_id in pose.keys():
		simulation.robot.get_joint(StringName(joint_id)).snap_to(deg_to_rad(float(pose[joint_id])))
	assert_vec3(simulation.robot.get_grip_point(), target, "grip point on the target", 0.002)
	assert_true(simulation.robot.get_end_effector_transform().basis.y.dot(Vector3.DOWN) > 0.99, "tool points down")


func test_the_automatic_cycle_still_works_with_an_extra_joint() -> void:
	simulation.add_joint({"name": "Wrist spacer", "axis": [0.0, 1.0, 0.0], "origin": [0.0, 0.03, 0.0]}, 4)
	simulation.add_joint({"name": "Turntable", "axis": [0.0, 1.0, 0.0]}, 0)
	simulation.set_strategy(&"auto_cycle")
	var spot: Vector3 = simulation.workspace.get_spot(&"place")["position"]
	var arrived := false
	for i in int(50.0 / Simulation.FIXED_DT):
		simulation.tick(Simulation.FIXED_DT)
		var cube := simulation.workspace.pieces[0]
		if not cube.held and absf(cube.position.x - spot.x) < 0.012 and absf(cube.position.z - spot.z) < 0.012:
			arrived = true
			break
	assert_true(arrived, "the cube still reaches the place spot")


# --- saving -----------------------------------------------------------------

func test_a_design_survives_saving_and_loading() -> void:
	var directory := "user://test_designs"
	simulation.add_joint({"name": "Wrist roll", "axis": [0.0, 1.0, 0.0]}, 4)
	simulation.add_sensor({"type": "joint_error"})
	simulation.add_tool({"type": "gripper", "name": "Fast gripper", "speed": 9.0})
	assert_eq(DesignStore.save_design(simulation.get_definition(), directory), OK, "saved")
	var loaded := DesignStore.load_design(&"dobot_magician", directory)
	assert_false(loaded.is_empty(), "loaded")

	var copy := Simulation.new()
	copy.setup(loaded, make_registries())
	assert_eq(copy.robot.joints.size(), 6, "joint survived")
	assert_eq(copy.robot.tools.size(), 3, "grip survived")
	assert_eq(copy.sensors.size(), 4, "sensor survived")
	assert_true(DesignStore.delete_design(&"dobot_magician", directory), "deleted")
	assert_true(DesignStore.load_design(&"dobot_magician", directory).is_empty(), "gone")


func test_restoring_the_original_design() -> void:
	var original := RobotLoader.load_definition(&"dobot_magician")
	simulation.add_joint({"name": "Extra"}, 2)
	simulation.apply_design(original)
	assert_eq(simulation.robot.joints.size(), 5, "back to five joints")


# --- the GUI ---------------------------------------------------------------

func test_the_control_panel_rebuilds_for_a_new_joint() -> void:
	var panel := ControlPanel.new()
	panel.setup(simulation)
	assert_eq(panel._joint_rows.size(), 5, "five sliders")
	simulation.add_joint({"name": "Extra"}, 2)
	assert_eq(panel._joint_rows.size(), 6, "six sliders after the change")
	panel.free()


func test_the_design_panel_adds_a_joint_through_the_simulation() -> void:
	var panel := DesignPanel.new()
	panel.setup(simulation)
	panel._joint_name.text = "Wrist roll"
	panel._on_add_joint()
	assert_eq(simulation.robot.joints.size(), 6, "joint added from the form")
	assert_eq(panel._joint_after.item_count, 7, "the position list grew")
	panel._on_add_joint()
	assert_true(panel._message.text.length() > 0, "an error is shown when the form is invalid")
	panel.free()

func test_a_damaged_design_is_ignored() -> void:
	var directory := "user://test_designs"
	DirAccess.make_dir_recursive_absolute(directory)
	for text in ['{"id": "x"}', '{"joints": []}', '{"joints": "x"}', '{"joints": [1]}', '{"joints": [{}], "tools": "x"}']:
		FileAccess.open(DesignStore.path_for(&"damaged", directory), FileAccess.WRITE).store_string(text)
		assert_true(DesignStore.load_design(&"damaged", directory).is_empty(), "ignored: " + text)
	DesignStore.delete_design(&"damaged", directory)


func test_a_program_without_a_command_list_is_rejected() -> void:
	var path := "user://test_damaged_program.json"
	for text in ['{"commands": "x"}', '{"commands": {}}', '{"name": "x"}']:
		FileAccess.open(path, FileAccess.WRITE).store_string(text)
		assert_true(ProgramStore.load_program(path).is_empty(), "rejected: " + text)
	DirAccess.remove_absolute(path)
