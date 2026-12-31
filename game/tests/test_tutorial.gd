extends FlowCase
## Il tutorial: le sue pagine, quando si apre da solo e cosa salva.

const LAST := 5


## Titoli e testi approvati. L'unico numero viene dalle regole.
func _pages() -> Array:
	return [
		["La notte", "Le creature vengono verso il faro. Resisti fino all'alba. Se la salute del faro finisce, la luce si spegne."],
		["Gli occhi", "Nel buio vedi solo gli occhi. Forma, numero e colore dicono chi arriva. Gli eroi colpiscono chi è alla luce."],
		["La luce", "Prima di ogni round scegli la luce. Stretta accende solo il Cuore, Media anche il Bordo, Larga anche il Centro. Meno fasce accendi, più ognuna è forte."],
		["Gli eroi", "Ogni eroe combatte per %d round e dà il meglio nella sua fascia. Chi aspetta aiuta con la passiva, se la sua fascia è accesa." % Db.rules().partita.round_per_blocco],
		["Olio, Occhi e carte", "L'olio migliora il faro. Gli Occhi migliorano chi combatte: quando esce, quelli spesi tornano tutti. Puoi comprare anche durante il round. Quando entra un eroe, scegli una carta."],
		["Gli ordini", "Gli eroi fanno da soli. Se vuoi, tocca il campo per dare un ordine a chi combatte. A volte il mare porta un artefatto: si usa una volta per round."],
	]


func test_pages() -> void:
	for changed: bool in [false, true]:
		if changed:
			Db.override("regole.partita.round_totali", 21)
			Db.override("regole.partita.round_per_blocco", 7)
		var popup := await _open_popup()
		var pages := _pages()
		for i in pages.size():
			eq(popup.page, i)
			eq([popup.get_node("%Title").text, popup.get_node("%Text").text], pages[i])
			eq(popup.get_node("%Picture").page, i, "il disegno è della stessa pagina")
			eq(popup.get_node("%Back").visible, i > 0, "Indietro a pagina %d" % i)
			eq(popup.get_node("%Skip").visible, i < LAST, "Salta a pagina %d" % i)
			eq(popup.get_node("%Next").text, "Avanti" if i < LAST else "Ho capito")
			eq(_lit_dots(popup), [i])
			if i < LAST:
				_press(popup, "%Next")
		_viewport.free()
	Db.reset()


## Il tutorial vale per la partita libera e per ogni notte: niente numeri di una sola delle due.
func test_true_in_both_modes() -> void:
	for page in TutorialPopup.PAGES:
		var text := Db.text("tutorial.%s.testo" % page)
		for wrong: String in ["15", "3 su 4", "altri due"]:
			ok(wrong not in text, "%s: %s" % [page, wrong])


func test_back_and_reopening() -> void:
	var popup := await _open_popup()
	var ends: Array[String] = []
	popup.finished.connect(func() -> void: ends.append("finished"))
	popup.dismissed.connect(func() -> void: ends.append("dismissed"))
	_press(popup, "%Next")
	_press(popup, "%Next")
	_press(popup, "%Back")
	eq(popup.page, 1)
	popup._process(TutorialPopup.GUARD_S)
	popup.go_back()
	eq([popup.page, popup.visible, ends], [0, true, [] as Array[String]])
	popup._process(TutorialPopup.GUARD_S)
	popup.go_back()
	eq([popup.visible, ends], [false, ["dismissed"] as Array[String]])
	popup.open()
	_press(popup, "%Next")
	_press(popup, "%Skip")
	eq([popup.visible, ends], [false, ["dismissed", "finished"] as Array[String]])
	popup.open()
	eq([popup.visible, popup.page], [true, 0], "si riapre dall'inizio")
	for i in LAST + 1:
		_press(popup, "%Next")
	eq([popup.visible, ends], [false, ["dismissed", "finished", "finished"] as Array[String]])
	_viewport.free()


## Il secondo tocco di un doppio tocco cade su una pagina nuova, che nessuno ha ancora letto.
func test_double_tap_turns_one_page() -> void:
	var popup := await _open_popup()
	var ends := [0]
	popup.finished.connect(func() -> void: ends[0] += 1)
	var next: Vector2 = popup.get_node("%Next").get_global_rect().get_center()
	for i in LAST:
		popup._process(TutorialPopup.GUARD_S)
		_tap(next)
		_tap(next)
		eq(popup.page, i + 1)
	eq([popup.visible, ends[0]], [true, 0], "l'ultima pagina si legge")
	popup._process(TutorialPopup.GUARD_S)
	var back: Vector2 = popup.get_node("%Back").get_global_rect().get_center()
	_tap(back)
	_tap(back)
	eq(popup.page, LAST - 1)
	popup.go_back()
	eq(popup.page, LAST - 1, "anche il gesto subito dopo un tocco")
	_viewport.free()


## Chi tocca due volte "Partita libera" o "Come si gioca" trova la prima pagina, non la seconda.
func test_tap_just_after_opening_turns_nothing() -> void:
	var popup := await _open_popup()
	var next: Vector2 = popup.get_node("%Next").get_global_rect().get_center()
	_press(popup, "%Skip")
	popup.open()
	_tap(next)
	eq([popup.visible, popup.page], [true, 0], "appena aperto")
	popup._process(TutorialPopup.GUARD_S)
	_tap(next)
	eq(popup.page, 1, "poi il tocco vale")
	_viewport.free()


func test_first_new_run_waits_for_it() -> void:
	_tutorial_seen = false
	await _open()
	await _tap_on(_main.screen.get_node("%Free"))
	ok(_main.screen is MenuScreen and _popup().visible, "prima si legge")
	eq(_main.store.load_run(), {}, "niente è ancora cominciato")
	for i in LAST:
		await _tap_in_popup("%Next")
	eq(_main.store.profile().tutorial_seen, false, "non ancora")
	await _tap_in_popup("%Next")
	ok(_main.screen is OrderScreen, "e si comincia")
	eq(_main.store.load_run().phase, &"order")
	eq(_main.store.profile().tutorial_seen, true)
	await _back()
	await _restart_free()
	ok(_main.screen is OrderScreen, "la seconda volta si comincia subito")
	await _close()


func test_skipping_counts_as_seen() -> void:
	_tutorial_seen = false
	await _open()
	await _tap_on(_main.screen.get_node("%Free"))
	await _tap_in_popup("%Skip")
	ok(_main.screen is OrderScreen)
	eq(_main.store.profile().tutorial_seen, true)
	await _close()


## Chi torna indietro dalla prima pagina ritrova il menu e la sua partita.
func test_dismissing_keeps_the_run() -> void:
	await _open()
	await _to_first_preparation()
	_forget_tutorial()
	await _reopen()
	var before := _main.store.load_run()
	await _restart_free()
	ok(_popup().visible)
	eq(_main.store.load_run(), before, "aperto, la partita c'è ancora")
	await _back_in_popup()
	ok(_main.screen is MenuScreen and not _popup().visible)
	eq([_main.screen.get_node("%Confirm").visible, _has_free_run()], [false, true])
	eq(_main.store.load_run(), before)
	eq(_main.store.profile().tutorial_seen, false)
	# Aperto dalle impostazioni, finirlo non comincia nulla.
	await _open_from_settings()
	await _tap_in_popup("%Skip")
	ok(_main.screen is SettingsScreen and not _popup().visible)
	eq(_main.store.load_run(), before)
	eq(_main.store.profile().tutorial_seen, true, "vale come visto")
	await _back()
	await _restart_free()
	ok(_main.screen is OrderScreen, "senza riaprirlo")
	await _close()


## Dalle impostazioni si rilegge quando si vuole, e alla fine si è ancora lì.
func test_reading_it_again_from_settings() -> void:
	await _open()
	eq(_main.screen.has_node("%HowTo"), false, "nel menu non c'è più")
	await _open_from_settings()
	eq(_main.screen.get_node("%HowTo").text, "Come si gioca")
	for number in LAST + 1:
		await _tap_in_popup("%Next")
	ok(_main.screen is SettingsScreen and not _popup().visible)
	eq(_main.store.load_run(), {})
	await _tap_on(_main.screen.get_node("%HowTo"))
	ok(_popup().visible, "si riapre")
	await _back_in_popup()
	ok(_main.screen is SettingsScreen and not _popup().visible)
	eq(_main.store.profile().tutorial_seen, true, "chiuderlo non lo fa dimenticare")
	await _back()
	ok(_main.screen is MenuScreen)
	await _close()


## Con una partita in pausa sotto, il tutorial non si propone.
func test_not_offered_during_a_match() -> void:
	await _open()
	await _to_first_preparation()
	await _back()
	await _tap_on(_main.screen.get_node("%Settings"))
	eq(_main.screen.get_node("%HowTo").is_visible_in_tree(), false)
	await _back()
	ok(_main.screen is Play)
	await _close()


func test_retry_never_opens_it() -> void:
	_tutorial_seen = false
	await _open()
	_main.controller.start(1)
	_main.controller.state.phase = &"lost"
	_main.show_phase()
	await _ready_to_tap()
	await _tap_on(_main.screen.get_node("%Retry"))
	ok(_main.screen is OrderScreen)
	eq(_main.store.profile().tutorial_seen, false)
	await _close()


func test_back_gesture_never_quits() -> void:
	_tutorial_seen = false
	await _open()
	var quits := [0]
	_main.quit = func() -> void: quits[0] += 1
	for button: String in ["%Free", "%Campaign", "%Settings"]:
		await _tap_on(_main.screen.get_node(button))
		if button == "%Settings":
			await _tap_on(_main.screen.get_node("%HowTo"))
		var under := _main.screen
		for i in LAST:
			await _tap_in_popup("%Next")
		_popup()._process(TutorialPopup.GUARD_S)
		_main._go_back()
		_main._go_back()
		eq(_popup().page, LAST - 1, "due gesti di fila sono uno")
		for i in LAST - 1:
			await _back_in_popup()
		eq([_popup().visible, _popup().page], [true, 0])
		_popup()._process(TutorialPopup.GUARD_S)
		_main._process(Main.GUARD_S)
		_main._go_back()
		_main._go_back()
		ok(_main.screen == under, "%s: resta ciò che c'era sotto" % button)
		eq([_popup().visible, quits[0]], [false, 0], "l'ultimo chiude solo il tutorial")
		await _ready_to_tap()
	await _back()
	ok(_main.screen is MenuScreen, "poi si chiudono le impostazioni")
	await _back()
	eq(quits[0], 1, "nel menu il gesto chiude ancora l'app")
	await _close()


## Sotto il riquadro ci sono i comandi delle impostazioni: un tocco in più non li raggiunge.
func test_taps_do_not_reach_the_settings() -> void:
	await _open()
	await _tap_on(_main.screen.get_node("%Settings"))
	var page := _main.screen
	for place: String in ["%HowTo", "%Close", "%Updates", "%Flashes", "%Vibration"]:
		await _tap_on(page.get_node("%HowTo"))
		_popup()._process(TutorialPopup.GUARD_S)
		# La prima e l'ultima riga dello schermo sono fuori dal riquadro.
		_tap(Vector2(PHONE.x / 2.0, 4.0))
		_tap(Vector2(PHONE.x / 2.0, PHONE.y - 4.0))
		eq([_popup().visible, _popup().page], [true, 0], "toccare fuori non lo chiude")
		var at: Vector2 = page.get_node(place).get_global_rect().get_center()
		var skip: Button = _popup().get_node("%Skip")
		skip.pressed.emit()
		eq(_popup().visible, false)
		_tap(at)
		ok(_main.screen == page and not _popup().visible, "%s un attimo dopo" % place)
		await _ready_to_tap()
	await _close()


## Il profilo è uno solo: chi ne scrive una parte non tocca le altre.
func test_the_rest_of_the_profile_stays() -> void:
	_tutorial_seen = false
	await _open()
	await _tap_on(_main.screen.get_node("%Settings"))
	await _tap_on(_main.screen.get_node("%Vibration"))
	await _back()
	var bestiary := {&"naufrago": {seen = 4, kills = 2, read = 0}}
	var profile := _main.store.profile()
	profile.bestiary = bestiary
	_main.store.save_profile(profile)
	await _open_from_settings()
	await _tap_in_popup("%Skip")
	await _back()
	profile = _main.store.profile()
	eq([profile.tutorial_seen, profile.bestiary, profile.settings.vibration], [true, bestiary, false])
	await _tap_on(_main.screen.get_node("%Bestiary"))
	await _back()
	await _tap_on(_main.screen.get_node("%Settings"))
	await _tap_on(_main.screen.get_node("%Vibration"))
	await _reopen()
	profile = _main.store.profile()
	eq([profile.tutorial_seen, profile.bestiary[&"naufrago"].read > 0, profile.settings.vibration], [true, true, true])
	await _close()


## Ogni pagina sta nello schermo, con le misure di sempre: i pulsanti non si spostano sotto il dito.
func test_layout() -> void:
	for canvas in CANVASES:
		_open_viewport(canvas)
		var box := MarginContainer.new()
		box.size = canvas
		Play.set_margins(box, PHONE_MARGINS)
		_viewport.add_child(box)
		var menu: MenuScreen = load("res://ui/menu.tscn").instantiate()
		menu.run = {round = 15}
		menu.unreadable = true
		box.add_child(menu)
		await _settle()
		_check_controls(menu, menu.get_global_rect(), "%s menu" % canvas)
		var popup: TutorialPopup = menu.get_node("%Tutorial")
		popup.open()
		await _settle()
		var panel: Rect2 = popup.get_node("%Panel").get_global_rect()
		var next: Rect2 = popup.get_node("%Next").get_global_rect()
		ok(menu.get_global_rect().encloses(panel), "%s: %s" % [canvas, panel])
		for i in LAST + 1:
			_check_controls(popup, panel, "%s pagina %d" % [canvas, i])
			eq([popup.get_node("%Panel").get_global_rect(), popup.get_node("%Next").get_global_rect()], [panel, next], "pagina %d" % i)
			if i < LAST:
				_press(popup, "%Next")
				await _settle()
		_viewport.free()


## Dal menu, nelle impostazioni.
func _open_from_settings() -> void:
	await _tap_on(_main.screen.get_node("%Settings"))
	await _tap_on(_main.screen.get_node("%HowTo"))


func _open_popup() -> TutorialPopup:
	var popup: TutorialPopup = load("res://ui/tutorial.tscn").instantiate()
	await _open_alone(popup)
	popup.open()
	await _settle()
	return popup


## Preme un pulsante del riquadro, passato il riparo dai doppi tocchi.
func _press(popup: TutorialPopup, button: String) -> void:
	popup._process(TutorialPopup.GUARD_S)
	popup.get_node(button).pressed.emit()


func _popup() -> TutorialPopup:
	return _main.screen.get_node("%Tutorial")


func _tap_in_popup(button: String) -> void:
	_popup()._process(TutorialPopup.GUARD_S)
	await _tap_on(_popup().get_node(button))


func _back_in_popup() -> void:
	_popup()._process(TutorialPopup.GUARD_S)
	await _back()


## Come chi ha giocato solo alla versione di prima.
func _forget_tutorial() -> void:
	_tutorial_seen = false
	_mark_tutorial(_main.store, false)


## Quali puntini sono accesi.
func _lit_dots(popup: TutorialPopup) -> Array[int]:
	var result: Array[int] = []
	var dots := popup.get_node("%Dots").get_children()
	eq(dots.size(), LAST + 1)
	for i in dots.size():
		if dots[i].color == TutorialPopup.DOT_ON:
			result.append(i)
	return result
