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
	custom_minimum_size = Vector2(0, 30)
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


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(Style.box(Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.15), 8, 1, 0), r)
	var inner := r.grow(-3)
	if ghost > shown:
		draw_rect(Rect2(inner.position, Vector2(inner.size.x * ghost, inner.size.y)), Color(1, 0.9, 0.8, 0.35))
	var col := Color("4fd67a")
	if shown < 0.3:
		col = Color("ff4f4f")
	elif shown < 0.6:
		col = Color("ffc23d")
	var fill := Rect2(inner.position, Vector2(inner.size.x * shown, inner.size.y))
	if fill.size.x > 0:
		draw_style_box(Style.box(col, Color.TRANSPARENT, 6, 0, 0), fill)
		draw_rect(Rect2(fill.position, Vector2(fill.size.x, fill.size.y * 0.4)), Color(1, 1, 1, 0.18))
	var txt := "%s / %s HP" % [maxi(0, hp), maxhp]
	if armor:
		txt += "   🛡 %s" % armor
	if temp:
		txt += "   +%s temp" % temp
	var f := Style.body_font
	var fs := 16
	var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := Vector2((size.x - tw) / 2, size.y / 2 + fs * 0.35)
	draw_string_outline(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.8))
	draw_string(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
