class_name Riflessa
extends Duel
## La Nemesi della Veggente: tre figure uguali girano attorno al faro e una sola è vera. Batte le palpebre un attimo
## dopo le altre. Fissandola ogni colpo fa più male del precedente e nessuna colpisce il faro. Ogni pochi secondi
## chiudono gli occhi, si scambiano di posto e quella vera può diventare un'altra: `main` passa a un'altra figura e
## porta con sé la salute.
## Toccare una falsa la fa rispondere con un colpo, e poi si scambiano subito: provarle una per una non conviene.
## Niente di ciò che si vede deve dire quale è `main`, a parte le palpebre e come reagisce ai colpi: finché nessuno
## la guarda colpisce il faro anche lei.

const FIGURES := 3
## Quanto dura la posa di chi ha appena ricevuto un colpo.
const FLINCH_S := 0.25

enum Phase { OPENING, OPEN, CLOSING, MOVING }

## Colpi di seguito a quella vera, da quando la si fissa. Ogni colpo a una falsa e ogni scambio la azzerano.
var streak := 0
var swaps := 0
## Quante volte il giocatore ha toccato una falsa.
var wrong_taps := 0

var _phase := Phase.OPENING
var _phase_t := 0.0
## Quanto restano aperti gli occhi questa volta.
var _open_s := 0.0
## Quando battono le palpebre e quando una alza la mano, contando da quando gli occhi sono aperti.
var _blinks: Array[float] = []
var _strikes: Array[float] = []
## Quando due battono le palpebre per la prima volta dopo uno scambio: da lì la terza è già riconoscibile. Prima non è
## ancora nessuna delle tre: indovinare non serve.
var _shown_s := 0.0
## Fin quando l'eroe esita, se nessuno gli dice chi fissare.
var _hesitation_s := 0.0
## Chi sta colpendo, da quanto, e se il colpo è già arrivato.
var _striker: Enemy
var _strike_t := 0.0
var _has_struck := false
## Vero da quando il giocatore ha toccato una falsa fino allo scambio.
var _is_answering := false
## Giro in corso, in radianti al secondo.
var _spin := 0.0
## Durante lo scambio: uid → [angolo di partenza, angolo di arrivo].
var _paths := {}
## uid → istante dell'ultimo colpo ricevuto.
var _flinches := {}
## uid → [posa, da quando la tiene].
var _held := {}


func _set_stage() -> void:
	var from := _rng.randf_range(0.0, TAU)
	for i in FIGURES:
		add_foe(from + TAU * i / FIGURES + _scatter(), light * data.distanza)
	main = enemies[_rng.randi_range(0, FIGURES - 1)]
	_spin = data.giro * (1.0 if _rng.randf() < 0.5 else -1.0)
	_plan(data.respiro_s)
	for e in enemies:
		_held[e.uid] = [&"apre", t]


func _think() -> void:
	_phase_t += TICK
	match _phase:
		Phase.OPENING:
			_turn()
			if _is_over(data.apre_s):
				_enter(Phase.OPEN)
		Phase.OPEN:
			_turn()
			if _phase_t < _shown_s - EPSILON and attacks.ordered_target() == main:
				_pass_truth()
			_step_strike()
			if _striker == null and (_is_answering or _is_over(_open_s)):
				_close()
		Phase.CLOSING:
			if _is_over(data.chiude_s):
				_swap()
		Phase.MOVING:
			_move()
			if _is_over(data.scambia_s):
				_enter(Phase.OPENING)
	for e in enemies:
		_note_pose(e)


## Fuori dalla serie resta poco; ogni colpo di seguito aggiunge una parte. Alle false niente.
func share(e: Enemy) -> float:
	return _share_after(streak) if e == main else 0.0


## Una fissata intera, colpo per colpo: la serie della Riflessa e quella di Fissare crescono insieme, e per una
## squadra forte la seconda si ferma prima al tetto.
func right_moment_damage() -> float:
	var total := 0.0
	for i in maxi(1, floori(data.fissata_s * attacks.attack_rate())):
		total += _hit_with(minf(Db.character(&"veggente").abilita.bonus_max, Abilities.focus_per_hit(state) * i)) \
				* _share_after(i)
	return total * _bitter_blood()


func can_be_hit(_e: Enemy) -> bool:
	return _phase == Phase.OPEN and not _is_answering


## Da sola la Veggente esita: se fissasse subito una falsa, basterebbe provare le altre due senza guardare le palpebre.
## Non vale più da quando ha già trovato quella vera.
func hero_waits() -> bool:
	return streak == 0 and _phase_t < _hesitation_s


func is_right_moment() -> bool:
	return streak > 0


## `lasts_s` è quanto dura la posa, 0 se non ha una fine sua. Per `colpisce` il colpo arriva quando `time_s` vale
## `data.attesa_s`, e `strength` dice quanto è forte, da 0 a 1.
func pose_of(e: Enemy) -> Dictionary:
	var pose: StringName = _pose_name(e)
	var held: Array = _held[e.uid]
	var result := {pose = pose, time_s = t - held[1] if held[0] == pose else 0.0, lasts_s = 0.0}
	match pose:
		&"chiude":
			result.lasts_s = data.chiude_s + data.scambia_s
		&"apre":
			result.lasts_s = data.apre_s
		&"palpebre":
			result.lasts_s = data.palpebra_s
		&"colpita", &"falsa":
			result.lasts_s = FLINCH_S
		&"colpisce":
			result.lasts_s = data.attesa_s + data.ritira_s
			result.strength = minf(1.0, _strike_part() / data.colpo_max)
	return result


func _on_hit(e: Enemy, _dealt: float) -> void:
	_flinches[e.uid] = t
	if e == main:
		streak += 1
		if streak == data.serie_buona:
			succeed()
		return
	streak = 0
	if attacks.ordered_target() != e:
		return
	wrong_taps += 1
	_is_answering = true
	_blinks.clear()
	_strikes.clear()
	# Se una sta già colpendo basta quel colpo: mai due insieme.
	if _striker == null or _has_struck:
		_raise_hand(e)


func _pose_name(e: Enemy) -> StringName:
	match _phase:
		Phase.OPENING:
			return &"apre"
		Phase.CLOSING, Phase.MOVING:
			return &"chiude"
	if e == _striker:
		return &"colpisce"
	var late: float = data.ritardo_s if e == main else 0.0
	for at in _blinks:
		var since := _phase_t - at - late
		if since > -EPSILON and since < data.palpebra_s - EPSILON:
			return &"palpebre"
	if t - _flinches.get(e.uid, -INF) < FLINCH_S - EPSILON:
		return &"colpita" if e == main else &"falsa"
	return &"ferma"


func _note_pose(e: Enemy) -> void:
	var pose := _pose_name(e)
	if _held[e.uid][0] != pose:
		_held[e.uid] = [pose, t]
		emit_event({type = &"pose", uid = e.uid, pose = pose})


func _enter(phase: Phase) -> void:
	_phase = phase
	_phase_t = 0.0


func _is_over(seconds: float) -> bool:
	return _phase_t >= seconds - EPSILON


## Decide i segnali da qui al prossimo scambio: ogni volta le palpebre, e dopo un po' una mano che si alza. `rest_s`
## è una calma in più, solo all'inizio.
func _plan(rest_s := 0.0) -> void:
	_blinks.clear()
	_strikes.clear()
	_open_s = rest_s + data.scambio_s - data.chiude_s - data.scambia_s - data.apre_s + _rng.randf_range(0.0, data.varia_s)
	var at: float = rest_s + data.prima_s + _rng.randf_range(0.0, data.varia_s)
	_shown_s = at
	while true:
		var strike: float = at + data.ritardo_s + data.palpebra_s + data.pausa_s + _rng.randf_range(0.0, data.varia_s) * 0.5
		if strike + data.attesa_s + data.ritira_s > _open_s:
			_hesitation_s = _strikes[-1] if not _strikes.is_empty() else _open_s
			return
		_blinks.append(at)
		_strikes.append(strike)
		at += data.palpebre_s


func _step_strike() -> void:
	if _striker == null:
		if _strikes.is_empty() or _phase_t < _strikes[0] - EPSILON:
			return
		_strikes.pop_front()
		if streak == 0:
			_raise_hand(enemies[_rng.randi_range(0, FIGURES - 1)])
		return
	if streak > 0 and not _has_struck:
		# Qualcuno la guarda: la mano si abbassa.
		_striker = null
		return
	_strike_t += TICK
	if not _has_struck and _strike_t >= data.attesa_s - EPSILON:
		_has_struck = true
		hit_tower(_striker, _strike_part())
	elif _strike_t >= data.attesa_s + data.ritira_s - EPSILON:
		_striker = null


func _raise_hand(e: Enemy) -> void:
	_striker = e
	_strike_t = 0.0
	_has_struck = false


## Passato il tempo di capire, più il duello dura più i colpi sono forti. La risposta a chi tocca una falsa lo è sempre.
func _strike_part() -> float:
	var part := minf(data.colpo_max, data.colpo * pow(data.colpo_cresce, maxf(0.0, t - data.calma_s) / data.scambio_s))
	if _is_answering:
		part = maxf(part, data.risposta)
	return part


func _turn() -> void:
	for e in enemies:
		e.angle += _spin * TICK


func _close() -> void:
	_enter(Phase.CLOSING)
	streak = 0
	_is_answering = false
	attacks.forget_target()


## A occhi chiusi ognuna prende il posto della vicina, da una parte o dall'altra, e la verità passa a una a caso.
func _swap() -> void:
	swaps += 1
	_make_true(enemies[_rng.randi_range(0, FIGURES - 1)])
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	var first := enemies[0].angle
	var turned := side * TAU / FIGURES + _rng.randf_range(-0.35, 0.35)
	for i in FIGURES:
		_paths[enemies[i].uid] = [enemies[i].angle, first + turned + TAU * i / FIGURES + _scatter()]
	_spin = data.giro * (1.0 if _rng.randf() < 0.5 else -1.0)
	_enter(Phase.MOVING)
	_plan()


## Diventa vera una delle altre due.
func _pass_truth() -> void:
	_make_true(enemies[(enemies.find(main) + _rng.randi_range(1, FIGURES - 1)) % FIGURES])


## La salute è una sola: passa a chi diventa vera.
func _make_true(e: Enemy) -> void:
	var health := main.hp
	main.hp = main.max_hp
	main = e
	main.hp = health


func _move() -> void:
	var done := smoothstep(0.0, 1.0, _phase_t / data.scambia_s)
	for e in enemies:
		var path: Array = _paths[e.uid]
		e.angle = lerpf(path[0], path[1], done)
		e.r = light * (data.distanza - data.rientra * sin(PI * done))


## Mai proprio a un terzo di giro l'una dall'altra.
func _scatter() -> float:
	return _rng.randf_range(-1.0, 1.0) * deg_to_rad(data.scarto_gradi)


func _share_after(hits: int) -> float:
	return minf(data.serie_max, Db.duel_rules().fuori_momento + data.serie_cresce * hits)


## Un colpo dell'eroe con questo bonus di Fissare, entro il limite di sempre.
func _hit_with(focus: float) -> float:
	var hero := state.active()
	var bonus: float = state.level_bonus() + Abilities.growth_damage(state, hero) + attacks._card_bonus() \
			+ Abilities.hero_damage(state) + Abilities.home_damage(state, Db.character(hero).fascia)
	return Db.character(hero).danno * attacks.multiplier(bonus + focus) * (1.0 + attacks.vulnerability(main))


## Sangue amaro vale solo nella seconda metà della sua salute: in media, la metà.
func _bitter_blood() -> float:
	return 1.0 + 0.5 * Db.card(&"sangue_amaro").danno_subito if state.synergy_on(&"sangue_amaro") else 1.0
