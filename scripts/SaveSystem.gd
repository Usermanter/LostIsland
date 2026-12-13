extends Node
## SaveSystem —— 单存档位，写入 user://（Android 映射到 internalDataPath）

const SAVE_PATH := "user://save_slot0.json"
const META_PATH := "user://meta.json"

var data: Dictionary = {}
var meta: Dictionary = {}

func _ready() -> void:
	load_meta()

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func save_game(state) -> bool:
	var d: Dictionary = state.to_dict()
	d["saved_at"] = Time.get_unix_time_from_system()
	d["app_version"] = GState.app_version
	d["save_version"] = 3
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("save failed: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify(d, "  "))
	f.close()
	data = d
	# 隐藏标记单独存一份，删档也不丢
	meta["seen_ending"] = bool(d.get("seen_ending", false))
	meta["loop_count"] = int(d.get("loop_count", 1))
	save_meta()
	return true

func load_game() -> Dictionary:
	if not has_save():
		return {}
	var txt := FileAccess.get_file_as_string(SAVE_PATH)
	var j = JSON.parse_string(txt)
	if typeof(j) != TYPE_DICTIONARY:
		return {}
	data = j
	return data

func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	data = {}

func save_meta() -> void:
	var f := FileAccess.open(META_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(meta))
	f.close()

func load_meta() -> void:
	if not FileAccess.file_exists(META_PATH):
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
	if typeof(j) == TYPE_DICTIONARY:
		meta = j
