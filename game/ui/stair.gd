class_name Stair
extends Control
## La scala dentro il faro, vista in sezione: un ripiano per notte, da 1 in basso a Nights.total() in cima, e tra uno
## e l'altro una rampa, una volta a destra e una a sinistra. Ogni notte vinta ha il lume acceso e scalda i muri
## attorno. I muri, il mare e la luce li disegna stair.gdshader. Vinte tutte le notti la pagina cambia, come dice il
## file della trama: è ferma anche allora.
##
## In Esperto il faro è mezzo crollato: ripiani sbreccati, scalini che mancano, la lanterna sfondata, e le ombre che
## girano, vedi Shades. Le rovine sono sempre le stesse.

## Il numero di partita della notte, vedi Expert.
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
## In Esperto: quanti scalini mancano, e quanto resta di ogni montante e di ogni vetro della lanterna, da sinistra.
const LOST_STAIRS := 0.2
const POSTS_PX: Array[float] = [84.0, 84.0, 50.0, 30.0, 62.0]
const PANES_LEFT: Array[float] = [0.75, 0.22, 0.1, 0.4]

## Notte → il suo gradino. Le notti sono da 1 in su anche in Esperto.
var steps: Dictionary[int, StairStep] = {}
## Vero se sono vinte tutte le notti della campagna, non solo quelle che ci sono.
var is_over := false
## Vero in Esperto.
var is_ruined := false

var _won: Array[int] = []


func _ready() -> void:
	custom_minimum_size.y = TOP_PX + Nights.total() * FLOOR_PX + BOTTOM_PX
	%Stone.draw.connect(_draw_stone)
	resized.connect(_place)


## `run`: la notte in corso, {} se non c'è. Si può richiamare per passare all'Esperto, dove è notte anche a campagna
## finita, o tornare indietro.
func setup(profile: Dictionary, run: Dictionary, expert := false) -> void:
	for old: StairStep in steps.values():
		remove_child(old)
		old.queue_free()
	steps.clear()
	_won.clear()
	is_ruined = expert
	is_over = not expert and Campaign.current(profile) > Nights.total()
	var first_to_win := 0
	var lit := PackedInt32Array()
	for night in range(1, Nights.total() + 1):
		var step: StairStep = STEP.instantiate()
		add_child(step)
		var number := Expert.number(night) if expert else night
		step.setup(number, profile, run.round if run.get("night", 0) == number else 0, is_over)
		step.pressed.connect(chosen.emit.bind(number))
		steps[night] = step
		if Campaign.is_won(profile, number):
			_won.append(night)
		if first_to_win == 0 and not Campaign.is_won(profile, number):
			first_to_win = night
		lit.append(int(night in _won and not is_over))
	var tower: ShaderMaterial = %Tower.material
	tower.set_shader_parameter("ruined", is_ruined)
	tower.set_shader_parameter("lit", lit)
	tower.set_shader_parameter("current", Nights.total() + 1 if expert or first_to_win == 0 else first_to_win)
	tower.set_shader_parameter("over_px", OVER_PX if is_over else 0.0)
	tower.set_shader_parameter("over_sky", OVER_SKY)
	for measure: Array in [["floor_px", FLOOR_PX], ["ramp_px", RAMP_PX], ["bottom_px", BOTTOM_PX], ["top_px", TOP_PX],
			["side_low_px", SIDE_LOW_PX], ["side_high_px", SIDE_HIGH_PX], ["flame_px", StairStep.FLAME_AT]]:
		tower.set_shader_parameter(measure[0], measure[1])
	%Shades.setup(self)
	_place()


func choose(night: int) -> void:
	for other in steps:
		steps[other].mark(other == Expert.base(night))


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
		var is_left := is_left(night)
		steps[night].position = Vector2(wall if is_left else wall + RAMP_PX, y - FLOOR_PX + SLAB_PX + 2.0)
		steps[night].size = Vector2(size.x - 2.0 * wall - RAMP_PX, FLOOR_PX - SLAB_PX - 2.0)
	(%Tower.material as ShaderMaterial).set_shader_parameter("size_px", size)
	%Stone.queue_redraw()
	if is_ruined:
		%Shades.place()


## Le notti vinte.
func won() -> Array[int]:
	return _won


## Il centro della fiamma di una notte.
func flame(night: int) -> Vector2:
	var y := floor_y(night)
	return Vector2(wall_x(y) + (0.0 if is_left(night) else RAMP_PX) + StairStep.FLAME_AT.x, y - StairStep.FLAME_AT.y)


## I ripiani dispari toccano il muro sinistro, e la rampa per salire è a destra; i pari il contrario.
static func is_left(night: int) -> bool:
	return night % 2 == 1


func _draw_stone() -> void:
	for night in steps:
		var y := floor_y(night)
		var wall := wall_x(y)
		var left := wall if is_left(night) else wall + RAMP_PX
		var slab := Rect2(left, y, size.x - 2.0 * wall - RAMP_PX, SLAB_PX)
		if is_ruined:
			_draw_broken_slab(slab, stone(night, y), night)
			_draw_rubble(slab, stone(night, y), night)
		else:
			_draw_slab(slab, stone(night, y))
		if night < steps.size():
			_draw_ramp(night)
	if is_ruined:
		_draw_ruined_lantern()
	else:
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
		if is_left(night):
			x = size.x - wall - RAMP_PX + i * tread.x
		var height := SLAB_PX if i == 0 else tread.y + PIXEL
		var y := floor_y(night) - i * tread.y
		var luck := _luck(night * 31 + i) if is_ruined else 0.5
		# Il primo e l'ultimo restano: si deve capire dove porta.
		if luck < LOST_STAIRS and i > 0 and i < STAIRS - 1:
			_draw_slab(Rect2(x + (tread.x - PIXEL if is_left(night) else 0.0), y + PIXEL, PIXEL, 2.0 * PIXEL), stone(night, y))
			continue
		if luck > 0.7:
			height -= PIXEL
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


## Un numero da 0 a 1 che sembra a caso, ma è sempre lo stesso.
static func _luck(n: int) -> float:
	return fposmod(sin(n * 12.9898 + 6.2) * 43758.5453, 1.0)


## Un ripiano sbreccato: a tratti manca un pezzo sopra o sotto, a tratti pende.
func _draw_broken_slab(rect: Rect2, colours: Dictionary, luck: int) -> void:
	var x := rect.position.x
	var i := 0
	while x < rect.end.x:
		var width := minf(PIXEL * (2.0 + floorf(_luck(luck * 57 + i) * 7.0)), rect.end.x - x)
		var kind := _luck(luck * 91 + i * 7)
		var top := PIXEL if kind < 0.16 else 0.0
		var bottom := -2.0 * PIXEL if kind > 0.86 else PIXEL if kind > 0.62 else 0.0
		_draw_slab(Rect2(x, rect.position.y + top, width, rect.size.y - top - bottom), colours)
		x += width
		i += 1


## Qualche sasso su un ripiano, lontano dal lume.
func _draw_rubble(rect: Rect2, colours: Dictionary, luck: int) -> void:
	for i in 9:
		var x := snappedf(rect.position.x + rect.size.x * (0.55 + 0.43 * _luck(luck * 13 + i * 5)), PIXEL)
		var width := PIXEL * (1.0 + floorf(_luck(luck * 17 + i) * 2.6))
		var height := minf(width, 2.0 * PIXEL)
		%Stone.draw_rect(Rect2(x, rect.position.y - height, width, height), colours.side)
		%Stone.draw_rect(Rect2(x, rect.position.y - height, width, PIXEL), (colours.side as Color).lerp(colours.top, 0.45))


## La lanterna sfondata: la ringhiera a pezzi, schegge al posto dei vetri e mezza cupola caduta sul ballatoio.
func _draw_ruined_lantern() -> void:
	var middle := snappedf(size.x / 2.0, PIXEL)
	var base := floor_y(steps.size()) - FLOOR_PX
	var half := middle - wall_x(base)
	_draw_broken_slab(Rect2(middle - half - 10.0, base, 2.0 * half + 20.0, 10.0), COLD, 99)
	var rail := range(int(middle - half - 8.0), int(middle + half + 8.0), 14)
	for i in rail.size():
		var is_whole := _luck(i + 1) > 0.45
		var height := 22.0 if is_whole else snappedf(4.0 + 12.0 * _luck(i + 41), PIXEL)
		%Stone.draw_rect(Rect2(rail[i], base - height, PIXEL, height), IRON)
		if is_whole:
			%Stone.draw_rect(Rect2(rail[i] - 6.0, base - 24.0, 14.0, PIXEL), COLD.side)
	var panes := Rect2(Vector2(middle - GLASS_PX.x / 2.0, base - GLASS_PX.y), GLASS_PX)
	var shards := int(GLASS_PX.x / PIXEL) - 2
	for i in shards:
		var left: float = PANES_LEFT[i * PANES_LEFT.size() / shards]
		left += 0.5 * (_luck(i / 2 + 7) - 0.5) * left + 0.12 * sin(i * 1.3)
		var height := snappedf(GLASS_PX.y * clampf(left, 0.0, 1.0), PIXEL)
		%Stone.draw_rect(Rect2(panes.position.x + (i + 1) * PIXEL, base - height, PIXEL, height), GLASS.lightened(0.05))
	for i in POSTS_PX.size():
		%Stone.draw_rect(Rect2(panes.position.x + i * 27.0, base - POSTS_PX[i], 4.0, POSTS_PX[i]), IRON)
	for i in 14:
		var from := middle - snappedf(68.0 * sqrt(1.0 - pow(i / 14.0, 2.0)), PIXEL)
		var to := middle - 14.0 + snappedf(20.0 * _luck(i + 3), PIXEL) - i
		if to > from:
			%Stone.draw_rect(Rect2(from, panes.position.y - (i + 1) * PIXEL, snappedf(to - from, PIXEL), PIXEL),
					COLD.top if i == 0 else COLD.side)
	# Il pezzo caduto.
	for i in 9:
		%Stone.draw_rect(Rect2(middle + 34.0 + i * PIXEL, base - (i + 1) * PIXEL, 58.0 - i * 6.0, PIXEL),
				COLD.top if i == 8 else COLD.side)
