extends Control
## Rest site: recover hearts or upgrade a card.

var busy := false


func _ready() -> void:
	UI.background(self, Color(0.42, 0.3, 0.22))
	var run := Game.run
	RunHeader.create(self, "A Quiet Campfire")
	var v := UI.vbox(26)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.center(self, v)
	var ic := CenterContainer.new()
	ic.add_child(UI.icon("tile_0115", 128))
	v.add_child(ic)
	v.add_child(UI.label("The fire crackles. Time feels slower here.", 30, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var row := UI.hbox(40)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var heal_n := RunLogic.rest_heal_amount(run)
	var heal := UI.button("Recover\n(+%d heart%s)" % [heal_n, "" if heal_n == 1 else "s"], _recover, 28, Vector2(380, 160))
	heal.disabled = run.hearts >= run.max_hearts
	row.add_child(heal)
	var up := UI.button("Reflect\n(upgrade a card)", _reflect, 28, Vector2(380, 160))
	up.disabled = run.upgradable().is_empty()
	row.add_child(up)
	var leave := UI.button("Move on", Game.finish_node, 24, Vector2(260, 60))
	var lc := CenterContainer.new()
	lc.add_child(leave)
	v.add_child(lc)
	if Game.autopilot:
		await Game.autopilot_wait()
		if not heal.disabled:
			_recover()
		elif not up.disabled:
			_reflect()
		else:
			Game.finish_node()


func _recover() -> void:
	if busy:
		return
	busy = true
	Game.run.heal(RunLogic.rest_heal_amount(Game.run))
	Game.finish_node()


func _reflect() -> void:
	if busy:
		return
	busy = true
	var c: CardInstance = await DeckPicker.pick(self, Game.run.upgradable(), "Upgrade which card?")
	if c == null:
		busy = false
		return
	Game.run.upgrade_card(c.uid)
	Game.finish_node()
