class_name EnemyView
extends Node2D
## Un nemico sullo schermo: il corpo, che si vede solo alla luce, e gli occhi, sempre visibili.
## Corpo e occhi hanno fotogrammi della stessa misura: si muovono e si girano insieme.

## Uguale per tutti i nemici: Arena ci scrive centro e raggio della luce.
const BODY_MATERIAL: ShaderMaterial = preload("res://view/body_material.tres")
## Come BODY_MATERIAL, ma al buio resta un po' visibile: è delle mani.
const HANDS_MATERIAL: ShaderMaterial = preload("res://view/hands_material.tres")
const ART_PATH := "res://art/%s_%s.png"
## Fotogrammi della camminata in ogni disegno: gli stessi di Body nella scena.
const BODY_FRAMES := 2
## Durata, in secondi, di ogni tratto degli occhi che si aprono a turno e poi restano aperti.
const OPENING_S := 0.35
const ALL_OPEN_S := 2.0
## Scatti di lato della larva, in pixel, uno ogni DART_S.
const DARTS: Array[float] = [0.0, 0.0, 2.0, 1.0, 1.0, -1.0, -2.0, -2.0, 0.0, 1.0]
const DART_S := 0.12
## Movimenti che chiudono qualche occhio.
const CLOSING: Array[StringName] = [&"battito_lento", &"uno_si_spegne", &"si_aprono_a_turno"]

## Colpo ricevuto: colore moltiplicato, rinculo in pixel e durata.
const FLASH_COLOR := Color(2.8, 2.6, 2.2)
const RECOIL_PX := 2.0
const FLASH_S := 0.16
const DEATH_S := 0.45

## Le Mani dalla terra: fotogrammi di come escono, quanto ci mettono a salire e a tornare sotto. Sono due,
## ai lati per non coprire il corpo; sui corpi più larghi di così altre due stanno in mezzo.
const HANDS_TEXTURE: Texture2D = preload("res://art/mani.png")
const HAND_FRAMES := 4
const RISE_S := 0.12
const SINK_S := 0.15
const WIDE_PX := 40.0
## Quanto il loro centro sta fuori dal corpo: solo le dita ci passano sopra.
const HAND_OUT_PX := 1.0
## Quando ai piedi è già buio escono davanti al nemico, una accanto all'altra: a quanti radianti, visti
## dal faro.
const HANDS_APART := 0.46
## Il segno del Marchio appena messo: quanto dura l'arrivo, e quanto è grande all'inizio.
const STAMP_S := 0.35
const STAMP_SCALE := 3.0

var kind: StringName
## Niente lampi né sfarfallii.
var gentle := false

## A partita persa: il corpo non si muove più dal suo posto, gli occhi sì.
var still := false

## Vero se ha il Marchio: il segno sta sopra la testa e si vede anche al buio.
var marked := false:
	set(value):
		if value != marked:
			marked = value
			mark.visible = value

var _movement: StringName
## Da 1, appena colpito, a 0.
var _flash := 0.0
## Da 1, segno appena messo, a 0.
var _stamp := 0.0
## Quanto dura la presa delle mani. Da un combattimento ripreso non si sa: sono già fuori.
var _hold_s := INF
## Create la prima volta che servono: a molti non servono mai.
var _hands: Array[Sprite2D] = []
## Dove sta ognuna ai piedi del nemico.
var _hand_places := PackedVector2Array()
## Come muore un boss: c'è da quando comincia a morire.
var _death: BossDeath
## Per quale posto e quale luce sono già sistemate.
var _placed_for := Vector3.INF

@onready var body: Sprite2D = $Body
@onready var eyes: Sprite2D = $Eyes
@onready var mark: Sprite2D = $Mark


## Va chiamato quando il nodo è già nella scena.
func setup(new_kind: StringName) -> void:
	kind = new_kind
	body.texture = load(ART_PATH % [kind, "corpo"])
	eyes.texture = load(ART_PATH % [kind, "occhi"])
	@warning_ignore("integer_division")
	eyes.hframes = eyes.texture.get_width() / (body.texture.get_width() / body.hframes)
	var data := Db.boss(kind) if kind in Db.ids(&"boss") else Db.enemy(kind)
	_movement = data.occhi.movimento
	if BossDeath.has(kind):
		BossDeath.prepare(kind)
	mark.position.y = -(body.texture.get_height() + mark.texture.get_height()) / 2.0
	animate(0.0)


## Gli occhi di una creatura, tutti aperti e fermi, da mostrare fuori dall'arena. Senza bordi vuoti,
## così stanno al centro del loro riquadro.
static func eyes_texture(new_kind: StringName) -> AtlasTexture:
	if NemesisView.has(new_kind):
		return NemesisView.still_eyes(new_kind)
	var result := AtlasTexture.new()
	result.atlas = load(ART_PATH % [new_kind, "occhi"])
	var body_texture: Texture2D = load(ART_PATH % [new_kind, "corpo"])
	@warning_ignore("integer_division")
	var frame := Rect2i(0, 0, body_texture.get_width() / BODY_FRAMES, body_texture.get_height())
	result.region = result.atlas.get_image().get_region(frame).get_used_rect()
	return result


## Dove posa i piedi, dal suo centro.
func feet() -> Vector2:
	return Vector2(0, body.texture.get_height() / 2.0)


## Dove si vedono arrivare i colpi, dal centro del faro.
func middle() -> Vector2:
	return position


## I disegni guardano a destra: chi sta a destra del faro si gira verso sinistra.
func face_tower() -> void:
	body.flip_h = position.x > 0.0
	eyes.flip_h = body.flip_h


## Fotogramma della camminata.
func walk(step: int) -> void:
	body.frame = posmod(step, body.hframes)


## Muove gli occhi. I sobbalzi spostano tutto il nemico, così gli occhi restano al loro posto.
## Con `keep_open` nessun occhio si chiude: in anteprima lampeggiano già tutti insieme.
func animate(time: float, keep_open := false) -> void:
	var frame := 0
	var offset := Vector2.ZERO
	match _movement:
		&"battito_lento":
			var t := fposmod(time, 4.4)
			frame = 1 if t < 0.1 or t >= 0.28 and t < 0.38 else 2 if t < 0.28 else 0
		&"uno_si_spegne":
			var t := fposmod(time, 3.1)
			frame = int(t >= 0.45 and t < 1.1 or not gentle and (t < 0.12 or t >= 0.25 and t < 0.32))
		&"si_aprono_a_turno":
			var t := fposmod(time, ALL_OPEN_S + OPENING_S * (eyes.hframes - 1)) - ALL_OPEN_S
			frame = 0 if t < 0.0 else 1 + int(t / OPENING_S)
		&"tremolio":
			frame = int(time * 10.0)
		&"nuoto_in_cerchio":
			frame = int(time * 9.0)
		&"sobbalzo":
			offset.y = -absf(sin(time * 2.2)) if still else -2.5 * absf(sin(time * 9.0))
		&"guizzo":
			offset.x = DARTS[int(time / DART_S) % DARTS.size()]
	if keep_open and _movement in CLOSING:
		frame = 0
	eyes.frame = frame % eyes.hframes
	var recoil := position.normalized() * RECOIL_PX * _flash
	eyes.position = offset + recoil
	body.position = recoil if still else offset + recoil


## Un lampo sul corpo, che nel buio resta coperto. Gli occhi rinculano, ma non cambiano colore.
func hit() -> void:
	_flash = 1.0


## Le mani lo afferrano adesso, per tanti secondi di gioco.
func grab(duration_s: float) -> void:
	_hold_s = duration_s


## Mostra le mani finché lo tengono: `left_s` sono i secondi di gioco che mancano, 0 se è libero.
## `lit_px` è fin dove la luce è piena: le mani restano tutte lì dentro. Se però la luce si è accorciata e lui
## è rimasto al buio, le mani restano accanto a lui.
func hold(left_s: float, lit_px := INF) -> void:
	if left_s <= 0.0:
		_hold_s = INF
		if is_held():
			for hand in _hands:
				hand.visible = false
		return
	if _hands.is_empty():
		_add_hands()
	_place_hands(lit_px)
	var out := clampf(minf((_hold_s - left_s) / RISE_S, left_s / SINK_S), 0.0, 1.0)
	for hand in _hands:
		hand.visible = true
		hand.frame = roundi(out * (HAND_FRAMES - 1))


func is_held() -> bool:
	return not _hands.is_empty() and _hands[0].visible


func hands() -> Array[Sprite2D]:
	return _hands


## Il Marchio arriva adesso: il segno gli cala addosso. Con meno lampi compare piano.
func stamp() -> void:
	_stamp = 1.0


## Fa svanire il lampo del colpo. Va chiamato prima di animate().
func recover(delta: float) -> void:
	if _stamp > 0.0:
		_stamp = maxf(0.0, _stamp - delta / STAMP_S)
		mark.modulate.a = 1.0 - _stamp if gentle else 1.0
		mark.scale = Vector2.ONE * (1.0 if gentle else lerpf(1.0, STAMP_SCALE, _stamp * _stamp))
	_flash = maxf(0.0, _flash - delta / FLASH_S)
	body.modulate = Color.WHITE if gentle else Color.WHITE.lerp(FLASH_COLOR, _flash)


## Si spegne poco a poco dopo la morte, o se è un boss muore a modo suo. Vero quando non si vede più.
func fade(delta: float) -> bool:
	if BossDeath.has(kind):
		return _die(delta)
	modulate.a = maxf(0.0, modulate.a - delta / DEATH_S)
	recover(delta)
	return modulate.a == 0.0


## Per quanto ancora lo si guarda morire, in secondi: 0 per chi sfuma e basta.
func death_left_s() -> float:
	if not BossDeath.has(kind):
		return 0.0
	return BossDeath.DURATIONS[kind] if _death == null else _death.left_s()


func _die(delta: float) -> bool:
	if _death == null:
		_death = BossDeath.new()
		_death.setup(self)
		add_child(_death)
		for part: Sprite2D in [body, eyes, mark]:
			part.visible = false
	recover(delta)
	return _death.advance(delta, body.modulate)


## Le mani stanno ai piedi. Se anche una sola finisse al buio, escono tutte davanti al nemico, dalla parte
## del faro: così si vedono sempre tutte, da qualunque lato arrivi. Quando l'hanno preso era alla luce, che
## quindi arrivava almeno fino a lui: più vicino al faro di così non vanno.
func _place_hands(lit_px: float) -> void:
	var now := Vector3(position.x, position.y, lit_px)
	if now == _placed_for:
		return
	_placed_for = now
	lit_px = maxf(lit_px, position.length() - BODY_MATERIAL.get_shader_parameter("edge_px"))
	var half := _hands[0].get_rect().size / 2.0
	var fits := true
	for place in _hand_places:
		fits = fits and Effects.reach(position + place, half) <= lit_px
	for i in _hands.size():
		var hand := _hands[i]
		hand.position = _hand_places[i]
		if not fits:
			var way := Vector2.from_angle(position.angle() + (i - (_hands.size() - 1) / 2.0) * HANDS_APART)
			hand.position = way * minf(position.length(), Effects.farthest(way, half, lit_px)) - position
		# Piegate verso il centro del corpo.
		hand.flip_h = hand.position.x > 0.0


## Crea le mani, piegate verso il centro del corpo, e segna il loro posto ai piedi.
func _add_hands() -> void:
	var width := body.texture.get_width() / float(body.hframes)
	for side: float in ([-1.0, 1.0] if width <= WIDE_PX else [-1.0, -0.35, 0.35, 1.0]):
		var hand := Sprite2D.new()
		hand.texture = HANDS_TEXTURE
		hand.hframes = HAND_FRAMES
		hand.material = HANDS_MATERIAL
		hand.z_index = mark.z_index
		add_child(hand)
		_hands.append(hand)
		_hand_places.append(Vector2(side * (width / 2.0 + HAND_OUT_PX),
				(body.texture.get_height() - hand.texture.get_height()) / 2.0 + 3.0))
