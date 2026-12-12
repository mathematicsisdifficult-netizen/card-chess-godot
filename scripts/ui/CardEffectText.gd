extends RefCounted

## 손패와 상세창 전용. 소환물 등 목록에 없는 카드는 원문을 사용한다.
const FREE_ONCE := "무료 · 아군 턴 1회"
const ACTION_ONCE := "행동력 1 · 아군 턴 1회"
const ACTION := "아군 턴 · 행동력 1"
const FREE := "아군 턴 · 무료"
const CARDS := {
	"orc_double_blade": {
		"hand": "전투 처치 → 공격 기회 +1\n턴당 1회 · 도살",
		"passive": "전투 처치 → 공격 기회 +1\n턴당 1회 · 도살"},
	"orc_wolf_hunter": {"hand": "기동 +2 · 도살", "passive": "기동 +2 · 도살"},
	"orc_hook_thrower": {"hand": "그랩 · 무료 · 턴당 1회\n도살", "active": "그랩", "cost": FREE_ONCE, "passive": "도살"},
	"orc_hook_butcher": {
		"hand": "그랩 · 무료 · 턴당 1회\n도살 · 아군 직접해체",
		"active": "그랩", "cost": FREE_ONCE, "passive": "도살 · 아군 유닛에 직접해체 부여"},
	"orc_wolf_butcher": {
		"hand": "고기 1장 → 해체\n아군 공격력 ↑",
		"active": "해체 → 아군 유닛 공격력 ↑", "cost": FREE},
	"orc_pig_butcher": {
		"hand": "고기 1장 → 해체\n아군 최대 HP ↑",
		"active": "해체 → 아군 유닛 최대 HP ↑", "cost": FREE},
	"orc_orc_butcher": {
		"hand": "아군 유닛 파괴\n→ 그 칸에 고기 소환",
		"passive": "아군 유닛 파괴 → 그 칸에 고기 소환"},
	"orc_gutting": {"hand": "손상된 적 유닛 1장 파괴", "active": "손상된 적 유닛 1장 파괴", "cost": FREE},
	"orc_bone_and_flesh": {
		"hand": "손상된 적 유닛 제물\n→ 아군 공격력 ↑",
		"active": "손상된 적 유닛 1장 제물\n→ 아군 유닛 1장의 공격력 영구 증가\n증가량 = 제물의 고유 HP", "cost": FREE},
	"orc_trap": {"hand": "전투로 파괴 시\n공격자도 처치", "active": "빈 칸에 덫 소환", "cost": FREE, "passive": "전투로 파괴 시 공격자도 처치"},

	"elf_forest_priest": {
		"hand": "행동력 1 → 씨앗 심기\n인접 8방 빈 칸",
		"active": "인접 8방 빈 칸 1곳에 씨앗 나무 소환", "cost": ACTION_ONCE},
	"elf_sun_priest": {
		"hand": "행동력 1 → 인접 4방\n적 피해 1 · 아군 회복 1",
		"active": "태양 펄스 · 상하좌우 1칸 전체\n적 마법 피해 1 · 손상된 아군 회복 1", "cost": ACTION_ONCE},
	"elf_wind_priest": {
		"hand": "행동력 1 → 바람 정령\n인접 8방 빈 칸",
		"active": "인접 8방 빈 칸 1곳에 바람 정령 소환\n소환 턴 이동 불가", "cost": ACTION_ONCE},
	"elf_sun_temple": {
		"hand": "수용 · 아군 턴 시작\n행 또는 열에 광선",
		"active": "선택한 행 또는 열 전체에 광선\n적 피해 1 · 손상된 아군 회복 1\n수용 중인 두 카드에 각각 적용",
		"cost": "아군 턴 시작 · 자동", "passive": "수용"},
	"elf_forest_temple": {
		"hand": "적 1장에 귀환 부여\n수용 · 아군 유닛 귀환",
		"active": "귀환이 없는 적 1장에 귀환 부여", "cost": FREE_ONCE, "passive": "수용 · 아군 유닛 전체에 귀환 부여"},
	"elf_wind_temple": {
		"hand": "아군 1장 기동 +1\n수용 · 이동 기회 +1",
		"active": "아군 유닛 1장 → 이번 턴 기동 +1", "cost": FREE_ONCE, "passive": "수용 · 아군 유닛 전체 이동 기회 +1\n중첩 가능"},
	"elf_greening": {"hand": "적 없는 행의 빈 칸 전체\n→ 씨앗 나무 소환", "active": "적이 없는 행 1개 선택\n→ 모든 빈 칸에 씨앗 나무 소환", "cost": FREE},
	"elf_thunder": {"hand": "적 1장 · 3턴간\n턴 종료 → 마법 피해 1", "active": "적 1장 · 3턴간 매 턴 종료 시 마법 피해 1\n수용 중인 두 카드에 각각 적용", "cost": FREE},
	"elf_solar_wind": {"hand": "모든 유닛\n아군 HP +1 · 적 HP −1", "active": "필드의 모든 유닛\n아군 HP +1 · 적 HP −1", "cost": FREE},
	"elf_entlord": {
		"hand": "행동력 1 → 고목을 엔트로\n턴 시작 → 같은 행에 씨앗",
		"active": "선택한 열의 아군 고목 → 엔트 소환\n현재 능력치 계승", "cost": ACTION_ONCE,
		"passive": "매 턴 시작 → 자신과 같은 행의 빈 칸에 씨앗 나무 소환"},

	"dwarf_armored_train": {
		"hand": "선로전환 · 철거 +1\n피해마다 반격 1",
		"active": "선로전환", "cost": ACTION, "passive": "속력 1 · 철거 +1 · 방어기회 1\n피해를 받을 때마다 공격자에게 반격 피해 1 (중첩 가능)"},
	"dwarf_demolition_train": {
		"hand": "선로전환 · 철거 +3\n적 건물 파괴 → 이동 +1",
		"active": "선로전환", "cost": ACTION, "passive": "속력 1 · 철거 +3 · 방어기회 1\n적 건물 파괴 → 이동 기회 +1"},
	"dwarf_express_train": {
		"hand": "선로전환 · 속력 2\n철거 +1 · 가속/급유 제외",
		"active": "선로전환", "cost": ACTION, "passive": "속력 2 · 철거 +1 · 방어기회 1\n가속·급유기지 적용 제외"},
	"dwarf_runaway_train": {
		"hand": "선로전환 또는 논스톱\n턴 시작→아군 열차 속력 +1",
		"active": "선로전환 또는 논스톱 돌진", "cost": ACTION,
		"passive": "속력 1 · 철거 +2 · 방어력 +1\n아군 턴 시작 → 아군 열차 속력 +1"},
	"dwarf_depot": {
		"hand": "잔해 → 묘지 열차 소환\n수용 · 열차 파괴 → 잔해",
		"active": "아군 잔해 1장 제물 → 그 칸에 묘지의 아군 열차 1장 소환", "cost": FREE_ONCE,
		"passive": "수용 · 아군 열차 파괴 → 그 칸에 잔해 소환"},
	"dwarf_maintenance_base": {
		"hand": "잔해 → 열차 DEF +3\n수용 · 가로 열차 DEF +1",
		"active": "아군 잔해 1장 제물 → 아군 열차 1장 DEF +3", "cost": FREE_ONCE,
		"passive": "수용 · 가로 노선 아군 열차에 방어기회 +1 (중첩 불가)"},
	"dwarf_fuel_base": {
		"hand": "잔해 → 열차 행동력 +1\n수용 · 세로 ATK/속력 +1",
		"active": "아군 잔해 1장 제물 → 아군 열차 1장 행동력 +1", "cost": FREE_ONCE,
		"passive": "수용 · 세로 노선 아군 열차 ATK·속력 +1 (급행 열차 제외)"},
	"dwarf_head_on_collision": {
		"hand": "열차 HP + DEF만큼 피해\n적 고유 ATK만큼 반동",
		"active": "아군 열차 1장 → 같은 노선의 적 1장\n피해 = 열차 HP + DEF\n반동 피해 = 적 고유 ATK", "cost": "아군 턴 · 대상 열차 행동력 1"},
	"dwarf_demolish": {"hand": "적 건물 1장 파괴\n수용 유닛도 파괴", "active": "적 건물 1장과 수용 중인 유닛 파괴", "cost": FREE},
	"dwarf_accelerate": {"hand": "이번 턴 열차 행동력 +1\n급행 열차 제외", "active": "아군 열차 1장 → 이번 턴 행동력 +1\n급행 열차 제외", "cost": FREE},
}

const DESCRIPTIONS := {
	"도살": "적 유닛 전투 처치 시\n해당 칸에 고기 소환",
	"그랩": "일직선의 적 1장을\n자신의 앞 칸으로 당김",
	"기동": "일반 이동 → 이번 턴\n표시 수치만큼 공격력 증가",
	"해체": "아군 고기 1장 제물\n포만감 없는 아군 유닛 1장 선택\n고기의 현재 HP만큼 해당 능력치 영구 증가 · 포만감 부여",
	"직접해체": "유닛당 아군 턴 1회 · 무료\n공격 범위 내 아군 고기 1장 소모\n고기의 현재 HP만큼\n자신의 ATK·최대 HP 증가",
	"선로전환": "가로 ↔ 세로 노선 전환",
	"논스톱": "경로의 적·건물에 돌진",
}

static func highlight(text: String) -> String:
	return CardDatabase.highlight_keywords_bbcode(text).replace("직접[b][u]해체[/u][/b]", "[b][u]직접해체[/u][/b]")

static func summary(card: CardData) -> String:
	return CARDS.get(card.card_id, {}).get("hand", card.effect_text)
