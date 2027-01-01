extends BotsCase
## Il simulatore gioca più in fretta del gioco, ma le stesse partite.


## Un combattimento per ogni cosa che rallenta o allunga la portata: finisce uguale a quello vero, passo per passo.
func test_fast_combat_is_the_same_combat() -> void:
	var different := {}
	for hero: StringName in [&"becchino", &"veggente", &"guardiano", &"cerusico"]:
		for case: Array in [
			# [carte, livelli del Sale, artefatto]
			[[], 0, &""], [[], 2, &""], [[&"ultimo_metro", &"ossa_e_filo"], 0, &""], [[&"luce_pulita", &"fossa_luminosa"], 0, &""],
			[[], 0, &"cassa_di_sale"], [[&"occhio_nel_buio"], 0, &"razzo"], [[], 1, &"razzo"], [[], 0, &"campana"],
			[[], 0, &"ampolla"], [[&"notte_corta", &"vetro_incrinato"], 0, &""],
		]:
			var plain := _fight(hero, case, false)
			eq(_fight(hero, case, true), plain, "%s %s" % [hero, case])
			different[plain] = true
	ok(different.size() > 28, "casi quasi tutti diversi: %d" % different.size())


## [passi, stato alla fine] di un combattimento. L'artefatto si usa appena serve dal passo 200. Il Sale e le Mura salgono
## di un livello a metà, come quando si comprano.
func _fight(hero: StringName, case: Array, fast: bool) -> Array:
	var c: RunController = FastController.new() if fast else RunController.new()
	c.start(11)
	var s := c.state
	s.char_order.assign([hero] + Db.ids(&"personaggi").filter(func(id: StringName) -> bool: return id != hero).slice(0, 3))
	# Con il boss, che arriva fino al faro: così serve anche la Campana.
	s.round = 5
	s.phase = &"prep"
	s.hp = 1e5
	# L'Ampolla serve solo dove la luce è corta.
	s.light_mode = &"stretta" if case[2] == &"ampolla" else &"larga"
	s.cards.assign(case[0])
	s.upgrades[&"sale"] = case[1]
	s.artifact = case[2]
	c.ignite()
	eq(c.combat is FastController.FastCombat, fast)
	if fast:
		SimMeasures.new().begin(c.combat)
	var used := false
	while not c.combat.finished:
		c.combat.step()
		if c.combat.tick >= 200 and not used:
			used = c.use_artifact()
		if c.combat.tick == 300 and case[1] > 0:
			s.upgrades[&"sale"] += 1
			s.upgrades[&"mura"] += 1
	eq(used, case[2] != &"", "%s %s: artefatto usato" % [hero, case])
	return [c.combat.tick, s.to_dict()]


## Partite intere, con le carte e gli acquisti che capitano: la riga è quella che darebbe il gioco vero.
func test_fast_games_are_the_same_games() -> void:
	for case: Array in [[0, "reasoned", 40], [0, "random", 77], [0, "attentive", 130], [14, "attentive", 3], [16, "random:cards", 9],
			[24, "reasoned", 20], [205, "attentive", 4], [209, "attentive", 12], [213, "reasoned", 7]]:
		Simulate.choose_night(case[0])
		var record: Dictionary = Simulate.run_record(case[1], case[2], 50)
		var cell: Dictionary = Simulate._cell(case[2])
		var seed_number: int = Simulate._seed(case[2], 50)
		var plain: Dictionary = Simulate.play(RunController.new(), seed_number, cell.order, cell.bosses,
				Simulate._make_bot(case[1], seed_number), case[0])
		for key: String in plain:
			eq(record[key], plain[key], "%s: %s" % [case, key])
	Simulate.choose_night(0)
	Db.reset()


## Guarda sempre, anche quando non serve.
class AlwaysLooking extends BotAttentive:
	func looks(_tick: int) -> bool:
		return true


## L'attento non guarda il campo quando non potrebbe rispondere: gli ordini restano gli stessi.
func test_attentive_looks_only_when_needed() -> void:
	for order: Array[StringName] in [Simulate.teams()[0], Simulate.teams()[20]] as Array[Array]:
		var boss_order := Db.first_bosses()
		if order == Simulate.teams()[20]:
			boss_order[1] = &"relitto"
		var records := [BotAttentive.new(), AlwaysLooking.new()].map(func(bot: RefCounted) -> Dictionary:
			return Simulate.play(FastController.new(), 5, order, boss_order, bot))
		eq(records[0], records[1], str(order))
	var bot := BotAttentive.new()
	bot._last_order = 100
	bot._views = [{tick = 100}] as Array[Dictionary]
	eq([bot.looks(119), bot.looks(120), bot.looks(1)], [false, true, true], "un round nuovo ricomincia")


## Le squadre di una notte le conta il gioco: chi è obbligato c'è sempre, con i turni decisi ce n'è una sola.
func test_teams_of_every_night() -> void:
	for case: Array in [[2, 2], [7, 4], [8, 6], [9, 6], [10, 1], [15, 6], [16, 24], [20, 2], [26, 1], [28, 24], [30, 24]]:
		eq(Simulate.choose_night(case[0]), true)
		eq(Simulate.teams().size(), case[1], "notte %d" % case[0])
		var orders := {}
		for number: int in case[1]:
			orders[Simulate._cell(number).order] = true
			eq(Simulate._seed(number, 100), 100 + number)
		eq(orders.size(), case[1], "notte %d: una casella per squadra" % case[0])
		eq(Simulate._cell(case[1]).order, Simulate._cell(0).order)
	Simulate.choose_night(0)
	Db.reset()
