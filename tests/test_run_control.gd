## Regression tests for run control: pause, emergency stop and looping.
##
## The original implementation restarted a paused queue on the very next tick, so
## "Pause" and "E-Stop" did nothing and finished programs looped in command-queue
## mode. These tests tick the simulation AFTER the action, which is what the old
## tests failed to do.
class_name TestRunControl
extends TestCase

var simulation: Simulation


func before_each() -> void:
	simulation = make_simulation()


func _start_square() -> void:
	simulation.enqueue_program(Programs.square_program())
	simulation.start_queue()


func test_pause_sticks_in_queue_mode() -> void:
	_start_square()
	run_for(simulation, 0.5)
	var index := simulation.queue.get_index()
	simulation.pause_queue()
	run_for(simulation, 1.0)
	assert_eq(simulation.queue.get_status(), CommandQueue.Status.PAUSED, "still paused after ticking")
	assert_eq(simulation.queue.get_index(), index, "program position is kept, not restarted at step 0")


func test_resume_continues_where_it_stopped() -> void:
	_start_square()
	run_for(simulation, 0.5)
	simulation.pause_queue()
	var index := simulation.queue.get_index()
	simulation.resume_queue()
	assert_true(simulation.queue.is_running(), "queue running again")
	assert_eq(simulation.queue.get_index(), index, "continues at the same command")


func test_emergency_stop_sticks() -> void:
	_start_square()
	run_for(simulation, 0.5)
	simulation.emergency_stop()
	var frozen := simulation.robot.snapshot_pose_deg()
	var index := simulation.queue.get_index()
	run_for(simulation, 1.0)
	assert_eq(simulation.robot.get_state_id(), &"fault", "still in fault")
	assert_eq(simulation.queue.get_status(), CommandQueue.Status.PAUSED, "queue stays paused")
	assert_eq(simulation.queue.get_index(), index, "queue did not advance behind the fault")
	assert_eq(simulation.robot.snapshot_pose_deg(), frozen, "arm did not move")


func test_reset_does_not_restart_the_queue() -> void:
	_start_square()
	run_for(simulation, 0.5)
	simulation.emergency_stop()
	simulation.reset_emergency_stop()
	run_for(simulation, 0.5)
	assert_eq(simulation.robot.get_state_id(), &"idle", "robot recovered")
	assert_eq(simulation.queue.get_status(), CommandQueue.Status.PAUSED, "queue still waits for an explicit resume")


func test_finished_program_does_not_loop_in_queue_mode() -> void:
	simulation.enqueue_program([{"type": "wait", "duration": 0.05}])
	simulation.start_queue()
	run_for(simulation, 1.0)
	assert_eq(simulation.queue.get_status(), CommandQueue.Status.FINISHED, "program finished")
	var started := EventCollector.new()
	simulation.queue.attach(started)
	run_for(simulation, 1.0)
	assert_false(started.has_event(&"command_started"), "nothing restarted by itself")


func test_run_replays_a_finished_program() -> void:
	simulation.enqueue_program([{"type": "wait", "duration": 0.05}])
	simulation.start_queue()
	run_for(simulation, 0.5)
	simulation.start_queue()
	assert_true(simulation.queue.is_running(), "Run starts a finished program again")
	assert_eq(simulation.queue.get_index(), 0, "from the first command")


func test_auto_cycle_loops_on_purpose() -> void:
	simulation.set_strategy(&"auto_cycle")
	run_for(simulation, 60.0)
	assert_true((simulation.strategy as AutoCycleStrategy).repetitions >= 2, "the automatic mode repeats the program")


func test_auto_cycle_respects_pause() -> void:
	simulation.set_strategy(&"auto_cycle")
	run_for(simulation, 1.0)
	simulation.pause_queue()
	var index := simulation.queue.get_index()
	run_for(simulation, 1.0)
	assert_eq(simulation.queue.get_status(), CommandQueue.Status.PAUSED, "auto mode does not override a pause")
	assert_eq(simulation.queue.get_index(), index, "position kept")


func test_switching_to_manual_pauses_the_queue() -> void:
	_start_square()
	run_for(simulation, 0.3)
	simulation.set_strategy(&"manual")
	assert_eq(simulation.queue.get_status(), CommandQueue.Status.PAUSED, "manual mode pauses the program")
	simulation.set_strategy(&"queue")
	assert_true(simulation.queue.is_running(), "entering queue mode resumes it")


func test_queue_mode_starts_commands_added_while_idle() -> void:
	simulation.set_strategy(&"queue")
	simulation.enqueue_dict({"type": "wait", "duration": 0.05})
	run_for(simulation, 0.5)
	assert_eq(simulation.queue.get_status(), CommandQueue.Status.FINISHED, "added command ran")


func test_fixed_timestep_is_independent_of_the_frame_rate() -> void:
	var smooth := make_simulation()
	var choppy := make_simulation()
	smooth.set_manual_joint(&"base", deg_to_rad(60.0))
	choppy.set_manual_joint(&"base", deg_to_rad(60.0))
	for i in 120:
		smooth.advance(1.0 / 120.0)
	for i in 30:
		choppy.advance(1.0 / 30.0)
	assert_almost_eq(smooth.time, choppy.time, "same simulated time", 0.01)
	assert_almost_eq(
		smooth.robot.get_joint_value_deg(&"base"),
		choppy.robot.get_joint_value_deg(&"base"),
		"same result at 120 and 30 frames per second",
		0.01
	)
	assert_eq(smooth.telemetry.sample_count, choppy.telemetry.sample_count, "telemetry samples per simulated second do not depend on the frame rate")


func test_long_stalls_are_clamped() -> void:
	var steps := simulation.advance(10.0)
	assert_true(steps <= int(Simulation.MAX_FRAME_TIME / Simulation.FIXED_DT) + 1, "a stall is not simulated in full")
