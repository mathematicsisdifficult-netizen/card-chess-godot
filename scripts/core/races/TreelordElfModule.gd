class_name TreelordElfModule
extends "res://scripts/core/races/RaceModule.gd"

## 트리로드 엘프 전용 기믹 모듈
## - 액티브: 바람의 사제(정령 소환), 숲의 사제(씨앗 심기), 태양의 사제(태양 펄스),
##           바람 사원(추가 이동 +1), 숲의 사원(적 귀환 부여), 엔트로드(엔트 소환)
## - 패시브: 바람 사원(기동+1 오라), 숲의 사원(아군 유닛 귀환 오라), 태양 사원(턴 시작 광선)
## - 마법: 녹지화(tree_row), 천둥(damage 2), 태양풍(solar_wind)


func get_race_id() -> String:
	return "treelord_elf"


func _has_sun_pulse_target(engine: GameEngine, card: CardData, r: int, c: int) -> bool:
	for d in GameEngine.DIR_4:
		var nr: int = r + d.x
		var nc: int = c + d.y
		if not engine.in_bounds(nr, nc):
			continue
		for t in engine.get_cards_at(nr, nc):
			if t.owner != card.owner:
				return true
			if t.hp < t.max_hp:
				return true
	return false


func collect_active_specs(
	engine: GameEngine,
	card: CardData,
	r: int,
	c: int,
	has_full_action: bool,
	specs: Array[Dictionary]
) -> void:
	# 사제 3종 (행동력 1 소모, 턴당 1회)
	if card.meta.has("priest_spirit_summon") and not card.active_used_this_turn and has_full_action:
		if not engine.get_active_targets(card.id, "priest_spirit_summon", 1).is_empty():
			specs.append({"id": "priest_spirit_summon", "label": "정령 소환(0/2)", "steps": 1})

	if card.meta.has("priest_plant_seed") and not card.active_used_this_turn and has_full_action:
		if not engine.get_active_targets(card.id, "priest_plant_seed", 1).is_empty():
			specs.append({"id": "priest_plant_seed", "label": "씨앗 심기(나무)", "steps": 1})

	if card.meta.has("priest_sun_pulse") and not card.active_used_this_turn and has_full_action:
		if _has_sun_pulse_target(engine, card, r, c):
			specs.append({"id": "priest_sun_pulse", "label": "태양 펄스(4방 ±1)", "steps": 0})

	# 사원 액티브 (무비용, 턴당 1회)
	if card.meta.has("temple_momentum_grant") and not card.active_used_this_turn:
		if not engine.get_active_targets(card.id, "temple_momentum_grant", 1).is_empty():
			var m_label: String = str(card.meta["temple_momentum_grant"].get("label", "기동+1 부여"))
			specs.append({"id": "temple_momentum_grant", "label": m_label, "steps": 1})

	if card.meta.has("temple_enemy_return_grant") and not card.active_used_this_turn:
		if not engine.get_active_targets(card.id, "temple_enemy_return_grant", 1).is_empty():
			specs.append({"id": "temple_enemy_return_grant", "label": "귀환 부여(적)", "steps": 1})

	# 바람 정령: 자신을 제물로 현재 HP n만큼 적을 n턴 동안 이동 불가 상태로 만듦 (HP 1일 때는 발동 불가)
	if (card.meta.has("spirit_sacrifice") or bool(card.meta.get("is_wind_spirit", false))) and not card.active_used_this_turn and card.hp > 1:
		if not engine.get_active_targets(card.id, "spirit_sacrifice", 1).is_empty():
			specs.append({"id": "spirit_sacrifice", "label": "희생(%d턴 이동불가)" % card.hp, "steps": 1})

	# 엔트로드: 움직여라 (열 전체 아군 3단계 고목 -> 엔트 변환, 행동력 1 소모)
	if card.meta.has("entwine_column") and not card.active_used_this_turn and has_full_action:
		if not engine.get_active_targets(card.id, "entwine_column", 1).is_empty():
			var e_label: String = str(card.meta["entwine_column"].get("label", "움직여라"))
			specs.append({"id": "entwine_column", "label": e_label, "steps": 1})


func get_active_targets(
	engine: GameEngine,
	card: CardData,
	r: int,
	c: int,
	active_id: String,
	_step: int
) -> Dictionary:
	var cells: Array[Vector2i] = []
	match active_id:
		"priest_spirit_summon":
			# 바람 정령 최대 소환 수 = 아군 바람의 사제 수
			var priest_count := 0
			var spirit_count := 0
			for tr in GameEngine.ROWS:
				for tc in GameEngine.COLS:
					for occ in engine.get_cards_at(tr, tc):
						if occ.owner == card.owner and occ.meta.has("priest_spirit_summon"):
							priest_count += 1
						if occ.owner == card.owner and bool(occ.meta.get("is_wind_spirit", false)):
							spirit_count += 1
			if spirit_count >= priest_count:
				return {"handled": true, "cells": cells}
			for d in GameEngine.DIR_8:
				var nr: int = r + d.x
				var nc: int = c + d.y
				if not engine.in_bounds(nr, nc) or engine.get_unit_at(nr, nc) != null:
					continue
				var b := engine.get_building_at(nr, nc)
				if b == null or (b.owner == card.owner and b.allows_unit_coexist()):
					cells.append(Vector2i(nr, nc))
			return {"handled": true, "cells": cells}

		"priest_plant_seed":
			for d in GameEngine.DIR_8:
				var nr: int = r + d.x
				var nc: int = c + d.y
				if engine.is_cell_empty(nr, nc):
					cells.append(Vector2i(nr, nc))
			return {"handled": true, "cells": cells}

		"temple_momentum_grant":
			for tr in GameEngine.ROWS:
				for tc in GameEngine.COLS:
					var u := engine.get_unit_at(tr, tc)
					if u != null and u.owner == card.owner and engine._can_receive_stat_buff(u):
						cells.append(Vector2i(tr, tc))
			return {"handled": true, "cells": cells}

		"temple_enemy_return_grant":
			for tr in GameEngine.ROWS:
				for tc in GameEngine.COLS:
					var t := engine.get_card_at(tr, tc)
					if t != null and t.owner != card.owner and int(t.meta.get("return_for_owner", 0)) == 0:
						cells.append(Vector2i(tr, tc))
			return {"handled": true, "cells": cells}

		"spirit_sacrifice":
			if card.hp <= 1:
				return {"handled": true, "cells": cells}
			for d in GameEngine.DIR_8:
				var nr: int = r + d.x
				var nc: int = c + d.y
				if not engine.in_bounds(nr, nc):
					continue
				var t := engine.get_card_at(nr, nc)
				if t != null and t.owner != card.owner:
					cells.append(Vector2i(nr, nc))
			return {"handled": true, "cells": cells}

		"entwine_column":
			for tc in GameEngine.COLS:
				for tr in GameEngine.ROWS:
					var b := engine.get_building_at(tr, tc)
					if b != null and b.owner == card.owner and b.is_tree() and int(b.meta.get("tree_stage", 1)) >= 3 and engine.get_unit_at(tr, tc) == null:
						cells.append(Vector2i(tr, tc))
						break
			return {"handled": true, "cells": cells}

	return {"handled": false}


func execute_active(
	engine: GameEngine,
	card: CardData,
	r: int,
	c: int,
	active_id: String,
	t1: Vector2i,
	_t2: Vector2i,
	_extra_card_id: int = -1
) -> Dictionary:
	var events: Array[GameEvent] = []
	match active_id:
		"priest_spirit_summon":
			if card.active_used_this_turn or card.move_chances < 1 or card.attack_chances < 1 or not engine.get_active_targets(card.id, active_id, 1).has(t1):
				return {"handled": true, "events": events}
			# 최대 소환 수 재검증: 바람 정령 수 < 바람의 사제 수
			var priest_count2 := 0
			var spirit_count2 := 0
			for tr2 in GameEngine.ROWS:
				for tc2 in GameEngine.COLS:
					for occ2 in engine.get_cards_at(tr2, tc2):
						if occ2.owner == card.owner and occ2.meta.has("priest_spirit_summon"):
							priest_count2 += 1
						if occ2.owner == card.owner and bool(occ2.meta.get("is_wind_spirit", false)):
							spirit_count2 += 1
			if spirit_count2 >= priest_count2:
				return {"handled": true, "events": events}
			card.active_used_this_turn = true
			card.move_chances -= 1
			card.attack_chances -= 1
			var spirit := CardData.create_wind_spirit(engine._alloc_id(), card.owner)
			spirit.summoned_turn = engine.turn_number
			spirit.move_chances = 0
			spirit.attack_chances = 0
			spirit.meta["summon_move_lock_turn"] = engine.turn_number
			engine.set_card_at(t1.x, t1.y, spirit)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": card.owner, "card": spirit, "r": t1.x, "c": t1.y, "fx_tag": "wind_spirit_summon"}))
			return {"handled": true, "events": events}

		"priest_plant_seed":
			if card.active_used_this_turn or card.move_chances < 1 or card.attack_chances < 1 or not engine.get_active_targets(card.id, active_id, 1).has(t1):
				return {"handled": true, "events": events}
			card.active_used_this_turn = true
			card.move_chances -= 1
			card.attack_chances -= 1
			var tree := CardData.create_plain_tree(engine._alloc_id(), card.owner, 1)
			engine.set_card_at(t1.x, t1.y, tree)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": card.owner, "card": tree, "r": t1.x, "c": t1.y, "fx_tag": "seed_plant"}))
			return {"handled": true, "events": events}

		"priest_sun_pulse":
			if card.active_used_this_turn or card.move_chances < 1 or card.attack_chances < 1 or not _has_sun_pulse_target(engine, card, r, c):
				return {"handled": true, "events": events}
			card.active_used_this_turn = true
			card.move_chances -= 1
			card.attack_chances -= 1
			var pulse_meta: Dictionary = card.meta.get("priest_sun_pulse", {})
			var dmg_val: int = int(pulse_meta.get("damage", 1))
			var heal_val: int = int(pulse_meta.get("heal", 1))
			events.append(GameEvent.make(GameEvent.Type.SPELL_CAST, {
				"player": card.owner, "card": card, "target_r": r, "target_c": c,
				"spell_kind": "sun_pulse", "fx_tag": "sun_pulse",
			}))
			for d in GameEngine.DIR_4:
				var nr: int = r + d.x
				var nc: int = c + d.y
				if not engine.in_bounds(nr, nc):
					continue
				var cards_here := engine.get_cards_at(nr, nc)
				for t in cards_here:
					if engine.get_building_at(nr, nc) != t and engine.get_unit_at(nr, nc) != t:
						continue
					if t.owner != card.owner:
						events.append_array(engine._apply_damage(t, dmg_val, nr, nc, true, card, false, "sun_pulse"))
					elif t.hp < t.max_hp:
						var before_hp := t.hp
						t.hp = mini(t.max_hp, t.hp + heal_val)
						events.append(GameEvent.make(GameEvent.Type.HEAL, {
							"card": t, "amount": t.hp - before_hp, "r": nr, "c": nc, "hp_after": t.hp, "fx_tag": "sun_heal",
						}))
			return {"handled": true, "events": events}

		"temple_momentum_grant":
			if card.active_used_this_turn or not engine.get_active_targets(card.id, active_id, 1).has(t1):
				return {"handled": true, "events": events}
			var u := engine.get_unit_at(t1.x, t1.y)
			if u == null or u.owner != card.owner or not engine._can_receive_stat_buff(u):
				return {"handled": true, "events": events}
			card.active_used_this_turn = true
			var val: int = maxi(1, int(card.meta.get("temple_momentum_grant", {}).get("value", 1)))
			u.meta["momentum_bonus"] = maxi(int(u.meta.get("momentum_bonus", 0)), val)
			u.meta["momentum_bonus_turn"] = engine.turn_number
			u.meta.erase("momentum_bonus_used_turn")
			events.append(GameEvent.make(GameEvent.Type.BUFF, {"card": u, "stat": "momentum", "amount": val, "r": t1.x, "c": t1.y}))
			return {"handled": true, "events": events}

		"temple_enemy_return_grant":
			if card.active_used_this_turn or not engine.get_active_targets(card.id, active_id, 1).has(t1):
				return {"handled": true, "events": events}
			var target := engine.get_card_at(t1.x, t1.y)
			if target == null or target.owner == card.owner or int(target.meta.get("return_for_owner", 0)) != 0:
				return {"handled": true, "events": events}
			card.active_used_this_turn = true
			target.meta["return_for_owner"] = card.owner
			events.append(GameEvent.make(GameEvent.Type.BUFF, {"card": target, "stat": "enemy_return", "amount": 1, "r": t1.x, "c": t1.y}))
			return {"handled": true, "events": events}

		"spirit_sacrifice":
			if card.active_used_this_turn or card.hp <= 1 or not engine.get_active_targets(card.id, active_id, 1).has(t1):
				return {"handled": true, "events": events}
			var target := engine.get_card_at(t1.x, t1.y)
			if target == null or target.owner == card.owner:
				return {"handled": true, "events": events}
			var turns: int = card.hp
			var spirit_owner: int = card.owner
			card.active_used_this_turn = true
			events.append(GameEvent.make(GameEvent.Type.SPELL_CAST, {
				"player": spirit_owner, "card": card,
				"from_r": r, "from_c": c, "target_r": t1.x, "target_c": t1.y,
				"spell_kind": "root", "fx_tag": "spirit_sacrifice",
			}))
			events.append_array(engine.execute_tribute(card, r, c, spirit_owner))
			var until_turn: int = engine.turn_number + turns - 1
			target.immobile_until_turn = maxi(int(target.immobile_until_turn), until_turn)
			events.append(GameEvent.make(GameEvent.Type.BUFF, {
				"card": target, "stat": "immobile", "amount": turns, "r": t1.x, "c": t1.y, "until_turn": until_turn,
			}))
			return {"handled": true, "events": events}

		"entwine_column":
			if card.active_used_this_turn or card.move_chances < 1 or card.attack_chances < 1 or not engine.get_active_targets(card.id, active_id, 1).has(t1):
				return {"handled": true, "events": events}
			card.active_used_this_turn = true
			card.move_chances -= 1
			card.attack_chances -= 1
			var target_col: int = t1.y
			var first_ent := true
			for tr in GameEngine.ROWS:
				var b := engine.get_building_at(tr, target_col)
				if b != null and b.owner == card.owner and b.is_tree() and int(b.meta.get("tree_stage", 1)) >= 3 and engine.get_unit_at(tr, target_col) == null:
					var ent := CardData.create_ent(engine._alloc_id(), card.owner, b)
					var summoner_owner: int = card.owner
					var trigger_wave: bool = first_ent
					first_ent = false
					var ent_fn := func(eng: GameEngine, er: int, ec: int) -> Array[GameEvent]:
						eng._grant_basic_actions(ent)
						eng.set_card_at(er, ec, ent)
						return [GameEvent.make(GameEvent.Type.SUMMON, {"player": summoner_owner, "card": ent, "r": er, "c": ec, "fx_tag": "ent_summon", "emerald_wave": trigger_wave})]
					events.append_array(engine.execute_tribute_summon(b, tr, target_col, summoner_owner, ent_fn, [], "", "ent_summon"))
			return {"handled": true, "events": events}

	return {"handled": false}


func execute_spell(
	engine: GameEngine,
	player: int,
	card: CardData,
	kind: String,
	_target_r: int,
	_target_c: int,
	_second_r: int,
	_second_c: int
) -> Dictionary:
	var events: Array[GameEvent] = []
	match kind:
		"solar_wind":
			var dmg_val: int = int(card.meta.get("damage", 1))
			var heal_val: int = int(card.meta.get("heal", 1))
			for tr in GameEngine.ROWS:
				for tc in GameEngine.COLS:
					var u := engine.get_unit_at(tr, tc)
					if u == null:
						continue
					if u.owner == player:
						if u.hp < u.max_hp:
							var before_hp := u.hp
							u.hp = mini(u.max_hp, u.hp + heal_val)
							events.append(GameEvent.make(GameEvent.Type.HEAL, {
								"card": u, "amount": u.hp - before_hp, "r": tr, "c": tc, "hp_after": u.hp, "fx_tag": "sun_heal",
							}))
					else:
						events.append_array(engine._apply_damage(u, dmg_val, tr, tc, true, null, false, "solar_wind"))
			return {"handled": true, "events": events}

	return {"handled": false}


func collect_tribute_summon_candidates(
	engine: GameEngine,
	target: CardData,
	_r: int,
	_c: int,
	context: Dictionary,
	candidates: Array[Dictionary]
) -> void:
	var attacker: CardData = context.get("attacker", null)

	# 1) 처치 시 귀환(return_on_kill): 처치한 대상을 제물로 씨앗 나무를 제물 소환
	if attacker != null and bool(attacker.meta.get("return_on_kill", false)):
		var atk_owner: int = attacker.owner
		candidates.append({
			"id": "return_on_kill",
			"owner": atk_owner,
			"priority": GameEngine.TRIBUTE_PRIORITY_CARD_PASSIVE,
			"destroy_fx": "",
			"require_empty_cell": true,
			"execute": func(eng: GameEngine, tr: int, tc: int) -> Array[GameEvent]:
				var tree := CardData.create_plain_tree(eng._alloc_id(), atk_owner, 1)
				eng.set_card_at(tr, tc, tree)
				return [GameEvent.make(GameEvent.Type.SUMMON, {"player": atk_owner, "card": tree, "r": tr, "c": tc, "fx_tag": "return_tree"})],
		})

	# 2) 귀환(return) 또는 숲의 사원 패시브(모든 아군 유닛 귀환): 파괴된 자신을 제물로 씨앗 나무 소환
	var has_card_return := bool(target.meta.get("return", false))
	var has_temple_return := (not has_card_return) and target.category == CardData.Category.UNIT \
		and engine._has_ally_card_with_meta(target.owner, "forest_temple_return_aura")
	if has_card_return or has_temple_return:
		var t_owner: int = target.owner
		var prio: int = GameEngine.TRIBUTE_PRIORITY_CARD_PASSIVE if has_card_return else GameEngine.TRIBUTE_PRIORITY_FIELD_PASSIVE
		candidates.append({
			"id": "return_target" if has_card_return else "forest_temple_return",
			"owner": t_owner,
			"priority": prio,
			"destroy_fx": "",
			"require_empty_cell": true,
			"execute": func(eng: GameEngine, tr: int, tc: int) -> Array[GameEvent]:
				var tree := CardData.create_plain_tree(eng._alloc_id(), t_owner, 1)
				eng.set_card_at(tr, tc, tree)
				return [GameEvent.make(GameEvent.Type.SUMMON, {"player": t_owner, "card": tree, "r": tr, "c": tc, "fx_tag": "return_tree"})],
		})

	# 3) 숲의 사원 액티브(적 카드에 부여된 귀환): 파괴된 자리가 비어 있으면 시전자 소유 씨앗 나무 소환
	var return_for: int = int(target.meta.get("return_for_owner", 0))
	if return_for > 0:
		candidates.append({
			"id": "return_enemy_grant",
			"owner": return_for,
			"priority": GameEngine.TRIBUTE_PRIORITY_CARD_PASSIVE,
			"destroy_fx": "",
			"require_empty_cell": true,
			"execute": func(eng: GameEngine, tr: int, tc: int) -> Array[GameEvent]:
				var tree := CardData.create_plain_tree(eng._alloc_id(), return_for, 1)
				eng.set_card_at(tr, tc, tree)
				return [GameEvent.make(GameEvent.Type.SUMMON, {"player": return_for, "card": tree, "r": tr, "c": tc, "fx_tag": "return_tree"})],
		})
