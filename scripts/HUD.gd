extends CanvasLayer
## HUD —— 生存条 / 提示 / 背包 / 制作 / 触屏虚拟按键 / 线索弹窗

var main: Node2D

var root: Control
var inv_panel: Control
var craft_panel: Control
var clue_panel: Control
var touch_root: Control

var _bars: Dictionary = {}
var _day_lbl: Label
var _phase_lbl: Label
var _clue_lbl: Label
var _toast_lbl: Label
var _toast_t := 0.0
var _inv_grid: GridContainer
var _craft_list: VBoxContainer
var _clue_title: Label
var _clue_body: Label
var _hint: Label

func _ready() -> void:
	layer = 10
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_bars()
	_build_phone_hints()
	_build_inventory()
	_build_craft()
	_build_clue()
	_build_touch()

	GState.toast.connect(_on_toast)
	GState.stat_changed.connect(_refresh_stats)
	InputManager.pad_changed.connect(func(_c: bool, _n: String): _refresh_touch_visibility())
	_refresh_stats()
	_refresh_touch_visibility()
	_set_panel(inv_panel, false)
	_set_panel(craft_panel, false)
	_set_panel(clue_panel, false)

# ---------------- 生存条 ----------------
func _bar(label: String, col: Color) -> Dictionary:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 1)
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.07, 0.09, 0.72)
	bg.custom_minimum_size = Vector2(210, 13)
	var fill := ColorRect.new()
	fill.color = col
	fill.custom_minimum_size = Vector2(210, 13)
	fill.position = Vector2(0, 0)
	# 用 Control 裁剪 + 百分比宽度
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(210, 13)
	holder.clip_contents = true
	holder.add_child(bg)
	holder.add_child(fill)
	var nm := Label.new()
	nm.text = label
	nm.add_theme_font_size_override("font_size", 13)
	nm.add_theme_color_override("font_color", Color(0.78, 0.84, 0.88))
	wrap.add_child(nm)
	wrap.add_child(holder)
	root.add_child(wrap)
	return {"wrap": wrap, "fill": fill, "holder": holder, "w": 210.0}

func _build_bars() -> void:
	var col := VBoxContainer.new()
	col.position = Vector2(16, 14)
	col.add_theme_constant_override("separation", 3)
	root.add_child(col)
	_bars["hp"] = _bar("生命", Color(0.86, 0.26, 0.28))
	_bars["hunger"] = _bar("饥饿", Color(0.86, 0.62, 0.24))
	_bars["thirst"] = _bar("口渴", Color(0.32, 0.62, 0.86))
	_bars["stamina"] = _bar("体力", Color(0.44, 0.78, 0.40))
	for k in _bars:
		var w: Control = _bars[k]["wrap"]
		w.reparent(col)
		w.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for ch in w.get_children():
			ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for ch2 in ch.get_children():
				ch2.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_day_lbl = Label.new()
	_day_lbl.position = Vector2(16, 128)
	_day_lbl.add_theme_font_size_override("font_size", 15)
	_day_lbl.add_theme_color_override("font_color", Color(0.74, 0.80, 0.84))
	root.add_child(_day_lbl)

	_phase_lbl = Label.new()
	_phase_lbl.position = Vector2(16, 150)
	_phase_lbl.add_theme_font_size_override("font_size", 15)
	_phase_lbl.add_theme_color_override("font_color", Color(0.90, 0.84, 0.62))
	root.add_child(_phase_lbl)

	_clue_lbl = Label.new()
	_clue_lbl.position = Vector2(16, 172)
	_clue_lbl.add_theme_font_size_override("font_size", 15)
	_clue_lbl.add_theme_color_override("font_color", Color(0.66, 0.78, 0.84))
	root.add_child(_clue_lbl)

	_toast_lbl = Label.new()
	_toast_lbl.add_theme_font_size_override("font_size", 19)
	_toast_lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.66))
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_lbl.position = Vector2(-260, 88)
	_toast_lbl.custom_minimum_size = Vector2(520, 0)
	_toast_lbl.modulate.a = 0.0
	root.add_child(_toast_lbl)

	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 14)
	_hint.add_theme_color_override("font_color", Color(0.60, 0.66, 0.70))
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.position = Vector2(-330, -30)
	_hint.text = "I 背包   C 制作   E 交互"
	root.add_child(_hint)

func _build_phone_hints() -> void:
	pass

func _refresh_stats() -> void:
	if _bars.is_empty():
		return
	_set_bar("hp", GState.hp, GState.hp_max)
	_set_bar("hunger", GState.hunger, GState.hunger_max)
	_set_bar("thirst", GState.thirst, GState.thirst_max)
	_set_bar("stamina", GState.stamina, GState.stamina_max)
	if _day_lbl:
		var hh := int(fmod(GState.day_time * 24.0 + 6.0, 24.0))
		var mm := int(fmod(GState.day_time * 24.0 * 60.0, 60.0))
		var tod := "夜" if GState.is_night() else "昼"
		_day_lbl.text = "第 %d 天  %02d:%02d  %s%s" % [GState.day, hh, mm, tod, "  ⛈风暴" if GState.storm else ""]
	if _phase_lbl and GState.phase:
		_phase_lbl.text = "阶段：%s" % GState.phase.current_name()
	if _clue_lbl and GState.phase:
		_clue_lbl.text = "线索 %d/%d" % [GState.phase.clue_count(), maxi(1, GState.phase.clues_for_ending() + 2)]

func _set_bar(k: String, v: float, mx: float) -> void:
	var b: Dictionary = _bars[k]
	var w: float = b["w"]
	var fill: ColorRect = b["fill"]
	var p := clampf(v / maxf(1.0, mx), 0.0, 1.0)
	fill.custom_minimum_size = Vector2(w * p, 13)
	fill.size = Vector2(w * p, 13)

func _on_toast(t: String) -> void:
	if _toast_lbl == null:
		return
	_toast_lbl.text = t
	_toast_lbl.modulate.a = 1.0
	_toast_t = 3.4

func _process(dt: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= dt
		if _toast_t <= 0.0 and _toast_lbl:
			_toast_lbl.modulate.a = 0.0
		elif _toast_t < 0.9 and _toast_lbl:
			_toast_lbl.modulate.a = _toast_t / 0.9
	if main == null or main.state != 2:
		return
	if InputManager.pressed("inventory"):
		_toggle(inv_panel)
	if InputManager.pressed("craft"):
		_toggle(craft_panel)
	if InputManager.pressed("menu"):
		main.save_now()
		main.back_to_menu()
	if inv_panel.visible and InputManager.pressed("attack"):
		pass
	_refresh_stats()

func _toggle(p: Control) -> void:
	var want := not p.visible
	_set_panel(p, want)
	if want and p == inv_panel:
		_refresh_inventory()
	if want and p == craft_panel:
		_refresh_craft()

func _set_panel(p: Control, on: bool) -> void:
	if p:
		p.visible = on

# ---------------- 背包 ----------------
func _panel_box(title: String, w: float, h: float) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(w, h)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.09, 0.12, 0.95)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	box.add_child(bg)
	var bd := ReferenceRect.new()
	bd.set_anchors_preset(Control.PRESET_FULL_RECT)
	bd.border_color = Color(0.42, 0.58, 0.66, 0.9)
	bd.border_width = 2.0
	bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bd)
	var t := Label.new()
	t.text = title
	t.position = Vector2(14, 8)
	t.add_theme_font_size_override("font_size", 20)
	box.add_child(t)
	return box

func _build_inventory() -> void:
	inv_panel = Control.new()
	inv_panel.set_anchors_preset(Control.PRESET_CENTER)
	inv_panel.position = Vector2(-300, -220)
	root.add_child(inv_panel)
	var box := _panel_box("背包（点格子丢弃）", 600, 440)
	inv_panel.add_child(box)
	_inv_grid = GridContainer.new()
	_inv_grid.columns = 6
	_inv_grid.position = Vector2(14, 44)
	_inv_grid.add_theme_constant_override("h_separation", 4)
	_inv_grid.add_theme_constant_override("v_separation", 4)
	box.add_child(_inv_grid)
	var close := Button.new()
	close.text = "关闭"
	close.position = Vector2(500, 396)
	close.custom_minimum_size = Vector2(84, 34)
	close.pressed.connect(func(): _set_panel(inv_panel, false))
	box.add_child(close)

func _refresh_inventory() -> void:
	if _inv_grid == null:
		return
	for c in _inv_grid.get_children():
		c.queue_free()
	var names: Dictionary = main.item_names() if main != null else {}
	for i in GState.inventory.slot_count:
		var s: Dictionary = GState.inventory.slots[i]
		var b := Button.new()
		b.custom_minimum_size = Vector2(90, 56)
		var id := str(s.get("id", ""))
		if id == "":
			b.text = ""
			b.disabled = true
		else:
			b.text = "%s\n×%d" % [str(names.get(id, id)), int(s.get("n", 0))]
			b.add_theme_font_size_override("font_size", 14)
			var idx := i
			b.pressed.connect(func(): _slot_pressed(idx))
		_inv_grid.add_child(b)

func _slot_pressed(i: int) -> void:
	var s: Dictionary = GState.inventory.slots[i]
	var id := str(s.get("id", ""))
	if id == "":
		return
	# 食物直接吃，其他丢弃
	if id in ["berry", "fish", "cooked_fish", "coconut", "water_bottle"]:
		if GState.eat(id):
			GState.toast.emit("吃掉了 %s" % id)
	else:
		GState.inventory.remove(id, 1)
		GState.toast.emit("丢掉了 1 个 %s" % id)
	_refresh_inventory()

# ---------------- 制作 ----------------
func _build_craft() -> void:
	craft_panel = Control.new()
	craft_panel.set_anchors_preset(Control.PRESET_CENTER)
	craft_panel.position = Vector2(40, -230)
	root.add_child(craft_panel)
	var box := _panel_box("制作", 620, 460)
	craft_panel.add_child(box)
	var sc := ScrollContainer.new()
	sc.position = Vector2(14, 44)
	sc.custom_minimum_size = Vector2(592, 384)
	box.add_child(sc)
	_craft_list = VBoxContainer.new()
	_craft_list.add_theme_constant_override("separation", 6)
	sc.add_child(_craft_list)
	var close := Button.new()
	close.text = "关闭"
	close.position = Vector2(520, 412)
	close.custom_minimum_size = Vector2(84, 34)
	close.pressed.connect(func(): _set_panel(craft_panel, false))
	box.add_child(close)

func _refresh_craft() -> void:
	if _craft_list == null:
		return
	for c in _craft_list.get_children():
		c.queue_free()
	var names: Dictionary = main.item_names() if main != null else {}
	for r in main.recipe_list():
		var rid := str(r.get("id", ""))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var txt := str(r.get("name", rid))
		var cost: Dictionary = r.get("cost", {})
		var parts: Array = []
		var can := true
		for k in cost:
			var need := int(cost[k])
			var have := GState.inventory.count_of(str(k))
			if have < need:
				can = false
			parts.append("%s %d/%d" % [str(names.get(str(k), str(k))), have, need])
		var lb := Label.new()
		lb.text = "%s  —  %s" % [txt, "  ".join(parts)]
		lb.add_theme_font_size_override("font_size", 15)
		lb.add_theme_color_override("font_color",
			Color(0.72, 0.88, 0.72) if can else Color(0.66, 0.62, 0.58))
		lb.custom_minimum_size = Vector2(470, 0)
		row.add_child(lb)
		var bb := Button.new()
		bb.text = "制作"
		bb.disabled = not can
		bb.custom_minimum_size = Vector2(88, 32)
		var rid2 := rid
		bb.pressed.connect(func():
			if main.craft(rid2):
				_refresh_craft()
				_refresh_inventory()
		)
		row.add_child(bb)
		_craft_list.add_child(row)

# ---------------- 线索弹窗 ----------------
func _build_clue() -> void:
	clue_panel = Control.new()
	clue_panel.set_anchors_preset(Control.PRESET_CENTER)
	clue_panel.position = Vector2(-340, -180)
	root.add_child(clue_panel)
	var box := _panel_box("线索", 680, 360)
	clue_panel.add_child(box)
	_clue_title = Label.new()
	_clue_title.position = Vector2(14, 8)
	_clue_title.add_theme_font_size_override("font_size", 20)
	_clue_title.add_theme_color_override("font_color", Color(0.94, 0.88, 0.66))
	box.add_child(_clue_title)
	_clue_body = Label.new()
	_clue_body.position = Vector2(20, 48)
	_clue_body.custom_minimum_size = Vector2(640, 260)
	_clue_body.size = Vector2(640, 260)
	_clue_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_clue_body.add_theme_font_size_override("font_size", 18)
	_clue_body.add_theme_color_override("font_color", Color(0.88, 0.90, 0.92))
	box.add_child(_clue_body)
	var close := Button.new()
	close.text = "合上"
	close.position = Vector2(560, 316)
	close.custom_minimum_size = Vector2(100, 34)
	close.pressed.connect(func():
		_set_panel(clue_panel, false)
		main._clue_open = false
	)
	box.add_child(close)

func show_clue(title: String, lines: Array) -> void:
	_clue_title.text = title
	_clue_body.text = "\n".join(lines)
	_set_panel(clue_panel, true)

# ---------------- 触屏 ----------------
func _build_touch() -> void:
	touch_root = Control.new()
	touch_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	touch_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(touch_root)

	# 左下：左右 + 上（跳跃由按钮负责）
	_add_touch_btn("◀", Vector2(28, -132), Vector2(88, 88), "left")
	_add_touch_btn("▶", Vector2(126, -132), Vector2(88, 88), "right")
	# 右下：跳 / 挥 / 交互
	_add_touch_btn("跳", Vector2(-118, -150), Vector2(92, 92), "jump")
	_add_touch_btn("挥", Vector2(-212, -118), Vector2(84, 84), "attack")
	_add_touch_btn("用", Vector2(-206, -210), Vector2(72, 72), "interact")
	# 顶部右：背包 / 制作
	_add_touch_btn("包", Vector2(-104, 28), Vector2(76, 60), "inventory", true)
	_add_touch_btn("造", Vector2(-190, 28), Vector2(76, 60), "craft", true)
	_add_touch_btn("≡", Vector2(-278, 28), Vector2(70, 60), "menu", true)

func _add_touch_btn(txt: String, pos: Vector2, sz: Vector2, action: String, top: bool = false) -> void:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = sz
	b.size = sz
	if top:
		b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	else:
		b.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		if pos.x < 0.0 or pos.x < 0.0:
			pass
	b.position = pos
	b.modulate = Color(1, 1, 1, 0.55)
	b.add_theme_font_size_override("font_size", 22)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.13, 0.17, 0.55)
	sb.border_color = Color(0.60, 0.74, 0.82, 0.55)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.button_down.connect(func(): InputManager.set_virtual(action, true))
	b.button_up.connect(func(): InputManager.set_virtual(action, false))
	touch_root.add_child(b)

func _refresh_touch_visibility() -> void:
	if touch_root == null:
		return
	var on := InputManager.touch_enabled or not InputManager.pad_connected
	touch_root.visible = on
