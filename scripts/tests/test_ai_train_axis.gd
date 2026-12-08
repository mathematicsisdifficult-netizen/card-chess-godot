extends SceneTree

var passed := 0
var failed := 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL [axis mismatch]: " + msg)


func _check_train_events(events: Array[GameEvent], ctx: String) -> void:
	for ev in events:
		if ev.type == GameEvent.Type.MOVE:
			var c: CardData = ev.payload.get("card", null)
			if c != null and c.is_train():
				var fr: int = int(ev.payload.get("from_r", 0))
				var fc: int = int(ev.payload.get("from_c", 0))
				var tr: int = int(ev.payload.get("to_r", 0))
				var tc: int = int(ev.payload.get("to_c", 0))
				var dr: int = absi(tr - fr)
				var dc: int = absi(tc - fc)
				var payload_axis: String = str(ev.payload.get("axis", ""))
				_assert(dr == 0 or dc == 0, "%s: diagonal train move (%d,%d)->(%d,%d) axis mismatch" % [ctx, fr, fc, tr, tc])
				var actual_axis := "horizontal" if dc > dr else "vertical"
				_assert(payload_axis == actual_axis,
					"%s: MOVE axis mismatch payload=%s actual=%s (%d,%d)->(%d,%d)" % [ctx, payload_axis, actual_axis, fr, fc, tr, tc])
		elif ev.type == GameEvent.Type.BUFF and str(ev.payload.get("stat", "")) == "track":
			var c: CardData = ev.payload.get("card", null)
			var payload_axis: String = str(ev.payload.get("axis", ""))
			if c != null:
				_assert(payload_axis != "" and (payload_axis == "horizontal" or payload_axis == "vertical"),
					"%s: track BUFF invalid axis=%s (axis mismatch)" % [ctx, payload_axis])


func _init() -> void:
	_test_valid_moves_by_axis()
	_test_human_nonstop_and_switch()
	_test_ai_train_turns()
	print("AI Train Axis Test Summary: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _test_valid_moves_by_axis() -> void:
	var db := CardDatabase.new()
	var eng := GameEngine.new()
	eng.start_new_game("rail_dwarf", "rail_dwarf")
	eng.phase = GameEngine.Phase.PLAY
	eng.current_player = 1

	var t := db.create_card_instance("dwarf_express_train", 9501, 1)
	eng._grant_basic_actions(t)
	eng.set_card_at(2, 1, t)

	# 1) 가로 태세 -> to_r == from_r, to_c만 바뀜
	t.track_axis = "horizontal"
	var h_moves := eng.get_valid_moves(t.id)
	_assert(not h_moves.is_empty(), "horizontal train has valid moves (axis mismatch)")
	for m in h_moves:
		_assert(m.x == 2 and m.y != 1, "horizontal move changed row: %s (axis mismatch)" % str(m))

	# 2) 세로 태세 -> to_c == from_c, to_r만 바뀜
	t.track_axis = "vertical"
	var v_moves := eng.get_valid_moves(t.id)
	_assert(not v_moves.is_empty(), "vertical train has valid moves (axis mismatch)")
	for m in v_moves:
		_assert(m.y == 1 and m.x != 2, "vertical move changed col: %s (axis mismatch)" % str(m))


func _test_human_nonstop_and_switch() -> void:
	var db := CardDatabase.new()
	var eng := GameEngine.new()
	eng.start_new_game("rail_dwarf", "slaughter_orc")
	eng.phase = GameEngine.Phase.PLAY
	eng.current_player = 1

	var t := db.create_card_instance("dwarf_express_train", 9502, 1)
	eng._grant_basic_actions(t)
	eng.set_card_at(3, 0, t)

	# 4) switch_track BUFF axis == card.track_axis
	var sw_evs := eng.execute_active(t.id, "switch_track", Vector2i(3, 0))
	_check_train_events(sw_evs, "human_switch_track")
	var sw_ok := false
	for ev in sw_evs:
		if ev.type == GameEvent.Type.BUFF and str(ev.payload.get("stat", "")) == "track":
			sw_ok = str(ev.payload.get("axis", "")) == t.track_axis
	_assert(sw_ok, "switch_track BUFF axis != card.track_axis (axis mismatch)")

	# 3) nonstop_ram MOVE axis == actual delta
	var ram_targets := eng.get_active_targets(t.id, "nonstop_ram", 1)
	_assert(not ram_targets.is_empty(), "nonstop_ram has targets (axis mismatch)")
	if not ram_targets.is_empty():
		var ram_evs := eng.execute_active(t.id, "nonstop_ram", ram_targets[0])
		_check_train_events(ram_evs, "human_nonstop_ram")


func _test_ai_train_turns() -> void:
	var db := CardDatabase.new()
	var ai := load("res://scripts/core/AIPlayer.gd") as GDScript
	for diff in ["easy", "normal", "hard"]:
		var eng := GameEngine.new()
		eng.start_new_game("slaughter_orc", "rail_dwarf")
		eng.phase = GameEngine.Phase.PLAY
		eng.current_player = 2

		var ai_train := db.create_card_instance("dwarf_express_train", 9601, 2)
		ai_train.track_axis = "horizontal"
		eng._grant_basic_actions(ai_train)
		eng.set_card_at(1, 0, ai_train)

		var ai_train2 := db.create_card_instance("dwarf_armored_train", 9602, 2)
		ai_train2.track_axis = "vertical"
		eng._grant_basic_actions(ai_train2)
		eng.set_card_at(0, 3, ai_train2)

		var p1_unit := db.create_card_instance("orc_double_blade", 9603, 1)
		eng.set_card_at(1, 2, p1_unit)
		var p1_unit2 := db.create_card_instance("orc_double_blade", 9604, 1)
		eng.set_card_at(3, 3, p1_unit2)

		var evs: Array[GameEvent] = ai.run_turn(eng, 2, diff)
		_check_train_events(evs, "ai_" + diff)
		# AI 턴 종료 후 보드 위 모든 열차의 track_axis가 유효한지 확인
		for tr in GameEngine.ROWS:
			for tc in GameEngine.COLS:
				var u := eng.get_unit_at(tr, tc)
				if u != null and u.is_train():
					_assert(u.track_axis == "horizontal" or u.track_axis == "vertical",
						"ai_%s: invalid track_axis=%s (axis mismatch)" % [diff, u.track_axis])
