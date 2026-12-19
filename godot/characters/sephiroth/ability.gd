# Supernova: win at the end of turn 18. One-Winged Angel: at 20 HP or less, win ties.
extends Ability


func end_turn() -> void:
	if g.turn >= 18 and not Rules.timer_stopped(p) and p.ab() and not p.dead:
		p.won_by_ability = true
		g.say("Supernova!", "big")


func wins_ties() -> bool:
	return p.hp <= 20 and p.ab()


func info() -> Array:
	var o := ["Supernova: turn %s/18" % mini(g.turn, 18)]
	if p.hp <= 20:
		o.append("One-Winged: wins ties")
	return o
