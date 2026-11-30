## Kinematics, joint limits and the robot definition loader.
class_name TestRobotModel
extends TestCase

const DEFINITION := {
	"id": "test_bot",
	"name": "Test bot",
	"tool_mount": [0.0, 0.0, 0.0],
	"home": {"base": 0.0, "shoulder": 0.0, "elbow": 0.0},
	"joints": [
		{
			"id": "base",
			"name": "Base",
			"kind": "rotational",
			"axis": [0.0, 1.0, 0.0],
			"origin": [0.0, 0.0, 0.0],
			"min": -180.0,
			"max": 180.0,
			"max_speed": 90.0,
			"value": 0.0,
		},
		{
			"id": "shoulder",
			"name": "Shoulder",
			"kind": "rotational",
			"axis": [0.0, 0.0, 1.0],
			"origin": [0.0, 1.0, 0.0],
			"min": -180.0,
			"max": 180.0,
			"max_speed": 90.0,
			"value": 0.0,
		},
		{
			"id": "elbow",
			"name": "Elbow",
			"kind": "rotational",
			"axis": [0.0, 0.0, 1.0],
			"origin": [0.0, 1.0, 0.0],
			"min": -180.0,
			"max": 180.0,
			"max_speed": 90.0,
			"value": 0.0,
		},
	],
	"tools": [{"type": "gripper"}],
	"sensors": [{"type": "end_effector"}],
}


func _make_robot() -> RobotModel:
	return make_robot(DEFINITION)


func test_forward_kinematics_at_zero_pose() -> void:
	var robot := _make_robot()
	assert_vec3(robot.get_end_effector_position(), Vector3(0.0, 2.0, 0.0), "arm points straight up")


func test_base_rotation_swings_the_arm() -> void:
	var robot := _make_robot()
	robot.set_joint_target_deg(&"base", 90.0)
	robot.tick(10.0)
	assert_vec3(robot.get_end_effector_position(), Vector3(0.0, 2.0, 0.0), "rotation about Y keeps the arm vertical")


func test_shoulder_rotation_bends_the_chain() -> void:
	var robot := _make_robot()
	robot.set_joint_target_deg(&"shoulder", 90.0)
	# 90 deg/s and a 90 degree move: two ticks of one second are enough to settle.
	robot.tick(1.0)
	robot.tick(1.0)
	assert_almost_eq(robot.get_joint_value_deg(&"shoulder"), 90.0, "shoulder reached target")
	assert_vec3(robot.get_end_effector_position(), Vector3(-1.0, 1.0, 0.0), "one link folded to the left")


func test_end_effector_includes_tool_mount() -> void:
	var robot := _make_robot()
	robot.tool_mount = Vector3(0.0, 0.5, 0.0)
	assert_vec3(robot.get_end_effector_position(), Vector3(0.0, 2.5, 0.0), "tool mount extends the chain")


func test_joint_targets_are_clamped_to_limits() -> void:
	var robot := _make_robot()
	robot.set_joint_target_deg(&"base", 400.0)
	assert_almost_eq(robot.get_joint(&"base").target, PI, "target clamped to max")
	robot.set_joint_target_deg(&"base", -400.0)
	assert_almost_eq(robot.get_joint(&"base").target, -PI, "target clamped to min")


func test_unknown_joint_is_reported() -> void:
	var robot := _make_robot()
	assert_false(robot.set_joint_target(&"nope", 0.0), "unknown joint rejected")


func test_home_pose_restores_targets() -> void:
	var robot := _make_robot()
	robot.set_joint_target_deg(&"elbow", 80.0)
	robot.go_home()
	for i in 40:
		robot.tick(0.1)
	assert_almost_eq(robot.get_joint_value_deg(&"elbow"), 0.0, "elbow back home")
	assert_eq(robot.get_state_id(), &"idle", "robot idle after homing")


func test_emergency_stop_freezes_motion() -> void:
	var robot := _make_robot()
	robot.set_joint_target_deg(&"shoulder", 90.0)
	robot.trigger_estop()
	assert_eq(robot.get_state_id(), &"fault", "estop enters fault state")
	var frozen := robot.get_joint(&"shoulder").value
	robot.tick(1.0)
	assert_almost_eq(robot.get_joint(&"shoulder").value, frozen, "fault state freezes joints")
	robot.reset_fault()
	assert_eq(robot.get_state_id(), &"idle", "reset leaves the fault state")


func test_state_machine_tracks_movement() -> void:
	var robot := _make_robot()
	robot.set_joint_target_deg(&"shoulder", 30.0)
	robot.tick(0.1)
	assert_eq(robot.get_state_id(), &"moving", "moving while a joint travels")
	for i in 60:
		robot.tick(0.1)
	assert_eq(robot.get_state_id(), &"idle", "idle once the target is reached")


func test_definition_is_loaded_from_json() -> void:
	assert_true(RobotLoader.has_robot(&"dobot_magician"), "dobot definition file found")


func test_library_builds_a_five_axis_arm() -> void:
	var robot := build_robot(&"dobot_magician")
	assert_eq(robot.joints.size(), 5, "five joints")
	assert_eq(robot.get_active_tool().type_id(), &"gripper", "gripper mounted by default")
	assert_true(robot.get_end_effector_position().length() > 0.3, "reach is plausible")


func test_snapshot_pose_is_in_degrees() -> void:
	var robot := _make_robot()
	robot.set_joint_target_deg(&"shoulder", 45.0)
	robot.tick(1.0)
	robot.tick(1.0)
	var pose := robot.snapshot_pose_deg()
	assert_almost_eq(float(pose["shoulder"]), 45.0, "snapshot reports degrees")


func test_emergency_stop_rejects_new_targets() -> void:
	var robot := _make_robot()
	robot.trigger_estop()
	assert_true(robot.is_frozen(), "fault state freezes the robot")
	assert_false(robot.set_joint_target_deg(&"base", 30.0), "targets are refused while frozen")
	assert_false(robot.nudge_joint(&"base", 0.1), "nudging is refused while frozen")
	assert_false(robot.go_home(), "homing is refused in the fault state")
	robot.reset_fault()
	assert_true(robot.set_joint_target_deg(&"base", 30.0), "targets accepted again after reset")


func test_home_goes_through_the_state_machine() -> void:
	var robot := _make_robot()
	robot.set_joint_target_deg(&"elbow", 80.0)
	assert_true(robot.go_home(), "homing accepted from idle")
	assert_true(robot.is_homing(), "homing state active")
	assert_true(robot.go_home(), "a second home request while homing is satisfied")


func test_state_text_comes_from_the_state() -> void:
	var robot := _make_robot()
	assert_eq(robot.get_state_text(), "Idle", "idle text")
	robot.trigger_estop()
	assert_eq(robot.get_state_text(), "Fault (emergency stop)", "the fault state words its own status")


func test_joint_has_no_presentation_data() -> void:
	var robot := _make_robot()
	assert_false("visual" in robot.get_joint(&"base"), "joints carry no view data")
