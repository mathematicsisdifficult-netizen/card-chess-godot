class_name BoardToken
extends Control

signal attack_impact_reached

## 3단계: 유형별 실루엣 분리 보드 기물 토큰
## 유닛 = 하스스톤식 타원 초상화 / 건물 = 각진 성채·방패형
## 중립 행동 가능 링, 별도 액티브 가능 아이콘(금색 돌격과 구분), 대상 역할 링, 이동/공격 기회 도트.
## 맥동은 턴 시작/호버 시 1회 트윈으로만 발생(상시 redraw 없음).

signal token_drag_started(token: BoardToken)
signal token_hovered(token: BoardToken, is_hovering: bool)

const TOKEN_SIZE := Vector2(92, 100)

var card_data: CardData
var grid_pos: Vector2i = Vector2i(-1, -1)
## BattleScene가 핫시트/온라인 관전 관점 전달용으로 설정한다.
var viewer_player: int = 1

var _aura: Panel
var _back_peek: Panel
var _body: PanelContainer
var _inner_portrait: Panel
var _portrait_tex: TextureRect
var _name_shade: ColorRect
var _name_lbl: Label
var _sub_lbl: Label
var _coexist_ribbon: CoexistDecal
var _coexist_partner_box: PanelContainer
var _coexist_partner_crest: PartnerCrest
var _coexist_partner_lbl: Label
var _atk_lbl: Label
var _hp_lbl: Label
var _def_lbl: Label
var _spd_lbl: Label
var _action_badge: Label
var _satiety_lbl: Label
var _move_dot: ActionPip
var _atk_dot: ActionPip
var _track_arrow_up: TrackArrow
var _track_arrow_down: TrackArrow
var _track_arrow_left: TrackArrow
var _track_arrow_right: TrackArrow
var _top_left_row: HBoxContainer
var _top_right_row: HBoxContainer
var _return_emblem: StatusEmblem
var _status_row: HBoxContainer
var _target_marker: TargetRingMarker
var _active_ready_icon: ActiveReadyIcon
var _pulse_tween: Tween
var _had_immobile_badge: bool = false
var _last_track_axis: String = ""
var _is_lifted: bool = false
var _lift_base_y: float = 0.0
var _lift_time: float = 0.0


func _init() -> void:
	custom_minimum_size = TOKEN_SIZE
	size = TOKEN_SIZE
	pivot_offset = TOKEN_SIZE * 0.5
	mouse_filter = Control.MOUSE_FILTER_STOP


func setup(p_card: CardData, p_grid_pos: Vector2i) -> void:
	card_data = p_card
	grid_pos = p_grid_pos
	if is_inside_tree():
		refresh()


func _ready() -> void:
	_build_nodes()
	refresh()
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)


func _process(delta: float) -> void:
	# 행동 가능 오라 맥동은 제거: 턴 시작/호버 시 pulse_actionable()가 1회만 트윈한다.
	if _is_lifted:
		_lift_time += delta * 5.0
		position.y = _lift_base_y - 10.0 + sin(_lift_time) * 3.0


func _build_nodes() -> void:
	# 1) 행동 가능 표시 (중립 청색 고정 링 = 이동 목적지 초록과 겹치지 않게).
	#    황금 오라는 기병 돌격( temp_atk ) 전용, 액티브 가능은 별도 보라 아이콘으로 분리.
	_aura = Panel.new()
	_aura.set_anchors_preset(Control.PRESET_FULL_RECT)
	_aura.offset_left = -5
	_aura.offset_top = -5
	_aura.offset_right = 5
	_aura.offset_bottom = 5
	_aura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aura.visible = false
	add_child(_aura)

	_active_ready_icon = ActiveReadyIcon.new()
	_active_ready_icon.position = Vector2(TOKEN_SIZE.x - 24, 30)
	add_child(_active_ready_icon)

	# 1-b) 공존 시 뒷면에 카드가 붙어있음을 보여주는 모서리 삐져나옴(Peeking Edge)
	_back_peek = Panel.new()
	_back_peek.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back_peek.offset_left = 7
	_back_peek.offset_top = 6
	_back_peek.offset_right = 7
	_back_peek.offset_bottom = 6
	_back_peek.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var peek_sb := StyleBoxFlat.new()
	peek_sb.bg_color = Color(0.24, 0.18, 0.28)
	peek_sb.border_color = Color(0.92, 0.76, 0.36)
	peek_sb.set_border_width_all(2)
	peek_sb.set_corner_radius_all(14)
	_back_peek.add_theme_stylebox_override("panel", peek_sb)
	_back_peek.visible = false
	add_child(_back_peek)

	# 2) 기물 본체 (유닛=타원, 건물=각진 성채)
	_body = PanelContainer.new()
	_body.set_anchors_preset(Control.PRESET_FULL_RECT)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)

	_inner_portrait = Panel.new()
	_inner_portrait.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_inner_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(_inner_portrait)

	_portrait_tex = TextureRect.new()
	_portrait_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_portrait_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_tex.visible = false
	_inner_portrait.add_child(_portrait_tex)

	_name_shade = ColorRect.new()
	_name_shade.anchor_left = 0.0
	_name_shade.anchor_right = 1.0
	_name_shade.anchor_top = 0.52
	_name_shade.anchor_bottom = 1.0
	_name_shade.color = Color(0.05, 0.04, 0.04, 0.62)
	_name_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_shade.visible = false
	_inner_portrait.add_child(_name_shade)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_theme_constant_override("separation", 1)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inner_portrait.add_child(vbox)

	_name_lbl = Label.new()
	_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_lbl.add_theme_font_size_override("font_size", 11)
	_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88))
	_name_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.04, 0.95))
	_name_lbl.add_theme_constant_override("outline_size", 3)
	_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_name_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.add_theme_font_size_override("font_size", 9)
	_sub_lbl.add_theme_color_override("font_color", Color(0.92, 0.84, 0.66))
	_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_sub_lbl)

	# 3) 상단 중앙 행동력 보석 (16x16 ActionPip: 초록 = 이동, 주황 = 공격)
	_move_dot = ActionPip.new("move")
	_move_dot.position = Vector2(29, 1)
	add_child(_move_dot)

	_atk_dot = ActionPip.new("attack")
	_atk_dot.position = Vector2(47, 1)
	add_child(_atk_dot)

	# 3-b) 좌상단 핵심 자원 배지 3종 전용 컨테이너 (열차 속력 / 마법사 행동력 / 오크 포만감)
	_top_left_row = HBoxContainer.new()
	_top_left_row.position = Vector2(-5, -4)
	_top_left_row.add_theme_constant_override("separation", 2)
	_top_left_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top_left_row)

	# 4) 4모서리 입체 스탯 보석 (좌상단 속력·행동력·포만감, 우상단 방어력·귀환, 좌하단 공격력, 우하단 체력)
	_spd_lbl = _make_badge(Color(0.12, 0.62, 0.56), Color(0.56, 0.98, 0.92), 7)
	_spd_lbl.visible = false
	_top_left_row.add_child(_spd_lbl)

	_action_badge = _make_badge(Color(0.52, 0.20, 0.88), Color(0.88, 0.68, 1.0), 7)
	_action_badge.visible = false
	_top_left_row.add_child(_action_badge)

	_satiety_lbl = _make_badge(Color(0.84, 0.16, 0.20), Color(1.0, 0.68, 0.64), 7)
	_satiety_lbl.visible = false
	_top_left_row.add_child(_satiety_lbl)

	# 우상단 방어 및 생존 상태 컨테이너 (귀환 / 방어력·방어기회)
	_top_right_row = HBoxContainer.new()
	_top_right_row.position = Vector2(TOKEN_SIZE.x - 63, -4)
	_top_right_row.custom_minimum_size = Vector2(68, 29)
	_top_right_row.alignment = BoxContainer.ALIGNMENT_END
	_top_right_row.add_theme_constant_override("separation", 2)
	_top_right_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top_right_row)

	_return_emblem = StatusEmblem.new("return", 0, false, 24.0)
	_return_emblem.visible = false
	_top_right_row.add_child(_return_emblem)

	_def_lbl = _make_badge(Color(0.18, 0.48, 0.86), Color(0.74, 0.90, 1.0), 7)
	_top_right_row.add_child(_def_lbl)

	_atk_lbl = _make_badge(Color(0.86, 0.50, 0.10), Color(1.0, 0.86, 0.48), 14)
	_atk_lbl.position = Vector2(-5, TOKEN_SIZE.y - 26)
	add_child(_atk_lbl)

	_hp_lbl = _make_badge(Color(0.78, 0.16, 0.20), Color(1.0, 0.78, 0.56), 14)
	_hp_lbl.position = Vector2(TOKEN_SIZE.x - 24, TOKEN_SIZE.y - 26)
	add_child(_hp_lbl)

	# 5) 공존 상태 장식 데칼 (80x24 Control self draw)
	_coexist_ribbon = CoexistDecal.new()
	_coexist_ribbon.position = Vector2(6, -12)
	add_child(_coexist_ribbon)

	# 6) 4-③ 공존 파트너 상시 미니 배지 (24x24 PartnerCrest + 이름/스탯)
	_coexist_partner_box = PanelContainer.new()
	_coexist_partner_box.position = Vector2(-12, -28)
	_coexist_partner_box.custom_minimum_size = Vector2(TOKEN_SIZE.x + 24, 24)
	_coexist_partner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.14, 0.11, 0.08, 0.94)
	psb.border_color = Color(0.94, 0.76, 0.30, 0.92)
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(6)
	psb.set_content_margin_all(2)
	_coexist_partner_box.add_theme_stylebox_override("panel", psb)
	_coexist_partner_box.visible = false
	add_child(_coexist_partner_box)

	var phbox := HBoxContainer.new()
	phbox.alignment = BoxContainer.ALIGNMENT_CENTER
	phbox.add_theme_constant_override("separation", 3)
	phbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coexist_partner_box.add_child(phbox)

	_coexist_partner_crest = PartnerCrest.new()
	phbox.add_child(_coexist_partner_crest)

	_coexist_partner_lbl = Label.new()
	_coexist_partner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coexist_partner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_coexist_partner_lbl.add_theme_font_size_override("font_size", 9)
	_coexist_partner_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	_coexist_partner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	phbox.add_child(_coexist_partner_lbl)

	# 7) 열차 노선 방향 화살표 (30x22 철판+리벳+스페큘러 self draw)
	_track_arrow_up = TrackArrow.new("up", Color(1.0, 0.86, 0.36))
	_track_arrow_up.position = Vector2(TOKEN_SIZE.x * 0.5 - 15, -16)
	add_child(_track_arrow_up)

	_track_arrow_down = TrackArrow.new("down", Color(1.0, 0.86, 0.36))
	_track_arrow_down.position = Vector2(TOKEN_SIZE.x * 0.5 - 15, TOKEN_SIZE.y - 6)
	add_child(_track_arrow_down)

	_track_arrow_left = TrackArrow.new("left", Color(0.46, 0.96, 0.92))
	_track_arrow_left.position = Vector2(-17, TOKEN_SIZE.y * 0.5 - 15)
	add_child(_track_arrow_left)

	_track_arrow_right = TrackArrow.new("right", Color(0.46, 0.96, 0.92))
	_track_arrow_right.position = Vector2(TOKEN_SIZE.x - 5, TOKEN_SIZE.y * 0.5 - 15)
	add_child(_track_arrow_right)

	# 8) 동적 상태이상 배지 (하단 테두리 중앙 ATK/HP 사이, 일러스트 중앙 가림 방지)
	_status_row = HBoxContainer.new()
	_status_row.position = Vector2(24, TOKEN_SIZE.y - 24)
	_status_row.custom_minimum_size = Vector2(44, 22)
	_status_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_status_row.add_theme_constant_override("separation", 2)
	_status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_row.visible = false
	add_child(_status_row)

	# 9) 대상 지정 마커: 토큰이 칸 하이라이트를 가려도 역할색 링/단계 배지가 보이게 토큰 위에 직접 그린다.
	_target_marker = TargetRingMarker.new()
	_target_marker.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_target_marker)


func _make_badge(bg: Color, rim: Color, radius: int) -> Label:
	var lbl := Label.new()
	lbl.custom_minimum_size = Vector2(29, 29)
	lbl.size = Vector2(29, 29)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.04, 0.95))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = rim
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	lbl.add_theme_stylebox_override("normal", sb)
	return lbl


func refresh(is_current_players_turn: bool = false, has_active_effect: bool = false, active_player: int = 1, effective_speed: int = -1, current_turn: int = 0) -> void:
	if card_data == null or _body == null:
		return

	var is_building := card_data.category == CardData.Category.BUILDING
	var corner := 8 if is_building else 42

	# 본체 외곽 메탈 프레임
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(corner)
	sb.set_border_width_all(4 if is_building else 3)
	sb.set_content_margin_all(5)
	sb.shadow_color = Color(0, 0, 0, 0.62)
	sb.shadow_size = 7
	sb.shadow_offset = Vector2(0, 5)
	sb.bg_color = Color(0.24, 0.20, 0.16) if is_building else Color(0.20, 0.16, 0.14)
	var is_ally := card_data.owner == viewer_player
	sb.border_color = Color(0.42, 0.76, 1.0) if is_ally else Color(1.0, 0.44, 0.36)
	_body.add_theme_stylebox_override("panel", sb)

	# 내부 초상화 배경
	var inner_sb := StyleBoxFlat.new()
	inner_sb.set_corner_radius_all(maxi(4, corner - 6))
	var theme: Dictionary = card_data.get_race_theme()
	var owner_tint := Color(0.16, 0.30, 0.48) if is_ally else Color(0.44, 0.16, 0.18)
	inner_sb.bg_color = owner_tint.lerp(theme["art_bg"], 0.45)
	inner_sb.border_color = Color(0.86, 0.72, 0.42, 0.65)
	inner_sb.set_border_width_all(1)
	_inner_portrait.add_theme_stylebox_override("panel", inner_sb)

	var tex := CardView._load_tex(card_data.art_path)
	if tex != null:
		_portrait_tex.texture = tex
		_portrait_tex.visible = true
		_name_shade.visible = true
	else:
		_portrait_tex.visible = false
		_name_shade.visible = false

	_name_lbl.text = card_data.name
	var b_lbl := card_data.get_subtype_label()
	_sub_lbl.text = b_lbl if b_lbl != "" else card_data.get_category_label()

	_atk_lbl.visible = card_data.category == CardData.Category.UNIT or card_data.atk > 0
	var eff_atk := card_data.get_effective_atk()
	_atk_lbl.text = str(eff_atk)
	if card_data.temp_atk > 0:
		_atk_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.34))
	else:
		_atk_lbl.add_theme_color_override("font_color", Color.WHITE)

	_hp_lbl.text = str(maxi(0, card_data.hp))
	var hp_col := Color(1.0, 0.50, 0.50) if card_data.hp < card_data.max_hp else (Color(0.42, 1.0, 0.54) if card_data.max_hp > card_data.innate_hp else Color.WHITE)
	_hp_lbl.add_theme_color_override("font_color", hp_col)

	_def_lbl.visible = card_data.defense > 0
	_def_lbl.text = str(card_data.defense)

	if _spd_lbl != null:
		_spd_lbl.visible = card_data.is_train()
		if card_data.is_train():
			var shown_spd: int = effective_speed if effective_speed >= 0 else card_data.speed
			_spd_lbl.text = str(shown_spd)
			var base_spd: int = int(card_data.meta.get("speed", 0))
			_spd_lbl.add_theme_color_override("font_color", Color(0.72, 1.0, 0.94) if shown_spd > base_spd else Color.WHITE)

	_refresh_action_badge()
	_refresh_satiety_badge()

	# 오라 & 행동력 도트
	var can_act_now := is_current_players_turn and card_data.owner == active_player and (card_data.can_act() or has_active_effect)
	var momentum_charged := can_act_now and card_data.temp_atk > 0 and card_data.attack_chances > 0
	# 황금은 기병 돌격 준비 전용. 일반 행동 가능은 중립 청색, 액티브 가능은 보라 아이콘으로 분리.
	var gold_aura := momentum_charged

	var aura_sb := StyleBoxFlat.new()
	aura_sb.bg_color = Color(0, 0, 0, 0)
	aura_sb.set_border_width_all(4)
	aura_sb.set_corner_radius_all(corner + 4)
	if gold_aura:
		aura_sb.border_color = Color(1.0, 0.78, 0.22, 0.98)
		aura_sb.shadow_color = Color(1.0, 0.68, 0.16, 0.72)
	else:
		aura_sb.border_color = Color(0.62, 0.78, 1.0, 0.92)
		aura_sb.shadow_color = Color(0.34, 0.58, 0.94, 0.60)
	aura_sb.shadow_size = 10
	_aura.add_theme_stylebox_override("panel", aura_sb)
	_aura.visible = can_act_now
	if _pulse_tween == null or not _pulse_tween.is_running():
		_aura.modulate.a = 1.0
	if _active_ready_icon != null:
		_active_ready_icon.visible = can_act_now and has_active_effect

	_move_dot.visible = can_act_now and card_data.move_chances > 0
	var can_atk_dot := can_act_now and card_data.attack_chances > 0 and eff_atk > 0
	_atk_dot.visible = can_atk_dot

	# 열차 노선 화살표 갱신
	if card_data.is_train():
		if _last_track_axis != card_data.track_axis:
			set_track_axis(card_data.track_axis)
		else:
			_sync_track_arrows()
	else:
		_sync_track_arrows()

	_refresh_status_badges(current_turn)


func set_track_axis(axis: String) -> void:
	if card_data != null:
		card_data.track_axis = axis
	_last_track_axis = axis
	_sync_track_arrows()


func _sync_track_arrows() -> void:
	if _track_arrow_up == null or card_data == null:
		return
	var is_train := card_data.is_train()
	var is_horiz := is_train and card_data.track_axis == "horizontal"
	var is_vert := is_train and not is_horiz
	_track_arrow_up.visible = is_vert
	_track_arrow_down.visible = is_vert
	_track_arrow_left.visible = is_horiz
	_track_arrow_right.visible = is_horiz


func _refresh_status_badges(current_turn: int) -> void:
	if _status_row == null or card_data == null:
		return
	for ch in _status_row.get_children():
		ch.queue_free()

	# 우상단: 귀환(생존/방어 동적 부여) 배지
	var has_return := bool(card_data.meta.get("return", false)) or bool(card_data.meta.get("enemy_return", false)) or int(card_data.meta.get("return_for_owner", 0)) > 0
	if _return_emblem != null:
		_return_emblem.visible = has_return

	# 하단 테두리: 동적 부여 상태이상만 표시 (천둥 도트 피해, 이동 불가)
	var has_bottom := false
	var thunder_turns: int = int(card_data.meta.get("thunder_dot_turns", 0))
	if thunder_turns > 0:
		_status_row.add_child(StatusEmblem.new("thunder", thunder_turns, false, 20.0))
		has_bottom = true

	var has_immobile := false
	if current_turn > 0 and current_turn <= int(card_data.immobile_until_turn):
		var left_turns: int = int(card_data.immobile_until_turn) - current_turn + 1
		has_immobile = true
		_status_row.add_child(StatusEmblem.new("immobile", left_turns, not _had_immobile_badge, 20.0))
		has_bottom = true
	_had_immobile_badge = has_immobile

	_status_row.visible = has_bottom


func set_target_marker(role: String, step: int = 0, effect: String = "", shape: String = "") -> void:
	if _target_marker == null:
		return
	_target_marker.set_state(role, step, shape if shape != "" else _marker_shape(effect))


static func _marker_shape(effect: String) -> String:
	if effect in ["damage", "destroy", "sacrifice", "damage_heal"]:
		return "damage"
	if effect in ["heal", "buff", "buff_action", "grant", "aura", "switch_track"]:
		return "buff"
	if effect in ["summon", "convert", "spawn_meat"]:
		return "summon"
	return ""


func pulse_actionable() -> void:
	if _aura == null or not _aura.visible:
		return
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_aura.modulate.a = 0.35
	_pulse_tween = create_tween()
	_pulse_tween.tween_property(_aura, "modulate:a", 1.0, 0.42) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func set_coexist_badge(mode: String, is_flipped: bool) -> void:
	if _coexist_ribbon == null or _back_peek == null:
		return
	if mode == "":
		_coexist_ribbon.visible = false
		_back_peek.visible = false
		return
	_back_peek.visible = true
	_coexist_ribbon.set_state(mode, is_flipped)
	_coexist_ribbon.visible = true


func set_selected_lift(active: bool) -> void:
	if _is_lifted == active:
		return
	_is_lifted = active
	if active:
		_lift_base_y = position.y
		_lift_time = 0.0
		z_index = 95
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "scale", Vector2(1.09, 1.09), 0.14)
		tw.tween_property(self, "modulate", Color(1.16, 1.12, 0.96, 1.0), 0.14)
	else:
		z_index = 42
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "position:y", _lift_base_y, 0.14)
		tw.tween_property(self, "scale", Vector2.ONE, 0.14)
		tw.tween_property(self, "modulate", Color.WHITE, 0.14)


func play_flip_out() -> void:
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "scale:x", 0.02, 0.10)
	await tw.finished


func play_flip_in() -> void:
	scale.x = 0.02
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale:x", 1.0, 0.10)
	await tw.finished


func get_center_global() -> Vector2:
	return global_position + size * 0.5


func _on_mouse_entered() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pulse_actionable()
	token_hovered.emit(self, true)


func _on_mouse_exited() -> void:
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	token_hovered.emit(self, false)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		token_drag_started.emit(self)
		accept_event()


## --- 2단계 연출 애니메이션 메서드들 ---

func play_summon_anim() -> void:
	scale = Vector2(1.45, 1.45)
	modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.14)
	await tw.finished


func play_attack_lunge(target_global: Vector2, on_impact_cb: Callable = Callable(), hitstop_sec: float = 0.0, duration_scale: float = 1.0) -> void:
	var rate := maxf(0.25, duration_scale)
	var orig_pos := global_position
	var dir := (target_global - get_center_global()).normalized()
	var pullback := orig_pos - dir * 16.0
	var impact := orig_pos + (target_global - get_center_global()) * 0.72
	var prev_z := z_index
	z_index = 220

	var tw := create_tween()
	tw.tween_property(self, "global_position", pullback, 0.09 * rate).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "global_position", impact, 0.11 * rate).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if on_impact_cb.is_valid():
			on_impact_cb.call()
		attack_impact_reached.emit()
	)
	if hitstop_sec > 0.0:
		tw.tween_interval(hitstop_sec * rate)
	tw.tween_property(self, "global_position", orig_pos, 0.18 * rate).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: z_index = prev_z)
	await attack_impact_reached


func play_hit_shake(knockback_dir: Vector2 = Vector2.ZERO, knockback_px: float = 10.0, duration_scale: float = 1.0) -> void:
	var rate := maxf(0.25, duration_scale)
	var orig_pos := position
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color(1.6, 0.45, 0.45, 1.0), 0.05 * rate)
	if knockback_dir.length_squared() > 0.001:
		var kb := knockback_dir.normalized() * clampf(knockback_px, 6.0, 14.0)
		var perp := Vector2(-kb.y, kb.x).normalized() * 3.5
		tw.parallel().tween_property(self, "position", orig_pos + kb, 0.05 * rate).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "position", orig_pos + kb * 0.35 + perp, 0.04 * rate)
		tw.tween_property(self, "position", orig_pos - kb * 0.18 - perp * 0.6, 0.04 * rate)
		tw.tween_property(self, "position", orig_pos, 0.06 * rate).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		tw.parallel().tween_property(self, "position", orig_pos + Vector2(8, -3), 0.04 * rate)
		tw.tween_property(self, "position", orig_pos + Vector2(-8, 3), 0.05 * rate)
		tw.tween_property(self, "position", orig_pos + Vector2(5, 0), 0.04 * rate)
		tw.tween_property(self, "position", orig_pos, 0.04 * rate)
	tw.parallel().tween_property(self, "modulate", Color.WHITE, 0.10 * rate)
	await tw.finished


func play_destroy_anim() -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector2(0.2, 0.2), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "modulate:a", 0.0, 0.24)
	await tw.finished
	queue_free()


## 4-③ 공존 파트너 상시 미니 배지 갱신 (이모지 대신 24x24 PartnerCrest + 텍스트)
func set_coexist_partner(partner: CardData, mode: String) -> void:
	if _coexist_partner_box == null or _coexist_partner_lbl == null:
		return
	if partner == null or mode.is_empty():
		_coexist_partner_box.visible = false
		return
	if _coexist_partner_crest != null:
		_coexist_partner_crest.set_race(partner.race)
	_coexist_partner_lbl.text = "%s (%d/%d)" % [partner.name, partner.get_effective_atk(), partner.hp]
	_coexist_partner_box.visible = true


## 도살 후 고기가 위에서 묵직하게 떨어지며 출렁이는 모션
func play_drop_bounce() -> void:
	var target_pos := position
	position = target_pos + Vector2(0, -110.0)
	scale = Vector2(1.15, 0.90)
	modulate.a = 1.0
	var tw := create_tween()
	tw.tween_property(self, "position", target_pos, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "scale", Vector2(1.24, 0.76), 0.06)
	tw.tween_property(self, "scale", Vector2(0.92, 1.12), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "position", target_pos + Vector2(3, -5), 0.06)
	tw.tween_property(self, "scale", Vector2.ONE, 0.09)
	tw.parallel().tween_property(self, "position", target_pos, 0.08)
	await tw.finished


## 트리로드 엘프 수용: 나무가 살짝 공중에 떴다가 내려앉는 연출
func play_housing_lift() -> void:
	var orig_y := position.y
	var prev_z := z_index
	z_index = 180
	var tw := create_tween()
	tw.tween_property(self, "position:y", orig_y - 24.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.18)
	tw.tween_property(self, "position:y", orig_y, 0.16).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await tw.finished
	z_index = prev_z


## 하스스톤식 능력치 버프 붉은/황금 번뜩임 펄스
func play_stat_buff_flash(stat: String, flash_col: Color = Color(1.0, 0.24, 0.24)) -> void:
	var badge: Label = _atk_lbl
	match stat:
		"def": badge = _def_lbl
		"speed": badge = _spd_lbl
		"hp", "max_hp", "freshness": badge = _hp_lbl
		"satiety_hp", "satiety_atk": badge = _satiety_lbl
		"atk": badge = _atk_lbl
		_: return
	if badge == null:
		return
	badge.pivot_offset = badge.size * 0.5
	var tw := create_tween()
	tw.tween_property(badge, "scale", Vector2(1.6, 1.6), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(badge, "modulate", flash_col, 0.10)
	tw.tween_interval(0.14)
	tw.tween_property(badge, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(badge, "modulate", Color.WHITE, 0.16)


## --- 대상 마커 / 액티브 가능 아이콘 (자체 draw, 이모지 없음) ---

class ActiveReadyIcon extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(20, 20)
		size = Vector2(20, 20)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false


	func _draw() -> void:
		var c := Vector2(10, 10)
		var violet := Color(0.88, 0.64, 1.0, 0.98)
		draw_circle(c + Vector2(0, 1), 9.0, Color(0.06, 0.03, 0.10, 0.92))
		var diamond := PackedVector2Array([
			c + Vector2(0, -8), c + Vector2(8, 0), c + Vector2(0, 8), c + Vector2(-8, 0),
		])
		draw_colored_polygon(diamond, Color(0.30, 0.12, 0.46, 0.96))
		draw_polyline(diamond, violet, 1.8, true)
		# 번개: 황금 기병 돌격 화살촉과 형태가 확실히 다르다.
		var bolt := PackedVector2Array([
			c + Vector2(2, -5), c + Vector2(-3, 1), c + Vector2(0, 1),
			c + Vector2(-2, 6), c + Vector2(4, -1), c + Vector2(1, -1),
		])
		draw_colored_polygon(bolt, violet)


class TargetRingMarker extends Control:
	var role: String = ""
	var step: int = 0
	var effect: String = ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false


	func set_state(p_role: String, p_step: int, p_effect: String = "") -> void:
		role = p_role
		step = p_step
		effect = p_effect
		visible = p_role != ""
		queue_redraw()


	func _draw() -> void:
		if role == "" or size.x < 20.0 or size.y < 20.0:
			return
		var c := size * 0.5
		var col := Color(0.32, 0.70, 1.0, 0.98) if role == "ally" else Color(1.0, 0.36, 0.32, 0.98)
		var rx := size.x * 0.42
		var ry := size.y * 0.42
		draw_set_transform(c, 0.0, Vector2(rx / 36.0, ry / 36.0))
		draw_arc(Vector2.ZERO, 36.0, 0.0, TAU, 32, Color(col.r, col.g, col.b, 0.30), 9.0)
		draw_arc(Vector2.ZERO, 36.0, 0.0, TAU, 32, col, 4.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 역할 링 안쪽에 효과 형태를 직접 그린다 (색뿐 아니라 모양도 구분).
		match effect:
			"damage":
				var red := Color(1.0, 0.30, 0.26, 0.98)
				var dark := Color(0.10, 0.02, 0.02, 0.92)
				var r := 21.0
				for seg in [
					[Vector2(-31, 0), Vector2(-12, 0)], [Vector2(12, 0), Vector2(31, 0)],
					[Vector2(0, -32), Vector2(0, -13)], [Vector2(0, 13), Vector2(0, 32)],
				]:
					draw_line(c + seg[0], c + seg[1], dark, 6.0)
					draw_line(c + seg[0], c + seg[1], red, 3.4)
				draw_arc(c, r, 0.0, TAU, 24, dark, 6.0)
				draw_arc(c, r, 0.0, TAU, 24, red, 2.8)
				draw_circle(c + Vector2(0, 1), 4.2, dark)
				draw_circle(c, 3.4, red)
			"buff":
				# 적 조준선과 동일한 두께/지름. 색만 아군 초록으로 통일.
				var green := Color(0.36, 0.96, 0.54, 0.97)
				var dark := Color(0.02, 0.10, 0.04, 0.92)
				var r := 21.0
				for seg in [
					[Vector2(-31, 0), Vector2(-12, 0)], [Vector2(12, 0), Vector2(31, 0)],
					[Vector2(0, -32), Vector2(0, -13)], [Vector2(0, 13), Vector2(0, 32)],
				]:
					draw_line(c + seg[0], c + seg[1], dark, 6.0)
					draw_line(c + seg[0], c + seg[1], green, 3.4)
				draw_arc(c, r, 0.0, TAU, 24, dark, 6.0)
				draw_arc(c, r, 0.0, TAU, 24, green, 2.8)
				draw_circle(c + Vector2(0, 1), 4.2, dark)
				draw_circle(c, 3.4, green)
			"summon":
				var ghost := Color(0.80, 0.70, 1.0, 0.97)
				var dark := Color(0.06, 0.03, 0.12, 0.92)
				draw_arc(c + Vector2(0, -5), 13.0, PI, TAU, 18, dark, 6.0)
				draw_line(c + Vector2(-13, -5), c + Vector2(-13, 12), dark, 6.0)
				draw_line(c + Vector2(13, -5), c + Vector2(13, 12), dark, 6.0)
				draw_arc(c + Vector2(0, -5), 13.0, PI, TAU, 18, ghost, 3.2)
				draw_line(c + Vector2(-13, -5), c + Vector2(-13, 12), ghost, 3.2)
				draw_line(c + Vector2(13, -5), c + Vector2(13, 12), ghost, 3.2)
				for i in 3:
					draw_arc(Vector2(c.x - 6.5 + float(i) * 6.5, c.y + 12), 6.5, 0.0, PI, 8, ghost, 2.6)
				draw_circle(c + Vector2(-4.5, -6), 2.2, Color(0.08, 0.04, 0.14, 0.96))
				draw_circle(c + Vector2(4.5, -6), 2.2, Color(0.08, 0.04, 0.14, 0.96))
			_:
				pass

		if step > 0:
			var bp := c + Vector2(size.x * 0.34, -size.y * 0.34)
			draw_circle(bp + Vector2(0, 1), 9.0, Color(0.02, 0.02, 0.03, 0.94))
			draw_circle(bp, 8.4, col)
			draw_arc(bp, 8.4, 0.0, TAU, 16, Color(1.0, 1.0, 1.0, 0.88), 1.2)
			var font := ThemeDB.fallback_font
			if font != null:
				var s := str(step)
				var tw := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
				draw_string(font, bp + Vector2(-tw * 0.5, 4.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.04, 0.04, 0.05, 1.0))


# ============================================================
# 셀프 드로잉 미니 엠블럼/화살표/크레스트/데칼/행동 보석 클래스
# ============================================================

class StatusEmblem extends Control:
	var kind: String = "thunder"
	var turns: int = 0
	var badge_size: float = 38.0
	var _t: float = 0.0
	var _pop: bool = false

	func _init(p_kind: String, p_turns: int, p_pop: bool = false, p_size: float = 38.0) -> void:
		kind = p_kind
		turns = p_turns
		_pop = p_pop
		badge_size = maxf(16.0, p_size)
		custom_minimum_size = Vector2(badge_size, badge_size)
		size = Vector2(badge_size, badge_size)
		pivot_offset = Vector2(badge_size * 0.5, badge_size * 0.5)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		if _pop and kind == "immobile":
			scale = Vector2(1.35, 1.35)
			var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(self, "scale", Vector2.ONE, 0.22)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var scale_f := badge_size / 38.0
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(scale_f, scale_f))
		var c := Vector2(19, 19)
		if kind == "thunder":
			# 4레이어 번개 배지: 그림자 -> 보라 글로우 -> 금빛 지그재그 본체 -> 흰 코어 + 스파크 3개 + 깜빡임
			var flick := 0.82 + 0.18 * sin(_t * 14.0)
			draw_circle(c + Vector2(1.5, 2.5), 16.0, Color(0.05, 0.03, 0.08, 0.65))
			draw_circle(c, 16.5, Color(0.56, 0.24, 0.96, 0.42 * flick))
			draw_arc(c, 15.5, 0.0, TAU, 24, Color(0.84, 0.56, 1.0, 0.85 * flick), 2.0)
			var bolt := PackedVector2Array([
				c + Vector2(3, -13), c + Vector2(-6, -1), c + Vector2(1, -1),
				c + Vector2(-4, 12), c + Vector2(8, -2), c + Vector2(1, -2),
			])
			draw_colored_polygon(bolt, Color(1.0, 0.86, 0.24, flick))
			draw_polyline(bolt, Color(0.24, 0.12, 0.02, 0.9), 1.6, true)
			var core := PackedVector2Array([
				c + Vector2(2, -10), c + Vector2(-3.5, -1.5), c + Vector2(1.5, -1.5), c + Vector2(-2, 8)
			])
			draw_polyline(core, Color(1.0, 1.0, 0.94, 0.98 * flick), 2.0, true)
			for i: int in 3:
				var ang := _t * 3.2 + float(i) * (TAU / 3.0)
				var sp := c + Vector2(cos(ang), sin(ang)) * 13.5
				draw_circle(sp, 1.9, Color(1.0, 0.96, 0.62, 0.9 * flick))
		elif kind == "immobile":
			# 자물쇠 배지: 그림자 -> 청록 글로우 -> 고리(arc 2겹) + 몸통(3겹) + 열쇠구멍 + 체인 2개
			draw_circle(c + Vector2(1.5, 2.5), 16.0, Color(0.03, 0.08, 0.12, 0.68))
			draw_circle(c, 16.5, Color(0.18, 0.78, 0.96, 0.34))
			# 체인 2개 (좌우)
			for side: float in [-1.0, 1.0]:
				var ch_p := c + Vector2(side * 12.5, 4.0)
				draw_arc(ch_p, 4.0, 0.0, TAU, 10, Color(0.32, 0.46, 0.56, 0.92), 2.0)
				draw_arc(ch_p + Vector2(side * 3.5, 3.0), 3.0, 0.0, TAU, 10, Color(0.68, 0.92, 1.0, 0.85), 1.4)
			# 고리 (2겹 arc)
			var shackle_c := c + Vector2(0, -4.5)
			draw_arc(shackle_c, 7.5, PI, TAU, 14, Color(0.10, 0.24, 0.32, 0.95), 4.6)
			draw_arc(shackle_c, 7.5, PI, TAU, 14, Color(0.68, 0.94, 1.0, 0.98), 2.4)
			# 몸통 (3겹 rounded rect)
			var body_r := Rect2(c + Vector2(-10.0, -3.0), Vector2(20.0, 15.0))
			draw_rect(body_r.grow(1.5), Color(0.06, 0.16, 0.22, 0.96), true)
			draw_rect(body_r, Color(0.18, 0.60, 0.76, 0.98), true)
			draw_rect(Rect2(body_r.position + Vector2(2, 2), Vector2(body_r.size.x - 4, 4)), Color(0.76, 0.98, 1.0, 0.65), true)
			draw_rect(body_r, Color(0.56, 0.94, 1.0, 0.95), false, 1.4)
			# 열쇠구멍
			draw_circle(c + Vector2(0, 3.0), 2.4, Color(0.05, 0.12, 0.18, 1.0))
			draw_line(c + Vector2(0, 4.5), c + Vector2(0, 8.5), Color(0.05, 0.12, 0.18, 1.0), 2.2)
		else:
			# 귀환 배지: 1) 검정 그림자 2) 초록 글로우 원 3) 회전 잎사귀/고리 3겹 4) 나선 화살표 5) 반짝임 2개
			draw_circle(c + Vector2(1.5, 2.5), 16.0, Color(0.02, 0.04, 0.03, 0.72))
			draw_circle(c, 16.5, Color(0.22, 0.92, 0.50, 0.34))
			draw_arc(c, 14.5, 0.0, TAU, 22, Color(0.14, 0.44, 0.24, 0.92), 3.6)
			draw_arc(c, 13.5, _t * 1.6, _t * 1.6 + TAU * 0.75, 18, Color(0.42, 0.96, 0.62, 0.92), 2.2)
			draw_arc(c, 10.5, -_t * 2.1, -_t * 2.1 + TAU * 0.65, 16, Color(0.78, 1.0, 0.86, 0.85), 1.6)
			# 가운데 나선 귀환 화살표
			var spiral := PackedVector2Array()
			for i: int in 14:
				var u := float(i) / 13.0
				var ang := -PI * 0.6 + u * TAU * 0.82
				var rad := lerpf(3.0, 8.0, u)
				spiral.append(c + Vector2(cos(ang), sin(ang)) * rad)
			draw_polyline(spiral, Color(0.88, 1.0, 0.92, 0.98), 2.2, true)
			var tip: Vector2 = spiral[spiral.size() - 1]
			var arr := PackedVector2Array([tip + Vector2(3, -3), tip + Vector2(-4, -2), tip + Vector2(1, 4)])
			draw_colored_polygon(arr, Color(0.92, 1.0, 0.94, 1.0))
			for k: int in 2:
				var sa := _t * 2.5 + float(k) * PI
				var sp := c + Vector2(cos(sa), sin(sa)) * 14.5
				draw_circle(sp, 2.0, Color(0.94, 1.0, 0.88, 0.95))

		# 오른쪽 아래 원형 턴 카운터 (font 12)
		if turns > 0:
			var badge_c := Vector2(30, 30)
			draw_circle(badge_c + Vector2(1, 1), 8.5, Color(0.03, 0.03, 0.04, 0.85))
			draw_circle(badge_c, 8.2, Color(0.10, 0.10, 0.14, 0.98))
			var rim := Color(1.0, 0.86, 0.34) if kind == "thunder" else Color(0.54, 0.94, 1.0)
			draw_arc(badge_c, 8.2, 0.0, TAU, 16, rim, 1.5)
			var font := ThemeDB.fallback_font
			if font != null:
				draw_string(font, badge_c + Vector2(-4.0, 4.5), str(turns), HORIZONTAL_ALIGNMENT_CENTER, -1, 12, Color.WHITE)


class TrackArrow extends Control:
	var dir_name: String = "up"
	var accent: Color = Color(1.0, 0.86, 0.36)
	var _t: float = 0.0

	func _init(p_dir: String, p_accent: Color) -> void:
		dir_name = p_dir
		accent = p_accent
		var sz := Vector2(30, 22) if p_dir in ["up", "down"] else Vector2(22, 30)
		custom_minimum_size = sz
		size = sz
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _process(delta: float) -> void:
		if visible:
			_t += delta * 4.2
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var rot := 0.0
		match dir_name:
			"down": rot = PI
			"left": rot = -PI * 0.5
			"right": rot = PI * 0.5
		var glint := 0.82 + 0.18 * sin(_t)
		var xf := Transform2D(rot, c)
		# 그림자 -> 기초 철판 -> 리벳 2개 -> 화살촉 폴리곤 -> 1px 스페큘러
		var plate := PackedVector2Array([xf * Vector2(-12, 3), xf * Vector2(12, 3), xf * Vector2(10, 9), xf * Vector2(-10, 9)])
		draw_colored_polygon(plate, Color(0.08, 0.08, 0.10, 0.92))
		draw_polyline(plate, Color(0.28, 0.28, 0.34, 0.9), 1.2, true)
		draw_circle(xf * Vector2(-7.5, 6), 1.6, Color(0.76, 0.80, 0.86, 0.95))
		draw_circle(xf * Vector2(7.5, 6), 1.6, Color(0.76, 0.80, 0.86, 0.95))
		var arrow_sh := PackedVector2Array([xf * Vector2(0, -10) + Vector2(1, 2), xf * Vector2(11, 4) + Vector2(1, 2), xf * Vector2(-11, 4) + Vector2(1, 2)])
		draw_colored_polygon(arrow_sh, Color(0.04, 0.04, 0.05, 0.72))
		var arrow := PackedVector2Array([xf * Vector2(0, -10), xf * Vector2(11, 4), xf * Vector2(-11, 4)])
		draw_colored_polygon(arrow, Color(accent.r, accent.g, accent.b, glint))
		draw_polyline(arrow, Color(0.14, 0.10, 0.06, 0.9), 1.3, true)
		draw_line(xf * Vector2(0, -8.5), xf * Vector2(-7.5, 2.5), Color(1.0, 1.0, 0.94, 0.92 * glint), 1.0, true)


class PartnerCrest extends Control:
	var race: String = "treelord_elf"

	func _init() -> void:
		custom_minimum_size = Vector2(24, 24)
		size = Vector2(24, 24)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_race(p_race: String) -> void:
		race = p_race
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(12, 12)
		if race == "rail_dwarf":
			draw_circle(c + Vector2(1, 1.5), 10.0, Color(0.05, 0.04, 0.03, 0.7))
			for i: int in 8:
				var ang := float(i) * TAU / 8.0
				draw_line(c + Vector2(cos(ang), sin(ang)) * 5.0, c + Vector2(cos(ang), sin(ang)) * 10.2, Color(0.92, 0.72, 0.28, 0.98), 3.0)
			draw_circle(c, 7.2, Color(0.86, 0.66, 0.26, 0.98))
			draw_arc(c, 7.2, 0.0, TAU, 16, Color(1.0, 0.94, 0.68, 0.9), 1.2)
			draw_circle(c, 2.8, Color(0.16, 0.12, 0.08, 1.0))
			draw_circle(c + Vector2(-4.5, -2.0), 1.1, Color(1.0, 0.98, 0.85, 0.95))
			draw_circle(c + Vector2(4.5, 2.0), 1.1, Color(1.0, 0.98, 0.85, 0.95))
		else:
			draw_circle(c + Vector2(1, 1.5), 9.5, Color(0.04, 0.10, 0.05, 0.7))
			draw_circle(c, 9.5, Color(0.24, 0.88, 0.48, 0.28))
			for s: float in [-1.0, 1.0]:
				var lf := PackedVector2Array([c + Vector2(0, 5), c + Vector2(s * 8, -2), c + Vector2(s * 4, -7), c + Vector2(0, -1)])
				draw_colored_polygon(lf, Color(0.32, 0.84, 0.42, 0.96))
			var top_lf := PackedVector2Array([c + Vector2(0, 4), c + Vector2(-4, -5), c + Vector2(0, -10), c + Vector2(4, -5)])
			draw_colored_polygon(top_lf, Color(0.56, 0.98, 0.62, 0.98))
			draw_line(c + Vector2(0, 8), c + Vector2(0, -7), Color(0.88, 1.0, 0.84, 0.95), 1.4)


class CoexistDecal extends Control:
	var mode: String = ""
	var is_flipped: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(80, 24)
		size = Vector2(80, 24)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func set_state(p_mode: String, p_flipped: bool) -> void:
		mode = p_mode
		is_flipped = p_flipped
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, Vector2(80, 24))
		draw_rect(Rect2(Vector2(1.5, 2.0), r.size), Color(0.03, 0.04, 0.03, 0.65), true)
		var bg := Color(0.12, 0.22, 0.18, 0.95) if is_flipped else Color(0.16, 0.42, 0.24, 0.96)
		var rim := Color(0.52, 0.60, 0.66, 0.95) if is_flipped else Color(0.98, 0.86, 0.42, 0.98)
		draw_rect(r, bg, true)
		draw_rect(r, rim, false, 1.8)
		draw_line(Vector2(2, 2), Vector2(78, 2), Color(1.0, 1.0, 1.0, 0.25), 1.0)
		# 좌측 나무/기차 공존 미니 아이콘
		var ic := Vector2(14, 12)
		if mode == "train" or mode == "ride":
			draw_rect(Rect2(ic + Vector2(-7, -5), Vector2(14, 9)), Color(0.86, 0.68, 0.28, 0.98), true)
			draw_circle(ic + Vector2(-4, 5), 2.3, Color(0.68, 0.88, 0.96))
			draw_circle(ic + Vector2(4, 5), 2.3, Color(0.68, 0.88, 0.96))
		else:
			var crown := PackedVector2Array([ic + Vector2(0, -8), ic + Vector2(7, 2), ic + Vector2(-7, 2)])
			draw_colored_polygon(crown, Color(0.36, 0.94, 0.54, 0.98))
			draw_rect(Rect2(ic + Vector2(-2, 2), Vector2(4, 5)), Color(0.52, 0.34, 0.20), true)
		# 우측 앞/뒤 패널 (앞=밝은 테두리+화살, 뒤=어두운 카드 뒷면 무늬)
		var card_r := Rect2(Vector2(56, 4), Vector2(18, 16))
		if is_flipped:
			draw_rect(card_r, Color(0.18, 0.14, 0.24, 0.98), true)
			draw_rect(card_r, Color(0.62, 0.56, 0.72, 0.9), false, 1.2)
			draw_line(card_r.position + Vector2(3, 3), card_r.end - Vector2(3, 3), Color(0.54, 0.46, 0.68), 1.2)
			draw_line(Vector2(card_r.end.x - 3, card_r.position.y + 3), Vector2(card_r.position.x + 3, card_r.end.y - 3), Color(0.54, 0.46, 0.68), 1.2)
		else:
			draw_rect(card_r, Color(0.24, 0.52, 0.34, 0.98), true)
			draw_rect(card_r, Color(1.0, 0.92, 0.48, 0.98), false, 1.5)
			var up_arr := PackedVector2Array([Vector2(65, 6), Vector2(70, 12), Vector2(60, 12)])
			draw_colored_polygon(up_arr, Color(1.0, 0.96, 0.68))
		var font := ThemeDB.fallback_font
		if font != null:
			draw_string(font, Vector2(28, 16), "뒤" if is_flipped else "앞", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)


class ActionPip extends Control:
	var kind: String = "move"
	var _t: float = 0.0
	var _tutorial_ring: bool = false

	func _init(p_kind: String) -> void:
		kind = p_kind
		custom_minimum_size = Vector2(16, 16)
		size = Vector2(16, 16)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func set_tutorial_ring(enabled: bool) -> void:
		_tutorial_ring = enabled
		queue_redraw()

	func _process(delta: float) -> void:
		if visible:
			_t += delta * 4.5
			modulate.a = clampf(0.95 + 0.25 * sin(_t), 0.8, 1.0)
			queue_redraw()

	func _draw() -> void:
		var c := Vector2(8, 8)
		var pulse := 0.8 + 0.4 * (0.5 + 0.5 * sin(_t))
		var base := Color(0.24, 0.92, 0.48) if kind == "move" else Color(1.0, 0.46, 0.22)
		var dark := Color(0.08, 0.34, 0.16) if kind == "move" else Color(0.42, 0.14, 0.06)
		var light := Color(0.76, 1.0, 0.84) if kind == "move" else Color(1.0, 0.84, 0.60)
		draw_circle(c + Vector2(0.8, 1.2), 6.8, Color(0.03, 0.03, 0.04, 0.72))
		draw_circle(c, 7.2, Color(base.r, base.g, base.b, 0.30 * minf(1.2, pulse)))
		var gem := PackedVector2Array([c + Vector2(0, -6.5), c + Vector2(6.5, 0), c + Vector2(0, 6.5), c + Vector2(-6.5, 0)])
		draw_colored_polygon(gem, dark)
		var inner := PackedVector2Array([c + Vector2(0, -5.0), c + Vector2(5.0, 0), c + Vector2(0, 5.0), c + Vector2(-5.0, 0)])
		draw_colored_polygon(inner, base)
		var facet := PackedVector2Array([c + Vector2(0, -5.0), c + Vector2(5.0, 0), c])
		draw_colored_polygon(facet, light)
		draw_circle(c + Vector2(-1.6, -2.0), 1.4, Color(1.0, 1.0, 1.0, 0.95))
		if _tutorial_ring:
			var ring_r := 9.5 + 1.5 * sin(_t * 1.4)
			var ring_col := Color(base.r, base.g, base.b, 0.95)
			draw_arc(c, ring_r, 0.0, TAU, 24, ring_col, 2.2)
			draw_arc(c, ring_r + 2.5, 0.0, TAU, 24, Color(light.r, light.g, light.b, 0.55), 1.2)


func set_tutorial_pip_highlight(pips: Array) -> void:
	if _move_dot != null:
		_move_dot.set_tutorial_ring(pips.has("move"))
	if _atk_dot != null:
		_atk_dot.set_tutorial_ring(pips.has("attack"))


func _refresh_action_badge() -> void:
	if _action_badge == null or card_data == null:
		return
	var is_mage := card_data.category == CardData.Category.UNIT and card_data.behavior == "mage"
	_action_badge.visible = is_mage
	if is_mage:
		var full := card_data.move_chances >= 1 and card_data.attack_chances >= 1
		_action_badge.text = "1" if full else "0"
		_action_badge.add_theme_color_override("font_color", Color.WHITE if full else Color(0.76, 0.68, 0.88))


func _refresh_satiety_badge() -> void:
	if _satiety_lbl == null or card_data == null:
		return
	var sat_total: int = card_data.satiety_atk + card_data.satiety_hp
	_satiety_lbl.visible = sat_total > 0
	if sat_total > 0:
		_satiety_lbl.text = str(sat_total)
		_satiety_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.82))
