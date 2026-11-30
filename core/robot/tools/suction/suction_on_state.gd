## Vacuum on, part held.
class_name SuctionOnState
extends SuctionState


func get_id() -> StringName:
	return &"on"


func status_text() -> String:
	return "vacuum on"


func on_enter(_payload: Dictionary) -> void:
	tool.vacuum = true


func on_event(event: StringName, _payload: Dictionary) -> bool:
	if event == &"off" or event == &"toggle":
		change_state(&"spinning_down")
		return true
	return false
