class_name EventQueuePlayer
extends Node

## 2단계 핵심: 엔진이 방출한 GameEvent 배열을 순서대로 비동기(await) 연출하는 오케스트레이터.
## 로직 계산과 화면 연출을 완전히 분리한다.

signal playback_started
signal playback_finished
signal event_started(event: GameEvent)

var _queue: Array[GameEvent] = []
var is_playing: bool = false
var _handler: Callable
var _gen: int = 0


func set_handler(handler: Callable) -> void:
	_handler = handler


func enqueue(events: Array[GameEvent]) -> void:
	if events.is_empty():
		return
	for ev in events:
		_queue.append(ev)
	if not is_playing:
		_drain_queue()


func clear() -> void:
	_gen += 1
	_queue.clear()
	is_playing = false


func _drain_queue() -> void:
	var my_gen := _gen
	is_playing = true
	playback_started.emit()

	while not _queue.is_empty():
		if my_gen != _gen:
			return
		var ev: GameEvent = _queue.pop_front()
		event_started.emit(ev)
		if _handler.is_valid():
			await _handler.call(ev)
		if my_gen != _gen:
			return

	is_playing = false
	playback_finished.emit()
