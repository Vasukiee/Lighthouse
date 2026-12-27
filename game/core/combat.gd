class_name Combat
extends RefCounted
## Il combattimento di un round, a passi fissi. Modifica salute, olio e statistiche di `state`.

const TICK := 0.05
## Margine per confrontare tempi e distanze ottenuti sommando tanti passi.
const EPSILON := 1e-6
## Scarto massimo tra chi si divide e i suoi figli.
const SPLIT_DISTANCE := 0.4
const SPLIT_ANGLE := 0.2

var state: RunState
var t := 0.0
var enemies: Array[Enemy] = []
## Raggio effettivo della luce, in metri.
var light: float
var finished := false
var won := false
## Ciò che è successo, per grafica e suoni: {type, uid, ...}. Lo svuota chi legge.
## Tipi: spawn, enter, leave, hit, die, split, tower_hit, fossa, explosion, tide.
var events: Array[Dictionary] = []
## Da spento: niente attacchi, abilità e passive dei personaggi.
var attackers_enabled := true
var record_events := true

var _rng: RandomNumberGenerator
## Chi deve ancora comparire, in ordine di tempo: {t, kind, angle, marked}.
var _queue: Array[Dictionary] = []
var _last_uid := 0
var _tide_started := false


## round_def è il risultato di RoundGen.generate().
func _init(s: RunState, round_def: Dictionary) -> void:
	state = s
	_rng = s.rng("combat")
	light = _effective_light()
	_fill_queue(round_def)


## Avanza di TICK. L'ordine delle parti è fisso: da quello dipende il risultato.
func step() -> void:
	if finished:
		return
	_spawn_due()
	_update_light()
	_apply_tide()
	for e in enemies:
		_step_enemy(e)
	if state.hp <= 0.0:
		finished = true
		return
	t += TICK
	if _queue.is_empty() and enemies.is_empty():
		finished = true
		won = true


func spawn(kind: StringName, angle: float, r: float) -> Enemy:
	var e := Enemy.new()
	_last_uid += 1
	e.uid = _last_uid
	e.kind = kind
	e.is_boss = kind in Db.ids(&"boss")
	e.data = Db.boss(kind) if e.is_boss else Db.enemy(kind)
	e.angle = angle
	e.r = r
	e.prev_r = r
	e.max_hp = e.data.salute * _health_multiplier(e.is_boss)
	e.hp = e.max_hp
	e.marked = e.is_boss
	enemies.append(e)
	_emit({type = &"spawn", uid = e.uid})
	return e


## Toglie salute a un nemico, meno la corazza. `source` è chi colpisce, per le statistiche.
func damage(e: Enemy, amount: float, source: StringName) -> void:
	if e.hp <= 0.0:
		return
	var dealt := amount
	if "corazza" in e.data:
		dealt = maxf(e.data.danno_minimo, amount - e.data.corazza)
	_add_stat(state.stats.damage_by_char, source, minf(dealt, e.hp))
	e.hp = maxf(0.0, e.hp - dealt)
	_emit({type = &"hit", uid = e.uid, amount = dealt, source = source})
	if e.hp <= 0.0:
		_die(e)


## Vero se il Marchio della Veggente è attivo su questo nemico.
func is_marked(e: Enemy) -> bool:
	return attackers_enabled and e.marked and &"veggente" in state.supports()


func _fill_queue(round_def: Dictionary) -> void:
	var rules: Dictionary = Db.rules().composizione
	var groups: Array = round_def.groups
	if round_def.boss != &"":
		_queue.append({t = 0.0, kind = round_def.boss, angle = groups[0].side, marked = true})
	var spread := deg_to_rad(rules.ventaglio_gradi)
	for i in groups.size():
		var members: Array[StringName] = groups[i].enemies
		for j in members.size():
			_queue.append({
				t = i * rules.pausa_gruppi_s + rules.durata_gruppo_s * j / maxi(1, members.size() - 1),
				kind = members[j],
				angle = groups[i].side + _rng.randf_range(-spread, spread),
				marked = j == 0,
			})


func _spawn_due() -> void:
	while not _queue.is_empty() and _queue[0].t <= t + EPSILON:
		var next: Dictionary = _queue.pop_front()
		spawn(next.kind, next.angle, Db.rules().luce.comparsa_m).marked = next.marked


func _update_light() -> void:
	light = _effective_light()
	for e in enemies:
		var was_lit := e.lit
		e.lit = e.r <= light
		if e.lit and not was_lit:
			e.entered = true
			_emit({type = &"enter", uid = e.uid})
		elif was_lit and not e.lit:
			_emit({type = &"leave", uid = e.uid})


## La luce regolata, meno ciò che tolgono le Falene già entrate.
func _effective_light() -> float:
	var shortened := 0.0
	for e in enemies:
		if e.entered and "accorcia_max_m" in e.data:
			shortened = minf(shortened + e.data.accorcia_m, e.data.accorcia_max_m)
	return maxf(Db.rules().luce.effettiva_min_m, state.light - shortened)


func _apply_tide() -> void:
	var rules: Dictionary = Db.rules().marea
	var elapsed: float = t + EPSILON - rules.inizio_s
	if elapsed < 0.0:
		return
	if not _tide_started:
		_tide_started = true
		_emit({type = &"tide", uid = 0})
	var per_second: float = rules.danno_s + rules.aumento * floorf(elapsed / rules.aumento_ogni_s)
	state.hp = maxf(0.0, state.hp - per_second * TICK)


func _step_enemy(e: Enemy) -> void:
	e.prev_r = e.r
	e.slow = _slow(e)
	e.slow_entry_t = maxf(0.0, e.slow_entry_t - TICK)
	if e.stun_t > EPSILON:
		e.stun_t -= TICK
		return
	var stop := _stop_distance(e)
	if e.r > stop:
		e.r = maxf(stop, e.r - e.data.velocita * (1.0 - e.slow) * TICK)
	e.attack_t -= TICK
	if e.attack_t > EPSILON:
		return
	if e.r <= stop + EPSILON:
		e.attack_t += e.data.intervallo_s
		_hit_tower(e)
	else:
		e.attack_t = 0.0


## Distanza a cui un nemico si ferma e attacca il faro.
func _stop_distance(e: Enemy) -> float:
	var contact: float = Db.rules().nemici.contatto_m
	return maxf(contact, light - e.data.arresto_m) if "arresto_m" in e.data else contact


## I rallentamenti si sommano, entro il limite.
func _slow(e: Enemy) -> float:
	var total := 0.0
	var salt := Db.upgrade(&"sale")
	if e.r <= light and e.r > light - salt.fascia_m:
		total += salt.rallentamento * state.upgrades[&"sale"]
	if e.slow_entry_t > EPSILON:
		total += Db.character(&"guardiano").passiva.rallentamento * state.passive_power(&"guardiano")
	return minf(total, Db.rules().limiti.rallentamento)


func _hit_tower(e: Enemy) -> void:
	var dealt := minf(e.data.danno, state.hp)
	state.hp -= dealt
	_add_stat(state.stats.damage_to_tower_by_enemy, e.kind, dealt)
	_emit({type = &"tower_hit", uid = e.uid, amount = e.data.danno})


func _die(e: Enemy) -> void:
	enemies.erase(e)
	if e.is_boss or state.debt_rounds == 0:
		state.oil += e.data.olio
	state.stats.kill_times.get_or_add(state.round, []).append(t)
	_emit({type = &"die", uid = e.uid})
	if not e.is_boss and "figlio" in e.data:
		_split(e)


func _split(e: Enemy) -> void:
	_emit({type = &"split", uid = e.uid})
	for i: int in e.data.figli:
		var r := e.r + _rng.randf_range(-SPLIT_DISTANCE, SPLIT_DISTANCE)
		spawn(e.data.figlio, e.angle + _rng.randf_range(-SPLIT_ANGLE, SPLIT_ANGLE),
				maxf(Db.rules().nemici.contatto_m, r))


func _health_multiplier(is_boss: bool) -> float:
	if is_boss:
		@warning_ignore("integer_division")
		return Db.rules().boss.moltiplicatori_salute[(state.round - 1) / Db.rules().partita.round_per_blocco]
	return 1.0 + Db.rules().nemici.crescita_salute * (state.round - 1)


static func _add_stat(totals: Dictionary, id: StringName, amount: float) -> void:
	totals[id] = totals.get(id, 0.0) + amount


func _emit(event: Dictionary) -> void:
	if record_events:
		events.append(event)
