class_name CardText
extends RefCounted
## Generates rules text from ability data so card text can never drift from card logic.

const TRIGGER_PREFIX := {"on_lose": "Lose", "on_win": "Win", "on_reveal": "Reveal"}
const CONDITION_TEXT := {
	"won_prev": "if you won the previous skirmish, ",
	"lost_prev": "if you lost the previous skirmish, ",
	"behind": "if you are behind, ",
	"ahead": "if you are ahead, ",
}


static func describe_abilities(abilities: Array) -> String:
	if abilities.is_empty():
		return ""
	var parts := []
	for ab in abilities:
		parts.append(describe_ability(ab))
	return "\n".join(parts)


static func describe_ability(ab: Dictionary) -> String:
	var prefix: String = TRIGGER_PREFIX.get(str(ab.get("trigger", "on_lose")), "Lose")
	var cond: String = CONDITION_TEXT.get(str(ab.get("condition", "")), "")
	var body := describe_effects(ab.get("effects", []))
	if cond != "":
		body = _capitalize(cond + _lower_first(body))
	return "%s: %s" % [prefix, body]


static func describe_effects(effects: Array) -> String:
	var parts := []
	for e in effects:
		parts.append(describe_effect(e))
	return _capitalize(", ".join(parts)) + "."


static func describe_effect(e: Dictionary) -> String:
	var t := str(e.get("type", ""))
	var amount := int(e.get("amount", 1))
	var n := int(e.get("n", 1))
	var who_self := str(e.get("who", "self")) == "self"
	match t:
		"modify_power":
			return "%s gets %s" % [_card_ref(e), _signed(amount)]
		"set_power":
			return "%s becomes %d power" % [_card_ref(e), int(e.get("value", 0))]
		"reset_power":
			return "reset %s to its printed power" % _lower_first(_card_ref(e))
		"swap_power":
			return "swap the powers in %s" % _skirmish_ref(e)
		"set_result":
			var res := str(e.get("result", "win"))
			if res == "tie":
				return "%s is a tie" % _skirmish_ref(e)
			return "you %s %s" % [res, _skirmish_ref(e)]
		"invert":
			return "invert %s" % _skirmish_ref(e)
		"draw":
			if who_self:
				return "draw %s" % _cards(n)
			return "your opponent draws %s" % _cards(n)
		"mill":
			return ("you mill %d" % n) if who_self else ("your opponent mills %d" % n)
		"discard":
			var what := "their hand" if n < 0 else _cards(n, "random card")
			if who_self:
				what = "your hand" if n < 0 else _cards(n, "random card")
				return "discard %s" % what
			return "your opponent discards %s" % what
		"modify_threshold":
			return "points needed to win %s" % _signed(amount)
		"win_ties":
			return "you win ties for the rest of the duel"
		"negate_next":
			return "cancel your opponent's next ability"
		"hand_power":
			return ("cards in your hand get %s" if who_self else "cards in your opponent's hand get %s") % _signed(amount)
		"copy_opponent":
			return "use the opposing card's ability as your own"
		"win_duel":
			return "you win the duel"
		"delayed":
			var k: int = maxi(1, int(e.get("in", 1)))
			var when := "next skirmish" if k == 1 else "%d skirmishes from now" % k
			return "%s: %s" % [when, _lower_first(describe_effects(e.get("effects", [])).trim_suffix("."))]
	return "(unknown effect %s)" % t


static func _card_ref(e: Dictionary) -> String:
	var mine := str(e.get("side", "self")) == "self"
	match str(e.get("at", "this")):
		"this":
			return "this card" if mine else "the opposing card"
		"prev":
			return "your previous card" if mine else "their previous card"
		"next":
			return "your next card" if mine else "their next card"
		"best":
			return "your card in any skirmish" if mine else "their card in any skirmish"
		"all_past":
			return "all your past cards" if mine else "all their past cards"
		"all":
			return "all your played cards" if mine else "all their played cards"
	return "a card"


static func _skirmish_ref(e: Dictionary) -> String:
	match str(e.get("at", "this")):
		"this": return "this skirmish"
		"prev": return "the previous skirmish"
		"next": return "the next skirmish"
		"best": return "any skirmish"
		"all_past": return "every past skirmish"
		"all": return "every skirmish"
	return "a skirmish"


static func _cards(n: int, noun: String = "card") -> String:
	return "%d %s%s" % [n, noun, "" if n == 1 else "s"]


static func _signed(v: int) -> String:
	return ("+%d" % v) if v >= 0 else str(v)


static func _capitalize(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1) if s.length() > 0 else s


static func _lower_first(s: String) -> String:
	return s.substr(0, 1).to_lower() + s.substr(1) if s.length() > 0 else s


## Keyword glossary shown in tooltips.
const GLOSSARY := {
	"Lose": "Triggers when this card loses its skirmish. Ties trigger nothing.",
	"Win": "Triggers when this card wins its skirmish.",
	"Reveal": "Triggers when the cards are revealed, before they are compared.",
	"Invert": "In an inverted skirmish the lower power wins. Inverting again flips it back.",
	"any skirmish": "Automatically targets the skirmish where it helps you most.",
}
