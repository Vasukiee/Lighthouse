class_name Effects
extends Node2D
## I segni brevi del combattimento: attacchi, schegge, esplosioni, fosse, e quelli degli
## ordini, che restano finché l'ordine vale. Solo grafica, disegnata qui.
## L'origine è il centro del faro, le misure sono in pixel della base.

## La lanterna, da cui partono gli sguardi e i raggi.
const LANTERN := Vector2(0, -7)
## Oltre questo numero di segni insieme se ne perde qualcuno: non si distinguerebbero comunque.
const MAX_MARKS := 48
## Segno → durata in secondi.
const DURATIONS := {
	&"shovel": 0.28, &"gaze": 0.4, &"beam": 0.4, &"burst": 0.4, &"splinter": 0.18, &"impact": 0.2,
	&"clods": 0.45, &"dust": 0.45, &"order": 0.5, &"refused": 0.5,
}
const BONE := Color("d9e2e4")
const EARTH := Color("8b8f8c")
const WARM := Color("f2b45c")
## Si distingue anche sopra la luce, che è calda.
const PALE := Color("fff0c8")
## Quanto si vedono al massimo i bagliori con meno lampi.
const GENTLE_GLOW := 0.5
## Metà della larghezza di una fossa.
const PIT_HALF_PX := 9.0
## Da dove parte la linea della direzione, e metà del riquadro di chi è fissato.
const ORDER_FROM_PX := 14.0
const TARGET_HALF_PX := 15.0
## Direzioni delle zolle che saltano, sempre le stesse.
const CLODS: Array[Vector2] = [
	Vector2(-7, -9), Vector2(-3, -14), Vector2(2, -12), Vector2(6, -15), Vector2(9, -8),
]

## Segno a terra → quanti pixel sporge al massimo dal suo centro.
var _ground_reach := {&"clods": 17.0, &"dust": 17.0, &"burst": Db.card(&"epitaffio").raggio_m * Arena.PX_PER_M}
## Raggio della luce, in pixel.
var _light_px := INF

## Dove sono i nemici bloccati dalla Fossa: i loro piedi.
var pits := PackedVector2Array()

## Dov'è il nemico scelto dal giocatore, null se non c'è.
var target_at: Variant = null
## Dove il giocatore tiene puntato il raggio, in radianti. Null se non l'ha scelto.
var direction: Variant = null

## I bagliori si accendono piano e restano deboli.
var gentle := false

## Forza del segno che si sta disegnando, da 0 a 1.
var _glow := 1.0

## {kind, at, power, age}.
var _marks: Array[Dictionary] = []


## `power` va da 0 a 1 e rende il segno più forte.
func add(kind: StringName, at: Vector2, power := 1.0) -> void:
	if _marks.size() < MAX_MARKS:
		_marks.append({kind = kind, at = at, power = power, age = 0.0})


## I segni visibili adesso, dal più vecchio.
func kinds() -> Array[StringName]:
	var result: Array[StringName] = []
	for mark in _marks:
		result.append(mark.kind)
	return result


## Toglie ciò che sta a terra e non è tutto entro `radius` pixel dal faro: le fosse sempre, i segni
## brevi quando la luce si ritira.
func set_light(radius: float) -> void:
	for i in range(pits.size() - 1, -1, -1):
		if pits[i].length() + PIT_HALF_PX > radius:
			pits.remove_at(i)
	if radius < _light_px:
		_marks = _marks.filter(func(mark: Dictionary) -> bool:
			return mark.at.length() + _ground_reach.get(mark.kind, -INF) <= radius)
	_light_px = radius


func hide_orders() -> void:
	target_at = null
	direction = null


func clear() -> void:
	hide_orders()
	_marks.clear()
	pits.clear()
	queue_redraw()


func advance(delta: float) -> void:
	for mark in _marks:
		mark.age += delta
	_marks = _marks.filter(func(mark: Dictionary) -> bool: return mark.age < DURATIONS[mark.kind])
	queue_redraw()


func _draw() -> void:
	for at in pits:
		_draw_pit(at)
	if direction != null:
		_draw_direction(direction)
	if target_at != null:
		_draw_target(target_at)
	for mark in _marks:
		var progress: float = mark.age / DURATIONS[mark.kind]
		_glow = _glow_at(mark.kind, progress) if gentle else 1.0
		match mark.kind:
			&"shovel":
				_draw_shovel(mark.at, progress)
			&"gaze":
				_draw_gaze(mark.at, progress, mark.power)
			&"beam":
				_draw_beam(mark.at, progress)
			&"burst":
				_draw_burst(mark.at, progress)
			&"splinter":
				_draw_splinter(mark.at, progress)
			&"impact":
				_draw_impact(mark.at, progress)
			&"order":
				_draw_order(mark.at, progress)
			&"refused":
				_draw_refused(mark.at, progress)
			&"clods", &"dust":
				_draw_clods(mark.at, progress, EARTH if mark.kind == &"clods" else BONE)


## Una linea debole dal faro al bordo della luce.
func _draw_direction(angle: float) -> void:
	var way := Vector2.from_angle(angle)
	if _light_px > ORDER_FROM_PX and is_finite(_light_px):
		draw_dashed_line(way * ORDER_FROM_PX, way * _light_px, Color(PALE, 0.6), 2.0, 6.0)


## Quattro angoli intorno a chi è fissato, che non coprono il disegno.
func _draw_target(at: Vector2) -> void:
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var tip := at + corner * TARGET_HALF_PX
		draw_line(tip, tip - Vector2(corner.x * 6.0, 0), WARM, 2.0)
		draw_line(tip, tip - Vector2(0, corner.y * 6.0), WARM, 2.0)


## Il cerchio dove si è dato un ordine.
func _draw_order(at: Vector2, progress: float) -> void:
	draw_arc(at, lerpf(24.0, 18.0, progress), 0.0, TAU, 24, _tint(WARM, 1.0 - progress * progress), 2.0)


## Una croce: qui l'ordine non si può eseguire.
func _draw_refused(at: Vector2, progress: float) -> void:
	for side: float in [-1.0, 1.0]:
		draw_line(at - Vector2(6, 6 * side), at + Vector2(6, 6 * side), _tint(BONE, 0.8 * (1.0 - progress)), 2.0)


## Con meno lampi: i bagliori si accendono piano, la risposta a un ordine invece si deve vedere subito.
func _glow_at(kind: StringName, progress: float) -> float:
	return GENTLE_GLOW if kind in [&"order", &"refused"] else GENTLE_GLOW * sin(progress * PI)


## Il colore di un segno: con meno lampi resta debole.
func _tint(color: Color, alpha: float) -> Color:
	return Color(color, alpha * _glow)


## Becchino: un colpo di pala ad arco sul nemico, con la terra lanciata dal faro.
func _draw_shovel(at: Vector2, progress: float) -> void:
	var fade := 1.0 - progress * progress
	var out := at.normalized()
	var turn := lerpf(-1.3, 1.3, minf(1.0, progress * 2.5))
	draw_arc(at - out * 6.0, 14.0, out.angle() - 1.3, out.angle() + turn + 0.05, 10, _tint(BONE, fade), 3.0)
	for i in 4:
		var along := clampf(progress * 2.2 - i * 0.12, 0.0, 1.0)
		if along < 1.0:
			_dot(at * along + Vector2(0, -8.0 * sin(along * PI)), 3.0, _tint(EARTH.lightened(0.3), 0.9))


## Veggente: uno sguardo sottile che si fa più intenso a ogni colpo di seguito.
func _draw_gaze(at: Vector2, progress: float, power: float) -> void:
	var color := _tint(BONE, (1.0 - progress) * lerpf(0.65, 1.0, power))
	draw_line(LANTERN, at, color, lerpf(1.5, 3.5, power))
	draw_arc(at, lerpf(11.0, 7.0, progress), 0.0, TAU, 16, color, 1.0 + power)


## Guardiano: un raggio di luce largo quanto la fila che colpisce.
func _draw_beam(at: Vector2, progress: float) -> void:
	var half: float = Db.character(&"guardiano").mezza_larghezza_m * Arena.PX_PER_M
	var side := at.normalized().orthogonal() * half
	var fade := 1.0 - progress
	draw_colored_polygon(PackedVector2Array([
		LANTERN - side * 0.3, at - side, at + at.normalized() * half, at + side, LANTERN + side * 0.3,
	]), _tint(WARM, 0.5 * fade))
	draw_line(LANTERN, at, _tint(WARM.lightened(0.5), 0.9 * fade), 2.0)


func _draw_burst(at: Vector2, progress: float) -> void:
	var radius: float = Db.card(&"epitaffio").raggio_m * Arena.PX_PER_M
	draw_arc(at, radius * sqrt(progress), 0.0, TAU, 24, _tint(BONE, 1.0 - progress), 3.0 - 2.0 * progress)


func _draw_splinter(at: Vector2, progress: float) -> void:
	var tip := at.lerp(LANTERN, progress)
	draw_line(tip, tip + at.normalized() * 8.0, _tint(BONE, 1.0), 2.0)


func _draw_impact(at: Vector2, progress: float) -> void:
	for i in 5:
		var ray := Vector2.from_angle(at.angle() + (i - 2) * 0.5)
		var from := ray * (8.0 + 8.0 * progress)
		draw_line(from, from + ray * 5.0, _tint(BONE, 1.0 - progress), 2.0)


func _draw_clods(at: Vector2, progress: float, color: Color) -> void:
	for way in CLODS:
		_dot(at + Vector2(way.x * progress, way.y * sin(progress * PI)), 2.0, Color(color, 1.0 - progress))


## Un orlo di terra davanti ai piedi.
func _draw_pit(at: Vector2) -> void:
	draw_rect(Rect2(at.round() + Vector2(-PIT_HALF_PX, -2), Vector2(2.0 * PIT_HALF_PX, 4)), EARTH.darkened(0.55))
	for i in 5:
		_dot(at + Vector2(-8 + i * 4, -3 if i % 2 == 0 else -1), 3.0, EARTH)


func _dot(at: Vector2, side: float, color: Color) -> void:
	draw_rect(Rect2((at - Vector2(side, side) / 2.0).round(), Vector2(side, side)), color)
