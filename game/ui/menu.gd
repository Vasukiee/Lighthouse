class_name MenuScreen
extends Control
## Il menu iniziale, con il tutorial sopra la prima volta che si gioca. Chi lo usa imposta `run`, `unreadable`,
## `outdated`, `night`, `night_run`, `maps_open`, `challenges_done`, `map_run`, `discovered`, `achieved`,
## `fewer_flashes`, `update`, `tutorial_seen`, `now`, `luck` e `known` prima di aggiungerlo.

signal campaign_requested
signal continue_requested
## Una partita libera da capo. Se ce n'era una in corso si sa già che andrà persa.
signal new_requested
signal maps_requested
signal bestiary_requested
signal achievements_requested
signal settings_requested
signal update_requested
## Con `seen`, letto o saltato; altrimenti solo chiuso. Sotto il dito c'è di nuovo il menu.
signal tutorial_closed(seen: bool)
## Si è aperto il biglietto nella bottiglia.
signal note_opened

const LIGHT_M := 6.0
## Quanto sta sopra il faro la rotta della bottiglia, e quanto deve restare sotto la frase, in pixel.
const LANE_PX := 148.0
const LANE_LEAST_PX := 16.0
## Il dito che ha aperto il biglietto non lo richiude.
const NOTE_GUARD_S := 0.4

## La partita libera in corso, {} se non c'è.
var run := {}
## C'era una partita salvata, ma non si legge.
var unreadable := false
## C'era una partita salvata, ma con le regole di una versione precedente.
var outdated := false
## La notte da giocare, vedi Campaign.current().
var night := 1
## La notte in corso, {} se non c'è.
var night_run := {}
## Vero se le mappe si possono già giocare.
var maps_open := false
## Quante sfide delle mappe sono riuscite, tra tutte.
var challenges_done := 0
## La partita in corso su una mappa, {} se non c'è.
var map_run := {}
## Quante creature del bestiario sono state scoperte.
var discovered := 0
## Quanti obiettivi sono riusciti.
var achieved := 0
## L'impostazione "Meno lampi".
var fewer_flashes := false
## La versione nuova che si può scaricare, "" se non c'è. Può arrivare anche dopo.
var update := "":
	set(value):
		update = value
		if is_node_ready():
			_refresh_update()
## Senza averlo visto, la prima volta che si gioca si apre prima il tutorial.
var tutorial_seen := false
## Il momento, vedi Calendar. Vuoto, è uno qualunque.
var now := {}
## Un numero a caso da 0 a 1, vedi Bottle.
var luck := Callable()
## Le creature già scoperte.
var known: Array[StringName] = []

## Cosa si stava per aprire: parte quando il tutorial è finito.
var _next := Signal()
var _lights: FeastLights
var _note_s := 0.0
var _is_note_pressed := false

@onready var _arena: Arena = $Arena


func _ready() -> void:
	%Title.accessibility_name = Db.text("menu.titolo")
	%Title.gentle = fewer_flashes
	%Motto.text = Calendar.motto(now)
	%Notice.text = Db.text("menu.versione" if outdated else "menu.illeggibile")
	%Notice.visible = unreadable or outdated
	%Download.text = Db.text("menu.scarica")
	_refresh_update()
	%Campaign.text = _campaign_text()
	%Free.text = Db.text("menu.libera")
	%Maps.text = _maps_text()
	%Maps.disabled = not maps_open
	%Bestiary.text = Db.text("menu.bestiario") % [discovered, Bestiary.ids().size()]
	%Achievements.text = Db.text("menu.obiettivi") % [achieved, Achievements.ids().size()]
	%Settings.text = Db.text("menu.impostazioni")
	%ConfirmTitle.text = Db.text("menu.libera")
	%Continue.text = Db.text("menu.continua")
	%New.text = Db.text("menu.nuova")
	%Cancel.text = Db.text("menu.annulla")
	if not run.is_empty():
		var reached := [run.round, Nights.rounds(0)]
		%Free.text = Db.text("menu.libera.round") % reached
		%ConfirmNote.text = Db.text("menu.libera.nota") % reached
	%Campaign.pressed.connect(_enter.bind(campaign_requested))
	%Free.pressed.connect(_ask_free)
	%Continue.pressed.connect(continue_requested.emit)
	%New.pressed.connect(_enter.bind(new_requested))
	%Cancel.pressed.connect(close_confirm)
	%Maps.pressed.connect(_enter.bind(maps_requested))
	%Bestiary.pressed.connect(bestiary_requested.emit)
	%Achievements.pressed.connect(achievements_requested.emit)
	%Settings.pressed.connect(settings_requested.emit)
	%Download.pressed.connect(update_requested.emit)
	%Tutorial.finished.connect(_close_tutorial.bind(true))
	%Tutorial.dismissed.connect(_close_tutorial.bind(false))
	_arena.gentle = fewer_flashes
	_arena.set_light(LIGHT_M)
	if Calendar.moment(now) == Calendar.Moment.FEAST:
		_lights = FeastLights.new()
		_lights.gentle = fewer_flashes
		_arena.tower.add_child(_lights)
	%Lamp.arena = _arena
	%Lamp.light_m = LIGHT_M
	%Lamp.kinds = known
	%Lamp.gentle = fewer_flashes
	%Bottle.opened.connect(_open_note)
	%Bottle.start(luck)
	%Note.gui_input.connect(_touch_note)
	%Space.item_rect_changed.connect(_place_arena)
	_place_arena()


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_note_s += delta
	%Title.burning = %Lamp.burning()
	%Bottle.is_free = _has_lane() and not (%Confirm.visible or %Tutorial.visible or %Note.visible)
	if _lights != null:
		_lights.visible = not %Lamp.is_on()


## Il gesto "indietro". Falso se non c'era niente da chiudere.
func go_back() -> bool:
	if %Note.visible:
		%Note.visible = false
		return true
	if %Tutorial.visible:
		%Tutorial.go_back()
		return true
	return close_confirm()


## Chiude la scelta tra continuare e ricominciare. Falso se non era aperta.
func close_confirm() -> bool:
	var was_open: bool = %Confirm.visible
	%Confirm.visible = false
	%Buttons.visible = true
	_refresh_update()
	return was_open


## Mentre si sceglie se ricominciare, l'avviso si fa da parte.
func _refresh_update() -> void:
	%UpdateText.text = Db.text("menu.aggiornamento") % update
	%Update.visible = not update.is_empty() and not %Confirm.visible


## Cosa si sta giocando, o la prima notte da giocare.
func _campaign_text() -> String:
	if not night_run.is_empty():
		var key := "menu.campagna.esperto" if Expert.is_on(night_run.night) else "menu.campagna.round"
		return Db.text(key) % [Expert.base(night_run.night), night_run.round]
	if night > Nights.count():
		return Db.text("menu.campagna.vinte") % [Nights.count(), Nights.total()]
	return Db.text("menu.campagna") % [night, Nights.total()]


## La mappa che si sta giocando, o quante sfide sono riuscite. Finché sono chiuse, quando si aprono.
func _maps_text() -> String:
	if not maps_open:
		return Db.text("menu.mappe.chiuse") % Maps.OPENS_AFTER
	if not map_run.is_empty():
		return Db.text("menu.mappe.round") % [MapsScreen.map_name(Maps.id_of(map_run.night)), map_run.round]
	return Db.text("menu.mappe") % [challenges_done, MapsScreen.challenge_count()]


func _ask_free() -> void:
	if run.is_empty():
		_enter(new_requested)
		return
	%Confirm.visible = true
	%Buttons.visible = false
	_refresh_update()


## Entra in una delle modalità; la prima volta si legge prima il tutorial.
func _enter(mode: Signal) -> void:
	if tutorial_seen:
		mode.emit()
	else:
		_open_tutorial(mode)


func _open_tutorial(next: Signal) -> void:
	_next = next
	close_confirm()
	%Tutorial.open()


func _close_tutorial(seen: bool) -> void:
	tutorial_seen = tutorial_seen or seen
	tutorial_closed.emit(seen)
	if seen:
		_next.emit()


func _open_note(note: int) -> void:
	_note_s = 0.0
	_is_note_pressed = false
	%NoteText.text = Db.text("menu.biglietto.%d" % note)
	%Note.visible = true
	note_opened.emit()


## Si chiude quando il dito si alza: appena tocca, lo stesso dito premerebbe il pulsante che c'è sotto.
func _touch_note(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	if event.pressed:
		_is_note_pressed = _note_s >= NOTE_GUARD_S
	elif _is_note_pressed:
		%Note.visible = false


func _place_arena() -> void:
	_arena.global_position = %Space.get_global_rect().get_center().floor()
	%Lamp.global_position = _arena.global_position - %Lamp.size / 2.0
	# Attraversa tutto il mare che si vede, anche oltre la colonna dei pulsanti.
	%Bottle.from_x = -global_position.x
	%Bottle.lane = Vector2(get_viewport_rect().size.x, _lane_y() - global_position.y)


## Dove passa la bottiglia: nel mare tra la frase e l'isola. Con un avviso sotto, il campo sale e il posto non c'è più.
func _lane_y() -> float:
	return %Space.get_global_rect().get_center().y - LANE_PX


func _has_lane() -> bool:
	return _lane_y() >= %Space.get_global_rect().position.y + LANE_LEAST_PX
