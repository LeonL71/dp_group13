## Renders the simulation in 3D.
##
## The view builds one pivot node per joint from `RobotSpec` (the joint's
## presentation block) and copies the joint transforms of the current
## `SimulationSnapshot` every frame. It never touches `RobotModel` directly, and
## it subscribes to the simulation for the one discrete change it must react to:
## `tool_changed` rebuilds the tool visuals (continuous values are polled).
class_name RobotView
extends Node3D

var _simulation: Simulation
var _pivots: Array[Node3D] = []
var _tool_mount: Node3D
var _tool_view: ToolView
const HUB_RADIUS := 0.03
const HUB_LENGTH := 0.075

var _tool_dirty := false
var _piece_nodes: Array[MeshInstance3D] = []


func build(simulation: Simulation) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_pivots.clear()
	_piece_nodes.clear()
	_simulation = simulation
	if simulation == null:
		return
	simulation.attach(self)

	var spec := simulation.spec
	var snap := simulation.snapshot()
	var parent: Node3D = self
	for i in spec.joints.size():
		var joint: Dictionary = spec.joints[i]
		var pivot := Node3D.new()
		pivot.name = "joint_" + String(joint["id"])
		pivot.transform = snap.joint_transforms[i]
		parent.add_child(pivot)
		_build_joint_visual(joint, pivot, parent)
		_pivots.append(pivot)
		parent = pivot

	_tool_mount = Node3D.new()
	_tool_mount.name = "tool_mount"
	_tool_mount.position = spec.tool_mount
	parent.add_child(_tool_mount)

	_tool_view = ToolView.new()
	_tool_view.name = "ToolView"
	_tool_mount.add_child(_tool_view)
	_tool_view.setup(snap.tool_type)

	_build_stage()
	_build_workspace(spec)
	refresh(snap)


## Observer callback (the simulation relays `tool_changed`).
func on_notify(event: StringName, _payload: Dictionary) -> void:
	match event:
		&"tool_changed":
			_tool_dirty = true
		&"design_changed":
			build(_simulation)


## Copies the snapshot into the scene graph. Called once per frame.
func refresh(snap: SimulationSnapshot) -> void:
	if _simulation == null:
		return
	for i in mini(_pivots.size(), snap.joint_transforms.size()):
		_pivots[i].transform = snap.joint_transforms[i]
	for i in mini(_piece_nodes.size(), snap.piece_positions.size()):
		_piece_nodes[i].position = snap.piece_positions[i]
	if _tool_view != null:
		if _tool_dirty:
			_tool_dirty = false
			_tool_view.setup(snap.tool_type)
		_tool_view.refresh(snap.tool_open_amount)


## Draws one joint. `visual` (the link after the joint) lives in the joint's own
## frame, `link_visual` (the link leading up to it) in the previous joint's frame, so
## it does not swing around the new joint when that joint turns.
func _build_joint_visual(joint: Dictionary, pivot: Node3D, parent: Node3D) -> void:
	var joint_id := String(joint["id"])
	var visual: Dictionary = joint.get("visual", {})
	var link_visual: Dictionary = joint.get("link_visual", {})
	if not link_visual.is_empty():
		_add_visual_group(link_visual, parent, "link_" + joint_id)
	if visual.is_empty():
		return
	_add_visual_group(visual, pivot, "mesh_" + joint_id)

	# A hub along the rotation axis marks the joint so the structure is readable.
	if not bool(joint.get("prismatic", false)):
		var hub := MeshInstance3D.new()
		hub.name = "hub_" + joint_id
		hub.mesh = _cylinder_mesh(HUB_RADIUS, HUB_LENGTH)
		hub.material_override = _make_material(Color.html(String(visual.get("hub_color", "2a3039"))))
		hub.basis = _basis_along(_vec3(joint.get("axis", Vector3.UP)))
		pivot.add_child(hub)


## A visual and the extra pieces listed under its `parts` key.
func _add_visual_group(visual: Dictionary, parent: Node3D, node_name: String) -> void:
	_add_visual(visual, parent, node_name)
	var parts: Array = visual.get("parts", [])
	for i in parts.size():
		if parts[i] is Dictionary:
			_add_visual(parts[i], parent, "%s_part_%d" % [node_name, i])


## One piece of geometry. Types: "box" (size, offset), "cylinder" (radius, height,
## offset), "rod" (from, to, width: a bar between two points) and "none".
func _add_visual(visual: Dictionary, parent: Node3D, node_name: String) -> void:
	var mesh_type := String(visual.get("type", "box"))
	if mesh_type == "none":
		return
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.material_override = _make_material(Color.html(String(visual.get("color", "b8c0c8"))))
	if mesh_type == "rod":
		var start := _vec3(visual.get("from", [0.0, 0.0, 0.0]))
		var end := _vec3(visual.get("to", [0.0, 0.1, 0.0]))
		var width := float(visual.get("width", 0.045))
		var box := BoxMesh.new()
		box.size = Vector3(width, maxf(start.distance_to(end), 0.002), width)
		instance.mesh = box
		instance.position = (start + end) * 0.5
		instance.basis = _basis_along(end - start)
	else:
		instance.mesh = _make_mesh(visual)
		instance.position = _vec3(visual.get("offset", [0.0, 0.0, 0.0]))
	parent.add_child(instance)


## A basis whose Y axis points along `direction` (a rod or hub lies along its Y axis).
func _basis_along(direction: Vector3) -> Basis:
	if direction.length() < 0.0001:
		return Basis()
	var up := direction.normalized()
	if up.is_equal_approx(Vector3.UP):
		return Basis()
	if up.is_equal_approx(Vector3.DOWN):
		return Basis(Vector3.RIGHT, PI)
	return Basis(Quaternion(Vector3.UP, up))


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


func _build_stage() -> void:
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

	var pedestal := MeshInstance3D.new()
	pedestal.name = "Pedestal"
	pedestal.mesh = _cylinder_mesh(0.16, 0.02)
	pedestal.material_override = _make_material(Color(0.20, 0.23, 0.27))
	pedestal.position = Vector3(0.0, -0.01, 0.0)
	add_child(pedestal)


## Floor markers and workpieces come from the spec (the robot definition's
## `workspace` block); positions of the pieces follow the snapshot every frame.
func _build_workspace(spec: RobotSpec) -> void:
	for spot in spec.spots:
		var position: Vector3 = spot["position"]
		_add_marker(String(spot["name"]), position + Vector3(0.0, 0.001, 0.0),
				Color.html(String(spot["color"])))
	for piece in spec.pieces:
		var size := float(piece["size"])
		var node := MeshInstance3D.new()
		node.name = "piece_" + String(piece["id"])
		var cube := BoxMesh.new()
		cube.size = Vector3(size, size, size)
		node.mesh = cube
		node.material_override = _make_material(Color.html(String(piece["color"])))
		add_child(node)
		_piece_nodes.append(node)


func _add_marker(marker_name: String, marker_position: Vector3, color: Color) -> void:
	var marker := MeshInstance3D.new()
	marker.name = marker_name
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.08, 0.002, 0.08)
	marker.mesh = mesh
	marker.material_override = _make_material(color)
	marker.position = marker_position
	add_child(marker)


func _vec3(raw: Variant) -> Vector3:
	if raw is Vector3:
		return raw
	if raw is Array and (raw as Array).size() >= 3:
		return Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
	return Vector3.ZERO
