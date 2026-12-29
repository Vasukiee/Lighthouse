extends CampaignCase
## Il percorso di una notte, dal menu alla notte dopo, con tocchi veri.


## Un profilo che non si può scrivere, come con la memoria piena, finché `full` è vero.
class FullStore extends SaveStore:
	var full := true

	func save_profile(d: Dictionary) -> bool:
		return not full and super(d)


func test_from_the_menu_to_the_second_night() -> void:
	_easy()
	await _open()
	eq(_main.screen.get_node("%Campaign").text, "Campagna · Notte 1 di 30")
	await _tap_on(_main.screen.get_node("%Campaign"))
	ok(_main.screen is CampaignScreen)
	await _tap_on(_main.screen.get_node("%Start"))
	_check_story(1, &"prima")
	eq(_main.store.load_run(true), {}, "finché si legge non è cominciata")
	await _read_story()
	ok(_main.screen is CardsScreen, "con un eroe solo non c'è squadra da scegliere")
	eq(_main.store.load_run(true).night, 1)
	await _win()
	_check_story(1, &"dopo")
	await _read_story()
	ok(_main.screen is ResultScreen)
	ok(not _main.screen.discoveries.is_empty(), "anche di una notte si leggono le creature nuove")
	await _tap_on(_main.screen.get_node("%Next"))
	_check_story(2, &"prima")
	await _read_story()
	ok(_main.screen is OrderScreen)
	eq([_main.controller.state.night, _main.controller.state.aid], [2, false])
	await _back()
	ok(_main.screen is CampaignScreen, "da una notte si torna alla scala")
	eq(_main.screen.get_node("%Continue").text, "Continua · Round 1 di %d" % Nights.rounds(2))
	await _back()
	eq(_main.screen.get_node("%Campaign").text, "Campagna · Notte 2, round 1")
	await _close()


## Chiusa l'app in un punto qualunque, si ritrova la notte e la storia non ancora letta.
func test_closing_the_app_anywhere() -> void:
	_easy()
	await _open()
	await _tap_on(_main.screen.get_node("%Campaign"))
	await _reopen()
	await _tap_on(_main.screen.get_node("%Campaign"))
	await _tap_on(_main.screen.get_node("%Start"))
	await _reopen()
	await _tap_on(_main.screen.get_node("%Campaign"))
	await _tap_on(_main.screen.get_node("%Start"))
	_check_story(1, &"prima")
	await _read_story()
	var offered := _main.controller.state.offered.duplicate()
	await _reopen_and_continue_night()
	ok(_main.screen is CardsScreen)
	eq(_main.controller.state.offered, offered)
	await _choose_card()
	await _reopen_and_continue_night()
	eq(_main.controller.state.phase, &"prep")
	_ignite()
	await _reopen_and_continue_night()
	eq(_main.controller.state.phase, &"combat")
	await _play_until_end()
	_check_story(1, &"dopo")
	await _reopen()
	eq(_main.screen.get_node("%Campaign").text, "Campagna · Notte 2 di 30", "vinta")
	await _tap_on(_main.screen.get_node("%Campaign"))
	_check_story(1, &"dopo")
	await _read_story()
	ok(_main.screen is CampaignScreen)
	eq([_main.screen.night, _main.screen.run], [2, {}])
	await _reopen()
	await _tap_on(_main.screen.get_node("%Campaign"))
	ok(_main.screen is CampaignScreen, "letta una volta, non torna")
	await _close()


## Notte vinta e annotata, ma l'app si chiude prima che la partita si cancelli: prima si legge com'è finita, poi quella
## rimasta si può continuare, e non succede niente due volte.
func test_killed_between_the_two_writes() -> void:
	for continues: bool in [true, false]:
		_easy()
		_start_clean()
		await _open_with(1)
		await _tap_on(_main.screen.get_node("%Campaign"))
		await _tap_on(_main.screen.get_node("%Start"))
		await _read_story()
		await _choose_team()
		await _choose_card()
		await _play_to_the_last_fight()
		var left := _main.store.load_run(true)
		eq(left.round, Nights.rounds(2))
		await _play_until_end()
		_check_story(2, &"dopo")
		eq(_main.store.load_run(true), {})
		_main.store.save_run(left)
		await _reopen()
		await _tap_on(_main.screen.get_node("%Campaign"))
		_check_story(2, &"dopo")
		await _read_story()
		ok(_main.screen is CampaignScreen)
		eq([_main.screen.night, _main.screen.run.get("round")], [2, Nights.rounds(2)])
		if continues:
			await _tap_on(_main.screen.get_node("%Continue"))
			await _play_until_end()
			ok(_main.screen is ResultScreen, "la storia non si ripete")
			eq(_main.store.load_run(true), {})
		else:
			await _tap_on(_step(3))
			await _tap_on(_main.screen.get_node("%Start"))
			eq(_main.screen.get_node("%Confirm").visible, true)
			await _tap_on(_main.screen.get_node("%Yes"))
			_check_story(3, &"prima")
			await _read_story()
			eq(_main.store.load_run(true).night, 3)
		eq([Campaign.is_won(_main.store.profile(), 2), Campaign.current(_main.store.profile())], [true, 3])
		await _close()


func test_free_run_and_night_together() -> void:
	await _open()
	await _to_first_preparation()
	var free := _main.store.load_run()
	await _reopen()
	await _start_night()
	await _choose_card()
	var night := _main.store.load_run(true)
	eq(_main.store.load_run(), free)
	await _reopen()
	eq([_main.screen.get_node("%Campaign").text, _main.screen.get_node("%Free").text],
			["Campagna · Notte 1, round 1", "Partita libera · Round 1 di 15"])
	await _continue_free()
	eq([_main.controller.state.night, _main.controller.state.phase], [0, &"prep"])
	await _reopen()
	await _continue_night()
	eq([_main.controller.state.night, _main.controller.state.phase], [1, &"prep"])
	# Ricominciare una non tocca l'altra.
	await _reopen()
	await _restart_free()
	eq(_main.store.load_run(true), night)
	await _back()
	ok(_main.screen is MenuScreen, "dalla partita libera si torna al menu")
	await _close()


## Senza chiudere l'app: due combattimenti a metà, lasciati e ripresi dal menu uno dopo l'altro.
func test_two_fights_from_the_menu() -> void:
	await _open()
	await _to_first_preparation()
	var free := await _fight_and_leave(3.0)
	var saved := _main.store.load_run()
	await _start_night()
	await _choose_card()
	var night := await _fight_and_leave(5.0)
	eq(_main.store.load_run(), saved, "la partita libera non cambia")
	ok(free > 0 and night > free, "due passi diversi: %d e %d" % [free, night])
	for i in 2:
		await _continue_free()
		eq([_main.controller.state.night, _main.controller.combat.tick], [0, free])
		await _to_menu()
		await _continue_night()
		eq([_main.controller.state.night, _main.controller.combat.tick], [1, night])
		await _to_menu()
	eq(_main.store.load_run(), saved)
	await _close()


## Dopo tante sconfitte di fila compare la scorta. Chi la accende la ritrova anche con "Riprova".
func test_aid_after_the_defeats() -> void:
	_set_enemy_health(999)
	await _open()
	await _start_night()
	for i in _aid_after():
		eq(Campaign.may_have_aid(_main.store.profile(), 1), false)
		await _play_until_end()
		ok(_main.screen is ResultScreen, "persa: niente da leggere")
		eq([_main.controller.state.phase, _main.controller.state.aid], [&"lost", false])
		eq(_says_aid(), i == _aid_after() - 1, "la riga della scorta, sconfitta %d" % (i + 1))
		if i < _aid_after() - 1:
			await _tap_on(_main.screen.get_node("%Retry"))
			ok(_main.screen is CardsScreen, "Riprova salta la storia")
			eq(_main.controller.state.night, 1, "la stessa notte")
			await _choose_card()
	await _tap_on(_main.screen.get_node("%Campaign"))
	await _tap_on(_main.screen.get_node("%Aid"))
	await _tap_on(_main.screen.get_node("%Start"))
	var plain := RunState.new_run(1, 1)
	var aid: Dictionary = Db.rules().campagna.scorta
	eq([_main.controller.state.max_hp(), _main.controller.state.oil], [plain.max_hp() + aid.salute, plain.oil + aid.olio])
	await _choose_card()
	await _play_until_end()
	eq(_says_aid(), false, "chi l'aveva già non ha bisogno di saperlo")
	await _tap_on(_main.screen.get_node("%Retry"))
	eq([_main.controller.state.night, _main.controller.state.aid], [1, true])
	# Nella partita libera la scorta non esiste, nemmeno se una notte la permette.
	await _back()
	await _back()
	await _to_first_preparation()
	await _play_until_end()
	eq([_main.controller.state.phase, _main.controller.state.night], [&"lost", 0])
	eq(_says_aid(), false, "partita libera")
	await _close()


## Perdendo una notte già vinta la pagina si apre su quella, dove c'è la scorta, e non su quella da giocare.
func test_from_a_defeat_to_that_night() -> void:
	for by_gesture: bool in [false, true]:
		# Chiudendo l'app di prova i valori tornano quelli veri.
		_set_enemy_health(999)
		_start_clean()
		await _open_with(3)
		var profile := _main.store.profile()
		_lose(profile, 1, _aid_after() - 1)
		_main.store.save_profile(profile)
		await _tap_on(_main.screen.get_node("%Campaign"))
		await _tap_on(_step(1))
		await _tap_on(_main.screen.get_node("%Start"))
		await _choose_card()
		await _play_until_end()
		eq(_says_aid(), true)
		if by_gesture:
			await _back()
		else:
			await _tap_on(_main.screen.get_node("%Campaign"))
		eq([_main.screen.night, _main.screen.get_node("%AidRow").visible], [1, true])
		# Dal menu si torna su quella da giocare.
		await _back()
		await _tap_on(_main.screen.get_node("%Campaign"))
		eq(_main.screen.night, 4)
		await _close()


func test_from_the_diary_to_the_same_night() -> void:
	for by_gesture: bool in [false, true]:
		_start_clean()
		await _open_with(4)
		await _tap_on(_main.screen.get_node("%Campaign"))
		await _tap_on(_step(2))
		await _tap_on(_main.screen.get_node("%Diary"))
		if by_gesture:
			await _back()
		else:
			await _tap_on(_main.screen.get_node("%Close"))
		eq([_main.screen is CampaignScreen, _main.screen.night], [true, 2])
		await _close()


## Il profilo non si scrive proprio alla vittoria, poi torna a scriversi: la notte non risulta vinta, e la partita
## tenuta per rifare l'ultimo round deve restare.
func test_win_not_recorded_keeps_the_run() -> void:
	_easy()
	await _open()
	await _start_night()
	await _choose_card()
	await _play_to_the_last_fight()
	var store := FullStore.new(temp_dir())
	_main.controller._store = store
	_main.store = store
	await _play_until_end()
	var left := store.load_run(true)
	eq(left.get("round"), Nights.rounds(1))
	store.full = false
	await _read_story()
	await _tap_on(_main.screen.get_node("%Next"))
	ok(_main.screen is CampaignScreen, "la seconda notte è ancora chiusa")
	eq([_main.screen.night, store.load_run(true)], [1, left])
	await _tap_on(_main.screen.get_node("%Continue"))
	await _play_until_end()
	eq(Campaign.is_won(store.profile(), 1), true)
	await _tap_on(_main.screen.get_node("%Next"))
	_check_story(2, &"prima")
	await _close()


func test_won_with_the_aid_leaves_a_mark() -> void:
	_easy()
	await _open()
	var profile := _main.store.profile()
	_lose(profile, 1, _aid_after())
	_main.store.save_profile(profile)
	await _tap_on(_main.screen.get_node("%Campaign"))
	await _tap_on(_main.screen.get_node("%Aid"))
	await _tap_on(_main.screen.get_node("%Start"))
	await _read_story()
	await _win()
	await _read_story()
	await _tap_on(_main.screen.get_node("%Campaign"))
	eq(_step(1).get_node("%Note").text, "con la scorta")
	await _tap_on(_step(1))
	eq(_main.screen.get_node("%AidRow").visible, false)
	await _tap_on(_main.screen.get_node("%Start"))
	await _win()
	ok(_main.screen is ResultScreen, "rivincendola non si rilegge")
	await _tap_on(_main.screen.get_node("%Campaign"))
	eq(_step(1).get_node("%Note").text, "")
	await _close()


## La scorta vale per la notte in cui la si accende: la prossima comincia senza.
func test_the_aid_does_not_follow() -> void:
	_easy()
	await _open()
	var profile := _main.store.profile()
	_lose(profile, 1, _aid_after())
	_main.store.save_profile(profile)
	await _tap_on(_main.screen.get_node("%Campaign"))
	await _tap_on(_main.screen.get_node("%Aid"))
	await _tap_on(_main.screen.get_node("%Start"))
	await _read_story()
	eq(_main.controller.state.aid, true)
	await _win()
	await _read_story()
	await _tap_on(_main.screen.get_node("%Next"))
	await _read_story()
	eq([_main.controller.state.night, _main.controller.state.aid], [2, false])
	await _close()


## Dopo l'ultima notte non resta nessun pulsante che non porti da qualche parte.
func test_after_the_last_night() -> void:
	_easy()
	_set_nights(6)
	var last := Nights.count()
	await _open_with(last - 1)
	await _tap_on(_main.screen.get_node("%Campaign"))
	eq(_main.screen.night, last)
	await _tap_on(_main.screen.get_node("%Start"))
	await _read_story()
	await _choose_team()
	await _win()
	_check_story(last, &"dopo")
	await _read_story()
	eq([_main.screen.get_node("%Next").visible, _main.screen.get_node("%Retry").visible], [false, false])
	await _tap_on(_main.screen.get_node("%Campaign"))
	eq(_main.screen.night, last)
	ok("Le altre notti arrivano con la prossima versione." in _texts(_main))
	await _tap_on(_main.screen.get_node("%Start"))
	ok(_main.screen is OrderScreen, "si può rigiocare")
	await _back()
	await _back()
	eq(_main.screen.get_node("%Campaign").text, "Campagna · Notte %d, round 1" % last)
	_main.store.clear_run(true)
	await _reopen()
	eq(_main.screen.get_node("%Campaign").text, "Campagna · %d notti vinte su 30" % last)
	await _close()


## La campagna intera, dall'ultima vittoria in poi: il menu lo dice, si rigioca, e perdere non cambia niente.
func test_whole_campaign() -> void:
	_easy()
	_set_nights(Nights.total())
	var last := Nights.total()
	await _open_with(last - 1)
	eq(_main.screen.get_node("%Campaign").text, "Campagna · Notte 30 di 30")
	await _tap_on(_main.screen.get_node("%Campaign"))
	eq([_main.screen.night, _main.screen.get_node("%Stair").is_over], [last, false])
	await _tap_on(_main.screen.get_node("%Start"))
	await _read_if_any(last, &"prima")
	await _choose_team()
	await _win()
	await _read_if_any(last, &"dopo")
	ok(_main.screen is ResultScreen)
	eq([_main.screen.get_node("%Next").visible, _main.screen.get_node("%Retry").visible], [false, false])
	await _tap_on(_main.screen.get_node("%Campaign"))
	_check_whole(last)
	await _tap_on(_main.screen.get_node("%Diary"))
	ok(_main.screen is DiaryScreen)
	ok(not _texts(_main).any(func(text: String) -> bool: return Db.text("diario.ignoto") in text), "il diario è intero")
	await _back()
	# Una notte qualunque da capo, lasciata a metà e poi persa.
	await _tap_on(_step(1))
	await _tap_on(_main.screen.get_node("%Start"))
	ok(_main.screen is CardsScreen, "la storia non si rilegge")
	await _back()
	_check_whole(1)
	await _back()
	eq(_main.screen.get_node("%Campaign").text, "Campagna · Notte 1, round 1")
	await _continue_night()
	Db.override("regole.faro.salute", 1)
	_set_enemy_health(999)
	await _play_until_end()
	eq(_main.controller.state.phase, &"lost")
	await _tap_on(_main.screen.get_node("%Campaign"))
	_check_whole(1)
	await _back()
	eq(_main.screen.get_node("%Campaign").text, "Campagna · 30 notti vinte su 30")
	await _reopen()
	eq(_main.screen.get_node("%Campaign").text, "Campagna · 30 notti vinte su 30")
	await _tap_on(_main.screen.get_node("%Campaign"))
	_check_whole(last)
	await _close()


## Il secondo tocco cade su un'altra schermata: non deve fare niente.
func test_double_taps_count_once() -> void:
	_easy()
	await _open()
	await _tap_twice("%Campaign")
	ok(_main.screen is CampaignScreen)
	await _tap_twice("%Start")
	_check_story(1, &"prima")
	await _tap_twice("%Skip")
	ok(_main.screen is CardsScreen)
	eq(_main.screen.get_node("%Confirm").disabled, true, "nessuna carta indicata")
	await _win()
	await _tap_twice("%Skip")
	ok(_main.screen is ResultScreen)
	await _tap_twice("%Next")
	_check_story(2, &"prima")
	await _tap_twice("%Skip")
	ok(_main.screen is OrderScreen)
	eq(_main.screen.places, [&"", &""] as Array[StringName])
	await _back()
	# Aperta la domanda, il secondo tocco non risponde.
	await _tap_twice("%Restart")
	eq([_main.screen is CampaignScreen, _main.screen.get_node("%Confirm").visible], [true, true])
	await _tap_twice("%Yes")
	ok(_main.screen is OrderScreen)
	await _close()


func test_back_gesture_everywhere() -> void:
	_easy()
	await _open()
	var quits := [0]
	_main.quit = func() -> void: quits[0] += 1
	await _tap_on(_main.screen.get_node("%Campaign"))
	await _tap_on(_main.screen.get_node("%Diary"))
	ok(_main.screen is DiaryScreen)
	_main._go_back()
	_main._go_back()
	ok(_main.screen is CampaignScreen, "due gesti di fila sono uno")
	await _ready_to_tap()
	_main._go_back()
	_main._go_back()
	eq([_main.screen is MenuScreen, quits[0]], [true, 0])
	await _ready_to_tap()
	await _tap_on(_main.screen.get_node("%Campaign"))
	await _tap_on(_main.screen.get_node("%Start"))
	_main._go_back()
	_main._go_back()
	ok(_main.screen is CardsScreen, "dalla prima pagina esce come Salta, e il secondo gesto non vale")
	await _ready_to_tap()
	await _back()
	ok(_main.screen is CampaignScreen, "dalle carte")
	await _tap_on(_main.screen.get_node("%Restart"))
	await _back()
	eq([_main.screen is CampaignScreen, _main.screen.get_node("%Confirm").visible], [true, false], "chiude la domanda")
	await _tap_on(_main.screen.get_node("%Continue"))
	await _choose_card()
	await _back()
	eq([_main.screen is Play, _main.screen.ticker.paused], [true, true])
	await _tap_on(_main.screen.get_node("%Resume"))
	await _play_until_end()
	_check_story(1, &"dopo")
	await _back()
	ok(_main.screen is ResultScreen, "dal frammento")
	await _back()
	ok(_main.screen is CampaignScreen, "dalla fine")
	await _tap_on(_main.screen.get_node("%Diary"))
	await _tap_on(_main.screen.get_node("%Close"))
	ok(_main.screen is CampaignScreen, "dal diario con il pulsante")
	await _tap_on(_main.screen.get_node("%Back"))
	ok(_main.screen is MenuScreen)
	eq(quits[0], 0)
	await _close()


## La prima volta che si entra nella campagna si legge come si gioca, poi si apre la scala.
func test_tutorial_opens_first() -> void:
	_tutorial_seen = false
	await _open()
	await _tap_on(_main.screen.get_node("%Campaign"))
	var popup: TutorialPopup = _main.screen.get_node("%Tutorial")
	eq(popup.visible, true)
	popup._process(TutorialPopup.GUARD_S)
	await _tap_on(popup.get_node("%Skip"))
	ok(_main.screen is CampaignScreen)
	await _back()
	await _tap_on(_main.screen.get_node("%Free"))
	ok(_main.screen is OrderScreen, "una volta basta per tutte e due le modalità")
	await _close()


## Ogni notte si apre dalla pagina, con la storia e la squadra giuste, e nessun testo dice ciò che non deve.
func test_every_night_starts() -> void:
	for night in range(1, Nights.count() + 1):
		_start_clean()
		await _open_with(night - 1)
		await _tap_on(_main.screen.get_node("%Campaign"))
		await _tap_on(_main.screen.get_node("%Start"))
		_check_story(night, &"prima")
		await _read_story()
		eq(_main.controller.state.night, night)
		ok(_main.screen is OrderScreen if Nights.teams(night).size() > 1 else _main.screen is CardsScreen, "notte %d" % night)
		await _close()


func test_unreadable_night() -> void:
	var file := FileAccess.open(temp_dir().path_join(SaveStore.NIGHT_FILE), FileAccess.WRITE)
	file.store_string("non è una notte")
	file.close()
	await _open()
	eq(_main.screen.get_node("%Notice").visible, false, "la partita libera non c'entra")
	await _tap_on(_main.screen.get_node("%Campaign"))
	ok(Db.text("campagna.illeggibile") in _texts(_main))
	await _tap_on(_main.screen.get_node("%Start"))
	ok(_main.screen is StoryScreen, "senza chiedere conferma")
	await _close()


## Se il profilo non si può scrivere, il frammento non deve chiudere la strada alla pagina.
func test_full_disk_does_not_trap() -> void:
	await _open_with(1)
	var profile := _main.store.profile()
	profile.campagna.lette = {}
	_main.store.save_profile(profile)
	_main.store = FullStore.new(temp_dir())
	await _tap_on(_main.screen.get_node("%Campaign"))
	_check_story(1, &"dopo")
	await _read_story()
	ok(_main.screen is CampaignScreen)
	await _close()


func test_story_follows_fewer_flashes() -> void:
	await _open()
	await _tap_on(_main.screen.get_node("%Settings"))
	await _tap_on(_main.screen.get_node("%Flashes"))
	await _back()
	await _tap_on(_main.screen.get_node("%Campaign"))
	await _tap_on(_main.screen.get_node("%Start"))
	eq(_main.screen.fewer_flashes, true)
	await _close()


## La pagina di chi ha vinto tutto, aperta su `night`.
func _check_whole(night: int) -> void:
	ok(_main.screen is CampaignScreen)
	eq([_main.screen.night, _main.screen.get_node("%Stair").is_over, _main.screen.get_node("%News").visible], [night, true, false])


## Le notti copiate da _set_nights() non hanno una storia.
func _read_if_any(night: int, part: StringName) -> void:
	if not Story.pages(night, part).is_empty():
		_check_story(night, part)
		await _read_story()


## Vero se la schermata di fine dice che adesso c'è la scorta.
func _says_aid() -> bool:
	return Db.text("fine.scorta") in _texts(_main)


## I nemici cadono subito e il faro regge.
func _easy() -> void:
	_set_enemy_health(1)
	Db.override("regole.faro.salute", 300)


## Una cartella di salvataggi vuota, per provare più volte nello stesso test.
func _start_clean() -> void:
	for file in DirAccess.get_files_at(temp_dir()):
		DirAccess.remove_absolute(temp_dir().path_join(file))


func _start_night() -> void:
	await _tap_on(_main.screen.get_node("%Campaign"))
	await _tap_on(_main.screen.get_node("%Start"))
	await _read_story()


func _continue_night() -> void:
	await _tap_on(_main.screen.get_node("%Campaign"))
	await _tap_on(_main.screen.get_node("%Continue"))


func _reopen_and_continue_night() -> void:
	await _reopen()
	await _continue_night()


func _check_story(night: int, part: StringName) -> void:
	ok(_main.screen is StoryScreen and _main.screen.night == night and _main.screen.part == part,
			"notte %d, %s: si legge" % [night, part])


## Un tocco per pagina, fino in fondo.
func _read_story() -> void:
	var story := _main.screen
	for i in Story.pages(story.night, story.part).size():
		await _tap_on(story.get_node("%Tap"))
	ok(_main.screen != story, "letta fino in fondo")


func _choose_team() -> void:
	for id: StringName in Nights.teams(_main.controller.state.night)[0]:
		await _tap_on(_main.screen.tiles[id])
	await _tap_on(_main.screen.get_node("%Confirm"))


func _win() -> void:
	if _main.screen is CardsScreen:
		await _choose_card()
	await _play_until_end()
	eq(_main.controller.state.phase, &"won")


## Gioca fino a quando l'ultimo round è cominciato.
func _play_to_the_last_fight() -> void:
	for i in 20000:
		var state := _main.controller.state
		if state.round == state.total_rounds() and state.phase == &"combat":
			_main.controller.save_fight()
			return
		if _main.screen is CardsScreen:
			await _ready_to_tap()
			await _choose_card()
		_main.screen.set_process(false)
		if _main.screen.get_node("%Offer").visible:
			await _ready_to_tap()
			await _choose_artifact()
		_ignite()
		_run_play(Ticker.MAX_DELTA_S)


## Combatte per un po' e torna al menu. Restituisce il passo raggiunto.
func _fight_and_leave(seconds: float) -> int:
	_ignite()
	_run_play(seconds)
	await _to_menu()
	return _main.controller.combat.tick


## Dalla partita, passando per la pausa.
func _to_menu() -> void:
	if not _main.screen.ticker.paused:
		await _tap_on(_main.screen.get_node("%PauseButton"))
	await _tap_on(_main.screen.get_node("%Menu"))
	ok(_main.screen is MenuScreen)


func _tap_twice(button: String) -> void:
	var at: Vector2 = _main.screen.get_node(button).get_global_rect().get_center()
	_tap(at)
	await _settle()
	_tap(at)
	await _ready_to_tap()
