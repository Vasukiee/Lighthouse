extends PlayCase
## Il mare e la squadra: quanto pesano eroi e posti, le ultime vittorie che ricorda, e ciò che se ne legge.

const TEAM: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
const SWAPPED: Array[StringName] = [&"veggente", &"becchino", &"guardiano"]
const OTHER: Array[StringName] = [&"becchino", &"veggente", &"cerusico"]
const USUAL := 0.235


## Un peso per posto più le coppie, ognuno 0,005.
func test_weights() -> void:
	eq(Db.validate(), PackedStringArray())
	for case: Array in [[TEAM, 1 + 6 - 4 - 6], [[&"pescatore", &"guardiano", &"veggente"], -3 - 2 + 2 - 6], [[&"veggente", &"cerusico", &"becchino"], 13],
			[[&"cieco", &"pescatore", &"guardiano"], -3 + 0 - 4 + 3], [[&"becchino", &"pescatore", &"cerusico"], -3], [[], 0], [[&"becchino"], 0], [[&"becchino", &"", &"cieco"], 0]]:
		eq(SeaMood.points(_typed(case[0])), case[1], str(case[0]))
	var all := Nights.teams(0).map(func(team: Array) -> int: return SeaMood.points(team))
	eq([all.size(), all.min(), all.max()], [120, -9, 13])
	for number: int in [1, 6, 11, 15]:
		near(_health(_run_state(TEAM, number)), 26.0 * (1.0 + (USUAL - 3 * 0.005) * (number - 1)), 0.0001)
		near(_health(_run_state(_typed([&"veggente", &"cerusico", &"becchino"]), number)), 26.0 * (1.0 + (USUAL + 13 * 0.005) * (number - 1)), 0.0001)
		var watched := _run_state(TEAM, number)
		watched.sea.seen = 2
		near(_health(watched), 26.0 * (1.0 + (USUAL - 3 * 0.005 + 2 * 0.01) * (number - 1)), 0.0001)


## I boss no, e fuori dalla partita libera niente: nemmeno nella Veglia, che ha la stessa notte 0.
func test_only_common_enemies_of_the_free_run() -> void:
	for boss: StringName in [&"palombaro", &"nenia", &"relitto"]:
		var run := _run_state(SWAPPED, 10)
		var before := Combat.new(run, RoundGen.generate(run)).spawn(boss, 0.0, 9.0).max_hp
		run.sea.seen = 2
		run.char_order = _typed([&"veggente", &"cerusico", &"becchino"])
		eq(Combat.new(run, RoundGen.generate(run)).spawn(boss, 0.0, 9.0).max_hp, before, boss)
	for night: int in [1, 12, 30, 101, 102, 103, Expert.FIRST]:
		var s := RunState.new_run(3, night)
		s.char_order.assign(Nights.teams(night)[0])
		s.sea.seen = 2
		eq(Nights.health_growth(s), 0.09, "notte %d" % night)
	var vigil := RunState.new_run(3)
	vigil.vigil.nemesis = Db.nemesis_ids()[0]
	vigil.char_order = TEAM.duplicate()
	eq(Nights.health_growth(vigil), USUAL)


func test_bad_numbers_are_told() -> void:
	for case: Array in [["pesi.becchino", [1, 2]], ["pesi.becchino", [1, 2, 0.5]], ["pesi", {}], ["coppie", [{"di": ["becchino"], "punti": 1}]],
			["coppie", [{"di": ["becchino", "nessuno"], "punti": 1}]], ["pesi.pescatore", [-90, 0, 0]], ["altro_ordine", 0], ["vittorie", 0]]:
		Db.override("regole.mare." + case[0], case[1])
		ok(not Db.validate().is_empty(), str(case))
		Db.reset()


## La stessa squadra vale un occhio, gli stessi eroi in un altro ordine un quarto, con un eroe diverso niente. Al massimo due.
func test_eyes() -> void:
	for case: Array in [[[], 0], [[TEAM], 1], [[TEAM, TEAM], 2], [[TEAM, TEAM, TEAM, TEAM, TEAM], 2], [[SWAPPED], 0],
			[[SWAPPED, SWAPPED, SWAPPED], 0], [[SWAPPED, SWAPPED, SWAPPED, SWAPPED], 1], [[SWAPPED, SWAPPED, SWAPPED, SWAPPED, SWAPPED], 1],
			[[TEAM, SWAPPED, SWAPPED, SWAPPED, SWAPPED], 2], [[TEAM, SWAPPED, SWAPPED, SWAPPED], 1], [[OTHER, OTHER, OTHER], 0], [[OTHER, TEAM], 1]]:
		eq(SeaMood.eyes(case[0], TEAM), case[1], str(case[0]))


## Vincere aggiunge, e oltre cinque esce la più vecchia. Perdere davvero toglie la più vecchia.
func test_wins_and_losses() -> void:
	var store := SaveStore.new(temp_dir())
	var expected: Array = []
	for i in 7:
		var team: Array[StringName] = [TEAM, SWAPPED, OTHER][i % 3]
		_finish(store, i, team, true)
		expected.append(team)
		eq(_wins(store), expected.slice(-5), "vittoria %d" % i)
	_finish(store, 20, OTHER, false)
	eq(_wins(store), expected.slice(-4))
	for i in 6:
		_finish(store, 30 + i, OTHER, false)
	eq(_wins(store), [], "e senza niente da dimenticare resta così")


## Gli occhi si contano scelta la squadra, e da lì non cambiano più: nemmeno ripresa, nemmeno se intanto il profilo è un altro.
func test_eyes_stay_with_the_run() -> void:
	var store := SaveStore.new(temp_dir())
	for i in 3:
		_finish(store, i, TEAM, true)
	var c := RunController.new(store)
	c.start(50)
	eq(c.state.sea.seen, 0)
	c.choose_order(TEAM)
	eq(c.state.sea.seen, 2)
	c.choose_card(c.state.offered[0])
	c.ignite()
	for i in 300:
		c.combat.step()
	c.save_fight()
	var profile := store.profile()
	profile.mare.wins = []
	store.save_profile(profile)
	var again := RunController.new(SaveStore.new(temp_dir()))
	ok(again.resume())
	eq([again.state.sea.seen, again.combat.tick, again.state.hp], [2, c.combat.tick, c.state.hp])
	eq(again.combat.enemies.map(func(e: Enemy) -> float: return e.hp), c.combat.enemies.map(func(e: Enemy) -> float: return e.hp))
	again.start(51)
	again.choose_order(TEAM)
	eq(again.state.sea.seen, 0)


## Lasciare, ricominciare e uscire non toccano niente, in nessuna fase.
func test_leaving_is_not_losing() -> void:
	var store := SaveStore.new(temp_dir())
	_finish(store, 1, TEAM, true)
	for steps in 4:
		var c := RunController.new(store)
		c.start(60 + steps)
		if steps > 0:
			c.choose_order(OTHER)
		if steps > 1:
			c.choose_card(c.state.offered[0])
		if steps > 2:
			c.ignite()
			c.combat.step()
			c.save_fight()
		RunController.new(SaveStore.new(temp_dir())).start(70 + steps)
		c.start(80 + steps)
		eq(_wins(store), [TEAM], "lasciata dopo %d passi" % steps)


## Notti, mappe e partite di prova con il boss scelto non si ricordano e non si riconoscono.
func test_only_real_free_runs_count() -> void:
	var store := SaveStore.new(temp_dir())
	for i in 3:
		_finish(store, i, TEAM, true)
	for won: bool in [true, false]:
		var c := RunController.new(store)
		c.start(90)
		c.choose_order(TEAM)
		eq(c.state.sea.seen, 2)
		c.choose_card(c.state.offered[0])
		ok(c.skip_to_boss(&"banco"))
		eq(c.state.sea, {seen = 0, counts = false})
		c = RunController.new(store)
		ok(c.resume())
		c.state.round = 15
		_end(c, won)
		eq(_wins(store), [TEAM, TEAM, TEAM])
		for night: int in [1, 101]:
			var other := RunController.new(store)
			other.start(91, night)
			if other.state.phase == &"order":
				other.choose_order(Nights.teams(night)[0])
			eq(other.state.sea.seen, 0)
			other.choose_card(other.state.offered[0])
			other.state.round = other.state.total_rounds()
			_end(other, won)
			eq(_wins(store), [TEAM, TEAM, TEAM], "notte %d" % night)


## Chiusa l'app dopo aver scritto il profilo e prima di cancellare la partita, l'ultimo round si rifà: conta una volta.
func test_counted_once() -> void:
	for won: bool in [true, false]:
		var store := SaveStore.new(temp_dir().path_join(str(won)))
		DirAccess.make_dir_recursive_absolute(temp_dir().path_join(str(won)))
		for i in 3:
			_finish(store, i, OTHER, true)
		var c := RunController.new(store)
		c.start(5)
		c.choose_order(TEAM)
		c.choose_card(c.state.offered[0])
		c.state.round = 15
		c.ignite()
		var path := temp_dir().path_join(str(won)).path_join(SaveStore.RUN_FILE)
		var fighting := FileAccess.get_file_as_bytes(path)
		c.combat.finished = true
		c.combat.won = won
		c.finish_combat()
		var after := _wins(store)
		eq(after, [OTHER, OTHER, OTHER, TEAM] if won else [OTHER, OTHER])
		FileAccess.open(path, FileAccess.WRITE).store_buffer(fighting)
		c = RunController.new(store)
		ok(c.resume(), store.last_error)
		c.combat.finished = true
		c.combat.won = won
		c.finish_combat()
		eq(_wins(store), after)
		# Lo stesso seme in una partita nuova conta di nuovo.
		_finish(store, 5, TEAM, true)
		eq(_wins(store), after + [TEAM])


## Un profilo di prima, o rovinato, comincia senza ricordi. Una partita di prima va avanti senza occhi.
func test_old_files() -> void:
	var store := SaveStore.new(temp_dir())
	var profile := store.profile()
	profile.erase("mare")
	store.save_profile(profile)
	eq(store.profile().mare, {wins = [], last = SeaMood.NO_SEED})
	for saved: Variant in [3, {}, {wins = 4, last = "a"}, {wins = [3, [], [&"becchino"], ["becchino", "veggente", "guardiano"],
			[&"becchino", &"becchino", &"veggente"], [&"becchino", &"veggente", &"nessuno"]]}]:
		profile["mare"] = saved
		store.save_profile(profile)
		eq(store.profile().mare, {wins = [], last = SeaMood.NO_SEED}, str(saved))
	profile["mare"] = {wins = [TEAM, TEAM, SWAPPED, TEAM, OTHER, TEAM, [&"becchino"]], last = 8}
	store.save_profile(profile)
	eq(store.profile().mare, {wins = [TEAM, SWAPPED, TEAM, OTHER, TEAM], last = 8})
	_finish(store, 9, OTHER, true)
	eq(_wins(store), [SWAPPED, TEAM, OTHER, TEAM, OTHER], "e si continua a scrivere")
	var c := RunController.new(store)
	c.start(7)
	c.choose_order(TEAM)
	var old := c.state.to_dict()
	old.erase(&"sea")
	store.save_run(old)
	eq(store.load_run().get(&"sea"), {seen = 0, counts = true}, store.last_error)
	for wrong: Dictionary in [{seen = 3, counts = true}, {seen = -1, counts = true}, {seen = 1, counts = false}, {seen = 1}, {seen = 1.0, counts = true}]:
		old[&"sea"] = wrong
		store.save_run(old)
		eq(store.load_run(), {}, str(wrong))


# --- Ciò che si legge ---

func test_lines() -> void:
	for case: Array in [[TEAM, 0, "Il mare ha pesato la squadra: manda i più fragili."], [TEAM, 1, "Il mare vi ha già visti: manda i più fragili."],
			[TEAM, 2, "Il mare vi conosce: manda i più duri."], [SWAPPED, 0, "Il mare ha pesato la squadra: manda i più fragili."],
			[OTHER, 0, "Il mare ha pesato la squadra: manda i più duri."], [[&"cieco", &"pescatore", &"cerusico"], 0, "Il mare ha pesato la squadra: manda i più fragili."],
			[[&"cerusico", &"cieco", &"veggente"], 0, ""], [[&"cerusico", &"cieco", &"veggente"], 1, "Il mare vi ha già visti: manda i più duri."],
			[[&"cerusico", &"becchino", &"cerusico"], 0, ""], [[&"becchino", &"veggente"], 0, ""], [[&"becchino", &"", &"cieco"], 0, ""]]:
		if case[0].count(&"cerusico") < 2:
			eq(SeaMood.line(_typed(case[0]), case[1]), case[2], str(case))
	# Quando occhi e peso si annullano resta solo ciò che il mare ricorda.
	var even := Nights.teams(0).filter(func(team: Array) -> bool: return SeaMood.points(team) == -2)[0] as Array[StringName]
	eq(SeaMood.line(even, 1), "Il mare vi ha già visti.")


## Cambia mentre si cambiano eroi e ordine, in una riga sola anche con sei eroi e la scritta più lunga. Finché manca qualcuno
## resta la guida, e in una notte non c'è.
func test_team_screen() -> void:
	for canvas: Vector2i in [Vector2i(360, 808), Vector2i(360, 640)]:
		_open_viewport(canvas)
		var screen: OrderScreen = load("res://ui/order.tscn").instantiate()
		screen.state = RunState.new_run(4)
		screen.late.assign(Db.ids(&"personaggi").filter(Db.is_late))
		screen.sea_wins = [TEAM, TEAM, TEAM, TEAM]
		_viewport.add_child(screen)
		await _settle()
		var guide: Label = screen.get_node("%Guide")
		var usual := guide.text
		var height := (screen.get_node("%Heroes") as Control).get_global_rect().position.y
		_pick(screen, [&"becchino", &"veggente"])
		eq([guide.text, screen.sea_eyes()], [usual, 0])
		_pick(screen, [&"guardiano"])
		eq([guide.text, screen.sea_eyes()], ["Il mare vi conosce: manda i più duri.", 2])
		_pick(screen, [&"becchino", &"veggente", &"veggente", &"becchino"])
		eq([guide.text, screen.sea_eyes()], ["Il mare vi ha già visti.", 1], "gli stessi in un altro ordine")
		_pick(screen, [&"guardiano"])
		eq([guide.text, screen.sea_eyes()], [usual, 0])
		_pick(screen, [&"cerusico"])
		eq(screen.sea_eyes(), 0)
		for team: Array in Nights.teams(0):
			screen.places.assign(team)
			for wins: Array in [[], [team], [team, team]]:
				screen.sea_wins = wins
				screen._refresh()
				ok(screen.sea_eyes() == wins.size())
				if guide.text != usual:
					ok(guide.get_line_count() == 1, "%s: %s" % [canvas, guide.text])
		await _settle()
		near((screen.get_node("%Heroes") as Control).get_global_rect().position.y, height, 0.1)
		_check_controls(screen, Rect2(Vector2.ZERO, canvas), str(canvas))
		await _free()
	_open_viewport(Vector2i(360, 808))
	var night: OrderScreen = load("res://ui/order.tscn").instantiate()
	night.state = RunState.new_run(4, 101)
	night.sea_wins = [TEAM, TEAM]
	_viewport.add_child(night)
	_pick(night, [&"becchino", &"veggente"])
	ok("mare" not in night.get_node("%Guide").text)
	await _free()


## In ogni preparazione della partita libera, con gli occhi contati all'inizio. Combattendo non c'è.
func test_preparation() -> void:
	for canvas: Vector2i in [Vector2i(360, 808), Vector2i(360, 640)]:
		for case: Array in [[TEAM, 0], [TEAM, 1], [TEAM, 2], [OTHER, 0], [OTHER, 2]]:
			var c := Play.debug_controller(7, _typed(case[0]))
			c.state.sea.seen = case[1]
			var play := await _play_with(c, canvas)
			var label: Label = play.get_node("%Sea")
			eq([label.visible, label.text, label.get_line_count()], [true, SeaMood.line(c.state.char_order, case[1]), 1])
			_check_controls(play, Rect2(Vector2.ZERO, canvas), str([canvas, case]))
			# Con un artefatto: la sua descrizione prende il posto della riga.
			play.controller.state.artifact = &"campana"
			play.show_phase()
			await _settle()
			ok(label.visible)
			var button: Button = play.get_node("%Panel").get_node("%Artifact")
			ok(button.is_visible_in_tree())
			ok(not button.get_global_rect().intersects(label.get_global_rect()))
			button.pressed.emit()
			ok(not label.visible)
			button.pressed.emit()
			ok(label.visible)
			_ignite(play)
			_run(play, 0.5)
			ok(not label.is_visible_in_tree())
			await _free()
	var still := await _play_with(Play.debug_controller(7, _typed([&"cerusico", &"cieco", &"veggente"])))
	ok(not still.get_node("%Sea").visible, "niente da dire")
	await _free()
	var night := await _play_with(Play.debug_controller(3, _typed([&"becchino", &"veggente"]), 101))
	ok(not night.get_node("%Sea").visible)
	await _free()


func _pick(screen: OrderScreen, ids: Array) -> void:
	for id: StringName in ids:
		screen.tiles[id].pressed.emit()


func _typed(ids: Array) -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(ids)
	return result


func _run_state(team: Array[StringName], number: int) -> RunState:
	var s := RunState.new_run(4)
	s.char_order = team.duplicate()
	s.round = number
	return s


func _health(s: RunState) -> float:
	return Combat.new(s, RoundGen.generate(s)).spawn(&"naufrago", 0.0, 9.0).max_hp


func _wins(store: SaveStore) -> Array:
	return store.profile().mare.wins


## Una partita libera intera, chiusa d'ufficio all'ultimo round.
@warning_ignore("shadowed_global_identifier")
func _finish(store: SaveStore, seed: int, team: Array[StringName], won: bool) -> void:
	var c := RunController.new(store)
	c.start(seed)
	ok(c.choose_order(team), str(team))
	c.choose_card(c.state.offered[0])
	c.state.round = 15
	_end(c, won)


func _end(c: RunController, won: bool) -> void:
	c.state.offered_artifacts.clear()
	ok(c.ignite())
	c.combat.finished = true
	c.combat.won = won
	ok(c.finish_combat())
	eq(c.state.phase, &"won" if won else &"lost")
