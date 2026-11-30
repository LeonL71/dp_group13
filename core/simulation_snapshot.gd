## Everything the views need to know about ONE moment of the simulation.
##
## `Simulation.snapshot()` copies the changing state into this plain object once
## per frame. Views read it instead of reaching into `RobotModel` or
## `CommandQueue`, which is what keeps `Simulation` a real facade and the views
## independent from the model's internals. Joint arrays follow the order of
## `RobotSpec.joints`.
class_name SimulationSnapshot
extends RefCounted

var time := 0.0
var paused := false

# Control
var strategy_id: StringName = &""
var strategy_name := ""
var strategy_description := ""
var allows_manual_input := false

# Robot
var robot_state: StringName = &""
var robot_state_text := ""
var robot_frozen := false
var joint_values_deg: Array[float] = []
var joint_moving: Array[bool] = []
var joint_transforms: Array[Transform3D] = []

# Active tool
var active_tool_index := 0
var tool_type: StringName = &""
var tool_status := ""
var tool_open_amount := 0.0
var tool_actions: Array[Dictionary] = []

# Command queue (the list of lines is fetched on demand with `Simulation.get_queue_lines()`)
var queue_size := 0
var queue_index := 0
var queue_status_text := "idle"
