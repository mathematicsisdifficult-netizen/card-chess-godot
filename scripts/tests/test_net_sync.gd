extends SceneTree

## 1-A 네트워크 동기화 & MatchCommand 검증 테스트
## - Host(P1) <-> Guest(P2) 간 LoopbackTransport JSON 왕복
## - 셔플 덱 순서 / 선공 핸드셰이크 일치
## - 드로우, 소환, 이동, 공격, 턴 종료, 항복 커맨드 동기화 및 상태 해시 검증
## - 잘못된 턴/권한 커맨드 차단 및 Desync 감지 검증

const MatchCommandScript := preload("res://scripts/core/MatchCommand.gd")
const LoopbackTransportScript := preload("res://scripts/net/LoopbackTransport.gd")
const WebSocketTransportScript := preload("res://scripts/net/WebSocketTransport.gd")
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
	_test_handshake_and_full_turn_sync()
	_test_invalid_turn_and_ownership_rejected()
	_test_desync_detection()
	_test_random_first_turn_and_second_player_bonus()
	_test_battle_scene_online_pvp_wiring()
	_test_websocket_transport_sync()
	await _test_guest_perspective_board_flip()
	await _test_disconnect_forfeit_host_and_guest()

	print("Network Sync Test Summary: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _test_handshake_and_full_turn_sync() -> void:
	var pair := LoopbackTransportScript.create_pair()
	var t_host: LoopbackTransportScript = pair[0]
	var t_guest: LoopbackTransportScript = pair[1]

	var host_eng := GameEngine.new()
	var guest_eng := GameEngine.new()

	var host_ctrl := NetworkMatchControllerScript.new(host_eng, t_host, 1)
	var guest_ctrl := NetworkMatchControllerScript.new(guest_eng, t_guest, 2)

	var desyncs: Array[String] = []
	var errors: Array[String] = []
	host_ctrl.desync_detected.connect(func(seq, e, a): desyncs.append("H:%d:%s!=%s" % [seq, e, a]))
	guest_ctrl.desync_detected.connect(func(seq, e, a): desyncs.append("G:%d:%s!=%s" % [seq, e, a]))
	host_ctrl.peer_error.connect(func(r): errors.append("H:" + r))
	guest_ctrl.peer_error.connect(func(r): errors.append("G:" + r))

	host_ctrl.host_start_match("slaughter_orc", "rail_dwarf", 1)
	guest_ctrl.poll()

	_check(guest_ctrl.is_initialized, "Guest initialized after match_init packet")
	_check(
		MatchCommandScript.compute_state_hash(host_eng) == MatchCommandScript.compute_state_hash(guest_eng),
		"Initial state hash matches between host and guest"
	)

	# P1 드로우 (유닛)
	var ev_draw := host_ctrl.send_local_command(MatchCommandScript.make_draw(1, CardData.Category.UNIT))
	_check(not ev_draw.is_empty(), "Host P1 draw succeeded")
	guest_ctrl.poll()
	_check(
		MatchCommandScript.compute_state_hash(host_eng) == MatchCommandScript.compute_state_hash(guest_eng),
		"State hash matches after P1 draw"
	)

	# P1 유닛 소환
	var p1_unit: CardData = null
	for hc in host_eng.hands[1]:
		if (hc as CardData).category == CardData.Category.UNIT:
			p1_unit = hc
			break
	_check(p1_unit != null, "P1 has a unit in hand")
	if p1_unit != null:
		var cells := host_eng.get_valid_play_cells(1, p1_unit)
		_check(not cells.is_empty(), "P1 has valid play cells")
		if not cells.is_empty():
			var c: Vector2i = cells[0]
			var ev_play := host_ctrl.send_local_command(MatchCommandScript.make_play(1, p1_unit.id, c.x, c.y))
			_check(not ev_play.is_empty(), "Host P1 play unit succeeded")
			guest_ctrl.poll()
			_check(
				MatchCommandScript.compute_state_hash(host_eng) == MatchCommandScript.compute_state_hash(guest_eng),
				"State hash matches after P1 play unit"
			)

	# P1 턴 종료 -> P2 턴
	var ev_end1 := host_ctrl.send_local_command(MatchCommandScript.make_end_turn(1))
	_check(not ev_end1.is_empty(), "Host P1 end_turn succeeded")
	guest_ctrl.poll()
	_check(host_eng.current_player == 2 and guest_eng.current_player == 2, "Both engines switched to P2 turn")
	_check(
		MatchCommandScript.compute_state_hash(host_eng) == MatchCommandScript.compute_state_hash(guest_eng),
		"State hash matches after P1 end_turn"
	)

	# P2 드로우 -> 소환 -> 턴 종료 (게스트는 요청만 보내고 호스트 승인 후 적용)
	guest_ctrl.send_local_command(MatchCommandScript.make_draw(2, CardData.Category.UNIT))
	host_ctrl.poll()
	guest_ctrl.poll()
	_check(
		MatchCommandScript.compute_state_hash(host_eng) == MatchCommandScript.compute_state_hash(guest_eng),
		"Guest P2 draw synced after host approval"
	)

	var p2_unit: CardData = null
	for hc in guest_eng.hands[2]:
		if (hc as CardData).category == CardData.Category.UNIT:
			p2_unit = hc
			break
	if p2_unit != null:
		var cells2 := guest_eng.get_valid_play_cells(2, p2_unit)
		if not cells2.is_empty():
			var c2: Vector2i = cells2[0]
			guest_ctrl.send_local_command(MatchCommandScript.make_play(2, p2_unit.id, c2.x, c2.y))
			host_ctrl.poll()
			guest_ctrl.poll()
			_check(
				MatchCommandScript.compute_state_hash(host_eng) == MatchCommandScript.compute_state_hash(guest_eng),
				"Guest P2 play synced after host approval"
			)

	guest_ctrl.send_local_command(MatchCommandScript.make_end_turn(2))
	host_ctrl.poll()
	guest_ctrl.poll()
	_check(
		MatchCommandScript.compute_state_hash(host_eng) == MatchCommandScript.compute_state_hash(guest_eng),
		"State hash matches after P2 end_turn"
	)

	# P1 이동 테스트 (2턴째이므로 이동 가능)
	if p1_unit != null:
		var moves := host_eng.get_valid_moves(p1_unit.id)
		if not moves.is_empty():
			var m: Vector2i = moves[0]
			var ev_mv := host_ctrl.send_local_command(MatchCommandScript.make_move(1, p1_unit.id, m.x, m.y))
			_check(not ev_mv.is_empty(), "Host P1 move succeeded")
			guest_ctrl.poll()
			_check(
				MatchCommandScript.compute_state_hash(host_eng) == MatchCommandScript.compute_state_hash(guest_eng),
				"State hash matches after P1 move"
			)

	# P2 항복 동기화
	guest_ctrl.send_local_command(MatchCommandScript.make_surrender(2))
	host_ctrl.poll()
	guest_ctrl.poll()
	_check(host_eng.is_game_over and host_eng.winner == 1, "Host recorded P1 win on P2 surrender")
	_check(guest_eng.is_game_over and guest_eng.winner == 1, "Guest recorded P1 win on P2 surrender")
	_check(
		MatchCommandScript.compute_state_hash(host_eng) == MatchCommandScript.compute_state_hash(guest_eng),
		"Final state hash matches after surrender"
	)
	_check(desyncs.is_empty(), "Zero desyncs recorded (%s)" % [str(desyncs)])
	_check(errors.is_empty(), "Zero peer errors recorded (%s)" % [str(errors)])


func _test_invalid_turn_and_ownership_rejected() -> void:
	var pair := LoopbackTransportScript.create_pair()
	var host_eng := GameEngine.new()
	var guest_eng := GameEngine.new()
	var host_ctrl := NetworkMatchControllerScript.new(host_eng, pair[0], 1)
	var guest_ctrl := NetworkMatchControllerScript.new(guest_eng, pair[1], 2)

	host_ctrl.host_start_match("treelord_elf", "slaughter_orc", 1)
	guest_ctrl.poll()

	# P1 턴에 게스트(P2)가 드로우 시도 -> 차단
	var bad_ev1 := guest_ctrl.send_local_command(MatchCommandScript.make_draw(2, CardData.Category.UNIT))
	_check(bad_ev1.is_empty(), "Guest cannot draw during Host's turn")

	# P1이 P2 이름으로 커맨드 전송 시도 -> local_player 불일치로 차단
	var bad_ev2 := host_ctrl.send_local_command(MatchCommandScript.make_draw(2, CardData.Category.UNIT))
	_check(bad_ev2.is_empty(), "Host cannot spoof P2 command")


func _test_desync_detection() -> void:
	var pair := LoopbackTransportScript.create_pair()
	var host_eng := GameEngine.new()
	var guest_eng := GameEngine.new()
	var host_ctrl := NetworkMatchControllerScript.new(host_eng, pair[0], 1)
	var guest_ctrl := NetworkMatchControllerScript.new(guest_eng, pair[1], 2)

	var desync_hits := [0]
	guest_ctrl.desync_detected.connect(func(_seq, _e, _a): desync_hits[0] += 1)

	host_ctrl.host_start_match("slaughter_orc", "treelord_elf", 1)
	guest_ctrl.poll()

	# 게스트 상태를 인위적으로 변조해 desync 유발
	guest_eng.turn_number = 99
	host_ctrl.send_local_command(MatchCommandScript.make_draw(1, CardData.Category.UNIT))
	guest_ctrl.poll()
	_check(desync_hits[0] == 1, "Desync signal emitted when state hashes diverge")


func _test_battle_scene_online_pvp_wiring() -> void:
	var sess := load("res://scripts/core/GameSession.gd") as GDScript
	var pair := LoopbackTransportScript.create_pair()
	var t_host: LoopbackTransportScript = pair[0]
	var t_guest: LoopbackTransportScript = pair[1]

	# 호스트: BattleScene (online_pvp)
	sess.match_mode = "online_pvp"
	sess.p1_race = "slaughter_orc"
	sess.p2_race = "treelord_elf"
	sess.online_local_player = 1
	sess.online_transport = t_host

	var bs := (load("res://scenes/BattleScene.tscn") as PackedScene).instantiate() as BattleScene
	root.add_child(bs)
	bs._start_match()

	# 게스트: NetworkMatchController
	var guest_eng := GameEngine.new()
	var guest_ctrl := NetworkMatchControllerScript.new(guest_eng, t_guest, 2)
	guest_ctrl.poll()

	_check(bs._active_human_player() == 1, "BattleScene online_pvp active player is 1 (Host)")
	_check(bs.net_ctrl != null and bs.net_ctrl.is_initialized, "BattleScene net_ctrl initialized as Host")
	_check(guest_ctrl.is_initialized, "Guest controller received match_init from BattleScene")
	_check(
		MatchCommandScript.compute_state_hash(bs.engine) == MatchCommandScript.compute_state_hash(guest_eng),
		"BattleScene Host and Guest initial state hashes match"
	)

	# 무작위 선공 플레이어(1 또는 2)에 맞춰 첫 턴 드로우 후 호스트-게스트 동기화 확인
	if bs.engine.first_player == 1:
		var draw_evs := bs.dispatch_command(MatchCommandScript.make_draw(1, CardData.Category.UNIT))
		_check(not draw_evs.is_empty(), "BattleScene dispatch_command draw succeeded (P1 first)")
		guest_ctrl.poll()
	else:
		var draw_evs := guest_ctrl.send_local_command(MatchCommandScript.make_draw(2, CardData.Category.UNIT))
		_check(draw_evs.is_empty(), "Guest send_local_command is request-only (P2 first)")
		bs.net_ctrl.poll()
		guest_ctrl.poll()
	_check(
		MatchCommandScript.compute_state_hash(bs.engine) == MatchCommandScript.compute_state_hash(guest_eng),
		"BattleScene Host and Guest hashes match after first-turn draw"
	)

	bs.queue_free()
	sess.match_mode = "ai"
	sess.online_local_player = 1
	sess.online_transport = null


func _test_websocket_transport_sync() -> void:
	var ws_host := WebSocketTransportScript.new()
	var ws_guest := WebSocketTransportScript.new()
	var test_port := 19847
	var h_err := ws_host.host(test_port)
	_check(h_err == OK, "WebSocketTransport host listen succeeded on port %d" % test_port)
	if h_err != OK:
		return
	var g_err := ws_guest.connect_to_host("127.0.0.1", test_port)
	_check(g_err == OK, "WebSocketTransport guest connect_to_host succeeded")
	if g_err != OK:
		ws_host.close()
		return

	var host_eng := GameEngine.new()
	var guest_eng := GameEngine.new()
	var host_ctrl := NetworkMatchControllerScript.new(host_eng, ws_host, 1)
	var guest_ctrl := NetworkMatchControllerScript.new(guest_eng, ws_guest, 2)

	# TCP/WebSocket 핸드셰이크 대기 (최대 ~1초)
	for _i in 200:
		ws_host.poll_packets()
		ws_guest.poll_packets()
		if ws_host.is_peer_connected() and ws_guest.is_peer_connected():
			break
		OS.delay_msec(5)

	_check(ws_host.is_peer_connected() and ws_guest.is_peer_connected(), "WebSocketTransport peers connected over localhost")

	host_ctrl.host_start_match("slaughter_orc", "rail_dwarf", 1)
	for _i in 100:
		host_ctrl.poll()
		guest_ctrl.poll()
		if guest_ctrl.is_initialized:
			break
		OS.delay_msec(5)

	_check(guest_ctrl.is_initialized, "Guest initialized via real WebSocketTransport")
	_check(
		MatchCommandScript.compute_state_hash(host_eng) == MatchCommandScript.compute_state_hash(guest_eng),
		"Host and Guest hashes match over WebSocketTransport"
	)

	ws_guest.close()
	ws_host.close()


func _test_guest_perspective_board_flip() -> void:
	var sess := load("res://scripts/core/GameSession.gd") as GDScript
	var pair := LoopbackTransportScript.create_pair()
	var t_host: LoopbackTransportScript = pair[0]
	var t_guest: LoopbackTransportScript = pair[1]

	var host_eng := GameEngine.new()
	var host_ctrl := NetworkMatchControllerScript.new(host_eng, t_host, 1)

	sess.match_mode = "online_pvp"
	sess.p1_race = "slaughter_orc"
	sess.p2_race = "treelord_elf"
	sess.online_local_player = 2
	sess.online_transport = t_guest

	var guest_bs := (load("res://scenes/BattleScene.tscn") as PackedScene).instantiate() as BattleScene
	root.add_child(guest_bs)
	guest_bs._start_match()

	host_ctrl.host_start_match("slaughter_orc", "treelord_elf", 1)
	guest_bs.net_ctrl.poll()
	await process_frame
	await process_frame

	_check(guest_bs._hand_viewer_player == 2, "Guest hand viewer is P2")
	_check(guest_bs._is_board_flipped(), "Guest board perspective is flipped")
	# 논리 (0,0) [P2 뒷줄] -> 화면 (3,3) [하단 우측], 논리 (3,3) [P1 뒷줄] -> 화면 (0,0) [상단 좌측]
	_check(guest_bs.get_tile(0, 0) == guest_bs._tiles[3][3], "Guest get_tile(0,0) maps to bottom-right _tiles[3][3]")
	_check(guest_bs.get_tile(3, 3) == guest_bs._tiles[0][0], "Guest get_tile(3,3) maps to top-left _tiles[0][0]")
	# 화면 하단 타일의 zone_race는 P2(treelord_elf), 상단 타일의 zone_race는 P1(slaughter_orc)
	_check(guest_bs._tiles[3][0].zone_race == "treelord_elf", "Guest bottom row displays P2 own race theme")
	_check(guest_bs._tiles[0][0].zone_race == "slaughter_orc", "Guest top row displays P1 opponent race theme")
	# 점수 HUD도 나(P2) / 상대(P1) 기준 표시
	_check(guest_bs._p1_score_label.text.begins_with("나 "), "Guest score HUD top slot shows local player score")
	_check(guest_bs._p2_score_label.text.begins_with("상대 "), "Guest score HUD bottom slot shows opponent score")

	# 게스트 화면 아래쪽 타일(_tiles[3][3])의 글로벌 좌표로 히트테스트 시 논리 (0,0) 반환 검증
	var bottom_right_pos: Vector2 = guest_bs._tiles[3][3].get_center_global()
	var mapped_cell: Vector2i = guest_bs._input_ctrl._get_tile_under_global_pos(bottom_right_pos)
	_check(mapped_cell == Vector2i(0, 0), "Guest bottom-row hit-test maps to logical P2 back row (0,0)")

	# 게스트(P2) 화면에서 P1 선공 시 턴 라벨이 "상대 턴"으로 표시되는지 검증
	_check(guest_bs._turn_label.text.find("상대 턴") >= 0, "Guest turn label shows opponent turn when P1 is active")

	# 게스트(P2) 시점에서 P2 소유 토큰은 파랑(아군), P1 소유 토큰은 빨강(적군) 테두리인지 검증
	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	var p2_card: CardData = db.create_card_instance("elf_forest_priest", 9901, 2)
	var p1_card: CardData = db.create_card_instance("orc_double_blade", 9902, 1)
	var tok_p2 := guest_bs._spawn_token(p2_card, Vector2i(0, 0))
	var tok_p1 := guest_bs._spawn_token(p1_card, Vector2i(3, 0))
	var sb_p2 := tok_p2._body.get_theme_stylebox("panel") as StyleBoxFlat
	var sb_p1 := tok_p1._body.get_theme_stylebox("panel") as StyleBoxFlat
	_check(tok_p2.viewer_player == 2 and sb_p2.border_color.is_equal_approx(Color(0.42, 0.76, 1.0)), "Guest P2 own token has ally blue border")
	_check(tok_p1.viewer_player == 2 and sb_p1.border_color.is_equal_approx(Color(1.0, 0.44, 0.36)), "Guest P1 enemy token has enemy red border")

	guest_bs.queue_free()
	sess.match_mode = "ai"
	sess.online_local_player = 1
	sess.online_transport = null


func _test_disconnect_forfeit_host_and_guest() -> void:
	var sess := load("res://scripts/core/GameSession.gd") as GDScript

	# 1) 게스트 연결 끊김 -> 호스트 화면 즉시 부전승 처리 및 결과 모달 표시 검증
	var pair1 := LoopbackTransportScript.create_pair()
	var t_host1: LoopbackTransportScript = pair1[0]
	var t_guest1: LoopbackTransportScript = pair1[1]

	sess.match_mode = "online_pvp"
	sess.p1_race = "slaughter_orc"
	sess.p2_race = "treelord_elf"
	sess.online_local_player = 1
	sess.online_transport = t_host1

	var host_bs := (load("res://scenes/BattleScene.tscn") as PackedScene).instantiate() as BattleScene
	host_bs._speed_mult = 50.0
	root.add_child(host_bs)
	host_bs._start_match()
	await process_frame

	t_guest1.close()
	for _i in 100:
		await create_timer(0.05).timeout
		if host_bs._overlays != null and host_bs._overlays._result_modal.visible:
			break

	_check(host_bs.engine.is_game_over and host_bs.engine.winner == 1, "Host wins by forfeit when guest disconnects")
	_check(host_bs._overlays._result_modal.visible, "Host result modal is visible after guest disconnect")
	_check(host_bs._overlays._result_title.text == "승리!", "Host result modal shows victory title")
	_check(host_bs._overlays._result_stats.text.find("연결 끊김") >= 0, "Host result stats mentions disconnect")
	_check(not host_bs._overlays._result_retry_btn.visible and not host_bs._overlays._result_race_btn.visible, "Host result modal hides retry/race buttons on disconnect")
	host_bs.queue_free()
	await process_frame

	# 2) 호스트 연결 끊김 -> 게스트 화면 무한 대기 없이 부전승 결과 모달 표시 검증
	var pair2 := LoopbackTransportScript.create_pair()
	var t_host2: LoopbackTransportScript = pair2[0]
	var t_guest2: LoopbackTransportScript = pair2[1]

	sess.match_mode = "online_pvp"
	sess.online_local_player = 2
	sess.online_transport = t_guest2

	var guest_bs := (load("res://scenes/BattleScene.tscn") as PackedScene).instantiate() as BattleScene
	guest_bs._speed_mult = 50.0
	root.add_child(guest_bs)
	guest_bs._start_match()
	await process_frame

	t_host2.close()
	for _i in 100:
		await create_timer(0.05).timeout
		if guest_bs._overlays != null and guest_bs._overlays._result_modal.visible:
			break

	_check(guest_bs.engine.is_game_over and guest_bs.engine.winner == 2, "Guest wins by forfeit when host disconnects")
	_check(guest_bs._overlays._result_modal.visible, "Guest result modal is visible after host disconnect")
	_check(guest_bs._overlays._result_title.text == "승리!", "Guest result modal shows victory title")
	_check(guest_bs._overlays._result_stats.text.find("연결 끊김") >= 0, "Guest result stats mentions disconnect")
	_check(not guest_bs._overlays._result_retry_btn.visible and not guest_bs._overlays._result_race_btn.visible, "Guest result modal hides retry/race buttons on disconnect")
	guest_bs.queue_free()
	await process_frame

	# 3) 실제 WebSocketTransport에서 상대방 close() 시 NetworkMatchController peer_disconnected 시그널 발생 검증
	var ws_host := WebSocketTransportScript.new()
	var ws_guest := WebSocketTransportScript.new()
	var test_port := 19842
	var h_err := ws_host.host(test_port)
	if h_err == OK:
		var g_err := ws_guest.connect_to_host("127.0.0.1", test_port)
		if g_err == OK:
			for _i in 200:
				ws_host.poll_packets()
				ws_guest.poll_packets()
				if ws_host.is_peer_connected() and ws_guest.is_peer_connected():
					break
				OS.delay_msec(5)
			var h_ctrl := NetworkMatchControllerScript.new(GameEngine.new(), ws_host, 1)
			var disconnected_reasons: Array[String] = []
			h_ctrl.peer_disconnected.connect(func(r: String) -> void: disconnected_reasons.append(r))
			ws_guest.close()
			for _i in 100:
				h_ctrl.poll()
				if not disconnected_reasons.is_empty():
					break
				OS.delay_msec(5)
			_check(not disconnected_reasons.is_empty(), "WebSocketTransport + NetworkMatchController emits peer_disconnected when peer closes")
		ws_guest.close()
		ws_host.close()

	sess.match_mode = "ai"
	sess.online_local_player = 1
	sess.online_transport = null


func _test_random_first_turn_and_second_player_bonus() -> void:
	# 1) 호스트가 인자 없이 host_start_match 호출 시 50:50 무작위로 1 또는 2가 모두 등장하고 게스트와 동기화되는지 검증
	var seen_p1 := false
	var seen_p2 := false
	for _i in 30:
		var pair := LoopbackTransportScript.create_pair()
		var h_eng := GameEngine.new()
		var g_eng := GameEngine.new()
		var h_ctrl := NetworkMatchControllerScript.new(h_eng, pair[0], 1)
		var g_ctrl := NetworkMatchControllerScript.new(g_eng, pair[1], 2)
		h_ctrl.host_start_match("slaughter_orc", "treelord_elf")
		g_ctrl.poll()
		var fp: int = h_ctrl.first_turn_player_id
		_check(fp == 1 or fp == 2, "Random first_turn_player_id is 1 or 2")
		_check(g_ctrl.first_turn_player_id == fp, "Guest first_turn_player_id matches Host (%d)" % fp)
		_check(h_eng.first_player == fp and g_eng.first_player == fp, "Both engines share first_player == %d" % fp)
		_check(h_eng.current_player == fp and g_eng.current_player == fp, "Both engines start turn 1 with current_player == %d" % fp)
		_check(
			MatchCommandScript.compute_state_hash(h_eng) == MatchCommandScript.compute_state_hash(g_eng),
			"State hash matches after random first_turn_player_id (%d)" % fp
		)
		var second_p: int = 2 if fp == 1 else 1
		_check(h_eng.hands[fp].size() == 3 and g_eng.hands[fp].size() == 3, "First player (%d) starts with 3 cards" % fp)
		_check(h_eng.hands[second_p].size() == 3 and g_eng.hands[second_p].size() == 3, "Second player (%d) also starts with 3 cards" % second_p)
		if fp == 1:
			seen_p1 = true
		else:
			seen_p2 = true
		if seen_p1 and seen_p2:
			break
	_check(seen_p1 and seen_p2, "50:50 random draw produced both P1 and P2 first turns")

	# 2) 게스트(P2) 선공 확정 시 P2와 호스트(P1, 후공) 모두 3장이며 첫 턴은 P2가 진행하는지 검증
	var pair2 := LoopbackTransportScript.create_pair()
	var h_eng2 := GameEngine.new()
	var g_eng2 := GameEngine.new()
	var h_ctrl2 := NetworkMatchControllerScript.new(h_eng2, pair2[0], 1)
	var g_ctrl2 := NetworkMatchControllerScript.new(g_eng2, pair2[1], 2)
	h_ctrl2.host_start_match("slaughter_orc", "rail_dwarf", 2)
	g_ctrl2.poll()
	_check(h_eng2.first_player == 2 and g_eng2.first_player == 2, "P2 forced first_turn_player_id synced to both engines")
	_check(h_eng2.hands[1].size() == 3 and g_eng2.hands[1].size() == 3, "Host(P1) as second player starts with 3 cards")
	_check(h_eng2.hands[2].size() == 3 and g_eng2.hands[2].size() == 3, "Guest(P2) as first player starts with 3 cards")
	var p2_draw := g_ctrl2.send_local_command(MatchCommandScript.make_draw(2, CardData.Category.UNIT))
	_check(p2_draw.is_empty(), "Guest P2 draw is request-only (no local events)")
	h_ctrl2.poll()
	g_ctrl2.poll()
	_check(
		MatchCommandScript.compute_state_hash(h_eng2) == MatchCommandScript.compute_state_hash(g_eng2),
		"State hash matches after P2 first-turn draw"
	)
