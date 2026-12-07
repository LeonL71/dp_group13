## Model facade of the MVC split.
##
## Owns the robot, the command queue, the sensors and the active control
## strategy. Views and controllers talk to this object only:
##
##   commands in   set_manual_joint(), start_queue(), emergency_stop(), ...
##   state out     `spec` (static description) and `snapshot()` (per-frame state)
##   events out    this class is an Observable that relays the few events the
##                 GUI reacts to (see RELAYED_EVENTS)
##
## The whole simulation can be driven by a headless test as well as by the 3D
## application. It performs no file I/O and never locates plug-ins by itself:
## the definition and the registries are handed to `setup()`.
class_name Simulation
extends Observable

## The model advances in fixed steps, whatever the frame rate is, so runs and
## telemetry are reproducible.
const FIXED_DT := 1.0 / 120.0
## Tolerance so that floating point rounding (4 x 1/120 vs 1/30) never costs a step.
const STEP_EPSILON := 1e-9
## Longest frame time that is simulated; a stall must not cause a burst of steps.
const MAX_FRAME_TIME := 0.25
## Model events that are forwarded to this object's own observers.
const RELAYED_EVENTS := [
	&"queue_changed", &"queue_finished", &"tool_changed", &"piece_grabbed", &"piece_released",
]

var robot: RobotModel
var queue: CommandQueue
var telemetry: TelemetryRecorder
var workspace: Workspace
var sensors: Array[Sensor] = []
var strategy: ControlStrategy = null
var registries: Registries
var spec: RobotSpec
var time := 0.0
var paused := false

var _context: ControlContext
var _accumulator := 0.0


func setup(definition: Dictionary, registry_set: Registries) -> void:
	registries = registry_set
	robot = RobotModel.new()
	robot.configure(definition, registries)
	queue = CommandQueue.new(registries)
	telemetry = TelemetryRecorder.new()
	robot.attach(telemetry)
	workspace = Workspace.new()
	workspace.configure(definition.get("workspace", {}))
	_build_sensors()
	# The simulation observes the model and relays what the GUI cares about, so
	# views only ever have to subscribe to this one object.
	robot.attach(self)
	queue.attach(self)
	workspace.attach(self)
	_context = ControlContext.new(robot, queue, workspace)
	spec = RobotSpec.from_robot(robot, _describe_strategies(), workspace)
	time = 0.0
	_accumulator = 0.0
	set_strategy(&"manual")


func _build_sensors() -> void:
	sensors = registries.build_sensors(robot, robot.definition.get("sensors", []))
	for sensor in sensors:
		telemetry.add_sensor(sensor)


func _describe_strategies() -> Array[Dictionary]:
	var infos: Array[Dictionary] = []
	for strategy_id in registries.strategies.get_type_ids():
		var probe := registries.create_strategy(strategy_id, _context)
		if probe != null:
			infos.append({
				"id": strategy_id,
				"name": probe.display_name,
				"description": probe.description,
			})
	return infos


## Observer callback: forwards the model events the GUI is interested in.
func on_notify(event: StringName, payload: Dictionary) -> void:
	if RELAYED_EVENTS.has(event):
		notify(event, payload)


# --- Design: adding joints, sensors and grips -------------------------------
# The robot is described by a definition Dictionary. Changing the design means
# editing that Dictionary (`RobotDesigner`) and rebuilding the model from it; the
# state worth keeping (pose, queue, cube, tool choice) is carried over. Views learn
# about it through the `design_changed` event and rebuild themselves from `spec`.

## A copy of the definition the model was built from.
func get_definition() -> Dictionary:
	return robot.definition.duplicate(true)


## Sensor types that can be added: [{id: StringName, joint_filter: bool}].
func sensor_type_infos() -> Array[Dictionary]:
	var infos: Array[Dictionary] = []
	for type_id in registries.sensors.get_type_ids():
		var probe := registries.sensors.create(type_id) as Sensor
		infos.append({"id": type_id, "joint_filter": probe != null and probe.accepts_joint_filter()})
	return infos


## Grip types that can be added.
func tool_type_ids() -> Array[StringName]:
	return registries.tools.get_type_ids()


## Inserts a joint as number `index` of the chain. Returns an error text ("" = done).
func add_joint(config: Dictionary, index: int) -> String:
	var definition := get_definition()
	var error := RobotDesigner.add_joint(definition, config, index)
	if error.is_empty():
		apply_design(definition)
	return error


func add_sensor(config: Dictionary) -> String:
	var definition := get_definition()
	var error := RobotDesigner.add_sensor(definition, config, registries)
	if error.is_empty():
		apply_design(definition)
	return error


func add_tool(config: Dictionary) -> String:
	var definition := get_definition()
	var error := RobotDesigner.add_tool(definition, config, registries)
	if error.is_empty():
		apply_design(definition)
	return error


## Rebuilds the model from a new definition and carries the state over. Afterwards
## the simulation is in manual mode with the queue stopped (a program written for
## the old arm must not run on its own); the pose, the queued commands, the
## workpieces, the active grip and the clock are kept where the joints and grips
## still exist.
func apply_design(new_definition: Dictionary) -> void:
	var kept := _capture_state()
	setup(new_definition, registries)
	_restore_state(kept)
	notify(&"design_changed", {})


func _capture_state() -> Dictionary:
	var pose := {}
	for joint in robot.joints:
		pose[joint.id] = joint.value
	var piece_positions := {}
	for piece in workspace.pieces:
		piece_positions[piece.id] = piece.position
	var active_tool := robot.get_active_tool()
	return {
		"pose": pose,
		"program": queue.to_dict_array(),
		"pieces": piece_positions,
		"tool": active_tool.id if active_tool != null else &"",
		"time": time,
		"paused": paused,
		"frozen": robot.is_frozen(),
	}


func _restore_state(kept: Dictionary) -> void:
	var pose: Dictionary = kept["pose"]
	for joint in robot.joints:
		if pose.has(joint.id):
			joint.snap_to(float(pose[joint.id]))
	var program: Array = kept["program"]
	queue.load_from_dict_array(program, robot)
	var piece_positions: Dictionary = kept["pieces"]
	for piece in workspace.pieces:
		if piece_positions.has(piece.id):
			piece.position = piece_positions[piece.id]
	robot.select_tool_by_id(kept["tool"])
	time = float(kept["time"])
	paused = bool(kept["paused"])
	# A rebuilt robot starts idle; an emergency stop must survive a redesign.
	if bool(kept.get("frozen", false)):
		emergency_stop()


# --- Time -------------------------------------------------------------------

## Advances the simulation by one real frame. The elapsed time is spent in
## fixed `FIXED_DT` steps; the remainder is carried over to the next frame.
## Returns the number of steps that were simulated.
func advance(frame_delta: float) -> int:
	if paused:
		_accumulator = 0.0
		return 0
	_accumulator += minf(maxf(frame_delta, 0.0), MAX_FRAME_TIME)
	var steps := 0
	while _accumulator >= FIXED_DT - STEP_EPSILON:
		tick(FIXED_DT)
		_accumulator -= FIXED_DT
		steps += 1
	return steps


## One simulation step of exactly `delta` seconds (tests call this directly).
##
## Run gate: while the robot is frozen (emergency stop) the control strategy is
## not consulted at all, so nothing can queue up new motion behind a fault.
func tick(delta: float) -> void:
	if paused:
		return
	time += delta
	if strategy != null and not robot.is_frozen():
		strategy.update(delta)
	robot.tick(delta)
	workspace.update(delta, robot.get_grip_point(), robot.get_active_tool())


func toggle_pause() -> void:
	paused = not paused


# --- Read model -------------------------------------------------------------

## Copies the changing state into a plain object for the views.
func snapshot() -> SimulationSnapshot:
	var snap := SimulationSnapshot.new()
	snap.time = time
	snap.paused = paused
	if strategy != null:
		snap.strategy_id = strategy.type_id()
		snap.strategy_name = strategy.display_name
		snap.strategy_description = strategy.description
		snap.strategy_note = strategy.status_note()
	snap.allows_manual_input = allows_manual_input()

	snap.robot_state = robot.get_state_id()
	snap.robot_state_text = robot.get_state_text()
	snap.robot_frozen = robot.is_frozen()
	for joint in robot.joints:
		snap.joint_values.append(joint.to_display(joint.value))
		snap.joint_units.append(joint.unit_label())
		snap.joint_moving.append(joint.is_moving())
		snap.joint_transforms.append(joint.get_local_transform())

	snap.active_tool_index = robot.active_tool_index
	var active_tool := robot.get_active_tool()
	if active_tool != null:
		snap.tool_type = active_tool.type_id()
		snap.tool_status = active_tool.get_status()
		snap.tool_open_amount = active_tool.visual_open_amount(workspace.get_held_width())
		snap.tool_actions = active_tool.get_actions()

	for piece in workspace.pieces:
		snap.piece_positions.append(piece.position)
	var held := workspace.get_held()
	if held != null:
		snap.held_piece = held.id
		snap.tool_status += " · holding %s" % held.id

	snap.queue_size = queue.size()
	snap.queue_index = queue.get_index()
	snap.queue_status_text = queue.status_text()
	return snap


## The queue as one text line per command (with progress markers).
func get_queue_lines() -> Array[String]:
	return queue.get_descriptions()


# --- Strategy ---------------------------------------------------------------

func set_strategy(strategy_id: StringName) -> bool:
	var next := registries.create_strategy(strategy_id, _context)
	if next == null:
		return false
	if strategy != null:
		strategy.on_exit()
	strategy = next
	strategy.on_enter()
	notify(&"strategy_changed", {"id": strategy.type_id(), "name": strategy.display_name})
	return true


func get_strategy_id() -> StringName:
	return strategy.type_id() if strategy != null else &""


func allows_manual_input() -> bool:
	return strategy != null and strategy.allows_manual_input()


# --- Manual control ---------------------------------------------------------

func set_manual_joint(joint_id: StringName, value_radians: float) -> bool:
	if not allows_manual_input():
		return false
	return robot.set_joint_target(joint_id, value_radians)


## Like `set_manual_joint`, but in display units (degrees, or millimetres for a
## prismatic joint) - what a slider shows.
func set_manual_joint_display(joint_id: StringName, display_value: float) -> bool:
	if not allows_manual_input():
		return false
	return robot.set_joint_target_display(joint_id, display_value)


func nudge_manual_joint(joint_id: StringName, delta: float) -> bool:
	if not allows_manual_input():
		return false
	return robot.nudge_joint(joint_id, delta)


func trigger_tool_action(action: StringName) -> bool:
	var active_tool := robot.get_active_tool()
	if active_tool == null:
		return false
	if not allows_manual_input() and queue.is_running():
		return false
	return active_tool.trigger(action)


func select_tool(index: int) -> bool:
	return robot.select_tool(index)


## Puts every workpiece back on its starting spot.
func reset_workpieces() -> void:
	workspace.reset_workpieces()


func home() -> void:
	robot.go_home()


## Pauses the queue and freezes the arm. The queue stays paused after `reset`;
## continue it with `resume_queue()`.
func emergency_stop() -> void:
	queue.pause()
	robot.trigger_estop()


func reset_emergency_stop() -> void:
	robot.reset_fault()


# --- Queue ------------------------------------------------------------------

## Adds a command after checking that it applies to this robot.
func enqueue(command: Command) -> bool:
	if command == null:
		return false
	command.on_enqueued(robot)
	if not command.is_valid_for(robot):
		push_warning("Simulation: command '%s' does not apply to this robot" % command.describe())
		return false
	return queue.enqueue(command)


## Builds a command from its JSON form ({"type": "wait", "duration": 0.5}) and
## enqueues it.
func enqueue_dict(data: Dictionary) -> bool:
	return enqueue(registries.command_from_dict(data))


func enqueue_current_pose() -> bool:
	var command := registries.create_command(&"joint_move")
	if command == null:
		return false
	command.configure({"targets": robot.snapshot_pose_deg()})
	return enqueue(command)


## Enqueues a whole program (array of command dictionaries). Returns how many
## entries were rejected (unknown type, or not applicable to this robot).
func enqueue_program(program: Array) -> int:
	var rejected := 0
	for entry in program:
		if not (entry is Dictionary) or not enqueue_dict(entry):
			rejected += 1
	return rejected


func remove_command(index: int) -> bool:
	return queue.remove_at(index) != null


func clear_queue() -> void:
	queue.clear()


## Runs the queue from the first command in command-queue mode.
func start_queue() -> void:
	if get_strategy_id() != &"queue":
		set_strategy(&"queue")
	queue.start()


func pause_queue() -> void:
	queue.pause()


## Continues a paused queue where it stopped (switching to command-queue mode if
## another mode is active).
func resume_queue() -> void:
	if not queue.is_paused():
		return
	if get_strategy_id() != &"queue":
		set_strategy(&"queue")
	queue.resume()


func skip_current_command() -> void:
	queue.skip_current()


# --- Demo programs ----------------------------------------------------------

## Ids of the programs the GUI offers as demos.
func demo_program_ids() -> Array[StringName]:
	var ids: Array[StringName] = [&"pick_and_place"]
	ids.append_array(Programs.demo_program_ids())
	return ids


## A demo program as command dictionaries. `pick_and_place` is planned for the
## current workpiece position and the active tool; it is empty when the piece is
## out of the arm's reach.
func demo_program(program_id: StringName) -> Array:
	if program_id == &"pick_and_place":
		var active_tool := robot.get_active_tool()
		if active_tool == null:
			return []
		return PickAndPlacePlanner.plan(robot, workspace, active_tool.grip_offset())
	return Programs.get_program(program_id)


# --- Program data -----------------------------------------------------------
# The simulation works on plain data; reading and writing files is `io/`'s job.

## The queued program as an array of command dictionaries.
func export_program() -> Array:
	return queue.to_dict_array()


## Replaces the queue with a program loaded from data. Returns how many commands
## were accepted.
func load_program_data(data: Array) -> int:
	return queue.load_from_dict_array(data, robot)
