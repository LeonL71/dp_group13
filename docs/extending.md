# Extending the simulation

Every extension below is additive: no existing class, scene or GUI file has to be
modified. The GUI builds its widgets from the model, so anything new shows up
automatically.

After adding or editing files, reload the project (Godot does this on focus) so the
`class_name` cache picks the new script up. Plug-ins are found by `io/registry_loader.gd`,
which scans the folders named in each section once at startup.

---

## 1. Change the robot: joints and links (data only)

`data/robots/dobot_magician.json` describes the kinematic chain. Each entry in
`joints` is one degree of freedom, positioned relative to the previous joint's frame:

```json
{
  "id": "extra_wrist",
  "name": "Second wrist",
  "kind": "rotational",            // or "prismatic" (then `value` is in metres)
  "axis": [0.0, 0.0, 1.0],         // rotation/translation axis in the parent frame
  "origin": [0.0, 0.06, 0.0],      // offset from the previous joint's frame
  "min": -90.0,                    // degrees (metres for prismatic)
  "max": 90.0,
  "max_speed": 90.0,               // degrees per second
  "value": 0.0,
  "profile": "smoothstep",         // linear | smoothstep
  "visual": {
    "type": "box",                 // box | cylinder
    "size": [0.06, 0.06, 0.06],
    "offset": [0.0, 0.03, 0.0],
    "color": "b0b7bf"
  }
}
```

Adding that block to the array gives you a sixth axis: a slider, a telemetry channel,
a keyboard binding target and a 3D mesh, all derived from the data. `home` holds the
home pose in degrees; `tool_mount` is the offset from the last joint to the tool.

---

## 2. Add another robot

Copy the JSON to `data/robots/my_robot.json`, change `"id"` and the geometry.
`RobotLoader` scans the folder, so `RobotLoader.load_definition(&"my_robot")` works
immediately. `scenes/main.gd` picks the robot with `const ROBOT_ID`.

---

## 3. New grip type

Create the tool and its states. The tool's file must live directly in
`core/robot/tools/` so the registry finds it; its states can live in a subfolder.

`core/robot/tools/laser_tool.gd`:

```gdscript
class_name LaserTool
extends Tool

var intensity := 0.0


func type_id() -> StringName:
    return &"laser"


func configure(owner_robot: RobotModel, config: Dictionary = {}) -> void:
    super.configure(owner_robot, config)
    state_machine = StateMachine.new(self)
    state_machine.add_state(LaserOffState.new(self))
    state_machine.add_state(LaserOnState.new(self))
    state_machine.start(&"off")


func get_actions() -> Array[Dictionary]:
    return [{"id": &"toggle", "label": "Toggle laser"}]


func get_open_amount() -> float:
    return intensity
```

`trigger()`, `is_busy()` and `get_status()` come from the `Tool` base class: they ask the
active state, so each state words its own status (`status_text()`) and marks itself
transitional (`is_transitional()`). `core/robot/tools/laser/laser_off_state.gd` and
`laser_on_state.gd` are ordinary `State` subclasses (see the gripper for the pattern).
Finally reference it:

```json
"tools": [{ "type": "laser", "id": "laser", "name": "Laser head" }]
```

The tool dropdown, its action buttons and the 3D tool mount all update from this.

---

## 4. New sensor

(Adding an instance of an existing sensor type needs no code at all: use the **Design
robot** panel, or add `{"type": "joint_error", "joint": "elbow"}` to the `sensors` list of
the robot JSON. Override `accepts_joint_filter()` to return `true` if your sensor honours
the `joint` key, and the panel offers the joint list for it.)

Drop a file in `core/sensor/kinds/`:

```gdscript
class_name TemperatureSensor
extends Sensor


func type_id() -> StringName:
    return &"temperature"


func _build_channels(_config: Dictionary) -> void:
    display_name = "Wrist temperature"
    add_channel(&"temp.wrist", "wrist (°C)")


func read() -> Dictionary:
    return {&"temp.wrist": 24.0 + 6.0 * absf(robot.get_joint(&"wrist").value)}


func get_expected_range(_channel: StringName) -> Vector2:
    return Vector2(20.0, 40.0)
```

and add it to the robot definition:

```json
"sensors": [{ "type": "joint_position" }, { "type": "temperature" }]
```

`Simulation` builds the sensor, `TelemetryRecorder` samples it every tick and the graph
draws a new legend chip and line. No GUI or recording code changes.

---

## 5. New command

`core/command/kinds/` is scanned for `Command` subclasses:

```gdscript
class_name BlinkCommand
extends Command

var times := 3
var _done := 0


func type_id() -> StringName:
    return &"blink"


func configure(config: Dictionary) -> void:
    times = int(config.get("times", 3))


func execute(robot: RobotModel) -> void:
    _done = 0
    robot.get_active_tool().trigger(&"toggle")


func update(_delta: float, robot: RobotModel) -> bool:
    if robot.get_active_tool().is_busy():
        return false
    _done += 1
    if _done >= times:
        return true
    robot.get_active_tool().trigger(&"toggle")
    return false


func describe() -> String:
    return "Blink %d times" % times


func to_dict() -> Dictionary:
    return {"type": String(type_id()), "times": times}
```

Programs saved with it round-trip through `to_dict()` / `configure()`. Override
`is_valid_for(robot)` if the command can refer to things a robot may not have: the
simulation and the queue loader reject commands that do not apply. The queue panel gains
a picker entry only if you also offer it in the recording UI (the panel currently builds
"add" buttons for pose, wait and tool actions; a generic command picker could be driven
from `registries.commands.get_type_ids()` in the same way).

---

## 6. New control strategy

`core/control/strategies/` is scanned too:

```gdscript
class_name SinusoidStrategy
extends ControlStrategy

var _t := 0.0


func _init() -> void:
    display_name = "Sinusoid sweep"
    description = "Waves the base joint automatically."


func type_id() -> StringName:
    return &"sinusoid"


func allows_manual_input() -> bool:
    return false


func update(delta: float) -> void:
    _t += delta
    context.robot.set_joint_target(&"base", deg_to_rad(45.0 * sin(_t)))
```

A strategy works on its `ControlContext` (`context.robot`, `context.queue`,
`context.workspace`). It appears in
the strategy dropdown (sorted by id) and is selectable with the number keys /
`set_strategy(&"sinusoid")`. To run the command queue, extend `ProgramStrategy` and fill in
`_on_entered()` / `_prepare_queue()` instead; never restart a paused queue there.

---

## 7. New motion profile

```gdscript
# core/robot/profiles/ease_in_profile.gd
class_name EaseInProfile
extends MotionProfile


func type_id() -> StringName:
    return &"ease_in"


func shape(fraction: float) -> float:
    var t := clampf(fraction, 0.0, 1.0)
    return t * t
```

Profiles are discovered like every other plug-in, so nothing has to be registered: use
`"profile": "ease_in"` in a joint definition.

---

## 8. Replacing the renderer

`RobotView` and `ToolView` are the only classes that turn the model into meshes, and they
only see `RobotSpec` (static description) and `SimulationSnapshot` (per-frame state).
Swapping them for a different renderer (or a different engine) means reimplementing
`build(simulation)` and `refresh(snapshot)` - nothing in `core/` changes, which is the
point of the split. A new tool kind gets its own look with
`tool_view.register_builder(&"laser", my_builder)`; unknown kinds fall back to a block.
