class_name SlaughterOrcModule
extends "res://scripts/core/races/RaceModule.gd"

## 도살자 오크 전용 기믹 모듈
## - 액티브: 푸줏간 해체(dismantle), 갈고리 처형(hook_execute)
## - 마법: 내장 손질(destroy_damaged_unit), 뼈와 살(slaughter_grant)


func get_race_id() -> String:
	return "slaughter_orc"


func collect_active_specs(
	engine: GameEngine,
	card: CardData,
	_r: int,
	_c: int,
	_has_full_action: bool,
	specs: Array[Dictionary]
) -> void:
	if card.meta.has("butcher_dismantle") and not card.active_used_this_turn:
		if not engine.get_active_targets(card.id, "dismantle", 1).is_empty() \
			and not engine.get_active_targets(card.id, "dismantle", 2).is_empty():
			var d_spec: Dictionary = card.meta["butcher_dismantle"]
			var d_stat: String = str(d_spec.get("stat", "atk"))
			var fallback_lbl := "해체(최대HP+)" if d_stat == "max_hp" else "해체(ATK+)"
			var d_lbl: String = str(d_spec.get("label", fallback_lbl))
			if d_lbl == "" or d_lbl == "해체":
				d_lbl = fallback_lbl
			specs.append({"id": "dismantle", "label": d_lbl, "steps": 2})

	if bool(card.meta.get("hook_execute", false)) and not card.active_used_this_turn:
		if not engine.get_active_targets(card.id, "hook_execute", 1).is_empty():
			specs.append({"id": "hook_execute", "label": "갈고리 처형(부상 적)", "steps": 1})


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
						if u != null and u.owner == card.owner:
							cells.append(Vector2i(tr, tc))
			return {"handled": true, "cells": cells}

		"hook_execute":
			for d in GameEngine.DIR_4:
				for dist in range(1, GameEngine.ROWS):
					var nr: int = r + d.x * dist
					var nc: int = c + d.y * dist
					if not engine.in_bounds(nr, nc):
						break
					var t := engine.get_card_at(nr, nc)
					if t == null:
						continue
					if t.owner != card.owner and (t.hp + t.defense) <= card.atk:
						cells.append(Vector2i(nr, nc))
					break
			return {"handled": true, "cells": cells}

	return {"handled": false}


func execute_active(
	engine: GameEngine,
	card: CardData,
	_r: int,
	_c: int,
	active_id: String,
	t1: Vector2i,
	t2: Vector2i,
	_extra_card_id: int = -1
) -> Dictionary:
	var events: Array[GameEvent] = []
	match active_id:
		"dismantle":
			if card.active_used_this_turn or not engine.get_active_targets(card.id, "dismantle", 1).has(t1) \
				or not engine.get_active_targets(card.id, "dismantle", 2).has(t2):
				return {"handled": true, "events": events}
			var meat := engine.get_building_at(t1.x, t1.y)
			var ally := engine.get_unit_at(t2.x, t2.y)
			if meat == null or ally == null:
				return {"handled": true, "events": events}
			card.active_used_this_turn = true
			var stat: String = str(card.meta["butcher_dismantle"].get("stat", "atk"))
			var val: int = meat.innate_atk if stat == "atk" else meat.innate_hp
			events.append_array(engine.execute_tribute(meat, t1.x, t1.y, card.owner, "dismantle_cleaver"))
			if stat == "atk":
				ally.atk += val
			else:
				ally.max_hp += val
				ally.hp += val
			events.append(GameEvent.make(GameEvent.Type.BUFF, {
				"card": ally, "stat": stat, "amount": val, "r": t2.x, "c": t2.y,
				"fx_tag": "dismantle_bite",
			}))
			return {"handled": true, "events": events}

		"hook_execute":
			if card.active_used_this_turn or not engine.get_active_targets(card.id, "hook_execute", 1).has(t1):
				return {"handled": true, "events": events}
			var enemy := engine.get_card_at(t1.x, t1.y)
			if enemy == null:
				return {"handled": true, "events": events}
			card.active_used_this_turn = true
			events.append(GameEvent.make(GameEvent.Type.SPELL_CAST, {
				"player": card.owner, "card": card,
				"from_r": _r, "from_c": _c, "target_r": t1.x, "target_c": t1.y,
				"spell_kind": "damage", "fx_tag": "hook_execute",
			}))
			var hk_destroy := engine._destroy_card_directly(enemy, t1.x, t1.y, card.owner, false, null)
			if not hk_destroy.is_empty():
				hk_destroy[0].payload["fx_tag"] = "hook_splatter"
			events.append_array(hk_destroy)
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
				if ally != null:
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

	# 1) 도살(Slaughter): 전투로 처치한 유닛을 제물로 고기를 제물 소환 (턴당 1회)
	if is_combat_kill and target.category == CardData.Category.UNIT \
		and attacker != null and bool(attacker.meta.get("slaughter", false)) \
		and not bool(engine.slaughter_used_this_turn.get(attacker.owner, false)):
		var atk_owner: int = attacker.owner
		var snap_target: CardData = target
		candidates.append({
			"id": "slaughter",
			"owner": atk_owner,
			"priority": GameEngine.TRIBUTE_PRIORITY_CARD_PASSIVE,
			"destroy_fx": "slaughter_cleaver",
			"require_empty_cell": true,
			"execute": func(eng: GameEngine, tr: int, tc: int) -> Array[GameEvent]:
				eng.slaughter_used_this_turn[atk_owner] = true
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
