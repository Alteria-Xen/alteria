## The card maker's element auras (card-maker/index.html, AURA): effects along a card's edges,
## one look per element. Drawn in card-maker units (a 724 x 1024 card) into a small viewport,
## which the card's foil shader lays over the art so it tilts with the card.
## The soft inner edge glow of each element is drawn by card_foil.gdshader (see GLOW).
class_name ElementAura
extends Control

const W := 724.0
const H := 1024.0

## The look used for each element in the game's card data.
const LOOK := {"Fire": "fire", "Water": "water", "Ice": "ice", "Lightning": "lightning", "Poison": "poison",
	"Holy": "light", "Dark": "dark", "Multi": "chaos", "Ice/Poison": "ice+poison"}

## Inner edge glows (the CSS inset box-shadows): [colour, spread px, blur px] x2, bottom glow
## [colour, height px], animation (0 pulse, 1 flicker, 2 hue cycle), period s. Dark draws normally;
## the rest add light.
const GLOW := {
	"fire": {"g1": [Color(1, 0.353, 0, 0.75), 6.0, 40.0], "bottom": [Color(1, 0.235, 0, 0.6), 80.0], "anim": 1, "period": 1.3},
	"water": {"g1": [Color(0.157, 0.627, 1, 0.65), 4.0, 36.0], "anim": 0, "period": 3.0},
	"ice": {"g1": [Color(0.784, 0.94, 1, 0.8), 10.0, 46.0], "g2": [Color(1, 1, 1, 1), 2.0, 12.0], "anim": 0, "period": 4.0},
	"lightning": {"g1": [Color(0.588, 0.314, 1, 0.7), 6.0, 40.0], "anim": 1, "period": 0.9},
	"poison": {"g1": [Color(0.314, 0.863, 0.157, 0.65), 8.0, 44.0], "bottom": [Color(0.235, 0.784, 0.078, 0.55), 100.0], "anim": 0, "period": 2.6},
	"light": {"g1": [Color(1, 0.9, 0.47, 0.8), 10.0, 50.0], "g2": [Color(1, 0.973, 0.816, 1), 2.0, 14.0], "anim": 0, "period": 3.4},
	"dark": {"g1": [Color(0.047, 0, 0.094, 0.95), 18.0, 60.0], "g2": [Color(0.43, 0.157, 0.667, 0.7), 4.0, 24.0], "anim": 0, "period": 3.8},
	"chaos": {"g1": [Color(1, 0.157, 0.55, 0.75), 10.0, 50.0], "g2": [Color(0.55, 0.235, 1, 0.8), 4.0, 20.0], "anim": 2, "period": 4.0},
}

var looks: Array = []  # e.g. ["ice", "poison"]
var _parts := {}  # look -> Array of part dictionaries
var _seed := 11
static var _tex := {}


static func looks_for(element) -> Array:
	if element == null or not LOOK.has(element):
		return []
	return LOOK[element].split("+")


func _init(element = null) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	looks = looks_for(element)
	for l in looks:
		_parts[l] = _make(l)


func _process(_d: float) -> void:
	queue_redraw()


# ---------------------------------------------------------------- the parts (as in the card maker)
func _rnd() -> float:
	_seed = (_seed * 16807) % 2147483647
	return float(_seed) / 2147483647.0


## A random point within `band` px of one of the chosen edges.
func _edge(band: float, sides: String) -> Vector2:
	var side := sides[int(_rnd() * sides.length())]
	var o := _rnd() * band
	match side:
		"l":
			return Vector2(o + 6, _rnd() * H)
		"r":
			return Vector2(W - o - 6, _rnd() * H)
		"b":
			return Vector2(_rnd() * W, H - o - 6)
	return Vector2(_rnd() * W, o + 6)


func _parts_of(n: int, kind: String, band: float, sides: String, smin: float, smax: float, tmin: float, tmax: float) -> Array:
	var out := []
	for k in n:
		var p := _edge(band, sides)
		var t := tmin + _rnd() * (tmax - tmin)
		out.append({"k": kind, "p": p, "s": smin + _rnd() * (smax - smin), "t": t, "d": -_rnd() * t, "dx": (_rnd() - 0.5) * 30})
	return out


func _make(look: String) -> Array:
	match look:
		"fire":
			return _parts_of(34, "flame", 10, "lrbb", 22, 46, 0.9, 1.6) + _parts_of(14, "ember", 40, "lrb", 5, 5, 2.4, 4.4)
		"water":
			return [{"k": "flow"}] + _parts_of(16, "bubble", 20, "lrb", 8, 18, 2.5, 4.5)
		"ice":
			var c := []
			var i := 0
			for p in [Vector2(0, 0), Vector2(W, 0), Vector2(0, H), Vector2(W, H)]:
				c.append({"k": "frost", "p": p, "d": -i * 1.2, "t": 5.0})
				i += 1
			return c + _parts_of(22, "crystal", 26, "lrbt", 14, 30, 2.5, 4.5)
		"lightning":
			return [{"k": "bolts"}]
		"poison":
			return _parts_of(7, "mist", 10, "lrbb", 0, 0, 5, 9) + _parts_of(22, "pbubble", 18, "lrbb", 8, 20, 2.2, 4)
		"light":
			var r := []
			for p in [Vector2(0, 0), Vector2(W, 0), Vector2(0, H), Vector2(W, H)]:
				r.append({"k": "rays", "p": p})
			return r + _parts_of(22, "mote", 30, "lrbt", 6, 6, 2, 3.5)
		"dark":
			return _parts_of(26, "smoke", 14, "lrbt", 70, 140, 4, 8)
		"chaos":
			return _parts_of(22, "chaos", 14, "lrbt", 60, 120, 3, 6)
	return []


# ---------------------------------------------------------------- drawing
func _draw() -> void:
	var k := size.x / W
	draw_set_transform(Vector2.ZERO, 0, Vector2(k, k))
	var t := Time.get_ticks_msec() / 1000.0
	for l in looks:
		for p in _parts[l]:
			_draw_part(p, t)


## Where a looping part is in its cycle, 0..1.
static func _phase(p: Dictionary, t: float) -> float:
	return fposmod(t - p.d, p.t) / p.t


## Opacity along keyframes [[at, value], ...] (linear between them).
static func _keys(f: float, ks: Array) -> float:
	for i in range(1, ks.size()):
		if f <= ks[i][0]:
			var a: Array = ks[i - 1]
			var b: Array = ks[i]
			return lerpf(a[1], b[1], (f - a[0]) / maxf(0.0001, b[0] - a[0]))
	return ks[-1][1]


func _draw_part(p: Dictionary, t: float) -> void:
	match p.k:
		"flame":
			# rises 70 px, shrinking to a quarter, fading in fast and out slowly
			var f := _phase(p, t)
			var a := _keys(f, [[0, 0], [0.15, 1], [1, 0]])
			var sc := lerpf(1.0, 0.25, f)
			var s: float = p.s * sc
			var c: Vector2 = p.p + Vector2(0, -70 * f)
			draw_texture_rect(_flame_tex(), Rect2(c - Vector2(s * 0.5, s * 1.7 * 0.75), Vector2(s, s * 1.7)), false, Color(1, 1, 1, a))
		"ember":
			var f := _phase(p, t)
			var a := _keys(f, [[0, 0], [0.15, 1], [1, 0]])
			var c: Vector2 = p.p + Vector2(0, -70 * f)
			draw_texture_rect(_glow(), Rect2(c - Vector2(9, 9), Vector2(18, 18)), false, Color(1, 0.48, 0, a * 0.8))
			draw_circle(c, 2.5, Color(1, 0.816, 0.376, a))
		"bubble":
			var f := _phase(p, t)
			var a := _keys(f, [[0, 0], [0.2, 0.9], [1, 0]])
			var c: Vector2 = p.p + Vector2(0, -140 * f)
			var r: float = p.s / 2
			draw_circle(c, r, Color(0.47, 0.78, 1, 0.15 * a))
			draw_circle(c + Vector2(-r * 0.3, -r * 0.35), r * 0.35, Color(1, 1, 1, 0.6 * a))
			draw_arc(c, r, 0, TAU, 20, Color(0.86, 0.96, 1, 0.9 * a), 2.0, true)
		"flow":
			_draw_flow(t)
		"frost":
			var f := _phase(p, t)
			var a := 0.55 + 0.45 * (0.5 - 0.5 * cos(f * TAU))
			draw_texture_rect(_glow(), Rect2(p.p - Vector2(110, 110), Vector2(220, 220)), false, Color(0.9, 0.97, 1, 0.85 * a))
		"crystal":
			# a six-armed frost crystal that grows, turns 60 degrees and fades out again
			var f := _phase(p, t)
			var e := 0.5 - 0.5 * cos(f * TAU)
			var s: float = p.s * lerpf(0.4, 1.0, e)
			var rot := deg_to_rad(60.0) * e
			for j in 3:
				var ang := rot + PI / 2 + j * PI / 3
				var dv := Vector2(cos(ang), sin(ang)) * s * 0.5
				draw_line(p.p - dv, p.p + dv, Color(0.75, 0.94, 1, 0.5 * e), 5.0, true)
				draw_line(p.p - dv, p.p + dv, Color(1, 1, 1, e), 2.0, true)
		"bolts":
			_draw_bolts(t)
		"mist":
			var f := _phase(p, t)
			var e := 0.5 - 0.5 * cos(f * TAU)
			var sc := lerpf(1.0, 1.2, e)
			var c: Vector2 = p.p + Vector2(lerpf(-20, 20, e), 0)
			draw_texture_rect(_glow(), Rect2(c - Vector2(90, 60) * sc * 1.3, Vector2(180, 120) * sc * 1.3), false, Color(0.43, 0.9, 0.157, lerpf(0.35, 0.7, e) * 0.75))
		"pbubble":
			var f := _phase(p, t)
			var a := _keys(f, [[0, 0], [0.15, 1], [0.85, 1], [1, 0]])
			var sc := lerpf(0.6, 1.0, minf(f / 0.85, 1.0)) if f <= 0.85 else lerpf(1.0, 1.5, (f - 0.85) / 0.15)
			var c: Vector2 = p.p + Vector2(0, -lerpf(0, 110, minf(f / 0.85, 1.0)) - (5.0 * (f - 0.85) / 0.15 if f > 0.85 else 0.0))
			var r: float = p.s / 2 * sc
			draw_texture_rect(_glow(), Rect2(c - Vector2(r, r) * 1.8, Vector2(r, r) * 3.6), false, Color(0.47, 1, 0.235, 0.5 * a))
			draw_circle(c, r, Color(0.35, 0.82, 0.157, 0.5 * a))
			draw_circle(c + Vector2(-r * 0.3, -r * 0.35), r * 0.4, Color(0.9, 1, 0.75, 0.85 * a))
			draw_arc(c, r, 0, TAU, 20, Color(0.714, 1, 0.478, a), 2.0, true)
		"rays":
			_draw_rays(p.p, t)
		"mote":
			var f := _phase(p, t)
			var a := _keys(f, [[0, 0], [0.3, 1], [1, 0]])
			var c: Vector2 = p.p + Vector2(0, -90 * f)
			draw_texture_rect(_glow(), Rect2(c - Vector2(14, 14), Vector2(28, 28)), false, Color(1, 0.9, 0.55, 0.9 * a))
			draw_circle(c, 3, Color(1, 1, 1, a))
		"smoke", "chaos":
			var f := _phase(p, t)
			var e := 0.5 - 0.5 * cos(f * TAU)
			var sc := lerpf(1.0, 1.35, e)
			var c: Vector2 = p.p + Vector2(p.dx * e, -18 * e)
			var s: float = p.s * sc * 1.2
			var a := lerpf(0.5, 0.95, e)
			if p.k == "smoke":
				draw_texture_rect(_smoke_tex(), Rect2(c - Vector2(s, s) / 2, Vector2(s, s)), false, Color(1, 1, 1, a))
			else:
				var hue := fposmod(t / 5.0 + p.dx / 60.0, 1.0)
				var col := Color.from_hsv(fposmod(0.92 + hue, 1.0), 0.75, 1.0, a * 0.8)
				draw_texture_rect(_glow(), Rect2(c - Vector2(s, s) / 2, Vector2(s, s)), false, col)


## Water: two dashed lines flowing around the card's rounded border, in opposite directions.
func _draw_flow(t: float) -> void:
	for spec in [[12.0, Color("5fc8ff"), 6.0, [160.0, 14.0, 70.0, 22.0, 40.0, 14.0], -300.0 / 4.0, 0.85],
			[16.0, Color("e6f8ff"), 2.5, [40.0, 80.0, 10.0, 60.0], 300.0 / 5.0, 1.0]]:
		var pts := _round_rect(spec[0], 30.0)
		var offset: float = spec[4] * t
		var col: Color = spec[1]
		_dashes(pts, spec[3], offset, Color(0.31, 0.745, 1, 0.35 * spec[5]), spec[2] + 8.0)
		_dashes(pts, spec[3], offset, Color(col, spec[5]), spec[2])


static func _round_rect(i: float, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var corners := [[Vector2(W - i - r, i + r), -PI / 2], [Vector2(W - i - r, H - i - r), 0.0], [Vector2(i + r, H - i - r), PI / 2], [Vector2(i + r, i + r), PI]]
	for c in corners:
		for s in 7:
			var a: float = c[1] + s * (PI / 2) / 6.0
			pts.append(c[0] + Vector2(cos(a), sin(a)) * r)
	pts.append(pts[0])
	return pts


## Draws a dashed polyline. `pattern` is on/off lengths; `offset` slides the pattern along.
func _dashes(pts: PackedVector2Array, pattern: Array, offset: float, col: Color, width: float) -> void:
	var total := 0.0
	for v in pattern:
		total += v
	var dist := fposmod(-offset, total)  # where in the pattern the line starts
	var idx := 0
	var left: float = pattern[0]
	while dist > left:
		dist -= left
		idx = (idx + 1) % pattern.size()
		left = pattern[idx]
	left -= dist
	for s in range(pts.size() - 1):
		var a := pts[s]
		var b := pts[s + 1]
		var seg := a.distance_to(b)
		var pos := 0.0
		while pos < seg:
			var step := minf(left, seg - pos)
			if idx % 2 == 0:
				draw_line(a.lerp(b, pos / seg), a.lerp(b, (pos + step) / seg), col, width, true)
			pos += step
			left -= step
			if left <= 0.0001:
				idx = (idx + 1) % pattern.size()
				left = pattern[idx]


## Lightning: three groups of two jagged bolts along the edges, each group flashing in turn.
## The bolts change shape every flash.
func _draw_bolts(t: float) -> void:
	for g in 3:
		var f := fposmod(t - g * 0.6, 1.8) / 1.8
		var a := _keys(f, [[0, 0], [0.05, 1], [0.09, 0.2], [0.13, 1], [0.24, 0], [1, 0]])
		if a <= 0.01:
			continue
		var cycle := int(floor((t - g * 0.6) / 1.8))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([g, cycle])
		for b in 2:
			var side := "lrtb"[rng.randi() % 4]
			var s0 := rng.randf() * 0.6
			var s1 := s0 + 0.25 + rng.randf() * 0.2
			var p0: Vector2
			var p1: Vector2
			match side:
				"l":
					p0 = Vector2(12, s0 * H); p1 = Vector2(12, s1 * H)
				"r":
					p0 = Vector2(W - 12, s0 * H); p1 = Vector2(W - 12, s1 * H)
				"t":
					p0 = Vector2(s0 * W, 12); p1 = Vector2(s1 * W, 12)
				_:
					p0 = Vector2(s0 * W, H - 12); p1 = Vector2(s1 * W, H - 12)
			var pts := PackedVector2Array()
			for k in 10:
				var u := k / 9.0
				var j := (rng.randf() - 0.5) * 26 if k > 0 and k < 9 else 0.0
				var q := p0.lerp(p1, u)
				if p1.y != p0.y:
					q.x += j
				else:
					q.y += j
				pts.append(q)
			draw_polyline(pts, Color(0.63, 0.376, 1, 0.45 * a), 14, true)
			draw_polyline(pts, Color(1, 0.88, 0.29, 0.5 * a), 7, true)
			draw_polyline(pts, Color(1, 0.984, 0.816, a), 3, true)


## Light: slowly turning rays from a corner, fading out with distance.
func _draw_rays(c: Vector2, t: float) -> void:
	var rot := fposmod(t / 30.0, 1.0) * TAU
	var r0 := 350.0 * 0.2
	var r1 := 350.0 * 0.55
	var deg := PI / 180.0
	for k in 16:  # a ray every 22 degrees, 2 degrees wide
		var a0 := rot + k * 22 * deg + 10 * deg
		var a1 := a0 + 2 * deg
		var pts := PackedVector2Array([c, c + Vector2(cos(a0), sin(a0)) * r0, c + Vector2(cos(a1), sin(a1)) * r0])
		draw_colored_polygon(pts, Color(1, 0.94, 0.67, 0.3))
		var quad := PackedVector2Array([c + Vector2(cos(a0), sin(a0)) * r0, c + Vector2(cos(a0), sin(a0)) * r1, c + Vector2(cos(a1), sin(a1)) * r1, c + Vector2(cos(a1), sin(a1)) * r0])
		draw_polygon(quad, PackedColorArray([Color(1, 0.94, 0.67, 0.3), Color(1, 0.94, 0.67, 0), Color(1, 0.94, 0.67, 0), Color(1, 0.94, 0.67, 0.3)]))


# ---------------------------------------------------------------- textures
static func _glow() -> Texture2D:
	return Fx.glow_texture()


## A teardrop flame: white-yellow core low in the shape, orange, then red to transparent.
static func _flame_tex() -> Texture2D:
	if _tex.has("flame"):
		return _tex.flame
	var w := 48
	var h := 82
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.28, 0.52, 0.72, 1.0])
	g.colors = PackedColorArray([Color("fff6c0"), Color("fff6c0"), Color("ffc02a"), Color("ff5a00"), Color(1, 0.16, 0, 0), Color(1, 0.16, 0, 0)])
	for y in h:
		for x in w:
			var u := (x + 0.5) / w - 0.5
			var v := (y + 0.5) / h - 0.75
			# narrower towards the tip
			var sx := 0.5 if v > 0 else lerpf(0.5, 0.18, clampf(-v / 0.75, 0, 1))
			var d := Vector2(u / sx * 0.5, v / (0.75 if v < 0 else 0.25) * 0.5).length() * 2.0
			img.set_pixel(x, y, g.sample(minf(d * 0.72, 1.0)))
	_tex.flame = ImageTexture.create_from_image(img)
	return _tex.flame


## A dark smoke puff (normal blending): near-black centre, deep violet, then transparent.
static func _smoke_tex() -> Texture2D:
	if _tex.has("smoke"):
		return _tex.smoke
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 0.7, 1.0])
	g.colors = PackedColorArray([Color(0.04, 0, 0.08, 0.95), Color(0.235, 0.04, 0.39, 0.6), Color(0.157, 0, 0.275, 0), Color(0.157, 0, 0.275, 0)])
	_tex.smoke = Fx.radial_texture(g, 96)
	return _tex.smoke
