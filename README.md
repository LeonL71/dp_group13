# Robotic Arm Simulation — Design Patterns (group 13)


A Dobot Magician style robotic arm simulated in **Godot 4 / GDScript**. The arm has a
rotating base, a rear arm, a forearm, a wrist and an end-effector rotation, swappable
end effectors, a command queue that can be recorded, saved and replayed, live sensor
telemetry with graphs, and a control GUI that builds itself from the robot definition.

![Running the pick-and-place program](screenshot.png)

---

## Running it

Requires **Godot 4** (developed and tested with 4.7.2). No plugins or assets to import.

```bash
# open the editor
godot --path dp_group13

# or run the simulation directly
godot --path dp_group13 --editor   # press F5, or:
godot --path dp_group13
```

### Controls

| Input | Action |
| --- | --- |
| Sliders / keyboard | Move joints manually (manual strategy only) |
| `Q` / `E` | Base rotation − / + |
| `W` / `S` | Shoulder + / − |
| `A` / `D` | Elbow + / − |
| `Z` / `X` | Wrist tilt − / + |
| `R` / `F` | End-effector rotation + / − |
| `G` | Trigger the active tool (grip / release) |
| `H` | Go to the home pose |
| `P` | Pause / resume the simulation |
| `1` `2` `3` | Switch control strategy |
| Mouse drag / wheel | Orbit / zoom the camera |

The right panel queues commands (current pose, waits, tool steps), runs the queue,
saves and loads programs as JSON and exports the recorded telemetry as CSV. Programs
and CSV files are written to `user://programs`.

---

## Architecture

The proposal asked for three separate systems: control, robot logic, and rendering.
They are separated by folder and by dependency direction — arrows only ever point
inwards, from the outer layers to `core`. `io/` and `scenes/main.gd` are the only
places that know both the engine's file system and the model.

```
core/         model + business rules      (no Node, no scene tree, no input, no rendering, no file I/O)
io/           file system access          (robot JSON, programs, CSV export, plug-in folder scan)
scenes/       3D view + composition root  (Camera3D, meshes, tool visuals, main.gd)
ui/           GUI view + controller       (panels, graph, input forwarding)
data/robots/  robot designs as JSON       (joints, limits, tools, sensors, home pose)
tests/        headless test runner + suites
```

| Layer | Responsibility | Key files |
| --- | --- | --- |
| Model (MVC) | joint chain, kinematics, tools, commands, queue, sensors, strategies | `core/simulation.gd`, `core/robot/robot_model.gd` |
| Read model | static description (`RobotSpec`) and per-frame state (`SimulationSnapshot`) for views | `core/robot_spec.gd`, `core/simulation_snapshot.gd` |
| View (MVC) | draw the model, never own state | `scenes/robot_view.gd`, `scenes/tool_view.gd`, `ui/telemetry_graph.gd` |
| Controller (MVC) | translate user input into model calls | `scenes/main.gd`, `ui/control_panel.gd`, `ui/queue_panel.gd` |

`Simulation` (`core/simulation.gd`) is the single facade the views talk to. Commands go
in through its methods (`set_manual_joint`, `start_queue`, `emergency_stop`, ...); state
comes out as a `RobotSpec` (built once, describes the robot for the views to build
themselves) and a `SimulationSnapshot` (copied once per frame). Views and controllers
never hold a `RobotModel`, `Joint`, `Tool` or `CommandQueue`.

**Composition root.** `scenes/main.gd` loads the robot definition and the plug-in
registries (`io/`), injects them into `Simulation.setup(definition, registries)` and hands
the finished model to the views. There are no static caches or autoloads: everything a
class needs is passed to it.

**Engine independence.** Every file in `core/` depends only on `RefCounted` and pure
math types - no `Node`, no `get_tree()`, no `Input`, no rendering, and no file access.
All file system code lives in `io/` (`RobotLoader`, `ProgramStore`, `TelemetryExporter`,
`ScriptScanner`, `RegistryLoader`). That is why the full model can be ticked and asserted
headlessly (see *Testing*).

**Time.** `Simulation.advance(frame_delta)` spends real time in fixed 1/120 s steps, so
joint motion and telemetry do not depend on the frame rate.

---

## Patterns

### MVC
Model: `core/`. View: `scenes/robot_view.gd`, `scenes/tool_view.gd`, `ui/telemetry_graph.gd`
and the display half of the panels. Controller: `ui/*_panel.gd` and `scenes/main.gd`.
Views are *pull* views: every frame `main.gd` takes `simulation.snapshot()` and passes it to
`RobotView.refresh(snap)` and `MainUI.refresh(snap)`. Controllers call facade methods only.
The GUI never holds authoritative state, so the same model objects are reused by the tests.

### Observer
`core/observer/observable.gd` is a tiny subject. An observer is any object with
`on_notify(event, payload)` (deliberately not `on_event`, which belongs to `State`).
Observers are held **weakly**, so a subject never keeps its observers alive and no
reference cycles are created.

* `RobotModel` broadcasts `robot_ticked`; `TelemetryRecorder` subscribes and samples every
  sensor - the model has no idea telemetry exists.
* `RobotModel` and `CommandQueue` broadcast `tool_changed`, `queue_changed`,
  `command_started`, `command_finished`, `queue_finished`; `Simulation` observes them and
  relays `queue_changed`, `queue_finished` and `tool_changed` (plus its own
  `strategy_changed`) to the GUI.
* `RobotView` rebuilds the tool visuals on `tool_changed`; `QueuePanel` rebuilds its list on
  `queue_changed`; `ControlPanel` clears stale hints on `strategy_changed`.
* `StateMachine` broadcasts `state_changed` on every transition (used by the tests).

Continuous values (joint angles, telemetry) are polled through the snapshot; discrete
changes are pushed through events.

### State
`core/state/state.gd` + `core/state/state_machine.gd` hold the behaviour of an object's
current mode. Everything that differs between states lives in the state: transitions,
`status_text()`, `is_transitional()` and `freezes_motion()`. The owners never switch on state ids.

* **Robot** - `idle`, `moving`, `homing`, `fault` (`core/robot/states/`). `home` and `estop`
  are events handled by the current state; `fault` freezes the arm (`freezes_motion()`) and
  refuses everything except `reset`.
* **Tools** - the gripper (`open`, `closed`, `opening`, `closing`) and the suction cup
  (`off`, `spinning_up`, `on`, `spinning_down`) each have their own state set, so a new
  grip type brings its own behaviour and wording without touching the existing ones.

### Strategy
`core/control/control_strategy.gd` decides how the arm is driven each tick: **manual**
(sliders/keyboard), **command queue** (runs the queue once) and **automatic cycle** (loops
a generated pick-and-place program). The queue strategies share a skeleton
(`ProgramStrategy`, a Template Method). Strategies work on a small `ControlContext`
(robot + queue), not on the whole `Simulation`. `allows_manual_input()` is what the GUI
asks before writing to the arm.

The command queue has an explicit status (`IDLE`, `RUNNING`, `PAUSED`, `FINISHED`), so a
pause - the Pause button, an emergency stop, or switching to manual mode - sticks until
`resume()`. Only the automatic strategy loops, on purpose.

A second, smaller strategy family is `core/robot/motion_profile.gd`: joints interpolate
along a swappable profile (`linear`, `smoothstep`), chosen per joint in the JSON and
discovered from `core/robot/profiles/`.

### Command
`core/command/` turns every queued step into an object with `execute()`, `update()` and
`to_dict()`. `joint_move`, `tool`, `wait` and `home` are discovered from
`core/command/kinds/`, which is also what makes saving and replaying a program a pure
data round-trip.

### Extension point registries
`core/extensions/registry.gd` is one generic registry class: it maps `type_id()` to a
script. `Registries` bundles one per extension kind (tools, sensors, commands, strategies,
motion profiles) and is injected into the model. `io/registry_loader.gd` fills them by
scanning the plug-in folders (`io/script_scanner.gd`), so adding a file is enough -
existing code stays untouched. The registries are ordinary objects, so a test can build
its own with just the plug-ins it wants.

---

## Extending it

Full walkthrough with code: [`docs/extending.md`](docs/extending.md).

| I want to… | What to touch | Cost |
| --- | --- | --- |
| add a joint / link | the robot JSON | data only |
| add a whole robot | new file in `data/robots/` | data only |
| add a grip type | new tool + its states in `core/robot/tools/` | 2–3 small files, no edits elsewhere |
| add a sensor | new file in `core/sensor/kinds/` + a JSON entry | 1 file + 1 line of data; graph picks it up |
| add a command | new file in `core/command/kinds/` | 1 file |
| add a control strategy | new file in `core/control/strategies/` | 1 file; appears in the GUI dropdown |
| add a motion profile | new file in `core/robot/profiles/` | 1 file |

The GUI is generated from the model: joint sliders, tool dropdown, tool action buttons,
the strategy list and the telemetry channels are all built by iterating model data, so
none of the listed extensions requires a GUI change.

---

## Testing

```bash
godot --headless --path dp_group13 --import   # once, after scripts were added/removed
godot --headless --path dp_group13 --script res://tests/run_tests.gd
```

`run_tests.bat` / `run_tests.sh` do both steps (pass the path of your Godot executable as the
first argument). The `--import` step refreshes the `class_name` cache, which a headless run
cannot rebuild by itself.

Exit code `0` means everything passed; failures are printed with the assertion that
broke and the process exits with `1`.

The runner discovers every `tests/test_*.gd` suite, runs every `test_*` method and reports
per-test results.

What is covered:

* `test_robot_model.gd` - forward kinematics, joint limits/clamping, homing, emergency
  stop (including refused targets while frozen), state transitions and state-owned status
  text, JSON definition loading.
* `test_command_queue.gd` - execution order, events, pause/resume/skip/delete, the explicit
  queue status, serialisation round-trip, unknown and non-applicable command handling.
* `test_run_control.gd` - regression tests for pause, emergency stop and looping (they tick
  *after* the action), the fixed time step and its independence from the frame rate.
* `test_state_and_tools.gd` - state machine callbacks and events, gripper and suction
  state machines, state-provided status text, tool switching.
* `test_observer.gd` - delivery, duplicate/invalid observers, weak references, detaching
  while notified, the observer/state hook split.
* `test_registry.gd` - the generic registry, the script scanner and the default registries.
* `test_simulation.gd` - sensor channels, bounded telemetry buffer, all three control
  strategies, spec and snapshot, event relaying, program save/load and CSV export through
  `io/`.

The tests exercise the core only: they never load a scene, create a window or render a
frame. Rendering and GUI wiring are not unit-tested; they were verified by running the
simulation and inspecting the result.

---

## Evaluation metrics

* **Scalability** — joints are data; the kinematic chain is built iteratively, so extra
  links work without code changes. Registries add new tools, sensors, commands and
  strategies without editing the core.
* **Documentation** — this file, `docs/extending.md`, plus doc comments on every core
  class describing its pattern role.
* **Testability** — core is engine-independent and covered by headless unit tests; the
  GUI observes the same objects.
* **Coupling** — dependencies point one way (`ui`/`scenes` → `core`). The model never
  imports from `ui` or `scenes`, holds no Node references and talks through events;
  views see only `RobotSpec` and `SimulationSnapshot`.
* **Cohesion** — one job per class: `Joint` moves a value, `CommandQueue` sequences
  commands, `TelemetryRecorder` buffers samples, `ControlStrategy` decides input
  ownership, `RobotView` draws.
* **Extension cost** — measured by the table above: 1–3 new files, no edits to existing
  code, no GUI work.
* **Engine independence** — the model and its tests run with `--headless`, with no scene
  tree and no file access inside `core/`.

## Known limitations

* Forward kinematics only — there is no inverse kinematics solver; poses are authored
  as joint angles (the GUI records the current pose instead of specifying a Cartesian
  target).
* No physics or collision detection: the simulation verifies motion logic and design
  data, not contact.
* Sensor values (motor load in particular) are simulated from joint state rather than
  read from hardware.
* Joint speed is set per joint in the robot definition; commands cannot override it.
* No undo stack — commands can be removed from the queue, not reversed.
* `idle` and `moving` are states that mirror what the joints are doing; the states with
  behaviour of their own are `homing` and `fault`.
* The motion profile shapes the per-step fraction of the remaining distance, so smoothstep
  eases in but not out; a true trajectory profile would need per-move start/duration.
