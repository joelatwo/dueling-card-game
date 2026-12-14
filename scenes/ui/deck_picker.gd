class_name DeckPicker
extends Control
## Full-screen card grid. Either view-only, or pick one card.
##   var c: CardInstance = await DeckPicker.pick(self, run.deck, "Remove a card")

signal done

var result: CardInstance = null


static func pick(parent: Node, cards: Array, title: String, cancellable: bool = true) -> CardInstance:
	var p := DeckPicker.new()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(p)
	p._build(cards, title, true, cancellable)
	if Game.autopilot:
		p._auto_pick(cards)
	await p.done
	var r := p.result
	p.queue_free()
	return r


static func view(parent: Node, cards: Array, title: String) -> void:
	var p := DeckPicker.new()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(p)
	p._build(cards, title, false, true)
	await p.done
	p.queue_free()


func _build(cards: Array, title: String, picking: bool, cancellable: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.07, 0.92)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	add_child(UI.place(UI.label(title, 36, UI.GOLD), Vector2(60, 30)))
	add_child(UI.place(UI.label("%d cards" % cards.size(), 22, UI.MUTED), Vector2(60, 80)))
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(60, 120)
	scroll.size = Vector2(1800, 850)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 9
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	scroll.add_child(grid)
	var sorted := cards.duplicate()
	sorted.sort_custom(func(a, b): return a.base_power() < b.base_power() or (a.base_power() == b.base_power() and a.def.name < b.def.name))
	for c in sorted:
		var v := CardView.create(c, {"selectable": picking})
		if picking:
			v.pressed.connect(func(view): _choose(view.card))
		grid.add_child(v)
	if cancellable:
		var b := UI.button("Back" if not picking else "Cancel", func(): _choose(null), 26, Vector2(220, 60))
		add_child(UI.place(b, Vector2(1640, 990)))


func _choose(c: CardInstance) -> void:
	result = c
	done.emit()


func _auto_pick(cards: Array) -> void:
	var c = null if cards.is_empty() else cards[0]
	(func(): _choose(c)).call_deferred()
