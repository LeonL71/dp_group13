## Executes the recorded command queue step by step, once.
##
## A finished program stays finished (press Run to replay it) and a paused queue
## stays paused. Commands that are queued while this mode is active and the queue
## is idle start immediately.
class_name QueueStrategy
extends ProgramStrategy


func _init() -> void:
	display_name = "Command queue"
	description = "Runs the queued commands in order."


func type_id() -> StringName:
	return &"queue"


func _on_entered() -> void:
	var queue := context.queue
	if queue.get_status() != CommandQueue.Status.RUNNING and not queue.is_empty():
		queue.start()


func _prepare_queue() -> void:
	var queue := context.queue
	if queue.get_status() == CommandQueue.Status.IDLE and not queue.is_empty():
		queue.start()
