class_name Scucito
extends Duel
## La Nemesi del Cerusico. Sta fermo al limite della luce e perde pezzi, che strisciano al faro, colpiscono e tornano
## a ricucirlo. Gli occhi gli si aprono a due a due: quando lo sono tutti il corpo è scoperto. In quel momento perde
## uno sciame di pezzi, apposta per distrarre. Se in quel momento lo si colpisce abbastanza, quando si richiude i pezzi si
## disfano tutti; se no lo sciame arriva fino in fondo.
## Eventi in più di Duel:
##   eyes {eyes}      gli occhi aperti sono cambiati, da 0 a 8
##   sewn {amount}    un pezzo è tornato (uid) e gli ha ridato salute

const EYES := 8


## Un pezzo, oltre a ciò che ne sa Enemy.
class Piece:
	## La sua posa: striscia, torna, si_disfa.
	var pose := &"striscia"
	## Da quanto la tiene.
	var time_s := 0.0
	## Metri al secondo, e di quanto gira attorno al faro mentre striscia, in radianti al secondo.
	var speed := 0.0
	var swerve := 0.0
	## Quanto manca al colpo, da quando ha raggiunto il faro. Negativo se non c'è ancora.
	var strike_left := -1.0
	## Vero se è dello sciame, finché il corpo è scoperto.
	var is_loose := false


## Quanti occhi sono aperti.
var eyes := 0
var _pieces := {}
var _eye_left := 0.0
var _piece_left := 0.0
## Da quanto è aperto, negativo se è chiuso, e quanto ha perso da allora.
var _open_s := -1.0
var _lost_now := 0.0
var _succeeded := false
var _closings := 0
## Da quanto si è richiuso.
var _shut_s := INF
## Da quanto è stato colpito a corpo scoperto.
var _hurt_s := INF
var _pose_s := 0.0
## uid → l'ultima posa annunciata.
var _announced := {}
## Quanti occhi erano aperti quando il giocatore ha toccato il corpo.
var _eyes_at_order := 0


func step() -> void:
	super()
	if is_open():
		_announce()


func _set_stage() -> void:
	main = add_foe(_rng.randf_range(0.0, TAU), data.posto_m)
	_eye_left = data.primo_occhio_s
	_piece_left = data.primo_pezzo_s


func _think() -> void:
	_pose_s += TICK
	_hurt_s += TICK
	_shut_s += TICK
	_forgive_late_order()
	for e: Enemy in enemies.duplicate():
		if e != main:
			_step_piece(e)
	if _open_s >= 0.0:
		_open_s += TICK
		if _open_s >= data.aperto_s - EPSILON:
			_shut()
		return
	_eye_left -= TICK
	if _eye_left <= EPSILON:
		_set_eyes(eyes + 2)
		if eyes == EYES:
			_open_up()
			return
		_eye_left = _next_eye_s()
	_piece_left -= TICK
	# Appena prima di aprirsi non ne perde: si guardano gli occhi.
	if _piece_left <= EPSILON and not (eyes == EYES - 2 and _eye_left < data.quiete_s):
		_lose_piece()
		_piece_left = data.pezzo_ogni_s * pow(data.fretta, _closings) * _around_one()


func share(e: Enemy) -> float:
	return data.chiuso if e == main and _open_s < 0.0 else 1.0


func right_moment_damage() -> float:
	return data.aperto_s * attacks.attack_rate() * reference_hit()


func can_be_hit(e: Enemy) -> bool:
	return e == main or (e.uid in _pieces and _pieces[e.uid].pose != &"si_disfa")


func is_right_moment() -> bool:
	return _open_s >= 0.0


func is_last_choice(e: Enemy) -> bool:
	return e == main


func preferred_target() -> Enemy:
	return main if is_right_moment() else null


## Il corpo: {pose: chiuso, aperto o colpito, time_s, eyes, open_s: da quanto è scoperto o -1, closing: sta per
## richiudersi}. I pezzi: {pose, time_s, strike: da 0 a 1 mentre si alza per colpire il faro, 0 se striscia,
## loose: è dello sciame, e il corpo è ancora scoperto}.
func pose_of(e: Enemy) -> Dictionary:
	if e == main:
		var pose := &"chiuso"
		if _open_s >= 0.0:
			pose = &"colpito" if _hurt_s < data.colpito_s - EPSILON else &"aperto"
		return {pose = pose, time_s = _hurt_s if pose == &"colpito" else _pose_s, eyes = eyes, open_s = _open_s,
				closing = _open_s >= data.aperto_s - data.trema_s - EPSILON}
	var piece: Piece = _pieces.get(e.uid)
	if piece == null:
		return {pose = &"si_disfa", time_s = 0.0, strike = 0.0, loose = false}
	var strike: float = clampf(1.0 - piece.strike_left / data.carica_s, 0.0, 1.0) if piece.strike_left >= 0.0 else 0.0
	return {pose = piece.pose, time_s = piece.time_s, strike = strike, loose = piece.is_loose}


func _on_hit(e: Enemy, dealt: float) -> void:
	if e != main or _open_s < 0.0:
		return
	_hurt_s = 0.0
	_lost_now += dealt
	if not _succeeded and _lost_now >= data.riuscito * right_moment_damage() - EPSILON:
		_succeeded = true
		succeed()


func _on_order(order: Dictionary) -> void:
	if order.kind == &"target" and attacks.ordered_target() == main:
		_eyes_at_order = eyes


func _on_piece_killed(e: Enemy) -> void:
	_pieces.erase(e.uid)


## Tutti gli occhi aperti: il corpo è scoperto e perde lo sciame, un pezzo per ogni parte del lato verso il faro.
func _open_up() -> void:
	_open_s = 0.0
	_pose_s = 0.0
	_lost_now = 0.0
	_succeeded = false
	# Chi ha toccato il corpo prima di vedere quasi tutti gli occhi non lo stava guardando.
	if attacks.ordered_target() == main and _eyes_at_order < data.occhi_ordine:
		attacks.forget_target()
	var first := _rng.randf_range(0.0, 1.0)
	for i: int in data.sciame:
		_lose_piece((i + first) / data.sciame).is_loose = true


func _shut() -> void:
	_open_s = -1.0
	_shut_s = 0.0
	_pose_s = 0.0
	_closings += 1
	_set_eyes(0)
	_eye_left = _next_eye_s()
	_piece_left = data.primo_pezzo_s
	for e in enemies:
		if e == main or _pieces[e.uid].pose == &"si_disfa":
			continue
		if _succeeded:
			_undo(_pieces[e.uid])
		_pieces[e.uid].is_loose = false
	# L'eroe torna da solo ai pezzi.
	if attacks.ordered_target() == main:
		attacks.forget_target()


## Chi ha toccato il corpo un attimo tardi non resta a colpirlo chiuso per un giro intero. Un ordine dato più tardi
## invece resta: insistere sul corpo chiuso vuol dire lasciare liberi i pezzi.
func _forgive_late_order() -> void:
	if _open_s < 0.0 and _shut_s < data.tardi_s - EPSILON and attacks.ordered_target() == main:
		attacks.forget_target()


## Un pezzo si stacca dal lato che guarda il faro: `where` va da 0 a 1 lungo quel lato.
func _lose_piece(where := _rng.randf()) -> Piece:
	var body := Vector2.from_angle(main.angle) * main.r
	var half := deg_to_rad(data.ventaglio_gradi)
	var side := main.angle + PI + lerpf(-half, half, where)
	var at: Vector2 = body + Vector2.from_angle(side) * data.stacco_m * _rng.randf_range(1.0, 1.4)
	var e := add_foe(at.angle(), minf(at.length(), light - 0.1), 1.0, PIECE)
	e.max_hp = _piece_health(e)
	e.hp = e.max_hp
	var piece := Piece.new()
	piece.speed = data.pezzo_m_s * _around_one()
	piece.swerve = _rng.randf_range(-1.0, 1.0) * data.sbanda
	_pieces[e.uid] = piece
	return piece


## Abbastanza per resistere a `pezzo_colpi` colpi dell'eroe di adesso, meno mezzo: così gli arrotondamenti non ne
## chiedono uno in più. Con Mano ferma un po' di più: colpendo il corpo non si puliscono i pezzi intanto.
func _piece_health(e: Enemy) -> float:
	var hit := _plain_hit() * (1.0 + attacks.vulnerability(e))
	return maxf(1.0, (data.pezzo_colpi - 0.5) * hit * (1.0 + attacks._side_card().get("quota_danno", 0.0)))


func _step_piece(e: Enemy) -> void:
	var piece: Piece = _pieces[e.uid]
	piece.time_s += TICK
	match piece.pose:
		&"si_disfa":
			if piece.time_s >= data.disfa_s - EPSILON:
				_pieces.erase(e.uid)
				remove_foe(e)
		&"torna":
			var body := Vector2.from_angle(main.angle) * main.r
			var at := (Vector2.from_angle(e.angle) * e.r).move_toward(body, data.ritorno_m_s * TICK)
			e.angle = at.angle()
			e.r = at.length()
			if at.distance_to(body) <= data.cuce_m:
				_sew_back(e)
		_:
			_crawl(e, piece)


func _crawl(e: Enemy, piece: Piece) -> void:
	var contact: float = Db.rules().nemici.contatto_m
	if piece.strike_left < 0.0:
		e.angle += piece.swerve * TICK
		e.r = maxf(contact, e.r - piece.speed * TICK)
		if e.r <= contact + EPSILON:
			piece.strike_left = data.carica_s
		return
	piece.strike_left -= TICK
	if piece.strike_left <= EPSILON:
		piece.strike_left = -1.0
		piece.pose = &"torna"
		piece.time_s = 0.0
		hit_tower(e, minf(data.colpo_max, data.colpo * pow(data.colpo_cresce, _closings)))


## È tornato: gli ridà salute e gli richiude due occhi. Quando sono tutti aperti restano aperti.
func _sew_back(e: Enemy) -> void:
	var given := minf(data.ricuce * main.max_hp, main.max_hp - main.hp)
	main.hp += given
	emit_event({type = &"sewn", uid = e.uid, amount = given})
	_pieces.erase(e.uid)
	remove_foe(e)
	if eyes < EYES:
		_set_eyes(maxi(0, eyes - 2))


func _undo(piece: Piece) -> void:
	piece.pose = &"si_disfa"
	piece.time_s = 0.0
	piece.strike_left = -1.0


func _set_eyes(count: int) -> void:
	if count != eyes:
		eyes = count
		emit_event({type = &"eyes", uid = main.uid, eyes = eyes})


## Quanto manca al prossimo paio. Alcune attese sono molto irregolari: contando i secondi non si indovina quando si
## apre.
func _next_eye_s() -> float:
	@warning_ignore("integer_division")
	var wait: Array = data.attese_s[eyes / 2]
	return _rng.randf_range(wait[0], wait[1])


## Quanto toglie un colpo dell'eroe senza contare ciò che il bersaglio subisce in più.
func _plain_hit() -> float:
	return reference_hit() / (1.0 + attacks.vulnerability(main))


## Un po' più o un po' meno di 1, per non andare a tempo.
func _around_one() -> float:
	return _rng.randf_range(1.0 - data.varia, 1.0 + data.varia)


func _announce() -> void:
	for e in enemies:
		var pose: StringName = pose_of(e).pose
		if _announced.get(e.uid) != pose:
			_announced[e.uid] = pose
			emit_event({type = &"pose", uid = e.uid, pose = pose})
