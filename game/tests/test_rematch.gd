extends RematchCase
## La rivincita con una Nemesi già battuta: cosa si affronta, cosa si salva, cosa non tocca, e come ci si arriva.


## Il suo eroe da solo, con il faro intero e niente da spendere.
func test_hero_alone() -> void:
	for id in ALL:
		var c := RunController.new(_store())
		eq(c.start_rematch(5, id), true, id)
		var s := c.state
		eq([s.kind(), s.phase, s.duel, s.char_order], [RunState.Kind.VIGIL, &"combat", id, [Db.nemesis(id).eroe] as Array[StringName]])
		eq([s.hp, s.max_hp(), s.oil, s.eyes, s.artifact, s.cards.size(), s.char_card], [70.0, 70.0, 0, 0, &"", 0, &""])
		eq([s.upgrades.values().max(), s.hero_upgrades.values().max(), s.growth.values().max()], [0, 0, 0.0])
		ok(c.combat is Duel and not (c.combat as Duel).is_open(), "comincia dal silenzio")
		eq([c.buy(&"mura", 0), c.use_artifact()], [false, false])
		_open_eyes(c)
		for i in 2000:
			ok((c.combat as Duel).hint() != &"chiaro", "l'ha già battuta")
			c.combat.step()
			if c.combat.finished:
				break


## Chi non è mai stato battuto si incontra solo nella partita libera.
func test_only_the_beaten() -> void:
	var c := RunController.new(_store([&"lungo"] as Array[StringName]))
	eq([c.start_rematch(5, &"scucito"), c.state], [false, null])
	eq(c.start_rematch(5, &"lungo"), true)
	eq(RunController.new().start_rematch(5, &"lungo"), false, "senza salvataggi")


## Semi diversi, duelli diversi: a memoria non si impara.
func test_every_try_is_different() -> void:
	var places := {}
	for number in 8:
		var c := RunController.new(_store())
		c.start_rematch(number, &"risepolto")
		_open_eyes(c)
		places[c.combat.main.angle] = true
	eq(places.size(), 8)


## I colpi tolgono una parte della salute massima, anche dopo una riparazione.
func test_hits_on_full_health() -> void:
	var c := RunController.new(_store())
	c.start_rematch(5, &"scucito")
	_open_eyes(c)
	var duel: Duel = c.combat
	duel.hit_tower(duel.main, 0.5)
	near(c.state.hp, 35.0)
	c.state.hp = 65.0
	duel.hit_tower(duel.main, 0.5)
	near(c.state.hp, 30.0)


## Tranne il tema del duello, nel profilo non cambia niente: né durante, né alla fine, né lasciandola a metà.
func test_the_profile_stays() -> void:
	for ending: String in ["vinta", "persa", "lasciata"]:
		var store := _store()
		var before := store.profile()
		var c := RunController.new(store)
		c.start_rematch(5, &"risepolto")
		_open_eyes(c)
		for i in 100:
			c.combat.step()
			c.check_achievements()
		if ending == "lasciata":
			c.save_fight()
			c = RunController.new(store)
			c.start_rematch(6, &"lungo")
		else:
			_finish(c, ending == "vinta")
			eq(c.finish_combat(), true)
			eq([c.state.phase, c.combat], [&"won" if ending == "vinta" else &"lost", null])
			eq(store.load_run(RunState.Kind.VIGIL), {}, "finita, non si riprende")
		var after := store.profile()
		ok(after.veglia.theme > 0)
		after.veglia = before.veglia
		eq(after, before, ending)
		eq(store.history(), [], ending)


## Mai lo stesso tema due volte di fila, contando anche l'ultimo della partita libera.
func test_themes() -> void:
	var c := RunController.new(_store())
	var last := 2
	for number in 30:
		c.start_rematch(number, &"lungo")
		ok(c.duel_theme() != last and c.duel_theme() in [1, 2, 3], str(number))
		last = c.duel_theme()


## Libera, notte e rivincita a metà insieme: ognuna ha il suo file, e chi comincia o finisce non tocca le altre.
func test_three_runs_together() -> void:
	var store := _store()
	var c := RunController.new(store)
	c.start(11)
	c.choose_order(ORDER)
	c.start(12, 1)
	var free := _bytes(SaveStore.RUN_FILE)
	var night := _bytes(SaveStore.NIGHT_FILE)
	c.start_rematch(13, &"riflessa")
	_open_eyes(c)
	for i in 50:
		c.combat.step()
	c.save_fight()
	eq([_bytes(SaveStore.RUN_FILE), _bytes(SaveStore.NIGHT_FILE)], [free, night])
	var again := RunController.new(store)
	eq(again.resume(RunState.Kind.VIGIL), true, store.last_error)
	eq([again.combat.tick, again.state.hp, again.combat.main.angle, again.duel_theme()],
			[c.combat.tick, c.state.hp, c.combat.main.angle, c.duel_theme()])
	eq([again.resume(), again.state.seed], [true, 11])
	eq([again.resume(RunState.Kind.NIGHT), again.state.seed], [true, 12])
	var vigil := _bytes(SaveStore.VIGIL_FILE)
	# Con la rivincita in memoria se ne comincia una libera.
	c.start(14)
	eq([_bytes(SaveStore.VIGIL_FILE), _bytes(SaveStore.NIGHT_FILE)], [vigil, night])
	again.resume(RunState.Kind.VIGIL)
	free = _bytes(SaveStore.RUN_FILE)
	_finish(again, true)
	again.finish_combat()
	eq([_bytes(SaveStore.RUN_FILE), _bytes(SaveStore.NIGHT_FILE)], [free, night])
	eq(store.load_run(RunState.Kind.VIGIL), {})


func test_damaged_saves() -> void:
	var store := _store()
	var c := RunController.new(store)
	c.start_rematch(13, &"riflessa")
	var good := store.load_run(RunState.Kind.VIGIL)
	ok(not good.is_empty(), store.last_error)
	for change: Dictionary in [{oil = 5}, {eyes = 5}, {round = 2}, {duel = &"lungo"}, {char_order = ORDER}, {phase = &"prep"},
			{vigil = {nemesis = &"nessuno", theme = 1}}, {vigil = {nemesis = &"riflessa", theme = 9}},
			{vigil = {nemesis = &"riflessa", theme = 1, order = ALL, place = 0}}, {vigil = {nemesis = &"riflessa", theme = 1, place = 1}}, {artifact = &"razzo"},
			{vigil = Vigil.empty_run()}]:
		var bad := good.duplicate(true)
		for field: String in change:
			bad[StringName(field)] = change[field]
		store._write(SaveStore.VIGIL_FILE, bad)
		eq(store.load_run(RunState.Kind.VIGIL), {}, str(change))
		eq(RunController.new(store).resume(RunState.Kind.VIGIL), false, str(change))


# --- Le schermate ---


## Prima della vittoria niente dice che c'è.
func test_hidden_until_beaten() -> void:
	var screen := await _open_bestiary([] as Array[StringName], [&"lungo"] as Array[StringName])
	await _open_nemesis(&"lungo")
	ok(not screen.get_node("%Rematch").is_visible_in_tree())
	ok(not "\n".join(_texts(_main)).contains("ivincita"), "nessun testo")
	await _close()


## Dal bestiario al duello, alla fine, ancora, e ritorno.
func test_the_whole_way() -> void:
	for victory: bool in [true, false]:
		await _open_bestiary()
		await _open_nemesis(&"lungo")
		await _tap_on(_main.screen.get_node("%Rematch"))
		ok(_main.screen is Play)
		var play: Play = _main.screen
		play.set_process(false)
		var words := "\n".join(_texts(play))
		ok("Rivincita" in words and "Veglia" not in words and "Round" not in words, words)
		for hidden: String in ["%Oil", "%Eyes"]:
			ok(not play.get_node("%Hud").get_node(hidden).is_visible_in_tree(), hidden)
		for hidden: String in ["%Pages", "%TowerTab", "%HeroTab", "%Artifact", "%Ignite"]:
			ok(not play.get_node("%Panel").get_node(hidden).is_visible_in_tree(), hidden)
		var first := _main.controller.state.seed
		await _end(play, victory)
		words = "\n".join(_texts(play))
		ok(("Torna il silenzio" if victory else "Torna in mare") in words, words)
		ok("Round" not in words and "olio" not in words and "Occhi" not in words, words)
		await _tap_on(play.get_node("%Again"))
		play = _main.screen
		play.set_process(false)
		eq([_main.controller.state.vigil.nemesis, _main.controller.state.seed == first], [&"lungo", false])
		await _end(play, victory)
		await _tap_on(play.get_node("%ToBestiary"))
		ok(_main.screen is BestiaryScreen)
		await _close()


## Lasciata a metà si riprende dalla sua scheda. Per cominciarne un'altra si chiede.
func test_resume_and_replace() -> void:
	await _open_bestiary()
	await _open_nemesis(&"lungo")
	await _tap_on(_main.screen.get_node("%Rematch"))
	var play: Play = _main.screen
	play.set_process(false)
	for i in 200:
		play.advance(1.0 / 30.0)
	play.pause()
	var tick := play.controller.combat.tick
	ok(tick > 0)
	play.get_node("%Menu").pressed.emit()
	await _settle()
	ok(_main.screen is MenuScreen)
	_main._show_bestiary()
	await _open_nemesis(&"lungo")
	eq(_main.screen.get_node("%Rematch").text, "Riprendi la rivincita")
	await _tap_on(_main.screen.get_node("%Rematch"))
	_main.screen.set_process(false)
	eq(_main.controller.combat.tick, tick)
	_main._leave_play()
	_main._show_bestiary()
	await _open_nemesis(&"scucito")
	var screen: BestiaryScreen = _main.screen
	eq(screen.get_node("%Rematch").text, "Rivincita")
	await _tap_on(screen.get_node("%Rematch"))
	ok(_main.screen == screen and "Il Lungo" in screen.get_node("%RematchNote").text)
	await _tap_on(screen.get_node("%RematchCancel"))
	ok(screen.get_node("%Rematch").is_visible_in_tree())
	await _tap_on(screen.get_node("%Rematch"))
	await _back()
	ok(_main.screen == screen and screen.get_node("%Rematch").is_visible_in_tree(), "indietro toglie solo la domanda")
	await _tap_on(screen.get_node("%Rematch"))
	await _tap_on(screen.get_node("%RematchNew"))
	eq(_main.controller.state.vigil.nemesis, &"scucito")
	await _close()


## La prima volta che se ne batte una si dice dov'è la rivincita, poi non più.
func test_announced_once() -> void:
	# A chi manca solo quella che ha davanti si annuncia invece la Veglia.
	for count: int in [0, 1, 3]:
		var others := ALL.filter(func(id: StringName) -> bool: return id != Db.nemesis_of(Play.debug_controller(5).state.active()))
		var beaten: Array[StringName] = []
		beaten.assign(others.slice(0, count))
		var c := Play.debug_controller(5)
		c.state.nemeses.beaten.assign(beaten)
		c.skip_to_duel()
		_open_viewport(PHONE)
		var play: Play = load("res://ui/play.tscn").instantiate()
		play.controller = c
		_viewport.add_child(play)
		await _settle()
		play.set_process(false)
		for i in 200:
			play.advance(1.0 / 30.0)
		c.combat.main.hp = 0.0
		# Un fotogramma può non contenere nemmeno un passo.
		for i in 3:
			play.advance(1.0 / 30.0)
		var said := "\n".join(play._verdict)
		eq(["rivincita" in said, "Veglia" in said], [count == 0, count == 3])
		_viewport.free()


## Con ogni testo e su ogni schermo, tutto ci sta: anche la storia intera con la domanda sopra i pulsanti.
func test_layout() -> void:
	for canvas in CANVASES:
		for id in ALL:
			var screen: BestiaryScreen = load("res://ui/bestiary.tscn").instantiate()
			for other in ALL:
				screen.nemeses[other] = {level = Nemeses.WHOLE, is_new = false}
			screen.current.nemesis = &"risepolto" if id != &"risepolto" else &"riflessa"
			await _open_alone(screen, canvas)
			screen.tiles[id].tapped.emit()
			await _settle()
			_check_controls(screen, Rect2(Vector2.ZERO, canvas), "%s %s" % [canvas, id])
			screen._ask_rematch()
			await _settle()
			_check_controls(screen, Rect2(Vector2.ZERO, canvas), "%s %s domanda" % [canvas, id])
			_viewport.free()
			var c := RunController.new(_store())
			c.start_rematch(4, id)
			_open_viewport(canvas)
			var play: Play = load("res://ui/play.tscn").instantiate()
			play.controller = c
			_viewport.add_child(play)
			await _settle()
			play.set_process(false)
			_check_controls(play, Rect2(Vector2.ZERO, canvas), "%s %s duello" % [canvas, id])
			play.get_node("%AfterTitle").text = Db.text("nemesi.vinto")
			play.get_node("%After").visible = true
			await _settle()
			_check_controls(play.get_node("%After"), Rect2(Vector2.ZERO, canvas), "%s %s fine" % [canvas, id])
			_viewport.free()
