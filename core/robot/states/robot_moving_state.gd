## At least one joint is travelling towards its target.
class_name RobotMovingState
extends RobotState


func get_id() -> StringName:
	return &"moving"


func on_update(_delta: float) -> void:
	if not robot.is_moving():
		change_state(&"idle")


func on_event(event: StringName, _payload: Dictionary) -> bool:
	match event:
		&"estop":
			change_state(&"fault")
			return true
		&"home":
			change_state(&"homing")
			return true
	return false
