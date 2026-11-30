## Vacuum building up.
class_name SuctionSpinningUpState
extends SuctionState


func get_id() -> StringName:
	return &"spinning_up"


func status_text() -> String:
	return "changing vacuum..."


func is_transitional() -> bool:
	return true


func on_enter(_payload: Dictionary) -> void:
	tool.vacuum = true


func on_update(_delta: float) -> void:
	if tool.vacuum_level >= 0.999:
		change_state(&"on")


func on_event(event: StringName, _payload: Dictionary) -> bool:
	if event == &"off":
		change_state(&"spinning_down")
		return true
	return false
