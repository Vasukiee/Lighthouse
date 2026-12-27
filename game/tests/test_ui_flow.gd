extends UiCase
## Le schermate una dopo l'altra, guidate con tocchi veri, e la loro disposizione.

const ORDER: Array[StringName] = [&"guardiano", &"becchino", &"veggente"]
const PHONE := Vector2i(360, 808)

var _main: Main
## I nomi delle creature che non si devono ancora leggere si cercano a ogni schermata.
var _seen_screens: Dictionary[String, bool] = {}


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
	_close()


func test_from_menu_to_a_won_run() -> void:
	_set_enemy_health(1)
	await _open()
	await _to_first_preparation()
	await _play_until_end(true)
	eq(_main.controller.state.phase, &"won", "round %d" % _main.controller.state.round)
	ok("È l'alba" in _texts(_main))
	for id: StringName in _main.controller.state.stats.cards_taken:
		ok(Db.text("carte.%s.nome" % id) in _texts(_main), id)
	eq(_main.controller.state.stats.cards_taken.size(), 3)
	eq(_seen_screens.keys(), ["Menu", "Order", "Cards", "Play", "Result"])
	await _tap_on(_main.screen.get_node("%Retry"))
	ok(_main.screen is OrderScreen, "Riprova")
	eq(_main.controller.state.round, 1)
	_close()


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
	eq(_main.screen.get_node("%PrepPanel").visible, false)
	_close()


## Tornare al menu a metà combattimento non cambia l'esito: si ricomincia da "Accendi".
func test_menu_during_combat_restarts_it() -> void:
	_set_enemy_health(999)
	await _open()
	await _to_first_preparation()
	_ignite()
	for i in 200:
		if _main.controller.state.hp == 100.0:
			_run_play(Ticker.MAX_DELTA_S)
	ok(_main.controller.state.hp < 100.0, "il faro è stato colpito")
	await _tap_on(_main.screen.get_node("%PauseButton"))
	await _tap_on(_main.screen.get_node("%Menu"))
	ok(_main.screen is MenuScreen)
	await _tap_on(_main.screen.get_node("%Continue"))
	eq(_main.controller.state.phase, &"combat")
	eq(_main.controller.state.hp, 100.0)
	eq(_main.controller.combat.t, 0.0)
	_close()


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
	_close()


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
	_close()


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
	_close()


func test_order_is_the_order_of_taps() -> void:
	await _open()
	await _tap_on(_main.screen.get_node("%New"))
	var screen: OrderScreen = _main.screen
	eq(screen.get_node("%Confirm").disabled, true)
	for id: StringName in [&"becchino", &"veggente", &"guardiano"]:
		screen.entries[id].tapped.emit()
	eq(screen.get_node("%Confirm").disabled, false)
	eq(_badges(screen), ["Round 1-5", "Round 6-10", "Round 11-15"])
	screen.entries[&"becchino"].tapped.emit()
	eq(screen.get_node("%Confirm").disabled, true)
	eq(_badges(screen), ["", "Round 1-5", "Round 6-10"], "gli altri avanzano")
	screen.entries[&"becchino"].tapped.emit()
	await _tap_on(screen.get_node("%Confirm"))
	eq(_main.controller.state.char_order, [&"veggente", &"guardiano", &"becchino"] as Array[StringName])
	_close()


## I boss si vedono in ordine d'arrivo, solo come occhi.
func test_order_shows_boss_eyes() -> void:
	var state := RunState.new_run(1)
	for order: Array in [[&"banco", &"soffio", &"palombaro"], [&"palombaro", &"banco", &"soffio"]]:
		state.boss_order.assign(order)
		var screen: OrderScreen = load("res://ui/order.tscn").instantiate()
		screen.state = state
		await _open_alone(screen)
		for i in 3:
			var cell := screen.get_node("%Bosses").get_child(i)
			eq(cell.get_node("Eyes").texture.atlas.resource_path, "res://art/%s_occhi.png" % order[i])
			eq(cell.get_node("Round").text, "Round %d" % (5 * (i + 1)))
		_viewport.free()


## Con il dito si sceglie toccando; trascinando la lista scorre e non si sceglie nulla.
func test_dragging_scrolls_without_choosing() -> void:
	var screen: OrderScreen = load("res://ui/order.tscn").instantiate()
	screen.state = RunState.new_run(1)
	await _open_alone(screen)
	var scroll := _scroll_of(screen.get_node("%List"))
	var at := scroll.get_global_rect().get_center()
	_touch(at, true)
	for i in 10:
		at.y -= 6.0
		_move(at)
	_touch(at, false)
	await _settle()
	ok(scroll.scroll_vertical > 30, "scorre: %d" % scroll.scroll_vertical)
	eq(screen.order.size(), 0)
	_touch(at, true)
	_touch(at, false)
	eq(screen.order.size(), 1, "un tocco fermo sceglie")
	_viewport.free()


func test_card_needs_two_taps() -> void:
	await _open()
	await _tap_on(_main.screen.get_node("%New"))
	await _choose_order()
	var screen: CardsScreen = _main.screen
	var offered := _main.controller.state.offered.duplicate()
	eq(screen.get_node("%Confirm").disabled, true)
	await _tap_on(screen.entries[offered[0]].get_node("%Tap"))
	await _tap_on(screen.entries[offered[2]].get_node("%Tap"))
	eq(_main.controller.state.phase, &"card", "toccare una carta non la prende")
	eq(screen.entries[offered[0]].theme_type_variation, &"Cell")
	eq(screen.entries[offered[2]].theme_type_variation, &"Active")
	await _tap_on(screen.get_node("%Confirm"))
	eq(_main.controller.state.stats.cards_taken, [offered[2]])
	_close()


func test_pact_price_stands_out() -> void:
	for id in Db.ids(&"carte"):
		var screen := _cards_screen([id])
		await _open_alone(screen)
		var prices := screen.find_children("*", "Label", true, false).filter(
				func(l: Label) -> bool: return l.theme_type_variation == &"Price")
		eq(prices.size(), int(Db.card(id).tipo == &"patto"), id)
		if id == &"debito":
			eq(prices[0].text, "Prezzo: per 5 round danno olio solo i boss.")
		_viewport.free()


func test_result_percentages() -> void:
	eq(ResultScreen.percentages([1.0, 1.0, 1.0] as Array[float]), [34, 33, 33] as Array[int])
	eq(ResultScreen.percentages([0.0, 0.0] as Array[float]), [0, 0] as Array[int])
	eq(ResultScreen.percentages([1.0, 199.0] as Array[float]), [1, 99] as Array[int])
	eq(ResultScreen.percentages([] as Array[float]), [] as Array[int])
	await _open_alone(_result_screen({&"naufrago": 30.0, &"banco": 70.0}))
	var texts := _texts(_viewport)
	for text: String in ["Il Banco", "70% della salute tolta dalle creature", "50%", "30%", "20%", "Sei arrivato al round 9 di 15."]:
		ok(text in texts, "%s in %s" % [text, texts])
	_viewport.free()
	await _open_alone(_result_screen({}))
	ok("Nessuna creatura ha toccato il faro." in _texts(_viewport))
	_viewport.free()


func test_diary() -> void:
	var screen: DiaryScreen = load("res://ui/diary.tscn").instantiate()
	screen.known = [&"naufrago", &"banco"]
	await _open_alone(screen)
	var texts := _texts(screen)
	eq(texts.count("???"), 8)
	for text: String in ["Naufrago", "Marinaio annegato, coperto di alghe.\nCammina dritto, in branco.", "Il Banco"]:
		ok(text in texts, text)
	var pictures := screen.find_children("Icon", "TextureRect", true, false).filter(
			func(t: TextureRect) -> bool: return t.is_visible_in_tree())
	eq(pictures.size(), 2, "di chi non si conosce non si vedono nemmeno gli occhi")
	_viewport.free()


func test_settings_are_saved() -> void:
	await _open()
	await _tap_on(_main.screen.get_node("%Settings"))
	var profile := _main.store.profile()
	profile.diary = [&"naufrago"]
	_main.store.save_profile(profile)
	_main.screen.get_node("%Volume").value = 30.0
	await _tap_on(_main.screen.get_node("%Vibration"))
	await _tap_on(_main.screen.get_node("%Flashes"))
	await _reopen()
	eq(_main.settings, {volume = 0.3, vibration = false, fewer_flashes = true})
	eq(_main.store.profile().diary, [&"naufrago"], "il diario resta")
	near(AudioServer.get_bus_volume_linear(0), 0.3, 0.001)
	await _tap_on(_main.screen.get_node("%Settings"))
	var texts := _texts(_main)
	ok("Volume 30%" in texts, str(texts))
	eq([_main.screen.get_node("%Vibration").text, _main.screen.get_node("%Flashes").text], ["No", "Sì"])
	_main.screen.get_node("%Volume").value = 0.0
	eq(AudioServer.is_bus_mute(0), true)
	_main.screen.get_node("%Volume").value = 80.0
	eq(AudioServer.is_bus_mute(0), false)
	_close()


func test_strange_settings_are_ignored() -> void:
	eq(SettingsScreen.read({}), SettingsScreen.DEFAULTS)
	eq(SettingsScreen.read({volume = "alto", vibration = 1, altro = 3}), SettingsScreen.DEFAULTS)
	eq(SettingsScreen.read({volume = NAN}), SettingsScreen.DEFAULTS)
	eq(SettingsScreen.read({volume = 7.0}).volume, 1.0)


## Le impostazioni aperte dalla pausa valgono subito e riportano alla stessa partita, ancora ferma.
func test_settings_from_pause() -> void:
	await _open()
	await _to_first_preparation()
	_ignite()
	_run_play(5.0)
	var play: Play = _main.screen
	var t := play.controller.combat.t
	eq(play.arena.gentle, false)
	await _tap_on(play.get_node("%PauseButton"))
	await _tap_on(play.get_node("%Settings"))
	ok(_main.screen is SettingsScreen)
	eq(play.is_visible_in_tree(), false)
	await _tap_on(_main.screen.get_node("%Flashes"))
	await _back()
	ok(_main.screen == play)
	eq(play.arena.gentle, true)
	eq([play.ticker.paused, play.get_node("%Pause").visible, play.controller.combat.t], [true, true, t])
	await _tap_on(play.get_node("%Resume"))
	eq(play.ticker.paused, false)
	await _tap_on(play.get_node("%PauseButton"))
	await _tap_on(play.get_node("%Menu"))
	await _tap_on(_main.screen.get_node("%Continue"))
	eq(_main.screen.arena.gentle, true, "anche nella partita dopo")
	_close()


func test_back_gesture() -> void:
	await _open()
	var quits := [0]
	_main.quit = func() -> void: quits[0] += 1
	for button: String in ["%Diary", "%Settings"]:
		await _tap_on(_main.screen.get_node(button))
		ok(not _main.screen is MenuScreen, button)
		await _back()
		ok(_main.screen is MenuScreen, button)
	await _tap_on(_main.screen.get_node("%New"))
	await _back()
	ok(_main.screen is MenuScreen, "dall'ordine")
	await _tap_on(_main.screen.get_node("%New"))
	await _back()
	eq(_main.screen.get_node("%Confirm").visible, false, "chiude la domanda")
	eq(quits[0], 0)
	await _back()
	eq(quits[0], 1)
	await _tap_on(_main.screen.get_node("%Continue"))
	await _choose_order()
	await _back()
	ok(_main.screen is MenuScreen, "dalle carte")
	await _tap_on(_main.screen.get_node("%Continue"))
	await _choose_card()
	await _back()
	ok(_main.screen is Play, "in partita mette in pausa")
	eq(_main.screen.ticker.paused, true)
	_close()


## Lo stesso dito, un attimo dopo, trova un'altra schermata.
func test_second_tap_does_not_reach_the_next_screen() -> void:
	await _open()
	var spot: Vector2 = _main.screen.get_node("%Diary").get_global_rect().get_center()
	_tap(spot)
	ok(_main.screen is DiaryScreen)
	await _settle()
	var close: Vector2 = _main.screen.get_node("%Close").get_global_rect().get_center()
	_tap(close)
	ok(_main.screen is DiaryScreen, "troppo presto")
	_main._process(Main.GUARD_S)
	_tap(close)
	ok(_main.screen is MenuScreen)
	_close()


func test_speed_survives_the_card_screen() -> void:
	_set_enemy_health(1)
	await _open()
	await _to_first_preparation()
	await _tap_on(_main.screen.get_node("%Speed2"))
	var first := _main.screen
	while _main.screen is Play:
		_ignite()
		_run_play(0.25)
	ok(_main.screen is CardsScreen)
	await _ready_to_tap()
	await _choose_card()
	ok(_main.screen != first)
	eq(_main.screen.ticker.speed, 2)
	eq(_main.screen.get_node("%Speed2").button_pressed, true)
	_close()


## Chi gioca per la prima volta trova scritto cosa fare, lontano dagli occhi che lampeggiano.
func test_first_round_explains_itself() -> void:
	for seed_number in 8:
		var controller := RunController.new()
		controller.start(seed_number)
		controller.choose_order(ORDER)
		controller.choose_card(controller.state.offered[0])
		var play: Play = load("res://ui/play.tscn").instantiate()
		play.controller = controller
		await _open_alone(play)
		play.set_process(false)
		var hint: Label = play.get_node("%Hint")
		eq(hint.text, "Quegli occhi stanno arrivando. Scegli quanto allargare la luce, spendi l'olio e poi accendi.")
		eq(hint.is_visible_in_tree(), true)
		for view: EnemyView in play.arena.preview_views:
			var size := Vector2(view.body.texture.get_width() / 2.0, view.body.texture.get_height())
			ok(not hint.get_global_rect().intersects(Rect2(view.global_position - size / 2.0, size)),
					"seme %d: scritta sopra gli occhi" % seed_number)
		play.get_node("%PrepPanel").get_node("%Ignite").pressed.emit()
		eq(hint.text, "Il Guardiano combatte da solo, ma colpisce soltanto chi entra nella luce.")
		for i in 60 * 12:
			play.advance(FRAME_S)
		eq(hint.visible, false, "poi lascia libero il campo")
		_viewport.free()
	for closed: bool in [true, false]:
		var controller := Play.debug_controller(1 if closed else 2)
		if closed:
			controller.state.cards.append(&"occhi_chiusi")
		var play: Play = load("res://ui/play.tscn").instantiate()
		play.controller = controller
		await _open_alone(play)
		play.set_process(false)
		eq(play.get_node("%Hint").visible, closed, "solo al primo round")
		if closed:
			ok(not "occhi" in play.get_node("%Hint").text, "con Occhi chiusi non ci sono occhi")
		_viewport.free()


## A ogni misura, con i testi più lunghi, ogni schermata sta dentro e si può toccare.
func test_layout() -> void:
	var longest := Db.ids(&"carte").duplicate()
	longest.sort_custom(func(a: StringName, b: StringName) -> bool:
		return Db.card_effect(a).length() > Db.card_effect(b).length())
	for canvas in CANVASES:
		for unreadable: bool in [false, true]:
			var menu: MenuScreen = load("res://ui/menu.tscn").instantiate()
			menu.unreadable = unreadable
			menu.run = {} if unreadable else {round = 15}
			await _check_screen(menu, canvas, "menu", false)
			if not unreadable:
				menu.get_node("%New").pressed.emit()
				await _settle()
				_check_controls(menu, Rect2(Vector2.ZERO, canvas), "%s conferma" % canvas)
			_viewport.free()
		var order: OrderScreen = load("res://ui/order.tscn").instantiate()
		order.state = RunState.new_run(1)
		await _check_screen(order, canvas, "ordine", true)
		# Chi è in fondo si riconosce e si tocca anche senza scorrere.
		var list: Rect2 = order.get_node("%List").get_parent().get_global_rect()
		for id in ORDER:
			var top := order.entries[id].get_global_rect().position.y
			ok(top + MIN_TOUCH_PX <= list.end.y, "%s: %s non si vede" % [canvas, id])
		for id in ORDER:
			order.entries[id].tapped.emit()
		await _settle()
		_check_controls(order, Rect2(Vector2.ZERO, canvas), "%s ordine scelto" % canvas)
		_viewport.free()
		await _check_screen(_cards_screen(longest.slice(0, 3)), canvas, "carte", false)
		_viewport.free()
		var result := _result_screen({&"levriero": 100.0})
		result.state.stats.cards_taken = longest.slice(0, 3)
		await _check_screen(result, canvas, "fine", false)
		_viewport.free()
		var diary: DiaryScreen = load("res://ui/diary.tscn").instantiate()
		diary.known = Db.ids(&"nemici") + Db.ids(&"boss")
		await _check_screen(diary, canvas, "diario", true)
		_viewport.free()
		await _check_screen(load("res://ui/settings.tscn").instantiate(), canvas, "impostazioni", false)
		_viewport.free()
		var play: Play = load("res://ui/play.tscn").instantiate()
		play.controller = Play.debug_controller(1)
		await _open_alone(play, canvas)
		play.set_process(false)
		play.apply_safe_margins(PHONE_MARGINS)
		await _settle()
		_check_controls(play.get_node("%Safe"), Rect2(Vector2.ZERO, canvas), "%s prima preparazione" % canvas)
		_viewport.free()


## `scrolls`: vero se la lista può essere più alta dello schermo.
func _check_screen(screen: Control, canvas: Vector2i, name: String, scrolls: bool) -> void:
	_open_viewport(canvas)
	var box := MarginContainer.new()
	box.size = canvas
	Play.set_margins(box, PHONE_MARGINS)
	_viewport.add_child(box)
	box.add_child(screen)
	await _settle()
	var label := "%s %s" % [canvas, name]
	var area := Rect2(Vector2.ZERO, canvas).grow_individual(
			-PHONE_MARGINS.x, -PHONE_MARGINS.y, -PHONE_MARGINS.z, -PHONE_MARGINS.w)
	_check_controls(screen, area, label)
	for scroll: ScrollContainer in screen.find_children("*", "ScrollContainer", true, false):
		ok(scroll.get_child(0).size.x <= scroll.size.x + 0.5, label + ": troppo larga")
		if not scrolls:
			ok(scroll.get_child(0).size.y <= scroll.size.y + 0.5, "%s: alta %.0f, posto per %.0f" % [
					label, scroll.get_child(0).size.y, scroll.size.y])


func _cards_screen(offered: Array) -> CardsScreen:
	var state := RunState.new_run(1)
	state.char_order = ORDER.duplicate()
	state.offered.assign(offered)
	var screen: CardsScreen = load("res://ui/cards.tscn").instantiate()
	screen.state = state
	return screen


func _result_screen(taken: Dictionary) -> ResultScreen:
	var state := RunState.new_run(1)
	state.char_order = ORDER.duplicate()
	state.round = 9
	state.phase = &"lost"
	state.stats.damage_by_char = {&"guardiano": 5000.0, &"becchino": 3000.0, &"veggente": 2000.0}
	state.stats.damage_to_tower_by_enemy = taken
	var screen: ResultScreen = load("res://ui/result.tscn").instantiate()
	screen.state = state
	return screen


func _badges(screen: OrderScreen) -> Array:
	return Db.ids(&"personaggi").map(func(id: StringName) -> String: return screen.entries[id].get_node("%Badge").text)


func _set_enemy_health(amount: int) -> void:
	for kind in Db.ids(&"nemici"):
		Db.override("nemici.%s.salute" % kind, amount)
	for kind in Db.ids(&"boss"):
		Db.override("boss.%s.salute" % kind, amount)


## L'app appena avviata, con i salvataggi in una cartella di prova.
func _open() -> void:
	# Main prende il seme della partita da randi().
	seed(7)
	_open_viewport(PHONE)
	_main = load("res://ui/main.tscn").instantiate()
	_main.store = SaveStore.new(temp_dir())
	_viewport.add_child(_main)
	await _ready_to_tap()


func _close() -> void:
	_viewport.free()
	Db.reset()
	AudioServer.set_bus_volume_db(0, 0.0)
	AudioServer.set_bus_mute(0, false)


## Chiude l'app senza preavviso e la riapre.
func _reopen() -> void:
	_viewport.free()
	await _open()


func _reopen_and_continue() -> void:
	await _reopen()
	await _tap_on(_main.screen.get_node("%Continue"))


func _open_alone(screen: Control, canvas := PHONE) -> void:
	_open_viewport(canvas)
	_viewport.add_child(screen)
	await _settle()


## Aspetta la disposizione e la fine del riparo dai doppi tocchi, poi controlla i testi.
func _ready_to_tap() -> void:
	await _settle()
	_main._process(Main.GUARD_S)
	if _main.screen is Play:
		_main.screen.set_process(false)
		if not _main.screen.ticker.paused:
			_main.screen.advance(Play.GUARD_S)
	_check_texts()


func _tap_on(button: Button) -> void:
	ok(button.is_visible_in_tree() and not button.disabled, "%s si può toccare" % button.name)
	var scroll := _scroll_of(button)
	if scroll != null:
		scroll.ensure_control_visible(button)
		await _settle()
	var presses := [0]
	var count := func() -> void: presses[0] += 1
	button.pressed.connect(count)
	_tap(button.get_global_rect().get_center())
	eq(presses[0], 1, "%s ha sentito il tocco" % button.name)
	if is_instance_valid(button):
		button.pressed.disconnect(count)
	await _ready_to_tap()


## Come fa Android: la notifica arriva a tutti i nodi.
func _back() -> void:
	_viewport.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _ready_to_tap()


func _to_first_preparation() -> void:
	await _tap_on(_main.screen.get_node("%New"))
	await _choose_order()
	await _choose_card()


func _choose_order() -> void:
	for id in ORDER:
		await _tap_on(_main.screen.entries[id].get_node("%Tap"))
	await _tap_on(_main.screen.get_node("%Confirm"))


func _choose_card() -> void:
	await _tap_on(_main.screen.entries.values()[0].get_node("%Tap"))
	await _tap_on(_main.screen.get_node("%Confirm"))


func _ignite() -> void:
	var button: Button = _main.screen.get_node("%PrepPanel").get_node("%Ignite")
	if button.is_visible_in_tree():
		button.pressed.emit()


func _buy_everything() -> void:
	for button: Button in _main.screen.get_node("%PrepPanel").buttons.values():
		if button.is_visible_in_tree() and not button.disabled:
			button.pressed.emit()


func _run_play(seconds: float) -> void:
	for i in ceili(seconds / Ticker.MAX_DELTA_S):
		if not _main.screen is Play:
			return
		(_main.screen as Play).advance(Ticker.MAX_DELTA_S)


## Gioca fino all'ultima schermata, controllando i testi a ogni passo.
func _play_until_end(shopping := false) -> void:
	for i in 20000:
		if _main.screen is ResultScreen:
			break
		if _main.screen is CardsScreen:
			await _ready_to_tap()
			await _choose_card()
		if not _main.screen is Play:
			ok(false, "la partita si ferma su %s" % _main.screen.name)
			return
		_main.screen.set_process(false)
		if shopping:
			_buy_everything()
		_ignite()
		_run_play(Ticker.MAX_DELTA_S)
		_check_texts()
	await _ready_to_tap()


## In nessun testo, nemmeno nascosto, c'è un numero oltre 999 o il nome di una creatura non ancora
## svelata. Dopo la sconfitta si legge chi ha colpito il faro: il round è finito.
func _check_texts() -> void:
	_seen_screens[String(_main.screen.name)] = true
	var known: Array = _main.store.profile().diary
	var hidden: Array[String] = []
	if not _main.screen is ResultScreen:
		for kind: StringName in Db.ids(&"nemici") + Db.ids(&"boss"):
			if kind not in known:
				hidden.append(Db.text(Db.creature_path(kind) + ".nome").to_lower())
	var number := RegEx.create_from_string("[0-9]{4,}")
	for node in _main.find_children("*", "Control", true, false):
		if not (node is Label or node is Button):
			continue
		if number.search(node.text) != null:
			ok(false, "%s: numero troppo grande: %s" % [_main.screen.name, node.text])
		for name in hidden:
			if name in node.text.to_lower():
				ok(false, "%s: si legge già %s: %s" % [_main.screen.name, name, node.text])
