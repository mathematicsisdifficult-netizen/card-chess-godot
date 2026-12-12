extends SceneTree

## A~D + 6-1 도살자 오크 + 6-2 트리로드 엘프 정식 규칙 자동 검증 스크립트

var passed := 0
var failed := 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("[FAIL] ", msg)


func _initialize() -> void:
	_test_placement_and_global_turns()
	_test_combat_and_effect_damage_and_no_counter()
	_test_overheal_forbidden()
	_test_unit_and_building_behaviors()
	_test_summon_magic_immediate_action_and_graveyard()
	_test_deck_exhaustion_rule()
	_test_surrender_rule()
	_test_slaughter_orc_mechanics()
	_test_slaughter_has_no_turn_limit()
	_test_treelord_elf_mechanics()
	_test_treelord_elf_rework()
	_test_rail_dwarf_mechanics()
	_test_armored_train_counter_damage()
	_test_patch_balance_and_gimmicks()
	_test_forced_reckoning_rule()

	print("Card Chess Rules Test Summary: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _test_placement_and_global_turns() -> void:
	var eng := GameEngine.new()
	eng.start_new_game()
	_assert(eng.turn_number == 1 and eng.current_player == 1, "Turn 1 is P1")
	eng.draw_card(1, CardData.Category.UNIT)

	var unit_card: CardData = eng.hands[1][0]
	var cells := eng.get_valid_play_cells(1, unit_card)
	_assert(cells.size() == 4, "P1 can place on 4 home-row cells")
	for p in cells:
		_assert(p.x == 3, "P1 home row is row index 3")

	eng.end_turn()
	_assert(eng.turn_number == 2 and eng.current_player == 2, "Turn 2 is P2")
	eng.draw_card(2, CardData.Category.UNIT)
	var p2_unit: CardData = eng.hands[2][0]
	var p2_cells := eng.get_valid_play_cells(2, p2_unit)
	for p in p2_cells:
		_assert(p.x == 0, "P2 home row is row index 0")


func _test_combat_and_effect_damage_and_no_counter() -> void:
	var eng := GameEngine.new()
	eng.start_new_game()
	eng.phase = GameEngine.Phase.PLAY

	var atk_card := CardData._make_template("전사A", CardData.Category.UNIT, "slaughter_orc", 3, 4, 1, "warrior", "", "")
	atk_card.id = 101
	atk_card.owner = 1
	eng._grant_basic_actions(atk_card)
	eng.set_card_at(2, 1, atk_card)

	var def_card := CardData._make_template("적전사", CardData.Category.UNIT, "treelord_elf", 5, 4, 2, "warrior", "", "")
	def_card.id = 102
	def_card.owner = 2
	eng.set_card_at(1, 1, def_card)

	eng.attack_piece(101, 1, 1)
	_assert(def_card.defense == 0 and def_card.hp == 3, "Combat damage consumes DEF permanently first, then HP")
	_assert(atk_card.hp == 4 and atk_card.defense == 1, "No counterattack on normal combat")

	var mage := CardData._make_template("마법사", CardData.Category.UNIT, "slaughter_orc", 2, 3, 0, "mage", "", "")
	mage.id = 103
	mage.owner = 1
	eng._grant_basic_actions(mage)
	eng.set_card_at(2, 2, mage)

	var tank := CardData._make_template("석상", CardData.Category.BUILDING, "treelord_elf", 0, 5, 3, "", "statue", "")
	tank.id = 104
	tank.owner = 2
	eng.set_card_at(1, 3, tank)

	eng.attack_piece(103, 1, 3)
	_assert(tank.defense == 3 and tank.hp == 3, "Mage attack ignores DEF (effect damage)")


func _test_overheal_forbidden() -> void:
	var eng := GameEngine.new()
	eng.start_new_game()
	eng.phase = GameEngine.Phase.PLAY

	var full_hp := CardData._make_template("풀피", CardData.Category.UNIT, "slaughter_orc", 2, 4, 0, "warrior", "", "")
	full_hp.id = 201
	full_hp.owner = 1
	eng.set_card_at(3, 0, full_hp)

	var hurt := CardData._make_template("부상", CardData.Category.UNIT, "slaughter_orc", 2, 4, 0, "warrior", "", "")
	hurt.id = 202
	hurt.owner = 1
	hurt.hp = 2
	eng.set_card_at(3, 1, hurt)

	var heal_spell := CardData._make_template("회복", CardData.Category.MAGIC, "slaughter_orc", 0, 0, 0, "", "", "", {"magic_type": "normal", "spell_kind": "heal", "value": 5})
	heal_spell.id = 203
	heal_spell.owner = 1
	eng.hands[1].append(heal_spell)

	var valid := eng.get_valid_play_cells(1, heal_spell)
	_assert(valid.size() == 1 and valid[0] == Vector2i(3, 1), "Heal excludes max-HP allies")
	eng.play_card(1, 203, 3, 1)
	_assert(hurt.hp == 4, "Heal caps at max_hp (no over-heal)")


func _test_unit_and_building_behaviors() -> void:
	var eng := GameEngine.new()
	eng.start_new_game()
	eng.phase = GameEngine.Phase.PLAY

	var archer := CardData._make_template("궁수", CardData.Category.UNIT, "slaughter_orc", 2, 2, 0, "archer", "", "")
	archer.id = 301
	archer.owner = 1
	eng._grant_basic_actions(archer)
	eng.set_card_at(3, 0, archer)
	eng.move_piece(301, 2, 0)
	_assert(archer.attack_chances == 0, "Archer loses attack chance after moving")

	# 기동(+2) (momentum): 이동 전 ATK 0(공격 불가) -> 일반 이동 후 +2 -> 2회 이동 중첩 +4 -> 턴 종료 소멸
	var wolf := CardData._make_template("늑대 기수", CardData.Category.UNIT, "slaughter_orc", 0, 2, 0, "warrior", "", "", {"momentum": 2})
	wolf.id = 302
	wolf.owner = 1
	eng._grant_basic_actions(wolf)
	wolf.move_chances = 2
	eng.set_card_at(2, 2, wolf)
	var dummy := CardData._make_template("적", CardData.Category.UNIT, "treelord_elf", 1, 5, 0, "warrior", "", "")
	dummy.id = 303
	dummy.owner = 2
	eng.set_card_at(1, 2, dummy)
	_assert(eng.get_valid_attacks(302).is_empty(), "Momentum 0-ATK unit cannot attack before moving")
	eng.move_piece(302, 2, 1)
	_assert(wolf.temp_atk == 2 and wolf.get_effective_atk() == 2, "Momentum grants +2 temp ATK on normal move")
	eng.move_piece(302, 2, 2)
	_assert(wolf.temp_atk == 4 and wolf.get_effective_atk() == 4, "Momentum stacks (+4) on multiple moves in same turn")
	_assert(eng.get_valid_attacks(302).has(Vector2i(1, 2)), "Momentum unit can attack after gaining temp ATK")
	eng.end_turn()
	_assert(wolf.temp_atk == 0 and wolf.get_effective_atk() == 0, "Momentum temp ATK expires at end of turn")
	eng.clear_slot(2, 2, wolf)
	eng.turn_number = 3
	eng.current_player = 1
	eng.phase = GameEngine.Phase.PLAY

	var spirit := CardData._make_template("정령", CardData.Category.UNIT, "slaughter_orc", 0, 3, 0, "spirit", "", "")
	spirit.id = 304
	spirit.owner = 1
	eng._grant_basic_actions(spirit)
	eng.set_card_at(3, 3, spirit)
	_assert(eng.get_valid_moves(304).has(Vector2i(2, 2)), "Spirit can move diagonally")
	_assert(eng.get_valid_attacks(304).is_empty(), "Spirit cannot attack")

	var tent := CardData._make_template("천막", CardData.Category.BUILDING, "slaughter_orc", 0, 3, 1, "", "tent", "")
	tent.id = 305
	tent.owner = 1
	eng._grant_basic_actions(tent)
	eng.set_card_at(3, 2, tent)
	_assert(eng.get_valid_moves(305).has(Vector2i(2, 3)), "Tent can move diagonally")
	_assert(eng.get_valid_attacks(305).is_empty(), "Tent cannot attack")

	var statue := CardData._make_template("석상", CardData.Category.BUILDING, "slaughter_orc", 0, 5, 3, "", "statue", "")
	statue.id = 306
	statue.owner = 1
	eng._grant_basic_actions(statue)
	eng.set_card_at(0, 3, statue)
	_assert(eng.get_valid_moves(306).is_empty() and eng.get_valid_attacks(306).is_empty(), "Statue cannot move or attack")


func _test_summon_magic_immediate_action_and_graveyard() -> void:
	var eng := GameEngine.new()
	eng.start_new_game()
	eng.phase = GameEngine.Phase.PLAY

	var summon_spell := CardData._make_template("골렘 소환", CardData.Category.MAGIC, "slaughter_orc", 0, 0, 0, "", "", "", {
		"magic_type": "summon",
		"summon_as": {"name": "강철 골렘", "category": CardData.Category.UNIT, "atk": 4, "hp": 2, "defense": 0, "behavior": "warrior", "effect_text": ""}
	})
	summon_spell.id = 401
	summon_spell.owner = 1
	eng.hands[1].append(summon_spell)

	eng.play_card(1, 401, 1, 1)
	_assert(eng.graveyard[1].is_empty(), "Summon magic does not go to graveyard on cast")
	var golem := eng.get_card_at(1, 1)
	_assert(golem != null and golem.id == 401 and golem.category == CardData.Category.UNIT, "Summon magic transforms into UNIT")
	_assert(golem.move_chances == 1 and golem.attack_chances == 1, "Transformed summon can move and attack immediately")

	eng._apply_damage(golem, 5, 1, 1, true)
	_assert(eng.graveyard[1].size() == 1 and eng.graveyard[1][0].category == CardData.Category.UNIT and eng.graveyard[1][0].name == "강철 골렘", "Destroyed summon goes to graveyard as transformed unit")


func _test_deck_exhaustion_rule() -> void:
	var eng := GameEngine.new()
	eng.start_new_game()

	for cat in [CardData.Category.UNIT, CardData.Category.BUILDING, CardData.Category.MAGIC]:
		eng.decks[1][cat].clear()
		eng.decks[2][cat].clear()
	var c1 := CardData._make_template("P1마지막", CardData.Category.UNIT, "slaughter_orc", 2, 2, 0, "warrior", "", "")
	c1.id = 501
	c1.owner = 1
	var c2 := CardData._make_template("P2마지막", CardData.Category.UNIT, "treelord_elf", 2, 2, 0, "warrior", "", "")
	c2.id = 502
	c2.owner = 2
	eng.decks[1][CardData.Category.UNIT].append(c1)
	eng.decks[2][CardData.Category.UNIT].append(c2)

	eng.draw_card(1, CardData.Category.UNIT)
	_assert(not eng.exhaustion_final_turn and not eng.is_game_over, "Only P1 exhausted does NOT trigger final turn")

	eng.play_card(1, 501, 3, 0)
	eng.end_turn()
	_assert(not eng.is_game_over and eng.current_player == 2, "Game continues to P2 turn")

	eng.draw_card(2, CardData.Category.UNIT)
	_assert(eng.exhaustion_final_turn and not eng.is_game_over, "Both exhausted flags final turn, allows playing this turn")

	eng.end_turn()
	_assert(eng.is_game_over and eng.winner == 1, "Ending final turn triggers game over by capture count")


func _test_surrender_rule() -> void:
	var eng1 := GameEngine.new()
	eng1.start_new_game()
	var ev1 := eng1.surrender(1)
	_assert(eng1.is_game_over and eng1.winner == 2, "P1 surrender grants P2 victory")
	_assert(ev1.size() == 1 and ev1[0].payload.get("reason", "") == "surrender", "Surrender emits GAME_OVER with surrender reason")

	var eng2 := GameEngine.new()
	eng2.start_new_game()
	eng2.surrender(2)
	_assert(eng2.is_game_over and eng2.winner == 1, "P2 surrender grants P1 victory")


func _test_slaughter_orc_mechanics() -> void:
	var eng := GameEngine.new()
	eng.start_new_game("slaughter_orc", "treelord_elf")
	eng.phase = GameEngine.Phase.PLAY

	var db := CardData._make_template("쌍날 전사", CardData.Category.UNIT, "slaughter_orc", 3, 3, 0, "warrior", "", "", {"slaughter": true})
	db.id = 601
	db.owner = 1
	eng._grant_basic_actions(db)
	eng.set_card_at(2, 1, db)

	var enemy := CardData._make_template("적전사", CardData.Category.UNIT, "treelord_elf", 4, 3, 0, "warrior", "", "")
	enemy.id = 602
	enemy.owner = 2
	eng.set_card_at(1, 1, enemy)

	eng.attack_piece(601, 1, 1)
	var meat := eng.get_building_at(1, 1)
	_assert(meat != null and meat.is_meat() and meat.owner == 1, "Slaughter spawns ally Meat on enemy unit death")
	_assert(meat.innate_atk == 4 and meat.innate_hp == 3, "Meat inherits victim innate ATK/HP")

	var butcher := CardData._make_template("늑대 푸줏간", CardData.Category.BUILDING, "slaughter_orc", 0, 3, 0, "", "statue", "", {"butcher_dismantle": {"stat": "atk", "label": "해체(ATK)"}})
	butcher.id = 603
	butcher.owner = 1
	eng.set_card_at(3, 0, butcher)
	var specs := eng.get_active_specs(603)
	_assert(specs.size() == 1 and specs[0]["id"] == "dismantle", "Wolf Butcher exposes dismantle active")
	eng.execute_active(603, "dismantle", Vector2i(1, 1), Vector2i(2, 1))
	_assert(eng.get_card_at(1, 1) == null, "Dismantled meat is destroyed")
	_assert(db.atk == 6 and db.satiety_atk == 3, "Wolf Butcher grants meat current HP (3) to ATK permanently (3 + 3 = 6) and records satiety")

	var trap := CardData._make_template("덫", CardData.Category.BUILDING, "slaughter_orc", 0, 1, 0, "", "statue", "", {"trap_retaliation_kill": true})
	trap.id = 604
	trap.owner = 2
	eng.set_card_at(2, 2, trap)
	db.attack_chances = 1
	eng.attack_piece(601, 2, 2)
	_assert(eng.get_card_at(2, 2) == null and eng.get_card_at(2, 1) == null, "Trap kills attacker on combat kill without spawning meat")

	var promo_unit := CardData._make_template("쌍날 전사", CardData.Category.UNIT, "slaughter_orc", 3, 3, 0, "warrior", "", "", {"slaughter": true})
	promo_unit.id = 605
	promo_unit.owner = 1
	eng.set_card_at(0, 0, promo_unit)
	var pspecs := eng.get_active_specs(605)
	_assert(pspecs.size() == 1 and pspecs[0]["id"] == "promote", "Unit on enemy row 1 can promote")
	eng.execute_active(605, "promote")
	var hero := eng.get_unit_at(0, 0)
	_assert(hero != null and hero.is_hero() and hero.name == "갈고리 도살자", "Promoted into Hook Butcher")
	_assert(hero.meta.get("slaughter", false), "Promoted Hook Butcher has slaughter passive")
	_assert(hero.move_chances == 0 and hero.attack_chances == 0, "Hero cannot act on summon turn")
	_assert(butcher.max_hp == 3, "Hook Butcher no longer grants hero_maxhp_aura")

	eng.turn_number = 3
	eng.current_player = 1
	eng._grant_basic_actions(hero)
	var target_e := CardData._make_template("약한적", CardData.Category.UNIT, "treelord_elf", 1, 2, 1, "warrior", "", "")
	target_e.id = 606
	target_e.owner = 2
	eng.set_card_at(0, 3, target_e)
	var htargets := eng.get_active_targets(hero.id, "hook_grab", 1)
	_assert(htargets.has(Vector2i(0, 3)), "Hook Grab targets clear-line non-coexisting enemy")
	eng.execute_active(hero.id, "hook_grab", Vector2i(0, 3), Vector2i(0, 1))
	_assert(eng.get_unit_at(0, 1) == target_e and eng.get_unit_at(0, 3) == null, "Hook Grab pulls target to empty cell between grabber and target")


func _test_slaughter_has_no_turn_limit() -> void:
	var db := load("res://scripts/core/CardDatabase.gd") as GDScript

	# 일반 도살 유닛도 같은 턴에 여러 번 도살 가능
	var eng := GameEngine.new()
	eng.start_new_game("slaughter_orc", "treelord_elf")
	eng.phase = GameEngine.Phase.PLAY
	var killer: CardData = db.create_card_instance("orc_double_blade", 930, 1)
	eng._grant_basic_actions(killer)
	killer.attack_chances = 2
	eng.set_card_at(2, 1, killer)

	var victim1: CardData = db.create_card_instance("orc_double_blade", 931, 2)
	victim1.hp = 1
	eng.set_card_at(1, 1, victim1)
	eng.attack_piece(killer.id, 1, 1)
	var meat1 := eng.get_building_at(1, 1)
	_assert(meat1 != null and meat1.is_meat() and meat1.owner == 1, "Regular slaughter spawns Meat on first combat kill")

	var victim2: CardData = db.create_card_instance("orc_hook_thrower", 932, 2)
	victim2.hp = 1
	eng.set_card_at(2, 0, victim2)
	eng.attack_piece(killer.id, 2, 0)
	var meat2 := eng.get_building_at(2, 0)
	_assert(meat2 != null and meat2.is_meat() and meat2.owner == 1, "Regular slaughter spawns Meat on second combat kill in the same turn")

	# 갈고리 도살자도 동일하게 턴 제한 없이 도살
	var hero_eng := GameEngine.new()
	hero_eng.start_new_game("slaughter_orc", "treelord_elf")
	hero_eng.phase = GameEngine.Phase.PLAY
	var hero: CardData = db.create_card_instance("orc_hook_butcher", 933, 1)
	hero_eng._grant_basic_actions(hero)
	hero.attack_chances = 2
	hero_eng.set_card_at(2, 1, hero)
	_assert(bool(hero.meta.get("slaughter", false)), "Hook Butcher has slaughter passive")

	var hero_victim1: CardData = db.create_card_instance("orc_double_blade", 934, 2)
	hero_victim1.hp = 1
	hero_eng.set_card_at(1, 1, hero_victim1)
	hero_eng.attack_piece(hero.id, 1, 1)
	var hero_meat1 := hero_eng.get_building_at(1, 1)
	_assert(hero_meat1 != null and hero_meat1.is_meat() and hero_meat1.owner == 1, "Hook Butcher slaughter spawns Meat on first combat kill")

	var hero_victim2: CardData = db.create_card_instance("orc_hook_thrower", 935, 2)
	hero_victim2.hp = 1
	hero_eng.set_card_at(2, 0, hero_victim2)
	hero_eng.attack_piece(hero.id, 2, 0)
	var hero_meat2 := hero_eng.get_building_at(2, 0)
	_assert(hero_meat2 != null and hero_meat2.is_meat() and hero_meat2.owner == 1, "Hook Butcher slaughter spawns Meat on second combat kill in the same turn")


func _test_treelord_elf_mechanics() -> void:
	var eng := GameEngine.new()
	eng.start_new_game("treelord_elf", "slaughter_orc")
	eng.phase = GameEngine.Phase.PLAY

	# 1) 녹지화: 적이 없는 행(2행) 전체에 씨앗 나무 4장 소환
	var green_ally := CardData._make_template("숲의 사제", CardData.Category.UNIT, "treelord_elf", 0, 3, 0, "mage", "", "")
	green_ally.id = 700
	green_ally.owner = 1
	eng.set_card_at(2, 3, green_ally)
	var green := CardData._make_template("녹지화", CardData.Category.MAGIC, "treelord_elf", 0, 0, 0, "", "", "", {"magic_type": "summon", "space_effect": "tree_row"})
	green.id = 701
	green.owner = 1
	eng.hands[1].append(green)
	eng.play_card(1, 701, 2, 0)
	var tree_count := 0
	for c in GameEngine.COLS:
		var b := eng.get_building_at(2, c)
		if b != null and b.is_tree() and int(b.meta.get("tree_stage", 0)) == 1:
			tree_count += 1
	_assert(tree_count == 3, "Greening summons seed trees across empty cells in ally row")

	# 2) 소유자 턴 시작마다 1단계 성장 (P2 턴에는 미성장, 다음 P1 턴에 묘목 2단계)
	eng.end_turn() # Turn 2 (P2)
	_assert(int(eng.get_building_at(2, 0).meta["tree_stage"]) == 1, "Tree does NOT grow on opponent turn")
	eng.end_turn() # Turn 3 (P1)
	_assert(int(eng.get_building_at(2, 0).meta["tree_stage"]) == 2, "Tree grows to sapling (stage 2) on owner turn start")
	_assert(eng.get_building_at(2, 0).allows_unit_coexist(), "Sapling (stage 2) allows unit housing coexistence")

	# 3) 수용 공존 + 공존 붕괴(건물 파괴 시 내부 유닛 동반 파괴)
	var temple := CardData._make_template("바람 사원", CardData.Category.BUILDING, "treelord_elf", 3, 4, 0, "", "statue", "", {"allows_unit_coexist": true, "temple_extra_action": {"value": 1}})
	temple.id = 702
	temple.owner = 1
	eng.set_card_at(3, 0, temple)

	var priest := CardData._make_template("바람의 사제", CardData.Category.UNIT, "treelord_elf", 0, 3, 0, "mage", "", "", {"priest_spirit_summon": {"building": "바람 사원"}})
	priest.id = 703
	priest.owner = 1
	eng._grant_basic_actions(priest)
	eng.set_card_at(3, 1, priest)

	eng.phase = GameEngine.Phase.PLAY
	eng.execute_active(703, "priest_spirit_summon", Vector2i(3, 0))
	_assert(eng.is_cell_coexisting(3, 0), "Wind Spirit is housed inside Wind Temple (coexistence)")
	_assert(eng.get_card_at(3, 0) == temple, "Building protects housed unit as top combat target")

	# 건물 파괴 -> 내부 바람 정령도 동반 파괴
	eng._apply_damage(temple, 10, 3, 0, true)
	_assert(eng.is_cell_empty(3, 0), "Coexistence collapse destroys housed unit when building dies")

	# 4) 엔트로드 프로모션 + 턴 종료 고목 성장 + 엔트 소환
	eng.get_building_at(2, 0).set_tree_stage(3)
	var promo_elf := CardData._make_template("태양의 사제", CardData.Category.UNIT, "treelord_elf", 1, 3, 0, "mage", "", "")
	promo_elf.id = 704
	promo_elf.owner = 1
	eng.set_card_at(0, 0, promo_elf)
	eng.execute_active(704, "promote")
	var entlord := eng.get_unit_at(0, 0)
	_assert(entlord != null and entlord.name == "엔트로드", "Treelord Elf promotes into Entlord")

	# 턴 종료 후 다음 P1 턴 시작 시 엔트로드 행(0행) 빈 칸에 씨앗 소환 + 고목(2,0) 스탯 3/3/0 유지
	eng.end_turn()
	var mature := eng.get_building_at(2, 0)
	_assert(mature.atk == 3 and mature.max_hp == 3 and mature.hp == 3 and mature.defense == 0, "Mature tree has 3/3/0 stats")

	# 다음 P1 턴에 움직여라(entwine_column) 발동 -> 지정 열 고목이 엔트(전사, 귀환)로 변환
	eng.end_turn()
	eng.phase = GameEngine.Phase.PLAY
	eng.execute_active(entlord.id, "entwine_column", Vector2i(2, 0))
	var ent := eng.get_unit_at(2, 0)
	_assert(ent != null and ent.name == "엔트" and ent.atk == 3 and ent.hp == 3 and ent.defense == 0 and bool(ent.meta.get("return", false)), "Entwine Column converts mature tree into Ent with inherited 3/3/0 and Return")


func _test_rail_dwarf_mechanics() -> void:
	var eng := GameEngine.new()
	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	eng.start_new_game("rail_dwarf", "treelord_elf")
	eng.phase = GameEngine.Phase.PLAY

	# 1) 열차 세로 노선 / 속력(1~n) / 노선 전환 / 철거+3 건물 파괴 -> 잔해 소환
	var demo_train: CardData = db.create_card_instance("dwarf_demolition_train", 801, 1)
	eng.set_card_at(3, 1, demo_train)
	eng._grant_basic_actions(demo_train)
	var v_moves := eng.get_valid_moves(801)
	_assert(v_moves.size() == 1 and v_moves[0] == Vector2i(2, 1), "Vertical speed-1 train moves only vertically")

	var fuel: CardData = db.create_card_instance("dwarf_fuel_base", 802, 1)
	eng.set_card_at(3, 0, fuel) # 다른 열(0열)에 배치해도 필드 전체 세로 열차에 ATK+1 / 속력+1 적용!
	eng._sync_hero_auras()
	_assert(eng.get_effective_speed(demo_train, 3, 1) == 2, "Fuel base grants +1 temp speed to vertical non-express train field-wide")
	_assert(demo_train.atk == 2, "Fuel base grants +1 ATK to vertical train field-wide (1 -> 2)")

	# 급행 열차는 1/3/1 능력치 및 급유기지 속력/가속 미적용 확인 (세로 ATK+1은 적용)
	var express: CardData = db.create_card_instance("dwarf_express_train", 803, 1)
	_assert(express.atk == 1 and express.hp == 3 and express.defense == 1, "Express Train base stats are 1/3/1")
	eng.set_card_at(2, 1, express)
	eng._grant_basic_actions(express)
	eng._sync_hero_auras()
	_assert(eng.get_effective_speed(express, 2, 1) == 2, "Fuel base speed does not apply to Express Train")
	_assert(express.atk == 2, "Fuel base ATK+1 applies to vertical Express Train")
	var accel: CardData = db.create_card_instance("dwarf_accelerate", 804, 1)
	eng.hands[1].append(accel)
	var accel_targets := eng.get_valid_play_cells(1, accel)
	_assert(accel_targets.has(Vector2i(3, 1)) and not accel_targets.has(Vector2i(2, 1)), "Accelerate targets normal train and excludes Express Train")

	# 정비기지(다른 열 배치) + 노선 전환: 남은 이동기회 0으로 소멸, 세로 ATK+1 해제 & 가로 DEF+1 즉시 적용!
	var maint: CardData = db.create_card_instance("dwarf_maintenance_base", 806, 1)
	eng.set_card_at(0, 0, maint)
	eng._grant_basic_actions(maint)
	var moves_before_switch := demo_train.move_chances
	eng.execute_active(801, "switch_track")
	_assert(demo_train.track_axis == "horizontal", "Switch track changes vertical to horizontal")
	_assert(demo_train.move_chances == moves_before_switch, "Switch track does NOT consume move chances")
	_assert(eng.get_effective_speed(demo_train, 3, 1) == 1, "Fuel base speed bonus disappears on horizontal track")
	_assert(demo_train.atk == 1, "Fuel base ATK+1 disappears on horizontal track")
	_assert(demo_train.defense == 2, "Maintenance base grants +1 DEF immediately on horizontal track (1 -> 2)")

	# 철거열차 패시브: 적 건물 파괴 시 추가 이동기회 +1 (장갑열차는 미적용)
	var dmove: CardData = db.create_card_instance("dwarf_demolition_train", 860, 1)
	eng.set_card_at(1, 3, dmove)
	eng._grant_basic_actions(dmove)
	var demo_bld: CardData = db.create_card_instance("elf_forest_temple", 861, 2)
	eng.set_card_at(0, 3, demo_bld) # 세로 노선 정면(0,3)
	var dmove_before := dmove.move_chances
	var dmove_evs := eng.attack_piece(860, 0, 3)
	_assert(eng.get_building_at(0, 3) != null and eng.get_building_at(0, 3).is_debris(), "Demolition train destroys enemy building (spawns debris)")
	_assert(dmove.move_chances == dmove_before + 1, "Demolition train gains +1 move chance on enemy building destroy")
	var has_move_buff_ev := false
	for ev in dmove_evs:
		if ev.type == GameEvent.Type.BUFF and str(ev.payload.get("stat", "")) == "move" and ev.payload.get("card") == dmove:
			has_move_buff_ev = true
	_assert(has_move_buff_ev, "Demolition train emits move BUFF event on enemy building destroy")
	var arm_move: CardData = db.create_card_instance("dwarf_armored_train", 862, 1)
	eng.set_card_at(1, 2, arm_move)
	eng._grant_basic_actions(arm_move)
	var arm_bld: CardData = db.create_card_instance("elf_forest_temple", 863, 2)
	arm_bld.hp = 2 # 장갑열차(ATK1+철거1=2)로 파괴 가능하도록
	eng.set_card_at(0, 2, arm_bld) # 세로 노선 정면(0,2)
	var arm_move_before := arm_move.move_chances
	eng.attack_piece(862, 0, 2)
	_assert(arm_move.move_chances == arm_move_before, "Armored train does NOT gain move bonus on building destroy")
	eng.clear_slot(0, 3, eng.get_building_at(0, 3))
	eng.clear_slot(0, 2, eng.get_building_at(0, 2))
	eng.clear_slot(1, 3, dmove)
	eng.clear_slot(1, 2, arm_move)

	# 장갑열차: 1/4/1 + 기존 매턴 HP 회복 패시브 없음 (신규 반격 패시브는 별도 테스트)
	var armor: CardData = db.create_card_instance("dwarf_armored_train", 864, 1)
	_assert(armor.atk == 1 and armor.hp == 4 and armor.max_hp == 4 and armor.defense == 1, "Armored train base stats are 1/4/1")
	eng.set_card_at(2, 3, armor)
	armor.hp = 2
	eng.turn_number = 2 # next end_turn -> P1 turn 3
	eng.current_player = 2
	eng.end_turn()
	_assert(armor.hp == 2, "Armored train does not regenerate HP at owner turn start")
	eng.clear_slot(2, 3, armor)
	eng.turn_number = 3
	eng.current_player = 1
	eng.phase = GameEngine.Phase.PLAY

	# 철거 열차(가로 노선): 세로(1,1)는 공격 불가, 같은 행 가로(2,2) 적 건물 파괴 -> 잔해(0/1) 제물 소환
	eng.clear_slot(2, 1, express)
	eng.clear_slot(3, 1, demo_train)
	eng.set_card_at(2, 1, demo_train)
	var enemy_v: CardData = db.create_card_instance("orc_double_blade", 815, 2)
	eng.set_card_at(1, 1, enemy_v)
	var enemy_b: CardData = db.create_card_instance("elf_forest_temple", 805, 2)
	eng.set_card_at(2, 2, enemy_b)
	var h_atks := eng.get_valid_attacks(801)
	_assert(not h_atks.has(Vector2i(1, 1)) and h_atks.has(Vector2i(2, 2)), "Horizontal train can only attack horizontally (same row)")
	eng.clear_slot(1, 1, enemy_v)
	eng.attack_piece(801, 2, 2)
	var deb := eng.get_building_at(2, 2)
	_assert(deb != null and deb.is_debris() and deb.owner == 1, "Demolition+3 destroys 4HP temple in one hit and summons Debris(0/1)")

	# 2) 정비기지 액티브 (필드 전체 잔해 제물 -> 필드 전체 열차 DEF+3)
	eng.execute_active(806, "maintenance_buff", Vector2i(2, 2), Vector2i(2, 1))
	_assert(eng.get_building_at(2, 2) == null and demo_train.defense == 5, "Maintenance base tributes global debris to grant +3 DEF field-wide (2 -> 5)")

	# 3) 정면충돌 마법 (행동력 소모한 열차 + 같은 노선 적, 장애물 불가 -> HP+DEF 피해 후 적 고유ATK 반동)
	demo_train.track_axis = "vertical"
	eng._sync_hero_auras() # 가로 DEF+1 해제 -> defense 4
	var enemy_u: CardData = db.create_card_instance("orc_double_blade", 807, 2) # 3/3/0
	eng.set_card_at(1, 1, enemy_u)
	var hoc: CardData = db.create_card_instance("dwarf_head_on_collision", 808, 1)
	eng.hands[1].append(hoc)
	eng.play_card(1, 808, 2, 1, 1, 1)
	_assert(eng.get_unit_at(1, 1) == null, "Head-on collision deals HP+DEF damage and destroys enemy")
	_assert(demo_train.defense == 1, "Head-on collision deals enemy innate ATK (3) recoil to ally train")

	# 4) 폭주 열차 프로모션 & 패시브(매 턴 아군 열차 속력+1) & 논스톱(경로 장애물->잔해 & 속력 감소)
	var promo_t: CardData = db.create_card_instance("dwarf_armored_train", 809, 1)
	eng.set_card_at(0, 3, promo_t)
	eng.execute_active(809, "promote")
	var hero := eng.get_unit_at(0, 3)
	_assert(hero != null and hero.name == "폭주 열차", "Rail Dwarf promotes into Runaway Train")

	# 다음 아군 턴 시작: 폭주 열차 패시브로 아군 열차 속력 +1
	eng.end_turn() # P2 턴
	eng.end_turn() # P1 턴
	eng.phase = GameEngine.Phase.PLAY
	_assert(hero.speed == 2, "Runaway Train passive increases ally train speed by +1 at start of turn")
	# 논스톱: (0,3) -> (2,3) 빈 칸 지정, 중간 (1,3) 장애물 파괴 -> 잔해 소환, 속력 -1
	var obs: CardData = db.create_card_instance("orc_double_blade", 810, 2)
	eng.set_card_at(1, 3, obs)
	eng.execute_active(hero.id, "nonstop_ram", Vector2i(2, 3))
	_assert(eng.get_unit_at(2, 3) == hero, "Nonstop moves Runaway Train to target empty cell")
	var ram_deb := eng.get_building_at(1, 3)
	_assert(ram_deb != null and ram_deb.is_debris(), "Nonstop converts path obstacle into Debris")
	_assert(hero.speed == 1, "Nonstop reduces Runaway Train speed by summoned debris count")

	# 5) 수용 통일 확인 (공존 시 항상 건물 우선 피격 + 수용 해제)
	var h_temple := CardData._make_template("숲의 사원", CardData.Category.BUILDING, "treelord_elf", 3, 4, 0, "", "statue", "", {"allows_unit_coexist": true})
	h_temple.id = 811
	h_temple.owner = 1
	var h_unit := CardData._make_template("숲의 사제", CardData.Category.UNIT, "treelord_elf", 0, 3, 0, "mage", "", "")
	h_unit.id = 812
	h_unit.owner = 1
	eng.set_card_at(3, 0, h_temple)
	eng.set_card_at(3, 0, h_unit)
	eng._grant_basic_actions(h_unit)
	_assert(eng.get_coexist_mode(3, 0) == "housing", "Coexistence is unified as housing")
	_assert(eng.get_card_at(3, 0) == h_temple, "Housing priority exposes building as primary combat target")
	var rel_specs := eng.get_active_specs(811)
	var has_release := false
	for sp in rel_specs:
		if sp["id"] == "unboard":
			has_release = true
	_assert(has_release, "Housing building exposes release (unboard) active")
	eng.execute_active(811, "unboard", Vector2i(3, 1))
	_assert(eng.get_unit_at(3, 1) == h_unit and eng.get_unit_at(3, 0) == null, "Housing release moves unit out to adjacent empty cell")
	_assert(h_unit.move_chances == 0 and eng.get_valid_moves(812).is_empty(), "Unboarded unit cannot move on the same turn")
	# 추가 행동력을 받아도 수용 해제된 턴에는 이동 불가
	h_unit.move_chances += 1
	_assert(eng.get_valid_moves(812).is_empty(), "Unboarded unit still cannot move on the same turn even with extra move_chances")

	# 6) 차량기지: 묘지에 열차가 여러 장 있을 때 원하는 열차 직접 선택 소환
	var depot_b: CardData = db.create_card_instance("dwarf_depot", 820, 1)
	var gy_t1: CardData = db.create_card_instance("dwarf_armored_train", 821, 1)
	var gy_t2: CardData = db.create_card_instance("dwarf_express_train", 822, 1)
	eng.set_card_at(2, 0, depot_b)
	eng.graveyard[1].append(gy_t1)
	eng.graveyard[1].append(gy_t2)
	var deb_for_depot := CardData.create_debris(823, 1)
	eng.set_card_at(2, 2, deb_for_depot)
	# 최신(gy_t2)이 아닌 이전 열차(gy_t1)를 직접 지정해 소환
	eng.execute_active(820, "depot_revive", Vector2i(2, 2), Vector2i(-1, -1), 821)
	_assert(eng.get_unit_at(2, 0) == gy_t1, "Depot revive summons specifically chosen graveyard train (not just latest)")
	_assert(not eng.graveyard[1].has(gy_t1) and eng.graveyard[1].has(gy_t2), "Chosen train removed from graveyard while other train remains")


func _test_armored_train_counter_damage() -> void:
	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	var eng := GameEngine.new()
	eng.start_new_game("rail_dwarf", "slaughter_orc")
	eng.current_player = 2
	eng.phase = GameEngine.Phase.PLAY

	for cell in [Vector2i(1, 1), Vector2i(2, 1)]:
		var old_b: CardData = eng.get_building_at(cell.x, cell.y)
		if old_b != null:
			eng.clear_slot(cell.x, cell.y, old_b)
		var old_u: CardData = eng.get_unit_at(cell.x, cell.y)
		if old_u != null:
			eng.clear_slot(cell.x, cell.y, old_u)

	# 장갑 열차는 같은 턴에 여러 번 피해를 받아도 매번 반격한다.
	# 공격자에게도 counter_damage를 부여해 연쇄 반격이 발생하지 않는지 함께 검증한다.
	var armor: CardData = db.create_card_instance("dwarf_armored_train", 9401, 1)
	eng.set_card_at(2, 1, armor)
	var attacker: CardData = db.create_card_instance("orc_double_blade", 9402, 2)
	attacker.atk = 1
	attacker.hp = 10
	attacker.max_hp = 10
	attacker.defense = 0
	attacker.max_defense = 0
	attacker.meta["counter_damage"] = 1
	eng.set_card_at(1, 1, attacker)
	attacker.attack_chances = 3

	var all_events: Array[GameEvent] = []
	for i in range(3):
		all_events.append_array(eng.attack_piece(attacker.id, 2, 1))
	_assert(armor.hp == 2 and armor.defense == 0, "Armored train takes three hits (DEF then HP) in one turn")
	_assert(attacker.hp == 7, "Armored train counters for 1 on every hit without chained counter damage")

	var counter_hits := 0
	for ev in all_events:
		if ev.type == GameEvent.Type.DAMAGE \
			and str(ev.payload.get("damage_source", "")) == "counter_damage" \
			and ev.payload.get("card") == attacker:
			counter_hits += 1
	_assert(counter_hits == 3, "Three counter_damage events are emitted for three hits")

	# 출처가 없는 피해(도트 데미지 등)는 반격하지 않는다.
	var armor2: CardData = db.create_card_instance("dwarf_armored_train", 9403, 1)
	eng.set_card_at(2, 2, armor2)
	eng._apply_damage(armor2, 1, 2, 2, true, null, false, "dot_test")
	_assert(armor2.hp == 3 and armor2.defense == 1, "Damage without an attacker does not trigger counter_damage")

	# 건물 공격자에게도 반격 피해가 적용된다.
	var building_attacker: CardData = db.create_card_instance("elf_forest_temple", 9404, 2)
	eng.set_card_at(1, 2, building_attacker)
	var bld_hp_before := building_attacker.hp
	var bld_def_before := building_attacker.defense
	eng._apply_damage(armor2, 1, 2, 2, false, building_attacker, false, "building_test")
	_assert(building_attacker.hp < bld_hp_before or building_attacker.defense < bld_def_before, \
		"counter_damage damages an attacking building")


func _test_treelord_elf_rework() -> void:
	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	var eng := GameEngine.new()
	eng.start_new_game("treelord_elf", "slaughter_orc")
	eng.phase = GameEngine.Phase.PLAY

	# 0) 삭제된 마법 카드 미존재 및 신규 마법 카드 존재 확인
	_assert(db.create_card_instance("elf_overgrowth", 900, 1) == null, "Deleted elf_overgrowth is removed from DB")
	_assert(db.create_card_instance("elf_tree_sacrifice", 901, 1) == null, "Deleted elf_tree_sacrifice is removed from DB")
	var thunder: CardData = db.create_card_instance("elf_thunder", 902, 1)
	var solar_wind: CardData = db.create_card_instance("elf_solar_wind", 903, 1)
	_assert(thunder != null and thunder.name == "천둥", "elf_thunder exists in DB")
	_assert(solar_wind != null and solar_wind.name == "태양풍", "elf_solar_wind exists in DB")

	# 1) 바람의 사제: 사거리(8방) 내 바람 정령 소환 (바람 사원 불필요, 당턴 이동 불가, 행동력 1 소모)
	var wp: CardData = db.create_card_instance("elf_wind_priest", 910, 1)
	eng._grant_basic_actions(wp)
	eng.set_card_at(2, 2, wp)
	var wp_targets := eng.get_active_targets(910, "priest_spirit_summon", 1)
	_assert(wp_targets.has(Vector2i(1, 1)) and wp_targets.has(Vector2i(3, 3)), "Wind Priest can summon spirit in 8-dir range without Wind Temple")
	eng.execute_active(910, "priest_spirit_summon", Vector2i(1, 1))
	var spirit := eng.get_unit_at(1, 1)
	_assert(spirit != null and spirit.name == "바람 정령", "Wind Priest summons Wind Spirit at (1,1)")
	_assert(spirit.move_chances == 0 and eng.get_valid_moves(spirit.id).is_empty(), "Summoned Wind Spirit cannot move on the same turn")
	_assert(wp.move_chances == 0 and wp.attack_chances == 0 and wp.active_used_this_turn, "Wind Priest consumes 1 full action and 1/turn")

	# 2) 숲의 사제: 8방 빈 칸에 나무(씨앗) 소환 (행동력 1 소모)
	var fp: CardData = db.create_card_instance("elf_forest_priest", 911, 1)
	eng._grant_basic_actions(fp)
	eng.set_card_at(3, 2, fp)
	eng.execute_active(911, "priest_plant_seed", Vector2i(3, 3))
	var seed_tree := eng.get_building_at(3, 3)
	_assert(seed_tree != null and seed_tree.is_tree() and int(seed_tree.meta.get("tree_stage", 0)) == 1, "Forest Priest plants seed tree in 8-dir empty cell")
	_assert(fp.move_chances == 0 and fp.attack_chances == 0, "Forest Priest consumes 1 full action")

	# 3) 태양의 사제: 태양 펄스 (4방 적 1 마법피해, 손상된 아군 1 회복, ATK 무관 고정, 행동력 1)
	var sp: CardData = db.create_card_instance("elf_sun_priest", 912, 1)
	sp.atk = 5 # ATK를 올려도 고정 피해/회복 1이어야 함
	eng._grant_basic_actions(sp)
	eng.set_card_at(2, 1, sp)
	var enemy_u: CardData = db.create_card_instance("orc_double_blade", 913, 2)
	enemy_u.defense = 2
	eng.set_card_at(1, 1, enemy_u) # 북쪽(4방) 적 유닛
	var enemy_b_w: CardData = db.create_card_instance("orc_wolf_butcher", 9140, 2)
	eng.set_card_at(2, 0, enemy_b_w) # 서쪽(4방) 적 건물
	var ally_b_s: CardData = db.create_card_instance("elf_wind_temple", 9141, 1)
	ally_b_s.hp = 2
	eng.set_card_at(3, 1, ally_b_s) # 남쪽(4방) 손상된 아군 건물
	var enemy_diag: CardData = db.create_card_instance("orc_double_blade", 914, 2)
	eng.set_card_at(1, 0, enemy_diag) # 대각선 적(4방 밖)
	wp.hp = 1 # 동쪽(2,2) 손상된 아군 유닛
	eng.execute_active(912, "priest_sun_pulse")
	_assert(enemy_u.hp == 2 and enemy_u.defense == 2, "Sun Pulse deals fixed 1 magic damage to north enemy unit (ignores DEF, ignores ATK)")
	_assert(enemy_b_w.hp == enemy_b_w.max_hp - 1, "Sun Pulse deals fixed 1 magic damage to west enemy building")
	_assert(enemy_diag.hp == 3, "Sun Pulse does NOT hit diagonal enemies")
	_assert(wp.hp == 2, "Sun Pulse heals east damaged ally unit by fixed 1")
	_assert(ally_b_s.hp == 3, "Sun Pulse heals south damaged ally building by fixed 1")

	# 3-B) 바람 정령 액티브: 자신을 제물로 현재 HP n만큼 적을 n턴 동안 이동 불가 (HP 1일 때는 발동 불가)
	var ws_eng := GameEngine.new()
	ws_eng.start_new_game("treelord_elf", "slaughter_orc")
	ws_eng.phase = GameEngine.Phase.PLAY
	var ws_ft: CardData = db.create_card_instance("elf_forest_temple", 940, 1)
	ws_eng.set_card_at(3, 0, ws_ft) # 숲의 사원이 있어도 제물 소비이므로 귀환 미연쇄 확인
	var ws := CardData.create_wind_spirit(941, 1) # 0/2/0
	ws_eng._grant_basic_actions(ws)
	ws_eng.set_card_at(2, 2, ws)
	var ws_enemy: CardData = db.create_card_instance("orc_double_blade", 942, 2)
	ws_enemy.defense = 3
	ws_eng.set_card_at(1, 1, ws_enemy) # 대각선(8방) 적
	# HP == 1일 때는 발동 불가
	ws.hp = 1
	var ws_specs_hp1 := ws_eng.get_active_specs(941)
	var has_sac_hp1 := false
	for sp_item1 in ws_specs_hp1:
		if str(sp_item1["id"]) == "spirit_sacrifice":
			has_sac_hp1 = true
	_assert(not has_sac_hp1, "Wind Spirit cannot activate spirit_sacrifice when HP == 1")
	_assert(ws_eng.get_active_targets(941, "spirit_sacrifice", 1).is_empty(), "Wind Spirit has no sacrifice targets when HP == 1")
	ws_eng.execute_active(941, "spirit_sacrifice", Vector2i(1, 1))
	_assert(ws_eng.get_unit_at(2, 2) == ws and ws_enemy.immobile_until_turn == 0, "Wind Spirit sacrifice does nothing at HP == 1")
	# HP == 2일 때 발동 -> 2턴 동안 이동 불가 (Turn 1 시전 -> Turn 2 종료 시 해제)
	ws.hp = 2
	var ws_specs := ws_eng.get_active_specs(941)
	var has_spirit_sac := false
	for sp_item in ws_specs:
		if str(sp_item["id"]) == "spirit_sacrifice":
			has_spirit_sac = true
	_assert(has_spirit_sac, "Wind Spirit exposes spirit_sacrifice active when HP >= 2 and enemy in 8-dir")
	ws_eng.execute_active(941, "spirit_sacrifice", Vector2i(1, 1))
	_assert(ws_eng.get_unit_at(2, 2) == null and ws_eng.get_building_at(2, 2) == null, "Wind Spirit sacrifices itself as tribute (no return chain)")
	_assert(ws_enemy.hp == 3 and ws_enemy.defense == 3 and int(ws_enemy.immobile_until_turn) == 2, "Wind Spirit sacrifice roots enemy for current HP (2) turns with no damage")
	ws_eng.end_turn() # Turn 1 (P1) end -> Turn 2 (P2)
	ws_eng.phase = GameEngine.Phase.PLAY
	_assert(ws_eng.get_unit_at(1, 1) != null and int(ws_eng.get_unit_at(1, 1).immobile_until_turn) == 2, "Root remains active during Turn 2 (enemy turn)")
	_assert(ws_eng.get_valid_moves(ws_enemy.id).is_empty(), "Rooted enemy cannot move on its turn")
	ws_eng.end_turn() # Turn 2 (P2) end -> Turn 3 (P1), root expires
	var ws_enemy_after: CardData = ws_eng.get_unit_at(1, 1)
	_assert(ws_enemy_after != null and int(ws_enemy_after.immobile_until_turn) == 0, "Root expires after 2 turns (end of Turn 2)")

	# 4) 바람 사원: 패시브 아군 이동기회+1(비중첩, 소환잠금 우선) + 액티브 지정 아군 기동+1 부여(이번 턴 종료 시 소멸)
	var wt_eng := GameEngine.new()
	wt_eng.start_new_game("treelord_elf", "slaughter_orc")
	wt_eng.phase = GameEngine.Phase.PLAY
	var wt: CardData = db.create_card_instance("elf_wind_temple", 915, 1)
	var wt2: CardData = db.create_card_instance("elf_wind_temple", 9150, 1)
	wt_eng.set_card_at(3, 0, wt)
	wt_eng.set_card_at(3, 3, wt2) # 바람 사원 2장 배치해도 이동기회+1 비중첩
	var mover: CardData = db.create_card_instance("elf_sun_priest", 916, 1)
	wt_eng._grant_basic_actions(mover)
	_assert(mover.move_chances == 2, "Wind Temple passive grants +1 move chance to allies (non-stacking)")
	var locked_sp: CardData = CardData.create_wind_spirit(9161, 1)
	locked_sp.summoned_turn = wt_eng.turn_number
	locked_sp.meta["summon_move_lock_turn"] = wt_eng.turn_number
	wt_eng._grant_basic_actions(locked_sp)
	_assert(locked_sp.move_chances == 0, "Summon move lock takes priority over Wind Temple passive")
	wt_eng.set_card_at(2, 1, mover)
	var wt_specs := wt_eng.get_active_specs(915)
	var has_mom_grant := false
	for sp_wt in wt_specs:
		if str(sp_wt["id"]) == "temple_momentum_grant":
			has_mom_grant = true
	_assert(has_mom_grant, "Wind Temple exposes temple_momentum_grant active")
	var atk_chances_before := mover.attack_chances
	wt_eng.execute_active(915, "temple_momentum_grant", Vector2i(2, 1))
	_assert(mover.attack_chances == atk_chances_before and mover.move_chances == 2, "Wind Temple active grants momentum buff (not move/attack chances)")
	wt_eng.move_piece(916, 3, 1) # 직교(4방) 1회 이동
	_assert(mover.temp_atk == 1, "Wind Temple active grants momentum +1 on move this turn")
	wt_eng.move_piece(916, 2, 1) # 같은 턴 2회 이동해도 부여 기동+1은 최대 1 유지
	_assert(mover.temp_atk == 1, "Wind Temple granted momentum +1 applies once per turn")
	wt_eng.end_turn() # 이번 턴 종료 시 소멸
	_assert(mover.temp_atk == 0, "Momentum buff expires at end of turn")
	wt_eng.clear_slot(2, 1, mover)
	wt_eng.set_card_at(3, 1, mover)
	wt_eng.turn_number = 3
	wt_eng.current_player = 1
	wt_eng.phase = GameEngine.Phase.PLAY

	# 5) 숲의 사원: 패시브 모든 아군 유닛 귀환 + 액티브 적 카드 귀환 부여(무비용, 중복 불가, 파괴 시 빈 칸이면 아군 씨앗 소환)
	var ft: CardData = db.create_card_instance("elf_forest_temple", 917, 1)
	wt_eng.set_card_at(3, 2, ft)
	# 아군 유닛(mover at 3,1)이 파괴되면 숲의 사원 패시브로 씨앗 나무 소환
	wt_eng._apply_damage(mover, 10, 3, 1, true, null, false)
	var ret_tree := wt_eng.get_building_at(3, 1)
	_assert(ret_tree != null and ret_tree.is_tree() and ret_tree.owner == 1, "Forest Temple passive grants return to all ally units")
	# 적 카드(ft_enemy at 1,1)에 귀환 부여 -> 중복 불가 확인 -> 파괴 시 아군 나무(씨앗) 소환
	var ft_enemy: CardData = db.create_card_instance("orc_double_blade", 919, 2)
	wt_eng.set_card_at(1, 1, ft_enemy)
	wt_eng.execute_active(917, "temple_enemy_return_grant", Vector2i(1, 1))
	_assert(int(ft_enemy.meta.get("return_for_owner", 0)) == 1, "Forest Temple marks enemy card with return_for_owner")
	var ft2: CardData = db.create_card_instance("elf_forest_temple", 918, 1)
	wt_eng.set_card_at(0, 3, ft2)
	_assert(not wt_eng.get_active_targets(918, "temple_enemy_return_grant", 1).has(Vector2i(1, 1)), "Forest Temple enemy return grant cannot be duplicated")
	wt_eng._apply_damage(ft_enemy, 10, 1, 1, true, null, false)
	var enemy_ret_tree := wt_eng.get_building_at(1, 1)
	_assert(enemy_ret_tree != null and enemy_ret_tree.is_tree() and enemy_ret_tree.owner == 1, "Marked enemy destroyed on empty cell summons ally seed tree")

	# 6) 천둥: 적 건물/유닛 지정(공존 시 유닛과 건물 모두 지정), 매 턴 마법피해 1을 3턴 동안 부여 (처치 시 효과 종료)
	var sp_eng := GameEngine.new()
	sp_eng.start_new_game("treelord_elf", "treelord_elf")
	sp_eng.phase = GameEngine.Phase.PLAY
	var th_b: CardData = db.create_card_instance("elf_wind_temple", 920, 2) # 3/4/0
	th_b.defense = 3
	var th_u: CardData = db.create_card_instance("elf_sun_priest", 9201, 2) # 1/3/0
	th_u.hp = 2 # 2틱 후 사망 확인용
	th_u.defense = 3
	sp_eng.set_card_at(1, 0, th_b)
	sp_eng.set_card_at(1, 0, th_u) # 적 건물+유닛 공존!
	sp_eng.hands[1].append(thunder)
	sp_eng.play_card(1, 902, 1, 0)
	_assert(int(th_b.meta.get("thunder_dot_turns", 0)) == 3 and int(th_u.meta.get("thunder_dot_turns", 0)) == 3, "Thunder applies 3-turn DoT to BOTH coexisting enemy building and unit")
	_assert(th_b.hp == 4 and th_u.hp == 2, "Thunder does not deal extra damage on cast")
	sp_eng.end_turn() # 턴 1 종료 -> 틱 1
	_assert(th_b.hp == 3 and th_b.defense == 3 and th_u.hp == 1 and th_u.defense == 3, "Thunder tick 1 deals 1 magic damage ignoring DEF to both")
	sp_eng.end_turn() # 턴 2 종료 -> 틱 2 (유닛 사망 -> 효과 종료)
	_assert(th_b.hp == 2 and sp_eng.get_unit_at(1, 0) == null, "Thunder tick 2 damages building and kills unit")
	_assert(not th_u.meta.has("thunder_dot_turns"), "Thunder effect clears when target is destroyed")
	sp_eng.end_turn() # 턴 3 종료 -> 틱 3 (건물 1HP 생존, 효과 만료)
	_assert(th_b.hp == 1 and not th_b.meta.has("thunder_dot_turns"), "Thunder tick 3 deals final 1 damage and expires")
	sp_eng.end_turn() # 턴 4 종료 -> 추가 피해 없음
	_assert(th_b.hp == 1, "Thunder deals no damage after 3 turns")

	# 7) 태양풍: 필드 위 모든 유닛 대상(건물 제외), 아군 +1 치유 / 적군 -1 마법피해
	sp_eng.phase = GameEngine.Phase.PLAY
	var sw_enemy: CardData = db.create_card_instance("orc_double_blade", 9202, 2)
	sw_enemy.hp = 1
	sp_eng.set_card_at(1, 2, sw_enemy)
	var sw_bldg: CardData = db.create_card_instance("elf_wind_temple", 921, 1)
	sw_bldg.hp = 2 # 건물(태양풍 미적용)
	sp_eng.set_card_at(3, 0, sw_bldg)
	var sw_ally: CardData = db.create_card_instance("elf_wind_priest", 922, 1)
	sw_ally.hp = 1 # 아군 유닛 -> 2로 치유
	sp_eng.set_card_at(2, 2, sw_ally)
	sp_eng.hands[1].append(solar_wind)
	sp_eng.play_card(1, 903, 0, 0)
	_assert(sw_ally.hp == 2, "Solar Wind heals ally unit by 1")
	_assert(sw_bldg.hp == 2, "Solar Wind does NOT heal buildings")
	_assert(sp_eng.get_unit_at(1, 2) == null, "Solar Wind deals 1 magic damage killing 1-HP enemy unit")

	# 7-B) 태양풍 발동 제한: 적 유닛이 없고 아군 유닛이 모두 최대 체력이면 발동 불가
	sw_ally.hp = sw_ally.max_hp
	var solar_wind2: CardData = db.create_card_instance("elf_solar_wind", 904, 1)
	_assert(sp_eng.get_valid_play_cells(1, solar_wind2).is_empty(), "Solar Wind cannot be cast when no enemy units and all ally units are at max HP")

	# 8) 태양 사원: 내 턴 시작 시 행/열 지정 광선 (적 1 피해, 아군 1 회복, 공존 시 건물·유닛 각각 적용)
	var st_eng := GameEngine.new()
	st_eng.start_new_game("treelord_elf", "slaughter_orc")
	st_eng.phase = GameEngine.Phase.PLAY
	var sun_t: CardData = db.create_card_instance("elf_sun_temple", 950, 1)
	var ally_u_co: CardData = db.create_card_instance("elf_sun_priest", 951, 1)
	sun_t.hp = 2
	ally_u_co.hp = 1
	st_eng.set_card_at(2, 0, sun_t)
	st_eng.set_card_at(2, 0, ally_u_co) # 공존!
	var en_b: CardData = db.create_card_instance("elf_wind_temple", 952, 2)
	var en_u: CardData = db.create_card_instance("elf_wind_priest", 953, 2)
	st_eng.set_card_at(2, 3, en_b)
	st_eng.set_card_at(2, 3, en_u) # 적 공존!
	st_eng.end_turn() # Turn 2 (P2)
	_assert(not st_eng.has_pending_turn_start_beams(), "Sun Temple does NOT trigger on opponent turn")
	st_eng.end_turn() # Turn 3 (P1)
	_assert(st_eng.has_pending_turn_start_beams(), "Sun Temple triggers pending beam at owner turn start")
	st_eng.resolve_sun_temple_beam("row", 2)
	_assert(not st_eng.has_pending_turn_start_beams(), "Pending beam cleared after resolution")
	_assert(sun_t.hp == 3 and ally_u_co.hp == 2, "Sun Temple beam heals BOTH coexisting ally building and unit by 1")
	_assert(en_b.hp == 3 and en_u.hp == 2, "Sun Temple beam damages BOTH coexisting enemy building and unit by 1")


func _test_patch_balance_and_gimmicks() -> void:
	var db := load("res://scripts/core/CardDatabase.gd") as GDScript

	# 1) 엔트로드 스탯 0/5/0 + 아군 턴 시작 씨앗(1단계) 소환 (같은 행 빈칸만, 공존칸 제외)
	var eng1 := GameEngine.new()
	eng1.start_new_game("treelord_elf", "slaughter_orc")
	eng1.phase = GameEngine.Phase.PLAY
	var entlord: CardData = db.create_card_instance("elf_entlord", 901, 1)
	_assert(entlord.atk == 0 and entlord.hp == 5 and entlord.defense == 0, "Entlord stats are 0/5/0")
	eng1.set_card_at(1, 0, entlord)
	var blocker := CardData._make_template("차단", CardData.Category.BUILDING, "treelord_elf", 0, 2, 0, "", "statue", "", {"allows_unit_coexist": true, "coexist_mode": "housing"})
	blocker.id = 902
	blocker.owner = 1
	eng1.set_card_at(1, 2, blocker)
	var blocker_u := CardData._make_template("탑승", CardData.Category.UNIT, "treelord_elf", 1, 2, 0, "warrior", "", "")
	blocker_u.id = 903
	blocker_u.owner = 1
	eng1.set_card_at(1, 2, blocker_u)
	eng1.end_turn() # P1 end -> P2 turn
	eng1.end_turn() # P2 end -> P1 turn start
	var s1 := eng1.get_building_at(1, 1)
	var s3 := eng1.get_building_at(1, 3)
	_assert(s1 != null and s1.is_tree() and int(s1.meta.get("tree_stage", 0)) == 1, "Make it green spawns stage 1 seed on empty row cell (1,1)")
	_assert(s3 != null and s3.is_tree() and int(s3.meta.get("tree_stage", 0)) == 1, "Make it green spawns stage 1 seed on empty row cell (1,3)")
	_assert(eng1.get_building_at(1, 2) == blocker and eng1.get_unit_at(1, 2) == blocker_u, "Make it green skips coexisting cell")
	_assert(eng1.get_building_at(0, 1) == null, "Make it green only spawns on Entlord row")

	# 2) 움직여라(entwine_column): 열 고목 -> 엔트(3/3/0) 변환, 공존 고목 제외
	eng1.phase = GameEngine.Phase.PLAY
	var t_free := CardData.create_plain_tree(904, 1, 3)
	var t_coex := CardData.create_plain_tree(905, 1, 3)
	var t_unit := CardData._make_template("숲의 사제", CardData.Category.UNIT, "treelord_elf", 0, 3, 0, "mage", "", "")
	t_unit.id = 906
	t_unit.owner = 1
	eng1.set_card_at(2, 3, t_free)
	eng1.set_card_at(3, 3, t_coex)
	eng1.set_card_at(3, 3, t_unit)
	eng1.execute_active(901, "entwine_column", Vector2i(2, 3))
	var spawned_ent := eng1.get_unit_at(2, 3)
	_assert(spawned_ent != null and spawned_ent.name == "엔트" and spawned_ent.atk == 3 and spawned_ent.hp == 3 and spawned_ent.defense == 0, "Entwine converts column mature tree to Ent 3/3/0")
	_assert(eng1.get_building_at(3, 3) == t_coex and eng1.get_unit_at(3, 3) == t_unit, "Entwine skips coexisting mature tree in same column")

	# 3) 마법사 배지 계산: 이동 전 1, 이동 후 0 (active_used_this_turn 무관)
	var mage: CardData = db.create_card_instance("elf_forest_priest", 907, 1)
	mage.move_chances = 1
	mage.attack_chances = 1
	var tok := BoardToken.new()
	tok.setup(mage, Vector2i(3, 0))
	tok._ready()
	tok.refresh(true, false, 1, -1, 1)
	_assert(tok._action_badge.visible and tok._action_badge.text == "1", "Mage badge shows 1 before move")
	mage.move_chances = 0
	tok.refresh(true, false, 1, -1, 1)
	_assert(tok._action_badge.visible and tok._action_badge.text == "0", "Mage badge shows 0 after move")
	tok.free()

	# 4) 고기 HP 3 생성, 매 턴 종료 -1, 0이면 파괴
	var eng2 := GameEngine.new()
	eng2.start_new_game("slaughter_orc", "treelord_elf")
	eng2.phase = GameEngine.Phase.PLAY
	var victim := CardData._make_template("피해자", CardData.Category.UNIT, "treelord_elf", 2, 5, 0, "warrior", "", "")
	var meat := CardData.create_meat(910, 1, victim)
	_assert(meat.hp == 3 and meat.max_hp == 3, "Meat always spawns with HP 3")
	eng2.set_card_at(2, 0, meat)
	eng2.end_turn()
	_assert(meat.hp == 2, "Meat loses 1 HP at end of turn 1")
	eng2.end_turn()
	_assert(meat.hp == 1, "Meat loses 1 HP at end of turn 2")
	eng2.end_turn()
	_assert(eng2.get_building_at(2, 0) == null, "Meat is destroyed when HP reaches 0")

	# 5) 해체 턴 제한 없음, 현재 HP 기준 버프, 포만감 기록 + 포만감 감소/파괴/버프 차단
	var eng3 := GameEngine.new()
	eng3.start_new_game("slaughter_orc", "treelord_elf")
	eng3.phase = GameEngine.Phase.PLAY
	var w_butcher: CardData = db.create_card_instance("orc_wolf_butcher", 920, 1)
	var p_butcher: CardData = db.create_card_instance("orc_pig_butcher", 921, 1)
	var ally1: CardData = db.create_card_instance("orc_double_blade", 922, 1)
	var ally2: CardData = db.create_card_instance("orc_wolf_hunter", 923, 1)
	var m1 := CardData.create_meat(924, 1, victim)
	m1.hp = 2
	var m2 := CardData.create_meat(925, 1, victim)
	m2.hp = 1
	eng3.set_card_at(3, 0, w_butcher)
	eng3.set_card_at(3, 1, p_butcher)
	eng3.set_card_at(2, 0, ally1)
	eng3.set_card_at(2, 1, ally2)
	eng3.set_card_at(1, 0, m1)
	eng3.set_card_at(1, 1, m2)
	eng3.execute_active(920, "dismantle", Vector2i(1, 0), Vector2i(2, 0))
	_assert(ally1.atk == 5 and ally1.satiety_atk == 2, "Wolf Butcher uses meat current HP (2) and records satiety_atk")
	# 같은 푸줏간을 같은 턴에 또 사용 가능 (턴 제한 없음)
	var m3 := CardData.create_meat(926, 1, victim)
	m3.hp = 1
	eng3.set_card_at(1, 2, m3)
	_assert(not eng3.get_active_targets(920, "dismantle", 2).has(Vector2i(2, 0)), "Satiated unit cannot be targeted by dismantle")
	eng3.execute_active(920, "dismantle", Vector2i(1, 2), Vector2i(2, 1))
	_assert(ally2.atk == 1 and ally2.satiety_atk == 1, "Same butcher can dismantle multiple times per turn")
	# 포만감 HP 우선 감소 + 포만감 상태여도 기동(+2) 임시 ATK는 정상 적용
	var ally3 := CardData._make_template("기수테스트", CardData.Category.UNIT, "slaughter_orc", 1, 2, 0, "warrior", "", "", {"momentum": 2})
	ally3.id = 927
	ally3.owner = 1
	eng3.set_card_at(2, 2, ally3)
	eng3._grant_basic_actions(ally3)
	eng3.execute_active(921, "dismantle", Vector2i(1, 1), Vector2i(2, 2))
	_assert(ally3.max_hp == 3 and ally3.hp == 3 and ally3.satiety_hp == 1, "Pig Butcher buffs max_hp/hp and records satiety_hp")
	eng3.move_piece(927, 2, 3)
	_assert(ally3.temp_atk == 2 and ally3.get_effective_atk() == 3, "Satiated unit still gains momentum temp_atk (+2)")
	ally3.satiety_atk = 1
	ally3.atk = 2
	eng3.end_turn()
	_assert(ally3.satiety_hp == 0 and ally3.satiety_atk == 1 and ally3.max_hp == 2 and ally3.hp == 2, "Satiety decrements satiety_hp before satiety_atk")
	eng3.end_turn()
	_assert(ally3.satiety_atk == 0 and ally3.atk == 1, "Satiety decrements satiety_atk after satiety_hp is 0")
	# HP 포만감으로 HP 0 도달 시 파괴
	var fragile := CardData._make_template("약골", CardData.Category.UNIT, "slaughter_orc", 1, 1, 0, "warrior", "", "")
	fragile.id = 928
	fragile.owner = 1
	fragile.satiety_hp = 1
	eng3.set_card_at(0, 3, fragile)
	eng3.end_turn()
	_assert(eng3.get_unit_at(0, 3) == null, "Unit is destroyed when satiety_hp tick reduces HP to 0")

	# 6) 쌍날 전사 전투 처치 시 공격기회 +1 (턴당 최대 1회 발동 → 최대 2번 공격)
	var eng4 := GameEngine.new()
	eng4.start_new_game("slaughter_orc", "treelord_elf")
	eng4.phase = GameEngine.Phase.PLAY
	var dbl: CardData = db.create_card_instance("orc_double_blade", 930, 1)
	eng4._grant_basic_actions(dbl)
	var weak_e := CardData._make_template("적이", CardData.Category.UNIT, "treelord_elf", 0, 2, 0, "warrior", "", "")
	weak_e.id = 931
	weak_e.owner = 2
	var weak_e2 := CardData._make_template("적이2", CardData.Category.UNIT, "treelord_elf", 0, 2, 0, "warrior", "", "")
	weak_e2.id = 932
	weak_e2.owner = 2
	eng4.set_card_at(2, 1, dbl)
	eng4.set_card_at(1, 1, weak_e)
	eng4.set_card_at(2, 2, weak_e2)
	eng4.attack_piece(930, 1, 1)
	_assert(dbl.attack_chances == 1, "Double Blade regains 1 attack_chance on first combat kill")
	eng4.attack_piece(930, 2, 2)
	_assert(dbl.attack_chances == 0, "Double Blade on-kill attack_chance triggers at most once per turn (max 2 attacks)")

	# 7) 그랩 step1/step2 제한, 당김 방향만 허용, 비공존 대상만, 최종 위치 유지
	var eng5 := GameEngine.new()
	eng5.start_new_game("slaughter_orc", "treelord_elf")
	eng5.phase = GameEngine.Phase.PLAY
	var thrower: CardData = db.create_card_instance("orc_hook_thrower", 940, 1)
	_assert(thrower.atk == 1 and thrower.hp == 2 and thrower.behavior == "archer" and bool(thrower.meta.get("hook_grab", false)), "Hook Thrower stats 1/2/0 archer with hook_grab")
	eng5._grant_basic_actions(thrower)
	eng5.set_card_at(3, 0, thrower)
	var e_open := CardData._make_template("적오픈", CardData.Category.UNIT, "treelord_elf", 1, 3, 0, "warrior", "", "")
	e_open.id = 941
	e_open.owner = 2
	eng5.set_card_at(0, 0, e_open)
	var e_coex_b := CardData._make_template("사원", CardData.Category.BUILDING, "treelord_elf", 3, 4, 0, "", "statue", "", {"allows_unit_coexist": true, "coexist_mode": "housing"})
	e_coex_b.id = 942
	e_coex_b.owner = 2
	var e_coex_u := CardData._make_template("적공존", CardData.Category.UNIT, "treelord_elf", 1, 3, 0, "warrior", "", "")
	e_coex_u.id = 943
	e_coex_u.owner = 2
	eng5.set_card_at(3, 3, e_coex_b)
	eng5.set_card_at(3, 3, e_coex_u)
	# 중간 칸 막힘(2,0)이 있어도 목적지(1,0)가 비어있으면 그랩 가능
	var mid_blk := CardData._make_template("중간", CardData.Category.UNIT, "treelord_elf", 0, 2, 0, "warrior", "", "")
	mid_blk.id = 944
	mid_blk.owner = 1
	eng5.set_card_at(2, 0, mid_blk)
	var g1 := eng5.get_active_targets(940, "hook_grab", 1)
	var g2 := eng5.get_active_targets(940, "hook_grab", 2)
	_assert(g1.has(Vector2i(0, 0)) and not g1.has(Vector2i(3, 3)), "Hook Grab targets non-coexisting enemy only")
	_assert(g2.has(Vector2i(1, 0)) and not g2.has(Vector2i(2, 0)), "Hook Grab step2 only allows empty cells between grabber and target")
	eng5.execute_active(940, "hook_grab", Vector2i(0, 0), Vector2i(1, 0))
	_assert(eng5.get_unit_at(1, 0) == e_open and eng5.get_unit_at(0, 0) == null and thrower.attack_chances == 1 and thrower.active_used_this_turn, "Hook Grab moves target to destination without consuming attack_chance")
	thrower.active_used_this_turn = false
	thrower.attack_chances = 0
	eng5.set_card_at(0, 0, e_open)
	eng5.clear_slot(1, 0, e_open)
	var g_specs_no_atk := eng5.get_active_specs(940)
	var has_grab_no_atk := false
	for sp in g_specs_no_atk:
		if str(sp.get("id", "")) == "hook_grab":
			has_grab_no_atk = true
			break
	_assert(has_grab_no_atk, "Hook Grab remains available even with 0 attack_chances")

	# 8) 직접해체: 오라 범위, 사거리, 1턴 1회, 무소모, ATK+HP 동시 획득
	var eng6 := GameEngine.new()
	eng6.start_new_game("slaughter_orc", "treelord_elf")
	eng6.phase = GameEngine.Phase.PLAY
	var hb: CardData = db.create_card_instance("orc_hook_butcher", 950, 1)
	var archer_u: CardData = db.create_card_instance("orc_hook_thrower", 951, 1)
	var m_diag := CardData.create_meat(952, 1, victim)
	m_diag.hp = 2
	eng6._grant_basic_actions(hb)
	eng6._grant_basic_actions(archer_u)
	eng6.set_card_at(3, 0, hb)
	eng6.set_card_at(2, 1, archer_u)
	eng6.set_card_at(1, 2, m_diag)
	var dd_targets := eng6.get_active_targets(951, "direct_dismantle", 1)
	_assert(dd_targets.has(Vector2i(1, 2)), "Direct Dismantle respects archer 8-dir attack range")
	eng6.execute_active(951, "direct_dismantle", Vector2i(1, 2))
	_assert(archer_u.atk == 3 and archer_u.max_hp == 4 and archer_u.hp == 4 and archer_u.satiety_atk == 2 and archer_u.satiety_hp == 2, "Direct Dismantle grants both ATK and HP +meat.hp and records satiety")
	_assert(archer_u.move_chances == 1 and archer_u.attack_chances == 1 and not archer_u.active_used_this_turn, "Direct Dismantle consumes no move/attack/active")
	_assert(archer_u.direct_dismantle_used_this_turn, "Direct Dismantle is once per turn per unit")


func _test_forced_reckoning_rule() -> void:
	# 1. 15턴 미만에서는 행동 없이 종료해도 강제계가 미발동
	var eng := GameEngine.new()
	eng.start_new_game("slaughter_orc", "treelord_elf", 1)
	eng.turn_number = 14
	eng.phase = GameEngine.Phase.PLAY
	_assert(not eng.can_request_forced_reckoning(), "Turn 14 cannot request forced reckoning")
	eng.end_turn()
	_assert(not eng.forced_reckoning_final_turn and not eng.is_game_over, "Turn 14 end_turn does not set forced reckoning")

	# 2. 15턴 이상에서 행동을 수행하면 강제계가 불가
	eng.turn_number = 15
	eng.draw_card(2, CardData.Category.UNIT)
	_assert(eng.phase == GameEngine.Phase.PLAY, "P2 draw transitions to PLAY")
	_assert(eng.can_request_forced_reckoning(), "Turn 15 before action can request forced reckoning")
	var u_card: CardData = null
	for c in eng.hands[2]:
		if c.category == CardData.Category.UNIT:
			u_card = c
			break
	eng.play_card(2, u_card.id, 0, 0)
	_assert(eng.action_taken_this_turn, "Playing a card marks action_taken_this_turn")
	_assert(not eng.can_request_forced_reckoning(), "After action, cannot request forced reckoning")
	eng.end_turn()
	_assert(not eng.forced_reckoning_final_turn, "End turn after action does not trigger forced reckoning")

	# 3. 15턴 이후(16턴) 드로우 후 무행동 종료 시 강제계가 신청 -> 상대 최종 턴 설정 (고기 신선도 자동 틱은 행동 아님)
	eng.turn_number = 16
	eng.draw_card(1, CardData.Category.UNIT)
	var victim := CardData._make_template("희생자", CardData.Category.UNIT, "slaughter_orc", 2, 2, 0, "warrior", "", "")
	victim.id = 9901
	victim.owner = 2
	var meat := CardData.create_meat(9902, 1, victim)
	eng.set_card_at(2, 2, meat)
	_assert(eng.get_capture_scores()[1] == 1, "Ephemeral meat token occupies a capture cell")
	_assert(eng.get_reckoning_scores()[1] == 0, "Ephemeral meat token is excluded from reckoning scores")
	_assert(eng.can_request_forced_reckoning(), "Turn 16 after draw with no action can request forced reckoning")

	var req_events := eng.end_turn()
	_assert(eng.forced_reckoning_final_turn and not eng.is_game_over, "Request sets forced_reckoning_final_turn for opponent")
	_assert(eng.current_player == 2 and eng.turn_number == 17, "Turn advances to receiver (P2) on turn 17")
	var saw_turn_start_flag := false
	for ev in req_events:
		if ev.type == GameEvent.Type.TURN_START and bool(ev.payload.get("forced_reckoning_final_turn", false)):
			saw_turn_start_flag = true
	_assert(saw_turn_start_flag, "TURN_START carries forced_reckoning_final_turn flag")

	# 4. 수신자(P2)가 드로우 후 행동 없이 종료해도 연쇄 신청 없이 즉시 계가 판정 종료
	eng.draw_card(2, CardData.Category.UNIT)
	_assert(not eng.can_request_forced_reckoning(), "Receiver on final turn cannot chain-request forced reckoning")
	# 현재 보드: P2 유닛 1개(0,0), P1 고기 1개(2,2, HP 2로 감소했으나 점령칸 제외) -> P2 1 vs P1 0
	var end_events := eng.end_turn()
	_assert(eng.is_game_over and eng.winner == 2, "Receiver end_turn ends game with P2 forced reckoning win (1 vs 0, meat excluded)")
	var go_ev: GameEvent = null
	for ev in end_events:
		if ev.type == GameEvent.Type.GAME_OVER:
			go_ev = ev
	_assert(go_ev != null and go_ev.payload.get("reason", "") == "forced_reckoning", "GAME_OVER reason is forced_reckoning")

	# 5. 동점 시 계가 무승부 + 덱 소진으로 드로우 생략된 턴에서도 신청 가능
	var draw_eng := GameEngine.new()
	draw_eng.start_new_game("slaughter_orc", "treelord_elf", 1)
	for p in [1, 2]:
		for cat in [CardData.Category.UNIT, CardData.Category.BUILDING, CardData.Category.MAGIC]:
			draw_eng.decks[p][cat].clear()
	draw_eng.turn_number = 15
	draw_eng.phase = GameEngine.Phase.PLAY
	var u1 := CardData._make_template("전사1", CardData.Category.UNIT, "slaughter_orc", 2, 2, 0, "warrior", "", "")
	u1.id = 9911
	u1.owner = 1
	var u2 := CardData._make_template("전사2", CardData.Category.UNIT, "treelord_elf", 2, 2, 0, "warrior", "", "")
	u2.id = 9912
	u2.owner = 2
	draw_eng.set_card_at(3, 0, u1)
	draw_eng.set_card_at(0, 0, u2)
	_assert(draw_eng.can_request_forced_reckoning(), "Deck-exhausted turn >= 15 in PLAY phase can request forced reckoning")
	draw_eng.end_turn()
	_assert(draw_eng.forced_reckoning_final_turn and not draw_eng.is_game_over, "Advances to P2 final turn")
	draw_eng.end_turn()
	_assert(draw_eng.is_game_over and draw_eng.winner == -1, "Equal capture counts on final turn result in draw (winner == -1)")
