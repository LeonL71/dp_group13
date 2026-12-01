## Plans a complete pick-and-place program for the workpiece.
##
## The planner reads where the first workpiece lies and which marked spot is
## farthest from it, solves the arm poses with `ArmKinematics` and returns the
## program as plain command dictionaries (the same form the queue stores and the
## program files use). It never touches the robot or the queue itself.
##
## Run once more after the piece has been moved, the same planner carries it
## back, so a looping demo has something to do on every pass.
class_name PickAndPlacePlanner
extends RefCounted

## How many times `plan()` was called (diagnostics; the tests check that a hopeless
## plan is not tried again and again).
static var plans_made := 0

## How far above the piece the arm travels (metres).
const CLEARANCE := 0.10
## Pause so the tool can settle (seconds).
const SETTLE := 0.15


## Returns the program, or an empty Array when the poses are not reachable.
static func plan(robot: RobotModel, workspace: Workspace, grip_offset: float) -> Array:
	plans_made += 1
	if workspace.pieces.is_empty() or workspace.spots.size() < 2:
		return []
	var piece := workspace.pieces[0]
	var source := Vector3(piece.position.x, piece.rest_height(), piece.position.z)
	var target := _farthest_spot(workspace, source) + Vector3(0.0, piece.rest_height(), 0.0)
	var lift := Vector3(0.0, CLEARANCE, 0.0)

	var above_source := ArmKinematics.solve_tool_down(robot, source + lift, grip_offset)
	var at_source := ArmKinematics.solve_tool_down(robot, source, grip_offset)
	var above_target := ArmKinematics.solve_tool_down(robot, target + lift, grip_offset)
	var at_target := ArmKinematics.solve_tool_down(robot, target, grip_offset)
	if above_source.is_empty() or at_source.is_empty() or above_target.is_empty() or at_target.is_empty():
		return []

	return [
		{"type": "home"},
		{"type": "tool", "action": "release"},
		_move(above_source),
		_move(at_source),
		_wait(SETTLE),
		{"type": "tool", "action": "grip"},
		_wait(SETTLE),
		_move(above_source),
		_move(above_target),
		_move(at_target),
		_wait(SETTLE),
		{"type": "tool", "action": "release"},
		_wait(SETTLE),
		_move(above_target),
		{"type": "home"},
	]


static func _farthest_spot(workspace: Workspace, from: Vector3) -> Vector3:
	var best := workspace.spots[0]["position"] as Vector3
	var best_distance := -1.0
	for spot in workspace.spots:
		var position: Vector3 = spot["position"]
		var distance := Vector2(position.x - from.x, position.z - from.z).length()
		if distance > best_distance:
			best = position
			best_distance = distance
	return best


static func _move(pose: Dictionary) -> Dictionary:
	return {"type": "joint_move", "targets": pose}


static func _wait(seconds: float) -> Dictionary:
	return {"type": "wait", "duration": seconds}
