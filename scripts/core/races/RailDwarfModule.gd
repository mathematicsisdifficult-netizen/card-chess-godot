class_name RailDwarfModule
extends "res://scripts/core/races/RaceModule.gd"

## 철거광 드워프 전용 기믹 모듈
## - 액티브: 노선 전환(switch_track), 논스톱(nonstop_ram), 차량기지 소환(depot_revive),
##           정비기지 DEF+3(maintenance_buff), 급유기지 추가행동력(fuel_extra_action)
## - 마법: 정면충돌(head_on_collision), 철거(demolish_building), 가속(accelerate_train)
## - 제물 소환: 철거 건물 파괴 → 잔해, 차량기지 열차 파괴 → 잔해


func get_race_id() -> String:
	return "rail_dwarf"


func collect_active_specs(
	engine: GameEngine,
	card: CardData,
	r: int,
	c: int,
	_has_full_action: bool,
	specs: Array[Dictionary]
) -> void:
	# 열차: 노선 전환 (턴당 1회, 무비용)
	if bool(card.meta.get("switch_track", false)) and not card.track_switched_this_turn:
		var next_label := "가로" if card.track_axis == "vertical" else "세로"
		specs.append({"id": "switch_track", "label": "노선 전환(%s)" % next_label, "steps": 0})

	# 폭주 열차: 논스톱 (턴당 1회, 이동기회 1 소모, 수용 해제 턴 불가)
	if bool(card.meta.get("nonstop_ram", false)) and not card.active_used_this_turn \
		and card.move_chances >= 1 and card.unboarded_turn != engine.turn_number:
		if not engine.get_active_targets(card.id, "nonstop_ram", 1).is_empty():
			specs.append({"id": "nonstop_ram", "label": "논스톱(돌진 파괴)", "steps": 1})

	# 차량기지: 잔해 제물 → 묘지 열차 선택 소환 (미수용일 때만)
	if bool(card.meta.get("depot_revive", false)) and not card.active_used_this_turn \
		and engine.get_unit_at(r, c) == null and engine._find_graveyard_train(card.owner) != null:
		if not engine.get_active_targets(card.id, "depot_revive", 1).is_empty():
			specs.append({"id": "depot_revive", "label": "열차 부활(잔해)", "steps": 1, "pick_graveyard": "train"})

	# 정비기지: 잔해 제물 → 같은 열 열차 DEF+3
	if int(card.meta.get("maintenance_buff", 0)) > 0 and not card.active_used_this_turn:
		if not engine.get_active_targets(card.id, "maintenance_buff", 1).is_empty() \
			and not engine.get_active_targets(card.id, "maintenance_buff", 2).is_empty():
			specs.append({"id": "maintenance_buff", "label": "정비(DEF+3)", "steps": 2})

	# 급유기지: 잔해 제물 → 같은 열 아군 추가행동력+1
	if int(card.meta.get("fuel_extra_action", 0)) > 0 and not card.active_used_this_turn:
		if not engine.get_active_targets(card.id, "fuel_extra_action", 1).is_empty() \
			and not engine.get_active_targets(card.id, "fuel_extra_action", 2).is_empty():
			specs.append({"id": "fuel_extra_action", "label": "급유(행동력+1)", "steps": 2})


func get_active_targets(
	engine: GameEngine,
	card: CardData,
	r: int,
	c: int,
	active_id: String,
	step: int
) -> Dictionary:
	var cells: Array[Vector2i] = []
	match active_id:
		"nonstop_ram":
			var eff_speed: int = engine.get_effective_speed(card, r, c)
			if eff_speed > 0:
				var dirs: Array[Vector2i] = []
				if card.track_axis == "vertical":
					dirs = [Vector2i(-1, 0), Vector2i(1, 0)]
				else:
					dirs = [Vector2i(0, -1), Vector2i(0, 1)]
				for d in dirs:
					for dist in range(1, eff_speed + 1):
						var nr: int = r + d.x * dist
						var nc: int = c + d.y * dist
						if not engine.in_bounds(nr, nc):
							break
						if engine.is_cell_empty(nr, nc):
							cells.append(Vector2i(nr, nc))
			return {"handled": true, "cells": cells}

		"depot_revive":
			for tr in GameEngine.ROWS:
				for tc in GameEngine.COLS:
					var b := engine.get_building_at(tr, tc)
					if b != null and b.owner == card.owner and b.is_debris():
						cells.append(Vector2i(tr, tc))
			return {"handled": true, "cells": cells}

		"maintenance_buff":
			if step == 1:
				for tr in GameEngine.ROWS:
					for tc in GameEngine.COLS:
						var b := engine.get_building_at(tr, tc)
						if b != null and b.owner == card.owner and b.is_debris():
							cells.append(Vector2i(tr, tc))
			else:
				for tr in GameEngine.ROWS:
					for tc in GameEngine.COLS:
						var u := engine.get_unit_at(tr, tc)
						if u != null and u.owner == card.owner and u.is_train():
							cells.append(Vector2i(tr, tc))
			return {"handled": true, "cells": cells}

		"fuel_extra_action":
			if step == 1:
				for tr in GameEngine.ROWS:
					for tc in GameEngine.COLS:
						var b := engine.get_building_at(tr, tc)
						if b != null and b.owner == card.owner and b.is_debris():
							cells.append(Vector2i(tr, tc))
			else:
				for tr in GameEngine.ROWS:
					for tc in GameEngine.COLS:
						var u := engine.get_unit_at(tr, tc)
						if u != null and u.owner == card.owner:
							cells.append(Vector2i(tr, tc))
			return {"handled": true, "cells": cells}

	return {"handled": false}


func execute_active(
	engine: GameEngine,
	card: CardData,
	r: int,
	c: int,
	active_id: String,
	t1: Vector2i,
	t2: Vector2i,
	extra_card_id: int = -1
) -> Dictionary:
	var events: Array[GameEvent] = []
	match active_id:
		"switch_track":
			if card.track_switched_this_turn:
				return {"handled": true, "events": events}
			card.track_switched_this_turn = true
			card.track_axis = "horizontal" if card.track_axis == "vertical" else "vertical"
			# 선로 전환: 턴당 1회, 이동기회 소모 없음
			events.append(GameEvent.make(GameEvent.Type.BUFF, {
				"card": card, "stat": "track", "amount": 1, "r": r, "c": c, "axis": card.track_axis,
			}))
			return {"handled": true, "events": events}

		"nonstop_ram":
			if card.active_used_this_turn or card.move_chances < 1 or card.unboarded_turn == engine.turn_number \
				or not engine.get_active_targets(card.id, "nonstop_ram", 1).has(t1):
				return {"handled": true, "events": events}
			card.active_used_this_turn = true
			card.move_chances -= 1
			card.moved_this_turn = true

			var dr: int = signi(t1.x - r)
			var dc: int = signi(t1.y - c)
			var dist: int = absi(t1.x - r) + absi(t1.y - c)

			var eff_speed: int = engine.get_effective_speed(card, r, c)
			engine.clear_slot(r, c, card)
			engine.set_card_at(t1.x, t1.y, card)
			events.append(GameEvent.make(GameEvent.Type.MOVE, {
				"card": card, "from_r": r, "from_c": c, "to_r": t1.x, "to_c": t1.y,
				"fx_tag": "nonstop_ram", "axis": card.track_axis, "speed": eff_speed,
			}))

			var debris_count: int = 0
			var ram_owner: int = card.owner
			for step in range(1, dist):
				var mr: int = r + dr * step
				var mc: int = c + dc * step
				var obs_b := engine.get_building_at(mr, mc)
				var obs_u := engine.get_unit_at(mr, mc)
				if obs_b == null and obs_u == null:
					continue
				var primary: CardData = obs_b if obs_b != null else obs_u
				var extras: Array = []
				if obs_b != null and obs_u != null:
					extras.append({"card": obs_u, "r": mr, "c": mc})
				var summon_fn := func(eng: GameEngine, sr: int, sc: int) -> Array[GameEvent]:
					var deb := CardData.create_debris(eng._alloc_id(), ram_owner)
					eng.set_card_at(sr, sc, deb)
					return [GameEvent.make(GameEvent.Type.SUMMON, {
						"player": ram_owner, "card": deb, "r": sr, "c": sc, "is_debris": true,
					})]
				events.append_array(engine.execute_tribute_summon(
					primary, mr, mc, ram_owner, summon_fn, extras, "dwarf_hammer_smash", "nonstop_ram"
				))
				var placed_b := engine.get_building_at(mr, mc)
				if placed_b != null and placed_b.is_debris():
					debris_count += 1

			if debris_count > 0:
				card.speed = maxi(0, card.speed - debris_count)
				events.append(GameEvent.make(GameEvent.Type.BUFF, {
					"card": card, "stat": "speed", "amount": -debris_count, "r": t1.x, "c": t1.y,
				}))
			return {"handled": true, "events": events}

		"depot_revive":
			var train_rev := engine._find_graveyard_train(card.owner, extra_card_id)
			if card.active_used_this_turn or train_rev == null or engine.get_unit_at(r, c) != null \
				or not engine.get_active_targets(card.id, "depot_revive", 1).has(t1):
				return {"handled": true, "events": events}
			var deb := engine.get_building_at(t1.x, t1.y)
			if deb == null or not deb.is_debris():
				return {"handled": true, "events": events}
			card.active_used_this_turn = true
			events.append_array(engine.execute_tribute(deb, t1.x, t1.y, card.owner))
			engine.graveyard[card.owner].erase(train_rev)
			train_rev.atk = train_rev.innate_atk
			train_rev.hp = train_rev.innate_hp
			train_rev.max_hp = train_rev.innate_hp
			train_rev.defense = train_rev.innate_defense
			train_rev.max_defense = train_rev.innate_defense
			train_rev.speed = int(train_rev.meta.get("speed", 1))
			train_rev.track_axis = "vertical"
			train_rev.temp_atk = 0
			train_rev.maintenance_def_bonus = 0
			train_rev.maintenance_def_broken_turn = -1
			train_rev.track_atk_aura = 0
			engine.set_card_at(r, c, train_rev)
			engine._grant_basic_actions(train_rev)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {
				"player": card.owner, "card": train_rev, "r": r, "c": c, "fx_tag": "rail_revive",
			}))
			return {"handled": true, "events": events}

		"maintenance_buff":
			if card.active_used_this_turn or not engine.get_active_targets(card.id, "maintenance_buff", 1).has(t1) \
				or not engine.get_active_targets(card.id, "maintenance_buff", 2).has(t2):
				return {"handled": true, "events": events}
			var deb := engine.get_building_at(t1.x, t1.y)
			var ally := engine.get_unit_at(t2.x, t2.y)
			if deb == null or ally == null or not engine._can_receive_stat_buff(ally):
				return {"handled": true, "events": events}
			card.active_used_this_turn = true
			var val: int = int(card.meta.get("maintenance_buff", 3))
			events.append_array(engine.execute_tribute(deb, t1.x, t1.y, card.owner))
			ally.defense += val
			ally.max_defense += val
			events.append(GameEvent.make(GameEvent.Type.BUFF, {
				"card": ally, "stat": "def", "amount": val, "r": t2.x, "c": t2.y,
			}))
			return {"handled": true, "events": events}

		"fuel_extra_action":
			if card.active_used_this_turn or not engine.get_active_targets(card.id, "fuel_extra_action", 1).has(t1) \
				or not engine.get_active_targets(card.id, "fuel_extra_action", 2).has(t2):
				return {"handled": true, "events": events}
			var deb := engine.get_building_at(t1.x, t1.y)
			var ally := engine.get_unit_at(t2.x, t2.y)
			if deb == null or ally == null or not engine._can_receive_stat_buff(ally):
				return {"handled": true, "events": events}
			card.active_used_this_turn = true
			var val: int = int(card.meta.get("fuel_extra_action", 1))
			events.append_array(engine.execute_tribute(deb, t1.x, t1.y, card.owner))
			ally.move_chances += val
			if ally.behavior != "spirit":
				ally.attack_chances += val
			events.append(GameEvent.make(GameEvent.Type.BUFF, {
				"card": ally, "stat": "action", "amount": val, "r": t2.x, "c": t2.y,
			}))
			return {"handled": true, "events": events}

	return {"handled": false}


func execute_spell(
	engine: GameEngine,
	player: int,
	_card: CardData,
	kind: String,
	target_r: int,
	target_c: int,
	second_r: int,
	second_c: int
) -> Dictionary:
	var events: Array[GameEvent] = []
	match kind:
		"head_on_collision":
			var train := engine.get_unit_at(target_r, target_c)
			var enemy := engine.get_card_at(second_r, second_c)
			if train != null and enemy != null:
				var dmg_to_enemy: int = train.hp + train.defense
				var recoil: int = enemy.innate_atk
				events.append(GameEvent.make(GameEvent.Type.ATTACK, {
					"attacker": train, "defender": enemy,
					"from_r": target_r, "from_c": target_c, "to_r": second_r, "to_c": second_c,
					"is_effect_damage": false,
					"attack_style": "train",
					"damage_source": "head_on_collision",
					"fx_tag": "head_on_collision",
				}))
				events.append_array(engine._apply_damage(enemy, dmg_to_enemy, second_r, second_c, false, train, true, "head_on_collision"))
				var t_pos := engine.find_card_on_board(train.id)
				if not t_pos.is_empty() and recoil > 0:
					events.append_array(engine._apply_damage(train, recoil, int(t_pos["r"]), int(t_pos["c"]), false, enemy, false, "rail_recoil"))
			return {"handled": true, "events": events}

		"demolish_building":
			var b := engine.get_building_at(target_r, target_c)
			if b != null:
				var b_dest := engine._destroy_card_directly(b, target_r, target_c, player, false)
				if not b_dest.is_empty():
					b_dest[0].payload["fx_tag"] = "dwarf_hammer_smash"
				events.append_array(b_dest)
			return {"handled": true, "events": events}

		"accelerate_train":
			var u := engine.get_unit_at(target_r, target_c)
			if u != null and u.owner == player and u.is_train() and not bool(u.meta.get("express_train", false)):
				u.move_chances += 1
				u.attack_chances += 1
				events.append(GameEvent.make(GameEvent.Type.BUFF, {
					"card": u, "stat": "action", "amount": 1, "r": target_r, "c": target_c,
				}))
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
	var is_combat_kill: bool = bool(context.get("is_combat_kill", false))
	var attacker: CardData = context.get("attacker", null)

	# 1) 철거+n(demolition) 보유 카드가 전투로 건물 파괴 시 잔해 제물 소환
	if is_combat_kill and target.category == CardData.Category.BUILDING and not target.is_debris() \
		and attacker != null and int(attacker.meta.get("demolition", 0)) > 0:
		var atk_owner: int = attacker.owner
		candidates.append({
			"id": "demolition_debris",
			"owner": atk_owner,
			"priority": GameEngine.TRIBUTE_PRIORITY_CARD_PASSIVE,
			"destroy_fx": "dwarf_hammer_smash",
			"require_empty_cell": true,
			"execute": func(eng: GameEngine, tr: int, tc: int) -> Array[GameEvent]:
				var deb := CardData.create_debris(eng._alloc_id(), atk_owner)
				eng.set_card_at(tr, tc, deb)
				return [GameEvent.make(GameEvent.Type.SUMMON, {
					"player": atk_owner, "card": deb, "r": tr, "c": tc, "is_debris": true,
				})],
		})

	# 2) 차량기지(debris_on_ally_train_death): 아군 열차 파괴 시 파괴된 열차를 제물로 잔해 소환
	if target.is_train() and engine._has_ally_card_with_meta(target.owner, "debris_on_ally_train_death"):
		var t_owner: int = target.owner
		candidates.append({
			"id": "depot_train_debris",
			"owner": t_owner,
			"priority": GameEngine.TRIBUTE_PRIORITY_FIELD_PASSIVE,
			"destroy_fx": "dwarf_hammer_smash",
			"require_empty_cell": true,
			"execute": func(eng: GameEngine, tr: int, tc: int) -> Array[GameEvent]:
				var deb := CardData.create_debris(eng._alloc_id(), t_owner)
				eng.set_card_at(tr, tc, deb)
				return [GameEvent.make(GameEvent.Type.SUMMON, {
					"player": t_owner, "card": deb, "r": tr, "c": tc, "is_debris": true,
				})],
		})
