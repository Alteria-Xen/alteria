# Scissors hits heal 10. Losing with Scissors costs 5 more.
extends Ability


func on_win(m: String, dealt: int, _om) -> void:
	if m == "S" and dealt > 0 and p.ab():
		p.heal(10)


func extra_on_loss(m: String, _dmg: int) -> int:
	return 5 if m == "S" and p.ab() else 0
