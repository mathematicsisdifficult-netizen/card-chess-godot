class_name TutorialGuide
extends RefCounted

## 기본 튜토리얼(category == 0) 전용 순수 판정/예시 데이터 헬퍼.
## 타이머·노드 없이 동작하며 헤드리스 테스트에서 직접 호출할 수 있다.


static func is_guided_stage(stage_idx: int) -> bool:
	var st := TutorialStages.get_stage(stage_idx)
	var cat := int(st.get("category", -1))
	return cat >= 0 and cat <= 3


static func get_solution(stage_idx: int, step_idx: int) -> Array[Dictionary]:
	var step := TutorialStages.get_step(stage_idx, step_idx)
	var raw: Array = step.get("solution", [])
	var res: Array[Dictionary] = []
	for item in raw:
		if item is Dictionary:
			res.append(item)
	return res


static func get_demo_cues(stage_idx: int, step_idx: int, from_cursor: int = 0) -> Array[Dictionary]:
	var step := TutorialStages.get_step(stage_idx, step_idx)
	var raw: Array = step.get("demo", [])
	var res: Array[Dictionary] = []
	for item in raw:
		if item is Dictionary and int(item.get("cursor", 0)) >= from_cursor:
			res.append(item)
	return res


static func get_demo_cues_for_cursor(stage_idx: int, step_idx: int, cursor: int) -> Array[Dictionary]:
	var step := TutorialStages.get_step(stage_idx, step_idx)
	var raw: Array = step.get("demo", [])
	var res: Array[Dictionary] = []
	for item in raw:
		if item is Dictionary and int(item.get("cursor", 0)) == cursor:
			res.append(item)
	return res


static func actions_up_to(stage_idx: int, step_idx: int, cursor: int) -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	var total_steps := TutorialStages.get_step_count(stage_idx)
	var clamped_step := clampi(step_idx, 0, total_steps - 1)
	for s in range(clamped_step):
		for act in get_solution(stage_idx, s):
			res.append(act)
	var cur_sol := get_solution(stage_idx, clamped_step)
	var limit := clampi(cursor, 0, cur_sol.size())
	for c_i in range(limit):
		res.append(cur_sol[c_i])
	return res


static func remaining_actions(stage_idx: int, step_idx: int, cursor: int) -> Array[Dictionary]:
	var cur_sol := get_solution(stage_idx, step_idx)
	var res: Array[Dictionary] = []
	var start := maxi(0, cursor)
	for c_i in range(start, cur_sol.size()):
		res.append(cur_sol[c_i])
	return res


static func build_demo_engine(stage_idx: int, step_idx: int, cursor: int) -> GameEngine:
	var eng := GameEngine.new()
	TutorialStages.setup_stage(eng, stage_idx)
	for act in actions_up_to(stage_idx, step_idx, cursor):
		apply_action(eng, act)
	return eng


static func find_hand_card(engine: GameEngine, card_id: String, hand_index: int = -1) -> CardData:
	if engine == null:
		return null
	var hand: Array = engine.hands.get(1, [])
	if hand_index >= 0 and hand_index < hand.size():
		var indexed := hand[hand_index] as CardData
		if indexed != null and indexed.card_id == card_id:
			return indexed
	for item in hand:
		var c := item as CardData
		if c != null and c.card_id == card_id:
			return c
	return null


static func card_matches_selector(card: CardData, spec: Dictionary) -> bool:
	if card == null:
		return false
	var cid := str(spec.get("card_id", ""))
	if cid != "":
		return card.card_id == cid
	var cname := str(spec.get("card_name", ""))
	if cname != "":
		return card.name == cname
	var meta_kind := str(spec.get("kind", ""))
	match meta_kind:
		"is_tree":
			return card.is_tree()
		"is_debris":
			return card.is_debris()
		"is_meat":
			return card.is_meat()
	return false


static func find_board_card(engine: GameEngine, spec_or_id: Variant, from_pos: Vector2i) -> Dictionary:
	if engine == null or from_pos.x < 0 or from_pos.y < 0:
		return {}
	var spec: Dictionary = spec_or_id if spec_or_id is Dictionary else {"card_id": str(spec_or_id)}
	for card in engine.get_cards_at(from_pos.x, from_pos.y):
		if card.owner == 1 and card_matches_selector(card, spec):
			return {"card": card, "r": from_pos.x, "c": from_pos.y}
	return {}


static func apply_action(engine: GameEngine, action: Dictionary) -> Array[GameEvent]:
	var empty_evs: Array[GameEvent] = []
	if engine == null:
		return empty_evs
	var kind := str(action.get("kind", ""))
	match kind:
		"draw":
			return engine.draw_card(1, category_from_string(str(action.get("category", "unit"))))
		"play":
			var cid := str(action.get("card_id", ""))
			var h_idx := int(action.get("hand_index", -1))
			var card := find_hand_card(engine, cid, h_idx)
			if card == null:
				return empty_evs
			var to_pos := _to_vec2i(action.get("to", Vector2i(-1, -1)))
			if action.has("second"):
				var sec := _to_vec2i(action.get("second", Vector2i(-1, -1)))
				return engine.play_card(1, card.id, to_pos.x, to_pos.y, sec.x, sec.y)
			return engine.play_card(1, card.id, to_pos.x, to_pos.y)
		"move":
			var found := find_board_card(engine, action, _to_vec2i(action.get("from", Vector2i(-1, -1))))
			if found.is_empty():
				return empty_evs
			var card: CardData = found["card"]
			var to_pos := _to_vec2i(action.get("to", Vector2i(-1, -1)))
			return engine.move_piece(card.id, to_pos.x, to_pos.y)
		"attack":
			var found := find_board_card(engine, action, _to_vec2i(action.get("from", Vector2i(-1, -1))))
			if found.is_empty():
				return empty_evs
			var card: CardData = found["card"]
			var to_pos := _to_vec2i(action.get("to", Vector2i(-1, -1)))
			return engine.attack_piece(card.id, to_pos.x, to_pos.y)
		"active":
			var found := find_board_card(engine, action, _to_vec2i(action.get("from", Vector2i(-1, -1))))
			if found.is_empty():
				return empty_evs
			var card: CardData = found["card"]
			var aid := str(action.get("active_id", ""))
			var t1 := _to_vec2i(action.get("t1", Vector2i(-1, -1)))
			var t2 := _to_vec2i(action.get("t2", Vector2i(-1, -1)))
			var extra := int(action.get("extra_card_id", -1))
			return engine.execute_active(card.id, aid, t1, t2, extra)
		"end_turn_intent":
			return empty_evs
		"end_turn", "confirm_reckoning":
			var evs := engine.end_turn()
			if not engine.is_game_over and engine.current_player == 2:
				evs.append_array(engine.end_turn())
			return evs
		_:
			return empty_evs


static func category_from_string(s: String) -> CardData.Category:
	match s.to_lower():
		"building":
			return CardData.Category.BUILDING
		"magic":
			return CardData.Category.MAGIC
		_:
			return CardData.Category.UNIT


static func action_matches(engine: GameEngine, stage_idx: int, step_idx: int, cursor: int, action: Dictionary) -> bool:
	var sol := get_solution(stage_idx, step_idx)
	if cursor < 0 or cursor >= sol.size():
		return false
	var exp: Dictionary = sol[cursor]
	var kind := str(action.get("kind", ""))
	if kind != str(exp.get("kind", "")):
		return false
	# The introductory placement teaches the legal row, not one arbitrary column.
	if stage_idx == 0 and step_idx == 0 and kind == "play":
		var to_pos := _to_vec2i(action.get("to", Vector2i(-1, -1)))
		return str(action.get("card_id", "")) == "orc_double_blade" and to_pos.x == 3

	match kind:
		"draw":
			return category_from_string(str(action.get("category", ""))) == category_from_string(str(exp.get("category", "")))

		"play":
			var cid := str(exp.get("card_id", ""))
			if str(action.get("card_id", "")) != cid:
				return false
			if exp.has("hand_index") and action.has("hand_index"):
				if int(action["hand_index"]) != int(exp["hand_index"]):
					return false
			if _to_vec2i(action.get("to", Vector2i(-1, -1))) != _to_vec2i(exp.get("to", Vector2i(-1, -1))):
				return false
			if exp.has("second"):
				if _to_vec2i(action.get("second", Vector2i(-1, -1))) != _to_vec2i(exp["second"]):
					return false
			return true

		"move", "attack":
			var exp_cid := str(exp.get("card_id", ""))
			var exp_cname := str(exp.get("card_name", ""))
			if exp_cid != "" and str(action.get("card_id", "")) != exp_cid:
				return false
			if exp_cid == "" and exp_cname != "" and str(action.get("card_name", "")) != exp_cname:
				return false
			var exp_from := _to_vec2i(exp.get("from", Vector2i(-1, -1)))
			if _to_vec2i(action.get("from", Vector2i(-1, -1))) != exp_from:
				return false
			if not _has_own_unit_or_card_at(engine, 1, exp, exp_from):
				return false
			return _to_vec2i(action.get("to", Vector2i(-1, -1))) == _to_vec2i(exp.get("to", Vector2i(-1, -1)))

		"active":
			var exp_aid := str(exp.get("active_id", ""))
			if str(action.get("active_id", "")) != exp_aid:
				return false
			var exp_from := _to_vec2i(exp.get("from", Vector2i(-1, -1)))
			if _to_vec2i(action.get("from", Vector2i(-1, -1))) != exp_from:
				return false
			if not _has_own_unit_or_card_at(engine, 1, exp, exp_from):
				return false
			if exp_aid == "unboard":
				if not engine.is_cell_coexisting(exp_from.x, exp_from.y):
					return false
			else:
				var exp_cid := str(exp.get("card_id", ""))
				var exp_cname := str(exp.get("card_name", ""))
				if exp_cid != "" and str(action.get("card_id", "")) != exp_cid:
					return false
				if exp_cid == "" and exp_cname != "" and str(action.get("card_name", "")) != exp_cname:
					return false
			if exp.has("t1_any"):
				if not _vec2i_in_list(_to_vec2i(action.get("t1", Vector2i(-1, -1))), exp["t1_any"]):
					return false
			elif exp.has("t1"):
				if _to_vec2i(action.get("t1", Vector2i(-1, -1))) != _to_vec2i(exp["t1"]):
					return false
			if exp.has("t2_any"):
				if not _vec2i_in_list(_to_vec2i(action.get("t2", Vector2i(-1, -1))), exp["t2_any"]):
					return false
			elif exp.has("t2"):
				if _to_vec2i(action.get("t2", Vector2i(-1, -1))) != _to_vec2i(exp["t2"]):
					return false
			if exp.has("extra_card_id"):
				if int(action.get("extra_card_id", -1)) != int(exp["extra_card_id"]):
					return false
			return true

		"end_turn", "end_turn_intent", "confirm_reckoning":
			return true

		_:
			return false


static func wrong_message(stage_idx: int, step_idx: int, cursor: int, action: Dictionary = {}, rule_message: String = "") -> String:
	if rule_message.strip_edges() != "":
		return rule_message
	var sol := get_solution(stage_idx, step_idx)
	if cursor < 0 or cursor >= sol.size():
		return "예시를 다시 보여드릴게요. 순서대로 따라 해보세요."
	var exp: Dictionary = sol[cursor]
	var attempted_kind := str(action.get("kind", ""))
	if attempted_kind == "play":
		var to_pos := _to_vec2i(action.get("to", Vector2i(-1, -1)))
		var expected_pos := _to_vec2i(exp.get("to", Vector2i(-1, -1)))
		if expected_pos.x == GameEngine.ROWS - 1 and to_pos.x != expected_pos.x:
			return "유닛과 건물은 내 진영 맨 아래 줄에만 놓을 수 있어요."
	if attempted_kind == "active" and str(action.get("reason", "")).contains("행동력"):
		return "행동력이 부족합니다. 먼저 필요한 행동력을 확보하세요."
	match str(exp.get("kind", "")):
		"draw":
			return "먼저 우측 '유닛' 더미에서 카드를 1장 뽑아야 합니다."
		"play":
			return "정답은 강조된 초록색 칸에 카드를 놓는 것입니다. 예시를 다시 보여드릴게요."
		"move":
			return "정답은 초록색으로 표시된 칸으로 이동하는 것입니다. 예시를 다시 보여드릴게요."
		"attack":
			return "정답은 빨간색으로 표시된 적을 공격하는 것입니다. 예시를 다시 보여드릴게요."
		"active":
			var aid := str(exp.get("active_id", ""))
			if aid == "unboard":
				return "사원을 누른 뒤 '수용 해제' 버튼을 누르고 강조된 빈 칸을 선택하세요."
			if aid == "promote":
				return "맨 위 줄의 전사를 누른 뒤 '영웅 프로모션' 버튼을 누르세요."
			return "강조된 카드의 액티브 버튼을 눌러 진행하세요."
		"end_turn":
			return "우측 '턴 종료' 버튼을 눌러 턴을 종료하세요."
		"end_turn_intent":
			return "아직 다른 행동을 할 수 없습니다. 우측 '턴 종료' 버튼을 누르세요."
		"confirm_reckoning":
			return "확인창에서 '확인 (강제 계가 신청)' 버튼을 눌러야 합니다."
		_:
			return "정답과 다른 행동입니다. 예시를 다시 보여드릴게요."


static func is_route_complete(stage_idx: int, step_idx: int, cursor: int, engine: GameEngine) -> bool:
	var sol := get_solution(stage_idx, step_idx)
	return cursor >= sol.size() and TutorialStages.check_step_completed(engine, stage_idx, step_idx)


static func _vec2i_in_list(target: Vector2i, list: Variant) -> bool:
	if not (list is Array):
		return false
	for item in list:
		if _to_vec2i(item) == target:
			return true
	return false


static func _to_vec2i(v: Variant) -> Vector2i:
	if v is Vector2i:
		return v
	if v is Array and v.size() >= 2:
		return Vector2i(int(v[0]), int(v[1]))
	return Vector2i(-1, -1)


static func _has_own_unit_or_card_at(engine: GameEngine, player: int, spec: Dictionary, pos: Vector2i) -> bool:
	if engine == null or pos.x < 0 or pos.y < 0:
		return false
	for card in engine.get_cards_at(pos.x, pos.y):
		if card.owner == player and card_matches_selector(card, spec):
			return true
	return false
