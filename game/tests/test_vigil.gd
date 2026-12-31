extends RematchCase
## La Veglia: le quattro Nemesi di fila con una sola barra della salute.

const OTHER: Array[StringName] = [&"scucito", &"lungo", &"riflessa", &"risepolto"]


func _vigil(seed_number := 5, order := OTHER) -> RunController:
	var c := RunController.new(_store())
	eq(c.start_vigil(seed_number, order), true)
	return c


func test_opens_with_all_four() -> void:
	var three: Array[StringName] = [&"risepolto", &"riflessa", &"lungo"]
	var c := RunController.new(_store(three))
	eq([c.start_vigil(5, OTHER), c.start_vigil(5, three)], [false, false])
	c = RunController.new(_store())
	eq([c.start_vigil(5, three), c.start_vigil(5, [&"lungo", &"lungo", &"riflessa", &"scucito"] as Array[StringName])], [false, false])
	eq(c.start_vigil(5, OTHER), true)


## Ognuna con il suo eroe, nell'ordine scelto. La salute passa al duello dopo con un quarto in più, mai oltre il massimo.
func test_one_bar_for_all() -> void:
	var c := _vigil()
	var seeds := {}
	var last_theme := 0
	for case: Array in [[20.0, 37.5], [60.0, 70.0], [1.0, 18.5]]:
		var s := c.state
		eq([s.vigil.nemesis, s.duel, s.char_order], [OTHER[s.vigil.place], OTHER[s.vigil.place], [Db.nemesis(s.duel).eroe] as Array[StringName]])
		seeds[s.seed] = true
		ok(c.duel_theme() != last_theme)
		last_theme = c.duel_theme()
		_open_eyes(c)
		s.hp = case[0]
		_finish(c, true)
		eq(c.finish_combat(), true)
		near(c.state.hp, case[1])
		ok(c.combat is Duel and not (c.combat as Duel).is_open())
	seeds[c.state.seed] = true
	eq([seeds.size(), c.state.vigil.place], [4, 3])
	# Arrivare feriti costa: il colpo si conta sulla salute massima.
	_open_eyes(c)
	(c.combat as Duel).hit_tower(c.combat.main, 0.2)
	near(c.state.hp, 4.5)
	_finish(c, true)
	c.finish_combat()
	eq([c.state.phase, c.combat], [&"won", null])
	var store := SaveStore.new(temp_dir())
	eq([store.profile().veglia.done, store.profile().veglia.best], [1, 5], "senza recupero")
	eq(store.load_run(RunState.Kind.VIGIL), {})


func test_losing_ends_it() -> void:
	var c := _vigil()
	_finish(c, true)
	c.finish_combat()
	_finish(c, false)
	c.finish_combat()
	eq([c.state.phase, c.state.vigil.place], [&"lost", 1])
	var store := SaveStore.new(temp_dir())
	eq([store.profile().veglia.done, store.load_run(RunState.Kind.VIGIL)], [0, {}])


## Chiusa a metà del secondo duello, si riprende da lì. Il resto del profilo non cambia.
func test_resumes_where_it_was() -> void:
	var before := _store().profile()
	var c := _vigil()
	_open_eyes(c)
	c.state.hp = 20.0
	_finish(c, true)
	c.finish_combat()
	_open_eyes(c)
	for i in 60:
		c.combat.step()
	c.save_fight()
	var store := SaveStore.new(temp_dir())
	var again := RunController.new(store)
	eq(again.resume(RunState.Kind.VIGIL), true, store.last_error)
	eq([again.state.vigil, again.combat.tick, again.state.hp], [c.state.vigil, c.combat.tick, c.state.hp])
	var after := store.profile()
	after.veglia = before.veglia
	eq(after, before)
	eq(store.history(), [])


## Se l'app si chiude tra il profilo e la partita, rifare la fine non la conta due volte.
func test_counted_once() -> void:
	var profile := _store().profile()
	var s := RunState.new_run(3)
	s.hp = 40.2
	Vigil.record_done(profile, s)
	Vigil.record_done(profile, s)
	eq([profile.veglia.done, profile.veglia.best], [1, 41])
	s = RunState.new_run(4)
	s.hp = 10.0
	Vigil.record_done(profile, s)
	eq([profile.veglia.done, profile.veglia.best], [2, 41])


## Le rivincite lasciate a metà prima che ci fosse la Veglia si riprendono.
func test_old_rematch() -> void:
	var store := _store()
	var c := RunController.new(store)
	c.start_rematch(13, &"riflessa")
	var old := c._saved()
	old.vigil.erase("order")
	old.vigil.erase("place")
	store._write(SaveStore.VIGIL_FILE, old)
	eq(RunController.new(store).resume(RunState.Kind.VIGIL), true, store.last_error)


func test_hidden_until_all_four() -> void:
	var three: Array[StringName] = [&"risepolto", &"riflessa", &"lungo"]
	var screen := await _open_bestiary(three)
	ok(not screen.get_node("%Vigil").is_visible_in_tree())
	ok("Veglia" not in "\n".join(_texts(_main)))
	await _close()


func _start_from_the_bestiary() -> Play:
	var screen := await _open_bestiary()
	await _tap_on(screen.get_node("%Vigil"))
	for id in OTHER.slice(0, 3):
		ok(screen.get_node("%VigilStart").disabled)
		await _tap_on(screen._picks[id])
	eq(screen._order, OTHER, "l'ultima viene da sé")
	await _tap_on(screen.get_node("%VigilStart"))
	var play: Play = _main.screen
	play.set_process(false)
	return play


func _step(play: Play, seconds: float) -> void:
	for i in ceili(seconds * 30.0):
		play.advance(1.0 / 30.0)


func _beat(play: Play) -> void:
	for i in 600:
		if (play.controller.combat as Duel).is_open():
			break
		play.advance(1.0 / 30.0)
	play.controller.combat.main.hp = 0.0
	_step(play, 0.1)


## Dal bestiario all'alba, con la salute ridata detta tra un duello e l'altro.
func test_from_the_bestiary_to_dawn() -> void:
	var play := await _start_from_the_bestiary()
	for number in 4:
		ok("La Veglia · %d di 4" % (number + 1) in _texts(play), str(_texts(play)))
		play.controller.state.hp = 30.0
		_beat(play)
		if number == 3:
			break
		var said := false
		for i in 300:
			play.advance(1.0 / 30.0)
			said = said or "+18 salute" in play.get_node("%Detail").text or "+17 salute" in play.get_node("%Detail").text \
					or "18" in play.get_node("%Detail").text
			if play._moment == Play.Moment.FIGHT:
				break
		ok(said, "la salute ridata")
	_step(play, 20.0)
	ok(play.arena.ending != null and play.arena.ending.kind == Ending.Kind.DAWN)
	await _settle()
	ok("È arrivata l'alba" in _texts(play) and "Contro i boss la luce ora cambia colore" in _texts(play), str(_texts(play)))
	_main._process(Main.GUARD_S)
	play.advance(Play.GUARD_S)
	await _tap_on(play.get_node("%ToBestiary"))
	ok("Completate: 1 · salute migliore: 30 su 70" in _texts(_main.screen), str(_texts(_main.screen)))
	await _close()


## Un tocco salta l'alba e porta al riquadro, non via.
func test_skipping_the_dawn() -> void:
	var play := await _start_from_the_bestiary()
	for number in 4:
		_beat(play)
		if number < 3:
			_step(play, 8.0)
	_step(play, 5.0)
	play.finish_ending()
	play._leave_round()
	await _settle()
	ok(_main.screen == play and play.get_node("%After").is_visible_in_tree())
	await _close()


func test_losing_on_screen_and_again() -> void:
	var play := await _start_from_the_bestiary()
	_beat(play)
	_step(play, 8.0)
	await _end(play, false)
	ok("Torna in mare" in _texts(play) and "Nemesi battute: 1 su 4" in _texts(play), str(_texts(play)))
	await _tap_on(play.get_node("%Again"))
	eq([_main.controller.state.vigil.order, _main.controller.state.vigil.place, _main.controller.state.hp], [OTHER, 0, 70.0])
	_main.screen.set_process(false)
	_main._leave_play()
	_main._show_bestiary()
	eq(_main.screen.get_node("%Vigil").text, "Riprendi la Veglia")
	# Una rivincita prenderebbe il suo posto: prima si chiede.
	await _open_nemesis(OTHER[0])
	eq(_main.screen.get_node("%Rematch").text, "Rivincita")
	await _tap_on(_main.screen.get_node("%Rematch"))
	ok("la Veglia" in _main.screen.get_node("%RematchNote").text)
	await _close()


func test_vigil_layout() -> void:
	for canvas in CANVASES:
		var screen: BestiaryScreen = load("res://ui/bestiary.tscn").instantiate()
		for id in Bestiary.ids():
			screen.bestiary[id] = {seen = 20, kills = 20, read = 3}
		for id in ALL:
			screen.nemeses[id] = {level = Nemeses.WHOLE, is_new = false}
		screen.vigil = {theme = 1, done = 12, best = 70, light = true, counted = 3}
		screen.current.nemesis = &"risepolto"
		await _open_alone(screen, canvas)
		_check_controls(screen, Rect2(Vector2.ZERO, canvas), "%s griglia" % canvas)
		screen._open_vigil()
		screen._pick(&"lungo")
		await _settle()
		_check_controls(screen, Rect2(Vector2.ZERO, canvas), "%s ordine" % canvas)
		_viewport.free()


## Il riquadro della fine non sposta il campo: l'isola resta dov'è, con ogni titolo.
func test_the_end_does_not_move_the_island() -> void:
	for canvas in CANVASES:
		for title: String in ["nemesi.vinto", "nemesi.perso", "veglia.finita", "veglia.luce.annuncio"]:
			var c := _vigil()
			_open_viewport(canvas)
			var play: Play = load("res://ui/play.tscn").instantiate()
			play.controller = c
			_viewport.add_child(play)
			await _settle()
			play.set_process(false)
			var before := [play.arena.global_position, play._bottom.size]
			var is_first := title == "veglia.luce.annuncio"
			play.get_node("%AfterTitle").text = Db.text("veglia.finita" if is_first else title)
			play.get_node("%AfterDetail").text = Db.text(title) if is_first else Db.text("veglia.salute") % [70, 70]
			play.get_node("%AfterDetail").visible = true
			play._show_after()
			await _settle()
			eq([play.arena.global_position, play._bottom.size], before, "%s %s" % [canvas, title])
			_viewport.free()


## Tra un duello e l'altro la partita è già quella dopo, ma sullo schermo c'è ancora la vittoria: i tocchi non contano,
## e chi esce ritrova il duello nuovo con la salute ridata.
func test_between_two_duels() -> void:
	var play := await _start_from_the_bestiary()
	play.controller.state.hp = 30.0
	_beat(play)
	_step(play, 4.0)
	eq([play._moment, play.controller.state.vigil.place], [Play.Moment.END, 1])
	for at: Vector2 in [Vector2(60, 0), Vector2(0, -90)]:
		play._tap_field(at)
		play._ask_fossa(at)
	eq([play.controller._actions, play.controller.combat.tick], [[] as Array[Dictionary], 0])
	var hp := play.controller.state.hp
	ok(hp > 47.0, str(hp))
	play.pause()
	play.get_node("%Menu").pressed.emit()
	await _settle()
	_main._show_bestiary()
	await _settle()
	_main._process(Main.GUARD_S)
	await _tap_on(_main.screen.get_node("%Vigil"))
	ok(_main.screen is Play)
	_main.screen.set_process(false)
	var s := _main.controller.state
	eq([s.vigil.place, s.vigil.nemesis, s.hp], [1, OTHER[1], hp])
	await _close()


## La luce si vince con la prima Veglia, si spegne e riaccende dal bestiario, e resta com'è stata lasciata.
func test_light_from_the_bestiary() -> void:
	var screen := await _open_bestiary()
	ok(not screen.get_node("%Light").is_visible_in_tree(), "prima non se ne parla")
	await _close()
	var store := _store()
	var profile := store.profile()
	eq(Vigil.has_light(profile), false)
	profile.veglia.done = 1
	store.save_profile(profile)
	eq(Vigil.has_light(store.profile()), true)
	await _open()
	for on: bool in [false, true]:
		_main._show_bestiary()
		await _settle()
		_main._process(Main.GUARD_S)
		await _tap_on(_main.screen.get_node("%Light"))
		eq(_main.screen.get_node("%Light").text, "Luce: accesa" if on else "Luce: spenta")
		eq(Vigil.has_light(store.profile()), on)
		_main._start_rematch(&"lungo")
		eq((_main.screen as Play).arena.follows_bosses, on)
		_main._leave_play()
	await _close()
