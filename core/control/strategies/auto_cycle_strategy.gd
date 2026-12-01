## Demonstration strategy: carries the workpiece back and forth between the two
## marked spots, over and over.
##
## It is the only strategy that restarts the queue by itself - looping is its
## whole purpose. Every pass the program is planned again from where the piece
## lies now (`PickAndPlacePlanner`), so a pass from the pick spot to the place spot
## is followed by one that brings the piece back, and a piece that was moved by
## hand is simply picked up where it is. It still respects a paused queue, so
## Pause and E-Stop work.
class_name AutoCycleStrategy
extends ProgramStrategy

var repetitions := 0

var _warned := false


func _init() -> void:
	display_name = "Automatic cycle"
	description = "Picks up the workpiece and carries it between the two spots, again and again."


func type_id() -> StringName:
	return &"auto_cycle"


func on_enter() -> void:
	repetitions = 0
	_warned = false
	super.on_enter()


func _on_entered() -> void:
	_prepare_queue()


func _prepare_queue() -> void:
	var queue := context.queue
	var status := queue.get_status()
	if status != CommandQueue.Status.IDLE and status != CommandQueue.Status.FINISHED:
		return
	var program := _plan()
	if program.is_empty():
		if not _warned:
			push_warning("AutoCycleStrategy: no reachable pick-and-place program for this robot")
			_warned = true
		return
	_warned = false
	queue.load_from_dict_array(program, context.robot)
	queue.start()
	repetitions += 1


## Plans from the current piece position; if the piece lies out of reach it is put
## back on its starting spot first.
func _plan() -> Array:
	var tool := context.robot.get_active_tool()
	if tool == null or context.workspace == null:
		return []
	var program := PickAndPlacePlanner.plan(context.robot, context.workspace, tool.grip_offset())
	if program.is_empty():
		context.workspace.reset_workpieces()
		program = PickAndPlacePlanner.plan(context.robot, context.workspace, tool.grip_offset())
	return program
