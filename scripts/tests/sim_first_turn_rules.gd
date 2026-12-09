extends SceneTree

## 선턴 규칙 3안 비교용 헤드리스 시뮬레이터
## 실행 예:
##   godot_console --headless --path . --script res://scripts/tests/sim_first_turn_rules.gd -- --games=40 --diff=normal

const DEFAULT_GAMES := 40
const DEFAULT_DIFF := "normal"
const MAX_TURNS := 90
const EARLY_TURNS := 8

const RULE_NAMES := {
	0: "현행(추가 규칙 없음)",
	1: "안1: 녹지화만 선공 첫 턴 사용 금지",
	2: "안2: 녹지화는 양쪽 모두 자신의 첫 턴 사용 금지",
	3: "안3: 선공 첫 턴 마법 전체 사용 금지",
}


func _initialize() -> void:
	var games := DEFAULT_GAMES
	var diff := DEFAULT_DIFF
	var rules: Array[int] = [0, 1, 2, 3]

	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--games="):
			games = maxi(1, int(arg.substr(8)))
		elif arg.begins_with("--diff="):
			diff = arg.substr(7)
		elif arg.begins_with("--rules="):
			rules.clear()
			for part in arg.substr(8).split(","):
				var v := int(str(part).strip_edges())
				if RULE_NAMES.has(v):
					rules.append(v)

	var db := load("res://scripts/core/CardDatabase.gd") as GDScript
	var ai := load("res://scripts/core/AIPlayer.gd") as GDScript
	var race_ids: Array = db.get_race_ids()

	print("============================================================")
	print("Card Chess 선턴 규칙 비교 | games/pair=%d | diff=%s | early<=%d턴" % [games, diff, EARLY_TURNS])
	print("============================================================")

	for rule in rules:
		var st := _new_stats(race_ids)
		var pair_idx := 0
		for r1 in race_ids:
			for r2 in race_ids:
				var mkey := "%s|%s" % [r1, r2]
				var ms := {"games": 0, "p1w": 0, "p2w": 0, "draw": 0}
				st["matchup"][mkey] = ms
				for g in games:
					# 규칙과 무관하게 동일한 셔플/낮은 난수 시퀀스를 사용해 paired 비교
					seed(7919 * (pair_idx + 1) + 104729 * (g + 1))
					var eng: GameEngine = GameEngine.new()
					eng.first_turn_rule = rule
					eng.start_new_game(str(r1), str(r2), 1)

					var turns := 0
					while not eng.is_game_over and turns < MAX_TURNS:
						ai.run_turn(eng, eng.current_player, diff)
						turns += 1

					var early: bool = turns <= EARLY_TURNS
					st["games"] += 1
					st["turns"] += turns
					ms["games"] += 1
					st["race"][r1]["gp1"] += 1
					st["race"][r2]["gp2"] += 1
					if early:
						st["early"] += 1
						st["race"][r1]["egp1"] += 1
						st["race"][r2]["egp2"] += 1

					if eng.winner == 1:
						st["p1w"] += 1
						ms["p1w"] += 1
						st["race"][r1]["wp1"] += 1
						if early:
							st["early_p1w"] += 1
							st["race"][r1]["ewp1"] += 1
					elif eng.winner == 2:
						st["p2w"] += 1
						ms["p2w"] += 1
						st["race"][r2]["wp2"] += 1
						if early:
							st["early_p2w"] += 1
							st["race"][r2]["ewp2"] += 1
					else:
						st["draw"] += 1
						ms["draw"] += 1
				pair_idx += 1
		_print_rule(rule, st, race_ids, db, games, diff)
	print("============================================================")


func _new_stats(race_ids: Array) -> Dictionary:
	var race_stats := {}
	for rid in race_ids:
		race_stats[rid] = {
			"gp1": 0, "wp1": 0, "egp1": 0, "ewp1": 0,
			"gp2": 0, "wp2": 0, "egp2": 0, "ewp2": 0,
		}
	return {
		"games": 0, "p1w": 0, "p2w": 0, "draw": 0, "turns": 0,
		"early": 0, "early_p1w": 0, "early_p2w": 0,
		"race": race_stats, "matchup": {},
	}


func _pct(a: int, b: int) -> String:
	if b <= 0:
		return "0.0"
	return "%.1f" % (100.0 * float(a) / float(b))


func _print_rule(rule: int, st: Dictionary, race_ids: Array, db: GDScript, games: int, diff: String) -> void:
	print("")
	print("===== 규칙 %d: %s =====" % [rule, RULE_NAMES[rule]])
	print("총 %d게임 (9개 순서쌍 x %d, 난이도 %s) | 평균 턴 %.1f | 초반 종료 %d게임" % [
		int(st["games"]), games, diff,
		float(st["turns"]) / maxf(1.0, float(st["games"])), int(st["early"]),
	])
	print("선공(P1) 승 %s%% | 후공(P2) 승 %s%% | 무/미종료 %s%% | 선공-후공 격차 %+.1f%%p" % [
		_pct(int(st["p1w"]), int(st["games"])),
		_pct(int(st["p2w"]), int(st["games"])),
		_pct(int(st["draw"]), int(st["games"])),
		100.0 * float(int(st["p1w"]) - int(st["p2w"])) / maxf(1.0, float(st["games"])),
	])
	print("초반(<=%d턴) 승: 선공 %s%% | 후공 %s%%" % [
		EARLY_TURNS,
		_pct(int(st["early_p1w"]), int(st["games"])),
		_pct(int(st["early_p2w"]), int(st["games"])),
	])
	print("종족별 [P1으로 출전 / P2로 출전 / 전체 / P1초반승]")
	for rid in race_ids:
		var r: Dictionary = st["race"][rid]
		var w1: int = int(r["wp1"])
		var g1: int = int(r["gp1"])
		var w2: int = int(r["wp2"])
		var g2: int = int(r["gp2"])
		var wt: int = w1 + w2
		var gt: int = g1 + g2
		print("  %-15s %-8s: %s%% (%d/%d) | %s%% (%d/%d) | %s%% (%d/%d) | %s%%" % [
			str(rid), str(db.get_race_label(str(rid))),
			_pct(w1, g1), w1, g1,
			_pct(w2, g2), w2, g2,
			_pct(wt, gt), wt, gt,
			_pct(int(r["ewp1"]), g1),
		])
	print("매치업 (P1종족 -> P2종족): P1 승률 / P2 승률 / 무")
	for mkey in st["matchup"].keys():
		var parts := str(mkey).split("|")
		var m: Dictionary = st["matchup"][mkey]
		print("  %-15s -> %-15s : %s%% / %s%% / %s%%" % [
			parts[0], parts[1],
			_pct(int(m["p1w"]), int(m["games"])),
			_pct(int(m["p2w"]), int(m["games"])),
			_pct(int(m["draw"]), int(m["games"])),
		])
