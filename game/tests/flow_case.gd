class_name FlowCase
extends UiCase
## Base dei test che guidano l'app intera con tocchi veri.

const ORDER: Array[StringName] = [&"guardiano", &"becchino", &"veggente"]
const PHONE := Vector2i(360, 808)

var _main: Main
## La tela su cui si apre il gioco.
var _canvas := PHONE
## Che giorno e che ora sono per l'app, e il numero che le esce a caso: a 1 nel menu non succede niente.
var now := {month = 6, day = 15, hour = 20}
var luck := 1.0
## Gli indirizzi chiesti e quelli aperti nel browser: nelle prove niente esce davvero dal computer.
var _asked: Array[String] = []
var _browsed: Array[String] = []
## Falso per provare il tutorial: altrimenti si comincia subito.
var _tutorial_seen := true
## I nomi delle creature che non si devono ancora leggere si cercano a ogni schermata.
var _seen_screens: Dictionary[String, bool] = {}
## Vero per aprire sempre la prima nave, falso per non aprirne mai. E i round in cui si è passati di lì.
var _opens_ships := false
var _ships_seen: Array[int] = []


func _set_enemy_health(amount: int) -> void:
	for kind in Db.ids(&"nemici"):
		Db.override("nemici.%s.salute" % kind, amount)
	for kind in Db.ids(&"boss"):
		Db.override("boss.%s.salute" % kind, amount)


## L'app appena avviata, con i salvataggi in una cartella di prova.
func _open() -> void:
	# Main prende il seme della partita da randi().
	seed(7)
	_open_viewport(_canvas)
	_main = load("res://ui/main.tscn").instantiate()
	_main.store = SaveStore.new(temp_dir())
	if _tutorial_seen:
		_mark_tutorial(_main.store, true)
	_main.sfx = _make_sfx()
	_main.updates = _make_updates()
	_main.now = func() -> Dictionary: return now
	_main.luck = func() -> float: return luck
	_viewport.add_child(_main)
	await _ready_to_tap()


func _make_updates() -> UpdateChecker:
	var updates := UpdateChecker.new()
	updates.fetch = func(url: String) -> void: _asked.append(url)
	updates.open = func(url: String) -> void: _browsed.append(url)
	return updates


func _mark_tutorial(store: SaveStore, seen: bool) -> void:
	var profile := store.profile()
	profile.tutorial_seen = seen
	store.save_profile(profile)


## Chi suona al posto di quello vero. Con null, Main crea il suo.
func _make_sfx() -> Sfx:
	return null


func _close() -> void:
	await _free_app()
	Db.reset()
	AudioServer.set_bus_volume_db(0, 0.0)
	AudioServer.set_bus_mute(0, false)


## Chiude l'app senza preavviso e la riapre.
func _reopen() -> void:
	await _free_app()
	await _open()


## Il motore lascia le voci fermate solo ai giri audio dopo: chi uscisse prima le perderebbe, con i loro suoni.
func _free_app() -> void:
	var sounds: Array[WeakRef] = []
	for player: AudioStreamPlayer in _viewport.find_children("*", "AudioStreamPlayer", true, false):
		if player.stream != null:
			sounds.append(weakref(player.stream))
	_viewport.free()
	var is_held := func(sound: WeakRef) -> bool: return sound.get_ref() != null
	var until := Time.get_ticks_msec() + 5000
	while sounds.any(is_held) and Time.get_ticks_msec() < until:
		await (Engine.get_main_loop() as SceneTree).process_frame
	ok(not sounds.any(is_held), "chiusa l'app, nessun suono resta in uso")


func _reopen_and_continue() -> void:
	await _reopen()
	await _continue_free()


## Dal menu, riprende la partita libera in corso.
func _continue_free() -> void:
	await _tap_on(_main.screen.get_node("%Free"))
	await _tap_on(_main.screen.get_node("%Continue"))


## Dal menu, ne comincia una da capo al posto di quella in corso.
func _restart_free() -> void:
	await _tap_on(_main.screen.get_node("%Free"))
	await _tap_on(_main.screen.get_node("%New"))


## Vero se il menu propone di continuare una partita libera.
func _has_free_run() -> bool:
	return _main.screen.get_node("%Free").text != Db.text("menu.libera")


func _open_alone(screen: Control, canvas := PHONE) -> void:
	_open_viewport(canvas)
	_viewport.add_child(screen)
	await _settle()
	if screen is ResultScreen:
		_reveal(screen)


## Prima del resoconto c'è la scena, e finché non si vede tutto non si tocca niente: qui si va subito in fondo.
func _reveal(screen: ResultScreen) -> void:
	screen.skip()
	screen.advance(ResultScreen.GUARD_S)


## Aspetta la disposizione e la fine del riparo dai doppi tocchi, poi controlla i testi.
func _ready_to_tap() -> void:
	await _settle()
	_main._process(Main.GUARD_S)
	if _main.screen is Play:
		_main.screen.set_process(false)
		if not _main.screen.ticker.paused:
			_main.screen.advance(Play.GUARD_S)
	elif _main.screen is StoryScreen:
		_main.screen._process(StoryScreen.GUARD_S)
	elif _main.screen is CreditsScreen:
		_main.screen.set_process(false)
		_main.screen.advance(CreditsScreen.GUARD_S)
	elif _main.screen is ResultScreen:
		_reveal(_main.screen)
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
	await _tap_on(_main.screen.get_node("%Free"))
	await _choose_order()
	await _choose_card()


func _choose_order() -> void:
	for id in ORDER:
		await _tap_on(_main.screen.tiles[id])
	await _tap_on(_main.screen.get_node("%Confirm"))


func _choose_card() -> void:
	await _tap_on(_main.screen.entries.values()[0].get_node("%Tap"))
	await _tap_on(_main.screen.get_node("%Confirm"))


## Dalle navi al faro.
func _choose_ship() -> void:
	if not _opens_ships:
		await _tap_on(_main.screen.get_node("%None"))
		return
	_tap(_main.screen.pictures[0].get_global_rect().get_center())
	await _settle()
	await _tap_on(_main.screen.get_node("%Open"))
	_main.screen.advance(ShipsScreen.TOLD_AT_S + ShipsScreen.TOLD_S)
	await _tap_on(_main.screen.get_node("%Open"))


## Prende il primo degli artefatti offerti.
func _choose_artifact() -> void:
	var offer: ArtifactOffer = _main.screen.get_node("%Offer")
	await _tap_on(offer.entries.values()[0].get_node("%Tap"))
	await _tap_on(offer.get_node("%Confirm"))


func _ignite() -> void:
	var button: Button = _main.screen.get_node("%Panel").get_node("%Ignite")
	if button.is_visible_in_tree():
		button.pressed.emit()


func _buy_everything() -> void:
	var panel: ControlPanel = _main.screen.get_node("%Panel")
	for button: Button in panel.buttons.values() + panel.hero_buttons:
		if panel.is_visible_in_tree() and not button.disabled:
			button.pressed.emit()


func _run_play(seconds: float) -> void:
	for i in ceili(seconds / Ticker.MAX_DELTA_S):
		if not _main.screen is Play:
			return
		(_main.screen as Play).advance(Ticker.MAX_DELTA_S)


## Gioca fino all'ultima schermata, controllando i testi a ogni passo. Una notte vinta si ferma alla sua storia, l'ultima già
## letta ai titoli di coda.
func _play_until_end(shopping := false) -> void:
	for i in 20000:
		if _main.screen is ResultScreen or _main.screen is StoryScreen or _main.screen is CreditsScreen:
			break
		if _main.screen is CardsScreen:
			await _ready_to_tap()
			await _choose_card()
		if _main.screen is ShipsScreen:
			await _ready_to_tap()
			_check_texts()
			_ships_seen.append(_main.controller.state.round)
			await _choose_ship()
		if not _main.screen is Play:
			ok(false, "la partita si ferma su %s" % _main.screen.name)
			return
		_main.screen.set_process(false)
		if _main.screen.get_node("%Offer").visible:
			await _ready_to_tap()
			await _choose_artifact()
			# Dopo l'artefatto possono esserci le navi.
			continue
		if shopping:
			_buy_everything()
		_ignite()
		_run_play(Ticker.MAX_DELTA_S)
		_check_texts()
	await _ready_to_tap()


## In nessun testo, nemmeno nascosto, c'è un numero oltre 999 o il nome di una creatura non ancora
## svelata. Dopo la sconfitta si legge chi ha colpito il faro: il round è finito. Con `_hide_texts` i messaggi non
## dicono cosa c'è scritto.
func _check_texts() -> void:
	_seen_screens[String(_main.screen.name)] = true
	var bestiary: Dictionary = _main.store.profile().bestiary
	var hidden: Array[String] = []
	if not _main.screen is ResultScreen:
		for kind in Bestiary.ids():
			if Bestiary.level(bestiary, kind) == Bestiary.UNKNOWN:
				hidden.append(Db.text(Db.creature_path(kind) + ".nome").to_lower())
	var number := RegEx.create_from_string("[0-9]{4,}")
	for node in _main.find_children("*", "Control", true, false):
		if not (node is Label or node is Button):
			continue
		var written: String = node.name if _hide_texts else node.text
		if number.search(node.text) != null:
			ok(false, "%s: numero troppo grande: %s" % [_main.screen.name, written])
		for name in hidden:
			if name in node.text.to_lower():
				ok(false, "%s: si legge già %s: %s" % [_main.screen.name, name, written])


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
