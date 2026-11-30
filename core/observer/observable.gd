## Minimal Observer pattern (Subject side).
##
## Event channel used by the model so that views, sensors and loggers can react
## to changes without the model knowing about any of them.
##
## * An observer is any object exposing `on_notify(event, payload)`. The method
##   is deliberately NOT called `on_event`: that name belongs to `State`, where it
##   means "try to consume this event" and returns a bool.
## * Observers are held WEAKLY. A subject therefore never keeps its observers
##   alive, which removes the reference cycles (e.g. simulation -> queue ->
##   simulation) that Godot's reference counting could not free. The flip side:
##   whoever subscribes must keep the observer alive itself (a scene node, or a
##   field of the object that owns the subject).
##
## This class depends only on RefCounted: no Node, no scene tree, no engine
## singletons, so it can be exercised by headless unit tests.
class_name Observable
extends RefCounted

const OBSERVER_METHOD := &"on_notify"

## WeakRef entries; dead ones are pruned lazily.
var _observers: Array = []


## Registers an observer. Returns false for null, duplicates and objects that do
## not implement `on_notify(event, payload)`.
func attach(observer: Object) -> bool:
	if observer == null or _index_of(observer) != -1:
		return false
	if not observer.has_method(OBSERVER_METHOD):
		push_error("Observable: observer %s has no on_notify(event, payload)" % observer)
		return false
	_observers.append(weakref(observer))
	return true


func detach(observer: Object) -> bool:
	var index := _index_of(observer)
	if index == -1:
		return false
	_observers.remove_at(index)
	return true


func detach_all() -> void:
	_observers.clear()


## Number of observers that are still alive.
func get_observer_count() -> int:
	_prune()
	return _observers.size()


## Broadcasts an event. Iterating over a copy keeps notifications safe when an
## observer detaches itself while handling an event.
func notify(event: StringName, payload: Dictionary = {}) -> void:
	for entry in _observers.duplicate():
		var observer: Variant = (entry as WeakRef).get_ref()
		if observer != null:
			observer.on_notify(event, payload)
	_prune()


func _index_of(observer: Object) -> int:
	for i in _observers.size():
		if (_observers[i] as WeakRef).get_ref() == observer:
			return i
	return -1


func _prune() -> void:
	for i in range(_observers.size() - 1, -1, -1):
		if (_observers[i] as WeakRef).get_ref() == null:
			_observers.remove_at(i)
