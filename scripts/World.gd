extends Node2D
## IslandWorld —— 泰拉瑞亚式横版剖面世界
## 16px 瓦片；地形烘焙成一张大图（一次绘制，挖掘时局部重绘）
## 地表/洞穴/矿石/树木/残骸/旧营地/北岸雾区

const TILE := 16
const MAP_W := 260
const MAP_H := 150
const SEA_ROW := 86          # 海平面所在行

# 瓦片编号（对应 tiles.png 的 12 帧）
const AIR := 0
const GRASS := 1
const DIRT := 2
const STONE := 3
const SAND := 4
const WOOD := 5
const LEAF := 6
const WATER := 7
const ORE_METAL := 8
const ORE_STONE := 9
const COBBLE := 10
const PLANT := 11

const SOLID := [GRASS, DIRT, STONE, SAND, WOOD, LEAF, ORE_METAL, ORE_STONE, COBBLE]

var tiles := PackedByteArray()
var surf := PackedInt32Array()
var tiles_tex: Array = []          # 12 张 16x16 的 Image
var img: Image
var tex: ImageTexture
var sprite: Sprite2D

var props: Array = []              # {kind, tx, ty, node, solid}
var pickups: Array = []            # {id, n, node, vy}
var rng := RandomNumberGenerator.new()
var seed_val: int = 1

var fog_start_tx: int = MAP_W - 34  # 北岸雾区起点
var camp_tx: int = 0
var wreck_tx: int = 0
var cave_entrance_tx: int = 0
var dock_tx: int = 0

signal props_changed()

func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	_load_tile_images()

func _load_tile_images() -> void:
	# 必须走资源加载：Image.load_from_file 在导出的 APK 里读不到 assets
	var tex_res: Texture2D = load("res://assets/sprites/tiles.png")
	if tex_res == null:
		push_error("tiles.png 缺失")
		return
	var src: Image = tex_res.get_image()
	if src == null:
		push_error("tiles.png 解码失败")
		return
	for i in 12:
		var t := Image.create(TILE, TILE, false, Image.FORMAT_RGBA8)
		t.blit_rect(src, Rect2i(i * TILE, 0, TILE, TILE), Vector2i.ZERO)
		tiles_tex.append(t)

func generate(s: int) -> void:
	seed_val = s
	rng.seed = s
	tiles.resize(MAP_W * MAP_H)
	tiles.fill(AIR)
	surf.resize(MAP_W)
	props.clear()
	pickups.clear()
	_gen_height()
	_gen_water()
	_gen_caves()
	_gen_ores()
	_place_props()
	_bake()
	# 起点：沙滩（左端）
	camp_tx = int(MAP_W * 0.42)
	wreck_tx = 22
	cave_entrance_tx = int(MAP_W * 0.55)
	dock_tx = MAP_W - 46

func _gen_height() -> void:
	var base := float(SEA_ROW) - 8.0
	for x in MAP_W:
		var t := float(x) / float(MAP_W)
		# 左侧沙滩缓坡 → 中部丛林高地 → 右端北岸
		var h := base
		h += sin(t * 7.0) * 5.0
		h += sin(t * 19.0 + 1.7) * 2.2
		h += rng.randf_range(-1.2, 1.2)
		if t < 0.12:
			h = lerpf(float(SEA_ROW) + 2.0, base + 4.0, t / 0.12)
		elif t > 0.86:
			h = lerpf(base + 3.0, float(SEA_ROW) - 2.0, (t - 0.86) / 0.14)
		surf[x] = int(round(h))
		var top := surf[x]
		var biome := _biome_at(x)
		for y in range(top, MAP_H):
			var d := y - top
			var t_id := DIRT
			if d == 0:
				t_id = GRASS if biome != 0 else SAND
			elif d < 4:
				t_id = DIRT if biome != 0 else SAND
			else:
				t_id = STONE if d > 18 else DIRT
				if biome == 0 and d < 12:
					t_id = SAND
			_set_raw(x, y, t_id)
		# 沙滩水下也要有底
		for y in range(SEA_ROW, min(MAP_H, SEA_ROW + 6)):
			if _get_raw(x, y) == AIR:
				_set_raw(x, y, SAND)

func _biome_at(x: int) -> int:
	if x < int(MAP_W * 0.14):
		return 0     # 沙滩
	if x > fog_start_tx:
		return 2     # 北岸
	return 1         # 丛林

func _gen_water() -> void:
	for x in MAP_W:
		if surf[x] > SEA_ROW:
			for y in range(SEA_ROW, surf[x]):
				_set_raw(x, y, WATER)

func _gen_caves() -> void:
	var count := 18
	for i in count:
		var cx := rng.randi_range(6, MAP_W - 6)
		var cy := rng.randi_range(SEA_ROW + 12, MAP_H - 8)
		var rw := rng.randi_range(4, 12)
		var rh := rng.randi_range(2, 5)
		for x in range(cx - rw, cx + rw):
			for y in range(cy - rh, cy + rh):
				if x <= 0 or x >= MAP_W or y <= 0 or y >= MAP_H:
					continue
				var dx := float(x - cx) / float(rw)
				var dy := float(y - cy) / float(rh)
				if dx * dx + dy * dy <= 1.0:
					if y > surf[x] + 6:
						_set_raw(x, y, AIR)
	# 山洞入口：从地表斜向下打一条隧道
	var ex := cave_entrance_tx
	var ey := surf[ex]
	for i in 26:
		var tx := ex + i
		var ty := ey + int(i * 0.9)
		for ox in 3:
			for oy in 3:
				if tx + ox < MAP_W and ty + oy < MAP_H:
					_set_raw(tx + ox, ty + oy, AIR)

func _gen_ores() -> void:
	for i in 130:
		var x := rng.randi_range(2, MAP_W - 2)
		var y := rng.randi_range(SEA_ROW + 14, MAP_H - 3)
		var kind := ORE_METAL if rng.randf() < 0.55 else ORE_STONE
		for ox in 2:
			for oy in 2:
				if _get_raw(x + ox, y + oy) in [DIRT, STONE]:
					_set_raw(x + ox, y + oy, kind)

func _place_props() -> void:
	# 海滩残骸（开场飞机残骸）
	_add_prop("wreck", wreck_tx, surf[wreck_tx])
	_add_prop("wreck", wreck_tx + 6, surf[wreck_tx + 6])
	# 树：丛林区落叶树 + 海滩棕榈
	var x := 30
	while x < MAP_W - 20:
		var biome := _biome_at(x)
		if rng.randf() < 0.30:
			if biome == 0:
				_add_prop("palm", x, surf[x])
			else:
				_add_prop("tree", x, surf[x])
		x += rng.randi_range(3, 6)
	# 旧营地
	_add_prop("shelter", camp_tx, surf[camp_tx])
	_add_prop("campfire", camp_tx + 3, surf[camp_tx + 3])
	_add_prop("diary", camp_tx - 3, surf[camp_tx - 3])
	_add_prop("photo", camp_tx + 6, surf[camp_tx + 6])
	# 洞穴口的录音
	_add_prop("tape", cave_entrance_tx + 20, surf[cave_entrance_tx + 20])
	# 北岸：残骸与日志
	_add_prop("wreck", fog_start_tx + 8, surf[fog_start_tx + 8])
	_add_prop("diary", fog_start_tx + 4, surf[fog_start_tx + 4])
	# 码头（造完筏后可用）
	_add_prop("raft", dock_tx, surf[dock_tx])

func _add_prop(kind: String, tx: int, ty: int) -> void:
	var node := Sprite2D.new()
	node.texture = _prop_tex(kind)
	node.centered = false
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.position = Vector2(tx * TILE, ty * TILE)
	node.z_index = 2
	add_child(node)
	var p := {"kind": kind, "tx": tx, "ty": ty, "node": node, "t": 0.0}
	props.append(p)

var _prop_sheet: Texture2D
func _prop_sheet_get() -> Texture2D:
	if _prop_sheet == null:
		_prop_sheet = load("res://assets/sprites/props.png")
	return _prop_sheet

func _prop_tex(kind: String) -> AtlasTexture:
	var idx := {"tree": 0, "palm": 1, "campfire": 2, "shelter": 3, "wreck": 4, "raft": 5, "heli": 6, "diary": 7, "photo": 7, "tape": 7}
	var i := int(idx.get(kind, 0))
	var a := AtlasTexture.new()
	a.atlas = _prop_sheet_get()
	a.region = Rect2(i * 48, 0, 48, 64)
	return a

func _bake() -> void:
	img = Image.create(MAP_W * TILE, MAP_H * TILE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for x in MAP_W:
		for y in MAP_H:
			_paint(x, y)
	tex = ImageTexture.create_from_image(img)
	sprite.texture = tex

func _paint(x: int, y: int) -> void:
	var t := _get_raw(x, y)
	var r := Rect2i(x * TILE, y * TILE, TILE, TILE)
	if t == AIR:
		if y > surf[x]:
			img.fill_rect(r, Color(0.055, 0.06, 0.075, 1.0))
		else:
			img.fill_rect(r, Color(0, 0, 0, 0))
		return
	var ii := t
	if ii >= tiles_tex.size():
		ii = 0
	img.blit_rect(tiles_tex[ii], Rect2i(0, 0, TILE, TILE), Vector2i(x * TILE, y * TILE))

func _get_raw(x: int, y: int) -> int:
	if x < 0 or x >= MAP_W or y < 0 or y >= MAP_H:
		return STONE
	return tiles[y * MAP_W + x]

func _set_raw(x: int, y: int, v: int) -> void:
	if x < 0 or x >= MAP_W or y < 0 or y >= MAP_H:
		return
	tiles[y * MAP_W + x] = v

func is_solid(tx: int, ty: int) -> bool:
	return _get_raw(tx, ty) in SOLID

func is_water(tx: int, ty: int) -> bool:
	return _get_raw(tx, ty) == WATER

func world_to_tile(p: Vector2) -> Vector2i:
	return Vector2i(int(floor(p.x / TILE)), int(floor(p.y / TILE)))

func surface_px(tx: int) -> float:
	if tx < 0:
		tx = 0
	if tx >= MAP_W:
		tx = MAP_W - 1
	return float(surf[tx] * TILE)

func _process(dt: float) -> void:
	# 火堆闪烁
	for p in props:
		if str(p["kind"]) == "campfire":
			p["t"] = float(p["t"]) + dt
			var n: Sprite2D = p["node"]
			var flick := 0.85 + sin(float(p["t"]) * 9.0) * 0.15
			n.modulate = Color(1, flick, 0.8 * flick, 1)
	# 地面掉落物下落
	for pk in pickups:
		if pk.get("node") == null:
			continue
		var n: Node2D = pk["node"]
		pk["vy"] = float(pk.get("vy", 0.0)) + 900.0 * dt
		n.position.y += float(pk["vy"]) * dt
		var tt := world_to_tile(n.position)
		if is_solid(tt.x, tt.y + 1):
			n.position.y = float(tt.y * TILE)

## 挖掘：返回掉落 {item_id: count}
func dig(tx: int, ty: int, power: int) -> Dictionary:
	var t := _get_raw(tx, ty)
	if not (t in SOLID):
		return {}
	var drops := {}
	match t:
		GRASS, DIRT, SAND:
			drops["dirt"] = 1
		STONE, COBBLE:
			drops["stone"] = 1
		ORE_STONE:
			drops["stone"] = 1
			if rng.randf() < 0.25:
				drops["fiber"] = 1
		ORE_METAL:
			drops["metal"] = 1
		WOOD, LEAF:
			drops["wood"] = 1
			if t == LEAF and rng.randf() < 0.2:
				drops["fiber"] = 1
		WATER:
			return {}
	_set_raw(tx, ty, AIR)
	_paint(tx, ty)
	var r := Rect2i(tx * TILE, ty * TILE, TILE, TILE)
	tex.update(img)
	return drops

func spawn_pickup(id: String, n: int, at: Vector2) -> void:
	var node := Sprite2D.new()
	var a := AtlasTexture.new()
	a.atlas = tiles_tex[ORE_METAL]
	node.texture = a
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.position = at
	node.z_index = 3
	add_child(node)
	pickups.append({"id": id, "n": n, "node": node, "vy": -60.0})

func collect_near(p: Vector2, radius: float = 34.0) -> Dictionary:
	var got := {}
	for pk in pickups.duplicate():
		var n: Node2D = pk.get("node")
		if n == null:
			continue
		if n.position.distance_to(p) <= radius:
			var id := str(pk["id"])
			got[id] = int(got.get(id, 0)) + int(pk["n"])
			n.queue_free()
			pickups.erase(pk)
	return got

## 靠近某类道具时返回该道具（用于交互：日记/照片/录音/火堆/树）
func prop_near(p: Vector2, radius: float = 46.0, kinds: Array = []) -> Dictionary:
	var best := {}
	var bd := 1e9
	for pr in props:
		if pr.get("node") == null:
			continue
		var n: Node2D = pr["node"]
		var c := n.position + Vector2(24, 32)
		var d := c.distance_to(p)
		if d < radius and d < bd:
			if kinds.is_empty() or str(pr["kind"]) in kinds:
				bd = d
				best = pr
	return best

func choppable_near(p: Vector2) -> Dictionary:
	return prop_near(p, 56.0, ["tree", "palm"])

func remove_prop(pr: Dictionary) -> void:
	if pr.is_empty():
		return
	var n: Node2D = pr.get("node")
	if n:
		n.queue_free()
	props.erase(pr)

## 北岸雾：是否进入
func in_fog(p: Vector2) -> bool:
	return p.x >= float(fog_start_tx * TILE)

func fog_strength(p: Vector2) -> float:
	var start := float(fog_start_tx * TILE)
	if p.x <= start:
		return 0.0
	return clampf((p.x - start) / 900.0, 0.0, 0.85)
