## Builds the default set of registries by scanning the plug-in folders.
##
## Used by the composition root (`scenes/main.gd`) and by the tests. Dropping a
## new `.gd` file into one of these folders is enough to add a tool, sensor,
## command, control strategy or motion profile; nothing else has to change.
class_name RegistryLoader
extends RefCounted

const TOOLS_DIRECTORY := "res://core/robot/tools"
const SENSORS_DIRECTORY := "res://core/sensor/kinds"
const COMMANDS_DIRECTORY := "res://core/command/kinds"
const STRATEGIES_DIRECTORY := "res://core/control/strategies"
const PROFILES_DIRECTORY := "res://core/robot/profiles"


static func load_default() -> Registries:
	var registries := Registries.new()
	registries.tools.register_all(ScriptScanner.scan(TOOLS_DIRECTORY))
	registries.sensors.register_all(ScriptScanner.scan(SENSORS_DIRECTORY))
	registries.commands.register_all(ScriptScanner.scan(COMMANDS_DIRECTORY))
	registries.strategies.register_all(ScriptScanner.scan(STRATEGIES_DIRECTORY))
	registries.profiles.register_all(ScriptScanner.scan(PROFILES_DIRECTORY))
	return registries
