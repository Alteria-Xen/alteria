# Master Sword: after 3 blocks, double damage.
extends Ability

var blocks = 0


func init() -> void:
	blocks = 0


func on_block_used() -> void:
	blocks += 1


func temp_bonus(m: String) -> int:
	return p.base[m] + p.bonus[m] if blocks >= 3 and p.ab() else 0


func bonus_value(_x: String, _ox, outcome: String) -> float:
	return 0.12 if outcome == "blocked" and blocks < 3 else 0.0


func info() -> Array:
	return ["Master Sword: double damage" if blocks >= 3 else "Blocks: %s/3" % blocks]
