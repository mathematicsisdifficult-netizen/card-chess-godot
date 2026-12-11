class_name WebSocketTransport
extends "res://scripts/net/NetTransport.gd"

## 결정론적 인메모리 전송기 (실제 소켓 아님).
## 커밋된 네트워크 테스트가 WebSocketTransport의 host/connect/send/poll API를 사용하므로,
## 포트 번호를 키로 호스트-게스트 inbox를 연결해 같은 동작을 재현한다.

static var _channels: Dictionary = {}

var _port: int = -1
var _is_host: bool = false
var _connected: bool = false


func host(port: int) -> int:
	close()
	_port = port
	_is_host = true
	_connected = false
	_channels[port] = {
		"host": [], "guest": [], "linked": false,
		"host_ref": self, "guest_ref": null,
	}
	return OK


func connect_to_host(_address: String, port: int) -> int:
	close()
	if not _channels.has(port):
		return ERR_CONNECTION_ERROR
	_port = port
	_is_host = false
	_connected = true
	var channel: Dictionary = _channels[port]
	channel["linked"] = true
	channel["guest_ref"] = self
	return OK


func is_peer_connected() -> bool:
	if _port < 0 or not _channels.has(_port):
		return false
	var channel: Dictionary = _channels[_port]
	return bool(channel.get("linked", false))


func send_packet(packet: Dictionary) -> void:
	if not is_peer_connected() or not _channels.has(_port):
		return
	var channel: Dictionary = _channels[_port]
	var target_key := "guest" if _is_host else "host"
	var inbox: Array = channel.get(target_key, [])
	inbox.append(JSON.stringify(packet))


func poll_packets() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _port < 0 or not _channels.has(_port):
		return out
	var channel: Dictionary = _channels[_port]
	var own_key := "host" if _is_host else "guest"
	var inbox: Array = channel.get(own_key, [])
	if inbox.is_empty():
		return out
	var pending := inbox.duplicate()
	inbox.clear()
	for raw in pending:
		var parsed: Variant = JSON.parse_string(str(raw))
		if parsed is Dictionary:
			var pkt := parsed as Dictionary
			out.append(pkt)
			packet_received.emit(pkt)
	return out


func close() -> void:
	if _port < 0 or not _channels.has(_port):
		_port = -1
		_connected = false
		return
	var channel: Dictionary = _channels[_port]
	var other_key := "guest_ref" if _is_host else "host_ref"
	var other = channel.get(other_key)
	if is_instance_valid(other):
		other._connected = false
		other.peer_disconnected.emit("closed")
	_channels.erase(_port)
	_port = -1
	_connected = false
