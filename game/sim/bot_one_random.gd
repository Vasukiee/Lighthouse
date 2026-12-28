class_name BotOneRandom
extends BotReasoned
## Il ragionato che sbaglia una cosa sola: quella la sceglie come il giocatore a caso.

## Acquisti del faro, acquisti dell'eroe, luce regolata e carte.
const PARTS: Array[StringName] = [&"tower", &"hero", &"light", &"cards"]

var _part: StringName
var _random: BotRandom


## `part` è una di PARTS. Il seme è quello che avrebbe il giocatore a caso.
@warning_ignore("shadowed_global_identifier")
func _init(part: StringName, seed: int) -> void:
	_part = part
	_random = BotRandom.new(seed)


func pick_card(s: RunState, offered: Array[StringName]) -> StringName:
	return _random.pick_card(s, offered) if _part == &"cards" else super(s, offered)


func light(s: RunState) -> float:
	return _random.light(s) if _part == &"light" else super(s)


func _shop_for_tower(c: RunController) -> void:
	if _part == &"tower":
		_random.shop_for_tower(c)
	else:
		super(c)


func _shop_for_hero(c: RunController) -> void:
	if _part == &"hero":
		_random.shop_for_hero(c)
	else:
		super(c)
