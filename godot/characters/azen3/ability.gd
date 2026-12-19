# Overload: Scissors +5 per 10 HP lost; at 70 HP or less Paper inflicts 1 turn Paralysis.
# Self-destruct: at 0 HP deal 10 damage; if it kills, you win.
extends Ability


func temp_bonus(m: String) -> int:
	return 5 * floori((100 - maxi(0, p.hp)) / 10.0) if m == "S" and p.ab() else 0


func on_win(m: String, _dealt: int, _om) -> void:
	if m == "P" and p.hp <= 70 and p.ab():
		opp.inflict("para", 1)


func on_death() -> bool:
	if p.ab():
		g.say("%s self-destructs!" % p.label, "big")
		g.damage(opp, 10, "ability", p)
		if opp.dead:
			p.won_by_ability = true
	return false
