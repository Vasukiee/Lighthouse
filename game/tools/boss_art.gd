extends RefCounted
## Gli aspetti che un boss prende mentre combatte, fatti a partire dal suo disegno: il Palombaro con il casco rotto e i
## due banchi più piccoli in cui si divide il Banco. Li scrive make_sprites.gd, insieme agli altri.

const Death := preload("res://tools/boss_death_art.gd")
const INK := Death.INK

## Il Palombaro: la crepa del casco, punto per punto, e il pezzo che manca, riga per riga: da dove, quanto è lungo.
const CRACKS: Array[Array] = [
	[Vector2i(20, 8), Vector2i(17, 6), Vector2i(18, 3)],
	[Vector2i(17, 13), Vector2i(13, 11), Vector2i(12, 14)],
	[Vector2i(33, 20), Vector2i(36, 22), Vector2i(35, 24)],
]
const HOLE: Array[Vector3i] = [
	Vector3i(30, 1, 3), Vector3i(29, 2, 6), Vector3i(30, 3, 7), Vector3i(31, 4, 8), Vector3i(32, 5, 7),
	Vector3i(33, 6, 7), Vector3i(34, 7, 4), Vector3i(35, 8, 2),
]
## La crepa che gli resta sull'occhio: al buio si vede solo quello, e lo si deve riconoscere.
const EYE_CRACK: Array[Vector2i] = [
	Vector2i(31, 8), Vector2i(29, 11), Vector2i(32, 14), Vector2i(30, 18), Vector2i(31, 22),
]
## Le schegge di vetro rimaste attorno all'oblò.
const SHARDS: Array[Vector3i] = [
	Vector3i(20, 9, 2), Vector3i(20, 10, 1), Vector3i(18, 17, 2), Vector3i(18, 18, 3), Vector3i(33, 18, 2),
	Vector3i(34, 17, 1), Vector3i(26, 21, 2),
]
## L'acqua nera che cola: colonna, da che riga a che riga.
const DRIPS: Array[Vector3i] = [
	Vector3i(21, 22, 33), Vector3i(24, 22, 40), Vector3i(25, 22, 31), Vector3i(29, 22, 45), Vector3i(30, 22, 36),
	Vector3i(34, 21, 29),
]
## Il tubo dell'aria strappato: da qui in giù e a destra non c'è più.
const HOSE_END := Vector2i(47, 15)
const HOSE_LAST_ROW := 32

## I due banchi più piccoli: misura, quanti pesci e quanto è grande ognuno, in giri dal più lontano al più vicino:
## {quanti, raggio, grandezza}. La grandezza è quella dei pesci di boss_death_art.gd: 0 è il più grande.
const SHOALS := {
	&"banco_meta": {
		size = Vector2i(46, 40), core = Vector2(12.0, 10.0),
		rings = [{count = 9, radius = Vector2(17.0, 14.0), fish = 0}, {count = 6, radius = Vector2(11.0, 9.0), fish = 1}],
	},
	&"banco_quarto": {
		size = Vector2i(32, 28), core = Vector2(8.0, 6.5),
		rings = [{count = 7, radius = Vector2(10.5, 8.5), fish = 1}, {count = 3, radius = Vector2(6.5, 5.0), fish = 2}],
	},
}
## Gli occhi, come in EYE_RINGS di make_sprites.gd.
const EYE_RINGS := {
	&"banco_meta": {"center": Vector2(23.0, 20.0), "radius": 12.0, "start": 0.0,
			"shapes": [&"tondo_grande", &"tondo_piccolo"], "repeat": 2},
	&"banco_quarto": {"center": Vector2(16.0, 14.0), "radius": 7.0, "start": 0.0,
			"shapes": [&"tondo_medio", &"tondo_piccolo"], "repeat": 1},
}


## Un fotogramma del Palombaro dopo che il casco si è rotto. `drawing` è lo stesso fotogramma di prima.
static func broken_suit(drawing: Image) -> Image:
	var image := drawing.duplicate() as Image
	for y in range(HOSE_END.y, HOSE_LAST_ROW + 1):
		for x in range(HOSE_END.x, image.get_width()):
			# Più in basso ci sono la spalla e il braccio, che restano.
			if y < 26 or x > HOSE_END.x:
				image.set_pixel(x, y, Color.TRANSPARENT)
	for x in range(HOSE_END.x, HOSE_END.x + 5):
		if image.get_pixel(x, HOSE_END.y - 1).a > 0.0:
			image.set_pixel(x, HOSE_END.y - x % 2, INK["1"])
	for run in HOLE:
		for x in range(run.x, run.x + run.z):
			if image.get_pixel(x, run.y).a > 0.0:
				image.set_pixel(x, run.y, INK["1"])
		# Il bordo del metallo, che prende luce.
		image.set_pixel(run.x - 1, run.y, INK["8"])
	for crack in CRACKS:
		for i in crack.size() - 1:
			_line(image, crack[i], crack[i + 1], INK["1"])
	for run in SHARDS:
		for x in range(run.x, run.x + run.z):
			image.set_pixel(x, run.y, INK["7"])
	for drip in DRIPS:
		for y in range(drip.y, drip.z):
			if image.get_pixel(drip.x, y).a > 0.0:
				image.set_pixel(drip.x, y, INK["2" if y % 7 == 3 else "1"])
	return image


## Il suo occhio, con la crepa.
static func cracked_eye(drawing: Image) -> Image:
	var image := drawing.duplicate() as Image
	for i in EYE_CRACK.size() - 1:
		_line(image, EYE_CRACK[i], EYE_CRACK[i + 1], Color.TRANSPARENT)
	return image


## Un fotogramma, 0 o 1, di uno dei banchi più piccoli: pesci che girano attorno a una bocca.
static func shoal(id: StringName, step: int) -> Image:
	var data: Dictionary = SHOALS[id]
	var size: Vector2i = data.size
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var middle := Vector2(size) / 2.0
	for y in size.y:
		for x in size.x:
			var p: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5) - middle) / data.core
			if p.length() < 1.0:
				image.set_pixel(x, y, INK["1"])
	for ring: Dictionary in data.rings:
		for i: int in ring.count:
			var turn: float = TAU * (i + step * 0.5) / ring.count
			var at: Vector2 = middle + Vector2.from_angle(turn) * ring.radius
			_outlined_fish(image, at, Vector2.from_angle(turn + PI / 2.0), ring.fish, (i + step) % 2)
	# I denti della bocca.
	for i in 8:
		var way := Vector2.from_angle(TAU * (i + 0.5) / 8.0)
		image.set_pixelv(Vector2i(middle + way * data.core * 0.42), INK["7"])
	return image


## Un pesce con il contorno nero, così si stacca da quelli dietro.
static func _outlined_fish(image: Image, at: Vector2, way: Vector2, size: int, wag: int) -> void:
	var cells := Death.fish_cells(Vector2i(at.round()), way, size, wag)
	var area := Rect2i(Vector2i.ZERO, image.get_size())
	for cell: Vector2i in cells:
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if cell + side not in cells and area.has_point(cell + side):
				image.set_pixelv(cell + side, INK["1"])
	for cell: Vector2i in cells:
		if area.has_point(cell):
			image.set_pixelv(cell, INK[cells[cell]])


static func _line(image: Image, from: Vector2i, to: Vector2i, color: Color) -> void:
	var steps := maxi(absi(to.x - from.x), absi(to.y - from.y))
	for i in steps + 1:
		image.set_pixelv(Vector2i(Vector2(from).lerp(Vector2(to), float(i) / steps).round()), color)
