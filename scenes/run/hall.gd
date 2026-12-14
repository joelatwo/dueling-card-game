extends Control
## A region's building, handheld-RPG style. Walk around and talk to people.
##   Arrows / WASD: walk    Space / Enter / E: talk    Click someone: walk over and talk
## Beat every trainer in the hall to open the gate to the Warden.

const TILE := 72.0
const STEP_TIME := 0.12
const ORIGIN := Vector2(36, 150)

const TYPE_INFO := {
	"trainer": {"label": "Duelist", "desc": "Win to choose a new card."},
	"elite": {"label": "Elite duelist", "desc": "Optional. Tougher, but drops a card and a relic."},
	"shop": {"label": "Merchant", "desc": "Free picks from the merchant's spread."},
	"rest": {"label": "Rest", "desc": "Recover a heart or upgrade a card."},
	"event": {"label": "Stranger", "desc": "Something strange. Make a choice."},
	"leader": {"label": "Warden", "desc": "Behind the gate. Beat them to conquer the region."},
}


class HallFloor extends Control:
	var map: Dictionary
	var visited: Array
	var tint: Color
	var tile := 72.0

	func _draw() -> void:
		var w := int(map["w"])
		var h := int(map["h"])
		var open := HallGenerator.gate_open(map, visited)
		var wall := Color("#2b2838")
		for y in h:
			for x in w:
				var cell := Vector2i(x, y)
				var r := Rect2(Vector2(x, y) * tile, Vector2(tile, tile))
				if cell == HallGenerator.DOOR:
					draw_rect(r, wall)
					var d := r.grow(-8)
					draw_rect(d, Color("#5a3d27"))
					draw_rect(d, Color("#c9a24a"), false, 3.0)
				elif cell == HallGenerator.GATE:
					draw_rect(r, _floor_color(cell))
					if not open:
						for i in 5:
							var bx := r.position.x + 8 + i * (tile - 16) / 4.0
							draw_line(Vector2(bx, r.position.y + 4), Vector2(bx, r.end.y - 4), Color("#c9a24a"), 5.0)
						draw_line(Vector2(r.position.x + 4, r.get_center().y), Vector2(r.end.x - 4, r.get_center().y), Color("#c9a24a"), 4.0)
				elif HallGenerator.is_wall(map, cell, visited):
					draw_rect(r, wall)
					draw_rect(Rect2(r.position + Vector2(0, tile - 12), Vector2(tile, 12)), wall.darkened(0.35))
					draw_line(r.position + Vector2(0, tile / 2), r.position + Vector2(tile, tile / 2), wall.lightened(0.12), 2.0)
					var off := tile / 2 if y % 2 == 0 else 0.0
					draw_line(r.position + Vector2(off + tile / 4, 0), r.position + Vector2(off + tile / 4, tile / 2), wall.lightened(0.12), 2.0)
				else:
					draw_rect(r, _floor_color(cell))
		# Carpet up the middle aisle to the gate.
		for y in range(HallGenerator.GATE_ROW + 1, h - 1):
			var r := Rect2(Vector2(HallGenerator.GATE.x, y) * tile, Vector2(tile, tile)).grow_individual(-10, 0, -10, 0)
			draw_rect(r, Color(tint.darkened(0.25), 0.55))
		# Decor: stone pillars with a lamp.
		for d in map.get("decor", []):
			var p := Vector2(int(d[0]), int(d[1])) * tile
			draw_rect(Rect2(p + Vector2(14, 22), Vector2(tile - 28, tile - 26)), Color("#6b6880"))
			draw_rect(Rect2(p + Vector2(10, tile - 14), Vector2(tile - 20, 10)), Color("#4a475a"))
			draw_circle(p + Vector2(tile / 2, 18), 12.0, Color("#f2c15a"))
			draw_circle(p + Vector2(tile / 2, 18), 6.0, Color("#fff2c4"))

	func _floor_color(cell: Vector2i) -> Color:
		var base := Color("#c8b89a") if cell.y > HallGenerator.GATE_ROW else tint.darkened(0.35)
		return base.darkened(0.06) if (cell.x + cell.y) % 2 == 0 else base


var run: RunState
var map: Dictionary
var floor_view: HallFloor
var player_sprite: TextureRect
var player_cell: Vector2i
var facing := Vector2i(0, -1)
var busy := false      # talking, or leaving the scene
var moving := false
var queued_path: Array = []
var queued_target := -1
var npc_views := {}    # id -> TextureRect


func _ready() -> void:
	run = Game.run
	map = run.map
	var region := GameData.region(run.region_id)
	var tint := UI.region_color(run.region_id)
	UI.background(self, tint.darkened(0.6))
	RunHeader.create(self, str(region.get("name", "")))

	floor_view = HallFloor.new()
	floor_view.map = map
	floor_view.visited = run.visited
	floor_view.tint = tint
	floor_view.tile = TILE
	floor_view.position = ORIGIN
	floor_view.size = Vector2(int(map["w"]), int(map["h"])) * TILE
	floor_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(floor_view)

	for n in map["nodes"]:
		_add_npc(n)

	var p: Array = map.get("player", [HallGenerator.START.x, HallGenerator.START.y])
	player_cell = Vector2i(int(p[0]), int(p[1]))
	var f: Array = map.get("facing", [0, -1])
	facing = Vector2i(int(f[0]), int(f[1]))
	player_sprite = _sprite(HallGenerator.PLAYER_SPRITE)
	player_sprite.position = _cell_pos(player_cell)
	add_child(player_sprite)
	_update_player_sprite()

	_build_side_panel(region)

	if Game.autopilot:
		await Game.autopilot_wait()
		var avail := RunLogic.available_nodes(run)
		if not avail.is_empty():
			busy = true
			Game.enter_node(int(avail[0]))
		return

	if HallGenerator.gate_open(map, run.visited) and not bool(map.get("gate_announced", false)):
		map["gate_announced"] = true
		Game.save_run()
		busy = true
		Audio.play("ability")
		await DialogueBox.show_lines(self, "The Gate", "tile_0084", [
			"With the last duelist beaten, the gate at the back of the hall grinds open.",
			"The Warden is waiting.",
		])
		busy = false
	elif run.visited.is_empty():
		busy = true
		await DialogueBox.show_lines(self, str(region.get("name", "")), str(region.get("icon", "")), [
			str(region.get("blurb", "")),
			"Beat the %d duelists in this hall to open the gate to the Warden." % HallGenerator.trainers_total(map),
		])
		busy = false


# --- Building the view -----------------------------------------------------------

func _cell_pos(cell: Vector2i) -> Vector2:
	return ORIGIN + Vector2(cell) * TILE


func _sprite(name: String) -> TextureRect:
	var r := UI.icon(name, int(TILE))
	r.size = Vector2(TILE, TILE)
	return r


func _add_npc(n: Dictionary) -> void:
	var id := int(n["id"])
	var cell := Vector2i(int(n["x"]), int(n["y"]))
	var s := _sprite(str(n.get("sprite", "")))
	s.position = _cell_pos(cell)
	var done := run.visited.has(id)
	if done:
		s.modulate = Color(0.55, 0.55, 0.6, 0.85)
	elif str(n["type"]) == "leader" and not HallGenerator.gate_open(map, run.visited):
		s.modulate = Color(0.6, 0.6, 0.7)
	add_child(s)
	npc_views[id] = s
	if not done and RunLogic.available_nodes(run).has(id):
		var mark := UI.label("!", 34, UI.GOLD if n["type"] != "elite" else UI.BAD, HORIZONTAL_ALIGNMENT_CENTER)
		mark.position = s.position + Vector2(0, -40)
		mark.size = Vector2(TILE, 40)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(mark)
		var tw := mark.create_tween().set_loops()
		tw.tween_property(mark, "position:y", mark.position.y - 8, 0.45)
		tw.tween_property(mark, "position:y", mark.position.y, 0.45)


func _update_player_sprite() -> void:
	if facing.x != 0:
		player_sprite.flip_h = facing.x < 0


func _build_side_panel(region: Dictionary) -> void:
	var x := ORIGIN.x + float(map["w"]) * TILE + 24
	var panel := UI.panel(Color(0.07, 0.08, 0.13, 0.92))
	UI.place(panel, Vector2(x, ORIGIN.y), Vector2(1920 - x - 24, float(map["h"]) * TILE))
	add_child(panel)
	var v := UI.vbox(10)
	panel.add_child(v)
	var done := HallGenerator.trainers_done(map, run.visited)
	var total := HallGenerator.trainers_total(map)
	v.add_child(UI.label("Duelists beaten: %d/%d" % [done, total], 22, UI.GOLD))
	var open := HallGenerator.gate_open(map, run.visited)
	v.add_child(UI.label("Gate: %s" % ("OPEN" if open else "sealed"), 20, UI.GOOD if open else UI.MUTED))
	v.add_child(HSeparator.new())
	for n in map["nodes"]:
		var row := UI.hbox(8)
		var ic := UI.icon(str(n.get("sprite", "")), 36)
		var is_done := run.visited.has(int(n["id"]))
		if is_done:
			ic.modulate = Color(0.5, 0.5, 0.55)
		row.add_child(ic)
		var info: Dictionary = TYPE_INFO.get(str(n["type"]), {"label": "", "desc": ""})
		var text := "%s (%s)" % [str(n.get("name", "")), info["label"]]
		var lbl := UI.label(text, 15, UI.MUTED if is_done else UI.TEXT)
		lbl.tooltip_text = str(info["desc"])
		lbl.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(lbl)
		if is_done:
			row.add_child(UI.label("done", 14, UI.GOOD))
		v.add_child(row)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer)
	v.add_child(UI.wrap_label("Arrows / WASD: walk\nSpace / E: talk\nClick someone to walk over and talk.", 15, UI.MUTED, 380))


# --- Movement --------------------------------------------------------------------

func _process(_delta: float) -> void:
	if busy or moving:
		return
	if not queued_path.is_empty():
		_step(queued_path.pop_front())
		return
	if queued_target >= 0:
		var id := queued_target
		queued_target = -1
		var n := HallGenerator.node_by_id(map, id)
		facing = Vector2i(int(n["x"]), int(n["y"])) - player_cell
		_update_player_sprite()
		_interact_with(id)
		return
	var dir := _held_dir()
	if dir != Vector2i.ZERO:
		_try_move(dir)


func _held_dir() -> Vector2i:
	if Input.is_action_pressed("ui_up") or Input.is_physical_key_pressed(KEY_W):
		return Vector2i(0, -1)
	if Input.is_action_pressed("ui_down") or Input.is_physical_key_pressed(KEY_S):
		return Vector2i(0, 1)
	if Input.is_action_pressed("ui_left") or Input.is_physical_key_pressed(KEY_A):
		return Vector2i(-1, 0)
	if Input.is_action_pressed("ui_right") or Input.is_physical_key_pressed(KEY_D):
		return Vector2i(1, 0)
	return Vector2i.ZERO


func _try_move(dir: Vector2i) -> void:
	facing = dir
	_update_player_sprite()
	var nxt := player_cell + dir
	if not HallGenerator.is_blocked(map, nxt, run.visited):
		_step(nxt)


func _step(cell: Vector2i) -> void:
	facing = cell - player_cell
	_update_player_sprite()
	player_cell = cell
	moving = true
	var tw := create_tween()
	tw.tween_property(player_sprite, "position", _cell_pos(cell), STEP_TIME)
	tw.finished.connect(func(): moving = false)


func _unhandled_input(event: InputEvent) -> void:
	if busy or moving:
		return
	var talk := event.is_action_pressed("ui_accept")
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		talk = true
	if talk:
		get_viewport().set_input_as_handled()
		_interact_facing()


func _gui_input(event: InputEvent) -> void:
	if busy or moving:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var local: Vector2 = (event.position - ORIGIN) / TILE
		_click_cell(Vector2i(floori(local.x), floori(local.y)))
		accept_event()


func _click_cell(cell: Vector2i) -> void:
	var n := HallGenerator.node_at(map, cell)
	var target_id := -1 if n.is_empty() else int(n["id"])
	var path = HallGenerator.path_to_adjacent(map, player_cell, cell, run.visited)
	if path == null:
		return
	queued_path = path
	if target_id >= 0:
		queued_target = target_id
	elif not HallGenerator.is_blocked(map, cell, run.visited):
		queued_path.append(cell)


# --- Talking ---------------------------------------------------------------------

func _interact_facing() -> void:
	var cell := player_cell + facing
	var n := HallGenerator.node_at(map, cell)
	if not n.is_empty():
		_interact_with(int(n["id"]))
	elif cell == HallGenerator.GATE and not HallGenerator.gate_open(map, run.visited):
		_say("Sealed Gate", "tile_0084", ["The gate is sealed. Beat every duelist in this hall to open it."])
	elif cell == HallGenerator.DOOR:
		_say("Front Door", "", ["The door won't open. There's no leaving until this hall's Warden is beaten."])


func _say(speaker: String, portrait: String, lines: Array) -> void:
	busy = true
	await DialogueBox.show_lines(self, speaker, portrait, lines)
	busy = false


func _interact_with(id: int) -> void:
	var n := HallGenerator.node_by_id(map, id)
	var t := str(n["type"])
	var who := str(n.get("name", ""))
	var portrait := str(n.get("sprite", ""))
	if run.visited.has(id):
		var line := "..."
		match t:
			"trainer", "elite": line = "We've had our duel. Go on, the others are waiting for you."
			"shop": line = "That's all I can spare for now. Safe travels."
			"rest": line = "The fountain is still. Its magic is spent for today."
			"event": line = "I've nothing more to tell you."
		_say(who, portrait, [line])
		return

	busy = true
	# Save where we're standing so we come back to the same spot.
	map["player"] = [player_cell.x, player_cell.y]
	map["facing"] = [facing.x, facing.y]
	match t:
		"trainer", "elite", "leader":
			await _exclaim(id)
		"shop":
			await DialogueBox.show_lines(self, who, portrait, [
				"Welcome! Time is the only coin I deal in.",
				"Take any %d things from my spread. No charge." % run.shop_picks(),
			])
		"rest":
			await DialogueBox.show_lines(self, who, portrait, [
				"Cool water bubbles up from an old stone basin. You feel your strength returning.",
			])
		"event":
			await DialogueBox.show_lines(self, who, portrait, ["Psst. You there. Got a moment?"])
	Game.enter_node(id)


## A "!" pops over a trainer's head before the duel starts.
func _exclaim(id: int) -> void:
	var s: TextureRect = npc_views.get(id)
	if s == null:
		return
	var mark := UI.label("!", 56, UI.BAD, HORIZONTAL_ALIGNMENT_CENTER)
	mark.size = Vector2(TILE, 60)
	mark.position = s.position + Vector2(0, -64)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mark)
	mark.scale = Vector2(0.2, 0.2)
	mark.pivot_offset = Vector2(TILE / 2, 60)
	var tw := mark.create_tween()
	tw.tween_property(mark, "scale", Vector2.ONE, 0.15)
	tw.tween_interval(0.45)
	await tw.finished
