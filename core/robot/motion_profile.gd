## Strategy pattern for joint interpolation.
##
## A profile turns a normalised step (0..1 of the remaining distance) into the
## fraction of that distance to travel this tick. Swapping the profile changes
## the motion feel of the arm without touching Joint or the view.
class_name MotionProfile
extends RefCounted


func type_id() -> StringName:
	return &"base"


func shape(fraction: float) -> float:
	return clampf(fraction, 0.0, 1.0)
