extends SceneTree
## Disegna le onde del mare e le scrive in res://view/sea.png. I canali sono spiegati in view/sea.gd.
## Uso: godot --headless --path game -s tools/make_sea.gd, poi un import del progetto.

const PATH := "res://view/sea.png"
const SIZE: int = Sea.PATTERN_CELLS
## Le onde stanno tra zolle d'acqua larghe e basse, una per casella: lati in quadretti.
const CLOD := Vector2i(32, 16)
## Quanto le zolle si spostano dal centro della loro casella.
const JITTER := 0.8
## La cresta è piena per meno di un quadretto per parte. Poi si disfa in puntini: quanto sono fitti all'inizio
## e per quanti quadretti continuano, sotto e sopra.
const CREST := 0.75
const DOTS := 0.42
const FADE := Vector2(7.0, 1.5)


func _initialize() -> void:
	var error := build().save_png(PATH)
	if error != OK:
		printerr("%s non scritto: %s" % [PATH, error_string(error)])
	quit(0 if error == OK else 1)


static func build() -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1983
	var grid := Vector2i.ONE * SIZE / CLOD
	var centers := PackedVector2Array()
	for y in grid.y:
		for x in grid.x:
			# Righe sfalsate, come mattoni.
			var place := Vector2(x + 0.5 * (y % 2), y) + Vector2.ONE * 0.5
			place += Vector2(rng.randf() - 0.5, rng.randf() - 0.5) * JITTER
			centers.append(place * Vector2(CLOD))
	var breaks := _lattice(rng, 16)
	var swell := _lattice(rng, 5)
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var crest := _crest(Vector2(x, y) + Vector2.ONE * 0.5, centers, grid)
			image.set_pixel(x, y, Color(crest, _smooth(breaks, 16, x, y), _smooth(swell, 5, x, y)))
	return image


## Da 1, sulla cresta, a 0. La cresta è il confine tra due zolle, tanto più forte quanto più è in piano:
## così restano archi larghi e aperti, non una rete.
static func _crest(at: Vector2, centers: PackedVector2Array, grid: Vector2i) -> float:
	var cell := Vector2i(at) / CLOD
	var first := Vector2(INF, INF)
	var second := Vector2(INF, INF)
	# Le zolle sono larghe il doppio di quanto sono alte: la distanza si misura come se fossero tonde.
	var round_ratio := Vector2(float(CLOD.y) / CLOD.x, 1.0)
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var near := cell + Vector2i(dx, dy)
			var wrapped := Vector2i(posmod(near.x, grid.x), posmod(near.y, grid.y))
			var center := centers[wrapped.y * grid.x + wrapped.x] + Vector2((near - wrapped) * CLOD)
			var away := (center - at) * round_ratio
			if away.length_squared() < first.length_squared():
				second = first
				first = away
			elif away.length_squared() < second.length_squared():
				second = away
	var across := second - first
	var distance := (second.length_squared() - first.length_squared()) / (2.0 * across.length())
	var flat := absf(across.normalized().y)
	# Sotto la cresta, cioè con l'altra zolla in alto, i puntini vanno più lontano.
	var fade := FADE.x if across.y < 0.0 else FADE.y
	var strength := 1.0 if distance < CREST else DOTS * clampf(1.0 - distance / fade, 0.0, 1.0)
	return strength * smoothstep(0.25, 0.7, flat)


static func _lattice(rng: RandomNumberGenerator, side: int) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	for i in side * side:
		values.append(rng.randf())
	return values


## Rumore morbido che si ripete ogni SIZE quadretti.
static func _smooth(values: PackedFloat32Array, side: int, x: int, y: int) -> float:
	var at: Vector2 = Vector2(x, y) * side / SIZE
	var cell := Vector2i(at)
	var part := at - Vector2(cell)
	part = part * part * (Vector2.ONE * 3.0 - 2.0 * part)
	var right := (cell.x + 1) % side
	var below := (cell.y + 1) % side
	return lerpf(
			lerpf(values[cell.y * side + cell.x], values[cell.y * side + right], part.x),
			lerpf(values[below * side + cell.x], values[below * side + right], part.x),
			part.y)
