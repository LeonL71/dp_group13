# Robotic Arm Simulation — Design Patterns (group 13)


A Dobot Magician style robotic arm simulated in **Godot 4 / GDScript**. The arm has a
rotating base, a rear arm, a forearm, a wrist and an end-effector rotation, swappable
end effectors, a command queue that can be recorded, saved and replayed, live sensor
telemetry with graphs, and a control GUI that builds itself from the robot definition.

![Running the pick-and-place program](screenshot.png)

---

## Documentation

| Document | What it covers |
| --- | --- |
| [Usage](docs/usage.md) | Install, run, first start, controls, file locations, troubleshooting |
| [Patterns](docs/patterns.md) | Every pattern, its use case, collaborators and trade-offs |
| [UML](docs/uml.md) | Component, class, state and sequence diagrams |
| [Evaluation](docs/evaluation.md) | Proposal metrics, measured evidence and limitations |
| [Resources](docs/resources.md) | Foreign libraries, assets, tools and licences |
| [Extending](docs/extending.md) | Additive recipes for every plug-in family |
| [AI usage](AI_USAGE.md) | Tool cards, use cases and verification |
| [Presentation](presentation/presentation.pdf) | 16:9 TU Graz ITI Beamer deck ([source](presentation/presentation.tex)) |

---

## Run the simulation

**Tested with:** Godot **4.7.2 stable (standard edition, GDScript; not .NET)**, Windows 11,
GL Compatibility renderer. No plugins, assets or network access are needed.
`project.godot` is in the **repository root** (the folder you get from `git clone`).

**A. Editor.** Open Godot's Project Manager, choose *Import*, select `project.godot`, open
the project and press **F5**. The first open imports the project (a few seconds).

**B. Terminal** (from the repository root; use the full path to the Godot executable if
`godot` is not on `PATH`):

```bash
godot --headless --path . --import   # first run only: builds the class_name cache
godot --path .                       # opens the 1440x900 simulation window
```

You should see the grey 3D arm on a floor with an orbit camera, a control panel with one
slider per joint, a queue panel, and a live telemetry graph.

**60-second smoke test** (expected results are from reading the code; the graphical steps were
not clicked through by the reviewer, only a 180-frame launch with no errors was run):

1. Drag the *Shoulder* slider (or hold `W`): the arm tilts and the joint's value changes.
2. Watch the sensor readout and graph: joint-position values change with the motion.
3. Press `H`: the arm returns to the home pose.
4. Press `T`. In the queue panel pick *Pick and place* in the demo list and click *Load demo*,
   then *Run*: the arm carries the cube to the second spot. *Pause* / *Resume* (or `P`) stop and
   continue; the emergency stop freezes the arm until it is reset.

**Reset before a demo:** a design saved earlier on this PC is loaded instead of the shipped arm.
Click *Restore the original design* in the design panel to get the stock arm back.

Headless tests are separate (see *Testing*); they open no window.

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
| `T` | Reset the cube to the pick spot |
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
`RobotView.refresh(snap)` and `MainUI.refresh(snap)`. Controllers call facade methods for
model changes; `QueuePanel` also calls `ProgramStore` / `TelemetryExporter` for load and
export. The GUI never holds authoritative state, so the same model objects are reused by
the tests.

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

### Picking up objects
The arm can pick up the cube that lies on the **pick spot** and put it down on the **place
spot** (both are drawn on the floor; `T` or *Reset objects* puts the cube back).

- `core/world/` - `Workpiece` (a cube: size and position) and `Workspace` (the marked spots
  and the pieces). Every simulation step the workspace is told where the tool's grip point is
  (`RobotModel.get_grip_point()`) and which tool is mounted. A free piece within 3 cm of the
  grip point is grabbed as soon as the tool says it holds a piece of that size, a held piece
  follows the grip point, and a released piece falls to the floor.
- Each tool decides for itself when it holds something: `Tool.holds(width, was_holding)`.
  The gripper holds once its fingers touch the cube, the suction cup once the vacuum is
  built up. The tool-independent actions `grip` and `release` map to `close`/`open` (gripper)
  and `on`/`off` (suction), so one program works with either tool.
- `core/robot/arm_kinematics.gd` - inverse kinematics: the joint angles that put the grip
  point on a world position with the tool pointing straight down. Link lengths and limits
  come from the robot definition.
- `core/command/pick_and_place_planner.gd` - turns "move the piece from where it is to the
  other spot" into a program of ordinary commands (home, move above, descend, grip, lift,
  carry, descend, release, lift, home). The **automatic cycle** plans a new program for every
  pass from the piece's current position, so it carries the cube to the place spot, then back
  again, and picks it up wherever it was left. The *Pick and place* entry of the demo list
  enqueues the same planned program.
- The spots and the pieces are data: the `workspace` block of `data/robots/dobot_magician.json`.

### Designing the robot in the running app
The **Design robot** button (top centre) opens a panel to change the arm while the app runs:

- **Add a joint** anywhere in the chain (after the base, between two joints, or at the end):
  name, rotational or prismatic, axis, link length, limits and speed. A rod is drawn for the
  link, the joint gets its own slider, the sensors that cover "all joints" pick it up, and it
  is sent home with the rest. A prismatic joint works in millimetres, a rotational one in
  degrees (`Joint.to_display()`); joint-move commands and program files use the same numbers.
- **Add a sensor** of any registered type (joint position, joint tracking error, motor load,
  tool position, tool opening, ...), optionally limited to one joint. New channels show up in
  the telemetry graph and the CSV export.
- **Add a grip** of any registered type (gripper, suction cup) with its own name and speed.
- **Save / restore**: a saved design (`user://designs/<robot>.json`) is loaded the next time
  the app starts; restoring deletes it and goes back to `data/robots/`.

How it works: the robot is a plain definition Dictionary (the robot JSON). `RobotDesigner`
(`core/design/`) validates the input and edits that Dictionary, returning an error text for
the GUI; `Simulation.apply_design()` rebuilds the model from it, carries the pose, the queue,
the cube, the active grip, the clock and an active emergency stop over, and announces `design_changed`. The 3D view, the
control panel, the queue panel and the graph rebuild themselves from the new `RobotSpec`
(Observer pattern, the panels and views are not hard-wired to five joints). The exception is the
keyboard: its keys cover the five stock joints only, so an added joint is moved with its slider.
The inverse kinematics of the automatic cycle uses a closed form for the plain arm and a
damped least-squares search when joints were inserted, so the cube is still picked up.

Types of grips and sensors that do not exist yet are still new `.gd` files (see
`docs/extending.md`); they appear in the drop-down lists of the panel automatically.

### Strategy
`core/control/control_strategy.gd` decides how the arm is driven each tick: **manual**
(sliders/keyboard), **command queue** (runs the queue once) and **automatic cycle** (plans
a pick-and-place program and loops it, see "Picking up objects"). The queue strategies
share a skeleton (`ProgramStrategy`, a Template Method). Strategies work on a small
`ControlContext` (robot + queue + workspace), not on the whole `Simulation`. `allows_manual_input()` is what the GUI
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
| add a grip type | new tool + its states in `core/robot/tools/` | 3–6 small files, no edits elsewhere |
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
godot --headless --path . --import   # once, after scripts were added/removed
godot --headless --path . --script res://tests/run_tests.gd
```

`run_tests.bat` / `run_tests.sh` do both steps (pass the path of your Godot executable as the
first argument). The `--import` step refreshes the `class_name` cache, which a headless run
cannot rebuild by itself.

Exit code `0` means everything passed; failures are printed with the assertion that
broke and the process exits with `1`. Latest run: **171 tests, 674 assertions,
171 passed, 0 failed (a few seconds)**.

The runner discovers every `tests/test_*.gd` suite, runs every `test_*` method and reports
per-test results.

What is covered:

* `test_robot_model.gd` - forward and inverse kinematics, joint limits/clamping, homing,
  emergency stop (including refused targets while frozen), state transitions and
  state-owned status text, JSON definition loading.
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
* `test_design.gd` / `test_design_robustness.gd` - runtime joint/sensor/grip design,
  invalid input and state carry-over.
* `test_input_guard.gd` - keyboard control is ignored while typing in a field.
* `test_pick_up.gd` - workpiece pickup/release and pick-and-place planning.

The tests exercise the core only: they never load a scene, create a window or render a
frame. Rendering and GUI wiring are not unit-tested; they were verified by running the
simulation and inspecting the result.

---

## Presentation

The 16:9 TU Graz ITI Beamer deck is in [`presentation/presentation.pdf`](presentation/presentation.pdf),
with its source in [`presentation/presentation.tex`](presentation/presentation.tex). The theme assets are
included; compile from `presentation/` with `tectonic presentation.tex` (or `latexmk -pdf`).
The [15-minute speaking plan](presentation/SPEAKING.md) maps the the slides to the
course time limit and lists what to skip when rehearsing.

## Evaluation metrics

* **Scalability** — joints are data; the kinematic chain is built iteratively, so extra
  links work without code changes. Registries add new tools, sensors, commands and
  strategies without editing the core.
* **Documentation** — this file, the focused docs (`usage`, `patterns`, `uml`,
  `evaluation`, `resources`, `extending`), eight UML diagrams, and doc comments on
  every core class describing its pattern role.
* **Testability** — core is engine-independent and covered by headless unit tests; the
  GUI observes the same objects.
* **Coupling** — dependencies point one way (`ui`/`scenes` → `core`). The model never
  imports from `ui` or `scenes`, holds no Node references and talks through events;
  views see only `RobotSpec` and `SimulationSnapshot`.
* **Cohesion** — one job per class: `Joint` moves a value, `CommandQueue` sequences
  commands, `TelemetryRecorder` buffers samples, `ControlStrategy` decides input
  ownership, `RobotView` draws.
* **Extension cost** — measured by the table above: 0–6 new files (most paths 1),
  no edits to existing code, no GUI work for the advertised extensions.
* **Engine independence** — the model and its tests run with `--headless`, with no scene
  tree and no file access inside `core/`.

## Known limitations

* The inverse-kinematics solver is purpose-built for a downward tool and the
  pick/place pose; it is not a general 6-DOF solver.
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
