## The operator sets joint targets through the GUI sliders or the keyboard.
class_name ManualStrategy
extends ControlStrategy


func _init() -> void:
	display_name = "Manual control"
	description = "Sliders and keyboard drive the joints directly."


func type_id() -> StringName:
	return &"manual"


func allows_manual_input() -> bool:
	return true


func on_enter() -> void:
	if context == null:
		return
	# Manual control should not be fought over by a running program. The queue
	# keeps its position and can be resumed later.
	context.queue.pause()
