# Angel Sword: a draw gives +15 damage (+30 with Holy) for 3 turns, but the move you drew with
# deals 0 for 2 turns. Blocking gives you Holy.
extends Ability

var angel = 0
var angel_amt = 15
var dead_move = null
var dm_turns = 0


func init() -> void:
	angel = 0
	angel_amt = 15
	dead_move = null
	dm_turns = 0


func on_tie(m: String, _om) -> void:
	if p.ab() and m in Rules.BASIC:
		angel = 3
		angel_amt = 30 if p.holy > 0 else 15
		dead_move = m
		dm_turns = 2


func temp_bonus(m: String) -> int:
	var b: int = angel_amt if angel > 0 and p.ab() else 0
	if m == dead_move and dm_turns > 0:
		return -999
	return b


func on_block_used() -> void:
	if p.ab():
		p.inflict("holy", 1)


func end_turn() -> void:
	if angel > 0:
		angel -= 1
	if dm_turns > 0:
		dm_turns -= 1


func info() -> Array:
	var o := []
	if angel:
		o.append("Angel Sword: +%s" % angel_amt)
	if dm_turns:
		o.append("%s deals 0 next turn" % Rules.MOVE_NAMES[dead_move])
	return o
