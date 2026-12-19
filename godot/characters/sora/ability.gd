# Confidence: every 2nd win raises the level (max 2): Rock +15, Paper +10, Scissors +5 each.
extends Ability

var wins = 0
var lv = 0


func init() -> void:
	wins = 0
	lv = 0


func on_win(_m: String, _dealt: int, _om) -> void:
	wins += 1
	if wins % 2 == 0 and lv < 2 and p.ab():
		lv += 1
		p.bonus.R += 15
		p.bonus.P += 10
		p.bonus.S += 5
		g.say("%s: Confidence level %s" % [p.label, lv], "big")


func bonus_value(_x: String, _ox, outcome: String) -> float:
	return 0.06 if outcome == "hit" and lv < 2 else 0.0


func info() -> Array:
	return ["Confidence: %s/2 (wins %s)" % [lv, wins]]
