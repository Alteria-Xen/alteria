# Blink: a guaranteed dodge on a cooldown. After a dodge, Scissors +20 and Rock/Paper +5 for 3 turns.
extends Ability

var boost = 0


func init() -> void:
	boost = 0


func on_dodge(_attacker) -> void:
	if p.ab():
		boost = 3


func temp_bonus(m: String) -> int:
	return (20 if m == "S" else 5) if boost > 0 else 0


func end_turn() -> void:
	if boost > 0:
		boost -= 1


func info() -> Array:
	var o := ["Blink: %s turn(s)" % p.dodge_cd if p.dodge_cd else "Blink ready"]
	if boost:
		o.append("Boosted after dodge")
	return o
