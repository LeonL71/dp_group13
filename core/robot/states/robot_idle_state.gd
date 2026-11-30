## Arm is at rest, all joints at their targets.
##
## `idle` and `moving` mirror what the joints are doing (they let the GUI and the
## commands ask "is the arm travelling?"); the states with behaviour of their own
## are `homing` and `fault`.
class_name RobotIdleState
extends RobotState


func get_id() -> StringName:
	return &"idle"


func on_update(_delta: float) -> void:
	if robot.is_moving():
		change_state(&"moving")


func on_event(event: StringName, _payload: Dictionary) -> bool:
	match event:
		&"estop":
			change_state(&"fault")
			return true
		&"home":
			change_state(&"homing")
			return true
	return false
