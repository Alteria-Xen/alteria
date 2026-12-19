## Shows a card: its art, or a generated text card for cards without art.
## Keeps the card's shape (63 x 88) inside whatever space it gets.
class_name CardView
extends Control

const ASPECT := 636.0 / 901.0

signal clicked

var card_id := ""
var skin := 0
var _tex: TextureRect
var _gen: PanelContainer
static var _cache := {}


static func art_texture(id: String, skin_no := 0) -> Texture2D:
	var file = null
	var alt := Cards.skin_art(id, skin_no)
	if not alt.is_empty():
		file = alt.get("art")
	if file == null:
		file = Cards.get_card(id).get("art")
	if file == null:
		return null
	var path := "res://characters/%s/%s" % [id, file]
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]


func _init(id := "", skin_no := 0) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = false
	if id != "":
		show_card(id, skin_no)


func show_card(id: String, skin_no := 0) -> void:
	card_id = id
	skin = skin_no
	for c in get_children():
		c.queue_free()
	_tex = null
	_gen = null
	var tex := art_texture(id, skin_no)
	if tex:
		_tex = TextureRect.new()
		_tex.texture = tex
		_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_tex)
	else:
		_gen = _generated(Cards.get_card(id))
		add_child(_gen)
	_fit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_fit()


func _fit() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if _tex:
		_tex.position = Vector2.ZERO
		_tex.size = size
	if _gen:
		var w := minf(size.x, size.y * ASPECT)
		var h := w / ASPECT
		_gen.position = r.get_center() - Vector2(w, h) / 2
		_gen.size = Vector2(w, h)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit()


static func dodge_text(d: Dictionary) -> String:
	if d.has("chance"):
		return "Dodge %s%%" % roundi(d.chance * 100)
	if d.has("count"):
		return "%s guaranteed dodges" % d.count
	return "Guaranteed dodge, CD %s" % d.cd


static func block_text(c: Dictionary) -> String:
	if c.get("block") == null:
		return dodge_text(c.dodge) if c.get("dodge") else "No block"
	if c.get("block_uses"):
		return "%s block" % c.block_uses
	return "Block CD %s" % c.block


func _generated(c: Dictionary) -> PanelContainer:
	var p := PanelContainer.new()
	var col: Color = Style.CLASS_COLORS.get(c["class"], Color("8a74c9"))
	p.add_theme_stylebox_override("panel", Style.box(Color(0.08, 0.07, 0.16), col, 14, 3, 10))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.clip_contents = true
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var nm := Style.title(c.name, 18, Style.GOLD1)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(nm)
	v.add_child(Style.label("%s%s" % [c["class"], (" · " + c.element) if c.get("element") else ""], 13, col.lightened(0.3)))
	var hp = c.get("hp")
	v.add_child(Style.label("❤ %s%s" % [hp if hp != null else "—", ("   🛡 %s" % c.armor) if c.get("armor") else ""], 15))
	v.add_child(Style.label("✊%s  ✋%s  ✌️%s" % [c.get("R", "—"), c.get("P", "—"), c.get("S", "—")], 15))
	v.add_child(Style.label(block_text(c), 13, Style.MUTED))
	var t := Style.label(c.text, 12, Style.INK)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(t)
	return p
