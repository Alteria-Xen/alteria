## The whole game window: background, the current screen, and the card zoom overlay.
## Screens: menu -> character select (P1, then P2) -> battle.
extends Control

var mode := "pvp"  # "pvp" (one keyboard), "ai", "aieasy"
var picks := ["", ""]
var skins := [0, 0]
var screen: Control
var _zoom: Control


func _ready() -> void:
	theme = Style.make_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.material = ShaderMaterial.new()
	bg.material.shader = preload("res://ui/background.gdshader")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Cards.load_all()
	show_menu()


func vs_ai() -> bool:
	return mode == "ai" or mode == "aieasy"


func set_screen(c: Control) -> void:
	if screen:
		screen.queue_free()
	screen = c
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	if _zoom:
		move_child(_zoom, -1)


func show_menu() -> void:
	set_screen(MenuScreen.new(self))


func start_select(who: int) -> void:
	set_screen(SelectScreen.new(self, who))


func start_battle() -> void:
	set_screen(BattleScreen.new(self))


## Shows a card large in the middle of the screen; a click anywhere closes it.
func zoom(id: String, skin := 0) -> void:
	close_zoom()
	_zoom = ColorRect.new()
	_zoom.color = Color(0, 0, 0, 0.7)
	_zoom.set_anchors_preset(Control.PRESET_FULL_RECT)
	_zoom.mouse_filter = Control.MOUSE_FILTER_STOP
	var cv := CardView.new(id, skin)
	cv.set_anchors_preset(Control.PRESET_FULL_RECT)
	cv.offset_top = 40
	cv.offset_bottom = -40
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zoom.add_child(cv)
	_zoom.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: close_zoom())
	add_child(_zoom)


func close_zoom() -> void:
	if _zoom:
		_zoom.queue_free()
		_zoom = null


func _unhandled_input(e: InputEvent) -> void:
	if _zoom and e is InputEventKey and e.pressed:
		close_zoom()
		get_viewport().set_input_as_handled()
