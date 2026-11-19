## Moves one or more joints to absolute angles (authored in degrees).
class_name JointMoveCommand
extends Command

## Joint id -> target angle in radians.
var targets: Dictionary = {}


func type_id() -> StringName:
	return &"joint_move"


func configure(config: Dictionary) -> void:
	targets.clear()
	var raw_targets: Dictionary = config.get("targets", {})
	for key in raw_targets.keys():
		targets[StringName(key)] = deg_to_rad(float(raw_targets[key]))


func execute(robot: RobotModel) -> void:
	for joint_id in targets.keys():
		robot.set_joint_target(joint_id, float(targets[joint_id]))


func update(_delta: float, robot: RobotModel) -> bool:
	for joint_id in targets.keys():
		var joint := robot.get_joint(joint_id)
		if joint != null and joint.is_moving():
			return false
	return true


func is_valid_for(robot: RobotModel) -> bool:
	for joint_id in targets.keys():
		if robot.get_joint(joint_id) == null:
			return false
	return not targets.is_empty()


func describe() -> String:
	var parts: PackedStringArray = []
	for joint_id in targets.keys():
		parts.append("%s %.0f°" % [String(joint_id), rad_to_deg(float(targets[joint_id]))])
	return "Move " + ", ".join(parts)


func to_dict() -> Dictionary:
	var raw_targets := {}
	for joint_id in targets.keys():
		raw_targets[String(joint_id)] = rad_to_deg(float(targets[joint_id]))
	return {"type": String(type_id()), "targets": raw_targets}
