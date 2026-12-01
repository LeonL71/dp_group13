## Suction cup end effector.
##
## Shows how a second grip type is added without touching the GUI, the command
## queue or the existing gripper: subclass Tool, give it its own states and list
## its actions.
class_name SuctionTool
extends Tool

var vacuum := false
var vacuum_level := 0.0
var ramp_speed := 2.5

## The cup ends 0.08 m from the mount; the held piece's centre is 15 mm beyond.
const GRIP_OFFSET := 0.095
const GRAB_LEVEL := 0.9
const RELEASE_LEVEL := 0.3


func type_id() -> StringName:
	return &"suction"


func configure(owner_robot: RobotModel, config: Dictionary = {}) -> void:
	super.configure(owner_robot, config)
	ramp_speed = float(config.get("speed", ramp_speed))
	state_machine = StateMachine.new(self)
	state_machine.add_state(SuctionOffState.new(self))
	state_machine.add_state(SuctionSpinningUpState.new(self))
	state_machine.add_state(SuctionOnState.new(self))
	state_machine.add_state(SuctionSpinningDownState.new(self))
	state_machine.start(&"off")
	vacuum = false
	vacuum_level = 0.0


func get_actions() -> Array[Dictionary]:
	return [
		{"id": &"toggle", "label": "Toggle vacuum"},
		{"id": &"on", "label": "Vacuum on"},
		{"id": &"off", "label": "Vacuum off"},
	]


func update(delta: float) -> void:
	var target_level := 1.0 if vacuum else 0.0
	vacuum_level = move_toward(vacuum_level, target_level, ramp_speed * delta)
	super.update(delta)


func get_open_amount() -> float:
	return vacuum_level


func grip_offset() -> float:
	return GRIP_OFFSET


func resolve_action(action: StringName) -> StringName:
	match action:
		&"grip":
			return &"on"
		&"release":
			return &"off"
	return action


func holds(_width: float, was_holding: bool) -> bool:
	return vacuum_level >= (RELEASE_LEVEL if was_holding else GRAB_LEVEL)
