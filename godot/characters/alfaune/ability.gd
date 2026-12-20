# Cursed Roots: after dealing damage, curse one enemy attack for 1 turn (25 damage if they use it).
# Without an active curse, Scissors draws inflict 1 Poison.
# Strangle: a successful block disables one enemy attack for 3 turns.
extends Ability

var curse_next = null
var curse_pending = false
var strangle_pending = false


func init() -> void:
	curse_next = null
	curse_pending = false
	strangle_pending = false


func _strongest(o) -> String:
	return Rules.argmax_by(Rules.BASIC, func(k): return o.atk(k))


func on_win(_m: String, dealt: int, _om) -> void:
	if dealt > 0 and p.ab():
		if p.auto:
			curse_next = _strongest(opp)
		else:
			curse_pending = true


func start_turn() -> void:
	if curse_next:
		opp.cursed = curse_next
		curse_next = null


func choices() -> Array:
	var out := []
	if curse_pending:
		for m in Rules.BASIC:
			var c := Rules.choice("curse" + m, "Curse their %s" % Rules.MOVE_NAMES[m], "25 damage if they use it this turn")
			c["required"] = true
			out.append(c)
	if strangle_pending:
		for m in Rules.BASIC:
			var c := Rules.choice("str" + m, "Strangle their %s" % Rules.MOVE_NAMES[m], "Disabled for 2 turns")
			c["required"] = true
			out.append(c)
	return out


func choose(id: String) -> void:
	if id.begins_with("curse"):
		opp.cursed = id[5]
		curse_pending = false
		g.say("%s curses %s's %s" % [p.label, opp.label, Rules.MOVE_NAMES[id[5]]], "big")
	else:
		opp.disabled[id[3]] = 2
		strangle_pending = false
		g.say("%s strangles %s's %s" % [p.label, opp.label, Rules.MOVE_NAMES[id[3]]], "big")


func after_choices() -> void:
	var o = opp
	if curse_pending:
		curse_pending = false
		o.cursed = _strongest(o)
		g.say("%s curses %s's %s" % [p.label, o.label, Rules.MOVE_NAMES[o.cursed]], "big")
	if strangle_pending:
		strangle_pending = false
		var b := _strongest(o)
		o.disabled[b] = 2
		g.say("%s strangles %s's %s" % [p.label, o.label, Rules.MOVE_NAMES[b]], "big")


func tie_events(m: String, _om) -> Array:
	if m == "S" and p.ab() and not opp.cursed:
		var o = opp
		return [["call", func(): o.inflict("poison", 1)], ["bonus", p, 10.0 / opp.hp_eff()]]
	return []


func on_block_success(_om, _amt: int) -> void:
	if not p.ab():
		return
	if p.auto:
		opp.disabled[_strongest(opp)] = 3
	else:
		strangle_pending = true


func bonus_value(_x: String, _ox, outcome: String) -> float:
	return 0.12 if outcome == "blocked" else (0.06 if outcome == "hit" else 0.0)
