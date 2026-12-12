class_name TutorialDemoPlayer
extends Node

## 기본 튜토리얼(category == 0) 라이브 데모 전용 고스트 배우.
## 실제 BattleScene의 _tokens_by_id / _player_hand / engine을 건드리지 않고
## 별도 _demo_layer 위에서 카드·토큰·VFX·사운드를 실시간 연출한다.

var battle: Control
var layer: Control
var engine: GameEngine

var ghost_tokens: Dictionary = {} # card_id -> BoardToken
var ghost_hand: Dictionary = {}   # card_id -> CardView


func setup(p_battle: Control, p_layer: Control) -> void:
	battle = p_battle
	layer = p_layer


func prepare(p_engine: GameEngine) -> void:
	cleanup()
	engine = p_engine
	if engine == null or layer == null or battle == null:
		return

	for r in GameEngine.ROWS:
		for c in GameEngine.COLS:
			for card in engine.get_cards_at(r, c):
				_spawn_ghost_token(card, Vector2i(r, c))

	var hand: Array = engine.hands.get(1, [])
	for i in range(hand.size()):
		var card := hand[i] as CardData
		if card == null:
			continue
		var cv := CardView.new()
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(cv)
		cv.setup(card, false, false)
		cv.set_playable(false)
		cv.global_position = _resolve_hand_slot_pos(i, hand.size())
		cv.modulate.a = 0.96
		ghost_hand[card.id] = cv


func handle_event(ev: GameEvent) -> void:
	if ev == null or layer == null or battle == null:
		return
	var vfx = battle.get("vfx_mgr")
	var snd = battle.get("sound_mgr")
	var overlays = battle.get("_overlays")
	var tiles: Array = battle.get("_tiles")

	match ev.type:
		GameEvent.Type.DRAW_CARD:
			var p: int = int(ev.payload.get("player", 1))
			if p != 1:
				return
			var card: CardData = ev.payload.get("card")
			if card == null:
				return
			var spawn_pos := Vector2(battle.size.x * 0.85, 160.0)
			var piles: Dictionary = battle.get("_draw_piles")
			if piles.has(card.category):
				var pile_root: Control = piles[card.category]["root"]
				if is_instance_valid(pile_root):
					spawn_pos = pile_root.global_position
			var cv := CardView.new()
			cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			layer.add_child(cv)
			cv.setup(card, false, false)
			cv.set_playable(false)
			cv.global_position = spawn_pos
			ghost_hand[card.id] = cv
			var dest := _resolve_hand_slot_pos(ghost_hand.size() - 1, maxi(1, ghost_hand.size()))
			if snd != null:
				snd.play_sfx("card_draw", 0.08, 0.0)
			var tw := cv.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(cv, "global_position", dest, battle._dur(0.28))
			await tw.finished

		GameEvent.Type.SUMMON:
			var card := ev.display_card
			if card == null:
				return
			var r: int = int(ev.payload.get("r", 0))
			var c: int = int(ev.payload.get("c", 0))
			var tile_center: Vector2 = tiles[r][c].get_center_global()
			if ghost_hand.has(card.id):
				var gcv: CardView = ghost_hand[card.id]
				ghost_hand.erase(card.id)
				if is_instance_valid(gcv):
					var fly_tw := gcv.create_tween().set_parallel(true)
					fly_tw.tween_property(gcv, "global_position", tile_center - gcv.size * 0.5, battle._dur(0.24)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
					fly_tw.tween_property(gcv, "scale", Vector2(0.75, 0.75), battle._dur(0.24))
					await fly_tw.finished
					gcv.queue_free()

			var tok := _spawn_ghost_token(card, Vector2i(r, c))
			var is_meat_drop := bool(ev.payload.get("is_meat", false))
			var is_deploy := bool(ev.payload.get("is_deploy", false))
			if is_meat_drop:
				if snd != null:
					snd.play_sfx("attack_hit", 0.04, 1.0)
				if vfx != null:
					vfx.spawn_summon_ring(tile_center, Color(0.86, 0.14, 0.14), card.race)
				await tok.play_drop_bounce()
			else:
				if snd != null:
					if is_deploy:
						snd.play_sfx("card_place", 0.05, -2.0)
					else:
						snd.play_sfx("card_summon", 0.06)
				if vfx != null:
					vfx.spawn_summon_ring(tile_center, card.get_race_color().lightened(0.2), card.race)
					vfx.spawn_landing_dust(tile_center)
				await tok.play_summon_anim()

		GameEvent.Type.MOVE:
			var card: CardData = ev.payload.get("card")
			if card == null:
				return
			var to_r: int = int(ev.payload.get("to_r", 0))
			var to_c: int = int(ev.payload.get("to_c", 0))
			var tok: BoardToken = ghost_tokens.get(card.id)
			if is_instance_valid(tok):
				tok.set_selected_lift(false)
				tok.grid_pos = Vector2i(to_r, to_c)
				var dest: Vector2 = battle._get_token_slot_global_pos(to_r, to_c, card.category)
				if snd != null:
					snd.play_sfx("card_draw", 0.06, -4.0)
				var tw := tok.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				tw.tween_property(tok, "global_position", dest, battle._dur(0.24))
				await tw.finished

		GameEvent.Type.ATTACK:
			var attacker: CardData = ev.payload.get("attacker")
			var from_r: int = int(ev.payload.get("from_r", 0))
			var from_c: int = int(ev.payload.get("from_c", 0))
			var to_r: int = int(ev.payload.get("to_r", 0))
			var to_c: int = int(ev.payload.get("to_c", 0))
			if attacker == null:
				return
			var tok: BoardToken = ghost_tokens.get(attacker.id)
			var from_pos: Vector2 = tiles[from_r][from_c].get_center_global()
			var target_pos: Vector2 = tiles[to_r][to_c].get_center_global()
			if is_instance_valid(tok):
				tok.set_selected_lift(false)
				tok.global_position = battle._get_token_slot_global_pos(from_r, from_c, attacker.category)
				var atk_dir := (target_pos - from_pos).normalized()
				var on_impact := func() -> void:
					if snd != null:
						snd.play_sfx("attack_hit", 0.08, 1.0)
						snd.play_sfx("sword_clash", 0.08, -5.0)
					if vfx != null:
						vfx.play_impact(target_pos, atk_dir, 1.0)
					FloatingText.spawn_impact(layer, target_pos + Vector2(0, -14), "쾅!", Color(1.0, 0.94, 0.44), 38)
				await tok.play_attack_lunge(target_pos, on_impact, battle._dur(0.08))

		GameEvent.Type.DAMAGE:
			var card := ev.display_card
			var hp_lost: int = int(ev.payload.get("hp_lost", 0))
			var r: int = int(ev.payload.get("r", 0))
			var c: int = int(ev.payload.get("c", 0))
			var center: Vector2 = tiles[r][c].get_center_global()
			if vfx != null:
				vfx.spawn_hit_burst(center, bool(ev.payload.get("is_effect_damage", false)), str(ev.payload.get("damage_source", "default")))
			if hp_lost > 0:
				FloatingText.spawn(layer, center + Vector2(0, 8), "-%d" % hp_lost, Color(1.0, 0.35, 0.30), 28)
			if card != null and ghost_tokens.has(card.id):
				var tok: BoardToken = ghost_tokens[card.id]
				if is_instance_valid(tok):
					tok.card_data = card
					tok.refresh(true, false, 1, card.speed, 1)

		GameEvent.Type.DESTROY:
			var card: CardData = ev.payload.get("card")
			var r: int = int(ev.payload.get("r", 0))
			var c: int = int(ev.payload.get("c", 0))
			var center: Vector2 = tiles[r][c].get_center_global()
			if vfx != null:
				vfx.spawn_destroy_burst(center)
			if card != null and ghost_tokens.has(card.id):
				var tok: BoardToken = ghost_tokens[card.id]
				ghost_tokens.erase(card.id)
				if is_instance_valid(tok):
					await tok.play_destroy_anim()

		GameEvent.Type.SPELL_CAST:
			var tr: int = int(ev.payload.get("target_r", 0))
			var tc: int = int(ev.payload.get("target_c", 0))
			var fx_tag := str(ev.payload.get("fx_tag", ""))
			var target_pos: Vector2 = tiles[tr][tc].get_center_global()
			if vfx != null:
				match fx_tag:
					"sun_pulse":
						FloatingText.spawn(layer, target_pos + Vector2(0, -24), "☀ 태양 펄스!", Color(1.0, 0.90, 0.44), 22)
						await vfx.play_sun_pulse(target_pos, 120.0)
					"thunder_strike":
						await vfx.play_lightning_bolt(target_pos)
					"spirit_sacrifice":
						await vfx.play_wind_bind(target_pos, target_pos)
					"seed_plant", "greening_seed":
						await vfx.play_seed_plant(target_pos)
					"return_tree":
						await vfx.play_return_tree(target_pos)
					"rail_revive":
						await vfx.play_rail_revive(target_pos)
					_:
						await battle.get_tree().create_timer(battle._dur(0.18)).timeout

		GameEvent.Type.BUFF, GameEvent.Type.GROW:
			var card := ev.display_card
			var r: int = int(ev.payload.get("r", 0))
			var c: int = int(ev.payload.get("c", 0))
			var center: Vector2 = tiles[r][c].get_center_global()
			if card != null and ghost_tokens.has(card.id):
				var tok: BoardToken = ghost_tokens[card.id]
				if is_instance_valid(tok):
					tok.card_data = card
					tok.refresh(true, false, 1, card.speed, 1)
					tok.play_stat_buff_flash(str(ev.payload.get("stat", "atk")), Color(0.45, 0.98, 0.56))
			var label := "성장!" if ev.type == GameEvent.Type.GROW else "강화!"
			match ev.payload.get("stat", ""):
				"satiety_hp", "satiety_atk": label = "포만감 -1"
				"freshness": label = "신선도 -1"
			FloatingText.spawn(layer, center + Vector2(0, -14), label, Color(0.45, 0.98, 0.56), 22)
			await battle.get_tree().create_timer(battle._dur(0.28)).timeout

		GameEvent.Type.PROMOTE:
			var old_card: CardData = ev.payload.get("old_card")
			if old_card != null and ghost_tokens.has(old_card.id):
				var old_tok: BoardToken = ghost_tokens[old_card.id]
				ghost_tokens.erase(old_card.id)
				if is_instance_valid(old_tok):
					var tw := old_tok.create_tween()
					tw.tween_property(old_tok, "modulate:a", 0.0, battle._dur(0.18))
					await tw.finished
					old_tok.queue_free()

		GameEvent.Type.CAPTURE_UPDATE:
			var s1: int = int(ev.payload.get("p1", 0))
			if overlays != null:
				overlays.show_tutorial_demo_banner("예시: 점령 칸 수 → %d / %d" % [s1, GameEngine.WIN_CAPTURE_COUNT])

		GameEvent.Type.TURN_START, GameEvent.Type.PHASE_CHANGE:
			if overlays != null:
				var ph := int(ev.payload.get("phase", -1))
				if ph == GameEngine.Phase.DRAW:
					overlays.show_tutorial_demo_banner("예시: 드로우 단계")

		GameEvent.Type.GAME_OVER:
			var w: int = int(ev.payload.get("winner", 0))
			if overlays != null:
				overlays.show_tutorial_demo_banner("예시 결과: %s" % ("승리!" if w == 1 else "게임 종료"))
			await battle.get_tree().create_timer(battle._dur(0.32)).timeout


func pulse_hand(card_id: String) -> void:
	for cid in ghost_hand.keys():
		var cv: CardView = ghost_hand[cid]
		if is_instance_valid(cv) and cv.card_data != null and cv.card_data.card_id == card_id:
			cv.pivot_offset = cv.size * 0.5
			var tw := cv.create_tween()
			tw.tween_property(cv, "scale", Vector2(1.16, 1.16), 0.16)
			tw.tween_property(cv, "scale", Vector2.ONE, 0.18)
			return


func clear_lifts() -> void:
	for cid in ghost_tokens.keys():
		var tok: BoardToken = ghost_tokens[cid]
		if is_instance_valid(tok):
			tok.set_selected_lift(false)


func pulse_token(card_id: String, from_pos: Vector2i) -> void:
	clear_lifts()
	for cid in ghost_tokens.keys():
		var tok: BoardToken = ghost_tokens[cid]
		if is_instance_valid(tok) and tok.card_data != null and tok.card_data.card_id == card_id:
			if from_pos.x < 0 or tok.grid_pos == from_pos:
				tok.set_selected_lift(true)
				return


func pulse_pile(category: CardData.Category) -> void:
	if battle == null:
		return
	var piles: Dictionary = battle.get("_draw_piles")
	if not piles.has(category):
		return
	var panel: Control = piles[category].get("panel")
	if panel == null or not is_instance_valid(panel):
		return
	panel.pivot_offset = panel.size * 0.5
	var orig_mod := panel.modulate
	var tw := panel.create_tween()
	tw.tween_property(panel, "scale", Vector2(1.15, 1.15), 0.16)
	tw.parallel().tween_property(panel, "modulate", Color(1.25, 1.35, 0.9), 0.16)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.18)
	tw.parallel().tween_property(panel, "modulate", orig_mod, 0.18)


func cleanup() -> void:
	for cid in ghost_tokens.keys():
		var tok: BoardToken = ghost_tokens[cid]
		if is_instance_valid(tok):
			tok.queue_free()
	ghost_tokens.clear()
	for cid in ghost_hand.keys():
		var cv: CardView = ghost_hand[cid]
		if is_instance_valid(cv):
			cv.queue_free()
	ghost_hand.clear()
	if layer != null:
		for ch in layer.get_children():
			ch.queue_free()
	engine = null


func _spawn_ghost_token(card: CardData, pos: Vector2i) -> BoardToken:
	var tok := BoardToken.new()
	tok.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(tok)
	tok.setup(card, pos)
	tok.global_position = battle._get_token_slot_global_pos(pos.x, pos.y, card.category)
	tok.modulate.a = 0.92
	ghost_tokens[card.id] = tok
	return tok


func _resolve_hand_slot_pos(idx: int, total: int) -> Vector2:
	var ph: Control = battle.get("_player_hand")
	if ph != null and idx >= 0 and idx < ph.get_child_count():
		var real_cv := ph.get_child(idx) as Control
		if is_instance_valid(real_cv):
			return real_cv.global_position
	var base_x: float = battle.size.x * 0.5 - float(total) * 58.0 + float(idx) * 116.0
	var base_y: float = battle.size.y - 165.0
	return Vector2(base_x, base_y)
