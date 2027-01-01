class_name BotRandom
extends RefCounted
## Giocatore automatico che sceglie a caso. Sa solo ciò che vede un giocatore vero.

## Probabilità di provare un altro acquisto.
const BUY_AGAIN := 0.8
## Probabilità, a ogni passo, di toccare l'artefatto pronto: in media dopo 15 secondi.
const USE_ARTIFACT := 1.0 / 300.0

var _rng := RandomNumberGenerator.new()
## Per i potenziamenti dell'eroe: così gli Occhi non cambiano le altre scelte.
var _hero_rng := RandomNumberGenerator.new()
## Lo stesso per gli artefatti.
var _artifact_rng := RandomNumberGenerator.new()
## E per le ondate e le navi.
var _wave_rng := RandomNumberGenerator.new()


## Le sue scelte dipendono da questo seme, non da quello della partita.
@warning_ignore("shadowed_global_identifier")
func _init(seed: int) -> void:
	_rng.seed = hash([seed, "bot"])
	_hero_rng.seed = hash([seed, "hero"])
	_artifact_rng.seed = hash([seed, "artifact"])
	_wave_rng.seed = hash([seed, "waves"])


func pick_card(_s: RunState, offered: Array[StringName]) -> StringName:
	return offered[_rng.randi_range(0, offered.size() - 1)]


## Compra a caso per il faro e per l'eroe.
func shop(c: RunController) -> void:
	shop_for_tower(c)
	shop_for_hero(c)


func shop_for_tower(c: RunController) -> void:
	_shop_among(c, Nights.upgrades(c.state.night), _rng)


func shop_for_hero(c: RunController) -> void:
	_shop_among(c, Db.hero_upgrades_of(c.state.active()), _hero_rng)


## Continua finché ne ha voglia o trova qualcosa che non può permettersi.
func _shop_among(c: RunController, ids: Array[StringName], rng: RandomNumberGenerator) -> void:
	while rng.randf() < BUY_AGAIN:
		var id := ids[rng.randi_range(0, ids.size() - 1)]
		if not c.state.can_buy(id):
			return
		c.buy(id, c.state.upgrade_level(id))


func light(s: RunState) -> StringName:
	var modes := s.lights_now()
	return modes[_rng.randi_range(0, modes.size() - 1)]


## Quale di due ondate attirare.
func wants_heavy(_s: RunState) -> bool:
	return _wave_rng.randf() < 0.5


## Quale nave aprire, -1 per nessuna.
func wants_ship(s: RunState) -> int:
	var ships := Ships.offered(s)
	return -1 if ships.is_empty() else _wave_rng.randi_range(0, ships.size()) - 1


## Una delle proposte, o &"" per lasciarle.
func pick_artifact(s: RunState) -> StringName:
	return (s.offered_artifacts + [&""])[_artifact_rng.randi_range(0, s.offered_artifacts.size())]


## Non guarda il campo, vedi BotAttentive.looks().
func looks(_tick: int) -> bool:
	return false


## Non comanda l'eroe: usa solo l'artefatto, quando capita. Vedi BotAttentive.order().
func order(view: Dictionary) -> Dictionary:
	if view.artifact != &"" and _artifact_rng.randf() < USE_ARTIFACT:
		return {kind = RunController.ARTIFACT}
	return {}
