class_name EchoWave
extends Node2D
## Il campo come lo sente il Cieco, nei round in cui combatte lui. Ogni tanto da un suo colpo parte un'onda: chi ne è raggiunto
## si vede per un momento, solo la sagoma. Tra un'onda e l'altra, anche alla luce, restano gli occhi e un'ombra.
## Solo grafica: legge e non decide nulla.

const SHADER: Shader = preload("res://view/echo_shapes.gdshader")
## Quanto passa almeno tra un'onda e l'altra, in tempo vero: a ×1, da ×2 in su, e con meno lampi. Parte con il suo primo colpo
## dopo tanto, e se per un po' non colpisce nessuno parte da sola.
const GAP_S := 2.2
const FAST_GAP_S := 1.5
const GENTLE_GAP_S := 3.6
const ALONE_S := 0.9
const WAVE_PX_S := 240.0
## Con meno lampi: il fronte non si vede, e le sagome affiorano piano, meno chiare.
const GENTLE_RISE_S := 0.55
const GENTLE_PEAK := 0.7
## Il fronte: quadretti freddi, sempre più radi e più deboli.
const FRONT := Color(0.60, 0.78, 1.0)
const FRONT_SEEN := 0.40
const GRAIN_PX := 2.0

var gentle := false
var is_on := false:
	set(value):
		is_on = value
		visible = value
		_wave_s = INF
		_since_s = GENTLE_GAP_S
		_shapes.clear()
var reach_px := 0.0

var _wave_s := INF
var _since_s := GENTLE_GAP_S
var _shapes: Array[Array] = []
## Le figure che sembrano vere non vanno a quadretti.
var _soft := Node2D.new()


func _init() -> void:
	visible = false
	material = ShaderMaterial.new()
	(material as ShaderMaterial).shader = SHADER
	_soft.material = material.duplicate()
	(_soft.material as ShaderMaterial).set_shader_parameter("is_soft", true)
	_soft.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_soft.draw.connect(func() -> void: _draw_shapes(_soft, true))
	add_child(_soft)


func materials() -> Array[ShaderMaterial]:
	return [material, _soft.material]


## Il Cieco ha appena colpito: se è passato abbastanza tempo, da qui parte l'onda.
func knock(speed: int) -> void:
	if is_on and _since_s >= gap_s(speed):
		_since_s = 0.0
		_wave_s = 0.0


func gap_s(speed: int) -> float:
	return GENTLE_GAP_S if gentle else GAP_S if speed == 1 else FAST_GAP_S


func since_s() -> float:
	return _wave_s


## Il tempo vero. `shapes` viene da EnemyView.outline(): chi si vede, in ordine. Con `can_start` falso non ne partono altre.
func advance(delta: float, speed: int, can_start: bool, shapes: Array[Array]) -> void:
	if not is_on:
		return
	# Senza nessuno da sentire il tempo della prossima onda non passa oltre.
	if can_start:
		_since_s += delta
	_wave_s += delta
	if can_start and _since_s >= gap_s(speed) + ALONE_S:
		knock(speed)
	_shapes = shapes
	for each in materials():
		each.set_shader_parameter("wave_s", minf(_wave_s, 1000.0))
		each.set_shader_parameter("wave_px_s", 1e6 if gentle else WAVE_PX_S)
		each.set_shader_parameter("rise_s", GENTLE_RISE_S if gentle else 0.0)
		each.set_shader_parameter("fade_s", 0.6 if gentle else 0.42)
		each.set_shader_parameter("peak", GENTLE_PEAK if gentle else 1.0)
		each.set_shader_parameter("reach_px", reach_px)
	queue_redraw()
	_soft.queue_redraw()


func _draw() -> void:
	_draw_shapes(self, false)


## Il fronte si disegna a parte, senza lo shader delle sagome: vedi Arena.
func draw_front(on: Node2D) -> void:
	var radius := _wave_s * WAVE_PX_S
	if gentle or not is_on or radius > reach_px or radius < 10.0:
		return
	var left := 1.0 - radius / reach_px
	var count := int(radius * TAU / 5.0)
	for i in count:
		var at := (Vector2.from_angle(TAU * i / count) * radius / GRAIN_PX).floor() * GRAIN_PX
		if posmod(int(at.x / GRAIN_PX) * 7 + int(at.y / GRAIN_PX) * 13, 5) > 1 + int(3.0 * left):
			continue
		on.draw_rect(Rect2(at, Vector2.ONE * GRAIN_PX), Color(FRONT, FRONT_SEEN * (0.35 + 0.65 * left)))


func _draw_shapes(on: Node2D, soft: bool) -> void:
	for shape in _shapes:
		if shape[3] == soft:
			on.draw_set_transform_matrix(shape[2])
			on.draw_texture_rect_region(shape[0], Rect2(shape[5], shape[1].size), shape[1], shape[4])
	on.draw_set_transform_matrix(Transform2D.IDENTITY)
