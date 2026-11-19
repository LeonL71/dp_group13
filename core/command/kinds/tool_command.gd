## Triggers an action of the active tool ("open", "close", "toggle", ...).
class_name ToolCommand
extends Command

var action: StringName = &"toggle"


func type_id() -> StringName:
	return &"tool"


func configure(config: Dictionary) -> void:
	action = StringName(config.get("action", &"toggle"))


func execute(robot: RobotModel) -> void:
	var tool := robot.get_active_tool()
	if tool != null:
		tool.trigger(action)


func update(_delta: float, robot: RobotModel) -> bool:
	var tool := robot.get_active_tool()
	return tool == null or not tool.is_busy()


func describe() -> String:
	return "%s %s" % [String(action).capitalize(), "tool"]


func to_dict() -> Dictionary:
	return {"type": String(type_id()), "action": String(action)}
