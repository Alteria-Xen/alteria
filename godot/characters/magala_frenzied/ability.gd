# Hits heal 15, blocks heal 5; when an attack damages you, the opponent heals 15 and gets
# 2 Blacken. After 6 turns, ascend: Shagaru Magala at 110+ HP or after 3 hits or 3 blocks,
# otherwise Chaotic Magala.
extends Ability

var t0 = 0
var hits = 0
var blocks = 0


func init() -> void:
	t0 = g.turn
	hits = 0
	blocks = 0


func on_win(_m: String, dealt: int, _om) -> void:
	hits += 1
	if dealt > 0 and p.ab():
		p.heal(15)


func on_block_success(_om, _amt: int) -> void:
	blocks += 1
	if p.ab():
		p.heal(5)


func on_damaged(_amt: int, src: String) -> void:
	if src == "atk" and p.ab():
		opp.heal(15)
		opp.inflict("blacken", 2)


func start_turn() -> void:
	if g.turn - t0 >= 6 and not Rules.timer_stopped(p):
		if p.hp >= 110 or hits >= 3 or blocks >= 3:
			p.become("magala_shagaru", 100)
		else:
			p.become("magala_chaotic", 100)
		p.maxhp = 100


func info() -> Array:
	return ["Ascension in %s" % maxi(0, 6 - (g.turn - t0)), "Hits %s/3, blocks %s/3" % [hits, blocks]]
