## Application entry point: wires the model, the 3D view and the GUI together.
##
## This is the only file that knows about all three MVC parts. Everything below
## it (core) is engine independent, everything beside it (scenes/ui) is a view.
extends Node3D

const ROBOT_ID := &"dobot_magician"
const NUDGE_SPEED := 1.4  # rad/s while a key is held
const MAX_STEP := 0.05

const KEY_BINDINGS := {
	KEY_Q: {"joint": &"base", "direction": -1.0},
	KEY_E: {"joint": &"base", "direction": 1.0},
	KEY_W: {"joint": &"shoulder", "direction": 1.0},
	KEY_S: {"joint": &"shoulder", "direction": -1.0},
	KEY_A: {"joint": &"elbow", "direction": 1.0},
	KEY_D: {"joint": &"elbow", "direction": -1.0},
	KEY_Z: {"joint": &"wrist", "direction": -1.0},
	KEY_X: {"joint": &"wrist", "direction": 1.0},
	KEY_R: {"joint": &"tool_rotation", "direction": 1.0},
	KEY_F: {"joint": &"tool_rotation", "direction": -1.0},
}

var simulation: Simulation
var robot_view: RobotView
var camera: OrbitCamera
var ui: MainUI


func _ready() -> void:
	_build_environment()

	simulation = Simulation.new()
	simulation.setup(ROBOT_ID)

	robot_view = RobotView.new()
	robot_view.name = "RobotView"
	add_child(robot_view)
	robot_view.build(simulation.robot)

	camera = OrbitCamera.new()
	camera.name = "Camera3D"
	camera.target = Vector3(0.0, 0.32, 0.0)
	camera.distance = 1.65
	add_child(camera)

	ui = MainUI.new()
	ui.name = "UI"
	add_child(ui)
	ui.setup(simulation)


func _process(delta: float) -> void:
	var step := minf(delta, MAX_STEP)
	_handle_continuous_input(step)
	simulation.tick(step)
	robot_view.refresh()
	ui.refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	match key_event.physical_keycode:
		KEY_H:
			simulation.home()
		KEY_G:
			simulation.trigger_tool_action(&"toggle")
		KEY_P:
			simulation.paused = not simulation.paused
		KEY_1, KEY_2, KEY_3, KEY_4:
			var strategy_ids := StrategyLibrary.get_type_ids()
			var index := key_event.physical_keycode - KEY_1
			if index >= 0 and index < strategy_ids.size():
				simulation.set_strategy(strategy_ids[index])


func _handle_continuous_input(delta: float) -> void:
	if not simulation.allows_manual_input():
		return
	for key in KEY_BINDINGS.keys():
		if Input.is_physical_key_pressed(key):
			var binding: Dictionary = KEY_BINDINGS[key]
			simulation.nudge_manual_joint(
				StringName(binding["joint"]),
				float(binding["direction"]) * NUDGE_SPEED * delta
			)


func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.065, 0.075, 0.095)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.60, 0.70)
	environment.ambient_light_energy = 0.8
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = environment
	add_child(world)

	var key_light := DirectionalLight3D.new()
	key_light.name = "KeyLight"
	key_light.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	key_light.light_energy = 1.25
	key_light.shadow_enabled = true
	add_child(key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.name = "FillLight"
	fill_light.rotation_degrees = Vector3(-18.0, 142.0, 0.0)
	fill_light.light_energy = 0.35
	fill_light.light_color = Color(0.72, 0.82, 1.0)
	add_child(fill_light)
