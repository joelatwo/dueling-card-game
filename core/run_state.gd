class_name RunState
extends RefCounted
## Everything about the current run. Serializable to/from a Dictionary.

const BASE_HEARTS := 3
const MIN_DECK := 8
const MAX_DECK := 15
const BASE_SHOP_PICKS := 3

var seed_value: int = 0
var rng: RandomNumberGenerator
var hearts := BASE_HEARTS
var max_hearts := BASE_HEARTS
var deck := []             # Array[CardInstance]
var relics := []           # relic ids
var next_uid := 1
var ascension := 0
var region_id := ""        # current region ("" = on the world map)
var regions_cleared := []
var map := {}
var current_node := -1
var visited := []
var fought := []           # trainer ids already met this run
var seen_events := []
var duels_won := 0
var final_boss_beaten := false


static func create(seed_in: int, ascension_level: int = 0) -> RunState:
	GameData.ensure_loaded()
	var r := RunState.new()
	r.seed_value = seed_in
	r.rng = RngUtil.make(seed_in)
	r.ascension = ascension_level
	r.max_hearts = BASE_HEARTS - (1 if ascension_level >= 4 else 0)
	r.hearts = r.max_hearts
	for id in GameData.config.get("starter_deck", []):
		r.add_card(str(id))
	return r


func add_card(id: String, up: bool = false) -> CardInstance:
	var c := CardInstance.make(GameData.card(id), next_uid, up)
	next_uid += 1
	deck.append(c)
	return c


func remove_card(uid: int) -> void:
	for i in deck.size():
		if deck[i].uid == uid:
			deck.remove_at(i)
			return


func find_card(uid: int) -> CardInstance:
	for c in deck:
		if c.uid == uid:
			return c
	return null


func upgrade_card(uid: int) -> void:
	var c := find_card(uid)
	if c != null:
		c.upgraded = true


func upgradable() -> Array:
	return deck.filter(func(c): return not c.upgraded)


func max_deck() -> int:
	return MAX_DECK + relic_total("max_deck")


func deck_full() -> bool:
	return deck.size() >= max_deck()


func can_remove() -> bool:
	return deck.size() > MIN_DECK


func heal(n: int) -> void:
	hearts = min(max_hearts, hearts + n)


func damage(n: int) -> void:
	hearts = max(0, hearts - n)


func is_dead() -> bool:
	return hearts <= 0


func has_relic(id: String) -> bool:
	return relics.has(id)


## Sum of a numeric relic stat over all owned relics.
func relic_total(key: String) -> int:
	var t := 0
	for id in relics:
		t += int(GameData.relic(id).get("stats", {}).get(key, 0))
	return t


func relic_flag(key: String) -> bool:
	for id in relics:
		if bool(GameData.relic(id).get("stats", {}).get(key, false)):
			return true
	return false


func add_relic(id: String) -> void:
	if relics.has(id):
		return
	relics.append(id)
	var stats: Dictionary = GameData.relic(id).get("stats", {})
	if stats.has("max_hearts"):
		max_hearts += int(stats["max_hearts"])
		heal(int(stats["max_hearts"]))
	if stats.has("upgrade_random"):
		var pool := upgradable()
		for c in RngUtil.sample(pool, int(stats["upgrade_random"]), rng):
			c.upgraded = true


func shop_picks() -> int:
	return max(1, BASE_SHOP_PICKS + relic_total("shop_picks") - (1 if ascension >= 3 else 0))


func reward_choices() -> int:
	return 3 + relic_total("reward_choices")


func all_regions_cleared() -> bool:
	return regions_cleared.size() >= GameData.region_order.size()


func to_dict() -> Dictionary:
	var cards := []
	for c in deck:
		cards.append(c.to_dict())
	return {
		"version": 1,
		"seed": str(seed_value),
		"rng_state": str(rng.state),
		"hearts": hearts,
		"max_hearts": max_hearts,
		"deck": cards,
		"relics": relics,
		"next_uid": next_uid,
		"ascension": ascension,
		"region_id": region_id,
		"regions_cleared": regions_cleared,
		"map": map,
		"current_node": current_node,
		"visited": visited,
		"fought": fought,
		"seen_events": seen_events,
		"duels_won": duels_won,
		"final_boss_beaten": final_boss_beaten,
	}


static func from_dict(d: Dictionary) -> RunState:
	GameData.ensure_loaded()
	var r := RunState.new()
	r.seed_value = int(str(d.get("seed", "0")))
	r.rng = RngUtil.make(r.seed_value)
	r.rng.state = int(str(d.get("rng_state", "0")))
	r.hearts = int(d.get("hearts", BASE_HEARTS))
	r.max_hearts = int(d.get("max_hearts", BASE_HEARTS))
	for cd in d.get("deck", []):
		r.deck.append(CardInstance.from_dict(cd))
	r.relics = _strings(d.get("relics", []))
	r.next_uid = int(d.get("next_uid", 1))
	r.ascension = int(d.get("ascension", 0))
	r.region_id = str(d.get("region_id", ""))
	r.regions_cleared = _strings(d.get("regions_cleared", []))
	r.map = _normalize_map(d.get("map", {}))
	r.current_node = int(d.get("current_node", -1))
	r.visited = _ints(d.get("visited", []))
	r.fought = _strings(d.get("fought", []))
	r.seen_events = _strings(d.get("seen_events", []))
	r.duels_won = int(d.get("duels_won", 0))
	r.final_boss_beaten = bool(d.get("final_boss_beaten", false))
	return r


static func _strings(a: Array) -> Array:
	var out := []
	for v in a:
		out.append(str(v))
	return out


static func _ints(a: Array) -> Array:
	var out := []
	for v in a:
		out.append(int(v))
	return out


## JSON turns ints into floats; put them back.
static func _normalize_map(m: Dictionary) -> Dictionary:
	if m.is_empty():
		return {}
	if str(m.get("kind", "")) != "hall":
		return {}  # old branching-map save: the region is regenerated as a hall
	var out: Dictionary = m.duplicate(true)
	var nodes := []
	for n in m.get("nodes", []):
		var nn: Dictionary = n.duplicate()
		for k in ["id", "x", "y"]:
			nn[k] = int(n.get(k, 0))
		nodes.append(nn)
	out["nodes"] = nodes
	out["w"] = int(m.get("w", HallGenerator.W))
	out["h"] = int(m.get("h", HallGenerator.H))
	out["player"] = _ints(m.get("player", [HallGenerator.START.x, HallGenerator.START.y]))
	out["facing"] = _ints(m.get("facing", [0, -1]))
	var decor := []
	for d in m.get("decor", []):
		decor.append(_ints(d))
	out["decor"] = decor
	return out
