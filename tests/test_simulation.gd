## Sensors, telemetry, strategies and program persistence.
class_name TestSimulation
extends TestCase

var simulation: Simulation


func before_each() -> void:
	simulation = Simulation.new()
	simulation.setup(&"dobot_magician")


func test_setup_builds_robot_queue_and_sensors() -> void:
	assert_true(simulation.robot != null, "robot built")
	assert_true(simulation.queue != null, "queue created")
	assert_eq(simulation.sensors.size(), 3, "three sensors from the definition")
	assert_eq(simulation.get_strategy_id(), &"manual", "manual strategy by default")


func test_sensors_expose_channels_from_the_definition() -> void:
	var channel_ids := simulation.telemetry.get_channel_ids()
	assert_true(channel_ids.has(&"angle.base"), "joint angle channel")
	assert_true(channel_ids.has(&"ee.reach"), "tool position channel")
	assert_true(channel_ids.has(&"load.elbow"), "motor load channel")


func test_telemetry_samples_on_robot_tick() -> void:
	for i in 10:
		simulation.tick(1.0 / 60.0)
	assert_eq(simulation.telemetry.sample_count, 10, "one sample per tick")
	assert_true(simulation.telemetry.get_history(&"ee.reach").size() == 10, "history grew")
	assert_true(simulation.telemetry.get_latest(&"ee.reach") > 0.0, "reach is positive")


func test_telemetry_history_is_bounded() -> void:
	simulation.telemetry.capacity = 5
	for i in 20:
		simulation.tick(1.0 / 60.0)
	assert_eq(simulation.telemetry.get_history(&"ee.reach").size(), 5, "ring buffer trimmed")


func test_manual_strategy_drives_joints() -> void:
	assert_true(simulation.set_manual_joint(&"base", deg_to_rad(30.0)), "manual target accepted")
	assert_true(simulation.robot.is_moving(), "joint starts moving")


func test_queue_strategy_rejects_manual_input() -> void:
	simulation.set_strategy(&"queue")
	assert_false(simulation.allows_manual_input(), "queue strategy owns the joints")
	assert_false(simulation.set_manual_joint(&"base", 1.0), "manual input ignored")


func test_queue_strategy_runs_enqueued_command() -> void:
	simulation.set_strategy(&"queue")
	simulation.enqueue_program([{"type": "joint_move", "targets": {"base": 45.0}}])
	for i in 120:
		simulation.tick(1.0 / 60.0)
	assert_almost_eq(simulation.robot.get_joint_value_deg(&"base"), 45.0, "command executed", 0.5)


func test_auto_cycle_strategy_generates_a_program() -> void:
	simulation.set_strategy(&"auto_cycle")
	for i in 5:
		simulation.tick(1.0 / 60.0)
	assert_true(simulation.queue.size() > 0, "automatic strategy filled the queue")
	assert_true(simulation.queue.is_running(), "and started it")


func test_emergency_stop_pauses_queue() -> void:
	simulation.set_strategy(&"queue")
	simulation.enqueue_program(Programs.square_program())
	simulation.tick(1.0 / 60.0)
	simulation.emergency_stop()
	assert_false(simulation.queue.is_running(), "queue paused by estop")
	assert_eq(simulation.robot.get_state_id(), &"fault", "robot in fault state")


func test_save_and_load_program_round_trip() -> void:
	simulation.enqueue_program(Programs.pick_and_place_program())
	var before := simulation.queue.size()
	var error := simulation.save_program("unit_test_program")
	assert_eq(error, OK, "program saved")

	var path := ProgramStore.DEFAULT_DIRECTORY.path_join("unit_test_program.json")
	assert_true(FileAccess.file_exists(path), "file written")

	simulation.clear_queue()
	assert_eq(simulation.queue.size(), 0, "queue cleared")
	assert_true(simulation.load_program(path), "program loaded")
	assert_eq(simulation.queue.size(), before, "all commands restored")
	DirAccess.remove_absolute(path)


func test_csv_export_contains_a_header() -> void:
	for i in 5:
		simulation.tick(1.0 / 60.0)
	var csv := simulation.telemetry.to_csv()
	var lines := csv.split("\n")
	assert_true(lines[0].contains("angle.base"), "header lists channels")
	assert_eq(lines.size(), 6, "header plus five samples")


func test_extension_registries_find_every_kind() -> void:
	assert_true(CommandLibrary.get_type_ids().has(&"home"), "home command discovered")
	assert_true(SensorLibrary.get_type_ids().has(&"motor_load"), "sensor discovered")
	assert_true(StrategyLibrary.get_type_ids().has(&"auto_cycle"), "strategy discovered")
	assert_true(ExtensionRegistry.discover("res://core/command/kinds", Command).size() >= 4, "registry scans a folder")
