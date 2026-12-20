# Elemental Shift: change element at turn start (CD 2); immune to own element's status;
# Rock inflicts that status (1 turn / 1 stack). Escaton Judgement: counter +1 per Paper,
# Scissors or Block; at 8, nobody can block, Paper and Scissors +20, Rock inflicts all statuses.
extends Ability

const ELEM_STATUS := {"Fire": "burn", "Water": "soak", "Poison": "poison", "Lightning": "para"}
const ESCATON := 8  # Escaton Judgement counter needed

var escaton = 0
var element = "Poison"
var shift_cd = 0
var judgement = false


func init() -> void:
	escaton = 0
	element = "Poison"
	shift_cd = 0


func elem() -> Variant:
	return element


func immune_status(st: String) -> bool:
	return ELEM_STATUS[element] == st


func temp_bonus(m: String) -> int:
	return 20 if escaton >= ESCATON and m in ["P", "S"] and p.ab() else 0


func on_attack_used(m: String) -> void:
	if m in ["P", "S"]:
		escaton += 1


func on_block_used() -> void:
	escaton += 1


func start_turn() -> void:
	judgement = escaton >= ESCATON and p.ab()
	if judgement:
		g.say("%s: Escaton Judgement!" % p.label, "big")
	sync()


func after_choices() -> void:
	sync()


func sync() -> void:
	if escaton >= ESCATON and p.ab():
		opp.block_disabled_by["escaton"] = true
		p.noblock = true
	else:
		opp.block_disabled_by.erase("escaton")
		p.noblock = false


func choices() -> Array:
	if shift_cd > 0 or not p.ab():
		return []
	var out := []
	for e in ELEM_STATUS:
		if e != element:
			out.append(Rules.choice(e, "Shift to %s" % e, "Rock wins inflict %s; immune to it" % Rules.STATUS_NAMES[ELEM_STATUS[e]]))
	return out


func choose(e: String) -> void:
	element = e
	shift_cd = 3
	g.say("%s shifts to %s" % [p.label, e], "big")


func end_turn() -> void:
	if shift_cd > 0:
		shift_cd -= 1
	# Escaton Judgement is spent after its turn: the counter goes back to 0
	if judgement:
		judgement = false
		escaton = 0
		sync()
		g.say("%s: Escaton Judgement ends, counter back to 0" % p.label, "status")


func on_win(m: String, _dealt: int, _om) -> void:
	if m == "R" and p.ab():
		var o = opp
		if escaton >= ESCATON:
			o.inflict("burn", 1)
			o.inflict("soak", 1)
			o.inflict("poison", 1)
			o.inflict("para", 1)
		else:
			o.inflict(ELEM_STATUS[element], 1)


func bonus_value(x: String, _ox, outcome: String) -> float:
	return 15.0 / opp.hp_eff() if x == "R" and outcome == "hit" else 0.0


func info() -> Array:
	return ["Element: %s" % element, "Escaton Judgement this turn!" if judgement else "Escaton: %s/%s" % [mini(ESCATON, escaton), ESCATON]]
