# The first hit inflicts 4 Soak.
extends Ability

var used = false


func init() -> void:
	used = false


func on_win(_m: String, dealt: int, _om) -> void:
	if dealt > 0 and not used and p.ab():
		used = true
		opp.inflict("soak", 4)
