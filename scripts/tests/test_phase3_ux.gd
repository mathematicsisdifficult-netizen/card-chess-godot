extends SceneTree

## Phase 3 자동 검증 테스트
## - GameSession 모드 분기 (AI / Local 2P / Tutorial)
## - ProfileStore 튜토리얼 클리어 저장/로드/초기화
## - TutorialStages 4스테이지 전원 실제 GameEngine 클리어 검증
## - 신규 UI 스크립트(StatsModal, TutorialSelectModal, BattleOverlayController, MainMenu, BattleScene) 컴파일/로드 검증

var passed := 0
var failed := 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] ", msg)


func _initialize() -> void:
	_test_game_session_modes()
	_test_profile_store_tutorials()
	_test_tutorial_all_25_stages_setup()
	_test_tutorial_key_flows()
	_test_strategy_tutorials()
	_test_ui_scripts_load()

	print("Phase 3 UX/Modes/Tutorial Test Summary: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _test_game_session_modes() -> void:
	var sess := load("res://scripts/core/GameSession.gd") as GDScript
	sess.match_mode = "ai"
	_assert(not sess.is_local_2p() and not sess.is_tutorial(), "Default mode is AI")
	sess.match_mode = "local_2p"
	_assert(sess.is_local_2p() and not sess.is_tutorial(), "Local 2P mode helper works")
	sess.match_mode = "tutorial"
	_assert(sess.is_tutorial() and not sess.is_local_2p(), "Tutorial mode helper works")
	sess.match_mode = "ai"


func _test_profile_store_tutorials() -> void:
	var ps := load("res://scripts/core/ProfileStore.gd") as GDScript
	var tmp_cfg := "user://test_p3_settings.cfg"
	var tmp_prof := "user://test_p3_profile.json"
	ps.load_all(tmp_cfg, tmp_prof)
	ps.reset_profile(tmp_prof)

	_assert(ps.get_completed_tutorial_count() == 0, "Tutorial count starts at 0 after reset")
	_assert(not ps.is_tutorial_completed("tut_1_capture"), "Stage 1 not yet completed")

	ps.mark_tutorial_completed("tut_1_capture", tmp_prof)
	ps.mark_tutorial_completed("tut_1_capture", tmp_prof) # 중복 방지 확인
	ps.mark_tutorial_completed("tut_3_train_demolition", tmp_prof)
	_assert(ps.get_completed_tutorial_count() == 2, "Tutorial count deduplicates and saves 2 entries")

	# 로컬 2P 전적 기록 확인
	ps.record_match("slaughter_orc", "rail_dwarf", 2, "local_2p", 11, tmp_prof)
	_assert(ps.recent_matches.size() == 1 and str(ps.recent_matches[0]["difficulty"]) == "local_2p", "Local 2P match recorded in recent_matches")

	# 파일에서 다시 로드해 영속성 검증
	ps.load_all(tmp_cfg, tmp_prof)
	_assert(ps.is_tutorial_completed("tut_1_capture"), "Stage 1 persisted across reload")
	_assert(ps.is_tutorial_completed("tut_3_train_demolition"), "Stage 3 persisted across reload")
	_assert(ps.get_completed_tutorial_count() == 2, "Reloaded tutorial count == 2")

	ps.reset_profile(tmp_prof)
	_assert(ps.get_completed_tutorial_count() == 0, "reset_profile clears completed_tutorials")


func _test_tutorial_all_25_stages_setup() -> void:
	var ts := load("res://scripts/core/TutorialStages.gd") as GDScript
	_assert(ts.get_categories().size() == 5, "Tutorial has 5 categories (0..4)")
	_assert(ts.get_stage_count() == 39, "Tutorial has 39 stages (25 beginner + 14 strategy)")
	for i in range(ts.get_stage_count()):
		var st: Dictionary = ts.get_stage(i)
		var eng := GameEngine.new()
		var evs: Array = ts.setup_stage(eng, i)
		_assert(not evs.is_empty(), "Stage %s emits setup events" % str(st["id"]))
		_assert(not ts.check_step_completed(eng, i, 0), "Stage %s step 0 not cleared initially" % str(st["id"]))
		_assert(str(st.get("summary", "")) != "", "Stage %s has completion summary" % str(st["id"]))


func _test_tutorial_key_flows() -> void:
	var ts := load("res://scripts/core/TutorialStages.gd") as GDScript

	# 0.1 배치와 드로우
	var idx01: int = ts.get_stage_index_by_id("tut_0_1_deploy_draw")
	var e01 := GameEngine.new()
	ts.setup_stage(e01, idx01)
	e01.draw_card(1, CardData.Category.UNIT)
	_assert(ts.check_step_completed(e01, idx01, 0), "0.1 step 0 cleared by drawing unit card")
	e01.play_card(1, (e01.hands[1][0] as CardData).id, 3, 0)
	_assert(ts.check_objective(e01, idx01), "0.1 cleared by placing drawn card on home row")

	# 0.4 승리 규칙 (9칸 점령)
	var idx04: int = ts.get_stage_index_by_id("tut_0_4_victory_rules")
	var e04 := GameEngine.new()
	ts.setup_stage(e04, idx04)
	e04.play_card(1, (e04.hands[1][0] as CardData).id, 3, 0)
	_assert(ts.check_objective(e04, idx04), "0.4 cleared by 9-tile capture victory")

	# 0.6 수용과 수용 해제
	var idx06: int = ts.get_stage_index_by_id("tut_0_6_housing")
	var e06 := GameEngine.new()
	ts.setup_stage(e06, idx06)
	var p06 := e06.get_unit_at(3, 2)
	e06.move_piece(p06.id, 3, 1)
	_assert(ts.check_step_completed(e06, idx06, 0), "0.6 step 0 cleared by housing into temple")
	e06.execute_active(p06.id, "unboard", Vector2i(3, 2))
	_assert(ts.check_objective(e06, idx06), "0.6 cleared by unboarding from temple")

	# 0.7 프로모션
	var idx07: int = ts.get_stage_index_by_id("tut_0_7_promotion")
	var e07 := GameEngine.new()
	ts.setup_stage(e07, idx07)
	var u07 := e07.get_unit_at(0, 1)
	e07.execute_active(u07.id, "promote")
	_assert(ts.check_objective(e07, idx07), "0.7 cleared by promoting on enemy home row")

	# 0.8 데스드로우 (강제계가)
	var idx08: int = ts.get_stage_index_by_id("tut_0_8_dead_draw")
	var e08 := GameEngine.new()
	ts.setup_stage(e08, idx08)
	e08.end_turn()
	_assert(e08.forced_reckoning_final_turn and not e08.is_game_over, "0.8 P1 request sets forced_reckoning_final_turn")
	e08.end_turn()
	_assert(ts.check_objective(e08, idx08), "0.8 cleared when P1 wins by forced reckoning")

	# 1.3 도살과 고기
	var idx13: int = ts.get_stage_index_by_id("tut_1_3_slaughter_meat")
	var e13 := GameEngine.new()
	ts.setup_stage(e13, idx13)
	e13.attack_piece(e13.get_unit_at(2, 1).id, 1, 1)
	_assert(ts.check_objective(e13, idx13), "1.3 cleared by combat kill spawning meat")

	# 1.4 해체와 직접해체
	var idx14: int = ts.get_stage_index_by_id("tut_1_4_dismantle")
	var e14 := GameEngine.new()
	ts.setup_stage(e14, idx14)
	var wb := e14.get_building_at(3, 0)
	e14.execute_active(wb.id, "dismantle", Vector2i(1, 1), Vector2i(2, 1))
	_assert(ts.check_step_completed(e14, idx14, 0), "1.4 step 0 cleared by butcher dismantle")
	var wh := e14.get_unit_at(2, 3)
	e14.execute_active(wh.id, "direct_dismantle", Vector2i(1, 3))
	_assert(ts.check_objective(e14, idx14), "1.4 cleared by hero aura direct dismantle")

	# 2.1 엘프 기본 유닛 (수용 중 액티브)
	var idx21: int = ts.get_stage_index_by_id("tut_2_1_elf_units")
	var e21 := GameEngine.new()
	ts.setup_stage(e21, idx21)
	var fp21 := e21.get_unit_at(3, 2)
	e21.move_piece(fp21.id, 3, 1)
	_assert(ts.check_step_completed(e21, idx21, 0), "2.1 step 0 cleared by housing priest")
	e21.execute_active(fp21.id, "priest_plant_seed", Vector2i(2, 1))
	_assert(ts.check_objective(e21, idx21), "2.1 cleared by using plant_seed while housed")

	# 2.3 귀환과 귀환 부여
	var idx23: int = ts.get_stage_index_by_id("tut_2_3_return")
	var e23 := GameEngine.new()
	ts.setup_stage(e23, idx23)
	e23.attack_piece(e23.get_unit_at(2, 0).id, 1, 0)
	_assert(ts.check_step_completed(e23, idx23, 0), "2.3 step 0 cleared by ally return on trap")
	var ft23 := e23.get_building_at(3, 2)
	e23.execute_active(ft23.id, "temple_enemy_return_grant", Vector2i(1, 3))
	e23.attack_piece(e23.get_unit_at(2, 3).id, 1, 3)
	_assert(ts.check_objective(e23, idx23), "2.3 cleared by granting enemy return and killing enemy")

	# 2.4 나무의 성장
	var idx24: int = ts.get_stage_index_by_id("tut_2_4_tree_growth")
	var e24 := GameEngine.new()
	ts.setup_stage(e24, idx24)
	e24.end_turn()
	e24.end_turn()
	_assert(ts.check_step_completed(e24, idx24, 0), "2.4 step 0 cleared when seed grows to sapling")
	e24.end_turn()
	e24.end_turn()
	_assert(ts.check_objective(e24, idx24), "2.4 cleared when sapling grows to elder tree")

	# 3.1 속도와 노선
	var idx31: int = ts.get_stage_index_by_id("tut_3_1_dwarf_speed_track")
	var e31 := GameEngine.new()
	ts.setup_stage(e31, idx31)
	var tr31 := e31.get_unit_at(3, 1)
	e31.move_piece(tr31.id, 1, 1)
	_assert(ts.check_step_completed(e31, idx31, 0), "3.1 step 0 cleared by moving 2 cells vertically")
	e31.execute_active(tr31.id, "switch_track")
	_assert(ts.check_objective(e31, idx31), "3.1 cleared by switching track axis")

	# 3.2 드워프 기본 유닛 (철거 + 잔해)
	var idx32: int = ts.get_stage_index_by_id("tut_3_2_dwarf_units")
	var e32 := GameEngine.new()
	ts.setup_stage(e32, idx32)
	var tr32 := e32.get_unit_at(3, 1)
	e32.move_piece(tr32.id, 2, 1)
	_assert(ts.check_step_completed(e32, idx32, 0), "3.2 step 0 cleared by moving train")
	e32.attack_piece(tr32.id, 1, 1)
	_assert(ts.check_objective(e32, idx32), "3.2 cleared by demolishing building into debris")

	# 3.3 드워프 영웅 (폭주 열차 논스톱)
	var idx33: int = ts.get_stage_index_by_id("tut_3_3_dwarf_hero")
	var e33 := GameEngine.new()
	ts.setup_stage(e33, idx33)
	var tr33 := e33.get_unit_at(3, 1)
	e33.execute_active(tr33.id, "nonstop_ram", Vector2i(0, 1))
	_assert(ts.check_objective(e33, idx33), "3.3 cleared by nonstop ramming to (0,1)")


func _test_strategy_tutorials() -> void:
	var ts := load("res://scripts/core/TutorialStages.gd") as GDScript
	var strat_stages: Array[Dictionary] = ts.get_stages_in_category(4)
	_assert(strat_stages.size() == 14, "Category 4 (Strategy) has 14 sub-tutorials")
	for st in strat_stages:
		var topic := str(st.get("topic", ""))
		_assert(topic in ["기초 판단", "운영법", "오프닝", "상대별 대응"], "Strategy stage %s has valid topic: %s" % [str(st["id"]), topic])

	# 4.0.2 카드 선택과 사용 우선순위: 3종 더미 선택 가능 + 손패 선택 자유
	var idx402: int = ts.get_stage_index_by_id("tut_4_0_2_card_priority")
	var e402 := GameEngine.new()
	ts.setup_stage(e402, idx402)
	e402.draw_card(1, CardData.Category.MAGIC)
	_assert(ts.check_step_completed(e402, idx402, 0), "4.0.2 step 0 accepts choosing MAGIC pile")
	e402.play_card(1, (e402.hands[1][0] as CardData).id, 3, 0)
	_assert(ts.check_objective(e402, idx402), "4.0.2 cleared by playing chosen card")

	# 4.1.2 오크 오프닝: A안과 B안 모두 허용
	var idx412: int = ts.get_stage_index_by_id("tut_4_1_2_orc_opening")
	var e412a := GameEngine.new()
	ts.setup_stage(e412a, idx412)
	e412a.play_card(1, (e412a.hands[1][0] as CardData).id, 3, 1)
	_assert(ts.check_objective(e412a, idx412), "4.1.2 accepts Plan A (unit opening)")
	var e412b := GameEngine.new()
	ts.setup_stage(e412b, idx412)
	e412b.play_card(1, (e412b.hands[1][1] as CardData).id, 3, 0)
	_assert(ts.check_objective(e412b, idx412), "4.1.2 accepts Plan B (building opening)")

	# 4.2.2 엘프 오프닝: A안과 B안 모두 허용
	var idx422: int = ts.get_stage_index_by_id("tut_4_2_2_elf_opening")
	var e422a := GameEngine.new()
	ts.setup_stage(e422a, idx422)
	e422a.play_card(1, (e422a.hands[1][0] as CardData).id, 3, 1)
	_assert(ts.check_objective(e422a, idx422), "4.2.2 accepts Plan A (priest opening)")
	var e422b := GameEngine.new()
	ts.setup_stage(e422b, idx422)
	e422b.play_card(1, (e422b.hands[1][1] as CardData).id, 3, 2)
	_assert(ts.check_objective(e422b, idx422), "4.2.2 accepts Plan B (temple opening)")

	# 4.3.2 드워프 오프닝: A안과 B안 모두 허용
	var idx432: int = ts.get_stage_index_by_id("tut_4_3_2_dwarf_opening")
	var e432a := GameEngine.new()
	ts.setup_stage(e432a, idx432)
	e432a.play_card(1, (e432a.hands[1][0] as CardData).id, 3, 1)
	_assert(ts.check_objective(e432a, idx432), "4.3.2 accepts Plan A (train opening)")
	var e432b := GameEngine.new()
	ts.setup_stage(e432b, idx432)
	e432b.play_card(1, (e432b.hands[1][1] as CardData).id, 3, 0)
	_assert(ts.check_objective(e432b, idx432), "4.3.2 accepts Plan B (depot opening)")

	# 6개 상대별 대응 시나리오 검증
	var idx413: int = ts.get_stage_index_by_id("tut_4_1_3_orc_vs_elf")
	var e413 := GameEngine.new()
	ts.setup_stage(e413, idx413)
	e413.execute_active(e413.get_unit_at(3, 2).id, "hook_grab", Vector2i(0, 2), Vector2i(2, 2))
	_assert(ts.check_objective(e413, idx413), "4.1.3 Orc vs Elf accepts hook grab response")

	var idx414: int = ts.get_stage_index_by_id("tut_4_1_4_orc_vs_dwarf")
	var e414 := GameEngine.new()
	ts.setup_stage(e414, idx414)
	e414.play_card(1, (e414.hands[1][0] as CardData).id, 2, 1)
	_assert(ts.check_objective(e414, idx414), "4.1.4 Orc vs Dwarf accepts trap placement")

	var idx423: int = ts.get_stage_index_by_id("tut_4_2_3_elf_vs_orc")
	var e423 := GameEngine.new()
	ts.setup_stage(e423, idx423)
	e423.play_card(1, (e423.hands[1][0] as CardData).id, 1, 2)
	_assert(ts.check_objective(e423, idx423), "4.2.3 Elf vs Orc accepts thunder cast")

	var idx424: int = ts.get_stage_index_by_id("tut_4_2_4_elf_vs_dwarf")
	var e424 := GameEngine.new()
	ts.setup_stage(e424, idx424)
	e424.execute_active(e424.get_unit_at(2, 0).id, "spirit_sacrifice", Vector2i(1, 1))
	_assert(ts.check_objective(e424, idx424), "4.2.4 Elf vs Dwarf accepts spirit sacrifice immobilize")

	var idx433: int = ts.get_stage_index_by_id("tut_4_3_3_dwarf_vs_orc")
	var e433 := GameEngine.new()
	ts.setup_stage(e433, idx433)
	e433.play_card(1, (e433.hands[1][0] as CardData).id, 0, 2)
	_assert(ts.check_objective(e433, idx433), "4.3.3 Dwarf vs Orc accepts demolish on butcher")

	var idx434: int = ts.get_stage_index_by_id("tut_4_3_4_dwarf_vs_elf")
	var e434 := GameEngine.new()
	ts.setup_stage(e434, idx434)
	e434.play_card(1, (e434.hands[1][0] as CardData).id, 0, 1)
	_assert(ts.check_objective(e434, idx434), "4.3.4 Dwarf vs Elf accepts demolish on housed temple")


func _test_ui_scripts_load() -> void:
	var paths := [
		"res://scripts/ui/StatsModal.gd",
		"res://scripts/ui/TutorialSelectModal.gd",
		"res://scripts/ui/BattleOverlayController.gd",
		"res://scripts/ui/MainMenu.gd",
		"res://scripts/ui/BattleScene.gd",
	]
	for p in paths:
		var scr := load(p) as GDScript
		_assert(scr != null and scr.can_instantiate(), "Script loads cleanly: %s" % p)

	# MainMenu 최소 높이가 720p 뷰포트 내에 여유 있게 들어가는지 검증
	var mm_scene := load("res://scenes/MainMenu.tscn") as PackedScene
	var mm := mm_scene.instantiate() as Control
	root.add_child(mm)
	if mm.get_child_count() == 0:
		mm.call("_build_ui")
		mm.call("_refresh_selection_ui")
	var max_child_min_y := 0.0
	for ch in mm.get_children():
		if ch is MarginContainer:
			max_child_min_y = maxf(max_child_min_y, (ch as Control).get_combined_minimum_size().y)
	_assert(max_child_min_y > 100.0 and max_child_min_y <= 720.0, "MainMenu layout fits within 720p viewport height (min_y=%.1f)" % max_child_min_y)
	mm.queue_free()
