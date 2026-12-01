## Base class for every end effector (grip type).
##
## Tools own a StateMachine, so adding a new grip type means: subclass Tool,
## describe its states, list its GUI actions and drop the file into
## `core/robot/tools/`. Neither the GUI nor the controller changes.
##
## `get_status()` and `is_busy()` are answered by the ACTIVE STATE
## (`State.status_text()` / `State.is_transitional()`), so a tool never switches on
## state ids and a new state brings its own wording.
class_name Tool
extends RefCounted

var id: StringName = &"tool"
var display_name: String = "Tool"
var state_machine: StateMachine = null

var _robot_ref: WeakRef = null

## The robot this tool is mounted on (held weakly: the robot owns its tools).
var robot: RobotModel:
	get:
		return _robot_ref.get_ref() if _robot_ref != null else null
	set(value):
		_robot_ref = weakref(value) if value != null else null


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
func trigger(action: StringName) -> bool:
	if state_machine == null:
		return false
	return state_machine.handle_event(resolve_action(action), {})


## Translates the tool-independent actions `grip` and `release` into this tool's
## own action ids, so one recorded program works with every tool. Tools override
## it; other actions pass through unchanged.
func resolve_action(action: StringName) -> StringName:
	return action


## Distance from the tool mount to the point where it holds a piece (metres,
## along the tool axis).
func grip_offset() -> float:
	return 0.0


## True while the tool holds a piece that is `width` wide. `was_holding` lets a
## tool let go later than it took hold (hysteresis), so a piece does not flicker.
func holds(_width: float, _was_holding: bool) -> bool:
	return false


## The 0..1 value the view draws. A gripper can not close further than the piece
## it holds, so the view is told the piece's width.
func visual_open_amount(_held_width: float) -> float:
	return get_open_amount()


func update(delta: float) -> void:
	if state_machine != null:
		state_machine.update(delta)


## True while the tool is travelling between two stable states.
func is_busy() -> bool:
	return state_machine != null and state_machine.is_transitional()


func get_status() -> String:
	if state_machine == null:
		return "ready"
	var text := state_machine.get_status_text()
	return text if not text.is_empty() else "ready"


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
