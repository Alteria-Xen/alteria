## Phone-controller lobby: a QR code (and room code) for the phones, and the two seats.
## Players pick their characters on their phones; the battle starts once both have picked.
class_name CouchScreen
extends Control

var main
var couch: CouchHost
var _qr: TextureRect
var _qr_wait: Label
var _url: LinkButton
var _code: Label
var _status: Label
var _seats: Array[Label] = []
var _seat_panels: Array[PanelContainer] = []
var _free: Array[Button] = []
var _qr_for := ""


func _init(m) -> void:
	main = m
	couch = m.couch


func _ready() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)

	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", Style.box(Style.GLASS, Color.TRANSPARENT, 0, 0, 10))
	root.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	bar.add_child(row)
	var back := Button.new()
	back.text = "← Menu"
	back.pressed.connect(main.show_menu)
	row.add_child(back)
	var t := Style.title("Phones as controllers", 26)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t)

	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(center)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 48)
	center.add_child(body)

	# the QR code
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 12)
	body.add_child(left)
	var qp := PanelContainer.new()
	qp.add_theme_stylebox_override("panel", Style.box(Color.WHITE, Style.GOLD2, 16, 3, 14))
	qp.custom_minimum_size = Vector2(420, 420)
	left.add_child(qp)
	_qr = TextureRect.new()
	_qr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_qr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_qr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	qp.add_child(_qr)
	_qr_wait = Style.label("Setting up…", 22, Color("333344"))
	_qr_wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_qr_wait.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	qp.add_child(_qr_wait)
	_code = Style.title("", 34, Style.GOLD1)
	_code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(_code)
	_url = LinkButton.new()
	_url.add_theme_font_size_override("font_size", 14)
	_url.add_theme_color_override("font_color", Style.MUTED)
	_url.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_url.pressed.connect(func(): OS.shell_open(couch.pad_url()))
	left.add_child(_url)

	# how to join, and the seats
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 14)
	right.custom_minimum_size.x = 460
	body.add_child(right)
	right.add_child(Style.title("Scan to join", 30, Style.GOLD2))
	var how := Style.label("Each player scans the QR code with their phone's camera (or opens the link and types the room code). Pick your character on your phone. The battle starts when both players have picked, and you play your moves in secret on your phones.", 17, Style.INK)
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(how)
	for i in 2:
		var col := Style.P1 if i == 0 else Style.P2
		var sp := PanelContainer.new()
		right.add_child(sp)
		_seat_panels.append(sp)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		sp.add_child(h)
		var tag := PanelContainer.new()
		tag.add_theme_stylebox_override("panel", Style.box(col, Color.TRANSPARENT, 6, 0, 6))
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tag.add_child(Style.label("P%s" % (i + 1), 18, Color("0c0a18")))
		h.add_child(tag)
		var l := Style.label("", 17, Style.INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
		_seats.append(l)
		var fb := Button.new()
		fb.text = "Free this seat"
		fb.tooltip_text = "Disconnect this phone so another one can join"
		fb.pressed.connect(couch.free_seat.bind(i))
		h.add_child(fb)
		_free.append(fb)
	_status = Style.label("", 16, Style.MUTED)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_status)
	var hint := Style.label("Phones need an internet connection. If a phone can't connect, put it on the same Wi-Fi as this computer.", 14, Style.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(hint)

	couch.changed.connect(_refresh)
	couch.status.connect(_on_status)
	_refresh()


func _on_status(text: String, bad: bool) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", Style.BAD if bad else Style.MUTED)


func _refresh() -> void:
	if not is_inside_tree():
		return
	if couch.online:
		var url := couch.pad_url()
		if _qr_for != url:
			_qr_for = url
			_qr.texture = QR.texture(url)
			Fx.pop(_qr, 0.9, 0.3, false)
		_qr_wait.visible = false
		_code.text = "Room code  " + couch.code.to_upper()
		_url.text = url.replace("https://", "")
	else:
		_qr.texture = null
		_qr_wait.visible = true
		_code.text = ""
		_url.text = ""
	for i in 2:
		var on := couch.is_open(i)
		var pick: String = main.picks[i]
		var t: String
		if not on:
			t = "Phone disconnected. Scan again to reconnect." if couch.tokens[i] != null else "Waiting for a phone…"
		elif pick != "":
			var art := Cards.skin_art(pick, main.skins[i])
			t = "✓ Picked " + str(art.get("name", Cards.get_card(pick).name))
		else:
			t = "Connected · picking a character…"
		_seats[i].text = t
		_free[i].visible = on or couch.tokens[i] != null
		var col := Style.P1 if i == 0 else Style.P2
		_seat_panels[i].add_theme_stylebox_override("panel", Style.box(Color(col, 0.16 if on else 0.05), Color(col, 0.9 if on else 0.3), 12, 2, 14))
