## Colors, fonts and the look of panels and buttons.
class_name Style

const BG := Color("0c0a18")
const INK := Color("e8ebf7")
const MUTED := Color("a9b0cc")
const GOLD1 := Color("fff1b8")
const GOLD2 := Color("f2c14e")
const GOLD3 := Color("b9781c")
const GOLD4 := Color("6d410d")
const GLASS := Color(0.063, 0.055, 0.133, 0.88)
const GLASS2 := Color(0.11, 0.094, 0.22, 0.88)
const EDGE := Color(0.95, 0.76, 0.31, 0.35)
const P1 := Color("5fb4ff")
const P2 := Color("ff6f7d")
const GOOD := Color("6fdc8c")
const BAD := Color("ff7a7a")
const CLASS_COLORS := {"Standard": Color("6f8db6"), "Power": Color("d9342b"), "Technical": Color("7fbf2a"), "Speed": Color("e6b422")}
const STATUS_COLORS := {"burn": Color("ff8a3d"), "poison": Color("9be15d"), "para": Color("ffe14d"), "holy": Color("fff3b0"),
	"blacken": Color("9a86c9"), "negated": Color("c9c9c9"), "soak": Color("5fc8ff"), "frost": Color("9fe6ff")}
const STATUS_ICON := {"burn": "🔥", "poison": "☠️", "para": "⚡", "holy": "✨", "blacken": "🌑", "negated": "🚫", "soak": "💧"}
const ELEM_ICON := {"Fire": "🔥", "Water": "💧", "Poison": "☠️", "Lightning": "⚡", "Ice": "❄️", "Dark": "🌑", "Holy": "✨", "Multi": "🌈", "Ice/Poison": "❄️"}
const LOG_COLORS := {"turn": Color("f2c14e"), "rev": Color("ffffff"), "hit": Color("ffd0a0"), "dmg": Color("ff8f8f"), "dmg2": Color("ff9fd0"),
	"heal": Color("8ff0a8"), "armor": Color("b8c8ff"), "big": Color("ffe27a"), "status": Color("d0b8ff"), "miss": Color("9aa3c0"),
	"dodge": Color("8fe9ff"), "block": Color("a6c8ff"), "tie": Color("c8c8c8"), "roll": Color("8fe9ff")}

static var title_font: Font = preload("res://ui/fonts/Cinzel.ttf")
static var body_font: Font = preload("res://ui/fonts/NotoSans.ttf")


static func box(bg: Color, border := Color.TRANSPARENT, radius := 12, bw := 1, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw if border.a > 0 else 0)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	return s


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = body_font
	t.default_font_size = 17
	t.set_color("font_color", "Label", INK)
	# Buttons: dark glass with a gold edge
	var normal := box(Color(0.14, 0.12, 0.27, 0.92), EDGE, 10, 1, 8)
	var hover := box(Color(0.2, 0.17, 0.36, 0.95), GOLD2, 10, 1, 8)
	var pressed := box(Color(0.1, 0.08, 0.2, 0.95), GOLD2, 10, 2, 8)
	var disabled := box(Color(0.1, 0.09, 0.18, 0.6), Color(1, 1, 1, 0.08), 10, 1, 8)
	var focus := box(Color.TRANSPARENT, GOLD1, 10, 2, 8)
	for k in [["normal", normal], ["hover", hover], ["pressed", pressed], ["disabled", disabled], ["focus", focus]]:
		t.set_stylebox(k[0], "Button", k[1])
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", GOLD1)
	t.set_color("font_pressed_color", "Button", GOLD1)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.35))
	t.set_stylebox("panel", "PanelContainer", box(GLASS, EDGE, 14, 1, 12))
	t.set_stylebox("normal", "LineEdit", box(Color(0, 0, 0, 0.4), EDGE, 8, 1, 8))
	t.set_stylebox("focus", "LineEdit", box(Color.TRANSPARENT, GOLD2, 8, 1, 8))
	t.set_stylebox("normal", "RichTextLabel", box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 0, 0))
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_stylebox("panel", "TooltipPanel", box(GLASS2, EDGE, 8, 1, 8))
	# Scrollbars: thin gold
	var grab := box(Color(0.95, 0.76, 0.31, 0.5), Color.TRANSPARENT, 4, 0, 0)
	var track := box(Color(1, 1, 1, 0.05), Color.TRANSPARENT, 4, 0, 0)
	for sb in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("grabber", sb, grab)
		t.set_stylebox("grabber_highlight", sb, grab)
		t.set_stylebox("grabber_pressed", sb, grab)
		t.set_stylebox("scroll", sb, track)
	return t


## A big gold menu button. `alt` makes it blue.
static func gold_button(text: String, sub := "", alt := false) -> Button:
	return GoldButton.new(text, sub, alt)


static func label(text: String, size := 17, color := INK, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font:
		l.add_theme_font_override("font", font)
	return l


static func title(text: String, size := 28, color := GOLD2) -> Label:
	var l := label(text, size, color, title_font)
	l.add_theme_color_override("font_shadow_color", Color(1, 0.55, 0.15, 0.35))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


## A small rounded tag, like "Burn 2" under a character's HP bar.
static func chip(text: String, color: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(Color(color, 0.16), Color(color, 0.55), 8, 1, 4))
	var l := label(text, 14, color.lightened(0.25))
	p.add_child(l)
	return p
