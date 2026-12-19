# Swallow: a successful block stores the blocked damage; your next attack adds it.
extends Ability

var stored = 0
var st_used = 0


func init() -> void:
	stored = 0
	st_used = 0


func on_block_success(_om, amt: int) -> void:
	if p.ab():
		stored = amt


func temp_bonus(_m: String) -> int:
	return stored if p.ab() else 0


func on_attack_used(_m: String) -> void:
	st_used = stored


func end_turn() -> void:
	if p.last_move != "B" and st_used:
		stored = 0
		st_used = 0


func bonus_value(_x: String, ox, outcome: String) -> float:
	if outcome == "blocked":
		return 0.6 * opp.atk(ox) / opp.hp_eff() if ox in Rules.BASIC else 0.1
	return 0.0


func info() -> Array:
	return ["Swallowed: +%s" % stored] if stored else []
