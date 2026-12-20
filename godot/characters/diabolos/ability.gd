# Can't block for the first 3 turns. Demon's Favor: after a successful block against a Technical
# card, negate the opponent's abilities for the rest of the game; your damage becomes R10 P15 S5.
extends Ability

var favor = false
var favor_pending = false


func init() -> void:
	favor = false
	favor_pending = false


func can_block() -> bool:
	if p.cur_turn <= 3 and p.ab() and not Rules.timer_stopped(p):
		return false
	return super.can_block()


func on_block_success(_om, _amt: int) -> void:
	var o = opp
	if favor or not p.ab():
		return
	if p.auto:
		if o.card["class"] == "Technical":
			activate()
	else:
		favor_pending = true


func activate() -> void:
	favor = true
	favor_pending = false
	p.base = {"R": 10, "P": 15, "S": 5}
	g.say("%s: Demon's Favor! Opponent's abilities negated for the rest of the game" % p.label, "big")
	opp.inflict("negated", 1)


func choices() -> Array:
	return [Rules.choice("favor", "Use Demon's Favor", "Negate the opponent's abilities for the rest of the game; your damage becomes R10 P15 S5")] if favor_pending else []


func choose(_id: String) -> void:
	activate()


func after_choices() -> void:
	favor_pending = false


func start_turn() -> void:
	if favor:
		opp.inflict("negated", 1)


func info() -> Array:
	if favor:
		return ["Demon's Favor active"]
	return ["Can't block until turn 4"] if p.cur_turn <= 3 else []
