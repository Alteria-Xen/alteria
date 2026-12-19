# Ataraxia: +10 damage per successful block; -10 each time an attack damages you.
extends ErzaBase

var atx = 0


func init() -> void:
	atx = 0


func temp_bonus(_m: String) -> int:
	return atx if p.ab() else 0


func on_block_success(_om, _amt: int) -> void:
	if p.ab():
		atx += 10


func on_damaged(amt: int, src: String) -> void:
	if src == "atk" and amt > 0:
		atx = maxi(0, atx - 10)


func info() -> Array:
	return ["Ataraxia: +%s" % atx]
