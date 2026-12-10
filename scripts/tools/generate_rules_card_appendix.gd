extends SceneTree

## RULES.md 부록 B를 CardDatabase가 읽는 JSON에서 자동 생성하는 헤드리스 도구.
## 실행:
##   Godot --headless --path . --script res://scripts/tools/generate_rules_card_appendix.gd
##   Godot --headless --path . --script res://scripts/tools/generate_rules_card_appendix.gd -- --check
##
## 주의: RULES.md의 기존 부록 내용은 입력으로 읽지 않는다.
##       시작/끝 마커만 찾아 그 사이를 교체하므로 문서 -> JSON 역방향 동기화가 불가능하다.

const RULES_PATH := "res://RULES.md"
const START_MARKER := "## 부록 B."
const END_MARKER := "## 부록 C."

var _nl := "\n"


func _initialize() -> void:
	var check_only := OS.get_cmdline_args().has("--check") or OS.get_cmdline_user_args().has("--check")
	var ok := _generate(check_only)
	quit(0 if ok else 1)


func _generate(check_only: bool) -> bool:
	if not FileAccess.file_exists(RULES_PATH):
		printerr("[generate_rules_card_appendix] Missing %s" % RULES_PATH)
		return false

	var source := FileAccess.open(RULES_PATH, FileAccess.READ)
	if source == null:
		printerr("[generate_rules_card_appendix] Cannot read %s" % RULES_PATH)
		return false
	var bytes := source.get_buffer(source.get_length())
	var text := bytes.get_string_from_utf8()
	source.close()

	var start := text.find(START_MARKER)
	var end := text.find(END_MARKER, start + 1) if start >= 0 else -1
	if start < 0 or end < 0 or end <= start:
		printerr("[generate_rules_card_appendix] Cannot find appendix B/C markers in %s" % RULES_PATH)
		return false

	_nl = "\r\n" if text.find("\r\n") != -1 else "\n"
	var replacement := _build_appendix()
	var updated := text.substr(0, start) + replacement + _nl + _nl + text.substr(end)

	if updated == text:
		print("[generate_rules_card_appendix] RULES.md already up to date.")
		return true

	if check_only:
		printerr("[generate_rules_card_appendix] RULES.md is out of sync with CardDatabase JSON. Run the generator without --check.")
		return false

	var target := FileAccess.open(RULES_PATH, FileAccess.WRITE)
	if target == null:
		printerr("[generate_rules_card_appendix] Cannot write %s" % RULES_PATH)
		return false
	target.store_buffer(updated.to_utf8_buffer())
	target.close()
	print("[generate_rules_card_appendix] Updated %s" % ProjectSettings.globalize_path(RULES_PATH))
	return true


func _build_appendix() -> String:
	# 운영 코드와 동일한 로더를 사용한다. 여기서 읽는 유일한 입력은 JSON 뿐이다.
	CardDatabase.reload()

	var lines: Array[String] = []
	_add(lines, "## 부록 B. 종족별 카드 목록 (CardDatabase/JSON 자동 생성)")
	_add(lines, "")
	_add(lines, "> 이 부록은 `scripts/tools/generate_rules_card_appendix.gd`가 `CardDatabase.gd`가 읽는 JSON에서 자동 생성합니다. 직접 수정하지 마세요.")
	_add(lines, "> 종족·카드 순서와 모든 수치·이름·효과 문구는 `data/races.json` 및 `data/cards/<race_id>.json` 값을 사용합니다.")

	var race_ids: Array[String] = CardDatabase.get_race_ids()
	var dir: String = CardDatabase.CARDS_DIR
	if dir.begins_with("res://"):
		dir = dir.substr(6)

	for i in range(race_ids.size()):
		var race_id: String = race_ids[i]
		var cards: Array[CardData] = CardDatabase.get_cards_by_race(race_id, false)
		_add(lines, "")
		_add(lines, "### %d. %s (`%s/%s.json`)" % [i + 1, CardDatabase.get_race_label(race_id), dir, race_id])
		_add(lines, "")
		_add(lines, "| 구분 | 이름 (`card_id`) | ATK/HP/DEF | 종류 | 실제 구현 효과 (`effect_text`) |")
		_add(lines, "|---|---|---:|---|---|")
		for card in cards:
			_add(lines, _card_row(card))

	_add(lines, "")
	_add(lines, "---")
	return _join(lines)


func _card_row(card: CardData) -> String:
	return "| %s | %s (`%s`) | %s | %s | %s |" % [
		_md(_group_label(card)),
		_md(card.name),
		_md(card.card_id),
		_stats_text(card),
		_md(_kind_label(card)),
		_md(card.effect_text),
	]


func _group_label(card: CardData) -> String:
	if card.is_hero():
		return "영웅"
	match card.category:
		CardData.Category.UNIT:
			return "유닛"
		CardData.Category.BUILDING:
			return "건물"
		CardData.Category.MAGIC:
			return "마법"
	return "-"


func _kind_label(card: CardData) -> String:
	if card.category == CardData.Category.MAGIC:
		if str(card.meta.get("magic_type", "normal")) == "summon":
			return "소환 마법"
		return "일반 마법"
	if card.category == CardData.Category.BUILDING:
		var building_key := card.building_type
		if building_key.is_empty():
			return "-"
		return str(CardData.BUILDING_LABEL.get(building_key, building_key))
	if card.category == CardData.Category.UNIT:
		var behavior_key := card.behavior
		if behavior_key.is_empty():
			return "-"
		return str(CardData.BEHAVIOR_LABEL.get(behavior_key, behavior_key))
	return "-"


func _stats_text(card: CardData) -> String:
	if card.category == CardData.Category.MAGIC:
		# 소환 마법은 카드 본문 수치가 없고 meta.summon_as가 실제 소환 수치를 가진다.
		var raw_spec: Variant = card.meta.get("summon_as", null)
		if typeof(raw_spec) == TYPE_DICTIONARY:
			var spec: Dictionary = raw_spec
			return "%d / %d / %d" % [
				int(spec.get("atk", 0)),
				int(spec.get("hp", 0)),
				int(spec.get("defense", 0)),
			]
		return "-"
	return "%d / %d / %d" % [card.atk, card.hp, card.defense]


func _md(value: String) -> String:
	if value.is_empty():
		return "-"
	return value.replace("\r\n", "<br>").replace("\n", "<br>").replace("|", "\\|")


func _add(lines: Array[String], line: String) -> void:
	lines.append(line)


func _join(lines: Array[String]) -> String:
	var out := ""
	for i in range(lines.size()):
		if i > 0:
			out += _nl
		out += lines[i]
	return out
