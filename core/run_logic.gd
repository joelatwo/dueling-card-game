class_name RunLogic
extends RefCounted
## Run-level rules: regions, rooms, enemy decks, rewards, the Blitz-style shop,
## and event outcomes. Pure functions over RunState (no scenes).

const ENEMY_UID_START := 100000
const ASCENSION_TEXT := [
	"Standard run.",
	"Ascension 1: enemies bring 2 extra upgraded cards.",
	"Ascension 2: elites, leaders and the final boss start with 1 extra card in hand.",
	"Ascension 3: shops give 1 fewer free pick.",
	"Ascension 4: you start with 1 fewer max heart.",
	"Ascension 5: every trainer plays tactically.",
]


# --- Regions & rooms ---------------------------------------------------------

static func enter_region(run: RunState, region_id: String) -> void:
	var region := GameData.region(region_id)
	run.region_id = region_id
	run.map = HallGenerator.generate(run.rng, region, run.fought)
	for n in run.map["nodes"]:
		if n.has("trainer") and str(n["type"]) != "leader":
			run.fought.append(str(n["trainer"]))
	run.current_node = -1
	run.visited = []


## NPCs in the hall that still have something to offer.
static func available_nodes(run: RunState) -> Array:
	return HallGenerator.available(run.map, run.visited)


static func node(run: RunState, id: int) -> Dictionary:
	return HallGenerator.node_by_id(run.map, id)


## Marks a room as done and moves the player onto it. Returns "map", "world" or "final".
static func complete_node(run: RunState, id: int) -> String:
	var n := node(run, id)
	run.current_node = id
	if not run.visited.has(id):
		run.visited.append(id)
	if str(n.get("type", "")) == "leader":
		if not run.regions_cleared.has(run.region_id):
			run.regions_cleared.append(run.region_id)
		run.region_id = ""
		run.map = {}
		run.current_node = -1
		run.visited = []
		return "final" if run.all_regions_cleared() else "world"
	return "map"


static func trainer_for_node(run: RunState, n: Dictionary) -> String:
	if n.has("trainer"):
		return str(n["trainer"])
	var region := GameData.region(run.region_id)
	var t := str(n.get("type", "trainer"))
	if t == "leader":
		return str(region.get("leader", ""))
	var pool: Array = region.get("elites" if t == "elite" else "trainers", [])
	var fresh := pool.filter(func(id): return not run.fought.has(id))
	var id = RngUtil.pick(fresh if not fresh.is_empty() else pool, run.rng)
	if id == null:
		return ""
	run.fought.append(str(id))
	return str(id)


# --- Duels -------------------------------------------------------------------

static func build_enemy_deck(run: RunState, trainer: Dictionary) -> Array:
	var ids: Array = trainer.get("deck", []).duplicate()
	var size := int(trainer.get("deck_size", ids.size()))
	var region := str(trainer.get("region", "neutral"))
	# Regular trainers fill their decks with commons only; elites and up also draw uncommons.
	var rarities := ["common"] if str(trainer.get("kind", "trainer")) == "trainer" else ["common", "uncommon"]
	var pool := GameData.cards_where([region, "neutral"], rarities)
	while ids.size() < size and not pool.is_empty():
		ids.append(RngUtil.pick(pool, run.rng))
	var cards := []
	for i in ids.size():
		cards.append(CardInstance.make(GameData.card(str(ids[i])), ENEMY_UID_START + i))
	var n_up := enemy_upgrades(run, str(trainer.get("kind", "trainer")))
	for c in RngUtil.sample(cards, n_up, run.rng):
		c.upgraded = true
	return cards


static func enemy_upgrades(run: RunState, kind: String) -> int:
	var n := run.regions_cleared.size() * 2
	match kind:
		"leader": n += 1
		"boss": n += 3
	if run.ascension >= 1:
		n += 2
	return n


static func ai_profile(run: RunState, trainer: Dictionary) -> String:
	var p := str(trainer.get("ai", "greedy"))
	if run.ascension >= 5 and p == "greedy":
		return "tactical"
	return p


static func duel_options(run: RunState, trainer: Dictionary) -> Dictionary:
	var opts: Dictionary = trainer.get("duel", {}).duplicate()
	var kind := str(trainer.get("kind", "trainer"))
	opts["player_hand_bonus"] = run.relic_total("hand_bonus")
	opts["player_first_bonus"] = run.relic_total("first_bonus")
	opts["player_win_ties"] = run.relic_flag("win_ties")
	var npc_bonus := int(opts.get("npc_hand_bonus", 0)) - run.relic_total("enemy_hand_minus")
	if run.ascension >= 2 and kind != "trainer":
		npc_bonus += 1
	opts["npc_hand_bonus"] = npc_bonus
	return opts


static func create_duel(run: RunState, trainer: Dictionary) -> DuelState:
	var duel_rng := RngUtil.make(run.rng.randi())
	return DuelRules.create(run.deck, build_enemy_deck(run, trainer), duel_rng, duel_options(run, trainer))


# --- Rewards -----------------------------------------------------------------

static func reward_pool_regions(run: RunState) -> Array:
	if run.region_id != "":
		return [run.region_id, "neutral"]
	return []  # final boss: everything


static func roll_rarity(run: RunState, kind: String) -> String:
	match kind:
		"leader", "boss":
			return "rare"
		"elite":
			return str(RngUtil.weighted({"common": 30.0, "uncommon": 45.0, "rare": 25.0}, run.rng))
	return str(RngUtil.weighted({"common": 60.0, "uncommon": 30.0, "rare": 10.0}, run.rng))


## Distinct card ids to choose from.
static func card_choices(run: RunState, kind: String, count: int = -1) -> Array:
	if count < 0:
		count = run.reward_choices()
	var regions := reward_pool_regions(run)
	var out := []
	var guard := 0
	while out.size() < count and guard < 200:
		guard += 1
		var rarity := roll_rarity(run, kind)
		var pool := GameData.cards_where(regions, [rarity]).filter(func(id): return not out.has(id))
		if pool.is_empty():
			pool = GameData.cards_where(regions, ["common", "uncommon", "rare"]).filter(func(id): return not out.has(id))
		if pool.is_empty():
			break
		out.append(str(RngUtil.pick(pool, run.rng)))
	return out


static func random_relic(run: RunState) -> String:
	var pool := GameData.relic_order.filter(func(id): return not run.relics.has(id))
	var id = RngUtil.pick(pool, run.rng)
	return "" if id == null else str(id)


static func duel_rewards(run: RunState, kind: String) -> Dictionary:
	var rewards := {"cards": card_choices(run, kind), "relic": ""}
	if kind == "elite" or kind == "leader":
		rewards["relic"] = random_relic(run)
	return rewards


# --- Shop (Blitz-style: no currency, N free picks) ---------------------------

static func generate_shop(run: RunState) -> Dictionary:
	var offers := []
	for id in card_choices(run, "elite", 3):
		offers.append({"kind": "card", "id": id, "taken": false})
	var relic := random_relic(run)
	if relic != "":
		offers.append({"kind": "relic", "id": relic, "taken": false})
	offers.append({"kind": "remove", "taken": false})
	offers.append({"kind": "upgrade", "taken": false})
	offers.append({"kind": "heal", "taken": false})
	return {"offers": offers, "picks": run.shop_picks()}


static func offer_available(run: RunState, offer: Dictionary) -> bool:
	if bool(offer.get("taken", false)):
		return false
	match str(offer.get("kind")):
		"card": return not run.deck_full()
		"remove": return run.can_remove()
		"upgrade": return not run.upgradable().is_empty()
		"heal": return run.hearts < run.max_hearts
	return true


# --- Rest ------------------------------------------------------------------

static func rest_heal_amount(run: RunState) -> int:
	return 1 + run.relic_total("rest_heal")


# --- Events ----------------------------------------------------------------

static func pick_event(run: RunState) -> String:
	var pool := GameData.event_order.filter(func(id): return not run.seen_events.has(id))
	if pool.is_empty():
		pool = GameData.event_order.duplicate()
	var id = RngUtil.pick(pool, run.rng)
	if id == null:
		return ""
	run.seen_events.append(str(id))
	return str(id)


static func choice_available(run: RunState, choice: Dictionary) -> bool:
	var req: Dictionary = choice.get("requires", {})
	if req.has("hearts_gt") and run.hearts <= int(req["hearts_gt"]):
		return false
	if bool(req.get("can_remove", false)) and not run.can_remove():
		return false
	if bool(req.get("upgradable", false)) and run.upgradable().is_empty():
		return false
	if bool(req.get("deck_space", false)) and run.deck_full():
		return false
	return true


static func op_needs_card_choice(op: Dictionary) -> bool:
	return ["remove_choose", "upgrade_choose"].has(str(op.get("type")))


## Gambles resolve into one of their branches.
static func expand_op(run: RunState, op: Dictionary) -> Array:
	if str(op.get("type")) == "gamble":
		var won := run.rng.randf() < float(op.get("chance", 0.5))
		var branch: Array = op.get("win" if won else "lose", [])
		var out := [{"type": "message", "text": str(op.get("win_text" if won else "lose_text", "Fate decides..."))}]
		for sub in branch:
			out.append_array(expand_op(run, sub))
		return out
	return [op]


## Applies a single (non-gamble) op. `chosen_uid` is required for *_choose ops.
## Returns a line of text describing what happened.
static func apply_op(run: RunState, op: Dictionary, chosen_uid: int = -1) -> String:
	var n := int(op.get("n", 1))
	match str(op.get("type")):
		"message":
			return str(op.get("text", ""))
		"heal":
			var before := run.hearts
			run.heal(n)
			return "You recover %d heart(s)." % (run.hearts - before)
		"damage":
			run.damage(n)
			return "You lose %d heart(s)." % n
		"max_hearts":
			run.max_hearts += n
			run.heal(n)
			return "Your max hearts increase by %d." % n
		"add_card":
			if run.deck_full():
				return "Your deck is full; the card fades away."
			var id := str(op.get("id", ""))
			if id == "":
				var pool := GameData.cards_where(reward_pool_regions(run), [str(op.get("rarity", "uncommon"))])
				id = str(RngUtil.pick(pool, run.rng))
			var c := run.add_card(id)
			return "%s joins your deck." % c.display_name()
		"remove_choose":
			var c := run.find_card(chosen_uid)
			if c == null:
				return ""
			run.remove_card(chosen_uid)
			return "%s is removed from your deck." % c.display_name()
		"upgrade_choose":
			var c := run.find_card(chosen_uid)
			if c == null:
				return ""
			run.upgrade_card(chosen_uid)
			return "%s is upgraded." % c.display_name()
		"upgrade_random":
			var picked := RngUtil.sample(run.upgradable(), n, run.rng)
			for c in picked:
				c.upgraded = true
			var names := []
			for c in picked:
				names.append(c.display_name())
			return "Upgraded: %s." % (", ".join(names) if not names.is_empty() else "nothing")
		"relic":
			var id := random_relic(run)
			if id == "":
				return "Nothing more to find."
			run.add_relic(id)
			return "You gain the relic %s." % str(GameData.relic(id).get("name", id))
		"nothing":
			return str(op.get("text", "Nothing happens."))
	push_error("RunLogic: unknown event op %s" % str(op.get("type")))
	return ""
