extends SceneTree

## 제물 / 제물 소환 규칙 정리 단위 테스트
## - 같은 제물을 대상으로 여러 제물 소환 효과가 경합 시 턴 소유자만 발동
## - 패배한 제물 소환(도살 등)은 턴당 횟수 및 파괴 연출을 소모하지 않음
## - 동일 턴 소유자 내에서는 능동 제물 소환(프로모션 등) > 패시브 제물 소환(귀환 등)

var passed := 0
var failed := 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] ", msg)


func _init() -> void:
	_test_slaughter_vs_return_turn_owner()
	_test_active_promote_beats_same_owner_return()
	_test_butcher_vs_return_on_kill_turn_owner()
	_test_pure_tribute_does_not_chain_return()
	print("Tribute Summon Rules Test Summary: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _make_engine(p1_race: String, p2_race: String) -> GameEngine:
	var eng := GameEngine.new()
	eng.start_new_game(p1_race, p2_race)
	eng.phase = GameEngine.Phase.PLAY
	return eng


func _test_slaughter_vs_return_turn_owner() -> void:
	# 1) 오크 턴(P1): 오크(도살)가 엘프(귀환)를 처치 -> 턴 소유자(P1) 도살 승리
	var eng := _make_engine("slaughter_orc", "treelord_elf")
	eng.current_player = 1
	var orc := CardDatabase.create_card_instance("orc_double_blade", eng._alloc_id(), 1)
	var elf := CardDatabase.create_card_instance("elf_sun_priest", eng._alloc_id(), 2)
	elf.meta["return"] = true
	elf.hp = 2
	orc.attack_chances = 1
	eng.set_card_at(2, 1, orc)
	eng.set_card_at(1, 1, elf)
	var evs := eng.attack_piece(orc.id, 1, 1)
	var spawned_b := eng.get_building_at(1, 1)
	_assert(spawned_b != null and spawned_b.is_meat() and spawned_b.owner == 1, "오크 턴: 도살 vs 귀환 경합 시 턴 소유자(오크) 고기 소환")
	_assert(bool(eng.slaughter_used_this_turn.get(1, false)), "오크 턴: 승리한 도살은 턴당 1회 소모")
	var has_cleaver := false
	for ev in evs:
		if ev.type == GameEvent.Type.DESTROY and str(ev.payload.get("fx_tag", "")) == "slaughter_cleaver":
			has_cleaver = true
	_assert(has_cleaver, "오크 턴: 도살 승리 시 slaughter_cleaver 연출 적용")

	# 2) 엘프 턴(P2): 엘프(귀환)가 오크(도살)에게 반격으로 사망 -> 턴 소유자(P2) 귀환 승리 & 오크 도살 미소모
	var eng2 := _make_engine("slaughter_orc", "treelord_elf")
	eng2.current_player = 2
	var orc2 := CardDatabase.create_card_instance("orc_double_blade", eng2._alloc_id(), 1)
	var elf2 := CardDatabase.create_card_instance("elf_sun_priest", eng2._alloc_id(), 2)
	elf2.meta["return"] = true
	elf2.hp = 2
	elf2.attack_chances = 1
	eng2.set_card_at(2, 1, orc2)
	eng2.set_card_at(1, 1, elf2)
	# 엘프가 오크를 공격 후 반격으로 엘프가 사망하는 상황 직접 재현
	var evs2 := eng2._apply_damage(elf2, 3, 1, 1, false, orc2, true)
	var spawned_b2 := eng2.get_building_at(1, 1)
	_assert(spawned_b2 != null and spawned_b2.is_tree() and spawned_b2.owner == 2, "엘프 턴: 귀환 vs 도살 경합 시 턴 소유자(엘프) 나무 소환")
	_assert(not bool(eng2.slaughter_used_this_turn.get(1, false)), "엘프 턴: 경합 패배한 오크 도살은 턴당 1회 미소모")
	var has_cleaver2 := false
	for ev in evs2:
		if ev.type == GameEvent.Type.DESTROY and str(ev.payload.get("fx_tag", "")) == "slaughter_cleaver":
			has_cleaver2 = true
	_assert(not has_cleaver2, "엘프 턴: 도살 패배 시 slaughter_cleaver 연출 미적용")


func _test_active_promote_beats_same_owner_return() -> void:
	# 같은 턴 소유자 내에서 능동 제물 소환(영웅 프로모션) > 패시브 제물 소환(귀환)
	var eng := _make_engine("treelord_elf", "slaughter_orc")
	eng.current_player = 1
	var priest := CardDatabase.create_card_instance("elf_sun_priest", eng._alloc_id(), 1)
	priest.meta["return"] = true
	eng.set_card_at(0, 0, priest)
	eng.execute_active(priest.id, "promote")
	var u := eng.get_unit_at(0, 0)
	var b := eng.get_building_at(0, 0)
	_assert(u != null and bool(u.meta.get("hero", false)), "귀환 부여 아군 프로모션 시 능동 제물 소환(영웅) 우선 발동")
	_assert(b == null, "귀환 부여 아군 프로모션 시 패시브 귀환 나무는 발동하지 않음")


func _test_butcher_vs_return_on_kill_turn_owner() -> void:
	# 엘프 턴(P1): 숲의 사원 귀환 부여를 받은 오크 유닛이 오크 푸줏간과 함께 파괴 -> 턴 소유자(P1) 귀환 승리
	var eng := _make_engine("treelord_elf", "slaughter_orc")
	eng.current_player = 1
	var forest_temple := CardDatabase.create_card_instance("elf_forest_temple", eng._alloc_id(), 1)
	var orc_unit := CardDatabase.create_card_instance("orc_double_blade", eng._alloc_id(), 2)
	var butcher := CardDatabase.create_card_instance("orc_orc_butcher", eng._alloc_id(), 2)
	eng.set_card_at(3, 1, forest_temple)
	eng.set_card_at(1, 1, orc_unit)
	eng.set_card_at(0, 3, butcher)
	eng.execute_active(forest_temple.id, "temple_enemy_return_grant", Vector2i(1, 1))
	eng._apply_damage(orc_unit, 10, 1, 1, true, forest_temple, true)
	var b := eng.get_building_at(1, 1)
	_assert(b != null and b.is_tree() and b.owner == 1, "엘프 턴: 숲의 사원 귀환 부여 vs 오크 푸줏간 경합 시 턴 소유자(엘프) 나무 소환")


func _test_pure_tribute_does_not_chain_return() -> void:
	# 단순 제물(뼈와 살 등) 소비 시 패시브 제물 소환(귀환) 미연쇄
	var eng := _make_engine("slaughter_orc", "treelord_elf")
	eng.current_player = 1
	var orc := CardDatabase.create_card_instance("orc_double_blade", eng._alloc_id(), 1)
	var elf := CardDatabase.create_card_instance("elf_sun_priest", eng._alloc_id(), 2)
	elf.meta["return"] = true
	elf.hp = 1
	eng.set_card_at(2, 1, orc)
	eng.set_card_at(1, 1, elf)
	var spell := CardDatabase.create_card_instance("orc_bone_and_flesh", eng._alloc_id(), 1)
	eng.hands[1].append(spell)
	eng.play_card(1, spell.id, 1, 1, 2, 1)
	_assert(eng.get_unit_at(1, 1) == null and eng.get_building_at(1, 1) == null, "단순 제물(뼈와 살) 소비 시 귀환 나무 연쇄 소환 차단")
	_assert(orc.atk == orc.innate_atk + elf.innate_hp, "단순 제물(뼈와 살) 파괴 후 아군 ATK 정상 부여")
