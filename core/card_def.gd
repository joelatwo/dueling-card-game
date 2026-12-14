class_name CardDef
extends RefCounted
## Static definition of a card, loaded from data/cards.json.

var id: String = ""
var name: String = ""
var power: int = 0
var rarity: String = "common"   # starter | common | uncommon | rare | boss
var region: String = "neutral"  # neutral | past | future | fracture | inverted
var abilities: Array = []       # Array of ability Dictionaries (see CardText / EffectResolver)
var upgrade: Dictionary = {}    # {"power": +n} and/or {"abilities": [...]}
var text_override: String = ""
var art: String = ""


static func from_dict(d: Dictionary) -> CardDef:
	var c := CardDef.new()
	c.id = str(d.get("id", ""))
	c.name = str(d.get("name", c.id))
	c.power = int(d.get("power", 0))
	c.rarity = str(d.get("rarity", "common"))
	c.region = str(d.get("region", "neutral"))
	c.abilities = d.get("abilities", [])
	c.upgrade = d.get("upgrade", {})
	c.text_override = str(d.get("text", ""))
	c.art = str(d.get("art", ""))
	return c
