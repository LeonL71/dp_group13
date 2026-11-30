## Vacuum off.
class_name SuctionOffState
extends SuctionState


func get_id() -> StringName:
	return &"off"


func status_text() -> String:
	return "vacuum off"


func on_enter(_payload: Dictionary) -> void:
	tool.vacuum = false


func on_event(event: StringName, _payload: Dictionary) -> bool:
	if event == &"on" or event == &"toggle":
		change_state(&"spinning_up")
		return true
	return false
