## Two-finger parallel gripper, modelled after the Dobot Magician gripper kit.
class_name GripperTool
extends Tool

## 0 = closed, 1 = fully open.
var amount := 1.0
var target_amount := 1.0
## Finger travel speed in amount-units per second.
var speed := 3.0


func type_id() -> StringName:
	return &"gripper"


func configure(owner_robot: RobotModel, config: Dictionary = {}) -> void:
	super.configure(owner_robot, config)
	speed = float(config.get("speed", speed))
	state_machine = StateMachine.new(self)
	state_machine.add_state(GripperOpenState.new(self))
	state_machine.add_state(GripperClosedState.new(self))
	state_machine.add_state(GripperOpeningState.new(self))
	state_machine.add_state(GripperClosingState.new(self))
	state_machine.start(&"open")
	amount = 1.0
	target_amount = 1.0


func get_actions() -> Array[Dictionary]:
	return [
		{"id": &"toggle", "label": "Toggle gripper"},
		{"id": &"open", "label": "Open"},
		{"id": &"close", "label": "Close"},
	]


func trigger(action: StringName) -> bool:
	if state_machine == null:
		return false
	return state_machine.handle_event(action, {})


func update(delta: float) -> void:
	amount = move_toward(amount, target_amount, speed * delta)
	super.update(delta)


func is_busy() -> bool:
	var current_id := get_state_id()
	return current_id == &"opening" or current_id == &"closing"


func get_status() -> String:
	match get_state_id():
		&"open":
			return "gripper open"
		&"closed":
			return "gripper closed"
		&"opening":
			return "opening..."
		&"closing":
			return "closing..."
		_:
			return "gripper"


func get_open_amount() -> float:
	return amount
