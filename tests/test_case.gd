class_name TestCase
extends RefCounted
## Base class for tests: collect failures instead of crashing.

var failures := []


func check(cond: bool, msg: String = "check failed") -> void:
	if not cond:
		failures.append(msg)


func eq(actual, expected, msg: String = "") -> void:
	if typeof(actual) != typeof(expected) and not (_num(actual) and _num(expected)):
		failures.append("%s expected %s (%s), got %s (%s)" % [msg, str(expected), type_string(typeof(expected)), str(actual), type_string(typeof(actual))])
	elif actual != expected:
		failures.append("%s expected %s, got %s" % [msg, str(expected), str(actual)])


func _num(v) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


# --- helpers for building duels ---------------------------------------------

var _uid := 1


## Make a card from a raw definition dictionary (no data file needed).
func card(power: int, abilities: Array = [], id: String = "") -> CardInstance:
	var d := CardDef.from_dict({"id": id if id != "" else "c%d" % _uid, "name": "C%d" % power, "power": power, "abilities": abilities})
	var c := CardInstance.make(d, _uid)
	_uid += 1
	return c


func lose_ability(effects: Array, condition: String = "") -> Array:
	var ab := {"trigger": "on_lose", "effects": effects}
	if condition != "":
		ab["condition"] = condition
	return [ab]


## A duel with the given hands and (optional) remaining decks, top of deck = last.
func duel_with(p_hand: Array, n_hand: Array, p_deck: Array = [], n_deck: Array = []) -> DuelState:
	var s := DuelState.new()
	s.rng = RngUtil.make(1)
	s.simulating = false
	s.hands = [p_hand.duplicate(), n_hand.duplicate()]
	s.decks = [p_deck.duplicate(), n_deck.duplicate()]
	return s


func filler(n: int, power: int = 5) -> Array:
	var out := []
	for i in n:
		out.append(card(power))
	return out
