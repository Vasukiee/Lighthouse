class_name Sfuggita
extends Duel
## La Nemesi del Pescatore. Gira al bordo della luce, scatta, e l'amo la prende da solo. Da lì lui riavvolge sempre e lei
## si avvicina; ogni tanto la lenza trema, e subito dopo lei dà uno strappo. Se la lenza è tesa si spezza, e lei arriva al
## faro; se un ordine l'ha mollata strappa a vuoto, e lui ricomincia. Portata vicino resta in secca, ed è l'unico momento
## in cui soffre davvero.
## Pose, nell'ordine in cui si vedono: nuota, scatta, tirata, trema, strappa, secca, corre, colpisce, torna.
## Eventi in più di Duel:
##   line_taken   l'amo l'ha presa
##   line_shakes  la lenza comincia a tremare: tra trema_s secondi dà lo strappo
##   line_runs    il giocatore ha mollato la lenza
##   line_breaks  la lenza si è spezzata, o lei si è liberata al bordo della luce

## Com'è la lenza, vedi line(): &"" se non c'è.
const TAUT := &"tesa"
const LOOSE := &"molle"

var _pose := &"nuota"
## Da quanto tiene questa posa, e quanto dura.
var _pose_t := 0.0
var _length := 0.0
## Verso in cui gira: 1 o -1.
var _way := 1.0
## Da dove parte quando corre al faro o torna al largo.
var _from_r := 0.0
## Quanto resta molle la lenza.
var _loose_t := 0.0
## Vero se un ordine ha appena chiesto di mollarla.
var _asked := false
## Quanti strappi a vuoto ha dato da quando è agganciata.
var _pulls := 0
var _has_struck := false


func share(e: Enemy) -> float:
	return 1.0 if _pose == &"secca" else super(e)


## I colpi che stanno in una secca, con tutto ciò che vale su chi è bloccato.
func right_moment_damage() -> float:
	var before := main.stun_t
	main.stun_t = data.secca_s
	var hit := reference_hit()
	main.stun_t = before
	return data.secca_s * attacks.attack_rate() * hit


func is_right_moment() -> bool:
	return _pose == &"secca"


func line() -> StringName:
	if _pose not in [&"tirata", &"trema", &"strappa"]:
		return &""
	return LOOSE if _loose_t > EPSILON else TAUT


func line_left() -> float:
	return clampf(_loose_t / data.molla_s, 0.0, 1.0)


## Oltre a posa e tempo:
##   length_s  quanto dura la posa, 0 se è un segreto: quando sta per tremare non si dice
##   line      com'è la lenza, come line()
func pose_of(_e: Enemy) -> Dictionary:
	return {pose = _pose, time_s = _pose_t, length_s = 0.0 if _pose in [&"nuota", &"tirata"] else _length, line = line()}


## Ogni ordine molla la lenza, se c'è ed è tesa. Poi lui riprende da solo.
func _on_order(order: Dictionary) -> void:
	_asked = order.kind == &"amo"


func _set_stage() -> void:
	main = add_foe(_rng.randf_range(0.0, TAU), _edge())
	_swim()


func _think() -> void:
	_pose_t += TICK
	var over := _pose_t >= _length - EPSILON
	var asked := _asked
	_asked = false
	match _pose:
		&"nuota":
			main.angle = wrapf(main.angle + _way * data.gira_m_s / _edge() * TICK, -PI, PI)
			if over:
				_take(&"scatta", data.scatto_s)
		&"scatta":
			main.r = lerpf(_edge(), data.morso_m, minf(1.0, _pose_t / data.scatto_s))
			if over:
				main.r = data.morso_m
				_loose_t = 0.0
				_pulls = 0
				_take(&"tirata", _between(data.primo_tira_s))
				emit_event({type = &"line_taken", uid = main.uid})
		&"tirata", &"trema", &"strappa":
			_fight(asked, over)
		&"secca":
			main.stun_t = maxf(0.0, _length - _pose_t)
			if over:
				main.stun_t = 0.0
				_leave(&"torna", data.torna_s)
		&"corre":
			main.r = lerpf(_from_r, data.braccio_m, minf(1.0, _pose_t / data.corsa_s))
			if over:
				_has_struck = false
				_take(&"colpisce", data.colpo_avviso_s + data.dopo_colpo_s)
		&"colpisce":
			if not _has_struck and _pose_t >= data.colpo_avviso_s - EPSILON:
				_has_struck = true
				hit_tower(main, data.colpo if successes > 0 else data.colpo_prima)
			if over:
				_leave(&"torna", data.torna_s)
		&"torna":
			main.r = lerpf(_from_r, _edge(), minf(1.0, _pose_t / data.torna_s))
			if over:
				_swim()


## Agganciata. Lui riavvolge; mentre la lenza trema nessuno dei due guadagna terreno, così chi molla subito non ci rimette.
func _fight(asked: bool, over: bool) -> void:
	if asked and _loose_t <= EPSILON:
		_loose_t = data.molla_s
		if _pose == &"trema":
			# Vale fino alla fine dello strappo.
			_loose_t = maxf(_loose_t, _length - _pose_t + data.strappo_s + 2.0 * TICK)
		emit_event({type = &"line_runs", uid = main.uid})
	var is_loose := _loose_t > EPSILON
	_loose_t -= TICK
	if _pose == &"strappa":
		if not is_loose:
			_break_free()
			return
		main.r += data.strappo_m_s * TICK
	elif _pose == &"tirata":
		main.r += (data.fuga_m_s if is_loose else -data.riavvolge_m_s) * TICK
	# Almeno uno strappo lo dà sempre: se è già vicina lo aspetta lì.
	if main.r <= data.secca_m + EPSILON and _pulls > 0:
		main.r = data.secca_m
		_take(&"secca", data.secca_s)
		main.stun_t = data.secca_s
		succeed()
		return
	main.r = maxf(main.r, data.secca_m)
	if main.r >= _edge() - EPSILON:
		_break_free()
		return
	if not over:
		return
	match _pose:
		&"tirata":
			_take(&"trema", data.trema_s)
			emit_event({type = &"line_shakes", uid = main.uid})
		&"trema":
			_take(&"strappa", data.strappo_s)
		&"strappa":
			_pulls += 1
			_loose_t = 0.0
			_take(&"tirata", _between(data.tira_s))


## Libera: corre al faro e colpisce.
func _break_free() -> void:
	_loose_t = 0.0
	emit_event({type = &"line_breaks", uid = main.uid})
	_leave(&"corre", data.corsa_s)


func _leave(pose: StringName, length: float) -> void:
	_from_r = main.r
	_take(pose, length)


func _swim() -> void:
	_way = 1.0 if _rng.randf() < 0.5 else -1.0
	_take(&"nuota", _between(data.attesa_s))


func _take(pose: StringName, length: float) -> void:
	_pose = pose
	_pose_t = 0.0
	_length = length
	emit_event({type = &"pose", uid = main.uid, pose = pose})


## A che distanza gira.
func _edge() -> float:
	return data.giro * light


func _between(limits: Array) -> float:
	return _rng.randf_range(limits[0], limits[1])
