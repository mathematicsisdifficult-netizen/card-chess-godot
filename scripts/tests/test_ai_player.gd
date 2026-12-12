extends SceneTree

## AIPlayer 범용 평가 AI 및 clone_state 격리 검증 테스트

var passed := 0
var failed := 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] ", msg)


func _initialize() -> void:
	_test_clone_state_isolation()
	_test_ai_takes_immediate_win()
	_test_ai_difficulties_and_full_match()
	_test_ai_values_meat_capture_cell_over_dismantle_buff()
	_test_first_player_selection_and_turn_order()

	print("AIPlayer Test Summary: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _test_clone_state_isolation() -> void:
	var eng := GameEngine.new()
	eng.start_new_game("slaughter_orc", "treelord_elf")
	eng.draw_card(1, CardData.Category.UNIT)

	var clone := eng.clone_state()
	var orig_hand_size: int = eng.hands[1].size()
	var orig_turn: int = eng.turn_number

	# 클론에서 배치 및 턴 종료 수행
	var card: CardData = clone.hands[1][0]
	var cells := clone.get_valid_play_cells(1, card)
	clone.play_card(1, card.id, cells[0].x, cells[0].y)
	clone.end_turn()

	_assert(eng.hands[1].size() == orig_hand_size, "clone_state mutation does not affect original hand")
	_assert(eng.turn_number == orig_turn, "clone_state end_turn does not affect original turn_number")
	_assert(eng.is_cell_empty(cells[0].x, cells[0].y), "clone_state placement does not affect original board")


func _test_ai_takes_immediate_win() -> void:
	var eng := GameEngine.new()
	eng.start_new_game("slaughter_orc", "treelord_elf")
	eng.phase = GameEngine.Phase.PLAY
	eng.current_player = 2

	# P2가 이미 8칸 점령한 상태 세팅
	var placed := 0
	for r in [0, 1]:
		for c in GameEngine.COLS:
			var u := CardData._make_template("점령유닛", CardData.Category.UNIT, "treelord_elf", 2, 2, 0, "warrior", "", "")
			u.id = 500 + placed
			u.owner = 2
			eng.set_card_at(r, c, u)
			placed += 1

	# P2 핸드에 빈 칸(2,0)에 나무 소환할 수 있는 녹지화 대신, 0행에 빈칸을 하나 비우고 배치로 9칸 달성
	eng.clear_slot(0, 0, eng.get_unit_at(0, 0))
	# 이제 P2는 7칸. (2,0)에 유닛 1개 더 배치해 8칸으로 만들고, 핸드 유닛을 (0,0)에 배치하면 9칸 즉시 승리!
	var u8 := CardData._make_template("전선유닛", CardData.Category.UNIT, "treelord_elf", 2, 2, 0, "warrior", "", "")
	u8.id = 520
	u8.owner = 2
	eng.set_card_at(2, 0, u8)

	var win_card := CardData._make_template("승리유닛", CardData.Category.UNIT, "treelord_elf", 2, 2, 0, "warrior", "", "")
	win_card.id = 521
	win_card.owner = 2
	eng.hands[2] = [win_card]

	var ai := load("res://scripts/core/AIPlayer.gd") as GDScript
	ai.run_turn(eng, 2, "normal")
	_assert(eng.is_game_over and eng.winner == 2, "Normal AI immediately plays winning 9th capture")


func _test_ai_difficulties_and_full_match() -> void:
	var ai := load("res://scripts/core/AIPlayer.gd") as GDScript
	var matchups := [
		["slaughter_orc", "treelord_elf", "easy", "normal"],
		["rail_dwarf", "slaughter_orc", "normal", "hard"],
		["treelord_elf", "rail_dwarf", "hard", "hard"],
	]
	for m in matchups:
		var eng := GameEngine.new()
		eng.start_new_game(m[0], m[1])
		var safety_turns := 0
		while not eng.is_game_over and safety_turns < 80:
			var p := eng.current_player
			var diff: String = m[2] if p == 1 else m[3]
			var evs: Array[GameEvent] = ai.run_turn(eng, p, diff)
			_assert(not evs.is_empty(), "AI emits events on turn %d (%s vs %s)" % [safety_turns + 1, m[0], m[1]])
			safety_turns += 1
		_assert(eng.is_game_over, "AI vs AI (%s vs %s) finishes cleanly within 80 turns (ended at %d)" % [m[0], m[1], safety_turns])


func _test_ai_values_meat_capture_cell_over_dismantle_buff() -> void:
	# 포획 칸 점수에 포함되는 고기는, 현재 보드 평가상 해체 버프보다 보존 가치가 높은지 검증
	var eng := GameEngine.new()
	eng.start_new_game("slaughter_orc", "treelord_elf")
	eng.phase = GameEngine.Phase.PLAY
	eng.current_player = 1
	eng.hands[1].clear()

	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	var fighter: CardData = db.create_card_instance("orc_double_blade", 700, 1)
	eng.set_card_at(3, 1, fighter)
	var butcher: CardData = db.create_card_instance("orc_wolf_butcher", 701, 1)
	eng.set_card_at(3, 0, butcher)
	var meat := CardData.create_meat(702, 1, fighter)
	eng.set_card_at(2, 1, meat)

	var ai := load("res://scripts/core/AIPlayer.gd") as GDScript
	ai.run_turn(eng, 1, "hard")
	var buffed: CardData = eng.get_unit_at(3, 1)
	_assert(buffed != null and buffed.atk == 3, "Hard AI preserves ally stats when dismantling would lose a capture cell")
	_assert(eng.get_building_at(2, 1) == meat, "Hard AI preserves the meat capture cell over the dismantle buff")


func _test_first_player_selection_and_turn_order() -> void:
	var sess := load("res://scripts/core/GameSession.gd") as GDScript
	var orig_mode: String = sess.match_mode
	var orig_first: String = sess.ai_first_player
	sess.match_mode = "ai"
	_assert(sess.resolve_first_player("player") == 1, "GameSession.resolve_first_player('player') returns 1")
	_assert(sess.resolve_first_player("ai") == 2, "GameSession.resolve_first_player('ai') returns 2")
	var rand_pick: int = sess.resolve_first_player("random")
	_assert(rand_pick == 1 or rand_pick == 2, "GameSession.resolve_first_player('random') returns 1 or 2")
	sess.match_mode = "local_2p"
	_assert(sess.resolve_first_player("ai") == 1, "GameSession.resolve_first_player always returns 1 in local_2p")
	sess.match_mode = orig_mode
	sess.ai_first_player = orig_first

	var eng := GameEngine.new()
	var start_evs := eng.start_new_game("slaughter_orc", "treelord_elf", 2)
	_assert(eng.first_player == 2, "Engine records first_player == 2 when AI goes first")
	_assert(eng.current_player == 2, "Engine starts turn 1 with current_player == 2")
	_assert(eng.turn_number == 1, "Engine starts at turn_number == 1")
	_assert(int(start_evs[0].payload.get("first_player", 0)) == 2, "GAME_START event includes first_player == 2")

	var cloned := eng.clone_state()
	_assert(cloned.first_player == 2 and cloned.current_player == 2, "clone_state preserves first_player and current_player")

	var ai := load("res://scripts/core/AIPlayer.gd") as GDScript
	var ai_evs: Array[GameEvent] = ai.run_turn(eng, 2, "normal")
	_assert(not ai_evs.is_empty(), "AI executes opening turn 1 cleanly")
	_assert(eng.turn_number == 2 and eng.current_player == 1, "After AI turn 1, turn 2 belongs to player 1")
	eng.draw_card(1, CardData.Category.UNIT)
	eng.end_turn()
	_assert(eng.turn_number == 3 and eng.current_player == 2, "After P1 turn 2, turn 3 alternates back to player 2")
