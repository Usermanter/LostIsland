extends RefCounted
class_name Inventory
## 格子背包：定长槽位 + 堆叠 + 丢弃 + 使用

const MAX_STACK := 99

var slot_count: int = 30
var slots: Array = []          # Array[Dictionary] {id, n}

func _init(n: int = 30) -> void:
	slot_count = n
	clear()

func clear() -> void:
	slots.clear()
	for i in slot_count:
		slots.append({})

func count_of(id: String) -> int:
	var c := 0
	for s in slots:
		if s.get("id", "") == id:
			c += int(s.get("n", 0))
	return c

func add(id: String, n: int = 1) -> int:
	## 返回未能放入的数量
	var left := n
	# 先填已有堆
	for s in slots:
		if left <= 0:
			break
		if s.get("id", "") == id and int(s.get("n", 0)) < MAX_STACK:
			var space: int = MAX_STACK - int(s["n"])
			var put: int = min(space, left)
			s["n"] = int(s["n"]) + put
			left -= put
	# 再开新格
	for i in slot_count:
		if left <= 0:
			break
		if slots[i].is_empty():
			var put: int = min(MAX_STACK, left)
			slots[i] = {"id": id, "n": put}
			left -= put
	return left

func remove(id: String, n: int = 1) -> bool:
	if count_of(id) < n:
		return false
	var left := n
	for i in slot_count:
		if left <= 0:
			break
		var s: Dictionary = slots[i]
		if s.get("id", "") == id:
			var take: int = min(int(s["n"]), left)
			s["n"] = int(s["n"]) - take
			left -= take
			if int(s["n"]) <= 0:
				slots[i] = {}
	return true

func drop_slot(i: int) -> Dictionary:
	if i < 0 or i >= slot_count:
		return {}
	var s: Dictionary = slots[i].duplicate()
	slots[i] = {}
	return s

func has_all(cost: Dictionary) -> bool:
	for k in cost:
		if count_of(str(k)) < int(cost[k]):
			return false
	return true

func pay(cost: Dictionary) -> bool:
	if not has_all(cost):
		return false
	for k in cost:
		remove(str(k), int(cost[k]))
	return true

func to_array() -> Array:
	var out: Array = []
	for s in slots:
		if s.is_empty():
			out.append({})
		else:
			out.append({"id": str(s["id"]), "n": int(s["n"])})
	return out

func from_array(a) -> void:
	clear()
	if typeof(a) != TYPE_ARRAY:
		return
	for i in min(slot_count, a.size()):
		var e = a[i]
		if typeof(e) == TYPE_DICTIONARY and e.has("id"):
			slots[i] = {"id": str(e["id"]), "n": int(e.get("n", 1))}
