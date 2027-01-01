extends FlowCase
## Suoni e vibrazione nell'app intera: ogni momento ha il suo, una volta sola.

const EVENT_SOUNDS := {
	&"fossa": &"fossa", &"tower_hit": &"faro_colpito", &"die": &"morte", &"explosion": &"esplosione", &"tide": &"marea",
}
const FULL := {volume = 0.8, vibration = true, fewer_flashes = false}


## Annota ciò che parte davvero. Il tempo della vibrazione lo dà la prova.
class SpySfx extends Sfx:
	var started: Array[StringName] = []
	var vibrations := 0
	## Gli eventi ricevuti, con il tipo di chi compare.
	var heard: Array[Dictionary] = []
	var calls := 0

	func _init() -> void:
		vibrate = func(_ms: int) -> void: vibrations += 1

	func play(id: StringName, pan := 0.0, db := 0.0, pitch := 1.0) -> void:
		var before := _last_order
		super(id, pan, db)
		if _last_order > before:
			started.append(id)

	func react(events: Array[Dictionary], combat: Combat) -> void:
		calls += 1
		heard.append_array(events)
		super(events, combat)

	## I suoni partiti dall'ultima volta. Li ferma anche: le prove corrono più del tempo vero.
	func take() -> Array[StringName]:
		var result := started
		started = []
		heard = []
		stop_effects()
		return result

	func has_sea() -> bool:
		return _ambience.all(func(player: AudioStreamPlayer) -> bool: return player.playing)


var _spy: SpySfx


func _make_sfx() -> Sfx:
	_spy = SpySfx.new()
	return _spy


## Dal menu alla preparazione, comprando dalle due pagine, fino al round dopo.
func test_each_moment_sounds_once() -> void:
	await _open()
	ok(_spy.has_sea(), "mare e vento dal menu")
	await _tap_on(_main.screen.get_node("%Free"))
	await _choose_order()
	eq(_spy.take(), [], "menu e ordine tacciono")
	await _tap_on(_main.screen.get_node("%Redraw"))
	eq(_spy.take(), [&"carta"], "le carte cambiate")
	await _tap_on(_main.screen.entries.values()[0].get_node("%Tap"))
	eq(_spy.take(), [], "la carta è solo indicata")
	await _tap_on(_main.screen.get_node("%Confirm"))
	eq(_spy.take(), [&"carta"])
	var play: Play = _main.screen
	var panel: ControlPanel = play.get_node("%Panel")
	for fighting: bool in [false, true]:
		await _tap_on(panel.get_node("%TowerTab"))
		if fighting:
			await _tap_on(panel.get_node("%Ignite"))
			eq(_spy.take(), [&"campana"])
		_main.controller.state.oil = 500
		_main.controller.state.eyes = 500
		_main.controller.changed.emit()
		await _tap_on(panel.buttons[&"mura"])
		eq(_spy.take(), [&"acquisto"], "faro, in combattimento: %s" % fighting)
		play._buy(&"mura", 0)
		eq(_spy.take(), [], "un acquisto rifiutato tace")
		await _tap_on(panel.get_node("%HeroTab"))
		await _tap_on(panel.hero_buttons[0])
		eq(_spy.take(), [&"acquisto"], "eroe, in combattimento: %s" % fighting)
	_end_fight(true)
	eq(_spy.take(), [], "un round vinto non ha un suono suo")
	_run_play(Play.END_S + 0.3)
	eq(_spy.take(), [])
	eq(_main.controller.state.round, 2)
	await _tap_on(panel.get_node("%Ignite"))
	eq(_spy.take(), [&"campana"])
	ok(_spy.has_sea())
	await _close()


func test_end_of_the_run() -> void:
	for won: bool in [true, false]:
		await _open()
		await _to_first_preparation()
		_ignite()
		_run_play(Play.START_S + 0.3)
		_spy.take()
		_main.controller.state.round = 15
		_end_fight(won)
		var sound := &"vittoria" if won else &"sconfitta"
		eq(_spy.started, [sound])
		_run_play(Play.ending_s(Ending.Kind.DAWN) + 0.3)
		ok(_main.screen is ResultScreen)
		eq(_spy.started, [sound], "una volta sola")
		eq(_spy.voices_of(sound).size(), 1, "cambiando schermata continua")
		await _ready_to_tap()
		await _tap_on(_main.screen.get_node("%Menu"))
		ok(_spy.has_sea())
		await _close()


## A ogni fotogramma di un combattimento vero parte ciò che è successo, e nient'altro.
func test_every_event_of_a_fight() -> void:
	# Le passive trattengono i nemici: la marea arriva dopo che qualcuno ha colpito il faro.
	Db.override("regole.marea.inizio_s", 20)
	_set_enemy_health(240)
	await _open()
	await _tap_on(_main.screen.get_node("%Free"))
	for id: StringName in [&"becchino", &"veggente", &"guardiano"]:
		await _tap_on(_main.screen.tiles[id])
	await _tap_on(_main.screen.get_node("%Confirm"))
	await _choose_card()
	_main.controller.state.cards.append(&"epitaffio")
	_ignite()
	_spy.take()
	_spy.set_process(false)
	var play: Play = _main.screen
	play.get_node("%Speed2").pressed.emit()
	_run_play(Play.START_S)
	var totals := {}
	var hits := 0
	for i in 4000:
		if play._moment != Play.Moment.FIGHT:
			break
		var calls := _spy.calls
		play.advance(FRAME_S)
		_spy.advance(1.0)
		eq(_spy.calls, calls + 1, "anche senza eventi")
		var expected := _expected_sounds(_spy.heard)
		hits += int(&"faro_colpito" in expected)
		var started := _spy.take()
		for id in started:
			totals[id] = totals.get(id, 0) + 1
		if play._moment == Play.Moment.END:
			started.erase(&"sconfitta")
		started.sort()
		expected.sort()
		eq(started, expected, "fotogramma %d" % i)
	eq(play._moment, Play.Moment.END)
	for id: StringName in [&"colpo_becchino", &"fossa", &"faro_colpito", &"morte", &"esplosione", &"marea"]:
		ok(totals.get(id, 0) > 0, "%s: %s" % [id, totals])
	eq(totals[&"marea"], 1)
	eq(_spy.vibrations, hits, "una vibrazione per ogni volta che il faro è colpito")
	await _close()


## Alla riapertura il tratto già giocato si rifà di nascosto: non si sente e non si vibra.
func test_resuming_is_silent() -> void:
	_set_enemy_health(999)
	await _open()
	await _to_first_preparation()
	_ignite()
	for i in 200:
		if _spy.vibrations == 0:
			_run_play(Ticker.MAX_DELTA_S)
	eq(_spy.vibrations, 1)
	await _tap_on(_main.screen.get_node("%PauseButton"))
	await _reopen_and_continue()
	ok(_main.controller.combat.tick > 100 and not _main.controller.combat.enemies.is_empty())
	eq(_spy.started, [&"campana"], "solo l'annuncio del round")
	eq(_spy.vibrations, 0)
	_spy.take()
	var there := _main.controller.combat.enemies.map(func(e: Enemy) -> int: return e.uid)
	for i in 100:
		if _spy.calls == 0:
			_main.screen.advance(FRAME_S)
	eq(_spy.heard.filter(func(event: Dictionary) -> bool: return event.type == &"spawn" and event.uid in there), [],
			"chi era già in campo non si annuncia di nuovo")
	eq(_spy.vibrations, 0, "i colpi già presi non si sentono di nuovo")
	var expected := _expected_sounds(_spy.heard)
	eq(_spy.take(), expected)
	await _close()


func test_pause_and_leaving() -> void:
	await _open()
	await _to_first_preparation()
	_ignite()
	_run_play(Play.START_S + 0.3)
	_spy.play(&"sconfitta")
	await _tap_on(_main.screen.get_node("%PauseButton"))
	eq([_spy.paused, _spy.has_sea()], [true, false])
	await _tap_on(_main.screen.get_node("%Resume"))
	eq([_spy.paused, _spy.has_sea()], [false, true])
	eq(_spy.voices_of(&"sconfitta").size(), 1, "riprende da dov'era")
	await _back()
	eq(_spy.paused, true, "anche con il gesto indietro")
	await _tap_on(_main.screen.get_node("%Menu"))
	eq([_spy.paused, _spy.has_sea()], [false, true], "nel menu si sente il mare")
	eq(_spy.voices_of(&"sconfitta").size(), 0, "della partita lasciata non resta nulla")
	await _close()


## Dalla pausa le Impostazioni riaccendono il sottofondo (in partita è la musica), così il volume ha un riscontro.
func test_settings_from_pause_play_the_sea() -> void:
	await _open()
	await _to_first_preparation()
	_ignite()
	_run_play(Play.START_S + 0.3)
	_spy.play(&"sconfitta")
	await _tap_on(_main.screen.get_node("%PauseButton"))
	await _tap_on(_main.screen.get_node("%Settings"))
	eq([_spy.paused, _spy.has_sea()], [false, true])
	eq(_spy.voices_of(&"sconfitta").size(), 0, "solo il mare")
	# La partita coperta riceve anche lei la notifica: non deve zittire il mare.
	for pair: Array in [[Node.NOTIFICATION_APPLICATION_PAUSED, Node.NOTIFICATION_APPLICATION_RESUMED],
			[Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_FOCUS_IN]]:
		_viewport.propagate_notification(pair[0])
		eq(_spy.has_sea(), false, "app in secondo piano")
		_viewport.propagate_notification(pair[1])
		eq(_spy.has_sea(), true, "di nuovo davanti")
	await _back()
	ok(_main.screen is Play)
	eq([_spy.paused, _spy.has_sea()], [true, false], "di nuovo in pausa")
	await _tap_on(_main.screen.get_node("%Settings"))
	await _tap_on(_main.screen.get_node("%Close"))
	eq([_spy.paused, _spy.has_sea()], [true, false])
	await _tap_on(_main.screen.get_node("%Resume"))
	eq(_spy.has_sea(), true)
	await _close()


## Tornando all'app la partita resta in pausa e zitta; il menu invece si sente di nuovo.
func test_background() -> void:
	await _open()
	for in_play: bool in [false, true]:
		if in_play:
			await _to_first_preparation()
			_ignite()
			_run_play(Play.START_S + 0.3)
		_viewport.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		eq(_spy.has_sea(), false)
		_viewport.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		eq(_spy.has_sea(), not in_play)
	eq(_main.screen.ticker.paused, true)
	await _ready_to_tap()
	await _tap_on(_main.screen.get_node("%Resume"))
	eq(_spy.has_sea(), true)
	await _close()


## L'interruttore vale subito, e anche dopo aver riaperto l'app.
func test_vibration_setting() -> void:
	var hit: Array[Dictionary] = [{type = &"tower_hit", uid = 1, amount = 6}]
	await _open()
	var combat := Play.debug_controller(1)
	combat.ignite()
	_spy.react(hit, combat.combat)
	eq(_spy.vibrations, 1)
	await _tap_on(_main.screen.get_node("%Settings"))
	await _tap_on(_main.screen.get_node("%Vibration"))
	_spy.advance(1.0)
	_spy.react(hit, combat.combat)
	eq(_spy.vibrations, 1, "spenta")
	await _reopen()
	_spy.react(hit, combat.combat)
	eq(_spy.vibrations, 0, "spenta anche dopo")
	await _close()


## A volume zero non esce nulla, nemmeno in partita.
func test_volume_zero() -> void:
	await _open()
	await _to_first_preparation()
	_main._change_settings(FULL.merged({volume = 0.0}, true))
	_ignite()
	eq(_spy.voices_of(&"campana").size(), 1)
	var silent := await _highest_peak()
	ok(silent < -100.0, "a zero %.1f dB" % silent)
	_main._change_settings(FULL)
	var loud := await _highest_peak()
	ok(loud > -60.0, "a volume pieno %.1f dB" % loud)
	await _close()


## La schermata di gioco si può avviare anche da sola, senza suoni.
func test_play_alone_is_fine() -> void:
	var controller := Play.debug_controller(1)
	var play: Play = load("res://ui/play.tscn").instantiate()
	play.controller = controller
	await _open_alone(play)
	play.set_process(false)
	play._buy(&"mura", 0)
	play._ignite()
	play.advance(Play.START_S)
	play.advance(FRAME_S)
	play.pause()
	play._resume()
	controller.combat.finished = true
	play.advance(FRAME_S)
	eq(controller.state.phase, &"lost")
	_viewport.free()


## Cosa si deve sentire per questi eventi, senza ripetizioni.
func _expected_sounds(events: Array[Dictionary]) -> Array[StringName]:
	var result: Array[StringName] = []
	var exploding := false
	for event in events:
		var id: StringName = EVENT_SOUNDS.get(event.type, &"")
		match event.type:
			&"spawn":
				id = "verso_" + event.enemy.kind
			&"hit" when not exploding:
				id = "colpo_" + event.source
			&"explosion":
				exploding = true
			&"die":
				exploding = false
		if id != &"" and id not in result:
			result.append(id)
	return result


func _end_fight(won: bool) -> void:
	_run_play(Play.START_S + 0.3)
	_spy.take()
	_main.controller.combat.finished = true
	_main.controller.combat.won = won
	_main.screen.advance(FRAME_S)


func _highest_peak() -> float:
	var tree: SceneTree = Engine.get_main_loop()
	# Si scarta ciò che era già in coda.
	await tree.create_timer(0.15).timeout
	var highest := -200.0
	var until := Time.get_ticks_msec() + 300
	while Time.get_ticks_msec() < until:
		await tree.process_frame
		highest = maxf(highest, AudioServer.get_bus_peak_volume_left_db(0, 0))
	return highest
