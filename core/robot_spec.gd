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
## {id: StringName, name: String, prismatic: bool, axis: Vector3, min: float, max: float,
##  unit: String, visual: Dictionary, link_visual: Dictionary}
## `visual` is drawn in the joint's own frame (the link after the joint), `link_visual`
## in the frame of the previous joint (the link leading up to it).
## (`min`/`max` are in display units: degrees, or millimetres for a prismatic joint)
var joints: Array[Dictionary] = []
## One entry per mounted tool: {name: String, type: StringName}
var tools: Array[Dictionary] = []
## One entry per control strategy: {id: StringName, name: String, description: String}
var strategies: Array[Dictionary] = []
## One entry per workpiece: {id: StringName, size: float, color: String}
var pieces: Array[Dictionary] = []
## One entry per marked floor spot: {id: StringName, name: String, position: Vector3, color: String}
var spots: Array[Dictionary] = []


static func from_robot(robot: RobotModel, strategy_infos: Array[Dictionary],
		workspace: Workspace = null) -> RobotSpec:
	var spec := RobotSpec.new()
	spec.robot_name = robot.display_name
	spec.tool_mount = robot.tool_mount

	# The presentation block lives in the definition, not in Joint: the model's
	# joints stay free of rendering data.
	var visuals := {}
	var link_visuals := {}
	for raw in robot.definition.get("joints", []):
		if raw is Dictionary:
			var key := StringName((raw as Dictionary).get("id", ""))
			visuals[key] = (raw as Dictionary).get("visual", {})
			link_visuals[key] = (raw as Dictionary).get("link_visual", {})

	for joint in robot.joints:
		spec.joints.append({
			"id": joint.id,
			"name": joint.display_name,
			"prismatic": joint.kind == Joint.Kind.PRISMATIC,
			"min": joint.to_display(joint.min_value),
			"max": joint.to_display(joint.max_value),
			"unit": joint.unit_label(),
			"axis": joint.axis,
			"visual": visuals.get(joint.id, {}),
			"link_visual": link_visuals.get(joint.id, {}),
		})
	for mounted in robot.tools:
		spec.tools.append({"name": mounted.display_name, "type": mounted.type_id()})
	spec.strategies = strategy_infos
	if workspace != null:
		for piece in workspace.pieces:
			spec.pieces.append({"id": piece.id, "size": piece.size, "color": piece.color})
		for spot in workspace.spots:
			spec.spots.append(spot.duplicate())
	return spec
