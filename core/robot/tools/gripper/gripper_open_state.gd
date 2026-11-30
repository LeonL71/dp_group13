## Fingers fully open. Can start closing.
class_name GripperOpenState
extends GripperState


func get_id() -> StringName:
	return &"open"


func status_text() -> String:
	return "gripper open"


func on_enter(_payload: Dictionary) -> void:
	gripper.amount = 1.0
	gripper.target_amount = 1.0


func on_event(event: StringName, _payload: Dictionary) -> bool:
	if event == &"close" or event == &"toggle":
		change_state(&"closing")
		return true
	return false
