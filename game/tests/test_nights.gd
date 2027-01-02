extends TestCase
## Le notti della campagna: cosa cambia rispetto alla partita libera, che è la notte 0 e resta com'era.
## I valori attesi sono quelli della spec della campagna, sezioni 3, 4 e 6.

const Simulate := preload("res://sim/simulate.gd")
const SEEDS := 20
const CHAPTER: Array[int] = [1, 2, 3, 4, 5, 6]


func test_free_run_is_the_same() -> void:
	eq([Nights.rounds(0), Nights.places(0)], [15, 3])
	eq(Nights.teams(0).size(), 120)
	eq(RunState.new_run(5).night, 0)
	eq(RunState.new_run(5).aid, false)
	eq(Nights.heroes(0), Db.ids(&"personaggi"))
	eq([Nights.bosses(0).size(), Nights.enemy_level(0, 7), Nights.moons(0), Nights.rule_ids(0).size()], [0, 7.0, 0, 0])


func test_first_chapter() -> void:
	eq([Nights.count(), Nights.total()], [30, 30])
	var rounds := [5, 10, 10, 5, 10, 10]
	var heroes := [[&"becchino"], [&"becchino", &"veggente"], [&"becchino", &"veggente"], [&"veggente"],
			[&"becchino", &"veggente"], [&"becchino", &"veggente"]]
	var bosses := [[&"palombaro"], [&"palombaro", &"banco"], [&"soffio", &"palombaro"], [&"soffio"],
			[&"banco", &"soffio"], [&"palombaro", &"banco"]]
	var rules := [[&"niente_artefatti"], [&"niente_artefatti"], [], [], [&"branco"], [&"nebbia_fitta"]]
	for i in 6:
		eq(Nights.rounds(i + 1), rounds[i])
		eq(Nights.bosses(i + 1).size() * Db.rules().partita.round_per_blocco, rounds[i])
		eq(Nights.places(i + 1), heroes[i].size())
		eq(Nights.heroes(i + 1), heroes[i])
		eq(Nights.bosses(i + 1), bosses[i])
		eq(Nights.rule_ids(i + 1), rules[i])
		ok(Nights.moons(i + 1) >= 1 and Nights.moons(i + 1) <= 5)
	eq(Nights.heroes(1), [&"becchino"] as Array[StringName])
	eq(Nights.teams(2).size(), 2)
	eq(Nights.rule(1, &"niente_artefatti"), true)
	eq(Nights.rule(5, &"branco"), [&"naufrago", &"levriero"])
	eq(Nights.rule(5, &"nebbia_fitta"), null)


func test_teams() -> void:
	eq(Nights.teams(1), [[&"becchino"]])
	eq(Nights.teams(3), [[&"becchino", &"veggente"], [&"veggente", &"becchino"]])
	for night in Nights.count() + 1:
		var teams := Nights.teams(night)
		for team: Array[StringName] in teams:
			eq(teams.count(team), 1, str(team))
			ok(Nights.is_team(team, night), "notte %d: %s" % [night, team])
	for wrong: Array in [[], [&"veggente"], [&"veggente", &"veggente"], [&"veggente", &"guardiano"],
			[&"becchino", &"veggente", &"guardiano"]]:
		eq(Nights.is_team(Array(wrong, TYPE_STRING_NAME, &"", null), 2), false, str(wrong))


func test_alone() -> void:
	for night: int in [1, 4]:
		for number in 50:
			var c := RunController.new()
			c.start(number, night)
			eq(c.state.phase, &"card")
			eq(c.state.offered.map(func(id: StringName) -> StringName: return Db.card(id).tipo),
					[&"personaggio", &"personaggio", &"patto"])
			ok(c.state.offered[0] != c.state.offered[1])
			eq(c.state.char_order, Nights.heroes(night))
			eq(c.state.supports().size(), 0)


## Da soli non aiuta nessuno: di Voci nella nebbia resterebbe solo il prezzo. Tutto il resto esce ancora.
func test_no_useless_card_alone() -> void:
	for night: int in [1, 2, 4]:
		var seen := {}
		for number in 200:
			for id in Deck.offer(_state(number, night)):
				seen[id] = true
		var hero := Nights.heroes(night)[0]
		for id in Db.ids(&"carte"):
			var card := Db.card(id)
			if card.tipo != &"sincronia" and (card.di.is_empty() or hero in card.di):
				eq(id in seen, id not in Maps.prizes() and (id != &"voci_nella_nebbia" or night == 2), "notte %d: %s" % [night, id])


## Con una squadra sola si comincia già dalla carta, e chi ascolta lo sa una volta sola.
func test_a_single_team_is_chosen_at_once() -> void:
	var c := RunController.new()
	var changes := [0]
	c.changed.connect(func() -> void: changes[0] += 1)
	var phases := {1: &"card", 2: &"order", 0: &"order"}
	for night: int in phases:
		changes[0] = 0
		c.start(3, night)
		eq([c.state.phase, changes[0]], [phases[night], 1], "notte %d" % night)


func test_night_ends_at_its_last_round() -> void:
	var c := _started(3, 1)
	for number in range(1, 6):
		eq([c.state.round, c.state.is_last_round()], [number, number == 5])
		_win(c)
	eq([c.state.phase, c.state.round], [&"won", 5])
	c = _started(3, 2)
	eq(c.state.total_rounds(), 10)
	for number in range(1, 6):
		eq(c.state.active(), &"becchino")
		_win(c)
	eq([c.state.phase, c.state.round, c.state.active()], [&"card", 6, &"veggente"])
	eq(c.state.offered.map(func(id: StringName) -> StringName: return Db.card(id).tipo),
			[&"personaggio", &"sincronia", &"patto"], "con due eroi le sincronie ci sono")
	c.choose_card(c.state.offered[0])
	for number in range(6, 11):
		eq(c.state.round, number)
		_win(c)
	eq([c.state.phase, c.state.round], [&"won", 10])


func test_bosses_are_those_of_the_night() -> void:
	for night in CHAPTER:
		for number in SEEDS:
			var s := _state(number, night)
			eq(s.boss_order, Nights.bosses(night))
			for boss in s.boss_order.size():
				s.round = (boss + 1) * 5
				eq(RoundGen.generate(s).bosses, [Nights.bosses(night)[boss]])


func test_pack() -> void:
	var seen := {}
	for number in SEEDS:
		for id in _kinds_of_every_round(number, 5):
			seen[id] = true
	eq(seen.size(), 2)
	ok(seen.has_all([&"naufrago", &"levriero"]), str(seen))


func test_thick_fog() -> void:
	var closed_eyes := {5: 0, 6: 0}
	for number in 100:
		for night: int in closed_eyes:
			var s := _state(number, night)
			for block in 2:
				s.round = 1 + 5 * block
				closed_eyes[night] += int(&"occhi_chiusi" in Deck.offer(s))
				Deck.take(s, s.offered[0])
			for i in s.total_rounds():
				s.round = i + 1
				eq(RoundGen.preview(s).is_empty(), night == 6, "notte %d, round %d" % [night, s.round])
	eq(closed_eyes[6], 0)
	ok(closed_eyes[5] > 0, "nelle altre notti esce")


func test_no_artifacts() -> void:
	for night in CHAPTER:
		for number in SEEDS:
			var s := _state(number, night)
			var found: Array[int] = []
			for i in s.total_rounds():
				s.round = i + 1
				Artifacts.offer(s)
				if not s.offered_artifacts.is_empty():
					found.append(s.round)
			eq(found, [] if night <= 2 else [3] if night == 4 else [3, 8], "notte %d" % night)


func test_ahead_changes_only_enemies() -> void:
	const AHEAD := 3
	var debuts := Db.ids(&"nemici").map(func(id: StringName) -> int: return Db.enemy(id).get("dal_round", 0))
	for number in SEEDS:
		for i in 10:
			var where := "seme %d, round %d" % [number, i + 1]
			_shift(0)
			var before := _measure(number, i + 1)
			_shift(AHEAD)
			var after := _measure(number, i + 1)
			Db.reset()
			eq(after.same, before.same, where)
			var rules: Dictionary = Db.rules().composizione
			for measure: Array in [[before, i + 1], [after, i + 1 + AHEAD]]:
				var weight := roundi(rules.base + rules.per_round.campagna * measure[1])
				if RoundGen.is_boss_round(i + 1):
					weight = roundi(weight * rules.quota_con_boss)
				eq(measure[0].weight, weight, where)
				near(measure[0].health, Db.enemy(&"naufrago").salute * (1.0 + Db.rules().nemici.crescita_salute.campagna * (measure[1] - 1)),
						0.001, where)
				# Chi debutta in quel round c'è sempre, chi viene dopo mai.
				ok(measure[0].latest <= measure[1], where)
				eq(measure[0].latest == measure[1], measure[1] in debuts, where)


## Con i nemici quattro round più avanti la Falena, che c'è sempre dal round 14, debutta al 10: anche lì si vede già in preparazione.
func test_ahead_shows_the_guaranteed_debut() -> void:
	_shift(4)
	for number in 100:
		var s := _state(number, 3)
		s.round = 10
		ok(&"falena" in RoundGen.preview(s).kinds, "seme %d" % number)
	Db.reset()


func test_aid() -> void:
	var aid: Dictionary = Db.rules().campagna.scorta
	eq(aid, {salute = 30, olio = 20, dopo_sconfitte = 3})
	for night in CHAPTER:
		var without := RunState.new_run(5, night)
		var s := RunState.new_run(5, night, true)
		eq([without.hp, without.max_hp(), without.oil], [70.0, 70.0, 20])
		eq([s.hp, s.max_hp(), s.oil], [100.0, 100.0, 40])
	var c := RunController.new()
	c.start(5, 1, true)
	c.choose_card(c.state.offered[0])
	for i in 4:
		_win(c)
	eq([c.state.aid, c.state.max_hp()], [true, 100.0], "per tutta la notte")
	c.state.cards.append(&"vetro_incrinato")
	near(c.state.max_hp(), 70.0)


## Da soli mancano aiuti e sincronie: ogni squadra gioca tutta la notte, ordini e artefatti compresi, senza errori.
func test_every_night_can_be_played() -> void:
	for night in CHAPTER:
		for team: Array[StringName] in Nights.teams(night):
			var c := RunController.new()
			c.start(7, night)
			c.choose_order(team)
			var bot := BotAttentive.new()
			while c.state.phase not in [&"won", &"lost"]:
				if c.state.phase == &"card":
					c.choose_card(bot.pick_card(c.state, c.state.offered))
				if not c.state.offered_artifacts.is_empty():
					c.choose_artifact(bot.pick_artifact(c.state))
				bot.shop(c)
				c.set_light(bot.light(c.state))
				ok(c.ignite())
				while not c.combat.finished:
					c.combat.step()
					var action := bot.order(Simulate.seen(c))
					if action.get("kind") == RunController.ARTIFACT:
						c.use_artifact()
					else:
						c.give_order(action)
				c.finish_combat()
			ok(c.state.round <= Nights.rounds(night), "notte %d, %s: round %d" % [night, team, c.state.round])
			eq(c.state.char_order, team)


## Una notte salvata si rilegge uguale. Quelle che nessuno può aver giocato si rifiutano.
func test_saved_nights() -> void:
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	c.start(4, 2, true)
	eq(store.load_run(true), c.state.to_dict())
	c.choose_order(Nights.teams(2)[1])
	c.choose_card(c.state.offered[0])
	c.ignite()
	for i in 100:
		c.combat.step()
	c.save_fight()
	var again := RunController.new(SaveStore.new(temp_dir()))
	eq(again.resume(true), true)
	eq(again.state.to_dict(), c.state.to_dict())
	c.start(4, 2)
	c.choose_order(Nights.teams(2)[1])
	var good := c.state.to_dict()
	var wrong := {
		night = [-1, 7, 1, 3, 2.0], round = [0, 11], aid = [1],
		boss_order = [_names([&"banco", &"palombaro"]), _names([&"palombaro"]), _names([])],
		char_order = [_names([&"veggente"]), _names([&"veggente", &"guardiano"]),
				_names([&"becchino", &"veggente", &"guardiano"])],
	}
	for field: String in wrong:
		for value: Variant in wrong[field]:
			var data := good.duplicate(true)
			data[StringName(field)] = value
			store.save_run(data)
			eq(store.load_run(true), {}, "%s = %s" % [field, value])
	good.stats.kill_times[11] = [1.0]
	store.save_run(good)
	eq(store.load_run(true), {}, "uccisioni dopo l'ultimo round")


## Una partita di prima della campagna è una partita libera. La scorta lì non esiste.
func test_runs_saved_before_the_campaign() -> void:
	var store := SaveStore.new(temp_dir())
	var data := RunState.new_run(8).to_dict()
	var old := data.duplicate(true)
	old.erase(&"night")
	old.erase(&"aid")
	store.save_run(old)
	eq(store.load_run(), data)
	data.aid = true
	store.save_run(data)
	eq(store.load_run(), {})


## Cinque round da soli non valgono una partita: gli obiettivi di chi vince restano da prendere.
func test_a_won_night_is_not_a_won_run() -> void:
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	c.start(3, 1)
	c.choose_card(c.state.offered[0])
	while c.state.phase != &"won":
		_win(c)
	var done: Dictionary = store.profile().achievements.done
	ok(&"prima_campana" in done)
	for id: StringName in [&"alba", &"mai_colpito", &"mani_pulite", &"niente_mura", &"mai_troppa_luce"]:
		ok(id not in done, id)
	eq(store.profile().achievements.last_heroes.size(), 0)


func test_unknown_rule_is_refused() -> void:
	var mistakes := {
		"notti.3.regole": [{luce_rossa = true}, "notti.3.regole: regola sconosciuta: luce_rossa"],
		"notti.1.regole.niente_artefatti": [false, "notti.1.regole.niente_artefatti: può essere solo true"],
		"notti.5.regole.branco": [["naufrago", "larva"], "notti.5.regole.branco: creature impossibili"],
		"notti.5.regole": [{branco = ["levriero"]}, "notti.5.regole.branco: creature impossibili"],
		"notti.2": [{}, "notti.2: manca eroi"],
		"notti.2.eroi": [["becchino", "becchino"], "notti.2: eroi impossibili"],
		"notti.4.eroi": [["nessuno"], "notti.4: eroi impossibili"],
		"notti.4.boss": [["soffio", "banco"], "notti.4: eroi impossibili"],
		"notti.6.boss": [["palombaro", "larva"], "notti.6: boss impossibili"],
		"notti.3.da": [0.5, "notti.3.da: valore impossibile"],
		"notti.3.a": [2, "notti.3.a: valore impossibile"],
		"notti.3.lune": [6, "notti.3.lune: valore impossibile"],
		"regole.campagna": [{notti = 30}, "regole.campagna: manca scorta"],
		"regole.campagna.scorta": [{salute = 30}, "regole.campagna.scorta: manca olio"],
		"regole.campagna.notti": [5, "notti: devono andare da 1 a 5"],
	}
	eq(Db.validate(), PackedStringArray())
	for path: String in mistakes:
		Db.override(path, mistakes[path][0])
		var problems := Db.validate()
		ok(mistakes[path][1] in problems, "%s: trovato %s" % [path, problems])
		Db.reset()


## Anche con valori del tipo sbagliato i problemi si elencano, senza errori di script.
func test_wrong_types_are_refused() -> void:
	var good: Dictionary = Db.night(3)
	var mistakes := [
		[{boss = "soffio"}, "notti.3: boss impossibili"], [{boss = null}, "notti.3: boss impossibili"],
		[{boss = {}}, "notti.3: boss impossibili"], [{eroi = "becchino"}, "notti.3: eroi impossibili"],
		[{eroi = null}, "notti.3: eroi impossibili"], [{da = "2"}, "notti.3.da: valore impossibile"],
		[{da = null}, "notti.3.da: valore impossibile"], [{a = 31.0}, "notti.3.a: valore impossibile"],
		[{lune = "2"}, "notti.3.lune: valore impossibile"], [{lune = null}, "notti.3.lune: valore impossibile"],
		[{regole = ["nebbia_fitta"]}, "notti.3.regole: non è un oggetto"], [{regole = null}, "notti.3.regole: non è un oggetto"],
		[{regole = {branco = "naufrago"}}, "notti.3.regole.branco: creature impossibili"],
	]
	for mistake: Array in mistakes:
		Db.override("notti.3", good.merged(mistake[0], true))
		var problems := Db.validate()
		ok(mistake[1] in problems, "%s: trovato %s" % [mistake[0], problems])
		Db.reset()
	# override() non cambia il tipo di una voce intera.
	for wrong: Variant in ["soffio", null, []]:
		var changed: Dictionary = Db._data.duplicate(true)
		changed[&"notti"]["3"] = wrong
		Db._data = changed
		var problems := Db.validate()
		ok("notti.3: non è un oggetto" in problems, "%s: trovato %s" % [wrong, problems])
		Db.reset()
	eq(Db.validate(), PackedStringArray())


## Un file illeggibile, o che non contiene un oggetto, vale come vuoto: vedi Db._read().
func test_no_nights_at_all() -> void:
	var changed: Dictionary = Db._data.duplicate(true)
	changed[&"notti"] = {}
	Db._data = changed
	eq(Db.validate(), PackedStringArray(["notti: nessuna notte"]))
	Db.reset()


## La salute dei boss è scritta blocco per blocco: una notte non può averne di più.
func test_no_more_bosses_than_health_multipliers() -> void:
	var heroes := ["becchino", "veggente", "guardiano", "cerusico"]
	var bosses := ["palombaro", "soffio", "banco", "palombaro", "soffio"]
	for count: int in [4, 5]:
		Db.override("notti.3", Db.night(3).merged({eroi = heroes.slice(0, count), boss = bosses.slice(0, count)}, true))
		eq("notti.3: boss impossibili" in Db.validate(), count > Db.rules().boss.moltiplicatori_salute.size(), str(count))
		Db.reset()


## Una partita già alla scelta della luce, con la prima squadra possibile.
func _started(number: int, night: int) -> RunController:
	var c := RunController.new()
	c.start(number, night)
	c.choose_order(Nights.teams(night)[0])
	c.choose_card(c.state.offered[0])
	return c


## Vince il round senza giocarlo. Un'offerta di artefatti si rifiuta.
func _win(c: RunController) -> void:
	c.choose_artifact(&"")
	ok(c.ignite(), "round %d" % c.state.round)
	c.combat.finished = true
	c.combat.won = true
	c.finish_combat()


func _state(number: int, night: int) -> RunState:
	var s := RunState.new_run(number, night)
	s.char_order.assign(Nights.teams(night)[0])
	return s


func _kinds_of_every_round(number: int, night: int) -> Array[StringName]:
	var s := _state(number, night)
	var kinds: Array[StringName] = []
	for i in s.total_rounds():
		s.round = i + 1
		for group: Dictionary in RoundGen.generate(s).groups:
			kinds.append_array(group.enemies)
	return kinds


## La notte 3 con i nemici comuni di tanti round più avanti.
func _shift(ahead: int) -> void:
	Db.override("notti.3.da", 1 + ahead)
	Db.override("notti.3.a", 10 + ahead)


## Un round della notte 3: `same` è ciò che _shift() non deve cambiare, il resto riguarda i nemici comuni.
func _measure(number: int, round_number: int) -> Dictionary:
	var s := _state(number, 3)
	s.round = round_number
	Artifacts.offer(s)
	var result := RoundGen.generate(s)
	var c := Combat.new(s, {groups = [], bosses = []})
	var weight := 0
	var latest := 0
	for group: Dictionary in result.groups:
		for id: StringName in group.enemies:
			weight += Db.enemy(id).peso
			latest = maxi(latest, Db.enemy(id).dal_round)
	return {
		same = [s.level_bonus(), c.spawn(&"soffio", 0.0, 9.0).max_hp, s.offered_artifacts, result.bosses, s.max_hp(), s.oil],
		weight = weight, latest = latest, health = c.spawn(&"naufrago", 0.0, 9.0).max_hp,
	}


func _names(ids: Array) -> Array[StringName]:
	return Array(ids, TYPE_STRING_NAME, &"", null)
