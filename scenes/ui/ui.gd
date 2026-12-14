class_name UI
extends RefCounted
## Shared look-and-feel helpers. All screens are built in code from these.

const BG := Color("#151724")
const PANEL := Color("#23273a")
const PANEL_LIGHT := Color("#2f3450")
const BORDER := Color("#4a5175")
const TEXT := Color("#ece8d9")
const MUTED := Color("#9a9cb0")
const GOLD := Color("#e8c170")
const GOOD := Color("#7fd18b")
const BAD := Color("#e46a5e")
const TIE := Color("#b9b9c9")

const RARITY_COLORS := {
	"starter": Color("#8c8f9e"),
	"common": Color("#d9d6c8"),
	"uncommon": Color("#5fa8e8"),
	"rare": Color("#e8c170"),
	"boss": Color("#e05a7a"),
}
const REGION_COLORS := {
	"neutral": Color("#3b4060"),
	"past": Color("#4d4180"),
	"future": Color("#24607a"),
	"fracture": Color("#7a3427"),
	"inverted": Color("#2f6b3a"),
	"boss": Color("#5a1f33"),
}

static var _font: Font
static var _tex_cache := {}


static func font() -> Font:
	if _font == null:
		_font = load("res://assets/pixel_rpg.ttf")
	return _font


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 22
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("normal", "Button", box(PANEL_LIGHT, BORDER, 2, 6))
	t.set_stylebox("hover", "Button", box(Color("#3b4266"), GOLD, 2, 6))
	t.set_stylebox("pressed", "Button", box(Color("#1d2033"), GOLD, 2, 6))
	t.set_stylebox("disabled", "Button", box(Color("#1d2030"), Color("#2c3048"), 2, 6))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color("#5d6078"))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, BORDER, 2, 8))
	t.set_stylebox("panel", "Panel", box(PANEL, BORDER, 2, 8))
	t.set_stylebox("panel", "TooltipPanel", box(Color("#101220"), GOLD, 2, 4))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", 18)
	return t


static func box(bg: Color, border: Color = BORDER, border_w: int = 2, radius: int = 6, pad: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s


static func label(text: String, size: int = 22, color: Color = TEXT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func wrap_label(text: String, size: int = 20, color: Color = TEXT, width: float = 400.0) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


static func button(text: String, cb: Callable, size: int = 24, min_size: Vector2 = Vector2(0, 0)) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = min_size
	b.pressed.connect(cb)
	b.pressed.connect(func(): Audio.click())
	return b


static func tex(name: String) -> Texture2D:
	if name == "":
		return null
	if not _tex_cache.has(name):
		var path := "res://assets/%s.png" % name if not name.begins_with("res://") else name
		_tex_cache[name] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[name]


static func icon(name: String, px: int = 48) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex(name)
	r.custom_minimum_size = Vector2(px, px)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func panel(bg: Color = PANEL, border: Color = BORDER) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, border, 2, 8, 12))
	return p


static func vbox(sep: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func place(c: Control, pos: Vector2, size: Vector2 = Vector2.ZERO) -> Control:
	c.position = pos
	if size != Vector2.ZERO:
		c.size = size
	return c


## Full-screen background used by every screen.
static func background(parent: Control, tint: Color = Color(0.35, 0.35, 0.45)) -> void:
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	var art := TextureRect.new()
	art.texture = tex("background")
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.modulate = tint
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)


## Row of heart icons.
static func hearts(current: int, maximum: int, px: int = 40) -> HBoxContainer:
	var h := hbox(4)
	for i in maximum:
		var r := icon("player_heart", px)
		if i >= current:
			r.modulate = Color(0.25, 0.25, 0.3, 0.8)
		h.add_child(r)
	return h


static func relic_icon(id: String, px: int = 40) -> Control:
	var d := GameData.relic(id)
	var r := icon(str(d.get("icon", "")), px)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	r.tooltip_text = "%s\n%s" % [str(d.get("name", id)), str(d.get("text", ""))]
	return r


## A dimmed full-screen layer for overlays; returns the layer.
static func overlay(parent: Node, alpha: float = 0.75) -> Control:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, alpha)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	parent.add_child(layer)
	return layer


## Centers a control inside a full-rect parent.
static func center(parent: Control, c: Control) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.add_child(c)
	parent.add_child(cc)
	return cc


static func region_color(region_id: String) -> Color:
	return Color(str(GameData.region(region_id).get("color", "#888888")))
