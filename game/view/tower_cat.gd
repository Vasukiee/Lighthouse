class_name TowerCat
extends Sprite2D
## Il gatto del faro: in certi round dorme sul barile della Riserva. Toccato fa le fusa, e chi insiste lo offende fino alla fine
## del round. Si tocca solo in preparazione, quando un tocco sul campo non dà ordini. Solo grafica: non cambia niente.

## Cominciano le fusa, e quando smettono di colpo.
signal purred
signal hushed

const PICTURE: Texture2D = preload("res://art/uovo_gatto.png")
const FRAMES := 8
## Da quali fotogrammi comincia ogni posa: ne ha due.
const SLEEP := 0
const LOOK := 2
const PURR := 4
const SULK := 6
const CHANCE := 0.25
## Per le prove: c'è sempre, se c'è un barile.
const ALWAYS := "--gatto"
## Dove posa, dal centro del faro, per ogni aspetto della Riserva: il coperchio del barile più in vista.
const SEATS: Array[Vector2] = [Vector2(17.0, 6.0), Vector2(17.0, 6.0), Vector2(21.0, -1.0)]
## Dove si tocca, attorno a dove posa: un dito è più grande di un gatto.
const TOUCH := Rect2(-16.0, -20.0, 32.0, 30.0)
## Ogni quanto cambia fotogramma, per posa.
const BREATH_S := 1.2
const TAIL_S := 0.45
const PURR_S := 2.3
## Per quanto guarda un boss che arriva.
const LOOK_S := 3.5
## Quanti tocchi, senza una pausa di PATIENCE_S, sono troppi.
const TOO_MANY := 5
const PATIENCE_S := 2.5
const FADE_S := 0.5

static var always := ALWAYS in OS.get_cmdline_user_args()

var is_here := false
var is_sulking := false

## Il round di cui è l'umore.
var _round := []
## I boss che ha già visto arrivare.
var _seen: Dictionary[int, bool] = {}
var _t := 0.0
var _purr_left := 0.0
var _look_left := 0.0
var _look_at := LOOK
var _taps := 0
var _patience_left := 0.0


func _init() -> void:
	texture = PICTURE
	hframes = FRAMES
	offset = Vector2(0.0, -PICTURE.get_height() / 2.0)
	modulate.a = 0.0


## Vero se in questo round c'è. Dipende solo dalla partita: ripresa a metà, c'è ancora.
static func comes(s: RunState) -> bool:
	if s.is_vigil() or s.upgrades.get(&"riserva", 0) == 0:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([s.seed, s.night, s.round, "gatto"])
	return always or rng.randf() < CHANCE


## Da chiamare a ogni fotogramma finché il round non è finito. `c` è null in preparazione.
func follow(s: RunState, c: Combat) -> void:
	var now := [s.seed, s.night, s.round]
	if now != _round:
		_round = now
		is_sulking = false
		_seen.clear()
		_taps = 0
		_purr_left = 0.0
		_look_left = 0.0
	is_here = comes(s) and not c is Duel
	if not is_here:
		return
	position = SEATS[TowerUpgrades.stage(s.upgrades[&"riserva"]) - 1]
	if c == null:
		return
	for e in c.enemies:
		if e.is_boss and e.uid not in _seen:
			_seen[e.uid] = true
			_look_left = LOOK_S
			_look_at = LOOK + int(cos(e.angle) > 0.0)


## Se ne va: il resto lo fa advance().
func leave() -> void:
	is_here = false


func advance(delta: float) -> void:
	modulate.a = move_toward(modulate.a, float(is_here), delta / FADE_S)
	_t += delta
	_purr_left = maxf(0.0, _purr_left - delta)
	_look_left = maxf(0.0, _look_left - delta)
	_patience_left = maxf(0.0, _patience_left - delta)
	if _patience_left == 0.0:
		_taps = 0
	if is_sulking:
		frame = SULK + int(_t / TAIL_S) % 2
	elif _purr_left > 0.0:
		frame = PURR + int(_t / TAIL_S) % 2
	elif _look_left > 0.0:
		frame = _look_at
	else:
		frame = SLEEP + int(_t / BREATH_S) % 2


## Un tocco sul campo in preparazione, in unità dal centro del faro. Vero se era per lui.
func tap(at: Vector2) -> bool:
	if not is_here or not TOUCH.has_point(at - position):
		return false
	_taps += 1
	_patience_left = PATIENCE_S
	if is_sulking:
		return true
	if _taps >= TOO_MANY:
		is_sulking = true
		_purr_left = 0.0
		hushed.emit()
	elif _purr_left == 0.0:
		_purr_left = PURR_S
		_t = 0.0
		purred.emit()
	return true
