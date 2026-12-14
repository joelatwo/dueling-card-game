class_name CardView
extends PanelContainer
## Displays one CardInstance. Purely visual: it never changes game state.

signal pressed(view: CardView)

const SIZE_NORMAL := Vector2(180, 252)
const SIZE_SMALL := Vector2(132, 186)

var card: CardInstance
var face_down := false
var small := false
var mod := 0              # temporary modifier to show (effective = base + mod)
var draggable := false
var selectable := false   # hover feedback and click
var dimmed := false

var _power_label: Label


static func create(c: CardInstance, opts: Dictionary = {}) -> CardView:
	var v := CardView.new()
	v.card = c
	v.face_down = bool(opts.get("face_down", false))
	v.small = bool(opts.get("small", false))
	v.mod = int(opts.get("mod", 0))
	v.draggable = bool(opts.get("draggable", false))
	v.selectable = bool(opts.get("selectable", false)) or v.draggable
	v.dimmed = bool(opts.get("dimmed", false))
	v._build()
	return v


func _build() -> void:
	var sz := SIZE_SMALL if small else SIZE_NORMAL
	custom_minimum_size = sz
	size = sz
	pivot_offset = sz / 2
	mouse_filter = Control.MOUSE_FILTER_STOP if (selectable or not face_down) else Control.MOUSE_FILTER_IGNORE
	if face_down or card == null:
		_build_back()
		return
	var d := card.def
	var border: Color = UI.RARITY_COLORS.get(d.rarity, UI.TEXT)
	var bg: Color = UI.REGION_COLORS.get(d.region, UI.PANEL)
	add_theme_stylebox_override("panel", UI.box(bg, border, 3 if card.upgraded else 2, 8, 6 if small else 8))

	var v := UI.vbox(2 if small else 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)

	var top := UI.hbox(4)
	v.add_child(top)
	var name_l := UI.label(card.display_name(), 15 if small else 18, UI.GOLD if card.upgraded else UI.TEXT)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(name_l)
	_power_label = UI.label("", 26 if small else 32, UI.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	top.add_child(_power_label)
	set_mod(mod)

	var art := UI.icon(d.art, 52 if small else 72)
	v.add_child(art)

	var txt := UI.label(card.text(), 12 if small else 15, UI.TEXT)
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	txt.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	v.add_child(txt)

	if not small:
		var foot := UI.label("%s %s" % [d.rarity.capitalize(), "" if d.region == "neutral" else "- " + d.region.capitalize()], 12, UI.RARITY_COLORS.get(d.rarity, UI.MUTED))
		v.add_child(foot)

	tooltip_text = _tooltip()
	if dimmed:
		modulate = Color(0.5, 0.5, 0.55)


func _build_back() -> void:
	add_theme_stylebox_override("panel", UI.box(Color("#2a1f45"), UI.GOLD, 2, 8, 8))
	var c := CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	var v := UI.vbox(6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(v)
	v.add_child(UI.icon("tile_0126", 56 if small else 80))
	v.add_child(UI.label("?", 32, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER))


func set_mod(m: int) -> void:
	mod = m
	if _power_label == null:
		return
	var eff := maxi(0, card.base_power() + mod)
	_power_label.text = str(eff)
	var col := UI.TEXT
	if mod > 0:
		col = UI.GOOD
	elif mod < 0:
		col = UI.BAD
	_power_label.add_theme_color_override("font_color", col)


func _tooltip() -> String:
	var t := "%s  (power %d)\n%s" % [card.display_name(), card.base_power(), card.text()]
	var notes := []
	for k in CardText.GLOSSARY:
		if card.text().contains(k + ":") or card.text().to_lower().contains(str(k).to_lower()):
			notes.append("%s - %s" % [k, CardText.GLOSSARY[k]])
	if not notes.is_empty():
		t += "\n\n" + "\n".join(notes)
	return t


func _gui_input(event: InputEvent) -> void:
	if not selectable:
		return
	# Select on release so press-and-move can start a drag instead.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if Rect2(Vector2.ZERO, size).has_point(event.position):
			pressed.emit(self)
			accept_event()


func _notification(what: int) -> void:
	if not selectable:
		return
	if what == NOTIFICATION_MOUSE_ENTER:
		create_tween().tween_property(self, "scale", Vector2(1.06, 1.06), 0.08)
		z_index = 5
	elif what == NOTIFICATION_MOUSE_EXIT:
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.08)
		z_index = 0


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not draggable or card == null:
		return null
	var preview := CardView.create(card, {"mod": mod})
	preview.modulate.a = 0.85
	var holder := Control.new()
	holder.add_child(preview)
	preview.position = -preview.size / 2
	set_drag_preview(holder)
	return {"card_uid": card.uid}
