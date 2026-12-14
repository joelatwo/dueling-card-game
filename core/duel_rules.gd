class_name DuelRules
extends RefCounted
## The rules of a duel. Pure functions over DuelState: no nodes, no UI, no globals.
##
## Skirmish resolution order:
##   1. Both cards leave hand (carrying hand modifiers); first-skirmish bonuses apply.
##   2. Delayed effects that are due on this skirmish resolve.
##   3. "Reveal" abilities resolve (player first, then opponent).
##   4. Compare. On a tie: no point and no outcome ability.
##   5. The loser's "Lose" abilities resolve, then the winner's "Win" abilities.
##   6. Scores are re-derived from the whole history; first to `threshold` wins.
##   7. Both sides draw 1. A side that has to draw from an empty deck loses.

const HAND_SIZE := 5


static func create(player_cards: Array, npc_cards: Array, rng: RandomNumberGenerator, opts: Dictionary = {}) -> DuelState:
	var s := DuelState.new()
	s.rng = rng
	s.decks[DuelState.PLAYER] = player_cards.duplicate()
	s.decks[DuelState.NPC] = npc_cards.duplicate()
	RngUtil.shuffle(s.decks[DuelState.PLAYER], rng)
	RngUtil.shuffle(s.decks[DuelState.NPC], rng)
	s.threshold = max(1, int(opts.get("threshold", 3)))
	s.inverted_duel = bool(opts.get("inverted_duel", false))
	s.win_ties[DuelState.PLAYER] = bool(opts.get("player_win_ties", false))
	s.win_ties[DuelState.NPC] = bool(opts.get("npc_win_ties", false))
	s.first_skirmish_bonus[DuelState.PLAYER] = int(opts.get("player_first_bonus", 0))
	s.first_skirmish_bonus[DuelState.NPC] = int(opts.get("npc_first_bonus", 0))
	var hand_sizes := [
		HAND_SIZE + int(opts.get("player_hand_bonus", 0)),
		HAND_SIZE + int(opts.get("npc_hand_bonus", 0)),
	]
	for side in 2:
		for i in max(1, hand_sizes[side]):
			if s.decks[side].is_empty():
				break
			s.hands[side].append(s.decks[side].pop_back())
	var npc_power := int(opts.get("npc_hand_power", 0))
	if npc_power != 0:
		for c in s.hands[DuelState.NPC] + s.decks[DuelState.NPC]:
			s.hand_mods[c.uid] = npc_power
	s.add_log("start", -1, "The duel begins. First to %d points wins." % s.threshold)
	_ensure_hands(s)
	return s


static func can_play(s: DuelState, side: int, uid: int) -> bool:
	if s.is_over():
		return false
	for c in s.hands[side]:
		if c.uid == uid:
			return true
	return false


## Resolve one skirmish. Both choices must already be committed (simultaneous play).
static func play(s: DuelState, player_uid: int, npc_uid: int) -> void:
	if s.is_over():
		return
	var sk := SkirmishRecord.new()
	sk.index = s.skirmishes.size()
	var uids := [player_uid, npc_uid]
	for side in 2:
		var card: CardInstance = _take_from_hand(s, side, uids[side])
		sk.cards[side] = card
		sk.mods[side] = int(s.hand_mods.get(card.uid, 0))
		s.hand_mods.erase(card.uid)
		if sk.index == 0:
			sk.mods[side] += s.first_skirmish_bonus[side]
	sk.inverted = s.inverted_duel
	s.skirmishes.append(sk)
	var idx := sk.index
	s.add_log("reveal", -1, "Skirmish %d: %s (%d) vs %s (%d)" % [
		idx + 1, sk.cards[0].display_name(), effective_power(sk, 0),
		sk.cards[1].display_name(), effective_power(sk, 1)], idx)

	# Delayed effects due on this skirmish.
	var due := []
	var keep := []
	for d in s.delayed:
		if int(d["due"]) == idx:
			due.append(d)
		else:
			keep.append(d)
	s.delayed = keep
	for d in due:
		var owner := int(d["owner"])
		s.add_log("delayed", owner, "%s: %s" % [str(d.get("source", "Delayed effect")), CardText.describe_effects(d["effects"])], idx)
		EffectResolver.apply_all(s, owner, idx, d["effects"])
		check_winner(s)
		if s.is_over():
			return

	for side in 2:
		_trigger(s, side, idx, "on_reveal")
		if s.is_over():
			return

	var r := result_of(s, sk)
	sk.initial_result = r
	if r == DuelState.TIE:
		s.add_log("tie", -1, "Tie: no point, no ability.", idx)
	else:
		s.add_log("win", r, "%s won skirmish %d." % [DuelState.side_name(r), idx + 1], idx)
		_trigger(s, DuelState.other(r), idx, "on_lose")
		if s.is_over():
			return
		_trigger(s, r, idx, "on_win")
		if s.is_over():
			return

	check_winner(s)
	if s.is_over():
		return
	_end_of_skirmish_draw(s)
	if not s.is_over():
		_ensure_hands(s)


static func _take_from_hand(s: DuelState, side: int, uid: int) -> CardInstance:
	var hand: Array = s.hands[side]
	for i in hand.size():
		if hand[i].uid == uid:
			var c: CardInstance = hand[i]
			hand.remove_at(i)
			return c
	push_error("DuelRules: card %d not in hand of side %d; playing first card" % [uid, side])
	return hand.pop_front()


static func _trigger(s: DuelState, side: int, idx: int, trigger: String) -> void:
	var card: CardInstance = s.skirmishes[idx].cards[side]
	for ab in card.abilities():
		if str(ab.get("trigger", "on_lose")) != trigger:
			continue
		if not condition_met(s, side, idx, str(ab.get("condition", ""))):
			continue
		if s.negate_next[side] > 0:
			s.negate_next[side] -= 1
			s.add_log("negated", side, "%s's ability was cancelled." % card.display_name(), idx)
			continue
		s.add_log("ability", side, "%s: %s" % [card.display_name(), CardText.describe_ability(ab)], idx)
		EffectResolver.apply_all(s, side, idx, ab.get("effects", []))
		check_winner(s)
		if s.is_over():
			return


static func condition_met(s: DuelState, side: int, idx: int, condition: String) -> bool:
	match condition:
		"":
			return true
		"won_prev":
			return idx > 0 and result_of(s, s.skirmishes[idx - 1]) == side
		"lost_prev":
			return idx > 0 and result_of(s, s.skirmishes[idx - 1]) == DuelState.other(side)
		"behind":
			var sc := scores(s)
			return sc[side] < sc[DuelState.other(side)]
		"ahead":
			var sc2 := scores(s)
			return sc2[side] > sc2[DuelState.other(side)]
	push_error("DuelRules: unknown condition '%s'" % condition)
	return false


static func effective_power(sk: SkirmishRecord, side: int) -> int:
	return max(0, sk.cards[side].base_power() + int(sk.mods[side]))


static func result_of(s: DuelState, sk: SkirmishRecord) -> int:
	if sk.forced != DuelState.NONE:
		return sk.forced
	var p := effective_power(sk, DuelState.PLAYER)
	var n := effective_power(sk, DuelState.NPC)
	if p == n:
		if s.win_ties[DuelState.PLAYER] and not s.win_ties[DuelState.NPC]:
			return DuelState.PLAYER
		if s.win_ties[DuelState.NPC] and not s.win_ties[DuelState.PLAYER]:
			return DuelState.NPC
		return DuelState.TIE
	var player_higher := p > n
	if sk.inverted:
		player_higher = not player_higher
	return DuelState.PLAYER if player_higher else DuelState.NPC


static func results(s: DuelState) -> Array:
	var out := []
	for sk in s.skirmishes:
		out.append(result_of(s, sk))
	return out


## Scores are always derived from the whole history, never accumulated.
static func scores(s: DuelState) -> Array:
	var sc := [0, 0]
	for r in results(s):
		if r == DuelState.PLAYER or r == DuelState.NPC:
			sc[r] += 1
	return sc


static func check_winner(s: DuelState) -> void:
	if s.is_over():
		return
	var sc := scores(s)
	var p_ok: bool = sc[0] >= s.threshold
	var n_ok: bool = sc[1] >= s.threshold
	if p_ok and n_ok:
		finish(s, _tiebreak(s, sc), "points")
	elif p_ok:
		finish(s, DuelState.PLAYER, "points")
	elif n_ok:
		finish(s, DuelState.NPC, "points")


## Used when both sides reach the threshold or run out of cards at the same time:
## more points wins, then whoever won the most recent decided skirmish, else the opponent.
static func _tiebreak(s: DuelState, sc: Array) -> int:
	if sc[0] != sc[1]:
		return DuelState.PLAYER if sc[0] > sc[1] else DuelState.NPC
	var rs := results(s)
	for i in range(rs.size() - 1, -1, -1):
		if rs[i] == DuelState.PLAYER or rs[i] == DuelState.NPC:
			return rs[i]
	return DuelState.NPC


static func finish(s: DuelState, winner_side: int, reason: String) -> void:
	if s.is_over():
		return
	s.winner = winner_side
	s.end_reason = reason
	var why := ""
	match reason:
		"points": why = "reached %d points" % s.threshold
		"deck_out": why = "the other side ran out of cards"
		"both_deck_out": why = "both decks ran out; most points wins"
		"ability": why = "an ability ended the duel"
		_: why = reason
	s.add_log("end", winner_side, "%s won the duel (%s)." % [DuelState.side_name(winner_side), why])


static func lose(s: DuelState, side: int, reason: String) -> void:
	finish(s, DuelState.other(side), reason)


## Draw n cards. A forced draw from an empty deck loses the duel; an optional
## draw (your own "Draw a card" abilities) simply stops.
static func draw(s: DuelState, side: int, n: int, optional: bool = false) -> void:
	for i in n:
		if s.is_over():
			return
		if s.decks[side].is_empty():
			if optional:
				return
			s.add_log("deck_out", side, "%s had to draw from an empty deck." % DuelState.side_name(side))
			lose(s, side, "deck_out")
			return
		s.hands[side].append(s.decks[side].pop_back())


static func _end_of_skirmish_draw(s: DuelState) -> void:
	var empty := [s.decks[0].is_empty(), s.decks[1].is_empty()]
	if empty[0] and empty[1]:
		s.add_log("deck_out", -1, "Both decks are empty.")
		finish(s, _tiebreak(s, scores(s)), "both_deck_out")
	elif empty[0] or empty[1]:
		draw(s, DuelState.PLAYER if empty[0] else DuelState.NPC, 1)
	else:
		draw(s, DuelState.PLAYER, 1)
		draw(s, DuelState.NPC, 1)


## A side with an empty hand at the start of a skirmish must draw.
static func _ensure_hands(s: DuelState) -> void:
	for side in 2:
		if s.hands[side].is_empty() and not s.is_over():
			draw(s, side, 1)


## Heuristic value of a state for `side`. Used by NpcAI and best-target selection.
static func evaluate(s: DuelState, side: int) -> float:
	var o := DuelState.other(side)
	if s.winner == side:
		return 1000.0
	if s.winner == o:
		return -1000.0
	var sc := scores(s)
	var v := float(sc[side] - sc[o]) * 10.0
	# Being one point from winning matters more than raw difference.
	if sc[side] == s.threshold - 1:
		v += 4.0
	if sc[o] == s.threshold - 1:
		v -= 4.0
	v += (_hand_strength(s, side) - _hand_strength(s, o)) * 0.15
	v += float(s.hands[side].size() - s.hands[o].size()) * 0.6
	v += float(s.decks[side].size() - s.decks[o].size()) * 0.2
	# Pending delayed effects are future value for their owner.
	for d in s.delayed:
		v += 2.5 if int(d["owner"]) == side else -2.5
	return v


static func _hand_strength(s: DuelState, side: int) -> float:
	var total := 0.0
	for c in s.hands[side]:
		var p: int = c.base_power() + int(s.hand_mods.get(c.uid, 0))
		total += float(10 - p) if s.inverted_duel else float(p)
	return total
