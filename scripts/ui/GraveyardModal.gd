class_name GraveyardModal
extends ColorRect

## 시각적 묘지 열람 모달
## - P1 / P2 탭 전환 (현재 턴 플레이어 기준 '내 묘지' 자동 선택)
## - 카테고리 필터 (전체 / 유닛 / 건물 / 마법)
## - 실제 CardView 카드 그리드 + 최신 재건설 대상 건물 강조 배지
## - 우측 CardPreviewPanel 연동 (호버/클릭 시 카드 확대 및 키워드 시연)

var _engine: GameEngine
var _active_player: int = 1
var _selected_player: int = 1
var _selected_filter: String = "all" # "all" | "unit" | "building" | "magic"

var _title_lbl: Label
var _reconstruct_lbl: Label
var _close_btn: Button
var _bar_row: HBoxContainer
var _tab_p1_btn: Button
var _tab_p2_btn: Button
var _filter_btns := {} # { String: Button }
var _grid: GridContainer
var _empty_lbl: Label
var _preview_panel: CardPreviewPanel
var _panel_box: PanelContainer
var _ui_built: bool = false

var _selection_mode: bool = false
var _selection_title: String = ""
var _selection_filter: Callable = Callable()
var _on_card_selected: Callable = Callable()
var _on_selection_cancelled: Callable = Callable()


func _ready() -> void:
	_ensure_ui()


func _ensure_ui() -> void:
	if _ui_built:
		return
	_ui_built = true
	set_anchors_preset(Control.PRESET_FULL_RECT)
	color = Color(0.03, 0.02, 0.02, 0.78)
	z_index = 510
	visible = false
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close_modal()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT and _selection_mode:
			close_modal()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if _panel_box != null and not _panel_box.get_global_rect().has_point(get_global_mouse_position()):
				close_modal()


func open_for(engine: GameEngine, active_player: int = 1) -> void:
	_ensure_ui()
	_engine = engine
	_active_player = active_player
	_selected_player = active_player
	_selected_filter = "all"
	_selection_mode = false
	_selection_title = ""
	_selection_filter = Callable()
	_on_card_selected = Callable()
	_on_selection_cancelled = Callable()
	_title_lbl.text = "묘지 열람"
	_close_btn.text = "닫기 (ESC)"
	_bar_row.visible = true
	visible = true
	_refresh_view()


func open_for_selection(
	engine: GameEngine,
	player: int,
	title_text: String,
	filter_fn: Callable,
	on_selected: Callable,
	on_cancelled: Callable = Callable()
) -> void:
	_ensure_ui()
	_engine = engine
	_active_player = player
	_selected_player = player
	_selected_filter = "all"
	_selection_mode = true
	_selection_title = title_text
	_selection_filter = filter_fn
	_on_card_selected = on_selected
	_on_selection_cancelled = on_cancelled
	_title_lbl.text = title_text
	_close_btn.text = "취소 (ESC)"
	_bar_row.visible = false
	visible = true
	_refresh_view()


func close_modal(notify_cancel: bool = true) -> void:
	var was_selection := _selection_mode
	var cancel_cb := _on_selection_cancelled
	_selection_mode = false
	_selection_title = ""
	_selection_filter = Callable()
	_on_card_selected = Callable()
	_on_selection_cancelled = Callable()
	visible = false
	if _preview_panel != null:
		_preview_panel.clear_preview()
	if notify_cancel and was_selection and cancel_cb.is_valid():
		cancel_cb.call()


func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

	_panel_box = PanelContainer.new()
	_panel_box.custom_minimum_size = Vector2(920, 560)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.10, 0.08, 0.98)
	sb.border_color = Color(0.84, 0.66, 0.34)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(18)
	_panel_box.add_theme_stylebox_override("panel", sb)
	center.add_child(_panel_box)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	_panel_box.add_child(root_v)

	# 상단 헤더
	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 12)
	root_v.add_child(hdr_row)

	_title_lbl = Label.new()
	_title_lbl.text = "묘지 열람"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 20)
	_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.86, 0.50))
	hdr_row.add_child(_title_lbl)

	_reconstruct_lbl = Label.new()
	_reconstruct_lbl.add_theme_font_size_override("font_size", 12)
	_reconstruct_lbl.add_theme_color_override("font_color", Color(0.66, 0.94, 0.72))
	hdr_row.add_child(_reconstruct_lbl)

	_close_btn = Button.new()
	_close_btn.text = "닫기 (ESC)"
	_close_btn.custom_minimum_size = Vector2(104, 32)
	_close_btn.pressed.connect(func() -> void: close_modal(true))
	hdr_row.add_child(_close_btn)

	# 플레이어 탭 + 카테고리 필터 바
	_bar_row = HBoxContainer.new()
	_bar_row.add_theme_constant_override("separation", 10)
	root_v.add_child(_bar_row)

	_tab_p1_btn = Button.new()
	_tab_p1_btn.custom_minimum_size = Vector2(170, 34)
	_tab_p1_btn.pressed.connect(func() -> void:
		_selected_player = 1
		_refresh_view()
	)
	_bar_row.add_child(_tab_p1_btn)

	_tab_p2_btn = Button.new()
	_tab_p2_btn.custom_minimum_size = Vector2(170, 34)
	_tab_p2_btn.pressed.connect(func() -> void:
		_selected_player = 2
		_refresh_view()
	)
	_bar_row.add_child(_tab_p2_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar_row.add_child(spacer)

	for pair in [["all", "전체"], ["unit", "유닛"], ["building", "건물"], ["magic", "마법"]]:
		var fkey: String = pair[0]
		var flabel: String = pair[1]
		var fbtn := Button.new()
		fbtn.text = flabel
		fbtn.custom_minimum_size = Vector2(82, 32)
		fbtn.pressed.connect(func() -> void:
			_selected_filter = fkey
			_refresh_view()
		)
		_bar_row.add_child(fbtn)
		_filter_btns[fkey] = fbtn

	# 본문 2단: 좌측 카드 그리드 / 우측 확대 프리뷰
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	root_v.add_child(body)

	var list_panel := PanelContainer.new()
	list_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lp_sb := StyleBoxFlat.new()
	lp_sb.bg_color = Color(0.08, 0.06, 0.05, 0.92)
	lp_sb.border_color = Color(0.42, 0.34, 0.22, 0.8)
	lp_sb.set_border_width_all(1)
	lp_sb.set_corner_radius_all(10)
	lp_sb.set_content_margin_all(10)
	list_panel.add_theme_stylebox_override("panel", lp_sb)
	body.add_child(list_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_panel.add_child(scroll)

	var list_wrap := VBoxContainer.new()
	list_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_wrap.add_theme_constant_override("separation", 8)
	scroll.add_child(list_wrap)

	_empty_lbl = Label.new()
	_empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_lbl.custom_minimum_size = Vector2(0, 180)
	_empty_lbl.add_theme_font_size_override("font_size", 14)
	_empty_lbl.add_theme_color_override("font_color", Color(0.68, 0.64, 0.56))
	_empty_lbl.visible = false
	list_wrap.add_child(_empty_lbl)

	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	list_wrap.add_child(_grid)

	# 우측 확대 프리뷰 패널
	_preview_panel = CardPreviewPanel.new()
	_preview_panel.custom_minimum_size = Vector2(230, 0)
	_preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_preview_panel)


func _refresh_view() -> void:
	if _engine == null:
		return

	var p1_cnt: int = _engine.graveyard[1].size()
	var p2_cnt: int = _engine.graveyard[2].size()
	_tab_p1_btn.text = "%sP1 묘지 (%d장)" % ["[내] " if _active_player == 1 else "", p1_cnt]
	_tab_p2_btn.text = "%sP2 묘지 (%d장)" % ["[내] " if _active_player == 2 else "", p2_cnt]
	_tab_p1_btn.modulate = Color(1.18, 1.02, 0.62) if _selected_player == 1 else Color(0.75, 0.75, 0.80)
	_tab_p2_btn.modulate = Color(1.18, 0.82, 0.72) if _selected_player == 2 else Color(0.75, 0.75, 0.80)

	var gy: Array = _engine.graveyard[_selected_player]
	var cnt_unit := 0
	var cnt_bldg := 0
	var cnt_magic := 0
	var latest_reconstruct_id := -1
	var latest_reconstruct_name := ""

	for i in gy.size():
		var c: CardData = gy[i]
		match c.category:
			CardData.Category.UNIT: cnt_unit += 1
			CardData.Category.BUILDING:
				cnt_bldg += 1
				if not c.is_meat():
					latest_reconstruct_id = c.id
					latest_reconstruct_name = c.name
			CardData.Category.MAGIC: cnt_magic += 1

	if _selection_mode:
		_reconstruct_lbl.text = "카드를 클릭해 선택  |  우클릭·ESC: 취소"
	elif latest_reconstruct_name != "":
		_reconstruct_lbl.text = "재건설 대상 건물: %s" % latest_reconstruct_name
	else:
		_reconstruct_lbl.text = "재건설 대상 건물: 없음"

	var f_counts := {"all": gy.size(), "unit": cnt_unit, "building": cnt_bldg, "magic": cnt_magic}
	var f_labels := {"all": "전체", "unit": "유닛", "building": "건물", "magic": "마법"}
	for fk in _filter_btns.keys():
		var fb: Button = _filter_btns[fk]
		fb.text = "%s(%d)" % [f_labels[fk], f_counts[fk]]
		fb.modulate = Color(1.15, 0.98, 0.55) if _selected_filter == fk else Color(0.80, 0.80, 0.84)

	for ch in _grid.get_children():
		_grid.remove_child(ch)
		ch.queue_free()

	# 최신 카드가 먼저 보이도록 역순으로 표시
	var shown_cards: Array[CardData] = []
	for i in range(gy.size() - 1, -1, -1):
		var c: CardData = gy[i]
		if _selection_mode:
			if _selection_filter.is_valid() and not bool(_selection_filter.call(c)):
				continue
		elif not _matches_filter(c):
			continue
		shown_cards.append(c)
		var is_reconstruct := (not _selection_mode) and (c.id == latest_reconstruct_id)
		_grid.add_child(_make_grave_slot(c, i + 1, is_reconstruct))

	if shown_cards.is_empty():
		_empty_lbl.visible = true
		_empty_lbl.text = "표시할 묘지 카드가 없습니다." if gy.size() > 0 else "아직 묘지에 쌓인 카드가 없습니다."
		_preview_panel.clear_preview()
	else:
		_empty_lbl.visible = false
		_preview_panel.show_card(shown_cards[0], false)


func _matches_filter(card: CardData) -> bool:
	match _selected_filter:
		"unit": return card.category == CardData.Category.UNIT
		"building": return card.category == CardData.Category.BUILDING
		"magic": return card.category == CardData.Category.MAGIC
		_: return true


func _make_grave_slot(card: CardData, order_num: int, is_reconstruct_target: bool) -> PanelContainer:
	var slot := PanelContainer.new()
	slot.custom_minimum_size = Vector2(142, 212)
	slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var highlight := is_reconstruct_target or _selection_mode
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.18, 0.14, 0.10, 0.96) if highlight else Color(0.12, 0.10, 0.09, 0.92)
	sb.border_color = Color(0.98, 0.82, 0.32) if highlight else Color(0.40, 0.34, 0.26, 0.85)
	sb.set_border_width_all(2 if highlight else 1)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(5)
	slot.add_theme_stylebox_override("panel", sb)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(v)

	# 상단 순번 / 재건설 태그
	var top_lbl := Label.new()
	top_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_lbl.add_theme_font_size_override("font_size", 10)
	top_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _selection_mode:
		top_lbl.text = "#%d · 클릭하여 소환" % order_num
		top_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
	elif is_reconstruct_target:
		top_lbl.text = "#%d ★ 재건설 대상" % order_num
		top_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
	else:
		top_lbl.text = "#%d · %s" % [order_num, card.get_category_label()]
		top_lbl.add_theme_color_override("font_color", Color(0.76, 0.72, 0.66))
	v.add_child(top_lbl)

	# 축소된 실제 CardView (0.80 배율로 4열 수납)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(114, 162)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(holder)

	var cv := CardView.new()
	cv.setup(card, false, true)
	cv.scale = Vector2(0.80, 0.80)
	cv.position = Vector2.ZERO
	holder.add_child(cv)

	# 하단 고유 스탯 요약
	var foot := Label.new()
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_font_size_override("font_size", 10)
	foot.add_theme_color_override("font_color", Color(0.82, 0.86, 0.78))
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if card.category == CardData.Category.MAGIC:
		foot.text = "마법 카드"
	else:
		foot.text = "고유 %d/%d/%d" % [card.innate_atk, card.innate_hp, card.innate_defense]
	v.add_child(foot)

	slot.mouse_entered.connect(func() -> void:
		if _preview_panel != null:
			_preview_panel.show_card(card, false)
	)
	slot.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if _selection_mode and _on_card_selected.is_valid():
				var cb := _on_card_selected
				close_modal(false)
				cb.call(card)
				slot.accept_event()
				return
			if _preview_panel != null:
				_preview_panel.show_card(card, false)
	)
	return slot
