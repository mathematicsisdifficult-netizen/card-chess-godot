class_name BattleInputController
extends Node

const TutorialGuide := preload("res://scripts/core/TutorialGuide.gd")
const TargetGuideAdapter := preload("res://scripts/ui/TargetGuideAdapter.gd")

## BattleScene에서 분리된 입력 / 드래그 / 타겟팅 / 전투·마법 미리보기 / 액티브 버튼 전담 컨트롤러
## - 손패 카드 드래그, 보드 토큰 이동·공격 드래그, 2단계 마법/액티브 대상 지정
## - 공격 및 마법 타겟 호버 시 예상 결과 배지 표시

enum DragMode { NONE, HAND_CARD, BOARD_TOKEN }

var _battle: BattleScene

var selected_token_id: int = -1
var _pending_target: Dictionary = {} # { "kind": "active"|"spell2", ... }
var _destructive_flags := {}
var _destructive_pending: String = ""

var _drag_mode: DragMode = DragMode.NONE
var _dragged_card_view: CardView = null
var _dragged_token: BoardToken = null
var _valid_play_cells: Array[Vector2i] = []
var _valid_move_cells: Array[Vector2i] = []
var _valid_attack_cells: Array[Vector2i] = []
var _hover_cell: Vector2i = Vector2i(-1, -1)


func setup(battle: BattleScene) -> void:
	_battle = battle


func is_pending_target() -> bool:
	return not _pending_target.is_empty()


func cancel_all() -> void:
	cancel_drag()
	cancel_pending_target()


func on_hand_card_drag_started(card_view: CardView) -> void:
	if _battle == null:
		return
	if _battle.event_player.is_playing or _battle.engine.is_game_over or _battle._waiting_hotseat_confirm or _battle._tutorial_cleared:
		return
	if _battle._tutorial_demo_active or _battle._tutorial_wrong_active:
		return
	if is_instance_valid(card_view) and card_view.card_data != null and _battle._preview_panel != null:
		selected_token_id = -1
		rebuild_active_buttons()
		_battle._preview_panel.show_card(card_view.card_data, false)
	var ap := _battle._active_human_player()
	if _battle.engine.current_player != ap or _battle.engine.phase != GameEngine.Phase.PLAY:
		_battle._show_warning_notice(_battle.engine.explain_cannot_play_card(ap, card_view.card_data, -1, -1))
		return
	if _battle._match_mode == "tutorial" and TutorialGuide.is_guided_stage(_battle._tutorial_stage_idx):
		var sol := TutorialGuide.get_solution(_battle._tutorial_stage_idx, _battle._tutorial_step_idx)
		var cur := _battle._tutorial_solution_cursor
		var ok_card := cur >= 0 and cur < sol.size() and str(sol[cur].get("kind", "")) == "play" and str(sol[cur].get("card_id", "")) == card_view.card_data.card_id
		if not ok_card:
			_battle._handle_tutorial_wrong({"kind": "play", "card_id": card_view.card_data.card_id})
			return

	cancel_drag()
	_drag_mode = DragMode.HAND_CARD
	_dragged_card_view = card_view
	card_view.is_dragging = true
	card_view.z_index = 250

	_valid_play_cells = _battle.engine.get_valid_play_cells(ap, card_view.card_data)
	if _valid_play_cells.is_empty():
		var reason := _battle.engine.explain_cannot_play_card(ap, card_view.card_data, -1, -1)
		cancel_drag()
		_battle._show_warning_notice(reason)
		return

	var is_magic := card_view.card_data.category == CardData.Category.MAGIC
	var is_summon_magic: bool = is_magic and card_view.card_data.meta.get("magic_type", "") == "summon"
	var is_targeted_magic: bool = is_magic and not is_summon_magic
	var spell_kind := str(card_view.card_data.meta.get("spell_kind", "damage"))
	var is_damage_magic: bool = is_targeted_magic and spell_kind in [
		"damage", "destroy_damaged_unit", "slaughter_grant", "destroy_building", "eviction_order", "thunder_dot", "head_on_collision"
	]
	var h_type: int = BoardTile.Highlight.SUMMON
	if is_damage_magic:
		h_type = BoardTile.Highlight.ATTACK
	elif is_targeted_magic and spell_kind in ["heal", "accelerate_train", "solar_wind"]:
		h_type = BoardTile.Highlight.HEAL_BUFF
	var actor := _battle._active_human_player()
	var role: String = "empty"
	if is_damage_magic:
		role = "ally" if spell_kind == "head_on_collision" else "enemy"
	elif is_targeted_magic and spell_kind in ["heal", "accelerate_train", "solar_wind"]:
		role = "ally"
	var steps_data := TargetGuideAdapter.build_steps(card_view.card_data, "", [_valid_play_cells], _battle.engine, actor)
	var marker_effect: String = "summon"
	if is_damage_magic:
		marker_effect = "damage"
	elif h_type == BoardTile.Highlight.HEAL_BUFF:
		marker_effect = "heal"
	if not steps_data.is_empty():
		marker_effect = str(steps_data[0].get("effect", marker_effect))
	for pos in _valid_play_cells:
		var tile := _tile(pos)
		if tile == null:
			continue
		tile.set_highlight(h_type)
		tile.set_role_ring(role if steps_data.is_empty() else str(steps_data[0].get("role", role)), 0)
		var tok := _token_at_cell(pos)
		if tok != null:
			var occupant := _battle.engine.get_card_at(pos.x, pos.y)
			var shape := "summon"
			if occupant != null:
				shape = "buff" if occupant.owner == actor else "damage"
			tok.set_target_marker(role if steps_data.is_empty() else str(steps_data[0].get("role", role)), 0, marker_effect, shape)

	if is_targeted_magic:
		var start := card_view.global_position + card_view.size * 0.5
		_battle._targeting_arrow.begin(start, Color(0.98, 0.30, 0.25) if is_damage_magic else Color(0.28, 0.92, 0.52))


func on_tile_pressed(cell: Vector2i) -> void:
	if _battle == null or not _pending_target.is_empty():
		return
	var front := _battle._get_front_card_at(cell.x, cell.y)
	if front != null:
		var tok: BoardToken = _battle._tokens_by_id.get(front.id)
		if is_instance_valid(tok):
			on_token_drag_started(tok)
	else:
		selected_token_id = -1
		rebuild_active_buttons()
		_battle._preview_panel.clear_preview()


func on_tile_hovered(cell: Vector2i, is_hovering: bool) -> void:
	if _battle == null:
		return
	if not _pending_target.is_empty():
		if is_hovering:
			_clear_hover_emphasis()
			var valid: Array = _pending_target.get("valid_cells", [])
			if valid.has(cell):
				var t := _tile(cell)
				if t != null:
					t.set_hover_emphasis(true)
			_update_target_preview_badge(cell)
		else:
			_clear_hover_emphasis()
			_hide_preview_badge()
		return
	if _battle._preview_panel == null:
		return
	if _drag_mode != DragMode.NONE:
		return
	if is_hovering:
		var front := _battle._get_front_card_at(cell.x, cell.y)
		if front != null:
			_battle._show_card_in_preview(front, cell)
	else:
		_battle._restore_or_clear_preview()


func on_token_drag_started(token: BoardToken) -> void:
	if _battle == null:
		return
	if _battle.event_player.is_playing or _battle.engine.is_game_over or not _pending_target.is_empty():
		return
	if _battle._tutorial_demo_active or _battle._tutorial_wrong_active:
		return
	if token.card_data == null:
		return

	# 공존 칸은 아군/적군 모두 클릭 시 뒤집기 버튼(아군은 액티브 버튼 포함) 표시
	selected_token_id = token.card_data.id
	_battle._show_card_in_preview(token.card_data, token.grid_pos)
	rebuild_active_buttons()

	var ap := _battle._active_human_player()
	if _battle.engine.current_player != ap or _battle.engine.phase != GameEngine.Phase.PLAY:
		if token.card_data.owner == ap:
			_battle._show_warning_notice("주의!: 드로우 단계입니다. 먼저 우측 더미에서 카드를 1장 뽑으세요.")
		return

	if token.card_data.owner != ap:
		return

	if not token.card_data.can_act():
		if _battle.engine.get_active_specs(token.card_data.id).is_empty() and not _battle.engine.is_cell_coexisting(token.grid_pos.x, token.grid_pos.y):
			_battle._show_warning_notice(_battle.engine.explain_cannot_board_action(token.card_data.id, -1, -1))
		return

	cancel_drag()
	_drag_mode = DragMode.BOARD_TOKEN
	_dragged_token = token
	_valid_move_cells = _battle.engine.get_valid_moves(token.card_data.id)
	_valid_attack_cells = _battle.engine.get_valid_attacks(token.card_data.id)

	# 이동 가능 = 초록 칸, 공격 가능 = 빨강 십자. 한 칸이 둘 다면 초록 위에 빨강 십자를 겹쳐 그린다.
	var green_cells: Dictionary = {}
	for pos in _valid_move_cells:
		green_cells[pos] = true
	var attack_cells: Dictionary = {}
	for pos in _valid_attack_cells:
		attack_cells[pos] = true
	for pos in green_cells:
		var move_tile := _tile(pos)
		if move_tile != null:
			move_tile.set_target_flags(true, attack_cells.has(pos))
	for pos in attack_cells:
		var attack_tile := _tile(pos)
		if attack_tile != null:
			if not green_cells.has(pos):
				attack_tile.set_target_flags(false, true)
			attack_tile.set_role_ring("enemy", 0)
		var tok_target := _token_at_cell(pos)
		if tok_target != null:
			tok_target.set_target_marker("enemy", 0, "damage", "damage")
	var src_tile := _tile(token.grid_pos)
	if src_tile != null:
		src_tile.set_source_marker(true)

	_battle._targeting_arrow.begin(token.get_center_global(), Color(0.26, 0.76, 0.94))


func handle_input(event: InputEvent) -> void:
	if _battle == null:
		return
	if _battle._overlays != null and _battle._overlays.is_blocking_input():
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if _battle._history_bar != null and _battle._history_bar.is_log_popup_open():
			_battle._history_bar.close_log_popup()
			return
		# ESC = 전체 취소
		cancel_all()
		if selected_token_id > 0 or (_battle._preview_panel != null and _battle._preview_panel.visible):
			selected_token_id = -1
			rebuild_active_buttons()
			_battle._preview_panel.clear_preview()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		# 우클릭 = 2단계에서는 한 단계 뒤로, 그 외에는 전체 취소
		if _step_back_pending():
			return
		cancel_all()
		if selected_token_id > 0 or (_battle._preview_panel != null and _battle._preview_panel.visible):
			selected_token_id = -1
			rebuild_active_buttons()
			_battle._preview_panel.clear_preview()
		return

	# 액티브 / 2단계 마법 타겟 클릭 모드 처리 (단일 진입점 + 이벤트 소비)
	if not _pending_target.is_empty():
		# PLAY 단계가 아니거나 플레이어 조작 불가 상태(드로우 단계·상대 턴·연출 중)면 타겟 대기 자동 해제
		if not _battle._can_player_interact() or _battle.engine.phase != GameEngine.Phase.PLAY:
			cancel_pending_target()
			return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var cell := _get_tile_under_global_pos(_battle.get_global_mouse_position())
			if cell != Vector2i(-1, -1):
				_battle.get_viewport().set_input_as_handled()
				_handle_pending_target_click(cell)
		return

	if _drag_mode == DragMode.NONE:
		return

	if event is InputEventMouseMotion:
		var mpos := _battle.get_global_mouse_position()
		var hover_cell := _get_tile_under_global_pos(mpos)
		# 유효 칸 호버 강조 (드래그 중에도 갱신, 상태 변경 시에만 redraw)
		_clear_hover_emphasis()
		if _valid_play_cells.has(hover_cell) or _valid_move_cells.has(hover_cell) or _valid_attack_cells.has(hover_cell):
			var ht := _tile(hover_cell)
			if ht != null:
				ht.set_hover_emphasis(true)

		if _drag_mode == DragMode.HAND_CARD and is_instance_valid(_dragged_card_view):
			var card := _dragged_card_view.card_data
			var is_targeted_magic: bool = card.category == CardData.Category.MAGIC \
				and card.meta.get("magic_type", "") != "summon"
			if is_targeted_magic:
				var s_kind := str(card.meta.get("spell_kind", "damage"))
				var is_dmg := s_kind in ["damage", "destroy_damaged_unit", "slaughter_grant", "destroy_building", "eviction_order"]
				_battle._targeting_arrow.update_target(mpos, Color(0.98, 0.28, 0.24) if is_dmg else Color(0.28, 0.95, 0.52))
				_update_spell_preview_badge(card, hover_cell, _valid_play_cells.has(hover_cell))
			else:
				_dragged_card_view.global_position = mpos - _dragged_card_view.size * 0.5
				_dragged_card_view.rotation = 0.0
				_dragged_card_view.scale = Vector2(0.85, 0.85)
		elif _drag_mode == DragMode.BOARD_TOKEN:
			var is_atk_hover := _valid_attack_cells.has(hover_cell)
			var col := Color(0.98, 0.28, 0.24) if is_atk_hover else Color(0.28, 0.95, 0.52)
			_battle._targeting_arrow.update_target(mpos, col)
			_update_attack_preview_badge(hover_cell, is_atk_hover)

	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var drop_cell := _get_tile_under_global_pos(_battle.get_global_mouse_position())
		_finish_drag(drop_cell)


func _finish_drag(drop_cell: Vector2i) -> void:
	var events: Array[GameEvent] = []
	var warn_msg := ""

	var ap := _battle._active_human_player()
	if _drag_mode == DragMode.HAND_CARD and is_instance_valid(_dragged_card_view):
		var card := _dragged_card_view.card_data
		if drop_cell != Vector2i(-1, -1):
			if _valid_play_cells.has(drop_cell):
				if card.category == CardData.Category.MAGIC and bool(card.meta.get("two_step", false)):
					cancel_drag()
					var s_kind: String = str(card.meta.get("spell_kind", ""))
					_begin_pending_target({
						"kind": "spell2",
						"card_id": card.id,
						"card": card,
						"t1": drop_cell,
						"valid_cells": _battle.engine.get_valid_second_targets(ap, card, drop_cell.x, drop_cell.y),
						"steps": 2,
						"highlight": BoardTile.Highlight.ATTACK if s_kind == "head_on_collision" else BoardTile.Highlight.HEAL_BUFF,
					})
					return
				var play_action := {
					"kind": "play",
					"card_id": card.card_id,
					"hand_index": _battle.engine.hands[ap].find(card),
					"to": drop_cell,
				}
				var p_gate := _battle.try_tutorial_action(play_action)
				if p_gate == _battle.TutorialGate.WRONG or p_gate == _battle.TutorialGate.BUSY:
					cancel_drag()
					return
				events = _battle.engine.play_card(ap, card.id, drop_cell.x, drop_cell.y)
			else:
				if _battle._match_mode == "tutorial" and TutorialGuide.is_guided_stage(_battle._tutorial_stage_idx):
					cancel_drag()
					_battle._handle_tutorial_wrong({"kind": "play", "card_id": card.card_id, "to": drop_cell})
					return
				warn_msg = _battle.engine.explain_cannot_play_card(ap, card, drop_cell.x, drop_cell.y)
	elif _drag_mode == DragMode.BOARD_TOKEN and is_instance_valid(_dragged_token):
		var cid := _dragged_token.card_data.id
		var c_str_id := _dragged_token.card_data.card_id
		var c_name := _dragged_token.card_data.name
		var orig_pos := _dragged_token.grid_pos
		if drop_cell != Vector2i(-1, -1) and drop_cell != orig_pos:
			if _valid_attack_cells.has(drop_cell):
				var a_gate := _battle.try_tutorial_action({
					"kind": "attack",
					"card_id": c_str_id,
					"card_name": c_name,
					"from": orig_pos,
					"to": drop_cell,
				})
				if a_gate == _battle.TutorialGate.WRONG or a_gate == _battle.TutorialGate.BUSY:
					cancel_drag()
					return
				events = _battle.engine.attack_piece(cid, drop_cell.x, drop_cell.y)
			elif _valid_move_cells.has(drop_cell):
				var m_gate := _battle.try_tutorial_action({
					"kind": "move",
					"card_id": c_str_id,
					"card_name": c_name,
					"from": orig_pos,
					"to": drop_cell,
				})
				if m_gate == _battle.TutorialGate.WRONG or m_gate == _battle.TutorialGate.BUSY:
					cancel_drag()
					return
				events = _battle.engine.move_piece(cid, drop_cell.x, drop_cell.y)
			else:
				if _battle._match_mode == "tutorial" and TutorialGuide.is_guided_stage(_battle._tutorial_stage_idx):
					cancel_drag()
					_battle._handle_tutorial_wrong({"kind": "move", "card_id": c_str_id, "card_name": c_name, "from": orig_pos, "to": drop_cell})
					return
				warn_msg = _battle.engine.explain_cannot_board_action(cid, drop_cell.x, drop_cell.y)

	var played_hand_card := (_drag_mode == DragMode.HAND_CARD and not events.is_empty())
	cancel_drag()
	if played_hand_card and _battle._preview_panel != null:
		_battle._preview_panel.clear_preview()
	if warn_msg != "":
		_battle._show_warning_notice(warn_msg)
	if not events.is_empty():
		_battle.event_player.enqueue(events)


func cancel_drag() -> void:
	if is_instance_valid(_dragged_card_view):
		_dragged_card_view.is_dragging = false
		_dragged_card_view.animate_to_rest(0.18)
	_dragged_card_view = null
	_dragged_token = null
	_drag_mode = DragMode.NONE
	_valid_play_cells.clear()
	_valid_move_cells.clear()
	_valid_attack_cells.clear()
	if _battle == null:
		return
	if _battle._targeting_arrow != null:
		_battle._targeting_arrow.stop()
	_hide_preview_badge()
	_clear_target_visuals()


func _get_tile_under_global_pos(gpos: Vector2) -> Vector2i:
	for r in GameEngine.ROWS:
		for c in GameEngine.COLS:
			var tile: BoardTile = _battle._tiles[r][c]
			if tile.get_global_rect().has_point(gpos):
				return _battle.view_to_grid(r, c)
	return Vector2i(-1, -1)


## --- 보드 시점(뒤집힘) 대응 공통 헬퍼 & 용도별 하이라이트 적용 ---

func _tile(cell: Vector2i) -> BoardTile:
	if _battle == null:
		return null
	return _battle.get_tile(cell.x, cell.y)


func _token_at_cell(cell: Vector2i) -> BoardToken:
	if _battle == null:
		return null
	var front := _battle._get_front_card_at(cell.x, cell.y)
	if front == null:
		return null
	var tok: BoardToken = _battle._tokens_by_id.get(front.id)
	return tok if is_instance_valid(tok) else null


func _role_of(cell: Vector2i, actor: int) -> String:
	if _battle == null:
		return "empty"
	var c := _battle.engine.get_card_at(cell.x, cell.y)
	if c == null:
		return "empty"
	return "ally" if c.owner == actor else "enemy"


func get_pending_target_spec() -> Dictionary:
	return _pending_target


func _clear_hover_emphasis() -> void:
	if _battle == null:
		return
	for r in GameEngine.ROWS:
		for c in GameEngine.COLS:
			var t := _battle.get_tile(r, c)
			if t != null:
				t.set_hover_emphasis(false)


func _hide_preview_badge() -> void:
	if _battle != null and _battle._attack_preview_badge != null:
		_battle._attack_preview_badge.visible = false


func _clear_target_visuals() -> void:
	if _battle == null:
		return
	for r in GameEngine.ROWS:
		for c in GameEngine.COLS:
			var t := _battle.get_tile(r, c)
			if t != null:
				t.set_highlight(BoardTile.Highlight.NONE)
				t.set_role_ring("", 0)
				t.set_source_marker(false)
				t.set_hover_emphasis(false)
	for tid in _battle._tokens_by_id.keys():
		var tok: BoardToken = _battle._tokens_by_id[tid]
		if is_instance_valid(tok):
			tok.set_target_marker("", 0, "")


func _apply_target_cells(cells: Array, role: String, step: int, effect: String, kind: String) -> void:
	var h := TargetGuideAdapter.base_highlight(role, effect, kind)
	var actor := _battle._active_human_player()
	for pos in cells:
		var t := _tile(pos)
		if t == null:
			continue
		t.set_highlight(h)
		t.set_role_ring(role, step)
		var tok := _token_at_cell(pos)
		if tok != null:
			var occupant := _battle.engine.get_card_at(pos.x, pos.y)
			# 칸 하이라이트: 소환/이동/배치=초록 채우기, 공격=빨강 십자, 회복/버프=기존 초록 십자.
			var shape := "summon"
			if occupant != null:
				shape = "buff" if occupant.owner == actor else "damage"
			tok.set_target_marker(role, step, effect, shape)


func _update_attack_preview_badge(hover_cell: Vector2i, is_atk_hover: bool) -> void:
	if not is_atk_hover or not is_instance_valid(_dragged_token) or hover_cell == Vector2i(-1, -1):
		_hide_preview_badge()
		return
	_show_outcome_badge(_dragged_token.card_data, hover_cell)


func _show_outcome_badge(attacker: CardData, cell: Vector2i) -> void:
	var badge := _battle._attack_preview_badge
	if badge == null or attacker == null:
		return
	var out := _battle.engine.preview_attack_outcome(attacker, cell.x, cell.y)
	if out.is_empty():
		_hide_preview_badge()
		return

	var total_dmg: int = int(out["total_dmg"])
	var def_before: int = int(out["def_before"])
	var def_after: int = int(out["def_after"])
	var hp_before: int = int(out["hp_before"])
	var hp_after: int = int(out["hp_after"])
	var hp_dmg: int = int(out["hp_dmg"])
	var is_effect_dmg: bool = bool(out["is_effect_dmg"])

	if bool(out["lethal"]):
		badge.text = "처치! (%d 피해)" % total_dmg
	elif def_before > 0 and not is_effect_dmg:
		badge.text = "DEF %d→%d  |  HP %d→%d" % [def_before, def_after, hp_before, hp_after]
	else:
		badge.text = "HP %d → %d (-%d)" % [hp_before, hp_after, hp_dmg]

	var center_tile := _tile(cell)
	if center_tile == null:
		_hide_preview_badge()
		return
	badge.visible = true
	badge.global_position = center_tile.get_center_global() + Vector2(-badge.size.x * 0.5, -72.0)


func _source_card_for_pending() -> CardData:
	if _pending_target.is_empty():
		return null
	var kind := str(_pending_target.get("kind", ""))
	if kind == "spell2":
		var c: CardData = _pending_target.get("card")
		return c
	var cid := int(_pending_target.get("card_id", -1))
	var found := _battle.engine.find_card_on_board(cid)
	return found.get("card") as CardData if not found.is_empty() else null


func _update_target_preview_badge(cell: Vector2i) -> void:
	var badge := _battle._attack_preview_badge
	if badge == null or _pending_target.is_empty():
		return
	var valid: Array = _pending_target.get("valid_cells", [])
	if cell == Vector2i(-1, -1) or not valid.has(cell):
		_hide_preview_badge()
		return
	var actor := _battle._active_human_player()
	var role := _role_of(cell, actor)
	var src := _source_card_for_pending()
	if role == "enemy" and src != null:
		_show_outcome_badge(src, cell)
		return
	var steps_data: Array = _pending_target.get("steps_data", [])
	var idx: int = clampi(int(_pending_target.get("step", 1)) - 1, 0, maxi(0, steps_data.size() - 1))
	var label: String = "대상"
	if idx < steps_data.size():
		label = str(steps_data[idx].get("label", "대상"))
	badge.text = "대상: %s" % label
	var ct := _tile(cell)
	if ct == null:
		_hide_preview_badge()
		return
	badge.visible = true
	badge.global_position = ct.get_center_global() + Vector2(-badge.size.x * 0.5, -72.0)


## 우클릭: 2단계 대상 지정 중이면 1단계로 되돌린다. 성공적으로 되돌렸으면 true.
func _step_back_pending() -> bool:
	if _pending_target.is_empty():
		return false
	var steps: int = int(_pending_target.get("steps", 1))
	var step: int = int(_pending_target.get("step", 1))
	if steps < 2 or step < 2:
		return false
	var kind := str(_pending_target.get("kind", ""))
	var cid := int(_pending_target.get("card_id", -1))
	var actor := _battle._active_human_player()
	if kind == "spell2":
		var card: CardData = _pending_target.get("card")
		if card == null:
			return false
		_begin_pending_target({
			"kind": "spell2",
			"card_id": cid,
			"card": card,
			"valid_cells": _battle.engine.get_valid_play_cells(actor, card),
			"steps": 2,
		})
		return true
	if kind == "active":
		var aid := str(_pending_target.get("active_id", ""))
		_begin_pending_target({
			"kind": "active",
			"card_id": cid,
			"active_id": aid,
			"steps": 2,
			"step": 1,
			"valid_cells": _battle.engine.get_active_targets(cid, aid, 1),
		})
		return true
	return false


func _update_spell_preview_badge(card: CardData, hover_cell: Vector2i, is_valid: bool) -> void:
	var badge := _battle._attack_preview_badge
	if badge == null:
		return
	if not is_valid or card == null or hover_cell == Vector2i(-1, -1):
		badge.visible = false
		return

	var kind := str(card.meta.get("spell_kind", "damage"))
	var target := _battle.engine.get_card_at(hover_cell.x, hover_cell.y)
	var text := ""
	match kind:
		"damage":
			if target != null:
				var dmg := int(card.meta.get("value", 2))
				var hp_after := maxi(0, target.hp - dmg)
				text = "효과 파괴! (-%d)" % dmg if hp_after <= 0 else "효과 피해 HP %d → %d (-%d)" % [target.hp, hp_after, dmg]
		"heal":
			if target != null:
				var val := int(card.meta.get("value", 2))
				var hp_after := mini(target.max_hp, target.hp + val)
				text = "회복 HP %d → %d (+%d)" % [target.hp, hp_after, hp_after - target.hp]
		"destroy_damaged_unit":
			text = "부상 유닛 즉시 파괴"
		"slaughter_grant":
			var u := _battle.engine.get_unit_at(hover_cell.x, hover_cell.y)
			if u != null:
				text = "파괴 → 아군 ATK +%d" % u.innate_hp
		"solar_wind":
			text = "필드 모든 유닛: 아군 +1 회복 / 적 -1 피해"
		"destroy_building":
			text = "적 건물 즉시 철거"
		"eviction_order":
			text = "다음 적 턴 공존 건물 퇴거"

	if text == "":
		_hide_preview_badge()
		return
	badge.text = text
	var center_tile := _tile(hover_cell)
	if center_tile == null:
		_hide_preview_badge()
		return
	badge.visible = true
	badge.global_position = center_tile.get_center_global() + Vector2(-badge.size.x * 0.5, -72.0)


func rebuild_active_buttons() -> void:
	if _battle == null:
		return
	_clear_active_box()
	if selected_token_id <= 0:
		return
	var found := _battle.engine.find_card_on_board(selected_token_id)
	if found.is_empty():
		selected_token_id = -1
		if _battle._preview_panel != null:
			_battle._preview_panel.clear_preview()
		return
	var card: CardData = found.get("card") as CardData
	if card == null:
		selected_token_id = -1
		if _battle._preview_panel != null:
			_battle._preview_panel.clear_preview()
		return
	var cell := Vector2i(int(found.get("r", -1)), int(found.get("c", -1)))
	# 읽기 전용 상세창 갱신 (스탯/상태 최신화)
	_battle._show_card_in_preview(card, cell)

	if _battle._active_box == null:
		return
	var made := 0
	var can_use := _battle._can_player_interact() and _battle.engine.phase == GameEngine.Phase.PLAY and card.owner == _battle._active_human_player()
	if can_use:
		for st in build_preview_active_states(card):
			var aid := str(st.get("id", ""))
			var title := str(st.get("label", "")).trim_prefix("⚡ ").strip_edges()
			if aid.is_empty() or title.is_empty():
				continue
			if title == "그랩(적 당기기)":
				title = "그랩"
			elif title == "직접해체":
				title = "직접 해체"
			var cid := int(st.get("card_id", card.id))
			var steps := int(st.get("steps", 0))
			var enabled := bool(st.get("enabled", false))
			var destructive := bool(st.get("destructive", false))
			_destructive_flags[aid] = destructive
			var caption := title
			if not enabled:
				var reason := str(st.get("reason", "")).trim_prefix("(").trim_suffix(")")
				if reason == "고기 부족" and not str(st.get("cost_text", "")).is_empty():
					reason = str(st["cost_text"])
				caption += "\n" + (reason if not reason.is_empty() else "사용 불가")
			var bg := Color("#56261d") if destructive else Color("#edb54a")
			var edge := Color("#d78156") if destructive else Color("#ffdd83")
			var ink := Color("#ffddbc") if destructive else Color("#301d0c")
			var btn: Button = _battle._rail_button(caption, bg, edge, ink, 20 if enabled and title.length() <= 10 else 16, 67)
			btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			btn.set_meta("ability", aid)
			btn.set_meta("title", title)
			btn.disabled = not enabled
			if enabled:
				btn.pressed.connect(func() -> void: _on_active_box_button_pressed(cid, aid, steps, btn))
				btn.mouse_entered.connect(func() -> void: on_active_skill_hovered(cid, aid, true))
				btn.mouse_exited.connect(func() -> void: on_active_skill_hovered(cid, aid, false))
			else:
				btn.mouse_default_cursor_shape = Control.CURSOR_ARROW
			_battle._active_box.add_child(btn)
			made += 1

	if _battle.engine.get_coexist_mode(cell.x, cell.y) != "":
		var flip_btn: Button = _battle._rail_button("⇄ 카드 뒤집기", Color("#233d59"), Color("#82bee9"), Color("#e4f5ff"), 18, 60)
		flip_btn.pressed.connect(func() -> void: _battle._flip_coexist_cell(cell))
		_battle._active_box.add_child(flip_btn)
		made += 1

	_battle._active_box.visible = made > 0
	_battle._action_scroll.scroll_vertical = 0
	if made >= 3:
		_battle._active_box.add_theme_constant_override("separation", 6)
		for child in _battle._active_box.get_children():
			child.custom_minimum_size.y = 56
	else:
		_battle._active_box.add_theme_constant_override("separation", 10)
	_battle._sync_action_panel()


func _clear_active_box() -> void:
	_destructive_flags.clear()
	_destructive_pending = ""
	if _battle == null or _battle._active_box == null:
		return
	for ch in _battle._active_box.get_children():
		# pressed 시그널 방출 중인 버튼을 즉시 free하면 locked 오류가 나므로 분리 후 지연 해제
		_battle._active_box.remove_child(ch)
		ch.queue_free()
	_battle._active_box.visible = false
	_battle._sync_action_panel()


func _on_active_box_button_pressed(cid: int, aid: String, steps: int, btn: Button) -> void:
	if bool(_destructive_flags.get(aid, false)) and _destructive_pending != aid:
		_destructive_pending = aid
		btn.text = "한 번 더 눌러 확인"
		return
	_destructive_pending = ""
	on_active_button_pressed(cid, aid, steps)


func build_preview_active_states(card: CardData) -> Array[Dictionary]:
	var states: Array[Dictionary] = []
	if _battle == null or _battle.engine == null or card == null:
		return states
	var found := _battle.engine.find_card_on_board(card.id)
	if found.is_empty():
		return states

	var ap := _battle._active_human_player()
	var can_interact := _battle._can_player_interact() and _battle.engine.phase == GameEngine.Phase.PLAY and card.owner == ap
	var primary_id := _resolve_primary_active_id(card)

	# Phase 2 읽기 전용 전체 조회로 각 액티브의 사용 가능/불가 상태를 개별 표시한다.
	# 정의에 없는 레거시 제네릭(unboard/promote)은 기존 동작 유지를 위해 사용 가능할 때만 노출.
	var primary_matched := false
	for sp in _battle.engine.get_all_active_specs(card.id):
		var aid := str(sp.get("id", ""))
		var enabled := bool(sp.get("enabled", false))
		var source := str(sp.get("source", ""))
		if source == "hand" or (source == "generic" and not enabled):
			continue
		var is_prim := (primary_id != "" and aid == primary_id and not primary_matched)
		if is_prim:
			primary_matched = true
		states.append({
			"card_id": card.id,
			"id": aid,
			"label": str(sp.get("label", "")),
			"steps": int(sp.get("steps", 0)),
			"enabled": enabled,
			"reason": str(sp.get("reason", "")),
			"cost_text": str(sp.get("cost_text", "")),
			"destructive": bool(sp.get("destructive", false)),
			"is_primary": is_prim,
		})

	if primary_id != "" and not primary_matched:
		states.append({
			"card_id": card.id,
			"id": primary_id,
			"label": "",
			"steps": 0,
			"enabled": false,
			"reason": _explain_active_disabled(card, primary_id, found),
			"is_primary": true,
		})

	# 공존(수용) 칸에서 건물이 앞면으로 선택된 경우, 내부 아군 유닛의 액티브도 함께 표시
	if can_interact:
		var cr := int(found["r"])
		var cc := int(found["c"])
		if card.category == CardData.Category.BUILDING and _battle.engine.is_cell_coexisting(cr, cc):
			var housed_u := _battle.engine.get_unit_at(cr, cc)
			if housed_u != null and housed_u.owner == card.owner and housed_u.id != card.id:
				for usp in _battle.engine.get_active_specs(housed_u.id):
					if str(usp.get("id", "")) == "unboard":
						continue
					states.append({
						"card_id": housed_u.id,
						"id": str(usp.get("id", "")),
						"label": "%s (%s)" % [str(usp.get("label", "")), housed_u.name],
						"steps": int(usp.get("steps", 0)),
						"enabled": true,
						"reason": "",
						"is_primary": false,
					})

	return states


func _resolve_primary_active_id(card: CardData) -> String:
	if bool(card.meta.get("switch_track", false)):
		return "switch_track"
	if bool(card.meta.get("nonstop_ram", false)):
		return "nonstop_ram"
	if bool(card.meta.get("depot_revive", false)):
		return "depot_revive"
	if int(card.meta.get("maintenance_buff", 0)) > 0:
		return "maintenance_buff"
	if int(card.meta.get("fuel_extra_action", 0)) > 0:
		return "fuel_extra_action"
	if card.meta.has("butcher_dismantle"):
		return "dismantle"
	if bool(card.meta.get("hook_grab", false)):
		return "hook_grab"
	if card.meta.has("priest_spirit_summon"):
		return "priest_spirit_summon"
	if card.meta.has("priest_plant_seed"):
		return "priest_plant_seed"
	if card.meta.has("priest_sun_pulse"):
		return "priest_sun_pulse"
	if card.meta.has("temple_momentum_grant"):
		return "temple_momentum_grant"
	if card.meta.has("temple_enemy_return_grant"):
		return "temple_enemy_return_grant"
	if card.meta.has("spirit_sacrifice") or bool(card.meta.get("is_wind_spirit", false)):
		return "spirit_sacrifice"
	if card.meta.has("entwine_column"):
		return "entwine_column"
	return ""


func _explain_active_disabled(card: CardData, active_id: String, found: Dictionary) -> String:
	var eng := _battle.engine
	var ap := _battle._active_human_player()
	if card.owner != ap:
		return "(적군 기물)"
	if not _battle._can_player_interact():
		return "(상대 턴)"
	if eng.phase != GameEngine.Phase.PLAY:
		return "(드로우 단계)"
	if card.hero_summon_lock_turn == eng.turn_number:
		return "(소환 턴 불가)"

	var r := int(found.get("r", -1))
	var c := int(found.get("c", -1))
	match active_id:
		"switch_track":
			if card.track_switched_this_turn:
				return "(이번 턴 사용 완료)"
		"nonstop_ram":
			if card.active_used_this_turn:
				return "(이번 턴 사용 완료)"
			if card.unboarded_turn == eng.turn_number:
				return "(수용 해제 턴 불가)"
			if card.move_chances < 1:
				return "(행동력 소진)"
			return "(대상 없음)"
		"depot_revive":
			if card.active_used_this_turn:
				return "(이번 턴 사용 완료)"
			if eng.get_unit_at(r, c) != null:
				return "(수용 중 불가)"
			if eng._find_graveyard_train(card.owner) == null:
				return "(묘지 열차 없음)"
			return "(잔해 부족)"
		"maintenance_buff", "fuel_extra_action":
			if card.active_used_this_turn:
				return "(이번 턴 사용 완료)"
			if eng.get_active_targets(card.id, active_id, 1).is_empty():
				return "(잔해 부족)"
			return "(대상 없음)"
		"dismantle":
			if eng.get_active_targets(card.id, "dismantle", 1).is_empty():
				return "(고기 부족)"
			return "(대상 없음)"
		"hook_grab", "temple_momentum_grant", "temple_enemy_return_grant":
			if card.active_used_this_turn:
				return "(이번 턴 사용 완료)"
			return "(대상 없음)"
		"priest_spirit_summon", "priest_plant_seed", "priest_sun_pulse", "entwine_column":
			if card.active_used_this_turn:
				return "(이번 턴 사용 완료)"
			if card.move_chances < 1 or card.attack_chances < 1:
				return "(행동력 소진)"
			return "(대상 없음)"
		"spirit_sacrifice":
			if card.active_used_this_turn:
				return "(이번 턴 사용 완료)"
			if card.hp <= 1:
				return "(HP 2 이상 필요)"
			return "(대상 없음)"
	return "(발동 불가)"


func on_active_skill_hovered(card_id: int, active_id: String, is_hovering: bool) -> void:
	if _battle == null or not _pending_target.is_empty():
		return
	if not is_hovering:
		_clear_target_visuals()
		return
	# 기존 태양 펄스 전용 로직은 유지하되, 다른 액티브도 같은 경로로 대상 칸을 표시한다.
	if active_id == "priest_sun_pulse":
		_highlight_sun_pulse_preview(card_id)
		return
	_clear_target_visuals()
	var cells := _battle.engine.get_active_targets(card_id, active_id, 1)
	if cells.is_empty():
		return
	var found := _battle.engine.find_card_on_board(card_id)
	var card: CardData = found.get("card") as CardData if not found.is_empty() else null
	var actor := _battle._active_human_player()
	var steps_data := TargetGuideAdapter.build_steps(card, active_id, [cells], _battle.engine, actor)
	var role: String = str(steps_data[0].get("role", "empty")) if steps_data.size() > 0 else "empty"
	var effect: String = str(steps_data[0].get("effect", "")) if steps_data.size() > 0 else ""
	var kind: String = str(steps_data[0].get("kind", "target")) if steps_data.size() > 0 else "target"
	_apply_target_cells(cells, role, 0, effect, kind)


func _highlight_sun_pulse_preview(card_id: int) -> void:
	if _battle == null or not _pending_target.is_empty():
		return
	var found := _battle.engine.find_card_on_board(card_id)
	if found.is_empty():
		return
	var card: CardData = found["card"]
	var r: int = int(found["r"])
	var c: int = int(found["c"])
	for d in GameEngine.DIR_4:
		var nr: int = r + d.x
		var nc: int = c + d.y
		if not _battle.engine.in_bounds(nr, nc):
			continue
		var has_enemy := false
		for t in _battle.engine.get_cards_at(nr, nc):
			if t.owner != card.owner:
				has_enemy = true
				break
		var t := _tile(Vector2i(nr, nc))
		if t != null:
			t.set_highlight(BoardTile.Highlight.ATTACK if has_enemy else BoardTile.Highlight.HEAL_BUFF)
			t.set_role_ring("enemy" if has_enemy else "ally", 0)
		var tok := _token_at_cell(Vector2i(nr, nc))
		if tok != null:
			tok.set_target_marker("enemy" if has_enemy else "ally", 0, \
				"damage" if has_enemy else "heal", "damage" if has_enemy else "buff")


func _clear_sun_pulse_preview() -> void:
	if _battle == null or not _pending_target.is_empty():
		return
	_clear_target_visuals()


func on_active_button_pressed(card_id: int, active_id: String, steps: int) -> void:
	if _battle == null or not _battle._can_player_interact():
		return
	cancel_drag()
	cancel_pending_target()
	if steps == 0:
		var found := _battle.engine.find_card_on_board(card_id)
		var src_card: CardData = found.get("card") as CardData if not found.is_empty() else null
		var src_cid := str(src_card.card_id) if src_card != null else ""
		var src_cname := str(src_card.name) if src_card != null else ""
		var from_pos := Vector2i(int(found.get("r", -1)), int(found.get("c", -1))) if not found.is_empty() else Vector2i(-1, -1)
		var gate := _battle.try_tutorial_action({
			"kind": "active",
			"card_id": src_cid,
			"card_name": src_cname,
			"from": from_pos,
			"active_id": active_id,
			"t1": Vector2i(-1, -1),
			"t2": Vector2i(-1, -1),
		})
		if gate == _battle.TutorialGate.WRONG or gate == _battle.TutorialGate.BUSY:
			return
		_clear_sun_pulse_preview()
		var evs := _battle.engine.execute_active(card_id, active_id)
		selected_token_id = -1
		rebuild_active_buttons()
		_battle._restore_or_clear_preview()
		if not evs.is_empty():
			_battle.event_player.enqueue(evs)
		return
	var valid1 := _battle.engine.get_active_targets(card_id, active_id, 1)
	if valid1.is_empty():
		return
	var found_src := _battle.engine.find_card_on_board(card_id)
	var src_card: CardData = found_src.get("card") as CardData if not found_src.is_empty() else null
	var actor := _battle._active_human_player()
	var cells_by_step: Array = [valid1]
	if steps == 2:
		cells_by_step.append(_battle.engine.get_active_targets(card_id, active_id, 2))
	var steps_data := TargetGuideAdapter.build_steps(src_card, active_id, cells_by_step, _battle.engine, actor)
	_begin_pending_target({
		"kind": "active",
		"card_id": card_id,
		"active_id": active_id,
		"steps": steps,
		"step": 1,
		"valid_cells": valid1,
		"steps_data": steps_data,
	})


func _begin_pending_target(spec: Dictionary) -> void:
	_clear_lifted_tokens()
	_clear_hover_emphasis()
	_hide_preview_badge()
	_clear_target_visuals()
	_pending_target = spec
	var actor := _battle._active_human_player()
	var step: int = maxi(1, int(spec.get("step", 2 if spec.has("t1") else 1)))
	_pending_target["step"] = step
	var steps: int = maxi(1, int(spec.get("steps", 1)))

	# 어댑터가 아직 단계 정의를 주지 않은 레거시 호출은 여기서 보완한다.
	var steps_data: Array = spec.get("steps_data", [])
	if steps_data.is_empty():
		var src: CardData = null
		if str(spec.get("kind", "")) == "spell2":
			src = spec.get("card")
		else:
			var found := _battle.engine.find_card_on_board(int(spec.get("card_id", -1)))
			src = found.get("card") as CardData if not found.is_empty() else null
		var cells_by_step: Array = [spec.get("valid_cells", [])]
		if steps == 2 and spec.has("t1"):
			if str(spec.get("kind", "")) == "spell2" and src != null:
				cells_by_step = [_battle.engine.get_valid_play_cells(actor, src), spec.get("valid_cells", [])]
			elif str(spec.get("kind", "")) == "active":
				cells_by_step = [_battle.engine.get_active_targets(
					int(spec.get("card_id", -1)), str(spec.get("active_id", "")), 1), spec.get("valid_cells", [])]
		steps_data = TargetGuideAdapter.build_steps(
			src, str(spec.get("active_id", "")), cells_by_step, _battle.engine, actor)
		_pending_target["steps_data"] = steps_data

	var completed: Array = []
	for i in range(steps):
		completed.append(i + 1 < step or (i == 0 and spec.has("t1")))
	_pending_target["completed_steps"] = completed

	var idx: int = clampi(step - 1, 0, maxi(0, steps_data.size() - 1))
	var cur: Dictionary = steps_data[idx] if steps_data.size() > 0 else {}
	var role: String = str(cur.get("role", "empty"))
	var effect: String = str(cur.get("effect", ""))
	var kind: String = str(cur.get("kind", "target"))
	var badge_step: int = step if steps > 1 else 0
	_apply_target_cells(spec.get("valid_cells", []), role, badge_step, effect, kind)
	if step > 1 and spec.has("t1"):
		var src_tile := _tile(spec["t1"])
		if src_tile != null:
			src_tile.set_source_marker(true)
	if spec.has("t1"):
		var t1: Vector2i = spec["t1"]
		var front := _battle._get_front_card_at(t1.x, t1.y)
		if front != null:
			var tok: BoardToken = _battle._tokens_by_id.get(front.id)
			if is_instance_valid(tok):
				tok.set_selected_lift(true)
				_battle.sound_mgr.play_sfx("card_draw", 0.04, -3.0)
	var hint: String = str(cur.get("hint", spec.get("hint", "대상을 클릭하세요")))
	_battle._phase_hint_label.text = hint
	_battle._sync_target_step_bar()


func _clear_lifted_tokens() -> void:
	for tid in _battle._tokens_by_id.keys():
		var tok: BoardToken = _battle._tokens_by_id[tid]
		if is_instance_valid(tok):
			tok.set_selected_lift(false)


func _handle_pending_target_click(cell: Vector2i) -> void:
	if _pending_target.is_empty():
		return
	var valid: Array = _pending_target["valid_cells"]
	if not valid.has(cell):
		_battle._show_warning_notice("주의!: 선택한 칸은 유효한 대상이 아닙니다. (%s)" % str(_pending_target.get("hint", "")))
		return

	var kind: String = str(_pending_target["kind"])
	if kind == "spell2":
		var cid: int = int(_pending_target["card_id"])
		var t1: Vector2i = _pending_target["t1"]
		cancel_pending_target()
		var evs := _battle.engine.play_card(_battle._active_human_player(), cid, t1.x, t1.y, cell.x, cell.y)
		if not evs.is_empty():
			_battle.event_player.enqueue(evs)
	elif kind == "active":
		var cid: int = int(_pending_target["card_id"])
		var aid: String = str(_pending_target["active_id"])
		var steps: int = int(_pending_target["steps"])
		var cur_step: int = int(_pending_target["step"])
		if cur_step == 1 and steps == 2:
			var valid2 := _battle.engine.get_active_targets(cid, aid, 2)
			var step2_hint := "2단계: 대상을 클릭하세요 (우클릭: 이전 단계 · ESC: 취소)"
			var found_grabber := _battle.engine.find_card_on_board(cid)
			if aid == "hook_grab" and not found_grabber.is_empty():
				var gr: int = int(found_grabber["r"])
				var gc: int = int(found_grabber["c"])
				var filtered2: Array[Vector2i] = []
				for v in valid2:
					if (gr == cell.x and v.x == gr and v.y > mini(gc, cell.y) and v.y < maxi(gc, cell.y)) \
						or (gc == cell.y and v.y == gc and v.x > mini(gr, cell.x) and v.x < maxi(gr, cell.x)):
						filtered2.append(v)
				valid2 = filtered2
			var found_act_card := _battle.engine.find_card_on_board(cid)
			var act_card: CardData = found_act_card.get("card") as CardData if not found_act_card.is_empty() else null
			var actor := _battle._active_human_player()
			var steps2_data := TargetGuideAdapter.build_steps(
				act_card, aid, [_pending_target.get("valid_cells", []), valid2], _battle.engine, actor)
			if steps2_data.size() > 1:
				step2_hint = str(steps2_data[1].get("hint", step2_hint))
			_begin_pending_target({
				"kind": "active",
				"card_id": cid,
				"active_id": aid,
				"steps": 2,
				"step": 2,
				"t1": cell,
				"valid_cells": valid2,
				"steps_data": steps2_data,
				"hint": step2_hint,
			})
		elif aid == "depot_revive":
			var owner_p: int = _battle._active_human_player()
			cancel_pending_target()
			if _battle._overlays != null:
				_battle._overlays.open_graveyard_selection(
					_battle.engine,
					owner_p,
					"소환할 열차 선택 (묘지)",
					func(c: CardData) -> bool: return c.is_train(),
					func(chosen: CardData) -> void:
						selected_token_id = -1
						rebuild_active_buttons()
						_battle._restore_or_clear_preview()
						var evs := _battle.engine.execute_active(cid, aid, cell, Vector2i(-1, -1), chosen.id)
						if not evs.is_empty():
							_battle.event_player.enqueue(evs),
					func() -> void:
						_battle._refresh_controls_state()
				)
		else:
			var t1: Vector2i = _pending_target.get("t1", cell)
			var t2: Vector2i = cell if steps == 2 else Vector2i(-1, -1)
			var found_act := _battle.engine.find_card_on_board(cid)
			var src_card: CardData = found_act.get("card") as CardData if not found_act.is_empty() else null
			var src_cid := str(src_card.card_id) if src_card != null else ""
			var src_cname := str(src_card.name) if src_card != null else ""
			var from_pos := Vector2i(int(found_act.get("r", -1)), int(found_act.get("c", -1))) if not found_act.is_empty() else Vector2i(-1, -1)
			var act_gate := _battle.try_tutorial_action({
				"kind": "active",
				"card_id": src_cid,
				"card_name": src_cname,
				"from": from_pos,
				"active_id": aid,
				"t1": t1,
				"t2": t2,
				"to": cell,
			})
			if act_gate == _battle.TutorialGate.WRONG or act_gate == _battle.TutorialGate.BUSY:
				cancel_pending_target()
				return
			cancel_pending_target()
			selected_token_id = -1
			rebuild_active_buttons()
			_battle._restore_or_clear_preview()
			var evs := _battle.engine.execute_active(cid, aid, t1, t2)
			if not evs.is_empty():
				_battle.event_player.enqueue(evs)


func cancel_pending_target() -> void:
	if _battle == null:
		return
	_clear_lifted_tokens()
	_hide_preview_badge()
	_clear_hover_emphasis()
	_clear_target_visuals()
	if _pending_target.is_empty():
		_battle._sync_target_step_bar()
		return
	_pending_target.clear()
	_battle._sync_target_step_bar()
	_battle._refresh_controls_state()

