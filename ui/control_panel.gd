## View + Controller for manual control, the control strategy and the tool.
##
## Everything in here is derived from the model: joint sliders, tool buttons and
## the strategy list are built from the robot definition and the extension
## registry, so a new joint, tool or strategy appears here automatically.
class_name ControlPanel
extends PanelContainer

var simulation: Simulation
var _strategy_selector: OptionButton
var _strategy_ids: Array[StringName] = []
var _strategy_description: Label
var _joint_rows: Array[Dictionary] = []
var _tool_selector: OptionButton
var _tool_actions: HFlowContainer
var _tool_action_signature := ""
var _state_value: Label
var _tool_value: Label
var _mode_value: Label
var _notice: Label


func setup(sim: Simulation) -> void:
	simulation = sim
	_build()
	refresh()


func _build() -> void:
	UITheme.apply_panel(self)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 0)
	margin.add_theme_constant_override("margin_right", 0)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	column.add_child(UITheme.heading("Arm control"))
	column.add_child(UITheme.hint(simulation.robot.display_name))
	column.add_child(UITheme.separator())

	# --- Control strategy ---------------------------------------------------
	column.add_child(UITheme.section("Control strategy"))
	_strategy_selector = OptionButton.new()
	UITheme.style_option(_strategy_selector)
	_strategy_ids = StrategyLibrary.get_type_ids()
	for strategy_id in _strategy_ids:
		var probe := StrategyLibrary.create(strategy_id, simulation)
		_strategy_selector.add_item(probe.display_name)
	_strategy_selector.item_selected.connect(_on_strategy_selected)
	column.add_child(_strategy_selector)
	_strategy_description = UITheme.hint("")
	column.add_child(_strategy_description)
	column.add_child(UITheme.separator())

	# --- Joint sliders ------------------------------------------------------
	column.add_child(UITheme.section("Joints"))
	for joint in simulation.robot.joints:
		column.add_child(_build_joint_row(joint))
	column.add_child(UITheme.separator())

	# --- Tool ---------------------------------------------------------------
	column.add_child(UITheme.section("End effector"))
	_tool_selector = OptionButton.new()
	UITheme.style_option(_tool_selector)
	for tool in simulation.robot.tools:
		_tool_selector.add_item("%s (%s)" % [tool.display_name, String(tool.type_id())])
	_tool_selector.item_selected.connect(_on_tool_selected)
	column.add_child(_tool_selector)

	_tool_actions = HFlowContainer.new()
	_tool_actions.add_theme_constant_override("h_separation", 6)
	_tool_actions.add_theme_constant_override("v_separation", 6)
	column.add_child(_tool_actions)
	column.add_child(UITheme.separator())

	# --- Buttons ------------------------------------------------------------
	var buttons := HFlowContainer.new()
	buttons.add_theme_constant_override("h_separation", 6)
	buttons.add_theme_constant_override("v_separation", 6)
	var home_button := UITheme.button("Home")
	home_button.pressed.connect(func() -> void: simulation.home())
	var estop_button := UITheme.button("E-Stop", UITheme.DANGER)
	estop_button.pressed.connect(func() -> void: simulation.emergency_stop())
	var reset_button := UITheme.button("Reset", UITheme.OK)
	reset_button.pressed.connect(func() -> void: simulation.reset_emergency_stop())
	buttons.add_child(home_button)
	buttons.add_child(estop_button)
	buttons.add_child(reset_button)
	column.add_child(buttons)
	column.add_child(UITheme.separator())

	# --- Status -------------------------------------------------------------
	column.add_child(UITheme.section("Status"))
	_state_value = _add_status_row(column, "Robot state")
	_tool_value = _add_status_row(column, "Tool")
	_mode_value = _add_status_row(column, "Mode")

	_notice = UITheme.hint("")
	column.add_child(_notice)

	column.add_child(UITheme.hint(
		"Keyboard: Q/E base · W/S shoulder · A/D elbow · Z/X wrist · R/F tool rotation\n" +
		"G toggle tool · H home · P pause"
	))


func _build_joint_row(joint: Joint) -> Control:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 0)

	var header := HBoxContainer.new()
	var name_label := UITheme.value_label(joint.display_name)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var value := UITheme.value_label("0.0°")
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(name_label)
	header.add_child(value)
	row.add_child(header)

	var slider := HSlider.new()
	slider.min_value = rad_to_deg(joint.min_value)
	slider.max_value = rad_to_deg(joint.max_value)
	slider.step = 0.5
	slider.value = rad_to_deg(joint.value)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(_on_slider_changed.bind(joint.id))
	row.add_child(slider)

	_joint_rows.append({"joint": joint, "slider": slider, "label": value})
	return row


func _add_status_row(column: VBoxContainer, caption: String) -> Label:
	var row := HBoxContainer.new()
	var caption_label := UITheme.hint(caption)
	caption_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var value := UITheme.value_label("—")
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(caption_label)
	row.add_child(value)
	column.add_child(row)
	return value


# --- View refresh -----------------------------------------------------------

func refresh() -> void:
	var robot := simulation.robot
	for entry in _joint_rows:
		var joint: Joint = entry["joint"]
		var slider: HSlider = entry["slider"]
		# Do not fight the user while a slider is being dragged.
		if not slider.has_focus():
			slider.set_value_no_signal(rad_to_deg(joint.value))
		var label: Label = entry["label"]
		label.text = "%.1f°" % rad_to_deg(joint.value)
		label.add_theme_color_override("font_color", UITheme.ACCENT if joint.is_moving() else UITheme.PAPER)

	_state_value.text = String(robot.get_state_id()).capitalize()
	_state_value.add_theme_color_override(
		"font_color",
		UITheme.DANGER if robot.get_state_id() == &"fault" else UITheme.PAPER
	)

	var tool := robot.get_active_tool()
	if tool != null:
		_tool_value.text = tool.get_status()
	if _strategy_selector.selected >= 0:
		_mode_value.text = simulation.strategy.display_name if simulation.strategy != null else "—"

	_sync_strategy_selector()
	_sync_tool_selector()
	_sync_tool_actions()


func _sync_strategy_selector() -> void:
	var current_id := simulation.get_strategy_id()
	var index := _strategy_ids.find(current_id)
	if index >= 0 and _strategy_selector.selected != index:
		_strategy_selector.select(index)
	if simulation.strategy != null:
		_strategy_description.text = simulation.strategy.description


func _sync_tool_selector() -> void:
	if _tool_selector.selected != simulation.robot.active_tool_index:
		_tool_selector.select(simulation.robot.active_tool_index)


func _sync_tool_actions() -> void:
	var tool := simulation.robot.get_active_tool()
	if tool == null:
		return
	var signature := String(tool.type_id())
	for action in tool.get_actions():
		signature += "|" + String(action.get("id", ""))
	if signature == _tool_action_signature:
		return
	_tool_action_signature = signature
	for child in _tool_actions.get_children():
		child.queue_free()
	for action in tool.get_actions():
		var action_id := StringName(action.get("id", ""))
		var button := UITheme.button(String(action.get("label", String(action_id))))
		button.pressed.connect(_on_tool_action.bind(action_id))
		_tool_actions.add_child(button)


func set_notice(text: String) -> void:
	if _notice != null:
		_notice.text = text


# --- Controller callbacks ---------------------------------------------------

func _on_slider_changed(value: float, joint_id: StringName) -> void:
	if simulation.allows_manual_input():
		simulation.set_manual_joint(joint_id, deg_to_rad(value))
	else:
		set_notice("Switch to manual control to move the joints directly.")


func _on_strategy_selected(index: int) -> void:
	if index < 0 or index >= _strategy_ids.size():
		return
	simulation.set_strategy(_strategy_ids[index])
	_tool_action_signature = ""


func _on_tool_selected(index: int) -> void:
	simulation.select_tool(index)
	_tool_action_signature = ""


func _on_tool_action(action_id: StringName) -> void:
	if not simulation.trigger_tool_action(action_id):
		set_notice("The tool is currently driven by the command queue.")
	else:
		set_notice("")
