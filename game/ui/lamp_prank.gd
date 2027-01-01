class_name LampPrank
extends Control
## Chi insiste a toccare il faro del menu lo spegne: nel buio si aprono degli occhi, poi la luce torna. Sta sopra il faro
## e sente solo i tocchi che cadono lì. Chi lo usa imposta `arena`, `light_m`, `kinds` e `gentle`.

const TAPS := 7
const GAP_S := 0.6
## Dopo, per tanto, non succede più.
const REST_S := 60.0
## Quando, dall'ultimo tocco: la luce è spenta, si aprono gli occhi, si chiudono, la luce torna, è finita.
const DARK_S := 0.35
const OPEN_S := 1.35
const SHUT_S := 2.9
const RELIT_S := 3.4
const END_S := 4.0
## Con meno lampi la luce cala più piano e gli occhi sfumano.
const GENTLE_DARK_S := 1.0
const FADE_S := 0.35
## Tra il primo paio che si apre e l'ultimo.
const SPREAD_S := 0.5
const LEAST_EYES := 4
const MOST_EYES := 6
## Dove stanno, in pixel dal faro: al buio ma sull'isola.
const RING := Vector2(44.0, 100.0)
const TRIES := 40
const MARGIN_PX := 8.0
## La torre non si copre.
const TOWER_BOX := Rect2(-14, -20, 28, 36)

var arena: Arena
var light_m := 0.0
## Le creature già scoperte: solo loro guardano.
var kinds: Array[StringName] = []
var gentle := false
var rng := RandomNumberGenerator.new()

var _taps := 0
var _since_tap := INF
## Da quanto è cominciato, INF se no.
var _t := INF
var _rest := 0.0
var _eyes: Array[EnemyView] = []


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap()


func _process(delta: float) -> void:
	advance(delta)


func is_on() -> bool:
	return _t < INF


func tap() -> void:
	if is_on() or _rest > 0.0:
		return
	_taps = _taps + 1 if _since_tap <= GAP_S else 1
	_since_tap = 0.0
	if _taps == TAPS:
		_taps = 0
		_t = 0.0
		_place_eyes()


func advance(delta: float) -> void:
	_since_tap += delta
	_rest = maxf(0.0, _rest - delta)
	if not is_on():
		return
	_t += delta
	if _t >= END_S:
		_t = INF
		_rest = REST_S
	_show()


## Quanto fa luce il faro, da 0 a 1.
func burning() -> float:
	if not is_on():
		return 1.0
	if _t < RELIT_S:
		return 1.0 - smoothstep(0.0, GENTLE_DARK_S if gentle else DARK_S, _t)
	return smoothstep(RELIT_S, END_S, _t)


## Gli occhi che si vedono adesso.
func open_eyes() -> Array[EnemyView]:
	return _eyes.filter(func(view: EnemyView) -> bool: return view.visible)


func _show() -> void:
	var left := burning()
	arena.set_light(light_m * left)
	arena.show_look("burning", left)
	if left == 1.0:
		arena.tower.texture = TowerUpgrades.PLAIN
		arena.tower.offset = Vector2.ZERO
	else:
		arena.upgrades.show_tower(&"fioco" if left > 0.5 else &"brace" if left > 0.0 else &"buio")
	for i in _eyes.size():
		var open_at := OPEN_S + SPREAD_S * i / _eyes.size()
		_eyes[i].visible = is_on() and _t >= open_at and _t < SHUT_S
		_eyes[i].modulate.a = clampf(minf(_t - open_at, SHUT_S - _t) / FADE_S, 0.0, 1.0) if gentle else 1.0


## Le stesse viste ogni volta, in posti nuovi. Nessuna sopra un'altra.
func _place_eyes() -> void:
	if kinds.is_empty():
		return
	if _eyes.is_empty():
		for i in rng.randi_range(LEAST_EYES, MOST_EYES):
			_eyes.append(arena.add_eyes(kinds[rng.randi_range(0, kinds.size() - 1)]))
	var taken: Array[Rect2] = [TOWER_BOX]
	var turn := rng.randf() * TAU
	for i in _eyes.size():
		var view := _eyes[i]
		view.visible = false
		var region := EnemyView.eyes_texture(view.kind).region
		for attempt in TRIES:
			var angle := turn + TAU * (i + rng.randf_range(-0.35, 0.35)) / _eyes.size()
			var at := (Vector2.from_angle(angle) * rng.randf_range(RING.x, RING.y)).round()
			var size_px := region.size + Vector2.ONE * MARGIN_PX
			var box := Rect2(at - size_px / 2.0, size_px)
			if attempt < TRIES - 1 and taken.any(func(other: Rect2) -> bool: return other.intersects(box)):
				continue
			taken.append(box)
			view.position = at
			view.face_tower()
			# Nel punto scelto sta il centro degli occhi, non del corpo.
			var off := region.get_center() - view.eyes.get_rect().size / 2.0
			view.position -= (Vector2(-off.x, off.y) if view.eyes.flip_h else off).round()
			break
