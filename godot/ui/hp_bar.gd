## A health bar that slides to its new value, leaving a pale "ghost" of the damage for a moment.
class_name HpBar
extends Control

var hp := 0
var maxhp := 1
var armor := 0
var temp := 0
var shown := -1.0  # fraction drawn now
var ghost := -1.0
var _tw: Tween


func _init() -> void:
	custom_minimum_size = Vector2(0, 36)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_values(h: int, mh: int, ar: int, tmp := 0, animate := true) -> void:
	hp = h
	maxhp = maxi(1, mh)
	armor = ar
	temp = tmp
	var target := clampf(float(h) / maxhp, 0.0, 1.0)
	if shown < 0 or not animate or not is_inside_tree():
		shown = target
		ghost = target
		queue_redraw()
		return
	if is_equal_approx(target, shown):
		queue_redraw()
		return
	if _tw:
		_tw.kill()
	ghost = maxf(ghost, shown)
	_tw = create_tween()
	_tw.tween_method(_set_shown, shown, target, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tw.tween_interval(0.25)
	_tw.tween_method(func(v): ghost = v; queue_redraw(), ghost, target, 0.5)


func _set_shown(v: float) -> void:
	shown = v
	queue_redraw()


func _process(_d: float) -> void:
	queue_redraw()  # the shine sweeps continuously


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	# frame: thin gold ring, black edge, dark red trough (web .hpbar)
	draw_style_box(Style.box(Color.TRANSPARENT, Color(0.95, 0.76, 0.31, 0.5), 9, 1, 0), r)
	var trough := Style.box(Color("2a0c12"), Color.BLACK, 8, 2, 0)
	draw_style_box(trough, r.grow(-1))
	var inner := r.grow(-3)
	if ghost > shown:
		var gr := Rect2(inner.position, Vector2(inner.size.x * ghost, inner.size.y))
		draw_style_box(Style.box(Color("ffd68a"), Color.TRANSPARENT, 6, 0, 0), gr)
	var col := Color("4fd67a")
	if shown < 0.3:
		col = Color("ff4f4f")
	elif shown < 0.6:
		col = Color("ffc23d")
	var fill := Rect2(inner.position, Vector2(inner.size.x * shown, inner.size.y))
	if fill.size.x > 1:
		draw_style_box(Style.box(col, Color.TRANSPARENT, 6, 0, 0), fill)
		# inner highlight on top, shade at the bottom
		draw_rect(Rect2(fill.position + Vector2(3, 1), Vector2(maxf(0, fill.size.x - 6), 3)), Color(1, 1, 1, 0.35))
		draw_rect(Rect2(fill.position + Vector2(3, fill.size.y - 4), Vector2(maxf(0, fill.size.x - 6), 3)), Color(0, 0, 0, 0.25))
		# the shine: a soft light band sweeping left to right every 2.6 s (web hpshine)
		var t := fmod(Time.get_ticks_msec() / 1000.0, 2.6) / 2.6
		var sx := -60.0 + t * (inner.size.x + 120.0)
		for k in 12:
			var x := sx + k * 5.0
			var a := 0.25 * sin(PI * k / 11.0)
			var x0 := clampf(x, fill.position.x, fill.end.x)
			var x1 := clampf(x + 5.0, fill.position.x, fill.end.x)
			if x1 > x0:
				draw_rect(Rect2(x0, fill.position.y + 1, x1 - x0, fill.size.y - 2), Color(1, 1, 1, a))
	# text: "40 / 110 HP" with the current HP larger, black outline
	var f := Style.body_font
	var big := "%s" % maxi(0, hp)
	var rest := " / %s HP" % maxhp
	if armor:
		rest += "   🛡 %s" % armor
	if temp:
		rest += "   +%s temp" % temp
	var w1 := f.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var w2 := f.get_string_size(rest, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var x0 := (size.x - w1 - w2) / 2
	var base := size.y / 2 + 7
	draw_string_outline(f, Vector2(x0, base), big, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color.BLACK)
	draw_string(f, Vector2(x0, base), big, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	draw_string_outline(f, Vector2(x0 + w1, base - 1), rest, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color.BLACK)
	draw_string(f, Vector2(x0 + w1, base - 1), rest, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
