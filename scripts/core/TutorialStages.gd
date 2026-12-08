class_name TutorialStages
extends RefCounted

## 온보딩 튜토리얼 & 전술 퍼즐 4스테이지 정의
## - 각 스테이지는 실제 GameEngine 규칙을 그대로 사용하며, 드로우 RNG 없이 즉시 PLAY 페이즈로 시작한다.
## - BattleScene에서 매 액션 완료 시 check_objective(engine, stage_idx)를 호출해 클리어 여부를 판정한다.

const STAGES: Array[Dictionary] = [
	{
		"id": "tut_1_capture",
		"title": "1. 9칸 점령의 기초",
		"subtitle": "배치와 승리 조건",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "손패의 카드를 자기 1행(맨 아래 줄) 빈 칸에 배치하여 아군 점령 9칸 승리를 달성하세요.",
		"hint": "하단 손패의 '쌍날 전사'를 맨 아래 줄의 초록색 빈 칸으로 드래그하세요!",
	},
	{
		"id": "tut_2_slaughter",
		"title": "2. 전투와 도살",
		"subtitle": "도살자 오크 핵심 기믹",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "쌍날 전사로 적 숲의 사제를 전투 처치하여 '도살(고기 소환)'을 발동하세요.",
		"hint": "필드의 '쌍날 전사(3/3)'를 바로 앞칸의 적 '숲의 사제(0/3)'에게 드래그해 공격하세요.",
	},
	{
		"id": "tut_3_train_demolition",
		"title": "3. 열차 이동과 건물 철거",
		"subtitle": "철거광 드워프 핵심 기믹",
		"p1_race": "rail_dwarf",
		"p2_race": "slaughter_orc",
		"goal": "철거 열차를 세로 노선으로 전진시켜 앞칸의 적 건물(늑대 푸줏간)을 파괴하고 잔해를 생성하세요.",
		"hint": "1) '철거 열차(속력 1, 철거+3)'를 세로 노선으로 1칸 앞으로 이동하세요.\n2) 앞칸의 적 '늑대 푸줏간(0/3)'을 공격해 파괴하면 그 자리에 '잔해(0/1)'가 소환됩니다!",
	},
	{
		"id": "tut_4_tree_growth",
		"title": "4. 숲의 성장과 마법",
		"subtitle": "트리로드 엘프 핵심 기믹",
		"p1_race": "treelord_elf",
		"p2_race": "slaughter_orc",
		"goal": "아군이 있고 적이 없는 행(3행)에 녹지화 마법을 시전하여 빈 칸 전체에 아군 '나무(씨앗)'를 소환하세요.",
		"hint": "하단 손패의 '녹지화' 마법을 아군 숲의 사제가 있는 3행의 초록색 빈 칸으로 드래그해 시전하세요.",
	},
]


static func get_stage_count() -> int:
	return STAGES.size()


static func get_stage(idx: int) -> Dictionary:
	if idx < 0 or idx >= STAGES.size():
		return STAGES[0]
	return STAGES[idx]


static func setup_stage(engine: GameEngine, stage_idx: int) -> Array[GameEvent]:
	var st := get_stage(stage_idx)
	var p1_race: String = str(st["p1_race"])
	var p2_race: String = str(st["p2_race"])
	var db := load("res://scripts/core/CardDatabase.gd") as GDScript

	# 빈 엔진 상태로 초기화 (덱/손패/보드 리셋)
	engine.start_new_game(p1_race, p2_race)
	for r in GameEngine.ROWS:
		for c in GameEngine.COLS:
			engine.grid[r][c]["unit"] = null
			engine.grid[r][c]["building"] = null
	engine.hands[1].clear()
	engine.hands[2].clear()
	engine.graveyard[1].clear()
	engine.graveyard[2].clear()
	engine.phase = GameEngine.Phase.PLAY
	engine.current_player = 1
	engine.turn_number = 1
	engine.winner = 0
	engine.is_game_over = false
	engine.slaughter_used_this_turn = {1: false, 2: false}

	var events: Array[GameEvent] = []
	events.append(GameEvent.make(GameEvent.Type.GAME_START, {"p1_race": p1_race, "p2_race": p2_race}))

	match stage_idx:
		0:
			# Stage 1: 8칸 이미 점령 + 손패에 쌍날 전사 1장 → 1행 배치로 9칸 승리
			for r in [1, 2]:
				for c in range(4):
					var u: CardData = _alloc_card(engine, db, "orc_wolf_hunter", 1)
					_place_direct(engine, u, r, c)
					events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 1, "card": u, "r": r, "c": c}))
			var e1: CardData = _alloc_card(engine, db, "elf_forest_priest", 2)
			_place_direct(engine, e1, 0, 1)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 2, "card": e1, "r": 0, "c": 1}))

			var hand_c: CardData = _alloc_card(engine, db, "orc_double_blade", 1)
			engine.hands[1].append(hand_c)
			events.append(GameEvent.make(GameEvent.Type.DRAW_CARD, {"player": 1, "card": hand_c, "initial": true}))

		1:
			# Stage 2: 쌍날 전사(2,1) vs 숲의 사제(1,1) → 전투 처치로 도살 발동
			var attacker: CardData = _alloc_card(engine, db, "orc_double_blade", 1)
			_place_direct(engine, attacker, 2, 1)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 1, "card": attacker, "r": 2, "c": 1}))

			var target: CardData = _alloc_card(engine, db, "elf_forest_priest", 2)
			_place_direct(engine, target, 1, 1)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 2, "card": target, "r": 1, "c": 1}))

		2:
			# Stage 3: 철거 열차(3,1) → (2,1) 이동 → 적 늑대 푸줏간(1,1) 철거 파괴 → 잔해 소환
			var train: CardData = _alloc_card(engine, db, "dwarf_demolition_train", 1)
			_place_direct(engine, train, 3, 1)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 1, "card": train, "r": 3, "c": 1}))

			var enemy: CardData = _alloc_card(engine, db, "orc_wolf_butcher", 2)
			_place_direct(engine, enemy, 1, 1)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 2, "card": enemy, "r": 1, "c": 1}))

		3:
			# Stage 4: 아군이 있고 적이 없는 2행에 녹지화 시전 → 빈 3칸에 씨앗 나무 소환
			var ally_priest: CardData = _alloc_card(engine, db, "elf_forest_priest", 1)
			_place_direct(engine, ally_priest, 2, 0)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 1, "card": ally_priest, "r": 2, "c": 0}))

			var enemy2: CardData = _alloc_card(engine, db, "orc_double_blade", 2)
			_place_direct(engine, enemy2, 0, 1)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 2, "card": enemy2, "r": 0, "c": 1}))

			var spell: CardData = _alloc_card(engine, db, "elf_greening", 1)
			engine.hands[1].append(spell)
			events.append(GameEvent.make(GameEvent.Type.DRAW_CARD, {"player": 1, "card": spell, "initial": true}))

	events.append(GameEvent.make(GameEvent.Type.TURN_START, {"player": 1, "turn": 1}))
	events.append(GameEvent.make(GameEvent.Type.PHASE_CHANGE, {"player": 1, "phase": GameEngine.Phase.PLAY}))
	events.append(engine._make_capture_event())
	return events


static func check_objective(engine: GameEngine, stage_idx: int) -> bool:
	match stage_idx:
		0:
			var scores: Dictionary = engine.get_capture_scores()
			return (engine.is_game_over and engine.winner == 1) or int(scores.get(1, 0)) >= GameEngine.WIN_CAPTURE_COUNT
		1:
			# 도살 발동 및 (1,1)에 고기 건물 소환
			var b: CardData = engine.get_building_at(1, 1)
			return bool(engine.slaughter_used_this_turn.get(1, false)) and b != null and b.is_meat()
		2:
			# 적 건물이 파괴되고 (1,1)에 아군 잔해가 소환됨
			var deb: CardData = engine.get_building_at(1, 1)
			return deb != null and deb.owner == 1 and deb.is_debris()
		3:
			# 2행 빈 칸 전체(3칸)에 아군 씨앗 나무 소환
			var tree_cnt := 0
			for c in GameEngine.COLS:
				var b3: CardData = engine.get_building_at(2, c)
				if b3 != null and b3.owner == 1 and b3.is_tree():
					tree_cnt += 1
			return tree_cnt >= 3
		_:
			return false


static func _alloc_card(engine: GameEngine, db: GDScript, card_id: String, owner_id: int) -> CardData:
	var nid: int = engine._next_id_ref[0]
	engine._next_id_ref[0] += 1
	return db.create_card_instance(card_id, nid, owner_id)


static func _place_direct(engine: GameEngine, card: CardData, r: int, c: int) -> void:
	if card.category == CardData.Category.BUILDING:
		engine.grid[r][c]["building"] = card
	else:
		engine.grid[r][c]["unit"] = card
	if card.owner == engine.current_player:
		engine._grant_basic_actions(card)
