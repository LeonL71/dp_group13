## Transitional state: fingers are travelling towards closed.
class_name GripperClosingState
extends GripperState


func get_id() -> StringName:
	return &"closing"


func status_text() -> String:
	return "closing..."


func is_transitional() -> bool:
	return true


func on_enter(_payload: Dictionary) -> void:
	gripper.target_amount = 0.0


func on_update(_delta: float) -> void:
	if gripper.amount <= 0.001:
		change_state(&"closed")


func on_event(event: StringName, _payload: Dictionary) -> bool:
	if event == &"open":
		change_state(&"opening")
		return true
	return false
