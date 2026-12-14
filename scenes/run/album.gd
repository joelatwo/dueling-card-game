extends Control
## Card album: every card you've ever seen across all runs.


func _ready() -> void:
	UI.background(self, Color(0.3, 0.3, 0.4))
	var album: Dictionary = Game.meta.get("album", {})
	var total := 0
	var seen := 0
	for id in GameData.card_order:
		if GameData.card(id).rarity == "boss":
			continue
		total += 1
		if album.has(id):
			seen += 1
	add_child(UI.place(UI.label("Card Album", 44, UI.GOLD), Vector2(60, 24)))
	add_child(UI.place(UI.label("Discovered %d / %d" % [seen, total], 24, UI.MUTED), Vector2(60, 84)))
	var back := UI.button("Back", func(): Game.goto("title"), 26, Vector2(220, 60))
	add_child(UI.place(back, Vector2(1640, 24)))
	var scroll := ScrollContainer.new()
	UI.place(scroll, Vector2(60, 130), Vector2(1820, 930))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var v := UI.vbox(18)
	scroll.add_child(v)
	for region in ["neutral", "past", "future", "fracture", "inverted"]:
		var title := "Neutral" if region == "neutral" else str(GameData.region(region).get("name", region))
		v.add_child(UI.label(title, 30, UI.REGION_COLORS.get(region, UI.TEXT).lightened(0.4)))
		var grid := GridContainer.new()
		grid.columns = 9
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 14)
		v.add_child(grid)
		for id in GameData.card_order:
			var d := GameData.card(id)
			if d.region != region:
				continue
			var inst := CardInstance.make(d, -1)
			grid.add_child(CardView.create(inst, {"face_down": not album.has(id)}))
