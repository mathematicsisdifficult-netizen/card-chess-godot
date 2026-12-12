extends SceneTree

## Phase 1 하이라이트/2단계 안내 바 검증
## - 용도별 Highlight 분리 & 타일 최소 크기
## - 카드 대상 정의 기반 임시 어댑터의 단계 생성
## - 우클릭 한 단계 뒤로 / ESC 전체 취소 / 뒤집힘 시점 대응 / 토큰 대상 마커

const Adapter := preload("res://scripts/ui/TargetGuideAdapter.gd")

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
	_test_enum_and_tile()
	_test_adapter()
	await _test_battle_interaction()
	print("Phase 1 Highlight/StepBar Test Summary: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _test_enum_and_tile() -> void:
	var h := BoardTile.Highlight
	_check(h.MOVE != h.SUMMON and h.SUMMON != h.ATTACK and h.ATTACK != h.HEAL_BUFF, "이동/소환/공격/회복 하이라이트가 서로 다른 값")
	_check(h.ALLY_RING != h.ENEMY_RING and h.ALLY_RING != h.RANGE_ONLY, "역할 링과 사거리 빗금이 서로 다른 값")
	_check(h.PLAY_OR_MOVE == h.MOVE, "레거시 PLAY_OR_MOVE는 MOVE 호환 별칭")
	var tile := BoardTile.new()
	_check(tile.get_combined_minimum_size().x >= BoardToken.TOKEN_SIZE.x, "타일 최소 폭 >= 토큰 폭")
	_check(tile.get_combined_minimum_size().y >= BoardToken.TOKEN_SIZE.y, "타일 최소 높이 >= 토큰 높이")
	tile.queue_free()


func _test_adapter() -> void:
	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	db.reload()
	var card: CardData = db.create_card_instance("dwarf_head_on_collision", 8801, 1)
	var eng := GameEngine.new()
	var steps: Array[Dictionary] = Adapter.build_steps(card, "", \
		[[Vector2i(3, 1)], [Vector2i(1, 1)]], eng, 1)
	_check(steps.size() == 2, "정면충돌 마법은 2단계 정의를 만든다")
	if steps.size() >= 2:
		_check(str(steps[0].get("role", "")) == "ally", "1단계 역할 = 아군")
		_check(str(steps[1].get("role", "")) == "enemy", "2단계 역할 = 적")
		_check(str(steps[0].get("hint", "")).begins_with("1단계"), "안내 문구가 카드 대상 정의에서 자동 생성")
	var hook: Array[Dictionary] = Adapter.build_steps(null, "hook_grab", \
		[[], []], eng, 1)
	_check(hook.size() == 2 and str(hook[0].get("role", "")) == "enemy" and str(hook[1].get("role", "")) == "empty", \
		"갈고리 당기기 = 1단계 적 / 2단계 빈 칸")


func _test_battle_interaction() -> void:
	var scene_res := load("res://scenes/BattleScene.tscn") as PackedScene
	var battle: Control = scene_res.instantiate()
	root.add_child(battle)
	await process_frame

	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	var card: CardData = db.create_card_instance("orc_double_blade", 8802, 1)
	var tok := BoardToken.new()
	tok.setup(card, Vector2i(3, 0))
	root.add_child(tok)
	await process_frame
	tok.set_target_marker("enemy", 2, "damage")
	_check(tok._target_marker.visible and tok._target_marker.role == "enemy" and tok._target_marker.step == 2, \
		"토큰 위 대상 링/2단계 배지가 표시됨")
	_check(tok._target_marker.effect == "damage", "공격 대상 토큰은 조준선 형태를 받음")
	tok.set_target_marker("ally", 1, "heal")
	_check(tok._target_marker.effect == "buff", "회복 대상 토큰은 십자 형태를 받음")
	tok.set_target_marker("ally", 0, "summon")
	_check(tok._target_marker.effect == "summon", "소환 대상 토큰은 고스트 형태를 받음")
	tok.set_target_marker("ally", 0, "damage", "buff")
	_check(tok._target_marker.effect == "buff", "명시 형태가 효과보다 우선(아군은 초록 십자)")
	_check(Adapter.base_highlight("ally", "damage") == BoardTile.Highlight.HEAL_BUFF, \
		"아군 대상은 효과와 무관하게 초록 십자")
	_check(Adapter.base_highlight("enemy", "heal") == BoardTile.Highlight.ATTACK, \
		"적 대상은 효과와 무관하게 빨간 십자")

	var ctrl = battle._input_ctrl
	for vp in [Vector2(1280, 720), Vector2(1920, 1080)]:
		battle.size = vp
		battle.call("_update_board_tile_sizes")
		await process_frame
		var rt: BoardTile = battle.get_tile(0, 0)
		_check(rt.custom_minimum_size.x >= BoardToken.TOKEN_SIZE.x and rt.custom_minimum_size.y >= BoardToken.TOKEN_SIZE.y, \
			"%s 해상도에서 타일 >= 토큰 크기" % str(vp))
		_check(battle._target_step_bar.custom_minimum_size.y >= 40.0, "단계 바가 보드 상단에 확보됨 (%s)" % str(vp))
	var tile: BoardTile = battle.get_tile(3, 0)
	tile.set_highlight(BoardTile.Highlight.MOVE)
	tile.set_role_ring("ally", 1)
	tile.set_source_marker(true)
	_check(tile.highlight == BoardTile.Highlight.MOVE and tile._role_ring == "ally" and tile._source_marker, \
		"타일에 이동 도트 + 아군 링 + 출발 칸 마커가 동시 적용됨")

	ctrl._begin_pending_target({
		"kind": "active",
		"card_id": 1,
		"active_id": "hook_grab",
		"steps": 2,
		"step": 2,
		"t1": Vector2i(3, 1),
		"valid_cells": [Vector2i(1, 1)],
		"hint": "레거시 힌트",
	})
	_check(ctrl.is_pending_target(), "2단계 타겟 대기 진입")
	_check(int(ctrl._pending_target["step"]) == 2, "현재 단계 = 2")
	_check(battle._target_step_bar._steps.size() >= 1, "단계 바가 대상 정의로 갱신됨")
	_check(battle._target_step_bar._cancel_btn.visible, "[취소] 버튼 표시")

	var right_ev := InputEventMouseButton.new()
	right_ev.button_index = MOUSE_BUTTON_RIGHT
	right_ev.pressed = true
	ctrl.handle_input(right_ev)
	_check(ctrl.is_pending_target() and int(ctrl._pending_target["step"]) == 1, "우클릭 = 한 단계 뒤로")

	var esc_ev := InputEventKey.new()
	esc_ev.keycode = KEY_ESCAPE
	esc_ev.pressed = true
	ctrl.handle_input(esc_ev)
	_check(not ctrl.is_pending_target(), "ESC = 전체 취소")
	_check(battle._target_step_bar._steps.is_empty(), "전체 취소 시 단계 바 숨김")

	battle._hand_viewer_player = 2
	battle._apply_board_perspective()
	var mapped := ctrl.call("_tile", Vector2i(3, 0)) as BoardTile
	_check(mapped == battle._tiles[0][3], "시점 뒤집힘 시 논리 (3,0) → 화면 (0,3) 타일")

	# 액티브 2개: 하나가 불가여도 다른 하나는 독립적으로 가능 표시되어야 함
	var hero: CardData = db.create_card_instance("orc_hook_butcher", 9902, 1)
	hero.move_chances = 1
	hero.attack_chances = 1
	hero.active_used_this_turn = true # 그랩 불가
	hero.direct_dismantle_used_this_turn = false
	battle.engine.set_card_at(3, 1, hero)
	var meat: CardData = db.create_card_instance("orc_wolf_butcher", 9903, 1)
	meat.meta["is_meat"] = true
	battle.engine.set_card_at(2, 1, meat)
	battle.engine.current_player = 1
	battle.engine.phase = GameEngine.Phase.PLAY
	var states: Array[Dictionary] = ctrl.build_preview_active_states(hero)
	var by_id := {}
	for st in states:
		by_id[str(st.get("id", ""))] = st
	_check(by_id.has("hook_grab") and not bool(by_id["hook_grab"].get("enabled", true)), "그랩은 불가 상태")
	_check(by_id.has("direct_dismantle") and bool(by_id["direct_dismantle"].get("enabled", false)), \
		"직접해체는 독립적으로 가능 상태")
	battle._preview_panel._apply_active_interaction(true, "액티브", states)
	_check(is_equal_approx(battle._preview_panel._active_panel.modulate.a, 1.0), \
		"Primary 불가여도 패널 전체가 회색이지 않음")
	var extra_active := false
	for ch in battle._preview_panel._active_extra_box.get_children():
		if ch is Button and not (ch as Button).disabled:
			extra_active = true
	_check(extra_active, "가능한 extra 액티브 버튼은 활성 유지")

	tok.queue_free()
	battle.queue_free()
