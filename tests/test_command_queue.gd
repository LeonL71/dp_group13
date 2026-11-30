## Command queue behaviour and serialisation.
class_name TestCommandQueue
extends TestCase

const DEFINITION := {
	"id": "queue_bot",
	"home": {"base": 0.0},
	"joints": [
		{
			"id": "base",
			"name": "Base",
			"kind": "rotational",
			"axis": [0.0, 1.0, 0.0],
			"origin": [0.0, 0.0, 0.0],
			"min": -180.0,
			"max": 180.0,
			"max_speed": 180.0,
			"value": 0.0,
		}
	],
	"tools": [{"type": "gripper"}],
}

var robot: RobotModel
var registries: Registries


func before_each() -> void:
	registries = make_registries()
	robot = RobotModel.new()
	robot.configure(DEFINITION, registries)


func _queue() -> CommandQueue:
	return CommandQueue.new(registries)


func _joint_move(degrees: float) -> Command:
	return registries.command_from_dict({"type": "joint_move", "targets": {"base": degrees}})


func test_commands_run_in_order() -> void:
	var queue := _queue()
	queue.enqueue(_joint_move(45.0))
	queue.enqueue(_joint_move(90.0))
	queue.start()
	for i in 200:
		queue.tick(0.05, robot)
		robot.tick(0.05)
	assert_almost_eq(robot.get_joint_value_deg(&"base"), 90.0, "last command wins")
	assert_false(queue.is_running(), "queue finished")


func test_queue_reports_completion() -> void:
	var queue := _queue()
	var collector := EventCollector.new()
	queue.attach(collector)
	queue.enqueue(_joint_move(10.0))
	queue.start()
	for i in 100:
		queue.tick(0.05, robot)
		robot.tick(0.05)
	assert_true(collector.has_event(&"command_started"), "started event emitted")
	assert_true(collector.has_event(&"command_finished"), "finished event emitted")
	assert_true(collector.has_event(&"queue_finished"), "queue finished event emitted")


func test_skip_current_moves_to_next_command() -> void:
	var queue := _queue()
	queue.enqueue(_joint_move(90.0))
	queue.enqueue(_joint_move(20.0))
	queue.start()
	queue.tick(0.05, robot)
	queue.skip_current()
	queue.tick(0.05, robot)
	assert_eq(queue.get_index(), 1, "index advanced")
	queue.tick(0.05, robot)
	assert_almost_eq(float(robot.get_joint(&"base").target), deg_to_rad(20.0), "second command active")


func test_pause_and_resume() -> void:
	var queue := _queue()
	queue.enqueue(_joint_move(45.0))
	queue.start()
	queue.pause()
	queue.tick(0.05, robot)
	assert_almost_eq(robot.get_joint_value_deg(&"base"), 0.0, "paused queue does not execute")
	assert_eq(queue.get_status(), CommandQueue.Status.PAUSED, "status is paused")
	queue.resume()
	queue.tick(0.05, robot)
	assert_true(queue.get_current_command() != null, "resumed queue executes")


func test_serialisation_round_trip() -> void:
	var queue := _queue()
	queue.enqueue(_joint_move(30.0))
	queue.enqueue(registries.command_from_dict({"type": "wait", "duration": 0.5}))
	queue.enqueue(registries.command_from_dict({"type": "tool", "action": "close"}))
	var saved := queue.to_dict_array()

	var restored := _queue()
	restored.load_from_dict_array(saved)
	assert_eq(restored.size(), 3, "all commands restored")
	assert_eq(restored.get_command(0).type_id(), &"joint_move", "type preserved")
	assert_eq(restored.get_command(1).type_id(), &"wait", "wait preserved")
	assert_eq(restored.get_command(2).to_dict()["action"], "close", "tool action preserved")


func test_unknown_command_type_is_dropped() -> void:
	var queue := _queue()
	queue.load_from_dict_array([{"type": "does_not_exist"}])
	assert_eq(queue.size(), 0, "unknown commands are ignored")


func test_descriptions_mark_progress() -> void:
	var queue := _queue()
	queue.enqueue(_joint_move(10.0))
	queue.enqueue(_joint_move(20.0))
	queue.start()
	queue.tick(0.05, robot)
	var descriptions := queue.get_descriptions()
	assert_true(descriptions[0].begins_with("> "), "active command is marked")


func test_remove_at_keeps_index_consistent() -> void:
	var queue := _queue()
	queue.enqueue(_joint_move(10.0))
	queue.enqueue(_joint_move(20.0))
	queue.start()
	queue.tick(0.05, robot)
	queue.remove_at(1)
	assert_eq(queue.size(), 1, "command removed")
	assert_eq(queue.get_index(), 0, "index untouched when removing later command")



func test_status_lifecycle() -> void:
	var queue := _queue()
	assert_eq(queue.get_status(), CommandQueue.Status.IDLE, "idle initially")
	queue.enqueue(_joint_move(10.0))
	queue.start()
	assert_eq(queue.get_status(), CommandQueue.Status.RUNNING, "running after start")
	queue.pause()
	assert_eq(queue.get_status(), CommandQueue.Status.PAUSED, "paused")
	queue.resume()
	for i in 100:
		queue.tick(0.05, robot)
		robot.tick(0.05)
	assert_eq(queue.get_status(), CommandQueue.Status.FINISHED, "finished after the last command")
	assert_false(queue.is_running(), "not running once finished")


func test_pause_keeps_position_and_resume_continues() -> void:
	var queue := _queue()
	queue.enqueue(_joint_move(10.0))
	queue.enqueue(_joint_move(20.0))
	queue.start()
	for i in 100:
		queue.tick(0.05, robot)
		robot.tick(0.05)
		if queue.get_index() == 1:
			break
	queue.pause()
	var index := queue.get_index()
	for i in 50:
		queue.tick(0.05, robot)
	assert_eq(queue.get_index(), index, "a paused queue does not advance")
	queue.resume()
	assert_eq(queue.get_index(), index, "resume continues where it stopped")


func test_pause_is_ignored_unless_running() -> void:
	var queue := _queue()
	queue.enqueue(_joint_move(10.0))
	queue.pause()
	assert_eq(queue.get_status(), CommandQueue.Status.IDLE, "idle queue cannot be paused")
	queue.resume()
	assert_eq(queue.get_status(), CommandQueue.Status.IDLE, "idle queue cannot be resumed")


func test_load_drops_commands_that_do_not_fit_the_robot() -> void:
	var queue := _queue()
	var loaded := queue.load_from_dict_array([
		{"type": "joint_move", "targets": {"base": 10.0}},
		{"type": "joint_move", "targets": {"no_such_joint": 10.0}},
	], robot)
	assert_eq(loaded, 1, "only the valid command is kept")
	assert_eq(queue.size(), 1, "queue holds one command")
