extends RefCounted
## Le cornici delle carte, a quadretti. La forma dice il tipo: una lapide con la nicchia per le carte di un personaggio,
## due lastre incatenate per le sincronie, un'asse spezzata con il prezzo inchiodato sopra per i patti. Quelle _scelta
## sono la carta toccata, _dorme la sincronia che ora non ha effetto. I file li scrive make_cards.gd.

## Un quadretto è di 2 unità, e le immagini sono già di quella misura: chi le allarga non deve ingrandirle.
const CELL := 2
const LINE := Color("65737d")
const HOT := Color("f2b45c")
const HOT_EDGE := Color("a5682c")
const PALE := Color("84939d")
const DARK := Color("0d1115")
const C := {
	"line2": Color("46525b"), "edge": Color("1c262f"), "fill": Color("121a22"), "on": Color("19222b"), "back": Color("2a333b"),
	"crack": Color("05070a"), "price": Color("20191c"), "price_line": Color("7a453b"),
}
## Quelle piccole hanno colori un po' più chiari, per staccare dal pannello.
const SMALL := {
	"edge": Color("26323c"), "fill": Color("18222b"), "on": Color("212c36"), "price": Color("3a201f"), "price_line": Color("a5543f"),
}
const SMALL_SIZE := Vector2i(22, 27)
## Quanto resta di una carta che dorme, e il buio in cui si spegne.
const ASLEEP := 0.45
const NIGHT := Color("0a0e14")

## La colonna tra le due lastre di una sincronia, larga 2.
const SEAM := 20
## Le schegge del bordo destro di un patto, dall'alto, e di quello piccolo.
const TEETH: Array[int] = [0, 1, 1, 0, 2, 2, 1, 1, 0, 1, 2, 2, 0, 0, 1, 2, 2, 1]
const SMALL_TEETH: Array[int] = [0, 1, 1, 0, 2, 1, 0, 1, 2, 2, 1, 0, 0, 1]
## Quelle del bordo basso: larghezza e quanto manca. Insieme sono larghe quanto la parte che si ripete.
const SPLINTERS := [[6, 1], [22, 0], [4, 1], [18, 0], [3, 2], [9, 0], [6, 1], [4, 2], [3, 1], [21, 0], [8, 1], [3, 2], [13, 1],
		[5, 0], [17, 1], [4, 2], [7, 1], [12, 0], [6, 1], [20, 2]]
## La crepa di un patto, dal bordo destro: quadretti da destra e dall'alto.
const CRACK := [[-6, 12], [-13, 15], [-19, 13], [-27, 17], [-33, 16], [-44, 19], [-50, 18]]
## Il bordo destro di un patto si ripete dopo tanti quadretti: il minimo comune tra i due lati.
const TEETH_REPEAT := 108

var _image: Image
var _mask: PackedByteArray
var _w := 0
var _h := 0
var _hot := false


## Nome del file → immagine.
func build() -> Dictionary[String, Image]:
	var images: Dictionary[String, Image] = {}
	for hot: bool in [false, true]:
		_hot = hot
		var end := "_scelta" if hot else ""
		for type: StringName in Card.MARGINS:
			images["carta_%s%s" % [type, end]] = _large(type)
			images["carta_piccola_%s%s" % [type, end]] = _small(type, false)
		images["carta_piccola_sincronia_dorme" + end] = _small(&"sincronia", true)
		images["carta_prezzo" + end] = _price()
	_start(Vector2i(3, 3))
	_nail(0, 0)
	images["carta_chiodo"] = _finished()
	return images


# --- Le carte larghe ---

func _large(type: StringName) -> Image:
	# In mezzo ai bordi basta un quadretto da stirare. Solo il patto ha bordi irregolari, che si ripetono.
	var margins: Vector4i = Card.MARGINS[type]
	var middle := Vector2i.ONE
	if type == &"patto":
		middle = Vector2i(SPLINTERS.reduce(func(sum: int, splinter: Array) -> int: return sum + splinter[0], 0), TEETH_REPEAT)
	_start(Vector2i(margins.x + margins.z, margins.y + margins.w) / CELL + middle)
	match type:
		&"personaggio": _shape_niche()
		&"sincronia": _shape_halves()
		&"patto": _shape_board()
	_paint(C)
	match type:
		&"personaggio": _draw_niche()
		&"sincronia": _draw_halves()
		&"patto": _draw_board()
	return _finished()


## Una lapide: la nicchia ad arco sale sopra il bordo, e sotto c'è lo zoccolo, più largo.
func _shape_niche() -> void:
	_cut(1, 5, _w - 2, _h - 5, 1)
	# La spalla tonda, liscia come pietra lavorata.
	for i in 9:
		var gone := 9 - roundi(sqrt(81.0 - (8.5 - i) * (8.5 - i)))
		_cut(_w - 1 - gone, 5 + i, 9, 1)
	for y in 30:
		var reach := _reach(18, y)
		_cut(20 - reach, y, reach * 2, 1, 1)
	_cut(0, _h - 4, _w, 4, 1)


## Mezza larghezza di un arco di raggio `half`, a `y` quadretti dalla cima.
func _reach(half: int, y: int) -> int:
	var dy := half - (y + 0.5)
	return half if dy <= 0.0 else roundi(sqrt(half * half - dy * dy))


func _draw_niche() -> void:
	for y in range(3, 22):
		var dy := 15 - (y - 3 + 0.5)
		var reach := 15 if dy <= 0.0 else int(sqrt(225.0 - dy * dy))
		_box(20 - reach, y, reach * 2, 1, C.back)
		_box(20 - reach, y, 1, 1, DARK)
		_box(20 + reach - 1, y, 1, 1, C.line2)
	# Il davanzale su cui poggia il busto.
	_box(4, 22, 32, 1, PALE)
	_box(4, 23, 32, 1, C.line2)
	_box(1, _h - 4, _w - 2, 1, C.line2)


## Due lastre staccate, una più bassa, tenute da una catena.
func _shape_halves() -> void:
	_cut(0, 3, SEAM, _h - 3, 1)
	_cut(SEAM + 2, 0, _w - SEAM - 2, _h - 3, 1)
	for corner: Vector2i in [Vector2i(0, 3), Vector2i(_w - 1, 0), Vector2i(0, _h - 1), Vector2i(_w - 1, _h - 4)]:
		_cut(corner.x, corner.y, 1, 1)


func _draw_halves() -> void:
	_box(2, 5, SEAM - 4, 17, C.back)
	_box(SEAM + 4, 2, 18, 20, C.back)
	_box(2, 22, SEAM - 4, 1, PALE)
	_box(SEAM + 4, 22, 18, 1, PALE)
	# Tre anelli allungati, uno dentro l'altro, a cavallo della fessura.
	for ring: Array in [[0, PALE], [12, PALE], [6, PALE]]:
		var x: int = SEAM - 9 + ring[0]
		_ring(x, 52, 8, 5, DARK)
		_ring(x + 1, 51, 6, 5, DARK)
		_ring(x, 51, 8, 5, ring[1])


func _ring(x: int, y: int, w: int, h: int, c: Color) -> void:
	_box(x + 1, y, w - 2, 1, c)
	_box(x + 1, y + h - 1, w - 2, 1, c)
	_box(x, y + 1, 1, h - 2, c)
	_box(x + w - 1, y + 1, 1, h - 2, c)


## Un'asse a cui manca un angolo, spezzata a destra e sotto.
func _shape_board() -> void:
	_cut(3, 1, _w - 6, _h - 2, 1)
	for y in _h:
		_cut(_w - 3 - TEETH[(y / 2) % TEETH.size()], y, 9, 1)
		_cut(0, y, 3 + TEETH[(y / 3 + 7) % TEETH.size()] / 2, 1)
	var at := 0
	while at < _w:
		for splinter: Array in SPLINTERS:
			_cut(at, _h - splinter[1], splinter[0], 9)
			at += splinter[0]
	for y in 13:
		_cut(_w - 16 + y + TEETH[y % 7] - 1, y, 40, 1)


func _draw_board() -> void:
	for i in CRACK.size() - 1:
		var a := Vector2(CRACK[i][0] + _w, CRACK[i][1])
		var b := Vector2(CRACK[i + 1][0] + _w, CRACK[i + 1][1])
		var steps := int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
		var thick := 2 if i < CRACK.size() / 2 else 1
		for k in steps:
			var p := Vector2i(a.lerp(b, float(k) / steps).round())
			if _in(p.x, p.y):
				_box(p.x, p.y, 1, thick, C.crack)
				_box(p.x, p.y + thick, 1, 1, C.line2)
	_nail(6, 4)


func _nail(x: int, y: int) -> void:
	_box(x, y, 3, 3, DARK)
	_box(x, y, 2, 2, C.back)
	_box(x, y, 1, 1, C.line2)


## L'asse del prezzo: un bordo da stirare, i chiodi stanno a parte.
func _price() -> Image:
	_start(Vector2i(3, 3))
	_box(0, 0, 3, 3, HOT if _hot else C.price_line)
	_box(1, 1, 1, 1, C.price)
	return _finished()


# --- Le carte piccole ---

func _small(type: StringName, asleep: bool) -> Image:
	_start(SMALL_SIZE)
	for y in _h:
		for x in _w:
			_mask[y * _w + x] = int(_in_small(type, x, y))
	_paint(SMALL)
	match type:
		&"personaggio":
			_box(1, _h - 3, _w - 2, 1, HOT_EDGE if _hot else LINE)
		&"sincronia":
			for link: Array in [[5, LINE], [13, LINE], [9, PALE]]:
				_box(link[0], 21, 5, 4, DARK)
				for side: Rect2i in [Rect2i(0, 0, 5, 1), Rect2i(0, 3, 5, 1), Rect2i(0, 0, 1, 4), Rect2i(4, 0, 1, 4)]:
					_box(link[0] + side.position.x, 21 + side.position.y, side.size.x, side.size.y, link[1])
		&"patto":
			_box(0, 20, _w, 5, HOT if _hot else SMALL.price_line)
			_box(1, 21, _w - 2, 3, SMALL.price)
			for x: int in [2, _w - 4]:
				_box(x, 21, 2, 2, DARK)
				_box(x, 21, 1, 1, PALE)
	if asleep:
		for y in _h:
			for x in _w:
				var c := _image.get_pixel(x, y)
				if c.a > 0.0 and not c.is_equal_approx(HOT):
					_image.set_pixel(x, y, NIGHT.lerp(c, ASLEEP))
	return _finished()


func _in_small(type: StringName, x: int, y: int) -> bool:
	match type:
		&"personaggio":
			var reach := absf(x + 0.5 - _w / 2.0)
			var dy := 10.0 - (y + 0.5)
			return y >= _h - 3 or (reach < 10.0 if dy <= 0.0 else reach <= sqrt(100.0 - dy * dy))
		&"sincronia":
			return y >= 3 if x < 10 else x >= 12 and y < _h - 2
	if y >= 20 and y <= 24:
		return true
	return x >= 1 and x < _w - 1 - SMALL_TEETH[(y / 2) % SMALL_TEETH.size()] \
			and x + maxi(0, 7 - y) <= _w - 2 - SMALL_TEETH[y % 5] / 2 and y < _h - SMALL_TEETH[(x / 2) % SMALL_TEETH.size()]


# --- I quadretti ---

func _start(cells: Vector2i) -> void:
	_w = cells.x
	_h = cells.y
	_image = Image.create_empty(_w, _h, false, Image.FORMAT_RGBA8)
	_mask = PackedByteArray()
	_mask.resize(_w * _h)


func _finished() -> Image:
	_image.resize(_w * CELL, _h * CELL, Image.INTERPOLATE_NEAREST)
	return _image


func _cut(x: int, y: int, w: int, h: int, on := 0) -> void:
	for j in range(maxi(y, 0), mini(y + h, _h)):
		for i in range(maxi(x, 0), mini(x + w, _w)):
			_mask[j * _w + i] = on


func _in(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < _w and y < _h and _mask[y * _w + x] == 1


## Riempie la sagoma: il bordo, un secondo bordo più scuro e il fondo.
func _paint(colours: Dictionary) -> void:
	for y in _h:
		for x in _w:
			if not _in(x, y):
				continue
			var c: Color = colours.on if _hot else colours.fill
			if not (_in(x - 1, y) and _in(x + 1, y) and _in(x, y - 1) and _in(x, y + 1)):
				c = HOT if _hot else LINE
			elif not (_in(x - 2, y) and _in(x + 2, y) and _in(x, y - 2) and _in(x, y + 2)):
				c = HOT_EDGE if _hot else colours.edge
			_image.set_pixel(x, y, c)


func _box(x: int, y: int, w: int, h: int, c: Color) -> void:
	_image.fill_rect(Rect2i(x, y, w, h), c)
