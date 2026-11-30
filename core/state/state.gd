## State pattern: one behavioural mode of an object.
##
## Concrete states are plain RefCounted classes without any engine dependency.
## They receive the owning StateMachine so they can trigger transitions, and read
## the machine's `context` object to act on the model.
##
## Everything that differs between states lives HERE, not in the owner:
## transitions, the status text shown in the GUI, whether the state is a
## transitional one, and whether it freezes the machine's owner. The owner never
## switches on state ids.
class_name State
extends RefCounted

var _machine_ref: WeakRef = null

## The owning machine. Held weakly: the machine owns its states, never the other
## way round, so the pair cannot form a reference cycle.
var machine: StateMachine:
	get:
		return _machine_ref.get_ref() if _machine_ref != null else null
	set(value):
		_machine_ref = weakref(value) if value != null else null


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


## Short human readable description of this state for the GUI.
func status_text() -> String:
	return String(get_id()).capitalize()


## True for states that only exist while something travels between two stable
## states (a gripper that is closing, a vacuum that is building up).
func is_transitional() -> bool:
	return false


## True when the owner must not move while this state is active (emergency stop).
func freezes_motion() -> bool:
	return false


## Helper for states that transition from inside on_update/on_event.
func change_state(next_id: StringName) -> void:
	if machine != null:
		machine.transition_to(next_id)
