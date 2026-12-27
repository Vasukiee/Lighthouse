class_name Arena
extends Node2D
## Il campo di gioco: faro, buio e nemici. Legge il combattimento e non decide nulla.
## L'origine è il centro del faro: chi la usa la sposta dove vuole, la nebbia copre comunque lo schermo.
## I piani (z_index) sono negativi, così l'interfaccia nella stessa scena resta sopra:
## corpi -3, nebbia -2, faro -1, occhi 0.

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

const ENEMY_SCENE: PackedScene = preload("res://view/enemy_view.tscn")

## uid del nemico → EnemyView.
var views: Dictionary[int, EnemyView] = {}
var preview_views: Array[EnemyView] = []

var _combat: Combat
var _time := 0.0
## Quanto manca al prossimo cambio, acceso o spento, di ogni vista in anteprima.
var _blink_left := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()

@onready var fog: ColorRect = $Fog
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


## Raggio della luce, in metri.
func set_light(m: float) -> void:
	for shader_material: ShaderMaterial in [_fog_material, EnemyView.BODY_MATERIAL]:
		shader_material.set_shader_parameter("light_px", m * PX_PER_M)


## Allinea nemici e luce al combattimento. `alpha` va da 0 (passo precedente) a 1 (passo attuale).
func sync(alpha: float) -> void:
	set_light(_combat.light)
	var gone := views.duplicate()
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
	for uid: int in gone:
		views[uid].queue_free()
		views.erase(uid)


## Fa scorrere nebbia, occhi e lampeggi. Lo chiama _process(): qui il tempo si può anche dare a mano.
func advance(delta: float) -> void:
	_time += delta
	_fog_material.set_shader_parameter("time_s", _time)
	for uid in views:
		views[uid].animate(_time + uid * PHASE_S)
	for i in preview_views.size():
		preview_views[i].animate(_time + i * PHASE_S, true)
		_blink_left[i] -= delta
		if _blink_left[i] <= 0.0:
			var eyes := preview_views[i].eyes
			eyes.visible = not eyes.visible
			_blink_left[i] += _blink_duration(eyes.visible)


func _layout() -> void:
	var area := get_viewport_rect()
	fog.size = area.size
	fog.global_position = area.position
	for shader_material: ShaderMaterial in [_fog_material, EnemyView.BODY_MATERIAL]:
		shader_material.set_shader_parameter("center_px", global_position)


func _clear() -> void:
	for view in views.values() + preview_views:
		view.queue_free()
	views.clear()
	preview_views.clear()
	_blink_left.clear()


func _add_view(kind: StringName) -> EnemyView:
	var view: EnemyView = ENEMY_SCENE.instantiate()
	_enemies.add_child(view)
	view.setup(kind)
	return view


func _add_preview(kind: StringName, side: float, place: Vector2) -> void:
	var view := _add_view(kind)
	view.position = Vector2.from_angle(side + deg_to_rad(place.x)) * place.y * PX_PER_M
	view.face_tower()
	view.body.visible = false
	# Metà comincia da spenta, e ogni durata è estratta a parte: non vanno mai insieme.
	view.eyes.visible = preview_views.size() % 2 == 0
	_blink_left.append(_blink_duration(view.eyes.visible))
	preview_views.append(view)


func _blink_duration(lit: bool) -> float:
	var limits := PREVIEW_ON_S if lit else PREVIEW_OFF_S
	return _rng.randf_range(limits.x, limits.y)
