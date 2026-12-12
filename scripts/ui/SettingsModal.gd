class_name SettingsModal
extends ColorRect

## 공용 환경 설정 모달 (메인 로비 & 전투 씬 양쪽에서 재사용)
## - BGM / SFX 볼륨 분리 슬라이더, 전체 음소거
## - 창 모드 / 전체화면 토글
## - 기본 연출 배속 (1.0x / 1.5x / 2.0x)
## - 전적 초기화 (2단계 클릭 안전장치)

signal settings_changed
signal profile_reset

var _content: VBoxContainer
var _bgm_slider: HSlider
var _bgm_val_lbl: Label
var _sfx_slider: HSlider
var _sfx_val_lbl: Label
var _mute_check: CheckButton
var _fullscreen_check: CheckButton
var _reduce_flashes_check: CheckButton
var _mobile_vfx_check: CheckButton
var _speed_btns := {}
var _shake_btns := {}
var _reset_btn: Button
var _reset_armed: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.03, 0.02, 0.02, 0.76)
	z_index = 540
	visible = false
	_build_ui()


func _ps() -> GDScript:
	return load("res://scripts/core/ProfileStore.gd") as GDScript


func open_modal() -> void:
	_reset_armed = false
	if _reset_btn != null:
		_reset_btn.text = "전적 초기화"
		_reset_btn.modulate = Color(1.0, 0.65, 0.60)
	_sync_from_store()
	visible = true


func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.10, 0.08, 0.97)
	sb.border_color = Color(0.84, 0.66, 0.30, 0.95)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	_content = vbox
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "⚙ 환경 설정"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.98, 0.84, 0.44))
	vbox.add_child(title)

	# 1) BGM 볼륨
	var bgm_row := HBoxContainer.new()
	bgm_row.add_theme_constant_override("separation", 10)
	vbox.add_child(bgm_row)
	var bgm_lbl := Label.new()
	bgm_lbl.text = "배경음 (BGM)"
	bgm_lbl.custom_minimum_size = Vector2(110, 0)
	bgm_row.add_child(bgm_lbl)

	_bgm_slider = HSlider.new()
	_bgm_slider.min_value = 0.0
	_bgm_slider.max_value = 1.0
	_bgm_slider.step = 0.05
	_bgm_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bgm_slider.value_changed.connect(_on_audio_changed)
	bgm_row.add_child(_bgm_slider)

	_bgm_val_lbl = Label.new()
	_bgm_val_lbl.custom_minimum_size = Vector2(46, 0)
	_bgm_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bgm_row.add_child(_bgm_val_lbl)

	# 2) SFX 볼륨
	var sfx_row := HBoxContainer.new()
	sfx_row.add_theme_constant_override("separation", 10)
	vbox.add_child(sfx_row)
	var sfx_lbl := Label.new()
	sfx_lbl.text = "효과음 (SFX)"
	sfx_lbl.custom_minimum_size = Vector2(110, 0)
	sfx_row.add_child(sfx_lbl)

	_sfx_slider = HSlider.new()
	_sfx_slider.min_value = 0.0
	_sfx_slider.max_value = 1.0
	_sfx_slider.step = 0.05
	_sfx_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sfx_slider.value_changed.connect(_on_audio_changed)
	sfx_row.add_child(_sfx_slider)

	_sfx_val_lbl = Label.new()
	_sfx_val_lbl.custom_minimum_size = Vector2(46, 0)
	_sfx_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sfx_row.add_child(_sfx_val_lbl)

	# 3) 음소거 & 전체화면
	_mute_check = CheckButton.new()
	_mute_check.text = "전체 음소거"
	_mute_check.toggled.connect(func(on: bool) -> void:
		var ps := _ps()
		ps.muted = on
		ps.save_settings()
		settings_changed.emit()
	)
	vbox.add_child(_mute_check)

	_fullscreen_check = CheckButton.new()
	_fullscreen_check.text = "전체화면 모드"
	_fullscreen_check.toggled.connect(func(on: bool) -> void:
		var ps := _ps()
		ps.fullscreen = on
		ps.apply_display_settings()
		ps.save_settings()
		settings_changed.emit()
	)
	vbox.add_child(_fullscreen_check)

	_reduce_flashes_check = CheckButton.new()
	_reduce_flashes_check.text = "화면 플래시 줄이기"
	_reduce_flashes_check.toggled.connect(func(on: bool) -> void:
		var ps := _ps()
		ps.reduce_flashes = on
		ps.save_settings()
		settings_changed.emit()
	)
	vbox.add_child(_reduce_flashes_check)

	_mobile_vfx_check = CheckButton.new()
	_mobile_vfx_check.text = "모바일 기기용 효과 줄이기"
	_mobile_vfx_check.tooltip_text = "파티클과 화면 효과 수를 줄여 발열과 배터리 사용을 낮춥니다."
	_mobile_vfx_check.toggled.connect(func(on: bool) -> void:
		var ps := _ps()
		ps.mobile_vfx = on
		ps.save_settings()
		settings_changed.emit()
	)
	vbox.add_child(_mobile_vfx_check)

	# 4) 기본 연출 배속
	var spd_lbl := Label.new()
	spd_lbl.text = "기본 연출 속도"
	spd_lbl.add_theme_color_override("font_color", Color(0.95, 0.86, 0.56))
	vbox.add_child(spd_lbl)

	var spd_row := HBoxContainer.new()
	spd_row.add_theme_constant_override("separation", 8)
	vbox.add_child(spd_row)
	for sp in [1.0, 1.5, 2.0]:
		var btn := Button.new()
		btn.text = "%.1fx" % sp
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 36)
		btn.pressed.connect(func() -> void:
			var ps := _ps()
			ps.anim_speed = sp
			ps.save_settings()
			_refresh_speed_buttons()
			settings_changed.emit()
		)
		spd_row.add_child(btn)
		_speed_btns[sp] = btn

	# 4-b) 화면 흔들림 강도
	var shake_lbl := Label.new()
	shake_lbl.text = "화면 흔들림 강도"
	shake_lbl.add_theme_color_override("font_color", Color(0.95, 0.86, 0.56))
	vbox.add_child(shake_lbl)

	var shake_row := HBoxContainer.new()
	shake_row.add_theme_constant_override("separation", 8)
	vbox.add_child(shake_row)
	for pair in [[0.0, "끄기"], [0.5, "약하게"], [1.0, "기본"]]:
		var sv: float = float(pair[0])
		var stxt: String = str(pair[1])
		var sbtn := Button.new()
		sbtn.text = stxt
		sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sbtn.custom_minimum_size = Vector2(0, 34)
		sbtn.pressed.connect(func() -> void:
			var ps := _ps()
			ps.shake_scale = sv
			ps.save_settings()
			_refresh_shake_buttons()
			settings_changed.emit()
		)
		shake_row.add_child(sbtn)
		_shake_btns[sv] = sbtn

	var sep := HSeparator.new()
	vbox.add_child(sep)

	# 5) 하단 버튼 (전적 초기화 + 닫기)
	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 10)
	vbox.add_child(bottom_row)

	_reset_btn = Button.new()
	_reset_btn.text = "전적 초기화"
	_reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reset_btn.custom_minimum_size = Vector2(0, 40)
	_reset_btn.modulate = Color(1.0, 0.65, 0.60)
	_reset_btn.pressed.connect(_on_reset_pressed)
	bottom_row.add_child(_reset_btn)

	var close_btn := Button.new()
	close_btn.text = "저장 후 닫기"
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn.custom_minimum_size = Vector2(0, 40)
	close_btn.pressed.connect(func() -> void: visible = false)
	bottom_row.add_child(close_btn)


# 대전 중에만 환경 설정 아래에 대전 메뉴를 추가한다.
func add_match_actions(lobby: Callable, new_game: Callable, surrender: Callable) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_content.add_child(row)
	_content.move_child(row, _content.get_child_count() - 3)
	var actions := [lobby, new_game, surrender]
	for i in 3:
		var btn := Button.new()
		btn.text = ["로비", "새 게임", "항복"][i]
		btn.custom_minimum_size.y = 44
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(hide)
		btn.pressed.connect(actions[i])
		row.add_child(btn)
	var surrender_btn := row.get_child(2) as Button
	surrender_btn.modulate = Color(1.0, 0.62, 0.58)
	return surrender_btn


func _sync_from_store() -> void:
	var ps := _ps()
	ps.ensure_loaded()
	_bgm_slider.set_value_no_signal(ps.bgm_volume)
	_sfx_slider.set_value_no_signal(ps.sfx_volume)
	_bgm_val_lbl.text = "%d%%" % int(roundf(ps.bgm_volume * 100.0))
	_sfx_val_lbl.text = "%d%%" % int(roundf(ps.sfx_volume * 100.0))
	_mute_check.set_pressed_no_signal(ps.muted)
	_fullscreen_check.set_pressed_no_signal(ps.fullscreen)
	_reduce_flashes_check.set_pressed_no_signal(ps.reduce_flashes)
	_mobile_vfx_check.set_pressed_no_signal(ps.mobile_vfx)
	_refresh_speed_buttons()
	_refresh_shake_buttons()


func _refresh_speed_buttons() -> void:
	var ps := _ps()
	for sp in _speed_btns.keys():
		var b: Button = _speed_btns[sp]
		b.modulate = Color(1.15, 0.96, 0.52) if is_equal_approx(float(sp), ps.anim_speed) else Color(0.72, 0.72, 0.76)


func _refresh_shake_buttons() -> void:
	var ps := _ps()
	for sv in _shake_btns.keys():
		var b: Button = _shake_btns[sv]
		b.modulate = Color(1.15, 0.96, 0.52) if is_equal_approx(float(sv), ps.shake_scale) else Color(0.72, 0.72, 0.76)


func _on_audio_changed(_val: float) -> void:
	var ps := _ps()
	ps.bgm_volume = _bgm_slider.value
	ps.sfx_volume = _sfx_slider.value
	_bgm_val_lbl.text = "%d%%" % int(roundf(ps.bgm_volume * 100.0))
	_sfx_val_lbl.text = "%d%%" % int(roundf(ps.sfx_volume * 100.0))
	ps.save_settings()
	settings_changed.emit()


func _on_reset_pressed() -> void:
	if not _reset_armed:
		_reset_armed = true
		_reset_btn.text = "정말 초기화? (다시 클릭)"
		_reset_btn.modulate = Color(1.0, 0.30, 0.26)
		return
	var ps := _ps()
	ps.reset_profile()
	_reset_armed = false
	_reset_btn.text = "초기화 완료!"
	_reset_btn.modulate = Color(0.65, 1.0, 0.70)
	profile_reset.emit()
