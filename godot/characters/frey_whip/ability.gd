# Paper hits inflict 1 Burn, Rock hits heal 10, a dodge inflicts 2 Burn.
extends FreyBase


func on_win(m: String, dealt: int, _om) -> void:
	if not p.ab() or dealt <= 0:
		return
	if m == "P":
		opp.inflict("burn", 1)
	if m == "R":
		p.heal(10)


func on_dodge(_attacker) -> void:
	if p.ab():
		opp.inflict("burn", 2)
