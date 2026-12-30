class_name Combat
extends RefCounted
## Il combattimento di un round, a passi fissi. Modifica salute, olio, Occhi e statistiche di `state`.

const TICK := 0.05
## Margine per confrontare tempi e distanze ottenuti sommando tanti passi.
const EPSILON := 1e-6
## Scarto massimo tra chi si divide e i suoi figli.
const SPLIT_DISTANCE := 0.4
const SPLIT_ANGLE := 0.2

var state: RunState
var t := 0.0
## Passi già fatti.
var tick := 0
var enemies: Array[Enemy] = []
## Raggio effettivo della luce, in metri.
var light: float
var finished := false
var won := false
## Ciò che è successo, per grafica e suoni: {type, uid, ...}. Lo svuota chi legge.
## `spawn` porta anche il nemico: quando si legge può essere già morto.
## Tipi: spawn, enter, leave, hit, die, split, tower_hit, fossa, explosion, tide,
## hands {duration_s}, mark e wave {push_m}, quando una passiva agisce su un nemico, e
## fossa_refused {why: recharge o nobody}, quando il giocatore la chiede e non si può aprire, e
## artifact {id, alone: vero se è scattato da solo}, e
## suture {amount}, quando la morte di un nemico ripara il faro.
var events: Array[Dictionary] = []
## Da spento: niente attacchi, abilità e passive dei personaggi.
var attackers_enabled := true
var record_events := true
## Per il bestiario, id → {seen: quanti sono entrati nella luce, kills: quanti sono morti}. Si conta anche
## senza registrare gli eventi: rifacendo un combattimento interrotto torna uguale.
var tally := {}
## Per gli obiettivi, contati allo stesso modo: il massimo dei nemici in fila sotto un colpo del Guardiano,
## dei bloccati da una Fossa ordinata dal giocatore e degli uccisi in pochi secondi.
var most_in_line := 0
var most_in_fossa := 0
var most_kills := 0
var killed_in_dark := false
var attacks: Attacks
## Vero se nel Cuore non c'è nessuno. Si guarda una volta per passo, dopo che ognuno ha preso posto.
var heart_empty := true
## Lo stesso per Quiete e Rattoppo: con Ossa e filo chi è bloccato non conta.
var heart_calm := true
## Vero se nell'ultimo passo il Rattoppo ha riparato il faro.
var patching := false
## Quanta salute hanno ridato in questo round le riparazioni in combattimento: da cosa → quanta.
var repaired := {}
## Vero se l'artefatto è già stato usato: uno solo per round.
var artifact_used := false
## Per quanti passi agisce ancora, se ha una durata.
var artifact_ticks := 0

var _rng: RandomNumberGenerator
## Chi deve ancora comparire, in ordine di tempo: {t, kind, angle}.
var _queue: Array[Dictionary] = []
var _last_uid := 0
var _tide_started := false
## La parte di salute che ha ogni boss: meno di 1 se ne arrivano più d'uno insieme.
var _boss_share := 1.0
## La prima uccisione del round che conta ancora per `most_kills`, e per quanto conta una.
var _first_kill := 0
var _kill_window_s: float = Db.achievement(&"mietitura").secondi


## round_def è il risultato di RoundGen.generate().
func _init(s: RunState, round_def: Dictionary) -> void:
	state = s
	_rng = s.rng("combat")
	attacks = Attacks.new(self)
	light = _effective_light()
	_fill_queue(round_def)


## Avanza di TICK. L'ordine delle parti è fisso: da quello dipende il risultato.
func step() -> void:
	if finished:
		return
	tick += 1
	_spawn_due()
	_update_light()
	_enter_bands()
	_look_at_heart()
	_apply_tide()
	for e in enemies:
		_step_enemy(e)
	if state.hp <= 0.0:
		finished = true
		return
	_patch()
	if attackers_enabled:
		attacks.step()
	artifact_ticks = maxi(0, artifact_ticks - 1)
	t += TICK
	if _queue.is_empty() and enemies.is_empty():
		finished = true
		won = true
		return
	if state.hp < Db.rules().artefatti.sotto_salute * state.max_hp():
		_use_artifact(true)


## Usa l'artefatto: agisce dal prossimo passo. Falso, e resta pronto, se è già stato usato, se non c'è o se
## adesso non cambierebbe nulla.
func use_artifact() -> bool:
	return _use_artifact(false)


## Vero mentre agisce un artefatto che dura.
func is_artifact_on(id: StringName) -> bool:
	return artifact_ticks > 0 and state.artifact == id


## Vero se il sale rallenterebbe questo nemico: è alla luce, non è già al limite e la lentezza conta, perché
## cammina ancora o perché con Fossa luminosa subisce più danni.
func can_slow(e: Enemy) -> bool:
	return e.r <= light and _slow(e) < Db.rules().limiti.rallentamento - EPSILON \
			and (e.r > _stop_distance(e) + EPSILON or state.synergy_on(&"fossa_luminosa"))


## Spinge un nemico verso il buio, mai oltre il limite dal faro. Due spinte insieme non si sommano: vale la
## più lunga.
func push(e: Enemy, metres: float) -> void:
	e.push_left_m = maxf(e.push_left_m, clampf(Db.rules().limiti.risacca_fino_a_m - e.r, 0.0, metres))


## Vero se un nemico è bloccato, da qualunque causa.
func is_stuck(e: Enemy) -> bool:
	return e.stun_t > EPSILON


## Ripara il faro e restituisce quanta salute gli ha ridato davvero: solo quella conta per i tetti del round,
## quello di `source` e quello di tutte insieme.
func repair(amount: float, source: StringName, cap := INF) -> float:
	var room := minf(cap - repaired.get(source, 0.0), Abilities.repair_cap(state) - total_repaired())
	var given := clampf(minf(amount, state.max_hp() - state.hp), 0.0, maxf(0.0, room))
	if given > 0.0:
		state.hp += given
		repaired[source] = repaired.get(source, 0.0) + given
	return given


## Quanta salute hanno ridato finora tutte le riparazioni del round.
func total_repaired() -> float:
	return repaired.values().reduce(func(sum: float, part: float) -> float: return sum + part, 0.0)


## Da chiamare se la luce scelta cambia tra un passo e l'altro.
func refresh_light() -> void:
	light = _effective_light()


## Vero se un nemico con questo uid è comparso, anche se adesso è morto.
func has_appeared(uid: int) -> bool:
	return uid >= 1 and uid <= _last_uid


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
	e.attack_t = e.data.get("attesa_s", 0.0)
	enemies.append(e)
	emit_event({type = &"spawn", uid = e.uid, enemy = e})
	return e


## Toglie salute a un nemico, meno la corazza. `source` è chi colpisce, per le statistiche.
func damage(e: Enemy, amount: float, source: StringName) -> void:
	if e.hp <= 0.0:
		return
	var dealt := amount
	if "corazza" in e.data:
		dealt = maxf(e.data.danno_minimo, amount - e.data.corazza)
	_add_stat(state.stats.damage_by_char, source, minf(dealt, e.hp))
	var releases := -_releases_due(e)
	e.hp = maxf(0.0, e.hp - dealt)
	releases += _releases_due(e)
	emit_event({type = &"hit", uid = e.uid, amount = dealt, source = source})
	if e.hp <= 0.0:
		_die(e, source)
	for i in releases:
		_split(e)


## Quanto manca alla prossima azione, appena compiuta una. `timer` è il tempo dopo aver tolto il passo.
## Con un ritmo continuo il resto si conserva; dopo un'attesa a vuoto l'intervallo riparte intero.
static func next_wait(timer: float, interval: float, was_waiting: bool) -> float:
	return interval if was_waiting else timer + interval


## Vero se il Marchio della Veggente è attivo su questo nemico.
func is_marked(e: Enemy) -> bool:
	return e.marked and _has_passive(&"veggente")


## La fascia in cui si trova un nemico con la luce di adesso, &"" se è al buio.
func band_of(e: Enemy) -> StringName:
	return Bands.at(e.r, light)


## Vero se una fascia c'è, con la luce di adesso: chi accorcia la luce può coprire anche quelle scelte.
func is_band_lit(band: StringName) -> bool:
	return Bands.span(band, light) != Vector2.ZERO


## Aggiunge un evento a `events`, se si registrano.
func emit_event(event: Dictionary) -> void:
	if record_events:
		events.append(event)


## Le passive valgono solo in supporto, e solo se la luce scelta accende la loro fascia.
func _has_passive(id: StringName) -> bool:
	return attackers_enabled and Abilities.is_passive_on(state, id)


func _fill_queue(round_def: Dictionary) -> void:
	var rules: Dictionary = Db.rules().composizione
	var groups: Array = round_def.groups
	var bosses: Array = round_def.bosses
	if not bosses.is_empty():
		_boss_share = Db.rules().campagna.boss_insieme.get(str(bosses.size()), 1.0)
		var sides := RoundGen.boss_sides(state.night, groups[0].side, bosses.size())
		for i in bosses.size():
			_queue.append({t = 0.0, kind = bosses[i], angle = sides[i]})
	var pause: float = Nights.rule(state.night, &"tutti_insieme", rules.pausa_gruppi_s)
	var spread := deg_to_rad(rules.ventaglio_gradi)
	for i in groups.size():
		var members: Array[StringName] = groups[i].enemies
		for j in members.size():
			_queue.append({
				t = i * pause + rules.durata_gruppo_s * j / maxi(1, members.size() - 1),
				kind = members[j],
				angle = groups[i].side + _rng.randf_range(-spread, spread),
			})


func _spawn_due() -> void:
	while not _queue.is_empty() and _queue[0].t <= t + EPSILON:
		var next: Dictionary = _queue.pop_front()
		spawn(next.kind, next.angle, Db.rules().luce.comparsa_m)


func _update_light() -> void:
	light = _effective_light()
	for e in enemies:
		var was_lit := e.lit
		e.lit = e.r <= light
		if e.lit and not was_lit:
			if not e.entered:
				_count(e.kind, &"seen")
			e.entered = true
			emit_event({type = &"enter", uid = e.uid})
		elif was_lit and not e.lit:
			emit_event({type = &"leave", uid = e.uid})


## Segna in che fascia si trova ognuno e, la prima volta che è in quella, fa agire la passiva di chi aiuta.
## Conta anche chi ci è nato, e chi ci si ritrova perché la luce si è spostata.
func _enter_bands() -> void:
	for e in enemies:
		var band := band_of(e)
		if band == &"" or band in e.bands_entered:
			continue
		e.bands_entered.append(band)
		if band == &"centro":
			e.marked = true
		for id in state.supports():
			if Db.character(id).fascia == band and _has_passive(id):
				_apply_passive(Db.character(id).passiva.id, e)


func _apply_passive(id: StringName, e: Enemy) -> void:
	match id:
		&"mani":
			var duration := Abilities.hands_s(state, e.is_boss)
			e.stun_t = maxf(e.stun_t, duration)
			emit_event({type = &"hands", uid = e.uid, duration_s = duration})
		&"marchio":
			emit_event({type = &"mark", uid = e.uid})
		&"risacca" when not e.was_pushed:
			_push_with_neighbours(e)


## La Risacca che `e` ha fatto scattare spinge insieme a lui chi gli è vicino, non è nel Cuore e non è ancora stato
## spinto. Chi è troppo lontano dal faro per muoversi non conta: la sua onda l'avrà quando entra.
func _push_with_neighbours(e: Enemy) -> void:
	var from := Vector2.from_angle(e.angle) * e.r
	var reach: float = Db.character(&"guardiano").passiva.vicino_m
	for other in enemies:
		if other.was_pushed or band_of(other) == &"cuore" \
				or from.distance_to(Vector2.from_angle(other.angle) * other.r) > reach:
			continue
		push(other, Abilities.push_m(state, other.is_boss))
		if other.push_left_m > 0.0:
			other.was_pushed = true
			emit_event({type = &"wave", uid = other.uid, push_m = other.push_left_m})


func _look_at_heart() -> void:
	heart_empty = true
	heart_calm = true
	var ignores_stuck := state.synergy_on(&"ossa_e_filo")
	for e in enemies:
		if band_of(e) == &"cuore":
			heart_empty = false
			if not ignores_stuck or not is_stuck(e):
				heart_calm = false
				return


## Rattoppo: finché nel Cuore non c'è nessuno chi aiuta ripara il faro.
func _patch() -> void:
	patching = heart_calm and _has_passive(&"cerusico") \
			and repair(Abilities.patch_per_s(state) * TICK, &"rattoppo", Abilities.patch_cap(state)) > 0.0


## La luce scelta, meno ciò che tolgono le Falene già entrate e il Soffio.
func _effective_light() -> float:
	var by_moths := 0.0
	var by_boss := 0.0
	for e in enemies:
		if e.entered and "accorcia_max_m" in e.data:
			by_moths = minf(by_moths + e.data.accorcia_m, e.data.accorcia_max_m)
		elif "accorcia_ogni_s" in e.data and _is_shortening(e):
			by_boss = e.data.accorcia_m
	return maxf(Db.rules().luce.effettiva_min_m, state.light - by_moths - by_boss)


func _use_artifact(alone: bool) -> bool:
	if artifact_used or state.artifact == &"" or not Artifacts.would_work(self):
		return false
	artifact_used = true
	artifact_ticks = roundi(Db.artifact(state.artifact).get("durata_s", 0.0) / TICK)
	Artifacts.apply(self)
	emit_event({type = &"artifact", uid = 0, id = state.artifact, alone = alone})
	return true


## Vero all'inizio di ogni ciclo, a partire dal secondo.
func _is_shortening(e: Enemy) -> bool:
	var elapsed := t + EPSILON
	return elapsed >= e.data.accorcia_ogni_s and fmod(elapsed, e.data.accorcia_ogni_s) < e.data.accorcia_durata_s


func _apply_tide() -> void:
	var rules: Dictionary = Db.rules().marea
	var elapsed: float = t + EPSILON - rules.inizio_s
	if elapsed < 0.0:
		return
	if not _tide_started:
		_tide_started = true
		emit_event({type = &"tide", uid = 0})
	var per_second: float = rules.danno_s + rules.aumento * floorf(elapsed / rules.aumento_ogni_s)
	state.hp = maxf(0.0, state.hp - per_second * TICK)


func _step_enemy(e: Enemy) -> void:
	# Chi lancia da lontano aspetta da quando si ferma: ogni volta che si è mosso ricomincia. Mai però meno di quanto
	# mancava già.
	if e.r != e.prev_r and "attesa_s" in e.data:
		e.attack_t = maxf(e.attack_t, e.data.attesa_s)
	e.prev_r = e.r
	e.slow = _slow(e)
	var is_stunned := e.stun_t > EPSILON
	if is_stunned:
		e.stun_t -= TICK
	if e.push_left_m > 0.0:
		_push(e)
		return
	if is_stunned:
		return
	var stop := _stop_distance(e)
	if e.r > stop:
		e.r = maxf(stop, e.r - e.data.velocita * _speed_multiplier() * (1.0 - e.slow) * TICK)
	var was_waiting := e.attack_t <= EPSILON
	e.attack_t -= TICK
	if e.attack_t > EPSILON:
		return
	if e.r <= stop + EPSILON:
		e.attack_t = next_wait(e.attack_t, e.data.intervallo_s, was_waiting)
		_hit_tower(e)
	else:
		e.attack_t = 0.0


## La Risacca o la Campana lo porta verso il buio: intanto non avanza e non attacca.
func _push(e: Enemy) -> void:
	var moved := minf(e.push_left_m, Db.rules().fasce.spinta_m_s * TICK)
	e.r += moved
	e.push_left_m -= moved
	if e.push_left_m <= EPSILON:
		e.push_left_m = 0.0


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
	# La fascia per prima: sapere se una sincronia vale costa di più, e qui si passa per ogni nemico.
	if attackers_enabled and band_of(e) == &"cuore" and state.synergy_on(&"ultimo_metro"):
		total += Abilities.last_metre_slow(state)
	if attackers_enabled and heart_empty and band_of(e) == &"bordo" and state.synergy_on(&"luce_pulita"):
		total += Abilities.clean_light_slow(state)
	if is_artifact_on(&"cassa_di_sale") and e.r <= light:
		total += Db.artifact(&"cassa_di_sale").rallentamento
	return minf(total, Db.rules().limiti.rallentamento)


func _hit_tower(e: Enemy) -> void:
	var dealt := minf(e.data.danno, state.hp)
	state.hp -= dealt
	_add_stat(state.stats.damage_to_tower_by_enemy, e.kind, dealt)
	emit_event({type = &"tower_hit", uid = e.uid, amount = e.data.danno})


## `source` è chi l'ha ucciso.
func _die(e: Enemy, source: StringName) -> void:
	enemies.erase(e)
	# Più boss insieme danno la ricompensa di uno, quando muore l'ultimo. Si guarda subito: la morte di questo può
	# uccidere gli altri qui sotto, e allora l'ultimo è uno di loro.
	var pays := not e.is_boss or not enemies.any(func(other: Enemy) -> bool: return other.is_boss)
	if attackers_enabled:
		attacks.on_death(e, source)
	if pays and (e.is_boss or state.debt_rounds == 0):
		state.oil += e.data.olio
	if pays:
		state.eyes += e.data.valore_occhi
	_count_kill(state.stats.kill_times.get_or_add(state.round, []))
	if band_of(e) == &"":
		killed_in_dark = true
	_heal_by_kills()
	_count(e.kind, &"kills")
	emit_event({type = &"die", uid = e.uid})
	if not e.is_boss and "figlio" in e.data:
		_split(e)


## `times`: gli istanti delle uccisioni di questo round, a cui si aggiunge adesso.
func _count_kill(times: Array) -> void:
	times.append(t)
	while t - times[_first_kill] > _kill_window_s + EPSILON:
		_first_kill += 1
	most_kills = maxi(most_kills, times.size() - _first_kill)


func _count(kind: StringName, what: StringName) -> void:
	tally.get_or_add(kind, {seen = 0, kills = 0})[what] += 1


## Occhi chiusi: conta le uccisioni da quando si ha la carta. A fine round il resto non si perde.
func _heal_by_kills() -> void:
	if not state.has_card(&"occhi_chiusi"):
		return
	var card := Db.card(&"occhi_chiusi")
	state.closed_eyes_kills += 1
	if state.closed_eyes_kills % card.ogni_uccisi == 0:
		state.hp = minf(state.max_hp(), state.hp + card.salute)


## Quante volte il Banco deve aver liberato larve, con la salute che ha adesso.
## A salute zero non se ne aggiungono.
func _releases_due(e: Enemy) -> int:
	if "ogni_salute_persa" not in e.data:
		return 0
	var step_size: float = e.data.ogni_salute_persa
	var lost := 1.0 - e.hp / e.max_hp
	return mini(floori(lost / step_size + EPSILON), ceili(1.0 / step_size - EPSILON) - 1)


## Fa nascere i figli di un nemico attorno a lui.
func _split(e: Enemy) -> void:
	emit_event({type = &"split", uid = e.uid})
	for i: int in e.data.figli:
		var r := e.r + _rng.randf_range(-SPLIT_DISTANCE, SPLIT_DISTANCE)
		spawn(e.data.figlio, e.angle + _rng.randf_range(-SPLIT_ANGLE, SPLIT_ANGLE),
				maxf(Db.rules().nemici.contatto_m, r))


func _health_multiplier(is_boss: bool) -> float:
	var multiplier := 1.0
	if state.has_card(&"notte_corta"):
		multiplier -= Db.card(&"notte_corta").meno_salute
	if is_boss:
		@warning_ignore("integer_division")
		return multiplier * _boss_share * Db.rules().boss.moltiplicatori_salute[(state.round - 1) / Db.rules().partita.round_per_blocco]
	# La partita libera cresce per conto suo: così la si regola senza toccare le notti.
	var growth: float = Db.rules().nemici["crescita_salute" if state.night > 0 else "crescita_salute_libera"]
	return multiplier * (1.0 + growth * (state.enemy_round() - 1))


func _speed_multiplier() -> float:
	return 1.0 + (Db.card(&"notte_corta").piu_velocita if state.has_card(&"notte_corta") else 0.0)


static func _add_stat(totals: Dictionary, id: StringName, amount: float) -> void:
	totals[id] = totals.get(id, 0.0) + amount
