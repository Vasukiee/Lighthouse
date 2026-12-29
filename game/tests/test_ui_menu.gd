extends FlowCase
## Il menu e i passaggi da una schermata all'altra.


func test_new_run_asks_before_deleting() -> void:
	await _open()
	await _to_first_preparation()
	await _reopen()
	var menu := _main.screen
	await _tap_on(menu.get_node("%New"))
	ok(_main.screen == menu, "prima chiede")
	ok("La partita in corso, arrivata al round 1, andrà persa." in _texts(menu), str(_texts(menu)))
	await _tap_on(menu.get_node("%No"))
	eq(_main.store.load_run().phase, &"prep", "resta quella di prima")
	await _tap_on(menu.get_node("%New"))
	await _tap_on(menu.get_node("%Yes"))
	ok(_main.screen is OrderScreen)
	eq(_main.store.load_run().phase, &"order")
	await _close()


func test_unreadable_save_is_announced() -> void:
	var file := FileAccess.open(temp_dir().path_join(SaveStore.RUN_FILE), FileAccess.WRITE)
	file.store_string("non è una partita")
	file.close()
	await _open()
	ok("La partita salvata non era leggibile. Puoi iniziarne una nuova." in _texts(_main))
	eq(_main.screen.get_node("%Continue").visible, false)
	await _tap_on(_main.screen.get_node("%New"))
	ok(_main.screen is OrderScreen, "senza chiedere conferma")
	await _back()
	ok(not "La partita salvata non era leggibile. Puoi iniziarne una nuova." in _texts(_main))
	await _close()


## Una partita della 0.2: il menu lo dice, non propone "Continua" e tutto il resto funziona.
func test_run_of_the_previous_version_is_announced() -> void:
	const NOTICE := "La partita iniziata con la versione precedente non può continuare: le regole sono cambiate."
	var bytes := FileAccess.get_file_as_bytes("res://tests/salvataggi/versione_1_combattimento.dat")
	FileAccess.open(temp_dir().path_join(SaveStore.RUN_FILE), FileAccess.WRITE).store_buffer(bytes)
	SaveStore.new(temp_dir()).save_profile({bestiary = {&"naufrago": {seen = 4, kills = 2, read = 1}}, settings = {}})
	await _open()
	ok(NOTICE in _texts(_main), str(_texts(_main)))
	eq(_main.screen.get_node("%Continue").visible, false)
	eq(_main.screen.get_node("%Bestiary").text, "Bestiario · 1 di 10", "il bestiario resta")
	await _to_first_preparation()
	await _reopen()
	ok(NOTICE not in _texts(_main), "la partita nuova si continua")
	eq(_main.screen.get_node("%Continue").visible, true)
	await _close()


## Lo stesso dito, un attimo dopo, trova un'altra schermata.
func test_second_tap_does_not_reach_the_next_screen() -> void:
	await _open()
	var spot: Vector2 = _main.screen.get_node("%Bestiary").get_global_rect().get_center()
	_tap(spot)
	ok(_main.screen is BestiaryScreen)
	await _settle()
	var close: Vector2 = _main.screen.get_node("%Close").get_global_rect().get_center()
	_tap(close)
	ok(_main.screen is BestiaryScreen, "troppo presto")
	_main._process(Main.GUARD_S)
	_tap(close)
	ok(_main.screen is MenuScreen)
	await _close()


func test_speed_survives_the_card_screen() -> void:
	for speed: int in [2, 4]:
		await _speed_survives(speed)


func _speed_survives(speed: int) -> void:
	_set_enemy_health(1)
	await _open()
	await _to_first_preparation()
	await _tap_on(_main.screen.get_node("%%Speed%d" % speed))
	var first := _main.screen
	while _main.screen is Play:
		if _main.screen.get_node("%Offer").visible:
			await _ready_to_tap()
			await _choose_artifact()
		_ignite()
		_run_play(0.25)
	ok(_main.screen is CardsScreen)
	await _ready_to_tap()
	await _choose_card()
	ok(_main.screen != first)
	eq(_main.screen.ticker.speed, speed)
	eq(_main.screen.get_node("%%Speed%d" % speed).button_pressed, true)
	_main.controller.abandon()
	await _close()
