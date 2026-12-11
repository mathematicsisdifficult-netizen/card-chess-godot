class_name MatchAuthority
extends RefCounted

## 호스트 측 권위 매치 서버.
## - 덱은 종족 기본 덱에서 서버가 결정론적으로 생성한다(클라이언트가 덱을 보내지 못함).
## - 모든 커맨드는 이 클래스의 엔진에서만 검증·적용된다.
## - 승인된 커맨드에만 seq/state_hash를 부여해 게스트로 브로드캐스트한다.

const MatchCommandScript := preload("res://scripts/core/MatchCommand.gd")

var engine: GameEngine
var match_seed: int = 0
var p1_race: String = ""
var p2_race: String = ""
var first_turn_player_id: int = 1
var next_seq: int = 0
var last_state_hash: String = ""
var _command_log: Array[Dictionary] = []


func _init(p_engine: GameEngine) -> void:
	engine = p_engine


## 시드 + 플레이어 + 카드 인덱스 기반 결정론적 셔플.
## 같은 시드면 호스트/게스트가 같은 덱 순서를 재현한다.
static func deterministic_deck_ids(race_id: String, seed: int, player: int) -> Array[String]:
	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	var ids: Array[String] = []
	for raw_id in db.get_default_deck_ids(race_id):
		ids.append(str(raw_id))
	var entries: Array[Dictionary] = []
	for i in ids.size():
		entries.append({
			"key": ("%d|%d|%s|%d" % [seed, player, ids[i], i]).sha256_text(),
			"id": ids[i],
		})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["key"]) < str(b["key"])
	)
	var out: Array[String] = []
	for entry in entries:
		out.append(str(entry["id"]))
	return out


static func deck_commitment(ids: Array) -> String:
	var joined := ""
	for item in ids:
		if joined != "":
			joined += ","
		joined += str(item)
	return joined.sha256_text()


## 상대에게 보낼 덱은 같은 카드 구성을 유지하되 순서만 정렬해 숨긴다.
static func public_deck_ids(ids: Array) -> Array:
	var out := ids.duplicate()
	out.sort()
	return out


func hand_snapshots(player: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if engine == null or not engine.hands.has(player):
		return out
	for card in engine.hands[player]:
		out.append(MatchCommandScript.serialize_card(card as CardData))
	return out


func attach_draw_snapshot(seq: int, snapshot: Dictionary) -> void:
	for entry in _command_log:
		if int(entry.get("seq", -1)) != seq:
			continue
		var logged: Dictionary = entry.get("cmd", {})
		logged["drawn_card"] = snapshot
		entry["cmd"] = logged
		return


func export_replay(path: String) -> bool:
	var payload := {
		"p1_race": p1_race,
		"p2_race": p2_race,
		"first_turn_player_id": first_turn_player_id,
		"match_seed": match_seed,
		"commands": _command_log.duplicate(true),
	}
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(payload, "  "))
	file.close()
	return true


## 호스트가 매치를 시작하고 match_init 페이로드를 만든다.
func start_match(
	p1_race: String,
	p2_race: String,
	forced_first_turn_player_id: int = 0,
	p_seed: int = 0
) -> Dictionary:
	if engine == null:
		return {}
	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	match_seed = p_seed if p_seed != 0 else (randi() % 2147483647) + 1
	self.p1_race = p1_race
	self.p2_race = p2_race

	var p1_ids := deterministic_deck_ids(p1_race, match_seed, 1)
	var p2_ids := deterministic_deck_ids(p2_race, match_seed, 2)
	var check1: Dictionary = db.validate_deck(p1_ids, p1_race)
	var check2: Dictionary = db.validate_deck(p2_ids, p2_race)
	if not bool(check1.get("ok", false)) or not bool(check2.get("ok", false)):
		push_error("[MatchAuthority] Invalid default deck: %s / %s" % [str(check1), str(check2)])
		return {}

	var first := 1 if forced_first_turn_player_id == 1 else (2 if forced_first_turn_player_id == 2 else (1 if randi() % 2 == 0 else 2))
	self.first_turn_player_id = first
	# 덱은 이미 서버에서 결정론적으로 섞었으므로 엔진에서는 재셔플하지 않는다.
	var events: Array[GameEvent] = engine.start_new_game_with_decks(
		p1_ids, p2_ids, p1_race, p2_race, first, false
	)
	next_seq = 0
	_command_log.clear()
	last_state_hash = MatchCommandScript.compute_state_hash(engine)

	return {
		"events": events,
		"p1_race": p1_race,
		"p2_race": p2_race,
		"p1_deck": public_deck_ids(p1_ids),
		"p2_deck": p2_ids,
		"p1_hand": hand_snapshots(1),
		"p2_hand": hand_snapshots(2),
		"first_turn_player_id": first,
		"match_seed": match_seed,
		"p1_deck_commit": deck_commitment(p1_ids),
		"p2_deck_commit": deck_commitment(p2_ids),
		"state_hash": last_state_hash,
	}


## 커맨드를 권위 엔진에서 검증하고, 유효할 때만 적용/seq 부여.
func validate_and_apply(cmd: Dictionary) -> Dictionary:
	if engine == null:
		return {"ok": false, "seq": next_seq, "reason": "no_engine"}
	var reason := MatchCommandScript.validate(engine, cmd)
	if reason != "":
		return {"ok": false, "seq": next_seq, "reason": reason}
	var events: Array[GameEvent] = MatchCommandScript.apply(engine, cmd)
	if events.is_empty():
		return {"ok": false, "seq": next_seq, "reason": "command_no_effect"}
	next_seq += 1
	last_state_hash = MatchCommandScript.compute_state_hash(engine)
	_command_log.append({
		"seq": next_seq,
		"cmd": cmd.duplicate(true),
		"state_hash": last_state_hash,
	})
	return {
		"ok": true,
		"seq": next_seq,
		"events": events,
		"state_hash": last_state_hash,
	}


func get_command_log() -> Array[Dictionary]:
	return _command_log.duplicate(true)
