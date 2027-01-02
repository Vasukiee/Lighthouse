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
## dive, back, inhale, breath_broken, blow e divide {other}, le mosse dei boss: vedi BossMoves,
## song {duration_s}, raised {uids}, veiled {place} e farewell {uids}, quando la Nenia comincia a cantare, chi era nel velo si
## rialza, qualcuno ci finisce, e lei cade portando con sé chi aveva rialzato,
## sink, porthole {count} e rise, quando il Relitto affonda, accende un oblò e torna,
## dark {duration_s} e relit, quando il mare si riprende la luce e quando la lampada si riaccende,
## hands {duration_s}, mark e wave {push_m}, quando una passiva agisce su un nemico, e
## fossa_refused {why: recharge o nobody}, quando il giocatore la chiede e non si può aprire, e
## artifact {id, alone: vero se è scattato da solo}, e
## suture {amount}, quando la morte di un nemico ripara il faro, e
## hook {duration_s, caught, slot}, quando l'amo prende un nemico: `caught` se l'ha colto mentre scattava, e chi trattiene il
## fiato non si ferma; fished {duration_s, slot} e landed, quando comincia a tirarlo fuori dal buio e quando arriva; net {duration_s}, quando lo prende la rete; freed, quando amo o rete lo lasciano; hook_refused {why:
## recharge o nobody}, quando il giocatore lo lancia e non si può; line {duration_s}, quando lo ferma Cima di salvataggio, e
## lamp_off {duration_s, alone: vero se da solo} e lamp_on, quando il Cieco spegne la lampada e quando si riaccende.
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
## Il Relitto e i suoi, null dove non c'è. Resta anche quando lui è morto.
var wreck: Wreck
## La Nenia e il suo velo, null dove non c'è. Resta anche quando lei è morta.
var veil: Veil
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
## Chi la rete ha preso in questo passo.
var _netted: Array[Enemy] = []
## Chi è appena entrato nella luce per la prima volta, per Voci lontane.
var _heard: Array[Enemy] = []
## Vero se Cima di salvataggio ha già fermato qualcuno: uno per round.
var _line_used := false
## Fin dove arriverebbe la luce senza l'Ampolla: chi aiuta agisce solo lì.
var _own_light: float
## La fascia che vale come Centro.
var _centre: StringName
## Chi deve ancora comparire, in ordine di tempo: {t, kind, angle}.
var _queue: Array[Dictionary] = []
var _last_uid := 0
var _tide_started := false
## La parte di salute che ha ogni boss: meno di 1 se ne arrivano più d'uno insieme.
var _boss_share := 1.0
## Quanta salute hanno tutti contro questa squadra, vedi Expert.health().
var _team_share := 1.0
## La prima uccisione del round che conta ancora per `most_kills`, e per quanto conta una.
var _first_kill := 0
var _kill_window_s: float = Db.achievement(&"mietitura").secondi


## round_def è il risultato di RoundGen.generate().
func _init(s: RunState, round_def: Dictionary) -> void:
	state = s
	_team_share = Expert.health(s)
	_rng = s.rng("combat")
	attacks = Attacks.new(self)
	light = _effective_light()
	_centre = &"centro" if Bands.stand_in(s) == &"" else Bands.stand_in(s)
	_fill_queue(round_def)


## Avanza di TICK. L'ordine delle parti è fisso: da quello dipende il risultato.
func step() -> void:
	if finished:
		return
	tick += 1
	if veil != null and veil.is_hushed():
		_hush()
		return
	if wreck != null:
		wreck.step()
	if veil != null:
		veil.step()
	_spawn_due()
	_update_light()
	_enter_bands()
	_hear_voices()
	_rest_in_silence()
	_bury()
	_look_at_heart()
	_apply_tide()
	for e in enemies:
		_step_enemy(e)
	_bury()
	if state.hp <= 0.0:
		finished = true
		return
	_patch()
	if attackers_enabled:
		attacks.step()
		_bury()
	artifact_ticks = maxi(0, artifact_ticks - 1)
	t += TICK
	if _queue.is_empty() and enemies.is_empty():
		finished = true
		won = true
		return
	if state.hp < Db.rules().artefatti.sotto_salute * state.max_hp():
		_use_artifact(true)


## La Nenia canta: in questo passo si muove solo lei, e `t` non va avanti.
func _hush() -> void:
	for e in enemies:
		e.prev_r = e.r
		e.prev_angle = e.angle
	_step_enemy(veil.singer)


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
## più lunga. Chi non si può toccare resta dov'è.
func push(e: Enemy, metres: float) -> void:
	# Chi l'amo sta tirando non si spinge: la lenza è più forte.
	if is_untouchable(e) or e.haul_t > EPSILON:
		return
	e.push_left_m = maxf(e.push_left_m, clampf(Db.rules().limiti.risacca_fino_a_m - e.r, 0.0, metres))


## Vero se un nemico è bloccato, da qualunque causa.
func is_stuck(e: Enemy) -> bool:
	return e.stun_t > EPSILON


## Vero se niente lo può toccare, dovunque sia: lo ripara il Relitto, o è lui ed è al largo.
func is_untouchable(e: Enemy) -> bool:
	return wreck != null and wreck.protects(e)


## Vero se per lui è buio anche dove la luce arriva: è nell'ombra del Relitto.
func is_shaded(e: Enemy) -> bool:
	return wreck != null and wreck.covers(e)


## Vero se un nemico è fuori dalla luce di adesso. Chi sta nell'ombra del Relitto non conta: lì non lo tocca niente.
func is_in_dark(e: Enemy) -> bool:
	return e.r > light and not is_shaded(e)


## Quanto camminano tutti più in fretta del solito: 1 se niente li affretta.
func walking_speed() -> float:
	return _speed_multiplier()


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


## Un numero a caso tra due, dal generatore di questo combattimento.
func roll(from: float, to: float) -> float:
	return _rng.randf_range(from, to)


func spawn(kind: StringName, angle: float, r: float) -> Enemy:
	var e := Enemy.new()
	_last_uid += 1
	e.uid = _last_uid
	e.family = e.uid
	e.kind = kind
	e.is_boss = kind in Db.ids(&"boss")
	e.data = Expert.boss(kind, state.night) if e.is_boss else Db.enemy(kind)
	e.angle = angle
	e.r = r
	e.prev_r = r
	e.prev_angle = angle
	e.max_hp = e.data.salute * _health_multiplier(e.is_boss) * _team_share
	e.hp = e.max_hp
	e.attack_t = e.data.get("attesa_s", 0.0)
	enemies.append(e)
	if kind == Veil.SINGER:
		veil = Veil.new(self, e)
	emit_event({type = &"spawn", uid = e.uid, enemy = e})
	return e


## Toglie salute a un nemico, meno la corazza. `source` è chi colpisce, per le statistiche.
func damage(e: Enemy, amount: float, source: StringName) -> void:
	if e.hp <= 0.0 or is_untouchable(e):
		return
	var dealt := amount
	if "corazza" in e.data:
		dealt = maxf(e.data.danno_minimo, amount - e.data.corazza)
	dealt = BossMoves.limit(e, dealt)
	_add_stat(state.stats.damage_by_char, source, minf(dealt, e.hp))
	e.hp = maxf(0.0, e.hp - dealt)
	emit_event({type = &"hit", uid = e.uid, amount = dealt, source = source})
	if e.hp <= 0.0:
		_die(e, source)
	elif e.is_boss:
		BossMoves.after_hit(self, e, dealt)


## Quanto manca alla prossima azione, appena compiuta una. `timer` è il tempo dopo aver tolto il passo.
## Con un ritmo continuo il resto si conserva; dopo un'attesa a vuoto l'intervallo riparte intero.
static func next_wait(timer: float, interval: float, was_waiting: bool) -> float:
	return interval if was_waiting else timer + interval


## Vero se il Marchio della Veggente è attivo su questo nemico.
func is_marked(e: Enemy) -> bool:
	return e.marked and _has_passive(&"veggente")


## La fascia in cui si trova un nemico con la luce di adesso, &"" se è al buio.
func band_of(e: Enemy) -> StringName:
	return &"" if is_shaded(e) else Bands.at(e.r, light)


## Vero se un nemico è a distanza di Cuore: alla luce, o a lampada spenta anche se non si vede.
func is_near(e: Enemy) -> bool:
	return band_of(e) == &"cuore" or (light <= 0.0 and e.r <= Db.rules().fasce.cuore_m and not is_shaded(e))


## Vero se la lampada è spenta, chiunque l'abbia spenta: lei non fa luce, e il Cuore non c'è. Che cosa fanno intanto le creature
## dipende da chi è stato, e non si decide qui.
func is_lamp_out() -> bool:
	return attacks.is_lamp_off() or (wreck != null and wreck.is_dark())


## Vero se una fascia c'è, con la luce di adesso: chi accorcia la luce può coprire anche quelle scelte.
func is_band_lit(band: StringName) -> bool:
	return Bands.span(band, light) != Vector2.ZERO


## Lo stesso per chi aiuta, che non segue la luce dell'Ampolla.
func is_band_lit_for_helpers(band: StringName) -> bool:
	return Bands.span(band, _own_light) != Vector2.ZERO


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
	if Wreck.SHIP in bosses:
		# Lui e i suoi li manda lui.
		wreck = Wreck.new(self)
		if Wreck.has_waves():
			return
	elif not bosses.is_empty():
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
	if groups.is_empty():
		# Un duello: chi doveva arrivare in questo round è già arrivato.
		return
	# Chi viene da una nave arriva insieme al primo gruppo. La coda resta in ordine di tempo: _spawn_due() guarda solo il primo.
	for entry in RoundGen.ambush(state):
		RoundGen.put_in_time(_queue, entry)


func _spawn_due() -> void:
	while not _queue.is_empty() and _queue[0].t <= t + EPSILON:
		var next: Dictionary = _queue.pop_front()
		spawn(next.kind, next.angle, Db.rules().luce.comparsa_m)


func _update_light() -> void:
	light = _effective_light()
	for e in enemies:
		var was_lit := e.lit
		e.lit = e.r <= light and not is_shaded(e)
		if e.lit and not was_lit:
			var is_new := not e.entered
			if is_new:
				_count(e.kind, &"seen")
				_heard.append(e)
			e.entered = true
			emit_event({type = &"enter", uid = e.uid})
			if is_new and e.data.get("scatta_entrando", false):
				attacks.snaps(e, Db.character(&"pescatore").abilita.scatto_s)
		elif was_lit and not e.lit:
			emit_event({type = &"leave", uid = e.uid})


## Segna in che fascia si trova ognuno e, la prima volta che è in quella, fa agire la passiva di chi aiuta.
## Conta anche chi ci è nato, e chi ci si ritrova perché la luce si è spostata, ma non dove arriva solo l'Ampolla.
func _enter_bands() -> void:
	for e in enemies:
		var band := &"" if is_shaded(e) else Bands.at(e.r, _own_light)
		if band == &"" or band in e.bands_entered:
			continue
		e.bands_entered.append(band)
		if band == _centre:
			e.marked = true
		for id in state.supports():
			if Abilities.helping_band(state, id) == band and _has_passive(id):
				_apply_passive(Db.character(id).passiva.id, e)
	_pull_nets()


## Voci lontane: entrare nella luce costa una parte della salute, una volta sola. Può uccidere.
func _hear_voices() -> void:
	if _heard.is_empty():
		return
	var heard := _heard
	_heard = []
	if not attackers_enabled or not state.synergy_on(&"voci_lontane"):
		return
	var card := Db.card(&"voci_lontane")
	for e in heard:
		damage(e, (card.quota_salute_boss if e.is_boss else card.quota_salute) * e.max_hp, &"cieco")


## Notte quieta: finché nella luce non c'è nessuno, e qualcuno deve ancora morire, il faro si ripara.
func _rest_in_silence() -> void:
	if not attackers_enabled or enemies.is_empty() or not state.synergy_on(&"notte_quieta") \
			or enemies.any(func(e: Enemy) -> bool: return e.r <= light):
		return
	repair(Db.card(&"notte_quieta").al_secondo * TICK, &"notte_quieta", Db.card(&"notte_quieta").tetto)


func _apply_passive(id: StringName, e: Enemy) -> void:
	match id:
		&"mani":
			var duration := Abilities.hands_s(state, e.is_boss) + Abilities.longer_hold_s(state, e.is_boss)
			e.stun_t = maxf(e.stun_t, duration)
			emit_event({type = &"hands", uid = e.uid, duration_s = duration})
		&"marchio":
			emit_event({type = &"mark", uid = e.uid})
		&"risacca" when not e.was_pushed:
			_push_with_neighbours(e)
		&"rete":
			_netted.append(e)


## La Rete agisce per ultima, a spinte decise: chi la Risacca ricaccia indietro resta preso dopo. Può uccidere, quindi non
## si fa mentre si scorrono i nemici.
func _pull_nets() -> void:
	if _netted.is_empty():
		return
	var caught := _netted
	_netted = []
	for e in caught:
		var duration: float = Abilities.net_s(state, e.is_boss) + Abilities.longer_hold_s(state, e.is_boss) \
				+ e.push_left_m / Db.rules().fasce.spinta_m_s
		e.net_t = maxf(e.net_t, duration)
		e.stun_t = maxf(e.stun_t, duration)
		emit_event({type = &"net", uid = e.uid, duration_s = duration})
		damage(e, Abilities.net_share(state, e.is_boss) * e.max_hp, &"pescatore")


## Consuma ciò che tiene un nemico. Vero se, liberandosi, è sparito nel buio.
func _loosen(e: Enemy) -> bool:
	if e.snap_t > 0.0:
		e.snap_t -= TICK
	if e.hook_t > EPSILON:
		e.hook_t -= TICK
		if e.hook_t <= EPSILON:
			e.hook_t = 0.0
			if _free(e):
				return true
	if e.net_t > EPSILON:
		e.net_t -= TICK
		if e.net_t <= EPSILON:
			e.net_t = 0.0
			return _free(e)
	return false


## Amo o rete lo lasciano andare. Vero se è sparito nel buio.
func _free(e: Enemy) -> bool:
	emit_event({type = &"freed", uid = e.uid})
	if e.is_hung:
		BossMoves.leave(self, e)
		return true
	if state.synergy_on(&"strappo"):
		push(e, Db.card(&"strappo").spinta_boss_m if e.is_boss else Db.card(&"strappo").spinta_m)
	return false


## Da chiamare quando un nemico ha finito la sua strada. Vero se qualcosa lo ferma prima che colpisca.
func _is_stopped(e: Enemy) -> bool:
	if "arresto_m" in e.data and attacks.snaps(e, e.data.get("attesa_s", 0.0)):
		return true
	if _line_used or not is_at_tower(e) or not attackers_enabled \
			or not state.synergy_on(&"cima_di_salvataggio"):
		return false
	_line_used = true
	var card := Db.card(&"cima_di_salvataggio")
	var duration: float = (card.durata_boss_s if e.is_boss else card.durata_s) + Abilities.longer_hold_s(state, e.is_boss)
	e.stun_t = maxf(e.stun_t, duration)
	emit_event({type = &"line", uid = e.uid, duration_s = duration})
	return true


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
	# A lampada spenta il Cuore non c'è: chi aspetta che sia vuoto non fa niente.
	heart_empty = light > 0.0
	heart_calm = light > 0.0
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


## La luce di adesso: quella scelta, meno ciò che tolgono le Falene già entrate e il Soffio, o fin dove la porta l'Ampolla, che fa
## luce da sé anche a lampada spenta.
func _effective_light() -> float:
	_own_light = 0.0 if is_lamp_out() else _shortened_light()
	return maxf(_own_light, Db.artifact(&"ampolla").raggio_m) if is_artifact_on(&"ampolla") else _own_light


func _shortened_light() -> float:
	var by_moths := 0.0
	var by_boss := 0.0
	for e in enemies:
		if e.entered and "accorcia_max_m" in e.data and e.hook_t <= EPSILON and e.haul_t <= EPSILON:
			by_moths = minf(by_moths + e.data.accorcia_m, e.data.accorcia_max_m)
		elif e.is_blowing:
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


## Con il Relitto la marea non sale, nemmeno dopo di lui: un round così dura di più.
func _apply_tide() -> void:
	if wreck != null:
		return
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
	var is_off := attacks.is_lamp_off()
	if is_off and (e.is_hiding or e.kind == Wreck.SHIP):
		# A lampada spenta il Relitto si ferma, e chi gli sta dietro con lui.
		e.prev_r = e.r
		e.prev_angle = e.angle
		return
	if wreck != null and wreck.holds(e):
		return
	# Chi lancia da lontano aspetta da quando si ferma: ogni volta che si è mosso ricomincia. Mai però meno di quanto
	# mancava già.
	if e.r != e.prev_r and "attesa_s" in e.data:
		e.attack_t = maxf(e.attack_t, e.data.attesa_s)
	e.prev_r = e.r
	e.prev_angle = e.angle
	e.slow = _slow(e)
	if e.is_boss:
		BossMoves.step(self, e)
	if _loosen(e) or attacks.pull(e):
		return
	if wreck != null:
		wreck.look_at_stroke(e)
	var is_stunned := e.stun_t > EPSILON
	if is_stunned:
		e.stun_t -= TICK
	var is_rising := e.rise_t > EPSILON
	if is_rising:
		e.rise_t -= TICK
	if e.push_left_m > 0.0:
		_push(e)
		return
	if is_stunned or is_rising:
		return
	if veil != null and veil.holds(e):
		return
	if is_off:
		e.r = minf(Db.rules().luce.comparsa_m, e.r + e.data.velocita * _speed_multiplier() * TICK)
		return
	if wreck != null and e.kind == Wreck.CAULKER:
		wreck.mend(e)
		return
	if wreck != null and wreck.rounds(e):
		return
	var stop := _stop_distance(e)
	if e.r > stop:
		e.r = maxf(stop, e.r - _pace(e) * e.pace * _speed_multiplier() * (1.0 - e.slow) * TICK)
		if e.r <= stop + EPSILON and _is_stopped(e):
			return
	var was_waiting := e.attack_t <= EPSILON
	e.attack_t -= TICK
	if e.attack_t > EPSILON:
		return
	if e.r <= stop + EPSILON:
		e.attack_t = next_wait(e.attack_t, e.data.intervallo_s, was_waiting)
		_hit_tower(e)
	else:
		e.attack_t = 0.0


## Il suo passo adesso, in metri al secondo.
func _pace(e: Enemy) -> float:
	return e.data.velocita if wreck == null else wreck.pace(e)


## Toglie dal campo chi se n'è andato con il Relitto o con la Nenia: non l'ha ucciso nessuno. Succede mentre si scorrono i
## nemici, quindi lo si fa dopo.
func _bury() -> void:
	if wreck == null and veil == null:
		return
	for i in range(enemies.size() - 1, -1, -1):
		if enemies[i].is_drowned:
			enemies.remove_at(i)


## La Risacca o la Campana lo porta verso il buio: intanto non avanza e non attacca.
func _push(e: Enemy) -> void:
	var moved := minf(e.push_left_m, Db.rules().fasce.spinta_m_s * TICK)
	e.r += moved
	e.push_left_m -= moved
	if e.push_left_m <= EPSILON:
		e.push_left_m = 0.0


## Distanza a cui un nemico si ferma e attacca il faro.
func _stop_distance(e: Enemy) -> float:
	var contact := contact_distance(e)
	return maxf(contact, light - e.data.arresto_m) if "arresto_m" in e.data else contact


## Distanza a cui un nemico è addosso al faro: il Relitto è così grande che si ferma prima.
static func contact_distance(e: Enemy) -> float:
	return e.data.get("si_ferma_m", Db.rules().nemici.contatto_m)


## Vero se un nemico è addosso al faro. Chi lancia da lontano non conta.
func is_at_tower(e: Enemy) -> bool:
	return e.r <= contact_distance(e) + EPSILON


## I rallentamenti si sommano, entro il limite.
func _slow(e: Enemy) -> float:
	if is_shaded(e):
		return 0.0
	var total := 0.0
	var salt := Db.upgrade(&"sale")
	if e.r <= light and e.r > light - salt.fascia_m:
		total += salt.rallentamento * state.upgrades[&"sale"]
	# La fascia per prima: sapere se una sincronia vale costa di più, e qui si passa per ogni nemico.
	if attackers_enabled and band_of(e) == &"cuore" and state.synergy_on(&"ultimo_metro"):
		total += Abilities.last_metre_slow(state)
	if attackers_enabled and heart_empty and _is_on_clean_edge(e) and state.synergy_on(&"luce_pulita"):
		total += Abilities.clean_light_slow(state)
	if attackers_enabled and band_of(e) == &"centro" and state.synergy_on(&"acque_ferme"):
		total += Abilities.still_water_slow(state)
	if attackers_enabled and e.r > light and e.r <= light + Db.card(&"acqua_nera").oltre_luce_m and state.synergy_on(&"acqua_nera"):
		total += Db.card(&"acqua_nera").rallentamento
	if is_artifact_on(&"cassa_di_sale") and e.r <= light:
		total += Db.artifact(&"cassa_di_sale").rallentamento
	return minf(total, Db.rules().limiti.rallentamento)


## Vero se un nemico è sul Bordo che conta per Luce pulita: se i suoi due aiutano e basta, quello senza l'Ampolla.
func _is_on_clean_edge(e: Enemy) -> bool:
	if not is_artifact_on(&"ampolla"):
		return band_of(e) == &"bordo"
	return Bands.at(e.r, light if state.active() in Db.card(&"luce_pulita").di else _own_light) == &"bordo"


func _hit_tower(e: Enemy) -> void:
	var power: float = e.data.danno * e.strength * Expert.blow(state.night)
	var dealt := minf(power, state.hp)
	state.hp -= dealt
	_add_stat(state.stats.damage_to_tower_by_enemy, e.kind, dealt)
	emit_event({type = &"tower_hit", uid = e.uid, amount = power})


## `source` è chi l'ha ucciso.
func _die(e: Enemy, source: StringName) -> void:
	enemies.erase(e)
	if wreck != null:
		wreck.on_death(e)
	if veil != null:
		veil.on_death(e)
	# Più boss insieme danno la ricompensa di uno, quando muore l'ultimo. Si guarda subito: la morte di questo può
	# uccidere gli altri qui sotto, e allora l'ultimo è uno di loro.
	# Chi si era già rialzato ha già pagato.
	var pays := not e.has_risen and (not e.is_boss or not enemies.any(func(other: Enemy) -> bool: return other.is_boss))
	# I pezzi di un boss che si è diviso contano come uno, quando cade l'ultimo.
	if e.is_boss and enemies.any(func(other: Enemy) -> bool: return other.family == e.family):
		emit_event({type = &"die", uid = e.uid})
		return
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
		split(e)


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


## Fa nascere i figli di un nemico attorno a lui.
func split(e: Enemy) -> void:
	emit_event({type = &"split", uid = e.uid})
	for i: int in e.data.figli:
		var r := e.r + _rng.randf_range(-SPLIT_DISTANCE, SPLIT_DISTANCE)
		spawn(e.data.figlio, e.angle + _rng.randf_range(-SPLIT_ANGLE, SPLIT_ANGLE),
				maxf(Db.rules().nemici.contatto_m, r))


func _health_multiplier(is_boss: bool) -> float:
	var multiplier := 1.0
	if state.has_card(&"notte_corta"):
		multiplier -= Db.card(&"notte_corta").meno_salute
	if is_boss and state.is_last_round() and Ships.are_on(state):
		return multiplier * _boss_share * Nights.rule(state.night, &"navi").ultimo
	if is_boss:
		@warning_ignore("integer_division")
		return multiplier * _boss_share * Db.rules().boss.moltiplicatori_salute[(state.round - 1) / Db.rules().partita.round_per_blocco]
	return multiplier * (1.0 + Nights.health_growth(state) * (state.enemy_level() - 1.0))


func _speed_multiplier() -> float:
	return 1.0 + (Db.card(&"notte_corta").piu_velocita if state.has_card(&"notte_corta") else 0.0)


static func _add_stat(totals: Dictionary, id: StringName, amount: float) -> void:
	totals[id] = totals.get(id, 0.0) + amount
