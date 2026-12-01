## Reports joint angles in degrees, one channel per joint.
class_name JointPositionSensor
extends Sensor

## Empty = every joint, otherwise a single joint id.
var joint_filter: StringName = &""


func accepts_joint_filter() -> bool:
	return true


func type_id() -> StringName:
	return &"joint_position"


func _build_channels(config: Dictionary) -> void:
	joint_filter = StringName(config.get("joint", &""))
	display_name = String(config.get("name", "Joint angles"))
	if robot == null:
		return
	for joint in robot.joints:
		if joint_filter != &"" and joint.id != joint_filter:
			continue
		add_channel(StringName("angle." + String(joint.id)),
				"%s (%s)" % [joint.display_name, joint.unit_label().strip_edges()])


func read() -> Dictionary:
	var sample := {}
	if robot == null:
		return sample
	for joint in robot.joints:
		var channel := StringName("angle." + String(joint.id))
		if channels.has(channel):
			sample[channel] = joint.to_display(joint.value)
	return sample


func get_expected_range(channel: StringName) -> Vector2:
	if robot == null:
		return Vector2(-180.0, 180.0)
	for joint in robot.joints:
		if StringName("angle." + String(joint.id)) == channel:
			return Vector2(joint.to_display(joint.min_value), joint.to_display(joint.max_value))
	return Vector2(-180.0, 180.0)
