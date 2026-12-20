# Celestial Spirits: on turn 1, summon one of five spirits and fight as it.
extends Ability

const SPIRITS := ["lucy_aquarius", "lucy_aries", "lucy_cancer", "lucy_loke", "lucy_taurus"]


func start_turn() -> void:
	if p.auto and p.cur_turn == 1:
		var k := int(floor(g.rand() * 6))
		if k < 5:
			summon(SPIRITS[k])


func summon(id: String) -> void:
	var c := Cards.get_card(id)
	p.become(id, c.hp)
	p.maxhp = c.hp


func choices() -> Array:
	if p.cur_turn != 1:
		return []
	var out := []
	for id in SPIRITS:
		var c := Cards.get_card(id)
		out.append(Rules.choice(id, "Summon %s (%s HP)" % [c.name.replace("Lucy: ", ""), c.hp], "R%s P%s S%s, block CD %s. %s" % [c.R, c.P, c.S, c.block, c.text]))
	return out


func choose(id: String) -> void:
	summon(id)


func info() -> Array:
	return ["Can summon a spirit on turn 1"] if p.cur_turn <= 1 else []
