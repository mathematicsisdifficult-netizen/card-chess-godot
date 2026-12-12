extends SceneTree

## Phase 4A 리팩토링 & 시각적 묘지 UI 검증 테스트
## - TargetingRules 분리 검증 (preview_attack_outcome, 이동/공격/배치/액티브 조회)
## - GraveyardModal 인스턴스화, 탭 전환, 필터링, 재건설 대상 표시 검증
## - BattleScene + BattleInputController 로딩 및 연동 검증

var passed := 0
var failed := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] %s" % msg)


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	# 1. TargetingRules.preview_attack_outcome 검증
	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	var eng := GameEngine.new()
	eng.start_new_game("slaughter_orc", "rail_dwarf")
	var atk_card: CardData = db.create_card_instance("orc_double_blade", 9001, 1)
	atk_card.atk = 4
	var def_card: CardData = db.create_card_instance("dwarf_depot", 9002, 2)
	def_card.hp = 3
	def_card.max_hp = 4
	def_card.defense = 2
	eng.set_card_at(2, 1, atk_card)
	eng.set_card_at(1, 1, def_card)

	var out := eng.preview_attack_outcome(atk_card, 1, 1)
	_check(not out.is_empty(), "preview_attack_outcome 결과 반환")
	_check(int(out.get("total_dmg", 0)) == 4, "기본 전투 피해 4 계산")
	_check(int(out.get("def_after", -1)) == 0, "방어력 2 -> 0 소모")
	_check(int(out.get("hp_after", -1)) == 1, "남은 피해 2로 HP 3 -> 1")
	_check(not bool(out.get("lethal", true)), "비치명 판정")

	# 철거(+2) 보너스 적용 시 치명 판정
	atk_card.meta["demolition"] = 2
	var out2 := eng.preview_attack_outcome(atk_card, 1, 1)
	_check(int(out2.get("total_dmg", 0)) == 6, "건물 철거 보너스 포함 피해 6")
	_check(bool(out2.get("lethal", false)), "치명 판정 true")

	# 2. GraveyardModal 인스턴스화 및 필터링/재건설 표시 검증
	var gm_script := load("res://scripts/ui/GraveyardModal.gd") as GDScript
	var gm: Control = gm_script.new()
	root.add_child(gm)
	await process_frame

	var gy_u: CardData = db.create_card_instance("dwarf_armored_train", 9101, 1)
	var gy_b: CardData = db.create_card_instance("dwarf_depot", 9102, 1)
	var gy_m: CardData = db.create_card_instance("dwarf_demolish", 9103, 1)
	eng.graveyard[1].append(gy_u)
	eng.graveyard[1].append(gy_b)
	eng.graveyard[1].append(gy_m)

	gm.open_for(eng, 1)
	_check(gm.visible, "GraveyardModal 열림")
	_check(gm._grid.get_child_count() == 3, "전체 필터 시 묘지 카드 3장 표시")
	_check(gm._reconstruct_lbl.text.contains("차량기지"), "최신 재건설 대상 건물 표시")

	gm._selected_filter = "building"
	gm._refresh_view()
	_check(gm._grid.get_child_count() == 1, "건물 필터 시 1장 표시")

	gm._selected_player = 2
	gm._selected_filter = "all"
	gm._refresh_view()
	_check(gm._grid.get_child_count() == 0, "P2 묘지 0장 표시")
	_check(gm._empty_lbl.visible, "빈 묘지 안내 라벨 표시")

	gm.close_modal()
	_check(not gm.visible, "GraveyardModal 닫힘")

	# 선택 모드 검증 (열차만 필터링 + 취소 시 콜백 호출)
	var gy_u2: CardData = db.create_card_instance("dwarf_express_train", 9104, 1)
	eng.graveyard[1].append(gy_u2)
	var sel_state := {"cancelled": false}
	gm.open_for_selection(
		eng, 1, "소환할 열차 선택 (묘지)",
		func(c: CardData) -> bool: return c.is_train(),
		func(_c: CardData) -> void: pass,
		func() -> void: sel_state["cancelled"] = true
	)
	_check(gm.visible and gm._selection_mode, "GraveyardModal 선택 모드 열림")
	_check(gm._grid.get_child_count() == 2, "선택 모드 시 열차 2장만 표시됨")
	_check(not gm._bar_row.visible, "선택 모드 시 탭/필터 바 숨김")
	gm.close_modal()
	_check(bool(sel_state["cancelled"]), "선택 모드 닫기 시 취소 콜백 호출")
	gm.queue_free()

	# 3. BattleInputController + BattleScene 통합 로딩 검증
	var scene_res := load("res://scenes/BattleScene.tscn") as PackedScene
	var battle := scene_res.instantiate()
	root.add_child(battle)
	await process_frame
	_check(battle._input_ctrl != null, "BattleScene에 BattleInputController 연결됨")
	_check(battle._overlays != null, "BattleScene에 BattleOverlayController 연결됨")
	battle._open_graveyard_modal()
	_check(battle._overlays.is_blocking_input(), "묘지 모달 열림 시 보드 입력 차단됨")
	battle._overlays._grave_modal.close_modal()
	_check(not battle._overlays.is_blocking_input(), "묘지 모달 닫힘 시 입력 차단 해제됨")

	# 3-b. 열차 노선 방향 화살표(▲▼ / ◀▶) 표시 검증
	var tok_card: CardData = db.create_card_instance("dwarf_armored_train", 9201, 1)
	var tok := BoardToken.new()
	tok.setup(tok_card, Vector2i(3, 1))
	root.add_child(tok)
	await process_frame
	_check(tok._track_arrow_up.visible and tok._track_arrow_down.visible and not tok._track_arrow_left.visible, "세로 노선 열차는 상하(▲▼) 화살표 표시")
	tok_card.track_axis = "horizontal"
	tok.refresh()
	_check(tok._track_arrow_left.visible and tok._track_arrow_right.visible and not tok._track_arrow_up.visible, "가로 노선 열차는 좌우(◀▶) 화살표 표시")
	tok.queue_free()

	# 4. 신규 에셋(.import 포함) 및 로비/전투/영웅 BGM & 엘프 VFX 실제 로드 검증
	_check(ResourceLoader.exists("res://assets/cards/elf_golem.png"), "엔트로드(elf_golem.png) 리소스 임포트 완료")
	_check(load("res://assets/cards/elf_golem.png") is Texture2D, "엔트로드 텍스처 로드 성공")
	_check(ResourceLoader.exists("res://assets/vfx/elf_leaf_swirl.png"), "엘프 VFX(elf_leaf_swirl.png) 임포트 완료")
	_check(ResourceLoader.exists("res://assets/vfx/elf_sun_rune.png"), "엘프 VFX(elf_sun_rune.png) 임포트 완료")
	_check(battle.vfx_mgr._tex_cache.has("elf_leaf"), "VfxManager에 elf_leaf 텍스처 로드됨")
	_check(battle.vfx_mgr._tex_cache.has("elf_sun"), "VfxManager에 elf_sun 텍스처 로드됨")

	var bgm_lobby := load("res://assets/bgm/tavern_theme.wav")
	var bgm_orc := load("res://assets/bgm/battle_slaughter_orc.wav")
	var bgm_elf := load("res://assets/bgm/battle_treelord_elf.wav")
	var bgm_dwarf := load("res://assets/bgm/battle_pilot_dwarf.wav")
	var bgm_hero := load("res://assets/bgm/hero_climax_theme.wav")
	_check(bgm_lobby is AudioStream, "로비 BGM(tavern_theme.wav) 로드 성공")
	_check(bgm_orc is AudioStream, "오크 전투 BGM(battle_slaughter_orc.wav) 로드 성공")
	_check(bgm_elf is AudioStream, "엘프 전투 BGM(battle_treelord_elf.wav) 로드 성공")
	_check(bgm_dwarf is AudioStream, "드워프 전투 BGM(battle_pilot_dwarf.wav) 로드 성공")
	_check(bgm_hero is AudioStream, "영웅 BGM(hero_climax_theme.wav) 로드 성공")
	_check(bgm_orc != bgm_elf and bgm_elf != bgm_dwarf and bgm_orc != bgm_dwarf and bgm_hero != bgm_orc, "3종족 전투/영웅 BGM이 모두 서로 다른 음원임")
	_check(battle.sound_mgr.current_bgm_track == "battle_%s" % battle._p1_race_pick, "BattleScene 기본 BGM 트랙 == 선택 종족 전투곡")
	battle.sound_mgr.play_race_battle_bgm("treelord_elf", 0.0)
	_check(battle.sound_mgr._bgm_player.stream == bgm_elf, "엘프 종족 선택 시 battle_treelord_elf.wav 재생")
	battle.sound_mgr.play_race_battle_bgm("rail_dwarf", 0.0)
	_check(battle.sound_mgr._bgm_player.stream == bgm_dwarf, "드워프 종족 선택 시 battle_pilot_dwarf.wav 재생")
	battle.sound_mgr.play_race_battle_bgm("slaughter_orc", 0.0)
	_check(battle.sound_mgr._bgm_player.stream == bgm_orc, "오크 종족 선택 시 battle_slaughter_orc.wav 재생")
	battle.sound_mgr.play_bgm("hero", 0.0)
	_check(battle.sound_mgr._bgm_player.stream == bgm_hero, "영웅 BGM 전환 시 실제 스트림 == hero_climax_theme.wav")

	_check(battle._overlays._hero_cutin_aura != null, "강화된 영웅 컷인 오라 패널 존재")
	_check(battle._overlays._hero_cutin_subtitle != null, "강화된 영웅 컷인 부제 라벨 존재")

	# 5. 회귀 테스트: 액티브 타겟 대기 중 턴 종료 시 pending_target 해제 -> 다음 턴 드로우 차단 방지
	battle.engine.phase = GameEngine.Phase.PLAY
	battle.engine.current_player = 1
	battle.event_player.is_playing = false
	battle._input_ctrl._begin_pending_target({
		"kind": "active",
		"card_id": 1,
		"active_id": "dismantle",
		"steps": 2,
		"step": 1,
		"valid_cells": [Vector2i(2, 2)],
		"hint": "1단계: 해체할 아군 고기를 클릭하세요",
		"highlight": BoardTile.Highlight.PLAY_OR_MOVE,
	})
	_check(battle._input_ctrl.is_pending_target(), "액티브 버튼 클릭 후 타겟 대기 상태 진입")
	_check(battle._end_turn_btn.disabled, "대상 선택 도중 턴 종료 버튼 잠금")
	battle._on_end_turn_pressed()
	_check(battle._input_ctrl.is_pending_target() and battle.engine.current_player == 1, "잠긴 턴 종료 입력 무시")
	# 실제 턴 전환 경로에서는 여전히 미완료 타겟을 정리해야 한다.
	battle._execute_end_turn()
	_check(not battle._input_ctrl.is_pending_target(), "턴 종료 시 타겟 대기 상태 자동 해제 (다음 턴 드로우 차단 방지)")

	battle.queue_free()

	var menu_res := load("res://scenes/MainMenu.tscn") as PackedScene
	var menu := menu_res.instantiate()
	root.add_child(menu)
	await process_frame
	_check(menu._sound_mgr != null, "MainMenu에 SoundManager 연결됨")
	_check(menu._sound_mgr.current_bgm_track == "lobby", "MainMenu 기본 BGM 트랙 == lobby")
	_check(menu._sound_mgr._bgm_player.stream == bgm_lobby, "MainMenu 실제 재생 스트림 == tavern_theme.wav")
	menu.queue_free()

	print("Phase 4A Refactor & Graveyard UI Test Summary: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
