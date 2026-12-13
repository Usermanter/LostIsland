extends CanvasLayer
## MenuScreens —— 主界面（标题 + 单人/多人/设置/更新）+ 设置页（手柄重映射/触屏开关）

var main: Node2D

var root: Control
var main_page: Control
var settings_page: Control
var update_page: Control
var _toast: Label
var _ver: Label

func _ready() -> void:
	layer = 20
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root)
	_build_main()
	_build_settings()
	_build_update()
	_show_page(main_page)

# ---------------- 公共 ----------------
func _panel(color: Color, alpha: float) -> ColorRect:
	var c := ColorRect.new()
	c.color = Color(color.r, color.g, color.b, alpha)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	return c

func _btn(text: String, cb: Callable, w: float = 320.0, h: float = 54.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_font_size_override("font_size", 24)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.15, 0.19, 0.92)
	sb.border_color = Color(0.45, 0.62, 0.70, 0.8)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	b.add_theme_stylebox_override("normal", sb)
	var sh := sb.duplicate()
	sh.bg_color = Color(0.20, 0.28, 0.34, 0.96)
	sh.border_color = Color(0.72, 0.88, 0.96, 1.0)
	b.add_theme_stylebox_override("hover", sh)
	var sf := sb.duplicate()
	sf.bg_color = Color(0.08, 0.10, 0.13, 0.95)
	b.add_theme_stylebox_override("pressed", sf)
	b.add_theme_stylebox_override("focus", sh)
	b.pressed.connect(cb)
	return b

func _label(t: String, size: int = 22, col: Color = Color(0.86, 0.90, 0.92)) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _show_page(p: Control) -> void:
	for c in [main_page, settings_page, update_page]:
		if c:
			c.visible = (c == p)

# ---------------- 主界面 ----------------
func _build_main() -> void:
	main_page = Control.new()
	main_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(main_page)

	var bg := _panel(Color(0.04, 0.05, 0.07), 1.0)
	main_page.add_child(bg)

	# 夜空 + 星点 + 海平线（程序化背景）
	var art := ColorRect.new()
	art.color = Color(0, 0, 0, 0)
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_page.add_child(art)
	_art = art

	var sea := ColorRect.new()
	sea.color = Color(0.06, 0.11, 0.16, 1.0)
	sea.anchor_top = 0.72
	sea.anchor_bottom = 1.0
	sea.anchor_right = 1.0
	sea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_page.add_child(sea)

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	v.position = Vector2(0, 0)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_page.add_child(center)
	center.add_child(v)

	var title := _label("荒 岛", 68, Color(0.93, 0.95, 0.96))
	v.add_child(title)
	var sub := _label("别 往 北 岸 飞", 26, Color(0.62, 0.72, 0.78))
	v.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 26)
	v.add_child(gap)

	var b1 := _btn("单人游戏", func(): main.start_game("sp"))
	v.add_child(b1)
	var b2 := _btn("多人游戏（局域网）", func(): main._open_mp())
	v.add_child(b2)
	var b3 := _btn("继续游戏", func(): main.load_saved())
	v.add_child(b3)
	var b4 := _btn("设置", func(): _show_page(settings_page); _refresh_settings())
	v.add_child(b4)
	var b5 := _btn("检查更新", func(): _show_page(update_page); _do_update_check())
	v.add_child(b5)
	var b6 := _btn("退出", func(): main.quit_game())
	v.add_child(b6)

	_ver = _label("v%s" % GState.APP_VERSION, 16, Color(0.42, 0.48, 0.52))
	_ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_ver.position = Vector2(-130, -40)
	main_page.add_child(_ver)

	_toast = _label("", 20, Color(0.94, 0.86, 0.62))
	_toast.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_toast.position = Vector2(24, -44)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	main_page.add_child(_toast)

	GState.toast.connect(func(t: String): _flash(t))

var _art: ColorRect
var _t := 0.0
var _stars: Array = []

func _flash(t: String) -> void:
	if _toast:
		_toast.text = t
		_toast.modulate.a = 1.0

func _process(dt: float) -> void:
	_t += dt
	if _toast and _toast.modulate.a > 0.0:
		_toast.modulate.a = maxf(0.0, _toast.modulate.a - dt * 0.35)
	if _art and main_page and main_page.visible:
		_art.queue_redraw()

func _draw_art() -> void:
	pass

# ---------------- 设置 ----------------
func _build_settings() -> void:
	settings_page = Control.new()
	settings_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(settings_page)
	settings_page.add_child(_panel(Color(0.04, 0.05, 0.07), 0.98))

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	settings_page.add_child(cc)
	cc.add_child(box)

	box.add_child(_label("设 置", 40))
	box.add_child(_label("手柄键位（选中动作后按下手柄按钮）", 18, Color(0.66, 0.74, 0.78)))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	_remap_labels.clear()
	for a in ["left", "right", "up", "down", "jump", "attack", "interact", "inventory", "craft", "menu"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var lb := _label(_action_cn(a), 19)
		lb.custom_minimum_size = Vector2(120, 0)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_child(lb)
		var bb := _btn(InputManager.describe(a), func(): _start_remap(a), 190, 40)
		bb.add_theme_font_size_override("font_size", 18)
		row.add_child(bb)
		_remap_labels[a] = bb
		grid.add_child(row)

	var tg := _btn("触屏虚拟按键：开", func(): _toggle_touch(), 300, 44)
	_touch_btn = tg
	box.add_child(tg)

	var vg := _btn("像素放大：×%d" % GState.zoom_level, func(): _cycle_zoom(), 300, 44)
	_zoom_btn = vg
	box.add_child(vg)

	var ps := _label("" , 17, Color(0.62, 0.72, 0.78))
	_pad_label = ps
	box.add_child(ps)

	box.add_child(_btn("返回", func(): _show_page(main_page), 300, 48))

	InputManager.pad_changed.connect(func(c: bool, n: String):
		if _pad_label:
			_pad_label.text = ("已连接：%s" % n) if c else "未检测到手柄（可用触屏）"
	)
	InputManager.remap_done.connect(func(a: String, human: String):
		if a != "" and _remap_labels.has(a):
			_remap_labels[a].text = human
	)

var _remap_labels: Dictionary = {}
var _touch_btn: Button
var _zoom_btn: Button
var _pad_label: Label

func _action_cn(a: String) -> String:
	var m := {"left": "左", "right": "右", "up": "上", "down": "下", "jump": "跳跃",
		"attack": "挥砍/挖", "interact": "交互/拾取", "inventory": "背包", "craft": "制作", "menu": "菜单"}
	return m.get(a, a)

func _refresh_settings() -> void:
	for a in _remap_labels:
		_remap_labels[a].text = InputManager.describe(a)
	if _touch_btn:
		_touch_btn.text = "触屏虚拟按键：%s" % ("开" if InputManager.touch_enabled else "关")
	if _zoom_btn:
		_zoom_btn.text = "像素放大：×%d" % GState.zoom_level
	if _pad_label:
		_pad_label.text = ("已连接：%s" % InputManager.pad_name) if InputManager.pad_connected else "未检测到手柄（可用触屏）"

func _start_remap(a: String) -> void:
	InputManager.begin_remap(a)
	if _remap_labels.has(a):
		_remap_labels[a].text = "按下手柄…"

func _toggle_touch() -> void:
	InputManager.touch_enabled = not InputManager.touch_enabled
	InputManager.save_cfg()
	_refresh_settings()

func _cycle_zoom() -> void:
	GState.zoom_level = 2 if GState.zoom_level >= 4 else GState.zoom_level + 1
	_refresh_settings()

# ---------------- 更新 ----------------
func _build_update() -> void:
	update_page = Control.new()
	update_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(update_page)
	update_page.add_child(_panel(Color(0.04, 0.05, 0.07), 0.98))

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	update_page.add_child(cc)
	cc.add_child(box)
	box.custom_minimum_size = Vector2(680, 0)

	box.add_child(_label("更 新", 40))
	_up_info = _label("正在检查…", 19)
	_up_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_up_info.custom_minimum_size = Vector2(660, 0)
	box.add_child(_up_info)
	_up_notes = _label("", 16, Color(0.62, 0.70, 0.74))
	_up_notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_up_notes.custom_minimum_size = Vector2(660, 120)
	_up_notes.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(_up_notes)

	_up_bar = ProgressBar.new()
	_up_bar.custom_minimum_size = Vector2(660, 18)
	_up_bar.max_value = 1.0
	_up_bar.value = 0.0
	_up_bar.visible = false
	box.add_child(_up_bar)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	row.add_child(_btn("检查更新", func(): _do_update_check(), 200, 48))
	_dl_btn = _btn("下载并安装", func(): _do_download(), 200, 48)
	_dl_btn.disabled = true
	row.add_child(_dl_btn)
	row.add_child(_btn("打开发布页", func(): Updater.open_release_page(), 180, 48))
	row.add_child(_btn("返回", func(): _show_page(main_page), 140, 48))

	Updater.check_done.connect(_on_up_check)
	Updater.download_progress.connect(func(p: float):
		if _up_bar:
			_up_bar.visible = true
			_up_bar.value = p
	)
	Updater.download_done.connect(_on_up_dl)

var _up_info: Label
var _up_notes: Label
var _up_bar: ProgressBar
var _dl_btn: Button

func _do_update_check() -> void:
	if _up_info:
		_up_info.text = "正在检查 GitHub Releases…"
	if _up_notes:
		_up_notes.text = ""
	if _dl_btn:
		_dl_btn.disabled = true
	Updater.check()

func _on_up_check(ok: bool, latest: String, newer: bool, msg: String) -> void:
	if _up_info == null:
		return
	if not ok:
		_up_info.text = "检查失败：%s" % msg
		return
	if newer:
		_up_info.text = "发现新版本 %s（当前 %s）" % [latest, GState.APP_VERSION]
		if _dl_btn:
			_dl_btn.disabled = false
	else:
		_up_info.text = "已是最新版本（%s）" % GState.APP_VERSION
		if _dl_btn:
			_dl_btn.disabled = true
	if _up_notes and Updater.notes != "":
		_up_notes.text = Updater.notes.substr(0, 800)

func _do_download() -> void:
	if _up_info:
		_up_info.text = "正在下载 APK…"
	Updater.download_apk()

func _on_up_dl(ok: bool, path: String) -> void:
	if _up_info:
		_up_info.text = "下载完成，正在打开安装器…" if ok else "下载失败"
	if _up_bar:
		_up_bar.visible = false
	if ok:
		Updater.install(path)
