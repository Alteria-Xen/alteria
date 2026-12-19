# Serpent of Seas: at 30 armor, Rock +15, Paper +10, Scissors +20. Low HP: Rock +30 at 10 HP or
# less; Paper +10 (and 2 Soak) at 30 or less; Scissors wins give 10 armor at 20 or less.
# Regains 5 armor on a turn with no damage either way.
extends Ability


func temp_bonus(m: String) -> int:
	if not p.ab():
		return 0
	var b := 0
	if p.armor >= 30:
		b += {"R": 15, "P": 10, "S": 20}[m]
	if m == "R" and p.hp <= 10:
		b += 30
	if m == "P" and p.hp <= 30:
		b += 10
	return b


func on_win(m: String, _dealt: int, _om) -> void:
	if m == "P" and p.hp <= 30 and p.ab():
		opp.inflict("soak", 2)
	if m == "S" and p.hp <= 20 and p.ab():
		p.armor = mini(30, p.armor + 10)


func end_turn() -> void:
	var t: int = g.turn
	if not p.taken_log.get(t, 0) and not p.dealt_log.get(t, 0) and p.ab():
		p.armor = mini(30, p.armor + 5)


func info() -> Array:
	return ["Serpent of Seas active"] if p.armor >= 30 else []
