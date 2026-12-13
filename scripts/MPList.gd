extends CanvasLayer
## MPList —— 局域网服务器列表，界面参照 Minecraft 1.8.9 多人游戏
## 列表（名称/地址/延迟）+ 刷新 + 直接连接 + 添加服务器 + 加入服务器

var main: Node2D

var root: Control
var list_box: VBoxContainer
var _sel: int = -1
var _rows: Array = []
var _join_btn: Button
var _dlg: Control
var _dlg_mode: String = "direct"
var _dlg_title: Label
var _addr: LineEdit
var _status: Label
var _scan_lbl: Label
var _ping_t := 0.0

func _ready() -> void:
	layer = 21
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_build()
	Net.servers_updated.connect(_refresh)
	Net.ping_result.connect(func(_k: String, _ms: int): _refresh())
	Net.connected_ok.connect(_on_joined)
	Net.connect_failed.connect(func(r: String): _set_status("加入失败：" + r))

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.055, 0.065, 0.085, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	var title := Label.new()
	title.text = "多人游戏"
	title.position = Vector2(48, 26)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.94, 0.95, 0.96))
	root.add_child(title)

	# 列表外框（MC 风格的深色凹槽）
	var frame := Panel.new()
	frame.position = Vector2(48, 74)
	frame.custom_minimum_size = Vector2(1184, 400)
	frame.size = Vector2(1184, 400)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.02, 0.03, 1.0)
	sb.border_color = Color(0.0, 0.0, 0.0, 1.0)
	sb.set_border_width_all(3)
	# 内嵌亮线，模仿 MC 的 3D 凹槽
	sb.border_width_top = 2
	sb.border_width_left = 2
	sb.border_color = Color(0.38, 0.38, 0.38, 1.0)
	frame.add_theme_stylebox_override("panel", sb)
	root.add_child(frame)

	var sc := ScrollContainer.new()
	sc.position = Vector2(52, 78)
	sc.custom_minimum_size = Vector2(1176, 392)
	sc.size = Vector2(1176, 392)
	root.add_child(sc)
	list_box = VBoxContainer.new()
	list_box.add_theme_constant_override("separation", 2)
	sc.add_child(list_box)

	_scan_lbl = Label.new()
	_scan_lbl.position = Vector2(50, 482)
	_scan_lbl.add_theme_font_size_override("font_size", 16)
	_scan_lbl.add_theme_color_override("font_color", Color(0.62, 0.72, 0.78))
	root.add_child(_scan_lbl)

	# 底部按钮行：加入服务器 / 直接连接 / 添加服务器 / 刷新 / 返回
	var row := HBoxContainer.new()
	row.position = Vector2(48, 520)
	row.add_theme_constant_override("separation", 8)
	root.add_child(row)
	_join_btn = _mc_btn("加入服务器", func(): _join_selected(), 200)
	_join_btn.disabled = true
	row.add_child(_join_btn)
	row.add_child(_mc_btn("直接连接", func(): _open_dialog("direct"), 180))
	row.add_child(_mc_btn("添加服务器", func(): _open_dialog("add"), 200))
	row.add_child(_mc_btn("刷新", func(): _refresh_all(), 140))
	row.add_child(_mc_btn("返回", func(): main._close_mp(), 140))

	_status = Label.new()
	_status.position = Vector2(50, 588)
	_status.add_theme_font_size_override("font_size", 16)
	_status.add_theme_color_override("font_color", Color(0.86, 0.78, 0.60))
	root.add_child(_status)

	_build_dialog()

func _mc_btn(t: String, cb: Callable, w: float) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(w, 52)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Color(0.93, 0.93, 0.93))
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0.36, 0.36, 0.36, 1.0)
	n.border_color = Color(0.62, 0.62, 0.62, 1.0)
	n.border_width_top = 2
	n.border_width_left = 2
	n.border_width_bottom = 3
	n.border_width_right = 3
	n.set_corner_radius_all(0)
	b.add_theme_stylebox_override("normal", n)
	var h: StyleBoxFlat = n.duplicate()
	h.bg_color = Color(0.44, 0.52, 0.56, 1.0)
	h.border_color = Color(0.85, 0.92, 0.96, 1.0)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("focus", h)
	var p: StyleBoxFlat = n.duplicate()
	p.bg_color = Color(0.24, 0.24, 0.24, 1.0)
	b.add_theme_stylebox_override("pressed", p)
	var d: StyleBoxFlat = n.duplicate()
	d.bg_color = Color(0.22, 0.22, 0.22, 1.0)
	b.add_theme_stylebox_override("disabled", d)
	b.pressed.connect(cb)
	return b

func _color_ping(ms: int) -> Color:
	if ms < 0:
		return Color(0.78, 0.32, 0.30)
	if ms < 80:
		return Color(0.42, 0.86, 0.44)
	if ms < 180:
		return Color(0.86, 0.82, 0.36)
	return Color(0.88, 0.52, 0.30)

func _refresh() -> void:
	if list_box == null:
		return
	var keep := _sel
	for c in list_box.get_children():
		c.queue_free()
	_rows.clear()

	var entries: Array = []
	for s in Net.servers:
		entries.append({"s": s, "local": true})
	for s in Net.saved_servers:
		var dup := false
		for e in entries:
			if str(e["s"]["ip"]) == str(s["ip"]) and int(e["s"]["port"]) == int(s["port"]):
				dup = true
		if not dup:
			entries.append({"s": {"name": s["name"], "ip": s["ip"], "port": s["port"],
				"ping": -1, "players": 0, "max": 0, "motd": "", "ver": ""}, "local": false})

	if entries.is_empty():
		var empty := Label.new()
		empty.text = "正在扫描局域网…（也可以「直接连接」或「添加服务器」）"
		empty.add_theme_font_size_override("font_size", 17)
		empty.add_theme_color_override("font_color", Color(0.55, 0.60, 0.64))
		list_box.add_child(empty)
		list_box.add_child(_empty_placeholder("", true))
		_join_btn.disabled = true
		_sel = -1
		return

	for i in entries.size():
		var e: Dictionary = entries[i]
		var s: Dictionary = e["s"]
		var row := _server_row(s, i)
		list_box.add_child(row)
		_rows.append(row)
	if keep >= 0 and keep < _rows.size():
		_select(keep)
	else:
		_sel = -1
		_join_btn.disabled = true

func _empty_placeholder(_t: String, _b: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 1)
	return c

func _server_row(s: Dictionary, idx: int) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(1160, 46)
	b.toggle_mode = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.06, 0.07, 1.0)
	sb.border_color = Color(0.0, 0.0, 0.0, 0.0)
	b.add_theme_stylebox_override("normal", sb)
	var h: StyleBoxFlat = sb.duplicate()
	h.bg_color = Color(0.16, 0.18, 0.20, 1.0)
	h.border_color = Color(0.60, 0.72, 0.80, 1.0)
	h.set_border_width_all(2)
	b.add_theme_stylebox_override("hover", h)
	var pr: StyleBoxFlat = sb.duplicate()
	pr.bg_color = Color(0.20, 0.26, 0.30, 1.0)
	pr.border_color = Color(0.78, 0.90, 0.96, 1.0)
	pr.set_border_width_all(2)
	b.add_theme_stylebox_override("pressed", pr)
	var fo: StyleBoxFlat = pr.duplicate()
	b.add_theme_stylebox_override("focus", fo)
	b.pressed.connect(func(): _on_row(idx))

	# 内部排版：左名称/地址，右延迟与人数
	var inner := Control.new()
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(inner)

	var nm := Label.new()
	nm.text = "  " + str(s.get("name", "未命名"))
	nm.add_theme_font_size_override("font_size", 19)
	nm.add_theme_color_override("font_color", Color(0.94, 0.95, 0.96))
	nm.position = Vector2(10, 4)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(nm)

	var sub := Label.new()
	var motd := str(s.get("motd", ""))
	var addr := "%s:%d" % [str(s.get("ip", "")), int(s.get("port", 0))]
	sub.text = "  " + addr + ("   " + motd if motd != "" else "")
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(0.62, 0.68, 0.72))
	sub.position = Vector2(10, 25)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(sub)

	var ping := int(s.get("ping", -1))
	var pl := Label.new()
	var ping_txt := "???" if ping < 0 else "%d ms" % ping
	pl.text = ping_txt
	pl.add_theme_font_size_override("font_size", 16)
	pl.add_theme_color_override("font_color", _color_ping(ping))
	pl.position = Vector2(960, 12)
	pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(pl)

	# 延迟信号条（MC 那种阶梯柱）
	var bars := HBoxContainer.new()
	bars.position = Vector2(1040, 14)
	bars.add_theme_constant_override("separation", 2)
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(bars)
	var lv := 0
	if ping >= 0:
		lv = 5 if ping < 60 else (4 if ping < 120 else (3 if ping < 200 else (2 if ping < 350 else 1)))
	for i in 5:
		var bar := ColorRect.new()
		bar.custom_minimum_size = Vector2(5, 5 + i * 3)
		bar.size = Vector2(5, 5 + i * 3)
		bar.color = _color_ping(ping) if i < lv else Color(0.28, 0.30, 0.32)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bars.add_child(bar)

	var cnt := Label.new()
	var mx := int(s.get("max", 0))
	cnt.text = "%d/%d" % [int(s.get("players", 0)), mx] if mx > 0 else ""
	cnt.add_theme_font_size_override("font_size", 15)
	cnt.add_theme_color_override("font_color", Color(0.72, 0.78, 0.82))
	cnt.position = Vector2(1080, 14)
	cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(cnt)

	if str(s.get("ver", "")) != "" and str(s.get("ver", "")) != Net.GAME_VER:
		var w := Label.new()
		w.text = "版本不同 %s" % str(s.get("ver", ""))
		w.add_theme_font_size_override("font_size", 13)
		w.add_theme_color_override("font_color", Color(0.90, 0.60, 0.34))
		w.position = Vector2(860, 26)
		w.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(w)
	return b

func _on_row(idx: int) -> void:
	_select(idx)
	# 双击语义：直接加入（移动端一次点击选中，再点「加入服务器」）
	if idx < _rows.size() and idx >= 0:
		pass

func _select(idx: int) -> void:
	_sel = idx
	for i in _rows.size():
		var r: Button = _rows[i]
		r.button_pressed = (i == idx)
	_join_btn.disabled = idx < 0

func _entries_data() -> Array:
	var out: Array = []
	for s in Net.servers:
		out.append(s)
	for s in Net.saved_servers:
		var dup := false
		for e in out:
			if str(e["ip"]) == str(s["ip"]) and int(e["port"]) == int(s["port"]):
				dup = true
		if not dup:
			out.append({"name": s["name"], "ip": s["ip"], "port": s["port"], "ping": -1,
				"players": 0, "max": 0, "motd": "", "ver": ""})
	return out

func _join_selected() -> void:
	var es := _entries_data()
	if _sel < 0 or _sel >= es.size():
		return
	var s: Dictionary = es[_sel]
	_set_status("正在连接 %s:%d …" % [str(s["ip"]), int(s["port"])])
	Net.join(str(s["ip"]), int(s["port"]))

func _on_joined() -> void:
	_set_status("已连接，正在进入岛屿…")
	main._close_mp()
	main.start_game("mp")

func _refresh_all() -> void:
	Net.start_discovery()
	Net.ping_all()
	_refresh()

func _process(dt: float) -> void:
	if not visible:
		return
	_ping_t += dt
	if _ping_t > 4.0:
		_ping_t = 0.0
		if Net.servers.size() > 0:
			Net.ping_all()
		Net.broadcast_probe()
	var n := Net.servers.size()
	if _scan_lbl:
		_scan_lbl.text = "局域网房间：%d 个  ·  端口 %d  ·  协议 %d" % [n, Net.DISCOVER_PORT, Net.PROTO]

# ---------------- 直接连接 / 添加服务器 对话框 ----------------
func _build_dialog() -> void:
	_dlg = Control.new()
	_dlg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dlg.visible = false
	root.add_child(_dlg)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dlg.add_child(dim)

	var box := Panel.new()
	box.position = Vector2(340, 220)
	box.custom_minimum_size = Vector2(600, 240)
	box.size = Vector2(600, 240)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.13, 0.14, 1.0)
	sb.border_color = Color(0.55, 0.55, 0.55, 1.0)
	sb.set_border_width_all(3)
	box.add_theme_stylebox_override("panel", sb)
	_dlg.add_child(box)

	_dlg_title = Label.new()
	_dlg_title.text = "直接连接"
	_dlg_title.position = Vector2(24, 18)
	_dlg_title.add_theme_font_size_override("font_size", 22)
	box.add_child(_dlg_title)

	var lab := Label.new()
	lab.text = "服务器地址（IP 或 IP:端口）"
	lab.position = Vector2(24, 62)
	lab.add_theme_font_size_override("font_size", 15)
	lab.add_theme_color_override("font_color", Color(0.70, 0.74, 0.78))
	box.add_child(lab)

	_addr = LineEdit.new()
	_addr.position = Vector2(24, 88)
	_addr.custom_minimum_size = Vector2(552, 46)
	_addr.size = Vector2(552, 46)
	_addr.text = "192.168.1.2:%d" % Net.DEFAULT_PORT
	_addr.add_theme_font_size_override("font_size", 18)
	box.add_child(_addr)

	var row2 := HBoxContainer.new()
	row2.position = Vector2(24, 156)
	row2.add_theme_constant_override("separation", 10)
	box.add_child(row2)
	row2.add_child(_mc_btn("确定", func(): _dialog_ok(), 200))
	row2.add_child(_mc_btn("取消", func(): _dlg.visible = false, 200))

func _open_dialog(mode: String) -> void:
	_dlg_mode = mode
	_dlg.visible = true
	_dlg_title.text = "直接连接" if mode == "direct" else "添加服务器"
	_addr.text = "192.168.1.2:%d" % Net.DEFAULT_PORT
	_addr.grab_focus()

func _dialog_ok() -> void:
	var raw := _addr.text.strip_edges()
	if raw == "":
		return
	var ip := raw
	var port := Net.DEFAULT_PORT
	if raw.find(":") > 0:
		var p := raw.split(":")
		ip = p[0]
		port = int(p[1])
	_dlg.visible = false
	if _dlg_mode == "add":
		Net.add_saved("手动添加：%s" % ip, ip, port)
		_set_status("已添加 %s:%d" % [ip, port])
		_refresh()
	else:
		_set_status("正在连接 %s:%d …" % [ip, port])
		Net.join(ip, port)

func _set_status(t: String) -> void:
	if _status:
		_status.text = t
