class_name DropSlot
extends PanelContainer
## A face-down play slot. Accepts a dragged card from the hand.

signal card_dropped(uid: int)
signal clicked

var accepting := true


func _ready() -> void:
	custom_minimum_size = CardView.SIZE_NORMAL
	add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0.35), UI.BORDER, 2, 8))


func highlight(on: bool) -> void:
	add_theme_stylebox_override("panel", UI.box(Color(0, 0, 0, 0.35), UI.GOLD if on else UI.BORDER, 3 if on else 2, 8))


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return accepting and typeof(data) == TYPE_DICTIONARY and data.has("card_uid")


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	card_dropped.emit(int(data["card_uid"]))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		clicked.emit()


func set_content(c: Control) -> void:
	for ch in get_children():
		ch.queue_free()
	if c != null:
		add_child(c)
