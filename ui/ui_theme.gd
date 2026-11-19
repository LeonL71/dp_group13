## Shared look and feel for the simulation GUI.
##
## Centralising the styling keeps the panels free of layout noise and makes the
## view layer easy to restyle.
class_name UITheme
extends RefCounted

const BACKGROUND := Color(0.078, 0.088, 0.105, 0.97)
const PAPER := Color(0.90, 0.92, 0.95)
const MUTED := Color(0.60, 0.65, 0.70)
const ACCENT := Color(0.98, 0.72, 0.27)
const DANGER := Color(0.96, 0.45, 0.42)
const OK := Color(0.42, 0.84, 0.55)
const BORDER := Color(1.0, 1.0, 1.0, 0.09)

const BUTTON_BG := Color(0.155, 0.175, 0.215)
const BUTTON_HOVER := Color(0.22, 0.25, 0.31)
const BUTTON_PRESSED := Color(0.115, 0.13, 0.16)
const FIELD_BG := Color(0.115, 0.13, 0.155)


static func panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = BACKGROUND
	style.set_corner_radius_all(10)
	style.set_content_margin_all(14)
	style.border_color = BORDER
	style.set_border_width_all(1)
	return style


static func apply_panel(panel: PanelContainer) -> void:
	panel.add_theme_stylebox_override("panel", panel_style())


static func heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_color_override("font_color", PAPER)
	return label


static func section(text: String) -> Label:
	var label := Label.new()
	label.text = text.to_upper()
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", MUTED)
	return label


static func hint(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", MUTED)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


static func value_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", PAPER)
	return label


static func separator() -> HSeparator:
	var sep := HSeparator.new()
	sep.add_theme_constant_override("separation", 8)
	sep.add_theme_color_override("separator", Color(1.0, 1.0, 1.0, 0.08))
	return sep


static func button(text: String, accent: Color = Color.TRANSPARENT) -> Button:
	var box := Button.new()
	box.text = text
	box.add_theme_font_size_override("font_size", 13)
	box.custom_minimum_size.y = 28.0
	_style_button(box)
	var font_color := accent if accent != Color.TRANSPARENT else PAPER
	box.add_theme_color_override("font_color", font_color)
	box.add_theme_color_override("font_hover_color", font_color.lightened(0.18))
	box.add_theme_color_override("font_pressed_color", font_color)
	box.add_theme_color_override("font_focus_color", font_color)
	return box


static func style_option(option: OptionButton) -> void:
	option.add_theme_font_size_override("font_size", 13)
	option.custom_minimum_size.y = 28.0
	_style_button(option)
	option.add_theme_color_override("font_color", PAPER)
	option.add_theme_color_override("font_hover_color", PAPER)
	option.add_theme_color_override("font_pressed_color", PAPER)
	option.add_theme_color_override("font_focus_color", PAPER)


static func style_line_edit(edit: LineEdit) -> void:
	edit.add_theme_font_size_override("font_size", 13)
	edit.add_theme_stylebox_override("normal", _field_style(FIELD_BG))
	edit.add_theme_stylebox_override("focus", _field_style(BUTTON_HOVER))


static func style_item_list(list: ItemList) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = FIELD_BG
	style.set_corner_radius_all(6)
	style.set_content_margin_all(6)
	style.border_color = BORDER
	style.set_border_width_all(1)
	list.add_theme_stylebox_override("panel", style)
	var selected := StyleBoxFlat.new()
	selected.bg_color = Color(0.24, 0.30, 0.40)
	selected.set_corner_radius_all(4)
	selected.set_content_margin_all(4)
	list.add_theme_stylebox_override("selected", selected)
	list.add_theme_stylebox_override("selected_focus", selected)
	list.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	list.add_theme_color_override("font_color", PAPER)
	list.add_theme_color_override("font_selected_color", PAPER)
	list.add_theme_font_size_override("font_size", 13)


static func _style_button(control: Control) -> void:
	control.add_theme_stylebox_override("normal", _button_style(BUTTON_BG))
	control.add_theme_stylebox_override("hover", _button_style(BUTTON_HOVER))
	control.add_theme_stylebox_override("pressed", _button_style(BUTTON_PRESSED))
	control.add_theme_stylebox_override("disabled", _button_style(Color(0.13, 0.14, 0.16)))
	control.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


static func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(6)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	style.border_color = BORDER
	style.set_border_width_all(1)
	return style


static func _field_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(6)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	style.border_color = BORDER
	style.set_border_width_all(1)
	return style
