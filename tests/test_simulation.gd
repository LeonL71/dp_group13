## Sensors, telemetry, strategies, snapshots and program persistence.
class_name TestSimulation
extends TestCase

var simulation: Simulation


func before_each() -> void:
	simulation = make_simulation()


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
		simulation.tick(Simulation.FIXED_DT)
	assert_eq(simulation.telemetry.sample_count, 10, "one sample per tick")
	assert_true(simulation.telemetry.get_history(&"ee.reach").size() == 10, "history grew")
	assert_true(simulation.telemetry.get_latest(&"ee.reach") > 0.0, "reach is positive")


func test_telemetry_history_is_bounded() -> void:
	simulation.telemetry.capacity = 5
	for i in 20:
		simulation.tick(Simulation.FIXED_DT)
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
	run_for(simulation, 3.0)
	assert_almost_eq(simulation.robot.get_joint_value_deg(&"base"), 45.0, "command executed", 0.5)


func test_auto_cycle_strategy_generates_a_program() -> void:
	simulation.set_strategy(&"auto_cycle")
	for i in 5:
		simulation.tick(Simulation.FIXED_DT)
	assert_true(simulation.queue.size() > 0, "automatic strategy filled the queue")
	assert_true(simulation.queue.is_running(), "and started it")


func test_emergency_stop_pauses_queue() -> void:
	simulation.set_strategy(&"queue")
	simulation.enqueue_program(Programs.square_program())
	simulation.tick(Simulation.FIXED_DT)
	simulation.emergency_stop()
	assert_false(simulation.queue.is_running(), "queue paused by estop")
	assert_eq(simulation.robot.get_state_id(), &"fault", "robot in fault state")


func test_save_and_load_program_round_trip() -> void:
	simulation.enqueue_program(Programs.pick_and_place_program())
	var before := simulation.queue.size()
	var error := ProgramStore.save_program("unit_test_program", simulation.export_program())
	assert_eq(error, OK, "program saved")

	var path := ProgramStore.path_for("unit_test_program")
	assert_true(FileAccess.file_exists(path), "file written")

	simulation.clear_queue()
	assert_eq(simulation.queue.size(), 0, "queue cleared")
	var data := ProgramStore.load_program(path)
	assert_eq(simulation.load_program_data(data.get("commands", [])), before, "all commands restored")
	DirAccess.remove_absolute(path)


func test_csv_export_contains_a_header() -> void:
	for i in 5:
		simulation.tick(Simulation.FIXED_DT)
	var csv := simulation.telemetry.to_csv()
	var lines := csv.split("\n")
	assert_true(lines[0].contains("angle.base"), "header lists channels")
	assert_eq(lines.size(), 6, "header plus five samples")


func test_csv_is_written_by_the_exporter() -> void:
	simulation.tick(Simulation.FIXED_DT)
	var path := TelemetryExporter.write_csv(simulation.telemetry.to_csv(), "unit_test_telemetry")
	assert_false(path.is_empty(), "exporter reports the path")
	assert_true(FileAccess.file_exists(path), "csv file written")
	DirAccess.remove_absolute(path)


func test_registries_find_every_kind() -> void:
	var registries := make_registries()
	assert_true(registries.commands.has_type(&"home"), "home command discovered")
	assert_true(registries.sensors.has_type(&"motor_load"), "sensor discovered")
	assert_true(registries.strategies.has_type(&"auto_cycle"), "strategy discovered")
	assert_true(registries.tools.has_type(&"suction"), "tool discovered")
	assert_true(registries.profiles.has_type(&"smoothstep"), "motion profile discovered")


func test_spec_describes_the_robot_without_exposing_it() -> void:
	var spec := simulation.spec
	assert_eq(spec.joints.size(), 5, "one entry per joint")
	assert_eq(spec.tools.size(), 2, "both tools listed")
	assert_eq(spec.strategies.size(), 3, "three control strategies listed")
	assert_true(spec.joints[0]["visual"] is Dictionary, "presentation block travels in the spec")
	assert_true(float(spec.joints[0]["max_deg"]) > float(spec.joints[0]["min_deg"]), "limits in degrees")


func test_snapshot_mirrors_the_model() -> void:
	simulation.set_manual_joint(&"base", deg_to_rad(20.0))
	run_for(simulation, 0.1)
	var snap := simulation.snapshot()
	assert_eq(snap.joint_values_deg.size(), simulation.spec.joints.size(), "one value per joint")
	assert_eq(snap.joint_transforms.size(), simulation.spec.joints.size(), "one transform per joint")
	assert_true(snap.joint_values_deg[0] > 0.0, "base has started moving")
	assert_true(snap.allows_manual_input, "manual mode reported")
	assert_eq(snap.strategy_id, &"manual", "strategy reported")
	assert_eq(snap.tool_type, &"gripper", "tool reported")
	assert_eq(snap.queue_status_text, "idle", "queue status reported")


func test_snapshot_is_a_copy() -> void:
	var snap := simulation.snapshot()
	var before := snap.joint_values_deg[0]
	simulation.set_manual_joint(&"base", deg_to_rad(40.0))
	run_for(simulation, 0.2)
	assert_almost_eq(snap.joint_values_deg[0], before, "an old snapshot does not change")


func test_enqueue_rejects_commands_for_unknown_joints() -> void:
	assert_false(simulation.enqueue_dict({"type": "joint_move", "targets": {"nope": 5.0}}), "unknown joint rejected")
	assert_eq(simulation.queue.size(), 0, "nothing queued")
	assert_eq(simulation.enqueue_program([{"type": "does_not_exist"}, {"type": "wait", "duration": 0.1}]), 1, "one entry rejected")


func test_relays_queue_and_tool_events_only() -> void:
	var collector := EventCollector.new()
	simulation.attach(collector)
	simulation.enqueue_dict({"type": "wait", "duration": 0.1})
	simulation.select_tool(1)
	for i in 3:
		simulation.tick(Simulation.FIXED_DT)
	assert_true(collector.has_event(&"queue_changed"), "queue_changed relayed")
	assert_true(collector.has_event(&"tool_changed"), "tool_changed relayed")
	assert_false(collector.has_event(&"robot_ticked"), "per-tick events are not relayed")
	assert_eq(collector.count(&"queue_changed"), 1, "queue_changed arrives exactly once")


func test_pause_stops_the_clock() -> void:
	simulation.toggle_pause()
	assert_eq(simulation.advance(1.0), 0, "no steps while paused")
	simulation.toggle_pause()
	assert_true(simulation.advance(0.1) > 0, "steps resume")
