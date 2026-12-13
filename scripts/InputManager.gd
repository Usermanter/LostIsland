extends Node
## InputManager —— 三源输入统一：键盘 / 手柄 / 触屏虚拟键
## 手柄动作映射可改，写入 user://controls.cfg；支持热插拔检测

const CFG := "user://controls.cfg"
const ACTIONS := ["left", "right", "up", "down", "jump", "attack", "interact", "inventory", "craft", "menu"]

## 默认映射：动作 -> {btn:int} 或 {axis:int, dir:-1|1}
var pad_map: Dictionary = {
	"jump":      {"btn": 0},   # A
	"attack":    {"btn": 2},   # X
	"interact":  {"btn": 3},   # Y
	"inventory": {"btn": 1},   # B
	"craft":     {"btn": 9},   # LB
	"menu":      {"btn": 6},   # START
	"left":      {"axis": 0, "dir": -1},
	"right":     {"axis": 0, "dir": 1},
	"up":        {"axis": 1, "dir": -1},
	"down":      {"axis": 1, "dir": 1},
}

var pad_name: String = ""
var pad_connected: bool = false
var touch_enabled: bool = true
var remap_target: String = ""
var use_pad: bool = true

var _held: Dictionary = {}
var _prev: Dictionary = {}
var _virt: Dictionary = {}       # 触屏虚拟键

signal pad_changed(connected: bool, pad_name: String)
signal remap_done(action: String, human: String)

func _ready() -> void:
	load_cfg()
	Input.joy_connection_changed.connect(_on_joy_conn)
	_refresh_pad()

func _on_joy_conn(_device: int, _connected: bool) -> void:
	_refresh_pad()

func _refresh_pad() -> void:
	var pads := Input.get_connected_joypads()
	pad_connected = pads.size() > 0
	pad_name = Input.get_joy_name(pads[0]) if pad_connected else ""
	pad_changed.emit(pad_connected, pad_name)

func _process(_dt: float) -> void:
	for a in ACTIONS:
		_prev[a] = bool(_held.get(a, false))
		_held[a] = _sample(a)

func _sample(a: String) -> bool:
	if InputMap.has_action(a) and Input.is_action_pressed(a):
		return true
	if bool(_virt.get(a, false)):
		return true
	if not pad_connected or not use_pad:
		return false
	var m: Dictionary = pad_map.get(a, {})
	if m.has("btn"):
		return Input.is_joy_button_pressed(0, int(m["btn"]))
	if m.has("axis"):
		var v := Input.get_joy_axis(0, int(m["axis"]))
		var d := int(m.get("dir", 1))
		return (v > 0.35) if d > 0 else (v < -0.35)
	return false

func held(a: String) -> bool:
	return bool(_held.get(a, false))

func pressed(a: String) -> bool:
	return bool(_held.get(a, false)) and not bool(_prev.get(a, false))

## 移动轴：手柄摇杆给模拟量，键盘/触屏给 ±1
func axis_x() -> float:
	var v := 0.0
	if held("left"):
		v -= 1.0
	if held("right"):
		v += 1.0
	if pad_connected and use_pad:
		var m: Dictionary = pad_map.get("right", {})
		if m.has("axis"):
			var raw := Input.get_joy_axis(0, int(m["axis"]))
			if absf(raw) > 0.20:
				v = clampf(v + raw, -1.0, 1.0)
	return clampf(v, -1.0, 1.0)

func axis_y() -> float:
	var v := 0.0
	if held("up"):
		v -= 1.0
	if held("down"):
		v += 1.0
	return clampf(v, -1.0, 1.0)

## 触屏虚拟键（HUD 调用）
func set_virtual(a: String, down: bool) -> void:
	_virt[a] = down

# ---------------- 重映射 ----------------
func begin_remap(a: String) -> void:
	remap_target = a

func cancel_remap() -> void:
	remap_target = ""
	remap_done.emit("", "已取消")

func _unhandled_input(e: InputEvent) -> void:
	if remap_target == "":
		return
	if e is InputEventJoypadButton and e.pressed:
		pad_map[remap_target] = {"btn": e.button_index}
		_finish_remap()
	elif e is InputEventJoypadMotion and absf(e.axis_value) > 0.6:
		pad_map[remap_target] = {"axis": e.axis, "dir": 1 if e.axis_value > 0.0 else -1}
		_finish_remap()
	elif e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		cancel_remap()

func _finish_remap() -> void:
	var a := remap_target
	remap_target = ""
	save_cfg()
	remap_done.emit(a, describe(a))
	get_viewport().set_input_as_handled()

func describe(a: String) -> String:
	var m: Dictionary = pad_map.get(a, {})
	if m.has("btn"):
		return _btn_name(int(m["btn"]))
	if m.has("axis"):
		var ax := int(m["axis"])
		var d := int(m.get("dir", 1))
		if ax == 0:
			return "左摇杆→" if d > 0 else "左摇杆←"
		if ax == 1:
			return "左摇杆↓" if d > 0 else "左摇杆↑"
		if ax == 2:
			return "右摇杆→" if d > 0 else "右摇杆←"
		return "右摇杆↓" if d > 0 else "右摇杆↑"
	return "未绑定"

func _btn_name(b: int) -> String:
	var n := {0: "A", 1: "B", 2: "X", 3: "Y", 4: "BACK", 5: "GUIDE", 6: "START",
		7: "左摇杆按下", 8: "右摇杆按下", 9: "LB", 10: "RB",
		11: "十字上", 12: "十字下", 13: "十字左", 14: "十字右"}
	return "手柄 " + str(n.get(b, "BTN%d" % b))

# ---------------- 持久化 ----------------
func save_cfg() -> void:
	var f := FileAccess.open(CFG, FileAccess.WRITE)
	if f == null:
		return
	for a in ACTIONS:
		var m: Dictionary = pad_map.get(a, {})
		if m.has("btn"):
			f.store_line("%s.btn=%d" % [a, int(m["btn"])])
		elif m.has("axis"):
			f.store_line("%s.axis=%d" % [a, int(m["axis"])])
			f.store_line("%s.dir=%d" % [a, int(m.get("dir", 1))])
	f.store_line("touch=%d" % (1 if touch_enabled else 0))
	f.close()

func load_cfg() -> void:
	if not FileAccess.file_exists(CFG):
		return
	var f := FileAccess.open(CFG, FileAccess.READ)
	if f == null:
		return
	var tmp: Dictionary = {}
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var eq := line.find("=")
		if eq <= 0:
			continue
		var k := line.substr(0, eq)
		var v := int(line.substr(eq + 1))
		if k == "touch":
			touch_enabled = v == 1
			continue
		var dot := k.find(".")
		if dot <= 0:
			continue
		var act := k.substr(0, dot)
		var prop := k.substr(dot + 1)
		if not tmp.has(act):
			tmp[act] = {}
		tmp[act][prop] = v
	f.close()
	for a in tmp:
		var e: Dictionary = tmp[a]
		if e.has("btn"):
			pad_map[a] = {"btn": int(e["btn"])}
		elif e.has("axis"):
			pad_map[a] = {"axis": int(e["axis"]), "dir": int(e.get("dir", 1))}
