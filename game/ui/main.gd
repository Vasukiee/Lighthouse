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
const DIARY: PackedScene = preload("res://ui/diary.tscn")
const SETTINGS: PackedScene = preload("res://ui/settings.tscn")

## Dove si salva. Le prove ne impostano uno loro prima di aggiungere la scena.
var store: SaveStore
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
var _guard_left := 0.0
## Vero se le impostazioni in uso non sono ancora nel profilo.
var _settings_unsaved := false


func _ready() -> void:
	if store == null:
		store = SaveStore.new()
	controller = RunController.new(store)
	settings = SettingsScreen.read(store.profile().settings)
	_apply_settings()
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
	menu.continue_requested.connect(_continue)
	menu.new_requested.connect(_start)
	menu.diary_requested.connect(_show_diary)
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
					show_phase())
			_show(cards)
		&"prep", &"combat":
			var play: Play = PLAY.instantiate()
			play.controller = controller
			play.ticker.speed = _speed
			play.left.connect(func(_phase: StringName) -> void: show_phase())
			play.menu_requested.connect(_leave_play)
			play.settings_requested.connect(_show_settings)
			_show(play)
			play.arena.gentle = settings.fewer_flashes
		&"won", &"lost":
			var result: ResultScreen = RESULT.instantiate()
			result.state = controller.state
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
	controller.start(randi())
	show_phase()


## Durante la scritta finale la partita è già chiusa: prima del menu si vede com'è andata.
func _leave_play() -> void:
	if controller.state.phase in [&"won", &"lost"]:
		show_phase()
	else:
		show_menu()


func _show_diary() -> void:
	var diary: DiaryScreen = DIARY.instantiate()
	diary.known = store.profile().diary
	diary.closed.connect(show_menu)
	_show(diary)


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
	_guard()


func _change_settings(values: Dictionary) -> void:
	settings = values.duplicate()
	_settings_unsaved = true
	_apply_settings()


func _save_settings() -> void:
	if not _settings_unsaved:
		return
	_settings_unsaved = false
	# Si rilegge il profilo: intanto il diario può essere cambiato.
	var profile := store.profile()
	profile.settings = settings
	store.save_profile(profile)


func _apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(settings.volume))
	AudioServer.set_bus_mute(0, settings.volume == 0.0)
	if _covered != null:
		_covered.arena.gentle = settings.fewer_flashes


## Il gesto "indietro". In partita ci pensa Play, che va in pausa.
func _go_back() -> void:
	if screen is SettingsScreen:
		_close_settings()
	elif screen is MenuScreen:
		if not screen.close_confirm():
			quit.call()
	elif not screen is Play:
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
	screen.get_parent().remove_child(screen)
	screen.queue_free()
	screen = null


func _guard() -> void:
	_guard_left = GUARD_S
	%Guard.visible = true


func _update_safe_margins() -> void:
	Play.set_margins(%Safe, Play.device_margins(self))
