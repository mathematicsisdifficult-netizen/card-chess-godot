# Card Chess — Godot 4 클라이언트

카드/배경/VFX PNG와 BGM·SFX WAV가 모두 포함된 **독립 Godot 4 프로젝트**입니다.
웹 프로토타입(`index.html`, `src/`, `styles.css`)은 별도 저장소에 있습니다:
https://github.com/mathematicsisdifficult-netizen/card-chess

## 실행 방법 (Windows)

- `open_godot_editor.bat` — Godot 편집기로 프로젝트 열기
- `play_godot.bat` — 게임 바로 실행
- `run_godot_tests.bat` — 헤드리스 테스트 4종 실행
- `run_ai_balance_sim.bat` — AI 밸런스 시뮬레이션

Godot 4.3 이상이 필요하며, 이 저장소 루트의 `project.godot`가 프로젝트 파일입니다.

## 주요 내용

- 4×4 전장, 부채꼴 손패, 드래그 앤 드롭 타겟팅, 턴 배너·결과 모달
- 종족별 모듈(오크 도살 / 드워프 탑승 / 엘프 나무 성장)과 일반 AI
- 이벤트 큐 기반 연출, 카드 DB JSON, 로비·코덱스·설정/프로필 저장
- 로컬 2인 대전, 전적/통계 대시보드, 4단계 튜토리얼/전술 퍼즐
- 모든 카드 일러스트·배경·VFX·사운드 에셋 포함

## 테스트

`run_godot_tests.bat` 또는 다음 명령으로 검증할 수 있습니다:

```
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://scripts/tests/test_phase3_ux.gd
```

## RULES.md 카드 부록 생성

카드 JSON을 수정한 뒤에는 아래 명령으로 `RULES.md`의 부록 B를 다시 생성하세요. 생성기는 `CardDatabase.reload()`가 읽는 `data/races.json`과 `data/cards/<race_id>.json`만을 입력으로 사용하며, `RULES.md`의 기존 부록은 덮어쓰기 위치를 찾는 용도로만 사용합니다. 즉 문서를 고쳐 코드나 JSON이 바뀌는 일은 없습니다.

```
run_generate_rules_card_appendix.bat
```

파일을 쓰지 않고 문서가 JSON과 동기화되어 있는지만 검사하려면:

```
run_generate_rules_card_appendix.bat --check
```
