# Fortitude: survive one fatal blow at 5 HP (once per game).
extends FreyBase


func init() -> void:
	super.init()
	if not fort_used:
		fort = true
