## The whole game window: background, the current screen, and the card zoom overlay.
## Screens: menu -> character select (P1, then P2) -> battle.
extends Control

var mode := "pvp"  # "pvp" (one keyboard), "ai", "aieasy", "couch" (phones)
var picks := ["", ""]
var skins := [0, 0]
var screen: Control
var _zoom: Control
var _confirm: Control  # "Leave this match?" on a phone
var arena: Arena
var couch: CouchHost  # phone controllers; lives across screens
var online: Online  # online play with a room code; lives across screens


func _ready() -> void:
	if Phone.on:
		Phone.setup(self)
	theme = Style.make_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	arena = Arena.new()
	add_child(arena)
	Cards.load_all()
	couch = CouchHost.new(self)
	add_child(couch)
	online = Online.new(self)
	add_child(online)
	show_menu()
	if Phone.on:
		resized.connect(_fit_screen)


## Phone: keeps the current screen clear of the camera notch.
func _fit_screen() -> void:
	var m := Phone.safe_margins(self)
	screen.offset_top = m.x
	screen.offset_bottom = -m.y


func vs_ai() -> bool:
	return mode == "ai" or mode == "aieasy"


func set_screen(c: Control) -> void:
	if screen:
		# the old screen fades out while the new one fades in
		var old := screen
		old.mouse_filter = Control.MOUSE_FILTER_IGNORE
		old.process_mode = Node.PROCESS_MODE_DISABLED
		var tw := create_tween()
		tw.tween_property(old, "modulate:a", 0.0, 0.15)
		tw.tween_callback(old.queue_free)
	screen = c
	c.modulate.a = 0
	create_tween().tween_property(c, "modulate:a", 1.0, 0.25)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	if Phone.on:
		_fit_screen()
		close_zoom()
		_close_confirm()
	add_child(c)
	if _zoom:
		move_child(_zoom, -1)


func show_menu() -> void:
	if couch.active:
		couch.stop()
	if online.on and not online.leaving:
		online.leave()
	if mode == "online":
		mode = "pvp"
	arena.set_mode("menu")
	set_screen(MenuScreen.new(self))


## The phone-controller lobby: QR code, room code and the two seats.
## fresh: start a new room (from the menu); otherwise keep the room and phones.
func show_couch(fresh := false) -> void:
	if fresh or not couch.active:
		couch.start()
	arena.set_mode("select")
	set_screen(CouchScreen.new(self))


## Online play: create or join a room. waiting: the "waiting for your opponent" screen.
func show_online(waiting := false) -> void:
	arena.set_mode("select")
	set_screen(OnlineScreen.new(self, waiting))


func start_select(who: int) -> void:
	arena.set_mode("select")
	set_screen(SelectScreen.new(self, who))


func start_battle() -> void:
	arena.set_mode("battle")
	set_screen(BattleScreen.new(self))


## Shows a card large in the middle of the screen; a click anywhere closes it.
func zoom(id: String, skin := 0) -> void:
	close_zoom()
	_zoom = ColorRect.new()
	_zoom.color = Color(0, 0, 0, 0.7)
	_zoom.set_anchors_preset(Control.PRESET_FULL_RECT)
	_zoom.mouse_filter = Control.MOUSE_FILTER_STOP
	var cv := CardView.new(id, skin)
	cv.foil = 1.0
	cv.idle_sway = true
	cv.set_element(Cards.get_card(id).get("element"))
	cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	cv.offset_top = 40
	cv.offset_bottom = -40
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zoom.add_child(cv)
	# on a phone, close when the finger lifts, so the same tap can't also press what is underneath
	_zoom.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed != Phone.on: close_zoom())
	add_child(_zoom)
	_zoom.modulate.a = 0
	create_tween().tween_property(_zoom, "modulate:a", 1.0, 0.15)
	Fx.defer(cv, Fx.pop.bind(0.85, 0.3, false))


func close_zoom() -> void:
	if _zoom:
		_zoom.queue_free()
		_zoom = null


## Android's back button (or swipe), and the back arrows of the phone screens.
func go_back() -> void:
	if _zoom:
		close_zoom()
	elif _confirm:
		_close_confirm()
	elif screen.has_method("close_sheet") and screen.close_sheet():
		pass
	elif screen is MenuScreen:
		get_tree().quit()
	elif screen is BattleScreen and screen.phase != "over":
		_ask_leave("Leave this match?", screen.leave)
	elif screen is BattleScreen:
		screen.leave()
	elif online.on:
		_ask_leave("Leave the room?", show_menu)
	else:
		show_menu()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and screen:
		go_back()


func _ask_leave(text: String, f: Callable) -> void:
	_confirm = ColorRect.new()
	_confirm.color = Color(0, 0, 0, 0.75)
	_confirm.set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm.add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	center.add_child(v)
	var t := Style.title(text, 28)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var stay := Style.gold_button("Keep playing")
	stay.custom_minimum_size = Vector2(320, 60)
	stay.pressed.connect(_close_confirm)
	v.add_child(stay)
	var go := Style.gold_button("Leave", "", true)
	go.custom_minimum_size = Vector2(320, 60)
	go.pressed.connect(func():
		_close_confirm()
		f.call())
	v.add_child(go)
	add_child(_confirm)


func _close_confirm() -> void:
	if _confirm:
		_confirm.queue_free()
		_confirm = null


func _unhandled_input(e: InputEvent) -> void:
	if _zoom and e is InputEventKey and e.pressed:
		close_zoom()
		get_viewport().set_input_as_handled()
