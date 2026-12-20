# Poison Cloak: when a basic attack removes your armor, the attacker gains 1 Poison; regenerate
# 5 armor every 5 turns (max 20). Poison Absorption: while the opponent is Poisoned, Rock/Paper +5
# and Scissors +10; dealing damage removes 1 stack; Scissors into a block stops the block from
# removing a stack.
extends Ability


func on_armor_hit(_a: int) -> void:
	if p.ab():
		opp.inflict("poison", 1)


func temp_bonus(m: String) -> int:
	return (10 if m == "S" else 5) if opp.poison > 0 and p.ab() else 0


func on_win(_m: String, dealt: int, _om) -> void:
	if dealt > 0 and p.ab() and opp.poison > 0:
		opp.poison -= 1


func on_blocked(m: String) -> void:
	if m == "S" and p.ab() and opp.poison > 0:
		opp.poison += 1


func end_turn() -> void:
	if p.cur_turn % 5 == 0 and p.ab():
		p.armor = mini(20, p.armor + 5)
