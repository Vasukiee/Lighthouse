class_name BotIdle
extends RefCounted
## Chi non tocca niente: prende la prima carta, tiene la luce che trova, non compra e non dà ordini. Per la regola
## generale della difficoltà deve perdere quasi sempre, tranne nelle notti 1-6.


func pick_card(_s: RunState, offered: Array[StringName]) -> StringName:
	return offered[0]


func shop(_c: RunController) -> void:
	pass


func light(s: RunState) -> StringName:
	return s.light_mode


func pick_artifact(_s: RunState) -> StringName:
	return &""


## Non guarda il campo, vedi BotAttentive.looks().
func looks(_tick: int) -> bool:
	return false
