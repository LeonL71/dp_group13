## Emergency stop: no further joint motion until the fault is reset.
class_name RobotFaultState
extends RobotState


func get_id() -> StringName:
	return &"fault"


func on_enter(_payload: Dictionary) -> void:
	robot.hold_position()


func on_event(event: StringName, _payload: Dictionary) -> bool:
	if event == &"reset":
		change_state(&"idle")
		return true
	return false
