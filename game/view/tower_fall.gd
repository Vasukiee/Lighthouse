class_name TowerFall
extends Node2D
## Il faro che crolla. Tutto dipende da `t`, in secondi: trema, poi la torre sprofonda storta dentro le sue macerie
## o si rovescia di lato, e si alza la polvere. Lo guida Ending.

const SHAKE_S := 0.35
const DOWN_S := Vector2(0.35, 1.0)
## Il riquadro della torre, come lo dà TowerUpgrades.tower_image().
const SIZE := Vector2i(23, 31)
const TOP := Vector2(-11.5, -15.5)
## La torre va dalla prima riga a questa; sotto c'è lo scoglio, che resta.
const TOWER_ROWS := 23
## Da questa in giù la torre non trema.
const SHAKEN_ROWS := 18
const DROP := 21.0
const LEAN := 7.0
## Quando le pietre sono a terra e la polvere è posata.
const REST_S := 2.0
## Le scosse prima di cadere: di quanti pixel e quante al secondo.
const SHAKE_PX := 1.2
const SHAKES_PER_S := 7.0
const SIDE_ANGLE := deg_to_rad(86.0)
## Attorno a che cosa si rovescia, il suo piede destro, e di quanto intanto affonda.
const PIVOT := Vector2(3.5, 8.0)
const SIDE_SINK := 6.0
## Cadendo di lato le costole di sotto, da questa colonna in poi, si piantano a terra: più giù di così non si vedono.
const LOW_RIB := 15
const GROUND_PX := 12.0
## Toccata terra rimbalza una volta.
const BOUNCE := deg_to_rad(7.0)
const BOUNCE_S := 0.16
const NIGHT := Color(0.8, 0.84, 0.9)
const DUST: Array[Color] = [Color("a59a86"), Color("6d6557"), Color(0.07, 0.09, 0.115)]
const TINTS := {"1": Color("0d1115"), "2": Color("2a333b"), "3": Color("46525b"), "4": Color("65737d"), "5": Color("84939d"), "6": Color("a5b1b9"),
		"n": Color("625c4e"), "b": Color("958d78")}
## Quello che resta: conci, un pezzo di muro ancora a strisce, il cappello della lanterna di traverso.
const RUBBLE: Array[String] = [
	"............11.........",
	"......11...1331........",
	".....1541.154311.......",
	"....155431144331..11...",
	"...1144311111331.1221..",
	".1155113315541311233211",
	"155431111543311133112221",
	"114311221133112211331111",
	".1111111111111111111111.",
]
## Il teschio e qualche costola in cima alle macerie del faro delle ossa.
const BONES: Array[String] = [
	"",
	".................b",
	"...............nb.",
	"...............b..",
	"......bbbbb....n..",
	"......b1b1b.......",
	"......nbbbn..bbn..",
	".......b1b........",
	"",
]

## La torre con la lampada accesa e senza: si passa dall'una all'altra con `lamp`, da 1 a 0.
var lit: Texture2D
var unlit: Texture2D
var t := 0.0
var lamp := 1.0
## Senza scosse.
var gentle := false
## Vero se cade di lato, falso se sprofonda dritto.
var sideways := false
## Vero se è il faro delle ossa.
var bones := false


## Quanto è già scesa, da 0 a 1.
func fallen() -> float:
	var x := clampf((t - DOWN_S.x) / (DOWN_S.y - DOWN_S.x), 0.0, 1.0)
	return x * x


func _draw() -> void:
	var down := fallen()
	var shake := 0.0
	if not gentle and t > 0.0 and t < DOWN_S.y:
		shake = roundf(SHAKE_PX * sin(t * TAU * SHAKES_PER_S) * minf(1.0, t / SHAKE_S + 0.3))
	var dark := Color.WHITE.lerp(NIGHT, 1.0 - lamp)
	# Lo scoglio alla base: sparisce sotto le macerie.
	_rows(TOWER_ROWS, SIZE.y, 0.0, 0.0, 0.0, dark)
	if sideways:
		_topple(down, shake, dark)
	else:
		_rows(0, TOWER_ROWS, roundf(DROP * down), LEAN * down, shake, dark)
	_rubble(down)
	_dust()


## Le righe dell'immagine, scese di `drop` e spostate tanto più quanto più sono in alto. Sotto terra non si vedono.
func _rows(from: int, to: int, drop: float, lean: float, shake: float, dark: Color) -> void:
	for y in range(from, to):
		if y + drop >= TOWER_ROWS and from == 0:
			break
		var aside := roundf(lean * (TOWER_ROWS - y) / TOWER_ROWS) + (shake if y < SHAKEN_ROWS else 0.0)
		var place := Rect2(TOP + Vector2(aside, y + drop), Vector2(SIZE.x, 1))
		draw_texture_rect_region(unlit, place, Rect2(0, y, SIZE.x, 1), dark)
		if lamp > 0.0:
			draw_texture_rect_region(lit, place, Rect2(0, y, SIZE.x, 1), Color(1, 1, 1, lamp))


## Ruota tutta la torre attorno al piede destro, un pixel per volta: niente bordi sfumati.
func _topple(down: float, shake: float, dark: Color) -> void:
	var angle := down * SIDE_ANGLE
	if t > DOWN_S.y and t < DOWN_S.y + BOUNCE_S:
		angle -= BOUNCE * sin((t - DOWN_S.y) / BOUNCE_S * PI)
	var sunk := Vector2(0.0, roundf(SIDE_SINK * down))
	var aside := Vector2(shake if down < 0.3 else 0.0, 0.0)
	for y in range(-18, 16):
		for x in range(-13, 30):
			var at := Vector2(x, y) + Vector2(0.0, 0.5)
			var pixel := Vector2i(((at - aside - PIVOT - sunk).rotated(-angle) + PIVOT - TOP).floor())
			if not Rect2i(0, 0, SIZE.x, TOWER_ROWS).has_point(pixel):
				continue
			if bones and pixel.x >= LOW_RIB and at.y > GROUND_PX:
				continue
			var place := Rect2(at - Vector2(0.5, 0.5), Vector2.ONE)
			draw_texture_rect_region(unlit, place, Rect2(pixel, Vector2.ONE), dark)
			if lamp > 0.0:
				draw_texture_rect_region(lit, place, Rect2(pixel, Vector2.ONE), Color(1, 1, 1, lamp))


## Cresce dal basso mentre la torre scende.
func _rubble(down: float) -> void:
	var rows := roundi(RUBBLE.size() * clampf(down * 1.5 - 0.1, 0.0, 1.0))
	if sideways:
		rows = mini(rows, 5)
	for i in rows:
		var y := RUBBLE.size() - rows + i
		# Le righe più alte appena spuntate sono più strette: la punta del mucchio.
		for x in RUBBLE[i].length():
			var c := RUBBLE[i][x]
			if bones and x < BONES[i].length() and BONES[i][x] != ".":
				c = BONES[i][x]
			if c != "." and not (sideways and x > 15):
				draw_rect(Rect2(-12.5 + x, 12.5 - RUBBLE.size() + y, 1, 1), _tint(TINTS[c]))


## Con la luce le pietre sono chiare, al buio appena più del terreno, come il faro spento.
func _tint(c: Color) -> Color:
	return c.lerp(Color(c.r * 0.75, c.g * 0.79, c.b * 0.85), 1.0 - lamp)


## Sbuffi a quadretti, che si allargano dalla base e si assottigliano, e qualche pietra che salta.
func _dust() -> void:
	for i in 30:
		# Numeri sparsi ma sempre gli stessi: due cadute si somigliano, due sbuffi no.
		var far := fposmod(i * 0.618034, 1.0)
		var high := fposmod(i * 0.381966, 1.0)
		# I primi escono mentre scende, gli altri tutti insieme quando tocca terra.
		var start := 0.1 + 0.6 * i / 14.0 if i <= 14 else 0.95 + 0.015 * (i - 14)
		var age := (t - start) / (0.55 + 0.25 * far)
		if age <= 0.0 or age >= 1.0:
			continue
		var side := -1.0 if i % 2 == 0 else 1.0
		var from := 9.0 if sideways and i > 14 else 0.0
		var strong := 0.4 + 0.6 * clampf((start - 0.2) / 0.5, 0.0, 1.0)
		var out := (1.0 - (1.0 - age) * (1.0 - age)) * strong
		var at := Vector2(from + side * (5.0 + (8.0 + 14.0 * far) * out), 9.0 - (2.0 + 6.0 * high) * out)
		var side_px := roundf(lerpf(5.0, 1.0, age) * (0.6 + 0.4 * strong))
		draw_rect(Rect2((at - Vector2.ONE * side_px / 2.0).round() - Vector2(0.5, 0.5), Vector2(side_px + 1.0, side_px)),
				DUST[0].lerp(DUST[1], far).lerp(DUST[2], 1.0 - lamp))
	for i in 7:
		var age := (t - 0.3 - 0.1 * i) / 0.42
		if age <= 0.0 or age >= 1.0:
			continue
		var side := -1.0 if i % 3 == 0 else 1.0
		var at := Vector2(side * (3.0 + (6.0 + 2.5 * i) * age), 2.0 + 9.0 * age - 22.0 * age * (1.0 - age))
		draw_rect(Rect2(at.round() - Vector2(0.5, 0.5), Vector2(2, 2)), _tint(TINTS["4"]))
