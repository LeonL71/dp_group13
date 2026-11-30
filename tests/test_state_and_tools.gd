## State pattern, tools and their state machines.
class_name TestStateAndTools
extends TestCase


func test_state_machine_transitions_and_callbacks() -> void:
	var machine := StateMachine.new()
	var idle := CountingState.new(&"idle")
	var moving := CountingState.new(&"moving")
	machine.add_state(idle)
	machine.add_state(moving)
	machine.start(&"idle")
	assert_eq(machine.get_current_id(), &"idle", "started in idle")

	assert_true(machine.transition_to(&"moving"), "transition accepted")
	assert_eq(idle.exits, 1, "previous state exited")
	assert_eq(moving.enters, 1, "next state entered")
	assert_false(machine.transition_to(&"moving"), "no transition to the same state")
	assert_false(machine.transition_to(&"unknown"), "unknown state rejected")


func test_state_machine_notifies_observers() -> void:
	var machine := StateMachine.new()
	var collector := EventCollector.new()
	machine.attach(collector)
	machine.add_state(CountingState.new(&"a"))
	machine.add_state(CountingState.new(&"b"))
	machine.start(&"a")
	machine.transition_to(&"b")
	assert_true(collector.has_event(&"state_changed"), "state_changed broadcast")
	assert_eq(collector.count(&"state_changed"), 1, "exactly one transition event")


func test_state_machine_updates_and_routes_events() -> void:
	var machine := StateMachine.new()
	var state := CountingState.new(&"only")
	machine.add_state(state)
	machine.start(&"only")
	machine.update(0.1)
	machine.update(0.1)
	machine.handle_event(&"ping")
	assert_eq(state.updates, 2, "update forwarded")
	assert_true(state.events.has(&"ping"), "event forwarded")


func test_gripper_opens_and_closes() -> void:
	var tool := make_registries().create_tool(&"gripper", null, {})
	assert_eq(tool.get_state_id(), &"open", "starts open")
	assert_true(tool.trigger(&"close"), "close accepted")
	assert_eq(tool.get_state_id(), &"closing", "transitional state entered")
	var guard := 0
	while tool.is_busy() and guard < 100:
		tool.update(0.1)
		guard += 1
	assert_eq(tool.get_state_id(), &"closed", "reached closed state")
	assert_almost_eq(tool.get_open_amount(), 0.0, "fingers closed")


func test_gripper_toggle_cycles() -> void:
	var tool := make_registries().create_tool(&"gripper", null, {})
	assert_true(tool.trigger(&"toggle"), "toggle closes an open gripper")
	for i in 50:
		tool.update(0.1)
	assert_eq(tool.get_state_id(), &"closed", "closed after toggle")
	assert_true(tool.trigger(&"toggle"), "toggle reopens")
	for i in 50:
		tool.update(0.1)
	assert_eq(tool.get_state_id(), &"open", "open again")


func test_second_grip_type_is_available_without_changing_the_gripper() -> void:
	assert_true(make_registries().tools.has_type(&"suction"), "suction tool discovered from its file")
	var tool := make_registries().create_tool(&"suction", null, {})
	assert_eq(tool.get_actions().size(), 3, "its own action list")
	assert_true(tool.trigger(&"on"), "vacuum on")
	for i in 50:
		tool.update(0.1)
	assert_eq(tool.get_state_id(), &"on", "vacuum reached on state")


func test_unknown_tool_falls_back_to_gripper() -> void:
	var tool := make_registries().create_tool(&"not_a_tool", null, {})
	assert_eq(tool.type_id(), &"gripper", "graceful fallback")


func test_robot_tool_selection() -> void:
	var robot := build_robot(&"dobot_magician")
	assert_eq(robot.tools.size(), 2, "both tools from the definition are mounted")
	assert_true(robot.select_tool_by_id(&"suction"), "select by id")
	assert_eq(robot.get_active_tool().type_id(), &"suction", "active tool switched")
	assert_false(robot.select_tool(99), "out of range selection rejected")


func test_status_text_is_provided_by_the_state() -> void:
	var tool := make_registries().create_tool(&"gripper", null, {})
	assert_eq(tool.get_status(), "gripper open", "open state words its status")
	tool.trigger(&"close")
	assert_eq(tool.get_status(), "closing...", "transitional state words its status")
	assert_true(tool.is_busy(), "transitional state is busy")
	for i in 50:
		tool.update(0.1)
	assert_eq(tool.get_status(), "gripper closed", "closed state words its status")
	assert_false(tool.is_busy(), "stable state is not busy")


func test_suction_transitions_report_busy() -> void:
	var tool := make_registries().create_tool(&"suction", null, {})
	assert_false(tool.is_busy(), "off is stable")
	tool.trigger(&"on")
	assert_true(tool.is_busy(), "spinning up is transitional")
	assert_eq(tool.get_status(), "changing vacuum...", "spinning up status")


func test_gripper_can_reverse_while_closing() -> void:
	var tool := make_registries().create_tool(&"gripper", null, {})
	tool.trigger(&"close")
	tool.update(0.05)
	assert_true(tool.trigger(&"open"), "open accepted while closing")
	assert_eq(tool.get_state_id(), &"opening", "reversed")


func test_state_machine_holds_its_context_weakly() -> void:
	var machine := StateMachine.new(RefCounted.new())
	assert_true(machine.context == null, "the context is referenced weakly")
