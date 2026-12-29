class_name Stair
extends Control
## La scala dentro il faro, vista in sezione: un ripiano per notte, da 1 in basso a Nights.total() in cima, e tra uno
## e l'altro una rampa, una volta a destra e una a sinistra. Ogni notte vinta ha il lume acceso e scalda i muri
## attorno. I muri, il mare e la luce li disegna stair.gdshader. Vinte tutte le notti la pagina cambia, come dice il
## file della trama: è ferma anche allora.

signal chosen(night: int)

const STEP: PackedScene = preload("res://ui/stair_step.tscn")
## Da un ripiano al prossimo. È un numero intero di scalini.
const FLOOR_PX := 64.0
const RAMP_PX := 48.0
const STAIRS := 8
## Quanto è spesso un ripiano.
const SLAB_PX := 6.0
## Sopra l'ultima notte c'è la lanterna, sotto la prima gli scogli.
const TOP_PX := 184.0
const BOTTOM_PX := 92.0
## Da ogni lato, tra il bordo dello schermo e l'interno: in basso il faro è più largo.
const SIDE_LOW_PX := 10.0
const SIDE_HIGH_PX := 26.0
const PIXEL := 2.0

const COLD := {top = Color(0.165, 0.216, 0.259), side = Color(0.082, 0.114, 0.149)}
const WARM := {top = Color(0.72, 0.52, 0.27), side = Color(0.33, 0.235, 0.125)}
const IRON := Color(0.11, 0.149, 0.184)
const GLASS := Color(0.05, 0.068, 0.09)
const GLASS_PX := Vector2(112.0, 84.0)
## A campagna finita: i colori in cima, e a che distanza dal bordo di sopra tornano quelli freddi.
const OVER := {top = Color(0.66, 0.74, 0.79), side = Color(0.31, 0.375, 0.43)}
## I vetri sono più scuri del cielo dietro: più chiari sembrerebbero accesi.
const OVER_GLASS := Color(0.25, 0.305, 0.355)
const OVER_PX := 560.0
const OVER_SKY := Color(0.33, 0.4, 0.46)

## Notte → il suo gradino.
var steps: Dictionary[int, StairStep] = {}
## Vero se sono vinte tutte le notti della campagna, non solo quelle che ci sono.
var is_over := false

var _won: Array[int] = []


func _ready() -> void:
	custom_minimum_size.y = TOP_PX + Nights.total() * FLOOR_PX + BOTTOM_PX
	%Stone.draw.connect(_draw_stone)
	resized.connect(_place)


## `run`: la notte in corso, {} se non c'è.
func setup(profile: Dictionary, run: Dictionary) -> void:
	is_over = Campaign.current(profile) > Nights.total()
	var lit := PackedInt32Array()
	for night in range(1, Nights.total() + 1):
		var step: StairStep = STEP.instantiate()
		add_child(step)
		step.setup(night, profile, run.round if run.get("night", 0) == night else 0, is_over)
		step.pressed.connect(chosen.emit.bind(night))
		steps[night] = step
		if Campaign.is_won(profile, night):
			_won.append(night)
		lit.append(int(night in _won and not is_over))
	var tower: ShaderMaterial = %Tower.material
	tower.set_shader_parameter("lit", lit)
	tower.set_shader_parameter("current", Campaign.current(profile))
	tower.set_shader_parameter("over_px", OVER_PX if is_over else 0.0)
	tower.set_shader_parameter("over_sky", OVER_SKY)
	for measure: Array in [["floor_px", FLOOR_PX], ["ramp_px", RAMP_PX], ["bottom_px", BOTTOM_PX], ["top_px", TOP_PX],
			["side_low_px", SIDE_LOW_PX], ["side_high_px", SIDE_HIGH_PX], ["flame_px", StairStep.FLAME_AT]]:
		tower.set_shader_parameter(measure[0], measure[1])
	_place()


func choose(night: int) -> void:
	for other in steps:
		steps[other].mark(other == night)


## L'altezza del ripiano di una notte.
func floor_y(night: int) -> float:
	return size.y - BOTTOM_PX - (night - 1) * FLOOR_PX


## Dove comincia l'interno del faro a una certa altezza: il muro sinistro. Il destro è simmetrico.
func wall_x(y: float) -> float:
	return snappedf(lerpf(SIDE_HIGH_PX, SIDE_LOW_PX, y / size.y), PIXEL)


func _place() -> void:
	for night in steps:
		var y := floor_y(night)
		var wall := wall_x(y)
		var is_left := _is_left(night)
		steps[night].position = Vector2(wall if is_left else wall + RAMP_PX, y - FLOOR_PX + SLAB_PX + 2.0)
		steps[night].size = Vector2(size.x - 2.0 * wall - RAMP_PX, FLOOR_PX - SLAB_PX - 2.0)
	(%Tower.material as ShaderMaterial).set_shader_parameter("size_px", size)
	%Stone.queue_redraw()


## I ripiani dispari toccano il muro sinistro, e la rampa per salire è a destra; i pari il contrario.
func _is_left(night: int) -> bool:
	return night % 2 == 1


func _draw_stone() -> void:
	for night in steps:
		var y := floor_y(night)
		var wall := wall_x(y)
		var left := wall if _is_left(night) else wall + RAMP_PX
		_draw_slab(Rect2(left, y, size.x - 2.0 * wall - RAMP_PX, SLAB_PX), stone(night, y))
		if night < steps.size():
			_draw_ramp(night)
	_draw_lantern()


## I colori del ripiano di una notte, o della sua rampa, a questa altezza.
func stone(night: int, y: float) -> Dictionary:
	return _over_colours(y) if is_over else WARM if night in _won else COLD


## Il colore dei vetri della lanterna, che è sempre spenta.
func glass() -> Color:
	return OVER_GLASS if is_over else GLASS


## I colori della pietra a questa altezza, a campagna finita. Sfumano come nello shader, ma i ripiani si vedono fino in
## fondo.
func _over_colours(y: float) -> Dictionary:
	var light := lerpf(1.0, 0.2, smoothstep(0.0, OVER_PX, y))
	return {top = COLD.top.lerp(OVER.top, light), side = COLD.side.lerp(OVER.side, light)}


## Gli scalini da questa notte alla prossima: il primo è alla pari di questo ripiano, dopo l'ultimo c'è quello sopra.
func _draw_ramp(night: int) -> void:
	var wall := wall_x(floor_y(night + 1))
	var tread := Vector2(RAMP_PX, FLOOR_PX) / STAIRS
	for i in STAIRS:
		var x := wall + RAMP_PX - (i + 1) * tread.x
		if _is_left(night):
			x = size.x - wall - RAMP_PX + i * tread.x
		var height := SLAB_PX if i == 0 else tread.y + PIXEL
		var y := floor_y(night) - i * tread.y
		_draw_slab(Rect2(x, y, tread.x, height), stone(night, y))


func _draw_slab(rect: Rect2, colours: Dictionary) -> void:
	%Stone.draw_rect(rect, colours.side)
	%Stone.draw_rect(Rect2(rect.position, Vector2(rect.size.x, PIXEL)), colours.top)


## La lanterna in cima.
func _draw_lantern() -> void:
	var middle := snappedf(size.x / 2.0, PIXEL)
	var base := floor_y(steps.size()) - FLOOR_PX
	var half := middle - wall_x(base)
	# Il ballatoio con la ringhiera.
	_draw_slab(Rect2(middle - half - 10.0, base, 2.0 * half + 20.0, 10.0), _over_colours(base) if is_over else COLD)
	for x in range(int(middle - half - 8.0), int(middle + half + 8.0), 14):
		%Stone.draw_rect(Rect2(x, base - 22.0, PIXEL, 22.0), IRON)
	%Stone.draw_rect(Rect2(middle - half - 10.0, base - 24.0, 2.0 * half + 20.0, PIXEL), COLD.top)
	# I vetri, e la cupola sopra.
	var panes := Rect2(Vector2(middle - GLASS_PX.x / 2.0, base - GLASS_PX.y), GLASS_PX)
	%Stone.draw_rect(panes, glass())
	for i in 5:
		%Stone.draw_rect(Rect2(panes.position.x + i * 27.0, panes.position.y, 4.0, panes.size.y), IRON)
	for i in 14:
		var width := 136.0 * sqrt(1.0 - pow(i / 14.0, 2.0))
		%Stone.draw_rect(Rect2(middle - snappedf(width / 2.0, PIXEL), panes.position.y - (i + 1) * PIXEL,
				snappedf(width, 2.0 * PIXEL), PIXEL), COLD.top if i == 0 else COLD.side)
	%Stone.draw_rect(Rect2(middle - PIXEL, panes.position.y - 50.0, 2.0 * PIXEL, 22.0), COLD.side)
