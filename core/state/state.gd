## State pattern: one behavioural mode of an object.
##
## Concrete states are plain RefCounted classes without any engine dependency.
## They receive the owning StateMachine so they can trigger transitions, and read
## the machine's `context` object to act on the model.
class_name State
extends RefCounted

var machine: StateMachine


func get_id() -> StringName:
	return &"state"


## Called when the state becomes the active state.
func on_enter(_payload: Dictionary) -> void:
	pass


## Called when another state takes over.
func on_exit() -> void:
	pass


## Called once per simulation tick while the state is active.
func on_update(_delta: float) -> void:
	pass


## Optional one-shot event handling. Return true when the state consumed it.
func on_event(_event: StringName, _payload: Dictionary) -> bool:
	return false


## Helper for states that transition from inside on_update/on_event.
func change_state(next_id: StringName) -> void:
	if machine != null:
		machine.transition_to(next_id)
