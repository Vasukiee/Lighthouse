class_name ShipPicture
extends Control
## Una nave del cimitero, in grande, sul suo pezzo di mare. Finché è chiusa si vede solo quante lune ha: tre navi diverse,
## una per livello. Aperta, il fianco si squarcia: c'è luce se dentro c'era un bottino, occhi se era un agguato. L'altra va
## a fondo. Chi la usa imposta `ship`, `flipped` e `gentle`, e chiama advance().

signal touched

enum State {SHUT, CHOSEN, LOOT, AMBUSH, SUNK}

const SHIPS: Texture2D = preload("res://art/navi.png")
const HOLES: Texture2D = preload("res://art/navi_squarci.png")
## Un quadretto del disegno, in pixel. Il resto delle misure è in quadretti.
const CELL := 2.0
const SHIP := Vector2i(160, 130)
const HOLE := Vector2i(96, 48)
## La riga della nave dove arriva l'acqua, quanto mare c'è sotto, e di quanto l'orizzonte sta più su.
const WATERLINE := 96
const SEA_ROWS := 30
const HORIZON := 13
## Per ogni livello: il centro dello squarcio, dove si aprono gli occhi e dove sono i portelli. Li stampa tools/navi.py.
const PLACES: Array[Dictionary] = [
	{mid = Vector2i(82, 83), eyes = [Vector2i(83, 85), Vector2i(80, 81)], ports = [], half = 34},
	{mid = Vector2i(76, 82), eyes = [Vector2i(73, 82), Vector2i(81, 82), Vector2i(68, 85), Vector2i(77, 78), Vector2i(82, 86)],
		ports = [Vector2i(53, 74), Vector2i(101, 80), Vector2i(112, 80), Vector2i(121, 80)], half = 44},
	{mid = Vector2i(76, 83), eyes = [Vector2i(71, 82), Vector2i(63, 81), Vector2i(80, 81), Vector2i(81, 87), Vector2i(69, 87),
		Vector2i(81, 84), Vector2i(69, 78)],
		ports = [Vector2i(37, 78), Vector2i(48, 78), Vector2i(101, 74), Vector2i(111, 72), Vector2i(122, 70)], half = 54},
]
const EYES := Color("e8eef1")
const GLOW := Color("f2b45c")
const FOAM := Color("6b808c")
const WAVE := Color(0.165, 0.231, 0.282, 0.8)
const SKY: Array[Color] = [Color("070b11"), Color("0a1018"), Color("0e1620"), Color("131e29"), Color("192733")]
const SEA: Array[Color] = [Color("0f1922"), Color("0b131b"), Color("080e15"), Color("060a10")]
const STAR := Color("46525b")
const BRIGHT_STAR := Color("84939d")
## Il retino che sfuma una tinta nell'altra.
const DITHER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const TINT := Color(0.92, 0.92, 0.92)
const LIT := Color(1.28, 1.22, 1.1)
const DROWNED := Color(0.55, 0.6, 0.65)
## Quando, da che si apre: la nave trema, lo squarcio si allarga in cinque passi, si fa luce o si aprono gli occhi.
const SHAKE_S := 0.45
const SHAKES_PER_S := 24.0
const HOLE_AT_S := 0.3
const HOLE_STEP_S := 0.09
const HOLE_STEPS := 5
const LIGHT_AT_S := 0.7
const LIGHT_S := 0.5
const EYES_AT_S := 0.9
const EYES_APART_S := 0.16
const PORTS_AT_S := 1.5
const BLINK_S := 0.12
## L'altra va a fondo da qui a qui, di quanto, e a quel punto non c'è più niente da vedere.
const SINK_FROM_S := 0.5
const SINK_TO_S := 2.6
const SINK := 62.0
const BUBBLES_TO_S := 3.4

## Come la dà Ships.offered().
var ship: Dictionary
var flipped := false
## Con meno lampi non trema.
var gentle := false
var state := State.SHUT
## Da quanto è così, in secondi.
var since := 0.0

var _time := 0.0
var _back: ImageTexture


func _ready() -> void:
	resized.connect(_paint)
	_paint()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		touched.emit()


func become(next: State) -> void:
	if next != state:
		state = next
		since = 0.0
		queue_redraw()


func advance(delta: float) -> void:
	_time += delta
	since += delta
	queue_redraw()


func _sea_row() -> int:
	return ceili(size.y / CELL) - SEA_ROWS


## Il cielo e il mare fermi, da rifare solo se cambia la misura. Le stelle sono sempre le stesse.
func _paint() -> void:
	var cells := Vector2i((size / CELL).ceil())
	var horizon := _sea_row() - HORIZON
	_back = null
	if cells.x < 4 or horizon < 2:
		return
	var image := Image.create_empty(cells.x, cells.y, false, Image.FORMAT_RGBA8)
	for y in cells.y:
		var shades := SKY if y < horizon else SEA
		var depth := float(y) / horizon if y < horizon else float(y - horizon) / (cells.y - horizon)
		for x in cells.x:
			var grain := (DITHER[y % 4 * 4 + x % 4] / 16.0 - 0.5) * 0.23
			image.set_pixel(x, y, shades[clampi(floori((depth + grain) * shades.size()), 0, shades.size() - 1)])
	var rng := RandomNumberGenerator.new()
	rng.seed = 5 + int(flipped)
	for i in 26:
		var place := Vector2i(rng.randi_range(1, cells.x - 2), rng.randi_range(1, maxi(1, horizon - 24)))
		image.set_pixelv(place, BRIGHT_STAR if i % 3 == 0 else STAR)
	_back = ImageTexture.create_from_image(image)
	queue_redraw()


func _draw() -> void:
	if _back == null:
		return
	draw_texture_rect(_back, Rect2(Vector2.ZERO, _back.get_size() * CELL), false)
	var sea := _sea_row()
	var is_open := state in [State.LOOT, State.AMBUSH]
	var at := Vector2(roundf((size.x / CELL - SHIP.x) / 2.0), sea - WATERLINE + roundf(sin(_time * 1.1 + ship.moons) * 0.9))
	if is_open and since < SHAKE_S and not gentle:
		at.x += 1.0 if int(since * SHAKES_PER_S) % 2 == 0 else -1.0
	var tint := LIT if state == State.CHOSEN else Color.WHITE if is_open else TINT
	if state == State.SUNK:
		at.y += roundf(smoothstep(SINK_FROM_S, SINK_TO_S, since) * SINK)
		tint = TINT.lerp(DROWNED, smoothstep(0.0, 1.5, since))
	_draw_part(SHIPS, Rect2i(Vector2i((ship.moons - 1) * SHIP.x, 0), SHIP), at, Vector2i.ZERO, tint)
	if is_open:
		_draw_hole(at)
	_draw_water()


func _draw_hole(at: Vector2) -> void:
	var step := clampi(ceili((since - HOLE_AT_S) / HOLE_STEP_S), 0, HOLE_STEPS)
	if step == 0:
		return
	var places := PLACES[ship.moons - 1]
	@warning_ignore("integer_division")
	var corner: Vector2i = places.mid - HOLE / 2
	var source := Rect2i(Vector2i((ship.moons - 1) * HOLE.x, (step - 1) * HOLE.y), HOLE)
	_draw_part(HOLES, source, at, corner, Color.WHITE)
	if state == State.LOOT:
		var lit := clampf((since - LIGHT_AT_S) / LIGHT_S, 0.0, 1.0)
		source.position.y += HOLE_STEPS * HOLE.y
		_draw_part(HOLES, source, at, corner, Color(Color.WHITE, lit))
		# Il riflesso sull'acqua.
		for i in 11:
			var wide: float = (6.0 - i * 0.35) * (1.6 + 0.5 * ship.moons) * (0.75 + 0.25 * sin(_time * 2.3 + i * 1.9))
			_draw_cells(_across(at, places.mid.x) - wide / 2.0 + sin(_time * 1.7 + i) * 2.0, _sea_row() + 2 + i * 2, wide,
					Color(GLOW, lit * (0.62 - i * 0.05)))
		return
	for i: int in places.eyes.size():
		_draw_eyes(at, places.eyes[i], since - EYES_AT_S - i * EYES_APART_S, i * 0.7)
	for i: int in places.ports.size():
		_draw_eyes(at, places.ports[i] - Vector2i(2, 0), since - PORTS_AT_S - i * EYES_APART_S, i * 0.9)


## Un paio d'occhi, aperti da `age` secondi: ogni tanto battono.
func _draw_eyes(at: Vector2, place: Vector2i, age: float, apart: float) -> void:
	if age <= 0.0 or fmod(age + apart, 3.3) < BLINK_S or at.y + place.y >= _sea_row():
		return
	var x := _across(at, place.x) - (5.0 if flipped else 0.0)
	_draw_cells(x, at.y + place.y, 2.0, EYES)
	_draw_cells(x + 3.0, at.y + place.y, 2.0, EYES)


func _draw_water() -> void:
	var sea := _sea_row()
	var wide := size.x / CELL
	var half: int = PLACES[ship.moons - 1].half
	var is_gone := state == State.SUNK and since > SINK_TO_S
	@warning_ignore("integer_division")
	for i in half / 3:
		_draw_cells(wide / 2.0 - half + i * 6.0 + sin(_time * 0.8 + i) * 1.5, sea + (i * 5) % 3 - 1, 3 + i % 3,
				Color(FOAM, 0.35 if is_gone else 0.75))
	for i in 34:
		var row := (i * 7) % (SEA_ROWS - 2)
		_draw_cells(fposmod(i * 41.0 + _time * (1.5 + row * 0.09), wide + 12.0) - 8.0, sea + 3 + row, 4 + (i * 3) % 6, WAVE)
	if state == State.SUNK and since > SINK_FROM_S and since < BUBBLES_TO_S:
		for i in 9:
			var age := fmod(since * 1.3 + i * 0.37, 1.0)
			_draw_cells(wide / 2.0 - 30.0 + (i * 23) % 60, sea + 1.0 - age * 4.0, 1 + i % 2, Color(BRIGHT_STAR, 1.0 - age))


## Una riga alta un quadretto.
func _draw_cells(x: float, y: float, wide: float, colour: Color) -> void:
	draw_rect(Rect2(Vector2(floorf(x), floorf(y)) * CELL, Vector2(wide, 1.0) * CELL), colour)


## Dove cade una colonna del disegno, anche a nave girata.
func _across(at: Vector2, column: float) -> float:
	return at.x + (SHIP.x - column if flipped else column)


## Un pezzo della nave, che comincia a `corner` del suo disegno. Sotto il pelo dell'acqua non si vede.
func _draw_part(sheet: Texture2D, source: Rect2i, at: Vector2, corner: Vector2i, tint: Color) -> void:
	source.size.y = mini(source.size.y, _sea_row() - int(at.y) - corner.y)
	if source.size.y <= 0:
		return
	var place := Vector2(_across(at, corner.x), at.y + corner.y) * CELL
	draw_set_transform(place, 0.0, Vector2(-1.0 if flipped else 1.0, 1.0))
	draw_texture_rect_region(sheet, Rect2(Vector2.ZERO, Vector2(source.size) * CELL), source, tint)
	draw_set_transform(Vector2.ZERO)
