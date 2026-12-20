# Godly Light: a successful block gives Paper +10 for 2 turns. Hits inflict Holy (2 with Paper).
extends Ability

var light = 0


func init() -> void:
	light = 0


func temp_bonus(m: String) -> int:
	return 10 if m == "P" and light > 0 and p.ab() else 0


func on_block_success(_om, _amt: int) -> void:
	if p.ab():
		light = 2


func on_win(m: String, dealt: int, _om) -> void:
	if dealt > 0 and p.ab():
		opp.inflict("holy", 2 if m == "P" else 1)


func end_turn() -> void:
	if light > 0:
		light -= 1


func info() -> Array:
	return ["Godly Light: Paper +10"] if light else []
