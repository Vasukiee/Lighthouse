class_name PauseVisitor
extends Control
## "C'è nessuno?": dimenticata la partita in pausa, una larva attraversa lo schermo, guarda chi c'è e se ne va.
## Non prende i tocchi. Chi lo usa chiama `start` quando comincia la pausa e `stop` quando finisce.

const BODY: Texture2D = preload("res://art/larva_corpo.png")
const EYES: Texture2D = preload("res://art/larva_occhi.png")
const FRONT: Texture2D = preload("res://art/uovo_larva.png")
const SIZE := Vector2(16.0, 14.0)
const TIMES := 3
## Dopo quanto, senza toccare niente.
const WAIT_S := 180.0
## Il viaggio: arriva a metà, guarda, riparte.
const WALK_S := 4.5
const LOOK_S := 3.0
## Su uno schermo largo il viaggio dura di più.
const FASTEST_PX_S := 60.0
## Quando, mentre guarda, chiude gli occhi, e per quanto.
const BLINKS: Array[float] = [0.9, 1.4]
const BLINK_S := 0.16
const STEP_S := 0.16
## Quanto posto libero serve sopra la pausa, e quanto sta staccata dal titolo, in pixel.
const ROOM_PX := 60.0
const GAP_PX := 12.0

## Chi sta sotto: la larva gli passa appena sopra.
var box: Control
## Dove comincia il posto libero, sotto la fotocamera del telefono.
var top := 0.0

var _idle := 0.0
var _can_come := false
## Da quanto è in viaggio, INF se non c'è.
var _t := INF


func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey) and event.pressed:
		_idle = 0.0


func _process(delta: float) -> void:
	advance(delta)


func start(can_come: bool) -> void:
	_can_come = can_come
	_idle = 0.0
	_t = INF
	queue_redraw()


func stop() -> void:
	start(false)


func is_passing() -> bool:
	return _t < INF


func advance(delta: float) -> void:
	# Con le Impostazioni sopra la partita è nascosta: il conto aspetta.
	if not is_visible_in_tree():
		return
	if is_passing():
		_t += delta
		if _t >= 2.0 * walk_s() + LOOK_S:
			_t = INF
		queue_redraw()
	elif _can_come:
		_idle += delta
		if _idle >= WAIT_S and has_room():
			_can_come = false
			_t = 0.0


func has_room() -> bool:
	return box.global_position.y - top >= ROOM_PX


func is_looking() -> bool:
	return is_passing() and _t >= walk_s() and _t < walk_s() + LOOK_S


## Quanto ci mette ad arrivare a metà.
func walk_s() -> float:
	return maxf(WALK_S, (size.x + SIZE.x * TIMES) / 2.0 / FASTEST_PX_S)


## Dove si vede adesso, a passi di un quadretto.
func place() -> Rect2:
	var drawn := SIZE * TIMES
	var middle := (size.x - drawn.x) / 2.0
	var x := middle
	var walk := walk_s()
	if _t < walk:
		x = lerpf(-drawn.x, middle, _t / walk)
	elif _t >= walk + LOOK_S:
		x = lerpf(middle, size.x, (_t - walk - LOOK_S) / walk)
	var y := box.global_position.y - global_position.y - GAP_PX - drawn.y
	return Rect2(Vector2(snappedf(x, TIMES), floorf(y)), drawn)


func _draw() -> void:
	if not is_passing():
		return
	if is_looking():
		var at := _t - walk_s()
		var shut := BLINKS.any(func(from: float) -> bool: return at >= from and at < from + BLINK_S)
		draw_texture_rect_region(FRONT, place(), Rect2(Vector2(SIZE.x if shut else 0.0, 0.0), SIZE))
		return
	var step := int(_t / STEP_S) % EnemyView.BODY_FRAMES
	draw_texture_rect_region(BODY, place(), Rect2(Vector2(SIZE.x * step, 0.0), SIZE))
	draw_texture_rect_region(EYES, place(), Rect2(Vector2.ZERO, SIZE))
