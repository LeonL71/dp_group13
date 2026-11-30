## Shared behaviour for the gripper's states.
class_name GripperState
extends State

var _gripper_ref: WeakRef = null

## The gripper this state belongs to (held weakly, the gripper owns the states).
var gripper: GripperTool:
	get:
		return _gripper_ref.get_ref() if _gripper_ref != null else null
	set(value):
		_gripper_ref = weakref(value) if value != null else null


func _init(owner: GripperTool = null) -> void:
	gripper = owner
