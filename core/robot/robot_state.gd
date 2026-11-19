## Shared base for the robot's states.
class_name RobotState
extends State

var robot: RobotModel


func _init(owner: RobotModel = null) -> void:
	robot = owner
