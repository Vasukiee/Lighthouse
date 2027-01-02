extends RefCounted
## Come muore un boss, disegnato quadretto per quadretto: uno diverso per ognuno. Lo usa make_deaths.gd, che ne fa
## le immagini del gioco: ridisegnarlo mentre si gioca costerebbe troppo. Dato `progress` da 0 a 1, stesso
## valore, stesso disegno, in tre strati grandi SIZE: corpo, nero e occhi. Il boss guarda sempre a destra. Ogni
## quadretto è spostato di pixel interi, mai ruotato né sfumato.
## Per un boss nuovo: la sua durata in BossDeath.DURATIONS, come si prepara in start() e come si muove in _compose().

const SIZE := Vector2i(260, 260)
const INK := {
	"1": Color("0d1115"), "2": Color("2a333b"), "3": Color("46525b"), "4": Color("65737d"),
	"5": Color("84939d"), "6": Color("a5b1b9"), "7": Color("c6d0d5"), "8": Color("e8eef1"),
}

## I pesci del Banco verso destra e verso destra in alto: grande, piccolo, lontano.
const FISH_SIDE := [
	["3....444....", "44.34556653.", ".44556677765", ".44455666765", "44.33455553.", "3....333...."],
	["3..445..", ".4456775", ".3445665", "3..334.."],
	["344"],
]
const FISH_DIAGONAL := [
	["....34565", "...456776", "..4556776", ".34556765", ".4455665.", ".344554..", "4444.3...", ".344.....", "..43....."],
	["..3456", ".45676", ".34565", "44455.", ".443..", "..4..."],
	["..4", ".4.", "3.."],
]

var kind: StringName
var progress := 0.0:
	set(value):
		progress = clampf(value, 0.0, 1.0)
		_compose()

var _body: Image
var _eyes: Image
## Dove comincia il disegno del boss dentro il riquadro grande.
var _at: Vector2i
var _eye_rects: Array[Rect2i] = []
## Verso il faro, come se il boss guardasse sempre a destra.
var _tower_way := Vector2.RIGHT
var _pieces: Array[Dictionary] = []
var _helmets: Array[Image] = []
var _torso: Image
var _body_out: Image
var _eyes_out: Image
## Il nero vero, che nel gioco sta sopra il bagliore della luce: sotto diventerebbe del colore della terra.
var _black_out: Image


## `tower_way` è da che parte sta il faro.
func start(new_kind: StringName, tower_way := Vector2.RIGHT) -> void:
	kind = new_kind
	_body = _first_frame("corpo")
	_eyes = _first_frame("occhi")
	_at = (SIZE - _body.get_size()) / 2
	_tower_way = tower_way
	_find_eyes()
	_body_out = Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	_eyes_out = _body_out.duplicate()
	_black_out = _body_out.duplicate()
	match kind:
		&"palombaro_rotto": _prepare_suit()
		&"soffio": _prepare_cloth()
		&"relitto": _prepare_list()
		&"relitto_squarciato": _prepare_hull()
		_: _prepare_shoal()
	progress = 0.0


## I tre strati di adesso, nell'ordine di DeathFrames.Layer.
func layers() -> Array[Image]:
	return [_body_out, _black_out, _eyes_out]


func _compose() -> void:
	_body_out.fill(Color.TRANSPARENT)
	_eyes_out.fill(Color.TRANSPARENT)
	_black_out.fill(Color.TRANSPARENT)
	if progress < 1.0:
		match kind:
			&"palombaro_rotto": _slump()
			&"soffio": _rip()
			&"relitto": _go_under()
			&"relitto_squarciato": _break_up()
			_: _scatter()


# --- Palombaro: si affloscia, l'acqua nera esce, l'occhio si chiude, la pozza si beve tutto. ---

const NECK := 22
## Le righe che si piegano, tra collo e stivali, e quante ne restano alla fine.
const FOLD := Vector2i(24, 55)
const FOLDS_LEFT := 7
const HELMET_MIDDLE := Vector2i(27, 13)
const TILTS: Array[float] = [0.0, -0.16, -0.34, -0.56, -0.80]


func _prepare_suit() -> void:
	var helmet := Image.create_empty(72, 72, false, Image.FORMAT_RGBA8)
	_torso = _body.duplicate()
	for y in 34:
		for x in _body.get_width():
			if y <= NECK + 1 and x > 9 or x >= 46 and y <= 32:
				var color := _body.get_pixel(x, y)
				if color.a > 0.0:
					helmet.set_pixel(x - HELMET_MIDDLE.x + 36, y - HELMET_MIDDLE.y + 36, color)
				if y < NECK or x >= 46 and y < 26:
					_torso.set_pixel(x, y, Color.TRANSPARENT)
	for tilt in TILTS:
		_helmets.append(_sheared(helmet, tilt))
	# In che ordine spariscono le righe: prima la vita, poi il petto, a gruppi, così restano delle pieghe.
	for y in range(FOLD.x, FOLD.y):
		_pieces.append({y = y, keep = absf(y - 41.0) * 0.55 + 9.0 * float(posmod(y, 5) in [0, 1]) + 2.0 * _hash(y, 3)})
	_pieces.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.keep > b.keep)


func _slump() -> void:
	var t := progress
	var feet := _at.y + _body.get_height()
	# Cede, si ferma un istante sulle ginocchia, poi crolla.
	var fall := 0.34 * _ease(t, 0.05, 0.24) + 0.66 * _ease(t, 0.27, 0.56)
	var sink := roundi(34.0 * pow(_part(t, 0.66, 0.95), 1.4))
	var rows := FOLD.y - FOLD.x
	var left := roundi(lerpf(rows, FOLDS_LEFT, fall))
	var water := feet - 5
	_puddle(Vector2i(SIZE.x / 2, feet - 4), _ease(t, 0.10, 0.60) * (1.0 - pow(_part(t, 0.76, 1.0), 1.6)))
	var kept := {}
	for i in left:
		kept[_pieces[i].y] = true
	# Dal basso: stivali fermi, poi le pieghe una sull'altra.
	var y := feet - 1 + sink
	var last := 64
	for row in range(_body.get_height() - 1, NECK - 1, -1):
		if row >= FOLD.x and row < FOLD.y and row not in kept:
			continue
		var fold := last - row > 2
		last = row
		if y < (water if sink > 0 else feet):
			_suit_row(row, y, fall, fold)
		y -= 1
	# L'elmo scende con il petto, poi ci rotola sopra di lato.
	var roll := _ease(t, 0.36, 0.62)
	var drop := rows - left + sink + roundi(roll * 9.0)
	var tilt := roundi(clampf(0.35 * fall + 0.75 * roll, 0.0, 1.0) * (TILTS.size() - 1))
	var middle := _at + HELMET_MIDDLE + Vector2i(roundi(-9.0 * roll), drop)
	var height := clampi((water if sink > 0 else feet) - (middle.y - 36), 0, 72)
	_body_out.blend_rect(_helmets[tilt], Rect2i(0, 0, 72, height), middle - Vector2i(36, 36))
	_cut_black(Rect2i(_at.x - 12, middle.y - 36, 80, feet - middle.y + 36))
	_pour(middle, feet, t)
	# L'occhio affonda con l'elmo e si chiude dalle palpebre.
	var lids := 0.45 * _ease(t, 0.14, 0.30) + 0.55 * _part(t, 0.36, 0.80)
	_fill_porthole(middle, lids, water if sink > 0 else feet)
	for rect in _eye_rects:
		var to := middle + rect.position - HELMET_MIDDLE
		_lidded(rect, to, lids, water if sink > 0 else feet)


## Una riga dello scafandro: le braccia scivolano in fuori, la stoffa si affloscia a onde.
func _suit_row(row: int, y: int, fall: float, fold: bool) -> void:
	var low := _part(row, 22, 60)
	var out := roundi(fall * (2.0 + 5.0 * low))
	var wave := roundi(fall * 2.4 * sin(row * 0.9))
	var x := _at.x + wave * int(row < FOLD.y)
	var line := Rect2i(0, row, 54, 1)
	if out > 0:
		var from := x + 12 - out
		_body_out.fill_rect(Rect2i(from, y, 29 + out * 2, 1), INK["2"])
	_body_out.blend_rect(_torso, Rect2i(0, row, 14, 1), Vector2i(x - out, y))
	_body_out.blend_rect(_torso, Rect2i(39, row, 15, 1), Vector2i(x + 39 + out, y))
	line = Rect2i(14, row, 25, 1)
	_body_out.blend_rect(_torso, line, Vector2i(x + 14, y))
	if fold:
		# L'ombra sotto la piega.
		_body_out.fill_rect(Rect2i(x + 8 + posmod(row * 7, 6), y, 26 + posmod(row * 5, 9), 1), INK["1"])


## L'acqua nera: dall'oblò, dai polsi e dalla cintura.
func _pour(middle: Vector2i, feet: int, t: float) -> void:
	var from := _part(t, 0.06, 0.26)
	var stop := _part(t, 0.52, 0.70)
	for run: Vector4i in [Vector4i(-4, 8, 4, 0), Vector4i(3, 9, 3, 1), Vector4i(-1, 9, 2, 2),
			Vector4i(-22, 26, 2, 3), Vector4i(20, 28, 2, 4), Vector4i(9, 9, 2, 5)]:
		var top := middle.y + run.y
		var long := feet - 2 - top
		if long <= 0:
			continue
		var delay := run.w * 0.10
		var a := top + int(long * pow(clampf(stop * 1.5 - delay, 0.0, 1.0), 1.5))
		var b := top + int(long * pow(clampf(from * 1.6 - delay, 0.0, 1.0), 1.6))
		for y in range(a, b):
			var sway := roundi(sin((y - t * 90.0) * 0.35 + run.w * 2.0) * 0.9)
			var wide := run.z + int(_hash(y - int(t * 60.0), run.w) > 0.6)
			_black_out.fill_rect(Rect2i(middle.x + run.x + sway, y, wide, 1), INK["1"])
			if posmod(y - int(t * 70.0) + run.w * 3, 9) < 3:
				_black_out.set_pixel(middle.x + run.x + sway, y, INK["2"])


## Una pozza a bordi irregolari: nera, con un filo di riflesso freddo.
func _puddle(center: Vector2i, amount: float) -> void:
	if amount <= 0.02:
		return
	var half := Vector2(44.0, 11.0) * sqrt(amount)
	for dy in range(-ceili(half.y), ceili(half.y) + 1):
		var part := 1.0 - pow(dy / maxf(half.y, 1.0), 2.0)
		if part <= 0.0:
			continue
		var wide := half.x * sqrt(part)
		var a := center.x - roundi(wide * (0.86 + 0.26 * _hash(dy + 40, 1)))
		var b := center.x + roundi(wide * (0.86 + 0.26 * _hash(dy + 40, 2)))
		_black_out.fill_rect(Rect2i(a, center.y + dy, b - a, 1), INK["1"])
		if dy > half.y * 0.4:
			_black_out.fill_rect(Rect2i(a + 1, center.y + dy, roundi((b - a) * 0.16), 1), INK["2"])
		if posmod(dy, 4) == 1:
			var glint := roundi(lerpf(a, b, 0.12 + 0.6 * _hash(dy, 5)))
			_black_out.fill_rect(Rect2i(glint, center.y + dy, mini(roundi(wide * 0.3), b - glint), 1), INK["2"])
			_black_out.fill_rect(Rect2i(glint + 2, center.y + dy, mini(roundi(wide * 0.1), maxi(0, b - glint - 2)), 1), INK["4"])


## Toglie il nero dove lo scafandro gli sta davanti.
func _cut_black(area: Rect2i) -> void:
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if _black_out.get_pixel(x, y).a > 0.0 and _body_out.get_pixel(x, y).a > 0.0:
				_black_out.set_pixel(x, y, Color.TRANSPARENT)


## Il nero riempie l'oblò dal bordo verso l'occhio: sono le sue palpebre.
func _fill_porthole(middle: Vector2i, closed: float, low: int) -> void:
	for y in range(-8, 12):
		for x in range(-10, 11):
			var p := Vector2(x, y - 1.5)
			var at := middle + Vector2i(x, y)
			if p.length() > 9.3 or at.y >= low:
				continue
			var open := 11.0 * (1.0 - closed)
			if closed >= 0.97 or absf(p.y - 1.5 * closed) > open * sqrt(maxf(0.0, 1.0 - pow(p.x / 11.0, 2.0) * minf(1.0, closed * 3.0))):
				_black_out.set_pixelv(at, INK["1"])


## Un occhio con le palpebre abbassate di `closed`: resta una fessura sempre più sottile, poi nulla.
func _lidded(rect: Rect2i, to: Vector2i, closed: float, low: int) -> void:
	if closed >= 0.99:
		return
	var half := Vector2(rect.size) / 2.0
	for y in mini(rect.size.y, low - to.y):
		for x in rect.size.x:
			var across := (x + 0.5 - half.x) / half.x
			var open := half.y * (1.0 - closed) * lerpf(1.0, minf(1.0, sqrt(maxf(0.0, 1.0 - across * across)) * 1.15), minf(1.0, closed * 3.0))
			# La palpebra di sopra scende di più.
			var middle := half.y + 2.0 * closed
			if absf(y + 0.5 - middle) <= maxf(open, 0.5 if absf(across) < 0.75 - 0.6 * _part(closed, 0.9, 0.99) else 0.0):
				var color := _eyes.get_pixel(rect.position.x + x, rect.position.y + y)
				# La pupilla si stringe, altrimenti la fessura sembrerebbe due occhi.
				var from_middle := (Vector2(x, y) + Vector2(0.5, 0.5) - half).length()
				if color.a < 0.5 and from_middle < 5.0 and from_middle > 3.6 * (1.0 - _part(closed, 0.3, 0.6)):
					color = _eyes.get_pixel(rect.position.x + 2, rect.position.y + int(half.y))
				if color.a > 0.0:
					_eyes_out.set_pixel(to.x + x, to.y + y, color)


# --- Relitto: la chiglia cede, le due metà si aprono, gli oblò si spengono da fuori e il mare lo riprende. ---

const KEEL := Vector2i(54, 62)
const HALF := Vector2i(168, 168)
const LEANS: Array[float] = [0.0, 0.07, 0.15, 0.24, 0.34, 0.45]
## In che ordine si spengono gli oblò: dai lati verso la prua. Gli ultimi due vanno giù accesi.
const PORTHOLES_OUT: Array[int] = [0, 7, 1, 6, 2, 5, 3, 4]
const SPLINTERS := 22


func _prepare_hull() -> void:
	_eye_rects.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.position.x < b.position.x)
	for side in 2:
		var half := Image.create_empty(HALF.x, HALF.y, false, Image.FORMAT_RGBA8)
		for y in _body.get_height():
			@warning_ignore("integer_division")
			var cut: int = KEEL.x + [3, 1, 4, 2, 5, 2][posmod(y / 2, 6)] - 1
			for x in _body.get_width():
				if (x < cut) == (side == 0) and _body.get_pixel(x, y).a > 0.0:
					half.set_pixelv(Vector2i(x, y) - KEEL + HALF / 2, _body.get_pixel(x, y))
			# Il legno vivo della rottura, e il buio dietro.
			if y > 22 and y < KEEL.y:
				for i in 3:
					half.set_pixelv(Vector2i(cut + (-1 - i if side == 0 else i), y) - KEEL + HALF / 2, INK["7" if i == 0 and y % 3 > 0 else "1"])
		var turned: Array[Image] = []
		for lean in LEANS:
			turned.append(_sheared(half, lean * (-1.0 if side == 0 else 1.0)))
		_pieces.append({turned = turned})


func _break_up() -> void:
	var t := progress
	var ground := _at.y + _body.get_height() - 3
	# Uno schianto, un attimo in bilico, poi si apre e scende.
	var open := 0.22 * _ease(t, 0.04, 0.12) + 0.78 * _ease(t, 0.20, 0.62)
	var lean := roundi(open * (LEANS.size() - 1))
	var sink := roundi(4.0 * _ease(t, 0.04, 0.12) + 96.0 * pow(_part(t, 0.30, 0.94), 1.7))
	var apart := roundi(9.0 * open)
	_sea(Vector2i(SIZE.x / 2, ground - 3), _ease(t, 0.08, 0.50) * (1.0 - pow(_part(t, 0.86, 1.0), 1.5)))
	# Finché l'acqua non c'è i remi poggiano a terra.
	var water := ground + 3 - roundi(7.0 * _ease(t, 0.10, 0.28))
	if t < 0.05:
		_body_out.blend_rect(_body, Rect2i(Vector2i.ZERO, _body.get_size()), _at)
		_eyes_out.blend_rect(_eyes, Rect2i(Vector2i.ZERO, _eyes.get_size()), _at)
		return
	for side in 2:
		var way := -1 if side == 0 else 1
		# La metà squarciata va giù per prima.
		var deep := sink + roundi(7.0 * open) * int(side == 0)
		var middle := _at + KEEL + Vector2i(way * apart, deep)
		var top := middle - HALF / 2
		var high := clampi(water - top.y, 0, HALF.y)
		_body_out.blend_rect(_pieces[side].turned[lean], Rect2i(0, 0, HALF.x, high), top)
		for i in _eye_rects.size():
			if (i < 4) != (side == 0):
				continue
			var order := PORTHOLES_OUT.find(i)
			var out := 1.0 if order > 5 else 0.14 + 0.075 * order
			var from := Vector2(_eye_rects[i].get_center() - KEEL).rotated(LEANS[lean] * way)
			_sunk_eye(_eye_rects[i], middle + Vector2i(from.round()) - _eye_rects[i].size / 2, _part(t, out - 0.06, out) if order <= 5 else 0.0, water)
	_cut_black(Rect2i(_at.x - 30, _at.y - 10, 168, 110))
	_foam(water, t)
	_fly(ground, t)


## Il Relitto intero non muore: affonda. Sbanda da un lato e va giù, e gli oblò finiscono sotto uno dopo l'altro.
const LISTS: Array[float] = [0.0, 0.03, 0.06, 0.10, 0.14, 0.18]


func _prepare_list() -> void:
	_eye_rects.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.position.x < b.position.x)
	var whole := Image.create_empty(HALF.x, HALF.y, false, Image.FORMAT_RGBA8)
	whole.blit_rect(_body, Rect2i(Vector2i.ZERO, _body.get_size()), HALF / 2 - KEEL)
	for lean in LISTS:
		_pieces.append({turned = _sheared(whole, lean)})


func _go_under() -> void:
	var t := progress
	var ground := _at.y + _body.get_height() - 3
	if t < 0.05:
		_body_out.blend_rect(_body, Rect2i(Vector2i.ZERO, _body.get_size()), _at)
		_eyes_out.blend_rect(_eyes, Rect2i(Vector2i.ZERO, _eyes.get_size()), _at)
		return
	var lean := roundi(_ease(t, 0.10, 0.60) * (LISTS.size() - 1))
	# Cede di colpo, resta un attimo a galla, poi scende.
	var deep := roundi(5.0 * _ease(t, 0.05, 0.14) + 98.0 * pow(_part(t, 0.24, 0.92), 1.5))
	_sea(Vector2i(SIZE.x / 2, ground - 3), _ease(t, 0.05, 0.40) * (1.0 - pow(_part(t, 0.86, 1.0), 1.5)))
	var water := ground + 3 - roundi(7.0 * _ease(t, 0.08, 0.24))
	var middle := _at + KEEL + Vector2i(0, deep)
	var top := middle - HALF / 2
	_body_out.blend_rect(_pieces[lean].turned, Rect2i(0, 0, HALF.x, clampi(water - top.y, 0, HALF.y)), top)
	for rect in _eye_rects:
		var from := Vector2(rect.get_center() - KEEL).rotated(LISTS[lean])
		_sunk_eye(rect, middle + Vector2i(from.round()) - rect.size / 2, 0.0, water)
	_cut_black(Rect2i(_at.x - 30, _at.y - 10, 168, 110))
	_foam(water, t)


## L'acqua nera che si apre sotto la nave, larga quanto lei.
func _sea(center: Vector2i, amount: float) -> void:
	var half := Vector2(66.0, 10.0) * Vector2(sqrt(amount), sqrt(amount))
	for dy in range(-ceili(half.y), ceili(half.y) + 1):
		var part := 1.0 - pow(dy / maxf(half.y, 1.0), 2.0)
		if part <= 0.0 or amount <= 0.02:
			continue
		var wide := half.x * sqrt(part)
		var a := center.x - roundi(wide * (0.9 + 0.2 * _hash(dy + 40, 1)))
		var b := center.x + roundi(wide * (0.9 + 0.2 * _hash(dy + 40, 2)))
		_black_out.fill_rect(Rect2i(a, center.y + dy, b - a, 1), INK["1"])
		if posmod(dy, 3) == 1:
			var glint := roundi(lerpf(a, b, fposmod(_hash(dy, 5) + progress * 0.35, 0.8)))
			_black_out.fill_rect(Rect2i(glint, center.y + dy, mini(14, b - glint), 1), INK["2"])
			_black_out.fill_rect(Rect2i(glint + 4, center.y + dy, mini(4, maxi(0, b - glint - 4)), 1), INK["4"])


## La schiuma dove il legno entra nell'acqua.
func _foam(water: int, t: float) -> void:
	if t < 0.24 or t > 0.93:
		return
	for x in range(_at.x - 20, _at.x + _body.get_width() + 20):
		if _body_out.get_pixel(x, water - 1).a > 0.0 and _hash(x, int(t * 24.0)) > 0.35:
			_body_out.set_pixel(x, water - int(_hash(x, int(t * 24.0) + 9) > 0.6), INK["7"])


## Un oblò che scende: sott'acqua si intravede ancora un poco, poi si spegne.
func _sunk_eye(rect: Rect2i, to: Vector2i, closed: float, water: int) -> void:
	var under := clampf((to.y + rect.size.y / 2.0 - water) / 9.0, 0.0, 1.0)
	if closed >= 1.0 or under >= 1.0:
		return
	var keep := 1.0 - maxf(closed, under)
	for y in rect.size.y:
		for x in rect.size.x:
			var color := _eyes.get_pixelv(rect.position + Vector2i(x, y))
			if absf(y + 0.5 - rect.size.y / 2.0) <= maxf(0.5, keep * rect.size.y / 2.0) and color.a > 0.0:
				_eyes_out.set_pixelv(to + Vector2i(x, y), color)


## Le schegge dello schianto: saltano, ricadono e restano un attimo a galla.
func _fly(ground: int, t: float) -> void:
	for i in SPLINTERS:
		var from := 0.05 + 0.16 * float(i % 3 == 0)
		var u := (t - from) * 1.5
		if u < 0.0 or t > 0.62 + 0.2 * _hash(i, 4):
			continue
		var speed := Vector2(lerpf(-78.0, 78.0, _hash(i, 1)), -lerpf(40.0, 105.0, _hash(i, 2)))
		var at := Vector2(_at + KEEL) + Vector2(0, -22.0 + 30.0 * _hash(i, 3)) + speed * u + Vector2(0, 190.0 * u * u)
		at.y = minf(at.y, ground - 2 - roundi(6.0 * _hash(i, 6)))
		var long := 2 + i % 3
		var way := Vector2i(1, [0, 1, -1][(i + int(t * 14.0)) % 3] if at.y < ground - 9 else 0)
		for k in long:
			var p := Vector2i(at.round()) + way * k
			_body_out.set_pixelv(p, INK[["7", "5", "4"][i % 3]])
			_body_out.set_pixelv(p + Vector2i(0, 1), INK["1"])


# --- Soffio: si strappa come una vela, il vento porta via i teli. ---

## I teli, da sottovento: manica, due metà della veste, altra manica, cappuccio. Dove sono attaccati,
## quando si staccano e a che quota volano: ognuno la sua, così non si incrociano mai.
const SHEETS: Array[Dictionary] = [
	{hinge = Vector2(7, 12), leave = 0.10, lane = -5.0},
	{hinge = Vector2(17, 33), leave = 0.21, lane = 2.0},
	{hinge = Vector2(27, 33), leave = 0.33, lane = 9.0},
	{hinge = Vector2(37, 12), leave = 0.42, lane = 7.0},
	{hinge = Vector2(22, 0), leave = 0.57, lane = -3.0},
]
const HOOD := 4
const FLIGHT := 0.41
## Quando si spegne ogni occhio, dal basso: uno per telo che parte, gli ultimi due con il cappuccio.
const EYES_OUT: Array[float] = [0.22, 0.33, 0.45, 0.54, 0.66, 0.70]


func _prepare_cloth() -> void:
	for i in SHEETS.size():
		var piece := SHEETS[i].duplicate()
		piece.columns = {}
		piece.long = 0
		_pieces.append(piece)
	for x in _body.get_width():
		for y in _body.get_height():
			if _body.get_pixel(x, y).a > 0.0:
				var piece := _pieces[_sheet_of(x, y)]
				if x not in piece.columns:
					piece.columns[x] = PackedInt32Array()
				piece.columns[x].append(y)
				piece.long = maxi(piece.long, y - int(piece.hinge.y) + 1)
	# Dal basso; tra due alla stessa altezza prima quello sottovento.
	_eye_rects.sort_custom(func(a: Rect2i, b: Rect2i) -> bool:
		return a.position.y > b.position.y or a.position.y == b.position.y and a.position.x < b.position.x)


## Di che telo è un quadretto. Gli strappi sono a denti.
func _sheet_of(x: int, y: int) -> int:
	@warning_ignore("integer_division")
	var tooth := roundi(3.0 * (_hash(5, y / 3) - 0.5))
	@warning_ignore("integer_division")
	var hem := 34 + roundi(5.0 * _hash(x / 2, 6))
	if y < 12 or x >= 15 and x <= 30 and y < hem:
		return HOOD
	if x < (15 if y < 34 else 13 + tooth) and y < 50:
		return 0
	if x > (30 if y < 34 else 31 + tooth) and y < 50:
		return 3
	return 1 if x < 22 + tooth else 2


func _rip() -> void:
	# Il cappuccio per ultimo: chi parte da dietro gli passa dietro.
	for i: int in [3, 2, 1, 0, HOOD]:
		_sheet(_pieces[i])
	for i in _eye_rects.size():
		var rect := _eye_rects[i]
		var u := _part(progress, EYES_OUT[i] - 0.13, EYES_OUT[i])
		var hood := _pieces[HOOD]
		var middle := Vector2(rect.position) + Vector2(rect.size) / 2.0
		var spine := _spine(hood)
		var at := _on_sheet(hood, spine, middle)
		_shrinking_eye(rect, Vector2i((at - Vector2(rect.size) / 2.0).round()), u)


## Quanto è piegato dal vento un telo, all'altezza `y` del corpo: 0 pende, PI/2 è steso.
func _bend(piece: Dictionary, y: float) -> float:
	var lean := 0.62 * _ease(progress, 0.0, 0.30) * clampf((y - 6.0) / 42.0, 0.0, 1.0)
	# Prima di staccarsi si gonfia e si apre lo strappo.
	lean += 0.42 * _ease(progress, maxf(0.0, piece.leave - 0.13), piece.leave) * clampf((y - piece.hinge.y) / 12.0, 0.0, 1.0)
	var free := _ease(progress, piece.leave, piece.leave + FLIGHT * 0.50)
	# L'onda è la stessa per tutti: volano paralleli.
	var wave := 0.52 * sin((y - piece.hinge.y) * 0.20 - progress * 17.0)
	return clampf(lerpf(lean, 1.24 + wave, free), 0.0, 1.75)


## La linea di mezzo del telo, un punto ogni mezzo quadretto dall'attacco in giù.
func _spine(piece: Dictionary) -> PackedVector2Array:
	var u := _part(progress, piece.leave, piece.leave + FLIGHT)
	var at: Vector2 = Vector2(_at) + piece.hinge
	# L'attacco segue la piega di chi gli sta sopra.
	if piece.hinge.y > 14.0:
		for y in range(6, int(piece.hinge.y)):
			at.x -= tan(_bend(_pieces[HOOD], y)) * (1.0 - u)
	at += Vector2(-88.0 * pow(u, 1.45), piece.lane * smoothstep(0.0, 1.0, minf(1.0, u * 1.6)))
	var result := PackedVector2Array()
	for i in piece.long * 2 + 1:
		result.append(at)
		var bend := _bend(piece, piece.hinge.y + i * 0.5)
		at += Vector2(-sin(bend), cos(bend)) * 0.5
	return result


## Dove finisce un punto del corpo, sul telo piegato.
func _on_sheet(piece: Dictionary, spine: PackedVector2Array, p: Vector2) -> Vector2:
	var row := clampi(int((p.y - piece.hinge.y) * 2.0), 0, spine.size() - 1)
	var free := _ease(progress, piece.leave, piece.leave + FLIGHT * 0.50)
	return spine[row] + Vector2.RIGHT.rotated(_bend(piece, p.y) * free) * (p.x - piece.hinge.x)


## Un telo: attaccato in alto finché tiene, poi in volo, steso dal vento, sfilacciato dal fondo.
func _sheet(piece: Dictionary) -> void:
	var u := _part(progress, piece.leave, piece.leave + FLIGHT)
	if u >= 1.0:
		return
	var free := _ease(progress, piece.leave, piece.leave + FLIGHT * 0.50)
	var spine := _spine(piece)
	var across := PackedVector2Array()
	for i in spine.size():
		across.append(Vector2.RIGHT.rotated(_bend(piece, piece.hinge.y + i * 0.5) * free))
	# In volo ogni quadretto si posa due volte per lato: girato, non lascia buchi.
	var fine := 2 if u > 0.0 else 1
	for x: int in piece.columns:
		@warning_ignore("integer_division")
		var thread := _hash(x / 2, 21)
		var from := int(piece.long * pow(u, 3.0) * (0.30 + 0.45 * _hash(x, 22)))
		var to: int = piece.long - int(piece.long * pow(u, 2.1) * (0.70 + 0.45 * thread))
		for y: int in piece.columns[x]:
			var row := y - int(piece.hinge.y)
			if row < from or row >= to:
				continue
			var color := _body.get_pixel(x, y)
			if u > 0.0 and color.is_equal_approx(INK["1"]):
				color = _lining(x, y, u)
			for part in fine:
				var i := row * 2 + part
				for side in fine:
					var at: Vector2 = spine[i] + across[i] * (x - piece.hinge.x + side * 0.5)
					_body_out.set_pixelv(Vector2i(at.round()), color)


## Il vuoto del cappuccio, in volo, si chiude dai bordi: è il rovescio della stoffa.
func _lining(x: int, y: int, u: float) -> Color:
	var open := Vector2((x - 22.0) / 6.0, (y - 18.0) / 15.0).length()
	if open < 1.1 - 2.4 * u:
		return INK["1"]
	return INK["3" if posmod(x, 3) else "2"]


# --- Banco: la palla si apre in tanti pesci. ---

## Quanti pesci lascia ogni misura, e quanto sono grandi al massimo: come FISH_SIDE.
const FISH_COUNT: Dictionary[StringName, int] = {&"banco": 26, &"banco_meta": 14, &"banco_quarto": 8}
const BIGGEST_FISH: Dictionary[StringName, int] = {&"banco": 0, &"banco_meta": 0, &"banco_quarto": 1}


func _prepare_shoal() -> void:
	var size := _body.get_size()
	var middle := Vector2(size) / 2.0
	# Un banco più piccolo si sparge anche meno lontano.
	var share := size.x / 64.0
	for i in _eye_rects.size():
		var at := Vector2(_eye_rects[i].get_center())
		_pieces.append({at = at, eye = i, leave = 0.0})
	# Gli altri riempiono la palla a spirale, dove non c'è già un occhio.
	var turn := 0
	while _pieces.size() < FISH_COUNT[kind] and turn < 200:
		var at := middle + Vector2.from_angle(turn * 2.39996) * Vector2(29.0, 25.0) * share * sqrt(fposmod(turn * 0.0625 + 0.03, 1.0))
		turn += 1
		if _pieces.all(func(p: Dictionary) -> bool: return at.distance_to(p.at) > 7.5):
			_pieces.append({at = at, eye = -1})
	for i in _pieces.size():
		var piece := _pieces[i]
		var way: Vector2 = (piece.at - middle).normalized()
		piece.way = way.rotated(0.5 * (_hash(i, 1) - 0.5))
		var far := (piece.at as Vector2).distance_to(middle) / (28.0 * share)
		# Chi sta fuori parte prima. Gli occhi a coppie, da parti opposte.
		piece.leave = 0.10 + 0.30 * (1.0 - far) + 0.12 * _hash(i, 2)
		if piece.eye >= 0:
			piece.leave = 0.12 + 0.07 * floorf(fposmod(way.angle(), PI) / PI * 5.0)
		# Verso il faro si va poco lontano: non devono sembrare un attacco.
		piece.far = lerpf(0.5, 1.0, share) * (62.0 + 22.0 * _hash(i, 3)) * (1.0 - 0.55 * maxf(0.0, piece.way.dot(_tower_way)))
		if piece.way.dot(_tower_way) > 0.3:
			piece.leave = minf(piece.leave, 0.33)
		piece.lasts = 0.47 + 0.06 * _hash(i, 4)
		if piece.eye >= 0:
			piece.far *= 0.72
		piece.image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var color := _body.get_pixel(x, y)
			if color.a == 0.0:
				continue
			var best := 0
			var nearest := INF
			for i in _pieces.size():
				var d := Vector2(x, y).distance_squared_to(_pieces[i].at)
				if d < nearest:
					nearest = d
					best = i
			_pieces[best].image.set_pixel(x, y, color)


func _scatter() -> void:
	for piece in _pieces:
		if progress < piece.leave:
			var loose := roundi(3.0 * _part(progress, 0.03, piece.leave + 0.05))
			_body_out.blend_rect(piece.image, Rect2i(Vector2i.ZERO, _body.get_size()), _at + Vector2i((piece.way * loose).round()))
	for i in _pieces.size():
		var piece := _pieces[i]
		var u := _part(progress, piece.leave, piece.leave + piece.lasts)
		if progress < piece.leave:
			if piece.eye >= 0:
				var loose := roundi(3.0 * _part(progress, 0.03, piece.leave + 0.05))
				var moved := Vector2i((piece.way * loose).round())
				_shrinking_eye(_eye_rects[piece.eye], _at + _eye_rects[piece.eye].position + moved, _fading(moved))
			continue
		if u >= 1.0:
			continue
		# Uno scatto, poi si allontana.
		var gone: float = piece.far * (0.65 * u + 0.35 * (1.0 - pow(1.0 - u, 3.0)))
		var at: Vector2 = Vector2(_at) + piece.at + piece.way * (3.0 + gone)
		var big := BIGGEST_FISH[kind] + int(piece.eye < 0 and i % 3 != 0)
		var size := mini(2, big + int(u > 0.5) + int(u > 0.8))
		_fish(Vector2i(at.round()), piece.way, size, int(u * 12.0 + i) % 2)
		if piece.eye >= 0:
			var rect := _eye_rects[piece.eye]
			var head: Vector2 = piece.way * minf(1.0, u * 8.0) * 2.0
			var to := Vector2i((at + head).round()) - rect.size / 2
			_shrinking_eye(rect, to, _fading(Vector2(to - _at - rect.position)))


## Gli occhi del Banco si restringono tutti insieme appena la palla si apre. Chi si allontana si spegne
## prima, e verso il faro prima di un metro: sparsi non devono sembrare tanti nemici.
func _fading(moved: Vector2) -> float:
	return maxf(_part(progress, 0.03, 0.47), maxf(moved.length() / 26.0, moved.dot(_tower_way) / 11.0))


## Un pesce in una di otto direzioni: due disegni, specchiati o messi in piedi.
func _fish(at: Vector2i, way: Vector2, size: int, wag: int) -> void:
	var cells := fish_cells(at, way, size, wag)
	for cell: Vector2i in cells:
		_body_out.set_pixelv(cell, INK[cells[cell]])


## I suoi quadretti → il colore di ognuno, in INK.
static func fish_cells(at: Vector2i, way: Vector2, size: int, wag: int) -> Dictionary[Vector2i, String]:
	var result: Dictionary[Vector2i, String] = {}
	var eighth := posmod(roundi(way.angle() / (PI / 4.0)), 8)
	var rows: Array = (FISH_DIAGONAL if eighth % 2 == 1 else FISH_SIDE)[size]
	var high := rows.size()
	var wide: int = rows[0].length()
	var shift := Vector2i(wide, high) / 2
	for y in high:
		for x in wide:
			var ink: String = rows[y][x]
			if ink == ".":
				continue
			var p := Vector2i(x, y) - shift
			if eighth % 2 == 0:
				# La coda batte.
				if x < wide / 3:
					p.y += wag
				p = [p, Vector2i(p.y, p.x), Vector2i(-p.x, p.y), Vector2i(p.y, -p.x)][eighth / 2]
			else:
				p = [Vector2i(p.x, -p.y), Vector2i(-p.x, -p.y), Vector2i(-p.x, p.y), p][eighth / 2]
			result[at + p] = ink
	return result


# --- Pezzi comuni. ---

## Un occhio tondo che si restringe verso il centro, un giro di quadretti alla volta, fino a nulla.
func _shrinking_eye(rect: Rect2i, to: Vector2i, closed: float) -> void:
	if closed >= 1.0:
		return
	var half := Vector2(rect.size) / 2.0
	var reach := (half.x + 0.3) * (1.0 - closed)
	for y in rect.size.y:
		for x in rect.size.x:
			if closed > 0.0 and (Vector2(x, y) + Vector2(0.5, 0.5) - half).length() > reach:
				continue
			var color := _eyes.get_pixel(rect.position.x + x, rect.position.y + y)
			if color.a > 0.0:
				_eyes_out.set_pixel(to.x + x, to.y + y, color)


## Gli occhi del fotogramma, uno per uno: macchie staccate tra loro.
func _find_eyes() -> void:
	_eye_rects.clear()
	var seen := {}
	for y in _eyes.get_height():
		for x in _eyes.get_width():
			if Vector2i(x, y) in seen or _eyes.get_pixel(x, y).a == 0.0:
				continue
			var rect := Rect2i(x, y, 1, 1)
			var open: Array[Vector2i] = [Vector2i(x, y)]
			seen[Vector2i(x, y)] = true
			while not open.is_empty():
				var p: Vector2i = open.pop_back()
				rect = rect.merge(Rect2i(p, Vector2i.ONE))
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var q := p + Vector2i(dx, dy)
						if q not in seen and Rect2i(Vector2i.ZERO, _eyes.get_size()).has_point(q) and _eyes.get_pixelv(q).a > 0.0:
							seen[q] = true
							open.append(q)
			_eye_rects.append(rect)


## Inclinato spostando righe e colonne intere, tre volte: nessun quadretto si sfuma o si perde.
static func _sheared(source: Image, angle: float) -> Image:
	var result := source
	for step: Vector2 in [Vector2(-tan(angle / 2.0), 0), Vector2(0, sin(angle)), Vector2(-tan(angle / 2.0), 0)]:
		var next := Image.create_empty(source.get_width(), source.get_height(), false, Image.FORMAT_RGBA8)
		for i in source.get_width():
			var off := i - source.get_width() / 2
			if step.x != 0.0:
				next.blit_rect(result, Rect2i(0, i, source.get_width(), 1), Vector2i(roundi(off * step.x), i))
			else:
				next.blit_rect(result, Rect2i(i, 0, 1, source.get_height()), Vector2i(i, roundi(off * step.y)))
		result = next
	return result


## Il disegno fermo, con tutti gli occhi aperti.
func _first_frame(part: String) -> Image:
	var image := (load(EnemyView.ART_PATH % [kind, part]) as Texture2D).get_image()
	image.convert(Image.FORMAT_RGBA8)
	var high := image.get_height()
	var body: Texture2D = load(EnemyView.ART_PATH % [kind, "corpo"])
	@warning_ignore("integer_division")
	return image.get_region(Rect2i(0, 0, body.get_width() / EnemyView.BODY_FRAMES, high))


# --- Nenia: il velo si stende sul fondo e lei ci si corica, apre gli occhi un'ultima volta e li chiude. Provvisoria. ---

const HEAD := Vector2i(41, 17)
const OPEN_EYES := [Vector2i(-6, 0), Vector2i(1, 0)]


## Quanta parte del tratto da `from` a `to` è passata.
static func _part(t: float, from: float, to: float) -> float:
	return clampf((t - from) / (to - from), 0.0, 1.0)


static func _ease(t: float, from: float, to: float) -> float:
	return smoothstep(0.0, 1.0, _part(t, from, to))


## Sempre lo stesso numero, tra 0 e 1, per la stessa coppia.
static func _hash(a: int, b: int) -> float:
	return fposmod(sin(a * 127.1 + b * 311.7) * 43758.5453, 1.0)
