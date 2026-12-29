extends BotsCase
## I giocatori automatici e il simulatore nelle notti della campagna.

const NIGHT_MODES: Array[String] = ["reasoned", "attentive", "random"]


## Ogni notte, ogni squadra: nessuna azione rifiutata, e niente che la notte non abbia.
func test_nights_are_played_by_their_rules() -> void:
	for night in range(1, Nights.count() + 1):
		eq(Simulate.choose_night(night), true)
		var orders := {}
		for mode in NIGHT_MODES:
			for number in Simulate.teams().size():
				var cell: Dictionary = Simulate._cell(number)
				var c := CountingController.new()
				var record: Dictionary = Simulate.play(c, 11, cell.order, cell.bosses, Simulate._make_bot(mode, 11), night)
				var name := "notte %d, %s, %s" % [night, mode, cell.order]
				var s := c.state
				orders[s.char_order] = true
				eq([s.night, s.char_order, s.boss_order], [night, cell.order, Nights.bosses(night)], name)
				ok(s.phase == &"won" or s.phase == &"lost", name)
				eq(record.durations.size(), Nights.rounds(night) if record.won else s.round - 1, name)
				eq(c.refused, 0, name)
				_check_choices(s, record, name)
		eq(orders.size(), Nights.teams(night).size(), "notte %d: giocano tutte le squadre" % night)
	Simulate.choose_night(0)


func _check_choices(s: RunState, record: Dictionary, name: String) -> void:
	for offered: Array in record.offers:
		for id: StringName in offered:
			ok(Db.card(id).di.all(func(hero: StringName) -> bool: return hero in s.char_order), "%s: %s" % [name, id])
			ok(id != &"occhi_chiusi" or Nights.rule(s.night, &"nebbia_fitta") == null, name)
	if Nights.rule(s.night, &"niente_artefatti"):
		eq([s.artifact, s.seen_artifacts], [&"", []], name)
	for id: StringName in s.stats.upgrades_bought:
		ok(id in s.upgrades or Db.hero_upgrade(id).eroe in s.char_order, "%s: %s" % [name, id])


## Le squadre di una notte giocano gli stessi semi, una partita dopo l'altra, contro i boss di quella notte.
func test_teams_share_the_seeds() -> void:
	Simulate.choose_night(2)
	eq(Simulate.teams(), Nights.teams(2))
	for number in 6:
		@warning_ignore("integer_division")
		eq(Simulate._seed(number, 100), 100 + number / 2)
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
	eq(Simulate.teams().size(), 24)
	Simulate.choose_night(3)
	Simulate.choose_night(0)
	eq(Simulate.teams().size(), 24, "la partita libera torna com'era")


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
	Db.override("notti.3.avanti", 5)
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


## In preparazione nel round dato di una notte, senza carte.
func _in_prep(night: int, team: Array, round_number: int) -> RunController:
	var c := RunController.new()
	c.start(1, night)
	c.state.char_order.assign(team)
	c.state.round = round_number
	c.state.offered.clear()
	c.state.phase = &"prep"
	return c
