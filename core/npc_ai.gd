class_name NpcAI
extends RefCounted
## Chooses a card for a side. The AI sees both hands (open information) but never
## the opponent's face-down choice: it evaluates each of its cards against every
## card the opponent could play.
##
## Profiles:
##   random    uniform random card
##   greedy    best average outcome, with a little noise (regular trainers)
##   tactical  best average outcome, no noise (elites)
##   cautious  blends average and worst case (leaders, final boss)


static func choose(s: DuelState, side: int, profile: String, rng: RandomNumberGenerator) -> int:
	var hand: Array = s.hands[side]
	if hand.is_empty():
		return -1
	if profile == "random" or hand.size() == 1:
		return hand[rng.randi_range(0, hand.size() - 1)].uid
	var opp := DuelState.other(side)
	var opp_hand: Array = s.hands[opp]
	var best_uid: int = hand[0].uid
	var best_score := -INF
	for c in hand:
		var total := 0.0
		var worst := INF
		for o in opp_hand:
			var sim := s.clone()
			if side == DuelState.PLAYER:
				DuelRules.play(sim, c.uid, o.uid)
			else:
				DuelRules.play(sim, o.uid, c.uid)
			var v := DuelRules.evaluate(sim, side)
			total += v
			worst = min(worst, v)
		var avg: float = total / float(maxi(1, opp_hand.size()))
		var score: float = avg
		match profile:
			"cautious":
				score = avg * 0.5 + worst * 0.5
			"greedy":
				score = avg + rng.randf_range(-1.5, 1.5)
		if score > best_score:
			best_score = score
			best_uid = c.uid
	return best_uid
