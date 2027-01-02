class_name SongWaves
extends RefCounted
## Le onde della voce della Nenia: cerchi che partono dalla sua bocca mentre canta, e piegano ciò che attraversano. Li disegna
## hush.gdshader, insieme al grigio. Solo grafica.

## Quanti cerchi insieme, al massimo: tanti ne conosce lo shader.
const MOST := 8
## A che punto del canto parte ogni cerchio, da 0 a 1, e quanto è forte: di più dove comincia una nota.
const BEATS: Array[Vector2] = [
	Vector2(0.02, 1.0), Vector2(0.15, 0.6), Vector2(0.27, 0.45), Vector2(0.39, 1.0),
	Vector2(0.52, 0.6), Vector2(0.64, 1.0), Vector2(0.77, 0.7), Vector2(0.89, 0.5),
]
## Quanto passa almeno tra un cerchio e l'altro, in tempo vero: a ×1, da ×2 in su, e con meno lampi.
const GAP_S := 0.28
const FAST_GAP_S := 0.40
const GENTLE_GAP_S := 1.2
const PX_S := 150.0
const GENTLE_PX_S := 85.0
## Da dove parte, dove si è formato del tutto e dove si perde, in pixel dalla bocca.
const START_PX := 8.0
const FORMED_PX := 22.0
const REACH_PX := 300.0
const GENTLE_SEEN := 0.45
## Di quanti pixel sposta ciò che attraversa. Con meno lampi niente si piega.
const BEND_PX := 11.0
## Da qui in poi il canto è finito, anche se le regole se ne accorgono al passo dopo.
const OVER := 0.999
## La bocca, rispetto ai suoi piedi.
const MOUTH := Vector2(0.0, -26.0)

var gentle := false
## Raggio in pixel e forza di ogni cerchio, dal più vecchio.
var rings: Array[Vector2] = []

var _since_s := INF
var _next := 0
var _was_heard := false


## Il tempo vero. `share`: a che punto è il canto, 0 se è finito. Con `is_heard` falso tace, e di colpo non resta niente; ma
## con meno lampi le onde di un canto finito vanno ancora, e svaniscono insieme al grigio.
func advance(delta: float, share: float, is_heard: bool, speed: int) -> void:
	if not is_heard:
		_since_s = INF
		_was_heard = false
		if gentle and (share == 0.0 or share > OVER):
			_spread(delta)
		else:
			rings.clear()
		return
	_since_s += delta
	_spread(delta)
	if not _was_heard:
		# Un canto interrotto riprende da metà, e si vede subito.
		_was_heard = true
		_next = BEATS.find_custom(func(beat: Vector2) -> bool: return beat.x > share)
		if _next != 0:
			_start(1.0)
	while _next >= 0 and _next < BEATS.size() and share >= BEATS[_next].x:
		if _since_s >= gap_s(speed):
			_start(BEATS[_next].y)
		_next += 1


func gap_s(speed: int) -> float:
	return GENTLE_GAP_S if gentle else GAP_S if speed == 1 else FAST_GAP_S


## Per lo shader: raggio e quanto si vede, 0 dove non c'è un cerchio.
func shown() -> PackedVector2Array:
	var result := PackedVector2Array()
	for ring in rings:
		var left := pow(1.0 - ring.x / REACH_PX, 0.8) * smoothstep(START_PX, FORMED_PX, ring.x)
		result.append(Vector2(ring.x, ring.y * left * (GENTLE_SEEN if gentle else 1.0)))
	result.resize(MOST)
	return result


func _spread(delta: float) -> void:
	for i in rings.size():
		rings[i].x += delta * (GENTLE_PX_S if gentle else PX_S)
	rings = rings.filter(func(ring: Vector2) -> bool: return ring.x < REACH_PX)


func _start(strength: float) -> void:
	_since_s = 0.0
	if rings.size() < MOST:
		rings.append(Vector2(START_PX, strength))
