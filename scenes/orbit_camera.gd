## Orbit camera for inspecting the arm.
##
## Left/right mouse drag orbits, the wheel zooms. It only reads input, never the
## simulation, so it stays a pure view component.
class_name OrbitCamera
extends Camera3D

var target := Vector3(0.0, 0.40, 0.0)
var distance := 2.1
var yaw_degrees := 32.0
var pitch_degrees := -18.0
var min_distance := 0.7
var max_distance := 6.0

var _orbiting := false


func _ready() -> void:
	current = true
	_update_transform()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		match mouse_event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if mouse_event.pressed:
					distance = clampf(distance * 0.9, min_distance, max_distance)
					_update_transform()
			MOUSE_BUTTON_WHEEL_DOWN:
				if mouse_event.pressed:
					distance = clampf(distance * 1.1, min_distance, max_distance)
					_update_transform()
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				_orbiting = mouse_event.pressed
	elif event is InputEventMouseMotion and _orbiting:
		var motion := event as InputEventMouseMotion
		yaw_degrees = fposmod(yaw_degrees - motion.relative.x * 0.35, 360.0)
		pitch_degrees = clampf(pitch_degrees - motion.relative.y * 0.30, -84.0, 20.0)
		_update_transform()


func _update_transform() -> void:
	var yaw := deg_to_rad(yaw_degrees)
	var pitch := deg_to_rad(pitch_degrees)
	var offset := Vector3(cos(pitch) * sin(yaw), -sin(pitch), cos(pitch) * cos(yaw)) * distance
	look_at_from_position(target + offset, target, Vector3.UP)
