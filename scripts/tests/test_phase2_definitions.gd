extends SceneTree

## Phase 2 정의/어댑터/전체 액티브 조회 검증
## - res://data/card_defs 30장 정의 로드 및 role 어휘 고정
## - 읽기 전용 복사 / meta 변환 어댑터 / 변환 불가 폴백
## - 사용 불가 포함 전체 액티브 목록(엔진 읽기 전용 조회)

const DB := preload("res://scripts/core/CardDefinitionDatabase.gd")
const Adapter := preload("res://scripts/core/CardDefinitionAdapter.gd")

var passed := 0
var failed := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] ", msg)


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_definition_files()
	_test_adapter()
	await _test_engine_query()
	print("Phase 2 Definitions Test Summary: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _test_definition_files() -> void:
	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	db.reload()
	DB.reload()
	_check(DB.get_invalid_files().is_empty(), "모든 정의 JSON의 schema_version=1")
	var ids := DB.get_all_ids()
	_check(ids.size() == 30, "정의 카드 수 = 30 (종족별 10장): 실제 %d" % ids.size())
	for rid in db.get_race_ids():
		for c: CardData in db.get_cards_by_race(rid, false):
			_check(DB.has_definition(c.card_id), "%s 정의 존재" % c.card_id)
	var roles_ok := true
	var structure_ok := true
	var keywords: Dictionary = db.get_keywords()
	for cid in ids:
		var d := DB.get_definition(cid)
		if not d.has("passives") or not d.has("actives") or not d.has("keywords"):
			structure_ok = false
		for kw in d.get("keywords", []):
			if not keywords.has(str(kw)):
				structure_ok = false
		for part in ["passives", "actives"]:
			for raw in d.get(part, []):
				var entry: Dictionary = raw
				if not entry.has("id") or not entry.has("effect"):
					structure_ok = false
				if part == "actives" and (not entry.has("destructive") or not entry.has("targets")):
					structure_ok = false
				for raw_t in entry.get("targets", []):
					var t: Dictionary = raw_t
					if not DB.is_valid_role(str(t.get("role", ""))):
						roles_ok = false
	_check(structure_ok, "passives/actives/keywords + destructive/targets 구조 완전")
	_check(roles_ok, "role 어휘는 ally/enemy/empty/building/unit/line/self만 사용")

	var d1 := DB.get_definition("dwarf_armored_train")
	d1["keywords"].append("TEST_MUTATION")
	var d2 := DB.get_definition("dwarf_armored_train")
	_check(not (d2.get("keywords", []) as Array).has("TEST_MUTATION"), "정의 반환값은 깊은 복사(읽기 전용)")


func _test_adapter() -> void:
	var c := CardData.new()
	c.card_id = "test_unknown_card"
	c.meta = {"switch_track": true, "slaughter": true, "mystery_key": 7}
	var d := Adapter.from_meta(c)
	var active_ids: Array[String] = []
	for raw in d.get("actives", []):
		active_ids.append(str((raw as Dictionary).get("id", "")))
	var passive_ids: Array[String] = []
	for raw in d.get("passives", []):
		passive_ids.append(str((raw as Dictionary).get("id", "")))
	_check(active_ids.has("switch_track") and passive_ids.has("slaughter"), "알려진 meta 키는 구조로 변환")
	_check(bool(d.get("fallback", false)) and (d.get("unmapped_meta", []) as Array).has("mystery_key"), \
		"알 수 없는 meta 키는 fallback 표시")

	var c2 := CardData.new()
	c2.card_id = "test_known_card"
	c2.meta = {"switch_track": true}
	var d2 := Adapter.from_meta(c2)
	_check(not bool(d2.get("fallback", true)), "알려진 키만 있으면 폴백 아님")

	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	var real: CardData = db.create_card_instance("dwarf_armored_train", 9801, 1)
	var d3 := Adapter.for_card(real)
	_check(str(d3.get("source", "")) == "definition", "JSON 정의가 있으면 정의 우선")
	_check((d3.get("actives", []) as Array).size() >= 1, "정의에서 액티브 목록 제공")


func _test_engine_query() -> void:
	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	var eng := GameEngine.new()
	eng.start_new_game("rail_dwarf", "slaughter_orc")
	var card: CardData = db.create_card_instance("dwarf_armored_train", 9901, 1)
	card.move_chances = 1
	card.attack_chances = 1
	eng.set_card_at(3, 0, card)
	eng.current_player = 1
	eng.phase = GameEngine.Phase.PLAY

	var enabled := eng.get_active_specs(card.id)
	var all := eng.get_all_active_specs(card.id)
	_check(all.size() >= enabled.size(), "전체 목록 >= 사용 가능 목록")
	var found_enabled := false
	for sp in all:
		if str(sp.get("id", "")) == "switch_track" and bool(sp.get("enabled", false)):
			found_enabled = true
			_check(str(sp.get("effect", {}).get("type", "")) == "switch_track", "정의 effect가 조회에 포함")
	_check(found_enabled, "사용 가능 액티브는 enabled=true")

	card.track_switched_this_turn = true
	var all2 := eng.get_all_active_specs(card.id)
	var found_disabled := false
	for sp in all2:
		if str(sp.get("id", "")) == "switch_track":
			found_disabled = true
			_check(not bool(sp.get("enabled", true)), "사용 완료 액티브는 enabled=false")
			_check(str(sp.get("reason", "")) != "", "비활성 사유 존재")
	_check(found_disabled, "사용 불가 액티브도 전체 목록에 포함")
	var before := eng.get_active_specs(card.id).size()
	_check(before == enabled.size() - 1, "기존 get_active_specs 동작은 변경되지 않음")
