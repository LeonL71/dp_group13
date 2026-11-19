## Arm is at rest, all joints at their targets.
class_name RobotIdleState
extends RobotState


func get_id() -> StringName:
	return &"idle"


func on_update(_delta: float) -> void:
	if robot.is_moving():
		change_state(&"moving")


func on_event(event: StringName, _payload: Dictionary) -> bool:
	if event == &"estop":
		change_state(&"fault")
		return true
	return false
