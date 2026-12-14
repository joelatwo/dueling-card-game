extends Control
## End of run: victory or defeat summary.


func _ready() -> void:
	var victory := bool(Game.pending.get("victory", false))
	UI.background(self, Color(0.45, 0.4, 0.25) if victory else Color(0.3, 0.15, 0.18))
	var run := Game.run
	var v := UI.vbox(20)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.center(self, v)
	v.add_child(UI.label("TIME IS YOURS" if victory else "YOUR TIME IS UP", 80, UI.GOLD if victory else UI.BAD, HORIZONTAL_ALIGNMENT_CENTER))
	var sub := "You defeated the Final Hour and stole time itself." if victory else "The clocks reset. Your scheme begins again..."
	v.add_child(UI.label(sub, 28, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	if run != null:
		var names := []
		for rid in run.regions_cleared:
			names.append(str(GameData.region(rid).get("name", rid)))
		v.add_child(UI.label("Regions conquered: %d/4%s" % [run.regions_cleared.size(), ("  (" + ", ".join(names) + ")") if not names.is_empty() else ""], 22, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UI.label("Duels won: %d     Deck size: %d     Relics: %d     Ascension: %d" % [run.duels_won, run.deck.size(), run.relics.size(), run.ascension], 22, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	if victory and int(Game.meta.get("max_ascension", 0)) > (run.ascension if run else 0):
		v.add_child(UI.label("New Ascension level unlocked!", 26, UI.BAD, HORIZONTAL_ALIGNMENT_CENTER))
	var bc := CenterContainer.new()
	bc.add_child(UI.button("Back to Title", func(): Game.goto("title"), 28, Vector2(360, 70)))
	v.add_child(bc)
	if Game.autopilot:
		print("[autopilot] RUN %s: regions %d, duels won %d, hearts %d, deck %d, relics %s" % [
			"VICTORY" if victory else "DEFEAT", run.regions_cleared.size(), run.duels_won, run.hearts, run.deck.size(), str(run.relics)])
		get_tree().quit(0)
