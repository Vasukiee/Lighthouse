class_name WaxView
extends Node2D
## La Nenia e chi lei rialza: figure che sembrano vere, a più punti per quadretto, in mezzo a un mondo a quadretti. Cambiano dodici volte
## al secondo di gioco, e tra l'una e l'altra stanno ferme. Solo grafica: le figure le fanno Blender e tools/nenia_figure.py.
## Di ogni movimento si tengono solo i disegni che servono: dove ne manca uno resta quello prima.

const DIR := "res://art/nenia/"
const FPS := 12.0
const LIGHT_SHADER: Shader = preload("res://view/wax_light.gdshader")
## I movimenti di lei, in numeri di figura: il primo, e quanti. Il passo sono due strattoni, una mano e poi l'altra. In `IDLE` è
## ferma al faro, e la testa scatta. `BROKEN` è quando il canto si interrompe.
const WALK := Vector2i(27, 25)
const IDLE := Vector2i(0, 27)
const SONG := Vector2i(69, 30)
const AFTER := Vector2i(99, 8)
const BROKEN := Vector2i(114, 11)
## Quanti pixel fa in un giro del passo, e dove si trova davvero in ogni figura, da 0 a 1: sta ferma, e poi è già avanti.
const WALK_PX := 9.0
const PULLS: Array[Vector2] = [Vector2(4, 0.27), Vector2(5, 0.6), Vector2(10, 0.47), Vector2(11, 0.5), Vector2(17, 0.77), Vector2(18, 1.1),
	Vector2(23, 0.97), Vector2(24, 1.0)]
## La fine, in secondi veri: la stoffa cade da sola, la maschera resta a guardare, chiude gli occhi e sparisce.
const FALL_FIGURES := 20
const SHUT_S := 3.1
const GONE_S := Vector2(3.5, 4.0)
## Chi si rialza è una sagoma sotto il velo: ce ne sono tre, e quanto è grande per ognuno. Chi è si capisce dagli occhi.
const SHAPES: Dictionary[StringName, StringName] = {
	&"naufrago": &"uomo", &"polena": &"uomo", &"falena": &"uomo", &"granchio": &"granchio", &"grappolo": &"granchio", &"levriero": &"cane",
}
const SIZES: Dictionary[StringName, float] = {&"falena": 0.85, &"grappolo": 0.9}
## Il loro passo: la prima figura, quante sono e quanti pixel fa in un giro.
const STEPS := Vector2i(18, 18)
const STEPS_PX := 12.0
## Il velo che si svuota. Chi si alza è lo stesso al contrario, a strappi.
const EMPTIES := 17
## In quanti secondi veri il velo vuoto si stende e sparisce.
const LIES_S := 1.9
const RISES: Array[int] = [16, 16, 12, 12, 8, 8, 8, 5, 5, 5, 2, 0]
## Da quanto è in piedi, da 0 a 1, quando gli occhi cominciano a vedersi.
const EYES_FROM := 0.55

## Le figure e i fogli: si caricano in preparazione del suo round, e si lasciano quando se n'è andata.
static var _figures := {}
static var _eyes_at := {}
static var _points := 1.0
static var _sheets: Dictionary[String, Texture2D] = {}
static var _asked: Array[String] = []

var flipped := false:
	set(value):
		flipped = value
		_turn()
var size := 1.0:
	set(value):
		size = value
		_turn()

var _body := Sprite2D.new()
var _light := Sprite2D.new()
var _shown := ""


## Comincia a caricare i fogli, senza fermare il gioco.
static func ask() -> void:
	if not _sheets.is_empty() or not _asked.is_empty():
		return
	_read()
	for path in _paths():
		ResourceLoader.load_threaded_request(path)
		_asked.append(path)


## I fogli ci sono. Chi non li aveva chiesti prima aspetta adesso.
static func load_sheets() -> void:
	if not _sheets.is_empty():
		return
	_read()
	for path in _paths():
		_sheets[path] = ResourceLoader.load_threaded_get(path) if path in _asked else load(path)
	_asked.clear()


static func drop_sheets() -> void:
	# Chi è stato chiesto va comunque ritirato, o resta in memoria.
	for path in _asked:
		ResourceLoader.load_threaded_get(path)
	_asked.clear()
	_sheets.clear()


static func is_loaded() -> bool:
	return not _sheets.is_empty()


static func _read() -> void:
	if not _figures.is_empty():
		return
	var data: Dictionary = (load(DIR + "figure.json") as JSON).data
	_figures = data.figure
	_eyes_at = data.occhi
	_points = data.punti


static func _paths() -> Array[String]:
	var result: Array[String] = []
	for figure: Dictionary in _figures.values():
		for sheet: String in figure:
			var path := DIR + "%s_%d.webp" % [sheet, figure[sheet][0]]
			if path not in result:
				result.append(path)
	return result


## La figura numero `n` di un movimento, o l'ultima prima di lei.
static func figure(move: String, n: int) -> String:
	var result := "%s_%03d" % [move, n]
	while result not in _figures and n > 0:
		n -= 1
		result = "%s_%03d" % [move, n]
	return result


## Dove si trova davvero a questo punto del passo, da 0 a 1.
static func pulled(phase: float) -> float:
	var result := 0.0
	for pull in PULLS:
		if phase * WALK.y >= pull.x:
			result = pull.y
	return result


func _init() -> void:
	load_sheets()
	# Sopra il bagliore della luce, come il faro: sotto, il velo nero prenderebbe il colore della terra.
	_body.material = EnemyView.BODY_MATERIAL
	_body.z_index = BossDeath.BLACK_Z
	_body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_light.material = ShaderMaterial.new()
	(_light.material as ShaderMaterial).shader = LIGHT_SHADER
	for part: Sprite2D in [_body, _light]:
		part.centered = false
		part.region_enabled = true
		add_child(part)
	_turn()


func pose(move: String, n: int) -> void:
	var id := figure(move, n)
	if id == _shown:
		return
	_shown = id
	_put(_body, "corpo")
	_light.visible = "luce" in _figures[id]
	if _light.visible:
		_put(_light, "luce")


## Il passo, dopo tanti pixel di strada.
func step(px: float) -> void:
	pose("lei", WALK.x + int(fposmod(px / WALK_PX, 1.0) * WALK.y))


## Quanto sta avanti rispetto a dov'è per le regole, in pixel.
static func ahead(px: float) -> float:
	var phase := fposmod(px / WALK_PX, 1.0)
	return (pulled(phase) - phase) * WALK_PX


## La fine, dopo tanti secondi veri.
func part(seconds: float) -> void:
	var last := FALL_FIGURES - 1
	pose("fine", mini(last, int(seconds * FPS)) if seconds < SHUT_S else last + 1 if seconds < SHUT_S + 1.0 / FPS else last + 2)
	modulate.a = 1.0 - smoothstep(GONE_S.x, GONE_S.y, seconds)


## Nei round del Cieco si vede solo la sua luce: la sagoma la disegna EchoWave.
func hide_body(hidden: bool) -> void:
	_body.visible = not hidden


## Come EnemyView.outline(), dentro chi sta in `place`.
func outline(place: Transform2D, told: Color) -> Array:
	told.g *= modulate.a
	return [_body.texture, _body.region_rect, place * transform, true, told, _body.position]


## Quante crepe ha sul viso, e quanto si vede l'ultima.
func crack(count: float) -> void:
	(_light.material as ShaderMaterial).set_shader_parameter("cracks", count)


## Il lampo di un colpo: sul corpo, non sulla sua luce.
func tint(colour: Color) -> void:
	_body.modulate = colour


## Dove stanno gli occhi di chi è sotto il velo, in pixel dai suoi piedi.
func eyes_at() -> Vector2:
	var at: Array = _eyes_at.get(_shown, [0.0, 0.0])
	return Vector2(-at[0] if flipped else at[0], at[1]) * size / _points


func _turn() -> void:
	scale = Vector2(-size if flipped else size, size) / _points


func _put(part_of: Sprite2D, sheet: String) -> void:
	var at: Array = _figures[_shown][sheet]
	# I fogli si lasciano anche mentre lei si vede altrove, per esempio nel bestiario.
	if _sheets.is_empty():
		load_sheets()
	part_of.texture = _sheets[DIR + "%s_%d.webp" % [sheet, at[0]]]
	part_of.region_rect = Rect2(at[1], at[2], at[3], at[4])
	part_of.position = Vector2(at[5], at[6])
