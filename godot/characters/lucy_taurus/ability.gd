# +15 damage at 50 HP or less.
extends Ability


func temp_bonus(_m: String) -> int:
	return 15 if p.hp <= 50 and p.ab() else 0
