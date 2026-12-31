class_name Shades
extends Control
## Le ombre che girano per la torre in Esperto: salgono e scendono la scala, dietro le scritte. Vicino a un lume acceso
## si vede la sagoma sul muro, al buio soprattutto gli occhi.

const PIXEL := 2.0
## Un uomo, un mantello, uno curvo con il bastone. Un segno per quadretto.
const SHAPES: Array[Array] = [
	[
		"....###.....",
		"...#####....",
		"...#####....",
		"...#####....",
		"....###.....",
		"...######...",
		"..########..",
		".##########.",
		".##########.",
		".##.######.#",
		".#..######.#",
		".#..######.#",
		".#..######.#",
		"##..######.#",
		"#...######.#",
		"....######..",
		"....######..",
		"....######..",
		"....######..",
		"....##..##..",
		"....##..##..",
		"...###..##..",
		"...##...##..",
		"...##...###.",
	],
	[
		".....##.....",
		"....####....",
		"...######...",
		"...######...",
		"...######...",
		"..########..",
		"..########..",
		".##########.",
		".##########.",
		".##########.",
		".##########.",
		".##########.",
		".##########.",
		".##########.",
		".##########.",
		".##########.",
		"############",
		"############",
		"############",
		"############",
		"############",
		"############",
		"############",
		"#.###.##.###",
	],
	[
		"......####..",
		".....######.",
		".....######.",
		".....######.",
		"...#######..",
		"..########..",
		".#########..",
		".########.#.",
		"#########.#.",
		"########..#.",
		"########..##",
		".#######...#",
		".#######...#",
		"..######...#",
		"..######...#",
		"..#####....#",
		"..######...#",
		"..######....",
		"..##.###....",
		"..##..##....",
		".##...##....",
		".##...###...",
		".##....##...",
		"###....###..",
	],
]
## Per ogni sagoma i suoi due occhi, in quadretti.
const EYES: Array[Array] = [
	[Vector2(4, 2), Vector2(6, 2)],
	[Vector2(4, 3), Vector2(7, 3)],
	[Vector2(6, 2), Vector2(9, 2)],
]
const COUNT := 11
## Le più lente. Le altre vanno un po' più svelte, e una su tre scende.
const SPEED_PX := 10.4
const FASTER_PX := 1.56
## Quanto è lungo il giro da un ripiano al prossimo, e quanta parte è in piano: il resto è la rampa.
const FLOOR_LENGTH_PX := 300.0
const FLAT := 0.8
## Vanno a scatti di un quadretto: ridisegnarle più spesso non si vedrebbe.
const FRAME_S := 0.1
## Così all'inizio sono già sparse per la torre.
const START_S := 21.0
const INK := Color(0.008, 0.011, 0.017)
const EYE := Color(0.78, 0.86, 0.90)
## Quanto deve essere vicino un lume perché gli occhi spariscano, da 0 lontano a 1 sopra il lume.
const LIT := 0.45
const GLOW_PX := 190.0

var time := START_S

var _stair: Stair
## La fiamma di ogni lume acceso.
var _flames: Array[Vector2] = []
var _drawn_at := -INF

static var _textures: Array[ImageTexture] = []


## Con una scala intera non ce ne sono.
func setup(stair: Stair) -> void:
	_stair = stair
	visible = stair.is_ruined
	set_process(visible)
	place()


## Da richiamare quando la scala cambia misura.
func place() -> void:
	_flames.clear()
	for night in _stair.won():
		_flames.append(_stair.flame(night))
	queue_redraw()


func _process(delta: float) -> void:
	time += delta
	if time - _drawn_at >= FRAME_S:
		queue_redraw()


func _draw() -> void:
	if _textures.is_empty():
		for shape in SHAPES:
			_textures.append(Pixels.texture(shape, {"#": Color.WHITE}))
	_drawn_at = time
	for i in COUNT:
		_draw_shade(i)


## A che punto della scala è un'ombra: la parte intera sono i ripiani già fatti, il resto quanto manca al prossimo.
func along(i: int) -> float:
	var floors := Nights.total() - 1.0
	var way := (SPEED_PX + FASTER_PX * (i % 4)) / FLOOR_LENGTH_PX * (1.0 if _goes_up(i) else -1.0)
	return fposmod(i * floors / COUNT + 0.37 * (i % 4) + way * time, floors)


## Dove poggia i piedi a quel punto della scala.
func spot(at: float) -> Vector2:
	var night := int(at) + 1
	var part := at - int(at)
	var y := _stair.floor_y(night)
	var wall := _stair.wall_x(y)
	var x := lerpf(wall + 8.0, size.x - wall - Stair.RAMP_PX, minf(part / FLAT, 1.0))
	if part > FLAT:
		var climbed := (part - FLAT) / (1.0 - FLAT)
		x += climbed * (Stair.RAMP_PX - 8.0)
		y -= floorf(climbed * Stair.STAIRS) / Stair.STAIRS * Stair.FLOOR_PX
	return Vector2(x if Stair.is_left(night) else size.x - x, y)


func _goes_up(i: int) -> bool:
	return i % 3 != 1


## Quanta luce arriva in un punto, da 0 a 1.
func _light(at: Vector2) -> float:
	var light := 0.0
	for flame in _flames:
		light = maxf(light, 1.0 - flame.distance_to(at) / GLOW_PX)
	return light


func _draw_shade(i: int) -> void:
	var kind := i % SHAPES.size()
	var where := along(i)
	var foot := spot(where)
	var shape := _textures[kind].get_size() * PIXEL
	var light := _light(foot - Vector2(0.0, shape.y / 2.0))
	# A ogni passo si abbassa di un quadretto. I piedi non passano sotto il ripiano.
	var step := PIXEL if fposmod(time * 1.6 + i * 0.3, 1.0) < 0.5 else 0.0
	var from := (Vector2(foot.x - shape.x / 2.0, foot.y - shape.y + step) / PIXEL).floor() * PIXEL
	var flips := Stair.is_left(int(where) + 1) == _goes_up(i)
	var source := Rect2(Vector2.ZERO, (shape - Vector2(0.0, step)) / PIXEL)
	var target := Rect2(from, shape - Vector2(0.0, step))
	if flips:
		# Una larghezza negativa la specchia.
		target.size.x = -target.size.x
	draw_texture_rect_region(_textures[kind], target, source, Color(INK, 0.82 + 0.06 * light))
	# Ogni tanto li chiude.
	if light >= LIT or fposmod(time * 0.21 + i * 0.37, 1.0) < 0.06:
		return
	for eye: Vector2 in EYES[kind]:
		var x := shape.x / PIXEL - 1.0 - eye.x if flips else eye.x
		draw_rect(Rect2(from + Vector2(x, eye.y) * PIXEL, Vector2(PIXEL, PIXEL)), Color(EYE, 0.85 * (1.0 - light)))
