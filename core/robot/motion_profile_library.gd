## Registry of the motion profiles that can be attached to a joint.
##
## Profiles are looked up by id (see `data/robots/*.json`), so a robot design can
## choose how each joint moves without touching any code.
class_name MotionProfileLibrary
extends RefCounted

const DEFAULT_PROFILE := &"linear"


static func create(profile_id: StringName) -> MotionProfile:
	match profile_id:
		&"smoothstep":
			return SmoothstepProfile.new()
		&"linear":
			return LinearProfile.new()
		_:
			push_warning("Unknown motion profile '%s', falling back to linear" % profile_id)
			return LinearProfile.new()


static func get_ids() -> Array[StringName]:
	return [&"linear", &"smoothstep"]
