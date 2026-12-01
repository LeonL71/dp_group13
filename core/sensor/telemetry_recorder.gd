## Observer + ring buffer: samples every sensor on each robot tick and keeps a
## short history per channel for the graphs and for CSV export.
##
## It is an observer of the robot, never a subject: nobody listens to the
## recorder, the graph simply reads the history it exposes. The simulation runs
## at a fixed 120 Hz, so 480 samples are the last four seconds.
class_name TelemetryRecorder
extends RefCounted

const DEFAULT_CAPACITY := 480

var capacity := DEFAULT_CAPACITY
var _sensors: Array[Sensor] = []
var _history: Dictionary = {}
var _labels: Dictionary = {}
var _ranges: Dictionary = {}
var sample_count := 0


func add_sensor(sensor: Sensor) -> void:
	if sensor == null:
		return
	_sensors.append(sensor)
	for channel in sensor.get_channel_ids():
		if not _history.has(channel):
			_history[channel] = []
		_labels[channel] = sensor.get_label(channel)
		_ranges[channel] = sensor.get_expected_range(channel)


## Observer callback. The recorder listens to the robot, never the other way
## around, so the model stays unaware of telemetry.
func on_notify(event: StringName, _payload: Dictionary = {}) -> void:
	if event == &"robot_ticked":
		sample()


func sample() -> void:
	# Two sensors may offer the same channel; the first one wins, so a channel is
	# never written twice per sample.
	var written := {}
	for sensor in _sensors:
		var values := sensor.read()
		for channel in values.keys():
			if written.has(channel):
				continue
			written[channel] = true
			if not _history.has(channel):
				_history[channel] = []
				_labels[channel] = sensor.get_label(channel)
			var buffer: Array = _history[channel]
			buffer.append(float(values[channel]))
			if buffer.size() > capacity:
				buffer.pop_front()
	sample_count += 1


func get_channel_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for channel in _history.keys():
		ids.append(channel)
	ids.sort()
	return ids


func get_label(channel: StringName) -> String:
	return String(_labels.get(channel, String(channel)))


func get_history(channel: StringName) -> Array:
	return _history.get(channel, [])


func get_latest(channel: StringName) -> float:
	var history: Array = _history.get(channel, [])
	return float(history.back()) if not history.is_empty() else 0.0


func get_expected_range(channel: StringName) -> Vector2:
	return _ranges.get(channel, Vector2(0.0, 1.0))


func clear() -> void:
	for channel in _history.keys():
		_history[channel] = []
	sample_count = 0


## CSV snapshot of the recorded history (used by the "Export CSV" button).
func to_csv() -> String:
	var columns := get_channel_ids()
	var rows: PackedStringArray = []
	var header: PackedStringArray = []
	for channel in columns:
		header.append(String(channel))
	rows.append(",".join(header))
	var row_count := 0
	for channel in columns:
		row_count = maxi(row_count, (get_history(channel) as Array).size())
	for row in row_count:
		var cells: PackedStringArray = []
		for channel in columns:
			var history: Array = get_history(channel)
			cells.append("%.4f" % float(history[row]) if row < history.size() else "")
		rows.append(",".join(cells))
	return "\n".join(rows)
