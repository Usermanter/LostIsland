extends RefCounted
class_name PhaseManager
## 叙事阶段状态机：由 flags / clues 条件驱动，不硬编码在输入处理里

var defs: Dictionary = {}
var phase_ix: int = 0
var flags: Dictionary = {}          # id -> true
var clues_found: Dictionary = {}    # id -> true
var loop_count: int = 1
var seen_ending: bool = false       # 隐藏标记，跨周目保留
var said_warnings: int = 0

func load_defs(path: String) -> void:
	if not FileAccess.file_exists(path):
		return
	var txt := FileAccess.get_file_as_string(path)
	var j = JSON.parse_string(txt)
	if typeof(j) == TYPE_DICTIONARY:
		defs = j

func phases() -> Array:
	return defs.get("phases", [])

func current_id() -> String:
	var ps: Array = phases()
	if phase_ix < 0 or phase_ix >= ps.size():
		return "beach"
	return str(ps[phase_ix].get("id", "beach"))

func current_name() -> String:
	var ps: Array = phases()
	if phase_ix >= 0 and phase_ix < ps.size():
		return str(ps[phase_ix].get("name", ""))
	return ""

func set_flag(id: String) -> void:
	flags[id] = true

func has_flag(id: String) -> bool:
	return bool(flags.get(id, false))

## 条件表达式： "flag:has_axe" / "clues>=2" / "flag:x" ...
func _cond_ok(cond: String) -> bool:
	cond = cond.strip_edges()
	if cond.begins_with("flag:"):
		return has_flag(cond.substr(5))
	if cond.find(">=") > 0:
		var p := cond.split(">=")
		var lhs := p[0].strip_edges()
		var rhs := int(p[1].strip_edges())
		var val := 0
		if lhs == "clues":
			val = clue_count()
		elif lhs.begins_with("flag:"):
			val = 1 if has_flag(lhs.substr(5)) else 0
		return val >= rhs
	return false

func _entry_ok(entry: Dictionary) -> bool:
	var conds = entry.get("enter", [])
	for c in conds:
		if not _cond_ok(str(c)):
			return false
	return true

## 每帧/每次事件后调用：条件满足则推进（可连跳多级）
func evaluate() -> Array:
	var advanced: Array = []
	var ps: Array = phases()
	var guard := 0
	while phase_ix + 1 < ps.size() and guard < 8:
		guard += 1
		var nxt: Dictionary = ps[phase_ix + 1]
		if _entry_ok(nxt):
			phase_ix += 1
			advanced.append(str(nxt.get("id", "")))
		else:
			break
	return advanced

func add_clue(id: String) -> bool:
	if clues_found.has(id):
		return false
	var known := false
	for c in defs.get("clues", []):
		if str(c.get("id", "")) == id:
			known = true
			break
	if not known:
		return false
	clues_found[id] = true
	return true

func has_clue(id: String) -> bool:
	return clues_found.has(id)

func clue_count() -> int:
	return clues_found.size()

func clue_def(id: String) -> Dictionary:
	for c in defs.get("clues", []):
		if str(c.get("id", "")) == id:
			return c
	return {}

func clues_for_ending() -> int:
	var fog: Dictionary = defs.get("fog_zone", {})
	return int(fog.get("clues_for_ending", 3))

func warning_text() -> String:
	return str(defs.get("warning_text", "别往北岸飞。"))

func ending_requires_met() -> bool:
	var fog: Dictionary = defs.get("fog_zone", {})
	var req := str(fog.get("ending_requires", "flag:heli_built"))
	return _cond_ok(req)

## 彩蛋结束：清本轮进度，保留 seen_ending 供周目差异化
func reset_for_new_loop() -> void:
	seen_ending = true
	loop_count += 1
	phase_ix = 0
	flags.clear()
	clues_found.clear()
	said_warnings = 0

func to_dict() -> Dictionary:
	return {
		"phase_ix": phase_ix,
		"flags": flags.duplicate(),
		"clues": clues_found.keys(),
		"loop_count": loop_count,
		"seen_ending": seen_ending,
		"said_warnings": said_warnings,
	}

func from_dict(d: Dictionary) -> void:
	if typeof(d) != TYPE_DICTIONARY or d.is_empty():
		return
	phase_ix = int(d.get("phase_ix", 0))
	var f = d.get("flags", {})
	flags.clear()
	if typeof(f) == TYPE_DICTIONARY:
		for k in f:
			flags[str(k)] = true
	clues_found.clear()
	var cl = d.get("clues", [])
	if typeof(cl) == TYPE_ARRAY:
		for c in cl:
			clues_found[str(c)] = true
	loop_count = int(d.get("loop_count", 1))
	seen_ending = bool(d.get("seen_ending", false))
	said_warnings = int(d.get("said_warnings", 0))
