class_name DuelState
extends RefCounted
## Complete, pure-data state of one duel. Mutated only by DuelRules / EffectResolver.

const PLAYER := 0
const NPC := 1
const TIE := -1
const NONE := -2

var decks := [[], []]      # Array[CardInstance] per side; the top of the deck is the back
var hands := [[], []]
var discards := [[], []]
var skirmishes := []       # Array[SkirmishRecord]
var threshold := 3         # points needed to win
var win_ties := [false, false]
var negate_next := [0, 0]  # abilities of that side still to be cancelled
var hand_mods := {}        # card uid -> int, carried into the skirmish when played
var delayed := []          # [{due:int, owner:int, effects:Array, source:String}]
var inverted_duel := false # every new skirmish starts inverted
var first_skirmish_bonus := [0, 0]
var winner: int = NONE
var end_reason := ""
var log := []              # [{type, side, text, skirmish}] for the view; empty when simulating
var simulating := false
var rng: RandomNumberGenerator


func clone() -> DuelState:
	var s := DuelState.new()
	s.decks = [decks[0].duplicate(), decks[1].duplicate()]
	s.hands = [hands[0].duplicate(), hands[1].duplicate()]
	s.discards = [discards[0].duplicate(), discards[1].duplicate()]
	for sk in skirmishes:
		s.skirmishes.append(sk.clone())
	s.threshold = threshold
	s.win_ties = win_ties.duplicate()
	s.negate_next = negate_next.duplicate()
	s.hand_mods = hand_mods.duplicate()
	s.delayed = delayed.duplicate(true)
	s.inverted_duel = inverted_duel
	s.first_skirmish_bonus = first_skirmish_bonus.duplicate()
	s.winner = winner
	s.end_reason = end_reason
	s.simulating = true
	s.rng = RngUtil.copy(rng)
	return s


func add_log(type: String, side: int, text: String, skirmish: int = -1) -> void:
	if simulating:
		return
	log.append({"type": type, "side": side, "text": text, "skirmish": skirmish})


func is_over() -> bool:
	return winner != NONE


static func other(side: int) -> int:
	return 1 - side


static func side_name(side: int) -> String:
	return "You" if side == PLAYER else "Opponent"
