class_name SlaughterOrcModule
extends "res://scripts/core/races/RaceModule.gd"

## 도살자 오크 전용 기믹 모듈
## - 패시브: 도살(턴 제한 없음), 직접해체 오라
## - 액티브: 푸줏간 해체(dismantle), 갈고리 그랩(hook_grab), 직접해체(direct_dismantle)
## - 마법: 내장 손질(destroy_damaged_unit), 뼈와 살(slaughter_grant)


func get_race_id() -> String:
	return "slaughter_orc"


func _is_between_same_line(a: Vector2i, b: Vector2i, p: Vector2i) -> bool:
	if a.x == b.x and p.x == a.x:
		return p.y > mini(a.y, b.y) and p.y < maxi(a.y, b.y)
	if a.y == b.y and p.y == a.y:
		return p.x > mini(a.x, b.x) and p.x < maxi(a.x, b.x)
	return false


func collect_active_specs(
	engine: GameEngine,
	card: CardData,
	_r: int,
	_c: int,
	_has_full_action: bool,
	specs: Array[Dictionary]
) -> void:
	if card.meta.has("butcher_dismantle"):
		if not engine.get_active_targets(card.id, "dismantle", 1).is_empty() \
			and not engine.get_active_targets(card.id, "dismantle", 2).is_empty():
			var d_spec: Dictionary = card.meta["butcher_dismantle"]
			var d_stat: String = str(d_spec.get("stat", "atk"))
			var fallback_lbl := "해체(최대HP+)" if d_stat == "max_hp" else "해체(ATK+)"
			var d_lbl: String = str(d_spec.get("label", fallback_lbl))
			if d_lbl == "" or d_lbl == "해체":
				d_lbl = fallback_lbl
			specs.append({"id": "dismantle", "label": d_lbl, "steps": 2})

	if bool(card.meta.get("hook_grab", false)) and not card.active_used_this_turn and card.attack_chances >= 1:
		if not engine.get_active_targets(card.id, "hook_grab", 1).is_empty() \
			and not engine.get_active_targets(card.id, "hook_grab", 2).is_empty():
			specs.append({"id": "hook_grab", "label": "그랩(적 당기기)", "steps": 2})

	if card.category == CardData.Category.UNIT and not card.direct_dismantle_used_this_turn \
		and engine._can_receive_stat_buff(card) \
		and engine._has_ally_card_with_meta(card.owner, "direct_dismantle_aura"):
		if not engine.get_active_targets(card.id, "direct_dismantle", 1).is_empty():
			specs.append({"id": "direct_dismantle", "label": "직접해체", "steps": 1})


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
		"dismantle":
			for tr in GameEngine.ROWS:
				for tc in GameEngine.COLS:
					if step == 1:
						var b := engine.get_building_at(tr, tc)
						if b != null and b.owner == card.owner and b.is_meat():
							cells.append(Vector2i(tr, tc))
					else:
						var u := engine.get_unit_at(tr, tc)
						if u != null and u.owner == card.owner and engine._can_receive_stat_buff(u):
							cells.append(Vector2i(tr, tc))
			return {"handled": true, "cells": cells}

		"hook_grab":
			var grabber_pos := Vector2i(r, c)
			var step1_targets: Array[Vector2i] = []
			for tr in GameEngine.ROWS:
				for tc in GameEngine.COLS:
					if tr != r and tc != c:
						continue
					if tr == r and tc == c:
						continue
					var u := engine.get_unit_at(tr, tc)
					if u == null or u.owner == card.owner:
						continue
					if engine.get_building_at(tr, tc) != null:
						continue
					var has_empty_between := false
					if tr == r:
						var sc := 1 if tc > c else -1
						var cc := c + sc
						while cc != tc:
							if engine.is_cell_empty(r, cc):
								has_empty_between = true
								break
							cc += sc
					else:
						var sr := 1 if tr > r else -1
						var rr := r + sr
						while rr != tr:
							if engine.is_cell_empty(rr, c):
								has_empty_between = true
								break
							rr += sr
					if has_empty_between:
						step1_targets.append(Vector2i(tr, tc))
			if step == 1:
				return {"handled": true, "cells": step1_targets}
			var seen: Dictionary = {}
			for tpos in step1_targets:
				if tpos.x == r:
					var sc2 := 1 if tpos.y > c else -1
					var cc2 := c + sc2
					while cc2 != tpos.y:
						var p := Vector2i(r, cc2)
						if engine.is_cell_empty(p.x, p.y) and not seen.has(p):
							seen[p] = true
							cells.append(p)
						cc2 += sc2
				else:
					var sr2 := 1 if tpos.x > r else -1
					var rr2 := r + sr2
					while rr2 != tpos.x:
						var p2 := Vector2i(rr2, c)
						if engine.is_cell_empty(p2.x, p2.y) and not seen.has(p2):
							seen[p2] = true
							cells.append(p2)
						rr2 += sr2
			return {"handled": true, "cells": cells}

		"direct_dismantle":
			if card.category != CardData.Category.UNIT or card.direct_dismantle_used_this_turn \
				or not engine._can_receive_stat_buff(card) \
				or not engine._has_ally_card_with_meta(card.owner, "direct_dismantle_aura"):
				return {"handled": true, "cells": cells}
			var prof: Dictionary = engine._targeting_rules()._resolve_attack_profile(engine, card, r, c)
			var dirs: Array[Vector2i] = prof.get("dirs", [])
			var max_range: int = int(prof.get("range", 1))
			for d in dirs:
				for dist in range(1, max_range + 1):
					var nr: int = r + d.x * dist
					var nc: int = c + d.y * dist
					if not engine.in_bounds(nr, nc):
						break
					var occ := engine.get_card_at(nr, nc)
					if occ == null:
						continue
					var b := engine.get_building_at(nr, nc)
					if b != null and b.owner == card.owner and b.is_meat():
						cells.append(Vector2i(nr, nc))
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
	t2: Vector2i,
	_extra_card_id: int = -1
) -> Dictionary:
	var events: Array[GameEvent] = []
	match active_id:
		"dismantle":
			if not engine.get_active_targets(card.id, "dismantle", 1).has(t1) \
				or not engine.get_active_targets(card.id, "dismantle", 2).has(t2):
				return {"handled": true, "events": events}
			var meat := engine.get_building_at(t1.x, t1.y)
			var ally := engine.get_unit_at(t2.x, t2.y)
			if meat == null or ally == null or not engine._can_receive_stat_buff(ally):
				return {"handled": true, "events": events}
			var stat: String = str(card.meta["butcher_dismantle"].get("stat", "atk"))
			var val: int = maxi(0, meat.hp)
			events.append_array(engine.execute_tribute(meat, t1.x, t1.y, card.owner, "dismantle_cleaver"))
			if stat == "atk":
				ally.atk += val
				ally.satiety_atk += val
			else:
				ally.max_hp += val
				ally.hp += val
				ally.satiety_hp += val
			events.append(GameEvent.make(GameEvent.Type.BUFF, {
				"card": ally, "stat": stat, "amount": val, "r": t2.x, "c": t2.y,
				"fx_tag": "butcher_dismantle",
			}))
			return {"handled": true, "events": events}

		"hook_grab":
			if card.active_used_this_turn or card.attack_chances < 1:
				return {"handled": true, "events": events}
			if not engine.get_active_targets(card.id, "hook_grab", 1).has(t1):
				return {"handled": true, "events": events}
			if not _is_between_same_line(Vector2i(r, c), t1, t2) or not engine.is_cell_empty(t2.x, t2.y):
				return {"handled": true, "events": events}
			var target := engine.get_unit_at(t1.x, t1.y)
			if target == null or target.owner == card.owner or engine.get_building_at(t1.x, t1.y) != null:
				return {"handled": true, "events": events}
			card.active_used_this_turn = true
			card.attack_chances -= 1
			engine.clear_slot(t1.x, t1.y, target)
			engine.set_card_at(t2.x, t2.y, target)
			events.append(GameEvent.make(GameEvent.Type.MOVE, {
				"card": target,
				"from_r": t1.x,
				"from_c": t1.y,
				"to_r": t2.x,
				"to_c": t2.y,
				"grabber_r": r,
				"grabber_c": c,
				"grabber": card,
				"fx_tag": "hook_grab",
			}))
			engine._sync_hero_auras()
			return {"handled": true, "events": events}

		"direct_dismantle":
			if card.direct_dismantle_used_this_turn or not engine._can_receive_stat_buff(card) \
				or not engine._has_ally_card_with_meta(card.owner, "direct_dismantle_aura") \
				or not engine.get_active_targets(card.id, "direct_dismantle", 1).has(t1):
				return {"handled": true, "events": events}
			var meat2 := engine.get_building_at(t1.x, t1.y)
			if meat2 == null or not meat2.is_meat():
				return {"handled": true, "events": events}
			card.direct_dismantle_used_this_turn = true
			var val2: int = maxi(0, meat2.hp)
			events.append_array(engine.execute_tribute(meat2, t1.x, t1.y, card.owner, "dismantle_cleaver"))
			card.atk += val2
			card.max_hp += val2
			card.hp += val2
			card.satiety_atk += val2
			card.satiety_hp += val2
			events.append(GameEvent.make(GameEvent.Type.BUFF, {
				"card": card, "stat": "direct_dismantle", "amount": val2, "r": r, "c": c,
				"fx_tag": "direct_dismantle",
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
		"destroy_damaged_unit":
			var u := engine.get_unit_at(target_r, target_c)
			if u != null:
				events.append_array(engine._destroy_card_directly(u, target_r, target_c, player, false))
			return {"handled": true, "events": events}

		"slaughter_grant":
			var u := engine.get_unit_at(target_r, target_c)
			var ally := engine.get_unit_at(second_r, second_c)
			if u != null:
				var grant_atk: int = u.innate_hp
				events.append_array(engine.execute_tribute(u, target_r, target_c, player))
				if ally != null and engine._can_receive_stat_buff(ally):
					ally.atk += grant_atk
					events.append(GameEvent.make(GameEvent.Type.BUFF, {
						"card": ally, "stat": "atk", "amount": grant_atk, "r": second_r, "c": second_c,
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
	var killer_owner: int = int(context.get("killer_owner", 0))
	var attacker: CardData = context.get("attacker", null)

	# 1) 도살(Slaughter): 전투로 처치한 유닛을 제물로 고기를 제물 소환 (턴 제한 없음)
	if is_combat_kill and target.category == CardData.Category.UNIT \
		and attacker != null and bool(attacker.meta.get("slaughter", false)):
		var atk_owner: int = attacker.owner
		var snap_target: CardData = target
		candidates.append({
			"id": "slaughter",
			"owner": atk_owner,
			"priority": GameEngine.TRIBUTE_PRIORITY_CARD_PASSIVE,
			"destroy_fx": "slaughter_cleaver",
			"require_empty_cell": true,
			"execute": func(eng: GameEngine, tr: int, tc: int) -> Array[GameEvent]:
				var meat := CardData.create_meat(eng._alloc_id(), atk_owner, snap_target)
				eng.set_card_at(tr, tc, meat)
				return [GameEvent.make(GameEvent.Type.SUMMON, {"player": atk_owner, "card": meat, "r": tr, "c": tc, "is_meat": true})],
		})

	# 2) 오크 푸줏간(slaughter_on_ally_death): 적에게 파괴된 아군 유닛을 제물로 아군 고기를 제물 소환
	if target.category == CardData.Category.UNIT and killer_owner != target.owner \
		and engine._has_ally_card_with_meta(target.owner, "slaughter_on_ally_death"):
		var t_owner: int = target.owner
		var snap_ally: CardData = target
		candidates.append({
			"id": "butcher_ally_death",
			"owner": t_owner,
			"priority": GameEngine.TRIBUTE_PRIORITY_FIELD_PASSIVE,
			"destroy_fx": "slaughter_cleaver",
			"require_empty_cell": true,
			"execute": func(eng: GameEngine, tr: int, tc: int) -> Array[GameEvent]:
				var ally_meat := CardData.create_meat(eng._alloc_id(), t_owner, snap_ally)
				eng.set_card_at(tr, tc, ally_meat)
				return [GameEvent.make(GameEvent.Type.SUMMON, {"player": t_owner, "card": ally_meat, "r": tr, "c": tc, "is_meat": true})],
		})
