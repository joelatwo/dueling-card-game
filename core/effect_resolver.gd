class_name EffectResolver
extends RefCounted
## Applies data-driven effects to a DuelState.
##
## Effect dictionary keys:
##   type   one of KNOWN_TYPES
##   at     skirmish target: this | prev | next | best | all_past | all | index
##          ("best" auto-picks the skirmish that helps the owner most;
##           "next" schedules the effect for the following skirmish)
##   side   self | opponent  (whose card in that skirmish)
##   who    self | opponent  (whose deck / hand)
##   amount, value, n, result (win | lose | tie), in, effects

const SKIRMISH_TYPES := ["modify_power", "set_power", "reset_power", "swap_power", "set_result", "invert"]
const KNOWN_TYPES := [
	"modify_power", "set_power", "reset_power", "swap_power", "set_result", "invert",
	"draw", "mill", "discard", "modify_threshold", "win_ties", "negate_next",
	"hand_power", "copy_opponent", "win_duel", "delayed",
]
const KNOWN_TARGETS := ["this", "prev", "next", "best", "all_past", "all", "index"]


static func apply_all(s: DuelState, owner: int, idx: int, effects: Array, depth: int = 0) -> void:
	for e in effects:
		if s.is_over():
			return
		apply(s, owner, idx, e, depth)


static func apply(s: DuelState, owner: int, idx: int, e: Dictionary, depth: int = 0) -> void:
	var t := str(e.get("type", ""))
	var opp := DuelState.other(owner)
	if SKIRMISH_TYPES.has(t):
		var at := str(e.get("at", "this"))
		if at == "next":
			var e2: Dictionary = e.duplicate(true)
			e2["at"] = "this"
			s.delayed.append({"due": idx + 1, "owner": owner, "effects": [e2], "source": "Foretold"})
			return
		for ti in _targets(s, owner, idx, e):
			_apply_to_skirmish(s, owner, s.skirmishes[ti], e)
		DuelRules.check_winner(s)
		return

	match t:
		"draw":
			var who := _who(owner, e)
			# Drawing for yourself is optional (stops at an empty deck);
			# forcing your opponent to draw can make them lose.
			DuelRules.draw(s, who, int(e.get("n", 1)), who == owner)
		"mill":
			var who := _who(owner, e)
			var n := int(e.get("n", 1))
			var milled := 0
			for i in n:
				if s.decks[who].is_empty():
					break
				s.discards[who].append(s.decks[who].pop_back())
				milled += 1
			s.add_log("mill", who, "%s milled %d card(s)." % [DuelState.side_name(who), milled], idx)
		"discard":
			var who := _who(owner, e)
			var n := int(e.get("n", 1))
			if n < 0:
				n = s.hands[who].size()
			for i in n:
				if s.hands[who].is_empty():
					break
				var k := s.rng.randi_range(0, s.hands[who].size() - 1)
				var c: CardInstance = s.hands[who][k]
				s.hands[who].remove_at(k)
				s.hand_mods.erase(c.uid)
				s.discards[who].append(c)
				s.add_log("discard", who, "%s discarded %s." % [DuelState.side_name(who), c.display_name()], idx)
		"modify_threshold":
			s.threshold = max(1, s.threshold + int(e.get("amount", 1)))
			s.add_log("threshold", owner, "Points needed to win is now %d." % s.threshold, idx)
			DuelRules.check_winner(s)
		"win_ties":
			s.win_ties[owner] = true
			DuelRules.check_winner(s)
		"negate_next":
			s.negate_next[opp] += int(e.get("n", 1))
		"hand_power":
			var who := _who(owner, e)
			for c in s.hands[who]:
				s.hand_mods[c.uid] = int(s.hand_mods.get(c.uid, 0)) + int(e.get("amount", 1))
		"copy_opponent":
			if depth > 0:
				return
			var other_card: CardInstance = s.skirmishes[idx].cards[opp]
			for ab in other_card.abilities():
				var trig := str(ab.get("trigger", "on_lose"))
				if trig == "on_lose" or trig == "on_win":
					apply_all(s, owner, idx, ab.get("effects", []), depth + 1)
			DuelRules.check_winner(s)
		"win_duel":
			DuelRules.finish(s, owner, "ability")
		"delayed":
			s.delayed.append({
				"due": idx + max(1, int(e.get("in", 1))),
				"owner": owner,
				"effects": e.get("effects", []),
				"source": "Foretold",
			})
		_:
			push_error("EffectResolver: unknown effect type '%s'" % t)


static func _who(owner: int, e: Dictionary) -> int:
	return owner if str(e.get("who", "self")) == "self" else DuelState.other(owner)


static func _targets(s: DuelState, owner: int, idx: int, e: Dictionary) -> Array:
	match str(e.get("at", "this")):
		"this":
			return [idx]
		"prev":
			return [idx - 1] if idx > 0 else []
		"index":
			var i := int(e.get("index", idx))
			return [i] if i >= 0 and i < s.skirmishes.size() else []
		"all_past":
			return range(0, idx)
		"all":
			return range(0, idx + 1)
		"best":
			return [best_target(s, owner, idx, e)]
	push_error("EffectResolver: unknown target '%s'" % str(e.get("at")))
	return []


## Auto-targeting: try the effect on every skirmish so far and keep the one that
## leaves the owner in the best position (most recent wins ties).
static func best_target(s: DuelState, owner: int, idx: int, e: Dictionary) -> int:
	var best := idx
	var best_v := -INF
	for i in range(idx, -1, -1):
		var sim := s.clone()
		var e2: Dictionary = e.duplicate()
		e2["at"] = "index"
		e2["index"] = i
		apply(sim, owner, idx, e2)
		var v := DuelRules.evaluate(sim, owner)
		if v > best_v + 0.0001:
			best_v = v
			best = i
	return best


static func _apply_to_skirmish(s: DuelState, owner: int, sk: SkirmishRecord, e: Dictionary) -> void:
	var side := owner if str(e.get("side", "self")) == "self" else DuelState.other(owner)
	var before := DuelRules.result_of(s, sk)
	match str(e.get("type")):
		"modify_power":
			sk.mods[side] += int(e.get("amount", 1))
		"set_power":
			sk.mods[side] = int(e.get("value", 0)) - sk.cards[side].base_power()
		"reset_power":
			sk.mods[side] = 0
		"swap_power":
			var a := DuelRules.effective_power(sk, 0)
			var b := DuelRules.effective_power(sk, 1)
			sk.mods[0] = b - sk.cards[0].base_power()
			sk.mods[1] = a - sk.cards[1].base_power()
		"set_result":
			match str(e.get("result", "win")):
				"win": sk.forced = owner
				"lose": sk.forced = DuelState.other(owner)
				_: sk.forced = DuelState.TIE
		"invert":
			sk.inverted = not sk.inverted
	var after := DuelRules.result_of(s, sk)
	if before != after:
		var label := "a tie" if after == DuelState.TIE else ("won by " + DuelState.side_name(after))
		s.add_log("rewrite", owner, "Skirmish %d is now %s." % [sk.index + 1, label], sk.index)
