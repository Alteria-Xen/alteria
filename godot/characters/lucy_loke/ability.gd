# +5 damage at 100 HP or less.
extends Ability


func temp_bonus(_m: String) -> int:
	return 5 if p.hp <= 100 and p.ab() else 0
