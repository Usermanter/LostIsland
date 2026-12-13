extends CanvasLayer
## Ending —— 结局与彩蛋（叙事闭环）
## play()      : 起飞 → 穿雾 → 客机冲出云层 → 相撞 → 黑场 → 海浪推来直升机碎片 → 回到沙滩
## play_death(): 生命归零 → 黑场 → 回到菜单（不给逃脱结局）

var main: Node2D

var root: Control
var sky: ColorRect
var heli: ColorRect
var plane: ColorRect
var flash: ColorRect
var txt: Label
var sub: Label
var btn: Button
var _t := 0.0
var _stage := 0
var _mode := "egg"

const S0_WAIT := 0.0
const S1_TAKEOFF := 1.2
const S2_FOG := 3.6
const S3_PLANE := 6.4
const S4_HIT := 8.6
const S5_BLACK := 9.4
const S6_DEBRIS := 12.0
const S7_END := 16.5

func _ready() -> void:
	layer = 30
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	sky = ColorRect.new()
	sky.color = Color(0.10, 0.14, 0.20, 1.0)
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(sky)

	heli = ColorRect.new()
	heli.color = Color(0.72, 0.70, 0.62, 1.0)
	heli.size = Vector2(54, 26)
	heli.position = Vector2(300, 470)
	root.add_child(heli)

	plane = ColorRect.new()
	plane.color = Color(0.88, 0.90, 0.92, 1.0)
	plane.size = Vector2(180, 32)
	plane.position = Vector2(1400, -80)
	plane.visible = false
	root.add_child(plane)

	flash = ColorRect.new()
	flash.color = Color(1, 1, 1, 0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(flash)

	txt = Label.new()
	txt.add_theme_font_size_override("font_size", 30)
	txt.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96))
	txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	txt.set_anchors_preset(Control.PRESET_CENTER)
	txt.position = Vector2(-420, -40)
	txt.custom_minimum_size = Vector2(840, 0)
	root.add_child(txt)

	sub = Label.new()
	sub.add_theme_font_size_override("font_size", 19)
	sub.add_theme_color_override("font_color", Color(0.66, 0.72, 0.78))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.set_anchors_preset(Control.PRESET_CENTER)
	sub.position = Vector2(-420, 20)
	sub.custom_minimum_size = Vector2(840, 0)
	root.add_child(sub)

	btn = Button.new()
	btn.text = "回到沙滩"
	btn.custom_minimum_size = Vector2(260, 56)
	btn.set_anchors_preset(Control.PRESET_CENTER)
	btn.position = Vector2(-130, 110)
	btn.add_theme_font_size_override("font_size", 22)
	btn.visible = false
	btn.pressed.connect(_on_btn)
	root.add_child(btn)

func play() -> void:
	_mode = "egg"
	_t = 0.0
	_stage = 0
	txt.text = ""
	sub.text = ""

func play_death() -> void:
	_mode = "death"
	_t = 0.0
	_stage = 0
	sky.color = Color(0, 0, 0, 0)
	heli.visible = false
	plane.visible = false
	txt.text = "你死在了岛上。"
	sub.text = "北岸的雾还在。它一直在。"
	btn.text = "回到主菜单"
	btn.visible = true

func _on_btn() -> void:
	if _mode == "death":
		main.back_to_menu()
	else:
		main.after_easter_egg()

func _process(dt: float) -> void:
	_t += dt
	if _mode == "death":
		sky.color.a = minf(0.92, _t * 0.7)
		return

	# 天空渐变：起飞时黄昏 → 穿雾时灰白 → 撞击时白闪 → 黑
	if _t < S2_FOG:
		sky.color = Color(0.12, 0.16, 0.24).lerp(Color(0.62, 0.66, 0.70), clampf((_t - S1_TAKEOFF) / 2.4, 0.0, 1.0))
	elif _t < S4_HIT:
		sky.color = sky.color.lerp(Color(0.80, 0.83, 0.86), 0.02)
	elif _t < S5_BLACK:
		sky.color = Color(1, 1, 1)
	else:
		sky.color = sky.color.lerp(Color(0, 0, 0), 0.08)

	# 直升机
	if _t >= S1_TAKEOFF and _t < S4_HIT:
		var p := clampf((_t - S1_TAKEOFF) / (S4_HIT - S1_TAKEOFF), 0.0, 1.0)
		heli.position = Vector2(lerpf(280.0, 620.0, p), lerpf(470.0, 220.0, p * p))
		heli.position.y += sin(_t * 9.0) * 3.0
		sub.text = "旋翼在雾里抖得厉害。"
	if _t >= S2_FOG and _t < S3_PLANE:
		sub.text = "雾很厚。仪表全失灵了。"
	if _t >= S3_PLANE:
		if not plane.visible:
			plane.visible = true
			sub.text = "云里冲出一架客机。"
		var q := clampf((_t - S3_PLANE) / (S4_HIT - S3_PLANE), 0.0, 1.0)
		plane.position = Vector2(lerpf(1400.0, 560.0, q), lerpf(-80.0, 210.0, q))
	if _t >= S4_HIT:
		var f := 1.0 - clampf((_t - S4_HIT) / 0.5, 0.0, 1.0)
		flash.color = Color(1, 1, 1, clampf(f * 0.95, 0.0, 1.0))
		if _stage < 1:
			_stage = 1
			txt.text = ""
			sub.text = ""
	if _t >= S5_BLACK:
		if _stage < 2:
			_stage = 2
			heli.visible = false
			plane.visible = false
			sky.color = Color(0, 0, 0)
			flash.color = Color(1, 1, 1, 0)
	if _t >= S6_DEBRIS:
		if _stage < 3:
			_stage = 3
			text_only("海浪把一块直升机碎片推上了沙滩。")
			sky.color = Color(0.10, 0.13, 0.18)
			heli.visible = true
			heli.color = Color(0.55, 0.54, 0.50)
			heli.size = Vector2(30, 14)
			heli.position = Vector2(-60, 560)
		if _stage == 3:
			heli.position.x = lerpf(-60.0, 300.0, clampf((_t - S6_DEBRIS) / 3.5, 0.0, 1.0))
	if _t >= S7_END:
		if _stage < 4:
			_stage = 4
			text_only("你又一次在沙滩上醒来。")
			sub.text = "远处有人低声说：别往北岸飞。"
			btn.visible = true

func text_only(t: String) -> void:
	txt.text = t
