class_name TargetingRules
extends RefCounted

## GameEngine에서 분리된 순수 조회(읽기 전용) 타겟팅 / 이동·공격 범위 / 규칙 위반 사유 / 액티브 후보 모듈
## - 엔진 상태를 변경하지 않으며 GameEngine, AIPlayer, BattleInputController가 공통 참조한다.


static func get_valid_play_cells(engine: GameEngine, player: int, card: CardData) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if engine.is_game_over or player != engine.current_player or engine.phase != GameEngine.Phase.PLAY or card == null:
		return cells

	if card.category == CardData.Category.MAGIC:
		if card.meta.get("magic_type", "") == "summon":
			# 녹지화: 아군이 있고 적 카드가 없는 행의 빈 칸만 지정 가능
			if str(card.meta.get("space_effect", "")) == "tree_row":
				for r in GameEngine.ROWS:
					var has_enemy := false
					var has_ally := false
					for c in GameEngine.COLS:
						var o := engine.get_cell_owner(r, c)
						if o != 0 and o != player:
							has_enemy = true
							break
						if o == player:
							has_ally = true
					if has_enemy or not has_ally:
						continue
					for c in GameEngine.COLS:
						if engine.is_cell_empty(r, c):
							cells.append(Vector2i(r, c))
				return cells
			# 일반 소환 마법: 보드의 아무 빈 칸
			for r in GameEngine.ROWS:
				for c in GameEngine.COLS:
					if engine.is_cell_empty(r, c):
						cells.append(Vector2i(r, c))
			return cells

		var kind: String = str(card.meta.get("spell_kind", "damage"))
		if kind == "slaughter_grant" and get_valid_second_targets(engine, player, card).is_empty():
			return cells
		if kind == "solar_wind":
			var has_effect_target := false
			for ur in GameEngine.ROWS:
				for uc in GameEngine.COLS:
					var u := engine.get_unit_at(ur, uc)
					if u == null:
						continue
					if u.owner != player or u.hp < u.max_hp:
						has_effect_target = true
						break
				if has_effect_target:
					break
			if has_effect_target:
				for sr in GameEngine.ROWS:
					for sc in GameEngine.COLS:
						cells.append(Vector2i(sr, sc))
			return cells
		for r in GameEngine.ROWS:
			for c in GameEngine.COLS:
				if kind == "damage":
					var t := engine.get_card_at(r, c)
					if t != null and t.owner != player:
						cells.append(Vector2i(r, c))
				elif kind == "thunder_dot":
					var t := engine.get_card_at(r, c)
					if t != null and t.owner != player:
						cells.append(Vector2i(r, c))
				elif kind == "heal":
					var t := engine.get_card_at(r, c)
					if t != null and t.owner == player and t.hp < t.max_hp:
						cells.append(Vector2i(r, c))
				elif kind in ["destroy_damaged_unit", "slaughter_grant"]:
					var u := engine.get_unit_at(r, c)
					if u != null and u.owner != player and u.hp < u.max_hp:
						cells.append(Vector2i(r, c))
				elif kind == "demolish_building":
					var b := engine.get_building_at(r, c)
					if b != null and b.owner != player:
						cells.append(Vector2i(r, c))
				elif kind == "accelerate_train":
					var u := engine.get_unit_at(r, c)
					if u != null and u.owner == player and u.is_train() and not bool(u.meta.get("express_train", false)):
						cells.append(Vector2i(r, c))
				elif kind == "head_on_collision":
					var u := engine.get_unit_at(r, c)
					if u != null and u.owner == player and u.is_train() \
						and (u.move_chances < 1 or u.attack_chances < 1 or u.moved_this_turn) \
						and not get_valid_second_targets(engine, player, card, r, c).is_empty():
						cells.append(Vector2i(r, c))
		return cells

	# 일반 배치 (유닛 / 건물): 자기 1행(P1 = 3행, P2 = 0행) 빈 칸 또는 아군 수용 가능 건물 칸
	var home_row := GameEngine.ROWS - 1 if player == 1 else 0
	for c in GameEngine.COLS:
		if card.category == CardData.Category.UNIT:
			if engine.get_unit_at(home_row, c) != null:
				continue
			var b := engine.get_building_at(home_row, c)
			if b == null or engine.can_coexist(b, card):
				cells.append(Vector2i(home_row, c))
		else:
			if engine.get_building_at(home_row, c) != null:
				continue
			var u := engine.get_unit_at(home_row, c)
			if u == null or engine.can_coexist(card, u):
				cells.append(Vector2i(home_row, c))
	return cells


static func get_valid_second_targets(engine: GameEngine, player: int, card: CardData, first_r: int = -1, first_c: int = -1) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if card == null:
		return cells
	var kind: String = str(card.meta.get("spell_kind", ""))
	if kind == "slaughter_grant":
		for r in GameEngine.ROWS:
			for c in GameEngine.COLS:
				var u := engine.get_unit_at(r, c)
				if u != null and u.owner == player and engine._can_receive_stat_buff(u):
					cells.append(Vector2i(r, c))
	elif kind == "head_on_collision" and engine.in_bounds(first_r, first_c):
		var train := engine.get_unit_at(first_r, first_c)
		if train != null and train.owner == player and train.is_train():
			var dirs: Array[Vector2i] = []
			if train.track_axis == "vertical":
				dirs = [Vector2i(-1, 0), Vector2i(1, 0)]
			else:
				dirs = [Vector2i(0, -1), Vector2i(0, 1)]
			for d in dirs:
				for dist in range(1, maxi(GameEngine.ROWS, GameEngine.COLS)):
					var nr: int = first_r + d.x * dist
					var nc: int = first_c + d.y * dist
					if not engine.in_bounds(nr, nc):
						break
					var occ := engine.get_card_at(nr, nc)
					if occ == null:
						continue
					if occ.owner != player:
						cells.append(Vector2i(nr, nc))
					break # 장애물 있을 시 통과 불가
	return cells


static func get_valid_moves(engine: GameEngine, card_id: int) -> Array[Vector2i]:
	var moves: Array[Vector2i] = []
	if engine.is_game_over or engine.phase != GameEngine.Phase.PLAY:
		return moves

	var found := engine.find_card_on_board(card_id)
	if found.is_empty():
		return moves
	var card: CardData = found["card"]
	if card.owner != engine.current_player or card.move_chances <= 0 or card.unboarded_turn == engine.turn_number or int(card.meta.get("summon_move_lock_turn", 0)) == engine.turn_number or engine.turn_number <= int(card.immobile_until_turn):
		return moves

	var r: int = found["r"]
	var c: int = found["c"]
	# 수용(공존) 중인 유닛은 개별 이동 불가
	if card.category == CardData.Category.UNIT and engine.get_building_at(r, c) != null:
		return moves

	# 열차(train): 노선(세로/가로) 방향으로 경로가 막히지 않은 1~속력(n) 칸 이동
	if card.is_train():
		var eff_speed: int = engine.get_effective_speed(card, r, c)
		if eff_speed <= 0:
			return moves
		var track_dirs: Array[Vector2i] = []
		if card.track_axis == "vertical":
			track_dirs = [Vector2i(-1, 0), Vector2i(1, 0)]
		else:
			track_dirs = [Vector2i(0, -1), Vector2i(0, 1)]
		for d in track_dirs:
			for step in range(1, eff_speed + 1):
				var nr: int = r + d.x * step
				var nc: int = c + d.y * step
				if not engine.in_bounds(nr, nc):
					break
				if engine.get_unit_at(nr, nc) != null:
					break
				var b := engine.get_building_at(nr, nc)
				if b == null:
					moves.append(Vector2i(nr, nc))
				else:
					if engine.can_coexist(b, card):
						moves.append(Vector2i(nr, nc))
					break
		return moves

	var dirs: Array[Vector2i] = []
	if card.category == CardData.Category.UNIT:
		dirs = GameEngine.DIR_8 if card.behavior == "spirit" else GameEngine.DIR_4
	elif card.category == CardData.Category.BUILDING and card.building_type == "tent":
		dirs = GameEngine.DIR_8
	else:
		return moves

	for d in dirs:
		var nr: int = r + d.x
		var nc: int = c + d.y
		if not engine.in_bounds(nr, nc):
			continue
		if card.category == CardData.Category.UNIT:
			if engine.get_unit_at(nr, nc) != null:
				continue
			var b := engine.get_building_at(nr, nc)
			if b == null or engine.can_coexist(b, card):
				moves.append(Vector2i(nr, nc))
		else:
			if engine.is_cell_empty(nr, nc):
				moves.append(Vector2i(nr, nc))
	return moves


static func _resolve_attack_profile(_engine: GameEngine, card: CardData, _r: int, _c: int) -> Dictionary:
	var dirs: Array[Vector2i] = []
	if card.category == CardData.Category.UNIT:
		if bool(card.meta.get("no_attack", false)):
			return {"dirs": dirs}
		match card.behavior:
			"warrior":
				dirs = GameEngine.DIR_4
			"train":
				if card.track_axis == "vertical":
					dirs = [Vector2i(-1, 0), Vector2i(1, 0)]
				else:
					dirs = [Vector2i(0, -1), Vector2i(0, 1)]
			"archer", "mage":
				dirs = GameEngine.DIR_8
			_:
				return {"dirs": dirs}
	elif card.category == CardData.Category.BUILDING and card.building_type == "fortress":
		dirs = GameEngine.DIR_8
	return {"dirs": dirs}


static func get_attack_range_cells(engine: GameEngine, card_id: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if engine.is_game_over or engine.phase != GameEngine.Phase.PLAY:
		return cells
	var found := engine.find_card_on_board(card_id)
	if found.is_empty():
		return cells
	var card: CardData = found["card"]
	if card.owner != engine.current_player or card.attack_chances <= 0 or card.get_effective_atk() <= 0:
		return cells

	var r: int = found["r"]
	var c: int = found["c"]
	var prof := _resolve_attack_profile(engine, card, r, c)
	var dirs: Array[Vector2i] = prof["dirs"]

	for d in dirs:
		var nr: int = r + d.x
		var nc: int = c + d.y
		if not engine.in_bounds(nr, nc):
			continue
		var occ := engine.get_card_at(nr, nc)
		if occ != null and occ.owner == card.owner:
			continue
		cells.append(Vector2i(nr, nc))
	return cells


static func get_valid_attacks(engine: GameEngine, card_id: int) -> Array[Vector2i]:
	var targets: Array[Vector2i] = []
	if engine.is_game_over or engine.phase != GameEngine.Phase.PLAY:
		return targets
	var found := engine.find_card_on_board(card_id)
	if found.is_empty():
		return targets
	var card: CardData = found["card"]
	if card.owner != engine.current_player or card.attack_chances <= 0 or card.get_effective_atk() <= 0:
		return targets

	var r: int = found["r"]
	var c: int = found["c"]
	var prof := _resolve_attack_profile(engine, card, r, c)
	var dirs: Array[Vector2i] = prof["dirs"]

	for d in dirs:
		var nr: int = r + d.x
		var nc: int = c + d.y
		if not engine.in_bounds(nr, nc):
			continue
		var enemy := engine.get_card_at(nr, nc)
		if enemy != null and enemy.owner != card.owner:
			targets.append(Vector2i(nr, nc))
	return targets


static func explain_cannot_play_card(engine: GameEngine, player: int, card: CardData, target_r: int, target_c: int) -> String:
	if engine.is_game_over:
		return "주의!: 이미 종료된 게임입니다."
	if player != engine.current_player:
		return "주의!: 상대 턴에는 카드를 사용할 수 없습니다."
	if engine.phase == GameEngine.Phase.DRAW:
		return "주의!: 드로우 단계입니다. 먼저 우측 더미에서 카드를 1장 뽑으세요."
	if card == null:
		return "주의!: 선택된 카드가 없습니다."

	if card.category == CardData.Category.MAGIC:
		if card.meta.get("magic_type", "") == "summon":
			if str(card.meta.get("space_effect", "")) == "tree_row":
				return "주의!: 아군이 있고 적 카드가 없는 행의 빈 칸에만 녹지화를 사용할 수 있습니다."
			return "주의!: 빈 칸에만 소환 마법을 사용할 수 있습니다."

		var kind: String = str(card.meta.get("spell_kind", "damage"))
		match kind:
			"heal":
				var t := engine.get_card_at(target_r, target_c)
				if t != null and t.owner == player and t.hp >= t.max_hp:
					return "주의!: 이미 최대 체력인 아군은 회복할 수 없습니다. (초과 회복 금지)"
				return "주의!: 체력이 깎인 아군 카드만 회복 대상으로 지정할 수 있습니다."
			"damage", "thunder_dot":
				return "주의!: 적 카드가 있는 칸만 대상으로 지정할 수 있습니다."
			"destroy_damaged_unit":
				return "주의!: 체력이 깎인(부상 상태) 적 유닛만 파괴할 수 있습니다."
			"slaughter_grant":
				if get_valid_second_targets(engine, player, card).is_empty():
					return "주의!: 공격력을 부여받을 아군 유닛이 필드에 없어 발동할 수 없습니다."
				return "주의!: 체력이 깎인(부상 상태) 적 유닛만 대상으로 지정할 수 있습니다."
			"solar_wind":
				return "주의!: 적 유닛이 없고 모든 아군 유닛이 최대 체력이면 태양풍을 사용할 수 없습니다."
			"demolish_building":
				return "주의!: 적 건물만 철거 대상으로 지정할 수 있습니다."
			"accelerate_train":
				return "주의!: 급행 열차를 제외한 아군 열차만 가속 대상으로 지정할 수 있습니다."
			"head_on_collision":
				return "주의!: 행동력을 소모했고 같은 노선에 막히지 않은 적이 있는 아군 열차만 지정할 수 있습니다."
		return "주의!: 해당 칸에는 이 마법을 사용할 수 없습니다."

	var home_row := GameEngine.ROWS - 1 if player == 1 else 0
	if target_r != home_row:
		return "주의!: 유닛과 건물은 자기 1행(맨 아래 줄)에만 배치할 수 있습니다."
	if engine.get_cell_owner(target_r, target_c) != 0 and engine.get_cell_owner(target_r, target_c) != player:
		return "주의!: 적 카드가 있는 칸에는 배치할 수 없습니다."
	return "주의!: 이미 카드가 있어 배치(또는 공존)할 수 없는 칸입니다."


static func explain_cannot_board_action(engine: GameEngine, card_id: int, target_r: int, target_c: int) -> String:
	if engine.is_game_over:
		return "주의!: 이미 종료된 게임입니다."
	if engine.phase == GameEngine.Phase.DRAW:
		return "주의!: 드로우 단계입니다. 먼저 우측 더미에서 카드를 1장 뽑으세요."
	var found := engine.find_card_on_board(card_id)
	if found.is_empty():
		return "주의!: 보드에 없는 카드입니다."
	var card: CardData = found["card"]
	var r: int = found["r"]
	var c: int = found["c"]

	if card.owner != engine.current_player:
		return "주의!: 상대 카드는 조종할 수 없습니다."
	if card.hero_summon_lock_turn == engine.turn_number:
		return "주의!: 프로모션으로 특수 소환된 영웅은 소환된 턴에 행동할 수 없습니다."

	var target := engine.get_card_at(target_r, target_c)
	if target != null and target.owner != card.owner:
		if bool(card.meta.get("no_attack", false)):
			return "주의!: %s은(는) 일반 공격을 할 수 없습니다." % card.name
		if card.get_effective_atk() <= 0 or card.behavior == "spirit" or (card.category == CardData.Category.BUILDING and card.building_type in ["statue", "tent"]):
			return "주의!: %s은(는) 공격할 수 없는 카드입니다." % card.name
		if card.attack_chances <= 0:
			if card.behavior == "archer":
				return "주의!: 궁수는 한 턴에 이동과 공격 중 하나만 사용할 수 있습니다."
			return "주의!: 이번 턴 공격 기회를 이미 모두 사용했습니다."
		if card.is_train():
			var axis_label := "세로(같은 열)" if card.track_axis == "vertical" else "가로(같은 행)"
			return "주의!: 열차는 현재 %s 노선 방향 1칸만 공격할 수 있습니다." % axis_label
		return "주의!: 공격 사거리 밖의 대상입니다."

	if target != null and target.owner == card.owner:
		if target_r == r and target_c == c:
			return ""
		return "주의!: 아군이 있는 칸은 공격하거나 겹쳐 이동할 수 없습니다."

	if card.category == CardData.Category.UNIT and engine.get_building_at(r, c) != null:
		return "주의!: 건물에 수용 중인 유닛은 개별 이동할 수 없습니다. 먼저 '수용 해제'를 사용하세요."
	if card.category == CardData.Category.BUILDING and card.building_type in ["statue", "fortress"]:
		return "주의!: 석상과 요새 건물은 이동할 수 없습니다."
	if card.unboarded_turn == engine.turn_number:
		return "주의!: 수용 해제한 유닛은 이번 턴에 이동할 수 없습니다."
	if int(card.meta.get("summon_move_lock_turn", 0)) == engine.turn_number:
		return "주의!: 소환된 정령은 소환된 턴에 이동할 수 없습니다."
	if engine.turn_number <= int(card.immobile_until_turn):
		return "주의!: 이동 불가 상태이므로 이동할 수 없습니다."
	if card.move_chances <= 0:
		if card.behavior == "archer":
			return "주의!: 궁수는 한 턴에 이동과 공격 중 하나만 사용할 수 있습니다."
		return "주의!: 이번 턴 이동 기회를 이미 모두 사용했습니다."
	if card.is_train():
		var axis_label := "세로(같은 열)" if card.track_axis == "vertical" else "가로(같은 행)"
		return "주의!: 열차는 현재 %s 노선으로 경로가 막히지 않은 속력 범위만 이동할 수 있습니다." % axis_label
	return "주의!: 이동 가능 사거리 밖의 칸입니다."


static func get_active_specs(engine: GameEngine, card_id: int) -> Array[Dictionary]:
	var specs: Array[Dictionary] = []
	if engine.is_game_over or engine.phase != GameEngine.Phase.PLAY:
		return specs
	var found := engine.find_card_on_board(card_id)
	if found.is_empty():
		return specs
	var card: CardData = found["card"]
	if card.owner != engine.current_player or card.hero_summon_lock_turn == engine.turn_number:
		return specs

	var has_full_action := card.move_chances >= 1 and card.attack_chances >= 1
	var r0: int = int(found["r"])
	var c0: int = int(found["c"])

	for mod in engine._race_modules():
		mod.collect_active_specs(engine, card, r0, c0, has_full_action, specs)

	var co_mode := engine.get_coexist_mode(r0, c0)
	if co_mode != "" and not get_active_targets(engine, card_id, "unboard", 1).is_empty():
		specs.append({"id": "unboard", "label": "수용 해제", "steps": 1})

	var promo_row := 0 if card.owner == 1 else (GameEngine.ROWS - 1)
	if card.category == CardData.Category.UNIT and not card.is_hero() \
		and not bool(engine.hero_promoted.get(card.owner, false)) and r0 == promo_row \
		and engine.get_building_at(r0, c0) == null:
		if CardData.create_hero(card.race, 0, card.owner) != null:
			specs.append({"id": "promote", "label": "영웅 프로모션", "steps": 0})

	return specs


static func get_active_targets(engine: GameEngine, card_id: int, active_id: String, step: int = 1) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var found := engine.find_card_on_board(card_id)
	if found.is_empty():
		return cells
	var card: CardData = found["card"]
	var r: int = found["r"]
	var c: int = found["c"]

	if active_id == "unboard":
		var crew := engine.get_unit_at(r, c)
		if crew != null:
			for d in GameEngine.DIR_4:
				var nr: int = r + d.x
				var nc: int = c + d.y
				if not engine.in_bounds(nr, nc) or engine.get_unit_at(nr, nc) != null:
					continue
				var nb := engine.get_building_at(nr, nc)
				if nb == null or engine.can_coexist(nb, crew):
					cells.append(Vector2i(nr, nc))
		return cells

	for mod in engine._race_modules():
		var res: Dictionary = mod.get_active_targets(engine, card, r, c, active_id, step)
		if bool(res.get("handled", false)):
			var raw_cells: Array = res.get("cells", [])
			for pt in raw_cells:
				cells.append(pt)
			return cells

	return cells


const Adapter := preload("res://scripts/core/CardDefinitionAdapter.gd")


## 사용 불가 Including 전체 액티브 목록 (읽기 전용).
## 정의(condition/targets/effect/destructive) + 현재 사용 가능 목록을 합쳐
## enabled / reason / cost_text 를 붙여 반환한다. 실행 로직은 건드리지 않는다.
static func get_all_active_specs(engine: GameEngine, card_id: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var found := engine.find_card_on_board(card_id)
	if found.is_empty():
		return out
	var card: CardData = found.get("card")
	if card == null:
		return out
	var definition := Adapter.for_card(card)
	var enabled: Array[Dictionary] = get_active_specs(engine, card_id)
	var by_id := {}
	for sp in enabled:
		by_id[str(sp.get("id", ""))] = sp

	for raw in definition.get("actives", []):
		var d: Dictionary = raw
		var source := str(d.get("source", "board"))
		if source == "hand":
			continue
		var aid := str(d.get("id", ""))
		var targets: Array = d.get("targets", [])
		var steps := 0
		for t in targets:
			steps = maxi(steps, int((t as Dictionary).get("step", 0)))
		var raw_effect: Variant = d.get("effect", {})
		var item := {
			"id": aid,
			"label": str(d.get("label", aid)),
			"steps": steps,
			"condition": d.get("condition", []),
			"targets": targets.duplicate(true),
			"effect": raw_effect.duplicate(true) if typeof(raw_effect) == TYPE_DICTIONARY else {},
			"destructive": bool(d.get("destructive", false)),
			"source": source,
			"enabled": false,
			"reason": "",
			"cost_text": _cost_text(d),
		}
		if by_id.has(aid):
			item["label"] = str((by_id[aid] as Dictionary).get("label", item["label"]))
			item["steps"] = int((by_id[aid] as Dictionary).get("steps", steps))
			item["enabled"] = true
		else:
			item["reason"] = explain_active_disabled(engine, card, aid, found)
		out.append(item)

	# 정의에 없는 레거시 액티브는 기존 동작을 유지하기 위해 그대로 노출한다.
	for sp in enabled:
		var aid := str(sp.get("id", ""))
		var exists := false
		for it in out:
			if str(it.get("id", "")) == aid:
				exists = true
				break
		if not exists:
			var item := sp.duplicate(true)
			item["enabled"] = true
			item["reason"] = ""
			item["source"] = "legacy"
			out.append(item)
	return out


static func _cost_text(def: Dictionary) -> String:
	for t in def.get("targets", []):
		var filter := str((t as Dictionary).get("filter", ""))
		if filter == "debris":
			return "잔해 1 필요"
		if filter == "meat":
			return "고기 1 필요"
	return ""


## 순수 조회: 카드/엔진 상태를 변경하지 않고 비활성 사유를 만든다.
static func explain_active_disabled(engine: GameEngine, card: CardData, aid: String, found: Dictionary) -> String:
	if card.owner != engine.current_player:
		return "(상대 턴)"
	if engine.phase == GameEngine.Phase.DRAW:
		return "(드로우 단계)"
	if card.hero_summon_lock_turn == engine.turn_number:
		return "(소환 턴 불가)"
	match aid:
		"switch_track":
			if card.track_switched_this_turn:
				return "(이번 턴 사용 완료)"
			if card.move_chances < 1:
				return "(행동력 소진)"
		"nonstop_ram":
			if card.active_used_this_turn:
				return "(이번 턴 사용 완료)"
			if card.unboarded_turn == engine.turn_number:
				return "(수용 해제 턴 불가)"
			if card.move_chances < 1:
				return "(행동력 소진)"
			if get_active_targets(engine, card.id, aid, 1).is_empty():
				return "(대상 없음)"
		"depot_revive":
			if card.active_used_this_turn:
				return "(이번 턴 사용 완료)"
			if engine.get_unit_at(int(found.get("r", -1)), int(found.get("c", -1))) != null:
				return "(수용 중 불가)"
			if engine.get_graveyard_trains(card.owner).is_empty():
				return "(묘지 열차 없음)"
			return "(잔해 부족)"
		"maintenance_buff", "fuel_extra_action":
			if card.active_used_this_turn:
				return "(이번 턴 사용 완료)"
			if get_active_targets(engine, card.id, aid, 1).is_empty():
				return "(잔해 부족)"
			return "(대상 없음)"
		"dismantle", "direct_dismantle":
			if get_active_targets(engine, card.id, aid, 1).is_empty():
				return "(고기 부족)"
			return "(대상 없음)"
		"hook_grab", "temple_momentum_grant", "temple_enemy_return_grant", "entwine_column":
			if card.active_used_this_turn:
				return "(이번 턴 사용 완료)"
			if get_active_targets(engine, card.id, aid, 1).is_empty():
				return "(대상 없음)"
		"priest_spirit_summon", "priest_plant_seed", "priest_sun_pulse":
			if card.active_used_this_turn:
				return "(이번 턴 사용 완료)"
			if card.move_chances < 1 or card.attack_chances < 1:
				return "(행동력 소진)"
			return "(대상 없음)"
		"spirit_sacrifice":
			if card.active_used_this_turn:
				return "(이번 턴 사용 완료)"
			if card.hp <= 1:
				return "(HP 2 이상 필요)"
			if get_active_targets(engine, card.id, aid, 1).is_empty():
				return "(대상 없음)"
		"unboard":
			return "(수용 중 아님)"
		"promote":
			return "(프로모션 조건 미달)"
	return "(발동 불가)"


static func preview_attack_outcome(engine: GameEngine, attacker: CardData, target_r: int, target_c: int) -> Dictionary:
	var defender := engine.get_card_at(target_r, target_c)
	if attacker == null or defender == null:
		return {}
	var is_effect_dmg := attacker.category == CardData.Category.UNIT and attacker.behavior == "mage"
	var total_dmg := attacker.get_effective_atk()
	if defender.category == CardData.Category.BUILDING:
		total_dmg += int(attacker.meta.get("demolition", 0))
	var def_after := defender.defense if is_effect_dmg else maxi(0, defender.defense - total_dmg)
	var hp_dmg := total_dmg if is_effect_dmg else maxi(0, total_dmg - defender.defense)
	var hp_after := maxi(0, defender.hp - hp_dmg)
	return {
		"defender": defender,
		"is_effect_dmg": is_effect_dmg,
		"total_dmg": total_dmg,
		"def_before": defender.defense,
		"def_after": def_after,
		"hp_before": defender.hp,
		"hp_after": hp_after,
		"hp_dmg": hp_dmg,
		"lethal": hp_after <= 0,
	}
