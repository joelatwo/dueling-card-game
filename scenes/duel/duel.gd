extends Control
## Duel screen. Renders a DuelState and feeds player/AI choices to DuelRules.
## All rules live in core/; this script only displays and sequences.

enum Phase { INTRO, PICK, RESOLVING, OVER }

var state: DuelState
var trainer: Dictionary
var ai_profile := "greedy"
var ai_rng: RandomNumberGenerator
var phase := Phase.INTRO
var selected_uid := -1
var _log_seen := 0

# UI
var enemy_hand_box: HBoxContainer
var player_hand_box: HBoxContainer
var timeline_box: HBoxContainer
var timeline_scroll: ScrollContainer
var player_slot: DropSlot
var enemy_slot: DropSlot
var play_button: Button
var score_label: Label
var threshold_label: Label
var enemy_info: Label
var player_info: Label
var log_box: VBoxContainer
var hearts_holder: Control
var phase_banner: Label
var flags_label: Label


func _ready() -> void:
	UI.background(self, Color(0.28, 0.28, 0.36))
	var run := Game.run
	trainer = GameData.trainer(str(Game.pending.get("trainer", "")))
	if trainer.is_empty():
		push_error("Duel: no trainer")
		Game.goto("title")
		return
	ai_profile = RunLogic.ai_profile(run, trainer)
	state = RunLogic.create_duel(run, trainer)
	ai_rng = RngUtil.make(run.rng.randi())
	Game.mark_seen_cards(state.decks[DuelState.NPC] + state.hands[DuelState.NPC])
	_build()
	_render()
	await DialogueBox.show_lines(self, "%s, %s" % [trainer["name"], trainer["title"]], str(trainer.get("portrait", "")), trainer.get("intro", []))
	_banner("Duel!")
	phase = Phase.PICK
	_render()  # rebuild the hand so its cards become clickable/draggable
	if Game.autopilot:
		_autoplay_pick()


# --- Layout -------------------------------------------------------------------

func _build() -> void:
	# Enemy info (top-left)
	var ep := UI.panel()
	UI.place(ep, Vector2(20, 16), Vector2(380, 200))
	add_child(ep)
	var eh := UI.hbox(14)
	ep.add_child(eh)
	eh.add_child(UI.icon(str(trainer.get("portrait", "")), 96))
	var ev := UI.vbox(4)
	eh.add_child(ev)
	ev.add_child(UI.label(str(trainer["name"]), 28, UI.GOLD))
	ev.add_child(UI.label(str(trainer["title"]), 16, UI.MUTED))
	ev.add_child(UI.label(str(trainer.get("kind", "trainer")).capitalize(), 16, UI.BAD if trainer.get("kind") != "trainer" else UI.MUTED))
	enemy_info = UI.label("", 18, UI.TEXT)
	ev.add_child(enemy_info)

	# Enemy hand (top-center): open information.
	add_child(UI.place(UI.label("Opponent's hand (open)", 16, UI.MUTED), Vector2(420, 2)))
	enemy_hand_box = UI.hbox(10)
	UI.place(enemy_hand_box, Vector2(420, 26), Vector2(1080, 190))
	add_child(enemy_hand_box)

	# Score (top-right)
	var sp := UI.panel()
	UI.place(sp, Vector2(1520, 16), Vector2(380, 200))
	add_child(sp)
	var sv := UI.vbox(6)
	sp.add_child(sv)
	sv.add_child(UI.label("Score", 18, UI.MUTED))
	score_label = UI.label("", 40, UI.TEXT)
	sv.add_child(score_label)
	threshold_label = UI.label("", 18, UI.GOLD)
	sv.add_child(threshold_label)
	flags_label = UI.label("", 15, UI.MUTED)
	flags_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sv.add_child(flags_label)

	# Timeline (middle-left)
	var tp := UI.panel(Color(0.08, 0.09, 0.14, 0.85))
	UI.place(tp, Vector2(20, 230), Vector2(1440, 560))
	add_child(tp)
	var tv := UI.vbox(4)
	tp.add_child(tv)
	tv.add_child(UI.label("Skirmish history  (top: opponent, bottom: you)", 16, UI.MUTED))
	timeline_scroll = ScrollContainer.new()
	timeline_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	timeline_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tv.add_child(timeline_scroll)
	timeline_box = UI.hbox(14)
	timeline_scroll.add_child(timeline_box)

	# Play area (middle-right)
	add_child(UI.place(UI.label("Opponent", 16, UI.MUTED), Vector2(1480, 230)))
	add_child(UI.place(UI.label("You", 16, UI.MUTED), Vector2(1700, 230)))
	enemy_slot = DropSlot.new()
	enemy_slot.accepting = false
	UI.place(enemy_slot, Vector2(1480, 254), CardView.SIZE_NORMAL)
	add_child(enemy_slot)
	player_slot = DropSlot.new()
	UI.place(player_slot, Vector2(1700, 254), CardView.SIZE_NORMAL)
	add_child(player_slot)
	player_slot.card_dropped.connect(_select)
	player_slot.clicked.connect(_on_slot_clicked)
	play_button = UI.button("Play card", _on_play, 28, Vector2(400, 64))
	UI.place(play_button, Vector2(1480, 520), Vector2(400, 64))
	add_child(play_button)
	phase_banner = UI.label("", 18, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	UI.place(phase_banner, Vector2(1480, 592), Vector2(400, 28))
	add_child(phase_banner)

	# Log (right)
	var lp := UI.panel(Color(0.08, 0.09, 0.14, 0.9))
	UI.place(lp, Vector2(1480, 626), Vector2(420, 440))
	add_child(lp)
	var ls := ScrollContainer.new()
	ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lp.add_child(ls)
	log_box = UI.vbox(4)
	log_box.custom_minimum_size.x = 390
	ls.add_child(log_box)
	log_box.resized.connect(func(): ls.scroll_vertical = int(log_box.size.y))

	# Player info (bottom-left)
	var pp := UI.panel()
	UI.place(pp, Vector2(20, 804), Vector2(330, 262))
	add_child(pp)
	var pv := UI.vbox(8)
	pp.add_child(pv)
	pv.add_child(UI.label("You", 26, UI.GOLD))
	hearts_holder = UI.hbox(0)
	pv.add_child(hearts_holder)
	player_info = UI.label("", 18)
	pv.add_child(player_info)
	var rel := UI.hbox(4)
	for id in Game.run.relics:
		rel.add_child(UI.relic_icon(id, 36))
	pv.add_child(rel)
	pv.add_child(UI.button("Rules", _show_rules, 18, Vector2(120, 36)))

	# Player hand (bottom-center)
	add_child(UI.place(UI.label("Your hand: click or drag a card to the slot, then Play", 16, UI.MUTED), Vector2(370, 800)))
	player_hand_box = UI.hbox(10)
	UI.place(player_hand_box, Vector2(370, 822), Vector2(1100, 252))
	add_child(player_hand_box)


# --- Rendering ------------------------------------------------------------------

func _render() -> void:
	var sc := DuelRules.scores(state)
	score_label.text = "%d  -  %d" % [sc[0], sc[1]]
	score_label.add_theme_color_override("font_color", UI.GOOD if sc[0] > sc[1] else (UI.BAD if sc[1] > sc[0] else UI.TEXT))
	threshold_label.text = "You - Opponent.  First to %d" % state.threshold
	var flags := []
	if state.inverted_duel:
		flags.append("Inverted duel: lowest power wins.")
	if state.win_ties[DuelState.PLAYER]:
		flags.append("You win ties.")
	if state.win_ties[DuelState.NPC]:
		flags.append("Opponent wins ties.")
	if state.negate_next[DuelState.NPC] > 0:
		flags.append("Opponent's next ability is cancelled.")
	if state.negate_next[DuelState.PLAYER] > 0:
		flags.append("Your next ability is cancelled.")
	for d in state.delayed:
		flags.append("%s: effect pending on skirmish %d." % ["You" if int(d["owner"]) == 0 else "Opponent", int(d["due"]) + 1])
	flags_label.text = "\n".join(flags)

	enemy_info.text = "Deck: %d\nDiscard: %d" % [state.decks[1].size(), state.discards[1].size()]
	player_info.text = "Deck: %d   Discard: %d" % [state.decks[0].size(), state.discards[0].size()]
	for c in hearts_holder.get_children():
		c.queue_free()
	hearts_holder.add_child(UI.hearts(Game.run.hearts, Game.run.max_hearts, 36))

	_clear(enemy_hand_box)
	enemy_hand_box.add_theme_constant_override("separation", 10 if state.hands[DuelState.NPC].size() <= 7 else -20)
	for c in state.hands[DuelState.NPC]:
		enemy_hand_box.add_child(CardView.create(c, {"small": true, "mod": int(state.hand_mods.get(c.uid, 0))}))

	_render_player_hand()
	_render_timeline()
	_render_slots()
	_update_controls()


## Hand cards are only clickable/draggable if built during the PICK phase.
func _render_player_hand() -> void:
	_clear(player_hand_box)
	var compact: bool = state.hands[DuelState.PLAYER].size() > 5
	for c in state.hands[DuelState.PLAYER]:
		if c.uid == selected_uid:
			continue
		var v := CardView.create(c, {"draggable": phase == Phase.PICK, "small": compact, "mod": int(state.hand_mods.get(c.uid, 0))})
		v.pressed.connect(func(view): _select(view.card.uid))
		player_hand_box.add_child(v)


func _render_timeline(changed: Array = [], newest: int = -1) -> void:
	_clear(timeline_box)
	var rs := DuelRules.results(state)
	for i in state.skirmishes.size():
		var sk: SkirmishRecord = state.skirmishes[i]
		var col := UI.vbox(4)
		col.add_theme_constant_override("separation", 4)
		var tags := ""
		if sk.inverted:
			tags += "  inverted"
		if sk.forced != DuelState.NONE:
			tags += "  rewritten"
		var head := UI.label("#%d%s" % [i + 1, tags], 15, UI.GOLD if tags != "" else UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		if sk.forced != DuelState.NONE:
			head.mouse_filter = Control.MOUSE_FILTER_STOP
			head.tooltip_text = "An ability fixed the result of this skirmish, regardless of power."
		col.add_child(head)
		var nv := CardView.create(sk.cards[1], {"small": true, "mod": sk.mods[1]})
		col.add_child(nv)
		col.add_child(_result_marker(rs[i]))
		var pv := CardView.create(sk.cards[0], {"small": true, "mod": sk.mods[0]})
		col.add_child(pv)
		if rs[i] == DuelState.PLAYER:
			nv.modulate = Color(0.6, 0.6, 0.65)
		elif rs[i] == DuelState.NPC:
			pv.modulate = Color(0.6, 0.6, 0.65)
		timeline_box.add_child(col)
		if changed.has(i):
			col.modulate = Color(2.0, 1.8, 0.8)
			create_tween().tween_property(col, "modulate", Color.WHITE, 1.2)
		elif i == newest:
			col.modulate = Color(1, 1, 1, 0)
			create_tween().tween_property(col, "modulate", Color.WHITE, 0.3)
	await get_tree().process_frame
	timeline_scroll.scroll_horizontal = int(timeline_box.size.x)


func _result_marker(r: int) -> Control:
	var h := UI.hbox(4)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.custom_minimum_size = Vector2(CardView.SIZE_SMALL.x, 34)
	var txt := "TIE"
	var col := UI.TIE
	if r == DuelState.PLAYER:
		txt = "YOU"
		col = UI.GOOD
	elif r == DuelState.NPC:
		txt = "FOE"
		col = UI.BAD
	if r != DuelState.TIE:
		var star := UI.icon("star_token", 26)
		h.add_child(star)
	h.add_child(UI.label(txt, 20, col))
	return h


func _render_slots() -> void:
	if selected_uid >= 0:
		var c := _hand_card(selected_uid)
		if c != null:
			player_slot.set_content(CardView.create(c, {"mod": int(state.hand_mods.get(c.uid, 0))}))
	else:
		player_slot.set_content(UI.label("Drop a\ncard here", 18, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	if phase != Phase.RESOLVING:
		enemy_slot.set_content(UI.label("Waiting", 18, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))


func _update_controls() -> void:
	if play_button == null:
		return
	play_button.disabled = phase != Phase.PICK or selected_uid < 0
	player_slot.accepting = phase == Phase.PICK
	player_slot.highlight(phase == Phase.PICK and selected_uid >= 0)
	match phase:
		Phase.PICK:
			phase_banner.text = "Choose a card" if selected_uid < 0 else "Ready: press Play"
		Phase.RESOLVING:
			phase_banner.text = "Resolving..."
		Phase.OVER:
			phase_banner.text = "Duel over"
		_:
			phase_banner.text = ""


func _clear(c: Node) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()


func _hand_card(uid: int) -> CardInstance:
	for c in state.hands[DuelState.PLAYER]:
		if c.uid == uid:
			return c
	return null


# --- Input & flow ---------------------------------------------------------------

func _select(uid: int) -> void:
	if phase != Phase.PICK:
		return
	if uid >= 0 and _hand_card(uid) == null:
		return
	selected_uid = uid
	_render()


func _on_slot_clicked() -> void:
	if phase == Phase.PICK and selected_uid >= 0:
		_select(-1)


func _on_play() -> void:
	if phase != Phase.PICK or selected_uid < 0:
		return
	phase = Phase.RESOLVING
	_update_controls()
	# The AI commits without seeing the player's face-down card.
	var npc_uid := NpcAI.choose(state, DuelState.NPC, ai_profile, ai_rng)
	var player_card := _hand_card(selected_uid)
	var npc_card: CardInstance = null
	for c in state.hands[DuelState.NPC]:
		if c.uid == npc_uid:
			npc_card = c
	enemy_slot.set_content(CardView.create(null, {"face_down": true}))
	player_slot.set_content(CardView.create(null, {"face_down": true}))
	await _wait(0.45)
	# Reveal: flip both cards.
	await _flip(enemy_slot, npc_card)
	await _flip(player_slot, player_card)
	await _wait(0.35)

	var before := DuelRules.results(state)
	var played := selected_uid
	selected_uid = -1
	DuelRules.play(state, played, npc_uid)
	var after := DuelRules.results(state)
	var changed := []
	for i in before.size():
		if before[i] != after[i]:
			changed.append(i)
	await _play_log()
	_render()
	_render_timeline(changed, state.skirmishes.size() - 1)
	enemy_slot.set_content(UI.label("Waiting", 18, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	if Game.shots_dir != "" and state.skirmishes.size() in [2, 4]:
		await _wait(1.3)
		await Game.shot("duel_skirmish%d" % state.skirmishes.size())

	if state.is_over():
		_end_duel()
		return
	phase = Phase.PICK
	_render_player_hand()  # rebuild so the cards become clickable/draggable
	_update_controls()
	if Game.autopilot:
		_autoplay_pick()


func _flip(slot: DropSlot, c: CardInstance) -> void:
	var tw := create_tween()
	slot.pivot_offset = slot.size / 2
	tw.tween_property(slot, "scale:x", 0.0, 0.12)
	await tw.finished
	slot.set_content(CardView.create(c, {"mod": int(state.hand_mods.get(c.uid, 0))}) if c != null else null)
	var tw2 := create_tween()
	tw2.tween_property(slot, "scale:x", 1.0, 0.12)
	await tw2.finished


func _play_log() -> void:
	while _log_seen < state.log.size():
		var e: Dictionary = state.log[_log_seen]
		_log_seen += 1
		_add_log_line(e)
		match str(e["type"]):
			"win":
				Audio.play("win" if int(e["side"]) == DuelState.PLAYER else "lose")
				await _wait(0.25)
			"tie":
				Audio.play("tie")
				await _wait(0.25)
			"ability", "delayed":
				Audio.play("ability")
				await _wait(0.3)
			"rewrite":
				await _wait(0.3)


func _add_log_line(e: Dictionary) -> void:
	var col := UI.TEXT
	match int(e.get("side", -1)):
		DuelState.PLAYER: col = Color("#bfe6c4")
		DuelState.NPC: col = Color("#f0b9b2")
	if str(e["type"]) == "rewrite":
		col = UI.GOLD
	var l := UI.wrap_label(str(e["text"]), 15, col, 380)
	log_box.add_child(l)


func _end_duel() -> void:
	phase = Phase.OVER
	_update_controls()
	var won := state.winner == DuelState.PLAYER
	await _wait(0.6)
	var line := str(trainer.get("lose_line" if won else "win_line", ""))
	await DialogueBox.show_lines(self, str(trainer["name"]), str(trainer.get("portrait", "")), [line] if line != "" else [])
	var layer := UI.overlay(self, 0.6)
	var p := UI.panel()
	var v := UI.vbox(16)
	p.add_child(v)
	v.add_child(UI.label("Victory!" if won else "Defeat", 56, UI.GOLD if won else UI.BAD, HORIZONTAL_ALIGNMENT_CENTER))
	var reason := ""
	match state.end_reason:
		"points": reason = "First to %d points." % state.threshold
		"deck_out": reason = "%s ran out of cards." % ("Your opponent" if won else "You")
		"both_deck_out": reason = "Both decks ran out; most points wins."
		"ability": reason = "An ability decided the duel."
	v.add_child(UI.label(reason, 22, UI.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	if not won and not Game.quick_duel:
		var left := Game.run.hearts - 1
		v.add_child(UI.label("You lose a heart (%d left)." % maxi(0, left), 22, UI.BAD, HORIZONTAL_ALIGNMENT_CENTER))
	var b := UI.button("Continue", func(): Game.on_duel_finished(won), 28, Vector2(320, 64))
	v.add_child(b)
	UI.center(layer, p)
	if Game.autopilot:
		print("[autopilot] duel vs %s: %s (%s) after %d skirmishes" % [trainer["id"], "WON" if won else "LOST", state.end_reason, state.skirmishes.size()])
		Game.on_duel_finished(won)


func _banner(text: String) -> void:
	var l := UI.label(text, 96, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	l.set_anchors_preset(Control.PRESET_CENTER)
	l.position = Vector2(560, 420)
	l.size = Vector2(800, 140)
	add_child(l)
	var tw := create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)


func _show_rules() -> void:
	var layer := UI.overlay(self, 0.8)
	var p := UI.panel()
	var v := UI.vbox(10)
	p.add_child(v)
	v.add_child(UI.label("How a duel works", 34, UI.GOLD))
	for line in [
		"Both sides secretly pick a card, then both are revealed.",
		"Higher power wins the skirmish and scores a point.",
		"The LOSING card's Lose ability triggers. Win abilities trigger for the winner.",
		"Ties: no point, and no ability triggers.",
		"Abilities can change past skirmishes; the score is always recounted.",
		"First to %d points wins the duel." % state.threshold,
		"Both sides draw 1 card after each skirmish.",
		"A side that has to draw from an empty deck loses.",
		"Both hands are visible. The opponent cannot see your face-down card.",
	]:
		v.add_child(UI.wrap_label("- " + line, 22, UI.TEXT, 900))
	v.add_child(UI.button("Close", func(): layer.queue_free(), 24, Vector2(200, 50)))
	UI.center(layer, p)


func _wait(t: float) -> void:
	if Game.autopilot and Game.shots_dir == "":
		t = 0.01
	if not is_inside_tree():
		return
	await get_tree().create_timer(t).timeout


func _autoplay_pick() -> void:
	await _wait(0.05)
	if phase != Phase.PICK:
		return
	_select(NpcAI.choose(state, DuelState.PLAYER, "tactical", ai_rng))
	if Game.shots_dir != "" and state.skirmishes.size() == 1:
		await _wait(0.4)
		await Game.shot("duel_selected")
	_on_play()
