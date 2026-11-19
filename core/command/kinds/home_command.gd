## Sends the arm back to its configured home pose.
class_name HomeCommand
extends Command


func type_id() -> StringName:
	return &"home"


func execute(robot: RobotModel) -> void:
	robot.go_home()


func update(_delta: float, robot: RobotModel) -> bool:
	return not robot.is_moving() and robot.get_state_id() != &"homing"


func describe() -> String:
	return "Move home"


func to_dict() -> Dictionary:
	return {"type": String(type_id())}
