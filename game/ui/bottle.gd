class_name Bottle
extends Control
## Una bottiglia che ogni tanto passa sul mare del menu. Toccata, dice quale biglietto c'è dentro. Chi la usa chiama start(), e
## imposta `lane` a ogni cambio di misura e `is_free` a ogni fotogramma.

signal opened(note: int)

## Quante volte passa, ogni cento aperture del menu: una su cinque.
const CHANCE := 0.2
const WAIT_S := 8.0
const CROSSING_S := 25.0
## Su uno schermo largo ci mette di più: più veloce di così non galleggia, corre.
const FASTEST_PX_S := 30.0
## Quanti biglietti ci sono in testi.json, da menu.biglietto.1.
const NOTES := 12
const TOUCH := Vector2(64, 48)
const SCALE_PX := 2.0
const BOB_S := 1.1
## Due fotogrammi di dondolio, uno accanto all'altro.
const PICTURE: Texture2D = preload("res://art/uovo_bottiglia.png")
const FRAMES := 2

## I biglietti che non sono ancora usciti. Si ricordano finché il gioco è aperto.
static var _left: Array[int] = []

## Falso quando sul mare non c'è posto, o davanti c'è altro.
var is_free := true
## A che altezza passa, e quanto è lungo il viaggio, in pixel del menu.
var lane := Vector2.ZERO
## Da che parte del menu comincia il mare.
var from_x := 0.0

var _luck := Callable()
var _is_coming := false
## Da quanto è partita; prima della partenza è negativo.
var _t := -WAIT_S


func _ready() -> void:
	size = TOUCH
	visible = false


## Decide se questa volta passa. `luck` dà un numero a caso da 0 a 1; se non è valido non passa.
func start(luck: Callable) -> void:
	_luck = luck
	_is_coming = luck.is_valid() and luck.call() < CHANCE


func _process(delta: float) -> void:
	advance(delta)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_leave()
		opened.emit(pick(_luck.call()))


func advance(delta: float) -> void:
	if not _is_coming:
		return
	if not is_free:
		# Aspetta di partire; già in viaggio, non torna.
		if _t >= 0.0:
			_leave()
		return
	_t += delta
	if _t < 0.0:
		return
	var way := lane.x + TOUCH.x
	var done := _t / maxf(CROSSING_S, way / FASTEST_PX_S)
	if done >= 1.0:
		_leave()
		return
	visible = true
	position = Vector2(from_x + way * done - TOUCH.x, lane.y - TOUCH.y / 2.0).floor()
	queue_redraw()


## Il prossimo biglietto, con `roll` da 0 a 1. Nessuno si ripete finché non sono usciti tutti.
static func pick(roll: float) -> int:
	if _left.is_empty():
		_left.assign(range(1, NOTES + 1))
	return _left.pop_at(mini(int(roll * _left.size()), _left.size() - 1))


func _leave() -> void:
	_is_coming = false
	visible = false


func _draw() -> void:
	var frame := PICTURE.get_size() / Vector2(FRAMES, 1)
	var box := frame * SCALE_PX
	var from := Vector2(int(maxf(_t, 0.0) / BOB_S) % FRAMES, 0) * frame
	draw_texture_rect_region(PICTURE, Rect2(((size - box) / 2.0).floor(), box), Rect2(from, frame))
