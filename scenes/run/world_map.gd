extends Control
## World map: choose a region (any order). After all four, face the final boss.


func _ready() -> void:
	UI.background(self, Color(0.3, 0.32, 0.42))
	var run := Game.run
	RunHeader.create(self, "The World")
	add_child(UI.place(UI.label("Choose a region to conquer", 40, UI.GOLD), Vector2(80, 120)))
	add_child(UI.place(UI.label("Regions can be taken in any order. Each one you conquer makes the rest harder.", 22, UI.MUTED), Vector2(80, 176)))
	var row := UI.hbox(30)
	UI.place(row, Vector2(80, 240), Vector2(1760, 560))
	add_child(row)
	var first_open := ""
	for rid in GameData.region_order:
		var r := GameData.region(rid)
		var done := run.regions_cleared.has(rid)
		var p := UI.panel(Color(UI.region_color(rid).darkened(0.65), 0.95), UI.region_color(rid))
		p.custom_minimum_size = Vector2(410, 560)
		row.add_child(p)
		var v := UI.vbox(14)
		p.add_child(v)
		v.add_child(UI.icon(str(r.get("icon", "")), 128))
		v.add_child(UI.wrap_label(str(r["name"]), 30, UI.region_color(rid).lightened(0.3), 380))
		v.add_child(UI.wrap_label(str(r.get("blurb", "")), 20, UI.TEXT, 380))
		var leader := GameData.trainer(str(r["leader"]))
		v.add_child(UI.wrap_label("Warden: %s" % str(leader.get("name", "?")), 20, UI.MUTED, 380))
		var spacer := Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(spacer)
		if done:
			v.add_child(UI.label("CONQUERED", 30, UI.GOOD, HORIZONTAL_ALIGNMENT_CENTER))
		else:
			if first_open == "":
				first_open = rid
			v.add_child(UI.button("Enter", func(): Game.enter_region(rid), 28, Vector2(0, 64)))

	var bottom := UI.hbox(20)
	UI.place(bottom, Vector2(80, 840), Vector2(1760, 200))
	add_child(bottom)
	var boss := GameData.trainer(str(GameData.config.get("final_boss", "")))
	var bp := UI.panel(Color("#2a1420"), UI.BAD)
	bp.custom_minimum_size = Vector2(1760, 180)
	bottom.add_child(bp)
	var bh := UI.hbox(24)
	bp.add_child(bh)
	bh.add_child(UI.icon(str(boss.get("portrait", "")), 120))
	var bv := UI.vbox(8)
	bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_child(bv)
	bv.add_child(UI.label("%s, %s" % [boss.get("name", "?"), boss.get("title", "")], 32, UI.BAD))
	if run.all_regions_cleared():
		bv.add_child(UI.label("All four powers are yours. The final duel awaits: first to 4.", 22, UI.TEXT))
		bh.add_child(UI.button("Face the Final Hour", Game.start_final_boss, 28, Vector2(380, 80)))
	else:
		bv.add_child(UI.label("Sealed until all four regions are conquered.", 22, UI.MUTED))

	if Game.autopilot:
		await Game.autopilot_wait()
		if run.all_regions_cleared():
			Game.start_final_boss()
		elif first_open != "":
			Game.enter_region(first_open)
