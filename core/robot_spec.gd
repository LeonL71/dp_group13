## Static description of the robot for views and controllers.
##
## Built once by `Simulation.setup()`. It contains everything the GUI and the 3D
## view need to BUILD themselves (joint names and limits, the presentation block of
## each joint, the mounted tools, the available control strategies) and nothing
## that changes while the simulation runs - that is `SimulationSnapshot`.
## Because it is plain data, views never need a reference to `RobotModel`.
class_name RobotSpec
extends RefCounted

var robot_name := ""
var tool_mount := Vector3.ZERO
## One entry per joint, in chain order:
## {id: StringName, name: String, prismatic: bool, min_deg: float, max_deg: float, visual: Dictionary}
var joints: Array[Dictionary] = []
## One entry per mounted tool: {name: String, type: StringName}
var tools: Array[Dictionary] = []
## One entry per control strategy: {id: StringName, name: String, description: String}
var strategies: Array[Dictionary] = []


static func from_robot(robot: RobotModel, strategy_infos: Array[Dictionary]) -> RobotSpec:
	var spec := RobotSpec.new()
	spec.robot_name = robot.display_name
	spec.tool_mount = robot.tool_mount

	# The presentation block lives in the definition, not in Joint: the model's
	# joints stay free of rendering data.
	var visuals := {}
	for raw in robot.definition.get("joints", []):
		if raw is Dictionary:
			visuals[StringName((raw as Dictionary).get("id", ""))] = (raw as Dictionary).get("visual", {})

	for joint in robot.joints:
		spec.joints.append({
			"id": joint.id,
			"name": joint.display_name,
			"prismatic": joint.kind == Joint.Kind.PRISMATIC,
			"min_deg": rad_to_deg(joint.min_value),
			"max_deg": rad_to_deg(joint.max_value),
			"visual": visuals.get(joint.id, {}),
		})
	for mounted in robot.tools:
		spec.tools.append({"name": mounted.display_name, "type": mounted.type_id()})
	spec.strategies = strategy_infos
	return spec
