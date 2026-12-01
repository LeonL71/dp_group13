## View + Controller for the command queue, programs and telemetry export.
##
## The panel talks to the `Simulation` facade only. The command list is rebuilt
## when the simulation relays `queue_changed` (push); the cheap status line and the
## tool action picker follow the per-frame snapshot (poll). Reading and writing
## program and CSV files is delegated to the `io/` classes.
class_name QueuePanel
extends PanelContainer

var simulation: Simulation

var _list: ItemList
var _queue_status: Label
var _wait_spin: SpinBox
var _action_picker: OptionButton
var _action_ids: Array[StringName] = []
var _program_name: LineEdit
var _program_picker: OptionButton
var _program_ids: Array[String] = []
var _demo_picker: OptionButton
var _demo_ids: Array[StringName] = []
var _message: Label
var _list_dirty := true


func setup(sim: Simulation) -> void:
	simulation = sim
	_build()
	_refresh_program_list()
	simulation.attach(self)
	refresh(simulation.snapshot())


## Observer callback for the events the simulation relays from the queue.
func on_notify(event: StringName, _payload: Dictionary) -> void:
	match event:
		&"queue_changed":
			_list_dirty = true
		&"design_changed":
			_list_dirty = true
			_action_ids.clear()
			_refresh_program_list()
		&"queue_finished":
			if simulation.get_strategy_id() == &"queue":
				_notify("Queue finished.")


func _build() -> void:
	UITheme.apply_panel(self)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)

	column.add_child(UITheme.heading("Command queue"))
	_queue_status = UITheme.hint("empty")
	column.add_child(_queue_status)

	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(0, 190)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.allow_reselect = true
	UITheme.style_item_list(_list)
	column.add_child(_list)

	# --- Recording ----------------------------------------------------------
	column.add_child(UITheme.section("Record"))
	var record_row := HFlowContainer.new()
	record_row.add_theme_constant_override("h_separation", 6)
	record_row.add_theme_constant_override("v_separation", 6)

	var pose_button := UITheme.button("Add current pose")
	pose_button.pressed.connect(_on_add_pose)
	record_row.add_child(pose_button)

	_wait_spin = SpinBox.new()
	_wait_spin.min_value = 0.1
	_wait_spin.max_value = 10.0
	_wait_spin.step = 0.1
	_wait_spin.value = 0.5
	_wait_spin.suffix = "s"
	_wait_spin.custom_minimum_size.x = 92
	record_row.add_child(_wait_spin)

	var wait_button := UITheme.button("Add wait")
	wait_button.pressed.connect(_on_add_wait)
	record_row.add_child(wait_button)

	_action_picker = OptionButton.new()
	UITheme.style_option(_action_picker)
	_action_picker.custom_minimum_size.x = 130
	record_row.add_child(_action_picker)

	var action_button := UITheme.button("Add tool step")
	action_button.pressed.connect(_on_add_tool_action)
	record_row.add_child(action_button)
	column.add_child(record_row)

	# --- Playback -----------------------------------------------------------
	var playback_row := HFlowContainer.new()
	playback_row.add_theme_constant_override("h_separation", 6)
	playback_row.add_theme_constant_override("v_separation", 6)

	var run_button := UITheme.button("Run", UITheme.OK)
	run_button.pressed.connect(_on_run)
	var pause_button := UITheme.button("Pause", UITheme.ACCENT)
	pause_button.pressed.connect(_on_pause)
	var resume_button := UITheme.button("Resume", UITheme.OK)
	resume_button.pressed.connect(_on_resume)
	var skip_button := UITheme.button("Skip")
	skip_button.pressed.connect(_on_skip)
	var delete_button := UITheme.button("Delete")
	delete_button.pressed.connect(_on_delete)
	var clear_button := UITheme.button("Clear", UITheme.DANGER)
	clear_button.pressed.connect(_on_clear)
	for button in [run_button, pause_button, resume_button, skip_button, delete_button, clear_button]:
		playback_row.add_child(button)
	column.add_child(playback_row)
	column.add_child(UITheme.separator())

	# --- Programs -----------------------------------------------------------
	column.add_child(UITheme.section("Programs"))
	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 6)
	_program_name = LineEdit.new()
	UITheme.style_line_edit(_program_name)
	_program_name.text = "my_program"
	_program_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_row.add_child(_program_name)
	var save_button := UITheme.button("Save")
	save_button.pressed.connect(_on_save)
	save_row.add_child(save_button)
	column.add_child(save_row)

	var load_row := HBoxContainer.new()
	load_row.add_theme_constant_override("separation", 6)
	_program_picker = OptionButton.new()
	UITheme.style_option(_program_picker)
	_program_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_row.add_child(_program_picker)
	var load_button := UITheme.button("Load")
	load_button.pressed.connect(_on_load)
	load_row.add_child(load_button)
	column.add_child(load_row)

	var demo_row := HBoxContainer.new()
	demo_row.add_theme_constant_override("separation", 6)
	_demo_picker = OptionButton.new()
	UITheme.style_option(_demo_picker)
	_demo_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for program_id in simulation.demo_program_ids():
		_demo_picker.add_item(String(program_id).replace("_", " ").capitalize())
		_demo_ids.append(program_id)
	demo_row.add_child(_demo_picker)
	var demo_button := UITheme.button("Load demo")
	demo_button.pressed.connect(_on_load_demo)
	demo_row.add_child(demo_button)
	column.add_child(demo_row)

	var export_button := UITheme.button("Export telemetry CSV")
	export_button.pressed.connect(_on_export_csv)
	column.add_child(export_button)

	_message = UITheme.hint("")
	column.add_child(_message)
	column.add_child(UITheme.hint("Programs and CSV files are stored in user://programs"))


# --- View refresh -----------------------------------------------------------

func refresh(snap: SimulationSnapshot) -> void:
	if _list_dirty:
		_list_dirty = false
		_rebuild_list()
	var plural := "" if snap.queue_size == 1 else "s"
	_queue_status.text = "%d command%s · %s" % [snap.queue_size, plural, snap.queue_status_text]
	_sync_action_picker(snap)


func _rebuild_list() -> void:
	var lines := simulation.get_queue_lines()
	var selection := _list.get_selected_items()
	_list.clear()
	for line in lines:
		_list.add_item(line)
	if not selection.is_empty():
		var index: int = mini(selection[0], _list.item_count - 1)
		if index >= 0:
			_list.select(index)


func _sync_action_picker(snap: SimulationSnapshot) -> void:
	var ids: Array[StringName] = []
	for action in snap.tool_actions:
		ids.append(StringName(action.get("id", "")))
	if ids == _action_ids:
		return
	_action_ids = ids
	_action_picker.clear()
	for action in snap.tool_actions:
		_action_picker.add_item(String(action.get("label", "")))


func _refresh_program_list(preferred_name: String = "") -> void:
	# Keep the selection on the program the user is working with instead of
	# jumping back to whatever name sorts first.
	var keep_name := preferred_name
	if keep_name.is_empty() and _program_picker.selected >= 0 and \
			_program_picker.selected < _program_ids.size():
		keep_name = _program_ids[_program_picker.selected]
	_program_ids = ProgramStore.list_programs()
	_program_picker.clear()
	for program_name in _program_ids:
		_program_picker.add_item(program_name)
	if _program_ids.is_empty():
		_program_picker.add_item("no saved programs")
		_program_picker.disabled = true
	else:
		_program_picker.disabled = false
		_program_picker.select(maxi(_program_ids.find(keep_name), 0))


func _notify(text: String) -> void:
	_message.text = text


# --- Controller callbacks ---------------------------------------------------

func _on_add_pose() -> void:
	if simulation.enqueue_current_pose():
		_notify("Added the current arm pose to the queue.")


func _on_add_wait() -> void:
	if simulation.enqueue_dict({"type": "wait", "duration": _wait_spin.value}):
		_notify("Added a %.1fs wait." % _wait_spin.value)


func _on_add_tool_action() -> void:
	if _action_picker.selected < 0 or _action_picker.selected >= _action_ids.size():
		return
	var action := _action_ids[_action_picker.selected]
	if simulation.enqueue_dict({"type": "tool", "action": String(action)}):
		_notify("Added tool step '%s'." % String(action))


func _on_run() -> void:
	simulation.start_queue()
	_notify("Queue running in command-queue mode.")


func _on_pause() -> void:
	simulation.pause_queue()
	_notify("Queue paused.")


func _on_resume() -> void:
	simulation.resume_queue()
	_notify("Queue resumed.")


func _on_skip() -> void:
	simulation.skip_current_command()
	_notify("Skipped the active command.")


func _on_delete() -> void:
	var selected := _list.get_selected_items()
	if selected.is_empty():
		_notify("Select a command to delete.")
		return
	for index in range(selected.size() - 1, -1, -1):
		simulation.remove_command(selected[index])
	_notify("Removed %d command(s)." % selected.size())


func _on_clear() -> void:
	simulation.clear_queue()
	_notify("Queue cleared.")


func _on_save() -> void:
	var program_name := _program_name.text.strip_edges()
	if program_name.is_empty():
		_notify("Enter a program name first.")
		return
	var error := ProgramStore.save_program(program_name, simulation.export_program())
	if error == OK:
		_refresh_program_list(program_name)
		_notify("Saved '%s' to user://programs." % program_name)
	else:
		_notify("Saving failed (error %d)." % error)


func _on_load() -> void:
	var index := _program_picker.selected
	if index < 0 or index >= _program_ids.size():
		return
	var data := ProgramStore.load_program(ProgramStore.path_for(_program_ids[index]))
	if data.is_empty():
		_notify("Could not load that program.")
		return
	var loaded := simulation.load_program_data(data.get("commands", []))
	_notify("Loaded '%s' (%d commands)." % [_program_ids[index], loaded])


func _on_load_demo() -> void:
	var index := _demo_picker.selected
	if index < 0 or index >= _demo_ids.size():
		return
	var program := simulation.demo_program(_demo_ids[index])
	if program.is_empty():
		_notify("This demo cannot be planned for the current robot or workpiece position.")
		return
	var rejected := simulation.enqueue_program(program)
	if rejected == 0:
		_notify("Demo program added to the queue.")
	else:
		_notify("Demo added, %d step(s) do not apply to this robot." % rejected)


func _on_export_csv() -> void:
	var path := TelemetryExporter.write_csv(simulation.telemetry.to_csv())
	if path.is_empty():
		_notify("Could not write the CSV file.")
	else:
		_notify("Telemetry exported to %s" % path)
