class_name BoardToken
extends Control

## 3단계: 유형별 실루엣 분리 보드 기물 토큰
## 유닛 = 하스스톤식 타원 초상화 / 건물 = 각진 성채·방패형
## 맥동하는 행동 가능 오라, 기병 돌격 준비(황금 오라), 이동/공격 기회 도트, 호버 프리뷰 시그널 지원.

signal token_drag_started(token: BoardToken)
signal token_hovered(token: BoardToken, is_hovering: bool)

const TOKEN_SIZE := Vector2(92, 100)

var card_data: CardData
var grid_pos: Vector2i = Vector2i(-1, -1)

var _aura: Panel
var _back_peek: Panel
var _body: PanelContainer
var _inner_portrait: Panel
var _portrait_tex: TextureRect
var _name_shade: ColorRect
var _name_lbl: Label
var _sub_lbl: Label
var _coexist_ribbon: Label
var _coexist_partner_lbl: Label
var _atk_lbl: Label
var _hp_lbl: Label
var _def_lbl: Label
var _spd_lbl: Label
var _move_dot: Panel
var _atk_dot: Panel
var _track_arrow_up: Label
var _track_arrow_down: Label
var _track_arrow_left: Label
var _track_arrow_right: Label
var _status_row: HBoxContainer
var _pulse_time: float = 0.0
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
	if _aura != null and _aura.visible:
		_pulse_time += delta * 4.5
		_aura.modulate.a = 0.65 + 0.35 * sin(_pulse_time)
	if _is_lifted:
		_lift_time += delta * 5.0
		position.y = _lift_base_y - 10.0 + sin(_lift_time) * 3.0


func _build_nodes() -> void:
	# 1) 행동 가능 발광 오라 (초록 = 행동 가능, 황금 = 기병 공격 준비)
	_aura = Panel.new()
	_aura.set_anchors_preset(Control.PRESET_FULL_RECT)
	_aura.offset_left = -5
	_aura.offset_top = -5
	_aura.offset_right = 5
	_aura.offset_bottom = 5
	_aura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aura.visible = false
	add_child(_aura)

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

	# 3) 상단 중앙 행동력 도트 (초록 = 이동기회, 주황 = 공격기회 — 4모서리 스탯 보석과 균형 배치)
	_move_dot = _make_action_dot(Color(0.28, 0.96, 0.48))
	_move_dot.position = Vector2(35, 3)
	add_child(_move_dot)

	_atk_dot = _make_action_dot(Color(1.0, 0.44, 0.24))
	_atk_dot.position = Vector2(48, 3)
	add_child(_atk_dot)

	# 4) 4모서리 입체 스탯 보석 (좌상단 속력, 우상단 방어력, 좌하단 공격력, 우하단 체력)
	_spd_lbl = _make_badge(Color(0.12, 0.62, 0.56), Color(0.56, 0.98, 0.92), 7)
	_spd_lbl.position = Vector2(-5, -4)
	_spd_lbl.visible = false
	add_child(_spd_lbl)

	_atk_lbl = _make_badge(Color(0.86, 0.50, 0.10), Color(1.0, 0.86, 0.48), 14)
	_atk_lbl.position = Vector2(-5, TOKEN_SIZE.y - 26)
	add_child(_atk_lbl)

	_hp_lbl = _make_badge(Color(0.78, 0.16, 0.20), Color(1.0, 0.78, 0.56), 14)
	_hp_lbl.position = Vector2(TOKEN_SIZE.x - 24, TOKEN_SIZE.y - 26)
	add_child(_hp_lbl)

	_def_lbl = _make_badge(Color(0.18, 0.48, 0.86), Color(0.74, 0.90, 1.0), 7)
	_def_lbl.position = Vector2(TOKEN_SIZE.x - 24, -4)
	add_child(_def_lbl)

	# 5) 공존 상태 리본 (탑승 · 앞/뒤, 수용 · 앞/뒤)
	_coexist_ribbon = Label.new()
	_coexist_ribbon.position = Vector2(10, -10)
	_coexist_ribbon.custom_minimum_size = Vector2(72, 18)
	_coexist_ribbon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coexist_ribbon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_coexist_ribbon.add_theme_font_size_override("font_size", 10)
	_coexist_ribbon.add_theme_color_override("font_color", Color.WHITE)
	_coexist_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coexist_ribbon.visible = false
	add_child(_coexist_ribbon)

	# 6) 4-③ 공존 파트너 상시 미니 배지 (뒷면 카드 이름 + 스탯)
	_coexist_partner_lbl = Label.new()
	_coexist_partner_lbl.position = Vector2(-10, -24)
	_coexist_partner_lbl.custom_minimum_size = Vector2(TOKEN_SIZE.x + 20, 16)
	_coexist_partner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coexist_partner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_coexist_partner_lbl.add_theme_font_size_override("font_size", 9)
	_coexist_partner_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	_coexist_partner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.14, 0.11, 0.08, 0.94)
	psb.border_color = Color(0.94, 0.76, 0.30, 0.92)
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(5)
	psb.set_content_margin_all(2)
	_coexist_partner_lbl.add_theme_stylebox_override("normal", psb)
	_coexist_partner_lbl.visible = false
	add_child(_coexist_partner_lbl)

	# 7) 열차 노선 방향 화살표 (세로 = 상하 ▲▼, 가로 = 좌우 ◀▶)
	_track_arrow_up = _make_track_arrow("▲", Color(1.0, 0.86, 0.36))
	_track_arrow_up.position = Vector2(TOKEN_SIZE.x * 0.5 - 11, -14)
	add_child(_track_arrow_up)

	_track_arrow_down = _make_track_arrow("▼", Color(1.0, 0.86, 0.36))
	_track_arrow_down.position = Vector2(TOKEN_SIZE.x * 0.5 - 11, TOKEN_SIZE.y - 4)
	add_child(_track_arrow_down)

	_track_arrow_left = _make_track_arrow("◀", Color(0.46, 0.96, 0.92))
	_track_arrow_left.position = Vector2(-15, TOKEN_SIZE.y * 0.5 - 10)
	add_child(_track_arrow_left)

	_track_arrow_right = _make_track_arrow("▶", Color(0.46, 0.96, 0.92))
	_track_arrow_right.position = Vector2(TOKEN_SIZE.x - 7, TOKEN_SIZE.y * 0.5 - 10)
	add_child(_track_arrow_right)

	# 8) 상태 이상 / 특수 상태 상시 미니 배지 (천둥 DoT, 이동 불가, 귀환)
	_status_row = HBoxContainer.new()
	_status_row.position = Vector2(2, 16)
	_status_row.custom_minimum_size = Vector2(TOKEN_SIZE.x - 4, 18)
	_status_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_status_row.add_theme_constant_override("separation", 2)
	_status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_row.visible = false
	add_child(_status_row)


func _make_track_arrow(glyph: String, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = glyph
	lbl.custom_minimum_size = Vector2(22, 18)
	lbl.size = Vector2(22, 18)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.04, 0.98))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.visible = false
	return lbl


func _make_action_dot(col: Color) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(10, 10)
	p.size = Vector2(10, 10)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = Color(0.08, 0.06, 0.06)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	p.add_theme_stylebox_override("panel", sb)
	p.visible = false
	return p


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
	sb.border_color = Color(0.42, 0.76, 1.0) if card_data.owner == 1 else Color(1.0, 0.44, 0.36)
	_body.add_theme_stylebox_override("panel", sb)

	# 내부 초상화 배경
	var inner_sb := StyleBoxFlat.new()
	inner_sb.set_corner_radius_all(maxi(4, corner - 6))
	var theme: Dictionary = card_data.get_race_theme()
	var owner_tint := Color(0.16, 0.30, 0.48) if card_data.owner == 1 else Color(0.44, 0.16, 0.18)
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

	# 오라 & 행동력 도트
	var can_act_now := is_current_players_turn and card_data.owner == active_player and (card_data.can_act() or has_active_effect)
	var momentum_charged := can_act_now and card_data.temp_atk > 0 and card_data.attack_chances > 0
	var gold_aura := momentum_charged or (has_active_effect and not card_data.can_act())

	var aura_sb := StyleBoxFlat.new()
	aura_sb.bg_color = Color(0, 0, 0, 0)
	aura_sb.set_border_width_all(4)
	aura_sb.set_corner_radius_all(corner + 4)
	if gold_aura:
		aura_sb.border_color = Color(1.0, 0.78, 0.22, 0.98)
		aura_sb.shadow_color = Color(1.0, 0.68, 0.16, 0.72)
	else:
		aura_sb.border_color = Color(0.28, 0.98, 0.48, 0.95)
		aura_sb.shadow_color = Color(0.22, 0.95, 0.45, 0.68)
	aura_sb.shadow_size = 10
	_aura.add_theme_stylebox_override("panel", aura_sb)
	_aura.visible = can_act_now

	_move_dot.visible = can_act_now and card_data.move_chances > 0
	var can_atk_dot := can_act_now and card_data.attack_chances > 0 and eff_atk > 0
	_atk_dot.visible = can_atk_dot

	# 열차 노선 화살표 갱신
	var is_train := card_data.is_train()
	var is_horiz := is_train and card_data.track_axis == "horizontal"
	var is_vert := is_train and not is_horiz
	if _track_arrow_up != null:
		_track_arrow_up.visible = is_vert
		_track_arrow_down.visible = is_vert
		_track_arrow_left.visible = is_horiz
		_track_arrow_right.visible = is_horiz

	_refresh_status_badges(current_turn)


func _refresh_status_badges(current_turn: int) -> void:
	if _status_row == null or card_data == null:
		return
	for ch in _status_row.get_children():
		ch.queue_free()

	var badges: Array[Dictionary] = []
	var thunder_turns: int = int(card_data.meta.get("thunder_dot_turns", 0))
	if thunder_turns > 0:
		badges.append({
			"text": "⚡%d" % thunder_turns,
			"bg": Color(0.28, 0.16, 0.48, 0.94),
			"border": Color(1.0, 0.86, 0.30, 0.98),
			"fg": Color(1.0, 0.94, 0.54),
		})

	if current_turn > 0 and current_turn <= int(card_data.immobile_until_turn):
		var left_turns: int = int(card_data.immobile_until_turn) - current_turn + 1
		badges.append({
			"text": "🔒%d" % left_turns,
			"bg": Color(0.10, 0.30, 0.44, 0.94),
			"border": Color(0.52, 0.92, 1.0, 0.98),
			"fg": Color(0.84, 0.98, 1.0),
		})

	if bool(card_data.meta.get("return", false)) or bool(card_data.meta.get("enemy_return", false)):
		badges.append({
			"text": "↩",
			"bg": Color(0.12, 0.36, 0.22, 0.94),
			"border": Color(0.46, 0.98, 0.62, 0.96),
			"fg": Color(0.82, 1.0, 0.88),
		})

	_status_row.visible = not badges.is_empty()
	for b in badges:
		var pill := Label.new()
		pill.text = str(b["text"])
		pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pill.add_theme_font_size_override("font_size", 10)
		pill.add_theme_color_override("font_color", b["fg"])
		pill.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.04, 0.95))
		pill.add_theme_constant_override("outline_size", 2)
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var psb := StyleBoxFlat.new()
		psb.bg_color = b["bg"]
		psb.border_color = b["border"]
		psb.set_border_width_all(1)
		psb.set_corner_radius_all(6)
		psb.content_margin_left = 4
		psb.content_margin_right = 4
		psb.content_margin_top = 1
		psb.content_margin_bottom = 1
		pill.add_theme_stylebox_override("normal", psb)
		_status_row.add_child(pill)


func set_coexist_badge(mode: String, is_flipped: bool) -> void:
	if _coexist_ribbon == null or _back_peek == null:
		return
	if mode == "":
		_coexist_ribbon.visible = false
		_back_peek.visible = false
		return
	_back_peek.visible = true
	_coexist_ribbon.visible = true
	var side_txt := "뒤" if is_flipped else "앞"
	_coexist_ribbon.text = "수용 · %s" % side_txt
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.58, 0.28, 0.96)
	sb.border_color = Color(0.66, 1.0, 0.72)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	_coexist_ribbon.add_theme_stylebox_override("normal", sb)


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


func play_attack_lunge(target_global: Vector2, on_impact_cb: Callable = Callable(), hitstop_sec: float = 0.0) -> void:
	var orig_pos := global_position
	var dir := (target_global - get_center_global()).normalized()
	var pullback := orig_pos - dir * 16.0
	var impact := orig_pos + (target_global - get_center_global()) * 0.72
	var prev_z := z_index
	z_index = 220

	var tw := create_tween()
	tw.tween_property(self, "global_position", pullback, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "global_position", impact, 0.11).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	if on_impact_cb.is_valid():
		tw.tween_callback(on_impact_cb)
	if hitstop_sec > 0.0:
		tw.tween_interval(hitstop_sec)
	tw.tween_property(self, "global_position", orig_pos, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished
	z_index = prev_z


func play_hit_shake(knockback_dir: Vector2 = Vector2.ZERO, knockback_px: float = 10.0) -> void:
	var orig_pos := position
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color(1.6, 0.45, 0.45, 1.0), 0.05)
	if knockback_dir.length_squared() > 0.001:
		var kb := knockback_dir.normalized() * clampf(knockback_px, 6.0, 14.0)
		var perp := Vector2(-kb.y, kb.x).normalized() * 3.5
		tw.parallel().tween_property(self, "position", orig_pos + kb, 0.05).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "position", orig_pos + kb * 0.35 + perp, 0.04)
		tw.tween_property(self, "position", orig_pos - kb * 0.18 - perp * 0.6, 0.04)
		tw.tween_property(self, "position", orig_pos, 0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		tw.parallel().tween_property(self, "position", orig_pos + Vector2(8, -3), 0.04)
		tw.tween_property(self, "position", orig_pos + Vector2(-8, 3), 0.05)
		tw.tween_property(self, "position", orig_pos + Vector2(5, 0), 0.04)
		tw.tween_property(self, "position", orig_pos, 0.04)
	tw.parallel().tween_property(self, "modulate", Color.WHITE, 0.10)
	await tw.finished


func play_destroy_anim() -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector2(0.2, 0.2), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "modulate:a", 0.0, 0.24)
	await tw.finished
	queue_free()


## 4-③ 공존 파트너 상시 미니 배지 갱신
func set_coexist_partner(partner: CardData, mode: String) -> void:
	if _coexist_partner_lbl == null:
		return
	if partner == null or mode.is_empty():
		_coexist_partner_lbl.visible = false
		return
	var icon := "⚙" if partner.race == "rail_dwarf" else "🌿"
	_coexist_partner_lbl.text = "%s %s (%d/%d)" % [icon, partner.name, partner.get_effective_atk(), partner.hp]
	_coexist_partner_lbl.visible = true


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
		"hp", "max_hp": badge = _hp_lbl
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
