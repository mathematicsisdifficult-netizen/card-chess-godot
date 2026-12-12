class_name VfxManager
extends Control

## 5단계: 프레임 드랍 없는 커스텀 2D VFX 엔진.
## 소환 충격파, 근접/마법 타격 파티클, 방패 흡수 파편, 치유 상승 입자,
## 파괴 폭발, 마법 발사체(await 지원), 보드 화면 흔들림(Screen Shake)을 제공한다.
##
## [방향 계산 원칙]
## VFX 방향은 payload가 아니라 실제 from/to 좌표차이에서 계산한다.
## payload axis/color는 힌트일 뿐이며 불일치 시 실제 좌표가 이긴다.

const VFX_SPRITES := {
	"cleaver": "res://assets/vfx/butcher_cleaver.png",
	"fangs": "res://assets/vfx/beast_fangs.png",
	"gear": "res://assets/vfx/dwarf_gear.png",
	"hammer": "res://assets/vfx/dwarf_hammer.png",
	"elf_leaf": "res://assets/vfx/elf_leaf_swirl.png",
	"elf_sun": "res://assets/vfx/elf_sun_rune.png",
}

var speed_scale: float = 1.0
var shake_scale: float = 1.0
var flash_scale: float = 0.45
var mobile_vfx: bool = false
var _shake_target: Control = null
var _shake_base_pos: Vector2 = Vector2.ZERO
var _shake_trauma: float = 0.0
const SHAKE_MAX_PX := 16.0

var _tex_cache := {}
var _particles: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _projectiles: Array[Dictionary] = []
var _cleavers: Array[Dictionary] = []
var _bites: Array[Dictionary] = []
var _hooks: Array[Dictionary] = []
var _splatters: Array[Dictionary] = []
var _hammers: Array[Dictionary] = []
var _vortexes: Array[Dictionary] = []
var _sprite_bursts: Array[Dictionary] = []
var _debris: Array[Dictionary] = []
var _flashes: Array[Dictionary] = []
var _impacts: Array[Dictionary] = []
var _beams: Array[Dictionary] = []
var _bolts: Array[Dictionary] = []
var _sweeps: Array[Dictionary] = []
var _pillars: Array[Dictionary] = []
var _binds: Array[Dictionary] = []
var _wind_spirits: Array[Dictionary] = []
var _seed_plants: Array[Dictionary] = []
var _sun_lasers: Array[Dictionary] = []
var _shields: Array[Dictionary] = []
var _summon_emblems: Array[Dictionary] = []
var _arrows: Array[Dictionary] = []
var _rail_dashes: Array[Dictionary] = []
var _track_switches: Array[Dictionary] = []
var _emerald_wave_cooldown: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 360
	_preload_vfx_textures()


func _preload_vfx_textures() -> void:
	for key in VFX_SPRITES.keys():
		var path: String = VFX_SPRITES[key]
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


func set_speed_scale(s: float) -> void:
	speed_scale = clampf(s, 0.5, 4.0)


func set_shake_scale(s: float) -> void:
	shake_scale = clampf(s, 0.0, 1.5)
	if shake_scale <= 0.001 and _shake_target != null and is_instance_valid(_shake_target) and _shake_trauma > 0.0:
		_shake_trauma = 0.0
		_shake_target.position = _shake_base_pos


func _vfx_dur(sec: float) -> float:
	return maxf(0.01, sec / maxf(0.25, speed_scale))


func _process(delta: float) -> void:
	var dirty := false
	var dt := delta * maxf(0.25, speed_scale)
	if _emerald_wave_cooldown > 0.0:
		_emerald_wave_cooldown = maxf(0.0, _emerald_wave_cooldown - delta)

	# 단일 Trauma 기반 화면 흔들림 (다중 호출 시 합산·클램프, 위치 드리프트 방지)
	if _shake_trauma > 0.0 and _shake_target != null and is_instance_valid(_shake_target):
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.8 * maxf(0.5, speed_scale))
		if _shake_trauma <= 0.001 or shake_scale <= 0.001:
			_shake_trauma = 0.0
			_shake_target.position = _shake_base_pos
		else:
			var mag := (_shake_trauma * _shake_trauma) * SHAKE_MAX_PX * shake_scale
			_shake_target.position = _shake_base_pos + Vector2(randf_range(-mag, mag), randf_range(-mag, mag))

	for i in range(_particles.size() - 1, -1, -1):
		var p: Dictionary = _particles[i]
		p["age"] = float(p["age"]) + dt
		if float(p["age"]) >= float(p["life"]):
			_particles.remove_at(i)
		else:
			var vel: Vector2 = p["vel"]
			vel.y += float(p["gravity"]) * dt
			p["vel"] = vel
			p["pos"] = p["pos"] + vel * dt
		dirty = true

	for i in range(_rings.size() - 1, -1, -1):
		var r: Dictionary = _rings[i]
		r["age"] = float(r["age"]) + dt
		if float(r["age"]) >= float(r["life"]):
			_rings.remove_at(i)
		dirty = true

	for i in range(_projectiles.size() - 1, -1, -1):
		var pr: Dictionary = _projectiles[i]
		pr["age"] = float(pr["age"]) + dt
		if float(pr["age"]) >= float(pr["life"]):
			_projectiles.remove_at(i)
		dirty = true

	for arr in [_cleavers, _bites, _splatters, _hammers, _vortexes, _sprite_bursts, _flashes, _impacts, _beams, _bolts, _sweeps, _pillars, _binds, _wind_spirits, _seed_plants, _sun_lasers, _shields, _summon_emblems, _arrows, _rail_dashes, _track_switches]:
		for i in range(arr.size() - 1, -1, -1):
			var it: Dictionary = arr[i]
			it["age"] = float(it["age"]) + dt
			if float(it["age"]) >= float(it["life"]):
				arr.remove_at(i)
			dirty = true

	for i in range(_debris.size() - 1, -1, -1):
		var db: Dictionary = _debris[i]
		db["age"] = float(db["age"]) + dt
		if float(db["age"]) >= float(db["life"]):
			_debris.remove_at(i)
		else:
			var vel: Vector2 = db["vel"]
			vel.y += float(db["gravity"]) * dt
			db["vel"] = vel
			db["pos"] = db["pos"] + vel * dt
			db["rot"] = float(db["rot"]) + float(db["rot_spd"]) * dt
		dirty = true

	if dirty:
		queue_redraw()


func _draw() -> void:
	var origin := global_position

	# 충격파 링
	for r in _rings:
		var t: float = clampf(float(r["age"]) / float(r["life"]), 0.0, 1.0)
		var rad: float = lerpf(float(r["r0"]), float(r["r1"]), 1.0 - pow(1.0 - t, 2.0))
		var col: Color = r["color"]
		col.a *= (1.0 - t)
		draw_arc(r["pos"] - origin, rad, 0.0, TAU, 28, col, lerpf(float(r["width"]), 1.0, t))

	# 타격 임팩트 (흰 코어 플래시 + 속도선 4~6개)
	for imp in _impacts:
		_draw_impact(imp, origin)

	# 파티클
	for p in _particles:
		var t: float = clampf(float(p["age"]) / float(p["life"]), 0.0, 1.0)
		var col: Color = p["color"]
		col.a *= (1.0 - t)
		var sz: float = lerpf(float(p["size"]), 1.0, t)
		draw_circle(p["pos"] - origin, sz, col)

	# 마법 발사체 (스타일별 분기: blood_dagger / gear_spark / sun_rune / purple_bolt / orb)
	for pr in _projectiles:
		_draw_projectile(pr, origin)

	# 붉은 물감 잔상 (갈고리 처형)
	for sp in _splatters:
		var t: float = clampf(float(sp["age"]) / float(sp["life"]), 0.0, 1.0)
		var alpha: float = (1.0 - pow(t, 1.6)) * 0.88
		var center: Vector2 = sp["pos"] - origin
		for blob in sp["blobs"]:
			var bpos: Vector2 = center + blob["off"]
			var brad: float = float(blob["rad"]) * (1.0 + t * 0.12)
			draw_circle(bpos, brad, Color(0.76, 0.06, 0.08, alpha))
		draw_circle(center, 18.0, Color(0.54, 0.02, 0.04, alpha * 0.85))

	# 톱니바퀴 & 나사 파편 (드워프 망치 파괴)
	for db in _debris:
		var t: float = clampf(float(db["age"]) / float(db["life"]), 0.0, 1.0)
		var alpha: float = 1.0 - pow(t, 2.0)
		var pos: Vector2 = db["pos"] - origin
		var rot: float = float(db["rot"])
		var sz: float = float(db["size"])
		if str(db["kind"]) == "gear":
			_draw_gear(pos, sz, rot, Color(0.84, 0.68, 0.34, alpha), Color(0.32, 0.24, 0.14, alpha))
		elif str(db["kind"]) == "soil":
			_draw_soil_clod(pos, sz, rot, alpha)
		else:
			_draw_bolt(pos, sz, rot, Color(0.76, 0.80, 0.86, alpha))

	# 푸줏간 고기 식칼 (도살 / 해체)
	for cl in _cleavers:
		_draw_cleaver(cl, origin)

	# 맹수의 붉은 이빨 물어뜯기 (해체 / 흡혈)
	for bt in _bites:
		_draw_fang_bite(bt, origin)

	# 녹슨 갈고리 + 사슬 (갈고리 처형)
	for hk in _hooks:
		_draw_rusty_hook(hk, origin)

	# 드워프 거대 망치 (건물 파괴)
	for hm in _hammers:
		_draw_giant_hammer(hm, origin)

	# 엘프 나무 성장: 거꾸로 뒤집힌 연한 녹색 나선 회오리 (토네이도)
	for vx in _vortexes:
		_draw_growth_vortex(vx, origin)

	# 바람 사제 정령 소환 (청백색 나선 기류 + 정령 실루엣)
	for ws in _wind_spirits:
		_draw_wind_spirit(ws, origin)

	# 나무 사제 씨앗 심기 (흙 파편 + 새싹 성장)
	for sp in _seed_plants:
		_draw_seed_plant(sp, origin)

	# 종족 전용 회전/확산 스프라이트 버스트 (엘프 잎사귀 회오리 / 태양 룬)
	for sb in _sprite_bursts:
		var tex: Texture2D = _tex_cache.get(str(sb["key"]))
		if tex == null:
			continue
		var t: float = clampf(float(sb["age"]) / float(sb["life"]), 0.0, 1.0)
		var sc: float = lerpf(float(sb["s0"]), float(sb["s1"]), 1.0 - pow(1.0 - t, 2.0))
		var rot: float = float(sb["rot0"]) + float(sb["rot_spd"]) * float(sb["age"])
		var alpha: float = sin(t * PI) if bool(sb.get("pulse_alpha", false)) else (1.0 - pow(t, 1.8))
		var mod: Color = sb["color"]
		mod.a *= clampf(alpha, 0.0, 1.0)
		var sz := Vector2(128.0, 128.0) * sc
		draw_set_transform(sb["pos"] - origin, rot, Vector2.ONE)
		draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, mod)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 버프 상승 휘장 & 디버프 자물쇠 속박 & 방패/소환 문양
	for pl in _pillars:
		_draw_pillar(pl, origin)
	for bd in _binds:
		_draw_bind(bd, origin)
	for sh in _shields:
		_draw_shield_burst(sh, origin)
	for se in _summon_emblems:
		_draw_summon_emblem(se, origin)
	for ar in _arrows:
		_draw_arrow_shot(ar, origin)
	for rd in _rail_dashes:
		_draw_rail_dash(rd, origin)
	for ts in _track_switches:
		_draw_track_switch(ts, origin)

	# 직선 광선 / 태양 레이저 / 수직 번개 / 광역 바람 스윕
	for bm in _beams:
		_draw_beam(bm, origin)
	for sl in _sun_lasers:
		_draw_sun_laser(sl, origin)
	for bl in _bolts:
		_draw_lightning_bolt(bl, origin)
	for sw in _sweeps:
		_draw_sweep(sw, origin)

	# 고피해/처치 전체 화면 플래시 (1-A 묵직한 연출)
	for fl in _flashes:
		var t: float = clampf(float(fl["age"]) / float(fl["life"]), 0.0, 1.0)
		var col: Color = fl["color"]
		col.a = float(fl["alpha"]) * (1.0 - t)
		draw_rect(Rect2(Vector2.ZERO, size), col, true)


func _spawn_burst(pos: Vector2, count: int, col: Color, speed_min: float, speed_max: float, life: float, size_px: float, gravity: float = 160.0) -> void:
	var particle_count := int(round(float(count) * (0.5 if mobile_vfx else 1.0)))
	for _i in particle_count:
		var ang := randf() * TAU
		var spd := randf_range(speed_min, speed_max)
		_particles.append({
			"pos": pos,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"color": col.lightened(randf_range(-0.1, 0.2)),
			"age": 0.0,
			"life": life * randf_range(0.7, 1.15),
			"size": size_px * randf_range(0.7, 1.3),
			"gravity": gravity,
		})
	queue_redraw()


func _spawn_ring(pos: Vector2, r0: float, r1: float, col: Color, life: float, width: float = 5.0) -> void:
	_rings.append({
		"pos": pos,
		"r0": r0,
		"r1": r1,
		"color": col,
		"age": 0.0,
		"life": life,
		"width": width,
	})
	queue_redraw()


func spawn_summon_ring(global_pos: Vector2, accent: Color = Color(0.98, 0.84, 0.44), race: String = "") -> void:
	_summon_emblems.append({
		"pos": global_pos,
		"color": accent,
		"race": race,
		"age": 0.0,
		"life": 0.34,
	})
	_spawn_burst(global_pos, 14, accent, 55.0, 140.0, 0.38, 4.5, 90.0)
	queue_redraw()


func spawn_hit_burst(global_pos: Vector2, is_magic: bool = false, damage_source: String = "default") -> void:
	if is_magic:
		match damage_source:
			"fire_strike":
				_spawn_ring(global_pos, 12.0, 60.0, Color(1.0, 0.44, 0.12), 0.32, 6.0)
				_spawn_burst(global_pos, 20, Color(1.0, 0.52, 0.16), 85.0, 225.0, 0.40, 5.5, -40.0)
			"sun_temple_beam", "sun_pulse", "solar_wind":
				_spawn_ring(global_pos, 12.0, 58.0, Color(1.0, 0.88, 0.34), 0.30, 5.5)
				_spawn_burst(global_pos, 16, Color(1.0, 0.92, 0.46), 75.0, 195.0, 0.36, 4.8, 30.0)
			"greening_row":
				_spawn_ring(global_pos, 12.0, 56.0, Color(0.32, 0.96, 0.54), 0.30, 5.0)
				_spawn_burst(global_pos, 16, Color(0.46, 0.98, 0.62), 70.0, 185.0, 0.38, 4.8, -25.0)
			_:
				_spawn_ring(global_pos, 10.0, 56.0, Color(0.86, 0.44, 1.0), 0.32, 5.0)
				_spawn_burst(global_pos, 18, Color(0.84, 0.46, 1.0), 70.0, 190.0, 0.40, 5.0, 40.0)
	else:
		match damage_source:
			"head_on_collision":
				_spawn_ring(global_pos, 14.0, 68.0, Color(1.0, 0.84, 0.30), 0.30, 7.0)
				_spawn_burst(global_pos, 16, Color(1.0, 0.86, 0.34), 100.0, 250.0, 0.34, 5.2, 220.0)
				_spawn_burst(global_pos, 10, Color(0.76, 0.82, 0.88), 80.0, 200.0, 0.30, 4.2, 240.0)
			"rail_recoil":
				_spawn_ring(global_pos, 8.0, 42.0, Color(0.74, 0.80, 0.88), 0.22, 4.5)
				_spawn_burst(global_pos, 10, Color(0.78, 0.84, 0.90), 75.0, 175.0, 0.26, 3.8, 220.0)
			_:
				_spawn_ring(global_pos, 10.0, 50.0, Color(1.0, 0.62, 0.24), 0.26, 6.0)
				_spawn_burst(global_pos, 16, Color(1.0, 0.42, 0.18), 90.0, 220.0, 0.34, 5.2, 220.0)


func spawn_shield_burst(global_pos: Vector2) -> void:
	_shields.append({
		"pos": global_pos,
		"age": 0.0,
		"life": 0.42,
	})
	_spawn_burst(global_pos, 8, Color(0.58, 0.90, 1.0), 85.0, 195.0, 0.36, 4.5, 180.0)
	queue_redraw()


func spawn_heal_burst(global_pos: Vector2, is_elf: bool = false) -> void:
	if is_elf:
		spawn_sun_heal(global_pos)
		return
	# 그림자 → 글로우 → 상승 입자 → 하이라이트
	_spawn_ring(global_pos, 12.0, 52.0, Color(0.18, 0.72, 0.36, 0.75), 0.42, 6.0)
	_spawn_ring(global_pos, 10.0, 48.0, Color(0.32, 0.98, 0.54), 0.40, 3.5)
	for _i in 16:
		var ox := randf_range(-28.0, 28.0)
		var oy := randf_range(-10.0, 22.0)
		_particles.append({
			"pos": global_pos + Vector2(ox, oy),
			"vel": Vector2(randf_range(-18.0, 18.0), randf_range(-120.0, -55.0)),
			"color": Color(0.38, 1.0, 0.62),
			"age": 0.0,
			"life": randf_range(0.42, 0.65),
			"size": randf_range(3.5, 6.0),
			"gravity": -25.0,
		})
	queue_redraw()


## 태양 사제 / 태양풍 전용 치유: 금빛 기둥 + 작은 태양 룬 + 상승 금빛 입자
func spawn_sun_heal(global_pos: Vector2) -> void:
	_pillars.append({
		"pos": global_pos,
		"color": Color(1.0, 0.86, 0.34),
		"height": 112.0,
		"half_w": 26.0,
		"age": 0.0,
		"life": 0.48,
	})
	_spawn_sprite_burst("elf_sun", global_pos + Vector2(0, -10.0), 0.26, 0.72, 0.46, 2.4, Color(1.0, 0.96, 0.74, 0.92), true)
	_spawn_ring(global_pos, 12.0, 50.0, Color(1.0, 0.88, 0.36), 0.38, 4.5)
	for _i in 14:
		var ox := randf_range(-24.0, 24.0)
		var oy := randf_range(-6.0, 20.0)
		_particles.append({
			"pos": global_pos + Vector2(ox, oy),
			"vel": Vector2(randf_range(-14.0, 14.0), randf_range(-135.0, -65.0)),
			"color": Color(1.0, 0.92, 0.48),
			"age": 0.0,
			"life": randf_range(0.38, 0.58),
			"size": randf_range(3.2, 5.5),
			"gravity": -28.0,
		})
	queue_redraw()


func spawn_destroy_burst(global_pos: Vector2) -> void:
	_spawn_ring(global_pos, 12.0, 70.0, Color(1.0, 0.26, 0.20), 0.38, 6.5)
	_spawn_burst(global_pos, 26, Color(0.95, 0.30, 0.18), 80.0, 250.0, 0.50, 6.0, 240.0)
	_spawn_burst(global_pos, 12, Color(0.25, 0.20, 0.20), 40.0, 120.0, 0.55, 7.0, 120.0)


## 마법 발사체 연출 (await로 명중까지 대기 가능 — duration은 1배속 기준 초)
func play_projectile(from_global: Vector2, to_global: Vector2, color: Color, duration: float = 0.24, style: String = "orb") -> void:
	var life_sec := maxf(0.06, duration)
	_projectiles.append({
		"from": from_global,
		"to": to_global,
		"color": color,
		"style": style,
		"age": 0.0,
		"life": life_sec,
	})
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(life_sec)).timeout


## 보드 화면 흔들림 (단일 Trauma Accumulator — 중복 흔들림 합산·클램프)
func add_trauma(target: Control, amount: float) -> void:
	if target == null or not is_instance_valid(target) or shake_scale <= 0.001:
		return
	if _shake_target != target or _shake_trauma <= 0.001:
		if _shake_target != null and is_instance_valid(_shake_target) and _shake_target != target:
			_shake_target.position = _shake_base_pos
		_shake_target = target
		_shake_base_pos = target.position
	_shake_trauma = clampf(_shake_trauma + maxf(0.0, amount), 0.0, 1.0)


func shake_control(target: Control, strength: float = 8.0, _duration: float = 0.20) -> void:
	add_trauma(target, clampf(strength / SHAKE_MAX_PX, 0.14, 0.92))


## 카드 착지 미세 먼지 버스트
func spawn_landing_dust(global_pos: Vector2) -> void:
	_spawn_burst(global_pos + Vector2(0, 12), 10, Color(0.84, 0.78, 0.66, 0.72), 35.0, 95.0, 0.28, 3.8, -20.0)


## 승리 시 화면 금빛 파도 연출
func play_victory_wave(board_center: Vector2, max_radius: float = 420.0) -> void:
	_spawn_ring(board_center, 20.0, max_radius, Color(1.0, 0.86, 0.32, 0.96), 0.68, 10.0)
	_spawn_ring(board_center, 10.0, max_radius * 0.72, Color(1.0, 0.96, 0.70, 0.90), 0.54, 6.0)
	_spawn_burst(board_center, 32, Color(1.0, 0.88, 0.36), 140.0, 360.0, 0.68, 5.5, 80.0)
	play_screen_flash(Color(1.0, 0.86, 0.34), 0.24, 0.34)
	queue_redraw()


# ============================================================
# 커스텀 2D 드로잉 헬퍼
# ============================================================

func _draw_gear(center: Vector2, radius: float, rot: float, fill: Color, rim: Color) -> void:
	if _tex_cache.has("gear"):
		var tex: Texture2D = _tex_cache["gear"]
		var d := radius * 2.4
		draw_set_transform(center, rot, Vector2.ONE)
		draw_texture_rect(tex, Rect2(-d * 0.5, -d * 0.5, d, d), false, Color(1.0, 1.0, 1.0, fill.a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var teeth := 8
	for i in teeth:
		var ang := rot + float(i) * TAU / float(teeth)
		var p1 := center + Vector2(cos(ang), sin(ang)) * (radius * 0.72)
		var p2 := center + Vector2(cos(ang), sin(ang)) * (radius * 1.18)
		draw_line(p1, p2, fill, maxf(2.0, radius * 0.34))
	draw_circle(center, radius * 0.82, fill)
	draw_arc(center, radius * 0.82, 0.0, TAU, 16, rim, 1.8)
	draw_circle(center, radius * 0.32, Color(0.10, 0.09, 0.08, fill.a))


func _draw_bolt(center: Vector2, sz: float, rot: float, col: Color) -> void:
	var dir := Vector2(cos(rot), sin(rot))
	var perp := Vector2(-dir.y, dir.x)
	# 나사 몸통 + 머리
	draw_line(center - dir * sz * 0.7, center + dir * sz * 0.7, col, maxf(2.0, sz * 0.32))
	draw_line(center - dir * sz * 0.7 - perp * sz * 0.55, center - dir * sz * 0.7 + perp * sz * 0.55, col.lightened(0.15), maxf(2.5, sz * 0.38))


func _draw_soil_clod(center: Vector2, sz: float, rot: float, alpha: float) -> void:
	var xform := Transform2D(rot, center)
	var pts := PackedVector2Array([
		xform * Vector2(-sz * 0.65, -sz * 0.35),
		xform * Vector2(sz * 0.25, -sz * 0.60),
		xform * Vector2(sz * 0.70, sz * 0.15),
		xform * Vector2(-sz * 0.15, sz * 0.55),
	])
	draw_colored_polygon(pts, Color(0.24, 0.16, 0.09, alpha * 0.85))
	var inner := PackedVector2Array([
		xform * Vector2(-sz * 0.48, -sz * 0.24),
		xform * Vector2(sz * 0.20, -sz * 0.44),
		xform * Vector2(sz * 0.52, sz * 0.10),
		xform * Vector2(-sz * 0.10, sz * 0.38),
	])
	draw_colored_polygon(inner, Color(0.42, 0.30, 0.18, alpha))


func _draw_projectile(pr: Dictionary, origin: Vector2) -> void:
	var t: float = clampf(float(pr["age"]) / float(pr["life"]), 0.0, 1.0)
	var p0: Vector2 = pr["from"] - origin
	var p2: Vector2 = pr["to"] - origin
	var style: String = str(pr.get("style", "orb"))
	var col: Color = pr["color"]

	if style == "blood_dagger":
		# 오크 마법: 핏빛 단검 궤적 (구슬 없음)
		var mid := (p0 + p2) * 0.5 + Vector2(0, -28.0)
		var cur := p0.lerp(mid, t).lerp(mid.lerp(p2, t), t)
		var next_t := minf(1.0, t + 0.04)
		var next_p := p0.lerp(mid, next_t).lerp(mid.lerp(p2, next_t), next_t)
		var dir := (next_p - cur).normalized() if next_p.distance_squared_to(cur) > 0.01 else (p2 - p0).normalized()
		var trail := PackedVector2Array()
		for k in range(6, -1, -1):
			var kt := maxf(0.0, t - float(k) * 0.045)
			trail.append(p0.lerp(mid, kt).lerp(mid.lerp(p2, kt), kt))
		if trail.size() >= 2:
			draw_polyline(trail, Color(0.24, 0.03, 0.04, 0.45), 14.0, true)
			draw_polyline(trail, Color(0.92, 0.12, 0.16, 0.72), 7.5, true)
			draw_polyline(trail, Color(1.0, 0.66, 0.66, 0.85), 2.4, true)
		var xform := Transform2D(dir.angle(), cur)
		var dagger := PackedVector2Array([
			xform * Vector2(20.0, 0.0),
			xform * Vector2(-6.0, -7.5),
			xform * Vector2(-14.0, 0.0),
			xform * Vector2(-6.0, 7.5),
		])
		draw_colored_polygon(dagger, Color(0.22, 0.04, 0.04, 0.90))
		var blade := PackedVector2Array([
			xform * Vector2(18.0, 0.0),
			xform * Vector2(-4.0, -5.0),
			xform * Vector2(-10.0, 0.0),
			xform * Vector2(-4.0, 5.0),
		])
		draw_colored_polygon(blade, Color(0.96, 0.18, 0.22, 0.98))
		draw_line(xform * Vector2(-6.0, 0.0), xform * Vector2(15.0, 0.0), Color(1.0, 0.88, 0.88, 0.95), 2.2, true)
		return

	if style == "gear_spark":
		# 드워프 마법: 기어 스파크 궤적 + 회전 톱니 조각 (구슬 없음)
		var mid := (p0 + p2) * 0.5 + Vector2(0, -34.0)
		var cur := p0.lerp(mid, t).lerp(mid.lerp(p2, t), t)
		var trail := PackedVector2Array()
		for k in range(5, -1, -1):
			var kt := maxf(0.0, t - float(k) * 0.05)
			trail.append(p0.lerp(mid, kt).lerp(mid.lerp(p2, kt), kt))
		if trail.size() >= 2:
			draw_polyline(trail, Color(0.22, 0.16, 0.08, 0.42), 12.0, true)
			draw_polyline(trail, Color(col.r, col.g, col.b, 0.58), 6.0, true)
			draw_polyline(trail, Color(1.0, 0.96, 0.78, 0.88), 2.0, true)
		_draw_gear(cur, 11.5, t * 14.0, Color(col.r, col.g, col.b, 0.96), Color(0.25, 0.18, 0.10, 0.95))
		var perp := Vector2(-(p2 - p0).y, (p2 - p0).x).normalized()
		for s: float in [-1.0, 1.0]:
			var sp_pos: Vector2 = cur + perp * (s * 11.0 * sin(t * PI)) - (p2 - p0).normalized() * 8.0
			_draw_gear(sp_pos, 5.5, -t * 18.0 * s, Color(1.0, 0.86, 0.42, 0.90), Color(0.28, 0.20, 0.12, 0.85))
		return

	if style == "sun_rune":
		# 엘프 힐/태양 마법: 금빛 태양 룬 알갱이 (구슬 없음)
		var mid := (p0 + p2) * 0.5 + Vector2(0, -36.0)
		var cur := p0.lerp(mid, t).lerp(mid.lerp(p2, t), t)
		var trail := PackedVector2Array()
		for k in range(5, -1, -1):
			var kt := maxf(0.0, t - float(k) * 0.05)
			trail.append(p0.lerp(mid, kt).lerp(mid.lerp(p2, kt), kt))
		if trail.size() >= 2:
			draw_polyline(trail, Color(0.38, 0.24, 0.04, 0.28), 11.0, true)
			draw_polyline(trail, Color(1.0, 0.86, 0.34, 0.50), 5.5, true)
		for m in 4:
			var mt := maxf(0.0, t - float(m) * 0.04)
			var mp := p0.lerp(mid, mt).lerp(mid.lerp(p2, mt), mt)
			var ang := float(m) * 1.57 + t * 10.0
			var off := Vector2(cos(ang), sin(ang)) * (4.0 + float(m) * 3.0)
			var r_sz := lerpf(7.5, 3.5, float(m) / 3.0)
			var xf := Transform2D(ang, mp + off)
			var diamond := PackedVector2Array([
				xf * Vector2(0.0, -r_sz),
				xf * Vector2(r_sz * 0.65, 0.0),
				xf * Vector2(0.0, r_sz),
				xf * Vector2(-r_sz * 0.65, 0.0),
			])
			draw_colored_polygon(diamond, Color(1.0, 0.88, 0.34, 0.92 - float(m) * 0.16))
			draw_polyline(diamond, Color(1.0, 0.99, 0.88, 0.95), 1.4, true)
		if _tex_cache.has("elf_sun"):
			var tex: Texture2D = _tex_cache["elf_sun"]
			draw_set_transform(cur, t * 8.0, Vector2.ONE)
			draw_texture_rect(tex, Rect2(-18.0, -18.0, 36.0, 36.0), false, Color(1.0, 0.95, 0.68, 0.95))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	if style == "fire_strike":
		# 화염 피해: 주황/붉은 화염 혜성 + 노란 코어
		var mid := (p0 + p2) * 0.5 + Vector2(0, -30.0)
		var cur := p0.lerp(mid, t).lerp(mid.lerp(p2, t), t)
		for k in range(5, -1, -1):
			var kt := maxf(0.0, t - float(k) * 0.045)
			var tp := p0.lerp(mid, kt).lerp(mid.lerp(p2, kt), kt)
			draw_circle(tp, 12.0 - float(k) * 1.4, Color(1.0, 0.36, 0.08, 0.45 - float(k) * 0.06))
		draw_circle(cur + Vector2(2, 2), 13.0, Color(0.24, 0.05, 0.02, 0.55))
		draw_circle(cur, 14.0, Color(1.0, 0.42, 0.10, 0.55))
		draw_circle(cur, 8.5, Color(1.0, 0.86, 0.28, 0.96))
		draw_circle(cur, 4.2, Color(1.0, 0.98, 0.88, 1.0))
		return

	if style in ["sun_temple_beam", "sun_pulse", "solar_wind"]:
		# 태양 피해: 금빛 태양 잔광 볼트
		var mid := (p0 + p2) * 0.5 + Vector2(0, -24.0)
		var cur := p0.lerp(mid, t).lerp(mid.lerp(p2, t), t)
		draw_line(p0, cur, Color(1.0, 0.86, 0.28, 0.35), 14.0, true)
		draw_line(p0, cur, Color(1.0, 0.96, 0.68, 0.88), 5.0, true)
		draw_circle(cur, 11.0, Color(1.0, 0.88, 0.34, 0.65))
		draw_circle(cur, 5.5, Color(1.0, 1.0, 0.94, 1.0))
		return

	if style == "greening_row":
		# 녹지화 피해: 에메랄드 잎사귀 궤적
		var cur := p0.lerp(p2, t)
		draw_line(p0, cur, Color(0.24, 0.88, 0.48, 0.42), 10.0, true)
		draw_circle(cur, 9.0, Color(0.46, 0.98, 0.62, 0.88))
		draw_circle(cur, 4.5, Color(0.92, 1.0, 0.94, 0.98))
		return

	if style in ["purple_bolt", "thunder_strike", "default", "mage_attack"]:
		# 효과 데미지: 보라색 번개톤 짧은 bolt (구슬 없음)
		var dir := (p2 - p0)
		var dist := maxf(1.0, dir.length())
		var n_dir := dir / dist
		var perp := Vector2(-n_dir.y, n_dir.x)
		var head_u := clampf(t * 1.35, 0.0, 1.0)
		var tail_u := clampf(t * 1.35 - 0.55, 0.0, 1.0)
		var segs := 6
		var pts := PackedVector2Array()
		var seed_phase := float(int(t * 30.0)) * 2.1
		for i in range(segs + 1):
			var u := lerpf(tail_u, head_u, float(i) / float(segs))
			var pt := p0.lerp(p2, u)
			if i > 0 and i < segs:
				pt += perp * sin(float(i) * 2.7 + seed_phase) * 14.0
			pts.append(pt)
		if pts.size() >= 2:
			draw_polyline(pts, Color(0.18, 0.04, 0.28, 0.45), 16.0, true)
			draw_polyline(pts, Color(0.66, 0.26, 1.0, 0.48), 11.0, true)
			draw_polyline(pts, Color(0.84, 0.48, 1.0, 0.92), 5.0, true)
			draw_polyline(pts, Color(1.0, 0.96, 1.0, 1.0), 2.2, true)
		return

	# 일반 마법만 기존 구슬 유지
	var mid := (p0 + p2) * 0.5 + Vector2(0, -45.0)
	var cur := p0.lerp(mid, t).lerp(mid.lerp(p2, t), t)
	for k in range(1, 5):
		var kt := maxf(0.0, t - k * 0.05)
		var tail := p0.lerp(mid, kt).lerp(mid.lerp(p2, kt), kt)
		draw_circle(tail, 8.0 - k * 1.4, Color(col.r, col.g, col.b, 0.55 - k * 0.1))
	draw_circle(cur, 11.0, Color(col.r, col.g, col.b, 0.45))
	draw_circle(cur, 6.5, Color(1.0, 0.96, 1.0, 0.95))


func _draw_cleaver(cl: Dictionary, origin: Vector2) -> void:
	var t: float = clampf(float(cl["age"]) / float(cl["life"]), 0.0, 1.0)
	var base: Vector2 = cl["pos"] - origin
	var y_off := 0.0
	var rot := 0.0
	var alpha := 1.0
	if t < 0.28:
		# 빠르게 내려찍기
		var k := t / 0.28
		y_off = lerpf(-135.0, -6.0, pow(k, 2.2))
		rot = lerpf(-0.55, 0.08, k)
	elif t < 0.54:
		# 박힌 상태 유지 (임팩트 홀드)
		y_off = -6.0
		rot = 0.08
	else:
		# 칼을 들어올리며 사라짐
		var k := (t - 0.54) / 0.46
		y_off = lerpf(-6.0, -125.0, k)
		rot = lerpf(0.08, -0.35, k)
		alpha = 1.0 - k

	var pivot := base + Vector2(0, y_off)
	if _tex_cache.has("cleaver"):
		var tex: Texture2D = _tex_cache["cleaver"]
		var draw_w := 172.0
		var draw_h := draw_w * (float(tex.get_height()) / maxf(1.0, float(tex.get_width())))
		draw_set_transform(pivot, rot, Vector2.ONE)
		draw_texture_rect(tex, Rect2(-draw_w * 0.44, -draw_h * 0.55, draw_w, draw_h), false, Color(1.0, 1.0, 1.0, alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var xform := Transform2D(rot, pivot)
	# 사각형 묵직한 식칼 칼날
	var blade := PackedVector2Array([
		xform * Vector2(-46, -26),
		xform * Vector2(36, -26),
		xform * Vector2(40, 22),
		xform * Vector2(-46, 20),
	])
	draw_colored_polygon(blade, Color(0.76, 0.78, 0.82, alpha))
	# 칼날 하단 붉은 핏빛 날끝
	var edge := PackedVector2Array([
		xform * Vector2(-46, 12),
		xform * Vector2(39, 14),
		xform * Vector2(40, 22),
		xform * Vector2(-46, 20),
	])
	draw_colored_polygon(edge, Color(0.86, 0.14, 0.14, alpha * 0.92))
	# 칼날 구멍
	draw_circle(xform * Vector2(-32, -12), 5.0, Color(0.10, 0.08, 0.08, alpha))
	# 나무 손잡이
	var handle := PackedVector2Array([
		xform * Vector2(36, -16),
		xform * Vector2(76, -14),
		xform * Vector2(76, 2),
		xform * Vector2(36, 0),
	])
	draw_colored_polygon(handle, Color(0.36, 0.20, 0.12, alpha))


func _draw_fang_bite(bt: Dictionary, origin: Vector2) -> void:
	var t: float = clampf(float(bt["age"]) / float(bt["life"]), 0.0, 1.0)
	var center: Vector2 = bt["pos"] - origin
	if _tex_cache.has("fangs"):
		var tex: Texture2D = _tex_cache["fangs"]
		var sy := 1.0
		var sx := 1.0
		var alpha := 1.0
		if t < 0.32:
			# 크게 벌어졌다가 콱! 물어뜯기
			var k := t / 0.32
			sy = lerpf(1.38, 0.76, pow(k, 2.2))
			sx = lerpf(1.12, 1.04, k)
		elif t < 0.62:
			sy = 0.76
			sx = 1.04
		else:
			var k := (t - 0.62) / 0.38
			sy = lerpf(0.76, 0.96, k)
			alpha = 1.0 - k
		var draw_w := 124.0 * sx
		var draw_h := draw_w * (float(tex.get_height()) / maxf(1.0, float(tex.get_width()))) * (sy / sx)
		draw_texture_rect(tex, Rect2(center - Vector2(draw_w * 0.5, draw_h * 0.5), Vector2(draw_w, draw_h)), false, Color(1.0, 1.0, 1.0, alpha))
		return
	var gap := 0.0
	var alpha := 1.0
	if t < 0.35:
		gap = lerpf(42.0, 4.0, pow(t / 0.35, 2.0))
	elif t < 0.65:
		gap = 4.0
	else:
		var k := (t - 0.65) / 0.35
		gap = lerpf(4.0, 18.0, k)
		alpha = 1.0 - k

	var crimson := Color(0.96, 0.14, 0.18, alpha)
	var bright := Color(1.0, 0.62, 0.62, alpha)
	var offsets := [-34.0, -14.0, 14.0, 34.0]
	var lengths := [26.0, 18.0, 18.0, 26.0]
	for i in offsets.size():
		var ox: float = offsets[i]
		var fl: float = lengths[i]
		# 윗니 (아래로 찌름)
		var top_tri := PackedVector2Array([
			center + Vector2(ox - 8.0, -gap - fl),
			center + Vector2(ox + 8.0, -gap - fl),
			center + Vector2(ox, -gap + 4.0),
		])
		draw_colored_polygon(top_tri, crimson)
		draw_polyline(top_tri, bright, 1.5)
		# 아랫니 (위로 찌름)
		var bot_tri := PackedVector2Array([
			center + Vector2(ox - 8.0, gap + fl),
			center + Vector2(ox + 8.0, gap + fl),
			center + Vector2(ox, gap - 4.0),
		])
		draw_colored_polygon(bot_tri, crimson)
		draw_polyline(bot_tri, bright, 1.5)


func _draw_rusty_hook(hk: Dictionary, origin: Vector2) -> void:
	var start: Vector2 = hk["from"] - origin
	var tip: Vector2 = hk["tip"] - origin
	var length := start.distance_to(tip)
	if length < 2.0:
		return
	var angle := (tip - start).angle()
	var dark := Color("#21191a")
	var steel := Color("#bf8550")
	var glint := Color("#fff1c9")
	draw_set_transform(start, angle)
	draw_line(Vector2.ZERO, Vector2(length, 0), dark, 6.0, true)
	# 고리 간격을 고정하고 감기는 쪽에서만 남은 길이를 줄인다.
	for i in int(length / 13.0):
		var x := length - 7.0 - i * 13.0
		var h := 4.0 if i % 2 == 0 else 1.6
		var a := Vector2(x - 4.0, -h)
		var b := Vector2(x + 4.0, -h)
		var link := PackedVector2Array([a, b, Vector2(x + 8, 0), Vector2(b.x, h), Vector2(a.x, h), Vector2(x - 8, 0), a])
		draw_polyline(link, dark, 5.0, true)
		draw_polyline(link, steel, 2.8, true)
		draw_line(a, b, glint, 1.8, true)

	draw_set_transform(tip, angle)
	var hook := PackedVector2Array([Vector2(-8, 0), Vector2(6, 0), Vector2(12, -5), Vector2(12, -13), Vector2(6, -18), Vector2(-2, -16)])
	draw_polyline(hook, dark, 10.0, true)
	draw_polyline(hook, Color("#a97343"), 6.5, true)
	draw_polyline(hook, Color("#f0e7cf"), 2.5, true)
	draw_colored_polygon(PackedVector2Array([Vector2(2,-22), Vector2(-10,-12), Vector2(4,-12)]), glint)
	draw_circle(Vector2(-6, 0), 5.0, dark)
	draw_circle(Vector2(-6, 0), 3.0, glint)
	draw_set_transform(Vector2.ZERO)


func _draw_giant_hammer(hm: Dictionary, origin: Vector2) -> void:
	var t: float = clampf(float(hm["age"]) / float(hm["life"]), 0.0, 1.0)
	var base: Vector2 = hm["pos"] - origin
	var y_off := 0.0
	var scale_f := 1.0
	var alpha := 1.0
	if t < 0.26:
		var k := t / 0.26
		y_off = lerpf(-165.0, 0.0, pow(k, 2.4))
		scale_f = lerpf(1.35, 1.0, k)
	elif t < 0.62:
		y_off = 0.0
		scale_f = 1.0
	else:
		var k := (t - 0.62) / 0.38
		y_off = lerpf(0.0, -45.0, k)
		alpha = 1.0 - k

	var c := base + Vector2(0, y_off)
	if _tex_cache.has("hammer"):
		var tex: Texture2D = _tex_cache["hammer"]
		var draw_h := 168.0 * scale_f
		var draw_w := draw_h * (float(tex.get_width()) / maxf(1.0, float(tex.get_height())))
		draw_texture_rect(tex, Rect2(c - Vector2(draw_w * 0.5, draw_h * 0.68), Vector2(draw_w, draw_h)), false, Color(1.0, 1.0, 1.0, alpha))
		return
	# 카드를 완전히 덮는 거대한 강철 망치 머리 (116 x 76)
	var hw := 58.0 * scale_f
	var hh := 38.0 * scale_f
	# 망치 자루
	draw_rect(Rect2(c + Vector2(-9.0 * scale_f, -hh - 48.0 * scale_f), Vector2(18.0 * scale_f, 52.0 * scale_f)), Color(0.42, 0.26, 0.14, alpha), true)
	# 망치 본체
	var head_rect := Rect2(c - Vector2(hw, hh), Vector2(hw * 2.0, hh * 2.0))
	draw_rect(head_rect, Color(0.36, 0.38, 0.44, alpha), true)
	draw_rect(head_rect, Color(0.92, 0.72, 0.28, alpha), false, 3.5)
	# 중앙 드워프 황금 톱니 문양
	_draw_gear(c, 16.0 * scale_f, t * 2.5, Color(0.90, 0.68, 0.24, alpha), Color(0.24, 0.18, 0.10, alpha))


func _draw_growth_vortex(vx: Dictionary, origin: Vector2) -> void:
	# 거꾸로 뒤집힌 연한 녹색 토네이도 (아래가 넓고 위로 갈수록 좁아지며 상승하는 나선 회오리)
	var t: float = clampf(float(vx["age"]) / float(vx["life"]), 0.0, 1.0)
	var base: Vector2 = vx["pos"] - origin + Vector2(0.0, 36.0)
	var rise_progress: float = minf(1.0, t / 0.52)
	var fade: float = 1.0 if t < 0.62 else (1.0 - (t - 0.62) / 0.38)
	var max_h: float = 128.0 * ease(rise_progress, 0.45)
	var spin: float = t * 14.0

	# 바닥 연녹색 빛 원판
	draw_set_transform(base, 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 46.0 * (0.7 + 0.3 * rise_progress), Color(0.58, 0.98, 0.70, 0.28 * fade))
	draw_arc(Vector2.ZERO, 44.0, 0.0, TAU, 24, Color(0.76, 1.0, 0.82, 0.65 * fade), 2.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 3가닥 나선 리본 (아래 반경 46px → 위 꼭대기 반경 4px)
	var steps := 32
	for strand in 3:
		var phase := float(strand) * (TAU / 3.0)
		var pts := PackedVector2Array()
		for i in range(steps + 1):
			var u := float(i) / float(steps)
			var y := -u * max_h
			var rad := lerpf(46.0, 4.0, pow(u, 0.85))
			var ang := spin + phase + u * TAU * 2.6
			var x := cos(ang) * rad
			var y_persp := y + sin(ang) * rad * 0.24
			pts.append(base + Vector2(x, y_persp))
		if pts.size() >= 2:
			draw_polyline(pts, Color(0.46, 0.96, 0.62, 0.38 * fade), 9.0, true)
			draw_polyline(pts, Color(0.70, 1.0, 0.78, 0.82 * fade), 4.2, true)
			draw_polyline(pts, Color(0.92, 1.0, 0.94, 0.75 * fade), 1.8, true)

	# 상승하며 감겨 올라가는 반투명 수평 기류 링
	for k in 5:
		var u := fmod(float(k) * 0.22 + t * 1.4, 1.0)
		var y := -u * max_h
		var rad := lerpf(44.0, 6.0, pow(u, 0.85))
		var ring_alpha := sin(u * PI) * 0.55 * fade
		draw_set_transform(base + Vector2(0.0, y), 0.0, Vector2(1.0, 0.34))
		draw_arc(Vector2.ZERO, rad, 0.0, TAU, 20, Color(0.74, 1.0, 0.82, ring_alpha), 2.4)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_wind_spirit(ws: Dictionary, origin: Vector2) -> void:
	# 바람 사제 정령 소환: 청백색 나선 기류 3가닥 + 위로 떠오르는 반투명 정령 실루엣 (원형 링/초록 금지)
	var t: float = clampf(float(ws["age"]) / float(ws["life"]), 0.0, 1.0)
	var base: Vector2 = ws["pos"] - origin + Vector2(0.0, 28.0)
	var fade: float = sin(minf(1.0, t / 0.18) * (PI * 0.5)) * (1.0 if t < 0.65 else (1.0 - (t - 0.65) / 0.35))
	var rise_h: float = 110.0 * ease(minf(1.0, t / 0.72), 0.45)
	var spin: float = t * 13.5

	# 1) 그림자 (바닥 어두운 청남색 타원)
	draw_set_transform(base, 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 34.0 * (1.0 - t * 0.25), Color(0.04, 0.10, 0.18, 0.38 * fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2) 글로우 + 3) 나선 기류 3가닥 (청백색 계열)
	var steps := 28
	for strand in 3:
		var phase := float(strand) * (TAU / 3.0)
		var pts := PackedVector2Array()
		for i in range(steps + 1):
			var u := float(i) / float(steps)
			var y := -u * rise_h
			var rad := lerpf(36.0, 10.0, u) + sin(u * PI * 2.0 + t * 8.0) * 4.0
			var ang := spin + phase + u * TAU * 2.1
			pts.append(base + Vector2(cos(ang) * rad, y + sin(ang) * rad * 0.22))
		if pts.size() >= 2:
			draw_polyline(pts, Color(0.18, 0.42, 0.62, 0.24 * fade), 11.0, true)
			draw_polyline(pts, Color(0.62, 0.92, 1.0, 0.42 * fade), 7.5, true)
			draw_polyline(pts, Color(0.76, 0.96, 1.0, 0.88 * fade), 3.4, true)
			draw_polyline(pts, Color(0.95, 0.99, 1.0, 0.92 * fade), 1.4, true)

	# 3~4) 위로 떠오르는 반투명 정령 실루엣 + 하이라이트
	var spirit_y := lerpf(-12.0, -78.0, ease(minf(1.0, t / 0.85), 0.5))
	var sp_pos := base + Vector2(sin(t * 7.0) * 6.0, spirit_y)
	draw_circle(sp_pos + Vector2(0.0, 4.0), 26.0, Color(0.46, 0.86, 1.0, 0.22 * fade))
	var cloak := PackedVector2Array([
		sp_pos + Vector2(0.0, -22.0),
		sp_pos + Vector2(15.0, -2.0),
		sp_pos + Vector2(18.0, 22.0),
		sp_pos + Vector2(6.0, 14.0),
		sp_pos + Vector2(0.0, 26.0),
		sp_pos + Vector2(-6.0, 14.0),
		sp_pos + Vector2(-18.0, 22.0),
		sp_pos + Vector2(-15.0, -2.0),
	])
	draw_colored_polygon(cloak, Color(0.62, 0.92, 1.0, 0.54 * fade))
	draw_polyline(cloak, Color(0.92, 0.98, 1.0, 0.82 * fade), 1.8, true)
	draw_circle(sp_pos + Vector2(0.0, -14.0), 10.5, Color(0.78, 0.96, 1.0, 0.72 * fade))
	draw_circle(sp_pos + Vector2(0.0, -14.0), 6.0, Color(0.96, 0.99, 1.0, 0.92 * fade))
	# 정령의 빛나는 두 눈
	draw_circle(sp_pos + Vector2(-3.5, -14.5), 1.8, Color(1.0, 1.0, 1.0, 0.98 * fade))
	draw_circle(sp_pos + Vector2(3.5, -14.5), 1.8, Color(1.0, 1.0, 1.0, 0.98 * fade))


func _draw_seed_plant(sp: Dictionary, origin: Vector2) -> void:
	# 나무 사제 씨앗 심기: 갈색 흙 둔덕 + 갈색 먼지 링 + 새싹 3잎이 0.35초 동안 땅에서 위로 자람 (나선 회오리/초록 파동 금지)
	var t: float = clampf(float(sp["age"]) / float(sp["life"]), 0.0, 1.0)
	var base: Vector2 = sp["pos"] - origin + Vector2(0.0, 24.0)
	var grow_t: float = ease(minf(1.0, float(sp["age"]) / 0.35), 0.42)
	var fade: float = 1.0 if t < 0.72 else (1.0 - (t - 0.72) / 0.28)

	# 1) 그림자 (어두운 흙 그림자)
	draw_set_transform(base + Vector2(0.0, 3.0), 0.0, Vector2(1.0, 0.38))
	draw_circle(Vector2.ZERO, 34.0, Color(0.14, 0.09, 0.05, 0.48 * fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2) 글로우 / 갈색 먼지 링 (타원형으로 바닥에 퍼짐)
	var dust_r := lerpf(16.0, 56.0, ease(minf(1.0, t / 0.7), 0.5))
	var dust_a := (1.0 - minf(1.0, t / 0.85)) * 0.72
	draw_set_transform(base, 0.0, Vector2(1.0, 0.40))
	draw_arc(Vector2.ZERO, dust_r, 0.0, TAU, 24, Color(0.54, 0.39, 0.24, dust_a), lerpf(7.0, 2.0, t))
	draw_circle(Vector2.ZERO, 24.0, Color(0.42, 0.30, 0.18, 0.55 * fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 3) 흙 둔덕 본체
	var mound := PackedVector2Array([
		base + Vector2(-24.0, 4.0),
		base + Vector2(-14.0, -7.0),
		base + Vector2(0.0, -10.0),
		base + Vector2(14.0, -7.0),
		base + Vector2(24.0, 4.0),
	])
	draw_colored_polygon(mound, Color(0.42, 0.30, 0.18, 0.95 * fade))
	draw_polyline(mound, Color(0.28, 0.19, 0.11, 0.90 * fade), 2.0, true)

	# 3~4) 땅에서 위로 자라는 새싹 줄기 + 3잎 + 하이라이트
	var stem_h := 44.0 * grow_t
	var tip := base + Vector2(0.0, -6.0 - stem_h)
	var stem_pts := PackedVector2Array([
		base + Vector2(0.0, -4.0),
		base + Vector2(-2.0 * grow_t, -4.0 - stem_h * 0.5),
		tip,
	])
	draw_polyline(stem_pts, Color(0.22, 0.34, 0.12, 0.90 * fade), 6.0, true)
	draw_polyline(stem_pts, Color(0.52, 0.76, 0.28, 0.98 * fade), 3.6, true)

	var leaf_sc := clampf((grow_t - 0.18) / 0.82, 0.0, 1.0)
	if leaf_sc > 0.02:
		for side: float in [-1.0, 1.0]:
			var l_base: Vector2 = tip + Vector2(0.0, 6.0 * leaf_sc)
			var l_tip: Vector2 = l_base + Vector2(side * 22.0 * leaf_sc, -12.0 * leaf_sc)
			var leaf_poly := PackedVector2Array([
				l_base,
				l_base + Vector2(side * 10.0 * leaf_sc, -13.0 * leaf_sc),
				l_tip,
				l_base + Vector2(side * 11.0 * leaf_sc, 1.0 * leaf_sc),
			])
			draw_colored_polygon(leaf_poly, Color(0.48, 0.74, 0.24, 0.96 * fade))
			draw_polyline(leaf_poly, Color(0.26, 0.40, 0.12, 0.85 * fade), 1.6, true)
			draw_line(l_base, l_tip.lerp(l_base, 0.25), Color(0.86, 0.98, 0.60, 0.88 * fade), 1.5, true)
		# 중앙 새순 잎
		var bud_tip := tip + Vector2(0.0, -16.0 * leaf_sc)
		var bud_poly := PackedVector2Array([
			tip,
			tip + Vector2(-5.5 * leaf_sc, -9.0 * leaf_sc),
			bud_tip,
			tip + Vector2(5.5 * leaf_sc, -9.0 * leaf_sc),
		])
		draw_colored_polygon(bud_poly, Color(0.66, 0.90, 0.36, 0.96 * fade))
		draw_line(tip, bud_tip, Color(0.92, 1.0, 0.72, 0.90 * fade), 1.4, true)


# ============================================================
# 시그니처 연출 공개 API
# ============================================================

func play_screen_flash(color: Color, alpha: float = 0.28, duration: float = 0.18) -> void:
	_flashes.append({
		"color": color,
		"alpha": alpha * flash_scale,
		"age": 0.0,
		"life": maxf(0.06, duration),
	})
	queue_redraw()


## 도살 / 해체: 푸줏간 고기 식칼이 내려찍고 들어올리는 모션
func play_cleaver_chop(global_pos: Vector2, on_lift_cb: Callable = Callable()) -> void:
	_cleavers.append({"pos": global_pos, "age": 0.0, "life": 0.56})
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(0.16)).timeout
	_spawn_ring(global_pos, 10.0, 56.0, Color(0.92, 0.12, 0.14), 0.28, 6.0)
	_spawn_burst(global_pos, 20, Color(0.86, 0.08, 0.10), 80.0, 220.0, 0.38, 5.2, 260.0)
	await get_tree().create_timer(_vfx_dur(0.14)).timeout
	if on_lift_cb.is_valid():
		on_lift_cb.call()
	await get_tree().create_timer(_vfx_dur(0.24)).timeout


## 해체 / 흡혈(흡수): 맹수의 붉은 이빨 물어뜯는 모션
func play_fang_bite(global_pos: Vector2) -> void:
	_bites.append({"pos": global_pos, "age": 0.0, "life": 0.42})
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(0.14)).timeout
	_spawn_ring(global_pos, 8.0, 48.0, Color(0.98, 0.16, 0.20), 0.26, 5.0)
	_spawn_burst(global_pos, 16, Color(0.94, 0.12, 0.16), 60.0, 175.0, 0.34, 4.6, 180.0)
	await get_tree().create_timer(_vfx_dur(0.24)).timeout


## 갈고리 처형: 녹슨 갈고리 발사 → 톱니 감기는 소리와 함께 끌어당김 → 붉은 물감 잔상 + 푸슉!
func play_hook_execute(from_global: Vector2, to_global: Vector2, target_token: Control, sound_mgr: SoundManager) -> void:
	var pull_dest := from_global.lerp(to_global, 0.18)
	await _play_hook_pull(from_global, to_global, pull_dest, target_token, sound_mgr, true)


## 갈고리 그랩: 갈고리 발사 → 톱니/윈치 소리 → 목적지까지 끌어당김 (황금 링/먼지만 연출)
func play_hook_grab(from_global: Vector2, target_origin: Vector2, dest_global: Vector2, target_token: Control, sound_mgr: SoundManager, source: Control = null) -> void:
	await _play_hook_pull(from_global, target_origin, dest_global, target_token, sound_mgr, false, source)


func _play_hook_pull(from_global: Vector2, target_origin: Vector2, dest_global: Vector2, target_token: Control, sound_mgr: SoundManager, is_execute: bool, source: Control = null) -> void:
	var dir := from_global.direction_to(target_origin)
	var grip := -dir * 29.0
	var start := from_global + dir * 28.0
	var contact := target_origin + grip
	var rate := _vfx_dur(1.0)
	if not is_execute and is_instance_valid(source):
		var rest := source.global_position
		var recoil := create_tween()
		recoil.tween_property(source, "global_position", rest - dir * 9.0, 0.075 * rate).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		recoil.tween_property(source, "global_position", rest, 0.05 * rate)
		await recoil.finished

	var hook := {"from": start, "tip": start}
	_hooks.append(hook)
	if is_instance_valid(sound_mgr):
		sound_mgr.play_sfx("gear_winch" if is_execute else "grab_chain", 0.03, 2.0)
	var flight := create_tween()
	flight.tween_method(func(p: Vector2) -> void:
		hook["tip"] = p
		queue_redraw()
	, start, contact, 0.15 * rate)
	await flight.finished
	if not is_execute and is_instance_valid(sound_mgr):
		sound_mgr.play_sfx("grab_latch", 0.03, 2.0)
	_spawn_burst(contact, 10, Color("#ffe3a1"), 70.0, 185.0, 0.16, 2.6, 140.0)
	_spawn_ring(contact, 4.0, 23.0, Color("#fff1ce"), 0.12, 2.5)
	# 하나의 중심 좌표로 기물과 갈고리를 함께 이동한다.
	var pull := create_tween()
	pull.tween_interval(0.055 * rate)
	pull.tween_method(func(center: Vector2) -> void:
		if is_instance_valid(target_token):
			target_token.global_position = center - target_token.size * 0.5
		hook["tip"] = center + grip
		queue_redraw()
	, target_origin, dest_global, 0.32 * rate).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await pull.finished
	_hooks.erase(hook)
	queue_redraw()

	if is_execute:
		# 종료 시 붉은 물감 튀긴 잔상 + 푸슉!
		if sound_mgr != null:
			sound_mgr.play_sfx("blood_splat", 0.04, 3.0)
		var blobs: Array[Dictionary] = []
		for _i in 14:
			var ang := randf() * TAU
			var dist := randf_range(6.0, 46.0)
			blobs.append({"off": Vector2(cos(ang), sin(ang)) * dist, "rad": randf_range(4.0, 12.0)})
		_splatters.append({"pos": dest_global, "blobs": blobs, "age": 0.0, "life": 0.95})
		_spawn_burst(dest_global, 28, Color(0.84, 0.06, 0.08), 90.0, 260.0, 0.46, 5.5, 220.0)
		play_screen_flash(Color(0.85, 0.06, 0.08), 0.24, 0.22)
	else:
		spawn_landing_dust(dest_global + Vector2(0, 23))
		_spawn_ring(dest_global, 14.0, 48.0, Color(0.95, 0.78, 0.34, 0.85), 0.32, 3.0)
		_spawn_burst(dest_global, 12, Color(0.82, 0.72, 0.54), 50.0, 140.0, 0.34, 3.6, 120.0)
	queue_redraw()


func _spawn_sprite_burst(key: String, pos: Vector2, s0: float, s1: float, life: float, rot_spd: float = 2.6, col: Color = Color.WHITE, pulse_alpha: bool = false) -> void:
	_sprite_bursts.append({
		"key": key,
		"pos": pos,
		"s0": s0,
		"s1": s1,
		"rot0": randf() * TAU,
		"rot_spd": rot_spd,
		"color": col,
		"pulse_alpha": pulse_alpha,
		"age": 0.0,
		"life": maxf(0.1, life),
	})
	queue_redraw()


## 트리로드 엘프: 나무 성장 시 그 칸에 상승하는 거꾸로 뒤집힌 연녹색 나선 회오리 + 에메랄드 잎사귀 스프라이트
func play_tree_growth_vortex(global_pos: Vector2) -> void:
	_vortexes.append({"pos": global_pos, "age": 0.0, "life": 0.78})
	_spawn_sprite_burst("elf_leaf", global_pos, 0.30, 1.18, 0.74, 3.8, Color(0.88, 1.0, 0.92, 0.95), true)
	for _i in 20:
		var ang := randf() * TAU
		var rad := randf_range(12.0, 42.0)
		_particles.append({
			"pos": global_pos + Vector2(cos(ang) * rad, 28.0 + sin(ang) * 10.0),
			"vel": Vector2(cos(ang + 1.4) * 38.0, randf_range(-195.0, -110.0)),
			"color": Color(0.66, 1.0, 0.76).lightened(randf_range(-0.08, 0.16)),
			"age": 0.0,
			"life": randf_range(0.45, 0.76),
			"size": randf_range(3.5, 6.0),
			"gravity": -35.0,
		})
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(0.46)).timeout


## 바람 사제 정령 소환: 청백색 나선 기류 3가닥 + 떠오르는 정령 실루엣 + 바람 입자 14개 (원형 링/초록 금지)
func play_wind_spirit_summon(center: Vector2) -> void:
	_wind_spirits.append({"pos": center, "age": 0.0, "life": 0.54})
	for _i in 14:
		var ang := randf() * TAU
		var rad := randf_range(8.0, 32.0)
		_particles.append({
			"pos": center + Vector2(cos(ang) * rad, 24.0 + sin(ang) * 8.0),
			"vel": Vector2(cos(ang + 1.35) * 44.0, randf_range(-190.0, -95.0)),
			"color": Color(0.62, 0.92, 1.0).lightened(randf_range(0.0, 0.24)),
			"age": 0.0,
			"life": randf_range(0.36, 0.56),
			"size": randf_range(3.0, 5.2),
			"gravity": -30.0,
		})
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(0.40)).timeout


## 나무 사제 씨앗 심기: 흙 갈색 파편 + 갈색 먼지 링 + 0.35초 새싹 3잎 성장 (나선 회오리/초록 파동 금지)
func play_seed_plant(center: Vector2, duration: float = 0.38) -> void:
	_seed_plants.append({"pos": center, "age": 0.0, "life": maxf(0.18, duration + 0.14)})
	for _i in 12:
		var ang := randf_range(-PI * 0.9, -PI * 0.1)
		var spd := randf_range(85.0, 195.0)
		_debris.append({
			"kind": "soil",
			"pos": center + Vector2(randf_range(-12.0, 12.0), 18.0),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd - 35.0),
			"rot": randf() * TAU,
			"rot_spd": randf_range(-10.0, 10.0),
			"size": randf_range(5.5, 9.5),
			"gravity": 460.0,
			"age": 0.0,
			"life": randf_range(0.36, 0.52),
		})
	for _i in 10:
		var ang := randf() * TAU
		_particles.append({
			"pos": center + Vector2(cos(ang) * 14.0, 22.0),
			"vel": Vector2(cos(ang) * randf_range(40.0, 95.0), randf_range(-45.0, -15.0)),
			"color": Color(0.42, 0.30, 0.18).lightened(randf_range(0.0, 0.18)),
			"age": 0.0,
			"life": randf_range(0.28, 0.44),
			"size": randf_range(3.0, 5.2),
			"gravity": 90.0,
		})
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(duration)).timeout


## 귀환 나무 소환: 초록 소용돌이 관문이 짧게 열리고 그 자리에서 씨앗 나무가 자람
func play_return_tree(center: Vector2) -> void:
	_spawn_ring(center + Vector2(0, 16.0), 10.0, 48.0, Color(0.28, 0.96, 0.56), 0.34, 5.0)
	_spawn_sprite_burst("elf_leaf", center, 0.24, 0.88, 0.40, 3.6, Color(0.84, 1.0, 0.90, 0.92), true)
	_seed_plants.append({"pos": center, "age": 0.0, "life": 0.42})
	_spawn_burst(center, 14, Color(0.42, 0.98, 0.60), 55.0, 145.0, 0.38, 4.2, -35.0)
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(0.28)).timeout


## 차량기지 열차 부활: 잔해 위에 톱니/스파크가 모여 열차가 조립되며 일어남
func play_rail_revive(center: Vector2) -> void:
	_spawn_ring(center, 54.0, 14.0, Color(1.0, 0.84, 0.32), 0.26, 5.5)
	_spawn_sprite_burst("gear", center, 0.28, 0.95, 0.42, 6.0, Color(1.0, 0.88, 0.52, 0.94), true)
	for i: int in 8:
		var ang := float(i) * TAU / 8.0
		var start_p := center + Vector2(cos(ang), sin(ang)) * 46.0
		_particles.append({
			"pos": start_p,
			"vel": (center - start_p) * 3.8,
			"color": Color(1.0, 0.86, 0.36) if i % 2 == 0 else Color(0.54, 0.96, 0.92),
			"age": 0.0,
			"life": 0.26,
			"size": 4.2,
			"gravity": -20.0,
		})
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(0.26)).timeout
	_spawn_ring(center, 14.0, 56.0, Color(0.98, 0.80, 0.30), 0.28, 5.5)
	_spawn_burst(center, 12, Color(1.0, 0.86, 0.40), 70.0, 175.0, 0.30, 4.0, 120.0)
	queue_redraw()


## 트리로드 엘프: 프로모션 & 액티브 발동 시 필드 전반 에메랄드 파동 + 자연 잎사귀 룬 확산
func play_emerald_wave(board_center: Vector2, max_radius: float = 340.0, with_flash: bool = true) -> void:
	if _emerald_wave_cooldown > 0.0:
		return
	_emerald_wave_cooldown = 0.25
	_spawn_ring(board_center, 24.0, max_radius, Color(0.18, 0.95, 0.54, 0.95), 0.58, 9.0)
	_spawn_ring(board_center, 10.0, max_radius * 0.78, Color(0.62, 1.0, 0.78, 0.85), 0.48, 5.5)
	_spawn_sprite_burst("elf_leaf", board_center, 0.55, 2.85, 0.72, 2.8, Color(0.82, 1.0, 0.88, 0.85), false)
	_spawn_sprite_burst("elf_sun", board_center, 0.35, 1.95, 0.60, -1.8, Color(1.0, 0.96, 0.74, 0.70), true)
	for _i in 26:
		var ang := randf() * TAU
		var spd := randf_range(120.0, 320.0)
		_particles.append({
			"pos": board_center + Vector2(cos(ang), sin(ang)) * randf_range(10.0, 40.0),
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"color": Color(0.24, 0.98, 0.58).lightened(randf_range(-0.1, 0.25)),
			"age": 0.0,
			"life": randf_range(0.45, 0.75),
			"size": randf_range(4.0, 7.0),
			"gravity": -15.0,
		})
	if with_flash:
		play_screen_flash(Color(0.16, 0.92, 0.52), 0.16, 0.24)
	queue_redraw()


## 조종사 드워프: 건물 파괴 시 카드를 완전히 덮는 거대 망치 강타 + 톱니바퀴·나사 비산
func play_dwarf_hammer_smash(global_pos: Vector2, sound_mgr: SoundManager) -> void:
	_hammers.append({"pos": global_pos, "age": 0.0, "life": 0.62})
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(0.16)).timeout

	if sound_mgr != null:
		sound_mgr.play_sfx("hammer_smash", 0.04, 3.0)
	_spawn_ring(global_pos, 18.0, 88.0, Color(0.98, 0.76, 0.24), 0.36, 7.0)
	_spawn_burst(global_pos, 20, Color(1.0, 0.78, 0.26), 110.0, 260.0, 0.40, 4.5, 240.0)
	play_screen_flash(Color(1.0, 0.76, 0.24), 0.20, 0.18)
	# 충돌 지점에서 바닥 균열과 짧은 증기 분출
	for side in [-1.0, 1.0]:
		var crack_start := global_pos + Vector2(side * 4.0, 12.0)
		var crack_end := crack_start + Vector2(side * randf_range(24.0, 38.0), randf_range(18.0, 30.0))
		_spawn_burst(crack_end, 5, Color("#a7aeb0"), 30.0, 90.0, 0.28, 2.8, 85.0)
		_spawn_ring(crack_start, 3.0, 16.0, Color("#d6a64e"), 0.24, 2.0)
	for side in [-1.0, 1.0]:
		_spawn_burst(global_pos + Vector2(side * 12.0, 20.0), 4, Color("#c5d0d2"), 24.0, 62.0, 0.42, 4.0, -50.0)

	# 톱니바퀴와 나사가 사방으로 날아감
	for i in 12:
		var ang := randf() * TAU
		var spd := randf_range(120.0, 290.0)
		_debris.append({
			"kind": "gear" if i % 2 == 0 else "bolt",
			"pos": global_pos + Vector2(randf_range(-16, 16), randf_range(-16, 16)),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd - 90.0),
			"rot": randf() * TAU,
			"rot_spd": randf_range(-10.0, 10.0),
			"size": randf_range(8.0, 14.0) if i % 2 == 0 else randf_range(7.0, 11.0),
			"gravity": 420.0,
			"age": 0.0,
			"life": randf_range(0.55, 0.85),
		})
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(0.24)).timeout


## 근접 충돌 임팩트: 흰 코어 플래시 + 빠른 이중 링 + 방향성 속도선 4~6개
func play_impact(global_pos: Vector2, dir: Vector2 = Vector2.RIGHT, power: float = 1.0) -> void:
	var pwr := clampf(power, 0.7, 1.8)
	var base_dir := dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	var base_ang := base_dir.angle()

	# 빠른 이중 링 (흰 코어 링 + 황금/주황 외곽 충격파)
	_spawn_ring(global_pos, 6.0, 44.0 * pwr, Color(1.0, 1.0, 1.0, 0.96), 0.15, 6.0 * pwr)
	_spawn_ring(global_pos, 14.0, 74.0 * pwr, Color(1.0, 0.84, 0.34, 0.90), 0.22, 4.5 * pwr)

	# 속도선 5개 (공격 진행 방향 부채꼴 + 방사형 강조)
	var line_count := 5 if pwr < 1.25 else 6
	var lines: Array[Dictionary] = []
	for i in line_count:
		var spread := lerpf(-1.05, 1.05, float(i) / maxf(1.0, float(line_count - 1))) + randf_range(-0.14, 0.14)
		var ang := base_ang + spread
		lines.append({
			"ang": ang,
			"r0": randf_range(12.0, 22.0) * pwr,
			"len": randf_range(28.0, 52.0) * pwr,
			"width": randf_range(2.6, 4.4) * pwr,
		})

	_impacts.append({
		"pos": global_pos,
		"power": pwr,
		"lines": lines,
		"age": 0.0,
		"life": 0.18,
	})
	queue_redraw()


func _draw_impact(imp: Dictionary, origin: Vector2) -> void:
	var t: float = clampf(float(imp["age"]) / float(imp["life"]), 0.0, 1.0)
	var center: Vector2 = imp["pos"] - origin
	var pwr: float = float(imp["power"])
	var alpha: float = 1.0 - pow(t, 1.6)

	# 흰색 코어 플래시 (순간적으로 밝고 빠르게 수축)
	var core_r := lerpf(24.0 * pwr, 4.0, pow(t, 0.7))
	draw_circle(center, core_r * 1.25, Color(1.0, 0.92, 0.56, alpha * 0.55))
	draw_circle(center, core_r, Color(1.0, 1.0, 1.0, alpha * 0.96))

	# 속도선
	for ln in imp["lines"]:
		var ang: float = float(ln["ang"])
		var dv := Vector2(cos(ang), sin(ang))
		var start_r := float(ln["r0"]) + t * 26.0 * pwr
		var end_r := start_r + float(ln["len"]) * (1.0 - t * 0.45)
		var w := maxf(1.0, float(ln["width"]) * (1.0 - t * 0.7))
		draw_line(center + dv * start_r, center + dv * end_r, Color(1.0, 0.98, 0.88, alpha), w, true)


# ============================================================
# 2단계 차별화 VFX: 직선 광선 / 수직 번개 / 바람 스윕 / 버프 기둥 / 디버프 속박
# ============================================================

func _draw_beam(bm: Dictionary, origin: Vector2) -> void:
	var t: float = clampf(float(bm["age"]) / float(bm["life"]), 0.0, 1.0)
	var p0: Vector2 = bm["from"] - origin
	var p1: Vector2 = bm["to"] - origin
	var col: Color = bm["color"]
	var base_w: float = float(bm.get("width", 22.0))
	var head_t: float = minf(1.0, t / 0.24)
	var cur_end: Vector2 = p0.lerp(p1, ease(head_t, 0.35))
	var fade: float = 1.0 if t < 0.40 else (1.0 - (t - 0.40) / 0.60)
	var w_scale: float = lerpf(1.15, 0.35, t)

	draw_line(p0, cur_end, Color(col.r, col.g, col.b, 0.28 * fade), base_w * 1.45 * w_scale, true)
	draw_line(p0, cur_end, Color(col.r, col.g, col.b, 0.78 * fade), base_w * 0.72 * w_scale, true)
	draw_line(p0, cur_end, Color(1.0, 0.99, 0.92, 0.96 * fade), maxf(2.0, base_w * 0.28 * w_scale), true)
	draw_circle(p0, base_w * 0.68 * fade, Color(1.0, 0.96, 0.74, 0.72 * fade))
	draw_circle(cur_end, base_w * 0.78 * fade, Color(1.0, 0.98, 0.86, 0.85 * fade))


func _draw_sun_laser(sl: Dictionary, origin: Vector2) -> void:
	# 3단계 태양 광선: 1) charge 0.08초 -> 2) beam 0.18초 -> 3) impact 0.22초
	var age: float = float(sl["age"])
	var p0: Vector2 = sl["from"] - origin
	var p1: Vector2 = sl["to"] - origin

	if age < 0.08:
		var ck := clampf(age / 0.08, 0.0, 1.0)
		var r_orb := lerpf(4.0, 26.0, ease(ck, 0.45))
		draw_circle(p0, r_orb * 1.45, Color(0.32, 0.20, 0.02, 0.28))
		draw_circle(p0, r_orb * 1.20, Color(1.0, 0.86, 0.30, 0.42))
		draw_circle(p0, r_orb * 0.72, Color(1.0, 0.94, 0.56, 0.88))
		draw_circle(p0, r_orb * 0.38, Color(1.0, 1.0, 0.94, 1.0))
		return

	var beam_fade := 1.0
	if age >= 0.26:
		beam_fade = clampf(1.0 - (age - 0.26) / 0.22, 0.0, 1.0)

	# 2) beam 구간: draw_polyline + draw_circle 조합으로 두꺼운 레이저 & 벌브감
	if beam_fade > 0.01:
		var pts := PackedVector2Array()
		var segs := 10
		for i in range(segs + 1):
			pts.append(p0.lerp(p1, float(i) / float(segs)))
		# 그림자/대비 외곽 → 외곽 glow 42px(alpha 0.18) → 중간 22px(alpha 0.55) → 코어 10px
		draw_polyline(pts, Color(0.28, 0.16, 0.02, 0.14 * beam_fade), 50.0, true)
		draw_polyline(pts, Color(1.0, 0.84, 0.24, 0.18 * beam_fade), 42.0, true)
		draw_polyline(pts, Color(1.0, 0.90, 0.38, 0.55 * beam_fade), 22.0, true)
		draw_polyline(pts, Color(1.0, 1.0, 0.92, 1.0 * beam_fade), 10.0, true)
		# 양끝 벌브 캡
		draw_circle(p0, 22.0, Color(1.0, 0.86, 0.28, 0.24 * beam_fade))
		draw_circle(p0, 12.0, Color(1.0, 1.0, 0.92, 0.95 * beam_fade))
		draw_circle(p1, 24.0, Color(1.0, 0.86, 0.28, 0.28 * beam_fade))
		draw_circle(p1, 13.0, Color(1.0, 1.0, 0.92, 0.98 * beam_fade))
		# 궤적 위 에너지 노드 6개 전진
		var flow_t := clampf((age - 0.08) / 0.18, 0.0, 1.5)
		for k in 6:
			var u := fmod(float(k) / 6.0 + flow_t * 0.85, 1.0)
			var npos := p0.lerp(p1, u)
			draw_circle(npos, 16.0, Color(1.0, 0.88, 0.34, 0.36 * beam_fade))
			draw_circle(npos, 8.5, Color(1.0, 1.0, 0.94, 0.92 * beam_fade))

	# 3) impact 구간: 끝점 8방향 star flare
	if age >= 0.24:
		var ik := clampf((age - 0.24) / 0.24, 0.0, 1.0)
		var flare_a := sin(ik * PI) if ik < 0.5 else (1.0 - ik) * 1.4
		flare_a = clampf(flare_a, 0.0, 1.0)
		var ray_len := lerpf(26.0, 74.0, ease(ik, 0.35))
		for i in 8:
			var ang := float(i) * (TAU / 8.0) + ik * 0.25
			var dv := Vector2(cos(ang), sin(ang))
			var pv := Vector2(-dv.y, dv.x)
			var len_use := ray_len if i % 2 == 0 else ray_len * 0.68
			var star_ray := PackedVector2Array([
				p1 + pv * 4.5,
				p1 + dv * len_use,
				p1 - pv * 4.5,
			])
			draw_colored_polygon(star_ray, Color(1.0, 0.90, 0.42, 0.85 * flare_a))
			draw_line(p1, p1 + dv * (len_use * 0.78), Color(1.0, 1.0, 0.94, 0.95 * flare_a), 2.4, true)
		draw_circle(p1, lerpf(24.0, 8.0, ik), Color(1.0, 1.0, 0.94, 0.92 * flare_a))


func _draw_lightning_bolt(bl: Dictionary, origin: Vector2) -> void:
	# 천둥 마법: 보라/흰 코어의 짧고 날카로운 지그재그 번개 + 2개 가지 (금빛 광선과 명확히 구분)
	var t: float = clampf(float(bl["age"]) / float(bl["life"]), 0.0, 1.0)
	var alpha: float = 1.0 - pow(t, 1.4)
	var flicker: float = 1.0 if (int(t * 28.0) % 2 == 0) else 0.76
	var a: float = alpha * flicker
	var pts: PackedVector2Array = PackedVector2Array()
	for p in bl["points"]:
		pts.append(p - origin)
	if pts.size() >= 2:
		draw_polyline(pts, Color(0.14, 0.04, 0.24, 0.44 * a), 20.0 * (1.0 - t * 0.35), true)
		draw_polyline(pts, Color(0.62, 0.26, 1.0, 0.46 * a), 15.0 * (1.0 - t * 0.35), true)
		draw_polyline(pts, Color(0.84, 0.52, 1.0, 0.94 * a), 6.5 * (1.0 - t * 0.30), true)
		draw_polyline(pts, Color(1.0, 0.97, 1.0, 1.0 * a), 2.6, true)
	for br in bl.get("branches", []):
		var bpts := PackedVector2Array()
		for p in br:
			bpts.append(p - origin)
		if bpts.size() >= 2:
			draw_polyline(bpts, Color(0.64, 0.30, 1.0, 0.70 * a), 3.4, true)
			draw_polyline(bpts, Color(1.0, 0.97, 1.0, 0.92 * a), 1.5, true)
	var tip: Vector2 = bl["target"] - origin
	draw_circle(tip, lerpf(26.0, 5.0, t), Color(0.78, 0.48, 1.0, 0.65 * a))
	draw_circle(tip, lerpf(14.0, 3.0, t), Color(1.0, 0.98, 1.0, 0.95 * a))


func _draw_sweep(sw: Dictionary, origin: Vector2) -> void:
	var t: float = clampf(float(sw["age"]) / float(sw["life"]), 0.0, 1.0)
	var p0: Vector2 = sw["from"] - origin
	var p1: Vector2 = sw["to"] - origin
	var col: Color = sw["color"]
	var col2: Color = sw.get("color2", col.lightened(0.25))
	var spread_y: float = float(sw.get("spread_y", 90.0))
	var strands: int = int(sw.get("strands", 4))
	var fade: float = sin(t * PI)
	var head_u: float = clampf(t * 1.25, 0.0, 1.0)
	var tail_u: float = clampf(t * 1.25 - 0.42, 0.0, 1.0)

	var dir := (p1 - p0)
	var perp := Vector2(-dir.y, dir.x).normalized() if dir.length_squared() > 1.0 else Vector2.UP
	var steps := 18
	for s in strands:
		var frac := 0.0 if strands <= 1 else (float(s) / float(strands - 1) - 0.5) * 2.0
		var phase := float(s) * 1.35 + t * 8.0
		var pts := PackedVector2Array()
		for i in range(steps + 1):
			var u := lerpf(tail_u, head_u, float(i) / float(steps))
			var base_p := p0.lerp(p1, u)
			var wave := sin(u * TAU * 1.8 + phase) * 14.0
			pts.append(base_p + perp * (frac * spread_y + wave))
		if pts.size() >= 2:
			var c_use := col if s % 2 == 0 else col2
			draw_polyline(pts, Color(c_use.r, c_use.g, c_use.b, 0.34 * fade), 11.0, true)
			draw_polyline(pts, Color(c_use.r, c_use.g, c_use.b, 0.82 * fade), 4.2, true)
			draw_polyline(pts, Color(1.0, 1.0, 0.94, 0.72 * fade), 1.6, true)


func _draw_pillar(pl: Dictionary, origin: Vector2) -> void:
	# 버프 상승: 사각 기둥+화살표 대신 종족 휘장(crest) 메달이 떠오름
	var t: float = clampf(float(pl["age"]) / float(pl["life"]), 0.0, 1.0)
	var base: Vector2 = pl["pos"] - origin + Vector2(0.0, 22.0)
	var col: Color = pl["color"]
	var race: String = str(pl.get("race", ""))
	var fade: float = sin(minf(1.0, t / 0.2) * (PI * 0.5)) * (1.0 if t < 0.55 else (1.0 - (t - 0.55) / 0.45))
	var rise_y: float = -78.0 * ease(t, 0.45)
	var medal_c := base + Vector2(0.0, rise_y)

	# 1) 바닥 그림자 + 글로우
	draw_set_transform(base, 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 30.0 * (1.0 - t * 0.3), Color(0.05, 0.04, 0.03, 0.38 * fade))
	draw_circle(Vector2.ZERO, 34.0, Color(col.r, col.g, col.b, 0.22 * fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2) 메달 글로우 & 그림자
	draw_circle(medal_c + Vector2(2, 3), 24.0, Color(0.04, 0.03, 0.03, 0.55 * fade))
	draw_circle(medal_c, 27.0, Color(col.r, col.g, col.b, 0.30 * fade))

	# 3) 육각 메달 본체
	var hex := PackedVector2Array()
	for i: int in 6:
		var ang := float(i) * (TAU / 6.0) - PI * 0.5
		hex.append(medal_c + Vector2(cos(ang), sin(ang)) * 22.0)
	draw_colored_polygon(hex, Color(0.14, 0.12, 0.10, 0.94 * fade))
	draw_polyline(hex, Color(col.r, col.g, col.b, 0.96 * fade), 2.6, true)
	draw_arc(medal_c, 16.0, 0.0, TAU, 20, Color(col.r, col.g, col.b, 0.45 * fade), 1.4)

	# 종족 문양 (오크=칼, 엘프=잎, 드워프=톱니, 기본=4방 별)
	if race == "slaughter_orc":
		var blade := PackedVector2Array([
			medal_c + Vector2(0, -13), medal_c + Vector2(4, 3), medal_c + Vector2(0, 7), medal_c + Vector2(-4, 3)
		])
		draw_colored_polygon(blade, Color(0.96, 0.24, 0.24, fade))
		draw_line(medal_c + Vector2(-7, 5), medal_c + Vector2(7, 5), Color(1.0, 0.86, 0.44, fade), 2.6)
		draw_line(medal_c + Vector2(0, -11), medal_c + Vector2(0, 4), Color(1.0, 0.94, 0.94, 0.9 * fade), 1.4)
	elif race == "treelord_elf":
		for s: float in [-1.0, 1.0]:
			var lf := PackedVector2Array([medal_c + Vector2(0, 7), medal_c + Vector2(s * 11, -2), medal_c + Vector2(s * 5, -9), medal_c + Vector2(0, -1)])
			draw_colored_polygon(lf, Color(0.36, 0.94, 0.56, fade))
		var top_lf := PackedVector2Array([medal_c + Vector2(0, 6), medal_c + Vector2(-5, -6), medal_c + Vector2(0, -13), medal_c + Vector2(5, -6)])
		draw_colored_polygon(top_lf, Color(0.72, 1.0, 0.80, fade))
		draw_line(medal_c + Vector2(0, 10), medal_c + Vector2(0, -9), Color(1.0, 1.0, 0.92, 0.9 * fade), 1.5)
	elif race == "rail_dwarf":
		_draw_gear(medal_c, 11.0, t * 4.5, Color(1.0, 0.82, 0.34, fade), Color(0.24, 0.16, 0.08, fade))
	else:
		var star := PackedVector2Array([
			medal_c + Vector2(0, -13), medal_c + Vector2(4, -4), medal_c + Vector2(13, 0), medal_c + Vector2(4, 4),
			medal_c + Vector2(0, 13), medal_c + Vector2(-4, 4), medal_c + Vector2(-13, 0), medal_c + Vector2(-4, -4),
		])
		draw_colored_polygon(star, Color(col.r, col.g, col.b, fade))
		draw_circle(medal_c, 4.0, Color(1.0, 0.98, 0.90, fade))

	# 4) 상단 스페큘러 하이라이트
	draw_line(hex[5], hex[0], Color(1.0, 1.0, 0.92, 0.75 * fade), 1.5, true)


func _draw_bind(bd: Dictionary, origin: Vector2) -> void:
	# 디버프 속박: 수축 후 120px 자물쇠가 target에 "딱" 닫히고 0.5초 잔상
	var age: float = float(bd["age"])
	var life: float = float(bd["life"])
	var t: float = clampf(age / life, 0.0, 1.0)
	var center: Vector2 = bd["pos"] - origin
	var col: Color = bd["color"]
	var slam_t: float = 0.24

	if age < slam_t:
		var k := ease(age / slam_t, 0.4)
		var sc := lerpf(1.45, 1.0, k)
		for i: int in 4:
			var ang := float(i) * (TAU * 0.25) + 0.78
			var dv := Vector2(cos(ang), sin(ang))
			draw_line(center + dv * lerpf(90.0, 32.0, k), center + dv * lerpf(64.0, 22.0, k), Color(col.r, col.g, col.b, 0.85), 4.0, true)
		_draw_padlock_120(center, sc, 0.65 * k, col)
	else:
		var rem := (age - slam_t) / maxf(0.01, life - slam_t)
		var bounce := 1.0 + 0.18 * exp(-rem * 9.0) * cos(rem * 18.0)
		var fade := 1.0 if rem < 0.55 else (1.0 - (rem - 0.55) / 0.45)
		_draw_padlock_120(center, bounce, fade, col)


func _draw_padlock_120(center: Vector2, sc: float, alpha: float, col: Color) -> void:
	# 120px 크기 자물쇠: 그림자 -> 청록 글로우 -> 고리(arc 2겹) + 몸통(3겹) + 열쇠구멍 + 체인 2개 + 스페큘러
	var r_sz := 60.0 * sc
	draw_circle(center + Vector2(3, 5), r_sz * 0.92, Color(0.03, 0.06, 0.10, 0.55 * alpha))
	draw_circle(center, r_sz * 0.98, Color(col.r, col.g, col.b, 0.24 * alpha))
	# 좌우 체인 2개
	for side: float in [-1.0, 1.0]:
		var ch_p := center + Vector2(side * 38.0 * sc, 10.0 * sc)
		draw_arc(ch_p, 11.0 * sc, 0.0, TAU, 14, Color(0.28, 0.42, 0.52, 0.9 * alpha), 5.0 * sc)
		draw_arc(ch_p + Vector2(side * 12.0 * sc, 9.0 * sc), 9.0 * sc, 0.0, TAU, 14, Color(0.68, 0.92, 1.0, 0.85 * alpha), 3.6 * sc)
	# 고리 (arc 2겹)
	var shackle_c := center + Vector2(0, -14.0 * sc)
	draw_arc(shackle_c, 22.0 * sc, PI, TAU, 18, Color(0.08, 0.20, 0.28, 0.96 * alpha), 12.0 * sc)
	draw_arc(shackle_c, 22.0 * sc, PI, TAU, 18, Color(0.72, 0.95, 1.0, 0.98 * alpha), 6.5 * sc)
	# 몸통 (3겹)
	var body_r := Rect2(center + Vector2(-30.0 * sc, -8.0 * sc), Vector2(60.0 * sc, 44.0 * sc))
	draw_rect(body_r.grow(4.0 * sc), Color(0.05, 0.14, 0.20, 0.96 * alpha), true)
	draw_rect(body_r, Color(0.16, 0.56, 0.74, 0.98 * alpha), true)
	draw_rect(Rect2(body_r.position + Vector2(5.0 * sc, 5.0 * sc), Vector2(body_r.size.x - 10.0 * sc, 10.0 * sc)), Color(0.80, 0.98, 1.0, 0.62 * alpha), true)
	draw_rect(body_r, Color(0.60, 0.94, 1.0, 0.98 * alpha), false, 3.0 * sc)
	# 열쇠구멍
	draw_circle(center + Vector2(0, 10.0 * sc), 6.5 * sc, Color(0.04, 0.10, 0.16, alpha))
	draw_line(center + Vector2(0, 14.0 * sc), center + Vector2(0, 26.0 * sc), Color(0.04, 0.10, 0.16, alpha), 6.0 * sc)


func _draw_shield_burst(sh: Dictionary, origin: Vector2) -> void:
	# 4레이어 방패 문양: 어두운 외곽 -> 청색 글로우 -> 방패 폴리곤 본체 -> 흰 스페큘러
	var t: float = clampf(float(sh["age"]) / float(sh["life"]), 0.0, 1.0)
	var c: Vector2 = sh["pos"] - origin
	var sc := lerpf(0.72, 1.18, ease(minf(1.0, t / 0.35), 0.45))
	var fade := 1.0 if t < 0.5 else (1.0 - (t - 0.5) / 0.5)
	var pts := PackedVector2Array([
		c + Vector2(-24, -26) * sc, c + Vector2(0, -32) * sc, c + Vector2(24, -26) * sc,
		c + Vector2(22, 6) * sc, c + Vector2(0, 32) * sc, c + Vector2(-22, 6) * sc,
	])
	var sh_pts := PackedVector2Array()
	for p in pts:
		sh_pts.append(p + Vector2(2.5, 4.0))
	draw_colored_polygon(sh_pts, Color(0.04, 0.08, 0.16, 0.62 * fade))
	draw_circle(c, 36.0 * sc, Color(0.28, 0.72, 1.0, 0.28 * fade))
	draw_colored_polygon(pts, Color(0.18, 0.52, 0.88, 0.94 * fade))
	draw_polyline(pts, Color(0.68, 0.92, 1.0, 0.98 * fade), 3.0, true)
	var spec := PackedVector2Array([
		c + Vector2(-18, -21) * sc, c + Vector2(0, -26) * sc, c + Vector2(0, 18) * sc, c + Vector2(-16, 3) * sc
	])
	draw_colored_polygon(spec, Color(0.86, 0.97, 1.0, 0.42 * fade))
	draw_line(c + Vector2(-18, -21) * sc, c + Vector2(0, -26) * sc, Color(1.0, 1.0, 1.0, 0.95 * fade), 2.2, true)


func _draw_summon_emblem(se: Dictionary, origin: Vector2) -> void:
	# 종족별 바닥 소환 문양 (오크=붉은 도마/칼자국, 엘프=잎/씨앗 고리, 드워프=톱니/리벳 고리)
	var t: float = clampf(float(se["age"]) / float(se["life"]), 0.0, 1.0)
	var c: Vector2 = se["pos"] - origin
	var col: Color = se["color"]
	var race: String = str(se.get("race", ""))
	var sc := ease(minf(1.0, t / 0.35), 0.45)
	var fade := 1.0 - pow(t, 1.6)
	var r := lerpf(20.0, 56.0, sc)

	draw_circle(c + Vector2(2, 3), r * 0.95, Color(0.04, 0.03, 0.03, 0.40 * fade))
	draw_circle(c, r, Color(col.r, col.g, col.b, 0.16 * fade))

	if race == "slaughter_orc":
		draw_rect(Rect2(c - Vector2(r * 0.65, r * 0.45), Vector2(r * 1.3, r * 0.9)), Color(0.32, 0.08, 0.08, 0.55 * fade), true)
		draw_line(c + Vector2(-r * 0.7, -r * 0.5), c + Vector2(r * 0.7, r * 0.5), Color(0.98, 0.22, 0.22, 0.95 * fade), 5.0, true)
		draw_line(c + Vector2(r * 0.7, -r * 0.5), c + Vector2(-r * 0.7, r * 0.5), Color(0.98, 0.22, 0.22, 0.95 * fade), 5.0, true)
		draw_line(c + Vector2(-r * 0.6, -r * 0.42), c + Vector2(r * 0.6, r * 0.42), Color(1.0, 0.85, 0.85, 0.8 * fade), 1.8, true)
	elif race == "rail_dwarf":
		_draw_gear(c, r * 0.82, t * 3.5, Color(0.94, 0.74, 0.28, 0.78 * fade), Color(0.28, 0.20, 0.10, 0.85 * fade))
		for i: int in 6:
			var ang := float(i) * TAU / 6.0 + t * 2.0
			draw_circle(c + Vector2(cos(ang), sin(ang)) * (r * 0.88), 3.0, Color(1.0, 0.94, 0.64, fade))
	elif race == "treelord_elf":
		draw_arc(c, r * 0.85, 0.0, TAU, 24, Color(0.26, 0.92, 0.52, 0.85 * fade), 4.0)
		for i: int in 6:
			var ang := float(i) * TAU / 6.0 + t * 2.2
			var lp := c + Vector2(cos(ang), sin(ang)) * (r * 0.85)
			var dv := Vector2(cos(ang), sin(ang))
			var pv := Vector2(-dv.y, dv.x)
			var leaf := PackedVector2Array([lp - dv * 7, lp + pv * 5, lp + dv * 9, lp - pv * 5])
			draw_colored_polygon(leaf, Color(0.54, 1.0, 0.68, 0.92 * fade))
	else:
		draw_arc(c, r, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.88 * fade), 4.5)
		draw_arc(c, r * 0.68, 0.0, TAU, 20, Color(1.0, 0.96, 0.82, 0.75 * fade), 2.2)


## 긍정 버프 전용: 종족 휘장(crest) 메달 상승 + 상승 입자
func spawn_buff_aura(global_pos: Vector2, accent: Color = Color(1.0, 0.86, 0.34), race: String = "") -> void:
	_pillars.append({
		"pos": global_pos,
		"color": accent,
		"race": race,
		"height": 102.0,
		"half_w": 28.0,
		"age": 0.0,
		"life": 0.52,
	})
	for _i in 12:
		_particles.append({
			"pos": global_pos + Vector2(randf_range(-24.0, 24.0), randf_range(-4.0, 24.0)),
			"vel": Vector2(randf_range(-16.0, 16.0), randf_range(-155.0, -75.0)),
			"color": accent.lightened(randf_range(0.0, 0.25)),
			"age": 0.0,
			"life": randf_range(0.36, 0.56),
			"size": randf_range(3.0, 5.2),
			"gravity": -30.0,
		})
	queue_redraw()


## 디버프 전용: 120px 자물쇠가 "딱" 닫히고 0.5초 잔상
func spawn_debuff_bind(global_pos: Vector2, accent: Color = Color(0.48, 0.88, 1.0)) -> void:
	_binds.append({
		"pos": global_pos,
		"color": accent,
		"age": 0.0,
		"life": 0.78,
	})
	_spawn_burst(global_pos, 10, accent.darkened(0.15), 40.0, 115.0, 0.36, 4.2, 140.0)
	queue_redraw()


## 자물쇠 속박 연출 (await 가능): 수축 후 120px 자물쇠 딱 닫힘
func play_lock_clamp(target_global: Vector2, accent: Color = Color(0.46, 0.94, 1.0)) -> void:
	spawn_debuff_bind(target_global, accent)
	await get_tree().create_timer(_vfx_dur(0.28)).timeout


## 드워프 열차 노선 전환 전용: 90도 회전하는 레일 2개 + 새 방향 철판/리벳 화살표 + 회전 기어
func spawn_track_switch(global_pos: Vector2, axis: String = "vertical") -> void:
	_track_switches.append({
		"pos": global_pos,
		"axis": axis,
		"age": 0.0,
		"life": 0.48,
	})
	_spawn_sprite_burst("gear", global_pos, 0.34, 0.78, 0.42, 6.5, Color(1.0, 0.88, 0.56, 0.92), true)
	_spawn_burst(global_pos, 12, Color(1.0, 0.84, 0.34), 75.0, 165.0, 0.30, 3.6, 180.0)
	queue_redraw()


## 드워프 잔해 제물 소모 전용: 망치 강타 대신 가벼운 톱니/나사 분해 스파크
func spawn_debris_salvage(global_pos: Vector2) -> void:
	_spawn_ring(global_pos, 10.0, 46.0, Color(0.96, 0.78, 0.32), 0.26, 4.5)
	_spawn_burst(global_pos, 10, Color(1.0, 0.82, 0.36), 60.0, 150.0, 0.32, 3.8, 140.0)
	for i in 6:
		var ang := randf() * TAU
		var spd := randf_range(80.0, 180.0)
		_debris.append({
			"kind": "gear" if i % 2 == 0 else "bolt",
			"pos": global_pos + Vector2(randf_range(-10, 10), randf_range(-10, 10)),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd - 65.0),
			"rot": randf() * TAU,
			"rot_spd": randf_range(-9.0, 9.0),
			"size": randf_range(6.5, 10.0),
			"gravity": 340.0,
			"age": 0.0,
			"life": randf_range(0.38, 0.58),
		})
	queue_redraw()


## 태양 사원 직선 광선 (3단계: 0.08초 차지 → 0.18초 두꺼운 레이저 + 노드 6개 → 0.22초 8방 star flare + 링)
func play_sun_beam(from_global: Vector2, to_global: Vector2) -> void:
	_sun_lasers.append({
		"from": from_global,
		"to": to_global,
		"age": 0.0,
		"life": 0.48,
	})
	_spawn_sprite_burst("elf_sun", from_global, 0.24, 0.72, 0.24, 3.6, Color(1.0, 0.96, 0.74, 0.92), true)
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(0.08)).timeout
	for i in 12:
		var u := float(i) / 11.0
		var pt := from_global.lerp(to_global, u)
		_spawn_burst(pt, 2, Color(1.0, 0.92, 0.46), 35.0, 110.0, 0.28, 4.0, 30.0)
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(0.18)).timeout
	_spawn_ring(to_global, 16.0, 78.0, Color(1.0, 0.88, 0.34), 0.22, 6.5)
	_spawn_burst(to_global, 18, Color(1.0, 0.92, 0.46), 90.0, 240.0, 0.26, 4.8, 60.0)
	play_screen_flash(Color(1.0, 0.90, 0.42), 0.14, 0.16)
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(0.22)).timeout


## 태양의 사제: 4방향 십자 태양 펄스 + 태양 룬
func play_sun_pulse(center: Vector2, arm_len: float = 115.0) -> void:
	_spawn_sprite_burst("elf_sun", center, 0.40, 1.35, 0.48, 2.8, Color(1.0, 0.96, 0.72, 0.95), true)
	_spawn_ring(center, 14.0, arm_len * 0.95, Color(1.0, 0.86, 0.36), 0.36, 5.5)
	for dv in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_beams.append({
			"from": center,
			"to": center + dv * arm_len,
			"color": Color(1.0, 0.88, 0.38),
			"width": 16.0,
			"age": 0.0,
			"life": 0.34,
		})
	_spawn_burst(center, 18, Color(1.0, 0.90, 0.44), 70.0, 195.0, 0.38, 4.5, 30.0)
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(0.24)).timeout


## 천둥 마법: 하늘에서 수직으로 내리꽂히는 지그재그 번개 볼트
func play_lightning_bolt(target_global: Vector2) -> void:
	var top := target_global + Vector2(randf_range(-24.0, 24.0), -340.0)
	var segs := 11
	var pts: Array[Vector2] = []
	for i in range(segs + 1):
		var u := float(i) / float(segs)
		var p := top.lerp(target_global, u)
		if i > 0 and i < segs:
			p.x += randf_range(-26.0, 26.0)
		pts.append(p)
	var branches: Array = []
	for b_idx in [3, 6]:
		if b_idx < pts.size():
			var start_b: Vector2 = pts[b_idx]
			var side := -1.0 if b_idx == 3 else 1.0
			var mid_b := start_b + Vector2(side * randf_range(24.0, 44.0), randf_range(26.0, 46.0))
			var end_b := mid_b + Vector2(side * randf_range(16.0, 34.0), randf_range(22.0, 42.0))
			branches.append([start_b, mid_b, end_b])
	_bolts.append({
		"points": pts,
		"branches": branches,
		"target": target_global,
		"age": 0.0,
		"life": 0.24,
	})
	_spawn_ring(target_global, 10.0, 56.0, Color(0.76, 0.42, 1.0), 0.22, 5.0)
	_spawn_burst(target_global, 18, Color(0.84, 0.56, 1.0), 90.0, 240.0, 0.26, 4.2, 140.0)
	play_screen_flash(Color(0.84, 0.72, 1.0), 0.18, 0.12)
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(0.18)).timeout


## 태양풍 마법: 보드 전체를 좌→우로 가로지르는 황금/에메랄드 바람 스윕
func play_solar_wind(board_rect: Rect2) -> void:
	var p0 := Vector2(board_rect.position.x - 30.0, board_rect.position.y + board_rect.size.y * 0.5)
	var p1 := Vector2(board_rect.position.x + board_rect.size.x + 30.0, board_rect.position.y + board_rect.size.y * 0.5)
	var center := board_rect.get_center()
	_sweeps.append({
		"from": p0,
		"to": p1,
		"color": Color(1.0, 0.86, 0.34),
		"color2": Color(0.32, 0.98, 0.60),
		"spread_y": board_rect.size.y * 0.42,
		"strands": 5,
		"age": 0.0,
		"life": 0.54,
	})
	_spawn_sprite_burst("elf_sun", center, 0.55, 2.25, 0.56, 2.4, Color(1.0, 0.95, 0.72, 0.76), true)
	for _i in 26:
		_particles.append({
			"pos": Vector2(board_rect.position.x + randf_range(0.0, board_rect.size.x * 0.4), board_rect.position.y + randf_range(0.0, board_rect.size.y)),
			"vel": Vector2(randf_range(360.0, 620.0), randf_range(-40.0, 40.0)),
			"color": Color(1.0, 0.90, 0.44) if randf() < 0.5 else Color(0.40, 1.0, 0.66),
			"age": 0.0,
			"life": randf_range(0.35, 0.58),
			"size": randf_range(3.5, 6.0),
			"gravity": 0.0,
		})
	play_screen_flash(Color(1.0, 0.92, 0.48), 0.16, 0.22)
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(0.34)).timeout


## 녹지화 마법: 선택한 행을 따라 좌→우로 잎사귀/씨앗 파동 확산
func play_greening_row(start_global: Vector2, end_global: Vector2) -> void:
	_sweeps.append({
		"from": start_global - Vector2(36.0, 0.0),
		"to": end_global + Vector2(36.0, 0.0),
		"color": Color(0.32, 0.96, 0.54),
		"color2": Color(0.72, 1.0, 0.78),
		"spread_y": 24.0,
		"strands": 3,
		"age": 0.0,
		"life": 0.46,
	})
	var mid := (start_global + end_global) * 0.5
	_spawn_sprite_burst("elf_leaf", mid, 0.45, 1.85, 0.50, 3.2, Color(0.84, 1.0, 0.90, 0.88), true)
	for i in 8:
		var pt := start_global.lerp(end_global, float(i) / 7.0)
		_spawn_burst(pt, 3, Color(0.46, 0.98, 0.62), 35.0, 95.0, 0.38, 4.2, -35.0)
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(0.28)).timeout


## 바람 정령 희생: 정령 → 적 방향 바람 회오리 돌진 + 속박 고리
func play_wind_bind(from_global: Vector2, to_global: Vector2) -> void:
	_sweeps.append({
		"from": from_global,
		"to": to_global,
		"color": Color(0.44, 0.98, 0.82),
		"color2": Color(0.84, 1.0, 0.96),
		"spread_y": 16.0,
		"strands": 3,
		"age": 0.0,
		"life": 0.36,
	})
	_spawn_burst(from_global, 12, Color(0.56, 1.0, 0.88), 55.0, 140.0, 0.32, 4.0, -25.0)
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(0.22)).timeout
	await play_lock_clamp(to_global, Color(0.46, 0.94, 1.0))


## 종족별 일반 마법 시전 연출 (보라 구슬 일괄 재사용 대체)
func play_race_spell_cast(from_global: Vector2, to_global: Vector2, race: String, spell_kind: String) -> void:
	if race == "slaughter_orc":
		# 오크 마법: 핏빛 단검 궤적 + X자 슬래시 임팩트 (구슬 없음)
		await play_projectile(from_global, to_global, Color(0.96, 0.18, 0.22), 0.20, "blood_dagger")
		_beams.append({
			"from": to_global + Vector2(-34.0, -34.0),
			"to": to_global + Vector2(34.0, 34.0),
			"color": Color(0.96, 0.14, 0.18),
			"width": 12.0,
			"age": 0.0,
			"life": 0.24,
		})
		_beams.append({
			"from": to_global + Vector2(34.0, -34.0),
			"to": to_global + Vector2(-34.0, 34.0),
			"color": Color(0.96, 0.14, 0.18),
			"width": 12.0,
			"age": 0.0,
			"life": 0.24,
		})
		_spawn_burst(to_global, 14, Color(0.92, 0.12, 0.16), 70.0, 185.0, 0.30, 4.5, 220.0)
		queue_redraw()
	elif race == "rail_dwarf":
		# 드워프 마법: 기어 스파크 궤적 + 톱니 조각 날림 (구슬 없음)
		var col := Color(0.46, 0.96, 0.90) if spell_kind == "accelerate_train" else Color(1.0, 0.74, 0.24)
		await play_projectile(from_global, to_global, col, 0.20, "gear_spark")
		_spawn_sprite_burst("gear", to_global, 0.30, 0.74, 0.36, 5.5, Color(1.0, 0.88, 0.56, 0.88), true)
		_spawn_burst(to_global, 14, col, 75.0, 180.0, 0.30, 4.0, 180.0)
		queue_redraw()
	elif race == "treelord_elf" or spell_kind == "heal":
		# 엘프 힐 마법: 금빛 태양 룬 알갱이 (구슬 없음)
		await play_projectile(from_global, to_global, Color(1.0, 0.88, 0.36), 0.22, "sun_rune")
		_spawn_burst(to_global, 12, Color(1.0, 0.92, 0.48), 55.0, 145.0, 0.28, 4.0, -25.0)
		queue_redraw()
	else:
		await play_projectile(from_global, to_global, Color(0.92, 0.42, 1.0), 0.24, "orb")


## 영웅 프로모션 종족별 시그니처 강림 연출 (컷인 플래시와 겹치지 않도록 화면 플래시 배제)
func play_hero_promote(global_pos: Vector2, race: String) -> void:
	match race:
		"slaughter_orc":
			_pillars.append({"pos": global_pos, "color": Color(0.98, 0.20, 0.22), "height": 148.0, "half_w": 38.0, "age": 0.0, "life": 0.62})
			_spawn_ring(global_pos, 18.0, 92.0, Color(0.98, 0.22, 0.20), 0.42, 7.5)
			_spawn_burst(global_pos, 26, Color(0.94, 0.16, 0.18), 95.0, 250.0, 0.48, 5.5, 160.0)
		"treelord_elf":
			_pillars.append({"pos": global_pos, "color": Color(0.28, 0.98, 0.58), "height": 148.0, "half_w": 38.0, "age": 0.0, "life": 0.62})
			_spawn_sprite_burst("elf_leaf", global_pos, 0.45, 1.65, 0.58, 3.2, Color(0.84, 1.0, 0.90, 0.94), true)
			_spawn_sprite_burst("elf_sun", global_pos, 0.35, 1.35, 0.54, -2.0, Color(1.0, 0.96, 0.72, 0.85), true)
			_spawn_ring(global_pos, 18.0, 96.0, Color(0.28, 0.98, 0.58), 0.44, 7.0)
		"rail_dwarf":
			_pillars.append({"pos": global_pos, "color": Color(1.0, 0.78, 0.24), "height": 148.0, "half_w": 38.0, "age": 0.0, "life": 0.62})
			_spawn_sprite_burst("gear", global_pos, 0.42, 1.25, 0.54, 5.0, Color(1.0, 0.88, 0.52, 0.94), true)
			_spawn_ring(global_pos, 18.0, 92.0, Color(1.0, 0.78, 0.24), 0.42, 7.5)
			_spawn_burst(global_pos, 24, Color(1.0, 0.80, 0.30), 100.0, 260.0, 0.46, 5.0, 220.0)
		_:
			spawn_summon_ring(global_pos, Color(1.0, 0.84, 0.24), race)
	queue_redraw()


# ============================================================
# 궁수 화살 / 열차 돌진 / 노선 전환 90도 회전 레일
# ============================================================

func _arrow_race_colors(race: String) -> Dictionary:
	match race:
		"slaughter_orc":
			return {"glow": Color(0.96, 0.16, 0.18), "body": Color(0.98, 0.28, 0.28), "tip": Color(1.0, 0.86, 0.86)}
		"treelord_elf":
			return {"glow": Color(0.20, 0.92, 0.52), "body": Color(0.34, 0.98, 0.62), "tip": Color(0.92, 1.0, 0.94)}
		"rail_dwarf":
			return {"glow": Color(0.32, 0.90, 0.92), "body": Color(1.0, 0.82, 0.30), "tip": Color(0.84, 0.98, 1.0)}
		_:
			return {"glow": Color(1.0, 0.80, 0.28), "body": Color(1.0, 0.88, 0.44), "tip": Color(1.0, 1.0, 0.92)}


func _draw_arrow_shot(ar: Dictionary, origin: Vector2) -> void:
	var t: float = clampf(float(ar["age"]) / float(ar["life"]), 0.0, 1.0)
	var p0: Vector2 = ar["from"] - origin
	var p2: Vector2 = ar["to"] - origin
	var mid := (p0 + p2) * 0.5 + Vector2(0, -32.0)
	var cur := p0.lerp(mid, t).lerp(mid.lerp(p2, t), t)
	var nxt_t := minf(1.0, t + 0.04)
	var nxt := p0.lerp(mid, nxt_t).lerp(mid.lerp(p2, nxt_t), nxt_t)
	var dir := (nxt - cur).normalized() if nxt.distance_squared_to(cur) > 0.01 else (p2 - p0).normalized()
	var cols: Dictionary = _arrow_race_colors(str(ar.get("race", "")))
	var glow_c: Color = cols["glow"]
	var body_c: Color = cols["body"]
	var tip_c: Color = cols["tip"]

	# 짧은 포물선 궤적 (그림자 + 글로우 + 코어)
	var trail := PackedVector2Array()
	for k in range(5, -1, -1):
		var kt := maxf(0.0, t - float(k) * 0.045)
		trail.append(p0.lerp(mid, kt).lerp(mid.lerp(p2, kt), kt))
	if trail.size() >= 2:
		draw_polyline(trail, Color(0.05, 0.04, 0.04, 0.42), 8.0, true)
		draw_polyline(trail, Color(glow_c.r, glow_c.g, glow_c.b, 0.48), 5.0, true)
		draw_polyline(trail, Color(tip_c.r, tip_c.g, tip_c.b, 0.82), 1.8, true)

	# 화살 본체 (자루 polyline + 화살촉 + 날개깃 2쌍 + 하이라이트)
	var xf := Transform2D(dir.angle(), cur)
	var shaft := PackedVector2Array([xf * Vector2(-18, 0), xf * Vector2(14, 0)])
	draw_polyline(shaft, Color(0.08, 0.06, 0.05, 0.92), 5.0, true)
	draw_polyline(shaft, body_c, 2.8, true)
	draw_line(xf * Vector2(-14, -0.5), xf * Vector2(12, -0.5), tip_c, 1.1, true)
	# 화살촉
	var head := PackedVector2Array([xf * Vector2(21, 0), xf * Vector2(10, -5.5), xf * Vector2(12, 0), xf * Vector2(10, 5.5)])
	draw_colored_polygon(head, tip_c)
	# 날개깃 2쌍
	for fx: float in [-16.0, -11.0]:
		for s: float in [-1.0, 1.0]:
			var fletch := PackedVector2Array([xf * Vector2(fx, 0), xf * Vector2(fx - 5.0, s * 5.5), xf * Vector2(fx + 2.5, s * 4.0)])
			draw_colored_polygon(fletch, glow_c)


func _draw_rail_dash(rd: Dictionary, origin: Vector2) -> void:
	var t: float = clampf(float(rd["age"]) / float(rd["life"]), 0.0, 1.0)
	var p0: Vector2 = rd["from"] - origin
	var p1: Vector2 = rd["to"] - origin
	var spd: int = int(rd.get("speed", 1))
	var delta := p1 - p0
	var actual_axis: String = str(rd.get("axis", "vertical"))
	if delta.length_squared() > 1.0:
		actual_axis = "vertical" if absf(delta.x) < absf(delta.y) else "horizontal"
	var dir := delta.normalized() if delta.length_squared() > 1.0 else (Vector2.RIGHT if actual_axis == "horizontal" else Vector2.DOWN)
	var perp := Vector2(-dir.y, dir.x)
	var fade := sin(minf(1.0, t / 0.2) * (PI * 0.5)) * (1.0 - pow(t, 1.8))
	var cur := p0.lerp(p1, ease(minf(1.0, t / 0.65), 0.45))
	if actual_axis == "sleeper":
		draw_line(p0, p1, Color("#171a1b"), 7.0, true)
		draw_line(p0, p1, Color("#a58b62", 1.0 - t), 4.0, true)
		return
	var rail_col := Color(0.46, 0.96, 0.92) if actual_axis == "horizontal" else Color(1.0, 0.86, 0.36)

	# 축 방향 평행 레일 2줄
	for side: float in [-14.0, 14.0]:
		var rp0 := p0 + perp * side
		var rp1 := cur + perp * side
		draw_line(rp0, rp1, Color(0.10, 0.10, 0.12, 0.65 * fade), 6.0, true)
		draw_line(rp0, rp1, Color(rail_col.r, rail_col.g, rail_col.b, 0.85 * fade), 2.4, true)

	# 속도선 (speed가 클수록 길어짐)
	var line_len := 28.0 + float(spd) * 24.0
	for k: int in (2 if mobile_vfx else 4):
		var side_off := (float(k) - (0.5 if mobile_vfx else 1.5)) * 11.0
		var sp := cur + perp * side_off
		draw_line(sp - dir * line_len, sp, Color(rail_col.r, rail_col.g, rail_col.b, 0.78 * fade), 2.8, true)
		draw_line(sp - dir * (line_len * 0.65), sp, Color(1.0, 0.98, 0.88, 0.95 * fade), 1.3, true)


func _draw_track_switch(ts: Dictionary, origin: Vector2) -> void:
	var t: float = clampf(float(ts["age"]) / float(ts["life"]), 0.0, 1.0)
	var c: Vector2 = ts["pos"] - origin
	var axis: String = str(ts.get("axis", "vertical"))
	if ts.has("from") and ts.has("to"):
		var d: Vector2 = ts["to"] - ts["from"]
		if d.length_squared() > 1.0:
			axis = "vertical" if absf(d.x) < absf(d.y) else "horizontal"
	var fade := 1.0 if t < 0.6 else (1.0 - (t - 0.6) / 0.4)
	var rot_prog := ease(minf(1.0, t / 0.55), 0.45)
	var start_ang := PI * 0.5 if axis == "horizontal" else 0.0
	var end_ang := 0.0 if axis == "horizontal" else PI * 0.5
	var cur_ang := lerpf(start_ang, end_ang, rot_prog)
	var rail_col := Color(0.46, 0.96, 0.92) if axis == "horizontal" else Color(1.0, 0.86, 0.36)

	# 90도 회전하는 레일 2개
	var xf := Transform2D(cur_ang, c)
	for side: float in [-12.0, 12.0]:
		draw_line(xf * Vector2(-34, side), xf * Vector2(34, side), Color(0.08, 0.08, 0.10, 0.8 * fade), 6.0, true)
		draw_line(xf * Vector2(-34, side), xf * Vector2(34, side), Color(rail_col.r, rail_col.g, rail_col.b, 0.92 * fade), 2.6, true)

	# 새 방향 철판 + 리벳 + 화살표 (TrackArrow 스타일)
	if rot_prog > 0.5:
		var ak := clampf((rot_prog - 0.5) / 0.5, 0.0, 1.0) * fade
		var dir_vec := Vector2(1, 0) if axis == "horizontal" else Vector2(0, -1)
		for s: float in [-1.0, 1.0]:
			var ac := c + dir_vec * (s * 40.0)
			var axf := Transform2D((dir_vec * s).angle() + PI * 0.5, ac)
			var plate := PackedVector2Array([axf * Vector2(-11, 3), axf * Vector2(11, 3), axf * Vector2(9, 8), axf * Vector2(-9, 8)])
			draw_colored_polygon(plate, Color(0.08, 0.08, 0.10, 0.9 * ak))
			draw_circle(axf * Vector2(-6.5, 5.5), 1.5, Color(0.80, 0.84, 0.90, ak))
			draw_circle(axf * Vector2(6.5, 5.5), 1.5, Color(0.80, 0.84, 0.90, ak))
			var arrow := PackedVector2Array([axf * Vector2(0, -9), axf * Vector2(10, 4), axf * Vector2(-10, 4)])
			draw_colored_polygon(arrow, Color(rail_col.r, rail_col.g, rail_col.b, ak))
			draw_line(axf * Vector2(0, -7.5), axf * Vector2(-6.5, 2.5), Color(1.0, 1.0, 0.94, ak), 1.0)


func play_arrow_shot(from_global: Vector2, to_global: Vector2, race: String = "") -> void:
	var cols: Dictionary = _arrow_race_colors(race)
	var col: Color = cols["body"]
	_arrows.append({
		"from": from_global,
		"to": to_global,
		"race": race,
		"age": 0.0,
		"life": 0.20,
	})
	_spawn_burst(from_global, 6, col, 30.0, 75.0, 0.18, 3.2, 40.0)
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(0.18)).timeout
	_spawn_ring(to_global, 8.0, 42.0, col, 0.22, 4.5)
	_spawn_burst(to_global, 14, col, 70.0, 175.0, 0.26, 4.0, 140.0)
	queue_redraw()


func play_rail_ram(from_global: Vector2, to_global: Vector2) -> void:
	var delta := to_global - from_global
	var dir := delta.normalized() if delta.length_squared() > 1.0 else Vector2.DOWN
	var actual_axis := "vertical" if absf(delta.x) < absf(delta.y) else "horizontal"
	_rail_dashes.append({
		"from": from_global,
		"to": to_global,
		"axis": actual_axis,
		"speed": 2,
		"age": 0.0,
		"life": 0.22,
	})
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(0.16)).timeout
	play_impact(to_global, dir, 1.25)
	_spawn_sprite_burst("gear", to_global, 0.30, 0.85, 0.34, 5.5, Color(1.0, 0.86, 0.44, 0.92), true)
	queue_redraw()


func play_rail_dash(from_global: Vector2, to_global: Vector2, axis: String, speed: int) -> void:
	var dur := clampf(0.32 - float(maxi(1, speed) - 1) * 0.06, 0.14, 0.32)
	var delta := to_global - from_global
	var actual_axis := axis
	if delta.length_squared() > 1.0:
		actual_axis = "vertical" if absf(delta.x) < absf(delta.y) else "horizontal"
	if axis != "" and axis != actual_axis:
		push_warning("rail axis mismatch: payload=%s actual=%s" % [axis, actual_axis])
	var dir := delta.normalized() if delta.length_squared() > 1.0 else (Vector2.RIGHT if actual_axis == "horizontal" else Vector2.DOWN)
	var perp := Vector2(-dir.y, dir.x)
	var spark_col := Color(0.46, 0.96, 0.92) if actual_axis == "horizontal" else Color(1.0, 0.84, 0.32)
	_rail_dashes.append({
		"from": from_global,
		"to": to_global,
		"axis": actual_axis,
		"payload_axis": axis,
		"speed": speed,
		"age": 0.0,
		"life": dur + 0.10,
	})
	# 속도가 높을수록 침목과 증기가 더 길게 이어진다.
	var trail_start := from_global.lerp(to_global, 0.18)
	var sleeper_count := 5 + clampi(speed, 1, 4) * 2
	for i in sleeper_count:
		var u := float(i + 1) / float(sleeper_count + 1)
		var pt := trail_start.lerp(to_global, u)
		var width := 13.0 + float(speed) * 2.0
		var half := perp * width
		_rail_dashes.append({"from": pt - half, "to": pt + half, "axis": "sleeper", "age": 0.0, "life": dur + 0.1, "speed": 0})
		_spawn_burst(pt - dir * 8.0, 2 + speed, Color("#b6c1c5"), 16.0, 48.0 + speed * 16.0, 0.34, 3.0, -45.0)
	# perp 양쪽으로 스파크/먼지 뿌리기
	for i: int in (7 if mobile_vfx else 14):
		var side := -1.0 if i % 2 == 0 else 1.0
		var u := float(i) / 13.0
		var sp := from_global.lerp(to_global, u)
		_particles.append({
			"pos": sp + perp * (side * 10.0),
			"vel": perp * (side * randf_range(65.0, 155.0)) - dir * randf_range(20.0, 60.0),
			"color": spark_col if i % 3 != 0 else Color(0.76, 0.72, 0.64),
			"age": 0.0,
			"life": randf_range(0.24, 0.40),
			"size": randf_range(3.2, 5.2),
			"gravity": 120.0,
		})
	queue_redraw()
	await get_tree().create_timer(_vfx_dur(dur)).timeout
	# 끝점 철퇴 충격 링
	_spawn_ring(to_global, 16.0, 74.0, spark_col, 0.30, 7.0)
	_spawn_ring(to_global, 8.0, 48.0, Color(1.0, 0.96, 0.78), 0.22, 4.0)
	_spawn_burst(to_global, 14, Color(1.0, 0.82, 0.36), 80.0, 210.0, 0.32, 4.5, 180.0)
	queue_redraw()
