class_name BattleInputController
extends Node

const TutorialGuide := preload("res://scripts/core/TutorialGuide.gd")

## BattleScene에서 분리된 입력 / 드래그 / 타겟팅 / 전투·마법 미리보기 / 액티브 버튼 전담 컨트롤러
## - 손패 카드 드래그, 보드 토큰 이동·공격 드래그, 2단계 마법/액티브 대상 지정
## - 공격 및 마법 타겟 호버 시 예상 결과 배지 표시

enum DragMode { NONE, HAND_CARD, BOARD_TOKEN }

var _battle: BattleScene

var selected_token_id: int = -1
var _pending_target: Dictionary = {} # { "kind": "active"|"spell2", ... }

var _drag_mode: DragMode = DragMode.NONE
var _dragged_card_view: CardView = null
var _dragged_token: BoardToken = null
var _valid_play_cells: Array[Vector2i] = []
var _valid_move_cells: Array[Vector2i] = []
var _valid_attack_cells: Array[Vector2i] = []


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
	var is_damage_magic: bool = is_targeted_magic and str(card_view.card_data.meta.get("spell_kind", "damage")) in [
		"damage", "destroy_damaged_unit", "slaughter_grant", "destroy_building", "eviction_order"
	]
	var h_type := BoardTile.Highlight.ATTACK if is_damage_magic else BoardTile.Highlight.PLAY_OR_MOVE
	for pos in _valid_play_cells:
		_battle._tiles[pos.x][pos.y].set_highlight(h_type)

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


func on_tile_hovered(cell: Vector2i, is_hovering: bool) -> void:
	if _battle == null:
		return
	var front := _battle._get_front_card_at(cell.x, cell.y)
	if is_hovering and front != null:
		var tok: BoardToken = _battle._tokens_by_id.get(front.id)
		if is_instance_valid(tok):
			_battle._on_token_hovered(tok, true)
	elif not is_hovering:
		_battle._preview_panel.clear_preview()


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
	var atk_range_cells := _battle.engine.get_attack_range_cells(token.card_data.id)

	for pos in _valid_move_cells:
		_battle._tiles[pos.x][pos.y].set_highlight(BoardTile.Highlight.PLAY_OR_MOVE)
	for pos in atk_range_cells:
		_battle._tiles[pos.x][pos.y].set_attack_range_preview(true, false)
	for pos in _valid_attack_cells:
		_battle._tiles[pos.x][pos.y].set_highlight(BoardTile.Highlight.ATTACK)

	_battle._targeting_arrow.begin(token.get_center_global(), Color(0.28, 0.94, 0.48))


func handle_input(event: InputEvent) -> void:
	if _battle == null:
		return
	if _battle._overlays != null and _battle._overlays.is_blocking_input():
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		cancel_pending_target()
		cancel_drag()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		cancel_pending_target()
		cancel_drag()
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
					var step2_hint := "2단계: 정면충돌할 같은 노선의 적을 클릭하세요 (우클릭: 취소)" if s_kind == "head_on_collision" \
						else "2단계: ATK 버프를 받을 아군 유닛을 클릭하세요 (우클릭: 취소)"
					_begin_pending_target({
						"kind": "spell2",
						"card_id": card.id,
						"t1": drop_cell,
						"valid_cells": _battle.engine.get_valid_second_targets(ap, card, drop_cell.x, drop_cell.y),
						"hint": step2_hint,
						"highlight": BoardTile.Highlight.ATTACK if s_kind == "head_on_collision" else BoardTile.Highlight.PLAY_OR_MOVE,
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

	cancel_drag()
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
	if _battle._attack_preview_badge != null:
		_battle._attack_preview_badge.visible = false
	for r in GameEngine.ROWS:
		for c in GameEngine.COLS:
			_battle._tiles[r][c].set_highlight(BoardTile.Highlight.NONE)
			_battle._tiles[r][c].set_attack_range_preview(false)


func _get_tile_under_global_pos(gpos: Vector2) -> Vector2i:
	for r in GameEngine.ROWS:
		for c in GameEngine.COLS:
			var tile: BoardTile = _battle._tiles[r][c]
			if tile.get_global_rect().has_point(gpos):
				return _battle.view_to_grid(r, c)
	return Vector2i(-1, -1)


func _update_attack_preview_badge(hover_cell: Vector2i, is_atk_hover: bool) -> void:
	var badge := _battle._attack_preview_badge
	if badge == null:
		return
	if not is_atk_hover or not is_instance_valid(_dragged_token) or hover_cell == Vector2i(-1, -1):
		badge.visible = false
		return

	var out := _battle.engine.preview_attack_outcome(_dragged_token.card_data, hover_cell.x, hover_cell.y)
	if out.is_empty():
		badge.visible = false
		return

	var total_dmg: int = int(out["total_dmg"])
	var def_before: int = int(out["def_before"])
	var def_after: int = int(out["def_after"])
	var hp_before: int = int(out["hp_before"])
	var hp_after: int = int(out["hp_after"])
	var hp_dmg: int = int(out["hp_dmg"])
	var is_effect_dmg: bool = bool(out["is_effect_dmg"])

	if bool(out["lethal"]):
		badge.text = "💀 처치! (%d 피해)" % total_dmg
	elif def_before > 0 and not is_effect_dmg:
		badge.text = "DEF %d→%d  |  HP %d→%d" % [def_before, def_after, hp_before, hp_after]
	else:
		badge.text = "HP %d → %d (-%d)" % [hp_before, hp_after, hp_dmg]

	badge.visible = true
	var center: Vector2 = _battle._tiles[hover_cell.x][hover_cell.y].get_center_global()
	badge.global_position = center + Vector2(-badge.size.x * 0.5, -72.0)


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
				text = "💀 효과 파괴! (-%d)" % dmg if hp_after <= 0 else "효과 피해 HP %d → %d (-%d)" % [target.hp, hp_after, dmg]
		"heal":
			if target != null:
				var val := int(card.meta.get("value", 2))
				var hp_after := mini(target.max_hp, target.hp + val)
				text = "회복 HP %d → %d (+%d)" % [target.hp, hp_after, hp_after - target.hp]
		"destroy_damaged_unit":
			text = "💀 부상 유닛 즉시 파괴"
		"slaughter_grant":
			var u := _battle.engine.get_unit_at(hover_cell.x, hover_cell.y)
			if u != null:
				text = "💀 파괴 → 아군 ATK +%d" % u.innate_hp
		"solar_wind":
			text = "☀ 필드 모든 유닛: 아군 +1 회복 / 적 -1 피해"
		"destroy_building":
			text = "💥 적 건물 즉시 철거"
		"eviction_order":
			text = "⚠ 다음 적 턴 공존 건물 퇴거"

	if text == "":
		badge.visible = false
		return
	badge.text = text
	badge.visible = true
	var center: Vector2 = _battle._tiles[hover_cell.x][hover_cell.y].get_center_global()
	badge.global_position = center + Vector2(-badge.size.x * 0.5, -72.0)


func rebuild_active_buttons() -> void:
	if _battle == null or _battle._active_box == null:
		return
	for ch in _battle._active_box.get_children():
		ch.queue_free()
	if selected_token_id <= 0:
		return

	# 공존 칸이면 내 턴이 아니어도(관전/확인용) 카드 뒤집기 버튼 표시
	var found := _battle.engine.find_card_on_board(selected_token_id)
	if not found.is_empty():
		var cell := Vector2i(int(found["r"]), int(found["c"]))
		if _battle.engine.is_cell_coexisting(cell.x, cell.y):
			var flip_btn := Button.new()
			flip_btn.text = "⇄ 카드 뒤집기"
			flip_btn.custom_minimum_size = Vector2(0, 38)
			flip_btn.modulate = Color(0.66, 0.92, 1.18)
			flip_btn.pressed.connect(func() -> void: _battle._flip_coexist_cell(cell))
			_battle._active_box.add_child(flip_btn)

	if not _battle._can_player_interact() or _battle.engine.phase != GameEngine.Phase.PLAY:
		return
	var specs := _battle.engine.get_active_specs(selected_token_id)
	for sp in specs:
		_add_active_button(selected_token_id, sp)

	# 공존(수용) 칸에서 건물이 앞면으로 선택된 경우, 내부 아군 유닛의 액티브(예: 태양 펄스 등)도 바로 표시
	if not found.is_empty():
		var sel_card: CardData = found["card"]
		var cr: int = int(found["r"])
		var cc: int = int(found["c"])
		if sel_card.category == CardData.Category.BUILDING and _battle.engine.is_cell_coexisting(cr, cc):
			var housed_u := _battle.engine.get_unit_at(cr, cc)
			if housed_u != null and housed_u.owner == sel_card.owner and housed_u.id != selected_token_id:
				for usp in _battle.engine.get_active_specs(housed_u.id):
					if str(usp.get("id", "")) == "unboard":
						continue
					_add_active_button(housed_u.id, usp)


func _add_active_button(cid: int, sp: Dictionary) -> void:
	var btn := Button.new()
	var lbl := str(sp["label"])
	btn.text = "   %s" % lbl
	var bolt_decal := ActiveBoltDecal.new()
	bolt_decal.position = Vector2(8, 11)
	btn.add_child(bolt_decal)
	btn.tooltip_text = "액티브 효과: %s" % lbl
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.add_theme_font_size_override("font_size", 13)
	btn.custom_minimum_size = Vector2(0, 42)
	btn.modulate = Color(1.15, 0.95, 0.45)
	var aid: String = str(sp["id"])
	var steps: int = int(sp["steps"])
	if aid == "priest_sun_pulse":
		btn.mouse_entered.connect(func() -> void: _highlight_sun_pulse_preview(cid))
		btn.mouse_exited.connect(_clear_sun_pulse_preview)
	btn.pressed.connect(func() -> void: on_active_button_pressed(cid, aid, steps))
	_battle._active_box.add_child(btn)


class ActiveBoltDecal extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(18, 20)
		size = Vector2(18, 20)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Vector2(9, 10)
		draw_circle(c, 8.5, Color(0.56, 0.24, 0.96, 0.28))
		var bolt := PackedVector2Array([
			c + Vector2(2, -8), c + Vector2(-5, -1), c + Vector2(1, -1),
			c + Vector2(-2, 8), c + Vector2(5, -2), c + Vector2(0, -2)
		])
		draw_colored_polygon(bolt, Color(1.0, 0.86, 0.26))
		draw_line(c + Vector2(1, -6.5), c + Vector2(-1.5, 5.5), Color(1.0, 1.0, 0.94), 1.4)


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
		_battle._tiles[nr][nc].set_highlight(BoardTile.Highlight.ATTACK if has_enemy else BoardTile.Highlight.PLAY_OR_MOVE)


func _clear_sun_pulse_preview() -> void:
	if _battle == null or not _pending_target.is_empty():
		return
	for r in GameEngine.ROWS:
		for c in GameEngine.COLS:
			_battle._tiles[r][c].set_highlight(BoardTile.Highlight.NONE)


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
		if not evs.is_empty():
			_battle.event_player.enqueue(evs)
		return
	var valid1 := _battle.engine.get_active_targets(card_id, active_id, 1)
	if valid1.is_empty():
		return
	var is_atk := active_id in ["hook_execute", "hook_grab", "temple_enemy_return_grant", "spirit_sacrifice"]
	var hint := "대상을 클릭하세요 (우클릭: 취소)"
	match active_id:
		"hook_execute": hint = "처형할 적 대상을 클릭하세요 (우클릭: 취소)"
		"hook_grab": hint = "당길 적 카드를 클릭하세요 (우클릭: 취소)"
		"direct_dismantle": hint = "직접해체할 아군 고기를 클릭하세요 (우클릭: 취소)"
		"entwine_column": hint = "엔트로 변환할 아군 고목 열을 클릭하세요 (우클릭: 취소)"
		"dismantle": hint = "1단계: 해체할 아군 고기를 클릭하세요 (우클릭: 취소)"
		"priest_spirit_summon": hint = "바람 정령을 소환할 사거리(8방) 칸을 클릭하세요 (우클릭: 취소)"
		"priest_plant_seed": hint = "나무(씨앗)를 소환할 8방 빈 칸을 클릭하세요 (우클릭: 취소)"
		"temple_momentum_grant": hint = "기동+1을 부여할 아군 유닛을 클릭하세요 (우클릭: 취소)"
		"temple_enemy_return_grant": hint = "귀환 효과를 부여할 적 카드를 클릭하세요 (우클릭: 취소)"
		"spirit_sacrifice": hint = "자신을 제물로 현재 체력만큼 이동 불가로 만들 인접 적(8방)을 클릭하세요 (우클릭: 취소)"
		"unboard": hint = "수용 해제할 인접 빈 칸을 클릭하세요 (우클릭: 취소)"
		"nonstop_ram": hint = "논스톱으로 돌파할 노선 위 빈 칸을 클릭하세요 (우클릭: 취소)"
		"depot_revive": hint = "1단계: 제물로 사용할 아군 잔해를 클릭하세요 (우클릭: 취소)"
		"maintenance_buff": hint = "1단계: 제물로 사용할 아군 잔해를 클릭하세요 (우클릭: 취소)"
		"fuel_extra_action": hint = "1단계: 제물로 사용할 아군 잔해를 클릭하세요 (우클릭: 취소)"
	_begin_pending_target({
		"kind": "active",
		"card_id": card_id,
		"active_id": active_id,
		"steps": steps,
		"step": 1,
		"valid_cells": valid1,
		"hint": hint,
		"highlight": BoardTile.Highlight.ATTACK if is_atk else BoardTile.Highlight.PLAY_OR_MOVE,
	})


func _begin_pending_target(spec: Dictionary) -> void:
	_clear_lifted_tokens()
	_pending_target = spec
	for r in GameEngine.ROWS:
		for c in GameEngine.COLS:
			_battle._tiles[r][c].set_highlight(BoardTile.Highlight.NONE)
			_battle._tiles[r][c].set_attack_range_preview(false)
	var h: BoardTile.Highlight = spec["highlight"]
	for pos in spec["valid_cells"]:
		_battle._tiles[pos.x][pos.y].set_highlight(h)
	if spec.has("t1"):
		var t1: Vector2i = spec["t1"]
		var front := _battle._get_front_card_at(t1.x, t1.y)
		if front != null:
			var tok: BoardToken = _battle._tokens_by_id.get(front.id)
			if is_instance_valid(tok):
				tok.set_selected_lift(true)
				_battle.sound_mgr.play_sfx("card_draw", 0.04, -3.0)
	_battle._phase_hint_label.text = str(spec["hint"])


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
			var step2_hint := "2단계: 버프를 받을 아군 유닛을 클릭하세요 (우클릭: 취소)"
			match aid:
				"hook_grab":
					step2_hint = "당길 빈칸을 클릭하세요 (우클릭: 취소)"
					var found_grabber := _battle.engine.find_card_on_board(cid)
					if not found_grabber.is_empty():
						var gr: int = int(found_grabber["r"])
						var gc: int = int(found_grabber["c"])
						var filtered2: Array[Vector2i] = []
						for v in valid2:
							if (gr == cell.x and v.x == gr and v.y > mini(gc, cell.y) and v.y < maxi(gc, cell.y)) \
								or (gc == cell.y and v.y == gc and v.x > mini(gr, cell.x) and v.x < maxi(gr, cell.x)):
								filtered2.append(v)
						valid2 = filtered2
				"dismantle":
					var found_src := _battle.engine.find_card_on_board(cid)
					var d_stat := "atk"
					if not found_src.is_empty():
						var src_c: CardData = found_src["card"]
						d_stat = str(src_c.meta.get("butcher_dismantle", {}).get("stat", "atk"))
					step2_hint = "2단계: %s 버프를 받을 아군 유닛을 클릭하세요 (우클릭: 취소)" % ("최대HP+" if d_stat == "max_hp" else "ATK+")
				"maintenance_buff":
					step2_hint = "2단계: DEF+3을 부여할 같은 열 아군 열차를 클릭하세요 (우클릭: 취소)"
				"fuel_extra_action":
					step2_hint = "2단계: 행동력+1을 부여할 같은 열 아군을 클릭하세요 (우클릭: 취소)"
			_begin_pending_target({
				"kind": "active",
				"card_id": cid,
				"active_id": aid,
				"steps": 2,
				"step": 2,
				"t1": cell,
				"valid_cells": valid2,
				"hint": step2_hint,
				"highlight": BoardTile.Highlight.PLAY_OR_MOVE,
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
			var evs := _battle.engine.execute_active(cid, aid, t1, t2)
			if not evs.is_empty():
				_battle.event_player.enqueue(evs)


func cancel_pending_target() -> void:
	if _battle == null:
		return
	_clear_lifted_tokens()
	if _pending_target.is_empty():
		return
	_pending_target.clear()
	for r in GameEngine.ROWS:
		for c in GameEngine.COLS:
			_battle._tiles[r][c].set_highlight(BoardTile.Highlight.NONE)
			_battle._tiles[r][c].set_attack_range_preview(false)
	_battle._refresh_controls_state()
