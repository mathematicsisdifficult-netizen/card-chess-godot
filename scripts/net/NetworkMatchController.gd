class_name NetworkMatchController
extends RefCounted

## 권위 호스트 기반 온라인 대전 동기화 컨트롤러.
## - 호스트(P1): MatchAuthority가 덱 생성/검증/커맨드 적용을 독점하고 승인된 커맨드만 브로드캐스트
## - 게스트(P2): 입력을 cmd_request로만 보내고, 호스트가 승인한 cmd를 받은 뒤에만 엔진에 적용
## - 상태 해시는 권위 엔진이 확정하며 게스트는 자신의 로컬 엔진과 비교해 Desync를 감지

signal match_initialized(events: Array)
signal remote_events_applied(events: Array)
signal desync_detected(seq: int, expected_hash: String, actual_hash: String)
signal peer_error(reason: String)
signal peer_disconnected(reason: String)
signal command_rejected(seq: int, reason: String)
signal command_approved(cmd: Dictionary, seq: int)
signal pending_request_changed(pending: bool)

const MatchCommandScript := preload("res://scripts/core/MatchCommand.gd")
const NetTransportScript := preload("res://scripts/net/NetTransport.gd")
const MatchAuthorityScript := preload("res://scripts/net/MatchAuthority.gd")

var engine: GameEngine
var transport: NetTransportScript
var local_player: int = 1 # 1 = Host, 2 = Guest
var is_host: bool = true
var send_seq: int = 0
var recv_seq: int = 0
var is_initialized: bool = false
var first_turn_player_id: int = 1
var authority = null
var pending_request: bool = false
var _has_connected: bool = false
var _disconnect_emitted: bool = false
var _local_request_seq: int = 0
var _last_request_seq: int = 0
var _accepted_request_seq: int = 0
var _pending_since_msec: int = 0
var _pending_retry_count: int = 0
var _pending_cmd: Dictionary = {}
var _resync_requested: bool = false

const PENDING_RETRY_MS := 4000
const PENDING_GIVEUP_MS := 12000


func _init(p_engine: GameEngine, p_transport: NetTransportScript, p_local_player: int) -> void:
	engine = p_engine
	transport = p_transport
	local_player = 2 if p_local_player == 2 else 1
	is_host = (local_player == 1)
	if is_host:
		authority = MatchAuthorityScript.new(engine)
	if transport != null:
		if transport.is_peer_connected():
			_has_connected = true
		if not transport.peer_disconnected.is_connected(_on_transport_peer_disconnected):
			transport.peer_disconnected.connect(_on_transport_peer_disconnected)


func _set_pending_request(value: bool, cmd: Dictionary = {}) -> void:
	if pending_request == value:
		return
	pending_request = value
	if value:
		_pending_since_msec = Time.get_ticks_msec()
		_pending_retry_count = 0
		_pending_cmd = cmd.duplicate(true)
	else:
		_pending_cmd.clear()
	pending_request_changed.emit(value)


func _check_pending_timeout() -> void:
	if not pending_request:
		return
	var elapsed := Time.get_ticks_msec() - _pending_since_msec
	if elapsed >= PENDING_GIVEUP_MS:
		command_rejected.emit(_local_request_seq, "approval_timeout")
		_set_pending_request(false)
		return
	if elapsed >= PENDING_RETRY_MS * (_pending_retry_count + 1) and _pending_retry_count < 2 and transport != null:
		_pending_retry_count += 1
		transport.send_packet({
			"msg": "cmd_request",
			"req_seq": _local_request_seq,
			"cmd": _pending_cmd,
			"retry": _pending_retry_count,
		})


func host_start_match(p1_race: String, p2_race: String, forced_first_turn_player_id: int = 0) -> Array[GameEvent]:
	if not is_host or engine == null:
		return []
	if authority == null:
		authority = MatchAuthorityScript.new(engine)
	var result: Dictionary = authority.start_match(p1_race, p2_race, forced_first_turn_player_id)
	if result.is_empty():
		peer_error.emit("authority_start_failed")
		return []
	var events: Array[GameEvent] = result.get("events", [])
	first_turn_player_id = int(result.get("first_turn_player_id", 1))
	is_initialized = true
	send_seq = 0
	recv_seq = 0
	_local_request_seq = 0
	_last_request_seq = 0
	_accepted_request_seq = 0
	_resync_requested = false
	_set_pending_request(false)

	if transport != null:
		transport.send_packet({
			"msg": "match_init",
			"p1_race": p1_race,
			"p2_race": p2_race,
			"p1_deck": result.get("p1_deck", []),
			"p2_deck": result.get("p2_deck", []),
			"p1_hand": result.get("p1_hand", []),
			"p2_hand": result.get("p2_hand", []),
			"first_turn_player_id": first_turn_player_id,
			"p1_deck_commit": str(result.get("p1_deck_commit", "")),
			"p2_deck_commit": str(result.get("p2_deck_commit", "")),
			"state_hash": str(result.get("state_hash", "")),
		})
	match_initialized.emit(events)
	return events


func send_local_command(cmd: Dictionary) -> Array[GameEvent]:
	if not is_initialized or engine == null:
		return []
	var cmd_player := int(cmd.get("player", 0))
	if cmd_player != local_player:
		return []

	# 호스트는 권위 엔진에서 검증·적용 후 승인된 커맨드만 브로드캐스트한다.
	if is_host:
		return _submit_to_authority(cmd)

	# 게스트는 로컬에서 절대 적용하지 않고 승인 요청만 보낸다.
	# 승인 대기 중에는 중복 입력을 아예 무시한다.
	if pending_request or transport == null:
		return []
	_local_request_seq += 1
	_set_pending_request(true, cmd)
	transport.send_packet({
		"msg": "cmd_request",
		"req_seq": _local_request_seq,
		"cmd": cmd,
	})
	return []


func _submit_to_authority(cmd: Dictionary, notify_peer: bool = false) -> Array[GameEvent]:
	if authority == null or not is_host:
		return []
	var result: Dictionary = authority.validate_and_apply(cmd)
	if not bool(result.get("ok", false)):
		var reason := str(result.get("reason", "rejected"))
		var reject_seq := int(result.get("seq", -1))
		command_rejected.emit(reject_seq, reason)
		if notify_peer and transport != null:
			transport.send_packet({
				"msg": "cmd_reject",
				"seq": reject_seq,
				"reason": reason,
			})
		return []
	var seq := int(result.get("seq", 0))
	send_seq = seq
	var events: Array[GameEvent] = result.get("events", [])
	var wire_cmd := cmd.duplicate(true)
	for ev in events:
		if ev is GameEvent and ev.type == GameEvent.Type.DRAW_CARD and not bool(ev.payload.get("initial", false)):
			var snap := MatchCommandScript.serialize_card(ev.payload.get("card") as CardData)
			wire_cmd["drawn_card"] = snap
			authority.attach_draw_snapshot(seq, snap)
			break
	if transport != null:
		transport.send_packet({
			"msg": "cmd",
			"seq": seq,
			"cmd": wire_cmd,
			"state_hash": str(result.get("state_hash", "")),
		})
	remote_events_applied.emit(events)
	return events


func poll() -> void:
	if transport == null:
		return
	_check_pending_timeout()
	if transport.is_peer_connected():
		_has_connected = true
	var packets := transport.poll_packets()
	for pkt in packets:
		_handle_packet(pkt)
	if _has_connected and not _disconnect_emitted and not transport.is_peer_connected():
		_disconnect_emitted = true
		_set_pending_request(false)
		peer_disconnected.emit("closed")


func _on_transport_peer_disconnected(reason: String) -> void:
	if _disconnect_emitted:
		return
	_disconnect_emitted = true
	_set_pending_request(false)
	peer_disconnected.emit(reason)


func _handle_packet(pkt: Dictionary) -> void:
	var msg := str(pkt.get("msg", ""))
	match msg:
		"match_init":
			if is_host:
				return
			var p1_race := str(pkt.get("p1_race", "slaughter_orc"))
			var p2_race := str(pkt.get("p2_race", "treelord_elf"))
			var p1_deck: Array = pkt.get("p1_deck", [])
			var p2_deck: Array = pkt.get("p2_deck", [])
			var p1_hand: Array = pkt.get("p1_hand", [])
			var p2_hand: Array = pkt.get("p2_hand", [])
			first_turn_player_id = 2 if int(pkt.get("first_turn_player_id", pkt.get("first_player", 1))) == 2 else 1
			# P1 덱은 정렬된 공개 사본이므로 초기 손패는 권위 스냅샷으로 덮어쓴다.
			engine.start_new_game_with_decks(p1_deck, p2_deck, p1_race, p2_race, first_turn_player_id, false)
			MatchCommandScript.apply_initial_hands(engine, p1_hand, p2_hand)
			var events: Array[GameEvent] = []
			events.append(GameEvent.make(GameEvent.Type.GAME_START, {
				"p1_race": p1_race, "p2_race": p2_race, "first_player": first_turn_player_id,
			}))
			for p in [1, 2]:
				for card in engine.hands[p]:
					events.append(GameEvent.make(GameEvent.Type.DRAW_CARD, {
						"player": p, "card": card, "initial": true,
					}))
			events.append(GameEvent.make(GameEvent.Type.TURN_START, {
				"player": engine.current_player, "turn": engine.turn_number,
			}))
			events.append(GameEvent.make(GameEvent.Type.PHASE_CHANGE, {
				"player": engine.current_player, "phase": engine.phase,
			}))
			events.append(GameEvent.make(GameEvent.Type.CAPTURE_UPDATE, {
				"p1": 0, "p2": 0, "goal": GameEngine.WIN_CAPTURE_COUNT,
			}))
			is_initialized = true
			send_seq = 0
			recv_seq = 0
			_resync_requested = false
			_set_pending_request(false)

			var expected_hash := str(pkt.get("state_hash", ""))
			var actual_hash := MatchCommandScript.compute_state_hash(engine)
			if expected_hash != "" and expected_hash != actual_hash:
				desync_detected.emit(0, expected_hash, actual_hash)
			match_initialized.emit(events)

		"cmd_request":
			# 게스트가 보낸 승인 요청은 호스트만 처리한다.
			if not is_host:
				return
			if not is_initialized:
				peer_error.emit("cmd_request_before_init")
				return
			var req_seq := int(pkt.get("req_seq", 0))
			if req_seq < _last_request_seq or (_accepted_request_seq >= req_seq and req_seq <= _last_request_seq):
				peer_error.emit("stale_cmd_request")
				return
			_last_request_seq = maxi(_last_request_seq, req_seq)
			var requested: Dictionary = pkt.get("cmd", {})
			if int(requested.get("player", 0)) != 2:
				peer_error.emit("invalid_remote_player")
				return
			var accepted_events := _submit_to_authority(requested, true)
			if not accepted_events.is_empty():
				_accepted_request_seq = req_seq

		"cmd":
			# 호스트는 네트워크 cmd를 절대 신뢰하지 않는다(자기 권위 엔진만 사용).
			if is_host:
				return
			if not is_initialized:
				peer_error.emit("received_cmd_before_init")
				return
			var cmd: Dictionary = pkt.get("cmd", {})
			var remote_player := int(cmd.get("player", 0))
			# cmd 패킷은 권위 호스트만 보낸다. 게스트가 낸 명령도 승인 후엔 Host가 다시 브로드캐스트한다.
			if remote_player != 1 and remote_player != 2:
				peer_error.emit("invalid_remote_player")
				return
			var seq := int(pkt.get("seq", 0))
			if seq <= recv_seq:
				peer_error.emit("stale_cmd_seq_%d" % seq)
				return
			if seq > recv_seq + 1:
				if not _resync_requested and transport != null:
					_resync_requested = true
					transport.send_packet({
						"msg": "resync_request",
						"last_seq": recv_seq,
						"last_hash": MatchCommandScript.compute_state_hash(engine),
					})
				return
			recv_seq = seq
			var events := MatchCommandScript.apply(engine, cmd)
			if events.is_empty():
				peer_error.emit("remote_cmd_rejected_seq_%d" % seq)
				return
			var expected_hash := str(pkt.get("state_hash", ""))
			var actual_hash := MatchCommandScript.compute_state_hash(engine)
			if expected_hash != "" and expected_hash != actual_hash:
				desync_detected.emit(seq, expected_hash, actual_hash)
			command_approved.emit(cmd, seq)
			_resync_requested = false
			if pending_request and int(cmd.get("player", 0)) == local_player:
				_set_pending_request(false)
			remote_events_applied.emit(events)

		"resync_request":
			if not is_host or authority == null:
				return
			var last_seq := int(pkt.get("last_seq", 0))
			for entry in authority.get_command_log():
				var entry_seq := int(entry.get("seq", 0))
				if entry_seq <= last_seq or transport == null:
					continue
				transport.send_packet({
					"msg": "cmd",
					"seq": entry_seq,
					"cmd": entry.get("cmd", {}),
					"state_hash": str(entry.get("state_hash", "")),
				})

		"cmd_reject":
			if is_host:
				return
			_set_pending_request(false)
			command_rejected.emit(int(pkt.get("seq", -1)), str(pkt.get("reason", "rejected")))
