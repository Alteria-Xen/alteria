## Base class for a character's abilities.
##
## Each card with abilities has res://characters/<id>/ability.gd, which extends this class
## and overrides the hooks it needs. A card without that file plays with plain stats.
##
## Inside an ability:
##   p    the character (HP, armor, statuses, attack values...)  e.g. p.hp, p.heal(10)
##   opp  the opponent                                            e.g. opp.inflict("burn", 1)
##   g    the game (log, damage, turn number)                     e.g. g.damage(opp, 5, "ability", p)
## Always call hooks through p (p.atk(m), p.hp_eff()...), so a disguise or a copied
## ability layered on top still sees the call.
class_name Ability
extends RefCounted

var p  # Fighter
var g:
	get: return p.g
var opp:
	get: return p.opp

## Set on a copied ability (Kirby, Megaman) or a disguise (Toga): the layer wrapped around this one.
var outer: Ability = null


# ---------------------------------------------------------------- flags
## Abilities work even while Blackened or Negated.
func unnegatable() -> bool: return false
## Immune to every status effect.
func status_immune() -> bool: return false
## Names and icons of special moves: {"K": ["Copy Ability", "🐾"]}.
func special_names() -> Dictionary: return {}
## Akaza's Compass Needle cooldown after use.
func compass_cd() -> int: return 3


# ---------------------------------------------------------------- hooks
func init() -> void: pass
func match_start() -> void: pass
func start_turn() -> void: pass
func end_turn() -> void: pass
func specials() -> Array: return []
func temp_bonus(_m: String) -> int: return 0
func extra_on_loss(_m: String, _dmg: int) -> int: return 0
func on_win(_m: String, _dealt: int, _om) -> void: pass
func on_lose(_m: String, _om) -> void: pass
func on_tie(_m: String, _om) -> void: pass
func tie_events(_m: String, _om) -> Array: return []
func on_block_success(_om, _amt: int) -> void: pass
func block_events(_om, _amt: int) -> Array: return []
func on_blocked(_m: String) -> void: pass
func on_block_used() -> void: pass
func on_damaged(_amt: int, _src: String) -> void: pass
func on_dealt(_amt: int, _src: String) -> void: pass
func on_dodge(_attacker) -> void: pass
func on_attack_used(_m: String) -> void: pass
func on_para_fail() -> void: pass
func unblockable(_m: String) -> bool: return false
func vs_block(_m: String) -> Variant: return null
func lethal_save(_dmg: int) -> bool: return false
## Return true to survive (for example by transforming).
func on_death() -> bool: return false
## AI hint: how much an outcome is worth beyond its damage.
func bonus_value(_x: String, _ox, _outcome: String) -> float: return 0.0
func is_block(m: String) -> bool: return m == "B"
func special_clash(_x: String, _b, _y: String) -> Variant: return null
func wins_ties() -> bool: return false
func hands(m: String) -> Array: return [m]
func extra_events(_x: String, _y: String) -> Array: return []
func absorb(dmg: int, _src: String) -> int: return dmg
func on_armor_hit(_a: int) -> void: pass
func immune_status(_st: String) -> bool: return false
func sync() -> void: pass
func after_choices() -> void: pass
## May ask the player something after winning a clash (Defect's orbs). Can use await.
func after_win_ask() -> void: pass
func on_opp_status_damage(_amt: int) -> void: pass
func undo_effects_on_opp(_since: int) -> void: pass
func compass_ready() -> bool: return false
func set_compass_cd(_v: int) -> void: pass
func forced_dodge(_dmg: int) -> bool: return false
## Damage negation offered before a hit lands: return a label, or null.
func negate_offer(_dmg: int) -> Variant: return null
func auto_negate(_dmg: int) -> bool: return false
func do_negate() -> void: pass

# Optional decisions for human players at the start of a turn: [{id, label, desc, required?}]
func choices() -> Array: return []
func choose(_id: String) -> void: pass
## Extra lines for the battle screen.
func info() -> Array: return []
## A panel of mini cards (summons, weapon shop...): {title, items: [{card_id, label, note}]}, or null.
func panel() -> Variant: return null
## Does this player make a hidden second pick (Akaza)?
func needs_prediction() -> bool: return false
func move_label(_m: String) -> Variant: return null
func move_icon(_m: String) -> Variant: return null
## Label for a free hit option (Darkrai's Dreameater), or null.
func free_hit_label(_m: String) -> Variant: return null


# ---------------------------------------------------------------- overridable basics
# Override these and call super() to fall back to the normal rule.
func atk(m: String) -> int: return p.base_atk(m)
func can_block() -> bool: return p.base_can_block()
func moves() -> Array: return p.base_moves()
func hp_eff() -> int: return p.base_hp_eff()
func would_dodge(dmg: int) -> Variant: return p.base_would_dodge(dmg)
func display_name() -> String: return p.base_name()
func elem() -> Variant: return p.card.get("element")
## Called when this character transforms into another card.
func become(id: String, hp = null) -> void: p.do_become(id, hp)


# ---------------------------------------------------------------- layering helpers
## The innermost ability (what a copy of this character would copy).
func core() -> Ability: return self
## Every ability object in the layers, outermost first.
func layers() -> Array: return [self]
