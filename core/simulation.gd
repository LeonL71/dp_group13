## Model facade of the MVC split.
##
## Owns the robot, the command queue, the sensors and the active control
## strategy. The GUI (view + controller) only talks to this object - it never
## reaches into joints, tools or queues directly - so the whole simulation can be
## driven by a headless test as well as by the 3D application.
class_name Simulation
extends Observable

var robot: RobotModel
var queue: CommandQueue
var telemetry: TelemetryRecorder
var sensors: Array[Sensor] = []
var strategy: ControlStrategy = null
var time := 0.0
var paused := false


func setup(robot_id: StringName = RobotLibrary.DEFAULT_ROBOT) -> void:
	robot = RobotLibrary.build(robot_id)
	queue = CommandQueue.new()
	telemetry = TelemetryRecorder.new()
	robot.attach(telemetry)
	_build_sensors()
	_attach_simulation_observers()
	set_strategy(&"manual")
	time = 0.0


func _build_sensors() -> void:
	sensors = SensorLibrary.build_from_configs(robot, robot.definition.get("sensors", []))
	for sensor in sensors:
		telemetry.add_sensor(sensor)


func _attach_simulation_observers() -> void:
	# The simulation is an observer of the queue and forwards its events to the
	# view, so the GUI only ever listens to this one object.
	queue.attach(self)


## Observer callback: re-broadcasts queue events to the view.
func on_event(event: StringName, payload: Dictionary) -> void:
	notify(event, payload)


# --- Tick -------------------------------------------------------------------

func tick(delta: float) -> void:
	if paused:
		return
	time += delta
	if strategy != null:
		strategy.update(delta)
	robot.tick(delta)
	view_changed()


## Forwarded to the view so it knows it has to re-read the model this frame.
func view_changed() -> void:
	notify(&"simulation_ticked", {"delta": 0.0, "time": time})


# --- Strategy ---------------------------------------------------------------

func set_strategy(strategy_id: StringName) -> bool:
	var next := StrategyLibrary.create(strategy_id, self)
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
	var tool := robot.get_active_tool()
	if tool == null:
		return false
	if not allows_manual_input() and queue.is_running():
		return false
	return tool.trigger(action)


func select_tool(index: int) -> bool:
	return robot.select_tool(index)


func home() -> void:
	robot.go_home()


func emergency_stop() -> void:
	queue.pause()
	robot.trigger_estop()
	notify(&"emergency_stop", {})


func reset_emergency_stop() -> void:
	robot.reset_fault()


# --- Queue ------------------------------------------------------------------

func enqueue(command: Command) -> bool:
	var ok := queue.enqueue(command)
	notify(&"queue_changed", {})
	return ok


func enqueue_current_pose() -> bool:
	var command := CommandLibrary.create(&"joint_move")
	if command == null:
		return false
	command.configure({"targets": robot.snapshot_pose_deg()})
	return enqueue(command)


func enqueue_program(program: Array) -> void:
	for entry in program:
		if entry is Dictionary:
			enqueue(CommandLibrary.from_dict(entry))


func remove_command(index: int) -> bool:
	var removed := queue.remove_at(index) != null
	if removed:
		notify(&"queue_changed", {})
	return removed


func clear_queue() -> void:
	queue.clear()
	notify(&"queue_changed", {})


func start_queue() -> void:
	if get_strategy_id() != &"queue":
		set_strategy(&"queue")
	queue.start()
	notify(&"queue_changed", {})


func pause_queue() -> void:
	queue.pause()
	notify(&"queue_changed", {})


func skip_current_command() -> void:
	queue.skip_current()
	notify(&"queue_changed", {})


# --- Persistence ------------------------------------------------------------

func save_program(program_name: String) -> Error:
	return ProgramStore.save_program(program_name, queue.get_commands())


func load_program(path: String) -> bool:
	var data := ProgramStore.load_program(path)
	if data.is_empty():
		return false
	queue.load_from_dict_array(data.get("commands", []))
	notify(&"queue_changed", {})
	return true


## CSV of the recorded telemetry, written next to the saved programs.
func export_telemetry_csv(file_name: String = "telemetry") -> String:
	var directory := ProgramStore.DEFAULT_DIRECTORY
	ProgramStore.ensure_directory(directory)
	var path := directory.path_join(file_name + ".csv")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(telemetry.to_csv())
	file.close()
	return path
