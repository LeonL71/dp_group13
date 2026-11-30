## Shared base for the suction cup's states.
class_name SuctionState
extends State

var _tool_ref: WeakRef = null

## The suction tool this state belongs to (held weakly, the tool owns the states).
var tool: SuctionTool:
	get:
		return _tool_ref.get_ref() if _tool_ref != null else null
	set(value):
		_tool_ref = weakref(value) if value != null else null


func _init(owner: SuctionTool = null) -> void:
	tool = owner
