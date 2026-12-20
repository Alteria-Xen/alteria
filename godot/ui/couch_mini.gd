## A small QR code and room code in the battle's top bar, for phones that need to rejoin.
## Turns red and says who should scan when a phone has dropped.
class_name CouchMini
extends HBoxContainer

var couch: CouchHost
var _qr: TextureRect
var _l: Label


func _init(c: CouchHost) -> void:
	couch = c


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var qp := PanelContainer.new()
	qp.add_theme_stylebox_override("panel", Style.box(Color.WHITE, Color.TRANSPARENT, 4, 0, 2))
	add_child(qp)
	_qr = TextureRect.new()
	_qr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_qr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_qr.custom_minimum_size = Vector2(44, 44)
	_qr.texture = QR.texture(couch.pad_url())
	qp.add_child(_qr)
	_l = Style.label("", 15, Style.MUTED)
	_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_l)
	couch.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	if not is_inside_tree():
		return
	var lost := []
	for i in 2:
		if not couch.is_open(i):
			lost.append(str(i + 1))
	if lost.is_empty():
		_l.text = "Room " + couch.code.to_upper()
		_l.add_theme_color_override("font_color", Style.MUTED)
		_qr.custom_minimum_size = Vector2(44, 44)
	else:
		_l.text = "Player %s: scan to reconnect" % " & ".join(PackedStringArray(lost))
		_l.add_theme_color_override("font_color", Style.BAD)
		_qr.custom_minimum_size = Vector2(110, 110)
