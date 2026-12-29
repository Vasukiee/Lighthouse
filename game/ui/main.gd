class_name Main
extends Control
## La scena principale: passa da una schermata all'altra e tiene partita, salvataggi e impostazioni.

## Cambiata schermata, per un attimo non si tocca nulla: sotto il dito c'è un altro pulsante.
const GUARD_S := 0.35
const MENU: PackedScene = preload("res://ui/menu.tscn")
const ORDER: PackedScene = preload("res://ui/order.tscn")
const CARDS: PackedScene = preload("res://ui/cards.tscn")
const PLAY: PackedScene = preload("res://ui/play.tscn")
const RESULT: PackedScene = preload("res://ui/result.tscn")
const BESTIARY: PackedScene = preload("res://ui/bestiary.tscn")
const ACHIEVEMENTS: PackedScene = preload("res://ui/achievements.tscn")
const SETTINGS: PackedScene = preload("res://ui/settings.tscn")

## Dove si salva. Le prove ne impostano uno loro prima di aggiungere la scena.
var store: SaveStore
## Suoni e vibrazione di tutta l'app: qui, perché cambiando schermata non si interrompano.
## Le prove possono metterne uno loro prima di aggiungere la scena.
var sfx: Sfx
var controller: RunController
var settings: Dictionary
## La schermata che si vede.
var screen: Control
## Cosa fa il gesto "indietro" nel menu.
var quit := func() -> void: get_tree().quit()

## La partita in pausa sotto le impostazioni, null se non ci sono sopra.
var _covered: Play
## La velocità scelta resta anche cambiando schermata.
var _speed := 1
## Gli avvisi che la schermata di gioco non ha fatto in tempo a mostrare: li mostra la prossima.
var _notices: Array[StringName] = []
var _guard_left := 0.0
## Vero se le impostazioni in uso non sono ancora nel profilo.
var _settings_unsaved := false


func _ready() -> void:
	if store == null:
		store = SaveStore.new()
	controller = RunController.new(store)
	if sfx == null:
		sfx = Sfx.new()
	add_child(sfx)
	_award_past()
	settings = SettingsScreen.read(store.profile().settings)
	_apply_settings()
	sfx.start_ambience()
	get_viewport().size_changed.connect(_update_safe_margins)
	_update_safe_margins()
	show_menu()


func _process(delta: float) -> void:
	_guard_left -= delta
	%Guard.visible = _guard_left > 0.0


func _notification(what: int) -> void:
	# Mentre la notifica gira tra i nodi non se ne possono aggiungere o togliere.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		_go_back.call_deferred()
	elif what == NOTIFICATION_APPLICATION_PAUSED and is_node_ready():
		_save_settings()


func show_menu() -> void:
	var menu: MenuScreen = MENU.instantiate()
	menu.run = store.load_run()
	menu.unreadable = not store.last_error.is_empty()
	menu.outdated = store.run_outdated
	menu.discovered = Bestiary.discovered_count(store.profile().bestiary)
	menu.achieved = Achievements.done_count(store.profile())
	menu.tutorial_seen = store.profile().tutorial_seen
	menu.fewer_flashes = settings.fewer_flashes
	menu.tutorial_closed.connect(_leave_tutorial)
	menu.continue_requested.connect(_continue)
	menu.new_requested.connect(_start)
	menu.bestiary_requested.connect(_show_bestiary)
	menu.achievements_requested.connect(_show_achievements)
	menu.settings_requested.connect(_show_settings)
	_show(menu)


## Mostra la schermata della fase in cui è la partita.
func show_phase() -> void:
	match controller.state.phase:
		&"order":
			var order: OrderScreen = ORDER.instantiate()
			order.state = controller.state
			order.chosen.connect(func(ids: Array[StringName]) -> void:
				if controller.choose_order(ids):
					show_phase())
			_show(order)
		&"card":
			var cards: CardsScreen = CARDS.instantiate()
			cards.state = controller.state
			cards.chosen.connect(func(id: StringName) -> void:
				if controller.choose_card(id):
					sfx.play(&"carta")
					show_phase())
			_show(cards)
		&"prep", &"combat":
			var play: Play = PLAY.instantiate()
			play.controller = controller
			play.sfx = sfx
			play.ticker.speed = _speed
			play.left.connect(func(_phase: StringName) -> void: show_phase())
			play.menu_requested.connect(_leave_play)
			play.settings_requested.connect(_show_settings)
			_show(play)
			play.arena.gentle = settings.fewer_flashes
			play.notice.waiting.assign(_notices)
			_notices.clear()
		&"won", &"lost":
			var result: ResultScreen = RESULT.instantiate()
			result.state = controller.state
			result.discoveries = Bestiary.discoveries(store.profile(), controller.state.seed, controller.state.night != 0)
			result.achievements = Achievements.of_run(store.profile(), controller.state.seed)
			result.retry_requested.connect(_start)
			result.menu_requested.connect(show_menu)
			_show(result)


## Si riparte sempre dal salvataggio: a metà combattimento lo stato in memoria è già cambiato.
func _continue() -> void:
	if controller.resume():
		show_phase()
	else:
		show_menu()


func _start() -> void:
	# Quelli di prima si sono già letti alla fine della partita.
	_notices.clear()
	controller.start(randi())
	show_phase()


## Durante la scritta finale la partita è già chiusa: prima del menu si vede com'è andata.
func _leave_play() -> void:
	_leave_only_ambience()
	if controller.state.phase in [&"won", &"lost"]:
		show_phase()
	else:
		show_menu()


## Toglie la pausa ai suoni, ma di quelli della partita ferma non ne riprende nessuno.
func _leave_only_ambience() -> void:
	sfx.stop_effects()
	sfx.paused = false


func _leave_tutorial(seen: bool) -> void:
	_guard()
	var profile := store.profile()
	if seen and not profile.tutorial_seen:
		profile.tutorial_seen = true
		store.save_profile(profile)


func _show_bestiary() -> void:
	var profile := store.profile()
	var page: BestiaryScreen = BESTIARY.instantiate()
	# Una copia: i segni "nuovo" restano per tutta la visita, nel profilo sono già letti.
	page.bestiary = profile.bestiary.duplicate(true)
	if Bestiary.mark_read(profile):
		store.save_profile(profile)
	page.page_changed.connect(_guard)
	page.closed.connect(show_menu)
	_show(page)


func _show_achievements() -> void:
	var profile := store.profile()
	var page: AchievementsScreen = ACHIEVEMENTS.instantiate()
	# Una copia, come per il bestiario: i segni "nuovo" restano per tutta la visita.
	page.profile = profile.duplicate(true)
	if Achievements.mark_read(profile):
		store.save_profile(profile)
	page.closed.connect(show_menu)
	_show(page)


## Ciò che si ricava da bestiario e storico: serve la prima volta che si apre questa versione, dopo non trova
## più niente. Senza avvisi, nella pagina risulta nuovo.
func _award_past() -> void:
	var profile := store.profile()
	if Achievements.record_past(profile, store.history()):
		store.save_profile(profile)


func _show_settings() -> void:
	var page: SettingsScreen = SETTINGS.instantiate()
	page.values = settings.duplicate()
	page.changed.connect(_change_settings)
	page.released.connect(_save_settings)
	page.closed.connect(_close_settings)
	# La partita in pausa resta com'è, solo nascosta.
	if screen is Play:
		_covered = screen
		_covered.visible = false
		screen = null
		# Il mare serve a sentire il volume che si sceglie.
		_leave_only_ambience()
	_show(page)


func _close_settings() -> void:
	_save_settings()
	if _covered == null:
		show_menu()
		return
	_remove_screen()
	screen = _covered
	_covered = null
	screen.visible = true
	sfx.paused = true
	_guard()


func _change_settings(values: Dictionary) -> void:
	settings = values.duplicate()
	_settings_unsaved = true
	_apply_settings()


func _save_settings() -> void:
	if not _settings_unsaved:
		return
	_settings_unsaved = false
	# Si rilegge il profilo: intanto il bestiario può essere cambiato.
	var profile := store.profile()
	profile.settings = settings
	store.save_profile(profile)


func _apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(settings.volume))
	AudioServer.set_bus_mute(0, settings.volume == 0.0)
	sfx.vibration = settings.vibration
	if _covered != null:
		_covered.arena.gentle = settings.fewer_flashes


## Il gesto "indietro". In partita ci pensa Play, che va in pausa.
func _go_back() -> void:
	if screen is SettingsScreen:
		_close_settings()
	elif screen is MenuScreen:
		# Appena aperto il menu, un gesto cominciato sulla schermata di prima non deve chiudere l'app.
		if not screen.go_back() and _guard_left <= 0.0:
			quit.call()
	elif not screen is Play and not (screen is BestiaryScreen and screen.close_sheet()):
		show_menu()


func _show(new_screen: Control) -> void:
	_remove_screen()
	screen = new_screen
	# La partita tiene conto da sola dell'area sicura: il buio arriva fino ai bordi.
	var place: Control = %Stage if new_screen is Play else %Safe
	place.add_child(new_screen)
	_guard()


func _remove_screen() -> void:
	if screen == null:
		return
	if screen is Play:
		_speed = screen.ticker.speed
		_notices.assign(screen.notice.unread())
	screen.get_parent().remove_child(screen)
	screen.queue_free()
	screen = null


func _guard() -> void:
	_guard_left = GUARD_S
	%Guard.visible = true


func _update_safe_margins() -> void:
	Play.set_margins(%Safe, Play.device_margins(self))
