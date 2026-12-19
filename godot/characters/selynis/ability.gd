# Icy Touch: Rock hits give 1 Frost (never above 1). Plague Strike: Paper hits bring Poison up
# to 2. Obliterate: consume the opponent's Poison and Frost; this turn every attack deals 50
# (25 into a block).
extends Ability

var obl = false


func init() -> void:
	obl = false


func can_obliterate() -> bool:
	var o = opp
	return not obl and p.ab() and o.poison > 0 and o.frost_stacks > 0


func start_turn() -> void:
	if p.auto and can_obliterate():
		obliterate()


func choices() -> Array:
	return [Rules.choice("obl", "Obliterate", "Consume their Poison and Frost: your attack this turn deals 50 (25 into a block)")] if can_obliterate() else []


func choose(_id: String) -> void:
	obliterate()


func obliterate() -> void:
	var o = opp
	o.poison = 0
	o.frost_stacks = 0
	o.frostbite = 0
	obl = true
	g.say("%s: Obliterate! %s's Poison and Frost are consumed" % [p.label, o.label], "big")


func atk(m: String) -> int:
	return 50 if obl and m in Rules.BASIC and p.ab() else super.atk(m)


func vs_block(m: String) -> Variant:
	return 25 if obl and m in Rules.BASIC and p.ab() else null


func on_win(m: String, dealt: int, _om) -> void:
	if dealt <= 0 or not p.ab():
		return
	var o = opp
	# Icy Touch: Frost from her never goes above 1
	if m == "R" and not o.status_immune() and o.frost_stacks < 1:
		o.frost_stacks = 1
		g.say("%s: Frost 1/3 (Icy Touch)" % o.label, "status")
	if m == "P":  # Plague Strike: 2 Poison, never above 2
		var add := maxi(0, mini(2, 2 - o.poison))
		if add:
			o.inflict("poison", add)


func end_turn() -> void:
	if obl:
		obl = false


func bonus_value(x: String, _ox, outcome: String) -> float:
	if outcome != "hit":
		return 0.0
	var o = opp
	if x == "R" and not (o.frost_stacks > 0):
		return 10.0 / o.hp_eff()
	if x == "P" and o.poison < 2:
		return 10.0 * (2 - o.poison) / o.hp_eff()
	return 0.0


func info() -> Array:
	var o = opp
	return ["Obliterate this turn" if obl else ("Obliterate ready" if o.poison > 0 and o.frost_stacks > 0 else "Obliterate needs Poison + Frost")]
