class_name TutorialStages
extends RefCounted

## 입문자용 튜토리얼 4개 카테고리 (25개 세부 항목) 정의
## - 실제 GameEngine 규칙·카드 데이터·행동 처리를 그대로 사용한다.
## - 다단계(steps) 진행 및 단일 목표(check_objective) 호환을 모두 지원한다.

const CATEGORIES: Array[Dictionary] = [
	{"id": 0, "title": "1. 기본 튜토리얼", "desc": "필수 기초와 응용 규칙을 차례대로 익힙니다."},
	{"id": 1, "title": "2. 종족별 튜토리얼", "desc": "오크·엘프·드워프의 핵심 메커니즘을 체험합니다."},
	{"id": 2, "title": "3. 실전 연습", "desc": "선택한 종족으로 쉬운 AI와 실제 대전을 합니다."},
	{"id": 3, "title": "4. 전략 튜토리얼", "desc": "공통 전략과 종족별 운영·상대 대응을 익힙니다."},
]

const STAGES: Array[Dictionary] = [
	# =========================================================================
	# 0. 기본 튜토리얼 (0.0 ~ 0.9)
	# =========================================================================
	{
		"id": "tut_0_0_start",
		"category": 0,
		"code": "0.0",
		"title": "0.0 시작하기: 보드, 턴, 조작, 목표",
		"subtitle": "화면 구성과 첫 배치",
		"prereq": "",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "손패의 카드를 맨 아래 줄 빈 칸에 놓으세요.",
		"hint": "하단 손패의 '쌍날 전사'를 맨 아래 줄 초록색 칸으로 드래그하세요.",
		"summary": "4×4 보드에서 내 카드로 9칸을 먼저 점령하거나 상대와 계가에서 앞서면 승리합니다.",
		"steps": [
			{
				"title": "첫 카드 배치",
				"goal": "손패의 '쌍날 전사'를 맨 아래 줄 빈 칸에 배치하세요.",
				"guide": "아래쪽이 내 진영, 위쪽이 상대 진영입니다. 우측에서 현재 턴과 점령 칸 수를 볼 수 있습니다.",
				"hint": "하단 손패의 '쌍날 전사'를 맨 아래 줄 초록색 칸으로 드래그하세요.",
				"actions": [
					{"text": "드래그", "color": "green"},
					{"text": "배치", "color": "green"},
				],
				"solution": [
					{"kind": "play", "card_id": "orc_double_blade", "hand_index": 0, "to": Vector2i(3, 0)},
				],
				"demo": [
					{"cue": "hand", "card_id": "orc_double_blade", "hand_index": 0, "text": "아래 손패의 '쌍날 전사' 카드를 잡습니다."},
					{"cue": "cells", "cells": [Vector2i(3, 0)], "color": "green", "text": "강조된 초록색 칸으로 드래그해 놓습니다."},
					{"cue": "chip", "index": 1, "text": "이 순서대로 따라 하세요."},
				],
				"focus_move_cells": [Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3)],
				"focus_cells": [Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3)],
			},
		],
	},
	{
		"id": "tut_0_1_deploy_draw",
		"category": 0,
		"code": "0.1",
		"title": "0.1 배치와 드로우",
		"subtitle": "드로우 단계와 배치 제한",
		"prereq": "추천 선행: 0.0 시작하기",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "우측 드로우 더미에서 카드를 1장 뽑은 뒤, 맨 아래 줄 빈 칸에 배치하세요.",
		"hint": "1) 우측 상단 드로우 영역에서 '유닛' 더미를 클릭해 뽑으세요.\n2) 뽑은 카드를 맨 아래 줄 초록색 칸에 배치하세요.",
		"summary": "매 턴 드로우 단계에서 유닛·건물·마법 더미 중 1장을 뽑은 뒤, 유닛과 건물은 맨 아래 줄 빈 칸에만 배치할 수 있습니다.",
		"steps": [
			{
				"title": "1단계: 카드 드로우",
				"goal": "우측 드로우 더미에서 유닛 카드를 1장 뽑으세요.",
				"guide": "내 턴이 시작되면 먼저 원하는 더미에서 카드를 1장 뽑습니다.",
				"hint": "우측 드로우 패널의 '유닛' 더미 버튼을 클릭하세요.",
				"actions": [
					{"text": "유닛 더미", "color": "green"},
					{"text": "뽑기", "color": "green"},
				],
				"solution": [
					{"kind": "draw", "category": "unit"},
				],
				"demo": [
					{"cue": "pile", "category": "unit", "cursor": 0, "text": "우측 상단의 '유닛' 더미 버튼을 클릭해 카드를 뽑습니다."},
					{"cue": "chip", "index": 0, "cursor": 0, "text": "먼저 '유닛' 더미를 눌러 카드를 뽑으세요."},
				],
				"focus_cells": [],
			},
			{
				"title": "2단계: 맨 아래 줄 배치",
				"goal": "뽑은 카드를 맨 아래 줄 빈 칸에 배치하세요.",
				"guide": "유닛과 건물은 맨 아래 줄 빈 칸에만 놓을 수 있습니다.",
				"hint": "손패의 카드를 맨 아래 줄 초록색 칸으로 드래그하세요.",
				"actions": [
					{"text": "드래그", "color": "green"},
					{"text": "배치", "color": "green"},
				],
				"solution": [
					{"kind": "play", "card_id": "orc_double_blade", "hand_index": 0, "to": Vector2i(3, 0)},
				],
				"demo": [
					{"cue": "hand", "card_id": "orc_double_blade", "hand_index": 0, "text": "방금 뽑은 '쌍날 전사' 카드를 잡습니다."},
					{"cue": "cells", "cells": [Vector2i(3, 0)], "color": "green", "text": "맨 아래 줄 초록색 칸에 놓습니다."},
				],
				"focus_move_cells": [Vector2i(3, 0)],
				"focus_cells": [Vector2i(3, 0)],
			},
		],
	},
	{
		"id": "tut_0_2_action_pips",
		"category": 0,
		"code": "0.2",
		"title": "0.2 카드 위 색 점 보기",
		"subtitle": "초록=이동, 주황=공격",
		"prereq": "추천 선행: 0.1 배치와 드로우",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "초록 점을 따라 옆 칸으로 이동하세요.",
		"hint": "카드 위 초록 점은 이동 가능, 주황 점은 공격 가능입니다.",
		"summary": "카드 위 초록 점은 이동 가능, 주황 점은 공격 가능을 뜻합니다.",
		"steps": [
			{
				"title": "색 점 확인 후 이동",
				"goal": "초록 점을 따라 옆 칸으로 이동하세요.",
				"guide": "카드 위 초록 점은 이동 가능, 주황 점은 공격 가능입니다.",
				"hint": "전사 카드를 왼쪽 초록색 칸으로 드래그하세요.",
				"actions": [
					{"text": "보기", "kind": "pip", "target": "move", "color": "green"},
					{"text": "이동", "kind": "cell", "target": [3, 0], "color": "green"},
					{"text": "확인", "kind": "pip", "target": "attack", "color": "orange"},
				],
				"solution": [
					{"kind": "move", "card_id": "orc_double_blade", "from": Vector2i(3, 1), "to": Vector2i(3, 0)},
				],
				"demo": [
					{"cue": "pips", "pips": ["move", "attack"], "text": "카드 위 초록 점은 이동, 주황 점은 공격 가능 표시입니다."},
					{"cue": "cells", "cells": [Vector2i(3, 0)], "color": "green", "text": "초록색으로 강조된 왼쪽 빈 칸으로 이동합니다."},
					{"cue": "chip", "index": 1, "text": "전사 카드를 왼쪽 초록색 칸으로 드래그하세요."},
				],
				"focus_move_cells": [Vector2i(3, 0)],
				"focus_attack_cells": [Vector2i(2, 1)],
				"highlight_pips": ["move", "attack"],
				"focus_cells": [Vector2i(3, 0)],
			},
		],
	},
	{
		"id": "tut_0_2_basic_move",
		"category": 0,
		"code": "0.3",
		"title": "0.3 기본 이동",
		"subtitle": "일반 유닛의 이동 범위와 제한",
		"prereq": "추천 선행: 0.2 카드 위 색 점 보기",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "초록색으로 표시된 앞 칸으로 이동하세요.",
		"hint": "전사 카드를 바로 위 초록색 빈 칸으로 드래그하세요.",
		"summary": "전사·궁수·마법사는 상하좌우 1칸 이동하며, 다른 유닛이 막고 있는 칸으로는 이동할 수 없습니다.",
		"steps": [
			{
				"title": "전사 이동",
				"goal": "초록색으로 표시된 앞 칸으로 이동하세요.",
				"guide": "일반 유닛은 턴당 1회 상하좌우 1칸 이동할 수 있습니다.",
				"hint": "'쌍날 전사'를 바로 위 초록색 빈 칸으로 드래그하세요.",
				"actions": [
					{"text": "선택", "color": "green"},
					{"text": "이동", "color": "green"},
				],
				"solution": [
					{"kind": "move", "card_id": "orc_double_blade", "from": Vector2i(3, 1), "to": Vector2i(2, 1)},
				],
				"demo": [
					{"cue": "token", "card_id": "orc_double_blade", "from": Vector2i(3, 1), "text": "아군 '쌍날 전사'를 선택합니다."},
					{"cue": "cells", "cells": [Vector2i(2, 1)], "color": "green", "text": "바로 위 초록색 칸으로 이동하세요."},
				],
				"focus_move_cells": [Vector2i(2, 1)],
				"highlight_pips": ["move"],
				"focus_cells": [Vector2i(2, 1)],
			},
		],
	},
	{
		"id": "tut_0_3_combat_capture",
		"category": 0,
		"code": "0.4",
		"title": "0.4 전투와 점령",
		"subtitle": "공격 처리와 점령의 차이",
		"prereq": "추천 선행: 0.3 기본 이동",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "빨간색으로 표시된 적 카드를 공격해 처치하세요.",
		"hint": "아군 전사를 바로 위 빨간색 적 카드 칸으로 드래그해 공격하세요.",
		"summary": "전투는 적 카드에 피해를 주어 파괴하는 행동이고, 점령은 내 카드가 칸을 차지하는 상태(최대 9칸 승리)입니다.",
		"steps": [
			{
				"title": "전투 공격",
				"goal": "빨간색으로 표시된 적 카드를 공격하세요.",
				"guide": "공격 시 내 ATK만큼 상대 DEF를 먼저 깎고 남은 피해로 HP를 줄입니다.",
				"hint": "'쌍날 전사'를 바로 위 빨간색 적 카드 칸으로 드래그해 공격하세요.",
				"actions": [
					{"text": "선택", "color": "green"},
					{"text": "공격", "color": "orange"},
					{"text": "확인", "color": "orange"},
				],
				"solution": [
					{"kind": "attack", "card_id": "orc_double_blade", "from": Vector2i(2, 1), "to": Vector2i(1, 1)},
				],
				"demo": [
					{"cue": "cells", "cells": [Vector2i(1, 1)], "color": "red", "text": "바로 위 빨간색 칸의 적 '숲의 사제'를 공격합니다."},
					{"cue": "chip", "index": 1, "text": "아군 전사를 적 칸으로 드래그해 공격하세요."},
				],
				"focus_attack_cells": [Vector2i(1, 1)],
				"highlight_pips": ["attack"],
				"focus_cells": [Vector2i(1, 1)],
			},
		],
	},
	{
		"id": "tut_0_4_victory_rules",
		"category": 0,
		"code": "0.5",
		"title": "0.5 승리 규칙",
		"subtitle": "점령 9칸 · 덱 소진 · 강제계가 · 무승부",
		"prereq": "추천 선행: 0.4 전투와 점령",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "손패의 카드를 맨 아래 줄 빈 칸에 배치해 9칸 점령 승리를 달성하세요.",
		"hint": "하단 손패의 '늑대 기수'를 맨 아래 줄 초록색 칸에 배치하면 즉시 9칸이 되어 승리합니다.",
		"summary": "내 카드로 9칸 이상을 점령하면 즉시 승리합니다. 양쪽 덱 소진이나 15턴 이후 강제계가 시에는 점령 칸이 많은 쪽이 승리하며 같으면 무승부입니다.",
		"steps": [
			{
				"title": "9칸 점령 달성",
				"goal": "손패의 카드를 맨 아래 줄 초록색 칸에 배치해 9칸 점령 승리를 확인하세요.",
				"guide": "우측 점령 게이지가 8/9입니다. 9칸을 채우면 즉시 승리합니다. (데스드로우는 0.9 참고)",
				"hint": "손패의 '늑대 기수'를 맨 아래 줄 초록색 빈 칸으로 드래그하세요.",
				"actions": [
					{"text": "드래그", "color": "green"},
					{"text": "9칸 승리", "color": "green"},
				],
				"solution": [
					{"kind": "play", "card_id": "orc_wolf_hunter", "hand_index": 0, "to": Vector2i(3, 0)},
				],
				"demo": [
					{"cue": "cells", "cells": [Vector2i(3, 0)], "color": "green", "text": "맨 아래 줄 초록색 칸에 놓으면 점령 8 → 9칸이 되어 즉시 승리합니다."},
					{"cue": "hand", "card_id": "orc_wolf_hunter", "hand_index": 0, "text": "손패의 '늑대 기수'를 초록색 칸으로 드래그하세요."},
				],
				"focus_move_cells": [Vector2i(3, 0)],
				"focus_cells": [Vector2i(3, 0)],
			},
		],
	},
	{
		"id": "tut_0_5_passive_active",
		"category": 0,
		"code": "0.6",
		"title": "0.6 패시브 효과와 액티브 효과",
		"subtitle": "자동 발동 vs 직접 사용",
		"prereq": "추천 선행: 0.4 전투와 점령",
		"p1_race": "treelord_elf",
		"p2_race": "slaughter_orc",
		"goal": "이동 시 자동 발동하는 패시브와 버튼을 눌러 쓰는 액티브를 차례로 확인하세요.",
		"hint": "1) '늑대 기수'를 앞 칸으로 이동시켜 공격력이 오르는 것을 보세요.\n2) '태양의 사제'를 클릭해 우측 '태양 펄스' 액티브 버튼을 누르세요.",
		"summary": "패시브는 조건이 맞으면 자동으로 발동하고, 액티브는 플레이어가 카드를 선택해 직접 버튼을 눌러 발동합니다.",
		"steps": [
			{
				"title": "1단계: 패시브 자동 발동",
				"goal": "'늑대 기수'를 초록색 앞 칸으로 이동해 패시브가 자동 발동하는지 확인하세요.",
				"guide": "패시브는 별도 버튼 없이 조건을 만족하면 자동으로 발동합니다.",
				"hint": "'늑대 기수'를 바로 위 초록색 칸으로 드래그하세요.",
				"actions": [
					{"text": "이동", "color": "green"},
					{"text": "공격력 확인", "color": "orange"},
				],
				"solution": [
					{"kind": "move", "card_id": "orc_wolf_hunter", "from": Vector2i(3, 0), "to": Vector2i(2, 0)},
				],
				"demo": [
					{"cue": "cells", "cells": [Vector2i(2, 0)], "color": "green", "text": "'늑대 기수'를 앞 칸으로 이동하면 패시브로 ATK +2를 얻습니다."},
				],
				"focus_move_cells": [Vector2i(2, 0)],
				"highlight_pips": ["move"],
				"focus_cells": [Vector2i(2, 0)],
			},
			{
				"title": "2단계: 액티브 직접 사용",
				"goal": "'태양의 사제'를 클릭하고 우측 '태양 펄스' 액티브 버튼을 눌러 발동하세요.",
				"guide": "액티브는 카드를 선택한 뒤 우측 액티브 버튼을 눌러 직접 사용합니다.",
				"hint": "강조된 '태양의 사제'를 클릭한 뒤 우측 '태양 펄스' 버튼을 클릭하세요.",
				"actions": [
					{"text": "선택", "color": "green"},
					{"text": "태양 펄스", "color": "orange"},
				],
				"solution": [
					{"kind": "active", "card_id": "elf_sun_priest", "from": Vector2i(2, 2), "active_id": "priest_sun_pulse", "t1": Vector2i(-1, -1), "t2": Vector2i(-1, -1)},
				],
				"demo": [
					{"cue": "token", "card_id": "elf_sun_priest", "from": Vector2i(2, 2), "text": "'태양의 사제'를 클릭해 선택합니다."},
					{"cue": "chip", "index": 1, "text": "우측에 나타나는 '태양 펄스' 버튼을 누르세요."},
				],
				"focus_move_cells": [Vector2i(2, 2)],
				"focus_cells": [Vector2i(2, 2)],
			},
		],
	},
	{
		"id": "tut_0_6_housing",
		"category": 0,
		"code": "0.7",
		"title": "0.7 수용과 수용 해제",
		"subtitle": "공존 규칙과 점령과의 구분",
		"prereq": "추천 선행: 0.3 기본 이동",
		"p1_race": "treelord_elf",
		"p2_race": "slaughter_orc",
		"goal": "'숲의 사제'를 아군 '숲의 사원'에 수용시킨 뒤, '수용 해제'로 다시 나오세요.",
		"hint": "1) '숲의 사제'를 왼쪽 초록색 '숲의 사원' 칸으로 드래그해 수용시키세요.\n2) 사원 칸을 클릭해 우측 '수용 해제' 버튼을 누르고 빈 칸을 선택하세요.",
		"summary": "수용은 같은 소유자의 유닛과 수용 가능 건물이 한 칸에 공존하는 규칙이며, 점령(칸 차지)과 다릅니다. 건물이 파괴되면 내부 유닛도 함께 파괴됩니다.",
		"steps": [
			{
				"title": "1단계: 수용하기",
				"goal": "'숲의 사제'를 초록색 '숲의 사원' 칸으로 이동해 수용시키세요.",
				"guide": "수용은 내 유닛이 내 수용 가능 건물 칸에 들어가는 것입니다.",
				"hint": "'숲의 사제'를 왼쪽 초록색 '숲의 사원' 칸으로 드래그하세요.",
				"actions": [
					{"text": "선택", "color": "green"},
					{"text": "수용", "color": "green"},
				],
				"solution": [
					{"kind": "move", "card_id": "elf_forest_priest", "from": Vector2i(3, 2), "to": Vector2i(3, 1)},
				],
				"demo": [
					{"cue": "cells", "cells": [Vector2i(3, 1)], "color": "green", "text": "'숲의 사제'를 왼쪽 '숲의 사원' 칸으로 드래그해 수용합니다."},
				],
				"focus_move_cells": [Vector2i(3, 1)],
				"focus_cells": [Vector2i(3, 1)],
			},
			{
				"title": "2단계: 수용 해제",
				"goal": "사원 칸을 클릭하고 '수용 해제' 액티브를 눌러 인접 빈 칸으로 나오세요.",
				"guide": "수용된 유닛이 밖으로 나오려면 '수용 해제'를 사용해야 합니다.",
				"hint": "사원 칸 클릭 → 우측 '수용 해제' 버튼 클릭 → 인접한 초록색 빈 칸 클릭!",
				"actions": [
					{"text": "사원 선택", "color": "green"},
					{"text": "수용 해제", "color": "green"},
					{"text": "빈 칸 클릭", "color": "green"},
				],
				"solution": [
					{"kind": "active", "card_id": "elf_forest_priest", "from": Vector2i(3, 1), "active_id": "unboard", "t1": Vector2i(3, 2), "t2": Vector2i(-1, -1)},
				],
				"demo": [
					{"cue": "token", "card_id": "elf_forest_priest", "from": Vector2i(3, 1), "text": "사원 칸을 클릭한 뒤 우측 '수용 해제' 버튼을 누릅니다."},
					{"cue": "cells", "cells": [Vector2i(3, 2)], "color": "green", "text": "오른쪽 초록색 빈 칸을 클릭해 밖으로 나옵니다."},
				],
				"focus_move_cells": [Vector2i(3, 2)],
				"focus_cells": [Vector2i(3, 2)],
			},
		],
	},
	{
		"id": "tut_0_7_promotion",
		"category": 0,
		"code": "0.8",
		"title": "0.8 프로모션",
		"subtitle": "맨 위 줄 영웅 소환",
		"prereq": "추천 선행: 0.3 기본 이동",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "맨 위 줄에 있는 '쌍날 전사'를 영웅으로 프로모션하세요.",
		"hint": "맨 위 줄 초록색 칸의 '쌍날 전사'를 클릭하고 우측 '영웅 프로모션' 버튼을 누르세요.",
		"summary": "비영웅 유닛이 건물이 없는 상대 진영 맨 위 줄에 있으면 게임당 1회 영웅으로 프로모션할 수 있습니다. 소환된 턴에는 소환 잠금으로 행동할 수 없지만 패시브는 즉시 적용됩니다.",
		"steps": [
			{
				"title": "영웅 프로모션 실행",
				"goal": "맨 위 줄의 쌍날 전사를 클릭한 뒤 오른쪽의 영웅 프로모션을 누르세요.",
				"guide": "",
				"hint": "",
				"actions": [],
				"solution": [
					{"kind": "active", "card_id": "orc_double_blade", "from": Vector2i(0, 1), "active_id": "promote", "t1": Vector2i(-1, -1), "t2": Vector2i(-1, -1)},
				],
				"demo": [
					{"cue": "token", "card_id": "orc_double_blade", "from": Vector2i(0, 1), "text": "맨 위 줄의 '쌍날 전사'를 클릭합니다."},
					{"cue": "chip", "index": 1, "text": "우측 '영웅 프로모션' 버튼을 눌러 영웅을 소환하세요."},
				],
				"focus_move_cells": [Vector2i(0, 1)],
				"focus_cells": [Vector2i(0, 1)],
			},
		],
	},
	{
		"id": "tut_0_8_dead_draw",
		"category": 0,
		"code": "0.9",
		"title": "0.9 데스드로우 (강제계가)",
		"subtitle": "15턴 이후 무행동 턴 종료와 계가 판정",
		"prereq": "추천 선행: 0.5 승리 규칙",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "15턴에서 아무 행동 없이 '턴 종료'를 눌러 강제계가를 신청하고 결과를 확인하세요.",
		"hint": "아무 카드나 유닛을 조작하지 말고 우측 '턴 종료' 버튼을 누른 뒤 확인창에서 '확인 (강제 계가 신청)'을 누르세요.",
		"summary": "일반 드로우와 달리 데드 드로우(강제계가)는 전체 15턴 이상에서 드로우 후 행동 없이 턴 종료를 누르면 신청되며, 상대의 마지막 턴 종료 시 소멸성 토큰(고기 등)을 제외한 점령칸 수로 승패를 판정합니다.",
		"steps": [
			{
				"title": "강제계가 신청 및 판정",
				"goal": "현재 15턴입니다. 아무 행동 없이 '턴 종료'를 눌러 강제계가를 신청하세요.",
				"guide": "전체 턴 15 이상에서 행동 없이 턴 종료 시 강제계가 확인창이 뜹니다.",
				"hint": "우측 '턴 종료' 버튼을 클릭하고 확인 대화상자에서 '확인 (강제 계가 신청)'을 선택하세요.",
				"actions": [
					{"text": "턴 종료", "color": "orange"},
					{"text": "계가 신청", "color": "orange"},
				],
				"solution": [
					{"kind": "end_turn_intent"},
					{"kind": "confirm_reckoning"},
				],
				"demo": [
					{"cue": "button", "which": "end_turn", "cursor": 0, "text": "우측 '턴 종료' 버튼을 누릅니다."},
					{"cue": "button", "which": "confirm", "cursor": 1, "text": "확인창에서 '확인 (강제 계가 신청)'을 누르세요."},
				],
				"focus_cells": [],
			},
		],
	},

	# =========================================================================
	# 1. 오크 (1.1 ~ 1.5)
	# =========================================================================
	{
		"id": "tut_1_1_orc_units",
		"category": 1,
		"code": "1.1",
		"title": "1.1 오크 기본 유닛의 사용법",
		"subtitle": "늑대 기수(기동)와 갈고리 투척자(그랩)",
		"prereq": "추천 선행: 0.3 기본 이동, 0.6 패시브/액티브",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "'늑대 기수'로 기동(+2)을 발동하고, '갈고리 투척자'의 그랩 액티브로 적을 끌어당기세요.",
		"hint": "1) '늑대 기수'를 앞칸으로 이동시키세요.\n2) '갈고리 투척자'를 클릭해 '그랩' 액티브로 같은 열의 적을 끌어당기세요.",
		"summary": "오크 기본 유닛은 모두 도살을 가지며, 늑대 기수는 이동 시 기동(+2), 갈고리 투척자는 같은 행/열 적을 끌어오는 그랩 액티브를 사용합니다.",
		"steps": [
			{
				"title": "1단계: 늑대 기수 이동 (기동+2)",
				"goal": "(3,0)의 '늑대 기수(0/3)'를 앞칸 (2,0)으로 이동해 공격력을 얻으세요.",
				"guide": "오크 기본 유닛(쌍날 전사·늑대 기수·갈고리 투척자)은 모두 전투 처치 시 '도살'을 발동합니다. 늑대 기수는 기본 ATK가 0이지만 이동 시 기동(+2)을 얻습니다.",
				"hint": "'늑대 기수'를 (2,0)으로 드래그하세요.",
				"solution": [
					{"kind": "move", "card_id": "orc_wolf_hunter", "from": Vector2i(3, 0), "to": Vector2i(2, 0)},
				],
				"demo": [
					{"cue": "token", "card_id": "orc_wolf_hunter", "from": Vector2i(3, 0), "cursor": 0, "text": "'늑대 기수'를 선택합니다."},
					{"cue": "cells", "cells": [Vector2i(2, 0)], "color": "green", "cursor": 0, "text": "앞 칸 (2,0)으로 이동하면 기동(+2)이 발동합니다."},
				],
				"focus_cells": [Vector2i(2, 0)],
			},
			{
				"title": "2단계: 갈고리 투척자 그랩",
				"goal": "(3,2)의 '갈고리 투척자'를 선택해 '그랩' 액티브로 (0,2)의 적을 끌어당기세요.",
				"guide": "궁수 '갈고리 투척자'는 이동과 공격 중 하나만 고르는 대신, 무비용 '그랩' 액티브로 같은 행·열의 비공존 적 유닛을 사이 빈 칸으로 당겨옵니다.",
				"hint": "(3,2) 클릭 → 우측 '그랩' 버튼 클릭 → (0,2) 적 클릭 → 사이 빈 칸 클릭!",
				"solution": [
					{"kind": "active", "card_id": "orc_hook_thrower", "from": Vector2i(3, 2), "active_id": "hook_grab", "t1": Vector2i(0, 2), "t2": Vector2i(2, 2), "t2_any": [Vector2i(2, 2), Vector2i(1, 2)]},
				],
				"demo": [
					{"cue": "token", "card_id": "orc_hook_thrower", "from": Vector2i(3, 2), "cursor": 0, "text": "갈고리 투척자를 누르고 '그랩' 버튼을 누릅니다."},
					{"cue": "cells", "cells": [Vector2i(0, 2)], "color": "red", "cursor": 0, "text": "끌어올 적 (0,2)를 누릅니다."},
					{"cue": "cells", "cells": [Vector2i(2, 2)], "color": "green", "cursor": 0, "text": "빈 칸 (2,2)를 누릅니다."},
				],
				"focus_cells": [Vector2i(3, 2), Vector2i(0, 2)],
			},
		],
	},
	{
		"id": "tut_1_2_orc_hero",
		"category": 1,
		"code": "1.2",
		"title": "1.2 오크 영웅 유닛 (갈고리 도살자)",
		"subtitle": "직접해체 오라 · 도살 · 그랩",
		"prereq": "추천 선행: 0.8 프로모션, 1.1 오크 기본 유닛",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "영웅 '갈고리 도살자'의 그랩 액티브로 멀리 있는 적 유닛을 끌어당기세요.",
		"hint": "(3,1)의 '갈고리 도살자'를 클릭하고 '그랩' 액티브를 사용해 (0,1)의 적을 (2,1)로 끌어당기세요.",
		"summary": "갈고리 도살자(3/6/0)는 모든 아군 유닛에게 '직접해체' 오라를 부여하고 도살 패시브와 무비용 그랩 액티브를 지닙니다.",
		"steps": [
			{
				"title": "갈고리 도살자 그랩 사용",
				"goal": "(3,1)의 '갈고리 도살자'로 '그랩' 액티브를 사용해 (0,1)의 적을 끌어당기세요.",
				"guide": "영웅은 프로모션으로만 소환되며(게임당 1회), 소환된 턴에는 행동할 수 없습니다. 현재 소환 잠금이 풀린 갈고리 도살자로 그랩을 사용해보세요.",
				"hint": "(3,1) 클릭 → '그랩' 버튼 → (0,1) 적 클릭 → 사이 빈 칸 (2,1) 또는 (1,1) 클릭!",
				"solution": [
					{"kind": "active", "card_id": "orc_hook_butcher", "from": Vector2i(3, 1), "active_id": "hook_grab", "t1": Vector2i(0, 1), "t2": Vector2i(2, 1), "t2_any": [Vector2i(2, 1), Vector2i(1, 1)]},
				],
				"demo": [
					{"cue": "token", "card_id": "orc_hook_butcher", "from": Vector2i(3, 1), "cursor": 0, "text": "영웅 '갈고리 도살자'를 선택하고 '그랩'을 누릅니다."},
					{"cue": "cells", "cells": [Vector2i(0, 1)], "color": "red", "cursor": 0, "text": "적 (0,1)을 클릭한 뒤 (2,1)로 당겨옵니다."},
				],
				"focus_cells": [Vector2i(3, 1), Vector2i(0, 1)],
			},
		],
	},
	{
		"id": "tut_1_3_slaughter_meat",
		"category": 1,
		"code": "1.3",
		"title": "1.3 도살과 고기",
		"subtitle": "전투 처치 시 고기 제물 소환",
		"prereq": "추천 선행: 0.4 전투와 점령",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "'쌍날 전사'로 적 '숲의 사제'를 전투 처치해 '고기'를 소환하세요.",
		"hint": "(2,1)의 '쌍날 전사(3/3)'를 바로 앞칸 (1,1)의 적 '숲의 사제(0/3)'에게 드래그해 공격하세요.",
		"summary": "도살 유닛이 전투 공격으로 적 유닛을 처치하면 빈 자리에 고기(0/3/0, 신선도 3)가 소환되며, 매 턴 종료 시 고기 HP가 1씩 감소합니다.",
		"steps": [
			{
				"title": "도살로 고기 소환",
				"goal": "(2,1)의 '쌍날 전사'로 (1,1)의 적 '숲의 사제'를 공격해 처치하세요.",
				"guide": "마법 피해나 덫 반격이 아닌 '전투 공격'으로 적 유닛을 처치해야 도살이 발동합니다. 생성된 고기는 석상 건물이며 푸줏간 해체의 재료가 됩니다.",
				"hint": "(2,1)의 '쌍날 전사'를 (1,1) 적에게 드래그해 공격하세요.",
				"solution": [
					{"kind": "attack", "card_id": "orc_double_blade", "from": Vector2i(2, 1), "to": Vector2i(1, 1)},
				],
				"demo": [
					{"cue": "token", "card_id": "orc_double_blade", "from": Vector2i(2, 1), "cursor": 0, "text": "'쌍날 전사'로 앞칸 적을 공격해 고기를 소환합니다."},
					{"cue": "cells", "cells": [Vector2i(1, 1)], "color": "red", "cursor": 0, "text": "적 '숲의 사제' 칸으로 드래그해 공격하세요."},
				],
				"focus_cells": [Vector2i(1, 1)],
			},
		],
	},
	{
		"id": "tut_1_4_dismantle",
		"category": 1,
		"code": "1.4",
		"title": "1.4 해체와 직접해체",
		"subtitle": "푸줏간 해체 vs 영웅 오라 직접해체",
		"prereq": "추천 선행: 1.3 도살과 고기",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "건물 '늑대 푸줏간'의 해체와, 아군 유닛의 직접해체를 각각 실행해 차이를 확인하세요.",
		"hint": "1) '늑대 푸줏간' 클릭 → '해체' → 고기 선택 → '쌍날 전사' 선택.\n2) '갈고리 도살자' 오라를 받은 '늑대 기수' 클릭 → '직접해체' → 직선상 고기 선택.",
		"summary": "해체는 푸줏간 건물이 고기를 소모해 아군 1장의 ATK 또는 최대HP를 올리고(턴 제한 없음), 직접해체는 갈고리 도살자 오라를 받은 유닛이 공격 사거리 내 고기를 직접 먹어 ATK와 최대HP를 동시에 올립니다(유닛당 턴 1회).",
		"steps": [
			{
				"title": "1단계: 푸줏간 '해체'",
				"goal": "(3,0)의 '늑대 푸줏간'을 선택해 '해체' 액티브로 고기를 소모하고 (2,1) '쌍날 전사'의 ATK를 올리세요.",
				"guide": "해체는 푸줏간 건물이 실행 주체이며 거리 제한 없이 아군 고기 1장을 제물로 포만감이 없는 아군 유닛 1장의 능력치를 올립니다.",
				"hint": "(3,0) '늑대 푸줏간' 클릭 → '해체' 버튼 → (1,1) 고기 클릭 → (2,1) '쌍날 전사' 클릭!",
				"solution": [
					{"kind": "active", "card_id": "orc_wolf_butcher", "from": Vector2i(3, 0), "active_id": "dismantle", "t1": Vector2i(1, 1), "t2": Vector2i(2, 1)},
				],
				"demo": [
					{"cue": "token", "card_id": "orc_wolf_butcher", "from": Vector2i(3, 0), "cursor": 0, "text": "'늑대 푸줏간'을 누르고 '해체'를 선택합니다."},
					{"cue": "cells", "cells": [Vector2i(1, 1)], "color": "green", "cursor": 0, "text": "고기 (1,1)을 먼저 선택합니다."},
					{"cue": "cells", "cells": [Vector2i(2, 1)], "color": "green", "cursor": 0, "text": "강화할 '쌍날 전사' (2,1)을 선택합니다."},
				],
				"focus_cells": [Vector2i(3, 0), Vector2i(1, 1), Vector2i(2, 1)],
			},
			{
				"title": "2단계: 유닛 '직접해체'",
				"goal": "(2,3)의 '늑대 기수'를 선택해 '직접해체' 액티브로 앞칸 (1,3)의 고기를 직접 해체하세요.",
				"guide": "직접해체는 아군 필드에 '갈고리 도살자'가 있을 때 아군 유닛이 직접 실행합니다. 공격 방향 직선상의 고기만 대상으로 삼으며 ATK와 최대HP가 함께 오릅니다.",
				"hint": "(2,3) '늑대 기수' 클릭 → '직접해체' 버튼 → (1,3) 고기 클릭!",
				"solution": [
					{"kind": "active", "card_id": "orc_wolf_hunter", "from": Vector2i(2, 3), "active_id": "direct_dismantle", "t1": Vector2i(1, 3), "t2": Vector2i(-1, -1)},
				],
				"demo": [
					{"cue": "token", "card_id": "orc_wolf_hunter", "from": Vector2i(2, 3), "cursor": 0, "text": "'늑대 기수'를 누르고 '직접해체'를 선택합니다."},
					{"cue": "cells", "cells": [Vector2i(1, 3)], "color": "green", "cursor": 0, "text": "앞칸 (1,3)의 고기를 선택해 직접 해체하세요."},
				],
				"focus_cells": [Vector2i(2, 3), Vector2i(1, 3)],
			},
		],
	},
	{
		"id": "tut_1_5_orc_magic",
		"category": 1,
		"code": "1.5",
		"title": "1.5 오크 마법카드",
		"subtitle": "부상 적 처형 마법 '내장 손질'",
		"prereq": "추천 선행: 0.1 배치와 드로우",
		"p1_race": "slaughter_orc",
		"p2_race": "treelord_elf",
		"goal": "손패의 '내장 손질' 마법을 체력이 깎인 적 유닛에게 사용해 파괴하세요.",
		"hint": "하단 손패의 '내장 손질'을 체력이 깎인 (1,1) 적 '숲의 사제(HP 2/3)' 칸으로 드래그하세요.",
		"summary": "오크의 '내장 손질'은 체력이 깎인(부상) 적 유닛만 지정해 즉시 파괴합니다. (이외에 '뼈와 살', 소환 마법 '덫'이 있습니다)",
		"steps": [
			{
				"title": "내장 손질 시전",
				"goal": "손패의 '내장 손질' 마법을 부상 입은 적 유닛 (1,1)에 사용하세요.",
				"guide": "'내장 손질'은 최대 체력보다 현재 체력이 낮은 적 유닛만 대상으로 지정할 수 있습니다. (체력이 가득 찬 적에게는 사용 불가)",
				"hint": "손패의 '내장 손질'을 (1,1)의 부상 적에게 드래그하세요.",
				"solution": [
					{"kind": "play", "card_id": "orc_gutting", "hand_index": 0, "to": Vector2i(1, 1)},
				],
				"demo": [
					{"cue": "hand", "card_id": "orc_gutting", "hand_index": 0, "cursor": 0, "text": "손패의 '내장 손질' 마법을 잡습니다."},
					{"cue": "cells", "cells": [Vector2i(1, 1)], "color": "red", "cursor": 0, "text": "부상 입은 적 (1,1) 칸에 사용해 처형하세요."},
				],
				"focus_cells": [Vector2i(1, 1)],
			},
		],
	},

	# =========================================================================
	# 2. 엘프 (2.1 ~ 2.6)
	# =========================================================================
	{
		"id": "tut_2_1_elf_units",
		"category": 2,
		"code": "2.1",
		"title": "2.1 엘프 기본 유닛의 사용법",
		"subtitle": "수용 상태에서도 액티브 사용 가능",
		"prereq": "추천 선행: 0.7 수용과 수용 해제",
		"p1_race": "treelord_elf",
		"p2_race": "slaughter_orc",
		"goal": "'숲의 사제'를 아군 '바람 사원'에 수용시킨 뒤, 수용 상태에서 '씨앗 심기' 액티브를 사용하세요.",
		"hint": "1) '숲의 사제'를 '바람 사원' 칸으로 드래그해 수용시키세요.\n2) 수용된 칸을 클릭해 '씨앗 심기' 버튼으로 인접 빈 칸에 나무를 심으세요.",
		"summary": "엘프 사제(마법사)는 방어력을 무시하는 효과 피해를 입히며, 아군 건물에 수용된 상태에서도 액티브 능력을 사용할 수 있습니다.",
		"steps": [
			{
				"title": "1단계: 사원에 수용 (복습)",
				"goal": "(3,2)의 '숲의 사제'를 (3,1)의 아군 '바람 사원' 칸으로 이동해 수용시키세요.",
				"guide": "수용은 내 유닛이 내 수용 가능 건물(사원·기지·2~3단계 나무)과 한 칸에 공존하는 상태입니다. 바람 사원 덕분에 이동 후에도 행동력이 남아 액티브를 쓸 수 있습니다.",
				"hint": "'숲의 사제'를 왼쪽 (3,1) '바람 사원' 칸으로 드래그하세요.",
				"solution": [
					{"kind": "move", "card_id": "elf_forest_priest", "from": Vector2i(3, 2), "to": Vector2i(3, 1)},
				],
				"demo": [
					{"cue": "token", "card_id": "elf_forest_priest", "from": Vector2i(3, 2), "cursor": 0, "text": "'숲의 사제'를 선택합니다."},
					{"cue": "cells", "cells": [Vector2i(3, 1)], "color": "green", "cursor": 0, "text": "왼쪽 '바람 사원' (3,1) 칸으로 드래그해 수용합니다."},
				],
				"focus_cells": [Vector2i(3, 1)],
			},
			{
				"title": "2단계: 수용 중 액티브 사용",
				"goal": "수용된 (3,1) 칸을 선택해 '씨앗 심기' 액티브로 인접 빈 칸에 나무(씨앗)를 소환하세요.",
				"guide": "수용 중에도 유닛의 액티브는 정상 작동합니다! '씨앗 심기'는 행동력 1을 소모해 8방향 빈 칸에 1단계 나무(씨앗)를 소환합니다.",
				"hint": "(3,1) 클릭 → '씨앗 심기' 버튼 클릭 → 주변 초록색 빈 칸 클릭!",
				"solution": [
					{"kind": "active", "card_id": "elf_forest_priest", "from": Vector2i(3, 1), "active_id": "priest_plant_seed", "t1": Vector2i(2, 1), "t2": Vector2i(-1, -1)},
				],
				"demo": [
					{"cue": "token", "card_id": "elf_forest_priest", "from": Vector2i(3, 1), "cursor": 0, "text": "수용된 사원 칸을 누르고 '씨앗 심기'를 선택합니다."},
					{"cue": "cells", "cells": [Vector2i(2, 1)], "color": "green", "cursor": 0, "text": "앞쪽 빈 칸 (2,1)에 씨앗을 심습니다."},
				],
				"focus_cells": [Vector2i(2, 1)],
			},
		],
	},
	{
		"id": "tut_2_2_elf_hero",
		"category": 2,
		"code": "2.2",
		"title": "2.2 엘프 영웅 유닛 (엔트로드)",
		"subtitle": "고목 일괄 변환 '움직여라'",
		"prereq": "추천 선행: 0.8 프로모션, 2.4 나무의 성장",
		"p1_race": "treelord_elf",
		"p2_race": "slaughter_orc",
		"goal": "'엔트로드'의 '움직여라' 액티브로 같은 열의 3단계 고목 나무를 '엔트'로 변환하세요.",
		"hint": "(3,1)의 '엔트로드'를 클릭하고 '움직여라' 액티브 버튼을 누른 뒤, 고목이 있는 1열(또는 2열)을 선택하세요.",
		"summary": "엔트로드(0/5/0)는 매 아군 턴 시작 시 같은 행 빈 칸에 씨앗을 심고, '움직여라' 액티브로 지정한 열의 미수용 고목(3단계)을 모두 귀환 효과를 가진 '엔트' 유닛으로 변환합니다.",
		"steps": [
			{
				"title": "움직여라 액티브 발동",
				"goal": "(3,1)의 '엔트로드'로 '움직여라'를 사용해 (1,1)의 3단계 고목을 '엔트'로 바꾸세요.",
				"guide": "엔트로드는 매 턴 시작 시 자신의 행 빈 칸에 씨앗을 심습니다. '움직여라'는 행동력 1을 소모해 지정한 열의 미수용 3단계 고목을 모두 엔트로 바꿉니다.",
				"hint": "(3,1) '엔트로드' 클릭 → '움직여라' 버튼 클릭 → 고목이 있는 (1,1) 칸 클릭!",
				"solution": [
					{"kind": "active", "card_id": "elf_entlord", "from": Vector2i(3, 1), "active_id": "entwine_column", "t1": Vector2i(1, 1), "t2": Vector2i(-1, -1)},
				],
				"demo": [
					{"cue": "token", "card_id": "elf_entlord", "from": Vector2i(3, 1), "cursor": 0, "text": "'엔트로드'를 선택하고 '움직여라'를 누릅니다."},
					{"cue": "cells", "cells": [Vector2i(1, 1)], "color": "green", "cursor": 0, "text": "고목이 있는 (1,1) 열을 선택해 엔트로 변환합니다."},
				],
				"focus_cells": [Vector2i(3, 1), Vector2i(1, 1)],
			},
		],
	},
	{
		"id": "tut_2_3_return",
		"category": 2,
		"code": "2.3",
		"title": "2.3 귀환과 귀환 부여",
		"subtitle": "아군 귀환 vs 적군 귀환 부여",
		"prereq": "추천 선행: 2.1 엘프 기본 유닛",
		"p1_race": "treelord_elf",
		"p2_race": "slaughter_orc",
		"goal": "아군 유닛의 '귀환'과 적 유닛에게 거는 '귀환 부여'를 각각 직접 실행해 차이를 확인하세요.",
		"hint": "1) 귀환을 가진 아군 '엔트'로 앞칸의 적 '덫'을 공격해 내 자리에 아군 나무가 소환되는지 보세요.\n2) '숲의 사원'의 '귀환 부여' 액티브를 적 '쌍날 전사'에게 건 뒤 '태양의 사제'로 처치하세요.",
		"summary": "아군 귀환은 아군 유닛이 파괴될 때 그 자리에 내 나무(씨앗)가 소환되고, 적 귀환 부여는 숲의 사원 액티브로 적에게 표식을 걸어 그 적이 파괴될 때 적 자리에 내 나무(씨앗)를 소환합니다.",
		"steps": [
			{
				"title": "1단계: 아군 귀환 확인",
				"goal": "(2,0)의 아군 '엔트(귀환 보유)'로 앞칸 (1,0)의 적 '덫'을 공격해 아군 귀환을 발동하세요.",
				"guide": "'귀환' 효과가 있는 아군이 파괴되면 빈 자리에 내 나무(씨앗)가 소환됩니다. 덫의 반격으로 엔트가 파괴될 때 내 자리에 나무가 자라는 것을 확인하세요.",
				"hint": "(2,0)의 '엔트'를 앞칸 (1,0)의 적 '덫'으로 드래그해 공격하세요.",
				"solution": [
					{"kind": "attack", "card_name": "엔트", "from": Vector2i(2, 0), "to": Vector2i(1, 0)},
				],
				"demo": [
					{"cue": "token", "card_id": "", "from": Vector2i(2, 0), "cursor": 0, "text": "'엔트'로 앞칸 적 '덫'을 공격합니다."},
					{"cue": "cells", "cells": [Vector2i(1, 0)], "color": "red", "cursor": 0, "text": "덫 반격으로 파괴되면 내 자리에 아군 나무가 자랍니다."},
				],
				"focus_cells": [Vector2i(1, 0)],
			},
			{
				"title": "2단계: 적에게 귀환 부여 후 처치",
				"goal": "(3,2) '숲의 사원'의 '귀환 부여' 액티브를 (1,3) 적 '쌍날 전사(HP 1)'에 건 뒤, (2,3) '태양의 사제'로 처치하세요.",
				"guide": "이번에는 적에게 귀환을 부여해 봅니다! '숲의 사원' 액티브로 적에게 귀환을 걸고 처치하면 적 자리에 내 씨앗 나무가 소환됩니다.",
				"hint": "1) (3,2) '숲의 사원' 클릭 → '귀환 부여' → (1,3) 적 클릭.\n2) (2,3) '태양의 사제'를 (1,3) 적에게 드래그해 공격!",
				"solution": [
					{"kind": "active", "card_id": "elf_forest_temple", "from": Vector2i(3, 2), "active_id": "temple_enemy_return_grant", "t1": Vector2i(1, 3), "t2": Vector2i(-1, -1)},
					{"kind": "attack", "card_id": "elf_sun_priest", "from": Vector2i(2, 3), "to": Vector2i(1, 3)},
				],
				"demo": [
					{"cue": "token", "card_id": "elf_forest_temple", "from": Vector2i(3, 2), "cursor": 0, "text": "'숲의 사원'을 누르고 '귀환 부여'를 선택합니다."},
					{"cue": "cells", "cells": [Vector2i(1, 3)], "color": "red", "cursor": 0, "text": "적 '쌍날 전사' (1,3)에게 귀환을 부여합니다."},
					{"cue": "token", "card_id": "elf_sun_priest", "from": Vector2i(2, 3), "cursor": 1, "text": "'태양의 사제'로 (1,3) 적을 처치하세요."},
				],
				"focus_cells": [Vector2i(3, 2), Vector2i(1, 3)],
			},
		],
	},
	{
		"id": "tut_2_4_tree_growth",
		"category": 2,
		"code": "2.4",
		"title": "2.4 나무의 성장",
		"subtitle": "씨앗(1) → 묘목(2) → 고목(3)",
		"prereq": "추천 선행: 2.1 엘프 기본 유닛",
		"p1_race": "treelord_elf",
		"p2_race": "slaughter_orc",
		"goal": "턴 종료를 2회 진행해 '나무(씨앗)'가 묘목을 거쳐 3단계 고목(3/3/0)으로 성장하는 과정을 확인하세요.",
		"hint": "우측 '턴 종료' 버튼을 누르면 내 턴이 돌아올 때마다 나무가 1단계씩 자동 성장합니다.",
		"summary": "나무는 소유자 턴 시작마다 씨앗(0/1/0, 수용 불가) → 묘목(0/2/0, 수용 가능) → 고목(3/3/0, 수용 가능)으로 자동 성장합니다.",
		"steps": [
			{
				"title": "1단계: 씨앗 → 묘목 성장",
				"goal": "우측 '턴 종료' 버튼을 눌러 (2,1)의 '나무(씨앗)'가 2단계 '나무(묘목)'로 자라는 것을 확인하세요.",
				"guide": "나무는 내 턴이 시작될 때마다 1단계씩 자랍니다. 1단계 씨앗(0/1/0)은 수용이 불가능하지만, 2단계 묘목(0/2/0)부터 유닛을 수용할 수 있습니다.",
				"hint": "우측 '턴 종료' 버튼을 클릭하세요.",
				"solution": [
					{"kind": "end_turn"},
				],
				"demo": [
					{"cue": "button", "which": "end_turn", "cursor": 0, "text": "우측 '턴 종료' 버튼을 눌러 묘목으로 성장시킵니다."},
				],
				"focus_cells": [Vector2i(2, 1)],
			},
			{
				"title": "2단계: 묘목 → 고목 성장",
				"goal": "한 번 더 '턴 종료' 버튼을 눌러 '나무(묘목)'가 3단계 고목(3/3/0)으로 완성되는 것을 확인하세요.",
				"guide": "3단계 고목이 되면 ATK 3 / HP 3을 갖추며 엔트로드를 통해 엔트로 변환할 수도 있습니다.",
				"hint": "우측 '턴 종료' 버튼을 한 번 더 클릭하세요.",
				"solution": [
					{"kind": "end_turn"},
				],
				"demo": [
					{"cue": "button", "which": "end_turn", "cursor": 0, "text": "한 번 더 '턴 종료'를 눌러 고목으로 성장시킵니다."},
				],
				"focus_cells": [Vector2i(2, 1)],
			},
		],
	},
	{
		"id": "tut_2_5_elf_building",
		"category": 2,
		"code": "2.5",
		"title": "2.5 엘프 건물 카드 사용법",
		"subtitle": "태양 사원 배치와 턴 시작 광선",
		"prereq": "추천 선행: 0.1 배치와 드로우",
		"p1_race": "treelord_elf",
		"p2_race": "slaughter_orc",
		"goal": "손패의 건물 카드 '태양 사원'을 내 1행 빈 칸에 배치하세요.",
		"hint": "하단 손패의 '태양 사원(3/4/0)'을 맨 아래 줄(내 1행) 초록색 빈 칸으로 드래그하세요.",
		"summary": "엘프 사원 건물은 내 1행에만 배치할 수 있으며 모두 아군 유닛 '수용'이 가능합니다. 태양 사원은 턴 시작 시 행·열에 광선을 발사합니다.",
		"steps": [
			{
				"title": "태양 사원 배치",
				"goal": "손패의 '태양 사원'을 맨 아래 줄(내 1행) 빈 칸에 배치하세요.",
				"guide": "건물 카드는 유닛과 달리 배치 즉시 기본 이동/공격이 없는 석상이 많지만(사원 3종), 아군 유닛을 수용하고 강력한 오라나 턴 시작 효과를 제공합니다.",
				"hint": "손패의 '태양 사원'을 맨 아래 줄 빈 칸으로 드래그하세요.",
				"solution": [
					{"kind": "play", "card_id": "elf_sun_temple", "hand_index": 0, "to": Vector2i(3, 0)},
				],
				"demo": [
					{"cue": "hand", "card_id": "elf_sun_temple", "hand_index": 0, "cursor": 0, "text": "손패의 '태양 사원'을 잡습니다."},
					{"cue": "cells", "cells": [Vector2i(3, 0)], "color": "green", "cursor": 0, "text": "맨 아래 줄 (3,0) 빈 칸에 배치하세요."},
				],
				"focus_cells": [Vector2i(3, 0)],
			},
		],
	},
	{
		"id": "tut_2_6_elf_magic",
		"category": 2,
		"code": "2.6",
		"title": "2.6 엘프 마법카드",
		"subtitle": "행 전체 씨앗 소환 '녹지화'",
		"prereq": "추천 선행: 2.4 나무의 성장",
		"p1_race": "treelord_elf",
		"p2_race": "slaughter_orc",
		"goal": "아군이 있고 적 카드가 없는 행의 빈 칸에 '녹지화' 마법을 사용하세요.",
		"hint": "손패의 '녹지화' 마법을 아군 '숲의 사제'가 있는 2행(세 번째 줄)의 초록색 빈 칸으로 드래그하세요.",
		"summary": "'녹지화'는 아군이 있고 적이 없는 행의 모든 빈 칸에 나무(씨앗)를 소환합니다. (이외에 지속 피해 마법 '천둥', 전체 1 피해/회복 '태양풍'이 있습니다)",
		"steps": [
			{
				"title": "녹지화 시전",
				"goal": "아군 '숲의 사제'가 있고 적이 없는 2행의 빈 칸에 '녹지화'를 시전하세요.",
				"guide": "소환 마법 '녹지화'는 아군 카드가 있고 적 카드가 하나도 없는 행에만 시전할 수 있으며, 그 행의 모든 빈 칸을 씨앗 나무로 채웁니다.",
				"hint": "손패의 '녹지화'를 2행의 초록색 빈 칸으로 드래그하세요.",
				"solution": [
					{"kind": "play", "card_id": "elf_greening", "hand_index": 0, "to": Vector2i(2, 1)},
				],
				"demo": [
					{"cue": "hand", "card_id": "elf_greening", "hand_index": 0, "cursor": 0, "text": "손패의 '녹지화' 마법을 잡습니다."},
					{"cue": "cells", "cells": [Vector2i(2, 1)], "color": "green", "cursor": 0, "text": "아군 사제가 있는 줄의 (2,1) 빈 칸에 시전하세요."},
				],
				"focus_cells": [Vector2i(2, 1)],
			},
		],
	},

	# =========================================================================
	# 3. 드워프 (3.1 ~ 3.5)
	# =========================================================================
	{
		"id": "tut_3_1_dwarf_speed_track",
		"category": 3,
		"code": "3.1",
		"title": "3.1 속도와 노선",
		"subtitle": "열차의 이동 거리와 세로/가로 선로 전환",
		"prereq": "",
		"p1_race": "rail_dwarf",
		"p2_race": "slaughter_orc",
		"goal": "'급행 열차(속력 2)'로 세로 2칸을 이동한 뒤, '선로 전환' 액티브로 노선을 가로로 바꾸세요.",
		"hint": "1) (3,1) '급행 열차'를 클릭해 세로 2칸 앞 (1,1)으로 이동하세요.\n2) 우측 '선로 전환' 버튼을 눌러 노선을 가로로 전환하세요.",
		"summary": "열차는 현재 노선(기본 세로) 방향으로 1~속력 칸만큼 경로 막힘 없이 이동하며, '선로 전환' 액티브(비용 없음, 턴당 1회)로 세로↔가로를 바꿉니다.",
		"steps": [
			{
				"title": "1단계: 속력 2 이동",
				"goal": "(3,1)의 '급행 열차(속력 2)'를 세로 노선을 따라 2칸 앞 (1,1)로 이동하세요.",
				"guide": "처음 오셨다면: 아래쪽이 내 진영이며, 열차를 드래그하거나 클릭해 이동할 수 있습니다. 열차는 현재 노선(세로) 방향으로 '속력'만큼 이동합니다.",
				"hint": "(3,1) '급행 열차'를 2칸 위 (1,1) 칸으로 드래그하세요.",
				"solution": [
					{"kind": "move", "card_id": "dwarf_express_train", "from": Vector2i(3, 1), "to": Vector2i(1, 1)},
				],
				"demo": [
					{"cue": "token", "card_id": "dwarf_express_train", "from": Vector2i(3, 1), "cursor": 0, "text": "'급행 열차'를 선택합니다."},
					{"cue": "cells", "cells": [Vector2i(1, 1)], "color": "green", "cursor": 0, "text": "세로로 2칸 위 (1,1)로 이동하세요."},
				],
				"focus_cells": [Vector2i(1, 1)],
			},
			{
				"title": "2단계: 선로 전환 (노선 변경)",
				"goal": "(1,1)의 '급행 열차'를 선택하고 '선로 전환' 액티브로 노선을 가로로 바꾸세요.",
				"guide": "세로 노선에서는 좌우로 이동·공격할 수 없습니다. '선로 전환' 액티브는 이동 기회를 소모하지 않고 노선을 세로↔가로로 전환합니다.",
				"hint": "(1,1) 열차를 클릭한 뒤 우측 '선로 전환' 버튼을 누르세요.",
				"solution": [
					{"kind": "active", "card_id": "dwarf_express_train", "from": Vector2i(1, 1), "active_id": "switch_track", "t1": Vector2i(-1, -1), "t2": Vector2i(-1, -1)},
				],
				"demo": [
					{"cue": "token", "card_id": "dwarf_express_train", "from": Vector2i(1, 1), "cursor": 0, "text": "(1,1) 열차를 누르고 우측 '선로 전환' 버튼을 누르세요."},
				],
				"focus_cells": [Vector2i(1, 1)],
			},
		],
	},
	{
		"id": "tut_3_2_dwarf_units",
		"category": 3,
		"code": "3.2",
		"title": "3.2 드워프 기본 유닛의 사용법",
		"subtitle": "철거 열차의 노선 이동과 건물 파괴(잔해)",
		"prereq": "추천 선행: 3.1 속도와 노선",
		"p1_race": "rail_dwarf",
		"p2_race": "slaughter_orc",
		"goal": "'철거 열차'를 세로 노선으로 전진시킨 뒤, 앞칸의 적 '늑대 푸줏간'을 파괴해 잔해를 생성하세요.",
		"hint": "1) (3,1) '철거 열차'를 앞칸 (2,1)로 이동하세요.\n2) 앞칸 (1,1)의 적 '늑대 푸줏간'을 공격해 파괴하세요.",
		"summary": "드워프 열차 3종(장갑·철거·급행)은 모두 '철거+n'을 가져 건물 공격 시 추가 피해를 주고, 전투로 건물을 파괴하면 그 자리에 '잔해(0/1)'를 생성합니다.",
		"steps": [
			{
				"title": "1단계: 세로 노선 전진",
				"goal": "(3,1)의 '철거 열차(속력 1, 철거+3)'를 앞칸 (2,1)로 이동하세요.",
				"guide": "장갑 열차(매턴 HP+1), 철거 열차(철거+3, 건물 파괴 시 이동+1), 급행 열차(속력 2)는 모두 노선 방향으로만 이동·공격합니다.",
				"hint": "(3,1) '철거 열차'를 앞칸 (2,1)로 드래그하세요.",
				"solution": [
					{"kind": "move", "card_id": "dwarf_demolition_train", "from": Vector2i(3, 1), "to": Vector2i(2, 1)},
				],
				"demo": [
					{"cue": "token", "card_id": "dwarf_demolition_train", "from": Vector2i(3, 1), "cursor": 0, "text": "'철거 열차'를 선택합니다."},
					{"cue": "cells", "cells": [Vector2i(2, 1)], "color": "green", "cursor": 0, "text": "앞칸 (2,1)로 전진하세요."},
				],
				"focus_cells": [Vector2i(2, 1)],
			},
			{
				"title": "2단계: 적 건물 철거 파괴",
				"goal": "(2,1) '철거 열차'로 앞칸 (1,1)의 적 '늑대 푸줏간(0/3)'을 공격해 파괴하세요.",
				"guide": "철거 열차의 기본 ATK는 1이지만 건물 공격 시 '철거+3'이 더해져 4 피해를 줍니다. 건물을 전투 파괴하면 그 자리에 아군 '잔해'가 생성됩니다.",
				"hint": "(2,1) '철거 열차'를 앞칸 (1,1)의 적 건물로 드래그해 공격하세요.",
				"solution": [
					{"kind": "attack", "card_id": "dwarf_demolition_train", "from": Vector2i(2, 1), "to": Vector2i(1, 1)},
				],
				"demo": [
					{"cue": "token", "card_id": "dwarf_demolition_train", "from": Vector2i(2, 1), "cursor": 0, "text": "'철거 열차'로 적 건물을 공격합니다."},
					{"cue": "cells", "cells": [Vector2i(1, 1)], "color": "red", "cursor": 0, "text": "(1,1) 적 건물을 철거해 잔해를 생성하세요."},
				],
				"focus_cells": [Vector2i(1, 1)],
			},
		],
	},
	{
		"id": "tut_3_3_dwarf_hero",
		"category": 3,
		"code": "3.3",
		"title": "3.3 드워프 영웅 유닛 (폭주 열차)",
		"subtitle": "경로 장애물을 미는 '논스톱'",
		"prereq": "추천 선행: 0.8 프로모션, 3.1 속도와 노선",
		"p1_race": "rail_dwarf",
		"p2_race": "slaughter_orc",
		"goal": "영웅 '폭주 열차'의 '논스톱' 액티브를 사용해 경로 위의 적 장애물을 파괴하며 전진하세요.",
		"hint": "(3,1)의 '폭주 열차'를 클릭하고 '논스톱' 버튼을 누른 뒤 (0,1) 빈 칸을 선택하세요.",
		"summary": "폭주 열차(2/5/3)는 매 아군 턴 시작 시 모든 아군 열차의 속력을 +1하며, '논스톱' 액티브로 경로 상의 장애물을 파괴해 잔해로 만들고 빈 칸으로 돌진합니다.",
		"steps": [
			{
				"title": "논스톱 돌진",
				"goal": "(3,1)의 '폭주 열차(속력 3)'로 '논스톱' 액티브를 사용해 (0,1)까지 돌진하세요.",
				"guide": "일반 이동은 장애물에 막히지만 '논스톱'은 노선 방향 1~속력 내의 빈 칸을 지정하면 중간 장애물을 모두 제물 파괴해 잔해로 만들고 통과합니다.",
				"hint": "(3,1) 클릭 → '논스톱' 버튼 클릭 → (0,1) 빈 칸 클릭!",
				"solution": [
					{"kind": "active", "card_id": "dwarf_runaway_train", "from": Vector2i(3, 1), "active_id": "nonstop_ram", "t1": Vector2i(0, 1), "t2": Vector2i(-1, -1)},
				],
				"demo": [
					{"cue": "token", "card_id": "dwarf_runaway_train", "from": Vector2i(3, 1), "cursor": 0, "text": "'폭주 열차'를 누르고 '논스톱'을 선택합니다."},
					{"cue": "cells", "cells": [Vector2i(0, 1)], "color": "green", "cursor": 0, "text": "(0,1) 빈 칸을 눌러 장애물을 돌파하세요."},
				],
				"focus_cells": [Vector2i(3, 1), Vector2i(0, 1)],
			},
		],
	},
	{
		"id": "tut_3_4_dwarf_building",
		"category": 3,
		"code": "3.4",
		"title": "3.4 드워프 건물 카드 사용법",
		"subtitle": "기지 배치와 잔해 활용 액티브",
		"prereq": "추천 선행: 3.2 드워프 기본 유닛",
		"p1_race": "rail_dwarf",
		"p2_race": "slaughter_orc",
		"goal": "'정비기지'를 내 1행에 배치하고, 필드의 '잔해'를 소모해 아군 열차에 DEF +3을 부여하세요.",
		"hint": "1) 손패의 '정비기지'를 맨 아래 줄 빈 칸에 배치하세요.\n2) '정비기지' 클릭 → '정비(DEF+3)' 액티브 → 잔해 선택 → '장갑 열차' 선택.",
		"summary": "드워프 기지 3종(차량·정비·급유기지)은 모두 유닛을 수용할 수 있으며, 필드의 아군 '잔해'를 제물로 소모해 열차 소환·방어력+3·행동력+1 액티브를 발동합니다.",
		"steps": [
			{
				"title": "1단계: 정비기지 배치",
				"goal": "손패의 '정비기지'를 맨 아래 줄(내 1행) 빈 칸에 배치하세요.",
				"guide": "정비기지는 가로 노선 아군 열차에 DEF+1 오라를 주고, 필드의 잔해를 소비해 아군 열차에 영구 DEF+3을 부여할 수 있습니다.",
				"hint": "손패의 '정비기지'를 (3,0) 등 맨 아래 줄 빈 칸으로 드래그하세요.",
				"solution": [
					{"kind": "play", "card_id": "dwarf_maintenance_base", "hand_index": 0, "to": Vector2i(3, 0)},
				],
				"demo": [
					{"cue": "hand", "card_id": "dwarf_maintenance_base", "hand_index": 0, "cursor": 0, "text": "손패의 '정비기지'를 잡습니다."},
					{"cue": "cells", "cells": [Vector2i(3, 0)], "color": "green", "cursor": 0, "text": "(3,0) 빈 칸에 배치하세요."},
				],
				"focus_cells": [Vector2i(3, 0)],
			},
			{
				"title": "2단계: 잔해 소모 액티브",
				"goal": "배치한 '정비기지'의 액티브를 사용해 (1,1)의 잔해를 소모하고 (3,1) '장갑 열차'에 DEF +3을 부여하세요.",
				"guide": "드워프 기지 액티브는 필드 어디에 있는 아군 '잔해'든 제물로 사용할 수 있습니다.",
				"hint": "'정비기지' 클릭 → '정비' 버튼 → (1,1) 잔해 클릭 → (3,1) '장갑 열차' 클릭!",
				"solution": [
					{"kind": "active", "card_id": "dwarf_maintenance_base", "from": Vector2i(3, 0), "active_id": "maintenance_buff", "t1": Vector2i(1, 1), "t2": Vector2i(3, 1)},
				],
				"demo": [
					{"cue": "token", "card_id": "dwarf_maintenance_base", "from": Vector2i(3, 0), "cursor": 0, "text": "(3,0) '정비기지'를 누르고 '정비'를 선택합니다."},
					{"cue": "cells", "cells": [Vector2i(1, 1)], "color": "green", "cursor": 0, "text": "(1,1) 잔해를 먼저 선택합니다."},
					{"cue": "cells", "cells": [Vector2i(3, 1)], "color": "green", "cursor": 0, "text": "(3,1) '장갑 열차'에 DEF+3을 부여하세요."},
				],
				"focus_cells": [Vector2i(1, 1), Vector2i(3, 1)],
			},
		],
	},
	{
		"id": "tut_3_5_dwarf_magic",
		"category": 3,
		"code": "3.5",
		"title": "3.5 드워프 마법카드",
		"subtitle": "적 건물 즉시 파괴 '철거'",
		"prereq": "추천 선행: 0.1 배치와 드로우",
		"p1_race": "rail_dwarf",
		"p2_race": "slaughter_orc",
		"goal": "손패의 '철거' 마법을 사용해 적 건물 '오크 푸줏간'을 파괴하세요.",
		"hint": "손패의 '철거' 마법을 (0,2)의 적 건물 '오크 푸줏간' 칸으로 드래그하세요.",
		"summary": "'철거' 마법은 보드 어디에 있는 적 건물이든 즉시 파괴하며(수용된 유닛도 함께 파괴), 이외에도 '가속'(열차 행동력+1)과 '정면충돌' 마법이 있습니다.",
		"steps": [
			{
				"title": "철거 마법 시전",
				"goal": "손패의 '철거' 마법을 적 건물 (0,2) '오크 푸줏간'에 사용하세요.",
				"guide": "'철거' 마법은 적 건물 1장을 지정해 즉시 파괴합니다. (적 유닛만 있는 칸에는 사용할 수 없습니다)",
				"hint": "손패의 '철거'를 (0,2) 적 건물 칸으로 드래그하세요.",
				"solution": [
					{"kind": "play", "card_id": "dwarf_demolish", "hand_index": 0, "to": Vector2i(0, 2)},
				],
				"demo": [
					{"cue": "hand", "card_id": "dwarf_demolish", "hand_index": 0, "cursor": 0, "text": "손패의 '철거' 마법을 잡습니다."},
					{"cue": "cells", "cells": [Vector2i(0, 2)], "color": "red", "cursor": 0, "text": "(0,2) 적 건물을 클릭해 즉시 철거하세요."},
				],
				"focus_cells": [Vector2i(0, 2)],
			},
		],
	},
]


static func _all_stages() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	var basic_order := [
		"tut_0_0_start",
		"tut_0_2_action_pips",
		"tut_0_2_basic_move",
		"tut_0_3_combat_capture",
		"tut_0_1_deploy_draw",
		"tut_0_4_victory_rules",
		"tut_0_5_passive_active",
		"tut_0_6_housing",
		"tut_0_7_promotion",
		"tut_0_8_dead_draw",
	]
	for stage_id in basic_order:
		for stage in STAGES:
			if str(stage.get("id", "")) == stage_id:
				all.append(stage)
	var race_first := ["tut_1_3_slaughter_meat", "tut_2_4_tree_growth", "tut_3_1_dwarf_speed_track"]
	for category_id in [1, 2, 3]:
		var race_stages: Array[Dictionary] = []
		for stage in STAGES:
			if int(stage.get("category", -1)) == category_id:
				race_stages.append(stage)
		race_stages.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var a_rank := race_first.find(str(a.get("id", "")))
			var b_rank := race_first.find(str(b.get("id", "")))
			if a_rank == -1:
				a_rank = race_first.size() + STAGES.find(a)
			if b_rank == -1:
				b_rank = race_first.size() + STAGES.find(b)
			return a_rank < b_rank
		)
		all.append_array(race_stages)
	var strat := load("res://scripts/core/StrategyTutorialStages.gd") as GDScript
	if strat != null:
		all.append_array(strat.get_stages())
	return all


static func get_categories() -> Array[Dictionary]:
	return CATEGORIES


static func get_stage_count() -> int:
	return _all_stages().size()


static func get_stage(idx: int) -> Dictionary:
	var all := _all_stages()
	if idx < 0 or idx >= all.size():
		return all[0]
	return all[idx]


static func get_stage_index_by_id(stage_id: String) -> int:
	var all := _all_stages()
	for i in range(all.size()):
		if str(all[i]["id"]) == stage_id:
			return i
	return -1


static func get_stages_in_category(cat_id: int) -> Array[Dictionary]:
	var all := _all_stages()
	var res: Array[Dictionary] = []
	for i in range(all.size()):
		var stage_category := int(all[i].get("category", 0))
		var include_stage := false
		match cat_id:
			0:
				include_stage = stage_category == 0
			1:
				include_stage = stage_category in [1, 2, 3]
			3:
				include_stage = stage_category == 4
		if include_stage:
			var item := all[i].duplicate(true)
			item["stage_idx"] = i
			res.append(item)
	if cat_id == 1:
		var race_first := ["tut_1_3_slaughter_meat", "tut_2_4_tree_growth", "tut_3_1_dwarf_speed_track"]
		res.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var a_rank := race_first.find(str(a.get("id", "")))
			var b_rank := race_first.find(str(b.get("id", "")))
			if a_rank == -1:
				a_rank = race_first.size() + int(a.get("stage_idx", 0))
			if b_rank == -1:
				b_rank = race_first.size() + int(b.get("stage_idx", 0))
			return a_rank < b_rank
		)
	return res


static func get_step_count(stage_idx: int) -> int:
	var st := get_stage(stage_idx)
	var steps: Array = st.get("steps", [])
	return maxi(1, steps.size())


static func get_step(stage_idx: int, step_idx: int) -> Dictionary:
	var st := get_stage(stage_idx)
	var steps: Array = st.get("steps", [])
	if steps.is_empty():
		return {
			"title": str(st.get("title", "")),
			"goal": str(st.get("goal", "")),
			"guide": str(st.get("subtitle", "")),
			"hint": str(st.get("hint", "")),
			"focus_cells": [],
		}
	var clamped := clampi(step_idx, 0, steps.size() - 1)
	return steps[clamped]


static func setup_stage(engine: GameEngine, stage_idx: int) -> Array[GameEvent]:
	var st := get_stage(stage_idx)
	var sid := str(st["id"])
	var p1_race: String = str(st["p1_race"])
	var p2_race: String = str(st["p2_race"])
	var db := load("res://scripts/core/CardDatabase.gd") as GDScript

	engine.start_new_game(p1_race, p2_race)
	for r in GameEngine.ROWS:
		for c in GameEngine.COLS:
			engine.grid[r][c]["unit"] = null
			engine.grid[r][c]["building"] = null
	engine.hands[1].clear()
	engine.hands[2].clear()
	engine.graveyard[1].clear()
	engine.graveyard[2].clear()
	for p in [1, 2]:
		for cat in [CardData.Category.UNIT, CardData.Category.BUILDING, CardData.Category.MAGIC]:
			engine.decks[p][cat].clear()

	engine.phase = GameEngine.Phase.PLAY
	engine.current_player = 1
	engine.turn_number = 1
	engine.winner = 0
	engine.is_game_over = false
	engine.exhaustion_final_turn = false
	engine.action_taken_this_turn = false
	engine.forced_reckoning_final_turn = false
	engine.forced_reckoning_requester = 0
	engine.hero_promoted = {1: false, 2: false}

	var events: Array[GameEvent] = []
	events.append(GameEvent.make(GameEvent.Type.GAME_START, {"p1_race": p1_race, "p2_race": p2_race}))

	match sid:
		"tut_0_0_start":
			_spawn_board(engine, db, events, "elf_forest_priest", 2, 0, 1)
			_spawn_hand(engine, db, events, "orc_double_blade", 1)

		"tut_0_1_deploy_draw":
			engine.phase = GameEngine.Phase.DRAW
			var deck_u: CardData = _alloc_card(engine, db, "orc_double_blade", 1)
			engine.decks[1][CardData.Category.UNIT].append(deck_u)
			_spawn_board(engine, db, events, "elf_forest_priest", 2, 0, 1)

		"tut_0_2_action_pips":
			_spawn_board(engine, db, events, "orc_double_blade", 1, 3, 1)
			_spawn_board(engine, db, events, "elf_forest_priest", 2, 1, 1)

		"tut_0_2_basic_move":
			_spawn_board(engine, db, events, "orc_double_blade", 1, 3, 1)
			_spawn_board(engine, db, events, "elf_forest_priest", 2, 0, 1)

		"tut_0_3_combat_capture":
			_spawn_board(engine, db, events, "orc_double_blade", 1, 2, 1)
			_spawn_board(engine, db, events, "elf_forest_priest", 2, 1, 1)

		"tut_0_4_victory_rules":
			for r in [1, 2]:
				for c in range(4):
					_spawn_board(engine, db, events, "orc_wolf_hunter", 1, r, c)
			_spawn_board(engine, db, events, "elf_forest_priest", 2, 0, 1)
			_spawn_hand(engine, db, events, "orc_wolf_hunter", 1)

		"tut_0_5_passive_active":
			_spawn_board(engine, db, events, "orc_wolf_hunter", 1, 3, 0)
			_spawn_board(engine, db, events, "elf_sun_priest", 1, 2, 2)
			_spawn_board(engine, db, events, "orc_double_blade", 2, 1, 2)

		"tut_0_6_housing":
			_spawn_board(engine, db, events, "elf_forest_temple", 1, 3, 1)
			_spawn_board(engine, db, events, "elf_forest_priest", 1, 3, 2)
			_spawn_board(engine, db, events, "orc_double_blade", 2, 0, 1)

		"tut_0_7_promotion":
			_spawn_board(engine, db, events, "orc_double_blade", 1, 0, 1)
			_spawn_board(engine, db, events, "elf_forest_priest", 2, 1, 3)

		"tut_0_8_dead_draw":
			engine.turn_number = 15
			_spawn_board(engine, db, events, "orc_double_blade", 1, 2, 0)
			_spawn_board(engine, db, events, "orc_wolf_hunter", 1, 2, 1)
			_spawn_board(engine, db, events, "orc_wolf_butcher", 1, 3, 0)
			var victim := CardData._make_template("희생자", CardData.Category.UNIT, "treelord_elf", 2, 2, 0, "warrior", "", "")
			var meat := CardData.create_meat(engine._alloc_id(), 1, victim)
			_place_direct(engine, meat, 2, 2)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 1, "card": meat, "r": 2, "c": 2, "is_meat": true}))
			_spawn_board(engine, db, events, "elf_forest_priest", 2, 0, 1)

		"tut_1_1_orc_units":
			_spawn_board(engine, db, events, "orc_wolf_hunter", 1, 3, 0)
			_spawn_board(engine, db, events, "orc_hook_thrower", 1, 3, 2)
			_spawn_board(engine, db, events, "elf_forest_priest", 2, 0, 2)

		"tut_1_2_orc_hero":
			_spawn_board(engine, db, events, "orc_hook_butcher", 1, 3, 1)
			_spawn_board(engine, db, events, "elf_forest_priest", 2, 0, 1)

		"tut_1_3_slaughter_meat":
			_spawn_board(engine, db, events, "orc_double_blade", 1, 2, 1)
			_spawn_board(engine, db, events, "elf_forest_priest", 2, 1, 1)

		"tut_1_4_dismantle":
			_spawn_board(engine, db, events, "orc_wolf_butcher", 1, 3, 0)
			_spawn_board(engine, db, events, "orc_hook_butcher", 1, 3, 2)
			_spawn_board(engine, db, events, "orc_double_blade", 1, 2, 1)
			_spawn_board(engine, db, events, "orc_wolf_hunter", 1, 2, 3)
			var v1 := CardData._make_template("적1", CardData.Category.UNIT, "treelord_elf", 2, 3, 0, "warrior", "", "")
			var m1 := CardData.create_meat(engine._alloc_id(), 1, v1)
			_place_direct(engine, m1, 1, 1)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 1, "card": m1, "r": 1, "c": 1, "is_meat": true}))
			var m2 := CardData.create_meat(engine._alloc_id(), 1, v1)
			_place_direct(engine, m2, 1, 3)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 1, "card": m2, "r": 1, "c": 3, "is_meat": true}))
			_spawn_board(engine, db, events, "elf_forest_priest", 2, 0, 0)

		"tut_1_5_orc_magic":
			_spawn_board(engine, db, events, "orc_double_blade", 1, 3, 1)
			var wounded := _spawn_board(engine, db, events, "elf_forest_priest", 2, 1, 1)
			wounded.hp = 2
			_spawn_hand(engine, db, events, "orc_gutting", 1)

		"tut_2_1_elf_units":
			_spawn_board(engine, db, events, "elf_wind_temple", 1, 3, 1)
			_spawn_board(engine, db, events, "elf_forest_priest", 1, 3, 2)
			_spawn_board(engine, db, events, "orc_double_blade", 2, 0, 1)

		"tut_2_2_elf_hero":
			_spawn_board(engine, db, events, "elf_entlord", 1, 3, 1)
			var elder := CardData.create_plain_tree(engine._alloc_id(), 1, 3)
			_place_direct(engine, elder, 1, 1)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 1, "card": elder, "r": 1, "c": 1, "is_tree_seed": true}))
			_spawn_board(engine, db, events, "orc_double_blade", 2, 0, 3)

		"tut_2_3_return":
			var base_tree := CardData.create_plain_tree(engine._alloc_id(), 1, 3)
			var ent := CardData.create_ent(engine._alloc_id(), 1, base_tree)
			_place_direct(engine, ent, 2, 0)
			engine._grant_basic_actions(ent)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 1, "card": ent, "r": 2, "c": 0, "fx_tag": "ent_summon"}))
			var trap := CardData._make_template("덫", CardData.Category.BUILDING, "slaughter_orc", 0, 1, 0, "", "statue", "석상 · 덫", {"trap_retaliation_kill": true})
			trap.id = engine._alloc_id()
			trap.owner = 2
			_place_direct(engine, trap, 1, 0)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 2, "card": trap, "r": 1, "c": 0}))

			_spawn_board(engine, db, events, "elf_forest_temple", 1, 3, 2)
			_spawn_board(engine, db, events, "elf_sun_priest", 1, 2, 3)
			var e_orc := _spawn_board(engine, db, events, "orc_double_blade", 2, 1, 3)
			e_orc.hp = 1

		"tut_2_4_tree_growth":
			var seed := CardData.create_plain_tree(engine._alloc_id(), 1, 1)
			_place_direct(engine, seed, 2, 1)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 1, "card": seed, "r": 2, "c": 1, "is_tree_seed": true}))
			_spawn_board(engine, db, events, "orc_double_blade", 2, 0, 3)

		"tut_2_5_elf_building":
			_spawn_board(engine, db, events, "orc_double_blade", 2, 0, 1)
			_spawn_hand(engine, db, events, "elf_sun_temple", 1)

		"tut_2_6_elf_magic":
			_spawn_board(engine, db, events, "elf_forest_priest", 1, 2, 0)
			_spawn_board(engine, db, events, "orc_double_blade", 2, 0, 1)
			_spawn_hand(engine, db, events, "elf_greening", 1)

		"tut_3_1_dwarf_speed_track":
			_spawn_board(engine, db, events, "dwarf_express_train", 1, 3, 1)
			_spawn_board(engine, db, events, "orc_double_blade", 2, 0, 3)

		"tut_3_2_dwarf_units":
			_spawn_board(engine, db, events, "dwarf_demolition_train", 1, 3, 1)
			_spawn_board(engine, db, events, "orc_wolf_butcher", 2, 1, 1)

		"tut_3_3_dwarf_hero":
			var hero_tr := _spawn_board(engine, db, events, "dwarf_runaway_train", 1, 3, 1)
			hero_tr.speed = 3
			_spawn_board(engine, db, events, "orc_double_blade", 2, 2, 1)
			_spawn_board(engine, db, events, "orc_wolf_butcher", 2, 1, 1)

		"tut_3_4_dwarf_building":
			_spawn_board(engine, db, events, "dwarf_armored_train", 1, 3, 1)
			var debris := CardData.create_debris(engine._alloc_id(), 1)
			_place_direct(engine, debris, 1, 1)
			events.append(GameEvent.make(GameEvent.Type.SUMMON, {"player": 1, "card": debris, "r": 1, "c": 1}))
			_spawn_board(engine, db, events, "orc_double_blade", 2, 0, 3)
			_spawn_hand(engine, db, events, "dwarf_maintenance_base", 1)

		"tut_3_5_dwarf_magic":
			_spawn_board(engine, db, events, "dwarf_armored_train", 1, 3, 1)
			_spawn_board(engine, db, events, "orc_orc_butcher", 2, 0, 2)
			_spawn_hand(engine, db, events, "dwarf_demolish", 1)

		_:
			if int(st.get("category", 0)) == 4:
				var strat := load("res://scripts/core/StrategyTutorialStages.gd") as GDScript
				if strat != null:
					strat.setup_stage(engine, sid, db, events)

	events.append(GameEvent.make(GameEvent.Type.TURN_START, {"player": 1, "turn": engine.turn_number}))
	events.append(GameEvent.make(GameEvent.Type.PHASE_CHANGE, {"player": 1, "phase": engine.phase}))
	events.append(engine._make_capture_event())
	return events


static func check_step_completed(engine: GameEngine, stage_idx: int, step_idx: int) -> bool:
	var st := get_stage(stage_idx)
	var sid := str(st["id"])

	match sid:
		"tut_0_0_start":
			return _has_own_card_at(engine, 1, "orc_double_blade", 3, 0) or _has_own_card_at(engine, 1, "orc_double_blade", 3, 1) or _has_own_card_at(engine, 1, "orc_double_blade", 3, 2) or _has_own_card_at(engine, 1, "orc_double_blade", 3, 3)

		"tut_0_1_deploy_draw":
			if step_idx == 0:
				return engine.phase == GameEngine.Phase.PLAY and engine.hands[1].size() >= 1
			return _has_own_card_at(engine, 1, "orc_double_blade", 3, 0)

		"tut_0_2_action_pips":
			return _has_own_card_at(engine, 1, "orc_double_blade", 3, 0)

		"tut_0_2_basic_move":
			return _has_own_card_at(engine, 1, "orc_double_blade", 2, 1)

		"tut_0_3_combat_capture":
			return engine.get_unit_at(1, 1) == null and engine.get_building_at(1, 1) != null and engine.get_building_at(1, 1).is_meat()

		"tut_0_4_victory_rules":
			var scores: Dictionary = engine.get_capture_scores()
			var won_or_9: bool = (engine.is_game_over and engine.winner == 1) or int(scores.get(1, 0)) >= GameEngine.WIN_CAPTURE_COUNT
			return won_or_9 and _has_own_card_at(engine, 1, "orc_wolf_hunter", 3, 0)

		"tut_0_5_passive_active":
			if step_idx == 0:
				var hunter := engine.get_unit_at(2, 0)
				return hunter != null and hunter.card_id == "orc_wolf_hunter" and hunter.temp_atk >= 2
			var sp := engine.get_unit_at(2, 2)
			return sp != null and sp.card_id == "elf_sun_priest" and sp.active_used_this_turn

		"tut_0_6_housing":
			if step_idx == 0:
				return engine.is_cell_coexisting(3, 1)
			return not engine.is_cell_coexisting(3, 1) and _has_own_card_at(engine, 1, "elf_forest_priest", 3, 2)

		"tut_0_7_promotion":
			return bool(engine.hero_promoted.get(1, false)) and _has_own_card_at(engine, 1, "orc_hook_butcher", 0, 1)

		"tut_0_8_dead_draw":
			return engine.is_game_over and engine.winner == 1

		"tut_1_1_orc_units":
			if step_idx == 0:
				var wh := engine.get_unit_at(2, 0)
				return wh != null and wh.card_id == "orc_wolf_hunter" and wh.temp_atk >= 2
			var ht := engine.get_unit_at(3, 2)
			var g11_a := engine.get_unit_at(2, 2)
			var g11_b := engine.get_unit_at(1, 2)
			var grabbed11_ok := (g11_a != null and g11_a.owner == 2) or (g11_b != null and g11_b.owner == 2)
			return ht != null and ht.active_used_this_turn and grabbed11_ok

		"tut_1_2_orc_hero":
			var hb := engine.get_unit_at(3, 1)
			var g12_a := engine.get_unit_at(2, 1)
			var g12_b := engine.get_unit_at(1, 1)
			var grabbed12_ok := (g12_a != null and g12_a.owner == 2) or (g12_b != null and g12_b.owner == 2)
			return hb != null and hb.active_used_this_turn and grabbed12_ok

		"tut_1_3_slaughter_meat":
			var b := engine.get_building_at(1, 1)
			return b != null and b.owner == 1 and b.is_meat()

		"tut_1_4_dismantle":
			if step_idx == 0:
				var db := engine.get_unit_at(2, 1)
				return db != null and db.satiety_atk > 0
			var wh2 := engine.get_unit_at(2, 3)
			return wh2 != null and wh2.direct_dismantle_used_this_turn

		"tut_1_5_orc_magic":
			return engine.get_unit_at(1, 1) == null and engine.hands[1].is_empty()

		"tut_2_1_elf_units":
			if step_idx == 0:
				return engine.is_cell_coexisting(3, 1)
			var b21 := engine.get_building_at(2, 1)
			return b21 != null and b21.owner == 1 and b21.is_tree()

		"tut_2_2_elf_hero":
			var ent := engine.get_unit_at(1, 1)
			return ent != null and ent.owner == 1 and ent.name == "엔트"

		"tut_2_3_return":
			if step_idx == 0:
				var tb := engine.get_building_at(2, 0)
				return tb != null and tb.owner == 1 and tb.is_tree()
			var tb2 := engine.get_building_at(1, 3)
			return tb2 != null and tb2.owner == 1 and tb2.is_tree() and engine.get_unit_at(1, 3) == null

		"tut_2_4_tree_growth":
			var t := engine.get_building_at(2, 1)
			if t == null or not t.is_tree():
				return false
			var stage := int(t.meta.get("tree_stage", 1))
			if step_idx == 0:
				return stage >= 2
			return stage >= 3

		"tut_2_5_elf_building":
			return _has_own_card_at(engine, 1, "elf_sun_temple", 3, 0)

		"tut_2_6_elf_magic":
			for c in [1, 2, 3]:
				var b3 := engine.get_building_at(2, c)
				if b3 == null or b3.owner != 1 or not b3.is_tree():
					return false
			return true

		"tut_3_1_dwarf_speed_track":
			if step_idx == 0:
				var tr := engine.get_unit_at(1, 1)
				return tr != null and tr.card_id == "dwarf_express_train"
			var tr2 := engine.get_unit_at(1, 1)
			return tr2 != null and tr2.track_axis == "horizontal"

		"tut_3_2_dwarf_units":
			if step_idx == 0:
				var tr := engine.get_unit_at(2, 1)
				return tr != null and tr.card_id == "dwarf_demolition_train"
			var deb := engine.get_building_at(1, 1)
			return deb != null and deb.owner == 1 and deb.is_debris()

		"tut_3_3_dwarf_hero":
			var tr := engine.get_unit_at(0, 1)
			var deb33 := engine.get_building_at(1, 1)
			return tr != null and tr.card_id == "dwarf_runaway_train" and deb33 != null and deb33.is_debris()

		"tut_3_4_dwarf_building":
			if step_idx == 0:
				return _has_own_card_at(engine, 1, "dwarf_maintenance_base", 3, 0)
			var armor := engine.get_unit_at(3, 1)
			return armor != null and armor.defense >= 4 and engine.get_building_at(1, 1) == null

		"tut_3_5_dwarf_magic":
			return engine.get_building_at(0, 2) == null and engine.hands[1].is_empty()

		_:
			if int(st.get("category", 0)) == 4:
				var strat := load("res://scripts/core/StrategyTutorialStages.gd") as GDScript
				if strat != null:
					return strat.check_step_completed(engine, sid, step_idx)

	return false


static func check_objective(engine: GameEngine, stage_idx: int) -> bool:
	var last_step := get_step_count(stage_idx) - 1
	return check_step_completed(engine, stage_idx, last_step)


static func _has_own_card_at(engine: GameEngine, player: int, card_id: String, r: int, c: int) -> bool:
	for card in engine.get_cards_at(r, c):
		if card.owner == player and card.card_id == card_id:
			return true
	return false


static func _has_ally_card_on_row(engine: GameEngine, player: int, row: int) -> bool:
	for c in GameEngine.COLS:
		for card in engine.get_cards_at(row, c):
			if card.owner == player:
				return true
	return false


static func _find_card_id_on_board(engine: GameEngine, player: int, cid: String) -> CardData:
	for r in GameEngine.ROWS:
		for c in GameEngine.COLS:
			for card in engine.get_cards_at(r, c):
				if card.owner == player and card.card_id == cid:
					return card
	return null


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
