extends Control
## Blitz-style shop: no currency. Take a limited number of free picks from the spread.

var shop: Dictionary
var picks_left := 0
var grid: HBoxContainer
var picks_label: Label
var busy := false


func _ready() -> void:
	UI.background(self, Color(0.36, 0.32, 0.28))
	shop = Game.pending.get("shop", {"offers": [], "picks": 0})
	picks_left = int(shop.get("picks", 3))
	_render()
	if Game.autopilot:
		_autoplay()


func _render() -> void:
	for ch in get_children():
		ch.queue_free()
	UI.background(self, Color(0.36, 0.32, 0.28))
	RunHeader.create(self, "The Wandering Merchant")
	var top := UI.hbox(20)
	UI.place(top, Vector2(80, 110), Vector2(1760, 120))
	add_child(top)
	top.add_child(UI.icon("tile_0089", 96))
	var tv := UI.vbox(6)
	top.add_child(tv)
	tv.add_child(UI.label("\"No coin needed, friend. Take what calls to you.\"", 28, UI.GOLD))
	picks_label = UI.label("Free picks left: %d" % picks_left, 30, UI.TEXT)
	tv.add_child(picks_label)

	grid = UI.hbox(22)
	UI.place(grid, Vector2(80, 270), Vector2(1760, 600))
	add_child(grid)
	var offers: Array = shop["offers"]
	for i in offers.size():
		grid.add_child(_offer_view(i, offers[i]))

	var leave := UI.button("Leave shop", Game.finish_node, 28, Vector2(320, 70))
	UI.place(leave, Vector2(1520, 960))
	add_child(leave)


func _offer_view(i: int, o: Dictionary) -> Control:
	var run := Game.run
	var avail := picks_left > 0 and RunLogic.offer_available(run, o)
	var v := UI.vbox(10)
	match str(o["kind"]):
		"card":
			var c := CardInstance.make(GameData.card(str(o["id"])), -1)
			var cv := CardView.create(c, {"selectable": avail, "dimmed": not avail})
			cv.pressed.connect(func(_view): _take(i))
			v.add_child(cv)
			v.add_child(UI.label("Card", 18, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
		_:
			var info := _service_info(o)
			var b := Button.new()
			b.custom_minimum_size = Vector2(180, 252)
			b.icon = UI.tex(info[0])
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			b.text = info[1]
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.add_theme_font_size_override("font_size", 18)
			b.disabled = not avail
			b.tooltip_text = info[2]
			b.pressed.connect(func(): _take(i))
			v.add_child(b)
			v.add_child(UI.wrap_label(info[2], 15, UI.MUTED, 180))
	if bool(o.get("taken", false)):
		v.add_child(UI.label("TAKEN", 20, UI.GOOD, HORIZONTAL_ALIGNMENT_CENTER))
	return v


func _service_info(o: Dictionary) -> Array:
	match str(o["kind"]):
		"relic":
			var r := GameData.relic(str(o["id"]))
			return [str(r.get("icon", "")), str(r.get("name", "")), str(r.get("text", ""))]
		"remove":
			return ["tile_0119", "Remove a card", "Choose a card to remove from your deck."]
		"upgrade":
			return ["tile_0117", "Upgrade a card", "Choose a card to upgrade."]
		"heal":
			return ["tile_0115", "Mend", "Recover 1 heart."]
	return ["", "?", ""]


func _take(i: int) -> void:
	if busy or picks_left <= 0:
		return
	var o: Dictionary = shop["offers"][i]
	var run := Game.run
	if not RunLogic.offer_available(run, o):
		return
	busy = true
	var ok := true
	match str(o["kind"]):
		"card":
			var c := run.add_card(str(o["id"]))
			Game.mark_seen_cards([c])
		"relic":
			run.add_relic(str(o["id"]))
		"heal":
			run.heal(1)
		"remove":
			var c2: CardInstance = await DeckPicker.pick(self, run.deck, "Remove which card?")
			if c2 == null:
				ok = false
			else:
				run.remove_card(c2.uid)
		"upgrade":
			var c3: CardInstance = await DeckPicker.pick(self, run.upgradable(), "Upgrade which card?")
			if c3 == null:
				ok = false
			else:
				run.upgrade_card(c3.uid)
	if ok:
		o["taken"] = true
		picks_left -= 1
		Audio.play("ability")
		Game.save_run()
	busy = false
	_render()


func _autoplay() -> void:
	await Game.autopilot_wait()
	var offers: Array = shop["offers"]
	for i in offers.size():
		if picks_left <= 0:
			break
		if RunLogic.offer_available(Game.run, offers[i]):
			await _take(i)
	Game.finish_node()
