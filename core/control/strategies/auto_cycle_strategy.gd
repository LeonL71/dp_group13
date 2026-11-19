## Demonstration strategy: plays a pick-and-place program in a loop.
class_name AutoCycleStrategy
extends ControlStrategy

var repetitions := 0


func _init() -> void:
	display_name = "Automatic cycle"
	description = "Loops a generated pick-and-place program."


func type_id() -> StringName:
	return &"auto_cycle"


func on_enter() -> void:
	repetitions = 0
	if simulation == null:
		return
	if simulation.queue.is_empty():
		_load_program()


func update(delta: float) -> void:
	if simulation == null:
		return
	if not simulation.queue.is_running():
		if simulation.queue.is_empty():
			_load_program()
		simulation.queue.start()
		repetitions += 1
	simulation.queue.tick(delta, simulation.robot)


func _load_program() -> void:
	simulation.queue.load_from_dict_array(Programs.pick_and_place_program())
