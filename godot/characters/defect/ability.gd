# Orb Walker: winning with Rock/Paper/Scissors slots a dark/frost/lightning orb (max 3).
# Orbs trigger at turn end: cleanse 1 status / -5 next damage / 5 damage. Three of a kind trigger
# double and inflict 2 Blacken / 2 Frost / 2 Paralysis, then you lose 2 orbs.
extends Ability

var orbs = []
var new_orb = null


func init() -> void:
	orbs = []


func frost() -> int:
	return 5 * orbs.count("frost") if p.ab() else 0


func on_win(m: String, _dealt: int, _om) -> void:
	if not p.ab() or not m in Rules.BASIC:
		return
	var orb: String = {"R": "dark", "P": "frost", "S": "light"}[m]
	if orbs.size() < 3:
		orbs.append(orb)
		return
	if p.auto:
		# aim for three of a kind: replace an orb that doesn't match the new one (oldest first)
		var i := -1
		for k in orbs.size():
			if orbs[k] != orb:
				i = k
				break
		if i < 0:
			i = 0
		orbs.remove_at(i)
		orbs.append(orb)
	else:
		new_orb = orb


func after_win_ask() -> void:
	if not new_orb:
		return
	var orb: String = new_orb
	new_orb = null
	var opts := []
	for i in orbs.size():
		opts.append({"id": str(i), "label": "Replace orb %s (%s) with %s" % [i + 1, orbs[i], orb]})
	opts.append({"id": "keep", "label": "Keep %s (discard the %s orb)" % [Rules.join(orbs, ", "), orb]})
	var pick = await g.ask(p, {"kind": "choose", "text": "Your orbs are full. Slot the new %s orb?" % orb, "options": opts})
	if pick is String and pick != "keep":
		var i := int(pick)
		g.say("%s replaces a %s orb with %s" % [p.label, orbs[i], orb], "status")
		orbs[i] = orb


func absorb(dmg: int, src: String) -> int:
	var f := frost()
	if f > 0 and src != "status":
		var r := mini(f, dmg)
		if r:
			g.say("Frost orbs absorb %s" % r, "armor")
		dmg -= r
	return dmg


func end_turn() -> void:
	if orbs.is_empty() or not p.ab():
		return
	var triple: bool = orbs.size() == 3 and orbs.count(orbs[0]) == 3
	var mult := 2 if triple else 1
	for o in orbs:
		if o == "dark":
			var done := false
			for st in ["burn", "para", "blacken"]:
				if p.get(st) > 0:
					p.set(st, maxi(0, p.get(st) - mult))
					done = true
					break
			if not done and p.poison > 0:
				p.poison = maxi(0, p.poison - mult)
		elif o == "frost":
			pass  # passive: see absorb()
		else:
			g.damage(opp, 5 * mult, "ability", p)
	if triple:
		var kind: String = orbs[0]
		if kind == "frost":
			g.add_frost(opp, 2, 2, "three Frost orbs")  # Frost from this never goes above 2
		else:
			opp.inflict("blacken" if kind == "dark" else "para", 2)
		orbs = orbs.slice(0, 1)


func bonus_value(x: String, _ox, outcome: String) -> float:
	if outcome == "hit" and x == "S":
		return 15.0 / opp.hp_eff()
	if outcome == "hit" and x == "P":
		return 5.0 / opp.hp_eff()
	return 0.0


func info() -> Array:
	var out := ["Orbs: %s" % (Rules.join(orbs, ", ") if not orbs.is_empty() else "none")]
	if frost():
		out.append("Frost: -%s damage taken" % frost())
	return out
