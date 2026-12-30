class_name TutorialPicture
extends Control
## I disegni del tutorial, uno per pagina, a pixel netti. Nel buio ci sono solo occhi e alla luce nessuna
## creatura del gioco: quali occhi siano di chi si scopre giocando.

## La misura per cui sono pensati: in un riquadro più grande stanno al centro.
const BASE := Vector2(316, 176)
const DARK := Color(0.02, 0.027, 0.04)
const WARM := Color("f2b45c")
const PALE := Color("fff0c8")
const BONE := Color("d9e2e4")
const INK := Color(0.078, 0.063, 0.043)
const FONT: Font = preload("res://ui/caratteri/piccolo.res")
const TEXT_SIZE := 12
## Quanto è forte la luce del faro nei disegni, dal bordo al centro.
const GLOW: Array[float] = [0.22, 0.36, 0.54]
const EYES: Array[StringName] = [&"naufrago", &"levriero", &"polena", &"grappolo", &"granchio", &"falena"]
const TOWER: Texture2D = preload("res://art/faro.png")
const HEROES: Array[Texture2D] = [
	preload("res://art/becchino.png"), preload("res://art/veggente.png"), preload("res://art/guardiano.png"),
	preload("res://art/cerusico.png"),
]
const OIL: Texture2D = preload("res://art/icona_olio.png")
const EYE_COIN: Texture2D = preload("res://art/icona_occhi.png")
## Una carta per tipo, tra quelle che si possono proporre al Guardiano quando entra.
const CARDS: Array[Texture2D] = [
	preload("res://art/icona_cristallo.png"), preload("res://art/icona_fossa_luminosa.png"), preload("res://art/icona_olio_nero.png"),
]
## Una mano che indica, vista dal dorso: # contorno, o pelle.
const HAND: Array[String] = [
	"...##......",
	"..#oo#.....",
	"..#oo#.....",
	"..#oo#.....",
	"..#oo###...",
	"..#oo#oo##.",
	"###oo#oo#o#",
	"#o#oooooo##",
	"#ooooooooo#",
	".#oooooooo#",
	"..#ooooooo#",
	"...#oooooo#",
	"...########",
]
## Una creatura qualsiasi, che non somiglia a nessuna di quelle del gioco: di profilo, gobba, con un braccio
## teso verso il faro alla sua destra.
const WALKER: Array[String] = [
	"...........###..",
	"..........#####.",
	"...####...#####.",
	"..#############.",
	".###########.#..",
	".##########.....",
	".###############",
	".###############",
	".########.....##",
	".########......#",
	"..#######.......",
	"..#######.......",
	"..########......",
	"..#########.....",
	"..####.####.....",
	".####...####....",
	".###.....###....",
	"###......###....",
	"###.......##....",
	"##........###...",
	"####......#####.",
]

var page := 0:
	set(value):
		page = value
		queue_redraw()

## Gli occhi già disegnati, senza bordi vuoti: si preparano la prima volta che servono.
var _eyes: Dictionary[StringName, Texture2D] = {}


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), DARK)
	draw_set_transform(((size - BASE) / 2.0).floor())
	match page:
		0:
			_draw_night()
		1:
			_draw_eyes()
		2:
			_draw_lights()
		3:
			_draw_heroes()
		4:
			_draw_goods()
		5:
			_draw_orders()


## Occhi da ogni lato, in cammino verso il faro.
func _draw_night() -> void:
	const CENTER := Vector2(158, 90)
	const PLACES: Array[Vector2] = [
		Vector2(40, 34), Vector2(272, 40), Vector2(30, 104), Vector2(284, 112), Vector2(78, 154), Vector2(236, 152),
	]
	_draw_glow(CENTER, 58.0)
	_draw_sprite(TOWER, CENTER, 2)
	for i in PLACES.size():
		_draw_sprite(_eyes_of(EYES[i]), PLACES[i], 2)
		# Tre passi ancora da fare, sempre più deboli.
		var way := (CENTER - PLACES[i]).normalized()
		for step in 3:
			_draw_dot(PLACES[i] + way * (28.0 + step * 9.0), 2.0, Color(BONE, 0.75 - step * 0.2))


## A sinistra il buio, con occhi tutti diversi; a destra chi è entrato nella luce viene colpito.
func _draw_eyes() -> void:
	const CENTER := Vector2(238, 88)
	const TARGET := Vector2(194, 98)
	const PLACES: Array[Vector2] = [
		Vector2(36, 34), Vector2(104, 34), Vector2(36, 88), Vector2(104, 88), Vector2(36, 142), Vector2(104, 142),
	]
	for i in PLACES.size():
		_draw_sprite(_eyes_of(EYES[i]), PLACES[i], 2)
	_draw_glow(CENTER, 72.0)
	_draw_sprite(TOWER, CENTER, 2)
	_draw_pixels(WALKER, TARGET - Vector2(16, 20), 2.0)
	draw_line(CENTER + Vector2(-4, -16), TARGET + Vector2(15, -14), PALE, 3.0)
	for i in 5:
		var ray := Vector2.from_angle(PI + (i - 2) * 0.4)
		draw_line(TARGET + Vector2(0, -7) + ray * 20.0, TARGET + Vector2(0, -7) + ray * 27.0, PALE, 2.0)


## Le tre luci in proporzione, con i nomi delle fasce. Meno fasce, più forte.
func _draw_lights() -> void:
	const CORE := 34.0
	const RING := 17.0
	const LIGHTS: Array[Dictionary] = [
		{name = "stretta", x = 34.0, bands = ["cuore"], power = 0.9},
		{name = "media", x = 124.0, bands = ["cuore", "bordo"], power = 0.55},
		{name = "larga", x = 248.0, bands = ["cuore", "centro", "bordo"], power = 0.36},
	]
	for light in LIGHTS:
		var center := Vector2(light.x, 78)
		for i in range(light.bands.size() - 1, -1, -1):
			var radius := CORE + RING * i
			var power: float = light.power * (1.0 - 0.2 * i)
			_draw_band(center, radius, power)
			if i > 0:
				_draw_word(light.bands[i], center - Vector2(0, radius - RING / 2.0), _ink_on(power))
		_draw_sprite(TOWER, center - Vector2(0, 8), 1)
		_draw_word(light.bands[0], center + Vector2(0, 16), _ink_on(light.power))
		_draw_word(light.name, Vector2(light.x, 163), PALE)


## Ognuno nella sua fascia, nel Cuore in due. Chi combatte è in evidenza, come nel pannello di gioco.
func _draw_heroes() -> void:
	const CENTER := Vector2(20, 84)
	const BANDS: Array[Dictionary] = [
		{name = "cuore", radius = 104.0, x = 84.0, power = 0.55},
		{name = "centro", radius = 190.0, x = 167.0, power = 0.26},
		{name = "bordo", radius = 276.0, x = 253.0, power = 0.18},
	]
	for i in range(BANDS.size() - 1, -1, -1):
		_draw_band(CENTER, BANDS[i].radius, BANDS[i].power)
	_draw_sprite(TOWER, CENTER, 2)
	for i in BANDS.size():
		var at := Vector2(BANDS[i].x, 46 if i == 0 else 78)
		_draw_sprite(HEROES[i], at, 2)
		_draw_word(BANDS[i].name, Vector2(at.x, 156 if i == 0 else 126), _ink_on(BANDS[i].power))
	_draw_sprite(HEROES[3], Vector2(BANDS[0].x, 114), 2)
	draw_rect(Rect2(BANDS[0].x - 28.0, 12, 56, 68), PALE, false, 2.0)


## L'olio al faro, gli Occhi a chi combatte, una carta per chi entra.
func _draw_goods() -> void:
	const COLUMNS: Array[float] = [54.0, 158.0, 262.0]
	const TOP := 40.0
	const BOTTOM := 134.0
	_draw_sprite(OIL, Vector2(COLUMNS[0], TOP), 3)
	_draw_sprite(TOWER, Vector2(COLUMNS[0], BOTTOM), 3)
	_draw_sprite(EYE_COIN, Vector2(COLUMNS[1], TOP), 3)
	_draw_sprite(HEROES[0], Vector2(COLUMNS[1], BOTTOM), 2)
	_draw_sprite(HEROES[2], Vector2(COLUMNS[2], TOP), 2)
	for i in CARDS.size():
		var chosen := i == 1
		var card := Rect2(COLUMNS[2] - 41.0 + i * 29.0, BOTTOM - (22.0 if chosen else 16.0), 24, 34)
		draw_rect(card, Color(0.067, 0.094, 0.125))
		draw_rect(card, WARM if chosen else Color(0.267, 0.345, 0.408), false, 2.0)
		draw_texture(CARDS[i], (card.get_center() - Vector2(8, 8)).floor(), Color.WHITE if chosen else Color(1, 1, 1, 0.8))
	for x in COLUMNS:
		draw_line(Vector2(x, 76), Vector2(x, 88), WARM, 2.0)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 6, 86), Vector2(x + 6, 86), Vector2(x, 94)]), WARM)


## Un tocco sul campo dà la direzione, "Auto" la toglie.
func _draw_orders() -> void:
	const CENTER := Vector2(120, 96)
	const RADIUS := 78.0
	const TOUCH := Vector2(178, 62)
	_draw_glow(CENTER, RADIUS)
	_draw_sprite(TOWER, CENTER, 2)
	var way := (TOUCH - CENTER).normalized()
	draw_dashed_line(CENTER + way * 24.0, CENTER + way * RADIUS, PALE, 2.0, 6.0)
	draw_arc(TOUCH, 11.0, 0.0, TAU, 24, WARM, 2.0)
	draw_arc(TOUCH, 17.0, 0.0, TAU, 24, Color(WARM, 0.5), 2.0)
	_draw_pixels(HAND, TOUCH - Vector2(12, 0), 3.0)
	var button := Rect2(232, 118, 72, 44)
	draw_style_box(get_theme_stylebox(&"normal", &"Button"), button)
	_draw_text(Db.text("ordini.auto"), button.get_center(), get_theme_color(&"font_color", &"Button"),
			get_theme_font(&"font", &"Button"), get_theme_font_size(&"font_size", &"Button"))


## La luce del faro, a gradini.
func _draw_glow(center: Vector2, radius: float) -> void:
	for i in GLOW.size():
		draw_circle(center, radius * (GLOW.size() - i) / GLOW.size(), DARK.lerp(WARM, GLOW[i]))


## Una fascia piena fino al centro, con la linea che la chiude: quelle più strette si disegnano sopra.
func _draw_band(center: Vector2, radius: float, power: float) -> void:
	draw_circle(center, radius, DARK.lerp(WARM, power))
	draw_arc(center, radius - 0.5, 0.0, TAU, 96, Color(PALE, 0.55), 1.0)


## Il colore che si legge sopra una luce di questa forza.
func _ink_on(power: float) -> Color:
	return INK if power > 0.6 else PALE


func _eyes_of(kind: StringName) -> Texture2D:
	if kind not in _eyes:
		_eyes[kind] = EnemyView.eyes_texture(kind)
	return _eyes[kind]


## Un disegno scritto a righe: # scuro, o chiaro, il resto vuoto.
func _draw_pixels(rows: Array[String], from: Vector2, side: float) -> void:
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] != ".":
				draw_rect(Rect2(from + Vector2(x, y) * side, Vector2(side, side)), INK if rows[y][x] == "#" else BONE)


## Al centro di `at`, ingrandito un numero intero di volte.
func _draw_sprite(texture: Texture2D, at: Vector2, times: int) -> void:
	var area := texture.get_size() * times
	draw_texture_rect(texture, Rect2((at - area / 2.0).floor(), area), false)


func _draw_dot(at: Vector2, side: float, color: Color) -> void:
	draw_rect(Rect2((at - Vector2(side, side) / 2.0).floor(), Vector2(side, side)), color)


## Il nome di una luce o di una fascia.
func _draw_word(id: String, at: Vector2, color: Color) -> void:
	_draw_text(Db.text("tutorial.disegno." + id), at, color)


func _draw_text(text: String, at: Vector2, color: Color, font := FONT, text_size := TEXT_SIZE) -> void:
	var area := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size)
	var from := at - area / 2.0 + Vector2(0, font.get_ascent(text_size))
	draw_string(font, from.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, color)
