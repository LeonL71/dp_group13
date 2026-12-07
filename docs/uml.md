# UML diagrams

The diagrams below are generated from PlantUML sources in [`docs/uml/`](uml/).
They describe the layers, the domain model, the control model, the two state
machine families and three runtime sequences. The goal is to make the pattern
roles and the dependency direction visible, not to list every method in the
project.

The two diagrams under `presentation/figures/` are a deliberately simplified
subset for the 15-minute talk; this page and `docs/uml/` are the canonical,
fuller views.

The project is written in GDScript, so the class diagrams use the UML notation
that maps naturally to it:

* `+` public, `#` protected.
* `*--` composition, `o--` aggregation, `-->` association, `..>` dependency,
  `<|--` generalisation.
* Weak references (Observer observers, state-to-machine, tool/sensor-to-robot)
  are noted in the diagram text; GDScript has no separate UML arrow for them.
* The `Observer` protocol is duck-typed (`on_notify(event, payload)`), so it is
  drawn as a class with a note rather than a formal interface.

---

## 1. Component view — layers and dependency direction

![Component and layer diagram](uml/uml_components.png)

Reading the diagram:

* `core/` is the centre. It imports nothing from `io/`, `ui/` or `scenes/`.
* `io/` is the only layer that touches the file system. `RegistryLoader` does
  create a `core/` type (`Registries`), which is an inward dependency;
  `DesignStore` writes and restores robot designs without the core knowing;
  `ScriptScanner` finds the plug-in scripts that `RegistryLoader` registers.
* `ui/` and `scenes/` depend on `core/` through `Simulation`, `RobotSpec` and
  `SimulationSnapshot`. `DesignPanel` also uses `DesignStore` and `RobotLoader`
  for import/restore; `InputGuard` keeps key repeats out of the panels.
  `scenes/main.gd` is the composition root and the only place that knows every
  layer.
* `core/` also contains the runtime designer (`RobotDesigner`), the IK helper
  (`ArmKinematics`), the pick-and-place world (`Workspace` / `Workpiece`) and
  the `PickAndPlacePlanner`. `Simulation` is the only facade over all of them.
* `tests/` drive `core/` and `io/` without a window or a scene.

The note states the core rule: **`core/` imports nothing from `io/`, `ui/` or
`scenes/`**, and outer layers depend inward through `Simulation`.

---

## 2. Domain model — robot, tools, sensors and states

![Domain class diagram](uml/uml_domain.png)

What to look for:

* `RobotModel` composes the joint chain, the mounted tools and the robot state
  machine. `Joint` owns its motion profile. `Tool` owns its own state machine.
* `StateMachine` aggregates `State` objects. `RobotState`, `GripperState` and
  `SuctionState` are the three concrete state families; the note lists the four
  states in each family. The full state transitions are in section 4.
* `TelemetryRecorder` observes `RobotModel` (`robot_ticked`) and aggregates
  `Sensor`s. `Sensor` reads the robot through a weak reference.
* `Workspace` owns the pick/place spots and the `Workpiece` instances; it asks
  the mounted tool for its grip width rather than hard-coding a tool type.
* `ArmKinematics` is a stateless helper: closed form for the five-axis arm and
  damped least squares once extra joints have been inserted. It reads the robot
  chain and is used by the planner, not owned by the robot.
* `Observable` is the subject side of the Observer pattern. `RobotModel` and
  `StateMachine` inherit it; observers are any objects with `on_notify`.

The domain model has no Godot nodes, no file access and no UI types. That is the
part that runs headlessly in the test suite.

---

## 3. Control model — facade, commands, strategies and registries

![Control class diagram](uml/uml_control.png)

What to look for:

* `Simulation` is the facade. It owns the robot, the queue, telemetry, the
  active strategy, the registries and the workspace. It builds one `RobotSpec`
  and copies one `SimulationSnapshot` per frame.
* `RobotDesigner` edits a robot definition at runtime; `Simulation.apply_design()`
  rebuilds the model while carrying the pose, queue and workpieces over.
* `PickAndPlacePlanner` turns a workspace state into ordinary commands and uses
  `ArmKinematics` for the tool-down poses. `AutoCycleStrategy` calls it once per
  loop; the demo buttons call it through `Simulation`.
* `CommandQueue` aggregates `Command` objects and rebuilds them from JSON through
  `Registries.command_from_dict()`. The four concrete command kinds are the
  plug-in family in `core/command/kinds/`.
* `ControlStrategy` is the Strategy contract. `ManualStrategy` is the direct-drive
  strategy; `ProgramStrategy` is the Template Method base for the two queue
  strategies, `QueueStrategy` (run once) and `AutoCycleStrategy` (loop).
* `ControlContext` is the narrow interface a strategy receives: robot, queue and
  workspace, not the whole simulation.
* `Registries` bundles five `Registry` instances (tools, sensors, commands,
  strategies, profiles). The registries are injected; there are no static caches.

---

## 4. State machines

### 4.1 Robot

![Robot state machine](uml/uml_state_robot.png)

The robot starts in `Idle`. A joint target moves it to `Moving`; when all joints
reach their targets it returns to `Idle`. `home` enters `Homing`, which applies
the home pose and waits until the joints stop. `estop` enters `Fault` from any
state; `Fault.freezes_motion()` is true and every event except `reset` is
ignored. `reset` returns to `Idle`.

The important design point is that the transitions, the status text, the
transitional flag and the freeze behaviour live in the state classes. The robot
never switches on a state id.

### 4.2 Tools

![Tool state machines](uml/uml_state_tools.png)

The gripper has two stable states (`Open`, `Closed`) and two transitional states
(`Opening`, `Closing`). The suction cup has the same shape with `Off` / `On` and
`SpinningUp` / `SpinningDown`. A transitional state reports
`is_transitional() = true`, which is what makes `Tool.is_busy()` true and what a
queued `tool` command waits for.

A new grip type brings its own state set. The existing gripper and suction states
do not change.

---

## 5. Sequence diagrams

### 5.1 Manual joint control and frame refresh

![Manual control sequence](uml/uml_seq_manual.png)

The user drags a slider; `ControlPanel` sends `set_manual_joint` to the
`Simulation` facade. The facade checks `allows_manual_input()` before forwarding
the target to the robot, which clamps it in the joint. Each rendered frame,
`main.gd` advances the simulation in fixed 1/120 s steps, takes one snapshot and
passes it to the 3D view and the GUI. The panel updates its readout unless the
slider is focused (so it does not fight the user's drag).

### 5.2 Running a queued program

![Queue execution sequence](uml/uml_seq_queue.png)

`Run` asks the facade to start the queue; the facade switches to the `queue`
strategy, whose `on_enter()` starts the queue. Every fixed simulation step the
strategy ticks the queue, the queue executes the first command once and then
updates it until it returns true, and the robot ticks its joints. The queue
notifies `queue_changed` / `queue_finished`; `Simulation` relays the events to
`QueuePanel`, which rebuilds its list and status.

The sequence also shows the pause rule: the queue's status is explicit, and only
`AutoCycleStrategy` starts a finished queue again.

### 5.3 Saving and loading a program

![Program persistence sequence](uml/uml_seq_program.png)

Saving asks the facade for the queue as an array of dictionaries, then hands it
to `ProgramStore`, which writes JSON. Loading reads the JSON, hands the command
array back to the facade, and the queue rebuilds each command through
`Registries.command_from_dict()`. `ProgramStore` never sees a `Command` object;
the simulation never touches the file system.

---

## 6. Diagram sources

| Diagram | PlantUML source |
| --- | --- |
| Component view | [`uml/uml_components.puml`](uml/uml_components.puml) |
| Domain classes | [`uml/uml_domain.puml`](uml/uml_domain.puml) |
| Control classes | [`uml/uml_control.puml`](uml/uml_control.puml) |
| Robot states | [`uml/uml_state_robot.puml`](uml/uml_state_robot.puml) |
| Tool states | [`uml/uml_state_tools.puml`](uml/uml_state_tools.puml) |
| Manual sequence | [`uml/uml_seq_manual.puml`](uml/uml_seq_manual.puml) |
| Queue sequence | [`uml/uml_seq_queue.puml`](uml/uml_seq_queue.puml) |
| Save/load sequence | [`uml/uml_seq_program.puml`](uml/uml_seq_program.puml) |

### Regenerating the diagrams

The PNGs are committed so the documentation works offline. To regenerate them,
install [PlantUML](https://plantuml.com/) (the renderer used here was 1.2024.8,
GPL-3.0, a documentation tool only — it is not a runtime dependency), then run:

```bash
cd docs/uml
java -jar /path/to/plantuml.jar -tpng -o . *.puml
```

The class/component/state diagrams contain `!pragma layout smetana`, which avoids
a separate Graphviz installation. Sequence diagrams do not need the pragma.

If a class or relationship changes, update the `.puml` source and re-render. The
diagrams are hand-maintained; they are not generated from the GDScript
automatically.
