class_name TutorialPopup
extends Control
## Le regole in sei pagine, in un riquadro sopra il menu. Il gesto "indietro" lo riceve Main, che chiama
## go_back().

## Letto fino in fondo, o saltato. Il riquadro è già chiuso.
signal finished
## Chiuso tornando indietro dalla prima pagina.
signal dismissed

## I testi delle pagine: tutorial.<nome>.titolo e tutorial.<nome>.testo.
const PAGES: Array[String] = ["notte", "occhi", "luce", "eroi", "risorse", "ordini"]
## Girata una pagina, per un attimo non si tocca nulla: la nuova non l'ha ancora letta nessuno.
const GUARD_S := 0.35
const DOT_ON := Color("f2b45c")
const DOT_OFF := Color("44586a")

## La pagina che si vede, da 0.
var page := 0

var _guard_left := 0.0


func _ready() -> void:
	%Back.text = Db.text("tutorial.indietro")
	%Skip.text = Db.text("tutorial.salta")
	%Back.pressed.connect(go_back)
	%Next.pressed.connect(_go_on)
	%Skip.pressed.connect(_finish)


func _process(delta: float) -> void:
	_guard_left -= delta
	%Guard.visible = _guard_left > 0.0


## Si apre sempre dalla prima pagina.
func open() -> void:
	visible = true
	_show_page(0)


## Alla pagina prima; dalla prima, chiude. Subito dopo un altro tocco o gesto non fa nulla.
func go_back() -> void:
	if _guard_left > 0.0:
		return
	if page > 0:
		_show_page(page - 1)
		return
	visible = false
	dismissed.emit()


func _go_on() -> void:
	if page < PAGES.size() - 1:
		_show_page(page + 1)
	else:
		_finish()


func _finish() -> void:
	visible = false
	finished.emit()


func _show_page(number: int) -> void:
	page = number
	var is_last := page == PAGES.size() - 1
	var path := "tutorial.%s." % PAGES[page]
	%Title.text = Db.text(path + "titolo")
	%Text.text = Db.text(path + "testo") % _numbers(PAGES[page])
	%Picture.page = page
	%Back.visible = page > 0
	%Skip.visible = not is_last
	%Next.text = Db.text("tutorial.fine" if is_last else "tutorial.avanti")
	for i in PAGES.size():
		%Dots.get_child(i).color = DOT_ON if i == page else DOT_OFF
	_guard_left = GUARD_S
	%Guard.visible = true


## I numeri da scrivere nel testo di una pagina.
static func _numbers(page_name: String) -> Array:
	match page_name:
		"notte":
			return [Db.rules().partita.round_totali]
		"eroi":
			return [RunState.team_size(), Db.ids(&"personaggi").size(), Db.rules().partita.round_per_blocco]
	return []
