class_name CardData
extends RefCounted

## Card Chess 카드 데이터 모델 (RULES.md A~D 정식 규칙 기준)

enum Category { UNIT, BUILDING, MAGIC }

const CATEGORY_LABEL := {
	Category.UNIT: "유닛",
	Category.BUILDING: "건물",
	Category.MAGIC: "마법",
}

const BEHAVIOR_LABEL := {
	"warrior": "전사",
	"archer": "궁수",
	"train": "열차",
	"mage": "마법사",
	"spirit": "정령",
}

const BUILDING_LABEL := {
	"statue": "석상",
	"fortress": "요새",
	"tent": "천막",
}

const RACE_LABEL := {
	"slaughter_orc": "도살자 오크",
	"treelord_elf": "트리로드 엘프",
	"rail_dwarf": "철거광 드워프",
}

const RACE_THEME := {
	"slaughter_orc": {
		"border": Color(0.76, 0.24, 0.18),
		"inner": Color(0.18, 0.12, 0.11),
		"ribbon": Color(0.46, 0.14, 0.12),
		"art_bg": Color(0.28, 0.11, 0.10),
		"tag": "ORC",
	},
	"treelord_elf": {
		"border": Color(0.32, 0.72, 0.38),
		"inner": Color(0.12, 0.18, 0.14),
		"ribbon": Color(0.16, 0.42, 0.24),
		"art_bg": Color(0.12, 0.26, 0.17),
		"tag": "ELF",
	},
	"rail_dwarf": {
		"border": Color(0.84, 0.62, 0.22),
		"inner": Color(0.18, 0.16, 0.13),
		"ribbon": Color(0.48, 0.34, 0.12),
		"art_bg": Color(0.26, 0.20, 0.12),
		"tag": "DWF",
	},
}

var id: int = 0
var card_id: String = ""
var collectible: bool = true
var name: String = ""
var category: Category = Category.UNIT
var race: String = "slaughter_orc"
var owner: int = 1 # 1 = P1(플레이어), 2 = P2(상대/AI)

# 현재 능력치
var atk: int = 0
var hp: int = 0
var max_hp: int = 0
var defense: int = 0
var max_defense: int = 0

# 고유 능력치 (innate: 덱 원본 불변값)
var innate_atk: int = 0
var innate_hp: int = 0
var innate_defense: int = 0

var behavior: String = "" # warrior, archer, train, mage, spirit
var building_type: String = "" # statue, fortress, tent
## 카드 얼굴에 표시하는 압축 문구 (한눈에 읽는 스캔용)
var effect_text: String = ""
## 도감·전투 상세 전체 설명에 표시하는 정확한 규칙 문구
var rules_text: String = ""
var keywords: Array[String] = []
var meta: Dictionary = {}

# 턴 내 행동 상태
var move_chances: int = 0
var attack_chances: int = 0
var moved_this_turn: bool = false
var active_used_this_turn: bool = false
var track_switched_this_turn: bool = false
var summoned_turn: int = 0
var hero_aura_hp_bonus: int = 0
var hero_summon_lock_turn: int = 0
var unboarded_turn: int = 0 # 수용 해제된 턴(해당 턴 이동 불가)
var temp_atk: int = 0 # 기동(+n) 등 턴 종료 시 소멸하는 임시 공격력
var pending_attack_boost: int = 0
var track_axis: String = "vertical" # vertical(세로) | horizontal(가로)
var speed: int = 0 # 열차 속력(n)
var maintenance_def_bonus: int = 0 # 정비기지 가로 태세 방어력+1 (기지 수만큼 중첩) 추적
var maintenance_def_broken_turn: int = -1 # 같은 턴 내 방어력 무한 재생 방지
var track_atk_aura: int = 0 # 급유기지 세로 태세 ATK+1 오라 추적
var immobile_until_turn: int = 0 # 이동 불가 유지 턴(turn_number <= immobile_until_turn 동안 이동 불가)
var satiety_atk: int = 0 # 오크 포만감(ATK)
var satiety_hp: int = 0 # 오크 포만감(HP)
var direct_dismantle_used_this_turn: bool = false # 직접해체 턴당 1회 사용 여부

# 3~4단계 아트워크/사운드 연결용 메타데이터
var art_path: String = ""
var vfx_key: String = ""
var sfx_key: String = ""


func clone_instance(new_id: int, new_owner: int) -> CardData:
	var c := CardData.new()
	c.id = new_id
	c.card_id = card_id
	c.collectible = collectible
	c.name = name
	c.category = category
	c.race = race
	c.owner = new_owner
	c.atk = atk
	c.hp = hp
	c.max_hp = max_hp
	c.defense = defense
	c.max_defense = max_defense
	c.innate_atk = innate_atk
	c.innate_hp = innate_hp
	c.innate_defense = innate_defense
	c.behavior = behavior
	c.building_type = building_type
	c.effect_text = effect_text
	c.rules_text = rules_text
	c.keywords = keywords.duplicate()
	c.meta = meta.duplicate(true)
	c.track_axis = "vertical"
	c.speed = int(meta.get("speed", speed))
	c.art_path = art_path
	c.vfx_key = vfx_key
	c.sfx_key = sfx_key
	return c


## 현재 턴 진행 상태(행동력·버프·오라·사용 횟수)까지 포함한 깊은 복제 (AI 시뮬레이션용)
func clone_runtime() -> CardData:
	var c := clone_instance(id, owner)
	c.move_chances = move_chances
	c.attack_chances = attack_chances
	c.moved_this_turn = moved_this_turn
	c.active_used_this_turn = active_used_this_turn
	c.track_switched_this_turn = track_switched_this_turn
	c.summoned_turn = summoned_turn
	c.hero_aura_hp_bonus = hero_aura_hp_bonus
	c.hero_summon_lock_turn = hero_summon_lock_turn
	c.unboarded_turn = unboarded_turn
	c.temp_atk = temp_atk
	c.pending_attack_boost = pending_attack_boost
	c.track_axis = track_axis
	c.speed = speed
	c.maintenance_def_bonus = maintenance_def_bonus
	c.maintenance_def_broken_turn = maintenance_def_broken_turn
	c.track_atk_aura = track_atk_aura
	c.immobile_until_turn = immobile_until_turn
	c.satiety_atk = satiety_atk
	c.satiety_hp = satiety_hp
	c.direct_dismantle_used_this_turn = direct_dismantle_used_this_turn
	return c


static func _db() -> GDScript:
	return load("res://scripts/core/CardDatabase.gd") as GDScript


static func parse_category(raw: Variant) -> Category:
	if typeof(raw) == TYPE_INT:
		return raw as Category
	match str(raw).to_lower():
		"building":
			return Category.BUILDING
		"magic":
			return Category.MAGIC
		_:
			return Category.UNIT


## 소환 마법이 필드의 유닛/건물로 자기 자신을 변환 (파괴 시 변환된 상태 그대로 묘지 이동)
func transform_from_summon_spec(spec: Dictionary) -> void:
	name = str(spec.get("name", name))
	category = parse_category(spec.get("category", Category.UNIT))
	atk = int(spec.get("atk", 0))
	hp = int(spec.get("hp", 1))
	max_hp = hp
	defense = int(spec.get("defense", 0))
	max_defense = defense
	behavior = str(spec.get("behavior", ""))
	building_type = str(spec.get("building_type", ""))
	effect_text = str(spec.get("effect_text", ""))
	rules_text = str(spec.get("rules_text", spec.get("effect_text", "")))
	if spec.has("art_path"):
		art_path = str(spec["art_path"])
	if spec.get("trap_retaliation_kill", false):
		meta["trap_retaliation_kill"] = true
	meta["transformed_from_summon"] = true


func get_effective_atk() -> int:
	return maxi(0, atk + temp_atk + pending_attack_boost)


func can_act() -> bool:
	if category == Category.UNIT:
		if behavior == "spirit":
			return move_chances > 0
		if bool(meta.get("no_attack", false)):
			return move_chances > 0
		return move_chances > 0 or (attack_chances > 0 and get_effective_atk() > 0)
	if category == Category.BUILDING:
		if building_type == "tent":
			return move_chances > 0
		if building_type == "fortress":
			return attack_chances > 0 and get_effective_atk() > 0
		return false
	return false


func is_meat() -> bool:
	return bool(meta.get("is_meat", false))


## 소멸성 토큰(고기, 사귀 등) 여부: 점령칸 집계에서 제외
func is_ephemeral_token() -> bool:
	return is_meat() or bool(meta.get("is_ephemeral_token", false)) or bool(meta.get("ephemeral", false))


## 턴 종료 정리 단계에서 만료되는 토큰 여부
func expires_at_turn_end() -> bool:
	return is_meat() or bool(meta.get("expires_at_turn_end", false))


func is_debris() -> bool:
	return bool(meta.get("is_debris", false))


func is_train() -> bool:
	return category == Category.UNIT and behavior == "train"


func is_hero() -> bool:
	return bool(meta.get("hero", false))


func is_tree() -> bool:
	return bool(meta.get("is_tree", false))


func allows_unit_coexist() -> bool:
	if category != Category.BUILDING:
		return false
	if is_tree():
		return int(meta.get("tree_stage", 1)) >= 2
	return bool(meta.get("allows_unit_coexist", false))


static func create_plain_tree(new_id: int, new_owner: int, stage: int = 1) -> CardData:
	var t := _make_template(
		"나무(씨앗)",
		Category.BUILDING,
		"treelord_elf",
		0, 1, 0,
		"", "statue",
		"성장",
		{"is_tree": true, "tree_stage": 1, "coexist_mode": "housing"},
		"res://assets/cards/elf_tree.png",
		"자동 성장"
	)
	t.id = new_id
	t.owner = new_owner
	# 고목 기준 고유 스탯 (3/3/0)
	t.innate_atk = 3
	t.innate_hp = 3
	t.innate_defense = 0
	if stage >= 2:
		t.set_tree_stage(stage)
	return t


func set_tree_stage(stage: int) -> void:
	var s := clampi(stage, 1, 3)
	meta["tree_stage"] = s
	if s == 1:
		name = "나무(씨앗)"
		atk = 0
		hp = 1
		max_hp = 1
		defense = 0
		max_defense = 0
		effect_text = "성장"
		rules_text = "자동 성장"
	elif s == 2:
		name = "나무(묘목)"
		atk = 0
		hp = 2
		max_hp = 2
		defense = 0
		max_defense = 0
		effect_text = "성장 · 수용"
		rules_text = "자동 성장 · 상시 수용"
	else:
		name = "나무"
		atk = innate_atk
		hp = innate_hp
		max_hp = innate_hp
		defense = innate_defense
		max_defense = innate_defense
		effect_text = "수용"
		rules_text = "상시 수용"


static func create_wind_spirit(new_id: int, new_owner: int) -> CardData:
	var s := _make_template(
		"바람 정령",
		Category.UNIT,
		"treelord_elf",
		0, 2, 0,
		"spirit", "",
		"액티브(자신 제물) 인접 8방 적 이동 불가 (현재 HP만큼)",
		{"is_wind_spirit": true, "spirit_sacrifice": {"label": "정령 희생"}},
		"res://assets/cards/elf_wind_spirit.png",
		"액티브(자신 제물, 턴당 1회) 인접 8방 적 1장에 현재 HP만큼 이동 불가 (HP 1 불가)"
	)
	s.id = new_id
	s.owner = new_owner
	return s


static func create_ent(new_id: int, new_owner: int, from_tree: CardData) -> CardData:
	var e := _make_template(
		"엔트",
		Category.UNIT,
		"treelord_elf",
		from_tree.atk, maxi(1, from_tree.hp), from_tree.defense,
		"warrior", "",
		"귀환",
		{"return": true, "mutated": true},
		"res://assets/cards/elf_ent.png",
		"반응 귀환으로 파괴 시 그 칸에 씨앗 나무 소환"
	)
	e.id = new_id
	e.owner = new_owner
	return e


static func create_meat(new_id: int, new_owner: int, victim: CardData) -> CardData:
	var m := _make_template(
		"고기",
		Category.BUILDING,
		"slaughter_orc",
		0,
		3,
		0,
		"",
		"statue",
		"해체 제물 · 턴 종료마다 HP 1 감소",
		{"is_meat": true, "freshness": 3, "meat_trigger_name": victim.name},
		"res://assets/cards/orc_meat.png",
		"상시 해체 제물 · 자동 턴 종료마다 HP 1 감소 (0이 되면 파괴)"
	)
	m.id = new_id
	m.owner = new_owner
	# 고기는 트리거 유닛의 고유 ATK/HP를 보유
	m.innate_atk = victim.innate_atk
	m.innate_hp = victim.innate_hp
	m.innate_defense = 0
	return m


static func create_hero(race: String, new_id: int, new_owner: int) -> CardData:
	return _db().create_hero_for_race(race, new_id, new_owner)


static func create_debris(new_id: int, new_owner: int) -> CardData:
	var d := _make_template(
		"잔해",
		Category.BUILDING,
		"rail_dwarf",
		0, 1, 0,
		"", "statue",
		"제물 · 기지 액티브",
		{"is_debris": true},
		"res://assets/cards/dwarf_debris.png",
		"상시 제물 · 기지 액티브에 사용"
	)
	d.id = new_id
	d.owner = new_owner
	return d


func get_subtype_label() -> String:
	if category == Category.UNIT:
		return BEHAVIOR_LABEL.get(behavior, "")
	if category == Category.BUILDING:
		return BUILDING_LABEL.get(building_type, "")
	if meta.get("magic_type", "") == "summon":
		return "소환 마법"
	return "일반 마법"


func get_category_label() -> String:
	return CATEGORY_LABEL.get(category, "")


func get_race_color() -> Color:
	var theme: Dictionary = _db().get_race_theme(race)
	return theme["border"]


func get_race_theme() -> Dictionary:
	return _db().get_race_theme(race)


static func _make_template(
	p_name: String,
	p_cat: Category,
	p_race: String,
	p_atk: int,
	p_hp: int,
	p_def: int,
	p_behavior: String,
	p_btype: String,
	p_effect: String,
	p_meta: Dictionary = {},
	p_art_path: String = "",
	p_rules: String = ""
) -> CardData:
	var c := CardData.new()
	c.name = p_name
	c.category = p_cat
	c.race = p_race
	c.atk = p_atk
	c.hp = p_hp
	c.max_hp = p_hp
	c.defense = p_def
	c.max_defense = p_def
	c.innate_atk = p_atk
	c.innate_hp = p_hp
	c.innate_defense = p_def
	c.behavior = p_behavior
	c.building_type = p_btype
	c.effect_text = p_effect
	c.rules_text = p_rules if not p_rules.is_empty() else p_effect
	c.meta = p_meta
	c.track_axis = "vertical"
	c.speed = int(p_meta.get("speed", 0))
	c.art_path = p_art_path
	return c


## JSON 데이터베이스(CardDatabase) 기반으로 종족 기본 덱 생성
static func build_sample_decks(race: String, owner_id: int, next_id_ref: Array) -> Dictionary:
	var db := _db()
	var ids: Array = db.get_default_deck_ids(race)
	return db.build_decks_from_card_ids(ids, owner_id, next_id_ref)


static func _alloc_id(next_id_ref: Array) -> int:
	var val: int = next_id_ref[0]
	next_id_ref[0] = val + 1
	return val
