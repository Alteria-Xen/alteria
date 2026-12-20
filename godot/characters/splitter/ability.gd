# Headshot: a successful block doubles your next attack, but losing then costs 15 more.
extends Ability

var hs = false
var hs_used = false


func init() -> void:
	hs = false
	hs_used = false


func on_block_success(_om, _amt: int) -> void:
	if p.ab():
		hs = true


func temp_bonus(m: String) -> int:
	return p.base[m] + p.bonus[m] if hs and p.ab() else 0


func extra_on_loss(_m: String, _dmg: int) -> int:
	return 15 if hs and p.ab() else 0


func on_attack_used(_m: String) -> void:
	hs_used = hs


func end_turn() -> void:
	if hs_used and p.last_move != "B":
		hs = false
		hs_used = false


func bonus_value(_x: String, _ox, outcome: String) -> float:
	return 0.15 if outcome == "blocked" else 0.0


func info() -> Array:
	return ["Headshot: next attack x2"] if hs else []
