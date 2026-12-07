# Evaluation metrics — self-assessment

This file answers the evaluation section of the group 13 proposal: the five
metrics from the brief, plus the two metrics the proposal adds (extension cost
and engine independence). It also maps the five proposal milestones to the code.

The scores are a **self-assessment on a 1–5 scale**, not an external grade. Each
score lists the evidence behind it and the limitation that keeps it from being
higher, so the reader can check or challenge the claim.

Assessed on 6 December 2026, at commit `7edaafa`, with Godot 4.7.2.

---

## Scorecard

| Metric | Score | Verdict | Strongest evidence | Main limitation |
| --- | --- | --- | --- | --- |
| Scalability (OCP) | 4 / 5 | Strong | Joints, tools, sensors, commands, strategies and profiles are discovered from folders or data; the GUI is built from the model | New joints get a slider but no keyboard binding; the queue's *recording* buttons are not generic |
| Documentation | 4 / 5 | Strong | README, six focused documents, 8 UML diagrams, doc comments on every core class | No generated API reference and no automated check that docs match code |
| Testability | 5 / 5 | Excellent | 171 headless tests / 674 assertions in a few seconds; core has no `Node`, `FileAccess`, `Input` or scene-tree calls | GUI and rendering are not unit-tested |
| Coupling | 4 / 5 | Strong | One-way dependencies; `core/` imports nothing from the outer layers; facade plus read models; weak observer refs | `Simulation` is a broad facade; `QueuePanel` and `DesignPanel` call I/O adapters directly |
| Cohesion | 4 / 5 | Strong | One responsibility per core class; state behaviour lives in the states; injected registries | `QueuePanel` mixes queue, program and CSV concerns; `DesignPanel` mixes design editing and import/export; `Simulation` orchestrates many collaborators |
| Extension cost | 5 / 5 | Excellent | Most extensions are 1 new file plus one data entry; a joint or robot is data-only; a new grip is 3–6 files | A new recordable command still needs a button in `QueuePanel`; plugin discovery needs an import pass |
| Engine independence | 4 / 5 | Met (within Godot) | Model and tests run with `--headless`; no scene tree, rendering, input or file I/O in `core/` | The model still uses GDScript, `RefCounted` and Godot math types; it is not portable to another engine as-is |

**Overall:** the design meets the five required metrics and both proposal-specific
metrics. The weakest points are the hand-written recording UI for commands, the
lack of GUI automation, and the fact that "engine independence" means *headless
Godot*, not *engine-agnostic source code*. All three are stated as limitations
rather than hidden.

---

## How this was assessed

| Check | Result | Command / source |
| --- | --- | --- |
| Headless test suite | **171 tests, 674 assertions, 171 passed, 0 failed (a few seconds)** | `godot --headless --path . --script res://tests/run_tests.gd` |
| Core engine services | **0** matches for `Node`, `FileAccess`, `DirAccess`, `Input`, `get_tree` or `OS` in `core/` | Source scan of `core/` (see section 7) |
| Core base classes | Every core class ultimately extends `RefCounted`; 56 core files, 3,842 lines | `grep -rh '^extends ' core/` (grouped) |
| Test scope | 15 test files, 2,199 lines, 11 suites | `find tests -name '*.gd'` |
| Project launches | Window opens without script errors | `Godot_v4.7.2-stable_win64.exe --path .` |
| Runtime libraries | Godot only; no addons, packages or external assets | `project.godot`, `find` asset inventory |
| Data-driven definitions | 5 joints, 2 tools, 3 sensors, 3 strategies, 4 command kinds, 2 motion profiles | `data/robots/dobot_magician.json`, registries |

### Size by layer

| Layer | Files | Lines | Role |
| --- | ---: | ---: | --- |
| `core/` | 56 | 3,842 | Model, rules, states, commands, sensors, strategies, design |
| `io/` | 6 | 250 | Robot JSON, programs, CSV, design store, plugin folder scan |
| `ui/` | 7 | 1,370 | Control panel, queue panel, design panel, graph, theme |
| `scenes/` | 4 | 518 | 3D view, tool view, orbit camera, composition root |
| `tests/` | 15 | 2,199 | Headless runner, 11 suites, fixtures |
| **Total** | **88** | **8,179** | |

The size distribution matters: the model is the largest layer, while the
file-system and presentation adapters stay small. That is the intended direction
for a design-patterns project.

---

## 1. Scalability — 4 / 5

The proposal defines scalability through the Open-Closed Principle: new features
should not require editing existing code. The project implements this with two
mechanisms:

1. **Data-driven robot definition.** `data/robots/dobot_magician.json` describes
   joints, limits, speeds, home pose, tools, sensors and presentation blocks.
   `RobotModel._build_joints()` iterates the array; `RobotSpec` copies the
   presentation data to the views; `RobotView` builds one pivot per joint;
   `ControlPanel` builds one slider per joint; the joint-position sensor adds one
   channel per joint. Adding a sixth joint is a JSON edit, not a code edit.
2. **Folder-scanned registries.** `Registry` maps a `type_id()` to a script.
   `RegistryLoader` scans five folders (`tools`, `sensors`, `commands`,
   `strategies`, `profiles`) and `Registries` injects the result. New files are
   discovered; no central `match` or list has to change.

### What is open for extension

| Extension | New code files | Existing code edited | GUI work |
| --- | ---: | --- | --- |
| Add a joint / link | 0 | `data/robots/*.json` only | none — slider, mesh and telemetry channel derive from data |
| Add a whole robot | 0 | new JSON + one `ROBOT_ID` line in `scenes/main.gd` | none |
| Add a grip type | 3–6 (tool + states) | tool entry in robot JSON | none — dropdown, action buttons and 3D mount derive from the tool |
| Add a sensor | 1 | sensor entry in robot JSON | none — graph legend/channel appears automatically |
| Add a command | 1 | none for discovery/serialisation | none if used programmatically; a record button needs a `QueuePanel` edit |
| Add a control strategy | 1 | none | none — dropdown and number-key selection appear automatically |
| Add a motion profile | 1 | `profile` value in robot JSON | none |
| Replace the renderer | 2 classes | none in `core/` | reimplement `build()` / `refresh()` |

The complete recipes with code are in [`docs/extending.md`](extending.md). The
registry tests (`tests/test_registry.gd`, `tests/test_simulation.gd`) assert that
each built-in kind is discovered, and the GUI is generated from `RobotSpec`, not
from a hard-coded widget list.

### Why not 5 / 5

* The keyboard map in `scenes/main.gd` is a fixed table of five joint ids. A new
  joint gets a slider and a 3D mesh, but no key binding until the table is edited.
* `QueuePanel` builds recording buttons for the current command types (pose,
  wait, tool action). A new command type is discovered and can be loaded/saved,
  but recording it needs a new button or a generic command picker.
* `ROBOT_ID` is a constant; choosing a second robot at runtime would need a
  selector. The loader already supports multiple JSON files.
* The 3D visuals support `box` and `cylinder` shapes. A new shape kind needs a
  change in `RobotView`.

These are deliberate scope limits, not hidden coupling. The additive paths the
proposal asked for (joints, sensors, grips) are genuinely additive.

---

## 2. Documentation — 4 / 5

The proposal links this metric to standard artifacts: UML class and sequence
diagrams, plus clear communication of the patterns. The repository now contains:

| Document | Contents |
| --- | --- |
| [`README.md`](../README.md) | Short overview, run commands, architecture, pattern summary, testing, limitations |
| [`docs/usage.md`](usage.md) | Installation, first start, GUI walkthrough, controls, file locations, troubleshooting |
| [`docs/patterns.md`](patterns.md) | Every pattern, its role, concrete use case, collaborators, trade-offs |
| [`docs/uml.md`](uml.md) | Component, class, state and sequence diagrams with reading notes |
| [`docs/uml/`](uml/) | PlantUML sources and rendered PNGs |
| [`docs/evaluation.md`](evaluation.md) | This assessment, with measured evidence |
| [`docs/resources.md`](resources.md) | Every foreign resource and its licence |
| [`docs/extending.md`](extending.md) | Eight extension recipes with code and data examples |
| [`REFACTORING.md`](../REFACTORING.md) | Design-review findings and the change made for each |
| [`AI_USAGE.md`](../AI_USAGE.md) | AI tools, use cases and verification |
| [`presentation/presentation.pdf`](../presentation/presentation.pdf) | 22-slide TU Graz ITI deck with UML, metrics and resources |

Additional documentation is embedded in the code: every core class has a doc
comment stating its role and, where relevant, its pattern (for example
`Simulation` is the MVC facade, `Observable` is the Observer subject,
`ControlStrategy` is the Strategy contract, `ProgramStrategy` is the Template
Method skeleton).

The UML set covers the two diagram types named by the proposal and two more that
fit the design: a component view for the layers, class diagrams for the domain
and control models, state machine diagrams for the robot and both tools, and
sequence diagrams for manual control, queue execution and program persistence.

### Why not 5 / 5

* There is no generated API reference; the doc comments are the API reference.
* The diagrams are maintained by hand (PlantUML sources). A code change can make
  a diagram stale; nothing enforces that in CI.
* The README duplicates some material from the focused docs. The focused docs are
  the source of truth, but the duplication could drift.
* Rendering and GUI wiring are documented by description, not by automated visual
  regression tests.

For a course project, the documentation is complete enough to start the program,
use every feature, extend every plug-in family and understand every pattern. The
gap is tooling, not coverage.

---

## 3. Testability — 5 / 5

Testability was designed in, not added afterwards:

* **No engine services in the model.** `core/` classes extend `RefCounted` and use
  only math types. There is no scene tree, no rendering, no input and no file I/O.
* **Dependency injection.** `Simulation.setup(definition, registries)` receives
  everything it needs. `Registries` is an ordinary object; a test can build one
  with only the plug-ins it wants, and `TestCase.make_registries()` does exactly
  that.
* **Deterministic time.** `Simulation.advance(frame_delta)` spends real time in
  fixed 1/120 s steps. Tests call `tick(FIXED_DT)` directly, so motion and
  telemetry do not depend on frame rate or wall-clock time.
* **Narrow interfaces.** Control strategies receive `ControlContext` (robot,
  queue and workspace), not the whole simulation. Views receive `RobotSpec` and
  `SimulationSnapshot`, not the model.
* **Test doubles.** `tests/support/event_collector.gd` is a fake observer and
  `tests/support/counting_state.gd` is a fake state; both are plain objects.
* **Failure visibility.** The runner fails a test that makes zero assertions,
  which catches a script error that would otherwise look like a pass.

### Suite map

| Suite | Focus |
| --- | --- |
| `test_robot_model.gd` | Forward and inverse kinematics, joint limits and clamping, homing, emergency stop, state transitions, JSON loading |
| `test_command_queue.gd` | Execution order, events, pause/resume/skip/delete, queue status, serialisation round-trip, invalid commands |
| `test_run_control.gd` | Pause, emergency stop and looping; fixed step and frame-rate independence |
| `test_state_and_tools.gd` | State machine callbacks/events, gripper and suction states, status text, tool switching |
| `test_observer.gd` | Delivery, duplicate/invalid observers, weak references, detaching during notification, hook split |
| `test_registry.gd` | Generic registry, script scanner, default registries |
| `test_simulation.gd` | Sensors, bounded telemetry, three strategies, spec/snapshot, event relaying, program save/load and CSV export |
| `test_design.gd` | Design validation, `apply_design`, carried-over pose/queue/pieces |
| `test_design_robustness.gd` | Invalid names, limits, joint/sensor/grip caps and collisions |
| `test_input_guard.gd` | Keyboard input is ignored while a text field has focus |
| `test_pick_up.gd` | Workpiece pickup/release and pick-and-place planning |

Latest run:

```text
171 tests, 674 assertions, 171 passed, 0 failed (a few seconds)
```

### Why 5 / 5

The proposal's testability metric asks how easily components can be isolated,
mocked and unit-tested. The model can be built and ticked in a headless process
with no window; the test suite proves it 87 times. The remaining untested areas
are the Godot view layer and rendering, which are outside the model and are
documented as a limitation. This is the strongest metric of the project.

### What would improve it

* Add scene-level smoke tests for the panels (headless `Control` instantiation).
* Add a CI job that runs the suite on every push.
* Add coverage instrumentation (Godot does not ship one; a third-party addon
  would be needed).
* Test the GUI save/load flow again after every UI change; the earlier manual
  click-through found a real picker bug, which shows the value of doing it.

---

## 4. Coupling — 4 / 5

The dependency rule is simple: **arrows point inward**.

| Layer | May depend on | Must not depend on |
| --- | --- | --- |
| `core/` | Godot built-ins (`RefCounted`, math types, logging) | `io/`, `ui/`, `scenes/` |
| `io/` | `core/` (`Registries` in `RegistryLoader`), Godot file APIs | `ui/`, `scenes/` |
| `ui/` | `core/` (`Simulation`, `RobotSpec`, `SimulationSnapshot`), `io/` (`ProgramStore`, `TelemetryExporter`), Godot UI | `scenes/` |
| `scenes/` | all of the above, Godot 3D | — (it is the composition root) |
| `tests/` | `core/`, `io/` | `ui/`, `scenes/` |

The verification is mechanical: `core/` has zero references to `Node`,
`FileAccess`, `DirAccess`, `Input`, `get_tree()` or `OS`. All file access is in
`io/`; `ProgramStore` and `TelemetryExporter` never import the model, they work on
plain data. `RegistryLoader` is the one `io/` class that creates a `core/` type
(`Registries`), which is an inward dependency, not a cycle.

### Mechanisms that keep coupling low

* **Facade.** `Simulation` is the only object the panels and the 3D view talk to.
  They call commands (`set_manual_joint`, `start_queue`, ...) and read
  `spec`/`snapshot()`.
* **Read models.** `RobotSpec` is built once; `SimulationSnapshot` is a copy per
  frame. Views never hold a `RobotModel`, `Joint`, `Tool` or `CommandQueue`.
* **Observer with weak references.** Subjects do not own their observers, so a
  queue does not keep a panel alive and a state machine does not keep its owner
  alive. The model has no compile-time knowledge of the GUI or telemetry.
* **Injected registries.** No static caches or autoloads. The composition root
  creates the registries; tests create their own.
* **Narrow strategy context.** Strategies see `ControlContext`, not
  `Simulation` (interface segregation).
* **Plain-data commands.** `to_dict()` / `configure()` make persistence a data
  round-trip; `ProgramStore` does not know what a command is.

### Why not 5 / 5

* `Simulation` exposes public fields (`robot`, `queue`, `telemetry`, `sensors`,
  `strategy`, `registries`) as well as methods. Tests and some UI code can reach
  the collaborators; a stricter design would expose read-only accessors.
* `QueuePanel` calls `ProgramStore` and `TelemetryExporter` directly; `DesignPanel`
  calls `DesignStore` and `RobotLoader`. That keeps file I/O out of the model, but
  the views now know the I/O adapters. A separate application service could mediate
  save/load and design import.
* `RegistryLoader` (in `io/`) constructs `Registries` (in `core/`). It is an
  inward dependency, but it does mean `io/` is not model-agnostic.
* `scenes/main.gd` is intentionally coupled to everything; that is the price of
  being the composition root. It is one file, and it contains no business logic.

None of these are cycles. The core is independently testable and the GUI can be
replaced without touching it.

---

## 5. Cohesion — 4 / 5

Cohesion is high where it matters most: the model classes have one reason to
change, and the state pattern keeps mode-specific behaviour inside the states.

| Class / module | Single responsibility |
| --- | --- |
| `Joint` | Own one degree of freedom: value, target, limits, motion profile |
| `RobotModel` | Own the kinematic chain, forward kinematics and the robot state machine |
| `Tool` / `GripperTool` / `SuctionTool` | Own one end effector and its state machine |
| `State` / `StateMachine` | Hold one mode's behaviour and manage transitions |
| `Command` / `CommandQueue` | Encapsulate one operation; sequence operations and their status |
| `Sensor` / `TelemetryRecorder` | Expose channels; sample and buffer them |
| `ControlStrategy` | Decide who drives the arm this tick |
| `Registry` / `Registries` | Map type ids to scripts; bundle the families |
| `Observable` | Deliver events to weak observers |
| `RobotSpec` / `SimulationSnapshot` | Describe the robot; snapshot one frame |
| `RobotView` / `ToolView` | Turn spec + snapshot into meshes |
| `TelemetryGraph` | Draw the recorder's history and toggle channels |
| `UITheme` | Centralise colours, fonts and widget styling |

The largest files are `ui/queue_panel.gd` (319 lines), `core/simulation.gd`
(304), `core/robot/robot_model.gd` (264), `core/command/command_queue.gd` (258)
and `ui/control_panel.gd` (240). Size alone is not a cohesion failure, but it
shows where the responsibilities are concentrated.

### Why not 5 / 5

* `QueuePanel` has three reasons to change: the queue view/controller, the saved
  program UI and the telemetry CSV button. A stricter split would be
  `QueuePanel` + `ProgramPanel` + an export action.
* `Simulation` is a facade and an orchestrator: setup, time, snapshots, strategy
  selection, manual control, queue control and program data. It delegates most of
  the work, but it is still the broadest class in the project.
* `ControlPanel` and `QueuePanel` combine the view and controller roles. This is
  common in Godot and keeps the panels self-contained, but it is less pure MVC
  than separate view/controller classes.
* `TelemetryGraph` both draws the chart and hit-tests the legend chips.
* `main.gd` composes the environment, loads data, builds the model and wires the
  keyboard. It is a composition root, so some breadth is expected.

These are conscious trade-offs for a small application. Splitting further would
add indirection without making the model easier to test or extend.

---

## 6. Extension cost — 5 / 5

The proposal adds "extension cost: how much time and effort it takes to add new
extensions without modifying the existing code". The project measures this in
files and edits, not in stopwatch time; the recipes are in
[`docs/extending.md`](extending.md).

| Extension | Files to add | Edits to existing code | Edits to data | Result |
| --- | ---: | ---: | ---: | --- |
| Joint / link | 0 | 0 | 1 JSON block | Sixth slider, mesh, telemetry channel |
| Robot | 0 | 1 line (`ROBOT_ID`) | 1 new JSON | Loads through `RobotLoader` |
| Grip type | 3–6 | 0 | 1 tool entry | Dropdown, actions, 3D mount |
| Sensor | 1 | 0 | 1 sensor entry | New graph channel/legend |
| Command | 1 | 0 (programmatic) | 0 | Queue, save/load, demo program |
| Strategy | 1 | 0 | 0 | Dropdown + number key |
| Motion profile | 1 | 0 | 1 profile name | Per-joint easing |
| Renderer | 2 classes | 0 in `core/` | 0 | Rebuilt view |

The "0 existing code edits" claims are verified by construction:

* `RegistryLoader` scans folders, so a new file is enough for tools, sensors,
  commands, strategies and profiles.
* `RobotModel`, `RobotSpec`, `ControlPanel`, `RobotView` and the sensors iterate
  the joint/tool/sensor lists; none contains a per-joint or per-tool branch.
* `RobotLoader` scans `data/robots/`, so a new robot is a new file.
* Commands serialise themselves; `ProgramStore` stores plain dictionaries.

Caveats are listed under scalability: keyboard bindings are fixed, the recording
UI is not generic, and a new tool shape needs a `RobotView` change. The advertised
extension paths (joints, sensors, grips, strategies, commands, profiles) are
additive.

---

## 7. Engine independence — 4 / 5

The proposal defines this as "testing the core logic as a standalone and testing
the movement logic without running the engine itself". The project meets that
definition only in part: nothing needs a window or a scene, but running the GDScript still needs the
Godot runtime.

* `core/` has **zero** references to `Node`, `Control`, `Node3D`, `Resource`,
  `FileAccess`, `DirAccess`, `Input`, `get_tree()` or `OS`.
* The test runner is a `SceneTree` script that loads no scene and creates no
  window. The 171 tests exercise joints, kinematics, commands, states, tools,
  sensors, strategies, registries, design and pick-and-place in a headless Godot process.
* File I/O is isolated in `io/`; `ProgramStore` works on dictionaries and the
  simulation works on dictionaries, so neither knows the other's job.
* Rendering is isolated in `scenes/robot_view.gd` and `scenes/tool_view.gd`.
  Replacing the renderer means reimplementing `build(simulation)` and
  `refresh(snapshot)`; `core/` does not change.

### What "independence" does not mean here

The model still runs on Godot: it uses `RefCounted`, `Vector3`, `Transform3D`,
`StringName`, `deg_to_rad`, `clampf`, `push_warning` and `push_error`. It is not a
portable C#/Python library, and it cannot run outside the Godot runtime without a
math/string shim. The proposal's intent — test movement logic without rendering
or a scene — is satisfied; "engine-independent source code" in the absolute sense
is not claimed.

### What would improve it

* Move the logging calls behind a tiny `Log` adapter, so `core/` uses only math
  types.
* Add a headless "headless host" that loads a JSON definition and ticks without
  even the `SceneTree` test runner (Godot requires a host, but the scene could be
  minimal).
* Keep the model free of `Transform3D` by using a small pose type, if portability
  became a real requirement.

---

## Proposal milestones — traceability

| Proposal milestone | Status | Implementation | Evidence |
| --- | --- | --- | --- |
| 1. 3D model of the arm as a base for extension | Done | `RobotView` builds one pivot per joint from `RobotSpec.visual`; `ToolView` builds the gripper/suction; `RobotModel` does forward kinematics | `scenes/robot_view.gd`, `scenes/tool_view.gd`, `screenshot.png`; project launches |
| 2. Core logic: joints, movement, queue commands | Done | `Joint` (limits, speed, profile), `RobotModel` (chain, FK + IK), `CommandQueue` + four command kinds, fixed 1/120 s step | `core/robot/`, `core/command/`, `test_robot_model.gd`, `test_command_queue.gd`, `test_run_control.gd`, `test_pick_up.gd` |
| 3. Sensors | Done | Joint position, end-effector position and simulated motor load; `TelemetryRecorder`; graph; CSV export | `core/sensor/`, `ui/telemetry_graph.gd`, `io/telemetry_exporter.gd`, `test_simulation.gd` |
| 4. GUI | Done | Left control panel, right queue/program panel, bottom telemetry graph, orbit camera, keyboard control | `ui/`, `scenes/orbit_camera.gd`; project launches; manual interaction was checked earlier and the save/load picker bug was fixed |
| 5. Extensions (new joints, grips, ...) | Done | Data-driven joints; folder-scanned tools/sensors/commands/strategies/profiles; runtime Design robot panel; GUI derived from the model | `data/robots/dobot_magician.json`, `core/extensions/`, `core/design/`, `ui/design_panel.gd`, `docs/extending.md`, `test_design.gd` |

Proposal use cases:

* **Test robot designs before building a prototype.** A new design is a JSON
  file; joints, limits, visuals, tools and sensors all follow from it. The model
  is headless-testable, so a design can be exercised without a window.
* **Use in a video game.** The core exposes a facade (`Simulation`) and read
  models (`RobotSpec`, `SimulationSnapshot`); a game could drive it and render it
  with a different view. This is a design affordance, not an implemented game
  integration.

---

## Remaining limitations

These are the honest gaps, in order of impact on the metrics:

1. **The recording UI is not fully generic.** New command types are discovered
   and serialise correctly, but `QueuePanel` only offers pose, wait and tool
   actions. A generic picker driven by `registries.commands.get_type_ids()` is
   the obvious next step.
2. **GUI and rendering are not unit-tested.** The manual click-through found a
   real bug (the load picker reset to the first program after Save), which is
   exactly the kind of regression an automated UI test would catch.
3. **The IK solver is purpose-built.** It solves a downward tool over the pick/place
   spots (closed form plus damped least squares); it is not a general 6-DOF solver.
4. **No physics or collision detection.** The simulation verifies motion logic
   and design data, not contact.
5. **Sensor values are simulated.** Motor load is derived from joint state, not
   read from hardware.
6. **Keyboard bindings are fixed.** A new joint gets a slider and a mesh but no
   key until `KEY_BINDINGS` is edited.
7. **The facade is broad.** `Simulation` exposes its collaborators; a stricter
   API would use read-only accessors and a separate save/load service.

None of these contradicts the proposal's required features. They are the
boundary of what was built, and they are listed so the evaluation is auditable.
