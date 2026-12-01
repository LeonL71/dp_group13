## Ready-made programs (arrays of command dictionaries).
##
## Kept as plain JSON-shaped data so they can be enqueued, saved and reloaded
## exactly like a program the user recorded in the GUI.
class_name Programs
extends RefCounted


static func square_program() -> Array:
	return [
		{"type": "joint_move", "targets": {"base": -30.0, "shoulder": 35.0, "elbow": 70.0, "wrist": -30.0}},
		{"type": "joint_move", "targets": {"base": -30.0, "shoulder": 55.0, "elbow": 45.0, "wrist": -30.0}},
		{"type": "joint_move", "targets": {"base": 30.0, "shoulder": 55.0, "elbow": 45.0, "wrist": -30.0}},
		{"type": "joint_move", "targets": {"base": 30.0, "shoulder": 35.0, "elbow": 70.0, "wrist": -30.0}},
		{"type": "joint_move", "targets": {"base": -30.0, "shoulder": 35.0, "elbow": 70.0, "wrist": -30.0}},
		{"type": "home"},
	]


static func demo_program_ids() -> Array[StringName]:
	return [&"square"]


static func get_program(program_id: StringName) -> Array:
	if program_id == &"square":
		return square_program()
	return []
