class_name NemesisView
extends EnemyView
## Una figura di un duello: una Nemesi, o un pezzo dello Scucito. Il disegno e il fotogramma li ricava ogni volta da
## Duel.pose_of(): riprendendo un duello a metà si vede subito la cosa giusta. Ogni riga di un foglio è una posa, e
## nemesi_NOME.json dice quali sono. Qui non si legge mai quale figura è quella vera.

## Come BODY_MATERIAL, ma sopra il bagliore: Arena ci scrive centro e raggio della luce.
const MATERIAL: ShaderMaterial = preload("res://view/nemesis_material.tres")
const SHEET := "res://art/nemesi_%s_%s.png"
const POSES := "res://art/nemesi_%s.json"
## Quanto stanno i piedi sotto `position`, dove tocca il dito e dove arrivano i colpi: a metà del corpo. Solo il
## Risepolto è posato lì: la terra che si muove è il punto in cui va aperta la Fossa.
const FEET_PX := {&"risepolto": 8.0, &"riflessa": 37.0, &"lungo": 14.0, &"scucito": 33.0, &"pezzo": 5.0, &"sfuggita": 0.0}
## Quanto sta sopra `position` il punto in cui si vedono arrivare i colpi, e quanto sta in alto il Marchio.
const HIT_UP_PX := {&"risepolto": 22.0}
const MARK_UP_PX := {&"risepolto": 72.0, &"riflessa": 46.0, &"lungo": 28.0, &"scucito": 45.0, &"pezzo": 14.0,
		&"sfuggita": 30.0}
## Le pose con gli occhi bene aperti.
const STARES := {&"risepolto": &"cammina", &"riflessa": &"ferma", &"lungo": &"fila_vicino", &"scucito": &"aperto",
		&"pezzo": &"striscia", &"sfuggita": &"nuota"}
## Metà del riquadro di chi è fissato.
const TARGET_HALF := {&"riflessa": Vector2(21, 42), &"scucito": Vector2(44, 38)}
## Gli occhi si aprono al buio, e il corpo si vede dopo: da quando a quando, in secondi veri.
const EYES_OPEN_S := 0.5
const BODY_SEEN_S := Vector2(0.6, 1.3)
## Quanto ci mette a sparire chi non ha una morte sua.
const VANISH_S := 0.2
## Il Risepolto: in quanto alza le mani, e quanto dura il fotogramma del colpo.
const RAISE_S := 0.24
const SLAM_S := 0.12
## I sassi che saltano attorno alla terra che si muove: quanti, quanto stanno lontani all'inizio e alla fine, salti al
## secondo e quanto in alto.
const STONES := 12
const STONES_PX := Vector2(35.0, 21.0)
const HOPS_PER_S := 2.5
const HOP_PX := 7.0
const STONE := Color("aeb2ab")
const EARTH_DARK := Color("0d1113")
## Quanto trema lo Scucito prima di richiudersi, e quante volte al secondo.
const TREMBLE_PX := 1.5
const TREMBLES_PER_S := 9.0
## Con meno lampi trema più piano, tante volte.
const GENTLE_TREMBLE := 4.0
## Quanto si solleva un pezzo che sta per colpire, e quanto si gonfia.
const REAR_PX := 7.0
const REAR_SCALE := 0.45
## I pezzi dello sciame restano più spenti: ciò che conta è il corpo aperto.
const LOOSE_ALPHA := 0.6
## A che distanza dal faro, in metri, il Lungo in fila cambia disegno.
const LINE_NEAR_M := 4.3
const LINE_MIDDLE_M := 5.9
const PIECES := 5
## La frusta: quanto si allunga verso il faro e quanto si alza.
const WHIP_PX := Vector2(46.0, 34.0)

## Il lampo di un colpo è più debole che sugli altri nemici: qui il corpo è grande e sta sopra il bagliore.
const FLASH_PART := 0.4

static var _sheets := {}

## La posa di adesso, da Duel.pose_of().
var pose := {}

var _sheet: Dictionary
var _bodies: Array[Sprite2D] = []
var _all_eyes: Array[Sprite2D] = []
var _tint := Color.WHITE
## Da quanto si sono aperti gli occhi, in secondi veri. INF se era già cominciato.
var _intro_s := INF
var _time := 0.0
## Come sparisce: la riga, da quanto, e quanto dura. &"" se sfuma soltanto.
var _end_pose := &""
var _end_s := 0.0
var _is_ending := false
## Il gesto dello Scucito che perde o ricuce un pezzo: {row, eyes, time_s}. Vuoto se non ne fa.
var _gesture := {}
var _signs_ready := false

@onready var _signs: Node2D = $Signs


static func has(what: StringName) -> bool:
	return what == Duel.PIECE or what in Db.nemesis_ids()


static func sheet(what: StringName) -> Dictionary:
	if what not in _sheets:
		var data: Dictionary = (load(POSES % what) as JSON).data
		_sheets[what] = {
			body = load(SHEET % [what, "corpo"]), eyes = load(SHEET % [what, "occhi"]),
			cell = Vector2i(data.cella[0], data.cella[1]), feet = Vector2(data.piedi[0], data.piedi[1]), poses = data.pose,
			late = data.get("distanza", {}).get("ritardo_fotogrammi", []),
		}
	return _sheets[what]


## Gli occhi aperti e fermi, da mostrare fuori dal campo, vedi EnemyView.eyes_texture().
static func still_eyes(what: StringName) -> AtlasTexture:
	var from := sheet(what)
	var row: StringName = STARES[what]
	var result := AtlasTexture.new()
	result.atlas = from.eyes
	var cell := Rect2i(Vector2i(0, int(from.poses[row].riga) * from.cell.y), from.cell)
	var used: Rect2i = from.eyes.get_image().get_region(cell).get_used_rect()
	result.region = Rect2(used.position + cell.position, used.size)
	return result


func setup(new_kind: StringName) -> void:
	kind = new_kind
	_sheet = sheet(kind)
	_bodies = [body]
	_all_eyes = [eyes]
	if kind == &"lungo":
		for i in PIECES - 1:
			_bodies.append(_copy(body))
		for i in PIECES - 1:
			_all_eyes.append(_copy(eyes))
	# La frusta passa davanti a tutti i pezzi.
	move_child(_signs, -1)
	for sprite: Sprite2D in _bodies + _all_eyes:
		sprite.texture = _sheet.body if sprite in _bodies else _sheet.eyes
		sprite.centered = false
		sprite.hframes = sprite.texture.get_width() / _sheet.cell.x
		sprite.vframes = sprite.texture.get_height() / _sheet.cell.y
		sprite.visible = false
	mark.position.y = -MARK_UP_PX[kind]
	_signs.draw.connect(_draw_signs)


## Comincia dagli occhi al buio. Senza, è già tutto com'è.
func begin() -> void:
	_intro_s = 0.0
	_show_tint()


func feet() -> Vector2:
	return Vector2(0, FEET_PX[kind])


func middle() -> Vector2:
	return position - Vector2(0, HIT_UP_PX.get(kind, 0.0))


## Mette la figura dov'è in questo istante, con la sua posa. `alpha` come in Arena.sync().
func show_duel(duel: Duel, e: Enemy, alpha: float) -> void:
	pose = duel.pose_of(e)
	var angle := e.angle
	# Il Risepolto sbuca in un altro punto: lì non ci si arriva scivolando.
	if kind != &"risepolto":
		angle = lerp_angle(e.prev_angle, e.angle, alpha)
	position = Vector2.from_angle(angle) * lerpf(e.prev_r, e.r, alpha) * Arena.PX_PER_M
	var since := maxf(0.0, float(pose.time_s) - (1.0 - alpha) * Combat.TICK)
	match kind:
		&"risepolto":
			_signs_ready = duel.attacks.fossa_ready()
			_show_risepolto(since, duel.data)
		&"riflessa":
			_show_riflessa(since, duel.data)
		&"lungo":
			_show_lungo(since, angle - e.angle)
		&"scucito":
			_show_scucito(since, duel.t)
		&"sfuggita":
			_show_sfuggita(since)
		_:
			_show_piece(since)
	mark.visible = marked and body.visible and pose.pose != &"terra"
	_signs.queue_redraw()


## Lo Scucito perde un pezzo, o se lo ricuce: `row` è &"perde" o &"ricuce", `count` gli occhi aperti prima.
func gesture(row: StringName, count: int, at_s: float) -> void:
	_gesture = {row = row, eyes = count, at_s = at_s}


## Comincia a sparire con questa posa, o sfumando se è &"".
func leave(row: StringName) -> void:
	_is_ending = true
	_end_pose = row
	_end_s = 0.0
	mark.visible = false
	_intro_s = INF
	_show_tint()
	_signs.queue_redraw()
	if row != &"" and kind == &"lungo":
		# Muore raccolto: resta una figura sola.
		for sprite: Sprite2D in _bodies.slice(1) + _all_eyes.slice(1):
			sprite.visible = false
	fade(0.0)


## Ha vinto, e guarda: ferma, con gli occhi aperti. Il resto lo fa l'arena.
func stare() -> void:
	leave(&"")
	for sprite: Sprite2D in _bodies.slice(1) + _all_eyes.slice(1):
		sprite.visible = false
	modulate.a = 1.0
	_put(0, STARES[kind], 0, Vector2.ZERO, position.x > 0.0 and kind != &"lungo")


func face_tower() -> void:
	pass


func walk(_step: int) -> void:
	pass


func hold(_left_s: float, _lit_px := INF) -> void:
	pass


## Niente battiti: le palpebre e gli occhi aperti li decide il duello.
func animate(time: float, _keep_open := false) -> void:
	_time = time
	if pose.get("pose") == &"terra":
		_signs.queue_redraw()


func recover(delta: float) -> void:
	super(delta)
	_tint = Color.WHITE.lerp(body.modulate, FLASH_PART)
	_intro_s += delta
	_show_tint()


func fade(delta: float) -> bool:
	recover(delta)
	if not _is_ending:
		leave(&"")
	_end_s += delta
	if _end_pose != &"":
		_put(0, _end_pose, _frame(_end_pose, _end_s), Vector2.ZERO, body.flip_h)
	else:
		modulate.a = 1.0 - minf(1.0, _end_s / VANISH_S)
	return death_left_s() <= 0.0


func death_left_s() -> float:
	if not _is_ending:
		return 0.0
	return maxf(0.0, (_length(_end_pose) if _end_pose != &"" else VANISH_S) - _end_s)


## Vero se il colpo al faro è quello pesante, da vicino.
func is_striking() -> bool:
	return kind in [&"risepolto", &"lungo", &"sfuggita"] and pose.get("pose") == &"colpisce"


# --- Una per ogni Nemesi ---

func _show_risepolto(since: float, data: Dictionary) -> void:
	var row: StringName = pose.pose
	var frame := 0
	match row:
		&"sotto":
			body.visible = false
			eyes.visible = false
			return
		&"cammina", &"terra", &"preso":
			frame = _frame(row, since)
		&"colpisce":
			# Le mani restano alzate fino al colpo.
			if since < data.carica_s - Combat.EPSILON:
				frame = mini(2, int(since / RAISE_S * 2.0))
			else:
				frame = 3 if since < data.carica_s + SLAM_S else 4
		_:
			frame = _stretched(row, since, pose.length_s)
	_put(0, row, frame, Vector2.ZERO, position.x > 0.0)


func _show_riflessa(since: float, data: Dictionary) -> void:
	var row: StringName = pose.pose
	var frame := 0
	match row:
		&"ferma":
			# Dal tempo comune: da quanto sta ferma direbbe chi ha battuto le palpebre dopo.
			frame = _frame(row, _time)
		&"chiude":
			frame = _stretched(row, since, data.chiude_s)
		&"colpisce":
			if since < data.attesa_s - Combat.EPSILON:
				frame = 0 if since < data.attesa_s / 3.0 else 1
			else:
				frame = 2 if since < data.attesa_s + data.ritira_s / 2.0 else 3
		_:
			frame = _stretched(row, since, pose.lasts_s)
	_put(0, row, frame, Vector2.ZERO, position.x > 0.0)


## `late` è di quanto l'angolo mostrato è indietro rispetto a quello di adesso.
func _show_lungo(since: float, late: float) -> void:
	var r := position.length()
	if pose.pose != &"gira":
		var row: StringName = pose.pose
		if row == &"fila":
			var far := r / Arena.PX_PER_M
			row = &"fila_vicino" if far < LINE_NEAR_M else &"fila_medio" if far < LINE_MIDDLE_M else &"fila_lontano"
		for i in range(1, PIECES):
			_bodies[i].visible = false
			_all_eyes[i].visible = false
		_put(0, row, _frame(row, since), Vector2.ZERO, false)
		return
	var places: Array[Array] = []
	for i in PIECES:
		var angle: float = pose.angles[i] + late
		var at := Vector2.from_angle(angle) * r - position
		if i == PIECES - 1:
			at.y -= 6.0 * pose.whip
		places.append([at, i, -sin(angle) * pose.way < 0.0])
	# Chi sta più in basso copre gli altri; a pari altezza davanti c'è la testa.
	places.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0].y < b[0].y or a[0].y == b[0].y and a[1] > b[1])
	var step := _frame(&"gobba", since)
	for order in PIECES:
		var i: int = places[order][1]
		var row := &"testa" if i == 0 else &"coda" if i == PIECES - 1 else &"gobba"
		_put(order, row, posmod(step - int(_sheet.late[i]), 4), places[order][0], places[order][2])


func _show_scucito(since: float, now: float) -> void:
	var row: StringName = pose.pose
	var time := since
	if row == &"chiuso":
		row = {0: &"chiuso", 2: &"due", 4: &"quattro", 6: &"sei"}[pose.eyes]
	if row != &"colpito" and not _gesture.is_empty():
		var made := gesture_row(_gesture.row, _gesture.eyes)
		var after: int = _gesture.eyes - (2 if _gesture.row == &"ricuce" else 0)
		if made == &"" or pose.eyes != after or now - _gesture.at_s >= _length(made):
			_gesture = {}
		else:
			row = made
			time = now - _gesture.at_s
	var shake := Vector2.ZERO
	if pose.closing:
		shake.x = TREMBLE_PX * sin(_time * TAU * TREMBLES_PER_S / (GENTLE_TREMBLE if gentle else 1.0))
	_put(0, row, _frame(row, time), shake, position.x > 0.0)


## La riga di un gesto con tanti occhi aperti. &"" se non c'è.
static func gesture_row(what: StringName, count: int) -> StringName:
	var rows := {&"perde": {0: &"perde_0", 2: &"perde_2", 4: &"perde", 6: &"perde_6", 8: &"perde_8"},
			&"ricuce": {2: &"ricuce_2", 4: &"ricuce_4", 6: &"ricuce"}}
	return rows[what].get(count, &"")


## Guarda sempre il faro, anche quando torna al largo: dalla luce esce la testa, il resto si perde nel buio.
func _show_sfuggita(since: float) -> void:
	var row: StringName = &"nuota" if pose.pose == &"torna" else pose.pose
	_put(0, row, _frame(row, since) if _sheet.poses[row].ripete else _stretched(row, since, pose.length_s),
			Vector2.ZERO, position.x > 0.0)


## Dove le si attacca la lenza, nelle unità del campo.
func mouth() -> Vector2:
	# La chiede l'arena solo finché c'è la lenza: lì la posa è sempre una riga del foglio.
	var row: Dictionary = _sheet.poses[pose.pose]
	var from: Vector2 = Vector2(row.bocca[0], row.bocca[1]) - _sheet.feet
	return position + Vector2(-from.x if body.flip_h else from.x, from.y + FEET_PX[kind])


func _show_piece(since: float) -> void:
	var up: float = pose.strike
	_put(0, pose.pose, _frame(pose.pose, since), Vector2(0, -REAR_PX * up), position.x > 0.0)
	scale = Vector2.ONE * (1.0 + REAR_SCALE * up)
	modulate.a = LOOSE_ALPHA if pose.loose else 1.0


# --- Strumenti ---

func _copy(sprite: Sprite2D) -> Sprite2D:
	var copy: Sprite2D = sprite.duplicate()
	add_child(copy)
	return copy


## Il pezzo `i` con un fotogramma di una riga, e i piedi al loro posto più `off`.
func _put(i: int, row: StringName, frame: int, off: Vector2, flip: bool) -> void:
	for sprite: Sprite2D in [_bodies[i], _all_eyes[i]]:
		sprite.visible = true
		sprite.frame_coords = Vector2i(frame, _sheet.poses[row].riga)
		sprite.flip_h = flip
		# Specchiando il foglio i piedi restano dove sono.
		var from: float = _sheet.cell.x - _sheet.feet.x if flip else _sheet.feet.x
		sprite.position = (off + Vector2(-from, FEET_PX[kind] - _sheet.feet.y)).round()


func _length(row: StringName) -> float:
	return _sheet.poses[row].durata_s


## Il fotogramma dopo tanti secondi, al passo del foglio.
func _frame(row: StringName, since: float) -> int:
	var count := int(_sheet.poses[row].fotogrammi)
	var frame := int(since / _length(row) * count)
	return frame % count if _sheet.poses[row].ripete else mini(frame, count - 1)


## Come _frame(), ma la posa dura quanto dice il duello.
func _stretched(row: StringName, since: float, lasts_s: float) -> int:
	var count := int(_sheet.poses[row].fotogrammi)
	return clampi(int(since / maxf(lasts_s, 0.01) * count), 0, count - 1)


func _show_tint() -> void:
	var seen := smoothstep(BODY_SEEN_S.x, BODY_SEEN_S.y, _intro_s)
	for sprite in _bodies:
		sprite.modulate = Color(_tint, seen)
	for sprite in _all_eyes:
		sprite.modulate.a = minf(1.0, _intro_s / EYES_OPEN_S)
	mark.modulate.a = seen


func _draw_signs() -> void:
	if _is_ending:
		return
	if pose.get("pose") == &"terra":
		_draw_stones()
	elif kind == &"lungo" and pose.get("whip", 0.0) > 0.0:
		_draw_whip()


## Attorno alla terra che si muove saltano i sassi, sempre più vicini finché esce. Caldi se la Fossa è pronta, grigi se
## si sta ricaricando.
func _draw_stones() -> void:
	var since: float = pose.time_s
	var radius := lerpf(STONES_PX.x, STONES_PX.y, since / pose.length_s)
	var color := Effects.PALE.lerp(Effects.WARM, 0.35) if _signs_ready else STONE.darkened(0.35)
	for i in STONES:
		var at := Vector2.from_angle(TAU * i / STONES) * radius * Vector2(1.0, 0.8)
		var hop := 0.0 if gentle else HOP_PX * absf(sin((since * HOPS_PER_S + 0.37 * i) * PI))
		var side: float = [5.0, 3.0, 4.0][i % 3]
		_signs.draw_rect(Rect2((at + Vector2(-side / 2.0, 1)).round(), Vector2(side, 2)), Color(EARTH_DARK, 0.7))
		_square(at - Vector2(0, hop), side + 2.0, EARTH_DARK)
		_square(at - Vector2(0, hop), side, color)


## La frusta che si alza dalla coda, e a 1 si abbatte verso il faro.
func _draw_whip() -> void:
	var tail := Vector2.from_angle(pose.angles[-1]) * position.length() - position
	var to_tower := -(tail + position).normalized()
	var points := PackedVector2Array()
	for i in 9:
		var along := i / 8.0
		points.append(tail + to_tower * WHIP_PX.x * pose.whip * along * along
				- Vector2(0, WHIP_PX.y * pose.whip * sin(along * PI)))
	_signs.draw_polyline(points, EARTH_DARK, 5.0)
	_signs.draw_polyline(points, Effects.BONE, 2.0)


func _square(at: Vector2, side: float, color: Color) -> void:
	_signs.draw_rect(Rect2((at - Vector2.ONE * side / 2.0).round(), Vector2.ONE * side), color)
