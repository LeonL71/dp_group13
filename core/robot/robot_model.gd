## The kinematic model of the arm.
##
## Pure data + arithmetic: joint chain, forward kinematics, tool and state
## machine. No Node, no scene tree, no input - it can be ticked from a headless
## unit test. Views never read it directly; they get joint transforms through
## `SimulationSnapshot`.
class_name RobotModel
extends Observable

var id: StringName = &"robot"
var display_name := "Robot"
var joints: Array[Joint] = []
var tools: Array[Tool] = []
var active_tool_index := 0
## Joint id -> home value in radians.
var home_pose: Dictionary = {}
## Offset from the last joint frame to the tool attachment point.
var tool_mount := Vector3(0.0, 0.04, 0.0)
var state_machine: StateMachine
## Raw definition used to build the model (kept for saving and for `RobotSpec`).
var definition: Dictionary = {}


## Builds joints, tools and the state machine from a robot definition. The
## registries decide which tool types and motion profiles exist.
func configure(def: Dictionary, registries: Registries) -> void:
	definition = def.duplicate(true)
	id = StringName(def.get("id", id))
	display_name = String(def.get("name", display_name))
	tool_mount = _vec3(def.get("tool_mount", [0.0, 0.04, 0.0]))
	_build_joints(def.get("joints", []), registries)
	_build_home_pose(def.get("home", {}))
	_build_tools(def.get("tools", []), int(def.get("active_tool", 0)), registries)
	_build_state_machine()


func _build_joints(joint_defs: Array, registries: Registries) -> void:
	joints.clear()
	for raw in joint_defs:
		if not (raw is Dictionary):
			continue
		var config: Dictionary = (raw as Dictionary).duplicate(true)
		# Definitions are authored in degrees (degrees per second) for rotational
		# joints and in millimetres (mm per second) for prismatic ones.
		var scale := 1.0 / (1000.0 if String(config.get("kind", "rotational")) == "prismatic" else rad_to_deg(1.0))
		for key in ["min", "max", "value", "max_speed"]:
			if config.has(key):
				config[key] = float(config[key]) * scale
		var joint := Joint.new(config)
		var profile := registries.create_profile(StringName(config.get("profile", &"smoothstep")))
		if profile != null:
			joint.profile = profile
		joints.append(joint)


func _build_home_pose(raw_home: Dictionary) -> void:
	home_pose.clear()
	for key in raw_home.keys():
		var home_joint := get_joint(StringName(key))
		if home_joint != null:
			home_pose[StringName(key)] = home_joint.from_display(float(raw_home[key]))
	if home_pose.is_empty():
		for joint in joints:
			home_pose[joint.id] = joint.value


func _build_tools(tool_defs: Array, initial_index: int, registries: Registries) -> void:
	tools.clear()
	for raw in tool_defs:
		var config: Dictionary = raw if raw is Dictionary else {}
		var type_id := StringName(config.get("type", &"gripper"))
		var mounted := registries.create_tool(type_id, self, config)
		if mounted != null:
			tools.append(mounted)
	if tools.is_empty():
		var fallback := registries.create_tool(&"gripper", self, {})
		if fallback != null:
			tools.append(fallback)
	active_tool_index = clampi(initial_index, 0, maxi(tools.size() - 1, 0))


func _build_state_machine() -> void:
	state_machine = StateMachine.new(self)
	state_machine.add_state(RobotIdleState.new(self))
	state_machine.add_state(RobotMovingState.new(self))
	state_machine.add_state(RobotHomingState.new(self))
	state_machine.add_state(RobotFaultState.new(self))
	state_machine.start(&"idle")


# --- Joint access -----------------------------------------------------------

func get_joint(joint_id: StringName) -> Joint:
	for joint in joints:
		if joint.id == joint_id:
			return joint
	return null


func get_joint_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for joint in joints:
		ids.append(joint.id)
	return ids


## Sets a joint target. Rejected while the robot is frozen (emergency stop).
func set_joint_target(joint_id: StringName, value_radians: float) -> bool:
	if is_frozen():
		return false
	var joint := get_joint(joint_id)
	if joint == null:
		return false
	joint.set_target(value_radians)
	return true


## Moves a joint target by `delta` radians (used by keyboard control).
func nudge_joint(joint_id: StringName, delta: float) -> bool:
	if is_frozen():
		return false
	var joint := get_joint(joint_id)
	if joint == null:
		return false
	joint.set_target(joint.target + delta)
	return true


## Sets a target in display units (degrees, or millimetres for a prismatic joint).
func set_joint_target_display(joint_id: StringName, display_value: float) -> bool:
	var joint := get_joint(joint_id)
	if joint == null:
		return false
	return set_joint_target(joint_id, joint.from_display(display_value))


func set_joint_target_deg(joint_id: StringName, value_degrees: float) -> bool:
	return set_joint_target_display(joint_id, value_degrees)


## Current value in display units (degrees, or millimetres for a prismatic joint).
func get_joint_value_deg(joint_id: StringName) -> float:
	var joint := get_joint(joint_id)
	return 0.0 if joint == null else joint.to_display(joint.value)


func is_moving() -> bool:
	for joint in joints:
		if joint.is_moving():
			return true
	return false


## Freezes the arm where it is (emergency stop).
func hold_position() -> void:
	for joint in joints:
		joint.target = joint.value


func apply_home_targets() -> void:
	for joint in joints:
		if home_pose.has(joint.id):
			joint.set_target(float(home_pose[joint.id]))


# --- State-machine facade ---------------------------------------------------
# The robot forwards intents to its current state; the states decide what they
# mean. Nothing in here compares state ids.

## Asks the current state to start homing. False when the state refuses (fault).
func go_home() -> bool:
	return state_machine.handle_event(&"home")


func trigger_estop() -> void:
	state_machine.handle_event(&"estop")


func reset_fault() -> void:
	state_machine.handle_event(&"reset")


func get_state_id() -> StringName:
	return state_machine.get_current_id() if state_machine != null else &""


## Human readable state for the GUI ("Idle", "Moving", ...).
func get_state_text() -> String:
	return state_machine.get_status_text() if state_machine != null else ""


## True while the current state forbids motion (emergency stop).
func is_frozen() -> bool:
	return state_machine != null and state_machine.freezes_motion()


## True while the arm is driving itself to the home pose.
func is_homing() -> bool:
	return get_state_id() == &"homing"


# --- Tools ------------------------------------------------------------------

func get_active_tool() -> Tool:
	if tools.is_empty():
		return null
	return tools[clampi(active_tool_index, 0, tools.size() - 1)]


func select_tool(index: int) -> bool:
	if index < 0 or index >= tools.size():
		return false
	active_tool_index = index
	notify(&"tool_changed", {"index": index})
	return true


func select_tool_by_id(tool_id: StringName) -> bool:
	for i in tools.size():
		if tools[i].id == tool_id:
			return select_tool(i)
	return false


# --- Simulation -------------------------------------------------------------

## Advances the model by `delta` seconds. This is the only entry point a view or
## a test needs; all behaviour hangs off it.
func tick(delta: float) -> void:
	if state_machine != null:
		state_machine.update(delta)
	var active_tool := get_active_tool()
	# A frozen arm keeps its joints still, but tools may still power down.
	if is_frozen():
		if active_tool != null:
			active_tool.update(delta)
		notify(&"robot_ticked", {"delta": delta, "frozen": true})
		return
	for joint in joints:
		joint.advance(delta)
	if active_tool != null:
		active_tool.update(delta)
	notify(&"robot_ticked", {"delta": delta, "frozen": false})


# --- Kinematics -------------------------------------------------------------

func get_end_effector_transform() -> Transform3D:
	var frame := Transform3D.IDENTITY
	for joint in joints:
		frame = frame * joint.get_local_transform()
	return frame * Transform3D(Basis(), tool_mount)


func get_end_effector_position() -> Vector3:
	return get_end_effector_transform().origin


## World position where the active tool holds a piece.
func get_grip_point() -> Vector3:
	var active_tool := get_active_tool()
	var offset := active_tool.grip_offset() if active_tool != null else 0.0
	return get_end_effector_transform() * Vector3(0.0, offset, 0.0)


## Joint id -> current value in display units (degrees, millimetres for a prismatic
## joint), ready for JSON / commands.
func snapshot_pose_deg() -> Dictionary:
	var pose := {}
	for joint in joints:
		pose[String(joint.id)] = joint.to_display(joint.value)
	return pose


## End-effector frame with some joint values replaced (joint id -> internal value).
## Does not change the robot; the inverse kinematics uses it to try poses.
func get_end_effector_transform_with(overrides: Dictionary) -> Transform3D:
	var frame := Transform3D.IDENTITY
	for joint in joints:
		if overrides.has(joint.id):
			var probe := Joint.new()
			probe.kind = joint.kind
			probe.axis = joint.axis
			probe.origin = joint.origin
			probe.value = float(overrides[joint.id])
			frame = frame * probe.get_local_transform()
		else:
			frame = frame * joint.get_local_transform()
	return frame * Transform3D(Basis(), tool_mount)


func _vec3(raw: Variant) -> Vector3:
	if raw is Vector3:
		return raw
	if raw is Array and (raw as Array).size() >= 3:
		return Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
	return Vector3.ZERO
