## Strategy pattern: decides how the arm is driven on every tick.
##
## * manual    - the user/gui owns the joint targets
## * queued    - the command queue is executed
## * auto      - the simulation generates and executes programs by itself
class_name ControlStrategy
extends RefCounted

var simulation: Simulation = null
var display_name := "Strategy"
var description := ""


func type_id() -> StringName:
	return &"strategy"


func configure(sim: Simulation) -> void:
	simulation = sim


func on_enter() -> void:
	pass


func on_exit() -> void:
	pass


func update(_delta: float) -> void:
	pass


## True when the GUI and keyboard may set joint targets directly.
func allows_manual_input() -> bool:
	return false
