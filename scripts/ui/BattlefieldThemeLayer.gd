class_name BattlefieldThemeLayer
extends Control

## 전장 테이블 가로 2분할 전체 배경 테마 레이어
## - 상단 절반 (12시 / 적 진영 = P2 = p2_race): 적 종족 전체 배경 일러스트 + 분위기 파티클
## - 하단 절반 (6시 / 아군 진영 = P1 = p1_race): 아군 종족 전체 배경 일러스트 + 분위기 파티클

const ASSET_PATHS := [
	["orc_forge", "res://assets/cards/orc_fire_strike.png"],
	["orc_butcher", "res://assets/cards/orc_orc_butcher.png"],
	["elf_forest", "res://assets/cards/elf_forest_priest.png"],
	["elf_temple", "res://assets/cards/elf_sun_temple.png"],
	["dwarf_factory", "res://assets/cards/dwarf_depot.png"],
	["dwarf_mech", "res://assets/cards/dwarf_chief_mechanic.png"],
	["cleaver", "res://assets/vfx/butcher_cleaver.png"],
	["gear", "res://assets/vfx/dwarf_gear.png"],
	["hammer", "res://assets/vfx/dwarf_hammer.png"],
	["leaf", "res://assets/vfx/elf_leaf_swirl.png"],
	["sun", "res://assets/vfx/elf_sun_rune.png"],
	["deer", "res://assets/vfx/elf_deer.png"],
]

var p1_race: String = "slaughter_orc"
var p2_race: String = "treelord_elf"
var split_y_override: float = -1.0
var board_rect_override: Rect2 = Rect2()
var _time: float = 0.0
var _tex_cache := {}
var _particle_seeds: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for pair in ASSET_PATHS:
		var key: String = pair[0]
		var path: String = pair[1]
		if ResourceLoader.exists(path):
			var res := load(path)
			if res is Texture2D:
				_tex_cache[key] = res
				continue
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null:
				_tex_cache[key] = ImageTexture.create_from_image(img)
	_init_particle_seeds()


func _init_particle_seeds() -> void:
	_particle_seeds.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261208
	for i in 32:
		_particle_seeds.append({
			"u": rng.randf_range(0.02, 0.98),
			"v": rng.randf_range(0.0, 1.0),
			"speed": rng.randf_range(0.06, 0.14),
			"drift": rng.randf_range(12.0, 34.0),
			"freq": rng.randf_range(0.7, 1.6),
			"phase": rng.randf_range(0.0, TAU),
			"size": rng.randf_range(2.0, 3.6),
		})


func set_races(ally_race: String, enemy_race: String) -> void:
	p1_race = ally_race
	p2_race = enemy_race
	queue_redraw()


func set_split_y(y: float) -> void:
	if absf(split_y_override - y) > 0.5:
		split_y_override = y
		queue_redraw()


func set_board_rect(rect: Rect2, split_y: float) -> void:
	var changed := (rect != board_rect_override) or (absf(split_y_override - split_y) > 0.5)
	board_rect_override = rect
	split_y_override = split_y
	if changed:
		queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 10.0 or h <= 10.0:
		return

	var mid_y := split_y_override if split_y_override > 10.0 else (h * 0.43)

	# 상단 절반 = 적 P2 배경 (12시)
	var top_rect := Rect2(0.0, 0.0, w, mid_y)
	_draw_half_background(p2_race, top_rect)
	_draw_half_particles(p2_race, top_rect, 0)

	# 하단 절반 = 아군 P1 배경 (6시)
	var bot_rect := Rect2(0.0, mid_y, w, h - mid_y)
	_draw_half_background(p1_race, bot_rect)
	_draw_half_particles(p1_race, bot_rect, 16)

	# 가로 분할선만 유지 (세로 분할 없음)
	draw_rect(Rect2(0.0, mid_y - 14.0, w, 14.0), _race_accent(p2_race, 0.12), true)
	draw_rect(Rect2(0.0, mid_y, w, 14.0), _race_accent(p1_race, 0.12), true)
	draw_line(Vector2(0.0, mid_y), Vector2(w, mid_y), Color(0.98, 0.86, 0.48, 0.72), 3.0)


func _bg_art_key(race_id: String) -> String:
	match race_id:
		"slaughter_orc":
			return "orc_forge"
		"treelord_elf":
			return "elf_forest"
		"rail_dwarf":
			return "dwarf_factory"
		_:
			return ""


func _bg_art_secondary_key(race_id: String) -> String:
	match race_id:
		"slaughter_orc":
			return "orc_butcher"
		"treelord_elf":
			return "elf_temple"
		"rail_dwarf":
			return "dwarf_mech"
		_:
			return ""


func _draw_half_background(race_id: String, rect: Rect2) -> void:
	if rect.size.x <= 1.0 or rect.size.y <= 1.0:
		return
	var key := _bg_art_key(race_id)
	if not _tex_cache.has(key):
		draw_rect(rect, _race_floor_tint(race_id), true)
		draw_rect(rect, Color(0.02, 0.015, 0.01, 0.22), true)
		return

	# 1) 메인 배경 아트: COVER 스케일 + rect 영역으로 정확히 클리핑 (찌그러짐/경계 넘침 방지)
	var tex: Texture2D = _tex_cache[key]
	var ts := Vector2(tex.get_width(), tex.get_height())
	var scale := maxf(rect.size.x / ts.x, rect.size.y / ts.y)
	var ds := ts * scale
	var dp := rect.position + (rect.size - ds) * 0.5
	var src_rect := Rect2((rect.position - dp) / scale, rect.size / scale)
	draw_texture_rect_region(tex, rect, src_rect, Color.WHITE)

	# 2) 보조 배경 아트: alpha 0.35로 살짝 어긋나게 겹쳐 깊이감 추가
	var sec_key := _bg_art_secondary_key(race_id)
	if _tex_cache.has(sec_key):
		var tex2: Texture2D = _tex_cache[sec_key]
		var ts2 := Vector2(tex2.get_width(), tex2.get_height())
		var scale2 := maxf(rect.size.x / ts2.x, rect.size.y / ts2.y)
		var ds2 := ts2 * scale2
		var dp2 := rect.position + (rect.size - ds2) * 0.5
		var src_size2 := rect.size / scale2
		var base_pos2 := (rect.position - dp2) / scale2
		var off_pos2 := Vector2(
			clampf(base_pos2.x + ts2.x * 0.06, 0.0, maxf(0.0, ts2.x - src_size2.x)),
			clampf(base_pos2.y - ts2.y * 0.05, 0.0, maxf(0.0, ts2.y - src_size2.y))
		)
		draw_texture_rect_region(tex2, rect, Rect2(off_pos2, src_size2), Color(1.0, 1.0, 1.0, 0.35))

	# 3) 종족 톤 통일 틴트 (alpha 0.45)
	draw_rect(rect, _race_floor_tint(race_id), true)
	# 4) 가독성 어두운 비네트 오버레이
	draw_rect(rect, Color(0.02, 0.015, 0.01, 0.22), true)


func _draw_half_particles(race_id: String, rect: Rect2, seed_offset: int) -> void:
	if _particle_seeds.is_empty() or rect.size.x <= 10.0 or rect.size.y <= 10.0:
		return
	match race_id:
		"slaughter_orc":
			# 오크: 반 전체에 불티 12개 분포 (위로 천천히 상승)
			for i in 12:
				var s: Dictionary = _particle_seeds[(seed_offset + i) % _particle_seeds.size()]
				var prog := fmod(float(s["v"]) + _time * float(s["speed"]), 1.0)
				var px := clampf(
					rect.position.x + float(s["u"]) * rect.size.x + sin(_time * float(s["freq"]) + float(s["phase"])) * float(s["drift"]),
					rect.position.x + 4.0,
					rect.end.x - 4.0
				)
				var py := lerpf(rect.end.y - 6.0, rect.position.y + 6.0, prog)
				var a := sin(prog * PI) * 0.72
				var r := float(s["size"])
				draw_circle(Vector2(px, py), r, Color(1.0, 0.42, 0.14, a))
				draw_circle(Vector2(px, py), r * 0.48, Color(1.0, 0.86, 0.46, a))
		"treelord_elf":
			# 엘프: 반 전체에 낙엽 14개 분포 (대각선으로 부드럽게 낙하)
			for i in 14:
				var s: Dictionary = _particle_seeds[(seed_offset + i) % _particle_seeds.size()]
				var prog := fmod(float(s["v"]) + _time * float(s["speed"]) * 0.85, 1.0)
				var px := clampf(
					rect.position.x + float(s["u"]) * rect.size.x + sin(_time * float(s["freq"]) + float(s["phase"])) * float(s["drift"]),
					rect.position.x + 6.0,
					rect.end.x - 6.0
				)
				var py := lerpf(rect.position.y + 6.0, rect.end.y - 6.0, prog)
				var a := sin(prog * PI) * 0.68
				var col := Color(0.50, 0.94, 0.44, a) if i % 2 == 0 else Color(0.94, 0.82, 0.34, a * 0.9)
				draw_set_transform(Vector2(px, py), _time * 1.4 + float(s["phase"]), Vector2(1.45, 0.68))
				draw_circle(Vector2.ZERO, float(s["size"]), col)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"rail_dwarf":
			# 드워프: 반 전체에 황금 불꽃/잔광 12개 분포
			for i in 12:
				var s: Dictionary = _particle_seeds[(seed_offset + i) % _particle_seeds.size()]
				var prog := fmod(float(s["v"]) + _time * float(s["speed"]) * 1.1, 1.0)
				var px := clampf(
					rect.position.x + float(s["u"]) * rect.size.x + cos(_time * float(s["freq"]) + float(s["phase"])) * float(s["drift"]) * 0.8,
					rect.position.x + 4.0,
					rect.end.x - 4.0
				)
				var py := lerpf(rect.end.y - 6.0, rect.position.y + 6.0, prog)
				var a := sin(prog * PI) * 0.74
				var r := float(s["size"])
				draw_circle(Vector2(px, py), r * 1.15, Color(0.96, 0.72, 0.22, a * 0.45))
				draw_circle(Vector2(px, py), r * 0.65, Color(1.0, 0.92, 0.56, a))


func _race_floor_tint(race_id: String) -> Color:
	# data/races.json theme.art_bg 팔레트 기준 (alpha 0.45)
	match race_id:
		"slaughter_orc":
			return Color(0.28, 0.11, 0.10, 0.45)
		"treelord_elf":
			return Color(0.12, 0.26, 0.17, 0.45)
		"rail_dwarf":
			return Color(0.26, 0.20, 0.12, 0.45)
		_:
			return Color(0.14, 0.12, 0.10, 0.42)


func _race_accent(race_id: String, alpha: float) -> Color:
	# data/races.json theme.border 팔레트 기준
	match race_id:
		"slaughter_orc":
			return Color(0.76, 0.24, 0.18, alpha)
		"treelord_elf":
			return Color(0.32, 0.72, 0.38, alpha)
		"rail_dwarf":
			return Color(0.84, 0.62, 0.22, alpha)
		_:
			return Color(0.76, 0.66, 0.44, alpha)
