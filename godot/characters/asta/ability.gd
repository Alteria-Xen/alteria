# Demon Form: at 0 HP continue as Asta Demon Form. Black Slash: dealing damage negates the
# opponent's abilities next turn. Black Hurricane: blocking clears your status effects.
extends Ability


func on_win(_m: String, dealt: int, _om) -> void:
	if dealt > 0 and p.ab():
		opp.inflict("negated", 1)


func on_block_used() -> void:
	if p.ab():
		p.burn = 0
		p.poison = 0
		p.para = 0
		p.blacken = 0


func on_death() -> bool:
	p.become("asta_demon", 70)
	return true


func hp_eff() -> int:
	return maxi(1, p.hp + 70)


func info() -> Array:
	return ["Demon Form at 0 HP"]
