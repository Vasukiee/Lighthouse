extends FlowCase
## Partite intere, una schermata dopo l'altra.


func test_from_menu_to_a_lost_run() -> void:
	_set_enemy_health(999)
	await _open()
	await _to_first_preparation()
	await _play_until_end()
	eq(_main.controller.state.phase, &"lost")
	ok(_main.screen is ResultScreen)
	ok("Il faro si è spento" in _texts(_main))
	ok("Sei arrivato al round 1 di 15." in _texts(_main), str(_texts(_main)))
	ok("Naufrago" in _texts(_main), "chi ha colpito il faro")
	eq(_main.store.load_run(), {}, "la partita persa non si riprende")
	await _tap_on(_main.screen.get_node("%Menu"))
	ok(_main.screen is MenuScreen)
	eq(_has_free_run(), false)
	await _close()


func test_from_menu_to_a_won_run() -> void:
	_set_enemy_health(1)
	# Qui contano le schermate: la vittoria non deve dipendere dal bilanciamento.
	Db.override("regole.faro.salute", 300)
	await _open()
	await _to_first_preparation()
	await _play_until_end(true)
	eq(_main.controller.state.phase, &"won", "round %d" % _main.controller.state.round)
	ok("È l'alba" in _texts(_main))
	for id: StringName in _main.controller.state.stats.cards_taken:
		ok(Db.text("carte.%s.nome" % id) in _texts(_main), id)
	eq(_main.controller.state.stats.cards_taken.size(), 3)
	ok(&"pala_affilata" in _main.controller.state.stats.upgrades_bought, "anche l'eroe si potenzia")
	eq(_seen_screens.keys(), ["Menu", "Order", "Cards", "Play", "Result"])
	await _tap_on(_main.screen.get_node("%Retry"))
	ok(_main.screen is OrderScreen, "Riprova")
	eq(_main.controller.state.round, 1)
	await _close()


## Dalla pausa si ricomincia senza passare dal menu: un'altra partita uguale, con altre ondate. Prima si conferma.
func test_restart_from_the_pause() -> void:
	await _open()
	await _to_first_preparation()
	var old: int = _main.controller.state.seed
	var play: Play = _main.screen
	play.pause()
	await _settle()
	await _tap_on(play.get_node("%Restart"))
	eq([_main.screen == play, play.get_node("%RestartYes").is_visible_in_tree(), play.get_node("%Resume").is_visible_in_tree()],
			[true, true, false], "chiede")
	eq([play.get_node("%PauseTitle").text, play.get_node("%PauseNote").text], ["Ricominciare?", "Questa partita va persa."])
	_tap(play.get_node("%RestartYes").get_global_rect().get_center())
	ok(_main.screen == play, "un tocco dato due volte non basta")
	play.advance(Play.GUARD_S)
	await _tap_on(play.get_node("%RestartNo"))
	eq([play.get_node("%Resume").is_visible_in_tree(), play.get_node("%RestartYes").is_visible_in_tree(),
			play.get_node("%PauseTitle").text, _main.controller.state.seed], [true, false, "In pausa", old], "ci si può ripensare")
	await _tap_on(play.get_node("%Restart"))
	await _back()
	eq([_main.screen == play, play.get_node("%Resume").is_visible_in_tree()], [true, true], "anche con il gesto indietro")
	await _tap_on(play.get_node("%Restart"))
	play.advance(Play.GUARD_S)
	await _tap_on(play.get_node("%RestartYes"))
	ok(_main.screen is OrderScreen, "si sceglie di nuovo la squadra")
	ok(_main.controller.state.seed != old, "con altre ondate")
	eq([_main.controller.state.round, _main.controller.state.night, _main.sfx.paused], [1, 0, false])
	eq(_main.store.load_run().get("seed"), _main.controller.state.seed, "quella di prima non c'è più")
	await _close()


## Anche a combattimento cominciato. Finita la partita no: prima si legge com'è andata.
func test_restart_only_while_it_lasts() -> void:
	await _open()
	await _to_first_preparation()
	var play: Play = _main.screen
	await _tap_on(play.get_node("%Panel").get_node("%Ignite"))
	play.advance(1.0)
	play.pause()
	eq(play.get_node("%Restart").visible, true)
	play._resume()
	_main.controller.state.phase = &"lost"
	play.pause()
	eq(play.get_node("%Restart").visible, false)
	_main.controller.state.phase = &"combat"
	await _close()


## Una notte ricomincia la stessa notte, anche in Esperto e con la scorta; una mappa la stessa mappa; una rivincita la stessa.
func test_restart_keeps_the_kind() -> void:
	for case: Array in [[3, true], [Expert.number(4), false], [Maps.number(Maps.ids()[0]), false]]:
		await _open()
		_main.controller.start(1, case[0], case[1])
		_main.controller.state.char_order.assign(Nights.teams(case[0])[0])
		_main.controller.state.phase = &"prep"
		_main.show_phase()
		await _restart()
		var s := _main.controller.state
		eq([s.night, s.aid, s.round, s.seed != 1], [case[0], case[1], 1, true], str(case))
		ok(not _main.screen is Play, "riparte dall'inizio")
		await _close()
	_start_clean()
	var store := SaveStore.new(temp_dir())
	var profile := store.profile()
	profile.nemesi.beaten.append(&"lungo")
	store.save_profile(profile)
	await _open()
	_main._start_rematch(&"lungo")
	await _ready_to_tap()
	var old := _main.controller.state.seed
	await _restart()
	eq([_main.screen is Play, _main.controller.state.vigil.nemesis, _main.controller.state.seed != old], [true, &"lungo", true])
	eq([_main.screen.ticker.paused, _main.sfx.paused], [false, false])
	await _close()


func _start_clean() -> void:
	for file in DirAccess.get_files_at(temp_dir()):
		DirAccess.remove_absolute(temp_dir().path_join(file))


func _restart() -> void:
	await _ready_to_tap()
	var play: Play = _main.screen
	play.pause()
	await _settle()
	await _tap_on(play.get_node("%Restart"))
	play.advance(Play.GUARD_S)
	await _tap_on(play.get_node("%RestartYes"))
