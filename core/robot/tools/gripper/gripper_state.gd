## Shared behaviour for the gripper's states.
class_name GripperState
extends State

var gripper: GripperTool


func _init(owner: GripperTool = null) -> void:
	gripper = owner
