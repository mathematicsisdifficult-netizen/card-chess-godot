class_name BoardTile
extends Panel

## 4x4 전장 보드의 개별 타일.
## 용도별 하이라이트를 _draw()로 직접 그린다(이모지/외부 에셋 없음, 상시 redraw 없음).
## 색뿐 아니라 형태(도트/고스트/조준선/십자/링/빗금)도 달라 720p에서도 구분된다.

enum Highlight {
	NONE,
	MOVE,       # 이동: 도트 3개
	SUMMON,     # 소환/배치: 고스트 실루엣
	ATTACK,     # 공격/피해: 빨간 조준선
	HEAL_BUFF,  # 회복/버프: 초록 십자 + 잎
	ALLY_RING,  # 아군 대상: 파랑 링
	ENEMY_RING, # 적 대상: 빨강 링
	RANGE_ONLY, # 사거리만: 얇은 대각 빗금
	PLAY_OR_MOVE = 1, # 레거시 호환 별칭. 신규 코드에서는 사용하지 않는다.
}

signal tile_pressed(grid_pos: Vector2i)
signal tile_hovered(grid_pos: Vector2i, is_hovering: bool)

var grid_pos: Vector2i = Vector2i.ZERO
var owner_id: int = 0
var zone_race: String = ""
var highlight: Highlight = Highlight.NONE

var _pattern_draw: Control
var _coord_label: Label
var _highlight_draw: Control
var _range_draw: Control
var _show_attack_range: bool = false
var _range_is_preview_only: bool = false
var _coord_visible: bool = true
var _role_ring: String = "" # "", "ally", "enemy"
var _role_step: int = 0
var _source_marker: bool = false
var _hover_emphasis: bool = false


func _init() -> void:
	# BoardToken.TOKEN_SIZE(92x100)보다 작지 않게: 토큰이 타일을 가리지 않도록 보장
	custom_minimum_size = Vector2(96, 104)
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

	_highlight_draw = Control.new()
	_highlight_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_highlight_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight_draw.draw.connect(_draw_highlights)
	add_child(_highlight_draw)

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
	if highlight == h:
		return
	highlight = h
	if _highlight_draw != null:
		_highlight_draw.queue_redraw()


func set_role_ring(role: String, step: int = 0) -> void:
	if _role_ring == role and _role_step == step:
		return
	_role_ring = role
	_role_step = step
	if _highlight_draw != null:
		_highlight_draw.queue_redraw()


func set_source_marker(active: bool) -> void:
	if _source_marker == active:
		return
	_source_marker = active
	if _highlight_draw != null:
		_highlight_draw.queue_redraw()


func set_hover_emphasis(active: bool) -> void:
	if _hover_emphasis == active:
		return
	_hover_emphasis = active
	if _highlight_draw != null:
		_highlight_draw.queue_redraw()


func set_attack_range_preview(show: bool, is_preview_only: bool = false) -> void:
	if _show_attack_range == show and _range_is_preview_only == is_preview_only:
		return
	_show_attack_range = show
	_range_is_preview_only = is_preview_only
	if _range_draw != null:
		_range_draw.queue_redraw()


func _draw_attack_range() -> void:
	if not _show_attack_range or highlight == Highlight.ATTACK:
		return
	var w := _range_draw.size.x
	var h := _range_draw.size.y
	if w < 20.0 or h < 20.0:
		return
	var col := Color(1.0, 0.70, 0.26, 0.62) if _range_is_preview_only else Color(1.0, 0.36, 0.30, 0.72)
	var m := 8.0
	var inner := Rect2(m, m, w - m * 2.0, h - m * 2.0)
	# 사거리 전용 표시: 얇은 대각 빗금. 이동 도트·공격 십자와 형태가 겹치지 않는다.
	var gap := 11.0
	var x := inner.position.x - inner.size.y
	while x < inner.end.x:
		var a := Vector2(maxf(x, inner.position.x), inner.position.y)
		var b := Vector2(minf(x + inner.size.y, inner.end.x), inner.end.y)
		if (b - a).length() > 2.0:
			_range_draw.draw_line(a, b, col, 1.0)
		x += gap


func _draw_ring(d: Control, c: Vector2, radius: float, col: Color, width: float) -> void:
	d.draw_arc(c, radius, 0.0, TAU, 28, Color(col.r, col.g, col.b, col.a * 0.35), width + 3.0)
	d.draw_arc(c, radius, 0.0, TAU, 28, col, width)


func _draw_number_badge(d: Control, pos: Vector2, num: int, col: Color) -> void:
	d.draw_circle(pos + Vector2(0, 1), 9.0, Color(0.02, 0.02, 0.03, 0.92))
	d.draw_circle(pos, 8.4, col)
	d.draw_arc(pos, 8.4, 0.0, TAU, 16, Color(1.0, 1.0, 1.0, 0.88), 1.2)
	if num <= 0:
		return
	var font := ThemeDB.fallback_font
	if font == null:
		return
	var s := str(num)
	var tw := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	d.draw_string(font, pos + Vector2(-tw * 0.5, 4.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.04, 0.04, 0.05, 1.0))


func _draw_highlights() -> void:
	if _highlight_draw == null:
		return
	var w := _highlight_draw.size.x
	var h := _highlight_draw.size.y
	if w < 20.0 or h < 20.0:
		return
	var d := _highlight_draw
	var c := Vector2(w * 0.5, h * 0.5)
	var radius := minf(w, h) * 0.29

	match highlight:
		Highlight.MOVE:
			var dot := Color(0.26, 0.86, 0.94, 0.96)
			for dx in [-15.0, 0.0, 15.0]:
				d.draw_circle(c + Vector2(dx, 0), 4.6, Color(0.02, 0.09, 0.12, 0.85))
				d.draw_circle(c + Vector2(dx, 0), 3.4, dot)
				d.draw_circle(c + Vector2(dx - 1.0, -1.0), 1.1, Color(0.86, 1.0, 1.0, 0.95))
		Highlight.SUMMON:
			var ghost := Color(0.78, 0.68, 1.0, 0.96)
			d.draw_arc(c + Vector2(0, -4), 10.0, PI, TAU, 18, ghost, 3.0)
			d.draw_line(c + Vector2(-10, -4), c + Vector2(-10, 9), ghost, 3.0)
			d.draw_line(c + Vector2(10, -4), c + Vector2(10, 9), ghost, 3.0)
			for i in 3:
				d.draw_arc(Vector2(c.x - 5.0 + float(i) * 10.0, c.y + 9.0), 5.0, 0.0, PI, 8, ghost, 2.4)
			d.draw_circle(c + Vector2(-3.4, -5), 1.7, Color(0.09, 0.05, 0.18, 0.96))
			d.draw_circle(c + Vector2(3.4, -5), 1.7, Color(0.09, 0.05, 0.18, 0.96))
		Highlight.ATTACK:
			var red := Color(1.0, 0.30, 0.26, 0.98)
			_draw_ring(d, c, radius, red, 2.8)
			d.draw_line(c + Vector2(-radius - 9, 0), c + Vector2(-radius + 5, 0), red, 2.6)
			d.draw_line(c + Vector2(radius - 5, 0), c + Vector2(radius + 9, 0), red, 2.6)
			d.draw_line(c + Vector2(0, -radius - 9), c + Vector2(0, -radius + 5), red, 2.6)
			d.draw_line(c + Vector2(0, radius - 5), c + Vector2(0, radius + 9), red, 2.6)
			d.draw_circle(c, 2.6, red)
		Highlight.HEAL_BUFF:
			# 아군 지정 = 초록 조준선. 적 조준선과 같은 두께/형태, 색만 다르다.
			var green := Color(0.36, 0.96, 0.54, 0.97)
			var dark := Color(0.02, 0.10, 0.04, 0.92)
			_draw_ring(d, c, radius, dark, 5.4)
			_draw_ring(d, c, radius, green, 2.8)
			d.draw_line(c + Vector2(-radius - 9, 0), c + Vector2(-radius + 5, 0), dark, 5.4)
			d.draw_line(c + Vector2(-radius - 9, 0), c + Vector2(-radius + 5, 0), green, 2.6)
			d.draw_line(c + Vector2(radius - 5, 0), c + Vector2(radius + 9, 0), dark, 5.4)
			d.draw_line(c + Vector2(radius - 5, 0), c + Vector2(radius + 9, 0), green, 2.6)
			d.draw_line(c + Vector2(0, -radius - 9), c + Vector2(0, -radius + 5), dark, 5.4)
			d.draw_line(c + Vector2(0, -radius - 9), c + Vector2(0, -radius + 5), green, 2.6)
			d.draw_line(c + Vector2(0, radius - 5), c + Vector2(0, radius + 9), dark, 5.4)
			d.draw_line(c + Vector2(0, radius - 5), c + Vector2(0, radius + 9), green, 2.6)
			d.draw_circle(c + Vector2(0, 1), 3.6, dark)
			d.draw_circle(c, 2.6, green)
		Highlight.ALLY_RING:
			_draw_ring(d, c, radius, Color(0.32, 0.70, 1.0, 0.98), 4.0)
		Highlight.ENEMY_RING:
			_draw_ring(d, c, radius, Color(1.0, 0.36, 0.32, 0.98), 4.0)
		Highlight.RANGE_ONLY:
			var hatch := Color(1.0, 0.52, 0.32, 0.55)
			for x in [-18.0, -8.0, 2.0, 12.0, 22.0]:
				d.draw_line(c + Vector2(x, -14), c + Vector2(x + 14, 14), hatch, 1.2)
		_:
			pass

	if _role_ring != "":
		var rc := Color(0.32, 0.70, 1.0, 0.98) if _role_ring == "ally" else Color(1.0, 0.36, 0.32, 0.98)
		_draw_ring(d, c, minf(w, h) * 0.40, rc, 4.0)
		if _role_step > 0:
			_draw_number_badge(d, c + Vector2(w * 0.34, -h * 0.32), _role_step, rc)

	if _source_marker:
		var gold := Color(1.0, 0.86, 0.34, 0.98)
		var m := 5.0
		var seg := 17.0
		d.draw_polyline(PackedVector2Array([
			Vector2(m, m + seg), Vector2(m, m), Vector2(m + seg, m),
		]), gold, 3.0)
		d.draw_polyline(PackedVector2Array([
			Vector2(w - m - seg, m), Vector2(w - m, m), Vector2(w - m, m + seg),
		]), gold, 3.0)
		d.draw_polyline(PackedVector2Array([
			Vector2(m, h - m - seg), Vector2(m, h - m), Vector2(m + seg, h - m),
		]), gold, 3.0)
		d.draw_polyline(PackedVector2Array([
			Vector2(w - m - seg, h - m), Vector2(w - m, h - m), Vector2(w - m, h - m - seg),
		]), gold, 3.0)

	if _hover_emphasis and highlight != Highlight.NONE:
		d.draw_rect(Rect2(4, 4, w - 8, h - 8), Color(1.0, 0.98, 0.82, 0.72), false, 2.5)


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
