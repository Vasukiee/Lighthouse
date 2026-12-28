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
	eq(_main.screen.get_node("%Continue").visible, false)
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
