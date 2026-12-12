extends SceneTree

## Phase 3 자동 검증 테스트
## - GameSession 모드 분기 (AI / Local 2P / Tutorial)
## - ProfileStore 튜토리얼 클리어 저장/로드/초기화
## - TutorialStages 4스테이지 전원 실제 GameEngine 클리어 검증
## - 신규 UI 스크립트(StatsModal, TutorialSelectModal, BattleOverlayController, MainMenu, BattleScene) 컴파일/로드 검증

var passed := 0
var failed := 0
var practice_requested_seen := false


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
	_test_guided_basic_tutorials()
	_test_demo_replay_state()
	_test_retry_and_multistep_chaining()
	_test_strategy_tutorials()
	_test_ui_scripts_load()
	await _test_practice_entry()
	await _test_board_token_art_after_placement()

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
	_assert(ts.get_categories().size() == 4, "Tutorial has 4 learning categories")
	var basic_ids := [
		"tut_0_0_start", "tut_0_2_action_pips", "tut_0_2_basic_move", "tut_0_3_combat_capture",
		"tut_0_1_deploy_draw", "tut_0_4_victory_rules", "tut_0_5_passive_active", "tut_0_6_housing",
		"tut_0_7_promotion", "tut_0_8_dead_draw",
	]
	var basic_stages: Array[Dictionary] = ts.get_stages_in_category(0)
	_assert(basic_stages.size() == 10, "Basic category retains all 10 original stages")
	for i in range(mini(basic_ids.size(), basic_stages.size())):
		_assert(str(basic_stages[i].get("id", "")) == basic_ids[i], "Basic course order at position %d" % i)
		if i > 0:
			_assert(int(basic_stages[i].get("stage_idx", -2)) == int(basic_stages[i - 1].get("stage_idx", -1)) + 1, "Basic stages continue sequentially")
	var race_stages: Array[Dictionary] = ts.get_stages_in_category(1)
	_assert(race_stages.size() == 16, "Race category combines the 16 race lessons")
	_assert(str(race_stages[0].get("id", "")) == "tut_1_3_slaughter_meat", "Orc core mechanic comes first")
	_assert(str(race_stages[1].get("id", "")) == "tut_2_4_tree_growth", "Elf core mechanic comes first")
	_assert(str(race_stages[2].get("id", "")) == "tut_3_1_dwarf_speed_track", "Dwarf core mechanic comes first")
	_assert(int(race_stages[0].get("stage_idx", -1)) < int(race_stages[1].get("stage_idx", -1)) and int(race_stages[1].get("stage_idx", -1)) < int(race_stages[2].get("stage_idx", -1)), "Race core mechanics also follow the visible order in sequential progression")
	_assert(ts.get_stages_in_category(2).is_empty(), "Practice category is a single guided match entry")
	_assert(ts.get_stages_in_category(3).size() == 14, "Strategy category retains all 14 lessons")
	_assert(ts.get_stage_count() == 40, "Tutorial has 40 stages (26 beginner + 14 strategy)")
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

	# 0.2 카드 위 색 점 보기
	var idx02: int = ts.get_stage_index_by_id("tut_0_2_action_pips")
	var e02 := GameEngine.new()
	var evs02: Array = ts.setup_stage(e02, idx02)
	_assert(not evs02.is_empty(), "0.2 emits setup events")
	_assert(not ts.check_step_completed(e02, idx02, 0), "0.2 not cleared initially")
	var u02 := e02.get_unit_at(3, 1)
	_assert(u02 != null and u02.card_id == "orc_double_blade", "0.2 has ally warrior")
	_assert(u02.move_chances > 0 and u02.attack_chances > 0, "0.2 shows move and attack pips")
	_assert(e02.move_piece(u02.id, 3, 0).size() > 0, "0.2 accepts guided move")
	_assert(ts.check_step_completed(e02, idx02, 0), "0.2 cleared after moving to highlighted cell")

	# 0.5 승리 규칙 (9칸 점령)
	var idx04: int = ts.get_stage_index_by_id("tut_0_4_victory_rules")
	var e04 := GameEngine.new()
	ts.setup_stage(e04, idx04)
	e04.play_card(1, (e04.hands[1][0] as CardData).id, 3, 0)
	_assert(ts.check_objective(e04, idx04), "0.5 cleared by 9-tile capture victory")

	# 0.7 수용과 수용 해제
	var idx06: int = ts.get_stage_index_by_id("tut_0_6_housing")
	var e06 := GameEngine.new()
	ts.setup_stage(e06, idx06)
	var p06 := e06.get_unit_at(3, 2)
	e06.move_piece(p06.id, 3, 1)
	_assert(ts.check_step_completed(e06, idx06, 0), "0.7 step 0 cleared by housing into temple")
	e06.execute_active(p06.id, "unboard", Vector2i(3, 2))
	_assert(ts.check_objective(e06, idx06), "0.7 cleared by unboarding from temple")

	# 0.8 프로모션
	var idx07: int = ts.get_stage_index_by_id("tut_0_7_promotion")
	var e07 := GameEngine.new()
	ts.setup_stage(e07, idx07)
	var u07 := e07.get_unit_at(0, 1)
	e07.execute_active(u07.id, "promote")
	_assert(ts.check_objective(e07, idx07), "0.8 cleared by promoting on enemy home row")

	# 0.9 데스드로우 (강제계가)
	var idx08: int = ts.get_stage_index_by_id("tut_0_8_dead_draw")
	var e08 := GameEngine.new()
	ts.setup_stage(e08, idx08)
	e08.end_turn()
	_assert(e08.forced_reckoning_final_turn and not e08.is_game_over, "0.9 P1 request sets forced_reckoning_final_turn")
	e08.end_turn()
	_assert(ts.check_objective(e08, idx08), "0.9 cleared when P1 wins by forced reckoning")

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


func _test_guided_basic_tutorials() -> void:
	var ts := load("res://scripts/core/TutorialStages.gd") as GDScript
	var tg := load("res://scripts/core/TutorialGuide.gd") as GDScript

	# 1. category 0~3 (26개)만 guided이고 모든 step이 solution/demo를 1개 이상 가짐
	var guided_count := 0
	var strategy_count := 0
	for i in range(ts.get_stage_count()):
		var st: Dictionary = ts.get_stage(i)
		var cat := int(st.get("category", -1))
		var is_cat03 := cat >= 0 and cat <= 3
		if is_cat03:
			guided_count += 1
		elif cat == 4:
			strategy_count += 1
		_assert(tg.is_guided_stage(i) == is_cat03, "is_guided_stage(%s) == %s" % [str(st["id"]), str(is_cat03)])
		if is_cat03:
			var sc: int = ts.get_step_count(i)
			for s in range(sc):
				_assert(not tg.get_solution(i, s).is_empty(), "Guided %s step %d has solution" % [str(st["id"]), s])
				_assert(not tg.get_demo_cues(i, s, 0).is_empty(), "Guided %s step %d has demo" % [str(st["id"]), s])
	_assert(ts.get_stage_count() == 40, "40 stages")
	_assert(guided_count == 26, "Categories 0-3 are guided (26)")
	_assert(strategy_count == 14, "Strategy stages remain in the free-play category (14)")

	# 1-b. category 1~3 (16개) 정답 시퀀스 실행 시 실제 클리어 검증
	for i in range(ts.get_stage_count()):
		var st: Dictionary = ts.get_stage(i)
		var cat := int(st.get("category", -1))
		if cat < 1 or cat > 3:
			continue
		var eng := GameEngine.new()
		ts.setup_stage(eng, i)
		var sc: int = ts.get_step_count(i)
		for s in range(sc):
			var sol: Array = tg.get_solution(i, s)
			for c_i in range(sol.size()):
				var act: Dictionary = sol[c_i]
				_assert(tg.action_matches(eng, i, s, c_i, act), "%s step %d cursor %d action_matches" % [str(st["id"]), s, c_i])
				tg.apply_action(eng, act)
			_assert(tg.is_route_complete(i, s, sol.size(), eng), "%s step %d route complete" % [str(st["id"]), s])

	# 2. 0.0: (3,2) 오답 거부, (3,0) 정답 허용 및 클리어
	var idx00: int = ts.get_stage_index_by_id("tut_0_0_start")
	var e00 := GameEngine.new()
	ts.setup_stage(e00, idx00)
	var cues00: Array = tg.get_demo_cues(idx00, 0, 0)
	_assert(not cues00.is_empty() and e00.hands[1].size() == 1 and e00.get_unit_at(3, 0) == null, "get_demo_cues does not mutate engine")
	_assert(tg.action_matches(e00, idx00, 0, 0, {"kind": "play", "card_id": "orc_double_blade", "hand_index": 0, "to": Vector2i(3, 2)}), "0.0 accepts (3,2)")
	_assert(tg.action_matches(e00, idx00, 0, 0, {"kind": "play", "card_id": "orc_double_blade", "hand_index": 0, "to": Vector2i(3, 0)}), "0.0 accepts (3,0)")
	e00.play_card(1, (e00.hands[1][0] as CardData).id, 3, 0)
	_assert(tg.is_route_complete(idx00, 0, 1, e00), "0.0 route complete after (3,0)")

	# 3. 0.1: draw magic 거부, draw unit 허용
	var idx01: int = ts.get_stage_index_by_id("tut_0_1_deploy_draw")
	var e01 := GameEngine.new()
	ts.setup_stage(e01, idx01)
	_assert(not tg.action_matches(e01, idx01, 0, 0, {"kind": "draw", "category": "magic"}), "0.1 rejects draw magic")
	_assert(tg.action_matches(e01, idx01, 0, 0, {"kind": "draw", "category": "unit"}), "0.1 accepts draw unit")

	# 4. 0.3 (tut_0_2_basic_move): (3,0) 거부, (2,1) 허용
	var idx03: int = ts.get_stage_index_by_id("tut_0_2_basic_move")
	var e03 := GameEngine.new()
	ts.setup_stage(e03, idx03)
	_assert(not tg.action_matches(e03, idx03, 0, 0, {"kind": "move", "card_id": "orc_double_blade", "from": Vector2i(3, 1), "to": Vector2i(3, 0)}), "0.3 rejects move to (3,0)")
	_assert(tg.action_matches(e03, idx03, 0, 0, {"kind": "move", "card_id": "orc_double_blade", "from": Vector2i(3, 1), "to": Vector2i(2, 1)}), "0.3 accepts move to (2,1)")

	# 5. 0.7 (tut_0_6_housing) step 1: unboard (2,2) 거부, (3,2) 허용
	var idx07: int = ts.get_stage_index_by_id("tut_0_6_housing")
	var e07 := GameEngine.new()
	ts.setup_stage(e07, idx07)
	var p07 := e07.get_unit_at(3, 2)
	e07.move_piece(p07.id, 3, 1)
	_assert(not tg.action_matches(e07, idx07, 1, 0, {"kind": "active", "card_id": "elf_forest_priest", "from": Vector2i(3, 1), "active_id": "unboard", "t1": Vector2i(2, 2), "t2": Vector2i(-1, -1)}), "0.7 rejects unboard to (2,2)")
	_assert(tg.action_matches(e07, idx07, 1, 0, {"kind": "active", "card_id": "elf_forest_priest", "from": Vector2i(3, 1), "active_id": "unboard", "t1": Vector2i(3, 2), "t2": Vector2i(-1, -1)}), "0.7 accepts unboard to (3,2) from unit")
	_assert(tg.action_matches(e07, idx07, 1, 0, {"kind": "active", "card_id": "elf_forest_temple", "from": Vector2i(3, 1), "active_id": "unboard", "t1": Vector2i(3, 2), "t2": Vector2i(-1, -1)}), "0.7 accepts unboard to (3,2) from host temple")

	# 6. 0.9 (tut_0_8_dead_draw): cursor 0에서 confirm 및 end_turn 거부, end_turn_intent 허용, end_turn_intent 후 confirm 허용
	var idx09: int = ts.get_stage_index_by_id("tut_0_8_dead_draw")
	var e09 := GameEngine.new()
	ts.setup_stage(e09, idx09)
	_assert(not tg.action_matches(e09, idx09, 0, 0, {"kind": "confirm_reckoning"}), "0.9 rejects confirm at cursor 0")
	_assert(not tg.action_matches(e09, idx09, 0, 0, {"kind": "end_turn"}), "0.9 rejects end_turn at cursor 0")
	_assert(tg.action_matches(e09, idx09, 0, 0, {"kind": "end_turn_intent"}), "0.9 accepts end_turn_intent at cursor 0")
	_assert(tg.action_matches(e09, idx09, 0, 1, {"kind": "confirm_reckoning"}), "0.9 accepts confirm at cursor 1")

	# 7. category 1~3 오답 거부 및 card_name 매칭 검증
	var idx11: int = ts.get_stage_index_by_id("tut_1_1_orc_units")
	var e11 := GameEngine.new()
	ts.setup_stage(e11, idx11)
	_assert(not tg.action_matches(e11, idx11, 0, 0, {"kind": "move", "card_id": "orc_wolf_hunter", "from": Vector2i(3, 0), "to": Vector2i(3, 2)}), "1.1 rejects move to (3,2)")
	_assert(tg.action_matches(e11, idx11, 0, 0, {"kind": "move", "card_id": "orc_wolf_hunter", "from": Vector2i(3, 0), "to": Vector2i(2, 0)}), "1.1 accepts move to (2,0)")
	e11.move_piece(e11.get_unit_at(3, 0).id, 2, 0)
	_assert(tg.action_matches(e11, idx11, 1, 0, {"kind": "active", "card_id": "orc_hook_thrower", "from": Vector2i(3, 2), "active_id": "hook_grab", "t1": Vector2i(0, 2), "t2": Vector2i(1, 2)}), "1.1 accepts 1-tile grab to (1,2)")
	e11.execute_active(e11.get_unit_at(3, 2).id, "hook_grab", Vector2i(0, 2), Vector2i(1, 2))
	_assert(tg.is_route_complete(idx11, 1, 1, e11), "1.1 clears with 1-tile grab to (1,2)")

	var idx12: int = ts.get_stage_index_by_id("tut_1_2_orc_hero")
	var e12 := GameEngine.new()
	ts.setup_stage(e12, idx12)
	_assert(tg.action_matches(e12, idx12, 0, 0, {"kind": "active", "card_id": "orc_hook_butcher", "from": Vector2i(3, 1), "active_id": "hook_grab", "t1": Vector2i(0, 1), "t2": Vector2i(1, 1)}), "1.2 accepts 1-tile grab to (1,1)")
	e12.execute_active(e12.get_unit_at(3, 1).id, "hook_grab", Vector2i(0, 1), Vector2i(1, 1))
	_assert(tg.is_route_complete(idx12, 0, 1, e12), "1.2 clears with 1-tile grab to (1,1)")

	var idx25: int = ts.get_stage_index_by_id("tut_2_5_elf_building")
	var e25 := GameEngine.new()
	ts.setup_stage(e25, idx25)
	_assert(not tg.action_matches(e25, idx25, 0, 0, {"kind": "play", "card_id": "elf_sun_temple", "hand_index": 0, "to": Vector2i(3, 2)}), "2.5 rejects play at (3,2)")
	_assert(tg.action_matches(e25, idx25, 0, 0, {"kind": "play", "card_id": "elf_sun_temple", "hand_index": 0, "to": Vector2i(3, 0)}), "2.5 accepts play at (3,0)")

	var idx24: int = ts.get_stage_index_by_id("tut_2_4_tree_growth")
	var e24g := GameEngine.new()
	ts.setup_stage(e24g, idx24)
	_assert(not tg.action_matches(e24g, idx24, 0, 0, {"kind": "end_turn_intent"}), "2.4 rejects end_turn_intent")
	_assert(tg.action_matches(e24g, idx24, 0, 0, {"kind": "end_turn"}), "2.4 accepts end_turn")

	var idx23g: int = ts.get_stage_index_by_id("tut_2_3_return")
	var e23g := GameEngine.new()
	ts.setup_stage(e23g, idx23g)
	_assert(tg.action_matches(e23g, idx23g, 0, 0, {"kind": "attack", "card_name": "엔트", "from": Vector2i(2, 0), "to": Vector2i(1, 0)}), "2.3 accepts card_name=엔트")


func _test_demo_replay_state() -> void:
	var ts := load("res://scripts/core/TutorialStages.gd") as GDScript
	var tg := load("res://scripts/core/TutorialGuide.gd") as GDScript

	# 1. category 0~3 모든 스테이지/스텝에서 build_demo_engine 상태 및 apply_action 검증
	for i in range(ts.get_stage_count()):
		var st: Dictionary = ts.get_stage(i)
		var cat := int(st.get("category", -1))
		if cat < 0 or cat > 3:
			continue
		var sc: int = ts.get_step_count(i)
		var ref_eng := GameEngine.new()
		ts.setup_stage(ref_eng, i)
		for s in range(sc):
			var demo_eng: GameEngine = tg.build_demo_engine(i, s, 0)
			_assert(demo_eng.hands[1].size() == ref_eng.hands[1].size(), "Demo engine hand size matches %s step %d" % [str(st["id"]), s])
			_assert(demo_eng.phase == ref_eng.phase and demo_eng.turn_number == ref_eng.turn_number, "Demo engine phase/turn matches %s step %d" % [str(st["id"]), s])
			_assert(demo_eng.get_capture_scores() == ref_eng.get_capture_scores(), "Demo engine capture scores match %s step %d" % [str(st["id"]), s])

			var sol: Array = tg.get_solution(i, s)
			for act in sol:
				var evs: Array = tg.apply_action(demo_eng, act)
				tg.apply_action(ref_eng, act)
				if str(act.get("kind", "")) != "end_turn_intent":
					_assert(not evs.is_empty(), "apply_action emits events for %s (%s)" % [str(st["id"]), str(act.get("kind", ""))])
				if str(st["id"]) == "tut_0_8_dead_draw" and str(act.get("kind", "")) == "confirm_reckoning":
					var has_game_over := false
					for ev in evs:
						if ev.type == GameEvent.Type.GAME_OVER:
							has_game_over = true
					_assert(has_game_over, "0.9 confirm_reckoning demo emits GAME_OVER")

	# 2. 커서 슬라이스 검증 (0.9)
	var idx09: int = ts.get_stage_index_by_id("tut_0_8_dead_draw")
	_assert(tg.remaining_actions(idx09, 0, 0).size() == 2, "0.9 remaining_actions from 0 == 2")
	var rem1: Array = tg.remaining_actions(idx09, 0, 1)
	_assert(rem1.size() == 1 and str(rem1[0].get("kind", "")) == "confirm_reckoning", "0.9 remaining_actions from 1 == [confirm_reckoning]")

	# 3. 원본 엔진 불변 검증
	var idx00: int = ts.get_stage_index_by_id("tut_0_0_start")
	var real_eng := GameEngine.new()
	ts.setup_stage(real_eng, idx00)
	var before_hand: int = real_eng.hands[1].size()
	var before_scores: Dictionary = real_eng.get_capture_scores()
	var d00: GameEngine = tg.build_demo_engine(idx00, 0, 0)
	tg.apply_action(d00, tg.remaining_actions(idx00, 0, 0)[0])
	_assert(real_eng.hands[1].size() == before_hand and real_eng.get_unit_at(3, 0) == null and real_eng.get_capture_scores() == before_scores, "Demo replay does not mutate real engine")


func _test_retry_and_multistep_chaining() -> void:
	var ts := load("res://scripts/core/TutorialStages.gd") as GDScript
	var tg := load("res://scripts/core/TutorialGuide.gd") as GDScript

	# 1. EventQueuePlayer.clear()가 is_playing을 즉시 리셋해 다시하기 시 데드락이 없음을 검증
	var eq := EventQueuePlayer.new()
	eq.is_playing = true
	eq.clear()
	_assert(not eq.is_playing, "EventQueuePlayer.clear() resets is_playing to false")
	eq.free()

	# 2. 같은 GameEngine 인스턴스에서 다시하기(setup_stage 재호출) 후 전 26개 guided 스테이지의
	#    1단계 → 2단계 연속 수행 및 클리어 검증 (특히 2.3 엔트 공격, 3.2 열차 이동→공격 연계)
	var shared_eng := GameEngine.new()
	for i in range(ts.get_stage_count()):
		var st: Dictionary = ts.get_stage(i)
		if not tg.is_guided_stage(i):
			continue
		# 1차 수행 (일부 진행 후 다시하기 시뮬레이션)
		ts.setup_stage(shared_eng, i)
		var first_sol: Array = tg.get_solution(i, 0)
		if not first_sol.is_empty():
			tg.apply_action(shared_eng, first_sol[0])

		# 다시하기 (동일 엔진 재초기화)
		ts.setup_stage(shared_eng, i)
		var sc: int = ts.get_step_count(i)
		for s in range(sc):
			var demo_eng: GameEngine = tg.build_demo_engine(i, s, 0)
			# 다단계 연계 시 1단계 결과가 2단계 시작 위치에 반영되어 있는지 확인
			for r in GameEngine.ROWS:
				for c in GameEngine.COLS:
					var u_real := shared_eng.get_unit_at(r, c)
					var u_demo := demo_eng.get_unit_at(r, c)
					var real_id := u_real.card_id if u_real != null else ""
					var demo_id := u_demo.card_id if u_demo != null else ""
					if real_id != demo_id:
						_assert(false, "Retry/chain unit mismatch at (%d,%d) in %s step %d: %s vs %s" % [r, c, str(st["id"]), s, real_id, demo_id])
			var sol: Array = tg.get_solution(i, s)
			for c_i in range(sol.size()):
				var act: Dictionary = sol[c_i]
				_assert(tg.action_matches(shared_eng, i, s, c_i, act), "Retry %s step %d cursor %d matches" % [str(st["id"]), s, c_i])
				var evs: Array = tg.apply_action(shared_eng, act)
				if str(act.get("kind", "")) != "end_turn_intent":
					_assert(not evs.is_empty(), "Retry %s step %d cursor %d emits events" % [str(st["id"]), s, c_i])
			_assert(tg.is_route_complete(i, s, sol.size(), shared_eng), "Retry %s step %d completes" % [str(st["id"]), s])

	# 3. 3.2 드워프 열차: 1단계 이동 후 실제 (2,1) 위치에서 (1,1)이 공격 사거리에 들어오는지 명시 검증
	var idx32: int = ts.get_stage_index_by_id("tut_3_2_dwarf_units")
	var e32 := GameEngine.new()
	ts.setup_stage(e32, idx32)
	var tr32 := e32.get_unit_at(3, 1)
	_assert(not e32.get_valid_attacks(tr32.id).has(Vector2i(1, 1)), "3.2 train cannot attack (1,1) from (3,1)")
	e32.move_piece(tr32.id, 2, 1)
	_assert(e32.get_unit_at(2, 1) == tr32, "3.2 train is at (2,1) after step 0")
	_assert(e32.get_valid_attacks(tr32.id).has(Vector2i(1, 1)), "3.2 train can attack (1,1) from (2,1)")

	# 4. 2.3 엘프 엔트: 다시하기 직후 (2,0) 엔트가 (1,0) 덫을 공격 가능한지 명시 검증
	var idx23: int = ts.get_stage_index_by_id("tut_2_3_return")
	ts.setup_stage(shared_eng, idx23)
	var ent23 := shared_eng.get_unit_at(2, 0)
	_assert(ent23 != null and ent23.name == "엔트", "2.3 retry spawns Ent at (2,0)")
	_assert(shared_eng.get_valid_attacks(ent23.id).has(Vector2i(1, 0)), "2.3 retry Ent can attack trap at (1,0)")


func _test_strategy_tutorials() -> void:
	var ts := load("res://scripts/core/TutorialStages.gd") as GDScript
	var strat_stages: Array[Dictionary] = ts.get_stages_in_category(3)
	_assert(strat_stages.size() == 14, "Category 3 (Strategy) has 14 sub-tutorials")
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
	var e434_switch := GameEngine.new()
	ts.setup_stage(e434_switch, idx434)
	e434_switch.execute_active(e434_switch.get_unit_at(2, 1).id, "switch_track", Vector2i(-1, -1))
	_assert(not ts.check_objective(e434_switch, idx434), "4.3.4 switching track alone does not clear the threat response")

	var e434 := GameEngine.new()
	ts.setup_stage(e434, idx434)
	e434.play_card(1, (e434.hands[1][0] as CardData).id, 0, 1)
	_assert(ts.check_objective(e434, idx434), "4.3.4 Dwarf vs Elf accepts demolish on housed temple")

	# 0.0 accepts any legal open cell on the player's back row.
	var idx000: int = ts.get_stage_index_by_id("tut_0_0_start")
	for col in range(GameEngine.COLS):
		var e000 := GameEngine.new()
		ts.setup_stage(e000, idx000)
		var blade := e000.hands[1][0] as CardData
		e000.play_card(1, blade.id, 3, col)
		_assert(ts.check_objective(e000, idx000), "0.0 accepts valid back row placement at column %d" % col)


func _test_ui_scripts_load() -> void:
	var paths := [
		"res://scripts/core/TutorialGuide.gd",
		"res://scripts/core/TutorialDemoPlayer.gd",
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


func _test_practice_entry() -> void:
	var script := load("res://scripts/ui/TutorialSelectModal.gd") as GDScript
	var modal := script.new() as TutorialSelectModal
	root.add_child(modal)
	await process_frame
	modal.open_modal(2)
	await process_frame
	_assert(modal._stage_list_vbox.get_child_count() == 1, "Practice category displays one AI practice match entry")
	practice_requested_seen = false
	modal.practice_requested.connect(_mark_practice_requested)
	var card := modal._stage_list_vbox.get_child(0) as Control
	var row := card.get_child(0) as HBoxContainer
	var start_btn := row.get_child(1) as Button
	_assert(start_btn.text == "대전 시작", "AI practice entry exposes a match start button")
	start_btn.emit_signal("pressed")
	_assert(practice_requested_seen, "AI practice start button emits practice_requested")
	modal.queue_free()


func _mark_practice_requested() -> void:
	practice_requested_seen = true


func _test_board_token_art_after_placement() -> void:
	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	db.reload()
	var card: CardData = db.create_card_instance("dwarf_armored_train", 9701, 1)
	var tok := BoardToken.new()
	tok.viewer_player = 2
	tok.setup(card, Vector2i(2, 1))
	root.add_child(tok)
	await process_frame
	tok.refresh(true, false, 1, -1, 1)
	var portrait := tok.get("_portrait_tex") as TextureRect
	_assert(tok.viewer_player == 2, "BoardToken accepts viewer_player from BattleScene")
	_assert(card.art_path != "" and ResourceLoader.exists(card.art_path), "Placed card keeps a valid art path")
	_assert(portrait != null and portrait.visible and portrait.texture != null, "Board token shows card art after placement")
	tok.queue_free()
