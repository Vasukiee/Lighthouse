class_name BotsCase
extends TestCase
## Base dei test che giocano partite intere con i giocatori automatici.

const Simulate := preload("res://sim/simulate.gd")
## Una per ogni squadra possibile.
const GAMES := 24
const NIGHT_MODES: Array[String] = ["reasoned", "attentive", "random"]
## Le notti intere, anche quelle non ancora tarate.
const NIGHTS_FILE := "res://tests/dati/notti_intere.json"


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


## Una partita per notte e per giocatore, ognuno con una squadra diversa: insieme portano tutti gli eroi. Il faro non
## cade, così si gioca fino all'ultimo round.
func _check_nights(from: int, to: int) -> void:
	Db.load_nights(NIGHTS_FILE)
	Db.override("regole.faro.salute", 100000)
	for night in range(from, to + 1):
		var teams := Nights.teams(night)
		var heroes := {}
		for i in NIGHT_MODES.size():
			var team: Array[StringName] = teams[i * 7 % teams.size()]
			var record := _check_night(night, NIGHT_MODES[i], team)
			eq([record.won, record.round], [true, Nights.rounds(night)], "notte %d, %s" % [night, NIGHT_MODES[i]])
			for hero in team:
				heroes[hero] = true
		eq(heroes.size(), Nights.heroes(night).size(), "notte %d: giocano tutti gli eroi" % night)
	Db.reset()


## Nessuna azione rifiutata, e niente che la notte non abbia.
func _check_night(night: int, mode: String, team: Array[StringName]) -> Dictionary:
	Simulate.choose_night(night)
	var c := CountingController.new()
	var record: Dictionary = Simulate.play(c, 11, team, Nights.bosses(night), Simulate._make_bot(mode, 11), night)
	Simulate.choose_night(0)
	var label := "notte %d, %s, %s" % [night, mode, team]
	var s := c.state
	eq([s.night, s.char_order, s.boss_order], [night, team, Nights.bosses(night)], label)
	ok(s.phase == &"won" or s.phase == &"lost", label)
	eq(record.durations.size(), Nights.rounds(night) if record.won else s.round - 1, label)
	eq(c.refused, 0, label)
	for offered: Array in record.offers:
		for id: StringName in offered:
			ok(Db.card(id).di.all(func(hero: StringName) -> bool: return hero in s.char_order), "%s: %s" % [label, id])
			ok(id != &"occhi_chiusi" or Nights.rule(s.night, &"nebbia_fitta") == null, label)
	if Nights.rule(s.night, &"niente_artefatti"):
		eq([s.artifact, s.seen_artifacts], [&"", []], label)
	for mode_used in s.lights_used:
		ok(mode_used in Nights.light_modes(night), "%s: %s" % [label, mode_used])
	for id: StringName in s.stats.upgrades_bought:
		ok(id in Nights.upgrades(night) or (id in s.hero_upgrades and Db.hero_upgrade(id).eroe in s.char_order),
				"%s: %s" % [label, id])
	return record
