class_name TutorialSelectModal
extends ColorRect

## 입문자용 튜토리얼 카테고리(0~3) & 세부 항목 선택 모달 (메인 로비에서 열람)
## - 선행 튜토리얼은 추천 안내만 표시하고 진입을 막지 않는다.

signal stage_selected(stage_idx: int)
signal practice_requested

var _selected_category: int = 0
var _cat_buttons: Array[Button] = []
var _cat_desc_lbl: Label
var _stage_list_vbox: VBoxContainer
var _progress_lbl: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	color = Color(0.03, 0.02, 0.02, 0.78)
	z_index = 540
	visible = false
	_build_ui()


func _ts() -> GDScript:
	return load("res://scripts/core/TutorialStages.gd") as GDScript


func _ps() -> GDScript:
	return load("res://scripts/core/ProfileStore.gd") as GDScript


func open_modal(category_id: int = -1) -> void:
	if category_id >= 0:
		_selected_category = category_id
	_refresh_list()
	visible = true


func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(740, 560)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.10, 0.08, 0.97)
	sb.border_color = Color(0.42, 0.78, 0.62, 0.95)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "튜토리얼 & 전략 가이드"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.62, 0.96, 0.78))
	vbox.add_child(title)

	_progress_lbl = Label.new()
	_progress_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_lbl.add_theme_font_size_override("font_size", 13)
	_progress_lbl.add_theme_color_override("font_color", Color(0.84, 0.80, 0.72))
	vbox.add_child(_progress_lbl)

	# 4개 카테고리 탭
	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 8)
	vbox.add_child(cat_row)

	var ts := _ts()
	var cats: Array[Dictionary] = ts.get_categories()
	_cat_buttons.clear()
	for cat in cats:
		var cid: int = int(cat["id"])
		var btn := Button.new()
		btn.text = str(cat["title"])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 36)
		btn.add_theme_font_size_override("font_size", 13)
		btn.pressed.connect(func() -> void:
			_selected_category = cid
			_refresh_list()
		)
		cat_row.add_child(btn)
		_cat_buttons.append(btn)

	_cat_desc_lbl = Label.new()
	_cat_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cat_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cat_desc_lbl.add_theme_font_size_override("font_size", 12)
	_cat_desc_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.78))
	vbox.add_child(_cat_desc_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_stage_list_vbox = VBoxContainer.new()
	_stage_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_list_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(_stage_list_vbox)

	var close_btn := Button.new()
	close_btn.text = "닫기"
	close_btn.custom_minimum_size = Vector2(0, 38)
	close_btn.add_theme_font_size_override("font_size", 14)
	close_btn.pressed.connect(func() -> void: visible = false)
	vbox.add_child(close_btn)


func _refresh_list() -> void:
	for ch in _stage_list_vbox.get_children():
		ch.queue_free()

	var ts := _ts()
	var ps := _ps()
	ps.ensure_loaded()

	var cats: Array[Dictionary] = ts.get_categories()
	for i in range(_cat_buttons.size()):
		var is_sel := (i == _selected_category)
		_cat_buttons[i].modulate = Color(0.72, 1.18, 0.86) if is_sel else Color(0.82, 0.82, 0.84)
		if is_sel and i < cats.size():
			_cat_desc_lbl.text = "%s  (선행 항목 없이도 원하는 튜토리얼을 바로 시작할 수 있습니다)" % str(cats[i].get("desc", ""))

	var total_count: int = ts.get_stage_count()
	var total_cleared := 0
	for i in range(total_count):
		if ps.is_tutorial_completed(str(ts.get_stage(i)["id"])):
			total_cleared += 1

	var cat_stages: Array[Dictionary] = ts.get_stages_in_category(_selected_category)
	if _selected_category == 2:
		_add_practice_stage()
		_progress_lbl.text = "쉬운 AI와 실제 규칙으로 대전합니다. 첫 3턴 동안 핵심 팁을 제공합니다."
		return
	var cat_cleared := 0
	for st in cat_stages:
		var sid: String = str(st["id"])
		var cleared: bool = ps.is_tutorial_completed(sid)
		if cleared:
			cat_cleared += 1

		var card := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.14, 0.19, 0.15, 0.95) if cleared else Color(0.17, 0.14, 0.11, 0.95)
		sb.border_color = Color(0.40, 0.88, 0.52, 0.9) if cleared else Color(0.54, 0.44, 0.28, 0.85)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(12)
		card.add_theme_stylebox_override("panel", sb)

		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		card.add_child(h)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 3)
		h.add_child(info_v)

		var hdr_lbl := Label.new()
		var topic := str(st.get("topic", ""))
		var topic_tag := "[%s] " % topic if topic != "" else ""
		var badge := " [완료]" if cleared else " [미완료]"
		hdr_lbl.text = "%s%s  (%s)%s" % [topic_tag, str(st["title"]), str(st["subtitle"]), badge]
		hdr_lbl.add_theme_font_size_override("font_size", 15)
		hdr_lbl.add_theme_color_override("font_color", Color(0.56, 0.96, 0.64) if cleared else Color(0.98, 0.88, 0.56))
		info_v.add_child(hdr_lbl)

		var goal_lbl := Label.new()
		goal_lbl.text = str(st["goal"])
		goal_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		goal_lbl.add_theme_font_size_override("font_size", 12)
		goal_lbl.add_theme_color_override("font_color", Color(0.88, 0.86, 0.80))
		info_v.add_child(goal_lbl)

		var prereq := str(st.get("prereq", ""))
		if prereq != "":
			var pre_lbl := Label.new()
			pre_lbl.text = prereq
			pre_lbl.add_theme_font_size_override("font_size", 11)
			pre_lbl.add_theme_color_override("font_color", Color(0.72, 0.78, 0.84))
			info_v.add_child(pre_lbl)

		var idx: int = int(st.get("stage_idx", 0))
		var play_btn := Button.new()
		play_btn.text = "다시하기" if cleared else "시작"
		play_btn.custom_minimum_size = Vector2(92, 42)
		play_btn.add_theme_font_size_override("font_size", 14)
		play_btn.pressed.connect(func() -> void:
			visible = false
			stage_selected.emit(idx)
		)
		h.add_child(play_btn)

		_stage_list_vbox.add_child(card)

	_progress_lbl.text = "전체 진행도: %d / %d 완료   |   현재 카테고리: %d / %d 완료" % [
		total_cleared, total_count, cat_cleared, cat_stages.size()
	]


func _add_practice_stage() -> void:
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.19, 0.15, 0.95)
	sb.border_color = Color(0.40, 0.88, 0.52, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var title := Label.new()
	title.text = "첫 번째 AI 연습 대전"
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color(0.56, 0.96, 0.64))
	info.add_child(title)
	var desc := Label.new()
	desc.text = "종족을 선택해 쉬운 AI와 대전하세요. 첫 3턴은 드로우, 배치, 이동·공격 팁을 보여주고 이후 자유롭게 플레이합니다."
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 13)
	desc.add_theme_color_override("font_color", Color(0.88, 0.86, 0.80))
	info.add_child(desc)
	var start_btn := Button.new()
	start_btn.text = "대전 시작"
	start_btn.custom_minimum_size = Vector2(112, 44)
	start_btn.pressed.connect(func() -> void:
		visible = false
		practice_requested.emit()
	)
	row.add_child(start_btn)
	_stage_list_vbox.add_child(card)
