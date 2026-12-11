class_name NetTransport
extends RefCounted

## 네트워크 패킷 전송 추상 인터페이스.
## 추후 SteamP2PTransport 등으로 교체할 수 있도록 최소한의 송수신 규격만 정의한다.

@warning_ignore("unused_signal")
signal packet_received(packet: Dictionary)
@warning_ignore("unused_signal")
signal peer_disconnected(reason: String)


func send_packet(_packet: Dictionary) -> void:
	push_error("[NetTransport] send_packet must be overridden")


func poll_packets() -> Array[Dictionary]:
	return []


func is_peer_connected() -> bool:
	return false


func close() -> void:
	pass
