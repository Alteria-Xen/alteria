# Flame Arrow: the first Paper hit lodges an arrow that deals 5 damage at the end of every turn.
extends Ability

var arrow = false
var arrow_turn = 0


func init() -> void:
	arrow = false


func on_win(m: String, dealt: int, _om) -> void:
	if m == "P" and dealt > 0 and p.ab() and not arrow:
		arrow = true
		arrow_turn = g.turn


func end_turn() -> void:
	if arrow and p.ab():
		g.damage(opp, 5, "ability", p)


func undo_effects_on_opp(since: int) -> void:
	if arrow and arrow_turn >= since:
		arrow = false
		g.say("Recall pulls out the Flame Arrow", "status")


func bonus_value(x: String, _ox, outcome: String) -> float:
	return 40.0 / opp.hp_eff() if x == "P" and outcome == "hit" and not arrow else 0.0


func info() -> Array:
	return ["Flame Arrow burning"] if arrow else []
