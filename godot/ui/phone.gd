## The phone version of the screens (Android app): portrait, touch, no keyboard.
## On automatically on a phone. To see it on a computer, run the game with `-- --phone`.
class_name Phone

const BASE := Vector2i(480, 800)  # the layout is at least this big, whatever the screen's pixels

static var on: bool = OS.has_feature("mobile") or "--phone" in OS.get_cmdline_user_args()


static func setup(main: Control) -> void:
	var w := main.get_window()
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	w.content_scale_size = BASE
	Engine.max_fps = 60  # saves battery on 90 and 120 Hz screens
	# Touches on these must also reach the list they sit in, or it can't be dragged.
	main.get_tree().node_added.connect(func(n):
		if n is BaseButton or n is PanelContainer or n is RichTextLabel:
			n.mouse_filter = Control.MOUSE_FILTER_PASS)
	# Emoji come with the app: phones draw their own differently, or not at all.
	var extra: Array[Font] = [preload("res://ui/fonts/Inter-subset.otf"), preload("res://ui/fonts/NotoColorEmoji-subset.ttf")]
	Style.body_font.fallbacks = extra
	Style.title_font.fallbacks = extra


## Space to keep free for the camera notch and rounded corners: x at the top, y at the bottom.
static func safe_margins(c: Control) -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var win := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	if win.y <= 0 or safe.size.y <= 0:
		return Vector2.ZERO
	var k := c.get_viewport_rect().size.y / win.y
	return Vector2(maxf(0, safe.position.y), maxf(0, win.y - safe.end.y)) * k


## A keyboard hint like "  [Space]", which means nothing on a phone.
static func key(k: String) -> String:
	return "" if on else "  [%s]" % k


## A row of buttons; stacked on a phone, where they don't fit side by side.
static func row() -> BoxContainer:
	var b := BoxContainer.new()
	b.vertical = on
	b.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_theme_constant_override("separation", 12)
	return b
