extends PlayCase
## Gli ordini dallo schermo: tocchi veri sul campo e sulla riga dei comandi, e ciò che si vede.

## Il round in cui combatte ciascuno, con l'ordine di Play.debug_controller().
const ROUNDS := {&"becchino": 2, &"veggente": 7, &"guardiano": 12}


func test_field_tap_opens_the_fossa_there() -> void:
	var play := await _fighting(&"becchino")
	var close := _dummy(play, 2.0)
	var far := _dummy(play, 4.5, PI)
	Db.override("personaggi.becchino.abilita.nemici", 1)
	play.controller.combat.attacks._fossa_t = 1.0
	_run(play, 0.1)
	_make_ready(play)
	play.arena.effects.clear()
	_tap(_on_field(play, Vector2(-4.0, 0.5)))
	eq(play.arena.effects.kinds(), [&"order"], "si vede prima ancora del passo dopo")
	eq(play.arena.effects._marks[0].at, Vector2(-48.0, 6.0))
	_run(play, 0.1)
	eq([close.stun_t > 0.0, far.stun_t > 0.0], [false, true])
	eq(play.arena.effects.pits.size(), 1)
	Db.reset()
	_free()


## Il mouse da solo, senza dito, e il dito con il mouse che Android simula: sempre un ordine solo.
func test_mouse_and_finger_give_one_order() -> void:
	for with_finger: bool in [true, false]:
		var play := await _fighting(&"becchino")
		_dummy(play, 3.0)
		_run(play, 0.1)
		for at: Vector2 in [_on_field(play, Vector2(3.0, 0.0)), _center(_row(play).get_node("%Fossa"))]:
			var before: int = play.controller._actions.size()
			if with_finger:
				_tap(at)
			else:
				_click(at, MOUSE_BUTTON_LEFT)
			eq(play.controller._actions.size(), before + 1, "%s, dito %s" % [at, with_finger])
			_click(at, MOUSE_BUTTON_RIGHT)
			_click(at, MOUSE_BUTTON_WHEEL_UP)
			eq(play.controller._actions.size(), before + 1, "gli altri tasti no")
		_free()


## Presa in mano, la Fossa pronta aspetta e lo si legge; il pulsante apre vicino al faro, e poi torna automatica.
func test_fossa_button() -> void:
	var play := await _fighting(&"becchino")
	var row := _row(play)
	var button: Button = row.get_node("%Fossa")
	_dummy(play, 3.0)
	eq(_texts(button), ["Fossa automatica", "Un tocco, e la prossima la apri tu"])
	eq(_auto(play).is_visible_in_tree(), false)
	_run(play, 0.1)
	near(row.get_node("%Charge").value, 0.0, 0.02)
	_tap(_center(button))
	eq(_texts(button), ["La Fossa si ricarica", "Non è ancora pronta"], "il tocco è arrivato, ma è presto")
	eq(play.arena.effects.kinds().count(&"refused"), 1)
	eq(_auto(play).is_visible_in_tree(), true)
	eq(button.theme_type_variation, &"")
	_run(play, CommandRow.REFUSAL_S + 0.1)
	eq(_texts(button), ["La Fossa si ricarica", "Quando è pronta aspetta te"])
	_run(play, 5.0)
	var charge: float = row.get_node("%Charge").value
	ok(charge > 0.4 and charge < 0.9, "si riempie: %.2f" % charge)
	_make_ready(play)
	_run(play, 1.0)
	eq(_texts(button), ["Fossa pronta", "Tocca qui o dove vuoi aprirla"])
	near(row.get_node("%Charge").value, 1.0)
	eq(button.theme_type_variation, &"ActiveCell", "si nota")
	var looks := {}
	for i in 60:
		_run(play, FRAME_S)
		looks[[row.modulate, button.modulate, button.theme_type_variation, _texts(button)]] = true
	eq(looks.size(), 1, "ma non lampeggia")
	_tap(_center(button))
	_run(play, 0.1)
	eq(play.arena.effects.pits.size(), 1)
	eq(_texts(button), ["Fossa automatica", "Un tocco, e la prossima la apri tu"])
	eq([button.theme_type_variation, _auto(play).is_visible_in_tree()], [&"", false])
	_free()


## Un doppio tocco apre una Fossa sola e non prende in mano la prossima, a ogni velocità. Più tardi, il tocco vale.
func test_double_tap_opens_one_fossa() -> void:
	for speed: int in [1, 4]:
		for by_button: bool in [false, true]:
			# Quanto dopo il primo arriva il secondo, in secondi veri: 0 è prima ancora che la Fossa si apra.
			for wait: float in [0.0, 0.1, 0.4, 0.8]:
				var label := "×%d, pulsante %s, dopo %.1f s" % [speed, by_button, wait]
				var play := await _fighting(&"becchino")
				play.ticker.speed = speed
				_dummy(play, 3.0)
				_run(play, 0.1)
				var at := _center(_row(play).get_node("%Fossa")) if by_button else _on_field(play, Vector2(3.0, 0.0))
				_tap(at)
				eq(play.controller.has_order(), true, "%s: si è aperta da sola, il tocco vale subito" % label)
				_run(play, 0.1)
				_make_ready(play)
				_run(play, 0.1)
				eq(play.controller.combat.attacks.fossa_ready(), true, "%s: aspetta" % label)
				play.arena.effects.clear()
				_tap(at)
				eq(play.arena.effects.kinds(), [&"order"], label)
				var count: int = play.controller._actions.size()
				_run(play, wait)
				_tap(at)
				if wait > 0.0:
					eq(play.controller._actions.size(), count + int(wait > Play.DOUBLE_TAP_S), label)
				_run(play, 0.1)
				eq(play.arena.effects.kinds().has(&"refused"), wait > Play.DOUBLE_TAP_S, label)
				eq(_texts(_row(play).get_node("%Fossa")), ["La Fossa si ricarica", "Non è ancora pronta"] \
						if wait > Play.DOUBLE_TAP_S else ["Fossa automatica", "Un tocco, e la prossima la apri tu"], label)
				_make_ready(play)
				_run(play, 0.1)
				eq(play.controller.combat.attacks.fossa_ready(), wait > Play.DOUBLE_TAP_S, "%s: la prossima" % label)
				_free()


## In pausa il mezzo secondo passa lo stesso: sono secondi veri.
func test_double_tap_and_pause() -> void:
	var play := await _fighting(&"becchino")
	_dummy(play, 3.0)
	_run(play, 0.1)
	var at := _on_field(play, Vector2(3.0, 0.0))
	_tap(at)
	_run(play, 0.1)
	_make_ready(play)
	_run(play, 0.1)
	_tap(at)
	_run(play, 0.1)
	eq([play.controller.has_order(), play.controller.combat.attacks.fossa_ready()], [false, false])
	play.pause()
	_run(play, 1.0)
	play.get_node("%Resume").pressed.emit()
	await _settle()
	_tap(at)
	eq(play.controller.has_order(), true)
	_free()


## Il motivo del rifiuto sparisce appena la Fossa è pronta.
func test_refusal_leaves_when_the_fossa_is_ready() -> void:
	var play := await _fighting(&"becchino")
	var button: Button = _row(play).get_node("%Fossa")
	_dummy(play, 3.0)
	_run(play, 0.1)
	_tap(_center(button))
	eq(_texts(button), ["La Fossa si ricarica", "Non è ancora pronta"])
	_make_ready(play)
	_run(play, FRAME_S)
	eq(_texts(button), ["Fossa pronta", "Tocca qui o dove vuoi aprirla"])
	play.controller.combat.attacks._fossa_t = 5.0
	_run(play, FRAME_S)
	eq(_texts(button), ["La Fossa si ricarica", "Quando è pronta aspetta te"], "sparito, non nascosto")
	_free()


## E appena si torna in Auto, qualunque fosse.
func test_refusal_leaves_with_auto() -> void:
	for refusal: String in ["Non è ancora pronta", "Non c'è nessuno alla luce"]:
		var play := await _fighting(&"becchino")
		var button: Button = _row(play).get_node("%Fossa")
		_dummy(play, 3.0 if refusal == "Non è ancora pronta" else 9.0)
		_run(play, 0.1)
		_tap(_center(button))
		eq(_texts(button)[1], refusal)
		_tap(_center(_auto(play)))
		eq(_texts(button), ["Fossa automatica", "Un tocco, e la prossima la apri tu"], refusal)
		_free()


func test_fossa_with_nobody_in_the_light() -> void:
	for dark: bool in [false, true]:
		var play := await _fighting(&"becchino")
		_dummy(play, 9.0)
		if dark:
			_dummy(play, 8.0, PI)
		for at: Vector2 in [_on_field(play, Vector2(-8.0, 0.0)), _center(_row(play).get_node("%Fossa"))]:
			play.arena.effects.clear()
			_tap(at)
			eq(play.arena.effects.kinds(), [&"refused"])
			_run(play, 0.1)
			eq(_texts(_row(play).get_node("%Fossa")), ["Fossa pronta", "Non c'è nessuno alla luce"], "al buio %s" % dark)
			eq(play.controller.combat.attacks.fossa_ready(), true)
		_free()


func test_auto() -> void:
	for hero: StringName in ROUNDS:
		var play := await _fighting(hero)
		_dummy(play, 4.0)
		_run(play, 0.1)
		var auto := _auto(play)
		eq(auto.is_visible_in_tree(), false, hero)
		var places := _places(play)
		_tap(_on_field(play, Vector2(4.0, 0.0)))
		eq(auto.is_visible_in_tree(), true, hero)
		eq(play.controller.has_order(), true)
		eq(_places(play), places, "comparendo non sposta nulla")
		_tap(_center(auto))
		eq([auto.is_visible_in_tree(), play.controller.has_order()], [false, false], hero)
		var count: int = play.controller._actions.size()
		_tap(_center(auto))
		eq(play.controller._actions.size(), count, "dov'era, ora non c'è nulla")
		_free()


## Il più vicino al dito tra chi è alla luce, entro 32 unità.
func test_target_tap_is_tolerant() -> void:
	var play := await _fighting(&"veggente")
	var first := _dummy(play, 4.0)
	var second := _dummy(play, 4.0, 0.8)
	_run(play, 0.1)
	var place := func(e: Enemy) -> Vector2: return play.arena.global_position + play.arena.views[e.uid].position
	var attacks := play.controller.combat.attacks
	# [dove, chi]
	for case: Array in [
		[place.call(first), first], [place.call(second), second], [place.call(first) + Vector2(31.0, 0.0), first],
		[place.call(second) + Vector2(2.0, 31.0), second],
	]:
		_tap(case[0])
		eq(attacks.ordered_target(), case[1], str(case[0]))
		eq(play.arena.effects.target_at, play.arena.views[case[1].uid].position, "il segno c'è subito")
	play.arena.effects.clear()
	_tap(place.call(first) + Vector2(33.0, -4.0))
	eq(attacks.ordered_target(), second, "lontano da tutti l'ordine di prima resta")
	eq(play.arena.effects.kinds(), [&"refused"])
	second.r = 3.0
	_run(play, 0.2)
	eq(play.arena.effects.target_at, play.arena.views[second.uid].position, "il segno lo segue")
	second.r = 10.0
	second.prev_r = 10.0
	_run(play, 0.1)
	eq(play.arena.effects.target_at, null, "uscito dalla luce")
	eq(_auto(play).is_visible_in_tree(), false)
	_free()


## Toccare il buio dà sempre la stessa risposta, che ci sia qualcuno o no.
func test_the_dark_reveals_nothing() -> void:
	for hero: StringName in ROUNDS:
		var answers := []
		for someone: bool in [false, true]:
			var play := await _fighting(hero)
			_dummy(play, 9.0)
			if someone:
				_dummy(play, 8.0, PI)
			_run(play, 0.1)
			_tap(_on_field(play, Vector2(-8.0, 0.0)))
			answers.append([play.arena.effects._marks.duplicate(true), play.arena.effects.target_at,
					play.arena.effects.direction, _texts(_row(play)), play.controller._actions.duplicate(true)])
			_free()
		eq(answers[0], answers[1], hero)


func test_occhio_nel_buio_reaches_beyond_the_light() -> void:
	var play := await _fighting(&"veggente")
	play.controller.state.cards.append(&"occhio_nel_buio")
	_dummy(play, 3.0)
	var light := play.controller.combat.light
	var beyond := _dummy(play, light + 1.0, PI)
	var too_far := _dummy(play, light + 2.5, PI / 2.0)
	_run(play, 0.1)
	_tap(_on_field(play, Vector2(0.0, light + 2.5)))
	eq(play.controller.has_order(), false, "oltre 1,5 m dalla luce")
	_tap(_on_field(play, Vector2(-light - 1.0, 0.0)))
	eq(play.controller.combat.attacks.ordered_target(), beyond)
	eq(too_far.hits_in_row, 0)
	_free()


## Una direzione esatta, o quella di chi è alla luce vicino al dito: il raggio è più stretto di un dito.
func test_direction_tap() -> void:
	var play := await _fighting(&"guardiano")
	var e := _dummy(play, 4.0, 1.0)
	_run(play, 0.1)
	_tap(_on_field(play, Vector2(-3.0, 3.0)))
	near(play.controller.state.standing_order.angle, 0.75 * PI, 0.02)
	near(play.arena.effects.direction, 0.75 * PI, 0.02, "la linea c'è subito")
	_tap(_on_field(play, Vector2.from_angle(1.3) * 4.0))
	near(play.controller.state.standing_order.angle, 1.0, 0.0001, "punta il nemico vicino al dito")
	e.r = 10.0
	e.prev_r = 10.0
	_run(play, 0.1)
	_tap(_on_field(play, Vector2.ZERO))
	near(play.controller.state.standing_order.angle, 1.0, 0.0001, "sul faro non c'è una direzione")
	ok(&"refused" in play.arena.effects.kinds())
	_tap(_on_field(play, Vector2.from_angle(1.3) * 9.0))
	near(play.controller.state.standing_order.angle, 1.3, 0.02, "chi è al buio non la attira")
	_free()


## In preparazione, in pausa, con una scheda o una carta aperta, a fine round e a partita persa non si comanda.
func test_only_while_fighting() -> void:
	for hero: StringName in ROUNDS:
		for when: String in ["preparazione", "inizio", "pausa", "scheda", "carta", "vinto", "perso"]:
			var play := await _play(ROUNDS[hero])
			_run(play, 1.0)
			if when not in ["preparazione"]:
				_ignite(play)
				_run(play, Play.GUARD_S + 0.1)
			if when not in ["preparazione", "inizio"]:
				_run(play, Play.START_S)
				_dummy(play, 4.0)
				_run(play, 0.1)
			await _settle()
			var at := _on_field(play, Vector2(4.0, 0.0))
			var fossa := _center(_row(play).get_node("%Fossa"))
			match when:
				"pausa":
					play.pause()
				"scheda":
					play.get_node("%Crew").opened.emit(hero)
				"carta":
					_tap(_center(play.get_node("%Panel").get_node("%Cards").shown_buttons()[0]))
					await _settle()
					at = _center(play.get_node("%CardInfo"))
					fossa = at
				"vinto":
					_win(play)
				"perso":
					play.controller.state.hp = 0.0
					_run(play, 0.1)
			for spot: Vector2 in [at, fossa]:
				_tap(spot)
			if when in ["vinto", "perso"]:
				_row(play).fossa_requested.emit()
			eq(play.controller._actions, [], "%s %s" % [hero, when])
			eq(play.arena.effects.kinds().filter(func(k: StringName) -> bool: return k in [&"order", &"refused"]), [],
					"%s %s" % [hero, when])
			_free()


## A fine round i segni degli ordini spariscono, e il round dopo comincia in automatico.
func test_marks_leave_with_the_round() -> void:
	var play := await _fighting(&"guardiano")
	_dummy(play, 4.0)
	_run(play, 0.1)
	_tap(_on_field(play, Vector2(0.0, -4.0)))
	_win(play)
	eq([play.arena.effects.direction, play.arena.effects.target_at], [null, null])
	eq(_row(play).get_node("%Auto").disabled, true)
	_run(play, Play.END_S + 0.1)
	eq(play.arena.effects.direction, null, "in preparazione non c'è")
	_decline_artifacts(play)
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	eq(play.arena.effects.direction, null, "e nemmeno nel round dopo")
	eq(_auto(play).is_visible_in_tree(), false)
	_free()


## La riga dice cosa fa il tocco con questo eroe, nelle due pagine, senza guide sopra il campo.
func test_row_tells_what_a_tap_does() -> void:
	var hints := {
		&"becchino": ["Fossa automatica", "Un tocco, e la prossima la apri tu"],
		&"veggente": ["Tocca un nemico alla luce: fisserà lui."],
		&"guardiano": ["Tocca il campo: il raggio punterà lì fino a fine round."],
	}
	var active := {
		&"veggente": ["Fissa chi hai scelto, finché muore o esce dalla luce.", "Auto"],
		&"guardiano": ["Il raggio resta puntato lì fino a fine round.", "Auto"],
	}
	for hero: StringName in ROUNDS:
		var play := await _play(ROUNDS[hero])
		eq(_row(play).is_visible_in_tree(), false, "in preparazione c'è la luce")
		_ignite(play)
		_run(play, Play.START_S + 0.1)
		_dummy(play, 4.0)
		_run(play, 0.1)
		await _settle()
		for page: String in ["%HeroTab", "%TowerTab"]:
			_tap(_center(play.get_node("%Panel").get_node(page)))
			eq(_texts(_row(play)), hints[hero], page)
		eq(_texts(play.get_node("%Space")), ["", ""], "sul campo nessuna scritta")
		if hero in active:
			_tap(_on_field(play, Vector2(4.0, 0.0)))
			eq(_texts(_row(play)) + [_auto(play).text], active[hero])
		_free()


## Con ogni eroe e in ogni stato niente è tagliato, e tra preparazione e combattimento non si sposta nulla.
func test_layout() -> void:
	for canvas in CANVASES:
		for hero: StringName in ROUNDS:
			var play := await _play(ROUNDS[hero], canvas)
			play.apply_safe_margins(PHONE_MARGINS)
			var safe := Rect2(Vector2.ZERO, canvas).grow_individual(0, -PHONE_MARGINS.y, 0, -PHONE_MARGINS.w)
			await _settle()
			var center := play.arena.position
			_ignite(play)
			_run(play, Play.START_S + 0.1)
			_dummy(play, 4.0)
			_run(play, 0.1)
			for state: String in ["automatico", "ordine", "rifiuto", "pronta", "nessuno"]:
				match state:
					"ordine", "rifiuto":
						_tap(_on_field(play, Vector2(4.0, 0.0)))
					"pronta":
						_make_ready(play)
						_run(play, CommandRow.REFUSAL_S + 0.1)
					"nessuno":
						play.controller.combat.enemies[0].r = 10.0
						_run(play, 0.1)
						_tap(_on_field(play, Vector2(4.0, 0.0)))
				await _settle()
				_check_controls(play.get_node("%Safe"), safe, "%s %s %s" % [canvas, hero, state])
			eq(play.arena.position, center, "il faro resta fermo")
			_free()


## Con il computer si chiude la finestra: gli ordini non ancora scritti si salvano lo stesso.
func test_closing_the_window_saves() -> void:
	var store := SaveStore.new(temp_dir())
	var controller := RunController.new(store)
	controller.start(4)
	controller.choose_order([&"becchino", &"veggente", &"guardiano"] as Array[StringName])
	controller.choose_card(controller.state.offered[0])
	var play := await _play_with(controller)
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	await _settle()
	_tap(_center(_row(play).get_node("%Fossa")))
	_run(play, 0.5)
	var tick := controller.combat.tick
	eq(store.load_run().fight.purchases, [])
	play.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	eq([store.load_run().fight.tick, store.load_run().fight.purchases.size()], [tick, 1])
	_free()


## Un combattimento ripreso mostra subito gli ordini che aveva.
func test_resumed_orders_are_shown() -> void:
	var controller := Play.debug_controller(12)
	controller.ignite()
	for i in 100:
		controller.combat.step()
	eq(controller.give_order({kind = &"direction", angle = 1.0}), true)
	var play := await _play_with(controller)
	near(play.arena.effects.direction, 1.0)
	eq(_auto(play).is_visible_in_tree(), true)
	_free()


func _fighting(hero: StringName) -> Play:
	var play := await _play(ROUNDS[hero])
	eq(play.controller.state.active(), hero)
	play.controller.state.cards.clear()
	play.controller.state.char_card = &""
	_ignite(play)
	_run(play, Play.START_S + 0.05)
	play.controller.combat.enemies.clear()
	await _settle()
	return play


## Fermo e quasi immortale. Le creature del round non arrivano più.
func _dummy(play: Play, r: float, angle := 0.0) -> Enemy:
	var c := play.controller.combat
	c._queue.clear()
	var e := c.spawn(&"naufrago", angle, r)
	e.data = e.data.merged({velocita = 0.0, danno = 0}, true)
	e.hp = 1e6
	e.max_hp = 1e6
	return e


func _make_ready(play: Play) -> void:
	play.controller.combat.attacks._fossa_t = 0.0


func _row(play: Play) -> CommandRow:
	return play.get_node("%Panel").get_node("%Commands")


func _auto(play: Play) -> Button:
	return _row(play).get_node("%Auto")


## Un punto del campo, in metri dal faro, sullo schermo.
func _on_field(play: Play, at: Vector2) -> Vector2:
	return play.arena.global_position + at * Arena.PX_PER_M


func _center(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func _places(play: Play) -> Array:
	return play.get_node("%Safe").find_children("*", "Button", true, false) \
			.filter(func(b: Button) -> bool: return b.name != "Auto") \
			.map(func(b: Button) -> Rect2: return b.get_global_rect())


## Solo il mouse, come sul computer.
func _click(at: Vector2, button: MouseButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = at
		event.global_position = at
		_viewport.push_input(event)
