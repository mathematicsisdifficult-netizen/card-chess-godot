class_name SoundManager
extends Node

## 5단계: 다중 채널 효과음(SFX) 풀 + 음소거 토글 + BGM 슬롯 매니저.
## godot/assets/sfx/*.wav 파일을 덮어쓰기만 하면 코드 수정 없이 실제 음원으로 교체된다.

const POOL_SIZE := 8
const BGM_TRACKS := {
	"lobby": ["res://assets/bgm/tavern_theme.ogg", "res://assets/bgm/tavern_theme.wav"],
	"battle": ["res://assets/bgm/battle_theme.ogg", "res://assets/bgm/battle_theme.wav", "res://assets/bgm/tavern_theme.wav"],
	"battle_slaughter_orc": ["res://assets/bgm/battle_slaughter_orc.ogg", "res://assets/bgm/battle_slaughter_orc.wav", "res://assets/bgm/battle_theme.wav"],
	"battle_treelord_elf": ["res://assets/bgm/battle_treelord_elf.ogg", "res://assets/bgm/battle_treelord_elf.wav", "res://assets/bgm/battle_theme.wav"],
	"battle_rail_dwarf": ["res://assets/bgm/battle_pilot_dwarf.ogg", "res://assets/bgm/battle_pilot_dwarf.wav", "res://assets/bgm/battle_theme.wav"],
	"hero": ["res://assets/bgm/hero_climax_theme.ogg", "res://assets/bgm/hero_climax_theme.wav", "res://assets/bgm/battle_theme.wav"],
	"hero_slaughter_orc": ["res://assets/bgm/hero_slaughter_orc.ogg", "res://assets/bgm/hero_slaughter_orc.wav", "res://assets/bgm/hero_climax_theme.wav"],
	"hero_treelord_elf": ["res://assets/bgm/hero_treelord_elf.ogg", "res://assets/bgm/hero_treelord_elf.wav", "res://assets/bgm/hero_climax_theme.wav"],
	"hero_rail_dwarf": ["res://assets/bgm/hero_pilot_dwarf.ogg", "res://assets/bgm/hero_pilot_dwarf.wav", "res://assets/bgm/hero_climax_theme.wav"],
}

const SFX_PATHS := {
	"card_draw": "res://assets/sfx/card_draw.wav",
	"card_summon": "res://assets/sfx/card_summon.wav",
	"attack_hit": "res://assets/sfx/attack_hit.wav",
	"attack_metal": "res://assets/sfx/attack_metal.wav",
	"attack_heavy": "res://assets/sfx/attack_heavy.wav",
	"shield_block": "res://assets/sfx/shield_block.wav",
	"magic_cast": "res://assets/sfx/magic_cast.wav",
	"heal": "res://assets/sfx/heal.wav",
	"destroy": "res://assets/sfx/destroy.wav",
	"turn_start": "res://assets/sfx/turn_start.wav",
	"victory": "res://assets/sfx/victory.wav",
	"defeat": "res://assets/sfx/defeat.wav",
	"cleaver_chop": "res://assets/sfx/cleaver_chop.wav",
	"bite_crunch": "res://assets/sfx/bite_crunch.wav",
	"gear_winch": "res://assets/sfx/gear_winch.wav",
	"blood_splat": "res://assets/sfx/blood_splat.wav",
	"hammer_smash": "res://assets/sfx/hammer_smash.wav",
	"emerald_chime": "res://assets/sfx/emerald_chime.wav",
	"impact_thud": "res://assets/sfx/impact_thud.wav",
	"card_place": "res://assets/sfx/card_place.wav",
	"sword_clash": "res://assets/sfx/sword_clash.wav",
	"magic_whoosh": "res://assets/sfx/magic_whoosh.wav",
	"sun_laser": "res://assets/sfx/sun_laser.wav",
	"thunder_crack": "res://assets/sfx/thunder_crack.wav",
	"lock_clank": "res://assets/sfx/lock_clank.wav",
	"return_chime": "res://assets/sfx/return_chime.wav",
	"rail_click": "res://assets/sfx/rail_click.wav",
	"shield_clang": "res://assets/sfx/shield_clang.wav",
	"buff_chime": "res://assets/sfx/buff_chime.wav",
	"arrow_whoosh": "res://assets/sfx/arrow_whoosh.wav",
	"rail_rumble": "res://assets/sfx/rail_rumble.wav",
	"wind_attack": "res://assets/sfx/wind_attack.wav",
	"solar_attack": "res://assets/sfx/solar_attack.wav",
	"forest_attack": "res://assets/sfx/forest_attack.wav",
	"grab_chain": "res://assets/sfx/grab_chain.wav",
	"grab_latch": "res://assets/sfx/grab_latch.wav",
	"promote_dwarf_train": "res://assets/sfx/promote_dwarf_train.wav",
	"promote_orc_butcher": "res://assets/sfx/promote_orc_butcher.wav",
	"promote_elf_treelord": "res://assets/sfx/promote_elf_treelord.wav",
}

var is_muted: bool = false
var bgm_volume: float = 0.70
var sfx_volume: float = 0.85
var initial_bgm: String = "battle"
var current_bgm_track: String = ""
var _players: Array[AudioStreamPlayer] = []
var _bgm_player: AudioStreamPlayer
var _bgm_tween: Tween
var _streams := {} # { key: AudioStream }
var _bgm_cache := {} # { track_key: AudioStream }
var _pool_index: int = 0
var _player_tweens := {} # { AudioStreamPlayer: Tween }
var _player_keys := {} # { AudioStreamPlayer: String }


func _ready() -> void:
	for _i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.volume_db = -4.0
		add_child(p)
		_players.append(p)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -12.0
	_bgm_player.finished.connect(func() -> void:
		if not is_muted and _bgm_player.stream != null:
			_bgm_player.play()
	)
	add_child(_bgm_player)

	for key in SFX_PATHS.keys():
		var stream := _load_sfx_stream(SFX_PATHS[key])
		if stream != null:
			_streams[key] = stream

	_ensure_procedural_sfx()

	var ps := load("res://scripts/core/ProfileStore.gd") as GDScript
	ps.ensure_loaded()
	apply_audio_settings(ps.bgm_volume, ps.sfx_volume, ps.muted)
	if initial_bgm != "":
		play_bgm(initial_bgm, 0.0)


func _load_sfx_stream(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is AudioStream:
			return res
	if FileAccess.file_exists(path) and path.to_lower().ends_with(".wav"):
		return AudioStreamWAV.load_from_file(path)
	return null


func _load_bgm_stream(track_key: String) -> AudioStream:
	if _bgm_cache.has(track_key):
		return _bgm_cache[track_key]
	var candidates: Array = BGM_TRACKS.get(track_key, BGM_TRACKS["lobby"])
	for bpath in candidates:
		if ResourceLoader.exists(bpath):
			var bgm := load(bpath)
			if bgm is AudioStream:
				_bgm_cache[track_key] = bgm
				return bgm
	return null


func _target_bgm_db() -> float:
	return -80.0 if bgm_volume <= 0.001 else (linear_to_db(bgm_volume) - 8.0)


func play_race_battle_bgm(race_id: String, fade_sec: float = 0.35) -> void:
	var key := "battle_%s" % race_id
	if not BGM_TRACKS.has(key):
		key = "battle"
	play_bgm(key, fade_sec)


func play_race_hero_bgm(race_id: String, fade_sec: float = 0.35) -> void:
	var key := "hero_%s" % race_id
	if not BGM_TRACKS.has(key):
		key = "hero"
	play_bgm(key, fade_sec)


func play_bgm(track_key: String, fade_sec: float = 0.35) -> void:
	if _bgm_player == null:
		return
	if current_bgm_track == track_key and _bgm_player.playing:
		return
	var stream := _load_bgm_stream(track_key)
	if stream == null:
		return
	current_bgm_track = track_key
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()

	var target_db := _target_bgm_db()
	if fade_sec <= 0.01 or not _bgm_player.playing or is_muted:
		_bgm_player.stop()
		_bgm_player.stream = stream
		_bgm_player.volume_db = target_db
		_bgm_player.play(0.0)
		_bgm_player.stream_paused = is_muted or bgm_volume <= 0.001
		return

	_bgm_tween = create_tween()
	_bgm_tween.tween_property(_bgm_player, "volume_db", -34.0, fade_sec * 0.45)
	_bgm_tween.tween_callback(func() -> void:
		_bgm_player.stop()
		_bgm_player.stream = stream
		_bgm_player.play(0.0)
		_bgm_player.stream_paused = is_muted or bgm_volume <= 0.001
	)
	_bgm_tween.tween_property(_bgm_player, "volume_db", target_db, fade_sec * 0.55)


func apply_audio_settings(p_bgm: float, p_sfx: float, p_muted: bool) -> void:
	bgm_volume = clampf(p_bgm, 0.0, 1.0)
	sfx_volume = clampf(p_sfx, 0.0, 1.0)
	is_muted = p_muted
	if _bgm_player != null:
		_bgm_player.volume_db = -80.0 if bgm_volume <= 0.001 else (linear_to_db(bgm_volume) - 8.0)
		_bgm_player.stream_paused = is_muted or bgm_volume <= 0.001


func set_muted(muted: bool) -> void:
	is_muted = muted
	if _bgm_player != null:
		_bgm_player.stream_paused = is_muted or bgm_volume <= 0.001
	var ps := load("res://scripts/core/ProfileStore.gd") as GDScript
	ps.muted = muted
	ps.save_settings()
	if is_muted:
		for p in _players:
			_kill_player_tween(p)
			p.stop()
			_player_keys.erase(p)


func toggle_mute() -> bool:
	set_muted(not is_muted)
	return is_muted


func _kill_player_tween(p: AudioStreamPlayer) -> void:
	if _player_tweens.has(p):
		var tw: Tween = _player_tweens[p]
		if tw != null and tw.is_valid():
			tw.kill()
		_player_tweens.erase(p)


func stop_sfx(key: String) -> void:
	for p in _players:
		if _player_keys.get(p, "") == key:
			_kill_player_tween(p)
			p.stop()
			_player_keys.erase(p)


func play_sfx(key: String, pitch_jitter: float = 0.06, vol_offset_db: float = 0.0, base_pitch: float = 1.0) -> void:
	if is_muted or sfx_volume <= 0.001 or not _streams.has(key) or _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_pool_index]
	_pool_index = (_pool_index + 1) % _players.size()
	_kill_player_tween(p)
	_player_keys[p] = key
	p.stream = _streams[key]
	p.volume_db = linear_to_db(sfx_volume) - 3.0 + vol_offset_db
	var jitter := randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	p.pitch_scale = base_pitch * jitter
	p.play()
	if key == "rail_rumble":
		var tw := create_tween()
		tw.tween_interval(0.35)
		tw.tween_property(p, "volume_db", -60.0, 0.10)
		tw.tween_callback(func() -> void:
			if _player_keys.get(p, "") == "rail_rumble":
				p.stop()
				_player_keys.erase(p)
			_player_tweens.erase(p)
		)
		_player_tweens[p] = tw


## 전용 WAV 파일이 없는 시그니처 효과음을 PCM AudioStreamWAV로 자동 합성
func _ensure_procedural_sfx() -> void:
	if not _streams.has("gear_winch"):
		_streams["gear_winch"] = _synth_gear_winch()
	if not _streams.has("blood_splat"):
		_streams["blood_splat"] = _synth_blood_splat()
	if not _streams.has("cleaver_chop"):
		_streams["cleaver_chop"] = _synth_cleaver_chop()
	if not _streams.has("bite_crunch"):
		_streams["bite_crunch"] = _synth_bite_crunch()
	if not _streams.has("hammer_smash"):
		_streams["hammer_smash"] = _synth_hammer_smash()
	if not _streams.has("emerald_chime"):
		_streams["emerald_chime"] = _synth_emerald_chime()
	if not _streams.has("impact_thud"):
		_streams["impact_thud"] = _synth_impact_thud()
	if not _streams.has("card_place"):
		_streams["card_place"] = _synth_card_place()
	if not _streams.has("sword_clash"):
		_streams["sword_clash"] = _synth_sword_clash()
	if not _streams.has("magic_whoosh"):
		_streams["magic_whoosh"] = _synth_magic_whoosh()
	if not _streams.has("sun_laser"):
		_streams["sun_laser"] = _synth_sun_laser()
	if not _streams.has("thunder_crack"):
		_streams["thunder_crack"] = _synth_thunder_crack()
	if not _streams.has("lock_clank"):
		_streams["lock_clank"] = _synth_lock_clank()
	if not _streams.has("return_chime"):
		_streams["return_chime"] = _synth_return_chime()
	if not _streams.has("rail_click"):
		_streams["rail_click"] = _synth_rail_click()
	if not _streams.has("shield_clang"):
		_streams["shield_clang"] = _synth_shield_clang()
	if not _streams.has("buff_chime"):
		_streams["buff_chime"] = _synth_buff_chime()
	if not _streams.has("arrow_whoosh"):
		_streams["arrow_whoosh"] = _synth_arrow_whoosh()
	if not _streams.has("rail_rumble"):
		_streams["rail_rumble"] = _synth_rail_rumble()


func _make_wav(samples: PackedFloat32Array, mix_rate: int = 22050) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v: int = clampi(int(roundf(samples[i] * 32767.0)), -32768, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	wav.data = bytes
	return wav


func _synth_gear_winch() -> AudioStreamWAV:
	# 톱니바퀴가 찰칵-찰칵-찰칵 돌아가는 사슬 감김음 (0.42초)
	var sr := 22050
	var n := int(sr * 0.42)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(sr)
		var click_phase := fmod(t * 22.0, 1.0)
		var click_env := exp(-click_phase * 28.0)
		var metal := sin(TAU * 920.0 * t) * 0.45 + sin(TAU * 1480.0 * t) * 0.35 + randf_range(-0.25, 0.25)
		out[i] = clampf(metal * click_env * 0.72, -1.0, 1.0)
	return _make_wav(out, sr)


func _synth_blood_splat() -> AudioStreamWAV:
	# 갈고리 처형 종료 시 "푸슉!" 소리 (0.28초)
	var sr := 22050
	var n := int(sr * 0.28)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(sr)
		var env := exp(-t * 14.0) * minf(1.0, t * 90.0)
		var noise := randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.28)
		var hiss := (noise - lp) * 0.75 + sin(TAU * (180.0 - 110.0 * t / 0.28) * t) * 0.4
		out[i] = clampf(hiss * env * 0.9, -1.0, 1.0)
	return _make_wav(out, sr)


func _synth_cleaver_chop() -> AudioStreamWAV:
	# 묵직한 푸줏간 식칼 내려찍기 (0.22초)
	var sr := 22050
	var n := int(sr * 0.22)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(sr)
		var thud := sin(TAU * (150.0 * exp(-t * 12.0)) * t) * exp(-t * 18.0)
		var blade := sin(TAU * 2200.0 * t) * exp(-t * 38.0) * 0.35 + randf_range(-0.4, 0.4) * exp(-t * 25.0)
		out[i] = clampf((thud * 0.85 + blade * 0.5), -1.0, 1.0)
	return _make_wav(out, sr)


func _synth_bite_crunch() -> AudioStreamWAV:
	# 맹수 이빨 물어뜯는 소리 (0.20초)
	var sr := 22050
	var n := int(sr * 0.20)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(sr)
		var env := exp(-t * 22.0) * (1.0 + 0.5 * sin(TAU * 42.0 * t))
		var crunch := randf_range(-0.85, 0.85) + sin(TAU * 240.0 * t) * 0.45
		out[i] = clampf(crunch * env * 0.65, -1.0, 1.0)
	return _make_wav(out, sr)


func _synth_hammer_smash() -> AudioStreamWAV:
	# 드워프 거대 망치 강타 + 톱니 파편음 (0.38초)
	var sr := 22050
	var n := int(sr * 0.38)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(sr)
		var slam := sin(TAU * (110.0 * exp(-t * 8.0)) * t) * exp(-t * 9.0) * 0.9
		var clang := (sin(TAU * 780.0 * t) + 0.6 * sin(TAU * 1310.0 * t)) * exp(-t * 11.0) * 0.45
		var scatter := randf_range(-0.35, 0.35) * exp(-t * 14.0)
		out[i] = clampf(slam + clang + scatter, -1.0, 1.0)
	return _make_wav(out, sr)


func _synth_emerald_chime() -> AudioStreamWAV:
	# 엘프 에메랄드 파동 공명음 (0.45초)
	var sr := 22050
	var n := int(sr * 0.45)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(sr)
		var env := exp(-t * 5.2) * minf(1.0, t * 40.0)
		var chord := sin(TAU * 523.25 * t) * 0.38 + sin(TAU * 659.25 * t) * 0.32 + sin(TAU * 783.99 * t) * 0.28
		out[i] = clampf(chord * env * 0.65, -1.0, 1.0)
	return _make_wav(out, sr)


func _synth_impact_thud() -> AudioStreamWAV:
	# 짧은 저음 임팩트 썸 (80~120Hz 펀치, 0.16초)
	var sr := 22050
	var n := int(sr * 0.16)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(sr)
		var freq := 80.0 + 40.0 * exp(-t * 28.0)
		var env := exp(-t * 20.0) * minf(1.0, t * 220.0)
		var sub := sin(TAU * freq * t) * 0.92 + sin(TAU * freq * 0.5 * t) * 0.35
		var click := randf_range(-0.28, 0.28) * exp(-t * 65.0)
		out[i] = clampf((sub * env + click) * 0.95, -1.0, 1.0)
	return _make_wav(out, sr)


func _synth_card_place() -> AudioStreamWAV:
	# 카드를 전장에 툭! 내려놓는 묵직한 착지음 (0.11초)
	var sr := 22050
	var n := int(sr * 0.11)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(sr)
		var tap := sin(TAU * (190.0 * exp(-t * 24.0)) * t) * exp(-t * 36.0) * 0.85
		var wood := randf_range(-0.32, 0.32) * exp(-t * 52.0)
		out[i] = clampf(tap + wood, -1.0, 1.0)
	return _make_wav(out, sr)


func _synth_sword_clash() -> AudioStreamWAV:
	# 검/창 근접 충돌 금속음 (0.20초)
	var sr := 22050
	var n := int(sr * 0.20)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(sr)
		var env := exp(-t * 17.0)
		var metal := sin(TAU * 1680.0 * t) * 0.42 + sin(TAU * 2420.0 * t) * 0.34 + sin(TAU * 3310.0 * t) * 0.22
		var spark := randf_range(-0.35, 0.35) * exp(-t * 42.0)
		out[i] = clampf((metal * env + spark) * 0.72, -1.0, 1.0)
	return _make_wav(out, sr)


func _synth_magic_whoosh() -> AudioStreamWAV:
	# 마법 시전 공명 바람 스우시 (0.24초)
	var sr := 22050
	var n := int(sr * 0.24)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(sr)
		var env := sin(clampf(t / 0.24, 0.0, 1.0) * PI) * exp(-t * 4.5)
		var sweep := sin(TAU * lerpf(320.0, 960.0, t / 0.24) * t) * 0.40
		var air := randf_range(-0.45, 0.45) * 0.55
		out[i] = clampf((sweep + air) * env * 0.78, -1.0, 1.0)
	return _make_wav(out, sr)


func _synth_sun_laser() -> AudioStreamWAV:
	# 태양 광선 3단계 레이저음: 짧은 차지(0.08초) → 고에너지 광선 발사 + 임팩트 (0.44초)
	var sr := 22050
	var n := int(sr * 0.44)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(sr)
		if t < 0.08:
			var k := t / 0.08
			var freq := lerpf(420.0, 1180.0, k * k)
			out[i] = clampf(sin(TAU * freq * t) * (0.25 + 0.55 * k), -1.0, 1.0)
		else:
			var bt := t - 0.08
			var env := exp(-bt * 6.5)
			var beam := sin(TAU * 980.0 * t) * 0.36 + sin(TAU * 1470.0 * t) * 0.28 + sin(TAU * 240.0 * t) * 0.26
			var fizz := randf_range(-0.22, 0.22) * exp(-bt * 9.0)
			out[i] = clampf((beam * env + fizz) * 0.85, -1.0, 1.0)
	return _make_wav(out, sr)


func _synth_thunder_crack() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.30)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(sr)
		var snap := randf_range(-1.0, 1.0) * exp(-t * 28.0) * 0.8
		var rumble := sin(TAU * lerpf(180.0, 55.0, t / 0.30) * t) * exp(-t * 8.0) * 0.6
		out[i] = clampf(snap + rumble, -1.0, 1.0)
	return _make_wav(out, sr)


func _synth_lock_clank() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.22)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(sr)
		var env := exp(-t * 22.0)
		var bolt := sin(TAU * 680.0 * t) * 0.45 + sin(TAU * 1340.0 * t) * 0.35 + sin(TAU * 2120.0 * t) * 0.25
		var click := randf_range(-0.4, 0.4) * exp(-t * 55.0)
		out[i] = clampf((bolt * env + click) * 0.85, -1.0, 1.0)
	return _make_wav(out, sr)


func _synth_return_chime() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.32)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(sr)
		var env := exp(-t * 9.0)
		var note := sin(TAU * 587.33 * t) * 0.45 + sin(TAU * 880.0 * t) * 0.35 + sin(TAU * 1174.66 * t) * 0.22
		out[i] = clampf(note * env * 0.78, -1.0, 1.0)
	return _make_wav(out, sr)


func _synth_rail_click() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.16)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(sr)
		var p1 := exp(-t * 48.0)
		var p2 := exp(-maxf(0.0, t - 0.06) * 48.0) if t >= 0.06 else 0.0
		var metal := sin(TAU * 1120.0 * t) * 0.5 + randf_range(-0.35, 0.35)
		out[i] = clampf(metal * (p1 + p2 * 0.8) * 0.75, -1.0, 1.0)
	return _make_wav(out, sr)


func _synth_shield_clang() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.26)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(sr)
		var env := exp(-t * 14.0)
		var ring := sin(TAU * 820.0 * t) * 0.42 + sin(TAU * 1245.0 * t) * 0.36 + sin(TAU * 1980.0 * t) * 0.24
		out[i] = clampf(ring * env * 0.85, -1.0, 1.0)
	return _make_wav(out, sr)


func _synth_buff_chime() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.30)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(sr)
		var env := exp(-t * 8.5)
		var freq := 523.25 if t < 0.09 else (659.25 if t < 0.18 else 783.99)
		var tone := sin(TAU * freq * t) * 0.52 + sin(TAU * freq * 2.0 * t) * 0.24
		out[i] = clampf(tone * env * 0.78, -1.0, 1.0)
	return _make_wav(out, sr)


func _synth_arrow_whoosh() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.18)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(sr)
		var env := sin(clampf(t / 0.18, 0.0, 1.0) * PI) * exp(-t * 6.0)
		var twang := sin(TAU * lerpf(560.0, 220.0, t / 0.18) * t) * 0.42
		var wind := randf_range(-0.45, 0.45) * 0.65
		out[i] = clampf((twang + wind) * env * 0.85, -1.0, 1.0)
	return _make_wav(out, sr)


func _synth_rail_rumble() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.34)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(sr)
		var env := exp(-t * 5.2)
		var chug := sin(TAU * 95.0 * t) * 0.50 + sin(TAU * 145.0 * t) * 0.30
		var clatter := randf_range(-0.35, 0.35) * (0.4 + 0.6 * absf(sin(TAU * 16.0 * t)))
		out[i] = clampf((chug + clatter) * env * 0.85, -1.0, 1.0)
	return _make_wav(out, sr)
