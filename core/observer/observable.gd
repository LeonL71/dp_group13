## Minimal Observer pattern (Subject side).
##
## Core event bus used by the simulation so that views, sensors and loggers can
## react to model changes without the model knowing about any of them.
##
## This class deliberately depends only on RefCounted: no Node, no scene tree,
## no engine singletons. It can therefore be exercised by headless unit tests.
class_name Observable
extends RefCounted

var _observers: Array = []


## Registers an observer. An observer is any object exposing `on_event(event, payload)`.
func attach(observer: Object) -> bool:
	if observer == null or _observers.has(observer):
		return false
	if not observer.has_method("on_event"):
		push_error("Observable: observer %s has no on_event(event, payload)" % observer)
		return false
	_observers.append(observer)
	return true


func detach(observer: Object) -> bool:
	var index := _observers.find(observer)
	if index == -1:
		return false
	_observers.remove_at(index)
	return true


func detach_all() -> void:
	_observers.clear()


func get_observer_count() -> int:
	return _observers.size()


## Broadcasts an event. Iterating over a copy keeps notifications safe when an
## observer detaches itself while handling an event.
func notify(event: StringName, payload: Dictionary = {}) -> void:
	for observer in _observers.duplicate():
		observer.on_event(event, payload)
