## Simulated motor load: percentage of the joint range still left to travel.
##
## A stand-in for a real current sensor - it is produced by the same Sensor
## interface a hardware driver would implement later.
class_name MotorLoadSensor
extends Sensor


func type_id() -> StringName:
	return &"motor_load"


func _build_channels(_config: Dictionary) -> void:
	display_name = "Motor load"
	if robot == null:
		return
	for joint in robot.joints:
		add_channel(StringName("load." + String(joint.id)), "%s load" % joint.display_name)


func read() -> Dictionary:
	var sample := {}
	if robot == null:
		return sample
	for joint in robot.joints:
		var channel := StringName("load." + String(joint.id))
		if not channels.has(channel):
			continue
		var span := joint.max_value - joint.min_value
		if is_zero_approx(span):
			sample[channel] = 0.0
			continue
		sample[channel] = absf(joint.target - joint.value) / span * 100.0
	return sample


func get_expected_range(_channel: StringName) -> Vector2:
	return Vector2(0.0, 100.0)
