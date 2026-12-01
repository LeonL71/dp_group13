## Strategy pattern: decides how the arm is driven on every tick.
##
## * manual    - the user/gui owns the joint targets
## * queued    - the command queue is executed
## * auto      - the simulation generates and executes programs by itself
##
## Strategies receive a `ControlContext` (robot + queue), not the whole
## `Simulation`. The client (the GUI) picks the strategy; strategies never switch
## to another one themselves - that is what separates this from the State pattern.
class_name ControlStrategy
extends RefCounted

var context: ControlContext = null
var display_name := "Strategy"
var description := ""


func type_id() -> StringName:
	return &"strategy"


func configure(control_context: ControlContext) -> void:
	context = control_context


func on_enter() -> void:
	pass


func on_exit() -> void:
	pass


func update(_delta: float) -> void:
	pass


## True when the GUI and keyboard may set joint targets directly.
## A short remark for the GUI when the strategy can not do its job ("" = all fine).
func status_note() -> String:
	return ""


func allows_manual_input() -> bool:
	return false
