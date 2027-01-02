class_name BossDeath
extends Node2D
## Un boss che muore a modo suo, al posto del suo disegno. Fa scorrere fotogrammi già pronti, che si rifanno con
## tools/make_deaths.gd. Dura in tempo vero anche a ×4 e non ferma nulla.
## Al buio non cambia: corpo e nero hanno il materiale dei corpi, o del Relitto, e la nebbia li copre; e gli occhi si vedono sempre.

const FPS := 20.0
## Secondi veri. Ogni aspetto ha la sua morte, vedi EnemyView.LOOKS: il Palombaro muore solo a casco rotto. Il Relitto
## intero non muore: affonda.
const DURATIONS: Dictionary[StringName, float] = {
	&"palombaro_rotto": 1.4, &"soffio": 1.3, &"banco": 1.35, &"banco_meta": 1.1, &"banco_quarto": 0.9, &"relitto": 1.4, &"relitto_squarciato": 1.5,
}
## Chi si sparge ha un disegno per ogni direzione del faro, in gradi: di là va meno lontano, o sembrerebbe un
## attacco. Il disegno guarda a destra, quindi il faro è sempre tra -90 e 90.
const TOWER_SIDES: Dictionary[StringName, Array] = {
	&"banco": [-60, 0, 60], &"banco_meta": [-60, 0, 60], &"banco_quarto": [-60, 0, 60],
}
const PATH := "res://art/morte_%s"
## Sopra il bagliore della luce, come il faro: sotto, il nero diventerebbe del colore della terra.
const BLACK_Z := -1

## Nome del disegno → [Texture2D, DeathFrames]. Restano caricati: a metà di un combattimento non si aspetta.
static var _loaded: Dictionary[String, Array] = {}

## L'aspetto che aveva.
var kind: StringName
var _frames: DeathFrames
var _time := 0.0
var _flip := false
var _sprites: Array[Sprite2D] = []


static func has(what: StringName) -> bool:
	return what in DURATIONS


## I nomi di tutti i disegni di un boss.
static func names(what: StringName) -> Array[String]:
	var result: Array[String] = []
	if what not in TOWER_SIDES:
		result.append(String(what))
	else:
		for i in TOWER_SIDES[what].size():
			result.append("%s_%d" % [what, i])
	return result


## Carica i disegni prima che servano.
static func prepare(what: StringName) -> void:
	for id in names(what):
		if id not in _loaded:
			_loaded[id] = [load(PATH % id + ".png"), load(PATH % id + ".tres")]


static func frame_count(what: StringName) -> int:
	return roundi(DURATIONS[what] * FPS)


## `view` è chi muore: qui se ne prendono verso e materiale. Va messo dentro di lui.
func setup(view: EnemyView) -> void:
	kind = view.look
	_flip = view.body.flip_h
	prepare(kind)
	var to_tower := -view.position
	var id := names(kind)[_side(Vector2(-to_tower.x if _flip else to_tower.x, to_tower.y))]
	_frames = _loaded[id][1]
	# Pixel interi: il boss può essersi fermato a metà di uno.
	position = view.position.round() - view.position
	for layer: DeathFrames.Layer in DeathFrames.Layer.values():
		var sprite := Sprite2D.new()
		sprite.texture = _loaded[id][0]
		sprite.region_enabled = true
		sprite.centered = false
		sprite.flip_h = _flip
		if layer != DeathFrames.Layer.EYES:
			sprite.material = view.body.material if layer == DeathFrames.Layer.BODY else EnemyView.BODY_MATERIAL
			sprite.z_index = view.body.z_index if layer == DeathFrames.Layer.BODY else BLACK_Z
		add_child(sprite)
		_sprites.append(sprite)
	_show_frame()


## Vero quando è finita. `tint` è il lampo dell'ultimo colpo, che sfuma anche qui.
func advance(delta: float, tint := Color.WHITE) -> bool:
	_time += delta
	_sprites[DeathFrames.Layer.BODY].modulate = tint
	_show_frame()
	return _time >= DURATIONS[kind]


## Nei round del Cieco si vedono solo gli occhi: la sagoma la disegna EchoWave.
func hide_body() -> void:
	for layer: DeathFrames.Layer in DeathFrames.Layer.values():
		if layer != DeathFrames.Layer.EYES:
			_sprites[layer].self_modulate.a = 0.0


## Il ritaglio del corpo che si vede adesso: disegno, pezzo del disegno e angolo in alto, dal boss.
func silhouette() -> Array:
	var sprite := _sprites[DeathFrames.Layer.BODY]
	return [sprite.texture, sprite.region_rect if sprite.visible else Rect2(), position + sprite.position, _flip]


## Quanti secondi mancano alla fine.
func left_s() -> float:
	return maxf(0.0, DURATIONS[kind] - _time)


func _show_frame() -> void:
	var frame := mini(int(_time * FPS), _frames.count - 1)
	for layer in _sprites.size():
		var region := _frames.region(layer, frame)
		var sprite := _sprites[layer]
		sprite.visible = region.has_area()
		sprite.region_rect = region
		var at := _frames.place(layer, frame)
		sprite.position = Vector2(-at.x - region.size.x if _flip else at.x, at.y)


func _side(to_tower: Vector2) -> int:
	var sides: Array = TOWER_SIDES.get(kind, [0])
	var best := 0
	for i in sides.size():
		if absf(rad_to_deg(to_tower.angle()) - sides[i]) < absf(rad_to_deg(to_tower.angle()) - sides[best]):
			best = i
	return best
