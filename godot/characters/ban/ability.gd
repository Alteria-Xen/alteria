# Hunter Fest: once per battle, steal up to 50 attack points (enemy attacks can't drop below 5)
# for 4 rounds; then both reset.
extends Ability

var fest = 0
var used = false
var saved = null


func init() -> void:
	fest = 0
	used = false
	saved = null


func start_turn() -> void:
	if p.auto and not used and p.ab():
		hunter_fest()


func choices() -> Array:
	return [Rules.choice("fest", "Hunter Fest", "Steal up to 50 attack points for 4 turns, then both reset")] if not used and p.ab() else []


func choose(_id: String) -> void:
	hunter_fest()


func hunter_fest() -> void:
	var o = opp
	used = true
	fest = 999 if Rules.timer_stopped(p) else 4
	saved = [p.base.duplicate(), o.base.duplicate()]
	var pool := 50
	var stolen := 0
	while pool > 0:
		var m: String = Rules.argmax_by(Rules.BASIC, func(k): return o.base[k])
		if o.base[m] <= 5:
			break
		o.base[m] -= 5
		pool -= 5
		stolen += 5
	var i := 0
	while stolen > 0:
		p.base[Rules.BASIC[i % 3]] += 5
		stolen -= 5
		i += 1
	g.say("%s: Hunter Fest! Stole %s attack points" % [p.label, 50 - pool], "big")


func end_turn() -> void:
	if fest > 0:
		fest -= 1
		if fest == 0:
			p.base = saved[0]
			opp.base = saved[1]
			g.say("Hunter Fest ends: stats reset", "big")


func info() -> Array:
	if fest:
		return ["Hunter Fest: %s turn(s)" % fest]
	return ["Hunter Fest used"] if used else ["Hunter Fest ready"]
