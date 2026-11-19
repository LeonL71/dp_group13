## Ready-made programs (arrays of command dictionaries).
##
## Kept as plain JSON-shaped data so they can be enqueued, saved and reloaded
## exactly like a program the user recorded in the GUI.
class_name Programs
extends RefCounted


static func pick_and_place_program() -> Array:
	return [
		{"type": "home"},
		{"type": "joint_move", "targets": {"base": -40.0, "shoulder": 40.0, "elbow": 60.0, "wrist": -20.0}},
		{"type": "joint_move", "targets": {"base": -40.0, "shoulder": 12.0, "elbow": 96.0, "wrist": -50.0}},
		{"type": "wait", "duration": 0.2},
		{"type": "tool", "action": "close"},
		{"type": "wait", "duration": 0.2},
		{"type": "joint_move", "targets": {"shoulder": 45.0, "elbow": 60.0}},
		{"type": "joint_move", "targets": {"base": 40.0}},
		{"type": "joint_move", "targets": {"shoulder": 12.0, "elbow": 96.0, "wrist": -50.0}},
		{"type": "wait", "duration": 0.2},
		{"type": "tool", "action": "open"},
		{"type": "wait", "duration": 0.2},
		{"type": "joint_move", "targets": {"shoulder": 45.0, "elbow": 60.0, "wrist": 0.0}},
		{"type": "home"},
	]


## A simple square "drawing" motion, handy to exercise the kinematics.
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
	return [&"pick_and_place", &"square"]


static func get_program(program_id: StringName) -> Array:
	match program_id:
		&"square":
			return square_program()
		_:
			return pick_and_place_program()
