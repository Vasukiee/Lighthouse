extends FlowCase
## Una partita lasciata a metà si riprende da dov'era.


## Una nuova app, sugli stessi salvataggi, riprende da ogni fase.
func test_continue_from_every_phase() -> void:
	await _open()
	eq(_main.screen.get_node("%Continue").visible, false, "nessuna partita")
	await _tap_on(_main.screen.get_node("%New"))
	await _reopen_and_continue()
	ok(_main.screen is OrderScreen)
	var bosses := _main.controller.state.boss_order.duplicate()
	await _choose_order()
	await _reopen_and_continue()
	ok(_main.screen is CardsScreen)
	eq(_main.controller.state.boss_order, bosses)
	eq(_main.screen.entries.keys(), _main.controller.state.offered)
	await _choose_card()
	await _reopen_and_continue()
	ok(_main.screen is Play)
	eq(_main.controller.state.phase, &"prep")
	_ignite()
	await _reopen_and_continue()
	eq(_main.controller.state.phase, &"combat")
	eq(_main.screen.get_node("%Panel").get_node("%Ignite").visible, false)
	await _close()


## Uscire mentre si sceglie un artefatto, con il gesto "indietro" o chiudendo l'app, la fa ritrovare identica.
func test_leaving_on_the_artifacts_keeps_them() -> void:
	_set_enemy_health(1)
	await _open()
	await _to_first_preparation()
	for i in 1000:
		if not _main.screen.get_node("%Offer").visible:
			_ignite()
			_run_play(0.25)
	await _ready_to_tap()
	eq(_main.controller.state.round, 3)
	var offered := _main.controller.state.offered_artifacts.duplicate()
	eq(offered.size(), 2)
	await _back()
	ok(_main.screen is MenuScreen)
	await _tap_on(_main.screen.get_node("%Continue"))
	eq(_main.screen.get_node("%Offer").entries.keys(), offered + [&""])
	await _reopen_and_continue()
	eq(_main.screen.get_node("%Offer").entries.keys(), offered + [&""])
	await _choose_artifact()
	eq(_main.controller.state.artifact, offered[0])
	await _reopen_and_continue()
	eq(_main.screen.get_node("%Offer").visible, false)
	eq(_main.controller.state.artifact, offered[0])
	await _close()


## Tornare al menu a metà combattimento non serve a riprovare: si riprende dallo stesso passo.
func test_menu_during_combat_keeps_it() -> void:
	_set_enemy_health(999)
	await _open()
	await _to_first_preparation()
	_ignite()
	for i in 200:
		if _main.controller.state.hp == 70.0:
			_run_play(Ticker.MAX_DELTA_S)
	ok(_main.controller.state.hp < 70.0, "il faro è stato colpito")
	var left := [_main.controller.state.hp, _main.controller.combat.tick]
	await _tap_on(_main.screen.get_node("%PauseButton"))
	await _tap_on(_main.screen.get_node("%Menu"))
	ok(_main.screen is MenuScreen)
	await _tap_on(_main.screen.get_node("%Continue"))
	eq(_main.controller.state.phase, &"combat")
	eq([_main.controller.state.hp, _main.controller.combat.tick], left)
	await _close()


## Chi esce mentre si legge l'esito dell'ultimo round vede comunque com'è andata.
func test_leaving_after_the_last_round_shows_the_result() -> void:
	_set_enemy_health(999)
	await _open()
	await _to_first_preparation()
	_ignite()
	for i in 1000:
		if _main.controller.state.phase == &"combat":
			_run_play(Ticker.MAX_DELTA_S)
	ok(_main.screen is Play, "si legge l'esito")
	await _tap_on(_main.screen.get_node("%PauseButton"))
	await _tap_on(_main.screen.get_node("%Menu"))
	ok(_main.screen is ResultScreen)
	await _close()


## Un acquisto che adesso non si potrebbe pagare: "Continua" c'è e il round riparte da "Accendi".
func test_purchase_too_dear_restarts_the_round() -> void:
	await _open()
	await _to_first_preparation()
	_main.controller.ignite()
	var saved := _main.store.load_run()
	saved.fight = {tick = 9, purchases = [{tick = 2, id = &"mura"}, {tick = 5, id = &"sale"}]}
	_main.store.save_run(saved)
	await _reopen()
	eq(_main.screen.get_node("%Notice").visible, false)
	await _tap_on(_main.screen.get_node("%Continue"))
	eq([_main.controller.state.phase, _main.controller.combat.tick], [&"combat", 0])
	eq(_main.controller.state.upgrades[&"mura"], 0)
	await _close()


## Un acquisto che nessuno può aver fatto: il menu avvisa e non propone "Continua".
func test_impossible_purchase_is_reported_in_the_menu() -> void:
	await _open()
	await _to_first_preparation()
	_main.controller.ignite()
	var saved := _main.store.load_run()
	saved.fight = {tick = 9, purchases = [{tick = 2, id = &"torre"}]}
	_main.store.save_run(saved)
	await _reopen()
	eq(_main.screen.get_node("%Continue").visible, false)
	eq(_main.screen.get_node("%Notice").visible, true)
	await _close()
