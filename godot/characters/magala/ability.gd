# Frenzy: wins build Frenzy (Paper 2, others 1); at 5 (by turn 15) become Frenzied Magala.
# When an attack damages you, the opponent gets 2 Blacken.
extends Ability

var frenzy = 0


func unnegatable() -> bool:
	return true


func init() -> void:
	frenzy = 0


func on_win(m: String, _dealt: int, _om) -> void:
	frenzy += 2 if m == "P" else 1


func on_damaged(_amt: int, src: String) -> void:
	if src == "atk" and p.ab():
		opp.inflict("blacken", 2)


func can_frenzy() -> bool:
	return frenzy >= 5 and (g.turn <= 15 or Rules.timer_stopped(p))


func start_turn() -> void:
	if p.auto and can_frenzy():
		p.become("magala_frenzied", p.hp)


func choices() -> Array:
	return [Rules.choice("frenzy", "Become Frenzied Magala", Cards.get_card("magala_frenzied").text)] if can_frenzy() else []


func choose(_id: String) -> void:
	p.become("magala_frenzied", p.hp)


func bonus_value(x: String, _ox, outcome: String) -> float:
	return (0.1 if x == "P" else 0.05) if outcome == "hit" else 0.0


func info() -> Array:
	return ["Frenzy: %s/5" % frenzy]
