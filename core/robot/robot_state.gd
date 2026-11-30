## Shared base for the robot's states.
class_name RobotState
extends State

var _robot_ref: WeakRef = null

## The robot this state belongs to (held weakly, the robot owns its states).
var robot: RobotModel:
	get:
		return _robot_ref.get_ref() if _robot_ref != null else null
	set(value):
		_robot_ref = weakref(value) if value != null else null


func _init(owner: RobotModel = null) -> void:
	robot = owner
