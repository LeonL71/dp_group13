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


func before_each() -> void:
	robot = RobotModel.new()
	robot.configure(DEFINITION)


func _joint_move(degrees: float) -> Command:
	var command := CommandLibrary.create(&"joint_move")
	command.configure({"targets": {"base": degrees}})
	return command


func test_commands_run_in_order() -> void:
	var queue := CommandQueue.new()
	queue.enqueue(_joint_move(45.0))
	queue.enqueue(_joint_move(90.0))
	queue.start()
	for i in 200:
		queue.tick(0.05, robot)
		robot.tick(0.05)
	assert_almost_eq(robot.get_joint_value_deg(&"base"), 90.0, "last command wins")
	assert_false(queue.is_running(), "queue finished")


func test_queue_reports_completion() -> void:
	var queue := CommandQueue.new()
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
	var queue := CommandQueue.new()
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
	var queue := CommandQueue.new()
	queue.enqueue(_joint_move(45.0))
	queue.start()
	queue.pause()
	queue.tick(0.05, robot)
	assert_almost_eq(robot.get_joint_value_deg(&"base"), 0.0, "paused queue does not execute")
	queue.start()
	queue.tick(0.05, robot)
	assert_true(queue.get_current_command() != null, "resumed queue executes")


func test_serialisation_round_trip() -> void:
	var queue := CommandQueue.new()
	queue.enqueue(_joint_move(30.0))
	queue.enqueue(CommandLibrary.from_dict({"type": "wait", "duration": 0.5}))
	queue.enqueue(CommandLibrary.from_dict({"type": "tool", "action": "close"}))
	var saved := queue.to_dict_array()

	var restored := CommandQueue.new()
	restored.load_from_dict_array(saved)
	assert_eq(restored.size(), 3, "all commands restored")
	assert_eq(restored.get_command(0).type_id(), &"joint_move", "type preserved")
	assert_eq(restored.get_command(1).type_id(), &"wait", "wait preserved")
	assert_eq(restored.get_command(2).to_dict()["action"], "close", "tool action preserved")


func test_unknown_command_type_is_dropped() -> void:
	var queue := CommandQueue.new()
	queue.load_from_dict_array([{"type": "does_not_exist"}])
	assert_eq(queue.size(), 0, "unknown commands are ignored")


func test_descriptions_mark_progress() -> void:
	var queue := CommandQueue.new()
	queue.enqueue(_joint_move(10.0))
	queue.enqueue(_joint_move(20.0))
	queue.start()
	queue.tick(0.05, robot)
	var descriptions := queue.get_descriptions()
	assert_true(descriptions[0].begins_with("> "), "active command is marked")


func test_remove_at_keeps_index_consistent() -> void:
	var queue := CommandQueue.new()
	queue.enqueue(_joint_move(10.0))
	queue.enqueue(_joint_move(20.0))
	queue.start()
	queue.tick(0.05, robot)
	queue.remove_at(1)
	assert_eq(queue.size(), 1, "command removed")
	assert_eq(queue.get_index(), 0, "index untouched when removing later command")

