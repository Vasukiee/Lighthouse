class_name EnemyView
extends Node2D
## Un nemico sullo schermo: il corpo, che si vede solo alla luce, e gli occhi, sempre visibili.
## Corpo e occhi hanno fotogrammi della stessa misura: si muovono e si girano insieme.

## Uguale per tutti i nemici: Arena ci scrive centro e raggio della luce.
const BODY_MATERIAL: ShaderMaterial = preload("res://view/body_material.tres")
const ART_PATH := "res://art/%s_%s.png"
## Durata, in secondi, di ogni tratto degli occhi che si aprono a turno e poi restano aperti.
const OPENING_S := 0.35
const ALL_OPEN_S := 2.0
## Scatti di lato della larva, in pixel, uno ogni DART_S.
const DARTS: Array[float] = [0.0, 0.0, 2.0, 1.0, 1.0, -1.0, -2.0, -2.0, 0.0, 1.0]
const DART_S := 0.12
## Movimenti che chiudono qualche occhio.
const CLOSING: Array[StringName] = [&"battito_lento", &"uno_si_spegne", &"si_aprono_a_turno"]

var kind: StringName

var _movement: StringName

@onready var body: Sprite2D = $Body
@onready var eyes: Sprite2D = $Eyes


## Va chiamato quando il nodo è già nella scena.
func setup(new_kind: StringName) -> void:
	kind = new_kind
	body.texture = load(ART_PATH % [kind, "corpo"])
	eyes.texture = load(ART_PATH % [kind, "occhi"])
	@warning_ignore("integer_division")
	eyes.hframes = eyes.texture.get_width() / (body.texture.get_width() / body.hframes)
	var data := Db.boss(kind) if kind in Db.ids(&"boss") else Db.enemy(kind)
	_movement = data.occhi.movimento
	animate(0.0)


## I disegni guardano a destra: chi sta a destra del faro si gira verso sinistra.
func face_tower() -> void:
	body.flip_h = position.x > 0.0
	eyes.flip_h = body.flip_h


## Fotogramma della camminata.
func walk(step: int) -> void:
	body.frame = posmod(step, body.hframes)


## Muove gli occhi. I sobbalzi spostano tutto il nemico, così gli occhi restano al loro posto.
## Con `keep_open` nessun occhio si chiude: in anteprima lampeggiano già tutti insieme.
func animate(time: float, keep_open := false) -> void:
	var frame := 0
	var offset := Vector2.ZERO
	match _movement:
		&"battito_lento":
			var t := fposmod(time, 4.4)
			frame = 1 if t < 0.1 or t >= 0.28 and t < 0.38 else 2 if t < 0.28 else 0
		&"uno_si_spegne":
			var t := fposmod(time, 3.1)
			frame = int(t < 0.12 or t >= 0.25 and t < 0.32 or t >= 0.45 and t < 1.1)
		&"si_aprono_a_turno":
			var t := fposmod(time, ALL_OPEN_S + OPENING_S * (eyes.hframes - 1)) - ALL_OPEN_S
			frame = 0 if t < 0.0 else 1 + int(t / OPENING_S)
		&"tremolio":
			frame = int(time * 10.0)
		&"nuoto_in_cerchio":
			frame = int(time * 9.0)
		&"sobbalzo":
			offset.y = -2.5 * absf(sin(time * 9.0))
		&"guizzo":
			offset.x = DARTS[int(time / DART_S) % DARTS.size()]
	if keep_open and _movement in CLOSING:
		frame = 0
	eyes.frame = frame % eyes.hframes
	eyes.position = offset
	body.position = offset
