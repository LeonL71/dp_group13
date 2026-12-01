## The command queue: stores commands, runs them in order, one at a time.
##
## The queue has an explicit `Status` so that "paused", "stopped" and "finished"
## can never be confused with each other:
##
##   IDLE      nothing started yet (or the queue was cleared / reloaded)
##   RUNNING   commands are being executed
##   PAUSED    stopped on purpose (Pause button, emergency stop, manual mode);
##             `resume()` continues exactly where it stopped
##   FINISHED  the last command completed; `start()` replays from the beginning
##
## Control strategies decide when to START a queue, but only `start()` and
## `resume()` leave the PAUSED / FINISHED states, so a pause always sticks.
##
## Emits `queue_changed`, `command_started`, `command_finished` and
## `queue_finished` through the Observer pattern.
class_name CommandQueue
extends Observable

enum Status { IDLE, RUNNING, PAUSED, FINISHED }

var _commands: Array[Command] = []
var _current: Command = null
var _index := 0
var _status := Status.IDLE
var _registries: Registries = null


## `registries` is only needed to rebuild commands from saved JSON.
func _init(registries: Registries = null) -> void:
	_registries = registries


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
	_status = Status.IDLE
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


## One line per command; the active command is marked ">" and the finished ones
## "✓" while the queue is running or paused.
func get_descriptions() -> Array[String]:
	var descriptions: Array[String] = []
	var show_progress := _status == Status.RUNNING or _status == Status.PAUSED
	for i in _commands.size():
		var marker := ""
		if show_progress and i == _index:
			marker = "> "
		elif show_progress and i < _index:
			marker = "✓ "
		descriptions.append(marker + _commands[i].describe())
	return descriptions


# --- Status -----------------------------------------------------------------

func get_status() -> Status:
	return _status


func status_text() -> String:
	match _status:
		Status.RUNNING:
			return "running"
		Status.PAUSED:
			return "paused"
		Status.FINISHED:
			return "finished"
		_:
			return "idle"


func is_running() -> bool:
	return _status == Status.RUNNING


func is_paused() -> bool:
	return _status == Status.PAUSED


func get_index() -> int:
	return _index


func get_current_command() -> Command:
	return _current


## Runs the queue from the beginning. Re-running a finished program replays it.
func start() -> void:
	if _commands.is_empty():
		return
	_status = Status.RUNNING
	_current = null
	_index = 0
	notify(&"queue_changed", {})


## Stops a running queue where it is. Does nothing in any other status.
func pause() -> void:
	if _status != Status.RUNNING:
		return
	_status = Status.PAUSED
	notify(&"queue_changed", {})


## Continues a paused queue from the command it was executing.
func resume() -> void:
	if _status != Status.PAUSED:
		return
	_status = Status.RUNNING
	notify(&"queue_changed", {})


## Pause when running, resume when paused, otherwise start.
func toggle() -> void:
	match _status:
		Status.RUNNING:
			pause()
		Status.PAUSED:
			resume()
		_:
			start()


## Ends the currently active command early (running or paused queues only).
func skip_current() -> void:
	if _status != Status.RUNNING and _status != Status.PAUSED:
		return
	_current = null
	_index = clampi(_index + 1, 0, _commands.size())
	if _index >= _commands.size():
		_finish()
	else:
		notify(&"queue_changed", {})


func reset_position() -> void:
	_current = null
	_index = 0
	_status = Status.IDLE
	notify(&"queue_changed", {})


## Advances the queue. Call once per simulation tick; does nothing unless the
## queue is RUNNING.
func tick(delta: float, robot: RobotModel) -> void:
	if _status != Status.RUNNING:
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
	_status = Status.FINISHED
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


## Replaces the queue with commands rebuilt from saved JSON. Entries of an unknown
## type are dropped; when `robot` is given, so are commands that do not apply to
## it (e.g. a move of a joint the robot does not have). Returns how many commands
## were loaded.
func load_from_dict_array(data: Array, robot: RobotModel = null) -> int:
	_commands.clear()
	_current = null
	_index = 0
	_status = Status.IDLE
	if _registries == null:
		push_error("CommandQueue: no registries, cannot rebuild commands from data")
	else:
		for entry in data:
			if not (entry is Dictionary):
				continue
			var command := _registries.command_from_dict(entry)
			if command == null:
				continue
			if robot != null:
				command.on_enqueued(robot)
			if robot != null and not command.is_valid_for(robot):
				push_warning("CommandQueue: dropped '%s', it does not apply to this robot" % command.describe())
				continue
			_commands.append(command)
	notify(&"queue_changed", {})
	return _commands.size()
