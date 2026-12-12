class_name CardDefinitionDatabase
extends RefCounted

## Phase 2 읽기 전용 카드 정의 저장소.
## res://data/card_defs/<race_id>.json 을 로드해 card_id → 정의字典 으로 합친다.
## 반환값은 항상 깊은 복사본이므로 런타임이 정의를 변경할 수 없다.
## 엔진 실행 경로는 기존 meta를 그대로 사용하며, 이 DB는 표현/조회 전용이다.

const DEFS_DIR := "res://data/card_defs"
const SCHEMA_VERSION := 1
const ROLES := ["ally", "enemy", "empty", "building", "unit", "line", "self"]

static var _loaded: bool = false
static var _defs: Dictionary = {}
static var _invalid_files: Array[String] = []


static func ensure_loaded() -> void:
	if not _loaded:
		reload()


static func reload() -> void:
	_loaded = true
	_defs.clear()
	_invalid_files.clear()
	var dir := DirAccess.open(DEFS_DIR)
	if dir == null:
		push_warning("[CardDefinitionDatabase] missing directory: %s" % DEFS_DIR)
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if fname.ends_with(".json"):
			_load_file(DEFS_DIR + "/" + fname, fname)
		fname = dir.get_next()
	dir.list_dir_end()


static func _load_file(path: String, fname: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		_invalid_files.append(fname)
		return
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY or int((parsed as Dictionary).get("schema_version", 0)) != SCHEMA_VERSION:
		_invalid_files.append(fname)
		push_warning("[CardDefinitionDatabase] invalid schema: %s" % path)
		return
	var defs: Variant = (parsed as Dictionary).get("definitions", {})
	if typeof(defs) != TYPE_DICTIONARY:
		_invalid_files.append(fname)
		return
	for raw_id in (defs as Dictionary).keys():
		var cid := str(raw_id)
		var entry: Variant = (defs as Dictionary)[raw_id]
		if cid == "" or typeof(entry) != TYPE_DICTIONARY:
			continue
		_defs[cid] = entry


static func has_definition(card_id: String) -> bool:
	ensure_loaded()
	return _defs.has(card_id)


static func get_definition(card_id: String) -> Dictionary:
	ensure_loaded()
	if not _defs.has(card_id):
		return {}
	return (_defs[card_id] as Dictionary).duplicate(true)


static func get_parts(card_id: String, part: String) -> Array:
	var def := get_definition(card_id)
	var raw: Variant = def.get(part, [])
	if typeof(raw) != TYPE_ARRAY:
		return []
	return (raw as Array).duplicate(true)


static func get_all_ids() -> Array[String]:
	ensure_loaded()
	var out: Array[String] = []
	for cid in _defs.keys():
		out.append(str(cid))
	out.sort()
	return out


static func get_invalid_files() -> Array[String]:
	ensure_loaded()
	return _invalid_files.duplicate()


static func is_valid_role(role: String) -> bool:
	return ROLES.has(role)
