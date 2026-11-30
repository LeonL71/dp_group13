## Transitional state: fingers are travelling towards open.
class_name GripperOpeningState
extends GripperState


func get_id() -> StringName:
	return &"opening"


func status_text() -> String:
	return "opening..."


func is_transitional() -> bool:
	return true


func on_enter(_payload: Dictionary) -> void:
	gripper.target_amount = 1.0


func on_update(_delta: float) -> void:
	if gripper.amount >= 0.999:
		change_state(&"open")


func on_event(event: StringName, _payload: Dictionary) -> bool:
	if event == &"close":
		change_state(&"closing")
		return true
	return false
