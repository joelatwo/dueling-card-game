extends Control
## Event room: text with choices. Outcomes come from data/events.json ops.

var ev: Dictionary
var body: VBoxContainer
var busy := false


func _ready() -> void:
	UI.background(self, Color(0.25, 0.3, 0.38))
	ev = GameData.event(str(Game.pending.get("event", "")))
	if ev.is_empty():
		Game.finish_node()
		return
	RunHeader.create(self, "Event")
	var p := UI.panel(Color(0.08, 0.09, 0.14, 0.94), UI.GOLD)
	UI.place(p, Vector2(260, 140), Vector2(1400, 840))
	add_child(p)
	var h := UI.hbox(30)
	p.add_child(h)
	h.add_child(UI.icon(str(ev.get("portrait", "")), 220))
	body = UI.vbox(18)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(body)
	body.add_child(UI.label(str(ev["title"]), 40, UI.GOLD))
	body.add_child(UI.wrap_label(str(ev["text"]), 24, UI.TEXT, 1050))
	var choices: Array = ev.get("choices", [])
	var first_ok := -1
	for i in choices.size():
		var ch: Dictionary = choices[i]
		var ok := RunLogic.choice_available(Game.run, ch)
		if ok and first_ok < 0:
			first_ok = i
		var b := UI.button(str(ch["label"]), func(): _choose(ch), 22, Vector2(1050, 60))
		b.disabled = not ok
		body.add_child(b)
	if Game.autopilot:
		await Game.autopilot_wait()
		if first_ok >= 0:
			await _choose(choices[first_ok])


func _choose(ch: Dictionary) -> void:
	if busy:
		return
	busy = true
	for c in body.get_children():
		if c is Button:
			c.disabled = true
	var lines := []
	var queue := []
	for op in ch.get("ops", []):
		queue.append_array(RunLogic.expand_op(Game.run, op))
	for op in queue:
		var uid := -1
		if RunLogic.op_needs_card_choice(op):
			var pool: Array = Game.run.deck if str(op["type"]) == "remove_choose" else Game.run.upgradable()
			var title := "Remove which card?" if str(op["type"]) == "remove_choose" else "Upgrade which card?"
			var c: CardInstance = await DeckPicker.pick(self, pool, title, false)
			if c == null:
				continue
			uid = c.uid
		var msg := RunLogic.apply_op(Game.run, op, uid)
		if msg != "":
			lines.append(msg)
	for l in lines:
		body.add_child(UI.wrap_label(l, 24, UI.GOOD, 1050))
	Game.save_run()
	if Game.run.is_dead():
		body.add_child(UI.button("...", func(): Game.finish_run(false), 24, Vector2(300, 60)))
	else:
		body.add_child(UI.button("Continue", Game.finish_node, 24, Vector2(300, 60)))
	if Game.autopilot:
		await Game.autopilot_wait()
		if Game.run.is_dead():
			Game.finish_run(false)
		else:
			Game.finish_node()
