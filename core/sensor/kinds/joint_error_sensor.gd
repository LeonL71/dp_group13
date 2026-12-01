## Tracking error of the joints: how far each joint still has to travel to its target.
##
## Like `joint_position` it can be limited to one joint with the `joint` config key.
class_name JointErrorSensor
extends Sensor

var joint_filter: StringName = &""


func type_id() -> StringName:
	return &"joint_error"


func accepts_joint_filter() -> bool:
	return true


func _build_channels(config: Dictionary) -> void:
	joint_filter = StringName(config.get("joint", &""))
	display_name = String(config.get("name", "Joint tracking error"))
	if robot == null:
		return
	for joint in robot.joints:
		if joint_filter != &"" and joint.id != joint_filter:
			continue
		add_channel(StringName("error." + String(joint.id)),
				"%s error (%s)" % [joint.display_name, joint.unit_label().strip_edges()])


func read() -> Dictionary:
	var sample := {}
	if robot == null:
		return sample
	for joint in robot.joints:
		var channel := StringName("error." + String(joint.id))
		if channels.has(channel):
			sample[channel] = joint.to_display(joint.target - joint.value)
	return sample


func get_expected_range(channel: StringName) -> Vector2:
	if robot != null:
		for joint in robot.joints:
			if StringName("error." + String(joint.id)) == channel:
				var span := joint.to_display(joint.max_value - joint.min_value)
				return Vector2(-span, span)
	return Vector2(-90.0, 90.0)
