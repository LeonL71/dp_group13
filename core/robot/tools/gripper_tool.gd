## Two-finger parallel gripper, modelled after the Dobot Magician gripper kit.
class_name GripperTool
extends Tool

## 0 = closed, 1 = fully open.
var amount := 1.0
var target_amount := 1.0
## Finger travel speed in amount-units per second.
var speed := 3.0

## Fingers are 12 mm thick; their inner faces are 28 mm * amount apart from the
## centre line (ToolView draws them with the same numbers).
const FINGER_TRAVEL := 0.028
## Fingertips end 0.1025 m from the mount; the grip point sits 15 mm above that,
## i.e. at the centre of a 30 mm piece standing on the floor.
const GRIP_OFFSET := 0.0875
const GRAB_MARGIN := 0.02
const RELEASE_MARGIN := 0.15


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


func update(delta: float) -> void:
	amount = move_toward(amount, target_amount, speed * delta)
	super.update(delta)


func get_open_amount() -> float:
	return amount


func grip_offset() -> float:
	return GRIP_OFFSET


func resolve_action(action: StringName) -> StringName:
	match action:
		&"grip":
			return &"close"
		&"release":
			return &"open"
	return action


## Open amount at which the fingers touch a piece that is `width` wide.
static func amount_for_width(width: float) -> float:
	return clampf(width * 0.5 / FINGER_TRAVEL, 0.0, 1.0)


func holds(width: float, was_holding: bool) -> bool:
	var margin := RELEASE_MARGIN if was_holding else GRAB_MARGIN
	return amount <= amount_for_width(width) + margin


func visual_open_amount(held_width: float) -> float:
	if held_width <= 0.0:
		return amount
	return maxf(amount, amount_for_width(held_width))
