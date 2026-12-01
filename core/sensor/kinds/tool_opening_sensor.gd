## How far the active tool is open: gripper fingers or vacuum level, 0..100 %.
class_name ToolOpeningSensor
extends Sensor


func type_id() -> StringName:
	return &"tool_opening"


func _build_channels(config: Dictionary) -> void:
	display_name = String(config.get("name", "Tool opening"))
	add_channel(&"tool.open", "tool open (%)")


func read() -> Dictionary:
	if robot == null:
		return {}
	var active_tool := robot.get_active_tool()
	var amount := active_tool.get_open_amount() if active_tool != null else 0.0
	return {&"tool.open": amount * 100.0}


func get_expected_range(_channel: StringName) -> Vector2:
	return Vector2(0.0, 100.0)
