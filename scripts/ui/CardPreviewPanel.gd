class_name CardPreviewPanel
extends PanelContainer

const EffectText := preload("res://scripts/ui/CardEffectText.gd")

## 좌측 상단 고정 카드 상세창 (읽기 전용).
## 1단(고정): 납작한 배너 일러스트 + 카드명/종족 + 실시간 스탯 바(변동 수치 색상) + 수용 파트너 요약
## 2~4단(스크롤 격리): [액티브] -> [패시브] -> 현재 적용 상태 -> 키워드 설명 박스
## 액티브/뒤집기 실행 버튼은 BattleScene의 전용 _active_box에서만 제공하며,
## 이 패널의 [액티브] 영역은 클릭할 수 없는 설명 전용 패널이다.
## (발동 가능 액티브는 밝은 금색 강조, 발동 불가 액티브는 어두운 회색 alpha 0.45로 구분)

signal close_requested()

const DEFAULT_BG := Color(0.13, 0.10, 0.09, 0.94)
const DEFAULT_BORDER := Color(0.72, 0.56, 0.30, 0.90)
const DEFAULT_RIBBON := Color(0.28, 0.21, 0.16, 0.96)
const DEFAULT_ART_BG := Color(0.18, 0.14, 0.11, 1.0)

var _root_vbox: VBoxContainer
var _top_fixed_box: VBoxContainer
var _empty_hint: Label

var _header_box: VBoxContainer
var _banner_panel: PanelContainer
var _art_banner: TextureRect
var _art_fallback_label: Label
var _title_ribbon: PanelContainer
var _name_label: Label
var _race_type_label: Label

var _stats_panel: PanelContainer
var _stats_label: RichTextLabel

var _partner_panel: PanelContainer
var _partner_label: Label

var _scroll_container: ScrollContainer
var _scroll_vbox: VBoxContainer

var _active_panel: PanelContainer
var _active_vbox: VBoxContainer
var _active_label: RichTextLabel
var _passive_panel: PanelContainer
var _passive_label: RichTextLabel
var _status_panel: PanelContainer
var _status_label: RichTextLabel
var _keyword_panel: PanelContainer
var _keyword_label: RichTextLabel

# 기존 테스트 호환용 별칭 (rules/active/passive 접근)
var _rules_panel: PanelContainer
var _rules_label: RichTextLabel

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	_apply_panel_style(DEFAULT_BG, DEFAULT_BORDER)

	_root_vbox = VBoxContainer.new()
	_root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root_vbox.add_theme_constant_override("separation", 10)
	_root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root_vbox)

	# 1단: 상단 고정 영역 (스크롤되지 않음)
	_top_fixed_box = VBoxContainer.new()
	_top_fixed_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_fixed_box.add_theme_constant_override("separation", 10)
	_top_fixed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_vbox.add_child(_top_fixed_box)

	_empty_hint = Label.new()
	_empty_hint.text = "카드나 보드 기물을\n클릭하면\n상세 정보가\n여기에 표시됩니다."
	_empty_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_empty_hint.add_theme_font_size_override("font_size", 16)
	_empty_hint.add_theme_color_override("font_color", Color(0.68, 0.64, 0.58))
	_empty_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_fixed_box.add_child(_empty_hint)

	_header_box = VBoxContainer.new()
	_header_box.visible = false
	_header_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_box.add_theme_constant_override("separation", 10)
	_header_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_fixed_box.add_child(_header_box)

	# 납작한 배너 일러스트
	_banner_panel = PanelContainer.new()
	_banner_panel.clip_contents = true
	_banner_panel.custom_minimum_size = Vector2(0, 72)
	_banner_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_subbox_style(_banner_panel, DEFAULT_ART_BG, DEFAULT_BORDER, 1, 6, 0)
	_header_box.add_child(_banner_panel)

	_art_banner = TextureRect.new()
	_art_banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art_banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_art_banner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_art_banner.clip_contents = true
	_art_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_child(_art_banner)

	_art_fallback_label = Label.new()
	_art_fallback_label.visible = false
	_art_fallback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_art_fallback_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_art_fallback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_art_fallback_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_art_fallback_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_art_fallback_label.add_theme_font_size_override("font_size", 16)
	_art_fallback_label.add_theme_color_override("font_color", Color(0.86, 0.80, 0.68))
	_art_fallback_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_child(_art_fallback_label)

	# 카드명 + 종족/분류 리본
	_title_ribbon = PanelContainer.new()
	_title_ribbon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_subbox_style(_title_ribbon, DEFAULT_RIBBON, DEFAULT_BORDER, 1, 6, 5)
	_header_box.add_child(_title_ribbon)

	var title_vbox := VBoxContainer.new()
	title_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vbox.add_theme_constant_override("separation", 1)
	title_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_ribbon.add_child(title_vbox)

	_name_label = Label.new()
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.add_theme_font_size_override("font_size", 24)
	_name_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.80))
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_vbox.add_child(_name_label)

	_race_type_label = Label.new()
	_race_type_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_race_type_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_race_type_label.add_theme_font_size_override("font_size", 15)
	_race_type_label.add_theme_color_override("font_color", Color(0.86, 0.82, 0.74))
	_race_type_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_vbox.add_child(_race_type_label)

	# 실시간 스탯 바 (ATK / HP / DEF + 변동 수치)
	_stats_panel = PanelContainer.new()
	_stats_panel.visible = false
	_stats_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_subbox_style(_stats_panel, Color(0.11, 0.10, 0.12, 0.96), Color(0.55, 0.50, 0.42, 0.85), 1, 6, 6)
	_header_box.add_child(_stats_panel)

	_stats_label = _make_rich_label(19, Color(0.95, 0.93, 0.88))
	_stats_panel.add_child(_stats_label)

	# 공존(수용) 파트너 요약 한 줄 (읽기 전용 텍스트만; 뒤집기 실행은 _active_box 담당)
	_partner_panel = PanelContainer.new()
	_partner_panel.visible = false
	_partner_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_partner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_subbox_style(_partner_panel, Color(0.18, 0.14, 0.10, 0.96), Color(0.86, 0.68, 0.34, 0.90), 1, 6, 4)
	_header_box.add_child(_partner_panel)

	_partner_label = Label.new()
	_partner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_partner_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_partner_label.add_theme_font_size_override("font_size", 16)
	_partner_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.64))
	_partner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_partner_panel.add_child(_partner_label)

	# 2~4단: 하단 스크롤 영역 (가로 스크롤 비활성화, 세로 스크롤 자동)
	_scroll_container = ScrollContainer.new()
	_scroll_container.visible = false
	_scroll_container.clip_contents = true
	_scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll_container.custom_minimum_size = Vector2(0, 80)
	_scroll_container.mouse_filter = Control.MOUSE_FILTER_PASS
	_root_vbox.add_child(_scroll_container)

	_scroll_vbox = VBoxContainer.new()
	_scroll_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_vbox.add_theme_constant_override("separation", 11)
	_scroll_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll_container.add_child(_scroll_vbox)

	# [2순위] [액티브] 섹션 (금색/주황색 태그, 읽기 전용 설명 패널 - 클릭/호버 실행 없음)
	_active_panel = PanelContainer.new()
	_active_panel.visible = false
	_active_panel.clip_contents = true
	_active_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_active_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_active_panel.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_apply_subbox_style(_active_panel, Color(0.18, 0.13, 0.08, 0.96), Color(0.92, 0.66, 0.22, 0.90), 1, 6, 6)
	_scroll_vbox.add_child(_active_panel)

	_active_vbox = VBoxContainer.new()
	_active_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_active_vbox.add_theme_constant_override("separation", 4)
	_active_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_active_panel.add_child(_active_vbox)

	_active_label = _make_rich_label(18, Color(0.97, 0.93, 0.84))
	_active_vbox.add_child(_active_label)

	# [3순위] [패시브] 섹션 (하늘색/파란색 태그)
	_passive_panel = PanelContainer.new()
	_passive_panel.visible = false
	_passive_panel.clip_contents = true
	_passive_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_passive_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_subbox_style(_passive_panel, Color(0.10, 0.14, 0.19, 0.96), Color(0.36, 0.68, 0.92, 0.88), 1, 6, 6)
	_scroll_vbox.add_child(_passive_panel)

	_passive_label = _make_rich_label(18, Color(0.90, 0.95, 1.0))
	_passive_panel.add_child(_passive_label)

	# 현재 적용 상태 (전장 기물 클릭 시)
	_status_panel = PanelContainer.new()
	_status_panel.visible = false
	_status_panel.clip_contents = true
	_status_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_subbox_style(_status_panel, Color(0.15, 0.11, 0.17, 0.96), Color(0.70, 0.48, 0.88, 0.88), 1, 6, 6)
	_scroll_vbox.add_child(_status_panel)

	_status_label = _make_rich_label(17, Color(0.94, 0.88, 1.0))
	_status_panel.add_child(_status_label)

	# 키워드 설명 박스 (최하단 어두운 서브 박스)
	_keyword_panel = PanelContainer.new()
	_keyword_panel.visible = false
	_keyword_panel.clip_contents = true
	_keyword_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_keyword_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_subbox_style(_keyword_panel, Color(0.08, 0.07, 0.07, 0.98), Color(0.42, 0.52, 0.64, 0.85), 1, 6, 6)
	_scroll_vbox.add_child(_keyword_panel)

	_keyword_label = _make_rich_label(16, Color(0.82, 0.90, 0.98))
	_keyword_panel.add_child(_keyword_label)

	_rules_panel = _active_panel
	_rules_label = _active_label




func show_card(
	card: CardData,
	is_on_board: bool = true,
	partner_card: CardData = null,
	coexist_mode: String = "",
	runtime_keywords: Array[String] = [],
	current_turn: int = 0,
	can_move_now: bool = true,
	can_attack_now: bool = true,
	active_states: Array[Dictionary] = [],
	coexist_cell: Vector2i = Vector2i(-1, -1)
) -> void:
	if card == null:
		clear_preview()
		return

	visible = true
	_empty_hint.visible = false
	_header_box.visible = true
	_scroll_container.visible = true
	_scroll_container.scroll_vertical = 0

	# 종족 테마 유지
	var theme: Dictionary = CardData.RACE_THEME.get(card.race, {})
	var bg_col: Color = theme.get("inner", DEFAULT_BG)
	bg_col.a = 0.95
	var border_col: Color = theme.get("border", DEFAULT_BORDER)
	var ribbon_col: Color = theme.get("ribbon", DEFAULT_RIBBON)
	var art_bg_col: Color = theme.get("art_bg", DEFAULT_ART_BG)
	_apply_panel_style(bg_col, border_col)
	_apply_subbox_style(_banner_panel, art_bg_col, border_col, 1, 6, 0)
	_apply_subbox_style(_title_ribbon, ribbon_col, border_col, 1, 6, 5)

	# 배너 일러스트 (기존 art_path 유지)
	_banner_panel.custom_minimum_size.y = 144 if size.y >= 600 else 72
	var tex := CardView.load_card_texture(card.art_path)
	if tex != null:
		_art_banner.texture = tex
		_art_banner.visible = true
		_art_fallback_label.visible = false
	else:
		_art_banner.texture = null
		_art_banner.visible = false
		_art_fallback_label.visible = true
		_art_fallback_label.text = "%s · %s" % [str(theme.get("tag", "")), card.name]

	# 카드명 & 종족/분류
	_name_label.text = card.name
	var race_name: String = str(CardData.RACE_LABEL.get(card.race, card.race))
	var cat_name: String = str(CardData.CATEGORY_LABEL.get(card.category, ""))
	var sub_name: String = card.get_subtype_label()
	var type_text := "%s · %s" % [race_name, cat_name]
	if not sub_name.is_empty():
		type_text += " (%s)" % sub_name
	if card.is_hero():
		type_text += " · 영웅"
	_race_type_label.text = type_text

	# 실시간 스탯 바 (변동 수치 색상 표기: 버프=연두, 너프=붉은색)
	if card.category != CardData.Category.MAGIC:
		_stats_panel.visible = true
		var eff_atk := card.get_effective_atk()
		var atk_str := _format_stat_delta("ATK", eff_atk, card.innate_atk)
		var hp_suffix := "/%d" % card.max_hp if card.max_hp != card.hp else ""
		var hp_str := _format_stat_delta("HP", card.hp, card.innate_hp, hp_suffix)
		var def_str := _format_stat_delta("DEF", card.defense, card.innate_defense)
		_stats_label.text = "[center]%s   |   %s   |   %s[/center]" % [atk_str, hp_str, def_str]
	else:
		_stats_panel.visible = false
		_stats_label.text = ""

	# 공존(수용) 파트너 요약 한 줄 (텍스트만 표시; 뒤집기 버튼은 _active_box)
	if partner_card != null and coexist_mode != "":
		_partner_panel.visible = true
		_partner_label.text = "※ 수용 중: %s (HP %d)" % [partner_card.name, partner_card.hp]
	else:
		_partner_panel.visible = false
		_partner_label.text = ""

	# 2~3순위: [액티브] 우선, [패시브] 그 아래
	var entry: Dictionary = EffectText.CARDS.get(card.card_id, {})
	var active_bb := ""
	var passive_bb := ""
	if entry.is_empty():
		var parsed := _parse_rules_sections(card.rules_text if not card.rules_text.is_empty() else card.effect_text)
		active_bb = _build_active_bbcode(parsed["condition"], parsed["active_lines"])
		passive_bb = _build_passive_bbcode(parsed["passive_lines"])
	else:
		if entry.has("active"):
			var cost := "[color=#ffda84][b]%s[/b][/color]" % entry.cost
			var effect := EffectText.highlight(entry.active)
			active_bb = effect + " · " + cost if entry.active == "그랩" else cost + "\n" + effect
		if entry.has("passive"):
			passive_bb = EffectText.highlight(entry.passive)

	_apply_active_interaction(is_on_board, active_bb, active_states)

	if not passive_bb.is_empty():
		_passive_panel.visible = true
		_passive_label.text = passive_bb
	else:
		_passive_panel.visible = false
		_passive_label.text = ""

	# 기존 테스트 및 폴백 참조용
	_rules_panel = _active_panel if _active_panel.visible else _passive_panel
	_rules_label = _active_label if _active_panel.visible else _passive_label

	# 현재 적용 상태 (전장 기물 클릭 시에만 표시, 없으면 숨김)
	var status_lines := _collect_active_status_lines(card, is_on_board, runtime_keywords, current_turn)
	if is_on_board and not status_lines.is_empty():
		_status_panel.visible = true
		_status_label.text = "\n".join(status_lines)
	else:
		_status_panel.visible = false
		_status_label.text = ""

	# 키워드 설명 박스 (본문 + 현재 적용 상태 포함 키워드 자동 추출)
	var status_kws := _collect_status_keywords(runtime_keywords, status_lines)
	var extracted := CardDatabase.extract_card_keywords(card, status_kws)
	if extracted.has("그랩"):
		extracted.erase("그랩")
		extracted.push_front("그랩")
	var kw_lines: Array[String] = []
	for kw in extracted:
		var term := kw
		if kw == "해체" and (card.meta.get("direct_dismantle_aura", false) or runtime_keywords.has("해체")):
			term = "직접해체"
		var desc: String = EffectText.DESCRIPTIONS.get(term, CardDatabase.get_keyword_description(kw))
		if not desc.is_empty():
			kw_lines.append("• [b]%s[/b]: %s" % [term, desc])
	if not kw_lines.is_empty():
		_keyword_panel.visible = true
		_keyword_label.text = "\n".join(kw_lines)
	else:
		_keyword_panel.visible = false
		_keyword_label.text = ""


func clear_preview() -> void:
	visible = true
	_apply_panel_style(DEFAULT_BG, DEFAULT_BORDER)
	_empty_hint.visible = true
	_header_box.visible = false
	_scroll_container.visible = false
	_stats_panel.visible = false
	_stats_label.text = ""
	_partner_panel.visible = false
	_partner_label.text = ""
	_active_panel.visible = false
	_active_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_active_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_active_panel.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_active_label.text = ""
	_active_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_passive_panel.visible = false
	_passive_label.text = ""
	_status_panel.visible = false
	_status_label.text = ""
	_keyword_panel.visible = false
	_keyword_label.text = ""


func _apply_active_interaction(is_on_board: bool, active_bb: String, active_states: Array[Dictionary]) -> void:
	# 읽기 전용: 버튼/클릭/호버 실행을 만들지 않는다. 실행 버튼은 BattleScene _active_box 담당.
	# 발동 가능 액티브(주 액티브 기준)는 밝은 금색 강조, 발동 불가면 어두운 회색(alpha 0.45)으로만 구분한다.
	var primary: Dictionary = {}
	for st in active_states:
		if bool(st.get("is_primary", false)) and primary.is_empty():
			primary = st
			break
	if primary.is_empty() and not active_states.is_empty():
		for st in active_states:
			if bool(st.get("enabled", false)):
				primary = st
				break

	_active_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_active_panel.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_active_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)

	if active_bb.is_empty():
		_active_panel.visible = false
		_active_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_active_label.text = ""
		return

	_active_panel.visible = true
	_active_label.visible = true

	if is_on_board and not primary.is_empty():
		if bool(primary.get("enabled", false)):
			_active_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_apply_subbox_style(_active_panel, Color(0.28, 0.20, 0.08, 0.98), Color(1.0, 0.84, 0.24, 1.0), 2, 6, 6)
			_active_label.text = active_bb
		else:
			# 패널 전체를 어둡게 만들지 않고 설명 라벨만 회색(alpha 0.45)으로 흐린다.
			_active_label.modulate = Color(0.70, 0.70, 0.74, 0.45)
			_apply_subbox_style(_active_panel, Color(0.14, 0.13, 0.12, 0.90), Color(0.45, 0.44, 0.42, 0.65), 1, 6, 6)
			var reason := str(primary.get("reason", ""))
			_active_label.text = active_bb + (" [color=#fca5a5]%s[/color]" % reason if not reason.is_empty() else "")
	else:
		_active_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_apply_subbox_style(_active_panel, Color(0.18, 0.13, 0.08, 0.96), Color(0.92, 0.66, 0.22, 0.90), 1, 6, 6)
		_active_label.text = active_bb

func _make_rich_label(font_size: int, font_color: Color) -> RichTextLabel:
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rtl.add_theme_font_size_override("normal_font_size", font_size)
	rtl.add_theme_font_size_override("bold_font_size", font_size)
	rtl.add_theme_constant_override("line_separation", 4)
	rtl.add_theme_color_override("default_color", font_color)
	rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rtl


func _apply_panel_style(bg: Color, border: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(8)
	add_theme_stylebox_override("panel", sb)


func _apply_subbox_style(panel: PanelContainer, bg: Color, border: Color, bw: int, radius: int, margin: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	panel.add_theme_stylebox_override("panel", sb)


func _format_stat_delta(stat_name: String, current: int, innate: int, value_suffix: String = "") -> String:
	var delta := current - innate
	var base := "%s [b]%d[/b]%s" % [stat_name, current, value_suffix]
	if delta > 0:
		return "%s [color=#86efac](+%d)[/color]" % [base, delta]
	elif delta < 0:
		return "%s [color=#f87171](%d)[/color]" % [base, delta]
	return base


func _parse_rules_sections(detail_rules: String) -> Dictionary:
	var condition := ""
	var target_part := ""
	var effect_part := ""
	var active_lines: Array[String] = []
	var passive_lines: Array[String] = []

	for raw_line in detail_rules.split("\n", false):
		var line := raw_line.strip_edges()
		if line.is_empty():
			continue
		if line.begins_with("시점(비용):"):
			var body := line.substr("시점(비용):".length()).strip_edges()
			condition = _extract_condition_text(body)
		elif line.begins_with("대상/효과:"):
			var body := line.substr("대상/효과:".length()).strip_edges()
			active_lines.append(body)
		elif line.begins_with("대상:"):
			target_part = line.substr("대상:".length()).strip_edges()
		elif line.begins_with("효과:"):
			effect_part = line.substr("효과:".length()).strip_edges()
		elif line.begins_with("액티브"):
			active_lines.append(line)
		elif line.begins_with("패시브:"):
			passive_lines.append(line.substr("패시브:".length()).strip_edges())
		elif line.begins_with("반응:"):
			passive_lines.append("반응: " + line.substr("반응:".length()).strip_edges())
		elif line.begins_with("기본:"):
			passive_lines.append("기본: " + line.substr("기본:".length()).strip_edges())
		else:
			passive_lines.append(line)

	if not target_part.is_empty() and not effect_part.is_empty():
		var clean_eff := effect_part
		if clean_eff.begins_with("대상에게 "):
			clean_eff = clean_eff.substr("대상에게 ".length()).strip_edges()
		active_lines.append("%s → %s" % [target_part, clean_eff])
	elif not target_part.is_empty():
		active_lines.append(target_part)
	elif not effect_part.is_empty():
		active_lines.append(effect_part)

	return {
		"condition": condition,
		"active_lines": active_lines,
		"passive_lines": passive_lines,
	}


func _extract_condition_text(timing_body: String) -> String:
	var open_idx := timing_body.find("(")
	var close_idx := timing_body.rfind(")")
	if open_idx >= 0 and close_idx > open_idx:
		var prefix := timing_body.substr(0, open_idx).strip_edges()
		var inner := timing_body.substr(open_idx + 1, close_idx - open_idx - 1).strip_edges()
		if prefix != "" and prefix != "아군 턴":
			return "%s · %s" % [prefix, inner]
		return inner
	return timing_body


func _build_active_bbcode(condition: String, active_lines: Array[String]) -> String:
	if condition.is_empty() and active_lines.is_empty():
		return ""
	var out_lines: Array[String] = []
	var header := "[color=#fbbf24][b][액티브][/b][/color]"
	if not condition.is_empty():
		header += " [color=#fde68a][b][조건: %s][/b][/color]" % condition
	out_lines.append(header)
	for line in active_lines:
		out_lines.append(CardDatabase.highlight_keywords_bbcode(line))
	return "\n".join(out_lines)


func _build_passive_bbcode(passive_lines: Array[String]) -> String:
	if passive_lines.is_empty():
		return ""
	var out_lines: Array[String] = ["[color=#38bdf8][b][패시브][/b][/color]"]
	for line in passive_lines:
		out_lines.append(CardDatabase.highlight_keywords_bbcode(line))
	return "\n".join(out_lines)


func _collect_active_status_lines(
	card: CardData,
	is_on_board: bool,
	runtime_keywords: Array[String],
	current_turn: int
) -> Array[String]:
	var lines: Array[String] = []
	if not is_on_board or card == null:
		return lines

	if card.is_train():
		var axis_txt := "세로(열)" if card.track_axis == "vertical" else "가로(행)"
		lines.append("• 열차 노선: %s | 속력 %d" % [axis_txt, card.speed])

	if card.temp_atk > 0:
		lines.append("• 기동 임시 ATK +%d (턴 종료 소멸)" % card.temp_atk)
	if card.pending_attack_boost > 0:
		lines.append("• 다음 공격 ATK +%d" % card.pending_attack_boost)
	if card.hero_aura_hp_bonus > 0:
		lines.append("• 영웅 오라 HP +%d" % card.hero_aura_hp_bonus)
	if card.track_atk_aura > 0:
		lines.append("• 급유기지 오라 ATK +%d" % card.track_atk_aura)
	if card.maintenance_def_bonus > 0:
		var stat := "방어력" if card.card_id == "dwarf_runaway_train" else "방어기회"
		lines.append("• 정비기지 오라 %s +%d" % [stat, card.maintenance_def_bonus])
	if card.satiety_atk > 0 or card.satiety_hp > 0:
		lines.append("• 포만감 (ATK +%d / HP +%d)" % [card.satiety_atk, card.satiety_hp])

	var thunder_turns := int(card.meta.get("thunder_dot_turns", 0))
	if thunder_turns > 0:
		var dmg := maxi(1, int(card.meta.get("thunder_dot_damage", 1)))
		lines.append("• 천둥 피해 %d (남은 %d턴)" % [dmg, thunder_turns])

	if card.immobile_until_turn > 0:
		if current_turn > 0 and card.immobile_until_turn >= current_turn:
			var rem := maxi(1, card.immobile_until_turn - current_turn + 1)
			lines.append("• 이동 불가 (남은 %d턴)" % rem)
		else:
			lines.append("• 이동 불가 (%d턴 종료 시 해제)" % card.immobile_until_turn)

	var ret_owner := int(card.meta.get("return_for_owner", 0))
	if ret_owner > 0:
		lines.append("• 귀환 부여됨 (소유자 P%d)" % ret_owner)

	var mom_bonus := int(card.meta.get("momentum_bonus", 0))
	if mom_bonus > 0:
		lines.append("• 기동 +%d 부여됨" % mom_bonus)

	for kw in runtime_keywords:
		if kw == "해체":
			if not card.meta.get("direct_dismantle_aura", false):
				lines.append("• 직접해체 부여")
		elif kw == "방어기회" and card.card_id == "dwarf_runaway_train":
			if card.maintenance_def_bonus == 0:
				lines.append("• 오라: 방어력 부여")
		elif not kw.is_empty():
			lines.append("• 오라: %s 부여" % kw)

	return lines


func _collect_status_keywords(runtime_keywords: Array[String], status_lines: Array[String]) -> Array[String]:
	var kws: Array[String] = []
	for kw in runtime_keywords:
		kws.append(kw)
	if not status_lines.is_empty():
		var joined := "\n".join(status_lines)
		for kw in CardDatabase.extract_keywords_from_texts([joined]):
			kws.append(kw)
	return kws
