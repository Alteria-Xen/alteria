# Rage: after blocking or taking damage, Paper becomes 5 and inflicts 2 Burn next turn; after
# dealing damage, Rock becomes 20 and inflicts 1 Burn next turn.
extends Ability

var p_low = 0
var r_low = 0
var p_flag = false
var r_flag = false


func init() -> void:
	p_low = 0; r_low = 0; p_flag = false; r_flag = false


func start_turn() -> void:
	p_low = 1 if p_flag else 0
	r_low = 1 if r_flag else 0
	p_flag = false
	r_flag = false


func temp_bonus(m: String) -> int:
	if not p.ab():
		return 0
	if m == "P" and p_low:
		return 5 - p.base.P
	if m == "R" and r_low:
		return 20 - p.base.R
	return 0


func on_block_used() -> void:
	p_flag = true


func on_damaged(amt: int, _src: String) -> void:
	if amt > 0:
		p_flag = true


func end_turn() -> void:
	if p.dealt_log.get(g.turn, 0) > 0:
		r_flag = true


func on_win(m: String, _dealt: int, _om) -> void:
	if p.ab():
		if m == "P" and p_low:
			opp.inflict("burn", 2)
		if m == "R" and r_low:
			opp.inflict("burn", 1)


# Every time he deals damage (attacks, abilities, Burn/Poison ticks on the opponent)
func on_dealt(amt: int, _src: String) -> void:
	if amt > 0:
		r_flag = true


func on_opp_status_damage(amt: int) -> void:
	if amt > 0:
		r_flag = true


func info() -> Array:
	var o := []
	if p_low:
		o.append("Rage: Paper 5 (+2 Burn)")
	if r_low:
		o.append("Rage: Rock 20 (+1 Burn)")
	return o
