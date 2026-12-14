class_name RunHeader
extends PanelContainer
## Top bar shown on run screens: hearts, location, deck, relics.


static func create(parent: Control, location: String) -> RunHeader:
	var h := RunHeader.new()
	h.position = Vector2(0, 0)
	h.size = Vector2(1920, 84)
	h.add_theme_stylebox_override("panel", UI.box(Color(0.07, 0.08, 0.13, 0.95), UI.BORDER, 0, 0, 12))
	parent.add_child(h)
	h._build(location)
	return h


func _build(location: String) -> void:
	var run := Game.run
	var row := UI.hbox(24)
	add_child(row)
	row.add_child(UI.hearts(run.hearts, run.max_hearts, 40))
	row.add_child(UI.label("%d/%d" % [run.hearts, run.max_hearts], 22, UI.TEXT))
	var loc := UI.label(location, 26, UI.GOLD)
	loc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(loc)
	if run.ascension > 0:
		row.add_child(UI.label("Ascension %d" % run.ascension, 20, UI.BAD))
	row.add_child(UI.label("Regions %d/4" % run.regions_cleared.size(), 20, UI.MUTED))
	var rel := UI.hbox(4)
	for id in run.relics:
		rel.add_child(UI.relic_icon(id, 40))
	row.add_child(rel)
	row.add_child(UI.button("Deck (%d)" % run.deck.size(), func(): DeckPicker.view(get_parent(), run.deck, "Your deck"), 20, Vector2(150, 48)))
	row.add_child(UI.button("Save & Quit", _save_quit, 20, Vector2(170, 48)))


func _save_quit() -> void:
	Game.save_run()
	Game.goto("title")
