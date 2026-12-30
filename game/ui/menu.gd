class_name MenuScreen
extends Control
## Il menu iniziale, con il tutorial sopra. Chi lo usa imposta `run`, `unreadable`, `outdated`, `night`, `night_run`,
## `discovered`, `achieved`, `fewer_flashes`, `update` e `tutorial_seen` prima di aggiungerlo.

signal campaign_requested
signal continue_requested
## Una partita libera da capo. Se ce n'era una in corso si sa già che andrà persa.
signal new_requested
signal bestiary_requested
signal achievements_requested
signal settings_requested
signal update_requested
## Con `seen`, letto o saltato; altrimenti solo chiuso. Sotto il dito c'è di nuovo il menu.
signal tutorial_closed(seen: bool)

const LIGHT_M := 6.0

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

## Cosa si stava per aprire: parte quando il tutorial è finito. Un segnale vuoto se lo si è aperto dal suo pulsante.
var _next := Signal()

@onready var _arena: Arena = $Arena


func _ready() -> void:
	%Title.accessibility_name = Db.text("menu.titolo")
	%Title.gentle = fewer_flashes
	%Motto.text = Db.text("menu.motto")
	%Notice.text = Db.text("menu.versione" if outdated else "menu.illeggibile")
	%Notice.visible = unreadable or outdated
	%Download.text = Db.text("menu.scarica")
	_refresh_update()
	%Campaign.text = _campaign_text()
	%Free.text = Db.text("menu.libera")
	%HowTo.text = Db.text("menu.tutorial")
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
	%HowTo.pressed.connect(_open_tutorial.bind(Signal()))
	%Bestiary.pressed.connect(bestiary_requested.emit)
	%Achievements.pressed.connect(achievements_requested.emit)
	%Settings.pressed.connect(settings_requested.emit)
	%Download.pressed.connect(update_requested.emit)
	%Tutorial.finished.connect(_close_tutorial.bind(true))
	%Tutorial.dismissed.connect(_close_tutorial.bind(false))
	_arena.gentle = fewer_flashes
	_arena.set_light(LIGHT_M)
	%Space.item_rect_changed.connect(_place_arena)
	_place_arena()


## Il gesto "indietro". Falso se non c'era niente da chiudere.
func go_back() -> bool:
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
		return Db.text("menu.campagna.round") % [night_run.night, night_run.round]
	if night > Nights.count():
		return Db.text("menu.campagna.vinte") % [Nights.count(), Nights.total()]
	return Db.text("menu.campagna") % [night, Nights.total()]


func _ask_free() -> void:
	if run.is_empty():
		_enter(new_requested)
		return
	%Confirm.visible = true
	%Buttons.visible = false
	_refresh_update()


## Entra in una delle due modalità; la prima volta si legge prima il tutorial.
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
	if seen and not _next.is_null():
		_next.emit()


func _place_arena() -> void:
	_arena.global_position = %Space.get_global_rect().get_center().floor()
