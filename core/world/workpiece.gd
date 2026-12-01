## A loose object (a cube) that the arm can pick up.
##
## Plain data: it knows its size and where it is, nothing about the robot that
## moves it. The `Workspace` decides when it is held, dropped or falling.
class_name Workpiece
extends RefCounted

var id: StringName = &"piece"
## Edge length of the cube in metres.
var size := 0.03
## Presentation colour as an HTML hex string; only the views read it.
var color := "e0a030"
## Centre of the cube in the robot's world frame.
var position := Vector3.ZERO
## Where `Workspace.reset_workpieces()` puts it back.
var home_position := Vector3.ZERO
var held := false


func _init(config: Dictionary = {}) -> void:
	id = StringName(config.get("id", id))
	size = float(config.get("size", size))
	color = String(config.get("color", color))


## Height of the centre while the cube rests on the floor.
func rest_height() -> float:
	return size * 0.5
