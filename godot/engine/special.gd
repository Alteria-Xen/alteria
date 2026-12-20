## A special move such as Kirby's Copy Ability or Zelda's Phantom Slash.
class_name Special
extends RefCounted

var key: String
var beats: Array = []
var loses: Array = []
var ties: Array = []
var dmg := 0
var beats_all := false
var ignore_dodge := false
var blockable := true
var label: String
var icon: String


func _init(k: String, o: Dictionary = {}) -> void:
	key = k
	beats = o.get("beats", [])
	loses = o.get("loses", [])
	ties = o.get("ties", [])
	dmg = o.get("dmg", 0)
	beats_all = o.get("beats_all", false)
	ignore_dodge = o.get("ignore_dodge", false)
	blockable = o.get("blockable", true)
	label = o.get("label", k)
	icon = o.get("icon", "✨")
