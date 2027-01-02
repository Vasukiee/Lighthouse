class_name SeaEyes
extends ColorRect
## Gli occhi del mare, nella partita libera: si aprono quando riconosce la squadra. Enormi dietro i posti della squadra, o
## piccoli e fatti di onde sull'acqua. Chi li usa dice quanti con `level`.

const SHADER: Shader = preload("res://view/sea_eyes.gdshader")
const MOST := 2
const OPEN_S := 0.60
const SHUT_S := 0.38
## Il secondo si apre un attimo dopo il primo.
const SECOND_S := 0.22
## Con meno lampi le palpebre non si muovono: gli occhi affiorano e svaniscono.
const FADE_S := 1.4
const BLINK_S := 0.30
## Ogni quanto sbattono, a turno.
const BLINK_GAPS_S: Array[float] = [6.5, 8.5, 5.0, 7.5]
## Di quanti quadretti guardano di lato, e quanto ci mettono ad andare e tornare.
const LOOK_CELLS := 2.6
const WATER_LOOK_CELLS := 1.6
const LOOK_S := 11.4
## Dietro la squadra: quanto è alto un occhio e dove sta il centro, rispetto alla fila; quanto si allarga oltre un posto.
const HEIGHT := 0.37
const MIDDLE := 0.58
const WIDER_PX := 6.0
## Sull'acqua: mezzo occhio, e quanto il centro dista dai lati e dal fondo. Sotto ci sta una riga.
const WATER_HALF_PX := Vector2(32.0, 15.0)
const WATER_FROM_PX := Vector2(46.0, 48.0)
## Quanto spazio prende uno, con le onde che si scostano.
const WATER_REACH_PX := Vector2(50.0, 24.0)

## Quanti sono aperti.
var level := 0
## L'impostazione "Meno lampi".
var gentle := false
## Quanto è aperto ognuno, da 0 a 1.
var opened: Array[float] = [0.0, 0.0]

var _on_water := false
var _alone_s := 0.0
var _look_s := 0.0
var _blink_s := INF
var _until_blink_s := BLINK_GAPS_S[0]
var _blinks := 0


func _init(on_water := false) -> void:
	_on_water = on_water
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	if on_water:
		# Sopra il mare, ma sotto gli occhi di chi arriva.
		z_index = -1
	material = ShaderMaterial.new()
	material.shader = SHADER
	_put(&"on_water", on_water)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_alone_s = _alone_s + delta if level >= MOST else 0.0
	for i in MOST:
		var is_late := i > 0 and not gentle and opened[i] == 0.0 and _alone_s < SECOND_S
		var to := 1.0 if level > i and not is_late else 0.0
		opened[i] = move_toward(opened[i], to, delta / (FADE_S if gentle else OPEN_S if to > 0.0 else SHUT_S))
	visible = is_seen()
	if not visible:
		_look_s = 0.0
		_blink_s = INF
		_until_blink_s = BLINK_GAPS_S[0]
		return
	_look_s += delta
	_advance_blink(delta)
	_show()


## Vero finché ne resta qualcosa.
func is_seen() -> bool:
	return opened.max() > 0.0


## Li porta subito a come devono stare.
func settle() -> void:
	_alone_s = SECOND_S
	for i in MOST:
		opened[i] = 1.0 if level > i else 0.0
	visible = is_seen()
	_show()


## Quanto si vede ogni occhio aperto, e quanto sono sollevate le sue palpebre.
func lids() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for share in opened:
		if gentle:
			result.append(Vector2(smoothstep(0.0, 1.0, share), ceilf(share)))
		else:
			result.append(Vector2(1.0, (1.0 - pow(1.0 - share, 2.4)) * _blink()))
	return result


## Si mette dietro una fila di tre posti: un occhio tra il primo e il secondo, l'altro tra il secondo e il terzo.
func stand_behind(row: Rect2) -> void:
	position = row.position
	size = row.size
	var third := row.size.x / 3.0
	var y := row.size.y * MIDDLE
	_place(Vector2(third, y), Vector2(2.0 * third, y), Vector2(third / 2.0 + WIDER_PX, row.size.y * HEIGHT))


## Si mette negli angoli bassi dell'acqua che si vede, o in quelli alti se in basso c'è qualcuno: `taken`, ciò che non deve
## coprire.
func float_on(water: Rect2, taken: Array[Rect2] = []) -> void:
	position = water.position
	size = water.size
	for y: float in [water.size.y - WATER_FROM_PX.y, WATER_FROM_PX.y, water.size.y - WATER_FROM_PX.y]:
		_place(Vector2(WATER_FROM_PX.x, y), Vector2(water.size.x - WATER_FROM_PX.x, y), WATER_HALF_PX)
		if not taken.any(func(rect: Rect2) -> bool: return places().any(rect.intersects)):
			return


## Dove stanno quelli sull'acqua, sullo stesso piano di float_on().
func places() -> Array[Rect2]:
	var at: Vector4 = material.get_shader_parameter(&"at")
	return [Rect2(position + Vector2(at.x, at.y) - WATER_REACH_PX, 2.0 * WATER_REACH_PX),
			Rect2(position + Vector2(at.z, at.w) - WATER_REACH_PX, 2.0 * WATER_REACH_PX)]


func _place(left: Vector2, right: Vector2, half_px: Vector2) -> void:
	_put(&"at", Vector4(left.x, left.y, right.x, right.y))
	_put(&"half_px", half_px)


func _advance_blink(delta: float) -> void:
	_blink_s += delta
	_until_blink_s -= delta
	if _until_blink_s <= 0.0:
		_blinks += 1
		_until_blink_s = BLINK_GAPS_S[_blinks % BLINK_GAPS_S.size()]
		_blink_s = 0.0


## Quanto lascia aperto il battito.
func _blink() -> float:
	return absf(_blink_s / BLINK_S * 2.0 - 1.0) if _blink_s < BLINK_S else 1.0


func _show() -> void:
	var now := lids()
	_put(&"seen", Vector2(now[0].x, now[1].x))
	_put(&"open", Vector2(now[0].y, now[1].y))
	var reach := WATER_LOOK_CELLS if _on_water else LOOK_CELLS
	_put(&"look", 0.0 if gentle else roundf(sin(_look_s * TAU / LOOK_S) * reach))


func _put(key: StringName, value: Variant) -> void:
	material.set_shader_parameter(key, value)
