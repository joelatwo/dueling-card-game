extends TestCase
## Data validation, map generation, run logic and AI smoke tests.


func _validate_effects(effects: Array, where: String) -> void:
	for e in effects:
		var t := str(e.get("type", ""))
		check(EffectResolver.KNOWN_TYPES.has(t), "%s: unknown effect type '%s'" % [where, t])
		if e.has("at"):
			check(EffectResolver.KNOWN_TARGETS.has(str(e["at"])), "%s: unknown target '%s'" % [where, str(e["at"])])
		if t == "delayed":
			_validate_effects(e.get("effects", []), where + " (delayed)")


func _validate_abilities(abilities: Array, where: String) -> void:
	for ab in abilities:
		check(CardText.TRIGGER_PREFIX.has(str(ab.get("trigger", "on_lose"))), "%s: bad trigger" % where)
		var cond := str(ab.get("condition", ""))
		check(cond == "" or CardText.CONDITION_TEXT.has(cond), "%s: bad condition %s" % [where, cond])
		_validate_effects(ab.get("effects", []), where)


func test_all_cards_are_valid() -> void:
	GameData.ensure_loaded()
	check(GameData.cards.size() >= 60, "expected a full card pool, got %d" % GameData.cards.size())
	for id in GameData.card_order:
		var c: CardDef = GameData.cards[id]
		_validate_abilities(c.abilities, id)
		if c.upgrade.has("abilities"):
			_validate_abilities(c.upgrade["abilities"], id + "+")
		var inst := CardInstance.make(c, 1)
		check(not inst.text().contains("unknown"), "%s text: %s" % [id, inst.text()])
		check(ResourceLoader.exists("res://assets/%s.png" % c.art), "%s: missing art %s" % [id, c.art])


func test_starter_deck_and_trainers_reference_real_cards() -> void:
	GameData.ensure_loaded()
	eq(GameData.config.get("starter_deck", []).size(), 10, "starter deck size")
	for id in GameData.config.get("starter_deck", []):
		check(GameData.cards.has(id), "starter card %s" % id)
	for tid in GameData.trainers:
		var t: Dictionary = GameData.trainers[tid]
		for id in t.get("deck", []):
			check(GameData.cards.has(id), "%s deck card %s" % [tid, id])
		check(int(t.get("deck_size", 0)) >= t.get("deck", []).size(), "%s deck_size" % tid)
		check(ResourceLoader.exists("res://assets/%s.png" % str(t.get("portrait"))), "%s portrait" % tid)
	for rid in GameData.region_order:
		var r := GameData.region(rid)
		for tid in r["trainers"] + r["elites"] + [r["leader"]]:
			check(GameData.trainers.has(tid), "region %s trainer %s" % [rid, tid])
	check(GameData.trainers.has(str(GameData.config.get("final_boss"))), "final boss exists")


func test_events_and_relics_valid() -> void:
	GameData.ensure_loaded()
	check(GameData.relic_order.size() >= 8, "relics")
	check(GameData.event_order.size() >= 5, "events")
	var known := ["message", "heal", "damage", "max_hearts", "add_card", "remove_choose", "upgrade_choose", "upgrade_random", "relic", "nothing", "gamble"]
	for eid in GameData.event_order:
		for ch in GameData.event(eid).get("choices", []):
			for op in ch.get("ops", []):
				check(known.has(str(op.get("type"))), "%s op %s" % [eid, str(op.get("type"))])


func test_map_structure() -> void:
	for seed_value in 30:
		var m := MapGenerator.generate(RngUtil.make(seed_value), 8)
		var nodes: Array = m["nodes"]
		var leaders := nodes.filter(func(n): return n["type"] == "leader")
		eq(leaders.size(), 1, "one leader")
		eq(int(leaders[0]["floor"]), 7, "leader on top")
		# Every node is reachable from floor 0 and every non-leader node has an exit.
		var reach := {}
		var frontier := MapGenerator.available(m, -1)
		while not frontier.is_empty():
			var id: int = frontier.pop_back()
			if reach.has(id):
				continue
			reach[id] = true
			frontier.append_array(MapGenerator.available(m, id))
		eq(reach.size(), nodes.size(), "all nodes reachable (seed %d)" % seed_value)
		for n in nodes:
			if n["type"] != "leader":
				check(not n["next"].is_empty(), "node %d has an exit" % n["id"])
			if int(n["floor"]) == 0:
				eq(n["type"], "trainer", "floor 0 trainers")
		check(nodes.any(func(n): return n["type"] == "shop"), "has shop (seed %d)" % seed_value)
		check(nodes.any(func(n): return n["type"] == "elite"), "has elite (seed %d)" % seed_value)


func test_map_is_deterministic() -> void:
	eq(JSON.stringify(MapGenerator.generate(RngUtil.make(42))), JSON.stringify(MapGenerator.generate(RngUtil.make(42))))


func test_run_roundtrip() -> void:
	var r := RunState.create(1234)
	RunLogic.enter_region(r, "past")
	r.add_relic("cracked_hourglass")
	r.upgrade_card(r.deck[0].uid)
	r.hearts = 2
	var json := JSON.stringify(r.to_dict())
	var r2 := RunState.from_dict(JSON.parse_string(json))
	eq(r2.deck.size(), r.deck.size())
	eq(r2.deck[0].upgraded, true)
	eq(r2.hearts, 2)
	eq(r2.relics, ["cracked_hourglass"])
	eq(r2.region_id, "past")
	eq(r2.map["nodes"].size(), r.map["nodes"].size())
	eq(r2.rng.randi(), r.rng.randi(), "rng state restored")


func test_run_progression_through_leader() -> void:
	var r := RunState.create(7)
	RunLogic.enter_region(r, "past")
	var leader := -1
	for n in r.map["nodes"]:
		if n["type"] == "leader":
			leader = n["id"]
	eq(RunLogic.complete_node(r, leader), "world")
	eq(r.regions_cleared, ["past"])
	eq(r.region_id, "")
	r.regions_cleared = ["past", "future", "fracture"]
	RunLogic.enter_region(r, "inverted")
	for n in r.map["nodes"]:
		if n["type"] == "leader":
			leader = n["id"]
	eq(RunLogic.complete_node(r, leader), "final")


func test_shop_offers() -> void:
	var r := RunState.create(99)
	RunLogic.enter_region(r, "future")
	var shop := RunLogic.generate_shop(r)
	eq(int(shop["picks"]), 3)
	var kinds := []
	for o in shop["offers"]:
		kinds.append(o["kind"])
	eq(kinds.count("card"), 3)
	check(kinds.has("remove") and kinds.has("upgrade") and kinds.has("heal"), "service offers")
	r.add_relic("merchants_ledger")
	eq(r.shop_picks(), 4)


func test_rewards_and_relics() -> void:
	var r := RunState.create(5)
	RunLogic.enter_region(r, "fracture")
	var rw := RunLogic.duel_rewards(r, "trainer")
	eq(rw["cards"].size(), 3)
	eq(rw["relic"], "")
	var lw := RunLogic.duel_rewards(r, "leader")
	for id in lw["cards"]:
		eq(GameData.card(id).rarity, "rare", "leader reward rare")
	check(lw["relic"] != "", "leader relic")
	r.add_relic("spare_heart")
	eq(r.max_hearts, 4)
	eq(r.hearts, 4)


func test_event_ops() -> void:
	var r := RunState.create(3)
	r.hearts = 2
	RunLogic.apply_op(r, {"type": "heal", "n": 1})
	eq(r.hearts, 3)
	var before := r.deck.size()
	RunLogic.apply_op(r, {"type": "remove_choose"}, r.deck[0].uid)
	eq(r.deck.size(), before - 1)
	var ops := RunLogic.expand_op(r, {"type": "gamble", "chance": 1.0, "win": [{"type": "heal", "n": 1}], "lose": []})
	eq(ops.size(), 2, "message + heal")


func test_enemy_deck_and_duel_options() -> void:
	var r := RunState.create(11)
	RunLogic.enter_region(r, "inverted")
	var t := GameData.trainer("inverted_leader")
	var d := RunLogic.build_enemy_deck(r, t)
	eq(d.size(), int(t["deck_size"]))
	var opts := RunLogic.duel_options(r, t)
	eq(opts.get("inverted_duel"), true)
	var duel := RunLogic.create_duel(r, t)
	check(duel.inverted_duel, "inverted duel")


func test_ai_bot_duels_finish() -> void:
	# Bot-vs-bot simulation on real decks: every duel must end without errors.
	GameData.ensure_loaded()
	var r := RunState.create(2024)
	var ends := {"points": 0, "deck_out": 0, "both_deck_out": 0, "ability": 0}
	var wins := [0, 0]
	for i in 12:
		var tid: String = GameData.trainers.keys()[i % GameData.trainers.size()]
		var t := GameData.trainer(tid)
		RunLogic.enter_region(r, str(GameData.region_order[i % 4]))
		var s := RunLogic.create_duel(r, t)
		var ai_rng := RngUtil.make(i)
		var guard := 0
		while not s.is_over() and guard < 40:
			guard += 1
			var pu := NpcAI.choose(s, DuelState.PLAYER, "greedy", ai_rng)
			var nu := NpcAI.choose(s, DuelState.NPC, "tactical", ai_rng)
			DuelRules.play(s, pu, nu)
		check(s.is_over(), "duel %d ended" % i)
		ends[s.end_reason] = int(ends.get(s.end_reason, 0)) + 1
		wins[s.winner] += 1
	print("    bot duels: wins P/N = %s, end reasons = %s" % [str(wins), str(ends)])


func test_ai_takes_obvious_win() -> void:
	var s := duel_with([card(1), card(9)], [card(5), card(5)], filler(3), filler(3))
	s.threshold = 1
	var uid := NpcAI.choose(s, DuelState.NPC, "tactical", RngUtil.make(1))
	check(uid == s.hands[DuelState.NPC][0].uid or uid == s.hands[DuelState.NPC][1].uid, "legal choice")
	var s2 := duel_with([card(5), card(5)], [card(1), card(9)], filler(3), filler(3))
	s2.threshold = 1
	eq(NpcAI.choose(s2, DuelState.NPC, "tactical", RngUtil.make(1)), s2.hands[DuelState.NPC][1].uid, "plays the 9")


func test_card_text_generation() -> void:
	var t := CardText.describe_ability({"trigger": "on_lose", "effects": [{"type": "modify_power", "at": "prev", "side": "self", "amount": 3}]})
	eq(t, "Lose: Your previous card gets +3.")
	var t2 := CardText.describe_ability({"trigger": "on_win", "condition": "won_prev", "effects": [{"type": "draw", "who": "self", "n": 2}]})
	eq(t2, "Win: If you won the previous skirmish, draw 2 cards.")
