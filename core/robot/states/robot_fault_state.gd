## Emergency stop: no further joint motion until the fault is reset.
##
## The freeze is implemented HERE (`freezes_motion()`), not by the robot checking
## for a state id: the model just asks its current state whether it may move.
class_name RobotFaultState
extends RobotState


func get_id() -> StringName:
	return &"fault"


func status_text() -> String:
	return "Fault (emergency stop)"


func freezes_motion() -> bool:
	return true


func on_enter(_payload: Dictionary) -> void:
	robot.hold_position()


## Everything except `reset` is ignored - including `home` and new targets.
func on_event(event: StringName, _payload: Dictionary) -> bool:
	if event == &"reset":
		change_state(&"idle")
		return true
	return false
