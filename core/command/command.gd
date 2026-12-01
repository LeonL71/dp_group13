## Base class for a queued robot command.
##
## Command objects are small, serialisable, self-contained units of work: the
## queue only calls `execute()` once and then `update()` every tick. New command
## types are `.gd` files in `core/command/kinds/` (see docs/extending.md).
class_name Command
extends RefCounted


## Registry id, also used as the "type" key in saved programs.
func type_id() -> StringName:
	return &"command"


## Reads the command's JSON representation.
func configure(_config: Dictionary) -> void:
	pass


## Called once when the command starts.
func execute(_robot: RobotModel) -> void:
	pass


## Called every tick while the command is active. Return true when it is done.
func update(_delta: float, _robot: RobotModel) -> bool:
	return true


## Human readable one-liner for the queue list in the GUI.
func describe() -> String:
	return String(type_id())


## JSON representation, used to save programs.
func to_dict() -> Dictionary:
	return {"type": String(type_id())}


## False when the command does not apply to the given robot (e.g. unknown joint).
## `Simulation` and `CommandQueue.load_from_dict_array` use it to reject such commands
## instead of silently queueing something that can never do anything.
## Called when the command joins a queue for `robot` (before the validity check), so
## it can look things up it only needs for display, such as a joint's unit.
func on_enqueued(_robot: RobotModel) -> void:
	pass


func is_valid_for(_robot: RobotModel) -> bool:
	return true
