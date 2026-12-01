## View + Controller for manual control, the control strategy and the tool.
##
## Everything in here is derived from the model's `RobotSpec` (static: joint
## sliders, tool and strategy lists are built from it, so a new joint, tool or
## strategy appears automatically) and from the per-frame `SimulationSnapshot`
## (dynamic values). Input goes back to the `Simulation` facade; the panel never
## sees a joint, a tool or a strategy object.
class_name ControlPanel
extends PanelContainer

var simulation: Simulation
var _spec: RobotSpec
var _strategy_selector: OptionButton
var _strategy_ids: Array[StringName] = []
var _strategy_description: Label
## One entry per joint, in chain order: {slider: HSlider, label: Label}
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
	_spec = sim.spec
	_build()
	simulation.attach(self)
	refresh(simulation.snapshot())


## Observer callback: a stale hint disappears when the control mode changes.
func on_notify(event: StringName, _payload: Dictionary) -> void:
	match event:
		&"design_changed":
			_rebuild()
		&"strategy_changed":
			set_notice("")
		&"piece_grabbed":
			set_notice("Picked up the %s." % _payload.get("id", "piece"))
		&"piece_released":
			set_notice("Released the %s." % _payload.get("id", "piece"))


## The robot was redesigned (joint, sensor or grip added): build everything again
## from the new spec.
func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_spec = simulation.spec
	_joint_rows.clear()
	_strategy_ids.clear()
	_tool_action_signature = ""
	_build()
	refresh(simulation.snapshot())
	set_notice("Design updated.")


func _build() -> void:
	UITheme.apply_panel(self)

	# Many joints can make the column taller than the window, so it scrolls.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 0)
	margin.add_theme_constant_override("margin_right", 12)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	column.add_child(UITheme.heading("Arm control"))
	column.add_child(UITheme.hint(_spec.robot_name))
	column.add_child(UITheme.separator())

	# --- Control strategy ---------------------------------------------------
	column.add_child(UITheme.section("Control strategy"))
	_strategy_selector = OptionButton.new()
	UITheme.style_option(_strategy_selector)
	for info in _spec.strategies:
		_strategy_ids.append(info["id"])
		_strategy_selector.add_item(String(info["name"]))
	_strategy_selector.item_selected.connect(_on_strategy_selected)
	column.add_child(_strategy_selector)
	_strategy_description = UITheme.hint("")
	column.add_child(_strategy_description)
	column.add_child(UITheme.separator())

	# --- Joint sliders ------------------------------------------------------
	column.add_child(UITheme.section("Joints"))
	for joint in _spec.joints:
		column.add_child(_build_joint_row(joint))
	column.add_child(UITheme.separator())

	# --- Tool ---------------------------------------------------------------
	column.add_child(UITheme.section("End effector"))
	_tool_selector = OptionButton.new()
	UITheme.style_option(_tool_selector)
	for tool_info in _spec.tools:
		_tool_selector.add_item("%s (%s)" % [tool_info["name"], String(tool_info["type"])])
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
	var objects_button := UITheme.button("Reset objects")
	objects_button.pressed.connect(func() -> void: simulation.reset_workpieces())
	buttons.add_child(objects_button)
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
		"G toggle tool · H home · P pause · T reset objects"
	))


func _build_joint_row(joint: Dictionary) -> Control:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 0)

	var header := HBoxContainer.new()
	var name_label := UITheme.value_label(String(joint["name"]))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var value := UITheme.value_label("0.0")
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(name_label)
	header.add_child(value)
	row.add_child(header)

	var slider := HSlider.new()
	slider.min_value = float(joint["min"])
	slider.max_value = float(joint["max"])
	slider.step = 0.5
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(_on_slider_changed.bind(joint["id"]))
	row.add_child(slider)

	_joint_rows.append({"slider": slider, "label": value})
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

func refresh(snap: SimulationSnapshot) -> void:
	for i in mini(_joint_rows.size(), snap.joint_values.size()):
		var entry := _joint_rows[i]
		var slider: HSlider = entry["slider"]
		var shown := snap.joint_values[i]
		# Do not fight the user while a slider is being dragged.
		if not slider.has_focus():
			slider.set_value_no_signal(shown)
		var label: Label = entry["label"]
		label.text = "%.1f%s" % [shown, snap.joint_units[i]]
		label.add_theme_color_override("font_color", UITheme.ACCENT if snap.joint_moving[i] else UITheme.PAPER)

	_state_value.text = snap.robot_state_text
	_state_value.add_theme_color_override("font_color", UITheme.DANGER if snap.robot_frozen else UITheme.PAPER)
	_tool_value.text = snap.tool_status
	_mode_value.text = snap.strategy_name if not snap.strategy_name.is_empty() else "—"

	_sync_strategy_selector(snap)
	_sync_tool_selector(snap)
	_sync_tool_actions(snap)


func _sync_strategy_selector(snap: SimulationSnapshot) -> void:
	var index := _strategy_ids.find(snap.strategy_id)
	if index >= 0 and _strategy_selector.selected != index:
		_strategy_selector.select(index)
	_strategy_description.text = snap.strategy_description
	if not snap.strategy_note.is_empty():
		_strategy_description.text += "\n" + snap.strategy_note


func _sync_tool_selector(snap: SimulationSnapshot) -> void:
	if _tool_selector.selected != snap.active_tool_index:
		_tool_selector.select(snap.active_tool_index)


func _sync_tool_actions(snap: SimulationSnapshot) -> void:
	var signature := String(snap.tool_type)
	for action in snap.tool_actions:
		signature += "|" + String(action.get("id", ""))
	if signature == _tool_action_signature:
		return
	_tool_action_signature = signature
	for child in _tool_actions.get_children():
		child.queue_free()
	for action in snap.tool_actions:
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
		simulation.set_manual_joint_display(joint_id, value)
	else:
		set_notice("Switch to manual control to move the joints directly.")


func _on_strategy_selected(index: int) -> void:
	if index < 0 or index >= _strategy_ids.size():
		return
	simulation.set_strategy(_strategy_ids[index])


func _on_tool_selected(index: int) -> void:
	simulation.select_tool(index)
	_tool_action_signature = ""


func _on_tool_action(action_id: StringName) -> void:
	if not simulation.trigger_tool_action(action_id):
		set_notice("The tool is currently driven by the command queue.")
	else:
		set_notice("")
