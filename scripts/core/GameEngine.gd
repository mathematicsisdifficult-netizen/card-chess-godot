class_name GameEngine
extends RefCounted

## 순수 게임 로직 엔진 (UI / Node 의존성 0%)
## A~D 정식 규칙 + 6-1 도살자 오크 + 6-2 트리로드 엘프(수용 공존, 나무 3단계 성장, 사원/사제/엔트로드) 구현.

const ROWS := 4
const COLS := 4
const WIN_CAPTURE_COUNT := 9

## 제물 소환 규칙 정리 우선순위 (같은 턴 소유자 내 타이브레이커)
const TRIBUTE_PRIORITY_ACTIVE := 100
const TRIBUTE_PRIORITY_CARD_PASSIVE := 50
const TRIBUTE_PRIORITY_FIELD_PASSIVE := 25

const DIR_ORTHO: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const DIR_4: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const DIR_8: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]

enum Phase { DRAW, PLAY }

## 선턴 규칙 실험용 플래그 (기본 0 = 현행 규칙, 시뮬레이터에서만 변경)
const FIRST_TURN_RULE_NONE := 0
const FIRST_TURN_RULE_GREENING_FIRST := 1  # 녹지화만 선공 첫 턴 사용 금지
const FIRST_TURN_RULE_GREENING_OWN := 2    # 녹지화는 양쪽 모두 자신의 첫 턴 사용 금지
const FIRST_TURN_RULE_ALL_MAGIC_FIRST := 3 # 선공 첫 턴 마법 전체 사용 금지

var first_turn_rule: int = FIRST_TURN_RULE_NONE

var turn_number: int = 1
var first_player: int = 1
var current_player: int = 1
var phase: Phase = Phase.DRAW

# winner: 0 = 진행 중, 1 = P1 승, 2 = P2 승, -1 = 무승부
var winner: int = 0
var is_game_over: bool = false
var exhaustion_final_turn: bool = false
var action_taken_this_turn: bool = false
var forced_reckoning_final_turn: bool = false
var forced_reckoning_requester: int = 0
var hero_promoted := {1: false, 2: false}
var pending_turn_start_beams: Array[int] = [] # 턴 시작 태양 사원 광선 발사 대기 카드 ID 목록

var races := {1: "slaughter_orc", 2: "treelord_elf"}
var decks := {}
var hands := {1: [], 2: []}
var graveyard := {1: [], 2: []}

# 공존 칸 지원: grid[r][c] = { "unit": CardData|null, "building": CardData|null }
var grid: Array = []
var _next_id_ref: Array = [1]


## 해당 플레이어의 "자신의 첫 턴"인지 여부 (턴 번호는 공유, 후공의 첫 턴은 2)
func is_player_first_turn(player: int) -> bool:
	return (player == first_player and turn_number == 1) or (player != first_player and turn_number == 2)


## 녹지화 여부 (card_id 또는 공간소환 tree_row 효과로 판정)
func _is_greening(card: CardData) -> bool:
	if card == null:
		return false
	return card.card_id == "elf_greening" or str(card.meta.get("space_effect", "")) == "tree_row"


## 실험 규칙에 따라 이번 턴에 해당 카드 사용이 금지되는지 판정
func is_first_turn_card_banned(player: int, card: CardData) -> bool:
	if card == null or card.category != CardData.Category.MAGIC:
		return false
	match first_turn_rule:
		FIRST_TURN_RULE_GREENING_FIRST:
			return turn_number == 1 and player == first_player and _is_greening(card)
		FIRST_TURN_RULE_GREENING_OWN:
			return is_player_first_turn(player) and _is_greening(card)
		FIRST_TURN_RULE_ALL_MAGIC_FIRST:
			return turn_number == 1 and player == first_player
	return false


func _race_modules() -> Array:
	var reg := load("res://scripts/core/races/RaceRegistry.gd") as GDScript
	return reg.get_modules()


func _targeting_rules() -> GDScript:
	return load("res://scripts/core/TargetingRules.gd") as GDScript


## 현재 엔진 전체 상태의 깊은 복제 (AI 수읽기·응수 평가용)
func clone_state() -> GameEngine:
	var copy := GameEngine.new()
	copy.turn_number = turn_number
	copy.first_player = first_player
	copy.current_player = current_player
	copy.phase = phase
	copy.first_turn_rule = first_turn_rule
	copy.winner = winner
	copy.is_game_over = is_game_over
	copy.exhaustion_final_turn = exhaustion_final_turn
	copy.action_taken_this_turn = action_taken_this_turn
	copy.forced_reckoning_final_turn = forced_reckoning_final_turn
	copy.forced_reckoning_requester = forced_reckoning_requester
	copy.hero_promoted = hero_promoted.duplicate()
	copy.pending_turn_start_beams = pending_turn_start_beams.duplicate()
	copy.races = races.duplicate()
	copy._next_id_ref = [_next_id_ref[0]]

	copy.grid.clear()
	for r in ROWS:
		var row_arr: Array = []
		for c in COLS:
			var u: CardData = grid[r][c]["unit"]
			var b: CardData = grid[r][c]["building"]
			row_arr.append({
				"unit": u.clone_runtime() if u != null else null,
				"building": b.clone_runtime() if b != null else null,
			})
		copy.grid.append(row_arr)

	copy.decks = {1: {}, 2: {}}
	copy.hands = {1: [], 2: []}
	copy.graveyard = {1: [], 2: []}
	for p in [1, 2]:
		for cat in [CardData.Category.UNIT, CardData.Category.BUILDING, CardData.Category.MAGIC]:
			var pile_copy: Array = []
			for cd in decks[p][cat]:
				pile_copy.append((cd as CardData).clone_runtime())
			copy.decks[p][cat] = pile_copy
		for cd in hands[p]:
			copy.hands[p].append((cd as CardData).clone_runtime())
		for cd in graveyard[p]:
			copy.graveyard[p].append((cd as CardData).clone_runtime())

	return copy


func start_new_game(p1_race: String = "slaughter_orc", p2_race: String = "treelord_elf", starting_player: int = 1) -> Array[GameEvent]:
	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	var p1_ids: Array = db.get_default_deck_ids(p1_race)
	var p2_ids: Array = db.get_default_deck_ids(p2_race)
	return start_new_game_with_decks(p1_ids, p2_ids, p1_race, p2_race, starting_player)


## 커스텀 덱(카드 ID 리스트)으로 대전 시작 — Phase 4 덱 빌더 연동용
func start_new_game_with_decks(
	p1_deck_ids: Array,
	p2_deck_ids: Array,
	p1_race: String = "slaughter_orc",
	p2_race: String = "treelord_elf",
	starting_player: int = 1,
	shuffle_decks: bool = true
) -> Array[GameEvent]:
	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	var events: Array[GameEvent] = []
	_next_id_ref = [1]
	turn_number = 1
	first_player = 2 if starting_player == 2 else 1
	current_player = first_player
	phase = Phase.DRAW
	winner = 0
	is_game_over = false
	exhaustion_final_turn = false
	action_taken_this_turn = false
	forced_reckoning_final_turn = false
	forced_reckoning_requester = 0
	hero_promoted = {1: false, 2: false}
	pending_turn_start_beams.clear()
	races = {1: p1_race, 2: p2_race}

	grid.clear()
	for r in ROWS:
		var row_arr: Array = []
		for c in COLS:
			row_arr.append({"unit": null, "building": null})
		grid.append(row_arr)

	decks = {
		1: db.build_decks_from_card_ids(p1_deck_ids, 1, _next_id_ref, shuffle_decks),
		2: db.build_decks_from_card_ids(p2_deck_ids, 2, _next_id_ref, shuffle_decks),
	}
	hands = {1: [], 2: []}
	graveyard = {1: [], 2: []}

	events.append(GameEvent.make(GameEvent.Type.GAME_START, {
		"p1_race": p1_race,
		"p2_race": p2_race,
		"first_player": first_player,
	}))

	for p in [1, 2]:
		for cat in [CardData.Category.UNIT, CardData.Category.BUILDING, CardData.Category.MAGIC]:
			var drawn := _pop_deck(p, cat)
			if drawn != null:
				hands[p].append(drawn)
				events.append(GameEvent.make(GameEvent.Type.DRAW_CARD, {
					"player": p, "card": drawn, "initial": true,
				}))

	events.append(GameEvent.make(GameEvent.Type.TURN_START, {"player": current_player, "turn": turn_number}))
	events.append(GameEvent.make(GameEvent.Type.PHASE_CHANGE, {"player": current_player, "phase": phase}))
	events.append(_make_capture_event())
	return events


func _pop_deck(player: int, category: CardData.Category) -> CardData:
	var pile: Array = decks[player][category]
	return null if pile.is_empty() else pile.pop_back()


func get_deck_count(player: int, category: CardData.Category) -> int:
	if not decks.has(player) or not decks[player].has(category):
		return 0
	return decks[player][category].size()


func get_player_total_deck_count(player: int) -> int:
	return get_deck_count(player, CardData.Category.UNIT) \
		+ get_deck_count(player, CardData.Category.BUILDING) \
		+ get_deck_count(player, CardData.Category.MAGIC)


func are_all_decks_empty() -> bool:
	return get_player_total_deck_count(1) == 0 and get_player_total_deck_count(2) == 0


func in_bounds(r: int, c: int) -> bool:
	return r >= 0 and r < grid.size() and c >= 0 and c < grid[r].size()


func get_unit_at(r: int, c: int) -> CardData:
	return grid[r][c]["unit"] if in_bounds(r, c) else null


func get_building_at(r: int, c: int) -> CardData:
	return grid[r][c]["building"] if in_bounds(r, c) else null


func is_cell_empty(r: int, c: int) -> bool:
	return in_bounds(r, c) and grid[r][c]["unit"] == null and grid[r][c]["building"] == null


func is_cell_coexisting(r: int, c: int) -> bool:
	return in_bounds(r, c) and grid[r][c]["unit"] != null and grid[r][c]["building"] != null


func get_coexist_mode(r: int, c: int) -> String:
	return "housing" if is_cell_coexisting(r, c) else ""


## 전투 공격 우선 대상: 공존(수용) 칸은 항상 건물 우선
func get_card_at(r: int, c: int) -> CardData:
	if not in_bounds(r, c):
		return null
	var b: CardData = grid[r][c]["building"]
	var u: CardData = grid[r][c]["unit"]
	return b if b != null else u


func get_cards_at(r: int, c: int) -> Array[CardData]:
	var res: Array[CardData] = []
	if not in_bounds(r, c):
		return res
	if grid[r][c]["building"] != null:
		res.append(grid[r][c]["building"])
	if grid[r][c]["unit"] != null:
		res.append(grid[r][c]["unit"])
	return res


func set_card_at(r: int, c: int, card: CardData) -> void:
	if not in_bounds(r, c):
		return
	if card == null:
		grid[r][c]["unit"] = null
		grid[r][c]["building"] = null
		return
	var slot := "unit" if card.category == CardData.Category.UNIT else "building"
	grid[r][c][slot] = card


func clear_slot(r: int, c: int, card: CardData) -> void:
	if not in_bounds(r, c) or card == null:
		return
	if grid[r][c]["unit"] == card:
		grid[r][c]["unit"] = null
	if grid[r][c]["building"] == card:
		grid[r][c]["building"] = null


func can_coexist(building: CardData, unit: CardData) -> bool:
	if building == null or unit == null:
		return false
	return building.owner == unit.owner and building.allows_unit_coexist()


## 열차의 유효 속력 계산 (기본 speed + 필드 급유기지 세로 노선 임시 속력 +1, 급행 열차 미적용)
func get_effective_speed(card: CardData, _r: int, _c: int) -> int:
	if card == null or not card.is_train():
		return 0
	var total: int = card.speed
	if card.track_axis == "vertical" and not bool(card.meta.get("express_train", false)):
		total += _count_ally_cards_with_meta(card.owner, "fuel_speed_aura")
	return maxi(0, total)


## 유닛의 유효 기동(+n) 계산 (카드 자체 momentum + 바람 사원 부여 기동)
func get_effective_momentum(card: CardData) -> int:
	if card == null or card.category != CardData.Category.UNIT:
		return 0
	var total: int = int(card.meta.get("momentum", 0))
	if _has_ally_card_with_meta(card.owner, "wind_temple_momentum_aura"):
		total += 1
	if int(card.meta.get("momentum_bonus_turn", -1)) == turn_number and int(card.meta.get("momentum_bonus_used_turn", -1)) != turn_number:
		total += maxi(0, int(card.meta.get("momentum_bonus", 0)))
	return maxi(0, total)


func has_pending_turn_start_beams() -> bool:
	return not pending_turn_start_beams.is_empty()


func get_pending_beam_card_id() -> int:
	return pending_turn_start_beams[0] if not pending_turn_start_beams.is_empty() else -1


## 태양 사원 턴 시작 광선 실행 (axis: "row" | "col", index: 0~3)
func resolve_sun_temple_beam(axis: String, index: int) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	if is_game_over or pending_turn_start_beams.is_empty():
		return events
	if axis != "row" and axis != "col":
		return events
	var max_idx: int = ROWS if axis == "row" else COLS
	if index < 0 or index >= max_idx:
		return events

	var beam_card_id: int = pending_turn_start_beams.pop_front()
	var found := find_card_on_board(beam_card_id)
	if found.is_empty():
		return events
	var beam_card: CardData = found["card"]
	var caster_owner: int = beam_card.owner
	var beam_meta: Dictionary = beam_card.meta.get("sun_temple_beam", {})
	var dmg_val: int = int(beam_meta.get("damage", 1))
	var heal_val: int = int(beam_meta.get("heal", 1))

	var target_r: int = index if axis == "row" else 0
	var target_c: int = 0 if axis == "row" else index
	events.append(GameEvent.make(GameEvent.Type.SPELL_CAST, {
		"player": caster_owner,
		"card": beam_card,
		"target_r": target_r,
		"target_c": target_c,
		"from_r": int(found["r"]),
		"from_c": int(found["c"]),
		"spell_kind": "sun_temple_beam",
		"fx_tag": "sun_temple_beam",
		"axis": axis,
		"index": index,
	}))

	var line_cells: Array[Vector2i] = []
	if axis == "row":
		for c in COLS:
			line_cells.append(Vector2i(index, c))
	else:
		for r in ROWS:
			line_cells.append(Vector2i(r, index))

	for pt in line_cells:
		var cards_here := get_cards_at(pt.x, pt.y)
		for t in cards_here:
			if get_building_at(pt.x, pt.y) != t and get_unit_at(pt.x, pt.y) != t:
				continue
			if t.owner != caster_owner:
				events.append_array(_apply_damage(t, dmg_val, pt.x, pt.y, true, beam_card, false, "sun_temple_beam"))
			elif t.hp < t.max_hp:
				var before_hp := t.hp
				t.hp = mini(t.max_hp, t.hp + heal_val)
				events.append(GameEvent.make(GameEvent.Type.HEAL, {
					"card": t, "amount": t.hp - before_hp, "r": pt.x, "c": pt.y, "hp_after": t.hp, "fx_tag": "sun_heal",
				}))

	_sync_hero_auras()
	events.append_array(_check_capture_victory())
	return events


func get_cell_owner(r: int, c: int) -> int:
	var b := get_building_at(r, c)
	if b != null:
		return b.owner
	var u := get_unit_at(r, c)
	return u.owner if u != null else 0


## 일반 승리용 점령칸 소유자. 모든 토큰을 집계한다.
func get_capture_cell_owner(r: int, c: int) -> int:
	return get_cell_owner(r, c)


func get_capture_scores() -> Dictionary:
	var p1 := 0
	var p2 := 0
	if grid.size() < ROWS:
		return {1: 0, 2: 0}
	for r in ROWS:
		for c in COLS:
			var o := get_capture_cell_owner(r, c)
			if o == 1:
				p1 += 1
			elif o == 2:
				p2 += 1
	return {1: p1, 2: p2}


## 계가용 점수. 턴 종료 시 소멸하는 토큰만 제외한다.
func get_reckoning_scores() -> Dictionary:
	var p1 := 0
	var p2 := 0
	if grid.size() < ROWS:
		return {1: 0, 2: 0}
	for r in ROWS:
		for c in COLS:
			var b := get_building_at(r, c)
			var u := get_unit_at(r, c)
			var owner := 0
			if b != null and not b.expires_at_turn_end():
				owner = b.owner
			elif u != null and not u.expires_at_turn_end():
				owner = u.owner
			if owner == 1:
				p1 += 1
			elif owner == 2:
				p2 += 1
	return {1: p1, 2: p2}


func can_request_forced_reckoning() -> bool:
	return not is_game_over \
		and turn_number >= 15 \
		and phase == Phase.PLAY \
		and not action_taken_this_turn \
		and not forced_reckoning_final_turn \
		and not exhaustion_final_turn


func find_card_on_board(card_id: int) -> Dictionary:
	for r in ROWS:
		for c in COLS:
			var u: CardData = grid[r][c]["unit"]
			if u != null and u.id == card_id:
				return {"r": r, "c": c, "slot": "unit", "card": u}
			var b: CardData = grid[r][c]["building"]
			if b != null and b.id == card_id:
				return {"r": r, "c": c, "slot": "building", "card": b}
	return {}


func find_card_in_hand(player: int, card_id: int) -> CardData:
	for c in hands[player]:
		if c.id == card_id:
			return c
	return null


func _grant_basic_actions(card: CardData) -> void:
	card.moved_this_turn = false
	card.active_used_this_turn = false
	card.direct_dismantle_used_this_turn = false
	card.track_switched_this_turn = false
	if card.hero_summon_lock_turn == turn_number:
		card.move_chances = 0
		card.attack_chances = 0
		return
	if card.category == CardData.Category.UNIT:
		card.move_chances = 0 if int(card.meta.get("summon_move_lock_turn", 0)) == turn_number else 1
		card.attack_chances = 0 if card.behavior == "spirit" else 1
	elif card.category == CardData.Category.BUILDING:
		match card.building_type:
			"fortress":
				card.move_chances = 0
				card.attack_chances = 1
			"tent":
				card.move_chances = 1
				card.attack_chances = 0
			_:
				card.move_chances = 0
				card.attack_chances = 0
	else:
		card.move_chances = 0
		card.attack_chances = 0

	# 바람 사원 패시브 오라: 아군 유닛 이동기회 +1 (소환턴 이동잠금 우선)
	if card.category == CardData.Category.UNIT and card.hero_summon_lock_turn != turn_number \
		and int(card.meta.get("summon_move_lock_turn", 0)) != turn_number \
		and _has_ally_card_with_meta(card.owner, "wind_temple_move_aura"):
		card.move_chances += 1


func _clear_all_action_chances() -> void:
	if grid.size() < ROWS:
		return
	for r in ROWS:
		for c in COLS:
			for card in get_cards_at(r, c):
				card.move_chances = 0
				card.attack_chances = 0
				card.moved_this_turn = false
				card.temp_atk = 0
				card.pending_attack_boost = 0
				card.meta.erase("momentum_bonus")
				card.meta.erase("momentum_bonus_turn")
				card.meta.erase("momentum_bonus_used_turn")


func _alloc_id() -> int:
	var val: int = _next_id_ref[0]
	_next_id_ref[0] = val + 1
	return val


func _has_ally_card_with_meta(player: int, meta_key: String) -> bool:
	for r in ROWS:
		for c in COLS:
			for card in get_cards_at(r, c):
				if card.owner == player and bool(card.meta.get(meta_key, false)):
					return true
	return false


func _count_ally_cards_with_meta(player: int, meta_key: String) -> int:
	var cnt := 0
	for r in ROWS:
		for c in COLS:
			for card in get_cards_at(r, c):
				if card.owner == player and bool(card.meta.get(meta_key, false)):
					cnt += 1
	return cnt


func _can_receive_stat_buff(card: CardData) -> bool:
	if card == null:
		return false
	return (card.satiety_atk + card.satiety_hp) <= 0


func _sync_hero_auras() -> void:
	for p in [1, 2]:
		var aura_bonus: int = 0
		var fuel_atk_count := 0
		var maint_def_count := 0
		for r in ROWS:
			for c in COLS:
				for h in get_cards_at(r, c):
					if h.owner != p:
						continue
					if int(h.meta.get("hero_maxhp_aura", 0)) > 0:
						aura_bonus += int(h.meta["hero_maxhp_aura"])
					if int(h.meta.get("fuel_atk_aura", 0)) > 0:
						fuel_atk_count += int(h.meta.get("fuel_atk_aura", 0))
					if int(h.meta.get("maintenance_def_aura", 0)) > 0:
						maint_def_count += int(h.meta.get("maintenance_def_aura", 0))
		for r in ROWS:
			for c in COLS:
				for card in get_cards_at(r, c):
					if card.owner != p:
						continue
					var target_bonus: int = 0 if int(card.meta.get("hero_maxhp_aura", 0)) > 0 else aura_bonus
					var diff: int = target_bonus - card.hero_aura_hp_bonus
					if diff != 0 and (diff < 0 or _can_receive_stat_buff(card)):
						card.max_hp = maxi(1, card.max_hp + diff)
						card.hp = mini(card.hp, card.max_hp)
						card.hero_aura_hp_bonus = target_bonus

					# 철거포 드워프 자세 오라: 세로(급유기지 ATK+N, 중첩) / 가로(정비기지 DEF+N, 중첩) / 차량기지는 제외
					if card.is_train():
						var want_atk: int = fuel_atk_count if card.track_axis == "vertical" else 0
						var diff_atk: int = want_atk - card.track_atk_aura
						if diff_atk != 0 and (diff_atk < 0 or _can_receive_stat_buff(card)):
							card.atk = maxi(0, card.atk + diff_atk)
							card.track_atk_aura = want_atk

						var want_def_bonus: int = maint_def_count if card.track_axis == "horizontal" else 0
						var diff_def: int = want_def_bonus - card.maintenance_def_bonus
						if diff_def > 0 and _can_receive_stat_buff(card):
							# 같은 턴에 방어가 깨졌으면 재생하지 않음 (무한 재생 방지)
							if card.maintenance_def_broken_turn != turn_number:
								card.defense += diff_def
								card.maintenance_def_bonus = want_def_bonus
						elif diff_def < 0:
							card.defense = maxi(0, card.defense + diff_def)
							card.maintenance_def_bonus = want_def_bonus


## 드로우 단계
func draw_card(player: int, category: CardData.Category) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	if is_game_over or player != current_player or phase != Phase.DRAW or has_pending_turn_start_beams():
		return events

	var card := _pop_deck(player, category)
	if card == null:
		return events

	hands[player].append(card)
	events.append(GameEvent.make(GameEvent.Type.DRAW_CARD, {
		"player": player, "card": card, "initial": false,
	}))

	if are_all_decks_empty():
		exhaustion_final_turn = true

	phase = Phase.PLAY
	events.append(GameEvent.make(GameEvent.Type.PHASE_CHANGE, {"player": player, "phase": phase}))
	return events


## 핸드 카드의 배치 / 마법 / 소환 가능 칸 조회
func get_valid_play_cells(player: int, card: CardData) -> Array[Vector2i]:
	return _targeting_rules().get_valid_play_cells(self, player, card)


func get_valid_second_targets(player: int, card: CardData, first_r: int = -1, first_c: int = -1) -> Array[Vector2i]:
	return _targeting_rules().get_valid_second_targets(self, player, card, first_r, first_c)


## 핸드에서 카드 사용
func play_card(player: int, card_id: int, target_r: int, target_c: int, second_r: int = -1, second_c: int = -1) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	if is_game_over or player != current_player or phase != Phase.PLAY:
		return events

	var card := find_card_in_hand(player, card_id)
	if card == null:
		return events
	if is_first_turn_card_banned(player, card):
		return events

	var valid := get_valid_play_cells(player, card)
	if not valid.has(Vector2i(target_r, target_c)):
		return events

	var kind: String = str(card.meta.get("spell_kind", "damage"))
	if card.category == CardData.Category.MAGIC and kind in ["slaughter_grant", "head_on_collision"]:
		var valid2 := get_valid_second_targets(player, card, target_r, target_c)
		if not valid2.has(Vector2i(second_r, second_c)):
			return events

	hands[player].erase(card)
	action_taken_this_turn = true

	if card.category == CardData.Category.MAGIC:
		if card.meta.get("magic_type", "") == "summon":
			# 녹지화: 선택한 행의 모든 빈 칸에 씨앗 나무 소환 (마법 카드는 묘지 이동)
			if str(card.meta.get("space_effect", "")) == "tree_row":
				graveyard[player].append(card)
				events.append(GameEvent.make(GameEvent.Type.SPELL_CAST, {
					"player": player, "card": card, "target_r": target_r, "target_c": target_c,
					"spell_kind": "tree_row", "fx_tag": "greening_row",
				}))
				for c in COLS:
					if is_cell_empty(target_r, c):
						var tree := CardData.create_plain_tree(_alloc_id(), player, 1)
						set_card_at(target_r, c, tree)
						events.append(GameEvent.make(GameEvent.Type.SUMMON, {
							"player": player, "card": tree, "r": target_r, "c": c, "fx_tag": "greening_seed",
						}))
				_sync_hero_auras()
				events.append_array(_check_capture_victory())
				return events

			# 일반 소환 마법
			var spec: Dictionary = card.meta.get("summon_as", {})
			card.transform_from_summon_spec(spec)
			card.summoned_turn = turn_number
			_grant_basic_actions(card)
			set_card_at(target_r, target_c, card)
			_sync_hero_auras()

			events.append(GameEvent.make(GameEvent.Type.SUMMON, {
				"player": player, "card": card, "r": target_r, "c": target_c, "from_summon_magic": true,
			}))
			events.append_array(_check_capture_victory())
			return events

		# 일반 마법
		graveyard[player].append(card)
		var val: int = int(card.meta.get("value", 2))

		# 천둥: 적 건물/유닛 지정(공존 시 유닛과 건물 모두 지정) → 매 턴 종료마다 마법 피해 1을 3턴 동안 부여
		if kind == "thunder_dot":
			var dot_turns: int = maxi(1, int(card.meta.get("duration_turn_ends", 3)))
			var dot_dmg: int = maxi(1, val)
			var targets: Array[CardData] = []
			var u := get_unit_at(target_r, target_c)
			var b := get_building_at(target_r, target_c)
			if b != null and b.owner != player:
				targets.append(b)
			if u != null and u.owner != player and (b == null or u.id != b.id):
				targets.append(u)
			events.append(GameEvent.make(GameEvent.Type.SPELL_CAST, {
				"player": player, "card": card, "target_r": target_r, "target_c": target_c,
				"spell_kind": kind, "fx_tag": "thunder_strike",
			}))
			for t in targets:
				t.meta["thunder_dot_turns"] = maxi(int(t.meta.get("thunder_dot_turns", 0)), dot_turns)
				t.meta["thunder_dot_damage"] = dot_dmg
				events.append(GameEvent.make(GameEvent.Type.BUFF, {"card": t, "stat": "thunder_dot", "amount": dot_turns, "r": target_r, "c": target_c}))
			events.append_array(_check_capture_victory())
			return events

		events.append(GameEvent.make(GameEvent.Type.SPELL_CAST, {
			"player": player, "card": card, "target_r": target_r, "target_c": target_c, "spell_kind": kind,
		}))

		if kind == "damage":
			var target := get_card_at(target_r, target_c)
			if target != null:
				var dmg_src := "fire_strike" if card.race == "slaughter_orc" else "default"
				events.append_array(_apply_damage(target, val, target_r, target_c, true, null, false, dmg_src))
		elif kind == "heal":
			var target := get_card_at(target_r, target_c)
			if target != null and target.hp < target.max_hp:
				var before_hp: int = target.hp
				target.hp = mini(target.max_hp, target.hp + val)
				events.append(GameEvent.make(GameEvent.Type.HEAL, {
					"card": target, "amount": target.hp - before_hp, "r": target_r, "c": target_c, "hp_after": target.hp,
				}))
		else:
			for mod in _race_modules():
				var res: Dictionary = mod.execute_spell(self, player, card, kind, target_r, target_c, second_r, second_c)
				if bool(res.get("handled", false)):
					events.append_array(res.get("events", []))
					break

		_sync_hero_auras()
		events.append_array(_check_capture_victory())
		return events

	# 일반 배치
	card.summoned_turn = turn_number
	if card.is_train():
		card.track_axis = "vertical"
	set_card_at(target_r, target_c, card)
	_grant_basic_actions(card)
	_sync_hero_auras()

	events.append(GameEvent.make(GameEvent.Type.SUMMON, {
		"player": player, "card": card, "r": target_r, "c": target_c, "from_summon_magic": false, "is_deploy": true,
	}))
	events.append_array(_check_capture_victory())
	return events


## 보드 위 기물의 이동 가능 칸 조회 (TargetingRules 위임)
func get_valid_moves(card_id: int) -> Array[Vector2i]:
	return _targeting_rules().get_valid_moves(self, card_id)


## 보드 위 기물의 실제 공격 가능한 사거리 칸 조회 (TargetingRules 위임)
func get_attack_range_cells(card_id: int) -> Array[Vector2i]:
	return _targeting_rules().get_attack_range_cells(self, card_id)


## 규칙 위반 / 행동 불가 사유 설명 (TargetingRules 위임)
func explain_cannot_play_card(player: int, card: CardData, target_r: int, target_c: int) -> String:
	if is_first_turn_card_banned(player, card):
		if first_turn_rule == FIRST_TURN_RULE_ALL_MAGIC_FIRST:
			return "선공 첫 턴에는 마법 카드를 사용할 수 없습니다."
		return "이 턴에는 녹지화를 사용할 수 없습니다."
	return _targeting_rules().explain_cannot_play_card(self, player, card, target_r, target_c)


func explain_cannot_board_action(card_id: int, target_r: int, target_c: int) -> String:
	return _targeting_rules().explain_cannot_board_action(self, card_id, target_r, target_c)


## 보드 위 기물의 공격 가능 칸 조회 (TargetingRules 위임)
func get_valid_attacks(card_id: int) -> Array[Vector2i]:
	return _targeting_rules().get_valid_attacks(self, card_id)


## 전투 예상 결과 계산 (TargetingRules 위임)
func preview_attack_outcome(attacker: CardData, target_r: int, target_c: int) -> Dictionary:
	return _targeting_rules().preview_attack_outcome(self, attacker, target_r, target_c)


## 이동 실행 (일반 이동 — 기동(+n) 패시브 발동 지점)
func move_piece(card_id: int, to_r: int, to_c: int) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	var valid := get_valid_moves(card_id)
	if not valid.has(Vector2i(to_r, to_c)):
		return events

	var found := find_card_on_board(card_id)
	var card: CardData = found["card"]
	var from_r: int = found["r"]
	var from_c: int = found["c"]

	clear_slot(from_r, from_c, card)
	set_card_at(to_r, to_c, card)
	action_taken_this_turn = true

	card.move_chances -= 1
	card.moved_this_turn = true

	if card.category == CardData.Category.UNIT and card.behavior == "archer":
		card.attack_chances = maxi(0, card.attack_chances - 1)
	elif card.category == CardData.Category.UNIT and card.behavior == "spirit":
		card.attack_chances = 0

	var move_payload := {
		"card": card, "from_r": from_r, "from_c": from_c, "to_r": to_r, "to_c": to_c,
	}
	if card.is_train():
		move_payload["axis"] = card.track_axis
	if card.category == CardData.Category.UNIT:
		var host_at := get_building_at(to_r, to_c)
		if host_at != null and host_at.is_tree():
			move_payload["fx_tag"] = "housing_enter"
			move_payload["host_tree_id"] = host_at.id
	events.append(GameEvent.make(GameEvent.Type.MOVE, move_payload))

	# 기동(+n): 유닛이 일반 이동에 성공하면 이번 턴 임시 공격력 +n (턴 종료 시 소멸)
	# - 카드 고유 momentum
	# - (구) 바람 사원 오라 wind_temple_momentum_aura: 턴당 1회 +1
	# - 바람 사원 액티브 부여(momentum_bonus_turn): 턴당 1회 +N
	if card.category == CardData.Category.UNIT:
		var base_mom: int = int(card.meta.get("momentum", 0))
		var wind_mom: int = 0
		if _has_ally_card_with_meta(card.owner, "wind_temple_momentum_aura") and int(card.meta.get("wind_momentum_turn", 0)) != turn_number:
			wind_mom = 1
			card.meta["wind_momentum_turn"] = turn_number
		var bonus_mom: int = 0
		if int(card.meta.get("momentum_bonus_turn", -1)) == turn_number and int(card.meta.get("momentum_bonus_used_turn", -1)) != turn_number:
			bonus_mom = maxi(0, int(card.meta.get("momentum_bonus", 0)))
			card.meta["momentum_bonus_used_turn"] = turn_number
		var mom: int = base_mom + wind_mom + bonus_mom
		if mom > 0:
			card.temp_atk += mom
			events.append(GameEvent.make(GameEvent.Type.BUFF, {
				"card": card, "stat": "atk", "amount": mom, "r": to_r, "c": to_c,
				"momentum": true,
			}))
	_sync_hero_auras()
	events.append_array(_check_capture_victory())
	return events


## 공격 실행
func attack_piece(attacker_id: int, target_r: int, target_c: int) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	var valid := get_valid_attacks(attacker_id)
	if not valid.has(Vector2i(target_r, target_c)):
		return events

	var found := find_card_on_board(attacker_id)
	var attacker: CardData = found["card"]
	var from_r: int = found["r"]
	var from_c: int = found["c"]
	var defender := get_card_at(target_r, target_c)
	if defender == null:
		return events

	attacker.attack_chances -= 1
	action_taken_this_turn = true
	if attacker.category == CardData.Category.UNIT and attacker.behavior == "archer":
		attacker.move_chances = maxi(0, attacker.move_chances - 1)

	var is_effect_dmg := attacker.category == CardData.Category.UNIT and attacker.behavior == "mage"
	var atk_style := "archer" if attacker.behavior == "archer" else ("mage" if attacker.behavior == "mage" else ("train" if attacker.behavior == "train" else "melee"))
	var total_dmg: int = attacker.get_effective_atk()
	attacker.pending_attack_boost = 0
	if defender.category == CardData.Category.BUILDING:
		total_dmg += int(attacker.meta.get("demolition", 0))

	events.append(GameEvent.make(GameEvent.Type.ATTACK, {
		"attacker": attacker, "defender": defender,
		"from_r": from_r, "from_c": from_c, "to_r": target_r, "to_c": target_c,
		"is_effect_damage": is_effect_dmg, "attack_style": atk_style,
		"damage_source": "mage_attack" if is_effect_dmg else "default",
	}))

	events.append_array(_apply_damage(defender, total_dmg, target_r, target_c, is_effect_dmg, attacker, not is_effect_dmg, "mage_attack" if is_effect_dmg else "default"))

	_sync_hero_auras()
	events.append_array(_check_capture_victory())
	return events


## 피해 계산 (전투/효과 피해 + 전투 흡혈 + 사망 트리거)
func _apply_damage(target: CardData, raw_amount: int, r: int, c: int, is_effect_damage: bool, attacker: CardData = null, allow_slaughter: bool = true, damage_source: String = "default", allow_counter: bool = true) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	var dmg: int = maxi(0, raw_amount)
	var def_absorbed: int = 0
	var hp_lost: int = 0

	if is_effect_damage:
		hp_lost = dmg
		target.hp -= hp_lost
	else:
		def_absorbed = mini(target.defense, dmg)
		target.defense -= def_absorbed
		if target.maintenance_def_bonus > 0 and def_absorbed > 0:
			target.maintenance_def_bonus = maxi(0, target.maintenance_def_bonus - def_absorbed)
			target.maintenance_def_broken_turn = turn_number
		hp_lost = dmg - def_absorbed
		target.hp -= hp_lost

	events.append(GameEvent.make(GameEvent.Type.DAMAGE, {
		"card": target, "amount": dmg, "def_absorbed": def_absorbed, "hp_lost": hp_lost,
		"is_effect_damage": is_effect_damage, "damage_source": damage_source, "r": r, "c": c,
		"hp_after": target.hp, "def_after": target.defense,
	}))

	# 장갑 열차 패시브: 실제 피해(DEF 소모 또는 HP 감소)를 받을 때마다 공격자에게 반격한다.
	# 턴당 횟수 제한 없이 발동하되, 반격 피해에서는 allow_counter=false로 재귀 호출해
	# 상대의 반격이 연쇄되어 무한 루프에 빠지는 것을 막는다.
	var actual_damage: int = def_absorbed + hp_lost
	if allow_counter and actual_damage > 0 and attacker != null and attacker != target:
		var counter_amount: int = maxi(0, int(target.meta.get("counter_damage", 0)))
		if counter_amount > 0:
			var attacker_pos := find_card_on_board(attacker.id)
			if not attacker_pos.is_empty():
				events.append_array(_apply_damage(
					attacker, counter_amount, int(attacker_pos["r"]), int(attacker_pos["c"]),
					false, target, false, "counter_damage", false
				))

	# 갈고리 도살자 패시브: 아군 유닛 전투 흡혈
	if not is_effect_damage and hp_lost > 0 and attacker != null and attacker.category == CardData.Category.UNIT:
		if _has_ally_card_with_meta(attacker.owner, "hero_lifesteal") and attacker.hp < attacker.max_hp:
			var a_pos := find_card_on_board(attacker.id)
			if not a_pos.is_empty():
				var before_hp := attacker.hp
				attacker.hp = mini(attacker.max_hp, attacker.hp + hp_lost)
				var healed := attacker.hp - before_hp
				if healed > 0:
					events.append(GameEvent.make(GameEvent.Type.HEAL, {
						"card": attacker, "amount": healed, "r": a_pos["r"], "c": a_pos["c"], "hp_after": attacker.hp,
						"fx_tag": "lifesteal_bite",
					}))

	if target.hp <= 0:
		var killer_owner: int = attacker.owner if attacker != null else (2 if target.owner == 1 else 1)
		events.append_array(_destroy_card_directly(target, r, c, killer_owner, allow_slaughter and not is_effect_damage, attacker))
	return events


## 제물(Tribute): 대상을 반드시 파괴한다.
## 기본적으로 이미 제물로 소모된 대상에는 패시브 제물 소환(귀환 등)이 연쇄 발동하지 않는다.
func execute_tribute(
	target: CardData,
	r: int,
	c: int,
	actor_owner: int,
	forced_fx: String = "",
	allow_passive_tribute_summon: bool = false
) -> Array[GameEvent]:
	return _destroy_card_directly(target, r, c, actor_owner, false, null, {
		"is_tribute": true,
		"forced_fx": forced_fx,
		"allow_passive_tribute_summon": allow_passive_tribute_summon,
	})


## 제물 소환(Tribute Summon):
## 제물(target, 및 선택적 extra_tributes)을 파괴하고 그 칸에 summon_exec를 실행한다.
## 능동 제물 소환은 같은 턴 소유자 내 패시브 제물 소환보다 우선한다.
func execute_tribute_summon(
	tribute_target: CardData,
	r: int,
	c: int,
	summoner_owner: int,
	summon_exec: Callable,
	extra_tributes: Array = [],
	destroy_fx: String = "",
	candidate_id: String = "active_tribute_summon"
) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	for extra in extra_tributes:
		if typeof(extra) == TYPE_DICTIONARY and extra.has("card"):
			var ec: CardData = extra["card"]
			var er: int = int(extra.get("r", -1))
			var ec_col: int = int(extra.get("c", -1))
			if ec != null and er >= 0 and ec_col >= 0:
				events.append_array(execute_tribute(ec, er, ec_col, summoner_owner, "", false))
	var active_cand := {
		"id": candidate_id,
		"owner": summoner_owner,
		"priority": TRIBUTE_PRIORITY_ACTIVE,
		"destroy_fx": destroy_fx,
		"require_empty_cell": false,
		"execute": summon_exec,
	}
	events.append_array(_destroy_card_directly(tribute_target, r, c, summoner_owner, false, null, {
		"is_tribute": true,
		"active_tribute_candidate": active_cand,
		"allow_passive_tribute_summon": true,
	}))
	return events


## 제물 소환 규칙 정리 리졸버:
## 같은 제물을 대상으로 여러 제물 소환 효과가 동시에 발동하면 턴 소유자(current_player)의 효과만 발동한다.
## 동일 플레이어 내에서는 priority(능동 > 카드 패시브 > 필드 패시브)가 높은 1개만 발동한다.
func _resolve_tribute_summon_winner(candidates: Array[Dictionary]) -> Dictionary:
	if candidates.is_empty():
		return {}
	var turn_owner_cands: Array[Dictionary] = []
	for cand in candidates:
		if int(cand.get("owner", 0)) == current_player:
			turn_owner_cands.append(cand)
	var pool: Array[Dictionary] = turn_owner_cands if not turn_owner_cands.is_empty() else candidates
	var best: Dictionary = pool[0]
	var best_prio: int = int(best.get("priority", 0))
	for i in range(1, pool.size()):
		var p: int = int(pool[i].get("priority", 0))
		if p > best_prio:
			best = pool[i]
			best_prio = p
	return best


func _destroy_card_directly(
	target: CardData,
	r: int,
	c: int,
	killer_owner: int,
	is_combat_kill: bool,
	attacker: CardData = null,
	tribute_ctx: Dictionary = {}
) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	# 처치 시 지속 상태이상(천둥 DoT, 이동 불가) 즉시 종료
	target.meta.erase("thunder_dot_turns")
	target.meta.erase("thunder_dot_damage")
	target.immobile_until_turn = 0
	clear_slot(r, c, target)
	graveyard[target.owner].append(target)

	# 1) 제물 소환 후보 수집 & 승자 결정 (DESTROY 연출 태그도 승자 기준으로 정확히 확정)
	var allow_passive: bool = bool(tribute_ctx.get("allow_passive_tribute_summon", true))
	var candidates: Array[Dictionary] = []
	if tribute_ctx.has("active_tribute_candidate"):
		var ac: Variant = tribute_ctx["active_tribute_candidate"]
		if typeof(ac) == TYPE_DICTIONARY:
			candidates.append(ac)
	if allow_passive:
		var ctx := {
			"killer_owner": killer_owner,
			"is_combat_kill": is_combat_kill,
			"attacker": attacker,
			"is_tribute": bool(tribute_ctx.get("is_tribute", false)),
		}
		for mod in _race_modules():
			mod.collect_tribute_summon_candidates(self, target, r, c, ctx, candidates)

	# 철거열차 패시브: 적 건물 파괴 시 추가 이동기회 +1 (잔해 소환 후보와 독립)
	var demolition_move_bonus_events: Array[GameEvent] = []
	if is_combat_kill and target.category == CardData.Category.BUILDING \
		and attacker != null and target.owner != attacker.owner \
		and int(attacker.meta.get("bonus_move_on_building_destroy", 0)) > 0:
		var atk_pos := find_card_on_board(attacker.id)
		if not atk_pos.is_empty():
			var move_bonus: int = maxi(0, int(attacker.meta.get("bonus_move_on_building_destroy", 0)))
			attacker.move_chances += move_bonus
			demolition_move_bonus_events.append(GameEvent.make(GameEvent.Type.BUFF, {
				"card": attacker, "stat": "move", "amount": move_bonus,
				"r": int(atk_pos["r"]), "c": int(atk_pos["c"]),
			}))

	# 쌍날 전사 패시브: 전투 처치 시 공격기회 +N (턴당 최대 1회 발동)
	var kill_atk_bonus_events: Array[GameEvent] = []
	if is_combat_kill and attacker != null and target.owner != attacker.owner \
		and int(attacker.meta.get("on_kill_gain_attack_chance", 0)) > 0 \
		and int(attacker.meta.get("on_kill_attack_used_turn", -1)) != turn_number:
		var atk_pos2 := find_card_on_board(attacker.id)
		if not atk_pos2.is_empty():
			attacker.meta["on_kill_attack_used_turn"] = turn_number
			var atk_bonus: int = maxi(0, int(attacker.meta.get("on_kill_gain_attack_chance", 0)))
			attacker.attack_chances += atk_bonus
			kill_atk_bonus_events.append(GameEvent.make(GameEvent.Type.BUFF, {
				"card": attacker, "stat": "attack_chances", "amount": atk_bonus,
				"source": "double_blade_kill",
				"r": int(atk_pos2["r"]), "c": int(atk_pos2["c"]),
			}))

	# 빈 칸이 필요한 패시브 후보는 현재 칸 상태 기준으로 필터링
	var eligible_cands: Array[Dictionary] = []
	var cell_empty_now := is_cell_empty(r, c)
	for cand in candidates:
		if bool(cand.get("require_empty_cell", true)) and not cell_empty_now:
			continue
		eligible_cands.append(cand)

	var winner_cand := _resolve_tribute_summon_winner(eligible_cands)

	var is_dwarf_bldg_smash: bool = target.category == CardData.Category.BUILDING and not target.is_debris() \
		and (str(races.get(killer_owner, "")) == "rail_dwarf" or (attacker != null and attacker.race == "rail_dwarf"))
	var destroy_fx: String = str(tribute_ctx.get("forced_fx", ""))
	if destroy_fx.is_empty():
		var win_fx: String = str(winner_cand.get("destroy_fx", ""))
		if not win_fx.is_empty():
			destroy_fx = win_fx
		elif target.is_debris() and bool(tribute_ctx.get("is_tribute", false)):
			destroy_fx = "debris_salvage"
		elif is_dwarf_bldg_smash:
			destroy_fx = "dwarf_hammer_smash"
	events.append(GameEvent.make(GameEvent.Type.DESTROY, {"card": target, "r": r, "c": c, "fx_tag": destroy_fx}))
	if not demolition_move_bonus_events.is_empty():
		events.append_array(demolition_move_bonus_events)
	if not kill_atk_bonus_events.is_empty():
		events.append_array(kill_atk_bonus_events)

	# 2) 공존 붕괴: 건물이 파괴되면 수용되어 있던 내부 유닛도 함께 파괴
	if target.category == CardData.Category.BUILDING:
		var housed_unit := get_unit_at(r, c)
		if housed_unit != null:
			events.append_array(_destroy_card_directly(housed_unit, r, c, killer_owner, false, null))

	# 3) 덫 반격: 전투 처치 시 공격자 동반 처치 (도살 미발동)
	if is_combat_kill and bool(target.meta.get("trap_retaliation_kill", false)) and attacker != null:
		var a_pos := find_card_on_board(attacker.id)
		if not a_pos.is_empty():
			events.append_array(_destroy_card_directly(attacker, a_pos["r"], a_pos["c"], target.owner, false, null))

	# 4) 제물 소환 실행 (경합 승자 1개만 발동 → 패배한 후보는 횟수·비용 미소모!)
	if not winner_cand.is_empty():
		var need_empty: bool = bool(winner_cand.get("require_empty_cell", true))
		if (not need_empty) or is_cell_empty(r, c):
			var exec_fn: Variant = winner_cand.get("execute", null)
			if exec_fn is Callable and (exec_fn as Callable).is_valid():
				var summon_evs: Array = (exec_fn as Callable).call(self, r, c)
				for ev in summon_evs:
					events.append(ev)

	_sync_hero_auras()
	return events


## ---------------- 액티브 효과 & 영웅 프로모션 ----------------

func _count_ally_cards_by_name(player: int, card_name: String) -> int:
	var cnt := 0
	for r in ROWS:
		for c in COLS:
			for card in get_cards_at(r, c):
				if card.owner == player and card.name == card_name:
					cnt += 1
	return cnt


func get_active_specs(card_id: int) -> Array[Dictionary]:
	return _targeting_rules().get_active_specs(self, card_id)


## 사용 불가 카드까지 포함한 전체 액티브 목록 (읽기 전용 조회).
## 정의의 condition/targets/effect/destructive + enabled/reason/cost_text를 반환한다.
func get_all_active_specs(card_id: int) -> Array[Dictionary]:
	return _targeting_rules().get_all_active_specs(self, card_id)


func get_active_targets(card_id: int, active_id: String, step: int = 1) -> Array[Vector2i]:
	return _targeting_rules().get_active_targets(self, card_id, active_id, step)


func get_graveyard_trains(player: int) -> Array[CardData]:
	var trains: Array[CardData] = []
	var gy: Array = graveyard[player]
	for i in range(gy.size() - 1, -1, -1):
		var c: CardData = gy[i]
		if c.is_train():
			trains.append(c)
	return trains


func _find_graveyard_train(player: int, preferred_card_id: int = -1) -> CardData:
	var gy: Array = graveyard[player]
	if preferred_card_id >= 0:
		for i in range(gy.size() - 1, -1, -1):
			var c: CardData = gy[i]
			if c.id == preferred_card_id and c.is_train():
				return c
		return null
	for i in range(gy.size() - 1, -1, -1):
		var c: CardData = gy[i]
		if c.is_train():
			return c
	return null


func execute_active(
	card_id: int,
	active_id: String,
	t1: Vector2i = Vector2i(-1, -1),
	t2: Vector2i = Vector2i(-1, -1),
	extra_card_id: int = -1
) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	var found := find_card_on_board(card_id)
	if found.is_empty():
		return events
	var card: CardData = found["card"]
	var r: int = found["r"]
	var c: int = found["c"]

	match active_id:
		"unboard":
			var co_mode := get_coexist_mode(r, c)
			if co_mode == "" or not get_active_targets(card_id, "unboard", 1).has(t1):
				return events
			var crew := get_unit_at(r, c)
			if crew == null:
				return events
			clear_slot(r, c, crew)
			set_card_at(t1.x, t1.y, crew)
			action_taken_this_turn = true
			crew.move_chances = 0
			crew.unboarded_turn = turn_number
			events.append(GameEvent.make(GameEvent.Type.MOVE, {"card": crew, "from_r": r, "from_c": c, "to_r": t1.x, "to_c": t1.y}))

		"promote":
			var hero := CardData.create_hero(card.race, _alloc_id(), card.owner)
			if hero == null or bool(hero_promoted.get(card.owner, false)):
				return events
			hero_promoted[card.owner] = true
			action_taken_this_turn = true
			var promote_fn := func(eng: GameEngine, tr: int, tc: int) -> Array[GameEvent]:
				hero.summoned_turn = eng.turn_number
				hero.hero_summon_lock_turn = eng.turn_number
				eng._grant_basic_actions(hero)
				eng.set_card_at(tr, tc, hero)
				return [GameEvent.make(GameEvent.Type.PROMOTE, {"player": card.owner, "card": hero, "r": tr, "c": tc})]
			events.append_array(execute_tribute_summon(card, r, c, card.owner, promote_fn, [], "", "promote"))

		_:
			for mod in _race_modules():
				var res: Dictionary = mod.execute_active(self, card, r, c, active_id, t1, t2, extra_card_id)
				if bool(res.get("handled", false)):
					var mod_events: Array = res.get("events", [])
					if not mod_events.is_empty():
						action_taken_this_turn = true
					events.append_array(mod_events)
					break

	_sync_hero_auras()
	events.append_array(_check_capture_victory())
	return events


func _make_capture_event() -> GameEvent:
	var scores := get_capture_scores()
	return GameEvent.make(GameEvent.Type.CAPTURE_UPDATE, {"p1": scores[1], "p2": scores[2], "goal": WIN_CAPTURE_COUNT})


func _check_capture_victory() -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	var scores := get_capture_scores()
	events.append(_make_capture_event())

	if scores[1] >= WIN_CAPTURE_COUNT:
		winner = 1
		is_game_over = true
		events.append(GameEvent.make(GameEvent.Type.GAME_OVER, {"winner": 1, "reason": "capture"}))
	elif scores[2] >= WIN_CAPTURE_COUNT:
		winner = 2
		is_game_over = true
		events.append(GameEvent.make(GameEvent.Type.GAME_OVER, {"winner": 2, "reason": "capture"}))
	return events


## 항복: 상대 항복 시 승리
func surrender(player: int) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	if is_game_over or (player != 1 and player != 2):
		return events
	var opponent := 2 if player == 1 else 1
	winner = opponent
	is_game_over = true
	_clear_all_action_chances()
	events.append(GameEvent.make(GameEvent.Type.GAME_OVER, {
		"winner": opponent, "reason": "surrender", "surrendered_player": player,
	}))
	return events


## 연결 끊김(탈주) 부전승: 상대 연결 종료 시 남은 플레이어 승리
func forfeit_by_disconnect(disconnected_player: int) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	if is_game_over or (disconnected_player != 1 and disconnected_player != 2):
		return events
	var opponent := 2 if disconnected_player == 1 else 1
	winner = opponent
	is_game_over = true
	_clear_all_action_chances()
	events.append(GameEvent.make(GameEvent.Type.GAME_OVER, {
		"winner": opponent, "reason": "opponent_disconnected", "disconnected_player": disconnected_player,
	}))
	return events


## 턴 종료
func end_turn() -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	if is_game_over:
		return events

	# 턴 종료 틱 1) 고기 신선도 및 포만감 틱 (모든 플레이어 턴 종료마다 1틱)
	for r in ROWS:
		for c in COLS:
			var meat_b := get_building_at(r, c)
			if meat_b != null and meat_b.is_meat():
				meat_b.hp -= 1
				if meat_b.hp <= 0:
					var m_killer: int = 2 if meat_b.owner == 1 else 1
					events.append_array(_destroy_card_directly(meat_b, r, c, m_killer, false, null))
				else:
					events.append(GameEvent.make(GameEvent.Type.BUFF, {
						"card": meat_b, "stat": "freshness", "amount": -1, "r": r, "c": c,
					}))
			var sat_u := get_unit_at(r, c)
			if sat_u != null and (sat_u.satiety_atk + sat_u.satiety_hp) > 0:
				if sat_u.satiety_hp > 0:
					sat_u.satiety_hp -= 1
					sat_u.max_hp = maxi(1, sat_u.max_hp - 1)
					sat_u.hp = maxi(0, sat_u.hp - 1)
					sat_u.hp = mini(sat_u.hp, sat_u.max_hp)
					events.append(GameEvent.make(GameEvent.Type.BUFF, {
						"card": sat_u, "stat": "satiety_hp", "amount": -1, "r": r, "c": c,
					}))
					if sat_u.hp <= 0:
						events.append_array(_destroy_card_directly(sat_u, r, c, sat_u.owner, false, null))
				elif sat_u.satiety_atk > 0:
					sat_u.satiety_atk -= 1
					sat_u.atk = maxi(0, sat_u.atk - 1)
					events.append(GameEvent.make(GameEvent.Type.BUFF, {
						"card": sat_u, "stat": "satiety_atk", "amount": -1, "r": r, "c": c,
					}))

	# 턴 종료 틱 2) 천둥 DoT (매 턴 종료 시 마법 피해 1, 대상 처치 시 종료)
	for r in ROWS:
		for c in COLS:
			var cards_here := get_cards_at(r, c)
			for t in cards_here:
				if get_building_at(r, c) != t and get_unit_at(r, c) != t:
					continue
				var ticks: int = int(t.meta.get("thunder_dot_turns", 0))
				if ticks <= 0:
					continue
				var dot_dmg: int = maxi(1, int(t.meta.get("thunder_dot_damage", 1)))
				events.append_array(_apply_damage(t, dot_dmg, r, c, true, null, false, "thunder_strike"))
				# 피해로 처치되었으면 _destroy_card_directly에서 효과 종료됨; 생존 시 잔여 턴 감소
				if get_building_at(r, c) == t or get_unit_at(r, c) == t:
					var left := ticks - 1
					if left > 0:
						t.meta["thunder_dot_turns"] = left
					else:
						t.meta.erase("thunder_dot_turns")
						t.meta.erase("thunder_dot_damage")
						events.append(GameEvent.make(GameEvent.Type.BUFF, {"card": t, "stat": "thunder_dot", "amount": 0, "r": r, "c": c, "expired": true}))
	# 이동불가(바람 정령) 만료 체크: 모든 플레이어 턴 종료 기준, turn_number >= immobile_until_turn 이면 해제
	for r in ROWS:
		for c in COLS:
			for t2 in get_cards_at(r, c):
				var imm_until: int = int(t2.immobile_until_turn)
				if imm_until > 0 and turn_number >= imm_until:
					t2.immobile_until_turn = 0
					events.append(GameEvent.make(GameEvent.Type.BUFF, {"card": t2, "stat": "immobile", "amount": 0, "r": r, "c": c, "expired": true}))

	_sync_hero_auras()
	events.append_array(_check_capture_victory())
	if is_game_over:
		return events

	_clear_all_action_chances()

	if exhaustion_final_turn:
		var scores := get_reckoning_scores()
		is_game_over = true
		winner = 1 if scores[1] > scores[2] else (2 if scores[2] > scores[1] else -1)
		events.append(GameEvent.make(GameEvent.Type.GAME_OVER, {
			"winner": winner, "reason": "deck_exhausted", "p1": scores[1], "p2": scores[2],
		}))
		return events

	if forced_reckoning_final_turn:
		var scores := get_reckoning_scores()
		is_game_over = true
		winner = 1 if scores[1] > scores[2] else (2 if scores[2] > scores[1] else -1)
		events.append(GameEvent.make(GameEvent.Type.GAME_OVER, {
			"winner": winner, "reason": "forced_reckoning", "p1": scores[1], "p2": scores[2],
			"requester": forced_reckoning_requester,
		}))
		return events

	if can_request_forced_reckoning():
		forced_reckoning_final_turn = true
		forced_reckoning_requester = current_player
		events.append(GameEvent.make(GameEvent.Type.LOG, {
			"player": current_player,
			"kind": "forced_reckoning_request",
			"text": "P%d 강제계가 신청 (데드 드로우)" % current_player,
		}))

	action_taken_this_turn = false
	turn_number += 1
	current_player = 2 if current_player == 1 else 1

	# 폭주 열차 패시브: 매 아군 턴 시작 시 모든 아군 열차 속력 +1
	var speed_aura: int = 0
	for r in ROWS:
		for c in COLS:
			for h in get_cards_at(r, c):
				if h.owner == current_player and int(h.meta.get("hero_train_speed_aura", 0)) > 0:
					speed_aura += int(h.meta["hero_train_speed_aura"])
	if speed_aura > 0:
		for r in ROWS:
			for c in COLS:
				var u := get_unit_at(r, c)
				if u != null and u.owner == current_player and u.is_train() and _can_receive_stat_buff(u):
					u.speed += speed_aura
					events.append(GameEvent.make(GameEvent.Type.BUFF, {"card": u, "stat": "speed", "amount": speed_aura, "r": r, "c": c}))

	# 태세 오라 동기화 (가로 노선 정비기지 DEF+1 리필 및 세로 노선 급유기지 ATK+1)
	_sync_hero_auras()

	# 소유자 턴 시작마다 미완성 나무 1단계 성장 (씨앗 -> 묘목 -> 고목)
	for r in ROWS:
		for c in COLS:
			var b := get_building_at(r, c)
			if b != null and b.owner == current_player and b.is_tree() and int(b.meta.get("tree_stage", 1)) < 3:
				var next_stage := int(b.meta.get("tree_stage", 1)) + 1
				b.set_tree_stage(next_stage)
				events.append(GameEvent.make(GameEvent.Type.GROW, {"card": b, "stage": next_stage, "r": r, "c": c}))

	# 엔트로드 패시브(make it green): 아군 턴 시작 시 같은 행의 모든 빈 칸에 1단계 씨앗 소환
	for r in ROWS:
		var has_seed_lord := false
		for c in COLS:
			for occ in get_cards_at(r, c):
				if occ.owner == current_player and bool(occ.meta.get("forest_seed_passive", false)):
					has_seed_lord = true
					break
			if has_seed_lord:
				break
		if has_seed_lord:
			for c in COLS:
				if is_cell_empty(r, c):
					var seed_tree := CardData.create_plain_tree(_alloc_id(), current_player, 1)
					set_card_at(r, c, seed_tree)
					events.append(GameEvent.make(GameEvent.Type.SUMMON, {
						"player": current_player,
						"card": seed_tree,
						"r": r,
						"c": c,
						"source": "make_it_green",
						"is_tree_seed": true,
					}))

	# 새 턴 소유자 기물 기본행동력 지급 + 태양 사원 턴 시작 광선 대기열 수집
	pending_turn_start_beams.clear()
	for r in ROWS:
		for c in COLS:
			for card in get_cards_at(r, c):
				if card.owner == current_player:
					_grant_basic_actions(card)
					if card.meta.has("sun_temple_beam"):
						pending_turn_start_beams.append(card.id)

	phase = Phase.PLAY if get_player_total_deck_count(current_player) == 0 else Phase.DRAW
	events.append(GameEvent.make(GameEvent.Type.TURN_START, {
		"player": current_player,
		"turn": turn_number,
		"forced_reckoning_final_turn": forced_reckoning_final_turn,
	}))
	events.append(GameEvent.make(GameEvent.Type.PHASE_CHANGE, {"player": current_player, "phase": phase}))
	return events


## 범용 평가 AI 턴 실행 (AIPlayer.gd 위임 — P1/P2 및 하/중/상 난이도 지원)
func run_ai_turn(player: int = 2, difficulty: String = "normal") -> Array[GameEvent]:
	var ai := load("res://scripts/core/AIPlayer.gd") as GDScript
	return ai.run_turn(self, player, difficulty)
