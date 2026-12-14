class_name CardInstance
extends RefCounted
## One physical copy of a card in a run or a duel. Immutable during a duel:
## temporary power changes live in SkirmishRecord.mods / DuelState.hand_mods.

var uid: int = 0
var def: CardDef
var upgraded: bool = false


static func make(card_def: CardDef, card_uid: int, is_upgraded: bool = false) -> CardInstance:
	var c := CardInstance.new()
	c.def = card_def
	c.uid = card_uid
	c.upgraded = is_upgraded
	return c


func base_power() -> int:
	if upgraded:
		return def.power + int(def.upgrade.get("power", 1 if not def.upgrade.has("abilities") else 0))
	return def.power


func abilities() -> Array:
	if upgraded and def.upgrade.has("abilities"):
		return def.upgrade["abilities"]
	return def.abilities


func display_name() -> String:
	return def.name + ("+" if upgraded else "")


func text() -> String:
	if def.text_override != "" and not upgraded:
		return def.text_override
	return CardText.describe_abilities(abilities())


func to_dict() -> Dictionary:
	return {"uid": uid, "id": def.id, "up": upgraded}


static func from_dict(d: Dictionary) -> CardInstance:
	return make(GameData.card(str(d["id"])), int(d["uid"]), bool(d.get("up", false)))
