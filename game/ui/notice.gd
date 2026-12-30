class_name Notice
extends PanelContainer
## L'avviso di un obiettivo appena riuscito: uno alla volta, sfuma entrando e uscendo. Non prende i tocchi.
## Il tempo glielo dà chi la usa con advance(): in secondi veri, a qualunque velocità si giochi.

const SHOW_S := 3.0
const FADE_S := 0.3
## Sotto questo tempo non si è fatto in tempo a leggerlo.
const READ_S := 1.5

## Quelli ancora da mostrare.
var waiting: Array[StringName] = []

var _current := &""
var _left := 0.0
var _held := false


func _ready() -> void:
	%Kind.text = Db.text("obiettivi.avviso")
	visible = false


func advance(delta: float) -> void:
	_left = maxf(0.0, _left - delta)
	if _left == 0.0 and not _held and not waiting.is_empty():
		_show_next()
	visible = _left > 0.0
	modulate.a = clampf(minf(_left, SHOW_S - _left) / FADE_S, 0.0, 1.0)


## Finita la partita nessuna scritta copre il campo: chi c'è sfuma, gli altri aspettano. Li dice il resoconto.
func hold() -> void:
	_held = true
	_left = minf(_left, FADE_S)


## Come hold(), ma solo per un po': chi non si è fatto in tempo a leggere tornerà dopo release().
func postpone() -> void:
	waiting = unread()
	hold()


func release() -> void:
	_held = false


## Quelli che nessuno ha potuto leggere, compreso uno appena comparso: chi cambia schermata li passa alla prossima.
func unread() -> Array[StringName]:
	var ids := waiting.duplicate()
	if _left > SHOW_S - READ_S:
		ids.push_front(_current)
	return ids


func _show_next() -> void:
	var id: StringName = waiting.pop_front()
	_current = id
	%Icon.texture = load("res://art/icona_%s.png" % id)
	%Name.text = Db.text("obiettivi.%s.nome" % id)
	_left = SHOW_S
