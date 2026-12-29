class_name StoryScreen
extends Control
## Le pagine da leggere prima di una notte, o dopo averla vinta. Un tocco ovunque va avanti.
## Chi la usa imposta `night`, `part` e `fewer_flashes` prima di aggiungerla.

## Letta fino in fondo, o saltata. Una volta sola.
signal finished

## Girata una pagina, per un attimo non si tocca nulla, come nel tutorial. Intanto la nuova affiora dal buio.
const GUARD_S := TutorialPopup.GUARD_S

var night := 1
## &"prima" o &"dopo".
var part := &"prima"
## Senza dissolvenze.
var fewer_flashes := false
## La pagina che si vede, da 0.
var page := 0

var _guard_left := 0.0
var _done := false


func _ready() -> void:
	%Night.text = Db.text("storia.notte") % night
	%Title.text = Story.title(night)
	%Skip.text = Db.text("storia.salta")
	%Hint.text = Db.text("storia.tocca")
	%Skip.pressed.connect(_finish)
	%Tap.pressed.connect(_go_on)
	_show_page(0)


func _process(delta: float) -> void:
	_guard_left = maxf(_guard_left - delta, 0.0)
	_update_guard()


## Alla pagina prima; dalla prima, esce come Salta. Subito dopo un altro tocco o gesto non fa nulla.
func go_back() -> void:
	if _done or _guard_left > 0.0:
		return
	if page > 0:
		_show_page(page - 1)
	else:
		_finish()


func _go_on() -> void:
	if _done:
		return
	if page < Story.pages(night, part).size() - 1:
		_show_page(page + 1)
	else:
		_finish()


func _finish() -> void:
	if not _done:
		_done = true
		finished.emit()


func _show_page(number: int) -> void:
	page = number
	var content: Dictionary = Story.pages(night, part)[page]
	%Picture.id = content.immagine
	%Text.text = content.testo
	_guard_left = GUARD_S
	_update_guard()


func _update_guard() -> void:
	%Guard.visible = _guard_left > 0.0
	%Page.modulate.a = 1.0 if fewer_flashes else 1.0 - _guard_left / GUARD_S
