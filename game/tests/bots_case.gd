class_name BotsCase
extends TestCase
## Base dei test che giocano partite intere con i giocatori automatici.

const Simulate := preload("res://sim/simulate.gd")
## Una per ogni squadra possibile.
const GAMES := 24


## Conta le azioni rifiutate.
class CountingController extends RunController:
	var actions := 0
	var refused := 0

	func choose_order(ids: Array[StringName]) -> bool:
		return _count(super(ids))

	func choose_card(id: StringName) -> bool:
		return _count(super(id))

	func choose_artifact(id: StringName) -> bool:
		return _count(super(id))

	func buy(id: StringName, from_level: int) -> bool:
		return _count(super(id, from_level))

	func set_light(mode: StringName) -> bool:
		return _count(super(mode))

	func ignite() -> bool:
		return _count(super())

	func finish_combat() -> bool:
		return _count(super())

	func _count(accepted: bool) -> bool:
		actions += 1
		if not accepted:
			refused += 1
		return accepted


func _check_finishes(make_bot: Callable) -> void:
	var orders := Simulate.teams()
	for number in GAMES:
		var c := CountingController.new()
		c.start(number)
		Simulate.play(c, number, orders[number % orders.size()], c.state.boss_order, make_bot.call(number))
		ok(c.state.phase in [&"won", &"lost"], "partita %d: %s" % [number, c.state.phase])
		eq(c.refused, 0, "partita %d" % number)
		ok(c.actions > 4, "partita %d" % number)
