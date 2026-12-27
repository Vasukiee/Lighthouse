class_name BotRandom
extends RefCounted
## Giocatore automatico che sceglie a caso. Sa solo ciò che vede un giocatore vero.

## Probabilità di provare un altro acquisto.
const BUY_AGAIN := 0.8

var _rng := RandomNumberGenerator.new()


## Le sue scelte dipendono da questo seme, non da quello della partita.
@warning_ignore("shadowed_global_identifier")
func _init(seed: int) -> void:
	_rng.seed = hash([seed, "bot"])


func pick_card(_s: RunState, offered: Array[StringName]) -> StringName:
	return offered[_rng.randi_range(0, offered.size() - 1)]


## Compra a caso finché ne ha voglia o trova qualcosa che non può permettersi.
func shop(c: RunController) -> void:
	var ids := Db.ids(&"potenziamenti")
	while _rng.randf() < BUY_AGAIN:
		var id := ids[_rng.randi_range(0, ids.size() - 1)]
		var cost := c.state.upgrade_cost(id)
		if cost < 0 or cost > c.state.oil:
			return
		c.buy(id, c.state.upgrades[id])


func light(s: RunState) -> float:
	return _rng.randf_range(s.min_light(), s.max_light())
