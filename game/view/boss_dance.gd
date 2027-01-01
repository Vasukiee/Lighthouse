class_name BossDance
extends Node2D
## Un boss che balla: una volta su cento arriva con un brano disco, e non cambia nient'altro. I suoi disegni stanno sopra
## quelli di sempre, che intanto si fanno trasparenti: misure, piedi e segni restano quelli normali. Lo crea EnemyView.

const CHANCE := 0.01
## Per le prove: balla chiunque sappia farlo.
const ALWAYS := "--disco"
## Chi sa ballare, e con quale brano.
const SONGS: Dictionary[StringName, StringName] = {
	&"palombaro": &"disco/palombaro", &"soffio": &"disco/soffio", &"banco": &"disco/banco", &"relitto": &"disco/relitto",
}
## Il Relitto affondato ne ha un altro: una battuta per ogni oblò che si accende.
const AT_SEA := &"disco/relitto_oblo"
## Di quanto può andare fuori tempo con gli oblò, in secondi, prima che lo si riporti a posto.
const SLACK_S := 0.07
## Brano → quanto dura un battito.
const BEATS_S: Dictionary[StringName, float] = {
	&"disco/palombaro": 60.0 / 114.0, &"disco/soffio": 60.0 / 124.0, &"disco/banco": 0.5, &"disco/relitto": 60.0 / 118.0,
	AT_SEA: 0.625,
}
## Quanti battiti dura un giro di ballo.
const TURN := 8
## Boss → i fotogrammi del ballo, uno dopo l'altro per un giro, e quanti ce ne sono nel disegno.
const STEPS: Dictionary[StringName, Array] = {
	&"palombaro": [0, 1, 2, 3, 0, 1, 2, 3, 4, 5, 6, 7, 4, 6, 4, 8],
	&"soffio": [0, 1, 2, 3, 4, 5, 4, 6, 7, 7, 8, 8, 9, 10, 11, 11],
	&"banco": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
	&"relitto": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
}
const FRAMES: Dictionary[StringName, int] = {&"palombaro": 9, &"soffio": 12, &"banco": 16, &"relitto": 16}
## Gli occhi di chi con gli occhi dice qualcosa restano i suoi: a ogni fotogramma si spostano di tanto, in quadretti. Gli altri
## ne hanno di disegnati.
const EYES_AT: Dictionary[StringName, Array] = {
	&"soffio": [
		Vector2i(-3, 0), Vector2i(-3, 0), Vector2i(3, 0), Vector2i(3, 0), Vector2i(0, 4), Vector2i(2, 4), Vector2i(-2, 4),
		Vector2i(5, 0), Vector2i(-5, 0), Vector2i(4, 1), Vector2i(-4, 1), Vector2i(0, -3),
	],
	&"banco": [
		Vector2i(0, 2), Vector2i(1, -1), Vector2i(2, -3), Vector2i(2, -1), Vector2i(2, 2), Vector2i(2, -1), Vector2i(2, -3),
		Vector2i(1, -1), Vector2i(0, 2), Vector2i(-1, -1), Vector2i(-2, -3), Vector2i(-2, -1), Vector2i(-2, 2), Vector2i(-2, -1),
		Vector2i(-2, -3), Vector2i(-1, -1),
	],
	&"relitto": [
		Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO,
		Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO, Vector2i.ZERO,
	],
}
const ART_PATH := "res://art/ballo_%s_%s.png"

static var always := ALWAYS in OS.get_cmdline_user_args()

var _kind: StringName
var _body := Sprite2D.new()
## Solo di chi ha gli occhi disegnati con il ballo.
var _eyes: Sprite2D


## Vero se questo boss, in questo round, arriva ballando. Dipende solo dalla partita: ripresa a metà, balla ancora.
static func is_on(s: RunState, kind: StringName) -> bool:
	if kind not in SONGS:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([s.seed, s.night, s.round, kind, "disco"])
	return always or rng.randf() < CHANCE


## Fa ballare chi deve tra i disegni `views` di un combattimento, a `song_s` secondi dall'inizio del brano.
## Restituisce il brano, &"" se non balla nessuno. In due ballano sullo stesso, quello di chi è arrivato prima.
static func follow(c: Combat, views: Dictionary[int, EnemyView], song_s: float) -> StringName:
	if c is Duel:
		return &""
	var dancers := c.enemies.filter(func(e: Enemy) -> bool: return e.is_boss and is_on(c.state, e.kind))
	var song := &""
	if not c.finished and not dancers.is_empty():
		song = AT_SEA if dancers[0].is_sunk else SONGS[dancers[0].kind]
	for e: Enemy in dancers:
		if e.uid not in views:
			continue
		if song == &"":
			views[e.uid].stop_dancing()
		else:
			views[e.uid].dance(turns(song, song_s))
	return song


## Quanti giri di ballo ha già fatto chi balla su questo brano.
static func turns(song: StringName, song_s: float) -> float:
	return song_s / (BEATS_S[song] * TURN) if song != &"" else 0.0


## Dove dev'essere il brano AT_SEA, che adesso è a `song_s`, perché il prossimo oblò si accenda all'inizio di una battuta. Va
## fuori tempo solo chi cambia velocità o mette in pausa: allora riprende dalla battuta di quell'oblò, altrimenti resta dov'è.
## `away_s` è da quanto il Relitto è al largo, in secondi di gioco, e `bar_s` ogni quanto si accende un oblò.
static func in_step(song_s: float, away_s: float, bar_s: float, speed: int) -> float:
	# A ×2 in una battuta se ne accendono due, a ×4 quattro: sempre su un battito.
	var every_s := bar_s / speed
	var left_s := every_s - fposmod(away_s, bar_s) / speed
	var off_s := fposmod(song_s + left_s + every_s / 2.0, every_s) - every_s / 2.0
	return song_s if absf(off_s) <= SLACK_S else (floorf(away_s / bar_s) + 1.0) * bar_s - left_s


func setup(view: EnemyView) -> void:
	_kind = view.kind
	_dress(_body, view.body, view.look, "corpo")
	if _kind not in EYES_AT:
		_eyes = Sprite2D.new()
		_dress(_eyes, view.eyes, view.look, "occhi")


## Il passo di questo momento, al posto del disegno di `view`: `turns` sono i giri di ballo già fatti. Se l'amo l'ha appena
## sorpreso resta di sasso com'è di solito. Va chiamato una volta sola dopo ogni EnemyView.animate().
func show_at(turns: float, view: EnemyView) -> void:
	visible = not view.is_startled()
	view.body.self_modulate.a = float(not visible)
	if _eyes != null:
		view.eyes.self_modulate.a = float(not visible)
	if not visible:
		return
	var steps: Array = STEPS[_kind]
	var frame: int = steps[int(fposmod(turns, 1.0) * steps.size())]
	_follow(_body, view.body, frame)
	if _eyes != null:
		_follow(_eyes, view.eyes, frame)
	else:
		view.eyes.position += offset(view.eyes.flip_h)


## Di quanto il passo di adesso sposta il corpo, in pixel: lo dicono gli occhi, per chi si muove tutto d'un pezzo.
func offset(flip: bool) -> Vector2:
	if _kind not in EYES_AT:
		return Vector2.ZERO
	var at: Vector2i = EYES_AT[_kind][_body.frame]
	return Vector2(-at.x if flip else at.x, at.y)


## Torna a vedersi il disegno di sempre.
func leave(view: EnemyView) -> void:
	view.body.self_modulate.a = 1.0
	view.eyes.self_modulate.a = 1.0


## Come EnemyView.silhouette(), mentre balla.
func silhouette(view: EnemyView) -> Array:
	var size := _body.get_rect().size
	return [_body.texture, Rect2(Vector2(_body.frame * size.x, 0), size), view.position + _body.position - size / 2.0, _body.flip_h]


func _dress(sprite: Sprite2D, usual: Sprite2D, look: StringName, part: String) -> void:
	sprite.texture = load(ART_PATH % [look, part])
	sprite.hframes = FRAMES[_kind]
	sprite.material = usual.material
	sprite.z_index = usual.z_index
	add_child(sprite)


static func _follow(sprite: Sprite2D, usual: Sprite2D, frame: int) -> void:
	sprite.frame = frame
	sprite.visible = usual.visible
	sprite.flip_h = usual.flip_h
	sprite.position = usual.position
	sprite.modulate = usual.modulate
