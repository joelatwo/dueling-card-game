extends Control
## Region map: a generated, branching set of rooms. Climb from the bottom to the Warden.

const TYPE_INFO := {
	"trainer": {"icon": "tile_0098", "name": "Trainer", "desc": "A duel. Win to choose a new card."},
	"elite": {"icon": "tile_0096", "name": "Elite", "desc": "A tougher duel. Drops a card and a relic."},
	"event": {"icon": "tile_0101", "name": "Event", "desc": "Something strange. Make a choice."},
	"shop": {"icon": "tile_0089", "name": "Shop", "desc": "Free picks from the merchant's spread."},
	"rest": {"icon": "tile_0115", "name": "Rest", "desc": "Recover a heart or upgrade a card."},
	"leader": {"icon": "tile_0084", "name": "Warden", "desc": "The region's ruler. Beat them to conquer it."},
}
const MAP_LEFT := 140.0
const MAP_WIDTH := 1260.0
const MAP_BOTTOM := 990.0
const MAP_TOP := 150.0


class EdgeLayer extends Control:
	var lines := []  # [from: Vector2, to: Vector2, color: Color]

	func _draw() -> void:
		for l in lines:
			draw_line(l[0], l[1], l[2], 4.0, true)


var positions := {}


func _ready() -> void:
	var run := Game.run
	var region := GameData.region(run.region_id)
	UI.background(self, UI.region_color(run.region_id).darkened(0.55))
	RunHeader.create(self, str(region.get("name", "")))
	var map := run.map
	var floors := int(map.get("floors", 8))
	var available := RunLogic.available_nodes(run)

	for n in map["nodes"]:
		var f := int(n["floor"])
		var x := MAP_LEFT + (float(n["col"]) + 0.5) / float(n["count"]) * MAP_WIDTH
		x += float((int(n["id"]) * 37) % 30 - 15)
		var y := MAP_BOTTOM - float(f) * (MAP_BOTTOM - MAP_TOP) / float(floors - 1)
		positions[int(n["id"])] = Vector2(x, y)

	var edges := EdgeLayer.new()
	edges.set_anchors_preset(Control.PRESET_FULL_RECT)
	edges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(edges)
	for n in map["nodes"]:
		for t in n["next"]:
			var a: Vector2 = positions[int(n["id"])]
			var b: Vector2 = positions[int(t)]
			var walked: bool = run.visited.has(int(n["id"])) and run.visited.has(int(t))
			var from_here: bool = int(n["id"]) == run.current_node and available.has(int(t))
			var col := Color(1, 1, 1, 0.18)
			if walked:
				col = Color(UI.GOLD, 0.9)
			elif from_here:
				col = Color(1, 1, 1, 0.6)
			edges.lines.append([a, b, col])
	edges.queue_redraw()

	for n in map["nodes"]:
		var id := int(n["id"])
		var t := str(n["type"])
		var info: Dictionary = TYPE_INFO[t]
		var b := Button.new()
		var icon_name := str(info["icon"])
		if t == "leader":
			icon_name = str(GameData.trainer(str(region["leader"])).get("portrait", icon_name))
		b.icon = UI.tex(icon_name)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var sz := Vector2(110, 110) if t == "leader" else Vector2(76, 76)
		b.custom_minimum_size = sz
		b.size = sz
		b.position = positions[id] - sz / 2
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.tooltip_text = "%s\n%s" % [info["name"], info["desc"]]
		var is_avail := available.has(id)
		var visited := run.visited.has(id)
		var border := UI.BORDER
		if is_avail:
			border = UI.GOLD
		elif visited:
			border = UI.GOOD
		var bg := Color(0.1, 0.11, 0.17, 0.95) if not visited else Color(0.12, 0.22, 0.14, 0.95)
		b.add_theme_stylebox_override("normal", UI.box(bg, border, 4 if is_avail else 2, 40, 6))
		b.add_theme_stylebox_override("hover", UI.box(bg.lightened(0.15), UI.GOLD, 4, 40, 6))
		b.add_theme_stylebox_override("pressed", UI.box(bg, UI.GOLD, 4, 40, 6))
		b.add_theme_stylebox_override("disabled", UI.box(bg, border, 2, 40, 6))
		b.disabled = not is_avail
		if not is_avail and not visited:
			b.modulate = Color(0.75, 0.75, 0.8, 0.85)
		if is_avail:
			b.pivot_offset = sz / 2
			var tw := b.create_tween().set_loops()
			tw.tween_property(b, "scale", Vector2(1.1, 1.1), 0.5)
			tw.tween_property(b, "scale", Vector2.ONE, 0.5)
		b.pressed.connect(func(): Game.enter_node(id))
		add_child(b)

	# Legend
	var lp := UI.panel(Color(0.07, 0.08, 0.13, 0.9))
	UI.place(lp, Vector2(1480, 110), Vector2(420, 700))
	add_child(lp)
	var lv := UI.vbox(10)
	lp.add_child(lv)
	lv.add_child(UI.label("Rooms", 28, UI.GOLD))
	for t in ["trainer", "elite", "event", "shop", "rest", "leader"]:
		var row := UI.hbox(10)
		row.add_child(UI.icon(str(TYPE_INFO[t]["icon"]), 40))
		var rv := UI.vbox(0)
		rv.add_child(UI.label(str(TYPE_INFO[t]["name"]), 20))
		rv.add_child(UI.wrap_label(str(TYPE_INFO[t]["desc"]), 15, UI.MUTED, 330))
		row.add_child(rv)
		lv.add_child(row)
	lv.add_child(UI.wrap_label("Gold rooms are reachable now. Climb to the Warden at the top.", 16, UI.TEXT, 380))
	lv.add_child(UI.wrap_label(str(region.get("blurb", "")), 16, UI.region_color(run.region_id).lightened(0.4), 380))

	if Game.autopilot:
		await Game.autopilot_wait()
		if not available.is_empty():
			Game.enter_node(int(available[0]))
