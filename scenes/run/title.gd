extends Control
## Title screen.

var ascension := 0
var asc_label: Label
var asc_desc: Label


func _ready() -> void:
	UI.background(self, Color(0.45, 0.42, 0.55))
	var v := UI.vbox(18)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.center(self, v)
	var t := UI.label(Game.TITLE.to_upper(), 96, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(t)
	v.add_child(UI.label("a time-stealing roguelike card duel", 26, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(Control.new())
	if Game.has_save():
		v.add_child(UI.button("Continue Run", Game.continue_run, 30, Vector2(420, 70)))
	v.add_child(UI.button("New Run", func(): Game.new_run(ascension), 30, Vector2(420, 70)))
	var max_asc := int(Game.meta.get("max_ascension", 0))
	if max_asc > 0:
		var row := UI.hbox(12)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(UI.button("<", func(): _set_asc(ascension - 1), 24, Vector2(60, 50)))
		asc_label = UI.label("", 24, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		asc_label.custom_minimum_size.x = 260
		row.add_child(asc_label)
		row.add_child(UI.button(">", func(): _set_asc(ascension + 1), 24, Vector2(60, 50)))
		v.add_child(row)
		asc_desc = UI.label("", 18, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		v.add_child(asc_desc)
		_set_asc(max_asc)
	v.add_child(UI.button("Quick Duel", Game.start_quick_duel, 26, Vector2(420, 60)))
	v.add_child(UI.button("How to Play", _how_to_play, 26, Vector2(420, 60)))
	v.add_child(UI.button("Card Album", func(): Game.goto("album"), 26, Vector2(420, 60)))
	v.add_child(UI.button("Music: on/off", Audio.toggle_music, 20, Vector2(420, 48)))
	v.add_child(UI.button("Quit", func(): get_tree().quit(), 26, Vector2(420, 60)))
	var stats := "Runs: %d   Victories: %d   Album: %d/%d" % [int(Game.meta.get("runs", 0)), int(Game.meta.get("wins", 0)), Game.meta.get("album", {}).size(), GameData.cards.size()]
	add_child(UI.place(UI.label(stats, 18, UI.MUTED), Vector2(30, 1040)))
	if Game.autopilot:
		if Game.shots_dir != "":
			await get_tree().create_timer(1.2).timeout
			await Game.shot("title")
		Game.new_run(Game.autopilot_ascension, Game.autopilot_seed)


func _set_asc(a: int) -> void:
	ascension = clampi(a, 0, int(Game.meta.get("max_ascension", 0)))
	asc_label.text = "Ascension %d" % ascension
	asc_desc.text = RunLogic.ASCENSION_TEXT[ascension]


func _how_to_play() -> void:
	var layer := UI.overlay(self, 0.85)
	var p := UI.panel()
	var v := UI.vbox(10)
	p.add_child(v)
	v.add_child(UI.label("How to Play", 40, UI.GOLD))
	for line in [
		"You are a villain stealing the four powers of time. Conquer all four regions, then face the Final Hour.",
		"Each region is a branching map of rooms: trainers, elites, events, shops, rest sites, and a Warden at the top.",
		"DUELS: both sides secretly play a card, then reveal. Higher power wins the skirmish and a point.",
		"The losing card's Lose ability triggers. On a tie nobody scores and nothing triggers.",
		"Abilities can rewrite earlier skirmishes; the score is always recounted. First to 3 points wins.",
		"After each skirmish both sides draw. Having to draw from an empty deck loses the duel.",
		"You have 3 hearts. Losing a duel costs a heart. At zero, the run is over.",
		"Wins earn a card of your choice. Elites and Wardens also drop relics.",
		"Shops are free: take your picks from the spread (3 by default).",
	]:
		v.add_child(UI.wrap_label("- " + line, 22, UI.TEXT, 1100))
	v.add_child(UI.button("Close", func(): layer.queue_free(), 24, Vector2(200, 50)))
	UI.center(layer, p)
