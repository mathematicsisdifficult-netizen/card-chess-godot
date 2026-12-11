class_name LoopbackTransport
extends "res://scripts/net/NetTransport.gd"

## 테스트 및 로컬 검증용 메모리 루프백 전송기.
## 실제 네트워크와 동일하게 JSON 직렬화/역직렬화 왕복을 거친다.

var _peer = null
var _inbox: Array[String] = []
var _connected: bool = false


static func create_pair() -> Array:
	var a = new()
	var b = new()
	a.link_to(b)
	b.link_to(a)
	return [a, b]


func link_to(other) -> void:
	_peer = other
	_connected = (other != null)


func send_packet(packet: Dictionary) -> void:
	if not _connected or _peer == null:
		return
	var raw := JSON.stringify(packet)
	_peer._enqueue_raw(raw)


func _enqueue_raw(raw_json: String) -> void:
	_inbox.append(raw_json)


func poll_packets() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _inbox.is_empty():
		return out
	var pending := _inbox.duplicate()
	_inbox.clear()
	for raw in pending:
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			var pkt := parsed as Dictionary
			out.append(pkt)
			packet_received.emit(pkt)
	return out


func is_peer_connected() -> bool:
	return _connected


func close() -> void:
	if _connected:
		_connected = false
		if _peer != null and _peer._connected:
			_peer._connected = false
			_peer.peer_disconnected.emit("closed")
		_peer = null
