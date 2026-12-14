extends SceneTree
## Plays two skirmishes with simulated mouse clicks, the way a person would.
##   godot --headless --path . --script res://tests/click_check.gd

var duel: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game = root.get_node("Game")
	game.run = RunState.create(1)
	RunLogic.enter_region(game.run, "past")
	game.pending = {"node": -1, "kind": "trainer", "trainer": "past_t1"}
	change_scene_to_file("res://scenes/duel/duel.tscn")
	await _frames(10)
	duel = current_scene
	for round_i in 2:
		# Dismiss the intro dialogue (first round only), then wait for PICK.
		for i in 40:
			if int(duel.phase) == 1:  # Phase.PICK
				break
			_key_accept()
			await _frames(10)
		var cards: Array = duel.player_hand_box.get_children()
		if cards.is_empty():
			return _fail("no cards in hand")
		var card: Control = cards[0]
		await _click(card.get_global_rect().get_center())
		if int(duel.selected_uid) < 0:
			return _fail("round %d: clicking a hand card did not select it" % (round_i + 1))
		print("round %d: card selected by click" % (round_i + 1))
		await _click(duel.play_button.get_global_rect().get_center())
		for i in 300:
			await _frames(5)
			if int(duel.phase) == 1:
				break
	print("CLICK CHECK PASSED")
	quit(0)


func _click(game_pos: Vector2) -> void:
	# Events are in window pixels; the game draws at 1920x1080 and is scaled to the window.
	var pos: Vector2 = root.get_final_transform() * game_pos
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = pos
		e.global_position = pos
		root.push_input(e)
		await _frames(3)


func _key_accept() -> void:
	var e := InputEventAction.new()
	e.action = "ui_accept"
	e.pressed = true
	root.push_input(e)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _fail(msg: String) -> void:
	print("CLICK CHECK FAILED: " + msg)
	quit(1)
