# Anti Magic: immune to all status effects. Black Slash: dealing damage negates the opponent's
# abilities next turn.
extends Ability


func status_immune() -> bool:
	return true


func on_win(_m: String, dealt: int, _om) -> void:
	if dealt > 0 and p.ab():
		opp.inflict("negated", 1)
