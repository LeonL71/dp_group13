# Refactoring notes

What changed relative to the original submission, and why. Each item maps to a finding
from the architecture review.

| # | Finding | Change |
| --- | --- | --- |
| 1 | Pause / E-Stop undone on the next tick, finished programs looped in queue mode | `CommandQueue.Status` (`IDLE`, `RUNNING`, `PAUSED`, `FINISHED`) with `resume()`; `ProgramStrategy` base; only `AutoCycleStrategy` loops; run gate in `Simulation.tick()` skips the strategy while the robot is frozen |
| 2 | Facade not closed: panels reached into `simulation.robot` / `.queue` | `RobotSpec` (static) + `SimulationSnapshot` (per frame); panels and views use them and the facade methods only |
| 3 | Two update models, dead events, tool view never updated | Pull for continuous values, push for discrete changes: `RobotView` handles `tool_changed`, `QueuePanel` handles `queue_changed`; unused events removed; observer hook renamed `on_notify` |
| 4 | Half-applied State pattern | `status_text()`, `is_transitional()`, `freezes_motion()` live in the states; `home` and `estop` are events; no `match get_state_id()` left |
| 5 | I/O and engine services inside `core/` | New `io/` layer (`RobotLoader`, `ProgramStore`, `TelemetryExporter`, `ScriptScanner`, `RegistryLoader`); `Simulation` works on plain data |
| 6 | Four copy-pasted static `*Library` classes | One `Registry`, bundled in an injected `Registries`; no static caches, no `reload()` |
| 7 | Variable time step | `Simulation.advance()` with a fixed 1/120 s step and accumulator |
| 8 | Motion profile contract | Documented as a limitation (see README); a trajectory-based joint is future work |
| 9 | Reference cycles | Observers, state -> machine, tool -> robot, sensor -> robot and machine -> context are weak references |
| 10 | Smaller smells | `ControlContext` instead of the whole `Simulation` for strategies; `is_valid_for()` is now enforced on enqueue and on load; joint view data removed from `Joint` (it lives in `RobotSpec`); `ToolView` uses a builder table |

## API changes

* `Simulation.setup(definition, registries)` replaces `setup(robot_id)`.
* `RobotModel.configure(definition, registries)` and `CommandQueue.new(registries)`.
* `Observable` observers implement `on_notify(event, payload)`.
* `RobotView.build(simulation)` / `.refresh(snapshot)`, `MainUI.refresh(snapshot)`.
* `Simulation.save_program` / `load_program` / `export_telemetry_csv` are gone; use
  `export_program()` / `load_program_data()` with `ProgramStore` and `TelemetryExporter`.
* Removed: `RobotLibrary`, `ToolLibrary`, `SensorLibrary`, `CommandLibrary`,
  `StrategyLibrary`, `MotionProfileLibrary`, `ExtensionRegistry`, `core/io/`.

## Not verified

The refactor was written without access to a Godot binary. Run the test suite
(`godot --headless --path . --script res://tests/run_tests.gd`) and start the project once
before relying on it; Godot will also generate `.uid` files for the new scripts.
