class_name TargetStepBar
extends Control

## 보드 상단 2단계 대상 안내 바.
## ① 아군 유닛 ▶ ② 적 유닛(같은 열) 형태를 _draw()로 그린다(이모지/외부 에셋 없음).
## 상태가 바뀔 때만 queue_redraw 한다.

signal cancel_requested()

var _steps: Array = []
var _current: int = 0
var _completed: Array = []
var _panel_sb: StyleBoxFlat
var _cancel_btn: Button


func _init() -> void:
	custom_minimum_size = Vector2(0, 44)
	mouse_filter = Control.MOUSE_FILTER_PASS


func _ready() -> void:
	_panel_sb = StyleBoxFlat.new()
	_panel_sb.bg_color = Color(0.10, 0.08, 0.07, 0.93)
	_panel_sb.border_color = Color(0.64, 0.50, 0.28, 0.92)
	_panel_sb.set_border_width_all(2)
	_panel_sb.set_corner_radius_all(8)
	_panel_sb.set_content_margin_all(4)

	_cancel_btn = Button.new()
	_cancel_btn.text = "[취소]"
	_cancel_btn.anchor_left = 1.0
	_cancel_btn.anchor_right = 1.0
	_cancel_btn.anchor_top = 0.0
	_cancel_btn.anchor_bottom = 0.0
	_cancel_btn.offset_left = -78.0
	_cancel_btn.offset_right = -6.0
	_cancel_btn.offset_top = 7.0
	_cancel_btn.offset_bottom = 35.0
	_cancel_btn.add_theme_font_size_override("font_size", 11)
	_cancel_btn.pressed.connect(func() -> void: cancel_requested.emit())
	_cancel_btn.visible = false
	add_child(_cancel_btn)


func update_steps(steps: Array, current: int, completed: Array) -> void:
	_steps = []
	for s in steps:
		_steps.append(s.duplicate())
	_current = current
	_completed = completed.duplicate()
	if _cancel_btn != null:
		_cancel_btn.visible = not _steps.is_empty()
	queue_redraw()


func clear() -> void:
	update_steps([], 0, [])


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 40.0 or h < 20.0:
		return
	if _panel_sb != null:
		draw_style_box(_panel_sb, Rect2(0, 0, w, h))
	var n := _steps.size()
	if n == 0:
		return

	var right_pad := 86.0
	var chip_gap := 18.0
	var chip_w: float = maxf(40.0, (w - right_pad - 16.0 - chip_gap * float(n - 1)) / float(n))
	var chip_h := h - 12.0
	var chip_y := 6.0
	var gold := Color(1.0, 0.82, 0.30, 0.98)
	var done_col := Color(0.42, 0.96, 0.62, 0.98)
	var idle_col := Color(0.56, 0.58, 0.62, 0.90)
	var font := ThemeDB.fallback_font

	# 종속 관계 연결선 (화살촉 포함). 칸 아래에 먼저 그려 겹침을 방지한다.
	for i in range(1, n):
		var prev_x := 8.0 + float(i - 1) * (chip_w + chip_gap)
		var cur_x := 8.0 + float(i) * (chip_w + chip_gap)
		var y := chip_y + chip_h * 0.5
		var a := prev_x + chip_w
		var b := cur_x
		var lc := gold if i == _current else Color(0.72, 0.62, 0.40, 0.75)
		draw_line(Vector2(a + 1, y), Vector2(b - 7, y), lc, 2.2)
		draw_colored_polygon(PackedVector2Array([
			Vector2(b - 6, y), Vector2(b - 12, y - 4), Vector2(b - 12, y + 4),
		]), lc)

	for i in range(n):
		var x := 8.0 + float(i) * (chip_w + chip_gap)
		var rect := Rect2(x, chip_y, chip_w, chip_h)
		var is_current := i == _current
		var is_done: bool = i < _completed.size() and bool(_completed[i])
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(6)
		sb.set_border_width_all(2 if is_current else 1)
		sb.border_color = gold if is_current else (Color(0.32, 0.62, 0.38, 0.9) if is_done else idle_col)
		sb.bg_color = Color(0.26, 0.20, 0.10, 0.96) if is_current else Color(0.13, 0.12, 0.11, 0.92)
		draw_style_box(sb, rect)

		var badge_c := Vector2(rect.position.x + 14.0, rect.position.y + chip_h * 0.5)
		draw_circle(badge_c + Vector2(0, 1), 8.4, Color(0.02, 0.02, 0.03, 0.9))
		draw_circle(badge_c, 7.8, gold if is_current else (done_col if is_done else idle_col))
		if font != null:
			var s := str(i + 1)
			var tw := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(font, badge_c + Vector2(-tw * 0.5, 4.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.05, 0.04, 0.03, 1.0))

		if font != null:
			var label: String = str(_steps[i].get("label", ""))
			var max_w: float = chip_w - 28.0 - 18.0
			var fs := 11
			while label.length() > 1 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_w:
				label = label.substr(0, label.length() - 1)
			var tc := Color(1.0, 0.94, 0.76) if is_current else Color(0.78, 0.78, 0.74)
			draw_string(font, Vector2(rect.position.x + 26.0, rect.position.y + chip_h * 0.5 + 4.0), \
				label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tc)

		if is_done:
			draw_line(badge_c + Vector2(chip_w - 24, 0) + Vector2(-5, 0), badge_c + Vector2(chip_w - 24, 0) + Vector2(-1, 4), done_col, 2.2)
			draw_line(badge_c + Vector2(chip_w - 24, 0) + Vector2(-1, 4), badge_c + Vector2(chip_w - 24, 0) + Vector2(6, -5), done_col, 2.2)
