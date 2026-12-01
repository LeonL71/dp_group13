## A single degree of freedom of the robot.
##
## A joint owns a value (angle in radians or displacement in metres), a target
## and the motion limits. The joint is pure data + arithmetic; it knows nothing
## about how it is drawn (presentation data stays in the robot definition and is
## read by the views through `RobotSpec`).
class_name Joint
extends RefCounted

enum Kind { ROTATIONAL, PRISMATIC }

const KIND_ROTATIONAL_TEXT := "rotational"
const KIND_PRISMATIC_TEXT := "prismatic"

var id: StringName
var display_name: String
var kind: int = Kind.ROTATIONAL
## Rotation / translation axis in the joint's parent frame.
var axis := Vector3.UP
## Position of the joint's frame relative to the previous joint's frame.
var origin := Vector3.ZERO
var min_value := -PI
var max_value := PI
## Maximum speed in rad/s (rotational) or m/s (prismatic).
var max_speed := 1.5

var value := 0.0
var target := 0.0
## Motion profile used to shape the interpolation towards `target`.
var profile: MotionProfile = LinearProfile.new()


func _init(config: Dictionary = {}) -> void:
	apply_config(config)


func apply_config(config: Dictionary) -> void:
	id = StringName(config.get("id", id))
	display_name = String(config.get("name", String(id)))
	var kind_text := String(config.get("kind", KIND_ROTATIONAL_TEXT))
	kind = Kind.PRISMATIC if kind_text == KIND_PRISMATIC_TEXT else Kind.ROTATIONAL
	axis = _vec3(config.get("axis", [0.0, 1.0, 0.0])).normalized()
	origin = _vec3(config.get("origin", [0.0, 0.0, 0.0]))
	min_value = float(config.get("min", -PI))
	max_value = float(config.get("max", PI))
	max_speed = float(config.get("max_speed", 1.5))
	value = clampf(float(config.get("value", 0.0)), min_value, max_value)
	target = value


## Factor from the internal value (radians / metres) to what people see and type:
## degrees for rotational joints, millimetres for prismatic ones.
func display_scale() -> float:
	return 1000.0 if kind == Kind.PRISMATIC else rad_to_deg(1.0)


## "°" or " mm".
func unit_label() -> String:
	return " mm" if kind == Kind.PRISMATIC else "°"


func to_display(internal_value: float) -> float:
	return internal_value * display_scale()


func from_display(display_value: float) -> float:
	return display_value / display_scale()


## True when the joint still has to travel towards its target.
func is_moving() -> bool:
	return absf(target - value) > 0.0001


## Sets the target, clamped to the configured limits.
func set_target(new_target: float) -> void:
	target = clampf(new_target, min_value, max_value)


## Moves the joint towards its target for `delta` seconds.
## Returns true when the joint changed its value this tick.
func advance(delta: float) -> bool:
	if delta <= 0.0 or not is_moving():
		value = target if not is_moving() else value
		return false

	var distance := target - value
	var step := max_speed * delta
	if absf(distance) <= step:
		value = target
		return true

	var eased := profile.shape(clampf(step / absf(distance), 0.0, 1.0))
	value += signf(distance) * absf(distance) * eased
	return true


## Jumps to a value without any speed limiting (used when loading a program).
func snap_to(new_value: float) -> void:
	value = clampf(new_value, min_value, max_value)
	target = value


## Value normalised to 0..1, useful for UI sliders.
func get_normalised() -> float:
	if is_equal_approx(min_value, max_value):
		return 0.0
	return (value - min_value) / (max_value - min_value)


## Transform of this joint's frame relative to the previous joint's frame.
## Rotational joints rotate around `axis` at `origin`, prismatic joints slide
## along `axis`.
func get_local_transform() -> Transform3D:
	return local_transform_at(value)


## The same for any value (the inverse kinematics tries poses without moving the joint).
func local_transform_at(at_value: float) -> Transform3D:
	if kind == Kind.PRISMATIC:
		return Transform3D(Basis(), origin + axis * at_value)
	return Transform3D(Basis(), origin) * Transform3D(Basis(axis, at_value), Vector3.ZERO)


func _vec3(raw: Variant) -> Vector3:
	if raw is Vector3:
		return raw
	if raw is Array and (raw as Array).size() >= 3:
		return Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
	return Vector3.ZERO
