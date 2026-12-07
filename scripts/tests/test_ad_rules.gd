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
	_test_treelord_elf_mechanics()
	_test_rail_dwarf_mechanics()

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
	var wolf := CardData._make_template("wolf rider", CardData.Category.UNIT, "slaughter_orc", 0, 2, 0, "warrior", "", "", {"momentum": 2})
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

	var db := CardData._make_template("double blade", CardData.Category.UNIT, "slaughter_orc", 3, 3, 0, "warrior", "", "", {"slaughter": true})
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
	_assert(db.atk == 7, "Wolf Butcher grants meat innate ATK permanently (3 + 4 = 7)")

	var trap := CardData._make_template("덫", CardData.Category.BUILDING, "slaughter_orc", 0, 1, 0, "", "statue", "", {"trap_retaliation_kill": true})
	trap.id = 604
	trap.owner = 2
	eng.set_card_at(2, 2, trap)
	db.attack_chances = 1
	eng.slaughter_used_this_turn[1] = false
	eng.attack_piece(601, 2, 2)
	_assert(eng.get_card_at(2, 2) == null and eng.get_card_at(2, 1) == null, "Trap kills attacker on combat kill without spawning meat")

	var promo_unit := CardData._make_template("double blade", CardData.Category.UNIT, "slaughter_orc", 3, 3, 0, "warrior", "", "", {"slaughter": true})
	promo_unit.id = 605
	promo_unit.owner = 1
	eng.set_card_at(0, 0, promo_unit)
	var pspecs := eng.get_active_specs(605)
	_assert(pspecs.size() == 1 and pspecs[0]["id"] == "promote", "Unit on enemy row 1 can promote")
	eng.execute_active(605, "promote")
	var hero := eng.get_unit_at(0, 0)
	_assert(hero != null and hero.is_hero() and hero.name == "갈고리 도살자", "Promoted into Hook Butcher")
	_assert(hero.move_chances == 0 and hero.attack_chances == 0, "Hero cannot act on summon turn")
	_assert(butcher.max_hp == 5, "Hero aura grants ally max_hp +2 (3 -> 5)")

	eng.turn_number = 3
	eng.current_player = 1
	eng._grant_basic_actions(hero)
	var target_e := CardData._make_template("약한적", CardData.Category.UNIT, "treelord_elf", 1, 2, 1, "warrior", "", "")
	target_e.id = 606
	target_e.owner = 2
	eng.set_card_at(0, 3, target_e)
	var htargets := eng.get_active_targets(hero.id, "hook_execute", 1)
	_assert(htargets.has(Vector2i(0, 3)), "Hook Execute targets clear-line enemy with hp+def <= atk")
	eng.execute_active(hero.id, "hook_execute", Vector2i(0, 3))
	_assert(eng.get_card_at(0, 3) == null, "Hook Execute destroys target")


func _test_treelord_elf_mechanics() -> void:
	var eng := GameEngine.new()
	eng.start_new_game("treelord_elf", "slaughter_orc")
	eng.phase = GameEngine.Phase.PLAY

	# 1) 녹지화: 적이 없는 행(2행) 전체에 씨앗 나무 4장 소환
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
	_assert(tree_count == 4, "Greening summons 4 seed trees across empty row")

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

	# 턴 종료 시 고목(2,0) ATK+1 / 최대HP+1 (0/3 -> 1/4)
	eng.end_turn()
	var mature := eng.get_building_at(2, 0)
	_assert(mature.atk == 1 and mature.max_hp == 4 and mature.hp == 4, "Entlord Forest Lord buffs mature tree at turn end")

	# 다음 P1 턴에 엔트 소환 발동 -> 고목이 엔트(전사, 귀환)로 변환
	eng.end_turn()
	eng.phase = GameEngine.Phase.PLAY
	eng.execute_active(entlord.id, "ent_summon")
	var ent := eng.get_unit_at(2, 0)
	_assert(ent != null and ent.name == "엔트" and bool(ent.meta.get("return", false)), "Ent Summon converts mature tree into Ent with Return")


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

	# 급행 열차는 급유기지 속력/가속 미적용 확인 (세로 ATK+1은 적용)
	var express: CardData = db.create_card_instance("dwarf_express_train", 803, 1)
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
	eng.execute_active(801, "switch_track")
	_assert(demo_train.track_axis == "horizontal", "Switch track changes vertical to horizontal")
	_assert(demo_train.move_chances == 0, "Switch track clears remaining move chances (penalty)")
	_assert(eng.get_effective_speed(demo_train, 3, 1) == 1, "Fuel base speed bonus disappears on horizontal track")
	_assert(demo_train.atk == 1, "Fuel base ATK+1 disappears on horizontal track")
	_assert(demo_train.defense == 4, "Maintenance base grants +1 DEF immediately on horizontal track (3 -> 4)")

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
	_assert(eng.get_building_at(2, 2) == null and demo_train.defense == 7, "Maintenance base tributes global debris to grant +3 DEF field-wide (4 -> 7)")

	# 3) 정면충돌 마법 (행동력 소모한 열차 + 같은 노선 적, 장애물 불가 -> HP+DEF 피해 후 적 고유ATK 반동)
	demo_train.track_axis = "vertical"
	eng._sync_hero_auras() # 가로 DEF+1 해제 -> defense 6
	var enemy_u: CardData = db.create_card_instance("orc_double_blade", 807, 2) # 3/3/0
	eng.set_card_at(1, 1, enemy_u)
	var hoc: CardData = db.create_card_instance("dwarf_head_on_collision", 808, 1)
	eng.hands[1].append(hoc)
	eng.play_card(1, 808, 2, 1, 1, 1)
	_assert(eng.get_unit_at(1, 1) == null, "Head-on collision deals HP+DEF damage and destroys enemy")
	_assert(demo_train.defense == 3, "Head-on collision deals enemy innate ATK (3) recoil to ally train")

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
