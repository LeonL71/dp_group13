## Drives every joint back to the robot's home pose.
class_name RobotHomingState
extends RobotState


func get_id() -> StringName:
	return &"homing"


func on_enter(_payload: Dictionary) -> void:
	robot.apply_home_targets()


func on_update(_delta: float) -> void:
	if not robot.is_moving():
		change_state(&"idle")


func on_event(event: StringName, _payload: Dictionary) -> bool:
	match event:
		&"estop":
			change_state(&"fault")
			return true
		&"home":
			# Already on the way home: the request is satisfied.
			return true
	return false
