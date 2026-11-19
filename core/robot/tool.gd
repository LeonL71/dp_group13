## Base class for every end effector (grip type).
##
## Tools own a StateMachine, so adding a new grip type means: subclass Tool,
## describe its states, list its GUI actions and drop the file into
## `core/robot/tools/`. Neither the GUI nor the controller changes.
class_name Tool
extends RefCounted

var id: StringName = &"tool"
var display_name: String = "Tool"
var robot: RobotModel = null
var state_machine: StateMachine = null


## Registry id, used by robot definitions ("tool": "gripper").
func type_id() -> StringName:
	return &"tool"


func configure(owner_robot: RobotModel, config: Dictionary = {}) -> void:
	robot = owner_robot
	id = StringName(config.get("id", type_id()))
	display_name = String(config.get("name", display_name))


## Buttons the GUI should show for this tool: [{id, label}]
func get_actions() -> Array[Dictionary]:
	return []


## Executes one of `get_actions()`.
func trigger(_action: StringName) -> bool:
	return false


func update(_delta: float) -> void:
	if state_machine != null:
		state_machine.update(_delta)


func is_busy() -> bool:
	return false


func get_status() -> String:
	return "ready"


## 0..1 value used by the 3D view to animate the tool (finger opening etc.).
func get_open_amount() -> float:
	return 0.0


func get_state_id() -> StringName:
	return state_machine.get_current_id() if state_machine != null else &""


func has_action(action: StringName) -> bool:
	for entry in get_actions():
		if StringName(entry.get("id", "")) == action:
			return true
	return false
