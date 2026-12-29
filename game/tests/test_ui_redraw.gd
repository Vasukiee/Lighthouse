extends CampaignCase
## Il pulsante che cambia le carte, con tocchi veri.


## Una carta già scelta non resta scelta, la lista torna in cima, e il pulsante non c'è più.
func test_redraw() -> void:
	await _open()
	await _tap_on(_main.screen.get_node("%Free"))
	await _choose_order()
	var before := _offered()
	eq(_button().text, "Cambia le carte (una volta per notte)")
	eq(_button().theme_type_variation == _confirm().theme_type_variation, false, "si distingue da quello che conferma")
	await _tap_on(_main.screen.entries[before[1]].get_node("%Tap"))
	eq(_confirm().disabled, false)
	await _tap_on(_button())
	ok(_main.screen is CardsScreen)
	var after := _offered()
	eq(after.any(func(id: StringName) -> bool: return id in before), false, str([before, after]))
	eq(_main.screen.entries.keys(), after)
	eq([_main.screen.selected, _confirm().disabled], [&"", true])
	eq(_main.screen.entries.values().map(func(e: Entry) -> StringName: return e.theme_type_variation), [&"Cell", &"Cell", &"Cell"])
	eq(_scroll_of(_main.screen.get_node("%List")).scroll_vertical, 0)
	eq(_button().visible, false)
	await _choose_card()
	eq(_main.controller.state.stats.cards_taken, [after[0]])
	await _close()


## Finché dura il riparo un altro tocco non fa nulla: né nello stesso punto, né su una carta nuova.
func test_double_tap() -> void:
	await _open()
	await _tap_on(_main.screen.get_node("%Free"))
	await _choose_order()
	var at := _button().get_global_rect().get_center()
	_tap(at)
	var after := _offered()
	_tap(at)
	await _settle()
	var card: Vector2 = _main.screen.entries[after[0]].get_global_rect().get_center()
	_tap(at)
	_tap(card)
	eq([_offered(), _main.screen.selected, _main.controller.state.redrawn], [after, &"", true])
	await _ready_to_tap()
	_tap(card)
	eq([_offered(), _main.screen.selected], [after, after[0]], "passato il riparo si sceglie")
	await _close()


## Sta sotto le carte e sopra la conferma, largo uguale, con un po' di spazio in mezzo per chi sbaglia mira.
func test_above_the_confirm() -> void:
	for canvas in CANVASES:
		await _open_alone(_cards_screen([&"presagio", &"epitaffio", &"debito"]), canvas)
		var screen: CardsScreen = _viewport.get_child(0)
		var button: Rect2 = screen.get_node("%Redraw").get_global_rect()
		var confirm: Rect2 = screen.get_node("%Confirm").get_global_rect()
		ok(_scroll_of(screen.get_node("%List")).get_global_rect().end.y <= button.position.y, "%s: sotto le carte" % canvas)
		eq([button.position.x, button.size.x], [confirm.position.x, confirm.size.x], str(canvas))
		ok(confirm.position.y - button.end.y >= 12.0, "%s: %.0f" % [canvas, confirm.position.y - button.end.y])
		_viewport.free()


## Chiusa l'app subito dopo il cambio, le carte sono quelle e il pulsante non torna. "Riprova" lo ridà.
func test_closing_and_retrying() -> void:
	_set_enemy_health(999)
	Db.override("regole.faro.salute", 1)
	await _open()
	await _tap_on(_main.screen.get_node("%Free"))
	await _choose_order()
	await _tap_on(_button())
	var after := _offered()
	await _reopen_and_continue()
	eq([_main.screen.entries.keys(), _button().visible], [after, false])
	await _back()
	await _continue_free()
	eq([_main.screen.entries.keys(), _button().visible], [after, false], "né uscendo dal menu")
	await _choose_card()
	await _play_until_end()
	eq(_main.controller.state.phase, &"lost")
	await _tap_on(_main.screen.get_node("%Retry"))
	await _choose_order()
	eq(_button().visible, true)
	await _tap_on(_button())
	eq(_button().visible, false)
	await _close()


## In una notte con un eroe solo si torna alla scala e si riprende: vale lo stesso.
func test_in_a_night() -> void:
	await _open()
	await _tap_on(_main.screen.get_node("%Campaign"))
	await _tap_on(_main.screen.get_node("%Start"))
	while _main.screen is StoryScreen:
		await _tap_on(_main.screen.get_node("%Tap"))
	var before := _offered()
	await _tap_on(_button())
	var after := _offered()
	eq([after[0] in before, after[1] == before[1], after[2] in before], [false, true, false])
	await _back()
	ok(_main.screen is CampaignScreen)
	await _tap_on(_main.screen.get_node("%Continue"))
	eq([_main.screen.entries.keys(), _button().visible], [after, false])
	await _close()


## Senza altre carte il pulsante non si offre.
func test_nothing_to_offer() -> void:
	for possible: bool in [true, false]:
		var screen := _cards_screen([&"presagio", &"epitaffio", &"debito"])
		if not possible:
			screen.state.seen_cards = Db.ids(&"carte").duplicate()
		await _open_alone(screen)
		eq(screen.get_node("%Redraw").visible, possible)
		_viewport.free()


func _button() -> Button:
	return _main.screen.get_node("%Redraw")


func _confirm() -> Button:
	return _main.screen.get_node("%Confirm")


func _offered() -> Array[StringName]:
	return _main.controller.state.offered.duplicate()
