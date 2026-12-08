class_name CardPreviewPanel
extends PanelContainer

## 좌측 상단 고정 확대창.
## 보드 기물이나 핸드 카드에 마우스를 올리면:
## 1) 확대된 카드 프레임
## 2) 키워드/행동규칙 실시간 3x3 미니보드 시연(KeywordDemoView)
## 3) 고유 스탯 & 남은 행동력 정보
## 를 한눈에 시각적으로 보여준다.

var _card_holder: CenterContainer
var _card_view: CardView
var _demo_view: KeywordDemoView
var _partner_panel: PanelContainer
var _partner_label: Label
var _keyword_panel: PanelContainer
var _keyword_label: Label
var _meta_label: Label
var _empty_hint: Label

const KEYWORD_GLOSSARY := {
	"제물": "제물: 마법/효과의 발동 대상. 효과가 발동하면 제물은 반드시 파괴됨",
	"제물소환": "제물 소환: 제물을 파괴하고 그 칸에 지정 카드 소환 (동일 제물 경합 시 턴 소유자만 발동)",
	"도살": "도살(제물소환): 전투 처치한 적 유닛을 제물로 그 칸에 고기 제물 소환 (턴당 1회)",
	"해체": "해체(제물): 아군 고기를 제물로 파괴하고 고유 ATK/HP를 아군 유닛에 영구 부여",
	"흡혈": "흡혈: 아군 유닛이 적에게 준 전투 피해만큼 체력 회복",
	"갈고리처형": "갈고리 처형: 직선 첫 적의 HP+DEF ≤ 내 ATK이면 즉시 처치",
	"귀환": "귀환(제물소환): 파괴된 대상을 제물로 그 칸에 씨앗 나무(1/1) 제물 소환",
	"엔트소환": "엔트 소환(제물소환): 아군 고목을 제물로 파괴하고 그 칸에 엔트 제물 소환",
	"수용": "수용: 건물 칸에 아군 유닛이 함께 공존(일반 공격으로부터 보호)",
	"기동": "기동(+n): 유닛이 스스로 일반 이동 성공 시 턴 종료까지 임시 공격력 +n (중첩 가능)",
	"열차": "열차: 노선(세로/가로) 방향으로 속력(n)만큼 이동, 같은 노선 방향 1칸 공격",
	"노선전환": "노선 전환: 턴당 1회 열차의 이동 노선을 세로↔가로로 전환",
	"논스톱": "논스톱: 노선 위 빈 칸으로 돌진하며 경로 장애물을 제물로 잔해 소환, 잔해 수만큼 속력 감소",
	"잔해": "잔해(0/1): 석상 건물. 철거/차량기지/논스톱으로 소환되며 기지 액티브의 제물로 사용",
	"철거": "철거(+n): 건물 공격 시 추가 피해 +n, 전투로 건물 파괴 시 그 자리에 잔해 소환",
	"궁수": "궁수: 8방향 공격. 이동 또는 공격 중 하나만 선택",
	"마법사": "마법사: 8방향 공격(방어력 무시 효과 피해), 액티브는 행동력 1 소모",
	"정령": "정령: 8방향 1칸 이동, 공격 불가. 액티브: 자신을 제물로 인접 적을 현재 체력(n)만큼 n턴 동안 이동 불가 상태로 만듦 (HP 1일 때 발동 불가)",
	"태양 펄스": "태양 펄스(액티브): 상하좌우 4방향 1칸의 모든 대상에게 적용 (적 유닛·건물 마법피해 1 / 손상된 아군 유닛·건물 회복 1, 행동력 1 소모)",
	"정령 소환": "정령 소환(액티브): 8방향 사거리 내 바람 정령 소환 (당턴 이동 불가, 행동력 1 소모)",
	"씨앗 심기": "씨앗 심기(액티브): 8방향 빈 칸에 나무(씨앗) 소환 (행동력 1 소모)",
	"광선": "광선(턴 시작): 행 또는 열 지정, 4칸 범위 적 피해 1 / 아군 회복 1 (공존 시 건물·유닛 각각 적용)",
}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.10, 0.09, 0.94)
	sb.border_color = Color(0.72, 0.56, 0.30, 0.90)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(8)
	add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 5)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vbox)

	var header := Label.new()
	header.text = "카드 확대 · 키워드 시연"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 11)
	header.add_theme_color_override("font_color", Color(0.96, 0.84, 0.52))
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(header)

	_card_holder = CenterContainer.new()
	_card_holder.custom_minimum_size = Vector2(148, 204)
	_card_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_card_holder)

	_card_view = CardView.new()
	_card_view.visible = false
	_card_holder.add_child(_card_view)

	_empty_hint = Label.new()
	_empty_hint.text = "카드나 보드 기물에\n마우스를 올리면\n키워드 시연이\n여기에 표시됩니다."
	_empty_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_hint.add_theme_font_size_override("font_size", 11)
	_empty_hint.add_theme_color_override("font_color", Color(0.68, 0.64, 0.58))
	_empty_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_holder.add_child(_empty_hint)

	var demo_center := CenterContainer.new()
	demo_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(demo_center)

	_demo_view = KeywordDemoView.new()
	_demo_view.visible = false
	demo_center.add_child(_demo_view)

	# 1번의 장점 결합: 공존 시 뒷면 카드의 원래 능력치·키워드 동시 표기 박스
	_partner_panel = PanelContainer.new()
	_partner_panel.visible = false
	_partner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.18, 0.14, 0.12, 0.95)
	psb.border_color = Color(0.86, 0.68, 0.34, 0.90)
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(6)
	psb.set_content_margin_all(5)
	_partner_panel.add_theme_stylebox_override("panel", psb)
	vbox.add_child(_partner_panel)

	_partner_label = Label.new()
	_partner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_partner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_partner_label.add_theme_font_size_override("font_size", 10)
	_partner_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72))
	_partner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_partner_panel.add_child(_partner_label)

	_meta_label = Label.new()
	_meta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_meta_label.add_theme_font_size_override("font_size", 10)
	_meta_label.add_theme_color_override("font_color", Color(0.88, 0.84, 0.76))
	_meta_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_meta_label)

	# 4-② 키워드 용어 툴팁 박스
	_keyword_panel = PanelContainer.new()
	_keyword_panel.visible = false
	_keyword_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ksb := StyleBoxFlat.new()
	ksb.bg_color = Color(0.10, 0.09, 0.08, 0.96)
	ksb.border_color = Color(0.54, 0.68, 0.84, 0.85)
	ksb.set_border_width_all(1)
	ksb.set_corner_radius_all(6)
	ksb.set_content_margin_all(6)
	_keyword_panel.add_theme_stylebox_override("panel", ksb)
	vbox.add_child(_keyword_panel)

	_keyword_label = Label.new()
	_keyword_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_keyword_label.add_theme_font_size_override("font_size", 9)
	_keyword_label.add_theme_color_override("font_color", Color(0.82, 0.90, 0.98))
	_keyword_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keyword_panel.add_child(_keyword_label)


func show_card(card: CardData, is_on_board: bool = true, partner_card: CardData = null, coexist_mode: String = "") -> void:
	if card == null:
		clear_preview()
		return
	_empty_hint.visible = false
	_card_view.visible = true
	_card_view.setup(card, false, true)
	_demo_view.visible = true
	_demo_view.set_card_demo(card)

	if partner_card != null and coexist_mode != "":
		_partner_panel.visible = true
		_partner_label.text = "[뒷면 · 수용] %s\nATK %d / HP %d/%d / DEF %d\n%s" % [
			partner_card.name, partner_card.get_effective_atk(), partner_card.hp, partner_card.max_hp, partner_card.defense, partner_card.effect_text
		]
	else:
		_partner_panel.visible = false

	var lines: Array[String] = []
	if card.category != CardData.Category.MAGIC:
		lines.append("고유: ATK %d / HP %d / DEF %d" % [card.innate_atk, card.innate_hp, card.innate_defense])
	if is_on_board:
		lines.append("남은 이동: %d  |  공격: %d" % [card.move_chances, card.attack_chances])
		if card.temp_atk > 0:
			lines.append("기동 임시 ATK: +%d (턴 종료 소멸)" % card.temp_atk)
		if card.is_train():
			var axis_txt := "세로(열)" if card.track_axis == "vertical" else "가로(행)"
			lines.append("열차 노선: %s  |  속력: %d" % [axis_txt, card.speed])
	_meta_label.text = "\n".join(lines)

	# 키워드 툴팁 자동 수집 (최대 3개)
	var kw_lines: Array[String] = []
	var search_text := "%s %s %s" % [card.effect_text, card.get_subtype_label(), card.name]
	for kw in KEYWORD_GLOSSARY.keys():
		if search_text.find(kw) >= 0:
			kw_lines.append("• " + str(KEYWORD_GLOSSARY[kw]))
			if kw_lines.size() >= 3:
				break
	if not kw_lines.is_empty():
		_keyword_panel.visible = true
		_keyword_label.text = "\n".join(kw_lines)
	else:
		_keyword_panel.visible = false


func clear_preview() -> void:
	_card_view.visible = false
	_demo_view.visible = false
	_demo_view.set_card_demo(null)
	if _partner_panel != null:
		_partner_panel.visible = false
	if _keyword_panel != null:
		_keyword_panel.visible = false
	_empty_hint.visible = true
	_meta_label.text = ""
