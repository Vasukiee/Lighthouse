class_name MenuScreen
extends Control
## Il menu iniziale. Chi lo usa imposta `run` e `unreadable` prima di aggiungerlo.

signal continue_requested
## Confermato, se c'era una partita in corso.
signal new_requested
signal diary_requested
signal settings_requested

const LIGHT_M := 6.0

## La partita salvata, {} se non c'è.
var run := {}
## C'era una partita salvata, ma non si legge.
var unreadable := false

@onready var _arena: Arena = $Arena


func _ready() -> void:
	%Title.text = Db.text("menu.titolo")
	%Motto.text = Db.text("menu.motto")
	%Notice.text = Db.text("menu.illeggibile")
	%Notice.visible = unreadable
	%Continue.text = Db.text("menu.continua")
	%Continue.visible = not run.is_empty()
	%New.text = Db.text("menu.nuova")
	%Diary.text = Db.text("menu.diario")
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
	%Diary.pressed.connect(diary_requested.emit)
	%Settings.pressed.connect(settings_requested.emit)
	%Yes.pressed.connect(new_requested.emit)
	%No.pressed.connect(close_confirm)
	_arena.set_light(LIGHT_M)
	%Space.item_rect_changed.connect(_place_arena)
	_place_arena()


## Chiude la richiesta di conferma. Falso se non era aperta.
func close_confirm() -> bool:
	var was_open: bool = %Confirm.visible
	%Confirm.visible = false
	%Buttons.visible = true
	return was_open


func _ask_new() -> void:
	if run.is_empty():
		new_requested.emit()
		return
	%Confirm.visible = true
	%Buttons.visible = false


func _place_arena() -> void:
	_arena.global_position = %Space.get_global_rect().get_center().floor()
