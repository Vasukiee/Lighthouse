class_name Main
extends Control
## La scena principale: passa da una schermata all'altra e tiene partita, salvataggi e impostazioni.

## Cambiata schermata, per un attimo non si tocca nulla: sotto il dito c'è un altro pulsante.
const GUARD_S := 0.35
## Le copie di prova si avviano con --nemesi=ID: in ogni partita libera nuova quella Nemesi arriva al posto del boss del
## suo eroe, che si trova già scelto per primo. Con --subito il duello comincia appena scelta la carta. I salvataggi
## stanno in una cartella a parte: quelli veri non si leggono e non si toccano.
const TEST_DIR := "user://prova-nemesi"
## Con --boss=ID ogni partita libera nuova comincia dalla preparazione al round di quel boss. Anche qui i salvataggi sono a parte.
const BOSS_TEST_DIR := "user://prova-boss"
const AT_ONCE := "--subito"
const MENU: PackedScene = preload("res://ui/menu.tscn")
const CAMPAIGN: PackedScene = preload("res://ui/campaign.tscn")
const MAPS: PackedScene = preload("res://ui/maps.tscn")
const STORY: PackedScene = preload("res://ui/story.tscn")
const CREDITS: PackedScene = preload("res://ui/credits.tscn")
const DIARY: PackedScene = preload("res://ui/diary.tscn")
const UNLOCKS: PackedScene = preload("res://ui/unlocks.tscn")
const ORDER: PackedScene = preload("res://ui/order.tscn")
const CARDS: PackedScene = preload("res://ui/cards.tscn")
const SHIPS: PackedScene = preload("res://ui/ships.tscn")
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
var music: Music
## Le prove ne mettono uno finto prima di aggiungere la scena.
var updates: UpdateChecker
var controller: RunController
var settings: Dictionary
## La schermata che si vede.
var screen: Control
## Cosa fa il gesto "indietro" nel menu.
var quit := func() -> void: get_tree().quit()
## Che giorno e che ora sono, e un numero a caso da 0 a 1: per ciò che nel menu succede solo ogni tanto.
var now := func() -> Dictionary: return Time.get_datetime_dict_from_system()
var luck := func() -> float: return randf()

## La partita in pausa sotto le impostazioni, null se non ci sono sopra.
var _covered: Play
## La velocità scelta resta anche cambiando schermata.
var _speed := 1
## Il seme e il round in cui si sono già viste le navi. Chi chiude l'app senza averne aperta una le ritrova.
var _past_ships: Array[int] = []
## Gli avvisi che la schermata di gioco non ha fatto in tempo a mostrare: li mostra la prossima.
var _notices: Array[StringName] = []
var _guard_left := 0.0
## Il campo della partita appena finita, con la sua scena: passa al resoconto, se è la schermata che viene dopo.
var _field: Arena
## Vero se le impostazioni in uso non sono ancora nel profilo.
var _settings_unsaved := false
## Ciò che si è già annunciato da quando l'app è aperta, vedi _tell_unlocks().
var _told: Array[StringName] = []
## La Nemesi delle copie di prova, &"" in quella vera, e se il suo duello comincia subito.
var _forced := &""
var _at_once := false
## Il boss delle copie di prova, &"" in quella vera.
var _forced_boss := &""


func _ready() -> void:
	if store == null:
		_forced = Play.forced_nemesis()
		_at_once = _forced != &"" and AT_ONCE in OS.get_cmdline_user_args()
		_forced_boss = Play.forced_boss()
		if _forced == &"" and _forced_boss == &"":
			store = SaveStore.new()
		else:
			var dir := TEST_DIR if _forced != &"" else BOSS_TEST_DIR
			DirAccess.make_dir_recursive_absolute(dir)
			store = SaveStore.new(dir)
	controller = RunController.new(store)
	controller.changed.connect(_end_music)
	if sfx == null:
		sfx = Sfx.new()
	add_child(sfx)
	music = Music.new()
	music.sfx = sfx
	add_child(music)
	_award_past()
	Looks.follow(store.profile())
	settings = SettingsScreen.read(store.profile().settings)
	_apply_settings()
	if updates == null:
		updates = UpdateChecker.new()
	updates.updated.connect(_tell_update)
	add_child(updates)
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


## Prima si annuncia ciò che si è aperto, ma non se manca ancora da leggere com'è finita: lo si dirà dopo.
func show_menu() -> void:
	if Campaign.unread_fragment(store.profile()) != Nights.total():
		_tell_unlocks(_show_menu)
	else:
		_show_menu()


func _show_menu() -> void:
	# Una notte vinta può aver cambiato il faro.
	Looks.follow(store.profile())
	var menu: MenuScreen = MENU.instantiate()
	menu.run = store.load_run()
	menu.unreadable = not store.last_error.is_empty()
	menu.outdated = store.run_outdated
	menu.night = Campaign.current(store.profile())
	menu.night_run = store.load_run(RunState.Kind.NIGHT)
	menu.maps_open = Maps.is_open(store.profile())
	menu.challenges_done = MapsScreen.done_count(store.profile())
	menu.map_run = store.load_run(RunState.Kind.MAP)
	menu.discovered = Bestiary.discovered_count(store.profile().bestiary)
	menu.achieved = Achievements.done_count(store.profile())
	menu.tutorial_seen = store.profile().tutorial_seen
	menu.fewer_flashes = settings.fewer_flashes
	menu.now = now.call()
	menu.luck = luck
	menu.known.assign(Bestiary.ids().filter(func(id: StringName) -> bool:
		return Bestiary.level(store.profile().bestiary, id) != Bestiary.UNKNOWN))
	menu.note_opened.connect(sfx.play.bind(&"carta"))
	menu.tutorial_closed.connect(_leave_tutorial)
	menu.campaign_requested.connect(_open_campaign)
	menu.maps_requested.connect(_show_maps)
	menu.continue_requested.connect(_continue)
	menu.new_requested.connect(_start)
	menu.bestiary_requested.connect(_show_bestiary)
	menu.achievements_requested.connect(_show_achievements)
	menu.settings_requested.connect(_show_settings)
	menu.update_requested.connect(updates.download)
	_show(menu)
	if settings.updates:
		_tell_update()
		updates.check()


## La risposta può arrivare quando non si è più nel menu: la si trova tornandoci.
func _tell_update() -> void:
	if screen is MenuScreen and settings.updates:
		screen.update = updates.available()


## Mostra la schermata della fase in cui è la partita.
func show_phase() -> void:
	match controller.state.phase:
		&"order":
			var profile := store.profile()
			Looks.follow(profile)
			var order: OrderScreen = ORDER.instantiate()
			order.state = controller.state
			order.late = Campaign.late_heroes(profile)
			order.waiting = Campaign.waiting_heroes(profile)
			order.maps_won = Maps.won_count(profile)
			order.sea_wins = profile.mare.wins if _forced_boss == &"" else []
			order.gentle = settings.fewer_flashes
			if _forced != &"" and controller.state.night == 0:
				order.first = Db.nemesis(_forced).eroe
			order.look_requested.connect(_change_look)
			order.chosen.connect(func(ids: Array[StringName]) -> void:
				_force_nemesis(ids)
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
			cards.redraw_requested.connect(func() -> void:
				if controller.redraw_cards():
					sfx.play(&"carta")
					show_phase())
			_show(cards)
		&"prep", &"combat":
			if _at_once and controller.state.phase == &"prep" and controller.state.nemeses.round == 0:
				controller.skip_to_duel()
			if _forced_boss != &"" and controller.state.phase == &"prep":
				controller.skip_to_boss(_forced_boss)
			Looks.follow(store.profile())
			if _must_choose_ship():
				_show_ships()
				return
			var play: Play = PLAY.instantiate()
			play.controller = controller
			play.sfx = sfx
			play.music = music
			play.ticker.speed = _speed
			play.knows_larva = Bestiary.level(store.profile().bestiary, &"larva") >= Bestiary.SEEN
			play.left.connect(func(_phase: StringName) -> void: show_phase())
			play.menu_requested.connect(_leave_play)
			play.again_requested.connect(_start_again)
			play.restart_requested.connect(func() -> void:
				_leave_only_ambience()
				_start_again())
			play.settings_requested.connect(_show_settings)
			play.look_requested.connect(_change_look)
			_show(play)
			play.arena.gentle = settings.fewer_flashes
			play.arena.follows_bosses = Vigil.has_light(store.profile())
			play.is_first_vigil = store.profile().veglia.done == 0
			play.notice.waiting.assign(_notices)
			_notices.clear()
		&"won", &"lost" when controller.state.is_vigil():
			_show_bestiary()
		&"won", &"lost" when screen is Play:
			_keep_field()
			show_phase()
		&"won" when controller.state.is_night():
			var end := _show_result
			if controller.state.night == Nights.total():
				end = _show_credits.bind(_show_result)
			_tell(controller.state.night, &"dopo", end)
		&"won", &"lost":
			_show_result()


## Le navi si scelgono prima di arrivare al faro, in ogni round in cui ce ne sono, e dopo l'artefatto se il mare ne porta: con
## quello in sospeso non se ne può aprire nessuna. Dopo averne aperta una non si torna qui.
func _must_choose_ship() -> bool:
	var s := controller.state
	return s.phase == &"prep" and s.offered_artifacts.is_empty() and s.round not in s.map.opened and not Ships.offered(s).is_empty() \
			and _past_ships != [s.seed, s.round]


func _show_ships() -> void:
	var ships: ShipsScreen = SHIPS.instantiate()
	ships.controller = controller
	ships.sfx = sfx
	ships.gentle = settings.fewer_flashes
	ships.finished.connect(func() -> void:
		_past_ships.assign([controller.state.seed, controller.state.round])
		show_phase())
	_show(ships)


## Per le copie di prova: la Nemesi chiesta arriva quando combatte il suo eroe, e nessun'altra. Senza il suo eroe
## arriva quella del primo.
func _force_nemesis(team: Array[StringName]) -> void:
	if _forced == &"" or controller.state.kind() != RunState.Kind.FREE:
		return
	var place := maxi(0, team.find(Db.nemesis(_forced).eroe))
	for i in controller.state.nemeses.rolls.size():
		controller.state.nemeses.rolls[i] = 0.0 if i == place else 1.0


func _change_look(hero: StringName, on: bool) -> void:
	var profile := store.profile()
	if Nemeses.wear(profile, hero, on) and store.save_profile(profile):
		Looks.follow(profile)
		if screen is Play or screen is OrderScreen:
			screen.refresh_looks()


func _change_tower(on: bool) -> void:
	var profile := store.profile()
	if Campaign.wear_bones(profile, on) and store.save_profile(profile):
		Looks.follow(profile)
		if screen is CampaignScreen:
			screen.refresh_tower()


## Toglie la schermata di gioco ma ne tiene il campo, così il resoconto comincia da ciò che si stava guardando.
func _keep_field() -> void:
	var play: Play = screen
	play.finish_ending()
	_field = play.arena
	var at := _field.global_position
	# Non è più della schermata: senza, passando ad altri darebbe un avviso.
	_field.owner = null
	play.remove_child(_field)
	_field.position = at
	if _field.ending != null:
		_field.ending.go_on()
	_remove_screen()


func _show_result() -> void:
	var state := controller.state
	var result: ResultScreen = RESULT.instantiate()
	result.state = state
	result.gentle = settings.fewer_flashes
	if _field != null and _field.ending != null:
		result.field = _field
		_field = null
	result.discoveries = Bestiary.discoveries(store.profile(), state.seed, state.kind())
	result.achievements = Achievements.of_run(store.profile(), state.seed)
	result.aid_available = state.is_night() and state.phase == &"lost" and not state.aid \
			and Campaign.may_have_aid(store.profile(), state.night)
	if state.is_map():
		result.fresh_challenges = Maps.fresh_of(store.profile(), state.seed)
	# Di una notte si ripete tutto, anche la scorta; di una mappa la mappa, con altre ondate.
	result.retry_requested.connect(_start.bind(state.night, state.aid))
	result.next_requested.connect(_go_to_next_night)
	result.campaign_requested.connect(_leave_night)
	result.maps_requested.connect(_show_maps)
	result.menu_requested.connect(show_menu)
	_show(result)


## Se la vittoria non si è potuta scrivere la notte dopo è ancora chiusa: nella pagina c'è l'ultimo round da rifare.
func _go_to_next_night() -> void:
	if Campaign.is_won(store.profile(), controller.state.night):
		_begin_night(controller.state.night + 1, false)
	else:
		_show_campaign()


## Dalla notte alla scala. Chi ha appena perso ritrova scelta quella notte: se può avere la scorta, è lì. A campagna
## finita la ritrova anche chi ha vinto.
func _leave_night() -> void:
	var night := controller.state.night
	var stays := controller.state.phase == &"lost" or Campaign.is_expert_open(store.profile())
	_show_campaign(night if stays else 0)


## A metà si torna alla pagina di quella mappa, dove si può riprendere; finita, all'elenco.
func _leave_map() -> void:
	_show_maps(&"" if screen is ResultScreen else Maps.id_of(controller.state.night))


## Chi aveva chiuso l'app prima di leggere com'è finita una notte lo legge adesso. Dopo l'ultima ci sono i titoli di
## coda.
func _open_campaign() -> void:
	var night := Campaign.unread_fragment(store.profile())
	var then := _show_campaign
	if night == Nights.total() and not Story.pages(night, &"dopo").is_empty():
		then = _show_credits.bind(_show_campaign)
	_tell(night, &"dopo", then)


## I titoli di coda, poi `then`. La vittoria è già scritta: chi chiude l'app qui non perde niente.
func _show_credits(then: Callable) -> void:
	var credits: CreditsScreen = CREDITS.instantiate()
	credits.fewer_flashes = settings.fewer_flashes
	credits.finished.connect(_tell_unlocks.bind(then))
	_show(credits)


## Dice cosa si è aperto, se c'è qualcosa di nuovo, poi chiama `then`. Anche senza riuscire a scriverlo, finché l'app è
## aperta non lo ripete.
func _tell_unlocks(then: Callable) -> void:
	var fresh := Campaign.untold(store.profile()).filter(func(id: StringName) -> bool: return id not in _told)
	if fresh.is_empty():
		then.call()
		return
	var page: UnlocksScreen = UNLOCKS.instantiate()
	page.unlocks = fresh
	page.closed.connect(func() -> void:
		_told.append_array(fresh)
		var profile := store.profile()
		profile.campagna.dette.append_array(fresh)
		store.save_profile(profile)
		then.call())
	_show(page)
	sfx.play(&"carta")


## `first_night` come in CampaignScreen.
func _show_campaign(first_night := 0) -> void:
	# Una notte vinta può aver cambiato il faro.
	Looks.follow(store.profile())
	var page: CampaignScreen = CAMPAIGN.instantiate()
	page.first_night = first_night
	page.profile = store.profile()
	page.run = store.load_run(RunState.Kind.NIGHT)
	page.unreadable = not store.last_error.is_empty()
	page.outdated = store.run_outdated
	page.night_requested.connect(_begin_night)
	page.continue_requested.connect(_continue.bind(RunState.Kind.NIGHT))
	page.diary_requested.connect(func() -> void: _show_diary(page.night))
	page.bones_requested.connect(_change_tower)
	page.page_changed.connect(_guard)
	page.closed.connect(show_menu)
	_show(page)


## `first_map` come in MapsScreen.
func _show_maps(first_map := &"") -> void:
	var page: MapsScreen = MAPS.instantiate()
	page.first_map = first_map
	page.profile = store.profile()
	page.run = store.load_run(RunState.Kind.MAP)
	page.unreadable = not store.last_error.is_empty() or store.run_outdated
	page.map_requested.connect(func(id: StringName) -> void: _start(Maps.number(id)))
	page.continue_requested.connect(_continue.bind(RunState.Kind.MAP))
	page.page_changed.connect(_guard)
	page.closed.connect(show_menu)
	_show(page)


## Chiuso il diario, la pagina torna su `night`.
func _show_diary(night: int) -> void:
	var diary: DiaryScreen = DIARY.instantiate()
	diary.profile = store.profile()
	diary.closed.connect(_show_campaign.bind(night))
	_show(diary)


## La storia viene prima: chi chiude l'app mentre legge ritrova la notte che stava per lasciare.
func _begin_night(night: int, aid: bool) -> void:
	_tell(night, &"prima", _start.bind(night, aid))


## Fa leggere un pezzo di storia, se c'è e non si è ancora letto, poi chiama `then`. Anche saltato vale come letto. In
## Esperto la storia non si ripete.
func _tell(night: int, part: StringName, then: Callable) -> void:
	if Expert.is_on(night) or Story.pages(night, part).is_empty() or Campaign.is_read(store.profile(), night, part):
		then.call()
		return
	var story: StoryScreen = STORY.instantiate()
	story.night = night
	story.part = part
	story.fewer_flashes = settings.fewer_flashes
	story.finished.connect(func() -> void:
		var profile := store.profile()
		if Campaign.mark_read(profile, night, part):
			store.save_profile(profile)
		then.call())
	_show(story)


## Riprende la partita di quel tipo, vedi RunState.Kind. Si riparte sempre dal salvataggio: a metà combattimento
## lo stato in memoria è già cambiato.
func _continue(kind := RunState.Kind.FREE) -> void:
	if controller.resume(kind):
		show_phase()
		return
	match kind:
		RunState.Kind.NIGHT:
			_show_campaign()
		RunState.Kind.VIGIL:
			_show_bestiary()
		RunState.Kind.MAP:
			_show_maps()
		_:
			show_menu()


func _start_rematch(id: StringName) -> void:
	_notices.clear()
	if controller.start_rematch(randi(), id):
		show_phase()


func _start_vigil(order: Array[StringName]) -> void:
	_notices.clear()
	if controller.start_vigil(randi(), order):
		show_phase()


## Un'altra partita come questa, con altre ondate: la stessa notte o mappa, la stessa rivincita, la Veglia da capo. Quella di
## adesso va persa. Nella partita libera si sceglie di nuovo la squadra.
func _start_again() -> void:
	var s := controller.state
	if not s.is_vigil():
		_start(s.night, s.aid)
	elif s.vigil.order.is_empty():
		_start_rematch(s.vigil.nemesis)
	else:
		_start_vigil(s.vigil.order)


## `night` e `aid` come in RunController.start().
func _start(night := 0, aid := false) -> void:
	# Quelli di prima si sono già letti alla fine della partita.
	_notices.clear()
	# In Esperto mai due volte di fila la stessa partita: né l'ultima finita, né quella che si sta lasciando.
	var last := [store.profile().campagna.finita, store.load_run(RunState.Kind.NIGHT).get("seed", Campaign.NO_SEED)]
	controller.start(Expert.new_seed(night, last), night, aid)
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
	page.gentle = settings.fewer_flashes
	page.luck = luck
	page.nemeses = {}
	for id: StringName in profile.nemesi.met:
		page.nemeses[id] = {level = Nemeses.level(profile, id), is_new = Nemeses.is_new(profile, id)}
	page.current = store.load_run(RunState.Kind.VIGIL).get("vigil", Vigil.empty_run())
	page.vigil = profile.veglia.duplicate() if Vigil.is_open(profile) else {}
	page.vigil_requested.connect(_start_vigil)
	page.light_changed.connect(_change_light)
	page.rematch_requested.connect(_start_rematch)
	page.resume_requested.connect(_continue.bind(RunState.Kind.VIGIL))
	page.sounded.connect(sfx.play)
	page.hushed.connect(sfx.stop.bind(BellCrab.TUNE))
	# Tutte e due: con `or` la seconda si salterebbe.
	var read_nemeses := Nemeses.mark_read(profile)
	if Bestiary.mark_read(profile) or read_nemeses:
		store.save_profile(profile)
	page.page_changed.connect(_guard)
	page.closed.connect(show_menu)
	_show(page)


func _change_light(on: bool) -> void:
	var profile := store.profile()
	profile.veglia.light = on
	store.save_profile(profile)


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
	page.in_match = screen is Play
	page.tutorial_closed.connect(_leave_tutorial)
	page.changed.connect(_change_settings)
	page.released.connect(_save_settings)
	page.closed.connect(_close_settings)
	# La partita in pausa resta com'è, solo nascosta.
	if screen is Play:
		_covered = screen
		_covered.visible = false
		screen = null
		# La musica serve a sentire il volume che si sceglie.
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
	settings = SettingsScreen.read(values)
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
	music.volume = settings.music
	sfx.vibration = settings.vibration
	if not settings.updates and updates != null:
		updates.cancel()
	if _covered != null:
		_covered.arena.gentle = settings.fewer_flashes


## Il gesto "indietro". In partita ci pensa Play, che va in pausa.
func _go_back() -> void:
	# Un secondo gesto nello stesso momento non vale: la schermata è appena cambiata.
	var is_new := _guard_left > 0.0
	if screen is SettingsScreen:
		if not screen.go_back() and not is_new:
			_close_settings()
	elif screen is MenuScreen:
		if not screen.go_back() and not is_new:
			quit.call()
	elif screen is StoryScreen:
		screen.go_back()
	elif screen is CreditsScreen:
		if not is_new:
			screen.go_back()
	elif screen is CampaignScreen:
		if not is_new and not screen.close_confirm():
			show_menu()
	elif screen is MapsScreen:
		if not is_new and not screen.go_back():
			show_menu()
	elif screen is DiaryScreen or screen is UnlocksScreen:
		if not is_new:
			screen.closed.emit()
	elif _is_between_fights() and controller.state.is_night():
		if not is_new:
			_leave_night()
	elif _is_between_fights() and controller.state.is_map():
		if not is_new:
			_leave_map()
	elif not screen is Play and not (screen is BestiaryScreen and screen.close_sheet()):
		show_menu()


## Vero nelle schermate di una partita in cui non si combatte.
func _is_between_fights() -> bool:
	return screen is OrderScreen or screen is CardsScreen or screen is ShipsScreen or screen is ResultScreen


func _show(new_screen: Control) -> void:
	_remove_screen()
	if _field != null:
		# C'era altro da leggere prima: il resoconto rifarà il campo da sé.
		_field.free()
		_field = null
	screen = new_screen
	# Le impostazioni si aprono anche dalla partita: lasciano ciò che si sente.
	if screen is CreditsScreen:
		music.play_out()
	elif not screen is SettingsScreen:
		music.follow(controller.state if screen is Play or screen is CardsScreen or screen is ShipsScreen else null)
	# Partita e titoli di coda tengono conto da soli dell'area sicura: il buio arriva fino ai bordi.
	var place: Control = %Stage if new_screen is Play or new_screen is CreditsScreen else %Safe
	place.add_child(new_screen)
	_guard()


## Finita la partita il mare torna subito, mentre si legge com'è andata.
func _end_music() -> void:
	if controller.state.phase in [&"won", &"lost"]:
		music.follow(null)


func _remove_screen() -> void:
	if screen == null:
		return
	if screen is Play:
		_speed = screen.chosen_speed()
		_notices.assign(screen.notice.unread())
	screen.get_parent().remove_child(screen)
	screen.queue_free()
	screen = null


func _guard() -> void:
	_guard_left = GUARD_S
	%Guard.visible = true


func _update_safe_margins() -> void:
	Play.set_margins(%Safe, Play.device_margins(self))
