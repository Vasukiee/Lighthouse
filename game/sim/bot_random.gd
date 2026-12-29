class_name BotRandom
extends RefCounted
## Giocatore automatico che sceglie a caso. Sa solo ciò che vede un giocatore vero.

## Probabilità di provare un altro acquisto.
const BUY_AGAIN := 0.8

var _rng := RandomNumberGenerator.new()
## Per i potenziamenti dell'eroe: così gli Occhi non cambiano le altre scelte.
var _hero_rng := RandomNumberGenerator.new()


## Le sue scelte dipendono da questo seme, non da quello della partita.
@warning_ignore("shadowed_global_identifier")
func _init(seed: int) -> void:
	_rng.seed = hash([seed, "bot"])
	_hero_rng.seed = hash([seed, "hero"])


func pick_card(_s: RunState, offered: Array[StringName]) -> StringName:
	return offered[_rng.randi_range(0, offered.size() - 1)]


## Compra a caso per il faro e per l'eroe.
func shop(c: RunController) -> void:
	shop_for_tower(c)
	shop_for_hero(c)


func shop_for_tower(c: RunController) -> void:
	_shop_among(c, Db.ids(&"potenziamenti"), _rng)


func shop_for_hero(c: RunController) -> void:
	_shop_among(c, Db.hero_upgrades_of(c.state.active()), _hero_rng)


## Continua finché ne ha voglia o trova qualcosa che non può permettersi.
func _shop_among(c: RunController, ids: Array[StringName], rng: RandomNumberGenerator) -> void:
	while rng.randf() < BUY_AGAIN:
		var id := ids[rng.randi_range(0, ids.size() - 1)]
		if not c.state.can_buy(id):
			return
		c.buy(id, c.state.upgrade_level(id))


func light(_s: RunState) -> StringName:
	return Db.LIGHT_MODES[_rng.randi_range(0, Db.LIGHT_MODES.size() - 1)]
