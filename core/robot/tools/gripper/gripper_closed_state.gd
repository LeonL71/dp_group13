## Fingers fully closed. Can start opening.
class_name GripperClosedState
extends GripperState


func get_id() -> StringName:
	return &"closed"


func status_text() -> String:
	return "gripper closed"


func on_enter(_payload: Dictionary) -> void:
	gripper.amount = 0.0
	gripper.target_amount = 0.0


func on_event(event: StringName, _payload: Dictionary) -> bool:
	if event == &"open" or event == &"toggle":
		change_state(&"opening")
		return true
	return false
