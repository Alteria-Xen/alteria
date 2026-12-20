# Menacing Aura: +20 spread over Rock/Paper/Scissors; can redistribute (cooldown 3).
# Manifestation: play one hand or two hands at once.
extends Ability

const PAIR_NAMES := ["RR", "PP", "SS", "RP", "RS", "PS"]
## Every way to spread +20 over Rock/Paper/Scissors in steps of 5 (key like "R10P5S5")
static var AURAS := _auras()

var aura_cd = 0


static func _auras() -> Dictionary:
	var out := {}
	for r in range(0, 21, 5):
		for pp in range(0, 21 - r, 5):
			out["R%sP%sS%s" % [r, pp, 20 - r - pp]] = {"R": r, "P": pp, "S": 20 - r - pp}
	return out


func init() -> void:
	aura_cd = 0
	p.bonus = {"R": 20, "P": 0, "S": 0}


func place() -> void:
	var o = opp
	p.bonus = {"R": 0, "P": 0, "S": 0}
	var best: String = Rules.argmax_by(Rules.BASIC, func(k): return o.atk(k))
	p.bonus[{"R": "P", "P": "S", "S": "R"}[best]] = 20


func match_start() -> void:
	if p.auto:
		place()


func start_turn() -> void:
	if p.auto and aura_cd == 0 and p.ab() and p.cur_turn > 1:
		var old: Dictionary = p.bonus.duplicate()
		place()
		if p.bonus != old:
			aura_cd = 4
	if aura_cd > 0:
		aura_cd -= 1


func choices() -> Array:
	if not (p.cur_turn == 1 or (aura_cd == 0 and p.ab())):
		return []
	var out := []
	for k in AURAS:
		var v: Dictionary = AURAS[k]
		if v == p.bonus:
			continue
		var parts := []
		for m in Rules.BASIC:
			if v[m]:
				parts.append("+%s %s" % [v[m], Rules.MOVE_NAMES[m]])
		out.append(Rules.choice(k, "Aura: %s" % Rules.join(parts, ", ")))
	return out


func choose(k: String) -> void:
	p.bonus = AURAS[k].duplicate()
	if p.cur_turn > 1:
		aura_cd = 3
	g.say("%s redistributes Menacing Aura" % p.label, "status")


func moves() -> Array:
	var ms := []
	for h in Rules.BASIC:
		if p.disabled.get(h, 0) <= 0:
			ms.append(h)
	if ms.is_empty():
		ms.append("R")
	if p.ab():
		for pair in PAIR_NAMES:
			if p.disabled.get(pair[0], 0) <= 0 and p.disabled.get(pair[1], 0) <= 0:
				ms.append(pair)
	if p.can_block():
		ms.append("B")
	return ms


func hands(x: String) -> Array:
	return [x[0], x[1]] if x.length() == 2 else [x]


func move_label(m: String) -> Variant:
	return "%s + %s" % [Rules.MOVE_NAMES[m[0]], Rules.MOVE_NAMES[m[1]]] if m.length() == 2 else m


func move_icon(m: String) -> Variant:
	return Rules.MOVE_ICONS[m[0]] + Rules.MOVE_ICONS[m[1]] if m.length() == 2 else "❔"


func info() -> Array:
	return ["Aura: R+%s P+%s S+%s" % [p.bonus.R, p.bonus.P, p.bonus.S], "Redistribute in %s" % aura_cd if aura_cd else "Can redistribute"]
