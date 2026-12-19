# Rock breaks blocks and inflicts 2 Burn on a blocker. Scissors into a block heals 10 and resets
# their block. Paper draws deal 5. Flame Boulder: after you block, your next block deals 20.
extends Ability

var enh = false


func init() -> void:
	enh = false


func vs_block(m: String) -> Variant:
	return p.atk("R") if m == "R" and p.ab() else null


func extra_events(x: String, y: String) -> Array:
	var ev := []
	var o = opp
	if x == "R" and y == "B" and p.ab():
		ev.append(["call", func(): o.inflict("burn", 2)])
		ev.append(["bonus", p, 20.0 / opp.hp_eff()])
	if x == "S" and y == "B" and p.ab():
		ev.append(["heal", p, 10])
		ev.append(["call", func(): o.blk_cd = 0])
	return ev


func tie_events(m: String, _om) -> Array:
	return [["abil", p, opp, 5]] if m == "P" and p.ab() else []


func block_events(_om, _amt: int) -> Array:
	return [["abil", p, opp, 20]] if enh and p.ab() else []


func on_block_used() -> void:
	enh = true


func end_turn() -> void:
	if opp.last_move == "B":
		enh = false


func info() -> Array:
	return ["Flame Boulder ready"] if enh else []
