## Sensor graph: plots every telemetry channel the recorder is collecting.
##
## Each channel is normalised against its own expected range so joint angles,
## tool positions and motor loads can share one chart. Clicking a legend chip
## hides or shows that channel.
class_name TelemetryGraph
extends Control

const PALETTE: Array[Color] = [
	Color(0.98, 0.72, 0.27),
	Color(0.35, 0.70, 0.95),
	Color(0.42, 0.85, 0.55),
	Color(0.93, 0.48, 0.45),
	Color(0.72, 0.55, 0.96),
	Color(0.35, 0.85, 0.85),
	Color(0.96, 0.60, 0.75),
	Color(0.85, 0.85, 0.45),
]

var recorder: TelemetryRecorder
var hidden_channels: Dictionary = {}
var _legend_rects: Dictionary = {}
var _channels: Array[StringName] = []


func setup(telemetry: TelemetryRecorder) -> void:
	recorder = telemetry
	mouse_filter = Control.MOUSE_FILTER_STOP
	_channels = recorder.get_channel_ids()
	custom_minimum_size = Vector2(0, 190)
	# Motor load channels are noisy; they start hidden and can be switched on
	# from the legend.
	for channel in _channels:
		if String(channel).begins_with("load."):
			hidden_channels[channel] = true


func refresh() -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color(0.075, 0.085, 0.10, 0.94), true)
	draw_rect(rect, Color(1.0, 1.0, 1.0, 0.07), false, 1.0)

	var font := get_theme_default_font()
	var font_size := 10
	var title_pos := Vector2(14.0, 20.0)
	draw_string(font, title_pos, "Sensor telemetry", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UITheme.PAPER)
	draw_string(
		font,
		title_pos + Vector2(150.0, 0.0),
		"%d samples · normalised per channel · click a legend entry to toggle" % recorder.sample_count,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		11,
		UITheme.MUTED
	)

	var legend_y := 32.0
	var legend_x := 14.0
	var legend_width := size.x - 28.0
	var row_height := 20.0
	_legend_rects.clear()

	for i in _channels.size():
		var channel := _channels[i]
		var color := PALETTE[i % PALETTE.size()]
		var text := "%s %.1f" % [recorder.get_label(channel), recorder.get_latest(channel)]
		var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var chip_width := text_size.x + 22.0
		if legend_x + chip_width > legend_width and legend_x > 14.0:
			legend_x = 14.0
			legend_y += row_height
		var chip := Rect2(Vector2(legend_x, legend_y - 11.0), Vector2(chip_width, row_height - 3.0))
		_legend_rects[channel] = chip
		var dim := hidden_channels.has(channel)
		var chip_color := color if not dim else color * Color(1, 1, 1, 0.25)
		draw_rect(Rect2(chip.position + Vector2(2, 6), Vector2(8, 8)), chip_color, true)
		draw_string(
			font,
			chip.position + Vector2(16.0, 13.0),
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size,
			UITheme.PAPER if not dim else UITheme.MUTED * Color(1, 1, 1, 0.6)
		)
		legend_x += chip_width + 10.0

	var plot_top := legend_y + row_height + 6.0
	var plot := Rect2(Vector2(46.0, plot_top), Vector2(size.x - 60.0, size.y - plot_top - 16.0))
	if plot.size.y < 20.0:
		return

	# Grid + axis labels (normalised 0..100% of each channel's range).
	for step in 5:
		var ratio := float(step) / 4.0
		var y := plot.position.y + plot.size.y * (1.0 - ratio)
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), Color(1, 1, 1, 0.07), 1.0)
		draw_string(
			font,
			Vector2(plot.position.x - 38.0, y + 4.0),
			"%d%%" % int(ratio * 100.0),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			10,
			UITheme.MUTED
		)

	var capacity := maxi(recorder.capacity, 2)
	for i in _channels.size():
		var channel := _channels[i]
		if hidden_channels.has(channel):
			continue
		var history := recorder.get_history(channel)
		if history.size() < 2:
			continue
		var expected := recorder.get_expected_range(channel)
		var span := maxf(expected.y - expected.x, 0.0001)
		var points := PackedVector2Array()
		var offset := capacity - history.size()
		for sample_index in history.size():
			var x := plot.position.x + plot.size.x * float(offset + sample_index) / float(capacity - 1)
			var normalised := clampf((float(history[sample_index]) - expected.x) / span, 0.0, 1.0)
			var y := plot.position.y + plot.size.y * (1.0 - normalised)
			points.append(Vector2(x, y))
		draw_polyline(points, PALETTE[i % PALETTE.size()], 1.6, true)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mouse_event := event as InputEventMouseButton
	if not mouse_event.pressed or mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return
	for channel in _legend_rects.keys():
		var chip: Rect2 = _legend_rects[channel]
		if chip.has_point(mouse_event.position):
			if hidden_channels.has(channel):
				hidden_channels.erase(channel)
			else:
				hidden_channels[channel] = true
			queue_redraw()
			accept_event()
			return
