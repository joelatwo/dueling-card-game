extends TestCase

const P := DuelState.PLAYER
const N := DuelState.NPC


func test_higher_power_wins_and_scores_are_derived() -> void:
	var a := card(7)
	var b := card(3)
	var s := duel_with([a], [b], filler(3), filler(3))
	DuelRules.play(s, a.uid, b.uid)
	eq(DuelRules.result_of(s, s.skirmishes[0]), P, "7 beats 3")
	eq(DuelRules.scores(s), [1, 0], "score")
	# Changing the history changes the score with no bookkeeping.
	s.skirmishes[0].mods[N] = 10
	eq(DuelRules.scores(s), [0, 1], "score after rewrite")


func test_tie_gives_no_point_and_no_ability() -> void:
	var a := card(5, lose_ability([{"type": "draw", "who": "self", "n": 2}]))
	var b := card(5, lose_ability([{"type": "draw", "who": "self", "n": 2}]))
	var s := duel_with([a], [b], filler(4), filler(4))
	DuelRules.play(s, a.uid, b.uid)
	eq(DuelRules.scores(s), [0, 0], "tie score")
	# Only the end-of-skirmish draw happened (1 card each), no ability draws.
	eq(s.hands[P].size(), 1, "player hand")
	eq(s.hands[N].size(), 1, "npc hand")


func test_only_loser_ability_triggers() -> void:
	var winner := card(8, lose_ability([{"type": "draw", "who": "self", "n": 2}]))
	var loser := card(2, lose_ability([{"type": "draw", "who": "self", "n": 2}]))
	var s := duel_with([loser], [winner], filler(5), filler(5))
	DuelRules.play(s, loser.uid, winner.uid)
	eq(s.hands[P].size(), 3, "loser drew 2 + 1")
	eq(s.hands[N].size(), 1, "winner drew only 1")


func test_win_trigger_fires_for_winner() -> void:
	var w := card(8, [{"trigger": "on_win", "effects": [{"type": "draw", "who": "self", "n": 1}]}])
	var l := card(1)
	var s := duel_with([w], [l], filler(5), filler(5))
	DuelRules.play(s, w.uid, l.uid)
	eq(s.hands[P].size(), 2, "winner drew 1 + 1")


func test_lose_ability_can_flip_current_skirmish() -> void:
	var l := card(3, lose_ability([{"type": "swap_power", "at": "this"}]))
	var w := card(6)
	var s := duel_with([l], [w], filler(3), filler(3))
	DuelRules.play(s, l.uid, w.uid)
	eq(DuelRules.result_of(s, s.skirmishes[0]), P, "swap flips result")
	eq(s.skirmishes[0].initial_result, N, "initial result remembered")


func test_past_manipulation_rewrites_history() -> void:
	var p1 := card(2)
	var n1 := card(4)
	var p2 := card(1, lose_ability([{"type": "modify_power", "at": "prev", "side": "self", "amount": 3}]))
	var n2 := card(9)
	var s := duel_with([p1, p2], [n1, n2], filler(3), filler(3))
	DuelRules.play(s, p1.uid, n1.uid)
	eq(DuelRules.scores(s), [0, 1])
	DuelRules.play(s, p2.uid, n2.uid)
	eq(DuelRules.result_of(s, s.skirmishes[0]), P, "first skirmish rewritten")
	eq(DuelRules.scores(s), [1, 1])


func test_first_to_threshold_wins() -> void:
	var ph := [card(9), card(9), card(9)]
	var nh := [card(1), card(1), card(1)]
	var s := duel_with(ph, nh, filler(3), filler(3))
	for i in 3:
		DuelRules.play(s, s.hands[P][0].uid, s.hands[N][0].uid)
	eq(s.winner, P, "player wins at 3")
	eq(s.end_reason, "points")


func test_threshold_modification() -> void:
	var l := card(1, lose_ability([{"type": "modify_threshold", "amount": -2}]))
	var w := card(5)
	var s := duel_with([card(9), l], [card(1), w], filler(3), filler(3))
	s.threshold = 3
	DuelRules.play(s, s.hands[P][0].uid, s.hands[N][0].uid)  # player 1-0
	DuelRules.play(s, l.uid, w.uid)  # npc wins, player's lose ability: threshold 1
	eq(s.threshold, 1)
	check(s.is_over(), "duel ends once threshold drops")
	# Both have 1 point: tiebreak goes to the most recent decided skirmish (NPC).
	eq(s.winner, N, "tiebreak")


func test_side_that_must_draw_from_empty_deck_loses() -> void:
	var a := card(5)
	var b := card(3)
	var s := duel_with([a, card(4)], [b, card(4)], [], filler(2))
	DuelRules.play(s, a.uid, b.uid)
	check(s.is_over(), "duel over")
	eq(s.winner, N, "player decked out")
	eq(s.end_reason, "deck_out")


func test_npc_deck_out_loses() -> void:
	var a := card(5)
	var b := card(3)
	var s := duel_with([a, card(4)], [b, card(4)], filler(2), [])
	DuelRules.play(s, a.uid, b.uid)
	eq(s.winner, P, "npc decked out")


func test_both_deck_out_goes_to_points() -> void:
	var a := card(5)
	var b := card(3)
	var s := duel_with([a, card(4)], [b, card(4)], [], [])
	DuelRules.play(s, a.uid, b.uid)
	eq(s.winner, P, "player has more points")
	eq(s.end_reason, "both_deck_out")


func test_forced_opponent_draw_can_deck_them() -> void:
	var l := card(1, lose_ability([{"type": "draw", "who": "opponent", "n": 3}]))
	var w := card(5)
	var s := duel_with([l, card(2)], [w, card(2)], filler(5), filler(1))
	DuelRules.play(s, l.uid, w.uid)
	eq(s.winner, P, "opponent forced to overdraw")


func test_own_draw_is_optional() -> void:
	var l := card(1, lose_ability([{"type": "draw", "who": "self", "n": 3}]))
	var w := card(5)
	var s := duel_with([l, card(2)], [w, card(2)], filler(1), filler(5))
	DuelRules.play(s, l.uid, w.uid)
	# Player drew their last card via ability, then must draw at end of skirmish -> loses.
	eq(s.winner, N, "end-of-skirmish draw from empty deck still loses")
	var s2 := duel_with([card(1, lose_ability([{"type": "draw", "who": "self", "n": 3}])), card(2)], [card(5), card(2)], filler(3), filler(5))
	DuelRules.play(s2, s2.hands[P][0].uid, s2.hands[N][0].uid)
	check(not s2.is_over() or s2.winner == N, "optional draw does not crash")


func test_inverted_skirmish_low_wins() -> void:
	var a := card(2, [{"trigger": "on_reveal", "effects": [{"type": "invert", "at": "this"}]}])
	var b := card(8)
	var s := duel_with([a], [b], filler(2), filler(2))
	DuelRules.play(s, a.uid, b.uid)
	eq(DuelRules.result_of(s, s.skirmishes[0]), P, "low wins when inverted")


func test_inverted_duel() -> void:
	var a := card(2)
	var b := card(8)
	var s := duel_with([a], [b], filler(2), filler(2))
	s.inverted_duel = true
	DuelRules.play(s, a.uid, b.uid)
	eq(DuelRules.result_of(s, s.skirmishes[0]), P)


func test_win_ties() -> void:
	var a := card(5)
	var b := card(5)
	var s := duel_with([a], [b], filler(2), filler(2))
	s.win_ties[P] = true
	DuelRules.play(s, a.uid, b.uid)
	eq(DuelRules.result_of(s, s.skirmishes[0]), P)


func test_delayed_effect_hits_next_skirmish() -> void:
	var l := card(1, lose_ability([{"type": "modify_power", "at": "next", "side": "self", "amount": 5}]))
	var nxt := card(4)
	var s := duel_with([l, nxt], [card(6), card(7)], filler(3), filler(3))
	DuelRules.play(s, l.uid, s.hands[N][0].uid)
	DuelRules.play(s, nxt.uid, s.hands[N][0].uid)
	eq(DuelRules.effective_power(s.skirmishes[1], P), 9, "4 + 5")
	eq(DuelRules.result_of(s, s.skirmishes[1]), P)


func test_negate_next_cancels_ability() -> void:
	var p1 := card(1, lose_ability([{"type": "negate_next"}]))
	var n1 := card(9)
	var p2 := card(9)
	var n2 := card(1, lose_ability([{"type": "draw", "who": "self", "n": 2}]))
	var s := duel_with([p1, p2], [n1, n2], filler(4), filler(4))
	DuelRules.play(s, p1.uid, n1.uid)
	DuelRules.play(s, p2.uid, n2.uid)
	eq(s.hands[N].size(), 2, "npc ability negated: started 2, played 2, drew 1+1")


func test_hand_power_carries_into_play() -> void:
	var l := card(1, lose_ability([{"type": "hand_power", "who": "self", "amount": 2}]))
	var other := card(4)
	var s := duel_with([l, other], [card(9), card(5)], filler(3), filler(3))
	DuelRules.play(s, l.uid, s.hands[N][0].uid)
	DuelRules.play(s, other.uid, s.hands[N][0].uid)
	eq(DuelRules.effective_power(s.skirmishes[1], P), 6)
	eq(DuelRules.result_of(s, s.skirmishes[1]), P)


func test_best_target_picks_flippable_skirmish() -> void:
	var p1 := card(5)
	var n1 := card(6)
	var p2 := card(1, lose_ability([{"type": "modify_power", "at": "best", "side": "self", "amount": 2}]))
	var n2 := card(9)
	var s := duel_with([p1, p2], [n1, n2], filler(3), filler(3))
	DuelRules.play(s, p1.uid, n1.uid)
	DuelRules.play(s, p2.uid, n2.uid)
	# +2 can't save skirmish 2 (1 vs 9) but flips skirmish 1 (5 vs 6 -> 7 vs 6).
	eq(s.skirmishes[0].mods[P], 2, "buff went to skirmish 1")
	eq(DuelRules.scores(s), [1, 1])


func test_copy_opponent() -> void:
	var p := card(1, lose_ability([{"type": "copy_opponent"}]))
	var n := card(9, lose_ability([{"type": "draw", "who": "self", "n": 2}]))
	var s := duel_with([p], [n], filler(5), filler(5))
	DuelRules.play(s, p.uid, n.uid)
	eq(s.hands[P].size(), 3, "copied draw 2, plus end draw")


func test_set_result_forces_outcome() -> void:
	var p := card(1, lose_ability([{"type": "set_result", "at": "this", "result": "tie"}]))
	var n := card(9)
	var s := duel_with([p], [n], filler(2), filler(2))
	DuelRules.play(s, p.uid, n.uid)
	eq(DuelRules.result_of(s, s.skirmishes[0]), DuelState.TIE)


func test_mill_and_discard() -> void:
	var p := card(1, lose_ability([{"type": "mill", "who": "opponent", "n": 2}, {"type": "discard", "who": "opponent", "n": -1}]))
	var n := card(9)
	var s := duel_with([p], [n, card(3), card(3)], filler(3), filler(4))
	DuelRules.play(s, p.uid, n.uid)
	eq(s.decks[N].size(), 1, "milled 2, drew 1")
	eq(s.hands[N].size(), 1, "discarded hand, then drew")
	eq(s.discards[N].size(), 4)


func test_clone_is_independent() -> void:
	var a := card(5)
	var b := card(3)
	var s := duel_with([a, card(2)], [b, card(2)], filler(3), filler(3))
	var c := s.clone()
	DuelRules.play(c, a.uid, b.uid)
	eq(s.skirmishes.size(), 0, "original untouched")
	eq(s.hands[P].size(), 2)
	eq(c.skirmishes.size(), 1)


func test_create_deals_hands() -> void:
	var s := DuelRules.create(filler(10), filler(10), RngUtil.make(5), {"player_hand_bonus": 1, "npc_hand_bonus": -1})
	eq(s.hands[P].size(), 6)
	eq(s.hands[N].size(), 4)
	eq(s.decks[P].size(), 4)
	eq(s.threshold, 3)
