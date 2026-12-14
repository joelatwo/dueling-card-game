class_name GameData
extends RefCounted
## Loads and caches all static game data from res://data/*.json.

static var _loaded := false
static var cards := {}      # id -> CardDef
static var card_order := []  # ids in file order
static var trainers := {}   # id -> Dictionary
static var regions := {}    # id -> Dictionary
static var region_order := []
static var relics := {}     # id -> Dictionary
static var relic_order := []
static var events := {}     # id -> Dictionary
static var event_order := []
static var config := {}


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	for d in _read("res://data/cards.json").get("cards", []):
		var c := CardDef.from_dict(d)
		cards[c.id] = c
		card_order.append(c.id)
	for d in _read("res://data/trainers.json").get("trainers", []):
		trainers[str(d["id"])] = d
	var reg := _read("res://data/regions.json")
	config = reg.get("config", {})
	for d in reg.get("regions", []):
		regions[str(d["id"])] = d
		region_order.append(str(d["id"]))
	for d in _read("res://data/relics.json").get("relics", []):
		relics[str(d["id"])] = d
		relic_order.append(str(d["id"]))
	for d in _read("res://data/events.json").get("events", []):
		events[str(d["id"])] = d
		event_order.append(str(d["id"]))


static func _read(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		push_error("GameData: could not read %s" % path)
		return {}
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("GameData: %s is not a JSON object" % path)
		return {}
	return parsed


static func card(id: String) -> CardDef:
	ensure_loaded()
	if not cards.has(id):
		push_error("GameData: unknown card id '%s'" % id)
		return null
	return cards[id]


static func trainer(id: String) -> Dictionary:
	ensure_loaded()
	return trainers.get(id, {})


static func region(id: String) -> Dictionary:
	ensure_loaded()
	return regions.get(id, {})


static func relic(id: String) -> Dictionary:
	ensure_loaded()
	return relics.get(id, {})


static func event(id: String) -> Dictionary:
	ensure_loaded()
	return events.get(id, {})


## All card ids matching a region (or "neutral") and rarity filter.
static func cards_where(region_ids: Array, rarities: Array) -> Array:
	ensure_loaded()
	var out := []
	for id in card_order:
		var c: CardDef = cards[id]
		if (region_ids.is_empty() or region_ids.has(c.region)) and (rarities.is_empty() or rarities.has(c.rarity)):
			out.append(id)
	return out
