class_name DialogueBox
extends Control
## Handheld-RPG style text box with typewriter text. Click / Enter / Space advances.
##   await DialogueBox.show_lines(self, "Name", "tile_0084", ["Line 1", "Line 2"])

signal finished

const CHARS_PER_SEC := 60.0

var _lines: Array = []
var _i := 0
var _text: Label
var _shown := 0.0
var _hint: Label


static func show_lines(parent: Node, speaker: String, portrait: String, lines: Array) -> void:
	if lines.is_empty():
		return
	var d := DialogueBox.new()
	d.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(d)
	d._setup(speaker, portrait, lines)
	if Game.autopilot:
		if Game.shots_dir != "":
			await d.get_tree().create_timer(1.5).timeout
			await Game.shot("dialogue")
		d._finish_now()
	await d.finished
	d.queue_free()


func _setup(speaker: String, portrait: String, lines: Array) -> void:
	_lines = lines
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var p := UI.panel(Color("#f2ecd6"), Color("#2a2433"))
	p.add_theme_stylebox_override("panel", UI.box(Color("#f2ecd6"), Color("#2a2433"), 6, 4, 20))
	p.position = Vector2(260, 760)
	p.size = Vector2(1400, 260)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)
	var h := UI.hbox(24)
	p.add_child(h)
	var port := UI.icon(portrait, 160)
	h.add_child(port)
	var v := UI.vbox(10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(UI.label(speaker, 28, Color("#7a3b2e")))
	_text = UI.wrap_label("", 26, Color("#2a2433"), 1100)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_text)
	_hint = UI.label("click to continue", 16, Color("#8a8296"), HORIZONTAL_ALIGNMENT_RIGHT)
	v.add_child(_hint)
	_show(0)


func _show(i: int) -> void:
	_i = i
	_shown = 0.0
	_text.text = str(_lines[i])
	_text.visible_characters = 0


func _process(delta: float) -> void:
	if _text == null:
		return
	if _text.visible_characters >= 0 and _text.visible_characters < _text.text.length():
		_shown += delta * CHARS_PER_SEC
		_text.visible_characters = int(_shown)
	else:
		_text.visible_characters = -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		_advance()
		get_viewport().set_input_as_handled()


func _advance() -> void:
	if _text.visible_characters != -1 and _text.visible_characters < _text.text.length():
		_text.visible_characters = -1
		return
	if _i + 1 < _lines.size():
		_show(_i + 1)
	else:
		finished.emit()


func _finish_now() -> void:
	(func(): finished.emit()).call_deferred()
