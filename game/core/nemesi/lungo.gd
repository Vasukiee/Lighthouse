class_name Lungo
extends Duel
## La Nemesi del Guardiano. Finché il raggio lo guarda gira ai bordi della luce e frusta il faro. Puntato su di lui, il
## raggio lo segue da solo finché non lo si punta altrove. Allora si raccoglie, si mette in fila e viene dritto: lì un
## colpo solo lo attraversa tutto. Le cinque gobbe sono un nemico solo, e `main.angle` è la gobba di mezzo.
## Eventi in più di Duel:
##   whip     sta per frustare il faro: il colpo arriva dopo frusta_avviso_s
##   gather   si raccoglie: le gobbe si avvicinano fino a sovrapporsi
##   scatter  l'hanno guardato troppo presto: torna a girare

## Che cosa fa: GATHER è ancora la posa `gira`, con le gobbe che si stringono.
enum Step { CIRCLE, GATHER, LINE, STRIKE, PIERCED }
const POSES := {
	Step.CIRCLE: &"gira", Step.GATHER: &"gira", Step.LINE: &"fila", Step.STRIKE: &"colpisce", Step.PIERCED: &"trapassato",
}

var _doing := Step.CIRCLE
## Da quanto lo fa, e da quanto tiene la posa.
var _step_t := 0.0
var _pose_t := 0.0
## Verso in cui gira: 1 o -1.
var _way := 1.0
## Quanto sono distese le gobbe: 0 una dietro l'altra, 1 tutto il corpo di fianco.
var _spread := 1.0
## Da quanto nessuno lo guarda, e quanto aspetta prima di raccogliersi.
var _unseen_t := 0.0
var _patience := 0.0
## Quanto manca alla prossima frustata, e da quanto è arrivata l'ultima.
var _whip_t := 0.0
var _after_whip_t := 0.0
## Quanto dura questa corsa verso il faro.
var _run_s := 0.0
var _has_struck := false
## L'ultimo ordine visto, e se puntava su di lui: allora il raggio lo segue.
var _last_order := {}
var _is_followed := false


func _set_stage() -> void:
	main = add_foe(_rng.randf_range(0.0, TAU), _edge())
	_start_circling()
	_whip_t = _between(data.frusta_ogni_s)


func share(_e: Enemy) -> float:
	return float(data.in_fila) if is_right_moment() and _is_aimed_within(data.mira_gradi) else Db.duel_rules().fuori_momento


## Un colpo solo, che lo attraversa tutto.
func right_moment_damage() -> float:
	return data.in_fila * reference_hit()


## Da quando è in fila a quando colpisce il faro.
func is_right_moment() -> bool:
	return _doing == Step.LINE or _doing == Step.STRIKE and not _has_struck


func is_gathering() -> bool:
	return _doing == Step.GATHER


## Vero se il raggio è su di lui o lì accanto, anche solo perché ci sta passando sotto. Senza ordini l'eroe lo segue
## sempre.
func is_watched() -> bool:
	return _is_aimed_within(data.sguardo_gradi)


## Oltre a posa e tempo:
##   angles   dove sta ogni gobba sul cerchio, in radianti, dalla testa alla coda; la distanza dal faro è una per tutte
##   spread   quanto sono distese, da 0 (una sola) a 1
##   way      verso in cui gira, 1 o -1: dice da che parte guarda
##   whip     quanto è alzata la frusta, da 0 a 1: a 1 colpisce
##   watched  vero se si sente guardato
func pose_of(e: Enemy) -> Dictionary:
	var angles: Array[float] = []
	for along: float in data.pezzi_m:
		angles.append(wrapf(e.angle + _way * along * _spread / _edge(), -PI, PI))
	return {
		pose = POSES[_doing], time_s = _pose_t, angles = angles, spread = _spread, way = _way,
		whip = clampf(1.0 - _whip_t / data.frusta_avviso_s, 0.0, 1.0) if _doing == Step.CIRCLE else 0.0,
		watched = is_watched(),
	}


func _think() -> void:
	_step_t += TICK
	_pose_t += TICK
	_notice_order()
	match _doing:
		Step.CIRCLE:
			_circle()
		Step.GATHER:
			_gather()
		Step.LINE:
			_run()
		Step.STRIKE:
			_strike()
		Step.PIERCED:
			main.r = minf(_edge(), main.r + data.indietro_m_s * TICK)
			if _step_t >= data.trapassato_s - EPSILON:
				_start_circling()


## Un ordine nuovo dato su di lui, o lì accanto, si porta dietro il raggio. Uno dato altrove lo lascia fermo.
func _notice_order() -> void:
	var order := state.standing_order
	if not is_same(order, _last_order):
		_last_order = order
		_is_followed = order.get("kind") == &"direction" and is_watched()


func _circle() -> void:
	var step_angle: float = _way * data.gira_m_s / _edge() * TICK
	main.angle = wrapf(main.angle + step_angle, -PI, PI)
	if _is_followed:
		_last_order = {kind = &"direction", angle = wrapf(state.standing_order.angle + step_angle, -PI, PI)}
		state.standing_order = _last_order
	if main.r < _edge() or _spread < 1.0:
		# Sta tornando al suo posto, e si distende: non frusta e non pensa ad altro.
		main.r = minf(_edge(), main.r + data.torna_m_s * TICK)
		_spread = minf(1.0, _spread + TICK / data.raccoglie_s)
		return
	_after_whip_t += TICK
	var watched := is_watched()
	if not watched:
		_unseen_t += TICK
	elif _is_followed or state.standing_order.is_empty():
		_unseen_t = 0.0
	# Se invece attraversa da solo un raggio fermo, il conto si ferma e poi riprende: chi ha guardato altrove, ma
	# davanti a lui, non deve ricominciare.
	var was_raised: bool = _whip_t <= data.frusta_avviso_s + EPSILON
	if not was_raised and not watched and _unseen_t >= _patience - EPSILON \
			and _after_whip_t >= data.dopo_frusta_s - EPSILON:
		_do(Step.GATHER)
		emit_event({type = &"gather", uid = main.uid})
		return
	_whip_t -= TICK
	if not was_raised and _whip_t <= data.frusta_avviso_s + EPSILON:
		emit_event({type = &"whip", uid = main.uid})
	elif _whip_t <= EPSILON:
		hit_tower(main, data.frusta)
		_whip_t = _between(data.frusta_ogni_s)
		_after_whip_t = 0.0


func _gather() -> void:
	# Negli ultimi istanti ha già deciso: chi è solo un po' in anticipo non viene punito.
	if is_watched() and _step_t < data.raccoglie_s - data.anticipo_s - EPSILON:
		emit_event({type = &"scatter", uid = main.uid})
		_start_circling(_way)
		return
	_spread = maxf(0.0, 1.0 - _step_t / data.raccoglie_s)
	if _spread <= EPSILON:
		_spread = 0.0
		# Più è ferito, più ha fretta.
		_run_s = lerpf(data.arriva_s[1], data.arriva_s[0], main.hp / main.max_hp)
		_do(Step.LINE)


## Parte piano e accelera: si fa in tempo a capire che sta arrivando.
func _run() -> void:
	var done: float = minf(1.0, _step_t / _run_s)
	main.r = lerpf(_edge(), data.arrivo_m, pow(done, 1.5))
	if done >= 1.0 - EPSILON:
		main.r = data.arrivo_m
		_has_struck = false
		_do(Step.STRIKE)


func _strike() -> void:
	if not _has_struck and _step_t >= data.colpo_avviso_s - EPSILON:
		_has_struck = true
		hit_tower(main, data.colpo)
	if _step_t >= data.colpisce_s - EPSILON:
		_start_circling()


func _on_hit(_e: Enemy, _dealt: float) -> void:
	if is_right_moment() and _is_aimed_within(data.mira_gradi):
		succeed()
		# Se è morto non cambia posa: la sua morte è già cominciata.
		if main.hp > 0.0:
			_do(Step.PIERCED)


## Ricomincia a girare, da una parte a caso se non si dice quale.
func _start_circling(way := 0.0) -> void:
	_way = way if way != 0.0 else (1.0 if _rng.randf() < 0.5 else -1.0)
	_unseen_t = 0.0
	_after_whip_t = 0.0
	_patience = _between(data.attende_s)
	# Mai una frustata appena si è disteso.
	_whip_t = maxf(_whip_t, data.frusta_avviso_s + data.dopo_frusta_s)
	_do(Step.CIRCLE)


func _do(what: Step) -> void:
	var before: StringName = POSES[_doing]
	_doing = what
	_step_t = 0.0
	if POSES[what] != before:
		_pose_t = 0.0
		emit_event({type = &"pose", uid = main.uid, pose = POSES[what]})


func _is_aimed_within(degrees: float) -> bool:
	var order := state.standing_order
	return order.get("kind") != &"direction" or absf(angle_difference(order.angle, main.angle)) <= deg_to_rad(degrees)


## A che distanza gira.
func _edge() -> float:
	return data.giro * light


func _between(limits: Array) -> float:
	return _rng.randf_range(limits[0], limits[1])
