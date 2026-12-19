# Clear Heart: at 50 HP or less, Rock +10 and Scissors +20. Requip on a draw.
extends ErzaBase


func temp_bonus(m: String) -> int:
	return {"R": 10, "P": 0, "S": 20}[m] if p.hp <= 50 and p.ab() else 0


func on_tie(_m: String, _om) -> void:
	if not p.auto and p.ab():
		requip_pending = true


func info() -> Array:
	return ["Requip on a draw"]
