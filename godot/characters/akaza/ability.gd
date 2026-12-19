# Compass Needle: use a second hand to predict the opponent's attack. Correct: double damage
# if you win; if you tie or lose you win instead and deal damage. 3-turn cooldown.
extends Ability

var cn_cd = 0


func compass_cd() -> int:
	return 4  # set after use, ticks down the same turn: 3-turn cooldown


func init() -> void:
	cn_cd = 0


func end_turn() -> void:
	if cn_cd > 0:
		cn_cd -= 1


func compass_ready() -> bool:
	return cn_cd == 0 and p.ab()


func set_compass_cd(v: int) -> void:
	cn_cd = v


func needs_prediction() -> bool:
	return compass_ready()


func special_clash(x: String, b, y: String) -> Variant:
	if not p.force or not x in Rules.BASIC or y == "B" or b.is_block(y):
		return null
	var natural: bool = y in Rules.BASIC and Rules.BEATS[x] == y
	var dmg: int = p.atk(x) * (2 if natural else 1)
	return [["hit", p, b, x, dmg, {}], ["lose", b, y, x]]


func bonus_value(_x: String, _ox, outcome: String) -> float:
	return 0.04 if cn_cd == 0 and outcome == "hit" else 0.0


func info() -> Array:
	return ["Compass Needle ready" if cn_cd == 0 else "Compass Needle: %s turn(s)" % cn_cd]
