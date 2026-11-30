## Smoothstep interpolation: eases in and out, softer for a heavy robotic arm.
class_name SmoothstepProfile
extends MotionProfile


func type_id() -> StringName:
	return &"smoothstep"


func shape(fraction: float) -> float:
	var t := clampf(fraction, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
