class_name MapGenerator
extends RefCounted
## Generates a region's branching room map as plain data (easy to save).
##
## map = {
##   "floors": int,
##   "nodes": [{"id", "floor", "col", "count", "type", "next": [ids]}]
## }
## Floor 0 is all trainers, the second-to-last floor is all rest sites,
## and the last floor is a single leader room.

const TYPES := ["trainer", "elite", "event", "shop", "rest", "leader"]
const MIDDLE_WEIGHTS := {"trainer": 45.0, "event": 22.0, "elite": 12.0, "shop": 11.0, "rest": 10.0}


static func generate(rng: RandomNumberGenerator, floors: int = 8) -> Dictionary:
	floors = max(4, floors)
	var nodes := []
	var by_floor := []
	for f in floors:
		var count := 1
		if f == floors - 1:
			count = 1
		elif f == 0:
			count = 3
		elif f == floors - 2:
			count = 2
		else:
			count = rng.randi_range(2, 4)
		var ids := []
		for c in count:
			var node := {"id": nodes.size(), "floor": f, "col": c, "count": count, "type": "", "next": []}
			node["type"] = _pick_type(f, floors, rng)
			nodes.append(node)
			ids.append(node["id"])
		by_floor.append(ids)

	# Edges: monotone ranges between consecutive floors, so paths never cross.
	# Node i of a floors with `a` nodes links to the slice of the next floor that
	# lines up with it; every node on the next floor is covered. A few extra
	# "diagonal" links are added only where they cannot cross another edge.
	for f in floors - 1:
		var here: Array = by_floor[f]
		var there: Array = by_floor[f + 1]
		var a := here.size()
		var b := there.size()
		for i in a:
			var lo := int(floor(float(i) * float(b) / float(a)))
			var hi := maxi(lo, int(ceil(float(i + 1) * float(b) / float(a))) - 1)
			for j in range(lo, hi + 1):
				_link(nodes[here[i]], there[j])
		for i in a - 1:
			# Extra link from node i to the first target of node i+1 is crossing-free
			# when node i+1 does not also reach back to node i's last target.
			var next_targets: Array = nodes[here[i + 1]]["next"]
			var mine: Array = nodes[here[i]]["next"]
			var j_next: int = next_targets.min()
			var j_mine: int = mine.max()
			if j_next > j_mine and rng.randf() < 0.6:
				if rng.randf() < 0.5:
					_link(nodes[here[i]], j_next)
				else:
					_link(nodes[here[i + 1]], j_mine)
	_guarantee(nodes, floors, "shop", rng)
	_guarantee(nodes, floors, "elite", rng)
	return {"floors": floors, "nodes": nodes}


static func _pick_type(f: int, floors: int, rng: RandomNumberGenerator) -> String:
	if f == floors - 1:
		return "leader"
	if f == floors - 2:
		return "rest"
	if f == 0:
		return "trainer"
	var w := MIDDLE_WEIGHTS.duplicate()
	if f < 2:
		w.erase("elite")
		w.erase("rest")
	return str(RngUtil.weighted(w, rng))


static func _guarantee(nodes: Array, floors: int, type: String, rng: RandomNumberGenerator) -> void:
	var candidates := []
	for n in nodes:
		if n["type"] == type:
			return
		if n["floor"] >= 2 and n["floor"] <= floors - 3 and n["type"] == "trainer":
			candidates.append(n)
	var n = RngUtil.pick(candidates, rng)
	if n != null:
		n["type"] = type


static func _x(node: Dictionary) -> float:
	return (float(node["col"]) + 0.5) / float(node["count"])


static func _link(node: Dictionary, target_id: int) -> void:
	if not node["next"].has(target_id):
		node["next"].append(target_id)


static func node_by_id(map: Dictionary, id: int) -> Dictionary:
	for n in map.get("nodes", []):
		if int(n["id"]) == id:
			return n
	return {}


## Rooms the player may enter from `current` (-1 = region entrance).
static func available(map: Dictionary, current: int) -> Array:
	var out := []
	if current < 0:
		for n in map.get("nodes", []):
			if int(n["floor"]) == 0:
				out.append(int(n["id"]))
		return out
	for id in node_by_id(map, current).get("next", []):
		out.append(int(id))
	return out
