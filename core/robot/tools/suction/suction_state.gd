## Shared base for the suction cup's states.
class_name SuctionState
extends State

var tool: SuctionTool


func _init(owner: SuctionTool = null) -> void:
	tool = owner
