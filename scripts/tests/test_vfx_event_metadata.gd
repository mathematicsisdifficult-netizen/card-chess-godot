extends SceneTree

var passed := 0
var failed := 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL [generic VFX fallback detected]: " + msg)


func _validate_events(events: Array[GameEvent], ctx: String) -> void:
	for ev in events:
		match ev.type:
			GameEvent.Type.ATTACK:
				_assert(ev.payload.has("attack_style") and str(ev.payload.get("attack_style", "")) != "",
					"%s: ATTACK missing attack_style (generic VFX fallback detected)" % ctx)
			GameEvent.Type.DAMAGE:
				_assert(str(ev.payload.get("damage_source", "")) != "",
					"%s: DAMAGE missing damage_source (generic VFX fallback detected)" % ctx)
			GameEvent.Type.MOVE:
				var c: CardData = ev.payload.get("card", null)
				if c != null and c.is_train():
					_assert(ev.payload.has("axis") and str(ev.payload.get("axis", "")) != "",
						"%s: train MOVE missing axis (generic VFX fallback detected)" % ctx)
			GameEvent.Type.BUFF:
				if str(ev.payload.get("stat", "")) == "track":
					_assert(ev.payload.has("axis") and str(ev.payload.get("axis", "")) != "",
						"%s: track BUFF missing axis (generic VFX fallback detected)" % ctx)
			GameEvent.Type.SPELL_CAST:
				var has_tag := str(ev.payload.get("fx_tag", "")) != "" or str(ev.payload.get("spell_kind", "")) != ""
				_assert(has_tag, "%s: SPELL_CAST missing fx_tag/spell_kind (generic VFX fallback detected)" % ctx)


func _init() -> void:
	_test_attacks_and_spells()
	_test_elf_summons_and_return()
	_test_dwarf_rail_and_revive()
	print("VFX Event Metadata Test Summary: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _test_attacks_and_spells() -> void:
	var db := CardDatabase.new()
	var eng := GameEngine.new()
	eng.start_new_game("slaughter_orc", "treelord_elf")
	eng.phase = GameEngine.Phase.PLAY
	eng.current_player = 1

	var enemy := db.create_card_instance("elf_wind_priest", 8001, 2)
	enemy.hp = 10
	enemy.max_hp = 10
	eng.set_card_at(2, 1, enemy)

	# melee, archer, mage attacks
	for b_idx in ["melee", "archer", "mage"]:
		var u := CardData.new()
		u.id = 8010 + ["melee", "archer", "mage"].find(b_idx)
		u.owner = 1
		u.race = "slaughter_orc"
		u.category = CardData.Category.UNIT
		u.behavior = b_idx
		u.atk = 1
		u.hp = 5
		u.max_hp = 5
		eng._grant_basic_actions(u)
		eng.set_card_at(2, 0, u)
		var evs := eng.attack_piece(u.id, 2, 1)
		_validate_events(evs, "attack_" + b_idx)
		eng.clear_slot(2, 0, u)

	# fire strike spell
	var fire := CardData.new()
	fire.id = 8020
	fire.owner = 1
	fire.race = "slaughter_orc"
	fire.category = CardData.Category.MAGIC
	fire.meta = {"kind": "damage", "value": 2}
	eng.hands[1].append(fire)
	_validate_events(eng.play_card(1, fire.id, 2, 1), "fire_strike")

	# greening_row SUMMON fx_tag
	var gr := db.create_card_instance("elf_greening", 8021, 1)
	if gr == null:
		gr = CardData.new()
		gr.id = 8021
		gr.owner = 1
		gr.race = "treelord_elf"
		gr.category = CardData.Category.MAGIC
		gr.meta = {"magic_type": "summon", "space_effect": "tree_row"}
	var ally_row3 := db.create_card_instance("elf_wind_priest", 8022, 1)
	eng.set_card_at(3, 3, ally_row3)
	eng.hands[1].append(gr)
	var gr_evs := eng.play_card(1, gr.id, 3, 0)
	_validate_events(gr_evs, "greening_row")
	var gr_summon_count := 0
	for ev in gr_evs:
		if ev.type == GameEvent.Type.SUMMON:
			gr_summon_count += 1
			_assert(str(ev.payload.get("fx_tag", "")) == "greening_seed",
				"greening_row SUMMON missing fx_tag == greening_seed (generic VFX fallback detected)")
	_assert(gr_summon_count > 0, "greening_row emitted at least one SUMMON")


func _test_elf_summons_and_return() -> void:
	var db := CardDatabase.new()
	var eng := GameEngine.new()
	eng.start_new_game("treelord_elf", "slaughter_orc")
	eng.phase = GameEngine.Phase.PLAY
	eng.current_player = 1

	var wp := db.create_card_instance("elf_wind_priest", 8101, 1)
	eng._grant_basic_actions(wp)
	eng.set_card_at(2, 0, wp)
	var ws_evs := eng.execute_active(wp.id, "priest_spirit_summon", Vector2i(2, 1))
	for ev in ws_evs:
		if ev.type == GameEvent.Type.SUMMON:
			_assert(str(ev.payload.get("fx_tag", "")) == "wind_spirit_summon",
				"wind_spirit SUMMON missing fx_tag (generic VFX fallback detected)")

	var fp := db.create_card_instance("elf_forest_priest", 8102, 1)
	eng._grant_basic_actions(fp)
	eng.set_card_at(1, 0, fp)
	var sp_evs := eng.execute_active(fp.id, "priest_plant_seed", Vector2i(1, 1))
	for ev in sp_evs:
		if ev.type == GameEvent.Type.SUMMON:
			_assert(str(ev.payload.get("fx_tag", "")) == "seed_plant",
				"seed_plant SUMMON missing fx_tag (generic VFX fallback detected)")

	# return_tree on kill
	var ret_unit := db.create_card_instance("elf_wind_priest", 8103, 1)
	ret_unit.atk = 5
	ret_unit.hp = 5
	ret_unit.max_hp = 5
	ret_unit.meta["return"] = true
	eng._grant_basic_actions(ret_unit)
	eng.set_card_at(0, 1, ret_unit)
	var killer := db.create_card_instance("elf_wind_priest", 8104, 2)
	killer.atk = 10
	killer.hp = 10
	killer.max_hp = 10
	eng._grant_basic_actions(killer)
	eng.set_card_at(0, 2, killer)
	eng.current_player = 2
	var kill_evs := eng.attack_piece(killer.id, 0, 1)
	_validate_events(kill_evs, "return_kill")
	var found_return_tree := false
	for ev in kill_evs:
		if ev.type == GameEvent.Type.SUMMON and ev.payload.get("card") != null and ev.payload.get("card").is_tree():
			found_return_tree = true
			_assert(str(ev.payload.get("fx_tag", "")) == "return_tree",
				"return SUMMON missing fx_tag == return_tree (generic VFX fallback detected)")
	_assert(found_return_tree, "return trigger emitted tree SUMMON")


func _test_dwarf_rail_and_revive() -> void:
	var db := CardDatabase.new()
	var eng := GameEngine.new()
	eng.start_new_game("rail_dwarf", "slaughter_orc")
	eng.phase = GameEngine.Phase.PLAY
	eng.current_player = 1

	var train := db.create_card_instance("dwarf_express_train", 8201, 1)
	eng._grant_basic_actions(train)
	eng.set_card_at(3, 1, train)
	_validate_events(eng.move_piece(train.id, 2, 1), "train_normal_move")
	_validate_events(eng.execute_active(train.id, "switch_track", Vector2i(2, 1)), "train_switch_track")
	var ram_targets := eng.get_active_targets(train.id, "nonstop_ram", 1)
	if not ram_targets.is_empty():
		_validate_events(eng.execute_active(train.id, "nonstop_ram", ram_targets[0]), "train_nonstop_ram")

	# head_on_collision
	var col_train := db.create_card_instance("dwarf_armored_train", 8202, 1)
	col_train.hp = 6
	col_train.max_hp = 6
	col_train.defense = 2
	eng.set_card_at(1, 0, col_train)
	var enemy := db.create_card_instance("orc_double_blade", 8203, 2)
	enemy.innate_atk = 2
	enemy.atk = 2
	enemy.hp = 4
	enemy.max_hp = 4
	eng.set_card_at(1, 1, enemy)
	var hoc := db.create_card_instance("dwarf_head_on_collision", 8204, 1)
	eng.hands[1].append(hoc)
	var hoc_evs := eng.play_card(1, hoc.id, 1, 0, 1, 1)
	_validate_events(hoc_evs, "head_on_collision")

	# depot_revive
	var depot := db.create_card_instance("dwarf_depot", 8205, 1)
	eng.set_card_at(3, 2, depot)
	var deb := CardData.create_debris(8206, 1)
	eng.set_card_at(3, 3, deb)
	var dead_train := db.create_card_instance("dwarf_armored_train", 8207, 1)
	eng.graveyard[1].append(dead_train)
	var rev_evs := eng.execute_active(depot.id, "depot_revive", Vector2i(3, 3))
	_validate_events(rev_evs, "depot_revive")
	var found_rail_revive := false
	for ev in rev_evs:
		if ev.type == GameEvent.Type.SUMMON and ev.payload.get("card") == dead_train:
			found_rail_revive = true
			_assert(str(ev.payload.get("fx_tag", "")) == "rail_revive",
				"depot_revive SUMMON missing fx_tag == rail_revive (generic VFX fallback detected)")
	_assert(found_rail_revive, "depot_revive emitted train SUMMON")
