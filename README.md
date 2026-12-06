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
