# Rock gives armor (max 30). Paper has a 3-turn cooldown. Scissors wins give you Holy.
# Blue Crystal: blocking gives +10 damage for 2 turns. Holy doubles these effects.
extends Ability

var pcd = 0
var crystal = 0


func init() -> void:
	pcd = 0
	crystal = 0


func mult() -> int:
	return 2 if p.holy > 0 else 1


func moves() -> Array:
	return super.moves().filter(func(m): return not (m == "P" and pcd > 0))


# Rock armor on every use; Scissors Holy only on a win
func on_attack_used(m: String) -> void:
	if not p.ab():
		return
	if m == "P":
		pcd = 3
	if m == "R":
		var a: int = p.armor
		p.armor = mini(30, p.armor + 10 * mult())
		if p.armor > a:
			g.say("%s gains %s armor" % [p.label, p.armor - a], "armor")


func on_win(m: String, _dealt: int, _om) -> void:
	if not p.ab():
		return
	if m == "S" and p.holy == 0:
		p.inflict("holy", 2)


func on_block_used() -> void:
	if not p.ab():
		return
	crystal = 2
	if p.holy > 0:
		var red := mult()
		pcd = maxi(0, pcd - red)
		p.blk_cd = maxi(0, p.blk_cd - red)


func temp_bonus(_m: String) -> int:
	return 10 * mult() if crystal > 0 and p.ab() else 0


func end_turn() -> void:
	if pcd > 0:
		pcd -= 1
	if crystal > 0:
		crystal -= 1


func info() -> Array:
	var o := ["Paper cooldown: %s" % pcd if pcd else "Paper ready"]
	if crystal:
		o.append("Blue Crystal active")
	return o
