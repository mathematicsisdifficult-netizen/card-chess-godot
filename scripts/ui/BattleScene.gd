class_name BattleScene
extends Control

const TutorialGuide := preload("res://scripts/core/TutorialGuide.gd")
const TutorialDemoPlayer := preload("res://scripts/core/TutorialDemoPlayer.gd")
const MatchCommandScript := preload("res://scripts/core/MatchCommand.gd")
const NetworkMatchControllerScript := preload("res://scripts/net/NetworkMatchController.gd")
const TargetStepBarScript := preload("res://scripts/ui/TargetStepBar.gd")

## 1단계(하스스톤풍 전장 레이아웃 & 드래그/타겟팅 인터랙션) +
## 2단계(EventQueuePlayer 기반 비동기 순차 연출) 통합 메인 씬.

var engine: GameEngine
var event_player: EventQueuePlayer
var sound_mgr: SoundManager
var vfx_mgr: VfxManager
var _speed_mult: float = 1.0

# UI 레퍼런스
var _board_frame: PanelContainer
var _board_center: CenterContainer
var _board_grid: GridContainer
var _token_layer: Control
var _vfx_layer: Control
var _targeting_arrow: TargetingArrow
var _target_step_bar: Control
var _last_pulsed_turn: int = -1
var _last_pulsed_player: int = -1
var _theme_layer: Control
var _board_split_overlay: Control
var _history_bar: VBoxContainer
var _attack_preview_badge: Label
var _last_attack_dir: Vector2 = Vector2.ZERO
var _last_attack_had_impact: bool = false
var _last_mage_attack_sfx: String = ""
var _combat_text_sequence: int = 0

var _player_hand: HandView
var _opponent_hand: HandView

var _turn_label: Label
var _phase_hint_label: Label
var _p1_score_label: Label # 압축 게이지 왼쪽 "나 X칸"
var _p2_score_label: Label # 압축 게이지 오른쪽 "상대 Y칸"
var _capture_bar: Control # 전체 칸 기준 내 점령 / 미점령 / 상대 점령
var _my_capture: int = 0
var _opp_capture: int = 0
var _preview_panel: CardPreviewPanel
var _right_top_root: Panel
var _right_bottom_root: HBoxContainer
var _action_scroll: ScrollContainer
var _action_title: Label
var _board_hint: Label
var _cancel_target_btn: Button
var _active_box: VBoxContainer
var _end_turn_btn: Button
var _surrender_btn: Button
var _grave_btn: Button
var _settings_modal: SettingsModal

# 드로우 턴 전용 오버레이 & 카드 뭉치 3종
var _draw_overlay: ColorRect
var _draw_piles := {} # { CardData.Category: { "root": Control, "count_lbl": Label, "panel": PanelContainer } }
var _beam_picker_panel: PanelContainer # 태양 사원 턴 시작 광선 행/열 선택 패널

# 오버레이 / 모달 / 배너 전담 컨트롤러 (BattleOverlayController)
var _overlays: Node
# 입력 / 드래그 / 타겟팅 / 액티브 버튼 전담 컨트롤러 (BattleInputController)
var _input_ctrl: Node

# 대전 모드 / 로컬 2P / 튜토리얼 상태
var _match_mode: String = "ai" # "ai" | "local_2p" | "tutorial" | "online_pvp"
var net_ctrl = null
var _net_pending_request: bool = false
var _tutorial_stage_idx: int = 0
var _practice_tip_turn: int = 0
var _practice_last_tip_turn_number: int = -1
var _practice_choice_counts: Dictionary = {}
var _tutorial_step_idx: int = 0
var _tutorial_cleared: bool = false
var _hand_viewer_player: int = 1
var _waiting_hotseat_confirm: bool = false
var _pending_hotseat_switch: bool = false

enum TutorialGate { PASSTHROUGH, ALLOW, WRONG, BUSY }

# 튜토리얼 가이드 / 예시 재생 상태
var _tutorial_solution_cursor: int = 0
var _tutorial_demo_active: bool = false
var _tutorial_wrong_active: bool = false
var _tutorial_wrong_counts: Dictionary = {}
var _tutorial_intro_pending: bool = false
var _tutorial_demo_gen: int = 0
var _demo_layer: Control
var _demo_player: TutorialDemoPlayer
var _demo_event_player: EventQueuePlayer

# 공존 뒤집기 상태
var _flipped_cells := {} # { Vector2i: bool } true면 비우선(뒷면) 카드 표시 중

var _race_modal_backdrop: ColorRect
var _p1_race_pick: String = "slaughter_orc"
var _p2_race_pick: String = "treelord_elf"
var _p1_race_btns := {}
var _p2_race_btns := {}
var _ai_difficulty: String = "normal"
var _ai_diff_btns := {}
var _ai_end_pending := false
var _ai_first_player: String = "player"
var _ai_first_btns := {}
var _race_modal_ai_box: VBoxContainer

# 보드 상태 매핑
var _tiles: Array = [] # 4x4 of BoardTile
var _tokens_by_id := {} # { card_id: BoardToken }
var _last_capture_p1: int = 0
var _last_capture_p2: int = 0
var _last_capture_goal: int = 9

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var sess := load("res://scripts/core/GameSession.gd") as GDScript
	_p1_race_pick = sess.p1_race
	_p2_race_pick = sess.p2_race
	_ai_difficulty = sess.ai_difficulty
	_ai_first_player = sess.ai_first_player
	_match_mode = sess.match_mode
	_tutorial_stage_idx = sess.tutorial_stage_idx
	engine = GameEngine.new()

	event_player = EventQueuePlayer.new()
	add_child(event_player)
	event_player.set_handler(_handle_event)
	event_player.playback_started.connect(_on_playback_started)
	event_player.playback_finished.connect(_on_playback_finished)

	sound_mgr = SoundManager.new()
	sound_mgr.initial_bgm = "battle_%s" % _p1_race_pick
	add_child(sound_mgr)

	_build_battlefield_ui()
	resized.connect(_on_viewport_resized)
	# 레이아웃 계산이 끝난 다음 프레임에 게임 시작
	call_deferred("_start_match")

func _process(_delta: float) -> void:
	if _match_mode == "online_pvp" and net_ctrl != null:
		net_ctrl.poll()

func dispatch_command(cmd: Dictionary) -> Array[GameEvent]:
	if _match_mode == "online_pvp" and net_ctrl != null:
		return net_ctrl.send_local_command(cmd)
	return MatchCommandScript.apply(engine, cmd)

func _exit_tree() -> void:
	CardView._tex_cache.clear()
	if _match_mode == "online_pvp":
		var sess := load("res://scripts/core/GameSession.gd") as GDScript
		if sess.online_transport != null:
			sess.online_transport.close()
			sess.online_transport = null

func _on_viewport_resized() -> void:
	_update_board_tile_sizes()
	_player_hand.layout_cards(0.0)
	_opponent_hand.layout_cards(0.0)
	_sync_token_positions_after_resize()
	call_deferred("_sync_token_positions_after_resize")

func _sync_token_positions_after_resize() -> void:
	for tid in _tokens_by_id.keys():
		var tok: BoardToken = _tokens_by_id[tid]
		if is_instance_valid(tok) and tok.card_data != null:
			tok.global_position = _get_token_slot_global_pos(tok.grid_pos.x, tok.grid_pos.y, tok.card_data.category)
	_sync_board_split_layout()

func _update_board_tile_sizes() -> void:
	if _tiles.is_empty() or _board_grid == null:
		return
	var vp_size := size
	if vp_size.x <= 10.0 or vp_size.y <= 10.0:
		vp_size = get_viewport_rect().size
	# 중앙 보드 영역(0.265~0.79 = 0.525)에 맞춰 타일 폭을 계산한다.
	var avail_w := vp_size.x * 0.525 - 60.0
	# 상단 단계 바(44px) + 여백을 제외. 최소 크기는 BoardToken(92x100) 이상.
	var avail_h := vp_size.y * 0.67 - 100.0
	var tile_h := clampf(floorf(avail_h / float(GameEngine.ROWS)), 104.0, 210.0)
	var tile_w := clampf(floorf(avail_w / float(GameEngine.COLS)), 96.0, 240.0)
	tile_w = minf(tile_w, floorf(tile_h * 1.18))
	tile_h = minf(tile_h, floorf(tile_w * 0.96))
	var t_size := Vector2(tile_w, tile_h)
	for row in _tiles:
		for tile in row:
			if is_instance_valid(tile):
				tile.custom_minimum_size = t_size

func _start_match() -> void:
	_practice_tip_turn = 0
	_practice_last_tip_turn_number = -1
	_practice_choice_counts.clear()
	_ai_end_pending = false
	_cancel_drag()
	_cancel_pending_target()
	if _input_ctrl != null:
		_input_ctrl.selected_token_id = -1
		_rebuild_active_buttons()
	event_player.clear()
	_clear_visuals()
	_tutorial_step_idx = 0
	_tutorial_cleared = false
	_tutorial_solution_cursor = 0
	_tutorial_demo_active = false
	_tutorial_wrong_active = false
	_tutorial_wrong_counts.clear()
	_tutorial_intro_pending = false
	_tutorial_demo_gen += 1
	if _demo_event_player != null:
		_demo_event_player.clear()
	if _demo_player != null:
		_demo_player.cleanup()
	if _demo_layer != null:
		_demo_layer.visible = false
	if _token_layer != null:
		_token_layer.visible = true
	if _player_hand != null:
		_player_hand.visible = true
	if _opponent_hand != null:
		_opponent_hand.visible = true
	_waiting_hotseat_confirm = false
	_pending_hotseat_switch = false
	_net_pending_request = false
	_hand_viewer_player = 1
	_last_pulsed_turn = -1
	_last_pulsed_player = -1
	if _target_step_bar != null:
		_target_step_bar.clear()
	if _preview_panel != null:
		_preview_panel.clear_preview()
	if _overlays != null:
		_overlays.hide_match_modals()
	if _draw_overlay != null:
		_draw_overlay.visible = false
	if _beam_picker_panel != null:
		_beam_picker_panel.visible = false

	var events: Array[GameEvent] = []
	if _match_mode == "tutorial":
		var ts := load("res://scripts/core/TutorialStages.gd") as GDScript
		var st: Dictionary = ts.get_stage(_tutorial_stage_idx)
		_tutorial_intro_pending = TutorialGuide.is_guided_stage(_tutorial_stage_idx)
		_p1_race_pick = str(st["p1_race"])
		_p2_race_pick = str(st["p2_race"])
		if _overlays != null:
			var step_cnt: int = ts.get_step_count(_tutorial_stage_idx)
			var step_data: Dictionary = ts.get_step(_tutorial_stage_idx, _tutorial_step_idx)
			_overlays.show_tutorial_hud(st, _tutorial_step_idx, step_cnt, step_data)
		events = ts.setup_stage(engine, _tutorial_stage_idx)
	elif _match_mode == "online_pvp":
		if _overlays != null:
			_overlays.hide_tutorial_hud()
		var sess := load("res://scripts/core/GameSession.gd") as GDScript
		_hand_viewer_player = sess.online_local_player
		net_ctrl = NetworkMatchControllerScript.new(engine, sess.online_transport, sess.online_local_player)
		net_ctrl.match_initialized.connect(_on_net_match_initialized)
		net_ctrl.remote_events_applied.connect(_on_net_remote_events)
		net_ctrl.desync_detected.connect(_on_net_desync)
		net_ctrl.peer_error.connect(_on_net_peer_error)
		net_ctrl.command_rejected.connect(_on_net_command_rejected)
		net_ctrl.pending_request_changed.connect(_on_net_pending_request_changed)
		net_ctrl.peer_disconnected.connect(_on_net_peer_disconnected)
		if sess.online_transport != null and not sess.online_transport.is_peer_connected():
			call_deferred("_on_net_peer_disconnected", "closed")
		elif sess.online_local_player == 1:
			net_ctrl.host_start_match(_p1_race_pick, _p2_race_pick)
		else:
			if _phase_hint_label != null:
				_phase_hint_label.text = "상대방(호스트)의 대전 시작 데이터를 기다리는 중..."
		return
	else:
		if _overlays != null:
			_overlays.hide_tutorial_hud()
		var sess := load("res://scripts/core/GameSession.gd") as GDScript
		var first_p: int = sess.resolve_first_player(_ai_first_player) if _match_mode == "ai" else 1
		events = engine.start_new_game(_p1_race_pick, _p2_race_pick, first_p)
	if sound_mgr != null:
		sound_mgr.play_race_battle_bgm(_p1_race_pick, 0.35)
	_apply_board_perspective()
	if _turn_label != null:
		var is_my_init_turn := (engine.current_player == _active_human_player())
		_turn_label.text = "턴 %d — %s" % [engine.turn_number, "내 턴" if is_my_init_turn else "상대 턴"]
	var show_coords := (_match_mode != "tutorial")
	for r in GameEngine.ROWS:
		for c in GameEngine.COLS:
			if _tiles.size() > r and _tiles[r].size() > c:
				_tiles[r][c].set_coord_label_visible(show_coords)
	event_player.enqueue(events)

func _clear_visuals() -> void:
	_player_hand.clear_all()
	_opponent_hand.clear_all()
	for tid in _tokens_by_id.keys():
		var tok: BoardToken = _tokens_by_id[tid]
		if is_instance_valid(tok):
			tok.queue_free()
	_tokens_by_id.clear()
	_flipped_cells.clear()
	for r in GameEngine.ROWS:
		for c in GameEngine.COLS:
			var t := get_tile(r, c)
			if t != null:
				t.set_owner_visual(0)
	_clear_tile_targeting()
	if _target_step_bar != null:
		_target_step_bar.clear()

## ---------------- 1단계: 하스스톤풍 전장 UI 구성 ----------------

func _build_battlefield_ui() -> void:
	# 1. 전장 테이블 배경 (선술집 나무/석재 일러스트 + 가독성 비네팅)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.11, 0.09, 0.08)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var bg_tex_path := "res://assets/bg/battlefield_tavern.png"
	if ResourceLoader.exists(bg_tex_path):
		var bg_tex := TextureRect.new()
		bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg_tex.texture = load(bg_tex_path)
		bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_tex.modulate = Color(0.76, 0.72, 0.68, 1.0)
		bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg_tex)

	# 은은한 우측 전장 테이블 매트
	var table_mat := Panel.new()
	table_mat.anchor_left = 0.35
	table_mat.anchor_right = 0.99
	table_mat.anchor_top = 0.02
	table_mat.anchor_bottom = 0.98
	table_mat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat_sb := StyleBoxFlat.new()
	mat_sb.bg_color = Color(0.11, 0.08, 0.07, 0.16)
	mat_sb.border_color = Color(0.56, 0.42, 0.24, 0.65)
	mat_sb.set_border_width_all(3)
	mat_sb.set_corner_radius_all(24)
	table_mat.add_theme_stylebox_override("panel", mat_sb)
	add_child(table_mat)

	# 5) 전장 테이블 2분할 종족 테마 & 구석 프롭 데코 (매트 위에 배치해 가림 없이 선명하게 표시)
	var theme_script := load("res://scripts/ui/BattlefieldThemeLayer.gd") as GDScript
	_theme_layer = theme_script.new()
	add_child(_theme_layer)

	# 상대 손패는 단계 안내 바를 가리지 않도록 우측 조작 영역 위에 둔다.
	_opponent_hand = HandView.new()
	_opponent_hand.is_opponent = true
	_opponent_hand.max_spread_width = 168.0
	_opponent_hand.card_scale = 0.32
	_opponent_hand.arc_height = 3.0
	_opponent_hand.anchor_left = 0.805
	_opponent_hand.anchor_right = 0.985
	_opponent_hand.anchor_top = 0.0
	_opponent_hand.anchor_bottom = 0.12
	_opponent_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_opponent_hand)

	# 3. 화면 중앙 4x4 보드 프레임 (좌측 상세창 / 우측 조작 UI와 분리)
	_board_center = CenterContainer.new()
	_board_center.anchor_left = 0.265
	_board_center.anchor_right = 0.79
	_board_center.anchor_top = 0.012
	_board_center.anchor_bottom = 0.722
	_board_center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_board_center)

	_board_frame = PanelContainer.new()
	var bf_sb := StyleBoxFlat.new()
	bf_sb.bg_color = Color(0.13, 0.10, 0.09)
	bf_sb.border_color = Color(0.58, 0.46, 0.28)
	bf_sb.set_border_width_all(4)
	bf_sb.set_corner_radius_all(14)
	bf_sb.set_content_margin_all(12)
	bf_sb.shadow_color = Color(0, 0, 0, 0.65)
	bf_sb.shadow_size = 16
	_board_frame.add_theme_stylebox_override("panel", bf_sb)
	_board_center.add_child(_board_frame)

	var board_stack := VBoxContainer.new()
	board_stack.add_theme_constant_override("separation", 4)
	_board_frame.add_child(board_stack)

	# 보드 상단 2단계 안내 바 (항상 같은 자리, 상태 변경 시에만 redraw)
	_target_step_bar = TargetStepBarScript.new()
	_target_step_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_hint = Label.new()
	_board_hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_board_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_board_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_board_hint.add_theme_font_size_override("font_size", 17)
	_board_hint.add_theme_color_override("font_color", Color("#ffde92"))
	_target_step_bar.add_child(_board_hint)
	board_stack.add_child(_target_step_bar)

	_board_grid = GridContainer.new()
	_board_grid.columns = GameEngine.COLS
	_board_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board_grid.add_theme_constant_override("h_separation", 8)
	_board_grid.add_theme_constant_override("v_separation", 8)
	board_stack.add_child(_board_grid)

	_tiles.clear()
	for r in GameEngine.ROWS:
		var row_tiles: Array = []
		for c in GameEngine.COLS:
			var tile := BoardTile.new()
			tile.setup(r, c)
			tile.tile_pressed.connect(_on_tile_pressed)
			tile.tile_hovered.connect(_on_tile_hovered)
			_board_grid.add_child(tile)
			row_tiles.append(tile)
		_tiles.append(row_tiles)

	# 3-B. 4x4 보드 2행~3행 가로 분할선 & 상/하 진영 프레임 오버레이
	_board_split_overlay = Control.new()
	_board_split_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board_split_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board_split_overlay.z_index = 20
	_board_split_overlay.draw.connect(_draw_board_split_overlay)
	add_child(_board_split_overlay)
	_board_frame.item_rect_changed.connect(_sync_board_split_layout)
	call_deferred("_update_board_tile_sizes")
	call_deferred("_sync_board_split_layout")

	# 4. 보드 위 기물 레이어 (자유로운 이동/돌진 연출을 위해 보드 위에 별도 레이어 배치)
	_token_layer = Control.new()
	_token_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_token_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_token_layer.z_index = 40
	add_child(_token_layer)

	# 5. 하단 플레이어 핸드 (부채꼴, 중앙 보드 축 0.265~0.79 정렬)
	_player_hand = HandView.new()
	_player_hand.is_opponent = false
	_player_hand.max_spread_width = 520.0
	_player_hand.anchor_left = 0.265
	_player_hand.anchor_right = 0.79
	_player_hand.card_scale = 0.79
	_player_hand.max_angle_deg = 7.0
	_player_hand.arc_height = 4.0
	_player_hand.anchor_top = 0.73
	_player_hand.anchor_bottom = 1.0
	_player_hand.offset_bottom = -6.0
	_player_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_hand.z_index = 80
	_player_hand.card_drag_started.connect(_on_hand_card_drag_started)
	_player_hand.card_hovered.connect(_on_hand_card_hovered)
	add_child(_player_hand)

	# 6. 좌측 팝업 상세창 (클릭 시 표시, 평상시 숨김)
	_build_preview_overlay()

	# 7. 우측 하단 미니멀 HUD + 우측 맨 하단 유틸리티 버튼
	_build_right_controls()

	# 8. 타겟팅 화살표 & VFX 레이어 & 턴 배너
	_targeting_arrow = TargetingArrow.new()
	add_child(_targeting_arrow)

	# 2-A) 턴 히스토리 데이터 백엔드 (상시 바는 숨김, 우측 하단 '로그' 버튼으로 팝업)
	var hist_script := load("res://scripts/ui/TurnHistoryBar.gd") as GDScript
	_history_bar = hist_script.new()
	_history_bar.visible = false
	add_child(_history_bar)
	_history_bar.attach_tooltip_to(self)

	# 4-① 공격 시 예상 피해 미리보기 배지
	_attack_preview_badge = Label.new()
	_attack_preview_badge.visible = false
	_attack_preview_badge.z_index = 440
	_attack_preview_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_attack_preview_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_attack_preview_badge.add_theme_font_size_override("font_size", 13)
	_attack_preview_badge.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	var ap_sb := StyleBoxFlat.new()
	ap_sb.bg_color = Color(0.14, 0.05, 0.05, 0.94)
	ap_sb.border_color = Color(1.0, 0.36, 0.28, 0.96)
	ap_sb.set_border_width_all(2)
	ap_sb.set_corner_radius_all(8)
	ap_sb.set_content_margin_all(6)
	_attack_preview_badge.add_theme_stylebox_override("normal", ap_sb)
	add_child(_attack_preview_badge)

	_vfx_layer = Control.new()
	_vfx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vfx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vfx_layer.z_index = 350
	add_child(_vfx_layer)

	vfx_mgr = VfxManager.new()
	add_child(vfx_mgr)

	_build_race_select_modal()
	_build_beam_picker_ui()
	var ov_script := load("res://scripts/ui/BattleOverlayController.gd") as GDScript
	_overlays = ov_script.new()
	add_child(_overlays)
	_overlays.setup(self)
	_overlays.retry_requested.connect(_start_match)
	_overlays.change_race_requested.connect(_open_race_modal)
	_overlays.lobby_requested.connect(_go_to_lobby)
	_overlays.hotseat_confirmed.connect(_on_hotseat_confirmed)
	_overlays.tutorial_retry_requested.connect(_start_match)
	_overlays.tutorial_next_requested.connect(_on_tutorial_next_stage)
	_overlays.tutorial_replay_requested.connect(func() -> void: _play_tutorial_demo(_tutorial_solution_cursor))
	_overlays.tutorial_demo_skip_requested.connect(_skip_tutorial_demo)
	_overlays.forced_reckoning_confirmed.connect(_on_forced_reckoning_confirmed)
	_overlays.forced_reckoning_cancelled.connect(_on_forced_reckoning_cancelled)

	var in_script := load("res://scripts/ui/BattleInputController.gd") as GDScript
	_input_ctrl = in_script.new()
	add_child(_input_ctrl)
	_input_ctrl.setup(self)

	_demo_layer = Control.new()
	_demo_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_demo_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_demo_layer.z_index = 300
	_demo_layer.visible = false
	add_child(_demo_layer)

	_demo_player = TutorialDemoPlayer.new()
	add_child(_demo_player)
	_demo_player.setup(self, _demo_layer)

	_demo_event_player = EventQueuePlayer.new()
	add_child(_demo_event_player)
	_demo_event_player.set_handler(_demo_player.handle_event)

func _build_preview_overlay() -> void:
	# 좌측 전용: 읽기 전용 상세창이 세로 전체(0.02~0.98)를 꽉 채운다.
	# 실행 버튼은 좌측에 두지 않고 우측 상단 전용 _active_box에서만 제공한다.
	_preview_panel = CardPreviewPanel.new()
	_preview_panel.anchor_left = 0.01
	_preview_panel.anchor_right = 0.255
	_preview_panel.anchor_top = 0.02
	_preview_panel.anchor_bottom = 0.98
	_preview_panel.z_index = 280
	_preview_panel.visible = true
	add_child(_preview_panel)

## 점령 칸수를 한 줄로 압축한 얇은 게이지 (왼쪽 파랑=나 / 오른쪽 빨강=상대).
func _draw_capture_bar() -> void:
	var bar := _capture_bar
	if bar == null:
		return
	var w := bar.size.x
	var h := bar.size.y
	if w < 12.0 or h < 6.0:
		return
	const CELLS := GameEngine.ROWS * GameEngine.COLS
	var step := w / float(CELLS)
	bar.draw_rect(Rect2(0, 0, w, h), Color("#261f1b"))
	for i in CELLS:
		var color := Color("#65646a")
		if i < _my_capture:
			color = Color("#409ef4")
		elif i >= CELLS - _opp_capture:
			color = Color("#e44e44")
		var left := roundf(i * step)
		var right := roundf((i + 1) * step)
		bar.draw_rect(Rect2(left + 1, 1, right - left - 1, h - 2), color)

# 우측 패널은 720p 기준 616px. 화면이 길어져도 각 영역의 비율을 유지한다.
func _rail_slot(node: Control, y: float, height: float) -> void:
	_right_top_root.add_child(node)
	node.anchor_right = 1.0
	node.anchor_top = y / 616.0
	node.anchor_bottom = (y + height) / 616.0
	node.offset_left = 12
	node.offset_right = -12

func _rail_label(y: float, height: float, fs: int, tint: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", fs)
	label.add_theme_color_override("font_color", tint)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rail_slot(label, y, height)
	return label

func _panel_style(bg: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	return style

func _rail_button(title: String, bg: Color, edge: Color, ink: Color, fs: int, height: float) -> Button:
	var btn := Button.new()
	btn.text = title
	btn.custom_minimum_size = Vector2(0, height)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", fs)
	btn.add_theme_color_override("font_color", ink)
	btn.add_theme_color_override("font_hover_color", ink)
	btn.add_theme_color_override("font_pressed_color", ink)
	btn.add_theme_color_override("font_focus_color", ink)
	btn.add_theme_color_override("font_disabled_color", Color("#bcb4aa"))
	btn.add_theme_stylebox_override("normal", _panel_style(bg, edge, 10))
	btn.add_theme_stylebox_override("hover", _panel_style(bg.lightened(0.09), edge.lightened(0.2), 10))
	btn.add_theme_stylebox_override("pressed", _panel_style(bg.darkened(0.16), edge, 10))
	btn.add_theme_stylebox_override("disabled", _panel_style(Color("#322d29"), Color("#645a50"), 10))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return btn

func _build_right_controls() -> void:
	_right_top_root = Panel.new()
	_right_top_root.anchor_left = 0.795
	_right_top_root.anchor_right = 0.988
	_right_top_root.anchor_top = 0.124
	_right_top_root.anchor_bottom = 0.98
	_right_top_root.add_theme_stylebox_override("panel", _panel_style(Color("#1c1411f7"), Color("#967342"), 15))
	add_child(_right_top_root)
	for y in [99, 393, 520]:
		var line := ColorRect.new()
		line.color = Color("#66482f")
		_rail_slot(line, y, 1)

	_turn_label = _rail_label(12, 34, 18, Color("#ffe29c"))
	_action_title = _rail_label(112, 36, 21, Color("#fff2da"))
	_phase_hint_label = _rail_label(148, 49, 14, Color("#cdbb9f"))
	var capture_row := HBoxContainer.new()
	capture_row.add_theme_constant_override("separation", 6)
	_rail_slot(capture_row, 56, 22)
	_p1_score_label = Label.new()
	_p1_score_label.text = "나 0칸"
	_p1_score_label.add_theme_font_size_override("font_size", 14)
	_p1_score_label.add_theme_color_override("font_color", Color(0.62, 0.86, 1.0))
	capture_row.add_child(_p1_score_label)

	_capture_bar = Control.new()
	_capture_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capture_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_capture_bar.custom_minimum_size = Vector2(0, 18)
	_capture_bar.draw.connect(_draw_capture_bar)
	capture_row.add_child(_capture_bar)

	_p2_score_label = Label.new()
	_p2_score_label.text = "상대 0칸"
	_p2_score_label.add_theme_font_size_override("font_size", 14)
	_p2_score_label.add_theme_color_override("font_color", Color(1.0, 0.66, 0.58))
	capture_row.add_child(_p2_score_label)

	# 수용 유닛과 건물의 능력이 함께 표시돼도 턴 종료 위치는 고정한다.
	_action_scroll = ScrollContainer.new()
	_action_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_action_scroll.scroll_deadzone = 10
	_rail_slot(_action_scroll, 203, 182)
	_active_box = VBoxContainer.new()
	_active_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_active_box.add_theme_constant_override("separation", 10)
	_action_scroll.add_child(_active_box)
	_cancel_target_btn = _rail_button("선택 취소", Color("#233d59"), Color("#82bee9"), Color("#e4f5ff"), 20, 67)
	_cancel_target_btn.pressed.connect(_on_target_cancel_requested)
	_cancel_target_btn.hide()
	_rail_slot(_cancel_target_btn, 203, 67)

	_end_turn_btn = _rail_button("턴 종료", Color("#194739"), Color("#73bb8c"), Color("#daffe2"), 21, 70)
	_end_turn_btn.pressed.connect(_on_end_turn_pressed)
	_rail_slot(_end_turn_btn, 422, 70)
	_right_bottom_root = HBoxContainer.new()
	_right_bottom_root.add_theme_constant_override("separation", 6)
	_rail_slot(_right_bottom_root, 544, 54)
	_settings_modal = SettingsModal.new()
	_settings_modal.settings_changed.connect(_apply_profile_settings)
	add_child(_settings_modal)
	_surrender_btn = _settings_modal.add_match_actions(_go_to_lobby, _open_race_modal, _on_surrender_pressed)
	for title in ["묘지", "로그", "설정"]:
		var btn := _rail_button(title, Color("#342821"), Color("#785e42"), Color("#f3dfbf"), 16, 54)
		_right_bottom_root.add_child(btn)
		match title:
			"묘지":
				_grave_btn = btn
				btn.pressed.connect(_open_graveyard_modal)
			"로그":
				btn.pressed.connect(func() -> void: _history_bar.toggle_log_popup())
			"설정":
				btn.pressed.connect(_settings_modal.open_modal)
	_apply_profile_settings()
	_build_draw_turn_overlay()

func _sync_action_panel() -> void:
	if _input_ctrl == null:
		return
	var spec: Dictionary = _input_ctrl.get_pending_target_spec()
	var pending := not spec.is_empty()
	var can_play := _can_player_interact() and engine.phase == GameEngine.Phase.PLAY and not engine.has_pending_turn_start_beams()
	_end_turn_btn.disabled = not can_play or pending
	_cancel_target_btn.visible = pending
	_action_scroll.visible = not pending and _active_box.visible and not event_player.is_playing and not _net_pending_request
	var found := engine.find_card_on_board(_input_ctrl.selected_token_id) if _input_ctrl.selected_token_id > 0 else {}
	var card: CardData = spec.get("card", found.get("card"))
	_action_title.text = card.name if card != null else ("내 행동" if can_play else "전투 진행")
	if pending:
		var aid := str(spec.get("active_id", ""))
		var skill := ""
		for button in _active_box.get_children():
			if button.get_meta("ability", "") == aid and not aid.is_empty():
				skill = button.get_meta("title", "")
		_cancel_target_btn.text = skill + "  ·  선택 취소" if not skill.is_empty() and skill.length() <= 8 else "선택 취소"
		var steps: Array = spec.get("steps_data", [])
		var idx := int(spec.get("step", 1)) - 1
		var target := str(steps[idx].get("label", "대상")) if idx >= 0 and idx < steps.size() else "대상"
		_phase_hint_label.text = "끌어올 적을 선택하세요" if aid == "hook_grab" and idx == 0 else "%s 선택" % target
	elif can_play and not engine.forced_reckoning_final_turn and not engine.exhaustion_final_turn:
		if card == null:
			_phase_hint_label.text = "카드나 기물을 선택하세요"
		elif _active_box.visible:
			_phase_hint_label.text = "사용할 행동을 선택하세요"
		else:
			_phase_hint_label.text = "사용할 능력이 없습니다"
	elif not can_play and not engine.is_game_over and not event_player.is_playing and not _net_pending_request and engine.current_player != _active_human_player():
		_phase_hint_label.text = "상대가 행동하고 있습니다"
	_board_hint.visible = not pending
	_board_hint.text = card.name + "  ·  능력 선택" if card != null and _active_box.visible else _turn_label.text

func _build_draw_turn_overlay() -> void:
	_draw_overlay = ColorRect.new()
	_draw_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw_overlay.color = Color(0.03, 0.02, 0.02, 0.74)
	_draw_overlay.z_index = 460
	_draw_overlay.mouse_filter = Control.MOUSE_FILTER_STOP # 화면 전체 가리고 카드 뭉치만 선택 가능
	_draw_overlay.visible = false
	add_child(_draw_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw_overlay.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 18)
	center.add_child(vbox)

	var title := Label.new()
	title.text = "드로우 턴"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44))
	title.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.95))
	title.add_theme_constant_override("outline_size", 8)
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "뽑을 카드 뭉치를 선택하세요"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.92, 0.88, 0.78))
	vbox.add_child(sub)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 42)
	vbox.add_child(row)

	var pile_specs := [
		{"cat": CardData.Category.UNIT, "label": "유닛", "color": Color(0.94, 0.62, 0.24)},
		{"cat": CardData.Category.BUILDING, "label": "건물", "color": Color(0.46, 0.84, 0.50)},
		{"cat": CardData.Category.MAGIC, "label": "마법", "color": Color(0.56, 0.74, 1.0)},
	]
	var back_tex := CardView._load_tex(CardView.CARD_BACK_ART)

	for sp in pile_specs:
		var cat: CardData.Category = sp["cat"]
		var rim_col: Color = sp["color"]
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(170, 246)
		slot.pivot_offset = Vector2(85, 123)
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.add_child(slot)

		# 뒤쪽에 겹쳐 쌓인 카드 뭉치 입체 레이어 2장
		for layer_idx in [2, 1]:
			var stack_bg := Panel.new()
			stack_bg.position = Vector2(layer_idx * 5, layer_idx * 5)
			stack_bg.size = Vector2(160, 232)
			stack_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var s_sb := StyleBoxFlat.new()
			s_sb.bg_color = Color(0.16, 0.12, 0.14)
			s_sb.border_color = Color(0.54, 0.42, 0.24)
			s_sb.set_border_width_all(2)
			s_sb.set_corner_radius_all(12)
			stack_bg.add_theme_stylebox_override("panel", s_sb)
			slot.add_child(stack_bg)

		# 최상단 카드 뒷면 패널
		var top_panel := PanelContainer.new()
		top_panel.position = Vector2.ZERO
		top_panel.size = Vector2(160, 232)
		top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t_sb := StyleBoxFlat.new()
		t_sb.bg_color = Color(0.20, 0.14, 0.18)
		t_sb.border_color = rim_col
		t_sb.set_border_width_all(4)
		t_sb.set_corner_radius_all(12)
		t_sb.shadow_color = Color(0, 0, 0, 0.65)
		t_sb.shadow_size = 12
		top_panel.add_theme_stylebox_override("panel", t_sb)
		slot.add_child(top_panel)

		var tex_rect := TextureRect.new()
		tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if back_tex != null:
			tex_rect.texture = back_tex
		top_panel.add_child(tex_rect)

		# 종류 리본 (유닛 / 건물 / 마법)
		var type_lbl := Label.new()
		type_lbl.position = Vector2(16, 22)
		type_lbl.custom_minimum_size = Vector2(128, 36)
		type_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		type_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		type_lbl.text = str(sp["label"])
		type_lbl.add_theme_font_size_override("font_size", 22)
		type_lbl.add_theme_color_override("font_color", Color.WHITE)
		type_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.04, 0.95))
		type_lbl.add_theme_constant_override("outline_size", 5)
		type_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lbl_sb := StyleBoxFlat.new()
		lbl_sb.bg_color = Color(0.08, 0.06, 0.06, 0.84)
		lbl_sb.border_color = rim_col
		lbl_sb.set_border_width_all(2)
		lbl_sb.set_corner_radius_all(8)
		type_lbl.add_theme_stylebox_override("normal", lbl_sb)
		slot.add_child(type_lbl)

		# 남은 장수 배지
		var count_lbl := Label.new()
		count_lbl.position = Vector2(22, 174)
		count_lbl.custom_minimum_size = Vector2(116, 34)
		count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		count_lbl.text = "남은 0장"
		count_lbl.add_theme_font_size_override("font_size", 16)
		count_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
		count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cnt_sb := StyleBoxFlat.new()
		cnt_sb.bg_color = Color(0.08, 0.06, 0.06, 0.86)
		cnt_sb.border_color = Color(0.86, 0.72, 0.36)
		cnt_sb.set_border_width_all(2)
		cnt_sb.set_corner_radius_all(10)
		count_lbl.add_theme_stylebox_override("normal", cnt_sb)
		slot.add_child(count_lbl)

		slot.mouse_entered.connect(func() -> void:
			if engine.get_deck_count(1, cat) > 0:
				var tw := slot.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_property(slot, "scale", Vector2(1.08, 1.08), 0.14)
		)
		slot.mouse_exited.connect(func() -> void:
			var tw := slot.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(slot, "scale", Vector2.ONE, 0.14)
		)
		slot.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_on_draw_pile_clicked(cat)
		)

		_draw_piles[cat] = {"root": slot, "count_lbl": count_lbl, "panel": top_panel}

## ---------------- 드래그 앤 드롭 & 타겟팅 화살표 인터랙션 ----------------

func _is_board_flipped() -> bool:
	return _hand_viewer_player == 2

func grid_to_view(r: int, c: int) -> Vector2i:
	if _is_board_flipped():
		return Vector2i(GameEngine.ROWS - 1 - r, GameEngine.COLS - 1 - c)
	return Vector2i(r, c)

func view_to_grid(vr: int, vc: int) -> Vector2i:
	if _is_board_flipped():
		return Vector2i(GameEngine.ROWS - 1 - vr, GameEngine.COLS - 1 - vc)
	return Vector2i(vr, vc)

func get_tile(r: int, c: int) -> BoardTile:
	var vp := grid_to_view(r, c)
	if _tiles.size() > vp.x and _tiles[vp.x].size() > vp.y:
		return _tiles[vp.x][vp.y]
	return null

func _apply_board_perspective() -> void:
	for vr in _tiles.size():
		for vc in _tiles[vr].size():
			var logical := view_to_grid(vr, vc)
			_tiles[vr][vc].setup(logical.x, logical.y)
	var my_race := _p2_race_pick if _is_board_flipped() else _p1_race_pick
	var opp_race := _p1_race_pick if _is_board_flipped() else _p2_race_pick
	_apply_board_race_themes(my_race, opp_race)
	_sync_tile_owners()
	_refresh_score_hud(_last_capture_p1, _last_capture_p2, _last_capture_goal)

func _refresh_score_hud(p1_score: int, p2_score: int, goal: int) -> void:
	_last_capture_p1 = p1_score
	_last_capture_p2 = p2_score
	_last_capture_goal = goal
	var my_score := p2_score if _is_board_flipped() else p1_score
	var opp_score := p1_score if _is_board_flipped() else p2_score
	_my_capture = my_score
	_opp_capture = opp_score
	if _p1_score_label != null:
		_p1_score_label.text = "나 %d칸" % my_score
	if _p2_score_label != null:
		_p2_score_label.text = "상대 %d칸" % opp_score
	if _capture_bar != null:
		_capture_bar.queue_redraw()

func _active_human_player() -> int:
	if _match_mode == "local_2p":
		return engine.current_player
	if _match_mode == "online_pvp":
		var sess := load("res://scripts/core/GameSession.gd") as GDScript
		return sess.online_local_player
	return 1

func _hand_view_for(p: int) -> HandView:
	return _player_hand if p == _hand_viewer_player else _opponent_hand

func _rebuild_hands_for_perspective(viewer_player: int) -> void:
	_hand_viewer_player = viewer_player
	_player_hand.clear_all()
	_opponent_hand.clear_all()
	var my_pos := Vector2(size.x * 0.5, size.y * 0.72)
	var opp_pos := Vector2(size.x * 0.5, 40.0)
	for cd in engine.hands[viewer_player]:
		_player_hand.add_card_animated(cd, my_pos)
	for cd in engine.hands[3 - viewer_player]:
		_opponent_hand.add_card_animated(cd, opp_pos)
	_player_hand.layout_cards(0.0)
	_opponent_hand.layout_cards(0.0)

func _on_hotseat_confirmed() -> void:
	_waiting_hotseat_confirm = false
	_rebuild_hands_for_perspective(engine.current_player)
	_apply_board_perspective()
	if _turn_label != null:
		var is_my_init_turn := (engine.current_player == _active_human_player())
		_turn_label.text = "턴 %d — %s" % [engine.turn_number, "내 턴" if is_my_init_turn else "상대 턴"]
	_sync_all_board_visuals()
	_refresh_controls_state()

func _on_tutorial_next_stage() -> void:
	var ts := load("res://scripts/core/TutorialStages.gd") as GDScript
	if _tutorial_stage_idx + 1 < ts.get_stage_count():
		_tutorial_stage_idx += 1
		var sess := load("res://scripts/core/GameSession.gd") as GDScript
		sess.tutorial_stage_idx = _tutorial_stage_idx
		_start_match()
	else:
		_go_to_lobby()

func _can_player_interact() -> bool:
	if event_player.is_playing or engine.is_game_over or _waiting_hotseat_confirm or _tutorial_cleared:
		return false
	if _net_pending_request:
		return false
	if _tutorial_demo_active or _tutorial_wrong_active:
		return false
	return engine.current_player == _active_human_player()

func try_tutorial_action(action: Dictionary) -> TutorialGate:
	if _match_mode != "tutorial":
		return TutorialGate.PASSTHROUGH
	if not TutorialGuide.is_guided_stage(_tutorial_stage_idx):
		return TutorialGate.PASSTHROUGH
	if _tutorial_demo_active or _tutorial_wrong_active:
		return TutorialGate.BUSY
	if TutorialGuide.action_matches(engine, _tutorial_stage_idx, _tutorial_step_idx, _tutorial_solution_cursor, action):
		_tutorial_solution_cursor += 1
		if _overlays != null:
			_overlays.hide_tutorial_wrong_marker()
		return TutorialGate.ALLOW
	_handle_tutorial_wrong(action)
	return TutorialGate.WRONG

func _handle_tutorial_wrong(action: Dictionary, rule_message: String = "") -> void:
	if _tutorial_wrong_active or _tutorial_demo_active:
		return
	_tutorial_demo_gen += 1
	var my_gen := _tutorial_demo_gen
	_cancel_drag()
	_cancel_pending_target()
	_tutorial_wrong_active = true
	_refresh_controls_state()

	var marker_pos: Vector2 = _overlays.get_tutorial_hud_center_global() if _overlays != null else Vector2(640, 120)
	var to_v: Variant = action.get("to", Vector2i(-1, -1))
	var to_cell: Vector2i = TutorialGuide._to_vec2i(to_v)
	if to_cell.x >= 0 and to_cell.x < GameEngine.ROWS and to_cell.y >= 0 and to_cell.y < GameEngine.COLS:
		var to_tile := get_tile(to_cell.x, to_cell.y)
		if to_tile != null:
			marker_pos = to_tile.get_center_global()

	var wrong_key := "%d:%d" % [_tutorial_stage_idx, _tutorial_step_idx]
	var wrong_count := int(_tutorial_wrong_counts.get(wrong_key, 0)) + 1
	_tutorial_wrong_counts[wrong_key] = wrong_count
	var msg := TutorialGuide.wrong_message(_tutorial_stage_idx, _tutorial_step_idx, _tutorial_solution_cursor, action, rule_message) if wrong_count <= 2 else ""
	if _overlays != null:
		_overlays.show_tutorial_wrong_marker(marker_pos, msg)
	if wrong_count == 2:
		_refresh_tutorial_focus()
	if sound_mgr != null:
		sound_mgr.play_sfx("shield_block", 0.02, -4.0)

	await get_tree().create_timer(_dur(2.0)).timeout
	if my_gen != _tutorial_demo_gen:
		return
	_tutorial_wrong_active = false
	if _overlays != null:
		_overlays.hide_tutorial_wrong_marker()
	if wrong_count >= 3:
		_play_tutorial_demo(_tutorial_solution_cursor)

func _handle_tutorial_wrong_current(rule_message: String = "") -> void:
	_handle_tutorial_wrong({"kind": "invalid"}, rule_message)

func _play_tutorial_demo(from_cursor: int = 0) -> void:
	if _match_mode != "tutorial" or _tutorial_cleared or _tutorial_demo_active:
		return
	if not TutorialGuide.is_guided_stage(_tutorial_stage_idx):
		return
	var demo_engine := TutorialGuide.build_demo_engine(_tutorial_stage_idx, _tutorial_step_idx, from_cursor)
	var actions := TutorialGuide.remaining_actions(_tutorial_stage_idx, _tutorial_step_idx, from_cursor)
	if actions.is_empty():
		_refresh_tutorial_focus()
		_refresh_controls_state()
		return

	_tutorial_demo_gen += 1
	var my_gen := _tutorial_demo_gen
	_tutorial_demo_active = true
	if _overlays != null:
		_overlays.set_tutorial_demo_skip_visible(true)
	_refresh_controls_state()

	if _demo_event_player != null:
		_demo_event_player.clear()
	if _demo_player != null:
		_demo_player.prepare(demo_engine)
	if _token_layer != null:
		_token_layer.visible = false
	if _player_hand != null:
		_player_hand.visible = false
	if _opponent_hand != null:
		_opponent_hand.visible = false
	if _demo_layer != null:
		_demo_layer.visible = true

	for i in range(from_cursor, from_cursor + actions.size()):
		if my_gen != _tutorial_demo_gen:
			return
		var cues := TutorialGuide.get_demo_cues_for_cursor(_tutorial_stage_idx, _tutorial_step_idx, i)
		for cue in cues:
			if my_gen != _tutorial_demo_gen or _match_mode != "tutorial" or _tutorial_cleared:
				return
			_apply_tutorial_demo_cue(cue)
			await get_tree().create_timer(_dur(1.3)).timeout
			if my_gen != _tutorial_demo_gen:
				return

		if my_gen != _tutorial_demo_gen or _match_mode != "tutorial" or _tutorial_cleared:
			return

		if _demo_player != null:
			_demo_player.clear_lifts()
		var evs := TutorialGuide.apply_action(demo_engine, actions[i - from_cursor])
		if not evs.is_empty() and _demo_event_player != null:
			_demo_event_player.enqueue(evs)
			if _demo_event_player.is_playing:
				await _demo_event_player.playback_finished
			if my_gen != _tutorial_demo_gen:
				return
			await get_tree().create_timer(_dur(0.20)).timeout
			if my_gen != _tutorial_demo_gen:
				return

	if my_gen != _tutorial_demo_gen:
		return
	if _demo_event_player != null:
		_demo_event_player.clear()
	if _demo_player != null:
		_demo_player.cleanup()

	if _demo_layer != null:
		_demo_layer.visible = false
	if _token_layer != null:
		_token_layer.visible = true
	if _player_hand != null:
		_player_hand.visible = true
	if _opponent_hand != null:
		_opponent_hand.visible = true

	_clear_tile_targeting()
	if _overlays != null:
		_overlays.hide_tutorial_demo_banner()
		_overlays.set_tutorial_demo_skip_visible(false)
	_tutorial_demo_active = false
	_refresh_tutorial_focus()
	_refresh_controls_state()


func _skip_tutorial_demo() -> void:
	if not _tutorial_demo_active:
		return
	_tutorial_demo_gen += 1
	if _demo_event_player != null:
		_demo_event_player.clear()
	if _demo_player != null:
		_demo_player.cleanup()
	if _demo_layer != null:
		_demo_layer.visible = false
	if _token_layer != null:
		_token_layer.visible = true
	if _player_hand != null:
		_player_hand.visible = true
	if _opponent_hand != null:
		_opponent_hand.visible = true
	_clear_tile_targeting()
	if _overlays != null:
		_overlays.hide_tutorial_demo_banner()
		_overlays.set_tutorial_demo_skip_visible(false)
	_tutorial_demo_active = false
	_refresh_tutorial_focus()
	_refresh_controls_state()

func _apply_tutorial_demo_cue(cue: Dictionary) -> void:
	var cue_type := str(cue.get("cue", ""))
	var txt := str(cue.get("text", ""))
	if txt != "" and _overlays != null:
		_overlays.show_tutorial_demo_banner(txt)

	match cue_type:
		"cells":
			var cells: Array = cue.get("cells", [])
			var is_red := str(cue.get("color", "green")) in ["red", "orange"]
			var h: int = BoardTile.Highlight.ATTACK if is_red else BoardTile.Highlight.MOVE
			for r in GameEngine.ROWS:
				for c in GameEngine.COLS:
					var tile := get_tile(r, c)
					if tile != null:
						var pos := Vector2i(r, c)
						tile.set_highlight(h if cells.has(pos) else BoardTile.Highlight.NONE)
						tile.set_role_ring("", 0)
		"token":
			var cid := str(cue.get("card_id", ""))
			var from_pos := TutorialGuide._to_vec2i(cue.get("from", Vector2i(-1, -1)))
			if _demo_player != null:
				_demo_player.pulse_token(cid, from_pos)
		"hand":
			var cid := str(cue.get("card_id", ""))
			if _demo_player != null:
				_demo_player.pulse_hand(cid)
		"pile":
			var cat := TutorialGuide.category_from_string(str(cue.get("category", "unit")))
			if _demo_player != null:
				_demo_player.pulse_pile(cat)
		"chip":
			if _overlays != null:
				_overlays.pulse_tutorial_action(int(cue.get("index", 0)))
		"button":
			if _overlays != null:
				_overlays.pulse_tutorial_button(str(cue.get("which", "")))
		"pips":
			var pips: Array = cue.get("pips", ["move", "attack"])
			for tid in _tokens_by_id.keys():
				var tok: BoardToken = _tokens_by_id[tid]
				if is_instance_valid(tok) and tok.card_data != null and tok.card_data.owner == _active_human_player():
					tok.set_tutorial_pip_highlight(pips)

func _on_draw_pile_clicked(cat: CardData.Category) -> void:
	if not _can_player_interact() or engine.phase != GameEngine.Phase.DRAW:
		return
	var cat_str := "unit"
	if cat == CardData.Category.BUILDING:
		cat_str = "building"
	elif cat == CardData.Category.MAGIC:
		cat_str = "magic"
	var gate := try_tutorial_action({"kind": "draw", "category": cat_str})
	if gate == TutorialGate.WRONG or gate == TutorialGate.BUSY:
		return
	var ap := _active_human_player()
	if engine.get_deck_count(ap, cat) <= 0:
		_show_warning_notice("주의!: %s 카드 뭉치가 비어 있습니다. 다른 뭉치를 선택하세요." % CardData.CATEGORY_LABEL[cat])
		return
	if _draw_overlay != null:
		_draw_overlay.visible = false
	if _beam_picker_panel != null:
		_beam_picker_panel.visible = false
	var events := dispatch_command(MatchCommandScript.make_draw(ap, cat))
	event_player.enqueue(events)

func _on_end_turn_pressed() -> void:
	if _end_turn_btn.disabled or _input_ctrl.is_pending_target():
		return
	if not _can_player_interact() or engine.phase != GameEngine.Phase.PLAY:
		return
	var end_kind := "end_turn_intent" if engine.can_request_forced_reckoning() else "end_turn"
	var gate := try_tutorial_action({"kind": end_kind})
	if gate == TutorialGate.WRONG or gate == TutorialGate.BUSY:
		return
	if engine.can_request_forced_reckoning() and _overlays != null:
		_overlays.show_forced_reckoning_confirm()
		return
	_execute_end_turn()

func _on_forced_reckoning_confirmed() -> void:
	var gate := try_tutorial_action({"kind": "confirm_reckoning"})
	if gate == TutorialGate.WRONG or gate == TutorialGate.BUSY:
		return
	_execute_end_turn()

func _on_forced_reckoning_cancelled() -> void:
	if _match_mode == "tutorial" and TutorialGuide.is_guided_stage(_tutorial_stage_idx):
		_tutorial_solution_cursor = maxi(0, _tutorial_solution_cursor - 1)
		_handle_tutorial_wrong({"kind": "confirm_reckoning_cancel"})

func _execute_end_turn() -> void:
	if not _can_player_interact() or engine.phase != GameEngine.Phase.PLAY:
		return
	sound_mgr.stop_sfx("rail_rumble")
	_cancel_pending_target()
	_cancel_drag()
	if _input_ctrl != null:
		_input_ctrl.selected_token_id = -1
		_rebuild_active_buttons()
	var events := dispatch_command(MatchCommandScript.make_end_turn(_active_human_player()))
	if _match_mode == "local_2p":
		if not engine.is_game_over:
			_pending_hotseat_switch = true
	event_player.enqueue(events)

func _on_surrender_pressed() -> void:
	if engine.is_game_over or event_player.is_playing or _waiting_hotseat_confirm:
		return
	_cancel_pending_target()
	_cancel_drag()
	var events := dispatch_command(MatchCommandScript.make_surrender(_active_human_player()))
	event_player.enqueue(events)

func _apply_profile_settings() -> void:
	var ps := load("res://scripts/core/ProfileStore.gd") as GDScript
	ps.ensure_loaded()
	_speed_mult = ps.anim_speed
	FloatingText.speed_scale = _speed_mult
	if vfx_mgr != null:
		vfx_mgr.set_speed_scale(_speed_mult)
		vfx_mgr.set_shake_scale(ps.shake_scale)
		vfx_mgr.flash_scale = 0.0 if ps.reduce_flashes else 0.45
		vfx_mgr.mobile_vfx = ps.mobile_vfx
	if sound_mgr != null:
		sound_mgr.apply_audio_settings(ps.bgm_volume, ps.sfx_volume, ps.muted)

func _dur(base_sec: float) -> float:
	return base_sec / _speed_mult

func _spawn_combat_result(center: Vector2, text: String, tint: Color, font_size: int, lane: int) -> void:
	_combat_text_sequence += 1
	var offset := Vector2(-38, lane - 18)
	offset.x += 18 if _combat_text_sequence % 2 == 0 else -18
	FloatingText.spawn(_vfx_layer, center + offset, text, tint, font_size, 0.5, _combat_text_sequence % 2 == 0)

func _on_hand_card_hovered(card_view: CardView, is_hovering: bool) -> void:
	if _preview_panel == null:
		return
	if _input_ctrl != null and (_input_ctrl._drag_mode != _input_ctrl.DragMode.NONE or _input_ctrl.is_pending_target()):
		return
	if is_hovering and is_instance_valid(card_view) and card_view.card_data != null:
		_preview_panel.show_card(card_view.card_data, false)
	elif not is_hovering:
		_restore_or_clear_preview()

func _on_hand_card_drag_started(card_view: CardView) -> void:
	if _input_ctrl != null:
		_input_ctrl.on_hand_card_drag_started(card_view)

func _on_tile_pressed(cell: Vector2i) -> void:
	if _input_ctrl != null:
		_input_ctrl.on_tile_pressed(cell)

func _on_tile_hovered(cell: Vector2i, is_hovering: bool) -> void:
	if _input_ctrl != null:
		_input_ctrl.on_tile_hovered(cell, is_hovering)

func _on_token_drag_started(token: BoardToken) -> void:
	if _input_ctrl != null:
		_input_ctrl.on_token_drag_started(token)

func _input(event: InputEvent) -> void:
	if _settings_modal != null and _settings_modal.visible:
		return
	if _input_ctrl != null:
		_input_ctrl.handle_input(event)

func _cancel_drag() -> void:
	if _input_ctrl != null:
		_input_ctrl.cancel_drag()

func _cancel_pending_target() -> void:
	if _input_ctrl != null:
		_input_ctrl.cancel_pending_target()

## ---------------- 2단계: 비동기 이벤트 큐 연출 핸들러 ----------------

func _on_playback_started() -> void:
	_refresh_controls_state()

func _on_playback_finished() -> void:
	_sync_all_board_visuals()
	var sess := load("res://scripts/core/GameSession.gd") as GDScript
	# 양쪽 턴 종료를 한 큐에 넣으면 상대 행동 중에도 다음 턴 수치가 보인다.
	if engine.current_player == 2 and not engine.is_game_over:
		if _match_mode == "tutorial":
			event_player.enqueue(engine.end_turn())
			return
		if _match_mode == "ai":
			if not _ai_end_pending:
				var actions := AIPlayer.run_actions(engine, 2, _ai_difficulty)
				if not actions.is_empty():
					_ai_end_pending = not engine.is_game_over
					event_player.enqueue(actions)
					return
			_ai_end_pending = false
			event_player.enqueue(engine.end_turn())
			return
	if _match_mode == "tutorial" and not _tutorial_cleared:
		var ts := load("res://scripts/core/TutorialStages.gd") as GDScript
		var guided := TutorialGuide.is_guided_stage(_tutorial_stage_idx)
		if guided and _tutorial_intro_pending:
			_tutorial_intro_pending = false
			_play_tutorial_demo(0)
			return
		var step_cnt: int = ts.get_step_count(_tutorial_stage_idx)
		while _tutorial_step_idx < step_cnt and (
			TutorialGuide.is_route_complete(_tutorial_stage_idx, _tutorial_step_idx, _tutorial_solution_cursor, engine) if guided
			else ts.check_step_completed(engine, _tutorial_stage_idx, _tutorial_step_idx)
		):
			if _tutorial_step_idx + 1 < step_cnt:
				_tutorial_step_idx += 1
				_tutorial_solution_cursor = 0
				var st_step: Dictionary = ts.get_stage(_tutorial_stage_idx)
				var step_data: Dictionary = ts.get_step(_tutorial_stage_idx, _tutorial_step_idx)
				if _overlays != null:
					_overlays.show_tutorial_hud(st_step, _tutorial_step_idx, step_cnt, step_data)
				if guided:
					_play_tutorial_demo(0)
					return
			else:
				_tutorial_cleared = true
				var st: Dictionary = ts.get_stage(_tutorial_stage_idx)
				var ps := load("res://scripts/core/ProfileStore.gd") as GDScript
				ps.mark_tutorial_completed(str(st["id"]))
				sound_mgr.play_sfx("victory", 0.0)
				if _overlays != null:
					_overlays.show_tutorial_clear(st, _tutorial_stage_idx + 1 < ts.get_stage_count())
				_refresh_controls_state()
				return
		_refresh_tutorial_focus()
	if sess.tutorial_practice and _match_mode == "ai" and engine.current_player == 1 and not engine.is_game_over and engine.turn_number != _practice_last_tip_turn_number:
		_practice_last_tip_turn_number = engine.turn_number
		if _practice_tip_turn < 3:
			if _overlays != null:
				_overlays.show_practice_tip(_practice_tip_turn)
			_practice_tip_turn += 1
		elif _overlays != null:
			_overlays.hide_tutorial_hud()
	if _pending_hotseat_switch and _match_mode == "local_2p" and not engine.is_game_over:
		_pending_hotseat_switch = false
		_waiting_hotseat_confirm = true
		var db := load("res://scripts/core/CardDatabase.gd") as GDScript
		var next_race: String = engine.races.get(engine.current_player, _p1_race_pick)
		if _overlays != null:
			_overlays.show_hotseat_curtain(engine.current_player, db.get_race_label(next_race), engine.turn_number)
	_refresh_controls_state()

func _handle_event(ev: GameEvent) -> void:
	if _match_mode == "ai" and bool((load("res://scripts/core/GameSession.gd") as GDScript).tutorial_practice):
		var actor := int(ev.payload.get("player", 0))
		if ev.type == GameEvent.Type.ATTACK:
			actor = int((ev.payload.get("attacker") as CardData).owner) if ev.payload.get("attacker") is CardData else actor
		if actor == 1 and ev.type in [GameEvent.Type.MOVE, GameEvent.Type.ATTACK, GameEvent.Type.SPELL_CAST, GameEvent.Type.PROMOTE, GameEvent.Type.GROW, GameEvent.Type.BUFF]:
			var choice_key := str(ev.type)
			_practice_choice_counts[choice_key] = int(_practice_choice_counts.get(choice_key, 0)) + 1
	if ev.display_card != null:
		var token: BoardToken = _tokens_by_id.get(ev.display_card.id)
		if is_instance_valid(token):
			token.card_data = ev.display_card
	match ev.type:
		GameEvent.Type.GAME_START:
			var db := load("res://scripts/core/CardDatabase.gd") as GDScript
			var r1_id := str(ev.payload.get("p1_race", "slaughter_orc"))
			var r2_id := str(ev.payload.get("p2_race", "treelord_elf"))
			var my_r := r2_id if _is_board_flipped() else r1_id
			var opp_r := r1_id if _is_board_flipped() else r2_id
			_apply_board_race_themes(my_r, opp_r)
			if _overlays != null:
				_overlays.hide_final_turn_banner()
			if _history_bar != null:
				_history_bar.clear_history()
			var r1: String = db.get_race_label(r1_id)
			var r2: String = db.get_race_label(r2_id)
			sound_mgr.play_sfx("turn_start", 0.02)
			if _match_mode != "tutorial":
				await _show_vs_intro(r1, r2)

		GameEvent.Type.TURN_START:
			sound_mgr.stop_sfx("rail_rumble")
			var p: int = ev.payload["player"]
			var t: int = ev.payload["turn"]
			# 천둥 잔여 횟수, 이동 불가 등 별도 이벤트가 없는 변화도 배너 전에 반영한다.
			if t == engine.turn_number and p == engine.current_player:
				_sync_all_board_visuals()
			var is_my_turn := (p == _active_human_player())
			var turn_owner_txt := "P1 턴" if p == 1 else "P2 턴"
			if _match_mode != "local_2p":
				if is_my_turn:
					turn_owner_txt = "내 턴"
				elif _match_mode == "online_pvp":
					turn_owner_txt = "상대 턴"
				else:
					turn_owner_txt = "상대 턴 (AI)"
			_turn_label.text = "턴 %d — %s" % [t, turn_owner_txt]
			if _history_bar != null:
				_history_bar.start_turn(t, p)
			if is_my_turn or _match_mode == "local_2p":
				sound_mgr.play_sfx("turn_start", 0.03)
			else:
				sound_mgr.play_sfx("turn_start", 0.0, -3.0, 0.75)
			if _match_mode != "tutorial":
				var banner_txt := ("플레이어 %d 턴!" % p) if _match_mode == "local_2p" else ("내 턴!" if is_my_turn else "상대 턴")
				await _show_banner(banner_txt, _dur(0.50))
			if bool(ev.payload.get("forced_reckoning_final_turn", false)) and _overlays != null:
				var sc := engine.get_capture_scores()
				_overlays.show_final_turn_banner(sc[1], sc[2])
				if _match_mode == "local_2p" or is_my_turn:
					await _show_banner("이번 턴이 마지막 턴입니다.\n종료 시 점령칸 수로 승패가 판정됩니다.", _dur(1.2))

		GameEvent.Type.PHASE_CHANGE:
			_refresh_controls_state()

		GameEvent.Type.DRAW_CARD:
			var p: int = ev.payload["player"]
			var card: CardData = ev.payload["card"]
			var is_init: bool = ev.payload.get("initial", false)
			var is_viewer := (p == _hand_viewer_player)
			var spawn_pos := Vector2(size.x * 0.5, size.y * 0.45) if is_viewer else Vector2(size.x * 0.85, 40)
			if is_viewer and _draw_piles.has(card.category):
				var pile_root: Control = _draw_piles[card.category]["root"]
				spawn_pos = pile_root.global_position
			sound_mgr.play_sfx("card_draw", 0.08, -2.0 if is_init else 0.0)
			_hand_view_for(p).add_card_animated(card, spawn_pos)
			_update_deck_counts()
			await get_tree().create_timer(_dur(0.09 if is_init else 0.22)).timeout

		GameEvent.Type.SUMMON:
			var p: int = ev.payload["player"]
			var card: CardData = ev.display_card
			var r: int = ev.payload["r"]
			var c: int = ev.payload["c"]
			var is_meat_drop: bool = bool(ev.payload.get("is_meat", false))
			var from_summon_magic: bool = bool(ev.payload.get("from_summon_magic", false))
			var is_deploy: bool = bool(ev.payload.get("is_deploy", false))
			var fx_tag: String = str(ev.payload.get("fx_tag", ""))
			if (_match_mode == "ai" or _match_mode == "online_pvp") and p != _active_human_player() and (card.collectible or from_summon_magic) and not is_meat_drop:
				await _show_opponent_card_reveal(card, "상대 소환")
			_hand_view_for(p).remove_card_by_id(card.id)
			var tok := _spawn_token(card, Vector2i(r, c))
			var tile_center: Vector2 = get_tile(r, c).get_center_global()
			if fx_tag == "wind_spirit_summon":
				sound_mgr.play_sfx("emerald_chime", 0.04, 0.5)
				sound_mgr.play_sfx("magic_whoosh", 0.04, -3.0)
				tok.play_summon_anim()
				await vfx_mgr.play_wind_spirit_summon(tile_center)
			elif fx_tag == "seed_plant":
				sound_mgr.play_sfx("card_place", 0.04, 1.0)
				sound_mgr.play_sfx("heal", 0.04, -4.0)
				tok.play_summon_anim()
				await vfx_mgr.play_seed_plant(tile_center)
			elif fx_tag == "greening_seed":
				sound_mgr.play_sfx("card_place", 0.04, -2.0)
				tok.play_summon_anim()
				await vfx_mgr.play_seed_plant(tile_center, 0.18)
			elif fx_tag == "return_tree":
				sound_mgr.play_sfx("return_chime", 0.04, 0.5)
				tok.play_summon_anim()
				await vfx_mgr.play_return_tree(tile_center)
			elif fx_tag == "rail_revive":
				sound_mgr.play_sfx("gear_winch", 0.04, 1.0)
				sound_mgr.play_sfx("rail_click", 0.04, 0.5)
				tok.play_summon_anim()
				await vfx_mgr.play_rail_revive(tile_center)
			else:
				if bool(ev.payload.get("emerald_wave", false)):
					_trigger_emerald_wave()
				if is_meat_drop:
					# 도살: 고기가 위에서 묵직하게 떨어지고 고기와 보드 모두 출렁임
					sound_mgr.play_sfx("attack_hit", 0.04, 1.0)
					vfx_mgr.spawn_summon_ring(tile_center, Color(0.86, 0.14, 0.14), card.race)
					vfx_mgr.shake_control(_board_frame, 9.5, _dur(0.24))
					await tok.play_drop_bounce()
				else:
					if is_deploy:
						sound_mgr.play_sfx("card_place", 0.05, -2.0)
					else:
						sound_mgr.play_sfx("card_summon", 0.06)
					vfx_mgr.spawn_summon_ring(tile_center, card.get_race_color().lightened(0.2), card.race)
					vfx_mgr.spawn_landing_dust(tile_center)
					vfx_mgr.shake_control(_board_frame, 5.5, _dur(0.16))
					await tok.play_summon_anim()
			if _match_mode == "ai" and p == 2:
				await get_tree().create_timer(_dur(0.14)).timeout
			_push_history("summon", "[%s] %s 소환 (%d,%d)" % ["P1" if p == 1 else "P2", card.name, r + 1, c + 1], card.get_race_color())

		GameEvent.Type.SPELL_CAST:
			var p: int = ev.payload["player"]
			var card: CardData = ev.payload["card"]
			var tr: int = ev.payload["target_r"]
			var tc: int = ev.payload["target_c"]
			var kind: String = str(ev.payload.get("spell_kind", "damage"))
			var fx_tag: String = str(ev.payload.get("fx_tag", ""))
			_hand_view_for(p).remove_card_by_id(card.id)
			var target_pos: Vector2 = get_tile(tr, tc).get_center_global()
			if fx_tag == "hook_execute":
				# 갈고리 처형: 녹슨 갈고리 발사 → 톱니바퀴 소리 + 끌어당김 → 붉은 물감 잔상 + 푸슉!
				var fr: int = int(ev.payload.get("from_r", tr))
				var fc: int = int(ev.payload.get("from_c", tc))
				var from_pos: Vector2 = get_tile(fr, fc).get_center_global()
				var victim_card := engine.get_card_at(tr, tc)
				var victim_tok: BoardToken = null
				for tid in _tokens_by_id.keys():
					var t: BoardToken = _tokens_by_id[tid]
					if is_instance_valid(t) and t.grid_pos == Vector2i(tr, tc):
						victim_tok = t
						break
				FloatingText.spawn(_vfx_layer, target_pos + Vector2(0, -26), "갈고리 처형!", Color(0.98, 0.22, 0.22), 24)
				vfx_mgr.shake_control(_board_frame, 10.0, _dur(0.24))
				await vfx_mgr.play_hook_execute(from_pos, target_pos, victim_tok, sound_mgr)
				_push_history("hook", "%s → 갈고리 처형 (%d,%d)" % [card.name, tr + 1, tc + 1], Color(0.92, 0.16, 0.16))
			elif fx_tag == "sun_temple_beam":
				var axis: String = str(ev.payload.get("axis", "row"))
				var idx: int = int(ev.payload.get("index", 0))
				var line_lbl := "%d행" % (idx + 1) if axis == "row" else "%d열" % (idx + 1)
				var start_pos: Vector2 = get_tile(idx, 0).get_center_global() if axis == "row" else get_tile(0, idx).get_center_global()
				var end_pos: Vector2 = get_tile(idx, GameEngine.COLS - 1).get_center_global() if axis == "row" else get_tile(GameEngine.ROWS - 1, idx).get_center_global()
				sound_mgr.play_sfx("sun_laser", 0.04, 1.0)
				FloatingText.spawn(_vfx_layer, (start_pos + end_pos) * 0.5 + Vector2(0, -18), "☀ 광선 (%s)" % line_lbl, Color(1.0, 0.90, 0.42), 24)
				vfx_mgr.shake_control(_board_frame, 6.0, _dur(0.20))
				await vfx_mgr.play_sun_beam(start_pos, end_pos)
				_push_history("sun", "[%s] 태양 사원 광선: %s" % ["P1" if p == 1 else "P2", line_lbl], Color(1.0, 0.86, 0.36))
			elif fx_tag == "sun_pulse":
				sound_mgr.play_sfx("magic_cast", 0.05)
				var arm_len: float = float(_tiles[0][1].get_center_global().distance_to(_tiles[0][0].get_center_global())) if GameEngine.COLS > 1 else 110.0
				FloatingText.spawn(_vfx_layer, target_pos + Vector2(0, -24), "☀ 태양 펄스!", Color(1.0, 0.90, 0.44), 22)
				await vfx_mgr.play_sun_pulse(target_pos, arm_len)
				_push_history("sun", "[%s] %s: 태양 펄스 (상하좌우 4방)" % ["P1" if p == 1 else "P2", card.name], Color(1.0, 0.84, 0.36))
			elif fx_tag == "spirit_sacrifice":
				var fr: int = int(ev.payload.get("from_r", tr))
				var fc: int = int(ev.payload.get("from_c", tc))
				var from_pos: Vector2 = get_tile(fr, fc).get_center_global()
				sound_mgr.play_sfx("lock_clank", 0.04, 0.5)
				sound_mgr.play_sfx("magic_whoosh", 0.05, -2.0)
				FloatingText.spawn(_vfx_layer, from_pos + Vector2(0, -24), "바람 정령 희생!", Color(0.56, 0.98, 0.82), 22)
				await vfx_mgr.play_wind_bind(from_pos, target_pos)
				_push_history("wind", "[%s] 바람 정령 희생 → 이동 불가" % ("P1" if p == 1 else "P2"), Color(0.46, 0.94, 0.76))
			elif fx_tag == "thunder_strike":
				if _match_mode == "ai" and p == 2:
					await _show_opponent_card_reveal(card, "상대 마법 시전")
				sound_mgr.play_sfx("thunder_crack", 0.05, 1.0)
				sound_mgr.play_sfx("impact_thud", 0.05, 0.0)
				FloatingText.spawn(_vfx_layer, target_pos + Vector2(0, -26), "⚡ %s!" % card.name, Color(1.0, 0.92, 0.42), 24)
				vfx_mgr.shake_control(_board_frame, 10.0, _dur(0.22))
				await vfx_mgr.play_lightning_bolt(target_pos)
				if _match_mode == "ai" and p == 2:
					await get_tree().create_timer(_dur(0.12)).timeout
				_push_history("thunder", "[%s] 마법: %s" % ["P1" if p == 1 else "P2", card.name], Color(0.96, 0.86, 0.34))
			elif fx_tag == "greening_row":
				if _match_mode == "ai" and p == 2:
					await _show_opponent_card_reveal(card, "상대 마법 시전")
				var row_start: Vector2 = get_tile(tr, 0).get_center_global()
				var row_end: Vector2 = get_tile(tr, GameEngine.COLS - 1).get_center_global()
				sound_mgr.play_sfx("emerald_chime", 0.04, 0.5)
				FloatingText.spawn(_vfx_layer, (row_start + row_end) * 0.5 + Vector2(0, -20), "🌿 %s (%d행)" % [card.name, tr + 1], Color(0.48, 0.98, 0.62), 22)
				await vfx_mgr.play_greening_row(row_start, row_end)
				if _match_mode == "ai" and p == 2:
					await get_tree().create_timer(_dur(0.12)).timeout
				_push_history("leaf", "[%s] 마법: %s (%d행)" % ["P1" if p == 1 else "P2", card.name, tr + 1], Color(0.38, 0.94, 0.56))
			elif kind == "solar_wind":
				if _match_mode == "ai" and p == 2:
					await _show_opponent_card_reveal(card, "상대 마법 시전")
				var b_rect := Rect2(_board_frame.global_position, _board_frame.size)
				sound_mgr.play_sfx("emerald_chime", 0.04, 1.0)
				sound_mgr.play_sfx("magic_whoosh", 0.05, -1.5)
				FloatingText.spawn(_vfx_layer, b_rect.get_center() + Vector2(0, -24), "☀ %s!" % card.name, Color(1.0, 0.92, 0.44), 26)
				await vfx_mgr.play_solar_wind(b_rect)
				if _match_mode == "ai" and p == 2:
					await get_tree().create_timer(_dur(0.12)).timeout
				_push_history("sun", "[%s] 마법: %s (전체)" % ["P1" if p == 1 else "P2", card.name], Color(1.0, 0.86, 0.36))
			else:
				if _match_mode == "ai" and p == 2:
					await _show_opponent_card_reveal(card, "상대 마법 시전")
				var from_pos := Vector2(size.x * 0.5, size.y * 0.85 if p == 1 else size.y * 0.12)
				sound_mgr.play_sfx("magic_cast", 0.05)
				sound_mgr.play_sfx("magic_whoosh", 0.06, -2.5)
				FloatingText.spawn(_vfx_layer, target_pos + Vector2(0, -24), card.name, Color(0.72, 0.86, 1.0), 20)
				await vfx_mgr.play_race_spell_cast(from_pos, target_pos, card.race, kind)
				if _match_mode == "ai" and p == 2:
					await get_tree().create_timer(_dur(0.14)).timeout
				_push_history("thunder", "[%s] 마법: %s" % ["P1" if p == 1 else "P2", card.name], Color(0.72, 0.52, 0.98))

		GameEvent.Type.MOVE:
			var card: CardData = ev.display_card
			var to_r: int = ev.payload["to_r"]
			var to_c: int = ev.payload["to_c"]
			var fx_tag: String = str(ev.payload.get("fx_tag", ""))
			var tok: BoardToken = _tokens_by_id.get(card.id)
			if is_instance_valid(tok):
				tok.set_selected_lift(false)
				tok.grid_pos = Vector2i(to_r, to_c)
				tok.refresh(engine.current_player == _active_human_player(), false, engine.current_player, engine.get_effective_speed(card, to_r, to_c), engine.turn_number)
				var dest := _get_token_slot_global_pos(to_r, to_c, card.category)
				if fx_tag == "nonstop_ram":
					sound_mgr.play_sfx("rail_rumble", 0.04, 1.0)
					var spd: int = int(ev.payload.get("speed", 1))
					var dash_dur: float = _dur(clampf(0.32 - float(maxi(1, spd) - 1) * 0.06, 0.14, 0.32))
					var from_pos := tok.get_center_global()
					var rail_end := dest + tok.size * 0.5
					var payload_axis: String = str(ev.payload.get("axis", card.track_axis))
					var actual_axis: String = payload_axis
					if from_pos.distance_squared_to(rail_end) > 1.0:
						actual_axis = "vertical" if absf(rail_end.x - from_pos.x) < absf(rail_end.y - from_pos.y) else "horizontal"
					if payload_axis != "" and payload_axis != actual_axis:
						push_warning("rail axis mismatch: payload=%s actual=%s" % [payload_axis, actual_axis])
					tok.set_track_axis(actual_axis)
					var tw := tok.create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
					tw.tween_property(tok, "global_position", dest, dash_dur)
					await vfx_mgr.play_rail_dash(from_pos, rail_end, actual_axis, spd)
				elif fx_tag == "hook_grab":
					var gr: int = int(ev.payload.get("grabber_r", to_r))
					var gc: int = int(ev.payload.get("grabber_c", to_c))
					var fr: int = int(ev.payload.get("from_r", to_r))
					var fc: int = int(ev.payload.get("from_c", to_c))
					var grabber_center: Vector2 = get_tile(gr, gc).get_center_global()
					var target_origin: Vector2 = get_tile(fr, fc).get_center_global()
					var dest_center: Vector2 = get_tile(to_r, to_c).get_center_global()
					var grabber := engine.get_unit_at(gr, gc)
					var source: BoardToken = _tokens_by_id.get(grabber.id) if grabber != null else null
					await vfx_mgr.play_hook_grab(grabber_center, target_origin, dest_center, tok, sound_mgr, source)
					tok.grid_pos = Vector2i(to_r, to_c)
					tok.global_position = dest
					_push_history("grab", "[%s] 그랩: %s" % ["P1" if card.owner == 1 else "P2", card.name], Color(0.95, 0.62, 0.26))
				elif fx_tag == "housing_enter":
					sound_mgr.play_sfx("card_draw", 0.06, -4.0)
					# 트리로드 엘프 수용: 나무가 공중에 살짝 뜨며 엘프 유닛이 그 밑으로 진입
					var tree_id: int = int(ev.payload.get("host_tree_id", -1))
					var tree_tok: BoardToken = _tokens_by_id.get(tree_id)
					if is_instance_valid(tree_tok):
						tree_tok.play_housing_lift()
					tok.z_index = 35
					var tw := tok.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
					tw.tween_property(tok, "global_position", dest, _dur(0.24))
					await tw.finished
					await get_tree().create_timer(_dur(0.14)).timeout
				else:
					sound_mgr.play_sfx("card_draw", 0.06, -4.0)
					var tw := tok.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
					tw.tween_property(tok, "global_position", dest, _dur(0.22))
					await tw.finished

		GameEvent.Type.ATTACK:
			var attacker: CardData = ev.display_card
			var defender: CardData = ev.payload.get("defender", null)
			var from_r: int = ev.payload["from_r"]
			var from_c: int = ev.payload["from_c"]
			var to_r: int = ev.payload["to_r"]
			var to_c: int = ev.payload["to_c"]
			var is_effect_dmg: bool = bool(ev.payload.get("is_effect_damage", false))
			var attack_style: String = str(ev.payload.get("attack_style", "melee"))
			var damage_source: String = str(ev.payload.get("damage_source", "default"))
			var tok: BoardToken = _tokens_by_id.get(attacker.id)
			if is_instance_valid(tok):
				tok.refresh(engine.current_player == _active_human_player(), false, engine.current_player, engine.get_effective_speed(attacker, from_r, from_c), engine.turn_number)
			var from_pos: Vector2 = get_tile(from_r, from_c).get_center_global()
			var target_pos: Vector2 = get_tile(to_r, to_c).get_center_global()
			if is_effect_dmg:
				_last_attack_dir = (target_pos - from_pos).normalized()
				_last_attack_had_impact = false
				_last_mage_attack_sfx = _get_mage_attack_sfx(attacker) if attack_style == "mage" else ""
				sound_mgr.play_sfx("magic_cast", 0.07)
				if attack_style == "mage":
					await vfx_mgr.play_race_spell_cast(from_pos, target_pos, attacker.race, "basic_attack")
				else:
					await vfx_mgr.play_projectile(from_pos, target_pos, Color(0.84, 0.44, 1.0), 0.18, damage_source)
			elif attack_style == "archer":
				_last_attack_dir = (target_pos - from_pos).normalized()
				_last_attack_had_impact = true
				sound_mgr.play_sfx("arrow_whoosh", 0.05, 1.0)
				await vfx_mgr.play_arrow_shot(from_pos, target_pos, attacker.race)
				_play_basic_attack_hit_sfx(attacker, -1.0)
				vfx_mgr.shake_control(_board_frame, 6.0, _dur(0.14))
			elif attack_style == "train":
				_last_attack_dir = (target_pos - from_pos).normalized()
				_last_attack_had_impact = true
				sound_mgr.play_sfx("rail_rumble", 0.04, 0.5)
				await vfx_mgr.play_rail_ram(from_pos, target_pos)
				_play_basic_attack_hit_sfx(attacker, 1.0)
				sound_mgr.play_sfx("impact_thud", 0.05, -2.0)
				vfx_mgr.shake_control(_board_frame, 10.0, _dur(0.18))
			elif is_instance_valid(tok):
				var atk_dir := (target_pos - tok.get_center_global()).normalized()
				_last_attack_dir = atk_dir
				_last_attack_had_impact = true
				var atk_val := attacker.get_effective_atk()
				var is_heavy := atk_val >= 4
				var power := clampf(0.88 + float(atk_val) * 0.12, 0.9, 1.55)
				var hitstop := 0.09 if is_heavy else 0.07
				var on_impact := func() -> void:
					if attacker != null and attacker.race == "slaughter_orc":
						_play_basic_attack_hit_sfx(attacker, 2.5)
					else:
						_play_basic_attack_hit_sfx(attacker, 1.0)
						sound_mgr.play_sfx("impact_thud", 0.05, -2.0)
						sound_mgr.play_sfx("sword_clash", 0.08, -5.0)
					vfx_mgr.play_impact(target_pos, atk_dir, power)

					vfx_mgr.shake_control(_board_frame, 11.0 if is_heavy else 7.0, _dur(0.18))
				await tok.play_attack_lunge(target_pos, on_impact, hitstop, 1.0 / maxf(0.25, _speed_mult))
			var def_name := defender.name if defender != null else "대상"
			_push_history("attack", "%s → %s 공격" % [attacker.name, def_name], Color(0.96, 0.46, 0.24))

		GameEvent.Type.DAMAGE:
			var card: CardData = ev.display_card
			var def_absorbed: int = int(ev.payload.get("def_absorbed", 0))
			var hp_lost: int = int(ev.payload.get("hp_lost", ev.payload.get("amount", 0)))
			var is_effect_dmg: bool = bool(ev.payload.get("is_effect_damage", false))
			var damage_source: String = str(ev.payload.get("damage_source", "default"))
			var r: int = ev.payload["r"]
			var c: int = ev.payload["c"]
			var center: Vector2 = get_tile(r, c).get_center_global()
			if def_absorbed > 0:
				sound_mgr.play_sfx("shield_clang", 0.06)
				vfx_mgr.spawn_shield_burst(center)
				_spawn_combat_result(center, "DEF -%d" % def_absorbed, Color(0.42, 0.78, 1.0), 22, -24)
			if hp_lost > 0:
				if damage_source == "mage_attack" and _last_mage_attack_sfx != "":
					sound_mgr.play_sfx(_last_mage_attack_sfx, 0.06, 1.0)
				elif not _last_attack_had_impact or is_effect_dmg:
					sound_mgr.play_sfx("attack_hit", 0.08, 1.0)
					sound_mgr.play_sfx("impact_thud", 0.05, -2.0)
				vfx_mgr.spawn_hit_burst(center, is_effect_dmg, damage_source)
				var col := Color(1.0, 0.26, 0.22)
				if is_effect_dmg:
					match damage_source:
						"fire_strike": col = Color(1.0, 0.56, 0.22)
						"sun_temple_beam", "sun_pulse", "solar_wind": col = Color(1.0, 0.90, 0.42)
						"greening_row": col = Color(0.42, 0.98, 0.58)
						_: col = Color(0.92, 0.48, 1.0)
				else:
					match damage_source:
						"head_on_collision": col = Color(1.0, 0.86, 0.32)
						"rail_recoil": col = Color(0.78, 0.86, 0.94)
				_spawn_combat_result(center, "-%d" % hp_lost, col, 32 if hp_lost >= 4 else 28, 22)
			# 1-A 묵직한 타격감: 고피해(4+) 시 화면 플래시 + 근접 ATTACK 임팩트 직후 중복 쉐이크 방지
			if hp_lost >= 4:
				vfx_mgr.play_screen_flash(Color(1.0, 0.24, 0.16), 0.08, _dur(0.12))
			if not _last_attack_had_impact or is_effect_dmg:
				var shake_str := minf(10.0, 3.5 + float(hp_lost) * 1.4 + float(def_absorbed) * 0.5)
				vfx_mgr.shake_control(_board_frame, shake_str, _dur(0.22))
			elif hp_lost + def_absorbed >= 4:
				vfx_mgr.shake_control(_board_frame, 6.0, _dur(0.16))
			var kb_dir := Vector2.ZERO if is_effect_dmg else _last_attack_dir
			var kb_px := clampf(6.0 + float(hp_lost + def_absorbed) * 1.5, 6.0, 12.0)
			_last_attack_had_impact = false
			_last_mage_attack_sfx = ""
			var tok: BoardToken = _tokens_by_id.get(card.id)
			if is_instance_valid(tok):
				tok.refresh(engine.current_player == _active_human_player(), false, engine.current_player, engine.get_effective_speed(card, r, c), engine.turn_number)
				await tok.play_hit_shake(kb_dir, kb_px, 1.0 / maxf(0.25, _speed_mult))

		GameEvent.Type.HEAL:
			var card: CardData = ev.display_card
			var amount: int = ev.payload["amount"]
			var r: int = ev.payload["r"]
			var c: int = ev.payload["c"]
			var fx_tag: String = str(ev.payload.get("fx_tag", ""))
			var center: Vector2 = get_tile(r, c).get_center_global()
			var tok: BoardToken = _tokens_by_id.get(card.id)
			if fx_tag == "lifesteal_bite" or fx_tag == "lifesteal":
				# 흡혈(흡수): 맹수의 붉은 이빨 물어뜯는 모션 + 붉은 스탯 번뜩임
				sound_mgr.play_sfx("bite_crunch", 0.06, 1.5)
				await vfx_mgr.play_fang_bite(center)
				FloatingText.spawn(_vfx_layer, center, "흡혈 +%d" % amount, Color(1.0, 0.24, 0.28), 26)
				if is_instance_valid(tok):
					tok.refresh(engine.current_player == _active_human_player(), false, engine.current_player, engine.get_effective_speed(card, r, c), engine.turn_number)
					tok.play_stat_buff_flash("hp", Color(1.0, 0.22, 0.22))
			elif fx_tag == "sun_heal":
				sound_mgr.play_sfx("heal", 0.03)
				vfx_mgr.spawn_sun_heal(center)
				FloatingText.spawn(_vfx_layer, center, "회복 +%d" % amount, Color(1.0, 0.90, 0.42), 26)
				if is_instance_valid(tok):
					tok.refresh(engine.current_player == _active_human_player(), false, engine.current_player, engine.get_effective_speed(card, r, c), engine.turn_number)
					tok.play_stat_buff_flash("hp", Color(1.0, 0.88, 0.38))
				await get_tree().create_timer(_dur(0.22)).timeout
			else:
				sound_mgr.play_sfx("heal", 0.03)
				vfx_mgr.spawn_heal_burst(center, false)
				FloatingText.spawn(_vfx_layer, center, "회복 +%d" % amount, Color(0.32, 0.98, 0.50), 26)
				if is_instance_valid(tok):
					tok.refresh(engine.current_player == _active_human_player(), false, engine.current_player, engine.get_effective_speed(card, r, c), engine.turn_number)
					tok.play_stat_buff_flash("hp", Color(0.36, 1.0, 0.52))
				await get_tree().create_timer(_dur(0.22)).timeout

		GameEvent.Type.BUFF:
			var card: CardData = ev.display_card
			var stat: String = str(ev.payload.get("stat", "atk"))
			var amount: int = int(ev.payload.get("amount", 0))
			var r: int = ev.payload["r"]
			var c: int = ev.payload["c"]
			var fx_tag: String = str(ev.payload.get("fx_tag", ""))
			var center: Vector2 = get_tile(r, c).get_center_global()
			var label := "ATK %+d" % amount
			var text_col := Color(1.0, 0.86, 0.34)
			match stat:
				"direct_dismantle":
					label = "ATK/HP +%d · 포만감 +%d" % [amount, amount * 2]
				"satiety_hp", "satiety_atk":
					label = "포만감 %+d" % amount
					text_col = Color(1.0, 0.56, 0.42)
				"freshness":
					label = "신선도 %+d" % amount
					text_col = Color(1.0, 0.56, 0.42)
				"max_hp": label = "최대HP %+d" % amount
				"def":
					label = "DEF %+d" % amount
					text_col = Color(0.62, 0.88, 1.0)
				"speed":
					label = ("속력 +%d" % amount) if amount >= 0 else ("속력 %d" % amount)
					text_col = Color(0.46, 0.98, 0.92) if amount >= 0 else Color(1.0, 0.56, 0.42)
				"track":
					label = "노선: %s" % ("세로" if card.track_axis == "vertical" else "가로")
					text_col = Color(0.56, 0.96, 0.92)
				"attack_chances": label = "공격 기회 %+d" % amount
				"action": label = "행동력 %+d" % amount
				"move":
					label = "추가 이동 +%d" % amount
					text_col = Color(0.54, 0.96, 0.78)
				"momentum":
					label = "기동 +%d" % amount
					text_col = Color(0.54, 0.96, 0.78)
				"immobile":
					if bool(ev.payload.get("expired", false)):
						label = "이동 불가 해제"
						text_col = Color(0.76, 0.92, 1.0)
					else:
						label = "이동 불가 (%d턴)" % amount
						text_col = Color(0.48, 0.88, 1.0)
				"thunder_dot":
					if bool(ev.payload.get("expired", false)):
						label = "천둥 종료"
						text_col = Color(0.78, 0.78, 0.92)
					else:
						label = "천둥 (%d턴)" % amount
						text_col = Color(0.96, 0.84, 0.34)
				"return": label = "귀환 부여!"
				"enemy_return":
					label = "귀환 낙인!"
					text_col = Color(0.46, 0.98, 0.58)
			var tok: BoardToken = _tokens_by_id.get(card.id)
			if fx_tag == "butcher_dismantle":
				label += " · 포만감 +%d" % amount
			if fx_tag == "dismantle_bite":
				# 해체: 맹수의 붉은 이빨 물어뜯는 모션 + 숫자가 붉은색으로 번뜩였다 사라짐
				sound_mgr.play_sfx("bite_crunch", 0.05, 2.0)
				await vfx_mgr.play_fang_bite(center)
				FloatingText.spawn(_vfx_layer, center, label, Color(1.0, 0.22, 0.24), 26)
				if is_instance_valid(tok):
					tok.refresh(engine.current_player == _active_human_player(), false, engine.current_player, engine.get_effective_speed(card, r, c), engine.turn_number)
					tok.play_stat_buff_flash(stat, Color(1.0, 0.20, 0.22))
			else:
				var buff_sfx := "buff_chime"
				match stat:
					"track":
						buff_sfx = "rail_click"
					"thunder_dot":
						buff_sfx = "thunder_crack"
					"immobile":
						buff_sfx = "lock_clank"
					"return", "enemy_return":
						buff_sfx = "return_chime"
				sound_mgr.play_sfx(buff_sfx, 0.06)
				var is_expired: bool = bool(ev.payload.get("expired", false))
				var is_debuff: bool = (stat in ["immobile", "thunder_dot", "enemy_return"] and not is_expired) or (stat in ["speed", "satiety_hp", "satiety_atk", "freshness"] and amount < 0)
				if stat == "track":
					var payload_axis: String = str(ev.payload.get("axis", card.track_axis))
					if is_instance_valid(tok):
						tok.set_track_axis(payload_axis)
					vfx_mgr.spawn_track_switch(center, payload_axis)
				elif is_debuff:
					vfx_mgr.spawn_debuff_bind(center, text_col)
				else:
					vfx_mgr.spawn_buff_aura(center, text_col, card.race)
				FloatingText.spawn(_vfx_layer, center, label, text_col, 24)
				if is_instance_valid(tok):
					tok.refresh(engine.current_player == _active_human_player(), false, engine.current_player, engine.get_effective_speed(card, r, c), engine.turn_number)
					tok.play_stat_buff_flash(stat, text_col)
				await get_tree().create_timer(_dur(0.24)).timeout
			_push_history("buff", "%s %s" % [card.name, label], text_col)

		GameEvent.Type.GROW:
			var card: CardData = ev.display_card
			var stage: int = int(ev.payload.get("stage", 2))
			var r: int = ev.payload["r"]
			var c: int = ev.payload["c"]
			var center: Vector2 = get_tile(r, c).get_center_global()
			sound_mgr.play_sfx("emerald_chime", 0.05, 0.5)
			FloatingText.spawn(_vfx_layer, center + Vector2(0, -16), "고목 성장!" if stage >= 3 else "묘목 성장!", Color(0.66, 1.0, 0.74), 24)
			var tok: BoardToken = _tokens_by_id.get(card.id)
			if is_instance_valid(tok):
				tok.refresh(engine.current_player == _active_human_player(), false, engine.current_player, engine.get_effective_speed(card, r, c), engine.turn_number)
			await vfx_mgr.play_tree_growth_vortex(center)

		GameEvent.Type.PROMOTE:
			var card: CardData = ev.display_card
			var r: int = ev.payload["r"]
			var c: int = ev.payload["c"]
			var tok := _spawn_token(card, Vector2i(r, c))
			var center: Vector2 = get_tile(r, c).get_center_global()
			match card.race:
				"rail_dwarf":
					sound_mgr.play_sfx("promote_dwarf_train", 0.0)
				"slaughter_orc":
					sound_mgr.play_sfx("promote_orc_butcher", 0.0)
				"treelord_elf":
					sound_mgr.play_sfx("promote_elf_treelord", 0.0)
				_:
					sound_mgr.play_sfx("victory", 0.0)
			sound_mgr.play_race_hero_bgm(card.race, 0.15)
			if card.race == "treelord_elf":
				_trigger_emerald_wave(false)
			vfx_mgr.play_hero_promote(center, card.race)
			vfx_mgr.shake_control(_board_frame, 14.0, _dur(0.32))
			await tok.play_summon_anim()
			await _show_hero_cutin(card)
			_push_history("hero", "영웅 프로모션: %s!" % card.name, Color(1.0, 0.84, 0.28))

		GameEvent.Type.DESTROY:
			var card: CardData = ev.payload["card"]
			var r: int = ev.payload["r"]
			var c: int = ev.payload["c"]
			var fx_tag: String = str(ev.payload.get("fx_tag", ""))
			var center: Vector2 = get_tile(r, c).get_center_global()
			var tok: BoardToken = _tokens_by_id.get(card.id)
			_tokens_by_id.erase(card.id)

			if fx_tag in ["slaughter_cleaver", "dismantle_cleaver"]:
				# 도살 / 해체: 푸줏간 고기 식칼이 내려찍고 들어올리는 모션과 함께 카드 사라짐
				sound_mgr.play_sfx("cleaver_chop", 0.04, 2.5)
				vfx_mgr.shake_control(_board_frame, 12.0, _dur(0.24))
				var on_lift := func() -> void:
					if is_instance_valid(tok):
						tok.play_destroy_anim()
				await vfx_mgr.play_cleaver_chop(center, on_lift)
			elif fx_tag == "dwarf_hammer_smash":
				# 드워프 건물 파괴: 거대한 망치가 카드를 완전히 덮고 강타 + 톱니바퀴·나사 비산
				vfx_mgr.shake_control(_board_frame, 15.0, _dur(0.30))
				await vfx_mgr.play_dwarf_hammer_smash(center, sound_mgr)
				if is_instance_valid(tok):
					await tok.play_destroy_anim()
			elif fx_tag == "debris_salvage":
				# 드워프 잔해 제물 소모: 거대 망치 대신 가벼운 톱니/나사 분해 스파크
				sound_mgr.play_sfx("gear_winch", 0.04, 0.5)
				vfx_mgr.spawn_debris_salvage(center)
				if is_instance_valid(tok):
					await tok.play_destroy_anim()
			elif fx_tag == "hook_splatter":
				# 갈고리 처형 종료: 이미 끌어당겨져 붉은 물감 잔상과 함께 사라짐
				if is_instance_valid(tok):
					await tok.play_destroy_anim()
			else:
				sound_mgr.play_sfx("destroy", 0.06)
				vfx_mgr.spawn_destroy_burst(center)
				vfx_mgr.shake_control(_board_frame, 11.5, _dur(0.24))
				if is_instance_valid(tok):
					await tok.play_destroy_anim()
			_push_history("destroy", "%s 파괴" % card.name, Color(0.86, 0.24, 0.24))

		GameEvent.Type.CAPTURE_UPDATE:
			var p1: int = ev.payload["p1"]
			var p2: int = ev.payload["p2"]
			var goal: int = ev.payload["goal"]
			_refresh_score_hud(p1, p2, goal)
			if _overlays != null:
				_overlays.update_final_turn_scores(p1, p2)
			_sync_tile_owners()

		GameEvent.Type.LOG:
			if _history_bar != null:
				var log_txt := str(ev.payload.get("text", ""))
				if log_txt != "":
					_history_bar.push_entry("계가", log_txt, Color(0.95, 0.78, 0.34))

		GameEvent.Type.GAME_OVER:
			var w: int = ev.payload["winner"]
			var reason: String = str(ev.payload.get("reason", ""))
			if _overlays != null:
				_overlays.hide_final_turn_banner()
			if _history_bar != null:
				var log_reason := "점령 승리"
				if reason == "forced_reckoning":
					log_reason = "계가 무승부" if w == -1 else "계가 승리"
				elif reason == "deck_exhausted":
					log_reason = "계가 무승부 (덱 소진)" if w == -1 else "계가 승리 (덱 소진)"
				elif reason == "surrender":
					log_reason = "항복"
				elif reason == "opponent_disconnected":
					log_reason = "상대 연결 끊김 (부전승)"
				var go_scores := engine.get_capture_scores()
				var winner_lbl := "무승부" if w == -1 else ("P%d 승" % w)
				_history_bar.push_entry("종료", "%s (%s · P1 %d:%d P2)" % [log_reason, winner_lbl, go_scores[1], go_scores[2]], Color(0.95, 0.78, 0.34))
				_history_bar.end_current_turn()
			if _match_mode == "tutorial":
				# 튜토리얼 클리어 모달은 _on_playback_finished에서 처리
				return
			var ps := load("res://scripts/core/ProfileStore.gd") as GDScript
			var rec_diff := "local_2p" if _match_mode == "local_2p" else _ai_difficulty
			ps.record_match(_p1_race_pick, _p2_race_pick, w, rec_diff, engine.turn_number)
			var viewer_p := _active_human_player()
			var is_viewer_win := (w == viewer_p)
			var msg := "계가 무승부!" if (w == -1 and reason in ["forced_reckoning", "deck_exhausted"]) else ("무승부!" if w == -1 else ("점령 승리!" if (is_viewer_win and reason == "capture") else ("계가 승리!" if (is_viewer_win and reason in ["forced_reckoning", "deck_exhausted"]) else ("승리!" if is_viewer_win else "패배..."))))
			if _match_mode == "local_2p":
				if w == -1:
					msg = "계가 무승부!" if reason in ["forced_reckoning", "deck_exhausted"] else "무승부!"
				elif reason == "capture":
					msg = "플레이어 %d 점령 승리!" % w
				elif reason in ["forced_reckoning", "deck_exhausted"]:
					msg = "플레이어 %d 계가 승리!" % w
				else:
					msg = "플레이어 %d 승리!" % w
			elif reason == "surrender":
				msg = "상대 항복 — 승리!" if is_viewer_win else "항복 — 패배..."
			elif reason == "opponent_disconnected":
				msg = "상대 연결 끊김 — 부전승!" if is_viewer_win else "연결 끊김 — 패배..."
			if is_viewer_win or _match_mode == "local_2p":
				sound_mgr.play_sfx("victory", 0.0)
				sound_mgr.play_sfx("emerald_chime", 0.02, -3.0)
				var b_center := _board_frame.global_position + _board_frame.size * 0.5
				vfx_mgr.play_victory_wave(b_center, maxf(_board_frame.size.x, _board_frame.size.y) * 0.95)
			else:
				sound_mgr.play_sfx("defeat", 0.0)
			await _show_banner(msg, _dur(1.1))
			_show_result_modal(w, reason)

func _spawn_token(card: CardData, grid_pos: Vector2i) -> BoardToken:
	var tok := BoardToken.new()
	tok.viewer_player = _hand_viewer_player
	tok.setup(card, grid_pos)
	tok.token_drag_started.connect(_on_token_drag_started)
	tok.token_hovered.connect(_on_token_hovered)
	_token_layer.add_child(tok)
	tok.global_position = _get_token_slot_global_pos(grid_pos.x, grid_pos.y, card.category)
	tok.refresh(engine.current_player == _active_human_player())
	_tokens_by_id[card.id] = tok
	return tok

func _collect_runtime_keywords_for_card(card: CardData) -> Array[String]:
	var kws: Array[String] = []
	if card == null or engine == null:
		return kws
	if card.category == CardData.Category.UNIT:
		if engine._has_ally_card_with_meta(card.owner, "forest_temple_return_aura"):
			kws.append("귀환")
		if engine._has_ally_card_with_meta(card.owner, "direct_dismantle_aura"):
			kws.append("해체")
		if card.is_train() and card.track_axis == "horizontal" and engine._has_ally_card_with_meta(card.owner, "maintenance_def_aura"):
			kws.append("방어기회")
	return kws

func _on_token_hovered(token: BoardToken, is_hovering: bool) -> void:
	if _preview_panel == null:
		return
	if _input_ctrl != null and _input_ctrl.is_pending_target():
		# 토큰이 칸을 덮어도 최종 단계 결과 배지/호버 강조가 동작하게 전달
		_input_ctrl.on_tile_hovered(token.grid_pos, is_hovering)
		return
	if _input_ctrl != null and _input_ctrl._drag_mode != _input_ctrl.DragMode.NONE:
		return
	if is_hovering and is_instance_valid(token) and token.card_data != null:
		_show_card_in_preview(token.card_data, token.grid_pos)
	elif not is_hovering:
		_restore_or_clear_preview()

func _show_card_in_preview(card: CardData, cell: Vector2i) -> void:
	if _preview_panel == null or card == null:
		return
	var co_mode := engine.get_coexist_mode(cell.x, cell.y)
	var partner: CardData = null
	if co_mode != "":
		partner = engine.get_building_at(cell.x, cell.y) if card.category == CardData.Category.UNIT else engine.get_unit_at(cell.x, cell.y)
	var runtime_kws := _collect_runtime_keywords_for_card(card)
	var can_move_now := not engine.get_valid_moves(card.id).is_empty()
	var can_attack_now := not engine.get_valid_attacks(card.id).is_empty()
	var active_states: Array[Dictionary] = _input_ctrl.build_preview_active_states(card) if _input_ctrl != null else []
	var coexist_cell := cell if co_mode != "" else Vector2i(-1, -1)
	_preview_panel.show_card(
		card,
		true,
		partner,
		co_mode,
		runtime_kws,
		engine.turn_number,
		can_move_now,
		can_attack_now,
		active_states,
		coexist_cell
	)

func _restore_or_clear_preview() -> void:
	if _preview_panel == null:
		return
	if _input_ctrl != null and _input_ctrl.selected_token_id > 0:
		var found := engine.find_card_on_board(_input_ctrl.selected_token_id)
		if not found.is_empty():
			var sel_card: CardData = found["card"]
			var cell := Vector2i(int(found["r"]), int(found["c"]))
			_show_card_in_preview(sel_card, cell)
			return
		_input_ctrl.selected_token_id = -1
	_preview_panel.clear_preview()
	if _input_ctrl != null:
		_input_ctrl.rebuild_active_buttons()

func _build_race_select_modal() -> void:
	_race_modal_backdrop = ColorRect.new()
	_race_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_race_modal_backdrop.color = Color(0.03, 0.02, 0.02, 0.72)
	_race_modal_backdrop.z_index = 500
	_race_modal_backdrop.visible = false
	add_child(_race_modal_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_race_modal_backdrop.add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(460, 320)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.15, 0.11, 0.09)
	sb.border_color = Color(0.84, 0.66, 0.34)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	sb.set_content_margin_all(20)
	box.add_theme_stylebox_override("panel", sb)
	center.add_child(box)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	box.add_child(vbox)

	var title := Label.new()
	title.text = "대전 설정 — 종족 선택"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.98, 0.86, 0.52))
	vbox.add_child(title)

	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	var race_keys: Array = db.get_race_ids()

	var p1_lbl := Label.new()
	p1_lbl.text = "P1 (나) 종족"
	p1_lbl.add_theme_color_override("font_color", Color(0.54, 0.84, 1.0))
	vbox.add_child(p1_lbl)

	var p1_row := HBoxContainer.new()
	p1_row.add_theme_constant_override("separation", 8)
	vbox.add_child(p1_row)
	for rk in race_keys:
		var b := Button.new()
		b.text = db.get_race_label(rk)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 40)
		b.pressed.connect(func() -> void:
			_p1_race_pick = rk
			_refresh_race_modal_buttons()
		)
		p1_row.add_child(b)
		_p1_race_btns[rk] = b

	var p2_lbl := Label.new()
	p2_lbl.text = "P2 (AI) 종족"
	p2_lbl.add_theme_color_override("font_color", Color(1.0, 0.56, 0.48))
	vbox.add_child(p2_lbl)

	var p2_row := HBoxContainer.new()
	p2_row.add_theme_constant_override("separation", 8)
	vbox.add_child(p2_row)
	for rk in race_keys:
		var b := Button.new()
		b.text = db.get_race_label(rk)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 40)
		b.pressed.connect(func() -> void:
			_p2_race_pick = rk
			_refresh_race_modal_buttons()
		)
		p2_row.add_child(b)
		_p2_race_btns[rk] = b

	_race_modal_ai_box = VBoxContainer.new()
	_race_modal_ai_box.add_theme_constant_override("separation", 10)
	vbox.add_child(_race_modal_ai_box)

	var diff_lbl := Label.new()
	diff_lbl.text = "AI 난이도"
	diff_lbl.add_theme_color_override("font_color", Color(0.95, 0.86, 0.56))
	_race_modal_ai_box.add_child(diff_lbl)

	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 8)
	_race_modal_ai_box.add_child(diff_row)
	for pair in [["easy", "하"], ["normal", "중"], ["hard", "상"]]:
		var dk: String = pair[0]
		var dl: String = pair[1]
		var db_btn := Button.new()
		db_btn.text = dl
		db_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db_btn.custom_minimum_size = Vector2(0, 38)
		db_btn.pressed.connect(func() -> void:
			_ai_difficulty = dk
			_refresh_race_modal_buttons()
		)
		diff_row.add_child(db_btn)
		_ai_diff_btns[dk] = db_btn

	var order_lbl := Label.new()
	order_lbl.text = "선공 / 후공"
	order_lbl.add_theme_color_override("font_color", Color(0.95, 0.86, 0.56))
	_race_modal_ai_box.add_child(order_lbl)

	var order_row := HBoxContainer.new()
	order_row.add_theme_constant_override("separation", 8)
	_race_modal_ai_box.add_child(order_row)
	for pair in [["player", "선공 (나)"], ["ai", "후공 (AI)"], ["random", "랜덤"]]:
		var ok: String = pair[0]
		var ol: String = pair[1]
		var ob_btn := Button.new()
		ob_btn.text = ol
		ob_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob_btn.custom_minimum_size = Vector2(0, 38)
		ob_btn.pressed.connect(func() -> void:
			_ai_first_player = ok
			_refresh_race_modal_buttons()
		)
		order_row.add_child(ob_btn)
		_ai_first_btns[ok] = ob_btn

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	vbox.add_child(action_row)

	var cancel_btn := Button.new()
	cancel_btn.text = "닫기"
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.custom_minimum_size = Vector2(0, 44)
	cancel_btn.pressed.connect(func() -> void: _race_modal_backdrop.visible = false)
	action_row.add_child(cancel_btn)

	var start_btn := Button.new()
	start_btn.text = "대전 시작"
	start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_btn.custom_minimum_size = Vector2(0, 44)
	start_btn.pressed.connect(func() -> void:
		var sess := load("res://scripts/core/GameSession.gd") as GDScript
		sess.p1_race = _p1_race_pick
		sess.p2_race = _p2_race_pick
		sess.ai_difficulty = _ai_difficulty
		sess.ai_first_player = _ai_first_player
		_race_modal_backdrop.visible = false
		_start_match()
	)
	action_row.add_child(start_btn)
	_refresh_race_modal_buttons()

func _open_race_modal() -> void:
	_refresh_race_modal_buttons()
	_race_modal_backdrop.visible = true

func _go_to_lobby() -> void:
	var sess := load("res://scripts/core/GameSession.gd") as GDScript
	if sess.online_transport != null:
		sess.online_transport.close()
		sess.online_transport = null
	if sess.match_mode == "online_pvp":
		sess.match_mode = "ai"
	sess.p1_race = _p1_race_pick
	sess.p2_race = _p2_race_pick
	sess.ai_difficulty = _ai_difficulty
	sess.ai_first_player = _ai_first_player
	get_tree().change_scene_to_file(sess.SCENE_MAIN_MENU)

func _refresh_tutorial_focus() -> void:
	if _match_mode != "tutorial" or _tutorial_cleared or _tutorial_demo_active or _tutorial_wrong_active:
		return
	var ts := load("res://scripts/core/TutorialStages.gd") as GDScript
	var step_data: Dictionary = ts.get_step(_tutorial_stage_idx, _tutorial_step_idx)
	var move_cells: Array = step_data.get("focus_move_cells", [])
	var attack_cells: Array = step_data.get("focus_attack_cells", [])
	var legacy_cells: Array = step_data.get("focus_cells", [])
	for r in GameEngine.ROWS:
		for c in GameEngine.COLS:
			var pos := Vector2i(r, c)
			var can_move: bool = move_cells.has(pos) or legacy_cells.has(pos)
			var can_attack: bool = attack_cells.has(pos)
			var t := get_tile(r, c)
			if t != null:
				t.set_target_flags(can_move, can_attack)
				t.set_role_ring("", 0)
	var pips: Array = step_data.get("highlight_pips", [])
	for tid in _tokens_by_id.keys():
		var tok: BoardToken = _tokens_by_id[tid]
		if is_instance_valid(tok) and tok.card_data != null:
			var should_highlight := (tok.card_data.owner == _active_human_player()) and not pips.is_empty()
			tok.set_tutorial_pip_highlight(pips if should_highlight else [])

func _refresh_race_modal_buttons() -> void:
	if _race_modal_ai_box != null:
		_race_modal_ai_box.visible = (_match_mode != "local_2p")
	for rk in _p1_race_btns.keys():
		var b: Button = _p1_race_btns[rk]
		b.modulate = Color(0.65, 1.15, 0.72) if rk == _p1_race_pick else Color(0.75, 0.75, 0.78)
	for rk in _p2_race_btns.keys():
		var b: Button = _p2_race_btns[rk]
		b.modulate = Color(1.15, 0.72, 0.65) if rk == _p2_race_pick else Color(0.75, 0.75, 0.78)
	for dk in _ai_diff_btns.keys():
		var b: Button = _ai_diff_btns[dk]
		b.modulate = Color(1.15, 0.98, 0.58) if dk == _ai_difficulty else Color(0.75, 0.75, 0.78)
	for ok in _ai_first_btns.keys():
		var b: Button = _ai_first_btns[ok]
		b.modulate = Color(1.15, 0.98, 0.58) if ok == _ai_first_player else Color(0.75, 0.75, 0.78)

func _get_token_slot_global_pos(r: int, c: int, _cat: CardData.Category) -> Vector2:
	var center: Vector2 = get_tile(r, c).get_center_global()
	return center - BoardToken.TOKEN_SIZE * 0.5

func _get_front_card_at(r: int, c: int) -> CardData:
	var primary := engine.get_card_at(r, c)
	if not engine.is_cell_coexisting(r, c):
		return primary
	var is_flipped: bool = bool(_flipped_cells.get(Vector2i(r, c), false))
	if not is_flipped:
		return primary
	return engine.get_building_at(r, c) if primary.category == CardData.Category.UNIT else engine.get_unit_at(r, c)

func _sync_tile_owners() -> void:
	var viewer := _hand_viewer_player
	for r in GameEngine.ROWS:
		for c in GameEngine.COLS:
			var raw_owner := engine.get_capture_cell_owner(r, c)
			var vis_owner := 0
			if raw_owner == 1 or raw_owner == 2:
				vis_owner = 1 if raw_owner == viewer else 2
			var tile := get_tile(r, c)
			if tile != null:
				tile.set_owner_visual(vis_owner)

func _apply_board_race_themes(ally_race: String, enemy_race: String) -> void:
	if _theme_layer != null:
		_theme_layer.set_races(ally_race, enemy_race)
	for r in _tiles.size():
		var zone_race := enemy_race if r < 2 else ally_race
		for c in _tiles[r].size():
			_tiles[r][c].set_zone_race(zone_race)
	_sync_board_split_layout()

func _sync_board_split_layout() -> void:
	if _tiles.size() >= 4 and _tiles[1].size() > 0 and _tiles[2].size() > 0 and _board_frame != null:
		var r1_bot: float = _tiles[1][0].global_position.y + _tiles[1][0].size.y
		var r2_top: float = _tiles[2][0].global_position.y
		var split_y: float = (r1_bot + r2_top) * 0.5
		var b_rect := Rect2(_board_frame.global_position, _board_frame.size)
		if _theme_layer != null and split_y > 10.0:
			if _theme_layer.has_method("set_board_rect"):
				_theme_layer.set_board_rect(b_rect, split_y)
			elif _theme_layer.has_method("set_split_y"):
				_theme_layer.set_split_y(split_y)
	if _board_split_overlay != null:
		_board_split_overlay.queue_redraw()

func _race_split_accent(race_id: String, alpha: float) -> Color:
	match race_id:
		"slaughter_orc":
			return Color(0.95, 0.24, 0.18, alpha)
		"treelord_elf":
			return Color(0.28, 0.90, 0.48, alpha)
		"rail_dwarf":
			return Color(0.96, 0.74, 0.24, alpha)
		_:
			return Color(0.84, 0.72, 0.44, alpha)

func _draw_board_split_overlay() -> void:
	if _board_split_overlay == null or _board_frame == null or _tiles.size() < 4:
		return
	var fr_pos: Vector2 = _board_frame.global_position
	var fr_size: Vector2 = _board_frame.size
	if fr_size.x < 40.0 or fr_size.y < 40.0:
		return
	var r1_bot: float = _tiles[1][0].global_position.y + _tiles[1][0].size.y
	var r2_top: float = _tiles[2][0].global_position.y
	var mid_y: float = (r1_bot + r2_top) * 0.5
	if mid_y <= fr_pos.y or mid_y >= fr_pos.y + fr_size.y:
		mid_y = fr_pos.y + fr_size.y * 0.5

	var p1_r: String = _theme_layer.p1_race if _theme_layer != null else _p1_race_pick
	var p2_r: String = _theme_layer.p2_race if _theme_layer != null else _p2_race_pick
	var top_col := _race_split_accent(p2_r, 0.92)
	var bot_col := _race_split_accent(p1_r, 0.92)

	var x0 := fr_pos.x + 2.0
	var x1 := fr_pos.x + fr_size.x - 2.0
	var y0 := fr_pos.y + 2.0
	var y1 := fr_pos.y + fr_size.y - 2.0

	# 상단 절반(적 진영: 1~2행) 보드 외곽선
	_board_split_overlay.draw_polyline(PackedVector2Array([
		Vector2(x0, mid_y), Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, mid_y)
	]), top_col, 4.0)
	# 하단 절반(아군 진영: 3~4행) 보드 외곽선
	_board_split_overlay.draw_polyline(PackedVector2Array([
		Vector2(x0, mid_y), Vector2(x0, y1), Vector2(x1, y1), Vector2(x1, mid_y)
	]), bot_col, 4.0)

	# 2행과 3행 사이 중앙 가로 전선 경계선 (가로선 하나만)
	_board_split_overlay.draw_line(Vector2(x0 - 8.0, mid_y), Vector2(x1 + 8.0, mid_y), Color(1.0, 0.92, 0.62, 0.96), 3.0)

	# 좌·중앙·우 경계 마름모 장식
	for mx in [x0, (x0 + x1) * 0.5, x1]:
		var pts := PackedVector2Array([
			Vector2(mx, mid_y - 6.0),
			Vector2(mx + 6.0, mid_y),
			Vector2(mx, mid_y + 6.0),
			Vector2(mx - 6.0, mid_y),
		])
		_board_split_overlay.draw_colored_polygon(pts, Color(1.0, 0.90, 0.55, 0.96))
		_board_split_overlay.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.16, 0.12, 0.08, 0.95), 1.5)

func _sync_all_board_visuals() -> void:
	_sync_tile_owners()
	# 더 이상 공존하지 않는 칸의 뒤집기 상태 정리
	for cell_pos in _flipped_cells.keys().duplicate():
		if not engine.is_cell_coexisting(cell_pos.x, cell_pos.y):
			_flipped_cells.erase(cell_pos)

	var ap := _active_human_player()
	var is_active_turn := engine.current_player == ap and engine.phase == GameEngine.Phase.PLAY and not engine.is_game_over and not _waiting_hotseat_confirm
	# 맥동은 턴/플레이어가 바뀐 직후에만 1회. 상시 _process 맥동은 사용하지 않는다.
	var pulse_on_turn_start := is_active_turn and (_last_pulsed_turn != engine.turn_number or _last_pulsed_player != ap)
	if pulse_on_turn_start:
		_last_pulsed_turn = engine.turn_number
		_last_pulsed_player = ap
	for tid in _tokens_by_id.keys():
		var tok: BoardToken = _tokens_by_id[tid]
		if is_instance_valid(tok) and tok.card_data != null:
			# 큐 재생 후에는 선택/공존 판정에 실제 보드 객체를 사용한다.
			var live_card := engine.find_card_on_board(tid).get("card") as CardData
			if live_card != null:
				tok.card_data = live_card
			tok.viewer_player = _hand_viewer_player
			var r := tok.grid_pos.x
			var c := tok.grid_pos.y
			var co_mode := engine.get_coexist_mode(r, c)
			var front_card := _get_front_card_at(r, c)
			var is_visible_face := (co_mode == "") or (front_card == tok.card_data)
			tok.visible = is_visible_face
			tok.set_selected_lift(false)
			tok.scale = Vector2.ONE
			tok.z_index = 42 if is_visible_face else 38
			tok.global_position = _get_token_slot_global_pos(r, c, tok.card_data.category)

			var has_act := is_active_turn and not engine.get_active_specs(tid).is_empty()
			if not has_act and is_active_turn and co_mode != "" and tok.card_data.category == CardData.Category.BUILDING:
				var housed_u := engine.get_unit_at(r, c)
				if housed_u != null and housed_u.owner == tok.card_data.owner:
					has_act = not engine.get_active_specs(housed_u.id).is_empty()
			var eff_spd := engine.get_effective_speed(tok.card_data, r, c) if tok.card_data.is_train() else -1
			tok.refresh(is_active_turn, has_act, ap, eff_spd, engine.turn_number)
			if pulse_on_turn_start:
				tok.pulse_actionable()
			var is_flipped: bool = bool(_flipped_cells.get(Vector2i(r, c), false))
			tok.set_coexist_badge(co_mode, is_flipped)
			var partner_c: CardData = null
			if co_mode != "":
				partner_c = engine.get_unit_at(r, c) if tok.card_data.category == CardData.Category.BUILDING else engine.get_building_at(r, c)
			tok.set_coexist_partner(partner_c, co_mode)
	_rebuild_active_buttons()

func _trigger_emerald_wave(with_flash: bool = true) -> void:
	sound_mgr.play_sfx("emerald_chime", 0.04, 1.0)
	var board_center := _board_frame.global_position + _board_frame.size * 0.5
	vfx_mgr.play_emerald_wave(board_center, maxf(_board_frame.size.x, _board_frame.size.y) * 0.85, with_flash)

func _show_opponent_card_reveal(card: CardData, action_tag: String) -> void:
	if _vfx_layer == null or card == null:
		return
	var wrap := VBoxContainer.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	wrap.add_theme_constant_override("separation", 6)
	wrap.position = Vector2(maxf(72.0, size.x * 0.08), maxf(120.0, size.y * 0.26))
	wrap.modulate = Color(1, 1, 1, 0)
	wrap.scale = Vector2(0.84, 0.84)

	var tag_lbl := Label.new()
	tag_lbl.text = action_tag
	tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_lbl.add_theme_font_size_override("font_size", 14)
	tag_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.48))
	tag_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.05, 0.96))
	tag_lbl.add_theme_constant_override("outline_size", 4)
	tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(tag_lbl)

	var cv := CardView.new()
	cv.is_preview_mode = true
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.setup(card, false, false)
	wrap.add_child(cv)

	_vfx_layer.add_child(wrap)

	var tw_in := wrap.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_in.tween_property(wrap, "modulate:a", 1.0, _dur(0.14))
	tw_in.tween_property(wrap, "scale", Vector2.ONE, _dur(0.18))
	await tw_in.finished
	await get_tree().create_timer(_dur(0.55)).timeout

	if is_instance_valid(wrap):
		var tw_out := wrap.create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw_out.tween_property(wrap, "modulate:a", 0.0, _dur(0.16))
		tw_out.tween_property(wrap, "position:y", wrap.position.y - 18.0, _dur(0.16))
		await tw_out.finished
	if is_instance_valid(wrap):
		wrap.queue_free()

func _push_history(icon_text: String, summary: String, border_col: Color) -> void:
	if _history_bar != null:
		_history_bar.push_entry(icon_text, summary, border_col)

func _rebuild_active_buttons() -> void:
	if _input_ctrl != null:
		_input_ctrl.rebuild_active_buttons()

func _flip_coexist_cell(cell: Vector2i) -> void:
	if not engine.is_cell_coexisting(cell.x, cell.y):
		return
	var cur_front := _get_front_card_at(cell.x, cell.y)
	var cur_tok: BoardToken = _tokens_by_id.get(cur_front.id) if cur_front != null else null
	sound_mgr.play_sfx("card_draw", 0.05)
	if is_instance_valid(cur_tok):
		await cur_tok.play_flip_out()
	_flipped_cells[cell] = not bool(_flipped_cells.get(cell, false))
	var new_front := _get_front_card_at(cell.x, cell.y)
	if new_front != null and _input_ctrl != null:
		_input_ctrl.selected_token_id = new_front.id
	_sync_all_board_visuals()
	var new_tok: BoardToken = _tokens_by_id.get(new_front.id) if new_front != null else null
	if is_instance_valid(new_tok):
		await new_tok.play_flip_in()
		_show_card_in_preview(new_front, cell)

func _update_deck_counts() -> void:
	var ap := _active_human_player()
	for cat in _draw_piles.keys():
		var info: Dictionary = _draw_piles[cat]
		var cnt := engine.get_deck_count(ap, cat)
		var count_lbl: Label = info["count_lbl"]
		var root: Control = info["root"]
		count_lbl.text = "남은 %d장" % cnt
		root.modulate = Color.WHITE if cnt > 0 else Color(0.45, 0.45, 0.48, 0.72)
		root.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if cnt > 0 else Control.CURSOR_ARROW

func _build_beam_picker_ui() -> void:
	_beam_picker_panel = PanelContainer.new()
	_beam_picker_panel.anchor_left = 0.265
	_beam_picker_panel.anchor_right = 0.79
	_beam_picker_panel.anchor_top = 0.015
	_beam_picker_panel.anchor_bottom = 0.015
	_beam_picker_panel.offset_bottom = 96.0
	_beam_picker_panel.z_index = 420
	_beam_picker_panel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.11, 0.06, 0.96)
	sb.border_color = Color(1.0, 0.84, 0.32, 0.98)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(10)
	_beam_picker_panel.add_theme_stylebox_override("panel", sb)
	add_child(_beam_picker_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_beam_picker_panel.add_child(vbox)

	var title := Label.new()
	title.text = "☀ 태양 사원 광선 — 발사할 행 또는 열을 선택하세요 (적 피해 1 / 아군 회복 1)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.52))
	vbox.add_child(title)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 6)
	vbox.add_child(btn_row)

	for r in GameEngine.ROWS:
		var btn := Button.new()
		btn.text = "%d행" % (r + 1)
		btn.custom_minimum_size = Vector2(58, 34)
		btn.modulate = Color(1.0, 0.94, 0.62)
		var row_idx: int = r
		btn.mouse_entered.connect(func() -> void: _highlight_beam_preview("row", row_idx))
		btn.mouse_exited.connect(_clear_beam_preview)
		btn.pressed.connect(func() -> void: _on_beam_line_selected("row", row_idx))
		btn_row.add_child(btn)

	var sep := VSeparator.new()
	btn_row.add_child(sep)

	for c in GameEngine.COLS:
		var btn := Button.new()
		btn.text = "%d열" % (c + 1)
		btn.custom_minimum_size = Vector2(58, 34)
		btn.modulate = Color(0.84, 0.96, 1.0)
		var col_idx: int = c
		btn.mouse_entered.connect(func() -> void: _highlight_beam_preview("col", col_idx))
		btn.mouse_exited.connect(_clear_beam_preview)
		btn.pressed.connect(func() -> void: _on_beam_line_selected("col", col_idx))
		btn_row.add_child(btn)

func _highlight_beam_preview(axis: String, index: int) -> void:
	_clear_beam_preview()
	var viewer := _active_human_player()
	var cells: Array[Vector2i] = []
	if axis == "row":
		for c in GameEngine.COLS:
			cells.append(Vector2i(index, c))
	else:
		for r in GameEngine.ROWS:
			cells.append(Vector2i(r, index))
	for cell in cells:
		var t := get_tile(cell.x, cell.y)
		if t == null:
			continue
		var card := engine.get_card_at(cell.x, cell.y)
		if card == null:
			t.set_highlight(BoardTile.Highlight.MOVE)
		elif card.owner == viewer:
			t.set_highlight(BoardTile.Highlight.HEAL_BUFF)
			t.set_role_ring("ally", 0)
		else:
			t.set_highlight(BoardTile.Highlight.ATTACK)
			t.set_role_ring("enemy", 0)

func _clear_beam_preview() -> void:
	_clear_tile_targeting()

func _on_beam_line_selected(axis: String, index: int) -> void:
	if not _can_player_interact() or not engine.has_pending_turn_start_beams():
		return
	_clear_beam_preview()
	if _beam_picker_panel != null:
		_beam_picker_panel.visible = false
	var evs := dispatch_command(MatchCommandScript.make_resolve_beam(_active_human_player(), axis, index))
	if not evs.is_empty():
		event_player.enqueue(evs)
	else:
		_refresh_controls_state()

## --- 2단계 대상 안내 바 / 타일 targeting 상태 정리 ---

func _sync_target_step_bar() -> void:
	if _target_step_bar == null or _input_ctrl == null:
		return
	_sync_action_panel()
	var spec: Dictionary = _input_ctrl.get_pending_target_spec()
	if spec.is_empty():
		_target_step_bar.clear()
		return
	var steps_data: Array = spec.get("steps_data", [])
	if steps_data.is_empty():
		_target_step_bar.clear()
		return
	_target_step_bar.update_steps(steps_data, int(spec.get("step", 1)) - 1, spec.get("completed_steps", []))

func _on_target_cancel_requested() -> void:
	if _input_ctrl != null:
		_input_ctrl.cancel_all()
		_input_ctrl.selected_token_id = -1
		_rebuild_active_buttons()
	if _preview_panel != null:
		_preview_panel.clear_preview()
	if _target_step_bar != null:
		_target_step_bar.clear()
	_refresh_controls_state()

func _clear_tile_targeting() -> void:
	for r in GameEngine.ROWS:
		for c in GameEngine.COLS:
			var t := get_tile(r, c)
			if t == null:
				continue
			t.set_highlight(BoardTile.Highlight.NONE)
			t.set_role_ring("", 0)
			t.set_source_marker(false)
			t.set_hover_emphasis(false)
	for tid in _tokens_by_id.keys():
		var tok: BoardToken = _tokens_by_id[tid]
		if is_instance_valid(tok):
			tok.set_target_marker("", 0, "")

func _refresh_controls_state() -> void:
	_update_deck_counts()
	var can_act := _can_player_interact()
	var has_beam := can_act and engine.has_pending_turn_start_beams()
	var is_draw := can_act and not has_beam and engine.phase == GameEngine.Phase.DRAW
	var is_play := can_act and not has_beam and engine.phase == GameEngine.Phase.PLAY

	if _beam_picker_panel != null:
		_beam_picker_panel.visible = has_beam
	if _draw_overlay != null:
		_draw_overlay.visible = is_draw

	if _surrender_btn != null:
		_surrender_btn.disabled = engine.is_game_over or event_player.is_playing or _net_pending_request
	if _grave_btn != null:
		_grave_btn.tooltip_text = "묘지 (%d/%d)" % [engine.graveyard[1].size(), engine.graveyard[2].size()]

	_player_hand.update_playability(is_play)

	if engine.is_game_over:
		var res := "무승부" if engine.winner == -1 else ("P1 승리" if engine.winner == 1 else "P2 승리")
		_phase_hint_label.text = "게임 종료! (%s)" % res
	elif _net_pending_request:
		_phase_hint_label.text = "서버 승인 대기 중..."
	elif event_player.is_playing:
		_phase_hint_label.text = "전장 연출 재생 중..."
	elif has_beam:
		_phase_hint_label.text = "태양 사원 광선: 발사할 행 또는 열을 선택하세요."
	elif is_draw:
		_phase_hint_label.text = "드로우 턴: 카드 뭉치 1개를 선택하세요."
	elif is_play:
		if engine.forced_reckoning_final_turn:
			_phase_hint_label.text = "강제계가 최종 턴! 종료 시 점령칸 수로 승패 판정"
		elif engine.exhaustion_final_turn:
			_phase_hint_label.text = "양쪽 덱 소진! 이번 턴 종료 시 점령 칸 비교로 게임 종료"
		else:
			_phase_hint_label.text = "플레이 페이즈: 카드를 보드로 드래그하거나 기물을 드래그해 이동/공격하세요."

	_sync_target_step_bar()

func _show_banner(text: String, hold_sec: float) -> void:
	if _overlays != null:
		await _overlays.show_banner(text, hold_sec)

func _show_warning_notice(msg: String) -> void:
	if _match_mode == "tutorial" and TutorialGuide.is_guided_stage(_tutorial_stage_idx) and not _tutorial_cleared:
		_handle_tutorial_wrong_current(msg)
		return
	if msg == "" or _overlays == null:
		return
	_overlays.show_warning(msg)
	sound_mgr.play_sfx("shield_block", 0.02, -4.0)

func _show_vs_intro(p1_race_name: String, p2_race_name: String) -> void:
	if _overlays == null:
		return
	if _match_mode == "local_2p":
		await _overlays.show_vs_intro("P1 · %s" % p1_race_name, "P2 · %s" % p2_race_name, _speed_mult)
	else:
		var p1_order := "선공" if engine.first_player == 1 else "후공"
		var p2_order := "선공" if engine.first_player == 2 else "후공"
		var p2_tag := "P2" if _match_mode == "online_pvp" else "AI"
		await _overlays.show_vs_intro("P1 (%s) · %s" % [p1_order, p1_race_name], "%s (%s) · %s" % [p2_tag, p2_order, p2_race_name], _speed_mult)

func _show_hero_cutin(hero_card: CardData) -> void:
	if _overlays == null:
		return
	if sound_mgr != null:
		sound_mgr.play_race_hero_bgm(hero_card.race, 0.45)
	await _overlays.show_hero_cutin(hero_card, _speed_mult)

func _open_graveyard_modal() -> void:
	if _overlays != null:
		_overlays.open_graveyard_modal(engine, _active_human_player())

func _show_result_modal(w: int, reason: String) -> void:
	if _overlays != null:
		var sess := load("res://scripts/core/GameSession.gd") as GDScript
		var review := _build_practice_review(w, _active_human_player()) if sess.tutorial_practice and _match_mode == "ai" else ""
		_overlays.show_result_modal(w, reason, engine, _match_mode == "local_2p", _active_human_player(), review)


func _build_practice_review(winner: int, viewer: int) -> String:
	var positives: Array[String] = []
	var next_steps: Array[String] = []
	var attack_count := int(_practice_choice_counts.get(str(GameEvent.Type.ATTACK), 0))
	var move_count := int(_practice_choice_counts.get(str(GameEvent.Type.MOVE), 0))
	var magic_count := int(_practice_choice_counts.get(str(GameEvent.Type.SPELL_CAST), 0))
	var grow_count := int(_practice_choice_counts.get(str(GameEvent.Type.GROW), 0))
	if attack_count > 0:
		positives.append("공격 %d회로 상대 전력에 압박을 줬어요." % attack_count)
	if move_count > 0:
		positives.append("이동 %d회로 유리한 위치를 만들었어요." % move_count)
	if magic_count > 0:
		positives.append("마법 %d회로 필요한 순간에 개입했어요." % magic_count)
	if grow_count > 0:
		positives.append("성장 효과를 활용해 장기 전개를 준비했어요.")
	if positives.is_empty():
		positives.append("보드와 손패를 살피며 첫 실전을 마쳤어요.")
	if attack_count == 0:
		next_steps.append("공격 가능한 상대가 보이면 공격으로 위협을 줄여 보세요.")
	if move_count == 0:
		next_steps.append("전진이나 측면 이동으로 다음 턴 선택지를 넓혀 보세요.")
	if magic_count == 0:
		next_steps.append("위험한 적이나 막힌 전선을 마법으로 바꿀 수 있는지 살펴보세요.")
	var outcome := "승리한" if winner == viewer else ("비긴" if winner == -1 else "패배한")
	var positive_text := ""
	for item in positives:
		positive_text += (" " if positive_text != "" else "") + item
	var review := "연습 복기 · %s 대전\n잘한 점: %s" % [outcome, positive_text]
	if not next_steps.is_empty():
		review += "\n다음에 시도할 점: %s" % next_steps[0]
		if next_steps.size() > 1:
			review += " " + next_steps[1]
	return review

func _on_net_match_initialized(events: Array) -> void:
	_p1_race_pick = str(engine.races.get(1, _p1_race_pick))
	_p2_race_pick = str(engine.races.get(2, _p2_race_pick))
	if sound_mgr != null:
		sound_mgr.play_race_battle_bgm(str(engine.races.get(_active_human_player(), _p1_race_pick)), 0.35)
	_apply_board_perspective()
	if _turn_label != null:
		var is_my_init_turn := (engine.current_player == _active_human_player())
		_turn_label.text = "턴 %d — %s" % [engine.turn_number, "내 턴" if is_my_init_turn else "상대 턴"]
	for r in GameEngine.ROWS:
		for c in GameEngine.COLS:
			if _tiles.size() > r and _tiles[r].size() > c:
				_tiles[r][c].set_coord_label_visible(true)
	var typed_evs: Array[GameEvent] = []
	for ev in events:
		if ev is GameEvent:
			typed_evs.append(ev)
	event_player.enqueue(typed_evs)

func _on_net_remote_events(events: Array) -> void:
	var typed_evs: Array[GameEvent] = []
	for ev in events:
		if ev is GameEvent:
			typed_evs.append(ev)
	if not typed_evs.is_empty():
		event_player.enqueue(typed_evs)

func _on_net_desync(seq: int, _expected_hash: String, _actual_hash: String) -> void:
	_show_warning_notice("네트워크 동기화 불일치 감지 (seq %d)" % seq)

func _on_net_peer_error(reason: String) -> void:
	_show_warning_notice("네트워크 오류: %s" % reason)

func _on_net_command_rejected(seq: int, reason: String) -> void:
	_show_warning_notice("행동이 서버에서 거부되었습니다 (seq %d): %s" % [seq, reason])

func _on_net_pending_request_changed(pending: bool) -> void:
	_net_pending_request = pending
	if pending:
		_cancel_drag()
		_cancel_pending_target()
		if _input_ctrl != null:
			_input_ctrl.selected_token_id = -1
			_rebuild_active_buttons()
	_refresh_controls_state()

func _on_net_peer_disconnected(_reason: String) -> void:
	if _match_mode != "online_pvp" or engine == null or engine.is_game_over:
		return
	_cancel_drag()
	_cancel_pending_target()
	var local_p := _active_human_player()
	var disconnected_p := 2 if local_p == 1 else 1
	var evs := engine.forfeit_by_disconnect(disconnected_p)
	if not evs.is_empty():
		event_player.enqueue(evs)

func _get_mage_attack_sfx(attacker: CardData) -> String:
	if attacker == null:
		return ""
	if attacker.card_id == "elf_wind_priest" or attacker.meta.has("priest_spirit_summon"):
		return "wind_attack"
	if attacker.card_id == "elf_sun_priest" or attacker.meta.has("priest_sun_pulse"):
		return "solar_attack"
	if attacker.card_id == "elf_forest_priest" or attacker.meta.has("priest_plant_seed"):
		return "forest_attack"
	return ""

func _play_basic_attack_hit_sfx(attacker: CardData, vol_offset_db: float = 1.0) -> void:
	var sfx_key := "attack_hit"
	var pitch_jitter := 0.08
	if attacker != null and attacker.race == "rail_dwarf" and attacker.is_train():
		sfx_key = "attack_metal"
		pitch_jitter = 0.06
	elif attacker != null and attacker.race == "slaughter_orc" and (attacker.category == CardData.Category.UNIT or attacker.is_hero()):
		sfx_key = "attack_heavy"
		pitch_jitter = 0.06
	var attacker_name := attacker.name if attacker != null else "null"
	var attacker_race := attacker.race if attacker != null else "null"
	print("공격자:", attacker_name, "종족:", attacker_race, "선택된SFX:", sfx_key)
	sound_mgr.play_sfx(sfx_key, pitch_jitter, vol_offset_db)

class SettingsGearDecal extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(24, 24)
		size = Vector2(24, 24)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Vector2(12, 12)
		draw_circle(c + Vector2(1, 1.5), 9.0, Color(0.04, 0.04, 0.05, 0.65))
		for i: int in 8:
			var ang := float(i) * TAU / 8.0
			draw_line(c + Vector2(cos(ang), sin(ang)) * 5.0, c + Vector2(cos(ang), sin(ang)) * 10.0, Color(0.86, 0.72, 0.36), 3.0)
		draw_circle(c, 6.8, Color(0.76, 0.62, 0.30))
		draw_arc(c, 6.8, 0.0, TAU, 16, Color(1.0, 0.94, 0.72), 1.3)
		draw_circle(c, 2.8, Color(0.16, 0.14, 0.12))
