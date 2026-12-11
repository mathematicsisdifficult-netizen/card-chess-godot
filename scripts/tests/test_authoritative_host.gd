extends SceneTree

## 권위 호스트(덱 생성/손패 소유/액션 검증) 테스트.

const MatchAuthorityScript := preload("res://scripts/net/MatchAuthority.gd")
const MatchCommandScript := preload("res://scripts/core/MatchCommand.gd")
const LoopbackTransportScript := preload("res://scripts/net/LoopbackTransport.gd")
const NetworkMatchControllerScript := preload("res://scripts/net/NetworkMatchController.gd")

var passed := 0
var failed := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] %s" % msg)


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_authority_deck_is_deterministic_and_valid()
	_test_opponent_deck_order_is_hidden()
	_test_guest_waits_for_authority()
	_test_duplicate_guest_request_blocked()
	_test_fake_hand_card_rejected()
	_test_resync_request_replays_log()
	_test_replay_export()
	print("Authoritative Host Test Summary: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _test_authority_deck_is_deterministic_and_valid() -> void:
	var a := MatchAuthorityScript.new(GameEngine.new())
	var b := MatchAuthorityScript.new(GameEngine.new())
	var ra: Dictionary = a.start_match("slaughter_orc", "rail_dwarf", 1, 12345)
	var rb: Dictionary = b.start_match("slaughter_orc", "rail_dwarf", 1, 12345)
	_check(not ra.is_empty() and not rb.is_empty(), "authority start_match returns payload")
	_check(ra.get("p1_deck") == rb.get("p1_deck"), "same seed produces same P1 deck order")
	_check(ra.get("p2_deck") == rb.get("p2_deck"), "same seed produces same P2 deck order")
	_check(str(ra.get("p1_deck_commit", "")) == str(rb.get("p1_deck_commit", "")), "deck commitment matches")
	_check(str(ra.get("state_hash", "")) == str(rb.get("state_hash", "")), "initial authority hash matches")

	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	var check: Dictionary = db.validate_deck(ra.get("p1_deck", []), "slaughter_orc")
	_check(bool(check.get("ok", false)), "authority generated a legal default deck")


func _test_opponent_deck_order_is_hidden() -> void:
	var pair := LoopbackTransportScript.create_pair()
	var host_ctrl := NetworkMatchControllerScript.new(GameEngine.new(), pair[0], 1)
	host_ctrl.host_start_match("slaughter_orc", "rail_dwarf", 1)
	var packets: Array[Dictionary] = pair[1].poll_packets()
	_check(packets.size() >= 1, "match_init packet was sent")
	var pkt: Dictionary = packets[0]
	_check(not pkt.has("match_seed"), "match_init does not leak the master seed")
	var actual: Array = MatchAuthorityScript.deterministic_deck_ids(
		"slaughter_orc", host_ctrl.authority.match_seed, 1
	)
	var sent: Array = pkt.get("p1_deck", [])
	_check(sent != actual, "P1 deck order is redacted on the wire")
	var sorted_actual: Array = actual.duplicate()
	sorted_actual.sort()
	_check(sent == sorted_actual, "redacted deck keeps the same card multiset")
	_check((pkt.get("p1_hand", []) as Array).size() == 3, "P1 initial hand snapshot is sent")
	_check((pkt.get("p2_hand", []) as Array).size() == 3, "P2 initial hand snapshot is sent")


func _test_guest_waits_for_authority() -> void:
	var pair := LoopbackTransportScript.create_pair()
	var host_eng := GameEngine.new()
	var guest_eng := GameEngine.new()
	var host_ctrl := NetworkMatchControllerScript.new(host_eng, pair[0], 1)
	var guest_ctrl := NetworkMatchControllerScript.new(guest_eng, pair[1], 2)

	host_ctrl.host_start_match("slaughter_orc", "rail_dwarf", 1)
	guest_ctrl.poll()
	_check(
		MatchCommandScript.compute_state_hash(host_eng) == MatchCommandScript.compute_state_hash(guest_eng),
		"initial hashes match after authority match_init"
	)

	# P1 드로우: 호스트 권위 엔진에서 즉시 적용되고 게스트는 수신 후 적용
	var host_draw := host_ctrl.send_local_command(MatchCommandScript.make_draw(1, CardData.Category.UNIT))
	_check(not host_draw.is_empty(), "host draw accepted by authority")
	guest_ctrl.poll()
	_check(
		MatchCommandScript.compute_state_hash(host_eng) == MatchCommandScript.compute_state_hash(guest_eng),
		"guest catches up after host-approved draw"
	)

	host_ctrl.send_local_command(MatchCommandScript.make_end_turn(1))
	guest_ctrl.poll()
	_check(host_eng.current_player == 2 and guest_eng.current_player == 2, "turn passed to guest")

	# P2 드로우: 게스트는 로컬 적용 없이 요청만 보낸다
	var before := MatchCommandScript.compute_state_hash(guest_eng)
	var guest_events := guest_ctrl.send_local_command(MatchCommandScript.make_draw(2, CardData.Category.UNIT))
	_check(guest_events.is_empty(), "guest send_local_command returns no local events")
	_check(MatchCommandScript.compute_state_hash(guest_eng) == before, "guest engine unchanged before host approval")
	host_ctrl.poll()
	_check(MatchCommandScript.compute_state_hash(host_eng) != before, "host authority applied guest request")
	guest_ctrl.poll()
	_check(
		MatchCommandScript.compute_state_hash(host_eng) == MatchCommandScript.compute_state_hash(guest_eng),
		"guest applied only after host broadcast"
	)


func _test_duplicate_guest_request_blocked() -> void:
	var pair := LoopbackTransportScript.create_pair()
	var host_eng := GameEngine.new()
	var guest_eng := GameEngine.new()
	var host_ctrl := NetworkMatchControllerScript.new(host_eng, pair[0], 1)
	var guest_ctrl := NetworkMatchControllerScript.new(guest_eng, pair[1], 2)

	host_ctrl.host_start_match("slaughter_orc", "rail_dwarf", 1)
	guest_ctrl.poll()
	host_ctrl.send_local_command(MatchCommandScript.make_draw(1, CardData.Category.UNIT))
	guest_ctrl.poll()
	host_ctrl.send_local_command(MatchCommandScript.make_end_turn(1))
	guest_ctrl.poll()
	_check(host_ctrl.authority.get_command_log().size() == 2, "baseline: two host commands accepted")

	guest_ctrl.send_local_command(MatchCommandScript.make_draw(2, CardData.Category.UNIT))
	_check(guest_ctrl.pending_request, "guest is locked while awaiting host approval")
	var duplicate := guest_ctrl.send_local_command(MatchCommandScript.make_draw(2, CardData.Category.UNIT))
	_check(duplicate.is_empty(), "duplicate guest request is ignored while pending")

	host_ctrl.poll()
	_check(host_ctrl.authority.get_command_log().size() == 3, "only one guest draw was accepted")
	guest_ctrl.poll()
	_check(not guest_ctrl.pending_request, "guest unlocked after own command was approved")
	_check(
		MatchCommandScript.compute_state_hash(host_eng) == MatchCommandScript.compute_state_hash(guest_eng),
		"hashes still match after duplicate-block test"
	)

	guest_ctrl.send_local_command(MatchCommandScript.make_end_turn(2))
	host_ctrl.poll()
	guest_ctrl.poll()
	_check(host_ctrl.authority.get_command_log().size() == 4, "guest can send again after unlock")


func _test_fake_hand_card_rejected() -> void:
	var pair := LoopbackTransportScript.create_pair()
	var host_eng := GameEngine.new()
	var guest_eng := GameEngine.new()
	var host_ctrl := NetworkMatchControllerScript.new(host_eng, pair[0], 1)
	var guest_ctrl := NetworkMatchControllerScript.new(guest_eng, pair[1], 2)
	var host_reasons: Array[String] = []
	var guest_reasons: Array[String] = []
	host_ctrl.command_rejected.connect(func(_seq: int, reason: String) -> void: host_reasons.append(reason))
	guest_ctrl.command_rejected.connect(func(_seq: int, reason: String) -> void: guest_reasons.append(reason))

	host_ctrl.host_start_match("slaughter_orc", "rail_dwarf", 1)
	guest_ctrl.poll()
	host_ctrl.send_local_command(MatchCommandScript.make_draw(1, CardData.Category.UNIT))
	guest_ctrl.poll()
	host_ctrl.send_local_command(MatchCommandScript.make_end_turn(1))
	guest_ctrl.poll()
	guest_ctrl.send_local_command(MatchCommandScript.make_draw(2, CardData.Category.UNIT))
	host_ctrl.poll()
	guest_ctrl.poll()

	var before_host := MatchCommandScript.compute_state_hash(host_eng)
	var before_guest := MatchCommandScript.compute_state_hash(guest_eng)
	# 게스트가 손에 없는 카드 ID로 소환을 시도 -> 권위가 거부해야 한다.
	guest_ctrl.send_local_command(MatchCommandScript.make_play(2, 999999, 0, 0))
	host_ctrl.poll()
	guest_ctrl.poll()

	_check(host_reasons.has("card_not_in_hand"), "host authority rejected fake hand card")
	_check(guest_reasons.has("card_not_in_hand"), "guest received rejection notice")
	_check(MatchCommandScript.compute_state_hash(host_eng) == before_host, "authority state unchanged after rejection")
	_check(MatchCommandScript.compute_state_hash(guest_eng) == before_guest, "guest state unchanged after rejection")
	_check(host_ctrl.authority.get_command_log().size() == 3, "only three commands were accepted (draw/end_turn/draw)")


func _test_resync_request_replays_log() -> void:
	var pair := LoopbackTransportScript.create_pair()
	var host_ctrl := NetworkMatchControllerScript.new(GameEngine.new(), pair[0], 1)
	host_ctrl.host_start_match("slaughter_orc", "rail_dwarf", 1)
	host_ctrl.send_local_command(MatchCommandScript.make_draw(1, CardData.Category.UNIT))
	host_ctrl.send_local_command(MatchCommandScript.make_end_turn(1))
	_check(host_ctrl.authority.get_command_log().size() == 2, "two authority commands logged")

	# 기존 브로드캐스트 패킷을 비우고 재동기화 응답만 확인한다.
	pair[1].poll_packets()
	pair[1].send_packet({"msg": "resync_request", "last_seq": 0})
	host_ctrl.poll()
	var replayed: Array[Dictionary] = pair[1].poll_packets()
	_check(replayed.size() == 2, "resync replays both commands")
	if replayed.size() == 2:
		_check(int(replayed[0].get("seq", -1)) == 1, "first replayed seq is 1")
		_check(int(replayed[1].get("seq", -1)) == 2, "second replayed seq is 2")


func _test_replay_export() -> void:
	var pair := LoopbackTransportScript.create_pair()
	var host_ctrl := NetworkMatchControllerScript.new(GameEngine.new(), pair[0], 1)
	host_ctrl.host_start_match("slaughter_orc", "rail_dwarf", 1)
	host_ctrl.send_local_command(MatchCommandScript.make_draw(1, CardData.Category.UNIT))

	var path := "user://card_chess_authority_replay_test.json"
	_check(host_ctrl.authority.export_replay(path), "replay JSON written")
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_check(false, "replay JSON readable")
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	_check(parsed is Dictionary, "replay JSON parses as object")
	if parsed is Dictionary:
		var replay: Dictionary = parsed as Dictionary
		var commands: Array = replay.get("commands", [])
		_check(commands.size() == 1, "replay contains one command")
		if commands.size() == 1:
			var entry: Dictionary = commands[0] as Dictionary
			var cmd: Dictionary = entry.get("cmd", {})
			_check(cmd.has("drawn_card"), "replay records authoritative drawn card")

