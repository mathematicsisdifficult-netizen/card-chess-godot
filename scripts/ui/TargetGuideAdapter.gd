class_name TargetGuideAdapter
extends RefCounted

## Phase 1용 임시 어댑터.
## 카드의 대상 정의(현재는 기존 meta + 실제 대상 칸)에서 단계 안내 문구/역할/표시 유형을 만든다.
## Phase 2에서 passives/actives/keywords 구조가 들어오면 이 어댑터만 교체하면 된다.

const DB := preload("res://scripts/core/CardDefinitionDatabase.gd")

## Phase 2: 카드 대상 정의(passives/actives/keywords)에서 단계 안내를 만든다.
## 정의가 없는 카드는 기존 meta 해석으로 폴백한다.

static func build_steps(card: CardData, active_id: String, cells_by_step: Array, engine: GameEngine, actor: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var def: Dictionary = DB.get_definition(card.card_id) if card != null else {}
	var chosen: Dictionary = {}
	for raw in def.get("actives", []):
		var d: Dictionary = raw
		if active_id != "" and str(d.get("id", "")) == active_id:
			chosen = d
			break
		if active_id == "" and str(d.get("source", "")) == "hand":
			chosen = d
			break
	var n: int = maxi(1, cells_by_step.size())
	for i in range(n):
		var cells: Array = cells_by_step[i] if i < cells_by_step.size() else []
		var role: String = _role_from_cells(cells, engine, actor)
		var declared: String = _role_from_meta(card, active_id, i)
		if declared != "":
			role = declared
		var label: String = _label_for(role, cells, engine)
		var qualifier: String = _qualifier(card, active_id, i)
		var effect: String = _effect_of(card, active_id)
		var kind: String = _kind_of(card, active_id)
		if not chosen.is_empty():
			var tgts: Array = chosen.get("targets", [])
			var ti: int = clampi(i, 0, maxi(0, tgts.size() - 1))
			var t: Dictionary = tgts[ti] if tgts.size() > 0 else {}
			role = str(t.get("role", role))
			var fq := _filter_label(str(t.get("filter", "")))
			if fq != "":
				qualifier = fq
			label = _label_for(role, cells, engine)
			var ef: Variant = chosen.get("effect", {})
			if typeof(ef) == TYPE_DICTIONARY:
				effect = str((ef as Dictionary).get("type", effect))
			kind = str(chosen.get("source", kind))
		if qualifier != "":
			label = "%s(%s)" % [label, qualifier]
		out.append({
			"label": label,
			"role": role,
			"effect": effect,
			"kind": kind,
			"hint": "%d단계: %s 선택 (우클릭: 이전 단계 · ESC: 취소)" % [i + 1, label],
		})
	return out


static func _filter_label(filter: String) -> String:
	match filter:
		"line", "same_line", "adjacent_tree_line":
			return "같은 노선"
		"adjacent_8":
			return "8방"
		"adjacent_4":
			return "4방"
		"meat":
			return "고기"
		"debris":
			return "잔해"
		"damaged_unit":
			return "부상"
		"train":
			return "열차"
		"train_horizontal":
			return "같은 행"
		"train_vertical", "ancient_tree_line":
			return "같은 열"
		"no_return":
			return "귀환 미보유"
		"attacker":
			return "공격자"
		"ally_no_satiety":
			return "포만감 없음"
		"graveyard_train":
			return "묘지"
		"row_with_ally_no_enemy":
			return "적 없는 행"
		_:
			return ""


static func _role_from_cells(cells: Array, engine: GameEngine, actor: int) -> String:
	var ally := 0
	var enemy := 0
	var empty := 0
	for cell in cells:
		var c: CardData = engine.get_card_at(cell.x, cell.y) if engine != null else null
		if c == null:
			empty += 1
		elif c.owner == actor:
			ally += 1
		else:
			enemy += 1
	if ally >= enemy and ally >= empty and ally > 0:
		return "ally"
	if enemy >= ally and enemy >= empty and enemy > 0:
		return "enemy"
	return "empty"


static func _role_from_meta(card: CardData, active_id: String, idx: int) -> String:
	var kind: String = str(card.meta.get("spell_kind", "")) if card != null else ""
	match kind:
		"head_on_collision":
			return "ally" if idx == 0 else "enemy"
		"slaughter_grant":
			return "enemy" if idx == 0 else "ally"
		"heal", "accelerate_train":
			return "ally"
		"damage", "thunder_dot", "destroy_damaged_unit", "destroy_building":
			return "enemy"
		_:
			pass
	if card != null and str(card.meta.get("magic_type", "")) == "summon":
		return "empty"
	match active_id:
		"hook_grab":
			return "enemy" if idx == 0 else "empty"
		"hook_execute", "temple_enemy_return_grant", "spirit_sacrifice":
			return "enemy"
		"unboard", "nonstop_ram":
			return "empty"
		"dismantle", "direct_dismantle", "maintenance_buff", "fuel_extra_action", \
		"depot_revive", "priest_spirit_summon", "priest_plant_seed", "priest_sun_pulse", \
		"temple_momentum_grant", "entwine_column", "promote":
			return "ally"
		_:
			return ""
	return ""


static func _label_for(role: String, cells: Array, engine: GameEngine) -> String:
	var has_unit := false
	var has_building := false
	for cell in cells:
		var c: CardData = engine.get_card_at(cell.x, cell.y) if engine != null else null
		if c == null:
			continue
		if c.category == CardData.Category.BUILDING:
			has_building = true
		else:
			has_unit = true
	match role:
		"ally":
			return "아군 건물" if has_building and not has_unit else "아군 유닛"
		"enemy":
			return "적 건물" if has_building and not has_unit else "적 유닛"
		"building":
			return "적 건물"
		"unit":
			return "유닛"
		"line":
			return "같은 노선"
		"self":
			return "자신"
		_:
			return "빈 칸"


static func _qualifier(card: CardData, active_id: String, idx: int) -> String:
	if card != null:
		match str(card.meta.get("spell_kind", "")):
			"head_on_collision":
				return "같은 노선" if idx > 0 else "열차"
			"slaughter_grant":
				return "아군 강화" if idx > 0 else "부상"
			_:
				pass
	match active_id:
		"hook_grab":
			return "같은 노선" if idx > 0 else "당길 대상"
		"maintenance_buff", "fuel_extra_action":
			return "같은 열"
		"dismantle":
			return "아군 강화" if idx > 0 else "해체할 고기"
		"depot_revive":
			return "제물"
		"spirit_sacrifice":
			return "인접"
		_:
			return ""


static func _effect_of(card: CardData, active_id: String) -> String:
	if active_id in ["hook_execute", "spirit_sacrifice", "temple_enemy_return_grant", "dismantle", "direct_dismantle"]:
		return "damage"
	if active_id in ["hook_grab", "nonstop_ram", "unboard"]:
		return "move"
	if active_id in ["maintenance_buff", "fuel_extra_action", "priest_spirit_summon", "priest_plant_seed", \
		"temple_momentum_grant", "entwine_column", "depot_revive", "priest_sun_pulse", "promote"]:
		return "buff"
	if card == null:
		return ""
	var kind: String = str(card.meta.get("spell_kind", ""))
	match kind:
		"heal":
			return "heal"
		"damage", "thunder_dot", "destroy_damaged_unit", "destroy_building", "head_on_collision":
			return "damage"
		"accelerate_train", "slaughter_grant", "solar_wind":
			return "buff"
		_:
			return ""


static func _kind_of(card: CardData, active_id: String) -> String:
	if active_id in ["priest_spirit_summon", "priest_plant_seed", "depot_revive"]:
		return "summon"
	if card != null and str(card.meta.get("magic_type", "")) == "summon":
		return "summon"
	return "target"


## 단계 정보 → BoardTile.Highlight. 역할 링은 별도 API로 겹쳐 그린다.
static func base_highlight(role: String, effect: String, kind: String = "") -> int:
	# 소유자 역할이 명확하면 역할이 색/형태를 결정한다 (아군=초록, 적=빨강).
	if role in ["ally", "self"]:
		return BoardTile.Highlight.HEAL_BUFF
	if role == "enemy":
		return BoardTile.Highlight.ATTACK
	if effect == "damage":
		return BoardTile.Highlight.ATTACK
	if effect in ["heal", "buff"]:
		return BoardTile.Highlight.HEAL_BUFF
	if kind == "summon":
		return BoardTile.Highlight.SUMMON
	match role:
		"building":
			return BoardTile.Highlight.ATTACK
		"unit", "line":
			return BoardTile.Highlight.HEAL_BUFF
		_:
			return BoardTile.Highlight.MOVE
