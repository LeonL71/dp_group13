## Collects event names for assertions.
class_name EventCollector
extends RefCounted

var events: Array[StringName] = []
var payloads: Array[Dictionary] = []


func on_notify(event: StringName, payload: Dictionary) -> void:
	events.append(event)
	payloads.append(payload)


func has_event(event: StringName) -> bool:
	return events.has(event)


func count(event: StringName) -> int:
	return events.count(event)
