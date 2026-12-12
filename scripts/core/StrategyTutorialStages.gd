class_name StrategyTutorialStages
extends RefCounted

## 「4. 전략」 카테고리 14개 세부 튜토리얼 정의
## - 4.0 공통 전략 기초 (4.0.1 판세 읽기, 4.0.2 카드 선택과 사용 우선순위)
## - 4.1 오크 전략 (운영법, 오프닝, vs 엘프, vs 드워프)
## - 4.2 엘프 전략 (운영법, 오프닝, vs 오크, vs 드워프)
## - 4.3 드워프 전략 (운영법, 오프닝, vs 오크, vs 엘프)
## - 복수의 합리적 선택을 모두 허용하며, 기회비용과 상황별 대응을 설명한다.

const STAGES: Array[Dictionary] = [
	# =========================================================================
	# 4.0 공통 전략 기초
	# =========================================================================
	{
		"id": "tut_4_0_1_board_reading",
		"category": 4,
		"code": "4.0.1",
		"topic": "기초 판단",
		"title": "4.0.1 판세 읽기",
		"subtitle": "위협 우선순위와 상대 다음 턴 예상",
		"prereq": "권장 선행: 0. 기본 튜토리얼 (복습: 0.5 승리 / 0.8 프로모션)",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "보드의 즉각적인 위협(상대 1행 진입·프로모션 위협)을 먼저 파악하고 대응 행동을 실행하세요.",
		"hint": "전방의 부상한 숲의 사제를 쌍날 전사로 공격해 위협을 줄이거나, 다른 위협 대응 수를 찾아보세요.",
		"summary": "판세 읽기의 핵심은 당장의 점령·프로모션·피해 위협을 먼저 확인하고, 내 행동이 상대의 다음 턴 선택지를 어떻게 줄이는지 따지는 것입니다.",
		"steps": [
			{
				"title": "위협 파악 및 대응",
				"goal": "보드 위협을 확인하고 대응 행동(공격·마법·배치·이동 중 하나)을 선택하세요.",
				"guide": "전방의 숲의 사제는 부상해 있고, 후방에도 숲의 사제가 있습니다. 손패의 내장 손질과 늑대 기수도 살펴 즉각적인 위협을 줄여보세요.",
				"hint": "부상한 숲의 사제를 쌍날 전사로 공격하거나 내장 손질로 마무리하고, 늑대 기수를 배치해 다른 위협을 막으세요.",
				"focus_cells": [Vector2i(2, 2), Vector2i(3, 2), Vector2i(1, 0)],
			},
		],
	},
	{
		"id": "tut_4_0_2_card_priority",
		"category": 4,
		"code": "4.0.2",
		"topic": "기초 판단",
		"title": "4.0.2 카드 선택과 사용 우선순위",
		"subtitle": "드로우 더미 선택과 손패 사용 판단",
		"prereq": "권장 선행: 0.1 배치와 드로우 (복습: 0.1)",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "1) 필요한 카드 종류(유닛·건물·마법)를 직접 골라 드로우하고, 2) 손패에서 상황에 맞는 카드를 1장 사용하세요.",
		"hint": "우측 드로우 더미 중 현재 부족하거나 이어갈 카드 종류 1개를 뽑은 뒤, 손패에서 유닛·건물·마법 중 하나를 선택해 사용하세요.",
		"summary": "이 게임은 드로우 시 유닛·건물·마법 더미를 직접 고를 수 있습니다. 고정된 우선순위는 없으며, 보드 압박(유닛)·장기 이득(건물)·즉각 개입(마법) 중 현재 필요한 쪽을 선택합니다.",
		"steps": [
			{
				"title": "1단계: 드로우 더미 선택",
				"goal": "우측 드로우 더미(유닛·건물·마법) 중 지금 필요한 종류를 1개 선택해 뽑으세요.",
				"guide": "손패에 이미 유닛('쌍날 전사'), 건물('늑대 푸줏간'), 마법('덫')이 1장씩 있습니다. 어떤 종류를 보충하면 다음 턴 선택지가 넓어질지 생각해보세요.",
				"hint": "우측 드로우 패널에서 '유닛', '건물', '마법' 중 원하는 더미를 클릭하세요.",
				"focus_cells": [],
			},
			{
				"title": "2단계: 상황에 맞는 카드 사용",
				"goal": "손패의 유닛·건물·마법 중 하나를 선택해 사용하세요.",
				"guide": "유닛은 즉시 전선을 형성하고, 건물은 지속 효과를 준비하며, 마법은 보드 상태를 바꿉니다. 한 선택을 하면 이번 턴 다른 카드의 배치 타이밍은 다음으로 미뤄집니다.",
				"hint": "원하는 손패 카드를 보드의 유효한 칸으로 드래그하세요.",
				"focus_cells": [Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3)],
			},
		],
	},

	# =========================================================================
	# 4.1 오크 전략
	# =========================================================================
	{
		"id": "tut_4_1_1_orc_macro",
		"category": 4,
		"code": "4.1.1",
		"topic": "운영법",
		"title": "4.1.1 오크 운영법",
		"subtitle": "도살 템포 vs 푸줏간 성장",
		"prereq": "권장 선행: 1. 오크 입문 (복습: 1.3 도살 / 1.4 해체)",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "현재 손패와 보드에서 템포(유닛/마법) 또는 성장 기반(푸줏간) 중 하나를 선택해 실행하세요.",
		"hint": "전투로 고기를 먼저 만들려면 '쌍날 전사' 전진/공격을, 고기 활용 기반을 깔려면 '늑대 푸줏간' 배치를, 부상 적 제거에는 '내장 손질'을 사용할 수 있습니다.",
		"summary": "오크는 전투 처치로 '고기'를 만들고 푸줏간 '해체'나 갈고리 도살자 '직접해체'로 스탯을 누적하는 종족입니다. 고기가 없는 초반에는 교전 유닛과 마법으로 첫 도살 각을 만드는 것이 중요합니다.",
		"steps": [
			{
				"title": "오크 운영 선택",
				"goal": "전투(도살 준비), '늑대 푸줏간' 배치(성장 준비), 또는 '내장 손질' 사용 중 한 가지 운영을 실행하세요.",
				"guide": "예시 상황: 보드에 고기가 아직 없고, 적 부상 유닛이 1명 있습니다. 즉시 적을 줄이는 선택과 푸줏간을 먼저 까는 선택은 각각 다음 턴 이득이 다릅니다.",
				"hint": "필드 유닛으로 적을 공격/이동하거나, 손패의 '늑대 푸줏간' 또는 '내장 손질'을 사용하세요.",
				"focus_cells": [Vector2i(2, 1), Vector2i(1, 1), Vector2i(3, 0), Vector2i(3, 3)],
			},
		],
	},
	{
		"id": "tut_4_1_2_orc_opening",
		"category": 4,
		"code": "4.1.2",
		"topic": "오프닝",
		"title": "4.1.2 오크 오프닝",
		"subtitle": "A안(전진 교전) vs B안(푸줏간/덫 견제)",
		"prereq": "권장 선행: 4.1.1 오크 운영법",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "시작 손패('쌍날 전사', '오크 푸줏간', '덫')에서 원하는 오프닝 방향(A안 또는 B안)을 선택해 첫 수를 실행하세요.",
		"hint": "A안: '쌍날 전사'를 1행에 배치해 중앙 교전을 준비합니다.\nB안: '오크 푸줏간'을 1행에 배치하거나 '덫'을 상대 이동 경로에 깔아 반격 도살을 노립니다.",
		"summary": "예시 오프닝은 시작 손패에 따라 달라집니다. 전진 교전(A안)은 빠른 점령과 도살 압박에 유리하지만 마법에 노출될 수 있고, 푸줏간/덫(B안)은 수비적 이득을 챙기지만 초반 칸 압박이 느려집니다.",
		"steps": [
			{
				"title": "오프닝 첫 수 실행",
				"goal": "A안(쌍날 전사 배치) 또는 B안(오크 푸줏간 배치 / 덫 소환) 중 하나를 실행하세요.",
				"guide": "상대가 수비적이면 A안으로 압박할 수 있고, 상대가 빠른 돌진을 준비한다면 B안으로 받아치는 등 상대 대응에 따라 다음 턴 계획을 바꿉니다.",
				"hint": "손패에서 원하는 카드 1장을 보드에 배치하거나 소환하세요.",
				"focus_cells": [Vector2i(3, 1), Vector2i(3, 2), Vector2i(2, 1)],
			},
		],
	},
	{
		"id": "tut_4_1_3_orc_vs_elf",
		"category": 4,
		"code": "4.1.3",
		"topic": "상대별 대응",
		"title": "4.1.3 오크로 엘프 상대하기",
		"subtitle": "나무 성장·사원 수용 저지하기",
		"prereq": "권장 선행: 4.1.1 오크 운영법 (복습: 2.4 나무 성장)",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "엘프의 '숲의 사제'·'나무(묘목)' 전개를 '그랩', 이동 공격, 또는 마법으로 방해하세요.",
		"hint": "갈고리 투척자의 그랩이나 늑대 기수의 기동으로 사제를 견제하고, 부상한 사제는 내장 손질로 제거할 수 있습니다.",
		"summary": "엘프는 나무가 3단계 고목(3/3)까지 자라거나 사원에 사제를 수용하면 장기전에서 강해집니다. 오크는 그랩과 기동(+2)으로 엘프 유닛을 고립시키거나 성장을 끊는 대응을 고려할 수 있습니다.",
		"steps": [
			{
				"title": "엘프 전개 견제",
				"goal": "엘프 진영에 대한 대응 행동(그랩·이동·공격·마법 중 하나)을 실행하세요.",
				"guide": "후방의 숲의 사제와 전개 중인 묘목 중 어떤 위협을 먼저 끊을지 선택해보세요.",
				"hint": "갈고리 투척자로 숲의 사제를 끌어오거나, 쌍날 전사로 전진 압박하거나, 내장 손질을 사용하세요.",
				"focus_cells": [Vector2i(0, 2), Vector2i(1, 1), Vector2i(3, 2)],
			},
		],
	},
	{
		"id": "tut_4_1_4_orc_vs_dwarf",
		"category": 4,
		"code": "4.1.4",
		"topic": "상대별 대응",
		"title": "4.1.4 오크로 드워프 상대하기",
		"subtitle": "열차 노선과 철거+n 위협 대응",
		"prereq": "권장 선행: 4.1.1 오크 운영법 (복습: 3.1 속도와 노선)",
		"p1_race": "slaughter_orc",
		"p2_race": "rail_dwarf",
		"goal": "세로 노선으로 돌진하는 적 철거 열차의 철거 위협에서 늑대 푸줏간을 지키세요.",
		"hint": "열차의 진입 경로에 덫을 놓거나, 갈고리 투척자로 열차를 끌어내거나, 내장 손질로 부상한 열차를 파괴하세요.",
		"summary": "철거 열차는 방어력 1, 철거 3, 속력 1로 노선 방향을 빠르게 압박합니다. 오크는 덫으로 경로를 막거나 그랩·마법으로 대응할 수 있습니다.",
		"steps": [
			{
				"title": "드워프 열차 노선 견제",
				"goal": "적 철거 열차가 아군 늑대 푸줏간을 파괴하지 못하도록 대응하세요.",
				"guide": "적 철거 열차는 체력이 2/3이고 방어력 1, 철거 3입니다. 정면 전투보다 덫·그랩·마법으로 위협을 끊을 수 있습니다.",
				"hint": "열차 경로에 덫을 놓거나, 내장 손질 또는 갈고리 투척자의 그랩으로 열차를 저지하세요.",
				"focus_cells": [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)],
			},
		],
	},

	# =========================================================================
	# 4.2 엘프 전략
	# =========================================================================
	{
		"id": "tut_4_2_1_elf_macro",
		"category": 4,
		"code": "4.2.1",
		"topic": "운영법",
		"title": "4.2.1 엘프 운영법",
		"subtitle": "수용 보호 · 나무 성장 · 마법 피해",
		"prereq": "권장 선행: 2. 엘프 입문 (복습: 2.1 수용 중 액티브 / 2.4 나무 성장)",
		"p1_race": "treelord_elf",
		"p2_race": "slaughter_orc",
		"goal": "사원 수용, 씨앗 심기, 또는 '녹지화' 중 현재 상황에 맞는 운영 행동을 실행하세요.",
		"hint": "'숲의 사제'를 '바람 사원'에 수용시켜 보호하거나, '씨앗 심기'로 나무를 늘리거나, 적이 없는 행에 '녹지화'를 시전할 수 있습니다.",
		"summary": "엘프는 사원 수용으로 사제를 보호하며 액티브를 돌리고, 나무 성장과 녹지화로 점령 칸과 고목을 늘려 엔트로드·귀환 가치로 이어가는 종족입니다.",
		"steps": [
			{
				"title": "엘프 운영 선택",
				"goal": "수용 보호, 씨앗 심기, 또는 녹지화 시전 중 한 가지 운영을 실행하세요.",
				"guide": "사제는 HP가 낮아 단독 노출 시 취약하지만, 사원에 수용되면 건물이 대신 맞아주며 액티브를 계속 쓸 수 있습니다.",
				"hint": "숲의 사제를 사원에 수용하거나, 다른 사제로 씨앗을 심거나, 녹지화를 시전하세요.",
				"focus_cells": [Vector2i(3, 1), Vector2i(3, 2), Vector2i(2, 0)],
			},
		],
	},
	{
		"id": "tut_4_2_2_elf_opening",
		"category": 4,
		"code": "4.2.2",
		"topic": "오프닝",
		"title": "4.2.2 엘프 오프닝",
		"subtitle": "A안(사원 거점) vs B안(사제 씨앗 전개)",
		"prereq": "권장 선행: 4.2.1 엘프 운영법",
		"p1_race": "treelord_elf",
		"p2_race": "slaughter_orc",
		"goal": "시작 손패('숲의 사제', '숲의 사원', '녹지화')에서 A안 또는 B안 오프닝을 선택해 배치하세요.",
		"hint": "A안: '숲의 사원'을 먼저 배치해 귀환 오라와 수용 거점을 깝니다.\nB안: '숲의 사제'를 배치해 즉시 씨앗을 심고 다음 턴 녹지화를 준비합니다.",
		"summary": "사원 거점 오프닝(A안)은 향후 유닛 수용과 귀환 오라를 안정적으로 준비하지만 첫 턴 즉각 행동력이 없고, 사제 오프닝(B안)은 1턴부터 씨앗을 심을 수 있지만 사제가 노출됩니다.",
		"steps": [
			{
				"title": "오프닝 첫 수 실행",
				"goal": "A안('숲의 사원' 배치) 또는 B안('숲의 사제' 배치) 중 하나를 실행하세요.",
				"guide": "상대가 초반 전진 압박을 넣으면 사원이나 후방 배치가 안전하고, 상대가 느리게 시작하면 사제로 빠르게 씨앗을 늘릴 수 있습니다.",
				"hint": "손패의 '숲의 사원' 또는 '숲의 사제'를 맨 아래 줄 빈 칸에 배치하세요.",
				"focus_cells": [Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3)],
			},
		],
	},
	{
		"id": "tut_4_2_3_elf_vs_orc",
		"category": 4,
		"code": "4.2.3",
		"topic": "상대별 대응",
		"title": "4.2.3 엘프로 오크 상대하기",
		"subtitle": "도살 각 차단과 마법 피해·귀환 부여",
		"prereq": "권장 선행: 4.2.1 엘프 운영법 (복습: 1.3 도살 / 2.3 귀환 부여)",
		"p1_race": "treelord_elf",
		"p2_race": "slaughter_orc",
		"goal": "오크 전사의 도살(고기 생성) 위협에 대해 귀환 부여, 수용 회피, 또는 마법 피해('천둥'·'태양 펄스')로 대응하세요.",
		"hint": "손패 '천둥'을 적 '쌍날 전사'에 걸거나, '숲의 사원'의 '귀환 부여'를 적에게 걸거나, 사제를 사원에 수용시켜 전투 처치를 피하세요.",
		"summary": "오크는 전투 처치로만 고기를 얻습니다. 엘프는 사제를 사원에 수용해 약한 표적을 숨기거나, '천둥'·'태양 펄스' 같은 효과 피해와 '귀환 부여'로 오크의 교전 이득을 되돌려줄 수 있습니다.",
		"steps": [
			{
				"title": "오크 도살 압박 대응",
				"goal": "적 '쌍날 전사'의 도살 각을 견제하는 대응(천둥·귀환 부여·수용·태양 펄스 중 하나)을 실행하세요.",
				"guide": "적 쌍날 전사가 아군을 위협합니다. 직접 전투 대신 마법 피해, 귀환 부여, 수용을 비교해 선택하세요.",
				"hint": "천둥이나 숲의 사원 귀환 부여로 적을 견제하거나, 숲의 사제를 사원에 수용하세요.",
				"focus_cells": [Vector2i(1, 2), Vector2i(3, 1), Vector2i(3, 2)],
			},
		],
	},
	{
		"id": "tut_4_2_4_elf_vs_dwarf",
		"category": 4,
		"code": "4.2.4",
		"topic": "상대별 대응",
		"title": "4.2.4 엘프로 드워프 상대하기",
		"subtitle": "열차의 철거 위협 대응",
		"prereq": "권장 선행: 4.2.1 엘프 운영법 (복습: 3.1 열차 / 0.8 피해 계산)",
		"p1_race": "treelord_elf",
		"p2_race": "rail_dwarf",
		"goal": "적 철거 열차가 아군 건물을 파괴하기 전에 마법 피해 또는 정령 희생으로 대응하세요.",
		"hint": "천둥과 태양 펄스는 방어력을 무시해 피해를 줍니다. 바람 정령의 정령 희생은 열차를 이동 불가로 만듭니다.",
		"summary": "철거 열차는 방어력 1입니다. 엘프 마법사의 효과 피해와 천둥은 방어력을 무시하며, 건물이 파괴되면 수용 유닛도 함께 파괴될 수 있습니다.",
		"steps": [
			{
				"title": "드워프 열차 대응",
				"goal": "철거 열차에 천둥, 정령 희생, 태양의 사제 능력 중 하나로 대응하세요.",
				"guide": "적 철거 열차가 숲의 사원을 노립니다. 열차의 방어력을 우회하는 효과 피해나 이동 불가를 활용해보세요.",
				"hint": "천둥을 열차에 사용하거나, 바람 정령의 정령 희생 또는 태양의 사제 능력을 활용하세요.",
				"focus_cells": [Vector2i(1, 1), Vector2i(2, 0), Vector2i(2, 2)],
			},
		],
	},

	# =========================================================================
	# 4.3 드워프 전략
	# =========================================================================
	{
		"id": "tut_4_3_1_dwarf_macro",
		"category": 4,
		"code": "4.3.1",
		"topic": "운영법",
		"title": "4.3.1 드워프 운영법",
		"subtitle": "노선 압박 · 잔해 순환 · 기지 시너지",
		"prereq": "권장 선행: 3. 드워프 입문 (복습: 3.1 속도와 노선 / 3.4 기지)",
		"p1_race": "rail_dwarf",
		"p2_race": "slaughter_orc",
		"goal": "열차 노선 압박, 선로 전환, '철거' 마법, 또는 기지 액티브(잔해 활용) 중 하나의 운영 행동을 실행하세요.",
		"hint": "'철거 열차'로 적 건물을 파괴해 잔해를 만들거나, '정비기지'로 기존 잔해를 써서 열차를 강화하거나, '철거' 마법을 사용할 수 있습니다.",
		"summary": "드워프는 높은 방어력의 열차와 노선 전환으로 압박하며, 적 건물 파괴 시 생기는 '잔해'를 차량·정비·급유기지 액티브의 자원으로 순환시키는 종족입니다.",
		"steps": [
			{
				"title": "드워프 운영 선택",
				"goal": "열차 이동/공격, 기지 액티브(잔해 소모), 또는 마법('철거'/'가속') 중 한 가지 운영을 실행하세요.",
				"guide": "필드에 아군 '잔해'와 '장갑 열차', '정비기지', '철거 열차'가 있습니다. 즉시 적 건물을 부술지, 내 열차를 강화할지 선택하세요.",
				"hint": "철거 열차를 이동하거나 선로를 전환하고, 정비기지로 잔해를 쓰거나, 마법을 사용하세요.",
				"focus_cells": [Vector2i(3, 0), Vector2i(3, 1), Vector2i(1, 1)],
			},
		],
	},
	{
		"id": "tut_4_3_2_dwarf_opening",
		"category": 4,
		"code": "4.3.2",
		"topic": "오프닝",
		"title": "4.3.2 드워프 오프닝",
		"subtitle": "A안(선봉 열차) vs B안(기지 거점)",
		"prereq": "권장 선행: 4.3.1 드워프 운영법",
		"p1_race": "rail_dwarf",
		"p2_race": "treelord_elf",
		"goal": "시작 손패('철거 열차', '차량기지', '가속')에서 A안 또는 B안 오프닝을 선택해 첫 수를 실행하세요.",
		"hint": "A안: '철거 열차'를 적 건물이 있는 열이나 중앙 열에 배치해 세로 압박을 시작합니다.\nB안: '차량기지'를 배치해 추후 열차 파괴 시 잔해 생성과 재소환 기반을 깝니다.",
		"summary": "선봉 열차 오프닝(A안)은 세로 노선 압박과 빠른 건물 철거를 노리지만 1열 외 방향 전환에 턴이 필요하고, 기지 오프닝(B안)은 후반 복구력을 챙기지만 첫 턴 필드 압박이 약합니다.",
		"steps": [
			{
				"title": "오프닝 첫 수 실행",
				"goal": "A안('철거 열차' 배치) 또는 B안('차량기지' 배치) 중 하나를 실행하세요.",
				"guide": "상대 1행에 건물이 보이면 그 열에 열차를 맞추는 것이 유리할 수 있고, 상대가 초반부터 강하게 부딪혀 올 것 같으면 기지를 먼저 깔아둘 수 있습니다.",
				"hint": "손패의 '철거 열차' 또는 '차량기지'를 맨 아래 줄 빈 칸에 배치하세요.",
				"focus_cells": [Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3)],
			},
		],
	},
	{
		"id": "tut_4_3_3_dwarf_vs_orc",
		"category": 4,
		"code": "4.3.3",
		"topic": "상대별 대응",
		"title": "4.3.3 드워프로 오크 상대하기",
		"subtitle": "푸줏간·고기 차단 및 고방어 교전",
		"prereq": "권장 선행: 4.3.1 드워프 운영법 (복습: 1.4 해체)",
		"p1_race": "rail_dwarf",
		"p2_race": "slaughter_orc",
		"goal": "오크의 '늑대 푸줏간' 또는 전진 유닛에 대해 '철거' 마법, 열차 철거 공격, 또는 '선로 전환'으로 대응하세요.",
		"hint": "손패 '철거' 마법으로 적 '늑대 푸줏간'을 즉시 부숴 해체를 막거나, '철거 열차'로 앞칸을 정리하거나, '정비기지'로 DEF를 더 높일 수 있습니다.",
		"summary": "오크는 푸줏간으로 고기를 해체해 공격력을 키웁니다. 드워프는 '철거' 마법이나 '철거+n' 열차로 푸줏간과 고기를 직접 제거해 오크의 스탯 누적을 끊는 대응을 고려할 수 있습니다.",
		"steps": [
			{
				"title": "오크 푸줏간/교전 대응",
				"goal": "적 '늑대 푸줏간'이나 오크 유닛에 대한 대응 행동을 실행하세요.",
				"guide": "상대 늑대 푸줏간 옆에 고기가 있어 다음 턴 해체 버프가 예상됩니다. 푸줏간이나 고기를 제거할지, 전선을 밀지 선택하세요.",
				"hint": "철거 마법으로 늑대 푸줏간을 파괴하거나, 철거 열차로 고기나 건물을 공격하세요.",
				"focus_cells": [Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)],
			},
		],
	},
	{
		"id": "tut_4_3_4_dwarf_vs_elf",
		"category": 4,
		"code": "4.3.4",
		"topic": "상대별 대응",
		"title": "4.3.4 드워프로 엘프 상대하기",
		"subtitle": "사원 수용 붕괴와 나무 성장 저지",
		"prereq": "권장 선행: 4.3.1 드워프 운영법 (복습: 0.7 수용 붕괴)",
		"p1_race": "rail_dwarf",
		"p2_race": "treelord_elf",
		"goal": "엘프의 수용된 '숲의 사원' 또는 성장 중인 '나무'에 '철거' 마법이나 열차 공격으로 대응하세요.",
		"hint": "손패 '철거' 마법으로 수용된 '숲의 사원'을 부수면 내부 '숲의 사제'도 함께 파괴됩니다(공존 붕괴). 또는 '철거 열차'로 앞칸 나무/사원을 공격하세요.",
		"summary": "엘프는 사원에 유닛을 수용해 보호합니다. 드워프의 '철거' 마법과 '철거+n' 공격은 건물을 우선 타격해 파괴 시 내부 수용 유닛까지 동반 파괴(공존 붕괴)할 수 있습니다.",
		"steps": [
			{
				"title": "엘프 사원/나무 대응",
				"goal": "엘프의 수용된 숲의 사원이나 성장 중인 나무를 파괴하거나 피해를 주세요.",
				"guide": "숲의 사원에는 숲의 사제가 수용되어 있어 건물을 파괴하면 내부 유닛도 함께 제거됩니다.",
				"hint": "철거 마법으로 숲의 사원을 파괴하거나, 철거 열차로 나무를 공격하세요.",
				"focus_cells": [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)],
			},
		],
	},
]


static func get_stages() -> Array[Dictionary]:
	return STAGES


static func setup_stage(engine: GameEngine, sid: String, db: GDScript, events: Array[GameEvent]) -> bool:
	match sid:
		"tut_4_0_1_board_reading":
			_spawn_board(engine, db, events, "orc_double_blade", 1, 3, 2)
			var threat := _spawn_board(engine, db, events, "elf_forest_priest", 2, 2, 2)
			threat.hp = 2
			_spawn_board(engine, db, events, "elf_forest_priest", 2, 1, 0)
			_spawn_hand(engine, db, events, "orc_gutting", 1)
			_spawn_hand(engine, db, events, "orc_wolf_hunter", 1)
			return true

		"tut_4_0_2_card_priority":
			engine.phase = GameEngine.Phase.DRAW
			engine.decks[1][CardData.Category.UNIT].append(_alloc_card(engine, db, "orc_wolf_hunter", 1))
			engine.decks[1][CardData.Category.BUILDING].append(_alloc_card(engine, db, "orc_pig_butcher", 1))
			engine.decks[1][CardData.Category.MAGIC].append(_alloc_card(engine, db, "orc_gutting", 1))
			_spawn_board(engine, db, events, "elf_forest_priest", 2, 1, 1)
			_spawn_hand(engine, db, events, "orc_double_blade", 1)
			_spawn_hand(engine, db, events, "orc_wolf_butcher", 1)
			_spawn_hand(engine, db, events, "orc_trap", 1)
			return true

		"tut_4_1_1_orc_macro":
			_spawn_board(engine, db, events, "orc_double_blade", 1, 2, 1)
			var w_elf := _spawn_board(engine, db, events, "elf_forest_priest", 2, 1, 1)
			w_elf.hp = 2
			_spawn_hand(engine, db, events, "orc_wolf_butcher", 1)
			_spawn_hand(engine, db, events, "orc_gutting", 1)
			return true

		"tut_4_1_2_orc_opening":
			_spawn_hand(engine, db, events, "orc_double_blade", 1)
			_spawn_hand(engine, db, events, "orc_orc_butcher", 1)
			_spawn_hand(engine, db, events, "orc_trap", 1)
			return true

		"tut_4_1_3_orc_vs_elf":
			_spawn_board(engine, db, events, "orc_double_blade", 1, 2, 1)
			_spawn_board(engine, db, events, "orc_hook_thrower", 1, 3, 2)
			var sapling := CardData.create_plain_tree(engine._alloc_id(), 2, 2)
			_place_direct(engine, sapling, 1, 1)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 2, "card": sapling, "r": 1, "c": 1, "is_tree_seed": true}))
			var ep := _spawn_board(engine, db, events, "elf_forest_priest", 2, 0, 2)
			ep.hp = 2
			_spawn_hand(engine, db, events, "orc_gutting", 1)
			return true

		"tut_4_1_4_orc_vs_dwarf":
			_spawn_board(engine, db, events, "orc_wolf_butcher", 1, 3, 1)
			_spawn_board(engine, db, events, "orc_hook_thrower", 1, 3, 2)
			var d_train := _spawn_board(engine, db, events, "dwarf_demolition_train", 2, 1, 1)
			d_train.hp = 2
			_spawn_hand(engine, db, events, "orc_trap", 1)
			_spawn_hand(engine, db, events, "orc_gutting", 1)
			return true

		"tut_4_2_1_elf_macro":
			_spawn_board(engine, db, events, "elf_wind_temple", 1, 3, 1)
			_spawn_board(engine, db, events, "elf_forest_priest", 1, 3, 2)
			_spawn_board(engine, db, events, "elf_forest_priest", 1, 2, 0)
			_spawn_board(engine, db, events, "orc_double_blade", 2, 0, 1)
			_spawn_hand(engine, db, events, "elf_greening", 1)
			return true

		"tut_4_2_2_elf_opening":
			_spawn_hand(engine, db, events, "elf_forest_priest", 1)
			_spawn_hand(engine, db, events, "elf_forest_temple", 1)
			_spawn_hand(engine, db, events, "elf_greening", 1)
			return true

		"tut_4_2_3_elf_vs_orc":
			_spawn_board(engine, db, events, "elf_forest_temple", 1, 3, 1)
			_spawn_board(engine, db, events, "elf_forest_priest", 1, 3, 2)
			_spawn_board(engine, db, events, "elf_sun_priest", 1, 2, 2)
			_spawn_board(engine, db, events, "orc_double_blade", 2, 1, 2)
			_spawn_hand(engine, db, events, "elf_thunder", 1)
			return true

		"tut_4_2_4_elf_vs_dwarf":
			_spawn_board(engine, db, events, "elf_forest_temple", 1, 3, 1)
			_spawn_board(engine, db, events, "elf_sun_priest", 1, 2, 2)
			var spirit := CardData.create_wind_spirit(engine._alloc_id(), 1)
			_place_direct(engine, spirit, 2, 0)
			engine._grant_basic_actions(spirit)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 1, "card": spirit, "r": 2, "c": 0}))
			_spawn_board(engine, db, events, "dwarf_demolition_train", 2, 1, 1)
			_spawn_hand(engine, db, events, "elf_thunder", 1)
			return true

		"tut_4_3_1_dwarf_macro":
			_spawn_board(engine, db, events, "dwarf_maintenance_base", 1, 3, 0)
			_spawn_board(engine, db, events, "dwarf_armored_train", 1, 2, 0)
			_spawn_board(engine, db, events, "dwarf_demolition_train", 1, 3, 1)
			var deb := CardData.create_debris(engine._alloc_id(), 1)
			_place_direct(engine, deb, 1, 2)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 1, "card": deb, "r": 1, "c": 2}))
			_spawn_board(engine, db, events, "orc_wolf_butcher", 2, 1, 1)
			_spawn_hand(engine, db, events, "dwarf_demolish", 1)
			return true

		"tut_4_3_2_dwarf_opening":
			_spawn_board(engine, db, events, "elf_sun_temple", 2, 0, 1)
			_spawn_hand(engine, db, events, "dwarf_demolition_train", 1)
			_spawn_hand(engine, db, events, "dwarf_depot", 1)
			_spawn_hand(engine, db, events, "dwarf_accelerate", 1)
			return true

		"tut_4_3_3_dwarf_vs_orc":
			_spawn_board(engine, db, events, "dwarf_demolition_train", 1, 2, 2)
			_spawn_board(engine, db, events, "orc_wolf_butcher", 2, 0, 2)
			var v_d := CardData._make_template("희생자", CardData.Category.UNIT, "rail_dwarf", 1, 3, 0, "warrior", "", "")
			var o_meat := CardData.create_meat(engine._alloc_id(), 2, v_d)
			_place_direct(engine, o_meat, 1, 2)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 2, "card": o_meat, "r": 1, "c": 2, "is_meat": true}))
			_spawn_hand(engine, db, events, "dwarf_demolish", 1)
			return true

		"tut_4_3_4_dwarf_vs_elf":
			_spawn_board(engine, db, events, "dwarf_demolition_train", 1, 2, 1)
			_spawn_board(engine, db, events, "elf_forest_temple", 2, 0, 1)
			_spawn_board(engine, db, events, "elf_forest_priest", 2, 0, 1)
			var e_tree := CardData.create_plain_tree(engine._alloc_id(), 2, 2)
			_place_direct(engine, e_tree, 1, 1)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 2, "card": e_tree, "r": 1, "c": 1, "is_tree_seed": true}))
			_spawn_hand(engine, db, events, "dwarf_demolish", 1)
			return true

	return false


static func check_step_completed(engine: GameEngine, sid: String, step_idx: int) -> bool:
	match sid:
		"tut_4_0_1_board_reading":
			return _threat_removed_or_weakened(engine, "elf_forest_priest", Vector2i(2, 2), 2)

		"tut_4_3_4_dwarf_vs_elf":
			return _target_damaged_or_missing(engine, 2, "elf_forest_temple", Vector2i(0, 1)) or _tree_damaged_or_missing(engine, 2, Vector2i(1, 1))

		"tut_4_1_1_orc_macro":
			return _has_card(engine, 1, "orc_wolf_butcher") or _has_token(engine, 1, "meat") or _enemy_hp_below(engine, "elf_forest_priest", 2)

		"tut_4_1_2_orc_opening":
			return _has_card(engine, 1, "orc_double_blade") or _has_card(engine, 1, "orc_orc_butcher") or _was_card_used(engine, 1, "orc_trap")

		"tut_4_1_3_orc_vs_elf":
			return _threat_removed_or_weakened(engine, "elf_forest_priest", Vector2i(0, 2), 2) or _tree_damaged_or_missing(engine, 2, Vector2i(1, 1))

		"tut_4_1_4_orc_vs_dwarf":
			return _target_weakened_or_missing(engine, 2, "dwarf_demolition_train", Vector2i(1, 1), 2) or _is_card_immobilized(engine, "dwarf_demolition_train") or _has_card_at(engine, 1, "orc_trap", Vector2i(2, 1))

		"tut_4_2_1_elf_macro":
			return _is_coexisting_at(engine, 3, 1) or _has_token(engine, 1, "tree") or _is_enemy_damaged(engine, "orc_double_blade")

		"tut_4_2_2_elf_opening":
			return _has_card(engine, 1, "elf_forest_priest") or _has_card(engine, 1, "elf_forest_temple") or _has_token(engine, 1, "tree") or _was_card_used(engine, 1, "elf_greening")

		"tut_4_2_3_elf_vs_orc":
			return _target_damaged_or_missing(engine, 2, "orc_double_blade", Vector2i(1, 2)) or _has_return_at(engine, Vector2i(1, 2)) or _has_thunder_dot(engine, 2, "orc_double_blade") or not _has_card_at(engine, 1, "elf_forest_priest", Vector2i(3, 2))

		"tut_4_2_4_elf_vs_dwarf":
			return _target_damaged_or_missing(engine, 2, "dwarf_demolition_train", Vector2i(1, 1)) or _is_card_immobilized(engine, "dwarf_demolition_train")

		"tut_4_3_1_dwarf_macro":
			return _target_damaged_or_missing(engine, 2, "orc_wolf_butcher", Vector2i(1, 1)) or _train_stats_changed(engine) or _train_switched_track(engine) or not _has_token(engine, 1, "debris")

		"tut_4_3_3_dwarf_vs_orc":
			return _target_damaged_or_missing(engine, 2, "orc_wolf_butcher", Vector2i(0, 2)) or _meat_missing_or_damaged(engine, Vector2i(1, 2))

		"tut_4_0_2_card_priority":
			if step_idx == 0:
				return engine.phase == GameEngine.Phase.PLAY and engine.hands[1].size() >= 4
			return engine.action_taken_this_turn and engine.hands[1].size() <= 3

		"tut_4_3_2_dwarf_opening":
			return _has_card(engine, 1, "dwarf_demolition_train") or _has_card(engine, 1, "dwarf_depot")

		_:
			return false


static func _has_card(engine: GameEngine, owner: int, card_id: String) -> bool:
	for r in range(GameEngine.ROWS):
		for c in range(GameEngine.COLS):
			for card in engine.get_cards_at(r, c):
				if card.owner == owner and card.card_id == card_id:
					return true
	return false


static func _target_damaged_or_missing(engine: GameEngine, owner: int, card_id: String, pos: Vector2i) -> bool:
	for card in engine.get_cards_at(pos.x, pos.y):
		if card.owner == owner and card.card_id == card_id:
			return card.hp < card.max_hp
	return true


static func _tree_damaged_or_missing(engine: GameEngine, owner: int, pos: Vector2i) -> bool:
	for card in engine.get_cards_at(pos.x, pos.y):
		if card.owner == owner and card.is_tree():
			return card.hp < card.max_hp
	return true


static func _meat_missing_or_damaged(engine: GameEngine, pos: Vector2i) -> bool:
	for card in engine.get_cards_at(pos.x, pos.y):
		if card.owner == 2 and card.is_meat():
			return card.hp < card.max_hp
	return true


static func _threat_removed_damaged_or_neutralized(engine: GameEngine, card_id: String, pos: Vector2i) -> bool:
	for card in engine.get_cards_at(pos.x, pos.y):
		if card.owner == 2 and card.card_id == card_id:
			return card.hp < card.max_hp or card.immobile_until_turn >= engine.turn_number
	return true


static func _threat_removed_or_weakened(engine: GameEngine, card_id: String, pos: Vector2i, hp_threshold: int) -> bool:
	for card in engine.get_cards_at(pos.x, pos.y):
		if card.owner == 2 and card.card_id == card_id:
			return card.hp < hp_threshold or card.immobile_until_turn >= engine.turn_number
	return true


static func _target_weakened_or_missing(engine: GameEngine, owner: int, card_id: String, pos: Vector2i, hp_threshold: int) -> bool:
	for card in engine.get_cards_at(pos.x, pos.y):
		if card.owner == owner and card.card_id == card_id:
			return card.hp < hp_threshold
	return true


static func _enemy_hp_below(engine: GameEngine, card_id: String, hp_threshold: int) -> bool:
	for r in range(GameEngine.ROWS):
		for c in range(GameEngine.COLS):
			for card in engine.get_cards_at(r, c):
				if card.owner == 2 and card.card_id == card_id and card.hp < hp_threshold:
					return true
	return false


static func _was_card_used(engine: GameEngine, owner: int, card_id: String) -> bool:
	for card in engine.graveyard.get(owner, []):
		if card.card_id == card_id:
			return true
	return false


static func _train_switched_track(engine: GameEngine) -> bool:
	for r in range(GameEngine.ROWS):
		for c in range(GameEngine.COLS):
			for card in engine.get_cards_at(r, c):
				if card.owner == 1 and card.is_train() and card.track_axis != "vertical":
					return true
	return false


static func _has_token(engine: GameEngine, owner: int, token_kind: String) -> bool:
	for r in range(GameEngine.ROWS):
		for c in range(GameEngine.COLS):
			for card in engine.get_cards_at(r, c):
				if card.owner != owner:
					continue
				if token_kind == "meat" and card.is_meat():
					return true
				if token_kind == "tree" and card.is_tree():
					return true
				if token_kind == "debris" and card.is_debris():
					return true
	return false


static func _tree_missing_at(engine: GameEngine, pos: Vector2i) -> bool:
	for card in engine.get_cards_at(pos.x, pos.y):
		if card.owner == 2 and card.is_tree():
			return false
	return true


static func _has_card_at(engine: GameEngine, owner: int, card_id: String, pos: Vector2i) -> bool:
	for card in engine.get_cards_at(pos.x, pos.y):
		if card.owner == owner and card.card_id == card_id:
			return true
	return false


static func _enemy_missing(engine: GameEngine, card_id: String, pos: Vector2i) -> bool:
	for card in engine.get_cards_at(pos.x, pos.y):
		if card.owner == 2 and card.card_id == card_id:
			return false
	return true


static func _enemy_missing_or_damaged(engine: GameEngine, card_id: String, pos: Vector2i) -> bool:
	for card in engine.get_cards_at(pos.x, pos.y):
		if card.owner == 2 and card.card_id == card_id:
			return card.hp < card.max_hp
	return true


static func _is_enemy_damaged(engine: GameEngine, card_id: String) -> bool:
	for r in range(GameEngine.ROWS):
		for c in range(GameEngine.COLS):
			for card in engine.get_cards_at(r, c):
				if card.owner == 2 and card.card_id == card_id and card.hp < card.max_hp:
					return true
	return false


static func _is_coexisting_at(engine: GameEngine, r: int, c: int) -> bool:
	return engine.is_cell_coexisting(r, c)


static func _has_return_at(engine: GameEngine, pos: Vector2i) -> bool:
	for card in engine.get_cards_at(pos.x, pos.y):
		if card.owner == 2 and bool(card.meta.get("return_for_owner", false)):
			return true
	return false


static func _has_thunder_dot(engine: GameEngine, owner: int, card_id: String) -> bool:
	for r in range(GameEngine.ROWS):
		for c in range(GameEngine.COLS):
			for card in engine.get_cards_at(r, c):
				if card.owner == owner and card.card_id == card_id and int(card.meta.get("thunder_dot_turns", 0)) > 0:
					return true
	return false


static func _is_card_immobilized(engine: GameEngine, card_id: String) -> bool:
	for r in range(GameEngine.ROWS):
		for c in range(GameEngine.COLS):
			for card in engine.get_cards_at(r, c):
				if card.owner == 2 and card.card_id == card_id and card.immobile_until_turn >= engine.turn_number:
					return true
	return false


static func _train_stats_changed(engine: GameEngine) -> bool:
	for r in range(GameEngine.ROWS):
		for c in range(GameEngine.COLS):
			for card in engine.get_cards_at(r, c):
				if card.owner == 1 and card.card_id == "dwarf_armored_train" and card.defense > card.innate_defense:
					return true
	return false


static func _alloc_card(engine: GameEngine, db: GDScript, card_id: String, owner_id: int) -> CardData:
	var nid: int = engine._next_id_ref[0]
	engine._next_id_ref[0] += 1
	return db.create_card_instance(card_id, nid, owner_id)


static func _spawn_board(engine: GameEngine, db: GDScript, events: Array[GameEvent], card_id: String, owner_id: int, r: int, c: int) -> CardData:
	var card := _alloc_card(engine, db, card_id, owner_id)
	_place_direct(engine, card, r, c)
	events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": owner_id, "card": card, "r": r, "c": c}))
	return card


static func _spawn_hand(engine: GameEngine, db: GDScript, events: Array[GameEvent], card_id: String, owner_id: int) -> CardData:
	var card := _alloc_card(engine, db, card_id, owner_id)
	engine.hands[owner_id].append(card)
	events.append(GameEvent.make(GameEvent.Type.DRAW_CARD, {"player": owner_id, "card": card, "initial": true}))
	return card


static func _place_direct(engine: GameEngine, card: CardData, r: int, c: int) -> void:
	if card.category == CardData.Category.BUILDING:
		engine.grid[r][c]["building"] = card
	else:
		engine.grid[r][c]["unit"] = card
	if card.owner == engine.current_player:
		engine._grant_basic_actions(card)
