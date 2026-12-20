## Ambient particles around a battle card, one look per element.
class_name ElementFx

const LOOKS := {
	# rise: particles drift up from the bottom; fall: from the top down; float: anywhere, slow
	"Fire": {"mode": "rise", "colors": ["ffd36a", "ff7a2a"], "speed": [40, 90], "size": [0.25, 0.6], "amount": 26, "life": 1.6},
	"Water": {"mode": "rise", "colors": ["9fe0ff", "3fa0ff"], "speed": [15, 35], "size": [0.25, 0.55], "amount": 16, "life": 3.0},
	"Poison": {"mode": "rise", "colors": ["c6ff7a", "5fd13a"], "speed": [12, 30], "size": [0.3, 0.7], "amount": 16, "life": 3.0},
	"Lightning": {"mode": "float", "colors": ["fff6a8", "ffe14d"], "speed": [60, 140], "size": [0.15, 0.4], "amount": 18, "life": 0.35},
	"Ice": {"mode": "fall", "colors": ["ffffff", "bfefff"], "speed": [15, 35], "size": [0.2, 0.5], "amount": 22, "life": 4.0},
	"Dark": {"mode": "rise", "colors": ["b79cff", "5a3a9a"], "speed": [10, 25], "size": [0.4, 0.9], "amount": 14, "life": 3.5},
	"Holy": {"mode": "float", "colors": ["fff3b0", "ffd45c"], "speed": [5, 15], "size": [0.2, 0.5], "amount": 18, "life": 2.5},
	"Multi": {"mode": "float", "colors": ["ff7aa8", "7ad8ff"], "speed": [8, 20], "size": [0.2, 0.5], "amount": 20, "life": 2.5},
	"Ice/Poison": {"mode": "fall", "colors": ["d8ffe8", "9be15d"], "speed": [15, 35], "size": [0.2, 0.5], "amount": 20, "life": 4.0},
}


static func has(e) -> bool:
	return LOOKS.has(e)


static func make(e: String) -> CPUParticles2D:
	var L: Dictionary = LOOKS[e]
	var p := CPUParticles2D.new()
	p.set_meta("mode", L.mode)
	p.texture = Arena._dot_texture()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = m
	p.amount = L.amount
	p.lifetime = L.life
	p.lifetime_randomness = 0.4
	p.preprocess = L.life
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = L.speed[0]
	p.initial_velocity_max = L.speed[1]
	p.scale_amount_min = L.size[0]
	p.scale_amount_max = L.size[1]
	match L.mode:
		"rise":
			p.direction = Vector2(0, -1)
			p.spread = 18
		"fall":
			p.direction = Vector2(0, 1)
			p.spread = 25
		_:
			p.direction = Vector2(1, 0)
			p.spread = 180
	p.color_ramp = Arena._fade(Color.WHITE)
	p.color_initial_ramp = Arena._range(Color(L.colors[0]), Color(L.colors[1]))
	return p


## Places the emitter around the card's rectangle.
static func fit(p: CPUParticles2D, r: Rect2) -> void:
	match p.get_meta("mode"):
		"rise":
			p.position = Vector2(r.get_center().x, r.end.y - r.size.y * 0.1)
			p.emission_rect_extents = Vector2(r.size.x * 0.55, r.size.y * 0.1)
		"fall":
			p.position = Vector2(r.get_center().x, r.position.y + r.size.y * 0.1)
			p.emission_rect_extents = Vector2(r.size.x * 0.55, r.size.y * 0.1)
		_:
			p.position = r.get_center()
			p.emission_rect_extents = r.size * 0.55
