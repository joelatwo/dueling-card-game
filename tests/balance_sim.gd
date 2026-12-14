extends SceneTree
## Balance report: the starter deck (played by the tactical AI) against every trainer.
##   godot --headless --path . --script res://tests/balance_sim.gd -- [duels_per_trainer] [regions_cleared] [progress]


func _init() -> void:
	GameData.ensure_loaded()
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 40
	var cleared := int(args[1]) if args.size() > 1 else 0
	var progress := args.size() > 2 and args[2] == "progress"
	var ends := {}
	var by_kind := {}
	for tid in GameData.trainers:
		var t := GameData.trainer(tid)
		var wins := 0
		var skirmishes := 0
		for i in n:
			var run := RunState.create(1000 + i)
			for k in cleared:
				run.regions_cleared.append(GameData.region_order[k])
			run.region_id = str(t.get("region"))
			# Model a realistic deck for this point in a region: earlier rooms added cards/upgrades.
			var extra: int = {"trainer": 1, "elite": 3, "leader": 5, "boss": 12}.get(str(t.get("kind")), 0)
			var ups: int = {"trainer": 0, "elite": 1, "leader": 2, "boss": 5}.get(str(t.get("kind")), 0)
			if progress:
				var pool := GameData.cards_where([run.region_id, "neutral"] if run.region_id != "boss" else [], ["common", "uncommon", "rare"])
				for k in extra:
					run.add_card(str(RngUtil.pick(pool, run.rng)))
				for c in RngUtil.sample(run.deck, ups, run.rng):
					c.upgraded = true
			var s := RunLogic.create_duel(run, t)
			var ai := RngUtil.make(i * 7 + 1)
			while not s.is_over():
				var pu := NpcAI.choose(s, DuelState.PLAYER, "tactical", ai)
				var nu := NpcAI.choose(s, DuelState.NPC, RunLogic.ai_profile(run, t), ai)
				DuelRules.play(s, pu, nu)
			if s.winner == DuelState.PLAYER:
				wins += 1
			skirmishes += s.skirmishes.size()
			ends[s.end_reason] = int(ends.get(s.end_reason, 0)) + 1
		var kind := str(t.get("kind"))
		if not by_kind.has(kind):
			by_kind[kind] = [0, 0]
		by_kind[kind][0] += wins
		by_kind[kind][1] += n
		print("%-16s %-8s player win %3d%%   avg skirmishes %.1f" % [tid, kind, wins * 100 / n, float(skirmishes) / n])
	print("")
	for k in by_kind:
		print("%-8s player win %d%%" % [k, by_kind[k][0] * 100 / by_kind[k][1]])
	print("end reasons: ", ends)
	quit()
