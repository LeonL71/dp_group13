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
const RELAYED_EVENTS := [&"queue_changed", &"queue_finished", &"tool_changed"]

var robot: RobotModel
var queue: CommandQueue
var telemetry: TelemetryRecorder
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
	_build_sensors()
	# The simulation observes the model and relays what the GUI cares about, so
	# views only ever have to subscribe to this one object.
	robot.attach(self)
	queue.attach(self)
	_context = ControlContext.new(robot, queue)
	spec = RobotSpec.from_robot(robot, _describe_strategies())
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
	snap.allows_manual_input = allows_manual_input()

	snap.robot_state = robot.get_state_id()
	snap.robot_state_text = robot.get_state_text()
	snap.robot_frozen = robot.is_frozen()
	for joint in robot.joints:
		snap.joint_values_deg.append(rad_to_deg(joint.value))
		snap.joint_moving.append(joint.is_moving())
		snap.joint_transforms.append(joint.get_local_transform())

	snap.active_tool_index = robot.active_tool_index
	var active_tool := robot.get_active_tool()
	if active_tool != null:
		snap.tool_type = active_tool.type_id()
		snap.tool_status = active_tool.get_status()
		snap.tool_open_amount = active_tool.get_open_amount()
		snap.tool_actions = active_tool.get_actions()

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


# --- Program data -----------------------------------------------------------
# The simulation works on plain data; reading and writing files is `io/`'s job.

## The queued program as an array of command dictionaries.
func export_program() -> Array:
	return queue.to_dict_array()


## Replaces the queue with a program loaded from data. Returns how many commands
## were accepted.
func load_program_data(data: Array) -> int:
	return queue.load_from_dict_array(data, robot)
