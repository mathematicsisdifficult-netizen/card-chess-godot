class_name MatchCommand
extends RefCounted

## 온라인 PvP 및 리플레이를 위한 결정론적 액션 커맨드 직렬화·적용·상태 해시 유틸리티.


static func make_draw(player: int, category: int) -> Dictionary:
	return {"type": "draw", "player": player, "category": category}


static func make_play(
	player: int,
	card_id: int,
	target_r: int,
	target_c: int,
	second_r: int = -1,
	second_c: int = -1
) -> Dictionary:
	return {
		"type": "play",
		"player": player,
		"card_id": card_id,
		"target_r": target_r,
		"target_c": target_c,
		"second_r": second_r,
		"second_c": second_c,
	}


static func make_move(player: int, card_id: int, target_r: int, target_c: int) -> Dictionary:
	return {
		"type": "move",
		"player": player,
		"card_id": card_id,
		"target_r": target_r,
		"target_c": target_c,
	}


static func make_attack(player: int, card_id: int, target_r: int, target_c: int) -> Dictionary:
	return {
		"type": "attack",
		"player": player,
		"card_id": card_id,
		"target_r": target_r,
		"target_c": target_c,
	}


static func make_active(
	player: int,
	card_id: int,
	active_id: String,
	t1: Vector2i = Vector2i(-1, -1),
	t2: Vector2i = Vector2i(-1, -1),
	extra_card_id: int = -1
) -> Dictionary:
	return {
		"type": "active",
		"player": player,
		"card_id": card_id,
		"active_id": active_id,
		"t1_r": t1.x,
		"t1_c": t1.y,
		"t2_r": t2.x,
		"t2_c": t2.y,
		"extra_card_id": extra_card_id,
	}


static func make_resolve_beam(player: int, axis: String, index: int) -> Dictionary:
	return {
		"type": "resolve_beam",
		"player": player,
		"axis": axis,
		"index": index,
	}


static func make_end_turn(player: int) -> Dictionary:
	return {"type": "end_turn", "player": player}


static func make_surrender(player: int) -> Dictionary:
	return {"type": "surrender", "player": player}


static func apply(engine: GameEngine, cmd: Dictionary) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	if engine == null or cmd.is_empty():
		return events
	var cmd_type := str(cmd.get("type", ""))
	var player := int(cmd.get("player", 0))

	if cmd_type == "surrender":
		return engine.surrender(player)

	if engine.is_game_over or player != engine.current_player:
		return events

	match cmd_type:
		"draw":
			# 권위 호스트가 드로우 결과 카드를 스냅샷으로 보낸 경우,
			# 게스트는 로컬 덱 순서를 몰라도 같은 런타임 ID로 손패를 재현한다.
			if cmd.has("drawn_card"):
				var drawn := card_from_snapshot(cmd.get("drawn_card", {}))
				if drawn == null:
					return events
				engine.hands[player].append(drawn)
				var pile: Array = engine.decks[player].get(drawn.category, [])
				for i in pile.size():
					if (pile[i] as CardData).card_id == drawn.card_id:
						pile.remove_at(i)
						break
				if engine.are_all_decks_empty():
					engine.exhaustion_final_turn = true
				engine.phase = GameEngine.Phase.PLAY
				events.append(GameEvent.make(GameEvent.Type.DRAW_CARD, {
					"player": player, "card": drawn, "initial": false,
				}))
				events.append(GameEvent.make(GameEvent.Type.PHASE_CHANGE, {
					"player": player, "phase": engine.phase,
				}))
				return events
			return engine.draw_card(player, int(cmd.get("category", 0)) as CardData.Category)
		"play":
			return engine.play_card(
				player,
				int(cmd.get("card_id", -1)),
				int(cmd.get("target_r", -1)),
				int(cmd.get("target_c", -1)),
				int(cmd.get("second_r", -1)),
				int(cmd.get("second_c", -1))
			)
		"move":
			var card_id := int(cmd.get("card_id", -1))
			var found := engine.find_card_on_board(card_id)
			if found.is_empty() or (found["card"] as CardData).owner != player:
				return events
			return engine.move_piece(card_id, int(cmd.get("target_r", -1)), int(cmd.get("target_c", -1)))
		"attack":
			var card_id := int(cmd.get("card_id", -1))
			var found := engine.find_card_on_board(card_id)
			if found.is_empty() or (found["card"] as CardData).owner != player:
				return events
			return engine.attack_piece(card_id, int(cmd.get("target_r", -1)), int(cmd.get("target_c", -1)))
		"active":
			var card_id := int(cmd.get("card_id", -1))
			var found := engine.find_card_on_board(card_id)
			if found.is_empty() or (found["card"] as CardData).owner != player:
				return events
			var t1 := Vector2i(int(cmd.get("t1_r", -1)), int(cmd.get("t1_c", -1)))
			var t2 := Vector2i(int(cmd.get("t2_r", -1)), int(cmd.get("t2_c", -1)))
			return engine.execute_active(
				card_id,
				str(cmd.get("active_id", "")),
				t1,
				t2,
				int(cmd.get("extra_card_id", -1))
			)
		"resolve_beam":
			return engine.resolve_sun_temple_beam(str(cmd.get("axis", "")), int(cmd.get("index", -1)))
		"end_turn":
			return engine.end_turn()
	return events


## 권위 서버용 사전 검증. 실제 적용 전에 규칙 위반 커맨드를 걸러낸다.
## 반환값이 ""이면 적용 가능, 아니면 거부 사유 코드.
static func validate(engine: GameEngine, cmd: Dictionary) -> String:
	if engine == null:
		return "no_engine"
	if cmd.is_empty():
		return "empty_command"
	var cmd_type := str(cmd.get("type", ""))
	var player := int(cmd.get("player", 0))
	if player != 1 and player != 2:
		return "invalid_player"
	if cmd_type == "surrender":
		return "" if not engine.is_game_over else "game_over"
	if engine.is_game_over:
		return "game_over"
	if player != engine.current_player:
		return "not_your_turn"
	match cmd_type:
		"draw":
			if engine.phase != GameEngine.Phase.DRAW:
				return "not_draw_phase"
			if engine.has_pending_turn_start_beams():
				return "pending_beam"
			var category := int(cmd.get("category", -1))
			if category < 0 or category > 2:
				return "invalid_category"
			if engine.get_deck_count(player, category as CardData.Category) <= 0:
				return "empty_deck"
			return ""
		"play":
			var card := engine.find_card_in_hand(player, int(cmd.get("card_id", -1)))
			if card == null:
				return "card_not_in_hand"
			var target := Vector2i(int(cmd.get("target_r", -1)), int(cmd.get("target_c", -1)))
			if not engine.in_bounds(target.x, target.y):
				return "invalid_target"
			if not engine.get_valid_play_cells(player, card).has(target):
				return "invalid_play_cell"
			var kind := str(card.meta.get("spell_kind", "damage"))
			if card.category == CardData.Category.MAGIC and kind in ["slaughter_grant", "head_on_collision"]:
				var second := Vector2i(int(cmd.get("second_r", -1)), int(cmd.get("second_c", -1)))
				if not engine.get_valid_second_targets(player, card, target.x, target.y).has(second):
					return "invalid_second_target"
			return ""
		"move", "attack":
			var card_id := int(cmd.get("card_id", -1))
			var found := engine.find_card_on_board(card_id)
			if found.is_empty():
				return "card_not_on_board"
			var card: CardData = found["card"]
			if card.owner != player:
				return "not_card_owner"
			var target := Vector2i(int(cmd.get("target_r", -1)), int(cmd.get("target_c", -1)))
			if cmd_type == "move" and not engine.get_valid_moves(card_id).has(target):
				return "invalid_move"
			if cmd_type == "attack" and not engine.get_valid_attacks(card_id).has(target):
				return "invalid_attack"
			return ""
		"active":
			var card_id := int(cmd.get("card_id", -1))
			var found := engine.find_card_on_board(card_id)
			if found.is_empty():
				return "card_not_on_board"
			var card: CardData = found["card"]
			if card.owner != player:
				return "not_card_owner"
			if str(cmd.get("active_id", "")).is_empty():
				return "empty_active_id"
			return ""
		"resolve_beam":
			if not engine.has_pending_turn_start_beams():
				return "no_pending_beam"
			var axis := str(cmd.get("axis", ""))
			if axis != "row" and axis != "col":
				return "invalid_beam_axis"
			var index := int(cmd.get("index", -1))
			var max_idx := GameEngine.ROWS if axis == "row" else GameEngine.COLS
			if index < 0 or index >= max_idx:
				return "invalid_beam_index"
			return ""
		"end_turn":
			return ""
	return "unknown_command"


static func serialize_card(card: CardData) -> Dictionary:
	return _serialize_card_state(card)


static func card_from_snapshot(snap: Dictionary) -> CardData:
	if snap.is_empty():
		return null
	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	var card: CardData = db.create_card_instance(
		str(snap.get("cid", "")), int(snap.get("id", -1)), int(snap.get("o", 1))
	)
	if card == null:
		return null
	card.hp = int(snap.get("hp", card.hp))
	card.max_hp = int(snap.get("mhp", card.max_hp))
	card.atk = int(snap.get("atk", card.atk))
	card.temp_atk = int(snap.get("tatk", card.temp_atk))
	card.defense = int(snap.get("def", card.defense))
	card.speed = int(snap.get("spd", card.speed))
	card.track_axis = str(snap.get("axis", card.track_axis))
	card.move_chances = int(snap.get("mc", card.move_chances))
	card.attack_chances = int(snap.get("ac", card.attack_chances))
	card.immobile_until_turn = int(snap.get("imm", card.immobile_until_turn))
	card.satiety_atk = int(snap.get("satk", card.satiety_atk))
	card.satiety_hp = int(snap.get("shp", card.satiety_hp))
	return card


static func apply_initial_hands(engine: GameEngine, p1_snaps: Array, p2_snaps: Array) -> void:
	if engine == null:
		return
	engine.hands[1].clear()
	engine.hands[2].clear()
	for raw in p1_snaps:
		var card := card_from_snapshot(raw as Dictionary)
		if card != null:
			engine.hands[1].append(card)
	for raw in p2_snaps:
		var card := card_from_snapshot(raw as Dictionary)
		if card != null:
			engine.hands[2].append(card)


static func _serialize_card_state(card: CardData) -> Dictionary:
	if card == null:
		return {}
	return {
		"id": card.id,
		"cid": card.card_id,
		"o": card.owner,
		"hp": card.hp,
		"mhp": card.max_hp,
		"atk": card.atk,
		"tatk": card.temp_atk,
		"def": card.defense,
		"spd": card.speed,
		"axis": card.track_axis,
		"mc": card.move_chances,
		"ac": card.attack_chances,
		"imm": card.immobile_until_turn,
		"satk": card.satiety_atk,
		"shp": card.satiety_hp,
	}


static func compute_state_hash(engine: GameEngine) -> String:
	if engine == null:
		return ""
	var board_arr: Array = []
	for r in GameEngine.ROWS:
		for c in GameEngine.COLS:
			var u: CardData = engine.grid[r][c]["unit"]
			var b: CardData = engine.grid[r][c]["building"]
			if u != null or b != null:
				board_arr.append({
					"r": r,
					"c": c,
					"u": _serialize_card_state(u),
					"b": _serialize_card_state(b),
				})

	var hand_ids := {1: [], 2: []}
	var deck_counts := {1: {}, 2: {}}
	var gy_ids := {1: [], 2: []}
	for p in [1, 2]:
		for hc in engine.hands[p]:
			hand_ids[p].append((hc as CardData).id)
		for cat in engine.decks[p].keys():
			deck_counts[p][str(cat)] = (engine.decks[p][cat] as Array).size()
		for gc in engine.graveyard[p]:
			gy_ids[p].append((gc as CardData).id)

	var snapshot := {
		"turn": engine.turn_number,
		"first": engine.first_player,
		"cur": engine.current_player,
		"phase": int(engine.phase),
		"over": engine.is_game_over,
		"win": engine.winner,
		"beams": engine.pending_turn_start_beams.duplicate(),
		"board": board_arr,
		"hands": hand_ids,
		"decks": deck_counts,
		"gy": gy_ids,
	}
	return JSON.stringify(snapshot).sha256_text()
