## Executes the recorded command queue step by step.
class_name QueueStrategy
extends ControlStrategy


func _init() -> void:
	display_name = "Command queue"
	description = "Runs the queued commands in order."


func type_id() -> StringName:
	return &"queue"


func on_enter() -> void:
	if simulation == null:
		return
	if not simulation.queue.is_empty() and not simulation.queue.is_running():
		simulation.queue.start()


func update(delta: float) -> void:
	if simulation == null:
		return
	if not simulation.queue.is_empty() and not simulation.queue.is_running():
		simulation.queue.start()
	simulation.queue.tick(delta, simulation.robot)
