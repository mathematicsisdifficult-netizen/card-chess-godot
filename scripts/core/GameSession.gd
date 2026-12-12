class_name GameSession
extends RefCounted

## 씬 간 공유되는 매치 설정 및 라우팅 상수 (Autoload 불필요)

const SCENE_MAIN_MENU := "res://scenes/MainMenu.tscn"
const SCENE_BATTLE := "res://scenes/BattleScene.tscn"
const SCENE_CODEX := "res://scenes/CardCodexScene.tscn"

static var p1_race: String = "slaughter_orc"
static var p2_race: String = "treelord_elf"
static var ai_difficulty: String = "normal"
static var ai_first_player: String = "player" # "player" (P1 선공) | "ai" (P2 선공) | "random"
static var match_mode: String = "ai" # "ai" | "local_2p" | "tutorial" | "online_pvp"
static var tutorial_stage_idx: int = 0
static var tutorial_practice: bool = false
static var codex_initial_race: String = "slaughter_orc"
static var sound_muted: bool = false
static var online_local_player: int = 1
static var online_transport = null


static func is_local_2p() -> bool:
	return match_mode == "local_2p"


static func is_tutorial() -> bool:
	return match_mode == "tutorial"


static func is_online_pvp() -> bool:
	return match_mode == "online_pvp"


static func resolve_first_player(setting: String = "") -> int:
	if match_mode != "ai":
		return 1
	var mode := setting if setting != "" else ai_first_player
	match mode:
		"ai":
			return 2
		"random":
			return 1 if randi() % 2 == 0 else 2
		_:
			return 1
