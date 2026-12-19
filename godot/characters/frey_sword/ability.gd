# Blade Flurry: +5 damage per hit or block (max +15); -1 step on a loss.
extends FreyBase


func temp_bonus(_m: String) -> int:
	return 5 * flurry if p.ab() else 0


func on_win(_m: String, dealt: int, _om) -> void:
	if dealt > 0:
		flurry = mini(3, flurry + 1)


func on_block_success(_om, _amt: int) -> void:
	flurry = mini(3, flurry + 1)


func on_lose(_m: String, _om) -> void:
	flurry = maxi(0, flurry - 1)


func info() -> Array:
	return super.info() + ["Blade Flurry: +%s" % (5 * flurry)]
