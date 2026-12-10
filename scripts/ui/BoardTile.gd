class_name BoardTile
extends Panel

## 4x4 전장 보드의 개별 타일.
## 진영 점령 색상, 이동/소환/공격 하이라이트, 타일 위 기물 위치를 제공한다.

enum Highlight { NONE, PLAY_OR_MOVE, ATTACK }

signal tile_pressed(grid_pos: Vector2i)
signal tile_hovered(grid_pos: Vector2i, is_hovering: bool)

var grid_pos: Vector2i = Vector2i.ZERO
var owner_id: int = 0
var zone_race: String = ""
var highlight: Highlight = Highlight.NONE

var _pattern_draw: Control
var _coord_label: Label
var _highlight_overlay: Panel
var _range_draw: Control
var _show_attack_range: bool = false
var _range_is_preview_only: bool = false
var _coord_visible: bool = true


func _init() -> void:
	custom_minimum_size = Vector2(114, 108)
	mouse_filter = Control.MOUSE_FILTER_PASS


func setup(r: int, c: int) -> void:
	grid_pos = Vector2i(r, c)
	if is_inside_tree():
		_coord_label.text = "%d,%d" % [r + 1, c + 1]
		_apply_style()


func _ready() -> void:
	_pattern_draw = Control.new()
	_pattern_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pattern_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pattern_draw.draw.connect(_draw_race_pattern)
	add_child(_pattern_draw)

	_coord_label = Label.new()
	_coord_label.position = Vector2(6, 4)
	_coord_label.add_theme_font_size_override("font_size", 10)
	_coord_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.24))
	_coord_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coord_label.text = "%d,%d" % [grid_pos.x + 1, grid_pos.y + 1]
	_coord_label.visible = _coord_visible
	add_child(_coord_label)

	_highlight_overlay = Panel.new()
	_highlight_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_highlight_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight_overlay.visible = false
	add_child(_highlight_overlay)

	_range_draw = Control.new()
	_range_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_range_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_range_draw.draw.connect(_draw_attack_range)
	add_child(_range_draw)

	_apply_style()
	mouse_entered.connect(func() -> void: tile_hovered.emit(grid_pos, true))
	mouse_exited.connect(func() -> void: tile_hovered.emit(grid_pos, false))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		tile_pressed.emit(grid_pos)


func set_coord_label_visible(p_visible: bool) -> void:
	_coord_visible = p_visible
	if _coord_label != null:
		_coord_label.visible = p_visible


func set_owner_visual(p_owner: int) -> void:
	if owner_id == p_owner:
		return
	owner_id = p_owner
	_apply_style()


func set_zone_race(p_race: String) -> void:
	if zone_race == p_race:
		return
	zone_race = p_race
	if is_inside_tree():
		_apply_style()
		if _pattern_draw != null:
			_pattern_draw.queue_redraw()


func set_highlight(h: Highlight) -> void:
	highlight = h
	if _highlight_overlay == null:
		return
	if h == Highlight.NONE:
		_highlight_overlay.visible = false
		if _range_draw != null:
			_range_draw.queue_redraw()
		return

	_highlight_overlay.visible = true
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(3)
	if h == Highlight.PLAY_OR_MOVE:
		sb.bg_color = Color(0.18, 0.88, 0.42, 0.22)
		sb.border_color = Color(0.28, 0.96, 0.50, 0.95)
	else:
		sb.bg_color = Color(0.95, 0.22, 0.22, 0.30)
		sb.border_color = Color(1.0, 0.34, 0.30, 0.98)
	_highlight_overlay.add_theme_stylebox_override("panel", sb)
	if _range_draw != null:
		_range_draw.queue_redraw()


func set_attack_range_preview(show: bool, is_preview_only: bool = false) -> void:
	_show_attack_range = show
	_range_is_preview_only = is_preview_only
	if _range_draw != null:
		_range_draw.queue_redraw()


func _draw_attack_range() -> void:
	if not _show_attack_range or highlight == Highlight.ATTACK:
		return
	var w := _range_draw.size.x
	var h := _range_draw.size.y
	var col := Color(1.0, 0.66, 0.24, 0.72) if _range_is_preview_only else Color(1.0, 0.36, 0.30, 0.88)
	var m := 6.0
	var cl := 16.0 # 코너 조준선 길이

	# 이동과 겹치지 않는 순수 사거리 빈 칸에는 얇은 테두리 + 중앙 소형 십자 조준점 추가
	if highlight == Highlight.NONE:
		var fill := Color(col.r, col.g, col.b, 0.10 if _range_is_preview_only else 0.14)
		_range_draw.draw_rect(Rect2(m, m, w - m * 2.0, h - m * 2.0), fill, true)
		_range_draw.draw_rect(Rect2(m, m, w - m * 2.0, h - m * 2.0), Color(col.r, col.g, col.b, 0.55), false, 1.5)
		var c := Vector2(w * 0.5, h * 0.5)
		_range_draw.draw_line(c + Vector2(-7, 0), c + Vector2(7, 0), col, 2.0)
		_range_draw.draw_line(c + Vector2(0, -7), c + Vector2(0, 7), col, 2.0)

	# 4개 모서리 조준선 (초록 이동 칸과 겹쳐도 선명하게 구분!)
	var lw := 3.0
	_range_draw.draw_line(Vector2(m, m), Vector2(m + cl, m), col, lw)
	_range_draw.draw_line(Vector2(m, m), Vector2(m, m + cl), col, lw)
	_range_draw.draw_line(Vector2(w - m, m), Vector2(w - m - cl, m), col, lw)
	_range_draw.draw_line(Vector2(w - m, m), Vector2(w - m, m + cl), col, lw)
	_range_draw.draw_line(Vector2(m, h - m), Vector2(m + cl, h - m), col, lw)
	_range_draw.draw_line(Vector2(m, h - m), Vector2(m, h - m - cl), col, lw)
	_range_draw.draw_line(Vector2(w - m, h - m), Vector2(w - m - cl, h - m), col, lw)
	_range_draw.draw_line(Vector2(w - m, h - m), Vector2(w - m, h - m - cl), col, lw)


func _draw_race_pattern() -> void:
	if _pattern_draw == null or zone_race == "":
		return
	var w := _pattern_draw.size.x
	var h := _pattern_draw.size.y
	if w < 20.0 or h < 20.0:
		return
	var cx := w * 0.5
	var cy := h * 0.5
	var c := Vector2(cx, cy)

	match zone_race:
		"slaughter_orc":
			# 도살자 오크: 붉은 화로 균열 + 철판 코너 + 식칼 베인 자국
			var crack_col := Color(0.95, 0.26, 0.16, 0.24)
			_pattern_draw.draw_line(Vector2(10, h - 14), Vector2(28, h - 26), crack_col, 2.0)
			_pattern_draw.draw_line(Vector2(28, h - 26), Vector2(40, h - 18), crack_col, 1.5)
			_pattern_draw.draw_line(Vector2(w - 12, 16), Vector2(w - 30, 28), crack_col, 2.0)
			# 대각선 도살 칼자국
			var slash_col := Color(0.85, 0.16, 0.14, 0.18)
			_pattern_draw.draw_line(c + Vector2(-22, -16), c + Vector2(22, 16), slash_col, 2.2)
			_pattern_draw.draw_line(c + Vector2(-16, -20), c + Vector2(18, 6), slash_col, 1.4)
			# 네 모서리 투박한 철못
			var spike_col := Color(0.62, 0.18, 0.14, 0.45)
			for pt in [Vector2(9, 9), Vector2(w - 9, 9), Vector2(9, h - 9), Vector2(w - 9, h - 9)]:
				_pattern_draw.draw_circle(pt, 2.6, spike_col)
		"treelord_elf":
			# 트리로드 엘프: 숲빛 에메랄드 룬 원 + 덩굴/나뭇잎 코너 장식
			var vine_col := Color(0.32, 0.88, 0.52, 0.22)
			var leaf_col := Color(0.42, 0.94, 0.60, 0.20)
			_pattern_draw.draw_arc(c, minf(w, h) * 0.28, 0.0, TAU, 28, vine_col, 1.6)
			_pattern_draw.draw_arc(c, minf(w, h) * 0.16, 0.0, TAU, 20, Color(0.62, 0.96, 0.82, 0.16), 1.2)
			# 네 모서리 덩굴 곡선 + 잎사귀
			_pattern_draw.draw_arc(Vector2(14, 14), 10.0, 0.0, PI * 0.5, 10, vine_col, 1.8)
			_pattern_draw.draw_arc(Vector2(w - 14, 14), 10.0, PI * 0.5, PI, 10, vine_col, 1.8)
			_pattern_draw.draw_arc(Vector2(14, h - 14), 10.0, PI * 1.5, TAU, 10, vine_col, 1.8)
			_pattern_draw.draw_arc(Vector2(w - 14, h - 14), 10.0, PI, PI * 1.5, 10, vine_col, 1.8)
			_pattern_draw.draw_circle(Vector2(18, h - 18), 4.0, leaf_col)
			_pattern_draw.draw_circle(Vector2(w - 18, 18), 4.0, leaf_col)
		"rail_dwarf":
			# 조종사 드워프: 강철 플레이트 이음선 + 황동 리벳 4개 + 중앙 톱니 문양
			var plate_col := Color(0.86, 0.66, 0.24, 0.20)
			var rivet_col := Color(0.96, 0.78, 0.34, 0.52)
			# 내부 강철 프레임 라인
			_pattern_draw.draw_rect(Rect2(7, 7, w - 14, h - 14), plate_col, false, 1.4)
			# 중앙 톱니바퀴 문양
			var r_gear := minf(w, h) * 0.21
			_pattern_draw.draw_arc(c, r_gear, 0.0, TAU, 20, plate_col, 2.2)
			_pattern_draw.draw_arc(c, r_gear * 0.45, 0.0, TAU, 14, plate_col, 1.4)
			for i in 8:
				var ang := float(i) * TAU / 8.0
				var p1 := c + Vector2(cos(ang), sin(ang)) * (r_gear * 0.85)
				var p2 := c + Vector2(cos(ang), sin(ang)) * (r_gear * 1.25)
				_pattern_draw.draw_line(p1, p2, plate_col, 2.6)
			# 네 모서리 황동 리벳
			for pt in [Vector2(11, 11), Vector2(w - 11, 11), Vector2(11, h - 11), Vector2(w - 11, h - 11)]:
				_pattern_draw.draw_circle(pt, 3.0, rivet_col)
				_pattern_draw.draw_circle(pt, 1.2, Color(0.24, 0.16, 0.06, 0.7))


func _race_base_colors(checker: bool) -> Dictionary:
	match zone_race:
		"slaughter_orc":
			return {
				"bg": Color(0.30, 0.09, 0.09) if checker else Color(0.23, 0.07, 0.07),
				"border": Color(0.82, 0.24, 0.18, 0.82),
			}
		"treelord_elf":
			return {
				"bg": Color(0.09, 0.26, 0.15) if checker else Color(0.07, 0.20, 0.12),
				"border": Color(0.28, 0.80, 0.46, 0.82),
			}
		"rail_dwarf":
			return {
				"bg": Color(0.26, 0.21, 0.12) if checker else Color(0.20, 0.16, 0.10),
				"border": Color(0.88, 0.66, 0.24, 0.85),
			}
		_:
			return {
				"bg": Color(0.22, 0.19, 0.16) if checker else Color(0.19, 0.16, 0.13),
				"border": Color(0.40, 0.34, 0.26, 0.65),
			}


func _apply_style() -> void:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(2)
	var checker := (grid_pos.x + grid_pos.y) % 2 == 0
	var base := _race_base_colors(checker)
	var base_bg: Color = base["bg"]
	var base_border: Color = base["border"]

	match owner_id:
		1:
			# 아군 점령 시 종족 바닥색은 유지하되 푸른 점령 빛과 테두리를 뚜렷하게 합산
			sb.bg_color = base_bg.lerp(Color(0.12, 0.30, 0.48), 0.42)
			sb.border_color = Color(0.36, 0.74, 1.0, 0.94)
			sb.set_border_width_all(3)
		2:
			# 적군 점령 시 종족 바닥색은 유지하되 붉은 점령 빛과 테두리를 뚜렷하게 합산
			sb.bg_color = base_bg.lerp(Color(0.44, 0.14, 0.16), 0.42)
			sb.border_color = Color(1.0, 0.36, 0.30, 0.94)
			sb.set_border_width_all(3)
		_:
			sb.bg_color = base_bg
			sb.border_color = base_border
	add_theme_stylebox_override("panel", sb)
	if _pattern_draw != null:
		_pattern_draw.queue_redraw()


func get_center_global() -> Vector2:
	return global_position + size * 0.5
