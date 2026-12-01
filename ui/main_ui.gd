## Root of the GUI layer: lays out the panels over the 3D viewport.
##
## The UI is a pure view + controller over the Simulation facade. It reads the
## per-frame `SimulationSnapshot`, sends commands to `Simulation` and never owns
## robot state, which is why the same model runs in the headless tests.
class_name MainUI
extends Control

var simulation: Simulation
var control_panel: ControlPanel
var queue_panel: QueuePanel
var graph: TelemetryGraph
var design_panel: DesignPanel
var _paused_label: Label


func setup(sim: Simulation) -> void:
	simulation = sim
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	control_panel = ControlPanel.new()
	control_panel.setup(simulation)
	control_panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	control_panel.offset_left = 16.0
	control_panel.offset_right = 392.0
	control_panel.offset_top = 16.0
	control_panel.offset_bottom = -16.0
	add_child(control_panel)

	queue_panel = QueuePanel.new()
	queue_panel.setup(simulation)
	queue_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	queue_panel.offset_left = -392.0
	queue_panel.offset_right = -16.0
	queue_panel.offset_top = 16.0
	queue_panel.offset_bottom = -16.0
	add_child(queue_panel)

	graph = TelemetryGraph.new()
	graph.setup(simulation.telemetry)
	graph.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	graph.offset_left = 408.0
	graph.offset_right = -408.0
	graph.offset_top = -244.0
	graph.offset_bottom = -16.0
	add_child(graph)

	design_panel = DesignPanel.new()
	design_panel.setup(simulation)
	design_panel.anchor_left = 0.5
	design_panel.anchor_right = 0.5
	design_panel.offset_left = -230.0
	design_panel.offset_right = 230.0
	design_panel.offset_top = 64.0
	design_panel.visible = false
	add_child(design_panel)

	var design_button := UITheme.button("Design robot")
	design_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	design_button.offset_left = 60.0
	design_button.offset_right = 190.0
	design_button.offset_top = 16.0
	design_button.pressed.connect(func() -> void: design_panel.visible = not design_panel.visible)
	add_child(design_button)
	simulation.attach(self)

	_paused_label = UITheme.heading("PAUSED")
	_paused_label.add_theme_color_override("font_color", UITheme.ACCENT)
	_paused_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_paused_label.offset_top = 24.0
	_paused_label.offset_left = -40.0
	_paused_label.offset_right = 40.0
	_paused_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_paused_label.visible = false
	add_child(_paused_label)


## The graph reads the telemetry recorder of the model; a redesign creates a new one.
func on_notify(event: StringName, _payload: Dictionary) -> void:
	if event == &"design_changed":
		graph.setup(simulation.telemetry)


func refresh(snap: SimulationSnapshot) -> void:
	control_panel.refresh(snap)
	queue_panel.refresh(snap)
	graph.refresh()
	_paused_label.visible = snap.paused
