# Starting and using the simulation

This guide takes you from a clean checkout to a running arm, then walks through
every control in the GUI. It is the practical companion to the
[README](../README.md), which gives the overview and architecture.

---

## 1. Requirements

| Requirement | Details |
| --- | --- |
| **Godot** | 4.7.2 stable (developed and tested with this version). Godot 4.x should work; 4.7.2 is the supported version. |
| **Edition** | Standard Godot (GDScript). The .NET edition is not required, even though `project.godot` has a `[dotnet]` assembly-name entry. |
| **Operating system** | Windows, macOS or Linux. The project uses the GL Compatibility renderer for broad GPU support. |
| **Disk / GPU** | No external assets; a normal desktop GPU with OpenGL 3.3 is enough. |
| **Input** | Mouse and keyboard. |

No package manager, plugin, SDK or network connection is needed at runtime.

---

## 2. Get the project and Godot

1. Install Godot 4.7.2 from <https://godotengine.org/download>.
2. Check that the executable is on your `PATH`:

   ```bash
   godot --version
   # 4.7.2.stable.official...
   ```

   If it is not on `PATH`, use the full path to the executable in the commands
   below.

3. The project folder is the one containing `project.godot` (the repository root). Run the commands **from the repository root** or adjust
   `--path`.

---

## 3. Run the simulation

### Option A — run the project directly (fastest)

```bash
# from the repository root
godot --path .
```

The 1440×900 window opens on the main scene. There is no splash or menu.

### Option B — open the editor, then run

```bash
# from the repository root
godot --editor --path .
```

In the editor, press **F5** (Run Project). The first import may take a few
seconds while Godot writes `.godot/` and `.uid` files.

> If you double-click `project.godot`, the editor opens the same way. `--path`
> alone runs the game; `--editor` (or `-e`) opens the editor. This is the one
> command in the original README that was easy to mix up; the commands above are
> the tested forms.

### Option C — headless tests (no window)

```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/run_tests.gd
```

The first command refreshes Godot's `class_name` cache; the second runs the
suite. Expected tail:

```text
171 tests, 674 assertions, 171 passed, 0 failed
```

The process exits with `0` on success and `1` on failure. The helper scripts do
both steps:

```bash
# Windows (pass the console executable if it is not on PATH)
run_tests.bat "C:\path\to\Godot_v4.7.2-stable_win64_console.exe"

# macOS / Linux
./run_tests.sh /path/to/godot
```

The console executable needs the matching standard executable next to it, as
noted in `run_tests.bat`.

---

## 4. The window at a glance

```text
+----------------------+-------------------------------+----------------------+
| ARM CONTROL          |                               | COMMAND QUEUE        |
|  strategy            |                               |  queue list          |
|  joint sliders       |         3D arm                |  record buttons      |
|  end effector        |                               |  run / pause / ...   |
|  home / e-stop       |                               |  programs            |
|  status              |                               |  demo / CSV          |
+----------------------+-------------------------------+----------------------+
|                         SENSOR TELEMETRY (graph)                           |
+---------------------------------------------------------------------------+
```

| Area | What it does |
| --- | --- |
| **Arm control** (left) | Strategy selector, one slider per joint, tool selector and tool actions, Home/E-Stop/Reset, status rows |
| **3D view** (centre) | The arm, floor, pedestal and the orange/blue pick/place markers |
| **Command queue** (right) | Recorded command list, recording buttons, playback controls, saved programs, demo programs, CSV export |
| **Sensor telemetry** (bottom) | One line per telemetry channel, normalised per channel; click a legend chip to hide/show it |

The joint count, slider ranges, tool list, tool action buttons and strategy list
are generated from the robot definition, so a new joint or grip type appears here
without GUI changes.

---

## 5. First run — move the arm manually

1. The default strategy is **Manual control**. If another strategy is selected,
   choose **Manual control** in the left dropdown (or press `1`).
2. Drag the **Base rotation** slider. The value readout updates and the 3D arm
   starts moving towards the target; the slider follows the actual joint value
   unless you are dragging it.
3. Try the other joints: **Shoulder**, **Elbow**, **Wrist tilt**,
   **End-effector rotation**.
4. Use the keyboard for continuous nudging: `Q`/`E` base, `W`/`S` shoulder,
   `A`/`D` elbow, `Z`/`X` wrist, `R`/`F` tool rotation.
5. Drag in the 3D view to orbit; use the mouse wheel to zoom.
6. Click **Home** (`H`) to return to the home pose.
7. Click **E-Stop** to freeze the arm. The robot state becomes **Fault
   (emergency stop)**, the joints hold position, and the queue pauses. Click
   **Reset** to return to Idle; a paused queue stays paused until **Resume**.

Manual input is rejected in queue/auto mode by design. The panel shows a hint
asking you to switch to manual control.

---

## 6. Record, run and save a program

### Record

1. Move the arm to a pose you want to keep.
2. Click **Add current pose**. A `Move ...` line appears in the queue.
3. Set the wait spin box (default `0.5 s`) and click **Add wait** if the next
   step should pause.
4. Pick a tool action from the dropdown (`Toggle gripper`, `Open`, `Close`, or
   the suction actions) and click **Add tool step**.
5. Repeat. The status line shows `N commands · idle`.

### Run

1. Click **Run**. The simulation switches to **Command queue** mode and starts
   from the first command.
2. Use **Pause** / **Resume** to stop and continue exactly where the queue
   stopped. **Skip** ends the current command; **Delete** removes the selected
   line; **Clear** empties the queue.
3. A finished queue stays **finished**; click **Run** again to replay it. Only
   the automatic cycle restarts a finished program by itself.

### Save and load

1. Type a name in the **Save** field (default `my_program`) and click **Save**.
   The file is written to `user://programs/<name>.json`.
2. The load picker is refreshed and stays on the program you just saved.
3. **Clear** the queue, choose the program in the picker, click **Load**. The
   status line reports the number of restored commands.
4. **Load demo** loads one of the built-in programs (`Pick and place`, `Square`)
   into the queue; it does not replace it, so you can add to the demo.

Saved-program JSON shape:

```json
{
  "name": "my_program",
  "version": 1,
  "saved_at": "2026-12-01T19:00:00",
  "commands": [
    { "type": "home" },
    { "type": "joint_move", "targets": { "base": -40.0, "shoulder": 40.0 } },
    { "type": "wait", "duration": 0.5 },
    { "type": "tool", "action": "close" }
  ]
}
```

Commands that do not apply to the current robot (for example a joint it does not
have) are rejected on load and reported.

### Where the files are

`user://` maps to Godot's per-project data directory:

| OS | Path |
| --- | --- |
| Windows | `%APPDATA%\Godot\app_userdata\Robotic Arm Simulation\programs` |
| macOS | `~/Library/Application Support/Godot/app_userdata/Robotic Arm Simulation/programs` |
| Linux | `~/.local/share/godot/app_userdata/Robotic Arm Simulation/programs` |

The editor's **Project > Open User Data Folder** opens the parent directory. The
folder also contains `telemetry.csv` after an export. Changing the project name
in `project.godot` changes the folder name.

---

## 7. Control strategies

Use the left dropdown or the number keys (`1`/`2`/`3`):

| # | Strategy | What happens |
| --- | --- | --- |
| 1 | **Manual control** | Sliders and keyboard drive the joints. A running queue is paused, not lost. |
| 2 | **Command queue** | The recorded queue runs once, in order. Manual input is rejected. |
| 3 | **Automatic cycle** | Generates/loads the pick-and-place program and loops it. Pause/E-Stop still work. |

Switching to manual pauses the queue; switching back to command queue resumes a
paused queue where it stopped. This is the behaviour the original queue bug
lacked; see `REFACTORING.md`.

---

## 8. Tools

Choose **Parallel gripper** or **Suction cup** in the **End effector** dropdown.

| Tool | Actions | What to expect |
| --- | --- | --- |
| Parallel gripper | Toggle gripper, Open, Close | The fingers animate; status reads `gripper open`, `closing...`, `gripper closed`, `opening...` |
| Suction cup | Toggle vacuum, Vacuum on, Vacuum off | The cup colour ramps; status reads `vacuum off`, `changing vacuum...`, `vacuum on` |

`G` triggers the active tool's `toggle` action. You can switch tools at any time;
the mounted tool's state is kept. Direct tool actions (the buttons or `G`) are
refused while the queue is running in a non-manual strategy, because the queue
owns the arm; pause the queue or put the action in the program instead.

---

## 9. Telemetry

The bottom graph samples every sensor at 120 Hz (fixed step) and keeps the last
480 samples per channel, about four seconds.

* Channels come from the robot definition: `angle.*` (joint positions),
  `ee.reach` / `ee.*` (end-effector), and `load.*` (simulated motor load).
* The y axis is normalised per channel (0–100% of its expected range), so joint
  angles and motor loads can share the chart.
* **Motor-load channels start hidden** because they are noisy. Click a legend chip
  to toggle it; the chip dims when hidden.
* **Export telemetry CSV** writes the current history to
  `user://programs/telemetry.csv`. The CSV has one header row with channel ids and
  one row per sample; missing values at the start of a channel are empty cells.

The graph is drawn with Godot's `_draw()` API; there is no plotting library.

---

## 10. Keyboard and mouse reference

| Input | Action |
| --- | --- |
| `Q` / `E` | Base rotation − / + |
| `W` / `S` | Shoulder + / − |
| `A` / `D` | Elbow + / − |
| `Z` / `X` | Wrist tilt − / + |
| `R` / `F` | End-effector rotation + / − |
| `G` | Trigger the active tool (`toggle`) |
| `H` | Home pose |
| `P` | Pause / resume the simulation clock |
| `T` | Put the cube back on the pick spot |
| `1` `2` `3` | Manual / command queue / automatic cycle |
| Left or right drag | Orbit the camera |
| Mouse wheel | Zoom (clamped 0.7–6.0 m) |

Continuous key movement is applied in `main.gd` at `1.4 rad/s`, capped to
`0.05 s` per frame so a stall cannot produce a huge jump.

---

## 11. Configuration

### Change the arm

Edit `data/robots/dobot_magician.json`: joints, limits, speeds, home pose,
tools, sensors and visual blocks. No code change is needed; the GUI, 3D view and
telemetry derive from it. The field reference is in
[`docs/extending.md`](extending.md#1-change-the-robot-joints-and-links-data-only).

### Add a robot

Add a JSON file to `data/robots/` and change `ROBOT_ID` in `scenes/main.gd` to
the new id. `RobotLoader` scans the folder.

### Add a tool, sensor, command, strategy or motion profile

Drop a file into the corresponding folder and add the JSON entry where needed.
The full recipes are in [`docs/extending.md`](extending.md).

### Display and renderer

`project.godot` sets the window to 1440×900 with `canvas_items` stretch and the
GL Compatibility renderer. Change `window/size/viewport_*` and
`window/size/window_*` there if the target screen is smaller; the UI is anchored,
so the panels reflow.

---

## 12. Troubleshooting

| Symptom | Cause / fix |
| --- | --- |
| `Parse Error: Class "..." not found` after adding a script | Godot's `class_name` cache is stale. Run `godot --headless --path . --import`, then reopen the editor/project. |
| The project opens but no window appears | You are in `--headless` mode, or the scene failed to load. Run without `--headless` and check the console for the first error. |
| A slider does nothing | The active strategy is not **Manual control**, or the robot is in **Fault**. Switch to manual and press **Reset**. |
| The queue pauses by itself | Switching to manual pauses it on purpose; an E-Stop also pauses it. Use **Resume** or switch back to command queue. |
| The queue does not loop | Only **Automatic cycle** loops. **Command queue** runs once; press **Run** to replay. |
| **Load** is disabled | There are no saved programs yet. Save one first; the picker enables itself when the folder has `.json` files. |
| A saved program is missing | Check the `user://programs` path for the OS and the project name; files are per project. |
| Graph lines are flat or missing | Motor-load channels start hidden; click their legend chips. A flat line may also mean the channel's expected range is wide relative to the motion. |
| Tool action does nothing | The queue is running and owns the tool, or the robot is frozen. Pause/reset first, or put the action in the queue. |
| `171 tests ... 0 failed` but the count changed | The suite is discovered by filename; a new `tests/test_*.gd` adds tests. A test with zero assertions is reported as a failure. |
| Godot says the project is for a newer version | Use Godot 4.7.x (the tested version). `config/features` is set to `4.7`. |

---

## 13. Where to go next

* [Architecture and patterns](../README.md#architecture)
* [Pattern catalogue](patterns.md)
* [UML diagrams](uml.md)
* [Evaluation metrics](evaluation.md)
* [Extending the simulation](extending.md)
* [Foreign resources](resources.md)
