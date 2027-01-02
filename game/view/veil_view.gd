class_name VeilView
extends Node2D
## Chi sta nel velo della Nenia. Gli occhi di chi è caduto si vedono sempre, anche al buio: si chiudono, ci scivolano dentro, e mentre
## lei canta si riaprono uno dopo l'altro. Dicono quanto manca a che si rialzino. La stoffa fa parte di lei, vedi WaxView.
## Solo grafica: legge e non decide nulla.

## Dove stanno gli occhi sulla stoffa stesa a terra, in pixel dal centro di lei, dal primo caduto; lei guarda a destra. In più di
## dieci non si sono mai visti: oltre questi, nel velo c'è qualcuno che non si vede.
const SPOTS: Array[Vector2] = [
	Vector2(-30, 22), Vector2(30, 22), Vector2(-18, 30), Vector2(18, 30), Vector2(-42, 22), Vector2(42, 22),
	Vector2(-6, 30), Vector2(6, 30), Vector2(-30, 30), Vector2(30, 30), Vector2(-42, 30), Vector2(42, 30),
]
## Quanto ci mette chi cade a chiudere gli occhi e a scivolare al suo posto, in secondi, e in che parte del tempo li chiude.
const SLIDE_S := 0.9
const CLOSED_AT := 0.35
## La fine, in secondi veri: chi aveva rialzato si ricorica uno alla volta, e poi chiude gli occhi lei. È la stessa a ogni velocità.
const PART_S := 4.0
## Quanto si aspetta prima di dire com'è andato il round: la stoffa è caduta, e la maschera chiude gli occhi mentre si legge.
const FALLEN_S := 1.8
## In che parte della fine comincia a cadere l'ultimo velo.
const LAST_LIES_AT := 0.5
## Ogni occhio è di tre quadretti, con un filo scuro attorno: la stoffa è grigia, e da soli si perderebbero.
const AROUND := Color("0d1115", 0.85)

var gentle := false

var _at := Vector2.ZERO
var _flip := false
var _fallen: Array[StringName] = []
## Per ogni caduto che ci sta scivolando: da dove, e da quanto. Chi c'era già non ha bisogno di arrivare.
var _arriving: Dictionary[int, Vector3] = {}
var _song := 0.0
var _is_singing := false
## Da quanto è caduta, INF se è in piedi.
var _parting_s := INF


## Com'è adesso. `her` è il suo disegno.
func follow(veil: Veil, her: EnemyView) -> void:
	_at = her.position.round()
	_flip = her.body.flip_h
	_fallen.assign(veil.fallen)
	_is_singing = veil.singer.is_singing
	_song = veil.song_share()
	queue_redraw()


## Il caduto numero `i` ci entra adesso, da dove stava.
func receive(i: int, from: Vector2) -> void:
	_arriving[i] = Vector3(from.x, from.y, 0.0)


## Si sono rialzati tutti.
func empty() -> void:
	_arriving.clear()


## È caduta: da qui va da sé.
func part() -> void:
	_parting_s = 0.0
	_is_singing = false


func is_parting() -> bool:
	return _parting_s < INF


## Il tempo vero; `haste` è quanto corre chi ci scivola dentro. Vero quando non c'è più niente da vedere.
func advance(delta: float, haste := 1.0) -> bool:
	for i: int in _arriving.keys():
		_arriving[i].z += delta * haste / SLIDE_S
		if _arriving[i].z >= 1.0:
			_arriving.erase(i)
	if not is_parting():
		return false
	_parting_s += delta
	queue_redraw()
	return _parting_s >= PART_S


## Dove sta nel velo il caduto numero `i`, dal centro di lei.
func place(i: int) -> Vector2:
	return Vector2(-SPOTS[i].x if _flip else SPOTS[i].x, SPOTS[i].y)


## Dove sono adesso i suoi occhi: al suo posto, o per strada.
func eyes_at(i: int) -> Vector2:
	var to := _at + place(i)
	if i not in _arriving:
		return to
	return Vector2(_arriving[i].x, _arriving[i].y).lerp(to, smoothstep(CLOSED_AT, 1.0, _arriving[i].z))


## Vero se gli occhi del caduto numero `i` sono aperti: appena caduto, o quando il canto è arrivato a lui.
func is_open(i: int) -> bool:
	return i < open_count() or i in _arriving and _arriving[i].z < CLOSED_AT


## Quanti nel velo hanno già gli occhi aperti.
func open_count() -> int:
	return ceili(_song * mini(_fallen.size(), SPOTS.size())) if _is_singing else 0


func _draw() -> void:
	var count := mini(_fallen.size(), SPOTS.size())
	for i in count:
		var alpha := 1.0
		if is_parting():
			alpha = 1.0 - smoothstep(0.0, 0.3, _parting_s - LAST_LIES_AT * PART_S * i / count)
		if alpha > 0.0:
			_draw_pair(eyes_at(i).round(), Color(_eye_colour(_fallen[i]), alpha), is_open(i))


func _draw_pair(at: Vector2, colour: Color, is_open_now: bool) -> void:
	var around := Color(AROUND, AROUND.a * colour.a)
	draw_rect(Rect2(at + Vector2(-5, -2), Vector2(10, 5)) if is_open_now else Rect2(at + Vector2(-5, -1), Vector2(10, 4)), around)
	for x: float in [-4.0, 1.0]:
		if is_open_now:
			draw_rect(Rect2(at + Vector2(x, -1), Vector2(3, 3)), colour)
		else:
			draw_rect(Rect2(at + Vector2(x, 0), Vector2.ONE), colour)
			draw_rect(Rect2(at + Vector2(x + 1, 1), Vector2.ONE), colour)
			draw_rect(Rect2(at + Vector2(x + 2, 0), Vector2.ONE), colour)


static func _eye_colour(kind: StringName) -> Color:
	return Color(Db.enemy(kind).occhi.colore as String)
