## Waits for a fixed time, e.g. to let a process finish before the next step.
class_name WaitCommand
extends Command

var duration := 1.0
var _elapsed := 0.0


func type_id() -> StringName:
	return &"wait"


func configure(config: Dictionary) -> void:
	duration = maxf(float(config.get("duration", 1.0)), 0.0)


func execute(_robot: RobotModel) -> void:
	_elapsed = 0.0


func update(delta: float, _robot: RobotModel) -> bool:
	_elapsed += delta
	return _elapsed >= duration


func describe() -> String:
	return "Wait %.2fs" % duration


func to_dict() -> Dictionary:
	return {"type": String(type_id()), "duration": duration}
