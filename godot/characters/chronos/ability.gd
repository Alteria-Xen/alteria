# Calamity Vortex: the round timer stops; abilities that need a number of rounds don't work.
# Lightning Aura: whenever the opponent damages you with an attack they're Paralysed 2 turns;
# failing to deal damage through Paralysis costs them 5.
extends Ability


func init() -> void:
	g.flags[Rules.TIMER_FLAG] = true


func start_turn() -> void:
	if p.ab():
		g.flags[Rules.TIMER_FLAG] = true
	else:
		g.flags.erase(Rules.TIMER_FLAG)
	var o = opp
	if not o.chronos_hook:
		o.chronos_hook = true
		var me = p
		o.para_fail_hooks.append(func():
			if me.ab():
				me.g.damage(o, 5, "ability", me))


func on_damaged(_amt: int, src: String) -> void:
	if src == "atk" and p.ab():
		opp.inflict("para", 2)


func info() -> Array:
	return ["Round timer stopped"]
