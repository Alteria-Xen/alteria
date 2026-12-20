# Vanish: a successful block gives Paper +10 until used, plus 2 Poison on hit (1 if blocked).
# After using it you can't block next turn. Doesn't stack.
extends Ability

var vanish = false
var lock = 0
var boosted = false


func init() -> void:
	vanish = false
	lock = 0
	boosted = false


func temp_bonus(m: String) -> int:
	return 10 if m == "P" and vanish and p.ab() else 0


func on_block_success(_om, _amt: int) -> void:
	if p.ab():
		vanish = true


func on_attack_used(m: String) -> void:
	if m == "P" and vanish:
		vanish = false
		lock = 2
		boosted = true
	else:
		boosted = false


func on_win(m: String, _dealt: int, _om) -> void:
	if m == "P" and boosted:
		opp.inflict("poison", 2)


func on_blocked(m: String) -> void:
	if m == "P" and boosted:
		opp.inflict("poison", 1)


func can_block() -> bool:
	return lock == 0 and super.can_block()


func end_turn() -> void:
	if lock > 0:
		lock -= 1


func bonus_value(_x: String, _ox, outcome: String) -> float:
	return 0.1 if outcome == "blocked" else 0.0


func info() -> Array:
	return ["Vanish: Paper boosted"] if vanish else []
