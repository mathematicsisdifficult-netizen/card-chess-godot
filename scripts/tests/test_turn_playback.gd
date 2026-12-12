extends SceneTree

# 실제 전투 씬의 배지를 읽는다. 엔진의 최종값만 검사하면 중간값 누락을 잡지 못한다.
var failed := false

func _initialize() -> void:
	create_timer(25.0).timeout.connect(func():
		printerr("[FAIL] Playback did not finish")
		quit(1)
	)
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr("[FAIL] ", message)

func _run() -> void:
	var battle := load("res://scenes/BattleScene.tscn").instantiate() as BattleScene
	root.add_child(battle)
	await process_frame
	await process_frame
	battle._speed_mult = 10.0
	while battle.event_player.is_playing:
		await process_frame
	var eng := battle.engine
	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	eng.phase = GameEngine.Phase.PLAY
	eng.hands[2].clear()
	for pile in eng.decks[2].values():
		pile.clear()
	eng.decks[2][CardData.Category.BUILDING].append(db.create_card_instance("orc_wolf_butcher", 9010, 2))
	var unit: CardData = db.create_card_instance("orc_double_blade", 9011, 1)
	unit.hp = 10
	unit.max_hp = 10
	unit.satiety_hp = 3
	unit.satiety_atk = 3
	unit.meta["thunder_dot_turns"] = 3
	unit.immobile_until_turn = 3
	var meat := CardData.create_meat(9012, 1, unit)
	eng.set_card_at(3, 0, unit)
	eng.set_card_at(3, 1, meat)
	var tok := battle._spawn_token(unit, Vector2i(3, 0))
	var food := battle._spawn_token(meat, Vector2i(3, 1))
	var seen := []
	var observe_turn := func(ev: GameEvent):
		if ev.type in [GameEvent.Type.TURN_START, GameEvent.Type.DRAW_CARD, GameEvent.Type.SUMMON]:
			seen.append([eng.current_player, tok._satiety_lbl.text, food._hp_lbl.text, tok._hp_lbl.text])
	battle.event_player.event_started.connect(observe_turn)
	_check(tok._satiety_lbl.text == "6", "initial satiety")
	battle._execute_end_turn()
	while battle.event_player.is_playing:
		await process_frame
	battle.event_player.event_started.disconnect(observe_turn)
	print("Turn playback [player, satiety, freshness, HP]: ", seen)
	_check(seen.size() >= 3, "AI turn, action and player turn must play")
	for i in seen.size():
		_check(seen[i] == ([1, "4", "1", "6"] if i == seen.size()-1 else [2, "5", "2", "8"]), "incorrect turn state %s" % str(seen[i]))
	_check(eng.turn_number == 3 and tok.card_data == unit, "turn ended once and live card restored")
	_check(tok._status_row.get_child_count() == 2, "thunder and immobile visible")
	for badge in tok._status_row.get_children():
		_check(badge.turns == 1, "one turn remaining for " + badge.kind)

	unit.defense = 2
	battle._sync_all_board_visuals()
	var hits := eng._apply_damage(unit, 3, 3, 0, false)
	hits.append_array(eng._apply_damage(unit, 2, 3, 0, false))
	unit.hp += 1
	hits.append(GameEvent.make(GameEvent.Type.HEAL, {"card": unit, "r": 3, "c": 0, "amount": 1}))
	var frames := []
	var observe_hit := func(ev: GameEvent):
		if ev.type in [GameEvent.Type.DAMAGE, GameEvent.Type.HEAL]:
			frames.append([tok._hp_lbl.text, tok._def_lbl.text])
	battle.event_player.event_started.connect(observe_hit)
	battle.event_player.enqueue(hits)
	while battle.event_player.is_playing:
		await process_frame
	battle.event_player.event_started.disconnect(observe_hit)
	frames.append([tok._hp_lbl.text, tok._def_lbl.text])
	print("Damage and healing [HP, DEF]: ", frames)
	_check(frames == [["6", "2"], ["5", "0"], ["3", "0"], ["4", "0"]], "individual hits and healing")
	# 행동할 수 없는 상대도 한 번만 턴을 종료한다. 마지막 신선도와 상태 만료도 검증한다.
	eng.hands[2].clear()
	eng.phase = GameEngine.Phase.PLAY
	battle._execute_end_turn()
	while battle.event_player.is_playing:
		await process_frame
	_check(eng.turn_number == 5 and eng.current_player == 1, "empty AI turn")
	_check(eng.get_building_at(3, 1) == null and not battle._tokens_by_id.has(meat.id), "expired meat removed")
	_check(tok._satiety_lbl.text == "2" and tok._atk_lbl.text == str(unit.atk), "HP to ATK satiety transition")
	_check(not tok._status_row.visible, "thunder and immobile expire")
	await create_timer(0.55).timeout
	battle.queue_free()
	await process_frame
	quit(1 if failed else 0)
