extends BotsCase
## I giocatori automatici e il simulatore nelle notti della campagna.

## Ogni notte del primo capitolo, ogni squadra. Delle altre, che ne hanno fino a 24, ne gioca qualcuna _check_nights().
func test_nights_are_played_by_their_rules() -> void:
	for night in range(1, 7):
		var orders := {}
		for mode in NIGHT_MODES:
			for team in Nights.teams(night):
				_check_night(night, mode, team)
				orders[team] = true
		eq(orders.size(), Nights.teams(night).size(), "notte %d: giocano tutte le squadre" % night)


## In una notte ogni partita ha un seme suo e le squadre si alternano, contro i boss di quella notte: con semi in
## comune le vittorie si somiglierebbero, e il margine del rapporto sarebbe troppo stretto.
func test_every_night_game_has_its_seed() -> void:
	Simulate.choose_night(2)
	eq(Simulate.teams(), Nights.teams(2))
	for number in 6:
		eq(Simulate._seed(number, 100), 100 + number)
		eq(Simulate._cell(number).order, Nights.teams(2)[number % 2])
		eq(Simulate._cell(number).bosses, Nights.bosses(2))
	Simulate.choose_night(4)
	eq(range(3).map(func(number: int) -> int: return Simulate._seed(number, 100)), [100, 101, 102])
	var record: Dictionary = Simulate.run_record("random", 1, 100)
	eq([record.order, record.bosses], [[&"veggente"], [&"soffio"]])
	ok(record.offers.size() == 1 and record.round <= 5, "gioca davvero la notte")
	Simulate.choose_night(0)


func test_wrong_nights_change_nothing() -> void:
	for wrong: int in [-1, Nights.count() + 1]:
		eq(Simulate.choose_night(wrong), false)
	eq(Simulate.teams().size(), 120)
	Simulate.choose_night(3)
	Simulate.choose_night(0)
	eq(Simulate.teams().size(), 120, "la partita libera torna com'era")


## Il ragionato non spende per ciò che da lì all'alba non servirebbe più.
func test_reasoned_buys_nothing_useless() -> void:
	# [notte, squadra, round, potenziamento, se lo compra]
	for case: Array in [
		[1, [&"becchino"], 1, &"riserva", false], [1, [&"becchino"], 1, &"lente", false],
		[1, [&"becchino"], 4, &"riparazione", true], [1, [&"becchino"], 5, &"riparazione", false],
		[4, [&"veggente"], 1, &"lente", true],
		[2, [&"becchino", &"veggente"], 4, &"riserva", true], [2, [&"becchino", &"veggente"], 5, &"riserva", false],
		[2, [&"becchino", &"veggente"], 5, &"riparazione", true], [2, [&"becchino", &"veggente"], 10, &"riparazione", false],
		# La Lente allarga solo la Larga: serve se chi combatte, o chi verrà, la usa.
		[2, [&"becchino", &"veggente"], 1, &"lente", true], [2, [&"veggente", &"becchino"], 5, &"lente", true],
		[2, [&"veggente", &"becchino"], 6, &"lente", false],
		# La partita libera resta quella con cui si sono fatte tutte le misure.
		[0, [&"veggente", &"cerusico", &"becchino"], 11, &"lente", true],
		[0, [&"veggente", &"cerusico", &"becchino"], 15, &"riparazione", true],
	]:
		var c := _in_prep(case[0], case[1], case[2])
		c.state.oil = 900
		BotReasoned.new().shop(c)
		eq(case[3] in c.state.stats.upgrades_bought, case[4], str(case))
		ok(&"mura" in c.state.stats.upgrades_bought, str(case))


## Agli occhi della Polena si risponde con la Lente solo se serve. Con la nebbia fitta non c'è niente a cui rispondere.
func test_reasoned_answers_the_preview_in_a_night() -> void:
	Db.override("notti.3.a", 15)
	Db.override("notti.3.da", 6)
	for case: Array in [[[&"becchino", &"veggente"], &"lente"], [[&"veggente", &"becchino"], &"mura"]]:
		var c := _in_prep(3, case[0], 6)
		while &"polena" not in RoundGen.preview(c.state).kinds:
			c.state.seed += 1
		c.state.oil = 20
		BotReasoned.new().shop(c)
		eq(c.state.stats.upgrades_bought, [case[1]], str(case))
	Db.reset()
	var c := _in_prep(6, [&"becchino", &"veggente"], 6)
	eq(RoundGen.preview(c.state), {})
	c.state.oil = 20
	BotReasoned.new().shop(c)
	eq(c.state.stats.upgrades_bought, [&"mura"])


## Il boss contro cui si sceglie l'artefatto è quello della notte.
func test_reasoned_picks_an_artifact_for_the_next_boss() -> void:
	for case: Array in [[3, &"razzo"], [8, &"campana"]]:
		var c := _in_prep(3, [&"becchino", &"veggente"], case[0])
		c.state.offered_artifacts = [&"campana", &"razzo"] as Array[StringName]
		eq(BotReasoned.new().pick_artifact(c.state), case[1], "round %d" % case[0])


## Chi conserva gli Occhi li spende con l'ultimo eroe della notte.
func test_saving_mode_in_a_night() -> void:
	Simulate.choose_night(2)
	for round_number: int in [5, 6]:
		var c := _in_prep(2, [&"becchino", &"veggente"], round_number)
		c.state.eyes = 20
		Simulate._make_bot("saving", 1).shop(c)
		eq(c.state.eyes, 20 if round_number == 5 else 0, "round %d" % round_number)
	Simulate.choose_night(0)


## Dove la luce è fissa si usa quella voluta se si può, altrimenti la più larga permessa. Nemmeno una carta la cambia.
func test_bots_use_only_the_lights_of_the_night() -> void:
	# [luci permesse, eroe, carta, luce del ragionato]
	for case: Array in [
		[["media"], &"veggente", &"", &"media"], [["media"], &"becchino", &"", &"media"],
		[["stretta"], &"becchino", &"", &"stretta"], [["stretta"], &"veggente", &"presagio", &"stretta"],
		[["stretta", "media"], &"veggente", &"", &"media"], [["stretta", "media"], &"becchino", &"stoppino_corto", &"stretta"],
		[["media", "larga"], &"becchino", &"stoppino_corto", &"media"],
	]:
		Db.override("notti.6.regole", {luce_fissa = case[0]})
		var c := _in_prep(6, [case[1]], 1)
		c.state.char_card = case[2]
		eq(BotReasoned.new().light(c.state), case[3], str(case))
		var seen := {}
		var bot := BotRandom.new(3)
		for i in 60:
			seen[String(bot.light(c.state))] = true
		var allowed: Array = case[0].duplicate()
		allowed.sort()
		var used := seen.keys()
		used.sort()
		eq(used, allowed, str(case))
	Db.reset()


## Ciò che la notte non vende non si compra, nemmeno per rispondere agli occhi visti, e non ferma gli altri acquisti.
func test_bots_buy_only_what_is_for_sale() -> void:
	# [regole, potenziamento vietato]
	for case: Array in [
		[{niente_mura = 80}, &"mura"], [{dispensa = 100}, &"riserva"], [{luce_fissa = ["media"]}, &"lente"],
	]:
		Db.override("notti.3.regole", case[0])
		ok(case[1] not in Nights.upgrades(3), str(case))
		var bought_at_random := 0
		for number in range(1, 30):
			for bot: RefCounted in [BotReasoned.new(), BotRandom.new(number)]:
				var c := CountingController.new()
				c.start(number, 3)
				c.state.char_order.assign([&"becchino", &"veggente"])
				c.state.round = 4
				c.state.phase = &"prep"
				c.state.oil = 900
				bot.shop(c)
				var bought: Array = c.state.stats.upgrades_bought
				eq([bought.count(case[1]), c.refused], [0, 0], "%s, seme %d" % [case, number])
				if bot is BotReasoned:
					ok(bought.count(&"riparazione") == 5, str(bought))
				else:
					bought_at_random += bought.filter(func(id: StringName) -> bool: return id in c.state.upgrades).size()
		# Se pescasse anche ciò che è vietato si fermerebbe prima.
		ok(bought_at_random >= 80, "%s: a caso %d acquisti" % [case, bought_at_random])
	Db.reset()


## Con più boss nell'ultimo round si sceglie l'artefatto guardandoli tutti.
func test_reasoned_picks_an_artifact_for_every_boss() -> void:
	for together: Array in [[], ["soffio"]]:
		Db.override("notti.6", Db.night(6).merged({insieme = together}, true))
		for case: Array in [[3, &"campana"], [8, &"razzo" if together else &"campana"]]:
			var c := _in_prep(6, [&"becchino", &"veggente"], case[0])
			c.state.offered_artifacts = [&"campana", &"razzo"] as Array[StringName]
			eq(BotReasoned.new().pick_artifact(c.state), case[1], "%s, round %d" % [together, case[0]])
	Db.reset()


## In preparazione nel round dato di una notte, senza carte.
func _in_prep(night: int, team: Array, round_number: int) -> RunController:
	var c := RunController.new()
	c.start(1, night)
	c.state.char_order.assign(team)
	c.state.round = round_number
	c.state.offered.clear()
	c.state.phase = &"prep"
	return c
