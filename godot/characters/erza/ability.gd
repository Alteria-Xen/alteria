# Requip: after turn 2, a block lets you change into one of three armors.
extends ErzaBase


func info() -> Array:
	return ["Requip on block" if p.cur_turn > 2 else "Requip after turn 2"]
