## Edits a robot definition: adds joints, sensors and grips.
##
## The robot is described by a plain Dictionary (the JSON of `data/robots/`), so
## designing means editing that Dictionary. Every function validates its input,
## changes the definition only when everything is fine, and returns an error text
## (empty on success) that the GUI can show as it is. `Simulation.apply_design()`
## then rebuilds the model from the edited definition.
##
## The configs have the same shape as the entries in the JSON file, so a script, a
## test or the GUI all use the same call.
class_name RobotDesigner
extends RefCounted

const MAX_JOINTS := 12
const MAX_TOOLS := 8
const MAX_SENSORS := 16
const ROTATIONAL := "rotational"
const PRISMATIC := "prismatic"

## Inserts a joint so that it becomes number `index` of the chain (0 = first, at the
## base; `joints.size()` = last). Config keys, all optional except a name or id:
##   name, id, kind ("rotational" | "prismatic"), axis [x, y, z], origin [x, y, z]
##   (offset in metres from the previous joint), min, max, max_speed, value
##   (degrees and deg/s for rotational joints, millimetres and mm/s for prismatic),
##   profile ("linear" (default) | "smoothstep"), visual (see the robot JSON).
static func add_joint(definition: Dictionary, config: Dictionary, index: int) -> String:
	var joints: Array = definition.get("joints", []).duplicate(true)
	if joints.size() >= MAX_JOINTS:
		return "The arm already has the maximum of %d joints." % MAX_JOINTS

	var name := String(config.get("name", "")).strip_edges()
	var id := String(config.get("id", "")).strip_edges()
	if id.is_empty():
		id = slug(name)
	if id.is_empty():
		return "Give the joint a name."
	if not _is_valid_id(id):
		return "The id '%s' is not valid: use lower-case letters, digits and underscores, starting with a letter." % id
	for raw in joints:
		if raw is Dictionary and String(raw.get("id", "")) == id:
			return "There is already a joint with the id '%s'." % id
	if name.is_empty():
		name = id.replace("_", " ").capitalize()

	var kind := String(config.get("kind", ROTATIONAL))
	if kind != ROTATIONAL and kind != PRISMATIC:
		return "The joint kind must be rotational or prismatic."
	var rotational := kind == ROTATIONAL

	var axis_error := _vector_error(config.get("axis", [0.0, 0.0, 1.0]), "axis")
	if not axis_error.is_empty():
		return axis_error
	var axis := _to_array(config.get("axis", [0.0, 0.0, 1.0]))
	if Vector3(axis[0], axis[1], axis[2]).length() < 0.001:
		return "The axis must not be zero."
	var origin_error := _vector_error(config.get("origin", [0.0, 0.0, 0.0]), "origin")
	if not origin_error.is_empty():
		return origin_error
	var origin := _to_array(config.get("origin", [0.0, 0.0, 0.0]))
	if Vector3(origin[0], origin[1], origin[2]).length() > 2.0:
		return "The joint would sit more than 2 m away from the previous one."

	var lower := _number(config.get("min", -90.0 if rotational else -100.0))
	var upper := _number(config.get("max", 90.0 if rotational else 100.0))
	var speed := _number(config.get("max_speed", 90.0 if rotational else 100.0))
	var value := _number(config.get("value", 0.0))
	if is_nan(lower) or is_nan(upper) or is_nan(speed) or is_nan(value):
		return "Limits, speed and start value must be numbers."
	if lower >= upper:
		return "The lower limit must be below the upper limit."
	if rotational and (lower < -360.0 or upper > 360.0):
		return "Rotational limits must stay within ±360°."
	if speed <= 0.0:
		return "The maximum speed must be greater than zero."
	value = clampf(value, lower, upper)

	# Linear by default: a constant speed, so "max speed" means what it says.
	var profile := String(config.get("profile", "linear"))
	var joint := {
		"id": id,
		"name": name,
		"kind": kind,
		"axis": axis,
		"origin": origin,
		"min": lower,
		"max": upper,
		"max_speed": speed,
		"value": value,
		"profile": profile,
	}
	var position := clampi(index, 0, joints.size())
	# The link after the new joint ends where the next joint (or the tool) starts.
	var next_origin: Variant = joints[position].get("origin") if position < joints.size() \
			and joints[position] is Dictionary else definition.get("tool_mount", [0.0, 0.04, 0.0])
	var looks := default_visuals(kind, axis, origin, upper, next_origin, position > 0)
	# The link of the previous joint now ends at the new joint, so nothing sticks
	# through it (the old fixed-size decorative parts did).
	if position > 0 and joints[position - 1] is Dictionary:
		(joints[position - 1] as Dictionary)["visual"] = {"type": "rod", "from": [0.0, 0.0, 0.0],
				"to": origin, "width": 0.045, "color": "7fb2e5"}
	joint["visual"] = config.get("visual", looks["visual"])
	joint["link_visual"] = config.get("link_visual", looks["link_visual"])
	joints.insert(position, joint)
	definition["joints"] = joints

	# A joint missing from a non-empty home pose would never be sent home.
	var home: Dictionary = definition.get("home", {})
	if not home.is_empty():
		home[id] = value
		definition["home"] = home
	return ""

## Adds a sensor of a registered type. Config: type, name (optional), joint
## (optional, only for sensors that accept a joint filter), id (optional).
static func add_sensor(definition: Dictionary, config: Dictionary, registries: Registries) -> String:
	var sensors: Array = definition.get("sensors", []).duplicate(true)
	if sensors.size() >= MAX_SENSORS:
		return "There are already %d sensors." % MAX_SENSORS
	var type_id := StringName(config.get("type", ""))
	if not registries.sensors.has_type(type_id):
		return "Unknown sensor type '%s'." % type_id
	var probe := registries.sensors.create(type_id) as Sensor

	var entry := {"type": String(type_id)}
	var joint_id := String(config.get("joint", "")).strip_edges()
	if not joint_id.is_empty():
		if not probe.accepts_joint_filter():
			return "A '%s' sensor cannot be limited to one joint." % type_id
		if not _has_joint(definition, joint_id):
			return "There is no joint '%s'." % joint_id
		entry["joint"] = joint_id
	var name := String(config.get("name", "")).strip_edges()
	if not name.is_empty():
		entry["name"] = name

	var id := String(config.get("id", "")).strip_edges()
	if id.is_empty():
		id = String(type_id) + ("_" + joint_id if not joint_id.is_empty() else "")
	if not _is_valid_id(id):
		return "The id '%s' is not valid." % id
	for existing in sensors:
		if existing is Dictionary and _sensor_key(existing) == id:
			return "A sensor '%s' is already present." % id
	entry["id"] = id
	sensors.append(entry)
	definition["sensors"] = sensors
	return ""

## Adds a grip (tool) of a registered type. Config: type, name, id (optional),
## speed (optional, finger travel or vacuum ramp speed).
static func add_tool(definition: Dictionary, config: Dictionary, registries: Registries) -> String:
	var tools: Array = definition.get("tools", []).duplicate(true)
	if tools.size() >= MAX_TOOLS:
		return "The arm already carries the maximum of %d grips." % MAX_TOOLS
	var type_id := StringName(config.get("type", ""))
	if not registries.tools.has_type(type_id):
		return "Unknown grip type '%s'." % type_id

	var name := String(config.get("name", "")).strip_edges()
	var id := String(config.get("id", "")).strip_edges()
	if id.is_empty():
		id = slug(name)
	if id.is_empty():
		id = String(type_id)
	if not _is_valid_id(id):
		return "The id '%s' is not valid." % id
	for existing in tools:
		if existing is Dictionary and _tool_key(existing) == id:
			return "There is already a grip with the id '%s'." % id
	if name.is_empty():
		name = id.replace("_", " ").capitalize()

	var entry := {"type": String(type_id), "id": id, "name": name}
	if config.has("speed"):
		var speed := _number(config["speed"])
		if is_nan(speed) or speed <= 0.0 or speed > 50.0:
			return "The speed must be a number between 0 and 50."
		entry["speed"] = speed
	tools.append(entry)
	definition["tools"] = tools
	return ""

## A lower-case id made from a display name ("Wrist 2" -> "wrist_2").
static func slug(text: String) -> String:
	var result := ""
	for character in text.to_lower():
		if (character >= "a" and character <= "z") or (character >= "0" and character <= "9"):
			result += character
		elif not result.ends_with("_"):
			result += "_"
	result = result.strip_edges().trim_prefix("_").trim_suffix("_")
	if not result.is_empty() and result[0] >= "0" and result[0] <= "9":
		result = "j_" + result
	return result

## A look for a new joint, so that it is visible and the arm stays connected:
##   - `link_visual`: for the first joint a rod from the ground to it (world frame);
##     for a prismatic joint the rail it slides on (previous joint's frame). Otherwise
##     none: the previous joint's own rod is rewritten to end at the new joint;
##   - `visual` (drawn in the joint's own frame): a rod from the new joint to the next
##     joint (or the tool). Only thin rods are drawn, no blocks or hubs around joints.
static func default_visuals(kind: String, axis: Array, origin: Array, upper: float,
		next_origin: Variant, has_previous := false) -> Dictionary:
	var accent := "7fb2e5"
	var start := Vector3(origin[0], origin[1], origin[2])
	var own := {"type": "none"}
	if next_origin is Array and (next_origin as Array).size() >= 3:
		var next := Vector3(float(next_origin[0]), float(next_origin[1]), float(next_origin[2]))
		if next.length() > 0.01:
			own = {"type": "rod", "from": [0.0, 0.0, 0.0], "to": [next.x, next.y, next.z],
					"width": 0.045, "color": accent}
	var link := {}
	if kind == PRISMATIC:
		var direction := Vector3(axis[0], axis[1], axis[2]).normalized()
		var travel := maxf(upper, 0.0) / 1000.0
		var rail_end := start + direction * travel
		link = {"type": "rod", "from": [0.0, 0.0, 0.0], "to": [rail_end.x, rail_end.y, rail_end.z],
				"width": 0.02, "color": "5d6772"}
	elif start.length() > 0.01 and not has_previous:
		link = {"type": "rod", "from": [0.0, 0.0, 0.0], "to": [start.x, start.y, start.z],
				"width": 0.045, "color": accent}
	return {"visual": own, "link_visual": link}


# --- helpers ----------------------------------------------------------------

static func _is_valid_id(id: String) -> bool:
	var regex := RegEx.new()
	regex.compile("^[a-z][a-z0-9_]*$")
	return regex.search(id) != null and id.length() <= 40

static func _has_joint(definition: Dictionary, joint_id: String) -> bool:
	for raw in definition.get("joints", []):
		if raw is Dictionary and String(raw.get("id", "")) == joint_id:
			return true
	return false

## The id a sensor entry ends up with (`Sensor.configure` falls back to the type).
static func _sensor_key(entry: Dictionary) -> String:
	var id := String(entry.get("id", ""))
	if not id.is_empty():
		return id
	var joint_id := String(entry.get("joint", ""))
	return String(entry.get("type", "")) + ("_" + joint_id if not joint_id.is_empty() else "")

static func _tool_key(entry: Dictionary) -> String:
	var id := String(entry.get("id", ""))
	return id if not id.is_empty() else String(entry.get("type", ""))

## NAN when the value is not a finite number.
static func _number(raw: Variant) -> float:
	if raw is float or raw is int:
		return float(raw) if is_finite(float(raw)) else NAN
	if raw is String and (raw as String).is_valid_float():
		return (raw as String).to_float()
	return NAN

static func _vector_error(raw: Variant, what: String) -> String:
	if not (raw is Array) or (raw as Array).size() != 3:
		return "The %s needs three numbers." % what
	for component in raw:
		if is_nan(_number(component)):
			return "The %s needs three numbers." % what
	return ""

static func _to_array(raw: Variant) -> Array:
	return [_number(raw[0]), _number(raw[1]), _number(raw[2])]
