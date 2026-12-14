extends Node
## Autoload "Game": owns the current run, meta-progression, saving and scene flow.

const SAVE_PATH := "user://run_save.json"
const META_PATH := "user://meta.json"
const TITLE := "Thief of Hours"
const SCENES := {
	"title": "res://scenes/run/title.tscn",
	"world": "res://scenes/run/world_map.tscn",
	"map": "res://scenes/run/hall.tscn",
	"duel": "res://scenes/duel/duel.tscn",
	"reward": "res://scenes/run/reward.tscn",
	"shop": "res://scenes/run/shop.tscn",
	"rest": "res://scenes/run/rest.tscn",
	"event": "res://scenes/run/event.tscn",
	"run_end": "res://scenes/run/run_end.tscn",
	"album": "res://scenes/run/album.tscn",
}

var run: RunState
var meta := {"album": {}, "runs": 0, "wins": 0, "max_ascension": 0, "best_regions": 0}
var pending := {}          # hand-off data for the next scene
var quick_duel := false
## Autopilot plays the game by itself through the real scenes (for headless smoke tests):
##   godot --headless --path . -- --autopilot
var autopilot := false
var autopilot_steps := 0
var autopilot_seed := 12345
var shots_dir := ""   # --shots=DIR: save a screenshot of every screen (needs a window, not --headless)
var _shot_n := 0
var autopilot_ascension := 0


func _ready() -> void:
	GameData.ensure_loaded()
	_load_meta()
	get_tree().root.theme = UI.make_theme()
	autopilot = OS.get_cmdline_user_args().has("--autopilot")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			autopilot_seed = int(a.trim_prefix("--seed="))
		elif a.begins_with("--shots="):
			shots_dir = a.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots_dir)
		elif a.begins_with("--ascension="):
			autopilot_ascension = int(a.trim_prefix("--ascension="))
	if autopilot:
		print("[autopilot] enabled")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--preview="):
			_preview(a.trim_prefix("--preview="))
	if OS.get_cmdline_user_args().has("--shot-once") and shots_dir != "":
		# Capture whatever scene was launched, then quit (for visual checks).
		await get_tree().create_timer(1.5).timeout
		await shot("scene")
		get_tree().quit(0)


func goto(key: String) -> void:
	if autopilot:
		autopilot_steps += 1
		print("[autopilot] -> %s" % key)
		if shots_dir != "" and autopilot_steps > 24:
			get_tree().quit(0)
			return
		if autopilot_steps > 400:
			print("[autopilot] step limit reached")
			get_tree().quit(2)
			return
	get_tree().change_scene_to_file.call_deferred(SCENES[key])
	if shots_dir != "":
		_delayed_shot(key)


## How long autopilot pauses on each screen (longer when taking screenshots).
func autopilot_wait() -> Signal:
	return get_tree().create_timer(1.6 if shots_dir != "" else 0.05).timeout


func _delayed_shot(key: String) -> void:
	await get_tree().create_timer(1.2).timeout
	shot(key)


func shot(label: String) -> void:
	if shots_dir == "":
		return
	await RenderingServer.frame_post_draw
	_shot_n += 1
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%03d_%s.png" % [shots_dir, _shot_n, label])


# --- Run lifecycle ------------------------------------------------------------

func new_run(ascension: int = 0, seed_value: int = -1) -> void:
	if seed_value < 0:
		seed_value = int(Time.get_unix_time_from_system() * 1000.0) % 2147483647
	run = RunState.create(seed_value, ascension)
	quick_duel = false
	meta["runs"] = int(meta.get("runs", 0)) + 1
	mark_seen_cards(run.deck)
	_save_meta()
	save_run()
	goto("world")


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func continue_run() -> void:
	var text := FileAccess.get_file_as_string(SAVE_PATH)
	var d = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY:
		push_error("Game: corrupt save")
		DirAccess.remove_absolute(SAVE_PATH)
		goto("title")
		return
	run = RunState.from_dict(d)
	quick_duel = false
	if run.region_id != "" and run.map.is_empty():
		RunLogic.enter_region(run, run.region_id)  # save from before regions were halls
	goto("map" if run.region_id != "" else "world")


func save_run() -> void:
	if run == null or quick_duel or autopilot:
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(run.to_dict()))


func clear_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


func start_quick_duel() -> void:
	run = RunState.create(int(Time.get_unix_time_from_system()) % 100000)
	quick_duel = true
	var region := str(RngUtil.pick(GameData.region_order, run.rng))
	run.region_id = region
	var tid := str(RngUtil.pick(GameData.region(region)["trainers"], run.rng))
	pending = {"trainer": tid, "node": -1, "kind": "trainer"}
	goto("duel")


# --- Navigation ----------------------------------------------------------------

func enter_region(region_id: String) -> void:
	RunLogic.enter_region(run, region_id)
	save_run()
	goto("map")


func enter_node(node_id: int) -> void:
	var n := RunLogic.node(run, node_id)
	var t := str(n.get("type", ""))
	pending = {"node": node_id, "kind": t}
	match t:
		"trainer", "elite", "leader":
			pending["trainer"] = RunLogic.trainer_for_node(run, n)
			save_run()
			goto("duel")
		"event":
			pending["event"] = RunLogic.pick_event(run)
			save_run()
			goto("event")
		"shop":
			var shop := RunLogic.generate_shop(run)
			for o in shop["offers"]:
				if o["kind"] == "card":
					mark_seen_ids([o["id"]])
			pending["shop"] = shop
			save_run()
			goto("shop")
		"rest":
			goto("rest")


func start_final_boss() -> void:
	pending = {"node": -1, "kind": "boss", "trainer": str(GameData.config.get("final_boss", ""))}
	goto("duel")


func on_duel_finished(won: bool) -> void:
	if quick_duel:
		quick_duel = false
		run = null
		goto("title")
		return
	var kind := str(pending.get("kind", "trainer"))
	if won:
		run.duels_won += 1
		if kind == "boss":
			run.final_boss_beaten = true
			finish_run(true)
			return
		var rewards := RunLogic.duel_rewards(run, kind)
		mark_seen_ids(rewards["cards"])
		if rewards["relic"] != "":
			run.add_relic(rewards["relic"])
		pending["rewards"] = rewards
		save_run()
		goto("reward")
	else:
		run.damage(1)
		if run.is_dead():
			finish_run(false)
			return
		if kind == "leader" or kind == "boss":
			# Leaders and the boss must be beaten: stay and try again.
			save_run()
			goto("map" if kind == "leader" else "world")
		else:
			finish_node()


## The current room is done: move onto it and route to the next screen.
func finish_node() -> void:
	var where := RunLogic.complete_node(run, int(pending.get("node", -1)))
	pending = {}
	save_run()
	match where:
		"map": goto("map")
		_: goto("world")


func finish_run(victory: bool) -> void:
	if victory:
		meta["wins"] = int(meta.get("wins", 0)) + 1
		meta["max_ascension"] = max(int(meta.get("max_ascension", 0)), mini(run.ascension + 1, RunLogic.ASCENSION_TEXT.size() - 1))
	meta["best_regions"] = max(int(meta.get("best_regions", 0)), run.regions_cleared.size())
	_save_meta()
	clear_save()
	pending = {"victory": victory}
	goto("run_end")


## Developer shortcut: open any screen with a sample run.
##   godot --path . -- --preview=event   (event | shop | rest | reward | duel | map | world | run_end)
func _preview(key: String) -> void:
	run = RunState.create(autopilot_seed)
	RunLogic.enter_region(run, "past")
	run.add_relic("cracked_hourglass")
	match key:
		"event":
			pending = {"node": -1, "event": RunLogic.pick_event(run)}
		"shop":
			pending = {"node": -1, "shop": RunLogic.generate_shop(run)}
		"reward":
			pending = {"node": -1, "kind": "elite", "rewards": RunLogic.duel_rewards(run, "elite")}
		"duel":
			pending = {"node": -1, "kind": "leader", "trainer": "past_leader"}
		"run_end":
			pending = {"victory": true}
	get_tree().change_scene_to_file.call_deferred(SCENES[key])


# --- Meta: card album -----------------------------------------------------------

func mark_seen_cards(cards: Array) -> void:
	var ids := []
	for c in cards:
		ids.append(c.def.id)
	mark_seen_ids(ids)


func mark_seen_ids(ids: Array) -> void:
	var album: Dictionary = meta.get("album", {})
	var changed := false
	for id in ids:
		if not album.has(str(id)):
			album[str(id)] = true
			changed = true
	meta["album"] = album
	if changed:
		_save_meta()


func _load_meta() -> void:
	if not FileAccess.file_exists(META_PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
	if typeof(d) == TYPE_DICTIONARY:
		for k in d:
			meta[k] = d[k]


func _save_meta() -> void:
	if autopilot:
		return
	var f := FileAccess.open(META_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(meta))
