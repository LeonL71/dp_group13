## Vacuum bleeding off.
class_name SuctionSpinningDownState
extends SuctionState


func get_id() -> StringName:
	return &"spinning_down"


func status_text() -> String:
	return "changing vacuum..."


func is_transitional() -> bool:
	return true


func on_enter(_payload: Dictionary) -> void:
	tool.vacuum = false


func on_update(_delta: float) -> void:
	if tool.vacuum_level <= 0.001:
		change_state(&"off")


func on_event(event: StringName, _payload: Dictionary) -> bool:
	if event == &"on":
		change_state(&"spinning_up")
		return true
	return false
