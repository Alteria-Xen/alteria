# Volt Tackle: after a hit or a dodge, +10 on the next attack; Rock then inflicts 2 Paralysis,
# Scissors 1.
extends Ability

var volt = false
var was_volt = false


func init() -> void:
	volt = false
	was_volt = false


func temp_bonus(_m: String) -> int:
	return 10 if volt and p.ab() else 0


func on_attack_used(_m: String) -> void:
	was_volt = volt
	volt = false


func on_win(m: String, dealt: int, _om) -> void:
	if was_volt and p.ab():
		if m == "R":
			opp.inflict("para", 2)
		if m == "S":
			opp.inflict("para", 1)
	if dealt > 0 and p.ab():
		volt = true


func on_dodge(_attacker) -> void:
	if p.ab():
		volt = true


func info() -> Array:
	return ["Volt Tackle: +10"] if volt else []
