## The command queue: stores commands, runs them in order, one at a time.
##
## Emits `queue_changed`, `command_started`, `command_finished` and
## `queue_finished` through the Observer pattern, so the GUI list and the
## telemetry log stay in sync without the queue knowing they exist.
class_name CommandQueue
extends Observable

var _commands: Array[Command] = []
var _current: Command = null
var _index := 0
var _running := false


func enqueue(command: Command) -> bool:
	if command == null:
		return false
	_commands.append(command)
	notify(&"queue_changed", {})
	return true


func insert_at(index: int, command: Command) -> bool:
	if command == null:
		return false
	var clamped := clampi(index, 0, _commands.size())
	_commands.insert(clamped, command)
	notify(&"queue_changed", {})
	return true


func remove_at(index: int) -> Command:
	if index < 0 or index >= _commands.size():
		return null
	var command := _commands[index]
	_commands.remove_at(index)
	if _index > index:
		_index -= 1
	if _current != null and _current == command:
		_current = null
	notify(&"queue_changed", {})
	return command


func clear() -> void:
	_commands.clear()
	_current = null
	_index = 0
	_running = false
	notify(&"queue_changed", {})


func size() -> int:
	return _commands.size()


func is_empty() -> bool:
	return _commands.is_empty()


func get_commands() -> Array[Command]:
	return _commands


func get_command(index: int) -> Command:
	if index < 0 or index >= _commands.size():
		return null
	return _commands[index]


func get_descriptions() -> Array[String]:
	var descriptions: Array[String] = []
	for i in _commands.size():
		var marker := ""
		if _running and i == _index:
			marker = "> "
		elif _running and i < _index:
			marker = "✓ "
		descriptions.append(marker + _commands[i].describe())
	return descriptions


func is_running() -> bool:
	return _running


func get_index() -> int:
	return _index


func get_current_command() -> Command:
	return _current


## Runs the queue from the beginning. Re-running a finished program replays it.
func start() -> void:
	if _commands.is_empty():
		return
	_running = true
	_current = null
	_index = 0
	notify(&"queue_changed", {})


func pause() -> void:
	if not _running:
		return
	_running = false
	notify(&"queue_changed", {})


func toggle() -> void:
	if _running:
		pause()
	else:
		start()


## Ends the currently active command early.
func skip_current() -> void:
	if _current != null:
		_current = null
	_index = clampi(_index + 1, 0, _commands.size())
	if _index >= _commands.size():
		_finish()
	else:
		notify(&"queue_changed", {})


func reset_position() -> void:
	_current = null
	_index = 0
	_running = false
	notify(&"queue_changed", {})


## Advances the queue. Call once per simulation tick.
func tick(delta: float, robot: RobotModel) -> void:
	if not _running:
		return
	if _current == null:
		if _index >= _commands.size():
			_finish()
			return
		_current = _commands[_index]
		_current.execute(robot)
		notify(&"command_started", {"index": _index, "description": _current.describe()})
		return

	if _current.update(delta, robot):
		notify(&"command_finished", {"index": _index, "description": _current.describe()})
		_current = null
		_index += 1
		if _index >= _commands.size():
			_finish()
		else:
			notify(&"queue_changed", {})


func _finish() -> void:
	_running = false
	_current = null
	_index = _commands.size()
	notify(&"queue_changed", {})
	notify(&"queue_finished", {"count": _commands.size()})


## Serialises the whole queue (used to save a program).
func to_dict_array() -> Array:
	var data: Array = []
	for command in _commands:
		data.append(command.to_dict())
	return data


## Replaces the queue with commands rebuilt from saved JSON.
func load_from_dict_array(data: Array) -> void:
	_commands.clear()
	_current = null
	_index = 0
	_running = false
	for entry in data:
		if not (entry is Dictionary):
			continue
		var command := CommandLibrary.from_dict(entry)
		if command != null:
			_commands.append(command)
	notify(&"queue_changed", {})
