class_name MenuScreen
extends Control
## Il menu iniziale, con il tutorial sopra. Chi lo usa imposta `run`, `unreadable`, `outdated`,
## `discovered`, `achieved`, `fewer_flashes` e `tutorial_seen` prima di aggiungerlo.

signal continue_requested
## Confermato, se c'era una partita in corso.
signal new_requested
signal bestiary_requested
signal achievements_requested
signal settings_requested
## Con `seen`, letto o saltato; altrimenti solo chiuso. Sotto il dito c'è di nuovo il menu.
signal tutorial_closed(seen: bool)

const LIGHT_M := 6.0

## La partita salvata, {} se non c'è.
var run := {}
## C'era una partita salvata, ma non si legge.
var unreadable := false
## C'era una partita salvata, ma con le regole di una versione precedente.
var outdated := false
## Quante creature del bestiario sono state scoperte.
var discovered := 0
## Quanti obiettivi sono riusciti.
var achieved := 0
## L'impostazione "Meno lampi".
var fewer_flashes := false
## Senza averlo visto, "Nuova partita" apre prima il tutorial.
var tutorial_seen := false

## Vero se finito il tutorial comincia la partita.
var _starting := false

@onready var _arena: Arena = $Arena


func _ready() -> void:
	%Title.text = Db.text("menu.titolo")
	%Motto.text = Db.text("menu.motto")
	%Notice.text = Db.text("menu.versione" if outdated else "menu.illeggibile")
	%Notice.visible = unreadable or outdated
	%Continue.text = Db.text("menu.continua")
	%Continue.visible = not run.is_empty()
	%New.text = Db.text("menu.nuova")
	%HowTo.text = Db.text("menu.tutorial")
	%Bestiary.text = Db.text("menu.bestiario") % [discovered, Bestiary.ids().size()]
	%Achievements.text = Db.text("menu.obiettivi") % [achieved, Achievements.ids().size()]
	%Settings.text = Db.text("menu.impostazioni")
	%ConfirmTitle.text = Db.text("menu.conferma.titolo")
	%Yes.text = Db.text("menu.conferma.si")
	%No.text = Db.text("menu.conferma.no")
	if run.is_empty():
		%New.theme_type_variation = &"Primary"
	else:
		%Continue.text += " · " + Db.text("menu.continua.round") % [run.round, Db.rules().partita.round_totali]
		%ConfirmNote.text = Db.text("menu.conferma.nota") % run.round
	%Continue.pressed.connect(continue_requested.emit)
	%New.pressed.connect(_ask_new)
	%HowTo.pressed.connect(_open_tutorial.bind(false))
	%Bestiary.pressed.connect(bestiary_requested.emit)
	%Achievements.pressed.connect(achievements_requested.emit)
	%Settings.pressed.connect(settings_requested.emit)
	%Yes.pressed.connect(_start)
	%No.pressed.connect(close_confirm)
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


## Chiude la richiesta di conferma. Falso se non era aperta.
func close_confirm() -> bool:
	var was_open: bool = %Confirm.visible
	%Confirm.visible = false
	%Buttons.visible = true
	return was_open


func _ask_new() -> void:
	if run.is_empty():
		_start()
		return
	%Confirm.visible = true
	%Buttons.visible = false


func _start() -> void:
	if tutorial_seen:
		new_requested.emit()
	else:
		_open_tutorial(true)


func _open_tutorial(starting: bool) -> void:
	_starting = starting
	close_confirm()
	%Tutorial.open()


func _close_tutorial(seen: bool) -> void:
	tutorial_seen = tutorial_seen or seen
	tutorial_closed.emit(seen)
	if seen and _starting:
		new_requested.emit()


func _place_arena() -> void:
	_arena.global_position = %Space.get_global_rect().get_center().floor()
