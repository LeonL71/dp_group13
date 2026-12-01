## The things around the arm: marked spots on the floor and the workpieces.
##
## Pure model code (no nodes). `Simulation` feeds it the tool's grip point and the
## active tool every step; the workspace decides from that whether a piece is
## picked up, carried, released or falling:
##
##   - a free piece within `GRAB_REACH` of the grip point is grabbed as soon as
##     the tool says it holds a piece of that size (`Tool.holds()`),
##   - a held piece follows the grip point,
##   - it is released when the tool lets go, and then falls to the floor.
##
## Emits `piece_grabbed` and `piece_released` ({"id": StringName}).
class_name Workspace
extends Observable

## A piece closer than this to the grip point (metres) can be picked up.
const GRAB_REACH := 0.03
## Fall speed of a released piece in m/s.
const FALL_SPEED := 1.5

## One entry per marked spot: {id: StringName, name: String, position: Vector3, color: String}
var spots: Array[Dictionary] = []
var pieces: Array[Workpiece] = []

var _held: Workpiece = null


## Builds spots and pieces from the `workspace` block of a robot definition.
## A piece with a `"spot"` key starts resting on that spot.
func configure(definition: Dictionary) -> void:
	spots.clear()
	pieces.clear()
	_held = null
	for raw in definition.get("spots", []):
		if not (raw is Dictionary):
			continue
		var entry: Dictionary = raw
		spots.append({
			"id": StringName(entry.get("id", "")),
			"name": String(entry.get("name", entry.get("id", "Spot"))),
			"position": _vec3(entry.get("position", [0.0, 0.0, 0.0])),
			"color": String(entry.get("color", "cccccc")),
		})
	for raw in definition.get("pieces", []):
		if not (raw is Dictionary):
			continue
		var piece := Workpiece.new(raw)
		var spot := get_spot(StringName(raw.get("spot", "")))
		var base: Vector3 = spot["position"] if not spot.is_empty() else _vec3(raw.get("position", [0.0, 0.0, 0.0]))
		piece.position = Vector3(base.x, piece.rest_height(), base.z)
		piece.home_position = piece.position
		pieces.append(piece)


func get_spot(spot_id: StringName) -> Dictionary:
	for spot in spots:
		if spot["id"] == spot_id:
			return spot
	return {}


func get_held() -> Workpiece:
	return _held


## Edge length of the held piece, or 0 when nothing is held.
func get_held_width() -> float:
	return _held.size if _held != null else 0.0


## Advances the workspace by `delta` seconds.
func update(delta: float, grip_point: Vector3, tool: Tool) -> void:
	if _held != null:
		if tool != null and tool.holds(_held.size, true):
			_held.position = grip_point
		else:
			_release()
	elif tool != null:
		var candidate := _nearest_free_piece(grip_point)
		if candidate != null and tool.holds(candidate.size, false):
			_grab(candidate, grip_point)
	_let_free_pieces_fall(delta)


## Puts every piece back on its starting spot (a held piece is let go first).
func reset_workpieces() -> void:
	if _held != null:
		_release()
	for piece in pieces:
		piece.position = piece.home_position


func _grab(piece: Workpiece, grip_point: Vector3) -> void:
	_held = piece
	piece.held = true
	piece.position = grip_point
	notify(&"piece_grabbed", {"id": piece.id})


func _release() -> void:
	var released := _held
	_held.held = false
	_held = null
	notify(&"piece_released", {"id": released.id})


func _nearest_free_piece(point: Vector3) -> Workpiece:
	var best: Workpiece = null
	var best_distance := GRAB_REACH
	for piece in pieces:
		if piece.held:
			continue
		var distance := piece.position.distance_to(point)
		if distance <= best_distance:
			best = piece
			best_distance = distance
	return best


func _let_free_pieces_fall(delta: float) -> void:
	for piece in pieces:
		if piece.held:
			continue
		var floor_y := piece.rest_height()
		if piece.position.y > floor_y:
			piece.position.y = maxf(floor_y, piece.position.y - FALL_SPEED * delta)


func _vec3(raw: Variant) -> Vector3:
	if raw is Vector3:
		return raw
	if raw is Array and (raw as Array).size() >= 3:
		return Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
	return Vector3.ZERO
