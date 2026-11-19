## Reports the tool tip position and reach in millimetres.
class_name EndEffectorSensor
extends Sensor


func type_id() -> StringName:
	return &"end_effector"


func _build_channels(_config: Dictionary) -> void:
	display_name = "Tool position"
	add_channel(&"ee.x", "x (mm)")
	add_channel(&"ee.y", "y (mm)")
	add_channel(&"ee.z", "z (mm)")
	add_channel(&"ee.reach", "reach (mm)")


func read() -> Dictionary:
	if robot == null:
		return {}
	var position := robot.get_end_effector_position() * 1000.0
	return {
		&"ee.x": position.x,
		&"ee.y": position.y,
		&"ee.z": position.z,
		&"ee.reach": position.length(),
	}


func get_expected_range(channel: StringName) -> Vector2:
	match channel:
		&"ee.x", &"ee.z":
			return Vector2(-400.0, 400.0)
		_:
			return Vector2(0.0, 800.0)
