# Each hit: Scissors +5, Rock and Paper -5. Blocking resets them. Successful blocks inflict 1 Paralysis.
extends Ability


func on_win(_m: String, dealt: int, _om) -> void:
	if dealt > 0 and p.ab():
		p.bonus.S += 5
		p.bonus.R = maxi(-p.base.R, p.bonus.R - 5)
		p.bonus.P = maxi(-p.base.P, p.bonus.P - 5)


func on_block_used() -> void:
	p.bonus = {"R": 0, "P": 0, "S": 0}


func on_block_success(_om, _amt: int) -> void:
	if p.ab():
		opp.inflict("para", 1)
