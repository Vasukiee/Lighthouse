class_name Risepolto
extends Duel
## La Nemesi del Becchino. Arriva dal buio camminando, scava, sparisce e riesce più vicino: un attimo prima la terra
## si muove nel punto in cui uscirà. La Fossa aperta lì lo tiene fermo, ed è l'unico momento in cui soffre davvero.
## Se esce vicino non scava più: va dritto al faro, carica il colpo, colpisce e torna nel buio.
## Pose, nell'ordine in cui si vedono: cammina, scava, sotto (non si vede niente), terra, esce, preso, colpisce.
## Evento in più: strike_ready {time_s}, quando alza le mani e tra `time_s` secondi colpisce.

var _pose := &"cammina"
## Da quanto tiene questa posa, e quanto dura: INF se cammina finché non arriva al faro.
var _pose_t := 0.0
var _length := 0.0
## Vero se sta tornando nel buio e non riuscirà dalla terra.
var _leaving := false
var _has_struck := false


func share(e: Enemy) -> float:
	return 1.0 if _pose == &"preso" else super(e)


## I colpi che stanno in una presa, con tutto ciò che vale su chi è bloccato.
func right_moment_damage() -> float:
	var before := main.stun_t
	main.stun_t = data.preso_s
	var hit := reference_hit()
	main.stun_t = before
	return ceilf(data.preso_s * attacks.attack_rate() - EPSILON) * hit


func can_be_hit(_e: Enemy) -> bool:
	return _pose not in [&"sotto", &"terra"]


## Aperta dal giocatore prende la terra che si muove, se è abbastanza vicina: il pulsante, che chiede il punto zero, la
## apre lì da solo. Chi cammina la vede arrivare: la evita andando sotto. La Fossa automatica vede solo lui, e solo da
## vicino: così la prima terra che si muove la trova carica.
func caught_by_fossa(at: Vector2, by_hand: bool) -> Array[Enemy]:
	var here := Vector2.from_angle(main.angle) * main.r
	var in_reach: bool = main.r <= light and (at == Vector2.ZERO or at.distance_to(here) <= data.fossa_raggio_m)
	if in_reach and ((_pose == &"cammina" and (by_hand or main.r <= data.automatica_m)) \
			or (by_hand and _pose == &"terra")):
		return [main]
	return []


func _on_fossa(_e: Enemy) -> void:
	if _pose == &"terra":
		_take(&"preso", data.preso_s)
		main.stun_t = data.preso_s
		succeed()
	else:
		_dig(false)


func pose_of(_e: Enemy) -> Dictionary:
	# Sotto terra non si dice quanto manca: sarebbe un segreto.
	return {pose = _pose, time_s = _pose_t, length_s = 0.0 if _pose == &"sotto" or _length == INF else _length,
			angry = successes > 0}


func is_right_moment() -> bool:
	return _pose == &"terra"


func _set_stage() -> void:
	main = add_foe(_rng.randf_range(0.0, TAU), light + data.buio_m)
	_walk()


func _think() -> void:
	_pose_t += TICK
	var over := _pose_t >= _length - EPSILON
	match _pose:
		&"cammina":
			main.r = maxf(data.braccio_m, main.r - data.passo_m_s * TICK)
			if main.r <= data.braccio_m + EPSILON:
				_has_struck = false
				_take(&"colpisce", data.carica_s + data.dopo_colpo_s)
				emit_event({type = &"strike_ready", uid = main.uid, time_s = data.carica_s})
			elif over:
				_dig(false)
		&"scava":
			if over:
				_take(&"sotto", data.torna_s if _leaving else _between(data.sotto_s))
		&"sotto":
			if over:
				_come_back() if _leaving else _move_earth()
		&"terra":
			if over:
				_take(&"esce", data.esce_s)
		&"esce":
			if over:
				_walk()
		&"preso":
			main.stun_t = maxf(0.0, _length - _pose_t)
			if over:
				main.stun_t = 0.0
				_dig(true)
		&"colpisce":
			if not _has_struck and _pose_t >= data.carica_s - EPSILON:
				_has_struck = true
				hit_tower(main, data.colpo if successes > 0 else data.colpo_prima)
			if over:
				_dig(true)


func _take(pose: StringName, length: float) -> void:
	_pose = pose
	_pose_t = 0.0
	_length = length
	emit_event({type = &"pose", uid = main.uid, pose = pose})


## Cammina per un po'. Se è già vicino non si ferma più fino al faro.
func _walk() -> void:
	_take(&"cammina", INF if main.r <= data.vicino_m else _between(data.cammina_s))


func _dig(leaving: bool) -> void:
	_leaving = leaving
	_take(&"scava", data.scava_s)


## La terra si muove dove uscirà: più vicino di dov'era, e un po' di lato. A volte fa un giro corto, e ne serve un altro.
func _move_earth() -> void:
	var to: Array = data.uscita_corta_m if main.r > data.uscita_corta_m[1] and _rng.randf() < data.corta else data.uscita_m
	_place(maxf(data.uscita_min_m, minf(_between(to), main.r - data.avanza_min_m)))
	_take(&"terra", data.terra_s)


## Torna nel buio, oltre il bordo della luce, e ricomincia a camminare.
func _come_back() -> void:
	_place(light + data.buio_m)
	_walk()


func _place(r: float) -> void:
	main.r = r
	main.prev_r = r
	main.angle = fposmod(main.angle + _between(data.scarto_gradi) * PI / 180.0 * (1.0 if _rng.randf() < 0.5 else -1.0), TAU)


func _between(limits: Array) -> float:
	return _rng.randf_range(limits[0], limits[1])
