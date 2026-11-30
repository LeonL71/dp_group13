## Demonstration strategy: plays a pick-and-place program in a loop.
##
## This is the only strategy that restarts the queue by itself - looping is its
## whole purpose. It still respects a paused queue, so Pause and E-Stop work.
class_name AutoCycleStrategy
extends ProgramStrategy

var repetitions := 0


func _init() -> void:
	display_name = "Automatic cycle"
	description = "Loops a generated pick-and-place program."


func type_id() -> StringName:
	return &"auto_cycle"


func on_enter() -> void:
	repetitions = 0
	super.on_enter()


func _on_entered() -> void:
	if context.queue.is_empty():
		_load_program()


func _prepare_queue() -> void:
	var queue := context.queue
	var status := queue.get_status()
	if status != CommandQueue.Status.IDLE and status != CommandQueue.Status.FINISHED:
		return
	if queue.is_empty():
		_load_program()
	queue.start()
	repetitions += 1


func _load_program() -> void:
	context.queue.load_from_dict_array(Programs.pick_and_place_program(), context.robot)
