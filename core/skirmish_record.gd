class_name SkirmishRecord
extends RefCounted
## One skirmish in the duel's history. Results are never stored as points:
## DuelRules.result_of() derives them from cards + mods + flags every time.

var index: int = 0
var cards := [null, null]   # CardInstance per side (DuelState.PLAYER / NPC)
var mods := [0, 0]          # power modifiers applied by abilities
var forced: int = -2        # DuelState.NONE, or a forced result (PLAYER / NPC / TIE)
var inverted := false       # lower power wins
var initial_result: int = -2  # result at the moment it was first resolved (for UI)


func clone() -> SkirmishRecord:
	var s := SkirmishRecord.new()
	s.index = index
	s.cards = cards.duplicate()
	s.mods = mods.duplicate()
	s.forced = forced
	s.inverted = inverted
	s.initial_result = initial_result
	return s
