class_name BattleOverlayController
extends Node

## BattleScene에서 분리된 오버레이 / 모달 / 배너 전담 컨트롤러
## - 중앙 턴 배너, VS 인트로, 영웅 컷인, 묘지 열람, 결과 화면, 경고 팝업
## - 로컬 2인 대전(Hotseat) 턴 전환 가림막
## - 튜토리얼 / 전술 퍼즐 목표 HUD 및 클리어 모달

signal retry_requested
signal change_race_requested
signal lobby_requested
signal hotseat_confirmed
signal tutorial_next_requested
signal tutorial_retry_requested
signal tutorial_replay_requested
signal tutorial_demo_skip_requested
signal forced_reckoning_confirmed
signal forced_reckoning_cancelled

var _host: Control

# 턴 배너
var _banner_panel: PanelContainer
var _banner_label: Label

# VS 인트로 / 영웅 컷인 / 묘지 / 결과 / 경고
var _vs_overlay: ColorRect
var _vs_p1_label: Label
var _vs_p2_label: Label
var _hero_cutin_overlay: ColorRect
var _hero_cutin_card: CardView
var _hero_cutin_title: Label
var _hero_cutin_subtitle: Label
var _hero_cutin_effect: Label
var _hero_cutin_aura: PanelContainer
var _hero_cutin_flash: ColorRect
var _grave_modal: ColorRect
var _result_modal: ColorRect
var _result_title: Label
var _result_stats: Label
var _result_retry_btn: Button
var _result_race_btn: Button
var _warn_modal: ColorRect
var _warn_label: Label
var _reckoning_confirm_modal: ColorRect
var _final_turn_banner: PanelContainer
var _final_turn_label: Label
var _final_turn_scores_label: Label

# 로컬 2인 대전 턴 전환 가림막
var _hotseat_overlay: ColorRect
var _hotseat_title: Label
var _hotseat_sub: Label

# 튜토리얼 목표 HUD & 클리어 모달
var _tut_hud: PanelContainer
var _tut_title_lbl: Label
var _tut_actions_row: HBoxContainer
var _tut_goal_lbl: Label
var _tut_guide_lbl: Label
var _tut_replay_btn: Button
var _tut_demo_skip_btn: Button
var _tut_demo_lbl: Label
var _tut_error_lbl: Label
var _tut_wrong_marker: Label
var _reckoning_confirm_btn: Button
var _tut_clear_modal: ColorRect
var _tut_clear_title: Label
var _tut_clear_desc: Label
var _tut_next_btn: Button


func setup(host: Control) -> void:
	_host = host
	_build_turn_banner()
	_build_stage7_overlays()
	_build_hotseat_overlay()
	_build_tutorial_overlays()
	_build_forced_reckoning_overlays()


func is_blocking_input() -> bool:
	if _warn_modal != null and _warn_modal.visible:
		return true
	if _reckoning_confirm_modal != null and _reckoning_confirm_modal.visible:
		return true
	if _grave_modal != null and _grave_modal.visible:
		return true
	if _hotseat_overlay != null and _hotseat_overlay.visible:
		return true
	if _tut_clear_modal != null and _tut_clear_modal.visible:
		return true
	return false


func hide_match_modals() -> void:
	if _result_modal != null:
		_result_modal.visible = false
	if _grave_modal != null:
		_grave_modal.visible = false
	if _hotseat_overlay != null:
		_hotseat_overlay.visible = false
	if _tut_clear_modal != null:
		_tut_clear_modal.visible = false
	if _reckoning_confirm_modal != null:
		_reckoning_confirm_modal.visible = false
	if _final_turn_banner != null:
		_final_turn_banner.visible = false


func show_banner(text: String, hold_sec: float) -> void:
	if _banner_panel == null:
		return
	_banner_label.text = text
	_banner_panel.visible = true
	_banner_panel.modulate.a = 0.0
	_banner_panel.scale = Vector2(0.88, 0.88)
	_banner_panel.pivot_offset = _banner_panel.size * 0.5

	var tw := _host.create_tween()
	tw.set_parallel(true)
	tw.tween_property(_banner_panel, "modulate:a", 1.0, 0.16)
	tw.tween_property(_banner_panel, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished

	await _host.get_tree().create_timer(hold_sec).timeout

	var tw_out := _host.create_tween()
	tw_out.tween_property(_banner_panel, "modulate:a", 0.0, 0.18)
	await tw_out.finished
	_banner_panel.visible = false


func show_warning(msg: String) -> void:
	if msg == "" or _warn_modal == null:
		return
	_warn_label.text = msg
	_warn_modal.visible = true


func show_vs_intro(p1_label: String, p2_label: String, dur_scale: float = 1.0) -> void:
	_vs_p1_label.text = p1_label
	_vs_p2_label.text = p2_label
	_vs_overlay.visible = true
	_vs_overlay.modulate.a = 0.0
	var tw := _host.create_tween()
	tw.tween_property(_vs_overlay, "modulate:a", 1.0, 0.18 / dur_scale)
	await tw.finished
	await _host.get_tree().create_timer(0.75 / dur_scale).timeout
	var tw_out := _host.create_tween()
	tw_out.tween_property(_vs_overlay, "modulate:a", 0.0, 0.22 / dur_scale)
	await tw_out.finished
	_vs_overlay.visible = false


func show_hero_cutin(hero_card: CardData, dur_scale: float = 1.0) -> void:
	var accent := Color(1.0, 0.84, 0.36)
	var sub_txt := "전설 영웅 프로모션!"
	match hero_card.race:
		"slaughter_orc":
			accent = Color(0.98, 0.28, 0.20)
			sub_txt = "도살자 오크 전설 영웅 강림!"
		"treelord_elf":
			accent = Color(0.28, 0.96, 0.58)
			sub_txt = "트리로드 엘프 고대 숲의 군주 강림!"
		"rail_dwarf":
			accent = Color(1.0, 0.76, 0.24)
			sub_txt = "철거광 드워프 폭주 열차 출격!"

	_hero_cutin_subtitle.text = sub_txt
	_hero_cutin_subtitle.add_theme_color_override("font_color", accent.lightened(0.22))
	_hero_cutin_title.text = "★ %s ★" % hero_card.name
	_hero_cutin_title.add_theme_color_override("font_color", Color(1.0, 0.95, 0.78))
	_hero_cutin_effect.text = hero_card.rules_text if not hero_card.rules_text.is_empty() else hero_card.effect_text

	var aura_sb := _hero_cutin_aura.get_theme_stylebox("panel") as StyleBoxFlat
	if aura_sb != null:
		aura_sb.border_color = accent
		aura_sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.72)

	_hero_cutin_card.setup(hero_card, false, true)
	_hero_cutin_overlay.visible = true
	_hero_cutin_overlay.modulate.a = 0.0
	_hero_cutin_aura.pivot_offset = _hero_cutin_aura.size * 0.5
	_hero_cutin_aura.scale = Vector2(1.75, 1.75)
	_hero_cutin_flash.color = Color(accent.r, accent.g, accent.b, 0.55)
	_hero_cutin_flash.visible = true

	var tw := _host.create_tween().set_parallel(true)
	tw.tween_property(_hero_cutin_overlay, "modulate:a", 1.0, 0.16 / dur_scale)
	tw.tween_property(_hero_cutin_aura, "scale", Vector2.ONE, 0.28 / dur_scale).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_hero_cutin_flash, "color:a", 0.0, 0.34 / dur_scale)
	await tw.finished
	_hero_cutin_flash.visible = false

	# 착지 임팩트 미세 흔들림
	var orig_pos := _hero_cutin_aura.position
	var shake := _host.create_tween()
	for dx in [-10.0, 9.0, -6.0, 4.0, 0.0]:
		shake.tween_property(_hero_cutin_aura, "position", orig_pos + Vector2(dx, 0.0), 0.032 / dur_scale)
	await shake.finished

	await _host.get_tree().create_timer(1.15 / dur_scale).timeout
	var tw_out := _host.create_tween().set_parallel(true)
	tw_out.tween_property(_hero_cutin_overlay, "modulate:a", 0.0, 0.24 / dur_scale)
	tw_out.tween_property(_hero_cutin_aura, "scale", Vector2(1.12, 1.12), 0.24 / dur_scale)
	await tw_out.finished
	_hero_cutin_overlay.visible = false


func open_graveyard_modal(engine: GameEngine, active_player: int = 1) -> void:
	if _grave_modal != null:
		_grave_modal.open_for(engine, active_player)


func open_graveyard_selection(
	engine: GameEngine,
	player: int,
	title_text: String,
	filter_fn: Callable,
	on_selected: Callable,
	on_cancelled: Callable = Callable()
) -> void:
	if _grave_modal != null:
		_grave_modal.open_for_selection(engine, player, title_text, filter_fn, on_selected, on_cancelled)


func show_result_modal(w: int, reason: String, engine: GameEngine, is_local_2p: bool = false, viewer_player: int = 1, practice_review: String = "") -> void:
	if is_local_2p:
		_result_title.text = "무승부!" if w == -1 else ("플레이어 1 승리!" if w == 1 else "플레이어 2 승리!")
	else:
		_result_title.text = "무승부!" if w == -1 else ("승리!" if w == viewer_player else "패배...")
	var reason_txt := "점령 승리"
	match reason:
		"capture": reason_txt = "점령 승리"
		"forced_reckoning": reason_txt = "계가 무승부" if w == -1 else "계가 승리"
		"deck_exhausted": reason_txt = "계가 무승부 (덱 소진)" if w == -1 else "계가 승리 (덱 소진)"
		"surrender": reason_txt = "항복"
		"opponent_disconnected": reason_txt = "상대 탈주 / 연결 끊김 (부전승)"
	var is_disconnect := (reason == "opponent_disconnected")
	if _result_retry_btn != null:
		_result_retry_btn.visible = not is_disconnect
	if _result_race_btn != null:
		_result_race_btn.visible = not is_disconnect
	var scores := engine.get_capture_scores()
	_result_stats.text = "종료 사유: %s\n총 진행 턴: %d턴\n최종 점령: P1 %d칸  vs  P2 %d칸%s" % [
		reason_txt, engine.turn_number, scores[1], scores[2], ("\n\n" + practice_review) if practice_review != "" else ""
	]
	_result_modal.visible = true


func show_hotseat_curtain(player_num: int, race_label: String, turn_num: int) -> void:
	_hotseat_title.text = "플레이어 %d (%s) 차례 — 턴 %d" % [player_num, race_label, turn_num]
	_hotseat_sub.text = "상대방이 화면을 보지 않도록 주의하세요.\n준비되면 아래 버튼을 눌러 손패를 확인하고 턴을 진행하세요."
	_hotseat_overlay.visible = true


func show_tutorial_hud(stage: Dictionary, step_idx: int = 0, total_steps: int = 1, step_data: Dictionary = {}) -> void:
	set_tutorial_demo_skip_visible(false)
	var step_tag := "  [단계 %d / %d]" % [step_idx + 1, maxi(1, total_steps)] if total_steps > 1 else ""
	_tut_title_lbl.text = "%s%s" % [str(stage.get("title", "")), step_tag]
	var goal_txt := str(step_data.get("goal", stage.get("goal", "")))
	var guide_txt := str(step_data.get("guide", ""))
	var actions: Array = step_data.get("actions", [])

	if _tut_actions_row != null:
		for ch in _tut_actions_row.get_children():
			ch.queue_free()
		_tut_actions_row.visible = not actions.is_empty()
		for i in range(actions.size()):
			var act: Dictionary = actions[i] if actions[i] is Dictionary else {"text": str(actions[i])}
			_tut_actions_row.add_child(_make_action_chip(i + 1, act))
			if i < actions.size() - 1:
				var arrow := Label.new()
				arrow.text = "→"
				arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				arrow.add_theme_font_size_override("font_size", 22)
				arrow.add_theme_color_override("font_color", Color(0.76, 0.90, 0.80))
				_tut_actions_row.add_child(arrow)

	_tut_goal_lbl.text = goal_txt
	_tut_goal_lbl.visible = goal_txt != ""
	if _tut_guide_lbl != null:
		_tut_guide_lbl.text = guide_txt
		_tut_guide_lbl.visible = guide_txt != ""
	if _tut_demo_lbl != null:
		_tut_demo_lbl.visible = false
	if _tut_error_lbl != null:
		_tut_error_lbl.visible = false
	if _tut_wrong_marker != null:
		_tut_wrong_marker.visible = false
	if _tut_replay_btn != null:
		var cat := int(stage.get("category", -1))
		_tut_replay_btn.visible = (cat >= 0 and cat <= 3)
	_tut_hud.visible = true


func show_practice_tip(turn_idx: int) -> void:
	var tips := [
		{"goal": "1턴 · 드로우 더미에서 카드를 뽑으세요.", "guide": "유닛·건물·마법 중 필요한 카드를 고른 뒤 손패에서 확인하세요."},
		{"goal": "2턴 · 손패의 카드를 보드에 배치하세요.", "guide": "유닛과 건물은 내 진영 맨 아래 줄의 빈 칸에 놓습니다."},
		{"goal": "3턴 · 기물을 이동하거나 공격하세요.", "guide": "기물을 선택해 이동·공격 가능한 칸을 확인하고, 9칸 점령을 노리세요."},
	]
	if turn_idx < 0 or turn_idx >= tips.size():
		hide_tutorial_hud()
		return
	show_tutorial_hud({"title": "AI 실전 연습", "category": 5}, turn_idx, 3, tips[turn_idx])


func _make_action_chip(step_num: int, act: Dictionary) -> PanelContainer:
	var color_key := str(act.get("color", "green"))
	var is_warm := (color_key == "orange" or color_key == "red")
	var border_col := Color(1.0, 0.56, 0.24, 0.98) if is_warm else Color(0.32, 0.92, 0.52, 0.98)
	var bg_col := Color(0.28, 0.14, 0.08, 0.95) if is_warm else Color(0.08, 0.24, 0.14, 0.95)
	var badge_col := Color(0.96, 0.44, 0.18) if is_warm else Color(0.22, 0.80, 0.42)

	var chip := PanelContainer.new()
	chip.custom_minimum_size = Vector2(0, 44)
	var chip_sb := StyleBoxFlat.new()
	chip_sb.bg_color = bg_col
	chip_sb.border_color = border_col
	chip_sb.set_border_width_all(2)
	chip_sb.set_corner_radius_all(8)
	chip_sb.content_margin_left = 10
	chip_sb.content_margin_right = 12
	chip_sb.content_margin_top = 4
	chip_sb.content_margin_bottom = 4
	chip.add_theme_stylebox_override("panel", chip_sb)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	chip.add_child(row)

	var num_box := PanelContainer.new()
	num_box.custom_minimum_size = Vector2(26, 26)
	var num_sb := StyleBoxFlat.new()
	num_sb.bg_color = badge_col
	num_sb.set_corner_radius_all(13)
	num_box.add_theme_stylebox_override("panel", num_sb)
	row.add_child(num_box)

	var num_lbl := Label.new()
	num_lbl.text = str(step_num)
	num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	num_lbl.add_theme_font_size_override("font_size", 15)
	num_lbl.add_theme_color_override("font_color", Color(0.05, 0.06, 0.05))
	num_box.add_child(num_lbl)

	var act_lbl := Label.new()
	act_lbl.text = str(act.get("text", ""))
	act_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	act_lbl.add_theme_font_size_override("font_size", 22)
	act_lbl.add_theme_color_override("font_color", Color(0.98, 0.98, 0.94))
	act_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.04, 0.95))
	act_lbl.add_theme_constant_override("outline_size", 2)
	row.add_child(act_lbl)

	return chip


func hide_tutorial_hud() -> void:
	if _tut_hud != null:
		_tut_hud.visible = false
	set_tutorial_demo_skip_visible(false)
	hide_tutorial_demo_banner()
	hide_tutorial_wrong_marker()


func show_tutorial_demo_banner(text: String) -> void:
	if _tut_demo_lbl == null:
		return
	_tut_demo_lbl.text = text
	_tut_demo_lbl.visible = text != ""


func hide_tutorial_demo_banner() -> void:
	if _tut_demo_lbl != null:
		_tut_demo_lbl.visible = false


func pulse_tutorial_action(index: int) -> void:
	if _tut_actions_row == null:
		return
	var chip_idx := 0
	for ch in _tut_actions_row.get_children():
		if ch is PanelContainer:
			if chip_idx == index:
				var ctrl := ch as Control
				ctrl.pivot_offset = ctrl.size * 0.5
				var tw := _host.create_tween()
				tw.tween_property(ctrl, "scale", Vector2(1.15, 1.15), 0.16)
				tw.tween_property(ctrl, "scale", Vector2.ONE, 0.18)
				return
			chip_idx += 1


func pulse_tutorial_button(which: String) -> void:
	var btn: Control = null
	if which == "end_turn" and "_end_turn_btn" in _host:
		btn = _host.get("_end_turn_btn") as Control
	elif which == "confirm":
		btn = _reckoning_confirm_btn
	if btn == null or not is_instance_valid(btn):
		return
	btn.pivot_offset = btn.size * 0.5
	var orig_mod := btn.modulate
	var tw := _host.create_tween()
	tw.tween_property(btn, "scale", Vector2(1.14, 1.14), 0.16)
	tw.parallel().tween_property(btn, "modulate", Color(1.3, 1.25, 0.8), 0.16)
	tw.tween_property(btn, "scale", Vector2.ONE, 0.18)
	tw.parallel().tween_property(btn, "modulate", orig_mod, 0.18)


func show_tutorial_wrong_marker(global_pos: Vector2, message: String) -> void:
	if _tut_error_lbl != null:
		_tut_error_lbl.text = "✗  %s" % message
		_tut_error_lbl.visible = message != ""
	if _tut_wrong_marker != null:
		_tut_wrong_marker.visible = true
		_tut_wrong_marker.global_position = global_pos - _tut_wrong_marker.size * 0.5
		_tut_wrong_marker.pivot_offset = _tut_wrong_marker.size * 0.5
		_tut_wrong_marker.scale = Vector2(1.35, 1.35)
		var tw := _host.create_tween()
		tw.tween_property(_tut_wrong_marker, "scale", Vector2.ONE, 0.20)


func hide_tutorial_wrong_marker() -> void:
	if _tut_error_lbl != null:
		_tut_error_lbl.visible = false
	if _tut_wrong_marker != null:
		_tut_wrong_marker.visible = false


func set_tutorial_replay_visible(visible_flag: bool) -> void:
	if _tut_replay_btn != null:
		_tut_replay_btn.visible = visible_flag


func set_tutorial_demo_skip_visible(visible_flag: bool) -> void:
	if _tut_demo_skip_btn != null:
		_tut_demo_skip_btn.visible = visible_flag


func get_tutorial_hud_center_global() -> Vector2:
	if _tut_hud != null:
		return _tut_hud.global_position + _tut_hud.size * 0.5
	return Vector2(640, 120)


func show_tutorial_clear(stage: Dictionary, has_next: bool) -> void:
	_tut_clear_title.text = "튜토리얼 완료!"
	var summary := str(stage.get("summary", "목표를 완벽하게 달성했습니다!"))
	_tut_clear_desc.text = "%s\n\n%s" % [str(stage.get("title", "")), summary]
	_tut_next_btn.visible = has_next
	_tut_clear_modal.visible = true


func _build_turn_banner() -> void:
	_banner_panel = PanelContainer.new()
	_banner_panel.anchor_left = 0.25
	_banner_panel.anchor_right = 0.75
	_banner_panel.anchor_top = 0.40
	_banner_panel.anchor_bottom = 0.54
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.z_index = 450
	_banner_panel.visible = false

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.08, 0.05, 0.94)
	sb.border_color = Color(0.95, 0.78, 0.34)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(12)
	_banner_panel.add_theme_stylebox_override("panel", sb)
	_host.add_child(_banner_panel)

	_banner_label = Label.new()
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 32)
	_banner_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.52))
	_banner_panel.add_child(_banner_label)


func _build_stage7_overlays() -> void:
	# 1) VS 매치 인트로 오버레이
	_vs_overlay = ColorRect.new()
	_vs_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vs_overlay.color = Color(0.04, 0.03, 0.03, 0.78)
	_vs_overlay.z_index = 480
	_vs_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vs_overlay.visible = false
	_host.add_child(_vs_overlay)

	var vs_center := CenterContainer.new()
	vs_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vs_overlay.add_child(vs_center)

	var vs_row := HBoxContainer.new()
	vs_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vs_row.add_theme_constant_override("separation", 32)
	vs_center.add_child(vs_row)

	_vs_p1_label = Label.new()
	_vs_p1_label.add_theme_font_size_override("font_size", 32)
	_vs_p1_label.add_theme_color_override("font_color", Color(0.52, 0.84, 1.0))
	vs_row.add_child(_vs_p1_label)

	var vs_mid := Label.new()
	vs_mid.text = "VS"
	vs_mid.add_theme_font_size_override("font_size", 46)
	vs_mid.add_theme_color_override("font_color", Color(1.0, 0.84, 0.34))
	vs_row.add_child(vs_mid)

	_vs_p2_label = Label.new()
	_vs_p2_label.add_theme_font_size_override("font_size", 32)
	_vs_p2_label.add_theme_color_override("font_color", Color(1.0, 0.54, 0.46))
	vs_row.add_child(_vs_p2_label)

	# 2) 영웅 프로모션 풀스크린 컷인 (종족별 테마 글로우 + 슬램 줌 연출)
	_hero_cutin_overlay = ColorRect.new()
	_hero_cutin_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hero_cutin_overlay.color = Color(0.04, 0.03, 0.02, 0.86)
	_hero_cutin_overlay.z_index = 490
	_hero_cutin_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero_cutin_overlay.visible = false
	_host.add_child(_hero_cutin_overlay)

	_hero_cutin_flash = ColorRect.new()
	_hero_cutin_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hero_cutin_flash.color = Color(1.0, 0.85, 0.35, 0.0)
	_hero_cutin_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero_cutin_overlay.add_child(_hero_cutin_flash)

	var hc_center := CenterContainer.new()
	hc_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hero_cutin_overlay.add_child(hc_center)

	var hc_vbox := VBoxContainer.new()
	hc_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hc_vbox.add_theme_constant_override("separation", 12)
	hc_center.add_child(hc_vbox)

	_hero_cutin_subtitle = Label.new()
	_hero_cutin_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hero_cutin_subtitle.add_theme_font_size_override("font_size", 16)
	_hero_cutin_subtitle.add_theme_color_override("font_color", Color(1.0, 0.86, 0.48))
	hc_vbox.add_child(_hero_cutin_subtitle)

	_hero_cutin_title = Label.new()
	_hero_cutin_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hero_cutin_title.add_theme_font_size_override("font_size", 38)
	_hero_cutin_title.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	_hero_cutin_title.add_theme_color_override("font_outline_color", Color(0.10, 0.05, 0.02))
	_hero_cutin_title.add_theme_constant_override("outline_size", 6)
	hc_vbox.add_child(_hero_cutin_title)

	_hero_cutin_aura = PanelContainer.new()
	_hero_cutin_aura.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var aura_sb := StyleBoxFlat.new()
	aura_sb.bg_color = Color(0.10, 0.07, 0.05, 0.90)
	aura_sb.border_color = Color(1.0, 0.84, 0.36)
	aura_sb.set_border_width_all(4)
	aura_sb.set_corner_radius_all(16)
	aura_sb.set_content_margin_all(18)
	aura_sb.shadow_color = Color(1.0, 0.82, 0.30, 0.72)
	aura_sb.shadow_size = 24
	_hero_cutin_aura.add_theme_stylebox_override("panel", aura_sb)
	hc_vbox.add_child(_hero_cutin_aura)

	var hc_card_wrap := CenterContainer.new()
	hc_card_wrap.custom_minimum_size = Vector2(210, 286)
	_hero_cutin_aura.add_child(hc_card_wrap)

	_hero_cutin_card = CardView.new()
	_hero_cutin_card.scale = Vector2(1.32, 1.32)
	hc_card_wrap.add_child(_hero_cutin_card)

	_hero_cutin_effect = Label.new()
	_hero_cutin_effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hero_cutin_effect.add_theme_font_size_override("font_size", 15)
	_hero_cutin_effect.add_theme_color_override("font_color", Color(0.95, 0.92, 0.84))
	hc_vbox.add_child(_hero_cutin_effect)

	# 3) 시각적 묘지 열람 모달 (GraveyardModal)
	var gm_script := load("res://scripts/ui/GraveyardModal.gd") as GDScript
	_grave_modal = gm_script.new()
	_host.add_child(_grave_modal)

	var g_sb := StyleBoxFlat.new()
	g_sb.bg_color = Color(0.14, 0.11, 0.09)
	g_sb.border_color = Color(0.82, 0.66, 0.34)
	g_sb.set_border_width_all(3)
	g_sb.set_corner_radius_all(14)
	g_sb.set_content_margin_all(18)

	# 4) 승리 / 패배 / 무승부 결과 화면 모달
	_result_modal = ColorRect.new()
	_result_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_modal.color = Color(0.03, 0.02, 0.02, 0.76)
	_result_modal.z_index = 520
	_result_modal.visible = false
	_host.add_child(_result_modal)

	var r_center := CenterContainer.new()
	r_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_modal.add_child(r_center)

	var r_box := PanelContainer.new()
	r_box.custom_minimum_size = Vector2(520, 380)
	r_box.add_theme_stylebox_override("panel", g_sb)
	r_center.add_child(r_box)

	var r_vbox := VBoxContainer.new()
	r_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	r_vbox.add_theme_constant_override("separation", 14)
	r_box.add_child(r_vbox)

	_result_title = Label.new()
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title.add_theme_font_size_override("font_size", 32)
	_result_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44))
	r_vbox.add_child(_result_title)

	_result_stats = Label.new()
	_result_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_stats.add_theme_font_size_override("font_size", 14)
	_result_stats.add_theme_color_override("font_color", Color(0.92, 0.88, 0.80))
	r_vbox.add_child(_result_stats)

	var r_btns := HBoxContainer.new()
	r_btns.add_theme_constant_override("separation", 10)
	r_vbox.add_child(r_btns)

	_result_retry_btn = Button.new()
	_result_retry_btn.text = "바로 재대전"
	_result_retry_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result_retry_btn.custom_minimum_size = Vector2(0, 44)
	_result_retry_btn.pressed.connect(func() -> void:
		_result_modal.visible = false
		retry_requested.emit()
	)
	r_btns.add_child(_result_retry_btn)

	_result_race_btn = Button.new()
	_result_race_btn.text = "종족 변경"
	_result_race_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result_race_btn.custom_minimum_size = Vector2(0, 44)
	_result_race_btn.pressed.connect(func() -> void:
		_result_modal.visible = false
		change_race_requested.emit()
	)
	r_btns.add_child(_result_race_btn)

	var r_lobby := Button.new()
	r_lobby.text = "로비로"
	r_lobby.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_lobby.custom_minimum_size = Vector2(0, 44)
	r_lobby.pressed.connect(func() -> void:
		_result_modal.visible = false
		lobby_requested.emit()
	)
	r_btns.add_child(r_lobby)

	# 5) 규칙 위반 / 발동 불가 경고 팝업
	_warn_modal = ColorRect.new()
	_warn_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warn_modal.color = Color(0.04, 0.02, 0.02, 0.62)
	_warn_modal.z_index = 550
	_warn_modal.visible = false
	_warn_modal.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			_warn_modal.visible = false
	)
	_host.add_child(_warn_modal)

	var w_center := CenterContainer.new()
	w_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	w_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warn_modal.add_child(w_center)

	var w_box := PanelContainer.new()
	w_box.custom_minimum_size = Vector2(480, 150)
	var w_sb := StyleBoxFlat.new()
	w_sb.bg_color = Color(0.22, 0.09, 0.08, 0.97)
	w_sb.border_color = Color(1.0, 0.44, 0.28)
	w_sb.set_border_width_all(3)
	w_sb.set_corner_radius_all(14)
	w_sb.set_content_margin_all(20)
	w_box.add_theme_stylebox_override("panel", w_sb)
	w_center.add_child(w_box)

	var w_vbox := VBoxContainer.new()
	w_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	w_vbox.add_theme_constant_override("separation", 12)
	w_box.add_child(w_vbox)

	_warn_label = Label.new()
	_warn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warn_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_warn_label.add_theme_font_size_override("font_size", 18)
	_warn_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72))
	w_vbox.add_child(_warn_label)

	var w_ok := Button.new()
	w_ok.text = "확인"
	w_ok.custom_minimum_size = Vector2(120, 34)
	w_ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	w_ok.pressed.connect(func() -> void: _warn_modal.visible = false)
	w_vbox.add_child(w_ok)


func show_forced_reckoning_confirm() -> void:
	if _reckoning_confirm_modal != null:
		_reckoning_confirm_modal.visible = true


func show_final_turn_banner(p1_score: int, p2_score: int) -> void:
	if _final_turn_banner == null:
		return
	update_final_turn_scores(p1_score, p2_score)
	_final_turn_banner.visible = true


func update_final_turn_scores(p1_score: int, p2_score: int) -> void:
	if _final_turn_scores_label != null:
		_final_turn_scores_label.text = "현재 점령칸  |  P1: %d칸  vs  P2: %d칸" % [p1_score, p2_score]


func hide_final_turn_banner() -> void:
	if _final_turn_banner != null:
		_final_turn_banner.visible = false


func _build_forced_reckoning_overlays() -> void:
	# 강제계가 신청 확인 대화상자
	_reckoning_confirm_modal = ColorRect.new()
	_reckoning_confirm_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reckoning_confirm_modal.color = Color(0.04, 0.03, 0.02, 0.68)
	_reckoning_confirm_modal.z_index = 560
	_reckoning_confirm_modal.visible = false
	_host.add_child(_reckoning_confirm_modal)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reckoning_confirm_modal.add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(520, 175)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.10, 0.07, 0.98)
	sb.border_color = Color(0.95, 0.78, 0.34)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(22)
	box.add_theme_stylebox_override("panel", sb)
	center.add_child(box)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	box.add_child(vbox)

	var msg_lbl := Label.new()
	msg_lbl.text = "아무 행동 없이 턴을 종료하면 강제 계가를 신청합니다."
	msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg_lbl.add_theme_font_size_override("font_size", 18)
	msg_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.76))
	vbox.add_child(msg_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	vbox.add_child(btn_row)

	_reckoning_confirm_btn = Button.new()
	_reckoning_confirm_btn.text = "확인 (강제 계가 신청)"
	_reckoning_confirm_btn.custom_minimum_size = Vector2(180, 38)
	_reckoning_confirm_btn.pressed.connect(func() -> void:
		_reckoning_confirm_modal.visible = false
		forced_reckoning_confirmed.emit()
	)
	btn_row.add_child(_reckoning_confirm_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "취소"
	cancel_btn.custom_minimum_size = Vector2(120, 38)
	cancel_btn.pressed.connect(func() -> void:
		_reckoning_confirm_modal.visible = false
		forced_reckoning_cancelled.emit()
	)
	btn_row.add_child(cancel_btn)

	# 최종 턴 상시 배너 + 양측 점령칸 수 표시
	_final_turn_banner = PanelContainer.new()
	_final_turn_banner.anchor_left = 0.22
	_final_turn_banner.anchor_right = 0.78
	_final_turn_banner.anchor_top = 0.015
	_final_turn_banner.anchor_bottom = 0.095
	_final_turn_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_final_turn_banner.z_index = 410
	_final_turn_banner.visible = false

	var fb_sb := StyleBoxFlat.new()
	fb_sb.bg_color = Color(0.18, 0.09, 0.06, 0.94)
	fb_sb.border_color = Color(1.0, 0.72, 0.28)
	fb_sb.set_border_width_all(2)
	fb_sb.set_corner_radius_all(10)
	fb_sb.set_content_margin_all(8)
	_final_turn_banner.add_theme_stylebox_override("panel", fb_sb)
	_host.add_child(_final_turn_banner)

	var fb_vbox := VBoxContainer.new()
	fb_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	fb_vbox.add_theme_constant_override("separation", 2)
	_final_turn_banner.add_child(fb_vbox)

	_final_turn_label = Label.new()
	_final_turn_label.text = "이번 턴이 마지막 턴입니다. 종료 시 점령칸 수로 승패가 판정됩니다."
	_final_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_final_turn_label.add_theme_font_size_override("font_size", 14)
	_final_turn_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	fb_vbox.add_child(_final_turn_label)

	_final_turn_scores_label = Label.new()
	_final_turn_scores_label.text = "현재 점령칸  |  P1: 0칸  vs  P2: 0칸"
	_final_turn_scores_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_final_turn_scores_label.add_theme_font_size_override("font_size", 13)
	_final_turn_scores_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.98))
	fb_vbox.add_child(_final_turn_scores_label)


func _build_hotseat_overlay() -> void:
	_hotseat_overlay = ColorRect.new()
	_hotseat_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hotseat_overlay.color = Color(0.05, 0.04, 0.03, 0.94)
	_hotseat_overlay.z_index = 530
	_hotseat_overlay.visible = false
	_host.add_child(_hotseat_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hotseat_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(480, 220)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.11, 0.08, 0.98)
	sb.border_color = Color(0.92, 0.74, 0.34)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	_hotseat_title = Label.new()
	_hotseat_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hotseat_title.add_theme_font_size_override("font_size", 24)
	_hotseat_title.add_theme_color_override("font_color", Color(0.98, 0.86, 0.44))
	v.add_child(_hotseat_title)

	_hotseat_sub = Label.new()
	_hotseat_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hotseat_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hotseat_sub.add_theme_font_size_override("font_size", 14)
	_hotseat_sub.add_theme_color_override("font_color", Color(0.88, 0.84, 0.76))
	v.add_child(_hotseat_sub)

	var btn := Button.new()
	btn.text = "턴 시작 (손패 확인)"
	btn.custom_minimum_size = Vector2(220, 46)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 16)
	btn.pressed.connect(func() -> void:
		_hotseat_overlay.visible = false
		hotseat_confirmed.emit()
	)
	v.add_child(btn)


func _build_tutorial_overlays() -> void:
	# 상단 목표 HUD 배너
	_tut_hud = PanelContainer.new()
	_tut_hud.anchor_left = 0.01
	_tut_hud.anchor_right = 0.255
	_tut_hud.anchor_top = 0.015
	_tut_hud.anchor_bottom = 0.015
	_tut_hud.offset_bottom = 166
	_tut_hud.z_index = 420
	_tut_hud.mouse_filter = Control.MOUSE_FILTER_PASS
	_tut_hud.visible = false

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.16, 0.13, 0.94)
	sb.border_color = Color(0.42, 0.86, 0.62, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(10)
	_tut_hud.add_theme_stylebox_override("panel", sb)
	_host.add_child(_tut_hud)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	_tut_hud.add_child(h)

	var text_v := VBoxContainer.new()
	text_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_v.add_theme_constant_override("separation", 3)
	h.add_child(text_v)

	_tut_title_lbl = Label.new()
	_tut_title_lbl.add_theme_font_size_override("font_size", 18)
	_tut_title_lbl.add_theme_color_override("font_color", Color(0.62, 0.98, 0.76))
	text_v.add_child(_tut_title_lbl)

	_tut_actions_row = HBoxContainer.new()
	_tut_actions_row.add_theme_constant_override("separation", 8)
	_tut_actions_row.visible = false
	text_v.add_child(_tut_actions_row)

	_tut_goal_lbl = Label.new()
	_tut_goal_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tut_goal_lbl.add_theme_font_size_override("font_size", 18)
	_tut_goal_lbl.add_theme_color_override("font_color", Color(0.96, 0.96, 0.90))
	text_v.add_child(_tut_goal_lbl)

	_tut_guide_lbl = Label.new()
	_tut_guide_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tut_guide_lbl.add_theme_font_size_override("font_size", 15)
	_tut_guide_lbl.add_theme_color_override("font_color", Color(0.78, 0.90, 0.84))
	text_v.add_child(_tut_guide_lbl)

	_tut_demo_lbl = Label.new()
	_tut_demo_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tut_demo_lbl.visible = false
	_tut_demo_lbl.add_theme_font_size_override("font_size", 16)
	_tut_demo_lbl.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))
	text_v.add_child(_tut_demo_lbl)

	_tut_error_lbl = Label.new()
	_tut_error_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tut_error_lbl.visible = false
	_tut_error_lbl.add_theme_font_size_override("font_size", 16)
	_tut_error_lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.36))
	text_v.add_child(_tut_error_lbl)

	var btn_v := VBoxContainer.new()
	btn_v.add_theme_constant_override("separation", 4)
	h.add_child(btn_v)

	_tut_demo_skip_btn = Button.new()
	_tut_demo_skip_btn.text = "시범 건너뛰기"
	_tut_demo_skip_btn.custom_minimum_size = Vector2(116, 30)
	_tut_demo_skip_btn.visible = false
	_tut_demo_skip_btn.pressed.connect(func() -> void: tutorial_demo_skip_requested.emit())
	btn_v.add_child(_tut_demo_skip_btn)

	var retry_btn := Button.new()
	retry_btn.text = "다시하기"
	retry_btn.custom_minimum_size = Vector2(88, 30)
	retry_btn.pressed.connect(func() -> void: tutorial_retry_requested.emit())
	btn_v.add_child(retry_btn)

	_tut_replay_btn = Button.new()
	_tut_replay_btn.text = "예시 보기"
	_tut_replay_btn.custom_minimum_size = Vector2(88, 30)
	_tut_replay_btn.visible = false
	_tut_replay_btn.pressed.connect(func() -> void: tutorial_replay_requested.emit())
	btn_v.add_child(_tut_replay_btn)

	var exit_btn := Button.new()
	exit_btn.text = "로비"
	exit_btn.custom_minimum_size = Vector2(88, 30)
	exit_btn.pressed.connect(func() -> void: lobby_requested.emit())
	btn_v.add_child(exit_btn)

	# 튜토리얼 클리어 모달
	_tut_clear_modal = ColorRect.new()
	_tut_clear_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tut_clear_modal.color = Color(0.03, 0.04, 0.03, 0.78)
	_tut_clear_modal.z_index = 535
	_tut_clear_modal.visible = false
	_host.add_child(_tut_clear_modal)

	_tut_wrong_marker = Label.new()
	_tut_wrong_marker.text = "✗"
	_tut_wrong_marker.custom_minimum_size = Vector2(64, 64)
	_tut_wrong_marker.size = Vector2(64, 64)
	_tut_wrong_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tut_wrong_marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tut_wrong_marker.add_theme_font_size_override("font_size", 54)
	_tut_wrong_marker.add_theme_color_override("font_color", Color(1.0, 0.24, 0.22))
	_tut_wrong_marker.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.02, 0.96))
	_tut_wrong_marker.add_theme_constant_override("outline_size", 5)
	_tut_wrong_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tut_wrong_marker.z_index = 570
	_tut_wrong_marker.visible = false
	_host.add_child(_tut_wrong_marker)

	var c_center := CenterContainer.new()
	c_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tut_clear_modal.add_child(c_center)

	var c_box := PanelContainer.new()
	c_box.custom_minimum_size = Vector2(440, 230)
	var c_sb := StyleBoxFlat.new()
	c_sb.bg_color = Color(0.11, 0.16, 0.13, 0.98)
	c_sb.border_color = Color(0.44, 0.92, 0.62)
	c_sb.set_border_width_all(3)
	c_sb.set_corner_radius_all(14)
	c_sb.set_content_margin_all(22)
	c_box.add_theme_stylebox_override("panel", c_sb)
	c_center.add_child(c_box)

	var c_v := VBoxContainer.new()
	c_v.alignment = BoxContainer.ALIGNMENT_CENTER
	c_v.add_theme_constant_override("separation", 14)
	c_box.add_child(c_v)

	_tut_clear_title = Label.new()
	_tut_clear_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tut_clear_title.add_theme_font_size_override("font_size", 28)
	_tut_clear_title.add_theme_color_override("font_color", Color(0.56, 0.98, 0.68))
	c_v.add_child(_tut_clear_title)

	_tut_clear_desc = Label.new()
	_tut_clear_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tut_clear_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tut_clear_desc.add_theme_font_size_override("font_size", 14)
	_tut_clear_desc.add_theme_color_override("font_color", Color(0.92, 0.94, 0.88))
	c_v.add_child(_tut_clear_desc)

	var c_btns := HBoxContainer.new()
	c_btns.add_theme_constant_override("separation", 10)
	c_v.add_child(c_btns)

	_tut_next_btn = Button.new()
	_tut_next_btn.text = "다음 스테이지"
	_tut_next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tut_next_btn.custom_minimum_size = Vector2(0, 42)
	_tut_next_btn.pressed.connect(func() -> void:
		_tut_clear_modal.visible = false
		tutorial_next_requested.emit()
	)
	c_btns.add_child(_tut_next_btn)

	var c_retry := Button.new()
	c_retry.text = "다시 하기"
	c_retry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c_retry.custom_minimum_size = Vector2(0, 42)
	c_retry.pressed.connect(func() -> void:
		_tut_clear_modal.visible = false
		tutorial_retry_requested.emit()
	)
	c_btns.add_child(c_retry)

	var c_lobby := Button.new()
	c_lobby.text = "로비로"
	c_lobby.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c_lobby.custom_minimum_size = Vector2(0, 42)
	c_lobby.pressed.connect(func() -> void:
		_tut_clear_modal.visible = false
		lobby_requested.emit()
	)
	c_btns.add_child(c_lobby)
