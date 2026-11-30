## Shared skeleton of the strategies that execute the command queue.
##
## Template Method: `update()` and `on_enter()` fix the order of the steps, the
## subclasses fill in the two hooks (`_on_entered`, `_prepare_queue`). Neither hook
## may restart a PAUSED queue - pausing (the Pause button or an emergency stop)
## must stick until somebody explicitly resumes.
class_name ProgramStrategy
extends ControlStrategy


## Entering an execution mode resumes a paused queue, otherwise lets the
## subclass decide how to start.
func on_enter() -> void:
	if context == null:
		return
	if context.queue.get_status() == CommandQueue.Status.PAUSED:
		context.queue.resume()
	else:
		_on_entered()


func update(delta: float) -> void:
	if context == null:
		return
	_prepare_queue()
	context.queue.tick(delta, context.robot)


## Hook: called when the strategy becomes active and the queue is not paused.
func _on_entered() -> void:
	pass


## Hook: called every tick before the queue is ticked.
func _prepare_queue() -> void:
	pass
