## Renders a RobotModel in 3D.
##
## The view is a pure observer of the model: it creates one pivot node per joint
## from the definition's `visual` block and copies each joint's local transform
## every frame. Joints and tools are never hard-coded, so a new robot definition
## or an extra joint shows up without touching this file.
class_name RobotView
extends Node3D

var _robot: RobotModel
var _pivots: Array[Node3D] = []
var _tool_mount: Node3D
var _tool_view: ToolView
var _selection_ring: MeshInstance3D


func build(robot: RobotModel) -> void:
	for child in get_children():
		child.queue_free()
	_pivots.clear()
	_robot = robot
	if robot == null:
		return

	var parent: Node3D = self
	for joint in robot.joints:
		var pivot := Node3D.new()
		pivot.name = "joint_" + String(joint.id)
		pivot.transform = joint.get_local_transform()
		parent.add_child(pivot)
		_build_joint_visual(joint, pivot)
		_pivots.append(pivot)
		parent = pivot

	_tool_mount = Node3D.new()
	_tool_mount.name = "tool_mount"
	_tool_mount.position = robot.tool_mount
	parent.add_child(_tool_mount)

	_tool_view = ToolView.new()
	_tool_view.name = "ToolView"
	_tool_mount.add_child(_tool_view)
	_tool_view.setup(robot.get_active_tool())

	_build_stage(robot)
	refresh()


## Copies the model state into the scene graph. Called once per frame.
func refresh() -> void:
	if _robot == null:
		return
	for i in _robot.joints.size():
		_pivots[i].transform = _robot.joints[i].get_local_transform()
	if _tool_view != null:
		_tool_view.refresh(_robot.get_active_tool())


func _build_joint_visual(joint: Joint, pivot: Node3D) -> void:
	var visual: Dictionary = joint.visual
	if visual.is_empty():
		return
	var offset := _vec3(visual.get("offset", [0.0, 0.0, 0.0]))
	var color := Color.html(String(visual.get("color", "b8c0c8")))
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "mesh_" + String(joint.id)
	mesh_instance.mesh = _make_mesh(visual)
	mesh_instance.material_override = _make_material(color)
	mesh_instance.position = offset
	pivot.add_child(mesh_instance)

	# A hub disc marks the rotation axis so the joint structure is readable.
	if joint.kind == Joint.Kind.ROTATIONAL:
		var hub := MeshInstance3D.new()
		hub.mesh = _cylinder_mesh(0.018, 0.028)
		hub.material_override = _make_material(Color(0.16, 0.19, 0.23))
		hub.position = Vector3.ZERO
		pivot.add_child(hub)


func _make_mesh(visual: Dictionary) -> Mesh:
	var mesh_type := String(visual.get("type", "box"))
	if mesh_type == "cylinder":
		return _cylinder_mesh(float(visual.get("radius", 0.05)), float(visual.get("height", 0.1)))
	var mesh := BoxMesh.new()
	mesh.size = _vec3(visual.get("size", [0.1, 0.1, 0.1]))
	return mesh


func _cylinder_mesh(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 24
	return mesh


func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.6
	material.roughness = 0.35
	return material


func _build_stage(_robot: RobotModel) -> void:
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "Floor"
	var plane := PlaneMesh.new()
	plane.size = Vector2(6.0, 6.0)
	floor_mesh.mesh = plane
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.14, 0.16, 0.19)
	floor_material.roughness = 0.9
	floor_mesh.material_override = floor_material
	add_child(floor_mesh)

	# Markers where the demo program picks and places, so the motion is readable.
	_add_marker("Pick spot", Vector3(-0.42, 0.015, 0.10), Color(0.95, 0.65, 0.2))
	_add_marker("Place spot", Vector3(0.42, 0.015, 0.10), Color(0.3, 0.75, 0.95))

	var pedestal := MeshInstance3D.new()
	pedestal.name = "Pedestal"
	pedestal.mesh = _cylinder_mesh(0.16, 0.02)
	var pedestal_material := _make_material(Color(0.20, 0.23, 0.27))
	pedestal.material_override = pedestal_material
	pedestal.position = Vector3(0.0, -0.01, 0.0)
	add_child(pedestal)



func _add_marker(marker_name: String, position: Vector3, color: Color) -> void:
	var marker := MeshInstance3D.new()
	marker.name = marker_name
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.07, 0.03, 0.07)
	marker.mesh = mesh
	marker.material_override = _make_material(color)
	marker.position = position
	add_child(marker)


func _vec3(raw: Variant) -> Vector3:
	if raw is Vector3:
		return raw
	if raw is Array and (raw as Array).size() >= 3:
		return Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
	return Vector3.ZERO
