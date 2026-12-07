# Design patterns — roles, use cases and trade-offs

This document is the detailed pattern catalogue for the simulation. It answers
three questions for every pattern:

1. **What is the pattern?** (intent, in one or two sentences)
2. **Where is it used?** (the concrete classes and files)
3. **What use case does it serve here?** (the scenario a maintainer would hit)

The short version is in the [README](../README.md#patterns); the UML versions are
in [`docs/uml.md`](uml.md).

The four patterns named in the proposal are **MVC**, **Observer**, **State** and
**Strategy**. The project also uses **Command**, **Template Method**, **Registry**
(a plug-in registry), **Facade**, **read models** and a **composition root**.
Those supporting patterns are documented because they carry part of the design,
not because every pattern in the book was forced into the code.

---

## At a glance

| Pattern | Kind | Main participants | Concrete use case in this project |
| --- | --- | --- | --- |
| MVC | Architectural | `Simulation` / `RobotView`, `MainUI` / `ControlPanel`, `QueuePanel`, `DesignPanel` | GUI and 3D view observe one model without owning its state |
| Observer | Behavioural | `Observable`, `RobotModel`, `CommandQueue`, `Simulation`, panels, `TelemetryRecorder` | Telemetry samples every tick; queue/tool changes refresh the GUI |
| State | Behavioural | `StateMachine`, `State`, robot/tool states | Idle/moving/homing/fault; gripper and suction state sets |
| Strategy | Behavioural | `ControlStrategy`, manual/queue/auto-cycle strategies | Switch between manual control, one-shot queue and looping demo |
| Template Method | Behavioural | `ProgramStrategy` + `QueueStrategy` / `AutoCycleStrategy` | Both queue-driving strategies share the pause-safe skeleton |
| Command | Behavioural | `Command`, four command kinds, `CommandQueue` | Record, serialise, save and replay robot steps |
| Registry | Architectural / plug-in | `Registry`, `Registries`, `RegistryLoader`, `ScriptScanner` | Add a tool, sensor, command, strategy or profile by dropping in its files |
| Facade | Structural | `Simulation` | One narrow entry point for the GUI, the 3D view and tests |
| Read model / DTO | Architectural | `RobotSpec`, `SimulationSnapshot` | Views build from a static description and refresh from a per-frame copy |
| Composition root / DI | Architectural | `scenes/main.gd`, `TestCase` fixtures | No global singletons; the model and its registries are injected |

### Anti-patterns avoided

* **God object:** `Simulation` is a facade, not a home for every rule. Robot,
  queue, telemetry, states, tools and workspace each own their behaviour;
  `QueuePanel` and `DesignPanel` are the deliberate practical exceptions that
  also call the I/O adapters.
* **Cut-and-paste programming:** one state machine, one command protocol, one
  strategy skeleton and one registry family are reused; concrete variants add
  data or a small subclass instead of copying the controller.
* **Global service locator / autoload soup:** there are no autoloads; `main.gd`
  is the composition root and tests inject their own registries.
* **Over-engineering:** patterns are used where variation exists (joints,
  tools, commands, strategies); simple data stays a `Dictionary` or `Array`.

---

## MVC — Model-View-Controller

### Intent

Separate the application state and rules (model) from how it is displayed (view)
and how user input changes it (controller), so the same model can be driven by a
GUI, a test or another renderer.

### In this project

| Role | Classes | Responsibility |
| --- | --- | --- |
| Model | `core/simulation.gd` (facade), `RobotModel`, `Joint`, `Tool`, `CommandQueue`, `Sensor`, `ControlStrategy` | All state and rules; no UI, no scene tree, no file I/O |
| Read models | `RobotSpec`, `SimulationSnapshot` | Static description and one-frame state for the views |
| View | `RobotView`, `ToolView`, `TelemetryGraph`, the display half of the panels | Draw the snapshot; never own authoritative state |
| Controller | `ControlPanel`, `QueuePanel`, `DesignPanel`, `scenes/main.gd` | Translate input into facade calls |

`MainUI` is the GUI root: it owns the three panels and forwards
`refresh(snapshot)`. `scenes/main.gd` is the composition root and the frame loop:
it advances the simulation, takes one snapshot, then refreshes the 3D view and the
GUI. Views are **pull** views: they do not subscribe to every joint change; they
read the snapshot once per frame. The few discrete changes (a tool swap, the queue
being edited) are pushed through the Observer pattern.

### Use case

A developer wants to add a second renderer (for example a 2D schematic or a
different engine). They implement `build(simulation)` and `refresh(snapshot)`
against `RobotSpec`/`SimulationSnapshot`; `core/` does not change. In the same
way, a test constructs `Simulation`, calls methods and reads the snapshot without
creating a window.

### Why this pattern

* The model is the part with the interesting rules; it should not be entangled
  with Godot nodes.
* One snapshot per frame is cheap and makes the display deterministic.
* The GUI can be restyled or replaced without touching the model.

### Trade-offs

* View and controller are often the same Godot `Control` class
  (`ControlPanel`, `QueuePanel`, `DesignPanel`). That is pragmatic MVC, not a pure
  three-class split; it keeps the panels self-contained but mixes two reasons to change.
* The model exposes a broad facade; MVC does not dictate how narrow it is.
* Pulling a snapshot every frame allocates an object per frame. That is
  negligible at this scale and makes the data flow explicit.

---

## Observer — subject / observer

### Intent

Let interested objects react to changes without the subject knowing who they
are, so publishers and subscribers can be added or removed independently.

### In this project

`core/observer/observable.gd` is a small subject:

```gdscript
func attach(observer: Object) -> bool
func detach(observer: Object) -> bool
func notify(event: StringName, payload: Dictionary = {}) -> void
```

An observer is **any object with** `on_notify(event, payload)`. The method is
deliberately not called `on_event`: that name belongs to `State`, where it means
"try to consume this event" and returns a bool. Observers are stored as
`WeakRef`s, so a subject never keeps an observer alive.

### Event catalogue

| Publisher | Event | Payload | Subscribers | Why |
| --- | --- | --- | --- | --- |
| `RobotModel` | `robot_ticked` | `delta`, `frozen` | `TelemetryRecorder` | Sample every sensor once per tick; the robot does not know telemetry exists |
| `RobotModel` | `tool_changed` | `index` | `Simulation` (relay) → `RobotView` | Rebuild the mounted tool's 3D meshes |
| `CommandQueue` | `queue_changed` | `{}` | `Simulation` (relay) → `QueuePanel` | Rebuild the command list and status |
| `CommandQueue` | `queue_finished` | `count` | `Simulation` (relay) → `QueuePanel` | Report completion |
| `CommandQueue` | `command_started`, `command_finished` | `index`, `description` | none currently | Available for logging, undo or a future timeline view |
| `Simulation` | `queue_changed`, `queue_finished`, `tool_changed` | relayed | `QueuePanel`, `RobotView` | One subscription point for the GUI |
| `Simulation` | `strategy_changed` | `id`, `name` | `ControlPanel` | Clear a stale "switch to manual" hint |
| `StateMachine` | `state_changed` | `from`, `to`, `payload` | tests / future HUD | Observe transitions without polling |

Continuous values (joint angles, telemetry history) are **polled** through
`SimulationSnapshot`; discrete changes are **pushed** through events. Mixing the
two would either flood the event bus with per-frame noise or force views to poll
for rare changes.

### Use case

A new logging panel should record queue completion. It implements
`on_notify("queue_finished", payload)`, attaches to `Simulation`, and is kept
alive by the panel tree. `CommandQueue` and `Simulation` do not change. The same
mechanism lets `TelemetryRecorder` sample sensors without the robot importing a
recorder.

### Why this pattern

* It keeps the model free of GUI and telemetry dependencies.
* It supports multiple views of the same model (3D, list, graph).
* Weak references avoid the reference cycles that Godot's reference counting
  cannot free (`simulation -> queue -> simulation`, `state -> machine -> state`,
  `tool -> robot -> tool`).

### Trade-offs

* Events are strings; a typo is a runtime miss, not a compile error. The events
  are few and centralised in constants/comments.
* Weak observers must be kept alive by their owner. This is documented in
  `Observable`; views are nodes held by the scene, and the test collector is held
  by the test.
* Event flow is harder to follow than a direct call, which is why the event
  catalogue and sequence diagrams exist.

---

## State — object behaviour as states

### Intent

Let an object change its behaviour when its internal mode changes, without
switching on mode ids in the object's methods.

### In this project

`State` is the behaviour contract; `StateMachine` owns the states and the current
one. Everything that differs between states lives in the state:
`on_enter`, `on_exit`, `on_update`, `on_event`, `status_text()`,
`is_transitional()` and `freezes_motion()`.

| Owner | States | Events | Notes |
| --- | --- | --- | --- |
| `RobotModel` | `idle`, `moving`, `homing`, `fault` | `home`, `estop`, `reset` | `fault` freezes motion; all events except `reset` are ignored |
| `GripperTool` | `open`, `closed`, `opening`, `closing` | `open`, `close`, `toggle` | `opening` / `closing` are transitional |
| `SuctionTool` | `off`, `spinning_up`, `on`, `spinning_down` | `on`, `off`, `toggle` | `spinning_*` are transitional |

The owner never does `match get_state_id()`. It asks the machine:

```gdscript
robot.is_frozen()            # state_machine.freezes_motion()
tool.get_status()            # state_machine.get_status_text()
tool.is_busy()               # state_machine.is_transitional()
```

### Use case

The gripper needs a new "closing" mode with its own wording and a busy flag.
`GripperClosingState` implements `status_text()`, `is_transitional()` and its own
transition conditions. `Tool` keeps calling `state_machine`; no `if state == ...`
is added. A new grip type brings its own state classes (see the suction cup),
without touching the gripper or the GUI.

### Why this pattern

* Emergency-stop behaviour is local: `RobotFaultState.freezes_motion()` returns
  true and `on_event` refuses everything except `reset`.
* Tool status text is local: the GUI shows what the active state says.
* Adding a state does not grow a conditional in the owner.

### Trade-offs

* Many small classes. For four states per owner this is fine; for two states it
  would be overkill.
* State objects hold a weak reference to their owner to avoid cycles; the owner
  holds the machine and the machine holds the states.
* `idle` and `moving` mostly mirror the joints; the states with real behaviour are
  `homing` and `fault` (documented as a limitation).

---

## Strategy — interchangeable control algorithms

### Intent

Define a family of algorithms, encapsulate each one behind a common interface and
make them interchangeable at runtime.

### In this project

`ControlStrategy` is the contract. `Simulation` owns one active strategy and
creates it through the registry.

| Strategy id | Class | Behaviour | Manual input | Loops? |
| --- | --- | --- | --- | --- |
| `manual` | `ManualStrategy` | Sliders and keyboard set joint targets; pauses a running queue | yes | n/a |
| `queue` | `QueueStrategy` | Runs the recorded queue once | no | no |
| `auto_cycle` | `AutoCycleStrategy` | Generates and loops a pick-and-place program | no | yes |

Strategies receive `ControlContext` (`robot` + `queue` + `workspace`), not the whole
`Simulation`. `allows_manual_input()` is what the GUI asks before writing to the
arm. The GUI builds its dropdown from `RobotSpec.strategies`, which
`Simulation` builds by probing the registry, so a new strategy appears
automatically.

### Use case

A demonstration mode should wave the base joint. Add
`core/control/strategies/sinusoid_strategy.gd`; the registry finds it, the
dropdown lists it, the number keys select it, and `update(delta)` sets joint
targets. No existing strategy or GUI file changes. Or: a user switches from
manual to automatic at runtime; the queue strategy starts a recorded program, and
switching back to manual pauses the queue instead of losing its position.

### Why this pattern

* The arm can be driven by different policies without branching in
  `Simulation.tick`.
* The queue strategies share a skeleton (Template Method) and differ only in when
  they start a program.
* The GUI only asks "may I set a joint?" rather than knowing which mode is active.

### Trade-offs

* Strategy instances are recreated on every `set_strategy()`; any per-mode state
  must be reinitialised in `on_enter` or stored in the context. That is documented
  in the extending guide.
* A strategy can accidentally restart a paused queue; `ProgramStrategy` centralises
  the pause rule so subclasses do not repeat it.
* Strategy and State look similar. The distinction is intentional: the **client**
  chooses a strategy (manual/queue/auto); an owner transitions between states
  (idle/moving/fault). Strategies never switch to another strategy themselves.

---

## Template Method — the queue strategy skeleton

### Intent

Define the skeleton of an algorithm in a base class and let subclasses fill in
specific steps without changing the order.

### In this project

`ProgramStrategy` fixes the order:

```gdscript
func on_enter() -> void:
    if queue is paused: queue.resume()
    else: _on_entered()          # hook

func update(delta: float) -> void:
    _prepare_queue()             # hook
    queue.tick(delta, robot)
```

* `QueueStrategy._on_entered()` starts a non-empty idle queue.
* `QueueStrategy._prepare_queue()` starts it if the mode became active while idle.
* `AutoCycleStrategy._on_entered()` loads a program if the queue is empty.
* `AutoCycleStrategy._prepare_queue()` starts a finished/idle queue again; this is
  the only strategy that loops, on purpose.

The pause rule ("never restart a PAUSED queue in a hook") is written once in the
base class and documented in the hooks.

### Use case

A "run once, then stop" strategy and a "run forever" strategy share 90% of their
code. The base class prevents one of them from forgetting the pause rule. A third
queue-driving strategy only fills two hooks.

### Trade-offs

* Inheritance is tighter than composition. There are only two queue strategies
  and the skeleton is small; the duplication it removes is the pause logic, which
  is easy to get wrong.
* A future strategy that needs a different tick order cannot use this base. It
  can extend `ControlStrategy` directly.

---

## Command — queued, serialisable operations

### Intent

Encapsulate a request as an object, so it can be queued, logged, serialised,
replayed and (in the future) undone.

### In this project

`Command` defines `execute(robot)`, `update(delta, robot)`, `describe()`,
`to_dict()`, `configure()` and `is_valid_for(robot)`. The four kinds live in
`core/command/kinds/` and are discovered by the registry:

| Type id | Class | What it does |
| --- | --- | --- |
| `joint_move` | `JointMoveCommand` | Sets absolute joint targets (degrees in JSON) and waits until they arrive |
| `tool` | `ToolCommand` | Triggers a tool action (`close`, `open`, `on`, `off`, ...); waits while the tool is busy |
| `wait` | `WaitCommand` | Waits for a duration |
| `home` | `HomeCommand` | Runs the homing motion and waits for it to finish |

`CommandQueue` runs one command at a time: `execute()` once, then `update()` each
tick until it returns true. The queue has an explicit status
(`IDLE`, `RUNNING`, `PAUSED`, `FINISHED`) so a pause is not mistaken for a stop.

### Use case

A user records "Add current pose", "Add wait", "Add tool step" in the GUI, saves
the queue as JSON, clears it, and loads it again. The commands rebuild through
`Registries.command_from_dict()`; `ProgramStore` only stores dictionaries. A demo
program (pick-and-place, square) is the same array-of-dictionaries shape, so it
runs through exactly the same path.

### Why this pattern

* The queue does not switch on command type; each command owns its completion
  condition.
* Save/load is a pure data round-trip.
* A future undo stack or macro recorder has a natural unit.

### Trade-offs

* Each command is a class even for a one-line wait; that is the price of
  serialisation and independent completion.
* `is_valid_for(robot)` must be implemented for commands that refer to joints or
  tools; the queue rejects invalid commands instead of silently doing nothing.
* New command types are queued and saved automatically but do not get a recording
  button unless the panel is extended.

---

## Registry — a plug-in point per extension family

### Intent

Keep a map from a stable type id to an implementation, so new implementations can
be registered or discovered without editing the code that uses them.

### In this project

`Registry` is one generic class: it maps `type_id()` to a script, checks the base
class, and creates instances. `Registries` bundles five of them and adds typed
factories (`create_tool`, `create_sensor`, `create_command`,
`create_strategy`, `create_profile`, `command_from_dict`). `RegistryLoader`
fills them from five folders; `ScriptScanner` does the file access.

| Registry | Base class | Default | Folder scanned | Consumer |
| --- | --- | --- | --- | --- |
| tools | `Tool` | `gripper` | `core/robot/tools/` | `RobotModel._build_tools` |
| sensors | `Sensor` | none (`build_sensors` falls back to `end_effector`) | `core/sensor/kinds/` | `Simulation._build_sensors` |
| commands | `Command` | none | `core/command/kinds/` | `CommandQueue` + `Simulation.enqueue_dict` |
| strategies | `ControlStrategy` | `manual` | `core/control/strategies/` | `Simulation.set_strategy` |
| profiles | `MotionProfile` | `linear` | `core/robot/profiles/` | `RobotModel._build_joints` |

The registries are ordinary objects, created by the composition root and injected
into the simulation. There are no static caches, autoloads or `reload()` calls.
The same object can be built with only the plug-ins a test wants.

### Use case

A team wants a temperature sensor. Add `core/sensor/kinds/temperature_sensor.gd`,
add `{"type": "temperature"}` to the robot's `sensors` array, and the graph shows
its channel. No GUI, recorder or simulation change. The same recipe works for a
new strategy, command or motion profile. The extension cost is one file plus one
data entry.

### Why this pattern

* It is the main enabler of the Open-Closed Principle in this codebase.
* It keeps the GUI data-driven: `RobotSpec` describes the tools and strategies,
  the panels build widgets from that list.
* Tests can inject a minimal registry without scanning the file system.

### Trade-offs

* Discovery is runtime: a missing `class_name` or a file outside the scanned
  folder is not a compile error. The `--import` step refreshes Godot's class
  cache; this is documented.
* The type id must be unique and stable, because it is also the JSON `type` value.
* `ScriptScanner` scans only top-level files in each folder, which is why a tool's
  state classes can live in a subfolder next to the tool.
* A new tool needs a `ToolView` builder for custom geometry; unknown kinds fall
  back to a block.

---

## Facade — one entry point for the model

### Intent

Provide a unified, higher-level interface to a subsystem, so clients do not have
to wire its parts together.

### In this project

`Simulation` owns the robot, queue, telemetry, sensors, strategy and registries.
Clients call `set_manual_joint`, `start_queue`, `pause_queue`, `emergency_stop`,
`export_program`, `load_program_data`, `snapshot`, etc. They do not need to know
that a manual command goes through `ControlStrategy` → `RobotModel` → `Joint`, or
that a queue command goes through `CommandQueue` → `Command`.

`ControlContext` is a narrower facade for strategies: only the robot, the queue
and the workspace, not the whole simulation.

### Use case

A new panel needs a Home button. It calls `simulation.home()`; it does not need a
reference to the robot state machine or the home pose. A test drives the same
facade without building the GUI.

### Trade-offs

* The facade is broad (setup, time, snapshots, manual control, queue control,
  program data). It is cohesive around "drive one simulation", but it is the
  largest class.
* Some fields are public for tests and advanced panels; a stricter API would use
  read-only accessors.

---

## Read models — `RobotSpec` and `SimulationSnapshot`

### Intent

Give views exactly the data they need, in a form they can use, without exposing
the live model.

### In this project

* `RobotSpec` is built once by `Simulation.setup()`. It contains the robot name,
  joint ids/names/limits/visual blocks, mounted tools and available strategies.
  Views use it to **build** themselves.
* `SimulationSnapshot` is copied once per frame. It contains joint values,
  transforms, moving flags, robot state, active tool, queue status and strategy
  information. Views use it to **refresh**.
* Both are plain classes with public fields; no behaviour, no engine nodes.

### Use case

`RobotView` builds one pivot per joint from `RobotSpec` and copies transforms from
the snapshot each frame. It never holds a `Joint`, so a model change cannot
silently mutate the view. `ControlPanel` builds sliders from the spec and updates
them from the snapshot.

### Trade-offs

* A snapshot allocation per frame; negligible here, and it makes the pull model
  explicit.
* The spec duplicates presentation data from the JSON definition. That is
  intentional: `Joint` stays free of rendering data.
* A view that needs a new field must add it to the snapshot/spec and fill it in one
  place; that is a small, visible change.

---

## Composition root and dependency injection

### Intent

Build the object graph once, at the edge of the application, and pass
dependencies in instead of reaching for globals.

### In this project

`scenes/main.gd` is the composition root:

```text
RobotLoader.load_definition(ROBOT_ID)
RegistryLoader.load_default()
Simulation.setup(definition, registries)
RobotView.build(simulation)
MainUI.setup(simulation)
```

There are no autoloads, no static caches and no `get_node()` lookups in `core/`.
Tests use `TestCase.make_registries()` and `make_simulation()` to build their own
graph. `Registries` is injected into `Simulation.setup`, then handed to the robot
and the queue.

### Use case

A test wants a custom sensor registry. It creates `Registries.new()`, registers
only the sensor it needs, and calls `Simulation.setup(definition, registries)`.
No global state leaks between tests, and two simulations can coexist.

### Trade-offs

* The composition root knows every layer. That is expected; it contains no
  business logic.
* Passing `Registries` through constructors/configure calls is more verbose than a
  singleton. The verbosity buys test isolation and multiple robots.

---

## How the patterns work together

A manual slider drag and a queued program take different paths through the same
object graph:

```text
Manual:  ControlPanel → Simulation → ControlStrategy(manual) → RobotModel → Joint
Queue:   QueuePanel → Simulation → QueueStrategy → CommandQueue → Command
                                                        ↓
                                                   RobotModel → Joint

Every frame: main.gd → Simulation.advance() → RobotModel.tick()
             main.gd → Simulation.snapshot() → RobotView / MainUI
Discrete changes: model/queue → Observer → Simulation relay → panels/view
```

The **Facade** keeps the controllers away from the graph; **Strategy** decides
who drives; **Command** makes a queued step an object; **State** decides how the
robot/tool behaves in its current mode; **Observer** pushes the few discrete
changes back; **MVC** keeps the display a function of the snapshot. **Registry**
is how new participants enter the graph without editing it.

---

## Pattern use-case index

| If you need to... | Use | Where to start |
| --- | --- | --- |
| Add a new arm mode (e.g. calibrating) | State | New `State` subclass + add it to `RobotModel._build_state_machine()` |
| Add a new way to drive the arm | Strategy | New `ControlStrategy` in `core/control/strategies/` |
| Add a recordable operation | Command | New `Command` in `core/command/kinds/`; add a UI button if it must be recorded |
| Add a new family of plug-ins | Registry | New `Registry` in `Registries` + folder + loader |
| Add a screen or renderer | MVC + read models | Build from `RobotSpec`, refresh from `SimulationSnapshot` |
| React to a model change | Observer | Implement `on_notify`, attach to the subject, keep the observer alive |
| Avoid a global singleton | Composition root / DI | Create the object in `main.gd` or a test fixture and pass it in |
| Add a joint, tool or sensor | Data + Registry | JSON entry (+ one new file for a tool/sensor) |
| Keep the model testable | Facade + DI + headless core | No `Node`/`FileAccess` in `core/`; use `tick(FIXED_DT)` |

---

## Patterns deliberately not used

* **Singleton / autoload.** A global `Simulation` or `Registries` would make tests
  order-dependent and prevent two simulations in one process. The project injects
  instead.
* **MVVM / data binding.** Godot's UI is imperative; a per-frame snapshot is
  simpler than a binding layer for this size.
* **ECS.** The robot has five joints and two tools; an entity-component system
  would add indirection without a performance or composition benefit.
* **Visitor / double dispatch.** Commands already own their behaviour; there is no
  stable hierarchy of visitors.
* **Object pool.** Commands and snapshots are small and short-lived; pooling would
  complicate ownership for no measured gain.

The rule was: use a pattern when it removes a concrete force (a cycle, a mode
switch, a family of algorithms, a plug-in point), not to maximize the pattern
count.

---

## Where the proposal's four patterns landed

| Proposal pattern | Status | Main evidence |
| --- | --- | --- |
| MVC for the GUI | Implemented | `Simulation` facade, `RobotSpec`/`SimulationSnapshot`, `MainUI`/panels, `RobotView` |
| Observer for control signals | Partial (design deviation) | `Observable` carries telemetry, queue, tool and design notifications; control commands reach the components by direct method calls through `Simulation`, not through observers |
| State for various objects | Implemented | Robot 4 states, gripper 4 states, suction 4 states, state-owned status/freeze/busy |
| Strategy for manual/automatic | Implemented | `ManualStrategy`, `QueueStrategy`, `AutoCycleStrategy`, GUI dropdown, `ControlContext` |

The supporting patterns (Command, Template Method, Registry, Facade, read models,
composition root) are what make those four work at application scale rather than
as isolated textbook examples.
