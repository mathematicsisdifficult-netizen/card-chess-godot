extends SceneTree

var _passed := 0
var _failed := 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("[FAIL] %s" % msg)


func _initialize() -> void:
	_test_keywords_json_loaded()
	_test_runaway_defense()
	_test_bbcode_highlighting_and_longest_match()
	_test_all_cards_have_effect_and_rules_text()
	_test_card_view_highlights_body_not_title()
	_test_preview_panel_static_and_dynamic_keywords()
	_test_preview_panel_hides_when_no_keywords()
	_test_preview_panel_layout_and_longest_cards_overflow()
	_test_standardized_badge_layout()

	print("Keywords & UI Test Summary: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_runaway_defense() -> void:
	var hero := CardDatabase.create_card_instance("dwarf_runaway_train", 808, 1)
	var panel := CardPreviewPanel.new()
	panel._ready()
	panel.show_card(hero, true, null, "", ["방어기회"])
	_assert(hero.defense == 1 and hero.rules_text.contains("방어력 +1"), "Runaway train starts with DEF 1")
	_assert(panel._passive_label.get_parsed_text().contains("방어력 +1"), "Preview shows DEF +1")
	_assert(panel._keyword_label.text.contains("[b]방어력[/b]") and not (panel._keyword_label.text + panel._status_label.text).contains("방어기회"), "Runaway train uses DEF even with a maintenance aura")
	panel.free()
	var engine := GameEngine.new()
	engine.set_card_at(1, 1, hero)
	engine._apply_damage(hero, 3, 1, 1, false)
	_assert(hero.hp == 3 and hero.defense == 0, "DEF 1 absorbs one point of a three-point hit")


func _test_keywords_json_loaded() -> void:
	CardDatabase.reload()
	var kws := CardDatabase.get_keywords()
	var expected := ["도살", "해체", "그랩", "선로전환", "철거", "수용", "귀환", "기동", "방어기회", "논스톱", "포만감"]
	for kw in expected:
		_assert(kws.has(kw), "keywords.json must contain '%s'" % kw)
		var desc := CardDatabase.get_keyword_description(kw)
		_assert(not desc.is_empty(), "Keyword '%s' must have description" % kw)
		_assert(desc.length() <= 20, "Keyword '%s' description must be <= 20 chars (got %d: %s)" % [kw, desc.length(), desc])


func _test_bbcode_highlighting_and_longest_match() -> void:
	var highlighted := CardDatabase.highlight_keywords_bbcode("패시브: 도살 · 아군 직접 해체\n액티브(무료): 그랩")
	_assert(highlighted.find("[b][u]도살[/u][/b]") >= 0, "Should highlight 도살")
	_assert(highlighted.find("[b][u]해체[/u][/b]") >= 0, "Should highlight 해체")
	_assert(highlighted.find("[b][u]그랩[/u][/b]") >= 0, "Should highlight 그랩")

	# 길이 내림차순 매칭 검증: 더 긴 키워드(방어기회, 선로전환)가 깨지지 않고 통째로 강조됨
	var long_hl := CardDatabase.highlight_keywords_bbcode("가로 열차 방어기회+1 · 선로전환")
	_assert(long_hl.find("[b][u]방어기회[/u][/b]") >= 0, "Should highlight 방어기회 intact")
	_assert(long_hl.find("[b][u]선로전환[/u][/b]") >= 0, "Should highlight 선로전환 intact")


func _test_all_cards_have_effect_and_rules_text() -> void:
	for rid in ["rail_dwarf", "slaughter_orc", "treelord_elf"]:
		var cards := CardDatabase.get_cards_by_race(rid, false)
		_assert(not cards.is_empty(), "Race %s should have cards" % rid)
		for c in cards:
			_assert(not c.effect_text.is_empty(), "%s effect_text must not be empty" % c.card_id)
			_assert(not c.rules_text.is_empty(), "%s rules_text must not be empty" % c.card_id)


func _test_card_view_highlights_body_not_title() -> void:
	var tmpl := CardDatabase.get_card_template("dwarf_demolition_train")
	_assert(tmpl != null, "dwarf_demolition_train template should exist")
	var cv := CardView.new()
	cv._build_nodes()
	cv.setup(tmpl, false, true)
	cv._rebuild_visuals()
	_assert(cv._name_label.text == "철거 열차", "Card title must NOT have BBCode tags: %s" % cv._name_label.text)
	_assert(cv._desc_label is RichTextLabel, "CardView _desc_label must be RichTextLabel")
	_assert(cv._desc_label.bbcode_enabled, "CardView _desc_label must have bbcode_enabled = true")
	_assert(cv._desc_label.text.find("[b][u]철거[/u][/b]") >= 0, "CardView body should highlight 철거")
	_assert(cv._desc_label.text.find("[b][u]선로전환[/u][/b]") >= 0, "CardView body should highlight 선로전환")
	cv.free()


func _test_preview_panel_static_and_dynamic_keywords() -> void:
	var panel := CardPreviewPanel.new()
	panel._ready()

	# 1) 정적 본문 키워드 + 액티브 우선/패시브 하단 순서 검증 (갈고리 도살자)
	var hero := CardDatabase.create_card_instance("orc_hook_butcher", 10, 1)
	panel.show_card(hero, false)
	_assert(panel._active_panel.visible, "Active panel should be visible for hero")
	_assert(panel._passive_panel.visible, "Passive panel should be visible for hero")
	_assert(panel._active_panel.get_index() < panel._passive_panel.get_index(), "[액티브] must be ordered above [패시브]")
	_assert(panel._active_label.get_parsed_text() == "그랩 · 무료 · 아군 턴 1회", "Show skill, cost and timing once")
	_assert(panel._passive_label.get_parsed_text() == "도살 · 아군 유닛에 직접해체 부여", "Show both passives and aura target")
	_assert(not panel._status_panel.visible, "Status panel must be hidden for hand preview (is_on_board = false)")
	_assert(panel._active_panel.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Active panel must be read-only (no click handling)")
	_assert(panel._keyword_panel.visible, "Keyword panel should be visible for hero")
	_assert(panel._keyword_label.text.find("• [b]도살[/b]: ") >= 0, "Keyword box should contain • [b]도살[/b]: ...")
	_assert(panel._keyword_label.text.count("• [b]직접해체[/b]: ") == 1 and not panel._keyword_label.text.contains("• [b]해체[/b]"), "Direct dismantling must have its own explanation")
	_assert(panel._keyword_label.text.find("• [b]그랩[/b]: ") >= 0, "Keyword box should contain • [b]그랩[/b]: ...")

	# 2) 동적 부여 키워드 및 현재 적용 상태 검증: 원래 키워드가 없는 카드에 런타임으로 귀환, 방어기회, 포만감 부여
	var plain := CardData._make_template("테스트 병사", CardData.Category.UNIT, "treelord_elf", 1, 2, 0, "warrior", "", "특수 효과 없음", {}, "", "패시브: 없음")
	plain.meta["return_for_owner"] = 1
	plain.maintenance_def_bonus = 1
	plain.defense = 1
	plain.satiety_atk = 2
	plain.move_chances = 1
	plain.attack_chances = 1
	panel.show_card(plain, true)
	_assert(panel._stats_panel.visible, "Stats panel must be visible on board")
	_assert(panel._header_box.get_child_count() >= 2 and panel._stats_panel.get_parent() == panel._header_box, "Stats panel lives in header without an action-opportunity bar")
	panel.show_card(plain, true, null, "", [], 0, false, false)
	_assert(panel._stats_panel.visible, "Stats panel stays visible regardless of move/attack availability (no action bar)")
	panel.show_card(plain, true)
	_assert(panel._status_panel.visible, "Status panel should be visible on board with runtime statuses")
	_assert(panel._keyword_panel.visible, "Keyword panel should be visible for runtime-granted keywords")
	_assert(panel._keyword_label.text.find("• [b]귀환[/b]: ") >= 0, "Runtime return_for_owner should show • [b]귀환[/b]: ...")
	_assert(panel._keyword_label.text.find("• [b]방어기회[/b]: ") >= 0, "Runtime defense/maintenance_def_bonus should show • [b]방어기회[/b]: ...")
	_assert(panel._keyword_label.text.find("• [b]포만감[/b]: ") >= 0, "Runtime satiety_atk should show • [b]포만감[/b]: ...")

	# 3) 오라 파라미터(runtime_keywords) 전달 검증
	var aura_target := CardData._make_template("오라 대상", CardData.Category.UNIT, "treelord_elf", 1, 2, 0, "warrior", "", "특수 효과 없음", {}, "", "패시브: 없음")
	panel.show_card(aura_target, true, null, "", ["귀환"])
	_assert(panel._keyword_panel.visible, "Keyword panel should be visible for aura runtime_keywords")
	_assert(panel._keyword_label.text.find("• [b]귀환[/b]: ") >= 0, "Aura runtime_keywords should show • [b]귀환[/b]: ...")

	panel.free()


func _test_preview_panel_hides_when_no_keywords() -> void:
	var panel := CardPreviewPanel.new()
	panel._ready()

	# 키워드가 하나도 없는 카드 (예: 내장 손질)
	var gutting := CardDatabase.create_card_instance("orc_gutting", 20, 1)
	panel.show_card(gutting, false)
	_assert(not panel._keyword_panel.visible, "Keyword panel must be hidden when 0 keywords extracted")
	_assert(panel._active_panel.visible, "Active panel should still be visible for orc_gutting")

	panel.free()


func _collect_controls_recursive(node: Node, out: Array[Node]) -> void:
	out.append(node)
	for child in node.get_children():
		_collect_controls_recursive(child, out)


func _test_preview_panel_layout_and_longest_cards_overflow() -> void:
	var panel := CardPreviewPanel.new()
	panel.custom_minimum_size = Vector2(238, 432)
	panel.size = Vector2(238, 432)
	panel._ready()

	_assert(panel.clip_contents, "CardPreviewPanel must have clip_contents = true")
	_assert(panel._scroll_container.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "ScrollContainer horizontal scroll must be disabled")
	_assert(panel._scroll_container.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO, "ScrollContainer vertical scroll must be auto")

	var all_nodes: Array[Node] = []
	_collect_controls_recursive(panel, all_nodes)
	for n in all_nodes:
		if n is Label:
			_assert((n as Label).autowrap_mode == TextServer.AUTOWRAP_WORD_SMART, "Label must use AUTOWRAP_WORD_SMART")
		elif n is RichTextLabel:
			var rtl := n as RichTextLabel
			_assert(rtl.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART, "RichTextLabel must use AUTOWRAP_WORD_SMART")
			_assert(rtl.fit_content, "RichTextLabel must have fit_content = true")

	var partner := CardDatabase.create_card_instance("elf_forest_priest", 30, 1)
	partner.hp = 2

	for cid in ["elf_entlord", "elf_forest_temple", "orc_hook_butcher"]:
		var card := CardDatabase.create_card_instance(cid, 31, 1)
		_assert(card != null, "%s should exist" % cid)
		card.move_chances = 2
		card.attack_chances = 1
		card.temp_atk = 2
		card.hero_aura_hp_bonus = 1
		card.satiety_atk = 1
		card.satiety_hp = 1
		card.hp = maxi(1, card.hp - 1)
		card.meta["thunder_dot_turns"] = 3
		card.meta["thunder_dot_damage"] = 1
		card.immobile_until_turn = 5

		var active_states: Array[Dictionary] = [{"card_id": card.card_id, "id": "test_act", "label": "테스트", "steps": 1, "enabled": true, "is_primary": true}]
		panel.show_card(card, true, partner, "housing", ["귀환", "방어기회", "기동"], 3, true, true, active_states)
		panel.size = Vector2(238, 432)

		_assert(panel._stats_panel.visible, "%s stats panel visible (no action bar)" % cid)
		_assert(panel._active_label.text.find("클릭하여 발동") < 0, "%s active label must not contain redundant click prompt" % cid)
		_assert(panel._stats_label.text.find("(+") >= 0 or panel._stats_label.text.find("(-") >= 0, "%s stats delta colorized" % cid)
		_assert(panel._partner_panel.visible and panel._partner_label.text.find("※ 수용 중: %s (HP %d)" % [partner.name, partner.hp]) >= 0, "%s partner summary formatted" % cid)
		_assert(panel._active_panel.visible and panel._passive_panel.visible, "%s has both active and passive panels" % cid)
		_assert(panel._active_panel.get_index() < panel._passive_panel.get_index(), "%s active above passive" % cid)
		_assert(panel._status_panel.visible and panel._status_label.text.find("남은 3턴") >= 0, "%s status shows remaining turns" % cid)
		_assert(panel._keyword_panel.visible and panel._keyword_label.text.find("• [b]") >= 0, "%s keyword box populated" % cid)
		_assert(panel.size.x <= 238.5 and panel.size.y <= 432.5, "%s panel must not expand past container bounds (got %s)" % [cid, str(panel.size)])
		_assert(panel._scroll_vbox.size.x <= panel._scroll_container.size.x + 2.0, "%s scroll_vbox width (%f) must not overflow ScrollContainer width (%f)" % [cid, panel._scroll_vbox.size.x, panel._scroll_container.size.x])

	panel.free()


func _test_standardized_badge_layout() -> void:
	# 1) 기본 배치 상태: 고유 패시브(hero, demolition, momentum)만 있는 카드는 하단 상태 배지가 뜨지 않아 일러스트가 깨끗함
	var base_card := CardData._make_template(
		"기본 열차", CardData.Category.UNIT, "rail_dwarf",
		3, 5, 2, "train", "",
		"영웅 · 철거 · 기동",
		{"hero": true, "speed": 2, "demolition": 2, "momentum": 1},
		"", "테스트"
	)

	var base_tok := BoardToken.new()
	base_tok._build_nodes()
	base_tok.setup(base_card, Vector2i(0, 0))
	base_tok.refresh(true, false, 1, 2, 1)
	_assert(not base_tok._status_row.visible and base_tok._status_row.get_child_count() == 0, "BoardToken hides innate passives (hero/demolition/momentum) so illustration stays clean")
	base_tok.free()

	var base_cv := CardView.new()
	base_cv._build_nodes()
	base_cv.setup(base_card, false, true)
	base_cv._rebuild_visuals()
	_assert(not base_cv._bottom_status_row.visible and base_cv._bottom_status_row.get_child_count() == 0, "CardView hides innate passives (hero/demolition/momentum/track) so illustration stays clean")
	base_cv.free()

	# 2) 동적 부여 상태(포만감, 귀환, 천둥 도트 피해, 이동불가)가 동시에 걸렸을 때 분산 배치 및 비겹침 검증
	var dyn_card := CardData._make_template(
		"동적 상태 테스트", CardData.Category.UNIT, "rail_dwarf",
		3, 5, 2, "train", "",
		"테스트",
		{"speed": 2, "enemy_return": true, "thunder_dot_turns": 2},
		"", "테스트"
	)
	dyn_card.satiety_atk = 1
	dyn_card.immobile_until_turn = 3

	var tok := BoardToken.new()
	tok._build_nodes()
	tok.setup(dyn_card, Vector2i(1, 1))
	tok.refresh(true, false, 1, 2, 1)

	# 좌상단: 3종(속력, 행동력, 포만감)만 배치
	_assert(tok._top_left_row.get_child_count() == 3, "BoardToken _top_left_row has only 3 core badges")
	_assert(tok._spd_lbl.get_parent() == tok._top_left_row and tok._spd_lbl.visible, "BoardToken speed badge in top-left")
	_assert(tok._action_badge.get_parent() == tok._top_left_row and not tok._action_badge.visible, "BoardToken mage badge in top-left (hidden for train)")
	_assert(tok._satiety_lbl.get_parent() == tok._top_left_row and tok._satiety_lbl.visible, "BoardToken satiety badge in top-left")

	# 우상단: 방어(DEF) + 귀환 (HBoxContainer 나란히 정렬)
	_assert(tok._def_lbl.get_parent() == tok._top_right_row and tok._def_lbl.visible, "BoardToken DEF badge in top-right")
	_assert(tok._return_emblem.get_parent() == tok._top_right_row and tok._return_emblem.visible, "BoardToken return badge in top-right")

	# 하단 테두리: 동적 상태이상(천둥, 이동불가)만 HBoxContainer로 나란히 배치 (ATK/HP 사이)
	_assert(tok._status_row is HBoxContainer, "BoardToken _status_row is HBoxContainer")
	_assert(tok._status_row.position.x >= tok._atk_lbl.position.x + tok._atk_lbl.size.x, "BoardToken _status_row does not overlap ATK")
	_assert(tok._status_row.position.x + tok._status_row.custom_minimum_size.x <= tok._hp_lbl.position.x, "BoardToken _status_row does not overlap HP")
	_assert(tok._status_row.visible and tok._status_row.get_child_count() == 2, "BoardToken bottom status row has 2 dynamic badges (thunder, immobile)")
	tok.free()

	# 3) CardView 동적 상태 배지 검증 (손패 / 미리보기 공용)
	var cv := CardView.new()
	cv._build_nodes()
	cv.setup(dyn_card, false, true)
	cv._rebuild_visuals()

	_assert(cv._top_left_row.get_child_count() == 3, "CardView _top_left_row has only 3 core badges")
	_assert(cv._spd_badge.get_parent() == cv._top_left_row and cv._spd_badge.visible, "CardView speed badge in top-left")
	_assert(cv._satiety_badge.get_parent() == cv._top_left_row and cv._satiety_badge.visible, "CardView satiety badge in top-left")

	_assert(cv._def_badge.get_parent() == cv._top_right_row and cv._def_badge.visible, "CardView DEF badge in top-right")
	_assert(cv._return_badge.get_parent() == cv._top_right_row and cv._return_badge.visible, "CardView return badge in top-right")
	_assert(cv._race_tag.position.y >= 28.0, "CardView _race_tag shifts below top-right badges when visible")

	_assert(cv._bottom_status_row is HBoxContainer, "CardView _bottom_status_row is HBoxContainer")
	_assert(cv._bottom_status_row.position.x >= cv._atk_badge.position.x + cv._atk_badge.size.x, "CardView bottom status row does not overlap ATK badge")
	_assert(cv._bottom_status_row.position.x + cv._bottom_status_row.custom_minimum_size.x <= cv._hp_badge.position.x, "CardView bottom status row does not overlap HP badge")
	_assert(cv._bottom_status_row.visible and cv._bottom_status_row.get_child_count() == 2, "CardView bottom status row has 2 dynamic badges (thunder, immobile)")
	cv.free()
