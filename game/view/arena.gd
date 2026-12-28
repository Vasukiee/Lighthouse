class_name Arena
extends Node2D
## Il campo di gioco: faro, buio e nemici. Legge il combattimento e non decide nulla.
## L'origine è il centro del faro: chi la usa la sposta dove vuole, la nebbia copre comunque lo schermo.
## I piani (z_index) sono negativi, così l'interfaccia nella stessa scena resta sopra:
## corpi -3, nebbia -2, faro e segni degli attacchi -1, occhi 0.

const PX_PER_M := 12.0
## Fotogrammi di camminata per ogni metro percorso.
const STEPS_PER_M := 3.0
## Sfasamento tra un nemico e l'altro, perché non sbattano gli occhi insieme.
const PHASE_S := 0.73
## Anteprima: posti fissi, tutti oltre la luce più larga. Gradi dal lato d'arrivo e metri dal faro.
const PREVIEW_PLACES: Array[Vector2] = [
	Vector2(-27.0, 10.6), Vector2(17.0, 10.6), Vector2(-17.0, 13.2), Vector2(27.0, 13.2),
]
const PREVIEW_BOSS_PLACE := Vector2(0.0, 12.4)
const PREVIEW_ON_S := Vector2(0.3, 0.8)
const PREVIEW_OFF_S := Vector2(0.6, 1.6)
## Con meno lampi: quanto ci mettono gli occhi a sfumare, e quante volte più a lungo restano così.
const GENTLE_FADE_S := 0.8
const GENTLE_SLOWDOWN := 3.0

## Il faro colpito trema: pixel, scosse al secondo e durata.
const SHAKE_PX := 2.0
const SHAKES_PER_S := 14.0
const SHAKE_S := 0.3
const TOWER_HIT_COLOR := Color(2.2, 2.2, 2.4)

const ENEMY_SCENE: PackedScene = preload("res://view/enemy_view.tscn")

## uid del nemico → EnemyView.
var views: Dictionary[int, EnemyView] = {}
var preview_views: Array[EnemyView] = []

## Per chi è infastidito dai lampi: gli occhi in anteprima sfumano, e niente bagliori improvvisi.
var gentle := false:
	set(value):
		gentle = value
		effects.gentle = value
		for view: EnemyView in views.values() + preview_views + _dying:
			view.gentle = value

var _combat: Combat
## Chi è appena morto e si sta spegnendo.
var _dying: Array[EnemyView] = []
## Da 1, faro appena colpito, a 0.
var _shake := 0.0
var _time := 0.0
## Quali viste in anteprima sono accese, anche se stanno ancora sfumando.
var _lit: Array[bool] = []
## Quanto manca al prossimo cambio, acceso o spento, di ogni vista in anteprima.
var _blink_left := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()

@onready var fog: ColorRect = $Fog
@onready var tower: Sprite2D = $Tower
@onready var effects: Effects = $Effects
@onready var _enemies: Node2D = $Enemies
@onready var _fog_material: ShaderMaterial = fog.material


func _ready() -> void:
	for shader_material: ShaderMaterial in [_fog_material, EnemyView.BODY_MATERIAL]:
		shader_material.set_shader_parameter("edge_px", Db.rules().luce.bordo_m * PX_PER_M)
	set_light(Db.rules().luce.regolabile_max_m)
	set_notify_transform(true)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _process(delta: float) -> void:
	advance(delta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and is_node_ready():
		_layout()


## Collega un combattimento e toglie l'anteprima. Poi va chiamato sync() a ogni fotogramma.
func bind(c: Combat) -> void:
	_clear()
	_combat = c


## Mostra gli occhi del primo gruppo: `p` viene da RoundGen.preview(). Le paia sono sempre quattro,
## perché il numero vero non si deve capire. Con un dizionario vuoto non si vede nulla.
func show_preview(p: Dictionary) -> void:
	_clear()
	_combat = null
	if p.is_empty():
		return
	# Stessa anteprima, stesso ritmo.
	_rng.seed = hash(p)
	for i in PREVIEW_PLACES.size():
		_add_preview(p.kinds[i % p.kinds.size()], p.side, PREVIEW_PLACES[i])
	if p.boss != &"":
		_add_preview(p.boss, p.side, PREVIEW_BOSS_PLACE)


## Raggio della luce, in metri. Nel buio i segni a terra non restano, anche se il combattimento è fermo.
func set_light(m: float) -> void:
	for shader_material: ShaderMaterial in [_fog_material, EnemyView.BODY_MATERIAL]:
		shader_material.set_shader_parameter("light_px", m * PX_PER_M)
	effects.set_light(m * PX_PER_M)


## Mostra ciò che è successo: `events` viene da Combat.events. Va chiamato prima di sync(), che
## toglie i morti: così si sa ancora dov'erano.
func react(events: Array[Dictionary]) -> void:
	# Chi è attivo firma anche i danni delle esplosioni: tra l'esplosione di un nemico e la sua morte
	# i colpi non sono attacchi.
	var exploding: Array[int] = []
	var pierced := PackedVector2Array()
	for event in events:
		var view: EnemyView = views.get(event.uid)
		match event.type:
			&"hit" when view != null:
				view.hit()
				if not exploding.is_empty():
					continue
				if event.source == &"guardiano":
					pierced.append(view.position)
				else:
					_show_attack(event.source, view.position)
			&"explosion":
				exploding.append(event.uid)
				if view != null:
					effects.add(&"burst", view.position)
			&"die":
				exploding.erase(event.uid)
			&"tower_hit" when view != null:
				_shake = 1.0
				var far: bool = view.position.length() > 2.0 * Db.rules().nemici.contatto_m * PX_PER_M
				effects.add(&"splinter" if far else &"impact", view.position)
			&"fossa":
				for uid: int in event.uids:
					if uid in views:
						effects.add(&"clods", _feet(views[uid]))
	if not pierced.is_empty():
		# Il primo è il più vicino, quello a cui si mira: il raggio arriva fino all'ultimo.
		var reach := 0.0
		for place in pierced:
			reach = maxf(reach, place.length())
		effects.add(&"beam", pierced[0].normalized() * reach)


## Allinea nemici e luce al combattimento. `alpha` va da 0 (passo precedente) a 1 (passo attuale).
func sync(alpha: float) -> void:
	set_light(_combat.light)
	var gone := views.duplicate()
	effects.pits.clear()
	for e in _combat.enemies:
		gone.erase(e.uid)
		if e.uid not in views:
			views[e.uid] = _add_view(e.kind)
		var view := views[e.uid]
		var r := lerpf(e.prev_r, e.r, alpha)
		view.position = Vector2.from_angle(e.angle) * r * PX_PER_M
		view.face_tower()
		# I passi seguono la strada fatta: chi è fermo non cammina sul posto.
		view.walk(e.uid - floori(r * STEPS_PER_M))
		if e.stun_t > Combat.EPSILON and e.r <= _combat.light:
			effects.pits.append(_feet(view))
	show_orders()
	for uid: int in gone:
		var view := views[uid]
		views.erase(uid)
		_dying.append(view)
		# Nel buio si spengono solo gli occhi.
		if view.position.length() <= _combat.light * PX_PER_M:
			effects.add(&"dust", _feet(view))


## Segna sul campo gli ordini in corso: chi è fissato e dove resta puntato il raggio.
func show_orders() -> void:
	effects.hide_orders()
	var target := _combat.attacks.ordered_target()
	if target != null and target.uid in views:
		effects.target_at = views[target.uid].position
	var standing := _combat.state.standing_order
	if standing.get("kind") == &"direction":
		effects.direction = standing.angle


## Fa scorrere nebbia, occhi e lampeggi. Lo chiama _process(): qui il tempo si può anche dare a mano.
func advance(delta: float) -> void:
	_time += delta
	_fog_material.set_shader_parameter("time_s", _time)
	for uid in views:
		views[uid].recover(delta)
		views[uid].animate(_time + uid * PHASE_S)
	for view in _dying:
		if view.fade(delta):
			view.queue_free()
	_dying = _dying.filter(func(view: EnemyView) -> bool: return not view.is_queued_for_deletion())
	effects.advance(delta)
	_shake = maxf(0.0, _shake - delta / SHAKE_S)
	tower.position.x = SHAKE_PX * _shake * cos(_time * TAU * SHAKES_PER_S)
	tower.modulate = Color.WHITE if gentle else Color.WHITE.lerp(TOWER_HIT_COLOR, _shake)
	for i in preview_views.size():
		preview_views[i].animate(_time + i * PHASE_S, true)
		_blink_left[i] -= delta
		if _blink_left[i] <= 0.0:
			_lit[i] = not _lit[i]
			_blink_left[i] += _blink_duration(_lit[i])
		_show_blink(i, delta)


func _layout() -> void:
	var area := get_viewport_rect()
	fog.size = area.size
	fog.global_position = area.position
	for shader_material: ShaderMaterial in [_fog_material, EnemyView.BODY_MATERIAL]:
		shader_material.set_shader_parameter("center_px", global_position)


func _clear() -> void:
	for view in views.values() + preview_views + _dying:
		view.queue_free()
	views.clear()
	_dying.clear()
	effects.clear()
	preview_views.clear()
	_blink_left.clear()
	_lit.clear()


func _show_attack(source: StringName, at: Vector2) -> void:
	if source == &"becchino":
		effects.add(&"shovel", at)
	elif source == &"veggente":
		effects.add(&"gaze", at, _combat.attacks.focus_bonus() / Db.character(source).abilita.bonus_max)


static func _feet(view: EnemyView) -> Vector2:
	return view.position + Vector2(0, view.body.texture.get_height() / 2.0)


func _add_view(kind: StringName) -> EnemyView:
	var view: EnemyView = ENEMY_SCENE.instantiate()
	_enemies.add_child(view)
	view.setup(kind)
	view.gentle = gentle
	return view


func _add_preview(kind: StringName, side: float, place: Vector2) -> void:
	var view := _add_view(kind)
	view.position = Vector2.from_angle(side + deg_to_rad(place.x)) * place.y * PX_PER_M
	view.face_tower()
	view.body.visible = false
	# Metà comincia da spenta, e ogni durata è estratta a parte: non vanno mai insieme.
	_lit.append(preview_views.size() % 2 == 0)
	_blink_left.append(_blink_duration(_lit[-1]))
	preview_views.append(view)
	_show_blink(preview_views.size() - 1, INF)


## Accende o spegne gli occhi di una vista in anteprima: di colpo, o piano se servono meno lampi.
func _show_blink(i: int, delta: float) -> void:
	var eyes := preview_views[i].eyes
	var target := float(_lit[i])
	eyes.modulate.a = move_toward(eyes.modulate.a, target, delta / GENTLE_FADE_S) if gentle else target
	eyes.visible = gentle or _lit[i]


func _blink_duration(lit: bool) -> float:
	var limits := PREVIEW_ON_S if lit else PREVIEW_OFF_S
	return _rng.randf_range(limits.x, limits.y) * (GENTLE_SLOWDOWN if gentle else 1.0)
