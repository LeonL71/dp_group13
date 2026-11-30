## The narrow view of the simulation that control strategies work with.
##
## A strategy only needs to drive the robot and run the command queue. Handing it
## this small object instead of the whole `Simulation` keeps the strategies
## decoupled from the facade that owns them (interface segregation).
class_name ControlContext
extends RefCounted

var robot: RobotModel = null
var queue: CommandQueue = null


func _init(controlled_robot: RobotModel = null, command_queue: CommandQueue = null) -> void:
	robot = controlled_robot
	queue = command_queue
