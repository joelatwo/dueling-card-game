class_name HallGenerator
extends RefCounted
## Each region is a single building you walk around in, handheld-RPG style.
## The layout is plain data, so it saves easily:
##
## map = {
##   "kind": "hall", "w": int, "h": int,
##   "player": [x, y], "facing": [dx, dy],
##   "decor": [[x, y], ...],
##   "nodes": [{"id", "type", "x", "y", "name", "sprite", "trainer"?}]
## }
##
## Rows 0 and H-1 and columns 0 and W-1 are walls; the exit door is in the
## bottom wall. Row 3 is a wall with a gate in the middle: the Warden waits in
## the back room and the gate opens once every trainer in the hall is beaten.

const W := 20
const H := 12
const GATE_ROW := 3
const GATE := Vector2i(10, 3)
const DOOR := Vector2i(10, 11)
const START := Vector2i(10, 10)
const LEADER_POS := Vector2i(10, 1)
## Where NPCs can stand in the main hall. They are spaced out so every one can
## always be reached, and the middle aisle (x = 9..11) stays clear.
const SLOTS := [
	Vector2i(3, 5), Vector2i(7, 5), Vector2i(13, 5), Vector2i(17, 5),
	Vector2i(3, 8), Vector2i(7, 8), Vector2i(13, 8), Vector2i(17, 8),
]
const DECOR_SLOTS := [
	Vector2i(1, 4), Vector2i(18, 4), Vector2i(1, 10), Vector2i(18, 10),
	Vector2i(5, 10), Vector2i(15, 10), Vector2i(5, 2), Vector2i(15, 2),
	Vector2i(2, 1), Vector2i(17, 1),
]
const ROOM_PLAN := ["trainer", "trainer", "trainer", "elite", "shop", "rest", "event", "event"]
const DECOR_COUNT := 6

const PLAYER_SPRITE := "tile_0112"
const FIXED_NPCS := {
	"shop": {"name": "The Merchant", "sprite": "tile_0089"},
	"rest": {"name": "Mending Fountain", "sprite": "tile_0115"},
}
const WANDERERS := ["Wanderer", "Stranger", "Lost Traveller", "Hooded Figure"]
## Human-looking character tiles; wanderers borrow ones nobody else in the hall uses.
const PEOPLE_SPRITES := [
	"tile_0084", "tile_0085", "tile_0086", "tile_0087", "tile_0088",
	"tile_0096", "tile_0097", "tile_0098", "tile_0099", "tile_0100",
	"tile_0108", "tile_0109", "tile_0110", "tile_0111",
]


## `exclude` = trainer ids already met this run (picked fresh where possible).
static func generate(rng: RandomNumberGenerator, region: Dictionary, exclude: Array = []) -> Dictionary:
	var nodes := []
	var slots: Array = SLOTS.duplicate()
	RngUtil.shuffle(slots, rng)

	var trainers := _pick_fresh(region.get("trainers", []), exclude, ROOM_PLAN.count("trainer"), rng)
	var elites := _pick_fresh(region.get("elites", []), exclude, ROOM_PLAN.count("elite"), rng)
	var wanderers: Array = WANDERERS.duplicate()
	RngUtil.shuffle(wanderers, rng)
	var leader_portrait := str(GameData.trainer(str(region.get("leader", ""))).get("portrait", ""))
	var used := [HallGenerator.PLAYER_SPRITE, leader_portrait]
	for id in trainers + elites:
		used.append(str(GameData.trainer(str(id)).get("portrait", "")))
	var spare_sprites := PEOPLE_SPRITES.filter(func(sp): return not used.has(sp))
	RngUtil.shuffle(spare_sprites, rng)

	for i in ROOM_PLAN.size():
		var t: String = ROOM_PLAN[i]
		var pos: Vector2i = slots[i]
		var n := {"id": nodes.size(), "type": t, "x": pos.x, "y": pos.y, "name": "", "sprite": ""}
		match t:
			"trainer", "elite":
				var pool: Array = trainers if t == "trainer" else elites
				if pool.is_empty():
					continue
				_set_trainer(n, str(pool.pop_back()))
			"shop", "rest":
				n["name"] = FIXED_NPCS[t]["name"]
				n["sprite"] = FIXED_NPCS[t]["sprite"]
			"event":
				n["name"] = str(wanderers.pop_back()) if not wanderers.is_empty() else WANDERERS[0]
				n["sprite"] = str(spare_sprites.pop_back()) if not spare_sprites.is_empty() else PEOPLE_SPRITES[0]
		nodes.append(n)

	var leader := {"id": nodes.size(), "type": "leader", "x": LEADER_POS.x, "y": LEADER_POS.y, "name": "", "sprite": ""}
	_set_trainer(leader, str(region.get("leader", "")))
	nodes.append(leader)

	var decor_slots: Array = DECOR_SLOTS.duplicate()
	RngUtil.shuffle(decor_slots, rng)
	var decor := []
	for i in mini(DECOR_COUNT, decor_slots.size()):
		var d: Vector2i = decor_slots[i]
		decor.append([d.x, d.y])

	return {
		"kind": "hall", "w": W, "h": H,
		"player": [START.x, START.y], "facing": [0, -1],
		"decor": decor, "nodes": nodes,
	}


static func _pick_fresh(pool: Array, exclude: Array, count: int, rng: RandomNumberGenerator) -> Array:
	var fresh := pool.filter(func(id): return not exclude.has(str(id)))
	var stale := pool.filter(func(id): return exclude.has(str(id)))
	RngUtil.shuffle(fresh, rng)
	RngUtil.shuffle(stale, rng)
	var out := []
	for id in fresh + stale:
		if out.size() >= count:
			break
		out.append(str(id))
	return out


static func _set_trainer(n: Dictionary, trainer_id: String) -> void:
	var tr := GameData.trainer(trainer_id)
	n["trainer"] = trainer_id
	n["name"] = str(tr.get("name", "?"))
	n["sprite"] = str(tr.get("portrait", ""))


# --- Queries --------------------------------------------------------------------

static func node_by_id(map: Dictionary, id: int) -> Dictionary:
	for n in map.get("nodes", []):
		if int(n["id"]) == id:
			return n
	return {}


static func node_at(map: Dictionary, cell: Vector2i) -> Dictionary:
	for n in map.get("nodes", []):
		if int(n["x"]) == cell.x and int(n["y"]) == cell.y:
			return n
	return {}


## The gate to the Warden opens once every regular trainer has been dueled.
static func gate_open(map: Dictionary, visited: Array) -> bool:
	for n in map.get("nodes", []):
		if str(n["type"]) == "trainer" and not visited.has(int(n["id"])):
			return false
	return true


static func trainers_done(map: Dictionary, visited: Array) -> int:
	var done := 0
	for n in map.get("nodes", []):
		if str(n["type"]) == "trainer" and visited.has(int(n["id"])):
			done += 1
	return done


static func trainers_total(map: Dictionary) -> int:
	return map.get("nodes", []).filter(func(n): return str(n["type"]) == "trainer").size()


## NPCs the player can still talk to for something (the Warden only once the gate is open).
static func available(map: Dictionary, visited: Array) -> Array:
	var out := []
	var open := gate_open(map, visited)
	for n in map.get("nodes", []):
		var id := int(n["id"])
		if visited.has(id):
			continue
		if str(n["type"]) == "leader" and not open:
			continue
		out.append(id)
	return out


static func is_wall(map: Dictionary, cell: Vector2i, visited: Array) -> bool:
	var w := int(map.get("w", W))
	var h := int(map.get("h", H))
	if cell.x <= 0 or cell.y <= 0 or cell.x >= w - 1 or cell.y >= h - 1:
		return true
	if cell.y == GATE_ROW:
		return cell != GATE or not gate_open(map, visited)
	return false


static func is_blocked(map: Dictionary, cell: Vector2i, visited: Array) -> bool:
	if is_wall(map, cell, visited):
		return true
	if not node_at(map, cell).is_empty():
		return true
	for d in map.get("decor", []):
		if int(d[0]) == cell.x and int(d[1]) == cell.y:
			return true
	return false


const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]


## Shortest walk (list of cells, excluding `from`) that ends next to `target`.
## Returns [] if already adjacent, null if unreachable.
static func path_to_adjacent(map: Dictionary, from: Vector2i, target: Vector2i, visited: Array) -> Variant:
	if _adjacent(from, target):
		return []
	var prev := {from: from}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d in DIRS:
			var nxt: Vector2i = c + d
			if prev.has(nxt) or is_blocked(map, nxt, visited):
				continue
			prev[nxt] = c
			if _adjacent(nxt, target):
				var path: Array[Vector2i] = [nxt]
				var back: Vector2i = c
				while back != from:
					path.push_front(back)
					back = prev[back]
				return path
			queue.append(nxt)
	return null


static func _adjacent(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) + absi(a.y - b.y) == 1
