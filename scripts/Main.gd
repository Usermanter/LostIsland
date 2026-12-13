extends Node2D
## Main —— 全局状态机：菜单 / 联机 / 游戏 / 结局 / 彩蛋
## 叙事推进全部交给 PhaseManager（条件驱动），此处只负责事件上报

const MENU := 0
const MP := 1
const PLAY := 2
const ENDING := 3

var state: int = MENU

var world: Node2D
var player: Node2D
var camera: Camera2D
var hud: CanvasLayer
var menu: CanvasLayer
var mp_ui: CanvasLayer
var fog: ColorRect
var night: ColorRect
var ending_ui: CanvasLayer

var _clue_open := false
var _warn_cool := 0.0
var _rain: Node2D
var _ended := false

func _ready() -> void:
	randomize()
	_make_env()
	_show_menu()

# ================= 环境层 =================
func _make_env() -> void:
	night = ColorRect.new()
	night.color = Color(0.02, 0.04, 0.12, 0.0)
	night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	night.set_anchors_preset(Control.PRESET_FULL_RECT)
	var nl := CanvasLayer.new()
	nl.layer = 8
	nl.add_child(night)
	add_child(nl)

func _make_fog() -> void:
	if fog != null:
		return
	fog = ColorRect.new()
	fog.color = Color(0.82, 0.86, 0.90, 0.0)
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fog.set_anchors_preset(Control.PRESET_FULL_RECT)
	var fl := CanvasLayer.new()
	fl.layer = 9
	fl.add_child(fog)
	add_child(fl)

# ================= 菜单 =================
func _show_menu() -> void:
	_clear_game()
	state = MENU
	night.color.a = 0.0
	if fog:
		fog.color.a = 0.0
	menu = load("res://scripts/MenuScreens.gd").new()
	menu.set("main", self)
	add_child(menu)
	Updater.check()

func _open_mp() -> void:
	state = MP
	if mp_ui == null:
		mp_ui = load("res://scripts/MPList.gd").new()
		mp_ui.set("main", self)
		add_child(mp_ui)
	mp_ui.visible = true
	if menu:
		menu.visible = false
	Net.start_discovery()
	mp_ui.call("refresh_list")

func _close_mp() -> void:
	state = MENU
	if Net:
		Net.stop_discovery()
	if mp_ui:
		mp_ui.visible = false
	if menu:
		menu.visible = true

# ================= 开局 =================
func start_game(mode: String) -> void:
	_clear_game()
	GState.new_session(mode)
	_ended = false
	state = PLAY
	if menu:
		menu.visible = false
	if mp_ui:
		mp_ui.visible = false

	world = load("res://scripts/World.gd").new()
	add_child(world)
	world.generate(GState.world_seed)

	player = load("res://scripts/Player.gd").new()
	add_child(player)
	player.set("world", world)
	var sx: int = 16
	player.position = Vector2(float(sx * 16), world.surface_px(sx) - 2.0)

	camera = Camera2D.new()
	camera.zoom = Vector2(GState.zoom_level, GState.zoom_level)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	add_child(camera)
	camera.make_current()

	hud = load("res://scripts/HUD.gd").new()
	hud.set("main", self)
	add_child(hud)

	_make_fog()
	GState.inventory.add("wood", 2)
	GState.inventory.add("fiber", 2)
	GState.toast.emit("醒来时，海水还在耳边。")
	GState.phase.set_flag("awake")
	GState.phase.evaluate()

func _clear_game() -> void:
	if world:
		world.queue_free()
		world = null
	if player:
		player.queue_free()
		player = null
	if camera:
		camera.queue_free()
		camera = null
	if hud:
		hud.queue_free()
		hud = null
	GState.flags.erase("__near_fire")

# ================= 主循环 =================
func _process(dt: float) -> void:
	_warn_cool = maxf(0.0, _warn_cool - dt)
	if state != PLAY or player == null or world == null:
		return
	GState.tick(dt)
	# 相机跟随
	var target := player.position + Vector2(0, -18)
	var half := Vector2(1280.0 / GState.zoom_level, 720.0 / GState.zoom_level) * 0.5
	target.x = clampf(target.x, half.x, world.MAP_W * 16.0 - half.x)
	target.y = clampf(target.y, half.y, world.MAP_H * 16.0 - half.y)
	camera.position = target
	# 夜间压暗
	var dark := 0.0
	if GState.is_night():
		dark = 0.52 if not GState.storm else 0.62
	var fire_lit := GState.phase.has_flag("has_fire")
	if fire_lit and GState.is_night():
		var d := player.position.distance_to(_fire_pos())
		dark = clampf(dark - maxf(0.0, 1.0 - d / 260.0) * 0.42, 0.0, 1.0)
	night.color.a = lerpf(night.color.a, dark, 1.0 - exp(-3.0 * dt))
	# 北岸雾
	var fs: float = world.fog_strength(player.position)
	fog.color.a = lerpf(fog.color.a, fs, 1.0 - exp(-2.0 * dt))

	# 拾取
	var got: Dictionary = world.collect_near(player.position)
	if not got.is_empty():
		var txt: Array = []
		for k in got:
			GState.inventory.add(str(k), int(got[k]))
			txt.append("%s×%d" % [str(k), int(got[k])])
		GState.toast.emit("捡到 " + "、".join(txt))

	# 火堆相邻标记（供生存数值使用）
	GState.flags["__near_fire"] = fire_lit and player.position.distance_to(_fire_pos()) < 150.0

	# 交互
	if InputManager.pressed("interact") and not _clue_open:
		_interact()

	# 死亡
	if GState.hp <= 0.0:
		_on_death()

	# 阶段推进（条件驱动）
	GState.phase.evaluate()
	_check_fog_loop()

func _fire_pos() -> Vector2:
	for p in world.props:
		if str(p.get("kind")) == "campfire":
			var n: Node2D = p.get("node")
			if n:
				return n.position + Vector2(24, 40)
	return Vector2(-9999, -9999)

# ================= 交互 =================
func _interact() -> void:
	var near: Dictionary = world.prop_near(player.position, 56.0, ["diary", "photo", "tape", "campfire", "raft", "shelter"])
	if near.is_empty():
		# 水边喝水
		var tt: Vector2i = world.world_to_tile(player.position + Vector2(0, 8))
		if world.is_water(tt.x, tt.y) or world.is_water(tt.x + 1, tt.y):
			GState.thirst = minf(GState.thirst_max, GState.thirst + 12.0)
			GState.toast.emit("喝了几口海水，更渴了。")
			GState.thirst = maxf(0.0, GState.thirst - 18.0)
		return
	var kind := str(near.get("kind", ""))
	match kind:
		"diary", "photo", "tape":
			_read_clue(near)
		"campfire":
			_cook()
		"raft":
			_try_sail()
		"shelter":
			GState.toast.emit("庇护所很简陋，但能挡风。")
		_:
			pass

func _read_clue(pr: Dictionary) -> void:
	var order := ["diary_1", "diary_2", "photo", "tape", "log_north"]
	var pick := ""
	for id in order:
		if not GState.phase.has_clue(id):
			pick = id
			break
	if pick == "":
		pick = "log_north"
	GState.phase.add_clue(pick)
	GState.clues = GState.phase.clue_count()
	var d: Dictionary = GState.phase.clue_def(pick)
	if d.is_empty():
		return
	_clue_open = true
	hud.call("show_clue", str(d.get("title", "")), d.get("text", []))
	# 读线索会触发风控台词
	if not GState.phase.has_flag("heard_warning"):
		GState.phase.set_flag("heard_warning")

func _cook() -> void:
	if GState.inventory.count_of("fish") > 0:
		GState.inventory.remove("fish", 1)
		GState.inventory.add("cooked_fish", 1)
		GState.toast.emit("鱼烤好了。")
	elif GState.inventory.count_of("berry") > 0:
		GState.toast.emit("浆果不用烤。")
	else:
		GState.toast.emit("没东西可烤。")

func _try_sail() -> void:
	if GState.phase.has_flag("boat_built") or GState.phase.has_flag("raft_built"):
		GState.toast.emit("你推筏入海，向近岛划去。")
		GState.phase.set_flag("crossed_sea")
		GState.clues = maxi(GState.clues, 3)
	else:
		GState.toast.emit("得先造好木筏。")

# ================= 制作 =================
func craft(rid: String) -> bool:
	var tbl: Dictionary = _recipe_table()
	if not tbl.has(rid):
		return false
	var r: Dictionary = tbl[rid]
	var cost: Dictionary = r.get("cost", {})
	var flag := str(r.get("flag", ""))
	if flag != "" and GState.phase.has_flag(flag):
		GState.toast.emit("已经做过了。")
		return false
	# 需要前置件
	if rid == "heli":
		for need in ["heli_frame", "heli_engine", "heli_rotor"]:
			if not GState.phase.has_flag(need):
				GState.toast.emit("还缺部件。")
				return false
	if not GState.inventory.pay(cost):
		GState.toast.emit("材料不够。")
		return false
	GState.crafted[rid] = true
	if flag != "":
		GState.phase.set_flag(flag)
	GState.toast.emit("做好：%s" % str(r.get("name", rid)))
	GState.phase.evaluate()
	# 木筏/小船 → 解锁跨岛；建火堆记录位置
	if rid == "campfire":
		world._add_prop("campfire", int(player.position.x / 16.0) + 1, world.world_to_tile(player.position).y)
	if rid == "heli":
		GState.toast.emit("旋翼在雾里转了起来。")
	return true

func _recipe_table() -> Dictionary:
	var out: Dictionary = {}
	var f := FileAccess.open("res://data/recipes.json", FileAccess.READ)
	if f == null:
		return out
	var j = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(j) != TYPE_DICTIONARY:
		return out
	for r in j.get("recipes", []):
		out[str(r.get("id", ""))] = r
	return out

func recipe_list() -> Array:
	var f := FileAccess.open("res://data/recipes.json", FileAccess.READ)
	if f == null:
		return []
	var j = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(j) != TYPE_DICTIONARY:
		return []
	return j.get("recipes", [])

func item_names() -> Dictionary:
	var f := FileAccess.open("res://data/recipes.json", FileAccess.READ)
	if f == null:
		return {}
	var j = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(j) != TYPE_DICTIONARY:
		return {}
	return j.get("items", {})

# ================= 叙事：北岸雾区 =================
func _check_fog_loop() -> void:
	if _ended or state != PLAY:
		return
	if not world.in_fog(player.position):
		return
	var need: int = GState.phase.clues_for_ending()
	var clues: int = GState.phase.clue_count()
	if GState.phase.ending_requires_met():
		_begin_ending()
		return
	if clues >= need:
		# 线索足够但没造好机 → 发现残骸，警告
		if not GState.phase.has_flag("found_wreck"):
			GState.phase.set_flag("found_wreck")
			GState.toast.emit("雾里躺着另一架飞机的残骸，编号被刮掉了。")
			_warn()
		return
	if _warn_cool <= 0.0:
		_warn()

func _warn() -> void:
	_warn_cool = 22.0
	GState.phase.said_warnings += 1
	GState.toast.emit(GState.phase.warning_text())

# ================= 结局 / 彩蛋闭环 =================
func _begin_ending() -> void:
	if _ended:
		return
	_ended = true
	state = ENDING
	if hud:
		hud.visible = false
	ending_ui = load("res://scripts/Ending.gd").new()
	ending_ui.set("main", self)
	add_child(ending_ui)
	ending_ui.call("play")

func _on_death() -> void:
	GState.hp = 0.0
	if _ended:
		return
	_ended = true
	state = ENDING
	if hud:
		hud.visible = false
	ending_ui = load("res://scripts/Ending.gd").new()
	ending_ui.set("main", self)
	add_child(ending_ui)
	ending_ui.call("play_death")

## 彩蛋播完：重置本轮进度，保留 seen_ending；回到沙滩重新开场
func after_easter_egg() -> void:
	GState.phase.reset_for_new_loop()
	GState.seen_ending = true
	GState.loop_count = GState.phase.loop_count
	SaveSystem.meta["seen_ending"] = true
	SaveSystem.meta["loop_count"] = GState.loop_count
	SaveSystem.save_meta()
	if ending_ui:
		ending_ui.queue_free()
		ending_ui = null
	_clear_game()
	start_game("sp")
	# 周目差异：第 2 周目起，开场就听见有人说过那句话
	if GState.loop_count >= 2:
		GState.toast.emit("这一次，你听见有人在远处低声说：别往北岸飞。")
	else:
		GState.toast.emit("你又一次在沙滩上醒来。")

func back_to_menu() -> void:
	if ending_ui:
		ending_ui.queue_free()
		ending_ui = null
	_ended = false
	state = MENU
	_show_menu()

func save_now() -> void:
	if state != PLAY:
		return
	if SaveSystem.save_game(GState):
		GState.toast.emit("已保存。")
	else:
		GState.toast.emit("保存失败。")

func load_saved() -> void:
	var d: Dictionary = SaveSystem.load_game()
	if d.is_empty():
		GState.toast.emit("没有存档。")
		return
	_clear_game()
	GState.new_session("sp")
	GState.from_dict(d)
	GState.seen_ending = bool(d.get("seen_ending", false))
	start_game("sp")
	# 回到存档位置附近（沙滩/营地）
	var sx: int = 16
	if GState.phase.has_flag("has_shelter"):
		sx = world.camp_tx
	player.position = Vector2(float(sx * 16), world.surface_px(sx) - 2.0)

func quit_game() -> void:
	save_now()
	get_tree().quit()
