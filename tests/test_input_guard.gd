## Keyboard shortcuts must not fire while a text field has the focus.
##
## (Real focus needs a window, so these tests check the classification; the focus
## handling itself was verified in the running scene.)
class_name TestInputGuard
extends TestCase


func test_nothing_is_typed_without_a_viewport() -> void:
	assert_false(InputGuard.is_typing(null), "no viewport")
	assert_false(InputGuard.is_text_input(null), "no control")


func test_text_fields_count_as_typing() -> void:
	var line := LineEdit.new()
	var text := TextEdit.new()
	assert_true(InputGuard.is_text_input(line), "LineEdit")
	assert_true(InputGuard.is_text_input(text), "TextEdit")
	line.free()
	text.free()


func test_a_spin_box_counts_as_typing_through_its_line_edit() -> void:
	var box := SpinBox.new()
	assert_true(InputGuard.is_text_input(box.get_line_edit()), "the number field inside a SpinBox")
	box.free()


func test_other_controls_do_not_count() -> void:
	var button := Button.new()
	var slider := HSlider.new()
	var picker := OptionButton.new()
	assert_false(InputGuard.is_text_input(button), "Button")
	assert_false(InputGuard.is_text_input(slider), "slider")
	assert_false(InputGuard.is_text_input(picker), "drop-down")
	button.free()
	slider.free()
	picker.free()


func test_the_design_panel_fields_are_text_inputs() -> void:
	var panel := DesignPanel.new()
	panel.setup(make_simulation())
	assert_true(InputGuard.is_text_input(panel._joint_name), "joint name")
	assert_true(InputGuard.is_text_input(panel._joint_length.get_line_edit()), "link length")
	assert_true(InputGuard.is_text_input(panel._grip_name), "grip name")
	panel.free()
