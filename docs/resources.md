# Foreign resources and licences

This file lists every resource the project uses that was not written for it:
engine, language runtime, fonts, tools, reference material and assets. It also
states what is deliberately **not** used.

The short answer: the only runtime dependency is **Godot Engine 4.7.2** (MIT).
There are no third-party libraries, no asset-store content, no external models,
textures, audio or fonts in the repository. The UML images were rendered with
PlantUML at documentation time only; PlantUML is not part of the program.

---

## Runtime dependencies

| Resource | Version | Licence | How it is used | Distributed with the project? |
| --- | --- | --- | --- | --- |
| **Godot Engine** | 4.7.2 stable | MIT | Runs the project, provides the scene tree, 3D renderer, UI controls, `FileAccess`, `DirAccess`, math types | No — the user installs Godot; the engine binary is not in the repository |
| **GDScript** | Bundled with Godot 4.7.2 | MIT (part of Godot) | All gameplay and UI code | No separate distribution |
| **Godot default theme** | Bundled with 4.7.2 | MIT (engine), with bundled font licences | Buttons, sliders, option buttons, panels, default control look | No separate files; provided by the engine |
| **Open Sans SemiBold** | Bundled with Godot 4.7.2 | SIL Open Font License 1.1 | Default project font, used by every label because the project sets no font override | No — embedded in the engine; not copied into the repository |
| **GL Compatibility renderer** | Bundled with Godot 4.7.2 | MIT | Renderer selected in `project.godot` for broad GPU support | No |

The default-font fact is documented by Godot: if no font override is set, Open
Sans SemiBold is used. Godot ships its licence as
`thirdparty/fonts/LICENSE.OpenSans.txt` (SIL OFL 1.1). The project does not
redistribute the font.

---

## Project assets (original work)

These files are part of the repository but are **not** foreign resources:

| File | What it is | Origin |
| --- | --- | --- |
| `icon.svg` | Application icon: a stylised robot arm on a dark rounded square | Drawn for this project; original SVG |
| `screenshot.png` | Screenshot of the running simulation with a queued pick-and-place program and telemetry | Captured from this project |
| `data/robots/dobot_magician.json` | Robot definition: 5 joints, limits, home pose, tools, sensors, visual blocks | Written for this project; dimensions are approximate, not copied from CAD |
| `scenes/main.tscn` | Minimal scene containing the `Main` node | Written for this project |

All 3D geometry is generated at runtime from `BoxMesh`, `CylinderMesh` and
`PlaneMesh`; materials are `StandardMaterial3D` with constant colours. There are
no `.glb`, `.obj`, `.fbx`, texture, audio or font files in the repository.

---

## Reference material (not redistributed)

| Reference | Use | Included? |
| --- | --- | --- |
| Dobot Magician product documentation / user manual | Conceptual reference for the arm layout, five-axis structure, gripper/suction tools and queued-program workflow | No — no pages, images, CAD or code are copied into the repository |
| Godot 4 documentation | Engine API and UI usage while developing | No — consulted online, not redistributed |
| Design-patterns course material | Pattern definitions and evaluation criteria | No |

The implementation is original GDScript. The Dobot name is used descriptively
for the simulated arm; the project is not affiliated with Dobot.

---

## Documentation and build-time tools

These tools were used to produce documentation, not to run the simulation.

| Tool | Version | Licence | Use | Included? |
| --- | --- | --- | --- | --- |
| **PlantUML** | 1.2024.8 | GPL-3.0 | Renders `docs/uml/*.puml` into the PNG diagrams referenced by the docs | No — the JAR is not committed; only the rendered PNGs and their sources are |
| **Java** | 21 | per the installed JDK (documentation tool only) | Runs the PlantUML JAR | No |
| **Godot headless** | 4.7.2 | MIT | Runs the test suite, imports `.uid` files | No — part of the Godot install |
| **Git** | Any recent version | GPL-2.0 | Version control | No |
| **TU Graz ITI Beamer theme** | 2018 | CC BY 4.0 (see `presentation/NOTICE`) | Slides only; not part of the program | Yes — `presentation/theme/` |
| **Tectonic** | 0.17.0 | MIT | Compiles the LaTeX deck | No — build tool |
| **LaTeX packages** | TeX Live | LPPL and others | Typesetting the deck | No — build tool |

PlantUML is a documentation tool: its GPL licence applies to PlantUML itself, not
to the generated diagram images or to this project. The JAR is not distributed
with the repository. The PNGs can be regenerated from the `.puml` sources with any
PlantUML installation; see [`docs/uml.md`](uml.md#regenerating-the-diagrams).

---

## What is deliberately not used

* No npm, pip, NuGet, Cargo or other package-manager dependencies.
* No Godot addons or GDExtension plugins; `project.godot` has no
  `[editor_plugins]` section.
* No third-party 3D models, textures, sprites, skyboxes, HDRIs, audio or music.
* No external font files; the UI uses Godot's built-in default font.
* No physics engine beyond Godot's built-in nodes (the simulation uses
  kinematic transforms, not rigid bodies).
* No external math or graph library; the graph is drawn with Godot's `_draw()`
  and `draw_polyline()`.
* No cloud service, analytics, telemetry upload or network call at runtime.
* No third-party inverse-kinematics or robotics library; the project's own solver is
  in `core/robot/arm_kinematics.gd` (closed form plus damped least squares).

---

## How this inventory was verified

| Check | Result |
| --- | --- |
| Runtime dependencies in `project.godot` | Only `[application]`, `[display]`, `[dotnet]` (unused assembly name), `[rendering]`; no plugins or autoloads |
| Asset files outside code/data | `icon.svg`, `screenshot.png`; both original |
| Imports in code | No third-party `preload`/`load` of assets; 3D meshes are built in code |
| `core/` engine services | No `Node`, `FileAccess`, `DirAccess`, `Input`, `get_tree()` or `OS` references |
| External processes at runtime | None; the program is a single Godot project |

If a new resource is added later, add a row to the appropriate table with its
version, licence, source and whether it is redistributed.

---

## Licence compliance notes

* **Godot (MIT):** the engine is not redistributed in this repository. If an
  export build is distributed, Godot's licence and copyright notice must be
  included with it, as the MIT licence requires.
* **Open Sans (OFL-1.1):** embedded in Godot, not copied by this project. If the
  font file were extracted and redistributed, the OFL notice would need to travel
  with it.
* **PlantUML (GPL-3.0):** used as a separate documentation tool; the JAR is not
  distributed. The generated PNGs are output, not a derivative of the tool's
  source.
* **Dobot manual:** reference only; no copyrighted material is reproduced.
* **Project code and assets:** original work by the group; no licence file has
  been added because the repository is a course submission. Add one before
  publishing the code publicly if that is intended.
