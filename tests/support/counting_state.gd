## Instrumented state used by the State pattern tests.
class_name CountingState
extends State

var id: StringName = &"counting"
var enters := 0
var exits := 0
var updates := 0
var events: Array[StringName] = []


func _init(state_id: StringName = &"counting") -> void:
	id = state_id


func get_id() -> StringName:
	return id


func on_enter(_payload: Dictionary) -> void:
	enters += 1


func on_exit() -> void:
	exits += 1


func on_update(_delta: float) -> void:
	updates += 1


func on_event(event: StringName, _payload: Dictionary) -> bool:
	events.append(event)
	return false
