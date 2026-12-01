## Tells the keyboard shortcuts of the 3D scene when the user is typing.
##
## `scenes/main.gd` reads the keyboard directly (Q/E/W/S... move joints, H, G, P, T
## and 1-4 are shortcuts). While a text field has the focus - the name of a joint in
## the design panel, a number box, the program name - those keys belong to the field
## and must not also drive the robot.
class_name InputGuard
extends RefCounted


## True while a text field (a LineEdit, also inside a SpinBox, or a TextEdit) has the focus.
static func is_typing(viewport: Viewport) -> bool:
	if viewport == null:
		return false
	return is_text_input(viewport.gui_get_focus_owner())


## True for controls the user types text or numbers into.
static func is_text_input(control: Control) -> bool:
	return control is LineEdit or control is TextEdit
