class_name Duel
extends Combat
## Il duello con una Nemesi: un combattimento a parte, che comincia dove il round finirebbe. Qui stanno le regole
## comuni a tutte; ciò che fa ognuna sta in core/nemesi/, una classe ciascuna.
## Eventi in più di Combat, con l'uid di chi riguardano:
##   open               finito il silenzio, si aprono gli occhi. L'uid è 0: non dice quale figura è quella vera
##   right_moment       è riuscito un momento giusto
##   pose {pose}        una figura cambia posa: è lo stesso nome che dà pose_of()
##   beam_idle {angle}  il raggio del Guardiano colpisce dove è puntato, e lì non c'è nessuno
##   fossa_empty {at}   la Fossa del giocatore si è aperta e non ha preso nessuno: in metri dal faro, 0, 0 dal pulsante
##   duel_end {won}     il duello è finito

const FOLDER := "res://core/nemesi/%s.gd"
## I pezzi che una Nemesi perde o mette in campo hanno questo tipo.
const PIECE := &"pezzo"

## Chi si affronta: la stessa di RunState.duel.
var nemesis: StringName
var data: Dictionary
## Il corpo da battere. Con più figure uguali è quella vera.
var main: Enemy
## Quanto manca all'apertura degli occhi. Fino ad allora non succede niente.
var silence_left: float
## La salute del faro quando si sono aperti gli occhi: i colpi ne tolgono una parte.
var health_at_open := 0.0
## Quanta salute hanno tolto finora i colpi.
var _struck := 0.0
## Quanti momenti giusti sono riusciti.
var successes := 0
## Vero se ha vinto lei.
var lost := false

## I potenziamenti dell'eroe su cui è calcolata la salute della Nemesi.
var _upgrades_known := {}
## Il tempo del primo momento giusto: da lì il suggerimento più chiaro non serve più.
var _first_success := INF


## Il duello di `s.duel`.
static func create(s: RunState) -> Duel:
	return load(FOLDER % s.duel).new(s)


func _init(s: RunState) -> void:
	nemesis = s.duel
	data = Db.nemesis(nemesis)
	silence_left = Db.duel_rules().silenzio_s
	super(s, {groups = [], bosses = []} as Dictionary)
	_rng = s.rng("duel")
	attacks = DuelAttacks.new(self)
	# È ancora lo stesso round, e l'artefatto si usa una volta per round.
	artifact_used = s.nemeses.artifact_used


## Vero da quando si aprono gli occhi.
func is_open() -> bool:
	return main != null


## Il suggerimento da mostrare adesso: primo dice che cosa guardare, chiaro che cosa fare, &"" nessuno. Il testo è
## "nemesi.ID.suggerimento", per l'altro "nemesi.ID.suggerimento.chiaro".
func hint() -> StringName:
	var rules := Db.duel_rules()
	if not is_open() or finished:
		return &""
	var since: float = t + EPSILON - rules.suggerimento_dopo_s
	if since >= 0.0 and since < rules.suggerimento_s:
		return &"primo"
	var every: float = rules.suggerimento_chiaro_s
	if _is_clear_hint_due() and successes == 0 and fmod(t + EPSILON, every) < rules.suggerimento_s:
		return &"chiaro"
	return &""


## I suggerimenti già comparsi, da rileggere in pausa.
func hints_shown() -> Array[StringName]:
	var result: Array[StringName] = []
	if is_open() and t + EPSILON >= Db.duel_rules().suggerimento_dopo_s:
		result.append(&"primo")
	if _is_clear_hint_due():
		result.append(&"chiaro")
	return result


## Il più chiaro serve solo a chi non l'ha mai battuta e non è ancora riuscito.
func _is_clear_hint_due() -> bool:
	return nemesis not in state.nemeses.beaten and minf(t, _first_success) + EPSILON >= Db.duel_rules().suggerimento_chiaro_s


func step() -> void:
	if finished:
		return
	tick += 1
	if not is_open():
		silence_left -= TICK
		if silence_left <= EPSILON:
			_open()
		return
	_update_light()
	_look_at_heart()
	_apply_tide()
	for e in enemies:
		e.prev_r = e.r
		e.prev_angle = e.angle
	_follow_purchases()
	_think()
	for e in enemies:
		e.lit = e.r <= light
	if state.hp <= 0.0:
		_end(false)
		return
	_patch()
	attacks.step()
	t += TICK
	if main.hp <= 0.0:
		_end(true)
	elif state.hp < Db.rules().artefatti.sotto_salute * state.max_hp():
		_use_artifact(true)


# --- Ciò che ogni Nemesi scrive a modo suo ---

## Mette in campo le figure con add_foe() e dice quale è `main`. La salute gliela dà _open(), dopo.
func _set_stage() -> void:
	main = add_foe(_rng.randf_range(0.0, TAU), light * 0.75)


## Ciò che fa in questo passo: muove le figure e colpisce il faro con hit_tower(). Prima degli attacchi dell'eroe.
func _think() -> void:
	pass


## La parte di un colpo che questa figura subisce davvero: 1 nel momento giusto, anche di più. Fuori ne resta poco.
func share(e: Enemy) -> float:
	return Db.duel_rules().fuori_momento if e == main else 1.0


## Quanto toglie un momento giusto ben giocato con l'eroe di adesso. La salute è `data.momenti` volte tanto.
func right_moment_damage() -> float:
	return 4.0 * attacks.attack_rate() * reference_hit()


## Vero se l'eroe può colpirla o fissarla adesso. Che sia alla luce lo controlla già DuelAttacks.
func can_be_hit(_e: Enemy) -> bool:
	return true


## Vero se adesso l'eroe non sceglie da solo e aspetta un ordine: chi guarda non deve capire niente da chi attacca.
func hero_waits() -> bool:
	return false


## Vero se l'eroe, quando sceglie da solo, la colpisce solo se non c'è nessun altro.
func is_last_choice(_e: Enemy) -> bool:
	return false


## Chi prende una Fossa aperta in `at`, in metri dal faro. `by_hand` è vero se l'ha chiesta il giocatore.
func caught_by_fossa(_at: Vector2, _by_hand: bool) -> Array[Enemy]:
	return []


## Una Fossa l'ha presa.
func _on_fossa(_e: Enemy) -> void:
	pass


## Il giocatore ha dato un ordine, e l'eroe l'ha già preso.
func _on_order(_order: Dictionary) -> void:
	pass


## Le è arrivato un colpo dell'eroe, con ciò che ha tolto.
func _on_hit(_e: Enemy, _dealt: float) -> void:
	pass


## È morto un pezzo.
func _on_piece_killed(_e: Enemy) -> void:
	pass


## Come si disegna una figura adesso: {pose, time_s: da quanto la tiene, e ciò che serve a quella Nemesi}. La leggono
## la grafica e, per ciò che un giocatore vede, i giocatori automatici: niente segreti qui dentro.
func pose_of(_e: Enemy) -> Dictionary:
	return {pose = &"ferma", time_s = t}


## Vero se il momento giusto è adesso: serve ai suggerimenti e alla grafica, che non lo dicono al giocatore.
func is_right_moment() -> bool:
	return false


## Com'è la lenza che la tiene, &"" se non ce n'è una: serve a chi la disegna e alla riga degli ordini.
func line() -> StringName:
	return &""


## Mollata la lenza, quanto manca a quando si ricomincia a tirare: da 1 a 0.
func line_left() -> float:
	return 0.0


## Chi sceglie un dito che tocca vicino a più figure, null se vale la più vicina come sempre.
func preferred_target() -> Enemy:
	return null


# --- Strumenti per le Nemesi ---

func add_foe(angle: float, r: float, hp := 1.0, kind := nemesis) -> Enemy:
	var e := Enemy.new()
	_last_uid += 1
	e.uid = _last_uid
	e.kind = kind
	e.is_boss = kind == nemesis
	e.data = {"danno": 0, "velocita": 0.0, "olio": 0, "valore_occhi": 0}
	e.angle = angle
	e.r = r
	e.prev_r = r
	e.prev_angle = angle
	e.max_hp = hp
	e.hp = hp
	# Il Marchio di chi aiuta vale su tutti, da subito.
	e.marked = true
	e.lit = r <= light
	e.entered = e.lit
	enemies.append(e)
	emit_event({type = &"spawn", uid = e.uid, enemy = e})
	return e


## Toglie una figura o un pezzo senza ucciderli.
func remove_foe(e: Enemy) -> void:
	enemies.erase(e)
	emit_event({type = &"gone", uid = e.uid})


## Colpisce il faro: toglie una parte della salute che aveva quando si sono aperti gli occhi, più quella ridata dopo,
## comprata o riparata. Se no chi arriva con poca salute e poi si cura non sentirebbe più i colpi. In una rivincita vale
## sempre la salute massima.
func hit_tower(e: Enemy, part: float) -> void:
	var whole := state.max_hp() if state.is_vigil() else maxf(health_at_open, state.hp + _struck)
	var dealt := minf(part * whole, state.hp)
	state.hp -= dealt
	_struck += dealt
	_add_stat(state.stats.damage_to_tower_by_enemy, nemesis, dealt)
	emit_event({type = &"tower_hit", uid = e.uid, amount = dealt})


## Conta un momento giusto riuscito.
func succeed() -> void:
	_first_success = minf(_first_success, t)
	successes += 1
	emit_event({type = &"right_moment", uid = main.uid})


## Quanto toglie adesso un colpo dell'eroe, prima di share(). Senza la serie di Fissare né le file del Guardiano.
func reference_hit() -> float:
	var hero := state.active()
	var bonus: float = state.level_bonus() + Abilities.growth_damage(state, hero) + attacks._card_bonus() \
			+ Abilities.hero_damage(state) + Abilities.home_damage(state, Db.character(hero).fascia)
	return Db.character(hero).danno * attacks.multiplier(bonus) * (1.0 + attacks.vulnerability(main))


func _open() -> void:
	# Ciò che si era ordinato nel round o nel silenzio non vale più: il duello comincia con l'eroe che fa da solo.
	state.standing_order = {}
	health_at_open = state.hp
	attacks.forget_fossa()
	light = _effective_light()
	_set_stage()
	var health := maxf(1.0, data.momenti * right_moment_damage())
	for e in enemies:
		if e.kind == nemesis:
			e.max_hp = health
			e.hp = health
	_upgrades_known = state.hero_upgrades.duplicate()
	emit_event({type = &"open", uid = 0})


## La salute segue il danno comprato durante il duello: risparmiare tutto per spenderlo qui non serve. Si confrontano
## i potenziamenti di prima e di adesso nello stesso istante: ciò che cambia da sé, come Sangue amaro, non conta.
func _follow_purchases() -> void:
	if state.hero_upgrades == _upgrades_known:
		return
	var bought := state.hero_upgrades
	var now := right_moment_damage()
	state.hero_upgrades = _upgrades_known
	var growth := now / right_moment_damage()
	state.hero_upgrades = bought
	_upgrades_known = bought.duplicate()
	for e in enemies:
		if e.kind == nemesis:
			e.max_hp *= growth
			e.hp *= growth


func _end(victory: bool) -> void:
	finished = true
	won = victory
	lost = not victory
	emit_event({type = &"duel_end", uid = main.uid, won = victory})


# --- Regole di Combat che nel duello cambiano ---

## Dagli occhi in poi la luce è la stessa per tutti, qualunque si sia scelta.
func _effective_light() -> float:
	if silence_left > EPSILON:
		return super()
	_own_light = Db.duel_rules().luce_m
	return _own_light


func damage(e: Enemy, amount: float, source: StringName) -> void:
	var before := e.hp
	super(e, amount * share(e), source)
	_on_hit(e, before - e.hp)


func _die(e: Enemy, source: StringName) -> void:
	enemies.erase(e)
	emit_event({type = &"die", uid = e.uid})
	if e.kind == PIECE:
		attacks.on_death(e, source)
		_on_piece_killed(e)


## Chi aiuta conta senza guardare la luce scelta, ma nessuno la sposta e nessuno la ferma.
func _has_passive(id: StringName) -> bool:
	return id in state.supports() and Db.character(id).passiva.id in [&"marchio", &"rattoppo"]


func push(_e: Enemy, _metres: float) -> void:
	pass


func can_slow(_e: Enemy) -> bool:
	return false


## Solo il Catrame serve anche qui: gli altri restano pronti.
func _use_artifact(alone: bool) -> bool:
	return is_open() and state.artifact == &"catrame" and super(alone)


## Le Nemesi non entrano nei conti dei nemici comuni.
func _count(_kind: StringName, _what: StringName) -> void:
	pass
