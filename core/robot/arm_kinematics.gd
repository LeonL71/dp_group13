## Inverse kinematics for the articulated arm (base yaw + three planar joints).
##
## Solves the pose in which the tool points straight down and its grip point sits
## on a given world position. That is the pose a pick-and-place move needs.
##
## Two steps: a closed-form solution for the plain layout (`base`, `shoulder`,
## `elbow`, `wrist`, `tool_rotation`, all link lengths read from the robot), then a
## check against the real forward kinematics. When extra joints were inserted into
## the chain the closed form is no longer exact; a damped least-squares search over
## the four main joints (the extra joints keep their current values) then finds the
## pose instead. Poses that miss the target, or need a joint beyond its limits, are
## rejected.
##
## Planar convention used by the model: a joint with value `a` turns the link
## direction (0, 1) to (-sin a, cos a), so a link at angle `a` reaches
## `length * sin(a)` outwards.
class_name ArmKinematics
extends RefCounted

const BASE := &"base"
const SHOULDER := &"shoulder"
const ELBOW := &"elbow"
const WRIST := &"wrist"
const SPIN := &"tool_rotation"

## Largest accepted distance between the grip point and the target (metres).
const POSITION_TOLERANCE := 0.0015
## Largest accepted tilt of the tool axis from straight down (|axis - down|).
const TILT_TOLERANCE := 0.02
const MAX_ITERATIONS := 40
## The search gives up after this many iterations without real progress.
const PATIENCE := 6


## Joint id (String) -> value in degrees, ready for a `joint_move` command, or an
## empty Dictionary when the point is out of reach or needs a joint beyond its limits.
static func solve_tool_down(robot: RobotModel, point: Vector3, grip_offset: float) -> Dictionary:
	var main_joints: Array[Joint] = []
	for joint_id in [BASE, SHOULDER, ELBOW, WRIST]:
		var joint := robot.get_joint(joint_id)
		if joint == null:
			return {}
		main_joints.append(joint)
	if robot.get_joint(SPIN) == null:
		return {}

	if not _within_total_reach(robot, point, grip_offset):
		return {}

	var values := _closed_form(robot, point, grip_offset)
	if values.is_empty() or not _is_solution(robot, values, point, grip_offset):
		values = _search(robot, main_joints, values, point, grip_offset)
	if values.is_empty() or not _is_solution(robot, values, point, grip_offset):
		return {}
	for joint in main_joints:
		if not _within(joint, float(values[joint.id])):
			return {}
	return {
		String(BASE): rad_to_deg(float(values[BASE])),
		String(SHOULDER): rad_to_deg(float(values[SHOULDER])),
		String(ELBOW): rad_to_deg(float(values[ELBOW])),
		String(WRIST): rad_to_deg(float(values[WRIST])),
		String(SPIN): 0.0,
	}


## False when the point is farther from the base than all links together could reach
## (so the search is not even started). Joint ranges of prismatic joints count.
static func _within_total_reach(robot: RobotModel, point: Vector3, grip_offset: float) -> bool:
	var reach := robot.tool_mount.length() + grip_offset
	for joint in robot.joints:
		reach += joint.origin.length()
		if joint.kind == Joint.Kind.PRISMATIC:
			reach += maxf(absf(joint.min_value), absf(joint.max_value))
	var first := robot.joints[0]
	return (point - first.origin).length() <= reach + 0.001


## Closed-form solution for the plain layout; joint id -> radians (limits not checked).
static func _closed_form(robot: RobotModel, point: Vector3, grip_offset: float) -> Dictionary:
	var base := robot.get_joint(BASE)
	var shoulder := robot.get_joint(SHOULDER)
	var elbow := robot.get_joint(ELBOW)
	var wrist := robot.get_joint(WRIST)
	var spin := robot.get_joint(SPIN)

	var local := point - base.origin
	var outward := Vector2(local.x, local.z).length()
	var yaw := 0.0 if outward < 0.0001 else atan2(local.z, -local.x)

	var upper := elbow.origin.length()
	var fore := wrist.origin.length()
	var tool_length := spin.origin.y + robot.tool_mount.y + grip_offset
	# Wrist origin: directly above the grip point, one tool length up.
	var to_wrist := Vector2(outward, local.y + tool_length - shoulder.origin.y)
	var distance := to_wrist.length()
	if upper < 0.0001 or fore < 0.0001 or distance < 0.0001 \
			or distance > upper + fore - 0.0001 or distance < absf(upper - fore) + 0.0001:
		return {}

	var elbow_cos := (upper * upper + fore * fore - distance * distance) / (2.0 * upper * fore)
	var elbow_angle := PI - acos(clampf(elbow_cos, -1.0, 1.0))
	var shoulder_cos := (upper * upper + distance * distance - fore * fore) / (2.0 * upper * distance)
	var shoulder_angle := atan2(to_wrist.x, to_wrist.y) - acos(clampf(shoulder_cos, -1.0, 1.0))
	return {
		BASE: yaw,
		SHOULDER: shoulder_angle,
		ELBOW: elbow_angle,
		WRIST: PI - shoulder_angle - elbow_angle,
	}


static func _residual(robot: RobotModel, values: Dictionary, point: Vector3, grip_offset: float) -> PackedFloat64Array:
	var overrides := values.duplicate()
	overrides[SPIN] = 0.0
	var frame := robot.get_end_effector_transform_with(overrides)
	var error := frame * Vector3(0.0, grip_offset, 0.0) - point
	var tilt := frame.basis.y - Vector3.DOWN
	return PackedFloat64Array([error.x, error.y, error.z, tilt.x, tilt.y, tilt.z])


static func _is_solution(robot: RobotModel, values: Dictionary, point: Vector3, grip_offset: float) -> bool:
	var r := _residual(robot, values, point, grip_offset)
	return Vector3(r[0], r[1], r[2]).length() <= POSITION_TOLERANCE \
			and Vector3(r[3], r[4], r[5]).length() <= TILT_TOLERANCE


static func _cost(r: PackedFloat64Array) -> float:
	var sum := 0.0
	for value in r:
		sum += value * value
	return sum


## Damped least squares (Levenberg-Marquardt) over the four main joints.
static func _search(robot: RobotModel, main_joints: Array[Joint], start: Dictionary,
		point: Vector3, grip_offset: float) -> Dictionary:
	var values := {}
	for joint in main_joints:
		values[joint.id] = float(start.get(joint.id, joint.value))
	var residual := _residual(robot, values, point, grip_offset)
	var cost := _cost(residual)
	var damping := 0.001
	var step := 0.0001
	var stalled := 0

	for iteration in MAX_ITERATIONS:
		if cost < 1e-10 or stalled >= PATIENCE:
			break
		# Numerical Jacobian: 6 residuals x 4 joints.
		var jacobian: Array = []
		for k in main_joints.size():
			var probe := values.duplicate()
			probe[main_joints[k].id] = float(values[main_joints[k].id]) + step
			var shifted := _residual(robot, probe, point, grip_offset)
			var column: Array = []
			for row in residual.size():
				column.append((shifted[row] - residual[row]) / step)
			jacobian.append(column)

		var n := main_joints.size()
		var normal: Array = []
		var rhs := PackedFloat64Array()
		for a in n:
			var line: Array = []
			for b in n:
				var dot := 0.0
				for row in residual.size():
					dot += jacobian[a][row] * jacobian[b][row]
				line.append(dot + (damping if a == b else 0.0))
			normal.append(line)
			var gradient := 0.0
			for row in residual.size():
				gradient -= jacobian[a][row] * residual[row]
			rhs.append(gradient)

		var delta := _solve_linear(normal, rhs)
		if delta.is_empty():
			break
		var trial := values.duplicate()
		for k in n:
			trial[main_joints[k].id] = float(values[main_joints[k].id]) + delta[k]
		var trial_residual := _residual(robot, trial, point, grip_offset)
		var trial_cost := _cost(trial_residual)
		if trial_cost < cost:
			stalled = stalled + 1 if trial_cost > cost * 0.99 else 0
			values = trial
			residual = trial_residual
			cost = trial_cost
			damping = maxf(damping / 3.0, 1e-9)
		else:
			stalled += 1
			damping *= 5.0
			if damping > 1e6:
				break
	return values


## Solves the square system `matrix * x = rhs` by Gaussian elimination with
## partial pivoting. Returns an empty array when the matrix is singular.
static func _solve_linear(matrix: Array, rhs: PackedFloat64Array) -> PackedFloat64Array:
	var n := rhs.size()
	var a: Array = []
	for i in n:
		var line: Array = []
		line.append_array(matrix[i])
		line.append(rhs[i])
		a.append(line)
	for col in n:
		var pivot := col
		for row in range(col + 1, n):
			if absf(a[row][col]) > absf(a[pivot][col]):
				pivot = row
		if absf(a[pivot][col]) < 1e-14:
			return PackedFloat64Array()
		var swap: Array = a[col]
		a[col] = a[pivot]
		a[pivot] = swap
		for row in range(col + 1, n):
			var factor: float = a[row][col] / a[col][col]
			for k in range(col, n + 1):
				a[row][k] -= factor * a[col][k]
	var x := PackedFloat64Array()
	x.resize(n)
	for row in range(n - 1, -1, -1):
		var sum: float = a[row][n]
		for k in range(row + 1, n):
			sum -= a[row][k] * x[k]
		x[row] = sum / a[row][row]
	return x


static func _within(joint: Joint, value: float) -> bool:
	return value >= joint.min_value - 0.0001 and value <= joint.max_value + 0.0001
