## Visual representation of whatever Tool is mounted.
##
## The two supported grip types are drawn from code; an unknown tool falls back
## to a simple block, so a new tool never breaks the view even before somebody
## adds a fancy model for it.
class_name ToolView
extends Node3D

const BODY_COLOR := Color(0.32, 0.35, 0.39)
const METAL_COLOR := Color(0.62, 0.65, 0.68)

var _finger_left: MeshInstance3D
var _finger_right: MeshInstance3D
var _vacuum_cup: MeshInstance3D
var _kind: StringName = &""


func setup(tool: Tool) -> void:
	for child in get_children():
		child.queue_free()
	_finger_left = null
	_finger_right = null
	_vacuum_cup = null
	if tool == null:
		return
	_kind = tool.type_id()
	match _kind:
		&"gripper":
			_build_gripper()
		&"suction":
			_build_suction()
		_:
			_build_block()
	refresh(tool)


func refresh(tool: Tool) -> void:
	if tool == null:
		return
	var amount := clampf(tool.get_open_amount(), 0.0, 1.0)
	if _kind == &"gripper" and _finger_left != null:
		var spread := 0.006 + 0.028 * amount
		_finger_left.position.x = -spread
		_finger_right.position.x = spread
	elif _kind == &"suction" and _vacuum_cup != null:
		var material := _vacuum_cup.material_override as StandardMaterial3D
		if material != null:
			material.albedo_color = Color(0.9, 0.55, 0.15).lerp(Color(0.25, 0.8, 0.45), amount)


func _build_gripper() -> void:
	var body := _mesh_node(_cylinder(0.033, 0.05), BODY_COLOR)
	body.position.y = 0.025
	add_child(body)

	_finger_left = _mesh_node(_box(Vector3(0.012, 0.055, 0.026)), METAL_COLOR)
	_finger_right = _mesh_node(_box(Vector3(0.012, 0.055, 0.026)), METAL_COLOR)
	for finger in [_finger_left, _finger_right]:
		finger.position.y = 0.075
		add_child(finger)

	var rail := _mesh_node(_box(Vector3(0.075, 0.012, 0.03)), BODY_COLOR)
	rail.position.y = 0.05
	add_child(rail)


func _build_suction() -> void:
	var body := _mesh_node(_cylinder(0.030, 0.06), BODY_COLOR)
	body.position.y = 0.03
	add_child(body)

	_vacuum_cup = _mesh_node(_cylinder(0.026, 0.02), Color(0.25, 0.8, 0.45))
	_vacuum_cup.position.y = 0.005
	add_child(_vacuum_cup)


func _build_block() -> void:
	var block := _mesh_node(_box(Vector3(0.05, 0.05, 0.05)), BODY_COLOR)
	block.position.y = 0.025
	add_child(block)


func _mesh_node(mesh: Mesh, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.55
	material.roughness = 0.35
	instance.material_override = material
	return instance


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _cylinder(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 20
	return mesh
