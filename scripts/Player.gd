extends Node2D
## Player —— 横版平台角色：重力/跳跃/左右移动 + 12 帧动画 + 挖掘/挥砍
## 碰撞用 AABB 对瓦片格手动求解（16px 瓦片，够用且零物理节点开销）

const W := 12.0
const H := 22.0
const GRAVITY := 1180.0
const MAX_FALL := 720.0
const RUN := 118.0
const JUMP_V := -418.0
const COYOTE := 0.10

# 动画帧索引（player.png 内 0..11）
const A_IDLE0 := 0
const A_IDLE1 := 1
const A_WALK0 := 2
const A_WALK_N := 6
const A_JUMP := 8
const A_FALL := 9
const A_ATK0 := 10
const A_ATK1 := 11

var vel := Vector2.ZERO
var on_ground := false
var facing := 1
var coyote := 0.0
var anim_t := 0.0
var attack_t := 0.0
var swing_hit := false

var world: Node2D
var sprite: Sprite2D
var shadow: ColorRect

signal want_dig(tile: Vector2i, power: int)

func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.texture = load("res://assets/sprites/player.png")
	sprite.hframes = 12
	sprite.vframes = 1
	sprite.frame = 0
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.offset = Vector2(-W * 0.5, -H)
	add_child(sprite)

func get_rect() -> Rect2:
	return Rect2(position + Vector2(-W * 0.5, -H), Vector2(W, H))

func _physics_process(dt: float) -> void:
	var ax := InputManager.axis_x()
	var want_jump := InputManager.pressed("jump")
	var want_atk := InputManager.pressed("attack")

	if absf(ax) > 0.15:
		facing = 1 if ax > 0.0 else -1
		vel.x = ax * RUN * (1.0 if GState.stamina > 3.0 else 0.62)
		anim_t += dt * (7.0 + absf(ax) * 3.0)
	else:
		vel.x = move_toward(vel.x, 0.0, 900.0 * dt)
		anim_t += dt * 2.4

	# 跳跃 + 土狼时间
	if on_ground:
		coyote = COYOTE
	else:
		coyote = maxf(0.0, coyote - dt)
	if want_jump and coyote > 0.0:
		vel.y = JUMP_V
		on_ground = false
		coyote = 0.0
		if GState.stamina > 2.0:
			GState.stamina -= 1.6

	vel.y = minf(MAX_FALL, vel.y + GRAVITY * dt)

	if want_atk and attack_t <= 0.0:
		attack_t = 0.28
		swing_hit = false

	if attack_t > 0.0:
		attack_t -= dt
		if not swing_hit and attack_t < 0.18:
			swing_hit = true
			_do_swing()

	_move(vel * dt)
	GState.stamina = clampf(GState.stamina - (absf(vel.x) * dt * 0.004), 0.0, GState.stamina_max)
	_anim()

func _move(delta: Vector2) -> void:
	# X 轴
	position.x += delta.x
	var r := get_rect()
	for ty in range(int(floor(r.position.y / 16.0)), int(floor((r.position.y + r.size.y - 0.01) / 16.0)) + 1):
		if delta.x > 0.0:
			var tx := int(floor((r.position.x + r.size.x) / 16.0))
			if world.is_solid(tx, ty):
				position.x = float(tx * 16) - r.size.x * 0.5
				vel.x = 0.0
				break
		elif delta.x < 0.0:
			var tx2 := int(floor(r.position.x / 16.0))
			if world.is_solid(tx2, ty):
				position.x = float(tx2 * 16 + 16) + r.size.x * 0.5
				vel.x = 0.0
				break
	# Y 轴
	position.y += delta.y
	r = get_rect()
	on_ground = false
	for tx in range(int(floor(r.position.x / 16.0)), int(floor((r.position.x + r.size.x - 0.01) / 16.0)) + 1):
		if delta.y > 0.0:
			var ty := int(floor((r.position.y) / 16.0))
			if world.is_solid(tx, ty):
				position.y = float(ty * 16)
				vel.y = 0.0
				on_ground = true
				break
		elif delta.y < 0.0:
			var ty2 := int(floor((r.position.y - r.size.y) / 16.0))
			if world.is_solid(tx, ty2):
				position.y = float(ty2 * 16 + 16) + r.size.y
				vel.y = 0.0
				break

func _do_swing() -> void:
	var reach := Vector2(20, 0) * facing
	var target := position + Vector2(0, -H * 0.5) + reach
	# 优先砍树
	var pr: Dictionary = world.choppable_near(target)
	if not pr.is_empty():
		world.remove_prop(pr)
		var drops := {"wood": 3}
		if str(pr["kind"]) == "palm":
			drops = {"wood": 2, "fiber": 2}
		if GState.inventory.count_of("fiber") > 99 or true:
			for k in drops:
				GState.inventory.add(str(k), int(drops[k]))
		GState.toast.emit("获得 %s" % _drop_text(drops))
		return
	# 再挖方块
	var tt: Vector2i = world.world_to_tile(target)
	if world.is_solid(tt.x, tt.y):
		var power := 1
		if GState.crafted.has("stone_axe") or GState.crafted.has("knife"):
			power = 2
		var drops2: Dictionary = world.dig(tt.x, tt.y, power)
		if not drops2.is_empty():
			for k in drops2:
				GState.inventory.add(str(k), int(drops2[k]))
			GState.toast.emit("获得 %s" % _drop_text(drops2))

func _drop_text(d: Dictionary) -> String:
	var names := { "wood": "木材", "stone": "石块", "metal": "金属片", "fiber": "纤维", "dirt": "泥土" }
	var out: Array = []
	for k in d:
		out.append("%s×%d" % [names.get(str(k), str(k)), int(d[k])])
	return "、".join(out)

func _anim() -> void:
	var f := A_IDLE0
	if attack_t > 0.0:
		f = A_ATK0 if attack_t > 0.14 else A_ATK1
	elif not on_ground:
		f = A_JUMP if vel.y < 0.0 else A_FALL
	elif absf(vel.x) > 8.0:
		f = A_WALK0 + (int(anim_t) % A_WALK_N)
	else:
		f = A_IDLE0 + (int(anim_t * 1.0) % 2)
	sprite.frame = clampi(f, 0, 11)
	sprite.flip_h = facing < 0
	# 翻转时 offset 需对称
	sprite.offset = Vector2(-W * 0.5, -H) if facing > 0 else Vector2(-W * 0.5 - 4, -H)

func respawn_at(p: Vector2) -> void:
	position = p
	vel = Vector2.ZERO
