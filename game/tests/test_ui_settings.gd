extends FlowCase
## Le impostazioni e il gesto "indietro".


## Conta le scritture del profilo.
class CountingStore extends SaveStore:
	var writes := 0

	func save_profile(d: Dictionary) -> bool:
		writes += 1
		return super(d)


func test_settings_are_saved() -> void:
	await _open()
	await _tap_on(_main.screen.get_node("%Settings"))
	var profile := _main.store.profile()
	profile.bestiary = {&"naufrago": {seen = 1, kills = 0, read = 0}}
	_main.store.save_profile(profile)
	_main.screen.get_node("%Volume").value = 30.0
	await _tap_on(_main.screen.get_node("%Vibration"))
	await _tap_on(_main.screen.get_node("%Flashes"))
	await _reopen()
	eq(_main.settings, {volume = 0.3, vibration = false, fewer_flashes = true})
	eq(_main.store.profile().bestiary.keys(), [&"naufrago"], "il bestiario resta")
	near(AudioServer.get_bus_volume_linear(0), 0.3, 0.001)
	await _tap_on(_main.screen.get_node("%Settings"))
	var texts := _texts(_main)
	ok("Volume 30%" in texts, str(texts))
	eq([_main.screen.get_node("%Vibration").text, _main.screen.get_node("%Flashes").text], ["No", "Sì"])
	_main.screen.get_node("%Volume").value = 0.0
	eq(AudioServer.is_bus_mute(0), true)
	_main.screen.get_node("%Volume").value = 80.0
	eq(AudioServer.is_bus_mute(0), false)
	await _close()


## Trascinando il volume si sente subito, ma il profilo si scrive una volta sola, alla fine.
func test_volume_is_saved_when_released() -> void:
	await _open()
	var store := CountingStore.new(temp_dir())
	_main.store = store
	await _tap_on(_main.screen.get_node("%Settings"))
	var slider: Slider = _main.screen.get_node("%Volume")
	var rect := slider.get_global_rect()
	_touch(rect.get_center(), true)
	for i in 20:
		_move(rect.get_center() - Vector2(i * rect.size.x / 40.0, 0.0))
	ok(slider.value < 20.0, "il cursore segue il dito: %s" % slider.value)
	near(AudioServer.get_bus_volume_linear(0), slider.value / 100.0, 0.001, "si sente subito")
	eq(store.writes, 0, "durante il trascinamento non si scrive")
	_touch(rect.position + Vector2(0.0, rect.size.y / 2.0), false)
	eq(store.writes, 1, "al rilascio")
	near(store.profile().settings.volume, slider.value / 100.0)
	# Il dito è ancora giù quando l'app va in pausa o la schermata si chiude.
	slider.value = 50.0
	eq(store.writes, 1)
	_viewport.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	eq(store.writes, 2, "in pausa")
	near(store.profile().settings.volume, 0.5)
	_viewport.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	eq(store.writes, 2, "niente di nuovo da scrivere")
	slider.value = 70.0
	await _back()
	eq(store.writes, 3, "all'uscita")
	near(store.profile().settings.volume, 0.7)
	await _tap_on(_main.screen.get_node("%Settings"))
	await _tap_on(_main.screen.get_node("%Close"))
	eq(store.writes, 3)
	await _close()


func test_strange_settings_are_ignored() -> void:
	eq(SettingsScreen.read({}), SettingsScreen.DEFAULTS)
	eq(SettingsScreen.read({volume = "alto", vibration = 1, altro = 3}), SettingsScreen.DEFAULTS)
	eq(SettingsScreen.read({volume = NAN}), SettingsScreen.DEFAULTS)
	eq(SettingsScreen.read({volume = 7.0}).volume, 1.0)


## Anche il mare del menu va più piano, appena si torna dalle impostazioni e quando si riapre l'app.
func test_fewer_flashes_in_the_menu() -> void:
	await _open()
	eq(_main.screen.get_node("Arena").gentle, false)
	await _tap_on(_main.screen.get_node("%Settings"))
	await _tap_on(_main.screen.get_node("%Flashes"))
	await _back()
	ok(_main.screen is MenuScreen)
	eq(_main.screen.get_node("Arena").gentle, true)
	await _reopen()
	eq(_main.screen.get_node("Arena").gentle, true, "alla riapertura")
	await _close()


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
	await _close()


## Un gesto cominciato sul logo può finire quando il menu è appena comparso.
func test_back_does_not_quit_a_menu_just_opened() -> void:
	await _open()
	var quits := [0]
	_main.quit = func() -> void: quits[0] += 1
	_main.show_menu()
	_main._go_back()
	eq(quits[0], 0)
	await _ready_to_tap()
	await _back()
	eq(quits[0], 1)
	await _close()


func test_back_gesture() -> void:
	await _open()
	var quits := [0]
	_main.quit = func() -> void: quits[0] += 1
	for button: String in ["%Bestiary", "%Settings"]:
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
	await _close()
