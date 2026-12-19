# Super Saiyan: at 60 HP or less, transform into Goku SSJ.
extends Ability


func start_turn() -> void:
	if p.auto and p.hp <= 60 and p.ab():
		transform()


func transform() -> void:
	p.become("goku_ssj", p.hp)
	p.maxhp = 100


func choices() -> Array:
	return [Rules.choice("ssj", "Go Super Saiyan", "R60 P30 S40, block CD 1, but take 10 each time you attack")] if p.hp <= 60 and p.ab() else []


func choose(_id: String) -> void:
	transform()


func info() -> Array:
	return ["Super Saiyan available" if p.hp <= 60 else "Super Saiyan at ≤60 HP"]
