extends PlayCase
## La schermata durante il combattimento: si compra, si leggono le carte e si riprende da dov'era.


## Un tocco vero compra a metà combattimento, senza fermare il tempo.
func test_tap_buys_during_combat() -> void:
	var play := await _fighting(7)
	var s := play.controller.state
	s.oil = 34
	_run(play, FRAME_S)
	var button: UpgradeButton = play.get_node("%Panel").buttons[&"mura"]
	eq(button.disabled, true, "non basta")
	_tap_on(button)
	eq(s.upgrades[&"mura"], 1)
	s.oil = 35
	_run(play, FRAME_S)
	eq(button.disabled, false, "si accende appena basta")
	var before := play.controller.combat.tick
	_tap_on(button)
	_tap_on(button)
	eq([s.upgrades[&"mura"], s.oil], [2, 0])
	eq(button.disabled, true)
	eq(play.get_node("%Hud/%Oil").text, "0")
	eq(play.get_node("%Hud/%Health").text, "Salute 140/140")
	s.oil = 500
	_run(play, FRAME_S)
	_tap_on(button)
	eq(s.upgrades[&"mura"], 2, "è ancora il secondo tocco di un doppio tocco")
	_run(play, 0.5)
	ok(play.controller.combat.tick > before + 5, "il tempo non si ferma")
	_tap_on(button)
	eq(s.upgrades[&"mura"], 3)
	_free()


## Gli stessi pulsanti, negli stessi posti; al posto di "Accendi" ci sono velocità e pausa.
func test_same_places_as_in_preparation() -> void:
	for canvas in CANVASES:
		var play := await _play(7, canvas)
		await _open_tower(play)
		var panel: ControlPanel = play.get_node("%Panel")
		var ignite: Button = panel.get_node("%Ignite")
		var places := panel.buttons.values().map(func(b: Button) -> Rect2: return b.get_global_rect())
		var corner := ignite.get_global_rect()
		_ignite(play)
		await _settle()
		eq(panel.buttons.values().map(func(b: Button) -> Rect2: return b.get_global_rect()), places, str(canvas))
		eq(ignite.is_visible_in_tree(), false)
		eq(panel.light_buttons[&"media"].is_visible_in_tree(), false)
		for name: String in ["%Speed1", "%Speed2", "%Speed4", "%PauseButton"]:
			var rect: Rect2 = play.get_node(name).get_global_rect()
			ok(corner.grow(0.5).encloses(rect), "%s: %s al posto di Accendi" % [canvas, name])
			ok(rect.size.x >= MIN_TOUCH_PX and rect.size.y >= MIN_TOUCH_PX, "%s: %s %s" % [canvas, name, rect.size])
		_free()


func test_no_purchases_while_the_round_ends() -> void:
	var play := await _fighting(7)
	var s := play.controller.state
	s.oil = 500
	_run(play, FRAME_S)
	_win(play)
	eq(s.phase, &"prep", "il round è già chiuso")
	var levels := s.upgrades.duplicate()
	while not _is_preparing(play):
		for button: UpgradeButton in play.get_node("%Panel").buttons.values():
			eq(button.disabled, true)
			_tap_on(button)
			button.pressed.emit()
		_run(play, 0.3)
		_decline_artifacts(play)
	eq(s.upgrades, levels)
	_run(play, Play.GUARD_S + 0.1)
	_tap_on(play.get_node("%Panel").buttons[&"mura"])
	eq(s.upgrades[&"mura"], levels[&"mura"] + 1, "nel pannello dopo si compra")
	_free()


## La luce Larga cresce con la Lente: si vede subito, nel cerchio e sul suo pulsante.
func test_lente_widens_the_circle() -> void:
	for fighting: bool in [false, true]:
		var play := await _play(1)
		await _open_tower(play)
		play.controller.state.oil = 500
		play.controller.set_light(&"larga")
		if fighting:
			_ignite(play)
			_run(play, Play.START_S + 0.1)
		else:
			_run(play, Play.GUARD_S)
		_tap_on(play.get_node("%Panel").buttons[&"lente"])
		if fighting:
			_run(play, FRAME_S)
		var wide: float = Db.rules().luce.modi.larga.raggio_m + Db.upgrade(&"lente").raggio_m
		near(_circle(play), wide * Arena.PX_PER_M, 0.01, "in combattimento: %s" % fighting)
		var text: String = play.get_node("%Panel").light_buttons[&"larga"].text
		ok(Db.number(wide) + " m" in text, text)
		_free()


## La luce scelta resta, anche con un secondo dito ancora su un altro pulsante e la pausa durante la
## scritta di fine round.
func test_pause_at_the_end_keeps_the_light() -> void:
	var play := await _play(1)
	play.controller.state.oil = 500
	play.controller.set_light(&"larga")
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	_tap_on(play.get_node("%Panel").buttons[&"lente"])
	play.get_node("%Panel").light_buttons[&"stretta"].pressed.emit()
	_win(play)
	play.get_node("%Panel").light_buttons[&"media"].pressed.emit()
	play.pause()
	eq(play.controller.state.light_mode, &"larga")
	_free()


func test_card_icons() -> void:
	var play := await _play(11)
	var s := play.controller.state
	s.char_card = &"cristallo"
	s.cards = [&"epitaffio", &"debito"] as Array[StringName]
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	await _settle()
	var strip: CardStrip = play.get_node("%Panel").get_node("%Cards")
	var icons := strip.shown_buttons()
	eq(icons.size(), 3)
	var info: Control = play.get_node("%CardInfo")
	eq(info.visible, false)
	for i in 3:
		var id: StringName = [&"cristallo", &"epitaffio", &"debito"][i]
		eq(icons[i].get_node("Icon").texture.resource_path, "res://art/icona_%s.png" % id)
		ok(icons[i].size.x >= MIN_TOUCH_PX and icons[i].size.y >= MIN_TOUCH_PX, "si tocca bene")
		eq(icons[i].get_node("Icon").modulate.a < 1.0, id == &"epitaffio", "dorme solo la sincronia di altri due")
		_tap_on(icons[i])
		eq(info.visible, true, "passa da una all'altra")
		eq(_texts(info), [Db.text("carte.%s.nome" % id), Db.card_effect(id)])
	_tap_on(icons[2])
	eq(info.visible, false, "toccando ancora si chiude")
	_tap_on(icons[0])
	_win(play)
	_run(play, Play.END_S + 0.1)
	eq(info.visible, false, "con il pannello nuovo si chiude")
	_free()


## Con il terzo che combatte una sincronia vale se la luce accende i suoi due: scegliendo un'altra luce l'icona lo dice
## subito. Occhio nel buio aspetta che combatta uno dei suoi.
func test_card_icons_follow_the_light() -> void:
	for case: Array in [[11, &"epitaffio", [false, false, true]], [11, &"nome_sulla_lapide", [false, false, true]],
			[6, &"ultimo_metro", [false, true, true]], [6, &"occhio_nel_buio", [true, true, true]],
			[1, &"occhio_nel_buio", [false, false, false]]]:
		var play := await _play(case[0])
		var s := play.controller.state
		s.char_card = &""
		s.cards.assign([case[1]])
		play.controller.changed.emit()
		_run(play, Play.GUARD_S + 0.1)
		var strip: CardStrip = play.get_node("%Panel").get_node("%Cards")
		for i in Db.LIGHT_MODES.size():
			play.get_node("%Panel").light_buttons[Db.LIGHT_MODES[i]].pressed.emit()
			eq(s.light_mode, Db.LIGHT_MODES[i])
			eq(strip.shown_buttons()[0].get_node("Icon").modulate.a == 1.0, case[2][i], "%s, %s" % [case[1], s.light_mode])
		_free()


## I patti cambiano danno, salute e olio: si devono poter leggere anche mentre si compra.
func test_cards_are_readable_in_preparation() -> void:
	var play := await _play(11)
	var s := play.controller.state
	s.char_card = &"cristallo"
	s.cards = [&"olio_nero", &"debito"] as Array[StringName]
	play.controller.changed.emit()
	_run(play, Play.GUARD_S + 0.1)
	await _open_tower(play)
	var strip: CardStrip = play.get_node("%Panel").get_node("%Cards")
	eq(strip.shown_buttons().size(), 3)
	_tap_on(strip.shown_buttons()[1])
	eq(_texts(play.get_node("%CardInfo")), ["Olio nero", Db.card_effect(&"olio_nero")])
	var places := strip.shown_buttons().map(func(b: Button) -> Rect2: return b.get_global_rect())
	_ignite(play)
	await _settle()
	eq(play.get_node("%CardInfo").visible, false)
	eq(strip.shown_buttons().map(func(b: Button) -> Rect2: return b.get_global_rect()), places, "restano dove sono")
	_free()


## Con ogni carta aperta, al primo round, niente è tagliato o coperto.
func test_card_info_layout() -> void:
	for canvas in CANVASES:
		var play := await _play(1, canvas)
		play.apply_safe_margins(PHONE_MARGINS)
		_ignite(play)
		_run(play, Play.START_S + 0.1)
		var strip: CardStrip = play.get_node("%Panel").get_node("%Cards")
		for id in Db.ids(&"carte"):
			play.controller.state.char_card = id
			play.controller.changed.emit()
			strip.shown_buttons()[0].button_pressed = true
			await _settle()
			_check_controls(play.get_node("%Safe"), Rect2(Vector2.ZERO, canvas), "%s %s" % [canvas, id])
			ok(play.get_node("%Space").get_global_rect().encloses(play.get_node("%CardInfo").get_global_rect()), id)
			strip.close()
		_free()


## Se niente è cambiato, i testi e le immagini dei pulsanti non si riscrivono.
func test_idle_frames_rewrite_nothing() -> void:
	var play := await _fighting(7)
	play.controller.state.oil = 0
	_run(play, FRAME_S)
	var button: UpgradeButton = play.get_node("%Panel").buttons[&"mura"]
	var icon: TextureRect = play.get_node("%Panel").get_node("%Cards").shown_buttons()[0].get_node("Icon")
	for name: String in ["%Title", "%Level", "%Cost", "%Effect"]:
		button.get_node(name).text = "com'era"
	var picture := icon.texture
	icon.texture = null
	_run(play, 0.2)
	for name: String in ["%Title", "%Level", "%Cost", "%Effect"]:
		eq(button.get_node(name).text, "com'era", name)
	ok(icon.texture == null)
	icon.texture = picture
	play.controller.state.oil = 35
	_run(play, FRAME_S)
	button.pressed.emit()
	eq(button.get_node("%Level").text, "Livello 2/5", "dopo un acquisto sì")
	_free()


## Pausa, telefonata, menu: si salva il passo raggiunto, una volta sola.
func test_pause_saves_the_reached_step() -> void:
	var store := SaveStore.new(temp_dir())
	var play := await _saved_fight(store)
	_run(play, 3.0)
	eq(store.load_run().fight.tick, 0)
	play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var tick := play.controller.combat.tick
	ok(tick > 20)
	eq(store.load_run().fight.tick, tick)
	store.clear_run()
	play.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	eq(store.load_run(), {}, "già in pausa non si riscrive")
	_free()


## Alla ripresa il campo è quello lasciato, già mentre la luce si riaccende.
func test_resumed_fight_shows_who_was_there() -> void:
	var store := SaveStore.new(temp_dir())
	var play := await _saved_fight(store)
	_run(play, 8.0)
	play.pause()
	var c := play.controller.combat
	var places := c.enemies.map(func(e: Enemy) -> float: return e.r)
	ok(not places.is_empty())
	_free()
	var controller := RunController.new(store)
	eq(controller.resume(), true)
	play = await _play_with(controller)
	eq(controller.combat.enemies.map(func(e: Enemy) -> float: return e.r), places)
	eq(play.arena.views.size(), places.size(), "si vedono subito")
	_run(play, Play.START_S + 0.2)
	ok(controller.combat.tick > c.tick)
	_free()


## A ×4 un tocco sul campo e un acquisto valgono subito; chiusa l'app, il combattimento riprende identico e
## finisce uguale, a ×4 con fotogrammi irregolari e a ×1.
func test_order_at_quadruple_speed_and_resume() -> void:
	var store := SaveStore.new(temp_dir())
	var play := await _saved_fight(store)
	_run(play, Play.START_S + 0.1)
	await _settle()
	_tap_on(play.get_node("%Speed4"))
	eq(play.ticker.speed, 4)
	_run(play, 1.0)
	_tap(play.arena.global_position + Vector2(60, 0))
	eq(play.controller._actions.size(), 1, "l'ordine è arrivato")
	eq(play.controller._actions[0].kind, &"fossa")
	_run(play, 0.5)
	_tap_on(play.get_node("%Panel").buttons[&"mura"])
	eq(play.controller.state.upgrades[&"mura"], 1, "l'acquisto anche")
	_run(play, 0.5)
	play.pause()
	var left := play.controller
	_free()
	var ends: Array[Dictionary] = []
	for paces: Array in [[4, [0.25, 0.003, FRAME_S, 0.12]], [1, [FRAME_S]]]:
		var again := RunController.new(SaveStore.new(temp_dir()))
		eq(again.resume(), true)
		eq([again.combat.tick, again.has_order()], [left.combat.tick, true])
		var ticker := Ticker.new()
		ticker.speed = paces[0]
		var calls := 0
		while not again.combat.finished:
			ticker.advance(again.combat, paces[1][calls % paces[1].size()])
			calls += 1
		ends.append(again.state.to_dict())
	eq(ends[0], ends[1])


func _saved_fight(store: SaveStore) -> Play:
	var controller := RunController.new(store)
	controller.start(4)
	controller.choose_order([&"becchino", &"veggente", &"guardiano"] as Array[StringName])
	controller.choose_card(controller.state.offered[0])
	var play := await _play_with(controller)
	_ignite(play)
	return play


func _fighting(round_number: int) -> Play:
	var play := await _play(round_number)
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	# I tocchi arrivano dove i pulsanti sono dopo aver cambiato pannello.
	await _settle()
	return play


func _tap_on(control: Control) -> void:
	_tap(control.get_global_rect().get_center())
