# Wool Wall: a successful block doubles your damage for 3 turns.
extends Ability

var wool = 0


func init() -> void:
	wool = 0


func on_block_success(_om, _amt: int) -> void:
	if p.ab():
		wool = 3


func temp_bonus(m: String) -> int:
	return p.base[m] if wool > 0 and p.ab() else 0


func end_turn() -> void:
	if wool > 0:
		wool -= 1


func bonus_value(_x: String, _ox, outcome: String) -> float:
	return 0.2 if outcome == "blocked" else 0.0


func info() -> Array:
	return ["Wool Wall: double damage"] if wool else []
