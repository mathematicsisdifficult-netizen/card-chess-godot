class_name CardDefinitionAdapter
extends RefCounted

## 기존 meta → passives/actives/keywords 구조 변환 어댑터.
## 정의 JSON이 있으면 그걸 우선 사용하고, 없거나 알 수 없는 meta 키가 있으면
## fallback=true로 표시해 기존 meta 해석 경로(엔진 실행 로직)를 유지한다.

const DB := preload("res://scripts/core/CardDefinitionDatabase.gd")

const PASSIVE_KEYS := [
	"slaughter", "slaughter_on_ally_death", "momentum", "counter_damage", "demolition", "speed",
	"allows_unit_coexist", "coexist_mode", "hero", "direct_dismantle_aura",
	"forest_temple_return_aura", "wind_temple_move_aura", "maintenance_def_aura",
	"fuel_atk_aura", "fuel_speed_aura", "express_train", "hero_train_speed_aura",
	"bonus_move_on_building_destroy", "sun_temple_beam", "forest_seed_passive",
	"debris_on_ally_train_death", "summon_as", "trap_retaliation_kill",
]
const ACTIVE_KEYS := [
	"butcher_dismantle", "hook_grab", "switch_track", "nonstop_ram", "depot_revive",
	"maintenance_buff", "fuel_extra_action", "priest_plant_seed", "priest_sun_pulse",
	"priest_spirit_summon", "temple_momentum_grant", "temple_enemy_return_grant",
	"spirit_sacrifice", "entwine_column",
]
const SPELL_KEYS := ["magic_type", "spell_kind", "two_step", "space_effect", "value", "damage", "heal", "duration_turn_ends"]
const RUNTIME_META_KEYS := [
	"summon_move_lock_turn", "thunder_dot_turns", "transformed_from_summon", "return_for_owner",
	"enemy_return", "immobile_until_turn", "temp_atk_marker",
]


static func for_card(card: CardData) -> Dictionary:
	if card == null:
		return {"passives": [], "actives": [], "keywords": [], "fallback": true, "source": "none"}
	var unmapped := _unmapped_keys(card)
	var def := DB.get_definition(card.card_id)
	if def.is_empty():
		def = from_meta(card)
	else:
		def["source"] = "definition"
	def["fallback"] = not unmapped.is_empty()
	def["unmapped_meta"] = unmapped
	return def


static func from_meta(card: CardData) -> Dictionary:
	var def := {"passives": [], "actives": [], "keywords": [], "fallback": false, "source": "meta_adapter"}
	if card == null:
		def["fallback"] = true
		return def
	for key in card.meta.keys():
		var k := str(key)
		if PASSIVE_KEYS.has(k):
			_append_passive(def["passives"], k, card.meta[k])
		if ACTIVE_KEYS.has(k):
			_append_active(def["actives"], k, card.meta[k])
	if card.meta.has("spell_kind") or card.meta.get("magic_type", "") == "summon":
		_append_spell(def["actives"], card)
	if card.meta.has("direct_dismantle_aura"):
		_append_active(def["actives"], "direct_dismantle", true)
	_append_generic(def["actives"], card)
	for kw in card.keywords:
		def["keywords"].append(str(kw))
	def["fallback"] = not _unmapped_keys(card).is_empty()
	def["unmapped_meta"] = _unmapped_keys(card)
	return def


static func _unmapped_keys(card: CardData) -> Array[String]:
	var out: Array[String] = []
	for key in card.meta.keys():
		var k := str(key)
		if PASSIVE_KEYS.has(k) or ACTIVE_KEYS.has(k) or SPELL_KEYS.has(k) or RUNTIME_META_KEYS.has(k):
			continue
		out.append(k)
	out.sort()
	return out


static func _append_passive(arr: Array, key: String, raw: Variant) -> void:
	var amount: int = int(raw) if typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT else 1
	match key:
		"slaughter", "slaughter_on_ally_death":
			arr.append({"id": key, "condition": "on_ally_death" if key == "slaughter_on_ally_death" else "on_kill", \
				"effect": {"type": "spawn_meat"}})
		"momentum":
			arr.append({"id": key, "condition": "on_move", "effect": {"type": "buff", "stat": "atk", "amount": amount}})
		"counter_damage":
			arr.append({"id": key, "condition": "on_damaged", "effect": {"type": "damage", "amount": amount, "target": "attacker"}})
		"allows_unit_coexist":
			arr.append({"id": "housing", "condition": "always", "effect": {"type": "grant", "flag": "coexist"}})
		"hero":
			arr.append({"id": key, "condition": "always", "effect": {"type": "aura", "scope": "self"}})
		_:
			arr.append({"id": key, "condition": "always", "effect": {"type": "aura", "amount": amount}})


static func _append_active(arr: Array, key: String, raw: Variant) -> void:
	var label := str((raw as Dictionary).get("label", "")) if typeof(raw) == TYPE_DICTIONARY else ""
	var steps := 1
	var role := "ally"
	var filter := "any"
	var destructive := false
	var effect := {"type": "buff"}
	match key:
		"butcher_dismantle":
			steps = 2
			var stat := str((raw as Dictionary).get("stat", "atk")) if typeof(raw) == TYPE_DICTIONARY else "atk"
			effect = {"type": "buff", "stat": stat, "source": "sacrifice_hp"}
			filter = "meat"
			destructive = true
			if label == "":
				label = "해체(최대HP+)" if stat == "max_hp" else "해체(ATK+)"
		"hook_grab":
			steps = 2
			role = "enemy"
			effect = {"type": "move"}
		"switch_track":
			role = "self"
			effect = {"type": "switch_track"}
		"nonstop_ram":
			role = "empty"
			effect = {"type": "move", "ram": true}
			destructive = true
		"depot_revive":
			filter = "debris"
			effect = {"type": "summon", "spawn": "graveyard_train"}
			destructive = true
		"maintenance_buff", "fuel_extra_action":
			steps = 2
			filter = "debris"
			effect = {"type": "buff", "stat": "defense" if key == "maintenance_buff" else "action"}
			destructive = true
		"priest_plant_seed", "priest_spirit_summon":
			role = "empty"
			effect = {"type": "summon"}
		"priest_sun_pulse":
			steps = 0
			role = "line"
			effect = {"type": "damage_heal"}
		"temple_enemy_return_grant":
			role = "enemy"
			effect = {"type": "grant", "flag": "return"}
		"spirit_sacrifice":
			role = "enemy"
			effect = {"type": "sacrifice"}
			destructive = true
		"entwine_column":
			filter = "ancient_tree_line"
			effect = {"type": "convert"}
		"direct_dismantle":
			filter = "meat"
			effect = {"type": "buff", "stat": "atk"}
			destructive = true
		_:
			pass
	var targets: Array = []
	for i in range(maxi(1, steps)):
		var t_role := role
		var t_filter := filter
		if key == "hook_grab" and i > 0:
			t_role = "empty"
		elif key in ["maintenance_buff", "fuel_extra_action"] and i > 0:
			t_filter = "train"
		elif key == "butcher_dismantle" and i > 0:
			t_role = "unit"
			t_filter = "ally_no_satiety"
		targets.append({"step": i + 1, "role": t_role, "filter": t_filter, "count": 1})
	arr.append({"id": key, "label": label if label != "" else key, "source": "board", \
		"condition": ["ally_turn", "once_per_turn"], "targets": targets, \
		"effect": effect, "destructive": destructive})


static func _append_spell(arr: Array, card: CardData) -> void:
	var kind := str(card.meta.get("spell_kind", "summon"))
	var steps: int = 2 if bool(card.meta.get("two_step", false)) else 1
	var role := "enemy"
	var filter := "any"
	var effect := {"type": "damage"}
	match kind:
		"summon":
			role = "empty"
			effect = {"type": "summon"}
		"heal", "accelerate_train":
			role = "ally"
			effect = {"type": "heal" if kind == "heal" else "buff_action"}
		"head_on_collision":
			role = "ally"
			effect = {"type": "damage", "source": "hp_plus_def"}
		"slaughter_grant":
			effect = {"type": "buff", "stat": "atk"}
		"destroy_damaged_unit", "destroy_building", "demolish_building":
			effect = {"type": "destroy"}
		"solar_wind":
			role = "unit"
			effect = {"type": "damage_heal"}
		_:
			pass
	var targets: Array = []
	for i in range(steps):
		var t_role := role
		if kind == "head_on_collision" and i > 0:
			t_role = "enemy"
		elif kind == "slaughter_grant" and i > 0:
			t_role = "ally"
		targets.append({"step": i + 1, "role": t_role, "filter": filter, "count": 1})
	arr.append({"id": kind, "label": kind, "source": "hand", "condition": ["ally_turn"], \
		"targets": targets, "effect": effect, "destructive": effect["type"] in ["destroy", "buff"]})


static func _append_generic(arr: Array, card: CardData) -> void:
	if card.category == CardData.Category.UNIT:
		arr.append({"id": "promote", "label": "영웅 프로모션", "source": "generic", \
			"condition": ["on_promo_row"], "targets": [], "effect": {"type": "summon"}, "destructive": false})
	if card.category == CardData.Category.UNIT or bool(card.meta.get("allows_unit_coexist", false)):
		arr.append({"id": "unboard", "label": "수용 해제", "source": "generic", \
			"condition": ["coexist"], "targets": [{"step": 1, "role": "empty", "filter": "adjacent_4", "count": 1}], \
			"effect": {"type": "move"}, "destructive": false})
