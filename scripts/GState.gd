extends Node
## GState —— 全局会话状态（自动加载单例）
## 持有：模式、种子、时间、生存数值、背包、叙事状态

const SLOT_COUNT := 30
const APP_VERSION := "2.3.1"
const DAY_SECONDS := 600.0     # 一个游戏日 = 10 分钟

var app_version: String = APP_VERSION

var mode: String = "sp"
var mp_host_ip: String = "127.0.0.1"
var mp_port: int = 27015
var is_net_host: bool = false

var world_seed: int = 0
var day: int = 1
var day_time: float = 0.30      # 0..1，0.30 = 清晨
var storm: bool = false

# 生存数值（重平衡：慢掉落，前期不至于猝死）
var hp: float = 100.0
var hp_max: float = 100.0
var hunger: float = 88.0
var hunger_max: float = 100.0
var thirst: float = 84.0
var thirst_max: float = 100.0
var stamina: float = 100.0
var stamina_max: float = 100.0

var inventory: Inventory
var phase: PhaseManager
var clues: int = 0
var flags: Dictionary = {}

var seen_ending: bool = false
var loop_count: int = 1

# 运行时辅助
var crafted: Dictionary = {}     # recipe_id -> true
var zoom_level: int = 3          # 整数倍像素缩放（2/3/4）
var touch_ui: bool = true

signal stat_changed()
signal toast(text: String)

func _ready() -> void:
	inventory = Inventory.new()
	inventory.slot_count = SLOT_COUNT
	phase = PhaseManager.new()
	phase.load_defs("res://data/story_flags.json")

func new_session(m: String) -> void:
	mode = m
	world_seed = randi()
	day = 1
	day_time = 0.30
	storm = false
	hp = hp_max
	hunger = 82.0
	thirst = 78.0
	stamina = stamina_max
	inventory.clear()
	clues = 0
	flags.clear()
	crafted.clear()
	if phase:
		phase.phase_ix = 0
		phase.flags.clear()
		phase.clues_found.clear()
		phase.set_flag("awake")

func is_night() -> bool:
	return day_time < 0.20 or day_time > 0.82

func near_fire() -> bool:
	return bool(flags.get("__near_fire", false))

## 每帧推进（由 World 在主循环里调用）
func tick(dt: float) -> void:
	var was_night := is_night()
	day_time += dt / DAY_SECONDS
	if day_time >= 1.0:
		day_time -= 1.0
		day += 1
		# 每 3 天一次风暴
		storm = (day % 3 == 0)
		toast.emit("第 %d 天" % day)

	# 饥饿 / 口渴
	hunger = maxf(0.0, hunger - dt * (0.042 if not storm else 0.050))
	thirst = maxf(0.0, thirst - dt * (0.060 if not storm else 0.070))

	# 体力：夜里在火堆旁恢复
	var sheltered := bool(flags.get("has_shelter", false))
	if sheltered and is_night():
		stamina = minf(stamina_max, stamina + dt * 2.2)
	else:
		stamina = minf(stamina_max, stamina + dt * 0.6)

	# 生命：只有严重匮乏才掉，且很慢
	if hunger <= 0.0:
		hp -= dt * 0.55
	if thirst <= 0.0:
		hp -= dt * 0.85
	if is_night() and near_fire():
		hp = minf(hp_max, hp + dt * 0.35)
	elif is_night() and not sheltered:
		hp -= dt * 0.10
	hp = clampf(hp, 0.0, hp_max)

	stat_changed.emit()
	if was_night != is_night():
		toast.emit("入夜了" if is_night() else "天亮了")

func eat(id: String) -> bool:
	if not inventory.remove(id, 1):
		return false
	match id:
		"berry":
			hunger = minf(hunger_max, hunger + 14.0)
			thirst = minf(thirst_max, thirst + 4.0)
		"fish", "cooked_fish":
			hunger = minf(hunger_max, hunger + (22.0 if id == "cooked_fish" else 14.0))
		"coconut":
			thirst = minf(thirst_max, thirst + 18.0)
			hunger = minf(hunger_max, hunger + 6.0)
		"water_bottle":
			thirst = minf(thirst_max, thirst + 32.0)
		_:
			return false
	stat_changed.emit()
	return true

func to_dict() -> Dictionary:
	return {
		"world_seed": world_seed, "day": day, "day_time": day_time, "storm": storm,
		"hp": hp, "hunger": hunger, "thirst": thirst, "stamina": stamina,
		"inventory": inventory.to_array(), "clues": clues, "flags": flags,
		"crafted": crafted,
		"seen_ending": seen_ending, "loop_count": loop_count,
		"phase": phase.to_dict(),
	}

func from_dict(d: Dictionary) -> void:
	world_seed = int(d.get("world_seed", 0))
	day = int(d.get("day", 1))
	day_time = float(d.get("day_time", 0.30))
	storm = bool(d.get("storm", false))
	hp = float(d.get("hp", 100.0))
	hunger = float(d.get("hunger", 82.0))
	thirst = float(d.get("thirst", 78.0))
	stamina = float(d.get("stamina", 100.0))
	inventory.from_array(d.get("inventory", []))
	clues = int(d.get("clues", 0))
	flags = d.get("flags", {})
	crafted = d.get("crafted", {})
	seen_ending = bool(d.get("seen_ending", false))
	loop_count = int(d.get("loop_count", 1))
	phase.from_dict(d.get("phase", {}))
