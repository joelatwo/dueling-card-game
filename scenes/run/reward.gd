extends Control
## Post-duel rewards: choose 1 card (or skip). Relics were already granted.

var taken := false


func _ready() -> void:
	UI.background(self, Color(0.32, 0.3, 0.4))
	var run := Game.run
	RunHeader.create(self, "Spoils")
	var rewards: Dictionary = Game.pending.get("rewards", {"cards": [], "relic": ""})
	var v := UI.vbox(24)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.center(self, v)
	v.add_child(UI.label("Victory!", 56, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var relic := str(rewards.get("relic", ""))
	if relic != "":
		var rp := UI.panel(UI.PANEL_LIGHT, UI.GOLD)
		var rh := UI.hbox(14)
		rp.add_child(rh)
		rh.add_child(UI.icon(str(GameData.relic(relic).get("icon", "")), 64))
		var rv := UI.vbox(2)
		rh.add_child(rv)
		rv.add_child(UI.label("Relic found: %s" % str(GameData.relic(relic).get("name", relic)), 26, UI.GOLD))
		rv.add_child(UI.label(str(GameData.relic(relic).get("text", "")), 20))
		var rc := CenterContainer.new()
		rc.add_child(rp)
		v.add_child(rc)
	if run.deck_full():
		v.add_child(UI.label("Your deck is full (%d). Remove cards at shops or events." % run.max_deck(), 22, UI.BAD, HORIZONTAL_ALIGNMENT_CENTER))
	else:
		v.add_child(UI.label("Choose a card to add to your deck", 28, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var row := UI.hbox(30)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var views := []
	for id in rewards.get("cards", []):
		var c := CardInstance.make(GameData.card(str(id)), -1)
		var cv := CardView.create(c, {"selectable": not run.deck_full()})
		cv.pressed.connect(func(_view): _take(str(id)))
		row.add_child(cv)
		views.append(cv)
	_reveal(views)
	var skip := UI.button("Skip", _done, 26, Vector2(260, 60))
	var sc := CenterContainer.new()
	sc.add_child(skip)
	v.add_child(sc)
	if Game.autopilot:
		await Game.autopilot_wait()
		var cards: Array = rewards.get("cards", [])
		if not cards.is_empty() and not run.deck_full():
			_take(str(cards[0]))
		else:
			_done()


func _take(id: String) -> void:
	if taken:
		return
	taken = true
	var c := Game.run.add_card(id)
	Game.mark_seen_cards([c])
	_done()


func _done() -> void:
	Game.finish_node()


## Booster-style reveal: cards flip in one after another.
func _reveal(views: Array) -> void:
	for cv in views:
		cv.scale = Vector2(0, 1)
	await get_tree().process_frame
	for cv in views:
		if not is_inside_tree() or not is_instance_valid(cv):
			return
		cv.pivot_offset = cv.size / 2
		var tw := create_tween()
		tw.tween_property(cv, "scale", Vector2(1.08, 1.08), 0.18)
		tw.tween_property(cv, "scale", Vector2.ONE, 0.08)
		Audio.play("ability")
		await get_tree().create_timer(0.22).timeout
