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


func trigger(action: StringName) -> bool:
	if state_machine == null:
		return false
	return state_machine.handle_event(action, {})


func update(delta: float) -> void:
	var target_level := 1.0 if vacuum else 0.0
	vacuum_level = move_toward(vacuum_level, target_level, ramp_speed * delta)
	super.update(delta)


func is_busy() -> bool:
	var current_id := get_state_id()
	return current_id == &"spinning_up" or current_id == &"spinning_down"


func get_status() -> String:
	match get_state_id():
		&"on":
			return "vacuum on"
		&"off":
			return "vacuum off"
		_:
			return "changing vacuum..."


func get_open_amount() -> float:
	return vacuum_level
