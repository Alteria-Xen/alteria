# Poison Pink: after a dodge, hits inflict Poison for 3 turns (2 stacks, 1 with Scissors).
extends Ability

var pp = 0


func init() -> void:
	pp = 0


func on_dodge(_attacker) -> void:
	if p.ab():
		pp = 3


func on_win(m: String, dealt: int, _om) -> void:
	if pp > 0 and p.ab() and dealt > 0:
		opp.inflict("poison", 1 if m == "S" else 2)


func end_turn() -> void:
	if pp > 0:
		pp -= 1


func info() -> Array:
	return ["Poison Pink active"] if pp else []
