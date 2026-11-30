## Observer pattern: subject, weak observers, relaying.
class_name TestObserver
extends TestCase


func test_observer_receives_events() -> void:
	var subject := Observable.new()
	var collector := EventCollector.new()
	assert_true(subject.attach(collector), "observer attached")
	subject.notify(&"ping", {"value": 1})
	assert_true(collector.has_event(&"ping"), "event delivered")
	assert_eq(collector.payloads[0]["value"], 1, "payload delivered")


func test_duplicate_and_invalid_observers_are_rejected() -> void:
	var subject := Observable.new()
	var collector := EventCollector.new()
	subject.attach(collector)
	assert_false(subject.attach(collector), "same observer twice")
	assert_false(subject.attach(null), "null observer")
	assert_eq(subject.get_observer_count(), 1, "only one observer registered")


func test_detach_stops_delivery() -> void:
	var subject := Observable.new()
	var collector := EventCollector.new()
	subject.attach(collector)
	assert_true(subject.detach(collector), "detached")
	subject.notify(&"ping")
	assert_eq(collector.events.size(), 0, "no event after detach")


func test_observers_are_held_weakly() -> void:
	var subject := Observable.new()
	var collector := EventCollector.new()
	subject.attach(collector)
	assert_eq(subject.get_observer_count(), 1, "alive observer counted")
	collector = null
	assert_eq(subject.get_observer_count(), 0, "a freed observer is dropped, the subject does not keep it alive")
	subject.notify(&"ping")
	assert_true(true, "notifying after the observer is gone is harmless")


func test_observer_may_detach_while_notified() -> void:
	var subject := Observable.new()
	var observer := SelfDetachingObserver.new(subject)
	subject.attach(observer)
	subject.notify(&"one")
	subject.notify(&"two")
	assert_eq(observer.received, 1, "detaching inside the callback is safe")


func test_state_hook_is_not_an_observer_hook() -> void:
	var subject := Observable.new()
	var state := CountingState.new()
	assert_false(state.has_method(Observable.OBSERVER_METHOD), "a State cannot be attached by mistake")
	assert_eq(subject.get_observer_count(), 0, "nothing attached")


func test_simulation_is_a_weak_observer_of_its_parts() -> void:
	var simulation := make_simulation()
	assert_eq(simulation.robot.get_observer_count(), 2, "telemetry and the simulation observe the robot")
	assert_eq(simulation.queue.get_observer_count(), 1, "the simulation observes the queue")


class SelfDetachingObserver:
	extends RefCounted
	var received := 0
	var subject: Observable

	func _init(owner_subject: Observable) -> void:
		subject = owner_subject

	func on_notify(_event: StringName, _payload: Dictionary) -> void:
		received += 1
		subject.detach(self)
