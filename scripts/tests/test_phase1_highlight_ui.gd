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
	_check(h.ALLY_RING != h.ENEMY_RING and h.ALLY_RING != h.RANGE_ONLY, "역할 링과 사거리 전용 값이 서로 다른 값")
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
		await process_frame
		var hand: HandView = battle._player_hand
		var mid_y := hand.global_position.y + hand.size.y * 0.5
		var angle := deg_to_rad(hand.max_angle_deg)
		var half_h := (CardView.CARD_SIZE.y * cos(angle) + CardView.CARD_SIZE.x * sin(angle)) * hand.card_scale * 0.5
		_check(mid_y - half_h > battle._board_frame.get_global_rect().end.y
			and mid_y + half_h + hand.arc_height + 4.0 < vp.y, "회전한 손패와 하단 배지가 전장과 화면 경계 안에 표시됨 %s" % str(vp))
		var rt: BoardTile = battle.get_tile(0, 0)
		_check(rt.custom_minimum_size.x >= BoardToken.TOKEN_SIZE.x and rt.custom_minimum_size.y >= BoardToken.TOKEN_SIZE.y, \
			"%s 해상도에서 타일 >= 토큰 크기" % str(vp))
		_check(battle._target_step_bar.custom_minimum_size.y >= 40.0, "단계 바가 보드 상단에 확보됨 (%s)" % str(vp))

	# 3단 레이아웃 뼈대: 좌측 상세창 / 중앙 보드+손패 / 우측 조작 UI
	_check(is_equal_approx(battle._preview_panel.anchor_left, 0.01) \
		and is_equal_approx(battle._preview_panel.anchor_right, 0.255) \
		and is_equal_approx(battle._preview_panel.anchor_top, 0.02) \
		and is_equal_approx(battle._preview_panel.anchor_bottom, 0.98), \
		"좌측에는 세로 전체(0.02~0.98) 읽기 전용 상세창만 배치")
	_check(is_equal_approx(battle._board_center.anchor_left, 0.265)
		and is_equal_approx(battle._board_center.anchor_right, 0.79)
		and battle._board_center.anchor_top >= 0.0
		and battle._board_center.anchor_bottom <= battle._player_hand.anchor_top,
		"중앙 보드 아래에 손패 공간 확보")
	_check(battle._opponent_hand.anchor_left >= battle._right_top_root.anchor_left
		and battle._opponent_hand.anchor_right <= battle._right_top_root.anchor_right
		and battle._opponent_hand.anchor_top >= 0.0
		and battle._opponent_hand.anchor_bottom <= battle._right_top_root.anchor_top,
		"상대 손패는 우측 조작 영역 위에 정렬")
	_check(is_equal_approx(battle._player_hand.anchor_left, 0.265)
		and is_equal_approx(battle._player_hand.anchor_right, 0.79)
		and battle._player_hand.anchor_bottom <= 1.0,
		"플레이어 손패는 화면 안에서 보드 중앙 축 정렬")
	_check(not battle._opponent_hand.get_global_rect().intersects(battle._board_frame.get_global_rect()),
		"상대 손패와 보드가 겹치지 않음")
	var rail: Rect2 = battle._right_top_root.get_global_rect()
	var end_rect: Rect2 = battle._end_turn_btn.get_global_rect()
	_check(rail.position.x > battle._board_frame.get_global_rect().end.x and rail.end.x <= battle.size.x, "우측 패널은 보드 밖 화면 안에 표시")
	_check(rail.encloses(end_rect) and end_rect.size.y >= 70 and battle._end_turn_btn.get_theme_font_size("font_size") >= 20, "턴 종료 버튼 크기 및 위치")
	_check(battle._action_scroll.get_global_rect().end.y < end_rect.position.y
		and end_rect.end.y < battle._right_bottom_root.get_global_rect().position.y, "액티브와 하단 메뉴 사이에 턴 종료 고정")
	_check(battle._turn_label.get_global_rect().end.y < battle._capture_bar.get_global_rect().position.y
		and battle._phase_hint_label.get_global_rect().end.y < battle._action_scroll.get_global_rect().position.y, "턴과 점령 현황 및 안내는 액티브 위에 표시")
	# 점령 표시는 라벨 2개 + 얇은 단일 게이지 1개로 압축
	_check(is_equal_approx(battle._capture_bar.custom_minimum_size.y, 18.0), "점령 게이지 높이 18px")
	_check(battle._right_top_root.find_children("*", "ProgressBar", true, false).is_empty(), \
		"기존 P1/P2 프로그레스 바 2개 제거")
	_check(battle._p1_score_label.text.begins_with("나 ") and battle._p2_score_label.text.begins_with("상대 "), \
		"점령 라벨은 '나 X칸' / '상대 Y칸' 형식")
	var tile: BoardTile = battle.get_tile(3, 0)
	tile.set_highlight(BoardTile.Highlight.MOVE)
	tile.set_role_ring("ally", 1)
	tile.set_source_marker(true)
	_check(tile.highlight == BoardTile.Highlight.MOVE and tile._role_ring == "ally" and tile._source_marker, \
		"타일에 초록 채우기 + 아군 링 + 출발 칸 마커가 동시 적용됨")
	tile.set_target_flags(true, true)
	_check(tile._placeable_green and tile._attack_cross, \
		"이동·공격이 겹치는 칸은 초록 바탕 + 빨강 십자 플래그를 동시에 가짐")
	tile.set_highlight(BoardTile.Highlight.NONE)
	_check(not tile._placeable_green and not tile._attack_cross, "하이라이트 해제 시 두 플래그 모두 초기화됨")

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
	_check(battle._cancel_target_btn.visible and not battle._action_scroll.visible, "우측 버튼을 선택 취소로 교체")
	_check(battle._end_turn_btn.disabled, "대상 선택 중 턴 종료 비활성화")
	_check(battle._target_step_bar._current == 1, "두 번째 단계 강조")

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

	# 시점 테스트를 마치고, 시작 연출과 독립적으로 조작 가능한 플레이 상태를 구성한다.
	battle._hand_viewer_player = 1
	battle._apply_board_perspective()
	battle.event_player.clear()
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
	battle._refresh_controls_state()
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
	_check(battle._preview_panel._active_panel.mouse_filter == Control.MOUSE_FILTER_IGNORE, \
		"상세창 [액티브] 영역은 읽기 전용 (클릭 불가)")
	_check(is_equal_approx(battle._preview_panel._active_label.modulate.a, 0.45), \
		"Primary 불가 시 상세창 액티브 설명은 회색 alpha 0.45 강조")
	var preview_has_button := false
	for ch in battle._preview_panel.find_children("*", "Button", true, false):
		preview_has_button = true
	_check(not preview_has_button, "상세창 내부에 실행 버튼 없음 (전용 액티브 바에서 제공)")
	ctrl.selected_token_id = hero.id
	ctrl.rebuild_active_buttons()
	var extra_active := false
	for ch in battle._active_box.get_children():
		if ch is Button and not (ch as Button).disabled:
			extra_active = true
			_check((ch as Button).custom_minimum_size.y >= 40.0, "전용 액티브 버튼 높이 >= 40")
			_check((ch as Button).get_theme_font_size("font_size") >= 15, "전용 액티브 버튼 폰트 >= 15px")
	_check(extra_active, "가능한 extra 액티브 버튼은 전용 _active_box에 활성 유지")
	_check(battle._active_box.visible, "선택 시 전용 액티브 바 표시")
	await process_frame
	await process_frame
	_check(battle._active_box.get_parent() == battle._action_scroll and battle._action_scroll.visible, "전용 액티브 영역 표시")
	_check(battle._active_box.get_child_count() >= 2 and battle._active_box.get_child(0).disabled
		and battle._active_box.get_child(0).text.contains("\n"), "불가능한 능력은 이유와 함께 비활성 표시")
	_check(battle._end_turn_btn.get_global_rect() == end_rect, "액티브 개수에 관계없이 턴 종료 위치 유지")
	_check(battle._right_top_root.get_global_rect().size.x > 0.0 \
		and battle._right_top_root.get_global_rect().size.y > 0.0, \
		"우측 상단 패널이 화면에 실제 크기로 렌더링됨")
	for ch in battle._active_box.get_children():
		if ch is Button:
			var br := (ch as Button).get_global_rect()
			_check((ch as Button).visible and br.size.x > 0.0 and br.size.y > 0.0 \
				and br.position.x >= 0.0 and br.end.x <= battle.size.x + 0.5 \
				and br.position.y >= 0.0 and br.end.y <= battle.size.y + 0.5, \
				"전용 액티브 버튼이 화면 안에 노출되어 클릭 가능")
	ctrl._begin_pending_target({"kind": "active", "active_id": "direct_dismantle", "card_id": hero.id,
		"steps": 1, "step": 1, "valid_cells": [Vector2i(2, 1)]})
	battle._cancel_target_btn.pressed.emit()
	_check(not ctrl.is_pending_target() and not battle._cancel_target_btn.visible
		and not battle._end_turn_btn.disabled, "우측 선택 취소로 대상 대기를 해제하고 턴 종료 복원")
	ctrl.selected_token_id = -1
	ctrl.rebuild_active_buttons()
	_check(not battle._active_box.visible and battle._active_box.get_child_count() == 0, "선택 해제 시 전용 액티브 바 숨김/비움")

	var util_buttons: Array = battle._right_bottom_root.get_children()
	_check(util_buttons.size() == 3, "우측 하단 보조 메뉴 3개")
	for i in 3:
		_check(util_buttons[i].text == ["묘지", "로그", "설정"][i] and util_buttons[i].size.y >= 54, "하단 버튼 순서 및 크기 %d" % i)
	util_buttons[2].pressed.emit()
	await process_frame
	_check(battle._settings_modal.visible and battle._settings_modal.size == battle.size, "대전 설정창 전체 화면 적용")
	var names := []
	for button in battle._settings_modal.find_children("*", "Button", true, false):
		names.append(button.text)
	for title in ["로비", "새 게임", "항복"]:
		_check(names.has(title), "대전 설정에 %s 표시" % title)
	battle._settings_modal.hide()
	var log_btn: Button = null
	for b in util_buttons:
		var btn := b as Button
		if btn != null and btn.text == "로그":
			log_btn = btn
	_check(log_btn != null, "로그 버튼 존재")
	if log_btn != null:
		log_btn.pressed.emit()
		_check(battle._history_bar.is_log_popup_open(), "로그 버튼 클릭 시 턴 히스토리 팝업 열림")
		log_btn.pressed.emit()
		_check(not battle._history_bar.is_log_popup_open(), "로그 버튼 재클릭 시 팝업 닫힘")

	tok.queue_free()
	battle.queue_free()
