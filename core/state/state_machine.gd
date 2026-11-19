## State pattern: owns a set of states and the currently active one.
##
## Emits `state_changed` through the Observer pattern so the HUD, sensors and
## tools can react without polling.
class_name StateMachine
extends Observable

var _states: Dictionary = {}
var current: State = null
## Object the states act on (a RobotModel, a Tool, ...).
var context: Object = null


func _init(owner_context: Object = null) -> void:
	context = owner_context


func add_state(state: State) -> void:
	state.machine = self
	_states[state.get_id()] = state


func has_state(state_id: StringName) -> bool:
	return _states.has(state_id)


func get_state_ids() -> Array:
	return _states.keys()


func get_current_id() -> StringName:
	return current.get_id() if current != null else &""


func transition_to(state_id: StringName, payload: Dictionary = {}) -> bool:
	if not _states.has(state_id):
		push_warning("StateMachine: unknown state '%s'" % state_id)
		return false
	if current != null and current.get_id() == state_id:
		return false

	var previous_id := get_current_id()
	if current != null:
		current.on_exit()
	current = _states[state_id]
	current.on_enter(payload)
	notify(&"state_changed", {"from": previous_id, "to": state_id, "payload": payload})
	return true


## Starts the machine in `initial_state_id` without notifying listeners.
func start(initial_state_id: StringName) -> void:
	if not _states.has(initial_state_id):
		push_warning("StateMachine: cannot start in unknown state '%s'" % initial_state_id)
		return
	current = _states[initial_state_id]
	current.on_enter({})


func update(delta: float) -> void:
	if current != null:
		current.on_update(delta)


func handle_event(event: StringName, payload: Dictionary = {}) -> bool:
	return current != null and current.on_event(event, payload)
