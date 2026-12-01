## View + Controller for changing the robot while the program runs: add a joint
## anywhere in the chain, add a sensor, add a grip, and save the design.
##
## The panel only collects numbers and names. It hands them to the `Simulation`
## facade (which validates them with `RobotDesigner`), shows the error text if there
## is one, and rebuilds its pick lists when the simulation reports `design_changed`.
## Saving and restoring go through `io/DesignStore` and `io/RobotLoader`.
class_name DesignPanel
extends PanelContainer

const KIND_IDS := ["rotational", "prismatic"]
const AXES := [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]]

var simulation: Simulation

var _pages: Array[Control] = []
var _page_picker: OptionButton
var _message: Label

# joint page
var _joint_name: LineEdit
var _joint_kind: OptionButton
var _joint_axis: OptionButton
var _joint_after: OptionButton
var _joint_length: SpinBox
var _joint_min: SpinBox
var _joint_max: SpinBox
var _joint_speed: SpinBox
var _joint_unit_labels: Array[Label] = []

# sensor page
var _sensor_type: OptionButton
var _sensor_types: Array[Dictionary] = []
var _sensor_joint: OptionButton
var _sensor_name: LineEdit

# grip page
var _grip_type: OptionButton
var _grip_types: Array[StringName] = []
var _grip_name: LineEdit
var _grip_speed: SpinBox


func setup(sim: Simulation) -> void:
	simulation = sim
	_build()
	_refresh_lists()
	simulation.attach(self)


func on_notify(event: StringName, _payload: Dictionary) -> void:
	if event == &"design_changed":
		_refresh_lists()


func _build() -> void:
	UITheme.apply_panel(self)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)

	column.add_child(UITheme.heading("Design the robot"))
	column.add_child(UITheme.hint(
		"Changes are applied at once. The pose, the queue and the cube are kept; the arm " +
		"switches to manual mode."))

	_page_picker = OptionButton.new()
	UITheme.style_option(_page_picker)
	for title in ["Add a joint", "Add a sensor", "Add a grip", "Save / restore design"]:
		_page_picker.add_item(title)
	_page_picker.item_selected.connect(_on_page_selected)
	column.add_child(_page_picker)
	column.add_child(UITheme.separator())

	_pages = [_build_joint_page(), _build_sensor_page(), _build_grip_page(), _build_file_page()]
	for page in _pages:
		column.add_child(page)
	_on_page_selected(0)

	_message = UITheme.hint("")
	column.add_child(_message)


# --- Pages ------------------------------------------------------------------

func _build_joint_page() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)

	_joint_name = LineEdit.new()
	UITheme.style_line_edit(_joint_name)
	_joint_name.placeholder_text = "e.g. Wrist roll"
	page.add_child(_row("Name", _joint_name))

	_joint_kind = OptionButton.new()
	UITheme.style_option(_joint_kind)
	_joint_kind.add_item("Rotational (turns)")
	_joint_kind.add_item("Prismatic (slides)")
	_joint_kind.item_selected.connect(_on_kind_selected)
	page.add_child(_row("Kind", _joint_kind))

	_joint_axis = OptionButton.new()
	UITheme.style_option(_joint_axis)
	_joint_axis.add_item("X axis")
	_joint_axis.add_item("Y axis (along the link)")
	_joint_axis.add_item("Z axis")
	_joint_axis.select(2)
	page.add_child(_row("Axis", _joint_axis))

	_joint_after = OptionButton.new()
	UITheme.style_option(_joint_after)
	page.add_child(_row("Insert after", _joint_after))

	_joint_length = _spin(0.0, 500.0, 5.0, 0.0)
	page.add_child(_row("Link length (mm)", _joint_length))
	_joint_min = _spin(-360.0, 1000.0, 1.0, -90.0)
	page.add_child(_row("Lower limit", _joint_min, true))
	_joint_max = _spin(-360.0, 1000.0, 1.0, 90.0)
	page.add_child(_row("Upper limit", _joint_max, true))
	_joint_speed = _spin(1.0, 1000.0, 1.0, 90.0)
	page.add_child(_row("Max speed (per s)", _joint_speed, true))

	var add_button := UITheme.button("Add joint", UITheme.OK)
	add_button.pressed.connect(_on_add_joint)
	page.add_child(add_button)
	page.add_child(UITheme.hint(
		"The link length is the distance from the previous joint. A rod is drawn for it " +
		"and the joint gets its own slider."))
	return page


func _build_sensor_page() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)

	_sensor_type = OptionButton.new()
	UITheme.style_option(_sensor_type)
	_sensor_type.item_selected.connect(func(_index: int) -> void: _sync_sensor_joint())
	page.add_child(_row("Sensor type", _sensor_type))

	_sensor_joint = OptionButton.new()
	UITheme.style_option(_sensor_joint)
	page.add_child(_row("Joint", _sensor_joint))

	_sensor_name = LineEdit.new()
	UITheme.style_line_edit(_sensor_name)
	_sensor_name.placeholder_text = "optional"
	page.add_child(_row("Name", _sensor_name))

	var add_button := UITheme.button("Add sensor", UITheme.OK)
	add_button.pressed.connect(_on_add_sensor)
	page.add_child(add_button)
	page.add_child(UITheme.hint("The new channels appear in the telemetry graph and the CSV export."))
	return page


func _build_grip_page() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)

	_grip_type = OptionButton.new()
	UITheme.style_option(_grip_type)
	page.add_child(_row("Grip type", _grip_type))

	_grip_name = LineEdit.new()
	UITheme.style_line_edit(_grip_name)
	_grip_name.placeholder_text = "e.g. Fast gripper"
	page.add_child(_row("Name", _grip_name))

	_grip_speed = _spin(0.5, 20.0, 0.5, 3.0)
	page.add_child(_row("Speed", _grip_speed))

	var add_button := UITheme.button("Add grip", UITheme.OK)
	add_button.pressed.connect(_on_add_grip)
	page.add_child(add_button)
	page.add_child(UITheme.hint("Select it in the End effector list of the control panel."))
	return page


func _build_file_page() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	var save_button := UITheme.button("Save this design", UITheme.OK)
	save_button.pressed.connect(_on_save)
	page.add_child(save_button)
	var restore_button := UITheme.button("Restore the original design", UITheme.DANGER)
	restore_button.pressed.connect(_on_restore)
	page.add_child(restore_button)
	page.add_child(UITheme.hint(
		"A saved design is loaded again the next time the app starts (user://designs). " +
		"Restoring deletes it and goes back to the robot in data/robots."))
	return page


# --- Lists ------------------------------------------------------------------

func _refresh_lists() -> void:
	var joints := simulation.spec.joints

	_joint_after.clear()
	_joint_after.add_item("(at the base)")
	for joint in joints:
		_joint_after.add_item(String(joint["name"]))
	_joint_after.select(joints.size())

	_sensor_joint.clear()
	_sensor_joint.add_item("All joints")
	for joint in joints:
		_sensor_joint.add_item(String(joint["name"]))

	var keep_sensor := _sensor_type.selected
	_sensor_type.clear()
	_sensor_types = simulation.sensor_type_infos()
	for info in _sensor_types:
		_sensor_type.add_item(String(info["id"]).replace("_", " ").capitalize())
	if not _sensor_types.is_empty():
		_sensor_type.select(clampi(keep_sensor, 0, _sensor_types.size() - 1))
	_sync_sensor_joint()

	var keep_grip := _grip_type.selected
	_grip_type.clear()
	_grip_types = simulation.tool_type_ids()
	for type_id in _grip_types:
		_grip_type.add_item(String(type_id).capitalize())
	if not _grip_types.is_empty():
		_grip_type.select(clampi(keep_grip, 0, _grip_types.size() - 1))


func _sync_sensor_joint() -> void:
	var index := _sensor_type.selected
	var accepts := index >= 0 and index < _sensor_types.size() and bool(_sensor_types[index]["joint_filter"])
	_sensor_joint.disabled = not accepts
	if not accepts:
		_sensor_joint.select(0)


# --- Controller callbacks ---------------------------------------------------

func _on_page_selected(index: int) -> void:
	for i in _pages.size():
		_pages[i].visible = i == index
	_page_picker.select(index)
	_say("")


func _on_kind_selected(index: int) -> void:
	var prismatic := index == 1
	_joint_min.value = -50.0 if prismatic else -90.0
	_joint_max.value = 50.0 if prismatic else 90.0
	_joint_speed.value = 50.0 if prismatic else 90.0
	for label in _joint_unit_labels:
		label.text = "mm" if prismatic else "°"


func _on_add_joint() -> void:
	var kind: String = KIND_IDS[_joint_kind.selected]
	var length := _joint_length.value / 1000.0
	var config := {
		"name": _joint_name.text,
		"kind": kind,
		"axis": AXES[_joint_axis.selected],
		"origin": [0.0, length, 0.0],
		"min": _joint_min.value,
		"max": _joint_max.value,
		"max_speed": _joint_speed.value,
	}
	var error := simulation.add_joint(config, _joint_after.selected)
	if error.is_empty():
		_joint_name.text = ""
		_say("Joint added.", true)
	else:
		_say(error, false)


func _on_add_sensor() -> void:
	var index := _sensor_type.selected
	if index < 0 or index >= _sensor_types.size():
		return
	var config := {"type": _sensor_types[index]["id"], "name": _sensor_name.text}
	if not _sensor_joint.disabled and _sensor_joint.selected > 0:
		config["joint"] = simulation.spec.joints[_sensor_joint.selected - 1]["id"]
	var error := simulation.add_sensor(config)
	if error.is_empty():
		_sensor_name.text = ""
		_say("Sensor added.", true)
	else:
		_say(error, false)


func _on_add_grip() -> void:
	var index := _grip_type.selected
	if index < 0 or index >= _grip_types.size():
		return
	var error := simulation.add_tool({
		"type": _grip_types[index],
		"name": _grip_name.text,
		"speed": _grip_speed.value,
	})
	if error.is_empty():
		_grip_name.text = ""
		_say("Grip added.", true)
	else:
		_say(error, false)


func _on_save() -> void:
	var error := DesignStore.save_design(simulation.get_definition())
	if error == OK:
		_say("Design saved to user://designs.", true)
	else:
		_say("Saving failed (error %d)." % error, false)


func _on_restore() -> void:
	var robot_id := StringName(simulation.get_definition().get("id", ""))
	var original := RobotLoader.load_definition(robot_id)
	if original.is_empty():
		_say("The original robot definition could not be loaded.", false)
		return
	DesignStore.delete_design(robot_id)
	simulation.apply_design(original)
	_say("Original design restored.", true)


# --- Small widgets ----------------------------------------------------------

func _row(caption: String, control: Control, with_unit: bool = false) -> Control:
	var row := HBoxContainer.new()
	var label := UITheme.hint(caption)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.custom_minimum_size.x = 190
	row.add_child(control)
	if with_unit:
		var unit := UITheme.hint("°")
		unit.custom_minimum_size.x = 18
		_joint_unit_labels.append(unit)
		row.add_child(unit)
	return row


func _spin(minimum: float, maximum: float, step: float, initial: float) -> SpinBox:
	var box := SpinBox.new()
	box.min_value = minimum
	box.max_value = maximum
	box.step = step
	box.value = initial
	UITheme.style_line_edit(box.get_line_edit())
	return box


func _say(text: String, good: bool = false) -> void:
	if _message == null:
		return
	_message.text = text
	_message.add_theme_color_override("font_color", UITheme.OK if good else UITheme.DANGER)
