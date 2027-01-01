class_name Ticker
extends RefCounted
## Trasforma il tempo reale in passi di combattimento. Velocità e fotogrammi non cambiano l'esito:
## decidono solo quando si fa ogni passo.

const SPEEDS: Array[int] = [1, 2, 4]
## Tempo reale massimo per chiamata: dopo uno scatto il resto si scarta.
const MAX_DELTA_S := 0.25

## Una di SPEEDS.
var speed := 1
var paused := false

## Tempo di gioco non ancora diventato un passo.
var _pending := 0.0


## Il tempo di gioco già passato dopo l'ultimo passo.
func ahead_s() -> float:
	return _pending


## Esegue i passi dovuti e restituisce la frazione, da 0 a 1, già trascorsa del prossimo:
## è l'`alpha` di Arena.sync().
func advance(c: Combat, delta: float) -> float:
	if not paused:
		_pending += minf(delta, MAX_DELTA_S) * speed
	while _pending >= Combat.TICK - Combat.EPSILON and not c.finished:
		c.step()
		_pending -= Combat.TICK
	if c.finished:
		_pending = 0.0
		return 1.0
	return clampf(_pending / Combat.TICK, 0.0, 1.0)
